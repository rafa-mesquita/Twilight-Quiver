extends Structure

# Fonte de Cura (carga + coleta): durante a wave ela carrega por `charge_time`
# segundos (relógio verde em cima enchendo). Carregada, a cura fica esperando:
# quando o player está dentro do raio — parado ou só passando — e ferido, ele
# recebe `heal_amount` de uma vez (onda no anel + som) e o cooldown recomeça.
# Com a vida cheia: nv1 não gasta a carga; nv2+ gasta e dá um escudo que anula o
# próximo dano (player.grant_fountain_shield). Só o player pega a cura.

@export var heal_radius: float = 130.0
@export var heal_amount: float = 40.0
@export var charge_time: float = 8.0
# Sons gravados pelo Rafa (2 dos 3 de cura da gravação dele): o mais cheio/grave
# quando o player pega a cura, o mais claro quando a carga fica pronta. Arquivos
# com pico ~0 dB; volumes deixam o pico efetivo ~-19/-24 dB (moeda ~-21, maldição ~-17).
@export var heal_sound: AudioStream
@export var heal_sound_volume_db: float = -19.0
@export var charged_sound: AudioStream
@export var charged_sound_volume_db: float = -21.0

@onready var area_ring: Node2D = $AreaRing
# Partículas verdes subindo da bacia; ficam mais fortes com a cura carregada.
@onready var heal_particles: CPUParticles2D = $HealParticles
# Relógio "pizza" (mesmo do Pai do Verde) enchendo até a cura ficar pronta.
@onready var charge_clock: Node2D = $ChargeClock

var _charge: float = 0.0
var _base_particle_amount: int = 0


func _ready() -> void:
	super._ready()
	_base_particle_amount = heal_particles.amount


func _level_table() -> Array:
	return [
		{"max_hp": 150.0, "heal_radius": 100.0, "heal_amount": 25.0, "charge_time": 10.0},
		{"max_hp": 200.0, "heal_radius": 130.0, "heal_amount": 40.0, "charge_time": 8.0},
		{"max_hp": 260.0, "heal_radius": 150.0, "heal_amount": 80.0, "charge_time": 5.0},
	]


func _apply_level(stats: Dictionary) -> void:
	heal_radius = float(stats["heal_radius"])
	heal_amount = float(stats["heal_amount"])
	charge_time = float(stats["charge_time"])
	area_ring.set_radius(heal_radius)


func is_charged() -> bool:
	return _charge >= charge_time


func _structure_process(delta: float) -> void:
	# Carrega só durante a wave; a carga pronta fica guardada entre waves.
	if _wave_active() and not is_charged():
		_charge = minf(_charge + delta, charge_time)
		if is_charged():
			# Afinado: sem variação de pitch (é um acorde).
			_play_sound(charged_sound, charged_sound_volume_db, 0.0)
	if is_charged():
		_try_give_heal()
	charge_clock.visible = _wave_active() or is_charged()
	charge_clock.set_ratio(_charge / maxf(charge_time, 0.01))
	_set_charged_look(is_charged())


func _try_give_heal() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or ("is_dead" in p and bool(p.is_dead)) or not p.has_method("heal"):
		return
	if p.global_position.distance_to(global_position) > heal_radius:
		return
	# Vida cheia: nv1 não desperdiça a carga; nv2+ vira escudo que anula o próximo
	# dano (se o player já tem escudo, guarda a carga do mesmo jeito).
	# O escudo dura só a rodada: fora da wave não dá escudo (a carga fica guardada
	# pra próxima wave, senão ele nasceria na loja e atravessaria a rodada).
	if "hp" in p and "max_hp" in p and float(p.hp) >= float(p.max_hp):
		if level >= 2 and _wave_active() and p.has_method("grant_fountain_shield") and p.grant_fountain_shield():
			_play_sound(heal_sound, heal_sound_volume_db)
			area_ring.pulse()
			_charge = 0.0
		return
	p.heal(heal_amount)
	_play_sound(heal_sound, heal_sound_volume_db)
	area_ring.pulse()
	_charge = 0.0


# Carregada: mais partículas subindo (sinal visual de "cura pronta").
func _set_charged_look(charged: bool) -> void:
	var want: int = _base_particle_amount * 2 if charged else _base_particle_amount
	if heal_particles.amount != want and _base_particle_amount > 0:
		heal_particles.amount = want


func _wave_active() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	return wm != null and bool(wm.get("wave_active"))


func _on_destroyed() -> void:
	area_ring.set_active(false)
	heal_particles.emitting = false
	charge_clock.visible = false
	_charge = 0.0


func _on_revived() -> void:
	area_ring.set_active(true)
	heal_particles.emitting = true
