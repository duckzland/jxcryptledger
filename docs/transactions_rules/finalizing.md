# Transaction Finalization Rules

`TransactionsRulesFinalize` applies two checks:

- If the repository contains the transaction with this `tid`, its stored
  status must be active or partial.
- A root can be finalized only when every descendant is closed, inactive, or
  finalized. A non-root transaction is checked against its terminal
  descendants; none may be active or partial.

The validator does not explicitly reject a missing stored transaction: the
active/partial check is conditional on finding an original. Callers should
therefore pass a transaction loaded from the repository.

Finalization changes the selected transaction's status to finalized. It does
not change its amounts or balance.
