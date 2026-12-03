extends SceneTree

# Chuva de Flechas — som do lançamento.
# 1) O arquivo de flecha é o mesmo do tiro (7,5 s). No tiro normal ele é cortado
#    quando a flecha some; na chuva tocava solto e durava os 7,5 s inteiros
#    (empilhando no L4). Tem que acabar rápido (≤ ~0,6 s).
# 2) O som segue o elemental, igual ao tiro normal: Maré = água, Pedra = pedra.

var failures: int = 0
var world: Node2D
var p: Node2D


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func rain_sounds() -> Array:
	return world.get_children().filter(func(c):
		return c is AudioStreamPlayer and is_instance_valid(c) \
			and (c as Node).has_meta(&"arrow_rain_sfx"))


func cast_and_get() -> AudioStreamPlayer:
	await create_timer(0.8).timeout
	await process_frame
	p._cast_arrow_rain(Vector2(60, 0))
	await process_frame
	var arr: Array = rain_sounds()
	return arr[0] if arr.size() == 1 else null


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame
	p._diamond_upgrade_id = ""
	p.global_position = Vector2.ZERO
	p.arrow_rain_level = 4

	p._cast_arrow_rain(Vector2(60, 0))
	await process_frame
	check(rain_sounds().size() == 1, "1 som tocando ao lançar a chuva")
	var s: AudioStreamPlayer = rain_sounds()[0] if not rain_sounds().is_empty() else null
	check(s != null and s.playing, "som tocando logo após o lançamento")

	await create_timer(0.8).timeout
	await process_frame
	await process_frame
	check(rain_sounds().is_empty(), "som da chuva já acabou 0,8 s depois (não toca os 7,5 s do arquivo)")

	# L4: 3 chuvas seguidas não empilham sons longos
	for i in 3:
		p._cast_arrow_rain(Vector2(60, 0))
		await create_timer(0.3).timeout
	await create_timer(0.8).timeout
	await process_frame
	check(rain_sounds().is_empty(), "várias chuvas seguidas: nenhum som sobrando")

	# Som de lançamento por elemental
	var arrow_consts: Dictionary = (load("res://scripts/skills/arrow.gd") as GDScript).get_script_constant_map()
	var s_plain: AudioStreamPlayer = await cast_and_get()
	check(s_plain != null and s_plain.stream == p.ARROW_RAIN_SOUND, "sem elemental: som de flecha")
	p.tide_arrow_level = 1
	var s_tide: AudioStreamPlayer = await cast_and_get()
	check(s_tide != null and s_tide.stream == arrow_consts["TIDE_SHOOT_SOUND"], "Maré: som de água no lançamento")
	p.tide_arrow_level = 0
	p.stone_arrow_level = 1
	var s_stone: AudioStreamPlayer = await cast_and_get()
	check(s_stone != null and s_stone.stream == arrow_consts["STONE_SHOOT_SOUND"], "Pedra: som de pedra no lançamento")
	p.stone_arrow_level = 0
	await create_timer(0.8).timeout
	await process_frame
	check(rain_sounds().is_empty(), "sons de elemental também acabam rápido")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
