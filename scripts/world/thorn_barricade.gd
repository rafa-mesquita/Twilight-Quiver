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

const THORN_TICK: float = 0.5
const SOURCE_ID: String = "thorn_barricade"
# Retângulo do corpo em coordenadas locais. Precisa bater com o BodyShape da
# cena (52x14 centrado em (0,-7)).
const BODY_RECT := Rect2(-26, -14, 52, 14)

var _tick: float = 0.0


func _extra_target_groups() -> Array[String]:
	return [String(StructureTaunt.GROUP)]


func _structure_process(delta: float) -> void:
	_tick += delta
	while _tick >= THORN_TICK:
		_tick -= THORN_TICK
		var zone: Rect2 = BODY_RECT.grow(thorn_margin)
		for e in get_tree().get_nodes_in_group("enemy"):
			if not _is_valid_enemy(e):
				continue
			if zone.has_point((e as Node2D).global_position - global_position):
				_deal_damage(e, thorn_dps * THORN_TICK, SOURCE_ID)
