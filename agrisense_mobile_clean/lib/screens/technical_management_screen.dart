import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../navigation/main_navigation.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_placeholder_screen.dart';
import '../widgets/animated_tap_scale.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/profile_icon_button.dart';
import 'agricultural_operation_entry_screen.dart';
import 'connected_sensors_screen.dart';
import 'equipment_screen.dart';
import 'main_oeuvre_screen.dart';
import 'planning_screen.dart';
import 'stock_hub_screen.dart';
import 'profile_screen.dart';

class TechnicalManagementScreen extends StatefulWidget {
  const TechnicalManagementScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<TechnicalManagementScreen> createState() =>
      _TechnicalManagementScreenState();
}

class _TechnicalManagementScreenState extends State<TechnicalManagementScreen> {
  late AppUser _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  Future<void> _openProfile() async {
    final updatedUser = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (updatedUser == null || !mounted) return;
    setState(() => _currentUser = updatedUser);
  }

  void _openModule(_TechnicalSection section) {
    if (section == _TechnicalSection.planification) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlanningScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
          ),
        ),
      );
      return;
    }

    if (section == _TechnicalSection.inputsStocks) {
      // Le bouton "Stock" ouvre desormais un hub avec 2 sous-categories
      // (Stock intrants + Stock production). Cette unification supprime
      // la duplication "Recoltes" / "Stock de recolte" qui existait
      // anciennement dans la Gestion economique.
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StockHubScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
          ),
        ),
      );
      return;
    }

    if (section == _TechnicalSection.operations) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AgriculturalOperationsScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
          ),
        ),
      );
      return;
    }

    if (section == _TechnicalSection.workforce) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MainOeuvreScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
          ),
        ),
      );
      return;
    }

    if (section == _TechnicalSection.equipment) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => EquipmentScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
          ),
        ),
      );
      return;
    }

    if (section == _TechnicalSection.sensors) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ConnectedSensorsScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _TechnicalModulePlaceholderScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          section: section,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Gestion technique',
                  actions: [
                    IconButton(
                      onPressed: _openProfile,
                      icon: const Icon(Icons.account_circle_outlined),
                      tooltip: 'Profil',
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
                    children: [
                      Text(
                        widget.exploitation.name.isEmpty
                            ? 'Exploitation'
                            : widget.exploitation.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 24),
                      _TechnicalGrid(onOpen: _openModule),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TechnicalGrid extends StatelessWidget {
  const _TechnicalGrid({required this.onOpen});

  final ValueChanged<_TechnicalSection> onOpen;

  @override
  Widget build(BuildContext context) {
    const sections = _TechnicalSection.values;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sections.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 38,
        childAspectRatio: 1.42,
      ),
      itemBuilder: (context, index) {
        final section = sections[index];
        return _TechnicalCard(section: section, onTap: () => onOpen(section));
      },
    );
  }
}

class _TechnicalCard extends StatelessWidget {
  const _TechnicalCard({required this.section, required this.onTap});

  final _TechnicalSection section;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Couleur derivee de l'index de la section pour donner de la variete
    // visuelle (sans toucher au modele de donnees).
    final accent = _accentFor(section);
    return AnimatedTapScale(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.10),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [accent, Color.lerp(accent, Colors.black, 0.18)!],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Icon(section.icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              section.label,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
                height: 1.22,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _accentFor(_TechnicalSection section) {
    // Mapping nom -> palette agricole thematique. Pas de dependance metier,
    // juste un coup de pinceau visuel.
    const palette = <Color>[
      AppColors.primary,
      AppColors.leaf,
      AppColors.sky,
      AppColors.earth,
      AppColors.wheat,
      AppColors.soil,
    ];
    return palette[section.index % palette.length];
  }
}

class AgriculturalOperationsScreen extends StatefulWidget {
  const AgriculturalOperationsScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<AgriculturalOperationsScreen> createState() {
    return _AgriculturalOperationsScreenState();
  }
}

class _AgriculturalOperationsScreenState
    extends State<AgriculturalOperationsScreen> {
  late AppUser _currentUser;
  // Note : la barre de recherche a ete retiree de cette page d'accueil
  // (les 9 categories sont peu nombreuses, donc pas besoin de filtrer).
  // La recherche d'operation reste disponible UNIQUEMENT dans l'historique
  // (_RealizedOperationsHistoryListView) ou la liste peut etre tres longue.

  static const _categories = [
    _AgriculturalOperationCategory(
      title: 'Préparation du sol',
      key: 'Preparation du sol',
      subtitle: 'Détails',
      icon: Icons.terrain_outlined,
      color: Color(0xFF8A6A32),
    ),
    _AgriculturalOperationCategory(
      title: 'Semis & plantation',
      key: 'Semis & plantation',
      subtitle: 'Détails',
      icon: Icons.spa_outlined,
      color: Color(0xFFB66A31),
    ),
    _AgriculturalOperationCategory(
      title: 'Irrigation',
      key: 'Irrigation',
      subtitle: 'Détails',
      icon: Icons.water_drop_outlined,
      color: Color(0xFF1677A8),
    ),
    _AgriculturalOperationCategory(
      title: 'Fertilisation',
      key: 'Fertilisation',
      subtitle: 'Détails',
      icon: Icons.compost_outlined,
      color: Color(0xFF4D8B33),
    ),
    _AgriculturalOperationCategory(
      title: 'Traitement phytosanitaire',
      key: 'Traitement phytosanitaire',
      subtitle: 'Détails',
      icon: Icons.health_and_safety_outlined,
      color: Color(0xFF2E8C71),
    ),
    _AgriculturalOperationCategory(
      title: 'Entretien cultural',
      key: 'Entretien cultural',
      subtitle: 'Binage, désherbage, buttage',
      icon: Icons.eco_outlined,
      color: Color(0xFF4F8D55),
    ),
    _AgriculturalOperationCategory(
      title: 'Surveillance / suivi cultural',
      key: 'Surveillance / suivi cultural',
      subtitle: 'Observation terrain',
      icon: Icons.visibility_outlined,
      color: Color(0xFF4A7C86),
    ),
    _AgriculturalOperationCategory(
      title: 'Récolte',
      key: 'Recolte',
      subtitle: 'Détails',
      icon: Icons.agriculture_outlined,
      color: Color(0xFF937330),
    ),
    _AgriculturalOperationCategory(
      title: 'Autre',
      key: 'Autre',
      subtitle: 'Opération personnalisée',
      icon: Icons.add_circle_outline,
      color: AppColors.primary,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  Future<void> _openProfile() async {
    final updatedUser = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (updatedUser == null || !mounted) return;
    setState(() => _currentUser = updatedUser);
  }

  void _openCategory(_AgriculturalOperationCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgriculturalOperationEntryScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          categoryTitle: category.title,
          categoryKey: category.key,
          categoryIcon: category.icon,
          categoryColor: category.color,
        ),
      ),
    );
  }

  void _openSavedOperations(AgriculturalOperationsHistoryMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgriculturalOperationsHistoryScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          mode: mode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Les 9 categories d'operations sont affichees directement, sans filtrage,
    // car elles tiennent toutes a l'ecran et le filtrage n'apportait rien.
    final filteredCategories = _categories;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                _OperationsTopBar(onProfileTap: _openProfile),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(28, 10, 28, 24),
                    itemCount: filteredCategories.length + 2,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 13),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _SavedOperationsEntryTile(
                          title: 'Calendrier des réalisations',
                          subtitle:
                              'Voir ce qui a réellement été fait au champ',
                          icon: Icons.calendar_month_outlined,
                          onTap: () => _openSavedOperations(
                            AgriculturalOperationsHistoryMode.calendar,
                          ),
                        );
                      }
                      if (index == 1) {
                        return _SavedOperationsEntryTile(
                          title: 'Historique',
                          subtitle:
                              'Consulter, modifier ou supprimer les opérations saisies',
                          icon: Icons.history_outlined,
                          onTap: () => _openSavedOperations(
                            AgriculturalOperationsHistoryMode.list,
                          ),
                        );
                      }
                      final category = filteredCategories[index - 2];
                      return _AgriculturalOperationTile(
                        category: category,
                        onTap: () => _openCategory(category),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OperationsTopBar extends StatelessWidget {
  const _OperationsTopBar({required this.onProfileTap});

  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 14, 4),
      child: SizedBox(
        height: 42,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: 'Retour',
                onPressed: Navigator.of(context).maybePop,
                icon: const Icon(
                  Icons.arrow_back,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            Text(
              'Opérations agricoles',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Profil',
                onPressed: onProfileTap,
                icon: const Icon(
                  Icons.account_circle_outlined,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedOperationsEntryTile extends StatelessWidget {
  const _SavedOperationsEntryTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgriculturalOperationCategory {
  const _AgriculturalOperationCategory({
    required this.title,
    required this.key,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String title;
  final String key;
  final String subtitle;
  final IconData icon;
  final Color color;
}

class _AgriculturalOperationTile extends StatelessWidget {
  const _AgriculturalOperationTile({
    required this.category,
    required this.onTap,
  });

  final _AgriculturalOperationCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(9),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          height: 57,
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: scheme.primary, width: 1.2),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(category.icon, color: category.color, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      category.subtitle,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.primary, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

// ignore: unused_element
class _AgriculturalOperationPlaceholderScreen extends StatelessWidget {
  const _AgriculturalOperationPlaceholderScreen({
    required this.user,
    required this.exploitation,
    required this.category,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final _AgriculturalOperationCategory category;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Retour',
                        onPressed: Navigator.of(context).maybePop,
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          category.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      SizedBox(width: 48, child: ProfileIconButton(user: user)),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: category.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Icon(
                              category.icon,
                              color: category.color,
                              size: 42,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Formulaire en préparation',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.text,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Cette section sera reliée aux parcelles, aux stocks et au calendrier des opérations. Vous pouvez déjà continuer avec la planification et les intrants.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              height: 1.35,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 18),
                          OutlinedButton.icon(
                            onPressed: Navigator.of(context).maybePop,
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Retour aux opérations'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryDark,
                              side: const BorderSide(
                                color: AppColors.fieldBorder,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TechnicalModulePlaceholderScreen extends StatelessWidget {
  const _TechnicalModulePlaceholderScreen({
    required this.user,
    required this.exploitation,
    required this.section,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final _TechnicalSection section;

  @override
  Widget build(BuildContext context) {
    return AgriPlaceholderScreen(
      title: section.label.replaceAll('\n', ' '),
      icon: section.icon,
      message: '${section.label.replaceAll('\n', ' ')} est en préparation',
      subtitle:
          'Cette partie sera connectée aux données de votre exploitation dans une étape suivante. Les modules Planification, Opérations agricoles et Intrants sont déjà accessibles.',
      activeIndex: 2,
      onNavTap: (index) => navigateToMainSection(
        context,
        index: index,
        currentIndex: 2,
        user: user,
        exploitation: exploitation,
      ),
    );
  }
}

enum _TechnicalSection {
  planification(label: 'Planification', icon: Icons.event_note_outlined),
  operations(label: 'Opérations\nagricoles', icon: Icons.agriculture_outlined),
  inputsStocks(label: 'Stock', icon: Icons.inventory_2_outlined),
  sensors(label: 'Capteurs\nIoT', icon: Icons.sensors_outlined),
  workforce(label: "Main\nd'œuvre", icon: Icons.groups_2_outlined),
  equipment(
    label: 'Équipement\n&\nMatériel',
    icon: Icons.precision_manufacturing_outlined,
  );

  const _TechnicalSection({required this.label, required this.icon});

  final String label;
  final IconData icon;
}
