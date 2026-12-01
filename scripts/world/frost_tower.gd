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
	var crystal := crystal_scene.instantiate()
	crystal.target = target
	_get_world().add_child(crystal)
	# Raiz do cristal nasce no chão (y da base da torre); o sprite do cristal
	# cuida da altura (frost_crystal.START_HEIGHT == MUZZLE.y).
	crystal.global_position = global_position + Vector2(MUZZLE.x, 0.0)
	_play_sound(shot_sound, shot_sound_volume_db)
	_cd = shot_interval
