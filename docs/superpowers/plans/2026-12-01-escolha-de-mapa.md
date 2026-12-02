# Escolha de mapa Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** "Iniciar Jogo" abre uma tela de escolha de mapa com Duskhollow (liberado, recordes + bosses) e Runevault (travado, "em breve").

**Architecture:** Cena nova `scenes/ui/map_select.tscn` + `scripts/ui/map_select.gd`. A tscn traz fundo, título, container dos cards, Voltar, VersionLabel e cursor; os cards são montados em código a partir de uma lista `MAPS`. Helpers estáticos puros (formatar tempo, dados do mapa) ficam no próprio script pra teste headless.

**Tech Stack:** Godot 4.6.2, GDScript, CSV de traduções.

**Spec:** `docs/superpowers/specs/2026-12-01-escolha-de-mapa-design.md`

## Global Constraints

- Todo texto visível vira key `MENU_*` em `assets/i18n/translations.csv` (colunas `keys,pt_BR,en,es,fr`); em `.gd` usar `tr()`.
- `.gd` do repo são CRLF: editar com Edit; arquivos novos podem ser LF (Godot aceita), mas manter CRLF nos novos por consistência.
- Pixel art sem contorno escuro uniforme.
- Não subir versão, não fazer push, não criar release notes.

## Review Focus

- Jogador novo (stats 0): wave máxima "0", tempo "—", bosses em silhueta, sem erro.
- Recorde 0 vs >0: `format_time(0)` → "—"; `format_time(754000)` → "12:34".
- Card travado não pode iniciar partida nem tocar clique (não é Button).
- ESC e Voltar voltam ao `main_menu.tscn`; música do menu continua (cena em `MenuAudio._MENU_SCENES`).
- Dev Mode continua indo direto pra partida (não passa pela escolha).

---

### Task 1: Assets (captura Duskhollow, teaser Runevault, cadeado)

**Files:**
- Create: `_dev/ferramentas-mapas/capture_map.gd`, `_dev/ferramentas-mapas/gen_runevault_teaser.gd`
- Create: `assets/Hud/maps/duskhollow.png` (572×358, recorte da captura 2× sem player em (470,40)), `assets/Hud/maps/runevault_teaser.png` (286×179), `assets/Hud/maps/lock.png` (12×13) + `.import`

- [ ] Rodar os scripts (não-headless pra captura), gerar PNGs, `godot --headless --import` pra gerar os `.import`.

### Task 2: Tela de escolha + traduções

**Files:**
- Create: `scenes/ui/map_select.tscn`, `scripts/ui/map_select.gd`, `_dev/tests/test_map_select.gd`
- Modify: `scripts/ui/main_menu.gd` (`_on_start_pressed` → `map_select.tscn`), `scripts/systems/menu_audio.gd` (`_MENU_SCENES` += map_select), `assets/i18n/translations.csv`

**Interfaces (map_select.gd, `class_name MapSelect`):**
- `const MAPS: Array[Dictionary]` — `{id, name_key, image, unlocked, bosses: [{id, sheet, region, name_key}]}`
- `static func format_time(msec: int) -> String` — "—" se `msec <= 0`, senão `m:ss`
- `static func get_map(id: String) -> Dictionary` — `{}` se não existe

Keys: `MENU_MAP_SELECT_TITLE, MENU_MAP_DUSKHOLLOW, MENU_MAP_RUNEVAULT, MENU_MAP_BEST_WAVE, MENU_MAP_BEST_TIME21, MENU_MAP_COMING_SOON, MENU_MAP_COMING_SOON_DESC, MENU_MAP_BOSS_MAGE_MONKEY, MENU_MAP_BOSS_DUSKROSE, MENU_MAP_BOSS_DEFEATED, MENU_MAP_BOSS_UNDEFEATED`.

- [ ] **Teste** `_dev/tests/test_map_select.gd`: `format_time(0) == "—"`, `format_time(-1) == "—"`, `format_time(754000) == "12:34"`, `format_time(59999) == "0:59"`; `MAPS.size() == 2`; `get_map("duskhollow").unlocked == true` com 2 bosses `mage_monkey`/`duskrose`; `get_map("runevault").unlocked == false`; todo `image` existe (`ResourceLoader.exists`); toda `name_key` de mapa/boss e as keys acima existem no CSV com 4 traduções não vazias.
- [ ] Rodar → FAIL (script não existe).
- [ ] Implementar script + tscn + CSV + main_menu + menu_audio.
- [ ] Rodar teste → PASS; rodar todos `_dev/tests/*.gd`; smoke `main.tscn --quit-after 400` e `map_select.tscn --quit-after 60` sem SCRIPT ERROR; screenshot da tela real pra conferir com a prévia.
- [ ] Commit (só arquivos desta feature).
