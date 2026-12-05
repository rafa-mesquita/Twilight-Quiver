extends "res://_dev/ferramentas-skin/gerar_skin_maid.gd"

# Gera as peças da arqueira da floresta, o kit Default da base feminina.
# Usa os mesmos pontos de referência do corpo e do rosto usados pela Lacewing.
const SWATCH := {
	"x":"171b35", "d":"1f2239", "g":"2a2d48", "m":"3b415c", "h":"515873",
	"u":"171b35", "b":"292c44", "t":"826677", "l":"b4a193",
	"o":"513558", "p":"71497b", "w":"8c6395",
	"n":"9a8677", "r":"b4a193", "c":"dfc5ae", "f":"f6ddcb",
	"v":"381f3e", "a":"67436f", "e":"7d5288", "z":"aa82b5"
}

func patch_color(src: Image, values: Dictionary) -> Image:
	for y in src.get_height():
		for x in src.get_width():
			var color := src.get_pixel(x,y)
			if color.a > 0:
				var tone: String = values[color.to_html(false)]
				src.set_pixel(x,y, Color(SWATCH[tone]))
	return src

func sketch(img: Image, shade: String, coords: PackedInt32Array) -> void:
	polygon(img, coords, Color(SWATCH[shade]))

# Parte do Long_Hair original, que já acompanha os 13 quadros da cabeça.
# As mechas respeitam a borda da franja e a abertura sobre os olhos do retrato.
func portrait_hair(head: Image) -> Image:
	var hair := png(H+"hair/long_hair.png")
	var face0 := head.get_region(Rect2i(0,0,66,66)).get_used_rect().position
	var locks := Image.create(66,66,false,Image.FORMAT_RGBA8)
	var cream := Color("f6ddcb")
	var sunlight := Color("fae5cf")
	var honey := Color("eed0b7")
	var warm := Color("e1bea3")
	var shade := Color("cfb098")
	var roots := Color("b79c87")
	# Risca e duas mechas curvas quebram a área clara do topo.
	polygon(locks,[10,17,13,11,21,6,31,3,39,3,35,4,28,5,20,9,14,14],honey)
	polygon(locks,[11,18,15,12,22,8,29,6,25,8,19,11,14,16],sunlight)
	polygon(locks,[19,11,26,7,35,5,39,5,36,6,29,8,24,10,21,13],sunlight)
	polygon(locks,[36,4,41,4,47,6,51,10,52,13,48,9,43,7,40,6],honey)
	polygon(locks,[43,6,47,7,52,11,54,15,50,11,47,9],sunlight)
	# A franja tem blocos de comprimentos diferentes, com sombra apenas na dobra.
	polygon(locks,[17,15,23,12,29,11,26,14,25,18,26,23,29,28,22,25,19,21],cream)
	polygon(locks,[23,14,25,13,23,18,24,22,26,25,22,22,21,19],honey)
	polygon(locks,[26,15,31,12,37,11,35,16,36,22,38,30,31,28,27,23],cream)
	polygon(locks,[29,15,32,13,31,18,32,23,34,27,31,25,29,21],honey)
	polygon(locks,[36,11,42,10,45,13,46,18,47,25,44,30,37,30,38,24],cream)
	polygon(locks,[38,13,40,12,40,16,41,22,40,28,39,24],sunlight)
	polygon(locks,[43,17,45,15,46,20,45,25,43,29,43,25],warm)
	polygon(locks,[46,12,50,13,54,18,55,22,52,29,47,27,48,23],cream)
	polygon(locks,[50,16,52,16,53,20,52,25,50,27,51,22],honey)
	# Uma mecha maior de cada lado, com fios claros esparsos em vez de listras paralelas.
	polygon(locks,[53,19,57,17,61,23,65,53,65,66,53,66,52,48],honey)
	polygon(locks,[54,22,57,19,58,24,57,37,56,46,56,56,53,63,54,45],shade)
	polygon(locks,[57,23,59,23,60,32,60,44,61,54,60,63,58,65,59,57,58,46,58,35],cream)
	polygon(locks,[61,35,62,40,63,53,63,62,62,66,62,56],sunlight)
	polygon(locks,[3,27,8,25,9,31,7,42,7,51,5,59,3,65,3,53],roots)
	polygon(locks,[6,29,8,27,8,35,6,44,6,50,5,54,5,44],shade)
	polygon(locks,[9,40,11,39,11,47,12,54,10,54,9,49],shade)
	var hood := Image.create(66,66,false,Image.FORMAT_RGBA8)
	# Pano dobrado atrás da têmpora: uma ponta roxa à esquerda, sem arco sobre a testa.
	sketch(hood,"v",[2,32,1,24,2,17,3,11,7,6,14,2,23,0,32,0,27,2,22,3,14,6,10,10,8,16,6,22,5,29,4,33])
	sketch(hood,"a",[2,26,3,16,5,10,11,5,19,2,27,1,21,3,14,6,9,11,6,18,4,27])
	sketch(hood,"e",[3,18,5,11,11,6,17,4,14,6,10,8,6,13])
	sketch(hood,"w",[6,11,9,7,15,4,18,4,13,6,9,9])
	var outside_hood := Image.create(66,66,false,Image.FORMAT_RGBA8)
	polygon(outside_hood,[0,0,23,0,14,2,7,6,3,11,2,17,0,18],Color.WHITE)
	# O Long_Hair tem dois recortes de topo diferentes. Desenhe a curva uma
	# vez e desloque-a com a cabeça; a franja e as pontas continuam animadas.
	var crown_rect := Rect2i(40,0,26,27)
	var crown := hair.get_region(crown_rect)
	var right_edge := [39,43,46,48,50,52,53,54,55,56,57,57,58,58,59,59,59,60,60,60,61,61,61,61,61,61,61]
	for y in crown.get_height():
		var last: int = right_edge[y] - crown_rect.position.x
		for x in crown.get_width():
			if x > last:
				crown.set_pixel(x,y,Color.TRANSPARENT)
			elif x == last and y in range(3,16):
				crown.set_pixel(x,y,honey)
	for i in 13:
		var cell := Rect2i(i*66,0,66,66)
		var delta := head.get_region(cell).get_used_rect().position - face0
		var origin := cell.position + crown_rect.position
		hair.fill_rect(Rect2i(origin,crown_rect.size + Vector2i(0,delta.y)),Color.TRANSPARENT)
		hair.blit_rect(crown,Rect2i(Vector2i.ZERO,crown.get_size()),origin + delta)
		for y in 66:
			for x in 66:
				var at := Vector2i(x,y) + delta
				if not Rect2i(0,0,66,66).has_point(at):
					continue
				var dest := cell.position + at
				var fabric := hood.get_pixel(x,y)
				if fabric.a > 0:
					hair.set_pixelv(dest,fabric)
				elif outside_hood.get_pixel(x,y).a > 0:
					hair.set_pixelv(dest,Color.TRANSPARENT)
				else:
					var tint := locks.get_pixel(x,y)
					if tint.a > 0 and hair.get_pixelv(dest).a > 0:
						hair.set_pixelv(dest,tint)
	return hair


# O Long_Hair abre espaço para os ombros da camisa masculina. Preenche apenas
# as frestas internas da composição feminina; as pontas soltas ficam livres.
func fit_shoulders(hair: Image) -> Image:
	var shirt := png(H + "fem/shirt/default.png")
	var original := png(H + "shirt/default.png")
	var scarf := png(H + "cape/default.png")
	for frame in 13:
		var start := frame * PORTRAIT
		for y in range(50,65):
			var left := start + 21
			var right := start + 43
			while left >= start and hair.get_pixel(left,y).a == 0:
				left -= 1
			while right < start + PORTRAIT and hair.get_pixel(right,y).a == 0:
				right += 1
			if left < start or right == start + PORTRAIT:
				continue
			for x in range(left+1,right):
				if scarf.get_pixel(x,y).a > 0 or shirt.get_pixel(x,y).a > 0:
					continue
				var sleeve := original.get_pixel(x,y)
				if sleeve.a > 0:
					shirt.set_pixel(x,y,sleeve)
				elif mini(x-left,right-x) <= 3:
					var edge := left if x-left < right-x else right
					hair.set_pixel(x,y,hair.get_pixel(edge,y))
				else:
					shirt.set_pixel(x,y,Color("171b35"))
	return shirt


func pose_stamp(img: Image, skin: Image, pose: Dictionary, pattern: Array, start: int) -> void:
	var down: Vector2i = pose.down
	var across: Vector2i = pose.across
	for y in pattern.size():
		var line: String = pattern[y]
		for x in line.length():
			if SWATCH.has(line[x]):
				var q := down * (start+y) + across * (int(pose.center)+x-line.length()/2)
				if Rect2i(0,0,32,32).has_point(q) and near_body(skin,q,2):
					img.set_pixelv(q,Color(SWATCH[line[x]]))

func world_set() -> void:
	var male := png(P+"skin/Default.png")
	var body := png(P+"fem/skin/Default.png")
	var top := patch_color(png(P+"fem/shirt/Default.png"),{"171b35":"d","1f2239":"g","2a2d48":"g","9e737e":"m"})
	var legs := patch_color(png(P+"fem/legs/Default.png"),{"171b35":"u","1f2239":"b","2a2d48":"b","9e737e":"t","463341":"u","101430":"x","dfc5e5":"o"})
	var hair := png(P+"hair/Default.png")
	var hair_map := U.ramp_map(hair,["9a8677","b4a193","f6ddcb"])
	hair_map["ffffff"] = SWATCH["f"]
	U.recolor(hair,hair_map)
	var mask := world_mask()
	var native_cape := png(P+"cape/Default.png")
	for y in mask.get_height():
		for x in mask.get_width():
			var color := mask.get_pixel(x,y)
			if color.a > 0:
				mask.set_pixel(x,y,Color(SWATCH["o"] if color.r < 0.8 else SWATCH["p"]))
	var fringe := ["....nrrrn....","..nrrccrrrn..",".rrccfccccrn.","nrcfcrrrrccrn","nccrr....rcrn","nrrn......rrn",".rn........rn"]
	var pony := ["..rn","rrrn","ttrn","rrcn","rcr.", "rcr.", "rn..","n..."]
	var hood := ["....aeeeea...", "..aeewweeea..", ".aea......ea.", "aea........oa",
		"ao.........av", "ao.........av", "av..........v", "av...........", "av...........", "v............"]
	var collar := [".dmm..gmm.","dmmgtggmgd","dgggbtgggd",".gmgdbtgd.",".dggggttd."]
	var hem := ["..ubbtbu..","..gggmgg..",".dgmggmgd.",".ddgggggd.","..ddd.dd.."]
	for r in ROWS.size():
		for c in ROWS[r]:
			var rect := Rect2i(c*CELL,r*CELL,CELL,CELL)
			var skin := body.get_region(rect)
			var pose := torso_pose(skin,male.get_region(rect))
			if not pose.is_empty():
				var cloth := top.get_region(rect)
				pose_stamp(cloth,skin,pose,collar,int(pose.front)-1)
				pose_stamp(cloth,skin,pose,hem,int(pose.waist)-1)
				top.blit_rect(cloth,Rect2i(0,0,CELL,CELL),rect.position)
			var off: Variant = U.eye_offset(male,r,c,"2a2d48",Vector2i(15,13))
			if off != null:
				hair.fill_rect(rect,Color.TRANSPARENT)
				var swing := -1 if r == 1 and c in [1,2] else 0
				U.stamp(hair,r,c,pony,SWATCH,Vector2i(9+swing,11),off)
				U.stamp(hair,r,c,fringe,SWATCH,Vector2i(10,6),off)
				U.stamp(hair,r,c,hood,SWATCH,Vector2i(9,5),off)
				U.stamp(mask,r,c,[".owppppw",".oopppp.","..pwoo..","...pp...","....p..."],SWATCH,Vector2i(12,14),off)
				U.stamp(mask,r,c,[".oa","aop","oaa","va.","v.."],SWATCH,Vector2i(10,15),off)
			elif r >= 6:
				# A capa original já acompanha o giro da cabeça e os rastros do dash.
				mask.blit_rect(native_cape,rect,rect.position)
	# A camada do Default inclui a cauda da capa, que balança a cada passo.
	# Sobrepõe o lenço da arqueira no rosto e conserva o tecido original nas costas.
	native_cape.blend_rect(mask, Rect2i(Vector2i.ZERO,mask.get_size()), Vector2i.ZERO)
	save(top, P + "fem/shirt/Forest_Archer.png")
	save(legs, P + "fem/legs/Forest_Archer.png")
	save(hair, P + "hair/Forest_Archer.png")
	save(native_cape, P + "cape/Forest_Archer.png")

func _initialize() -> void:
	world_set()
	var head := png(H+"fem/head/default.png")
	var hair := portrait_hair(head)
	save(fit_shoulders(hair), H + "fem/shirt/forest_archer.png")
	save(hair, H + "hair/forest_archer.png")
	quit(1 if errors else 0)
