import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../models/gemini_models.dart';
import '../services/gemini_api.dart';

class SettingsScreen extends StatefulWidget {
  final String initialApiKey;
  final AppSettings settings;
  final List<ModelInfo> availableModels;
  final Future<void> Function(String apiKey) onSaveApiKey;
  final Future<List<ModelInfo>> Function(String apiKey) onFetchModels;
  final Future<void> Function(AppSettings updated) onUpdateSettings;
  final Future<void> Function() onClearAllChats;

  const SettingsScreen({
    super.key,
    required this.initialApiKey,
    required this.settings,
    required this.availableModels,
    required this.onSaveApiKey,
    required this.onFetchModels,
    required this.onUpdateSettings,
    required this.onClearAllChats,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _keyCtrl;
  late TextEditingController _sysCtrl;
  late AppSettings _settings;
  late List<ModelInfo> _models;
  bool _obscureKey = true;
  bool _testingKey = false;
  String? _statusMsg;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(text: widget.initialApiKey);
    _sysCtrl = TextEditingController(
      text: widget.settings.defaultSystemInstruction,
    );
    _settings = widget.settings;
    _models = List<ModelInfo>.from(widget.availableModels);
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _sysCtrl.dispose();
    super.dispose();
  }

  Future<void> _update(AppSettings next) async {
    setState(() => _settings = next);
    await widget.onUpdateSettings(next);
  }

  Future<void> _saveKeyOnly() async {
    final s = AppStrings(_settings.language);
    await widget.onSaveApiKey(_keyCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _statusMsg = s.apiKeySaved;
      _statusIsError = false;
    });
  }

  Future<void> _verifyAndFetch() async {
    final key = _keyCtrl.text.trim();
    final s = AppStrings(_settings.language);
    if (key.isEmpty) {
      setState(() {
        _statusMsg = s.apiKeyMissingTitle;
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _testingKey = true;
      _statusMsg = null;
    });
    try {
      await widget.onSaveApiKey(key);
      final fetched = await widget.onFetchModels(key);
      if (!mounted) return;
      setState(() {
        if (fetched.isNotEmpty) _models = fetched;
        _statusIsError = false;
        _statusMsg = s.isBn
            ? 'API Key বৈধ! ${fetched.length}টি সক্রিয় Gemini মডেল লোড হয়েছে।'
            : 'API Key verified! Loaded ${fetched.length} active Gemini models.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMsg = e.toString();
      });
    } finally {
      if (mounted) setState(() => _testingKey = false);
    }
  }

  Future<void> _confirmClearChats() async {
    final s = AppStrings(_settings.language);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.clearAllChats),
        content: Text(s.clearAllConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.deleteChat),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.onClearAllChats();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.chatsCleared)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(_settings.language);
    final scheme = Theme.of(context).colorScheme;
    final isG4 = isGemini4Model(_settings.defaultModel);
    final thinkOptions = isG4
        ? const ['low', 'medium', 'high', 'xhigh']
        : const ['minimal', 'low', 'medium', 'high'];
    final currentThink = thinkOptions.contains(_settings.defaultThinkingLevel)
        ? _settings.defaultThinkingLevel
        : resolveEffectiveThinkingLevel(
            _settings.defaultModel,
            _settings.defaultThinkingLevel,
          );

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // 1. API KEY CARD
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.key_rounded, color: scheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.apiKeySection,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => launchUrl(
                          Uri.parse('https://aistudio.google.com/apikey'),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: Text(s.getApiKey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _keyCtrl,
                    obscureText: _obscureKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      hintText: 'AIza...',
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _testingKey ? null : _verifyAndFetch,
                        icon: _testingKey
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.verified_user_outlined, size: 17),
                        label: Text(s.testKeyAndFetch),
                      ),
                      FilledButton.tonal(
                        onPressed: _saveKeyOnly,
                        child: Text(s.save),
                      ),
                      if (_keyCtrl.text.trim().isNotEmpty)
                        TextButton(
                          onPressed: () async {
                            _keyCtrl.clear();
                            await widget.onSaveApiKey('');
                            if (!mounted) return;
                            setState(() {
                              _statusMsg = null;
                            });
                          },
                          child: Text(s.clearKey),
                        ),
                    ],
                  ),
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (_statusIsError
                                ? scheme.errorContainer
                                : scheme.primaryContainer)
                            .withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _statusMsg!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: _statusIsError
                                  ? scheme.onErrorContainer
                                  : scheme.onPrimaryContainer,
                            ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 2. DEFAULTS CARD
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.defaultsSection,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _models.any((m) => m.id == _settings.defaultModel)
                        ? _settings.defaultModel
                        : _models.first.id,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: s.selectModel),
                    items: _models
                        .map(
                          (m) => DropdownMenuItem(
                            value: m.id,
                            child: Text(
                              '${m.label} (${m.isFreeTier ? s.badgeFree : s.badgePaid})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      _update(
                        _settings.copyWith(
                          defaultModel: val,
                          defaultThinkingLevel: resolveEffectiveThinkingLevel(
                            val,
                            _settings.defaultThinkingLevel,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.thinkingLevel,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: thinkOptions.map((lvl) {
                      return ChoiceChip(
                        label: Text(lvl.toUpperCase()),
                        selected: currentThink == lvl,
                        onSelected: (_) => _update(
                          _settings.copyWith(defaultThinkingLevel: lvl),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.mediaResolutionLabel,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text(s.resLow),
                        selected: _settings.defaultMediaResolution == 'low',
                        onSelected: (_) => _update(
                          _settings.copyWith(defaultMediaResolution: 'low'),
                        ),
                      ),
                      ChoiceChip(
                        label: Text(s.resMedium),
                        selected: _settings.defaultMediaResolution == 'medium',
                        onSelected: (_) => _update(
                          _settings.copyWith(defaultMediaResolution: 'medium'),
                        ),
                      ),
                      ChoiceChip(
                        label: Text(s.resHigh),
                        selected: _settings.defaultMediaResolution == 'high',
                        onSelected: (_) => _update(
                          _settings.copyWith(defaultMediaResolution: 'high'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.showThoughtsLabel),
                    value: _settings.defaultIncludeThoughts,
                    onChanged: (v) =>
                        _update(_settings.copyWith(defaultIncludeThoughts: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.googleSearchLabel),
                    subtitle: Text(s.googleSearchNote),
                    value: _settings.defaultGoogleSearch,
                    onChanged: (v) =>
                        _update(_settings.copyWith(defaultGoogleSearch: v)),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _sysCtrl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: s.systemPromptLabel,
                      hintText: s.systemPromptHint,
                    ),
                    onChanged: (v) => _update(
                      _settings.copyWith(defaultSystemInstruction: v.trim()),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 3. LANGUAGE & THEME
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.appearanceSection,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.languageLabel,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'bn', label: Text('বাংলা')),
                      ButtonSegment(value: 'en', label: Text('English')),
                    ],
                    selected: {_settings.language},
                    onSelectionChanged: (set) {
                      if (set.isNotEmpty) {
                        _update(_settings.copyWith(language: set.first));
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.themeLabel,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ('system', s.themeSystem),
                      ('light', s.themeLight),
                      ('dark', s.themeDark),
                      ('amoled', s.themeAmoled),
                    ].map((pair) {
                      return ChoiceChip(
                        label: Text(pair.$2),
                        selected: _settings.themeMode == pair.$1,
                        onSelected: (_) =>
                            _update(_settings.copyWith(themeMode: pair.$1)),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 4. DATA & ABOUT
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.delete_sweep_outlined, color: scheme.error),
                  title: Text(s.clearAllChats),
                  onTap: _confirmClearChats,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text('${s.appTitle} · v1.0.0'),
                  subtitle: Text(s.privacyFooter),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
