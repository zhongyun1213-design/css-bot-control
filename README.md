<div align="center">

# CSS · 按 E 接管 BOT

**死亡观战时，按 E 接管你正在观战的己方存活 BOT，打完当前回合。**

![Version](https://img.shields.io/badge/version-1.0.3-527e61)
![Game](https://img.shields.io/badge/game-CS%3ASource-384a5c)
![Engine](https://img.shields.io/badge/SourceMod-1.12-4f9d69)

</div>

---

给 **Counter-Strike: Source** 的 SourceMod 插件。死亡观战自己队的存活 BOT 时按 **E**，你会立刻以 BOT 的位置、朝向、血量、护甲、装备和弹药回到场上；这一回合接下来由你来打，战绩（击杀/死亡）和击杀奖励都算到你头上。BOT 不会被踢走，也不抢它的 K/D 和钱，回合结束后它照常回来当 BOT。

> **1.0.1 修复**：接管后主武器/手枪的**备弹（reserve ammo）不再清零**。原因是 `EquipPlayerWeapon` 会把玩家的 `m_iAmmo` 清零；现在把快照的弹药表放到装备手持武器**之后**再写回。实测（真实 E 键接管）：带 USP 的 BOT → 弹夹 12 / 备弹 100；带 AK-47+USP 的 BOT → AK 30/90、USP 12/100，弹夹与备弹全部保留。详见 [VALIDATION.md](VALIDATION.md)。

> **1.0.2 修复**：队里只剩一个存活 BOT 时按 E 接管，**不会再在接管瞬间把这一分判给对面**。原因是原来先把被接管的 BOT 自杀出局、再复活真人；当它是全队最后一个活人时，这一瞬间队伍 0 存活，引擎立刻判“全歼”输掉回合。现在改为**先复活真人、再让 BOT 出局**。实测：CT 只剩 BOT `Mark` 一人存活（真人已死）时按 E 接管 → 回合继续、没有 `round_end`/没人得分；之后真人正常阵亡时才按正常规则结束回合。详见 [VALIDATION.md](VALIDATION.md)。

> **1.0.3 改动**：**去掉了「每回合只能接管一次」的限制**。只要己方还有存活的 BOT、你又处于死亡观战状态，就可以再次按 E 接管（仍受 `sm_botcontrol_cooldown` 默认 5 秒冷却约束）。同一回合内实测连续接管 Gary → Irving → Matt 三个 BOT 都成功；再次接管时会先把上一个被接管的 BOT 归还成普通 BOT（它本回合仍是阵亡状态），回合结束 / 下一回合照常恢复。详见 [VALIDATION.md](VALIDATION.md)。

## 怎么玩

1. 你死了，正在观战（死亡视角）某个**自己队的存活 BOT**。
2. 按 **E**（`IN_USE`，就是游戏里开门/拆弹那个键）。
3. 你以这个 BOT 的状态复活并接管战局；聊天区会提示 `[BOT接管] 已接管 BOT xxx（血量 100）`。
4. **同一回合可以反复接管**：你控制的角色阵亡后，只要己方还有存活的 BOT，观战它再按 E 就能再次接管；上一个被接管的 BOT 会被归还（它本回合仍是阵亡状态）。仍受 5 秒冷却限制（`sm_botcontrol_cooldown`）。
5. 没有"主动退出接管"的按键。被控角色死了就正常回观战、等下一回合。

## 规则一览

- **只对你正在观战的那个 BOT 生效**：判定目标是游戏的观战目标 `m_hObserverTarget`，不是最近距离/准星。
- **只认可自己队、存活、假的客户端（BOT）**；目标不是 BOT、是敌方 BOT、已阵亡、或正被接管，都会在聊天区提示原因，不做任何动作。
- **同回合可反复接管**：阵亡观战时只要己方还有存活 BOT 就能再按 E；不再有「本回合已用过」的拒绝。两次触发之间仍有冷却（默认 5 秒）。
- **冷却**：`sm_botcontrol_cooldown`（默认 5 秒）防止连按。
- **接管时复制**：位置、朝向、速度、血量、护甲、头盔、拆弹器、全部武器、弹匣与备弹、当前手持武器。
- **玩家自己的钱不动**（不会因为接管而扣/加钱）。
- **战绩**：接管期间打出的击杀/死亡算到**玩家**头上；击杀奖励给玩家；**BOT 原有 K/D 原样保留、不转移**。
- **经济**：BOT 的钱保持原样，并且回合结束照常拿到它那一份回合奖励。
- **BOT 不踢走、不进旁观**：它留在服务器同一个队伍里，只是暂时移出本回合（不挡路、不参战）；它的 K/D 在接管瞬间被立即写回原值，回合结束时再校准一次。下回合它照常重生当 BOT，队伍、K/D、钱都是自己的。
- 总开关 `sm_botcontrol_enabled`（默认 1，设 0 关闭）；默认所有玩家可用，不需要权限、没有菜单。
- 聊天提示中文为主，翻译文件附英文。

## 安装

1. 拷贝 `plugins/css_bot_control.smx` 到：
   `<cstrike>/addons/sourcemod/plugins/css_bot_control.smx`
2. 拷贝 `translations/css_bot_control.phrases.txt` 到：
   `<cstrike>/addons/sourcemod/translations/css_bot_control.phrases.txt`
3. （可选）拷贝 `configs/css_bot_control.cfg` 到：
   `<cstrike>/cfg/sourcemod/css_bot_control.cfg`
   （不拷也行，插件首次加载会自动生成）
4. 重启服务器/换图，或控制台 `sm plugins load css_bot_control`。

环境：CS:S（实测 2026-12-16 补丁，build 11345315，64 位）+ SourceMod 1.12（实测 1.12.0.7255）。用到了 SourceMod 自带的 `sdktools` 和 `cstrike` 扩展，无需额外 gamedata。

## 可用变量

| cvar | 默认 | 说明 |
| --- | --- | --- |
| `sm_botcontrol_enabled` | `1` | 总开关，`0` 关闭接管 |
| `sm_botcontrol_cooldown` | `5.0` | 同一玩家两次触发之间的最短间隔（秒，0–60） |

## 文件

| 路径 | 说明 |
| --- | --- |
| `src/css_bot_control.sp` | 插件源码（SourcePawn） |
| `plugins/css_bot_control.smx` | 编译好的插件（SourceMod 1.12 / SourcePawn 编译器 1.12.0.7255） |
| `translations/css_bot_control.phrases.txt` | 中文 + 英文短语 |
| `configs/css_bot_control.cfg` | 示例配置 |
| `VALIDATION.md` | 实机测试记录（环境、步骤、日志、结论） |
| `evidence/` | 实机测试截图 |

## 实测结论（摘要）

在 CS:S 本地 listen 服务器（`de_dust2`，1 名真人 + 6 个 BOT）上用真实 E 键（模拟键盘输入，经过 `OnPlayerRunCmd` 的 `IN_USE` 上升沿）跑通了：

接管触发、只认观战目标、位置/血量/护甲/头盔/拆弹器/武器复制、玩家金钱不变、击杀归玩家并拿到击杀奖励、**同回合反复接管（1.0.3：Gary → Irving → Matt 三次）**、`sm_botcontrol_enabled` 开关、回合结束 BOT 恢复原队原 K/D 并照常拿到回合奖励（实测 4050 → 7300，胜场 +3250；7300 → 8800，败场 +1500）、下回合 BOT 正常重生、以及**重启游戏后用最终构建重测通过**。

完整记录见 [VALIDATION.md](VALIDATION.md)。

### 实现说明与限制

- CS:S 没有 CS:GO/CS2 那种引擎级"附身"接口。本插件的做法是：**把 BOT 的当回合状态快照后复制给玩家**（用 `CS_RespawnPlayer` 复活玩家再回填状态），并把 BOT 暂时移出本回合。
- CS:S 里 `CS_SwitchTeam(bot, CS_TEAM_SPECTATOR)` 会被引擎拒绝（实测日志 `CCSPlayer::SwitchTeam: 1 invalid team index`），所以"让 BOT 下场"用的是：临时判定该 BOT 出局 + 立刻把它的 K/D 写回接管前的值，回合结束/开始时再校准。副作用是接管瞬间服务器控制台（以及可能的击杀提示）会闪过该 BOT 阵亡/自杀的记录；记分板上的 K/D 不变。
- 引擎默认 `mp_forcecamera 1` 时死亡玩家只能观战队友，所以实战里很难把观战目标设到敌方 BOT；"敌方 BOT / 不是 BOT / 已阵亡 / 被占用"这些拒绝分支是防御性代码，本次实测没有在游戏里触发到（引擎会把非法观战目标自动纠正回己方存活 BOT）。
- 只实测了单真人环境；多真人同时接管/断开恢复、插件中途重载等路径没有实测。

## English (short)

**CSS Bot Control** — a SourceMod plugin for Counter-Strike: Source.

While dead and spectating a **living BOT on your own team**, press **E** (`IN_USE`) to take control of it for the rest of the round:

- You respawn with the BOT's position, view angles, health, armor (helmet/defuser), weapons and ammo. Your money is untouched.
- Kills and deaths you get while controlling count for **you** (and you get the kill rewards). The BOT's own K/D is preserved and not transferred.
- The BOT keeps its money and still receives its normal round reward.
- **Repeatable in the same round** (1.0.3): once your controlled character dies, you can spectate another living friendly BOT and press **E** again. The previously controlled BOT is handed back first (it is already dead for this round). The 5-second cooldown still applies.
- The BOT is **not kicked**: it stays on the server and on its team, is taken out of the current round temporarily (its K/D is written back immediately), and returns as a normal BOT next round.
- Only the BOT you are actually spectating (`m_hObserverTarget`) counts — not the nearest one or the crosshair target.
- ConVars: `sm_botcontrol_enabled` (default `1`), `sm_botcontrol_cooldown` (default `5.0`). No permissions or menus needed.
- Chat messages are provided in Chinese and English (`translations/css_bot_control.phrases.txt`).

Tested on CS:S (2026-12-16 patch, build 11345315, 64-bit) + SourceMod 1.12.0.7255, local listen server on `de_dust2`, 1 human + 6 bots. Details and logs: [VALIDATION.md](VALIDATION.md).

Note: CS:S has no native "possess a bot" API. The plugin copies the BOT's round state onto your respawned player and takes the BOT out of the round temporarily; because `CS_SwitchTeam(bot, CS_TEAM_SPECTATOR)` is rejected by the engine, the BOT is taken out via a temporary death whose K/D is immediately restored and re-applied at round end/start. A death/suicide line for the BOT may briefly appear in the server console at the moment of takeover.

## License

[MIT](LICENSE)
