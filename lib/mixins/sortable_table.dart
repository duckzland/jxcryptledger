import 'package:material_ui/material_ui.dart';

import '../core/decimal.dart';
import 'table.dart';

mixin MixinsSortableTable<T extends StatefulWidget> on State<T>, MixinsTable<T> {
  int sortableColumnIndex = 0;

  bool sortableAscending = false;
  bool sortableShouldRefresh = true;

  String sortableColumnKey = "";

  String get sortableKey => "";
  String get sortableDefaultKey => "";

  late Map<String, Function(int col, bool asc)> sortableSorters = {};

  @override
  void initState() {
    super.initState();
    sortableColumnKey = sortableDefaultKey;

    if (sortableKey.isNotEmpty) {
      sortableColumnIndex = states.get("[np]-$sortableKey-sortable-column-index", defaultValue: 0);
      sortableColumnKey = states.get("[np]-$sortableKey-sortable-column-key", defaultValue: sortableColumnKey);
      sortableAscending = states.get("[np]-$sortableKey-sortable-ascending", defaultValue: false);
    }
  }

  void sortableAfterSorting() {}

  void sortableOnSort<U>(U Function(Map<String, dynamic> d) getField, String sortKey, int columnIndex, bool ascending) {
    tableData.sort((a, b) {
      final aField = getField(a);
      final bField = getField(b);

      if (aField is (String, CoreDecimal) && bField is (String, CoreDecimal)) {
        final c1 = aField.$1.compareTo(bField.$1);
        if (c1 != 0) return ascending ? c1 : -c1;

        final c2 = aField.$2.compareTo(bField.$2);
        return ascending ? c2 : -c2;
      }

      if (aField is (String, num) && bField is (String, num)) {
        final c1 = aField.$1.compareTo(bField.$1);
        if (c1 != 0) return ascending ? c1 : -c1;

        final c2 = aField.$2.compareTo(bField.$2);
        return ascending ? c2 : -c2;
      }

      return ascending
          ? Comparable.compare(aField as Comparable, bField as Comparable)
          : Comparable.compare(bField as Comparable, aField as Comparable);
    });

    sortableColumnKey = sortKey;
    sortableColumnIndex = columnIndex;
    sortableAscending = ascending;

    if (sortableKey.isNotEmpty) {
      states.set("[np]-$sortableKey-sortable-column-key", sortableColumnKey);
      states.set("[np]-$sortableKey-sortable-column-index", sortableColumnIndex);
      states.set("[np]-$sortableKey-sortable-ascending", sortableAscending);
    }

    sortableAfterSorting();

    if (mounted && sortableShouldRefresh) {
      setState(() {});
    }
  }

  void sortableApplySorting({bool pauseRefresh = false}) {
    if (pauseRefresh) {
      sortableShouldRefresh = false;
    }
    final sorter = sortableSorters[sortableColumnKey];
    if (sorter != null) {
      sorter(sortableColumnIndex, sortableAscending);
    }

    sortableShouldRefresh = true;
  }
}
