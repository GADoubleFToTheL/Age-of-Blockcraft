extends RefCounted
## scenario-godot-vfx 0.1, shortened: measures the visibility_aabb of a playing effect (the editor button
## "Generate Visibility AABB" in code). Needs a drawn run (tools/schauen.sh, not --headless): capture_aabb() reads the GPU.
## Template: start the effect inside the real world, then
##   var boxes: Dictionary = await preload("vfx_aabb.gd").new().fit(effect, 2.0)
## Returns {emitter: {live, fitted, old, old_encloses_live}}; write `fitted` into the effect by hand.
## Measured by the authors on 4.7.2: capture_aabb() pads particle positions by the longest axis of the draw mesh and
## ignores per-particle scale, so longest_axis x (max scale - 1) is added for emitters that scale above 1.

const VB = preload("vfx_build.gd")


func fit(fx: Node, seconds: float, margin: float = 0.1) -> Dictionary:
	var tree := fx.get_tree()
	var ems: Array = VB.emitters(fx)
	var boxes := {}
	var elapsed := 0.0
	while elapsed < seconds:      # game time, so it also holds with --fixed-fps
		await tree.process_frame
		if not is_instance_valid(fx):
			break      # effect freed itself: set free_when_done to false before measuring
		elapsed += fx.get_process_delta_time()
		for e in ems:
			var a: AABB = (e as GPUParticles3D).capture_aabb()
			if a.size == Vector3.ZERO:
				continue
			var key := str(fx.get_path_to(e))
			boxes[key] = boxes[key].merge(a) if boxes.has(key) else a
	var rows := {}
	if not is_instance_valid(fx):
		return rows
	for e in ems:
		var key := str(fx.get_path_to(e))
		if not boxes.has(key):
			continue
		var live: AABB = boxes[key]
		rows[key] = {"live": live, "fitted": live.grow(live.size.length() * margin * 0.5 + _scale_pad(e)),
				"old": (e as GPUParticles3D).visibility_aabb,
				"old_encloses_live": (e as GPUParticles3D).visibility_aabb.encloses(live)}
	# sub-emitter children: also cover the parent's box (spawn positions come from the parent)
	for e in ems:
		var child := (e as GPUParticles3D).get_node_or_null((e as GPUParticles3D).sub_emitter)
		if child and rows.has(str(fx.get_path_to(e))) and rows.has(str(fx.get_path_to(child))):
			var row: Dictionary = rows[str(fx.get_path_to(child))]
			row["fitted"] = row["fitted"].merge(rows[str(fx.get_path_to(e))]["fitted"])
	return rows


## Extra padding capture_aabb() leaves out: it grows by the mesh's longest axis at scale 1.
static func _scale_pad(e: GPUParticles3D) -> float:
	var pm := e.process_material as ParticleProcessMaterial
	if pm == null or e.draw_pass_1 == null:
		return 0.0
	var mx := pm.scale_max
	var ct := pm.scale_curve as CurveTexture
	if ct and ct.curve:
		var cm := 0.0
		for i in ct.curve.point_count:
			cm = maxf(cm, ct.curve.get_point_position(i).y)
		mx *= cm
	var longest := e.draw_pass_1.get_aabb().get_longest_axis_size()
	return longest * maxf(0.0, mx - 1.0)
