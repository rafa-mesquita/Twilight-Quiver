# Skin Pirata — design

Data: 2026-12-02 · Pedido do Rafa: "será que vc conseguiria fazer a skin de um pirata?"

## Intenção
Uma skin nova de pirata pro arqueiro, reconhecível de relance no meio da wave. Referência visual
dada pelo Rafa: `_dev/conceitos-skin/2026-12-02-pirata-referencia.png` (inspiração, não cópia
pixel a pixel). Precisa ler bem diferente da Náutica (tema mar já existente, escafandro laranja/azul).

## Visual (decidido pelo Rafa)
- **Tricórnio preto com aba laranja/dourada** (slot `hair` — cobre o cabelo, igual ao boné da World Cup).
- **Bandana vermelha na testa, por baixo do chapéu** (parte do `hair`).
- **Tapa-olho** preto num olho.
- **Barba castanho-escura no lugar da máscara** (slot `cape`, que é "Capa e Máscara").
- **Casaco vermelho com camisa branca aparecendo no peito** (`shirt`), calça escura + bota marrom (`legs`).

Minhas calls (Rafa pode corrigir na prévia):
- Tapa-olho: desenhado no `hair` (a faixa do tapa-olho sobe até o chapéu), pra peça "cabelo Pirata"
  trazer chapéu + bandana + tapa-olho juntos e o body continuar **Default** (pele padrão).
- Capa: preta, curta, igual o formato da Default; barba castanha na área da máscara.
- Arco madeira escura com detalhe dourado; aljava de couro marrom; flecha/pena brancas como as outras.
- Gancho na mão fica de fora (mãos no arco, ilegível em 32×32).
- Sem contorno escuro uniforme (regra do projeto): só subtons da cor da peça.
- Retrato da loja (HUD): mesmo visual — rosto Default, cabelo=chapéu+bandana+tapa-olho, máscara=barba, roupa=casaco.

## Desbloqueio (decidido pelo Rafa: opção 1, "Baú cheio")
Ter **150 de ouro guardado ao mesmo tempo** numa run.
- Quest tipo novo `gold_hoard`, value 150, label `PLAYER_QUEST_PIRATA`, hidden false.
- Stat persistente `STAT_GOLD_HOARD = &"max_gold_held"` = **maior** ouro em mãos já visto (max, não soma),
  pra a tela Player mostrar progresso `X / 150`.
- Pico rastreado no `player.add_gold` (`stats_max_gold_held = max(...)`), coletado no
  `hud._collect_run_stats` como `"max_gold_held"`, gravado no `record_run` com max.
- Cases em `_is_quest_satisfied`, `_is_quest_satisfied_live` (toast em tempo real) e `quest_progress_suffix`.
- Fontes de ouro que contam: todas que passam por `add_gold` (moedas, ouro por wave, reembolso da loja,
  botão +50 do dev panel — só existe em debug).

## i18n
Nome "Pirata" é identificador (não traduz, igual Nautica/Patriota). Só a quest vai pro CSV:
`PLAYER_QUEST_PIRATA` em pt_BR, en, es, fr. Só adicionar linha nova (o CSV tem mudanças de outra sessão).

## Abordagens consideradas
- **A) Só script** (GDScript headless gera os PNGs recolorindo a Default + carimbando peças novas por quadro). Rápido, mas o Rafa não tem fonte editável.
- **B) Script + `.aseprite` com camadas** — **escolhida pelo Rafa.** Mesmo gerador da A, e no fim monta
  `assets/player/fullSkins/Pirata.aseprite` (31 frames 32×32, 8 tags, layers `Player Skin/Legs/Shirt/Aljava/Cape/Hair/Arco/Arco Front`)
  e `assets/Hud/playerHud/Pirata.aseprite` (13 frames 66×66, layers `Rosto + Olho/Roupa/Mask/Cabelo`) via Aseprite CLI + Lua,
  pra ele retocar e reexportar pelo pipeline das outras skins.
- C) Rafa desenha no Aseprite — descartada (ele pediu pra eu fazer).

## Como (pro construtor)
- Gerador em `_dev/ferramentas-skin/gerar_skin_pirata.gd` (Godot `--headless -s`): parte das sheets Default
  (mundo 192×256 grid 6×8; bow_back/quiver 192×224; bow_front 160×64; HUD 858×66), recolore por mapa de cor e
  carimba overlays desenhados à mão (chapéu/bandana/tapa-olho/barba) ancorados na posição da cabeça de cada quadro
  (detectada no `hair/Default.png`). Frames de morte (deitado) e dash conferidos um a um.
- Saídas: `assets/player/{legs,shirt,cape,hair,quiver}/Pirata.png`, `bow/Pirata_back.png` + `_front.png`;
  HUD `assets/Hud/playerHud/{shirt,cape,hair}/pirata.png`. Body = Default via `KIT_PART_OVERRIDE["Pirata"] = {&"body": "Default"}`.
- Validação: `.aseprite` gerado re-decodado bate 0px com os PNGs.
- Prévia (folha de revisão mundo + HUD) mostrada ao Rafa **antes** de integrar quest/i18n.
- Depois: abrir o editor 1× pra gerar `.import`, rodar `_dev/tests/test_*.gd`, gravar vídeo/print em jogo.

## Fora do escopo
Commit e bump de versão (só quando o Rafa pedir). Sem efeitos especiais/sons novos.
