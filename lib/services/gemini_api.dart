import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/gemini_models.dart';

const String _kApiBase = 'https://generativelanguage.googleapis.com';
const int kInlineFileLimitBytes = 15 * 1024 * 1024; // 15 MB inline limit
const int kMaxAttachmentBytes = 50 * 1024 * 1024; // 50 MB Files API cap

final RegExp _kGemini3PlusRe =
    RegExp(r'gemini-(?:[3-9]|[1-9]\d)(?:[.\-]|$)', caseSensitive: false);
final RegExp _kGemini4PlusRe =
    RegExp(r'gemini-(?:[4-9]|[1-9]\d)(?:[.\-]|$)', caseSensitive: false);
final RegExp _kExcludeModelRe = RegExp(
  r'(embedding|tts|live|audio|imagen|veo|aqa|robotics|computer-use|learnlm|genie|transcribe|decision|nano-banana|omni)',
  caseSensitive: false,
);
final RegExp _kDailyQuotaRe = RegExp(
  r'(perday|per_day|requestsperday|tokensperday|generate_requests_per_day|daily\s+limit|\btpd\b|\brpd\b)',
  caseSensitive: false,
);
final RegExp _kRetryInRe =
    RegExp(r'retry\s+(?:in|after)\s+(\d+(?:\.\d+)?)\s*s', caseSensitive: false);

const Map<String, String> kMediaResolutionApiMap = {
  'low': 'MEDIA_RESOLUTION_LOW',
  'medium': 'MEDIA_RESOLUTION_MEDIUM',
  'high': 'MEDIA_RESOLUTION_HIGH',
};

bool isGemini3OrNewer(String modelId) =>
    _kGemini3PlusRe.hasMatch(modelId.trim().toLowerCase());

bool isGemini4Model(String modelId) =>
    _kGemini4PlusRe.hasMatch(modelId.trim().toLowerCase());

/// Validates that a model ID supports text/multimodal generateContent chat.
/// Blocks Live WebSocket, TTS, Embedding, and Image/Video-only models upfront.
String validateChatModelId(String modelId) {
  final raw = modelId.trim();
  if (raw.isEmpty) {
    throw const FormatException('Model ID cannot be empty.');
  }
  final clean = raw.startsWith('models/') ? raw.substring(7) : raw;
  final low = clean.toLowerCase();
  if (low.contains('live')) {
    throw FormatException(
      '"$clean" is a real-time WebSocket Live voice/video model (BidiGenerateContent) '
      'and does not support standard text/PDF chat. Select gemini-4-hydrogen or gemini-3.5-flash-lite instead.',
    );
  }
  if (_kExcludeModelRe.hasMatch(low)) {
    throw FormatException(
      '"$clean" is not a text/multimodal chat model. Select gemini-4-hydrogen or gemini-3.5-flash-lite instead.',
    );
  }
  return clean;
}

/// Resolves a valid thinkingLevel per model family:
/// - Gemini 4 (Hydrogen/Neon/Carbon) supports low, medium, high, xhigh (rejects minimal).
/// - Gemini 3.x supports minimal, low, medium, high (maps xhigh -> high).
/// - Legacy models omit thinkingConfig.
String resolveEffectiveThinkingLevel(String modelId, String requested) {
  final req = requested.trim().toLowerCase();
  if (isGemini4Model(modelId)) {
    if (req == 'low' || req == 'medium' || req == 'high' || req == 'xhigh') {
      return req;
    }
    return 'low';
  }
  if (isGemini3OrNewer(modelId)) {
    if (req == 'minimal' || req == 'low' || req == 'medium' || req == 'high') {
      return req;
    }
    if (req == 'xhigh') return 'high';
    return 'minimal';
  }
  return '';
}

/// Builds generationConfig respecting Gemini 4 & 3.x API rules.
Map<String, dynamic> buildGenerationConfig({
  required String modelId,
  String thinkingLevel = 'low',
  String mediaResolution = 'medium',
  bool includeThoughts = true,
}) {
  final safeModel = validateChatModelId(modelId);
  final isG4 = isGemini4Model(safeModel);
  final config = <String, dynamic>{
    // Gemini 4 shares maxOutputTokens across thinking + visible answer; keep >= 32K floor.
    'maxOutputTokens': isG4 ? 65536 : 16384,
  };

  if (isGemini3OrNewer(safeModel)) {
    final effLevel = resolveEffectiveThinkingLevel(safeModel, thinkingLevel);
    if (effLevel.isNotEmpty) {
      config['thinkingConfig'] = {
        'thinkingLevel': effLevel,
        'includeThoughts': includeThoughts,
      };
    }
    final mr = kMediaResolutionApiMap[mediaResolution.trim().toLowerCase()];
    if (mr != null) {
      config['mediaResolution'] = mr;
    }
  }
  return config;
}

class GeminiApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isDailyQuota;
  final bool isRateLimit;
  final int? retryAfterSeconds;
  final bool isOverloaded;

  const GeminiApiException(
    this.message, {
    this.statusCode,
    this.isDailyQuota = false,
    this.isRateLimit = false,
    this.retryAfterSeconds,
    this.isOverloaded = false,
  });

  @override
  String toString() => message;
}

GeminiApiException classifyHttpError(
  int statusCode,
  String rawBody, [
  Map<String, String> headers = const {},
]) {
  String detail = rawBody.trim();
  try {
    final parsed = jsonDecode(rawBody);
    if (parsed is Map && parsed['error'] is Map) {
      final errMsg = parsed['error']['message'];
      if (errMsg is String && errMsg.trim().isNotEmpty) {
        detail = errMsg.trim();
      }
    }
  } catch (_) {}
  if (detail.length > 320) detail = '${detail.substring(0, 320)}…';

  if (statusCode == 401 || statusCode == 403) {
    return GeminiApiException(
      'Invalid or unauthorized Gemini API key (HTTP $statusCode): $detail',
      statusCode: statusCode,
    );
  }
  if (statusCode == 404) {
    return GeminiApiException(
      'Model not found or unavailable for this API key (HTTP 404): $detail',
      statusCode: statusCode,
    );
  }
  if (statusCode == 429) {
    final combined = '$rawBody $detail';
    final isDaily = _kDailyQuotaRe.hasMatch(combined);
    int? retrySec;
    final ra = headers['retry-after'] ?? headers['Retry-After'];
    if (ra != null) {
      retrySec = double.tryParse(ra.trim())?.ceil();
    }
    if (retrySec == null) {
      final m = _kRetryInRe.firstMatch(combined);
      if (m != null) {
        retrySec = double.tryParse(m.group(1)!)?.ceil();
      }
    }
    return GeminiApiException(
      isDaily
          ? 'Daily quota (RPD/TPD) reached (HTTP 429): $detail'
          : 'Rate limit reached (HTTP 429)${retrySec != null ? ' — retry in ${retrySec}s' : ''}: $detail',
      statusCode: 429,
      isDailyQuota: isDaily,
      isRateLimit: !isDaily,
      retryAfterSeconds: retrySec,
    );
  }
  if (statusCode == 503 || statusCode == 500 || statusCode == 504) {
    return GeminiApiException(
      'Gemini server temporarily overloaded (HTTP $statusCode): $detail',
      statusCode: statusCode,
      isOverloaded: true,
    );
  }
  return GeminiApiException(
    'Gemini API error (HTTP $statusCode): $detail',
    statusCode: statusCode,
  );
}

class GeminiStreamEvent {
  final String textDelta;
  final String thoughtDelta;
  final TokenUsage? usage;
  final List<GroundingSource> groundingSources;
  final String? finishReason;

  const GeminiStreamEvent({
    this.textDelta = '',
    this.thoughtDelta = '',
    this.usage,
    this.groundingSources = const [],
    this.finishReason,
  });

  bool get isEmpty =>
      textDelta.isEmpty &&
      thoughtDelta.isEmpty &&
      usage == null &&
      groundingSources.isEmpty &&
      finishReason == null;
}

/// Parses a single SSE `data:` JSON payload from `streamGenerateContent?alt=sse`.
GeminiStreamEvent? parseSseDataPayload(String jsonPayload) {
  final trimmed = jsonPayload.trim();
  if (trimmed.isEmpty || trimmed == '[DONE]') return null;
  final decoded = jsonDecode(trimmed);
  if (decoded is! Map<String, dynamic>) return null;

  final textBuf = StringBuffer();
  final thoughtBuf = StringBuffer();
  final sources = <GroundingSource>[];
  String? finishReason;

  final candidates = decoded['candidates'];
  if (candidates is List && candidates.isNotEmpty) {
    final cand = candidates.first;
    if (cand is Map<String, dynamic>) {
      final fr = cand['finishReason'];
      if (fr is String && fr.isNotEmpty) finishReason = fr;

      final content = cand['content'];
      if (content is Map<String, dynamic>) {
        final parts = content['parts'];
        if (parts is List) {
          for (final p in parts) {
            if (p is! Map<String, dynamic>) continue;
            final txt = p['text'];
            if (txt is! String || txt.isEmpty) continue;
            if (p['thought'] == true) {
              thoughtBuf.write(txt);
            } else {
              textBuf.write(txt);
            }
          }
        }
      }

      final gm = cand['groundingMetadata'];
      if (gm is Map<String, dynamic>) {
        final chunks = gm['groundingChunks'];
        if (chunks is List) {
          for (final c in chunks) {
            if (c is Map<String, dynamic> && c['web'] is Map<String, dynamic>) {
              final web = c['web'] as Map<String, dynamic>;
              final uri = (web['uri'] as String?) ?? '';
              final title = (web['title'] as String?) ?? uri;
              if (uri.isNotEmpty) {
                sources.add(GroundingSource(title: title, uri: uri));
              }
            }
          }
        }
      }
    }
  }

  TokenUsage? usage;
  final um = decoded['usageMetadata'];
  if (um is Map<String, dynamic>) {
    usage = TokenUsage.fromApiMetadata(um);
  }

  final ev = GeminiStreamEvent(
    textDelta: textBuf.toString(),
    thoughtDelta: thoughtBuf.toString(),
    usage: usage,
    groundingSources: sources,
    finishReason: finishReason,
  );
  return ev.isEmpty ? null : ev;
}

/// Converts a raw HTTP SSE byte stream into structured [GeminiStreamEvent] chunks,
/// safely handling multi-byte UTF-8 Bengali characters split across TCP frames.
Stream<GeminiStreamEvent> parseSseByteStream(
  Stream<List<int>> byteStream,
) async* {
  final lineStream = byteStream.transform(utf8.decoder).transform(const LineSplitter());
  final dataLines = <String>[];

  await for (final line in lineStream) {
    if (line.isEmpty) {
      if (dataLines.isNotEmpty) {
        final payload = dataLines.join('\n');
        dataLines.clear();
        try {
          final ev = parseSseDataPayload(payload);
          if (ev != null) yield ev;
        } catch (_) {
          // Ignore malformed keep-alive fragments
        }
      }
      continue;
    }
    if (line.startsWith('data:')) {
      dataLines.add(line.substring(5).trimLeft());
    }
  }

  if (dataLines.isNotEmpty) {
    final payload = dataLines.join('\n');
    try {
      final ev = parseSseDataPayload(payload);
      if (ev != null) yield ev;
    } catch (_) {}
  }
}

class GeminiApiService {
  final http.Client Function() _clientFactory;

  GeminiApiService({http.Client Function()? clientFactory})
      : _clientFactory = clientFactory ?? http.Client.new;

  /// Fetches live `generateContent` models enabled for the user's API key.
  Future<List<ModelInfo>> fetchAvailableModels(String apiKey) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const GeminiApiException('Please enter your Gemini API key first.');
    }
    final client = _clientFactory();
    try {
      final uri = Uri.parse('$_kApiBase/v1beta/models?pageSize=100');
      final resp = await client.get(
        uri,
        headers: {'x-goog-api-key': key},
      ).timeout(const Duration(seconds: 25));

      if (resp.statusCode != 200) {
        throw classifyHttpError(resp.statusCode, resp.body, resp.headers);
      }

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final rawModels = (data['models'] as List?) ?? const [];
      final knownById = {for (final m in kDefaultModels) m.id: m};
      final out = <ModelInfo>[];

      for (final item in rawModels) {
        if (item is! Map<String, dynamic>) continue;
        final methods = ((item['supportedGenerationMethods'] as List?) ?? const [])
            .whereType<String>()
            .toList();
        if (!methods.contains('generateContent')) continue;

        final fullName = (item['name'] as String?) ?? '';
        final id = fullName.startsWith('models/')
            ? fullName.substring(7)
            : fullName;
        if (!id.startsWith('gemini-') || _kExcludeModelRe.hasMatch(id)) {
          continue;
        }

        final preset = knownById[id];
        if (preset != null) {
          out.add(preset);
          continue;
        }

        final displayName =
            ((item['displayName'] as String?) ?? id).trim();
        final desc = ((item['description'] as String?) ?? id)
            .trim()
            .split('\n')
            .first;
        final shortDesc =
            desc.length > 100 ? '${desc.substring(0, 100)}…' : desc;
        final isG4 = isGemini4Model(id);
        final isPaidOnly = id.contains('carbon') ||
            id.contains('neon') ||
            id.contains('pro');

        out.add(
          ModelInfo(
            id: id,
            label: displayName,
            noteBn: shortDesc,
            noteEn: shortDesc,
            isFreeTier: !isPaidOnly,
            isGemini4: isG4,
            supportsXHigh: isG4,
          ),
        );
      }

      out.sort((a, b) {
        int score(ModelInfo m) {
          if (m.id == 'gemini-4-hydrogen') return 0;
          if (m.id == 'gemini-3.5-flash-lite') return 1;
          if (m.id == 'gemini-3.8-flash') return 2;
          if (m.id == 'gemini-3.6-flash') return 3;
          if (m.id == 'gemini-4-neon') return 4;
          if (m.id == 'gemini-4-carbon') return 5;
          return m.isFreeTier ? 10 : 20;
        }

        final sa = score(a);
        final sb = score(b);
        if (sa != sb) return sa.compareTo(sb);
        return a.id.compareTo(b.id);
      });

      return out;
    } on TimeoutException {
      throw const GeminiApiException(
        'Timed out connecting to Google Gemini API. Check your internet connection.',
      );
    } finally {
      client.close();
    }
  }

  /// Uploads a large attachment (> 15 MB) via Gemini Files API resumable protocol.
  Future<String> uploadFileToGeminiFilesApi({
    required File file,
    required String mimeType,
    required String displayName,
    required String apiKey,
    http.Client? client,
  }) async {
    final ownClient = client == null;
    final c = client ?? _clientFactory();
    try {
      final bytes = await file.readAsBytes();
      final initUri = Uri.parse('$_kApiBase/upload/v1beta/files');
      final initResp = await c.post(
        initUri,
        headers: {
          'x-goog-api-key': apiKey.trim(),
          'X-Goog-Upload-Protocol': 'resumable',
          'X-Goog-Upload-Command': 'start',
          'X-Goog-Upload-Header-Content-Length': '${bytes.length}',
          'X-Goog-Upload-Header-Content-Type': mimeType,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'file': {'display_name': displayName},
        }),
      );
      if (initResp.statusCode < 200 || initResp.statusCode >= 300) {
        throw classifyHttpError(
          initResp.statusCode,
          initResp.body,
          initResp.headers,
        );
      }
      final uploadUrl = initResp.headers['x-goog-upload-url'];
      if (uploadUrl == null || uploadUrl.isEmpty) {
        throw const GeminiApiException(
          'Gemini Files API did not return an upload URL.',
        );
      }

      final upResp = await c.post(
        Uri.parse(uploadUrl),
        headers: {
          'Content-Length': '${bytes.length}',
          'X-Goog-Upload-Offset': '0',
          'X-Goog-Upload-Command': 'upload, finalize',
        },
        body: bytes,
      );
      if (upResp.statusCode < 200 || upResp.statusCode >= 300) {
        throw classifyHttpError(upResp.statusCode, upResp.body, upResp.headers);
      }

      final parsed = jsonDecode(upResp.body) as Map<String, dynamic>;
      final fileObj = (parsed['file'] as Map<String, dynamic>?) ?? parsed;
      final fileUri = (fileObj['uri'] as String?) ?? '';
      final fileName = (fileObj['name'] as String?) ?? '';
      if (fileUri.isEmpty) {
        throw const GeminiApiException('Gemini Files API returned no file URI.');
      }

      // Poll briefly if file state is still PROCESSING (e.g. large PDF/audio)
      var state = (fileObj['state'] as String?) ?? 'ACTIVE';
      for (var i = 0; i < 15 && state == 'PROCESSING' && fileName.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        final pollResp = await c.get(
          Uri.parse('$_kApiBase/v1beta/$fileName'),
          headers: {'x-goog-api-key': apiKey.trim()},
        );
        if (pollResp.statusCode == 200) {
          final pd = jsonDecode(pollResp.body) as Map<String, dynamic>;
          state = (pd['state'] as String?) ?? 'ACTIVE';
          if (state == 'FAILED') {
            throw const GeminiApiException(
              'Gemini Files API failed to process the uploaded file.',
            );
          }
        }
      }

      return fileUri;
    } finally {
      if (ownClient) c.close();
    }
  }

  /// Builds Gemini REST `contents` from local chat history.
  Future<List<Map<String, dynamic>>> buildContentsPayload({
    required List<ChatMessage> history,
    required String apiKey,
    void Function(String messageId, ChatAttachment updated)? onAttachmentUploaded,
    void Function()? onStartLargeUpload,
    http.Client? client,
  }) async {
    final contents = <Map<String, dynamic>>[];

    for (final msg in history) {
      if (msg.isModel && msg.hasError && msg.text.trim().isEmpty) {
        continue;
      }
      final parts = <Map<String, dynamic>>[];

      for (final att in msg.attachments) {
        final file = File(att.path);
        if (att.hasValidUploadedUri) {
          parts.add({
            'file_data': {
              'mime_type': att.mimeType,
              'file_uri': att.uploadedFileUri,
            },
          });
          continue;
        }
        if (!await file.exists()) {
          parts.add({'text': '[Attachment unavailable on disk: ${att.name}]'});
          continue;
        }
        final len = await file.length();
        if (len > kMaxAttachmentBytes) {
          throw GeminiApiException(
            'Attachment "${att.name}" exceeds the 50 MB limit.',
          );
        }
        if (len <= kInlineFileLimitBytes) {
          final bytes = await file.readAsBytes();
          parts.add({
            'inline_data': {
              'mime_type': att.mimeType,
              'data': base64Encode(bytes),
            },
          });
        } else {
          onStartLargeUpload?.call();
          final uploadedUri = await uploadFileToGeminiFilesApi(
            file: file,
            mimeType: att.mimeType,
            displayName: att.name,
            apiKey: apiKey,
            client: client,
          );
          final updated = att.copyWith(
            uploadedFileUri: uploadedUri,
            uploadedAtMs: DateTime.now().millisecondsSinceEpoch,
          );
          onAttachmentUploaded?.call(msg.id, updated);
          parts.add({
            'file_data': {
              'mime_type': att.mimeType,
              'file_uri': uploadedUri,
            },
          });
        }
      }

      if (msg.text.isNotEmpty) {
        parts.add({'text': msg.text});
      }
      if (parts.isEmpty) continue;

      contents.add({
        'role': msg.isUser ? 'user' : 'model',
        'parts': parts,
      });
    }
    return contents;
  }

  /// Streams a response from Gemini (`streamGenerateContent?alt=sse`).
  /// Pass an [activeClient] so callers can cancel mid-stream by calling `activeClient.close()`.
  Stream<GeminiStreamEvent> streamChat({
    required String apiKey,
    required String modelId,
    required List<ChatMessage> history,
    String systemInstruction = '',
    String thinkingLevel = 'low',
    String mediaResolution = 'medium',
    bool includeThoughts = true,
    bool useGoogleSearch = false,
    void Function(String messageId, ChatAttachment updated)? onAttachmentUploaded,
    void Function()? onStartLargeUpload,
    http.Client? activeClient,
  }) async* {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const GeminiApiException('Gemini API key is required.');
    }
    final safeModel = validateChatModelId(modelId);
    final ownClient = activeClient == null;
    final client = activeClient ?? _clientFactory();

    try {
      final contents = await buildContentsPayload(
        history: history,
        apiKey: key,
        onAttachmentUploaded: onAttachmentUploaded,
        onStartLargeUpload: onStartLargeUpload,
        client: client,
      );

      final genConfig = buildGenerationConfig(
        modelId: safeModel,
        thinkingLevel: thinkingLevel,
        mediaResolution: mediaResolution,
        includeThoughts: includeThoughts,
      );

      var enableSearch = useGoogleSearch;
      final endpoint = Uri.parse(
        '$_kApiBase/v1beta/models/$safeModel:streamGenerateContent?alt=sse',
      );

      // Selective HTTP 400 fallback + 1 transient HTTP 503 retry
      for (var attempt = 0; attempt < 4; attempt++) {
        final payload = <String, dynamic>{
          'contents': contents,
          'generationConfig': genConfig,
        };
        if (systemInstruction.trim().isNotEmpty) {
          payload['systemInstruction'] = {
            'parts': [
              {'text': systemInstruction.trim()},
            ],
          };
        }
        if (enableSearch) {
          payload['tools'] = [
            {'google_search': <String, dynamic>{}},
          ];
        }

        final req = http.Request('POST', endpoint)
          ..headers['Content-Type'] = 'application/json'
          ..headers['x-goog-api-key'] = key
          ..body = jsonEncode(payload);

        final streamed = await client.send(req);
        if (streamed.statusCode == 200) {
          yield* parseSseByteStream(streamed.stream);
          return;
        }

        final errBody = await streamed.stream.bytesToString();
        final low = errBody.toLowerCase();

        if (streamed.statusCode == 400 && attempt < 3) {
          if (enableSearch &&
              (low.contains('google_search') ||
                  low.contains('grounding') ||
                  low.contains('tool') ||
                  low.contains('search'))) {
            enableSearch = false;
            continue;
          }
          if (genConfig.containsKey('mediaResolution') &&
              (low.contains('mediaresolution') ||
                  low.contains('media_resolution'))) {
            genConfig.remove('mediaResolution');
            continue;
          }
          if (genConfig.containsKey('thinkingConfig') &&
              low.contains('thinking')) {
            final tc = Map<String, dynamic>.from(
              genConfig['thinkingConfig'] as Map,
            );
            if (tc['thinkingLevel'] == 'xhigh') {
              tc['thinkingLevel'] = 'high';
              genConfig['thinkingConfig'] = tc;
            } else if (tc['thinkingLevel'] == 'minimal') {
              tc['thinkingLevel'] = 'low';
              genConfig['thinkingConfig'] = tc;
            } else if (tc['includeThoughts'] == true &&
                low.contains('includethoughts')) {
              tc.remove('includeThoughts');
              genConfig['thinkingConfig'] = tc;
            } else {
              genConfig.remove('thinkingConfig');
            }
            continue;
          }
        }

        if (streamed.statusCode == 503 && attempt == 0) {
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }

        throw classifyHttpError(streamed.statusCode, errBody, streamed.headers);
      }
    } finally {
      if (ownClient) client.close();
    }
  }
}
