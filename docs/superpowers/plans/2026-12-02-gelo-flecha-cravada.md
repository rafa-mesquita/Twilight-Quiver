# Marca de gelo da flecha cravada — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A flecha de gelo cravada num objeto pinta uma mancha de gelo radial só no desenho do objeto. A mancha dura e some junto com a flecha, com no máximo 4 por objeto.

**Architecture:**
- Um `IceFrostMark` (Node2D) entra como último filho do objeto. Ele guarda cópias dos sprites diretos do objeto, no padrão da `ProjectedShadow`, com um shader de máscara radial em coordenadas de mundo.
- A cada frame, as cópias seguem os originais (quadro, animação, transform, visibilidade, alfa). A marca segue o alfa da flecha e se libera quando a flecha some.

**Tech Stack:** Godot 4.6.2, GDScript, shader canvas_item.

**Spec:** `docs/superpowers/specs/2026-12-02-gelo-flecha-cravada-design.md`

## Global Constraints
- Só flecha com `is_ice` e só quando crava (`_stick_in_place`). Vale para parede/objeto e para estrutura.
- É só visual: nenhuma mudança de gameplay.
- Raio ~14px no mundo. Pinta só os pixels do objeto (alfa do sprite). Sem contorno escuro.
- No máximo `MAX_PER_PROP = 4` marcas por objeto. A mais antiga sai primeiro.

## Review Focus
1. A árvore quebra com gelo na copa: a copa cai e some, e o gelo dela some junto (segue a visibilidade e a transform).
2. O objeto é liberado antes da flecha: a marca morre com ele, sem crash.
3. Objeto sem sprite (borda invisível, TileMap): nenhuma marca e nenhum erro.
4. Flecha não-gelo: nenhuma marca.
5. Objeto com escala ≠ 1 (árvore 1,69): o raio continua ~14px no mundo.

---

### Task 1: IceFrostMark + shader + gancho na flecha

**Files:**
- Create: `shaders/ice_frost_mark.gdshader`, `scripts/effects/ice_frost_mark.gd`
- Modify: `scripts/skills/arrow.gd`: `_stick_in_place(visible_duration, surface: Node = null)`, e os 2 chamadores passam `target`/`body`
- Test: `_dev/tests/test_ice_frost_mark.gd`

**Interfaces — Produces:**
- `class_name IceFrostMark extends Node2D`
- `const MAX_PER_PROP: int = 4`, `const GROUP: StringName = &"ice_frost_mark"`
- `static func attach(surface: Node, impact: Vector2, arrow: Node2D) -> IceFrostMark`
  - sobe até 3 pais a partir de `surface` até achar um Node2D com filhos diretos Sprite2D/AnimatedSprite2D;
  - retorna null se não achar.
- Shader:
  - uniforms `impact: vec2` (global), `radius: float`, `frost_color: vec4`;
  - varying com a posição de mundo pixel-snapped;
  - alfa = alfa da textura × máscara radial com ruído.

- [ ] **Step 1: Teste falhando.**
  - Árvore `arvore.tscn` (escala 1,3) + flecha de gelo atirada nela, como em `teste_arvores.gd`. Depois de cravar:
    - a árvore tem 1 `IceFrostMark`;
    - o nº de cópias é igual ao nº de sprites diretos;
    - o `impact` fica a menos de 8px da flecha.
  - Flecha normal → 0 marcas.
  - 5 flechas de gelo → 4 marcas.
  - Liberar a flecha → a marca dela some no frame seguinte.
  - `attach` num `StaticBody2D` solto, sem sprites → null.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** Inclui os 3–5 cristais (CPUParticles2D one-shot) na marca.
- [ ] **Step 4: Teste e suíte inteira passando.**
- [ ] **Step 5: Verificação visual.** Cena de prévia com árvores, poste e estrutura levando flechas de gelo. Gravar o vídeo e mandar pro Rafa.

Commits só quando o Rafa pedir.
