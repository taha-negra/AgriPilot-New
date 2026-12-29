import 'package:flutter/material.dart';

import 'agri_filter_chips.dart';

/// Années où tombent ces dates, la plus récente d'abord. Comme dans Marges, une
/// campagne va de janvier à décembre.
List<int> campaignYears(Iterable<String?> dates) =>
    {for (final date in dates) ?campaignYearOf(date)}.toList()
      ..sort((a, b) => b.compareTo(a));

int? campaignYearOf(String? date) => DateTime.tryParse(date ?? '')?.year;

/// Choix de la campagne, dans les pages qui en montrent une à la fois.
class CampaignYearChips extends StatelessWidget {
  const CampaignYearChips({
    super.key,
    required this.years,
    required this.selected,
    required this.onSelect,
  });

  final List<int> years;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => AgriFilterChips<int>(
    values: years,
    selected: selected,
    labelOf: (year) => 'Campagne $year',
    onSelect: onSelect,
  );
}
