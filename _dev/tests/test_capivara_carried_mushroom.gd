extends SceneTree

# Capivara Joe: o cogumelo na cabeça é sempre o PRÓXIMO que ela vai largar.
# L1 só larga o normal; L2+ alterna normal/venenoso, então o chapéu troca a cada
# drop. Andar novo: 4 quadros com patas.

const CAPI := "res://scenes/allies/capivara_joe.tscn"

var failures: int = 0


class FakePlayer extends Node2D:
	var lvl: int = 1
	func get_upgrade_count(id: String) -> int:
		return lvl if id == "capivara_joe" else 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _wearing_poison(c: Node) -> bool:
	var spr: AnimatedSprite2D = c.get_node("AnimatedSprite2D")
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(&"walk", 0)
	return tex is AtlasTexture and (tex as AtlasTexture).atlas.resource_path.ends_with("venenoso.png")


func _last_mushroom(world: Node) -> Node:
	var out: Node = null
	for c in world.get_children():
		if c.is_in_group("capivara_mushroom"):
			out = c
	return out


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var p := FakePlayer.new()
	p.add_to_group("player")
	world.add_child(p)
	var capi: Node2D = load(CAPI).instantiate()
	capi.position = Vector2(100, 100)
	world.add_child(capi)
	await process_frame
	await physics_frame

	var spr: AnimatedSprite2D = capi.get_node("AnimatedSprite2D")
	check(spr.sprite_frames.get_frame_count(&"walk") == 4, "andar novo tem 4 quadros")
	check(spr.sprite_frames.get_frame_texture(&"walk", 0).get_width() == 32, "quadro do andar 32px")
	check(not _wearing_poison(capi), "L1: carrega o cogumelo normal")
	capi._finish_drop()
	await physics_frame
	check(not _wearing_poison(capi), "L1: depois de largar continua normal")

	# Sobe pro L2: o próximo drop (contador ímpar) é o venenoso.
	p.lvl = 2
	await physics_frame
	await physics_frame
	check(capi.next_drop_is_damage(), "L2: próximo drop é o venenoso")
	check(_wearing_poison(capi), "L2: chapéu troca pro venenoso sem esperar o drop")
	var poison_walk := _wearing_poison(capi)
	capi._finish_drop()
	var m1 := _last_mushroom(world)
	check(m1 != null and bool(m1.is_damage_variant), "largou o venenoso que carregava")
	check(not _wearing_poison(capi) and poison_walk, "depois de largar, carrega o normal")
	capi._finish_drop()
	var m2 := _last_mushroom(world)
	check(m2 != null and m2 != m1 and not bool(m2.is_damage_variant), "largou o normal que carregava")
	check(_wearing_poison(capi), "e volta a carregar o venenoso")

	# A animação de largar existe nos dois chapéus e mantém o quadro na troca.
	check(spr.sprite_frames.has_animation(&"drop"), "venenoso tem animação de largar")
	spr.play(&"walk")
	spr.frame = 2
	capi._finish_drop()
	check(spr.animation == &"walk", "troca de chapéu mantém a animação")
	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
