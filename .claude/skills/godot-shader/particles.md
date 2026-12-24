# Particles: flipbooks, soft particles, collision, attractors, decals and impacts

Measured by the source project under Forward+ (Mesa's software renderer) in 640 x 360 frames. Bursts, sub-emitters, trails,
culling and cost: SKILL.md section 4.

## 1. Flipbooks (sprite sheets)

A texture of frames in a grid, one frame per particle at a time:

- On the draw pass's material: `billboard_mode` Particle Billboard (`BILLBOARD_PARTICLES`), and
  `particles_anim_h_frames` / `particles_anim_v_frames` set to the grid (both 1 by default); `particles_anim_loop` to
  cycle. On the `ParticleProcessMaterial` (or `CPUParticles3D`): `anim_speed_min/max` (whole runs through the frames
  over a particle's life; 0 by default, a still frame) and `anim_offset_min/max` (the starting frame, 0 to 1; a range
  gives each particle its own, so a burst of debris shows several sprites from one sheet).
- A sheet of two frames, red then green: `anim_offset` 0 showed only red, 0.75 only green, on GPU and CPU particles. **A plain billboard** (`BILLBOARD_ENABLED`) with the frames set, or Particle Billboard
  without them, drew the whole sheet (half red, half green): the frames need both.
- Fire, smoke and explosions for most games are flipbooks: a sheet rendered from a simulation (EmberGen, Blender) or
  painted. Godot simulates no fluid, smoke or fire.

## 2. Soft particles (proximity fade)

Smoke cards and glows cut a hard line where they meet the ground or a wall. `proximity_fade_enabled` on the
material (off by default) fades a surface where it nears what is behind it, over `proximity_fade_distance` (1 m by
default). A white transparent quad standing in a dark floor, fade distance 0.5 m:

5 cm above the floor its brightness was 1.0 without proximity fade and 0.49 with it.

0.8 m up it stayed 1.0. It needs a transparent material, so it adds to overdraw like any smoke card.

## 3. GPU particle collision and attractors

`GPUParticles3D` cannot see physics bodies. They collide with `GPUParticlesCollision*3D` nodes (box, sphere, a height
field for terrain, an SDF baked from meshes) and are pulled by `GPUParticlesAttractor*3D` nodes. Set the
`ParticleProcessMaterial`'s `collision_mode` (Rigid, or Hide On Contact; Disabled by default); `CPUParticles3D` has no
collision.

- 200 particles falling from 2 m for 1.5 s: with no collider every one fell through the floor line; over a
  `GPUParticlesCollisionBox3D` none did. Rain, sparks, gravel and glass
  that land are particles over a box or height field collider, not bodies.
- 200 still particles spread over a 3 m box with a `GPUParticlesAttractorSphere3D` (radius 4, `strength` 30) at the
  middle: after 1.5 s their mean distance from it had about halved. Attractors for magic,
  vortices and pickups drawn to the player.

## 4. Decals

`Decal` projects a texture along its -Y axis onto whatever is inside its box (`size`, 2 x 2 x 2 m by default; the
middle number is the depth it reaches). Bullet holes and scorch marks: `vorlagen/physics/impacts.gd` faces each decal out of the surface it hit and
keeps `max_decals` (32), reusing the oldest.

## 5. Impact effects

One table for every hit: surface to particles, decal and sound, in `vorlagen/physics/impacts.gd`. The surface names are
ours: the `"sound"` material of a block in `data/blocks.json`. Our sounds already play through `scripts/world/sounds.gd`: leave
the template's sound part out instead of building a second mixer. Aim a burst's
`ParticleProcessMaterial.direction` at (0, 1, 0), out of the surface (the default, (1, 0, 0), sprays sideways). Shock
waves are a screen-space distortion: start from post-processing.md's lens distortion row.

## 6. Not in Godot 4.7.2

- A node-graph VFX editor (Niagara, VFX Graph): `ParticleProcessMaterial`, or a particle shader (`shader_type
  particles`) for motion it cannot do.
- Particles that push rigid bodies, or bodies that collide with particles: neither engine sees GPU particles.
