import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../models/gemini_models.dart';
import '../services/gemini_api.dart';

class ModelPickerSheet extends StatefulWidget {
  final String currentModelId;
  final List<ModelInfo> models;
  final AppStrings strings;
  final bool hasApiKey;
  final Future<List<ModelInfo>> Function() onFetchLiveModels;

  const ModelPickerSheet({
    super.key,
    required this.currentModelId,
    required this.models,
    required this.strings,
    required this.hasApiKey,
    required this.onFetchLiveModels,
  });

  @override
  State<ModelPickerSheet> createState() => _ModelPickerSheetState();
}

class _ModelPickerSheetState extends State<ModelPickerSheet> {
  late List<ModelInfo> _models;
  late TextEditingController _customCtrl;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _models = List<ModelInfo>.from(widget.models);
    final isListed = _models.any((m) => m.id == widget.currentModelId);
    _customCtrl = TextEditingController(
      text: isListed ? '' : widget.currentModelId,
    );
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchLive() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fetched = await widget.onFetchLiveModels();
      if (!mounted) return;
      if (fetched.isNotEmpty) {
        setState(() => _models = fetched);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyCustom() {
    final raw = _customCtrl.text.trim();
    try {
      final valid = validateChatModelId(raw);
      Navigator.of(context).pop(valid);
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    final freeModels = _models.where((m) => m.isFreeTier).toList();
    final paidModels = _models.where((m) => !m.isFreeTier).toList();

    return DraggableScrollableSheet(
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
                  child: Text(
                    s.selectModel,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: (!widget.hasApiKey || _loading) ? null : _fetchLive,
                  icon: _loading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_download_outlined, size: 17),
                  label: Text(_loading ? s.fetchingModels : s.fetchModels),
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                ),
              ),
            ),
          Expanded(
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (freeModels.isNotEmpty) ...[
                  _SectionLabel(s.freeModelsHeading),
                  ...freeModels.map(_buildTile),
                ],
                if (paidModels.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _SectionLabel(s.paidModelsHeading),
                  ...paidModels.map(_buildTile),
                ],
                const SizedBox(height: 14),
                _SectionLabel(s.customModelLabel),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customCtrl,
                        decoration: InputDecoration(
                          hintText: s.customModelHint,
                          isDense: true,
                        ),
                        onSubmitted: (_) => _applyCustom(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _applyCustom,
                      child: Text(s.useCustomModel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(ModelInfo m) {
    final scheme = Theme.of(context).colorScheme;
    final selected = m.id == widget.currentModelId;
    final s = widget.strings;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.45)
          : null,
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onTap: () => Navigator.of(context).pop(m.id),
        leading: Icon(
          selected ? Icons.check_circle_rounded : Icons.smart_toy_outlined,
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                m.label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: m.isFreeTier
                    ? Colors.teal.withValues(alpha: 0.18)
                    : Colors.amber.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                m.isFreeTier ? s.badgeFree : s.badgePaid,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: m.isFreeTier ? Colors.tealAccent.shade400 : Colors.amber.shade700,
                    ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            '${m.id}\n${m.note(s.lang)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.35,
                ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
