class_name DevAccess
extends RefCounted

# Acesso ao dev mode num build normal (release). Quem digita o código secreto no
# menu (5 cliques na versão) ganha o botão DevMode naquele PC. Em build de debug
# o dev mode continua sempre liberado.
#
# Só o SHA-256 do código fica aqui — o texto dele NUNCA entra no repo (o .pck é
# legível). Pra cortar o acesso, gera um código novo e troca o hash numa versão
# nova: o código antigo salvo nos PCs deixa de bater e o botão some.
#
# No settings.cfg fica o próprio código (não um "liberado = true"), conferido a
# cada abertura — editar o arquivo à mão não libera sem saber o código.

const CODE_HASH: String = "6ee2fe5fb91f5abf1b93e11592ab13cb7b65adbf70be18934cbd35ba4dbd5bc4"
const SETTINGS_PATH: String = "user://settings.cfg"
const _SECTION: String = "dev"
const _KEY: String = "code"


static func normalize(code: String) -> String:
	return code.strip_edges().to_upper()


static func matches(code: String, expected_hash: String = CODE_HASH) -> bool:
	var c: String = normalize(code)
	if c.is_empty():
		return false
	return c.sha256_text() == expected_hash


# Confere o código; se bater, grava (normalizado) no settings e retorna true.
# Código errado não grava nada.
static func try_unlock(code: String, cfg_path: String = SETTINGS_PATH, expected_hash: String = CODE_HASH) -> bool:
	if not matches(code, expected_hash):
		return false
	var cfg := ConfigFile.new()
	cfg.load(cfg_path)  # ausente = começa vazio; preserva o resto do settings
	cfg.set_value(_SECTION, _KEY, normalize(code))
	return cfg.save(cfg_path) == OK


static func has_saved_code(cfg_path: String = SETTINGS_PATH, expected_hash: String = CODE_HASH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(cfg_path) != OK:
		return false
	return matches(str(cfg.get_value(_SECTION, _KEY, "")), expected_hash)


static func is_unlocked() -> bool:
	return OS.is_debug_build() or has_saved_code()
