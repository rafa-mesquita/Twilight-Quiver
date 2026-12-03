class_name EnemyShotLayer
extends RefCounted

# Tiro de inimigo SEMPRE desenhado acima de tudo do mundo (pedido do Rafa,
# 2026-12-02: no meio de muito efeito de poder o tiro ficou invisível). É a
# exceção à regra "projétil no Y-sort, sem z_index": legibilidade do perigo vem
# antes. Só tiro que machuca o player — tiro de inimigo convertido pela Maldição
# e os do player seguem o Y-sort normal. Z absoluto acima do maior z do mundo
# (300); a HUD é CanvasLayer e continua por cima.
const Z: int = 1000


static func apply(shot: CanvasItem) -> void:
	if shot == null:
		return
	shot.z_as_relative = false
	shot.z_index = Z
