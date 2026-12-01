extends Structure

# Estandarte de Guerra: aura de `aura_radius`. Com o player dentro, ele ganha
# +velocidade de ataque e +dano (o dano entra no multiplicador do player, então
# vale também pras skills e pets). Só existe 1 por run (loja: 1 de cada tipo).

@export var aura_radius: float = 140.0
@export var attack_speed_bonus: float = 0.20
@export var damage_bonus: float = 0.15

@onready var area_ring: Node2D = $AreaRing

var move_bonus: float = 0.0
var _buffing: bool = false


func _level_table() -> Array:
	return [
		{"max_hp": 150.0, "aura_radius": 110.0, "attack_speed_bonus": 0.10, "damage_bonus": 0.08, "move_bonus": 0.0},
		{"max_hp": 200.0, "aura_radius": 140.0, "attack_speed_bonus": 0.20, "damage_bonus": 0.15, "move_bonus": 0.0},
		{"max_hp": 260.0, "aura_radius": 170.0, "attack_speed_bonus": 0.30, "damage_bonus": 0.22, "move_bonus": 0.15},
	]


func _apply_level(stats: Dictionary) -> void:
	aura_radius = float(stats["aura_radius"])
	attack_speed_bonus = float(stats["attack_speed_bonus"])
	damage_bonus = float(stats["damage_bonus"])
	move_bonus = float(stats["move_bonus"])
	area_ring.set_radius(aura_radius)
	# Subiu de nível com o player dentro: reenvia os valores novos na hora.
	if _buffing:
		_send_buff(true)


func _structure_process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var inside: bool = p != null and not ("is_dead" in p and bool(p.is_dead)) \
		and p.global_position.distance_to(global_position) <= aura_radius
	_set_buff(inside)


func _set_buff(on: bool) -> void:
	if on == _buffing:
		return
	_buffing = on
	_send_buff(on)


func _send_buff(on: bool) -> void:
	var p: Node = get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p != null and is_instance_valid(p) and p.has_method("set_war_banner_buff"):
		p.set_war_banner_buff(attack_speed_bonus if on else 0.0, damage_bonus if on else 0.0, move_bonus if on else 0.0)


func _on_destroyed() -> void:
	_set_buff(false)
	area_ring.set_active(false)


func _on_revived() -> void:
	area_ring.set_active(true)


func _exit_tree() -> void:
	# Wave 14 (Duskrose) libera as estruturas; não deixar o buff preso no player.
	_set_buff(false)
