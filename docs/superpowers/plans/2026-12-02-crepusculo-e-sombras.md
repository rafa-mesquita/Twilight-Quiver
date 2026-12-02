# Crepúsculo + Sombras Projetadas Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On map 1, the world tints from late afternoon to dusk over the run. Props and structures cast projected shadows (cut from their own sprites) that turn and stretch, fade toward the tip, and nearly vanish inside lamp light. The lamps light up as it gets dark.

**Architecture:**
- Pure data (`DayCycleKeys`): the state for each wave, interpolated from the 3 keyframes.
- `ProjectedShadow` + shader: one shadow per prop.
- `DayCycle` node: created by the wave_manager. It owns the CanvasModulate, the shadows and the lamps, tweens between states at each wave start, and turns the effect off in the Duskrose arenas.

**Tech Stack:** Godot 4.6.2, GDScript, canvas_item shader.

**Spec:** `docs/superpowers/specs/2026-12-02-crepusculo-e-sombras-design.md`

## Global Constraints

- **Keyframes (verbatim from the spec):**

  | Wave | tint | skew | len | alpha | lamp |
  |---|---|---|---|---|---|
  | 1 | (1.00, 0.96, 0.92) | −0.55 | 0.42 | 0.34 | 0.35 |
  | 7 | (0.90, 0.76, 0.84) | +0.15 | 0.60 | 0.38 | 0.85 |
  | ≥14 | (0.64, 0.57, 0.84) | +0.70 | 0.85 | 0.42 | 1.40 |

  Linear interpolation between them.
- **Shadow shader:**
  - Full strength up to 40% of the length, `tip_alpha = 0.4` at the tip, `smoothstep(0.4, 1.05, t)`.
  - Light fade per lamp: `1 − smoothstep(16, 52, d)`, multiplied by `strength = lamp / 1.4`.
  - At most 16 lights.
- Each new wave transitions in 20 s. The shop changes nothing. Arenas 14/21: tint white and shadows hidden.
- Houses: length ×0.6. Mirrored props: skew × sign(det(global_transform)), so every shadow points the same way.
- No projected shadow on player, enemies or allies (groups `player`, `enemy`, `ally` without `structure`).
- HpBar, damage number and AreaRing must not darken.
- Repo `.gd` files are CRLF (use Edit; after a Write, `sed -i 's/\r\?$/\r/'`). Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push or version bump without an explicit ask.

## Review Focus

1. **Structure respawn/revive, wave-7 stash, placement ghost:** every new instance gets exactly 1 shadow, and the shadow follows the `broken` animation. Covered by a test in Task 2 (sync frame/animation) and Task 3 (`register` doesn't duplicate).
2. **Waves 14/21 (arena) and the following wave:** tint back to white and shadows hidden, then back to dusk. Covered by a test in Task 3.
3. **Mirrored prop (scale.x = −1):** shadow on the same side as the others. Covered by a test in Task 2.
4. **Run restart (new run → wave 1):** goes back to late afternoon without carrying the dusk over. Covered by a test in Task 3 (`reset_to_wave(1)`).
5. **No lamps / lights outside the tree:** no crash, strength 0. Covered by a test in Task 2.

---

### Task 1: DayCycleKeys (state per wave)

**Files:** Create `scripts/world/day_cycle_keys.gd`; Test `_dev/tests/test_day_cycle.gd`

**Interfaces — Produces:**
- `class_name DayCycleKeys extends RefCounted`
- `static func state_for_wave(wave: int) -> Dictionary` returns `{"tint": Color, "skew": float, "len": float, "alpha": float, "lamp": float}`. Waves ≤1 → key 1; between 1 and 7, and between 7 and 14, linear; ≥14 → key 14.
- `static func lerp_state(a: Dictionary, b: Dictionary, t: float) -> Dictionary`
- `static func neutral_state() -> Dictionary` returns tint white, alpha 0, lamp 0 (arena)

- [ ] **Step 1: Failing test** `test_day_cycle.gd`:
  - `state_for_wave(1)["skew"] == -0.55`
  - `state_for_wave(7)["len"] == 0.60`
  - `state_for_wave(14)` and `state_for_wave(30)` → `lamp == 1.40` and `tint == Color(0.64, 0.57, 0.84)`
  - `state_for_wave(4)["skew"] ≈ -0.20` (halfway between −0.55 and 0.15)
  - `lerp_state(k1, k7, 0.5)["alpha"] ≈ 0.36`
  - `neutral_state()["alpha"] == 0.0`
- [ ] **Step 2:** run → FAIL (parse error, class doesn't exist).
- [ ] **Step 3:** implement; run `--import` (new class_name).
- [ ] **Step 4:** run → PASS.
- [ ] **Step 5:** commit `feat(crepusculo): estados do dia por wave (DayCycleKeys)`.

### Task 2: ProjectedShadow + shader

**Files:**
- Create `shaders/projected_shadow.gdshader` and `scripts/world/projected_shadow.gd`
- Test `_dev/tests/test_projected_shadow.gd`

**Interfaces — Produces:**
- `class_name ProjectedShadow extends Node2D`
- `static func attach_to(prop: Node2D, length_mult: float = 1.0) -> ProjectedShadow`
  - creates a child at index 0 with `show_behind_parent = true`, holding a black copy of each **direct** Sprite2D/AnimatedSprite2D child of the prop
  - returns `null` if the prop has no sprite
  - idempotent: if one already exists, returns it
- `func apply(state: Dictionary, lights: PackedVector2Array) -> void`
  - `scale.y = state.len × length_mult`
  - `skew = state.skew × sign(det(prop.global_transform))`
  - `modulate.a = state.alpha`
  - shader params: `lights`, `light_count`, `strength = clamp(state.lamp / 1.4, 0, 1)`, `base_pos = global_position`, `max_len = height × len × length_mult / cos(|skew|)`
- Every frame, `_process` copies `animation`, `frame` and `flip_h` from each source AnimatedSprite2D, and `flip_h` from Sprite2D.
- Uniforms: `lights[16]`, `light_count`, `inner = 16`, `outer = 52`, `strength`, `base_pos`, `max_len`, `tip_alpha = 0.4`. The body is the one from the approved spike (scratchpad `spike_sombra_ponta.gd`).

- [ ] **Step 1: Failing test** (prop stub = `Node2D` with a `Sprite2D` child using a 10×40 ImageTexture and `offset (−5, −40)`):
  - `attach_to` returns non-null, and calling it twice gives the same instance (1 child shadow)
  - after `apply(state_for_wave(1), [])`, `shadow.skew == -0.55`, `shadow.scale.y ≈ 0.42` and `modulate.a ≈ 0.34`
  - mirrored prop (`scale.x = -1`): `shadow.skew == +0.55`, so the effective direction is the same
  - prop with no sprite → `attach_to` returns `null`
  - `apply` with empty `lights` doesn't error, and `light_count == 0`
  - AnimatedSprite2D source: change `frame` to 2 → after `_process(0)` the copy has `frame == 2`
- [ ] **Step 2:** FAIL. **Step 3:** implement. **Step 4:** PASS. **Step 5:** commit `feat(crepusculo): sombra projetada a partir do sprite (shader forte na base, some na ponta e na luz)`.

### Task 3: DayCycle (world, lamps, waves, arena)

**Files:**
- Create `scripts/world/day_cycle.gd`
- Modify `scripts/systems/wave_manager.gd`:
  - `_ready`: create it as a child of `get_tree().current_scene`
  - `_start_next_wave` after `wave_number += 1`: `on_wave_started`
- Modify `scripts/world/structure.gd` `_ready`: `DayCycle.register_structure(self)`
- Test `_dev/tests/test_day_cycle_node.gd`

**Interfaces — Produces:**
- `class_name DayCycle extends Node` (group `"day_cycle"`)
- `const TRANSITION_TIME := 20.0`
- `func setup(world: Node) -> void`:
  - creates a `CanvasModulate`
  - attaches shadows to the direct children of `world` (and of `CercaBorda`), skipping groups player/enemy/ally/structure; `casa.tscn` → `length_mult 0.6`
  - collects the `PointLight2D` named `LampLight`
  - applies `state_for_wave(1)` instantly
- `func on_wave_started(wave: int, arena: bool) -> void`: tween from the current state to the target (arena → `neutral_state()`) over `TRANSITION_TIME`
- `func reset_to_wave(wave: int) -> void`: instant
- `static func register_structure(s: Node2D) -> void`: if a DayCycle is in the tree, attaches a shadow (idempotent) and applies the current state
- `var current_state: Dictionary`
- `_process` applies to the CanvasModulate, the shadows (`apply`), and the lamps (`energy = lamp`) **only while** a tween is running, or one frame after a change
- Arena: the shadows go hidden (`visible = false`) and come back on the next non-arena wave

- [ ] **Step 1: Failing test** (world with a stub prop that has a Sprite2D + a stub "poste" with a PointLight2D named `LampLight`):
  - after `setup`, the prop has a `ProjectedShadow` and the CanvasModulate has `color == key1.tint`
  - `reset_to_wave(14)` → `lamp.energy == 1.4`
  - `on_wave_started(14, true)` + `_process(TRANSITION_TIME + 0.1)` → CanvasModulate white and shadow `visible == false`
  - `on_wave_started(15, false)` + same `_process` → shadow `visible == true` and tint `== key14.tint`
  - `reset_to_wave(1)` → tint `== key1.tint`
  - `register_structure` twice on the same node → 1 shadow
- [ ] **Step 2:** FAIL. **Step 3:** implement. Use a manual timer in `_process`, not a `Tween`, so the test can advance it with `_process(delta)`. **Step 4:** PASS. Smoke `main.tscn` with no SCRIPT ERROR. **Step 5:** commit `feat(crepusculo): DayCycle escurece o mapa 1 ao longo da run, liga postes e sombras`.

### Task 4: Legibility + dev buttons

**Files:**
- Modify `scenes/ui/hp_bar.tscn`, `scenes/effects/damage_number.tscn`, `scripts/world/structure_area_ring.gd`: `CanvasItemMaterial` with `light_mode = LIGHT_MODE_UNSHADED`, so they don't take the tint
- Modify `scripts/ui/dev_panel.gd` `_build_estruturas_section`: buttons "Dia: tarde" / "Dia: pôr do sol" / "Dia: crepúsculo" → `day_cycle.reset_to_wave(1 / 7 / 14)`

- [ ] **Step 1:** check visually (render with `--write-movie`) that unshaded ignores the CanvasModulate. If it doesn't, ruling: move HpBar/numbers to a `z`-layer CanvasLayer of their own, and record it in the commit.
- [ ] **Step 2:** apply, render the 3 moments with the dev buttons (`reset_to_wave`), and compare against the spike (base-to-tip fade, lamps, every shadow pointing the same way).
- [ ] **Step 3:** full suite + smoke. Commit `feat(crepusculo): barras/numeros/aneis nao escurecem + botoes de dia no dev`.

### Task 5: Playtest

- [ ] Open the Godot editor on the project for Rafa to play (`Godot_v4.6.2-stable_win64.exe --editor --path <repo>`). No push or version bump; that waits for his OK.
