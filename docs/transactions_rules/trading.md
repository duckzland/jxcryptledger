# Transaction Trading Rules

`TransactionsRulesTrade` receives the original transaction and looks it up by
`tid` in the repository indexes.

- The original transaction must exist.
- If it is a child, both its parent and root must exist.
- The original must be active or partial and have a positive balance.
- Roots do not require a parent/root lookup.

The trade rule validates whether the existing transaction may be traded; it
does not validate the proposed trade's amount or account fields. Those fields
are validated by `TransactionsModel` and the create rule when the new child is
added.
