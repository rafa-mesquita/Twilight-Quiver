# Skins do morcego (Noturno + Conde) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Duas skins novas: **Noturno** (libera ao eliminar 50 morcegos) e **Conde** (libera ao transformar 5 morcegos em aliados), com arte gerada por script e `.aseprite` editáveis.

**Architecture:** Geradores GDScript headless em `_dev/ferramentas-skin/` recolorem sheets existentes e carimbam detalhes (molde `gerar_skin_pirata.gd`), com utilitários comuns num arquivo só. As quests seguem os moldes Ghostly (kill por grupo) e Linked (conversão em `CurseAllyHelper.convert_to_ally`). O corpo da Urban vira peça partilhada `Urban_Noturno`.

**Tech Stack:** Godot 4.6.2 / GDScript; testes headless `extends SceneTree` em `_dev/tests`.

**Spec:** `docs/superpowers/specs/2026-12-04-skins-morcego-design.md`

## Global Constraints

- Rodar Godot: `/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe --headless --path . -s <script>` (a partir da raiz do repo). Não há python.
- **Nada de commit** (só quando o Rafa pedir; aí terminar a mensagem com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`). Nunca commitar `.import` que só mudou fim de linha. **Sem bump de versão.**
- `.gd` do repo são CRLF, UTF-8 sem BOM: editar com o Edit tool. Não usar `Set-Content`/`Get-Content -Raw` do PowerShell neles.
- Todo texto visível = key em `assets/i18n/translations.csv` (colunas `keys,pt_BR,en,es,fr`); só **adicionar linhas** (outras sessões mexem no CSV). O `label` da quest guarda a key.
- Sem contorno escuro uniforme: só subtons da cor da peça.
- Nomes: kits `Noturno` e `Conde`; arquivos do mundo Capitalizados (`Conde.png`), da HUD minúsculos (`conde.png`).
- Sheets: mundo 192×256 (grid 6×8, linhas = tags Idle,WALK,Atack,damage,arrow hit,indicador,Death,dash; quadros por linha `[3,4,5,6,3,2,4,4]`); `bow/*_back.png` e `quiver` 192×224; `bow/*_front.png` 160×64 (linha 0 ← Atack, 1 ← Death); HUD 858×66 (13 quadros 66×66; a moldura cobre a linha 0 de cada quadro).
- Penas/flechas brancas preservadas (pixel com menor canal ≥ 235 não é recolorido).

## Review Focus

- Save antigo com corpo `"Urban"` → carrega `Urban_Noturno` (migração), sem cair no Default. → teste na Task 1.
- Conta com a Urban liberada e o Noturno travado → corpo `Urban_Noturno` continua liberado. → teste na Task 1.
- Gola do Conde num corpo de outra skin, na HUD → cobre todo o contorno das máscaras (`cape/default.png`) nos 13 quadros, senão aparece o rosto cortado. → teste na Task 3.
- Morcego convertido pela Maldição → conta pro Conde e **não** conta pra Linked. → teste na Task 6.
- Morcego que já é aliado e morre (decaimento) → **não** conta como morcego eliminado pro Noturno. → teste na Task 6.

---

### Task 1: Corpo partilhado `Urban_Noturno`

**Files:**
- Rename (`git mv`): `assets/player/skin/Urban.png` → `skin/Urban_Noturno.png`; `assets/Hud/playerHud/head/urban.png` → `head/urban_noturno.png` (apagar os `.import` velhos; o editor regera)
- Modify: `scripts/systems/skin_loadout.gd` (`KIT_PART_OVERRIDE` ~l.56, `PART_NAME_MIGRATIONS` ~l.101)
- Test: `_dev/tests/test_skin_urban_noturno.gd`

**Interfaces:**
- Produces: peça de corpo `"Urban_Noturno"` usada pelos kits `Urban` e `Noturno`.

- [ ] **Step 1: Teste** `test_skin_urban_noturno.gd` (molde de `test_skin_pirata_quest.gd`, com backup/restore do `user://settings.cfg`):
  - `SkinLoadout._kits_using_shared_part("Urban_Noturno")` contém `"Urban"` e `"Noturno"`.
  - `SkinLoadout.KIT_PART_OVERRIDE["Urban"][&"body"] == "Urban_Noturno"` e o mesmo pro `"Noturno"`.
  - `SkinLoadout.PART_NAME_MIGRATIONS[&"body"]["Urban"] == "Urban_Noturno"`.
  - `SkinLoadout.find_part(&"body", "Urban_Noturno") != null` e `find_part(&"body", "Urban") == null`.
  - Gravar `[loadout] body="Urban"` no settings e checar `SkinLoadout.load_loadout()[&"body"].display_name == "Urban_Noturno"` (usar a seção/chave que `save_loadout` grava).
- [ ] **Step 2:** Rodar; esperado FAIL.
- [ ] **Step 3:** Renomear os 2 PNGs; adicionar `"Urban": {&"body": "Urban_Noturno"}` e `"Noturno": {&"body": "Urban_Noturno"}` no `KIT_PART_OVERRIDE` (comentário curto: corpo partilhado, mesmo motivo do Hawk_Destiny); `"Urban": "Urban_Noturno"` em `PART_NAME_MIGRATIONS[&"body"]`.
- [ ] **Step 4:** Rodar o teste novo + `test_skin_pirata_quest.gd`; esperado PASS.

### Task 2: Utilitários dos geradores + arte do Noturno

**Files:**
- Create: `_dev/ferramentas-skin/skin_gen_util.gd` (funções `static`)
- Create: `_dev/ferramentas-skin/gerar_skin_noturno.gd`
- Create: `_dev/ferramentas-skin/montar_aseprite_skin.gd` (generaliza `montar_aseprite_pirata.gd`; a da Pirata fica como está)
- Test: `_dev/tests/test_skins_morcego_aseprite.gd`
- Output: `assets/player/{legs,shirt,cape,hair,quiver}/Noturno.png`, `bow/Noturno_back.png`, `bow/Noturno_front.png`; HUD `assets/Hud/playerHud/{hair,cape,shirt}/noturno.png`; `assets/player/fullSkins/Noturno.aseprite`, `assets/Hud/playerHud/Noturno.aseprite`

**Interfaces:**
- Produces (`skin_gen_util.gd`):
  - `static func load_img(res_path: String) -> Image` (RGBA8)
  - `static func ramp_map(img: Image, ramp: PackedStringArray) -> Dictionary` — `{hex_origem: hex_destino}`: cores distintas opacas (menos as brancas, menor canal ≥ 235) ordenadas por luminância (0.299R+0.587G+0.114B), índice no ramp = `round(t*(n_ramp-1))`, com `t = i/(n_cores-1)`.
  - `static func recolor(img: Image, m: Dictionary) -> PackedStringArray` — aplica o mapa preservando alfa; devolve as cores não mapeadas (fora brancas e já-destino).
  - `static func eye_offset(body: Image, r: int, c: int, eye_hex: String, eye_ref: Vector2i) -> Variant` — igual ao da Pirata (null sem 2 olhos).
  - `static func stamp(sheet: Image, r: int, c: int, art: Array, colors: Dictionary, origin: Vector2i, off: Vector2i) -> void`
  - `static func strip_body_dupes(img: Image, body: Image) -> void`
  - `static func save_png(img: Image, res_path: String) -> Error`
- Produces: `montar_aseprite_skin.gd -- <Nome> <CorpoMundo> <cabeca_hud>` grava `fullSkins/<Nome>.aseprite` (camadas `Arco, Player Skin, Legs, Aljava, Shirt, Cape, Hair, Arco Front`; 8 tags) e `playerHud/<Nome>.aseprite` (`FUNDO, Rosto + Olho, Roupa, Mask, Cabelo, Borda`); não sobrescreve um `.aseprite` existente sem `-- force`.

- [ ] **Step 1: Teste** `test_skins_morcego_aseprite.gd` (lógica de `test_pirata_aseprite.gd`, em loop sobre `[["Noturno","Urban_Noturno","urban_noturno"],["Conde","Conde","conde"]]`; pula com aviso a skin cujo `.aseprite` ainda não existe): cada cel decodado bate **0px** com a sheet do slot no quadro correspondente (mundo e HUD). E um teste de `ramp_map`: imagem 3×1 com cores de luminância crescente + 1 branca, ramp de 3 → mapeia na ordem, branca fora do mapa.
- [ ] **Step 2:** Rodar; esperado FAIL (arquivos não existem / função não existe).
- [ ] **Step 3:** `skin_gen_util.gd` + `gerar_skin_noturno.gd`. Bases e ramps (do spec, iguais ao rascunho aprovado):
  - hair ← `hair/Hawk.png` → `["c8d0e0","e4e8f0"]`
  - cape ← `cape/Urban.png` → `["11152a","1e2644","34406a","5e6c96"]`
  - shirt ← `shirt/Hawk.png` → `["1a2038","2c3656","44507a","5e6c96"]`
  - legs ← `legs/Hawk.png` → `["11152a","1a2038","2c3656"]`
  - quiver ← `quiver/Sputnik_Warrior.png` → `["1a2038","2c3656","7d8aa6"]`
  - bow back/front ← `bow/Sputnik_Warrior_{back,front}.png` → `["3a4258","7d8aa6","c8d0e0"]`
  - HUD: `hair/hawk.png`, `cape/urban.png`, `shirt/hawk.png` com os mesmos ramps do slot.
  - `strip_body_dupes` contra `skin/Urban_Noturno.png`. Sai com exit 1 se `recolor` devolver cor não mapeada.
- [ ] **Step 4:** `montar_aseprite_skin.gd`; rodar `-- Noturno Urban_Noturno urban_noturno`.
- [ ] **Step 5:** Rodar o teste; esperado PASS pro Noturno (Conde pulado).

### Task 3: Arte do Conde

**Files:**
- Create: `_dev/ferramentas-skin/gerar_skin_conde.gd`
- Test: `_dev/tests/test_skin_conde_arte.gd`
- Output: `assets/player/{skin,legs,shirt,cape,hair,quiver}/Conde.png`, `bow/Conde_{back,front}.png`; HUD `assets/Hud/playerHud/{head,hair,cape,shirt}/conde.png`; `.aseprite` via `montar_aseprite_skin.gd -- Conde Conde conde`

**Interfaces:**
- Consumes: `skin_gen_util.gd` (Task 2).

- [ ] **Step 1: Teste** `test_skin_conde_arte.gd`:
  - Gola na HUD: pra cada quadro f de 0..12, todo pixel opaco de `cape/default.png` também é opaco em `cape/conde.png` (mesma posição).
  - Corpo: `skin/Conde.png` não tem nenhum pixel `#2a2d48` (olho virou `#c8283a`) e tem pixels `#c8283a` no idle 0.
  - Capa: ≥ 60% dos pixels opacos de `cape/Conde.png` são de `["0e0d16","1c1a2a","2e2b44"]` (preto domina, vinho só na borda/forro).
  - Nenhuma peça (`cape/shirt/hair/legs`) tem pixel idêntico (cor+posição) ao `skin/Conde.png`.
- [ ] **Step 2:** Rodar; esperado FAIL.
- [ ] **Step 3:** `gerar_skin_conde.gd`:
  - **Corpo** ← `skin/Default.png`: pele (`f6cdba`,`f0c6b5`,`d0908e` e o que mais aparecer) → rampa pálida fria `["a59cb0","d2ccd8","e4e0e8"]` por luminância; olho `2a2d48` → `c8283a`; tanga `ffffff` → `1c1a2a`.
  - **Cabeça HUD** ← `head/default.png`: pele → `["8a8096","a59cb0","c4bccc","d8d2de","ece8f0"]`; íris (pixels azulados) → `["5a0f1a","c8283a"]`; branco do olho fica.
  - **Cabelo** ← `hair/Skeleton.png` → `["0e0d16","1c1a2a","2e2b44","3e3a5a"]` + bico de viúva: 1 px de cabelo descendo no centro da testa, ancorado por `eye_offset` (âncora `EYE_REF = (15,13)` do idle 0). HUD ← `hair/skeleton.png`, mesmo ramp + bico no centro da testa.
  - **Capa** ← `cape/Sputnik_Warrior.png` (a máscara dela já cobre a boca = a gola erguida): escuros → preto-azulado, os 1–2 tons mais claros → vinho `["3a0e1e","5e1630"]`. **Pontas da gola** carimbadas por `eye_offset`: uma coluna de cada lado da cabeça (idle 0: x=11 e x=20, y=11..14), preto com o px de cima `8a2440`. HUD ← `cape/sputnik_warrior.png`, mesmas cores + pontas subindo dos dois lados do rosto.
  - **Camisa** ← `shirt/Gingerale.png` → `["14121e","2a2638","d8d0c0"]` (babado marfim, colete escuro) + broche-morcego por `eye_offset`: idle 0 `(14,18)=b8862e, (15,19)=e8c066, (16,18)=b8862e`. HUD ← `shirt/gingerale.png`, mesmo ramp + broche dourado de ~5 px no centro do peito.
  - **Pernas** ← `legs/Skeleton.png` → `["0e0d16","1c1a2a","2e2b44"]`.
  - **Arco** ← `bow/Red_Velvet_{Back,Front}.png` → `["1c1a2a","5a1a2a","b8862e","e8c066"]`; **aljava** ← `quiver/Red_Velvet.png` → `["1c1a2a","4a1428","7a1e3a","b8862e"]`.
  - Os quadros sem os 2 olhos (morte deitado / dash) ficam sem carimbo, como na Pirata; conferir um a um na folha da Task 4.
- [ ] **Step 4:** Rodar o gerador e `montar_aseprite_skin.gd -- Conde Conde conde`; rodar `test_skin_conde_arte.gd` e `test_skins_morcego_aseprite.gd`; esperado PASS nos dois (agora sem pular).

### Task 4: Folha de revisão + OK do Rafa (ponto de parada)

**Files:**
- Create: `_dev/ferramentas-skin/folha_revisao_morcego.gd` (molde `folha_revisao_pirata.gd`)
- Output: `_dev/conceitos-skin/2026-12-04-morcego-previa.png`

- [ ] **Step 1:** Folha com, pra cada skin, as 3 primeiras linhas de animação + morte + dash e o retrato da HUD do quadro 0 ampliado. Ao lado: Noturno × Bluey × Hawk × Urban; Conde × Destiny × Red_Velvet. Mais uma linha de misturas: gola do Conde em 3 corpos (Default, Urban_Noturno, Linked_Pink) na HUD.
- [ ] **Step 2:** Mostrar ao Rafa (`SendUserFile`) e **parar até ele aprovar**. Ajustes pedidos voltam pras Tasks 2/3 (regerar, rerodar os testes).

### Task 5: Quest do Noturno (50 morcegos)

**Files:**
- Modify: `scripts/player/player.gd` (var perto de `stats_dark_ball_kills` ~l.729; `notify_enemy_killed` ~l.6057)
- Modify: `scripts/ui/hud.gd` (`_collect_run_stats` ~l.2583)
- Modify: `scripts/systems/skin_loadout.gd` (`SKIN_QUESTS`, comentário de tipos ~l.126, `STAT_*`, `_is_quest_satisfied`, `_is_quest_satisfied_live`, `quest_progress_suffix`, `record_run`)
- Modify: `assets/i18n/translations.csv`
- Test: `_dev/tests/test_skin_noturno_quest.gd`

**Interfaces:**
- Produces: `player.stats_bat_kills: int`; run stat `"bat_kills"`; `SkinLoadout.STAT_BAT_KILLS = &"bat_kills_total"`; quest type `"bat_kills"`.

- [ ] **Step 1: Teste** `test_skin_noturno_quest.gd` (molde `test_skin_pirata_quest.gd`):
  - player `.new()`: `notify_enemy_killed(n)` com nó no grupo `"bat"` → `stats_bat_kills == 1`; nó no grupo `"monkey"` → continua 1; `null` → continua 1.
  - `SKIN_QUESTS["Noturno"] == {type:"bat_kills", value:50, label:"PLAYER_QUEST_NOTURNO", hidden:false}`; `STAT_BAT_KILLS == "bat_kills_total"`.
  - Com stat 0: `_is_quest_satisfied_live(q, {"bat_kills": 49})` false, `{"bat_kills": 50}` true.
  - `record_run({"bat_kills": 30})` 2× → stat 60, segunda volta contém `"Noturno"`, primeira não; `quest_progress_suffix(q)` termina em `"50 / 50"` (capado); depois de só a primeira, `"30 / 50"`.
  - Kit: `get_parts_by_skin_name("Noturno")` → body `Urban_Noturno`, legs/shirt/cape/hair/quiver/bow = `Noturno`.
- [ ] **Step 2:** Rodar; esperado FAIL.
- [ ] **Step 3:** Implementar pelo molde da Ghostly em todos os pontos listados em Files (contagem por qualquer fonte, soma entre runs). CSV: `PLAYER_QUEST_NOTURNO,Elimine 50 morcegos (eles saem do poço),Eliminate 50 bats (they come out of the well),Elimina 50 murciélagos (salen del pozo),Éliminez 50 chauves-souris (elles sortent du puits)`.
- [ ] **Step 4:** Rodar o teste; esperado PASS.

### Task 6: Quest do Conde (5 morcegos aliados) + morcego como aliado

**Files:**
- Modify: `scripts/skills/curse_ally_helper.gd` (`convert_to_ally`, perto do `notify_monkey_cursed` ~l.113)
- Modify: `scripts/player/player.gd` (`stats_bats_cursed` perto de `stats_monkeys_cursed` ~l.733; `notify_bat_cursed()` ao lado de `notify_monkey_cursed` ~l.6092)
- Modify: `scripts/ui/hud.gd`, `scripts/systems/skin_loadout.gd`, `assets/i18n/translations.csv` (mesmos pontos da Task 5)
- Modify (só se o teste mostrar que precisa): `scripts/enemies/bat_enemy.gd`
- Test: `_dev/tests/test_skin_conde_quest.gd`, `_dev/tests/test_bat_curse_ally.gd`

**Interfaces:**
- Consumes: kit `Conde` (Task 3).
- Produces: `player.notify_bat_cursed() -> void`, `player.stats_bats_cursed: int`; run stat `"bats_cursed"`; `SkinLoadout.STAT_BATS_CURSED = &"bats_cursed_total"`; quest type `"bats_cursed"`.

- [ ] **Step 1: Teste** `test_skin_conde_quest.gd` (mesmo molde da Task 5): `SKIN_QUESTS["Conde"] == {type:"bats_cursed", value:5, label:"PLAYER_QUEST_CONDE", hidden:false}`; `STAT_BATS_CURSED == "bats_cursed_total"`; live 4 false / 5 true; `record_run({"bats_cursed": 3})` 2× → stat 6, libera `"Conde"` na segunda; sufixo `"3 / 5"` depois da primeira; kit `Conde` com body `Conde` e as demais peças `Conde`.
- [ ] **Step 2: Teste** `test_bat_curse_ally.gd`: árvore com Node2D no grupo `"world"`; player falso (script inline) no grupo `"player"` em (0,0) com contadores `notify_bat_cursed`, `notify_monkey_cursed`, `notify_ally_made`, `notify_enemy_killed` e `curse_convert_chance() -> 1.0`; um Node2D no grupo `"enemy"` em (60,0); morcego de `scenes/enemies/bat_enemy.tscn` em (0,0). Depois de 1 frame, `CurseAllyHelper.convert_to_ally(bat)`:
  - `bat.is_in_group("curse_ally")` e `bat.is_curse_ally`;
  - `bats_cursed == 1`, `monkeys_cursed == 0`;
  - `bat._pick_target()` é o inimigo, não o player;
  - dano letal no morcego aliado → `notify_enemy_killed` do player falso **não** é chamado com ele.
- [ ] **Step 3:** Rodar os dois; esperado FAIL.
- [ ] **Step 4:** Implementar: em `convert_to_ally`, se `enemy.is_in_group("bat")` e o player tem `notify_bat_cursed` → chamar. O resto como na Task 5. CSV: `PLAYER_QUEST_CONDE,Transforme 5 morcegos em aliados,Turn 5 bats into allies,Convierte 5 murciélagos en aliados,Transformez 5 chauves-souris en alliés`. Se o morcego aliado falhar no teste (alvo ou kill), consertar o mínimo no `bat_enemy.gd`.
- [ ] **Step 5:** Rodar os dois; esperado PASS.

### Task 7: Fechamento

- [ ] **Step 1:** Gerar `.import` dos PNGs novos/renomeados: `Godot_console --headless --path . --import` (ou abrir o editor 1×). Conferir com `git status` que só aparecem `.import` dos arquivos novos.
- [ ] **Step 2:** Rodar todos os `_dev/tests/test_*.gd` que tocam skin/quest/aliado (`test_skin_*`, `test_skins_morcego_aseprite`, `test_bat_curse_ally`, `test_pirata_aseprite`) + o resto da pasta; esperado exit 0 em todos. Falha que já existia antes da mudança: registrar, não consertar.
- [ ] **Step 3:** Vídeo/print em jogo das duas skins (molde `video_pirata.gd`) e mostrar ao Rafa. Pedir pra ele conferir em jogo um morcego convertido pela Maldição.
- [ ] **Step 4:** Atualizar a memória `feature_conde_skin.md` (status, onde ficam os geradores, gotchas novos). Sem commit.
