# 夜航 V2：几何美术交付

本轮由 `CONTRACT-V2.md` 约束。旧版四张生成背景保留在历史原型中，不参与新版画面、碰撞或地形。当前所有房屋、人物、桥、树、邮局家具和交互对象都由 Three.js 实体几何组成。没有整张风景贴片，没有远程素材请求。

## 建模接口与空间

- `dist/src/materials.js`：`createMaterials()` 返回缓存的哑光色块材质、线材质和 `dispose()`。Three.js 0.187.0 从项目内 vendor 加载。96 × 96 的算法纹理只描述表面颜料与木纹，不包含物体形象；四阶 Toon 明暗不采用金属/PBR 高光。
- `dist/src/models.js`：`createEntityModel(entity, materials?)`、`createPlayerModel()`、`updateEntityModel(group, entity, state, t, dt)`。实体保持 local 坐标，根节点位置为零，由 scene 按 world-v2 放置。
- 所有房屋基底、邮局墙段、桥面和码头尺寸取同一份 entity。屋檐、窗台与花盆作为物理外伸细节，不修改碰撞。邮局南门净开口 1.8，墙厚 0.25，与世界碰撞公式一致。`userData.roof/frontWall` 可分别隐藏，内部桌椅家具的实体 ID 不合并进房屋。
- 玩家脚底 y = 0，站立高度 1.55；`userData.legs/arms/head/bag` 提供可动画部件。三个 NPC 共享人体尺度、分别有工作服和帽子细节。
- 桥交互点 x = 27，模型跨距中心通过 `spanCenterOffsetX = 6.5` 到 x = 33.5，桥面世界 x = 28…39，宽 3，顶面 y = 0.08。三段依次由 `state.bridge.boards` 控制，第三段完成才由世界逻辑开放通行。
- 邮局真实屋顶、墙、地板、书架、窗框、门洞；电脑实体含桌腿、CRT 外壳、键盘和台灯。树由体积枝干与不规则叶冠组成，`userData.canopy/occluders` 可供镜头遮挡处理。井、灯塔、花盆、木料、贝壳、石头均为几何体。

## 状态呈现

- 木料、贝壳和邮包按游戏状态隐藏。
- 花圃严格读取 `empty / seeded / sprout / leaf / bloom`；growth 0…25 秒控制植株高度，bloom 才显示花瓣，浇水改变土色，收获后恢复空土。
- 灯塔收到 keeper 邮件后点亮灯室和局部暖光。
- 钓鱼线和活动浮漂统一归 scene.js，从玩家手向真实海面抛出。fishSpot 模型仅保留竿架与闲置竿，钓鱼期间隐藏闲置竿，避免两个浮漂。
- audio.js 保持 gesture 才创建音频、明确启用后才播放。V2 的拾取/修桥/钓鱼事件有对应音色；`event(eventObject)` 可区分 cast/bite/caught/early/missed，旧的 `event(type)` 仍兼容。鸟鸣、海风、水声和稀疏旋律使用本地 Web Audio 合成。

## 当前验证

2026-12-01 17:34 UTC：Node 成功创建世界全部 80 个实体，核对 local 根节点、ID、每个几何 position/normal/uv 数值有限；桥 0、1、2、3 段显隐逐项验证；花圃开花和收获状态验证；模型、材质、音频模块均通过 JS 语法检查。静态部件按材质批处理，首版约 471 个 mesh、269k 展开顶点（含实例展开估算），后续以浏览器实际 draw calls/FPS 为准。

尚未以这些结构检查代替真实画面验收。主代理负责浏览器首验，并将提供构图、遮挡、体积、比例和运行性能证据；材质与轮廓会据此迭代。

## 参考处理

主代理已实际查看 Alariko 的 Nucleus 官方展售图 Village 与 Village & Towers。借鉴的是大色块、歪斜轮廓、稀疏边线、白墙局部剥落以及街区高差组织，不复制房屋布局、具体画面或画中资产。当前首版的正交摄影与原始几何仍是待审实现，不以“用了 Toon 材质”作为风格达标证据。

- https://www.gallerynucleus.com/detail/38496/
- https://www.gallerynucleus.com/detail/38504/
