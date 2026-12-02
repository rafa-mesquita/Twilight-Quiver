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
	# Lojas antes de wave de boss (6, 13, 20) ficam de fora; a janela sorteia nas outras.
	var excluded: Array[int] = [6, 13, 20]
	var no_boss_shop: bool = true
	var still_one_per_window: bool = true
	var seen_18_19: Dictionary = {}
	for run in 200:
		var waves: Array[int] = StructureSchedule.roll(40, rng, excluded)
		if waves.size() != windows.size():
			still_one_per_window = false
			continue
		for w in waves:
			if excluded.has(w):
				no_boss_shop = false
		seen_18_19[waves[3]] = true
	check(no_boss_shop, "roll: nunca cai na loja antes de wave de boss (6, 13, 20)")
	check(still_one_per_window, "roll: continua 1 loja por janela com exclusoes")
	check(seen_18_19.keys().size() == 2 and seen_18_19.has(18) and seen_18_19.has(19), "roll: janela 18-20 sorteia so 18 ou 19")
	quit(1 if failures > 0 else 0)
