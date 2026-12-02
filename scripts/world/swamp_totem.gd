extends Structure

# Totem Pantanoso: durante a wave carrega por `charge_time` segundos (os olhos do
# crânio vão acendendo). Carregado, espera um inimigo entrar na área e solta o
# miasma: várias nuvenzinhas verdes (a fumaça da Duskrose recolorida) cobrindo o
# raio por `gas_duration` segundos, com `gas_dps` de dano por segundo em todo
# inimigo dentro (ticks de 0.5s; escala com o atributo Dano do player). Nível 3:
# o miasma também puxa os inimigos de leve pro centro. Só aí a carga recomeça.

@export var miasma_scene: PackedScene
@export var gas_radius: float = 115.0
@export var gas_dps: float = 12.0
@export var gas_duration: float = 3.5
@export var charge_time: float = 8.0
# Velocidade (px/s) com que o miasma puxa os inimigos pro centro (0 = não puxa).
@export var pull_speed: float = 0.0
# Som ao soltar o gás (gravação do Rafa, sem o silêncio inicial). Suave: pico
# efetivo ~-26 dB, abaixo dos sons de ataque (é um som que repete a cada ~8s).
@export var release_sound: AudioStream
@export var release_sound_volume_db: float = -16.0

const SOURCE_ID: String = "swamp_totem"
const GAS_TICK: float = 0.5
# Distância entre as nuvens. Cada nuvem tem ~32px de raio visual (40px * 1.8 / 2,
# o mesmo tamanho da fumaça da Duskrose), então anéis a cada ~38px cobrem a área sem empilhar opacidade demais.
const PUFF_SPACING: float = 38.0
# Quanto a nuvem alcança a partir do próprio centro (o anel externo fica a isso da borda).
const PUFF_REACH: float = 30.0
const PUFF_JITTER: float = 5.0
# Os puxões ignoram quem já está quase no centro (evita tremedeira).
const PULL_DEAD_ZONE: float = 8.0
# Brilho verde dos olhos (luz pontual pequena, vale no crepúsculo).
const EYE_LIGHT_COLOR: Color = Color(0.62, 1.0, 0.45)
const EYE_LIGHT_ENERGY: float = 0.7
const EYE_LIGHT_SCALE: float = 0.3

@onready var area_ring: Node2D = $AreaRing
# Overlay só com os olhos acesos: alpha sobe conforme a carga.
@onready var eyes: Sprite2D = $Eyes
# Relógio "pizza" (o mesmo da Fonte/Pai do Verde) em cima do totem: enche
# enquanto carrega (cheio = pronto pra soltar o veneno) e, com o gás solto,
# esvazia mostrando quanto falta pro miasma acabar.
@onready var charge_clock: Node2D = $ChargeClock

var _charge: float = 0.0
var _gas_left: float = 0.0
var _tick: float = 0.0
var _eye_light: PointLight2D


func _ready() -> void:
	super._ready()
	# Olhos ignoram o tom do crepúsculo (precisam ler como "aceso" à noite).
	DayCycle.make_unshaded(eyes)
	DayCycle.make_unshaded(charge_clock)  # indicador de UI, legível no crepúsculo
	_eye_light = _make_eye_light()
	add_child(_eye_light)
	_update_eyes()


func _level_table() -> Array:
	return [
		{"max_hp": 200.0, "gas_radius": 100.0, "gas_dps": 11.0, "gas_duration": 4.0, "charge_time": 10.0, "pull_speed": 0.0},
		{"max_hp": 270.0, "gas_radius": 115.0, "gas_dps": 15.0, "gas_duration": 4.0, "charge_time": 8.0, "pull_speed": 0.0},
		{"max_hp": 340.0, "gas_radius": 130.0, "gas_dps": 23.0, "gas_duration": 5.0, "charge_time": 8.0, "pull_speed": 22.0},
	]


func _apply_level(stats: Dictionary) -> void:
	gas_radius = float(stats["gas_radius"])
	gas_dps = float(stats["gas_dps"])
	gas_duration = float(stats["gas_duration"])
	charge_time = float(stats["charge_time"])
	pull_speed = float(stats["pull_speed"])
	area_ring.set_radius(gas_radius)


func is_charged() -> bool:
	return _charge >= charge_time


func is_releasing() -> bool:
	return _gas_left > 0.0


func _structure_process(delta: float) -> void:
	if is_releasing():
		_gas_left -= delta
		_tick += delta
		while _tick >= GAS_TICK:
			_tick -= GAS_TICK
			_gas_tick()
		if pull_speed > 0.0:
			_pull(delta)
		if _gas_left <= 0.0:
			_gas_left = 0.0
	elif _wave_active():
		# Carrega só durante a wave; a carga pronta fica guardada entre waves.
		if not is_charged():
			_charge = minf(_charge + delta, charge_time)
		elif not _enemies_within(global_position, gas_radius).is_empty():
			_release()
	_update_eyes()


func _release() -> void:
	_charge = 0.0
	_gas_left = gas_duration
	_tick = 0.0
	area_ring.pulse()
	_play_sound(release_sound, release_sound_volume_db)
	_spawn_puffs()
	_gas_tick()  # primeiro tick já no momento em que solta


func _gas_tick() -> void:
	for e in _enemies_within(global_position, gas_radius):
		_deal_damage(e, gas_dps * GAS_TICK, SOURCE_ID)


func _pull(delta: float) -> void:
	for e in _enemies_within(global_position, gas_radius):
		# Só proteção: boss só aparece nas waves 7/14/21, quando as estruturas
		# já estão guardadas.
		if e.is_in_group("boss"):
			continue
		var to_center: Vector2 = global_position - e.global_position
		if to_center.length() > PULL_DEAD_ZONE:
			e.global_position += to_center.normalized() * pull_speed * delta


func _spawn_puffs() -> void:
	if miasma_scene == null:
		return
	var world := _get_world()
	for off in puff_offsets(gas_radius):
		var puff := miasma_scene.instantiate()
		puff.lifetime = gas_duration
		world.add_child(puff)
		var jitter := Vector2(randf_range(-PUFF_JITTER, PUFF_JITTER), randf_range(-PUFF_JITTER, PUFF_JITTER))
		puff.global_position = global_position + off + jitter


# Posições (relativas ao totem) das nuvens que cobrem um círculo de raio `radius`:
# uma no centro + anéis igualmente espaçados (~PUFF_SPACING), com o último anel a
# PUFF_REACH da borda (a própria nuvem fecha o resto). Círculo, igual ao anel de
# área e ao dano.
static func puff_offsets(radius: float) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(0, 2)]
	var outer: float = radius - PUFF_REACH
	if outer <= 0.0:
		return out
	var rings: int = maxi(1, int(round(outer / PUFF_SPACING)))
	for k in range(1, rings + 1):
		var r: float = outer * float(k) / float(rings)
		var n: int = maxi(6, int(round(TAU * r / PUFF_SPACING)))
		for i in n:
			var a: float = TAU * float(i) / float(n) + 0.5 * k
			out.append(Vector2(cos(a), sin(a)) * r)
	return out


func _update_eyes() -> void:
	var ratio: float = 1.0 if (is_releasing() or is_charged()) else _charge / maxf(charge_time, 0.01)
	var glow: float = ratio * ratio
	eyes.modulate.a = glow
	if _eye_light != null:
		_eye_light.energy = EYE_LIGHT_ENERGY * glow
	if is_releasing():
		charge_clock.set_ratio(_gas_left / maxf(gas_duration, 0.01))
	else:
		charge_clock.set_ratio(ratio)
	charge_clock.visible = not is_dead and (_wave_active() or is_charged() or is_releasing())


func _make_eye_light() -> PointLight2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.3, Color(1, 1, 1, 0.5))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 96
	tex.height = 96
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var light := PointLight2D.new()
	light.name = "EyeGlow"
	light.texture = tex
	light.texture_scale = EYE_LIGHT_SCALE
	light.color = EYE_LIGHT_COLOR
	light.energy = 0.0
	light.position = Vector2(0, -64)  # altura dos olhos do crânio
	return light


func _wave_active() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	return wm != null and bool(wm.get("wave_active"))


func _on_destroyed() -> void:
	area_ring.set_active(false)
	eyes.visible = false
	_eye_light.enabled = false
	charge_clock.visible = false
	_charge = 0.0
	_gas_left = 0.0


func _on_revived() -> void:
	area_ring.set_active(true)
	eyes.visible = true
	_eye_light.enabled = true
