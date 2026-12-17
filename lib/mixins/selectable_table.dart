import 'package:material_ui/material_ui.dart';

import 'table.dart';

mixin MixinsSelectableTable<T extends StatefulWidget, M> on State<T>, MixinsTable<T, M> {
  List<String> selectableSelectedRows = [];
  String get selectableKey => "";

  ValueNotifier<List<String>>? get selectableGroupRows => null;

  bool selectableIsValidKey(String key) => true;

  @override
  void initState() {
    super.initState();
    if (selectableKey.isNotEmpty) {
      final raw = states.get("[np]-$selectableKey-selected-rows", defaultValue: <String>[]) as List<dynamic>;
      selectableSelectedRows = (selectableGroupRows == null) ? raw.map((e) => e.toString()).toList() : <String>[];

      if (selectableGroupRows != null) {
        selectableGroupRows!.addListener(_selectableOnGroupChange);
        try {
          selectableSyncWithGroup();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    selectableGroupRows?.removeListener(_selectableOnGroupChange);
    super.dispose();
  }

  void _selectableOnGroupChange() {
    if (!mounted || selectableGroupRows == null) return;

    if (selectableSyncWithGroup()) {
      setState(() {});
    }
  }

  bool selectableSyncWithGroup() {
    final updatedLocal = selectableGroupRows!.value.where((key) => selectableIsValidKey(key)).toList();

    final sa = updatedLocal.toSet();
    final sb = selectableSelectedRows.toSet();
    if (sa.length != sb.length || !sa.containsAll(sb)) {
      selectableSelectedRows = updatedLocal;
      states.set("[np]-$selectableKey-selected-rows", selectableSelectedRows);

      return true;
    }

    return false;
  }

  void selectableToggleSelected(String key) {
    selectableSetSelected(key, !selectableIsSelected(key));
  }

  void selectableSetSelected(String key, bool selected, {bool refresh = true}) {
    if (selected) {
      selectableSelectedRows.add(key);
      if (selectableGroupRows != null && !selectableGroupRows!.value.contains(key)) {
        selectableGroupRows!.value = [...selectableGroupRows!.value, key];
      }
    } else {
      selectableSelectedRows.remove(key);
      if (selectableGroupRows != null && selectableGroupRows!.value.contains(key)) {
        selectableGroupRows!.value = selectableGroupRows!.value.where((e) => e != key).toList();
      }
    }
    if (selectableKey.isNotEmpty) {
      states.set("[np]-$selectableKey-selected-rows", selectableSelectedRows);
    }

    if (refresh) {
      setState(() {});
    }
  }

  void selectableSetRowsSelected(Iterable<String> keys, bool selected, {VoidCallback? onChanged, bool refresh = true}) {
    final keysToUpdate = keys.toSet();
    final updatedSelection = selectableSelectedRows.toSet();
    if (selected) {
      updatedSelection.addAll(keysToUpdate);
    } else {
      updatedSelection.removeAll(keysToUpdate);
    }
    selectableSelectedRows = updatedSelection.toList();

    if (selectableGroupRows != null) {
      final groupSelection = selectableGroupRows!.value.toSet();
      if (selected) {
        groupSelection.addAll(keysToUpdate);
      } else {
        groupSelection.removeAll(keysToUpdate);
      }
      selectableGroupRows!.value = groupSelection.toList();
    }

    if (selectableKey.isNotEmpty) {
      states.set("[np]-$selectableKey-selected-rows", selectableSelectedRows);
    }

    onChanged?.call();
    if (mounted && refresh) setState(() {});
  }

  ValueChanged<bool?> selectableOnSelectAll(Iterable<String> Function() keys, {VoidCallback? onChanged}) {
    return (selected) => selectableSetRowsSelected(keys(), selected ?? false, onChanged: onChanged);
  }

  bool selectableIsSelected(String key) {
    return selectableSelectedRows.contains(key);
  }

  bool selectableHasSelectedRows() {
    return selectableSelectedRows.isNotEmpty;
  }

  List<String> selectableGetSelectedRows() {
    return selectableSelectedRows;
  }

  bool? Function() selectableIsAllSelected(Iterable<String> Function() keys) {
    return () {
      if (selectableSelectedRows.isEmpty) return false;
      final validUuids = keys();
      if (validUuids.isEmpty) return false;
      final selectedCount = validUuids.where((uuid) => selectableSelectedRows.contains(uuid)).length;
      if (selectedCount == 0) return false;
      return selectedCount == validUuids.length ? true : null;
    };
  }
}
