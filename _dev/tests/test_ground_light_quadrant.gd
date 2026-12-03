extends SceneTree

# O chão (TileMapLayer) é desenhado em blocos ("quadrants"), e no 2D cada bloco
# aceita um número fixo de luzes (~16, não configurável). Com o bloco padrão de
# 16×16 tiles (256px), muitos brilhos juntos (tiros do Mage Monkey, flechas,
# moedas, postes) estouravam o limite e parte deles sumia num retângulo reto.
# Blocos de 4×4 tiles deixam poucas luzes por bloco.

const MAX_QUADRANT: int = 4
const MAP_SCENES: Array[String] = [
	"res://scenes/main.tscn",
	"res://scenes/world/wave14_map.tscn",
]

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	for path in MAP_SCENES:
		var state: SceneState = (load(path) as PackedScene).get_state()
		var found: int = 0
		for i in state.get_node_count():
			if state.get_node_type(i) != &"TileMapLayer":
				continue
			found += 1
			var quad: int = 16  # default do Godot
			for j in state.get_node_property_count(i):
				if state.get_node_property_name(i, j) == &"rendering_quadrant_size":
					quad = int(state.get_node_property_value(i, j))
			check(quad <= MAX_QUADRANT, "%s/%s: bloco de %d tiles (máx %d)" % [path.get_file(), state.get_node_name(i), quad, MAX_QUADRANT])
		check(found > 0, "%s tem TileMapLayer" % path.get_file())
	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
