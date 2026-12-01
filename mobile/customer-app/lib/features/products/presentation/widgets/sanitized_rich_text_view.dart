import 'package:flutter/material.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';

/// Pure-Dart sanitized rich-text renderer supporting paragraphs, headings (`h2`-`h4`),
/// inline emphasis (`b`, `strong`, `i`, `em`, `u`), unordered bullet lists, ordered lists,
/// and plain-text fallback with Read More / Show Less collapse for long descriptions.
class SanitizedRichTextView extends StatefulWidget {
  final String html;
  final String plainText;

  const SanitizedRichTextView({
    super.key,
    required this.html,
    required this.plainText,
  });

  @override
  State<SanitizedRichTextView> createState() => _SanitizedRichTextViewState();
}

class _SanitizedRichTextViewState extends State<SanitizedRichTextView> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final blocks = widget.html.trim().isNotEmpty
        ? _parseBlocks(widget.html)
        : _parsePlainParagraphs(widget.plainText);

    if (blocks.isEmpty) {
      return Text(
        'No detailed description provided by the seller.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
      );
    }

    final totalChars =
        blocks.fold<int>(0, (sum, b) => sum + b.plainTextLength);
    final needsCollapse = totalChars > 280 || blocks.length > 4;
    final visibleBlocks =
        (!needsCollapse || _expanded) ? blocks : blocks.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final block in visibleBlocks) ...[
          _renderBlock(context, block),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (needsCollapse)
          InkWell(
            key: const Key('pdp_description_toggle'),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                _expanded ? 'Show Less' : 'Read Full Description',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.brandBlue700,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _renderBlock(BuildContext context, _ContentBlock block) {
    final baseStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: AppColors.textBody,
          height: 1.45,
        );

    switch (block.kind) {
      case _BlockKind.heading:
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text.rich(
            _buildSpan(
              block.rawText,
              baseStyle?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                fontSize: 14.5,
              ),
            ),
          ),
        );
      case _BlockKind.bullet:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 3, right: 8),
              child: Icon(Icons.circle, size: 6, color: AppColors.brandBlue700),
            ),
            Expanded(child: Text.rich(_buildSpan(block.rawText, baseStyle))),
          ],
        );
      case _BlockKind.numbered:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '${block.orderIndex}.',
                style: baseStyle?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandBlue800,
                ),
              ),
            ),
            Expanded(child: Text.rich(_buildSpan(block.rawText, baseStyle))),
          ],
        );
      case _BlockKind.paragraph:
        return Text.rich(_buildSpan(block.rawText, baseStyle));
    }
  }

  List<_ContentBlock> _parsePlainParagraphs(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return const [];
    return clean
        .split(RegExp(r'\r?\n+'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .map((p) => _ContentBlock(kind: _BlockKind.paragraph, rawText: p))
        .toList();
  }

  List<_ContentBlock> _parseBlocks(String html) {
    final blocks = <_ContentBlock>[];
    var normalized = html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .trim();

    final blockTokenRegex = RegExp(
      r'<(h2|h3|h4|p|ul|ol)\b[^>]*>([\s\S]*?)<\/\1>',
      caseSensitive: false,
    );
    var cursor = 0;

    for (final match in blockTokenRegex.allMatches(normalized)) {
      if (match.start > cursor) {
        final loose = _stripAllTags(normalized.substring(cursor, match.start));
        if (loose.isNotEmpty) {
          blocks.add(_ContentBlock(kind: _BlockKind.paragraph, rawText: loose));
        }
      }
      final tag = (match.group(1) ?? '').toLowerCase();
      final inner = match.group(2) ?? '';
      if (tag == 'h2' || tag == 'h3' || tag == 'h4') {
        final cleanHeading = inner.trim();
        if (cleanHeading.isNotEmpty) {
          blocks.add(
            _ContentBlock(kind: _BlockKind.heading, rawText: cleanHeading),
          );
        }
      } else if (tag == 'ul' || tag == 'ol') {
        final liRegex =
            RegExp(r'<li\b[^>]*>([\s\S]*?)<\/li>', caseSensitive: false);
        var idx = 1;
        for (final li in liRegex.allMatches(inner)) {
          final itemText = (li.group(1) ?? '').trim();
          if (itemText.isNotEmpty) {
            blocks.add(
              _ContentBlock(
                kind: tag == 'ol' ? _BlockKind.numbered : _BlockKind.bullet,
                rawText: itemText,
                orderIndex: idx++,
              ),
            );
          }
        }
      } else {
        final pText = inner.trim();
        if (pText.isNotEmpty) {
          blocks.add(_ContentBlock(kind: _BlockKind.paragraph, rawText: pText));
        }
      }
      cursor = match.end;
    }

    if (cursor < normalized.length) {
      final tail = _stripAllTags(normalized.substring(cursor));
      if (tail.isNotEmpty) {
        blocks.add(_ContentBlock(kind: _BlockKind.paragraph, rawText: tail));
      }
    }

    return blocks;
  }

  TextSpan _buildSpan(String htmlFragment, TextStyle? baseStyle) {
    final spans = <InlineSpan>[];
    final inlineRegex = RegExp(
      r'<(b|strong|i|em|u)>([\s\S]*?)<\/\1>',
      caseSensitive: false,
    );
    var cursor = 0;
    for (final m in inlineRegex.allMatches(htmlFragment)) {
      if (m.start > cursor) {
        spans.add(
          TextSpan(
            text: _decodeEntities(
              _stripAllTags(htmlFragment.substring(cursor, m.start)),
            ),
          ),
        );
      }
      final tag = (m.group(1) ?? '').toLowerCase();
      final inner = _decodeEntities(_stripAllTags(m.group(2) ?? ''));
      TextStyle? style = baseStyle;
      if (tag == 'b' || tag == 'strong') {
        style = baseStyle?.copyWith(fontWeight: FontWeight.w800);
      } else if (tag == 'i' || tag == 'em') {
        style = baseStyle?.copyWith(fontStyle: FontStyle.italic);
      } else if (tag == 'u') {
        style = baseStyle?.copyWith(decoration: TextDecoration.underline);
      }
      spans.add(TextSpan(text: inner, style: style));
      cursor = m.end;
    }

    if (cursor < htmlFragment.length) {
      spans.add(
        TextSpan(
          text: _decodeEntities(
            _stripAllTags(htmlFragment.substring(cursor)),
          ),
        ),
      );
    }

    return TextSpan(style: baseStyle, children: spans);
  }

  String _stripAllTags(String s) =>
      s.replaceAll(RegExp(r'<[^>]*>'), '').trim();

  String _decodeEntities(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ');
}

enum _BlockKind { paragraph, heading, bullet, numbered }

class _ContentBlock {
  final _BlockKind kind;
  final String rawText;
  final int orderIndex;

  const _ContentBlock({
    required this.kind,
    required this.rawText,
    this.orderIndex = 0,
  });

  int get plainTextLength => rawText.replaceAll(RegExp(r'<[^>]*>'), '').length;
}
