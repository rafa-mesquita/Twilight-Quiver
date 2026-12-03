extends SceneTree

# Prévia: indicador de borda de tela (estrutura sendo atacada / últimos inimigos)
# em pixel art. O atual é um triângulo liso que gira junto com o texto (o texto
# fica de cabeça pra baixo). Aqui o desenho é rasterizado em 1× pra qualquer
# ângulo (fica pixelado de verdade) e o texto NUNCA gira.
#   A flecha  — ponta de flecha com haste/penas + texto reto com contorno
#   B medalhão — hexágono da HUD com ícone (torre / caveira) + setinha em volta, sem texto
#   C placa   — plaquinha reta com ícone + texto curto, setinha na lateral apontando
# Rodar com janela + --write-movie (ver barra_hp).

const Z := 4
const RED := Color("e8453c")
const RED_L := Color("ff9a78")
const RED_D := Color("9a2130")
const AMB := Color("ffb43c")
const AMB_L := Color("ffe39a")
const AMB_D := Color("b8641e")
const WOOD := Color("8f563b")
const FEATH := Color("e9e3f2")
const C_LIGHT := Color("a5a4ca")
const C_MID := Color("3c3b5c")
const C_DARK := Color("171b35")

const TOWER_ICON := [
	"x.x.x",
	"xxxxx",
	".xxx.",
	".x.x.",
	".xxx.",
	".xxx.",
	"xxxxx",
]
const SKULL_ICON := [
	".xxx.",
	"xxxxx",
	"x.x.x",
	"xxxxx",
	".x.x.",
]


class Indicator extends Control:
	var mode: String = "A"
	var kind: String = "tower"  # tower | enemy
	var ang: float = 0.0
	var t: float = 0.0
	var font: Font
	var label: Label

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if kind == "tower" and mode != "B":
			label = Label.new()
			label.text = "Torre sob ataque" if mode == "A" else "Torre!"
			label.add_theme_font_override("font", font)
			label.add_theme_font_size_override("font_size", 28)
			label.add_theme_color_override("font_color", RED_L if mode == "A" else Color("fff1ea"))
			label.add_theme_color_override("font_outline_color", C_DARK)
			label.add_theme_constant_override("outline_size", 8 if mode == "A" else 0)
			get_parent().add_child.call_deferred(label)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if label and label.is_inside_tree():
			var sz := label.get_minimum_size()
			var dir := Vector2.from_angle(ang)
			var c: Vector2
			if mode == "A":
				c = position - dir * 40.0
				# texto sempre pra dentro da tela, abaixo/acima da seta
				label.position = c + Vector2(-sz.x / 2.0, 44.0 if dir.y <= 0.3 else -sz.y - 44.0)
			else:
				var plaque := _plaque_rect()
				label.position = position + (plaque.position + Vector2(13, 0)) * Z + Vector2(0, (plaque.size.y * Z - sz.y) / 2.0)

	func _cols(k: String) -> Array:
		return [RED, RED_L, RED_D] if k == "tower" else [AMB, AMB_L, AMB_D]

	func _px(x: int, y: int, c: Color) -> void:
		draw_rect(Rect2(x, y, 1, 1), c)

	# Rasteriza um polígono (coords locais apontando pra +x) girado por `a`,
	# com luz vindo de cima-esquerda: borda de cima/esquerda clara, de baixo/direita escura.
	func _raster(poly: PackedVector2Array, a: float, off: Vector2, cols: Array, r: int = 14) -> void:
		var inside := {}
		var inv := Transform2D(-a, Vector2.ZERO)
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var p: Vector2 = inv * (Vector2(x, y) + Vector2(0.5, 0.5) - off)
				if Geometry2D.is_point_in_polygon(p, poly):
					inside[Vector2i(x, y)] = true
		for k in inside.keys():
			var c: Color = cols[0]
			if not inside.has(k + Vector2i(1, 0)) or not inside.has(k + Vector2i(0, 1)):
				c = cols[2]
			elif not inside.has(k + Vector2i(-1, 0)) or not inside.has(k + Vector2i(0, -1)):
				c = cols[1]
			_px(k.x, k.y, c)

	func _line(a: Vector2, b: Vector2, c: Color) -> void:
		var n: int = int(ceil(a.distance_to(b)))
		for i in n + 1:
			var p := a.lerp(b, float(i) / maxf(n, 1)).floor()
			_px(int(p.x), int(p.y), c)

	func _icon(rows: Array, cx: int, cy: int, c: Color) -> void:
		var h: int = rows.size()
		var w: int = String(rows[0]).length()
		for y in h:
			for x in w:
				if String(rows[y])[x] == "x":
					_px(cx - w / 2 + x, cy - h / 2 + y, c)

	func _hex(cx: int, cy: int) -> void:
		for dy in range(-7, 8):
			var half: int = 8 - int(maxf(absf(dy) - 3.0, 0.0))
			for dx in range(-half, half + 1):
				var border: bool = absi(dx) >= half or absi(dy) >= 7
				var c: Color = C_DARK
				if border:
					c = C_LIGHT if (dy < 0 or dx < 0) and not (dy > 0) else C_MID
				_px(cx + dx, cy + dy, c)

	func _plaque_rect() -> Rect2:
		return Rect2(-30, -6, 34, 12)

	func _draw() -> void:
		var cols := _cols(kind)
		var dir := Vector2.from_angle(ang)
		var bob: float = (sin(t * 7.0) * 0.5 + 0.5) * 2.0
		var flash: bool = fmod(t, 1.0) < 0.12
		if flash:
			cols = [cols[1], Color.WHITE, cols[0]]
		match mode:
			"A":
				var head := PackedVector2Array([Vector2(9, 0), Vector2(-5, -8), Vector2(-1, 0), Vector2(-5, 8)])
				var off := dir * bob
				# haste e penas (atrás da ponta)
				var base := off + dir * -2.0
				_line(base, base - dir * 13.0, WOOD)
				_line(base + Vector2(-dir.y, dir.x) * 0.6, base - dir * 13.0 + Vector2(-dir.y, dir.x) * 0.6, WOOD.darkened(0.3))
				var perp := Vector2(-dir.y, dir.x)
				for k in [10.0, 12.0, 14.0]:
					var p: Vector2 = base - dir * k
					_line(p, p + perp * 2.0 - dir * 2.0, FEATH)
					_line(p, p - perp * 2.0 - dir * 2.0, FEATH)
				_raster(head, ang, off, cols)
			"B":
				_hex(0, 0)
				_icon(TOWER_ICON if kind == "tower" else SKULL_ICON, 0, 0, cols[1] if flash else cols[0])
				var chev := PackedVector2Array([Vector2(5, 0), Vector2(-3, -6), Vector2(0, 0), Vector2(-3, 6)])
				_raster(chev, ang, dir * (14.0 + bob), cols, 22)
			"C":
				var r := _plaque_rect() if kind == "tower" else Rect2(-9, -6, 13, 12)
				for y in range(int(r.position.y), int(r.end.y)):
					for x in range(int(r.position.x), int(r.end.x)):
						var edge: bool = y == int(r.position.y) or y == int(r.end.y) - 1 or x == int(r.position.x) or x == int(r.end.x) - 1
						var c: Color = C_DARK
						if edge:
							c = C_LIGHT if y == int(r.position.y) or x == int(r.position.x) else C_MID
						_px(x, y, c)
				_icon(TOWER_ICON if kind == "tower" else SKULL_ICON, int(r.position.x) + 6, 0, cols[1] if flash else cols[0])
				var chev := PackedVector2Array([Vector2(5, 0), Vector2(-3, -6), Vector2(0, 0), Vector2(-3, 6)])
				# setinha encostada na placa, do lado pra onde aponta
				var ex: float = r.end.x + 5.0 if dir.x > 0.3 else (r.position.x - 5.0 if dir.x < -0.3 else r.get_center().x)
				var ey: float = r.end.y + 5.0 if dir.y > 0.3 else (r.position.y - 5.0 if dir.y < -0.3 else 0.0)
				_raster(chev, ang, Vector2(ex, ey) + dir * bob, cols, 26)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var font: Font = load("res://font/Silver.ttf")
	var bg := ColorRect.new()
	bg.color = Color("6b5560")
	bg.size = Vector2(1920, 1080)
	root.add_child(bg)
	var names := {"A": "A — flecha + texto reto", "B": "B — medalhão com ícone (sem texto)", "C": "C — placa com ícone + texto curto"}
	var row := 0
	for m in ["A", "B", "C"]:
		var y0: float = 60 + row * 340
		var t := Label.new()
		t.text = names[m]
		t.add_theme_font_override("font", font)
		t.add_theme_font_size_override("font_size", 30)
		t.position = Vector2(30, y0)
		root.add_child(t)
		var specs := [["tower", 0.0, 380.0], ["enemy", deg_to_rad(-135.0), 860.0], ["tower", deg_to_rad(90.0), 1340.0], ["enemy", deg_to_rad(20.0), 1720.0]]
		for s in specs:
			var holder := Control.new()
			root.add_child(holder)
			var ind := Indicator.new()
			ind.mode = m
			ind.kind = s[0]
			ind.ang = s[1]
			ind.font = font
			ind.scale = Vector2(Z, Z)
			ind.position = Vector2(s[2], y0 + 170)
			ind.t = row * 0.3
			holder.add_child(ind)
			var cap := Label.new()
			cap.text = ("estrutura" if s[0] == "tower" else "último inimigo") + " " + ["→", "↖", "↓", "→"][specs.find(s)]
			cap.add_theme_font_override("font", font)
			cap.add_theme_font_size_override("font_size", 20)
			cap.modulate = Color(1, 1, 1, 0.5)
			cap.position = Vector2(s[2] - 60, y0 + 280)
			root.add_child(cap)
		row += 1
	if args.size() > 0:
		for k in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0])
		quit()
