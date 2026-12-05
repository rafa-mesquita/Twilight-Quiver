class_name SkinLoadout
extends RefCounted

# Helper estático pra ler/salvar a skin equipada do user://settings.cfg.
# Loadout é Dictionary[StringName -> SkinPart]. Slot ausente = sem peça.
#
# Auto-discovery: escaneia assets/player/<slot_dir>/*.png em runtime.
# Pra adicionar variantes: drop o PNG na pasta certa, aparece automático na UI.
#
# Sistema de unlock baseado em quests (ver SKIN_QUESTS abaixo). Cada quest
# tem um tipo + valor + label + flag hidden. Stats persistentes em [progress]
# guardam o progresso entre runs.

const _SETTINGS_PATH: String = "user://settings.cfg"
const _SECTION: String = "skin"
const _PROGRESS_SECTION: String = "progress"

const BASE_M := &"m"
const BASE_F := &"f"
const GOLDEN_GIRL := "Golden_Girl"
const GOLDEN_GIRL_BODY := "Default"
const GOLDEN_GIRL_GOLD_TARGET := 1000
const PER_BASE_SLOTS: Array[StringName] = [&"body", &"shirt", &"legs", &"alfaja"]

# Slots existentes. Ordem importa só na UI (de cima pra baixo).
const SLOTS: Array[StringName] = [
	&"body", &"legs", &"shirt", &"alfaja", &"cape", &"quiver", &"hair", &"bow"
]
# Slots que aceitam "Nenhum" (jogador pode remover).
const REMOVABLE_SLOTS: Array[StringName] = [&"hair", &"cape", &"shirt", &"alfaja", &"legs"]

# Mapeia slot interno → pasta em assets/player/.
const SLOT_TO_DIR: Dictionary = {
	&"body":   "skin",
	&"legs":   "legs",
	&"shirt":  "shirt",
	&"alfaja": "alfaja",
	&"cape":   "cape",
	&"quiver": "quiver",
	&"hair":   "hair",
	&"bow":    "bow",
}

const DEFAULT_PREFERENCES: Dictionary = {
	&"body":   "Default",
	&"legs":   "Default",
	&"shirt":  "Default",
	&"alfaja": "",
	&"cape":   "Default",
	&"quiver": "Default",
	&"hair":   "Default",
	&"bow":    "Default",
}
const FOREST_ARCHER_PARTS := {
	&"hair": "Forest_Archer", &"cape": "Forest_Archer",
	&"shirt": "Forest_Archer", &"legs": "Forest_Archer",
}
const DEFAULT_PREFERENCES_BY_BASE: Dictionary = {BASE_M: {}, BASE_F: FOREST_ARCHER_PARTS}
const KIT_PART_OVERRIDE_F: Dictionary = {
	"Default": FOREST_ARCHER_PARTS,
	"Gingerale": {&"body": "Default"},
	"Red_Velvet": {&"body": "Default"},
	GOLDEN_GIRL: {&"body": GOLDEN_GIRL_BODY},
}
# Estas peças femininas já têm caminhos usados por cenas, saves e fontes Aseprite.
const FEMALE_LEGACY_PARTS := ["Forest_Archer", "Maid"]
const REUSED_GEAR := ["Default", "Gingerale", "Red_Velvet"]
# As texturas e os saves usam os nomes antigos. Cada kit feminino tem sua própria conquista.
const FEMALE_VARIANT_IDS := {"Gingerale": "Honey", "Red_Velvet": "Cheesecake"}

# Override de peça por kit + slot. Permite kits partilharem peças idênticas sem
# duplicar PNGs. Formato: { kit_display_name: { slot: part_display_name } }.
#  - body de "Linked"/"Rosa_Onyx" resolve pra "Linked_Pink" (mesmo tom de pele).
#  - arco+aljava de "Hawk"/"Skeleton" resolvem pra "Hawk_Skeleton" — peça única,
#    aparece como UM card nas abas Arco/Aljava em vez de dois iguais.
#  - body de "Hawk"/"Destiny" resolve pra "Hawk_Destiny" (corpo idêntico). As
#    PERNAS são próprias de cada um (diferentes). Destiny NÃO tem bow/quiver
#    próprios → caem no Default (preenchimento do kit).
const KIT_PART_OVERRIDE: Dictionary = {
	"Linked":    {&"body": "Linked_Pink"},
	"Rosa_Onyx": {&"body": "Linked_Pink"},
	"Hawk":      {&"bow": "Hawk_Skeleton", &"quiver": "Hawk_Skeleton", &"body": "Hawk_Destiny"},
	"Skeleton":  {&"bow": "Hawk_Skeleton", &"quiver": "Hawk_Skeleton"},
	"Destiny":   {&"body": "Hawk_Destiny"},
	# Warrior e Patriota compartilham o MESMO corpo/rosto (a cor de pele "Green_Eyes").
	# Patriota tem o resto próprio; Warrior compartilha arco/aljava/capa+máscara
	# com a Sputnik (peça única "Sputnik_Warrior").
	"Warrior":   {&"body": "Green_Eyes", &"bow": "Sputnik_Warrior", &"quiver": "Sputnik_Warrior", &"cape": "Sputnik_Warrior"},
	"Patriota":  {&"body": "Green_Eyes"},
	# Sputnik: legs/shirt/hair próprios; corpo/rosto = Default (NÃO tem corpo próprio,
	# pra não aparecer um "corpo Sputnik" gateado na aba Corpo); arco/aljava/capa+
	# máscara vêm da peça partilhada "Sputnik_Warrior".
	"Sputnik":   {&"body": "Default", &"bow": "Sputnik_Warrior", &"quiver": "Sputnik_Warrior", &"cape": "Sputnik_Warrior"},
	# Nautica: legs/shirt/quiver/cape/hair/bow próprios; corpo/rosto = Default
	# (cor de pele default, sem corpo próprio gateado na aba Corpo).
	"Nautica":   {&"body": "Default"},
	# Pirata: legs/shirt/quiver/cape(barba)/hair(tricórnio+bandana+tapa-olho)/bow
	# próprios; corpo/rosto = Default (pele padrão).
	"Pirata":    {&"body": "Default"},
	# World_Cup: legs/shirt/quiver/cape/hair/bow próprios; corpo/rosto = a cor de
	# pele do Hawk_Destiny (pedido do user).
	"World_Cup": {&"body": "Hawk_Destiny"},
	# Bluey e Ghostly dividem o MESMO cabelo branco (peça "Bluey_Ghostly").
	"Bluey":     {&"hair": "Bluey_Ghostly"},
	"Ghostly":   {&"hair": "Bluey_Ghostly"},
	# Urban e Noturno dividem o MESMO corpo/rosto (peça "Urban_Noturno"), mesmo
	# motivo do Hawk_Destiny: um card só na aba Corpo.
	"Urban":     {&"body": "Urban_Noturno"},
	"Noturno":   {&"body": "Urban_Noturno"},
}

# Peças PARTILHADAS entre kits (resolvidas via KIT_PART_OVERRIDE), NÃO kits
# próprios. Mesmo ocupando >= _KIT_MIN_SLOTS slots, não listam como card de kit.
const SHARED_PART_NAMES: Array[String] = ["Hawk_Skeleton", "Hawk_Destiny", "Sputnik_Warrior", "Forest_Archer"]

# Peças que são VARIAÇÃO de um kit (ex: máscaras alternativas do Ghostly). Não têm
# quest própria (senão o toast de unlock dispararia uma vez por variação): liberam
# junto com o kit e mostram a quest dele no tooltip.
const PART_VARIANT_OF: Dictionary = {
	"Ghostly_Verde": "Ghostly",
	"Ghostly_Branca": "Ghostly",
}

# Migração de display_names salvos (saves antigos) → nome atual, por slot.
#  - body "Linked" virou "Linked_Pink".
#  - arco/aljava "Hawk" e "Skeleton" viraram a peça partilhada "Hawk_Skeleton".
#  - "Terracota" foi renomeada pra "Earthy" (todas as peças do kit).
const PART_NAME_MIGRATIONS: Dictionary = {
	&"body":   {"Linked": "Linked_Pink", "Terracota": "Earthy", "Hawk": "Hawk_Destiny", "Destiny": "Hawk_Destiny", "Warrior": "Green_Eyes", "Urban": "Urban_Noturno"},
	&"legs":   {"Terracota": "Earthy"},
	&"shirt":  {"Terracota": "Earthy"},
	&"cape":   {"Terracota": "Earthy", "Warrior": "Sputnik_Warrior"},
	&"quiver": {"Hawk": "Hawk_Skeleton", "Skeleton": "Hawk_Skeleton", "Terracota": "Earthy", "Warrior": "Sputnik_Warrior"},
	&"hair":   {"Terracota": "Earthy", "Bluey": "Bluey_Ghostly"},
	&"bow":    {"Hawk": "Hawk_Skeleton", "Skeleton": "Hawk_Skeleton", "Terracota": "Earthy", "Warrior": "Sputnik_Warrior"},
}

# ---------- Quest config ----------
# Cada chave é o display_name da skin (PNG filename sem extensão).
# Skins não listadas aqui NÃO têm quest = sempre desbloqueadas.
#
# Tipos de quest suportados:
#   wave_reached    — alcançar raid X (max_wave_reached >= value)
#   enemies_killed  — matar X inimigos no total (enemies_killed_total >= value)
#   dmg_dealt       — causar X dano no total (dmg_dealt_total >= value)
#   runs_completed  — completar X runs (morrer X vezes; runs_completed >= value)
#   no_damage_run   — completar X runs sem tomar dano (runs_no_damage >= value)
#   boss_killed     — matar boss específico (value=boss_id, ex: "mage_monkey")
#   armor_lv5       — comprar Armadura até o Lv5 em alguma run (flag persistente)
#   long_mage_kill  — matar um mago longe (>= 350px) com flecha perfurante (flag)
#   no_arrow_round  — passar de um round sem disparo manual de flecha (flag)
#   tide_vulnerable_kills — matar X inimigos vulneráveis pela Fúria da Maré (debuff ativo)
#   dark_ball_kills — eliminar X Dark Balls (acumulado entre runs)
#   bat_kills       — eliminar X morcegos (acumulado entre runs)
#   bats_cursed     — transformar X morcegos em aliados NUMA MESMA run (stat = recorde/máximo)
#   gold_hoard      — ter X de ouro em mãos AO MESMO TEMPO numa run (stat = recorde/máximo)
#   gold_collected  — ganhar X de ouro numa única run, incluindo ouro que já foi gasto
#   shop_petals    — NÃO desbloqueável por gameplay: comprada na loja por pétalas
#                     (loja ainda não existe; fica como easter egg locked por enquanto)
#
# Pra adicionar novo type: adicione um case em _is_quest_satisfied(),
# adicione tracking em record_run() se for stat novo.
#
# `hidden`: se true, skin só aparece na UI depois de desbloqueada (surpresa).
# Se false (default), aparece com label da quest enquanto não desbloqueada.
const SKIN_QUESTS: Dictionary = {
	"Honey": {
		"type": "started_with_three_items", "value": 1, "label": "PLAYER_QUEST_HONEY", "hidden": false,
	},
	"Cheesecake": {
		"type": "enemy_hearts_collected", "value": 50, "label": "PLAYER_QUEST_CHEESECAKE", "hidden": false,
	},
	"Ashen": {
		"type": "cleared_w4_without_upgrades", "value": 1, "label": "PLAYER_QUEST_ASHEN", "hidden": false,
	},
	"Picked": {
		"type": "itemless_duo_victory", "value": 1, "label": "PLAYER_QUEST_PICKED", "hidden": false,
	},
	"Red_Velvet": {
		"type": "wave_reached",
		"value": 10,
		# `label` é uma translation key — exibida via tr() em skin_select.gd e hud.gd.
		"label": "PLAYER_QUEST_RED_VELVET",
		"hidden": false,
	},
	"Gingerale": {
		"type": "enemies_killed",
		"value": 3000,
		"label": "PLAYER_QUEST_GINGERALE",
		"hidden": false,
	},
	"Bluey": {
		"type": "boss_killed",
		"value": "mage_monkey",
		"label": "PLAYER_QUEST_BLUEY",
		"hidden": false,
	},
	"Linked": {
		"type": "monkeys_cursed",
		"value": 200,
		"label": "PLAYER_QUEST_LINKED",
		"hidden": false,
	},
	"Hawk": {
		# Passar das waves 1, 2 e 3 sem tomar NENHUM dano (flag setada no fim da
		# wave 3 se o dano acumulado da run for 0).
		"type": "flawless_w3",
		"value": 1,
		"label": "PLAYER_QUEST_HAWK",
		"hidden": false,
	},
	"Rosa_Onyx": {
		"type": "boss_killed",
		"value": "duskrose",
		"label": "PLAYER_QUEST_ROSA_ONYX",
		"hidden": false,
	},
	"Earthy": {
		"type": "stun_seconds",
		"value": 1000,
		"label": "PLAYER_QUEST_EARTHY",
		"hidden": false,
	},
	"Skeleton": {
		"type": "elemental_l4",
		"value": 1,
		"label": "PLAYER_QUEST_SKELETON",
		"hidden": false,
	},
	"Urban": {
		# Usar skills ativáveis (Q elemental OU espaço: dash/esquivando) 500 vezes.
		"type": "active_skills_used",
		"value": 500,
		"label": "PLAYER_QUEST_URBAN",
		"hidden": false,
	},
	"Destiny": {
		# Derrotar os DOIS bosses da Raid 21 (confronto duplo). A raid 21 só
		# termina com os dois mortos → o wave_manager reporta "raid21" via
		# notify_boss_killed ao concluir a wave (mesma engrenagem do boss_killed).
		"type": "boss_killed",
		"value": "raid21",
		"label": "PLAYER_QUEST_DESTINY",
		"hidden": false,
	},
	"Warrior": {
		# Comprar o status de Armadura até o Lv5 em alguma run (flag persistente,
		# setada no record_run quando armor_level >= 5 no death).
		"type": "armor_lv5",
		"value": 1,
		"label": "PLAYER_QUEST_WARRIOR",
		"hidden": false,
	},
	"Patriota": {
		# Tema futebol americano ("lançamento longo"): matar um mago a longa
		# distância (>= 350px, além do alcance da flecha normal) com flecha
		# PERFURANTE do player. Flag persistente setada no arrow.gd via
		# notify_long_mage_kill → record_run.
		"type": "long_mage_kill",
		"value": 1,
		"label": "PLAYER_QUEST_PATRIOTA",
		"hidden": false,
	},
	"Sputnik": {
		# Passar de um round (qualquer wave >= 1) sem disparar NENHUMA flecha pelo
		# botão do mouse. Skills (garra/boomerang/dash) são livres — o auto-ataque
		# do dash NÃO conta como disparo manual. Flag persistente setada no
		# wave_manager._finish_wave via stats_no_arrow_round → record_run.
		"type": "no_arrow_round",
		"value": 1,
		"label": "PLAYER_QUEST_SPUTNIK",
		"hidden": false,
	},
	"Nautica": {
		# Eliminar 500 inimigos que estavam VULNERÁVEIS pela Fúria da Maré
		# (debuff TideVulnerability ativo) no momento da morte — qualquer fonte de
		# kill conta. Contado em player.notify_enemy_killed(enemy) → run stat
		# "tide_vulnerable_kills" → record_run acumula em STAT_TIDE_KILLS.
		"type": "tide_vulnerable_kills",
		"value": 500,
		"label": "PLAYER_QUEST_NAUTICA",
		"hidden": false,
	},
	"Ghostly": {
		# Eliminar 100 Dark Balls, por qualquer fonte de kill. Contado em
		# player.notify_enemy_killed(enemy) (grupo "dark_ball") → run stat
		# "dark_ball_kills" → record_run acumula em STAT_DARK_BALL_KILLS.
		# As máscaras Ghostly_Verde/Ghostly_Branca liberam junto (PART_VARIANT_OF).
		"type": "dark_ball_kills",
		"value": 100,
		"label": "PLAYER_QUEST_GHOSTLY",
		"hidden": false,
	},
	"Pirata": {
		# "Baú cheio": ter 150 de ouro guardado ao mesmo tempo numa run. Pico
		# rastreado no player.add_gold (stats_max_gold_held) → run stat
		# "max_gold_held" → record_run guarda o MAIOR em STAT_GOLD_HOARD (não soma).
		"type": "gold_hoard",
		"value": 150,
		"label": "PLAYER_QUEST_PIRATA",
		"hidden": false,
	},
	GOLDEN_GIRL: {
		"type": "gold_collected",
		"value": GOLDEN_GIRL_GOLD_TARGET,
		"label": "PLAYER_QUEST_GOLDEN_GIRL",
		"hidden": false,
	},
	"Noturno": {
		# Eliminar 50 morcegos (saem do poço), por qualquer fonte de kill. Contado em
		# player.notify_enemy_killed(enemy) (grupo "bat") → run stat "bat_kills" →
		# record_run acumula em STAT_BAT_KILLS.
		"type": "bat_kills",
		"value": 50,
		"label": "PLAYER_QUEST_NOTURNO",
		"hidden": false,
	},
	"Conde": {
		# Transformar 5 morcegos em aliados (Maldição) numa única run — NÃO acumula
		# entre runs (decisão do Rafa). Contado em CurseAllyHelper.convert_to_ally →
		# player.notify_bat_cursed → run stat "bats_cursed" → record_run guarda o
		# MAIOR em STAT_BATS_CURSED (não soma).
		"type": "bats_cursed",
		"value": 5,
		"label": "PLAYER_QUEST_CONDE",
		"hidden": false,
	},
	"World_Cup": {
		# Skin de loja (comprada por pétalas). A loja ainda não existe, então fica
		# bloqueada como easter egg — o tipo shop_petals nunca satisfaz por gameplay.
		# Quando a loja/pétalas existirem, trocar por um unlock real.
		"type": "shop_petals",
		"value": 1,
		"label": "PLAYER_QUEST_WORLD_CUP",
		"hidden": false,
	},
	"Maid": {
		"type": "shop_petals",
		"value": 1,
		"label": "PLAYER_QUEST_SHOP_PETALS",
		"hidden": false,
	},
	"Red_Hair": {
		# Peca de cabelo vendida na loja por petalas.
		"type": "shop_petals",
		"value": 1,
		"label": "PLAYER_QUEST_SHOP_PETALS",
		"hidden": false,
	},
}

# DEV: skins que ficam BLOQUEADAS mesmo em debug build, pra testar a UI de skin
# bloqueada (nome vermelho, "!", tooltip de unlock no hover, preview com filtro
# vermelho leve, botão Salvar travado). Esvaziar ([]) pra desbloquear tudo em
# debug como antes. IGNORADO em release — lá vale a quest real de cada skin.
const DEV_FORCE_LOCKED: Array[String] = []
# DEV: quando true, debug build libera TODAS as skins (atalho pra testar visuais
# sem grindar). Setado FALSE pra testar os UNLOCKS reais no dev — as skins ficam
# bloqueadas até cumprir a quest, igual ao release. Flipar pra true pra voltar ao
# atalho. (Em release sempre vale a quest real, independente disso.)
const DEV_UNLOCK_ALL: bool = true
# DEV: skins que respeitam a quest REAL mesmo com DEV_UNLOCK_ALL=true (o resto
# continua livre no dev). Use pra testar a liberação de skins específicas sem
# relockar tudo. Esvaziar ([]) quando terminar de testar.
const DEV_QUEST_LOCKED: Array[String] = ["Honey", "Cheesecake", "Ashen", "Picked", GOLDEN_GIRL]

# Stats persistentes em [progress]. Chaves usadas pelo sistema.
const STAT_MAX_WAVE: StringName = &"max_wave_reached"
const STAT_KILLS: StringName = &"enemies_killed_total"
const STAT_DMG_DEALT: StringName = &"dmg_dealt_total"
const STAT_RUNS_COMPLETED: StringName = &"runs_completed"
const STAT_RUNS_NO_DAMAGE: StringName = &"runs_no_damage"
const STAT_BOSSES_KILLED_TOTAL: StringName = &"bosses_killed_total"
# Macaquinhos (grupo "monkey") convertidos pelo disparo profano. Acumula
# entre runs — unlock da skin Linked aos 200.
const STAT_MONKEYS_CURSED: StringName = &"monkeys_cursed_total"
# Segundos de stun que o player causa em inimigos, acumulados entre runs
# (qualquer fonte: claudio druida, pedra, terremoto, gelo). Unlock da Earthy.
const STAT_STUN_SECONDS: StringName = &"stun_seconds_total"
# Flag (0/1): jogador já chegou ao Lv4 de QUALQUER elemental (fogo/maldição/
# gelo/pedra) em alguma run. Unlock da skin Skeleton.
const STAT_ELEMENTAL_L4: StringName = &"elemental_l4_reached"
# Quantas skills ativáveis (Q elemental ou espaço: dash/esquivando) o player
# usou no total entre runs. Unlock da skin Urban.
const STAT_ACTIVE_SKILLS: StringName = &"active_skills_used_total"
# Ativações de skill de MOBILIDADE (dash/esquivando/fenda/adrenalina) no total —
# unlock do item Botas Ariscas (75 usos).
const STAT_MOBILITY_USES: StringName = &"mobility_skill_uses_total"
# Flag (0/1): jogador já passou das waves 1, 2 e 3 sem tomar dano em alguma run.
# Unlock da skin Hawk.
const STAT_FLAWLESS_W3: StringName = &"flawless_through_w3"
# Flag (0/1): em alguma run, COMPROU Armadura antes da wave 4 E matou o 1º boss
# (mage_monkey) na mesma run. Unlock do item Capacete Veloz.
const STAT_CAPACETE_VELOZ: StringName = &"capacete_veloz_unlock"
# Flag (0/1): em alguma run, matou o boss da wave 7 (mage_monkey) com >= 2 status de
# HP na mesma run. Unlock do item Essência Vital.
const STAT_ESSENCIA_VITAL: StringName = &"essencia_vital_unlock"
# Flag (0/1): jogador já comprou Armadura até o Lv5 em alguma run. Unlock da skin Warrior.
const STAT_ARMOR_LV5: StringName = &"armor_lv5_reached"
# Flag (0/1): matou um mago longe (>= 350px) com flecha perfurante. Unlock da skin Patriota.
const STAT_LONG_MAGE_KILL: StringName = &"long_mage_kill_done"
# Flag (0/1): jogador já passou de um round sem disparo manual de flecha. Unlock Sputnik.
const STAT_NO_ARROW_ROUND: StringName = &"no_arrow_round_done"
# Total de inimigos mortos enquanto estavam vulneráveis pela Fúria da Maré
# (debuff TideVulnerability ativo). Acumula entre runs — unlock da skin Nautica.
const STAT_TIDE_KILLS: StringName = &"tide_vulnerable_kills_total"
# Total de Dark Balls eliminadas. Acumula entre runs — unlock da skin Ghostly.
const STAT_DARK_BALL_KILLS: StringName = &"dark_ball_kills_total"
# Total de morcegos eliminados. Acumula entre runs — unlock da skin Noturno.
const STAT_BAT_KILLS: StringName = &"bat_kills_total"
# Recorde de morcegos transformados em aliados numa mesma run (MÁXIMO entre runs,
# não soma) — unlock da skin Conde.
const STAT_BATS_CURSED: StringName = &"max_bats_cursed_run"
# Recorde de ouro em mãos ao mesmo tempo (MÁXIMO entre runs, não soma) — unlock Pirata.
const STAT_GOLD_HOARD: StringName = &"max_gold_held"
# Maior total de ouro ganho numa única run — unlock Golden Girl.
const STAT_GOLD_COLLECTED: StringName = &"max_gold_collected_run"
# Vida total curada POR ALIADO (capivara/arbusto). Acumula entre runs — unlock
# do item Adote Mais Um (junto com STAT_ALLY_KILLS).
const STAT_ALLY_HEAL: StringName = &"ally_heal_total"
# Total de inimigos mortos por um Aliado (fontes em InventoryItems.ALLY_KILL_SOURCES).
# Acumula entre runs — unlock do item Adote Mais Um.
const STAT_ALLY_KILLS: StringName = &"ally_kills_total"
# Total de gold gasto (player.spend_gold). Acumula entre runs — unlock do item
# Dividendo Arcano.
const STAT_GOLD_SPENT: StringName = &"gold_spent_total"
# Total de waves limpas (qualquer run). Acumula entre runs — unlock do item
# Estou com Sorte (limpar 1 wave).
const STAT_WAVES_CLEARED: StringName = &"waves_cleared_total"
# Total de compras da carta Roleta Elemental (qualquer run). Unlock do item
# Mestre Elemental (comprar 10x).
const STAT_ROULETTE_BUYS: StringName = &"elemental_roulette_buys_total"
# Total de jokers (Último Desejo) usados (qualquer run). Unlock do Chamado do
# Palhaço (usar 25x).
const STAT_JOKER_USED: StringName = &"joker_used_total"
# Kills do player com HP <= 50% (qualquer run). Unlock do item No Limite.
const STAT_LOW_HP_KILLS: StringName = &"low_hp_kills_total"
# Recorde pessoal: menor tempo efetivo (ms, só combate) até vencer o dual boss
# da wave 21. 0 = nunca venceu. Usado pelo leaderboard "tempo até o 21" enquanto
# o ranking global (backend) não existe.
const STAT_BEST_TIME_W21: StringName = &"best_time_to_w21_ms"
# Set de boss IDs já abatidos (persistente entre runs). Armazenado como string
# CSV no settings.cfg porque ConfigFile só aceita primitivos.
const _KEY_BOSSES_KILLED_SET: String = "bosses_killed_set"
const _KEY_PURCHASED_SKINS: String = "purchased_skins"


# ---------- Loadout (load/save) ----------

static func _base_from_settings(cfg: ConfigFile) -> StringName:
	return BASE_F if str(cfg.get_value(_SECTION, "base", "")) == String(BASE_F) else BASE_M


static func load_base() -> StringName:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	return _base_from_settings(cfg) if cfg.has_section(_SECTION) else BASE_M


static func loadout_base(loadout: Dictionary) -> StringName:
	var body: SkinPart = loadout.get(&"body")
	return BASE_F if body != null and body.base == BASE_F else BASE_M


static func part_fits_slot(part: SkinPart, slot: StringName, base: StringName) -> bool:
	return part == null or (part.slot == slot and part.base == base)


static func load_loadout() -> Dictionary:
	var cfg := ConfigFile.new()
	var has_settings: bool = cfg.load(_SETTINGS_PATH) == OK
	if not has_settings or not cfg.has_section(_SECTION):
		return default_loadout(BASE_M)
	var result: Dictionary = {}
	var base := _base_from_settings(cfg)
	var by_slot := scan_available_parts(base)
	if base == BASE_F and by_slot.get(&"body", []).is_empty():
		base = BASE_M
		by_slot = scan_available_parts(base)
	for slot in SLOTS:
		var saved: String = str(cfg.get_value(_SECTION, String(slot), ""))
		if saved.is_empty():
			continue
		# Migração de saves antigos: nomes renomeados → atuais (por slot).
		var slot_migrations: Dictionary = PART_NAME_MIGRATIONS.get(slot, {})
		if slot_migrations.has(saved):
			saved = String(slot_migrations[saved])
		var parts: Array = by_slot.get(slot, [])
		# Match em 2 etapas pra compat: 1º tenta display_name (formato novo,
		# estável entre builds); 2º tenta resource_path (formato legado pré-fix).
		# Resource_path quebrava em build exportado porque texturas viram .ctex
		# com hash que difere entre builds.
		var matched: SkinPart = null
		for p in parts:
			var part: SkinPart = p
			if not is_unlocked(part):
				continue
			if part.display_name == saved:
				matched = part
				break
		if matched == null:
			for p in parts:
				var part2: SkinPart = p
				if part2.texture != null and part2.texture.resource_path == saved and is_unlocked(part2):
					matched = part2
					break
		if matched != null:
			result[slot] = matched
	# Fill-in: pra qualquer slot ainda vazio que tenha Default disponível,
	# usa Default (resiliente a settings corrompido / migração de versão).
	var defaults := _defaults_for_parts(base, by_slot)
	for slot in SLOTS:
		if result.has(slot):
			continue
		if defaults.has(slot):
			result[slot] = defaults[slot]
			continue
		for p in (by_slot.get(slot, []) as Array):
			var part: SkinPart = p
			if part.display_name == "Default" and is_unlocked(part):
				result[slot] = part
				break
	return result


static func save_loadout(loadout: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	var base := loadout_base(loadout)
	cfg.set_value(_SECTION, "base", String(base))
	for slot in SLOTS:
		var part: SkinPart = loadout.get(slot)
		# Salva display_name (basename do PNG) — estável entre builds. O
		# resource_path do imported .ctex pode mudar e quebrava o load.
		var saved: String = part.display_name if part != null else ""
		if not part_fits_slot(part, slot, base):
			saved = ""
		cfg.set_value(_SECTION, String(slot), saved)
	cfg.save(_SETTINGS_PATH)


static func apply_to(target: Node) -> void:
	var skin: Node = target.get_node_or_null("Skin")
	if skin == null or not skin.has_method("set_part"):
		return
	var loadout: Dictionary = load_loadout()
	for slot in SLOTS:
		var part: SkinPart = loadout.get(slot)
		skin.set_part(slot, part)


static func default_loadout(base: StringName) -> Dictionary:
	return _defaults_for_parts(base, scan_available_parts(base))


static func _defaults_for_parts(base: StringName, by_slot: Dictionary) -> Dictionary:
	var preferences: Dictionary = DEFAULT_PREFERENCES_BY_BASE.get(base, {})
	var loadout: Dictionary = {}
	for slot in SLOTS:
		var preferred: String = preferences.get(slot, DEFAULT_PREFERENCES.get(slot, ""))
		if preferred.is_empty():
			continue
		var parts: Array = by_slot.get(slot, [])
		var match_part: SkinPart = null
		var fallback_part: SkinPart = null
		for p in parts:
			var part: SkinPart = p
			if not is_unlocked(part):
				continue
			if part.display_name == preferred:
				match_part = part
				break
			if part.display_name == "Default" and fallback_part == null:
				fallback_part = part
		if match_part != null:
			loadout[slot] = match_part
		elif fallback_part != null:
			loadout[slot] = fallback_part
	return loadout


static func with_base(loadout: Dictionary, base: StringName) -> Dictionary:
	if loadout_base(loadout) != base:
		return default_loadout(base)
	var result := loadout.duplicate()
	var defaults: Dictionary
	for slot in SLOTS:
		if not part_fits_slot(result.get(slot), slot, base):
			if defaults.is_empty():
				defaults = default_loadout(base)
			result[slot] = defaults.get(slot)
	return result


# ---------- Scan available parts ----------

static func slot_dir_path(slot: StringName, base: StringName) -> String:
	var root := "res://assets/player/fem/" if base == BASE_F else "res://assets/player/"
	return root + String(SLOT_TO_DIR.get(slot, String(slot)))


static func scan_available_parts(base: StringName = BASE_M) -> Dictionary:
	var by_slot: Dictionary = {}
	for slot in SLOTS:
		var by_name := {}
		if base == BASE_F:
			_scan_slot(slot, base, BASE_F, by_name)
		if base == BASE_M or slot not in PER_BASE_SLOTS:
			_scan_slot(slot, base, BASE_M, by_name)
		var parts := by_name.values()
		parts.sort_custom(func(a: SkinPart, b: SkinPart) -> bool:
			return a.display_name.to_lower() < b.display_name.to_lower())
		by_slot[slot] = parts
	return by_slot


static func _scan_slot(slot: StringName, base: StringName, directory_base: StringName, by_name: Dictionary) -> void:
	var path := slot_dir_path(slot, directory_base)
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file in dir.get_files():
		# O PCK pode conter só o .png.import. No editor os dois coexistem.
		var png := file.trim_suffix(".import")
		if not png.to_lower().ends_with(".png") or (slot == &"bow" and png.to_lower().ends_with("_back.png")):
			continue
		var stem := png.get_basename()
		# Fonte do gerador da base feminina, fora do catálogo de peças equipáveis.
		if slot == &"hair" and stem == "Long_Hair":
			continue
		if slot == &"bow" and stem.to_lower().ends_with("_front"):
			stem = stem.left(-6)
		if by_name.has(stem):
			continue
		if directory_base == BASE_M:
			var female_only := stem in FEMALE_LEGACY_PARTS
			var reused := slot in [&"bow", &"quiver"] and stem in REUSED_GEAR
			if (base == BASE_M and female_only) or (base == BASE_F and not (female_only or reused)):
				continue
		var part := _build_part(slot, path, png, stem)
		if part != null:
			part.base = base
			by_name[stem] = part


static func _build_part(slot: StringName, dir_path: String, file: String, stem: String) -> SkinPart:
	var primary_path: String = "%s/%s" % [dir_path, file]
	# PNGs novos podem estar no disco antes de o Godot criar a textura importada.
	if not ResourceLoader.exists(primary_path, "Texture2D"):
		return null
	var tex: Texture2D = load(primary_path) as Texture2D
	if tex == null:
		return null
	var part := SkinPart.new()
	part.slot = slot
	part.display_name = stem
	part.texture = tex
	part.thumbnail = tex
	if slot == &"bow":
		for suffix in ["_back.png", "_Back.png", "_BACK.png"]:
			var back_path: String = "%s/%s%s" % [dir_path, stem, suffix]
			if ResourceLoader.exists(back_path):
				part.texture_back = load(back_path) as Texture2D
				break
	return part


# ---------- Persistent stats ----------

static func get_stat(key: StringName) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(_SETTINGS_PATH) != OK:
		return 0
	return int(cfg.get_value(_PROGRESS_SECTION, String(key), 0))


static func set_stat(key: StringName, value: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	cfg.set_value(_PROGRESS_SECTION, String(key), value)
	cfg.save(_SETTINGS_PATH)


# Grava só o recorde de ouro. Ao cruzar a meta, o resto da run segue em curso.
static func record_gold_collected(run_total: int) -> bool:
	var best := get_stat(STAT_GOLD_COLLECTED)
	if run_total <= best:
		return false
	set_stat(STAT_GOLD_COLLECTED, run_total)
	return best < GOLDEN_GIRL_GOLD_TARGET and get_stat(STAT_GOLD_COLLECTED) >= GOLDEN_GIRL_GOLD_TARGET


# Skins compradas na loja meta (quest tipo shop_petals). [progress] purchased_skins.
static func is_skin_purchased(name: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(_SETTINGS_PATH) != OK:
		return false
	return name in str(cfg.get_value(_PROGRESS_SECTION, _KEY_PURCHASED_SKINS, "")).split(",", false)


static func mark_skin_purchased(name: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	var arr: Array = []
	for s2 in str(cfg.get_value(_PROGRESS_SECTION, _KEY_PURCHASED_SKINS, "")).split(",", false):
		arr.append(s2)
	if not (name in arr):
		arr.append(name)
		cfg.set_value(_PROGRESS_SECTION, _KEY_PURCHASED_SKINS, ",".join(PackedStringArray(arr)))
		cfg.save(_SETTINGS_PATH)


# ---------- Compras distintas (unlock do Amuleto da Descoberta) ----------
# Os 5 "status" sao os da loja da direita (STATUS_POOL do wave_shop). Os 28
# "upgrades" sao o resto de dev_panel._ALL_UPGRADE_IDS (inclui crit, gold_magnet,
# perfuracao, multi/double arrow, elementais, aliados/pets, mobilidade, flechas
# especiais). Estruturas, joker e roleta NAO estao em nenhuma lista -> ignorados.
const _STATUS_IDS: Array[String] = ["hp", "damage", "attack_speed", "move_speed", "armor"]
const _UPGRADE_IDS: Array[String] = [
	"perfuracao", "spectral_arrow", "multi_arrow", "double_arrows", "arrow_rain", "chain_lightning",
	"life_steal", "fire_arrow", "curse_arrow", "ice_arrow", "stone_arrow", "tide_arrow",
	"claudio_druida", "leno", "tilisko", "capivara_joe", "ting", "arbusto", "mini_mago",
	"gold_magnet", "dash", "esquivando", "fenda", "adrenalina", "ricochet_arrow",
	"graviton", "repulsor", "boomerang", "tiger_claws", "critical_chance",
]
const _KEY_DISTINCT_STATUS: String = "distinct_status_bought"
const _KEY_DISTINCT_UPGRADE: String = "distinct_upgrade_bought"
const _KEY_DISTINCT_STATUS_COUNT: String = "distinct_status_bought_count"
const _KEY_DISTINCT_UPGRADE_COUNT: String = "distinct_upgrade_bought_count"


# Registra a compra de um upgrade/status na loja pos-wave (acumulado entre runs).
# Classifica o id (status vs upgrade); ids fora das duas listas (estruturas, joker,
# roleta) sao ignorados. Adiciona ao set CSV se for novo e bumpa o contador. Os
# contadores alimentam a quest do Amuleto da Descoberta (5 status + 15 upgrades).
# Seguro chamar de varios pontos de commit: o dedup evita contar o mesmo id 2x.
static func record_purchase(id: String) -> void:
	if id.is_empty():
		return
	var is_status: bool = id in _STATUS_IDS
	if not is_status and not (id in _UPGRADE_IDS):
		return  # estrutura/joker/roleta/etc — nao conta pro unlock
	var set_key: String = _KEY_DISTINCT_STATUS if is_status else _KEY_DISTINCT_UPGRADE
	var count_key: String = _KEY_DISTINCT_STATUS_COUNT if is_status else _KEY_DISTINCT_UPGRADE_COUNT
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	var ids: Array = []
	for s in str(cfg.get_value(_PROGRESS_SECTION, set_key, "")).split(",", false):
		ids.append(s)
	if id in ids:
		return  # ja contado — nao bumpa de novo
	ids.append(id)
	cfg.set_value(_PROGRESS_SECTION, set_key, ",".join(PackedStringArray(ids)))
	cfg.set_value(_PROGRESS_SECTION, count_key, ids.size())
	cfg.save(_SETTINGS_PATH)


# ---------- Quest evaluation ----------

static func _is_quest_satisfied(quest: Dictionary) -> bool:
	var qtype: String = String(quest.get("type", ""))
	var raw_value: Variant = quest.get("value", 0)
	match qtype:
		"started_with_three_items", "enemy_hearts_collected", "cleared_w4_without_upgrades", "itemless_duo_victory":
			return get_stat(qtype) >= int(raw_value)
		"wave_reached":
			return get_stat(STAT_MAX_WAVE) >= int(raw_value)
		"enemies_killed":
			return get_stat(STAT_KILLS) >= int(raw_value)
		"dmg_dealt":
			return get_stat(STAT_DMG_DEALT) >= int(raw_value)
		"runs_completed":
			return get_stat(STAT_RUNS_COMPLETED) >= int(raw_value)
		"no_damage_run":
			return get_stat(STAT_RUNS_NO_DAMAGE) >= int(raw_value)
		"boss_killed":
			return has_killed_boss(String(raw_value))
		"monkeys_cursed":
			return get_stat(STAT_MONKEYS_CURSED) >= int(raw_value)
		"stun_seconds":
			return get_stat(STAT_STUN_SECONDS) >= int(raw_value)
		"elemental_l4":
			return get_stat(STAT_ELEMENTAL_L4) >= int(raw_value)
		"active_skills_used":
			return get_stat(STAT_ACTIVE_SKILLS) >= int(raw_value)
		"flawless_w3":
			return get_stat(STAT_FLAWLESS_W3) >= int(raw_value)
		"armor_lv5":
			return get_stat(STAT_ARMOR_LV5) >= int(raw_value)
		"long_mage_kill":
			return get_stat(STAT_LONG_MAGE_KILL) >= int(raw_value)
		"no_arrow_round":
			return get_stat(STAT_NO_ARROW_ROUND) >= int(raw_value)
		"tide_vulnerable_kills":
			return get_stat(STAT_TIDE_KILLS) >= int(raw_value)
		"dark_ball_kills":
			return get_stat(STAT_DARK_BALL_KILLS) >= int(raw_value)
		"bat_kills":
			return get_stat(STAT_BAT_KILLS) >= int(raw_value)
		"bats_cursed":
			return get_stat(STAT_BATS_CURSED) >= int(raw_value)
		"gold_hoard":
			return get_stat(STAT_GOLD_HOARD) >= int(raw_value)
		"gold_collected":
			return get_stat(STAT_GOLD_COLLECTED) >= int(raw_value)
		"shop_petals":
			return false  # só desbloqueia comprando na loja (ainda não existe).
	return true  # type desconhecido: assume desbloqueada (não bloqueia o jogo).


# Quais skins a quest considera SATISFEITA agora, combinando os stats PERSISTENTES
# + os stats LIVE da run em curso (run_stats = mesmo dict do hud._collect_run_stats),
# SEM gravar nada. Usado pelo HUD pra mostrar o toast de unlock em tempo real.
# O HUD compara com o snapshot de "locked no início da run" e deduplica.
# Tipos que só fecham ao COMPLETAR a run (runs_completed/no_damage_run) NÃO contam
# aqui — esses ficam só pro death screen.
static func evaluate_live_unlocks(run_stats: Dictionary) -> Array:
	var out: Array = []
	for skin_name in SKIN_QUESTS.keys():
		if _is_quest_satisfied_live(SKIN_QUESTS[skin_name], run_stats):
			out.append(String(skin_name))
	return out


static func _is_quest_satisfied_live(quest: Dictionary, rs: Dictionary) -> bool:
	var qtype: String = String(quest.get("type", ""))
	var raw_value: Variant = quest.get("value", 0)
	match qtype:
		"started_with_three_items", "cleared_w4_without_upgrades", "itemless_duo_victory":
			return get_stat(qtype) > 0 or bool(rs.get(qtype, false))
		"enemy_hearts_collected":
			return get_stat(qtype) + int(rs.get(qtype, 0)) >= int(raw_value)
		"wave_reached":
			return maxi(get_stat(STAT_MAX_WAVE), int(rs.get("wave", 0))) >= int(raw_value)
		"enemies_killed":
			return get_stat(STAT_KILLS) + int(rs.get("kills", 0)) >= int(raw_value)
		"dmg_dealt":
			return get_stat(STAT_DMG_DEALT) + int(rs.get("dmg_dealt", 0)) >= int(raw_value)
		"monkeys_cursed":
			return get_stat(STAT_MONKEYS_CURSED) + int(rs.get("monkeys_cursed", 0)) >= int(raw_value)
		"stun_seconds":
			return get_stat(STAT_STUN_SECONDS) + int(rs.get("stun_seconds", 0)) >= int(raw_value)
		"active_skills_used":
			return get_stat(STAT_ACTIVE_SKILLS) + int(rs.get("active_skills_used", 0)) >= int(raw_value)
		"boss_killed":
			return has_killed_boss(String(raw_value)) or _run_killed_boss(rs, String(raw_value))
		"elemental_l4":
			return get_stat(STAT_ELEMENTAL_L4) >= int(raw_value) or bool(rs.get("elemental_l4_reached", false))
		"flawless_w3":
			return get_stat(STAT_FLAWLESS_W3) >= int(raw_value) or bool(rs.get("flawless_through_w3", false))
		"armor_lv5":
			return get_stat(STAT_ARMOR_LV5) >= int(raw_value) or bool(rs.get("armor_lv5_reached", false))
		"long_mage_kill":
			return get_stat(STAT_LONG_MAGE_KILL) >= int(raw_value) or bool(rs.get("long_mage_kill", false))
		"no_arrow_round":
			return get_stat(STAT_NO_ARROW_ROUND) >= int(raw_value) or bool(rs.get("no_arrow_round", false))
		"tide_vulnerable_kills":
			return get_stat(STAT_TIDE_KILLS) + int(rs.get("tide_vulnerable_kills", 0)) >= int(raw_value)
		"dark_ball_kills":
			return get_stat(STAT_DARK_BALL_KILLS) + int(rs.get("dark_ball_kills", 0)) >= int(raw_value)
		"bat_kills":
			return get_stat(STAT_BAT_KILLS) + int(rs.get("bat_kills", 0)) >= int(raw_value)
		"bats_cursed":
			return maxi(get_stat(STAT_BATS_CURSED), int(rs.get("bats_cursed", 0))) >= int(raw_value)
		"gold_hoard":
			return maxi(get_stat(STAT_GOLD_HOARD), int(rs.get("max_gold_held", 0))) >= int(raw_value)
		"gold_collected":
			return maxi(get_stat(STAT_GOLD_COLLECTED), int(rs.get("gold_collected", 0))) >= int(raw_value)
		# runs_completed / no_damage_run: precisam fechar a run → não disparam toast.
	return false


static func _run_killed_boss(rs: Dictionary, boss_id: String) -> bool:
	if boss_id.is_empty():
		return false
	var arr: Variant = rs.get("bosses_killed", [])
	if not (arr is Array):
		return false
	for b in arr:
		if String(b) == boss_id:
			return true
	return false


# Set persistente de IDs de bosses já abatidos (qualquer run).
static func get_bosses_killed_set() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load(_SETTINGS_PATH) != OK:
		return PackedStringArray()
	var raw: String = str(cfg.get_value(_PROGRESS_SECTION, _KEY_BOSSES_KILLED_SET, ""))
	if raw.is_empty():
		return PackedStringArray()
	return PackedStringArray(raw.split(",", false))


static func _save_bosses_killed_set(arr: PackedStringArray) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	cfg.set_value(_PROGRESS_SECTION, _KEY_BOSSES_KILLED_SET, ",".join(arr))
	cfg.save(_SETTINGS_PATH)


static func has_killed_boss(boss_id: String) -> bool:
	if boss_id.is_empty():
		return false
	return boss_id in get_bosses_killed_set()


static func quest_progress_suffix(quest: Dictionary) -> String:
	# Sufixo " | X / Y" pra quests de CONTAGEM. Binarias (boss_killed/elemental_l4/
	# flawless_w3) ou value<=1: retorna vazio (sem progresso a mostrar).
	var target: int = int(quest.get("value", 0))
	if target <= 1:
		return ""
	var stat_by_type := {
		"wave_reached": STAT_MAX_WAVE,
		"enemies_killed": STAT_KILLS,
		"dmg_dealt": STAT_DMG_DEALT,
		"runs_completed": STAT_RUNS_COMPLETED,
		"no_damage_run": STAT_RUNS_NO_DAMAGE,
		"monkeys_cursed": STAT_MONKEYS_CURSED,
		"stun_seconds": STAT_STUN_SECONDS,
		"active_skills_used": STAT_ACTIVE_SKILLS,
		"tide_vulnerable_kills": STAT_TIDE_KILLS,
		"dark_ball_kills": STAT_DARK_BALL_KILLS,
		"bat_kills": STAT_BAT_KILLS,
		"bats_cursed": STAT_BATS_CURSED,
		"enemy_hearts_collected": &"enemy_hearts_collected",
		"gold_hoard": STAT_GOLD_HOARD,
		"gold_collected": STAT_GOLD_COLLECTED,
	}
	var qtype: String = String(quest.get("type", ""))
	if not stat_by_type.has(qtype):
		return ""
	var current: int = mini(get_stat(stat_by_type[qtype]), target)
	return "  |  %d / %d" % [current, target]


static func progress_suffix_for_label(label_key: String) -> String:
	# Acha a quest pelo label (translation key) e devolve o sufixo de progresso.
	if label_key == "":
		return ""
	for skin_name in SKIN_QUESTS:
		if String(SKIN_QUESTS[skin_name].get("label", "")) == label_key:
			return quest_progress_suffix(SKIN_QUESTS[skin_name])
	return ""


static func is_unlocked(part: SkinPart) -> bool:
	if part == null:
		return true
	if part.base == BASE_F and FEMALE_VARIANT_IDS.has(part.display_name):
		return is_kit_unlocked(part.display_name, part.base)
	# shop_petals (ex: World_Cup): libera se comprada na loja meta.
	if String(SKIN_QUESTS.get(part.display_name, {}).get("type", "")) == "shop_petals":
		return is_skin_purchased(part.display_name)
	# Debug build libera tudo SÓ se DEV_UNLOCK_ALL (atalho de teste de visuais).
	# Com DEV_UNLOCK_ALL=false, debug respeita a quest real (skins relockadas pra
	# testar os unlocks). DEV_FORCE_LOCKED força locked mesmo com DEV_UNLOCK_ALL.
	if OS.is_debug_build() and DEV_UNLOCK_ALL:
		# DEV_QUEST_LOCKED: estas respeitam a quest real (pra testar a liberação);
		# o resto fica livre no dev.
		if DEV_QUEST_LOCKED.has(part.display_name):
			var q: Dictionary = SKIN_QUESTS.get(part.display_name, {})
			return q.is_empty() or _is_quest_satisfied(q)
		return not DEV_FORCE_LOCKED.has(part.display_name)
	# Variação de kit (ex: máscara Ghost_Verde): libera junto com o kit.
	if PART_VARIANT_OF.has(part.display_name):
		return is_kit_unlocked(String(PART_VARIANT_OF[part.display_name]))
	# Peça PARTILHADA (valor em KIT_PART_OVERRIDE, ex: Green_Eyes / Sputnik_Warrior /
	# Hawk_Skeleton): não tem quest própria, então só libera se ALGUM kit que a usa
	# já estiver desbloqueado — senão tons de pele/aljavas de kits gateados ficavam
	# livres pra contas novas. ("Default" fica de fora — base universal sempre livre.)
	var shared_kits: Array = _kits_using_shared_part(part.display_name)
	if not shared_kits.is_empty():
		for kit_name in shared_kits:
			if is_kit_unlocked(String(kit_name)):
				return true
		return false
	var quest: Dictionary = SKIN_QUESTS.get(part.display_name, {})
	if quest.is_empty():
		return true
	return _is_quest_satisfied(quest)


# Kits cujo KIT_PART_OVERRIDE referencia `part_name` em algum slot (= peça
# partilhada). "Default" nunca conta (base universal). Vazio = não-partilhada.
static func _kits_using_shared_part(part_name: String) -> Array:
	var kits: Array = []
	if part_name == "Default" or part_name == "":
		return kits
	for kit_name in KIT_PART_OVERRIDE.keys():
		var overrides: Dictionary = KIT_PART_OVERRIDE[kit_name]
		for slot in overrides.keys():
			if String(overrides[slot]) == part_name:
				kits.append(String(kit_name))
				break
	return kits


static func _quest_id(name: String, base: StringName) -> String:
	return FEMALE_VARIANT_IDS.get(name, name) if base == BASE_F else name


static func get_quest_for(display_name: String, base: StringName = &"") -> Dictionary:
	var id := _quest_id(display_name, base)
	return SKIN_QUESTS.get(PART_VARIANT_OF.get(id, id), {})


# Acha uma SkinPart pelo slot + display_name (escaneando os PNGs disponiveis).
static func find_part(slot: StringName, display_name: String) -> SkinPart:
	for p in (scan_available_parts().get(slot, []) as Array):
		var part: SkinPart = p
		if part != null and part.display_name == display_name:
			return part
	return null


static func is_kit_unlocked(kit_name: String, base: StringName = &"") -> bool:
	kit_name = _quest_id(kit_name, base)
	# Unlock de um KIT inteiro pela quest do NOME do kit. Necessário porque o
	# body de alguns kits é sobrescrito (KIT_PART_OVERRIDE → "Linked_Pink"), e
	# checar o unlock pela peça body resolveria a quest errada: a peça partilhada
	# "Linked_Pink" não tem quest, então Linked/Rosa_Onyx desbloqueavam sem o
	# desafio. Aqui a quest é buscada pelo nome do kit (que casa com SKIN_QUESTS).
	if String(SKIN_QUESTS.get(kit_name, {}).get("type", "")) == "shop_petals":
		return is_skin_purchased(kit_name)
	if OS.is_debug_build() and DEV_UNLOCK_ALL:
		if DEV_QUEST_LOCKED.has(kit_name):
			var q: Dictionary = SKIN_QUESTS.get(kit_name, {})
			return q.is_empty() or _is_quest_satisfied(q)
		return not DEV_FORCE_LOCKED.has(kit_name)
	var quest: Dictionary = SKIN_QUESTS.get(kit_name, {})
	if quest.is_empty():
		return true
	return _is_quest_satisfied(quest)


# Skin "hidden lock" = quest tem `hidden=true` E ainda está locked.
# UI usa pra esconder o card completamente (vs mostrar como "?" / lockada).
static func is_hidden_locked(part: SkinPart) -> bool:
	if part == null:
		return false
	if is_unlocked(part):
		return false
	var quest := get_quest_for(part.display_name, part.base)
	return bool(quest.get("hidden", false))


# Atualiza stats persistentes baseado nos resultados da run e retorna lista
# de display_names que acabaram de desbloquear (eram lockados antes, agora satisfeitos).
# Chamado de hud.gd no death.
#
# run_stats: { wave, kills, dmg_dealt, dmg_taken } — todos opcionais (default 0).
static func record_run(run_stats: Dictionary) -> Array:
	# 1. Snapshot do estado de unlock antes de atualizar stats.
	var was_locked: Dictionary = {}
	for skin_name in SKIN_QUESTS.keys():
		was_locked[skin_name] = not _is_quest_satisfied(SKIN_QUESTS[skin_name])

	# 2. Atualiza stats persistentes com os resultados da run.
	var run_wave: int = int(run_stats.get("wave", 0))
	var run_kills: int = int(run_stats.get("kills", 0))
	var run_dmg_dealt: int = int(run_stats.get("dmg_dealt", 0))
	var run_dmg_taken: int = int(run_stats.get("dmg_taken", 0))
	var run_monkeys_cursed: int = int(run_stats.get("monkeys_cursed", 0))
	var run_stun_seconds: int = int(run_stats.get("stun_seconds", 0))
	var run_active_skills: int = int(run_stats.get("active_skills_used", 0))
	var run_mobility_uses: int = int(run_stats.get("mobility_skill_uses", 0))
	var run_tide_kills: int = int(run_stats.get("tide_vulnerable_kills", 0))
	var run_dark_ball_kills: int = int(run_stats.get("dark_ball_kills", 0))
	var run_bat_kills: int = int(run_stats.get("bat_kills", 0))
	var run_bats_cursed: int = int(run_stats.get("bats_cursed", 0))
	var hearts := int(run_stats.get("enemy_hearts_collected", 0))
	if hearts > 0:
		set_stat(&"enemy_hearts_collected", get_stat(&"enemy_hearts_collected") + hearts)
	for flag in [&"started_with_three_items", &"cleared_w4_without_upgrades", &"itemless_duo_victory"]:
		if bool(run_stats.get(flag, false)) and get_stat(flag) == 0:
			set_stat(flag, 1)

	if run_wave > get_stat(STAT_MAX_WAVE):
		set_stat(STAT_MAX_WAVE, run_wave)
	if run_kills > 0:
		set_stat(STAT_KILLS, get_stat(STAT_KILLS) + run_kills)
	if run_dmg_dealt > 0:
		set_stat(STAT_DMG_DEALT, get_stat(STAT_DMG_DEALT) + run_dmg_dealt)
	if run_monkeys_cursed > 0:
		set_stat(STAT_MONKEYS_CURSED, get_stat(STAT_MONKEYS_CURSED) + run_monkeys_cursed)
	if run_stun_seconds > 0:
		set_stat(STAT_STUN_SECONDS, get_stat(STAT_STUN_SECONDS) + run_stun_seconds)
	if run_active_skills > 0:
		set_stat(STAT_ACTIVE_SKILLS, get_stat(STAT_ACTIVE_SKILLS) + run_active_skills)
	if run_mobility_uses > 0:
		set_stat(STAT_MOBILITY_USES, get_stat(STAT_MOBILITY_USES) + run_mobility_uses)
	if run_tide_kills > 0:
		set_stat(STAT_TIDE_KILLS, get_stat(STAT_TIDE_KILLS) + run_tide_kills)
	if run_dark_ball_kills > 0:
		set_stat(STAT_DARK_BALL_KILLS, get_stat(STAT_DARK_BALL_KILLS) + run_dark_ball_kills)
	if run_bat_kills > 0:
		set_stat(STAT_BAT_KILLS, get_stat(STAT_BAT_KILLS) + run_bat_kills)
	# Recorde (máximo, não soma) de morcegos convertidos numa run (unlock Conde).
	if run_bats_cursed > get_stat(STAT_BATS_CURSED):
		set_stat(STAT_BATS_CURSED, run_bats_cursed)
	# Recorde (máximo, não soma) de ouro em mãos ao mesmo tempo (unlock Pirata).
	var run_max_gold_held: int = int(run_stats.get("max_gold_held", 0))
	if run_max_gold_held > get_stat(STAT_GOLD_HOARD):
		set_stat(STAT_GOLD_HOARD, run_max_gold_held)
	record_gold_collected(int(run_stats.get("gold_collected", 0)))
	# Itens desbloqueaveis: cura por aliado, kills de aliado, gold gasto.
	var run_ally_heal: int = int(run_stats.get("ally_heal", 0))
	if run_ally_heal > 0:
		set_stat(STAT_ALLY_HEAL, get_stat(STAT_ALLY_HEAL) + run_ally_heal)
	var run_ally_kills: int = int(run_stats.get("ally_kills", 0))
	if run_ally_kills > 0:
		set_stat(STAT_ALLY_KILLS, get_stat(STAT_ALLY_KILLS) + run_ally_kills)
	var run_gold_spent: int = int(run_stats.get("gold_spent", 0))
	if run_gold_spent > 0:
		set_stat(STAT_GOLD_SPENT, get_stat(STAT_GOLD_SPENT) + run_gold_spent)
	var run_waves_cleared: int = int(run_stats.get("waves_cleared", 0))
	if run_waves_cleared > 0:
		set_stat(STAT_WAVES_CLEARED, get_stat(STAT_WAVES_CLEARED) + run_waves_cleared)
	var run_roulette_buys: int = int(run_stats.get("elemental_roulette_buys", 0))
	if run_roulette_buys > 0:
		set_stat(STAT_ROULETTE_BUYS, get_stat(STAT_ROULETTE_BUYS) + run_roulette_buys)
	var run_joker_used: int = int(run_stats.get("joker_used", 0))
	if run_joker_used > 0:
		set_stat(STAT_JOKER_USED, get_stat(STAT_JOKER_USED) + run_joker_used)
	var run_low_hp_kills: int = int(run_stats.get("low_hp_kills", 0))
	if run_low_hp_kills > 0:
		set_stat(STAT_LOW_HP_KILLS, get_stat(STAT_LOW_HP_KILLS) + run_low_hp_kills)
	# Recorde pessoal de tempo até o 21: só conta se a run venceu o dual boss
	# (time_to_w21_ms >= 0). Guarda o MENOR tempo (0 = ainda sem recorde).
	var run_time_w21: int = int(run_stats.get("time_to_w21_ms", -1))
	if run_time_w21 >= 0:
		var best_w21: int = get_stat(STAT_BEST_TIME_W21)
		if best_w21 <= 0 or run_time_w21 < best_w21:
			set_stat(STAT_BEST_TIME_W21, run_time_w21)
	# Flag persistente: chegou ao Lv4 de algum elemental nesta run (unlock Skeleton).
	if bool(run_stats.get("elemental_l4_reached", false)) and get_stat(STAT_ELEMENTAL_L4) < 1:
		set_stat(STAT_ELEMENTAL_L4, 1)
	# Flag persistente: passou das waves 1-3 sem dano nesta run (unlock Hawk).
	if bool(run_stats.get("flawless_through_w3", false)) and get_stat(STAT_FLAWLESS_W3) < 1:
		set_stat(STAT_FLAWLESS_W3, 1)
	# Flag persistente: comprou Armadura antes da wave 4 + matou o 1º boss nesta run
	# (unlock do item Capacete Veloz).
	if bool(run_stats.get("capacete_veloz_unlock", false)) and get_stat(STAT_CAPACETE_VELOZ) < 1:
		set_stat(STAT_CAPACETE_VELOZ, 1)
	# Flag persistente: matou o boss da wave 7 com >= 2 status de HP nesta run
	# (unlock do item Essência Vital).
	if bool(run_stats.get("essencia_vital_unlock", false)) and get_stat(STAT_ESSENCIA_VITAL) < 1:
		set_stat(STAT_ESSENCIA_VITAL, 1)
	# Flag persistente: comprou Armadura até o Lv5 nesta run (unlock Warrior).
	if bool(run_stats.get("armor_lv5_reached", false)) and get_stat(STAT_ARMOR_LV5) < 1:
		set_stat(STAT_ARMOR_LV5, 1)
	# Flag persistente: matou um mago longe (>= 350px) com flecha perfurante (unlock Patriota).
	if bool(run_stats.get("long_mage_kill", false)) and get_stat(STAT_LONG_MAGE_KILL) < 1:
		set_stat(STAT_LONG_MAGE_KILL, 1)
	# Flag persistente: passou de um round sem disparo manual de flecha (unlock Sputnik).
	if bool(run_stats.get("no_arrow_round", false)) and get_stat(STAT_NO_ARROW_ROUND) < 1:
		set_stat(STAT_NO_ARROW_ROUND, 1)
	set_stat(STAT_RUNS_COMPLETED, get_stat(STAT_RUNS_COMPLETED) + 1)
	if run_dmg_taken == 0 and run_wave >= 1:
		set_stat(STAT_RUNS_NO_DAMAGE, get_stat(STAT_RUNS_NO_DAMAGE) + 1)
	# Bosses mortos nesta run: incrementa total e adiciona IDs novos ao set.
	# Total conta cada kill (mesmo boss em runs diferentes); set é único.
	var run_bosses: Array = run_stats.get("bosses_killed", [])
	if not run_bosses.is_empty():
		var existing: PackedStringArray = get_bosses_killed_set()
		var changed: bool = false
		for boss_id_v in run_bosses:
			var boss_id: String = String(boss_id_v)
			if boss_id.is_empty():
				continue
			set_stat(STAT_BOSSES_KILLED_TOTAL, get_stat(STAT_BOSSES_KILLED_TOTAL) + 1)
			if not boss_id in existing:
				existing.append(boss_id)
				changed = true
		if changed:
			_save_bosses_killed_set(existing)

	# 3. Detecta quem mudou de locked → unlocked.
	var newly_unlocked: Array = []
	for skin_name in SKIN_QUESTS.keys():
		if was_locked[skin_name] and _is_quest_satisfied(SKIN_QUESTS[skin_name]):
			newly_unlocked.append(String(skin_name))
	return newly_unlocked


# Retorna { slot -> SkinPart } pra todas as peças com o display_name dado.
# Slots com override em KIT_PART_OVERRIDE resolvem pra outra peça (kits podem
# partilhar tom de pele e arco/aljava sem duplicar PNG).
static func get_parts_by_skin_name(skin_name: String, base: StringName = &"") -> Dictionary:
	if base == &"":
		base = kit_base(skin_name)
	return _kit_parts(skin_name, base, scan_available_parts(base))


static func skin_label(id: String, base: StringName = &"") -> String:
	if id == "Default" and base == BASE_F:
		id = "Forest_Archer"
	return part_label(id, base)


static func part_label(id: String, base: StringName) -> String:
	match _quest_id(id, base):
		"Honey": return TranslationServer.translate("SKIN_NAME_HONEY")
		"Cheesecake": return TranslationServer.translate("SKIN_NAME_CHEESECAKE")
		"Maid": return TranslationServer.translate("SKIN_NAME_LACEWING")
		GOLDEN_GIRL: return TranslationServer.translate("SKIN_NAME_GOLDEN_GIRL")
		"Forest_Archer": return TranslationServer.translate("SKIN_NAME_FOREST_ARCHER")
	return id


static func kit_base(kit_name: String, preferred_base: StringName = &"") -> StringName:
	if FEMALE_VARIANT_IDS.values().has(kit_name):
		return BASE_F
	if preferred_base == BASE_F and KIT_PART_OVERRIDE_F.has(kit_name):
		return BASE_F
	if kit_name != "Default":
		for slot in PER_BASE_SLOTS:
			if ResourceLoader.exists("%s/%s.png" % [slot_dir_path(slot, BASE_M), kit_name]):
				return BASE_M
		for slot in PER_BASE_SLOTS:
			if ResourceLoader.exists("%s/%s.png" % [slot_dir_path(slot, BASE_F), kit_name]):
				return BASE_F
	return BASE_M


static func kit_preview_parts(skin_name: String, base: StringName = &"") -> Dictionary:
	if base == &"":
		base = kit_base(skin_name)
	var by_slot := scan_available_parts(base)
	return _kit_parts(skin_name, base, by_slot).merged(_defaults_for_parts(base, by_slot))


static func _kit_parts(skin_name: String, base: StringName, by_slot: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	if base == BASE_F:
		var source: Variant = FEMALE_VARIANT_IDS.find_key(skin_name)
		if source != null:
			skin_name = source
	var table := KIT_PART_OVERRIDE_F if base == BASE_F else KIT_PART_OVERRIDE
	var overrides: Dictionary = table.get(skin_name, {})
	for slot in by_slot.keys():
		var target_name: String = String(overrides.get(slot, skin_name))
		for p in by_slot[slot]:
			var part: SkinPart = p
			if part.display_name == target_name:
				result[slot] = part
				break
	return result
