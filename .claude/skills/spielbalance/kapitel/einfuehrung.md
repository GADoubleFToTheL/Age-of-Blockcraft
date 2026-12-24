# Onboarding and tutorials

**Reviewed:** 2026-12-20 · **Applies to:** both · **Level:** practice

> Onboarding helps people perform a meaningful first action and understand what happened.
> Teach through a small, safe use of the real system, then ask for independent use.
> Build the first session around the player's or user's goal and put advanced instruction where it becomes relevant.

## The idea

A tutorial teaches a particular skill. Onboarding covers the path from arrival to enough understanding and
confidence to continue. A tutorial can be part of it, alongside controls, accessibility settings, sign-in when
needed, and the first meaningful result. Start by naming what someone came to do.

In Nintendo's *Iwata Asks* interview (2009), Shigeru Miyamoto describes how the opening of *Super Mario Bros.*
makes jumping useful right away. Landing on the Goomba reveals how to defeat it. The game teaches the
power-up by letting the mushroom rebound toward Mario, so a player who tries to avoid it can still see
Mario grow on contact. The placement of objects and their reactions carry the lesson.

In the 2007 *Portal* developer commentary, Kim Swift recalls that seeing the player character through a
portal helped playtesters grasp what a portal does. Kerry Davis describes a room where the player has to enter
an orange portal, correcting the assumption that orange portals are always exits. Chris Chin describes
adding earlier chambers when an energy-ball puzzle introduced too many concepts together. These are examples
of testing a particular misconception and changing the playable setup to address it.

## How to apply it

### Plan the first session

1. **Define the first win.** Write a result the person would recognize as progress. It could be winning a
   fight using a deliberate card choice, recalling a phrase in a new context, or seeing a saved expense ready
   for review. Decide which project-specific skill makes that result possible.
2. **Map prerequisites.** Identify the controls, concepts, permission, and prior knowledge for each action.
   Assign each essential concept a place to learn it. Defer account setup, preferences, and advanced systems
   that can safely wait. Surface access needs before the first task, including readable text and control options.
3. **Teach one new mechanic at a time.** Give a goal, let the person act, and show a readable consequence.
   Keep the cost of failure low and shorten the retry path. A new mechanic can combine with familiar ones once
   you know those prerequisites are understood.
4. **Ask for transfer.** Change the context and see whether the person uses the mechanic without the original
   prompt. Use the same icon, label, and control as the rest of the product. Record how you will distinguish
   independent success, a lucky outcome, and success after a hint.
5. **End at a useful stopping point.** Save progress, make the next step visible, and let users leave. Test
   that resuming after an interruption restores the current task and any partially entered data.

### Supply help where the decision happens

| Situation | Design response |
| --- | --- |
| The player has yet to find a relevant control | Start with a visible affordance and a nearby example. Add a contextual prompt when the action is available and the player has a reason to take it. |
| The player is repeating an ineffective attempt | Offer an optional hint that directs attention to the relevant state. Reveal the exact action or a worked example if the player asks for more help. |
| The player has demonstrated the skill or wants to skip | Offer Skip or a short competence check. Preserve access to replay, help, and settings. Route skipped users to a safe next step with recoverable guidance. |

A hint can interrupt someone who is exploring or using assistive input. Trigger it from task context and
repeated evidence of a blocker when possible. Let the player dismiss, pause, or request it. Avoid using time
alone as a proxy for confusion.

### Instrument and observe

Outline a funnel such as **first task available → first attempt → success → independent transfer**. Define
the eligible cohort and the time window, then show both the count at each step and the conversion from the
previous step. Record skipped, resumed, and assisted paths so their effects remain visible. Distinguish an
explicit exit from a session with missing events, interrupted network access, or a crash.

Use time to the first win, retries, and hint use as diagnostic signals. Look at failure reasons and the first
point where a player loses track of the goal. Compare relevant cohorts such as newcomers and returning players
or touch and controller input. A drop in time to completion can coexist with weaker unaided transfer, so
review both before calling a tutorial change successful.

**Produce** a first-session flow, a skill-to-practice table, a plan for hints and skipping, and an event
specification with the cohort, step meanings, and transfer check.

## Worked example

**Hypothetical turn-based historical strategy game for mobile.** The river league needs to keep a convoy
supplied. In a short practice turn, ask the player to move a patrol to a route marker. Let them select
the patrol, compare a supplied road with an exposed route, preview the order cost and supply effect, and
queue the move. Resolve the turn and show the effect on the convoy. Let the player undo a queued move
before End Turn. Use the same controls and feedback in practice and in the campaign.

On the next map section, put the patrol at a different crossing and have a rival offer alternate passage
until End Turn. Save and interrupt at the start of this turn. On return, use the normal objective and
advisor recap in place of tutorial highlights. Ask the
participant to continue the turn. Observe whether they can restate the convoy objective, find the offer
and say when it expires, and preview and queue a valid move without instruction. Ask them to explain
what their order does for supply before resolution. Record these outcomes individually and mark any
hint, accidental selection, or moderator prompt.

Keep the recap available throughout the turn and offer optional help from the order preview. The first
hint explains the consequence of an exposed route. A follow-up hint can point out a supplied destination.
Let players skip or replay practice. Keep the same recap and help available on the skipped path.

## Evidence and limits

Nintendo's interview and Valve's commentary document decisions that those teams made. The stories help
generate hypotheses about how to teach through space and feedback. Test each hypothesis with the intended
game, input method, and audience. Paradox's *Crusader Kings III* March Update (2020) presents tutorials
alongside an in-game encyclopedia. It documents the planned help surfaces. The resumed transfer task
tests whether players can use the order at the point of decision.

Usability observations can identify what a person misunderstood. Funnel
events locate points worth observing, while a transfer task provides evidence about learning. Retention can
change with substantial factors outside the tutorial, including acquisition mix and technical performance.

## Common mistakes

- Counting dismissed instruction panels as learned skills.
- Presenting vocabulary and exceptions before the person has a task that needs them.
- Following guided success with a much harder task that tests several new things together.
- Blocking experienced users in a replayed tutorial or hiding help after they skip.
- Treating time spent on a screen as confusion without observing what people were doing.

## When not to use it

- Skip a mandatory walkthrough when the interface is familiar and the first action is reversible.
- Use explicit instructions and a safe practice environment when discovery could cause real loss,
  expose private information, or trigger an irreversible action.
- Let curiosity lead when discovery is part of the promised play, with optional help for genuine stalls.

## Sources

- Satoru Iwata and Shigeru Miyamoto, [*Letting Everyone Know It Was a Good Mushroom*](https://iwataasks.nintendo.com/interviews/wii/nsmb/0/3/) (*Iwata Asks*, Nintendo, 2009) — Miyamoto on how the opening encounter and mushroom teach through play.
- Valve, [*Portal* developer commentary](https://theportalwiki.com/wiki/Portal_developer_commentary) (2007, community-hosted transcript of the primary commentary) — Swift, Davis, and Chin on tutorial revisions based on playtest observations.
- Paradox Development Studio, [*Crusader Kings III: March Update*](https://store.steampowered.com/news/posts/?appids=1158310&enddate=1585840232&feed=steam_community_announcements) (March 27, 2020) — studio announcement covering tutorials and the in-game encyclopedia.
