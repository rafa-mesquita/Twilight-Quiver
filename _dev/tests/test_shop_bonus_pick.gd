extends SceneTree

# Loja com compra extra de upgrade: contador de compras e quais cards brilham.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var S: Script = load("res://scripts/ui/wave_shop.gd")
	check(S.bonus_picks_left(2, 0) == 2, "2 compras sobrando")
	check(S.bonus_picks_left(2, 1) == 1, "1 sobrando")
	check(S.bonus_picks_left(2, 2) == 0, "0 sobrando")
	check(S.bonus_picks_left(2, 3) == 0, "nunca negativo")

	TranslationServer.set_locale("pt_BR")
	check(S.bonus_counter_text(2) == "2 COMPRAS", "texto 2 pt_BR: %s" % S.bonus_counter_text(2))
	check(S.bonus_counter_text(1) == "1 RESTANTE", "texto 1 pt_BR: %s" % S.bonus_counter_text(1))
	check(S.bonus_counter_text(0) == "COMPLETO", "texto 0 pt_BR: %s" % S.bonus_counter_text(0))
	TranslationServer.set_locale("en")
	check(S.bonus_counter_text(2) == "2 PICKS", "texto 2 en: %s" % S.bonus_counter_text(2))

	check(S.upgrade_card_glows(2, 0, true, true, false, false), "brilha: tem compra, ouro, livre")
	check(not S.upgrade_card_glows(1, 0, true, true, false, false), "loja normal não brilha")
	check(not S.upgrade_card_glows(2, 2, true, true, false, false), "limite atingido não brilha")
	check(not S.upgrade_card_glows(2, 1, true, false, false, false), "sem ouro não brilha")
	check(not S.upgrade_card_glows(2, 1, true, true, true, false), "bloqueado não brilha")
	check(not S.upgrade_card_glows(2, 1, true, true, false, true), "selecionado não brilha")
	check(not S.upgrade_card_glows(2, 0, false, true, false, false), "indisponível não brilha")
	quit(1 if failures > 0 else 0)
