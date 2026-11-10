# E2 单位状态机与动画绑定规范（v0.1 草案，2026-11-09）
> 定位：E1 回答了"命中怎么算"，本文回答"单位这辈子怎么活"——状态全集、迁移规则、每状态做什么、动画怎么绑。工单3/4/5 的施工图主体。

## 0. 三条设计立场（先亮观点，可推翻）
1. **一台状态机走天下**：玩家/敌人/木桩同一台机（§1-9 兑现），差异只在数据与输入源（§1-12）
2. **逻辑为主、动画跟随**：帧数据计时器驱动状态迁移，动画只是"跟着演"。**不用 Godot 的 AnimationNodeStateMachine 驱动战斗**——判定挂在动画上=手感不可调；我们把动画做成纯表现层，M0 换占位动画、M1 换骨骼动捕，状态机一行不改
3. **受击分两层**：轻受击(HITLIGHT)是**叠加表现**（不夺权，连招照打）；只有破韧(STAGGER)/扑倒(KNOCKDOWN)才真打断状态——"挨打没被打断节奏"就是武侠手感本身

## 1. 状态全集（9 态 + 子阶段）
| 状态 | 含义 | 时长 | 可中断性 |
|---|---|---|---|
| IDLE | 待机 | 任意 | 任何输入 |
| MOVE | 地面移动(寻路或直控) | 任意 | 任何输入 |
| ATTACK | 招式执行，内含子阶段 startup→active→recovery | 按 moves.frames | 见开放题Q1/Q2 |
| MOBILITY | 轻功飞行，内含 startup→flight→(qte窗口)→land | 按 frames | flight 被命中走 E1 三型保护分支 |
| HITLIGHT | 未破韧受击 | 0.1~0.15s | **不夺权**，叠加在 ATTACK/MOVE 上播受击表现 |
| STAGGER | 破韧硬直 | stagger_duration | 不可中断（这就是惩罚） |
| KNOCKDOWN | 扑倒 | ~0.5s+起身 | 不可中断；击落(轻功被打下来)进此态 |
| DEAD | 死亡 | 终态 | 死亡演出+掉落触发 |
| INTERACT | 交互(E) | 短 | M0 打桩留位，M1 实装 |

**输入缓冲**：STAGGER/KNOCKDOWN 结束前 0.2s 内的输入入队，一解禁立刻执行——"晕完还能立刻滚"和"出晕还要等按"是两种游戏，此参数进 D 组手感调。

## 2. 迁移表（触发/守卫/动作，摘要版）
```
任意(非终态) --[move/act输入]--> 对应状态          守卫: 冷却/内力够/hitbox条件
MOVE --[act(id)]--> ATTACK.startup                守卫: 该招可用; 进state即锁朝向(开放题)
ATTACK.startup --[计时=frames.startup]--> active  动作: 开hitbox, 清hit_set
ATTACK.active --[计时]--> recovery                动作: 关hitbox
ATTACK.recovery --[计时]--> IDLE
ATTACK.recovery --[act(id')且id'∈cancels_into]--> MOBILITY/ATTACK  (取消窗, 数据白名单)
MOVE --[act(id)]--> MOBILITY.startup
MOBILITY.flight --[命中且保护=vulnerable]--> KNOCKDOWN(击落)        (E1§3)
MOBILITY.flight --[命中且保护=qte]--> QTE子窗: respond成功→继续flight; 超时/失败→KNOCKDOWN
任意(非DEAD) --[HitResolver: 破韧]--> STAGGER     动作: 中断当前态, 削韧回满重新计时
任意(非硬直/击落中) --[HitResolver: 未破韧]--> +HITLIGHT(叠加)
STAGGER/KNOCKDOWN --[计时]--> IDLE                动作: 消费输入缓冲
任意 --[HP=0]--> DEAD
```
注：每行迁移的"动作"列就是工单4 状态机代码的行结构——照表写码，不即兴。

## 3. 状态→动画绑定（资源槽）
| 状态/事件 | 动画槽命名 | M0 占位做法（程序化，半天量） | M1 真做法 |
|---|---|---|---|
| IDLE | anim.idle | 呼吸缩放 | 动捕 idle |
| MOVE | anim.move.{walk,run} | 前后倾+滑步 | 速度混合树(Biped walk/run blend) |
| ATTACK | anim.attack.{move_id}.{段序号} | 扑身+武器白闪 | 每招骨骼动画, 帧数必须≈frames数据(校验器查) |
| MOBILITY | anim.mobility.{move_id} | 残影直线拉伸 | 动捕+轨迹曲线拟合 |
| HITLIGHT | anim.hit.{方向8选} | 受击点反冲抖动 | 按 hitpoint 夹角选 8 向受击 |
| STAGGER/KNOCKDOWN | anim.stagger / anim.down.getup | 晃动/倒地方块 | 骨骼动画 |
- 绑定表=数据文件 `anim_map.json`（状态→资源路径），换皮不改码（扩展规约§6）
- **帧数一致性校验**：动画时长 vs frames 数据不匹配时启动告警——M1 后动画是真资源，这条防"动画播完判定还在跑"的错位

## 4. 与 E1 组件的接口（职责切割）
- InputBus →状态机：`act/move/respond` 三类事件=迁移触发源
- MoveRunner = ATTACK/MOBILITY 的**执行器**（计时、开关盒、hit_set），状态机的"逻辑半边"
- HitResolver 判定结果 → 状态机**迁移事件**（hitlight/stagger/knockdown/fall）
- ReactionDirector = 动画选择(§3 表) + 击退速度施加
- **状态机自身不含任何战斗知识**——它只认事件和计时器，规则全在 E1

## 5. 开放题（附倾向，待主人判）
| # | 问题 | 我的倾向 |
|---|---|---|
| Q1 | startup(前摇)中被打破韧，这口内力/CD 退不退？ | 不退（出招即花，被破是代价）——但**震散内力(E1e)让代价可见** |
| Q2 | recovery 只能用 cancels_into 白名单取消？ | 是，数据说了算，不开"任意取消"后门 |
| Q3 | startup 期间可否转向？ | 不可（锁进入时朝向）——前摇可骗、可绕后，才有读招博弈；M0 实测手感 |
| Q4 | STAGGER 中继续挨打，削韧还累加吗（延长硬直）？ | 累加——"惩罚窗口里被继续惩罚"是高手 punish 的资本，但要设硬直上限(进D组数值) |
| Q5 | MOVE 要不要拆 walk/run 两态？ | 不拆，单 MOVE+速度参数；run 是数值/轻功的事，状态机不膨胀 |

## 6. 工单影响
- 工单3(状态机+判定盒)、工单4(手感五件套)：以 **E1+E2 两文为施工图**，E2 定案即可开工写码
- 工单5(轻功最小集)：另需 E3《轻功轨迹与拦截结算》补飞行曲线细节（E2 已定框架，E3 只剩曲线数学与env_rules，草案我接着写）
- 动画相关：M0 只花半天做程序化占位，**骨骼动画接入在 M1**——状态机/API 从第一天就按真动画设计，到时候只换资源不换逻辑

## 7. 主人判定增补（2026-11-10，本节效力高于前文）
- Q1 ⏸待确认（E1e解释后一起）：前摇被破，投入内力**不退**（LoL事实：被打断不退蓝；配合处决惩罚闭环，commitment完整）——我的推荐，待主人点头
- Q2 ✅定案：取消白名单存在，但**按招式分类(tag)定义**，禁止逐招手配。分类草案：攻击类[挥/刺/重劈/掌] 身法类[突进/闪避/虚招] 特殊类[护体/运功]；取消矩阵（分类×阶段→目标分类）随E3出，交主人过目。主人新增"前摇可取消"=虚招系统候选，入矩阵
- Q3 ✅定案：前摇锁向；0.1s内±30°微修正进D组实测
- Q4 ✅定案（11-10 15:00 更新，去处决版）：硬直中削韧**不累加**；破韧窗口=受伤提升+出血视觉；窗口超时→削韧回满；处决暂缓（见E1 §8）
- Q5 ✅定案：不拆状态；MOVE 动画=walk/run 两段clip按速度参数混合+步幅防打滑(速度↑clip自动缩短)；速度为可被装备影响的属性，动画自动跟随
- STAGGER 状态定名"破韧窗(STAGGER)"，行为按Q4更新版


## 8. 封版记录（2026-11-10 15:13）
Q1 不退✅定稿；Q4 按 15:00 简化版（无处决，受伤提升+出血+超时回满）；**E2 转 v1.0 定稿。**