extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var k1: Dictionary = DayCycleKeys.state_for_wave(1)
	var k7: Dictionary = DayCycleKeys.state_for_wave(7)
	check(is_equal_approx(k1["skew"], 0.35), "wave 1: skew 0.35")
	check(is_equal_approx(k7["len"], 0.60), "wave 7: len 0.60")
	for w in [14, 30]:
		var k: Dictionary = DayCycleKeys.state_for_wave(w)
		check(is_equal_approx(k["lamp"], 1.40) and k["tint"].is_equal_approx(Color(0.64, 0.57, 0.84)), "wave %d: crepusculo (lamp 1.4)" % w)
	check(is_equal_approx(DayCycleKeys.state_for_wave(4)["skew"], 0.45), "wave 4: meio do caminho entre 1 e 7")
	for w in range(1, 31):
		check(DayCycleKeys.state_for_wave(w)["skew"] >= 0.3, "wave %d: sombra sempre inclinada pro mesmo lado (nunca escondida atras)" % w)
	check(is_equal_approx(DayCycleKeys.lerp_state(k1, k7, 0.5)["alpha"], 0.36), "lerp_state 0.5: alpha 0.36")
	check(is_equal_approx(DayCycleKeys.neutral_state()["alpha"], 0.0) and DayCycleKeys.neutral_state()["tint"].is_equal_approx(Color.WHITE), "neutral: sem sombra, tom branco")
	check(DayCycleKeys.state_for_wave(0)["skew"] == k1["skew"], "wave 0 = wave 1")
	quit(1 if failures > 0 else 0)
