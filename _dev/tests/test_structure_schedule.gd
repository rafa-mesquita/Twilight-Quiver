extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var w20: Array[Vector2i] = StructureSchedule.windows_up_to(20)
	check(w20 == [Vector2i(3, 6), Vector2i(10, 12), Vector2i(14, 16), Vector2i(18, 20)], "windows_up_to(20) = 3-6, 10-12, 14-16, 18-20")
	var windows: Array[Vector2i] = StructureSchedule.windows_up_to(40)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var inside_ok: bool = true
	var size_ok: bool = true
	var no_13: bool = true
	var ascending: bool = true
	var seen_first: Dictionary = {}
	for run in 200:
		var waves: Array[int] = StructureSchedule.roll(40, rng)
		if waves.size() != windows.size():
			size_ok = false
			continue
		for i in waves.size():
			var w: int = waves[i]
			if w < windows[i].x or w > windows[i].y:
				inside_ok = false
			if w == 13:
				no_13 = false
			if i > 0 and w <= waves[i - 1]:
				ascending = false
		seen_first[waves[0]] = true
	check(size_ok, "roll: uma wave por janela")
	check(inside_ok, "roll: cada wave cai dentro da sua janela")
	check(no_13, "roll: wave 13 nunca aparece")
	check(ascending, "roll: waves em ordem crescente")
	check(seen_first.has(3) and seen_first.has(4) and seen_first.has(5) and seen_first.has(6), "roll: 3, 4, 5 e 6 aparecem na 1a janela (aleatorio)")
	quit(1 if failures > 0 else 0)
