class_name ArrowRainCtx
extends RefCounted

# Estado compartilhado por todas as flechas de UMA chuva (Chuva de Flechas).
# Cadeia de Raios e atordoamento da Pedra disparam no máx. 1 vez por chuva —
# contador próprio, separado dos tokens do ataque normal do player
# (_chain_attack_used / _stone_stun_attack_used). Com diamante, cada uma das 2
# chuvas tem o seu ctx.

var chain_used: bool = false
var stun_used: bool = false
# Atordoamento da estática do Diamante da Cadeia (separado do stun da Pedra).
var static_stun_used: bool = false


# true só na 1ª chamada: esta flecha leva a cadeia da chuva.
func try_chain() -> bool:
	if chain_used:
		return false
	chain_used = true
	return true


# true só na 1ª chamada: esta flecha leva o atordoamento da Pedra da chuva.
func try_stun() -> bool:
	if stun_used:
		return false
	stun_used = true
	return true


# true só na 1ª chamada: esta flecha leva o atordoamento da estática (Diamante da
# Cadeia) da chuva.
func try_static_stun() -> bool:
	if static_stun_used:
		return false
	static_stun_used = true
	return true
