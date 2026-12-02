extends Structure

# Torre Glacial: a cada `shot_interval`, atira um cristal (frost_crystal) no
# inimigo mais próximo em `detection_range`. O cristal faz dano + lentidão e,
# acumulando acertos, congela.

@export var crystal_scene: PackedScene
@export var shot_interval: float = 2.5
@export var detection_range: float = 180.0
# Som do disparo do cristal. Vazio por enquanto: o Rafa vai coletar um som de
# gelo próprio (o cast do frostwisp é dele). O congelamento já toca o "ice cracker".
@export var shot_sound: AudioStream
@export var shot_sound_volume_db: float = -14.0

# Ponta do cristal da torre (de onde o projétil sai), em coordenadas locais.
const MUZZLE: Vector2 = Vector2(0, -70)

var _cd: float = 0.0
# Stats por nível (preenchidos por _apply_level; repassados ao cristal no disparo).
var crystal_damage: float = 2.0
var crystal_slow_factor: float = 0.7
var crystal_freeze_hits: int = 4
var crystal_freeze_duration: float = 1.0
var targets: int = 1


func _level_table() -> Array:
	return [
		{"max_hp": 220.0, "shot_interval": 3.0, "crystal_damage": 2.0, "crystal_slow_factor": 0.7, "crystal_freeze_hits": 4, "crystal_freeze_duration": 1.0, "targets": 1},
		{"max_hp": 300.0, "shot_interval": 2.5, "crystal_damage": 3.0, "crystal_slow_factor": 0.6, "crystal_freeze_hits": 3, "crystal_freeze_duration": 1.5, "targets": 1},
		{"max_hp": 380.0, "shot_interval": 2.0, "crystal_damage": 4.0, "crystal_slow_factor": 0.5, "crystal_freeze_hits": 3, "crystal_freeze_duration": 2.0, "targets": 2},
	]


func _apply_level(stats: Dictionary) -> void:
	shot_interval = float(stats["shot_interval"])
	crystal_damage = float(stats["crystal_damage"])
	crystal_slow_factor = float(stats["crystal_slow_factor"])
	crystal_freeze_hits = int(stats["crystal_freeze_hits"])
	crystal_freeze_duration = float(stats["crystal_freeze_duration"])
	targets = int(stats["targets"])


func _ready() -> void:
	super._ready()
	_cd = randf_range(0.3, 1.0)


func _structure_process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	var target: Node2D = _nearest_enemy(global_position, detection_range)
	if target == null or crystal_scene == null:
		_cd = 0.2  # sem alvo: reescaneia só 5x/s, não todo frame
		return
	_fire_crystal(target)
	# Nível 3: segundo cristal no próximo inimigo diferente (se não houver, só 1).
	if targets >= 2:
		var second: Node2D = _nearest_enemy(global_position, detection_range, [target])
		if second != null:
			_fire_crystal(second)
	_play_sound(shot_sound, shot_sound_volume_db)
	_cd = shot_interval


func _fire_crystal(target: Node2D) -> void:
	var crystal := crystal_scene.instantiate()
	crystal.target = target
	crystal.damage = crystal_damage * _player_damage_mult()  # atributo Dano do player
	crystal.slow_factor = crystal_slow_factor
	crystal.freeze_hits = crystal_freeze_hits
	crystal.freeze_duration = crystal_freeze_duration
	_get_world().add_child(crystal)
	# Raiz do cristal nasce no chão (y da base da torre); o sprite do cristal
	# cuida da altura (frost_crystal.START_HEIGHT == MUZZLE.y).
	crystal.global_position = global_position + Vector2(MUZZLE.x, 0.0)
