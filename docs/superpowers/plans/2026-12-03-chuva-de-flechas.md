# Chuva de Flechas Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Novo upgrade `arrow_rain` (Chuva de Flechas) na categoria Salva de flechas: a cada N ataques cai uma chuva de flechas na mira, com o elemental do player.

**Architecture:** O player conta ataques em `_release_arrow`; ao completar a contagem chama `_cast_arrow_rain(center)`, que agenda N flechas criadas pelo mesmo `_spawn_arrow` do tiro normal em modo `is_rain`. Em `arrow.gd`, o modo chuva não conecta colisão: a flecha nasce no ponto de impacto, o desenho cai de cima e, ao tocar o chão, `_rain_land()` aplica dano + elemental (força de flecha extra), sem nenhum efeito de outro upgrade. Um `ArrowRainCtx` (RefCounted) por chuva guarda "raio já usado / atordoamento já usado".

**Tech Stack:** Godot 4.6.2, GDScript. Testes headless: `G=/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe; timeout 90 $G --headless --path . -s "$PWD/_dev/tests/<arquivo>.gd"` (padrão dos testes: `extends SceneTree`, `check(cond, msg)`, imprime `RESULT failures=N`, sai com código 1 se falhar). Rodar `$G --headless --path . --import` depois de criar `class_name` ou asset novo.

**Spec:** `docs/superpowers/specs/2026-12-03-chuva-de-flechas-design.md`

## Global Constraints

- ID do upgrade: `arrow_rain`. Fonte de dano: `"arrow_rain"`. Nível máximo 4.
- Exclusivo com `multi_arrow` e `double_arrows` (mesmo grupo em TODAS as listas de grupos exclusivos).
- Gatilho por nível (ataques): `[5, 5, 4, 3]`. Flechas: `[5, 7, 7, 9]`. Dano por flecha (fração do dano da flecha principal): `[0.50, 0.60, 0.60, 0.70]`. Raio: `[45, 45, 45, 60]` px.
- Diamante: 2ª chuva no mesmo centro 0,35 s depois; raio ×1,2 nas duas.
- Elemental com força de flecha EXTRA (`is_primary = false`). Cadeia de Raios e atordoamento da Pedra: no máx. 1 por chuva, sem tocar `_chain_attack_used`/`_stone_stun_attack_used`.
- A flecha da chuva NÃO aplica: perfuração, ricochete, Gráviton, Repulsor, espectral, rastro de fogo da flecha, crítico (direto e dentro de queima/cadeia), Esquivando, Adrenalina, Arbusto (bônus, cura, tinta), knockback.
- Pedra e Maré explodem onde caem, mesmo sem inimigo; respingo da Pedra na chuva = 20 px de raio.
- Todo texto visível vira key em `assets/i18n/translations.csv` (colunas `keys,pt_BR,en,es,fr`); `.text` dinâmico com `tr()`.
- Testes não podem alterar o `settings.cfg` real (`$APPDATA/Godot/app_userdata/Twilight Quiver/settings.cfg`): faça backup antes e `cmp` depois. Testes que instanciam o player zeram `p._diamond_upgrade_id = ""` (o settings real tem diamante equipado), exceto os que testam o diamante.
- Não bumpar versão nem criar arquivo de release notes. Commit só nos passos de commit; mensagem termina com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Timers de jogo com `get_tree().create_timer(t, false)` (não rodam com o jogo pausado).

## Review Focus

1. **Jogo pausado no meio da chuva** — as flechas restantes esperam o despause (nada cai pausado). Teste na Task 3.
2. **Player morre / wave acaba no meio da chuva** — flechas agendadas não nascem com o player morto e não dão erro. Teste na Task 3.
3. **Mira muito longe ou fora do mapa** — o centro é limitado a 330 px do player; nunca cai a 1000 px. Teste na Task 3.
4. **Aliados e estruturas dentro do círculo** — a chuva só acerta nós do grupo `enemy` (nunca `ally`/`tank_ally`/`structure`). Teste na Task 2.
5. **Boss com escudo / imune a CC** — a cadeia não sai de alvo `boss_shielded`; o atordoamento usa `apply_stun` do alvo (que já ignora imunes). Teste na Task 2.

---

### Task 1: Nível, contador e gatilho no player

**Files:**
- Modify: `scripts/player/player.gd` (vars de nível perto de `double_arrows_level` ~116; sinais perto de `ricochet_counter_changed` ~56; `_release_arrow` ~1156; `DIAMOND_ELIGIBLE` ~2695; `_DIAMOND_EXCLUSIVE_GROUPS` ~2706; `apply_upgrade` ~4460; `get_upgrade_count` ~4725; perto de `reset_graviton_counter` ~5574)
- Modify: `scripts/systems/wave_manager.gd:432` (onde chama `reset_graviton_counter()`)
- Test: `_dev/tests/test_arrow_rain_counter.gd`

**Interfaces:**
- Produces:
  - `var arrow_rain_level: int = 0`
  - `signal arrow_rain_counter_changed(counter: int, level: int)` — `counter` = ataques desde a última chuva (0..limiar-1).
  - `signal arrow_rain_cast(center: Vector2)` — emitido a cada chuva disparada (HUD pisca).
  - `const ARROW_RAIN_TRIGGER: Array[int] = [5, 5, 4, 3]`
  - `func _arrow_rain_threshold() -> int`
  - `func _cast_arrow_rain(center: Vector2) -> void` (nesta task: só emite `arrow_rain_cast`; corpo real na Task 3)
  - `func _arrow_rain_center() -> Vector2` (mira limitada; corpo real na Task 3, aqui pode retornar `get_global_mouse_position()`)
  - `func reset_arrow_rain_counter() -> void` (zera e emite)
  - `apply_upgrade("arrow_rain")`, `get_upgrade_count("arrow_rain")`

- [ ] **Step 1: Write the failing test** `_dev/tests/test_arrow_rain_counter.gd`. Instancia `res://scenes/player/player.tscn` num mundo (grupo `world`), zera o diamante, conecta `arrow_rain_cast` num contador local e chama `p._release_arrow()` direto. Asserções:

```gdscript
check(p.get_upgrade_count("arrow_rain") == 0, "começa sem")
p.apply_upgrade("arrow_rain")
check(p.get_upgrade_count("arrow_rain") == 1, "L1")
for i in 4: p._release_arrow()
check(casts == 0 and p._arrow_rain_counter == 4, "L1: 4 ataques sem chuva")
p._release_arrow()
check(casts == 1 and p._arrow_rain_counter == 0, "L1: 5º ataque solta a chuva e zera")
p.apply_upgrade("arrow_rain"); p.apply_upgrade("arrow_rain")   # L3
for i in 4: p._release_arrow()
check(casts == 2, "L3: a cada 4")
p.apply_upgrade("arrow_rain")   # L4
for i in 3: p._release_arrow()
check(casts == 3, "L4: a cada 3")
for i in 9: p.apply_upgrade("arrow_rain")
check(p.arrow_rain_level == 4, "capa em 4")
# subir de nível com contador alto: próximo ataque solta
# (L1 com contador 4 → compra L3 → limiar 4 → próximo ataque dispara)
# Tilisko não conta: p.tilisko_level = 1, chama p._fire_tilisko_shots(...) e confere _arrow_rain_counter inalterado
p.reset_arrow_rain_counter()
check(p._arrow_rain_counter == 0, "reset")
check("arrow_rain" in p.DIAMOND_ELIGIBLE, "diamante pode sortear")
check(p._DIAMOND_EXCLUSIVE_GROUPS.any(func(g): return "arrow_rain" in g and "multi_arrow" in g), "grupo exclusivo do diamante")
```

- [ ] **Step 2: Run it** — Expected: FAIL / parse error (`arrow_rain_level`/`_arrow_rain_counter` não existem).

- [ ] **Step 3: Implement** em `player.gd`:
  - vars/sinais/const/funções do bloco Interfaces;
  - em `_release_arrow`, depois do bloco do Repulsor e antes de `_build_volley()`: se `arrow_rain_level > 0`, `_arrow_rain_counter += 1`; se `>= _arrow_rain_threshold()`, zera e chama `_cast_arrow_rain(_arrow_rain_center())`; emite `arrow_rain_counter_changed(_arrow_rain_counter, arrow_rain_level)`. Tilisko não passa por `_release_arrow`, então não conta.
  - `apply_upgrade`: `"arrow_rain": arrow_rain_level = mini(arrow_rain_level + 1, 4)` + emitir o contador (pra HUD aparecer na compra).
  - `get_upgrade_count`: `"arrow_rain": return arrow_rain_level`.
  - `DIAMOND_ELIGIBLE` += `"arrow_rain"`; `_DIAMOND_EXCLUSIVE_GROUPS` grupo Salva vira `["multi_arrow", "double_arrows", "arrow_rain"]`.
  - `wave_manager.gd:432`: ao lado de `player.reset_graviton_counter()`, chamar `player.reset_arrow_rain_counter()` (com `has_method`).

- [ ] **Step 4: Run it** — Expected: `RESULT failures=0`.

- [ ] **Step 5: Commit** — `feat(chuva): nível, contador e gatilho da Chuva de Flechas no player`

---

### Task 2: Modo chuva na flecha (`arrow.gd`) + `ArrowRainCtx`

**Files:**
- Create: `scripts/skills/arrow_rain_ctx.gd`
- Modify: `scripts/skills/arrow.gd` (vars; `_ready` ~255; `_physics_process` ~699; `_proc_chain_lightning` ~1660; `_consume_stone_stun_token` ~1241; novo `_rain_land`)
- Modify: `scripts/player/player.gd` `_spawn_arrow` ~1362
- Test: `_dev/tests/test_arrow_rain_arrow.gd`

**Interfaces:**
- Consumes: `arrow_rain_level` (Task 1).
- Produces:
  - `class_name ArrowRainCtx extends RefCounted` com `var chain_used: bool = false`, `var stun_used: bool = false`, `func try_chain() -> bool`, `func try_stun() -> bool` (retornam true só na 1ª chamada).
  - Em `arrow.gd`: `var is_rain: bool = false`, `var rain_ctx: ArrowRainCtx = null`, consts `RAIN_FALL_HEIGHT := 90.0`, `RAIN_FALL_TIME := 0.25`, `RAIN_IMPACT_RADIUS := 12.0`, `RAIN_STONE_SPLASH_RADIUS := 20.0`, `RAIN_STICK_TIME := 0.6`, `func _rain_land() -> void`.
  - Em `player.gd`: `_spawn_arrow(...)` ganha o último parâmetro `rain_ctx: ArrowRainCtx = null` e passa a **retornar o nó** (`-> Node`; chamadas existentes ignoram o retorno). `func _spawn_rain_arrow(landing: Vector2, dmg_mult: float, ctx: ArrowRainCtx) -> Node` chama `_spawn_arrow(Vector2.DOWN, dmg_mult, false, false, false, false, false, landing, "arrow_rain", true, false, ctx)`.

- [ ] **Step 1: Write the failing test** `_dev/tests/test_arrow_rain_arrow.gd`. Mundo + player (diamante zerado, `arrow_damage_multiplier` conhecido) + inimigos falsos (`Node2D` no grupo `enemy` com `hp`, `take_damage(d)` que soma `taken`, `apply_knockback` que marca `knocked`, `apply_stun(t)` que marca `stunned`). Asserções:

```gdscript
var ctx := ArrowRainCtx.new()
var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ctx)
check(a.is_rain and not a.body_entered.is_connected(a._on_hit), "sem colisão na queda")
check(a.global_position.is_equal_approx(enemy.global_position), "origem no ponto de impacto")
check(enemy.taken == 0.0, "nada de dano antes de tocar o chão")
await create_timer(0.4).timeout
check(is_equal_approx(enemy.taken, base_dmg * 0.5), "acerta 1 inimigo com 50%")
check(not enemy.knocked, "sem knockback")
check(other_enemy_20px_away.taken == 0.0, "só 1 alvo por flecha (raio 12)")
# exclusões: com perfuracao_level/graviton_level/ricochet_arrow_level/spectral_arrow_level/critical_chance (100% crit)
# ligados, a flecha da chuva sai com is_piercing/is_graviton/is_ricochet = false, suppress_spectral = true e dano sem crit
# Arbusto: com arbusto_hide_active = true e bônus/cura > 0 → a.damage não soma o bônus, a.arbusto_heal_on_hit == 0, modulate normal
# Esquivando/Adrenalina: notify_esquivando_hit / adrenalina_try_heal NÃO chamados (stub no player ou contadores do player inalterados)
# Fogo L1: a.is_fire, a.burn_dps == p._fire_burn_dps() * 0.6, a.fire_trail_enabled == false; após o pouso o inimigo tem BurnDoT
# Gelo L2: a.is_ice, freeze_dps * 0.6, e NÃO cria a área de lentidão (is_primary_arrow == false)
# Cadeia: duas flechas com o MESMO ctx sobre dois alvos agrupados → só 1 cadeia (ChainVfx/inimigos extras tomam dano 1×);
#   e p._chain_attack_used continua como estava (não consome o token do ataque)
# Pedra: duas flechas mesmo ctx → só 1 apply_stun; flecha caindo em chão vazio cria StoneAoE com radius == 20
# Maré: flecha em chão vazio aplica a vulnerabilidade em área (inimigo a 15 px recebe TideVulnerability)
# Aliado/estrutura: nó em "ally"/"structure" no ponto de impacto não toma dano (Review Focus 4)
# Boss com escudo: alvo em "boss_shielded" → cadeia não dispara a partir dele (Review Focus 5)
# Painel de dano: a fonte registrada é "arrow_rain"
```

- [ ] **Step 2: Run it** — Expected: FAIL (`ArrowRainCtx` não existe). Rodar `--import` antes.

- [ ] **Step 3: Implement**
  - `arrow_rain_ctx.gd` conforme Interfaces.
  - `_spawn_arrow`: quando `rain_ctx != null`: não aplica bônus/cura/tinta do Arbusto, não liga rastro de fogo (`fire_trail_enabled` fica false), seta `arrow.is_rain = true`, `arrow.rain_ctx = rain_ctx`, `arrow.volley_id = -1`, `arrow.telemetry_source_id = "arrow_rain"`, `arrow.telemetry_source_id_extra = ""`. O resto (elementais com `is_primary = false`) segue o caminho normal. Retorna `arrow`.
  - `arrow.gd`:
    - `_ready`: se `is_rain`, **não** conecta `body_entered`, limpa/esconde o `Trail`, e não arma o lifetime normal.
    - Queda: o nó raiz fica parado no ponto de impacto com `rotation = PI/2` (apontando pra baixo); os filhos visuais (`Sprite2D`, `FireSprite`, `StoneSprite` e o que os `_apply_*_visuals` criarem) começam deslocados `RAIN_FALL_HEIGHT` px pra cima na tela (local `-x`) e um tween leva a 0 em `RAIN_FALL_TIME`; ao terminar chama `_rain_land()`. `_physics_process` retorna cedo se `is_rain`. Sombra no chão crescendo é opcional (decisão do builder).
    - `_rain_land()`: acha o inimigo válido mais próximo em `RAIN_IMPACT_RADIUS` (só grupo `enemy`; ignora `ally`, `tank_ally`, `structure`, mortos). Com alvo: maldição antes do dano; `take_damage(damage)` **sem** crit/curva de perfuração; `_notify_player_dmg_kill(damage, "arrow_rain", ...)`; som de impacto; `_proc_chain_lightning(target)`; queima; gelo (sem área: `is_primary_arrow` é false); Maré `_apply_tide_on_hit(target_pos, target)`; Pedra: `do_stun = rain_ctx.try_stun()` (com `stone_arrow_level > 0` no player), stun sem multiplicador de crit, AoE com raio `RAIN_STONE_SPLASH_RADIUS`. Sem alvo: Pedra → AoE de chão (`STONE_LAND_PCT`, raio 20, `try_stun`); Maré → `_apply_tide_on_hit(global_position)`. Depois: Pedra/Maré `_die()`; senão `_stick_in_place(RAIN_STICK_TIME)` (sem dano).
    - `_proc_chain_lightning`: se `is_rain`, o gate usa `rain_ctx.try_chain()` no lugar de `consume_chain_proc_token()`, e o crítico por alvo encadeado fica desligado (mult 1.0).
    - Queima sem crítico: a `BurnDoT` criada por flecha de chuva não rola `roll_crit_dot` (adicionar `var no_crit: bool` em `scripts/skills/burn_dot.gd`, setado por `_apply_burn_to` quando `is_rain`; ao dar refresh num BurnDoT existente não muda o flag dele).
    - `_on_hit`, `_on_lifetime_expired` e o tiro normal não mudam.

- [ ] **Step 4: Run it** — Expected: `RESULT failures=0`. Rodar também `test_arrow_glow`, `test_balance_fire_leno` e todo `_dev/tests/test_*chain*`, `*stone*`, `*tide*`, `*spectral*` existentes — Expected: todos passam (tiro normal intacto).

- [ ] **Step 5: Commit** — `feat(chuva): modo chuva na flecha (cai do céu, só elemental, 1 raio/stun por chuva)`

---

### Task 3: Lançar a chuva (`_cast_arrow_rain`) + diamante

**Files:**
- Modify: `scripts/player/player.gd`
- Test: `_dev/tests/test_arrow_rain_cast.gd`

**Interfaces:**
- Consumes: `_spawn_rain_arrow`, `ArrowRainCtx` (Task 2); `_cast_arrow_rain`, `_arrow_rain_center`, `arrow_rain_cast` (Task 1).
- Produces: consts `ARROW_RAIN_COUNT := [5, 7, 7, 9]`, `ARROW_RAIN_DMG := [0.5, 0.6, 0.6, 0.7]`, `ARROW_RAIN_RADIUS := [45.0, 45.0, 45.0, 60.0]`, `ARROW_RAIN_MAX_DIST := 330.0`, `ARROW_RAIN_SPREAD_TIME := 0.4`, `ARROW_RAIN_DIAMOND_DELAY := 0.35`, `ARROW_RAIN_DIAMOND_RADIUS_MULT := 1.2`; `func _arrow_rain_radius() -> float`; `func _arrow_rain_points(center: Vector2, radius: float, count: int) -> Array[Vector2]`.

- [ ] **Step 1: Write the failing test** `_dev/tests/test_arrow_rain_cast.gd`:

```gdscript
# L1: 5 flechas, todas dentro do raio 45 do centro, dano 0.5
# L4: 9 flechas, raio 60, dano 0.7
# _arrow_rain_points com 2 inimigos dentro do círculo: ≥ floor(count/2) pontos a ≤ 1 px de um inimigo
# _arrow_rain_points sem inimigos: count pontos, todos dentro do raio
# centro: mouse a 1000 px → _arrow_rain_center() a ≤ 330 px do player (Review Focus 3)
# escalonamento: logo após o cast existem < count flechas de chuva; após ARROW_RAIN_SPREAD_TIME + 0.05 existem count
# pausa: cast, get_tree().paused = true, espera 0.6 s real → nenhuma flecha nova nasceu; despausa → completa (Review Focus 1)
# player morto: cast e p.is_dead = true logo depois → nenhuma flecha nova, sem erro (Review Focus 2)
# cada chuva tem seu próprio ArrowRainCtx (duas chuvas seguidas: ctx diferentes)
# diamante (p._diamond_upgrade_id = "arrow_rain"): 2 chuvas, a 2ª 0.35 s depois no MESMO centro, raio = base × 1.2, ctx próprio
```

- [ ] **Step 2: Run it** — Expected: FAIL.

- [ ] **Step 3: Implement**
  - `_arrow_rain_center()`: `get_global_mouse_position()` limitado a `ARROW_RAIN_MAX_DIST` do player.
  - `_arrow_rain_radius()`: `ARROW_RAIN_RADIUS[lv-1]`, ×`ARROW_RAIN_DIAMOND_RADIUS_MULT` se `is_diamond("arrow_rain")`.
  - `_arrow_rain_points()`: inimigos válidos (grupo `enemy`) dentro do círculo; `floor(count/2)` pontos nas posições deles (distribuídos em rodízio), o resto aleatório uniforme no disco; ordem embaralhada.
  - `_cast_arrow_rain(center)`: emite `arrow_rain_cast(center)`; cria `ArrowRainCtx`; pra cada ponto i agenda (`create_timer(i * ARROW_RAIN_SPREAD_TIME / count, false)`) `_spawn_rain_arrow(pt, ARROW_RAIN_DMG[lv-1], ctx)` com guarda `if is_dead or not is_inside_tree(): return`. Diamante: agenda (timer 0.35 s, `false`) uma 2ª chamada interna com o mesmo `center` e um ctx novo (a 2ª não agenda uma 3ª).
  - Som: tocar 1× um som de flecha existente no início da chuva (sem asset novo).

- [ ] **Step 4: Run it** — Expected: `RESULT failures=0`; `test_arrow_rain_counter` e `test_arrow_rain_arrow` continuam passando.

- [ ] **Step 5: Commit** — `feat(chuva): lançar a chuva na mira, escalonada, e diamante (2ª chuva + área maior)`

---

### Task 4: Loja, boas-vindas, textos e carta

**Files:**
- Modify: `scripts/ui/wave_shop.gd` (`UPGRADE_POOL` ~66; `EXCLUSIVE_PAIRS` ~101; descs ~146 + `_get_upgrade_descs_array` ~1402; `UPGRADE_CATEGORIES` ~1570; `UPGRADE_TITLE_COLORS` ~1801; `_augment_title_for` ~4252)
- Modify: `scripts/systems/wave_manager.gd` (`FREE_UPGRADE_POOL` ~1672; grupo exclusivo ~1827; `FREE_REWARD_CARD_PATHS` ~2028)
- Modify: `assets/i18n/translations.csv`
- Modify: `_dev/ferramentas-ui/desenhar_carta_flechas.gd` (modo `chuva`)
- Create: `assets/Hud/shop/upgrade/arrow_rain.png`
- Test: `_dev/tests/test_arrow_rain_shop.gd`

**Interfaces:**
- Produces: `const ARROW_RAIN_DESCS: Array[String] = ["SHOP_ARROW_RAIN_DESC_1", ..._4]`; carta em `res://assets/Hud/shop/upgrade/arrow_rain.png` (152×47, 4 quadros 38×47).

- [ ] **Step 1: Write the failing test** `_dev/tests/test_arrow_rain_shop.gd`:

```gdscript
check(shop.UPGRADE_POOL.any(func(u): return u.id == "arrow_rain" and u.max_level == 4), "na loja")
check(shop.EXCLUSIVE_PAIRS.any(func(g): return g.has("arrow_rain") and g.has("multi_arrow") and g.has("double_arrows")), "exclusivo na loja")
check(wm.FREE_UPGRADE_POOL.any(func(u): return u.id == "arrow_rain"), "no boas-vindas")
# grupo exclusivo do wave_manager (~1827) contém os 3
check(shop.UPGRADE_CATEGORIES["arrow_rain"] == "SHOP_UPG_CAT_ARROW_VOLLEY", "categoria")
check(shop._get_upgrade_descs_array("arrow_rain").size() == 4, "4 descs")
check(shop._augment_title_for("arrow_rain") == "SHOP_UPG_ARROW_RAIN", "título do ver mais")
for loc in ["pt_BR", "en", "es", "fr"]:
	TranslationServer.set_locale(loc)
	for k in ["SHOP_UPG_ARROW_RAIN", "SHOP_ARROW_RAIN_DESC_1", "SHOP_ARROW_RAIN_DESC_2", "SHOP_ARROW_RAIN_DESC_3", "SHOP_ARROW_RAIN_DESC_4", "SHOP_DIAMANTE_DESC_ARROW_RAIN", "DMG_PANEL_ARROW_RAIN"]:
		check(tr(k) != k, "%s traduzida em %s" % [k, loc])
check(load("res://assets/Hud/shop/upgrade/arrow_rain.png").get_size() == Vector2(152, 47), "carta 4×38×47")
check(ResourceLoader.exists(wm.FREE_REWARD_CARD_PATHS["arrow_rain"]), "arte no boas-vindas")
# exclusividade na prática: player com multi_arrow_level=1 → _roll_upg_slots nunca oferece arrow_rain (rolar 200×)
```

- [ ] **Step 2: Run it** — Expected: FAIL.

- [ ] **Step 3: Implement**
  - Em toda lista acima, `arrow_rain` entra ao lado de `double_arrows` (`{"id": "arrow_rain", "name": "SHOP_UPG_ARROW_RAIN", "max_level": 4}` nos pools; título `#3d1500`; categoria `SHOP_UPG_CAT_ARROW_VOLLEY`; `FREE_REWARD_CARD_PATHS["arrow_rain"] = "res://assets/Hud/shop/upgrade/arrow_rain.png"`). Preço: o mesmo caminho de `double_arrows` em `_get_upgrade_price` (se houver tabela por id, copiar a de `double_arrows`).
  - CSV (aspas onde há vírgula):

| key | pt_BR | en | es | fr |
|---|---|---|---|---|
| SHOP_UPG_ARROW_RAIN | Chuva de Flechas | Arrow Rain | Lluvia de Flechas | Pluie de flèches |
| SHOP_ARROW_RAIN_DESC_1 | A cada 5 ataques, cai uma chuva de 5 flechas na mira (50% do dano). Aplica o elemental | Every 5 attacks, a rain of 5 arrows falls on your aim (50% damage). Applies your elemental | Cada 5 ataques, cae una lluvia de 5 flechas en tu mira (50% del daño). Aplica tu elemental | Toutes les 5 attaques, une pluie de 5 flèches tombe sur ta visée (50 % des dégâts). Applique ton élémentaire |
| SHOP_ARROW_RAIN_DESC_2 | Chuva de 7 flechas com 60% do dano | Rain of 7 arrows dealing 60% damage | Lluvia de 7 flechas con 60% del daño | Pluie de 7 flèches à 60 % des dégâts |
| SHOP_ARROW_RAIN_DESC_3 | A chuva cai a cada 4 ataques | The rain falls every 4 attacks | La lluvia cae cada 4 ataques | La pluie tombe toutes les 4 attaques |
| SHOP_ARROW_RAIN_DESC_4 | A cada 3 ataques: 9 flechas, 70% do dano e área maior | Every 3 attacks: 9 arrows, 70% damage and a larger area | Cada 3 ataques: 9 flechas, 70% del daño y área mayor | Toutes les 3 attaques : 9 flèches, 70 % des dégâts et zone plus grande |
| SHOP_DIAMANTE_DESC_ARROW_RAIN | 💎 cai uma segunda chuva logo depois e a área fica maior | 💎 a second rain falls right after and the area grows | 💎 cae una segunda lluvia justo después y el área es mayor | 💎 une deuxième pluie tombe juste après et la zone s'agrandit |
| DMG_PANEL_ARROW_RAIN | Chuva de Flechas | Arrow Rain | Lluvia de Flechas | Pluie de flèches |

  - Depois de editar o CSV: `--import` (gera os `.translation`).
  - Carta: modo `chuva` no gerador — base = `multi_arrow.png` atual com os pixels `SHAFT`/`HEAD`/`FLETCH` (as flechas do leque) trocados por `BG`; desenha flechas suaves **caindo** (apontando pra baixo, curtas, em colunas escalonadas) só sobre o fundo `BG`, quantidade por nível `[3, 5, 7, 9]`; salva em `assets/Hud/shop/upgrade/arrow_rain.png`. Rodar: `... -- chuva`.

- [ ] **Step 4: Run it** — Expected: `RESULT failures=0`.

- [ ] **Step 5: Commit** — `feat(chuva): Chuva de Flechas na loja, boas-vindas, textos e carta própria`

---

### Task 5: HUD (contador + chip), build, painel de dano, dev

**Files:**
- Modify: `scenes/ui/hud.tscn` (novo `RainCounterIcon`, cópia do `GravitonCounterIcon` ~798 com `Sprite` apontando pro ícone novo)
- Modify: `scripts/ui/hud.gd` (`@onready` perto de `graviton_counter_icon` ~144; conexão dos sinais onde `graviton_counter_changed` é conectado; `UPGRADE_DISPLAY_ORDER` ~189 / caps ~198 / paths ~215; `_BUILD_UPGRADE_IDS` ~2250/~2466; lista de ícones reposicionáveis ~1343)
- Modify: `scripts/ui/run_build_modal.gd` ~43, `scripts/ui/build_modal_test.gd` ~15, `scripts/ui/damage_panel.gd` ~28, `scripts/ui/dev/dev_catalog.gd` ~17, `scripts/ui/dev_panel.gd` ~24, `scripts/systems/skin_loadout.gd` ~571
- Create: `_dev/ferramentas-ui/desenhar_icone_chuva.gd` → `assets/Hud/skillsIcons/arrow_rain_counter.png` (mesmo tamanho do ícone do Gráviton; flechas caindo em tons claros/cinza pra aceitar tinta)
- Test: `_dev/tests/test_arrow_rain_hud.gd`

**Interfaces:**
- Consumes: `arrow_rain_counter_changed`, `arrow_rain_cast` (Task 1).
- Produces: `func _on_arrow_rain_counter_changed(counter: int, level: int) -> void`, `func _on_arrow_rain_cast(_center: Vector2) -> void`, `const RAIN_ICON_COLORS := {"fire": Color(1.0, 0.55, 0.2), "ice": Color(0.55, 0.85, 1.0), "curse": Color(0.72, 0.38, 1.0), "chain": Color(1.0, 0.92, 0.4), "stone": Color("a8a29a"), "tide": Color("5ab4e6"), "none": Color("c98a5e")}`.

- [ ] **Step 1: Write the failing test** `_dev/tests/test_arrow_rain_hud.gd`:

```gdscript
check(not hud.rain_counter_icon.visible, "escondido sem o upgrade")
p.apply_upgrade("arrow_rain")
check(hud.rain_counter_icon.visible, "aparece ao comprar")
hud._on_arrow_rain_counter_changed(0, 1)
check(label.text == "1", "mostra o próximo ataque")
hud._on_arrow_rain_counter_changed(4, 1)
check(label.text == "5" and label_is_yellow, "5º ataque iminente: número amarelo")
hud._on_arrow_rain_counter_changed(2, 4)
check(label_is_yellow, "L4: 3º ataque iminente")
p.fire_arrow_level = 1; hud._on_arrow_rain_counter_changed(0, 1)
check(sprite.self_modulate.is_equal_approx(hud.RAIN_ICON_COLORS.fire), "tinta do elemental")
hud._on_arrow_rain_cast(Vector2.ZERO)
# pisca: algum valor de flash > 0 logo após, e volta a 0 em ~0.4 s
check(hud.UPGRADE_DISPLAY_ORDER.has("arrow_rain") and hud._BUILD_UPGRADE_IDS.has("arrow_rain"), "chip + build")
check(damage_panel.SOURCE_LABELS["arrow_rain"] == "DMG_PANEL_ARROW_RAIN", "painel de dano")
check(DevCatalog.GROUPS.any(func(g): return "arrow_rain" in g.ids), "dev catalog")
# skin_loadout._UPGRADE_IDS e run_build_modal categorias contêm arrow_rain
# ícone entra no reposicionamento: com dash + chuva, os dois ícones não se sobrepõem
```

- [ ] **Step 2: Run it** — Expected: FAIL.

- [ ] **Step 3: Implement**
  - `RainCounterIcon` no `.tscn` (copiar `GravitonCounterIcon` com nomes/uids novos); `@onready var rain_counter_icon`.
  - `_on_arrow_rain_counter_changed`: mesmo visual de `_update_pull_push_counter`, com limiar `ARROW_RAIN_TRIGGER[level-1] - 1`; `Sprite.self_modulate` = cor do elemental ativo do player (checar `fire_arrow_level`, `ice_arrow_level`, `curse_arrow_level`, `chain_lightning_level`, `stone_arrow_level`, `tide_arrow_level`; nenhum → `"none"`).
  - `_on_arrow_rain_cast`: pisca o ícone (tween de `modulate` pra branco forte e volta em ~0,3 s).
  - Em toda lista do bloco Files, `arrow_rain` ao lado de `double_arrows`; chip usa `res://assets/Hud/shop/upgrade/arrow_rain.png`, cap 4.
  - Ícone gerado pelo script novo; `--import`.

- [ ] **Step 4: Run it** — Expected: `RESULT failures=0`.

- [ ] **Step 5: Commit** — `feat(chuva): contador da chuva na HUD, chip, build, painel de dano e dev`

---

### Task 6: Verificação final

- [ ] **Step 1:** Backup do `settings.cfg`; rodar a suíte inteira (`for t in _dev/tests/test_*.gd ...`), Expected: 0 falhas (se `test_chain_diamond` falhar uma vez, rodar de novo — é aleatório e conhecido); `cmp` do `settings.cfg` igual.
- [ ] **Step 2:** Vídeo de conferência (janela + `--write-movie`, script em scratchpad): player com Chuva L4 + Fogo atirando num grupo de inimigos; outro com Gelo; outro com diamante. Converter pra mp4 em `_dev/ferramentas-ui/chuva_flechas_previa.mp4` e mostrar ao Rafa.
- [ ] **Step 3:** Atualizar memória (`feature_arrow_rain.md` + linha no `MEMORY.md`). Sem bump de versão.
