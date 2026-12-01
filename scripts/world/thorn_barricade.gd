extends Structure

# Barricada de Espinhos: não ataca. Puxa a atenção dos inimigos a até
# `taunt_radius` (StructureTaunt) e os espinhos ferem quem está encostado
# (`thorn_reach` da base) — dano por contato, porque take_damage não sabe quem
# atacou e os magos batem de longe.

@export var taunt_radius: float = 160.0
@export var thorn_dps: float = 8.0
@export var thorn_reach: float = 30.0

const THORN_TICK: float = 0.5
const SOURCE_ID: String = "thorn_barricade"

var _tick: float = 0.0


func _extra_target_groups() -> Array[String]:
	return [String(StructureTaunt.GROUP)]


func _structure_process(delta: float) -> void:
	_tick += delta
	while _tick >= THORN_TICK:
		_tick -= THORN_TICK
		for e in _enemies_within(global_position, thorn_reach):
			_deal_damage(e, thorn_dps * THORN_TICK, SOURCE_ID)
