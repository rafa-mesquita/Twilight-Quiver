# Fonte de Cura — escudo com vida cheia Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fonte nv2+/carregada/player com vida cheia → gasta a carga e dá um escudo que anula a próxima instância de dano.

**Architecture:** Flag no player (`has_fountain_shield`) consumida nos dois caminhos de dano (`take_damage`, `_apply_poison_tick`) depois dos gates de invulnerabilidade/esquiva; a fonte chama `grant_fountain_shield()`. Bolha visual num script próprio.

**Tech Stack:** Godot 4.6.2 / GDScript, testes headless `-s`.

**Spec:** `docs/superpowers/specs/2026-12-02-fonte-escudo-design.md`

## Global Constraints
- Só nível 2 e 3 da fonte; nível 1 inalterado.
- 1 escudo por vez, sem expiração; qualquer instância de dano (inclui ticks) consome.
- Texto novo via keys no CSV (pt_BR, en, es, fr). Pixel art sem contorno escuro uniforme.
- `player.gd` tem mudanças de outra sessão: editar só os trechos do escudo e commitar só eles.

## Review Focus
- Esquiva/i-frames/Escudo de Água anulam o golpe → escudo NÃO é gasto (teste na Task 1).
- Tick de veneno com escudo → tick anulado e escudo gasto (teste na Task 1).
- Vida cheia e já com escudo → fonte guarda a carga (teste na Task 2).
- Fonte nv1 com vida cheia → nada muda (teste na Task 2).
- Escudo some ao morrer/nova run — player é recriado a cada run (sem teste: novo nó).

---

### Task 1: Escudo no player

**Files:** Modify `scripts/player/player.gd` (vars perto do Escudo de Água; gates em `take_damage` e `_apply_poison_tick`); Create `scripts/effects/fountain_shield_bubble.gd`; Test `_dev/tests/test_fountain_shield.gd`.

**Interfaces — Produces:** `var has_fountain_shield: bool`, `func grant_fountain_shield() -> bool` (false se já tinha), consumo interno `_consume_fountain_shield() -> void` (some a bolha, número `tr("HUD_SHIELD_BLOCKED")`).

- [ ] Teste: instancia `scenes/player/player.tscn`; `grant` → true e flag on; 2º grant → false; `take_damage(50)` com escudo → hp igual, flag off; `take_damage(50)` sem escudo → hp −50 (armadura 0); com i-frames → hp igual e escudo mantido; `_apply_poison_tick(3)` com escudo → hp igual e flag off.
- [ ] Rodar → FAIL. Implementar. Rodar → PASS.

### Task 2: Fonte dá o escudo

**Files:** Modify `scripts/world/healing_fountain.gd::_try_give_heal`; Test `_dev/tests/test_healing_fountain.gd`; CSV `SHOP_STRUCT_HEALING_FOUNTAIN_LV2/LV3` + `HUD_SHIELD_BLOCKED`.

- [ ] Teste (fake player ganha `has_fountain_shield` + `grant_fountain_shield`): nv1 vida cheia → guarda carga, sem escudo; nv2 vida cheia → escudo + carga zerada; nv2 vida cheia já com escudo → guarda carga.
- [ ] Rodar → FAIL. Implementar (`level >= 2`). Rodar → PASS. Atualizar textos (4 idiomas) e `--import`.
- [ ] Suíte + smoke sem SCRIPT ERROR; print da bolha; commit só dos meus trechos.
