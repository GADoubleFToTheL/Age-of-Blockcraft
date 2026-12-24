# Critique rubric: judge your own effect before you hand it over

Score each line pass, fix or n/a. Anything marked fix blocks delivery unless the reason is written down.

## A. Numbers (no eyes needed)

| # | Check | Pass when |
| --- | --- | --- |
| A1 | Parses | no script or shader error in the log |
| A2 | Static audit | 0 errors; every warning fixed or justified in the report |
| A3 | AABB | `vfx_aabb.gd` in the world: every `old_encloses_live` true |
| A4 | Lifecycle | node count back to baseline after N spawns; `done` count = N; no "safety timeout" in the log |
| A5 | Projectile | nothing left in the tree after the hit |
| A6 | Shake | bounded and exactly 0 at the end; `Engine.time_scale` untouched |
| A7 | Overdraw | p99 layers at the peak, from two still pictures |
| A8 | Cost | frame time before and after, same machine, as many effects at once as the game shows |

## B. Frames (look at them)

Capture at 0.03, 0.1, 0.2, 0.35, 0.6, 1.0, 1.5 and 2.2 s with
`--fixed-fps 60`. Capture the projectile mid-flight and at impact.

| # | Look for | Bad sign |
| --- | --- | --- |
| B1 | Read order: flash, then fire, then smoke and sparks, then aftermath (scorch, debris) | everything peaks together; the smoke covers the fire at 0.2 s |
| B2 | Silhouette at gameplay distance | a white blob (additive HDR stacking) or a flat card |
| B3 | No popping | particles appear or vanish at full alpha; the ring stops before fading; a trail tail jumps |
| B4 | Variation | repeated identical puffs; every particle the same size and rotation |
| B5 | Contact with the world | flash or fire cut by the floor; sparks through the floor; debris stuck or floating |
| B6 | Orientation | an impact on a wall still points up the world Y; the ring is not on the surface |
| B7 | Projectile | the head reads as fire, the trail stays attached and fades, and there is a glow on nearby surfaces (if lit) |
| B8 | Smoke value | smoke near black or near white compared with the scene, by day and by night |
| B10 | Overdraw sheet | big layered quads covering much of the screen at the peak; quads much larger than their visible texture |

## C. Honesty

- Mark what was not run and say why.
- Give numbers with their context: resolution, camera distance and machine.
