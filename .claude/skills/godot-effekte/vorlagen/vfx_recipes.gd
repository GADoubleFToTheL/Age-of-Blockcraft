extends RefCounted
## scenario-godot-vfx 0.1 (Godot 4.7.2), shortened: fireball, explosion and impact built in code.
## Template: adjust the paths SH and RT. `menge` scales the particle counts (1.0 = full, 0.6 = sparing).

const VB = preload("vfx_build.gd")

const SH := "res://assets/effects/"
const RT := "res://scripts/effects/"

static var _tex: Dictionary = {}


## Shared textures: every effect uses the same object instead of its own copy
## (Brackeys htRjt505sPg 00:15:04: never make the texture unique).
static func shared_tex(tex_name: String) -> Texture2D:
	if _tex.has(tex_name):
		return _tex[tex_name]
	var t: Texture2D
	match tex_name:
		"noise":
			t = VB.noise_tex(128, 0.045, 11)
		"noise_fine":
			t = VB.noise_tex(128, 0.09, 23)
		"ring":
			t = VB.radial_tex("ring", 128)
		"scorch":
			t = VB.radial_tex("dot", 128, [[0.0, [0.03, 0.02, 0.015, 0.85]], [0.55, [0.04, 0.03, 0.02, 0.6]], [1.0, [0.05, 0.04, 0.03, 0.0]]])
		"trail_fade":
			var g := GradientTexture2D.new()
			g.width = 8
			g.height = 64
			g.fill_from = Vector2(0.5, 0.0)
			g.fill_to = Vector2(0.5, 1.0)
			g.gradient = VB.gradient([[0.0, [1, 1, 1, 0]], [0.35, [1, 1, 1, 0.7]], [1.0, [1, 1, 1, 1]]])
			t = g
		_:
			t = VB.radial_tex("dot", 64)
	_tex[tex_name] = t
	return t


static func erode_material(blend: String, noise_name: String = "noise") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + ("fx_erode_add.gdshader" if blend == "add" else "fx_erode_mix.gdshader"))
	m.set_shader_parameter("noise_tex", shared_tex(noise_name))
	m.set_shader_parameter("mask_tex", shared_tex("dot"))
	return m


static func n(base: int, menge: float) -> int:
	return maxi(1, int(round(base * menge)))


# ------------------------------------------------------------------ projectile

## Fireball projectile: head (shader mesh), core, flame and spark tails (world space), ribbon,
## light. Only the look, pointing along -Z: flight and hits belong to the game (scripts/units/arrow.gd).
static func fireball(menge: float = 1.0, speed: float = 14.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Fireball"

	var head := MeshInstance3D.new()
	head.name = "Head"
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sm.radial_segments = 24
	sm.rings = 12
	head.mesh = sm
	head.rotation_degrees = Vector3(-90, 0, 0)      # +Y pole (UV.y = 0) points forward, along -Z
	head.scale = Vector3(1.0, 1.8, 1.0)             # stretched along the flight axis
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hm := ShaderMaterial.new()
	hm.shader = load(SH + "fx_fire_head.gdshader")
	hm.set_shader_parameter("noise_tex", shared_tex("noise_fine"))
	hm.render_priority = 2
	head.material_override = hm
	root.add_child(head)

	var core := MeshInstance3D.new()
	core.name = "Core"
	var cs := SphereMesh.new()
	cs.radius = 0.15
	cs.height = 0.3
	core.mesh = cs
	core.position = Vector3(0, 0, -0.08)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cm := ShaderMaterial.new()
	cm.shader = load(SH + "fx_soft_core.gdshader")
	cm.render_priority = 1
	core.material_override = cm
	root.add_child(core)

	var tail_len := speed * 0.5 + 2.0    # world-space particles trail behind: keep them inside the AABB [added]
	var flames := VB.emitter({
		"name": "Flames", "amount": n(40, menge), "lifetime": 0.35, "fixed_fps": 60,
		"aabb": [-1.5, -1.5, -1.0, 3.0, 3.0, tail_len],
		"pm": {"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.14,
			"direction": [0, 0, 1], "spread": 20.0, "initial_velocity_min": 0.4, "initial_velocity_max": 1.4,
			"gravity": [0, 0.6, 0], "damping_min": 1.0, "damping_max": 2.0,
			"scale_min": 0.6, "scale_max": 1.0, "scale_curve": [[0.0, 0.7], [0.2, 1.0], [1.0, 0.25]],
			"angle_min": 0.0, "angle_max": 360.0,
			"color_ramp": [[0.0, [3.0, 2.0, 0.9, 1.0]], [0.3, [2.2, 0.8, 0.15, 0.9]], [0.7, [0.9, 0.18, 0.04, 0.5]], [1.0, [0.3, 0.05, 0.02, 0.0]]]},
		"draw": {"mesh": "quad", "size": [0.6, 0.6], "material": erode_material("add")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}})
	root.add_child(flames)

	var sparks := VB.emitter({
		"name": "Sparks", "amount": n(16, menge), "lifetime": 0.3, "fixed_fps": 60, "align": "z_billboard_y_to_velocity",
		"aabb": [-1.5, -1.5, -1.0, 3.0, 3.0, tail_len],
		"pm": {"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE, "emission_sphere_radius": 0.2,
			"direction": [0, 0, 1], "spread": 35.0, "initial_velocity_min": 3.0, "initial_velocity_max": 8.0,
			"radial_velocity_min": 1.0, "radial_velocity_max": 2.0, "gravity": [0, 0, 0],
			"scale_min": 1.0, "scale_max": 1.5, "scale_curve": [[0.0, 1.0], [1.0, 0.0]],
			"color": [2.0, 1.3, 0.5, 1.0]},
		"draw": {"mesh": "quad", "size": [0.035, 0.22], "blend": "add", "billboard": "disabled", "texture": shared_tex("dot")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}})
	root.add_child(sparks)

	var ribbon := VB.emitter({
		"name": "Ribbon", "amount": 1, "lifetime": 8.0, "fixed_fps": 60, "trail": 0.22,
		"shader_process": SH + "fx_trail_follow.gdshader", "pm": {"color": Color(2.4, 1.0, 0.25, 1.0)},
		"aabb": [-1.5, -1.5, -1.0, 3.0, 3.0, tail_len],
		"draw": {"mesh": "ribbon", "size": [0.34, 0.34], "sections": 12, "section_length": 0.06, "section_segments": 2,
			"taper": [[0.0, 0.05], [1.0, 1.0]], "blend": "add", "billboard": "disabled", "texture": shared_tex("trail_fade")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}})
	ribbon.set_meta("fx_linger", 0.3)       # seconds to wait after a hit before freeing: the ribbon collapses in trail_lifetime
	root.add_child(ribbon)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.0
	light.omni_range = 4.0
	light.shadow_enabled = false
	root.add_child(light)
	return root


# ------------------------------------------------------------------ impact / explosion

## One-shot burst, +Y along the surface normal. size 1.0 = explosion, 0.4 = small impact.
static func burst(menge: float = 1.0, size: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Explosion" if size >= 0.75 else "Impact"
	root.set_script(load(RT + "fx_burst.gd"))
	var s := size
	var big := [-8.0 * s, -1.0, -8.0 * s, 16.0 * s, 9.0 * s, 16.0 * s]
	# Boxes measured by the original authors in their stage, rounded up. Measure again in our world (vfx_aabb.gd).
	var mid := [-4.8 * s, -4.0 * s, -4.8 * s, 9.6 * s, 9.0 * s, 9.6 * s]
	var smoke_box := [-8.5 * s, -7.5 * s, -8.5 * s, 17.0 * s, 17.5 * s, 17.0 * s]
	var shadow_off := {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}

	root.add_child(VB.emitter({
		"name": "Flash", "amount": 1, "lifetime": 0.12, "one_shot": true, "explosiveness": 1.0, "aabb": mid,
		"pm": {"gravity": [0, 0, 0], "initial_velocity_min": 0.0, "initial_velocity_max": 0.0,
			"scale_curve": [[0.0, 0.5], [0.25, 1.0], [1.0, 0.0]], "color": [2.4, 1.7, 1.0, 0.9]},
		"draw": {"mesh": "quad", "size": [2.0 * s, 2.0 * s], "blend": "add", "texture": shared_tex("dot")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "position": [0.0, 0.9 * s, 0.0]}}))

	root.add_child(VB.emitter({
		"name": "Fire", "amount": n(24, menge), "lifetime": 0.7, "one_shot": true, "explosiveness": 0.95, "aabb": mid,
		"pm": {"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.25 * s,
			"direction": [0, 1, 0], "spread": 180.0, "initial_velocity_min": 2.0 * s, "initial_velocity_max": 4.5 * s,
			"damping_min": 5.0, "damping_max": 7.0, "gravity": [0, 1.5, 0], "lifetime_randomness": 0.35,
			"scale_min": 0.7, "scale_max": 1.3, "scale_curve": [[0.0, 0.4], [0.15, 1.0], [1.0, 0.6]],
			"angle_min": 0.0, "angle_max": 360.0,
			"color_ramp": [[0.0, [2.4, 1.3, 0.45, 0.8]], [0.2, [1.8, 0.6, 0.1, 0.75]], [0.55, [0.8, 0.16, 0.03, 0.55]], [1.0, [0.1, 0.02, 0.01, 0.0]]]},
		"draw": {"mesh": "quad", "size": [2.0 * s, 2.0 * s], "material": erode_material("add")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "position": [0.0, 0.5 * s, 0.0]}}))

	root.add_child(VB.emitter({
		"name": "Smoke", "amount": n(14, menge), "lifetime": 1.8, "one_shot": true, "explosiveness": 0.9, "aabb": smoke_box,
		"draw_order": "view_depth",
		"pm": {"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.35 * s,
			"direction": [0, 1, 0], "spread": 70.0, "initial_velocity_min": 1.0 * s, "initial_velocity_max": 2.5 * s,
			"damping_min": 1.5, "damping_max": 2.5, "gravity": [0, 0.9, 0], "lifetime_randomness": 0.3,
			"scale_min": 0.8, "scale_max": 1.4, "scale_curve": [[0.0, 0.5], [1.0, 2.2]],
			"angle_min": 0.0, "angle_max": 360.0,
			"color_ramp": _smoke_ramp()},
		"draw": {"mesh": "quad", "size": [2.2 * s, 2.2 * s], "material": erode_material("mix")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "position": [0.0, 0.7 * s, 0.0]}}))

	var spark_pm := {"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.1 * s,
		"direction": [0, 1, 0], "spread": 75.0, "initial_velocity_min": 5.0 * s, "initial_velocity_max": 11.0 * s,
		"gravity": [0, -9.8, 0], "damping_min": 0.3, "damping_max": 0.6, "lifetime_randomness": 0.5,
		"scale_curve": [[0.0, 1.0], [0.7, 0.8], [1.0, 0.0]],
		"color_ramp": [[0.0, [3.0, 1.8, 0.6, 1.0]], [0.6, [2.0, 0.6, 0.1, 1.0]], [1.0, [0.8, 0.1, 0.02, 0.0]]]}
	spark_pm["collision_mode"] = ParticleProcessMaterial.COLLISION_RIGID
	spark_pm["collision_bounce"] = 0.35
	spark_pm["collision_friction"] = 0.25
	root.add_child(VB.emitter({
		"name": "Sparks", "amount": n(40, menge), "lifetime": 0.9, "one_shot": true, "explosiveness": 1.0, "aabb": big,
		"align": "z_billboard_y_to_velocity",
		"pm": spark_pm,
		"draw": {"mesh": "quad", "size": [0.045 * s, 0.38 * s], "blend": "add", "billboard": "disabled", "texture": shared_tex("dot")},
		"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "collision_base_size": 0.05}}))

	root.add_child(VB.emitter({
		"name": "Shockwave", "amount": 1, "lifetime": 0.4, "one_shot": true, "explosiveness": 1.0, "aabb": mid,
		"local_coords": true,
		"pm": {"gravity": [0, 0, 0], "initial_velocity_min": 0.0, "initial_velocity_max": 0.0,
			"scale_curve": [[0.0, 0.2], [0.3, 3.0], [1.0, 4.5]], "alpha_curve": [[0.0, 1.0], [1.0, 0.0]],
			"color": [2.5, 1.6, 0.8, 0.8]},
		"draw": {"mesh": "quad_y", "size": [1.0 * s, 1.0 * s], "blend": "add", "billboard": "disabled", "texture": shared_tex("ring")},
		"node": shadow_off}))

	if menge >= 1.0:
		var debris := VB.emitter({
			"name": "Debris", "amount": 8, "lifetime": 1.5, "one_shot": true, "explosiveness": 1.0, "aabb": big,
			"pm": {"direction": [0, 1, 0], "spread": 60.0, "initial_velocity_min": 4.0 * s, "initial_velocity_max": 8.0 * s,
				"gravity": [0, -9.8, 0], "collision_mode": ParticleProcessMaterial.COLLISION_RIGID, "collision_bounce": 0.3,
				"collision_friction": 0.4, "angle_min": 0.0, "angle_max": 360.0, "color": [0.12, 0.09, 0.07, 1.0]},
			"draw": {"mesh": "quad", "size": [0.16 * s, 0.16 * s], "blend": "mix", "texture": shared_tex("dot")},
			"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "collision_base_size": 0.12,
				"position": [0.0, 0.3 * s, 0.0]}})   # spawned inside the floor collider (base size 0.12 at y 0.05) they stuck [added]
		var trail := VB.emitter({
			"name": "DebrisSmoke", "amount": 1, "lifetime": 0.5, "aabb": big, "draw_order": "view_depth",
			"pm": {"gravity": [0, 0.5, 0], "initial_velocity_min": 0.0, "initial_velocity_max": 0.2,
				"scale_min": 0.6, "scale_max": 0.9, "scale_curve": [[0.0, 0.4], [1.0, 1.3]], "angle_min": 0.0, "angle_max": 360.0,
				"color_ramp": [[0.0, [0.08, 0.07, 0.065, 0.6]], [1.0, [0.04, 0.04, 0.04, 0.0]]]},
			"draw": {"mesh": "quad", "size": [0.35 * s, 0.35 * s], "material": erode_material("mix")},
			"node": shadow_off})
		root.add_child(debris)
		root.add_child(trail)
		VB.link_sub_emitter(debris, trail, ParticleProcessMaterial.SUB_EMITTER_CONSTANT, 1, 30.0)

	var light := OmniLight3D.new()
	light.name = "FlashLight"
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = 6.0
	light.omni_range = 5.0 * s
	light.shadow_enabled = false
	root.add_child(light)
	var decal := Decal.new()
	decal.name = "Scorch"
	decal.size = Vector3(2.6 * s, 1.0, 2.6 * s)
	decal.texture_albedo = shared_tex("scorch")
	decal.upper_fade = 0.3
	decal.lower_fade = 0.3
	root.add_child(decal)
	return root


## Smoke ramp. Fades in by 0.3 of its life so the fire reads first.
static func _smoke_ramp() -> Array:
	return [[0.0, [0.07, 0.06, 0.055, 0.0]], [0.3, [0.06, 0.055, 0.05, 0.8]], [1.0, [0.035, 0.035, 0.035, 0.0]]]
