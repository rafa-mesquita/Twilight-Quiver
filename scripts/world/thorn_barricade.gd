extends Structure

# Barricada de Espinhos: não ataca. Puxa a atenção dos inimigos a até
# `taunt_radius` (StructureTaunt) e os espinhos ferem quem está encostado no
# corpo dela: todo inimigo dentro do retângulo do corpo crescido de
# `thorn_margin` em cada lado (os macacos batem em estrutura a ~42px do pé, dos
# lados). Dano por contato, porque take_damage não sabe quem atacou e os magos
# batem de longe.

@export var taunt_radius: float = 160.0
@export var thorn_dps: float = 8.0
@export var thorn_margin: float = 20.0
# Som dos espinhos ferindo (no máx. 1x por THORN_SOUND_INTERVAL, não a cada tick).
@export var thorn_sound: AudioStream
@export var thorn_sound_volume_db: float = -16.0

const THORN_TICK: float = 0.5
const THORN_SOUND_INTERVAL: float = 1.0
const SOURCE_ID: String = "thorn_barricade"
const THORN_SLOW_FACTOR: float = 0.75
const THORN_SLOW_DURATION: float = 1.0
# Retângulo do corpo em coordenadas locais. Precisa bater com o BodyShape da
# cena (52x14 centrado em (0,-7)).
const BODY_RECT := Rect2(-26, -14, 52, 14)

var _tick: float = 0.0
var _thorn_sound_cd: float = 0.0
# Nível 3: os espinhos também deixam o inimigo lento.
var thorn_slow: bool = false


func _level_table() -> Array:
	return [
		{"max_hp": 500.0, "taunt_radius": 120.0, "thorn_dps": 5.0, "thorn_slow": false},
		{"max_hp": 750.0, "taunt_radius": 160.0, "thorn_dps": 8.0, "thorn_slow": false},
		{"max_hp": 1100.0, "taunt_radius": 200.0, "thorn_dps": 12.0, "thorn_slow": true},
	]


func _apply_level(stats: Dictionary) -> void:
	taunt_radius = float(stats["taunt_radius"])
	thorn_dps = float(stats["thorn_dps"])
	thorn_slow = bool(stats["thorn_slow"])


func _extra_target_groups() -> Array[String]:
	return [String(StructureTaunt.GROUP)]


# Escombro da barricada é uma cerca no chão: não bloqueia mais a passagem (senão
# os macacos que estavam batendo nela ficam travados contra o corpo).
func _on_destroyed() -> void:
	_set_body_blocking(false)


func _on_revived() -> void:
	_set_body_blocking(true)


func _set_body_blocking(on: bool) -> void:
	var shape := get_node_or_null("Body/CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not on)


func _structure_process(delta: float) -> void:
	_thorn_sound_cd = maxf(_thorn_sound_cd - delta, 0.0)
	_tick += delta
	while _tick >= THORN_TICK:
		_tick -= THORN_TICK
		var zone: Rect2 = BODY_RECT.grow(thorn_margin)
		var hurt_any := false
		for e in get_tree().get_nodes_in_group("enemy"):
			if not _is_valid_enemy(e):
				continue
			if zone.has_point((e as Node2D).global_position - global_position):
				_deal_damage(e, thorn_dps * THORN_TICK, SOURCE_ID)
				if thorn_slow:
					_apply_slow(e)
				hurt_any = true
		if hurt_any and _thorn_sound_cd <= 0.0:
			_play_sound(thorn_sound, thorn_sound_volume_db)
			_thorn_sound_cd = THORN_SOUND_INTERVAL


func _apply_slow(t: Node) -> void:
	# Mesmo padrão do cristal de gelo: congelado/amaldiçoado já tem o próprio controle.
	for c in t.get_children():
		if c is FreezeDebuff or c is CurseDebuff:
			return
	if not ("speed" in t):
		return
	for c in t.get_children():
		if c is SlowDebuff:
			(c as SlowDebuff).refresh(THORN_SLOW_DURATION, THORN_SLOW_FACTOR)
			return
	var deb := SlowDebuff.new()
	deb.duration = THORN_SLOW_DURATION
	deb.slow_factor = THORN_SLOW_FACTOR
	t.add_child(deb)
