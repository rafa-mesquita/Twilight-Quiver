class_name DevBuildTab
extends VBoxContainer

# Aba "Build" do painel de dev: busca, chips de categoria e lista de tudo
# (status, upgrades, aliados, estruturas) com pips de nivel clicaveis.
# Toda a UI e montada em codigo. O painel so reage aos sinais.

signal level_requested(id: String, level: int)
signal fire_trail_requested(variant: String)
signal reset_requested()
signal search_focus_changed(focused: bool)

const FONT_PATH := "res://font/Silver.ttf"
const COL_BORDER := Color("#5b4f8a")
const COL_ACTIVE := Color("#7a5cd6")
const COL_GOLD := Color("#d9a441")
const COL_ROW := Color("#221e33")
const COL_MUTED := Color("#9a93b8")
const COL_PIP_EMPTY := Color("#3a3354")
const FIRE_ID := "fire_arrow"

var search: LineEdit

var _levels: Dictionary = {}
var _locks: Dictionary = {}
var _fire_variant: String = "player_first"
var _icon_fn: Callable = Callable()
var _filter: String = ""
var _query: String = ""
var _chip_group := ButtonGroup.new()
var _chips: Dictionary = {}
var _list: VBoxContainer
var _footer_label: Label
var _rows: Dictionary = {}
var _visible: Array[String] = []


# Linha: HBox com filhos diretos de nome estavel (Pip1..N, Minus, Plus, TrailToggle)
# e fundo desenhado por _draw (assim get_node("Pip2") funciona direto na linha).
class _Row extends HBoxContainer:
	var bg: StyleBoxFlat

	func _draw() -> void:
		if bg != null:
			draw_style_box(bg, Rect2(Vector2.ZERO, size))


func _init() -> void:
	name = "DevBuildTab"
	add_theme_constant_override("separation", 6)
	var th := Theme.new()
	var f: Font = load(FONT_PATH)
	if f != null:
		th.default_font = f
	th.default_font_size = 18
	theme = th
	_build()


func _build() -> void:
	search = LineEdit.new()
	search.name = "Search"
	search.placeholder_text = tr("DEV_SEARCH_PLACEHOLDER")
	search.clear_button_enabled = true
	search.text_changed.connect(set_query)
	search.focus_entered.connect(func(): search_focus_changed.emit(true))
	search.focus_exited.connect(func(): search_focus_changed.emit(false))
	search.text_submitted.connect(func(_t): search.release_focus())
	search.gui_input.connect(_on_search_input)
	add_child(search)

	var chips := HFlowContainer.new()
	chips.name = "Chips"
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	add_child(chips)
	_add_chip(chips, "", tr("DEV_FILTER_ALL"))
	for g in DevCatalog.groups():
		_add_chip(chips, String(g["id"]), tr(String(g["label_key"])))
	_chips[""].button_pressed = true

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_list)

	var foot := HBoxContainer.new()
	foot.name = "Footer"
	add_child(foot)
	_footer_label = Label.new()
	_footer_label.name = "Summary"
	_footer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_label.add_theme_color_override("font_color", COL_MUTED)
	foot.add_child(_footer_label)
	var reset := Button.new()
	reset.name = "ResetButton"
	reset.text = tr("DEV_RESET_BUILD")
	reset.focus_mode = Control.FOCUS_NONE
	_style_button(reset, COL_ROW)
	reset.pressed.connect(func(): reset_requested.emit())
	foot.add_child(reset)


func _add_chip(parent: Control, group_id: String, text: String) -> void:
	var b := Button.new()
	b.name = "Chip_" + (group_id if group_id != "" else "all")
	b.text = text
	b.toggle_mode = true
	b.button_group = _chip_group
	b.focus_mode = Control.FOCUS_NONE
	_style_button(b, COL_ROW, COL_ACTIVE)
	b.pressed.connect(func(): set_filter(group_id))
	parent.add_child(b)
	_chips[group_id] = b


func _style_button(b: Button, normal: Color, pressed: Color = Color.TRANSPARENT) -> void:
	b.add_theme_stylebox_override("normal", _box(normal, COL_BORDER, 1))
	b.add_theme_stylebox_override("hover", _box(normal.lightened(0.15), COL_ACTIVE, 1))
	var p: Color = pressed if pressed.a > 0.0 else normal.lightened(0.1)
	b.add_theme_stylebox_override("pressed", _box(p, COL_ACTIVE, 1))
	b.add_theme_stylebox_override("hover_pressed", _box(p.lightened(0.1), COL_ACTIVE, 1))
	b.add_theme_stylebox_override("focus", _box(normal, COL_BORDER, 1))


func _box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _on_search_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE or ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			search.release_focus()
			search.accept_event()


# ---------------------------------------------------------------- API

func refresh(levels: Dictionary, locks: Dictionary, fire_variant: String, icon_fn: Callable) -> void:
	_levels = levels
	_locks = locks
	_fire_variant = fire_variant
	_icon_fn = icon_fn
	_rebuild()


func set_filter(group_id: String) -> void:
	_filter = group_id
	if _chips.has(group_id):
		# Setar por codigo nao emite 'pressed' (so 'toggled'); desmarca o resto do grupo.
		_chips[group_id].button_pressed = true
	_rebuild()


func set_query(q: String) -> void:
	_query = q
	if search != null and search.text != q:
		search.text = q
	_rebuild()


func visible_ids() -> Array[String]:
	return _visible.duplicate()


func row(id: String) -> Control:
	return _rows.get(id, null)


# ---------------------------------------------------------------- build

func _rebuild() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows.clear()
	_visible.clear()
	for g in DevCatalog.groups():
		if _filter != "" and String(g["id"]) != _filter:
			continue
		var ids: Array[String] = []
		for id in g["ids"]:
			if DevCatalog.matches(tr(DevCatalog.title_key(String(id))), _query):
				ids.append(String(id))
		if ids.is_empty():
			continue
		_list.add_child(_make_header(g))
		for id in ids:
			var r := _make_row(id)
			_list.add_child(r)
			_rows[id] = r
			_visible.append(id)
	_update_footer()


func _make_header(g: Dictionary) -> Label:
	var l := Label.new()
	l.name = "Header_" + String(g["id"])
	var t: String = tr(String(g["label_key"]))
	if g["exclusive_hint"]:
		t += " · " + tr("DEV_ONE_PER_RUN")
	l.text = t
	l.add_theme_color_override("font_color", COL_MUTED)
	l.add_theme_font_size_override("font_size", 16)
	return l


func _lock_text(id: String) -> String:
	if not _locks.has(id):
		return ""
	var lk: Dictionary = _locks[id]
	match String(lk.get("type", "")):
		"exclusive":
			return tr("DEV_LOCK_EXCLUSIVE") % tr(DevCatalog.title_key(String(lk.get("owner", ""))))
		"pet_cap":
			return tr("DEV_LOCK_PET_CAP") % int(lk.get("cap", 0))
	return ""


func _make_row(id: String) -> Control:
	var kind: String = DevCatalog.kind(id)
	var cur: int = int(_levels.get(id, 0))
	var maxl: int = DevCatalog.max_level(id)
	var r := _Row.new()
	r.name = "Row_" + id
	r.bg = _box(COL_ROW, Color.TRANSPARENT, 0)
	r.add_theme_constant_override("separation", 6)
	r.custom_minimum_size = Vector2(0, 30)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var locked: bool = _locks.has(id)
	if locked:
		r.modulate.a = 0.45

	var pad := Control.new()
	pad.name = "Pad"
	pad.custom_minimum_size = Vector2(4, 0)
	r.add_child(pad)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(24, 24)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _icon_fn.is_valid():
		var tex = _icon_fn.call(id, maxi(cur, 1))
		if tex is Texture2D:
			icon.texture = tex
	r.add_child(icon)

	var lbl := Label.new()
	lbl.name = "Name"
	lbl.text = ("🔒 " if locked else "") + tr(DevCatalog.title_key(id))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.clip_text = true
	lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	var tip: String = tr(DevCatalog.title_key(id))
	if locked:
		tip += "\n" + _lock_text(id)
	else:
		var target: int = maxi(cur + 1, 1)
		if maxl > 0:
			target = mini(target, maxl)
		tip += "\n" + tr(DevCatalog.desc_key(id, target))
	lbl.tooltip_text = tip
	r.add_child(lbl)

	if id == FIRE_ID and cur >= 2 and cur <= 3:
		var tg := Button.new()
		tg.name = "TrailToggle"
		tg.text = tr("DEV_FIRE_TRAIL") + " " + (tr("DEV_FIRE_TRAIL_ARROW") if _fire_variant == "arrow_first" else tr("DEV_FIRE_TRAIL_PLAYER"))
		tg.focus_mode = Control.FOCUS_NONE
		_style_button(tg, COL_ROW)
		var nxt: String = "player_first" if _fire_variant == "arrow_first" else "arrow_first"
		tg.pressed.connect(func(): fire_trail_requested.emit(nxt))
		r.add_child(tg)

	if maxl == 0:
		_add_stepper(r, id, cur, _lock_text(id) if locked else "")
	else:
		for n in range(1, maxl + 1):
			r.add_child(_make_pip(id, n, cur, kind == "structure", _lock_text(id) if locked else ""))
	var tail := Control.new()
	tail.name = "Tail"
	tail.custom_minimum_size = Vector2(4, 0)
	r.add_child(tail)
	return r


func _make_pip(id: String, n: int, cur: int, is_struct: bool, lock_tip: String = "") -> Button:
	var b := Button.new()
	b.name = "Pip%d" % n
	b.custom_minimum_size = Vector2(22, 22)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	var filled: bool = n <= cur
	var col: Color = COL_GOLD if filled else COL_PIP_EMPTY
	b.add_theme_stylebox_override("normal", _box(col, COL_BORDER, 1))
	b.add_theme_stylebox_override("hover", _box(col.lightened(0.2), COL_ACTIVE, 1))
	b.add_theme_stylebox_override("pressed", _box(col, COL_ACTIVE, 1))
	b.add_theme_stylebox_override("focus", _box(col, COL_BORDER, 1))
	b.text = ""
	if is_struct and n <= cur:
		# Estrutura nao baixa de nivel: pip <= atual nao emite nada.
		if n < cur:
			b.tooltip_text = tr("DEV_STRUCT_NO_DOWN")
	elif is_struct:
		b.pressed.connect(func(): level_requested.emit(id, n))
	else:
		b.pressed.connect(func(): level_requested.emit(id, DevCatalog.click_target(cur, n)))
		if n <= cur:
			b.tooltip_text = tr("DEV_LEVEL_DOWN_HINT")
	if lock_tip != "":
		b.tooltip_text = lock_tip
	return b


func _add_stepper(r: Control, id: String, cur: int, lock_tip: String = "") -> void:
	var minus := Button.new()
	minus.name = "Minus"
	minus.text = "-"
	minus.custom_minimum_size = Vector2(22, 22)
	minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minus.focus_mode = Control.FOCUS_NONE
	minus.disabled = cur <= 0
	_style_button(minus, COL_ROW)
	minus.pressed.connect(func(): level_requested.emit(id, cur - 1))
	minus.tooltip_text = lock_tip if lock_tip != "" else tr("DEV_LEVEL_DOWN_HINT")
	r.add_child(minus)
	var val := Label.new()
	val.name = "Value"
	val.text = str(cur)
	val.custom_minimum_size = Vector2(26, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if cur > 0:
		val.add_theme_color_override("font_color", COL_GOLD)
	r.add_child(val)
	var plus := Button.new()
	plus.name = "Plus"
	plus.text = "+"
	plus.custom_minimum_size = Vector2(22, 22)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.focus_mode = Control.FOCUS_NONE
	_style_button(plus, COL_ROW)
	plus.pressed.connect(func(): level_requested.emit(id, cur + 1))
	if lock_tip != "":
		plus.tooltip_text = lock_tip
	r.add_child(plus)


func _update_footer() -> void:
	var parts: Array[String] = []
	var all_ids: Array[String] = DevCatalog.upgrade_ids()
	for e in StructureCatalog.ENTRIES:
		all_ids.append(String(e["id"]))
	for id in all_ids:
		var lv: int = int(_levels.get(id, 0))
		if lv > 0:
			parts.append("%s %d" % [tr(DevCatalog.title_key(id)), lv])
	var summary: String = " · ".join(parts) if not parts.is_empty() else tr("DEV_BUILD_EMPTY")
	_footer_label.text = summary + " · " + tr("DEV_Z_HINT")
