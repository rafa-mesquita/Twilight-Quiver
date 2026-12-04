class_name CounterFeathers
extends Control

# Penas/garras à esquerda do hexágono do contador de mobs, animadas (opção "C —
# viva", escolhida pelo Rafa em 2026-12-03; prévia em _dev/ferramentas-ui/previa_penas.gd).
# Os pixels das penas saem da moldura (extract) e são redesenhados aqui, em
# coordenadas 1× do HudFrame (filho dele, escalado 3× junto):
#  - balanço leve: as linhas deslizam 1px como ao vento, cada grupo no seu ritmo
#  - brilho: de tempos em tempos um brilho corre do hexágono até a ponta
#  - abate (flare): as penas abrem pra fora e ficam lilás por um instante

const SHAFT := ["ffffff", "dfc5e5"]  # haste da flecha fica na moldura
const C_LIGHT := Color("a5a4ca")
const C_MID := Color("3c3b5c")
const C_DARK := Color("171b35")
const GLINT := Color("eeeaff")
const LILAC := Color("c9a6ff")
const SWAY_AMP: float = 0.6
const FLARE_DECAY: float = 3.5

# [retângulo, âncora (onde a pena nasce), fase]
const GROUPS := [
	[Rect2i(12, 12, 10, 13), Vector2(17, 25), 0.0],   # garra de cima
	[Rect2i(0, 14, 12, 33), Vector2(12, 36), 1.3],    # penas da esquerda
	[Rect2i(0, 47, 15, 18), Vector2(15, 62), 2.6],    # espinhos de baixo
]

var pieces: Array = []  # [x, y, Color, grupo]
var keep_roots_attached: bool = false:
	set(value):
		keep_roots_attached = value
		queue_redraw()
var _t: float = 0.0
var _flare: float = 0.0
var _opening: float = 0.0


## Separa as penas da moldura (quadro 0 do hud.png, 45×145).
## Retorna {"base": Image sem as penas, "pieces": Array}.
static func extract(frame: Image) -> Dictionary:
	var base := frame.duplicate() as Image
	var out: Array = []
	for gi in GROUPS.size():
		var r: Rect2i = GROUPS[gi][0]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c := frame.get_pixel(x, y)
				if c.a < 0.1 or c.to_html(false) in SHAFT:
					continue
				if x >= 12 and y >= 25 and y <= 46:
					continue  # hexágono
				if base.get_pixel(x, y).a < 0.1:
					continue  # já é de outro grupo
				out.append([x, y, c, gi])
				base.set_pixel(x, y, Color(0, 0, 0, 0))
	return {"base": base, "pieces": out}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(45, 145)


## Abate: as penas abrem e ficam lilás.
func flare() -> void:
	_flare = 1.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_flare = maxf(_flare - delta * FLARE_DECAY, 0.0)
	_opening = move_toward(_opening, _flare, delta * 12.0)
	queue_redraw()


func _attached_offset(x: float, y: float, anchor: Vector2, sway: float) -> float:
	var across := smoothstep(2.0, 9.0, absf(x - anchor.x))
	var along := smoothstep(2.0, 8.0, absf(y - anchor.y))
	var flare := _opening * minf(Vector2(x, y).distance_to(anchor) / 22.0, 1.0) * 1.4
	return (sway - flare) * across * along


func _draw() -> void:
	for p in pieces:
		var g: Array = GROUPS[p[3]]
		var anchor: Vector2 = g[1]
		var ph: float = g[2]
		var x: int = p[0]
		var y: int = p[1]
		var c: Color = p[2]
		var dist: float = Vector2(x, y).distance_to(anchor)
		var dy: float = absf(y - anchor.y)
		var sway := SWAY_AMP * sin(_t * 2.2 - float(y) * 0.35 + ph) * clampf(dy / 10.0, 0.0, 1.0) * 1.3
		var band: float = fmod(_t + ph * 0.3, 2.6) * 16.0
		if absf(dist - band) < 1.6:
			if c.is_equal_approx(C_LIGHT):
				c = GLINT
			elif c.is_equal_approx(C_MID):
				c = C_LIGHT
			elif c.is_equal_approx(C_DARK):
				c = C_MID
		if _flare > 0.0 and not c.is_equal_approx(C_DARK):
			c = c.lerp(LILAC, _flare * 0.6)
		if keep_roots_attached:
			# Pixels vizinhos compartilham a mesma borda durante o balanço.
			var left := float(x) + _attached_offset(float(x), float(y), anchor, sway)
			var right := float(x + 1) + _attached_offset(float(x + 1), float(y), anchor, sway)
			draw_rect(Rect2(left, y, right - left, 1), c)
		else:
			var dx: int = roundi(sway) - roundi(_flare * minf(dist / 22.0, 1.0) * 1.4)
			draw_rect(Rect2(x + dx, y, 1, 1), c)
