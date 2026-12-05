# Base feminina + skin Maid — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Criar a base feminina (corpo com busto/cintura próprios + rosto feminino no retrato), uma Feminina padrão liberada e a skin Maid vendida na loja de pétalas por 350.

**Architecture:** `SkinPart` ganha `base` (`&"m"`/`&"f"`). Os slots de tronco (`body`, `shirt`, `legs`, `alfaja`) são escaneados por base (feminino em `assets/player/fem/<dir>/` e `assets/Hud/playerHud/fem/<dir>/`); `hair`, `cape`, `quiver`, `bow` continuam numa pasta só, compartilhados. A base salva vem do corpo do loadout (`[skin] base`). A tela de skins ganha um seletor Masculino/Feminino que filtra corpo/camisa/calça/kits. A arte é gerada por scripts Godot em `_dev/ferramentas-skin/` (molde das skins do morcego) e passa por **dois pontos de conferência com o Rafa** antes do código que depende dela seguir.

**Tech Stack:** Godot 4.6.2 / GDScript, testes headless `extends SceneTree`, geradores de pixel art em GDScript (`skin_gen_util.gd`), ffmpeg pra vídeo de revisão.

**Spec:** `docs/superpowers/specs/2026-12-04-skin-maid-base-feminina-design.md`

## Global Constraints

- Responder/escrever pro Rafa em pt-BR.
- **Não commitar nem subir versão** (`project.godot`) sem o Rafa pedir. Os passos "Commit" abaixo só rodam com o OK dele; commit por caminho explícito (o working tree tem arquivos de outras sessões).
- Todo texto visível vira key em `assets/i18n/translations.csv` com colunas `keys,pt_BR,en,es,fr`, lido com `tr()`.
- Layout das folhas no mundo: 192×256 (grid 6×8 de 32×32; linhas Idle/WALK/Atack/damage/arrow hit/indicador/Death/dash, quadros por linha `[3, 4, 5, 6, 3, 2, 4, 4]`); aljava e arco_back 192×224; arco_front 160×64. Retrato: 858×66 (13 quadros de 66×66).
- Corpo feminino: **cabeça, braços, mãos e pés idênticos ao masculino** — só o tronco muda. Rosto feminino do retrato: **mesmo contorno (alpha) da cabeça masculina**, só os traços internos mudam.
- Pixel art sem contorno escuro uniforme: só subtons da cor da peça.
- Testes: `timeout 90 /c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe --headless --path . -s "$PWD/_dev/tests/<teste>.gd"`. Teste que grava `user://settings.cfg` faz backup/restore dos bytes (molde: `_dev/tests/test_skin_conde_quest.gd`).
- PNG novo precisa de import antes de `load()` funcionar: `timeout 300 /c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe --headless --path . --import` (confirmar que os `.png.import` apareceram).
- Arquivos `.gd` são CRLF, UTF-8 sem BOM: editar com o Edit tool, nunca `Set-Content`.
- Sem python na máquina; ffmpeg existe.

## Review Focus

1. **Save antigo sem `[skin] base`** carrega como masculino, com o mesmo loadout de antes → teste em Task 2.
2. **Ir e voltar de base na tela** nunca deixa camisa/calça de uma base num corpo da outra; peças compartilhadas sobrevivem à troca → testes em Task 2 (`with_base`) e Task 4.
3. **Peças compartilhadas da Maid** (cabelo/capa/arco/aljava "Maid") ficam travadas até comprar, inclusive na base masculina, e o kit Maid não aparece na aba Kits masculina → testes em Task 6.
4. **Corpo/camisa/calça Feminina padrão e `Long_Hair` nunca travam** (não podem virar peça partilhada de um kit com quest) → teste em Task 2.
5. **Retrato da Maid sem máscara roxa** e retrato das skins masculinas idêntico ao de hoje → teste em Task 3 (caminhos) e Task 6 (capa transparente).

---

### Task 1: Arte da Feminina padrão (primeiro passe) + conferência do Rafa

**Files:**
- Create: `_dev/ferramentas-skin/gerar_skin_feminina.gd`
- Create: `_dev/ferramentas-skin/folha_revisao_feminina.gd`
- Create (gerados): `assets/player/fem/skin/Default.png`, `assets/player/fem/shirt/Default.png`, `assets/player/fem/legs/Default.png`, `assets/player/hair/Long_Hair.png`, `assets/Hud/playerHud/fem/head/default.png`, `assets/Hud/playerHud/fem/shirt/default.png`, `assets/Hud/playerHud/hair/long_hair.png`
- Create (revisão, não versionar): `_dev/conceitos-skin/2026-12-xx-feminina-*.png`
- Test: `_dev/tests/test_skin_feminina_arte.gd`

**Interfaces:**
- Consumes: `_dev/ferramentas-skin/skin_gen_util.gd` (`load_img`, `ramp_map`, `recolor`, `stamp`, `save_png`); fontes `assets/player/skin|shirt|legs|hair/Default.png`, `assets/Hud/playerHud/head|shirt|hair/default.png`.
- Produces: os 7 PNGs acima, com estes nomes exatos (Task 2 e 3 dependem deles).

- [ ] **Step 1: Escrever o teste de arte** `test_skin_feminina_arte.gd` (lê PNGs com `Image.load_from_file`, não precisa de import):
  - tamanhos: `fem/skin|shirt|legs/Default.png` e `hair/Long_Hair.png` = 192×256; `fem/head/default.png`, `fem/shirt/default.png`, `hair/long_hair.png` = 858×66.
  - `test_fem_body_only_torso_differs`: pra cada um dos 48 quadros, todo pixel em que `fem/skin/Default` difere de `skin/Default` está a ≤1px (Chebyshev) de um pixel opaco de `shirt/Default.png` (masculina) no mesmo quadro — cabeça/braços/pés idênticos.
  - `test_fem_body_has_shape`: no idle quadro 0 a diferença entre os corpos é ≥ 2 pixels (o toque feminino existe).
  - `test_bust_covered_by_fem_shirt`: todo pixel opaco em `fem/skin/Default` e transparente em `skin/Default` é opaco em `fem/shirt/Default`, em todos os quadros (nada de pele vazando).
  - `test_fem_head_same_contour`: máscara alpha (a>0.5) de `fem/head/default.png` == a de `head/default.png`, nos 13 quadros.
- [ ] **Step 2: Rodar o teste** → FAIL (arquivos não existem).
- [ ] **Step 3: Escrever `gerar_skin_feminina.gd`** (molde `gerar_skin_conde.gd`; falha com exit 1 se sobrar cor de origem sem mapeamento):
  - **Corpo:** cópia de `skin/Default.png` mudando só o tronco. O sprite é visto **de frente** (tronco nas linhas 17–23 do idle, x 12–20), então "busto 1px pra frente, barriga 1px pra trás" vira forma no peito + cintura afinando. Gerar **duas variantes** pra o Rafa escolher: **V1** silhueta (peito 1px mais largo nas linhas do busto, cintura 1px mais estreita de cada lado nas linhas 21–22) e **V2** volume (sombra/realce marcando o busto com o contorno inalterado, cintura 1px mais estreita). Salvar a V1 como `fem/skin/Default.png` e a V2 como `_dev/conceitos-skin/…-corpo-v2.png`. Aplicar a mesma regra em todos os quadros, seguindo o tronco (inclusive a morte deitada e o dash).
  - **Camisa/calça:** `shirt/Default.png` e `legs/Default.png` redesenhadas pra cobrir o tronco novo (mesmas cores).
  - **`Long_Hair`:** cabelo comprido caindo atrás dos ombros, cor do cabelo Default, mundo + retrato.
  - **Rosto do retrato:** a partir de `head/default.png`: cílios (1–2px escuros no canto de fora do olho), sobrancelha mais fina e arqueada, íris igual ou 1px maior. Contorno intocado.
  - **Camisa do retrato:** `playerHud/shirt/default.png` ajustada ao colo feminino.
- [ ] **Step 4: Rodar o gerador e o teste** → `PASS` em todos.
- [ ] **Step 5: Escrever `folha_revisao_feminina.gd`** (molde `folha_revisao_morcego.gd`), gerando em `_dev/conceitos-skin/`: (a) mundo ×8, masculino vs feminino V1 vs V2 lado a lado em idle/walk/attack; (b) retrato ×6 do rosto feminino sozinho e com os cabelos/máscaras `Default`, `Pirata`, `Conde`, `Bluey_Ghostly`, `long_hair`.
- [ ] **Step 6: Mostrar as folhas pro Rafa (SendUserFile) e PARAR** até ele aprovar o rosto e escolher V1/V2. Ajustar o gerador e repetir os Steps 4–6 até aprovar. Se ele escolher a V2, ela vira `fem/skin/Default.png`.
- [ ] **Step 7: Importar** (`--import`, ver Global Constraints) e montar as fontes `.aseprite`: estender `montar_aseprite_skin.gd` pra aceitar a flag `fem` em qualquer posição dos args (lê corpo/camisa/calça de `assets/player/fem/` e cabeça/camisa do retrato de `playerHud/fem/`), e rodar `-- Feminina Default default fem` → `assets/player/fullSkins/Feminina.aseprite` e `assets/Hud/playerHud/Feminina.aseprite`.
- [ ] **Step 8: Commit (só com OK do Rafa)** — gerador, folha, teste, PNGs + `.import`, `.aseprite`.

### Task 2: Base no SkinLoadout

**Files:**
- Modify: `scripts/systems/skin_part.gd` (campo `base`)
- Modify: `scripts/systems/skin_loadout.gd`
- Modify: `assets/player/SKIN_SYSTEM.md` (seção curta "Base feminina")
- Test: `_dev/tests/test_skin_base_loadout.gd`

**Interfaces:**
- Consumes: PNGs femininos da Task 1.
- Produces (todos `static` em `SkinLoadout`):
  - `@export var base: StringName = &""` em `SkinPart` — `&"m"`/`&"f"` nas peças de tronco, `&""` nas compartilhadas.
  - `const BASE_M := &"m"`, `const BASE_F := &"f"`, `const PER_BASE_SLOTS: Array[StringName] = [&"body", &"legs", &"shirt", &"alfaja"]`.
  - `slot_dir_path(slot: StringName, base: StringName) -> String` — `res://assets/player/<dir>`, ou `res://assets/player/fem/<dir>` pra slot de tronco na base F.
  - `scan_available_parts(base: StringName = BASE_M) -> Dictionary` (assinatura antiga continua valendo = masculino).
  - `load_base() -> StringName` — lê `[skin] base`; ausente/inválido → `BASE_M`.
  - `load_loadout() -> Dictionary` — escaneia a base salva; se a base F não tiver corpo, cai pra M.
  - `save_loadout(loadout: Dictionary) -> void` — grava também `[skin] base = loadout_base(loadout)`.
  - `loadout_base(loadout: Dictionary) -> StringName` — base do corpo, `BASE_M` se nulo/vazio.
  - `default_loadout(base: StringName) -> Dictionary` (vira público o `_build_default_loadout`, agora por base).
  - `with_base(loadout: Dictionary, base: StringName) -> Dictionary` — cópia com os `PER_BASE_SLOTS` trocados pelos de `default_loadout(base)`; slots compartilhados mantidos.
  - `kit_base(kit_name: String) -> StringName` — `BASE_F` se algum slot de tronco em `assets/player/fem/` tem peça com esse nome e o nome não é `"Default"`; senão `BASE_M`.
  - `get_parts_by_skin_name(skin_name: String, base: StringName = &"") -> Dictionary` — `&""` = `kit_base(skin_name)`; overrides da base F em `KIT_PART_OVERRIDE_F := {"Default": {&"hair": "Long_Hair"}}`.
  - `kit_preview_parts(skin_name: String, base: StringName = &"") -> Dictionary` — peças do kit + `default_loadout(base)` nos slots que o kit não cobre.
  - `DEFAULT_PREFERENCES_BY_BASE` — M = o `DEFAULT_PREFERENCES` atual; F = igual, mas `hair: "Long_Hair"`.

- [ ] **Step 1: Escrever `test_skin_base_loadout.gd`** (backup/restore do settings.cfg):
  - `scan_available_parts(BASE_F)[&"body"]` tem `Default` com `base == BASE_F`; `[&"hair"]` tem os mesmos nomes de `scan_available_parts(BASE_M)[&"hair"]` (compartilhado), incluindo `Long_Hair`.
  - `test_old_save_is_male`: settings com `[skin]` sem `base` e `shirt="Pirata"` → `load_base() == BASE_M` e `load_loadout()[&"shirt"].display_name == "Pirata"`.
  - `test_save_roundtrip_female`: `save_loadout(default_loadout(BASE_F))` → `load_base() == BASE_F`, corpo `base == BASE_F`, cabelo `Long_Hair`.
  - `test_invalid_base`: `[skin] base="x"` → `BASE_M`.
  - `test_with_base_keeps_shared`: loadout M com cabelo `Pirata` e camisa `Pirata` → `with_base(l, BASE_F)`: cabelo `Pirata`, camisa `Default` com `base == BASE_F`; e de volta `with_base(…, BASE_M)` → camisa `Default` com `base == BASE_M`.
  - `test_fem_default_never_locked`: nenhum de `Default`(F)/`Long_Hair` está em `SKIN_QUESTS`, e `_kits_using_shared_part("Long_Hair")` é vazio.
  - `test_kit_base`: `kit_base("Pirata") == BASE_M`, `kit_base("Default") == BASE_M`; `kit_preview_parts("Default", BASE_F)[&"hair"].display_name == "Long_Hair"`.
- [ ] **Step 2: Rodar** → FAIL.
- [ ] **Step 3: Implementar** as interfaces acima em `skin_part.gd`/`skin_loadout.gd`. `scan` marca `part.base` nas peças de tronco; `is_unlocked` não muda.
- [ ] **Step 4: Rodar o teste novo + `test_skin_urban_noturno`, `test_skin_conde_quest`, `test_skin_pirata_quest`** → PASS (nada de masculino quebrou).
- [ ] **Step 5: Commit (só com OK do Rafa).**

### Task 3: Retrato do HUD por base

**Files:**
- Modify: `scripts/ui/shop_player_face.gd`
- Test: `_dev/tests/test_shop_face_base.gd`

**Interfaces:**
- Consumes: `SkinPart.base`, `SkinLoadout.BASE_F`.
- Produces: `static func resolve_texture_path(dir_name: String, part: SkinPart) -> String` — pra `dir_name` em `["head", "shirt"]` e `part.base == BASE_F`, procura em `res://assets/Hud/playerHud/fem/<dir>/<nome lower>.png` e cai pra `fem/<dir>/default.png`; o resto segue a regra de hoje. `_resolve_texture` passa a usar essa função.

- [ ] **Step 1: Teste** — corpo `Default` F → `.../fem/head/default.png`; camisa `Default` F → `.../fem/shirt/default.png`; corpo `Default` M → `.../head/default.png`; cabelo `Long_Hair` → `.../hair/long_hair.png`; capa `Pirata` → `.../cape/pirata.png` (inalterado).
- [ ] **Step 2: Rodar** → FAIL.
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar** → PASS.
- [ ] **Step 5: Commit (só com OK do Rafa).**

### Task 4: Seletor Masculino/Feminino na tela de skins

**Files:**
- Modify: `scripts/ui/skin_select.gd`
- Modify: `assets/i18n/translations.csv`
- Test: `_dev/tests/test_skin_select_base.gd`

**Interfaces:**
- Consumes: `SkinLoadout.load_base`, `scan_available_parts(base)`, `with_base`, `kit_base`, `get_parts_by_skin_name(name, base)`.
- Produces: em `skin_select.gd`, `var _base: StringName` e `func _set_base(base: StringName) -> void`; barra de base criada por código (`_build_base_bar()`) como primeiro filho de `EditSection`, acima de `Tabs`, com o mesmo estilo dos botões de aba.

- [ ] **Step 1: Teste** (instancia `scenes/ui/skin_select.tscn` na root, espera 1 frame, backup/restore do settings):
  - abre com `_base == SkinLoadout.load_base()`.
  - `_set_base(BASE_F)`: `_current[&"body"].base == BASE_F`, `_current[&"shirt"].base == BASE_F`, cabelo igual ao de antes da troca; `_list_available_kits()` contém `"Default"` e não contém `"Pirata"`.
  - `_set_base(BASE_M)`: corpo `base == BASE_M`; `_list_available_kits()` contém `"Pirata"`.
  - aba Corpo na base F só lista peças `base == BASE_F`.
- [ ] **Step 2: Rodar** → FAIL.
- [ ] **Step 3: Implementar.** `_ready` lê `_base`; `_available = scan_available_parts(_base)`. `_set_base`: se mudou, `_current = SkinLoadout.with_base(_current, base)`, reescaneia, reconstrói abas/cards, preview, retrato e indicador de lock. `_list_available_kits` só lista kits com `kit_base(n) == _base` (o `"Default"` vale nas duas). `_make_kit_card`/`_on_kit_picked` passam `_base` pro `get_parts_by_skin_name`. Botão da base ativa com a cor amarela das abas ativas.
- [ ] **Step 4: Keys no CSV:** `PLAYER_BASE_MALE` = `Masculino,Male,Masculino,Masculin`; `PLAYER_BASE_FEMALE` = `Feminino,Female,Femenino,Féminin`.
- [ ] **Step 5: Rodar** → PASS. Abrir a tela de skins no jogo (ou screenshot via cena) e conferir que a barra cabe sem empurrar os cards pra fora.
- [ ] **Step 6: Commit (só com OK do Rafa).**

### Task 5: Arte da Maid + conferência do Rafa

**Files:**
- Create: `_dev/ferramentas-skin/gerar_skin_maid.gd`
- Modify: `_dev/ferramentas-skin/folha_revisao_feminina.gd` (modo `maid`)
- Create (gerados): mundo `assets/player/fem/shirt/Maid.png`, `assets/player/fem/legs/Maid.png`, `assets/player/hair/Maid.png`, `assets/player/cape/Maid.png` (transparente), `assets/player/quiver/Maid.png`, `assets/player/bow/Maid_front.png`, `assets/player/bow/Maid_back.png`; retrato `assets/Hud/playerHud/fem/shirt/maid.png`, `assets/Hud/playerHud/hair/maid.png`, `assets/Hud/playerHud/cape/maid.png` (transparente)
- Test: `_dev/tests/test_skin_maid_arte.gd`

**Interfaces:**
- Consumes: corpo feminino aprovado na Task 1; `skin_gen_util.gd`.
- Produces: os 10 PNGs acima, kit `Maid` (sem corpo próprio: usa o corpo feminino `Default`).

- [ ] **Step 1: Teste de arte:** tamanhos (camisa/calça/cabelo/capa 192×256; aljava e arco_back 192×224; arco_front 160×64; retrato 858×66); capa do mundo e do retrato 100% transparentes; `test_bust_covered_by_maid_shirt` (mesma regra da Task 1 com `fem/shirt/Maid`); camisa/calça Maid não pintam pixel fora de `fem/skin/Default` dilatado 2px (sem vão nem sobra solta), exceto a saia, que pode passar até 3px pra cada lado.
- [ ] **Step 2: Rodar** → FAIL.
- [ ] **Step 3: Escrever `gerar_skin_maid.gd`.** Paleta de partida: vestido `#16151c` `#24222e` `#36334a`; avental/babado `#e8e4ec` `#c9c4d4` `#a7a1b6`; óculos `#7a3fb8` `#a46ae0`; arco preto com pontas brancas, aljava preta com faixa de babado branca. Peças: **camisa** = corpete preto + avental branco + babados nos ombros/gola; **calça** = saia preta até o joelho com barra de babado + meias escuras, a saia acompanhando walk/attack/death (deitada)/dash quadro a quadro; **cabelo** = cabelo preto-azulado preso + tiara de babado branca + óculos roxo (no mundo, 1–2px roxos na linha do olho, y≈13); retrato com os mesmos elementos (a tiara e o óculos ficam no cabelo do retrato).
- [ ] **Step 4: Rodar gerador e teste** → PASS.
- [ ] **Step 5: Folha de revisão** (mundo ×8 nas 8 animações + retrato ×6) e **vídeo** curto em jogo (`video_skin.gd -- Maid game zoom`, se ele já montar o kit pela base; senão, só a folha). Mostrar pro Rafa e **PARAR** até aprovar; iterar.
- [ ] **Step 6: Importar** (`--import`) e montar `.aseprite`: `montar_aseprite_skin.gd -- Maid Default default fem` → `fullSkins/Maid.aseprite` e `playerHud/Maid.aseprite`.
- [ ] **Step 7: Commit (só com OK do Rafa).**

### Task 6: Maid no jogo — loja de pétalas, desbloqueio e telas que montam kit

**Files:**
- Modify: `scripts/systems/skin_loadout.gd` (`SKIN_QUESTS["Maid"]`)
- Modify: `scripts/ui/loja_petalas.gd` (catálogo + `_parts_for`)
- Modify: `scripts/ui/skin_unlock_toast.gd`, `scripts/ui/hud.gd` (painel de unlock ~l.2105)
- Modify: `assets/i18n/translations.csv`
- Test: `_dev/tests/test_skin_maid_quest.gd`

**Interfaces:**
- Consumes: `kit_base`, `kit_preview_parts`, `is_skin_purchased`, `mark_skin_purchased`.
- Produces: kit `Maid` com quest `{"type": "shop_petals", "value": 1, "label": "PLAYER_QUEST_SHOP_PETALS", "hidden": false}`; entrada de catálogo `{"cat": "skins", "kind": "skin", "id": "Maid", "price": 350, "desc": "LOJA_DESC_MAID"}` logo após a World_Cup.

- [ ] **Step 1: Teste** (backup/restore):
  - `kit_base("Maid") == BASE_F`; `kit_preview_parts("Maid")[&"body"].base == BASE_F` e `display_name == "Default"`; `[&"cape"].display_name == "Maid"`.
  - sem compra: `is_kit_unlocked("Maid") == false` e `is_unlocked` falso pras peças `Maid` de cabelo, capa, arco, aljava, camisa e calça (vale também na base M).
  - `mark_skin_purchased("Maid")` → tudo acima liberado.
  - na base M, a lista de kits da tela de skins não tem `"Maid"`; o cabelo `Maid` aparece (travado) na aba Cabelo das duas bases.
  - o catálogo da loja tem `Maid` com preço 350, igual ao da `World_Cup`.
- [ ] **Step 2: Rodar** → FAIL.
- [ ] **Step 3: Implementar:** quest, catálogo; `loja_petalas._parts_for` (kind skin), o toast e o painel do `hud.gd` passam a usar `SkinLoadout.kit_preview_parts(nome)` em vez de `get_parts_by_skin_name(nome)`, pra a Maid aparecer no corpo feminino (e kits masculinos com o Default nos slots que não cobrem).
- [ ] **Step 4: Key no CSV:** `LOJA_DESC_MAID` = `Skin de empregada com avental e tiara de babados,Maid skin with a ruffled apron and headband,Skin de sirvienta con delantal y diadema de volantes,Apparence de soubrette avec tablier et serre-tête à volants`.
- [ ] **Step 5: Rodar** o teste novo + os das Tasks 2–4 → PASS.
- [ ] **Step 6: Commit (só com OK do Rafa).**

### Task 7: Verificação final e memória

- [ ] **Step 1:** Rodar todos os testes `test_skin_*`, `test_shop_face_base`, `test_skin_select_base` → PASS. Conferir que o `settings.cfg` do APPDATA ficou igual ao de antes (hash antes/depois).
- [ ] **Step 2:** Pedir ao Rafa pra testar no jogo: trocar de base, comprar a Maid na loja (dev pode marcar compra), jogar uma wave com a Maid (dash, morte) e ver o retrato na loja da wave.
- [ ] **Step 3:** Memória `feature_maid_base_feminina.md` + linha no `MEMORY.md`: estrutura `fem/`, slots por base vs compartilhados, como criar a próxima feminina (só arte em `fem/` + quest), geradores e testes.
- [ ] **Step 4:** Commit final (só com OK do Rafa), por caminho explícito.
