class_name AbilityRing
extends MeshInstance3D
## Leuchtende Welle, die sich um eine Stelle ausbreitet: so weit reicht eine Fähigkeit.
## Eine niedrige runde Wand statt eines Bilds am Boden, damit sie auch aus den Augen der Figur und auf Hügeln zu sehen ist.

const SECONDS: float = 0.7
const HEIGHT: float = 1.0

static var _light: GradientTexture2D  ## unten hell, nach oben durchsichtig


static func spread(root: Node, at: Vector3, radius: float, color: Color) -> void:
	if _light == null:
		_light = GradientTexture2D.new()
		_light.gradient = Gradient.new()
		_light.gradient.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.9)]
		_light.fill_to = Vector2(0.0, 0.5)  # die Wand eines Zylinders zeigt nur die obere Hälfte des Bilds
	var wall := CylinderMesh.new()
	wall.top_radius = 1.0
	wall.bottom_radius = 1.0
	wall.height = HEIGHT
	wall.cap_top = false
	wall.cap_bottom = false
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = _light
	material.albedo_color = color
	wall.material = material
	var ring := AbilityRing.new()
	ring.mesh = wall
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(0.5, 1.0, 0.5)
	root.add_child(ring)
	ring.global_position = at + Vector3.UP * HEIGHT / 2.0
	var tween: Tween = ring.create_tween()
	tween.tween_property(ring, "scale", Vector3(radius, 1.0, radius), SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, SECONDS * 0.4).set_delay(SECONDS * 0.6)
	tween.tween_callback(ring.queue_free)
