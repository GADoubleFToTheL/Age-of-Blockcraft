class_name AbilityRing
extends MeshInstance3D
## Leuchtende Welle, die sich um eine Stelle ausbreitet: so weit reicht eine Fähigkeit.
## Eine niedrige runde Wand statt eines Bilds am Boden, damit sie auch aus den Augen der Figur und auf Hügeln zu sehen ist.

const SECONDS: float = 0.7
const HEIGHT: float = 1.0

static var _look: StandardMaterial3D  ## bleibt für immer: Mit dem letzten Ring vergäße Godot sonst, wie man ihn zeichnet, und der nächste stockte


static func spread(root: Node, at: Vector3, radius: float, color: Color) -> void:
	if _look == null:
		var light := GradientTexture2D.new()  # unten hell, nach oben durchsichtig
		light.gradient = Gradient.new()
		light.gradient.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.9)]
		light.fill_to = Vector2(0.0, 0.5)  # die Wand eines Zylinders zeigt nur die obere Hälfte des Bilds
		_look = StandardMaterial3D.new()
		_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_look.cull_mode = BaseMaterial3D.CULL_DISABLED
		_look.albedo_texture = light
		_look.get_rid()  # erst damit legt Godot den Shader an, den jeder Ring danach mitbenutzt
	var wall := CylinderMesh.new()
	wall.top_radius = 1.0
	wall.bottom_radius = 1.0
	wall.height = HEIGHT
	wall.cap_top = false
	wall.cap_bottom = false
	var material: StandardMaterial3D = _look.duplicate()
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
