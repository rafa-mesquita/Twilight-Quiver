# Escolha de mapa no menu principal — design (curto)

## Intenção
O próximo passo grande do jogo é o mapa 2. Antes dele, o "Iniciar Jogo" passa a abrir uma tela de escolha de mapa: o mapa 1 (**Duskhollow**) liberado, com os recordes do jogador, e o mapa 2 (**Runevault**, covil/templo de pedra) travado ("em breve"). Prepara o jogador pra ideia de mais de um mapa e já deixa o lugar pronto pro mapa 2 entrar.

## Objetivos
- "Iniciar Jogo" abre a tela; clicar no card do Duskhollow inicia a partida como hoje (`res://scenes/main.tscn`, `GameState.dev_mode = false`).
- Card do Duskhollow: captura do mapa (sem player, enquadramento fechado sem bordas), nome, **Wave máxima** (`SkinLoadout.STAT_MAX_WAVE`) e **Recorde até a 21** (`SkinLoadout.STAT_BEST_TIME_W21`, formato `m:ss`, "—" se 0).
- Os 2 bosses do mapa (Macaco Mago `mage_monkey`, Duskrose `duskrose`) em quadradinhos ao lado do nome: colorido se já derrotado (`SkinLoadout.has_killed_boss`), silhueta escura se não.
- Card do Runevault: imagem-teaser própria de covil de pedra (parede de blocos, porta em arco escura, pilares com runas acesas), cadeado pixel art dentro da porta (sem contorno escuro uniforme), "EM BREVE", não clicável, sem hover.
- Botão Voltar (e ESC) volta ao menu principal.
- Todo texto em `assets/i18n/translations.csv` (pt_BR, en, es, fr). "Duskhollow" e "Runevault" iguais nas 4 línguas.

## Não-objetivos
- Mapa 2 de verdade, seleção de mapa persistida, mapa por run no leaderboard.
- Recorde por mapa (só existe 1 mapa; os stats atuais são do Duskhollow).

## Abordagens
- **Cena própria `scenes/ui/map_select.tscn` (escolhida)** — igual leaderboard/settings: tela separada, Voltar, entra em `MenuAudio._MENU_SCENES` pra manter música e clique. Simples e é onde o mapa 2 vai se encaixar.
- Painel sobreposto dentro do `main_menu.tscn` (como o prompt de nickname) — evita troca de cena, mas incha o main_menu e mistura responsabilidades.
- Escolha embutida no próprio botão (submenu na coluna de botões) — não cabe imagem de mapa nem recordes.

## Decisões
- Nomes: mapa 1 **Duskhollow**, mapa 2 **Runevault** (Rafa).
- Bosses acesos depois de derrotados (proposta mostrada na prévia).
- Imagem do card: captura do `main.tscn` com zoom 2x, recorte 572×358 (casa, pinheiros, caminho), salva em `assets/Hud/maps/duskhollow.png`. Teaser do Runevault: pixel art 286×179 gerada por script e salva em `assets/Hud/maps/runevault_teaser.png` (placeholder editável até a arte final do Rafa), exibida 2× com filtro nearest.
- Estilo: StyleBoxFlat dos botões do menu (borda 4px roxa, hover mais claro), fonte Silver, cursor do menu, VersionLabel.

## Fica com quem implementa
- Layout exato dentro do card, cores finas, foco/teclado (setas/Enter entre card e Voltar).
