# Balance

**Reviewed:** 2026-12-20 · **Applies to:** games · **Level:** advanced

> Balance is the tuning of relationships among options, players, and challenges so the intended decisions stay
> viable. Use it when one opening, build, or early lead makes later play predictable, or when new content needs a
> price. Compute a first price, then test it where players actually meet it.

## The idea

Ian Schreiber and Brenda Romero's *Game Balance* (2021) covers relationships among game objects, cost curves, and
simulation. Schreiber's free course *Game Balance Concepts* (2010) works through the arithmetic, and his GDC talk
(2016) lists four methods: intuition, playtesting, analytics, and mathematical modeling. In this file the model
proposes a number and the other three check it. David Sirlin (2009, 2014) asks for many viable options, above all in
expert play, and for equal chances between players of equal skill who start with different options.

### Power, cost, and counters

| Relationship | How it works | How to test it |
|---|---|---|
| Transitive | In the stated context A outranks B and B outranks C, so A outranks C on that dimension. | Check that stronger options demand a meaningfully higher cost or arrive later. |
| Intransitive | Matchups can form a cycle where each option has a different favorable opponent. | Build a matchup matrix and check that counters are available, readable, and viable elsewhere. If payoffs can be scored, drop dominated options, then solve for the mix in which every option worth using pays the same (Schreiber, 2010) and compare it with observed use. |
| Mixed | A tier has a general power budget alongside situational advantages. | Compare value across contexts and measure whether an upgrade erases the intended counters. |

A **power curve** maps a tier, stat, or investment level to its effect on play. A **cost curve** maps expected
capability to a price, production delay, slot, or other scarcity. In Schreiber's method (2010) everything good about
an object is a benefit, everything bad is a cost, and both are written in one unit. The object is on the curve when
the sides match. Costs include limits and shadow costs: a required building spread over the units it will
produce, or an option given up. The curve's shape sets the tempo. If higher prices buy ever smaller gains, cheap
objects and the early game dominate. If they buy larger gains, the late game does.

### Feedback and the metagame

Positive feedback amplifies an advantage or disadvantage: early territory yields income that buys the army for the
next gain. It rewards decisive play and helps conclude a match. It becomes a snowball problem when a recoverable
early mistake erases later decisions for a long time. Negative feedback dampens a lead, for example through upkeep
that rises with territory. A comeback mechanic can give a trailing player agency. If it punishes visible success
too sharply, players may hold back on purpose.

The **metagame** is the population's changing mix of strategies and expectations. A strong opening can become
common before its counters spread, and a specialist faction may win often because its remaining players know it well.

## How to apply it

1. **Write a balance target.** Name the intended skilled and novice experiences, the relevant modes, and
   the asymmetry you will support. Separate tolerated advantages such as setup investment from
   unintended ones such as access to a paid upgrade.
2. **Compute a first price.** Follow the [steps below](#compute-a-first-price) for transitive options. For
   intransitive ones build the matrix, with plans in rows and responses in columns.
3. **Map the lead.** Follow a lead from its origin through income, initiative, and territorial access. Locate
   where it starts increasing itself and how long a disadvantaged player still has a decision. Consider
   spreading the rewards, exposing the leader, or offering contested opportunities for recovery.
4. **Playtest different questions.** Use scripted tests to check rule interactions, blind observation to
   uncover misunderstandings, and specialist sessions to seek dominant combinations. Swap sides and
   starting positions. Record why a player felt able or unable to respond.
5. **Simulate uncertain outcomes.** Log seeds, versions, AI policies, and settings. Use matched seeds for
   before-and-after comparisons and several policies to expose blind spots. For a win rate, 10,000 independent
   runs give about ±1 percentage point at 95% confidence. Report the assumptions that most change the conclusion.
6. **Read telemetry with context.** Compare pick rates and win rates by matchup, experience, mode, map, starting
   side, and version. Inspect sample sizes, win curves after an early lead, surrender timing, and how often players
   switch plans. An early lead that predicts victory can also reflect skill or matchup.
7. **Change the cause and retest.** Prefer a targeted change to the cost, access, or interaction responsible.
   Run the formerly dominant build, its alternatives, and the worst pairing again.

### Compute a first price

1. **Choose the central unit.** Convert every stat into one quantity: the win or loss condition, such as HP, or
   the currency when objects are bought (Schreiber, 2010).
2. **Take the mean and the spread.** The mean is the sum of `chance * value`. The standard deviation (SD) is the
   square root of the sum of `chance * (value - mean)^2`. For chance `p` of dealing `d` they are `p*d` and
   `d*sqrt(p*(1-p))`. Then compute what players feel. Killing a target with `H` HP takes `ceil(H/d)/p` turns on
   average, and damage past zero is overkill. A drop takes `1/p` tries on average and leaves `(1-p)^n` of players
   empty after `n`. Few large rolls add luck and many small ones reduce it. If failures change the next chance,
   both drop formulas fail. Multiply the miss chances try by try.
3. **Fold offense and defense into one value.** They multiply, because a unit deals its mean damage `D` for as long
   as its HP `H` lasts. When `N` units all strike, group damage is `N*D` and group HP `N*H`, so strength is
   `N^2*D*H`. The square on numbers is Lanchester's law (1916), and `D*H` as a unit's fighting value is this file's
   step. Equal spending, upkeep included, is then fair when price follows `sqrt(D*H)`. Where only one unit can
   strike at a time, strength is `N*D*H` and the fair price follows `D*H`.
   - **Count only useful damage.** Against a reference target of `T` HP, replace `D` with `p*T/ceil(T/d)` and see
     whether the gaps survive.
   - **Know the limit.** Both prices hold for armies of one unit type with everyone in range. Price walls,
     supports, and ranged units by simulating a mixed army with and without them.
4. **Fit plain objects first.** Take objects with stats and no abilities, divide price by value, and use the ratio
   most of them share as the rate. The gap is `price - rate*value`. This assumes a straight line through zero, so
   plot price against value first. If plain objects bend or jump, fit that shape. Where slots, tiles, or production
   turns limit an army as well as gold, strong units are worth more than this value says.
5. **Solve one unknown at a time.** Find two objects that differ only in one ability. The price difference is what
   your table charges for it. Check a second pair. If the answers disagree, try a percentage of the object's price.
6. **Price a condition by its frequency.** Use `base * (1 + share * gain)`, where `share` is the part of the
   unit's fights in which the condition holds, or of its damage when a fight is mixed. Vary the share, then solve for
   the one that justifies the current price. If players can wait for the condition before paying, charge nearly the
   full gain. Do the same when they can set it up themselves, minus what the setup costs (Schreiber, 2010).
   Opponents who can avoid it pull the share down. Measure it where the unit was used, and again after each price
   change, because the price alters who buys it and when. Flexibility is worth more when players know less in
   advance and less when switching is cheap (Schreiber, 2010).
7. **Repair the outlier.** Change the cost to protect an effect you want. Change the effect to protect a price tier,
   or when no price would work. If you must guess, Schreiber (2010) errs toward weak: a weak object goes unused,
   while a strong one crowds out the rest.
8. **Switch tools when order matters.** List every outcome while you can. Simulate when results depend on
   overkill, who falls first, limited space, or player policy. Solve a simple case both ways to check the code. Simulate
   area attacks too, because their targets cluster on some maps only, and mobility, because it multiplies with
   initiative.

Keep one row per object and one cell for each rate, so a change reprices every row.

| Columns | Contents |
|---|---|
| Inputs | Name, version, hit chance, damage, HP, price, one column per ability, assumed trigger share |
| Computed | `D`, value, curve price, signed gap, turns to kill each reference target, break-even share |
| Judgment | Reason for an accepted gap, last test with its seed |

### Single-player strategy against AI

Choose a target range of challenge and pacing for each difficulty. Give players enough information to learn from
defeat and reason to adapt before victory is assured. Play the same scenario against different AI policies and
with weaker and stronger human plans. Check whether a unit appears balanced only because the AI fails to counter
it, or weak because the AI cannot use it. Tune economy and combat without difficulty bonuses, which can hide defects.

## Worked example

A hypothetical turn-based historical strategy game for mobile prices the frontier faction's units in gold. All
numbers are invented inputs or computed from them. Value is `sqrt(D*H)`, the plain units share a rate of 5 gold, and
the gap is price − 5 × value.

| Unit | Hit × damage = `D` | HP | `D*H` | Value | Price | Gap |
|---|---|---|---|---|---|---|
| Militia | 50%×8 = 4 | 16 | 64 | 8 | 40 | 0 |
| Spearmen | 50%×8 = 4 | 36 | 144 | 12 | 60 | 0 |
| Archers | 90%×10 = 9 | 16 | 144 | 12 | 60 | 0 |
| Bombards | 30%×30 = 9 | 16 | 144 | 12 | 60 | 0 |
| Swordsmen | 80%×10 = 8 | 32 | 256 | 16 | 80 | 0 |
| Knights | 50%×20 = 10 | 40 | 400 | 20 | 80 | −20 |
| Pikemen, with Brace | 50%×8 = 4 | 36 | 144 | 12 | 72 | +12 |

**Spread.** Archers and Bombards both average 9, with SDs of 3.0 and 13.7. Against 16 HP, Archers need two hits,
or 2/0.9 = 2.2 turns. Bombards need one, or 1/0.3 = 3.3 turns, and waste 14 damage. After four turns
0.7^4 = 24% of Bombards have hit nothing. Against 30 HP both take 3.3 turns. Three independent 10-damage shots at
30% keep Bombards' mean, and since variances add, the SD falls to sqrt(3 × 100 × 0.3 × 0.7) = 7.9. An event paying
+40 gold at 50%, 0 at 30%, and −60 at 20% has mean +8 and SD 38, and one player in five loses the price of Spearmen.
A 10% drop averages 10 tries, yet 0.9^10 = 35% of players have nothing after 10.

**Stats.** Raising Spearmen to `D` 5 or to 45 HP is +25% either way, and `D*H` is 180 in both cases. One point of `D`
is worth 9 HP on Spearmen and 4 on Militia, so a flat price for +1 `D` would be wrong on one of them.

**Ability.** The table charges 72 − 60 = 12 gold for Brace, which doubles damage against cavalry. Doubling `D`
multiplies value by 1.414. If 20% of a Pikeman's fights are against cavalry, the price is 60 × (1 + 0.2 × 0.414) = 65.
At 10% it is 62 and at 40% it is 70. The current 72 needs (72/60 − 1)/0.414 = 48%. If players can recruit Pikemen
after scouting cavalry, the price approaches 85. Then count hits: Knights with 40 HP fall to 5 hits of 8 or 3 of 16,
so `D` rises by 1.67, the gain is 29%, the full price is 77, and 72 needs 69%.

**Outlier.** On averages Knights are 20 gold too cheap. Two candidate repairs are a price of 100, or 80 gold with 40%
to hit and 32 HP, which gives a value of 16.

**Simulation.** 240 gold buys 6 Militia or 3 Swordsmen, and `N^2*D*H` is 2,304 for both. This script plays the
battle in the open and on a bridge one unit wide.

```python
import random

def strike(n, hit, dmg, foes, rng):
    for _ in range(n):
        if foes and rng.random() < hit:
            foes[0] -= dmg  # damage past zero is lost
            if foes[0] <= 0:
                foes.pop(0)

def win_share(a, b, width, runs=10_000, seed=1):
    rng, wins = random.Random(seed), 0.0
    for _ in range(runs):
        A, B = [a[3]] * a[0], [b[3]] * b[0]
        while A and B:
            na, nb = min(len(A), width), min(len(B), width)  # both sides strike together
            strike(na, a[1], a[2], B, rng)
            strike(nb, b[1], b[2], A, rng)
        wins += 1.0 if A else 0.0 if B else 0.5  # a draw counts half
    return wins / runs

militia, swords = (6, .5, 8, 16), (3, .8, 10, 32)  # count, hit, damage, HP
print(win_share(militia, swords, 99), win_share(militia, swords, 1))
```

With seed 1 it prints `0.6486 0.0282`. Militia win 65% in the open because Swordsmen waste damage: two hits for 16 HP
make their useful `D` 16/(2/0.8) = 6.4. On the bridge, `N*D*H` is 384 against 768 and Militia win 3%. No single
price fits both maps, so decide how often maps should offer Swordsmen a bridge.

Zero gaps can hide larger errors. In the open, 240 gold of Bombards beats 240 gold of Militia or of Spearmen only 12%
of the time. A 30-damage hit on 16 HP counts for 16, so their useful `D` is 0.3 × 16 = 4.8, their value
sqrt(4.8 × 16) = 8.8, and their price 44.

The same function tests Knights against Swordsmen in the open. At 80 gold, 5 against 5, they win 82%. At 100, 4
against 5, they win 26%, because 20 damage into 32 HP wastes 8. At 90, 8 against 9, they win 53%, so against this
opponent the gap was about 10. The weakened version at 80 gold also wins 53%, but it now has the Swordsmen's `D` and
HP.

**Lead.** If the first conquered outpost pays for the next attack too quickly, delay its revenue until the route is
supplied. Replay matched map seeds under both rules, and ask defending playtesters when they could act.

## Evidence and limits

Schreiber, Romero, and Sirlin give practitioner methods and examples, not controlled studies. Schreiber (2010) reports
that the most balanced card game he worked on got its curve after three sets had shipped. Fit the curve to objects that
already feel right, and playtest heavily when none exist. He also warns that expected value loses meaning when an
opponent's choices are unknown. Use playtests and metrics there.

The square-root value is this file's application of Lanchester. It assumes armies of one unit type, everyone in range,
fire focused on one target at a time, and both sides striking together. It ignores movement, range, area damage,
healing, and retreat, and it prices a unit with no attack at zero. Mixed armies break it. Under the script's rules, 2
Spearmen in front of 2 Archers cost 240 gold and beat every same-price army of one zero-gap type 92-96% of the time,
or 16-74% if the enemy can shoot the Archers first. Test a new unit inside the armies it will join. If turns
alternate, run each matchup with either side striking first: Militia's 65% against Swordsmen becomes 83% or 33%.
Lanchester (1916) notes that a law based on averages loosens when numbers are small.

Simulations describe the modeled opposition, playtests reveal discovery and frustration, and telemetry reflects the
people who stayed. Prioritize changes on which they agree.

## Common mistakes

- Tuning a unit in isolation from the maps, objectives, and combinations where its value appears.
- Comparing average damage without the HP of the targets it will meet.
- Counting a narrow benefit as a drawback. It is worth little, but never less than nothing
  (Schreiber, 2010).
- Pricing an either-or choice below its more expensive option (Schreiber, 2010).
- Calling a counter fair when it requires advance knowledge with no scouting or recovery.
- Combining skill cohorts or game versions into a single win rate.
- Making a comeback reward more valuable than a defensible lead, which invites sandbagging.
- Treating a win-rate change after a patch as sufficient evidence that more decisions became viable.

## When not to use it

Intentionally unequal story encounters can serve dread, comedy, or a power fantasy. Tune their readability and
escape paths to that purpose. A handful of objects with unique effects gives a cost curve nothing to fit, so
compare them in play.

## Sources

- Ian Schreiber and Brenda Romero, *Game Balance* (first edition, 2021), CRC Press — object relations, curves, and simulation.
- Ian Schreiber, [*Game Balance Concepts*](https://gamebalanceconcepts.wordpress.com/) (2010, CC BY 3.0 US) — [central resources](https://gamebalanceconcepts.wordpress.com/2010/07/14/level-2-numeric-relationships/), [cost curves](https://gamebalanceconcepts.wordpress.com/2010/07/21/level-3-transitive-mechanics-and-cost-curves/), [probability and Monte Carlo](https://gamebalanceconcepts.wordpress.com/2010/07/28/level-4-probability-and-randomness/), [luck and skill](https://gamebalanceconcepts.wordpress.com/2010/08/04/level-5-probability-and-randomness-gone-horribly-wrong/), [situational balance](https://gamebalanceconcepts.wordpress.com/2010/08/11/level-6-situational-balance/), and [intransitive mechanics](https://gamebalanceconcepts.wordpress.com/2010/09/01/level-9-intransitive-mechanics/).
- Ian Schreiber, [*A Course About Game Balance*](https://gdcvault.com/play/1023349/A-Course-About-Game) (GDC, 2016) — four methods, spreadsheet layout, and simulation as a check.
- F. W. Lanchester, [*Aircraft in Warfare*](https://www.generalstaff.org/BBOW/LOV-DUP/Aircraft_in_Warfare_1916_small.pdf#page=93) (1916), Constable, pp. 42–48 — the square law and its limit with small numbers.
- David Sirlin, [*Balancing Multiplayer Games, Part 1: Definitions*](https://www.sirlin.net/articles/balancing-multiplayer-games-part-1-definitions) (2014) — meaningful and viable choices in competitive play.
- David Sirlin, [*Balancing Multiplayer Competitive Games*](https://media.gdcvault.com/gdc09/slides/GDC09_sirlin_balancing.pdf#page=1) (GDC, 2009) — competitive balance criteria and tuning.
