# 角色 Sprite 动画

已为 `assets/sprites/Humans`、`Monsters`、`Familiars` 下的 38 个角色生成
331 段动画，共 1933 帧。动画引用原始 PNG 的 AtlasTexture 区域，不复制、不裁剪图片。
根目录的表格、预览图和参考工程不参与生成。

## 在 Godot 中使用

1. 打开 `scenes/sprite_animation_preview.tscn`，按 F6 预览。
2. 下拉选择角色和动作；支持暂停、重播、镜像、整数缩放和播放倍速。
3. 将 `assets/animations/characters/<分类>/<系列>/<角色>/animated_sprite.tscn`
   拖入自己的场景。根节点是 AnimatedSprite2D，默认循环播放 `idle`，使用像素最近邻过滤。
4. 也可以只将同目录的 `sprite_frames.tres` 拖到已有 AnimatedSprite2D 的 Sprite Frames 属性。

例如：

```gdscript
# 假设实例节点命名为 Assassin
$Assassin.play("attack1")
$Assassin.flip_h = true
# 单次动作结束后由自己的控制器切回 idle；death 通常保持最后一帧。
```

角色名称前缀已移除，动作统一为小写蛇形名称，例如 `idle`、`attack1`、`run_fast`、
`idle_transformed`、`orb_explode`。只生成原图已有动作；宠物的动作不等同于战斗角色动作。
投射物和特效仍保留为对应角色的独立动作，供单独的特效节点使用。
完整动作、原图、帧尺寸、帧数、FPS 和循环设置见 `assets/animations/characters/catalog.json`。

## 帧尺寸与播放设置

图集均为单行横向排列。多数帧是正方形；Rogue 为 184×137，Warlord 为 160×111，
Sorcerer 为 231×190。Sword、箭矢和长矛使用独立尺寸，避免把一支完整投射物切碎。
保留原始透明画布可保持同一动作中的原点稳定。

默认 10 FPS，待机和死亡为 8 FPS，跑步为 12 FPS。这些是方便预览的初始播放速度，
不是素材作者提供的时长。待机、移动和部分持续宠物动作循环，攻击、受击、死亡等播放一次。
攻击的命中时机需要由战斗控制器另行定义。

设置保存在 `tools/sprite_animation_settings.json`：

- `role_frame_sizes`：整个角色默认帧尺寸。
- `sheet_frame_sizes`：单张图集的例外尺寸，优先于角色设置。
- `fps_by_action` / `loop_actions`：按动作名称设置播放方式。
- `animation_overrides`：按图集相对路径单独设置，例如
  `"Humans/Assassin/Assassin/Attack1.png": {"fps": 12, "loop": false}`。

## 重新生成与验证

Python 3 标准库即可生成，无需 Pillow：

```sh
python3 tools/generate_sprite_animations.py
python3 tools/generate_sprite_animations.py --check
```

生成器先检查所有图集再写入资源；不认识的非整除图集会报错，需明确配置尺寸。
新增素材放入 `assets/sprites/<分类>/<系列>/<角色>/`；不要把独立切割帧放到更深层目录。
重新生成会覆盖生成的 `.tres`、`.tscn` 和 catalog，因此请通过设置文件调整速度和循环。
删除角色或动作图集后，需要手动删除对应的旧角色生成目录。

macOS 验证命令（其他平台替换 Godot 路径）：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import --quit
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/sprites/test_sprite_animations.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . scenes/sprite_animation_preview.tscn -- --smoke-test
```

最后一条会遍历全部角色和动作，保存 `artifacts/sprite-animation-preview.png` 并退出。
