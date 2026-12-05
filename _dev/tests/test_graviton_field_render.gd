extends SceneTree
## Run with Godot's graphical renderer (without --headless).

const FIELD: PackedScene = preload("res://scenes/skills/graviton_pulse.tscn")
const RADIUS := 66.0
const HEIGHT := 115

var _world: Node2D


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: Graviton field test requires a graphical renderer.")
		quit()
		return
	_run.call_deferred()


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(724, 230)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var background := ColorRect.new()
	background.size = Vector2(viewport.size)
	background.color = Color.BLACK
	background.z_index = -10
	viewport.add_child(background)
	_world = Node2D.new()
	_world.y_sort_enabled = true
	viewport.add_child(_world)

	_add_field(92)
	_add_field(260)
	_add_field(328)
	for index in 16:
		_add_field(540)

	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var single := image.get_pixel(120, HEIGHT).r
	var overlap := image.get_pixel(294, HEIGHT).r
	var stacked := image.get_pixel(568, HEIGHT).r
	var rim := image.get_pixel(157, HEIGHT).r
	var stacked_rim := image.get_pixel(605, HEIGHT).r

	print("Graviton rendered brightness on black: single %.3f, two %.3f, sixteen %.3f, rims %.3f / %.3f" %
		[single, overlap, stacked, rim, stacked_rim])
	var passed := true
	passed = _check(single > 0.015 and single < 0.075, "Single field leaves the interior open.") and passed
	passed = _check(overlap > single + 0.015 and overlap < single + 0.065, "Two fields gently increase opacity in the intersection.") and passed
	passed = _check(stacked >= overlap and stacked < 0.135, "Sixteen fields still leave the interior open.") and passed
	passed = _check(rim > single + 0.07 and stacked_rim > stacked + 0.07 and stacked_rim < 0.25,
		"The rim stays visible and capped even when sixteen fields coincide.") and passed

	await create_timer(1.25).timeout
	await RenderingServer.frame_post_draw
	image = viewport.get_texture().get_image()
	passed = _check(image.get_pixel(605, HEIGHT).r < 0.005, "Expired fields leave no rim or fill behind.") and passed
	quit(0 if passed else 1)


func _add_field(x: float) -> void:
	var field := FIELD.instantiate() as Node2D
	field.set("radius", RADIUS)
	field.set("lifetime", 0.9)
	_world.add_child(field)
	# Spawn normally sets the position immediately after adding the field.
	field.global_position = Vector2(x, HEIGHT)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
