extends SceneTree

# Cerca vertical (CercaCima / CercaCimaEnd) não pode virar risquinhos "/" soltos nem
# placa escura: o sprite dela é a cerca vista de cima, a altura do sprite é o
# COMPRIMENTO do trecho. Cada trecho contínuo ganha UMA faixa de sombra com a altura
# real de uma cerca, saindo da linha da cerca na direção da luz. A cerca horizontal
# continua com a sombra normal (cópia do sprite).

const CIMA := "res://scenes/world/props/cerca_cima.tscn"
const CIMA_END := "res://scenes/world/props/cerca_cima_end.tscn"
const CERCA := "res://scenes/world/props/cerca.tscn"

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _area(p: PackedVector2Array) -> float:
	var a: float = 0.0
	for i in p.size():
		var j: int = (i + 1) % p.size()
		a += p[i].x * p[j].y - p[j].x * p[i].y
	return a * 0.5


func _put(parent: Node, path: String, pos: Vector2) -> Node2D:
	var n: Node2D = load(path).instantiate()
	n.position = pos
	parent.add_child(n)
	return n


func _shadows_of(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is ProjectedShadow:
			out.append(c)
	return out


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	# Trecho 1 (como o cercadinho do mapa: peças sobrepostas).
	var a := _put(world, CIMA_END, Vector2(300, 139))
	var b := _put(world, CIMA, Vector2(300, 153))
	var c := _put(world, CIMA_END, Vector2(300, 193))
	# Trecho 2 (borda, peças a cada 26px) dentro de um CercaBorda.
	var borda := Node2D.new()
	borda.name = "CercaBorda"
	world.add_child(borda)
	var d := _put(borda, CIMA, Vector2(500, 100))
	var e := _put(borda, CIMA, Vector2(500, 126))
	var f := _put(borda, CIMA, Vector2(500, 152))
	# Cerca horizontal.
	var h := _put(world, CERCA, Vector2(400, 300))
	await process_frame

	var dc := DayCycle.new()
	root.add_child(dc)
	dc.setup(world)
	dc.reset_to_wave(14)
	await process_frame

	var all_v: Array = [a, b, c, d, e, f]
	var total: int = 0
	for n in all_v:
		total += _shadows_of(n).size()
	check(total == 2, "2 trechos de cerca vertical → 2 sombras (veio %d)" % total)
	check(_shadows_of(a).size() == 1 and _shadows_of(d).size() == 1, "a sombra do trecho fica na peça de cima")
	for n in all_v:
		for sh in _shadows_of(n):
			var has_copy: bool = false
			for ch in sh.get_children():
				if ch is Sprite2D:
					has_copy = true
			check(not has_copy, "%s: sombra da cerca vertical não é cópia do sprite" % n.name)

	# Faixa do trecho 1 cobre do topo da 1ª peça até o pé da última.
	var sh1: ProjectedShadow = _shadows_of(a)[0]
	var poly: PackedVector2Array = sh1.band_polygon_global()
	check(poly.size() == 4, "faixa é um quadrilátero")
	if poly.size() == 4:
		var ys: Array = []
		for p in poly:
			ys.append(p.y)
		var min_base: float = minf(poly[0].y, poly[1].y)
		var max_base: float = maxf(poly[0].y, poly[1].y)
		check(is_equal_approx(min_base, 139.0 - 41.0) and is_equal_approx(max_base, 193.0),
			"trecho 1: linha da cerca de y=98 até y=193 (veio %.1f..%.1f)" % [min_base, max_base])
		var dvec: Vector2 = poly[2] - poly[1]
		var st: Dictionary = DayCycleKeys.state_for_wave(14)
		var want_len: float = ProjectedShadow.FENCE_HEIGHT * float(st["len"])
		check(dvec.x > 0.0 and dvec.y < 0.0, "sombra vai pra cima-direita, igual às árvores (d=%s)" % dvec)
		check(is_equal_approx(dvec.length(), want_len), "comprimento = altura da cerca × len (%.1f vs %.1f)" % [dvec.length(), want_len])
		check(dvec.length() < 20.0, "faixa estreita, não uma placa (%.1f px)" % dvec.length())

	# Grade: estacas com vãos entre elas; nos vãos só as travessas fazem sombra.
	var shapes: Array = sh1.band_shapes_global()
	check(shapes.size() > 20, "sombra recortada em estacas + travessas (%d peças)" % shapes.size())
	if poly.size() == 4:
		var dv: Vector2 = poly[2] - poly[1]
		var top: float = 98.0
		var at := func(along: float, hf: float) -> Vector2:
			return Vector2(300, along) + dv * hf
		var covered := func(p: Vector2) -> bool:
			for s in shapes:
				if Geometry2D.is_point_in_polygon(p, s):
					return true
			return false
		# Estaca 2: along 105..109 → centro 107. Vão: 109..112 → centro 110.5.
		check(covered.call(at.call(top + 7.0 + 2.0, 0.5)), "meio da estaca faz sombra")
		check(not covered.call(at.call(top + 7.0 + 5.5, 0.5)), "vão entre estacas deixa a luz passar")
		check(covered.call(at.call(top + 7.0 + 5.5, 0.265)), "travessa de baixo cruza o vão")
		check(covered.call(at.call(top + 7.0 + 5.5, 0.735)), "travessa de cima cruza o vão")
		check(not covered.call(at.call(top + 7.0 + 5.5, 0.95)), "acima da travessa de cima o vão fica aberto")
		# Peças não se sobrepõem (senão escurece em dobro).
		var area_sum: float = 0.0
		for s in shapes:
			area_sum += absf(_area(s))
		var env_area: float = absf(_area(poly))
		check(area_sum < env_area * 0.85, "área da grade menor que a faixa cheia (%.0f vs %.0f)" % [area_sum, env_area])

	# Trecho 2 (borda): de y=100-28 até 152.
	var sh2: ProjectedShadow = _shadows_of(d)[0]
	var p2: PackedVector2Array = sh2.band_polygon_global()
	if p2.size() == 4:
		check(is_equal_approx(minf(p2[0].y, p2[1].y), 72.0) and is_equal_approx(maxf(p2[0].y, p2[1].y), 152.0), "trecho 2: y=72 até y=152")

	# Cerca horizontal mantém a sombra normal.
	var hs: Array = _shadows_of(h)
	var h_copy: bool = false
	if hs.size() == 1:
		for ch in hs[0].get_children():
			if ch is Sprite2D:
				h_copy = true
	check(hs.size() == 1 and h_copy, "cerca horizontal continua com a sombra copiada do sprite")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
