extends GdUnitTestSuite
## Das Land von oben, als Bild für Wasser und Karte: rot = See, grün = Höhe.


class Shore extends LandGenerator:
	func is_wet(x: int, _z: int) -> bool:
		return x < 0

	func get_height(x: int, _z: int) -> int:
		return -6 if x < 0 else 2


## Das Bild, fertig gerechnet, mit der Kamera bei (40, 0).
func _picture(land: WorldGenerator) -> LandPicture:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.position.x = 40.0
	camera.make_current()
	var picture: LandPicture = auto_free(LandPicture.new())
	picture.setup(land)
	picture.set_process(false)
	add_child(picture)
	picture._process(0.0)
	if picture._task >= 0:
		while not WorkerThreadPool.is_task_completed(picture._task):
			await get_tree().process_frame
		picture._process(0.0)
	return picture


func test_it_knows_the_lake_and_the_height_of_the_land() -> void:
	var picture: LandPicture = await _picture(Shore.new())
	assert_vector(picture._corner).is_equal(Vector2i(32 - LandPicture.SIZE / 2, -LandPicture.SIZE / 2))
	var image: Image = picture._image
	var lake: Color = image.get_pixelv(Vector2i(-1, 5) - picture._corner)
	var land: Color = image.get_pixelv(Vector2i(0, 5) - picture._corner)
	assert_array([lake.r8, lake.g8]).is_equal([255, 250])  # -6 als Byte
	assert_array([land.r8, land.g8]).is_equal([0, 2])


func test_the_old_world_has_no_lakes_and_no_picture() -> void:
	var picture: LandPicture = await _picture(WorldGenerator.new())
	assert_object(picture._image).is_null()
