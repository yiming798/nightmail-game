# 夜航：原画与声音制作记录

> 路线状态更新：用户在看到 room/canal 后明确否定“整幅生成背景加贴图”的实现方向。现有四张背景仅作为已做尝试保留，不代表最终场景方案；新的背景、精灵与机关贴图生成已暂停。先完整研究用户提供的四段视频，再决定可构建的地图/实体世界。下文为历史制作记录；最后的精灵表建议已撤回。

2026-12-02，Asia/Shanghai。依据 `CONTRACT.md` 制作。主场景是可移动探索空间，图片只负责固定建筑与地面，不把机关、玩家或界面烘焙进背景。

## 美术与集成

四幅背景均由内置 `image_gen.imagegen` 原创生成。先生成运河广场作为画笔与配色基准，再以该基准图制作三个配套场景；未复制现成游戏资产。调用后目视检查，并用系统 `cwebp -q 89 -resize 1600 1000` 统一到引擎的固有尺寸。此步骤只进行尺寸标准化和 WebP 编码。生成目录里的原图保留，项目只引用下列本地资产。

| 场景 | 本地文件 | 固有尺寸 | 程序叠加的空间 |
| --- | --- | --- | --- |
| 阁楼 | `dist/assets/room.webp` | 1600 × 1000 | 下部木地板开放；信与角色由程序绘制 |
| 水渠广场 | `dist/assets/canal.webp` | 1600 × 1000 | 中部没有画运河；水渠、闸门、船与桥由程序绘制 |
| 风巷 | `dist/assets/wind.webp` | 1600 × 1000 | 下部石路开放；高台未画梯子，风帆和信篮由程序绘制 |
| 屋顶 | `dist/assets/roof.webp` | 1600 × 1000 | 下部露台开放；灯、灯座、镜面与送信线由程序绘制 |

共同语言：褪色珊瑚墙、奶油灰石板、鼠尾草叶、清浅海蓝与桃粉晨光；不规则铅笔边线、哑光水粉笔触与干刷表面。四幅图无人物、UI 或文字。主要可行走场地为 x150..1450、y460..930，建筑集中在上方和外缘。

素材目视检查不等于 G12 已通过。玩家脚底、碰撞、机关位置与真实画面的匹配，仍须在集成构建里检查。已向主代理指出：阁楼 CRT 约在 (780,290)，书桌下沿约 y460，门槛约 (1415,485)；屋顶对岸小屋暖窗约 (1380,210)。

## 最终提示词

### canal：风格基准，直接生成

Use case: stylized-concept. Asset type: finished playable background for an original hand-painted 2D exploration game, not a concept poster. Create a horizontal 16:10 illustration, 1600 by 1000 composition. Scene: a tiny crooked seaside town's stone-paved public square seen from an elevated three-quarter, almost isometric view. Soft early morning. In the TOP 40% of the image, clustered charming uneven coastal houses: worn warm ivory plaster, faded coral and terracotta walls, crooked wooden shutters, tiny soft amber windows, tiled roofs, a few potted plants along upper walls. A glimpse of a pale sea-blue harbor and soft pink-blue dawn sky above and between houses. Architectural drawing is intentionally wonky and observant, with confident irregular pencil outlines, opaque gouache brushwork, visible dry-brush pigment, small charming imperfections, nuanced soft color. Rich hand-painted indie game environment, warm human scale, quiet and inviting, nothing glossy or vector-flat. Palette: sun-faded coral, warm eggshell, dusty apricot, sage plants, light cyan sea, little cool blue-gray shadows.

CRITICAL GAMEPLAY COMPOSITION: the LOWER 55% is broad OPEN WALKABLE PLAZA, continuous light creamy-gray stone paving with subtle large irregular stones and gentle perspective, viewed clearly from above. Keep the rectangle x=150..1450, y=460..930 mostly empty so a small game character can walk. Buildings and objects must stay in the upper 40% or extreme outer edges. Keep all central paving at y=580..700 entirely clear and continuous: the game engine will draw a water channel there later, so DO NOT PAINT ANY CANAL, RIVER, WATER TROUGH, BRIDGE, POND OR GAP IN THE PLAZA. A small empty passage exits at the right edge near x=1450,y=600; a second passage at left edge near y=820. Do not put a foreground building across the bottom. No painted game character, no humans, no boats, no switches, no mechanical puzzle props, no arrows, no UI, no words, no text, no logos, no border, no vignette. The floor must occupy over half the frame. Level background goes edge to edge. Beauty comes from the buildings, pigment and light, while the walking area remains generous.

### room：以 canal 为风格参考，替换为阁楼

Edit the provided hand-painted game background into its companion INDOOR ATTIC scene. Replace the outdoor scene completely, but preserve the same original game's illustrative language: uneven pencil-like contours, detailed matte gouache dry brush, sun-faded coral and eggshell plaster, desaturated turquoise, honey colored timber, warm tiny lights, tender early morning, slightly crooked handmade architecture. Do not make a photo or glossy 3D render. Keep horizontal 16:10, exactly 1600x1000 game composition if possible.

This is a playable 2D room viewed from a high three-quarter angle so we can clearly see and walk on its floor. Show a cozy complete attic room with exposed dark wooden roof beams and warm cream plaster walls confined mostly to the TOP 40% of the image. The LOWER 60% must be broad EMPTY honey-colored wooden floorboards, subtly worn, nearly nothing on the floor; x150..1450,y460..930 is the open walking field. No big central rug. No foreground furniture or walls.

Scene landmarks in a 1600x1000 frame: a small old writing desk against the far wall centered around x760,y360, with its lower edge near y450; on it an unbranded beige CRT computer with a dark plain screen, a small warm desk lamp, a few books. Do NOT paint any letter, paper envelope or writing on the desk. A small open window in the upper-left wall around x260,y340, bottom at y420, showing a little pale blue sea, gauzy curtain lifted by a gentle breeze. A closed simple wooden door in the RIGHT side wall centered near x1400,y430, with its threshold near x1390,y550, reachable directly from the floor. A very small shelf of books and one trailing plant on the far wall; a few objects only against the upper walls. The sense of quiet comes from the sunlight from the window stretching a soft shape over the open boards.

Strict: no character, no humans, no pets, no letters or text, no UI, no logos, no drawn puzzle controls, no floating symbols, no vignette. The clear floor is more important than filling the frame with props. Top-down-ish camera with large accessible negative space, ready for a small hand-drawn player sprite to be overlaid.

### wind：以 canal 为风格参考，替换为风巷

Edit the provided original hand-painted coastal plaza illustration into a companion scene from the SAME GAME: a sheltered wide laundry lane between crooked little seaside houses. Replace the scene while preserving its lovely irregular pencil contours, dense matte gouache dry-brush, textured sun-faded coral and eggshell plaster, desaturated blue-green shutters, warm small amber windows, soft pink-blue dawn light. Same high three-quarter game camera, same gently handmade architecture. Horizontal 16:10, a 1600x1000 composition.

The houses, rooflines and small balconies occupy the TOP 40% and outer side edges. One fixed clothesline hangs high overhead in the UPPER QUARTER, between upper windows, with two little cream sheets and a faded rose cloth, softly curved in the breeze, but NOT hanging down into the playable ground. Between the houses is a small glimpse of light cyan sea and pink dawn. At the UPPER RIGHT around x1220,y440, paint a small elevated stone landing with a low wall and a simple blue door behind it. It is not yet reachable: do NOT paint a stairway or ladder up to this landing, the game will add that mechanism later. Do not draw a basket or interactive object on the platform.

CRITICAL PLAY SPACE: lower 55% must be spacious, nearly empty, uninterrupted pale cream-pink stone paving in gentle perspective, x150..1450,y460..930 clear for a walking character. Very subtle broad irregular paving texture, quiet cool blue-gray shadows. Leave x560,y700 and x980,y660 particularly empty for wind puzzle devices to be drawn by the engine. A small clear exit gap at right side around x1450,y540, a clear entrance gap at left near x100,y820. Plants only at the extreme left or right outer border. No central planters, furniture, walls or laundry on the floor. No water or canal here. No painted wind vanes, rotating fans, pinwheels, mechanical devices, ropes across the ground, baskets or ladders.

No characters, no people, no animals, no text, no symbols, no arrows, no UI, no logos, no frame, no vignette. This is a playable background, not a decorative concept poster. Warm, quiet, tactile hand-painted world, detailed upper architecture and generous empty walking ground.

### roof：以 canal 为风格参考，替换为海湾露台

Edit the provided original hand-painted coastal town image into the final companion environment for the SAME 2D exploration game: a broad rooftop terrace overlooking a small quiet bay at pink-blue dawn. Replace the plaza but preserve the same beautiful uneven hand-drawn contours, matte gouache pigment, dry-brush plaster and stone textures, gentle handmade architecture, sun-faded coral, warm eggshell, pale cyan water, sage green, and amber little windows. Horizontal 16:10 game background, 1600x1000 layout.

GAME COMPOSITION: the LOWER 60% is an expansive empty flat rooftop terrace with soft terracotta-pink rectangular clay floor tiles, clearly viewed from above at a high three-quarter angle. Keep x150..1450,y460..930 open and unbroken for walking and puzzle props to be placed later. Low weathered cream parapet walls border only the far edge around y420 and extreme left/right edges. No foreground wall along the bottom. Keep the roof central area completely empty: no lamps, mirrors, plinths, sockets, ropes, cranks, gears, tables, chairs, planters or mechanical devices. A clear way back at the far LEFT edge near x100,y820.

The UPPER 40% opens onto an airy pale sea-blue bay with very gentle water texture, distant cream-and-coral crooked town silhouettes along the horizon, a few sea-green cypress shapes, and pink peach morning clouds. On the far opposite shore at the UPPER RIGHT around x1320,y270 is one small distinct cream house with a muted turquoise door and a single glowing amber window, slightly isolated from its neighbors; it is the far destination, so readable but modest. Do NOT put any number or text on it. This little house must remain separate from the playable foreground terrace. A potted trailing plant may sit only in the extreme lower corner outside the open floor rectangle. Soft morning shadows, quiet spacious air, a feeling that the world is waking up.

Strict: no people, no player character, no animals, no UI, no arrows, no labels, no text or numbers, no logos, no frame or vignette, no big foreground buildings blocking the terrace. This is a finished playable scene background with intentionally generous clear floor, not a poster or a map.

## 声音接口与实现

`dist/src/audio.js` 导出 `createAudio()`，返回 `{start, setScene, setEnabled, event, destroy}`。无音频文件或网络请求，全部由 Web Audio 本地合成。

- `start()`：应由开始按钮的用户手势调用，才构造并恢复 AudioContext。本身不发声，返回是否可用。
- `setEnabled(boolean)`：显式开关。关闭立即归零总音量、停止所有音源和定时调度、暂停 Context；恢复时只建立一套环境声。异步恢复使用请求代次，旧失败不会覆盖新启用。
- `setScene(room/canal/wind/roof)`：切换海风低通与水声比例，约 1.8 秒淡变，不叠加旧环境。
- `event(step/interact/success/memory/finish/scene)`：不同地面脚步、轻机械操作、完成与回忆提示、送达时的小段旋律。脚步和快速互动有节流。
- `destroy()`：终止调度器、音源和 Context；可重复调用。

阁楼的风声低且闷，水渠有近处水流，风巷突出气流，屋顶打开远海与鸟鸣。背景音乐为原创稀疏五声音型，每个短句后留十几秒空白。鸟鸣为低音量的短频率滑动；没有语音或突然高音。视觉反馈必须独立成立，声音不是主线谜题的必要信息。

已完成的代码检查：语法通过；无 Web Audio 时静默降级；创建惰性且 start 单独静音；四场景和全部事件；场景切换不叠声；脚步节流；关闭清理定时器；旧 resume 失败不会覆盖新成功；destroy 幂等。以上为 API/可控异步测试，不冒充实机听感验收。

## 下一轮集成建议

优先补一张四方向、四步态的透明角色表，让始终位于注意中心的玩家形象与手绘背景一致。固定脚底锚点与统一比例比一次生成大量机关素材更重要。机关的旋转、水流和路径仍应由程序驱动，不用静态画把因果反馈封死。

上述建议在用户纠偏后已撤回：角色精灵不能补救静态场景缺乏共同空间结构的问题。

## 架构反省与替代研究（未选型，未实施）

代码层面的根因是：当前渲染先铺满整幅背景，再独立绘制交互物；建筑图像、可走区域和碰撞没有共同的几何来源，固定全景坐标又让探索被压缩为在同一张画上走动。新增精美贴图不会自动产生可绕行建筑、前后遮挡、路径高低和变化的通路。

可组合 2D 的候选方案：地形层、实体层和前景层组成连续地图；每个实体的同一 footprint 派生碰撞和遮挡；相机随玩家移动；机关修改水路或通路数据，渲染读同一数据。Phaser 的 [TilemapLayer](https://docs.phaser.io/api-documentation/class/tilemaps-tilemaplayer) 和 [相机系统](https://docs.phaser.io/phaser/concepts/cameras) 提供对应构件，但换库本身不能保证世界设计成立。

手绘化 3D 的候选方案：地块、墙、屋顶、桥和机关均为可组合的真实几何；[正交相机](https://raw.githubusercontent.com/mrdoob/three.js/dev/src/cameras/OrthographicCamera.js) 保持插画式尺度，[Toon 材质](https://raw.githubusercontent.com/mrdoob/three.js/dev/src/materials/MeshToonMaterial.js) 可自定义明暗色阶。渲染、碰撞和交互必须共用实体变换，不能把完整背景换成一张 3D 平面就宣称升级。Three.js 是渲染库，碰撞与游戏规则仍需自己接到实体数据；toon 着色也不自动等于绘画风格。

以上是依据官方文档与现代码提出的技术判断，不是视频内容结论，也没有进行新方案的运行验证。下次最小证据应是一个连续片段：沿墙绕过遮挡、走上桥、靠近操作闸门、水流带动船并改变可走通路。先验证这个片段，再扩充场景与美术。
