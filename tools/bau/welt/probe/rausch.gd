extends SceneTree
func _init() -> void:
	var a := FastNoiseLite.new(); a.frequency = 1.0 / 128.0; a.fractal_octaves = 4
	var b := FastNoiseLite.new(); b.seed = 1; b.frequency = 1.0 / 24.0
	var c := FastNoiseLite.new(); c.seed = 7; c.frequency = 1.0 / 60.0; c.fractal_type = FastNoiseLite.FRACTAL_NONE
	for p: Vector2 in [Vector2(0, 0), Vector2(10, 5), Vector2(-37, 88), Vector2(500, -300), Vector2(1234, 777)]:
		print("%s %.6f %.6f %.6f" % [p, a.get_noise_2d(p.x, p.y), b.get_noise_2d(p.x, p.y), c.get_noise_2d(p.x, p.y)])
	print("hash ", hash(Vector2i(3, -4)), " ", hash("trees"), " ", hash("%d trees" % 12345), " ", hash([1, 2]))
	quit()
