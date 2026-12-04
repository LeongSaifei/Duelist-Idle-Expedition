# 用户选定的简约像素规格

![风格参考](simple_pixel_reference.png)

这是风格图，不能将它当作新角色的身份图或输出背景。生成前查看它，并将其作为风格输入实际附给生图工具，不能只把路径写在提示词里。

## 从参考图提取什么

|要素|后续生成要求|
|---|---|
|像素尺度|按用户给出的逻辑身体净高组织形体。母图像整倍数放大的低分辨率sprite，像素台阶清楚、大小统一。工具输出画布尺寸仍不作精确承诺。|
|剪影|头、躯干、四肢、衣摆、武器以少量连贯色块区分。轮廓比材质细节优先。|
|颜色|每种材质用少量平涂色块区分结构，不添加光照阴影或高光效果。约12–18个设计色为默认预算，复杂角色最多约24色。避免靠很多相近颜色塑形。|
|明暗|平涂色块，无光照阴影、柔光、体积渐变、环境反光或毛玻璃渲染。|
|面部|眼、鼻、嘴用少量像素标记暗示；保持动作与朝向可读，不画精细动漫眼睛、睫毛和瞳孔反射。|
|衣甲|衣襟、腰带、衣摆和甲壳整体轮廓即可表达职业。少量大褶皱，不逐片描绘鳞甲、刺绣、花纹、铆钉。|
|边缘|阶梯形像素边，深色描边仅用于必要分界，不为每个内部形体套细线。默认不抖色，不做散点纹理。|
|特效|用少量独立像素块表现火、冰、光或烟，集中在动作事件处。发射物/区域效果明确要求无角色、无施法者、无同伴。|

参考图中的暖色场景、地面及任何阴影都不进入生成。输出真实Alpha透明PNG，主体外Alpha为0；禁止地面阴影、接触阴影、投影、环境遮蔽和假透明棋盘格。不能因此给所有角色套紫色兜帽、法杖、书本、同一种性别或头身比。

## 参考图优先级

1. 用户新给的明确风格指令优先。默认使用本图；不得默默改用后期复杂立绘作为风格标准。
2. 身份图只约束角色种类、身体结构、服装和武器。若已有身份图比本风格复杂，用大色块保留主要识别特征，不继承它的纹理密度、光泽和插画细节。
3. 姿势图只约束肢体与动作，不继承画风、背景或另一角色身份。单个母图仍只画一个姿势。

## 可直接使用的风格段

```text
Simple low-resolution 2D pixel-art game sprite, matching the attached STYLE reference's visual complexity. Design at a logical body height of {target_height}px. The large source image must look like a nearest-neighbor enlargement of that tiny sprite, not a high-resolution illustration with a pixel filter. Large flat connected color clusters, consistent square pixel steps, minimal facial marks, a few solid colors per main material, about 12–18 design colors (up to 24 for a complex subject). Flat unlit color regions, sparse selective dark boundaries; no lighting shadows or highlights. Show clothing, fur, scales and armor as broad grouped shapes, without individual fibers, plates, scales, engraving or texture. Keep the user's specified anatomy, equipment and camera. No cinematic lighting, smooth gradients, glossy highlights, dense particles, painterly rendering or highly detailed anime/chibi illustration. The 2x export density must not increase visual detail. Genuine alpha-transparent PNG, alpha 0 outside the subject. No background, floor, ground shadow, contact shadow, cast shadow, drop shadow, ambient occlusion, halo or painted checkerboard. Exactly one pose.
```

颜色数、像素格和母图尺寸都是提示目标，不作模型精确服从的保证。本地色板、缩放和滤镜只处理输出，不证明风格一致。按用户既有约定不另做审美检查、自动重生或八帧试画；发现明显偏离时保留原图、如实标注，不自行进入改图循环。

## 已交付的动画样本

时灵法师重绘样本见 [制作说明与 Godot 动图](../../../../docs/animation/sprite/concepts/Chronomancer/simple_pixel_20261109/README.md)：58px 逻辑身体、2×资源、18色本体共用色板，42 张角色姿势与 6 张独立领域效果。后续参考其色块复杂度、固定标尺与动作关键姿势，不复制其身份，也不机械照搬每个动作帧数。重做已有角色使用 `revise_single_unit.py` 与 `styles/simple_pixel_v1.json`，先保存并核对当前版本备份；旧图集不经过该配置。
