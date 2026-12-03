extends SceneTree

# DevAccess: código de acesso ao dev mode guardado só como hash. Usa um código de
# teste próprio (nunca o real) e um cfg temporário.

const TEST_CODE := "TEST-CODE-1234"
# sha256 de TEST_CODE calculado fora do Godot (PowerShell) — garante que o hash
# do Godot bate com o usado pra gerar DevAccess.CODE_HASH.
const H := "f92f4f7f69213b390959cf2f9c2bacdc83267e2e6538089342664fb2791927f7"
const TMP := "user://test_dev_access.cfg"

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	var script: GDScript = load("res://scripts/systems/dev_access.gd")
	check(script != null, "dev_access.gd carrega")
	if script == null:
		quit(1)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))

	check(DevAccess.matches(TEST_CODE, H), "código certo bate")
	check(DevAccess.matches("  test-code-1234 ", H), "espaços e minúsculas normalizam")
	check(not DevAccess.matches("TEST-CODE-1235", H), "código errado não bate")
	check(not DevAccess.matches("", H), "vazio não bate")

	check(not DevAccess.has_saved_code(TMP, H), "sem arquivo = não liberado")
	check(not DevAccess.try_unlock("errado", TMP, H), "try_unlock com código errado falha")
	var cfg := ConfigFile.new()
	var loaded: int = cfg.load(TMP)
	check(loaded != OK or not cfg.has_section("dev"), "código errado não grava nada")

	check(DevAccess.try_unlock(" test-code-1234", TMP, H), "try_unlock com código certo")
	check(DevAccess.has_saved_code(TMP, H), "código salvo libera")

	cfg = ConfigFile.new()
	cfg.load(TMP)
	cfg.set_value("dev", "code", "OUTRO")
	cfg.save(TMP)
	check(not DevAccess.has_saved_code(TMP, H), "código salvo errado não libera")

	# Arquivo existente sem a seção [dev] (ex: settings normal do jogador).
	cfg = ConfigFile.new()
	cfg.set_value("locale", "code", "pt_BR")
	cfg.save(TMP)
	check(not DevAccess.has_saved_code(TMP, H), "settings sem [dev] = não liberado")
	check(DevAccess.try_unlock(TEST_CODE, TMP, H), "libera num settings existente")
	cfg = ConfigFile.new()
	cfg.load(TMP)
	check(str(cfg.get_value("locale", "code", "")) == "pt_BR", "não apaga o resto do settings")

	check(DevAccess.CODE_HASH.length() == 64, "CODE_HASH tem 64 hex")
	check(DevAccess.CODE_HASH != H, "CODE_HASH não é o do código de teste")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
