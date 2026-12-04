extends Area2D

@export var speed: float = 220.0
@export var lifetime: float = 1.5
@export var damage: float = 25.0
@export var trail_max_points: int = 10
@export var hit_effect_scene: PackedScene
@export var stick_surface_duration: float = 7.5
@export var stick_enemy_duration: float = 2.0
@export var fade_duration: float = 0.5
@export var stick_pullback: float = 5.0
@export var impact_sound: AudioStream
@export var object_impact_sound: AudioStream
@export var sound_volume_db: float = -12.0
@export var knockback_strength: float = 80.0

@onready var trail: Line2D = get_node_or_null("Trail")
@onready var shoot_sound: AudioStreamPlayer2D = get_node_or_null("ShootSound")

var direction: Vector2 = Vector2.RIGHT
var is_stuck: bool = false
# Flecha perfurante: atravessa todos os inimigos E objetos sem cravar.
# Setado pelo player ANTES de add_child quando proca (a cada 3 ataques).
var is_piercing: bool = false
var hitbox_scale: float = 1.0  # > 1 aumenta colisão e sprite (level 2+ da perfuração)
# Multi Arrow: só a flecha principal da volley toca o som de tiro pra evitar
# acúmulo de db quando múltiplas flechas saem juntas. Setado pelo player.
var play_shoot_sound: bool = true
# Cadeia de Raios: setado pelo player ANTES de add_child. Quando > 0, a flecha
# procca raios em N inimigos próximos ao acertar um inimigo válido.
var chain_count: int = 0
var chain_dmg_pct: float = 0.0
# Gate: cada flecha só proca cadeia UMA vez. Sem isso, perfuração multiplicava
# (4 piercings × 4 flechas × N alvos no raio = explosão de hits absurda no
# late game). Ricochete: cada quique conta como flecha nova — o clone do split
# nasce zerado e a flecha principal zera este gate (e o do bônus do 1º alvo) em
# _perform_ricochet.
var _chain_proc_used: bool = false
# Bônus fixo de raio no 1º alvo da flecha (Cadeia de Raios), uma vez por flecha.
var _chain_first_bonus_used: bool = false
# Chance [0..1] de cadeiar num alvo adicional além dos `chain_count` garantidos
# (usado no lv2 da cadeia, que tem 30% de chance de pegar um 3º inimigo).
var chain_bonus_chance: float = 0.0
# Identidade visual da Cadeia: setado pelo player quando a Cadeia está equipada
# (qualquer nível). Tinta a flecha e o rastro de amarelo elétrico no _ready.
var is_chain: bool = false
# Arbusto Carrara L4: heal aplicado no player a cada hit válido dessa flecha.
# Stampado pelo player no disparo se arbusto_hide_active (ver player.gd
# _spawn_arrow). Mantém o heal mesmo se o player sair do bush antes do impacto.
var arbusto_heal_on_hit: float = 0.0
# Elemental Fogo: visual vermelho/animado + aplica BurnDoT em inimigos.
# Setado pelo player ANTES de add_child quando has_fire_arrow.
var is_fire: bool = false
var burn_dps: float = 5.0
var burn_duration: float = 3.0
var burn_final_bonus: float = 0.0  # dano extra no fim do burn (último tick)
# Stacks máximos do burn — escala com fire_arrow_level (L1=1, L2=2, L3=3, L4=4).
# Cada hit do mesmo inimigo soma 1 stack até o cap, multiplicando o dano por tick.
var burn_max_stacks: int = 1
# Elemental Maldição: visual roxo + aplica CurseDebuff (slow + DoT toxic) em inimigos.
# Setado pelo player ANTES de add_child quando curse_arrow_level > 0.
var is_curse: bool = false
var curse_dps: float = 4.0
var curse_duration: float = 4.0
var curse_slow_factor: float = 0.65  # 0.65 = 35% slow no inimigo
# Elemental Gelo: visual azul claro + snowflakes + aplica FreezeDebuff no contato.
# Setado pelo player ANTES de add_child quando ice_arrow_level > 0.
var is_ice: bool = false
var freeze_duration: float = 2.0
var freeze_dps: float = 4.0  # Lv1=4, Lv2+=8 (dobra no Lv2)
# Lv2 do Gelo: spawna IceSlowArea no impacto (reaproveita 100% a área do
# Ice Mage — slow contínuo em diamante). Só a flecha primária spawna pra
# não estourar a tela em multi-arrow.
var ice_area_enabled: bool = false
var ice_area_slow_factor: float = 0.63  # mesma do mage (37% slow)
var ice_area_lifetime: float = 3.5
const SNOWFLAKE_TEXTURE: Texture2D = preload("res://assets/effects/snow flake.png")
const ICE_SLOW_AREA_SCENE: PackedScene = preload("res://scenes/skills/ice_slow_area.tscn")
# Flecha de Ricochete: setado pelo player ANTES de add_child quando ricochet
# proca (cada 3 ataques no L1, cada 2 no L2+). Ao bater em inimigo, em vez de
# cravar, redireciona pra inimigo aleatório próximo. Pode dividir em 2 (L2+/L4).
var is_ricochet: bool = false
var ricochet_hops_remaining: int = 0   # quantos ricochetes ainda pode fazer
var ricochet_splits_remaining: int = 0  # de quantos ricochetes ainda divide em 2
const RICOCHET_RADIUS: float = 220.0
const RICOCHET_PUSH: float = 12.0  # empurra a flecha pra fora do alvo após ricochete
const RICOCHET_DAMAGE_FALLOFF: float = 0.80  # cada ricochete corta 20% do dano
# O que o clone do split herda da flecha original: todo elemental (flag +
# parâmetros) + velocidade/alcance (Maré é lenta, Pedra é lenta). Upgrade
# elemental novo precisa entrar aqui, senão o 2º galho do ricochete sai sem ele.
const RICOCHET_CLONE_PROPS: Array[StringName] = [
	&"speed", &"lifetime",
	&"is_chain", &"chain_count", &"chain_dmg_pct", &"chain_bonus_chance",
	&"is_fire", &"burn_dps", &"burn_duration", &"burn_final_bonus", &"burn_max_stacks",
	&"fire_trail_enabled", &"fire_trail_dps", &"fire_trail_scale",
	&"is_curse", &"curse_dps", &"curse_duration", &"curse_slow_factor",
	&"is_ice", &"freeze_duration", &"freeze_dps",
	&"ice_area_enabled", &"ice_area_slow_factor", &"ice_area_lifetime",
	&"is_tide", &"tide_radius", &"tide_debuff_duration", &"tide_debuff_max_stacks",
	&"tide_per_stack", &"tide_splash_damage",
	&"is_stone", &"stone_aoe_radius", &"stone_aoe_knockback", &"stone_stun_duration",
	&"stone_size_scale",
]
# Graviton: setado pelo player quando o counter procca (a cada 3 ataques no L1,
# a cada 2 no L2+). Ao bater em enemy/objeto, spawna um GravitonPulse no ponto
# de impacto. Combina com perfuração: pulso é gerado em CADA objeto atravessado
# e em CADA inimigo morto pela passagem da flecha (spec do excalidraw).
var is_graviton: bool = false
var graviton_radius: float = 60.0
var graviton_lifetime: float = 3.0
var graviton_slow_factor: float = 0.7
var graviton_explosion_damage: float = 0.0
const GRAVITON_PULSE_SCENE: PackedScene = preload("res://scenes/skills/graviton_pulse.tscn")
# Repulsor: mesma regra de proc do Graviton (setado pelo player). Ao bater, spawna uma
# RepulsorWave no ponto de impacto que empurra pra longe de repulsor_origin (= player).
var is_repulsor: bool = false
var repulsor_radius: float = 45.0
var repulsor_strength: float = 190.0
var repulsor_damage: float = 0.0
var repulsor_origin: Vector2 = Vector2.ZERO
const REPULSOR_WAVE_SCENE: PackedScene = preload("res://scenes/skills/repulsor_wave.tscn")
# Elemental Pedra (Disparo de Pedra): troca o sprite por uma pedra, range curto
# E lento, +dano direto, e estoura um AoE (dano + knockback + stun) ao acertar
# inimigo / cravar em estrutura / cair no fim do range. Setado pelo player.
# Com perfuração o range vira longo (atravessa a tela) e o AoE proca em CADA
# inimigo perfurado. Crítico aumenta a duração do stun.
var is_stone: bool = false
var stone_aoe_radius: float = 55.0
# Referência de dano do AoE = dano direto da flecha. O AoE aplica uma % disso:
# splash no hit direto vs. dano em todos quando cai/bate em superfície.
var stone_aoe_damage: float = 25.0
var stone_aoe_knockback: float = 70.0
var stone_stun_duration: float = 2.0
# Escala do tamanho da pedra (visual + hitbox), L2+. 1.0 = original.
var stone_size_scale: float = 1.0
var _stone_flight_shadow: Polygon2D = null
# % do dano de referência aplicada pelo AoE por gatilho.
const STONE_SPLASH_PCT: float = 0.5  # hit direto: 50% nos OUTROS (alvo já levou 100%)
const STONE_LAND_PCT: float = 0.8    # cair no range / estrutura / parede: 80% em todos
# Elemental Fúria da Maré: projétil de água lento; o dano vai no alvo (normal),
# mas o IMPACTO aplica o debuff de Vulnerabilidade (TideVulnerability, +15%/stack)
# numa ÁREA (raio = stun da Pedra L1). Setado pelo player ANTES de add_child.
var is_tide: bool = false
var tide_radius: float = 31.0
var tide_debuff_duration: float = 3.0
var tide_debuff_max_stacks: int = 2
var tide_per_stack: float = 0.15  # +dano recebido por stack (escala com o nível)
# Dano leve do splash do debuff (stampado pelo player = base 2 × stat Dano) nos
# inimigos do raio, exceto o alvo direto (que já levou o hit cheio).
var tide_splash_damage: float = 0.0
# Jato d'água (8 quadros 26x9, virado pra +x, cabeça em x=21). Desenho gerado por
# _dev/ferramentas-agua/desenhar_tiro_agua.gd na paleta da poça (poça chao.png).
const TIDE_PROJ_SHEET: Texture2D = preload("res://assets/effects/water/tiro_agua_jato.png")
const TIDE_PROJ_FRAME := Vector2i(26, 9)
const TIDE_PROJ_FRAMES: int = 8
const TIDE_PROJ_FPS: float = 18.0
const TIDE_PROJ_HEAD := Vector2(21.0, 4.5)
const TIDE_PROJ_ALPHA: float = 0.75  # água meio transparente (Rafa: mais suave)
# Paleta da poça (a mesma do jato) pro rastro e gotículas.
const TIDE_COL_BODY := Color("80ccf2")
const TIDE_COL_LIGHT := Color("a0dcfb")
const TIDE_COL_SHINE := Color("e8f5fc")
# Splash do impacto: mesma anim de water_impact.png, recolorida na paleta da poça.
const TIDE_IMPACT_SHEET: Texture2D = preload("res://assets/effects/water/water_impact_poca.png")
const TIDE_AREA_SHEET: Texture2D = preload("res://assets/effects/water/area_debuff.png")
const TIDE_HIT_SOUND: AudioStream = preload("res://assets/effects/water/water impact.mp3")
const TIDE_SHOOT_SOUND: AudioStream = preload("res://assets/effects/water/sound atack water.mp3")
# Poça no chão: textura/escala ficam no FrostFloorFx.STYLE_TIDE.
const TIDE_PUDDLE_DURATION: float = 2.5
const TIDE_PUDDLE_FADE: float = 1.4  # evaporação (some aos poucos)
const TIDE_PUDDLE_ALPHA: float = 0.9
const TIDE_PUDDLE_OFFSETS: Array[Vector2] = [Vector2.ZERO]
# Range do quique do ricochete (lifetime): quique CURTO, bem menor que o ataque
# base (150 × 0.45 ≈ 67px vs ~105px base). Antes era 1.0 (150px), mais longo que
# o tiro original — o quique voava longe demais. Atribuição fixa (não maxf), pra
# o quique não herdar o range cheio/inflado da flecha que veio.
const STONE_RICOCHET_LIFETIME: float = 0.45
const STONE_AOE_SCRIPT: GDScript = preload("res://scripts/skills/stone_aoe.gd")
const STUN_VISUAL_SCRIPT: GDScript = preload("res://scripts/effects/stun_visual.gd")
const STONE_SHOOT_SOUND: AudioStream = preload("res://assets/effects/Rock Arrow/rock arrow sound effect.mp3")
# Pula os 0.6s iniciais do mp3 (silêncio/delay de ataque) — pedido do design.
const STONE_SHOOT_SOUND_OFFSET: float = 0.6
# Som de impacto da pedra (estouro do AoE). Arquivo já trimado/equalizado no
# Audacity — toca do início e inteiro (sem offset nem corte por duração).
const STONE_IMPACT_SOUND: AudioStream = preload("res://assets/effects/Rock Arrow/flecha pedra impacto_01.mp3")
const STONE_IMPACT_START: float = 0.0
const STONE_IMPACT_DURATION: float = 0.0  # 0 = toca o arquivo inteiro, libera no `finished`
# Mais alto que o resto das flechas (-18) — estouro precisa de presença.
const STONE_IMPACT_VOLUME_DB: float = -9.0
const STONE_IMPACT_PITCH: float = 1.0  # arquivo já tratado — toca como autorado
const STONE_IMPACT_FADE_IN: float = 0.0
const STONE_IMPACT_FADE_OUT: float = 0.0
# Throttle GLOBAL do som de impacto: quando muitos estouros procam juntos
# (volley multi/duplas + perfuração + ricochete), só 1 som toca por janela —
# o AoE/visual de cada estouro continua, só evita a parede de som empilhada.
const STONE_IMPACT_SFX_THROTTLE: float = 0.08
static var _stone_impact_sfx_until: float = 0.0
# Fogo lv2: rastro de chamas no caminho da flecha (DPS area).
var fire_trail_enabled: bool = false
var fire_trail_dps: float = 4.0
var fire_trail_scale: float = 1.0  # lv4 do Fogo aumenta a área dos segmentos
const FireTrail = preload("res://scripts/skills/fire_trail.gd")
const FIRE_TRAIL_SCENE: PackedScene = preload("res://scenes/skills/fire_trail.tscn")
const FIRE_TRAIL_SPACING: float = 18.0
# Delay inicial pro rastro não sair colado na flecha — dá um espaço entre o
# muzzle e o primeiro segmento, fica mais natural.
const FIRE_TRAIL_START_DELAY: float = 0.08
var _fire_trail_last_pos: Vector2 = Vector2.ZERO
var _fire_trail_initialized: bool = false
var _fire_trail_delay_remaining: float = FIRE_TRAIL_START_DELAY
const CHAIN_RADIUS: float = 85.0
const CHAIN_FIRST_TARGET_BONUS: float = 5.0
# Faísca + som da cadeia agora vivem no util compartilhado ChainVfx (reusado pelo
# raio automático do L2 no player.gd). Throttle do som é global lá dentro.
# Mesmo problema no splash da Fúria da Maré: multi-arrow estoura várias bolhas
# juntas e o som soma. Throttle global → só 1 splash por janela curta.
const TIDE_SOUND_THROTTLE_MS: int = 90
static var _last_tide_sound_msec: int = -1000
# Quem disparou a flecha. Usado pra ignorar colisão com o próprio shooter
# (ex: torre não atira em si mesma, mas colide com flecha do player).
var source: Node = null
# Override do source_id pra telemetria (default "arrow_base"). Usado por
# atiradores não-player (ex: arrow_tower="arrow_tower", leno="leno") pra separar
# dano/kills no dmg_dealt_by_source do player.
var telemetry_source_id: String = "arrow_base"
# Source id alternativo pra flechas EXTRAS da volley (não-primárias) quando o
# player tem Multi-flecha ou Flechas Duplas. Setado pelo player no _spawn_arrow.
# Vazio = flecha primária, usa telemetry_source_id normal. Hits da perfuração e
# ricochete sempre sobrescrevem ("perfuracao"/"ricochet") via _resolve_source_id.
var telemetry_source_id_extra: String = ""
var is_primary_arrow: bool = true
var _hit_bodies: Array[Node] = []
var _pierce_hits: int = 0  # quantos targets a flecha perfurante já atravessou
# Quantos ricochetes essa flecha já fez. Primeiro hit = 0 (conta como base).
# Subsequentes (hops > 0) atribuem dano à fonte "ricochet". Clones de split
# nascem com hops_used = 1 pra a primeira batida deles já contar como ricochete.
var _ricochet_hops_used: int = 0
# Geração do timer de lifetime. Rearmar (ex: no quique da pedra, pra cada
# segmento ter o range cheio do ataque) incrementa isso e o callback do timer
# antigo é ignorado.
var _life_gen: int = 0
# Esquivando: id da volley que disparou essa flecha + flag de "essa flecha já
# gerou stack". Setado pelo player no _spawn_arrow. Lv1-3 do Esquivando: só a
# 1ª flecha da volley + 1º hit dela contam. Lv4: cada hit conta (player ignora
# essas flags). Default -1 = flecha não originada de volley do player (NPC,
# torre, etc) — notify ignora.
var volley_id: int = -1
var gave_esquivando_stack: bool = false
# Multiplicador de dano aplicado SÓ no primeiro alvo (perfuracao bonus). 2º
# alvo leva dano cheio, 3º+ leva PIERCE_LATE_DMG_MULT do dano base.
var pierce_first_dmg_mult: float = 1.0
const PIERCE_LATE_DMG_MULT: float = 0.85
# Unlock da skin Patriota (tema futebol americano / "lançamento longo"): matar
# um MAGO a >= LONG_MAGE_KILL_DIST do ponto de disparo até o hit, com a flecha
# PERFURANTE do PLAYER. 350px = alcance normal da flecha (330px) + 20: além do
# que a flecha SEM perfuração alcança, então só dá com o range bônus da
# perfuração (que é "infinito"). `_spawn_pos` guarda de onde a flecha saiu
# (capturado no set_direction).
const LONG_MAGE_KILL_DIST: float = 350.0
const MAGE_GROUPS: Array[String] = ["mage", "summoner_mage", "fire_mage", "ice_mage", "electric_mage"]
var _spawn_pos: Vector2 = Vector2.ZERO
# --- Flecha Espectral (modo homing) ---
# Setado por _spawn_spectral_burst. Em modo spectral a flecha NÃO colide (body_entered
# não conectado); voa até spectral_target corrigindo a direção, atravessa tudo, re-mira
# se o alvo morre, e ao chegar aplica dano+efeitos via _spectral_strike.
var is_spectral: bool = false
# Flecha do Tilisko L1-L3: não dispara o burst espectral on-kill (não tem propriedade
# de flecha espectral nesses níveis). L4 deixa false (segue todas as categorias).
var suppress_spectral: bool = false
var spectral_target: Node = null
var spectral_count: int = 1   # quantas spawnar se ESTA matar (contagem do nível)
var spectral_gen: int = 0     # geração (cap de profundidade via piso de dano)
const SPECTRAL_ARRIVE_DIST: float = 10.0
const SPECTRAL_RETARGET_RADIUS: float = 180.0   # = TIGER_CLAWS_RADIUS
const SPECTRAL_HOMING_SPEED: float = 170.0   # mais lento que a flecha normal (220)
const SPECTRAL_MAX_ALIVE: int = 120             # teto global de espectrais vivas
const SPECTRAL_MIN_DAMAGE: float = 1.0          # piso de dano pra encadear
# Carregado sob demanda (load + guarda), NÃO preload — um asset faltando nunca pode
# derrubar o carregamento do script inteiro da flecha (degrada pra "sem som").
const SPECTRAL_SFX_PATH: String = "res://audios/upgrades/flecha espectral/flecha espectral effect.mp3"
const SPECTRAL_SFX_THROTTLE_MS: int = 80
static var _spectral_alive: int = 0
static var _spectral_sfx_until_ms: int = 0
# --- Chuva de Flechas (modo chuva) ---
# Setado pelo player (_spawn_rain_arrow) ANTES do add_child. A flecha nasce PARADA
# no ponto de impacto (origem no chão), apontando pra baixo; só o desenho cai de
# RAIN_FALL_HEIGHT px em RAIN_FALL_TIME. Sem colisão na queda (body_entered não
# conectado, sem lifetime). Ao tocar o chão (_rain_land) acerta no máx. 1 inimigo
# em RAIN_IMPACT_RADIUS com dano + elemental (crita como flecha extra normal), sem
# knockback/efeitos de outros upgrades. Cadeia e stun da Pedra: 1 por chuva via rain_ctx.
var is_rain: bool = false
var rain_ctx: ArrowRainCtx = null
const RAIN_FALL_HEIGHT := 90.0
const RAIN_FALL_TIME := 0.25
const RAIN_IMPACT_RADIUS := 12.0
const RAIN_STONE_SPLASH_RADIUS := 20.0
const RAIN_STICK_TIME := 0.6
# Filhos que NÃO são desenho (não caem junto): rastro, colisão, som.
const RAIN_NON_VISUAL_CHILDREN: Array[String] = ["Trail", "CollisionShape2D", "ShootSound"]
var _rain_shadow: Polygon2D = null


func _ready() -> void:
	if is_rain:
		direction = Vector2.DOWN
	rotation = direction.angle()
	if is_spectral:
		# Fantasma: opacidade reduzida + NÃO conecta colisão (atravessa tudo; chegada
		# é por distância ao alvo). Conta no teto global.
		modulate.a = 0.5
		_spectral_alive += 1
	elif not is_rain:
		body_entered.connect(_on_hit)
	# Chuva: sem lifetime (quem encerra é o pouso, em _rain_land).
	if not is_rain:
		_arm_lifetime()
	# Defer pra detachar/tocar o som DEPOIS do spawner setar a posição da flecha.
	if shoot_sound != null:
		if play_shoot_sound:
			_setup_shoot_sound.call_deferred()
		else:
			shoot_sound.queue_free()
	if is_piercing:
		_apply_piercing_visuals()
	if hitbox_scale != 1.0:
		_apply_hitbox_scale()
	if is_fire:
		_apply_fire_visuals()
	if is_curse:
		_apply_curse_visuals()
	if is_ice:
		_apply_ice_visuals()
	if is_ricochet:
		_apply_ricochet_visuals()
	if is_tide:
		_apply_tide_visuals()
	if is_chain:
		_apply_chain_visuals()
	# Pedra por último: esconde o sprite normal e mostra a pedra (vence o tint
	# de perfuração/ricochete — flecha-pedra deve parecer pedra).
	if is_stone:
		_apply_stone_visuals()
	_apply_elemental_glow()
	# Chuva por último: todos os desenhos (inclusive os criados pelos _apply_*)
	# já existem e caem juntos.
	if is_rain:
		_start_rain_fall()
	elif is_stone and not is_spectral:
		var shadow_half_width := 6 if stone_size_scale == 1.0 else 7
		_stone_flight_shadow = _make_stone_shadow(0.18, shadow_half_width)
		_stone_flight_shadow.name = "StoneFlightShadow"
		# Sobrepõe a base do sprite para a pedra parecer rolar no chão.
		_stone_flight_shadow.offset = Vector2(0.0, 5.0)
		add_child(_stone_flight_shadow)
		_sync_stone_flight_shadow()


# Queda da flecha da chuva: o nó fica parado no ponto de impacto (rotação PI/2 →
# eixo x local aponta pra baixo na tela); os filhos visuais começam RAIN_FALL_HEIGHT
# px pra cima (local −x) e descem até a posição original. A sombra no chão fica
# mais visível conforme a flecha se aproxima. No fim do tween: _rain_land().
func _start_rain_fall() -> void:
	set_deferred("monitoring", false)
	# Vem do céu: Y-sort pela origem no chão, sem o z −1 do voo rasante.
	z_index = 0
	if trail != null:
		trail.clear_points()
		trail.visible = false
	var tw := create_tween().set_parallel(true)
	for c in get_children():
		if not (c is Node2D) or String(c.name) in RAIN_NON_VISUAL_CHILDREN:
			continue
		var n2d := c as Node2D
		var rest: Vector2 = n2d.position
		n2d.position = rest + Vector2(-RAIN_FALL_HEIGHT, 0.0)
		tw.tween_property(n2d, "position", rest, RAIN_FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_rain_shadow = _make_rain_shadow()
	add_child(_rain_shadow)
	if not is_stone:
		tw.tween_property(_rain_shadow, "scale", Vector2.ONE, RAIN_FALL_TIME)
	tw.tween_property(_rain_shadow, "modulate:a", 1.0, RAIN_FALL_TIME)
	tw.chain().tween_callback(_rain_land)


func _make_rain_shadow() -> Polygon2D:
	var poly := _make_stone_shadow(0.25) if is_stone else Polygon2D.new()
	poly.name = "RainShadow"
	poly.z_index = -1
	poly.modulate.a = 0.4
	if is_stone:
		# Compensa a rotação da flecha. Mantém a silhueta no grid durante o fade.
		poly.rotation = -PI / 2.0
		return poly

	# Elipse das outras flechas em coordenadas locais da flecha girada.
	var pts := PackedVector2Array()
	for i in 12:
		var t: float = TAU * float(i) / 12.0
		var screen := Vector2(cos(t) * 6.0, sin(t) * 2.5)
		pts.append(screen.rotated(-PI / 2.0))
	poly.polygon = pts
	poly.color = Color(0.0, 0.0, 0.0, 0.35)
	poly.scale = Vector2(0.3, 0.3)
	return poly


func _make_stone_shadow(opacity: float, half_width: int = 7) -> Polygon2D:
	var poly := Polygon2D.new()
	var edge := half_width - 1
	var cap := half_width - 3
	poly.polygon = PackedVector2Array([
		Vector2(-cap, -3), Vector2(cap, -3), Vector2(cap, -2), Vector2(edge, -2),
		Vector2(edge, -1), Vector2(half_width, -1), Vector2(half_width, 1), Vector2(edge, 1),
		Vector2(edge, 2), Vector2(cap, 2), Vector2(cap, 3), Vector2(-cap, 3),
		Vector2(-cap, 2), Vector2(-edge, 2), Vector2(-edge, 1), Vector2(-half_width, 1),
		Vector2(-half_width, -1), Vector2(-edge, -1), Vector2(-edge, -2), Vector2(-cap, -2),
	])
	poly.color = Color(0.0, 0.0, 0.0, opacity)
	return poly


func _sync_stone_flight_shadow() -> void:
	if _stone_flight_shadow != null:
		_stone_flight_shadow.global_rotation = 0.0


# Pouso da flecha da chuva. Acha o inimigo válido mais próximo em RAIN_IMPACT_RADIUS
# e aplica: dano (com crítico, sem curva de perfuração), painel "arrow_rain", som, cadeia
# (1 por chuva), queima, gelo (sem área: não é primária), Maré, Pedra (stun 1 por
# chuva, respingo de raio RAIN_STONE_SPLASH_RADIUS). Sem knockback, Arbusto,
# Esquivando, Adrenalina, espectral, gráviton etc. Sem alvo: Pedra/Maré explodem no
# chão; o resto só crava. Pedra/Maré somem; as outras cravam RAIN_STICK_TIME.
func _rain_land() -> void:
	if not is_inside_tree() or is_stuck:
		return
	if _rain_shadow != null and is_instance_valid(_rain_shadow):
		_rain_shadow.queue_free()
	_rain_shadow = null
	if is_stone:
		stone_aoe_radius = RAIN_STONE_SPLASH_RADIUS
	var target: Node = _rain_find_target()
	if target != null:
		var target_pos: Vector2 = (target as Node2D).global_position
		# Curse antes do dano (conversão precisa enxergar o debuff se o hit matar).
		if is_curse:
			_apply_curse_to(target)
		if target.is_in_group("stone_cube"):
			target._arrow_hit_flag = true
		# Crítico igual ao tiro normal (Rafa: "tem que critar"): mult no dano + número
		# amarelo; também aumenta a duração do stun da Pedra (abaixo).
		var dmg_to_apply: float = damage
		var crit_info: Dictionary = {"crit": false, "mult": 1.0}
		var p_crit := get_tree().get_first_node_in_group("player")
		if p_crit != null and p_crit.has_method("roll_crit"):
			crit_info = p_crit.roll_crit()
		if bool(crit_info.get("crit", false)):
			dmg_to_apply *= float(crit_info.get("mult", 1.0))
			CritFeedback.mark_next_hit_crit(target)
		var was_alive: bool = (not ("hp" in target)) or float(target.hp) > 0.0
		target.take_damage(dmg_to_apply)
		_notify_player_dmg_kill(dmg_to_apply, "arrow_rain", was_alive, target)
		if is_stone:
			_play_stone_impact(global_position)
		else:
			_play_oneshot(impact_sound, global_position, sound_volume_db, 0.7)
		_proc_chain_lightning(target)
		if is_fire and is_instance_valid(target):
			_apply_burn_to(target)
		if is_ice and is_instance_valid(target):
			_apply_freeze_to(target)
			if ice_area_enabled and is_primary_arrow:
				_spawn_ice_slow_area_at(global_position)
		if is_tide:
			_apply_tide_on_hit(target_pos, target if is_instance_valid(target) else null)
		if is_stone:
			var do_stun: bool = _rain_try_stun()
			if do_stun and is_instance_valid(target):
				var stone_stun: float = stone_stun_duration
				if bool(crit_info.get("crit", false)):
					stone_stun *= float(crit_info.get("mult", 1.0))
				_apply_stone_stun(target, stone_stun)
			_spawn_stone_aoe(target if is_instance_valid(target) else null, STONE_SPLASH_PCT, do_stun)
	else:
		if is_stone:
			_play_stone_impact(global_position)
			_spawn_stone_aoe(null, STONE_LAND_PCT, _rain_try_stun())
		if is_tide:
			_apply_tide_on_hit(global_position)
	if is_stone or is_tide:
		_die()
		return
	stick_pullback = 0.0  # flecha da chuva: origem fica no chao (sem recuo)
	_stick_in_place(RAIN_STICK_TIME)


# Inimigo válido mais próximo do ponto de impacto (só grupo "enemy"; ignora
# aliados/estruturas/mortos/liberando).
func _rain_find_target() -> Node:
	var best: Node = null
	var best_d: float = RAIN_IMPACT_RADIUS * RAIN_IMPACT_RADIUS
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var en: Node = e
		if en.is_queued_for_deletion() or not en.has_method("take_damage"):
			continue
		if ("hp" in en) and float(en.hp) <= 0.0:
			continue
		if en.is_in_group("ally") or en.is_in_group("tank_ally") or en.is_in_group("structure"):
			continue
		var d: float = global_position.distance_squared_to((en as Node2D).global_position)
		if d <= best_d:
			best_d = d
			best = en
	return best


# Stun da Pedra na chuva: 1 por chuva (rain_ctx), nunca o token do ataque normal.
func _rain_try_stun() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not ("stone_arrow_level" in p) or int(p.stone_arrow_level) <= 0:
		return false
	return rain_ctx != null and rain_ctx.try_stun()


# Glow suave das flechas elementais que emitem luz (fogo, gelo, maldição, raio):
# uma PointLight2D pequena, colorida. No crepúsculo do mapa 1 ela ilumina o chão
# em volta da flecha. Pedra/maré/normal não brilham.
const GLOW_COLORS: Dictionary = {
	"fire": Color(1.0, 0.55, 0.2),
	"ice": Color(0.55, 0.85, 1.0),
	"curse": Color(0.72, 0.38, 1.0),
	"chain": Color(1.0, 0.92, 0.4),
}
const GLOW_ENERGY: float = 0.75
const GLOW_SCALE: float = 0.28
static var _glow_texture: GradientTexture2D


func _apply_elemental_glow() -> void:
	if is_stone or is_tide:
		return
	var key: String = ""
	if is_fire:
		key = "fire"
	elif is_ice:
		key = "ice"
	elif is_curse:
		key = "curse"
	elif is_chain:
		key = "chain"
	if key == "":
		return
	if _glow_texture == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 1))
		grad.set_color(1, Color(1, 1, 1, 0))
		grad.add_point(0.3, Color(1, 1, 1, 0.5))
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = grad
		_glow_texture.width = 96
		_glow_texture.height = 96
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(1.0, 0.5)
	var light := PointLight2D.new()
	light.name = "ElementGlow"
	light.texture = _glow_texture
	light.texture_scale = GLOW_SCALE
	light.color = GLOW_COLORS[key]
	light.energy = GLOW_ENERGY
	add_child(light)


const PIERCING_BASE_SCALE: float = 1.1


func _apply_stone_visuals() -> void:
	# Esconde a flecha normal, mostra o sprite da pedra (StoneSprite, 4 frames
	# rolando) e troca o trail por um rastro de poeira terroso.
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if normal_sprite != null:
		normal_sprite.visible = false
	var fire_sprite := get_node_or_null("FireSprite") as AnimatedSprite2D
	if fire_sprite != null:
		fire_sprite.visible = false
	var stone_sprite := get_node_or_null("StoneSprite") as AnimatedSprite2D
	if stone_sprite != null:
		stone_sprite.visible = true
		stone_sprite.modulate = Color.WHITE
		# Garante a pedra renderizando ACIMA do rastro (senão a cabeça opaca do
		# trail fica "em cima" do sprite).
		stone_sprite.z_index = 1
		# L2+: pedra maior (visual + hitbox).
		if stone_size_scale != 1.0:
			stone_sprite.scale = Vector2(stone_size_scale, stone_size_scale)
			var col := get_node_or_null("CollisionShape2D")
			if col is Node2D:
				(col as Node2D).scale = (col as Node2D).scale * stone_size_scale
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		grad.colors = PackedColorArray([
			Color(0.55, 0.47, 0.38, 0.0),  # cauda: poeira transparente
			Color(0.74, 0.66, 0.56, 0.55)  # cabeça: poeira terrosa (atrás da pedra)
		])
		trail.gradient = grad
		trail.default_color = Color.WHITE
		# Cabeça ~altura da pedra (8px), afunilando até uma cauda fininha.
		trail.width = 7.0
		var wc := Curve.new()
		wc.add_point(Vector2(0.0, 0.12))  # cauda: bem fina
		wc.add_point(Vector2(1.0, 1.0))   # cabeça: largura cheia (junto da pedra)
		trail.width_curve = wc
		# Rastro curto (~ tamanho do sprite na velocidade lenta da pedra).
		trail_max_points = 7


func _apply_tide_visuals() -> void:
	# Jato d'água: esconde a flecha normal e mostra o jato (8 quadros: corpo
	# ondulando, faixas correndo pra trás, espuma na cabeça) + gotículas soltando
	# atrás. Tudo na paleta da poça. Estoura no impacto (não crava — ver _on_hit).
	# Sons normais de flecha zerados; o jato usa os próprios sons de água.
	# Chuva de Flechas: o desenho cai do céu igual (cabeça pra baixo, gotículas
	# ficam pra cima no rastro da queda).
	impact_sound = null
	object_impact_sound = null
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if normal_sprite != null:
		normal_sprite.visible = false
	var water := AnimatedSprite2D.new()
	water.name = "TideSprite"
	water.sprite_frames = _build_sheet_frames(TIDE_PROJ_SHEET, TIDE_PROJ_FRAME.x, TIDE_PROJ_FRAME.y,
		TIDE_PROJ_FRAMES, TIDE_PROJ_FPS, true)
	water.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water.z_index = 1
	water.modulate.a = TIDE_PROJ_ALPHA
	water.scale.y = 0.8  # Afina o desenho no eixo transversal ao voo.
	# Cabeça do jato na origem do projétil (colisão); o corpo fica pra trás.
	water.offset = Vector2(TIDE_PROJ_FRAME) * 0.5 - TIDE_PROJ_HEAD
	add_child(water)
	water.play(&"default")
	# Quadro inicial aleatório: Multi Arrow não sai com os jatos todos sincronizados.
	water.frame = randi() % TIDE_PROJ_FRAMES
	_tide_sprite = water
	_sync_tide_flip()
	water.add_child(_make_tide_droplets())
	# Disparo soa como água (a flecha já toca o ShootSound no _ready — só troca o stream).
	if shoot_sound != null:
		shoot_sound.stream = TIDE_SHOOT_SOUND
	# Rastro fino e comprido na cor da poça (o jato "puxa" um fio d'água).
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		grad.colors = PackedColorArray([
			Color(TIDE_COL_LIGHT, 0.0),  # cauda: transparente
			Color(TIDE_COL_BODY, 0.35),  # cabeça: bem leve (a cauda do jato já some)
		])
		trail.gradient = grad
		trail.default_color = Color.WHITE
		trail.width = 3.0
		var wc := Curve.new()
		wc.add_point(Vector2(0.0, 0.15))  # cauda fina
		wc.add_point(Vector2(1.0, 1.0))   # cabeça cheia
		trail.width_curve = wc
		trail_max_points = 13


var _tide_sprite: AnimatedSprite2D = null


# Jato indo pra esquerda: espelha em y pro brilho/espuma continuarem em cima
# (senão a rotação de ~180° deixa o jato de cabeça pra baixo). Chamado no _ready e
# a cada frame de voo (ricochete/espectral mudam a direção).
func _sync_tide_flip() -> void:
	if _tide_sprite != null:
		_tide_sprite.flip_v = cos(rotation) < 0.0


# Gotículas soltando atrás do jato: pixels na paleta da poça que saem pra trás,
# caem um pouco (gravidade pra baixo na tela) e somem. Coordenadas globais, então
# ficam no caminho em vez de seguir o jato.
func _make_tide_droplets() -> CPUParticles2D:
	var pt := CPUParticles2D.new()
	pt.name = "TideDroplets"
	pt.local_coords = false
	pt.amount = 14
	pt.lifetime = 0.3
	pt.position = Vector2(-2.0, 0.0)
	pt.direction = Vector2.LEFT
	pt.spread = 35.0
	pt.initial_velocity_min = 10.0
	pt.initial_velocity_max = 45.0
	pt.gravity = Vector2(0.0, 90.0)
	pt.scale_amount_min = 1.0
	pt.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([
		Color(TIDE_COL_SHINE, TIDE_PROJ_ALPHA), Color(TIDE_COL_LIGHT, TIDE_PROJ_ALPHA),
		Color(TIDE_COL_BODY, 0.0)])
	pt.color_ramp = ramp
	return pt


func _apply_chain_visuals() -> void:
	# Identidade visual da Cadeia de Raios (todos os níveis): flecha + rastro
	# amarelos elétricos. A Cadeia é exclusiva dos outros elementais, então não
	# concorre com fogo/gelo/etc no tint.
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if normal_sprite != null:
		# Amarelo elétrico (alinhado com a cor da faísca). modulate > 1 dá brilho.
		normal_sprite.modulate = Color(1.6, 1.4, 0.35, 1.0)
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 0.85, 0.2, 0.0),   # cauda: amarelo transparente
			Color(1.0, 0.85, 0.2, 0.85),  # cabeça: amarelo elétrico
		])
		trail.gradient = grad
		trail.default_color = Color(1.0, 0.85, 0.2, 1.0)


func _apply_tide_on_hit(center: Vector2, exclude: Node = null) -> void:
	# Debuff de Vulnerabilidade em ÁREA (raio = stun da Pedra L1) em todos os enemies.
	# Splash: além do debuff, dano leve (`tide_splash_damage`, escala com Dano) nos
	# inimigos do raio EXCETO o alvo direto (`exclude`, que já levou o hit cheio).
	# Estouro sem alvo (parede / fim de alcance) passa exclude=null → todos levam.
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if (e as Node).is_queued_for_deletion():
			continue
		if center.distance_to((e as Node2D).global_position) <= tide_radius:
			TideVulnerability.apply_to(e, tide_debuff_duration, tide_debuff_max_stacks, tide_per_stack)
			if tide_splash_damage > 0.0 and e != exclude and e.has_method("take_damage"):
				var was_alive_t: bool = (not ("hp" in e)) or float(e.hp) > 0.0
				e.take_damage(tide_splash_damage)
				# Fonte própria "tide_splash" → linha separada no painel (antes somava em "Flecha").
				_notify_player_dmg_kill(tide_splash_damage, "tide_splash", was_alive_t, e)
	_spawn_tide_vfx(center)
	# Som do impacto bem baixo (a bolha estoura — não é um baque forte). Throttle
	# global: multi-arrow estoura várias bolhas juntas → toca só 1 splash por janela.
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_tide_sound_msec >= TIDE_SOUND_THROTTLE_MS:
		_last_tide_sound_msec = now_ms
		_play_oneshot(TIDE_HIT_SOUND, center, -24.0, 1.5)


func _spawn_tide_vfx(center: Vector2) -> void:
	# Poça no chão (atrás de tudo): dura 2.5s sumindo em fade gradual.
	_spawn_tide_puddle(center)
	# Splash do impacto. (O anel "ondas da área" foi removido — poluía a tela.)
	_spawn_oneshot_anim(TIDE_IMPACT_SHEET, 32, 32, 4, center, 18.0, 5, 1.0, false)


func _spawn_tide_puddle(center: Vector2) -> void:
	# Mesma animação da geada (FrostFloorFx, estilo STYLE_TIDE): a poça nasce do
	# centro com um brilho azul, respingos em volta, gotas que saltam e caem,
	# cintila e derrete pelas pontas no fim. Decal no z −1 absoluto (chão).
	var fx := FrostFloorFx.create(TIDE_PUDDLE_OFFSETS, TIDE_PUDDLE_DURATION, TIDE_PUDDLE_FADE,
		TIDE_PUDDLE_ALPHA, FrostFloorFx.STYLE_TIDE)
	fx.position = center
	get_tree().current_scene.add_child(fx)
	fx.global_position = center


func _spawn_oneshot_anim(sheet: Texture2D, fw: int, fh: int, frames: int, pos: Vector2, fps: float, z: int, scl: float, fade: bool = false) -> void:
	if sheet == null:
		return
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = _build_sheet_frames(sheet, fw, fh, frames, fps, false)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = z
	spr.scale = Vector2(scl, scl)
	spr.global_position = pos
	get_tree().current_scene.add_child(spr)
	spr.play(&"default")
	spr.animation_finished.connect(spr.queue_free)
	# Fade-out ao longo da animação (anel da área "evaporando").
	if fade:
		var dur: float = float(frames) / maxf(fps, 0.01)
		var tw := spr.create_tween()
		tw.tween_property(spr, "modulate:a", 0.0, dur)


func _build_sheet_frames(sheet: Texture2D, fw: int, fh: int, frames: int, fps: float, loop: bool) -> SpriteFrames:
	var sf := SpriteFrames.new()  # já vem com a animação "default"
	sf.set_animation_loop(&"default", loop)
	sf.set_animation_speed(&"default", fps)
	for i in frames:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * fw, 0, fw, fh)
		sf.add_frame(&"default", at)
	return sf


func _apply_piercing_visuals() -> void:
	# Tint azul + trail azul + sprite/trail 1.1× pra destacar.
	var sprite_node := get_node_or_null("Sprite2D")
	if sprite_node is CanvasItem:
		(sprite_node as CanvasItem).modulate = Color(0.55, 0.85, 1.7, 1.0)
	if sprite_node is Node2D:
		(sprite_node as Node2D).scale = Vector2.ONE * PIERCING_BASE_SCALE
	if trail != null:
		trail.default_color = Color(0.35, 0.65, 1.0, 1.0)
		trail.width *= PIERCING_BASE_SCALE
		# Substitui o gradient default (roxo) por um gradient azul — sem isso o
		# default_color não aparece (gradient sobrescreve a cor da linha).
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		grad.colors = PackedColorArray([
			Color(0.35, 0.65, 1.0, 0.0),
			Color(0.35, 0.65, 1.0, 0.85),
		])
		trail.gradient = grad


func _try_spawn_fire_trail() -> void:
	# O dano continua centrado nos pontos da flecha. O desenho de cada
	# segmento começa no ponto anterior para deixar o caminho contínuo.
	if not _fire_trail_initialized:
		_fire_trail_initialized = true
		_fire_trail_last_pos = global_position
		_spawn_fire_trail_segment(global_position)
		return
	if global_position.distance_to(_fire_trail_last_pos) >= FIRE_TRAIL_SPACING:
		_spawn_fire_trail_segment(_fire_trail_last_pos)
		_fire_trail_last_pos = global_position


func _spawn_fire_trail_segment(start: Vector2) -> void:
	var seg := FIRE_TRAIL_SCENE.instantiate() as FireTrail
	seg.damage_per_second = fire_trail_dps
	_get_world().add_child(seg)
	seg.global_position = global_position
	seg.scale = Vector2.ONE * fire_trail_scale
	seg.start_offset = seg.to_local(start)


func _apply_fire_visuals() -> void:
	# Esconde sprite normal, mostra a flecha de fogo animada, e troca o gradient
	# do trail por um suave 4-stop fogo (transparente→vermelho→laranja→amarelo)
	# pra ficar smooth ao invés de cor sólida abrupta.
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if normal_sprite != null:
		normal_sprite.visible = false
	var fire_sprite := get_node_or_null("FireSprite") as AnimatedSprite2D
	if fire_sprite != null:
		fire_sprite.visible = true
		fire_sprite.modulate = Color.WHITE
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
		grad.colors = PackedColorArray([
			Color(0.85, 0.18, 0.10, 0.0),  # tail: vermelho-escuro transparente
			Color(0.95, 0.30, 0.15, 0.55), # core: vermelho
			Color(1.00, 0.55, 0.20, 0.85), # mid: laranja
			Color(1.00, 0.85, 0.35, 0.95)  # head: amarelo-laranja brilhante
		])
		trail.gradient = grad
		trail.default_color = Color.WHITE  # com gradient, default_color só multiplica
		trail.width = 2.2  # um tico mais grosso pra ficar tipo "glow"


func _apply_ricochet_visuals() -> void:
	# Tint ciano-claro discreto + trail ciano. Não sobrescreve fire/curse —
	# multiplica pra não anular o visual elemental quando combinado.
	var sprite_node := get_node_or_null("Sprite2D") as Sprite2D
	if sprite_node != null:
		var current: Color = sprite_node.modulate
		# Mantém o tom original mas puxa pra ciano (+ no canal B/G).
		sprite_node.modulate = Color(current.r * 0.85, current.g * 1.05, current.b * 1.4, current.a)
	if trail != null and trail.gradient == null:
		# Só sobrescreve trail se ainda não tem gradient elemental (fogo/maldição).
		trail.default_color = Color(0.55, 0.95, 1.0, 0.85)
		trail.width = max(trail.width, 1.8)


func _apply_ice_visuals() -> void:
	# Tinge sprite normal de azul-claro + trail ciano-branco + emite snowflakes
	# pequenos pelo caminho (CPUParticles2D em coords globais — viram rastro
	# natural conforme a flecha se move).
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if normal_sprite != null:
		normal_sprite.modulate = Color(0.55, 0.95, 1.7, 1.0)
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		grad.colors = PackedColorArray([
			Color(0.55, 0.85, 1.0, 0.0),  # tail: azul transparente
			Color(0.75, 0.95, 1.0, 0.55),  # mid: ciano-claro
			Color(1.00, 1.00, 1.00, 0.95)  # head: branco
		])
		trail.gradient = grad
		trail.default_color = Color.WHITE
		trail.width = 2.0
	_spawn_snowflake_emitter()


func _spawn_snowflake_emitter() -> void:
	var snow := CPUParticles2D.new()
	snow.texture = SNOWFLAKE_TEXTURE
	snow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	snow.amount = 12
	snow.lifetime = 0.55
	snow.preprocess = 0.15  # já começa com algumas no ar pra não "engatilhar"
	snow.local_coords = false  # mundo: snowflakes ficam pra trás conforme a flecha voa
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	snow.emission_sphere_radius = 3.0
	snow.spread = 180.0  # todas as direções (rastro + nuvem ao redor)
	snow.initial_velocity_min = 6.0
	snow.initial_velocity_max = 18.0
	snow.gravity = Vector2.ZERO
	snow.scale_amount_min = 0.35
	snow.scale_amount_max = 0.55
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.9),
		Color(0.9, 0.95, 1.0, 0.0),
	])
	snow.color_ramp = ramp
	snow.z_index = -1
	add_child(snow)


func _apply_curse_visuals() -> void:
	# Tinge sprite normal de roxo + trail roxo com gradient suave (transparente
	# → violeta escuro → roxo brilhante). Mantém o sprite original (não swap).
	# Compatível com piercing — multiplica o modulate em vez de sobrescrever.
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	if normal_sprite != null:
		# Se já tem tint dourado do piercing, mistura — mas pra clareza visual
		# da maldição, força o roxo (piercing curse = ainda visual de maldição).
		normal_sprite.modulate = Color(1.5, 0.7, 1.8, 1.0)
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
		grad.colors = PackedColorArray([
			Color(0.30, 0.05, 0.45, 0.0),  # tail: roxo-escuro transparente
			Color(0.45, 0.15, 0.70, 0.55), # core: violeta
			Color(0.70, 0.30, 1.00, 0.85), # mid: roxo brilhante
			Color(0.90, 0.65, 1.00, 0.95)  # head: lavanda clara
		])
		trail.gradient = grad
		trail.default_color = Color.WHITE
		trail.width = 2.2


func _apply_hitbox_scale() -> void:
	# Multiplica sobre o scale base do piercing (1.1) se já foi aplicado.
	var col := get_node_or_null("CollisionShape2D")
	if col is Node2D:
		(col as Node2D).scale = Vector2(hitbox_scale, hitbox_scale)
	var sprite_node := get_node_or_null("Sprite2D")
	if sprite_node is Node2D:
		var current: Vector2 = (sprite_node as Node2D).scale
		(sprite_node as Node2D).scale = current * hitbox_scale


func set_direction(dir: Vector2) -> void:
	direction = dir.normalized()
	rotation = direction.angle()
	_sync_stone_flight_shadow()
	# Origem do "lançamento" (a posição já foi setada pelo spawner antes daqui).
	_spawn_pos = global_position
	if trail != null:
		trail.clear_points()
		trail.add_point(global_position)


func _physics_process(delta: float) -> void:
	# Chuva: o nó não anda (só o desenho cai, via tween em _start_rain_fall).
	if is_rain or is_stuck:
		return
	_sync_tide_flip()
	if is_spectral:
		_update_spectral(delta)
		return
	position += direction * speed * delta
	if trail != null:
		trail.add_point(global_position)
		while trail.get_point_count() > trail_max_points:
			trail.remove_point(0)
	_tick_fire_trail(delta)


# Rastro de fogo no caminho da flecha (normal e espectral): espera o delay inicial e
# depois dropa segmentos por distância percorrida.
func _tick_fire_trail(delta: float) -> void:
	if not fire_trail_enabled:
		return
	if _fire_trail_delay_remaining > 0.0:
		_fire_trail_delay_remaining -= delta
	else:
		_try_spawn_fire_trail()


func _update_spectral(delta: float) -> void:
	# Re-mira se o alvo sumiu/morreu.
	if spectral_target == null or not is_instance_valid(spectral_target) \
			or (spectral_target as Node).is_queued_for_deletion() \
			or (("hp" in spectral_target) and float(spectral_target.hp) <= 0.0):
		spectral_target = _pick_random_enemy_in(global_position, SPECTRAL_RETARGET_RADIUS, null)
		if spectral_target == null:
			_die()
			return
	var tp: Vector2 = (spectral_target as Node2D).global_position
	direction = (tp - global_position).normalized()
	rotation = direction.angle()
	if trail != null:
		trail.add_point(global_position)
		while trail.get_point_count() > trail_max_points:
			trail.remove_point(0)
	if global_position.distance_to(tp) <= SPECTRAL_ARRIVE_DIST:
		_spectral_strike()
		return
	position += direction * SPECTRAL_HOMING_SPEED * delta
	_tick_fire_trail(delta)


# Sorteia um inimigo vivo dentro de `radius` de `center`, ignorando aliados/estruturas
# e o `exclude`. Retorna null se não houver candidato.
func _pick_random_enemy_in(center: Vector2, radius: float, exclude: Node) -> Node:
	var rsq: float = radius * radius
	var candidates: Array[Node] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == exclude or not is_instance_valid(e) or not (e is Node2D):
			continue
		if (e as Node).is_queued_for_deletion():
			continue
		if ("hp" in e) and float(e.hp) <= 0.0:
			continue
		if (e as Node).is_in_group("tank_ally") or (e as Node).is_in_group("structure") or (e as Node).is_in_group("ally"):
			continue
		if center.distance_squared_to((e as Node2D).global_position) <= rsq:
			candidates.append(e)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


# Spawna `count` flechas espectrais a partir de `origin`, cada uma com `base_dmg`. Aplica
# as travas: piso de dano (não spawna abaixo de SPECTRAL_MIN_DAMAGE) e teto global de
# espectrais vivas. `gen` = geração (pro decaimento). `exclude` = o inimigo recém-morto
# (não vira alvo). Toca o SFX 1× por burst (throttle global).
func _spawn_spectral_burst(origin: Vector2, base_dmg: float, count: int, gen: int, exclude: Node) -> void:
	if base_dmg < SPECTRAL_MIN_DAMAGE:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("_stamp_spectral_effects"):
		return
	if player.arrow_scene == null:
		return
	var spawned: int = 0
	for _i in count:
		if _spectral_alive >= SPECTRAL_MAX_ALIVE:
			break
		var tgt := _pick_random_enemy_in(origin, SPECTRAL_RETARGET_RADIUS, exclude)
		if tgt == null:
			break
		var sp = player.arrow_scene.instantiate()
		sp.is_spectral = true
		sp.damage = base_dmg
		sp.spectral_count = count
		sp.spectral_gen = gen
		sp.spectral_target = tgt
		sp.source = source            # propaga o atirador original (player)
		sp.play_shoot_sound = false   # SFX é o da espectral, tocado abaixo
		sp.telemetry_source_id = "spectral"
		sp.lifetime = 4.0             # tempo de voo de sobra (homing + re-mira)
		sp.global_position = origin
		player._stamp_spectral_effects(sp)
		_get_world().add_child(sp)
		if sp.has_method("set_direction"):
			var d: Vector2 = ((tgt as Node2D).global_position - origin)
			sp.set_direction(d if d.length() > 0.01 else Vector2.RIGHT)
		spawned += 1
	if spawned > 0:
		_play_spectral_sfx(origin)


func _play_spectral_sfx(pos: Vector2) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _spectral_sfx_until_ms < SPECTRAL_SFX_THROTTLE_MS:
		return
	_spectral_sfx_until_ms = now
	# load (não preload) + guarda: asset faltando = sem som, nunca quebra a flecha.
	var sfx := load(SPECTRAL_SFX_PATH) as AudioStream
	if sfx == null:
		return
	# Volume mais baixo + fade-out no fim (max_duration 1.0 > fade_out 0.4).
	_play_oneshot(sfx, pos, -20.0, 1.0, 0.0, 1.0, 0.0, 0.4)


# Chegada da espectral no alvo: aplica dano (sem crit, sem curva de perfuração) + o
# pacote de efeitos via os helpers já existentes. Se matar, encadeia o próximo burst a
# 60% do dano. Sempre termina com _die.
func _spectral_strike() -> void:
	var target: Node = spectral_target
	if target == null or not is_instance_valid(target):
		_die()
		return
	var death_pos: Vector2 = (target as Node2D).global_position
	# Curse antes do dano (conversão precisa enxergar o debuff se o hit matar).
	if is_curse:
		_apply_curse_to(target)
	if target.is_in_group("stone_cube"):
		target._arrow_hit_flag = true
	var was_alive: bool = (not ("hp" in target)) or float(target.hp) > 0.0
	target.take_damage(damage)
	_notify_player_dmg_kill(damage, "spectral", was_alive, target)
	if target.has_method("apply_knockback"):
		target.apply_knockback(direction, knockback_strength)
	_proc_chain_lightning(target)
	if is_fire and is_instance_valid(target):
		_apply_burn_to(target)
	if is_ice and is_instance_valid(target):
		_apply_freeze_to(target)
		if ice_area_enabled:
			_spawn_ice_slow_area_at(global_position)
	if is_tide:
		_apply_tide_on_hit(death_pos, target if is_instance_valid(target) else null)
	if is_stone:
		var do_stun: bool = _consume_stone_stun_token()
		if do_stun and is_instance_valid(target):
			_apply_stone_stun(target, stone_stun_duration)
		_spawn_stone_aoe(target if is_instance_valid(target) else null, STONE_SPLASH_PCT, do_stun)
	if is_graviton:
		_spawn_graviton_pulse()
	if is_repulsor:
		_spawn_repulsor_wave()
	# Matou? → encadeia (contagem do nível, 60% do dano). Travas no _spawn_spectral_burst.
	var killed: bool = was_alive and (not is_instance_valid(target) \
		or (("hp" in target) and float(target.hp) <= 0.0))
	if killed:
		_spawn_spectral_burst(death_pos, damage * 0.60, spectral_count, spectral_gen + 1, target)
	_die()


func _on_hit(body: Node) -> void:
	if is_stuck:
		return
	# Ignora colisão SÓ com o próprio shooter (ex: flecha da torre passa pela torre).
	# Outras flechas (ex: do player) colidem normalmente com aliados.
	if source != null and _is_descendant_of(body, source):
		return
	# Evita re-acertar o mesmo body enquanto perfurando.
	if body in _hit_bodies:
		return
	_hit_bodies.append(body)

	# Sobe o parent chain pra achar quem tem take_damage — o body que entra na
	# colisão pode ser um StaticBody2D filho (caso da torre).
	var target: Node = _find_damageable(body)
	# Escombro de estrutura (is_dead): já saiu dos grupos "structure"/"ally", então
	# cairia no ramo de inimigo (som de acerto sem dano). Passa direto, em silêncio.
	if target != null and "is_dead" in target and bool(target.is_dead) and not target.is_in_group("enemy"):
		_hit_bodies.erase(body)
		return
	# Aliado móvel (claudio_druida tem "tank_ally"): flecha passa silenciosa pra não
	# atrapalhar mira do player em inimigos atrás dele.
	if target != null and target.is_in_group("tank_ally"):
		_hit_bodies.erase(body)
		return
	# Estrutura estática aliada (torre tem "structure" + "ally" mas NÃO tank_ally):
	# bloqueia flecha como parede (não causa dano).
	if target != null and target.is_in_group("structure"):
		if is_stone:
			_play_stone_impact(global_position)
		else:
			_play_oneshot(object_impact_sound, global_position, sound_volume_db, 0.7)
		# Fúria da Maré: a bolha estoura ao bater na estrutura igual numa parede
		# (debuff de Vulnerabilidade + splash + VFX). Sem isso ela grudava na torre.
		if is_tide:
			_apply_tide_on_hit(global_position)
		# Graviton: pulso ao bater na estrutura. Com perfuração também procca em
		# cada estrutura atravessada (a flecha continua e pode bater em outra).
		if is_graviton:
			_spawn_graviton_pulse()
		if is_repulsor:
			_spawn_repulsor_wave()
		# Pedra: cravar em estrutura também estoura o AoE (pega todos no raio).
		if is_stone:
			_spawn_stone_aoe(null, STONE_LAND_PCT, _consume_stone_stun_token())
		if is_piercing:
			_pierce_hits += 1
			_spawn_pierce_hit_effect(_pierce_hits == 3)
			return
		# Ricochete em estrutura: redireciona pra próximo enemy (igual em walls).
		if is_ricochet and ricochet_hops_remaining > 0:
			if _perform_ricochet(target):
				return
		# Pedra e Maré estilhaçam/estouram (não cravam) — feedback é a anim de impacto.
		if is_stone or is_tide:
			_die()
			return
		_stick_in_place(stick_surface_duration, target)
		return
	# Outros aliados (futuros, ex: aliados convertidos pela maldição): passa também.
	if target != null and target.is_in_group("ally"):
		_hit_bodies.erase(body)
		return
	if target != null:
		# Aplica curse ANTES do take_damage — se o dano matar, o try_convert_on_death
		# precisa enxergar o CurseDebuff anexado pra rolar a chance de virar aliado.
		# Burn pode ficar antes ou depois (não tem mecânica de conversão).
		if is_curse:
			_apply_curse_to(target)
		# Curva de dano da perfuração:
		#   1º alvo  → damage * pierce_first_dmg_mult (bonus do upgrade)
		#   2º alvo  → damage cru (100%)
		#   3º+ alvo → damage × 0.85 (-15% por atravessar muita gente)
		var dmg_to_apply: float = damage
		if _pierce_hits == 0:
			dmg_to_apply *= pierce_first_dmg_mult
		elif _pierce_hits >= 2:
			dmg_to_apply *= PIERCE_LATE_DMG_MULT
		# Sinaliza pro stone_cube que esse hit é de flecha (cancela ataque dele).
		# Ticks/aliados/estruturas não setam o flag e não cancelam.
		if target.is_in_group("stone_cube"):
			target._arrow_hit_flag = true
		# Crit roll: aplica multiplier de dano + knockback bonus + visual amarelo.
		# Player lookup via group pra cobrir flechas da torre (source = torre).
		var crit_info: Dictionary = {"crit": false, "mult": 1.0}
		var p_arrow_crit := get_tree().get_first_node_in_group("player")
		if p_arrow_crit != null and p_arrow_crit.has_method("roll_crit"):
			crit_info = p_arrow_crit.roll_crit()
		if bool(crit_info.get("crit", false)):
			dmg_to_apply *= float(crit_info.get("mult", 1.0))
			CritFeedback.mark_next_hit_crit(target)
		var _was_alive_arrow: bool = (not ("hp" in target)) or float(target.hp) > 0.0
		target.take_damage(dmg_to_apply)
		_notify_player_dmg_kill(dmg_to_apply, _resolve_dmg_source_id(), _was_alive_arrow, target, true)
		# Flecha Espectral: se ESTA flecha (não-espectral) matou e o player tem o
		# upgrade, nasce o burst inicial do cadáver. Espectrais NÃO entram aqui
		# (não conectam body_entered), evitando recursão dupla.
		# Só procca pra flechas DO PLAYER (source no grupo "player"). Flechas da
		# torre de flechas (source = torre) e de outras fontes aliadas NÃO disparam
		# o burst — espectral é propriedade do arco do player, não da munição em si.
		var _src_is_player: bool = source != null and is_instance_valid(source) and source.is_in_group("player")
		if _src_is_player and not is_spectral and not suppress_spectral and _was_alive_arrow and (not is_instance_valid(target) \
				or (("hp" in target) and float(target.hp) <= 0.0)):
			var _p_sp := get_tree().get_first_node_in_group("player")
			if _p_sp != null and _p_sp.has_method("_spectral_try_consume_kill") and _p_sp._spectral_try_consume_kill():
				var _dpos: Vector2 = global_position
				if is_instance_valid(target):
					_dpos = (target as Node2D).global_position
				# Base = dano NOMINAL da flecha (sem crit/curva de perfuração), pra a
				# espectral ser SEMPRE ≤ a flecha e decair de verdade (não inflar com crit).
				_spawn_spectral_burst(_dpos, damage * _p_sp._spectral_pct(), _p_sp._spectral_count(), 1, target)
		_arbusto_heal_player()
		# Esquivando: bater num inimigo real (target em grupo "enemy") gera stack
		# no player. Helper trata as regras por nível (lv1-3 só 1 stack por volley,
		# lv4 cada hit). Aliados/estruturas já retornaram acima — só inimigo cai aqui.
		if source != null and is_instance_valid(source) and source.has_method("notify_esquivando_hit"):
			source.notify_esquivando_hit(self)
		# Adrenalina (skill L3+): ao acertar inimigo durante a skill, cura o player.
		# 1 cura por DISPARO (dedup por volley_id no player).
		if source != null and is_instance_valid(source) and source.has_method("adrenalina_try_heal"):
			source.adrenalina_try_heal(volley_id)
		if target.has_method("apply_knockback"):
			# Crit: 2× knockback nas flechas (não nas skills — só flechas têm esse bonus).
			var knock: float = knockback_strength
			if bool(crit_info.get("crit", false)) and p_arrow_crit != null and p_arrow_crit.has_method("crit_knockback_mult"):
				knock *= float(p_arrow_crit.crit_knockback_mult())
			target.apply_knockback(direction, knock)
		if is_stone:
			_play_stone_impact(global_position)
		else:
			_play_oneshot(impact_sound, global_position, sound_volume_db, 0.7)
		_proc_chain_lightning(target)
		if is_fire and is_instance_valid(target):
			_apply_burn_to(target)
		if is_ice and is_instance_valid(target):
			_apply_freeze_to(target)
			# Lv2: spawna área nevada no ponto de impacto (só na flecha primária
			# pra não cobrir a tela inteira com multi-arrow).
			if ice_area_enabled and is_primary_arrow:
				_spawn_ice_slow_area_at(global_position)
		# Fúria da Maré: dano já foi no alvo (normal); aqui aplica o debuff de
		# Vulnerabilidade em ÁREA (não só no alvo) + splash leve nos outros + VFX/SFX.
		# O alvo direto é excluído do splash (já levou o hit cheio).
		if is_tide and is_instance_valid(target):
			_apply_tide_on_hit(target.global_position, target)
		# Pedra: stun no alvo direto (crit aumenta a duração) + AoE no ponto de
		# impacto. O alvo direto fica excluído do dano splash (já tomou o hit
		# cheio). Com perfuração, isso roda em CADA inimigo perfurado. O stun só
		# acontece na 1ª flecha do ataque que conectar (token global, igual raio).
		if is_stone:
			var do_stun: bool = _consume_stone_stun_token()
			if do_stun:
				var stone_stun: float = stone_stun_duration
				if bool(crit_info.get("crit", false)):
					stone_stun *= float(crit_info.get("mult", 1.0))
				_apply_stone_stun(target, stone_stun)
			# Hit direto: alvo já levou 100% (take_damage acima); splash 50% nos outros.
			_spawn_stone_aoe(target, STONE_SPLASH_PCT, do_stun)
		# Graviton: pulso no ponto de impacto. Com perfuração: spawna apenas se o
		# enemy morreu nesse hit (spec — "inimigos que morrerem"). Sem perfuração:
		# spawna sempre que cravar (caso normal abaixo, antes do _stick_in_body).
		if is_graviton:
			if is_piercing:
				if not is_instance_valid(target) or (("hp" in target) and float(target.hp) <= 0.0):
					_spawn_graviton_pulse()
			else:
				_spawn_graviton_pulse()
		if is_repulsor:
			if is_piercing:
				if not is_instance_valid(target) or (("hp" in target) and float(target.hp) <= 0.0):
					_spawn_repulsor_wave()
			else:
				_spawn_repulsor_wave()
		if is_piercing:
			_pierce_hits += 1
			_spawn_pierce_hit_effect(_pierce_hits == 3)
			return
		# Ricochete: redireciona pra próximo alvo em vez de cravar. Se não acha
		# candidato, fallback pra stick normal.
		if is_ricochet and ricochet_hops_remaining > 0:
			if _perform_ricochet(target):
				return
		# Pedra estilhaça no impacto (não crava na cabeça do inimigo). O feedback
		# é a anim de impacto do AoE; evita a pedra "rolando" cravada no inimigo.
		if is_stone or is_tide:
			_die()
			return
		_stick_in_body(body, stick_enemy_duration)
	else:
		# Superfície sólida sem take_damage (parede, tronco).
		# Tronco de árvore / poste: conta 1 tiro (quebra no 5º).
		BreakableProp.notify_hit(body, global_position)
		if is_stone:
			_play_stone_impact(global_position)
		else:
			_play_oneshot(object_impact_sound, global_position, sound_volume_db, 0.7)
		if is_tide:
			_apply_tide_on_hit(global_position)
		# Graviton: pulso ao bater na parede. Com perfuração, procca em CADA
		# objeto atravessado (flecha continua viva).
		if is_graviton:
			_spawn_graviton_pulse()
		if is_repulsor:
			_spawn_repulsor_wave()
		# Pedra: bater em parede/objeto também estoura o AoE.
		if is_stone:
			_spawn_stone_aoe(null, STONE_LAND_PCT, _consume_stone_stun_token())
		if is_piercing:
			_pierce_hits += 1
			_spawn_pierce_hit_effect(_pierce_hits == 3)
			return
		# Ricochete em parede/objeto: redireciona pra próximo enemy.
		if is_ricochet and ricochet_hops_remaining > 0:
			if _perform_ricochet(null):
				return
		# Pedra estilhaça (não crava) — feedback é a anim de impacto do AoE.
		if is_stone or is_tide:
			_die()
			return
		_stick_in_place(stick_surface_duration, body)


func _stick_in_place(visible_duration: float, surface: Node = null) -> void:
	_begin_stick()
	_spawn_hit_effect()
	# Flecha de gelo: mancha de gelo pintada no desenho do objeto (some com a flecha).
	# Flecha de fogo: brasa que esfria até virar queimado.
	# Disparo Profano: mancha roxa + fumaça roxa contínua.
	# Prioridade se tiver mais de um elemento: gelo > fogo > profano.
	if surface != null and is_instance_valid(surface):
		if is_ice:
			IceFrostMark.attach(surface, global_position, self)
		elif is_fire:
			FireScorchMark.attach(surface, global_position, self)
		elif is_curse:
			CurseStainMark.attach(surface, global_position, self)
	# Flecha de fogo cravada em objeto apaga junto com a brasa. (Em inimigo não:
	# ela vive só ~2,5s lá e ficaria transparente no meio do apagamento.)
	if is_fire and not is_ice:
		_start_fire_extinguish()
	# Z-index direcional: se a flecha voava p/ sul (bateu na parede NORTE do objeto),
	# fica atrás. Se voava p/ norte ou lateral (bateu na parede sul/leste/oeste),
	# fica na frente do objeto. Threshold 0.5 = mais de ~30° de inclinação sul.
	if direction.y > 0.5:
		pass  # mantém z_index = -1 do voo (atrás)
	else:
		z_index = 1  # na frente
	# Recua na direção oposta ao movimento pra:
	# 1. A flecha ficar "encostada" na superfície em vez de enterrada
	# 2. Garantir que arrow.y fique consistentemente do lado certo do alvo pro y-sort
	position -= direction * stick_pullback
	_schedule_fade_out(visible_duration)


func _stick_in_body(body: Node, visible_duration: float) -> void:
	_begin_stick()
	_spawn_hit_effect()
	z_index = 1
	# Defer reparent pra evitar mexer na árvore de cenas durante callback de física.
	_reparent_to.call_deferred(body)
	_schedule_fade_out(visible_duration)


func _begin_stick() -> void:
	is_stuck = true
	# Flecha cravada: o glow elemental fica bem mais fraco (brasa, não tocha).
	var glow := get_node_or_null("ElementGlow") as PointLight2D
	if glow != null:
		glow.energy = GLOW_ENERGY * 0.35
	set_deferred("monitoring", false)
	if trail != null:
		trail.clear_points()


# Flecha de fogo cravada vai apagando junto com a brasa da marca
# (FireScorchMark.COOL_TIME): a chama some devagar, o glow apaga e sobra a
# flecha comum chamuscada.
const FIRE_BURNT_TINT := Color(0.47, 0.35, 0.29)


func _start_fire_extinguish() -> void:
	var dur: float = FireScorchMark.COOL_TIME
	var fire_sprite := get_node_or_null("FireSprite") as AnimatedSprite2D
	var normal_sprite := get_node_or_null("Sprite2D") as Sprite2D
	var glow := get_node_or_null("ElementGlow") as PointLight2D
	var t := create_tween().set_parallel(true)
	if fire_sprite != null and fire_sprite.visible:
		t.tween_property(fire_sprite, "speed_scale", 0.35, dur)
		t.tween_property(fire_sprite, "modulate", Color(FIRE_BURNT_TINT, 0.0), dur).set_ease(Tween.EASE_IN)
	if normal_sprite != null:
		normal_sprite.visible = true
		normal_sprite.modulate = Color(FIRE_BURNT_TINT, 0.0)
		t.tween_property(normal_sprite, "modulate:a", 1.0, dur * 0.6).set_delay(dur * 0.4)
	if glow != null:
		t.tween_property(glow, "energy", 0.0, dur)


func _reparent_to(new_parent: Node) -> void:
	if not is_inside_tree() or not is_instance_valid(new_parent) or not new_parent.is_inside_tree():
		return
	var gp := global_position
	var gr := global_rotation
	var gs := global_scale
	var current_parent := get_parent()
	if current_parent != null:
		current_parent.remove_child(self)
	new_parent.add_child(self)
	global_position = gp
	global_rotation = gr
	# Preserva escala global: inimigos com scale != 1 (ex: Duskrose) não devem
	# esticar a flecha cravada.
	global_scale = gs


func _schedule_fade_out(visible_duration: float) -> void:
	var t := create_tween()
	t.tween_interval(visible_duration)
	t.tween_property(self, "modulate:a", 0.0, fade_duration)
	t.tween_callback(_die)


func _is_descendant_of(node: Node, ancestor: Node) -> bool:
	var n: Node = node
	while n != null:
		if n == ancestor:
			return true
		n = n.get_parent()
	return false


func _find_damageable(node: Node) -> Node:
	var n: Node = node
	while n != null:
		if n.has_method("take_damage"):
			return n
		n = n.get_parent()
	return null


func _spawn_hit_effect() -> void:
	if hit_effect_scene == null:
		return
	var fx := hit_effect_scene.instantiate()
	_get_world().add_child(fx)
	fx.global_position = global_position


# Efeito específico de perfuração. No 3º hit, fica maior e azul saturado pra
# sinalizar que foi uma perfuração "potente".
func _spawn_pierce_hit_effect(is_third: bool) -> void:
	if hit_effect_scene == null:
		return
	var fx := hit_effect_scene.instantiate()
	_get_world().add_child(fx)
	fx.global_position = global_position
	# Tinta o efeito de azul mesmo nos hits normais — match com o trail/sprite.
	if fx is CanvasItem:
		(fx as CanvasItem).modulate = Color(0.5, 0.8, 1.4, 1.0)
	if is_third and fx is Node2D:
		var fx2d: Node2D = fx
		fx2d.scale = Vector2(2.2, 2.2)
		fx2d.modulate = Color(0.45, 0.85, 1.6, 1.0)


func _get_world() -> Node:
	var w := get_tree().get_first_node_in_group("world")
	return w if w != null else get_tree().current_scene


# Gate do stun da pedra: pergunta ao player se ESTE hit deve stunar. Mesma
# lógica do raio — só a 1ª flecha do ataque que conectar aplica stun (direto e
# no AoE); as extras do Multi e os quiques do ricochete só dão dano + kb.
# EXCEÇÃO: perfuração é isenta — cada inimigo perfurado leva stun (combo
# full-power). Fonte não-player (não dispara pedra hoje) sempre stuna.
func _consume_stone_stun_token() -> bool:
	# Chuva: 1 stun por chuva (rain_ctx), nunca o token do ataque normal.
	if is_rain:
		return _rain_try_stun()
	if is_piercing:
		return true
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("consume_stone_stun_token"):
		return p.consume_stone_stun_token()
	return true


func _apply_stone_stun(target: Node, duration: float) -> void:
	# Stun no alvo direto da pedra (mesmo ícone/efeito do Claudio Druida).
	# cc_immune (boss/stone_cube) ignoram via apply_stun próprio.
	if target == null or not is_instance_valid(target):
		return
	if not target.has_method("apply_stun"):
		return
	target.apply_stun(duration)
	_ensure_stun_visual(target)


func _ensure_stun_visual(target: Node) -> void:
	if not is_instance_valid(target):
		return
	if not ("_stun_remaining" in target) or float(target._stun_remaining) <= 0.0:
		return
	for c in target.get_children():
		if c is Node and (c as Node).is_in_group("stun_visual"):
			return
	target.add_child(STUN_VISUAL_SCRIPT.new())


func _spawn_stone_aoe(exclude_target: Node, dmg_pct: float, apply_stun: bool) -> void:
	var aoe: Node2D = STONE_AOE_SCRIPT.new()
	aoe.radius = stone_aoe_radius
	aoe.damage = stone_aoe_damage
	aoe.damage_pct = dmg_pct
	aoe.knockback_strength = stone_aoe_knockback
	# Stun só na 1ª flecha do ataque que conecta (gate global no player, igual ao
	# raio). Demais estouros do mesmo ataque vêm com stun_duration 0 = só dano+kb.
	aoe.stun_duration = stone_stun_duration if apply_stun else 0.0
	aoe.source = source
	aoe.exclude = exclude_target
	# Posição ANTES do add_child: o AoE aplica dano no _ready a partir de `origin`.
	aoe.origin = global_position
	_get_world().add_child(aoe)


func _arm_lifetime() -> void:
	# (Re)arma o timer de lifetime. Cada chamada invalida o anterior via _life_gen,
	# então o quique da pedra pode resetar o range pra "cheio" a partir do quique.
	_life_gen += 1
	var gen: int = _life_gen
	get_tree().create_timer(lifetime).timeout.connect(func() -> void:
		if gen == _life_gen:
			_on_lifetime_expired()
	)


func _on_lifetime_expired() -> void:
	# Espectral que expira sem chegar no alvo: só some (não estoura AoE de pedra/maré).
	if is_spectral:
		_die()
		return
	# Se já cravou, ignora — o stick timer cuida da remoção.
	if not is_stuck:
		# Pedra: "cai" no fim do range → toca o som de impacto + estoura o AoE
		# onde aterrissou (sem isso, só o estouro por superfície tinha som).
		if is_stone:
			_play_stone_impact(global_position)
			_spawn_stone_aoe(null, STONE_LAND_PCT, _consume_stone_stun_token())
		# Fúria da Maré: a bolha estoura no fim do alcance igual a um impacto
		# (poça + splash + som + debuff em área onde parou).
		if is_tide:
			_apply_tide_on_hit(global_position)
		_die()


func _die() -> void:
	if is_spectral:
		_spectral_alive = maxi(_spectral_alive - 1, 0)
		is_spectral = false  # idempotente: não decrementa 2×
	if is_inside_tree():
		queue_free()


func _setup_shoot_sound() -> void:
	if shoot_sound == null or not is_instance_valid(shoot_sound):
		return
	if shoot_sound.get_parent() != self:
		return  # já foi detachado
	# Salva posição (já setada pelo spawner agora) e detacha pro World.
	var sound_global_pos: Vector2 = shoot_sound.global_position
	remove_child(shoot_sound)
	_get_world().add_child(shoot_sound)
	shoot_sound.global_position = sound_global_pos
	shoot_sound.volume_db = sound_volume_db
	# Pedra: troca o som de disparo pelo som da pedra e pula os 0.2s iniciais.
	if is_stone:
		shoot_sound.stream = STONE_SHOOT_SOUND
		shoot_sound.play(STONE_SHOOT_SOUND_OFFSET)
	else:
		shoot_sound.play()
	# Lambda captura o ref direto — sobrevive mesmo se a flecha for liberada cedo
	# (ex: inimigo morre e a flecha some como filha dele antes dos 0.7s).
	var sound_ref: AudioStreamPlayer2D = shoot_sound
	get_tree().create_timer(0.7).timeout.connect(func() -> void:
		if is_instance_valid(sound_ref):
			sound_ref.stop()
			sound_ref.queue_free()
	)


func _apply_burn_to(target: Node) -> void:
	# Re-aplica DoT existente (refresh duration + +1 stack) ou cria novo BurnDoT.
	# Stacks: cada hit soma 1 até burn_max_stacks. Damage por tick = dps × stacks.
	for child in target.get_children():
		if child is BurnDoT:
			(child as BurnDoT).refresh(burn_duration, burn_dps, burn_max_stacks)
			# Atualiza bonus final pro maior valor (mesma lógica do dps).
			if burn_final_bonus > (child as BurnDoT).final_bonus_damage:
				(child as BurnDoT).final_bonus_damage = burn_final_bonus
			return
	var dot := BurnDoT.new()
	dot.dps = burn_dps
	dot.duration = burn_duration
	dot.final_bonus_damage = burn_final_bonus
	dot.max_stacks = burn_max_stacks
	target.add_child(dot)


func _apply_curse_to(target: Node) -> void:
	# Re-aplica debuff existente (refresh) ou cria novo CurseDebuff como child.
	# Inimigo precisa ter `speed` pra slow funcionar (todos têm); take_damage pro DoT.
	for child in target.get_children():
		if child is CurseDebuff:
			(child as CurseDebuff).refresh(curse_duration, curse_dps, curse_slow_factor)
			return
	var deb := CurseDebuff.new()
	deb.dps = curse_dps
	deb.duration = curse_duration
	deb.slow_factor = curse_slow_factor
	target.add_child(deb)


func _apply_freeze_to(target: Node) -> void:
	# Re-aplica freeze existente (refresh duração + dps) ou cria novo FreezeDebuff.
	# cc_immune é tratado dentro do _ready do debuff.
	# Freeze conta como stun pro unlock da skin Earthy (pula cc_immune — resistem).
	if not target.is_in_group("cc_immune"):
		var _p_frz := get_tree().get_first_node_in_group("player")
		if _p_frz != null and _p_frz.has_method("notify_stun_applied"):
			_p_frz.notify_stun_applied(freeze_duration)
	for child in target.get_children():
		if child is FreezeDebuff:
			(child as FreezeDebuff).refresh(freeze_duration, freeze_dps)
			return
	var fd := FreezeDebuff.new()
	fd.duration = freeze_duration
	fd.dps = freeze_dps
	target.add_child(fd)


func _spawn_ice_slow_area_at(pos: Vector2) -> void:
	# Reaproveita o IceSlowArea do Ice Mage (visual idêntico — 13 tiles em
	# diamante). is_enemy_source=false faz o slow atingir INIMIGOS (não o
	# player) — mesma flag usada quando o Ice Mage vira aliado por curse.
	if ICE_SLOW_AREA_SCENE == null:
		return
	var area: Node = ICE_SLOW_AREA_SCENE.instantiate()
	if "is_enemy_source" in area:
		area.is_enemy_source = false
	if "slow_multiplier" in area:
		area.slow_multiplier = ice_area_slow_factor
	if "lifetime" in area:
		area.lifetime = ice_area_lifetime
	_get_world().add_child(area)
	if area is Node2D:
		(area as Node2D).global_position = pos


func _perform_ricochet(hit_target: Node = null) -> bool:
	# Chamado depois de aplicar dano/efeitos. Encontra próximo enemy aleatório
	# no raio (excluindo já hitados), spawna clone se splits disponíveis, e
	# redireciona ESTA flecha pro alvo. `hit_target` pode ser null (ricochete
	# em parede/objeto sem damageable). Retorna false se não há candidatos.
	var candidates: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if hit_target != null and e == hit_target:
			continue
		if e in _hit_bodies:
			continue
		if not e.has_method("take_damage"):
			continue
		if e.is_queued_for_deletion():
			continue
		if "hp" in e and float(e.hp) <= 0.0:
			continue
		# Limita ao raio — sem isso ricochete vira aimbot global.
		if (e as Node2D).global_position.distance_squared_to(global_position) > RICOCHET_RADIUS * RICOCHET_RADIUS:
			continue
		candidates.append(e)
	# Sem inimigos no raio — ricochete vai pra direção aleatória (mas ainda
	# consome o hop, pra evitar voar pelo mapa todo procurando alvo).
	var new_dir: Vector2
	var primary: Node2D = null
	var secondary: Node2D = null
	var will_split: bool = ricochet_splits_remaining > 0
	if candidates.is_empty():
		# Direção aleatória dentro de ±150° da direção atual (mais natural que
		# 360° puro — flecha não dá ré completa).
		var random_angle: float = randf_range(-2.6, 2.6)
		new_dir = direction.rotated(random_angle)
		# Sem alvos = sem split (não tem clone pra spawnar nem alvo pro split).
		will_split = false
	else:
		candidates.shuffle()
		primary = candidates[0] as Node2D
		new_dir = (primary.global_position - global_position).normalized()
		if will_split:
			secondary = (candidates[1] as Node2D) if candidates.size() >= 2 else primary
	var new_hops: int = ricochet_hops_remaining - 1
	var new_splits: int = maxi(ricochet_splits_remaining - (1 if will_split else 0), 0)
	# Damage falloff: cada ricochete corta 20% do dano. Aplica ANTES de spawnar
	# o clone — clone herda o dano já reduzido (ele "nasce" do ricochete, então
	# também perdeu 20% do dano original).
	damage *= RICOCHET_DAMAGE_FALLOFF
	if will_split and secondary != null:
		_spawn_ricochet_clone(secondary, new_hops, new_splits)
	ricochet_hops_remaining = new_hops
	ricochet_splits_remaining = new_splits
	_ricochet_hops_used += 1
	# Cada quique conta como flecha nova (igual o clone do split, que nasce zerado):
	# o próximo alvo ganha o efeito do raio do 1º alvo (estática + dano bônus) e pode
	# tentar a cadeia. Sem isso só o 1º acerto da flecha principal tinha o raio. A
	# cadeia continua limitada a 1 por ataque pelo token do player.
	_chain_first_bonus_used = false
	_chain_proc_used = false
	var is_last_hop: bool = new_hops <= 0
	if new_dir.length() < 0.01:
		return false
	# Visual: aproveita o design do hit indicator da perfuração (mesmo
	# hit_effect_scene), tinta de ciano e amplifica no último hop.
	_spawn_ricochet_hit_effect(is_last_hop)
	# "Salto" — empurra a flecha pra fora do alvo na nova direção, pra evitar
	# que ela continue colidindo com o body atual e perca tempo voltando.
	# Sem isso, ela demora 2-3 frames dentro do enemy antes de sair, fica feio.
	global_position += new_dir * RICOCHET_PUSH
	direction = new_dir
	rotation = direction.angle()
	_sync_stone_flight_shadow()
	# Pedra: rearma o lifetime pra o quique ter um range CURTO fixo, fresco a
	# partir daqui (sem isso usaria só o tempo restante / herdaria range longo).
	if is_stone:
		lifetime = STONE_RICOCHET_LIFETIME
		_arm_lifetime()
	# Limpa trail pra novo segmento sair limpo da posição atual.
	if trail != null:
		trail.clear_points()
		trail.add_point(global_position)
	return true


func _spawn_graviton_pulse() -> void:
	if GRAVITON_PULSE_SCENE == null:
		return
	var pulse: Node = GRAVITON_PULSE_SCENE.instantiate()
	if "radius" in pulse:
		pulse.radius = graviton_radius
	if "lifetime" in pulse:
		pulse.lifetime = graviton_lifetime
	if "slow_factor" in pulse:
		pulse.slow_factor = graviton_slow_factor
	if "explosion_damage" in pulse:
		pulse.explosion_damage = graviton_explosion_damage
	if "source" in pulse:
		pulse.source = source
	_get_world().add_child(pulse)
	if pulse is Node2D:
		(pulse as Node2D).global_position = global_position


func _spawn_repulsor_wave() -> void:
	if REPULSOR_WAVE_SCENE == null:
		return
	var wave: Node = REPULSOR_WAVE_SCENE.instantiate()
	if "radius" in wave:
		wave.radius = repulsor_radius
	if "strength" in wave:
		wave.strength = repulsor_strength
	if "damage" in wave:
		wave.damage = repulsor_damage
	if "push_origin" in wave:
		# Posição do player NO IMPACTO, não no disparo: ricochete/espectral demoram
		# e, se o player andou, o inimigo entre as duas posições ia PRO LADO dele.
		# Sem player na árvore → origem do disparo.
		var origin: Vector2 = repulsor_origin
		var p: Node = get_tree().get_first_node_in_group("player")
		if p is Node2D and is_instance_valid(p):
			origin = (p as Node2D).global_position
		wave.push_origin = origin
	if "source" in wave:
		# source pode ter sido liberado: atribuir freed a var tipada dá erro.
		wave.source = source if is_instance_valid(source) else null
	# Posição ANTES do add_child: a onda aplica empurrão/dano no _ready (dentro do
	# add_child). O mundo fica na origem, então position == global_position.
	if wave is Node2D:
		(wave as Node2D).position = global_position
	_get_world().add_child(wave)


func _spawn_ricochet_hit_effect(is_last_hop: bool) -> void:
	# Mesmo padrão do _spawn_pierce_hit_effect: usa o hit_effect_scene base e
	# tinta com a cor da categoria (ciano pra ricochete). No último hop, amplia
	# (mesmo style do 3º hit da perfuração) pra marcar o fim do ricochete.
	if hit_effect_scene == null:
		return
	var fx := hit_effect_scene.instantiate()
	_get_world().add_child(fx)
	fx.global_position = global_position
	if fx is CanvasItem:
		(fx as CanvasItem).modulate = Color(0.55, 1.05, 1.45, 1.0)
	if is_last_hop and fx is Node2D:
		var fx2d: Node2D = fx
		fx2d.scale = Vector2(2.2, 2.2)
		fx2d.modulate = Color(0.5, 1.15, 1.6, 1.0)


func _spawn_ricochet_clone(target: Node2D, hops: int, splits: int) -> void:
	# Clone herda dano, fire/curse/chain flags e estado de ricochete reduzido.
	# NÃO toca shoot sound (evita stack de db). NÃO inclui o is_piercing (ricochete
	# e perfuração são exclusivos por design).
	var scene_path: String = scene_file_path
	if scene_path == "":
		return
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return
	var clone: Area2D = scene.instantiate() as Area2D
	if clone == null:
		return
	clone.global_position = global_position
	# Configura ANTES de add_child pra _ready do clone enxergar os flags.
	if "play_shoot_sound" in clone:
		clone.play_shoot_sound = false
	if "damage" in clone:
		clone.damage = damage
	# Elementais (flags + parâmetros, a mesma lista que o player carimba no disparo).
	for prop in RICOCHET_CLONE_PROPS:
		if prop in clone:
			clone.set(prop, get(prop))
	if "is_stone" in clone:
		# Bounce também é pedra: explode em cada quique. Referência do AoE = dano
		# do clone (clone.damage já leva o falloff de -20%/quique do ricochete).
		clone.stone_aoe_damage = clone.damage
		if is_stone:
			# Quique-clone com range CURTO fixo (mesmo do quique da flecha
			# principal), fresco a partir do ponto do quique.
			clone.lifetime = STONE_RICOCHET_LIFETIME
	# Não re-acerta quem esta flecha já acertou: o clone nasce EM CIMA do inimigo
	# do quique e, com a lista vazia, batia nele de novo e o 2º galho do split
	# nunca chegava no alvo dele.
	if "_hit_bodies" in clone:
		clone._hit_bodies = _hit_bodies.duplicate()
	if "is_ricochet" in clone:
		clone.is_ricochet = true
		clone.ricochet_hops_remaining = hops
		clone.ricochet_splits_remaining = splits
	# Clone nasce de um ricochete — primeira batida dele já conta como "ricochet"
	# no breakdown (não como flecha base).
	if "_ricochet_hops_used" in clone:
		clone._ricochet_hops_used = 1
	if "source" in clone:
		clone.source = source
	if "telemetry_source_id" in clone:
		clone.telemetry_source_id = telemetry_source_id
	if "telemetry_source_id_extra" in clone:
		clone.telemetry_source_id_extra = telemetry_source_id_extra
	if "is_primary_arrow" in clone:
		clone.is_primary_arrow = is_primary_arrow
	var d: Vector2 = (target.global_position - global_position).normalized()
	if d.length() < 0.01:
		d = direction
	if "direction" in clone:
		clone.direction = d
	# Deferred: o quique roda dentro do callback de colisão (body_entered), e
	# adicionar uma Area2D ali dá "Can't change this state while flushing queries".
	_get_world().add_child.call_deferred(clone)
	if clone.has_method("set_direction"):
		clone.set_direction.call_deferred(d)


func _apply_chain_first_target_bonus(target: Node) -> void:
	if _chain_first_bonus_used or not is_instance_valid(target) or not target.has_method("take_damage"):
		return
	_chain_first_bonus_used = true
	if target.is_in_group("boss_shielded"):
		return
	# Estática amarela + som do raio no 1º alvo SEMPRE (mesmo sozinho, sem a
	# cadeia pular, e mesmo se a flecha já matou): o jogador vê/ouve o raio pegar.
	# O som tem throttle global, então não dobra quando a cadeia dispara junto.
	ChainVfx.static_on(target)
	if target is Node2D:
		ChainVfx.play_chain_sound(_get_world(), (target as Node2D).global_position)
	if "hp" in target and float(target.hp) <= 0.0:
		return
	# Diamante (L2+): a estática atordoa (trava de 1,5s por alvo no player).
	# Chuva: no máx. 1 atordoamento da estática por chuva (rain_ctx). Só consome o
	# ctx quando o stun acontece de fato (alvo em trava não gasta o da chuva).
	var p_stun := get_tree().get_first_node_in_group("player")
	var rain_static_ok: bool = not is_rain or (rain_ctx != null and not rain_ctx.static_stun_used)
	if rain_static_ok and p_stun != null and p_stun.has_method("try_chain_static_stun") and p_stun.try_chain_static_stun(target):
		if is_rain:
			rain_ctx.try_static_stun()
		_apply_stone_stun(target, p_stun.CHAIN_DIAMOND_STUN)
	target.take_damage(CHAIN_FIRST_TARGET_BONUS)
	_notify_player_dmg_kill(CHAIN_FIRST_TARGET_BONUS, "chain_lightning", true, target)


func _proc_chain_lightning(origin: Node) -> void:
	# Procca quando flecha do player acerta inimigo. Encontra os N inimigos mais
	# próximos no raio, dá dano % e desenha raios. Combos: cada flecha de uma
	# volley multi-arrow procca seu próprio chain (audio é throttled).
	if chain_count <= 0 or chain_dmg_pct <= 0.0:
		return
	# Bônus fixo no 1º alvo da flecha, mesmo se a cadeia não disparar (alvo sozinho,
	# gate do L1): deixa o raio útil contra alvos únicos.
	_apply_chain_first_target_bonus(origin)
	# Uma cadeia por flecha — pierces seguintes não procam.
	if _chain_proc_used:
		return
	if not (origin is Node2D):
		return
	# L1 do chain só proca a cada 2 hits — gate global no player (volleys também contam).
	# Chuva: gate próprio (1 cadeia por chuva via rain_ctx), sem tocar o token do ataque.
	if is_rain:
		if rain_ctx == null or not rain_ctx.try_chain():
			return
	else:
		var player_for_gate := get_tree().get_first_node_in_group("player")
		if player_for_gate != null and player_for_gate.has_method("consume_chain_proc_token"):
			if not player_for_gate.consume_chain_proc_token():
				return
	# Origin shieldado (boss na fase escudada) não recebeu dano — não desencadeia.
	# Sem isso, atacar boss com escudo passava o raio livremente pros minions.
	if (origin as Node).is_in_group("boss_shielded"):
		return
	var origin2d: Node2D = origin
	var origin_pos: Vector2 = origin2d.global_position
	var candidates: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == origin or not is_instance_valid(e) or not (e is Node2D):
			continue
		if not e.has_method("take_damage"):
			continue
		var d: float = (e as Node2D).global_position.distance_to(origin_pos)
		if d <= CHAIN_RADIUS:
			candidates.append({"node": e, "dist": d})
	if candidates.is_empty():
		return
	# Confirma o gate: a cadeia VAI disparar — pierces seguintes não procam.
	# Se a flecha bater sem ninguém no raio, o gate fica aberto (próxima pierce
	# pode tentar de novo se encontrar cluster).
	_chain_proc_used = true
	candidates.sort_custom(func(a, b): return a["dist"] < b["dist"])
	var n: int = mini(chain_count, candidates.size())
	# Bônus probabilístico: tenta um alvo extra além dos garantidos (lv2 = 30%).
	if chain_bonus_chance > 0.0 and candidates.size() > n and randf() < chain_bonus_chance:
		n += 1
	var chain_dmg: float = damage * chain_dmg_pct
	for i in n:
		var enemy: Node = candidates[i]["node"]
		if not is_instance_valid(enemy):
			continue
		# Curse ANTES do take_damage — pra try_convert_on_death enxergar o debuff.
		if is_curse:
			_apply_curse_to(enemy)
		# Crit roll por alvo encadeado (cada cadeia rola independente).
		var chain_crit: Dictionary = {"crit": false, "mult": 1.0}
		var p_chain_crit := get_tree().get_first_node_in_group("player")
		if p_chain_crit != null and p_chain_crit.has_method("roll_crit"):
			chain_crit = p_chain_crit.roll_crit()
		var chain_dmg_final: float = chain_dmg * float(chain_crit.get("mult", 1.0))
		if bool(chain_crit.get("crit", false)):
			CritFeedback.mark_next_hit_crit(enemy)
		var _was_alive_chain: bool = (not ("hp" in enemy)) or float(enemy.hp) > 0.0
		enemy.take_damage(chain_dmg_final)
		_notify_player_dmg_kill(chain_dmg_final, "chain_lightning", _was_alive_chain, enemy)
		_arbusto_heal_player()
		if is_fire:
			_apply_burn_to(enemy)
		ChainVfx.spark_between(_get_world(), origin_pos, (enemy as Node2D).global_position)
	ChainVfx.play_chain_sound(_get_world(), origin_pos)


func _resolve_dmg_source_id() -> String:
	# Atribuição dinâmica do source_id por hit. Ordem de precedência:
	#   1. Perfuração (alvos atravessados além do 1º) → "perfuracao"
	#   2. Ricochete (hits após o 1º hop) → "ricochet"
	#   3. Flecha extra de Multi/Duplas (não-primária) → upgrade name
	#   4. Default → telemetry_source_id ("arrow_base" ou override de torre/leno).
	# Hits de impacto das flechas elementais (fire/curse) caem no default — o
	# DoT é que tem seu próprio source ("fire_arrow"/"curse_arrow").
	if is_piercing and _pierce_hits > 0:
		return "perfuracao"
	if is_ricochet and _ricochet_hops_used > 0:
		return "ricochet"
	if not is_primary_arrow and not telemetry_source_id_extra.is_empty():
		return telemetry_source_id_extra
	return telemetry_source_id


func _arbusto_heal_player() -> void:
	# Arbusto L4: cada hit dessa flecha cura o player. Chamado depois do
	# take_damage no impacto direto E em cada tick de chain lightning derivado.
	if arbusto_heal_on_hit <= 0.0 or not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("arbusto_heal_on_arrow_hit"):
		p.arbusto_heal_on_arrow_hit(arbusto_heal_on_hit)


func _notify_player_dmg_kill(amount: float, source_id: String, was_alive: bool, target: Node, count_long_mage: bool = false) -> void:
	# Adiciona breakdown por fonte. NÃO chama notify_damage_dealt (total) nem
	# notify_enemy_killed (total) pra evitar double-count: enemy take_damage()
	# já contabiliza essas duas métricas globais.
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	if p.has_method("notify_damage_dealt_by_source"):
		p.notify_damage_dealt_by_source(amount, source_id)
	if was_alive and p.has_method("notify_kill_by_source"):
		var killed: bool = ("hp" in target) and float(target.hp) <= 0.0
		if killed:
			p.notify_kill_by_source(source_id)
			# Unlock Patriota: flecha PERFURANTE do PLAYER matando um MAGO além do alcance
				# normal da flecha (>= LONG_MAGE_KILL_DIST do disparo). Só o hit DIRETO conta
				# (count_long_mage=true); chain/AoE passam false porque global_position é da
				# flecha, não do inimigo encadeado.
			if count_long_mage and is_piercing and source != null and is_instance_valid(source) and source.is_in_group("player"):
				if _target_is_mage(target) and _spawn_pos.distance_to(global_position) >= LONG_MAGE_KILL_DIST:
					if p.has_method("notify_long_mage_kill"):
						p.notify_long_mage_kill()


func _target_is_mage(target: Node) -> bool:
	# Qualquer tipo de mago (comum, invocador, fogo, gelo, elétrico). Boss
	# (mage_monkey) não conta — é o desafio de "lançamento longo" num mago normal.
	for g in MAGE_GROUPS:
		if target.is_in_group(g):
			return true
	return false


func _play_stone_impact(pos: Vector2) -> void:
	# Throttle global: evita empilhar vários sons de estouro quando muitos procam
	# juntos (volley + perfuração + ricochete). O AoE/visual já aconteceu à parte.
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < _stone_impact_sfx_until:
		return
	_stone_impact_sfx_until = now + STONE_IMPACT_SFX_THROTTLE
	# Arquivo inteiro (já trimado/equalizado no Audacity), NÃO-posicional
	# (positional=false): sai igual nos dois ouvidos, sem pan por lado da tela.
	_play_oneshot(STONE_IMPACT_SOUND, pos, STONE_IMPACT_VOLUME_DB, STONE_IMPACT_DURATION, STONE_IMPACT_START, STONE_IMPACT_PITCH, STONE_IMPACT_FADE_IN, STONE_IMPACT_FADE_OUT, false)


func _play_oneshot(stream: AudioStream, pos: Vector2, vol_db: float, max_duration: float, start_offset: float = 0.0, pitch: float = 1.0, fade_in: float = 0.0, fade_out: float = 0.0, positional: bool = true) -> void:
	if stream == null:
		return
	# positional=false → AudioStreamPlayer (não-posicional): sai igual nos dois
	# ouvidos, sem pan L/R por posição na tela (usado no estouro da pedra).
	var player  # Variant: AudioStreamPlayer2D ou AudioStreamPlayer
	if positional:
		player = AudioStreamPlayer2D.new()
	else:
		player = AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = vol_db
	_get_world().add_child(player)
	if player is AudioStreamPlayer2D:
		(player as AudioStreamPlayer2D).global_position = pos
	player.play(start_offset)
	# Fade-in curto: mata o clique de começar no meio da onda (start_offset).
	if fade_in > 0.0:
		player.volume_db = vol_db - 40.0
		player.create_tween().tween_property(player, "volume_db", vol_db, fade_in)
	# Fade-out curto antes do stop: mata o "estalo" do corte seco no fim.
	if fade_out > 0.0 and max_duration > fade_out:
		var ref_fo = player  # Variant (pode ser 2D ou não-posicional)
		get_tree().create_timer(max_duration - fade_out).timeout.connect(func() -> void:
			if is_instance_valid(ref_fo):
				ref_fo.create_tween().tween_property(ref_fo, "volume_db", vol_db - 40.0, fade_out)
		)
	if max_duration > 0.0:
		var ref = player  # Variant (pode ser 2D ou não-posicional)
		get_tree().create_timer(max_duration).timeout.connect(func() -> void:
			if is_instance_valid(ref):
				ref.stop()
				ref.queue_free()
		)
	else:
		# Sem duração fixa: toca o arquivo inteiro e libera quando acabar.
		var ref_done = player
		player.finished.connect(func() -> void:
			if is_instance_valid(ref_done):
				ref_done.queue_free()
		)
