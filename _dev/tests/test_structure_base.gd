extends SceneTree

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
	var tower: Node2D = load("res://scenes/world/structures/arrow_tower.tscn").instantiate()
	world.add_child(tower)
	await process_frame
	check(tower is Structure, "torre herda de Structure")
	check(tower.is_in_group("structure") and tower.is_in_group("ally"), "torre entra nos grupos")
	check(is_equal_approx(tower.hp, 200.0), "torre nasce com 200 de vida (L1)")
	tower.take_damage(50.0)
	check(is_equal_approx(tower.hp, 150.0), "take_damage desconta vida")
	tower.take_damage(500.0)
	check(tower.is_dead, "vira escombro a 0 de vida")
	check(not tower.is_in_group("structure") and not tower.is_in_group("ally"), "escombro sai dos grupos de alvo")
	check(tower.sprite.animation == &"broken", "escombro troca pro sprite quebrado")
	check(tower.timer_left.is_stopped() and tower.timer_right.is_stopped(), "escombro para de atirar")
	var full: Vector2 = tower._sprite_scale
	check(tower.sprite.scale.y < full.y, "destruir: escombro desaba (achatado no impacto)")
	await create_timer(Structure.DESTROY_ANIM_TIME + 0.1).timeout
	check(tower.sprite.scale.is_equal_approx(full) and is_zero_approx(tower.sprite.position.x), "destruir: assenta no tamanho da cena")
	tower.revive()
	check(not tower.is_dead and is_equal_approx(tower.hp, tower.max_hp), "revive volta com vida cheia")
	check(tower.is_in_group("structure") and tower.is_in_group("ally"), "revive volta pros grupos")
	check(tower.sprite.animation == &"idle", "revive volta pro idle")
	check(not tower.timer_left.is_stopped(), "revive volta a atirar")
	check(tower.sprite.scale.y < full.y * 0.5 and tower.sprite.modulate.r > 1.0, "ressurgir: comeca rente ao chao e brilhando")
	await create_timer(Structure.REVIVE_ANIM_TIME * 0.5).timeout
	check(tower.sprite.scale.y > full.y * 0.5, "ressurgir: subindo do chao")
	await create_timer(Structure.REVIVE_ANIM_TIME * 0.5 + 0.1).timeout
	check(tower.sprite.scale.is_equal_approx(full) and tower.sprite.modulate.is_equal_approx(Color.WHITE), "ressurgir: termina no tamanho e cor normais")
	quit(1 if failures > 0 else 0)
