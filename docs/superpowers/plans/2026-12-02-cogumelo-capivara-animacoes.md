# Cogumelo da Capivara — animações Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dar nascimento, idle com esporos, pickup com squash/esporos/ícone/flash e explosão com esporos ao cogumelo da Capivara, sem mudar a arte nem o balance.

**Architecture:** Tudo em `scripts/allies/capivara_mushroom.gd`, por tweens e `CPUParticles2D` one-shot (mesmo padrão do `BreakableProp._spawn_bits`). O nascimento roda no `_ready`, cobrindo o drop da Capivara e o spawn inicial do wave_manager. O flash do player é um método novo e pequeno no `player.gd`.

**Tech Stack:** Godot 4.6.2, GDScript, testes headless `extends SceneTree`.

**Spec:** `docs/superpowers/specs/2026-12-02-cogumelo-capivara-animacoes-design.md`

## Global Constraints

- A arte (3 quadros) e os valores de cura/buff não mudam.
- Cores dos esporos: o de buff usa rosa-claro `Color("f4b6c2")` e creme `Color("fde9d9")`; o de dano usa lilás `Color("c9a0f0")`.
- Sem contorno escuro uniforme. Pixel art com filtro nearest.
- Não bumpar a versão.

## Review Focus

1. Vários cogumelos pegos em sequência não acumulam partículas, nem deixam tweens rodando depois do `queue_free`. Os nós de efeito ficam presos ao world e se liberam sozinhos.
2. Pegar o cogumelo durante o "pop" do nascimento: o pickup funciona e a anima não trava (os tweens do nascimento são mortos).
3. Se o player for liberado ou morrer no meio do flash, não pode haver crash (checar `is_instance_valid`).
4. O de dano nunca é pego pelo player e não pisca o player.
5. O ícone de velocidade aparece só quando o efeito de velocidade for aplicado: no abençoado e no L3+ sim, na cura pura não.

---

### Task 1: Nascimento, idle e esporos

**Files:**
- Modify: `scripts/allies/capivara_mushroom.gd`
- Test: `_dev/tests/test_capivara_mushroom_fx.gd`

**Interfaces — Produces:**
- `const SPAWN_POP_TIME: float = 0.35`
- `func _play_spawn_pop() -> void`: o sprite escala de 0 → 1,25 → 1 e quica −6px → 0 no `offset.y`. A sombra cresce de 0 → 1.
- `func _spawn_spores(count: int, center: Vector2, spread: Vector2, speed: float, color_a: Color, color_b: Color, lifetime: float) -> CPUParticles2D`: one-shot, adicionado ao world e liberado sozinho no fim.
- Idle: no `_process`, um timer aleatório de 1,5 a 3s solta 1 esporo que sobe devagar. A respiração é um tween em loop no `sprite.scale`, com ±2%.

- [ ] **Step 1: Teste falhando.** Instancia `capivara_mushroom.tscn` num world e checa:
  - 1 frame depois, `sprite.scale.x < 0.8` (começa pequeno);
  - depois de 0,5s, `sprite.scale` ≈ 0,8 ±0,03 (a escala base da cena) e `offset.y` ≈ −10.
  - Para o idle, força `_idle_spore_t = 0` e roda um frame: aparece um `CPUParticles2D` novo no world.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.** Guardar `_base_scale` e `_base_offset_y` no `_ready`. Pausar a respiração enquanto o pop roda.
- [ ] **Step 4: Rodar e ver passar, depois a suíte inteira.**

### Task 2: Pickup, flash do player e explosão

**Files:**
- Modify: `scripts/allies/capivara_mushroom.gd`, `scripts/player/player.gd`
- Test: `_dev/tests/test_capivara_mushroom_fx.gd` (casos novos)

**Interfaces:**
- Consumes: `_spawn_spores(...)` da Task 1.
- Produces:
  - `player.gd`: `func flash_pickup(colors: Array[Color], duration: float = 0.3) -> void`. Pisca o sprite do player alternando as cores, por tween no `modulate`, e volta a `Color.WHITE`.
  - `capivara_mushroom.gd`: `func _spawn_speed_arrow(player: Node2D) -> void`. Desenha uma seta ciano pixel (Polygon2D ou Sprite gerado) que sobe 14px acima do player e some em 0,6s.
  - `_play_pickup_anim(player: Node2D)`, agora recebendo o player:
    - squash de 0,08s (scale ×1,3 × ×0,6), depois estica e voa em direção ao player (−8px em y) com fade, em ~0,3s no total;
    - mata antes os tweens do nascimento e da respiração;
    - 10 esporos rosa/creme.
  - `_play_explode_anim()`: mantém a expansão e acrescenta 12 esporos lilás.
  - Em `_apply_buff_to_player`:
    - `flash_pickup` recebe verde `Color(0.6, 1.6, 0.7)` se curou e ciano `Color(0.6, 1.4, 1.6)` se deu velocidade (os dois no abençoado);
    - `_spawn_speed_arrow` só quando `should_speed`.

- [ ] **Step 1: Testes falhando.**
  - Player real, `hp = max_hp` → velocidade. Depois do `body_entered`, existe um nó `SpeedArrow` no world e o player tem `_pickup_flash_tween` válido.
  - Player com `hp` a 30% → cura. Não existe `SpeedArrow`.
  - Variante de dano com um inimigo fake (`Node2D` no grupo `enemy`) → não cria `SpeedArrow` e solta esporos.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar, depois a suíte inteira.**
- [ ] **Step 5: Verificação visual.**
  - Cena de prévia `_dev/ferramentas-ui/teste_cogumelo.tscn`: 3 cogumelos nascendo em sequência, idle por 2s; o player chega e pega um com HP cheio, um com HP baixo e um abençoado (forçado); um inimigo pisa num de dano.
  - Gravar com `--write-movie` e mandar o vídeo pro Rafa.

Commits só quando o Rafa pedir.
