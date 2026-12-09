import 'package:material_ui/material_ui.dart';

import '../core/abstracts/exceptions.dart';

import '../widgets/notify.dart';

mixin MixinsActionable {
  Future<void> actionableFormSave<T>(
    BuildContext? context, {
    BuildContext? dialogContext,
    T? data,
    Future<void> Function(T)? action,
    String successMessage = "Operation successful",
    String broadcastMessage = "Operation successful",
    VoidCallback? onComplete,
    Object? error,
    bool showMessage = true,
    bool broadcast = false,
  }) async {
    if (error == null) {
      if (action != null && data != null) {
        await action(data);
      }

      if (dialogContext != null && dialogContext.mounted) {
        Navigator.pop(dialogContext);
      }

      onComplete?.call();

      if (showMessage) {
        widgetsNotifySuccess(successMessage, ctx: (context != null && context.mounted) ? context : null);
      }

      if (broadcast) {
        widgetsNotifyBroadcast("success", broadcastMessage);
      }
      return;
    }

    if (error is CoreBaseException) {
      if (showMessage) {
        widgetsNotifyError(error.userMessage, ctx: (context != null && context.mounted) ? context : null);
      }
      return;
    }

    if (showMessage) {
      widgetsNotifyError(error.toString(), ctx: (context != null && context.mounted) ? context : null);
    }
  }

  Future<void> actionableAction<T>(
    BuildContext? context, {
    BuildContext? dialogContext,
    T? data,
    Future<void> Function(T)? action,
    String? successMessage = "Operation successful",
    String? errorMessage = "Operation failed",
    VoidCallback? onComplete,
    VoidCallback? onStart,
    bool showMessage = true,
  }) async {
    try {
      if (action != null && data != null) {
        await action(data);
      }

      onStart?.call();

      if (dialogContext != null && dialogContext.mounted) {
        Navigator.pop(dialogContext);
      }

      onComplete?.call();

      if (showMessage && successMessage != null) {
        widgetsNotifySuccess(successMessage, ctx: (context != null && context.mounted) ? context : null);
      }
    } on CoreBaseException catch (e) {
      if (showMessage) {
        widgetsNotifyError(e.userMessage, ctx: (context != null && context.mounted) ? context : null);
      }
    } catch (e) {
      if (showMessage) {
        widgetsNotifyError(errorMessage ?? e.toString(), ctx: (context != null && context.mounted) ? context : null);
      }
    }
  }
}
