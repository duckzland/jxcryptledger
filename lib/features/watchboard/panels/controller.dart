import '../../../core/abstracts/controller.dart';
import '../../../core/decimal.dart';
import '../../../core/mixins/controllers/exportable.dart';
import '../../../core/mixins/controllers/id_generator.dart';
import '../../../core/mixins/controllers/rateable.dart';
import '../../transactions/repository.dart';
import 'model.dart';
import 'repository.dart';

class PanelsController extends CoreBaseController<PanelsModel, PanelsRepository>
    with
        CoreMixinsControllersIdGenerator<PanelsModel, PanelsRepository>,
        CoreMixinsControllersExportable<PanelsModel, PanelsRepository>,
        CoreMixinsControllersRateable<PanelsModel, PanelsRepository> {
  final TransactionsRepository _txRepo;

  PanelsController(super.repo, this._txRepo);

  PanelsModel? getLinked(String linkKey) {
    for (final wx in items) {
      if (wx.meta['txLink'] == linkKey) {
        return wx;
      }
    }

    return null;
  }

  bool hasLinked() {
    for (final wx in items) {
      if (wx.meta['txLink'] != null && wx.meta['txLink'] != "") {
        return true;
      }
    }

    return false;
  }

  int nextHighestOrder() {
    var maxOrder = 0;

    for (final wx in items) {
      final order = wx.order ?? 0;
      if (order > maxOrder) maxOrder = order;
    }

    if (maxOrder == 0) return 10000001;

    final next = maxOrder + 1;

    return next % 10000 == 0 ? next + 1 : next;
  }

  Future<bool> updateLinked() async {
    final txs = _txRepo.extract();
    final grouped = <String, CoreDecimal>{};
    final groupedByBalance = <int, CoreDecimal>{};
    int updateCount = 0;

    for (final tx in txs) {
      if (!tx.isActive && !tx.isPartial) continue;

      final pairKey = "${tx.srId}-${tx.rrId}";
      grouped[pairKey] = (grouped[pairKey] ?? CoreDecimal.zero) + tx.srAmount;
      groupedByBalance[tx.rrId] = (groupedByBalance[tx.rrId] ?? CoreDecimal.zero) + tx.balance;
    }

    for (final wx in items) {
      final txlink = wx.meta['txLink'] ?? "";
      if (txlink.isEmpty) {
        continue;
      }

      final match = RegExp(r'.*?(\d+)-(\d+)$').firstMatch(txlink);
      if (match == null) {
        continue;
      }

      final srid = int.tryParse(match.group(1) ?? "-1") ?? -1;
      final rrid = int.tryParse(match.group(2) ?? "-1") ?? -1;

      CoreDecimal totalAmount;

      if (txlink.contains("active-screen-")) {
        totalAmount = grouped["$srid-$rrid"] ?? CoreDecimal.zero;
      } else if (txlink.contains("overview-screen-")) {
        totalAmount = groupedByBalance[rrid] ?? CoreDecimal.zero;
      } else {
        continue;
      }

      if (totalAmount == CoreDecimal.zero) {
        final meta = {...wx.meta}..remove('txLink');
        await update(wx.copyWith(meta: meta));
        updateCount++;
      } else if (wx.srAmount != totalAmount) {
        await update(wx.copyWith(srAmount: totalAmount));
        updateCount++;
      }
    }

    return updateCount > 0;
  }

  Future<void> wipeLinked() async {
    List<PanelsModel> payload = [];

    for (final wx in items) {
      final txlink = wx.meta['txLink'] ?? "";
      if (txlink.isEmpty) {
        continue;
      }

      payload.add(wx);
    }

    if (payload.isNotEmpty) {
      await repo.deleteAll(payload);
    }

    load();
  }

  void addAll(List<PanelsModel> txs) async {
    await repo.addAll(txs);
    load();
  }

  bool isBothEqual(PanelsModel a, PanelsModel b) {
    return a.tid == b.tid &&
        a.srAmount == b.srAmount &&
        a.srId == b.srId &&
        a.rrId == b.rrId &&
        a.digit == b.digit &&
        a.rate == b.rate &&
        a.order == b.order &&
        a.meta.length == b.meta.length &&
        a.meta.keys.every((k) => b.meta.containsKey(k) && a.meta[k] == b.meta[k]);
  }
}
