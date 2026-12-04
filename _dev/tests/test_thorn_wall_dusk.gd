extends SceneTree

# Vinha de espinhos do topo da arena da Duskrose (PermanentThornWall). Com o
# crepúsculo na arena, ela precisa escurecer junto com o mapa. O modulate antigo
# (1.5, 0.5, 1.3) passava de 1.0 e "estourava": o tom do CanvasModulate quase não
# mudava a cor final, e a vinha ficava acesa demais comparada ao resto.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	var wall: Node2D = (load("res://scenes/effects/permanent_thorn_wall.tscn") as PackedScene).instantiate()
	wall.set("area_width", 200.0)
	root.add_child(wall)
	await process_frame
	var vines: Array = []
	for c in wall.get_children():
		if c is Sprite2D:
			vines.append(c)
	check(vines.size() > 0, "vinha: tem sprites de vinha")
	var ok := true
	for s in vines:
		var m: Color = (s as Sprite2D).modulate
		if m.r > 1.0 or m.g > 1.0 or m.b > 1.0:
			ok = false
	check(ok, "vinha: modulate sem canal acima de 1.0 (escurece com o crepúsculo)")
	var m0: Color = (vines[0] as Sprite2D).modulate if vines.size() > 0 else Color.BLACK
	check(m0.r > m0.g and m0.b > m0.g, "vinha: continua roxa/rosada (%s)" % m0)
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
