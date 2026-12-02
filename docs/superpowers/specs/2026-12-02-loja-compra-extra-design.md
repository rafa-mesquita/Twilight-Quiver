# Loja com compra extra de upgrade mais visível — design curto

## Por quê
Nas lojas bônus (wave 3 e depois 4, 6, 8…) dá pra comprar 2 upgrades, mas o único aviso é
um "BÔNUS +1!" pequeno piscando no canto do título UPGRADES. Jogadores não percebem e saem
com uma compra sobrando. O aviso precisa estar onde o olho já está (os cards) e dizer
quantas compras ainda restam.

## Abordagens consideradas
- **A — Contador no título** (escolhido): marcadores ◆ ◆ + texto de compras restantes.
- **B — Brilho nos cards** (escolhido): contorno dourado pulsando + selo "+1".
- C — Faixa central ao abrir a loja: descartada, aviso de 1,5s que se perde e soma animação a cada loja par.
- Extra "Próxima wave pisca se sobrou compra": fora desta mudança.

Rafa escolheu **A + B**.

## Design
Só em rodadas com `max_upgrades_this_round >= 2`; lojas normais ficam iguais.

**A — Contador no título UPGRADES** (substitui o `BonusUpgradeLabel`):
- À direita do título, 2 losangos dourados (pixel, sem contorno escuro) + texto.
- Compras restantes = `max_upgrades_this_round - selecionados`:
  - 2 → `◆ ◆  2 COMPRAS`
  - 1 → `◆ ◇  1 RESTANTE` (o losango gasto apaga com um brilho rápido)
  - 0 → `◇ ◇  COMPLETO`, texto esmaecido
- Desmarcar um upgrade devolve o losango.
- Keys novas (pt_BR/en/es/fr): `SHOP_BONUS_PICKS_FMT` ("%d COMPRAS"), `SHOP_BONUS_PICK_LEFT` ("1 RESTANTE"), `SHOP_BONUS_PICKS_DONE` ("COMPLETO"). `SHOP_BONUS_PLUS_ONE` deixa de ser usada.

**B — Brilho nos cards de upgrade:**
- Enquanto sobra compra, cada card de upgrade que **dá pra pegar agora** (disponível, ouro suficiente, não bloqueado, não selecionado) ganha:
  - contorno dourado fino, só a borda, pulsando de leve (alpha ~0,35 ↔ 0,9, ~1,2s o ciclo);
  - selo "+1" dourado no canto superior direito do card.
- Card sem ouro / bloqueado / já selecionado: sem brilho (não prometer o que não dá).
- Ao atingir o limite: brilho e selos somem de todos.
- Atualiza junto com `_refresh_button_states()` (reroll, compra de outra coisa que gaste ouro etc).

## Fica a critério de quem implementar
Tamanho exato dos losangos/contorno/selo e posições finas, desde que legível no 1920×1080 e
coerente com a arte pixel do shop.
