extends GdUnitTestSuite
## Spielende: Sieg und Niederlage.


func test_outcome() -> void:
	assert_str(EndWindow.outcome(false, false, false)).is_empty()  # noch kein Lager gebaut: man kann nicht verlieren
	assert_str(EndWindow.outcome(false, true, true)).is_empty()  # es läuft
	assert_str(EndWindow.outcome(false, true, false)).is_equal("lost")  # alle eigenen Lager zerstört
	assert_str(EndWindow.outcome(true, true, true)).is_equal("won")  # Hauptlager des Gegners zerstört
	assert_str(EndWindow.outcome(true, false, false)).is_equal("won")  # auch ohne eigenes Lager
