import '../controller.dart';
import '../model.dart';

enum TransactionsFlagsType { tradable, closable, deletable, updatable, refundable, finalizable, hasLeaf, hasTradeableLeaf }

mixin TransactionsMixinsFlags {
  late final TransactionsController txController;

  bool fxsIsTradable(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.tradable);
  bool fxsIsClosable(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.closable);
  bool fxsIsDeletable(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.deletable);
  bool fxsIsUpdatable(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.updatable);
  bool fxsIsRefundable(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.refundable);
  bool fxsIsFinalizable(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.finalizable);
  bool fxsHasLeaf(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.hasLeaf);
  bool fxsHasTradeableLeaf(TransactionsModel tx) => _pick(tx, TransactionsFlagsType.hasTradeableLeaf);

  int _compute(TransactionsModel tx) {
    int mask = 0;
    if (txController.isTradable(tx)) mask |= 1 << TransactionsFlagsType.tradable.index;
    if (txController.isClosable(tx)) mask |= 1 << TransactionsFlagsType.closable.index;
    if (txController.isDeletable(tx)) mask |= 1 << TransactionsFlagsType.deletable.index;
    if (txController.isUpdatable(tx)) mask |= 1 << TransactionsFlagsType.updatable.index;
    if (txController.isRefundable(tx)) mask |= 1 << TransactionsFlagsType.refundable.index;
    if (txController.isFinalizable(tx)) mask |= 1 << TransactionsFlagsType.finalizable.index;
    if (txController.hasLeaf(tx)) mask |= 1 << TransactionsFlagsType.hasLeaf.index;
    if (txController.hasTradeableLeaf(tx)) mask |= 1 << TransactionsFlagsType.hasTradeableLeaf.index;
    return mask;
  }

  bool _pick(TransactionsModel tx, TransactionsFlagsType flag) {
    final mask = txController.getFlags(tx, _compute);
    return (mask & (1 << flag.index)) != 0;
  }
}
