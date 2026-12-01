# Estruturas novas — Design

> 2026-12-01 · versão alvo: 0.15.2 · último passo antes do mapa 2

Hoje só existe a **Torre de Flechas**. A loja tem 2 vagas de estrutura e a segunda
fica sempre "Em breve". Este design adiciona **5 estruturas** com papéis diferentes
da torre (dano em alvo único), uma **base comum** de código e a loja sorteando entre
as 6.

| Estrutura | Id | Papel |
|---|---|---|
| Torre de Flechas (já existe) | `arrow_tower` | Dano em alvo único |
| Obelisco de Raio | `lightning_obelisk` | Dano em grupo automático |
| Barricada de Espinhos | `thorn_barricade` | Defesa / puxa atenção |
| Estandarte de Guerra | `war_banner` | Suporte (aura de buff) |
| Torre Glacial | `frost_tower` | Controle (lentidão + congelar) |
| Fonte de Cura | `healing_fountain` | Sustento (cura em área) |

---

## 1. Base comum e loja

### 1.1 Base `Structure` — `scripts/world/structure.gd`

Tudo que é igual entre as estruturas sai do [arrow_tower.gd](../../../scripts/world/arrow_tower.gd)
e vira uma classe base (`class_name Structure`):

- `max_hp`, `hp`, `take_damage(amount)`, flash vermelho, número de dano, efeito de dano,
  barra de vida (oculta até o 1º hit), sinal de "sob ataque" pro `TowerAlertIndicator` do HUD.
- Grupos `structure` + `ally` no `_ready`.
- **Escombro:** ao chegar a 0 de vida não some — troca pro sprite quebrado, mantém a
  colisão (`Body`), sai dos grupos de alvo e `is_dead = true`. `revive()` restaura vida,
  sprite e grupos. A reconstrução continua sendo feita pelo `wave_manager` (já chama
  `revive()` em quem tem `is_dead`), sem mudança.
- Ganchos pra cada estrutura: `_structure_process(delta)` (só roda viva e fora do
  modo fantasma da colocação), `_on_destroyed()`, `_on_revived()`.

A **Torre de Flechas passa a herdar de `Structure`** sem mudar comportamento — é a
prova de que a base está certa.

### 1.2 Puxar atenção — `StructureTaunt`

Não existe mecanismo genérico de aggro: cada inimigo escolhe o alvo no próprio
`_pick_target`. Helper estático novo (`scripts/systems/structure_taunt.gd`):

```gdscript
static func pick(from: Vector2) -> Node2D  # Barricada viva mais próxima cujo raio de taunt cobre `from`, ou null
```

Barricadas entram no grupo `taunt` (e saem ao virar escombro). Os inimigos que hoje
miram estrutura chamam `StructureTaunt.pick(global_position)` **antes** da checagem do
player (depois só do caso aliado-amaldiçoado, que mira inimigos):
`monkey_enemy`, `mage_enemy` (cobre as variantes herdadas), `insect_enemy`, `dark_ball`,
`rose_monster`, `stone_cube_enemy`. Bosses não são afetados.

### 1.3 Loja — [wave_shop.gd](../../../scripts/ui/wave_shop.gd) `_roll_estrutura_slots`

- Pool `_STRUCTURE_POOL` com as 6 entradas `{id, scene, name, desc, base_price}`.
- **2 vagas sorteadas** do pool, sem repetir, mesma frequência de hoje (a partir da
  wave 8, a cada `ESTRUT_UNLOCK_INTERVAL` = 4, nunca no shop pré-Duskrose).
- **Máximo 1 de cada tipo:** tipos que o player já tem (vivos ou escombro) saem do
  sorteio. Vaga sem candidato → card bloqueado `SHOP_STRUCTURES_ALL_OWNED`
  ("Você já tem todas").
- **Preço** = `base_price` da estrutura + `STRUCTURE_SURCHARGE_PER_OWNED` (3) × estruturas
  possuídas (regra atual).
- Colocação: mesmo sistema de 5 pontos (`TowerSpawnPoints`) pra todas; pontos já ocupados (inclusive estruturas estocadas na wave 14) são pulados — com menos pontos livres, aparecem menos fantasmas; sem nenhum, a compra é cancelada sem cobrar.
- Cartas com títulos curtos ("Barricada", "Estandarte").
- Torre grátis (`pending_free_tower_scene`) continua sendo a Torre de Flechas.

### 1.4 Integrações

- Chips de estrutura: `_STRUCTURES_ROW` era código morto (removido) — não há chip de estrutura. Build do leaderboard: fica de fora (o build não lista estruturas).
- Painel de dano (TAB) — `damage_panel.gd`: fontes `lightning_obelisk` e `frost_tower`
  (as outras não causam dano direto; espinhos entram como `thorn_barricade`).
- Painel de dev: botão "Spawn" pra cada estrutura.
- i18n: `SHOP_STRUCT_<ID>_NAME` / `_DESC` + `DMG_PANEL_*` + `SHOP_STRUCTURES_ALL_OWNED`,
  em pt_BR / en / es / fr.

---

## 2. As 5 estruturas

Números são ponto de partida pra teste (todos `@export`).
Referência: Torre de Flechas = vida 300, preço base 7, alcance 180px, 3s por lado.

### ⚡ Obelisco de Raio — `lightning_obelisk`
- A cada **4s**: raio no inimigo vivo mais próximo em **200px**, que salta pra até
  **2 inimigos** a ≤ **120px** do anterior (sem repetir alvo).
- **20 de dano por alvo** (igual ao `CHAIN_AUTO_BOLT_DAMAGE` do player).
- Visual/som: `ChainVfx.spark_between` + `ChainVfx.play_chain_sound`.
- Vida **250** · preço base **8**.

### 🌹 Barricada de Espinhos — `thorn_barricade`
- Não ataca. **Taunt:** inimigos a ≤ **160px** a escolhem como alvo (inclusive com o
  player perto) — via `StructureTaunt`.
- **Espinhos:** inimigos encostados (retângulo do corpo, 52×14, crescido de **20px** — não por raio da origem) tomam **8 de dano
  por segundo** (tick 0,5s).
- Escolhido "dano por contato" em vez de "devolver dano": `take_damage` não sabe quem
  atacou e os magos batem de longe.
- Vida **900** · preço base **6**.

### 🚩 Estandarte de Guerra — `war_banner`
- Aura de **140px**. Dentro: **+20% velocidade de ataque** e **+15% de dano** pro player.
  O dano entra no multiplicador do player, que já vale pra flechas, skills e pets — os pets ganham enquanto o player está na aura.
- Implementação: o estandarte marca o player dentro da aura a cada frame; o player lê
  o bônus sem mexer nos stats base (sem `WarBanner.bonus_for` nem +20% separado pros pets). Como só
  existe 1 estandarte por run, não há empilhamento.
- Círculo discreto no chão mostrando a área.
- Vida **200** · preço base **9**.

### ❄️ Torre Glacial — `frost_tower`
- A cada **2,5s**: cristal (projétil) no inimigo mais próximo em **180px** —
  **10 de dano** + **40% de lentidão por 2s**. O cristal anda no chão (raiz) com o visual deslocado em altura (y-sort) e vive no máximo **3s**.
- **3 acertos** no mesmo inimigo em ≤ **4s** → **congela 1,5s** com o `FreezeDebuff`
  existente (respeita `cc_immune`: bosses e imunes não congelam; nesse caso só a
  lentidão). A lentidão do cristal é estendida pra durar além do congelamento; congelamento já existente **não** é renovado.
- Vida **300** · preço base **8**.

### 💧 Fonte de Cura — `healing_fountain`
- Poça de **70px**. **Só durante a wave**: player dentro cura **2 de vida/s**; pets
  dentro curam **4/s** (tick de **1s**). Cura aliados que têm `heal()` (hoje só o Claudio Druida). A descrição da carta diz que é só durante a wave.
- Círculo discreto no chão mostrando a área.
- Vida **200** · preço base **9**.

---

## 3. Arte

### Sprites no mundo (desenhados por código, no formato da Torre de Flechas)
- Tela **64×75**, base no mesmo ponto da torre (`BODY_CENTER_OFFSET` = (0, −38)), pra
  colocação, sombra e Y-sort funcionarem igual.
- **3 frames de idle** + **1 frame quebrado** (escombro):
  - Obelisco: faíscas · Barricada: espinhos balançando · Estandarte: pano tremulando ·
    Glacial: brilho no cristal · Fonte: ondinhas na água.
- Paleta da Torre de Flechas (pedra cinza, madeira escura, roxo) + 1 cor de destaque:
  Obelisco amarelo-raio · Barricada verde-escuro e rosa (Duskrose) · Estandarte roxo e
  dourado · Glacial ciano · Fonte azul-água.

### Efeitos
- Raio do Obelisco: reaproveita `ChainVfx`.
- Cristal da Glacial: projétil **8×8**, 2 frames.
- Áreas do Estandarte e da Fonte: círculo desenhado em runtime (maiores que o sprite).

### Arquivos
- `assets/estruturas/<nome>.aseprite` — camadas separadas (base, corpo, detalhe,
  brilho), tags `idle` e `quebrada`, editável pelo Rafa no Aseprite.
- PNGs usados pelo jogo: `assets/estruturas/<nome>.png` (sheet 192×75, 3 frames) e
  `assets/estruturas/<nome> quebrada.png` (64×75).
- Antes de integrar: folha de revisão com as 5 lado a lado + a Torre de Flechas, pra
  aprovação.
- Cartas da loja: as estruturas (inclusive a torre) usam hoje a carta placeholder da
  categoria; as novas também. Arte de carta fica pra depois.

---

## Ordem de implementação

1. Base `Structure` + Torre de Flechas herdando (sem mudança de comportamento).
2. Arte das 5 (folha de revisão → aprovação).
3. Estruturas, uma por vez: Obelisco → Glacial → Barricada (+ `StructureTaunt` nos
   inimigos) → Fonte → Estandarte.
4. Loja (pool, máximo 1 por tipo, preços) + integrações (chips, TAB, dev, i18n).

## Testes

- Headless: rodar `main.tscn` sem `SCRIPT ERROR` a cada passo.
- Painel de dev: spawnar cada estrutura e conferir comportamento, escombro e reconstrução.
- Torre de Flechas: comportamento idêntico ao de antes da refatoração.
- Loja: com 1, 5 e 6 tipos possuídos, conferir o sorteio e o card "Você já tem todas".
