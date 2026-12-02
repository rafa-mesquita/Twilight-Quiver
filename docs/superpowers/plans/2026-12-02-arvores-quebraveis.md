# Árvores quebráveis — plano

> Execução Native nesta sessão. Spec: `docs/superpowers/specs/2026-12-02-arvores-quebraveis-design.md`

**Goal:** árvores quebram após `40 × escala` impactos de projétil e viram toco permanente na run.
**Tech:** Godot 4.6.2, GDScript; testes headless em `_dev/tests/` (`"$G" --headless --path . -s "$PWD/_dev/tests/x.gd"`).

## Global Constraints
- Sem texto de UI novo (nada de i18n). Sem bump de versão (só em deploy).
- Árvores ficam na hierarquia plana do Y-sort; nada de z_index.

## Review Focus
- Flecha com perfuração atravessando o tronco: conta 1 por flecha (não por frame).
- Árvore já quebrada: tiro no toco não conta e não roda efeito de novo.
- Escala diferente por árvore: hits = round(40 × scale.x).
- Sombra projetada (DayCycle) precisa refletir o toco, não a copa.
- Wave14 map: árvores aninhadas (`Arvore4B` dentro de `Arvore4B`) → escala global, não local.

### Task 1: Arte dos tocos
- Gerador `_dev/ferramentas-arvores/desenhar_tocos.gd` → `assets/props/arvore toco.png` e
  `arvore 2 toco.png` (48×17) + `.aseprite` via Aseprite CLI. Prévia escalada nas árvores 1.0/1.3/1.69×.
- Gate: Rafa aprova a prévia.

### Task 2: `BreakableTree`
**Files:** create `scripts/world/breakable_tree.gd` (`extends "res://scripts/world/tree_anim.gd"`,
`class_name BreakableTree`); modify `arvore.tscn`, `arvore_2.tscn` (script + animação `broken` no Trunk);
test `_dev/tests/test_breakable_tree.gd`.
**Interfaces:**
- `const BASE_HITS := 40`
- `var hits_left: int`, `var is_broken: bool`
- `func register_hit(at: Vector2) -> void`
- `static func notify_hit(body: Node, at: Vector2) -> void` — sobe pais até achar BreakableTree.
- Grupo `"breakable_tree"`.
Testes: hits iniciais = round(40×escala global); N−1 tiros não quebra; N quebra (Canopy invisível,
Trunk anim `broken`, FadeArea desligada, alpha 1); tiro após quebrar é ignorado.

### Task 3: Projéteis avisam
Modify `arrow.gd`, `boomerang.gd`, `insect_projectile.gd`, `mage_projectile.gd`: no handler de
body_entered, `BreakableTree.notify_hit(body, global_position)` uma vez por body.
Teste: flecha instanciada contra árvore desconta 1.

### Task 4: Efeitos + som + sombra
Folhas (CPUParticles2D one-shot, cor da copa), tremida, desabar (mesma receita do `Structure`),
som `audios/effects/arvore quebrando.mp3` (ffmpeg a partir de impact object + bush death),
`ProjectedShadow` reconstruída do toco. Suite completa verde, captura em vídeo pro Rafa.
