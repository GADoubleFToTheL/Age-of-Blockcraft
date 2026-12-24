extends GdUnitTestSuite
## Leistungs-Probe: Bildraten berechnen und in einen verständlichen Satz fassen.


func test_rates_are_the_mean_and_the_slowest_hundredth() -> void:
	var frames := PackedInt64Array()
	for i: int in 198:
		frames.append(10_000)
	frames.append_array([60_000, 40_000])  # zwei von 200 Bildern sind ein Hundertstel
	var rate: Vector2 = Benchmark.rates(frames)
	assert_float(rate.x).is_equal_approx(200.0 / 2.08, 0.01)
	assert_float(rate.y).is_equal_approx(20.0, 0.01)
	assert_float(Benchmark.rates(PackedInt64Array([50_000])).y).is_equal_approx(20.0, 0.01)


func test_report_says_in_one_sentence_how_the_game_runs() -> void:
	var fine: Dictionary = {"title": "Anfang", "mean": 144.4, "low": 70.0, "gpu": 3.0}
	var uneven: Dictionary = {"title": "Dorf", "mean": 75.0, "low": 22.0, "gpu": 9.0}
	var choppy: Dictionary = {"title": "Schlacht", "mean": 24.0, "low": 11.0, "gpu": 30.0}
	assert_str(Benchmark.verdict([fine])).is_equal("Das Spiel läuft auf diesem PC flüssig.")
	var capped: Dictionary = {"title": "Anfang", "mean": 59.94, "low": 29.6, "gpu": 3.0}  # der Treiber deckelt, in der Tabelle steht 60
	assert_str(Benchmark.verdict([capped])).is_equal("Das Spiel läuft auf diesem PC flüssig.")
	assert_str(Benchmark.verdict([fine, uneven])).is_equal("Das Spiel läuft auf diesem PC, ist aber nicht ganz flüssig bei „Dorf“.")
	assert_str(Benchmark.verdict([fine, uneven, choppy])).is_equal("Das Spiel ruckelt auf diesem PC bei „Schlacht“.")
	var text: String = Benchmark.report([fine, choppy], {"Grafikkarte": "Muster 3000"})
	assert_str(text).contains("Muster 3000").contains("144").contains("%.1f" % (1000.0 / 24.0))
