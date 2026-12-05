extends Control

# Loja de Pétalas (loja meta, fora do jogo). Gasta o PetalBank persistente em
# skins e itens equipáveis. O visual acompanha o Inventário.

const _FONT_PATH: String = "res://font/Silver.ttf"
const _PETAL_ICON: Texture2D = preload("res://assets/Hud/petals.png")
const _PLAYER_SHADOW := preload("res://scenes/player/player_shadow.tscn")
const _KIT_LAYER_ORDER: Array[StringName] = [
	&"bow_back", &"body", &"legs", &"quiver", &"shirt", &"alfaja", &"cape", &"hair"
]
const _IDLE_REGION: Rect2 = Rect2(0, 0, 32, 32)

# Catálogo: cat ("skins"|"itens"), kind ("skin"|"item"), id, price, desc (key opcional).
const CATALOG: Array[Dictionary] = [
	{"cat": "skins", "kind": "skin", "id": "World_Cup", "price": 350, "desc": "LOJA_DESC_WORLD_CUP"},
	{"cat": "skins", "kind": "skin", "id": "Maid", "price": 350, "desc": "LOJA_DESC_MAID"},
	{"cat": "skins", "kind": "part", "id": "Red_Hair", "slot": "hair", "price": 150, "name_key": "LOJA_NAME_RED_HAIR", "desc": "LOJA_DESC_RED_HAIR"},
	{"cat": "itens", "kind": "item", "id": "midnight_dagger", "price": 600},
	{"cat": "itens", "kind": "item", "id": "golden_bow", "price": 600},
	{"cat": "itens", "kind": "item", "id": "cajado_crepusculo", "price": 350},
	{"cat": "itens", "kind": "item", "id": "sanguinario", "price": 400},
	{"cat": "itens", "kind": "item", "id": "chamado_da_matilha", "price": 200},
	{"cat": "itens", "kind": "item", "id": "primavera_eterna", "price": 50},
	{"cat": "itens", "kind": "item", "id": "diamante_primeira_classe", "price": 350},
]
const CATEGORIES: Array[Dictionary] = [
	{"key": "skins", "label": "LOJA_CAT_SKINS"},
	{"key": "itens", "label": "LOJA_CAT_ITEMS"},
]
# Mesmo som de compra da loja in-game (wave_shop).
const BUY_SOUND: AudioStream = preload("res://audios/effects/buy_1.mp3")

const _BACKGROUND := Color("0f0d1a")
const _FRAME := Color("17161c")
const _PANEL := Color("171123")
const _TAB_BACKGROUND := Color("1c1a21")
const _TAB_ACTIVE := Color("27222d")
const _CARD_BACKGROUND := Color("241a38")
const _CARD_HOVER := Color("302345")
const _CARD_SELECTED := Color("473366")
const _BORDER := Color("60467e")
const _BUTTON_BORDER := Color("8463a5")
const _ACCENT := Color("ffdf79")
const _MUTED := Color("c8b9d5")
const _TEXT := Color("f3e5fb")
const _PETAL_COLOR := Color("ffacd8")
const _OWNED := Color("bce8c4")
const _KIND_LABELS := {
	"skin": "LOJA_KIND_SKIN",
	"part": "LOJA_KIND_PART",
	"item": "LOJA_KIND_ITEM",
}

var _font: Font
var _category: String = "skins"
var _selected: Dictionary = {}
var _parts_cache: Dictionary = {}  # id -> parts (cache do scan, evita re-varredura)

var _bank_label: Label = null
var _cat_box: HBoxContainer = null
var _grid: GridContainer = null
var _preview_slot: CenterContainer
var _detail_kind: Label
var _detail_name: Label
var _detail_desc: Label
var _detail_scroll: ScrollContainer
var _buy_button: Button
var _buy_price_row: HBoxContainer
var _buy_price_label: Label
var _balance_hint: Label
var _confirm_modal: Control = null


func _ready() -> void:
	_font = load(_FONT_PATH)
	_build_ui()
	_set_category("skins")


# ---------- Construção da tela ----------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = _BACKGROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1440, 820)
	frame.add_theme_stylebox_override("panel", _sb(_FRAME))
	center.add_child(frame)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	_pad(frame, 28).add_child(layout)
	_build_header(layout)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)
	_build_detail(body)
	_build_catalog(body)

	var footer := CenterContainer.new()
	layout.add_child(footer)
	var back := _shop_button(tr("COMMON_BACK"), _TEXT, 30)
	back.custom_minimum_size = Vector2(280, 54)
	back.pressed.connect(_on_back_pressed)
	footer.add_child(back)
	_refresh_bank()


func _build_header(layout: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 68
	layout.add_child(top)

	var spacer := Control.new()
	spacer.custom_minimum_size.x = 156
	top.add_child(spacer)
	var title := _mk_label(tr("LOJA_TITLE"), 56, _TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)

	_bank_label = _mk_label("", 36, _PETAL_COLOR)
	var bank := _petal_row(_bank_label, 32, true)
	bank.custom_minimum_size.x = 156
	bank.alignment = BoxContainer.ALIGNMENT_END
	top.add_child(bank)


func _build_detail(body: HBoxContainer) -> void:
	var detail := VBoxContainer.new()
	detail.custom_minimum_size.x = 380
	detail.add_theme_constant_override("separation", 14)
	body.add_child(detail)

	var art := PanelContainer.new()
	art.custom_minimum_size.y = 208
	art.add_theme_stylebox_override("panel", _sb(_PANEL, _BORDER))
	detail.add_child(art)
	_preview_slot = CenterContainer.new()
	_preview_slot.name = "ProductPreview"
	art.add_child(_preview_slot)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _sb(_PANEL, _BORDER))
	detail.add_child(panel)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 8)
	_pad(panel, 18).add_child(details)

	# O texto ocupa o espaço acima do rodapé, com rolagem se uma tradução for longa.
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(_detail_scroll)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 6)
	_detail_scroll.add_child(copy)
	_detail_kind = _mk_label("", 25, _ACCENT)
	_detail_name = _mk_label("", 38, _TEXT)
	_detail_desc = _mk_label("", 27, _TEXT)
	_detail_desc.add_theme_constant_override("line_spacing", -4)
	for label in [_detail_kind, _detail_name, _detail_desc]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(label)

	_buy_button = _shop_button("", _PETAL_COLOR, 32)
	_buy_button.name = "BuyButton"
	_buy_button.custom_minimum_size.y = 56
	_buy_button.pressed.connect(func() -> void: _on_buy_pressed(_selected))
	details.add_child(_buy_button)
	_buy_price_label = _mk_label("", 32, _PETAL_COLOR)
	_buy_price_row = _petal_row(_buy_price_label, 24)
	_buy_button.add_child(_buy_price_row)
	_buy_price_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_balance_hint = _mk_label("", 23, _PETAL_COLOR)
	_balance_hint.name = "BalanceHint"
	_balance_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_balance_hint.custom_minimum_size.y = 30
	details.add_child(_balance_hint)


func _build_catalog(body: HBoxContainer) -> void:
	var catalog := VBoxContainer.new()
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog.add_theme_constant_override("separation", 14)
	body.add_child(catalog)

	_cat_box = HBoxContainer.new()
	_cat_box.add_theme_constant_override("separation", 8)
	catalog.add_child(_cat_box)
	for category in CATEGORIES:
		var tab := _shop_button(tr(String(category["label"])), _MUTED, 32)
		tab.custom_minimum_size.y = 52
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.set_meta("cat_key", String(category["key"]))
		tab.pressed.connect(_set_category.bind(String(category["key"])))
		_cat_box.add_child(tab)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalog.add_child(scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)


# ---------- Categoria / grid ----------

func _set_category(key: String) -> void:
	_category = key
	_grid.columns = 2 if key == "skins" else 4
	for child in _cat_box.get_children():
		var tab := child as Button
		var active: bool = tab.get_meta("cat_key") == key
		tab.add_theme_color_override("font_color", _ACCENT if active else _MUTED)
		var style := _sb(_TAB_ACTIVE if active else _TAB_BACKGROUND)
		style.border_width_bottom = 2 if active else 0
		style.border_color = _ACCENT
		tab.add_theme_stylebox_override("normal", style)
		tab.add_theme_stylebox_override("pressed", style)
		tab.add_theme_stylebox_override("hover", style if active else _sb(_CARD_HOVER))
	var items := _catalog_for(key)
	_select(items[0] if not items.is_empty() else {})


func _catalog_for(key: String) -> Array:
	var out: Array = []
	for entry in CATALOG:
		if String(entry["cat"]) == key:
			out.append(entry)
	out.sort_custom(func(a, b): return int(a.get("price", 0)) < int(b.get("price", 0)))
	return out


func _rebuild_grid() -> void:
	_clear_children(_grid)
	for entry in _catalog_for(_category):
		_grid.add_child(_make_grid_card(entry))


func _make_grid_card(entry: Dictionary) -> Control:
	var is_selected: bool = _selected.get("id", "") == entry["id"]
	var is_skin: bool = _category == "skins"
	var owned := _is_owned(entry)
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 296 if is_skin else 232
	var border := _ACCENT if is_selected else _BORDER
	var style := _sb(_CARD_SELECTED if is_selected else _CARD_BACKGROUND, border, 3 if is_selected else 2)
	card.add_theme_stylebox_override("normal", style)
	card.add_theme_stylebox_override("pressed", style)
	card.add_theme_stylebox_override("hover", style if is_selected else _sb(_CARD_HOVER, border))
	card.pressed.connect(_select.bind(entry))

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := _pad(card, 12)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(content)

	var thumb := _make_thumb(entry, 166.0 if is_skin else 104.0)
	thumb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(thumb)
	var label := _mk_label(_display_name(entry), 29 if is_skin else 26, _TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(label)

	if owned:
		var status := _mk_label(tr("LOJA_OWNED"), 25, _OWNED)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(status)
	else:
		var price := _mk_label(str(int(entry["price"])), 26, _PETAL_COLOR)
		content.add_child(_petal_row(price, 20))
	return card


# ---------- Seleção / painel de detalhe ----------

func _select(entry: Dictionary) -> void:
	_selected = entry
	_rebuild_grid()
	_refresh_detail()


func _refresh_detail() -> void:
	_clear_children(_preview_slot)
	_detail_kind.text = ""
	_detail_name.text = ""
	_detail_desc.text = ""
	_detail_scroll.scroll_vertical = 0
	_balance_hint.text = ""
	_buy_price_row.hide()
	_buy_button.accessibility_name = ""
	if _selected.is_empty():
		_buy_button.text = tr("LOJA_BUY")
		_buy_button.disabled = true
		return

	var entry := _selected
	var price: int = int(entry["price"])
	var owned := _is_owned(entry)
	var missing := maxi(0, price - PetalBank.get_total())
	_preview_slot.add_child(_make_thumb(entry, 180.0))
	var kind: String = String(entry["kind"])
	_detail_kind.text = tr(String(_KIND_LABELS.get(kind, "")))
	_detail_name.text = _display_name(entry)
	_detail_desc.text = _description(entry)

	_buy_button.disabled = owned or missing > 0
	if owned:
		_buy_button.text = tr("LOJA_OWNED")
	elif missing > 0:
		_buy_button.text = tr("LOJA_INSUFFICIENT")
		_balance_hint.text = tr("LOJA_MISSING_PETAL") if missing == 1 else tr("LOJA_MISSING_PETALS") % missing
	else:
		_buy_button.text = ""
		_buy_price_label.text = tr("LOJA_BUY_PRICE") % price
		_buy_button.accessibility_name = _buy_price_label.text
		_buy_price_row.show()


# ---------- Thumbnails ----------

func _make_thumb(entry: Dictionary, box: float) -> Control:
	if String(entry["kind"]) == "item":
		return _make_item_thumb(String(entry["id"]), box)
	return _thumb_from_parts(_parts_for(entry), box)


# Parts pro thumbnail de skin/peca, cacheadas por id (o scan eh caro).
func _parts_for(entry: Dictionary) -> Dictionary:
	var id: String = String(entry["id"])
	if _parts_cache.has(id):
		return _parts_cache[id]
	var parts: Dictionary
	if String(entry["kind"]) == "part":
		parts = SkinLoadout.get_parts_by_skin_name("Default").duplicate()
		var sp: SkinPart = SkinLoadout.find_part(StringName(String(entry["slot"])), id)
		if sp != null:
			parts[StringName(String(entry["slot"]))] = sp
	else:
		parts = SkinLoadout.kit_preview_parts(id)
	_parts_cache[id] = parts
	return parts


func _thumb_from_parts(parts: Dictionary, box: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(box, box)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow: Node2D = _PLAYER_SHADOW.instantiate()
	var scale_factor := box / _IDLE_REGION.size.y
	shadow.scale = Vector2.ONE * scale_factor
	shadow.position = Vector2(box * 0.5, box - 4.0 * scale_factor)
	holder.add_child(shadow)
	for slot in _KIT_LAYER_ORDER:
		var tex: Texture2D
		if slot == &"bow_back":
			var bp: SkinPart = parts.get(&"bow")
			tex = bp.texture_back if bp != null else null
		else:
			var pp: SkinPart = parts.get(slot)
			tex = pp.texture if pp != null else null
		if tex == null:
			continue
		var layer := TextureRect.new()
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = _IDLE_REGION
		layer.texture = atlas
		holder.add_child(layer)
	return holder


func _make_item_thumb(id: String, box: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(box, box)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TextureRect.new()
	t.texture = load(InventoryItems.get_icon_path(id)) as Texture2D
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(t)
	return holder


# ---------- Dados ----------

func _display_name(entry: Dictionary) -> String:
	if entry.has("name_key"):
		return tr(String(entry["name_key"]))
	if String(entry["kind"]) == "item":
		return tr(String(InventoryItems.ITEMS.get(String(entry["id"]), {}).get("name", entry["id"])))
	return SkinLoadout.skin_label(String(entry["id"])).replace("_", " ")


func _description(entry: Dictionary) -> String:
	if entry.has("desc"):
		return tr(String(entry["desc"]))
	if String(entry["kind"]) == "item":
		return tr(String(InventoryItems.ITEMS.get(String(entry["id"]), {}).get("desc", "")))
	return ""


func _is_owned(entry: Dictionary) -> bool:
	if String(entry["kind"]) == "item":
		return InventoryItems.is_purchased(String(entry["id"]))
	return SkinLoadout.is_skin_purchased(String(entry["id"]))


func _refresh_bank() -> void:
	if _bank_label != null:
		_bank_label.text = str(PetalBank.get_total())


# ---------- Compra ----------

func _on_buy_pressed(entry: Dictionary) -> void:
	if entry.is_empty() or _is_owned(entry) or PetalBank.get_total() < int(entry["price"]):
		return
	MenuAudio.play_click()
	_open_confirm(entry)


func _open_confirm(entry: Dictionary) -> void:
	if _confirm_modal != null:
		_confirm_modal.queue_free()
	var price: int = int(entry["price"])
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	_confirm_modal = overlay

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _sb(_PANEL, _BUTTON_BORDER))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 22)
	_pad(panel, 26).add_child(vb)
	var q := _mk_label(tr("LOJA_CONFIRM") % _display_name(entry), 28, _TEXT)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size = Vector2(460, 0)
	vb.add_child(q)
	vb.add_child(_petal_row(_mk_label(str(price), 28, _PETAL_COLOR), 22))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	var cancel := _shop_button(tr("COMMON_CANCEL"), _TEXT, 28)
	cancel.custom_minimum_size = Vector2(180, 56)
	cancel.pressed.connect(_close_confirm)
	row.add_child(cancel)
	var confirm := _shop_button(tr("COMMON_CONFIRM"), _ACCENT, 28)
	confirm.custom_minimum_size = Vector2(180, 56)
	confirm.pressed.connect(_confirm_purchase.bind(entry))
	row.add_child(confirm)


func _close_confirm() -> void:
	MenuAudio.play_click()
	if _confirm_modal != null:
		_confirm_modal.queue_free()
		_confirm_modal = null


func _confirm_purchase(entry: Dictionary) -> void:
	var price: int = int(entry["price"])
	if not _is_owned(entry) and PetalBank.spend(price):
		if String(entry["kind"]) == "item":
			InventoryItems.mark_purchased(String(entry["id"]))
		else:
			SkinLoadout.mark_skin_purchased(String(entry["id"]))
		_play_buy_sound()  # mesmo som da loja in-game
	if _confirm_modal != null:
		_confirm_modal.queue_free()
		_confirm_modal = null
	_refresh_bank()
	_rebuild_grid()
	_refresh_detail()


func _on_back_pressed() -> void:
	MenuAudio.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


# Som de compra (buy_1.mp3) — idêntico ao da loja in-game (wave_shop._play_buy_sound).
func _play_buy_sound() -> void:
	if BUY_SOUND == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = &"SFX"
	p.stream = BUY_SOUND
	p.volume_db = -16.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


# ---------- Helpers ----------

func _mk_label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _shop_button(text: String, color: Color, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", color)
	button.add_theme_color_override("font_pressed_color", color)
	button.add_theme_color_override("font_disabled_color", _MUTED)
	button.add_theme_stylebox_override("normal", _sb(_CARD_BACKGROUND, _BUTTON_BORDER, 3))
	button.add_theme_stylebox_override("hover", _sb(_CARD_HOVER, _BUTTON_BORDER, 3))
	button.add_theme_stylebox_override("pressed", _sb(_PANEL, _ACCENT, 3))
	button.add_theme_stylebox_override("disabled", _sb(_PANEL, _BORDER, 3))
	return button


func _petal_row(label: Label, icon_size: float, icon_first := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.texture = _PETAL_ICON
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	row.add_child(icon)
	if icon_first:
		row.move_child(icon, 0)
	return row


func _pad(parent: Control, size: int) -> MarginContainer:
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, size)
	parent.add_child(pad)
	return pad


func _clear_children(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _sb(bg: Color, border: Color = Color.TRANSPARENT, width: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width if border.a > 0.0 else 0)
	return sb
