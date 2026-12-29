import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_fonts.dart';
import '../../theme/app_text_styles.dart';

enum AnswerBlockType { heading, paragraph, bullet, numbered, value }

/// Morceau d'une réponse de l'assistant, prêt à afficher.
class AnswerBlock {
  const AnswerBlock(this.type, this.text, {this.label = '', this.level = 0});

  final AnswerBlockType type;
  final String text;

  /// Intitulé d'une valeur, ou numéro d'une ligne numérotée.
  final String label;

  /// Retrait d'une sous-liste.
  final int level;
}

final _bullet = RegExp(r'^(\s*)[-*•]\s+(.+)$');
final _number = RegExp(r'^(\d+)[.)]\s+(.+)$');
final _labelled = RegExp(r'^([^:]{2,60}?)\s*:\s+(.+)$');
final _measure = RegExp(
  r'^[-−]?\d[\d\s\u00a0\u202f.,]*\s*'
  r'((MAD|€)(/\w+)?|ha|hectares?|kg|t|tonnes?|quintaux|L|litres?|%|h|heures?|jours?|mm|°C)$',
  caseSensitive: false,
);

String _plain(String value) => value.replaceAll('**', '').trim();

/// Découpe la réponse en titres, paragraphes, listes et valeurs.
///
/// L'IA oublie souvent les « # » devant ses titres : une ligne courte, sans
/// ponctuation finale, est donc traitée comme un titre. Une liste de montants
/// devient un relevé, intitulé à gauche et valeur à droite.
List<AnswerBlock> parseAnswer(String source) {
  final lines = _normalize(
    source,
  ).split('\n').where((line) => line.trim().isNotEmpty).toList();
  final blocks = <AnswerBlock>[];
  for (var i = 0; i < lines.length; i += 1) {
    if (_bullet.hasMatch(lines[i])) {
      final run = <RegExpMatch>[];
      while (i < lines.length && _bullet.hasMatch(lines[i])) {
        run.add(_bullet.firstMatch(lines[i])!);
        i += 1;
      }
      i -= 1;
      blocks.addAll(_listBlocks(run));
      continue;
    }
    final line = lines[i].trim();
    final numbered = _number.firstMatch(line);
    if (numbered != null) {
      blocks.add(
        AnswerBlock(
          AnswerBlockType.numbered,
          numbered.group(2)!,
          label: '${numbered.group(1)}.',
        ),
      );
    } else if (line.startsWith('#')) {
      final title = _plain(line.replaceFirst(RegExp(r'^#+\s*'), ''));
      if (title.isNotEmpty) {
        blocks.add(AnswerBlock(AnswerBlockType.heading, _withoutColon(title)));
      }
    } else if (_looksLikeHeading(line)) {
      blocks.add(
        AnswerBlock(AnswerBlockType.heading, _withoutColon(_plain(line))),
      );
    } else {
      blocks.add(AnswerBlock(AnswerBlockType.paragraph, line));
    }
  }
  return blocks;
}

List<AnswerBlock> _listBlocks(List<RegExpMatch> run) {
  final items = [for (final match in run) match.group(2)!.trim()];
  RegExpMatch? parts(String item) => _labelled.firstMatch(_plain(item));
  final measures = items
      .where((item) => _measure.hasMatch(parts(item)?.group(2) ?? ''))
      .length;
  final isStatement = measures >= 2 && measures * 2 >= items.length;
  return [
    for (var i = 0; i < items.length; i += 1)
      if (isStatement && (parts(items[i])?.group(2)?.length ?? 99) <= 30)
        AnswerBlock(
          AnswerBlockType.value,
          parts(items[i])!.group(2)!,
          label: parts(items[i])!.group(1)!,
        )
      else
        AnswerBlock(
          AnswerBlockType.bullet,
          items[i],
          level: run[i].group(1)!.length >= 2 ? 1 : 0,
        ),
  ];
}

bool _looksLikeHeading(String line) {
  final text = _plain(line);
  if (text.length > 70 || RegExp(r'[.!?…;,]$').hasMatch(text)) return false;
  // « Coût total : **27 500 MAD** » est une phrase, pas un titre.
  final partlyBold =
      line.contains('**') && !RegExp(r'^\*\*[^*]+\*\*:?$').hasMatch(line);
  final value = _labelled.firstMatch(text)?.group(2) ?? '';
  return !partlyBold && !_measure.hasMatch(value);
}

String _withoutColon(String value) =>
    value.replaceFirst(RegExp(r'\s*:$'), '').trim();

/// Texte à coller ailleurs (message, note) : sans les signes de mise en forme.
String answerPlainText(String source) {
  return _normalize(source)
      .split('\n')
      .map((line) => _plain(line).replaceFirst(RegExp(r'^#+\s*'), ''))
      .join('\n');
}

String _normalize(String value) {
  final normalized = value
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'&amp;', caseSensitive: false), '&')
      .replaceAll(RegExp(r'&lt;', caseSensitive: false), '<')
      .replaceAll(RegExp(r'&gt;', caseSensitive: false), '>');
  return normalized
      .split('\n')
      .map((line) => _tableLine(line) ?? line)
      .join('\n')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Ligne de tableau Markdown changée en liste, `null` si ce n'en est pas une.
String? _tableLine(String value) {
  final row = value.trim();
  if (!row.startsWith('|') || '|'.allMatches(row).length < 2) return null;
  if (RegExp(r'^[|\s:-]+$').hasMatch(row)) return '';
  final cells = row
      .split('|')
      .map((cell) => _plain(cell.replaceAll('`', '')))
      .where((cell) => cell.isNotEmpty)
      .toList();
  if (cells.isEmpty) return '';
  if (cells.length == 1) return '- ${cells.first}';
  return '- **${cells.first}** : ${cells.skip(1).join(', ')}';
}

/// Réponse mise en page : titres, relevés de montants et listes.
class AssistantAnswer extends StatelessWidget {
  const AssistantAnswer({super.key, required this.text});

  final String text;

  static const _body = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 14,
    height: 1.45,
    color: AppColors.text,
  );

  @override
  Widget build(BuildContext context) {
    final blocks = parseAnswer(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i += 1)
          Padding(
            padding: EdgeInsets.only(top: _spaceBefore(blocks, i)),
            child: _block(blocks, i),
          ),
      ],
    );
  }

  static double _spaceBefore(List<AnswerBlock> blocks, int index) {
    if (index == 0) return 0;
    final previous = blocks[index - 1].type;
    return switch (blocks[index].type) {
      AnswerBlockType.heading => previous == AnswerBlockType.heading ? 10 : 20,
      AnswerBlockType.value => previous == AnswerBlockType.value ? 0 : 4,
      AnswerBlockType.paragraph => 8,
      _ => 6,
    };
  }

  static Widget _block(List<AnswerBlock> blocks, int index) {
    final block = blocks[index];
    return switch (block.type) {
      AnswerBlockType.heading => Semantics(
        header: true,
        child: Text(
          block.text,
          style: AppTextStyles.headlineSmall.copyWith(fontSize: 15),
        ),
      ),
      AnswerBlockType.paragraph => _rich(block.text),
      AnswerBlockType.value => _ValueLine(
        label: block.label,
        value: block.text,
        last:
            index + 1 == blocks.length ||
            blocks[index + 1].type != AnswerBlockType.value,
      ),
      AnswerBlockType.numbered => _listLine(
        marker: Text(
          block.label,
          style: _body.copyWith(fontWeight: FontWeight.w600),
        ),
        text: block.text,
        markerWidth: 26,
      ),
      AnswerBlockType.bullet => Padding(
        padding: EdgeInsets.only(left: block.level * 18),
        child: _listLine(
          marker: Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(top: 9),
            decoration: const BoxDecoration(
              color: AppColors.primaryMedium,
              shape: BoxShape.circle,
            ),
          ),
          text: _boldLabel(block.text),
          markerWidth: 16,
        ),
      ),
    };
  }

  /// Met en gras le début d'une ligne « Parcelle de la Source : irrigation… ».
  static String _boldLabel(String value) {
    if (value.contains('**')) return value;
    final parts = RegExp(r'^([^:.]{2,45}?)(\s*:\s+)(.+)$').firstMatch(value);
    if (parts == null) return value;
    return '**${parts.group(1)}**${parts.group(2)}${parts.group(3)}';
  }

  static Widget _listLine({
    required Widget marker,
    required String text,
    required double markerWidth,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: markerWidth,
          child: Align(alignment: Alignment.topLeft, child: marker),
        ),
        Expanded(child: _rich(text)),
      ],
    );
  }

  static Widget _rich(String value) {
    // Une partie sur deux est entre « ** ».
    final parts = value.split('**');
    return Text.rich(
      TextSpan(
        style: _body,
        children: [
          for (var i = 0; i < parts.length; i += 1)
            if (parts[i].isNotEmpty)
              TextSpan(
                text: parts[i],
                style: i.isOdd
                    ? const TextStyle(fontWeight: FontWeight.w600)
                    : null,
              ),
        ],
      ),
    );
  }
}

class _ValueLine extends StatelessWidget {
  const _ValueLine({
    required this.label,
    required this.value,
    required this.last,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final negative = value.startsWith('-') || value.startsWith('−');
    return Container(
      // Au-delà, l'œil ne relie plus l'intitulé à sa valeur.
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              label,
              style: AssistantAnswer._body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              negative ? value.replaceFirst('-', '−') : value,
              textAlign: TextAlign.end,
              style: AppTextStyles.figure.copyWith(
                fontSize: 15,
                color: negative ? AppColors.error : AppColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
