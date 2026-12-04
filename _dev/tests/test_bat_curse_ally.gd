extends SceneTree

# Morcego convertido pela Maldição: vira aliado, conta pro unlock do Conde,
# mira inimigos (não o player) e, ao morrer como aliado, não conta como kill.

const PLAYER_SRC := """
extends Node2D
var bats_cursed := 0
var monkeys_cursed := 0
var allies_made := 0
var killed: Array = []
var is_dead := false
func notify_bat_cursed() -> void:
	bats_cursed += 1
func notify_monkey_cursed() -> void:
	monkeys_cursed += 1
func notify_ally_made() -> void:
	allies_made += 1
func notify_enemy_killed(e) -> void:
	killed.append(e)
func notify_damage_dealt(_a) -> void:
	pass
func curse_convert_chance() -> float:
	return 1.0
"""

var failures: int = 0
var frames: int = 0
var world: Node2D
var player: Node2D
var enemy: Node2D
var bat: Node2D


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var script := GDScript.new()
	script.source_code = PLAYER_SRC
	script.reload()
	player = Node2D.new()
	player.set_script(script)
	player.add_to_group("player")
	world.add_child(player)
	enemy = Node2D.new()
	enemy.add_to_group("enemy")
	enemy.position = Vector2(60, 0)
	world.add_child(enemy)
	bat = (load("res://scenes/enemies/bat_enemy.tscn") as PackedScene).instantiate()
	bat.position = Vector2.ZERO
	world.add_child(bat)


func _process(_delta: float) -> bool:
	frames += 1
	if frames < 2:
		return false
	_run()
	quit(1 if failures > 0 else 0)
	return true


func _run() -> void:
	check(bat.is_in_group("bat") and not bat.is_in_group("monkey"), "morcego no grupo bat")
	CurseAllyHelper.convert_to_ally(bat)
	check(bat.is_in_group("curse_ally"), "morcego virou curse_ally")
	check(bool(bat.is_curse_ally), "is_curse_ally true")
	check(int(player.bats_cursed) == 1, "bats_cursed == 1")
	check(int(player.monkeys_cursed) == 0, "monkeys_cursed == 0")
	check(int(player.allies_made) == 1, "allies_made == 1")
	check(bat._pick_target() == enemy, "alvo do aliado é o inimigo, não o player")
	bat._emerging = false
	bat.take_damage(99999.0)
	check(bat.is_queued_for_deletion(), "morcego aliado morreu")
	check(not player.killed.has(bat), "morte como aliado não conta como kill")
