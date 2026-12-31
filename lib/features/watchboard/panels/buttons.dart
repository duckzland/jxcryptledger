import 'package:material_ui/material_ui.dart';

import '../../../mixins/actionable.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/dialogs/alert.dart';
import '../../../widgets/dialogs/show_form.dart';
import '../../watchers/form.dart';
import '../../watchers/model.dart';
import 'controller.dart';
import 'form.dart';
import 'model.dart';

class PanelsButtons extends StatelessWidget with MixinsActionable {
  final PanelsModel tix;
  final PanelsController tixController;
  final WatchersModel? linkedWatcher;
  final void Function() onAction;

  const PanelsButtons({super.key, required this.tix, required this.linkedWatcher, required this.tixController, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final wix = linkedWatcher;

    return Wrap(
      spacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        WidgetsDialogsShowForm(
          icon: Icons.add_alarm,
          initialState: WidgetsButtonActionState.action,
          padding: const EdgeInsets.only(left: 4, right: 4, top: 2, bottom: 2),
          iconSize: 14,
          radius: 4,
          minimumSize: const Size(34, 34),
          tooltip: wix == null ? "Add new rate notification" : "Edit linked rate notification",
          filledMode: true,
          evaluator: (s) {
            if (wix == null) {
              s.normal();
            } else {
              wix.isSpent ? s.error() : s.action();
            }
          },
          buildForm: (dialogContext) {
            return WatchersForm(
              initialData: wix,
              initialSrId: wix == null ? tix.srId : null,
              initialRrId: wix == null ? tix.rrId : null,
              initialRate: wix == null ? tix.rate : null,
              linkedToTx: "panels-${tix.tid}",
              onSave: (e) => actionableFormSave<WatchersModel>(
                context,
                dialogContext: dialogContext,
                successMessage: wix == null ? "Created notification watcher." : "Notification watcher updated",
                error: e,
              ),
            );
          },
        ),

        WidgetsDialogsShowForm(
          key: Key("edit-button-${tix.tid}"),
          icon: Icons.edit,
          tooltip: "Edit this watchboard",
          initialState: WidgetsButtonActionState.normal,
          padding: const EdgeInsets.only(left: 4, right: 4, top: 2, bottom: 2),
          iconSize: 14,
          radius: 4,
          minimumSize: const Size(34, 34),
          buildForm: (dialogContext) {
            return PanelsForm(
              initialData: tix,
              linkedToTx: tix.meta["txLink"],
              onSave: (e) => actionableFormSave<WatchersModel>(
                context,
                dialogContext: dialogContext,
                onComplete: onAction,
                successMessage: "Watchboard panel updated.",
                error: e,
              ),
            );
          },
        ),

        WidgetsDialogsAlert(
          key: Key("delete-button-${tix.tid}"),
          icon: Icons.delete,
          initialState: WidgetsButtonActionState.error,
          tooltip: "Delete this watchboard",
          padding: const EdgeInsets.only(left: 4, right: 4, top: 2, bottom: 2),
          iconSize: 14,
          radius: 4,
          minimumSize: const Size(34, 34),
          dialogTitle: "Delete Watchboard",
          dialogMessage: "This will delete this watchboard.\nThis action cannot be undone.",
          dialogConfirmLabel: "Delete",
          actionData: tix,
          actionCallback: tixController.remove,
          actionCompleteCallback: onAction,
          actionSuccessMessage: "Watchboard panel deleted.",
        ),
      ],
    );
  }
}
