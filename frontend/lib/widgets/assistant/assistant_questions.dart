import 'package:flutter/material.dart';

import '../../utils/format_helpers.dart';
import '../../utils/search_normalizer.dart';

class AssistantSuggestion {
  const AssistantSuggestion(this.icon, this.text);

  final IconData icon;
  final String text;
}

/// Questions proposées, sans celles déjà posées dans la conversation.
///
/// Avec une parcelle, chaque question commence par son nom : elle reste ainsi
/// compréhensible dans la liste des conversations.
List<AssistantSuggestion> assistantSuggestions({
  String? parcelName,
  Iterable<String> asked = const [],
}) {
  final all = parcelName == null
      ? const [
          AssistantSuggestion(
            Icons.event_note_outlined,
            'Quelles sont les tâches à faire sur toutes les parcelles ?',
          ),
          AssistantSuggestion(
            Icons.flag_outlined,
            'Quelles parcelles ont besoin d’attention cette semaine ?',
          ),
          AssistantSuggestion(
            Icons.payments_outlined,
            'Analyse les coûts et les ventes de mon exploitation.',
          ),
          AssistantSuggestion(
            Icons.trending_up,
            'Quelle parcelle est la plus rentable ?',
          ),
          AssistantSuggestion(
            Icons.pie_chart_outline,
            'Quels sont mes plus gros postes de dépense ?',
          ),
        ]
      : [
          AssistantSuggestion(
            Icons.event_note_outlined,
            '$parcelName : que faut-il faire maintenant ?',
          ),
          AssistantSuggestion(
            Icons.payments_outlined,
            '$parcelName : combien a-t-elle coûté jusqu’ici ?',
          ),
          AssistantSuggestion(
            Icons.trending_up,
            '$parcelName : est-elle rentable ?',
          ),
          AssistantSuggestion(
            Icons.agriculture_outlined,
            '$parcelName : quelles sont les dernières opérations ?',
          ),
        ];
  final done = asked.map(normalizeSearchText).toSet();
  return all
      .where((item) => !done.contains(normalizeSearchText(item.text)))
      .toList();
}

/// Ajoute le nom de la parcelle choisie si la question ne le dit pas déjà.
String questionAboutParcel(String question, String? parcelName) {
  if (parcelName == null || normalizedSearchContains(question, parcelName)) {
    return question;
  }
  final startsLikeSentence = RegExp(r'^[A-ZÀ-Ý][a-zà-ÿ’]').hasMatch(question);
  final rest = startsLikeSentence
      ? question[0].toLowerCase() + question.substring(1)
      : question;
  return '$parcelName : $rest';
}

/// Jour d'une conversation : « Aujourd’hui », « Hier », « 4 mai 2026 ».
String conversationDay(String? iso, {DateTime? now}) {
  final date = DateTime.tryParse(iso ?? '')?.toLocal();
  if (date == null) return '';
  final today = now ?? DateTime.now();
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days <= 0) return 'Aujourd’hui';
  if (days == 1) return 'Hier';
  return longDate(date);
}
