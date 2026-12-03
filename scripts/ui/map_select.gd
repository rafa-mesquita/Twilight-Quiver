extends Control

# Tela de escolha de mapa — aberta pelo "Iniciar Jogo" do menu principal.
# Cada mapa vira um card montado em código a partir de MAPS:
# - liberado: Button com imagem, nome, bosses (coloridos se já derrotados,
#   silhueta se não) e os recordes locais (wave máxima + tempo até a 21).
#   Clicar inicia a partida.
# - travado: PanelContainer (não é Button: sem clique, sem hover, sem SFX) com a
#   imagem-teaser, cadeado e "EM BREVE".
# Os recordes são os stats globais do SkinLoadout — hoje só existe um mapa, então
# eles são do Duskhollow. Quando o mapa 2 existir, os stats passam a ser por mapa.

const _MAIN_MENU_PATH: String = "res://scenes/ui/main_menu.tscn"
const _GAME_PATH: String = "res://scenes/main.tscn"
const _FONT: FontFile = preload("res://font/Silver.ttf")
const _LOCK_PATH: String = "res://assets/Hud/maps/lock.png"

const _CARD_SIZE: Vector2 = Vector2(620, 612)
const _IMAGE_SIZE: Vector2 = Vector2(572, 358)
const _BOSS_ICON_SIZE: Vector2 = Vector2(84, 84)

const _COL_TEXT: Color = Color(0.95, 0.85, 1, 1)
const _COL_TEXT_DIM: Color = Color(0.75, 0.7, 0.85, 1)
const _COL_VALUE: Color = Color(1, 0.88, 0.55, 1)
const _COL_LOCKED_TITLE: Color = Color(0.55, 0.48, 0.65, 1)
const _COL_LOCKED_TEXT: Color = Color(0.5, 0.45, 0.6, 1)
const _COL_BOSS_SILHOUETTE: Color = Color(0.2, 0.15, 0.27, 1)

const MAPS: Array = [
	{
		"id": "duskhollow",
		"name_key": "MENU_MAP_DUSKHOLLOW",
		"image": "res://assets/Hud/maps/duskhollow.png",
		"unlocked": true,
		"bosses": [
			{
				"id": "mage_monkey",
				"name_key": "MENU_MAP_BOSS_MAGE_MONKEY",
				"scene": "res://scenes/enemies/mage_monkey.tscn",
			},
			{
				"id": "duskrose",
				"name_key": "MENU_MAP_BOSS_DUSKROSE",
				"scene": "res://scenes/enemies/duskrose.tscn",
			},
		],
	},
	{
		"id": "runevault",
		"name_key": "MENU_MAP_RUNEVAULT",
		"image": "res://assets/Hud/maps/runevault_teaser.png",
		"unlocked": false,
		"bosses": [],
	},
]

@onready var cards_box: HBoxContainer = $Center/VBox/Cards
@onready var back_button: Button = $Center/VBox/BackButton


static func format_time(msec: int) -> String:
	if msec <= 0:
		return "—"
	var total_sec: int = msec / 1000
	return "%d:%02d" % [total_sec / 60, total_sec % 60]


# SpriteFrames do AnimatedSprite2D da cena do boss, lido do SceneState (sem
# instanciar: nada de _ready/IA rodando no menu). Fica em sincronia com o idle
# que o Rafa anima na cena do boss. null se a cena não tiver AnimatedSprite2D.
static func boss_sprite_frames(scene_path: String) -> SpriteFrames:
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		return null
	var st: SceneState = ps.get_state()
	for i in st.get_node_count():
		if st.get_node_type(i) != &"AnimatedSprite2D":
			continue
		for p in st.get_node_property_count(i):
			if st.get_node_property_name(i, p) == &"sprite_frames":
				return st.get_node_property_value(i, p) as SpriteFrames
	return null


static func get_map(id: String) -> Dictionary:
	for m in MAPS:
		if m.get("id", "") == id:
			return m
	return {}


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	var first_button: Button = null
	for m in MAPS:
		var card: Control = _build_card(m)
		cards_box.add_child(card)
		if first_button == null and card is Button:
			first_button = card
	if first_button != null:
		first_button.grab_focus()
	else:
		back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# not echo: segurar ESC não pode vazar repetição pro main menu (que fecha o jogo no ESC).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_back_pressed()


# ───────────────────────── cards ─────────────────────────

func _build_card(m: Dictionary) -> Control:
	var unlocked: bool = bool(m.get("unlocked", false))
	var card: Control
	if unlocked:
		var btn := Button.new()
		btn.add_theme_stylebox_override("normal", _style(Color(0.13, 0.1, 0.18), Color(0.45, 0.32, 0.6)))
		btn.add_theme_stylebox_override("hover", _style(Color(0.22, 0.15, 0.32), Color(0.85, 0.6, 1)))
		btn.add_theme_stylebox_override("pressed", _style(Color(0.08, 0.05, 0.12), Color(0.95, 0.75, 1)))
		btn.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color(1, 0.85, 1)))
		btn.pressed.connect(_on_map_pressed.bind(String(m.get("id", ""))))
		card = btn
	else:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.07, 0.12), Color(0.28, 0.22, 0.36)))
		card = panel
	card.name = "Card_" + String(m.get("id", ""))
	card.custom_minimum_size = _CARD_SIZE

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	card.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	vbox.add_child(_build_image(m, unlocked))

	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 12)
	title_row.custom_minimum_size = Vector2(0, _BOSS_ICON_SIZE.y)
	var title := _label(tr(String(m.get("name_key", ""))), 52, _COL_TEXT if unlocked else _COL_LOCKED_TITLE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(title)
	for b in m.get("bosses", []):
		title_row.add_child(_build_boss_icon(b))
	vbox.add_child(title_row)

	if unlocked:
		var best_wave: int = SkinLoadout.get_stat(SkinLoadout.STAT_MAX_WAVE)
		var best_time: int = SkinLoadout.get_stat(SkinLoadout.STAT_BEST_TIME_W21)
		vbox.add_child(_stat_row(tr("MENU_MAP_BEST_WAVE"), str(best_wave)))
		vbox.add_child(_stat_row(tr("MENU_MAP_BEST_TIME21"), format_time(best_time)))
	else:
		vbox.add_child(_label(tr("MENU_MAP_COMING_SOON_DESC"), 32, _COL_LOCKED_TEXT))
	return card


func _build_image(m: Dictionary, unlocked: bool) -> Control:
	var frame := Control.new()
	frame.custom_minimum_size = _IMAGE_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	var img := TextureRect.new()
	img.texture = load(String(m.get("image", ""))) as Texture2D
	img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_child(img)
	if not unlocked:
		var lock := TextureRect.new()
		lock.texture = load(_LOCK_PATH) as Texture2D
		lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.size = Vector2(72, 78)  # 12x13 em 6x
		lock.position = Vector2((_IMAGE_SIZE.x - lock.size.x) * 0.5, 150)
		frame.add_child(lock)
		var soon := _label(tr("MENU_MAP_COMING_SOON"), 64, Color(0.9, 0.8, 1), HORIZONTAL_ALIGNMENT_CENTER)
		soon.position = Vector2(0, 282)
		soon.size = Vector2(_IMAGE_SIZE.x, 70)
		frame.add_child(soon)
	return frame


func _build_boss_icon(b: Dictionary) -> Control:
	var killed: bool = SkinLoadout.has_killed_boss(String(b.get("id", "")))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = _BOSS_ICON_SIZE
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.06, 0.11), Color(0.85, 0.6, 1) if killed else Color(0.3, 0.24, 0.38)))
	# PASS: mostra o tooltip e deixa o clique subir pro card.
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.tooltip_text = "%s — %s" % [tr(String(b.get("name_key", ""))), tr("MENU_MAP_BOSS_DEFEATED" if killed else "MENU_MAP_BOSS_UNDEFEATED")]
	var tex := TextureRect.new()
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(tex)
	var frames: Array[ImageTexture] = _boss_idle_frames(b, killed)
	if frames.is_empty():
		return panel
	tex.texture = frames[0]
	# Derrotado = idle animado em loop; não derrotado = silhueta parada (frame 0).
	if killed and frames.size() > 1:
		var sf: SpriteFrames = boss_sprite_frames(String(b.get("scene", "")))
		var fps: float = sf.get_animation_speed(&"idle") if sf != null else 5.0
		var timer := Timer.new()
		timer.wait_time = 1.0 / maxf(fps, 0.1)
		timer.autostart = true
		var idx: Array[int] = [0]
		timer.timeout.connect(func() -> void:
			idx[0] = (idx[0] + 1) % frames.size()
			tex.texture = frames[idx[0]]
		)
		tex.add_child(timer)
	return panel


# Frames do idle do boss, todos recortados no MESMO retângulo (união do conteúdo
# de todos os frames) pra não "pular" de posição na animação. Não derrotado =
# só o frame 0, em silhueta.
func _boss_idle_frames(b: Dictionary, killed: bool) -> Array[ImageTexture]:
	var out: Array[ImageTexture] = []
	var sf: SpriteFrames = boss_sprite_frames(String(b.get("scene", "")))
	if sf == null or not sf.has_animation(&"idle"):
		return out
	var count: int = sf.get_frame_count(&"idle") if killed else mini(1, sf.get_frame_count(&"idle"))
	var images: Array[Image] = []
	var union := Rect2i()
	for i in count:
		var ft: Texture2D = sf.get_frame_texture(&"idle", i)
		if ft == null:
			continue
		var img: Image = ft.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			union = used if images.is_empty() else union.merge(used)
		images.append(img)
	for img in images:
		var cropped: Image = img.get_region(union) if union.size.x > 0 else img
		if not killed:
			for y in cropped.get_height():
				for x in cropped.get_width():
					var c: Color = cropped.get_pixel(x, y)
					if c.a > 0.0:
						cropped.set_pixel(x, y, Color(_COL_BOSS_SILHOUETTE, c.a))
		out.append(ImageTexture.create_from_image(cropped))
	return out


func _stat_row(label_text: String, value_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(label_text, 34, _COL_TEXT_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(_label(value_text, 34, _COL_VALUE))
	return row


func _label(text: String, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	# Texto já traduzido via tr(); não re-traduzir (ex: nomes próprios).
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.add_theme_font_override("font", _FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(4)
	s.border_color = border
	s.corner_detail = 1
	return s


# ───────────────────────── ações ─────────────────────────

func _on_map_pressed(map_id: String) -> void:
	# Por enquanto só o Duskhollow é jogável — é o main.tscn de sempre.
	if map_id != "duskhollow":
		return
	# Run normal: limpa dev mode E as trapaças do DevPanel (vida infinita etc).
	GameState.reset()
	get_tree().change_scene_to_file(_GAME_PATH)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(_MAIN_MENU_PATH)
