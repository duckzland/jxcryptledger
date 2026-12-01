# Canonical Complex Transaction Tree

The JSON fixture in `test/transactions/support.dart`
(`TransactionsTreeFixture.complex`) is the shared source for transaction-tree
tests. It is the established `buildSaneProfitTree` data, with its nine
transactions represented as one parent-linked tree:

```text
tx0  4197 SUI -> 8541 ASTER   balance 8000   partial   root
└── tx1   541 ASTER -> 418 SUI      balance 0        inactive
    └── tx2   418 SUI -> 774.48 ASTER   balance 0        inactive
        └── tx3   774.48 ASTER -> 577.346 SUI
            balance 159.35   partial
            └── tx4   417.996 SUI -> 593.7528 ASTER
                balance 0   inactive
                └── tx5   593.7528 ASTER -> 449.356 SUI
                    balance 0   inactive
                    └── tx6   449.356 SUI -> 612.3248 ASTER
                        balance 0   inactive
                        └── tx7   612.3248 ASTER -> 472.5953 SUI
                            balance 0   inactive
                            └── tx8   472.5953 SUI -> 641.0698 ASTER
                                balance 641.0698   active
```

Each child uses its immediate parent's `tid` as `pid`, and the root's `tid`
as `rid`; each child source asset matches its parent result asset. Balances
are remaining balances after the represented trades. The tree's return leaf
`tx8` resolves to root `tx0` as its close target, and its compounded
profit/loss is `249.388146364225265763`.

The fixture is parsed and checked with `TransactionsRulesImport`. Import's
closable check is a simpler ancestor-output-asset check than the create/update
close-target check, which also considers effective source amount and balance.
The fixture retains the established trade values and statuses while keeping
its closable flags consistent with import validation.

This is a historical calculation fixture, not a sequence that can be replayed
through the create rule unchanged. In particular, `tx4.srAmount` (`417.996`)
exceeds `tx3.balance` (`159.35`), so creating `tx4` against the current
`tx3` balance is rejected. Import checks a different available-amount
invariant (`rrAmount` plus returned balances), which is why this persisted
snapshot remains accepted.

In the model, `isLeaf` means any non-root transaction. A *terminal leaf* is a
transaction with no children; here only `tx8` is terminal. Some rules inspect
all descendants, while others inspect only terminal leaves.
