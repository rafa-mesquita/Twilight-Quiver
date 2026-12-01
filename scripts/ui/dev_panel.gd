extends CanvasLayer

# Painel de controle pro dev mode no canto inferior-direito.
# Dropup: só o título visível por default; clica e o Content abre acima.

const SPAWN_OFFSET_DISTANCE: float = 60.0
const INF_LEVEL: int = 999

# Última compra aplicada — Z re-aplica pra agilizar testes (especialmente o dash
# e suas sub-melhorias). Só guarda IDs do UPGRADE_BTNS.
var _last_upgrade_id: String = ""

# Catálogo de upgrades exibidos no painel. `max` = nível máximo do upgrade
# (botão fica disabled quando atinge). `requires` = id de outro upgrade que
# precisa estar no nível 1+ pra esse botão ficar VISÍVEL (sub-níveis do dash).
# `base_text` = label original; o painel adiciona "[X/Y]" ou "[máx]" dinamicamente.
const UPGRADE_BTNS: Array = [
	{"id": "hp", "node": "UpgHpBtn", "max": INF_LEVEL, "base_text": "+1 HP"},
	{"id": "armor", "node": "UpgArmorBtn", "max": INF_LEVEL, "base_text": "+1 Armadura"},
	{"id": "damage", "node": "UpgDamageBtn", "max": INF_LEVEL, "base_text": "+1 Dano"},
	{"id": "perfuracao", "node": "UpgPerfBtn", "max": 4, "base_text": "+1 Perfuracao"},
	{"id": "spectral_arrow", "node": "UpgSpectralBtn", "max": 4, "base_text": "+1 Flecha Espectral"},
	{"id": "attack_speed", "node": "UpgAtkSpeedBtn", "max": INF_LEVEL, "base_text": "+1 Atk Speed"},
	{"id": "multi_arrow", "node": "UpgMultiArrowBtn", "max": 4, "base_text": "+1 Multi Arrow"},
	{"id": "double_arrows", "node": "UpgDoubleArrowsBtn", "max": 4, "base_text": "+1 Flechas Duplas"},
	{"id": "chain_lightning", "node": "UpgChainBtn", "max": 4, "base_text": "+1 Cadeia de Raios"},
	{"id": "move_speed", "node": "UpgMoveSpeedBtn", "max": INF_LEVEL, "base_text": "+1 Move Speed"},
	{"id": "gold_magnet", "node": "UpgGoldMagnetBtn", "max": 4, "base_text": "+1 Chuva de Coins"},
	{"id": "life_steal", "node": "UpgLifeStealBtn", "max": 4, "base_text": "+1 Mestre da Cura"},
	{"id": "fire_arrow", "node": "UpgFireArrowBtn", "max": 4, "base_text": "+1 Flecha de Fogo"},
	{"id": "curse_arrow", "node": "UpgCurseArrowBtn", "max": 4, "base_text": "+1 Disparo Profano"},
	{"id": "ice_arrow", "node": "UpgIceArrowBtn", "max": 4, "base_text": "+1 Fica Frio"},
	{"id": "stone_arrow", "node": "UpgStoneArrowBtn", "max": 4, "base_text": "+1 Disparo de Pedra"},
	{"id": "tide_arrow", "node": "UpgTideBtn", "max": 4, "base_text": "+1 Fúria da Maré"},
	{"id": "ricochet_arrow", "node": "UpgRicochetBtn", "max": 4, "base_text": "+1 Flecha Ricochete"},
	{"id": "graviton", "node": "UpgGravitonBtn", "max": 4, "base_text": "+1 Graviton"},
	{"id": "boomerang", "node": "UpgBoomerangBtn", "max": 4, "base_text": "+1 Boomerang Veloz"},
	{"id": "critical_chance", "node": "UpgCriticalChanceBtn", "max": 4, "base_text": "+1 Flechas Criticas"},
	{"id": "tiger_claws", "node": "UpgTigerClawsBtn", "max": 4, "base_text": "+1 Garras de Tigre"},
	{"id": "leno", "node": "UpgLenoBtn", "max": 4, "base_text": "+1 Leno"},
	{"id": "tilisko", "node": "UpgTiliskoBtn", "max": 4, "base_text": "+1 Tilisko"},
	{"id": "capivara_joe", "node": "UpgCapivaraBtn", "max": 4, "base_text": "+1 Capivara Joe"},
	{"id": "ting", "node": "UpgTingBtn", "max": 4, "base_text": "+1 Mecânico Ting"},
	{"id": "mini_mago", "node": "UpgMiniMagoBtn", "max": 4, "base_text": "+1 Mini Mago"},
	{"id": "arbusto", "node": "UpgArbustoBtn", "max": 4, "base_text": "+1 Pai do verde e verde"},
	{"id": "dash", "node": "UpgDashBtn", "max": 4, "base_text": "+1 Deslizando"},
	{"id": "esquivando", "node": "UpgEsquivandoBtn", "max": 4, "base_text": "+1 Esquivando"},
	{"id": "fenda", "node": "UpgFendaBtn", "max": 4, "base_text": "+1 Fenda"},
	{"id": "adrenalina", "node": "UpgAdrenalinaBtn", "max": 4, "base_text": "+1 Adrenalina"},
]


func _ready() -> void:
	# Botões do dev panel não devem capturar foco — senão Espaço/Enter
	# re-aciona o último clicado (ex: usuário aperta espaço pra dashar e
	# o botão "+1 Dash" recebe input e re-aplica o upgrade).
	_disable_focus_on_all_buttons(self)
	$Content/Scroll/VBox/EnemySection/EnemyContent/MonkeyBtn.pressed.connect(_spawn.bind("monkey"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/MageBtn.pressed.connect(_spawn.bind("mage"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/SummonerBtn.pressed.connect(_spawn.bind("summoner_mage"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/StoneCubeBtn.pressed.connect(_spawn.bind("stone_cube"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/FireMageBtn.pressed.connect(_spawn.bind("fire_mage"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/IceMageBtn.pressed.connect(_spawn.bind("ice_mage"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/ElectricMageBtn.pressed.connect(_spawn.bind("electric_mage"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/DarkBallBtn.pressed.connect(_spawn.bind("dark_ball"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/InsectBtn.pressed.connect(_spawn.bind("insect"))
	$Content/Scroll/VBox/EnemySection/EnemyContent/Burst10MonkeyBtn.pressed.connect(_spawn_burst_monkeys)
	# Stats (manipulação de player/world) — agora na UtilityBar top-left.
	$UtilityBar/Row/ResetHpBtn.pressed.connect(_reset_player_hp)
	$UtilityBar/Row/ClearBtn.pressed.connect(_clear_enemies)
	$UtilityBar/Row/AddGoldBtn.pressed.connect(_add_test_gold)
	$UtilityBar/Row/OpenShopBtn.pressed.connect(_open_shop_directly)
	$UtilityBar/Row/OpenShopJokerBtn.pressed.connect(_open_shop_with_joker)
	# Estruturas e pets.
	$Content/Scroll/VBox/EstruturasSection/EstruturasContent/SpawnTowerBtn.pressed.connect(_spawn_tower_at_player)
	_add_structure_spawn_buttons()
	$Content/Scroll/VBox/EstruturasSection/EstruturasContent/SpawnClaudioDruidaBtn.pressed.connect(_spawn_claudio_druida_at_player)
	# Conecta todos os botões de upgrade via UPGRADE_BTNS (find_child recursivo).
	for entry in UPGRADE_BTNS:
		var btn := _upgrade_btn(entry["node"]) as Button
		if btn != null:
			btn.pressed.connect(_apply_upgrade.bind(entry["id"]))
	# Controles de wave (agora na WaveBar bottom-left, sempre visível).
	$WaveBar/Row/StartWavesBtn.pressed.connect(_simulate_wave.bind(1))
	$WaveBar/Row/FinishWaveBtn.pressed.connect(_finish_current_wave)
	$WaveBar/Row/Wave7Btn.pressed.connect(_simulate_wave.bind(7))
	$WaveBar/Row/Wave14Btn.pressed.connect(_simulate_wave.bind(14))
	$WaveBar/Row/Wave21Btn.pressed.connect(_simulate_wave.bind(21))
	# Stats secundários na UtilityBar.
	$UtilityBar/Row/FlushTelemetryBtn.pressed.connect(_flush_telemetry)
	$UtilityBar/Row/PartyModeBtn.pressed.connect(_toggle_party_mode)
	$UtilityBar/Row/RespawnSameUpgradesBtn.pressed.connect(_respawn_same_upgrades)
	$UtilityBar/Row/GodmodeBtn.pressed.connect(_toggle_godmode)
	_refresh_godmode_label()
	$UtilityBar/Row/ClockDropBtn.pressed.connect(_toggle_clock_drop)
	_refresh_clock_drop_label()
	$UtilityBar/Row/EquipDiamanteBtn.pressed.connect(_dev_equip_diamante)
	$UtilityBar/Row/CycleDiamondBtn.pressed.connect(_dev_cycle_diamond)
	$UtilityBar/Row/OpenShopRouletteBtn.pressed.connect(_open_shop_with_roulette)
	# Aplica snapshot de upgrades pendente (se botão "Renascer" foi clicado na
	# run anterior). Defer pra rodar APÓS o player carregar na nova cena.
	_apply_pending_respawn_upgrades.call_deferred()
	_refresh_party_mode_label()
	$Content/Scroll/VBox/MenuBtn.pressed.connect(_back_to_menu)
	# Refresh inicial após o player estar pronto pra ler níveis atuais.
	_refresh_upgrade_buttons.call_deferred()
	# Headers das seções principais (4 categorias + spawn enemy).
	_setup_section($Content/Scroll/VBox/EnemySection/EnemyHeader,
		$Content/Scroll/VBox/EnemySection/EnemyContent, "Spawn enemy")
	_setup_section($Content/Scroll/VBox/UpgPadraoSection/UpgPadraoHeader,
		$Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent, "Upgrades padrao")
	_setup_section($Content/Scroll/VBox/UpgElementaisSection/UpgElementaisHeader,
		$Content/Scroll/VBox/UpgElementaisSection/UpgElementaisContent, "Poderes / Elementais")
	# Sub-seção "Poderes" dentro de Elementais — agrupa os 3 upgrades que destravam
	# skill ativável (Fogo lv3, Chain Lightning lv3, Maldição lv4).
	_setup_section($Content/Scroll/VBox/UpgElementaisSection/UpgElementaisContent/PoderesSubSection/PoderesHeader,
		$Content/Scroll/VBox/UpgElementaisSection/UpgElementaisContent/PoderesSubSection/PoderesContent, "Poderes (skills ativas)")
	_setup_section($Content/Scroll/VBox/EstruturasSection/EstruturasHeader,
		$Content/Scroll/VBox/EstruturasSection/EstruturasContent, "Estruturas e pets")
	# Sub-seções dos Upgrades padrão por ramo (ARCO/VIDA/MOV).
	_setup_section($Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent/ArcoSection/ArcoHeader,
		$Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent/ArcoSection/ArcoContent, "Arco / Ataque")
	_setup_section($Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent/VidaSection/VidaHeader,
		$Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent/VidaSection/VidaContent, "Vida / HP")
	_setup_section($Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent/MovSection/MovHeader,
		$Content/Scroll/VBox/UpgPadraoSection/UpgPadraoContent/MovSection/MovContent, "Movimentacao")
	# Toggle principal: dropup do Content inteiro.
	$MainToggle.pressed.connect(_on_main_toggle)


func _on_main_toggle() -> void:
	var content: Control = $Content
	content.visible = not content.visible
	$MainToggle.text = "DEV MODE ▼" if content.visible else "DEV MODE ▲"
	if content.visible:
		_refresh_upgrade_buttons()


func _setup_section(header: Button, content: Control, label: String) -> void:
	header.text = ("[-] " if content.visible else "[+] ") + label
	header.pressed.connect(func() -> void:
		content.visible = not content.visible
		header.text = ("[-] " if content.visible else "[+] ") + label
	)


func _spawn(type_key: String) -> void:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm == null or not wm.has_method("spawn_enemy_at"):
		if type_key == "insect":
			_spawn_insect_direct()
		return
	var pos := _spawn_position()
	if type_key == "insect":
		_spawn_insect_direct(pos)
		return
	wm.spawn_enemy_at(type_key, pos)


func _spawn_burst_monkeys() -> void:
	# Spawna 10 macacos distribuídos em 3 spawn points aleatórios — útil pra
	# testar comportamento de horda (anti-clumping, separation, atk speed dos
	# aliados etc).
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm == null or not wm.has_method("spawn_burst"):
		return
	wm.spawn_burst("monkey", 10, 3)


func _spawn_insect_direct(pos: Vector2 = Vector2.INF) -> void:
	var insect_scene: PackedScene = load("res://scenes/enemies/insect_enemy.tscn")
	if insect_scene == null:
		return
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	var insect := insect_scene.instantiate()
	world.add_child(insect)
	insect.global_position = pos if pos != Vector2.INF else _spawn_position()


func _spawn_position() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return Vector2.ZERO
	var angle: float = randf() * TAU
	return player.global_position + Vector2(cos(angle), sin(angle)) * SPAWN_OFFSET_DISTANCE


func _reset_player_hp() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("reset_hp"):
		player.reset_hp()


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e):
			e.queue_free()


func _back_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _simulate_wave(target_wave: int) -> void:
	# Limpa horda atual e força wave_manager a iniciar a wave alvo. Bypass
	# completo das waves anteriores. Útil pra testar bosses ou waves específicas.
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm == null or not wm.has_method("dev_start_wave"):
		return
	wm.dev_start_wave(target_wave)


func _finish_current_wave() -> void:
	# Mata todos os enemies e força _finish_wave → vai pro shop. Só funciona
	# se uma wave estiver ativa.
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm == null or not wm.has_method("dev_finish_wave"):
		return
	wm.dev_finish_wave()


func _open_shop_directly() -> void:
	# Abre o shop standalone (não bloqueia o jogo). Útil pra testar UI sem terminar wave.
	var shop_scene: PackedScene = load("res://scenes/ui/wave_shop.tscn")
	if shop_scene == null:
		return
	# Evita instâncias duplicadas se já tem um shop aberto.
	for n in get_tree().current_scene.get_children():
		if n.scene_file_path == "res://scenes/ui/wave_shop.tscn":
			n.queue_free()
			return
	var shop = shop_scene.instantiate()
	get_tree().current_scene.add_child(shop)
	# Quando fechar, só remove (não tem wave pra continuar).
	if shop.has_signal("closed"):
		shop.closed.connect(func() -> void:
			if is_instance_valid(shop):
				shop.queue_free()
		)


func _open_shop_with_joker() -> void:
	# Força a carta "Último Desejo" a aparecer no próximo roll de upgrade slots
	# e abre o shop. Reset do joker_used pra carta poder ser comprada mesmo se
	# o player já usou nesta run. Útil pra testar a feature sem depender de RNG
	# ou de ter itens compráveis na shop atual.
	GameState.dev_force_joker_next_shop = true
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "joker_used" in player:
		player.joker_used = false
	_open_shop_directly()


func _add_test_gold() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("add_gold"):
		player.add_gold(50)


func _flush_telemetry() -> void:
	# Força flush do buffer da telemetria (dev: em debug build, eventos só
	# saem manualmente). Print no Output mostra resultado do POST.
	if has_node("/root/Telemetry"):
		var t: Node = get_node("/root/Telemetry")
		if t.has_method("flush_now"):
			t.flush_now()
			print("[dev] Telemetry.flush_now() called")
		else:
			print("[dev] Telemetry has no flush_now() method")
	else:
		print("[dev] /root/Telemetry not found")


func _toggle_party_mode() -> void:
	# Liga/desliga o override do BirthdayEvent. Quando ON, qualquer player vê
	# chapéu e fireworks. Useful pra testar sem precisar mudar data/nick.
	BirthdayEvent.dev_force_active = not BirthdayEvent.dev_force_active
	_refresh_party_mode_label()
	# Re-aplica chapéu no player vivo (se houver). Preview no skin menu /
	# StatsCard atualiza quando reabrir. Fireworks só spawnam ao entrar
	# main_menu ou shop — toggle no meio do jogo não dispara.
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("_apply_birthday_hat"):
		player._apply_birthday_hat()
	# Confetti autoload reage ao toggle pra ligar/desligar emission ao vivo.
	if has_node("/root/Confetti"):
		var c: Node = get_node("/root/Confetti")
		if c.has_method("refresh_active_state"):
			c.refresh_active_state()
	print("[dev] Party mode: ", "ON" if BirthdayEvent.dev_force_active else "OFF")


func _refresh_party_mode_label() -> void:
	var btn := $UtilityBar/Row/PartyModeBtn as Button
	if btn != null:
		btn.text = "🎉 Festa: ON" if BirthdayEvent.dev_force_active else "🎉 Festa: OFF"


func _spawn_tower_at_player() -> void:
	_spawn_structure_at_player("res://scenes/world/structures/arrow_tower.tscn")


# Um botão "Spawn <estrutura>" por estrutura nova do catálogo, logo abaixo do
# "Spawn Torre" (duplica o botão pra herdar fonte/tamanho, sem os sinais).
func _add_structure_spawn_buttons() -> void:
	var box: Node = $Content/Scroll/VBox/EstruturasSection/EstruturasContent
	var template: Button = box.get_node("SpawnTowerBtn")
	var at: int = template.get_index() + 1
	for e in StructureCatalog.ENTRIES:
		if String(e["id"]) == "arrow_tower":
			continue
		var b := template.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Button
		b.name = "Spawn_" + String(e["id"])
		b.text = "Spawn " + tr(String(e["name"]))
		b.pressed.connect(_spawn_structure_at_player.bind(String(e["scene"])))
		box.add_child(b)
		box.move_child(b, at)
		at += 1


func _spawn_structure_at_player(scene_path: String) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	var scene: PackedScene = load(scene_path)
	if scene == null:
		return
	var inst := scene.instantiate()
	world.add_child(inst)
	inst.global_position = player.global_position + Vector2(48, 0)
	# Registra no wave_manager pra que a estrutura seja rastreada igual uma comprada
	# no shop: respawna entre waves, é estocada na wave 14 (Duskrose) e volta
	# automaticamente na wave 15.
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm != null and wm.has_method("register_structure"):
		wm.register_structure(scene_path, inst.global_position, inst)


func _spawn_claudio_druida_at_player() -> void:
	# apply_upgrade("claudio_druida") já cuida do level up + spawn (player gerencia
	# o ciclo de vida nativo agora — não passa mais pelo wave_manager).
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("apply_upgrade"):
		player.apply_upgrade("claudio_druida")


# IDs de todos os upgrades trackados pelo player.get_upgrade_count — usado pra
# fazer snapshot completo no respawn (inclui claudio_druida que não está em
# UPGRADE_BTNS porque tem botão de spawn próprio).
const _ALL_UPGRADE_IDS: Array[String] = [
	"hp", "armor", "damage", "perfuracao", "spectral_arrow", "attack_speed", "multi_arrow",
	"double_arrows", "chain_lightning", "move_speed", "life_steal",
	"fire_arrow", "curse_arrow", "ice_arrow", "stone_arrow", "tide_arrow", "claudio_druida", "leno", "tilisko",
	"capivara_joe", "ting", "arbusto", "mini_mago", "gold_magnet",
	"dash", "esquivando", "fenda", "adrenalina", "ricochet_arrow", "graviton", "boomerang",
	"tiger_claws", "critical_chance",
]


func _toggle_godmode() -> void:
	GameState.dev_godmode = not GameState.dev_godmode
	_refresh_godmode_label()


func _refresh_godmode_label() -> void:
	var btn: Button = $UtilityBar/Row/GodmodeBtn
	if btn == null:
		return
	if GameState.dev_godmode:
		btn.text = "Vida Infinita: ON"
		btn.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5, 1))
	else:
		btn.text = "Vida Infinita: OFF"
		btn.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65, 1))


func _open_shop_with_roulette() -> void:
	# Força a carta "Roleta Elemental" no próximo shop e abre. Garante um elemental
	# no L3 (se o player não tiver nenhum, dá Fogo até o L3) pra a troca ter efeito.
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("apply_upgrade") and player.has_method("get_upgrade_count"):
		var has_elem: bool = false
		for eid in ["fire_arrow", "curse_arrow", "chain_lightning", "ice_arrow", "stone_arrow"]:
			if int(player.get_upgrade_count(eid)) > 0:
				has_elem = true
				break
		if not has_elem:
			for i in 3:
				player.apply_upgrade("fire_arrow")
	GameState.dev_force_roulette_next_shop = true
	_open_shop_directly()


func _toggle_clock_drop() -> void:
	# Força o Relógio de Reset a dropar SEMPRE (100%, ignora o gate de skill) —
	# pra testar o pickup/SFX/reset sem depender do RNG de 4%.
	GameState.dev_clock_always_drop = not GameState.dev_clock_always_drop
	_refresh_clock_drop_label()


func _refresh_clock_drop_label() -> void:
	var btn: Button = $UtilityBar/Row/ClockDropBtn
	if btn == null:
		return
	if GameState.dev_clock_always_drop:
		btn.text = "Relógio 100%: ON"
		btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.4, 1))
	else:
		btn.text = "Relógio 100%: OFF"
		btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5, 1))


func _respawn_same_upgrades() -> void:
	# Snapshot dos upgrades atuais do player → guarda em GameState (persiste
	# entre cenas) → recarrega main.tscn. Dev panel da nova run aplica o
	# snapshot via _apply_pending_respawn_upgrades.
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("get_upgrade_count"):
		return
	var snapshot: Dictionary = {}
	for upgrade_id in _ALL_UPGRADE_IDS:
		var lvl: int = player.get_upgrade_count(upgrade_id)
		if lvl > 0:
			snapshot[upgrade_id] = lvl
	GameState.pending_respawn_upgrades = snapshot
	get_tree().reload_current_scene()


func _apply_pending_respawn_upgrades() -> void:
	if GameState.pending_respawn_upgrades.is_empty():
		return
	# Espera o player aparecer no tree (até 60 frames ~= 1s a 60fps). Yield com
	# await pra não bloquear o frame nem causar loop infinito de call_deferred.
	var player: Node = null
	for attempt in 60:
		player = get_tree().get_first_node_in_group("player")
		if player != null and player.has_method("apply_upgrade"):
			break
		await get_tree().process_frame
	if player == null or not player.has_method("apply_upgrade"):
		# Player nunca apareceu — limpa pra não vazar pra próxima run.
		GameState.pending_respawn_upgrades.clear()
		return
	var snapshot: Dictionary = GameState.pending_respawn_upgrades.duplicate()
	GameState.pending_respawn_upgrades.clear()
	for upgrade_id in snapshot.keys():
		var target_level: int = int(snapshot[upgrade_id])
		for i in target_level:
			player.apply_upgrade(upgrade_id)
	_refresh_upgrade_buttons()


func _apply_upgrade(upgrade_id: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("apply_upgrade"):
		return
	# Bloqueio defensivo: mesmo que o botão estivesse habilitado por bug,
	# não passa o limite de nível.
	for entry in UPGRADE_BTNS:
		if entry["id"] == upgrade_id:
			var current: int = 0
			if player.has_method("get_upgrade_count"):
				current = player.get_upgrade_count(upgrade_id)
			if current >= int(entry["max"]):
				return
			break
	player.apply_upgrade(upgrade_id)
	_last_upgrade_id = upgrade_id
	_refresh_upgrade_buttons()


func _unhandled_input(event: InputEvent) -> void:
	# Z (no dev mode) = re-aplica a última compra. Acelera testes — não precisa
	# voltar ao painel a cada iteração.
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_Z:
		if _last_upgrade_id != "":
			_apply_upgrade(_last_upgrade_id)
			get_viewport().set_input_as_handled()


func _disable_focus_on_all_buttons(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_NONE
	for child in node.get_children():
		_disable_focus_on_all_buttons(child)


func _upgrade_btn(node_name: String) -> Button:
	# Busca recursiva — upgrades estão divididos entre UpgPadraoSection (com
	# sub-VBoxes Arco/Vida/Mov) e UpgElementaisSection. Subimos pra raiz do VBox
	# pra um único find_child cobrir tudo.
	var root: Node = $Content/Scroll/VBox
	var found: Node = root.find_child(node_name, true, false)
	return found as Button


var _dev_diamond_idx: int = -1


func _dev_equip_diamante() -> void:
	# Equipa o diamante_primeira_classe sem depender de unlock real (dev mode).
	var eq: Array = InventoryItems.get_equipped()
	if not ("diamante_primeira_classe" in eq):
		eq.append("diamante_primeira_classe")
		InventoryItems.set_equipped(eq)
	var p := get_tree().get_first_node_in_group("player")
	if p != null and "_has_diamante" in p:
		p._has_diamante = true
	print("[dev] Diamante equipado")


func _dev_cycle_diamond() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not p.has_method("dev_set_diamond_upgrade"):
		return
	_dev_diamond_idx = (_dev_diamond_idx + 1) % p.DIAMOND_ELIGIBLE.size()
	var id: String = p.DIAMOND_ELIGIBLE[_dev_diamond_idx]
	p.dev_set_diamond_upgrade(id)
	$UtilityBar/Row/CycleDiamondBtn.text = "Diamante: " + id


func _refresh_upgrade_buttons() -> void:
	# Atualiza visibilidade (sub-níveis aparecem só depois do pré-requisito) +
	# disabled state (atingiu o max) + texto com "[X/Y]" ou "[máx]".
	var player := get_tree().get_first_node_in_group("player")
	for entry in UPGRADE_BTNS:
		var btn := _upgrade_btn(entry["node"])
		if btn == null:
			continue
		var current: int = 0
		if player != null and player.has_method("get_upgrade_count"):
			current = player.get_upgrade_count(entry["id"])
		# Visibilidade depende do pré-requisito (e.g., dash_cooldown precisa de dash).
		var visible: bool = true
		if entry.has("requires"):
			var req_id: String = entry["requires"]
			var req_lvl: int = 0
			if player != null and player.has_method("get_upgrade_count"):
				req_lvl = player.get_upgrade_count(req_id)
			visible = req_lvl > 0
		btn.visible = visible
		var max_level: int = int(entry["max"])
		var maxed: bool = current >= max_level
		btn.disabled = maxed
		var base_text: String = entry["base_text"]
		if max_level >= INF_LEVEL:
			btn.text = "%s [%d]" % [base_text, current]
		elif maxed:
			btn.text = "%s [max %d]" % [base_text, max_level]
		else:
			btn.text = "%s [%d/%d]" % [base_text, current, max_level]
