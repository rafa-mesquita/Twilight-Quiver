# Estruturas novas — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Adicionar 5 estruturas compráveis (Obelisco de Raio, Barricada de Espinhos, Estandarte de Guerra, Torre Glacial, Fonte de Cura) com uma base comum, arte no estilo da Torre de Flechas e a loja sorteando entre as 6.

**Architecture:** Uma classe base `Structure` concentra vida/dano/escombro/revive (extraída do `arrow_tower.gd`); cada estrutura é uma cena + script pequeno que herda dela. Um `StructureCatalog` é a fonte única da lista de estruturas (loja, dev panel). `StructureTaunt` resolve o "puxar atenção" da Barricada e é consultado no `_pick_target` dos inimigos.

**Tech Stack:** Godot 4.6.2 (GDScript). Testes = scripts `extends SceneTree` rodados headless com o Godot console. Arte gerada por GDScript (`Image`) e exportada em PNG + `.aseprite`.

**Spec:** [docs/superpowers/specs/2026-12-01-estruturas-novas-design.md](../specs/2026-12-01-estruturas-novas-design.md)

---

## Convenções deste plano

- **Godot:** `G="/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe"` (Git Bash). Rodar sempre na raiz do repo.
- **Atualizar cache de classes** (obrigatório depois de criar um `class_name` novo, senão os testes não acham a classe). O import trava no fechamento do modo headless — é conhecido e inofensivo:
  ```bash
  "$G" --headless --path . --import > /dev/null 2>&1 || true
  ```
- **Rodar um teste:** `"$G" --headless --path . -s "$PWD/_dev/tests/<arquivo>.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"`. Sucesso = só linhas `PASS`. Testes ficam em `_dev/tests/` (pasta com `.gdignore`, não entra no build).
- **Checagem de fumaça** (sem erro de script na partida):
  ```bash
  "$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
  ```
- **Arquivos `.gd` do repo são CRLF/UTF-8 sem BOM:** editar com a ferramenta Edit (preserva). Não usar `Set-Content` do PowerShell.
- **Commits** terminam com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. **Não dar push** (push na `main` dispara deploy).
- Modo `-s` **não carrega autoloads**: os testes só tocam classes/cenas que não dependem de autoload. Nos testes de cena, crie um nó `world` (grupo `world`) e faça dele o `current_scene`, porque as estruturas instanciam efeitos ali.

## Mapa de arquivos

| Arquivo | Responsabilidade |
|---|---|
| `scripts/world/structure.gd` (novo) | `class_name Structure` — vida, dano, escombro, revive, helpers de alvo/dano |
| `scripts/world/structure_catalog.gd` (novo) | `class_name StructureCatalog` — lista das 6 estruturas + quem já tem |
| `scripts/systems/structure_taunt.gd` (novo) | `class_name StructureTaunt` — "tem barricada me puxando?" |
| `scripts/world/structure_area_ring.gd` (novo) | círculo no chão mostrando área (Estandarte, Fonte) |
| `scripts/world/lightning_obelisk.gd` + `scenes/world/structures/lightning_obelisk.tscn` (novos) | Obelisco de Raio |
| `scripts/world/frost_tower.gd` + `scenes/world/structures/frost_tower.tscn` (novos) | Torre Glacial |
| `scripts/world/frost_crystal.gd` + `scenes/world/structures/frost_crystal.tscn` (novos) | projétil da Torre Glacial |
| `scripts/world/thorn_barricade.gd` + `scenes/world/structures/thorn_barricade.tscn` (novos) | Barricada de Espinhos |
| `scripts/world/healing_fountain.gd` + `scenes/world/structures/healing_fountain.tscn` (novos) | Fonte de Cura |
| `scripts/world/war_banner.gd` + `scenes/world/structures/war_banner.tscn` (novos) | Estandarte de Guerra |
| `scripts/world/arrow_tower.gd` | passa a herdar de `Structure` |
| `scripts/skills/freeze_debuff.gd` | guarda: `dps <= 0` não dá tick de dano |
| `scripts/player/player.gd` | buff do Estandarte (dano + velocidade de ataque) |
| 6 inimigos em `scripts/enemies/` | consultam `StructureTaunt` no `_pick_target` |
| `scripts/ui/wave_shop.gd` | loja sorteia 2 do catálogo, 1 por tipo |
| `scripts/ui/damage_panel.gd`, `scripts/ui/dev_panel.gd` | fontes de dano + botões de spawn |
| `assets/i18n/translations.csv` | textos novos (4 línguas) |
| `assets/estruturas/*` (novos) | sprites PNG + `.aseprite` |
| `_dev/ferramentas-estruturas/` (novo) | gerador de arte + escritor `.aseprite` |
| `_dev/tests/` (novo) | testes headless |

**Ajustes de spec descobertos no código (registrar no spec na Task 15):**
1. Os "chips de estrutura" (`_STRUCTURES_ROW` em `wave_shop.gd`) são código morto — nenhum chip de estrutura é desenhado. Nada a integrar ali.
2. Estandarte: o `+15% de dano` entra no `arrow_damage_multiplier` do player, que **já é lido por flechas, skills e pets**. Então os pets ganham o bônus enquanto o **player** está na aura (não existe hook de dano por pet). Remove o "+20% pros pets" separado.
3. Fonte: só o Claudio Druida tem `heal()` entre os aliados — a fonte cura qualquer aliado que tenha `heal()`.

---

### Task 0: Branch

- [ ] **Step 1: Criar a branch a partir da `main`**

```bash
git switch -c feature/estruturas-novas
git log --oneline -1
```
Expected: `Switched to a new branch 'feature/estruturas-novas'`.

---

### Task 1: `StructureCatalog`

**Files:**
- Create: `scripts/world/structure_catalog.gd`
- Test: `_dev/tests/test_structure_catalog.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_structure_catalog.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	check(StructureCatalog.ENTRIES.size() == 6, "catalogo tem 6 estruturas")
	check(StructureCatalog.id_for_scene("res://scenes/world/structures/arrow_tower.tscn") == "arrow_tower", "id_for_scene acha a torre")
	check(StructureCatalog.id_for_scene("res://scenes/allies/claudio_druida.tscn") == "", "claudio nao e estrutura do catalogo")
	check(int(StructureCatalog.by_id("thorn_barricade").get("base_price", 0)) == 6, "preco base da barricada = 6")
	var owned: Array = [
		{"scene_path": "res://scenes/world/structures/arrow_tower.tscn"},
		{"scene_path": "res://scenes/world/structures/arrow_tower.tscn"},
		{"scene_path": "res://scenes/allies/claudio_druida.tscn"},
	]
	var ids: Array[String] = StructureCatalog.owned_ids(owned)
	check(ids.size() == 1 and ids[0] == "arrow_tower", "owned_ids sem repeticao e ignora claudio")
	var pool: Array[Dictionary] = StructureCatalog.roll_available(owned)
	var pool_ids: Array = pool.map(func(e): return e["id"])
	check(pool.size() == 5 and not pool_ids.has("arrow_tower"), "roll_available tira o que ja tem")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_structure_catalog.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"`
Expected: `Parse Error` (identificador `StructureCatalog` não existe).

- [ ] **Step 3: Implementar**

`scripts/world/structure_catalog.gd`:
```gdscript
class_name StructureCatalog
extends RefCounted

# Catálogo único das estruturas compráveis (loja, painel de dev). `name`/`desc`
# são keys de tradução. Preço final na loja = base_price +
# STRUCTURE_SURCHARGE_PER_OWNED (wave_shop) por estrutura possuída.
const ENTRIES: Array[Dictionary] = [
	{"id": "arrow_tower", "scene": "res://scenes/world/structures/arrow_tower.tscn", "name": "SHOP_TOWER_NAME", "desc": "SHOP_TOWER_DESC", "base_price": 7},
	{"id": "lightning_obelisk", "scene": "res://scenes/world/structures/lightning_obelisk.tscn", "name": "SHOP_STRUCT_LIGHTNING_OBELISK_NAME", "desc": "SHOP_STRUCT_LIGHTNING_OBELISK_DESC", "base_price": 8},
	{"id": "thorn_barricade", "scene": "res://scenes/world/structures/thorn_barricade.tscn", "name": "SHOP_STRUCT_THORN_BARRICADE_NAME", "desc": "SHOP_STRUCT_THORN_BARRICADE_DESC", "base_price": 6},
	{"id": "war_banner", "scene": "res://scenes/world/structures/war_banner.tscn", "name": "SHOP_STRUCT_WAR_BANNER_NAME", "desc": "SHOP_STRUCT_WAR_BANNER_DESC", "base_price": 9},
	{"id": "frost_tower", "scene": "res://scenes/world/structures/frost_tower.tscn", "name": "SHOP_STRUCT_FROST_TOWER_NAME", "desc": "SHOP_STRUCT_FROST_TOWER_DESC", "base_price": 8},
	{"id": "healing_fountain", "scene": "res://scenes/world/structures/healing_fountain.tscn", "name": "SHOP_STRUCT_HEALING_FOUNTAIN_NAME", "desc": "SHOP_STRUCT_HEALING_FOUNTAIN_DESC", "base_price": 9},
]


static func by_id(id: String) -> Dictionary:
	for e in ENTRIES:
		if String(e["id"]) == id:
			return e
	return {}


static func id_for_scene(scene_path: String) -> String:
	for e in ENTRIES:
		if String(e["scene"]) == scene_path:
			return String(e["id"])
	return ""


# Ids do catálogo já possuídos (vivos ou escombro), a partir de
# wave_manager.owned_structures ([{scene_path, position, instance}]). Entradas que
# não são do catálogo (ex: claudio_druida) são ignoradas.
static func owned_ids(owned_structures: Array) -> Array[String]:
	var out: Array[String] = []
	for entry in owned_structures:
		var id: String = id_for_scene(String((entry as Dictionary).get("scene_path", "")))
		if id != "" and not out.has(id):
			out.append(id)
	return out


# Estruturas que o player ainda não tem (máximo 1 de cada tipo), embaralhadas.
static func roll_available(owned_structures: Array) -> Array[Dictionary]:
	var owned: Array[String] = owned_ids(owned_structures)
	var pool: Array[Dictionary] = []
	for e in ENTRIES:
		if not owned.has(String(e["id"])):
			pool.append(e)
	pool.shuffle()
	return pool
```

- [ ] **Step 4: Atualizar cache de classes e rodar o teste**

```bash
"$G" --headless --path . --import > /dev/null 2>&1 || true
"$G" --headless --path . -s "$PWD/_dev/tests/test_structure_catalog.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
```
Expected: 6 linhas `PASS`, nenhuma `FAIL`.

- [ ] **Step 5: Commit**

```bash
git add scripts/world/structure_catalog.gd scripts/world/structure_catalog.gd.uid _dev/tests/test_structure_catalog.gd
git commit -m "feat(estruturas): StructureCatalog com as 6 estruturas compraveis

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```
(Se o `.uid` não tiver sido gerado, o `git add` reclama — remova-o do comando.)

---

### Task 2: Base `Structure` + Torre de Flechas herdando

**Files:**
- Create: `scripts/world/structure.gd`
- Modify: `scripts/world/arrow_tower.gd` (arquivo inteiro)
- Test: `_dev/tests/test_structure_base.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_structure_base.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var tower: Node2D = load("res://scenes/world/structures/arrow_tower.tscn").instantiate()
	world.add_child(tower)
	await process_frame
	check(tower is Structure, "torre herda de Structure")
	check(tower.is_in_group("structure") and tower.is_in_group("ally"), "torre entra nos grupos")
	check(is_equal_approx(tower.hp, 300.0), "torre nasce com 300 de vida")
	tower.take_damage(100.0)
	check(is_equal_approx(tower.hp, 200.0), "take_damage desconta vida")
	tower.take_damage(500.0)
	check(tower.is_dead, "vira escombro a 0 de vida")
	check(not tower.is_in_group("structure") and not tower.is_in_group("ally"), "escombro sai dos grupos de alvo")
	check(tower.sprite.animation == &"broken", "escombro troca pro sprite quebrado")
	check(tower.timer_left.is_stopped() and tower.timer_right.is_stopped(), "escombro para de atirar")
	tower.revive()
	check(not tower.is_dead and is_equal_approx(tower.hp, tower.max_hp), "revive volta com vida cheia")
	check(tower.is_in_group("structure") and tower.is_in_group("ally"), "revive volta pros grupos")
	check(tower.sprite.animation == &"idle", "revive volta pro idle")
	check(not tower.timer_left.is_stopped(), "revive volta a atirar")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_structure_base.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"`
Expected: `Parse Error` (`Structure` não existe).

- [ ] **Step 3: Criar a base**

`scripts/world/structure.gd`:
```gdscript
class_name Structure
extends Node2D

# Base das estruturas compráveis (torre, obelisco, barricada, estandarte, glacial,
# fonte). Cuida do que é igual em todas: vida, flash/número/efeito de dano, barra
# de vida, aviso de "sob ataque" no HUD, virar escombro e revive(). Cada estrutura
# implementa só o comportamento, pelos ganchos _structure_process / _on_destroyed /
# _on_revived / _extra_target_groups.

signal tower_attacked(tower: Node2D)
signal tower_destroyed(tower: Node2D)

@export var max_hp: float = 300.0
@export var damage_effect_scene: PackedScene
@export var damage_number_scene: PackedScene
@export var kill_effect_scene: PackedScene

const BODY_CENTER_OFFSET: Vector2 = Vector2(0, -38)
const SPRITE_SCALE: Vector2 = Vector2(1.15, 1.15)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hp_bar: Node2D = get_node_or_null("HpBar")

var hp: float
var _flash_tween: Tween
# Estado "quebrada": ao morrer, a estrutura NÃO some — vira escombro (sprite
# quebrado) mantendo a colisão, até o wave_manager chamar revive() após o delay.
var is_dead: bool = false


func _ready() -> void:
	_join_target_groups()
	hp = max_hp
	if hp_bar != null:
		hp_bar.set_ratio(1.0)
		hp_bar.visible = true
	# Conecta no HUD pra notificar quando levar hit (indicator off-screen).
	tower_attacked.connect(_notify_hud_attacked)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_structure_process(delta)


# ---------- Ganchos das estruturas ----------

# Comportamento por frame enquanto de pé (não roda no escombro nem no fantasma
# da colocação, que fica com process_mode DISABLED).
func _structure_process(_delta: float) -> void:
	pass


func _on_destroyed() -> void:
	pass


func _on_revived() -> void:
	pass


# Grupos de alvo além de "structure"/"ally" (ex: barricada entra em "taunt").
# Todos saem no escombro e voltam no revive.
func _extra_target_groups() -> Array[String]:
	return []


# ---------- Vida / escombro ----------

func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	if hp_bar != null:
		hp_bar.set_ratio(hp / max_hp)
		hp_bar.visible = true
	_flash_damage()
	_spawn_damage_effect()
	_spawn_damage_number(amount)
	tower_attacked.emit(self)
	if hp <= 0.0:
		_destroy()


func _destroy() -> void:
	if is_dead:
		return
	is_dead = true
	tower_destroyed.emit(self)
	# NÃO some: vira escombro. Mantém a colisão (Body) — continua bloqueando o
	# espaço. Só para de agir e de ser alvo dos inimigos.
	if hp_bar != null:
		hp_bar.visible = false
	_leave_target_groups()
	_on_destroyed()
	# Múltiplas explosões espalhadas pra um efeito mais dramático.
	if kill_effect_scene != null:
		for i in 6:
			var fx := kill_effect_scene.instantiate()
			_get_world().add_child(fx)
			var off := Vector2(randf_range(-22.0, 22.0), randf_range(-65.0, -8.0))
			fx.global_position = global_position + off
			if fx is Node2D:
				(fx as Node2D).scale = Vector2.ONE * randf_range(0.7, 1.3)
	# Troca o sprite pra arte quebrada (mesmo offset/scale → alinha com a base).
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if sprite != null:
		sprite.modulate = Color.WHITE
		sprite.scale = SPRITE_SCALE
		sprite.play(&"broken")


# Reconstrói no lugar (chamado pelo wave_manager após o delay de respawn, ou no
# início do round). Volta a agir e a ser alvo, HP cheio.
func revive() -> void:
	is_dead = false
	hp = max_hp
	if sprite != null:
		sprite.modulate = Color.WHITE
		sprite.scale = SPRITE_SCALE
		sprite.play(&"idle")
	if hp_bar != null:
		hp_bar.set_ratio(1.0)
		hp_bar.visible = true
	_join_target_groups()
	_on_revived()


func _join_target_groups() -> void:
	for g in _target_groups():
		if not is_in_group(g):
			add_to_group(g)


func _leave_target_groups() -> void:
	for g in _target_groups():
		remove_from_group(g)


func _target_groups() -> Array[String]:
	var groups: Array[String] = ["structure", "ally"]
	groups.append_array(_extra_target_groups())
	return groups


# ---------- Helpers pras estruturas que atacam ----------

# Inimigo vivo mais próximo de `origin` dentro de `max_range`, ignorando os de
# `exclude`, aliados (tank/decoy no grupo enemy) e bosses com escudo.
func _nearest_enemy(origin: Vector2, max_range: float, exclude: Array = []) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in get_tree().get_nodes_in_group("enemy"):
		if not _is_valid_enemy(e) or exclude.has(e):
			continue
		var d: float = (e as Node2D).global_position.distance_to(origin)
		if d <= best_dist:
			best = e
			best_dist = d
	return best


# Todos os inimigos vivos a até `radius` de `origin`.
func _enemies_within(origin: Vector2, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if _is_valid_enemy(e) and (e as Node2D).global_position.distance_to(origin) <= radius:
			out.append(e)
	return out


func _is_valid_enemy(e: Node) -> bool:
	if not is_instance_valid(e) or not (e is Node2D):
		return false
	if e.is_queued_for_deletion() or e.is_in_group("ally") or e.is_in_group("boss_shielded"):
		return false
	if not e.has_method("take_damage"):
		return false
	return not ("hp" in e and float(e.hp) <= 0.0)


# Dano direto creditado no painel de dano (TAB) sob `source_id`.
func _deal_damage(target: Node, amount: float, source_id: String) -> void:
	var p := get_tree().get_first_node_in_group("player")
	var was_alive: bool = (not ("hp" in target)) or float(target.hp) > 0.0
	target.take_damage(amount)
	if p == null:
		return
	if p.has_method("notify_damage_dealt_by_source"):
		p.notify_damage_dealt_by_source(amount, source_id)
	if was_alive and ("hp" in target) and float(target.hp) <= 0.0 and p.has_method("notify_kill_by_source"):
		p.notify_kill_by_source(source_id)


# ---------- Feedback de dano ----------

func _notify_hud_attacked(_tower: Node2D) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("notify_tower_attacked"):
		hud.notify_tower_attacked(self)


func _flash_damage() -> void:
	if sprite == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(1.5, 0.3, 0.3, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)


func _spawn_damage_effect() -> void:
	if damage_effect_scene == null:
		return
	var fx := damage_effect_scene.instantiate()
	_get_world().add_child(fx)
	fx.global_position = global_position + BODY_CENTER_OFFSET


func _spawn_damage_number(amount: float) -> void:
	if damage_number_scene == null:
		return
	var num := damage_number_scene.instantiate()
	num.amount = int(round(amount))
	num.position = global_position + Vector2(0, -90)
	get_tree().current_scene.add_child(num)


func _get_world() -> Node:
	var w := get_tree().get_first_node_in_group("world")
	return w if w != null else get_tree().current_scene
```

- [ ] **Step 4: Reescrever a Torre de Flechas herdando da base**

Substituir o conteúdo inteiro de `scripts/world/arrow_tower.gd` por:
```gdscript
extends Structure

# Torre de flechas: 2 muzzles independentes (esq + dir) atirando em inimigos
# próximos. Cada muzzle tem cooldown próprio. Flecha = arrow do player com
# 80% do dano. Vida/escombro/revive vêm da base Structure.

@export var arrow_scene: PackedScene
@export var detection_range: float = 180.0
@export var muzzle_cooldown: float = 3.0
@export var damage_multiplier: float = 0.8

const SILHOUETTE_SHADER: Shader = preload("res://shaders/silhouette.gdshader")

@onready var muzzle_left: Marker2D = $MuzzleLeft
@onready var muzzle_right: Marker2D = $MuzzleRight
@onready var timer_left: Timer = $TimerLeft
@onready var timer_right: Timer = $TimerRight


func _ready() -> void:
	super._ready()
	timer_left.wait_time = muzzle_cooldown
	timer_right.wait_time = muzzle_cooldown
	timer_left.one_shot = true
	timer_right.one_shot = true
	timer_left.timeout.connect(_try_shoot.bind(muzzle_left, timer_left))
	timer_right.timeout.connect(_try_shoot.bind(muzzle_right, timer_right))
	_start_timers()


func _on_destroyed() -> void:
	timer_left.stop()
	timer_right.stop()


func _on_revived() -> void:
	_start_timers()


func _start_timers() -> void:
	timer_left.start(randf_range(0.0, 0.5))
	timer_right.start(randf_range(0.5, 1.0))


func _try_shoot(muzzle: Marker2D, timer: Timer) -> void:
	var target: Node2D = _find_nearest_enemy()
	if target != null and arrow_scene != null:
		_fire_arrow(muzzle, target)
	timer.start(muzzle_cooldown)


func _find_nearest_enemy() -> Node2D:
	# Prioriza magos / summoner_mages dentro do range. Se não houver, cai no
	# inimigo mais próximo de qualquer tipo.
	var priority: Node2D = null
	var priority_dist: float = detection_range
	var fallback: Node2D = null
	var fallback_dist: float = detection_range
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e):
			continue
		# Pula bosses com shield ativo — flecha não dá dano e desperdiça munição.
		if (e as Node).is_in_group("boss_shielded"):
			continue
		var enemy: Node2D = e as Node2D
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist >= fallback_dist:
			continue
		if enemy.is_in_group("mage") or enemy.is_in_group("summoner_mage"):
			if dist < priority_dist:
				priority = enemy
				priority_dist = dist
		if dist < fallback_dist:
			fallback = enemy
			fallback_dist = dist
	return priority if priority != null else fallback


func _fire_arrow(muzzle: Marker2D, target: Node2D) -> void:
	var arrow := arrow_scene.instantiate()
	# Source ANTES de add_child pra arrow ignorar colisão com a própria torre.
	if "source" in arrow:
		arrow.source = self
	if "telemetry_source_id" in arrow:
		arrow.telemetry_source_id = "arrow_tower"
	_get_world().add_child(arrow)
	arrow.global_position = muzzle.global_position
	if "damage" in arrow:
		arrow.damage = arrow.damage * damage_multiplier
	# Torre NÃO propaga curse on-hit — flecha da torre é dano puro, não pode
	# converter inimigos em aliados (evita escalada de conversões via torre).
	var target_pos: Vector2 = target.global_position + Vector2(0, -12)
	var dir: Vector2 = (target_pos - muzzle.global_position).normalized()
	if arrow.has_method("set_direction"):
		arrow.set_direction(dir)
```
Diferença de comportamento em relação a hoje: nenhuma (timers continuam com os mesmos atrasos aleatórios; `_physics_process` da base só chama o gancho vazio).

- [ ] **Step 5: Cache de classes + teste + fumaça**

```bash
"$G" --headless --path . --import > /dev/null 2>&1 || true
"$G" --headless --path . -s "$PWD/_dev/tests/test_structure_base.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```
Expected: 13 `PASS`, nenhum `FAIL`; fumaça `OK sem erros`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/structure.gd scripts/world/structure.gd.uid scripts/world/arrow_tower.gd _dev/tests/test_structure_base.gd
git commit -m "refactor(estruturas): base Structure; Torre de Flechas herda dela sem mudar comportamento

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Guarda no `FreezeDebuff` (congelar sem dano)

A Torre Glacial congela com `dps = 0`. Hoje o tick chamaria `take_damage(0)` (flash + número "0") a cada 0,5s.

**Files:**
- Modify: `scripts/skills/freeze_debuff.gd` (início de `_apply_tick`)

- [ ] **Step 1: Adicionar a guarda**

No começo de `func _apply_tick() -> void:` trocar:
```gdscript
func _apply_tick() -> void:
	var parent: Node = get_parent()
```
por:
```gdscript
func _apply_tick() -> void:
	# Congelamento sem DoT (ex: Torre Glacial passa dps = 0): só segura o inimigo.
	if dps <= 0.0:
		return
	var parent: Node = get_parent()
```

- [ ] **Step 2: Fumaça**

Run: `"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"`
Expected: `OK sem erros`.

- [ ] **Step 3: Commit**

```bash
git add scripts/skills/freeze_debuff.gd
git commit -m "fix(gelo): FreezeDebuff com dps 0 nao da tick de dano

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Escritor de `.aseprite`

Gera arquivos que o Rafa abre e edita no Aseprite: RGBA, camadas, 1 cel por frame/camada, tags.
Formato (little-endian): header 128 bytes (magic `0xA5E0`); por frame: header 16 bytes (magic `0xF1FA`) + chunks `[u32 tamanho][u16 tipo][dados]`; layer `0x2004`, cel `0x2005` tipo 2 (zlib), tags `0x2018`. `Image.get_data().compress(FileAccess.COMPRESSION_DEFLATE)` gera zlib, que é o que o Aseprite espera.

**Files:**
- Create: `_dev/ferramentas-estruturas/aseprite_writer.gd`
- Test: `_dev/tests/test_aseprite_writer.gd`

- [ ] **Step 1: Escrever o teste (ida e volta)**

`_dev/tests/test_aseprite_writer.gd`:
```gdscript
extends SceneTree

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var a := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	a.fill(Color(1, 0, 0, 1))
	var b := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	b.set_pixel(3, 2, Color(0, 1, 0, 1))
	var path := OS.get_temp_dir().path_join("tq_test.aseprite")
	var err: Error = AsepriteWriter.write(path, 8, 6, ["Base", "Brilho"], [[a, b], [a, null]], [{"name": "idle", "from": 0, "to": 1}])
	check(err == OK, "write retorna OK")
	var back: Dictionary = AsepriteWriter.read_back(path)
	check(int(back.get("frames", 0)) == 2 and int(back.get("width", 0)) == 8 and int(back.get("height", 0)) == 6, "header: 2 frames 8x6")
	check((back.get("layers", []) as Array) == ["Base", "Brilho"], "nomes das camadas")
	check((back.get("tags", []) as Array) == ["idle"], "tag idle")
	var cels: Dictionary = back.get("cels", {})
	check(cels.has("0:0") and (cels["0:0"] as Image).get_data() == a.get_data(), "cel frame0/Base igual")
	check(cels.has("0:1") and (cels["0:1"] as Image).get_pixel(3, 2) == Color(0, 1, 0, 1), "cel frame0/Brilho igual")
	check(not cels.has("1:1"), "cel vazio nao e escrito")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_aseprite_writer.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error|Cannot"`
Expected: erro de carregamento (`aseprite_writer.gd` não existe).

- [ ] **Step 3: Implementar**

`_dev/ferramentas-estruturas/aseprite_writer.gd`:
```gdscript
extends RefCounted

# Escreve .aseprite RGBA (spec: github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md).
# layers: nomes de trás pra frente. frames[f][l]: Image RGBA8 do tamanho do canvas
# (ou null = cel vazio). tags: [{name, from, to}].

const MAGIC_FILE: int = 0xA5E0
const MAGIC_FRAME: int = 0xF1FA
const CHUNK_LAYER: int = 0x2004
const CHUNK_CEL: int = 0x2005
const CHUNK_TAGS: int = 0x2018


static func write(path: String, w: int, h: int, layers: Array, frames: Array, tags: Array, frame_ms: int = 250) -> Error:
	var body := PackedByteArray()
	for f in frames.size():
		var chunks: Array[PackedByteArray] = []
		if f == 0:
			for li in layers.size():
				chunks.append(_layer_chunk(String(layers[li])))
			if not tags.is_empty():
				chunks.append(_tags_chunk(tags))
		for li in layers.size():
			var im: Image = frames[f][li]
			if im != null:
				chunks.append(_cel_chunk(li, im))
		var data := PackedByteArray()
		for c in chunks:
			data.append_array(c)
		var fh := StreamPeerBuffer.new()
		fh.put_u32(16 + data.size())
		fh.put_u16(MAGIC_FRAME)
		fh.put_u16(mini(chunks.size(), 0xFFFF))
		fh.put_u16(frame_ms)
		fh.put_u8(0)
		fh.put_u8(0)
		fh.put_u32(chunks.size())
		body.append_array(fh.data_array)
		body.append_array(data)
	var hd := StreamPeerBuffer.new()
	hd.put_u32(128 + body.size())
	hd.put_u16(MAGIC_FILE)
	hd.put_u16(frames.size())
	hd.put_u16(w)
	hd.put_u16(h)
	hd.put_u16(32)  # RGBA
	hd.put_u32(1)  # flag: opacidade de camada válida
	hd.put_u16(frame_ms)
	hd.put_u32(0)
	hd.put_u32(0)
	hd.put_u8(0)  # índice transparente (só pra paleta)
	for i in 3:
		hd.put_u8(0)
	hd.put_u16(0)  # número de cores
	hd.put_u8(1)  # pixel width
	hd.put_u8(1)  # pixel height
	hd.put_16(0)
	hd.put_16(0)
	hd.put_u16(16)
	hd.put_u16(16)
	for i in 84:
		hd.put_u8(0)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(hd.data_array)
	f.store_buffer(body)
	f.close()
	return OK


static func _chunk(type: int, data: PackedByteArray) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u32(6 + data.size())
	s.put_u16(type)
	s.put_data(data)
	return s.data_array


static func _put_string(s: StreamPeerBuffer, text: String) -> void:
	var b := text.to_utf8_buffer()
	s.put_u16(b.size())
	s.put_data(b)


static func _layer_chunk(name: String) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u16(3)  # visível + editável
	s.put_u16(0)  # camada normal
	s.put_u16(0)  # nível de filho
	s.put_u16(0)
	s.put_u16(0)
	s.put_u16(0)  # blend normal
	s.put_u8(255)
	for i in 3:
		s.put_u8(0)
	_put_string(s, name)
	return _chunk(CHUNK_LAYER, s.data_array)


static func _cel_chunk(layer_index: int, im: Image) -> PackedByteArray:
	var img := im.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var s := StreamPeerBuffer.new()
	s.put_u16(layer_index)
	s.put_16(0)  # x
	s.put_16(0)  # y
	s.put_u8(255)
	s.put_u16(2)  # cel comprimido
	s.put_16(0)  # z-index
	for i in 5:
		s.put_u8(0)
	s.put_u16(img.get_width())
	s.put_u16(img.get_height())
	s.put_data(img.get_data().compress(FileAccess.COMPRESSION_DEFLATE))
	return _chunk(CHUNK_CEL, s.data_array)


static func _tags_chunk(tags: Array) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u16(tags.size())
	for i in 8:
		s.put_u8(0)
	for t in tags:
		s.put_u16(int(t["from"]))
		s.put_u16(int(t["to"]))
		s.put_u8(0)  # direção: forward
		s.put_u16(0)  # repeat
		for i in 6:
			s.put_u8(0)
		for i in 3:
			s.put_u8(0)  # cor (deprecated)
		s.put_u8(0)
		_put_string(s, String(t["name"]))
	return _chunk(CHUNK_TAGS, s.data_array)


# Leitura mínima pra validar o que foi escrito: {frames, width, height, layers,
# tags, cels{"frame:layer": Image}}.
static func read_back(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	s.seek(6)
	var nframes: int = s.get_u16()
	var w: int = s.get_u16()
	var h: int = s.get_u16()
	var out := {"frames": nframes, "width": w, "height": h, "layers": [], "tags": [], "cels": {}}
	var pos: int = 128
	for f in nframes:
		s.seek(pos)
		var fsize: int = s.get_u32()
		s.seek(pos + 12)
		var nchunks: int = s.get_u32()
		var cpos: int = pos + 16
		for c in nchunks:
			s.seek(cpos)
			var csize: int = s.get_u32()
			var ctype: int = s.get_u16()
			if ctype == CHUNK_LAYER:
				s.seek(cpos + 6 + 16)
				var n: int = s.get_u16()
				out["layers"].append(bytes.slice(cpos + 6 + 18, cpos + 6 + 18 + n).get_string_from_utf8())
			elif ctype == CHUNK_TAGS:
				s.seek(cpos + 6)
				var ntags: int = s.get_u16()
				var tp: int = cpos + 6 + 10
				for t in ntags:
					s.seek(tp + 17)
					var n2: int = s.get_u16()
					out["tags"].append(bytes.slice(tp + 19, tp + 19 + n2).get_string_from_utf8())
					tp += 19 + n2
			elif ctype == CHUNK_CEL:
				s.seek(cpos + 6)
				var li: int = s.get_u16()
				s.seek(cpos + 6 + 16)
				var cw: int = s.get_u16()
				var ch: int = s.get_u16()
				var comp := bytes.slice(cpos + 6 + 20, cpos + csize)
				var raw := comp.decompress(cw * ch * 4, FileAccess.COMPRESSION_DEFLATE)
				out["cels"]["%d:%d" % [f, li]] = Image.create_from_data(cw, ch, false, Image.FORMAT_RGBA8, raw)
			cpos += csize
		pos += fsize
	return out
```

- [ ] **Step 4: Rodar o teste**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_aseprite_writer.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"`
Expected: 7 `PASS`.
Se `preload("res://_dev/...")` falhar por causa do `.gdignore`, trocar por `load("<caminho absoluto>")` no teste e no gerador.

- [ ] **Step 5: Commit**

```bash
git add _dev/ferramentas-estruturas/aseprite_writer.gd _dev/tests/test_aseprite_writer.gd
git commit -m "tool(arte): escritor de .aseprite com camadas, frames e tags

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Arte das 5 estruturas (com aprovação do Rafa)

Arte é iterativa: o gerador abaixo dá a estrutura completa (paleta, helpers, export); o desenho de cada estrutura segue a "receita" e é ajustado olhando a folha de revisão até o Rafa aprovar. **Não seguir pra Task 6 sem aprovação.**

**Files:**
- Create: `_dev/ferramentas-estruturas/desenhar_estruturas.gd`
- Create (saída): em `assets/estruturas/`: `obelisco de raio.png`/`obelisco de raio quebrado.png`/`obelisco de raio.aseprite`, `barricada de espinhos.png`/`barricada de espinhos quebrada.png`/`.aseprite`, `estandarte de guerra.png`/`estandarte de guerra quebrado.png`/`.aseprite`, `torre glacial.png`/`torre glacial quebrada.png`/`.aseprite`, `fonte de cura.png`/`fonte de cura quebrada.png`/`.aseprite`, `cristal de gelo.png` (16×8, 2 frames de 8×8).

**Formato fixo (igual à Torre de Flechas):** canvas 64×75; sheet de idle 192×75 (3 frames lado a lado); quebrado 64×75; base no chão em y = 74, centro x = 32 (a cena usa `offset = (0, -38)` e escala 1.15); contorno `#1f0b08`; camadas `.aseprite`: `Base`, `Corpo`, `Detalhe`, `Brilho`; frames 0-2 = idle, frame 3 = quebrada; tags `idle` (0-2) e `quebrada` (3).

- [ ] **Step 1: Criar o gerador (framework completo)**

`_dev/ferramentas-estruturas/desenhar_estruturas.gd`:
```gdscript
extends SceneTree

# Desenha as estruturas novas no estilo da Torre de Flechas e exporta PNG (o que
# o jogo usa) + .aseprite (camadas Base/Corpo/Detalhe/Brilho pro Rafa retocar).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/desenhar_estruturas.gd"

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const OUT_DIR := "res://assets/estruturas/"
const REVIEW := "res://_dev/ferramentas-estruturas/revisao_estruturas.png"
const W := 64
const H := 75
const LAYERS := ["Base", "Corpo", "Detalhe", "Brilho"]

# Paleta da Torre de Flechas (frame 0) + um destaque por estrutura.
const C := {
	"outline": "1f0b08", "wood_dark": "28120e", "wood": "3e1d17", "wood_light": "4b1f17",
	"stone_dark": "4b3f54", "stone_shadow": "594a65", "stone": "72657c", "stone_mid": "7c7284", "stone_light": "92879a",
	"purple_dark": "1e0c35", "purple": "2f164f", "purple_mid": "45246e", "purple_light": "9073b4",
	"gold": "e6c35a", "yellow": "fbdd82", "yellow_hot": "fff4c2",
	"ice_dark": "1b316c", "ice": "5fc8e6", "ice_light": "c8f4ff",
	"thorn_dark": "1f3a24", "thorn": "3e6b3a", "rose": "c2476e",
	"water_dark": "1d4f8a", "water": "3f8fd6", "water_light": "a6dcff",
}

var _tower_base: Image  # pedra da base da Torre de Flechas (y >= 52), reaproveitada


func _initialize() -> void:
	var tower := Image.load_from_file(ProjectSettings.globalize_path("res://assets/estruturas/torre de flechas.png"))
	tower.convert(Image.FORMAT_RGBA8)
	_tower_base = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_tower_base.blit_rect(tower, Rect2i(0, 52, W, H - 52), Vector2i(0, 52))
	var all := {
		"obelisco de raio": [_draw_obelisk, "quebrado"],
		"barricada de espinhos": [_draw_barricade, "quebrada"],
		"estandarte de guerra": [_draw_banner, "quebrado"],
		"torre glacial": [_draw_frost_tower, "quebrada"],
		"fonte de cura": [_draw_fountain, "quebrada"],
	}
	var review_rows: Array[Image] = []
	for name in all:
		var frames: Array = []  # frames[f] = [Base, Corpo, Detalhe, Brilho]
		for f in 4:
			var layers: Array = []
			for l in LAYERS.size():
				layers.append(Image.create(W, H, false, Image.FORMAT_RGBA8))
			(all[name][0] as Callable).call(layers, f)
			frames.append(layers)
		_export(name, String(all[name][1]), frames)
		review_rows.append(_flatten_row(frames))
	_export_crystal()
	_export_review(review_rows)
	print("arte gerada")
	quit()


# ---------- Primitivas ----------

func col(key: String) -> Color:
	return Color.html(C[key])

func px(im: Image, x: int, y: int, key: String) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, col(key))

func rect(im: Image, x: int, y: int, w: int, h: int, key: String) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			px(im, xx, yy, key)

func ellipse(im: Image, cx: int, cy: int, rx: int, ry: int, key: String) -> void:
	for yy in range(cy - ry, cy + ry + 1):
		for xx in range(cx - rx, cx + rx + 1):
			var dx := float(xx - cx) / maxf(rx, 0.5)
			var dy := float(yy - cy) / maxf(ry, 0.5)
			if dx * dx + dy * dy <= 1.0:
				px(im, xx, yy, key)

func line(im: Image, x0: int, y0: int, x1: int, y1: int, key: String) -> void:
	var n: int = maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var t := float(i) / maxf(n, 1)
		px(im, roundi(lerpf(x0, x1, t)), roundi(lerpf(y0, y1, t)), key)

# Contorno de 1px (cor "outline") em volta dos pixels opacos da camada.
func outline(im: Image) -> void:
	var src := im.duplicate() as Image
	for y in H:
		for x in W:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and src.get_pixel(q.x, q.y).a > 0.0:
					im.set_pixel(x, y, col("outline"))
					break

func stone_base(layers: Array) -> void:
	(layers[0] as Image).blit_rect(_tower_base, Rect2i(0, 0, W, H), Vector2i.ZERO)


# ---------- Receitas (desenhar; iterar olhando a folha de revisão) ----------
# Cada função recebe layers = [Base, Corpo, Detalhe, Brilho] e o frame f
# (0-2 idle, 3 quebrada). Desenhe com as primitivas acima e chame outline() na
# camada Corpo no fim.

func _draw_obelisk(layers: Array, f: int) -> void:
	# Base: pedra da torre. Corpo: pilar de pedra afunilando (x 24-40 em y 54 →
	# x 28-36 em y 16), rampa stone_dark/stone/stone_light da esquerda pra direita.
	# Detalhe: runas amarelas (yellow) em zigue-zague no meio (x 32, y 22-50) e um
	# cristal losango no topo (y 4-16). Brilho: f0 cristal yellow; f1 yellow_hot +
	# 2 faíscas; f2 faíscas em outra posição. f3 (quebrada): pilar cortado em y 40
	# com topo serrilhado, cristal caído em cacos no chão, runas apagadas.
	pass

func _draw_barricade(layers: Array, f: int) -> void:
	# Baixa e larga: estacas de madeira pontudas (x 8-56, topo y 50-58, base y 74),
	# rampa wood_dark/wood/wood_light. Detalhe: vinhas thorn_dark/thorn enroladas
	# (y 58-68) com espinhos e botões rose. Brilho: pontas das vinhas mudam 1px por
	# frame; botão rose pulsa. f3: estacas quebradas (topo y 64-68), vinhas rasgadas.
	pass

func _draw_banner(layers: Array, f: int) -> void:
	# Base: pedestal pequeno de pedra (x 24-40, y 66-74). Corpo: mastro wood
	# (x 31-32, y 8-66) + travessa (x 22-42, y 12). Detalhe: pano purple/purple_mid
	# (x 22-42, y 13-44) com rabo pontudo embaixo, barra gold e emblema gold
	# (círculo em (32, 26)). Brilho/animação: o pano ondula — desloca a borda de
	# baixo por coluna com seno (fase muda por frame). f3: mastro partido em y 40
	# inclinado, pano rasgado no chão.
	pass

func _draw_frost_tower(layers: Array, f: int) -> void:
	# Base: pedra da torre. Corpo: torrezinha de pedra (x 20-44, y 30-56) com
	# linhas de tijolo stone_shadow. Detalhe: cristal de gelo grande no topo
	# (x 24-40, y 4-32), facetas ice_dark/ice/ice_light. Brilho: ponto de brilho
	# ice_light corre pelas facetas (3 posições) + 2-3 pixels de geada. f3: cristal
	# estilhaçado, cacos no chão, topo da torre quebrado.
	pass

func _draw_fountain(layers: Array, f: int) -> void:
	# Base: bacia de pedra elíptica (centro (32, 66), rx 22, ry 8), rampa stone.
	# Corpo: pilar central (x 28-36, y 34-58) com tigela no topo (x 24-40, y 32-36).
	# Detalhe: água water_dark/water dentro da bacia (centro (32, 64), rx 18, ry 5) e
	# filete water_light caindo da tigela. Brilho: anéis water_light na água que
	# mudam por frame + 1 pixel de brilho. f3: bacia rachada, sem água, pedras soltas.
	pass


# ---------- Export ----------

func _flatten(layers: Array) -> Image:
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for l in layers:
		out.blend_rect(l, Rect2i(0, 0, W, H), Vector2i.ZERO)
	return out

func _flatten_row(frames: Array) -> Image:
	var row := Image.create(W * 4, H, false, Image.FORMAT_RGBA8)
	for f in 4:
		row.blit_rect(_flatten(frames[f]), Rect2i(0, 0, W, H), Vector2i(W * f, 0))
	return row

func _export(name: String, broken_word: String, frames: Array) -> void:
	var sheet := Image.create(W * 3, H, false, Image.FORMAT_RGBA8)
	for f in 3:
		sheet.blit_rect(_flatten(frames[f]), Rect2i(0, 0, W, H), Vector2i(W * f, 0))
	sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + name + ".png"))
	_flatten(frames[3]).save_png(ProjectSettings.globalize_path(OUT_DIR + name + " " + broken_word + ".png"))
	var err := AsepriteWriter.write(ProjectSettings.globalize_path(OUT_DIR + name + ".aseprite"), W, H, LAYERS, frames,
		[{"name": "idle", "from": 0, "to": 2}, {"name": "quebrada", "from": 3, "to": 3}])
	print(name, " -> ", "OK" if err == OK else "ERRO %d" % err)

func _export_crystal() -> void:
	# Projétil 8x8, 2 frames: losango ice com núcleo ice_light; frame 2 com o
	# brilho do outro lado.
	var sheet := Image.create(16, 8, false, Image.FORMAT_RGBA8)
	for f in 2:
		var im := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 8:
				if absi(x - 3) + absi(y - 3) <= 3:
					im.set_pixel(x, y, col("ice"))
		im.set_pixel(3, 3, col("ice_light"))
		im.set_pixel(2 if f == 0 else 4, 2 if f == 0 else 4, col("ice_light"))
		sheet.blit_rect(im, Rect2i(0, 0, 8, 8), Vector2i(8 * f, 0))
	sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + "cristal de gelo.png"))

func _export_review(rows: Array[Image]) -> void:
	# Folha 4x: Torre de Flechas (idle + quebrada) em cima, depois as 5 novas.
	var tower := Image.load_from_file(ProjectSettings.globalize_path("res://assets/estruturas/torre de flechas.png"))
	var tower_broken := Image.load_from_file(ProjectSettings.globalize_path("res://assets/estruturas/torre de flechas quebrada.png"))
	tower.convert(Image.FORMAT_RGBA8)
	tower_broken.convert(Image.FORMAT_RGBA8)
	var sheet := Image.create(W * 4, H * (rows.size() + 1), false, Image.FORMAT_RGBA8)
	sheet.fill(Color.html("1a1030"))
	sheet.blend_rect(tower, Rect2i(0, 0, W * 3, H), Vector2i.ZERO)
	sheet.blend_rect(tower_broken, Rect2i(0, 0, W, H), Vector2i(W * 3, 0))
	for i in rows.size():
		sheet.blend_rect(rows[i], Rect2i(0, 0, W * 4, H), Vector2i(0, H * (i + 1)))
	sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path(REVIEW))
```

- [ ] **Step 2: Desenhar cada receita**

Implementar os 5 `_draw_*` seguindo os comentários (coordenadas e cores de cada um). Regras: tudo dentro de 64×75, chão em y = 74, centro x = 32, `outline(layers[1])` no fim de cada função, só cores da paleta `C`.

- [ ] **Step 3: Gerar e revisar**

```bash
"$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/desenhar_estruturas.gd" 2>&1 | grep -E "OK|ERRO|arte gerada|SCRIPT ERROR"
```
Expected: 5 linhas `-> OK` e `arte gerada`. Abrir `_dev/ferramentas-estruturas/revisao_estruturas.png` (Read tool) e comparar com a torre: mesma escala, mesmo contorno, base no chão. Ajustar e rodar de novo até ficar consistente.

- [ ] **Step 4: Checkpoint — aprovação do Rafa**

Mostrar `revisao_estruturas.png` ao Rafa (caminho completo) e esperar aprovação/ajustes. Iterar Steps 2-3 conforme o pedido.

- [ ] **Step 5: Importar e commitar**

```bash
"$G" --headless --path . --import > /dev/null 2>&1 || true
ls assets/estruturas/*.import | wc -l   # Expected: 13 (2 da torre + 5 sheets + 5 quebradas + cristal)
git add assets/estruturas _dev/ferramentas-estruturas
git commit -m "art(estruturas): sprites + .aseprite das 5 estruturas novas e cristal de gelo

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Obelisco de Raio

**Files:**
- Create: `scripts/world/lightning_obelisk.gd`, `scenes/world/structures/lightning_obelisk.tscn`
- Test: `_dev/tests/test_lightning_obelisk.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_lightning_obelisk.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar taken: float = 0.0\nvar speed: float = 50.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var ob: Node2D = load("res://scenes/world/structures/lightning_obelisk.tscn").instantiate()
	world.add_child(ob)
	ob.global_position = Vector2.ZERO
	var a := make_enemy(world, Vector2(150, 0))    # 1º alvo (dentro de 200)
	var b := make_enemy(world, Vector2(250, 0))    # salto (100 de a)
	var c := make_enemy(world, Vector2(340, 0))    # salto (90 de b)
	var d := make_enemy(world, Vector2(430, 0))    # 3º salto: não deve acontecer
	var far := make_enemy(world, Vector2(0, 600))  # fora de tudo
	await process_frame
	check(is_equal_approx(ob.max_hp, 250.0), "vida 250")
	ob._structure_process(10.0)
	check(is_equal_approx(a.taken, 20.0) and is_equal_approx(b.taken, 20.0) and is_equal_approx(c.taken, 20.0), "raio acerta 1 + 2 saltos com 20 de dano")
	check(is_equal_approx(d.taken, 0.0) and is_equal_approx(far.taken, 0.0), "nao passa de 2 saltos nem acerta longe")
	ob._structure_process(1.0)
	check(is_equal_approx(a.taken, 20.0), "respeita o intervalo de 4s")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_lightning_obelisk.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error|Cannot"`
Expected: falha ao carregar `lightning_obelisk.tscn`.

- [ ] **Step 3: Script**

`scripts/world/lightning_obelisk.gd`:
```gdscript
extends Structure

# Obelisco de Raio: a cada `bolt_interval`, raio no inimigo mais próximo em
# `bolt_range` que salta pra até `chain_jumps` inimigos a <= `chain_jump_range` do
# anterior (sem repetir). Mesmo dano/visual/som do raio automático da Cadeia de
# Raios do player. Sem alvo: retenta no próximo frame.

@export var bolt_interval: float = 4.0
@export var bolt_range: float = 200.0
@export var chain_jumps: int = 2
@export var chain_jump_range: float = 120.0
@export var bolt_damage: float = 20.0

const SOURCE_ID: String = "lightning_obelisk"
# Topo do obelisco (de onde sai o raio). Ajustar junto com a arte.
const BOLT_ORIGIN: Vector2 = Vector2(0, -60)

var _cd: float = 0.0


func _ready() -> void:
	super._ready()
	_cd = randf_range(0.5, 1.5)


func _structure_process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	if _cast_bolt():
		_cd = bolt_interval


func _cast_bolt() -> bool:
	var target: Node2D = _nearest_enemy(global_position, bolt_range)
	if target == null:
		return false
	var world := _get_world()
	var from: Vector2 = global_position + BOLT_ORIGIN
	var hit: Array = []
	while target != null and hit.size() <= chain_jumps:
		_deal_damage(target, bolt_damage, SOURCE_ID)
		ChainVfx.spark_between(world, from, target.global_position)
		hit.append(target)
		from = target.global_position
		target = _nearest_enemy(from, chain_jump_range, hit)
	ChainVfx.play_chain_sound(world, global_position)
	return true
```

- [ ] **Step 4: Cena**

`scenes/world/structures/lightning_obelisk.tscn`:
```
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/world/lightning_obelisk.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/estruturas/obelisco de raio.png" id="2_tex"]
[ext_resource type="Texture2D" path="res://assets/estruturas/obelisco de raio quebrado.png" id="3_broken"]
[ext_resource type="Script" path="res://scripts/world/tree_fade.gd" id="4_fade"]
[ext_resource type="PackedScene" path="res://scenes/ui/hp_bar.tscn" id="5_hpbar"]
[ext_resource type="PackedScene" path="res://scenes/effects/damage_effect.tscn" id="6_dmg"]
[ext_resource type="PackedScene" path="res://scenes/effects/damage_number.tscn" id="7_dmgnum"]
[ext_resource type="PackedScene" path="res://scenes/effects/kill_effect.tscn" id="8_kill"]

[sub_resource type="AtlasTexture" id="A_0"]
atlas = ExtResource("2_tex")
region = Rect2(0, 0, 64, 75)

[sub_resource type="AtlasTexture" id="A_1"]
atlas = ExtResource("2_tex")
region = Rect2(64, 0, 64, 75)

[sub_resource type="AtlasTexture" id="A_2"]
atlas = ExtResource("2_tex")
region = Rect2(128, 0, 64, 75)

[sub_resource type="SpriteFrames" id="SF"]
animations = [{
"frames": [{
"duration": 1.0,
"texture": SubResource("A_0")
}, {
"duration": 1.0,
"texture": SubResource("A_1")
}, {
"duration": 1.0,
"texture": SubResource("A_2")
}],
"loop": true,
"name": &"idle",
"speed": 4.0
}, {
"frames": [{
"duration": 1.0,
"texture": ExtResource("3_broken")
}],
"loop": false,
"name": &"broken",
"speed": 1.0
}]

[sub_resource type="RectangleShape2D" id="BodyShape"]
size = Vector2(30, 18)

[sub_resource type="RectangleShape2D" id="FadeShape"]
size = Vector2(34, 82)

[node name="LightningObelisk" type="Node2D"]
script = ExtResource("1_script")
max_hp = 250.0
damage_effect_scene = ExtResource("6_dmg")
damage_number_scene = ExtResource("7_dmgnum")
kill_effect_scene = ExtResource("8_kill")

[node name="Shadow" type="Polygon2D" parent="."]
position = Vector2(0, -6)
scale = Vector2(1.1, 1.8)
color = Color(0, 0, 0, 0.32)
polygon = PackedVector2Array(20, 0, 15, 3.5, 8, 4.2, 0, 5, -15.7, 3, -19.3, -1.5, -16, -4, 0, -5, 16, -4)

[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]
texture_filter = 1
scale = Vector2(1.15, 1.15)
sprite_frames = SubResource("SF")
animation = &"idle"
autoplay = "idle"
offset = Vector2(0, -38)

[node name="Body" type="StaticBody2D" parent="."]
collision_layer = 2
collision_mask = 0

[node name="CollisionShape2D" type="CollisionShape2D" parent="Body"]
position = Vector2(0, -9)
shape = SubResource("BodyShape")

[node name="FadeArea" type="Area2D" parent="."]
collision_layer = 0
collision_mask = 5
script = ExtResource("4_fade")

[node name="CollisionShape2D" type="CollisionShape2D" parent="FadeArea"]
position = Vector2(0, -43)
shape = SubResource("FadeShape")

[node name="HpBar" parent="." instance=ExtResource("5_hpbar")]
position = Vector2(-8, -90)
fg_color = Color(0.4627451, 0.654902, 0.29803923, 1)
```

- [ ] **Step 5: Rodar teste + fumaça**

```bash
"$G" --headless --path . -s "$PWD/_dev/tests/test_lightning_obelisk.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```
Expected: 4 `PASS`; `OK sem erros`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/lightning_obelisk.gd scripts/world/lightning_obelisk.gd.uid scenes/world/structures/lightning_obelisk.tscn _dev/tests/test_lightning_obelisk.gd
git commit -m "feat(estruturas): Obelisco de Raio

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Torre Glacial + cristal

**Files:**
- Create: `scripts/world/frost_crystal.gd`, `scenes/world/structures/frost_crystal.tscn`, `scripts/world/frost_tower.gd`, `scenes/world/structures/frost_tower.tscn`
- Test: `_dev/tests/test_frost_tower.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_frost_tower.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar taken: float = 0.0\nvar speed: float = 50.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e

func has_child_of(node: Node, cls: Variant) -> bool:
	for c in node.get_children():
		if is_instance_of(c, cls):
			return true
	return false

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var crystal_scene: PackedScene = load("res://scenes/world/structures/frost_crystal.tscn")
	var e := make_enemy(world, Vector2(100, 0))
	for i in 2:
		var c: Node2D = crystal_scene.instantiate()
		c.target = e
		world.add_child(c)
		c._hit()
	check(is_equal_approx(e.taken, 20.0), "2 cristais = 20 de dano")
	check(has_child_of(e, SlowDebuff), "aplica lentidao")
	check(not has_child_of(e, FreezeDebuff), "2 acertos ainda nao congelam")
	var c3: Node2D = crystal_scene.instantiate()
	c3.target = e
	world.add_child(c3)
	c3._hit()
	await process_frame
	check(has_child_of(e, FreezeDebuff), "3o acerto congela")
	var boss := make_enemy(world, Vector2(0, 100))
	boss.add_to_group("cc_immune")
	for i in 3:
		var cb: Node2D = crystal_scene.instantiate()
		cb.target = boss
		world.add_child(cb)
		cb._hit()
	await process_frame
	check(not has_child_of(boss, FreezeDebuff), "cc_immune nao congela")
	var tower: Node2D = load("res://scenes/world/structures/frost_tower.tscn").instantiate()
	world.add_child(tower)
	tower.global_position = Vector2(60, 0)
	await process_frame
	var before: int = world.get_child_count()
	tower._structure_process(5.0)
	check(world.get_child_count() == before + 1, "torre dispara um cristal quando tem alvo")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_frost_tower.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error|Cannot"`
Expected: falha ao carregar `frost_crystal.tscn`.

- [ ] **Step 3: Cristal**

`scripts/world/frost_crystal.gd`:
```gdscript
extends Node2D

# Cristal da Torre Glacial: persegue o alvo e, ao acertar, dá dano + lentidão.
# A cada `freeze_hits` acertos no mesmo inimigo dentro de `freeze_window`
# segundos, congela (FreezeDebuff sem DoT). cc_immune: só a lentidão (o próprio
# SlowDebuff/FreezeDebuff se descartam em cc_immune).

@export var speed: float = 260.0
@export var damage: float = 10.0
@export var slow_factor: float = 0.6  # 0.6 = 40% de lentidão
@export var slow_duration: float = 2.0
@export var freeze_hits: int = 3
@export var freeze_window: float = 4.0
@export var freeze_duration: float = 1.5

const SOURCE_ID: String = "frost_tower"
const META_HITS: StringName = &"frost_tower_hits"
const AIM_OFFSET: Vector2 = Vector2(0, -10)

var target: Node2D = null


func _ready() -> void:
	var anim := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim != null:
		anim.play(&"default")


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or ("hp" in target and float(target.hp) <= 0.0):
		queue_free()
		return
	var to: Vector2 = target.global_position + AIM_OFFSET - global_position
	if to.length() <= speed * delta + 4.0:
		_hit()
		return
	global_position += to.normalized() * speed * delta
	rotation = to.angle()


func _hit() -> void:
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		var p := get_tree().get_first_node_in_group("player")
		var was_alive: bool = (not ("hp" in target)) or float(target.hp) > 0.0
		target.take_damage(damage)
		if p != null and p.has_method("notify_damage_dealt_by_source"):
			p.notify_damage_dealt_by_source(damage, SOURCE_ID)
		if was_alive and p != null and ("hp" in target) and float(target.hp) <= 0.0 and p.has_method("notify_kill_by_source"):
			p.notify_kill_by_source(SOURCE_ID)
		_apply_slow(target)
		_register_hit(target)
	queue_free()


func _apply_slow(t: Node) -> void:
	# Mesmo padrão do frostwisp: congelado/amaldiçoado já tem o próprio controle.
	for c in t.get_children():
		if c is FreezeDebuff or c is CurseDebuff:
			return
	if not ("speed" in t):
		return
	for c in t.get_children():
		if c is SlowDebuff:
			(c as SlowDebuff).refresh(slow_duration, slow_factor)
			return
	var deb := SlowDebuff.new()
	deb.duration = slow_duration
	deb.slow_factor = slow_factor
	t.add_child(deb)


func _register_hit(t: Node) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var data: Array = t.get_meta(META_HITS, [0, 0.0])
	var count: int = int(data[0])
	if now - float(data[1]) > freeze_window:
		count = 0
	count += 1
	if count >= freeze_hits:
		count = 0
		_freeze(t)
	t.set_meta(META_HITS, [count, now])


func _freeze(t: Node) -> void:
	if t.is_in_group("cc_immune"):
		return
	for c in t.get_children():
		if c is FreezeDebuff:
			(c as FreezeDebuff).refresh(freeze_duration)
			return
	var fd := FreezeDebuff.new()
	fd.duration = freeze_duration
	fd.dps = 0.0
	t.add_child(fd)
```

`scenes/world/structures/frost_crystal.tscn`:
```
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/world/frost_crystal.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/estruturas/cristal de gelo.png" id="2_tex"]

[sub_resource type="AtlasTexture" id="A_0"]
atlas = ExtResource("2_tex")
region = Rect2(0, 0, 8, 8)

[sub_resource type="AtlasTexture" id="A_1"]
atlas = ExtResource("2_tex")
region = Rect2(8, 0, 8, 8)

[sub_resource type="SpriteFrames" id="SF"]
animations = [{
"frames": [{
"duration": 1.0,
"texture": SubResource("A_0")
}, {
"duration": 1.0,
"texture": SubResource("A_1")
}],
"loop": true,
"name": &"default",
"speed": 10.0
}]

[node name="FrostCrystal" type="Node2D"]
script = ExtResource("1_script")

[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]
texture_filter = 1
sprite_frames = SubResource("SF")
```

- [ ] **Step 4: Torre**

`scripts/world/frost_tower.gd`:
```gdscript
extends Structure

# Torre Glacial: a cada `shot_interval`, atira um cristal (frost_crystal) no
# inimigo mais próximo em `detection_range`. O cristal faz dano + lentidão e,
# acumulando acertos, congela.

@export var crystal_scene: PackedScene
@export var shot_interval: float = 2.5
@export var detection_range: float = 180.0

# Ponta do cristal da torre (de onde o projétil sai). Ajustar junto com a arte.
const MUZZLE: Vector2 = Vector2(0, -58)

var _cd: float = 0.0


func _ready() -> void:
	super._ready()
	_cd = randf_range(0.3, 1.0)


func _structure_process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	var target: Node2D = _nearest_enemy(global_position, detection_range)
	if target == null or crystal_scene == null:
		return
	var crystal := crystal_scene.instantiate()
	crystal.target = target
	_get_world().add_child(crystal)
	crystal.global_position = global_position + MUZZLE
	_cd = shot_interval
```

`scenes/world/structures/frost_tower.tscn`: igual ao `lightning_obelisk.tscn` da Task 6, com estas diferenças — copiar o arquivo inteiro e trocar:
```
[ext_resource type="Script" path="res://scripts/world/frost_tower.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/estruturas/torre glacial.png" id="2_tex"]
[ext_resource type="Texture2D" path="res://assets/estruturas/torre glacial quebrada.png" id="3_broken"]
[ext_resource type="PackedScene" path="res://scenes/world/structures/frost_crystal.tscn" id="9_crystal"]
```
(a 4ª linha é nova; as outras ext_resource continuam iguais), e no nó raiz:
```
[node name="FrostTower" type="Node2D"]
script = ExtResource("1_script")
max_hp = 300.0
crystal_scene = ExtResource("9_crystal")
damage_effect_scene = ExtResource("6_dmg")
damage_number_scene = ExtResource("7_dmgnum")
kill_effect_scene = ExtResource("8_kill")
```
e `BodyShape` com `size = Vector2(40, 22)`, `CollisionShape2D` do Body em `position = Vector2(0, -11)`, `Shadow` com `scale = Vector2(1.4, 2.0)`. O resto (sub_resources de animação, FadeArea, HpBar) é idêntico.

- [ ] **Step 5: Rodar teste + fumaça**

```bash
"$G" --headless --path . -s "$PWD/_dev/tests/test_frost_tower.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```
Expected: 6 `PASS`; `OK sem erros`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/frost_crystal.gd* scripts/world/frost_tower.gd* scenes/world/structures/frost_crystal.tscn scenes/world/structures/frost_tower.tscn _dev/tests/test_frost_tower.gd
git commit -m "feat(estruturas): Torre Glacial (lentidao + congela no 3o acerto)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: `StructureTaunt` + Barricada de Espinhos + inimigos

**Files:**
- Create: `scripts/systems/structure_taunt.gd`, `scripts/world/thorn_barricade.gd`, `scenes/world/structures/thorn_barricade.tscn`
- Modify: `scripts/enemies/monkey_enemy.gd:457`, `mage_enemy.gd:469`, `insect_enemy.gd:134`, `dark_ball.gd:198`, `rose_monster.gd:163`, `stone_cube_enemy.gd:431`
- Test: `_dev/tests/test_thorn_barricade.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_thorn_barricade.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar taken: float = 0.0\nvar speed: float = 50.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var bar: Node2D = load("res://scenes/world/structures/thorn_barricade.tscn").instantiate()
	world.add_child(bar)
	bar.global_position = Vector2.ZERO
	await process_frame
	check(is_equal_approx(bar.max_hp, 900.0), "vida 900")
	check(StructureTaunt.pick(self, Vector2(150, 0)) == bar, "puxa quem esta a 150px")
	check(StructureTaunt.pick(self, Vector2(200, 0)) == null, "nao puxa a 200px")
	var touching := make_enemy(world, Vector2(20, 0))
	var away := make_enemy(world, Vector2(80, 0))
	bar._structure_process(1.0)
	check(is_equal_approx(touching.taken, 8.0), "espinho: 8 de dano por segundo (2 ticks de 0,5s)")
	check(is_equal_approx(away.taken, 0.0), "espinho nao alcanca longe")
	bar.take_damage(5000.0)
	check(StructureTaunt.pick(self, Vector2(10, 0)) == null, "escombro nao puxa mais")
	bar.revive()
	check(StructureTaunt.pick(self, Vector2(10, 0)) == bar, "revive volta a puxar")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_thorn_barricade.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error|Cannot"`
Expected: `Parse Error` (`StructureTaunt` não existe).

- [ ] **Step 3: `StructureTaunt`**

`scripts/systems/structure_taunt.gd`:
```gdscript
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
```

- [ ] **Step 4: Barricada**

`scripts/world/thorn_barricade.gd`:
```gdscript
extends Structure

# Barricada de Espinhos: não ataca. Puxa a atenção dos inimigos a até
# `taunt_radius` (StructureTaunt) e os espinhos ferem quem está encostado
# (`thorn_reach` da base) — dano por contato, porque take_damage não sabe quem
# atacou e os magos batem de longe.

@export var taunt_radius: float = 160.0
@export var thorn_dps: float = 8.0
@export var thorn_reach: float = 30.0

const THORN_TICK: float = 0.5
const SOURCE_ID: String = "thorn_barricade"

var _tick: float = 0.0


func _extra_target_groups() -> Array[String]:
	return [String(StructureTaunt.GROUP)]


func _structure_process(delta: float) -> void:
	_tick += delta
	while _tick >= THORN_TICK:
		_tick -= THORN_TICK
		for e in _enemies_within(global_position, thorn_reach):
			_deal_damage(e, thorn_dps * THORN_TICK, SOURCE_ID)
```
O `while` aplica todos os ticks acumulados (o teste chama `_structure_process(1.0)` = 2 ticks de 0,5s × 4 = 8).

`scenes/world/structures/thorn_barricade.tscn`: igual ao `lightning_obelisk.tscn` (Task 6) trocando:
```
[ext_resource type="Script" path="res://scripts/world/thorn_barricade.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/estruturas/barricada de espinhos.png" id="2_tex"]
[ext_resource type="Texture2D" path="res://assets/estruturas/barricada de espinhos quebrada.png" id="3_broken"]
```
nó raiz `[node name="ThornBarricade" type="Node2D"]` com `max_hp = 900.0`; `BodyShape` `size = Vector2(52, 14)`, CollisionShape2D do Body em `position = Vector2(0, -7)`; `Shadow` `scale = Vector2(1.6, 1.4)`; **remover** o nó `FadeArea` e o `CollisionShape2D` filho dele, o sub_resource `FadeShape` e o ext_resource `4_fade` (barricada é baixa, não precisa de fade); `HpBar` em `position = Vector2(-8, -44)`.

- [ ] **Step 5: Inimigos consultam o taunt**

Em cada arquivo, inserir o bloco abaixo **logo depois** do tratamento de aliado-amaldiçoado no `_pick_target`:
```gdscript
	# Barricada de Espinhos: puxa a atenção de quem está no raio dela.
	var taunt: Node2D = StructureTaunt.pick(get_tree(), global_position)
	if taunt != null:
		return taunt
```
Âncoras exatas (Edit tool, `old_string` → acrescentar o bloco entre as linhas):
- `scripts/enemies/monkey_enemy.gd`: entre `		return _pick_curse_ally_target()` e `	# Default: player ou tank ally mais próximo (claudio_druida etc.).`
- `scripts/enemies/mage_enemy.gd`: entre `		return _pick_curse_ally_target()` e `	# Tank_ally (claudio_druida, mini_arbusto decoy) tem PRIORIDADE INCONDICIONAL`
- `scripts/enemies/stone_cube_enemy.gd`: entre `		return _pick_curse_ally_target()` e `	# Default: player visível, senão tank ally / torre mais próxima. Se o player`
- `scripts/enemies/dark_ball.gd`: entre `		return _pick_curse_ally_target()` e `	# Player vivo + perto + visível = alvo prioritário. Se player escondido no`
- `scripts/enemies/insect_enemy.gd`: entre `		return nearest` e `	# Tank_ally (claudio_druida, mini_arbusto decoy) tem PRIORIDADE INCONDICIONAL`
- `scripts/enemies/rose_monster.gd`: entre `		return nearest` e `	# Rose_monster prioriza PLAYER (Duskrose foca player, minions seguem mesma`

- [ ] **Step 6: Cache + teste + fumaça**

```bash
"$G" --headless --path . --import > /dev/null 2>&1 || true
"$G" --headless --path . -s "$PWD/_dev/tests/test_thorn_barricade.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```
Expected: 7 `PASS`; `OK sem erros`.

- [ ] **Step 7: Commit**

```bash
git add scripts/systems/structure_taunt.gd* scripts/world/thorn_barricade.gd* scenes/world/structures/thorn_barricade.tscn scripts/enemies/monkey_enemy.gd scripts/enemies/mage_enemy.gd scripts/enemies/stone_cube_enemy.gd scripts/enemies/dark_ball.gd scripts/enemies/insect_enemy.gd scripts/enemies/rose_monster.gd _dev/tests/test_thorn_barricade.gd
git commit -m "feat(estruturas): Barricada de Espinhos + StructureTaunt nos inimigos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Anel de área + Fonte de Cura

**Files:**
- Create: `scripts/world/structure_area_ring.gd`, `scripts/world/healing_fountain.gd`, `scenes/world/structures/healing_fountain.tscn`
- Test: `_dev/tests/test_healing_fountain.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_healing_fountain.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_healable(world: Node, group: String, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar healed: float = 0.0\nvar is_dead: bool = false\nfunc heal(a: float, _by_ally: bool = false) -> void:\n\thealed += a\n"
	s.reload()
	var n := Node2D.new()
	n.set_script(s)
	n.add_to_group(group)
	world.add_child(n)
	n.global_position = pos
	return n

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := Node.new()
	var wms := GDScript.new()
	wms.source_code = "extends Node\nvar wave_active: bool = true\n"
	wms.reload()
	wm.set_script(wms)
	wm.add_to_group("wave_manager")
	root.add_child(wm)
	await process_frame
	var fountain: Node2D = load("res://scenes/world/structures/healing_fountain.tscn").instantiate()
	world.add_child(fountain)
	fountain.global_position = Vector2.ZERO
	var player := make_healable(world, "player", Vector2(40, 0))
	var pet := make_healable(world, "ally", Vector2(-30, 0))
	var far_pet := make_healable(world, "ally", Vector2(300, 0))
	await process_frame
	fountain._structure_process(1.0)
	check(is_equal_approx(player.healed, 2.0), "player dentro cura 2/s")
	check(is_equal_approx(pet.healed, 4.0), "pet dentro cura 4/s")
	check(is_equal_approx(far_pet.healed, 0.0), "fora da area nao cura")
	wm.wave_active = false
	fountain._structure_process(1.0)
	check(is_equal_approx(player.healed, 2.0), "fora da wave nao cura")
	check(fountain.get_node_or_null("AreaRing") != null, "tem anel de area")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_healing_fountain.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error|Cannot"`
Expected: falha ao carregar `healing_fountain.tscn`.

- [ ] **Step 3: Anel de área**

`scripts/world/structure_area_ring.gd`:
```gdscript
extends Node2D

# Círculo discreto no chão mostrando a área de efeito de uma estrutura
# (Estandarte, Fonte). Desenha atrás do sprite do pai (show_behind_parent).
# Some junto com o escombro (o pai chama set_active).

@export var radius: float = 70.0
@export var color: Color = Color(1, 1, 1, 0.35)


func _ready() -> void:
	show_behind_parent = true
	queue_redraw()


func set_active(active: bool) -> void:
	visible = active


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, color.a * 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, color, 1.5)
```

- [ ] **Step 4: Fonte**

`scripts/world/healing_fountain.gd`:
```gdscript
extends Structure

# Fonte de Cura: poça de `heal_radius`. Só durante a wave (senão o player
# encheria a vida parado entre waves): cura o player e aliados com heal()
# (ex: Claudio Druida) que estejam dentro, a cada HEAL_TICK.

@export var heal_radius: float = 70.0
@export var player_heal_per_second: float = 2.0
@export var ally_heal_per_second: float = 4.0

const HEAL_TICK: float = 1.0

@onready var area_ring: Node2D = $AreaRing

var _tick: float = 0.0


func _structure_process(delta: float) -> void:
	if not _wave_active():
		_tick = 0.0
		return
	_tick += delta
	while _tick >= HEAL_TICK:
		_tick -= HEAL_TICK
		_heal_inside()


func _heal_inside() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p != null and not ("is_dead" in p and bool(p.is_dead)) and _inside(p) and p.has_method("heal"):
		p.heal(player_heal_per_second * HEAL_TICK)
	for a in get_tree().get_nodes_in_group("ally"):
		if a == self or not (a is Node2D) or a.is_in_group("structure") or not a.has_method("heal"):
			continue
		if _inside(a):
			a.heal(ally_heal_per_second * HEAL_TICK)


func _inside(n: Node2D) -> bool:
	return n.global_position.distance_to(global_position) <= heal_radius


func _wave_active() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	return wm != null and bool(wm.get("wave_active"))


func _on_destroyed() -> void:
	area_ring.set_active(false)


func _on_revived() -> void:
	area_ring.set_active(true)
```

`scenes/world/structures/healing_fountain.tscn`: igual ao `lightning_obelisk.tscn` (Task 6) trocando:
```
[ext_resource type="Script" path="res://scripts/world/healing_fountain.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/estruturas/fonte de cura.png" id="2_tex"]
[ext_resource type="Texture2D" path="res://assets/estruturas/fonte de cura quebrada.png" id="3_broken"]
[ext_resource type="Script" path="res://scripts/world/structure_area_ring.gd" id="9_ring"]
```
(4ª linha nova); nó raiz `[node name="HealingFountain" type="Node2D"]` com `max_hp = 200.0`; `BodyShape` `size = Vector2(26, 12)` em `position = Vector2(0, -8)` (só o pilar bloqueia — o player precisa poder entrar na poça); **remover** `FadeArea` (+ filho, `FadeShape`, `4_fade`); `HpBar` em `position = Vector2(-8, -62)`; e acrescentar como **primeiro filho** do nó raiz (antes de `Shadow`):
```
[node name="AreaRing" type="Node2D" parent="."]
script = ExtResource("9_ring")
radius = 70.0
color = Color(0.65, 0.86, 1, 0.45)
```

- [ ] **Step 5: Rodar teste + fumaça**

```bash
"$G" --headless --path . -s "$PWD/_dev/tests/test_healing_fountain.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```
Expected: 5 `PASS`; `OK sem erros`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/structure_area_ring.gd* scripts/world/healing_fountain.gd* scenes/world/structures/healing_fountain.tscn _dev/tests/test_healing_fountain.gd
git commit -m "feat(estruturas): Fonte de Cura + anel de area

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Estandarte de Guerra + buff no player

**Files:**
- Create: `scripts/world/war_banner.gd`, `scenes/world/structures/war_banner.tscn`
- Modify: `scripts/player/player.gd` (vars perto da linha 218 `arbusto_hide_atk_speed_bonus`; `_refresh_damage_multiplier` ~2109; soma `atk_mult` ~1074)
- Test: `_dev/tests/test_war_banner.gd`

- [ ] **Step 1: Escrever o teste**

`_dev/tests/test_war_banner.gd`:
```gdscript
extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var ps := GDScript.new()
	ps.source_code = "extends Node2D\nvar is_dead: bool = false\nvar atk: float = 0.0\nvar dmg: float = 0.0\nfunc set_war_banner_buff(a: float, d: float) -> void:\n\tatk = a\n\tdmg = d\n"
	ps.reload()
	var player := Node2D.new()
	player.set_script(ps)
	player.add_to_group("player")
	world.add_child(player)
	await process_frame
	var banner: Node2D = load("res://scenes/world/structures/war_banner.tscn").instantiate()
	world.add_child(banner)
	banner.global_position = Vector2.ZERO
	await process_frame
	player.global_position = Vector2(100, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.20) and is_equal_approx(player.dmg, 0.15), "dentro da aura: +20% atk speed e +15% dano")
	player.global_position = Vector2(200, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.0) and is_equal_approx(player.dmg, 0.0), "fora da aura: sem buff")
	player.global_position = Vector2(50, 0)
	banner._structure_process(0.016)
	banner.take_damage(5000.0)
	check(is_equal_approx(player.atk, 0.0), "escombro tira o buff")
	quit(1 if failures > 0 else 0)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `"$G" --headless --path . -s "$PWD/_dev/tests/test_war_banner.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error|Cannot"`
Expected: falha ao carregar `war_banner.tscn`.

- [ ] **Step 3: Player recebe o buff**

Em `scripts/player/player.gd`, logo depois da linha `var arbusto_hide_atk_speed_bonus: float = 0.0`, acrescentar:
```gdscript
# Estandarte de Guerra (estrutura): bônus enquanto o player está na aura.
# O de dano entra no arrow_damage_multiplier, então vale pra flechas, skills e pets.
var war_banner_atk_speed_bonus: float = 0.0
var war_banner_damage_bonus: float = 0.0
```
Trocar `_refresh_damage_multiplier`:
```gdscript
func _refresh_damage_multiplier() -> void:
	arrow_damage_multiplier = _damage_base * _sanguinario_factor()
```
por:
```gdscript
func _refresh_damage_multiplier() -> void:
	arrow_damage_multiplier = _damage_base * _sanguinario_factor() * (1.0 + war_banner_damage_bonus)


# Chamado pelo Estandarte de Guerra ao entrar/sair da aura (0, 0 = sem buff).
func set_war_banner_buff(atk_speed_bonus: float, damage_bonus: float) -> void:
	war_banner_atk_speed_bonus = atk_speed_bonus
	if not is_equal_approx(war_banner_damage_bonus, damage_bonus):
		war_banner_damage_bonus = damage_bonus
		_refresh_damage_multiplier()
```
E na soma de velocidade de ataque, trocar:
```gdscript
	var atk_mult: float = attack_speed_multiplier + _capivara_atk_speed_buff_amount + _esquivando_atk_buff() + arbusto_hide_atk_speed_bonus + _mare_atk_buff() + _adrenalina_atk_buff()
```
por:
```gdscript
	var atk_mult: float = attack_speed_multiplier + _capivara_atk_speed_buff_amount + _esquivando_atk_buff() + arbusto_hide_atk_speed_bonus + _mare_atk_buff() + _adrenalina_atk_buff() + war_banner_atk_speed_bonus
```

- [ ] **Step 4: Estandarte**

`scripts/world/war_banner.gd`:
```gdscript
extends Structure

# Estandarte de Guerra: aura de `aura_radius`. Com o player dentro, ele ganha
# +velocidade de ataque e +dano (o dano entra no multiplicador do player, então
# vale também pras skills e pets). Só existe 1 por run (loja: 1 de cada tipo).

@export var aura_radius: float = 140.0
@export var attack_speed_bonus: float = 0.20
@export var damage_bonus: float = 0.15

@onready var area_ring: Node2D = $AreaRing

var _buffing: bool = false


func _structure_process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var inside: bool = p != null and not ("is_dead" in p and bool(p.is_dead)) \
		and p.global_position.distance_to(global_position) <= aura_radius
	_set_buff(inside)


func _set_buff(on: bool) -> void:
	if on == _buffing:
		return
	_buffing = on
	var p: Node = get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p != null and is_instance_valid(p) and p.has_method("set_war_banner_buff"):
		p.set_war_banner_buff(attack_speed_bonus if on else 0.0, damage_bonus if on else 0.0)


func _on_destroyed() -> void:
	_set_buff(false)
	area_ring.set_active(false)


func _on_revived() -> void:
	area_ring.set_active(true)


func _exit_tree() -> void:
	# Wave 14 (Duskrose) libera as estruturas; não deixar o buff preso no player.
	_set_buff(false)
```

`scenes/world/structures/war_banner.tscn`: igual ao `lightning_obelisk.tscn` (Task 6) trocando:
```
[ext_resource type="Script" path="res://scripts/world/war_banner.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/estruturas/estandarte de guerra.png" id="2_tex"]
[ext_resource type="Texture2D" path="res://assets/estruturas/estandarte de guerra quebrado.png" id="3_broken"]
[ext_resource type="Script" path="res://scripts/world/structure_area_ring.gd" id="9_ring"]
```
nó raiz `[node name="WarBanner" type="Node2D"]` com `max_hp = 200.0`; `BodyShape` `size = Vector2(18, 10)` em `position = Vector2(0, -5)`; `Shadow` `scale = Vector2(0.8, 1.2)`; mantém `FadeArea` (é alto); e como primeiro filho do nó raiz:
```
[node name="AreaRing" type="Node2D" parent="."]
script = ExtResource("9_ring")
radius = 140.0
color = Color(0.9, 0.76, 0.35, 0.4)
```

- [ ] **Step 5: Rodar teste + fumaça**

```bash
"$G" --headless --path . -s "$PWD/_dev/tests/test_war_banner.gd" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```
Expected: 3 `PASS`; `OK sem erros`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/war_banner.gd* scenes/world/structures/war_banner.tscn scripts/player/player.gd _dev/tests/test_war_banner.gd
git commit -m "feat(estruturas): Estandarte de Guerra (+20% atk speed, +15% dano na aura)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 11: Loja sorteia do catálogo (1 de cada tipo)

**Files:**
- Modify: `scripts/ui/wave_shop.gd` (`_roll_estrutura_slots`, trecho a partir de `var surcharge`)
- Test: `_dev/tests/test_structure_catalog.gd` já cobre o sorteio; aqui a checagem é de fumaça + manual.

- [ ] **Step 1: Trocar o sorteio**

Em `_roll_estrutura_slots`, trocar o bloco:
```gdscript
	var surcharge: int = STRUCTURE_SURCHARGE_PER_OWNED * _total_structures_bought()
	estrutura_slots.append({
		"id": "arrow_tower",
		"name": "SHOP_TOWER_NAME",
		"desc": "SHOP_TOWER_DESC",
		"price": TOWER_PRICE + surcharge,
		"available": true,
		"scene": "res://scenes/world/structures/arrow_tower.tscn",
	})
	estrutura_slots.append({"id": "soon", "name": "SHOP_COMING_SOON", "desc": "—", "price": 0, "available": false})
```
por:
```gdscript
	var surcharge: int = STRUCTURE_SURCHARGE_PER_OWNED * _total_structures_bought()
	# 2 vagas sorteadas do catálogo, sem repetir e sem os tipos que o player já tem
	# (máximo 1 de cada estrutura, mesmo virada escombro).
	var wm_s := get_tree().get_first_node_in_group("wave_manager")
	var owned: Array = wm_s.owned_structures if wm_s != null and "owned_structures" in wm_s else []
	var pool: Array[Dictionary] = StructureCatalog.roll_available(owned)
	for i in 2:
		if i >= pool.size():
			estrutura_slots.append({"id": "locked", "name": "SHOP_STRUCTURES_ALL_OWNED", "desc": "", "price": 0, "available": false})
			continue
		var e: Dictionary = pool[i]
		estrutura_slots.append({
			"id": e["id"],
			"name": e["name"],
			"desc": e["desc"],
			"price": int(e["base_price"]) + surcharge,
			"available": true,
			"scene": e["scene"],
		})
```
E a constante `const TOWER_PRICE: int = 7` (linha 15) deixa de ser usada — removê-la (o preço base mora no catálogo).

- [ ] **Step 2: Fumaça**

Run: `"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"`
Expected: `OK sem erros`.

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/wave_shop.gd
git commit -m "feat(loja): estruturas sorteadas do catalogo, 1 de cada tipo

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 12: Textos (i18n)

**Files:**
- Modify: `assets/i18n/translations.csv` (depois do bloco `SHOP_TOWER_DESC`, linha ~346-350; e depois de `DMG_PANEL_TOWER`, linha 178)

- [ ] **Step 1: Keys da loja** — inserir depois da última linha do `SHOP_TOWER_DESC` (a que termina em `proches. 80% dégâts."`):
```
SHOP_STRUCT_LIGHTNING_OBELISK_NAME,Obelisco de Raio,Lightning Obelisk,Obelisco de Rayo,Obélisque de Foudre
SHOP_STRUCT_LIGHTNING_OBELISK_DESC,"Raio a cada 4s
que salta 2 vezes.","Lightning every 4s
that jumps twice.","Rayo cada 4s
que salta 2 veces.","Éclair toutes les 4s
qui rebondit 2 fois."
SHOP_STRUCT_THORN_BARRICADE_NAME,Barricada de Espinhos,Thorn Barricade,Barricada de Espinas,Barricade d'Épines
SHOP_STRUCT_THORN_BARRICADE_DESC,"Atrai inimigos.
Espinhos ferem.","Draws enemies in.
Thorns hurt.","Atrae enemigos.
Las espinas hieren.","Attire les ennemis.
Les épines blessent."
SHOP_STRUCT_WAR_BANNER_NAME,Estandarte de Guerra,War Banner,Estandarte de Guerra,Étendard de Guerre
SHOP_STRUCT_WAR_BANNER_DESC,"Na aura: +20% vel.
ataque, +15% dano.","In aura: +20% atk
speed, +15% dmg.","En el aura: +20% vel.
ataque, +15% daño.","Dans l'aura : +20% vit.
d'attaque, +15% dégâts."
SHOP_STRUCT_FROST_TOWER_NAME,Torre Glacial,Frost Tower,Torre Glacial,Tour Glaciale
SHOP_STRUCT_FROST_TOWER_DESC,"Desacelera e
congela inimigos.","Slows and
freezes enemies.","Ralentiza y
congela enemigos.","Ralentit et
gèle les ennemis."
SHOP_STRUCT_HEALING_FOUNTAIN_NAME,Fonte de Cura,Healing Fountain,Fuente de Curación,Fontaine de Soin
SHOP_STRUCT_HEALING_FOUNTAIN_DESC,"Cura 2 de vida/s
em quem está dentro.","Heals 2 HP/s
while inside.","Cura 2 de vida/s
a quien esté dentro.","Soigne 2 PV/s
à l'intérieur."
SHOP_STRUCTURES_ALL_OWNED,Você já tem todas,You own them all,Ya las tienes todas,Vous les avez toutes
```

- [ ] **Step 2: Keys do painel de dano** — inserir depois de `DMG_PANEL_TOWER,...`:
```
DMG_PANEL_LIGHTNING_OBELISK,Obelisco de Raio,Lightning Obelisk,Obelisco de Rayo,Obélisque de Foudre
DMG_PANEL_FROST_TOWER,Torre Glacial,Frost Tower,Torre Glacial,Tour Glaciale
DMG_PANEL_THORN_BARRICADE,Barricada de Espinhos,Thorn Barricade,Barricada de Espinas,Barricade d'Épines
```

- [ ] **Step 3: Reimportar (recompila `.translation`) + fumaça**

```bash
"$G" --headless --path . --import > /dev/null 2>&1 || true
"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"
```

- [ ] **Step 4: Commit**

```bash
git add assets/i18n/translations.csv
git commit -m "i18n(estruturas): nomes, descricoes e painel de dano das 5 estruturas

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 13: Painel de dano (TAB) + painel de dev

**Files:**
- Modify: `scripts/ui/damage_panel.gd` (mapa de fontes, ~linha 46)
- Modify: `scripts/ui/dev_panel.gd` (linha 75 e `_spawn_tower_at_player` ~300)

- [ ] **Step 1: Fontes de dano** — em `damage_panel.gd`, logo depois de `	"arrow_tower": "DMG_PANEL_TOWER",`:
```gdscript
	"lightning_obelisk": "DMG_PANEL_LIGHTNING_OBELISK",
	"frost_tower": "DMG_PANEL_FROST_TOWER",
	"thorn_barricade": "DMG_PANEL_THORN_BARRICADE",
```

- [ ] **Step 2: Botões de spawn no dev** — em `dev_panel.gd`, depois da linha
`	$Content/Scroll/VBox/EstruturasSection/EstruturasContent/SpawnTowerBtn.pressed.connect(_spawn_tower_at_player)` acrescentar:
```gdscript
	_add_structure_spawn_buttons()
```
Trocar a função `_spawn_tower_at_player` inteira por:
```gdscript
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
```

- [ ] **Step 3: Fumaça**

Run: `"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || echo "OK sem erros"`

- [ ] **Step 4: Commit**

```bash
git add scripts/ui/damage_panel.gd scripts/ui/dev_panel.gd
git commit -m "feat(estruturas): fontes no painel de dano + botoes de spawn no dev

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 14: Verificação integrada

- [ ] **Step 1: Todos os testes de uma vez**

```bash
for t in _dev/tests/test_*.gd; do echo "== $t"; "$G" --headless --path . -s "$PWD/$t" 2>&1 | grep -E "PASS|FAIL|SCRIPT ERROR|Parse Error"; done | grep -c FAIL
```
Expected: `0`.

- [ ] **Step 2: Toda cena do catálogo carrega**

Acrescentar ao fim de `_initialize()` em `_dev/tests/test_structure_catalog.gd` (antes do `quit`):
```gdscript
	for e in StructureCatalog.ENTRIES:
		check(ResourceLoader.exists(String(e["scene"])), "cena existe: " + String(e["id"]))
```
Rodar o teste: 12 `PASS`.

- [ ] **Step 3: Visual no jogo** — gravar a partida com as 5 estruturas spawnadas perto do player e conferir sprite, sombra, anel de área e escombro:
```bash
O="$TEMP/estruturas-check"; mkdir -p "$O"
"$G" --path . res://scenes/main.tscn --write-movie "$O/f.png" --fixed-fps 10 --quit-after 30 > /dev/null 2>&1
```
(Para ver as estruturas na gravação, rodar com o Rafa pelo painel de dev → "Spawn …", ou pedir que ele teste no editor.)

- [ ] **Step 4: Teste manual com o Rafa (no editor)** — dev panel: "Abrir Shop" várias vezes (2 estruturas diferentes por vez; nunca uma que ele já tem; card "Você já tem todas" quando tiver as 6) e "Spawn" de cada estrutura numa wave: obelisco solta raio, glacial deixa lento/congela, barricada puxa inimigos e espinhos ferem, fonte cura durante a wave, estandarte acelera os tiros dentro do anel; destruir cada uma (escombro) e esperar a reconstrução (15s).

---

### Task 15: Registrar ajustes de spec + memória

- [ ] **Step 1: Atualizar o spec** — em `docs/superpowers/specs/2026-12-01-estruturas-novas-design.md`:
  - 1.4: trocar o item dos chips por "Chips de estrutura: `_STRUCTURES_ROW` é código morto (nenhum chip de estrutura é desenhado) — nada a integrar."
  - Estandarte: "Dentro: player +20% velocidade de ataque e +15% de dano. O dano entra no multiplicador do player, que já vale pra flechas, skills e pets — então os pets ganham o bônus enquanto o player está na aura."
  - Fonte: "pets dentro curam 4/s" → "aliados com `heal()` dentro (hoje: Claudio Druida) curam 4/s".

- [ ] **Step 2: Commit**

```bash
git add docs/superpowers/specs/2026-12-01-estruturas-novas-design.md
git commit -m "docs(estruturas): registra ajustes de spec descobertos na implementacao

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 3: Memória** — criar `feature_estruturas_novas.md` no diretório de memória do projeto (base `Structure`, `StructureCatalog`, `StructureTaunt`, números, onde fica a arte e o gerador) e a linha no `MEMORY.md`.
