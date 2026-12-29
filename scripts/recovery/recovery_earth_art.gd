extends RefCounted

# The atlas is imported as Image, so the same cuts work in headless checks and
# exported games. Key by stable object ID, independent of mission or slot order.
const ATLAS_PATH := "res://assets/sprites/earth_cargo.png"
const FRAMES := {
	"milk_can": Rect2i(75, 23, 159, 263),
	"scarecrow": Rect2i(310, 20, 238, 270),
	"safe": Rect2i(590, 48, 221, 236),
	"washing_machine": Rect2i(866, 48, 226, 236),
	"hay_bale": Rect2i(1126, 32, 256, 257),
	"gas_cylinder": Rect2i(115, 313, 73, 259),
	"bench": Rect2i(293, 378, 269, 173),
	"road_sign": Rect2i(585, 345, 231, 198),
	"chair": Rect2i(890, 332, 174, 238),
	"table": Rect2i(1123, 375, 266, 173),
	"barbell": Rect2i(12, 660, 277, 127),
	"statue": Rect2i(307, 578, 239, 269),
	"wooden_crate": Rect2i(582, 609, 225, 220),
	"cow": Rect2i(821, 612, 282, 214),
	"tractor": Rect2i(1108, 609, 283, 228),
	"car": Rect2i(8, 920, 291, 155),
	"ceramic_vase": Rect2i(361, 867, 135, 239),
	"potted_tree": Rect2i(604, 868, 165, 239),
	"floor_lamp": Rect2i(884, 868, 132, 239),
	"wheelbarrow": Rect2i(1085, 919, 293, 172),
}


static func make_texture(data: Dictionary, atlas: Image) -> Texture2D:
	var frame: Rect2i = FRAMES[data.id]
	var image := atlas.get_region(frame)
	var size := Vector2i(data.size * 3)
	image.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# Authored in object-local coordinates: art, collision and center overlays share
# the same scale. Open spaces remain transparent, including legs and wheels.
static func to_svg(data: Dictionary) -> String:
	var art := ""
	match str(data.id):
		"milk_can":
			art = '<path d="M -10 -45 H 10 L 13 -31 Q 22 -25 22 -13 V 35 L 15 45 H -15 L -22 35 V -13 Q -22 -25 -13 -31 Z" fill="url(#steel)"/><path d="M -19 -17 Q -29 -31 -13 -31 M 19 -17 Q 29 -31 13 -31" fill="none" stroke="#788e96" stroke-width="4"/><rect x="-14" y="-45" width="28" height="7" rx="2" fill="#536a76"/><path d="M -20 19 H 20 M -19 30 H 19" stroke="#8399a1" stroke-width="2"/><rect x="-12" y="-12" width="24" height="24" rx="3" fill="#e7e4d1"/><path d="M -5 -6 H 5 V 6 H -5 Z" fill="#588a98"/>'
		"scarecrow":
			art = '<path d="M -6 22 H 6 V 61 H -6 Z" fill="#795634"/><path d="M -48 -12 H 48 V 4 H 18 V 29 H -18 V 4 H -48 Z" fill="#b77956"/><path d="M -48 -4 H 48 M 0 -12 V 29" stroke="#d6ac73" stroke-width="3"/><circle cy="-40" r="15" fill="#d8b775"/><path d="M -19 -48 H 19 L 10 -55 H -9 Z" fill="#8e653e"/><path d="M -7 -40 L -3 -36 M -3 -40 L -7 -36 M 4 -40 L 8 -36 M 8 -40 L 4 -36 M -6 -30 Q 0 -26 7 -31" stroke="#5c4632" fill="none" stroke-width="1.6"/><path d="M -17 23 L -24 32 M -9 25 L -12 35 M 10 24 L 15 35 M 17 24 L 24 31" stroke="#d8b775" stroke-width="3"/>'
		"safe":
			art = '<rect x="-42" y="-38" width="84" height="76" rx="4" fill="#526471"/><rect x="-35" y="-31" width="70" height="62" rx="2" fill="url(#steel)" stroke="#263d4a" stroke-width="3"/><circle cx="-4" r="15" fill="#415462" stroke="#c5d5d5" stroke-width="2"/><circle cx="-4" r="7" fill="#bdc9c8"/><path d="M -4 -11 V 11 M -15 0 H 7" stroke="#263d4a" stroke-width="3"/><path d="M 24 -8 V 11" stroke="#e0d2a6" stroke-width="5"/><path d="M -39 -22 H -30 M -39 22 H -30" stroke="#243944" stroke-width="6"/>'
		"washing_machine":
			art = '<rect x="-48" y="-33" width="96" height="66" rx="4" fill="#dce4df" stroke="#627b85" stroke-width="2"/><path d="M -47 -16 H 47" stroke="#718e95" stroke-width="2"/><rect x="-40" y="-28" width="26" height="7" rx="1" fill="#94b7bd"/><circle cx="34" cy="-24" r="5" fill="#405c6c"/><circle cx="23" cy="-24" r="2" fill="#73b9aa"/><circle cx="-7" cy="7" r="23" fill="#8ba3a9" stroke="#f1f3e7" stroke-width="3"/><circle cx="-7" cy="7" r="17" fill="url(#glass)"/><path d="M -20 11 Q -8 0 6 12 M -21 17 Q -9 8 5 18" fill="none" stroke="#8cc6c8" stroke-width="3"/><rect x="26" y="12" width="12" height="13" rx="2" fill="#859c9f"/><path d="M -40 31 H -27 M 28 31 H 41" stroke="#354d58" stroke-width="3"/>'
		"hay_bale":
			art = '<circle r="34" fill="#c99e49" stroke="#77552a" stroke-width="2"/><path d="M 24 13 C 37 -12 3 -35 -18 -20 C -43 1 -10 36 13 19 C 34 0 1 -21 -13 -8 C -27 8 3 22 9 6 C 14 -6 -6 -10 -6 1" fill="none" stroke="#f0ce79" stroke-width="4"/><path d="M -22 -22 L -14 -29 M 21 -24 L 28 -15 M -30 10 L -23 24 M 8 28 L 20 22 M -3 -30 L 10 -29" stroke="#98732f" stroke-width="2"/>'
		"gas_cylinder":
			art = '<rect x="-17" y="-53" width="34" height="113" rx="16" fill="#bf7550" stroke="#784d3c" stroke-width="2"/><path d="M -11 -47 V -64 H 11 V -47 Z" fill="none" stroke="#805638" stroke-width="3"/><path d="M 0 -54 V -63 M -6 -62 H 6" stroke="#a7c5ba" stroke-width="3"/><rect x="-15" y="-13" width="30" height="25" fill="#e9d9b8"/><path d="M 0 -8 Q -11 3 0 8 Q 10 2 0 -8" fill="#ba6444"/><path d="M -13 53 H 13 V 65 H -13 Z" fill="#704e3d"/>'
		"bench":
			art = '<path d="M -60 11 H -44 V 40 H -60 Z M 44 11 H 60 V 40 H 44 Z" fill="#394a49"/><rect x="-72" y="-32" width="144" height="26" rx="3" fill="#a67a49"/><path d="M -71 -19 H 71" stroke="#5f452d" stroke-width="2"/><rect x="-72" y="-1" width="144" height="14" rx="2" fill="#c3955f"/><path d="M -54 -29 V -8 M 54 -29 V -8 M -54 2 V 11 M 54 2 V 11" stroke="#edc58b" stroke-width="2"/>'
		"road_sign":
			art = '<path d="M 0 -44 L 44 44 H -44 Z" fill="#c74e41"/><path d="M 0 -29 L 31 35 H -31 Z" fill="#f0dfba"/><path d="M -4 -7 H 4 V 14 H -4 Z" fill="#444c49"/><circle cy="24" r="4" fill="#444c49"/>'
		"chair":
			art = '<rect x="-52" y="-56" width="32" height="112" rx="3" fill="#a57649"/><rect x="-45" y="-47" width="18" height="34" rx="2" fill="#ceaa73"/><rect x="-20" y="1" width="72" height="22" rx="2" fill="#c1955e"/><rect x="28" y="23" width="24" height="33" fill="#8c613d"/><path d="M -37 -44 V -18 M -45 26 V 55 M -16 8 H 47 M 36 28 V 52" stroke="#e0bb83" stroke-width="2"/>'
		"table":
			art = '<path d="M -52 -26 H -32 V 54 H -52 Z M 32 -26 H 52 V 54 H 32 Z" fill="#8c653e"/><rect x="-60" y="-54" width="120" height="28" rx="3" fill="#c69c65" stroke="#725035" stroke-width="2"/><path d="M -57 -44 H 57 M -55 -34 H 55 M -45 -20 V 48 M 40 -20 V 48" stroke="#e2bc80" stroke-width="2"/>'
		"barbell":
			art = '<rect x="-26" y="-9" width="52" height="18" rx="3" fill="url(#steel)"/><path d="M -12 -7 V 7 M -6 -7 V 7 M 0 -7 V 7 M 6 -7 V 7 M 12 -7 V 7" stroke="#687b85" stroke-width="2"/><rect x="-62" y="-32" width="36" height="64" rx="6" fill="#35444d" stroke="#96a8ad" stroke-width="2"/><rect x="26" y="-32" width="36" height="64" rx="6" fill="#35444d" stroke="#96a8ad" stroke-width="2"/><path d="M -53 -25 V 25 M -35 -25 V 25 M 35 -25 V 25 M 53 -25 V 25" stroke="#647880" stroke-width="3"/>'
		"statue":
			art = '<rect x="-52" y="52" width="104" height="16" rx="2" fill="#797d70" stroke="#3f5048" stroke-width="2"/><rect x="-17" y="59" width="34" height="5" fill="#c8b77c"/><path d="M -20 12 H -4 V 52 H -20 Z M 4 12 H 20 V 52 H 4 Z" fill="#618b77"/><path d="M -20 -36 H 20 V 12 H -20 Z" fill="url(#bronze)"/><path d="M -45 -33 H 45 V -17 H 20 V -10 H -20 V -17 H -45 Z" fill="url(#bronze)"/><circle cy="-48" r="14" fill="url(#bronze)"/><path d="M -10 -50 Q 0 -59 10 -50 M -9 -45 H -3 M 4 -45 H 9 M -6 -38 H 6 M -11 -29 L -4 5 M 4 -29 L 12 5" fill="none" stroke="#c1c39a" stroke-width="2"/><path d="M -15 22 V 47 M 10 23 V 48 M -46 -20 H -24 M 23 -20 H 44" stroke="#3d6655" stroke-width="3"/>'
		"wooden_crate":
			art = '<rect x="-32" y="-36" width="64" height="72" rx="2" fill="#a47745" stroke="#614329" stroke-width="2"/><path d="M -29 -19 H 29 M -29 -1 H 29 M -29 17 H 29" stroke="#674a31" stroke-width="2"/><path d="M -26 -32 V 32 M 26 -32 V 32" stroke="#d7ad72" stroke-width="8"/><path d="M -18 29 L 18 7" stroke="#c69b61" stroke-width="7"/><path d="M -12 -8 V -25 L -18 -19 M -12 -25 L -6 -19 M 11 -8 V -25 L 5 -19 M 11 -25 L 17 -19 M -19 -5 H 18" fill="none" stroke="#493d2c" stroke-width="3" stroke-linecap="round"/>'
		"cow":
			art = '<path d="M -52 -27 V 4" stroke="#d3cfbc" stroke-width="7"/><path d="M -52 -1 V 9" stroke="#333b3d" stroke-width="7"/><path d="M -37 12 H -23 V 52 H -37 Z M 17 12 H 31 V 52 H 17 Z" fill="#e9e5d6"/><path d="M -37 43 H -23 V 52 H -37 Z M 17 43 H 31 V 52 H 17 Z" fill="#41474a"/><rect x="-48" y="-29" width="84" height="44" rx="15" fill="#e9e5d6" stroke="#9ca8a0" stroke-width="1.2"/><path d="M -39 -24 Q -17 -37 -16 -17 Q -12 -3 -30 -1 Q -44 4 -39 -24 M 1 -27 Q 23 -33 25 -9 Q 12 1 6 -9 Z" fill="#353e41"/><path d="M -6 12 Q -8 24 4 24 Q 12 24 13 12" fill="#d7a6a0"/><path d="M 35 -39 L 34 -52 L 41 -45 M 47 -40 L 50 -52 L 50 -41" fill="#e1cca0" stroke="#a58c65" stroke-width="1"/><rect x="28" y="-38" width="28" height="30" rx="9" fill="#e9e5d6" stroke="#9ca8a0" stroke-width="1"/><path d="M 29 -34 Q 19 -40 23 -27 L 30 -25" fill="#c3bda6"/><path d="M 40 -37 Q 51 -38 50 -24 L 41 -25 Z" fill="#353e41"/><circle cx="48" cy="-27" r="2" fill="#f8f4dc"/><rect x="34" y="-19" width="22" height="12" rx="5" fill="#dba5a1"/><circle cx="41" cy="-13" r="1.5" fill="#865f60"/><circle cx="51" cy="-13" r="1.5" fill="#865f60"/>'
		"tractor":
			art = '<path d="M -49 -45 H -1 V 9 H -49 Z" fill="#bd6840"/><path d="M -42 -39 H -8 V -9 H -42 Z" fill="url(#glass)"/><path d="M -25 -38 V -9" stroke="#cee0d4" stroke-width="3"/><rect x="-32" y="-7" width="90" height="30" rx="3" fill="#c77145"/><path d="M -2 -7 H 56 V 8 H -2 Z" fill="#d98850"/><path d="M 9 -9 V -30 H 16 V -9" fill="#3d4c4f"/><path d="M 47 -2 V 15 M 53 -2 V 15" stroke="#6b4332" stroke-width="3"/><circle cx="-48" cy="29" r="27" fill="#2d383c" stroke="#69756d" stroke-width="2"/><circle cx="-48" cy="29" r="15" fill="#d3ad6a"/><circle cx="-48" cy="29" r="5" fill="#706443"/><circle cx="53" cy="39" r="17" fill="#2d383c" stroke="#69756d" stroke-width="2"/><circle cx="53" cy="39" r="9" fill="#d3ad6a"/><path d="M -69 18 L -59 13 M -68 40 L -57 45 M -38 8 L -29 18 M -37 50 L -27 40" stroke="#899389" stroke-width="3"/>'
		"car":
			art = '<path d="M -52 -10 V -38 Q -52 -48 -40 -48 H 22 Q 32 -48 32 -36 V -10 Z" fill="#6a9cbe" stroke="#3e667d" stroke-width="1.5"/><path d="M -44 -39 H -15 V -16 H -44 Z M -10 -39 H 20 L 26 -16 H -10 Z" fill="url(#glass)" stroke="#b3d9dc" stroke-width="1.5"/><rect x="-80" y="-20" width="160" height="40" rx="8" fill="#6698bb" stroke="#36596f" stroke-width="1.5"/><path d="M -30 -17 V 14 M 28 -17 V 14 M -75 9 H 75" stroke="#b5d6d9" stroke-width="1.5"/><path d="M 38 -16 H 71" stroke="#3a6078" stroke-width="2"/><rect x="-23" y="-10" width="10" height="3" rx="1" fill="#d0ded5"/><rect x="8" y="-10" width="10" height="3" rx="1" fill="#d0ded5"/><rect x="70" y="-9" width="8" height="9" rx="2" fill="#f0d99e"/><rect x="-78" y="-9" width="7" height="9" rx="2" fill="#bc6752"/><circle cx="-54" cy="34" r="14" fill="#2b353d" stroke="#566b75" stroke-width="2"/><circle cx="54" cy="34" r="14" fill="#2b353d" stroke="#566b75" stroke-width="2"/><circle cx="-54" cy="34" r="7" fill="url(#steel)"/><circle cx="54" cy="34" r="7" fill="url(#steel)"/><path d="M -65 20 V 26 M -43 20 V 26 M 43 20 V 26 M 65 20 V 26" stroke="#3a4d58" stroke-width="3"/>'
		"ceramic_vase":
			art = '<circle cy="12" r="27" fill="#e1d0b1" stroke="#997b60" stroke-width="1.5"/><rect x="-11" y="-42" width="22" height="38" fill="#e1d0b1"/><rect x="-16" y="-46" width="32" height="8" rx="2" fill="#568996"/><rect x="-22" y="35" width="44" height="10" rx="3" fill="#568996"/><path d="M -24 0 Q 0 11 24 0 M -25 25 Q 0 35 25 25" fill="none" stroke="#568996" stroke-width="3"/><path d="M 0 4 V 25 M 0 15 Q -17 3 -13 17 Q -5 24 0 15 M 0 12 Q 15 -1 14 12 Q 9 20 0 17" fill="none" stroke="#568996" stroke-width="2"/>'
		"potted_tree":
			art = '<path d="M -7 -5 H 7 V 39 H -7 Z" fill="#806041"/><circle cy="-28" r="36" fill="#638b55" stroke="#3e6446" stroke-width="2"/><path d="M -23 -44 Q -4 -64 14 -48 M -28 -22 Q -16 -38 -5 -22 M 4 -17 Q 15 -33 29 -20" fill="none" stroke="#98b67a" stroke-width="5" stroke-linecap="round"/><path d="M 0 -21 V 21 M 0 4 L -13 -6 M 0 -4 L 12 -17" stroke="#547245" stroke-width="4" fill="none"/><rect x="-27" y="30" width="54" height="36" rx="4" fill="#a56e4a" stroke="#78513a" stroke-width="1.5"/><rect x="-27" y="30" width="54" height="9" rx="2" fill="#c18b60"/><path d="M -19 44 V 58 M 17 44 V 58" stroke="#cf9c70" stroke-width="3"/>'
		"floor_lamp":
			art = '<rect x="-6" y="-22" width="12" height="84" fill="url(#steel)"/><path d="M -26 52 H 26 V 64 H -26 Z" fill="#627c80" stroke="#b2c6be" stroke-width="1.5"/><path d="M -29 -64 H 29 L 42 -22 H -42 Z" fill="#d9c389" stroke="#9f8959" stroke-width="1.5"/><path d="M -18 -61 L -25 -26 M 0 -61 V -26 M 18 -61 L 25 -26" stroke="#eee1ba" stroke-width="3"/><path d="M -40 -25 H 40" stroke="#ad945e" stroke-width="4"/><path d="M 13 -22 V -8" stroke="#c7a967" stroke-width="1.5"/><circle cx="13" cy="-6" r="2" fill="#d3b981"/>'
		"wheelbarrow":
			art = '<path d="M 9 -3 H 23 V 31 H 9 Z" fill="#536b66"/><path d="M 16 -9 H 79 V 1 H 16 Z" fill="#889c8b"/><path d="M 66 -9 H 80 V 1 H 66 Z" fill="#4b5e58"/><path d="M -62 -21 H 22 L 9 13 H -50 Z" fill="#71987b" stroke="#3f6653" stroke-width="2"/><path d="M -58 -16 H 17 M -46 -11 L -37 8 M -31 -11 L -24 8 M -16 -11 L -11 8" stroke="#9bbb92" stroke-width="2"/><circle cx="-50" cy="20" r="19" fill="#303d41" stroke="#697f7b" stroke-width="2"/><circle cx="-50" cy="20" r="11" fill="#bec7af"/><circle cx="-50" cy="20" r="4" fill="#60746c"/><path d="M -59 20 H -41 M -50 11 V 29" stroke="#7a9080" stroke-width="2"/>'
	var size: Vector2 = data.size
	var defs := '<defs><linearGradient id="steel" x2="1" y2=".3"><stop stop-color="#6b8390"/><stop offset=".35" stop-color="#dce8e1"/><stop offset=".65" stop-color="#a7bdc2"/><stop offset="1" stop-color="#657e8c"/></linearGradient><linearGradient id="glass" x2=".8" y2="1"><stop stop-color="#a4d5d8"/><stop offset=".4" stop-color="#416e82"/><stop offset="1" stop-color="#243f54"/></linearGradient><linearGradient id="bronze" x2="1" y2=".4"><stop stop-color="#47715f"/><stop offset=".45" stop-color="#9bb297"/><stop offset="1" stop-color="#527968"/></linearGradient></defs>'
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">%s%s</svg>' % [size.x*3,size.y*3,-size.x*.5,-size.y*.5,size.x,size.y,defs,art]
