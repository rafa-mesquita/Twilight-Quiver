# Skins do morcego: Noturno + Conde — design

Data: 2026-12-04 · Pedido do Rafa: skin que libera ao matar morcegos (inimigo novo que sai do poço) —
"me ajuda a pensar em uma skin que combina com isso". Virou **duas skins** (decisão do Rafa):
- **Noturno** (o caçador de morcegos) — libera ao **eliminar 50 morcegos**.
- **Conde** (vampiro) — libera ao **transformar 5 morcegos em aliados numa única partida** (não acumula — decisão do Rafa).

Rascunhos dos conceitos: `_dev/conceitos-skin/2026-12-04-morcego-conceitos.png` (C = Noturno, B = Conde).

## Intenção
Duas skins-troféu ligadas ao morcego: uma pra quem caça (matar) e outra pra quem domina (converter).
Cada uma precisa ler de relance no meio da wave e não pode parecer uma skin que já existe.

## Skin 1 — Noturno (caçador de morcegos)
O Rafa aprovou o rascunho C como está; o gerador deve ficar fiel a ele.
- **Nome do kit:** `Noturno` (identificador, sem acento — vira nome de arquivo).
- **Corpo:** pele escura com **olhos âmbar** (o âmbar é o mesmo dos olhos do morcego).
  O corpo `Urban` já é exatamente isso (no jogo e na cabeça da HUD) → vira **peça partilhada `Urban_Noturno`**,
  igual foi feito com `Hawk_Destiny`/`Green_Eyes`: renomear `skin/Urban.png` → `skin/Urban_Noturno.png` e
  `head/urban.png` → `head/urban_noturno.png`; `KIT_PART_OVERRIDE` `"Urban": {body: "Urban_Noturno"}` e
  `"Noturno": {body: "Urban_Noturno"}`; `PART_NAME_MIGRATIONS.body["Urban"] = "Urban_Noturno"` (saves antigos).
  Motivo: só apontar o Noturno pro corpo "Urban" quebraria a Urban — a regra de peça partilhada
  (`_kits_using_shared_part`) passaria a liberar esse corpo só pelo Noturno, travando-o pra quem tem a Urban.
  Com a peça renomeada nos dois kits, o corpo libera se qualquer um dos dois estiver liberado.
- **Cabelo:** prateado/branco-lua, curto com faixa (formato do cabelo Hawk no rascunho).
- **Capa e máscara:** cachecol-máscara azul-meia-noite cobrindo a boca + capa curta (formato da Urban no rascunho).
- **Camisa:** casaco azul-marinho com faixa clara no peito (formato da Hawk no rascunho).
- **Pernas:** azul-marinho escuro.
- **Arco:** prata. **Aljava:** azul-marinho com prata. Penas brancas.
- **Paleta:** meia-noite `#11152a` `#1a2038` `#1e2644` `#2c3656` `#34406a` `#44507a` `#5e6c96` ·
  prata `#3a4258` `#7d8aa6` `#c8d0e0` `#e4e8f0` · âmbar `#ffc07b` (olhos).
- **Não confundir com:** Bluey (cabelo branco + azul VIVO — o Noturno é azul quase preto) e Hawk/Urban
  (formatos emprestados — a cor tem que separar).

## Skin 2 — Conde (vampiro)
- **Nome do kit:** `Conde`.
- **Corpo (`skin/Conde.png`):** pele pálida acinzentada, **olhos vermelhos**. Corpo próprio → aparece na
  aba Corpo travado até cumprir a quest (igual Earthy/Skeleton).
- **Rosto (decidido pelo Rafa): gola erguida cobrindo a boca** — pose do Drácula escondendo o rosto atrás
  da capa. A "máscara" do slot `cape` é a própria gola, preta com o forro vinho aparecendo na borda.
  Sem presas visíveis. Motivo: nenhuma skin tem rosto sem máscara — no jogo os corpos são completos, mas as
  12 cabeças do retrato da HUD acabam na linha do nariz (`_dev/conceitos-skin/2026-12-04-conde-hud-sem-mascara.png`).
- **Restrição da gola na HUD:** cobrir pelo menos o mesmo contorno das outras máscaras (frame 66×66:
  y 38–64, x 12–53 — todas iguais, só a Patriota é maior), senão a gola do Conde num corpo de outra skin
  deixa o rosto cortado aparecendo. Pode passar desse contorno pra fora (pontas da gola).
- **Cabelo:** preto-azulado, penteado pra trás, com bico de viúva na testa.
- **Capa:** preta por fora, forro vinho, **gola alta pontuda** subindo atrás da cabeça e pela frente até o nariz.
- **Camisa:** babado marfim no peito, colete escuro, **broche dourado em forma de morcego**.
- **Pernas:** calça preta.
- **Arco:** preto com pontas douradas. **Aljava:** vinho com acabamento dourado. Penas brancas.
- **Paleta:** preto-azulado `#0e0d16` `#1c1a2a` `#2e2b44` · vinho `#3a0e1e` `#5e1630` `#8a2440` ·
  dourado `#b8862e` `#e8c066` · marfim `#d8d0c0` · olho `#c8283a`. Pele pálida a definir no gerador
  (rampa fria clara, sem virar cinza-cadáver).
- **Não confundir com:** Destiny (roxa encapuzada — o Conde tem cabelo à mostra, preto+vinho, pontas da
  gola e dourado) e Red_Velvet (vermelho vivo — o vinho aqui é escuro).

Nas duas: sem contorno escuro uniforme (regra do projeto), só subtons da cor de cada peça.
Retrato da HUD com os mesmos elementos de cada skin (head/hair/cape/shirt).

## Desbloqueios
### Noturno — eliminar 50 morcegos
- Quest tipo novo `bat_kills`, value 50, label `PLAYER_QUEST_NOTURNO`, hidden false.
- Stat persistente `STAT_BAT_KILLS = &"bat_kills_total"` (soma entre runs). Qualquer fonte de kill conta.
- Molde da Ghostly: `player.notify_enemy_killed(enemy)` incrementa `stats_bat_kills` se o inimigo está no
  grupo `"bat"` → `hud._collect_run_stats` manda `"bat_kills"` → `record_run` soma.
- Contexto: morcego só nasce quando o poço quebra (1 poço por mapa, 14 golpes de qualquer fonte, solta
  wave+1 morcegos, no máximo 1× por round). Quebrando da wave 1 à 9 saem ~54.

### Conde — transformar 5 morcegos em aliados numa única partida
- Quest tipo novo `bats_cursed`, value 5, label `PLAYER_QUEST_CONDE`, hidden false.
- Stat persistente `STAT_BATS_CURSED = &"max_bats_cursed_run"` = **recorde de uma run** (máximo, não soma — molde do `gold_hoard` da Pirata). Decisão do Rafa depois da implementação: "tem q transformar 5 morcegos em uma partida unica, nao acumula".
- Molde da Linked: em `CurseAllyHelper.convert_to_ally`, se o inimigo está no grupo `"bat"` →
  `player.notify_bat_cursed()` → `stats_bats_cursed` → `hud._collect_run_stats` manda `"bats_cursed"` →
  `record_run` guarda o maior; o toast compara o recorde com a run atual (`maxi`). (O morcego sai do grupo `"monkey"`, então não conta pra Linked.)
- Na prática vem da Flecha de Maldição Lv2+ (18/33/50% de converter ao matar um inimigo amaldiçoado).
  O morcego herda do macaco e já passa por `try_convert_on_death`.
- ⚠ Construtor: o morcego nunca foi testado como aliado (ele tem rota de voo própria). Conferir em jogo que
  o morcego convertido ataca inimigos e não o jogador; se quebrar, consertar o mínimo pra ele funcionar como aliado.

Nas duas: cases em `_is_quest_satisfied`, `_is_quest_satisfied_live` (toast em tempo real) e no mapa de
progresso (`X / 50`, `X / 5` na tela Player).

## i18n (pt_BR / en / es / fr — só linhas novas no CSV, outras sessões mexem nele)
- `PLAYER_QUEST_NOTURNO` — **minha call:** dá a dica do poço, senão o jogador pode nunca descobrir de onde
  vêm os morcegos: "Elimine 50 morcegos (eles saem do poço)" · "Eliminate 50 bats (they come out of the well)" ·
  "Elimina 50 murciélagos (salen del pozo)" · "Éliminez 50 chauves-souris (elles sortent du puits)".
- `PLAYER_QUEST_CONDE` — palavras do Rafa, sem dica da Maldição (igual a Linked):
  "Transforme 5 morcegos em aliados numa única partida" · "Turn 5 bats into allies in a single run" ·
  "Convierte 5 murciélagos en aliados en una sola partida" ·
  "Transformez 5 chauves-souris en alliés en une seule partie".

## Abordagens consideradas
Conceito: A) Morcega (capuz com orelhas, asas malva) — arriscava parecer Destiny recolorida;
**B) Conde Vampiro** e **C) Caçador Noturno — os dois escolhidos pelo Rafa**, cada um com sua quest.

Rosto do Conde: rosto inteiro sem máscara (completar a metade de baixo das 12 cabeças da HUD) vs
**gola erguida cobrindo a boca — escolhida pelo Rafa** (encaixa em todos os tons sem mexer nas outras cabeças).

Produção da arte: **script gera a 1ª versão completa — escolhido pelo Rafa** (mesmo processo da Pirata:
recolore sheets base por mapa de cor, carimba os detalhes novos ancorados na cabeça de cada quadro, monta
`.aseprite` com camadas pro Rafa retocar) vs Rafa desenhar no Aseprite (descartado).

## Como (pro construtor)
- Geradores em `_dev/ferramentas-skin/` (Godot `--headless -s`), no molde de `gerar_skin_pirata.gd`
  (um por skin ou um compartilhado — escolha do construtor). Sheets: mundo 192×256 (grid 6×8),
  bow_back/quiver 192×224, bow_front 160×64, HUD 858×66 (13 quadros). Falha (exit 1) se sobrar cor de
  origem sem mapeamento. Frames de morte (deitado) e dash conferidos um a um.
- Peças base: o Noturno segue o rascunho (cabelo Hawk, capa Urban, camisa/pernas Hawk, arco/aljava
  Sputnik_Warrior). O Conde: base a escolher (o rascunho usou cabelo Skeleton, camisa Gingerale, capa
  Sputnik_Warrior, arco/aljava Red_Velvet); a gola erguida precisa ser desenhada.
- Saídas por skin `<N>` (Noturno / Conde): `assets/player/{legs,shirt,cape,hair,quiver}/<N>.png`,
  `bow/<N>_back.png` + `_front.png`, + `skin/Conde.png`; HUD `assets/Hud/playerHud/{shirt,cape,hair}/<n>.png`
  + `head/conde.png`. Corpo do Noturno = peça partilhada `Urban_Noturno` (ver Skin 1).
- `.aseprite` editáveis via `montar_aseprite_*` + `AsepriteWriter` em `assets/player/fullSkins/` e
  `assets/Hud/playerHud/`; re-decodados batem 0px com os PNGs.
- **Prévia** (folha de revisão mundo + HUD de cada skin, ao lado das skins com que não pode confundir)
  mostrada ao Rafa **antes** de integrar quests/i18n.
- Depois: abrir o editor 1× pra gerar `.import`; testes headless em `_dev/tests` dos dois stats (morcego conta,
  outro grupo não conta, soma entre runs, quest satisfeita no valor); conferência em jogo do morcego aliado;
  vídeo/print em jogo das duas skins.

## Fora do escopo
Commit e bump de versão (só quando o Rafa pedir). Sem efeitos/sons novos. Sem mexer no poço, e no morcego
só o mínimo se ele não funcionar como aliado.
