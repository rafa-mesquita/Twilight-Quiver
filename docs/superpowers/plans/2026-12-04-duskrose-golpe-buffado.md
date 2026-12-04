# Duskrose — golpe buffado (hitkill) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 20% dos golpes melee da Duskrose viram buffados (vermelha + área vermelha + hitkill que atravessa tudo menos o godmode do dev), e todo golpe melee toca um grito "Iaah".

**Architecture:** sorteio e visual no `duskrose.gd` (flag `_dash_buffed` por golpe); morte por caminho próprio `player.take_lethal_hit()`; label da killcam no mapa `_DEATH_SOURCE_LABELS` do `hud.gd`; toggle dev em `GameState` + `DevActions` + `dev_panel.gd`.

**Tech Stack:** Godot 4.6.2 / GDScript; testes headless `extends SceneTree` em `_dev/tests/`.

**Spec:** `docs/superpowers/specs/2026-12-04-duskrose-golpe-buffado-design.md`

## Global Constraints
- Chance 0.20 por golpe, sorteada em `_start_single_dash()`; dash duplo sorteia por golpe.
- Telegraph do buffado = o mesmo do normal (`dash_telegraph_duration`, 0.7s).
- Hitkill ignora tudo; só `GameState.dev_godmode` e `is_dead` param.
- Strings novas nas 4 colunas do CSV (pt_BR, en, es, fr).
- Testes não podem corromper `settings.cfg` (backup + `cmp`); `p._diamond_upgrade_id = ""` nos testes de player.
- Sem push, deploy ou bump de versão. Não stage `*.import` com ruído de CRLF.

## Review Focus
- Player com Escudo da Fonte / Escudo de Água / i-frames / escondido no Verde / armadura 100% → morre mesmo assim (teste no Task 1).
- Vida Infinita ligada → não morre (Task 1).
- Duskrose morre/recebe flash de dano durante o dash buffado → tint vermelho não some nem fica preso depois do retorno (Task 2: tint limpo em `_enter_dash_return`).
- Dash duplo com 1º golpe buffado e 2º normal → o 2º não herda o vermelho (Task 2: sorteio por `_start_single_dash`).
- Player fora da área no golpe buffado → nada acontece (Task 2).

---

### Task 1: `take_lethal_hit` no player + label da killcam

**Files:** Modify `scripts/player/player.gd` (perto de `take_damage`), `scripts/ui/hud.gd` (`_DEATH_SOURCE_LABELS`), `assets/i18n/translations.csv`. Test: `_dev/tests/test_duskrose_buffed_strike.gd`.

**Produces:** `player.take_lethal_hit(source_id: String) -> void`; source id `"duskrose_dash_buffed"` → key `HUD_DEATH_BY_DUSKROSE_BUFFED_STRIKE`.

- [ ] Teste: com fonte+escudo de água+iframes+bush_hidden+armor 0.99 → `take_lethal_hit` deixa `hp == 0`, `is_dead`, `stats_killed_by == "duskrose_dash_buffed"`; com `dev_godmode` → hp intacto; `hud._format_killed_by("duskrose_dash_buffed") != tr("HUD_DEATH_BY_UNKNOWN")`.
- [ ] Rodar → FAIL. Implementar. Rodar → PASS.

### Task 2: sorteio, tint, área vermelha, golpe e grito na Duskrose

**Files:** Modify `scripts/enemies/duskrose.gd`, `scripts/systems/game_state.gd` (`dev_duskrose_buffed_always`), `scripts/ui/dev/dev_actions.gd` (`set_duskrose_buffed_always(on)`), `scripts/ui/dev_panel.gd` (toggle na WorldPage), CSV (`DEV_DUSKROSE_BUFFED_100`). Asset `assets/enemies/duskrose/grito iaah.mp3`.

**Consumes:** `take_lethal_hit` (Task 1).
**Produces:** `@export buffed_strike_chance := 0.20`, `var _dash_buffed: bool`, `const BUFFED_TINT: Color`, `const BUFFED_AREA_COLOR: Color`, `func _roll_buffed_strike() -> bool`.

- [ ] Teste: `dev_duskrose_buffed_always` → `_start_single_dash` deixa `_dash_buffed` true e `sprite.self_modulate == BUFFED_TINT`; `buffed_strike_chance = 0` → false; telegraph com buffado usa `dash_telegraph_duration`; indicador buffado tem cor vermelha; strike buffado com player na área e escudo da fonte → player morto; fora da área → vivo; após `_enter_dash_return` → `self_modulate == WHITE`; strike toca o grito (AudioStreamPlayer2D a mais no world).
- [ ] Rodar → FAIL. Implementar. Rodar → PASS.

### Task 3: prévia em vídeo + suíte + commit
- [ ] Gravar prévia (dev panel/cena de teste) em `_dev/ferramentas-duskrose/`.
- [ ] Rodar `_dev/tests/test_*.gd` → todos `failures=0`.
- [ ] Commit local na main (só os arquivos desta feature).
