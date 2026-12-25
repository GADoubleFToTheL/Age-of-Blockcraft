extends GdUnitTestSuite
## Herstellen im Raster: Muster erkennen (verschoben, gespiegelt), Sperren durch Ort und Forschung.

const RECIPES: Dictionary = {
	"planks": {"pattern": ["W"], "key": {"W": "wood"}, "result": {"item": "planks", "count": 4}},
	"stick": {"pattern": ["P", "P"], "key": {"P": "planks"}, "result": {"item": "stick", "count": 4}},
	"axe": {"pattern": ["M ", "MS", " S"], "key": {"M": "planks", "S": "stick"}, "result": {"item": "axe", "count": 1},
		"at": "smithy", "requires_tech": "tools"},
}
const BUILDINGS: Dictionary = {"smithy": {"name": "Schmiede"}}


func test_single_item_matches_anywhere() -> void:
	assert_str(Crafting.find(["wood", "", "", ""], 2, RECIPES)).is_equal("planks")
	assert_str(Crafting.find(["", "", "", "", "", "", "", "", "wood"], 3, RECIPES)).is_equal("planks")
	assert_str(Crafting.find(["", "", "", ""], 2, RECIPES)).is_empty()
	assert_str(Crafting.find(["wood", "wood", "", ""], 2, RECIPES)).is_empty()  # zwei Stück sind ein anderes Muster


func test_pattern_may_be_shifted_but_not_turned() -> void:
	assert_str(Crafting.find(["planks", "", "planks", ""], 2, RECIPES)).is_equal("stick")
	assert_str(Crafting.find(["", "planks", "", "planks"], 2, RECIPES)).is_equal("stick")
	assert_str(Crafting.find(["planks", "planks", "", ""], 2, RECIPES)).is_empty()  # nebeneinander statt übereinander


func test_pattern_may_be_mirrored() -> void:
	var axe: Array = ["planks", "", "", "planks", "stick", "", "", "stick", ""]
	var mirrored: Array = ["", "", "planks", "", "stick", "planks", "", "stick", ""]
	assert_str(Crafting.find(axe, 3, RECIPES)).is_equal("axe")
	assert_str(Crafting.find(mirrored, 3, RECIPES)).is_equal("axe")
	mirrored[0] = "wood"  # ein Stück zu viel
	assert_str(Crafting.find(mirrored, 3, RECIPES)).is_empty()
	axe[4] = "planks"  # falscher Gegenstand an einer Stelle
	assert_str(Crafting.find(axe, 3, RECIPES)).is_empty()


## Erst die Forschung, dann der Ort: Ohne sie gibt es das Gebäude oft noch gar nicht.
func test_problem_names_research_and_place() -> void:
	var research := Research.new({"tools": {"name": "Werkzeugkunde"}}, {}, {})
	assert_str(Crafting.problem(RECIPES["planks"], "", research, BUILDINGS)).is_empty()
	for station: String in ["", "smithy"]:
		assert_str(Crafting.problem(RECIPES["axe"], station, research, BUILDINGS)).is_equal("Braucht die Forschung „Werkzeugkunde“ (R)")
	research.researched["tools"] = true
	assert_str(Crafting.problem(RECIPES["axe"], "", research, BUILDINGS)).is_equal("Geht nur hier: Schmiede")
	assert_str(Crafting.problem(RECIPES["axe"], "smithy", research, BUILDINGS)).is_empty()


func test_fits() -> void:
	assert_bool(Crafting.fits(RECIPES["stick"], Crafting.SMALL)).is_true()
	assert_bool(Crafting.fits(RECIPES["axe"], Crafting.SMALL)).is_false()
	assert_bool(Crafting.fits(RECIPES["axe"], Crafting.SIZE)).is_true()


func test_ingredients_and_what_is_lacking() -> void:
	var items: Dictionary = {"planks": {"name": "Bretter"}, "stick": {"name": "Stock", "counted": ["Stock", "Stöcke"]}}
	assert_str(Crafting.ingredients_text(RECIPES["axe"], items)).is_equal("2 Bretter, 2 Stöcke")
	assert_array([BuildMode.missing_text({"stick": 1}, items), BuildMode.missing_text({"stick": 1.0, "planks": 3.0}, items), BuildMode.missing_text({}, items)]) \
		.is_equal(["Es fehlt: 1 Stock", "Es fehlen: 1 Stock, 3 Bretter", ""])
	var inventory := Inventory.new(items, 2, 0)
	assert_dict(Crafting.lacking(RECIPES["axe"], inventory)).is_equal({"planks": 2, "stick": 2})
	inventory.add("stick", 1)
	inventory.hand = {"item": "stick", "count": 1}
	inventory.grid[8] = {"item": "planks", "count": 1}
	assert_dict(Crafting.lacking(RECIPES["axe"], inventory)).is_equal({"planks": 1})  # Inventar, Hand und Raster zählen zusammen


func test_pattern_with_empty_border_still_matches() -> void:
	var padded: Dictionary = {"stick": {"pattern": ["   ", " P ", " P "], "key": {"P": "planks"}, "result": {"item": "stick", "count": 4}}}
	assert_str(Crafting.find(["planks", "", "planks", ""], 2, padded)).is_equal("stick")
	assert_bool(Crafting.fits(padded["stick"], Crafting.SMALL)).is_true()
