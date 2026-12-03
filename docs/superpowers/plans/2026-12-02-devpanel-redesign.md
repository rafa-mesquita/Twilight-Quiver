# DevPanel repaginado — Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Trocar o DevPanel atual (3 barras + sanfonas) por um painel lateral com abas
Build / Inimigos / Waves / Mundo / ⚙, com busca, filtros, nível clicável, regras da loja e troca.

**Architecture:** A lógica pura (catálogo, grupos, travas, snapshot de troca, busca) fica num
`DevCatalog` estático e testável. As ações no jogo (spawn, waves, loja, toggles, recarregar)
saem do `dev_panel.gd` atual para `DevActions`. A aba Build é um Control próprio
(`DevBuildTab`) que só desenha e emite sinais. O `dev_panel.gd` vira a casca: monta abas,
liga sinais, trata F1/Z/pausa e o fluxo de recarregar. A UI é montada em código. A `.tscn`
fica só com a raiz.

**Tech Stack:** Godot 4.6.2, GDScript, testes headless `extends SceneTree`.

**Spec:** [docs/superpowers/specs/2026-12-02-devpanel-redesign-design.md](../specs/2026-12-02-devpanel-redesign-design.md)

## Global Constraints

- Godot exe: `G=/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe`. Teste:
  `"$G" --headless --path . -s "$PWD/_dev/tests/<arquivo>.gd"`. Passa quando imprime `FAILURES: 0`.
  O worktree já foi importado uma vez (`--headless --import`). Se der erro de recurso, rode o import de novo.
- **Sem commits** até o Rafa pedir. Os passos "Checkpoint" só rodam os testes.
- **Nunca** dar `git add` em `*.import`. O import do worktree mexeu em vários deles, e eles voltam
  com `git checkout -- '*.import'` na Task 7.
- Todo texto visível passa por `tr()`. Keys novas com prefixo `DEV_` em `assets/i18n/translations.csv`
  (colunas `keys,pt_BR,en,es,fr`, as 4 preenchidas). Nomes e descrições de upgrade, aliado e
  estrutura reusam as keys da loja.
- Não tocar em `scripts/ui/main_menu.gd`, na tela de morte do `hud.gd` nem nos campos de bloqueio do `GameState`.
  Ler `GameState.dev_godmode`, `dev_clock_always_drop`, `dev_force_joker_next_shop`,
  `dev_force_roulette_next_shop` e `pending_respawn_upgrades` (já existem) é ok.
- O estado que sobrevive ao recarregar a run fica em `static var` do `dev_panel.gd`
  (aba ativa, ignorar regras, variante do rastro, ordem dos aliados).
- O painel fica à direita, à esquerda da `UpgradeColumn` do HUD: `offset_right = -100`,
  largura 600 (`offset_left = -700`), topo 32, base -32. O `layer = 100` continua.
  Fonte `res://font/Silver.ttf`. Paleta: fundo `#12101cF2`, borda `#5b4f8a`, aba ativa `#7a5cd6`,
  destaque `#d9a441`, linha `#221e33`.
- Bloqueado (🔒) = `modulate.a = 0.45`. Ele continua clicável, porque o clique faz a troca.

## Review Focus

1. **Digitar na busca não pode mover, dashar ou atirar** (o player lê o movimento por polling `Input`):
   com a busca em foco, a árvore pausa e o painel roda em `PROCESS_MODE_ALWAYS`. Se a árvore já
   estava pausada (loja aberta), o painel não despausa ao sair. Teste na Task 5.
2. **Clique no painel não pode disparar flecha**: o fundo do painel usa `MOUSE_FILTER_STOP`. Teste na Task 5.
3. **Z com a busca em foco digita "z" e não reaplica**: `_z_enabled()` retorna falso com a busca em foco. Teste na Task 5.
4. **Rastro do Fogo depois de recarregar**: a variante salva é reaplicada só se o Fogo voltar no nível 2–3.
   Ela é ignorada se o Fogo sumiu ou está no 4 (`player.gd:5253` reseta a variante no `_remove_elemental`).
   Teste na Task 5.
5. **Trocar aliado sem histórico** (os aliados vieram de um snapshot e `pet_order` está vazio): sai o
   último aliado possuído na ordem do catálogo. Teste na Task 1.

---

### Task 1: `DevCatalog` — dados e lógica pura

**Files:**
- Modify: `scripts/ui/wave_shop.gd`: `_get_upgrade_descs_array` (~l.1389), `_get_upgrade_desc` (~l.1428)
  e `_augment_title_for` (~l.4228) viram `static func`. O corpo só usa `const`. As chamadas existentes continuam iguais.
- Create: `scripts/ui/dev/dev_catalog.gd`
- Test: `_dev/tests/test_dev_catalog.gd`

**Interfaces (Produces):** `class_name DevCatalog extends RefCounted`, com
`const _Shop = preload("res://scripts/ui/wave_shop.gd")`.
- `const GROUPS: Array[Dictionary]`, na ordem
  `{id, label_key, exclusive_hint: bool, ids: Array[String]}`:
  - `status` / `DEV_GROUP_STATUS` / false / `damage, hp, armor, attack_speed, move_speed`
  - `elemental` / `SHOP_UPG_CAT_ELEMENTAL` / true / `fire_arrow, curse_arrow, chain_lightning, ice_arrow, stone_arrow, tide_arrow`
  - `arrow_mod` / `SHOP_UPG_CAT_ARROW_MOD` / true / `perfuracao, ricochet_arrow, spectral_arrow`
  - `volley` / `SHOP_UPG_CAT_ARROW_VOLLEY` / true / `multi_arrow, double_arrows`
  - `mobility` / `SHOP_UPG_CAT_MOBILITY` / true / `dash, esquivando, fenda, adrenalina`
  - `other` / `DEV_GROUP_OTHER` / false / `graviton, repulsor, boomerang, critical_chance, tiger_claws, gold_magnet, life_steal`
  - `allies` / `DEV_GROUP_ALLIES` / false / `claudio_druida, leno, tilisko, capivara_joe, ting, mini_mago, arbusto`
  - `structures` / `DEV_GROUP_STRUCTURES` / false / ids de `StructureCatalog.ENTRIES`, montados em `static func groups() -> Array[Dictionary]`
- `const ENEMIES: Array[Dictionary]` = `{type, label_key}` para `monkey`/`DEV_ENEMY_MONKEY`, `mage`,
  `summoner_mage`, `stone_cube`, `fire_mage`, `ice_mage`, `electric_mage`, `dark_ball`, `insect`
  (keys `DEV_ENEMY_*`).
- `static func groups() -> Array[Dictionary]`: GROUPS com o grupo de estruturas preenchido.
- `static func upgrade_ids() -> Array[String]`: todos os ids que não são estrutura (status, upgrades e aliados), na ordem dos grupos.
- `static func kind(id: String) -> String`: `"status" | "upgrade" | "ally" | "structure"`.
- `static func max_level(id: String) -> int`: status → 0 (sem teto); estrutura → `Structure.MAX_LEVEL`; resto → 4.
- `static func title_key(id: String) -> String`: estrutura → `StructureCatalog.by_id(id)["name"]`; resto → `_Shop._augment_title_for(id)`.
- `static func desc_key(id: String, target_level: int) -> String`: estrutura → `["desc"]`;
  `claudio_druida` → `"SHOP_CD_DESC_%d" % clampi(target_level,1,4)`; resto → `_Shop._get_upgrade_desc(id, target_level)`.
- `static func exclusive_group(id: String) -> Array`: o grupo de `_Shop.EXCLUSIVE_PAIRS` que contém o id, ou `[]`.
- `static func lock_reason(id: String, levels: Dictionary, pet_cap: int) -> Dictionary`:
  - `{}` quando está livre;
  - `{"type":"exclusive","owner": <id do grupo com nível > 0>}`;
  - `{"type":"pet_cap","cap": pet_cap}` quando `kind == "ally"`, o nível do id é 0 e os aliados distintos com nível > 0 são `>= pet_cap`.
  - Item que o player já tem (nível > 0) nunca fica travado.
- `static func swap_snapshot(levels: Dictionary, id: String, level: int, enforce_rules: bool, pet_cap: int, pet_order: Array) -> Dictionary`:
  - copia `levels` sem entradas ≤ 0 e sem estruturas, e seta `id = level` (0 remove);
  - se `enforce_rules`: remove os outros ids do grupo exclusivo de `id`;
  - se `kind(id) == "ally"` e os aliados distintos passam de `pet_cap`, remove o último de
    `pet_order` que ainda está no snapshot e não é `id`; com `pet_order` vazio, o último na ordem do grupo `allies`.
- `static func click_target(current: int, clicked: int) -> int`: `clicked == current` → `current - 1`; senão `clicked`.
- `static func normalize(s: String) -> String`: minúsculas, sem acento (á→a, ç→c, ã→a, é→e, ê→e, í→i, ó→o, ô→o, õ→o, ú→u).
- `static func matches(display_name: String, query: String) -> bool`: `normalize(query).strip_edges()` vazio → true; senão substring em `normalize(display_name)`.

- [ ] **Step 1: Escrever o teste** `_dev/tests/test_dev_catalog.gd` (padrão `check()` + `FAILURES:` de `test_repulsor_integration.gd`):
  - `dev_panel.gd._ALL_UPGRADE_IDS` ⊆ `DevCatalog.upgrade_ids()` e vice-versa (os conjuntos são iguais).
  - `kind("hp") == "status"`, `kind("leno") == "ally"`, `kind("arrow_tower") == "structure"`, `max_level("damage") == 0`, `max_level("arrow_tower") == 3`, `max_level("fenda") == 4`.
  - `lock_reason("curse_arrow", {"fire_arrow":2}, 2) == {"type":"exclusive","owner":"fire_arrow"}`.
  - `lock_reason("fire_arrow", {"fire_arrow":2}, 2) == {}`.
  - `lock_reason("repulsor", {"graviton":1}, 2).type == "exclusive"`.
  - `lock_reason("ting", {"leno":1,"tilisko":2}, 2) == {"type":"pet_cap","cap":2}`. Com `pet_cap` 3, `{}`.
  - `swap_snapshot({"fire_arrow":2,"multi_arrow":3}, "curse_arrow", 3, true, 2, []) == {"multi_arrow":3,"curse_arrow":3}`.
  - Com `enforce_rules=false`, o mesmo snapshot mantém `fire_arrow:2`.
  - `swap_snapshot({"leno":1,"tilisko":2}, "ting", 1, true, 2, ["tilisko","leno"])` remove `leno` e fica com `{tilisko:2, ting:1}`.
  - Com `pet_order` `[]`, remove `tilisko` (o último na ordem do grupo, que é `leno, tilisko`).
  - `swap_snapshot({"damage":3}, "damage", 2, true, 2, []) == {"damage":2}`. Com level 0, o resultado é `{}`.
  - `click_target(2,2) == 1`, `click_target(1,1) == 0`, `click_target(0,3) == 3`, `click_target(3,1) == 1`.
  - `matches("Fúria da Maré", "furia") == true`, `matches("Flecha de Fogo", "FOGO") == true`, `matches("Dano", "fogo") == false`, `matches("x", "  ") == true`.
  - `title_key("hp") == "SHOP_HP_TITLE"`, `title_key("arrow_tower") == "SHOP_TOWER_NAME"`, `desc_key("claudio_druida", 2) == "SHOP_CD_DESC_2"`, `desc_key("fire_arrow", 1) != ""`.
- [ ] **Step 2: Rodar e ver falhar** (DevCatalog não existe).
- [ ] **Step 3: Tornar estáticos os 3 helpers do `wave_shop.gd` e criar `dev_catalog.gd`** com as assinaturas acima.
- [ ] **Step 4: Rodar `test_dev_catalog.gd` e `test_repulsor_integration.gd`**: `FAILURES: 0` nos dois (o segundo garante que a loja não quebrou).
- [ ] **Step 5: Checkpoint**: testes verdes, sem commit.

### Task 2: Textos `DEV_*` no CSV

**Files:**
- Modify: `assets/i18n/translations.csv` (keys no fim do arquivo, em bloco)
- Test: `_dev/tests/test_dev_i18n.gd`

Keys e texto pt_BR. Escreva en/es/fr como tradução natural. O `%s`/`%d` fica igual nas 4 colunas.
Textos com vírgula vão entre aspas duplas.

| key | pt_BR |
|---|---|
| DEV_TITLE | MODO DEV |
| DEV_HIDE_HINT | F1 esconde |
| DEV_TAB_BUILD / _ENEMIES / _WAVES / _WORLD / _ADVANCED | Build / Inimigos / Waves / Mundo / ⚙ Avançado |
| DEV_SEARCH_PLACEHOLDER | Buscar upgrade, aliado ou estrutura… |
| DEV_FILTER_ALL | Todos |
| DEV_GROUP_STATUS / _OTHER / _ALLIES / _STRUCTURES | Status / Outros / Aliados / Estruturas |
| DEV_ONE_PER_RUN | só 1 por run |
| DEV_LOCK_EXCLUSIVE | Só 1 por run: você já tem %s. Clique pra trocar. |
| DEV_LOCK_PET_CAP | Limite de aliados: %d. Clique pra trocar. |
| DEV_LEVEL_DOWN_HINT | Clicar no nível atual ou num menor reinicia a run. |
| DEV_STRUCT_NO_DOWN | Estruturas não baixam de nível. |
| DEV_FIRE_TRAIL | Rastro: |
| DEV_FIRE_TRAIL_PLAYER / _ARROW | player / flecha |
| DEV_BUILD_EMPTY | Build vazia |
| DEV_Z_HINT | Z repete o último |
| DEV_RESET_BUILD | Zerar build |
| DEV_QTY | Quantos: |
| DEV_ENEMY_MONKEY … _INSECT | Macaco, Mago, Mago invocador, Cubo de pedra, Mago de fogo, Mago de gelo, Mago elétrico, Dark Ball, Inseto |
| DEV_CLEAR_ENEMIES | Limpar inimigos |
| DEV_GO_TO_WAVE | Ir pra wave |
| DEV_GO | ▶ Ir |
| DEV_SHORTCUTS | Atalhos |
| DEV_WAVE_1 | Wave 1 |
| DEV_BOSS_N | Boss %d |
| DEV_FINISH_WAVE | ⏭ Encerrar wave (vai pra loja) |
| DEV_GODMODE | Vida infinita |
| DEV_CLOCK_100 | Relógio 100% |
| DEV_ADD_GOLD | +50 ouro |
| DEV_HEAL | Curar |
| DEV_SHOP | Loja |
| DEV_SHOP_OPEN / _JOKER / _ROULETTE / _STRUCTURES / _FREE_STRUCT | Abrir / c/ Coringa / c/ Roleta / c/ Estruturas / Estrutura grátis (wave 7) |
| DEV_TIME_OF_DAY | Hora do dia |
| DEV_DAY_AFTERNOON / _SUNSET / _DUSK | Tarde / Pôr do sol / Crepúsculo |
| DEV_STRUCT_CALENDAR | Lojas com estrutura nas waves %s… · grátis na %d |
| DEV_IGNORE_RULES | Ignorar regras da loja |
| DEV_RESPAWN | Renascer com a build |
| DEV_PARTY | Festa |
| DEV_FLUSH_TELEMETRY | Enviar telemetria |
| DEV_EQUIP_DIAMOND | Equipar Diamante |
| DEV_DIAMOND_TARGET | Diamante: %s |
| DEV_BACK_TO_MENU | Voltar ao menu |

- [ ] **Step 1: Escrever o teste** `test_dev_i18n.gd`:
  - lê o CSV como no `test_repulsor_integration.gd`;
  - varre com RegEx `"(DEV_[A-Z0-9_]+)"` os arquivos `scripts/ui/dev_panel.gd` e `scripts/ui/dev/*.gd` (via `DirAccess`, lendo com `FileAccess.get_as_text()`) e também a const `ENEMIES` do DevCatalog;
  - checa que cada key achada existe no CSV com as 4 colunas não vazias;
  - checa que a contagem de `%s`/`%d` é igual em todas as colunas.
- [ ] **Step 2: Rodar**: falha nas keys de `ENEMIES` e `DEV_GROUP_*` da Task 1.
- [ ] **Step 3: Adicionar as keys** da tabela.
- [ ] **Step 4: Reimportar** (`"$G" --headless --path . --import`) e rodar `test_dev_i18n.gd`: `FAILURES: 0`.
  Esse teste roda de novo no fim das Tasks 4 e 5.
- [ ] **Step 5: Checkpoint.**

### Task 3: `DevActions` — ações no jogo

**Files:**
- Create: `scripts/ui/dev/dev_actions.gd`
- Test: coberto pelo smoke test da Task 6 (as ações dependem do mundo rodando).

**Interfaces (Produces):** `class_name DevActions extends RefCounted`. Tudo `static`. O primeiro parâmetro é
`tree: SceneTree`, e o player é sempre `tree.get_first_node_in_group("player")`. O código sai dos métodos
equivalentes do `dev_panel.gd` atual, preservando os comentários de porquê.
- `player(tree) -> Node`, `wave_manager(tree) -> Node`
- `levels(tree) -> Dictionary`: `{id: nível}` com nível > 0, para todo `DevCatalog.upgrade_ids()`
  (via `get_upgrade_count`) e as estruturas (via `wm.structure_levels()`).
- `apply_up_to(tree, id: String, target: int) -> void`: chama `player.apply_upgrade(id)` até chegar em `target`.
  Para estrutura: nível 0 → `spawn_structure_at_player` (atual `_spawn_structure_at_player`); acima → `wm.upgrade_structure(id)` até o alvo.
- `reload_with(tree, snapshot: Dictionary) -> void`: `GameState.pending_respawn_upgrades = snapshot` + `tree.reload_current_scene()`.
- `apply_pending_snapshot(tree) -> void`: o atual `_apply_pending_respawn_upgrades` (com o await até 60 frames).
  **Mudança:** aplica na ordem do dicionário, porque a ordem dos aliados importa.
- `spawn_enemies(tree, type: String, count: int) -> void`:
  - `count == 1` → `wm.spawn_enemy_at` na posição aleatória a 60px (o `insect` instancia direto, como hoje);
  - `count > 1` → `wm.spawn_burst(type, count, 3)`, e para `insect` um loop do caso 1.
- `clear_enemies`, `start_wave(tree, n: int)` (`dev_start_wave`), `finish_wave`, `add_gold(tree, 50)`, `heal` (`reset_hp`)
- `open_shop(tree, force_structures := false, free_gift := {})`, `open_shop_joker`, `open_shop_roulette`, `open_free_gift_shop`
- `set_godmode(on: bool)`, `set_clock_always(on: bool)`, `set_party(tree, on: bool)`, `flush_telemetry(tree)`
- `equip_diamond(tree)`, `cycle_diamond(tree, idx: int) -> String` (devolve o id do novo alvo)
- `set_day(tree, wave: int)` (`DayCycle.reset_to_wave`)
- `calendar_text(tree) -> String`: `tr("DEV_STRUCT_CALENDAR") % [waves, free_wave]`, mesma lógica do `_refresh_estrutura_section`
- `back_to_menu(tree)`
- `set_fire_trail(tree, variant: String)`: seta `player.fire_trail_variant`.

- [ ] **Step 1: Criar `dev_actions.gd`** com as assinaturas acima.
- [ ] **Step 2: Conferir que o script compila**: `"$G" --headless --path . --check-only -s scripts/ui/dev/dev_actions.gd`,
  ou carregando com `load()` num teste. Não pode ter erro de parse.
- [ ] **Step 3: Checkpoint.**

### Task 4: `DevBuildTab` — aba Build

**Files:**
- Create: `scripts/ui/dev/dev_build_tab.gd`
- Test: `_dev/tests/test_dev_build_tab.gd`

**Interfaces:**
- Consumes: `DevCatalog.*` (Task 1).
- Produces: `class_name DevBuildTab extends VBoxContainer`
  - `signal level_requested(id: String, level: int)`: nível-alvo já resolvido por `click_target`.
    O "+" de status emite `current+1`, o "−" emite `current-1`.
  - `signal fire_trail_requested(variant: String)`
  - `signal reset_requested()`
  - `signal search_focus_changed(focused: bool)`
  - `func refresh(levels: Dictionary, locks: Dictionary, fire_variant: String, icon_fn: Callable) -> void`.
    `locks`: `{id: lock_reason}`, só os travados. `icon_fn(id, lvl) -> Texture2D` pode devolver null
    (o painel passa o `hud._get_upgrade_icon_atlas` quando o HUD existe; estruturas ficam sem ícone).
  - `func set_filter(group_id: String) -> void` (`""` = Todos) e `func set_query(q: String) -> void`.
  - `func visible_ids() -> Array[String]`: para teste.
  - `func row(id: String) -> Control`: para teste. Os nós filhos têm nomes estáveis: `Pip1..PipN`, `Minus`, `Plus`, `TrailToggle`.
  - `var search: LineEdit`
- Montagem:
  - **Busca:** `LineEdit` com `placeholder_text = tr("DEV_SEARCH_PLACEHOLDER")` e `clear_button_enabled`.
  - **Chips:** `HFlowContainer` com botões toggle num `ButtonGroup`: Todos + um por grupo, com o texto de `tr(label_key)`.
  - **Lista:** `ScrollContainer` > VBox com um cabeçalho por grupo (`tr(label_key)` + ` · ` + `tr("DEV_ONE_PER_RUN")` quando `exclusive_hint`).
  - **Linha:** HBox com ícone 24×24, nome e controle.
    - Nome: Label com `mouse_filter=STOP` e `tooltip_text` = título + `tr(desc_key(id, nível+1))`. Quando travado, entra o texto de trava no lugar.
    - Controle: pips (Button 22×22, preenchido = `#d9a441`) ou `Minus/valor/Plus`.
    - Fogo nos níveis 2–3 ganha um `TrailToggle` (Button que alterna entre `DEV_FIRE_TRAIL_PLAYER` e `_ARROW`).
    - Estrutura: um pip abaixo do nível atual não emite nada e tem `tooltip_text = tr("DEV_STRUCT_NO_DOWN")`.
  - **Rodapé:** Label de resumo (`"Fogo 2 · Multi 3"` com `tr(title_key)`, ou `DEV_BUILD_EMPTY`) + ` · ` + `DEV_Z_HINT`, e o botão `DEV_RESET_BUILD`.
  - **Foco:** todos os botões com `FOCUS_NONE`. A busca emite `search_focus_changed` em `focus_entered`/`focus_exited`;
    `Esc`/`Enter` na busca chamam `release_focus()`.

- [ ] **Step 1: Escrever o teste** (instancia `DevBuildTab.new()`, `root.add_child`, `refresh({"fire_arrow":2,"damage":3}, {"curse_arrow":{"type":"exclusive","owner":"fire_arrow"}}, "player_first", func(_i,_l): return null)`):
  - `visible_ids().size() == DevCatalog.upgrade_ids().size() + StructureCatalog.ENTRIES.size()`.
  - `set_query("fogo")` → `visible_ids()` contém `fire_arrow` e não contém `damage`.
  - `set_query("")` + `set_filter("elemental")` → `visible_ids()` igual ao grupo elemental.
  - `row("curse_arrow").modulate.a < 0.5`, e o tooltip do nome contém o nome traduzido do Fogo.
  - Sinal `level_requested` capturado num Array:
    - `row("fire_arrow").Pip2.pressed.emit()` → `["fire_arrow",1]`;
    - `Pip4` → `["fire_arrow",4]`;
    - `row("damage").Minus` → `["damage",2]`.
  - `row("fire_arrow").get_node("TrailToggle")` existe. Com `refresh` passando fogo 4, não existe.
  - Pip menor de estrutura em nível 2 não emite nada.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar `dev_build_tab.gd`.**
- [ ] **Step 4: Rodar `test_dev_build_tab.gd` e `test_dev_i18n.gd`**: `FAILURES: 0` nos dois.
- [ ] **Step 5: Checkpoint.**

### Task 5: Casca do painel, abas e fluxo de nível

**Files:**
- Rewrite: `scripts/ui/dev_panel.gd`. Mantém `const _ALL_UPGRADE_IDS` sem mudar o conteúdo e remove `UPGRADE_BTNS`.
- Rewrite: `scenes/ui/dev_panel.tscn`: só o `[node name="DevPanel" type="CanvasLayer"]` com `layer = 100` e o script.
- Modify: `_dev/tests/test_repulsor_integration.gd`:
  - troca o check de `dev.UPGRADE_BTNS` por `DevCatalog.upgrade_ids()`;
  - troca o `find_child("UpgRepulsorBtn")` pelo check de que `DevBuildTab` com `refresh({}, {}, "", ...)` tem `row("repulsor") != null`.
- Test: `_dev/tests/test_dev_panel.gd`

**Interfaces:**
- Consumes: `DevCatalog`, `DevActions`, `DevBuildTab`.
- Produces (usado pelos testes):
  - `static var active_tab: int = 0`, `static var ignore_rules: bool = false`, `static var fire_trail_variant: String = ""`, `static var pet_order: Array[String] = []`
  - `var reload_fn: Callable`: default `DevActions.reload_with.bind(get_tree())`. O teste troca por um capturador.
  - `func request_level(id: String, level: int) -> void`: o fluxo abaixo.
  - `func pet_cap() -> int`: `_Shop.MAX_DISTINCT_PETS + InventoryItems.equipped_pet_slot_bonus()`.
  - `func _z_enabled() -> bool`
  - `func _post_respawn_fire_trail(player: Node) -> void`
  - `var levels_fn: Callable` (default `DevActions.levels.bind(get_tree())`): o teste injeta um stub
  - `var panel: PanelContainer`, `var tabs: TabBar`, `var build_tab: DevBuildTab`, `var pages: Array[Control]`, `var toggle_btn: Button`

**Fluxo de `request_level(id, level)`** (`cur` = nível atual; `locked` = `not ignore_rules and not lock_reason(...).is_empty()`):
1. `locked` ou `level < cur` → `reload_fn.call(DevCatalog.swap_snapshot(levels, id, level, not ignore_rules, pet_cap(), pet_order))`.
   Antes disso, atualiza `pet_order`: tira `id`, e se `kind == "ally"` e `level > 0`, faz `append(id)`.
2. Senão, `level > cur` → `DevActions.apply_up_to`. Se `kind == "ally"` e `cur == 0`, `pet_order.append(id)`. Guarda `_last_upgrade_id = id`.
3. Estrutura com `level < cur` → não faz nada (o build tab já não emite).
4. Depois: `_refresh()` (recalcula levels e locks com `ignore_rules`, `fire_variant` e o ícone do HUD, e chama `build_tab.refresh`).

**Demais comportamentos:**
- `_ready`:
  - `process_mode = PROCESS_MODE_ALWAYS`; monta a UI;
  - `await DevActions.apply_pending_snapshot(get_tree())`; depois `_post_respawn_fire_trail(player)` e `_refresh()`.
- `_post_respawn_fire_trail(player)`: se `fire_trail_variant != ""` e `player.get_upgrade_count("fire_arrow") in [2,3]` → `player.fire_trail_variant = fire_trail_variant`.
- `fire_trail_requested(v)` → `fire_trail_variant = v`, `DevActions.set_fire_trail`, `_refresh()`.
- `reset_requested` → `reload_fn.call({})`.
- Abas: `TabBar` com as 5 keys `DEV_TAB_*`. A troca mostra `pages[i]` e grava `active_tab`. Ao montar, abre em `active_tab`.
- **Inimigos:** chips 1/5/10 (`ButtonGroup`, padrão 1), um botão por `DevCatalog.ENEMIES` → `DevActions.spawn_enemies(tree, type, qty)`, e `DEV_CLEAR_ENEMIES`.
- **Waves:**
  - `SpinBox` (min 1, max 99, valor 1) + `DEV_GO` → `start_wave(spin.value)`;
  - `DEV_WAVE_1` e `DEV_BOSS_N` % 7/14/21 → `start_wave`;
  - `DEV_FINISH_WAVE`.
- **Mundo:**
  - toggles (`toggle_mode=true`, `button_pressed` = estado atual) `DEV_GODMODE` e `DEV_CLOCK_100`;
  - `DEV_ADD_GOLD`, `DEV_HEAL`;
  - rótulo `DEV_SHOP` + 5 botões de loja;
  - rótulo `DEV_TIME_OF_DAY` + 3 botões (waves 1/7/14);
  - Label do calendário (`DevActions.calendar_text`, atualizado ao abrir a aba).
- **⚙ Avançado:**
  - toggle `DEV_IGNORE_RULES` → `ignore_rules` + `_refresh()`;
  - `DEV_RESPAWN` → `reload_fn.call(levels sem estruturas)`;
  - toggle `DEV_PARTY` (estado de `BirthdayEvent.dev_force_active`);
  - `DEV_FLUSH_TELEMETRY`, `DEV_EQUIP_DIAMOND`;
  - botão `DEV_DIAMOND_TARGET` % alvo (começa em "—");
  - `DEV_BACK_TO_MENU`.
- **Cabeçalho e toggle:**
  - Label `DEV_TITLE` + Label `DEV_HIDE_HINT` + botão "✕" (esconde);
  - `toggle_btn` (texto `DEV_TITLE`, posição do `MainToggle` antigo: canto inferior direito, `-400..-16` × `-56..-8`) só aparece com o painel escondido;
  - F1 alterna. O painel começa visível.
- **Input:**
  - `_unhandled_input`: F1 (`KEY_F1`) alterna; Z (`KEY_Z`) reaplica `_last_upgrade_id` com `cur+1` se `_z_enabled()`;
  - `_z_enabled()` = `_last_upgrade_id != ""` e a busca sem foco.
- **Pausa na busca:**
  - `search_focus_changed(true)`: se `not get_tree().paused`, pausa e marca `_paused_by_search = true`;
  - `(false)`: só despausa se `_paused_by_search`.
- **Mouse:** o `PanelContainer` raiz do painel e o toggle com `MOUSE_FILTER_STOP`. Todos os `BaseButton` com `FOCUS_NONE`
  (mantém `_disable_focus_on_all_buttons`).

- [ ] **Step 1: Escrever `test_dev_panel.gd`**: instancia `dev_panel.tscn` num `SceneTree` sem player e espera 2 frames. Checa:
  - `tabs.tab_count == 5` e `pages.size() == 5`;
  - a contagem de botões por página (prova que nenhuma função sumiu) é Inimigos ≥ 3+9+1, Waves ≥ 6, Mundo ≥ 2+2+5+3, Avançado ≥ 7;
  - `panel.mouse_filter == Control.MOUSE_FILTER_STOP`;
  - busca: `build_tab.search.focus_entered.emit()` → `get_tree().paused == true`. `focus_exited` → `false`;
  - com `get_tree().paused = true` antes do foco, depois do `focus_exited` continua `true`;
  - `_last_upgrade_id = "damage"`: com a busca em foco, `_z_enabled() == false`; sem foco, `true`;
  - `_post_respawn_fire_trail` com um player stub (Node com `fire_trail_variant` e `get_upgrade_count`
    devolvendo 2) e `fire_trail_variant = "arrow_first"` → stub fica `"arrow_first"`. Com o nível 4, o stub fica intacto;
  - `request_level` com `reload_fn` capturador e `levels` stub: força `ignore_rules=false`, injeta o stub
    `{"fire_arrow":2}` (o `_levels()` vem de um `Callable` sobrescrevível, `levels_fn`) e chama
    `request_level("curse_arrow", 3)` → o capturador recebe `{"curse_arrow":3}`;
  - `active_tab = 2`, reinstancia → `tabs.current_tab == 2`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar a casca, as abas e a `.tscn`. Atualizar o `test_repulsor_integration.gd`.**
- [ ] **Step 4: Rodar `test_dev_panel.gd`, `test_repulsor_integration.gd`, `test_dev_i18n.gd`, `test_dev_build_tab.gd` e `test_dev_catalog.gd`**: `FAILURES: 0` em todos.
- [ ] **Step 5: Checkpoint.**


### Task 6: Smoke test no jogo de verdade

**Files:**
- Test: `_dev/tests/test_dev_panel_smoke.gd`

- [ ] **Step 1: Escrever o teste**:
  - `GameState.dev_mode = true`; `change_scene_to_file("res://scenes/main.tscn")` (mesma cena que o `main_menu.gd:177` carrega); espera até 120 frames pelo nó do DevPanel.
  - `request_level("fire_arrow", 2)` → `player.get_upgrade_count("fire_arrow") == 2`.
  - `request_level("multi_arrow", 3)` → 3.
  - Lock: `DevCatalog.lock_reason("curse_arrow", DevActions.levels(tree), panel.pet_cap())` não é vazio.
  - `reload_fn` capturador + `request_level("fire_arrow", 1)` → o capturador recebe `{"fire_arrow":1,"multi_arrow":3}`.
  - `request_level("arrow_tower", 1)` → `wm.structure_levels()["arrow_tower"] == 1`.
  - `DevActions.spawn_enemies(tree, "monkey", 5)`, e depois de 30 frames o grupo `enemy` tem ≥ 5.
  - Se a cena principal não carregar no headless (erro de render/áudio), registre o motivo e marque o passo como coberto pelo vídeo da Task 7.
- [ ] **Step 2: Rodar**: `FAILURES: 0`. Se falhar, a causa está nas Tasks 3–5: corrija lá.
- [ ] **Step 3: Checkpoint.**

### Task 7: Prévia em vídeo, suíte completa e limpeza

**Files:**
- Create: `_dev/preview/devpanel_preview.gd` (`extends SceneTree`, script de roteiro, não é teste)

- [ ] **Step 1: Escrever o roteiro**, com ~25s a 30 fps:
  - `GameState.dev_mode = true`, carrega a cena principal e espera o painel;
  - Build: digita "fogo" na busca (`search.text` + `text_changed.emit`), clica Fogo nível 2, liga o rastro "flecha", limpa a busca;
  - filtro Salva → Multi Arrow nível 3; mostra Profano com 🔒;
  - aba Inimigos: qty 5, Macaco;
  - aba Waves; aba Mundo; aba ⚙;
  - F1 esconde, F1 mostra;
  - `quit()`.
- [ ] **Step 2: Gravar**, com janela (sem `--headless`): `"$G" --path . --write-movie "C:/Users/rafam/AppData/Local/Temp/claude/4adb157f7b3d6fcc/eac02e46-0283-40f2-9e6f-5f87fd1c6119/scratchpad/devpanel.avi" --fixed-fps 30 -s "$PWD/_dev/preview/devpanel_preview.gd"`.
  Converta para mp4 com ffmpeg se houver, e assista a alguns frames para conferir o layout
  (sobreposição com o HUD, texto cortado, fonte legível).
- [ ] **Step 3: Rodar a suíte inteira** `_dev/tests/test_*.gd` num loop e listar as falhas. Só as falhas novas são deste trabalho:
  Para separar falha antiga de nova, rode os mesmos testes falhos no checkout principal (sem stash).
- [ ] **Step 4: Limpar** com `git checkout -- '*.import'`. `git status` deve mostrar só os arquivos deste plano + spec + plano.
- [ ] **Step 5: Mostrar o vídeo ao Rafa e pedir aprovação.** Commit só quando ele pedir.
