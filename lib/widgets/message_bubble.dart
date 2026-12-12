import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../models/gemini_models.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final AppStrings strings;
  final bool isStreaming;
  final bool isThinkingNow;
  final bool canSwitchToLite;
  final VoidCallback? onCopy;
  final VoidCallback? onShare;
  final VoidCallback? onRegenerate;
  final VoidCallback? onEditUser;
  final VoidCallback? onRetry;
  final VoidCallback? onSwitchToLiteAndRetry;

  const MessageBubble({
    super.key,
    required this.message,
    required this.strings,
    this.isStreaming = false,
    this.isThinkingNow = false,
    this.canSwitchToLite = false,
    this.onCopy,
    this.onShare,
    this.onRegenerate,
    this.onEditUser,
    this.onRetry,
    this.onSwitchToLiteAndRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return _UserBubble(
        message: message,
        strings: strings,
        onCopy: onCopy,
        onEdit: onEditUser,
      );
    }
    return _AssistantBubble(
      message: message,
      strings: strings,
      isStreaming: isStreaming,
      isThinkingNow: isThinkingNow,
      canSwitchToLite: canSwitchToLite,
      onCopy: onCopy,
      onShare: onShare,
      onRegenerate: onRegenerate,
      onRetry: onRetry,
      onSwitchToLiteAndRetry: onSwitchToLiteAndRetry,
    );
  }
}

class _UserBubble extends StatelessWidget {
  final ChatMessage message;
  final AppStrings strings;
  final VoidCallback? onCopy;
  final VoidCallback? onEdit;

  const _UserBubble({
    required this.message,
    required this.strings,
    this.onCopy,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (message.attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: message.attachments
                      .map((att) => _AttachmentPreviewChip(attachment: att))
                      .toList(),
                ),
                const SizedBox(height: 6),
              ],
              if (message.text.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(6),
                    ),
                  ),
                  child: SelectableText(
                    message.text,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: scheme.onPrimaryContainer,
                          height: 1.5,
                        ),
                  ),
                ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onEdit != null)
                    _TinyActionButton(
                      icon: Icons.edit_outlined,
                      tooltip: strings.editAndResend,
                      onPressed: onEdit!,
                    ),
                  if (onCopy != null)
                    _TinyActionButton(
                      icon: Icons.copy_rounded,
                      tooltip: strings.copy,
                      onPressed: onCopy!,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  final ChatMessage message;
  final AppStrings strings;
  final bool isStreaming;
  final bool isThinkingNow;
  final bool canSwitchToLite;
  final VoidCallback? onCopy;
  final VoidCallback? onShare;
  final VoidCallback? onRegenerate;
  final VoidCallback? onRetry;
  final VoidCallback? onSwitchToLiteAndRetry;

  const _AssistantBubble({
    required this.message,
    required this.strings,
    required this.isStreaming,
    required this.isThinkingNow,
    required this.canSwitchToLite,
    this.onCopy,
    this.onShare,
    this.onRegenerate,
    this.onRetry,
    this.onSwitchToLiteAndRetry,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasThought = message.thought.trim().isNotEmpty || isThinkingNow;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [scheme.primary, scheme.tertiary],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 14,
                  color: scheme.onPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  message.modelUsed ?? kDefaultModelId,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (isStreaming) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          if (hasThought)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ThinkingAccordion(
                thought: message.thought,
                isThinkingNow: isThinkingNow,
                strings: strings,
              ),
            ),

          if (message.text.isNotEmpty)
            MarkdownBody(
              data: message.text,
              selectable: true,
              shrinkWrap: true,
              softLineBreak: true,
              extensionSet: md.ExtensionSet.gitHubFlavored,
              builders: {
                'pre': _CodeBlockBuilder(
                  copyLabel: strings.copy,
                  copiedMessage: strings.copied,
                ),
              },
              onTapLink: (_, href, _) async {
                if (href == null || href.isEmpty) return;
                final uri = Uri.tryParse(href);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              styleSheet: MarkdownStyleSheet(
                a: TextStyle(
                  color: scheme.primary,
                  decoration: TextDecoration.underline,
                ),
                p: textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurface,
                  height: 1.6,
                ),
                h1: textTheme.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
                h2: textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
                h3: textTheme.titleSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
                h4: textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
                em: const TextStyle(fontStyle: FontStyle.italic),
                strong: const TextStyle(fontWeight: FontWeight.w700),
                del: const TextStyle(decoration: TextDecoration.lineThrough),
                listBullet: textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurface,
                ),
                blockquote: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.55,
                ),
                blockquotePadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                blockquoteDecoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border(
                    left: BorderSide(color: scheme.primary, width: 3.5),
                  ),
                ),
                code: textTheme.bodyMedium?.copyWith(
                  fontFamily: 'monospace',
                  color: scheme.onSurface,
                  backgroundColor:
                      scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                ),
                tableBorder: TableBorder.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                  width: 0.8,
                ),
                tableHead: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
                tableBody: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                ),
                tableCellsPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                horizontalRuleDecoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      width: 1,
                      color: scheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
            )
          else if (isStreaming && !isThinkingNow && !message.hasError)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    strings.isBn ? 'উত্তর তৈরি হচ্ছে…' : 'Generating response…',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

          if (message.groundingSources.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              strings.sourcesHeading,
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: message.groundingSources.map((src) {
                return ActionChip(
                  avatar: const Icon(Icons.public_rounded, size: 15),
                  label: Text(
                    src.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () async {
                    final uri = Uri.tryParse(src.uri);
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                );
              }).toList(),
            ),
          ],

          if (message.hasError) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.errorContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.error.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: scheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          message.errorMessage!,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (message.isQuotaError) ...[
                    const SizedBox(height: 6),
                    Text(
                      strings.dailyQuotaHint,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (onRetry != null)
                        FilledButton.tonalIcon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(strings.retry),
                        ),
                      if (canSwitchToLite &&
                          (message.isQuotaError || message.isRateLimitError) &&
                          onSwitchToLiteAndRetry != null)
                        FilledButton.icon(
                          onPressed: onSwitchToLiteAndRetry,
                          icon: const Icon(Icons.bolt_rounded, size: 16),
                          label: Text(strings.switchToFlashLite),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          if (!isStreaming && !message.hasError) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (onCopy != null)
                  _TinyActionButton(
                    icon: Icons.copy_rounded,
                    tooltip: strings.copy,
                    onPressed: onCopy!,
                  ),
                if (onRegenerate != null)
                  _TinyActionButton(
                    icon: Icons.refresh_rounded,
                    tooltip: strings.regenerate,
                    onPressed: onRegenerate!,
                  ),
                if (onShare != null)
                  _TinyActionButton(
                    icon: Icons.share_outlined,
                    tooltip: strings.share,
                    onPressed: onShare!,
                  ),
                const Spacer(),
                if (message.usage != null && !message.usage!.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      message.usage!.formatCompact(),
                      style: textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ThinkingAccordion extends StatefulWidget {
  final String thought;
  final bool isThinkingNow;
  final AppStrings strings;

  const _ThinkingAccordion({
    required this.thought,
    required this.isThinkingNow,
    required this.strings,
  });

  @override
  State<_ThinkingAccordion> createState() => _ThinkingAccordionState();
}

class _ThinkingAccordionState extends State<_ThinkingAccordion> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final showBody = _expanded && widget.thought.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.thought.trim().isEmpty
                ? null
                : () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  if (widget.isThinkingNow)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.primary,
                      ),
                    )
                  else
                    Icon(
                      Icons.psychology_alt_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.isThinkingNow
                          ? widget.strings.thinkingInProgress
                          : widget.strings.thoughtProcess,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (widget.thought.trim().isNotEmpty)
                    Icon(
                      _expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ),
          if (showBody) ...[
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                widget.thought.trim(),
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AttachmentPreviewChip extends StatelessWidget {
  final ChatAttachment attachment;

  const _AttachmentPreviewChip({required this.attachment});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final file = File(attachment.path);
    if (attachment.isImage && file.existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          file,
          width: 120,
          height: 120,
          fit: BoxFit.cover,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            attachment.isPdf
                ? Icons.picture_as_pdf_rounded
                : attachment.isAudio
                    ? Icons.audiotrack_rounded
                    : Icons.description_outlined,
            size: 18,
            color: attachment.isPdf ? Colors.redAccent : scheme.primary,
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  attachment.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                Text(
                  ChatAttachment.formatBytes(attachment.sizeBytes),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _TinyActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      iconSize: 17,
      tooltip: tooltip,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }
}

class _CodeBlockBuilder extends MarkdownElementBuilder {
  final String copyLabel;
  final String copiedMessage;

  _CodeBlockBuilder({
    required this.copyLabel,
    required this.copiedMessage,
  });

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    String language = 'code';
    String codeText = element.textContent;
    final children = element.children;
    if (children != null && children.isNotEmpty) {
      final first = children.first;
      if (first is md.Element && first.tag == 'code') {
        codeText = first.textContent;
        final cls = first.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          language = cls.substring(9);
        }
      }
    }
    final cleanCode = codeText.endsWith('\n')
        ? codeText.substring(0, codeText.length - 1)
        : codeText;

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0A0F1A) : const Color(0xFFF1F5F9);
    final headerBg = isDark ? const Color(0xFF172033) : const Color(0xFFE2E8F0);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: headerBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(11),
              ),
            ),
            child: Row(
              children: [
                Text(
                  language,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: Text(copyLabel),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: cleanCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(copiedMessage),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              cleanCode,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    height: 1.48,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
