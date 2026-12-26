# 实测记录 — css-bot-control 1.0.0 / 1.0.1 / 1.0.2 / 1.0.3

## 1.0.3（2026-12-26 17:13–17:16）去除「每回合只能接管一次」

改动：删掉 `g_bUsedThisRound` 检查和 `BotControl_Used` 拒绝；`TakeOver` 开头若该玩家还挂着一个之前被接管（parked）的 BOT，先 `RestoreBot(previous)` 把它归还成普通 BOT（它本回合已阵亡）；再照 1.0.2 的顺序（保存新 BOT 数据 → 快照 → 先 `CS_RespawnPlayer(human)` 再 `ForcePlayerSuicide(new bot)` → ApplySnapshot）。冷却 `sm_botcontrol_cooldown`（默认 5s）保留。

构建：`css_bot_control.smx` v1.0.3，SHA-256 `277650CAA5762C80330322E0C6A7A0F7B4E3D6CD7374E2B0EF8801CBE2EEC34A`（9,335 B；`spcomp64.exe` 0 error）。已同步到游戏 `plugins/`，翻译 `css_bot_control.phrases.txt` 去掉了 `BotControl_Used`。测试用临时 probe（`sm_bcr_dump` / `sm_bcr_kill` / `sm_bcr_obs`，源码 `build/css_bot_control_repeat/bc_repeat_probe.sp`）测完已从游戏 `plugins/` 移除，未随仓库发布。

环境：CS:S（Source 引擎 build 13485315 显示在加载界面；64 位）+ SourceMod 1.12.0.7255，本地 listen，de_dust2，真人在 CT（2WOO9，#1）；`sv_cheats 1; bot_stop 1; bot_dont_shoot 1; mp_freezetime 1; mp_roundtime 5; mp_autoteambalance 0; mp_limitteams 0; mp_restartgame 1`。初始 T= Nate(2)、Dave(3)；CT BOT = Gary(4)、Irving(5)、Matt(6)（`bot_add_ct` 两次加出来后）。触发方式仍是**真实 E 键**（关掉控制台后用 keybd_event VK 0x45 按下抬起，走 `OnPlayerRunCmd` 的 `IN_USE` 上升沿）；观战目标用 probe 设 `m_iObserverMode=4`、`m_hObserverTarget`。

实测（同一回合 17:13:41 ROUND_START → 17:15:52 round_end，期间无 `round_end`）：

1. **17:14:13 第一次接管**（先 `sm_bcr_kill 1` 杀真人、`sm_bcr_obs 1 4` 观战 Gary）：
   - 日志 `TAKEOVER human=2WOO9(1) bot=Gary(4) team=3 health=100 armor=0 money=800 weapons=2`；控制台 `Gary suicided.`、`[Bot Control] You took over BOT Gary (health 100)`。
   - dump：`client=1 name=2WOO9 fake=0 team=3 alive=1 hp=100 frags=-1 obs=4 mode=0 pos=160,2144,-126`（= Gary 原位置）；`client=4 name=Gary fake=1 team=3 alive=0 hp=1`。
2. **17:15:07 第二次接管（同一回合，不同 BOT）**：再次 `sm_bcr_kill 1` → `sm_bcr_obs 1 5`（观战 Irving）→ 真实 E：
   - 日志 `RESTORE bot=Gary(4) team=3 frags=0 deaths=0 money=800`，随后 `TAKEOVER human=2WOO9(1) bot=Irving(5) team=3 health=100 armor=0 money=800 weapons=2`；`Irving suicided.`、`[Bot Control] You took over BOT Irving (health 100)`。
   - dump：`client=1 ... alive=1 hp=100 obs=5 ... pos=256,2304,-126`（= Irving 原位置）；`client=5 name=Irving alive=0 hp=1`；`client=4 name=Gary ... alive=0 hp=1`。**没有 `DENY ... BotControl_Used`。**
3. **17:15:32 第三次接管（同一回合）**：`sm_bcr_kill 1` → `sm_bcr_obs 1 6`（观战 Matt）→ 真实 E：
   - 日志 `RESTORE bot=Irving(5) ...` + `TAKEOVER human=2WOO9(1) bot=Matt(6) team=3 ...`；`Matt suicided.`、`[Bot Control] You took over BOT Matt (health 100)`。
   - dump：`client=1 ... alive=1 hp=100 obs=6 ... pos=352,2144,-126`（= Matt 原位置）；Matt(6)、Gary(4)、Irving(5) 均 alive=0。
4. **回合结束恢复 + 下一回合正常**：17:15:52（在第三次接管后用 `sm_bcr_kill 1` 杀真人，CT 无活人）`RESTORE bot=Matt(6) team=3 frags=0 deaths=0 money=800`，`Completed round 1, winner=2 reason=8`（正常全歼判负，符合 1.0.2 之后的行为）。17:15:57 `ROUND_START`，随后 dump：`client=4 Gary alive=1 hp=100 team=3`、`client=5 Irving alive=1 hp=100 team=3`、`client=6 Matt alive=1 hp=100 team=3`——先前被归还的两个 BOT 与最后被接管的 Matt 都正常重生为普通 BOT；真人 `alive=1 hp=100`。

证据文件：`build/css_bot_control_repeat/console_log.txt`（`con_logfile` 全部控制台输出：含 dump 与 TAKEOVER 消息）、`build/css_bot_control_repeat/sm_L20261226.log`（SourceMod 日志 `TAKEOVER`/`RESTORE` 行）、`build/css_bot_control_repeat/shot_08_roundstart_dump.png`（开局三 CT BOT dump）、`shot_09_after_first_takeover.png`（第一次接管后的控制台）。`evidence/14-repeat-takeover-log.txt`、`evidence/15-sm-log-20261226.txt`、`evidence/16-setup-3ct-dump.png` 为拷入发布目录的副本。

未覆盖：多真人同时操作、iPhone/其它服务器类型（仅 listen）。


## 1.0.2（2026-12-22 凌晨）只剩最后一个 BOT 时接管不再判负

现象：己方只剩一个存活 BOT 时（真人已死、其它队友全灭），按 E 接管该 BOT 后，这一分被判给对面（回合立刻结束判负）。

原因：`TakeOver` 原来是「先 `ForcePlayerSuicide(bot)` 让 BOT 出局 → 再 `CS_RespawnPlayer(human)` 复活真人」。当被接管的 BOT 是队伍最后一个存活成员时，BOT 出局后到真人复活前，队伍存活数变成 0，引擎立刻触发“全歼”回合结束并判对面得分。

修复：把顺序改成 **先 `CS_RespawnPlayer(human)` 复活真人 → 再 `ForcePlayerSuicide(bot)`**，这样 BOT 出局时队伍至少还有刚复活的真人存活，不会触发全歼判定。其它逻辑（出局后写回 BOT 的 K/D、回合结束/开始再校准、ApplySnapshot 等）不变。

实测（本地 de_dust2，1 真人 + 4 BOT，`bot_quota 4` + `fill`：CT = 真人 + 1 BOT `Mark`，T = 2 BOT）：

- 选手：先 `sm_bc_kill` 让真人自杀 → 取消出生菜单 → 观战目标设为 CT BOT `Mark(3)`（唯一存活的 CT）→ 关控制台按**真实 E 键**。
- 日志：`TAKEOVER human=2WOO9(1) bot=Mark(3) team=3 health=100 armor=0 money=800 weapons=2`，控制台 `Mark suicided.`、`[Bot Control] You took over BOT Mark (health 100)`。
- 接管后立刻 dump：真人 `2WOO9` team=3 **alive=1 hp=100**，`ammoSize=32 [8]=100`，`weapon_usp(clip=12,ammoType=8)`；BOT `Mark` alive=0。
- **等待数秒后日志里没有任何 `round_end` / `Completed round` 行**（回合继续、没人得分）；`errors_20261222.log` 只有自动更新器网络错误，与本插件无关。
- 之后用 `sm_bc_kill` 让控制中的真人阵亡：`RESTORE bot=Mark(3) team=3 frags=0 deaths=0 money=800`，随后 `Completed round 2, winner=2 reason=8` —— 这时回合结束是正常规则（全队已无活人），说明正常结束路径未被破坏。
- 1.0.1 的备弹修复沿用上一节验证；此前 1.0.0 的所有用例（位置/血量/护甲/武器、钱不变、K/D、每回合一次、开关、回合恢复与 BOT 回合奖励）逻辑未动。

测试构建：`css_bot_control.smx` 1.0.2，原版游戏 `plugins\css_bot_control.smx` 与发布产物哈希一致。

## 1.0.1（2026-12-21 深夜）备弹清零修复

现象：按 E 接管 BOT 后，手上的主武器（没有主武器时是手枪）只剩下当前弹夹子弹，备弹全部为 0。

实测复现（本地 de_dust2，真实 E 键；临时 probe 在测试后已移除）：

- 接管前（BOT `Kevin`，CT）：`ammoSize=32 [8]=100`，`weapon_usp(clip=12,ammoType=8)`（USP 弹夹 12 / 备弹 100）。
- 接管后（真人 `2WOO9`）：`ammoSize=32`（`[8]` 没有了）、`weapon_usp(clip=12,ammoType=8)`——弹夹在、备弹 0（复现）。
- 在插件里加临时日志定位：`DBG snapshot bot=4 ammoSize=32 a8=100` → `DBG afterSet human=1 a8=100` → `DBG afterEquip human=1 a8=0`。说明是 `EquipPlayerWeapon(human, activeEnt)` 把玩家的 `m_iAmmo` 清零，而原代码在装备武器之前写回弹药。
- 修复：把快照 `m_iAmmo` 的写回挪到 `EquipPlayerWeapon` + `m_hActiveWeapon` 之后。
- 修复后复测：
  - 带 USP 的 BOT（`Kevin`）→ 真人：`ammoSize=32 [8]=100`，`weapon_usp(clip=12,ammoType=8)`，active=`weapon_usp`。
  - 给 CT BOT `Wade` 发一把 AK-47（BOT 自身 `[2]=90 [8]=100`，AK clip=30、USP clip=12）→ 真人接管后：`ammoSize=32 [2]=90 [8]=100`，`weapon_knife(clip=255)`、`weapon_usp(clip=12,ammoType=8)`、`weapon_ak47(clip=30,ammoType=2)`，active=`weapon_ak47`。主武器和手枪的备弹都在。
- 另外用 probe 的 `sm_bc_setammo 8 100` 在接管后单独写入 `m_iAmmo` 能保留（3 秒后 dump 仍是 `[8]=100`），确认 `SetEntProp` 本身可用，问题只在写入时机。
- 1.0.0 原有各项（E 键触发、复制位置/血量/护甲/武器、钱不变、K/D、每回合一次、开关、回合恢复与 BOT 回合奖励）未动，沿用此前验证结果。

测试构建：`css_bot_control.smx` 1.0.1，SHA-256 `9C364FD67A056EAEFEEF9C9C3F19C29D7E248B201A8E226AB697A15A5F0A845A`，原版游戏 `plugins\css_bot_control.smx` 与发布产物哈希一致。

测试日期：2026-12-19 夜间 ~ 2026-12-20 凌晨（本地时间）。

## 环境

- 游戏：Counter-Strike: Source（Steam 原版目录 `D:\steam\steamapps\common\Counter-Strike Source`，2026-12-16 补丁，PatchVersion 11345315，64 位）
- SourceMod：1.12.0.7255（`sdktools`、`cstrike`、`sdkhooks` 扩展齐全）
- 形式：Steam 启动的本地 listen 服务器，地图 `de_dust2`，`sv_lan 1`
- 玩家：1 名真人（`2WOO9`）+ 6 个 BOT
- 操作的输入方式：
  - 服务器/测试指令：游戏内置控制台（粘贴命令 + 回车）；测试用的临时 probe 插件寄存器台命令（测完已从 `plugins/` 移除，未随仓库发布）
  - 接管触发：把游戏窗口切到前台、关闭控制台后，用 `keybd_event` 发送**真实 E 键**（VK 0x45）的按下/抬起，走的是 `OnPlayerRunCmd` 里 `IN_USE` 的上升沿检测，不是直接调用插件函数
  - 观战目标：用 probe 的台命令写 `m_hObserverTarget` 指向目标 BOT（`m_iObserverMode=4`），和正常观战状态一致
- 插件二进制：`css_bot_control.smx`（`spcomp64.exe` 1.12.0.7255 编译，0 error）
  - 最终构建 SHA-256：`E3A0C608E4A85BA5B9E77D3E4CDFB39E490ACA467036AE72C9EC746799BE4611`
  - 原版游戏 `plugins\css_bot_control.smx` 与构建产物哈希一致

## 关键实现发现（测试中验证/修正）

1. **E 键必须走 `OnPlayerRunCmd`**：`+use` 不是客户端命令，E 是 usercmd 的 `IN_USE` 位。实测用真实 E 键触发了接管，确认边沿检测可用。
2. **`CS_SwitchTeam(bot, CS_TEAM_SPECTATOR)` 被 CS:S 拒绝**：控制台报 `CCSPlayer::SwitchTeam: 1 invalid team index`，BOT 仍在场上。于是改为"临时出局"方案：`ForcePlayerSuicide(bot)` 让 BOT 离开本回合，随即把它的 `m_iFrags`/`m_iDeaths` 写回接管前快照，回合结束/开始时再写回一次；BOT 仍在同一队伍、未被踢走，下回合正常重生。
3. **SourceMod 翻译短语带参数必须有 `#format`**，否则 `{1}`、`{2}` 不会被替换（实测曾输出 `You took over BOT {1} (health {2})`）；补上 `"#format" "{1:s},{2:d}"` 后正常。
4. **短语文件有缓存**：改完 phrases 文件要 `sm_reload_translations`（或换图）才生效，重载插件不会重读文件。实机验证：reload 后提示为 `You took over BOT Dan (health 100)`。
5. **引擎会把非法的观战目标纠正回己方存活 BOT**：把目标设成敌方 BOT/自己时，引擎随即把 `m_hObserverTarget` 切回己方存活 BOT，因此拒绝类提示（敌方/非 BOT/已阵亡/占用）实际很难在游戏里触发，只作为防御性代码保留。

## 测试用例与结果

### 1. 基本接管（真实 E 键）

现场：`HUMAN 1 '2WOO9' team=3 alive=1 hp=100 armor=0 money=800 ...`；目标 BOT：`BOT 3 'Dan' team=3 alive=1 hp=100 armor=0 money=800 wpn=weapon_usp pos=448,2304,-120`。

用 probe 让真人自杀（`2WOO9 suicided.`）、把观战目标设为 3 号 BOT、关控制台、按真实 E、再开控制台 dump：

- 插件日志：`[css_bot_control.smx] TAKEOVER human=2WOO9(1) bot=Dan(3) team=3 health=100 armor=0 money=800 weapons=2`
- 控制台：`Dan suicided.`（BOT 被移出本回合）
- 聊天提示：`[Bot Control] You took over BOT Dan (health 100)`
- 接管后 dump：
  - `HUMAN 1 '2WOO9' team=3 alive=1 hp=100 armor=0 helmet=0 defuser=0 money=800 obs_mode=0 obs_target=3 ... wpn=weapon_usp pos=448,2304,-120`
  - `BOT 3 'Dan' team=3 alive=0 hp=1 armor=0 money=800 frags=0 deaths=0 wpn=- pos=448,2304,-120`（K/D 0/0 原值保持，money 800 原值）
- 结论：触发、位置/血量/武器复制、玩家钱不动、BOT 未被踢且 K/D 未变——通过。截图：[evidence/01-takeover-after-restart.jpg](evidence/01-takeover-after-restart.jpg)（这是重启后用最终构建重测的同流程，见第 8 节）

### 2. 每回合只能接管一次

同一回合内已接管（Dan）后：用 probe 再次让真人自杀、观战目标指向 5 号 BOT（Jason）、按真实 E：

- 插件日志：`[css_bot_control.smx] DENY human=2WOO9(1) phrase=BotControl_Used`
- 聊天提示：`[Bot Control] You already took over a BOT this round; try again next round`
- dump 显示真人仍为 `alive=0 hp=1 obs_target=5`，没有发生接管
- 结论：通过。截图：[evidence/02-one-takeover-per-round.jpg](evidence/02-one-takeover-per-round.jpg)

### 3. 回合结束恢复 BOT + BOT 拿到回合奖励

接管发生的那一回合结束（`round_end`）：

- 插件日志：`[css_bot_control.smx] RESTORE bot=Dan(3) team=3 frags=0 deaths=0 money=4050`
- 下一回合 `round_start` 之后 dump：
  - `BOT 3 'Dan' team=3 alive=1 hp=100 armor=0 money=7300 frags=0 deaths=0 wpn=weapon_usp`（已被引擎正常重生）
  - 回合奖励：Dan 的钱从 4050 → 7300（+3250，CT 赢下该回合）；另一回合败场时 7300 → 8800（+1500）。BOT 和真人拿到的是同一份回合奖励，且 BOT 的钱没有被插件清掉。
- 结论：BOT 恢复原队、原 K/D、原钱、正常重生并照常获得回合奖励——通过。截图：[evidence/03-round-restore-bot-reward.jpg](evidence/03-round-restore-bot-reward.jpg)

### 4. 接管期间击杀算玩家 + 击杀奖励给玩家

接管 Dan 之后（真人当前在场、手持 USP），用 probe 的伤害命令让真人击杀敌方 BOT Dave（`SDKHooks_TakeDamage`，攻击者=真人）：

- 控制台：`2WOO9 killed Dave with usp.`
- dump 前后对比：
  - 真人：`frags -5 → -4`（+1），`money 8800 → 9100`（+300 击杀奖励）
  - 敌方 BOT 2 Dave：`deaths 0 → 1`
  - 被接管的 BOT 3 Dan 的 K/D 仍为 0/0
- 结论：击杀与奖励归玩家、BOT 的 K/D 不转移——通过。截图：[evidence/05-kill-credited-to-player.jpg](evidence/05-kill-credited-to-player.jpg)

### 5. 护甲/头盔/拆弹器/主武器复制

给目标 BOT（3 号 Dan）设置：`m_ArmorValue=100`、`m_bHasHelmet=1`、`m_bHasDefuser=1`，并 `GivePlayerItem` 发一把 `weapon_ak47`。接管前 dump：

`BOT 3 'Dan' team=3 alive=1 hp=100 armor=100 helmet=1 defuser=1 money=16000 frags=0 deaths=0 wpn=weapon_ak47 pos=448,2304,-120`

按真实 E 接管后：

- 插件日志：`TAKEOVER human=2WOO9(1) bot=Dan(3) team=3 health=100 armor=100 money=16000 weapons=3`
- dump：`HUMAN 1 '2WOO9' team=3 alive=1 hp=100 armor=100 helmet=1 defuser=1 money=16000 ... wpn=weapon_ak47 pos=448,2304,-120`
- 结论：血量、护甲、头盔、拆弹器、主武器与位置全都复制，玩家钱仍是 16000——通过。截图：[evidence/04-copied-gear-and-rifle.jpg](evidence/04-copied-gear-and-rifle.jpg)

### 6. `sm_botcontrol_enabled` 开关

- 控制台 `sm_botcontrol_enabled 0`；真人自杀、观战己方 BOT、按真实 E：没有任何 `TAKEOVER` 日志，dump 仍 `alive=0 hp=1`，没有接管发生。
- 控制台 `sm_botcontrol_enabled 1`；再按真实 E：`TAKEOVER human=2WOO9(1) bot=Jason(5) team=3 health=100 armor=0 money=12050 weapons=2`，提示 `You took over BOT Jason (health 100)`，dump 显示 `HUMAN ... alive=1 hp=100 wpn=weapon_usp pos=352,2464,-116`（= Jason 原位置），`BOT 5 'Jason' alive=0 frags=-1 deaths=1`（K/D 为它接管前的值）。
- 结论：开关有效——通过。截图：[evidence/06-toggle-disabled-enabled.jpg](evidence/06-toggle-disabled-enabled.jpg)

### 7. 其他小项

- 玩家接管后角色正常存活、可以继续跑动/击杀（第 4 节里直接对敌方 BOT 造成了击杀）。
- 玩家在接管角色死亡后（被 probe 杀死模拟）回到观战状态，本回合再按 E 只得到 `Used` 提示（第 2 节）。
- 新回合 `round_start` 会清空"本回合已用过"标记，下一回合可以再次接管（第 1→2→3 节跨回合多次接管成功）。
- 玩家接管时金钱保持不变（第 1、5、6 节均有前后对比）。

### 8. 重启游戏 + 最终构建复测（交付门槛）

把最终编译的 `css_bot_control.smx`（SHA-256 `E3A0C6…BE4611`）部署到 `D:\steam\steamapps\common\Counter-Strike Source\cstrike\addons\sourcemod\plugins\` 后，**完整退出游戏进程并重新启动**（Steam 启动，`+map de_dust2`）。重新进服：

- `sm plugins list` 中 `2 "CSS Bot Control" (1.0.0) by zhongyun1213-design` 正常加载（此前也曾看到其与其它插件一起列出）。
- 重新配 6 个 BOT（Jeff/Norm/Troy/Adrian/Mike；3 号 Norman 为 CT 己方 BOT），真人选 CT 出生。
- 真人自杀 → 观战 3 号 BOT → 关控制台 → 真实 E → 开控制台 dump：
  - `TAKEOVER human=2WOO9(1) bot=Norm(3) team=3 health=100 armor=0 money=800 weapons=2`
  - 提示 `You took over BOT Norm (health 100)`（此刻也验证了重载后 `#format` 生效）
  - dump：`HUMAN 1 '2WOO9' team=3 alive=1 hp=100 armor=0 helmet=0 defuser=0 money=800 ... wpn=weapon_usp pos=-37,2154,-125`（= Norm 原位置、原武器、原血量，money 未变）
  - `BOT 3 'Norm' team=3 alive=0 hp=1 ... frags=0 deaths=0 -`（K/D 保持）
- 结论：最终构建在全新启动的游戏里通过——通过。截图：[evidence/01-takeover-after-restart.jpg](evidence/01-takeover-after-restart.jpg)

## 未实测/未覆盖

- 多真人：两名玩家同时在场、同时接管不同 BOT、一人中途断线时的 BOT 恢复（`OnClientDisconnect` 有实现，未实测）。
- 拒绝类提示的实际触发（敌方 BOT / 非 BOT / 已被占用 / 已阵亡）：引擎会把非法观战目标自动纠正回己方存活 BOT，这次没能在游戏中构造出这些状态；相关提示文本与 `DENY` 日志分支存在但未实测。
- `sm_botcontrol_cooldown` 的具体冷却秒数：未单独构造两次有效尝试来测量。
- 完整一整局（换边/结算）里连续多回合接管：只跑了若干回合（跨 2–3 回合验证过"用过后下回合重置"）。
- 未在专用服务器（srcds，仅 listen server）上测试。
