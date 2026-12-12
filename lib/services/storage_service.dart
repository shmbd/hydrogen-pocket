import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/gemini_models.dart';

class StorageService {
  static const _kApiKeyStorageKey = 'hydrogen_pocket_gemini_api_key';
  static const _kSettingsPrefsKey = 'hydrogen_pocket_settings_v1';

  final FlutterSecureStorage _secureStorage;
  final Directory? overrideDir;
  String? _inMemoryApiKey;
  final bool useMemoryOnly;

  StorageService({
    FlutterSecureStorage? secureStorage,
    this.overrideDir,
    this.useMemoryOnly = false,
  }) : _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  Future<Directory> _baseDir() async {
    if (overrideDir != null) {
      if (!await overrideDir!.exists()) {
        await overrideDir!.create(recursive: true);
      }
      return overrideDir!;
    }
    return getApplicationDocumentsDirectory();
  }

  Future<String> readApiKey() async {
    if (useMemoryOnly) return _inMemoryApiKey ?? '';
    try {
      final v = await _secureStorage.read(key: _kApiKeyStorageKey);
      return (v ?? '').trim();
    } catch (_) {
      return _inMemoryApiKey ?? '';
    }
  }

  Future<void> saveApiKey(String key) async {
    final clean = key.trim();
    _inMemoryApiKey = clean;
    if (useMemoryOnly) return;
    if (clean.isEmpty) {
      await _secureStorage.delete(key: _kApiKeyStorageKey);
    } else {
      await _secureStorage.write(key: _kApiKeyStorageKey, value: clean);
    }
  }

  Future<void> clearApiKey() => saveApiKey('');

  Future<AppSettings> loadSettings() async {
    if (useMemoryOnly) return const AppSettings();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSettingsPrefsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppSettings.fromJson(map);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    if (useMemoryOnly) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSettingsPrefsKey, jsonEncode(settings.toJson()));
  }

  Future<File> _chatsFile() async {
    final dir = await _baseDir();
    return File('${dir.path}/chats_v1.json');
  }

  Future<List<ChatSession>> loadSessions() async {
    if (useMemoryOnly && overrideDir == null) return [];
    final f = await _chatsFile();
    if (!await f.exists()) return [];
    try {
      final raw = await f.readAsString();
      if (raw.trim().isEmpty) return [];
      final sessions = ChatSession.decodeList(raw);
      sessions.sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.updatedAtMs.compareTo(a.updatedAtMs);
      });
      return sessions;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSessions(List<ChatSession> sessions) async {
    if (useMemoryOnly && overrideDir == null) return;
    final f = await _chatsFile();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(ChatSession.encodeList(sessions), flush: true);
    await tmp.rename(f.path);
  }

  /// Copies a user-picked attachment into app-private storage so temporary OS
  /// picker caches never disappear mid-conversation.
  Future<ChatAttachment> persistPickedFile({
    required String sourcePath,
    required String displayName,
    required String mimeType,
    required String id,
  }) async {
    final src = File(sourcePath);
    final dir = await _baseDir();
    final attDir = Directory('${dir.path}/attachments');
    if (!await attDir.exists()) {
      await attDir.create(recursive: true);
    }
    final safeName = displayName.replaceAll(RegExp(r'[^a-zA-Z0-9._\-\u0980-\u09FF]'), '_');
    final destPath = '${attDir.path}/${id}_$safeName';
    final copied = await src.copy(destPath);
    final size = await copied.length();
    return ChatAttachment(
      id: id,
      name: displayName,
      mimeType: mimeType,
      path: copied.path,
      sizeBytes: size,
    );
  }

  Future<void> deleteAttachmentFiles(List<ChatAttachment> attachments) async {
    for (final a in attachments) {
      try {
        final f = File(a.path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  Future<void> clearAllChats() async {
    if (useMemoryOnly && overrideDir == null) return;
    final f = await _chatsFile();
    if (await f.exists()) await f.delete();
    final dir = await _baseDir();
    final attDir = Directory('${dir.path}/attachments');
    if (await attDir.exists()) {
      await attDir.delete(recursive: true);
    }
  }

  static String exportSessionToMarkdown(ChatSession session) {
    final buf = StringBuffer();
    buf.writeln('# ${session.title}');
    buf.writeln();
    buf.writeln('- **Model:** `${session.modelId}`');
    buf.writeln('- **Thinking:** `${session.thinkingLevel}` | **Media Detail:** `${session.mediaResolution}`');
    if (!session.totalUsage.isEmpty) {
      buf.writeln('- **Total Usage:** ${session.totalUsage.formatCompact()}');
    }
    if (session.systemInstruction.trim().isNotEmpty) {
      buf.writeln();
      buf.writeln('> **System Instruction:** ${session.systemInstruction.trim()}');
    }
    buf.writeln();
    buf.writeln('---');
    buf.writeln();

    for (final m in session.messages) {
      final header = m.isUser
          ? '## User'
          : '## Assistant${m.modelUsed != null ? ' (`${m.modelUsed}`)' : ''}';
      buf.writeln(header);
      buf.writeln();
      if (m.attachments.isNotEmpty) {
        for (final a in m.attachments) {
          buf.writeln(
            '- Attachment: `${a.name}` (${a.mimeType}, ${ChatAttachment.formatBytes(a.sizeBytes)})',
          );
        }
        buf.writeln();
      }
      if (m.thought.trim().isNotEmpty) {
        buf.writeln('<details>');
        buf.writeln('<summary>Thought Process</summary>');
        buf.writeln();
        buf.writeln(m.thought.trim());
        buf.writeln();
        buf.writeln('</details>');
        buf.writeln();
      }
      if (m.text.trim().isNotEmpty) {
        buf.writeln(m.text.trim());
        buf.writeln();
      }
      if (m.groundingSources.isNotEmpty) {
        buf.writeln('**Sources:**');
        for (final s in m.groundingSources) {
          buf.writeln('- [${s.title}](${s.uri})');
        }
        buf.writeln();
      }
      if (m.usage != null && !m.usage!.isEmpty) {
        buf.writeln('*Usage: ${m.usage!.formatCompact()}*');
        buf.writeln();
      }
    }
    return buf.toString();
  }
}
