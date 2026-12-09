# 夜航 V2：实体小镇契约

本文件取代旧CONTRACT的场景/接口约定。用户否定整张生成背景叠贴图；先看四案例后重构。三小时截止仍2026-12-02 04:03（UTC20:03）。旧原型已备份 prototypes/scene-card-v1，不能当新版验收证据。

## 选择与边界

- Three.js 0.187.0，WebGL，正交跟随镜头。全部游戏空间由实际几何搭建，不加载原来的四张背景。
- 小型自由探索/生活游戏：采集→修桥改变地图；钓鱼→交换材料；播种浇水→生长；把三封信送到镇上不同的人。主线可按自己顺序处理，交付后继续生活。
- Alariko参考仅为暖褪色墙/歪屋顶/海蓝/粉天/手绘明暗。不要像素化整画面，不要摄影/PBR塑料，不复制参考游戏资产。
- 第一验收：从邮局出来，绕房子，捡三块木料，修桥，看新桥面成为真实可走通路，走到对岸。过程中地图/碰撞/渲染使用相同数据。

## 坐标与地图

世界x/z地平面，y竖直，单位约米。玩家半径0.32，站立高1.55，行走3.5/s，Shift跑5.5/s。相机从(0,24,30)看向角色前方，视野高24左右，后续可旋转Q/R或拖拽，E交互。

主岛多边形：[-36,-22],[-20,-32],[9,-32],[27,-24],[31,-8],[28,12],[12,26],[-15,30],[-35,16],[-41,0]。主地面y=0，海面y=-0.7，岛缘到海面为实际矮崖。东岛椭圆中心(46,-10)，半径(8,9)。桥中心线(28,-10)→(39,-10)，宽3；未修桥水面不能走，修完才可跨，桥面与两岸都y0.08。

区域：邮局南中(-6,7)，广场(4,6)，港口(-18,17)，林地(-22,-16)，花园(9,-17)，山坡风车(17,-22)，东岛灯塔(46,-12)。不能仅用大块空地，每处有与目的对应的道路、设施、树群、岸线和生活痕迹。

## 文件归属

- story_engine：dist/src/world-v2.js、dist/src/engine-v2.js、tests/world-v2.test.mjs。旧tests保留历史，不改。
- art_audio：dist/src/models.js、dist/src/materials.js、现audio.js、docs/ART-V2.md。模型实际几何，入口下述。
- root：dist/src/scene.js、dist/src/game.js、dist/index.html、dist/style.css、集成/服务器/文档。
- websites制作人：docs/PRODUCER.md、docs/REVIEWS.md、tools/skills/game-producer/*，独立审查，不改工程。

## 世界数据 API

`world-v2.js` export `WORLD`, `ENTITIES`, `LAND`, `ISLAND`, `BRIDGE`, `PATHS`, `isWalkable(x,z,state)`, `groundHeight(x,z,state)`, `getEntity(id)`。
- `LAND` 为上述二维点数组；`ISLAND={x:46,z:-10,rx:8,rz:9}`；`BRIDGE={x:33.5,z:-10,w:11,d:3,cost:3}`。
- `PATHS` 为 `{points:[[x,z],...],width}` 数组，同一份数据画道路。
- `ENTITIES` 是 `{id,type,x,z,rotation?,w?,d?,h?,color?,label?,radius?,collision?,...}` 的数组。每个可交互实体有radius，一般1.6；碰撞从实体尺寸/footprint派生。树实体圆半径0.4，房屋矩形/墙段，石头圆。
- 房屋postoffice放(-6,7)，w7,d6,h4.3，front向+z；**可进入**，碰撞用四侧墙，南墙留门洞宽1.8，内部可走。ENTITIES含CRT桌`computer`(-6,5.3)，`mailbag`(-4.5,5.5)。其他房屋可先不可进入，但必须能绕行。
- 其他房屋：`bakerHouse`(6,4) w5d5，`fisherHut`(-21,14) w5d4，`gardenShed`(14,-16) w4d4，`lighthouse`(46,-14) 圆半径2高9。
- 可交互：`bridge`(27,-10)；`well`(2,1)；`workbench`(-10,11)；`fishSpot`(-17,22)；`gardener`(8,-16)；`fisher`(-17,16)；`keeper`(44,-8)；`computer`、`mailbag`；4块花圃`plot0..3`中心(5,-20),(7,-20),(9,-20),(11,-20)。NPC独立人物。
- 采集木料至少8个可达点，主岛不同路线布置；贝壳/种子若做由实体标类型。位置渲染/碰撞/交互统一，无屏幕热点硬编码。

## 引擎 API（纯JS，禁止DOM/Three）

`createGameV2(saved=null)` -> serializable state:
```
{version:2, time:0, dayTime:.18, started:false, paused:false,
 player:{x:-4.5,z:13,angle:0,moving:false},
 inventory:{wood:0,fish:0,seeds:3,flowers:0,shells:0},
 mail:{taken:false,delivered:[]}, bridge:{built:false,boards:0},
 gathered:{}, plots:{plot0:{stage:'empty',growth:0,watered:false},...},
 fishing:{active:false,phase:'idle',timer:0,cue:0,result:''},
 dialogue:null, toast:'',toastUntil:0, events:[],path:[],target:null,
 visited:[],stats:{steps:0,fishCaught:0}, finished:false}
```
`stepV2(state,dt,input={x:0,z:0,run:false})` normalized movement/world simulation, fixed logic limit; pointerpathwhennoinput. `moveToV2(state,x,z,entityId=null)` collision-safe A* or graph navigation; correctentityidwalkapproachtheninteract; input cancels.
`nearestV2(state)` -> entitywithdynamiclabel ornull.
`interactV2(state,id=null)` distancechecks, actions return `{ok,message}`. `objectiveV2(state)` shorthint. `serializeV2(state)` JSON. `actionV2(state,action)` contextualdialogue actions/seed etc ifneeded, distancevalidate.
Events type step/interact/collect/build/fish/success/scene/finish. game drains.

## 规则与意义

- 邮局真实建模，有能走近的CRT与书桌。拿邮包获得三封信，实际可送NPC。信中文字少，一封对应一段生活。
- 主岛一开始可自由走，不按谜题完成锁区域。
- 木料捡后实体消失并进入背包；修桥可每次放一块木板，最多3块，最后通路开启。重复操作不复制资源，桥实体负责walkability。
- 钓鱼：靠近鱼点E抛竿，等待浮漂下沉的可见提示，再E收线；过早/过晚都可重试、不惩罚。成功fish+1。NPC渔夫可用1fish换2wood或种子（可选对话动作），帮助玩家选择不同获取途径。
- 园艺：空plot E播种消耗seed；再次E浇水（先井取水可在state加wateringCan=true，初始false）；25秒生长，可收flower+1并清empty。stage明确影响模型（穴/芽/叶/花），不靠弹文字。
- 邮件：渔夫只需拿包后接近即可投递，给种子；园丁接受花作为见面礼后可投递（把flower带来，否则短提示），送后额外plots变化；灯塔守望者需跨修好的桥到达后投递，灯塔亮起。3封完成后提示回邮局，电脑收到回信；电脑交互finished=true且继续自由游玩。
- NPC交互可返回短dialogue={speaker,text,choices:[{id,label}]}，主体动作E优先送信/按阶段推进，不用大任务面板。
- 存档validate，坏数据回安全可达位置，路径/暂时输入不恢复。离开游戏时自动保存，不强加生存惩罚。

## 模型 API（import * as THREE from '../vendor/three.module.js'）

`materials.js`: export `createMaterials()` -> palette/material factory or usemodelsinternal；root无需知道内部。
`models.js`: export `createEntityModel(entity, materials?)` -> THREE.Group；group.userData.entityId=id；footprint由entity决定，底面y0；必须使用同一x/z尺寸，**模型本身local坐标，不设置worldposition**。root把group.position.set(entity.x,0,entity.z)。模型可以userData保存动画部件引用，如roof、arms、legs、cloth、wheel、lamp。
export `createPlayerModel()` -> Group，脚底localy0，高1.55，提供userData.legs/arms/head/bag用于步态。
export `updateEntityModel(group,entity,state,t,dt)` -> sync桥木板/植物/收集物/NPC等。
房屋可用各部件组装并偏斜轮廓，真实坡屋顶；树木为有体积的簇团和枝干；邮局内部真实桌电脑/搁板/暖灯，屋顶/前墙可单独隐藏（userData.roof/frontWall），让进入房间可见。

Root负责ground海岸/道路/水面/照明/阴影/相机/玩家移动动画/选择高亮。artagent负责房子树灯家具人桥等model。沟通新增entitytype，先用占位mesh跑通再完善。
