extends SceneTree

# Cogumelo da Capivara: aparece sem pop (coincide com a Capivara dropando),
# idle com esporos, pickup com seta de velocidade presa no player + flash, o de
# dano sem afetar o player, esporos respeitando Y-sort e o pai do cogumelo.

const MUSH := "res://scenes/allies/capivara_mushroom.tscn"
const SPORES_GROUP := &"mushroom_spores"

var failures: int = 0
var world: Node2D

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _spores() -> Array:
	return get_nodes_in_group(SPORES_GROUP)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world

	# --- Aparece direto (sem pop) e respira ---
	var m: Node2D = load(MUSH).instantiate()
	m.position = Vector2(40, 30)
	world.add_child(m)
	await process_frame
	var spr: AnimatedSprite2D = m.get_node("AnimatedSprite2D")
	check(absf(spr.scale.x - 0.8) < 0.03, "aparece direto no tamanho normal, sem pop (%.2f)" % spr.scale.x)
	await _wait(0.3)
	check(absf(spr.scale.x - 0.8) < 0.03, "segue na escala base (respirando) (%.2f)" % spr.scale.x)
	check(absf(spr.offset.y + 10.0) < 0.5, "sem quique: offset base (%.2f)" % spr.offset.y)

	# --- Esporo do idle: no pai do cogumelo, ancorado no chão (Y-sort) ---
	var before: int = _spores().size()
	m.set("_idle_spore_t", 0.0)
	await process_frame
	await process_frame
	var sp: Array = _spores()
	check(sp.size() > before, "idle solta esporo")
	if sp.size() > 0:
		var s: Node2D = sp[sp.size() - 1]
		check(s.get_parent() == m.get_parent(), "esporo fica no mesmo pai do cogumelo")
		check(absf(s.global_position.y - m.global_position.y) < 0.5, "origem do esporo no chão do cogumelo (Y-sort)")

	# --- Cogumelo dentro de outro pai (ex: wave14_map): esporos vão pra lá ---
	var map := Node2D.new()
	map.name = "Map"
	world.add_child(map)
	var mm: Node2D = load(MUSH).instantiate()
	map.add_child(mm)
	await process_frame
	mm.set("_idle_spore_t", 0.0)
	await process_frame
	await process_frame
	var in_map: bool = false
	for s in _spores():
		if s.get_parent() == map:
			in_map = true
	check(in_map, "cogumelo no mapa solta esporo dentro do mapa")

	# --- Player morto não pega ---
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(500, 500)  # longe dos cogumelos (sem pickup pela física)
	world.add_child(p)
	await process_frame
	p.set_process(false)
	p.set_physics_process(false)
	p.hp = p.max_hp
	p.is_dead = true
	m._on_body_entered(p)
	check(not bool(m.get("_spent")), "player morto não consome o cogumelo")
	check(p.get_node_or_null("SpeedArrow") == null, "player morto não ganha seta")
	p.is_dead = false

	# --- Pickup com HP cheio → velocidade ---
	m._on_body_entered(p)
	await process_frame
	var arrow: Node = p.get_node_or_null("SpeedArrow")
	check(arrow != null, "velocidade mostra a seta presa no player")
	check(p.sprite.modulate != Color.WHITE, "player pisca no pickup")
	await _wait(0.7)
	check(not is_instance_valid(m), "cogumelo some depois do pickup")
	check(p.get_node_or_null("SpeedArrow") == null, "seta some sozinha")

	# --- Pickup com HP baixo → cura, sem seta ---
	var m2: Node = load(MUSH).instantiate()
	world.add_child(m2)
	await process_frame
	p.hp = p.max_hp * 0.3
	seed(1)  # evita o 5% do abençoado
	m2._on_body_entered(p)
	await process_frame
	check(p.get_node_or_null("SpeedArrow") == null, "cura pura não mostra seta")
	await _wait(0.7)

	# --- Variante de dano: inimigo pisa ---
	var m3: Node = load(MUSH).instantiate()
	m3.is_damage_variant = true
	world.add_child(m3)
	await process_frame
	var enemy := Node2D.new()
	enemy.add_to_group("enemy")
	world.add_child(enemy)
	var before_dmg: int = _spores().size()
	p.sprite.modulate = Color.WHITE
	m3._on_body_entered(enemy)
	await process_frame
	check(_spores().size() > before_dmg, "explosão solta esporos")
	check(p.get_node_or_null("SpeedArrow") == null, "dano não mostra seta")
	check(p.sprite.modulate == Color.WHITE, "dano não pisca o player")
	quit(1 if failures > 0 else 0)
