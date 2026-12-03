# Dev mode por código — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** No build normal, quem digitar o código secreto (5 cliques na versão do menu) ganha o botão DevMode. Runs em dev mode não contam pra score, telemetria, pétalas nem quests.

**Architecture:**
- `DevAccess` é um script estático com o hash do código e a leitura/gravação em `user://settings.cfg [dev] code`.
- `version_label.gd` conta os cliques e emite um sinal só na instância do menu (`show_help`).
- `main_menu.gd` abre um modal e mostra o `DevButton`.
- `hud.gd` pula todos os commits de fim de run quando `GameState.dev_mode`.

**Tech Stack:** Godot 4.6.2, GDScript, testes headless `extends SceneTree` em `_dev/tests/`.

**Spec:** `docs/superpowers/specs/2026-12-02-dev-mode-por-codigo-design.md`

## Global Constraints
- O texto do código NUNCA entra no repo: nem em script, teste, commit ou doc. Só o SHA-256 dele.
- Toda string de UI vira key em `assets/i18n/translations.csv`. O CSV tem 4 colunas de idioma: `pt_BR,en,es,fr`.
- Não bumpar `application/config/version`.
- Testes que escrevem em `user://settings.cfg` fazem backup do arquivo no início e restauram no fim, sempre.
- Godot: `G=/c/Users/rafam/Desktop/Godot_v4.6.2-stable_win64_console.exe`. Teste: `"$G" --headless --path . -s "$PWD/_dev/tests/<t>.gd"`.

## Review Focus
1. Código digitado com espaço nas pontas ou em minúsculas deve valer. Normaliza com `strip_edges().to_upper()`. Coberto no teste da Task 1.
2. `settings.cfg` ausente ou sem a seção `[dev]` dá "não liberado", sem crash. Coberto na Task 1.
3. Cliques no número da versão fora do menu principal (HUD, loja, leaderboard) não fazem nada. Coberto na Task 2.
4. 5 cliques espaçados por mais de 2s no total não abrem o modal. Coberto na Task 2.
5. Sair pelo ESC em dev mode (caminho do player vivo) não manda `run_end`, não deposita pétalas e não grava stats. Coberto na Task 3.

---

### Task 1: DevAccess (hash + código salvo)

**Files:**
- Create: `scripts/systems/dev_access.gd`
- Test: `_dev/tests/test_dev_access.gd`

**Interfaces:**
- Produces:
  - `class_name DevAccess`, todos os membros `static`:
    - `const CODE_HASH: String`: sha256 hex minúsculo do código real.
    - `func normalize(code: String) -> String`: `strip_edges().to_upper()`.
    - `func matches(code: String, expected_hash: String = CODE_HASH) -> bool`
    - `func try_unlock(code: String, cfg_path: String = "user://settings.cfg", expected_hash: String = CODE_HASH) -> bool`: se bater, grava o código normalizado em `[dev] code` e retorna true. Se não bater, não grava nada.
    - `func has_saved_code(cfg_path: String = "user://settings.cfg", expected_hash: String = CODE_HASH) -> bool`
    - `func is_unlocked() -> bool`: `OS.is_debug_build() or has_saved_code()`.

- [ ] **Step 1: Gerar o código real.** 24 caracteres aleatórios do alfabeto `ABCDEFGHJKMNPQRSTUVWXYZ23456789`, em grupos de 4 com hífen (`XXXX-XXXX-XXXX-XXXX-XXXX-XXXX`). Gerar no PowerShell com `RandomNumberGenerator` criptográfico, calcular o sha256 do texto normalizado e guardar o código só no scratchpad, pra entregar ao Rafa no chat.
- [ ] **Step 2: Teste que falha.** O teste usa um código de teste próprio (`"TEST-CODE-1234"`) e o hash dele, nunca o real, com um cfg temporário `user://test_dev_access.cfg`, apagado no fim. Checks:
  - `matches("TEST-CODE-1234", H)`, `matches("  test-code-1234 ", H)` e `not matches("TEST-CODE-1235", H)`;
  - `not has_saved_code(tmp, H)` com o arquivo ausente;
  - `not try_unlock("errado", tmp, H)` e o arquivo continua sem `[dev]`;
  - `try_unlock(" test-code-1234", tmp, H)` e depois `has_saved_code(tmp, H)`;
  - gravar à mão `[dev] code = "OUTRO"` e conferir `not has_saved_code(tmp, H)`;
  - `DevAccess.CODE_HASH.length() == 64`.
- [ ] **Step 3: Rodar.** Esperado: FAIL, o script não existe.
- [ ] **Step 4: Implementar `dev_access.gd`** com o `CODE_HASH` do Step 1. Usar `String.sha256_text()` sobre `normalize(code)`.
- [ ] **Step 5: Rodar.** Esperado: todos PASS, exit 0.
- [ ] **Step 6: Commit** `feat(dev): DevAccess — hash do código de acesso ao dev mode`

### Task 2: Cliques secretos na versão + modal no menu

**Files:**
- Modify:
  - `scripts/ui/version_label.gd`
  - `scenes/ui/version_label.tscn` (o Label `Row/Version` passa a `mouse_filter = 0` STOP)
  - `scripts/ui/main_menu.gd`
  - `scenes/ui/main_menu.tscn`
  - `assets/i18n/translations.csv`
- Test: `_dev/tests/test_dev_code_prompt.gd`

**Interfaces:**
- Consumes: `DevAccess.try_unlock`, `DevAccess.is_unlocked`.
- Produces:
  - Em `version_label.gd`:
    - `signal secret_unlocked_requested`
    - `const SECRET_TAPS := 5`, `const SECRET_WINDOW_MS := 2000`
    - `func register_tap(now_ms: int) -> bool`: guarda os tempos dos cliques. Retorna true e emite o sinal quando os últimos 5 estão dentro de 2000ms, e zera a contagem. Com `show_help == false`, nunca emite.
  - Em `main_menu.gd`:
    - `func _open_dev_code_prompt() -> void`
    - `func _submit_dev_code(code: String) -> bool`: em sucesso, `dev_button.visible = true` e fecha o prompt. Em falha, mostra `MENU_DEV_CODE_INVALID` e limpa o campo.

- [ ] **Step 1: Teste que falha.**
  - Instanciar `version_label.tscn` com `show_help = true` e contar emissões:
    - taps em 0, 300, 600, 900, 1200 → 1 emissão;
    - mais 5 taps em 10000, 10600, 11200, 11800, 12400 (total 2400ms) → nenhuma nova emissão.
  - Instância com `show_help = false`: 5 taps rápidos → 0 emissões.
  - `$Row/Version.mouse_filter == Control.MOUSE_FILTER_STOP`.
  - As keys `MENU_DEV_CODE_TITLE`, `MENU_DEV_CODE_PLACEHOLDER`, `MENU_DEV_CODE_INVALID` existem no CSV com as 4 colunas preenchidas. Reusar o helper `_csv_has` de `test_victory_overlay.gd`.
- [ ] **Step 2: Rodar.** Esperado: FAIL, `register_tap` não existe.
- [ ] **Step 3: Implementar.**
  - `version_label.gd`: o `gui_input` do Label chama `register_tap(Time.get_ticks_msec())` no clique esquerdo.
  - `main_menu.gd`:
    - `dev_button.visible = DevAccess.is_unlocked()` no lugar de `OS.is_debug_build()`;
    - conectar `$VersionLabel.secret_unlocked_requested` a `_open_dev_code_prompt`.
  - `main_menu.tscn`: nó `DevCodePrompt` no mesmo molde do `NicknamePrompt` (Bg, Center, Panel, Margin, VBox, Title, Input, OkButton), com `visible = false`.
    - Title = `MENU_DEV_CODE_TITLE`, placeholder = `MENU_DEV_CODE_PLACEHOLDER`, botão OK = `NICKNAME_OK`.
    - Clique no Bg ou ESC fecha o prompt. Enter no campo submete.
  - CSV:
    - `MENU_DEV_CODE_TITLE`: Código de acesso / Access code / Código de acceso / Code d'accès
    - `MENU_DEV_CODE_PLACEHOLDER`: Digite o código / Enter the code / Escribe el código / Entrez le code
    - `MENU_DEV_CODE_INVALID`: Código inválido / Invalid code / Código inválido / Code invalide
- [ ] **Step 4: Rodar.** Esperado: PASS.
- [ ] **Step 5: Commit** `feat(menu): 5 cliques na versão abrem o código do dev mode`

### Task 3: Run em dev mode não conta

**Files:**
- Modify: `scripts/ui/hud.gd`, nos pontos atuais:
  - morte, ~1579-1600: `record_run`, `PetalBank.deposit`, `_show_petal_deposit`, `_auto_submit_score`, `_track_run_end`;
  - ESC com player vivo, ~1715-1723: `_track_run_end`;
  - `_save_run_progress_like_death`, ~2430-2447;
  - poll do toast ao vivo, ~2040.
- Test: `_dev/tests/test_dev_run_isolation.gd`

**Interfaces:**
- Produces: `func _run_counts() -> bool` em `hud.gd`, que retorna `not GameState.dev_mode`.
  - `_track_run_end` e `_auto_submit_score` retornam cedo quando `not _run_counts()`.
  - Nos pontos de morte e de `_save_run_progress_like_death`, `record_run`, `PetalBank.deposit` e `_show_petal_deposit` ficam dentro de `if _run_counts():`.
  - O poll do toast ao vivo retorna cedo quando `not _run_counts()`.
  - Os botões `[DEV] Enviar…` do build de debug continuam como estão. Eles chamam as funções diretamente e passam a respeitar o gate, porque o gate está dentro delas.

- [ ] **Step 1: Teste que falha.**
  - Backup de `user://settings.cfg` no início, restaurado no fim (também se falhar).
  - Montar `world` (grupo `world`), um stub `Node2D` no grupo `player` com `petals = 40` e `is_dead = false`, e um nó `/root/Telemetry` fake que conta `track("run_end", …)`.
  - Instanciar `res://scenes/ui/hud.tscn` como filho do world. Se o `_ready` exigir mais nós, usar o mínimo que ele pedir e registrar como Ruling.
  - Com `GameState.dev_mode = true`:
    - chamar `hud._save_run_progress_like_death()`;
    - check: `PetalBank.get_total()` igual ao de antes;
    - check: o fake Telemetry recebeu 0 `run_end`;
    - check: o stat de kills persistido pelo SkinLoadout igual ao de antes;
    - check: `hud._run_counts() == false`.
  - Com `GameState.dev_mode = false`: `hud._run_counts() == true`. Não chamar o commit de verdade aqui, pra não poluir o banco.
- [ ] **Step 2: Rodar.** Esperado: FAIL, `_run_counts` não existe e as pétalas sobem 40.
- [ ] **Step 3: Implementar os gates** listados em Interfaces.
- [ ] **Step 4: Rodar.** Esperado: PASS. Depois rodar a suíte inteira com o loop `_dev/tests/test_*.gd`. Esperado: todos passam.
- [ ] **Step 5: Commit** `feat(dev): run em dev mode não envia score nem conta pétalas/stats`

### Task 4: Prova no jogo

- [ ] **Step 1: Export de release local** (`--export-release "Windows Desktop"` no scratchpad, templates já instalados). Abrir o exe com `settings.cfg` sem `[dev]`:
  - o botão DevMode não aparece;
  - 5 cliques na versão abrem o modal;
  - código errado mostra "Código inválido";
  - o código real faz o botão aparecer;
  - fechar e reabrir o jogo, e o botão continua lá.

  Gravar um vídeo curto pra prévia. Depois apagar `[dev]` do `settings.cfg` do Rafa, se o teste gravou.
- [ ] **Step 2: Entregar ao Rafa** o código real no chat, com o aviso de que ele não fica em lugar nenhum do repo.
