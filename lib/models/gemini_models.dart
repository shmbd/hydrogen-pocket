import 'dart:convert';

class ModelInfo {
  final String id;
  final String label;
  final String noteBn;
  final String noteEn;
  final bool isFreeTier;
  final bool isGemini4;
  final bool supportsXHigh;

  const ModelInfo({
    required this.id,
    required this.label,
    required this.noteBn,
    required this.noteEn,
    this.isFreeTier = true,
    this.isGemini4 = false,
    this.supportsXHigh = false,
  });

  String note(String lang) => lang == 'bn' ? noteBn : noteEn;
}

const String kDefaultModelId = 'gemini-4-hydrogen';
const String kFallbackLiteModelId = 'gemini-3.5-flash-lite';

const List<ModelInfo> kDefaultModels = [
  ModelInfo(
    id: 'gemini-4-hydrogen',
    label: 'Gemini 4 Hydrogen',
    noteBn: 'ফ্রি ও পেইড টিয়ার · ১M কনটেক্সট · দ্রুত রিজনিং ও চ্যাট (ডিফল্ট)',
    noteEn: 'Free & Paid tier · 1M context · Fast reasoning & chat (Default)',
    isFreeTier: true,
    isGemini4: true,
    supportsXHigh: true,
  ),
  ModelInfo(
    id: 'gemini-3.5-flash-lite',
    label: 'Gemini 3.5 Flash-Lite',
    noteBn: 'ফ্রি ও পেইড টিয়ার · সবচেয়ে দ্রুত ও সর্বনিম্ন টোকেন খরচ',
    noteEn: 'Free & Paid tier · Fastest speed & lowest token usage',
    isFreeTier: true,
  ),
  ModelInfo(
    id: 'gemini-3.8-flash',
    label: 'Gemini 3.8 Flash',
    noteBn: 'ফ্রি ও পেইড টিয়ার · শক্তিশালী কোডিং ও মাল্টিমোডাল মডেল',
    noteEn: 'Free & Paid tier · Strong coding & multimodal capabilities',
    isFreeTier: true,
  ),
  ModelInfo(
    id: 'gemini-3.6-flash',
    label: 'Gemini 3.6 Flash',
    noteBn: 'ফ্রি ও পেইড টিয়ার · দৈনন্দিন কাজের জন্য ভারসাম্যপূর্ণ Flash',
    noteEn: 'Free & Paid tier · Balanced everyday Flash model',
    isFreeTier: true,
  ),
  ModelInfo(
    id: 'gemini-4-neon',
    label: 'Gemini 4 Neon',
    noteBn: 'শুধু Paid টিয়ার (\$3/\$15) · উচ্চমানের বিশ্লেষণ ও মাল্টিমোডাল',
    noteEn: 'Paid tier only (\$3/\$15) · Frontier multimodal & analysis',
    isFreeTier: false,
    isGemini4: true,
    supportsXHigh: true,
  ),
  ModelInfo(
    id: 'gemini-4-carbon',
    label: 'Gemini 4 Carbon',
    noteBn: 'শুধু Paid টিয়ার (\$4/\$20) · সর্বোচ্চ গভীর রিজনিং ফ্ল্যাগশিপ',
    noteEn: 'Paid tier only (\$4/\$20) · Deepest flagship reasoning model',
    isFreeTier: false,
    isGemini4: true,
    supportsXHigh: true,
  ),
];

class SystemPromptPreset {
  final String id;
  final String titleBn;
  final String titleEn;
  final String prompt;

  const SystemPromptPreset({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.prompt,
  });

  String title(String lang) => lang == 'bn' ? titleBn : titleEn;
}

const List<SystemPromptPreset> kSystemPresets = [
  SystemPromptPreset(
    id: 'none',
    titleBn: 'ডিফল্ট (কোনো সিস্টেম প্রম্পট নয়)',
    titleEn: 'Default (No system prompt)',
    prompt: '',
  ),
  SystemPromptPreset(
    id: 'bn_tutor',
    titleBn: 'বাংলা টিউটর ও বিশ্লেষক',
    titleEn: 'Bangla Tutor & Explainer',
    prompt:
        'আপনি একজন দক্ষ ও বন্ধুত্বপূর্ণ বাংলা শিক্ষক। স্পষ্ট, নির্ভুল ও প্রাঞ্জল বাংলায় উত্তর দিন। জটিল বিষয় ধাপে ধাপে এবং বাস্তব উদাহরণসহ ব্যাখ্যা করুন।',
  ),
  SystemPromptPreset(
    id: 'translator',
    titleBn: 'পেশাদার অনুবাদক (EN ↔ বাংলা)',
    titleEn: 'Translator (EN ↔ Bangla)',
    prompt:
        'You are a literary and technical translator fluent in Bengali and English. Translate accurately while preserving nuance, idioms, and natural flow. If the input is English, translate to Bengali; if Bengali, translate to English.',
  ),
  SystemPromptPreset(
    id: 'coder',
    titleBn: 'কোডিং ও ডিবাগিং সহায়ক',
    titleEn: 'Coding & Debugging Assistant',
    prompt:
        'You are a senior software engineer. Provide clean, working, well-structured code with concise explanations and point out edge cases clearly.',
  ),
  SystemPromptPreset(
    id: 'doc_ocr',
    titleBn: 'PDF ও ছবি পাঠ / সারসংক্ষেপ',
    titleEn: 'PDF & Image Reader / OCR',
    prompt:
        'Analyze attached images and PDF documents carefully. Preserve Bengali conjuncts, numbers, and tables accurately when transcribing or summarizing.',
  ),
];

class TokenUsage {
  final int promptTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
  final int totalTokens;

  const TokenUsage({
    this.promptTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
    this.totalTokens = 0,
  });

  bool get isEmpty =>
      totalTokens == 0 && promptTokens == 0 && outputTokens == 0;

  TokenUsage operator +(TokenUsage other) => TokenUsage(
        promptTokens: promptTokens + other.promptTokens,
        outputTokens: outputTokens + other.outputTokens,
        thinkingTokens: thinkingTokens + other.thinkingTokens,
        cachedTokens: cachedTokens + other.cachedTokens,
        totalTokens: totalTokens + other.totalTokens,
      );

  Map<String, dynamic> toJson() => {
        'prompt': promptTokens,
        'output': outputTokens,
        'thinking': thinkingTokens,
        'cached': cachedTokens,
        'total': totalTokens,
      };

  factory TokenUsage.fromJson(Map<String, dynamic> json) => TokenUsage(
        promptTokens: (json['prompt'] as num?)?.toInt() ?? 0,
        outputTokens: (json['output'] as num?)?.toInt() ?? 0,
        thinkingTokens: (json['thinking'] as num?)?.toInt() ?? 0,
        cachedTokens: (json['cached'] as num?)?.toInt() ?? 0,
        totalTokens: (json['total'] as num?)?.toInt() ?? 0,
      );

  factory TokenUsage.fromApiMetadata(Map<String, dynamic> meta) {
    final prompt = (meta['promptTokenCount'] as num?)?.toInt() ?? 0;
    final output = (meta['candidatesTokenCount'] as num?)?.toInt() ?? 0;
    final thinking = (meta['thoughtsTokenCount'] as num?)?.toInt() ?? 0;
    final cached = (meta['cachedContentTokenCount'] as num?)?.toInt() ?? 0;
    final total =
        (meta['totalTokenCount'] as num?)?.toInt() ?? (prompt + output + thinking);
    return TokenUsage(
      promptTokens: prompt,
      outputTokens: output,
      thinkingTokens: thinking,
      cachedTokens: cached,
      totalTokens: total,
    );
  }

  static String formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  String formatCompact() {
    final parts = <String>[
      '${formatCount(totalTokens)} tok',
    ];
    if (thinkingTokens > 0) {
      parts.add('${formatCount(thinkingTokens)} think');
    }
    if (cachedTokens > 0) {
      parts.add('${formatCount(cachedTokens)} cached');
    }
    return parts.join(' · ');
  }
}

class ChatAttachment {
  final String id;
  final String name;
  final String mimeType;
  final String path;
  final int sizeBytes;
  final String? uploadedFileUri;
  final int? uploadedAtMs;

  const ChatAttachment({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.path,
    required this.sizeBytes,
    this.uploadedFileUri,
    this.uploadedAtMs,
  });

  bool get isImage => mimeType.startsWith('image/');
  bool get isPdf => mimeType == 'application/pdf';
  bool get isAudio => mimeType.startsWith('audio/');

  bool get hasValidUploadedUri {
    if (uploadedFileUri == null || uploadedFileUri!.isEmpty) return false;
    if (uploadedAtMs == null) return false;
    // Gemini Files API entries expire after 48h; treat 44h as safe window.
    final ageMs = DateTime.now().millisecondsSinceEpoch - uploadedAtMs!;
    return ageMs < const Duration(hours: 44).inMilliseconds;
  }

  ChatAttachment copyWith({
    String? uploadedFileUri,
    int? uploadedAtMs,
  }) =>
      ChatAttachment(
        id: id,
        name: name,
        mimeType: mimeType,
        path: path,
        sizeBytes: sizeBytes,
        uploadedFileUri: uploadedFileUri ?? this.uploadedFileUri,
        uploadedAtMs: uploadedAtMs ?? this.uploadedAtMs,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mimeType': mimeType,
        'path': path,
        'sizeBytes': sizeBytes,
        if (uploadedFileUri != null) 'uploadedFileUri': uploadedFileUri,
        if (uploadedAtMs != null) 'uploadedAtMs': uploadedAtMs,
      };

  factory ChatAttachment.fromJson(Map<String, dynamic> json) => ChatAttachment(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'file',
        mimeType: (json['mimeType'] as String?) ?? 'application/octet-stream',
        path: (json['path'] as String?) ?? '',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        uploadedFileUri: json['uploadedFileUri'] as String?,
        uploadedAtMs: (json['uploadedAtMs'] as num?)?.toInt(),
      );

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class GroundingSource {
  final String title;
  final String uri;

  const GroundingSource({required this.title, required this.uri});

  Map<String, dynamic> toJson() => {'title': title, 'uri': uri};

  factory GroundingSource.fromJson(Map<String, dynamic> json) =>
      GroundingSource(
        title: (json['title'] as String?) ?? '',
        uri: (json['uri'] as String?) ?? '',
      );
}

class ChatMessage {
  final String id;
  final String role; // 'user' or 'model'
  final String text;
  final String thought;
  final List<ChatAttachment> attachments;
  final TokenUsage? usage;
  final String? modelUsed;
  final List<GroundingSource> groundingSources;
  final int timestampMs;
  final String? errorMessage;
  final bool isQuotaError;
  final bool isRateLimitError;
  final int? retryAfterSeconds;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.thought = '',
    this.attachments = const [],
    this.usage,
    this.modelUsed,
    this.groundingSources = const [],
    required this.timestampMs,
    this.errorMessage,
    this.isQuotaError = false,
    this.isRateLimitError = false,
    this.retryAfterSeconds,
  });

  bool get isUser => role == 'user';
  bool get isModel => role == 'model';
  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;

  ChatMessage copyWith({
    String? text,
    String? thought,
    List<ChatAttachment>? attachments,
    TokenUsage? usage,
    String? modelUsed,
    List<GroundingSource>? groundingSources,
    String? errorMessage,
    bool clearError = false,
    bool? isQuotaError,
    bool? isRateLimitError,
    int? retryAfterSeconds,
  }) =>
      ChatMessage(
        id: id,
        role: role,
        text: text ?? this.text,
        thought: thought ?? this.thought,
        attachments: attachments ?? this.attachments,
        usage: usage ?? this.usage,
        modelUsed: modelUsed ?? this.modelUsed,
        groundingSources: groundingSources ?? this.groundingSources,
        timestampMs: timestampMs,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        isQuotaError: isQuotaError ?? this.isQuotaError,
        isRateLimitError: isRateLimitError ?? this.isRateLimitError,
        retryAfterSeconds: retryAfterSeconds ?? this.retryAfterSeconds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'text': text,
        'thought': thought,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        if (usage != null) 'usage': usage!.toJson(),
        if (modelUsed != null) 'modelUsed': modelUsed,
        'groundingSources': groundingSources.map((s) => s.toJson()).toList(),
        'timestampMs': timestampMs,
        if (errorMessage != null) 'errorMessage': errorMessage,
        'isQuotaError': isQuotaError,
        'isRateLimitError': isRateLimitError,
        if (retryAfterSeconds != null) 'retryAfterSeconds': retryAfterSeconds,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: (json['id'] as String?) ?? '',
        role: (json['role'] as String?) ?? 'user',
        text: (json['text'] as String?) ?? '',
        thought: (json['thought'] as String?) ?? '',
        attachments: ((json['attachments'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ChatAttachment.fromJson)
            .toList(),
        usage: json['usage'] is Map<String, dynamic>
            ? TokenUsage.fromJson(json['usage'] as Map<String, dynamic>)
            : null,
        modelUsed: json['modelUsed'] as String?,
        groundingSources: ((json['groundingSources'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(GroundingSource.fromJson)
            .toList(),
        timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
        errorMessage: json['errorMessage'] as String?,
        isQuotaError: (json['isQuotaError'] as bool?) ?? false,
        isRateLimitError: (json['isRateLimitError'] as bool?) ?? false,
        retryAfterSeconds: (json['retryAfterSeconds'] as num?)?.toInt(),
      );
}

class ChatSession {
  final String id;
  final String title;
  final String modelId;
  final String systemInstruction;
  final String thinkingLevel; // minimal | low | medium | high | xhigh
  final String mediaResolution; // low | medium | high
  final bool includeThoughts;
  final bool useGoogleSearch;
  final bool pinned;
  final int createdAtMs;
  final int updatedAtMs;
  final List<ChatMessage> messages;

  const ChatSession({
    required this.id,
    required this.title,
    this.modelId = kDefaultModelId,
    this.systemInstruction = '',
    this.thinkingLevel = 'low',
    this.mediaResolution = 'medium',
    this.includeThoughts = true,
    this.useGoogleSearch = false,
    this.pinned = false,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.messages = const [],
  });

  TokenUsage get totalUsage {
    var acc = const TokenUsage();
    for (final m in messages) {
      if (m.usage != null) acc = acc + m.usage!;
    }
    return acc;
  }

  ChatSession copyWith({
    String? title,
    String? modelId,
    String? systemInstruction,
    String? thinkingLevel,
    String? mediaResolution,
    bool? includeThoughts,
    bool? useGoogleSearch,
    bool? pinned,
    int? updatedAtMs,
    List<ChatMessage>? messages,
  }) =>
      ChatSession(
        id: id,
        title: title ?? this.title,
        modelId: modelId ?? this.modelId,
        systemInstruction: systemInstruction ?? this.systemInstruction,
        thinkingLevel: thinkingLevel ?? this.thinkingLevel,
        mediaResolution: mediaResolution ?? this.mediaResolution,
        includeThoughts: includeThoughts ?? this.includeThoughts,
        useGoogleSearch: useGoogleSearch ?? this.useGoogleSearch,
        pinned: pinned ?? this.pinned,
        createdAtMs: createdAtMs,
        updatedAtMs: updatedAtMs ?? this.updatedAtMs,
        messages: messages ?? this.messages,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'modelId': modelId,
        'systemInstruction': systemInstruction,
        'thinkingLevel': thinkingLevel,
        'mediaResolution': mediaResolution,
        'includeThoughts': includeThoughts,
        'useGoogleSearch': useGoogleSearch,
        'pinned': pinned,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory ChatSession.fromJson(Map<String, dynamic> json) => ChatSession(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'নতুন চ্যাট',
        modelId: (json['modelId'] as String?) ?? kDefaultModelId,
        systemInstruction: (json['systemInstruction'] as String?) ?? '',
        thinkingLevel: (json['thinkingLevel'] as String?) ?? 'low',
        mediaResolution: (json['mediaResolution'] as String?) ?? 'medium',
        includeThoughts: (json['includeThoughts'] as bool?) ?? true,
        useGoogleSearch: (json['useGoogleSearch'] as bool?) ?? false,
        pinned: (json['pinned'] as bool?) ?? false,
        createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
        updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
        messages: ((json['messages'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ChatMessage.fromJson)
            .toList(),
      );

  static String encodeList(List<ChatSession> list) =>
      jsonEncode(list.map((s) => s.toJson()).toList());

  static List<ChatSession> decodeList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ChatSession.fromJson)
        .toList();
  }
}

class AppSettings {
  final String language; // 'bn' | 'en'
  final String themeMode; // 'system' | 'light' | 'dark' | 'amoled'
  final String defaultModel;
  final String defaultThinkingLevel;
  final String defaultMediaResolution;
  final bool defaultIncludeThoughts;
  final bool defaultGoogleSearch;
  final String defaultSystemInstruction;

  const AppSettings({
    this.language = 'bn',
    this.themeMode = 'dark',
    this.defaultModel = kDefaultModelId,
    this.defaultThinkingLevel = 'low',
    this.defaultMediaResolution = 'medium',
    this.defaultIncludeThoughts = true,
    this.defaultGoogleSearch = false,
    this.defaultSystemInstruction = '',
  });

  AppSettings copyWith({
    String? language,
    String? themeMode,
    String? defaultModel,
    String? defaultThinkingLevel,
    String? defaultMediaResolution,
    bool? defaultIncludeThoughts,
    bool? defaultGoogleSearch,
    String? defaultSystemInstruction,
  }) =>
      AppSettings(
        language: language ?? this.language,
        themeMode: themeMode ?? this.themeMode,
        defaultModel: defaultModel ?? this.defaultModel,
        defaultThinkingLevel: defaultThinkingLevel ?? this.defaultThinkingLevel,
        defaultMediaResolution:
            defaultMediaResolution ?? this.defaultMediaResolution,
        defaultIncludeThoughts:
            defaultIncludeThoughts ?? this.defaultIncludeThoughts,
        defaultGoogleSearch: defaultGoogleSearch ?? this.defaultGoogleSearch,
        defaultSystemInstruction:
            defaultSystemInstruction ?? this.defaultSystemInstruction,
      );

  Map<String, dynamic> toJson() => {
        'language': language,
        'themeMode': themeMode,
        'defaultModel': defaultModel,
        'defaultThinkingLevel': defaultThinkingLevel,
        'defaultMediaResolution': defaultMediaResolution,
        'defaultIncludeThoughts': defaultIncludeThoughts,
        'defaultGoogleSearch': defaultGoogleSearch,
        'defaultSystemInstruction': defaultSystemInstruction,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        language: (json['language'] as String?) ?? 'bn',
        themeMode: (json['themeMode'] as String?) ?? 'dark',
        defaultModel: (json['defaultModel'] as String?) ?? kDefaultModelId,
        defaultThinkingLevel: (json['defaultThinkingLevel'] as String?) ?? 'low',
        defaultMediaResolution:
            (json['defaultMediaResolution'] as String?) ?? 'medium',
        defaultIncludeThoughts: (json['defaultIncludeThoughts'] as bool?) ?? true,
        defaultGoogleSearch: (json['defaultGoogleSearch'] as bool?) ?? false,
        defaultSystemInstruction:
            (json['defaultSystemInstruction'] as String?) ?? '',
      );
}
