extends Node

# Prévia da loja com as cartas de estrutura: sobe o main em modo dev, abre a loja
# e troca as 2 vagas de estrutura a cada PAIR_SECONDS, pra gravar com --write-movie.
# Cada vaga = [id, nível-alvo]; nível > 1 vira vaga de melhoria (título "II"/"III").
# Rodar: "$G" --path . res://_dev/ferramentas-estruturas/preview_loja.tscn \
#          --write-movie <saida.png> --fixed-fps 10 --quit-after 70

const PAIRS := [
	[["lightning_obelisk", 1], ["thorn_barricade", 2]],
	[["war_banner", 3], ["frost_tower", 1]],
	[["healing_fountain", 2], ["arrow_tower", 3]],
]
const PAIR_SECONDS := 2.0


func _ready() -> void:
	GameState.dev_mode = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	var wm := get_tree().get_first_node_in_group("wave_manager")
	wm.wave_number = 8
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "gold" in player:
		player.gold = 99
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	add_child(shop)
	await get_tree().process_frame
	for pair in PAIRS:
		var slots: Array = []
		for offer in pair:
			var id: String = offer[0]
			var lvl: int = offer[1]
			var e: Dictionary = StructureCatalog.by_id(id)
			slots.append({"id": id, "name": e["name"], "desc": e["desc"], "price": StructureCatalog.price_for_level(lvl), "available": true, "scene": e["scene"], "level": lvl, "upgrade": lvl > 1})
		shop.estrutura_slots = slots
		shop._build_all_cards()
		shop._refresh_button_states()
		print("mostrando ", pair)
		await get_tree().create_timer(PAIR_SECONDS).timeout
