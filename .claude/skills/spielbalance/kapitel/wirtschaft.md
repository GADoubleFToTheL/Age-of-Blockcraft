# Economy design

**Reviewed:** 2026-12-20 · **Applies to:** both · **Level:** practice

> An economy is the system that creates, stores, moves, and consumes resources. Use it when earning or spending
> changes which actions a player can take. Trace every unit through the system before assigning prices.

## The idea

Ernest Adams and Joris Dormans describe resource flows in *Game Mechanics: Advanced Game Design* (first edition,
2012). Machinations represents them as nodes and connections so designers can diagram and simulate the rules.
Start with a system boundary, such as a match, an account, or a server. Classify each flow relative to that boundary.

| Component | What it does | Design example |
|---|---|---|
| Source, or faucet | Adds units to a resource stock | Trade income creates gold at turn end. |
| Pool | Holds a stock | The treasury carries unspent gold across turns. |
| Drain, or sink | Removes units from the economy being modeled | Maintenance permanently consumes gold. |
| Converter | Consumes input resources and creates output resources | Crafting uses ore and fuel to create tools. |
| Trader | Exchanges existing resources between parties or pools | A market order moves gold and grain in opposite directions. A fee paid out of the system is a separate sink. |

### Stocks, prices, and trading

A growing money stock can drive **inflation** in a player market when demand grows relative to the available
goods at prevailing prices. Watch a basket of comparable goods, trading volume, market depth, and wealth
distribution. A fixed-price shop can lose economic relevance as balances grow even when its listed prices stay
fixed. A server-wide average can conceal shortages for new players and excess wealth in established accounts.

Trading lets players specialize and exchange surplus. It also introduces price discovery, wealth transfer,
and potential abuse such as bot farming or multi-account transfers. Track listing fees and taxes separately
from trade proceeds. Test whether a player can acquire essentials with few counterparties. Consider binding
important progression items or offering an independent supply route. Treat player-to-player payments and
market-maker activity as distinct flows when a shop supplies items on demand.

## How to apply it

1. **Name the decision and boundary.** State why the resource exists, who owns it, when it resets, and the
   choices scarcity creates. Identify essentials and optional spending. Pick a unit of time such as a turn,
   run, or active day, then carry time consistently into costs and income.
2. **Inventory transactions.** Give each source, sink, converter, and trade its own row. Record trigger,
   prerequisites, inputs, outputs, repeatability, caps, and who can use it. Document partial inputs, overflow,
   and rounding. Include support grants, refunds, events, and off-line accrual where relevant.
3. **Build a stock-and-flow sheet.** Use rows for steps and columns for opening balance, gross inflows, gross
   outflows, and close. Model each currency and item family with explicit units. For each step use
   `close = open + created − destroyed + transfers in − transfers out`, a stock-flow identity following
   Adams and Dormans (2012). Carry each close into the next opening. Use separate columns for conversions
   on each resource so input destruction and output creation reconcile.
4. **Respect order and constraints.** Settle costs from the balance available at the time of the decision.
   Reserve both sides of a trade before settling and recompute balances when a sale, reward, or refund fails.
   Check for negative stocks, duplicate grants, balances exceeding caps, and profitable conversion cycles
   that can repeat without a scarce input. Check that transfers net to zero across the closed model.
5. **Compare scenarios.** Try a new player, a regular player, a saver, a heavy trader, and a returning player.
   Track time to first useful spend, idle balances, affordability of essentials, and the share of income tied
   to one action. Model a supply shock, a drought, and a weak market. Compare distributions and near-failure
   paths alongside averages.
6. **Simulate interaction when the sheet runs out of room.** In Machinations, build pools for stocks and
   connect resource flows and state-dependent triggers. In a discrete simulation, repeat scenarios with saved
   random seeds and different player policies. Model whether agents can actually reach the stock, counterparties,
   or recipe inputs. Audit conservation at every step before reading the shape of the results.
7. **Plan live changes.** Compare balances, prices, and purchase paths by progression cohort. If a faucet is
   overtuned, adjust future flow or introduce a sink that solves a player problem. Test who bears the change
   before altering a price, refund policy, or saved balance.

A useful spreadsheet summary shows net flow plus each major component. If two versions have identical ending
balances but one makes the player wait through a long early deficit, the decision experience will differ.

## Worked example

A hypothetical turn-based historical strategy game for mobile uses gold to choose between mobilization and
infrastructure. Taxes are a faucet and upkeep is a sink. A state workshop converts timber and gold into
transport capacity. A player trade moves grain and gold between treasuries. Record a shop payment as a transfer
if the seller keeps the gold in a tracked balance. Record it as an outflow if it leaves the modeled economy.

Lay out a turn as recurring tax collection, upkeep, trade clearing, then discretionary spending. Compare a
border state at war with a trading state in peace. A rich state may be able to buy grain and retain its army
after a poor harvest while a new state cannot enter the market. Test a relief route with its own opportunity
cost, such as diverting civilian transport from construction. If an automated trader supplies grain, show
that grant in the food stock and the payment outflow separately.

Trace a poor harvest with the same starting stocks and harvest outcome under two player policies. After routine
taxes and upkeep, the border state has no grain and holds exactly `P` gold, the trader's price for the grain
ration `R` needed next turn. The trader has `G` gold and `R` grain. Mobilizing now commits an extra upkeep cost
`U` due next turn, where `U` is positive and less than `P`. Routine taxes and upkeep offset each other next turn
under both policies. Each row gives the stocks before and after the transaction.

| Policy and settlement | Border state gold / grain | Trader gold / grain | Outstanding extra upkeep |
| --- | --- | --- | --- |
| Mobilize now | `P / 0 → P / 0` | `G / R → G / R` | Book `U` due next turn |
| Mobilize, then settle upkeep before trade | `P / 0 → (P − U) / 0` | `G / R → G / R` | Clear `U` as a gold sink |
| Mobilize, then attempt the grain purchase | `(P − U) / 0 → (P − U) / 0` | `G / R → G / R` | None. The unaffordable trade makes no transfers. |
| Conserve gold now and buy grain next turn | `P / 0 → 0 / R` | `G / R → (G + P) / 0` | None. `P` gold and `R` grain move in opposite directions. |

At trade settlement, total grain stays `R` in both traces. The successful trade preserves combined gold, and
extra upkeep reduces it by `U` in the mobilization trace. The missed ration follows from the mobilize-first
policy, the settlement order, and the assumed asking price. Repeat with matched seeds and different seller
policies as in [Balance](balance.md#how-to-apply-it). Test whether players see the upcoming obligation when
they commit and whether the emergency supply route gives them a viable choice when the market fails.

## Evidence and limits

The flow notation and accounting identities make assumptions and conservation errors visible. The book and tool
provide design methods. Their simulations approximate how players choose, hoard, and react to a price change.
Validate those assumptions with trade logs, observed spending decisions, and interviews. A live economy also
responds to demographics, churn, and coordination that a static spreadsheet omits. A faithful resource ledger
and a believable model of demand are separate achievements.

## Common mistakes

- Counting transfers as new supply or treating stock caps as a substitute for meaningful spending.
- Pricing essentials from a server average and ignoring who can afford them.
- Treating simulated market equilibrium as evidence that players will trade at that price.

## When not to use it

A short game with one decision about a finite resource may need only a small budget table.

## Sources

- Ernest Adams and Joris Dormans, [*Game Mechanics: Advanced Game Design*](https://www.informit.com/store/game-mechanics-advanced-game-design-9780132946704) (first edition, 2012), New Riders — internal economies and resource flow diagrams.
- Machinations, [*Framework Basics*](https://machinations.io/docs/framework-basics) (documentation reviewed 2026) — sources, sinks, pools, converters, traders, and connections.
