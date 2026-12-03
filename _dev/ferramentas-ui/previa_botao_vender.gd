extends SceneTree

# Prévia do botão "Vender" do pet em pixel art (PetSellButton): antigo vs novo
# (opção A, madeira — B azul c/ moeda e C vinho ficaram só na prévia de 2026-12-03),
# em normal / hover / apertado, em tamanho real e ampliado 4×.
# Rodar com janela: "$G" --path . --resolution 1920x1080 -s "$PWD/_dev/ferramentas-ui/previa_botao_vender.gd" -- <saida.png>

const SIZE := Vector2(60, 28)


func _old_button() -> Button:
	var btn := Button.new()
	btn.text = "Vender"
	btn.custom_minimum_size = Vector2(60, 24)
	btn.size = Vector2(60, 24)
	btn.add_theme_font_override("font", load("res://font/Silver.ttf"))
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.32, 0.10, 0.14, 0.95)
	sb.border_color = Color(0.62, 0.42, 0.18, 1.0)
	sb.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", sb)
	return btn


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var font: Font = load("res://font/Silver.ttf")
	var bg := ColorRect.new()
	bg.color = Color("1d1b2c")
	bg.size = Vector2(1920, 1080)
	root.add_child(bg)
	var rows := [["antigo", ""], ["novo (A — madeira)", "A"]]
	var small := Control.new()  # tamanho real, numa faixa à esquerda
	root.add_child(small)
	for r in rows.size():
		var y: float = 30 + r * 64
		var cap := Label.new()
		cap.text = rows[r][0]
		cap.add_theme_font_override("font", font)
		cap.add_theme_font_size_override("font_size", 26)
		cap.position = Vector2(20, y)
		small.add_child(cap)
		for s in 3:
			var b: Button
			if rows[r][1] == "":
				if s > 0:
					continue
				b = _old_button()
			else:
				b = PetSellButton.new()
				b.text = "Vender"
				b.custom_minimum_size = SIZE
				b.size = SIZE
			b.position = Vector2(330 + s * 90, y)
			small.add_child(b)
			if s == 1:
				if b is PetSellButton:
					b.force_hover = true
					b.add_theme_color_override("font_color", b.get_theme_color("font_hover_color"))
			if s == 2:
				b.toggle_mode = true
				b.button_pressed = true
	for k in 5:
		await process_frame
	# força o desenho de hover (sem mouse real)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var crop := img.get_region(Rect2i(0, 20, 620, 260))
	var big := crop.duplicate() as Image
	big.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var out := Image.create(1860, 260 + 780 + 20, false, Image.FORMAT_RGBA8)
	out.fill(Color("1d1b2c"))
	out.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(0, 0))
	out.blit_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(0, 280))
	out.save_png(args[0] if args.size() > 0 else "user://previa_botao_vender.png")
	quit()
