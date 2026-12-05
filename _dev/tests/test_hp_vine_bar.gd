extends SceneTree

# Barra de HP de vinha (sai do hexágono do contador): encaixe na HUD, número do
# HP em cima do sangue, coágulo/pingos no dano, cura avança devagar, garras só
# com o contador visível, e a barra do dash/ícones de skill não ficam embaixo
# da vinha.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _content_bottom(tex: Texture2D) -> int:
	var img := tex.get_image()
	img.decompress()
	for y in range(img.get_height() - 1, -1, -1):
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.1:
				return y
	return -1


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
	# As medidas abaixo são do layout superior, com o dash abaixo da vida.
	hud._apply_left_hud_position(false)

	var vine: HpVineBar = hud.get_node_or_null("HpBar/HpVine")
	check(vine != null, "HUD criou a vinha dentro do HpBar")
	if vine == null:
		quit(1)
		return
	check(hud.hp_bar.get_child(0) == vine, "vinha desenha atrás do número")
	check(not hud.hp_bar_fill.visible, "retângulo vermelho antigo escondido")
	var s: Vector2 = hud.HUD_RUNTIME_SCALE
	check(vine.scale == s, "vinha escalada igual ao HudFrame")
	# O canto (0,0) da vinha cai no canto do HudFrame (coordenadas 1× batem).
	var origin: Vector2 = vine.get_global_transform() * Vector2.ZERO
	check(origin.distance_to(hud.hud_frame.get_global_transform() * Vector2.ZERO) < 0.5, "vinha alinhada com o hexágono (%s)" % origin)
	var blood_top_left: Vector2 = hud.hud_frame.position + Vector2(HpVineBar.X0, HpVineBar.Y0) * s
	check(hud.hp_bar.position.distance_to(blood_top_left) < 0.5, "número do HP em cima do sangue (%s)" % hud.hp_bar.position)

	hud._on_player_hp_changed(100.0, 100.0)
	check(is_equal_approx(vine._shown, 1.0) and hud.hp_bar_label.text == "100/100", "começa cheia, sem animação")
	hud._on_player_hp_changed(60.0, 100.0)
	check(is_equal_approx(vine._shown, 0.6), "dano: sangue cai na hora")
	check(vine._chip > 0.95, "pedaço perdido vira coágulo")
	check(vine._drips.size() >= 1, "pinga sangue no dano (%d)" % vine._drips.size())
	check(hud.hp_bar_label.text == "60/100", "número atualiza (%s)" % hud.hp_bar_label.text)
	await create_timer(1.4).timeout
	check(absf(vine._chip - 0.6) < 0.02, "coágulo escorre até o HP atual (%.2f)" % vine._chip)
	hud._on_player_hp_changed(90.0, 100.0)
	await create_timer(0.15).timeout
	check(vine._shown > 0.6 and vine._shown < 0.9, "cura avança devagar (%.2f)" % vine._shown)
	await create_timer(0.6).timeout
	check(is_equal_approx(vine._shown, 0.9), "cura chega no HP (%.2f)" % vine._shown)
	hud._on_player_hp_changed(20.0, 100.0)
	await create_timer(1.8).timeout
	check(vine._drips.size() >= 1 or vine._low_drip_cd < 1.6, "HP baixo continua gotejando")

	# Garras no hexágono só com o contador visível.
	hud.hud_frame.visible = false
	check(not vine.frame_ref.visible, "sem contador: garras escondidas")
	hud.hud_frame.visible = true

	# Recarga do espaço em vinha fina, pendurada na de HP.
	var dv: DashVineBar = hud.get_node_or_null("DashCdBar/DashVine")
	check(dv != null and hud.dash_cd_bar.get_child(0) == dv, "recarga virou vinha, atrás do texto")
	check(not hud.dash_cd_fill.visible, "retângulo azul antigo escondido")
	var dv_origin: Vector2 = dv.get_global_transform() * Vector2.ZERO
	check(dv_origin.distance_to(hud.hud_frame.position + Vector2(0, DashVineBar.ORIGIN_Y) * s) < 0.5, "recarga alinhada com a vinha de HP (%s)" % dv_origin)
	check(is_equal_approx(hud.dash_cd_bar.position.x, hud.hp_bar.position.x) and is_equal_approx(hud.dash_cd_bar.size.x, hud.hp_bar.size.x), "texto da recarga com a mesma largura/início do HP")
	hud._on_dash_cooldown_changed(1.5, 3.0)
	check(not dv.ready_now and is_equal_approx(dv.ratio, 0.5), "recarregando: metade")
	hud._on_dash_cooldown_changed(0.0, 3.0)
	check(dv.ready_now and dv._ready_flash > 0.9, "pronto: pisca")
	check(hud.dash_cd_label.text == "HUD_DASH_READY", "texto Pronto")
	var icon0: Control = hud.get_node("FireSkillIcon")
	check(is_equal_approx(icon0.position.x, float(42 * 3)), "ícones começam onde a vinha começa (%.0f)" % icon0.position.x)

	# Layout: dash e ícones abaixo da vinha.
	var vine_bottom: float = hud.hud_frame.position.y + float(_content_bottom(HpVineBar.TEX_BACK) + 1) * s.y
	check(hud.dash_cd_bar.position.y >= vine_bottom, "barra do dash abaixo da vinha (%.0f >= %.0f)" % [hud.dash_cd_bar.position.y, vine_bottom])
	var icon: Control = hud.get_node("FireSkillIcon")
	check(icon.position.y >= hud.dash_cd_bar.position.y + hud.dash_cd_bar.size.y, "ícones de skill abaixo do dash (%.0f)" % icon.position.y)
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
