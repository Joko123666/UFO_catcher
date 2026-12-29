extends RefCounted

const EarthArt := preload("res://scripts/recovery/recovery_earth_art.gd")

# Vector artwork follows the authored collision silhouette, including open
# compound gaps. All decoration is clipped; it never changes physics or COM.
static func rect(center: Vector2, size: Vector2, fill: String, radius := 0.0, stroke := "none", width := 1.0) -> String:
	return '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [center.x-size.x*.5,center.y-size.y*.5,size.x,size.y,radius,fill,stroke,width]

static func circle(center: Vector2, radius: float, fill: String, stroke := "none", width := 1.0) -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [center.x,center.y,radius,fill,stroke,width]

static func path(points: String, color: String, width := 1.0) -> String:
	return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % [points,color,width]

static func vents(center: Vector2, count: int, length: float, horizontal := true) -> String:
	var result := ""
	for i in range(count):
		var offset := (i-(count-1)*.5)*5.0
		result += rect(center+Vector2(0,offset) if horizontal else center+Vector2(offset,0),Vector2(length,2) if horizontal else Vector2(2,length),"#102534",1)
	return result

static func fasteners(size: Vector2) -> String:
	var result := ""
	for x in [-1,1]:
		for y in [-1,1]:
			var point := Vector2(x*(size.x*.5-6),y*(size.y*.5-6))
			result += circle(point,1.6,"#172c39","#c4d9db",.6)
	return result

static func silhouette(data: Dictionary, stroke := "none", width := 1.0) -> String:
	var size: Vector2 = data.size
	if data.has("mass_parts"):
		var result := ""
		for part in data.mass_parts: result += rect(part.position,part.size,"white",0,stroke,width)
		return result
	if data.shape == "circle": return circle(Vector2.ZERO,size.x*.5,"white",stroke,width)
	if data.shape == "polygon":
		var points: Array[String] = []
		for p in data.points: points.append("%s,%s" % [p.x,p.y])
		return '<polygon points="%s" fill="white" stroke="%s" stroke-width="%s"/>' % [" ".join(points),stroke,width]
	return rect(Vector2.ZERO,size,"white",size.x*.5 if data.shape=="capsule" else 0.0,stroke,width)

static func to_svg(data: Dictionary) -> String:
	if data.get("earth_object",false):
		return EarthArt.to_svg(data)
	var size: Vector2 = data.size
	var hue: Color = data.color
	var metal := hue.darkened(.20).to_html(false)
	var light := hue.lightened(.35).to_html(false)
	var dark := hue.darkened(.65).to_html(false)
	var defs := '<defs><linearGradient id="metal" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#%s"/><stop offset=".22" stop-color="#%s"/><stop offset=".66" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient><linearGradient id="glass" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#83e5f5"/><stop offset=".32" stop-color="#224c61"/><stop offset="1" stop-color="#0b202e"/></linearGradient><clipPath id="shell">%s</clipPath></defs>' % [light,metal,metal,dark,silhouette(data)]
	var art := rect(Vector2.ZERO,size,"url(#metal)")
	if data.has("mass_parts"):
		for part in data.mass_parts:
			var p: Vector2 = part.position
			var dimensions: Vector2 = part.size
			var dense: bool = float(part.mass)/(dimensions.x*dimensions.y) > .0005
			art += rect(p,dimensions-Vector2(2,2),"#"+hue.darkened(.35 if dense else .12).to_html(false),0,"#b4c9cc",1.2)
			art += rect(p,dimensions-Vector2(8,8),"url(#metal)",0,"#203e4b",1.4)
			art += rect(p+Vector2(0,-dimensions.y*.5+6),Vector2(maxf(4,dimensions.x-12),2),"#d1dfd7")
			if dimensions.x > 36 and dimensions.y > 25:
				art += vents(p+Vector2(0,dimensions.y*.15),3,minf(26,dimensions.x-16))
			art += circle(p+dimensions*.5-Vector2(6,6),1.6,"#162c38","#d2d9cb",.6)
	else:
		art += rect(Vector2(-size.x*.29,0),Vector2(2,size.y),"#ffffff",0)+rect(Vector2(size.x*.32,0),Vector2(3,size.y),"#1b3442")
		art += fasteners(size)
	match str(data.name):
		"경량 샘플":
			art += rect(Vector2.ZERO,Vector2(27,57),"#142b35",9,"#ffce68",1.6)
			art += rect(Vector2(0,-3),Vector2(19,43),"url(#glass)",7)
			art += rect(Vector2(0,2),Vector2(10,24),"#8ce6c2",4)
			art += rect(Vector2(0,-32),Vector2(40,8),"#455b65",2)+rect(Vector2(0,32),Vector2(40,8),"#455b65",2)
			art += rect(Vector2(0,33),Vector2(15,2),"#ffcc74",1)
		"표준 더미":
			art += rect(Vector2(0,-30),Vector2(35,25),"#192f3d",10,"#9ac4cd",1.5)
			art += rect(Vector2(0,-30),Vector2(24,12),"url(#glass)",5)
			art += rect(Vector2(0,7),Vector2(35,28),"#254959",5,"#ccd2ad",1.2)
			art += vents(Vector2(0,7),3,22)
			art += circle(Vector2(0,34),6,"#163542","#efd07c",2)
		"중량 금고":
			art += rect(Vector2.ZERO,size-Vector2(12,12),"#334954",2,"#c3d1cb",2)
			art += rect(Vector2.ZERO,size-Vector2(22,22),"url(#metal)",1,"#102a39",2)
			art += circle(Vector2(-4,2),15,"#142d3b","#aec5c4",2)+circle(Vector2(-4,2),7,"#90a6a5","#e6d9a6",2)
			art += path("M -4 -10 V 14 M -16 2 H 8","#aebfc1",2.5)
			art += rect(Vector2(25,-12),Vector2(8,5),"#83dab9",1)+vents(Vector2(25,9),3,8)
		"편중 운송함":
			art += rect(Vector2(-24,0),Vector2(30,38),"url(#glass)",2,"#1f3c48",2)
			art += rect(Vector2(24,0),Vector2(33,43),"#233f4b",1,"#ddc078",2)
			art += vents(Vector2(24,0),5,24)
			art += rect(Vector2(0,0),Vector2(5,66),"#d1c18b")
		"구형 캡슐":
			art += rect(Vector2.ZERO,Vector2(68,14),"#163746")
			art += circle(Vector2.ZERO,19,"#112837","#c5ddd8",2)+circle(Vector2.ZERO,13,"url(#glass)")
			art += circle(Vector2(-4,-4),3,"#befff0")
			art += path("M -24 -17 Q 0 -31 24 -17 M -22 22 Q 0 29 22 22","#a6d1d9",1.5)
		"장대형 캡슐":
			art += rect(Vector2.ZERO,Vector2(20,83),"#274b48",9,"#c0daca",1.2)
			for y in [-25,0,25]: art += rect(Vector2(0,y),Vector2(28,5),"#bdd2bc",1)
			art += rect(Vector2(0,-44),Vector2(12,7),"#adf4c3",2)+circle(Vector2(0,44),5,"#18363e","#b4d8b4",1.4)
		"넓은 판":
			art += rect(Vector2.ZERO,Vector2(122,23),"#183a50",1,"#e1c180",1)
			for x in range(-50,60,20):
				art += rect(Vector2(x,0),Vector2(16,16),"url(#glass)",0,"#7bafbd",.6)
			art += path("M -60 0 H 60","#d7c894",1)
		"삼각 쐐기":
			art += '<path d="M 0 -29 L 33 35 H -33 Z" fill="#304955" stroke="#f3bc8e" stroke-width="1.6"/>'
			art += '<path d="M 0 -12 L 21 27 H -21 Z" fill="url(#metal)"/>'
			art += rect(Vector2(0,32),Vector2(36,4),"#ffd095",1)+circle(Vector2(0,11),5,"#153341","#abd5cd",1)
		"L형 블록":
			art += rect(Vector2(-36,-14),Vector2(16,47),"#283d58",2,"#b5afe2",1.4)
			art += path("M -35 -28 V 28 H 34","#d3c0ed",3)
			art += rect(Vector2(26,40),Vector2(24,14),"#a6e1dd",2)
		"T형 블록":
			art += rect(Vector2(0,-40),Vector2(93,14),"#193c4c",2,"#b6dcdd",1)
			art += circle(Vector2(0,-40),7,"url(#glass)","#a7ecde",1.2)
			art += rect(Vector2(0,10),Vector2(12,51),"#163844",2)+rect(Vector2(0,10),Vector2(4,31),"#b1efda",1)
		"아령형 블록":
			for x in [-44,44]:
				art += rect(Vector2(x,0),Vector2(23,46),"#2d344d",3,"#d5b3d5",1.3)+vents(Vector2(x,0),5,15)
			art += rect(Vector2.ZERO,Vector2(42,9),"#d3bfd4",2)
		"편중 망치":
			art += rect(Vector2(0,-44),Vector2(62,21),"#233b46",1,"#dfc58b",1.4)+vents(Vector2(0,-44),3,42)
			for y in [0,17,34,51]: art += rect(Vector2(0,y),Vector2(15,4),"#ccae73",1)
		"연습용 방향 블록":
			art += rect(Vector2.ZERO,size-Vector2(10,10),"#204947",3,"#a4d7c1",1.5)
			art += rect(Vector2(0,0),Vector2(42,49),"#183b3c",2)
			art += '<path d="M 0 -22 L -14 -5 H -5 V 19 H 5 V -5 H 14 Z" fill="#a7f0cf"/>'
			art += rect(Vector2(-23,-24),Vector2(4,8),"#f5d889",1)+rect(Vector2(23,24),Vector2(4,8),"#f5d889",1)
		"편중 갈고리":
			art += rect(Vector2(-40,0),Vector2(12,66),"#173d3f",2)+path("M -40 -26 V 29 H 33","#9ed7b9",2)
			art += rect(Vector2(17,36),Vector2(55,17),"#24483f",1,"#e4c885",1.5)+vents(Vector2(17,36),2,38)
			art += circle(Vector2(-40,-35),6,"#132f38","#cae3cb",1.4)
		"계단형 전력 모듈":
			art += rect(Vector2(-48,-16),Vector2(18,56),"#243c59",2)+vents(Vector2(-48,-16),6,11)
			art += rect(Vector2(32,-4),Vector2(20,37),"#1e354b",2,"#ecd18a",1.5)+vents(Vector2(32,-4),4,13)
			art += path("M -43 39 H 47","#b6d0ec",2)+circle(Vector2(-12,40),4,"#8adecf")
		"비대칭 탐사 장치":
			art += rect(Vector2.ZERO,Vector2(49,34),"#294453",5,"#ecd9ac",1.6)
			art += circle(Vector2.ZERO,12,"#102f42","#c1d7cd",1.5)+circle(Vector2.ZERO,8,"url(#glass)")+circle(Vector2(-2,-2),2,"#daffec")
			art += rect(Vector2(56,0),Vector2(34,31),"#3e4646",2,"#ffcc78",1.5)+vents(Vector2(56,0),4,23)
			art += rect(Vector2(-56,0),Vector2(32,15),"url(#glass)",0,"#bdd6d4",1)
			art += rect(Vector2(0,-40),Vector2(11,17),"#c9d5cc",2)+circle(Vector2(0,-44),4,"#6be4df")
			art += rect(Vector2(0,40),Vector2(25,19),"#193b4b",2,"#e2c49b",1.2)+vents(Vector2(0,40),3,16)
	# A clipped inset contour keeps every open gap transparent and the outside
	# silhouette aligned with collision shapes, including legacy cargo artwork.
	var outline := silhouette(data,"#142d3a",3).replace('fill="white"','fill="none"')
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">%s<g clip-path="url(#shell)">%s%s</g></svg>' % [size.x*3,size.y*3,-size.x*.5,-size.y*.5,size.x,size.y,defs,art,outline]

static func make_texture(data: Dictionary, atlas: Image = null) -> Texture2D:
	if data.get("earth_object", false) and EarthArt.FRAMES.has(data.id):
		if atlas == null:
			atlas = load(EarthArt.ATLAS_PATH)
		return EarthArt.make_texture(data, atlas)
	var image := Image.new()
	if image.load_svg_from_string(to_svg(data)) != OK:
		push_error("Target artwork could not be rasterized: "+str(data.name)); return null
	return ImageTexture.create_from_image(image)
