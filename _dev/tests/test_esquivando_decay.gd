extends SceneTree

# Esquivando: os stacks não caem todos juntos. 2s sem acertar → perde 1; depois
# perde mais 1 a cada 1s. Acertar de novo reinicia a contagem de 2s.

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
	var p: Node = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	p.set_process(false)
	p.set_physics_process(false)
	p.esquivando_level = 1
	for i in 3:
		p._apply_esquivando_stack()
	check(p._esquivando_stacks == 3, "3 stacks")
	p._update_esquivando(1.9)
	check(p._esquivando_stacks == 3, "antes de 2s mantém 3")
	p._update_esquivando(0.2)
	check(p._esquivando_stacks == 2, "2s → cai só 1 (fica 2): %d" % p._esquivando_stacks)
	p._update_esquivando(0.9)
	check(p._esquivando_stacks == 2, "menos de 1s depois ainda 2")
	p._update_esquivando(0.2)
	check(p._esquivando_stacks == 1, "+1s → fica 1")
	p._apply_esquivando_stack()
	check(p._esquivando_stacks == 2, "acerto no meio do decaimento soma")
	p._update_esquivando(1.5)
	check(p._esquivando_stacks == 2, "acerto reinicia os 2s")
	p._update_esquivando(0.6)
	check(p._esquivando_stacks == 1, "2s depois do acerto cai 1")
	p._update_esquivando(1.05)
	check(p._esquivando_stacks == 0, "+1s zera")
	check(p._esquivando_last_stack_volley == -1, "zerou → libera volley")
	quit(1 if failures > 0 else 0)
