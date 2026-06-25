import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/operation_api.dart';
import '../services/vente_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/profile_icon_button.dart';

class MarginHistoryScreen extends StatefulWidget {
  const MarginHistoryScreen({
    super.key,
    required this.user,
    this.parcel,
    this.exploitationId,
    this.title = 'Détails',
  }) : assert(parcel != null || exploitationId != null);

  final AppUser user;
  final FarmParcel? parcel;
  final int? exploitationId;
  final String title;

  @override
  State<MarginHistoryScreen> createState() => _MarginHistoryScreenState();
}

class _MarginHistoryScreenState extends State<MarginHistoryScreen> {
  final _operationApi = OperationApi();
  final _venteApi = VenteApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  List<_HistoryItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final parcel = widget.parcel;
    final parcelId = parcel?.backendId;
    final exploitationId = widget.exploitationId;
    if (parcel != null && parcelId == null) {
      setState(() {
        _isLoading = false;
        _error =
            'Cette parcelle doit etre enregistree pour afficher ses détails.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = parcelId != null
          ? await Future.wait([
              _operationApi.findByParcelle(parcelId, origine: 'realisation'),
              _venteApi.findByParcel(parcelId),
            ])
          : await Future.wait([
              _operationApi.findRealizedHistoryByExploitation(exploitationId!),
              _venteApi.findByExploitation(exploitationId),
            ]);
      final operations = (results[0] as List<Map<String, dynamic>>)
          .map(OperationCost.fromJson)
          .map(_HistoryItem.fromOperation);
      final ventes = (results[1] as List<ParcelSale>).map(
        _HistoryItem.fromSale,
      );
      final items = [...operations, ...ventes]
        ..sort((a, b) => b.dateKey.compareTo(a.dateKey));
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } on OperationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } on VenteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = "Chargement des détails impossible.";
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: widget.title,
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _loadHistory,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    _ParcelHeader(parcel: widget.parcel),
                    const SizedBox(height: 14),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _MessageCard(message: _error!)
                    else if (_items.isEmpty)
                      const EmptyState(
                        icon: Icons.history_rounded,
                        title: 'Aucun détail',
                        subtitle:
                            'Les ventes et operations realisees de cette parcelle apparaitront ici.',
                      )
                    else
                      for (final item in _items) ...[
                        _HistoryCard(item: item),
                        const SizedBox(height: 10),
                      ],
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

class _HistoryItem {
  const _HistoryItem({
    required this.kind,
    required this.title,
    required this.date,
    required this.amount,
    required this.subtitle,
    this.parcelName,
    required this.icon,
    required this.color,
  });

  final String kind;
  final String title;
  final String? date;
  final double amount;
  final String subtitle;
  final String? parcelName;
  final IconData icon;
  final Color color;

  String get dateKey => date ?? '';

  factory _HistoryItem.fromOperation(OperationCost operation) {
    return _HistoryItem(
      kind: 'Operation',
      title: operation.name,
      date: operation.date,
      amount: operation.totalCost,
      subtitle: 'Coût total ${formatCurrencyMad(operation.totalCost)}',
      parcelName: operation.parcelName,
      icon: Icons.agriculture_outlined,
      color: AppColors.primary,
    );
  }

  factory _HistoryItem.fromSale(ParcelSale sale) {
    return _HistoryItem(
      kind: 'Vente',
      title: sale.product,
      date: sale.saleDate,
      amount: sale.totalAmountMad,
      subtitle:
          '${formatNumber(sale.quantity, decimals: 2)} ${sale.unit} - ${formatCurrencyMad(sale.totalAmountMad)} recus',
      parcelName: sale.sourceParcel,
      icon: Icons.point_of_sale_outlined,
      color: AppColors.info,
    );
  }
}

class _ParcelHeader extends StatelessWidget {
  const _ParcelHeader({this.parcel});

  final FarmParcel? parcel;

  @override
  Widget build(BuildContext context) {
    final parcel = this.parcel;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.map_outlined, color: AppColors.primaryDark),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Parcelle suivie',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  parcel?.name ?? 'Toutes les parcelles',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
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

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item});

  final _HistoryItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(item.icon, color: item.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatDateFr(item.date),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (item.parcelName != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    item.parcelName!,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.kind,
                    style: TextStyle(
                      color: item.color,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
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

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 12,
        offset: const Offset(0, 6),
      ),
    ],
  );
}
