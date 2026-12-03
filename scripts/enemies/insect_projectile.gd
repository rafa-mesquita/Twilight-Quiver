extends Area2D

@export var speed: float = 140.0
@export var lifetime: float = 3.0
@export var damage: float = 6.0
@export var poison_damage_total: float = 13.5
@export var poison_duration: float = 3.0
# Slow probabilístico: 40% de chance de aplicar no contato, com os valores
# antigos (pré-remoção): 50% de slow durante 2s. slow_multiplier multiplica a
# speed do player; slow_duration controla quanto tempo dura.
@export var slow_multiplier: float = 0.5
@export var slow_duration: float = 2.0
@export_range(0.0, 1.0) var slow_chance: float = 0.4
@export var trail_max_points: int = 12
@export var hit_effect_scene: PackedScene

# Origem no chão pra Y-sort certo; visual fica acima.
const VISUAL_OFFSET: Vector2 = Vector2(0, -22)
const PLAYER_NODE_TARGET_OFFSET: Vector2 = Vector2(0, 12)

@onready var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var trail: Line2D = get_node_or_null("Trail")

var direction: Vector2 = Vector2.RIGHT
# Maldição: setado pelo inseto convertido. Inverte alvo (bate em enemy, ignora player/ally).
var is_ally_source: bool = false
# Rose monster (boss Duskrose): cuspe rosa. rose_monster.gd seta isto antes
# de add_child pra projétil + hit effect ganharem tint rosa em vez do verde
# default do inseto.
var pink_skin: bool = false

# Cores do tint rosa (sprite/glow/trail/hit) — overbright pra destacar.
const PINK_PROJ_TINT: Color = Color(1.6, 0.6, 0.95, 1.0)
const PINK_TRAIL_TIP: Color = Color(1.5, 0.55, 0.85, 0.7)
const PINK_TRAIL_HEAD: Color = Color(1.5, 0.55, 0.85, 0.0)


func _ready() -> void:
	if not is_ally_source:
		EnemyShotLayer.apply(self)  # tiro de inimigo sempre visível, acima de tudo
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(_die)
	# Inseto convertido (ally): muda mask pra detectar enemies (layer 4) em vez
	# de player (layer 1). Mantém walls (layer 2). _on_body_entered filtra allies
	# (que também ficam no layer 4 após conversão) via group check.
	if is_ally_source:
		collision_mask = 6  # 4 (enemy/ally body) + 2 (walls)
	if pink_skin:
		_apply_pink_skin()


func _apply_pink_skin() -> void:
	# Tinta sprite + glow + trail (com duplicate do gradient pra não vazar pros
	# projéteis do inseto original).
	if sprite != null:
		sprite.modulate = PINK_PROJ_TINT
	var glow: Node = get_node_or_null("GlowLight")
	if glow is PointLight2D:
		(glow as PointLight2D).color = PINK_PROJ_TINT
	if trail != null:
		trail.default_color = PINK_PROJ_TINT
		if trail.gradient != null:
			var grad: Gradient = trail.gradient.duplicate() as Gradient
			# Gradient original tem 2 stops verdes. Substitui pelos cores rosa.
			grad.set_color(0, PINK_TRAIL_HEAD)
			if grad.get_point_count() > 1:
				grad.set_color(grad.get_point_count() - 1, PINK_TRAIL_TIP)
			trail.gradient = grad


func set_direction(dir: Vector2) -> void:
	direction = dir.normalized()
	if sprite != null:
		sprite.rotation = direction.angle()
	if trail != null:
		trail.clear_points()
		trail.add_point(global_position + VISUAL_OFFSET)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	if trail != null:
		trail.add_point(global_position + VISUAL_OFFSET)
		while trail.get_point_count() > trail_max_points:
			trail.remove_point(0)


func _on_body_entered(body: Node) -> void:
	if is_ally_source:
		# Inseto convertido pela maldição: bate em enemy. Aplica damage + slow
		# + poison (habilidade natural do inseto). Curse-on-hit fica bloqueado
		# (curse_ally_helper já filtra is_ally_source) — converted allies não
		# propagam maldição.
		if body.is_in_group("enemy"):
			CurseAllyHelper.apply_ally_curse_on_damage(body, self)  # no-op: bloqueado
			_apply_ally_poison_slow(body)
			if body.has_method("take_damage"):
				body.take_damage(damage)
				# Inseto convertido pela Maldição: dano vai pro breakdown "curse_ally"
				# no painel TAB.
				var p := get_tree().get_first_node_in_group("player")
				if p != null and p.has_method("notify_damage_dealt_by_source"):
					p.notify_damage_dealt_by_source(damage, "curse_ally")
			_spawn_hit_effect()
			_die()
		return
	# Inseto original: bate em player E aliados (mini_arbusto, claudio, etc.).
	# Player recebe damage + slow + poison; aliados recebem só damage (não têm
	# apply_slow/apply_poison nem geralmente bem com DoT de inseto).
	# IMPORTANTE: ignora outros inimigos (incluindo o próprio inseto que disparou).
	# Insetos e aliados compartilham collision_layer 4, então sem este filtro o
	# projétil morre ao spawnar dentro do corpo do próprio inseto (body_entered
	# dispara no insect_owner antes do projétil andar 1px, cai no fallback de
	# parede e _die() imediato — animação de attack sai mas projétil "não aparece").
	if body.is_in_group("enemy"):
		return
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage, "insect")
		if body.has_method("apply_slow") and slow_duration > 0.0 and randf() < slow_chance:
			body.apply_slow(slow_multiplier, slow_duration)
		if body.has_method("apply_poison"):
			body.apply_poison(poison_damage_total, poison_duration)
		_spawn_hit_effect()
		_die()
		return
	if body.is_in_group("ally") or body.is_in_group("tank_ally"):
		if body.has_method("take_damage"):
			body.take_damage(damage)
		_spawn_hit_effect()
		_die()
		return
	# Bateu em parede ou outra coisa não-relevante — só o hit FX e morre.
	# Tronco de árvore / poste conta 1 tiro (quebra no 5º).
	BreakableProp.notify_hit(body, global_position)
	_spawn_hit_effect()
	_die()


func _apply_ally_poison_slow(target: Node) -> void:
	# Inseto aliado: aplica slow via SlowDebuff (não modifica enemy.speed direto
	# pra evitar stacking errado quando o alvo já está slowed por outra fonte)
	# + DoT via BurnDoT marcado como "curse_ally" pro painel de dano atribuir
	# corretamente em vez de mostrar como Flecha de Fogo.
	if not is_instance_valid(target):
		return
	if "speed" in target and slow_duration > 0.0:
		var has_slow: bool = false
		for c in target.get_children():
			if c is SlowDebuff:
				(c as SlowDebuff).refresh(slow_duration, slow_multiplier)
				has_slow = true
				break
		if not has_slow:
			var deb := SlowDebuff.new()
			deb.duration = slow_duration
			deb.slow_factor = slow_multiplier
			target.add_child(deb)
	if poison_duration > 0.0 and poison_damage_total > 0.0:
		var dot := BurnDoT.new()
		dot.dps = poison_damage_total / poison_duration
		dot.duration = poison_duration
		dot.source_id = "curse_ally"
		target.add_child(dot)


func _spawn_hit_effect() -> void:
	if hit_effect_scene == null:
		return
	var fx := hit_effect_scene.instantiate()
	# Pink skin (rose_monster): aplica modulate rosa no hit também pra coerência
	# visual. Mesma cor do projétil.
	if pink_skin and fx is CanvasItem:
		(fx as CanvasItem).modulate = PINK_PROJ_TINT
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		world = get_tree().current_scene
	world.add_child(fx)
	fx.global_position = global_position + VISUAL_OFFSET


func _die() -> void:
	if is_inside_tree():
		queue_free()
