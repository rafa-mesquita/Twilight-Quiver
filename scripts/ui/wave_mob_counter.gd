class_name WaveMobCounter
extends Control

# Contador de mobs da wave (o "termômetro" da HUD). Filho do HudFrame, que
# continua mostrando a moldura (quadro 0 = tubo vazio do hud.png); aqui só se
# desenha o sangue por cima, em coordenadas 1× do quadro (45×145) — o HudFrame
# é escalado 3× em runtime.
#  - balão: quantos mobs faltam pra wave fechar (ver WaveProgress)
#  - sangue enche conforme a wave anda, pixel a pixel, com animação suave
#  - em repouso: glóbulos claros circulando + bolhas subindo
#  - abate: superfície pisca e o número dá um pulinho
#  - invocação (número subiu): número pisca lilás e sobe um "+N"
#  - finalzinho (≤3 e nada mais pra nascer): número esquenta e pulsa
#  - wave limpa: segura cheio um instante e esvazia tudo

const FRAME_W: int = 45
const FRAME_H: int = 145
const RAID_LABEL_TOP: int = 142
const RAID_LABEL_HEIGHT: int = 20
# Interior do tubo (1×), medido do hud.png (diferença quadro 8 − quadro 0).
const TUBE_TOP: int = 73
const TUBE_BOTTOM: int = 138
const TUBE_ROWS: int = TUBE_BOTTOM - TUBE_TOP + 1
const _LOWER_TUBE_DROP: int = 10
const COL_BODY := Color("580b0b")
const COL_SHEEN := Color("6a1818")
const COL_SURFACE := Color("8e2b25")
const COL_BUBBLE := Color("9a3a32")
const COL_CELL := Color("a4463e")  # glóbulo: tom do próprio sangue, só um pouco mais claro
const COL_CELL_EDGE := Color("7a2520")
const COL_FLASH := Color("d0553f")
const COL_NUMBER := Color(0.647, 0.643, 0.792)
const COL_SUMMON := Color("c9a6ff")
const COL_LOW := Color("f0c27a")
const LOW_THRESHOLD: int = 3
const DRAIN_DELAY: float = 0.55  # segura cheio antes de esvaziar
const DRAIN_TIME: float = 1.1
const CELL_COUNT: int = 2

var remaining: int = 0
var total: int = 0
var all_spawned: bool = false
var wave_number: int = 0
var inverted_frame: bool = false:
	set(value):
		inverted_frame = value
		if _tag_label != null:
			_tag_label.visible = not value
		queue_redraw()
signal mob_killed  # número caiu (abate) — as penas do contador reagem

var horde: bool = false  # boss Gorilla: conta a leva de magos do escudo
var _drain_resume: bool = false  # ralo da leva nova: depois de esvaziar volta a encher

var number_label: Label  # balão (o WaveNumberLabel do HudFrame)
var _tag_label: Label  # "Raid N" embaixo do tubo
var _font: Font = preload("res://font/Silver.ttf")
var _shown_ratio: float = 0.0
var _flash: float = 0.0
var _t: float = 0.0
var _bubbles: Array = []  # [x, y(float), speed]
var _bubble_cd: float = 0.3
var _cells: Array = []  # [fase, altura_base 0..1, velocidade, tamanho]
var _drain_state: int = 0  # 0 normal, 1 esperando, 2 esvaziando, 3 vazio
var _drain_t: float = 0.0
var _drain_from: float = 1.0


static func build_lower_frame(source: Image) -> Image:
	var flipped := source.duplicate() as Image
	flipped.flip_y()
	var frame := Image.create_empty(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	# Aproxima o tubo do hexágono.
	var tube := Rect2i(0, 0, FRAME_W, FRAME_H - 56)
	frame.blit_rect(flipped, tube, Vector2i(0, _LOWER_TUBE_DROP))
	# Os pixels vizinhos cobrem a haste que cruza a borda do tubo no sprite original.
	var tube_edge := Rect2i(20, FRAME_H - 65, 2, 9)
	frame.blit_rect(flipped, tube_edge, Vector2i(22, tube_edge.position.y + _LOWER_TUBE_DROP))
	var badge := Rect2i(0, FRAME_H - 47, FRAME_W, 22)
	frame.blend_rect(flipped, badge, badge.position)
	return frame


func setup(p_number_label: Label) -> void:
	number_label = p_number_label
	if number_label != null:
		number_label.pivot_offset = number_label.size * 0.5


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# HUD roda em PROCESS_MODE_ALWAYS; o sangue congela junto com o jogo na pausa.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(FRAME_W, FRAME_H)
	_tag_label = _mk_label(15)
	_tag_label.position = Vector2(0, RAID_LABEL_TOP)
	_tag_label.size = Vector2(FRAME_W, RAID_LABEL_HEIGHT)
	_tag_label.modulate = Color(1, 1, 1, 0.75)
	for i in CELL_COUNT:
		_cells.append([randf() * TAU, (float(i) + 0.5) / float(CELL_COUNT), randf_range(0.6, 1.1), 1 + (i % 2)])


func _mk_label(sz: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", COL_NUMBER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 1
	add_child(l)
	return l


func set_progress(p_remaining: int, p_total: int, p_all_spawned: bool, p_wave: int, p_horde: bool = false) -> void:
	var new_wave: bool = p_wave != wave_number
	var delta: int = p_remaining - remaining
	var new_horde: bool = p_horde and horde and remaining <= 0 and p_remaining > 0
	remaining = p_remaining
	total = p_total
	all_spawned = p_all_spawned
	wave_number = p_wave
	horde = p_horde
	if number_label != null:
		number_label.text = str(remaining)
		number_label.add_theme_font_size_override("font_size", 15 if remaining < 100 else 12)
	if _tag_label != null:
		_tag_label.text = tr("HUD_RAID_INTRO") % wave_number
	if new_wave:
		# Wave nova: tubo começa vazio, sem animação de abate/invocação.
		_drain_state = 0
		_shown_ratio = _target_ratio()
		_flash = 0.0
		_bubbles.clear()
		return
	if horde:
		# Gorilla: leva morta = fica cheio (escudo caiu), sem esvaziar. Leva
		# nova = desce pelo ralo e volta a encher conforme os magos morrem.
		if new_horde and _shown_ratio > 0.05:
			_drain_state = 2
			_drain_t = 0.0
			_drain_from = _shown_ratio
			_drain_resume = true
		elif _drain_state == 1 or _drain_state == 3:
			_drain_state = 0
	elif remaining <= 0 and all_spawned:
		if _drain_state == 0:
			_drain_state = 1
			_drain_t = 0.0
	elif _drain_state != 0:
		_drain_state = 0  # (dev/edge) voltou a ter mob: volta ao normal
	if delta < 0:
		mob_killed.emit()
		_flash = 1.0
		if number_label != null:
			number_label.scale = Vector2(1.35, 1.35)
			var tw := create_tween()
			tw.tween_property(number_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif delta > 0:
		if number_label != null:
			number_label.modulate = COL_SUMMON
			var tw2 := create_tween()
			tw2.tween_property(number_label, "modulate", Color.WHITE, 0.45)
		_float_plus(delta)


func _float_plus(n: int) -> void:
	var l := _mk_label(15)
	l.text = "+%d" % n
	l.add_theme_color_override("font_color", COL_SUMMON)
	l.position = Vector2(31, number_label.position.y - 9.25 if number_label != null else 16.0)
	l.size = Vector2(16, 10)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 12.0, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)


func _target_ratio() -> float:
	if total <= 0:
		return 0.0
	return clampf(float(total - remaining) / float(total), 0.0, 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	match _drain_state:
		0:
			_shown_ratio = move_toward(_shown_ratio, _target_ratio(), delta * 0.9)
			_shown_ratio = lerpf(_shown_ratio, _target_ratio(), minf(delta * 8.0, 1.0))
		1:
			_shown_ratio = lerpf(_shown_ratio, 1.0, minf(delta * 8.0, 1.0))
			_drain_t += delta
			if _drain_t >= DRAIN_DELAY:
				_drain_state = 2
				_drain_t = 0.0
				_drain_from = _shown_ratio
		2:
			_drain_t += delta
			var k: float = clampf(_drain_t / DRAIN_TIME, 0.0, 1.0)
			_shown_ratio = _drain_from * (1.0 - k * k)  # acelera descendo (ralo)
			if k >= 1.0:
				_drain_state = 0 if _drain_resume else 3
				_drain_resume = false
				_shown_ratio = 0.0
		3:
			_shown_ratio = 0.0
	_flash = maxf(_flash - delta * 5.0, 0.0)
	if number_label != null:
		var low: bool = (all_spawned or horde) and remaining > 0 and remaining <= LOW_THRESHOLD
		if horde and remaining <= 0:
			# Escudo do Gorilla caiu: 0 dourado piscando rápido (hora de bater).
			var s0: float = 0.5 + 0.5 * sin(_t * 10.0)
			number_label.add_theme_color_override("font_color", COL_LOW.lerp(Color.WHITE, 0.35 * s0))
		elif low:
			var s: float = 0.5 + 0.5 * sin(_t * 6.0)
			number_label.add_theme_color_override("font_color", COL_NUMBER.lerp(COL_LOW, 0.55 + 0.45 * s))
		else:
			number_label.add_theme_color_override("font_color", COL_NUMBER)
	_update_bubbles(delta)
	queue_redraw()


func _fill_rows() -> int:
	return int(round(_shown_ratio * float(TUBE_ROWS)))


func _span(y: int) -> Vector2i:
	if inverted_frame:
		y = TUBE_TOP + TUBE_BOTTOM - y
	match y:
		73: return Vector2i(20, 21)
		74: return Vector2i(20, 22)
		137: return Vector2i(21, 23)
		138: return Vector2i(21, 22)
	return Vector2i(20, 24)


func _update_bubbles(delta: float) -> void:
	var rows: int = _fill_rows()
	var surface_y: int = TUBE_BOTTOM - rows + 1
	_bubble_cd -= delta
	var draining: bool = _drain_state == 2
	if _bubble_cd <= 0.0 and rows >= 5:
		# Esvaziando: borbulha mais (gorgolejo do ralo).
		_bubble_cd = randf_range(0.08, 0.16) if draining else randf_range(0.35, 0.8)
		_bubbles.append([randi_range(21, 23), float(TUBE_BOTTOM - 1), randf_range(10.0, 18.0) * (2.0 if draining else 1.0)])
	for b in _bubbles:
		b[1] -= b[2] * delta
	_bubbles = _bubbles.filter(func(b): return b[1] > float(surface_y + 1))


func _draw() -> void:
	var rows: int = _fill_rows()
	if rows <= 0:
		return
	if inverted_frame:
		# Só a moldura é espelhada. O sangue continua subindo do fundo do tubo.
		draw_set_transform(Vector2(0, FRAME_H - 1 - TUBE_BOTTOM - TUBE_TOP + _LOWER_TUBE_DROP))
	var surface_y: int = TUBE_BOTTOM - rows + 1
	# Superfície inclinada que balança devagar (a arte original tem o topo em
	# diagonal); chacoalha mais no abate e no ralo.
	var amp: float = 1.0 + _flash + (1.0 if _drain_state == 2 else 0.0)
	var tilt: float = sin(_t * (2.2 if _drain_state != 2 else 7.0)) * amp
	var surf_col: Color = COL_SURFACE.lerp(COL_FLASH, _flash)
	for x in range(20, 25):
		var off: int = int(round(tilt * float(x - 22) * 0.5))
		var top: int = surface_y if rows <= 2 else clampi(surface_y - off, TUBE_TOP, TUBE_BOTTOM)
		for y in range(top, TUBE_BOTTOM + 1):
			var sp: Vector2i = _span(y)
			if x < sp.x or x > sp.y:
				continue
			var c: Color = COL_BODY
			if y == top:
				c = surf_col
			elif x == 21:
				c = COL_SHEEN
			if y > top and y <= top + 1 and _flash > 0.0:
				c = c.lerp(COL_FLASH, _flash * 0.6)
			draw_rect(Rect2(x, y, 1, 1), c)
	# Glóbulos: circulam devagar dentro do sangue, sempre (mesmo parado).
	var depth: int = TUBE_BOTTOM - (surface_y + 2)
	if depth >= 2:
		for cell in _cells:
			var ph: float = float(cell[0]) + _t * float(cell[2])
			var base: float = float(cell[1])
			var cy: int = TUBE_BOTTOM - 1 - int(round((base * 0.85 + 0.08 * sin(ph * 0.7)) * float(depth)))
			var cx: int = 22 + int(round(sin(ph) * 1.6))
			if cy <= surface_y + 1 or cy >= TUBE_BOTTOM:
				continue
			var sp2: Vector2i = _span(cy)
			cx = clampi(cx, sp2.x, sp2.y)
			draw_rect(Rect2(cx, cy, 1, 1), COL_CELL)
			if int(cell[3]) == 2 and cy + 1 < TUBE_BOTTOM:
				draw_rect(Rect2(cx, cy + 1, 1, 1), COL_CELL_EDGE)
	for b in _bubbles:
		var by: int = int(b[1])
		if by > surface_y + 1:
			draw_rect(Rect2(int(b[0]), by, 1, 1), COL_BUBBLE)
