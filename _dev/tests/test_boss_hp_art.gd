extends SceneTree

# Barra de HP do boss repaginada (moldura com olho + coroa, essência com bolhas):
# instala nas duas barras, entra sem animar, golpe deixa rastro que escorre,
# olho fecha no golpe, barra dupla da wave 21 também usa.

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

	for bar in [hud.boss_hp_bar, hud.boss_hp_bar2]:
		var art: BossHpArt = bar.get_node_or_null("ArtScale/BossHpArt")
		check(art != null and art.get_index() == 0, "%s: essência atrás das bordas" % bar.name)
		check(bar.get_node_or_null("ArtScale/BossHpCrest") != null, "%s: camada do olho/coroa" % bar.name)
		check(not bar.get_node("ArtScale/Fill").visible, "%s: fill antigo escondido" % bar.name)
	var art: BossHpArt = hud._boss_art(hud.boss_hp_bar)
	check(art._cap_in.size() == BossHpArt.FILL_Y1 - BossHpArt.FILL_Y0 + 1 and art._cap_in[8] < art._cap_in[0], "máscara das pontas lida da moldura")

	var boss := FakeBoss.new()
	boss.add_to_group("boss")
	boss.add_to_group("mage_monkey")
	boss.hp = 1000.0
	world.add_child(boss)
	await process_frame
	await process_frame
	check(hud.boss_hp_bar.visible, "barra aparece com boss")
	check(is_equal_approx(art._shown, 1000.0 / 1600.0) and is_equal_approx(art._chip, art._shown), "boss novo entra sem animar")
	check(art._flash == 0.0, "sem clarão ao aparecer")

	boss.hp = 800.0
	await process_frame
	check(is_equal_approx(art._shown, 0.5), "golpe baixa na hora")
	check(art._chip > 0.6, "rastro segura o HP perdido")
	check(art._flash > 0.5 and art._blink > 0.0, "clarão + olho fecha no golpe")
	await create_timer(0.9).timeout
	check(art._chip < 0.6, "rastro escorre depois de segurar (%.2f)" % art._chip)
	check(hud.boss_hp_label.text == "800/1600", "número do HP")

	boss.hp = 1600.0
	await process_frame
	await process_frame
	check(is_equal_approx(art._shown, 1.0) and art._chip >= 1.0, "cura enche direto (%.3f / %.3f)" % [art._shown, art._chip])

	# Wave 21: dois bosses → barra dupla também com a arte nova.
	var dusk := FakeBoss.new()
	dusk.add_to_group("boss")
	dusk.add_to_group("duskrose")
	dusk.hp = 400.0
	world.add_child(dusk)
	await process_frame
	await process_frame
	var art2: BossHpArt = hud._boss_art(hud.boss_hp_bar2)
	check(hud.boss_hp_bar2.visible and is_equal_approx(art2._shown, 0.25) and art2._flash == 0.0, "barra dupla entra sem animar (%.2f)" % art2._shown)

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
