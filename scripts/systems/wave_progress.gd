class_name WaveProgress
extends RefCounted

# Contabilidade do contador de mobs da wave (HUD).
#
# A wave só fecha quando a cota foi toda spawnada E o grupo "enemy" esvaziou
# (wave_manager._process). Então o que FALTA é exatamente:
#   remaining = cota ainda não spawnada + nós vivos no grupo "enemy"
# Isso já cobre insetos do invocador, rosas da Duskrose e hordas do boss (entram
# no grupo sem passar pela cota) e magos da Maldição (saem do grupo ao virar
# aliado → não seguram mais a wave).
#
# O total da barra é "tudo que já entrou na wave + o que ainda vai nascer":
#   total = cota não spawnada + inimigos distintos já vistos no grupo
# Assim invocações aumentam o total em vez de fazer a barra andar pra trás
# (bug antigo: killed = spawnados_da_cota − vivos ficava negativo).

var _seen: Dictionary = {}  # instance_id -> true


func reset() -> void:
	_seen.clear()
	_horde_prev = 0
	_horde_total = 0


# Boss Gorilla: o contador mostra a LEVA de magos que segura o escudo, não a
# wave. Leva toda morta = cheio (escudo caiu); leva nova = volta pro fundo.
# count: minions vivos segurando o escudo (mage_monkey.shield_counter()).
var _horde_prev: int = 0
var _horde_total: int = 0


func observe_horde(count: int) -> Dictionary:
	count = maxi(count, 0)
	if count > 0 and _horde_prev == 0:
		_horde_total = count  # leva nova
	elif count > _horde_prev:
		_horde_total += count - _horde_prev  # invocações durante a leva (insetos)
	_horde_prev = count
	var total: int = maxi(_horde_total, 1)
	return {"remaining": count, "total": total, "ratio": clampf(float(total - count) / float(total), 0.0, 1.0)}


# unspawned: cota da wave que ainda não nasceu (>= 0).
# Retorna {remaining, total, ratio} — ratio = fração já resolvida (0..1).
func observe(tree: SceneTree, unspawned: int) -> Dictionary:
	var alive: int = 0
	for e in tree.get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or (e as Node).is_queued_for_deletion():
			continue
		alive += 1
		_seen[e.get_instance_id()] = true
	var pending: int = maxi(unspawned, 0)
	var total: int = pending + _seen.size()
	var remaining: int = pending + alive
	var ratio: float = 0.0
	if total > 0:
		ratio = clampf(float(total - remaining) / float(total), 0.0, 1.0)
	return {"remaining": remaining, "total": total, "ratio": ratio}
