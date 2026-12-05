class_name DayCycle
extends Node

# Crepúsculo do mapa 1 ao longo da run (docs/superpowers/specs/
# 2026-12-02-crepusculo-e-sombras-design.md). Criado pelo wave_manager. Dono do
# CanvasModulate (tom do mundo), das sombras projetadas dos props/estruturas e da
# energia das luzes dos postes. A cada wave nova vai suavemente (TRANSITION_TIME)
# do estado atual ao da wave. Nas arenas da Duskrose (waves 14 e 21) o horário
# segue igual (pedido do Rafa): mesmo tom, e os props da arena ganham sombra via
# attach_arena — sem voltar ao neutro e reescurecer na wave seguinte.

const GROUP: StringName = &"day_cycle"
const TRANSITION_TIME: float = 20.0
const LAMP_NODE_NAME: String = "LampLight"
const HOUSE_SCENE: String = "res://scenes/world/props/casa.tscn"
const HOUSE_SHADOW_MULT: float = 0.6
# Cerca vertical: sombra em faixa por trecho contínuo (ver ProjectedShadow.attach_band).
const FENCE_VERTICAL_SCENES: Array = [
	"res://scenes/world/props/cerca_cima.tscn",
	"res://scenes/world/props/cerca_cima_end.tscn",
]
# Peças na mesma coluna com folga até isso (px) contam como o mesmo trecho.
const FENCE_JOIN_GAP: float = 2.0
# Props do mapa da arena que ganham sombra (rosas decorativas, grama, paredes e a
# barreira de espinhos ficam de fora — as rosas já têm sombra própria).
const ARENA_SHADOW_SCENES: Array = [
	"res://scenes/world/props/arvore.tscn",
	"res://scenes/world/props/arvore_2.tscn",
	"res://scenes/world/props/casa.tscn",
	"res://scenes/world/props/cerca.tscn",
	"res://scenes/world/props/portao_duskrose.tscn",
	"res://scenes/world/props/poco.tscn",
	"res://scenes/world/props/poste.tscn",
]

var current_state: Dictionary = {}
var _from: Dictionary = {}
var _to: Dictionary = {}
var _t: float = 1.0
var _dirty: bool = true
var _cm: CanvasModulate
var _shadows: Array = []  # ProjectedShadow
var _lamps: Array = []  # PointLight2D


func _ready() -> void:
	add_to_group(GROUP)


# Prepara o mundo: tom, sombras dos props diretos (e da CercaBorda) e postes.
func setup(world: Node) -> void:
	_cm = CanvasModulate.new()
	_cm.name = "DayCycleTint"
	add_child(_cm)
	var vertical_fences: Array = []
	for prop in _collect_props(world):
		if FENCE_VERTICAL_SCENES.has(String(prop.scene_file_path)):
			vertical_fences.append(prop)
			continue
		var mult: float = HOUSE_SHADOW_MULT if String(prop.scene_file_path) == HOUSE_SCENE else 1.0
		var sh := ProjectedShadow.attach_to(prop, mult)
		if sh != null and not _shadows.has(sh):
			_shadows.append(sh)
	for sh in _attach_fence_bands(vertical_fences):
		if not _shadows.has(sh):
			_shadows.append(sh)
	for l in world.find_children(LAMP_NODE_NAME, "PointLight2D", true, false):
		_lamps.append(l)
	reset_to_wave(1)


# `_arena` fica na assinatura por compatibilidade: a arena não muda mais o horário.
func on_wave_started(wave: int, _arena: bool = false) -> void:
	_from = current_state.duplicate()
	_to = DayCycleKeys.state_for_wave(wave)
	_t = 0.0
	_dirty = true


# Mapa da arena da Duskrose (instanciado pelo wave_manager depois do
# on_wave_started): props ganham sombra projetada e os postes entram no controle de
# energia. Tudo some junto com o mapa no fim da wave (instâncias inválidas saem
# das listas no _apply).
func attach_arena(map_node: Node) -> void:
	if map_node == null:
		return
	var fences: Array = []
	var props: Array = []
	_collect_arena_props(map_node, props, fences)
	for prop in props:
		var mult: float = HOUSE_SHADOW_MULT if String(prop.scene_file_path) == HOUSE_SCENE else 1.0
		var sh := ProjectedShadow.attach_to(prop, mult)
		if sh != null and not _shadows.has(sh):
			_shadows.append(sh)
	for sh in _attach_fence_bands(fences):
		if not _shadows.has(sh):
			_shadows.append(sh)
	for l in map_node.find_children(LAMP_NODE_NAME, "PointLight2D", true, false):
		if not _lamps.has(l):
			_lamps.append(l)
	_dirty = true
	_apply()


# Desce na árvore do mapa: no wave14_map.tscn tem prop filho de prop (árvore dentro
# de árvore) e as cercas verticais ficam no nó VerticalFences.
func _collect_arena_props(node: Node, props: Array, fences: Array) -> void:
	for child in node.get_children():
		if not (child is Node2D) or child is ProjectedShadow:
			continue
		var path := String(child.scene_file_path)
		if FENCE_VERTICAL_SCENES.has(path):
			fences.append(child)
		elif ARENA_SHADOW_SCENES.has(path):
			props.append(child)
		_collect_arena_props(child, props, fences)


func reset_to_wave(wave: int) -> void:
	current_state = DayCycleKeys.state_for_wave(wave)
	_from = current_state.duplicate()
	_to = current_state.duplicate()
	_t = 1.0
	_dirty = true
	_apply()


# Marca um nó (e os CanvasItems filhos sem material) como "unshaded": ignora o tom
# do CanvasModulate. Usado em barras de vida, números de dano e anéis de área, que
# precisam continuar legíveis no crepúsculo.
static var _unshaded_mat: CanvasItemMaterial


static func make_unshaded(node: Node) -> void:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	if node is CanvasItem and (node as CanvasItem).material == null:
		(node as CanvasItem).material = _unshaded_mat
	for c in node.get_children():
		make_unshaded(c)


# Estruturas (compradas, respawn, fantasma de colocação) chamam no _ready.
static func register_structure(s: Node2D) -> void:
	if s == null or not s.is_inside_tree():
		return
	var dc := s.get_tree().get_first_node_in_group(GROUP) as DayCycle
	if dc == null:
		return
	var sh := ProjectedShadow.attach_to(s)
	if sh == null:
		return
	if not dc._shadows.has(sh):
		dc._shadows.append(sh)
	sh.apply(dc.current_state, dc._light_points())


func _process(delta: float) -> void:
	if _t < 1.0:
		_t = minf(_t + delta / TRANSITION_TIME, 1.0)
		current_state = DayCycleKeys.lerp_state(_from, _to, _t)
		_dirty = true
	if _dirty:
		_apply()


func _apply() -> void:
	_dirty = false
	if current_state.is_empty():
		return
	if _cm != null:
		_cm.color = current_state["tint"]
	var lamp: float = float(current_state["lamp"])
	var lamps_alive: Array = []
	for l in _lamps:
		if is_instance_valid(l) and not (l as Node).is_queued_for_deletion():
			(l as PointLight2D).energy = lamp
			lamps_alive.append(l)
	_lamps = lamps_alive
	var pts := _light_points()
	var alive: Array = []
	for sh in _shadows:
		if not is_instance_valid(sh) or (sh as Node).is_queued_for_deletion():
			continue
		alive.append(sh)
		sh.apply(current_state, pts)
	_shadows = alive


func _light_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for l in _lamps:
		if is_instance_valid(l) and (l as Node2D).is_inside_tree() and (l as Node2D).is_visible_in_tree() and pts.size() < 16:
			pts.append((l as Node2D).global_position)
	return pts


# Agrupa as peças de cerca vertical por coluna (mesmo x) e junta as que se tocam ou
# se sobrepõem num trecho. Cada trecho ganha UMA faixa, presa na peça de cima. Uma
# faixa só evita escurecer onde as peças se sobrepõem.
func _attach_fence_bands(pieces: Array) -> Array:
	var out: Array = []
	var cols: Dictionary = {}
	for p in pieces:
		var n := p as Node2D
		var spr := n.get_node_or_null("Sprite2D") as Sprite2D
		if spr == null or spr.texture == null:
			continue
		var gy: float = n.global_position.y
		var top: float = gy + spr.offset.y
		var bottom: float = top + float(spr.texture.get_height())
		var key: int = roundi(n.global_position.x)
		if not cols.has(key):
			cols[key] = []
		cols[key].append({"node": n, "top": top, "bottom": bottom})
	for key in cols:
		var list: Array = cols[key]
		list.sort_custom(func(a, b): return a["top"] < b["top"])
		var run: Dictionary = {}
		for item in list:
			if not run.is_empty() and item["top"] <= run["bottom"] + FENCE_JOIN_GAP:
				run["bottom"] = maxf(run["bottom"], item["bottom"])
				continue
			if not run.is_empty():
				out.append(_band_for_run(run))
			run = item.duplicate()
		if not run.is_empty():
			out.append(_band_for_run(run))
	return out.filter(func(s): return s != null)


func _band_for_run(run: Dictionary) -> ProjectedShadow:
	var n: Node2D = run["node"]
	var gy: float = n.global_position.y
	return ProjectedShadow.attach_band(n, run["top"] - gy, run["bottom"] - gy)


func _collect_props(world: Node) -> Array:
	var out: Array = []
	for child in world.get_children():
		if child.name == "CercaBorda":
			for c in child.get_children():
				if c is Node2D:
					out.append(c)
			continue
		if not (child is Node2D):
			continue
		if child.is_in_group("player") or child.is_in_group("enemy") or child.is_in_group("structure") or child.is_in_group("ally"):
			continue
		out.append(child)
	return out
