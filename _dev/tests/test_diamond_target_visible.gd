extends SceneTree

# Diamante de Eulária: o upgrade sorteado fica visível sem tooltip —
# - selo (mini carta do upgrade) no slot do item na HUD, que acompanha troca/nível;
# - mesmo selo no chip do item na loja;
# - toast "UPGRADE DO DIAMANTE" com o nome do upgrade no início da run.
#
# Equipa o diamante no settings.cfg real (InventoryItems usa user://settings.cfg
# fixo), então faz backup EM DISCO antes e restaura no fim — inclusive se travar.

const CFG: String = "user://settings.cfg"
const BAK: String = "user://settings.cfg.test-diamond-visible.bak"

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = false

var failures: int = 0
var _had_cfg: bool = false


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _backup() -> void:
	_had_cfg = FileAccess.file_exists(CFG)
	if _had_cfg:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(CFG), ProjectSettings.globalize_path(BAK))


func _restore() -> void:
	if _had_cfg:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(BAK), ProjectSettings.globalize_path(CFG))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))
	elif FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))


func _badge_tex(badge: Node) -> AtlasTexture:
	if badge == null:
		return null
	for c in badge.get_children():
		if c is TextureRect:
			return (c as TextureRect).texture as AtlasTexture
	return null


func _initialize() -> void:
	_backup()
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		_restore()
		quit(1))
	InventoryItems.set_equipped(["diamante_primeira_classe"])

	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := FakeWM.new()
	wm.add_to_group("wave_manager")
	world.add_child(wm)
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame
	await process_frame

	var dia: String = p.get_diamond_upgrade_id()
	check(dia != "", "diamante sorteou um upgrade (%s)" % dia)

	# --- Selo na HUD ---
	var slot: Control = hud._diamond_item_slot
	check(slot != null, "HUD guardou o slot do diamante")
	var badge: Node = slot.get_node_or_null("DiamondBadge") if slot != null else null
	check(badge != null, "slot do diamante tem o selo")
	var expected: AtlasTexture = hud._get_upgrade_icon_atlas(dia, 1)
	var got: AtlasTexture = _badge_tex(badge)
	check(got != null and expected != null and got.atlas == expected.atlas and got.region == expected.region,
		"selo mostra a carta do upgrade sorteado")

	# Troca (dev) atualiza o selo.
	p.dev_set_diamond_upgrade("dash")
	await process_frame
	badge = slot.get_node_or_null("DiamondBadge")
	got = _badge_tex(badge)
	expected = hud._get_upgrade_icon_atlas("dash", 1)
	check(got != null and got.atlas == expected.atlas and got.region == expected.region, "selo acompanha a troca do diamante")
	check(slot.get_children().filter(func(c): return c.name == "DiamondBadge").size() == 1, "só um selo no slot")

	# Comprar níveis atualiza a arte do selo pro nível atual.
	p.dev_set_diamond_upgrade("perfuracao")
	p.apply_upgrade("perfuracao")
	p.apply_upgrade("perfuracao")
	await process_frame
	got = _badge_tex(slot.get_node_or_null("DiamondBadge"))
	expected = hud._get_upgrade_icon_atlas("perfuracao", 2)
	check(got != null and got.region == expected.region, "selo usa a arte do nível atual (L2)")

	# --- Selo na loja ---
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	world.add_child(shop)
	await process_frame
	var chip: Control = shop._build_item_chip("diamante_primeira_classe", hud)
	var shop_badge: Node = null
	for c in chip.get_children():
		if c.name == "DiamondBadge":
			shop_badge = c
	check(shop_badge != null, "chip do diamante na loja tem o selo")
	var other_chip: Control = shop._build_item_chip("no_limite", hud)
	var other_has: bool = false
	for c in other_chip.get_children():
		if c.name == "DiamondBadge":
			other_has = true
	check(not other_has, "outros itens não ganham selo")
	chip.free()
	other_chip.free()

	# --- Toast no início da run (2s de delay) ---
	await create_timer(2.6).timeout
	var toast: Node = hud._item_unlock_toast
	check(toast._title_label.text == tr("HUD_DIAMOND_START_TITLE"), "toast com título do diamante (%s)" % toast._title_label.text)
	check(toast._name_label.text == tr(hud._upgrade_name_key(dia)), "toast com o nome do upgrade sorteado (%s)" % toast._name_label.text)
	check(tr("HUD_DIAMOND_START_TITLE") != "HUD_DIAMOND_START_TITLE", "key traduzida")

	_restore()
	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
