extends Area2D

# Área de slow do projétil do Leno: 5 manchas rosas em cruz no chão (centro +
# cima/baixo/esq/dir a 22px). Aplica SlowDebuff em inimigos que entram, dura
# `lifetime` segundos.
#
# Visual = mesma animação da geada (FrostFloorFx, estilo STYLE_LENO): nasce do
# centro pra fora, cintila, franja nas diagonais e derrete pelas pontas nos
# últimos `fade_duration` segundos. Colisão = 5 círculos (raio 12), a mesma
# cobertura das 5 áreas separadas de antes — só que numa área só.

@export var slow_factor: float = 0.50  # 50% slow
@export var lifetime: float = 7.0
@export var fade_duration: float = 0.4

const SAT_OFFSET: float = 22.0
const CIRCLE_RADIUS: float = 12.0
const VISUAL_ALPHA: float = 0.55
const OFFSETS: Array[Vector2] = [
	Vector2.ZERO,
	Vector2(0, -SAT_OFFSET),
	Vector2(0, SAT_OFFSET),
	Vector2(-SAT_OFFSET, 0),
	Vector2(SAT_OFFSET, 0),
]

var _life: float = 0.0


func _ready() -> void:
	_life = lifetime
	for off in OFFSETS:
		var shape := CircleShape2D.new()
		shape.radius = CIRCLE_RADIUS
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = off
		add_child(col)
	add_child(FrostFloorFx.create(OFFSETS, lifetime, fade_duration, VISUAL_ALPHA, FrostFloorFx.STYLE_LENO))
	body_entered.connect(_on_body_entered)
	# Aplica slow nos inimigos JÁ dentro do raio no spawn (overlap inicial).
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("enemy"):
		return
	# CC immune: skip totalmente.
	if body.is_in_group("cc_immune"):
		return
	# Reaproveita SlowDebuff existente (refresh) ou cria novo. CurseDebuff
	# já dá slow + DoT, então não conflita — pula.
	for c in body.get_children():
		if c is SlowDebuff:
			(c as SlowDebuff).refresh(_life, slow_factor)
			return
		if c is CurseDebuff:
			return
	var deb := SlowDebuff.new()
	deb.duration = _life
	deb.slow_factor = slow_factor
	body.add_child(deb)
