import 'package:flutter/material.dart';

import '../navigation/app_modules.dart';
import '../navigation/app_shell.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';

/// Liste des pages d'un onglet, pour le téléphone : l'ordinateur les a toutes
/// dans son menu.
class SectionHubScreen extends StatelessWidget {
  const SectionHubScreen({super.key, required this.section});

  final AppSection section;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(title: section.label),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AgriPanel(
                    dividerIndent: AgriMenuRow.textIndent,
                    children: [
                      for (final module in section.modules)
                        AgriMenuRow(
                          icon: module.icon,
                          title: module.label,
                          subtitle: module.description,
                          onTap: () =>
                              AppShell.maybeOf(context)?.openModule(module),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
