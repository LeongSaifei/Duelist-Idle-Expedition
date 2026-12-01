extends RefCounted
const Config=preload("res://scripts/battle_core/point_circle/config.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")

static func expedition_map(id: String) -> Dictionary:
	var map_data: Dictionary=preload("res://scripts/models/expedition/expedition.gd").MAPS[id].duplicate(true)
	map_data.visual=Art.defaults()
	return {"format":Config.FORMAT,"map":map_data,"classes":Config.classes(),"placements":[],"options":Config.default_options()}

static func document(width: int=15,height: int=10,kind: String="bends") -> Dictionary:
	var terrain: Array[String]=[];var deployment: Array[String]=[]
	for y in height:
		var row:="";var deploy:=""
		for x in width:
			var wet:=false
			if kind=="segments":wet=x==width/2 and y%4<2
			elif kind=="bends":
				var center:=width/2+(1 if y>=height/3 and y<height*2/3 and width>4 else 0)
				wet=absi(x-center)<=0
				if width>4 and y in [height/3,height*2/3]:wet=x in [width/2,width/2+1]
			elif kind=="pool":wet=x>=width/3 and x<width*2/3 and y>=height/3 and y<height*2/3
			row+="#" if wet else "."
			deploy+="0" if wet else "1" if x<maxi(1,width/3) else "2" if x>=width-maxi(1,width/3) else "0"
		terrain.append(row);deployment.append(deploy)
	var map_data:={"id":"art_%s_%dx%d"%[kind,width,height],"name":GameText.battle_ui("board_art_examples.document.name")%[kind,width,height],"width":width,"height":height,"terrain":terrain,"deployment":deployment,"visual":Art.defaults()}
	return {"format":Config.FORMAT,"map":map_data,"classes":Config.classes(),"placements":[],"options":Config.default_options()}
