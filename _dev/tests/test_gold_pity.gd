extends SceneTree

# Pity de gold (mínimo de 4 por wave): moeda já coletada que ainda está na
# animação de sumir não pode contar como "gold no chão" (já está no player).

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var WM: Script = load("res://scripts/systems/wave_manager.gd")
	check(int(WM.new().get("wave1_min_guaranteed_drops")) == 4, "mínimo garantido por wave = 4")
	var scene: PackedScene = load("res://scenes/pickups/gold.tscn")
	var on_ground: Node = scene.instantiate()
	var picked: Node = scene.instantiate()
	world.add_child(on_ground)
	world.add_child(picked)
	await process_frame
	picked.set("_picked", true)  # coletada, ainda sumindo
	check(WM.ground_gold_not_picked(self) == 1, "conta só a moeda que ainda está no chão")
	quit(1 if failures > 0 else 0)
