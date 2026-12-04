class_name DevActions
extends RefCounted

# Acoes do painel de dev que mexem no jogo rodando (sem UI). Tudo static: o
# primeiro parametro e sempre a SceneTree e o player e sempre o primeiro no grupo
# "player". Extraido do dev_panel.gd antigo. Texto visivel usa
# TranslationServer.translate (tr() e metodo de Object, nao existe em static).

const SPAWN_OFFSET_DISTANCE: float = 60.0
const SHOP_SCENE_PATH: String = "res://scenes/ui/wave_shop.tscn"


static func player(tree: SceneTree) -> Node:
	return tree.get_first_node_in_group("player")


static func wave_manager(tree: SceneTree) -> Node:
	return tree.get_first_node_in_group("wave_manager")


# ---- Niveis / upgrades ----

# {id: nivel} so com nivel > 0: upgrades/aliados (get_upgrade_count) + estruturas
# (wm.structure_levels()).
static func levels(tree: SceneTree) -> Dictionary:
	var out: Dictionary = {}
	var p: Node = player(tree)
	if p != null and p.has_method("get_upgrade_count"):
		for id in DevCatalog.upgrade_ids():
			var lvl: int = int(p.get_upgrade_count(id))
			if lvl > 0:
				out[id] = lvl
	var wm: Node = wave_manager(tree)
	if wm != null and wm.has_method("structure_levels"):
		var sl: Dictionary = wm.structure_levels()
		for sid in sl.keys():
			var slvl: int = int(sl[sid])
			if slvl > 0:
				out[String(sid)] = slvl
	return out


# Leva o item ate `target`. Upgrade: apply_upgrade ate o contador chegar la.
# Estrutura: nivel 0 spawna ao lado do player; acima disso upgrade_structure.
static func apply_up_to(tree: SceneTree, id: String, target: int) -> void:
	if not StructureCatalog.by_id(id).is_empty():
		var wm: Node = wave_manager(tree)
		if wm == null or not wm.has_method("structure_levels"):
			return
		var level: int = int(wm.structure_levels().get(id, 0))
		if level <= 0 and target > 0:
			spawn_structure_at_player(tree, String(StructureCatalog.by_id(id)["scene"]))
			level = int(wm.structure_levels().get(id, 0))
		# Trava de iteracoes: upgrade_structure pode recusar (nivel max) e nao avancar.
		var guard: int = 0
		while level < target and guard < 10:
			guard += 1
			wm.upgrade_structure(id)
			level = int(wm.structure_levels().get(id, 0))
		return
	var p: Node = player(tree)
	if p == null or not p.has_method("apply_upgrade") or not p.has_method("get_upgrade_count"):
		return
	var current: int = int(p.get_upgrade_count(id))
	var guard2: int = 0
	while current < target and guard2 < 1000:
		guard2 += 1
		p.apply_upgrade(id)
		var after: int = int(p.get_upgrade_count(id))
		if after <= current:
			break # apply_upgrade nao subiu o nivel (mutex/max) — evita loop infinito.
		current = after


# Snapshot dos upgrades -> GameState (persiste entre cenas) -> recarrega a cena.
# O dev panel da nova run aplica via apply_pending_snapshot.
static func reload_with(tree: SceneTree, snapshot: Dictionary) -> void:
	GameState.pending_respawn_upgrades = snapshot
	tree.reload_current_scene()


static func apply_pending_snapshot(tree: SceneTree) -> void:
	if GameState.pending_respawn_upgrades.is_empty():
		return
	# Espera o player aparecer no tree (ate 60 frames ~= 1s a 60fps). Yield com
	# await pra nao bloquear o frame nem causar loop infinito de call_deferred.
	# Se o snapshot tem estrutura, espera tambem o wave_manager (pode registrar
	# depois do player; sem ele apply_up_to descartaria as estruturas em silencio).
	var needs_wm: bool = false
	for sid in GameState.pending_respawn_upgrades.keys():
		if DevCatalog.kind(String(sid)) == "structure":
			needs_wm = true
			break
	var p: Node = null
	for attempt in 60:
		p = player(tree)
		var wm: Node = wave_manager(tree)
		var player_ready: bool = p != null and p.has_method("apply_upgrade")
		var wm_ready: bool = not needs_wm or (wm != null and wm.has_method("structure_levels"))
		if player_ready and wm_ready:
			break
		await tree.process_frame
	if p == null or not p.has_method("apply_upgrade"):
		# Player nunca apareceu — limpa pra nao vazar pra proxima run.
		GameState.pending_respawn_upgrades.clear()
		return
	var snapshot: Dictionary = GameState.pending_respawn_upgrades.duplicate()
	GameState.pending_respawn_upgrades.clear()
	# Ordem do dicionario: a ordem dos aliados importa.
	for id in snapshot.keys():
		apply_up_to(tree, String(id), int(snapshot[id]))


# ---- Inimigos ----

static func _spawn_position(tree: SceneTree) -> Vector2:
	var p := player(tree) as Node2D
	if p == null:
		return Vector2.ZERO
	var angle: float = randf() * TAU
	return p.global_position + Vector2(cos(angle), sin(angle)) * SPAWN_OFFSET_DISTANCE


static func _spawn_insect_direct(tree: SceneTree, pos: Vector2 = Vector2.INF) -> void:
	var insect_scene: PackedScene = load("res://scenes/enemies/insect_enemy.tscn")
	if insect_scene == null:
		return
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return
	var insect := insect_scene.instantiate()
	world.add_child(insect)
	insect.global_position = pos if pos != Vector2.INF else _spawn_position(tree)


static func _spawn_one(tree: SceneTree, type: String) -> void:
	var wm := wave_manager(tree)
	if wm == null or not wm.has_method("spawn_enemy_at"):
		if type == "insect":
			_spawn_insect_direct(tree)
		return
	var pos: Vector2 = _spawn_position(tree)
	if type == "insect":
		_spawn_insect_direct(tree, pos)
		return
	wm.spawn_enemy_at(type, pos)


# count == 1: um inimigo a 60px do player. count > 1: horda distribuida em 3 spawn
# points aleatorios (util pra testar anti-clumping, separation, atk speed dos
# aliados etc). Insect nao passa pelo spawn_burst (instancia direto), entao loop.
static func spawn_enemies(tree: SceneTree, type: String, count: int) -> void:
	if count <= 1:
		_spawn_one(tree, type)
		return
	if type == "insect":
		for i in count:
			_spawn_one(tree, type)
		return
	var wm := wave_manager(tree)
	if wm == null or not wm.has_method("spawn_burst"):
		return
	wm.spawn_burst(type, count, 3)


static func clear_enemies(tree: SceneTree) -> void:
	for e in tree.get_nodes_in_group("enemy"):
		if is_instance_valid(e):
			e.queue_free()


# Limpa horda atual e forca o wave_manager a iniciar a wave alvo. Bypass completo
# das waves anteriores. Util pra testar bosses ou waves especificas.
static func start_wave(tree: SceneTree, n: int) -> void:
	var wm := wave_manager(tree)
	if wm == null or not wm.has_method("dev_start_wave"):
		return
	wm.dev_start_wave(n)


# Mata todos os enemies e forca _finish_wave -> vai pro shop. So funciona se uma
# wave estiver ativa.
static func finish_wave(tree: SceneTree) -> void:
	var wm := wave_manager(tree)
	if wm == null or not wm.has_method("dev_finish_wave"):
		return
	wm.dev_finish_wave()


# ---- Player ----

static func add_gold(tree: SceneTree, amount: int = 50) -> void:
	var p := player(tree)
	if p != null and p.has_method("add_gold"):
		p.add_gold(amount)


static func heal(tree: SceneTree) -> void:
	var p := player(tree)
	if p != null and p.has_method("reset_hp"):
		p.reset_hp()


static func set_godmode(on: bool) -> void:
	GameState.dev_godmode = on


# Forca o Relogio de Reset a dropar SEMPRE (100%, ignora o gate de skill) — pra
# testar o pickup/SFX/reset sem depender do RNG de 4%.
static func set_clock_always(on: bool) -> void:
	GameState.dev_clock_always_drop = on


# Todo golpe melee da Duskrose sai buffado (vermelho + hitkill) — pra testar o
# visual/sensação sem depender do RNG de 20%.
static func set_duskrose_buffed_always(on: bool) -> void:
	GameState.dev_duskrose_buffed_always = on


# Liga/desliga o override do BirthdayEvent. Quando ON, qualquer player ve chapeu e
# fireworks. Util pra testar sem precisar mudar data/nick.
static func set_party(tree: SceneTree, on: bool) -> void:
	BirthdayEvent.dev_force_active = on
	# Re-aplica chapeu no player vivo (se houver). Preview no skin menu / StatsCard
	# atualiza quando reabrir. Fireworks so spawnam ao entrar main_menu ou shop —
	# toggle no meio do jogo nao dispara.
	var p := player(tree)
	if p != null and p.has_method("_apply_birthday_hat"):
		p._apply_birthday_hat()
	# Confetti autoload reage ao toggle pra ligar/desligar emission ao vivo.
	var c: Node = tree.root.get_node_or_null("Confetti")
	if c != null and c.has_method("refresh_active_state"):
		c.refresh_active_state()
	print("[dev] Party mode: ", "ON" if on else "OFF")


# Forca flush do buffer da telemetria (dev: em debug build, eventos so saem
# manualmente). Print no Output mostra resultado do POST.
static func flush_telemetry(tree: SceneTree) -> void:
	var t: Node = tree.root.get_node_or_null("Telemetry")
	if t == null:
		print("[dev] /root/Telemetry not found")
		return
	if t.has_method("flush_now"):
		t.flush_now()
		print("[dev] Telemetry.flush_now() called")
	else:
		print("[dev] Telemetry has no flush_now() method")


# Equipa o diamante_primeira_classe sem depender de unlock real (dev mode).
static func equip_diamond(tree: SceneTree) -> void:
	InventoryItems.dev_force_equip("diamante_primeira_classe")
	var p := player(tree)
	if p != null and "_has_diamante" in p:
		p._has_diamante = true
	print("[dev] Diamante equipado")


# idx = indice (em DIAMOND_ELIGIBLE) do novo alvo; o chamador incrementa e guarda.
# Devolve o id aplicado, ou "" se nao deu.
static func cycle_diamond(tree: SceneTree, idx: int) -> String:
	var p := player(tree)
	if p == null or not p.has_method("dev_set_diamond_upgrade"):
		return ""
	var eligible: Array = p.DIAMOND_ELIGIBLE
	if eligible.is_empty():
		return ""
	var id: String = String(eligible[posmod(idx, eligible.size())])
	p.dev_set_diamond_upgrade(id)
	return id


static func set_fire_trail(tree: SceneTree, variant: String) -> void:
	var p := player(tree)
	if p != null and "fire_trail_variant" in p:
		p.fire_trail_variant = variant


# ---- Loja ----

# Abre o shop standalone (nao bloqueia o jogo). Util pra testar UI sem terminar
# wave. force_structures abre as vagas de estrutura em qualquer wave; free_gift
# simula a estrutura gratis da wave 7 (ver pending_free_structure no wave_shop).
static func open_shop(tree: SceneTree, force_structures: bool = false, free_gift: Dictionary = {}) -> void:
	var shop_scene: PackedScene = load(SHOP_SCENE_PATH)
	if shop_scene == null:
		return
	# Evita instancias duplicadas se ja tem um shop aberto.
	for n in tree.current_scene.get_children():
		if n.scene_file_path == SHOP_SCENE_PATH:
			n.queue_free()
			return
	var shop = shop_scene.instantiate()
	shop.dev_force_structures = force_structures
	shop.pending_free_structure = free_gift
	tree.current_scene.add_child(shop)
	# Quando fechar, so remove (nao tem wave pra continuar).
	if shop.has_signal("closed"):
		shop.closed.connect(func() -> void:
			if is_instance_valid(shop):
				shop.queue_free()
		)


# Forca a carta "Ultimo Desejo" a aparecer no proximo roll de upgrade slots e abre
# o shop. Reset do joker_used pra carta poder ser comprada mesmo se o player ja
# usou nesta run. Util pra testar sem depender de RNG.
static func open_shop_joker(tree: SceneTree) -> void:
	GameState.dev_force_joker_next_shop = true
	var p := player(tree)
	if p != null and "joker_used" in p:
		p.joker_used = false
	open_shop(tree)


# Forca a carta "Roleta Elemental" no proximo shop e abre. Garante um elemental no
# L3 (se o player nao tiver nenhum, da Fogo ate o L3) pra a troca ter efeito.
static func open_shop_roulette(tree: SceneTree) -> void:
	var p := player(tree)
	if p != null and p.has_method("apply_upgrade") and p.has_method("get_upgrade_count"):
		var has_elem: bool = false
		for eid in DevCatalog.elemental_ids():
			if int(p.get_upgrade_count(eid)) > 0:
				has_elem = true
				break
		if not has_elem:
			for i in 3:
				p.apply_upgrade("fire_arrow")
	GameState.dev_force_roulette_next_shop = true
	open_shop(tree)


static func open_free_gift_shop(tree: SceneTree) -> void:
	var wm := wave_manager(tree)
	var lv: Dictionary = wm.structure_levels() if wm != null and wm.has_method("structure_levels") else {}
	open_shop(tree, false, StructureCatalog.pick_free_gift(lv))


# ---- Estruturas / dia / menu ----

static func spawn_structure_at_player(tree: SceneTree, scene_path: String) -> void:
	var p := player(tree) as Node2D
	if p == null:
		return
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return
	var scene: PackedScene = load(scene_path)
	if scene == null:
		return
	var inst := scene.instantiate()
	world.add_child(inst)
	inst.global_position = p.global_position + Vector2(48, 0)
	# Registra no wave_manager pra que a estrutura seja rastreada igual uma comprada
	# no shop: respawna entre waves, e estocada na wave 14 (Duskrose) e volta
	# automaticamente na wave 15.
	var wm := wave_manager(tree)
	if wm != null and wm.has_method("register_structure"):
		wm.register_structure(scene_path, inst.global_position, inst)


# Crepusculo: pula direto pro visual de um momento da run (sem jogar ate la).
static func set_day(tree: SceneTree, wave: int) -> void:
	var dc := tree.get_first_node_in_group(DayCycle.GROUP) as DayCycle
	if dc != null:
		dc.reset_to_wave(wave)


static func calendar_text(tree: SceneTree) -> String:
	var wm := wave_manager(tree)
	var waves: Array = []
	if wm != null and "structure_shop_waves" in wm:
		for w in wm.structure_shop_waves:
			if waves.size() < 6:
				waves.append(str(w))
	var free_wave: int = int(wm.FREE_STRUCTURE_WAVE) if wm != null and "FREE_STRUCTURE_WAVE" in wm else 7
	return TranslationServer.translate("DEV_STRUCT_CALENDAR") % [", ".join(waves), free_wave]


static func back_to_menu(tree: SceneTree) -> void:
	tree.change_scene_to_file("res://scenes/ui/main_menu.tscn")
