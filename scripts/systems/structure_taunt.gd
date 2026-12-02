class_name StructureTaunt
extends RefCounted

# Estruturas no grupo "taunt" (Barricada de Espinhos) puxam a atenção dos
# inimigos dentro do `taunt_radius` delas. Os inimigos chamam pick() no começo
# do _pick_target (depois do caso aliado-amaldiçoado): se voltar algo, esse é o
# alvo. Escombro sai do grupo (base Structure). A barricada só rouba o alvo
# quando está MAIS PERTO do inimigo que o player (vivo e visível) — quem está
# grudado no player continua atacando o player.

const GROUP: StringName = &"taunt"


static func pick(tree: SceneTree, from: Vector2) -> Node2D:
	var best: Node2D = null
	# Player vivo e visível mais perto que a barricada → ela não puxa.
	var best_dist: float = _player_distance(tree, from)
	for n in tree.get_nodes_in_group(GROUP):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		var radius: float = float(n.get("taunt_radius")) if "taunt_radius" in n else 0.0
		var d: float = (n as Node2D).global_position.distance_to(from)
		if d <= radius and d < best_dist:
			best = n
			best_dist = d
	return best


static func _player_distance(tree: SceneTree, from: Vector2) -> float:
	var p := tree.get_first_node_in_group("player") as Node2D
	if p == null or not is_instance_valid(p):
		return INF
	if ("is_dead" in p and bool(p.is_dead)) or p.is_in_group("bush_hidden"):
		return INF
	return p.global_position.distance_to(from)
