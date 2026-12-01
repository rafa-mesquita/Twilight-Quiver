extends Structure

# Fonte de Cura: poça de `heal_radius`. Só durante a wave (senão o player
# encheria a vida parado entre waves): cura o player e aliados com heal()
# (ex: Claudio Druida) que estejam dentro, a cada HEAL_TICK.

@export var heal_radius: float = 70.0
@export var player_heal_per_second: float = 2.0
@export var ally_heal_per_second: float = 4.0
# Som de cura (baixinho): só toca quando o player estava ferido e foi curado.
@export var heal_sound: AudioStream
@export var heal_sound_volume_db: float = -16.0

const HEAL_TICK: float = 1.0

@onready var area_ring: Node2D = $AreaRing

var _tick: float = 0.0


func _structure_process(delta: float) -> void:
	if not _wave_active():
		_tick = 0.0
		return
	_tick += delta
	while _tick >= HEAL_TICK:
		_tick -= HEAL_TICK
		_heal_inside()


func _heal_inside() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p != null and not ("is_dead" in p and bool(p.is_dead)) and _inside(p) and p.has_method("heal"):
		var wounded: bool = "hp" in p and "max_hp" in p and float(p.hp) < float(p.max_hp)
		p.heal(player_heal_per_second * HEAL_TICK)
		if wounded:
			_play_sound(heal_sound, heal_sound_volume_db)
	for a in get_tree().get_nodes_in_group("ally"):
		if a == self or not (a is Node2D) or a.is_in_group("structure") or not a.has_method("heal"):
			continue
		if _inside(a):
			a.heal(ally_heal_per_second * HEAL_TICK)


func _inside(n: Node2D) -> bool:
	return n.global_position.distance_to(global_position) <= heal_radius


func _wave_active() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	return wm != null and bool(wm.get("wave_active"))


func _on_destroyed() -> void:
	area_ring.set_active(false)


func _on_revived() -> void:
	area_ring.set_active(true)
