# Chuva de Flechas — design

Data: 2026-12-03 · Projeto: Twilight Quiver (Godot 4.6.2) · ID do upgrade: `arrow_rain`

## Intenção

Terceira opção da categoria **Salva de flechas**, ao lado de Múltiplas Flechas
(`multi_arrow`, leque garantido) e Flechas Duplas (`double_arrows`, extra por
sorte). As duas atuais disputam "mais flechas na horizontal"; a Chuva abre um
eixo novo: **dano que vem de cima, numa área escolhida pela mira**. Premia quem
mira em grupos e joga de longe; brilha nas waves cheias (19+) e casa com os
elementais (chuva de fogo, de gelo...).

## Decidido pelo Rafa

- Upgrade da categoria Salva de flechas, **exclusivo** com `multi_arrow` e
  `double_arrows` (escolhe 1 dos 3 por run).
- Gatilho por nível: **L1 e L2 a cada 5**, **L3 a cada 4**, **L4 a cada 3**.
- As flechas da chuva **aplicam o efeito do elemental** que o player tiver,
  mas **não** os efeitos de outros upgrades (ex.: Gráviton).
- Cada flecha **cai com o visual do elemental** (fogo em chamas, gelo azul,
  raio amarelo...). Sem elemental, flecha normal.
- **Contador na HUD**, igual aos de Perfurante / Ricochete / Gráviton.
- **Diamante:** uma **segunda chuva** cai logo depois no mesmo lugar, e a
  **área fica levemente maior**.
- Construção: **reusar a flecha normal (`scripts/skills/arrow.gd`) num modo
  "chuva"** (abordagem 1 abaixo).

## Abordagens consideradas

1. **Reusar `arrow.gd` num modo chuva (escolhida).** A chuva cria flechas pelo
   mesmo caminho do tiro normal (`player._spawn_arrow`), com todos os
   modificadores não-elementais desligados. Visual e on-hit de cada elemental
   vêm de graça; precedente: a Flecha Espectral (`is_spectral`). Custo: mais um
   modo dentro de `arrow.gd`.
2. **Cena própria e leve só pra chuva.** Isolada e mais barata em performance,
   mas exigiria refazer/copiar os 6 efeitos e visuais de elemental — fonte
   clássica de "o gelo não funciona na chuva".
3. **Só desenhar a chuva e aplicar dano instantâneo.** Descartada: não entrega
   "cair com o efeito do elemental".

## Comportamento

### Gatilho e contador
- Conta **ataques disparados pelo próprio player** (cada `_release_arrow`),
  acertando ou não — mesmo critério dos contadores existentes. Tiros do
  Tilisko e flechas da própria chuva **não** contam. *(chamada do Claude:
  segue o padrão dos outros contadores, que contam disparo.)*
- No ataque que completa a contagem (5º / 4º / 3º), o tiro normal sai como
  sempre **e** a chuva é disparada; o contador volta a 0.
- Trocar de nível no meio (comprar o L3) mantém o contador, apenas o limite muda
  (se o contador já passou do novo limite, a chuva sai no próximo ataque).
- Reset do contador: mesmo momento em que os outros contadores resetam (ver
  `reset_graviton_counter` e afins), se houver.

### Onde cai
- No **ponto da mira** (posição do mouse no mundo), limitado a uma distância
  máxima do player igual ao alcance efetivo da flecha normal. *(chamada do
  Claude: evita chuva caindo fora da tela.)*
- Círculo de raio **45 px** (L1–L3) e **60 px** (L4). Diamante: **+20%**.
- As flechas caem **escalonadas** ao longo de ~0,4 s (efeito chuva), cada uma
  num ponto do círculo. Se houver inimigos dentro do círculo, cerca de metade
  das flechas mira na posição de inimigos (espalhando entre eles); o resto cai
  em pontos aleatórios. *(chamada do Claude: garante que a chuva acerte algo
  sem virar teleguiada.)*

### Números por nível *(proposta do Claude, aceita na conversa; balance ajustável)*

| Nível | Gatilho (ataques) | Flechas | Dano por flecha | Raio |
|---|---|---|---|---|
| L1 | 5 | 5 | 50% | 45 px |
| L2 | 5 | 7 | 60% | 45 px |
| L3 | 4 | 7 | 60% | 45 px |
| L4 | 3 | 9 | 70% | 60 px |

"Dano por flecha" = fração do dano da flecha principal do player no momento.

### A flecha que cai
- Nasce **no ponto de impacto** (origem no chão, regra de Y-sort do projeto) com
  o **desenho deslocado para cima** (~90 px) e desce até o chão em ~0,25 s,
  apontando para baixo. Sombra no chão crescendo conforme se aproxima. *(chamada
  do Claude, segue o padrão "projétil: origem no chão + visual offsetado".)*
- **Sem colisão durante a queda.** Ao tocar o chão: acerta o **primeiro inimigo
  num raio de impacto ~12 px** (um alvo por flecha). Sem inimigo, fica cravada
  no chão ~0,6 s e some (só visual, sem dano).
- **Aplica:** o elemental ativo, com o mesmo on-hit e visual do tiro normal —
  Fogo (queima), Maldição, Gelo, Cadeia de Raios, Pedra, Maré.
- **Força do elemental (Rafa):** reduzida, igual às **flechas extras** do
  Múltiplas Flechas (`is_primary = false` em `_spawn_arrow`: 60% de queima /
  maldição / congelamento, pedra com `STONE_EXTRA_DMG_MULT`, sem a área de
  lentidão do gelo que é só da principal).
- **Procs de 1× por ataque (Rafa):** a Cadeia de Raios e o atordoamento da
  Pedra disparam **no máximo 1 vez por chuva**, com contador próprio da chuva
  (separado do tiro normal; não consome nem é bloqueado pelo
  `_chain_attack_used` / `_stone_stun_attack_used` do ataque). Com diamante,
  cada uma das 2 chuvas tem o seu.
- **Pedra e Maré ao tocar o chão (Rafa):** **sempre explodem onde caem**,
  mesmo sem inimigo, e a Maré deixa a área vulnerável (debuff da Maré em área,
  como o tiro normal). Respingo da Pedra reduzido para ~20 px de raio (o normal
  é 55 px, maior que o círculo da chuva). *(raio: chamada do Claude, aceita na
  conversa)*
- **Não aplica:** perfuração, ricochete, Gráviton, Repulsor, espectral,
  rastros de fogo da flecha.
- **Crítico (Rafa, 2026-12-03: "tem que critar"):** a flecha da chuva **crita
  igual a uma flecha extra normal**, em tudo: acerto direto (`roll_crit`, com o
  número amarelo), queima (`roll_crit_dot`), crítico por alvo da cadeia, ticks
  de gelo/maldição, dano do respingo da Pedra e duração do atordoamento da Pedra.
  *(Substitui a chamada anterior do Claude de tirar o crítico da chuva.)*
- Não procca coisas que dependem de "flecha da salva" (buff do Tilisko etc.):
  conta como fonte própria.
- *(chamada do Claude, seguindo a regra "só o elemental")* Também **não**
  aplica: stacks do Esquivando, cura da Adrenalina, buff/cura/+5 de dano/tinta
  do Arbusto (Pai do Verde), knockback.
- Fonte de dano própria: `arrow_rain` (painel de dano TAB).

### Diamante
- Depois da 1ª chuva, uma **2ª chuva** idêntica cai no **mesmo centro** ~0,35 s
  depois.
- **Raio +20%** nas duas.
- Texto: `💎 cai uma segunda chuva logo depois e a área fica maior`.

## HUD — contador
- Ícone novo `RainCounterIcon` na fileira de contadores (mesmo molde de
  `GravitonCounterIcon` em `scenes/ui/hud.tscn` / `_update_pull_push_counter`
  em `hud.gd`).
- Número = próximo ataque da sequência (1…5 / 1…4 / 1…3).
- Quando o **próximo** ataque solta a chuva: ícone em cor cheia + número
  amarelo (igual aos outros). Fora disso: escurecido.
- *(chamada do Claude)* O desenho do ícone (flechas caindo) é **tingido pela
  cor do elemental** do player; sem elemental, marrom da carta.
- *(chamada do Claude)* Quando a chuva dispara, o ícone dá uma piscada curta.
- Posição: entra no mesmo sistema de reposicionamento dos ícones de
  skill/contador (`_update_esquivando_icon_position` e vizinhos).

## Carta da loja
- Carta própria `assets/Hud/shop/upgrade/arrow_rain.png` (4 quadros 38×47),
  **mesma família marrom** da carta de Múltiplas Flechas (faixa do título em
  flecha, vinhas por nível), com **flechas suaves caindo** (tom sobre tom) no
  lugar do leque, mais flechas por nível. Gerada por uma variante de
  `_dev/ferramentas-ui/desenhar_carta_flechas.gd`. *(chamada do Claude)*
- Cor do título: `#3d1500` (igual às irmãs).
- Categoria exibida: `SHOP_UPG_CAT_ARROW_VOLLEY` ("Salva de flechas").
- Preço: mesma tabela de `multi_arrow` / `double_arrows`.

## Textos (i18n — `assets/i18n/translations.csv`, colunas pt_BR, en, es, fr)
- `SHOP_UPG_ARROW_RAIN`: Chuva de Flechas / Arrow Rain / Lluvia de Flechas / Pluie de flèches
- `SHOP_ARROW_RAIN_DESC_1`: "A cada 5 ataques, uma chuva de 5 flechas cai na mira (50% do dano)"
- `SHOP_ARROW_RAIN_DESC_2`: "Chuva de 7 flechas com 60% do dano"
- `SHOP_ARROW_RAIN_DESC_3`: "Chuva a cada 4 ataques"
- `SHOP_ARROW_RAIN_DESC_4`: "Chuva a cada 3 ataques: 9 flechas, 70% do dano e área maior"
- Todas mencionam que aplicam o elemental onde fizer sentido (texto final do
  builder, curto, no tom das cartas irmãs).
- `SHOP_DIAMANTE_DESC_ARROW_RAIN`: ver Diamante.
- `DMG_PANEL_ARROW_RAIN`: "Chuva de Flechas" (4 línguas).

## Integração obrigatória (checklist de upgrade novo do projeto)
1. `wave_shop.UPGRADE_POOL` + `EXCLUSIVE_PAIRS` (grupo Salva) + descs
   (`_get_upgrade_descs_array`) + `UPGRADE_CATEGORIES` + `UPGRADE_TITLE_COLORS`
   + `CARD_PATH_OVERRIDES` se precisar + `_augment_title_for`.
2. `wave_manager.FREE_UPGRADE_POOL` + grupo exclusivo de lá +
   `FREE_REWARD_CARD_PATHS`.
3. `player`: nível (`arrow_rain_level`), `get_upgrade_count`, `apply_upgrade`,
   listas de exclusivos/ids do diamante (`player.gd` ~2696/2708), `is_diamond`.
4. `skin_loadout` lista de upgrades (~571), se for a lista de ids válidos.
5. HUD: `UPGRADE_DISPLAY_ORDER`, caps, paths do chip, `_BUILD_UPGRADE_IDS`,
   contador novo.
6. `run_build_modal` categorias; `build_modal_test` se listar ids.
7. Dev: `DevCatalog.GROUPS` (painel repaginado) / `dev_panel` ids.
8. Painel de dano: `damage_panel.SOURCE_LABELS["arrow_rain"]`.

## Fora do escopo
- Rebalancear Múltiplas Flechas / Flechas Duplas.
- Sons novos (usar um som existente de flecha/impacto; som próprio fica pra depois).
- Chuva acionada pelo Tilisko.

## Anti-objetivos
- A chuva **não** pode carregar Gráviton/Repulsor/ricochete/perfuração/espectral.
- Não pode quebrar o tiro normal (o modo chuva é opt-in na flecha).
- Não pode cair longe da tela nem travar o FPS com o diamante no L4
  (até 18 flechas por disparo).

## Testes esperados
- Contador: dispara no 5º/4º/3º ataque por nível; volta a 0; tiro do Tilisko não conta.
- Flecha da chuva: sem colisão na queda; acerta 1 inimigo ao tocar o chão; dano = fração certa.
- Elementais: para cada um dos 6, a flecha da chuva aplica o efeito com força de flecha extra; Gráviton/perfuração/ricochete/espectral/Esquivando/Adrenalina/Arbusto/knockback **não**; crítico **sim**, igual a flecha extra normal (Rafa, 2026-12-03).
- Cadeia e atordoamento da Pedra: no máximo 1 por chuva, mesmo quando o tiro normal do mesmo ataque já usou o dele.
- Pedra/Maré: flecha que cai no chão vazio explode (respingo ~20 px / área vulnerável).
- Exclusividade com `multi_arrow`/`double_arrows` na loja e no boas-vindas.
- Diamante: 2ª chuva no mesmo centro, raio +20%.
- HUD: ícone aparece com o upgrade, número e destaque corretos.
- Integração: `get_upgrade_count`, build/leaderboard, dev catalog, painel de dano.

## Deixado para o builder
- Valores finos de tempo (queda, escalonamento) e a arte exata do ícone/carta,
  dentro do descrito.
- Como o modo chuva entra em `arrow.gd` (flag + ramo no `_physics_process`),
  desde que o tiro normal não mude.
- Texto final das descrições nas 4 línguas.
