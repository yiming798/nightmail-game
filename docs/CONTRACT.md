# 夜航 · 接口与制作约定

目标：三小时持续迭代的可玩手绘探索游戏。保留旧项目。游戏空间2D，背景斜俯视；不限定3D。根代理负责渲染、交互界面与集成，story_engine负责纯逻辑与测试，art_audio负责图像与声音，websites担任制作人独立审查。

## 文件与坐标
- 根代理拥有 dist/index.html / dist/style.css / dist/src/main.js / dist/src/render.js / server.mjs / package.json。
- story_engine 拥有 dist/src/engine.js / dist/src/world.js / tests/*。
- art_audio 拥有 dist/assets/* / dist/src/audio.js / docs/ART.md。
- 制作人拥有 docs/PRODUCER.md / docs/REVIEWS.md。
- 场景固有尺寸1600×1000。角色脚底是世界坐标，所有画面以相同坐标缩放。场景ID room, canal, wind, roof。
- 艺术背景尽量让可行走区域x=150..1450,y=460..930保持开阔，不画人物，不画文字，不画需互动的机关；机关由渲染层绘制。

## 引擎公开API（纯JS，无DOM）
`export const SCENES` from world.js
场景属性 `{id,title,subtitle,spawn:{x,y},bounds:{x,y,w,h},obstacles:[{x,y,w,h}],objects:[{id,x,y,label,radius:100,kind}],exits:[]}`

`createGame(saved=null)` -> 可JSON序列化state，至少：
```
{version:1, scene:'room', player:{x,y,facing:1,moving:false}, time:0,
 started:false, paused:false, letter:'desk',
 canal:{gates:[0,0],loaded:false,progress:0,done:false,bloom:false},
 wind:{vanes:[0,0],progress:0,done:false},
 roof:{lamp:'stand',socket:-1,mirror:0,lit:false,progress:0,done:false},
 visited:['room'], memories:[], message:'', messageUntil:0, finished:false,
 path:[], target:null, events:[]}
```
`step(state,dt,input={x:0,y:0})` mutates state; dt seconds capped0.05, input normalized WASD; pathfollowing when noinput.
`walkTo(state,x,y)` sets collision-safe path / destination.
`nearestObject(state)` -> sceneobject or null based proximity and enabled, includes effective label.
`interact(state,id?)` -> mutates state, defaultnearest. Distance checked; transitions/exits countobjects. Events serializable e.g. `{type:'interact'|'success'|'scene'|'step',...}` push and main drains.
`objective(state)` -> very short Chinese optional gentlehint text.
`serialize(state)` -> JSON string persistent. Validate loaded data defensively; reset transient controls.

## 机关与主循环
Room: spawn(790,800). computer(760,390), letter(850,450), door(1390,550), window(260,400). 拿信，再推门去canal。电脑能观察但不要popup壁文。
Canal: spawn(220,810). boat(330,650), gate0(580,690), gate1(1000,680), exit(1430,600), back(100,820). 放信船；gates各3档，正确[1,2]，水流/花圃/船进度可见；连续正确6秒船到达，canal.done，信letter='basket'，exit开放进入wind。
Wind: spawn(200,810). vane0(560,700), vane1(980,660), basket(1220,440), exit(1410,540), back(100,820). 两架风帆3档正确[2,1]，船送来的信自动在风信台；正确6秒到达上层，梯子落下，exit去roof。玩家能从地面理解风向。
Roof: spawn(230,810). lamp(350,720), socket0(600,760), socket1(800,590), socket2(1000,790), mirror(1070,500), crank(1260,610), back(100,820). 拿灯/放座，可重复拿走。正确socket1和mirror2让lit=true（beam可见）；然后互动crank夹上信、开始摇柄，多次互动或持续自动推进至寄达；结尾至少8秒信过海，可继续漫游回看三个场景。

Three optional memories not main gates: water flowers, wind chime, room window; each gives one short evocative line, recorded in memories, quiet collectible no checklist pressure.

Main controls: keyboard WASD/arrow continuous, E/Space interact; click ground towalk; click object causeswalk+pendinginteract onlywhenarrived; touch sameplusoptionaljoystick. Need local save, pause, sound toggle, help, reset confirm UI.
