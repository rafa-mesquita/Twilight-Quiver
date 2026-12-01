# Níveis de Estrutura — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Each of the 6 structures gets 3 levels. Buying one you already own levels up the copy on the map. Structures show up in the shop on a per-run random schedule starting at waves 3–6, the wave 7 shop gives a free random structure, and the dev panel gets an "Estruturas" section for testing.

**Architecture:** The level lives in the instance. `Structure` gains `level` and `set_level(n)`, and each subclass returns its 3-row table from `_level_table()` and applies extras in `_apply_level(stats)`. The level is persisted in `wave_manager.owned_structures[i]["level"]` and re-applied on every respawn. The rules the shop uses are pure static functions in `StructureCatalog` and in the new `StructureSchedule`, so headless tests can cover them without the autoloads. `wave_shop` only consumes those functions.

**Tech Stack:** Godot 4.6.2, GDScript. Headless tests are `extends SceneTree` scripts in `_dev/tests/`.

**Spec:** `docs/superpowers/specs/2026-12-01-niveis-estruturas-design.md`

## Global Constraints

- Repo `.gd`/`.tscn` files are **CRLF UTF-8**. Edit with the Edit tool; a new file needs `sed -i 's/\r\?$/\r/' <file>` after Write.
- Godot: `G=/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe`.
  - Test: `"$G" --headless --path . -s "$PWD/_dev/tests/<file>.gd"`. Exit 0 means every line printed PASS. `-s` loads **no autoloads**, so tests touch only scenes and scripts that don't depend on them.
  - New `class_name`: run `"$G" --headless --path . --import` once to refresh the class cache. A crash on exit there is harmless.
  - Smoke: `"$G" --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|Parse Error"` must print nothing.
- Subclasses that override `_ready` call `super._ready()` first.
- **Level 2 = today's numbers** (spec). The `@export` values in the scenes get overwritten by the table; don't delete the exports.
- Price per target level, the same for every structure: **L1 = 7, L2 = 11, L3 = 25**. Remove `STRUCTURE_SURCHARGE_PER_OWNED`, `_total_structures_bought()` and `base_price`.
- Structure windows: **3–6**, then **10+4k to 12+4k** (k ≥ 0). Each window gets 1 shop picked at run start. Free structure in the shop **after wave 7** (`wave_number == 7` when it opens), entering at **level 2**.
- Player-visible text goes through `tr()` with keys in `assets/i18n/translations.csv` (columns `keys,pt_BR,en,es,fr`). The roman numerals "II"/"III" are a const, not translated. Dev panel text stays hardcoded in pt (the existing pattern).
- Pixel art: no uniform dark outline. Either no outline or a subtone of the piece's own color.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. **Don't push. Don't bump the version.**

## Review Focus

1. **Upgrade with the structure stashed** (wave 14, `instance == null`): the level is saved in the entry and the structure respawns in wave 15 at the new level. Test in Task 1 (`upgrade_entry` with a null instance).
2. **Upgrade on rubble:** it comes back rebuilt, with full HP at the new level, and its 15s respawn timer resets. Test in Task 1.
3. **Banner level-up with the player inside the aura:** the bonuses switch to the new values right away (no stale buff), and leaving the aura zeroes everything, move speed included. Test in Task 3.
4. **Reroll:** in a structure shop the offers are re-rolled with the same rules (no duplicates, at most 1 upgrade while something is unowned). In a shop without structures the cards stay locked. Test in Task 4 (`roll_offers`, 200 iterations).
5. **Arrow Tower L1→L2:** the right muzzle starts firing on upgrade, and at L1 a revive does not turn the right muzzle on. **Glacial L3 with a single enemy** fires 1 crystal without crashing. Tests in Task 2.

---

### Task 1: Level infrastructure (Structure + persistence)

**Files:**
- Modify: `scripts/world/structure.gd`, `scripts/world/structure_catalog.gd`, `scripts/systems/wave_manager.gd` (`register_structure` ~1364, `_check_structure_respawns` ~1375, `_respawn_owned_structures` ~1440)
- Test: `_dev/tests/test_structure_levels.gd` (new); update `_dev/tests/test_structure_catalog.gd:16` (asserts `base_price`, which is going away)

**Interfaces:**
- Produces in `Structure`:
  - `const MAX_LEVEL: int = 3`
  - `var level: int = 1` (can be set before `add_child`; `_ready` applies it)
  - `func set_level(n: int) -> void`: clamps to 1..3, applies `_level_table()[n-1]` (key `"max_hp"` → `max_hp`, then `_apply_level(stats)`), and fully heals (hp and bar). If `is_dead`, it calls `revive()`.
  - `func _level_table() -> Array` (default `[]` = no change)
  - `func _apply_level(_stats: Dictionary) -> void` (hook)
  - `func heal(amount: float) -> void`: no-op when dead, otherwise capped at `max_hp`, updates the bar
- Produces in `StructureCatalog` (static):
  - `const PRICE_BY_LEVEL: Array[int] = [7, 11, 25]`
  - `price_for_level(level: int) -> int`
  - `levels_by_id(owned_structures: Array) -> Dictionary` (`{id: level}`; an entry without `"level"` counts as 1)
  - `upgrade_entry(owned_structures: Array, id: String) -> Dictionary`: bumps the entry's `"level"` (at most 3), resets `"dead_for"` to 0.0 and returns the entry. Returns `{}` when the structure isn't owned or is already at L3. It does not touch the instance.
  - Remove `"base_price"` from `ENTRIES`.
- Produces in `wave_manager`:
  - `register_structure(scene_path, pos, instance = null, level: int = 1)`, which saves `"level"`
  - `func upgrade_structure(id: String) -> bool`: calls `upgrade_entry`, then `instance.set_level(level)` if the instance is valid and inside the tree
  - `func structure_levels() -> Dictionary`, which wraps `levels_by_id(owned_structures)`
  - Both respawn paths that **instantiate** a new copy set `inst.level = int(entry.get("level", 1))` **before** `world.add_child(inst)`.

- [ ] **Step 1: Write the failing test** `test_structure_levels.gd`. Same `check()` pattern as `test_war_banner.gd`, with a `world` node in group "world". Instantiate `res://scenes/world/structures/lightning_obelisk.tscn`.
  - Fresh instance: `check(obelisk.level == 1, ...)`.
  - `take_damage(99999)` → `is_dead`. Then `set_level(2)`: `check(not obelisk.is_dead and obelisk.level == 2 and is_equal_approx(obelisk.hp, obelisk.max_hp), "upgrade no escombro reconstrói cheio")`.
  - `set_level(7)` → `level == 3`. `set_level(0)` → `level == 1`.
  - `heal`: with hp at 10, `heal(5)` gives `hp == 15`, and `heal(99999)` caps at `max_hp`. On rubble, `heal(5)` leaves `hp == 0`.
  - Catalog, with `owned = [{"scene_path": <obelisk scene>, "position": Vector2.ZERO, "instance": null, "dead_for": 9.0}]`:
    - `levels_by_id(owned) == {"lightning_obelisk": 1}`
    - `upgrade_entry(owned, "lightning_obelisk")["level"] == 2` and `owned[0]["dead_for"] == 0.0`
    - two more calls → the second returns `{}` and the level stays 3
    - `upgrade_entry(owned, "war_banner").is_empty()`
  - `price_for_level(1) == 7`, `(2) == 11`, `(3) == 25`.
- [ ] **Step 2: Run it and watch it fail** (`set_level` doesn't exist yet → SCRIPT ERROR / FAIL).
- [ ] **Step 3: Implement** the Interfaces above. In `Structure._ready`, apply the table for `level` **before** `hp = max_hp`. In `test_structure_catalog.gd`, swap the `base_price` assertion for `price_for_level(1) == 7`.
- [ ] **Step 4: Run** `test_structure_levels.gd` plus the 8 existing tests in `_dev/tests/` → all PASS.
- [ ] **Step 5: Commit** `feat(estruturas): nível 1-3 na base Structure + persistência no wave_manager`

### Task 2: Level tables for the attacking structures (Arrow Tower, Obelisk, Glacial)

**Files:**
- Modify: `scripts/world/arrow_tower.gd`, `scripts/world/lightning_obelisk.gd`, `scripts/world/frost_tower.gd`, `scripts/world/frost_crystal.gd` (no change to the crystal's logic; the tower sets the fields on spawn)
- Test: `_dev/tests/test_lightning_obelisk.gd`, `_dev/tests/test_frost_tower.gd` (extend); `_dev/tests/test_arrow_tower_levels.gd` (new)

**Interfaces:**
- Consumes: `_level_table()`, `_apply_level(stats)`, `set_level(n)` (Task 1)
- Tables (index 0 = L1). Values come from the spec; keys are the script's own field names:
  - **arrow_tower:**
    - `max_hp` 200/300/400
    - `muzzle_cooldown` 3.0/3.0/2.2
    - `damage_multiplier` 0.7/0.8/0.9
    - `detection_range` 180/180/220
    - `two_muzzles` false/true/true
    - At L1 only `MuzzleLeft` fires: `_start_timers` doesn't start `timer_right`, and `_apply_level` stops it when `two_muzzles` is false and starts it when it becomes true.
  - **lightning_obelisk:**
    - `max_hp` 180/250/320
    - `bolt_interval` 5/4/3
    - `bolt_damage` 14/20/26
    - `chain_jumps` 1/2/3
  - **frost_tower** (new fields on the tower, passed to the crystal):
    - `max_hp` 220/300/380
    - `shot_interval` 3.0/2.5/2.0
    - `crystal_damage` 7/10/14
    - `crystal_slow_factor` 0.7/0.6/0.5 (30/40/50% slow)
    - `crystal_freeze_hits` 4/3/3
    - `crystal_freeze_duration` 1.0/1.5/2.0
    - `targets` 1/1/2
    - Each shot sets `damage`, `slow_factor`, `freeze_hits` and `freeze_duration` on the crystal before `add_child`.
    - With `targets == 2`, the second target is `_nearest_enemy(global_position, detection_range, [first])`. If it's null, fire only 1 crystal.

- [ ] **Step 1: Write the failing tests.**
  - Obelisk: after `set_level(1)`, `bolt_interval == 5.0 and bolt_damage == 14.0 and chain_jumps == 1 and max_hp == 180.0`; L3 → `3.0/26.0/3/320.0`.
  - Frost:
    - at L1, `shot_interval == 3.0`, `crystal_freeze_hits == 4`, `max_hp == 220.0`
    - at L3 with **1 enemy** (a stub `Node2D` in group "enemy" with `speed`, `take_damage`) and `_cd = 0`, one `_structure_process(0.016)` → exactly 1 `FrostCrystal`-script node in the world, with no error
    - with **2 enemies** → 2 crystals, with different `target` values and `damage == 14.0`
  - Arrow (`test_arrow_tower_levels.gd`, scene `res://scenes/world/structures/arrow_tower.tscn`):
    - fresh instance (L1): `timer_right.is_stopped()` and `timer_left` not stopped
    - `set_level(2)` → `not timer_right.is_stopped()` and `max_hp == 300.0`
    - back to L1 → `take_damage(99999)` then `revive()` → `timer_right.is_stopped()`
    - L3 → `detection_range == 220.0` and `muzzle_cooldown == 2.2`
- [ ] **Step 2: Run them and watch them fail.**
- [ ] **Step 3: Implement** `_level_table()` and `_apply_level()` in the 3 scripts, plus the 2-target shot.
- [ ] **Step 4: Run** the 3 tests and the old structure tests → PASS.
- [ ] **Step 5: Commit** `feat(estruturas): tabelas de nível — torre de flechas, obelisco, glacial`

### Task 3: Level tables for the support structures (Barricade, Banner, Fountain)

**Files:**
- Modify: `scripts/world/thorn_barricade.gd`, `scripts/world/war_banner.gd`, `scripts/world/healing_fountain.gd`, `scripts/world/structure_area_ring.gd` (radius change), `scripts/player/player.gd` (`set_war_banner_buff` ~2118; move speed sum ~849)
- Test: `_dev/tests/test_thorn_barricade.gd`, `_dev/tests/test_war_banner.gd`, `_dev/tests/test_healing_fountain.gd` (extend)

**Interfaces:**
- Consumes: Task 1 hooks; `Structure.heal(amount)`
- Produces:
  - `player.set_war_banner_buff(atk_speed_bonus: float, damage_bonus: float, move_bonus: float = 0.0)` and `var war_banner_move_bonus: float`, added into the move-speed sum on line ~849
  - `StructureAreaRing.set_radius(r: float)`, which redraws
- Tables:
  - **thorn_barricade:**
    - `max_hp` 600/900/1300
    - `taunt_radius` 120/160/200
    - `thorn_dps` 5/8/12
    - `thorn_slow` false/false/true
    - At L3, every enemy the thorns hit gets a `SlowDebuff` with factor **0.75** for **1.0s**. Reuse the same pattern as `frost_crystal._apply_slow`: skip enemies with Freeze/Curse; if a `SlowDebuff` already exists, `refresh`.
  - **war_banner:**
    - `max_hp` 150/200/260
    - `aura_radius` 110/140/170
    - `attack_speed_bonus` 0.10/0.20/0.30
    - `damage_bonus` 0.08/0.15/0.22
    - `move_bonus` 0/0/0.15
    - `_apply_level` updates `area_ring` and, if `_buffing`, re-sends the buff with the new values. Every "off" sends `(0, 0, 0)`.
  - **healing_fountain:**
    - `max_hp` 150/200/260
    - `heal_radius` 55/70/85
    - `player_heal_per_second` 1/2/3
    - `ally_heal_per_second` 2/4/6
    - `structure_heal_per_second` 0/0/10
    - At L3, `_heal_inside` heals the **other** structures (group "structure", `not is_dead`, not `self`) inside the pool through `heal()`. The fountain does not heal itself (builder's call). `_apply_level` updates `area_ring`.

- [ ] **Step 1: Write the failing tests.**
  - Barricade:
    - L1 → `max_hp == 600.0 and taunt_radius == 120.0 and thorn_dps == 5.0`
    - L3 → a stub enemy inside the zone (with `speed = 100.0`) gets a `SlowDebuff` child after one 0.5s tick; at L2 it doesn't
  - Banner (the test's stub player gains `var move: float` and the 3-argument `set_war_banner_buff`):
    - L1 inside → `atk == 0.10 and dmg == 0.08 and move == 0.0`
    - with the player **still inside**, `set_level(3)` and **no** new `_structure_process` → `atk == 0.30 and dmg == 0.22 and move == 0.15`
    - player leaves → all three 0
  - Fountain:
    - L1 → `heal_radius == 55.0`
    - L3 with a damaged structure (`lightning_obelisk.tscn` at 40px, hp = 10) and a stub `wave_manager` with `wave_active = true` → after `_heal_inside()`, `obelisk.hp == 20.0`
    - fountain at hp 50 → stays at 50
- [ ] **Step 2: Run them and watch them fail.**
- [ ] **Step 3: Implement** the tables, the extras, `set_radius` and the player hook.
- [ ] **Step 4: Run** the 3 tests plus all of `_dev/tests` → PASS. Smoke `main.tscn` → no SCRIPT ERROR.
- [ ] **Step 5: Commit** `feat(estruturas): tabelas de nível — barricada, estandarte, fonte`

### Task 4: Calendar + shop with new and upgrade offers

**Files:**
- Create: `scripts/systems/structure_schedule.gd` (`class_name StructureSchedule extends RefCounted`)
- Modify: `scripts/world/structure_catalog.gd`, `scripts/systems/wave_manager.gd`, `scripts/ui/wave_shop.gd`:
  - `_roll_estrutura_slots` ~745
  - `_build_all_cards` ~1545
  - `_on_continue_pressed` ~2299
  - `_process_next_placement`
  - `_confirm_placement_at` ~2468
  - remove the surcharge (line 31) and `_total_structures_bought` (~2611)
- Modify: `_dev/ferramentas-estruturas/preview_loja.gd:33` (`base_price` → `price_for_level(1)`)
- Test: `_dev/tests/test_structure_schedule.gd` (new); `_dev/tests/test_structure_catalog.gd` (extend)

**Interfaces:**
- Produces in `StructureSchedule` (static):
  - `windows_up_to(max_wave: int) -> Array[Vector2i]`: `[(3,6), (10,12), (14,16), (18,20), …]` while `x <= max_wave`
  - `roll(max_wave: int, rng: RandomNumberGenerator) -> Array[int]`: one wave per window, ascending
- Produces in `StructureCatalog`:
  - `roll_offers(levels: Dictionary) -> Array[Dictionary]`: up to 2 offers `{"id", "level": target, "upgrade": bool}`.
    - new pool = catalog ids missing from `levels` (target 1); upgrade pool = `levels[id] < 3` (target level+1)
    - when the new pool isn't empty: offer A = a random new one; offer B = random from the remaining new ones + upgrades (so at most 1 upgrade)
    - otherwise: up to 2 distinct upgrades
    - the same id never appears twice
- Produces in `wave_manager`:
  - `var structure_shop_waves: Array[int]`, rolled in `_ready` with `StructureSchedule.roll(200, rng)` (randomized `rng`)
  - `is_structure_shop(wave: int) -> bool`
  - `next_structure_shop_after(wave: int) -> int` (-1 if none)
- Produces in `wave_shop`:
  - `var dev_force_structures: bool = false` (Task 6 uses it)
  - the structure slot becomes `{"id", "name", "desc", "price", "available": true, "scene", "level", "upgrade"}`
- Shop rules:
  - Gate:
    - wave 13 keeps `SHOP_BOSS_NO_STRUCTURES`
    - shops that aren't `is_structure_shop(wn)` (and not `dev_force_structures`) → locked card with `_build_lock_title(next - wn)`
    - with no future shop, use `SHOP_STRUCTURES_ALL_OWNED`
  - Fewer than 2 offers → the missing slot shows the locked card `SHOP_STRUCTURES_ALL_OWNED`.
  - Price: `price_for_level(target)`.
  - Upgrade title: `tr(name) + " " + ROMAN[target]` (`const ROMAN := ["", "", "II", "III"]`), only if the title font measures ≤ **282px** (`get_string_size` with the TitleLabel's font and size); otherwise just `tr(name)`.
  - `_build_card(..., int(slot.get("level", 1)), "estrutura")` picks the frame for the level.
  - On purchase: an `upgrade` slot doesn't enter `_placement_queue`. The new `_commit_estrutura_upgrade()` (`spend_gold(price)` + `wm.upgrade_structure(id)` + `_selected_estrut_idx = -1`) runs in both places that call `_commit_aliado_no_placement()`.
  - A new structure with placement: `_confirm_placement_at` passes `level` to `register_structure` and calls `chosen.set_level(level)` when the slot has `"level"`.

- [ ] **Step 1: Write the failing tests.**
  - Schedule:
    - `windows_up_to(20) == [Vector2i(3,6), Vector2i(10,12), Vector2i(14,16), Vector2i(18,20)]`
    - 200 seeded `roll(40, rng)` runs: each wave falls inside its window, the size equals the window count, 13 never shows up, and across the 200 runs every wave from 3 to 6 shows up at least once (it's random)
  - Catalog `roll_offers`, 200 iterations each:
    - `{}` → 2 new offers, distinct, level 1, `upgrade == false`
    - 5 owned at L1 + 1 missing → exactly 1 offer with `upgrade == false` and the other an upgrade to level 2
    - all 6 at L3 → `[]`
    - 5 at L3 + `frost_tower: 2` → 1 offer `{"id": "frost_tower", "level": 3, "upgrade": true}`
    - never 2 upgrades while something is missing
- [ ] **Step 2: Run them and watch them fail.**
- [ ] **Step 3: Implement** schedule, `roll_offers`, wave_manager, and the shop changes above. Run `--import` (new class_name).
- [ ] **Step 4: Run** all of `_dev/tests` → PASS. Smoke → no SCRIPT ERROR. Recording:
  - `preview_loja.gd` builds 3 pairs where 1 slot is an upgrade `{"level": 2, "upgrade": true}` and 1 is at L3
  - `"$G" --path . res://_dev/ferramentas-estruturas/preview_loja.tscn --write-movie <scratch>/loja.png --fixed-fps 10 --quit-after 70`
  - open the frames and confirm the title "… II"/"… III", the prices 11/25, and no overflow
- [ ] **Step 5: Commit** `feat(loja): calendário de estruturas por janela + vagas de melhoria + preço 7/11/25`

### Task 5: Free random structure in the wave 7 shop

**Files:**
- Modify:
  - `scripts/world/structure_catalog.gd`
  - `scripts/systems/wave_manager.gd`: `FREE_TOWER_*` ~145, `_open_shop` ~1333, the dev reset ~250
  - `scripts/ui/wave_shop.gd`: `pending_free_tower_scene` ~429, `_start_free_tower_placement` ~546, `_ready` ~472
- Test: `_dev/tests/test_structure_catalog.gd` (extend)

**Interfaces:**
- Produces:
  - `StructureCatalog.pick_free_gift(levels: Dictionary) -> Dictionary`:
    - `{"id", "upgrade": false}` picked at random among the unowned
    - if every one is owned: `{"id", "upgrade": true}` among those below L3
    - `{}` if everything is at L3
  - `wave_manager`: `const FREE_STRUCTURE_WAVE: int = 7` (the shop opened with `wave_number == 7`), `var _free_structure_delivered: bool`, replacing `FREE_TOWER_*` / `_free_tower_delivered` (the dev reset applies when `target_wave <= FREE_STRUCTURE_WAVE + 1`)
  - `wave_shop`: `var pending_free_structure: Dictionary = {}` replaces `pending_free_tower_scene`. In `_ready`:
    - `upgrade: true` → `wm.upgrade_structure(id)` straight away, no placement (only reachable in dev: in a normal run you have at most 1 structure by wave 7)
    - otherwise the free placement uses the slot `{"id", "name", "desc", "scene", "price": 0, "free": true, "available": true, "level": 2}`
    - the `_free_tower_in_progress` flow (rename it `_free_structure_in_progress`) stays the same

- [ ] **Step 1: Write the failing test.** 300 iterations:
  - `pick_free_gift({})` returns each of the 6 ids at least once, always with `upgrade == false`
  - `pick_free_gift({arrow_tower: 1})` never returns `arrow_tower`
  - all 6 owned with `war_banner: 2` and the rest at 3 → `{"id": "war_banner", "upgrade": true}`
  - all at 3 → `{}`
- [ ] **Step 2: Run it and watch it fail.**
- [ ] **Step 3: Implement.** `grep -rn "pending_free_tower_scene\|FREE_TOWER\|_free_tower" scripts` must come back empty at the end.
- [ ] **Step 4: Run** all of `_dev/tests` → PASS. Smoke → no SCRIPT ERROR.
- [ ] **Step 5: Commit** `feat(estruturas): estrutura grátis aleatória (nível 2) na loja da wave 7`

### Task 6: Dev panel — "Estruturas" section

**Files:**
- Modify: `scripts/ui/dev_panel.gd` (`_ready` ~75–119, `_open_shop_directly` ~224, `_add_structure_spawn_buttons` ~307, `_spawn_structure_at_player` ~323), `scenes/ui/dev_panel.tscn` (remove the `SpawnTowerBtn` node ~367; rename the `EstruturasHeader` text to "[+] Pets")

**Interfaces:**
- Consumes:
  - `wm.structure_levels()`, `wm.upgrade_structure(id)`, `wm.structure_shop_waves`, `wm.register_structure(..., level)`
  - `StructureCatalog.pick_free_gift`, `StructureCatalog.ENTRIES`
  - `shop.dev_force_structures`, `shop.pending_free_structure`
- Produces:
  - `_open_shop_directly(force_structures: bool = false, free_gift: Dictionary = {})`, which sets the fields on the shop before `add_child`
  - New section built in code right after `EstruturasSection`: header (a copy of `EstruturasHeader` via `duplicate(0)`, wired through `_setup_section(..., "Estruturas")`) + `VBoxContainer`. Contents, in order:
    1. Button "Loja c/ Estruturas" → `_open_shop_directly(true)`
    2. Button "Estrutura grátis (wave 7)" → `_open_shop_directly(false, StructureCatalog.pick_free_gift(wm.structure_levels()))`
    3. One button per catalog entry:
       - text "Spawn <tr(name)>" when unowned (spawns at L1 next to the player)
       - "<tr(name)> Nv N  (+1)" when owned below 3 (`upgrade_structure`)
       - "<tr(name)> Nv 3 (máx)" disabled
       - texts refresh after every press and whenever the section opens
    4. `Label` "Calendário: lojas c/ estrutura nas waves A, B, C, D, E… · grátis na 7" (the first 6 from `structure_shop_waves`)
  - `_add_structure_spawn_buttons` and the old `SpawnTowerBtn` go away (merged into item 3)

- [ ] **Step 1: Implement** (UI with no headless test; verified in the next step).
- [ ] **Step 2: Verify** by running the game with a temporary dev script, the same way as `preview_loja.gd`:
  - `GameState.dev_mode = true`, open the panel, press "Spawn Obelisco" then "+1" twice
  - check `wm.structure_levels()["lightning_obelisk"] == 3` and the button text "… Nv 3 (máx)"
  - press "Loja c/ Estruturas" at wave 1 → the shop has 2 unlocked structure slots
  - print the results and `--quit-after`. Smoke → no SCRIPT ERROR.
- [ ] **Step 3: Commit** `feat(dev): seção Estruturas — loja de teste, spawn/+1 nível, calendário, grátis da wave 7`

### Task 7: Card art per level (pips)

**Files:**
- Create: `_dev/ferramentas-estruturas/cartas_niveis.gd` (`extends SceneTree`)
- Modify: `_dev/ferramentas-estruturas/exportar_cartas.gd` (export **all** frames side by side), `assets/Hud/shop/estrutura/{lightning_obelisk,thorn_barricade,war_banner,frost_tower,healing_fountain}.png` + `.aseprite`

**Interfaces:**
- Consumes:
  - `read_ase()` in `propagar_edicao.gd` (reads Rafa's `.aseprite`, layers Fundo/Ícone)
  - `aseprite_writer.gd`: `write(path, w, h, layers, frames, tags, frame_ms)`
  - `wave_shop._make_card_atlas` (already picks frame `level-1` from a horizontal strip of 65x17 frames)
- Produces:
  - each card becomes a **195x17** strip (3 frames of 65x17) with 1/2/3 pips
  - each `.aseprite` gets 3 frames, its original layers, and a new **"Nível"** layer holding just the pips, so Rafa can retouch them
- Pip design:
  - Copy the **shape and position** of the pips on the status cards. Find them by diffing pixels between the level columns of `assets/Hud/shop/status/HP - atck speed - Move speed - Atck Dmg.png` (frames 65x17).
  - Color = the card's title color in `ESTRUTURA_TITLE_COLORS` (wave_shop), which already matches each card. No dark outline.
  - The Arrow Tower uses the placeholder card (single frame); `_make_card_atlas` clamps it to frame 0, so it stays as is.

- [ ] **Step 1: Write the tool.** It reads each `.aseprite`, writes the 3-frame `.aseprite` with the "Nível" layer, and exports the PNG strip. It prints `<id>: 195x17, 3 frames` for each card.
- [ ] **Step 2: Run** `"$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/cartas_niveis.gd"` → 5 lines `195x17, 3 frames`. Then `--import`.
- [ ] **Step 3: Update `exportar_cartas.gd`** to flatten every frame side by side, and run it → the same 5 PNGs, byte-identical to step 2 (`git diff --stat` shows no PNG change after it runs).
- [ ] **Step 4: Verify visually:** record `preview_loja` (Task 4) and open the frames. L1/L2/L3 show 1/2/3 pips with the art unchanged.
- [ ] **Step 5: Commit** `art(loja): cartas de estrutura com 3 níveis (marquinhas)`

### Final check

- [ ] All of `_dev/tests/*.gd` → PASS; smoke `main.tscn` → no SCRIPT ERROR.
- [ ] `grep -rn "base_price\|STRUCTURE_SURCHARGE\|_total_structures_bought\|FREE_TOWER" scripts _dev` → empty.
- [ ] Update the memory `feature_estruturas_novas.md` with the levels/calendar/free gift (pointer in MEMORY.md).
