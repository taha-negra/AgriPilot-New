import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/operation_api.dart';
import '../services/planning_api.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_snackbar.dart';
import 'agricultural_operation_entry_screen.dart';
import '../widgets/ask_choice.dart';

enum PlannedCancelChoice { postpone, remove }

/// Demande ce qu'il faut faire d'une opération qu'on ne fera pas à la date
/// prévue.
Future<PlannedCancelChoice?> askPostponeOrRemove(
  BuildContext context,
  String title,
) {
  return askChoice(
    context,
    title: 'Reporter ou retirer ?',
    message: 'Que faire de l’opération « $title » ?',
    answers: const [
      AgriAnswer(
        PlannedCancelChoice.postpone,
        'Reporter',
        detail: 'Elle reste au planning, à une autre date.',
        icon: Icons.event_repeat_outlined,
      ),
      AgriAnswer(
        PlannedCancelChoice.remove,
        'Retirer du planning',
        detail: 'Elle ne sera plus proposée pour cette campagne.',
        icon: Icons.event_busy_outlined,
      ),
    ],
  );
}

/// Ce qu'on peut faire d'une opération planifiée, depuis l'accueil comme depuis
/// la planification.
///
/// Chaque méthode renvoie `true` quand le planning a changé : la page n'a plus
/// qu'à se recharger.
class PlannedOperationActions {
  PlannedOperationActions({
    required this.user,
    required this.exploitation,
    PlanningApi? planningApi,
    OperationApi? operationApi,
  }) : _planningApi = planningApi ?? PlanningApi(),
       _operationApi = operationApi ?? OperationApi();

  final AppUser user;
  final CreatedExploitation exploitation;
  final PlanningApi _planningApi;
  final OperationApi _operationApi;

  /// Ouvre le formulaire de réalisation : date, main-d'œuvre, intrants.
  Future<bool> realize(BuildContext context, int? operationId) async {
    if (!_isSaved(context, operationId)) return false;
    return _attempt(
      context,
      failure: 'Ouverture du formulaire de réalisation impossible.',
      success: 'Opération terminée.',
      action: () async {
        final details = await _planningApi.executionContextForPlannedOperation(
          operationId!,
        );
        if (!context.mounted) return false;
        return _push(
          context,
          PlannedOperationRealizationScreen(
            user: user,
            exploitation: exploitation,
            executionContext: details,
          ),
        );
      },
    );
  }

  /// Corrige une opération déjà terminée.
  Future<bool> editRealization(BuildContext context, int? operationId) async {
    if (operationId == null || operationId <= 0) {
      AgriSnackBar.show(
        context,
        'Le détail de cette opération n’a pas été enregistré.',
        type: AgriSnackType.warning,
      );
      return false;
    }
    return _attempt(
      context,
      failure: 'Ouverture de l’opération impossible.',
      success: 'Opération mise à jour.',
      action: () async {
        final details = await _operationApi.findOne(operationId);
        if (!context.mounted) return false;
        return _push(
          context,
          SavedOperationEditScreen(
            user: user,
            exploitation: exploitation,
            operation: details,
          ),
        );
      },
    );
  }

  /// Propose de reporter l'opération ou de la retirer du planning.
  Future<bool> postponeOrRemove(
    BuildContext context, {
    required int? operationId,
    required String title,
    DateTime? plannedDate,
  }) async {
    if (!_isSaved(context, operationId)) return false;
    final choice = await askPostponeOrRemove(context, title);
    if (choice == null || !context.mounted) return false;
    if (choice == PlannedCancelChoice.postpone) {
      return _postpone(context, operationId!, plannedDate);
    }
    return _attempt(
      context,
      failure: 'Retrait de l’opération impossible.',
      success: 'Opération retirée du planning.',
      action: () async {
        await _planningApi.retirePlannedOperation(operationId!);
        return true;
      },
    );
  }

  Future<bool> _postpone(
    BuildContext context,
    int operationId,
    DateTime? plannedDate,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final from = plannedDate != null && plannedDate.isAfter(today)
        ? plannedDate
        : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateUtils.addDaysToDate(from, 1),
      firstDate: today,
      lastDate: DateTime(2035),
      helpText: 'Nouvelle date',
      cancelText: 'Annuler',
      confirmText: 'Reporter',
    );
    if (picked == null || !context.mounted) return false;
    final day = _apiDate(picked);
    return _attempt(
      context,
      failure: 'Report de l’opération impossible.',
      success: 'Opération reportée au ${longDate(picked)}.',
      action: () async {
        await _planningApi.updatePlannedOperation(
          operationId: operationId,
          payload: {
            'date_planifiee_utilisateur': day,
            'fenetre_planifiee_debut': day,
            'fenetre_planifiee_fin': day,
          },
        );
        return true;
      },
    );
  }

  bool _isSaved(BuildContext context, int? operationId) {
    if (operationId != null && operationId > 0) return true;
    AgriSnackBar.show(
      context,
      'Cette opération n’est pas encore liée à un planning enregistré.',
      type: AgriSnackType.warning,
    );
    return false;
  }

  Future<bool> _push(BuildContext context, Widget screen) async =>
      await Navigator.of(
        context,
      ).push<bool>(MaterialPageRoute(builder: (_) => screen)) ??
      false;

  /// Exécute [action], puis annonce sa réussite ou la raison de son échec.
  Future<bool> _attempt(
    BuildContext context, {
    required Future<bool> Function() action,
    required String success,
    required String failure,
  }) async {
    var error = failure;
    try {
      final changed = await action();
      if (changed && context.mounted) {
        AgriSnackBar.show(context, success, type: AgriSnackType.success);
      }
      return changed;
    } on PlanningApiException catch (exception) {
      error = exception.message;
    } on OperationApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      // Le message par défaut suffit.
    }
    if (context.mounted) {
      AgriSnackBar.show(context, error, type: AgriSnackType.error);
    }
    return false;
  }

  static String _apiDate(DateTime date) =>
      '${date.year}-${'${date.month}'.padLeft(2, '0')}-${'${date.day}'.padLeft(2, '0')}';
}
