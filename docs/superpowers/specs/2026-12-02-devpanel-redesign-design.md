# DevPanel repaginado — painel lateral com abas

## Por quê
O dev mode deixou de ser só do Rafa: o build de debug vai pra amigos que vão **caçar
combos quebrados**. O painel atual foi crescendo por acréscimo e virou difícil de usar:

- funções espalhadas em 3 cantos da tela (barra de 13 botões no topo, barra de waves embaixo
  à esquerda, dropup "DEV MODE" embaixo à direita);
- sanfonas de até 3 níveis (pra dar +1 Fogo: abrir DEV MODE → Elementais → Poderes);
- nomes que enganam ("Pets" é a seção de estruturas no código, horários do dia dentro de
  "Estruturas", Chuva de Coins em Movimentação) e textos hardcoded misturando pt/en, fora do i18n;
- o painel ignora as regras de exclusão da loja (dá pra ter Fogo + Maldição + Raio), então um
  amigo acharia "combos quebrados" que são impossíveis no jogo de verdade.

O que o Rafa mais usa: **montar build / testar combos**, **spawnar inimigos**, **ir pra wave X**.
O que mais irrita: as sanfonas e a dificuldade de achar upgrades. Às vezes ele já sabe o combo
que quer, às vezes vai mexendo e vendo.

## Metas
- Achar qualquer upgrade em segundos (busca + filtros por categoria, nomes iguais aos da loja).
- Ir direto pro nível desejado (clicar no nível N), e também ir aos poucos (+1, tecla Z).
- Inimigos e waves a um clique, sem sanfona.
- Compreensível pra quem nunca viu o painel: nomes traduzidos, tooltip com o texto da carta da loja,
  motivo explícito quando algo está bloqueado.
- **Toda função que existe hoje continua acessível** (lista completa abaixo).

## Não-metas
- Salvar/carregar builds com nome, compartilhar combos, presets.
- Spawnar boss direto (continua via "ir pra wave 7/14/21").
- Mudar gameplay, balance ou a forma como os upgrades funcionam.
- Mexer na liberação do dev mode no build de release nem no bloqueio de score/pétalas/stats em runs
  de dev (outra sessão cuida: `main_menu.gd`, tela de morte do `hud.gd`, `GameState`).

## Anti-metas (falharia mesmo "funcionando")
- Por padrão, deixar montar combo que a loja nunca permitiria.
- Painel que cobre a ação a ponto de atrapalhar o teste do combo.
- Alguma função atual sumir ou ficar mais escondida que hoje.
- Digitar na busca fazer o player andar/dashar/atirar.

## Abordagens consideradas
- **A · Painel lateral com abas** (escolhida pelo Rafa) — fica aberto na direita enquanto joga;
  abas Build / Inimigos / Waves / Mundo / ⚙ Avançado; busca e filtros na Build.
- **B · Tela cheia sobre o jogo** — uma tecla abre e pausa, tudo visível em 3 colunas. Ótimo pra
  descobrir, ruim pra ajustar no meio da ação.
- **C · Barra fina + busca rápida** — muito rápido pra quem sabe o nome, mas quem chega não vê o
  que existe.
A busca do C entrou dentro da aba Build do A.

## Decisões do Rafa
- Layout **A**.
- Regras de exclusão da loja: **respeitar por padrão**, com chave **"Ignorar regras da loja"** em ⚙.
- **Baixar nível recarrega a run** com a build nova (mesmo mecanismo do "Renascer").
- **Tirar/trocar** (resposta ao builder check): clicar de novo no nível atual baixa 1 nível (no
  nível 1, remove); clicar num item 🔒 **troca** — recarrega a run com o item clicado no nível
  clicado e sem o outro do grupo.
- **Regras da loja incluem o limite de aliados** (2 distintos + bônus de slot de itens), liberado
  pela mesma chave "Ignorar regras da loja".
- **Escolha do rastro do Fogo L2** entra no painel (função nova): chave "Rastro: player / flecha".
- Mockup aprovado: `.superpowers/brainstorm/…/painel-a-detalhe.html` (descrito abaixo).

## Layout

Painel ancorado à direita, altura quase cheia (margem ~3% em cima/embaixo), largura ~31% da tela
(≈600px em 1920), **à esquerda da coluna de ícones de upgrade do HUD** (`UpgradeColumn`,
`offset_left -90`), que continua visível. Fundo escuro translúcido, borda roxa, destaque dourado
(paleta já usada no jogo).

Cabeçalho: título "MODO DEV", dica "F1 esconde", botão ✕. Quando escondido, sobra um botão pequeno
"MODO DEV" no canto inferior direito (como o toggle de hoje) e **F1** reabre.
Painel começa **aberto** na aba Build.

Abas: **Build · Inimigos · Waves · Mundo · ⚙**. A aba ativa persiste entre recarregamentos da run
(variável estática no script; não precisa salvar em disco).

### Aba Build (padrão)
- **Busca** (LineEdit): filtra por nome traduzido (case/acento-insensitive) entre upgrades,
  aliados e estruturas.
- **Chips de filtro**: Todos · Status · Elemental · Tipo de flecha · Salva · Mobilidade · Outros ·
  Aliados · Estruturas. Nomes das categorias = os da loja (`SHOP_UPG_CAT_*`) onde existirem.
- **Lista agrupada** por categoria, com cabeçalho fixo (não colapsável), ex.: "ELEMENTAL · só 1 por run".
  Agrupamento (segue `EXCLUSIVE_PAIRS` da loja):
  - Status (sem limite): Dano, Vida (HP), Armadura, Atk Speed, Move Speed
  - Elemental: Fogo, Profano, Cadeia de Raios, Fica Frio, Pedra, Fúria da Maré
  - Tipo de flecha: Perfuração, Ricochete, Espectral
  - Salva: Multi Arrow, Flechas Duplas
  - Mobilidade: Deslizando, Esquivando, Fenda, Adrenalina
  - Outros: Gráviton ↔ Repulsor (exclusivos entre si), Boomerang, Flechas Críticas, Garras de Tigre,
    Chuva de Coins, Mestre da Cura
  - Aliados: Claudio Druida, Leno, Tilisko, Capivara Joe, Ting, Mini Mago, Pai do Verde
  - Estruturas: as de `StructureCatalog.ENTRIES` (níveis 1–3)
- **Cada linha**: ícone (arte da carta da loja quando houver, senão quadradinho na cor do título),
  nome traduzido, e o controle de nível:
  - upgrades com teto (4) e estruturas (3): **quadradinhos clicáveis**; clicar no N leva ao nível N;
  - status sem teto: **− valor +**.
- **Subir nível**: aplica `player.apply_upgrade(id)` quantas vezes for preciso, na hora.
- **Baixar nível** (clicar num quadradinho menor ou −): recarrega a run com a build nova via
  `GameState.pending_respawn_upgrades` + `reload_current_scene()` (mecanismo do Renascer).
  Tooltip do controle avisa "baixar nível reinicia a run".
  Estruturas, ouro e wave não voltam depois do recarregamento — *(minha decisão: o Renascer de hoje
  já é assim)*.
- **Estruturas**: nível 0 → clicar spawna ao lado do player (registrando no wave_manager, como hoje);
  níveis acima → `upgrade_structure`. Baixar nível de estrutura: não suportado (quadradinho menor
  fica sem efeito, com tooltip) — *(minha decisão: estrutura não entra no snapshot do Renascer)*.
- **Clicar no nível atual** baixa 1 nível (no nível 1, tira o upgrade/aliado) — recarrega a run.
- **Regras da loja** (padrão ligado):
  - grupos de `EXCLUSIVE_PAIRS`: se o player já tem um item do grupo, os outros ficam com 🔒 e
    esmaecidos; tooltip "Só 1 por run: você já tem X — clique pra trocar";
  - aliados: no máximo `MAX_DISTINCT_PETS` (2) + `InventoryItems.equipped_pet_slot_bonus()` aliados
    distintos; com o limite cheio, os aliados que o player não tem ficam com 🔒 ("Limite de aliados: N");
  - **clicar num item 🔒 troca**: recarrega a run com a build atual, menos o item conflitante (no caso
    dos aliados, o aliado adicionado por último — *minha decisão*), mais o item clicado no nível clicado;
  - com "Ignorar regras da loja" ligado, nada fica bloqueado.
- **Rastro do Fogo**: na linha da Flecha de Fogo, nos níveis 2 e 3, chave **"Rastro: player /
  flecha"** que seta `player.fire_trail_variant` (`player_first` / `arrow_first`), o mesmo que o modal
  da loja faz. A escolha é mantida quando a run recarrega (guardada no painel e reaplicada depois do
  snapshot). *Minha decisão: some no nível 4, onde o jogo já usa os dois rastros.*
- **Tooltip ao passar o mouse** no nome: título + descrição do próximo nível (o texto da carta da
  loja, via as mesmas keys de `wave_shop`).
- **Rodapé**: resumo da build atual ("Fogo 2 · Multi 3 · Dano 3"), dica "Z repete o último",
  botão **Zerar build** (recarrega a run sem upgrades).

### Aba Inimigos
- Seletor de quantidade: **1 · 5 · 10**.
- Botões com nome traduzido: Macaco, Mago, Mago invocador, Cubo de pedra, Mago de fogo, Mago de gelo,
  Mago elétrico, Dark Ball, Inseto. (O "10 macacos em 3 pontos" de hoje = Macaco com quantidade 10.)
- **Limpar inimigos**.

### Aba Waves
- "Ir pra wave **[N]**" com − / + e botão ▶ (qualquer wave ≥ 1).
- Atalhos: Wave 1, Boss 7, Boss 14, Boss 21.
- **Encerrar wave** (vai pra loja).

### Aba Mundo
- Chaves: **Vida infinita**, **Relógio 100%** (estado ligado/desligado visível pela cor).
- +50 ouro, Curar.
- Loja: Abrir · c/ Coringa · c/ Roleta · c/ Estruturas · Estrutura grátis (wave 7).
- Hora do dia: Tarde · Pôr do sol · Crepúsculo.
- Calendário das lojas com estrutura (o texto que hoje fica na seção Estruturas).

### Aba ⚙ Avançado
- Chave **Ignorar regras da loja**.
- Renascer com a build.
- Chave Festa, Enviar telemetria.
- Equipar Diamante, Diamante: trocar alvo (mostra o alvo atual).
- Voltar ao menu.

## Inventário — toda função atual e onde vai parar
| Hoje | Novo lugar |
|---|---|
| Spawn 9 tipos de inimigo | Inimigos |
| Spawn 10 macacos (3 spawns) | Inimigos, Macaco × 10 |
| 33 botões +1 upgrade com [X/Y] | Build |
| Spawn Claudio Druida | Build › Aliados |
| Estruturas: spawn / +1 nível | Build › Estruturas |
| Loja c/ Estruturas, Estrutura grátis | Mundo › Loja |
| Calendário de lojas | Mundo |
| Dia: tarde / pôr do sol / crepúsculo | Mundo |
| Wave 1, Finish Wave, Boss 7/14/21 | Waves (+ "ir pra wave N") |
| +50 coins, Reset HP, Clear Enemies | Mundo / Inimigos |
| Abrir Shop, c/ Joker, c/ Roleta | Mundo › Loja |
| Vida Infinita, Relógio 100% | Mundo |
| Renascer (mesmos upgrades) | ⚙ |
| Festa, Flush Telemetria | ⚙ |
| Equipar Diamante, ciclar Diamante | ⚙ |
| Back to Menu | ⚙ |
| Tecla Z (repete último upgrade) | mantida, agora escrita no rodapé |
| Aplicação do snapshot pendente ao carregar | mantida |
| *(novo)* escolha do rastro do Fogo L2 | Build, linha do Fogo |

## Restrições
- Godot 4.6.2, viewport 1920×1080, stretch `viewport`.
- **i18n**: todo texto novo vira key `DEV_*` em `assets/i18n/translations.csv` (colunas
  `pt_BR,en,es,fr`, todas preenchidas). Nomes de upgrade/aliado/estrutura reusam as keys da loja.
- **Input**:
  - botões continuam sem foco (`FOCUS_NONE`) pra Espaço/Enter não re-acionarem;
  - enquanto a busca tem foco, o player não pode andar/dashar/usar skill/atirar; Esc ou Enter tira
    o foco; clicar fora também;
  - cliques no painel não podem disparar flecha (o player usa `_unhandled_input`, então os Controls
    precisam consumir o clique — `mouse_filter = STOP` no fundo do painel);
  - F1 e Z não podem conflitar com ações existentes do `project.godot`.
- Não tocar em `main_menu.gd`, na tela de morte do `hud.gd`, nem nos campos de bloqueio do
  `GameState` (outra sessão). Ler `GameState.dev_*` e `pending_respawn_upgrades` que já existem é ok;
  o estado "Ignorar regras" e a aba ativa ficam em variável estática do próprio painel.
- Manter `_ALL_UPGRADE_IDS` (usado pelo snapshot, citado em `skin_loadout.gd` e espelhado no `hud.gd`)
  e uma lista de upgrades do painel equivalente a `UPGRADE_BTNS`, porque
  `_dev/tests/test_repulsor_integration.gd` confere que `repulsor` está nas duas e procura
  `UpgRepulsorBtn` na cena. Se a cena passar a ser montada em código, atualizar esse teste pra
  checar a nova fonte de verdade (o teste existe pra pegar "upgrade novo esquecido no dev").
- `wave_manager._spawn_dev_panel()` continua instanciando `res://scenes/ui/dev_panel.tscn`.

## Deixado pro builder
- Montar a UI na `.tscn` ou em código (ou misto) — lista de upgrades provavelmente gerada por dados.
- Como reusar nomes, ícones, descrições e grupos exclusivos da loja sem duplicar (ex.: tornar
  estáticos/`const` acessíveis os helpers de `wave_shop.gd`, ou um catálogo pequeno compartilhado).
- Tamanhos de fonte, espaçamentos e cores exatas dentro da paleta do jogo.
- Como travar o input do player enquanto a busca tem foco.
- Testes headless: catálogo do painel cobre todos os ids de `_ALL_UPGRADE_IDS`; regra de exclusão
  e limite de aliados bloqueiam/liberam certo; a troca monta o snapshot certo; "ir pro nível N" aplica a quantidade certa; nenhum texto hardcoded sem key.
- Vídeo de prévia com `--write-movie` mostrando as abas e um combo sendo montado.
