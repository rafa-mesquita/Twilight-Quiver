class_name EdgeIndicator
extends Control

# Indicador de borda de tela em pixel art (opção "B — medalhão", escolhida pelo
# Rafa em 2026-12-03; prévia em _dev/ferramentas-ui/previa_indicador.gd):
# hexágono da HUD com um ícone do alvo e uma setinha que gira em volta.
# O nó NÃO gira: o ângulo vai em `ang` e a seta é rasterizada em 1× (escala Z),
# então continua pixelada em qualquer direção.

const Z: float = 4.0
const KIND_TOWER := "tower"
const KIND_ENEMY := "enemy"
const KIND_GORILLA := "mage_monkey"
const KIND_DUSKROSE := "duskrose"
const KIND_FROSTWISP := "frostwisp"
const KIND_STONE_CUBE := "stone_cube"

const C_LIGHT := Color("a5a4ca")
const C_MID := Color("3c3b5c")
const C_DARK := Color("171b35")
const PALETTES := {
	KIND_TOWER: [Color("ffb43c"), Color("ffe39a"), Color("b8641e")],
	KIND_ENEMY: [Color("e8453c"), Color("ff9a78"), Color("9a2130")],
	KIND_GORILLA: [BossHpArt.P_MAIN, BossHpArt.P_LIGHT, BossHpArt.P_DARK],
	KIND_DUSKROSE: [BossHpArt.R_MAIN, BossHpArt.R_LIGHT, BossHpArt.R_DARK],
	KIND_FROSTWISP: [Color("83d5fa"), Color("cef3ff"), Color("438cb8")],
	KIND_STONE_CUBE: [Color("a5a9b1"), Color("d9dde3"), Color("626672")],
}
# Retratos e ícones especiais usam mais tons que os de torre e inimigo comum.
const ICON_PALETTES := {
	KIND_GORILLA: {
		"d": BossHpArt.P_DEEP, "s": BossHpArt.P_DARK, "x": BossHpArt.P_MAIN,
		"+": BossHpArt.P_LIGHT, "*": BossHpArt.P_CHIP,
		"a": Color("dbab59"), "b": Color("966741"),
	},
	KIND_DUSKROSE: {
		"d": BossHpArt.R_DEEP, "s": BossHpArt.R_DARK, "x": BossHpArt.R_MAIN,
		"+": BossHpArt.R_LIGHT, "*": BossHpArt.R_CHIP,
		"a": Color("83a46e"), "b": Color("4c6b55"),
	},
	KIND_FROSTWISP: {
		"s": Color("359dca"), "x": Color("8bd8fa"), "+": Color("cef3ff"),
		"a": Color("f1b743"),
	},
	KIND_STONE_CUBE: {
		"d": Color("53565d"), "x": Color("93979d"), "+": Color("bfc3c8"),
	},
}
const ICONS := {
	"tower": [
		"x.x.x",
		"xxxxx",
		".xxx.",
		".x.x.",
		".xxx.",
		".xxx.",
		"xxxxx",
	],
	"enemy": [
		".xxx.",
		"xxxxx",
		"x.x.x",
		"xxxxx",
		".x.x.",
	],
	KIND_GORILLA: [
		"....sxxss....",
		"...s++xssd...",
		"..s++xxxssd..",
		".ss+xaaxssdd.",
		".sxaaabbaasd.",
		"ssxad*dd*bssd",
		"dsxddsdsddssd",
		".dsx++xxxxdd.",
		"..dsx+ssxdd..",
		"...dsxxxdd...",
		"....ddddd....",
	],
	KIND_DUSKROSE: [
		"....ss.ss....",
		"..ss++s+xsd..",
		".s+xxx++xxsd.",
		".s+xss*xxsdd.",
		".sxxsx++xsdd.",
		"..sxxssxsdd..",
		"...s++xxdd...",
		"....sxdd.....",
		"..b..a...b...",
		"..ab.aa.bb...",
		"...aaabbb....",
		".....a.......",
		".....b.......",
	],
	KIND_FROSTWISP: [
		".....+.+...",
		".....+x+...",
		"s....xxx+..",
		".ss..xxxxx.",
		"..ssxxxxxx.",
		"..ssxxxxxa.",
		"...sxxxxs..",
		"....sssss..",
		".....sa....",
	],
	KIND_STONE_CUBE: [
		"..+++++..",
		".+++++++.",
		"dd+++++xx",
		"ddxxxxxxx",
		"ddxxxxxxx",
		"ddxxxxxxx",
		"ddxxxxxxx",
		".ddxxxxx.",
		"..ddxxx..",
	],
}
const CHEVRON := [Vector2(5, 0), Vector2(-3, -6), Vector2(0, 0), Vector2(-3, 6)]
## Distância (em px de tela) do centro do medalhão até a ponta da seta — a HUD
## usa pra afastar o indicador da borda.
const REACH: float = 21.0 * Z

var kind: String = KIND_TOWER
var ang: float = 0.0:
	set(v):
		if not is_equal_approx(v, ang):
			ang = v
			_chev_cache_ang = INF
var _t: float = 0.0
var _chev_cache: Dictionary = {}
var _chev_cache_ang: float = INF


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(Z, Z)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


func _px(x: int, y: int, c: Color) -> void:
	draw_rect(Rect2(x, y, 1, 1), c)


func _hex() -> void:
	for dy in range(-7, 8):
		var half: int = 8 - int(maxf(absf(dy) - 3.0, 0.0))
		for dx in range(-half, half + 1):
			var c: Color = C_DARK
			if absi(dx) >= half or absi(dy) >= 7:
				c = C_LIGHT if dy <= 0 and (dy < 0 or dx < 0) else C_MID
			_px(dx, dy, c)


func _icon(col: Color, flash: bool) -> void:
	var rows: Array = ICONS.get(kind, ICONS[KIND_TOWER])
	var palette: Dictionary = ICON_PALETTES.get(kind, {"x": col})
	var flash_amount: float = 0.24 if flash and ICON_PALETTES.has(kind) else 0.0
	var h: int = rows.size()
	var w: int = String(rows[0]).length()
	for y in h:
		for x in w:
			var shade: String = String(rows[y])[x]
			if shade != ".":
				var ink: Color = palette[shade]
				_px(x - w / 2, y - h / 2, ink.lightened(flash_amount))


## Pixels da seta (coords locais, sem o balanço) — recalculado só quando o ângulo muda.
func _chevron_pixels() -> Dictionary:
	if _chev_cache_ang == ang:
		return _chev_cache
	_chev_cache.clear()
	var poly := PackedVector2Array(CHEVRON)
	var inv := Transform2D(-ang, Vector2.ZERO)
	var off := Vector2.from_angle(ang) * 14.0
	for y in range(-24, 25):
		for x in range(-24, 25):
			var p: Vector2 = inv * (Vector2(x, y) + Vector2(0.5, 0.5) - off)
			if Geometry2D.is_point_in_polygon(p, poly):
				_chev_cache[Vector2i(x, y)] = true
	_chev_cache_ang = ang
	return _chev_cache


func _draw() -> void:
	var cols: Array = PALETTES.get(kind, PALETTES[KIND_TOWER])
	var flash: bool = fmod(_t, 1.0) < 0.12
	if flash:
		cols = [cols[1], Color.WHITE, cols[0]]
	_hex()
	_icon(cols[0], flash)
	var bob: Vector2 = Vector2.from_angle(ang) * roundf((sin(_t * 7.0) * 0.5 + 0.5) * 2.0)
	var shift := Vector2i(int(bob.x), int(bob.y))
	var px: Dictionary = _chevron_pixels()
	for k: Vector2i in px.keys():
		# luz de cima-esquerda: borda de baixo/direita escura, de cima/esquerda clara
		var c: Color = cols[0]
		if not px.has(k + Vector2i(1, 0)) or not px.has(k + Vector2i(0, 1)):
			c = cols[2]
		elif not px.has(k + Vector2i(-1, 0)) or not px.has(k + Vector2i(0, -1)):
			c = cols[1]
		_px(k.x + shift.x, k.y + shift.y, c)
