# Loja com compra extra visível — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Nas lojas com 2 compras de upgrade, mostrar um contador ◆◆ no título UPGRADES e um brilho dourado + selo "+1" nos cards que ainda dá pra pegar.

**Architecture:** Lógica de decisão em funções `static` puras no `wave_shop.gd` (testáveis headless); a parte visual cria nós por código (mesmo padrão do `SelectionOverlay`/`BonusUpgradeLabel`) e é atualizada dentro de `_refresh_button_states()`.

**Tech Stack:** Godot 4.6.2, GDScript, testes headless `extends SceneTree` em `_dev/tests/`.

**Spec:** `docs/superpowers/specs/2026-12-02-loja-compra-extra-design.md`

## Global Constraints

- Só em rodadas com `max_upgrades_this_round >= 2`; loja normal sem mudança visual.
- Texto visível via keys novas no `assets/i18n/translations.csv` (colunas `keys,pt_BR,en,es,fr`), código usa `tr()`.
- Arte pixel: sem contorno escuro uniforme; dourado ~`Color(1.0, 0.85, 0.3)` (mesmo do label atual).
- Não bumpar versão (só em deploy).

## Review Focus

1. Reroll global com 1 upgrade já selecionado → contador e brilhos refletem a nova seleção (reroll limpa seleção?) — o refresh pós-reroll tem que redesenhar tudo.
2. Ouro cai (compra de estrutura/aliado/status reduz `available_gold`) → card que ficou caro perde o brilho.
3. Card bloqueado por elemental/roleta → sem brilho.
4. Desmarcar upgrade → losango volta aceso e brilho reaparece.
5. Loja normal (max 1) → nenhum nó novo criado.

Cobertos pelo teste de `upgrade_card_glows` (2, 3, 4, 5) e pela verificação visual (1).

---

### Task 1: Contador de compras (A) + regras puras

**Files:**
- Modify: `scripts/ui/wave_shop.gd` (`_setup_bonus_label`, `_refresh_button_states`, novas statics)
- Modify: `assets/i18n/translations.csv` (após `SHOP_BONUS_PLUS_ONE`)
- Test: `_dev/tests/test_shop_bonus_pick.gd`

**Interfaces — Produces:**
- `static func bonus_picks_left(max_picks: int, selected: int) -> int` — `clampi(max_picks - selected, 0, max_picks)`
- `static func bonus_counter_text(left: int) -> String` — retorna o texto já traduzido: `tr("SHOP_BONUS_PICKS_FMT") % left` se left ≥ 2, `tr("SHOP_BONUS_PICK_LEFT")` se 1, `tr("SHOP_BONUS_PICKS_DONE")` se 0. (Static sem `tr` de Object → usar `TranslationServer.translate`.)
- `static func upgrade_card_glows(max_picks: int, selected_count: int, available: bool, affordable: bool, blocked: bool, is_selected: bool) -> bool` — true só se `max_picks >= 2 and selected_count < max_picks and available and affordable and not blocked and not is_selected`.
- `func _refresh_bonus_counter() -> void`

- [ ] **Step 1: Teste falhando** `_dev/tests/test_shop_bonus_pick.gd` (padrão `check()` do `test_gold_pity.gd`), carregando `res://scripts/ui/wave_shop.gd`:
  - `bonus_picks_left(2,0)==2`, `(2,1)==1`, `(2,2)==0`, `(2,3)==0`
  - locale pt_BR: `bonus_counter_text(2)=="2 COMPRAS"`, `(1)=="1 RESTANTE"`, `(0)=="COMPLETO"`; locale en: `(2)=="2 PICKS"`
  - `upgrade_card_glows(2,0,true,true,false,false)==true`; `(1,0,…)==false` (loja normal); `(2,2,…)==false` (limite); `(2,1,true,false,false,false)==false` (sem ouro); `(2,1,true,true,true,false)==false` (bloqueado); `(2,1,true,true,false,true)==false` (selecionado); `(2,0,false,true,false,false)==false` (indisponível)
- [ ] **Step 2:** `"$G" --headless --path . -s "$PWD/_dev/tests/test_shop_bonus_pick.gd"` → FAIL (funções não existem).
- [ ] **Step 3:** Keys no CSV:
  - `SHOP_BONUS_PICKS_FMT,%d COMPRAS,%d PICKS,%d COMPRAS,%d ACHATS`
  - `SHOP_BONUS_PICK_LEFT,1 RESTANTE,1 LEFT,1 RESTANTE,1 RESTANT`
  - `SHOP_BONUS_PICKS_DONE,COMPLETO,DONE,COMPLETO,TERMINÉ`
  Rodar `"$G" --headless --path . --import`.
- [ ] **Step 4:** Implementar as 3 statics. Trocar `_setup_bonus_label()` por um `HBoxContainer` `BonusPickCounter` filho do `UpgHeader` (posição x≈720 como hoje): 2 losangos (`ColorRect` ~14px, `rotation = PI/4`, pivô no centro, nomes `Pip0`/`Pip1`) + `Label` `PickText` (fonte Silver 25, dourado). `_refresh_bonus_counter()` acende `left` losangos (dourado cheio) e apaga o resto (dourado alpha 0.25); quando um losango passa de aceso→apagado, tween rápido de flash (scale 1.6→1, 0.2s). `left==0` → `PickText` modulate alpha 0.5. Chamar `_refresh_bonus_counter()` no fim de `_refresh_button_states()` (no-op se o nó não existe).
- [ ] **Step 5:** Teste → PASS. Suíte inteira `_dev/tests/test_*.gd` → tudo PASS.
- [ ] **Step 6:** Commit `feat(loja): contador de compras extra de upgrade no titulo` (só quando o Rafa pedir).

### Task 2: Brilho + selo "+1" nos cards (B)

**Files:**
- Modify: `scripts/ui/wave_shop.gd` (loop de upgrades em `_refresh_button_states`, novo `_ensure_bonus_glow`)

**Interfaces — Consumes:** `upgrade_card_glows(...)` da Task 1.
**Produces:** `func _ensure_bonus_glow(card: Control) -> void`, `func _set_bonus_glow(card: Control, on: bool) -> void`

- [ ] **Step 1:** `_ensure_bonus_glow(card)`: cria (uma vez, só se `max_upgrades_this_round >= 2`) um `Panel` `BonusGlow` full-rect, `mouse_filter = IGNORE`, `StyleBoxFlat` sem fundo (`bg_color` alpha 0) com borda dourada 4px, por cima dos labels; tween em loop de `modulate:a` 0.35↔0.9, 0.6s cada perna. E um `Label` `BonusBadge` "+1" (fonte Silver ~30, dourado, sombra sutil de subtom dourado escuro, não preto) no canto superior direito. Ambos começam invisíveis.
- [ ] **Step 2:** No loop de upgrades do `_refresh_button_states()`, calcular `glows = upgrade_card_glows(max_upgrades_this_round, _selected_upgrade_idxs.size(), slot.available, available_gold >= price, blocked, is_selected)` e chamar `_set_bonus_glow(upg_cards[i], glows)` (visible on/off dos dois nós).
- [ ] **Step 3:** Suíte inteira → PASS.
- [ ] **Step 4:** Verificação visual: cena de prévia em `_dev/ferramentas-ui/` que instancia `wave_shop.tscn` com `wave_manager` fake (`wave_number = 4`) e player fake com ouro, seleciona 1 upgrade após ~1s e desmarca depois; gravar com `--write-movie` e conferir os 3 estados (2 COMPRAS com brilho em todos / 1 RESTANTE com brilho nos restantes / volta). Mostrar o vídeo pro Rafa.
- [ ] **Step 5:** Commit `feat(loja): brilho dourado e selo +1 nos cards com compra extra` (só quando o Rafa pedir).
