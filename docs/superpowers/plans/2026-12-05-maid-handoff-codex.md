# Handoff pro Codex — base feminina + skin Maid

Leia nesta ordem:
1. `docs/superpowers/specs/2026-12-04-skin-maid-base-feminina-design.md` (o design aprovado — autoridade)
2. `docs/superpowers/plans/2026-12-04-skin-maid-base-feminina.md` (plano de 7 tarefas, com testes e interfaces)
3. este arquivo (onde parou + decisões tomadas depois do plano)

## Onde trabalhar
- Pasta: `.claude/worktrees/maid-base-feminina` (worktree do repo Twilight-Quiver), branch `feature/maid-base-feminina`,
  criada a partir da `main` em `23675c3`. **Não mexer na `main`**, não dar push, não mergear sem o Rafa pedir.
- Commits locais por tarefa no branch estão liberados pelo Rafa. **Não subir versão** em `project.godot`.
- Commitar sempre **por caminho explícito**: rodar o Godot nesta pasta deixa ~330 `*.png.import` modificados
  (ruído de versão de import) — **nunca commitar esses**. Só os `.png.import` dos PNGs novos da tarefa.

## Comandos
- Teste/gerador: `timeout 90 /c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe --headless --path . -s "$PWD/_dev/tests/<teste>.gd"` (Git Bash; troque o caminho pros geradores em `_dev/ferramentas-skin/`).
- Import de PNG novo (necessário antes de `load()`): `timeout 590 <godot> --headless --path . --import` e confira os `.png.import` novos.
- Sem python; ffmpeg existe. `.gd` são CRLF, UTF-8 sem BOM (não usar `Set-Content` do PowerShell).
- Teste que grava `user://settings.cfg` faz backup/restore dos bytes (molde `_dev/tests/test_skin_conde_quest.gd`).

## Estado
- `acd126f` — design + plano.
- `3ace050` — **Task 1 primeiro passe** (revisado e aprovado): `gerar_skin_feminina.gd`, `folha_revisao_feminina.gd`,
  `test_skin_feminina_arte.gd` + 7 PNGs (`assets/player/fem/skin|shirt|legs/Default.png`, `assets/player/hair/Long_Hair.png`,
  `assets/Hud/playerHud/fem/head/default.png`, `fem/shirt/default.png`, `hair/long_hair.png`). Relatório completo:
  `.superpowers/sdd/2026-12-04-skin-maid-base-feminina/task-1-report.md` (pasta ignorada pelo git, só existe nesta worktree).
- Commit WIP logo após `3ace050`: edição **pela metade** de `gerar_skin_feminina.gd` (sutiã + mechas na morte/dash).
  O agente parou no meio de "trocar `bust_volume` pelo sutiã e simplificar `make_bodies`" — pode não compilar.
  Termine ou refaça a partir dele.

## Decisões do Rafa depois do plano (2026-12-05)
- **Rosto do retrato aprovado como está** (cílios, olho mais alto, íris maior com brilho, sem olheira, blush).
- **Corpo = V1** (silhueta: cintura 1px mais fina; peito +1px onde cabe) **+ Long_Hair**. A V2 (volume) foi descartada.
- **Novo: sutiã branco no peito do corpo feminino**, igual à tanga do masculino (`#ffffff`, y≈22–23 no masculino),
  pra a cor de pele aparecer. Ele marcou o peito no idle quadro 0 (linhas ~18–20, x ~13–19). Em todos os quadros onde o
  peito aparece (inclusive morte e dash), só subtom claro do branco pra sombra, sem contorno escuro. Tem que continuar
  coberto pela `fem/shirt/Default` (testes de cobertura existentes).
- Sobrancelha: no retrato a sobrancelha é desenhada pelo **cabelo**, não pelo rosto. Com cabelos masculinos ela
  continua grossa; com o Long_Hair fica fina. Ficou assim por enquanto (resolver numa skin futura, se o Rafa pedir).

## O que falta da Task 1 (antes da Task 2)
1. Terminar o sutiã no gerador; manter V1; tirar a saída V2 se simplificar.
2. Long_Hair nas linhas 6–7 (morte deitada, dash) seguindo a cabeça (o WIP já tem `WORLD_STRANDS_BY_FRAME`).
3. Teste novo: no idle quadro 0, `fem/skin/Default.png` tem ≥ 4 pixels `#ffffff` nas linhas 17–21; o `skin/Default.png` masculino tem 0.
4. Rodar o gerador + `test_skin_feminina_arte.gd` (tudo PASS) e regerar as folhas `_dev/conceitos-skin/2026-12-05-feminina-mundo*.png`
   com um ×8 do corpo feminino nu (idle/walk) mostrando o sutiã. **Mostrar pro Rafa antes de seguir.**
5. Step 7 do plano: `--import`; estender `montar_aseprite_skin.gd` com a flag `fem` (lê corpo/camisa/calça de
   `assets/player/fem/` e cabeça/camisa do retrato de `playerHud/fem/`); rodar `-- Feminina Default default fem`.
6. Commit (PNGs + seus `.png.import` + `.aseprite` + scripts/teste).

## Depois: Tasks 2–7 do plano, em ordem
2 base no `SkinLoadout` → 3 retrato por base → 4 seletor Masculino/Feminino → 5 arte da Maid (**parar pro Rafa aprovar**) →
6 Maid na loja de pétalas (350, igual World_Cup) → 7 verificação + playtest do Rafa. Cada tarefa já tem testes, nomes e
assinaturas no plano. Pequenos ajustes pendentes do revisor da Task 1 (não bloqueiam): o gerador tem ~615 linhas
misturando mundo e retrato; não há teste específico do Long_Hair.

## Revisão da Maid após a primeira prévia

O Rafa pediu máscara branca no mundo e no retrato, retirada dos óculos e novo desenho de cabelo e roupa. A segunda prévia usa a máscara da Ghostly_Branca no slot de capa, uma trança lateral castanha e vestido com mangas bufantes e avental na cintura. Nos testes das Tarefas 5 e 6, a peça Maid de capa deve mostrar a máscara branca. A arte aguarda aprovação visual.

Na terceira prévia, o cabelo preenche o alto da cabeça atrás da renda no retrato. A alternativa de paleta suaviza o castanho e reduz os tons da roupa no mundo. Em `_dev/conceitos-skin/`, as prévias `2026-12-05-maid-v3-paletas.png`, `2026-12-05-maid-v3-jogo.mp4` e `2026-12-05-maid-v3-hud.gif` mostram a comparação, as ações no mapa e o ciclo do rosto na loja. A Tarefa 5 aguarda a escolha do Rafa.

O Rafa aprovou a versão de paleta reduzida após a correção da piscada no 9º quadro. A loja vende o kit completo por 350 pétalas.
