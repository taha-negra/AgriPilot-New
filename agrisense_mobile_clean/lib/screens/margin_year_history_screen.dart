import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/empty_state.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_panel.dart';
import '../widgets/detail/detail_info_row.dart';
import '../widgets/margin/margin_bars.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_fade.dart';

class MarginYearHistoryScreen extends StatefulWidget {
  const MarginYearHistoryScreen({
    super.key,
    required this.user,
    required this.parcel,
  });

  final AppUser user;
  final FarmParcel parcel;

  @override
  State<MarginYearHistoryScreen> createState() =>
      _MarginYearHistoryScreenState();
}

class _MarginYearHistoryScreenState extends State<MarginYearHistoryScreen>
    with LiveServerData {
  final _api = EconomicMarginApi();

  bool _isLoading = true;
  String? _error;
  List<EconomicMarginYearHistory> _rows = const [];

  @override
  List<String> get serverData => const ['/gestion-economique/parcelles/'];

  @override
  Future<void> reloadQuietly() => _loadHistory();

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final parcelId = widget.parcel.backendId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error =
            'Cette parcelle doit être enregistrée pour afficher son historique.';
      });
      return;
    }
    setState(() {
      _isLoading = _rows.isEmpty;
      _error = null;
    });
    try {
      final rows = await _api.parcelHistory(parcelId: parcelId);
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _isLoading = false;
      });
    } on EconomicMarginApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de l’historique économique impossible.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(title: 'Historique des marges'),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadHistory,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    DetailHeader(
                      leading: ParcelThumbnail(
                        points: widget.parcel.points,
                        size: 40,
                      ),
                      title: widget.parcel.name,
                      subtitle: 'Résultat de chaque campagne',
                    ),
                    const SizedBox(height: 16),
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const AgriListSkeleton()
                        else if (_error != null)
                          AgriErrorState(
                            message: _error!,
                            onRetry: _loadHistory,
                          )
                        else if (_rows.isEmpty)
                          const EmptyState(
                            icon: Icons.timeline_rounded,
                            title: 'Aucun historique',
                            subtitle:
                                'Aucune donnée économique disponible par année pour cette parcelle.',
                          )
                        else
                          YearMargins(rows: _rows),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Marge de chaque année, la plus récente en premier, à la même échelle.
class YearMargins extends StatelessWidget {
  const YearMargins({super.key, required this.rows});

  final List<EconomicMarginYearHistory> rows;

  static bool _isFinal(EconomicMarginYearHistory row) =>
      row.status.toUpperCase() == 'FINAL';

  @override
  Widget build(BuildContext context) {
    final sorted = [...rows]..sort((a, b) => b.year.compareTo(a.year));
    final highest = rows.fold<double>(
      1,
      (highest, row) => math.max(highest, math.max(row.revenue, row.charges)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanel(
          children: [
            const MarginLegend(),
            for (final row in sorted)
              MarginRow(
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${row.year}',
                      style: AppTextStyles.figure.copyWith(fontSize: 18),
                    ),
                    Text(
                      _isFinal(row) ? 'Résultat final' : 'Résultat provisoire',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
                margin: row.margin,
                revenue: row.revenue,
                charges: row.charges,
                highest: highest,
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (sorted.any((row) => !_isFinal(row)))
          const Text(
            'Un résultat provisoire peut encore évoluer jusqu’à la fin de la campagne.',
            style: AppTextStyles.bodySmall,
          ),
        if (sorted.length == 1)
          const Text(
            'Les prochaines campagnes s’ajouteront ici, année par année.',
            style: AppTextStyles.bodySmall,
          ),
      ],
    );
  }
}
