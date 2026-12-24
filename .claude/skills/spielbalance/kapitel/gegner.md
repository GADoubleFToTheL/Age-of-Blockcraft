# Opponent AI design

**Reviewed:** 2026-12-20 · **Applies to:** games · **Level:** advanced

> An opponent AI chooses actions that shape the human player's experience. Design it around the kind of
> challenge, rivalry, or fiction the player signed up for. A capable opponent needs enough visible intent for
> the player to form hypotheses, anticipate consequences, and learn.

## The idea

In *Playing to Lose* (GDC, 2008), Soren Johnson describes how the *Civilization* team had to weigh playing well,
playing a role, and providing enjoyable opposition. The intended behavior depends on the game's promise.
A practice bot can challenge a player's strongest line. A campaign rival can prioritize a recognizable
agenda, strike when the player neglects a frontier, and leave credible opportunities for diplomacy.
Difficulty and perceived intelligence both depend on how much the player can understand and respond to.

*Civilization VI*'s *Rise and Fall* Civilopedia describes visible historical agendas and hidden agendas that
players can discover through diplomatic visibility. An agenda establishes a tendency. Its strength, exceptions,
and feedback determine whether it feels like a recognizable character or a rigid rule. Give players evidence
of commitments, constraints, and changes of mind at the point where it matters.

### Utility AI in designer terms

David “Rez” Graham's utility chapter and the behavior-selection overview coauthored by Dave Mark in *Game AI
Pro* (2013) describe scoring possible actions with context-dependent considerations. An action can be
`defend the capital`, `offer a truce`, or `reinforce an ally`. The inputs can include threat, supplies,
a treaty, leader preferences, and the cost of abandoning a prior plan.

| Layer | Designer responsibility |
|---|---|
| Eligibility | Exclude actions that are illegal, impossible, or forbidden by a scenario commitment. Give a valid fallback. |
| Considerations | Convert unlike inputs such as food and threat into comparable scores using response curves. Define plateaus and thresholds by intended behavior. |
| Combination | Combine comparable scores with explicit weights. Hard constraints stay in eligibility so a strong consideration cannot compensate for them. |
| Selection | Choose the top eligible action or vary among near-ties if variety serves the experience. State how ties and seeds are handled. |
| Persistence | Reward following through or require a sufficient improvement to switch. Define when an urgent threat can interrupt a plan. |
| Debugging | Log eligible actions, blocked actions, inputs, component scores, and the decisive factor. Use a separate, player-facing explanation that preserves fog of war. |

Utility scores are priorities. If a design needs planning across turns, score objectives then use a planner
or rules to execute them. A greedy local choice can move the army toward the same enticing target and back
every turn. Look for behavior around thresholds and near ties before adding more considerations.

## How to apply it

1. **Name the experience.** Write an opponent brief with core threats, times to act, recognizable traits,
   acceptable surprises, and the kinds of counterplay the human should learn.
2. **Give the opponent a knowledge budget.** List what it sees, remembers, and may infer. Reuse the game's
   visibility rules where practical. Decide whether each special rule is an explicit scenario advantage,
   a change in decision policy, or a handicap.
3. **Pick the simplest policy that meets the brief.** Script set pieces whose timing matters. Use a utility
   selector for competing needs and a planner where sequencing and interruption matter. Drive them from
   visible state and explicit objectives you can inspect in a replay.
4. **Make intent legible.** Telegraph decisive actions early enough to choose a response. Give threats a
   target, timing, and consequence where the fiction and rules permit. Use different cues for a committed
   attack and a tentative maneuver. If rivals act after the player, keep a recap grouped by rival at the
   start of the next player turn. For each observable consequential action show what changed, an announced
   reason or an inference with its evidence, and any visible commitment or possible next move. Give the
   player a place to inspect or respond. An action with no permitted signal adds no entry. Check whether
   the player can learn what a rival values without reading code.
5. **Tune difficulty in layers.** Compare opponent competence, starting position, and resource bonuses
   separately. Explain material asymmetries at difficulty selection or scenario start, including extra
   knowledge when it matters. Give players stable expectations about scarce resources and fog of war.
6. **Stress-test diplomacy.** Test declarations of war, commitments, concessions, and offers under repeated
   prompting, contradictory agendas, changing leaders, and disappearing partners. Define a price or cooldown
   for repeated decisions if cheap retries let the player force a favorable outcome. Keep commitments coherent
   across turns and give the player reason to understand why an offer failed.
7. **Measure behavior and perception.** Replay saved positions to inspect self-blocking, oscillation, illegal
   moves, and ignored objectives. Compare a stronger policy with clearer cues in a playtest. Ask which actions
   players anticipated, what made the AI appear purposeful, and why they attribute a loss to the opponent.

### Legibility and explicit asymmetry

Subset Games describes *Into the Breach* (2018) as telegraphing enemy attacks, turning much of a tactical turn
into a visible threat the player can intercept or redirect. The lesson transfers to an exposed supply convoy
or a siege warning. Choose which intent should become public and at what point it becomes binding.

In *F.E.A.R.*, Jeff Orkin's GDC write-up (2006) explains how combat dialogue made agents appear to coordinate
verbally. The system could announce roles and plans whose selection depended on other mechanisms. The observed
result is an example of the interface making behavior intelligible. Voice lines or map cues should agree with
what the characters actually do. Cosmetic cues cannot explain arbitrary behavior for long.

Players can plan around an asymmetric setup when they see the bonus and its consequences in advance. In a
mode that promises shared rules, an AI that secretly bypasses fog of war or resource costs breaks that
promise. Prefer visible starting assets or declared income bonuses when testing a handicap. If the AI
surprises players by countering an unseen force, inspect the replay for the information it actually used.

Johnson's *Old World* diplomacy notes (2021) describe replacing repeated immediate bargaining with diplomatic
missions that take time and resources and resolve through events. It illustrates how a rule change can reduce
retry behavior and give personalities room to matter. The trade-off is less immediate bargaining control.
Test whether refusal reasons, time to respond, and the next available move remain intelligible.

## Worked example

A hypothetical turn-based historical strategy game for mobile has a rival ruler focused on protecting river
trade. In a saved test position, the AI may fortify a bridge, dispatch a convoy, or negotiate safe passage.
The policy values near-term threats to the capital, expected trade access, and treaty commitments.
After the league ends its turn, each rival acts, then queued attacks resolve. The next turn's recap might
show these entries if the player has the supporting evidence.

| Rival and what changed | Reason the player can know | Intent and response |
|---|---|---|
| River state added guards at the crossing. A league scout witnessed the move. | The state announced that it was protecting its convoys. Attribute the statement to the state. | The announced convoy sails next turn. Link to the crossing so the player can review passage or reroute. |
| Upstream state moved visible units toward the harbor. | The harbor is the apparent destination based on their observed route. Mark this as an inference. | The units may press the harbor. Show the observed movement and offer an inspection or scout order. |
| Harbor state sent a public offer of alternate passage. | The state says it wants to keep league trade moving. | The offer is open until End Turn. Link to its terms for acceptance or refusal. |

Replay the turn with the scout gone and an undisclosed reinforcement order. Generate the recap, map cues,
and resume view from the same [viewer information](strategie.md#what-the-league-knows-about-a-crossing).
The public announcement can remain while the guard move disappears from the recap. The hidden order leaves
no trace in markers, wording, counts, or replay timing. An observed move can remain in history after sight
is lost, with its observation turn. Keep the actual causes, orders, and utility scores in the designer
replay. Test whether a player can name an observed change, distinguish a stated reason from a guess, and
choose a timely response. If the resolution leaves no response window, test announcing a public commitment
before the player's turn ends.

Set up a scenario where resource forecasts oscillate around the threshold for mobilizing. Give the army a
reason to finish fortifying, with urgent threats allowed to interrupt. Give a harder scenario a disclosed
fortified start and compare it with a smarter scouting policy from the same start. Test whether scouts can
identify the rival's movement from legal information and act before a siege begins. In a diplomacy replay,
compare refusing one costly deal with refusing many slight price variations. Use the resulting log to tune
the evaluation rule and the interface explanation independently.

## Evidence and limits

The cited chapters offer implementation patterns and design reasoning. Johnson and Orkin describe particular
productions, while the *Into the Breach* claim describes a shipped design. Each illustrates a choice, without
establishing a general effect size for AI strength, clarity, or fun. Benchmark reproducible positions to
measure performance and use fresh players to test readability. An AI can perform well in self-play and still
fail to teach humans which signals to heed.

## Common mistakes

- Equating win rate with opponent quality or using a bonus to hide a broken policy.
- Making personalities so rigid that the same move always baits the same response.
- Revealing an intent after the player has already committed.
- Letting every legal action compete on uncalibrated scores that change units between contexts.
- Explaining a diplomatic reversal with a generic mood label when players need its cause and likely duration.

## When not to use it

An authored puzzle or scripted set piece may need only predictable opponent rules. Use the extra machinery
when changing state genuinely demands competing priorities, planning, or persistent behavior.

## Sources

- Soren Johnson, [*Playing to Lose: AI and Civilization*](https://www.designer-notes.com/playing-to-lose-ai-and-civilization-gdc-2008/) (GDC, 2008) — goals and constraints of a strategy opponent.
- Soren Johnson, [*Old World Designer Notes #10: Diplomacy*](https://www.designer-notes.com/old-world-designer-notes-10-diplomacy/) (2021) — missions, diplomacy, and limiting repeat attempts.
- Firaxis Games, [*Civilization VI: Rise and Fall* Civilopedia, *Agendas*](https://civilopedia.app/civilization/6/rise-and-fall/en-US/concepts/diplo-13/) (2018 expansion, mirrored in-game text) — historic and hidden agendas.
- David “Rez” Graham, [*An Introduction to Utility Theory*](https://www.gameaipro.com/GameAIPro/GameAIPro_Chapter09_An_Introduction_to_Utility_Theory.pdf), in *Game AI Pro* (first edition, 2013), CRC Press — considerations, scoring, selection, and inertia.
- Michael Dawe, Steve Gargolinski, Luke Dicken, Troy Humphreys, and Dave Mark, [*Behavior Selection Algorithms: An Overview*](https://www.gameaipro.com/GameAIPro/GameAIPro_Chapter04_Behavior_Selection_Algorithms.pdf), in *Game AI Pro* (first edition, 2013), CRC Press — utility-based selection among behavior architectures.
- Subset Games, [*Into the Breach* official Steam listing](https://store.steampowered.com/app/590380/Into_the_Breach/) (released 2018, listing reviewed 2026) — telegraphed attacks.
- Jeff Orkin, [*Three States and a Plan: The AI of F.E.A.R.*](https://gdcvault.com/play/1013459/Three-States-and-a-Plan) (GDC, 2006), [companion paper](https://pages.cs.wisc.edu/~dyer/cs540/handouts/gdc2006_orkin_jeff_fear.pdf#page=15) — planning and perceived coordination through dialogue.
