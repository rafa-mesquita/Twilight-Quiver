extends Structure

# Fonte de Cura: poça de `heal_radius`. Só durante a wave (senão o player
# encheria a vida parado entre waves). Carrega por HEAL_TICK segundos (relógio
# verde em cima da fonte enchendo) e então solta um pulso de cura: o anel faz
# uma onda e cura o player e aliados com heal() (ex: Claudio Druida) que estejam
# dentro com HEAL_TICK segundos de cura de uma vez (mesma cura por segundo).

@export var heal_radius: float = 70.0
@export var player_heal_per_second: float = 2.0
@export var ally_heal_per_second: float = 4.0
# Som de cura (baixinho): só toca quando o player estava ferido e foi curado.
@export var heal_sound: AudioStream
@export var heal_sound_volume_db: float = -16.0

const HEAL_TICK: float = 3.0

@onready var area_ring: Node2D = $AreaRing
# Partículas verdes subindo da bacia (sinal de cura); param no escombro.
@onready var heal_particles: CPUParticles2D = $HealParticles
# Relógio "pizza" (mesmo do Pai do Verde) enchendo até o próximo pulso de cura.
@onready var charge_clock: Node2D = $ChargeClock

var _tick: float = 0.0
# Nível 3: a poça também cura as outras estruturas (a fonte não cura a si mesma).
var structure_heal_per_second: float = 0.0


func _level_table() -> Array:
	return [
		{"max_hp": 150.0, "heal_radius": 65.0, "player_heal_per_second": 1.0, "ally_heal_per_second": 2.0, "structure_heal_per_second": 0.0},
		{"max_hp": 200.0, "heal_radius": 80.0, "player_heal_per_second": 2.0, "ally_heal_per_second": 4.0, "structure_heal_per_second": 0.0},
		{"max_hp": 260.0, "heal_radius": 95.0, "player_heal_per_second": 3.0, "ally_heal_per_second": 6.0, "structure_heal_per_second": 10.0},
	]


func _apply_level(stats: Dictionary) -> void:
	heal_radius = float(stats["heal_radius"])
	player_heal_per_second = float(stats["player_heal_per_second"])
	ally_heal_per_second = float(stats["ally_heal_per_second"])
	structure_heal_per_second = float(stats["structure_heal_per_second"])
	area_ring.set_radius(heal_radius)


func _structure_process(delta: float) -> void:
	if not _wave_active():
		_tick = 0.0
		charge_clock.visible = false
		return
	_tick += delta
	while _tick >= HEAL_TICK:
		_tick -= HEAL_TICK
		_heal_inside()
		area_ring.pulse()
	charge_clock.visible = true
	charge_clock.set_ratio(_tick / HEAL_TICK)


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
	if structure_heal_per_second > 0.0:
		for s in get_tree().get_nodes_in_group("structure"):
			if s == self or not (s is Node2D) or not s.has_method("heal"):
				continue
			if "is_dead" in s and bool(s.is_dead):
				continue
			if _inside(s):
				s.heal(structure_heal_per_second * HEAL_TICK)


func _inside(n: Node2D) -> bool:
	return n.global_position.distance_to(global_position) <= heal_radius


func _wave_active() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	return wm != null and bool(wm.get("wave_active"))


func _on_destroyed() -> void:
	area_ring.set_active(false)
	heal_particles.emitting = false
	charge_clock.visible = false
	_tick = 0.0


func _on_revived() -> void:
	area_ring.set_active(true)
	heal_particles.emitting = true
