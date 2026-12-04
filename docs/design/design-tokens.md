# 设计令牌

Phase 0 文档基线，不是已实现的代码资源。

| 语义 | 值 |
|---|---|
| 主色 | #181818 |
| 页面背景 | #F7F6F2 |
| 内容背景 | #FFFFFF |
| 次级文字 | #666666 |
| 分割线 | #E5E3DE |
| 页面水平边距 | 20vp |
| 间距体系 | 4、8、12、16、24、32vp |
| 商品图片比例 | 1:1 |
| 商品图片圆角 | 4vp |
| 普通卡片圆角 | 8vp |
| 主按钮圆角 | 6vp |
| 主按钮高度 | 48vp |
| 正文字体 | 鸿蒙系统默认字体优先 |

20vp 为页面边距专用值。字号、行高、状态色和按压表现待组长确认，业务模块不得自行定义冲突值。

## 字体基线更新（2026-12-04）

组长指定全局采用得意黑 Smiley Sans v2.0.1，取代此前系统默认字体优先的约定。语义令牌为 Theme.FONT_FAMILY = SmileySans，字体通过根页面注册并由 ApplicationContext.setFont 全局应用，页面不各自硬编码字体名称。

本地资源：entry/src/main/resources/rawfile/fonts/SmileySans-Oblique.ttf，保持官方原版。许可保存在同目录 OFL.txt；源地址 https://github.com/atelier-anchor/smiley-sans/releases/tag/v2.0.1 。该款本身为斜体设计，不额外合成斜体。缺字依赖系统回退；不改变原字号、布局及间距令牌。
