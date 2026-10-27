# 项目字体

数字、英文与常用西文符号使用原创 [Ronin UI](ronin/README.md)，提供与中文角色匹配的六个光学字号。每个 `profiles/*.tres` 优先使用 Ronin UI，中文回退到原来的方正像素资源；原始中文 TTF 保持不变。

中文使用方正像素系列 `FZXIANGSU12 / 14 / 15 / 16 / 18 / 24.TTF`。六个字体的内部字重均为 Regular / 400；数字代表不同的像素字号版本，不能当成六种字重。

- Caption 12：辅助信息、卡片名称、提示。
- Body 14：全局默认、正文、输入框。
- Action 15：按钮与导航。
- Section 16：小标题与详情属性数值。
- Heading 18：分区标题。
- Display 24：主标题与角色名。

原始 TTF 的导入设置保存在对应 `.TTF.import`；`runtime/` 封装原始 TTF 字节及渲染设置，供全新项目在导入缓存建立前加载全局主题；`profiles/` 提供各角色的 FontVariation 资源。场景通过 `assets/ui/game_theme.tres` 的语义变体使用，脚本通过 `scripts/views/typography.gd` 使用。

完整排版、字重说明、行距、渲染设置和代码示例见 [字体规范](../../docs/UI/typography.md)。
