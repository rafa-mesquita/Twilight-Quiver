# Duskrose — golpe buffado (hitkill) + grito "Iaah"

## Por quê
Pedido do Rafa: dar um momento de tensão nos golpes melee da Duskrose (W14 e W21).
"Todo golpe melee tem chance de ser buffado: ela vem com efeito vermelho, a área
aparece com o efeito vermelho de crítico e o golpe dá hitkill no player (ignora shield)."
Mais um grito curto "Iaah" quando ela dá o golpe.

## Decisões do Rafa (2026-12-04)
- **Chance:** 20% por golpe. Golpes melee = dash simples (1 golpe) e dash duplo
  (2 golpes, cada um sorteia separado). O sorteio é feito quando ela COMEÇA o dash.
- **Aviso:** ela fica vermelha desde o começo do dash; o golpe buffado tem o MESMO
  timing do normal (0,7s depois de chegar) — "já é relativamente tranquilo desviar".
- **O que o hitkill atravessa:** tudo — Escudo da Fonte, Escudo de Água, armadura,
  esquiva % (Esquivando/Capacete), i-frames do dash/Fenda e o esconderijo do Pai do
  Verde. **Só a Vida Infinita do dev protege.**
- **Grito:** toca em **todo** golpe melee (buffado ou não). Rafa mandou 3 variações
  gravadas e vai comparar com as sintetizadas (voz do Windows + ffmpeg) antes de escolher.

## Abordagens consideradas
1. **Flag por golpe na Duskrose + método `take_lethal_hit` no player** (escolhida):
   o sorteio e o visual ficam no `duskrose.gd`; o player ganha um caminho próprio de
   morte que só checa `is_dead` e `dev_godmode`. Não mexe no `take_damage` (que tem
   todos os gates de proteção) e deixa claro no código o que o hitkill ignora.
2. Passar um dano gigante (ex: 99999) pelo `take_damage`: descartada — escudos,
   i-frames, esquiva e Pai do Verde bloqueariam, contra o pedido.
3. Flag `ignore_protection` no `take_damage`: descartada — espalha `if` por todos os
   gates de uma função já longa.

## Design
- `duskrose.gd`
  - `buffed_strike_chance = 0.20` (telegraph igual ao normal).
  - `_dash_buffed` sorteado em `_start_single_dash()` (dev: `GameState.dev_duskrose_buffed_always` força 100%).
  - Tint vermelho via `sprite.self_modulate` (não briga com o flash de dano, que usa
    `modulate`), pulsando, do começo do dash até o golpe; some na volta.
  - Indicador da área em vermelho crítico (preenchimento vermelho + borda vermelha
    mais clara, sem contorno escuro), pulso mais rápido que o branco normal.
  - No golpe: se acertou e é buffado → `player.take_lethal_hit("duskrose_dash_buffed")`;
    senão o dano normal de sempre.
  - Grito "Iaah" (`assets/enemies/duskrose/grito iaah.ogg`) toca no momento do golpe, sempre.
- `player.gd`: `take_lethal_hit(source_id)` — ignora tudo exceto `is_dead`/`dev_godmode`;
  zera HP com o feedback normal de dano e chama `_die()` com `stats_killed_by = source_id`.
- `hud.gd`: `"duskrose_dash_buffed" → HUD_DEATH_BY_DUSKROSE_BUFFED_STRIKE`
  (killcam / tela de morte) nas 4 línguas.
- Dev panel: toggle "Duskrose: golpe buffado 100%" (`DEV_DUSKROSE_BUFFED_100`).

## Fora do escopo
Balance de dano dos golpes normais, golpes de outros bosses, áudio final do grito.

## Adições pedidas durante a sessão (2026-12-04)
- **Grito:** as 3 variações gravadas pelo Rafa, aceleradas 1,2x (tom mantido),
  sorteadas por golpe. Volume −13 dB. Cronometrado pra o FIM do áudio cair
  exatamente no golpe (`_tick_battle_cry`; dash curto entra no meio do áudio). Como
  os áudios têm 0,63–0,79s e o telegraph 0,7s, o grito começa perto da chegada dela
  (a variação 2 já começa no fim do caminho); pra começar no meio do caminho de
  verdade o áudio precisaria ter ~1s.
- **Rastro no dash** (só na ida): silhuetas da sprite, rosa no golpe normal,
  vermelho no buffado (padrão das afterimages da Dark Ball, sem z_index).
- **Barra de HP do boss:** estilo `rose` no `BossHpArt` pra Duskrose — essência rosa
  e pétala no medalhão da esquerda no lugar do olho. Mage Monkey continua roxo; na
  W21 só a barra dela fica rosa.
