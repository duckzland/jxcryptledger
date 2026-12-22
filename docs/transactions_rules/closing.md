# Transaction Closing Rules

`TransactionsRulesClose` permits closing only a non-root leaf transaction whose
status is `active` (`TransactionStatus.active`) and that has a resolvable
close target.

- **Non-active statuses (`inactive`, `partial`, `closed`, `finalized`):**
  Cannot be closed (`TransactionsModel.isClosable` returns `false`).
- **Root transactions:** Cannot be closed directly, even though root records
  store `closable = true` in the model/schema to indicate an open capital
  entry.
- **Same-account restriction:** The model separately prevents a non-capital
  transaction from using the same source and result account (`srId != rrId`).

## Close target

`TransactionsHelper.getCloseTargetParent` evaluates pure tree geometry by
walking from the closing leaf toward the root (regardless of transaction
status). An ancestor can be a target when:

- The child step being considered has `srId == closingTransaction.rrId`.
- The step's effective source amount, after applying the accumulated
  `srAmount / parent.rrAmount` ratios, does not exceed the closing balance
  (`effectiveSourceAmount <= closingTransaction.balance`).
- If the candidate is a root, its `rrId` also matches the closing
  transaction's `rrId`.

The walk retains the highest matching ancestor. A leaf transaction is
considered closable (`closable == true`) only when it is `active` **and**
`getCloseTargetParent` resolves a non-null ancestor.

## Close effects

The repository sets the closed transaction's balance to zero, `closable` to
`false`, and status to `closed`, then credits its former balance to the
target. The target becomes `active` if the other leaves and intermediate
transactions on the resolved branch meet the close rule's completed-state
checks; otherwise it becomes `partial`.

Compounded profit/loss reporting is calculated separately by
`TransactionCalculation.totalCompoundedProfitLoss`; it is not an additional
close validation condition.
