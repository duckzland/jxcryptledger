# Transaction Deletion Rules

`TransactionsRulesDelete` allows deletion only for a root transaction.

- Every terminal descendant must be closed or finalized. A root with no
  terminal descendants passes this check.
- Every descendant in the root tree must be closed, inactive, or finalized.
  Active and partial descendants prevent deletion.

These are status checks only; deletion removes the root and its descendants
from the repository after validation succeeds.
