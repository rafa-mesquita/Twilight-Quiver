# Skin Pirata Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Skin "Pirata" (tricórnio preto c/ aba dourada, bandana vermelha na testa, tapa-olho, barba, casaco vermelho) no mundo + retrato da loja, liberada por ter 150 de ouro em mãos numa run.

**Architecture:** Gerador GDScript headless recolore as sheets Default e carimba overlays desenhados por código ancorados na cabeça de cada quadro → PNGs nos slots. O mesmo pipeline grava `.aseprite` de origem via `_dev/ferramentas-estruturas/aseprite_writer.gd` (já existe, testado). Quest nova `gold_hoard` em `skin_loadout.gd` com stat de MÁXIMO (não soma).

**Tech Stack:** Godot 4.6.2 GDScript; testes headless `extends SceneTree` em `_dev/tests/`. `G=/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe`.

**Spec:** `docs/superpowers/specs/2026-12-02-skin-pirata-design.md`

## Global Constraints
- Nome da peça/kit: `Pirata` (mundo, Capitalizado) / `pirata` (HUD, lowercase). Não traduzido.
- Body = Default via `KIT_PART_OVERRIDE["Pirata"] = {&"body": "Default"}`; sem `skin/Pirata.png` nem `head/pirata.png`.
- Quest: type `gold_hoard`, value `150`, label `PLAYER_QUEST_PIRATA`, hidden `false`. Stat `STAT_GOLD_HOARD = &"max_gold_held"`.
- CSV `keys,pt_BR,en,es,fr`: só ADICIONAR linha (arquivo tem mudanças de outra sessão).
- `.gd` do repo são CRLF/UTF-8 sem BOM: editar com Edit tool. `player.gd` e o CSV têm mudanças alheias: só adicionar.
- Sem contorno escuro uniforme; flecha/pena brancas; olho `#2a2d48`.
- Não commitar, não bumpar versão.

## Review Focus
- Gastar ouro depois de juntar 150 não "desfaz" o pico — esperado: libera mesmo terminando a run com 0.
- Duas runs de 100 cada NÃO liberam (stat é máximo, não soma).
- Progresso na tela Player com recorde acima do alvo mostra `150 / 150`, não `180 / 150`.
- Card da peça sozinha (aba Cabelo/Capa) sem pixel solto de corpo flutuando.
- Mix com outras skins: chapéu Pirata + máscara de outra skin (e vice-versa) não quebra z-order no retrato.

---

### Task 1: Quest `gold_hoard` (stat de pico de ouro)

**Files:**
- Modify: `scripts/player/player.gd` (var `stats_max_gold_held`, `add_gold`)
- Modify: `scripts/ui/hud.gd:2131` (`_collect_run_stats` → `"max_gold_held"`)
- Modify: `scripts/systems/skin_loadout.gd` (const, SKIN_QUESTS, `_is_quest_satisfied`, `_is_quest_satisfied_live`, `quest_progress_suffix`, `record_run`, comentário de tipos ~l.123)
- Modify: `assets/i18n/translations.csv` (linha `PLAYER_QUEST_PIRATA`)
- Test: `_dev/tests/test_skin_pirata_quest.gd`

**Interfaces:**
- Produces: `player.stats_max_gold_held: int`; run_stats key `"max_gold_held"`; `SkinLoadout.STAT_GOLD_HOARD`.

- [ ] **Step 1: Teste.** Faz backup dos bytes de `user://settings.cfg` no início (e restaura um backup órfão `user://settings.cfg.pirata_bak` se existir), restaura no fim. Asserções:
  - player script `.new()`: `add_gold(100); spend_gold(80); add_gold(60)` → `stats_max_gold_held == 100`; depois `add_gold(70)` (gold=150) → `150`.
  - com `STAT_GOLD_HOARD` = 0: `_is_quest_satisfied_live(q, {"max_gold_held":149}) == false`, `{"max_gold_held":150}` → `true`.
  - `record_run({"max_gold_held":100})` duas vezes → `get_stat(STAT_GOLD_HOARD) == 100` e Pirata ainda travada; `record_run({"max_gold_held":180})` → retorno contém `"Pirata"`, `quest_progress_suffix(q)` termina em `"150 / 150"`.
  - `tr`-independente: `SKIN_QUESTS["Pirata"].label == "PLAYER_QUEST_PIRATA"`.
- [ ] **Step 2:** `"$G" --headless --path . -s "$PWD/_dev/tests/test_skin_pirata_quest.gd"` → FAIL.
- [ ] **Step 3:** Implementar. `add_gold`: após somar, `stats_max_gold_held = maxi(stats_max_gold_held, gold)`. `record_run`: `if run_peak > get_stat(STAT_GOLD_HOARD): set_stat(...)` (máximo). Live: `maxi(get_stat(STAT_GOLD_HOARD), int(rs.get("max_gold_held",0))) >= value`. Suffix: adicionar no `stat_by_type`. CSV pt_BR "Tenha 150 de ouro guardado ao mesmo tempo numa run" + en/es/fr.
- [ ] **Step 4:** Rodar o teste → PASS; rodar todos `_dev/tests/test_*.gd` → todos exit 0.

### Task 2: Gerador de arte + prévia (checkpoint com o Rafa)

**Files:**
- Create: `_dev/ferramentas-skin/gerar_skin_pirata.gd`, `_dev/ferramentas-skin/folha_revisao_pirata.gd`
- Create (saída): `assets/player/{legs,shirt,cape,hair,quiver}/Pirata.png`, `assets/player/bow/Pirata_back.png`, `Pirata_front.png`; `assets/Hud/playerHud/{shirt,cape,hair}/pirata.png`

**Interfaces:**
- Produces: PNGs com os mesmos tamanhos das Default (192×256 / 192×224 / 160×64 / 858×66).

- [ ] **Step 1:** Âncora da cabeça por quadro = bbox do `hair/Default.png` em cada célula (HUD: por frame de 66px). Hair Pirata = chapéu (preto `#1b1622`/`#2b2433`, aba `#d99a3a`/`#f2c46a`) + bandana (`#c8323c`/`#8e1f2c`) sob o chapéu + tapa-olho (`#141018`) sobre o olho de trás ou da frente conforme a pose; sprite do chapéu desenhado a partir da silhueta do cabelo Default (cobre o topo dele). Quadros de morte (row 6 col 2-3) e dash (row 7) tratados à parte.
- [ ] **Step 2:** Recolor por mapa de cor das sheets Default: shirt → casaco vermelho com V branco no peito; legs → calça `#2a2433` + bota marrom; cape → capa preta + barba castanha (`#4a2e1f`/`#6b4430`) onde era máscara (usar a separação máscara/capa do `gerar_skin_conceito.gd`); bow → madeira escura `#5a3a26` + detalhe `#d99a3a`; quiver → couro `#7a4a2a`, brancos preservados.
- [ ] **Step 3:** Verificação: script falha (exit 1) se sobrar cor Default não mapeada em qualquer sheet; e zera px idênticos ao `skin/Default.png` nas peças (anti pixel-solto).
- [ ] **Step 4:** `folha_revisao_pirata.gd` gera `review_world.png` (Default × Pirata, 8 rows, 4×) e `review_hud.png` + uma mistura (chapéu Pirata com capa Nautica). Mostrar ao Rafa e **aguardar ok** antes da Task 3.

### Task 3: `.aseprite` de origem

**Files:**
- Create: `_dev/ferramentas-skin/montar_aseprite_pirata.gd`
- Create (saída): `assets/player/fullSkins/Pirata.aseprite`, `assets/Hud/playerHud/Pirata.aseprite`
- Test: `_dev/tests/test_pirata_aseprite.gd`

**Interfaces:**
- Consumes: PNGs da Task 2; `AsepriteWriter.write(path, w, h, layers, frames[f][l], tags)` e `AsepriteWriter.read_back(path)` (cels `"f:l"`).

- [ ] **Step 1: Teste:** `read_back` dos dois arquivos: mundo 31 frames 32×32, tags `Idle,WALK,Atack,damage,arrow hit,indicador,Death,dash` (from/to 0-2,3-6,7-11,12-17,18-20,21-22,23-26,27-30), layers `Player Skin,Arco,Legs,Aljava,Shirt,Cape,Hair,Arco Front`; cada cel recomposto no grid bate pixel a pixel com o PNG da Task 2. HUD: 13 frames 66×66, layers `Rosto + Olho,Roupa,Mask,Cabelo` batendo com os PNGs HUD.
- [ ] **Step 2:** Rodar → FAIL. **Step 3:** implementar (Player Skin = `skin/Default.png`, Rosto = `head/default.png`). **Step 4:** PASS + abrir 1 arquivo no Aseprite CLI (`--batch --list-layers`) sem erro.

### Task 4: Integração + verificação em jogo

**Files:**
- Modify: `scripts/systems/skin_loadout.gd` (`KIT_PART_OVERRIDE["Pirata"]`)

- [ ] **Step 1:** Adicionar override; `"$G" --headless --path . --import` pra gerar `.import`.
- [ ] **Step 2:** Rodar todos `_dev/tests/test_*.gd` → exit 0.
- [ ] **Step 3:** Abrir o jogo, tela Player: kit Pirata aparece (travado com `0 / 150` se `DEV_UNLOCK_ALL=false`; livre em debug), equipar, entrar numa run; gravar vídeo curto (ffmpeg gdigrab) + print do retrato da loja. Mandar ao Rafa.
- [ ] **Step 4:** Memória `feature_pirata_skin.md` + linha no MEMORY.md. Sem commit.
