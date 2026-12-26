class Driver extends "res://_schau/film.gd":
	## Szene: Wiese am See, auf einen Baum zu und Holz hacken
	func run() -> void:
		await los("Normal", "Krieger"); RenderingServer.render_loop_enabled = false
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		p.inventory.add("stone_axe", 1); await hin(-23.5, 13.5); await blick(176.0, 1.0); await _settled(60.0); await still(6.0)
		var stamm := Vector3(-20.5, 0.4, 27.5)  # Baum (-21, 27), Fuß -1
		await an("wald")
		dreh(26.0, -2.0, 1.7); await lauf("move_forward", 1.7)  # Blick zum See
		await geh_zu(stamm, 2.3, 5.0, stamm, 0.09)
		for i: int in 10: sieh(stamm, 0.3); await _f(1)
		await druecke("mine", true)
		for i: int in int(4.2 * FPS):
			if wa.block_at(Vector3i(-21, 0, 27)) == "": stamm.y = lerpf(stamm.y, 1.6, 0.12)  # der Block ist weg: der nächste darüber
			sieh(stamm, 0.2); await _f(1)
		await druecke("mine", false); await warte(0.4)
		print("* Holz: ", p.inventory.count("wood")); await aus(); await ende()
