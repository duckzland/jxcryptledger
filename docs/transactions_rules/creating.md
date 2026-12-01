# Transaction Creation Rules

`TransactionsRulesCreate` validates a new transaction. `TransactionsModel`
performs the field-level checks before the rule runs.

## Model requirements

- `tid`, `pid`, and `rid` are non-empty; `tid` cannot be `"0"`.
- `pid` and `rid` must both be `"0"` for a root, or both be non-zero for a
  child.
- Source/result IDs and amounts must be positive; balance must be non-negative.
- Source and result IDs must differ, except for a capital root whose source
  and result amounts and IDs are equal.
- Status must be a defined `TransactionStatus`; timestamp must be positive and
  not in the future.

## Create rule

- Every new transaction must be active.
- A root must have `balance == rrAmount` and `closable == true`.
- A child must reference an existing parent and root, and its `srId` must
  equal `parent.rrId`.
- A child's `srAmount` cannot exceed the parent's current balance.
- A child marked closable must resolve a close target. A child not marked
  closable must not have a close target.

The rule does not rewrite a supplied hierarchy. It validates links and account
flow against the repository's current indexes.
