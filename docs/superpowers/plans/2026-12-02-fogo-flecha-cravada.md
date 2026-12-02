# Marca de fogo da flecha cravada — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A flecha de fogo cravada pinta no desenho do objeto uma brasa que esfria até virar queimado. A marca some com a flecha.

**Architecture:**
- `FireScorchMark` herda de `IceFrostMark` e reusa as cópias de sprite, o sync e o ciclo de vida.
- `IceFrostMark` ganha pontos de extensão: `_attach_mark(mark, ...)` estático, `_get_shader()` e `_spawn_impact_fx()` virtuais.
- O fogo sobrescreve o shader, as partículas (faíscas + fumaça) e atualiza o uniform `heat` no `_process`.

**Tech Stack:** Godot 4.6.2, GDScript, shader canvas_item.

**Spec:** `docs/superpowers/specs/2026-12-02-fogo-flecha-cravada-design.md`

## Global Constraints
- Só `is_fire` e só ao cravar (`_stick_in_place`). Se a flecha for gelo e fogo ao mesmo tempo, vale o gelo.
- Só visual. Mesmo raio (14px) e mesma máscara do gelo.
- Máx 4 marcas por objeto, gelo e fogo somados (mesmo grupo `ice_frost_mark`).
- `COOL_TIME ≈ 3s`: `heat` vai de 1 → 0. A fumaça para quando `heat < 0.35`.

## Review Focus
1. Gelo continua idêntico depois do refactor (testes do gelo verdes).
2. Cap misto gelo+fogo respeita 4.
3. Marca de fogo some com a flecha, sem crash se o objeto sumir antes.
4. A fumaça (partículas contínuas) não fica órfã nem emitindo depois que a marca morre.

---

### Task 1: FireScorchMark

**Files:**
- Modify: `scripts/effects/ice_frost_mark.gd` (pontos de extensão)
- Create: `scripts/effects/fire_scorch_mark.gd`, `shaders/fire_scorch_mark.gdshader`
- Modify: `scripts/skills/arrow.gd` `_stick_in_place`: `elif is_fire` → `FireScorchMark.attach(...)`
- Test: `_dev/tests/test_fire_scorch_mark.gd`

**Interfaces — Produces:**
- `class_name FireScorchMark extends IceFrostMark`
- `static func attach(surface: Node, at: Vector2, arrow: Node2D) -> FireScorchMark`
- `var heat: float` (1.0 ao cravar, 0.0 depois de `COOL_TIME`)

- [ ] **Step 1: Teste falhando.**
  - Flecha de fogo na árvore → 1 marca e `is FireScorchMark`.
  - `heat > 0.9` logo após cravar e `< 0.05` após 4s.
  - A marca some quando a flecha é liberada.
  - 3 de gelo + 2 de fogo no mesmo objeto → 4 marcas.
  - `attach` em casa, poço e cerca → não-null. `StaticBody2D` sem sprite → null.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Testes do fogo + do gelo + suíte inteira passando.**
- [ ] **Step 5: Vídeo de prévia (árvores, casa, poço, cerca, poste), ajustar tons e mandar pro Rafa.**

Commits só quando o Rafa pedir.
