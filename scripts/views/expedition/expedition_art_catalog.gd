extends RefCounted
## Preview entries describe art only. They are never added to the battle provider.
const Biomes=preload("res://scripts/views/expedition/expedition_biomes.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
const KINDS=["outpost","pass","supply","camp","duel"]

static func entries() -> Array:
	var result: Array=[]
	for region in Biomes.catalogue():
		for slot in 5:
			var index:=int(region.index)*5+slot
			result.append({"id":"preview_%03d"%(index+1),"label":Expedition.stage_name_at(index),
				"route_index":index,"region_index":int(region.index),"region_name":str(region.name),
				"region_color":Color(str(region.palette[0])),"landmark_kind":KINDS[slot],
				"landmark_id":"expedition_"+str(region.prefix)+KINDS[slot],
				"available":true,"cleared":true,"art_only":true})
	return result
