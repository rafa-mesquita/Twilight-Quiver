# Fonte de Cura — escudo com vida cheia (nível 2+)

## Por quê
Hoje, com a vida cheia, entrar na fonte carregada não faz nada (a carga fica guardada).
O Rafa quer que a fonte recompense quem está cheio: nos níveis 2 e 3 ela vira um escudo.

## Comportamento
- **Fonte nível 2 e 3**, carregada, player dentro do raio:
  - ferido → cura como hoje (sem mudança);
  - vida cheia e **sem escudo** → gasta a carga e dá o escudo (mesma onda no anel + som da cura);
  - vida cheia e **já com escudo** → não gasta a carga (igual hoje).
- **Fonte nível 1:** sem mudança.
- **Escudo:** 1 carga, dura 8s (`FOUNTAIN_SHIELD_DURATION`, pedido do Rafa 2026-12-02: a fonte estava forte demais) e também some no fim da wave — expirar não conta como bloqueio (sem dano, sem "BLOQUEADO"); some na morte/nova run. Fora da wave a fonte carregada não dá escudo, guarda a carga pra próxima wave.
  Anula **por inteiro a próxima instância de dano**, de qualquer tamanho e fonte —
  inclui ticks (fumaça da Dark Ball, espinhos da Duskrose, veneno de inseto). (Escolha A do Rafa.)
- **Ordem no dano:** godmode / Escudo de Água / escondido no Verde / i-frames / esquiva vêm antes;
  se algum deles já anula o golpe, o escudo não é gasto. Só depois o escudo absorve.
- Ao absorver: bolha quebra + número "BLOQUEADO" (key `HUD_SHIELD_BLOCKED`, 4 idiomas).

## Visual
Mesmo sprite/animação do Escudo de Água (L3 da Maré), recolorido pra verde (pedido do Rafa durante a implementação): `assets/effects/fountain/fountain_shield.png`, gerado trocando as 2 cores azuis do `water_shield.png` (#a0dcfb→#a6f0b4, #38b1f0→#3fc45e; branco igual).

## Textos
`SHOP_STRUCT_HEALING_FOUNTAIN_LV2/LV3` ganham "com vida cheia, dá um escudo que bloqueia o próximo dano" (4 idiomas).

## Abordagens
- **Escolhida:** flag `fountain_shield` no player, checada em `take_damage` e `_apply_poison_tick`
  (os dois caminhos de dano do player); a fonte chama `player.grant_fountain_shield()`.
- Descartada: escudo como nó/efeito separado interceptando dano — o player não tem ponto de
  interceptação além desses dois métodos, então seria só indireção.
