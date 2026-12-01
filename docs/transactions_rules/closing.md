# Transaction Closing Rules

`TransactionsRulesClose` permits closing only a non-root transaction that is
active and has a resolvable close target. The model separately prevents a
non-capital transaction from using the same source and result account.

## Close target

`TransactionsHelper.getCloseTargetParent` walks from the transaction toward
the root. An ancestor can be a target when:

- The child step being considered has `srId == closingTransaction.rrId`.
- The step's effective source amount, after applying the accumulated
  `srAmount / parent.rrAmount` ratios, does not exceed the closing balance.
- If the candidate is a root, its `rrId` also matches the closing
  transaction's `rrId`.

The walk retains the highest matching ancestor. If no ancestor matches, the
transaction is not closable.

## Close effects

The repository sets the closed transaction's balance to zero and status to
closed, then credits its former balance to the target. The target becomes
active if the other leaves and intermediate transactions on the resolved
branch meet the close rule's completed-state checks; otherwise it becomes
partial.

Compounded profit/loss reporting is calculated separately by
`TransactionCalculation.totalCompoundedProfitLoss`; it is not an additional
close validation condition.
