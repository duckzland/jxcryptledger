# Transaction Update Rules

`TransactionsRulesUpdate` validates changes against the stored transaction and
the current tree indexes.

## Lookup and immutable fields

- A root with no children returns valid immediately.
- Otherwise, the original transaction must exist. A root must retain
  `pid == "0"` and `rid == "0"`; a child must have valid parent and root
  records.
- `srId`, `rrId`, `srAmount`, and `rrAmount` cannot change when the
  transaction has children.
- Increasing `srAmount` requires the parent to have enough balance for the
  increase.

## Status transitions

The status checks run only when status changes:

- **inactive:** children are required, and the original transaction's
  `rrAmount` minus its children's source amounts must be zero.
- **active:** without children, the updated balance must be positive. With
  children, all terminal descendants must be closed or finalized.
- **partial:** children are required, and the terminal descendants must not
  all be closed or finalized.
- **closed:** roots cannot be closed directly; a child must have a close
  target.
- **finalized:** the stored transaction must be active (not partial), and its
  descendants must not be active or partial.

## Closable changes

These checks run only when `closable` changes:

- Setting it to `true` requires a root's terminal descendants to be closed or
  finalized. For a child, the stored transaction must be active and have a
  close target.
- Setting it to `false` is rejected for a root whose terminal descendants are
  all closed or finalized. It is also rejected for an active child that has a
  close target.

An empty terminal-descendant set counts as "all closed" in these checks.
