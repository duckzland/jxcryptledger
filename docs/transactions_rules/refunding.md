# Transaction Refund Rules

`TransactionsRulesRefund` accepts only an active, non-root transaction with a
positive balance.

- The transaction must exist in the repository.
- If it is a child, both its parent and root must exist.
- It must have no children.
- Its `srId` must match its parent's `rrId`.

The rule does not require the transaction to be closable. On success, the
repository removes the transaction and returns its source amount to its
parent's balance.
