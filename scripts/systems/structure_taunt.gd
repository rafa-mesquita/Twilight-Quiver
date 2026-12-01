class_name StructureTaunt
extends RefCounted

# Estruturas no grupo "taunt" (Barricada de Espinhos) puxam a atenção dos
# inimigos dentro do `taunt_radius` delas. Os inimigos chamam pick() no começo
# do _pick_target (depois do caso aliado-amaldiçoado): se voltar algo, esse é o
# alvo, com prioridade sobre o player. Escombro sai do grupo (base Structure).

const GROUP: StringName = &"taunt"


static func pick(tree: SceneTree, from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	for n in tree.get_nodes_in_group(GROUP):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		var radius: float = float(n.get("taunt_radius")) if "taunt_radius" in n else 0.0
		var d: float = (n as Node2D).global_position.distance_to(from)
		if d <= radius and d < best_dist:
			best = n
			best_dist = d
	return best
