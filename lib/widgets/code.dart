import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../data/models.dart';

const _keywords = {
  'auto',
  'break',
  'case',
  'const',
  'continue',
  'default',
  'do',
  'else',
  'enum',
  'extern',
  'for',
  'goto',
  'if',
  'inline',
  'register',
  'restrict',
  'return',
  'sizeof',
  'static',
  'struct',
  'switch',
  'typedef',
  'union',
  'volatile',
  'while',
  'NULL',
  'true',
  'false',
};

const _types = {
  'char',
  'double',
  'float',
  'int',
  'long',
  'short',
  'signed',
  'unsigned',
  'void',
  'bool',
  'size_t',
  'FILE',
  'uint8_t',
  'int32_t',
  'uint32_t',
  'int64_t',
};

final _token = RegExp(
  r'(?<comment>//[^\n]*|/\*[\s\S]*?\*/)'
  r'|(?<pre>^[ \t]*#\s*\w+(?:[ \t]*<[^>\n]*>)?)'
  r'|(?<str>"(?:\\.|[^"\\\n])*"'
  "|'(?:\\\\.|[^'\\\\\\n])*')"
  r'|(?<num>\b(?:0[xX][\da-fA-F]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)[uUlLfF]*\b)'
  r'|(?<word>\b[A-Za-z_]\w*\b)',
  multiLine: true,
);

/// Splits C source into colored spans.
List<TextSpan> highlightC(String source, {double size = 14}) {
  final spans = <TextSpan>[];
  var last = 0;
  for (final m in _token.allMatches(source)) {
    if (m.start > last) {
      spans.add(
        TextSpan(
          text: source.substring(last, m.start),
          style: codeStyle(size: size, color: CodeColors.punctuation),
        ),
      );
    }
    final text = m.group(0)!;
    final Color color;
    if (m.namedGroup('comment') != null) {
      color = CodeColors.comment;
    } else if (m.namedGroup('pre') != null) {
      color = CodeColors.preprocessor;
    } else if (m.namedGroup('str') != null) {
      color = CodeColors.string;
    } else if (m.namedGroup('num') != null) {
      color = CodeColors.number;
    } else if (_keywords.contains(text)) {
      color = CodeColors.keyword;
    } else if (_types.contains(text)) {
      color = CodeColors.type;
    } else if (RegExp(r'^\s*\(').hasMatch(source.substring(m.end))) {
      color = CodeColors.function;
    } else {
      color = CodeColors.text;
    }
    spans.add(
      TextSpan(
        text: text,
        style: codeStyle(size: size, color: color),
      ),
    );
    last = m.end;
  }
  if (last < source.length) {
    spans.add(
      TextSpan(
        text: source.substring(last),
        style: codeStyle(size: size, color: CodeColors.punctuation),
      ),
    );
  }
  return spans;
}

/// Heuristic: does this text read like C source rather than prose?
bool looksLikeCode(String text) {
  final t = text.trim();
  if (t.isEmpty) return false;
  return t.startsWith('#') ||
      RegExp(r'[;{}]\s*$', multiLine: true).hasMatch(t) ||
      RegExp(r'^\s*(int|void|char|float|double|return|printf|scanf|for|while|if)\b').hasMatch(t) ||
      RegExp(r'\w+\s*\([^)]*\)\s*;').hasMatch(t);
}

/// Splits a question into a prose prompt and an optional code snippet.
/// Questions are stored as one string, with code on the lines after the
/// prompt.
({String prompt, String? code}) splitPrompt(String text) {
  final lines = text.trimRight().split('\n');
  if (lines.length == 1) {
    return looksLikeCode(text) && !text.trim().endsWith('?')
        ? (prompt: '', code: text.trim())
        : (prompt: text.trim(), code: null);
  }
  var firstCode = lines.indexWhere(looksLikeCode);
  if (firstCode < 0) return (prompt: text.trim(), code: null);
  // Keep code lines that precede the first obvious one (e.g. blank lines, braces).
  while (firstCode > 0 && lines[firstCode - 1].trim().isNotEmpty && !_isProse(lines[firstCode - 1])) {
    firstCode--;
  }
  final prompt = lines.take(firstCode).join('\n').trim();
  final code = lines.skip(firstCode).join('\n').trimRight();
  return (prompt: prompt, code: _dedent(code));
}

bool _isProse(String line) {
  final t = line.trim();
  return t.endsWith('?') || t.endsWith(':') || (t.endsWith('.') && t.split(' ').length > 3);
}

String _dedent(String code) {
  final lines = code.split('\n');
  final indents = lines.where((l) => l.trim().isNotEmpty).map((l) => l.length - l.trimLeft().length);
  if (indents.isEmpty) return code;
  final min = indents.reduce((a, b) => a < b ? a : b);
  return lines.map((l) => l.length >= min ? l.substring(min) : l.trimLeft()).join('\n');
}

/// An editor-style window showing C code, optionally with [BLANK] slots
/// rendered by [blankBuilder].
class CodeWindow extends StatelessWidget {
  const CodeWindow({super.key, required this.code, this.fileName = 'main.c', this.blankBuilder, this.fontSize = 15});

  final String code;
  final String fileName;
  final Widget Function(int position)? blankBuilder;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final lines = splitIntoLines(blankBuilder == null ? [LiteralPart(code)] : parseBlanks(code));
    final gutterWidth = '${lines.length}'.length * fontSize * 0.62 + 12;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: CodeColors.background,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 4), blurRadius: 0)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: CodeColors.header,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                for (final dot in const [Color(0xFFF38BA8), Color(0xFFF9E2AF), Color(0xFFA6E3A1)]) ...[
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 7),
                ],
                const SizedBox(width: 6),
                Text(fileName, style: codeStyle(size: 12, color: CodeColors.comment)),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(8, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < lines.length; i++)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: gutterWidth,
                        child: Text(
                          '${i + 1}',
                          textAlign: TextAlign.right,
                          style: codeStyle(size: fontSize * 0.85, color: CodeColors.lineNumber),
                        ),
                      ),
                      const SizedBox(width: 14),
                      _CodeLine(parts: lines[i], fontSize: fontSize, blankBuilder: blankBuilder),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeLine extends StatelessWidget {
  const _CodeLine({required this.parts, required this.fontSize, this.blankBuilder});

  final List<TextPart> parts;
  final double fontSize;
  final Widget Function(int position)? blankBuilder;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          for (final p in parts)
            switch (p) {
              LiteralPart(:final text) => TextSpan(children: highlightC(text, size: fontSize)),
              BlankPart(:final position) => WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                  child: blankBuilder!(position),
                ),
              ),
            },
        ],
      ),
      softWrap: false,
    );
  }
}

/// Splits parsed text into lines, keeping blanks where they occur.
List<List<TextPart>> splitIntoLines(List<TextPart> parts) {
  final lines = <List<TextPart>>[[]];
  for (final p in parts) {
    if (p is LiteralPart) {
      final pieces = p.text.split('\n');
      for (var i = 0; i < pieces.length; i++) {
        if (i > 0) lines.add([]);
        if (pieces[i].isNotEmpty) lines.last.add(LiteralPart(pieces[i]));
      }
    } else {
      lines.last.add(p);
    }
  }
  return lines;
}
