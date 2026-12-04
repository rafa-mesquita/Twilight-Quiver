extends SceneTree

# Barra de HP da Duskrose (2026-12-04): essência rosa (diferencia do Mage Monkey)
# e pétala no medalhão da esquerda no lugar do olho. Vale na barra única (W14) e
# na barra dela na W21; o Mage Monkey continua roxo com o olho.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


class FakeBoss extends Node2D:
	var hp: float = 1600.0
	var max_hp: float = 1600.0


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))

	# ---------- BossHpArt: estilos ----------
	var a := BossHpArt.new()
	check(a.style == BossHpArt.STYLE_DEFAULT, "estilo padrão é o roxo")
	check(a.crest_icon() == "eye", "padrão tem olho no medalhão")
	check(a.palette()["main"] == BossHpArt.P_MAIN, "padrão usa a essência roxa")
	a.set_style(BossHpArt.STYLE_ROSE)
	var pal: Dictionary = a.palette()
	check(a.crest_icon() == "petal", "rosa tem pétala no medalhão")
	check(pal["main"] != BossHpArt.P_MAIN, "rosa troca a essência")
	for k in ["light", "main", "dark", "deep", "bg", "chip"]:
		var c: Color = pal[k]
		check(c.r > c.b and c.r > c.g, "tom '%s' da rosa puxa pro rosa (%s)" % [k, c.to_html(false)])
	a.set_style(BossHpArt.STYLE_DEFAULT)
	check(a.crest_icon() == "eye" and a.palette()["main"] == BossHpArt.P_MAIN, "volta pro roxo")
	a.free()

	# ---------- HUD: aplica por boss ----------
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var fwm := Node.new()
	fwm.add_to_group("wave_manager")
	world.add_child(fwm)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame

	var dusk := FakeBoss.new()
	dusk.add_to_group("boss")
	dusk.add_to_group("duskrose")
	world.add_child(dusk)
	await process_frame
	await process_frame
	var art: BossHpArt = hud._boss_art(hud.boss_hp_bar)
	check(hud.boss_hp_bar.visible and art.style == BossHpArt.STYLE_ROSE, "W14: barra da Duskrose fica rosa")
	dusk.free()
	await process_frame
	await process_frame

	var monkey := FakeBoss.new()
	monkey.add_to_group("boss")
	monkey.add_to_group("mage_monkey")
	world.add_child(monkey)
	await process_frame
	await process_frame
	check(hud.boss_hp_bar.visible and art.style == BossHpArt.STYLE_DEFAULT, "Mage Monkey continua roxo")

	# W21: Gorilla à esquerda (roxo), Duskrose à direita (rosa).
	var dusk2 := FakeBoss.new()
	dusk2.add_to_group("boss")
	dusk2.add_to_group("duskrose")
	world.add_child(dusk2)
	await process_frame
	await process_frame
	var art2: BossHpArt = hud._boss_art(hud.boss_hp_bar2)
	check(art.style == BossHpArt.STYLE_DEFAULT, "W21: barra do Gorilla roxa")
	check(hud.boss_hp_bar2.visible and art2.style == BossHpArt.STYLE_ROSE, "W21: barra da Duskrose rosa")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
