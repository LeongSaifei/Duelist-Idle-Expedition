extends RefCounted
## Pixel silhouettes shared by the atmospheric particles and the ground drawing pass.
## The three pigments in each stamp run from contact shadow through local colour to light.
const AIR := {
	"wind_sand":["876e49","baa171","e4cb91",["......1..","..122....","23.....2."]],
	"sea_spray":["668681","a4beb5","e0e4ca",["....3.",".2....","....22","..32..","..21.."]],
	"chaff":["806541","b59a5d","e1ce92",[".....3.","...32..","..221..",".312...","..1....",".1....."]],
	"paper_slips":["867d65","c0b99b","e8dec0",["..33322",".322222","322221.","..211.."]],
	"cinders":["8d5948","c58152","e7b371",["..1.",".12.",".32.","..1."]],
	"catkins":["897e5e","bdbda2","e3dfbf",["3...3..",".323.3.","..332..","...2...","...1...","....1.."]]
}
const COVER := {
	"sand_ribs":["8f7758","b2986e","cab38a",[".......22333..","...22331......",".221..........",".......2222...","....221......."]],
	"tide_wrack":["53594b","777a60","96947a",[".......22.....","...322.1..22..","..21..23321...",".22.22....12..","..21.......2.."]],
	"salt_bloom":["948e7d","bebca2","dedbc0",["........23....","..32..32.12...","..212.21..3...","3...223.......","21.....23....."]],
	"cinder_scree":["4e4340","716054","a2846a",["....3.......","...221..32..",".32111..211.","..211......2"]],
	"stubble":["816f49","ac955d","d0ba80",["..3.......2..","...2...3..2..",".3..2...2..1.","..2..1...2...","...1......1.."]],
	"paper_fibres":["8f856a","b7ad90","d1c8a8",[".....23331....","....3221....2.","..221....232..","........21...."]],
	"reed_litter":["695f45","98885d","bdab79",["...........3.","........322..","...3..22...2.","....21...22..",".322..221...."]],
	"tea_litter":["4d5740","758058","a2a475",["....32....","...322..3.","..221..22.","..1....1.."]]
}

static var _textures := {}

static func texture(kind: String, vertical: bool=false) -> Texture2D:
	var key:=kind+"/vertical" if vertical else kind
	if _textures.has(key):return _textures[key]
	var spec: Array=AIR[kind] if AIR.has(kind) else COVER[kind]
	var rows: Array=spec[3]
	var image:=Image.create(rows[0].length(),rows.size(),false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in rows.size():
		for x in rows[y].length():
			var index: int=rows[y].unicode_at(x)-49
			if index>=0:image.set_pixel(x,y,Color.html(spec[index]))
	if vertical:image.rotate_90(CLOCKWISE)
	_textures[key]=ImageTexture.create_from_image(image)
	return _textures[key]


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_textures.clear()
