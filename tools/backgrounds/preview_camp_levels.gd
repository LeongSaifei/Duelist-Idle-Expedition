extends SceneTree
## A contact sheet assembled from actual runtime sprites, with no artistic repainting.
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 root.size=Vector2i(1760,1100)
 root.content_scale_size=root.size
 root.transparent=false
 var paper:=ColorRect.new();paper.color=Color("eae4d5");paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.add_child(paper)
 var grid:=GridContainer.new();grid.columns=8;grid.add_theme_constant_override("h_separation",0);grid.add_theme_constant_override("v_separation",0);root.add_child(grid)
 grid.theme=preload("res://assets/ui/game_theme.tres")
 for level in range(1,40):
  var tile:=VBoxContainer.new();tile.custom_minimum_size=Vector2(220,220);grid.add_child(tile)
  var texture:=TextureRect.new();texture.custom_minimum_size=Vector2(220,188);texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  texture.texture=load("res://archive/backgrounds/camp_levels/retired_20261128/frames/level_%02d.png"%level);texture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;tile.add_child(texture)
  var label:=Label.new();label.text="Lv.%02d"%level;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.theme_type_variation="CaptionLabel";tile.add_child(label)
 for frame in 12:await process_frame
 await RenderingServer.frame_post_draw
 var path="res://archive/backgrounds/previews_20261128/camp_levels/"
 DirAccess.make_dir_recursive_absolute(path);root.get_texture().get_image().save_png(path+"all_levels.png")
 print("CAMP_CONTACT_SHEET_SAVED");quit()
