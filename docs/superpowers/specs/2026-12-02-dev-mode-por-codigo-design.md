# Dev mode liberado por código — design curto

**Pedido (Rafa):** na próxima versão, o dev mode fica liberado pra quem tiver um código longo. O botão de acesso fica escondido em algum lugar do menu.

**Por quê:** hoje só um build de debug mostra o dev mode. Com isso, pra mandar o dev mode a um amigo o Rafa precisa gerar um build especial. Com código, ele manda o build normal do launcher e passa o código só pra quem quiser.

## Decidido com o Rafa
- **Abordagem A:** um código só, checado no próprio jogo.
  - Descartadas:
    - B: um código por pessoa.
    - C: validar no servidor do leaderboard.
  - Motivo: pra cortar o acesso basta trocar o código numa versão nova. Controle por pessoa não é necessário agora.
- **Botão escondido:** 5 cliques no número da versão, no canto inferior direito do menu principal.
- **O código vale só pro DevPanel.** Não libera skins nem itens. Fora do dev mode a conta da pessoa continua igual.
- **Lembrado no PC:** depois de digitado uma vez, o botão DevMode passa a aparecer sempre no menu daquele PC.
- **Run em dev mode não conta pra nada:**
  - sem score no leaderboard;
  - sem telemetria de fim de run;
  - sem depósito de pétalas;
  - sem stats de quest de skin/item;
  - sem toast de skin desbloqueada.

## Como funciona
1. **Código.**
   - Uma string aleatória longa, ~24 caracteres, sem caracteres ambíguos (sem 0/O, 1/l/I).
   - O jogo guarda só o SHA-256 dela, numa constante. O texto do código nunca entra no repo.
   - O código vai pro Rafa no chat. Ele guarda e repassa.
2. **Acesso escondido.**
   - No menu principal, 5 cliques no número da versão em até ~2s abrem um modal pequeno com campo de texto e OK.
   - Código errado mostra "Código inválido" e o campo é limpo.
   - Código certo: o modal fecha, o botão DevMode aparece na hora e o código vai pro `user://settings.cfg` (`[dev] code`).
   - Fora do menu principal, os cliques na versão não fazem nada.
3. **Liberado ou não.**
   - Liberado = build de debug OU o código salvo no `settings.cfg` bate com o hash. A conferência roda toda vez que o jogo abre.
   - O jogo salva o código em si, não um "liberado = sim". Assim, editar o arquivo à mão não libera ninguém.
   - Numa versão nova com código trocado, o código antigo salvo deixa de bater. O botão some e a pessoa precisa do código novo.
4. **Isolamento da run de dev.** Todos os pontos que salvam ou enviam progresso no fim da run checam `GameState.dev_mode` e pulam quando ligado:
   - morte;
   - sair pelo ESC;
   - vitória da W21;
   - `_save_run_progress_like_death`.

   O toast ao vivo de skin desbloqueada também fica desligado em dev mode.
5. **Textos.** Os textos do modal viram keys `MENU_DEV_CODE_*` no `translations.csv` (pt_BR + en).

## Efeito colateral aceito
- As runs de dev do próprio Rafa no build de debug também deixam de depositar pétalas e de contar stats.
  - Os desbloqueios de teste continuam vindo do `DEV_UNLOCK_ALL` do debug.
  - Os botões "[DEV] Enviar Score/Telemetria" do debug continuam como estão.

## Fica pro builder
- Nome e lugar do helper de acesso: um script estático pequeno ou funções no `GameState`.
- Visual do modal, no estilo dos modais de nickname e patch notes.
- Testes headless:
  - hash bate / não bate;
  - código salvo libera e código errado não libera;
  - dev_mode pula score, pétalas e stats.
