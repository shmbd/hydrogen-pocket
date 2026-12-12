import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../l10n/strings.dart';
import '../models/gemini_models.dart';
import '../services/gemini_api.dart';
import '../services/storage_service.dart';
import '../widgets/message_bubble.dart';
import '../widgets/model_picker_sheet.dart';
import '../widgets/params_sheet.dart';
import 'settings_screen.dart';

const _uuid = Uuid();

class ChatScreen extends StatefulWidget {
  final StorageService storage;
  final GeminiApiService api;
  final AppSettings settings;
  final Future<void> Function(AppSettings updated) onUpdateSettings;

  const ChatScreen({
    super.key,
    required this.storage,
    required this.api,
    required this.settings,
    required this.onUpdateSettings,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  String _apiKey = '';
  List<ModelInfo> _availableModels = List<ModelInfo>.from(kDefaultModels);
  List<ChatSession> _sessions = [];
  String? _activeSessionId;
  final List<ChatAttachment> _pendingAttachments = [];

  bool _loaded = false;
  bool _isStreaming = false;
  bool _isUploadingLarge = false;
  String? _streamingMessageId;
  bool _isThinkingNow = false;
  http.Client? _activeHttpClient;
  bool _userScrolledUp = false;

  AppStrings get _s => AppStrings(widget.settings.language);

  ChatSession? get _activeSession {
    if (_activeSessionId == null) return null;
    for (final s in _sessions) {
      if (s.id == _activeSessionId) return s;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScrollChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _activeHttpClient?.close();
    _inputCtrl.dispose();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScrollChanged() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    _userScrolledUp = (pos.maxScrollExtent - pos.pixels) > 90;
  }

  void _scrollToBottom({bool force = false}) {
    if (!_scrollCtrl.hasClients) return;
    if (_userScrolledUp && !force) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _bootstrap() async {
    final key = await widget.storage.readApiKey();
    final sessions = await widget.storage.loadSessions();
    if (!mounted) return;
    setState(() {
      _apiKey = key;
      _sessions = sessions;
      if (sessions.isNotEmpty) {
        _activeSessionId = sessions.first.id;
      } else {
        final fresh = _createFreshSession();
        _sessions = [fresh];
        _activeSessionId = fresh.id;
      }
      _loaded = true;
    });
  }

  ChatSession _createFreshSession() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final cfg = widget.settings;
    return ChatSession(
      id: _uuid.v4(),
      title: _s.newChat,
      modelId: cfg.defaultModel,
      systemInstruction: cfg.defaultSystemInstruction,
      thinkingLevel: resolveEffectiveThinkingLevel(
        cfg.defaultModel,
        cfg.defaultThinkingLevel,
      ),
      mediaResolution: cfg.defaultMediaResolution,
      includeThoughts: cfg.defaultIncludeThoughts,
      useGoogleSearch: cfg.defaultGoogleSearch,
      createdAtMs: now,
      updatedAtMs: now,
    );
  }

  void _startNewChat() {
    if (_isStreaming) _stopGeneration();
    final fresh = _createFreshSession();
    setState(() {
      _sessions = [fresh, ..._sessions];
      _activeSessionId = fresh.id;
      _pendingAttachments.clear();
      _inputCtrl.clear();
    });
    _persistSessions();
  }

  void _replaceSession(ChatSession updated, {bool persist = true}) {
    final idx = _sessions.indexWhere((s) => s.id == updated.id);
    if (idx >= 0) {
      _sessions[idx] = updated;
    } else {
      _sessions.insert(0, updated);
    }
    _sessions.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAtMs.compareTo(a.updatedAtMs);
    });
    if (persist) {
      _persistSessions();
    }
  }

  Future<void> _persistSessions() async {
    await widget.storage.saveSessions(_sessions);
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          initialApiKey: _apiKey,
          settings: widget.settings,
          availableModels: _availableModels,
          onSaveApiKey: (k) async {
            await widget.storage.saveApiKey(k);
            if (mounted) setState(() => _apiKey = k);
          },
          onFetchModels: _fetchAndCacheLiveModels,
          onUpdateSettings: widget.onUpdateSettings,
          onClearAllChats: () async {
            await widget.storage.clearAllChats();
            if (!mounted) return;
            final fresh = _createFreshSession();
            setState(() {
              _sessions = [fresh];
              _activeSessionId = fresh.id;
            });
          },
        ),
      ),
    );
  }

  Future<List<ModelInfo>> _fetchAndCacheLiveModels([String? overrideKey]) async {
    final key = (overrideKey ?? _apiKey).trim();
    final fetched = await widget.api.fetchAvailableModels(key);
    if (fetched.isNotEmpty && mounted) {
      setState(() => _availableModels = fetched);
    }
    return fetched;
  }

  Future<void> _openModelPicker() async {
    final session = _activeSession;
    if (session == null) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ModelPickerSheet(
        currentModelId: session.modelId,
        models: _availableModels,
        strings: _s,
        hasApiKey: _apiKey.isNotEmpty,
        onFetchLiveModels: () => _fetchAndCacheLiveModels(),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final updated = session.copyWith(
      modelId: picked,
      thinkingLevel:
          resolveEffectiveThinkingLevel(picked, session.thinkingLevel),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _replaceSession(updated));
  }

  Future<void> _openParamsSheet() async {
    final session = _activeSession;
    if (session == null) return;
    final res = await showModalBottomSheet<SessionParamsResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ParamsSheet(session: session, strings: _s),
    );
    if (res == null || !mounted) return;
    final updated = session.copyWith(
      thinkingLevel: res.thinkingLevel,
      mediaResolution: res.mediaResolution,
      includeThoughts: res.includeThoughts,
      useGoogleSearch: res.useGoogleSearch,
      systemInstruction: res.systemInstruction,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _replaceSession(updated));
  }

  Future<void> _showAttachMenu() async {
    final s = _s;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(s.attachCamera),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.attachGallery),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(s.attachPdfOrFile),
              onTap: () => Navigator.of(ctx).pop('file'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null) return;
    try {
      if (choice == 'camera') {
        final photo = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 88,
          maxWidth: 2048,
        );
        if (photo != null) {
          await _addPickedPath(photo.path, photo.name);
        }
      } else if (choice == 'gallery') {
        final images = await _imagePicker.pickMultiImage(
          imageQuality: 88,
          maxWidth: 2048,
        );
        for (final img in images) {
          await _addPickedPath(img.path, img.name);
        }
      } else if (choice == 'file') {
        final picked = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const [
            'pdf',
            'txt',
            'md',
            'csv',
            'json',
            'py',
            'dart',
            'js',
            'ts',
            'html',
            'css',
            'xml',
            'mp3',
            'wav',
            'm4a',
            'ogg',
            'png',
            'jpg',
            'jpeg',
            'webp',
          ],
        );
        for (final pf in picked) {
          if (pf.path != null) {
            await _addPickedPath(pf.path!, pf.name);
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _addPickedPath(String path, String name) async {
    final mime = lookupMimeType(name) ??
        lookupMimeType(path) ??
        (name.toLowerCase().endsWith('.pdf')
            ? 'application/pdf'
            : 'text/plain');
    final file = File(path);
    if (!await file.exists()) return;
    final len = await file.length();
    if (len > kMaxAttachmentBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _s.isBn
                ? 'ফাইলটি ৫০ MB-এর বেশি — ছোট ফাইল নির্বাচন করুন।'
                : 'File exceeds 50 MB limit.',
          ),
        ),
      );
      return;
    }
    final saved = await widget.storage.persistPickedFile(
      sourcePath: path,
      displayName: name,
      mimeType: mime,
      id: _uuid.v4().substring(0, 8),
    );
    if (!mounted) return;
    setState(() => _pendingAttachments.add(saved));
  }

  void _stopGeneration() {
    _activeHttpClient?.close();
    _activeHttpClient = null;
    if (mounted) {
      setState(() {
        _isStreaming = false;
        _isUploadingLarge = false;
        _isThinkingNow = false;
        _streamingMessageId = null;
      });
    }
    _persistSessions();
  }

  String _autoTitle(String prompt, List<ChatAttachment> attachments) {
    final cleaned = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isNotEmpty) {
      return cleaned.length > 42 ? '${cleaned.substring(0, 42)}…' : cleaned;
    }
    if (attachments.isNotEmpty) {
      return attachments.first.name;
    }
    return _s.newChat;
  }

  Future<void> _sendMessage({String? overrideText}) async {
    if (_isStreaming) return;
    final session = _activeSession;
    if (session == null) return;

    if (_apiKey.trim().isEmpty) {
      await _openSettings();
      return;
    }

    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty && _pendingAttachments.isEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: 'user',
      text: text,
      attachments: List<ChatAttachment>.from(_pendingAttachments),
      timestampMs: now,
    );

    final newTitle = session.messages.isEmpty
        ? _autoTitle(text, userMsg.attachments)
        : session.title;

    final updated = session.copyWith(
      title: newTitle,
      messages: [...session.messages, userMsg],
      updatedAtMs: now,
    );

    setState(() {
      _inputCtrl.clear();
      _pendingAttachments.clear();
      _replaceSession(updated);
      _userScrolledUp = false;
    });
    _scrollToBottom(force: true);
    await _runAssistantReply(updated);
  }

  Future<void> _runAssistantReply(
    ChatSession session, {
    String? overrideModelId,
  }) async {
    final modelToUse = overrideModelId ?? session.modelId;
    final now = DateTime.now().millisecondsSinceEpoch;
    final assistantId = _uuid.v4();
    final placeholder = ChatMessage(
      id: assistantId,
      role: 'model',
      text: '',
      thought: '',
      modelUsed: modelToUse,
      timestampMs: now,
    );

    var working = session.copyWith(
      modelId: modelToUse,
      messages: [...session.messages, placeholder],
      updatedAtMs: now,
    );

    final client = http.Client();
    setState(() {
      _activeHttpClient = client;
      _isStreaming = true;
      _isUploadingLarge = false;
      _streamingMessageId = assistantId;
      _isThinkingNow = false;
      _replaceSession(working, persist: false);
    });
    _scrollToBottom(force: true);

    final historyToSend = List<ChatMessage>.from(session.messages);
    final textBuf = StringBuffer();
    final thoughtBuf = StringBuffer();
    TokenUsage? lastUsage;
    final sources = <GroundingSource>[];
    final seenUris = <String>{};

    void patchAssistant(ChatMessage Function(ChatMessage cur) updater) {
      final curSession = _activeSession;
      if (curSession == null || curSession.id != working.id) return;
      final msgs = List<ChatMessage>.from(curSession.messages);
      final i = msgs.indexWhere((m) => m.id == assistantId);
      if (i < 0) return;
      msgs[i] = updater(msgs[i]);
      working = curSession.copyWith(
        messages: msgs,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      _replaceSession(working, persist: false);
    }

    try {
      final stream = widget.api.streamChat(
        apiKey: _apiKey,
        modelId: modelToUse,
        history: historyToSend,
        systemInstruction: working.systemInstruction,
        thinkingLevel: working.thinkingLevel,
        mediaResolution: working.mediaResolution,
        includeThoughts: working.includeThoughts,
        useGoogleSearch: working.useGoogleSearch,
        activeClient: client,
        onStartLargeUpload: () {
          if (mounted) setState(() => _isUploadingLarge = true);
        },
        onAttachmentUploaded: (msgId, updatedAtt) {
          if (!mounted) return;
          final curSession = _activeSession;
          if (curSession == null || curSession.id != working.id) return;
          final msgs = curSession.messages.map((m) {
            if (m.id != msgId) return m;
            return m.copyWith(
              attachments: m.attachments
                  .map((a) => a.id == updatedAtt.id ? updatedAtt : a)
                  .toList(),
            );
          }).toList();
          working = curSession.copyWith(messages: msgs);
          _replaceSession(working, persist: true);
        },
      );

      await for (final ev in stream) {
        if (!mounted || !_isStreaming) break;
        if (_isUploadingLarge) _isUploadingLarge = false;
        if (ev.thoughtDelta.isNotEmpty) {
          thoughtBuf.write(ev.thoughtDelta);
        }
        if (ev.textDelta.isNotEmpty) {
          textBuf.write(ev.textDelta);
        }
        if (ev.usage != null) lastUsage = ev.usage;
        for (final src in ev.groundingSources) {
          if (seenUris.add(src.uri)) sources.add(src);
        }

        setState(() {
          _isThinkingNow =
              thoughtBuf.isNotEmpty && textBuf.isEmpty;
          patchAssistant(
            (m) => m.copyWith(
              text: textBuf.toString(),
              thought: thoughtBuf.toString(),
              usage: lastUsage,
              groundingSources: List<GroundingSource>.from(sources),
            ),
          );
        });
        _scrollToBottom();
      }
    } on GeminiApiException catch (e) {
      if (mounted && _isStreaming) {
        setState(() {
          patchAssistant(
            (m) => m.copyWith(
              errorMessage: e.message,
              isQuotaError: e.isDailyQuota,
              isRateLimitError: e.isRateLimit,
              retryAfterSeconds: e.retryAfterSeconds,
            ),
          );
        });
      }
    } on FormatException catch (e) {
      if (mounted && _isStreaming) {
        setState(() {
          patchAssistant((m) => m.copyWith(errorMessage: e.message));
        });
      }
    } catch (e) {
      // Ignore client cancellation errors when user tapped Stop
      if (mounted && _isStreaming) {
        setState(() {
          patchAssistant((m) => m.copyWith(errorMessage: e.toString()));
        });
      }
    } finally {
      client.close();
      if (_activeHttpClient == client) {
        _activeHttpClient = null;
      }
      if (mounted) {
        setState(() {
          _isStreaming = false;
          _isUploadingLarge = false;
          _isThinkingNow = false;
          _streamingMessageId = null;
        });
      }
      await _persistSessions();
    }
  }

  Future<void> _regenerateFromAssistant(
    ChatMessage assistantMsg, {
    String? overrideModelId,
  }) async {
    if (_isStreaming) return;
    final session = _activeSession;
    if (session == null) return;
    final idx = session.messages.indexWhere((m) => m.id == assistantMsg.id);
    if (idx < 0) return;
    final trimmed = session.copyWith(
      messages: session.messages.sublist(0, idx),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _replaceSession(trimmed));
    await _runAssistantReply(trimmed, overrideModelId: overrideModelId);
  }

  Future<void> _editUserMessage(ChatMessage userMsg) async {
    if (_isStreaming) return;
    final session = _activeSession;
    if (session == null) return;
    final idx = session.messages.indexWhere((m) => m.id == userMsg.id);
    if (idx < 0) return;

    final editCtrl = TextEditingController(text: userMsg.text);
    final edited = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_s.editAndResend),
        content: TextField(
          controller: editCtrl,
          minLines: 2,
          maxLines: 6,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(editCtrl.text.trim()),
            child: Text(_s.save),
          ),
        ],
      ),
    );
    editCtrl.dispose();
    if (edited == null || edited.isEmpty || !mounted) return;

    final prefix = session.messages.sublist(0, idx);
    final updatedUser = userMsg.copyWith(text: edited);
    final nextSession = session.copyWith(
      messages: [...prefix, updatedUser],
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _replaceSession(nextSession));
    await _runAssistantReply(nextSession);
  }

  Future<void> _renameSession(ChatSession session) async {
    final ctrl = TextEditingController(text: session.title);
    final nextTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_s.renameChat),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(_s.save),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nextTitle == null || nextTitle.isEmpty || !mounted) return;
    setState(() => _replaceSession(session.copyWith(title: nextTitle)));
  }

  Future<void> _deleteSession(ChatSession session) async {
    if (_activeSessionId == session.id && _isStreaming) {
      _stopGeneration();
    }
    for (final m in session.messages) {
      await widget.storage.deleteAttachmentFiles(m.attachments);
    }
    if (!mounted) return;
    setState(() {
      _sessions.removeWhere((s) => s.id == session.id);
      if (_sessions.isEmpty) {
        final fresh = _createFreshSession();
        _sessions = [fresh];
        _activeSessionId = fresh.id;
      } else if (_activeSessionId == session.id) {
        _activeSessionId = _sessions.first.id;
      }
    });
    await _persistSessions();
  }

  Future<void> _shareSession(ChatSession session) async {
    final mdText = StorageService.exportSessionToMarkdown(session);
    await SharePlus.instance.share(
      ShareParams(text: mdText, subject: session.title),
    );
  }

  String _shortModelLabel(String modelId) {
    for (final m in _availableModels) {
      if (m.id == modelId) return m.label;
    }
    return modelId;
  }

  bool _isModelFree(String modelId) {
    for (final m in _availableModels) {
      if (m.id == modelId) return m.isFreeTier;
    }
    return !modelId.contains('carbon') && !modelId.contains('neon');
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final scheme = Theme.of(context).colorScheme;
    final session = _activeSession;

    if (!_loaded || session == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final modelIsFree = _isModelFree(session.modelId);
    final totalUsage = session.totalUsage;

    return Scaffold(
      drawer: _buildDrawer(context),
      appBar: AppBar(
        titleSpacing: 4,
        title: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openModelPicker,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              _shortModelLabel(session.modelId),
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            modelIsFree ? s.badgeFree : s.badgePaid,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: modelIsFree
                                      ? Colors.tealAccent.shade400
                                      : Colors.amber.shade700,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          Text(
                            ' · ${session.thinkingLevel.toUpperCase()}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          if (!totalUsage.isEmpty)
                            Text(
                              ' · ${TokenUsage.formatCount(totalUsage.totalTokens)} tok',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: s.parameters,
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openParamsSheet,
          ),
          IconButton(
            tooltip: s.newChat,
            icon: const Icon(Icons.edit_square),
            onPressed: _startNewChat,
          ),
          IconButton(
            tooltip: s.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_apiKey.trim().isEmpty) _buildApiKeyBanner(context),
          if (_isUploadingLarge)
            LinearProgressIndicator(
              minHeight: 3,
              color: scheme.primary,
            ),
          if (_isUploadingLarge)
            Container(
              width: double.infinity,
              color: scheme.primaryContainer.withValues(alpha: 0.4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                s.uploadingFile,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          Expanded(
            child: session.messages.isEmpty
                ? _buildEmptyState(context)
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.only(top: 8, bottom: 20),
                    itemCount: session.messages.length,
                    itemBuilder: (ctx, i) {
                      final msg = session.messages[i];
                      final streamingThis =
                          _isStreaming && msg.id == _streamingMessageId;
                      return MessageBubble(
                        message: msg,
                        strings: s,
                        isStreaming: streamingThis,
                        isThinkingNow: streamingThis && _isThinkingNow,
                        canSwitchToLite: session.modelId.toLowerCase() !=
                            kFallbackLiteModelId,
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: msg.text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(s.copied),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        onShare: msg.isModel && msg.text.isNotEmpty
                            ? () => SharePlus.instance
                                .share(ShareParams(text: msg.text))
                            : null,
                        onRegenerate: msg.isModel && !_isStreaming
                            ? () => _regenerateFromAssistant(msg)
                            : null,
                        onEditUser: msg.isUser && !_isStreaming
                            ? () => _editUserMessage(msg)
                            : null,
                        onRetry: msg.isModel && !_isStreaming
                            ? () => _regenerateFromAssistant(msg)
                            : null,
                        onSwitchToLiteAndRetry: msg.isModel && !_isStreaming
                            ? () => _regenerateFromAssistant(
                                  msg,
                                  overrideModelId: kFallbackLiteModelId,
                                )
                            : null,
                      );
                    },
                  ),
          ),
          _buildComposer(context),
        ],
      ),
    );
  }

  Widget _buildApiKeyBanner(BuildContext context) {
    final s = _s;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.key_rounded, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.apiKeyMissingTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  s.apiKeyMissingDesc,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _openSettings,
            child: Text(s.openSettings),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final s = _s;
    final scheme = Theme.of(context).colorScheme;
    final starters = s.starterPrompts;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
      children: [
        Center(
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [scheme.primary, scheme.tertiary],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: scheme.onPrimary,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          s.appTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          s.appSubtitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 22),
        ...starters.map((item) {
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                item.title,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                item.subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              trailing: Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () {
                _inputCtrl.text = item.prompt;
                _inputCtrl.selection = TextSelection.fromPosition(
                  TextPosition(offset: _inputCtrl.text.length),
                );
              },
            ),
          );
        }),
      ],
    );
  }

  Widget _buildComposer(BuildContext context) {
    final s = _s;
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_pendingAttachments.isNotEmpty)
              SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: _pendingAttachments.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final att = _pendingAttachments[idx];
                    return InputChip(
                      avatar: Icon(
                        att.isImage
                            ? Icons.image_outlined
                            : att.isPdf
                                ? Icons.picture_as_pdf_rounded
                                : Icons.description_outlined,
                        size: 18,
                      ),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          att.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onDeleted: () {
                        setState(() => _pendingAttachments.removeAt(idx));
                      },
                    );
                  },
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton.filledTonal(
                  tooltip: s.attachTitle,
                  onPressed: _isStreaming ? null : _showAttachMenu,
                  icon: const Icon(Icons.add_rounded),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: s.composerHint,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (_isStreaming)
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    ),
                    tooltip: s.stopGenerating,
                    onPressed: _stopGeneration,
                    icon: const Icon(Icons.stop_rounded),
                  )
                else
                  IconButton.filled(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final s = _s;
    final scheme = Theme.of(context).colorScheme;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _sessions
        : _sessions.where((chat) {
            if (chat.title.toLowerCase().contains(query)) return true;
            return chat.messages.any(
              (m) => m.text.toLowerCase().contains(query),
            );
          }).toList();

    final pinned = filtered.where((c) => c.pinned).toList();
    final recent = filtered.where((c) => !c.pinned).toList();

    Widget buildItem(ChatSession chat) {
      final selected = chat.id == _activeSessionId;
      return ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(
          chat.pinned ? Icons.push_pin_rounded : Icons.chat_bubble_outline_rounded,
          size: 18,
        ),
        title: Text(
          chat.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${chat.modelId} · ${chat.messages.length} msg',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall,
        ),
        onTap: () {
          if (_isStreaming) _stopGeneration();
          setState(() => _activeSessionId = chat.id);
          Navigator.of(context).pop();
        },
        trailing: PopupMenuButton<String>(
          iconSize: 18,
          onSelected: (act) {
            if (act == 'pin') {
              setState(
                () => _replaceSession(chat.copyWith(pinned: !chat.pinned)),
              );
            } else if (act == 'rename') {
              _renameSession(chat);
            } else if (act == 'export') {
              _shareSession(chat);
            } else if (act == 'delete') {
              _deleteSession(chat);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'pin',
              child: Text(chat.pinned ? s.unpinChat : s.pinChat),
            ),
            PopupMenuItem(value: 'rename', child: Text(s.renameChat)),
            PopupMenuItem(value: 'export', child: Text(s.exportMarkdown)),
            PopupMenuItem(value: 'delete', child: Text(s.deleteChat)),
          ],
        ),
      );
    }

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.appTitle,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      _startNewChat();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(s.newChat),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: s.searchChats,
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        s.noChatsYet,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      children: [
                        if (pinned.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 8, 4),
                            child: Text(
                              s.pinned,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: scheme.primary),
                            ),
                          ),
                          ...pinned.map(buildItem),
                        ],
                        if (recent.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 10, 8, 4),
                            child: Text(
                              s.recent,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ),
                          ...recent.map(buildItem),
                        ],
                      ],
                    ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(s.settings),
              onTap: () {
                Navigator.of(context).pop();
                _openSettings();
              },
            ),
          ],
        ),
      ),
    );
  }
}
