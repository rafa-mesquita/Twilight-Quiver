extends SceneTree

# Equipados nunca passam de MAX_SLOTS (3). Bug real: o botão "Equipar Diamante" do
# dev panel dava append sem limite → diamante virava um 4º equipado invisível
# (sumia de "Liberados" e não tinha slot na tela) e, depois de comprado, ficava
# ATIVO na run junto com os outros 3.
#
# Mexe no settings.cfg real (InventoryItems usa user://settings.cfg fixo), então
# faz backup EM DISCO antes e restaura no fim — inclusive se travar.

const CFG: String = "user://settings.cfg"
const BAK: String = "user://settings.cfg.test-equip-cap.bak"

var failures: int = 0
var _had_cfg: bool = false


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _backup() -> void:
	_had_cfg = FileAccess.file_exists(CFG)
	if _had_cfg:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(CFG), ProjectSettings.globalize_path(BAK))


func _restore() -> void:
	if _had_cfg:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(BAK), ProjectSettings.globalize_path(CFG))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))
	elif FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))


func _finish() -> void:
	_restore()
	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)


func _initialize() -> void:
	_backup()
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		_restore()
		quit(1))

	# Três itens liberados por padrão + diamante comprado.
	var base: Array = []
	for id in InventoryItems.all_ids():
		var sid: String = String(id)
		if sid != "diamante_primeira_classe" and InventoryItems.is_unlocked(sid) and base.size() < 3:
			base.append(sid)
	check(base.size() == 3, "achou 3 itens liberados pra encher os espaços")
	InventoryItems.mark_purchased("diamante_primeira_classe")

	# Save antigo com 4 equipados (como o do bug): só os 3 primeiros valem.
	InventoryItems.set_equipped(base + ["diamante_primeira_classe"])
	var eq: Array = InventoryItems.get_equipped()
	check(eq.size() == 3, "save com 4 equipados lê só 3 (veio %d)" % eq.size())
	check(not InventoryItems.is_equipped("diamante_primeira_classe"), "o 4º (diamante) não conta como equipado → aparece em Liberados")

	# Dev "Equipar Diamante" com os 3 espaços cheios: troca o último, não vira 4º.
	InventoryItems.set_equipped(base)
	InventoryItems.dev_force_equip("diamante_primeira_classe")
	eq = InventoryItems.get_equipped()
	check(eq.size() == 3, "dev equip com espaços cheios mantém 3 (veio %d)" % eq.size())
	check(eq.size() == 3 and eq[2] == "diamante_primeira_classe", "diamante entra no último espaço, visível")
	check(eq.size() == 3 and eq[0] == base[0] and eq[1] == base[1], "os dois primeiros continuam")

	# Dev equip com espaço livre: só adiciona.
	InventoryItems.set_equipped([base[0]])
	InventoryItems.dev_force_equip("diamante_primeira_classe")
	eq = InventoryItems.get_equipped()
	check(eq == [base[0], "diamante_primeira_classe"], "com espaço livre, diamante entra no fim")

	_finish()
