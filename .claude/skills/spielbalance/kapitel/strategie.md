# Strategy and 4X

**Reviewed:** 2026-12-20 · **Applies to:** games · **Level:** advanced

> Strategy games ask players to commit limited resources now under conditions that can change before the commitment pays off. Reach for 4X when discovery, territorial growth, an economy, and rival powers should shape one another across a campaign. Prototype a contested opening and a credible ending early, then test whether the decisions between them remain worth making.

## The idea

The term 4X traces to Alan Emrich's September 1993 *Computer Gaming World* preview of *Master of Orion*. Emrich gave the game an “XXXX” rating for exploration, expansion, exploitation, and extermination (Emrich, 1993). The pillars describe a feedback loop. Discovering a resource changes where you want to settle. Settling gives you access to production, which pays for more discovery, diplomacy, or force. Rivals make each commitment costly by pursuing opportunities of their own.

| Pillar | Player commitment | A useful trade-off |
|---|---|---|
| Explore | Spend actions to discover geography, rivals, hazards, or resources. | Scout far enough to improve a decision while a nearby opportunity is still available. |
| Expand | Stake a claim through settlement, alliances, or presence. | Take a rich outpost with weak supply or develop a safer route. |
| Exploit | Turn access into usable capacity through extraction, infrastructure, or trade. | Specialize for a strong return and accept exposure to disruption, or maintain flexibility. |
| Exterminate | Remove rival capacity through conflict. | Pay the cost of neutralizing a threat now or spend those resources elsewhere and manage the risk. |

The last pillar is Emrich's historical label. Decide what control and conflict mean in the fiction and rules. Diplomacy, economic competition, negotiated surrender, and containment can resolve rivalry in games where conquest is one path among several.

| Form | Decisions carry most weight at this scale | Design reference |
|---|---|---|
| 4X | The campaign. A settlement, research path, or alliance changes which opportunities will be available later. | *Civilization* links map expansion, production, research, and rival states (Meier, 2020). |
| Grand strategy | Interacting institutions and actors over long stretches of time. A successful policy may destabilize a family, coalition, or succession. | Paradox's *Crusader Kings III* connects rulers, heirs, dynasties, personalities, vassals, and religion (Paradox, 2019). |
| Turn-based tactics | A battle or mission. Position, action order, and exposure carry immediate consequences. | *XCOM: Enemy Unknown* joins squad missions to strategic resource management (2K, 2012). *Into the Breach* telegraphs enemy attacks before you act (Subset Games, 2018). |

These forms overlap. Assign every system a scale and a job. A tactical injury can matter at the strategic scale if the next mission starts with a changed roster. Repeatedly visiting a battle screen for an identical outcome adds time without improving that campaign decision.

### Lessons from Civilization's designers

- **Sid Meier on decisions.** In his *Memoir!* (first edition, 2020), Meier describes developing *Civilization* around player decisions. Give players enough information to form a preference and a reason to reconsider it as conditions change. A choice between yields is richer when a future shortage, opportunity, or rival changes their relative value.
- **Soren Johnson on opponents and orders.** In *Playing to Lose* (GDC, 2008), Johnson distinguishes an AI that pursues victory from one designed to play a role in the player's experience. State which promise the game makes before choosing what the opponent observes and optimizes. In *Old World*, a common pool of Orders limits actions across the whole state and makes choosing where to act part of the strategy (Mohawk Games, 2020).
- **Jon Shafer on tactics, scale, and legibility.** *Civilization V* restricted military stacking to give positions and movement more weight (Shirk, 2011). A combat unit can share a tile with a non-combat unit under the base movement rules (2K, 2010). Shafer's retrospective (2013) describes the cost of applying that rule to large armies on a world map, including congestion and the burden of moving units. He also argues for clear diplomatic behavior players can reason about. A tactical rule brings pathfinding, AI, map geometry, interface, and campaign pacing requirements with it.

## How to apply it

### Define the decision at each time scale

Write the fantasy as a verb with a constraint, such as “keep a trading league independent while its neighbors grow stronger.” Specify what changes between actions, between turns, and between phases of a campaign. For each phase, write a representative save state with the decisions, known information, and stakes. Compare a successful player's state with a struggling player's state. Both should offer decisions the player can understand and act on.

Start with a paper map, an economy ledger, and rival priorities. Choose a scarce resource that crosses the pillars, such as labor shared by scouting, road building, and garrisons. Draw the return loop from income to territory to income. Add consequences that work on a different time scale, such as a new connection that pays off only after it is secured. Tune yield magnitudes after the structure produces plausible alternatives.

### Diagnose snowballing separately from late-game work

Snowballing occurs when an advantage improves the means of gaining more advantage. Running away with the game and having too many tasks to finish it are separate problems. A close race can still drag if each turn demands routine city work. A decisive lead can still feel satisfying if the game recognizes it promptly.

| What the playtest shows | Intervention to prototype | Cost to check |
|---|---|---|
| A small territorial lead reliably buys the next lead. | Introduce supply, administration, or opportunity cost that grows with expansion. Give smaller rivals ways to contest exposed assets. | Expansion must retain value. Check that the best move has not become waiting just below a penalty threshold. |
| The outcome looks decided while the rules still demand many turns. | Test a surrender rule, decisive threshold, or short final contest triggered by explicit conditions. | Verify that viable comebacks survive and that opponents can see the threshold approaching. |
| Players agree about what to do and spend most of the turn executing it. | Batch orders, queue routine work, automate repeatable low-stakes decisions with exceptions, or cap the number of discretionary orders. | Players need to see what automation did and recover control where it matters. |
| A late system creates a dominant win route or everyone races the same milestone. | Make objectives draw on different investments, require some shared contested inputs, and give rivals a timely response. | A specialist must still benefit from preparation. Check for arbitrary overrides of earlier choices. |

Record when a player first believes the result is settled, what remaining choices might reverse it, and why they continue or quit. Compare this with the turn of formal closure. Use lead-versus-reversal traces across map starts and opponents to diagnose the economy. Use observed turn activity to diagnose busywork.

### Budget time and information together

- Time separate parts of a turn in opening, midgame, and late-game saves. Distinguish understanding what changed, making decisions, carrying them out, and waiting for resolution. Address the largest source of avoidable time first.
- At turn start, surface losses, deadlines, threats, and decisions that expire if ignored. Group routine yields and completed orders. Link alerts to where the player can respond, and retain an event log for details.
- Show the local consequence of a proposed action on the map or in the action preview. Expose relevant assumptions such as supply, treaty terms, and known enemy range. Put full ledgers, filters, and overlays behind deliberate requests.
- Test large armies through narrow fronts and friendly traffic under one-unit-per-tile rules. Compare frontage, deployment limits, reserves, and shorter movement chains. Inspect the routes the AI picks and the number of orders the player has to reissue.

Write an information contract for each fact that can change a decision. Specify who may know it, how they learn it, when it ages, and whether allies can share it. Apply that contract to map layers, advisor messages, forecasts, and rival policies. The *Civilization V* manual (2K Games, 2010) distinguishes currently visible terrain from revealed terrain outside sight and terrain yet to be explored. A game with diplomacy can also give reports their own status and provenance.

### Specify what the opponent is for

Choose the experience each opponent should support, such as a credible rival for a score race, a predictable diplomatic partner under pressure, or a tactical adversary the player can read. Define what it sees, its priorities, how it signals intent, and which actions it can take. State any difficulty bonuses or information asymmetries. Hidden advantages are particularly damaging when they undermine the rules players are learning to reason with.

Test opponent behavior from fixed saves with a strong lead, a losing position, an attractive alliance, and a fragile frontier. Look for futile movement, idle armies, unexplained treaty reversals, and failure to pursue or interrupt victory. Use AI-versus-AI runs to find repeatable faults, then have people explain what they thought the AI was trying to do. In tactics, test enemy forecasting separately from enemy strength. *Into the Breach* makes attack intent actionable through positioning and redirection (Subset Games, 2018). *XCOM* uses mission consequences to change campaign planning (2K, 2012).

Treat diplomacy as a campaign commitment. Specify what each side gives up to ask, accept, honor, and break a deal, and what each can do after refusal or expiry. Make each party's priorities and the agreement's public terms available at the points where players can still act. Johnson's *Old World* diplomacy notes (2021) describe using paid, time-consuming missions to limit repeated requests.

### Design the ending as a playable phase

Write the final decision each victory condition asks the player to make. For conquest, decide when organized resistance ends and whether negotiated surrender can replace the last cleanup. For an economic or scientific win, give rivals a readable race and an opportunity to respond before the final trigger. For prestige or diplomacy, tie success to the coalition and commitments built during play.

Pick three checkpoints in a victory design: when the route becomes visible, when others can credibly intervene, and when success can be resolved. Check that the score, forecast, and end condition communicate these same thresholds. Test the final phase from prepared saves with leaders, challengers, and odd edge cases. Decide whether continued play serves a sandbox audience and present it as a separate choice after formal closure.

Grand strategy can pair formal objectives with player-authored goals and episodic resolution. A succession crisis, treaty, or restored dynasty can close an arc without freezing the simulation. Give the player a timeline that shows contributions and trade-offs, including what was abandoned or left unfinished.

Mohawk's introduction to *Old World* describes dynamically generated Ambitions tied to events and rulers (Johnson, 2020). If using objectives that change during a campaign, test whether an objective helps a stuck player set direction, how much advance notice it gives, and whether an early commitment still carries value when a new one appears. Prevent players from accumulating a series of nearly finished objectives that all resolve on the same action unless that coordination is part of the strategy.

### Give systemic stories causes and history a point of view

For emergent stories, choose a few systems that can explain one another. A powerful vassal backs an heir because both share an interest. The heir's accession then changes alliances and exposes a border. Record actors, causes, and outcomes as the simulation runs. Write events that expose those causes and give the player a response. In *Crusader Kings III*, the announced focus on family, political relationships, and rule across generations supplies the conditions for such stories (Paradox, 2019).

For historical strategy, write an internal account of the period, whose agency the game represents, what the evidence supports, and which departures serve play. Separate research notes from alternate-history rules. Keep uncertainty visible where sources disagree. Review names, languages, maps, factions, and the values encoded in objectives with historians and affected communities where appropriate. Ask specifically whether the economy rewards slavery, forced displacement, or mass violence as a frictionless optimization, whether affected people have agency in the model, and whether the framing makes the historical stakes legible. Document what the game omits when that changes how a player may interpret it.

### Produce the prototype brief

Record the player fantasy, turn and campaign loops, the main reinforcing feedback, rival contract, victory forecast, historical assumptions, and the longest acceptable uninterrupted sequence of actions. Make prepared saves for each phase and use them before adding factions or maps. Route economy tuning, opponent implementation, usability, and sensitive historical review to the people able to check those decisions.

## Worked example

In a hypothetical turn-based historical strategy game for mobile, the player leads a river trading league whose members want access to markets and protection from disruptions. The map opens with a known town, an uncertain crossing, and a rival's offer to share patrol costs. Exploring upriver reveals a viable route. Founding a distant post secures it but takes labor away from existing defenses. Trade income funds stronger routes and makes disruption more costly.

Prototype a shared order budget across scouting, trade, and defense. Make maintenance rise with exposed links. Let a rival interrupt the lead by negotiating access to a shared harbor or threatening an undefended crossing. Highlight the route responsible for each gain or loss in the turn summary. Give players a save point before they commit an order and a resume summary after an interruption.

### What the league knows about a crossing

| Status and source | Map and advisor | How each side's AI may use it |
|---|---|---|
| Current from own sight or a public event | Show observed units and current legal access on their respective layers. State what was seen or announced. | Use the observed fact for the current plan. Recheck visibility and legal access when committing. |
| Stale from earlier sight | Keep charted terrain. On inspection, show a dated last-seen garrison marker with a distinct outline. The advisor names the observation turn. | Use it to prioritize scouting or take a precaution. Treat present strength as uncertain. |
| Reported by a coalition partner | Show a separate report marker with sender, observation turn, and receipt turn. The advisor attributes the claim and gives its age. | Use it to plan a conditional response or check the claim. Direct sight supersedes a report about the same place and time. |
| Unknown where no source covers the fact | Keep charted terrain where available and mark occupancy unknown. Leave unexplored terrain covered. The advisor can suggest scouting. | Use public rules and known geography to choose a search or fallback. Hidden state supplies no targets or inputs to threat estimates. |

Spend an order to move a scout into sight for an immediate update. That leaves fewer orders for defense or trade. Standing sight updates after moves and across turn phases. When sight is lost, the last observation becomes stale. A partner can spend an order to send a snapshot of a crossing it sees. The report arrives at the recipient's next turn start, with no onward sharing or live sight under this pact. Retain the report for the following turn and then archive it as history. An old report retains its attribution. Treaty access can be current while garrison strength is stale.

Load a save with a stale scout observation and a partner report awaiting delivery. Check the threat layer, advisor recap, and each side's available decisions before and after the report arrives and after scouting. Replay with a different hidden garrison and the same observations. Previews and recommendations should agree until the viewer receives new information. See [rival turn recaps](gegner.md#worked-example) for the corresponding signals.

## Evidence and limits

Emrich documents the terminology. Meier, Johnson, and Shafer describe design experience, and publisher materials document what specific games set out to do. Use these sources to form hypotheses about order budgets, AI behavior, and victory triggers. Evaluate their effects in the new game through decisions observed across starts, styles, and campaign states.

A simulation and its interface distribute attention. Added strategic detail has a cost if players cannot identify a relevant cause in time to respond. Conversely, information can be deliberately hidden when discovery, bluffing, or uncertainty is part of the agreed challenge. Test whether ambiguity produces the intended inference rather than confusion about the rules.

## Common mistakes

- Let the same resource buy expansion and all future income without a contested input or exposure.
- Apply a local combat rule to a continental map before testing the largest armies.
- Tune AI strength before checking what players infer from its behavior.
- Delay victory feedback until rival response is impossible.
- Treat a historical people as a passive resource or a permanent mechanical stereotype.

## When not to use it

- Choose a tactical or scenario structure when the player fantasy ends at the mission boundary and territory adds administrative overhead.
- Choose a focused economic or political simulation when discovery and conquest would distract from the central trade-off.

## Sources

- Alan Emrich, *MicroProse's Strategic Space Opera Is Rated XXXX* (September 1993), [Computer Gaming World, issue 110, archival text](https://archive.org/stream/Computer_Gaming_World_Issue_110/Computer_Gaming_World_Issue_110_djvu.txt) — original label and pillars.
- Sid Meier with Jennifer Lee Noonan, *Sid Meier's Memoir! A Life in Computer Games* (first edition, 2020), W. W. Norton — practitioner account of building *Civilization* around player decisions.
- Soren Johnson, [*Playing to Lose: AI and Civilization*](https://gdcvault.com/play/364/Playing-to-Lose-AI-and) (GDC, 2008) — AI as in-world actor or competitive opponent.
- Soren Johnson, [*Introducing Old World*](https://mohawkgames.com/2020/04/14/old-world-first-post/) (Mohawk Games, 2020) — Orders, dynasties, and Ambitions.
- 2K Games, [*Sid Meier's Civilization V* manual](https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/8930/manuals/Civ_V_Manual_EN_Combined.pdf#page=23) (2010), pp. 23–24 and 53 — exploration, current visibility, and stacking limits.
- Dennis Shirk, [*Classic Postmortem: Firaxis' Civilization V*](https://www.gamedeveloper.com/design/classic-postmortem-firaxis-i-civilization-v-i-) (original postmortem, 2011) — combat and production context.
- Jon Shafer, [*Revisiting the Design of Civ 5*](https://www.gamedeveloper.com/design/revisiting-the-design-of-civ-5) (2013) — first-person retrospective on combat, diplomacy, and interface.
- Soren Johnson, [*Old World Designer Notes #10: Diplomacy*](https://www.designer-notes.com/old-world-designer-notes-10-diplomacy/) (2021) — time and resource costs for diplomatic requests.
- Paradox Interactive, [*An Heir is Born: Crusader Kings III Announced*](https://www.paradoxinteractive.com/media/press-releases/paradox-interactive/an-heir-is-born-crusader-kings-iii-announced) (2019) — publisher description of dynasties, religion, and vassals.
- 2K Games, [*2K Games Announces Action Strategy Game XCOM: Enemy Unknown*](https://ir.take2games.com/static-files/c4dcb7b5-47bd-48e3-a9f4-7aba06608452#page=1) (2012) — strategic management and turn-based tactics.
- Subset Games, [*Into the Breach*](https://store.steampowered.com/app/590380/Into_the_Breach/) (2018), Steam — telegraphed attacks and tactical counterplay.
