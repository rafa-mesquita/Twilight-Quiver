extends Structure

# Obelisco de Raio: a cada `bolt_interval`, raio no inimigo mais próximo em
# `bolt_range` que salta pra até `chain_jumps` inimigos a <= `chain_jump_range` do
# anterior (sem repetir). Mesmo dano/visual/som do raio automático da Cadeia de
# Raios do player. Sem alvo: retenta no próximo frame.

@export var bolt_interval: float = 4.0
@export var bolt_range: float = 200.0
@export var chain_jumps: int = 2
@export var chain_jump_range: float = 120.0
@export var bolt_damage: float = 20.0

const SOURCE_ID: String = "lightning_obelisk"
# Cristal no topo do obelisco (de onde sai o raio), em coordenadas locais.
const BOLT_ORIGIN: Vector2 = Vector2(0, -76)

var _cd: float = 0.0


func _ready() -> void:
	super._ready()
	_cd = randf_range(0.5, 1.5)


func _level_table() -> Array:
	return [
		{"max_hp": 180.0, "bolt_interval": 5.0, "bolt_damage": 14.0, "chain_jumps": 1},
		{"max_hp": 250.0, "bolt_interval": 4.0, "bolt_damage": 20.0, "chain_jumps": 2},
		{"max_hp": 320.0, "bolt_interval": 3.0, "bolt_damage": 26.0, "chain_jumps": 3},
	]


func _apply_level(stats: Dictionary) -> void:
	bolt_interval = float(stats["bolt_interval"])
	bolt_damage = float(stats["bolt_damage"])
	chain_jumps = int(stats["chain_jumps"])


func _structure_process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	if _cast_bolt():
		_cd = bolt_interval
	else:
		_cd = 0.2  # sem alvo: reescaneia só 5x/s, não todo frame


func _cast_bolt() -> bool:
	var target: Node2D = _nearest_enemy(global_position, bolt_range)
	if target == null:
		return false
	var world := _get_world()
	var from: Vector2 = global_position + BOLT_ORIGIN
	var hit: Array = []
	while target != null and hit.size() <= chain_jumps:
		_deal_damage(target, bolt_damage, SOURCE_ID)
		ChainVfx.spark_between(world, from, target.global_position)
		hit.append(target)
		from = target.global_position
		target = _nearest_enemy(from, chain_jump_range, hit)
	ChainVfx.play_chain_sound(world, global_position)
	return true
