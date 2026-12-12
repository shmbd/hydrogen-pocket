import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrogen_pocket/main.dart';
import 'package:hydrogen_pocket/models/gemini_models.dart';
import 'package:hydrogen_pocket/services/gemini_api.dart';
import 'package:hydrogen_pocket/services/storage_service.dart';

void main() {
  group('Gemini 4 & Free-Tier Model Configuration', () {
    test('detects Gemini 4 vs Gemini 3.x models accurately', () {
      expect(isGemini4Model('gemini-4-hydrogen'), isTrue);
      expect(isGemini4Model('gemini-4-neon'), isTrue);
      expect(isGemini4Model('gemini-4-carbon'), isTrue);
      expect(isGemini4Model('gemini-3.5-flash-lite'), isFalse);
      expect(isGemini4Model('gemini-3.8-flash'), isFalse);

      expect(isGemini3OrNewer('gemini-4-hydrogen'), isTrue);
      expect(isGemini3OrNewer('gemini-3.5-flash-lite'), isTrue);
      expect(isGemini3OrNewer('gemini-2.5-flash'), isFalse);
    });

    test('maps minimal -> low on Gemini 4 and xhigh -> high on Gemini 3.x', () {
      expect(
        resolveEffectiveThinkingLevel('gemini-4-hydrogen', 'minimal'),
        equals('low'),
      );
      expect(
        resolveEffectiveThinkingLevel('gemini-4-hydrogen', 'xhigh'),
        equals('xhigh'),
      );
      expect(
        resolveEffectiveThinkingLevel('gemini-4-neon', 'minimal'),
        equals('low'),
      );
      expect(
        resolveEffectiveThinkingLevel('gemini-3.5-flash-lite', 'minimal'),
        equals('minimal'),
      );
      expect(
        resolveEffectiveThinkingLevel('gemini-3.8-flash', 'xhigh'),
        equals('high'),
      );
    });

    test('builds Gemini 4 generationConfig with >=32K tokens, low thinking & mediaResolution', () {
      final g4 = buildGenerationConfig(
        modelId: 'gemini-4-hydrogen',
        thinkingLevel: 'minimal',
        mediaResolution: 'low',
        includeThoughts: true,
      );
      expect(g4['maxOutputTokens'], greaterThanOrEqualTo(32768));
      expect(
        g4['thinkingConfig'],
        equals({'thinkingLevel': 'low', 'includeThoughts': true}),
      );
      expect(g4['mediaResolution'], equals('MEDIA_RESOLUTION_LOW'));

      final g3 = buildGenerationConfig(
        modelId: 'gemini-3.5-flash-lite',
        thinkingLevel: 'minimal',
        mediaResolution: 'medium',
        includeThoughts: false,
      );
      expect(
        g3['thinkingConfig'],
        equals({'thinkingLevel': 'minimal', 'includeThoughts': false}),
      );
      expect(g3['mediaResolution'], equals('MEDIA_RESOLUTION_MEDIUM'));
    });

    test('blocks incompatible Live, TTS, and embedding models upfront', () {
      for (final bad in [
        'gemini-4-live',
        'gemini-3.8-flash-lite-tts',
        'text-embedding-004',
        'imagen-4.0-generate-001',
      ]) {
        expect(
          () => validateChatModelId(bad),
          throwsA(isA<FormatException>()),
          reason: 'Expected $bad to be rejected',
        );
      }
      expect(
        validateChatModelId('models/gemini-4-hydrogen'),
        equals('gemini-4-hydrogen'),
      );
    });
  });

  group('SSE Streaming & Error Classification', () {
    test('parses split UTF-8 Bengali SSE frames with thoughts, answer, sources & usage', () async {
      final frame1 = jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'ধাপে ধাপে ভাবছি…', 'thought': true},
              ],
            },
          },
        ],
      });
      final frame2 = jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'বাংলাদেশ একটি নদীমাতৃক দেশ।'},
              ],
            },
            'groundingMetadata': {
              'groundingChunks': [
                {
                  'web': {
                    'title': 'Example Source',
                    'uri': 'https://example.org/bn',
                  },
                },
              ],
            },
            'finishReason': 'STOP',
          },
        ],
        'usageMetadata': {
          'promptTokenCount': 120,
          'candidatesTokenCount': 45,
          'thoughtsTokenCount': 30,
          'cachedContentTokenCount': 50,
          'totalTokenCount': 195,
        },
      });

      final fullBytes = utf8.encode('data: $frame1\n\ndata: $frame2\n\n');
      // Deliberately slice in 7-byte packets to bisect multi-byte Bengali UTF-8 codepoints!
      final chunks = <List<int>>[];
      for (var i = 0; i < fullBytes.length; i += 7) {
        final end = (i + 7 > fullBytes.length) ? fullBytes.length : i + 7;
        chunks.add(fullBytes.sublist(i, end));
      }

      final events = await parseSseByteStream(Stream.fromIterable(chunks)).toList();
      expect(events.length, equals(2));
      expect(events[0].thoughtDelta, equals('ধাপে ধাপে ভাবছি…'));
      expect(events[0].textDelta, isEmpty);
      expect(events[1].textDelta, equals('বাংলাদেশ একটি নদীমাতৃক দেশ।'));
      expect(events[1].groundingSources.single.uri, equals('https://example.org/bn'));
      expect(events[1].usage?.totalTokens, equals(195));
      expect(events[1].usage?.thinkingTokens, equals(30));
      expect(events[1].usage?.cachedTokens, equals(50));
    });

    test('classifies HTTP 429 daily quota vs per-minute Retry-After vs HTTP 503', () {
      final daily = classifyHttpError(
        429,
        '{"error":{"message":"Quota exceeded for metric: GenerateRequestsPerDayPerProjectPerModel"}}',
      );
      expect(daily.isDailyQuota, isTrue);
      expect(daily.isRateLimit, isFalse);

      final rpm = classifyHttpError(
        429,
        '{"error":{"message":"Resource exhausted. Please retry in 14.2s."}}',
      );
      expect(rpm.isDailyQuota, isFalse);
      expect(rpm.isRateLimit, isTrue);
      expect(rpm.retryAfterSeconds, equals(15));

      final overloaded = classifyHttpError(503, 'Service temporarily unavailable');
      expect(overloaded.isOverloaded, isTrue);
    });
  });

  group('Storage Persistence & Markdown Export', () {
    test('round-trips sessions to disk and exports clean Markdown', () async {
      final tmp = await Directory.systemTemp.createTemp('hp_test_');
      try {
        final storage = StorageService(overrideDir: tmp, useMemoryOnly: true);
        final session = ChatSession(
          id: 'chat-1',
          title: 'বাংলা পরীক্ষা চ্যাট',
          modelId: 'gemini-4-hydrogen',
          thinkingLevel: 'low',
          mediaResolution: 'low',
          createdAtMs: 1000,
          updatedAtMs: 2000,
          messages: const [
            ChatMessage(
              id: 'm1',
              role: 'user',
              text: 'হাইড্রোজেন মডেল কী?',
              timestampMs: 1100,
            ),
            ChatMessage(
              id: 'm2',
              role: 'model',
              thought: 'প্রশ্নটি সংক্ষেপে বিশ্লেষণ করছি।',
              text: 'Gemini 4 Hydrogen দ্রুত এবং ফ্রি টিয়ারে ব্যবহারযোগ্য।',
              modelUsed: 'gemini-4-hydrogen',
              usage: TokenUsage(
                promptTokens: 20,
                outputTokens: 35,
                thinkingTokens: 15,
                totalTokens: 70,
              ),
              timestampMs: 1200,
            ),
          ],
        );

        await storage.saveSessions([session]);
        final loaded = await storage.loadSessions();
        expect(loaded.length, equals(1));
        expect(loaded.first.title, equals('বাংলা পরীক্ষা চ্যাট'));
        expect(loaded.first.messages.length, equals(2));
        expect(loaded.first.totalUsage.totalTokens, equals(70));

        final md = StorageService.exportSessionToMarkdown(loaded.first);
        expect(md, contains('# বাংলা পরীক্ষা চ্যাট'));
        expect(md, contains('<summary>Thought Process</summary>'));
        expect(md, contains('gemini-4-hydrogen'));
      } finally {
        await tmp.delete(recursive: true);
      }
    });
  });

  group('HydrogenPocketApp Widget Tests', () {
    testWidgets('renders Bangla home studio with Hydrogen model pill & starter cards', (tester) async {
      final storage = StorageService(useMemoryOnly: true);
      await tester.pumpWidget(
        HydrogenPocketApp(
          storage: storage,
          initialSettings: const AppSettings(language: 'bn', themeMode: 'dark'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('হাইড্রোজেন পকেট'), findsOneWidget);
      expect(find.text('Gemini 4 Hydrogen'), findsOneWidget);
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('API Key সেট করুন'), findsOneWidget);
    });

    testWidgets('renders English mode cleanly', (tester) async {
      final storage = StorageService(useMemoryOnly: true);
      await tester.pumpWidget(
        HydrogenPocketApp(
          storage: storage,
          initialSettings: const AppSettings(language: 'en', themeMode: 'light'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hydrogen Pocket'), findsOneWidget);
      expect(find.text('Set API Key'), findsOneWidget);
    });
  });
}
