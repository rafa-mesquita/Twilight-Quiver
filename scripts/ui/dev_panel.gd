extends CanvasLayer

# Painel de dev (F1 esconde/mostra): 5 abas — Build / Inimigos / Waves / Mundo /
# Avancado. A logica de jogo fica em DevActions; o catalogo/regras em DevCatalog;
# a aba Build em DevBuildTab. Aqui so a casca, as abas simples e o fluxo de nivel.

const _Shop = preload("res://scripts/ui/wave_shop.gd")

const FONT_PATH := "res://font/Silver.ttf"
const COL_BG := Color("#12101cF2")
const COL_BORDER := Color("#5b4f8a")
const COL_ACTIVE := Color("#7a5cd6")
const COL_GOLD := Color("#d9a441")
const COL_ROW := Color("#221e33")
const COL_MUTED := Color("#9a93b8")
const TAB_KEYS: Array[String] = ["DEV_TAB_BUILD", "DEV_TAB_ENEMIES", "DEV_TAB_WAVES", "DEV_TAB_WORLD", "DEV_TAB_ADVANCED"]
const WORLD_TAB := 3
const SHOP_SCENE := "res://scenes/ui/wave_shop.tscn"

# IDs de todos os upgrades trackados pelo player.get_upgrade_count — espelhado em
# test_dev_catalog.gd, hud.gd e skin_loadout.gd (manter igual).
const _ALL_UPGRADE_IDS: Array[String] = [
	"hp", "armor", "damage", "perfuracao", "spectral_arrow", "attack_speed", "multi_arrow",
	"double_arrows", "arrow_rain", "chain_lightning", "move_speed", "life_steal",
	"fire_arrow", "curse_arrow", "ice_arrow", "stone_arrow", "tide_arrow", "claudio_druida", "leno", "tilisko",
	"capivara_joe", "ting", "arbusto", "mini_mago", "gold_magnet",
	"dash", "esquivando", "fenda", "adrenalina", "ricochet_arrow", "graviton", "repulsor", "boomerang",
	"tiger_claws", "critical_chance",
]

# Estado que sobrevive ao reload da run (a cena e recarregada ao trocar a build).
static var active_tab: int = 0
static var ignore_rules: bool = false
static var fire_trail_variant: String = ""
static var pet_order: Array[String] = []

var reload_fn: Callable
var levels_fn: Callable

var panel: PanelContainer
var tabs: TabBar
var build_tab: DevBuildTab
var pages: Array[Control] = []
var toggle_btn: Button

# Ultima compra aplicada — Z re-aplica (cur+1) pra agilizar testes.
var _last_upgrade_id: String = ""
var _paused_by_search: bool = false
var _refresh_queued: bool = false
var _shop_nodes: int = 0
var _restore_visible: bool = false
var _enemy_qty: int = 1
var _wave_spin: SpinBox
var _calendar_label: Label
var _diamond_btn: Button
var _diamond_idx: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not reload_fn.is_valid():
		reload_fn = func(snap: Dictionary) -> void: DevActions.reload_with(get_tree(), snap)
	if not levels_fn.is_valid():
		levels_fn = func() -> Dictionary: return DevActions.levels(get_tree())
	_build_ui()
	_refresh()
	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	_connect_player()
	# Aplica o snapshot pendente (troca de build / "Renascer") quando o player
	# aparecer na nova cena; depois reaplica o rastro do fogo e atualiza a lista.
	await DevActions.apply_pending_snapshot(get_tree())
	_connect_player()
	_post_respawn_fire_trail(get_tree().get_first_node_in_group("player"))
	_refresh()


func _exit_tree() -> void:
	if get_tree() != null:
		if get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.disconnect(_on_node_added)
		if get_tree().node_removed.is_connected(_on_node_removed):
			get_tree().node_removed.disconnect(_on_node_removed)
	# Nunca deixa o jogo pausado por causa da busca se o painel sumir.
	if _paused_by_search and get_tree() != null:
		get_tree().paused = false
	_paused_by_search = false


# ---------------- Loja / upgrades externos ----------------

# I4: qualquer apply_upgrade (loja, Roleta, presente) atualiza a aba Build.
func _connect_player() -> void:
	var p: Node = get_tree().get_first_node_in_group("player")
	if p != null and p.has_signal("upgrade_applied") and not p.is_connected("upgrade_applied", _on_upgrade_applied):
		p.connect("upgrade_applied", _on_upgrade_applied)


func _on_upgrade_applied(_id: String, _lvl: int) -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_do_deferred_refresh.call_deferred()


func _do_deferred_refresh() -> void:
	_refresh_queued = false
	if is_inside_tree():
		_refresh()


# I3: o painel (layer 100) cobre a loja (layer 50): some enquanto ela existir.
func _on_node_added(n: Node) -> void:
	if n.scene_file_path == SHOP_SCENE:
		_shop_nodes += 1
		if _shop_nodes == 1 and panel != null:
			_restore_visible = panel.visible
			_hide_for_shop()
	elif n.is_in_group("player"):
		_connect_player()


func _on_node_removed(n: Node) -> void:
	if n.scene_file_path == SHOP_SCENE and _shop_nodes > 0:
		_shop_nodes -= 1
		if _shop_nodes == 0 and panel != null:
			var show: bool = _restore_visible
			_restore_visible = false
			_set_panel_visible(show)


func _hide_for_shop() -> void:
	if build_tab != null and build_tab.search.has_focus():
		build_tab.search.release_focus()
	panel.visible = false
	toggle_btn.visible = false


# ---------------- API usada pelos testes / fluxo de nivel ----------------

func pet_cap() -> int:
	return _Shop.MAX_DISTINCT_PETS + InventoryItems.equipped_pet_slot_bonus()


func _z_enabled() -> bool:
	return _last_upgrade_id != "" and not (build_tab != null and build_tab.search.has_focus())


func _post_respawn_fire_trail(player: Node) -> void:
	if player == null or fire_trail_variant == "":
		return
	if not player.has_method("get_upgrade_count"):
		return
	if int(player.get_upgrade_count("fire_arrow")) in [2, 3]:
		player.fire_trail_variant = fire_trail_variant


func request_level(id: String, level: int) -> void:
	var levels: Dictionary = levels_fn.call()
	var cur: int = int(levels.get(id, 0))
	var kind: String = DevCatalog.kind(id)
	# Estruturas nao baixam de nivel (a aba Build ja nao emite isso).
	if kind == "structure" and level < cur:
		return
	var locked: bool = not ignore_rules and not DevCatalog.lock_reason(id, levels, pet_cap()).is_empty()
	if locked or level < cur:
		_reconcile_pet_order(levels)
		pet_order.erase(id)
		if kind == "ally" and level > 0:
			pet_order.append(id)
		# Com "Ignorar regras" nada e bloqueado: cap enorme pra nao expulsar aliado.
		var cap: int = 999 if ignore_rules else pet_cap()
		reload_fn.call(DevCatalog.swap_snapshot(levels, id, level, not ignore_rules, cap, pet_order))
		# O reload já tirou este painel da árvore (get_tree() null): não atualiza
		# mais nada aqui — no build exportado isso fechava o jogo.
		return
	elif level > cur:
		DevActions.apply_up_to(get_tree(), id, level)
		if kind == "ally" and cur == 0:
			pet_order.append(id)
		_last_upgrade_id = id
	_refresh()


# Alinha pet_order com os aliados realmente possuidos: tira os que sumiram e poe
# na frente (ordem do grupo) os possuidos que o painel nao viu entrar.
func _reconcile_pet_order(levels: Dictionary) -> void:
	var kept: Array[String] = []
	for a in pet_order:
		if int(levels.get(a, 0)) > 0 and not kept.has(a):
			kept.append(a)
	var front: Array[String] = []
	for a in DevCatalog.ally_ids():
		if int(levels.get(a, 0)) > 0 and not kept.has(a):
			front.append(String(a))
	pet_order.assign(front + kept)


func _levels_without_structures() -> Dictionary:
	var out: Dictionary = {}
	var lv: Dictionary = levels_fn.call()
	for k in lv:
		if DevCatalog.kind(String(k)) != "structure":
			out[k] = lv[k]
	return out


func _refresh() -> void:
	# Fora da árvore (cena sendo recarregada) get_tree() é null.
	if build_tab == null or not is_inside_tree():
		return
	var levels: Dictionary = levels_fn.call()
	var locks: Dictionary = {}
	if not ignore_rules:
		var ids: Array = DevCatalog.upgrade_ids()
		for g in DevCatalog.groups():
			if g["id"] == "structures":
				ids = ids + g["ids"]
		for id in ids:
			var r: Dictionary = DevCatalog.lock_reason(String(id), levels, pet_cap())
			if not r.is_empty():
				locks[id] = r
	# O valor real do player vence; o static so serve de fallback (pos-reload).
	var pl: Node = get_tree().get_first_node_in_group("player")
	var fv: String = ""
	if pl != null and "fire_trail_variant" in pl:
		fv = String(pl.fire_trail_variant)
	if fv == "":
		fv = fire_trail_variant if fire_trail_variant != "" else "player_first"
	build_tab.refresh(levels, locks, fv, _icon_fn())
	_disable_focus_on_all_buttons(build_tab)
	if _calendar_label != null:
		_calendar_label.text = DevActions.calendar_text(get_tree())


func _icon_fn() -> Callable:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("_get_upgrade_icon_atlas"):
		return Callable(hud, "_get_upgrade_icon_atlas")
	return func(_id, _lvl): return null


# ---------------- UI ----------------

func _build_ui() -> void:
	var font: Font = load(FONT_PATH)
	var th := Theme.new()
	if font != null:
		th.default_font = font
	th.default_font_size = 20

	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.theme = th
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.set_anchor(SIDE_LEFT, 1.0)
	panel.set_anchor(SIDE_RIGHT, 1.0)
	panel.set_anchor(SIDE_TOP, 0.0)
	panel.set_anchor(SIDE_BOTTOM, 1.0)
	panel.offset_left = -700.0
	panel.offset_right = -100.0
	panel.offset_top = 64.0
	panel.offset_bottom = -32.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", _box(COL_BG, COL_BORDER, 2, 6))
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	# Cabecalho.
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = tr("DEV_TITLE")
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", COL_GOLD)
	head.add_child(title)
	var hint := Label.new()
	hint.text = tr("DEV_HIDE_HINT")
	hint.add_theme_color_override("font_color", COL_MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(hint)
	var close := _button("✕")
	close.pressed.connect(func() -> void: _set_panel_visible(false))
	head.add_child(close)

	# Abas.
	tabs = TabBar.new()
	tabs.name = "Tabs"
	tabs.tab_alignment = TabBar.ALIGNMENT_LEFT
	tabs.add_theme_stylebox_override("tab_selected", _box(COL_ACTIVE, COL_BORDER, 1, 4))
	tabs.add_theme_stylebox_override("tab_unselected", _box(COL_ROW, COL_BORDER, 1, 4))
	tabs.add_theme_stylebox_override("tab_hovered", _box(COL_ROW.lightened(0.15), COL_ACTIVE, 1, 4))
	tabs.add_theme_color_override("font_selected_color", Color.WHITE)
	tabs.add_theme_color_override("font_unselected_color", COL_MUTED)
	tabs.add_theme_color_override("font_hovered_color", Color.WHITE)
	for k in TAB_KEYS:
		tabs.add_tab(tr(k))
	vb.add_child(tabs)

	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(holder)

	build_tab = DevBuildTab.new()
	build_tab.level_requested.connect(request_level)
	build_tab.fire_trail_requested.connect(_on_fire_trail_requested)
	build_tab.reset_requested.connect(func() -> void: reload_fn.call({}))
	build_tab.search_focus_changed.connect(_on_search_focus_changed)
	pages.clear()
	pages.append(build_tab)
	pages.append(_make_enemies_page())
	pages.append(_make_waves_page())
	pages.append(_make_world_page())
	pages.append(_make_advanced_page())
	for pg in pages:
		holder.add_child(pg)
		pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	tabs.tab_changed.connect(_show_page)

	# Botao que reabre o painel quando escondido (mesmo canto do antigo MainToggle).
	toggle_btn = _button(tr("DEV_TITLE"))
	toggle_btn.name = "MainToggle"
	toggle_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	toggle_btn.set_anchor(SIDE_LEFT, 1.0)
	toggle_btn.set_anchor(SIDE_RIGHT, 1.0)
	toggle_btn.set_anchor(SIDE_TOP, 1.0)
	toggle_btn.set_anchor(SIDE_BOTTOM, 1.0)
	toggle_btn.offset_left = -400.0
	toggle_btn.offset_right = -16.0
	toggle_btn.offset_top = -56.0
	toggle_btn.offset_bottom = -8.0
	toggle_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toggle_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if font != null:
		toggle_btn.add_theme_font_override("font", font)
	toggle_btn.visible = false
	toggle_btn.pressed.connect(func() -> void: _set_panel_visible(true))
	add_child(toggle_btn)

	# Botoes nao capturam foco — senao Espaco/Enter re-aciona o ultimo clicado
	# (ex: aperta espaco pra dashar e o botao re-aplica o upgrade).
	_disable_focus_on_all_buttons(self)
	active_tab = clampi(active_tab, 0, TAB_KEYS.size() - 1)
	tabs.current_tab = active_tab
	_show_page(active_tab)


func _show_page(i: int) -> void:
	active_tab = i
	for n in pages.size():
		pages[n].visible = (n == i)
	if i == WORLD_TAB and _calendar_label != null:
		_calendar_label.text = DevActions.calendar_text(get_tree())


func _set_panel_visible(on: bool) -> void:
	if _shop_nodes > 0:
		# Loja aberta: so memoriza o estado pedido; aplica quando ela sair.
		_restore_visible = on
		return
	panel.visible = on
	toggle_btn.visible = not on
	if not on and build_tab != null and build_tab.search.has_focus():
		build_tab.search.release_focus()
	if on:
		_refresh()


func _on_fire_trail_requested(variant: String) -> void:
	fire_trail_variant = variant
	DevActions.set_fire_trail(get_tree(), variant)
	_refresh()


# Digitar na busca nao pode deixar o jogo andando: pausa enquanto ha foco, mas so
# despausa se foi o painel quem pausou.
func _on_search_focus_changed(focused: bool) -> void:
	if focused:
		if not get_tree().paused:
			get_tree().paused = true
			_paused_by_search = true
	elif _paused_by_search:
		get_tree().paused = false
		_paused_by_search = false


func _make_page(page_name: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = page_name
	v.add_theme_constant_override("separation", 8)
	return v


func _section_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", COL_GOLD)
	return l


func _make_enemies_page() -> Control:
	var v := _make_page("EnemiesPage")
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	v.add_child(qrow)
	var ql := Label.new()
	ql.text = tr("DEV_QTY")
	qrow.add_child(ql)
	var group := ButtonGroup.new()
	for q in [1, 5, 10]:
		var b := _button(str(q))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = (q == 1)
		b.pressed.connect(func() -> void: _enemy_qty = q)
		qrow.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for e in DevCatalog.ENEMIES:
		var t: String = String(e["type"])
		var b := _button(tr(String(e["label_key"])))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: DevActions.spawn_enemies(get_tree(), t, _enemy_qty))
		grid.add_child(b)
	var clear := _button(tr("DEV_CLEAR_ENEMIES"))
	clear.pressed.connect(func() -> void: DevActions.clear_enemies(get_tree()))
	v.add_child(clear)
	return v


func _make_waves_page() -> Control:
	var v := _make_page("WavesPage")
	v.add_child(_section_label(tr("DEV_GO_TO_WAVE")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	_wave_spin = SpinBox.new()
	_wave_spin.min_value = 1
	_wave_spin.max_value = 99
	_wave_spin.value = 1
	row.add_child(_wave_spin)
	var go := _button(tr("DEV_GO"))
	go.pressed.connect(func() -> void: DevActions.start_wave(get_tree(), int(_wave_spin.value)))
	row.add_child(go)
	v.add_child(_section_label(tr("DEV_SHORTCUTS")))
	var sc := HFlowContainer.new()
	sc.add_theme_constant_override("h_separation", 6)
	sc.add_theme_constant_override("v_separation", 6)
	v.add_child(sc)
	var w1 := _button(tr("DEV_WAVE_1"))
	w1.pressed.connect(func() -> void: DevActions.start_wave(get_tree(), 1))
	sc.add_child(w1)
	for n in [7, 14, 21]:
		var b := _button(tr("DEV_BOSS_N") % n)
		b.pressed.connect(func() -> void: DevActions.start_wave(get_tree(), n))
		sc.add_child(b)
	var fin := _button(tr("DEV_FINISH_WAVE"))
	fin.pressed.connect(func() -> void: DevActions.finish_wave(get_tree()))
	v.add_child(fin)
	return v


func _make_world_page() -> Control:
	var v := _make_page("WorldPage")
	var tg := HBoxContainer.new()
	tg.add_theme_constant_override("separation", 6)
	v.add_child(tg)
	var god := _toggle(tr("DEV_GODMODE"), GameState.dev_godmode)
	god.toggled.connect(func(on: bool) -> void: DevActions.set_godmode(on))
	tg.add_child(god)
	var clk := _toggle(tr("DEV_CLOCK_100"), GameState.dev_clock_always_drop)
	clk.toggled.connect(func(on: bool) -> void: DevActions.set_clock_always(on))
	tg.add_child(clk)
	var dsk := _toggle(tr("DEV_DUSKROSE_BUFFED_100"), GameState.dev_duskrose_buffed_always)
	dsk.toggled.connect(func(on: bool) -> void: DevActions.set_duskrose_buffed_always(on))
	tg.add_child(dsk)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 6)
	v.add_child(pr)
	var gold := _button(tr("DEV_ADD_GOLD"))
	gold.pressed.connect(func() -> void: DevActions.add_gold(get_tree()))
	pr.add_child(gold)
	var heal := _button(tr("DEV_HEAL"))
	heal.pressed.connect(func() -> void: DevActions.heal(get_tree()))
	pr.add_child(heal)

	v.add_child(_section_label(tr("DEV_SHOP")))
	var shop := HFlowContainer.new()
	shop.add_theme_constant_override("h_separation", 6)
	shop.add_theme_constant_override("v_separation", 6)
	v.add_child(shop)
	var shop_defs: Array = [
		["DEV_SHOP_OPEN", func() -> void: DevActions.open_shop(get_tree())],
		["DEV_SHOP_JOKER", func() -> void: DevActions.open_shop_joker(get_tree())],
		["DEV_SHOP_ROULETTE", func() -> void: DevActions.open_shop_roulette(get_tree())],
		["DEV_SHOP_STRUCTURES", func() -> void: DevActions.open_shop(get_tree(), true)],
		["DEV_SHOP_FREE_STRUCT", func() -> void: DevActions.open_free_gift_shop(get_tree())],
	]
	for d in shop_defs:
		var b := _button(tr(String(d[0])))
		b.pressed.connect(d[1])
		shop.add_child(b)

	v.add_child(_section_label(tr("DEV_TIME_OF_DAY")))
	var day := HFlowContainer.new()
	day.add_theme_constant_override("h_separation", 6)
	v.add_child(day)
	for d in [["DEV_DAY_AFTERNOON", 1], ["DEV_DAY_SUNSET", 7], ["DEV_DAY_DUSK", 14]]:
		var w: int = int(d[1])
		var b := _button(tr(String(d[0])))
		b.pressed.connect(func() -> void: DevActions.set_day(get_tree(), w))
		day.add_child(b)

	_calendar_label = Label.new()
	_calendar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_calendar_label.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(_calendar_label)
	return v


func _make_advanced_page() -> Control:
	var v := _make_page("AdvancedPage")
	var ign := _toggle(tr("DEV_IGNORE_RULES"), ignore_rules)
	ign.toggled.connect(func(on: bool) -> void:
		ignore_rules = on
		_refresh()
	)
	v.add_child(ign)
	var resp := _button(tr("DEV_RESPAWN"))
	resp.pressed.connect(func() -> void: reload_fn.call(_levels_without_structures()))
	v.add_child(resp)
	var party := _toggle(tr("DEV_PARTY"), BirthdayEvent.dev_force_active)
	party.toggled.connect(func(on: bool) -> void: DevActions.set_party(get_tree(), on))
	v.add_child(party)
	var flush := _button(tr("DEV_FLUSH_TELEMETRY"))
	flush.pressed.connect(func() -> void: DevActions.flush_telemetry(get_tree()))
	v.add_child(flush)
	var eq := _button(tr("DEV_EQUIP_DIAMOND"))
	eq.pressed.connect(func() -> void: DevActions.equip_diamond(get_tree()))
	v.add_child(eq)
	_diamond_btn = _button(tr("DEV_DIAMOND_TARGET") % "—")
	_diamond_btn.pressed.connect(func() -> void:
		var id: String = DevActions.cycle_diamond(get_tree(), _diamond_idx + 1)
		if id != "":
			_diamond_idx += 1
			_diamond_btn.text = tr("DEV_DIAMOND_TARGET") % id
	)
	v.add_child(_diamond_btn)
	var menu := _button(tr("DEV_BACK_TO_MENU"))
	menu.pressed.connect(func() -> void: DevActions.back_to_menu(get_tree()))
	v.add_child(menu)
	return v


# ---------------- Input ----------------

# Clique esquerdo fora da busca tira o foco dela (a Godot nao faz isso com botoes
# FOCUS_NONE / espaco vazio) — senao o jogo fica pausado e WASD digita na busca.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if build_tab != null and build_tab.search.has_focus():
			if not build_tab.search.get_global_rect().has_point(event.position):
				build_tab.search.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_F1:
		_set_panel_visible(not panel.visible)
		get_viewport().set_input_as_handled()
	elif key == KEY_Z and _z_enabled():
		_repeat_last()
		get_viewport().set_input_as_handled()


# Z (no dev mode) = re-aplica a ultima compra com +1 nivel. max_level 0 = sem teto
# (status). Devolve o nivel pedido, ou 0 se nao fez nada.
func _repeat_last() -> int:
	var next: int = int(levels_fn.call().get(_last_upgrade_id, 0)) + 1
	var mx: int = DevCatalog.max_level(_last_upgrade_id)
	if mx > 0 and next > mx:
		return 0
	request_level(_last_upgrade_id, next)
	return next


func _disable_focus_on_all_buttons(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_NONE
	for child in node.get_children():
		_disable_focus_on_all_buttons(child)


# ---------------- Estilo ----------------

func _box(bg: Color, border: Color, bw: int, radius: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _box(COL_ROW, COL_BORDER, 1))
	b.add_theme_stylebox_override("hover", _box(COL_ROW.lightened(0.15), COL_ACTIVE, 1))
	b.add_theme_stylebox_override("pressed", _box(COL_ACTIVE, COL_ACTIVE, 1))
	b.add_theme_stylebox_override("hover_pressed", _box(COL_ACTIVE.lightened(0.1), COL_ACTIVE, 1))
	b.add_theme_stylebox_override("disabled", _box(COL_ROW.darkened(0.2), COL_BORDER, 1))
	return b


func _toggle(text: String, on: bool) -> Button:
	var b := _button(text)
	b.toggle_mode = true
	b.button_pressed = on
	return b
