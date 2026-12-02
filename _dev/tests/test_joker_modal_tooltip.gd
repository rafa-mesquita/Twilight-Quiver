extends SceneTree

# Modal do coringa (Último Desejo): passar o mouse num ícone tem que mostrar o
# tooltip com o que o upgrade faz, com o nível que o coringa vai dar em destaque,
# e o tooltip não pode ficar apagado pelo fade do shop atrás do modal.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


class FakePlayer:
	extends Node2D
	var levels: Dictionary = {"multi_arrow": 2, "hp": 6}
	var gold: int = 0
	var joker_used: bool = false
	var joker_uses_this_run: int = 0

	func get_upgrade_count(id: String) -> int:
		return int(levels.get(id, 0))

	func pet_level_cap(_id: String) -> int:
		return 4


func _effective_alpha(n: CanvasItem) -> float:
	var a: float = 1.0
	var cur: Node = n
	while cur != null:
		if cur is CanvasItem:
			a *= (cur as CanvasItem).modulate.a
		cur = cur.get_parent()
	return a


func _initialize() -> void:
	TranslationServer.set_locale("pt_BR")
	var player := FakePlayer.new()
	player.add_to_group("player")
	root.add_child(player)
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame

	shop._open_joker_modal()
	await process_frame
	var chips: Array = shop._joker_chips
	check(chips.size() >= 2, "modal montou chips (%d)" % chips.size())

	var multi_btn: Button = null
	var hp_btn: Button = null
	for e in chips:
		if String(e["id"]) == "multi_arrow":
			multi_btn = e["btn"]
		elif String(e["id"]) == "hp":
			hp_btn = e["btn"]
	check(multi_btn != null and hp_btn != null, "chips de multi_arrow e hp existem")

	# Hover no Múltiplas Flechas (nível 2 → 3).
	multi_btn.mouse_entered.emit()
	for i in 4:
		await process_frame
	var tip: Control = shop._augment_tooltip
	check(tip != null and tip.visible, "tooltip aparece no hover do chip")
	if tip != null:
		var txt: String = shop._augment_tooltip_label.text
		check(txt.contains(tr("SHOP_UPG_MULTI_ARROW")), "tooltip tem o nome do upgrade")
		check(txt.contains(tr("SHOP_MULTI_ARROW_DESC_3")), "tooltip tem a desc do nível 3")
		check(txt.contains("→ ★ 3"), "header mostra o nível que o coringa dá")
		check(_effective_alpha(tip) > 0.99, "tooltip não fica apagado pelo fade (alpha %.2f)" % _effective_alpha(tip))
		check(tip.get_parent() == shop._joker_modal.get_parent() and tip.z_index > shop._joker_modal.z_index,
			"tooltip desenhado acima do modal")
		multi_btn.mouse_exited.emit()
		check(not tip.visible, "tooltip some ao sair do chip")

		# Status sem teto (HP nível 6 → 7): não pode virar "MAX".
		hp_btn.mouse_entered.emit()
		for i in 4:
			await process_frame
		var htxt: String = shop._augment_tooltip_label.text
		check(tip.visible, "tooltip do hp aparece")
		check(not htxt.contains("MAX"), "hp (sem teto) não aparece como MAX")
		check(htxt.contains("→ ★ 7"), "hp mostra nível 7")
		hp_btn.mouse_exited.emit()

	# Fechar o modal devolve o tooltip pro Root do shop (tooltips das cartas).
	shop._close_joker_modal_and_emit()
	await process_frame
	check(tip == null or tip.get_parent() == shop.root_panel, "tooltip volta pro Root ao fechar o modal")

	quit(1 if failures > 0 else 0)
