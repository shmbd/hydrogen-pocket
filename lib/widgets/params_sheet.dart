import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../models/gemini_models.dart';
import '../services/gemini_api.dart';

class SessionParamsResult {
  final String thinkingLevel;
  final String mediaResolution;
  final bool includeThoughts;
  final bool useGoogleSearch;
  final String systemInstruction;

  const SessionParamsResult({
    required this.thinkingLevel,
    required this.mediaResolution,
    required this.includeThoughts,
    required this.useGoogleSearch,
    required this.systemInstruction,
  });
}

class ParamsSheet extends StatefulWidget {
  final ChatSession session;
  final AppStrings strings;

  const ParamsSheet({
    super.key,
    required this.session,
    required this.strings,
  });

  @override
  State<ParamsSheet> createState() => _ParamsSheetState();
}

class _ParamsSheetState extends State<ParamsSheet> {
  late String _thinking;
  late String _mediaRes;
  late bool _includeThoughts;
  late bool _useSearch;
  late TextEditingController _sysCtrl;

  @override
  void initState() {
    super.initState();
    _thinking = widget.session.thinkingLevel;
    _mediaRes = widget.session.mediaResolution;
    _includeThoughts = widget.session.includeThoughts;
    _useSearch = widget.session.useGoogleSearch;
    _sysCtrl = TextEditingController(text: widget.session.systemInstruction);
  }

  @override
  void dispose() {
    _sysCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    final isG4 = isGemini4Model(widget.session.modelId);
    final levels = isG4
        ? const ['low', 'medium', 'high', 'xhigh']
        : const ['minimal', 'low', 'medium', 'high'];
    if (!levels.contains(_thinking)) {
      _thinking = resolveEffectiveThinkingLevel(
        widget.session.modelId,
        _thinking,
      );
      if (!levels.contains(_thinking)) _thinking = levels.first;
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (context, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.parameters,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        Text(
                          widget.session.modelId,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).pop(
                        SessionParamsResult(
                          thinkingLevel: _thinking,
                          mediaResolution: _mediaRes,
                          includeThoughts: _includeThoughts,
                          useGoogleSearch: _useSearch,
                          systemInstruction: _sysCtrl.text.trim(),
                        ),
                      );
                    },
                    child: Text(s.apply),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Text(
                    s.thinkingLevel,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: levels.map((lvl) {
                      return ChoiceChip(
                        label: Text(lvl.toUpperCase()),
                        selected: _thinking == lvl,
                        onSelected: (_) => setState(() => _thinking = lvl),
                      );
                    }).toList(),
                  ),
                  if (isG4) ...[
                    const SizedBox(height: 6),
                    Text(
                      s.thinkingG4Hint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.showThoughtsLabel),
                    value: _includeThoughts,
                    onChanged: (v) => setState(() => _includeThoughts = v),
                  ),
                  const Divider(height: 24),
                  Text(
                    s.mediaResolutionLabel,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(s.resLow),
                        selected: _mediaRes == 'low',
                        onSelected: (_) => setState(() => _mediaRes = 'low'),
                      ),
                      ChoiceChip(
                        label: Text(s.resMedium),
                        selected: _mediaRes == 'medium',
                        onSelected: (_) => setState(() => _mediaRes = 'medium'),
                      ),
                      ChoiceChip(
                        label: Text(s.resHigh),
                        selected: _mediaRes == 'high',
                        onSelected: (_) => setState(() => _mediaRes = 'high'),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.googleSearchLabel),
                    subtitle: Text(s.googleSearchNote),
                    value: _useSearch,
                    onChanged: (v) => setState(() => _useSearch = v),
                  ),
                  const Divider(height: 24),
                  Text(
                    s.systemPromptLabel,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: kSystemPresets.map((p) {
                      return ActionChip(
                        label: Text(p.title(s.lang)),
                        onPressed: () {
                          setState(() => _sysCtrl.text = p.prompt);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _sysCtrl,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      hintText: s.systemPromptHint,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
