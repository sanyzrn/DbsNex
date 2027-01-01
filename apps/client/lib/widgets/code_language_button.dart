import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'nex_dialog.dart';

/// Editing tools shared by quick capture and the full snippet editor.
class NexCodeToolbar extends StatelessWidget {
  const NexCodeToolbar({
    super.key,
    required this.pickerKey,
    required this.language,
    required this.controller,
    required this.focus,
    required this.onSelected,
    this.onEdited,
    this.rawLanguage,
    this.showIndentation = true,
    this.enabled = true,
  });
  final Key pickerKey;
  final NexCodeLanguage language;
  final String? rawLanguage;
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<NexCodeLanguage> onSelected;
  final ValueChanged<String>? onEdited;
  final bool showIndentation;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final refocus = focus.hasFocus;
    final picked = await nexShowSheet<NexCodeLanguage>(
      context: context,
      builder: (context) =>
          _LanguagePalette(language: language, rawLanguage: rawLanguage),
    );
    if (!context.mounted) return;
    if (picked != null) onSelected(picked);
    if (refocus) focus.requestFocus();
  }

  void _indent(bool remove) {
    nexIndentCode(controller, remove: remove);
    onEdited?.call(controller.text);
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = nexCodeLanguageLabel(
      context,
      language,
      rawLanguage: rawLanguage,
    );
    return TextFieldTapRegion(
      child: Row(
        children: [
          Expanded(
            child: _LanguageSuggestionPicker(
              pickerKey: pickerKey,
              language: language,
              rawLanguage: rawLanguage,
              controller: controller,
              enabled: enabled,
              label: label,
              onPick: () => _pick(context),
              onSelected: onSelected,
            ),
          ),
          if (showIndentation) ...[
            IconButton(
              tooltip: l10n.codeOutdent,
              onPressed: enabled ? () => _indent(true) : null,
              icon: const Icon(
                Icons.format_indent_decrease,
                textDirection: TextDirection.ltr,
              ),
            ),
            IconButton(
              tooltip: l10n.codeIndent,
              onPressed: enabled ? () => _indent(false) : null,
              icon: const Icon(
                Icons.format_indent_increase,
                textDirection: TextDirection.ltr,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Indent or outdent the cursor's line or all selected lines.
void nexIndentCode(TextEditingController controller, {required bool remove}) {
  final before = controller.value;
  final text = before.text;
  final selection = before.selection.isValid
      ? before.selection
      : TextSelection.collapsed(offset: text.length);
  final start = selection.start;
  final end = selection.end;
  final first = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
  final changes = <(int, int)>[];
  var line = first;
  do {
    final delta = !remove
        ? 2
        : text.startsWith('\t', line)
        ? -1
        : text.startsWith('  ', line)
        ? -2
        : text.startsWith(' ', line)
        ? -1
        : 0;
    if (delta != 0) changes.add((line, delta));
    final next = text.indexOf('\n', line);
    if (next < 0) break;
    line = next + 1;
  } while (line < end);
  if (changes.isEmpty) return;
  final output = StringBuffer();
  var cursor = 0;
  for (final (index, delta) in changes) {
    output.write(text.substring(cursor, index));
    if (delta > 0) output.write('  ');
    cursor = delta < 0 ? index - delta : index;
  }
  output.write(text.substring(cursor));
  int mapped(int offset) {
    var result = offset;
    for (final (index, delta) in changes) {
      if (index > offset) break;
      result += delta < 0 ? delta.clamp(index - offset, 0) : delta;
    }
    return result;
  }

  controller.value = TextEditingValue(
    text: output.toString(),
    selection: selection.copyWith(
      baseOffset: mapped(selection.baseOffset),
      extentOffset: mapped(selection.extentOffset),
    ),
  );
}

// A hint only: ambiguous input keeps its chosen language. Match a bounded
// prefix so a large paste never makes the keyboard wait for a full scan.
final _languageHints = <NexCodeLanguage, RegExp>{
  NexCodeLanguage.php: RegExp(r'<\?php\b', caseSensitive: false),
  NexCodeLanguage.html: RegExp(
    r'^<(?:!doctype\s+html|html|div|table|head|body|section|script|style)\b',
    caseSensitive: false,
  ),
  NexCodeLanguage.dart: RegExp(
    r"""^(?:import\s+['"](?:dart:|package:)|void\s+main\s*\()""",
  ),
  NexCodeLanguage.python: RegExp(
    r'^(?:(?:async\s+)?def\s+\w+\s*\(|from\s+\S+\s+import\s|#![^\n]*python)',
  ),
  NexCodeLanguage.typescript: RegExp(
    r'^(?:(?:export\s+)?(?:interface|type)\s+\w+\s*[={]|(?:const|let)\s+\w+\s*:\s*\w+)',
  ),
  NexCodeLanguage.kotlin: RegExp(r'^(?:fun\s+\w+\s*\(|data\s+class\s+)'),
  NexCodeLanguage.java: RegExp(r'^(?:import\s+java\.|public\s+class\s+)'),
  NexCodeLanguage.swift: RegExp(r'^import\s+(?:Foundation|SwiftUI|UIKit)\b'),
  NexCodeLanguage.cpp: RegExp(
    r'^(?:#include\s*<(?:iostream|vector|string|memory)>|(?:using\s+namespace\s+)?std::)',
  ),
  NexCodeLanguage.c: RegExp(r'^#include\s*<\w+\.h>'),
  NexCodeLanguage.csharp: RegExp(
    r'^(?:using\s+System[.;]|namespace\s+[\w.]+\s*;)',
  ),
  NexCodeLanguage.go: RegExp(r'^package\s+main\s*(?:\n|$)'),
  NexCodeLanguage.rust: RegExp(r'^(?:pub\s+)?(?:fn\s+\w+\s*\(|use\s+[\w:]+::)'),
  NexCodeLanguage.sql: RegExp(
    r'^(?:select\s+[^;]+\s+from\s+\w|create\s+table|insert\s+into|update\s+\w+\s+set)\b',
    caseSensitive: false,
  ),
  NexCodeLanguage.bash: RegExp(r'^#![^\n]*\b(?:bash|sh|zsh)\b'),
  NexCodeLanguage.yaml: RegExp(r'^---\s*\n[\w-]+:\s'),
  NexCodeLanguage.xml: RegExp(r'^<\?xml\b', caseSensitive: false),
  NexCodeLanguage.markdown: RegExp(r'^#{1,6}\s+[^\n]+\n\s*\n'),
  NexCodeLanguage.javascript: RegExp(
    r'^(?:(?:export\s+)?(?:async\s+)?function\s+\w+\s*\(|(?:const|let)\s+\w+\s*=)',
  ),
  NexCodeLanguage.json: RegExp(r'^\s*[\[{]\s*\{?\s*"[^"\n]+"\s*:'),
  NexCodeLanguage.css: RegExp(
    r'^(?:@(?:media|charset|keyframes)\b|[^{};<>]+\{\s*(?:--)?[a-z-]+\s*:)',
  ),
};

String _codeLanguagePrefix(String source) {
  var end = math.min(768, source.length);
  // Never cut between the halves of a surrogate pair.
  if (end < source.length &&
      end > 0 &&
      (source.codeUnitAt(end - 1) & 0xFC00) == 0xD800) {
    end--;
  }
  return source.substring(0, end).trimLeft();
}

NexCodeLanguage? nexSuggestCodeLanguage(String source) {
  if (NexCodeLanguage.looksLikeDiff(source)) return NexCodeLanguage.diff;
  final prefix = _codeLanguagePrefix(source);
  if (prefix.isEmpty) return null;
  for (final entry in _languageHints.entries) {
    if (entry.value.hasMatch(prefix)) return entry.key;
  }
  return null;
}

class _LanguageSuggestionPicker extends StatefulWidget {
  const _LanguageSuggestionPicker({
    required this.pickerKey,
    required this.language,
    required this.rawLanguage,
    required this.controller,
    required this.enabled,
    required this.label,
    required this.onPick,
    required this.onSelected,
  });

  final Key pickerKey;
  final NexCodeLanguage language;
  final String? rawLanguage;
  final TextEditingController controller;
  final bool enabled;
  final String label;
  final VoidCallback onPick;
  final ValueChanged<NexCodeLanguage> onSelected;

  @override
  State<_LanguageSuggestionPicker> createState() =>
      _LanguageSuggestionPickerState();
}

class _LanguageSuggestionPickerState extends State<_LanguageSuggestionPicker> {
  String _lastPrefix = '';
  NexCodeLanguage? _suggestion;

  @override
  void initState() {
    super.initState();
    _recompute(notify: false);
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(_LanguageSuggestionPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
      _recompute(notify: false);
    } else if (oldWidget.language != widget.language ||
        oldWidget.rawLanguage != widget.rawLanguage) {
      _recompute(notify: false);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  bool get _canSuggest =>
      widget.language == NexCodeLanguage.plainText &&
      widget.rawLanguage == null;

  void _onChanged() => _recompute(notify: true);

  void _recompute({required bool notify}) {
    if (!_canSuggest) {
      if (_suggestion != null || _lastPrefix.isNotEmpty) {
        _lastPrefix = '';
        _suggestion = null;
        if (notify && mounted) setState(() {});
      }
      return;
    }
    final prefix = _codeLanguagePrefix(widget.controller.text);
    if (prefix == _lastPrefix) return;
    _lastPrefix = prefix;
    final next = prefix.isEmpty ? null : nexSuggestCodeLanguage(prefix);
    if (next != _suggestion) {
      _suggestion = next;
      if (notify && mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suggestion = _canSuggest ? _suggestion : null;
    return Row(
      children: [
        Flexible(
          child: TextButton.icon(
            key: widget.pickerKey,
            onPressed: widget.enabled ? widget.onPick : null,
            icon: NexCodeLanguageGlyph(widget.language, size: 18),
            label: Text(
              widget.label,
              semanticsLabel: '${l10n.codeLanguage}: ${widget.label}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (suggestion != null)
          Flexible(
            child: TextButton(
              key: const ValueKey('code-language-suggestion'),
              onPressed: widget.enabled
                  ? () => widget.onSelected(suggestion)
                  : null,
              child: Text(
                '${nexCodeLanguageLabel(context, suggestion)}?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                semanticsLabel:
                    '${l10n.codeSuggestedLanguage}: ${nexCodeLanguageLabel(context, suggestion)}',
              ),
            ),
          ),
      ],
    );
  }
}

class _LanguagePalette extends StatelessWidget {
  const _LanguagePalette({required this.language, this.rawLanguage});
  final NexCodeLanguage language;
  final String? rawLanguage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return NexSheetBody(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(context).codeLanguage,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.md),
            Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              children: [
                if (rawLanguage != null)
                  Chip(
                    label: Text(rawLanguage!),
                    avatar: const Icon(Icons.check, size: 16),
                  ),
                for (final lang in NexCodeLanguage.selectable)
                  ChoiceChip(
                    label: Text(nexCodeLanguageLabel(context, lang)),
                    avatar: NexCodeLanguageGlyph(lang, size: 18),
                    showCheckmark: false,
                    selected: rawLanguage == null && lang == language,
                    onSelected: (_) => Navigator.of(context).pop(lang),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What a language is called where a person reads it.
///
/// The names are proper nouns and stay close to their own spelling; only the
/// one that is a description — plain text — is fully translated. An unknown
/// fence keeps the string it arrived with.
String nexCodeLanguageLabel(
  BuildContext context,
  NexCodeLanguage language, {
  String? rawLanguage,
}) {
  final raw = rawLanguage?.trim() ?? '';
  if (raw.isNotEmpty) return raw;
  final l10n = AppLocalizations.of(context);
  return switch (language) {
    NexCodeLanguage.plainText => l10n.codeLanguagePlainText,
    NexCodeLanguage.dart => l10n.codeLanguageDart,
    NexCodeLanguage.javascript => l10n.codeLanguageJavaScript,
    NexCodeLanguage.python => l10n.codeLanguagePython,
    NexCodeLanguage.json => l10n.codeLanguageJson,
    NexCodeLanguage.html => l10n.codeLanguageHtml,
    NexCodeLanguage.css => l10n.codeLanguageCss,
    NexCodeLanguage.php => l10n.codeLanguagePhp,
    _ => language.label,
  };
}
