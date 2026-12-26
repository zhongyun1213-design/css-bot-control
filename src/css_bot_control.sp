#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>
#include <cstrike>

#define PLUGIN_VERSION "1.0.3"
#define MAX_SNAPSHOT_WEAPONS 24
#define WEAPON_CLASS_LEN 48

public Plugin myinfo =
{
    name = "CSS Bot Control",
    author = "zhongyun1213-design",
    description = "Spectate a teammate BOT and press E to take control of it (repeatable while a friendly BOT is alive)",
    version = PLUGIN_VERSION,
    url = "https://github.com/zhongyun1213-design/css-bot-control"
};

ConVar g_cvEnabled;
ConVar g_cvCooldown;

bool g_bRoundOver;

// Per human player state.
bool g_bUseHeld[MAXPLAYERS + 1];
float g_fNextUse[MAXPLAYERS + 1];
int g_iControlledBot[MAXPLAYERS + 1];   // human -> bot client index

// Per bot state while it is parked off the field.
int g_iController[MAXPLAYERS + 1];      // bot -> human client index
bool g_bParked[MAXPLAYERS + 1];
int g_iSavedTeam[MAXPLAYERS + 1];
int g_iSavedFrags[MAXPLAYERS + 1];
int g_iSavedDeaths[MAXPLAYERS + 1];
int g_iSavedMoney[MAXPLAYERS + 1];

// Transient snapshot of the bot that is being taken over.
char g_sSnapWeapon[MAX_SNAPSHOT_WEAPONS][WEAPON_CLASS_LEN];
int g_iSnapClip[MAX_SNAPSHOT_WEAPONS];
int g_iSnapCount;
int g_iSnapActive;
int g_iSnapAmmo[32];
int g_iSnapAmmoSize;
int g_iSnapHealth;
int g_iSnapArmor;
bool g_bSnapHelmet;
bool g_bSnapDefuser;
float g_vecSnapOrigin[3];
float g_vecSnapAngles[3];
float g_vecSnapVelocity[3];

public void OnPluginStart()
{
    g_cvEnabled = CreateConVar("sm_botcontrol_enabled", "1", "Enable BOT takeover with E (1 = on, 0 = off)", FCVAR_NONE, true, 0.0, true, 1.0);
    g_cvCooldown = CreateConVar("sm_botcontrol_cooldown", "5.0", "Seconds before the same player can trigger a takeover again", FCVAR_NONE, true, 0.0, true, 60.0);
    LoadTranslations("css_bot_control.phrases");
    HookEvent("round_start", Event_RoundStart);
    HookEvent("round_end", Event_RoundEnd, EventHookMode_PostNoCopy);
    AutoExecConfig(true, "css_bot_control");
}

public void OnPluginEnd()
{
    for (int i = 1; i <= MaxClients; i++)
    {
        if (g_bParked[i])
        {
            RestoreBot(i);
        }
    }
}

public void OnMapStart()
{
    g_bRoundOver = false;
    ResetAll();
}

public void OnClientPutInServer(int client)
{
    g_bUseHeld[client] = false;
    g_fNextUse[client] = 0.0;
    g_iControlledBot[client] = 0;
    g_iController[client] = 0;
    g_bParked[client] = false;
}

public void OnClientDisconnect(int client)
{
    // If the human who took over a bot leaves, give the bot back.
    if (g_iControlledBot[client] > 0)
    {
        RestoreBot(g_iControlledBot[client]);
        g_iControlledBot[client] = 0;
    }
    // If a parked bot leaves, detach its controller.
    if (g_iController[client] > 0)
    {
        int human = g_iController[client];
        if (human > 0 && human <= MaxClients && g_iControlledBot[human] == client)
        {
            g_iControlledBot[human] = 0;
        }
        g_iController[client] = 0;
        g_bParked[client] = false;
    }
    g_bUseHeld[client] = false;
    g_fNextUse[client] = 0.0;
}

void ResetAll()
{
    for (int i = 0; i <= MAXPLAYERS; i++)
    {
        g_bUseHeld[i] = false;
        g_fNextUse[i] = 0.0;
        g_iControlledBot[i] = 0;
        g_iController[i] = 0;
        g_bParked[i] = false;
        g_iSavedTeam[i] = 0;
        g_iSavedFrags[i] = 0;
        g_iSavedDeaths[i] = 0;
        g_iSavedMoney[i] = 0;
    }
}

public void Event_RoundStart(Event event, const char[] name, bool dontBroadcast)
{
    g_bRoundOver = false;
    for (int i = 1; i <= MaxClients; i++)
    {
        g_bUseHeld[i] = false;
        g_fNextUse[i] = 0.0;
        if (g_bParked[i])
        {
            RestoreBot(i);
        }
    }
}

public void Event_RoundEnd(Event event, const char[] name, bool dontBroadcast)
{
    g_bRoundOver = true;
    for (int i = 1; i <= MaxClients; i++)
    {
        if (g_bParked[i])
        {
            RestoreBot(i);
        }
    }
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3], int &weapon,
                             int &subtype, int &cmdnum, int &tickcount, int &seed, int mouse[2])
{
    if (client <= 0 || client > MaxClients || !IsClientInGame(client) || IsFakeClient(client))
    {
        return Plugin_Continue;
    }

    bool held = (buttons & IN_USE) != 0;
    bool edge = held && !g_bUseHeld[client];
    g_bUseHeld[client] = held;
    if (!edge || !g_cvEnabled.BoolValue || g_bRoundOver)
    {
        return Plugin_Continue;
    }
    if (!IsPlayerAlive(client))
    {
        TryTakeover(client);
    }
    return Plugin_Continue;
}

void TryTakeover(int human)
{
    float now = GetGameTime();
    if (now < g_fNextUse[human])
    {
        return;
    }
    g_fNextUse[human] = now + g_cvCooldown.FloatValue;

    int team = GetClientTeam(human);
    if (team < CS_TEAM_T)
    {
        return;
    }

    int bot = GetEntPropEnt(human, Prop_Send, "m_hObserverTarget");
    if (bot <= 0 || bot > MaxClients || bot == human || !IsClientInGame(bot) || !IsFakeClient(bot))
    {
        Reply(human, "BotControl_NotBot");
        return;
    }
    if (GetClientTeam(bot) != team)
    {
        Reply(human, "BotControl_EnemyBot");
        return;
    }
    if (g_bParked[bot] || g_iController[bot] != 0)
    {
        Reply(human, "BotControl_Occupied");
        return;
    }
    if (!IsPlayerAlive(bot))
    {
        Reply(human, "BotControl_DeadBot");
        return;
    }

    TakeOver(human, bot);
}

void Reply(int client, const char[] phrase)
{
    PrintToChat(client, "%T", phrase, client);
    LogMessage("DENY human=%N(%d) phrase=%s", client, client, phrase);
}

void TakeOver(int human, int bot)
{
    // 1.0.3: no once-per-round limit. If this player still has a previously
    // controlled (parked) bot, hand it back first so it can resume as a normal
    // bot (it is dead for this round; it will respawn normally next round).
    int previous = g_iControlledBot[human];
    if (previous > 0 && previous <= MaxClients && previous != bot && g_bParked[previous])
    {
        RestoreBot(previous);
    }

    // Persistent bot data, restored when the bot comes back.
    g_iSavedTeam[bot] = GetClientTeam(bot);
    g_iSavedFrags[bot] = GetClientFrags(bot);
    g_iSavedDeaths[bot] = GetEntProp(bot, Prop_Data, "m_iDeaths");
    g_iSavedMoney[bot] = GetEntProp(bot, Prop_Send, "m_iAccount");

    // In-round bot state, copied onto the human.
    SnapshotBot(bot);

    g_bParked[bot] = true;
    g_iController[bot] = human;
    g_iControlledBot[human] = bot;
    // Bring the human back on the field FIRST. If the bot is the last living
    // member of the team, killing it before the human is revived would leave
    // the team with zero living players and immediately end the round as an
    // elimination (handing the point to the enemy). With the human already
    // alive, the team still has one living player when the bot goes out.
    CS_RespawnPlayer(human);

    // Park the bot: it stays on the server (same team, same client) but is out of
    // the round. CS_SwitchTeam rejects the spectator team for bots, so the bot is
    // taken out with a suicide; its scoreboard values are put back right away and
    // are restored again when the round ends.
    ForcePlayerSuicide(bot);
    SetEntProp(bot, Prop_Data, "m_iFrags", g_iSavedFrags[bot]);
    SetEntProp(bot, Prop_Data, "m_iDeaths", g_iSavedDeaths[bot]);

    // Give the human the bot's state.
    ApplySnapshot(human);

    char botName[MAX_NAME_LENGTH];
    GetClientName(bot, botName, sizeof(botName));
    PrintToChat(human, "%T", "BotControl_TakenOver", human, botName, g_iSnapHealth);
    LogMessage("TAKEOVER human=%N(%d) bot=%N(%d) team=%d health=%d armor=%d money=%d weapons=%d",
               human, human, bot, bot, g_iSavedTeam[bot], g_iSnapHealth, g_iSnapArmor, g_iSavedMoney[bot], g_iSnapCount);
}

void SnapshotBot(int bot)
{
    GetClientAbsOrigin(bot, g_vecSnapOrigin);
    GetClientAbsAngles(bot, g_vecSnapAngles);
    GetEntPropVector(bot, Prop_Data, "m_vecVelocity", g_vecSnapVelocity);
    g_iSnapHealth = GetClientHealth(bot);
    g_iSnapArmor = GetClientArmor(bot);
    g_bSnapHelmet = GetEntProp(bot, Prop_Send, "m_bHasHelmet") != 0;
    g_bSnapDefuser = HasEntProp(bot, Prop_Send, "m_bHasDefuser") && GetEntProp(bot, Prop_Send, "m_bHasDefuser") != 0;

    g_iSnapCount = 0;
    g_iSnapActive = -1;
    int active = GetEntPropEnt(bot, Prop_Send, "m_hActiveWeapon");
    int slots = GetEntPropArraySize(bot, Prop_Send, "m_hMyWeapons");
    for (int i = 0; i < slots; i++)
    {
        int w = GetEntPropEnt(bot, Prop_Send, "m_hMyWeapons", i);
        if (w <= MaxClients || !IsValidEntity(w))
        {
            continue;
        }
        if (g_iSnapCount >= MAX_SNAPSHOT_WEAPONS)
        {
            break;
        }
        char cls[WEAPON_CLASS_LEN];
        GetEdictClassname(w, cls, sizeof(cls));
        strcopy(g_sSnapWeapon[g_iSnapCount], WEAPON_CLASS_LEN, cls);
        g_iSnapClip[g_iSnapCount] = HasEntProp(w, Prop_Send, "m_iClip1") ? GetEntProp(w, Prop_Send, "m_iClip1") : 0;
        if (w == active)
        {
            g_iSnapActive = g_iSnapCount;
        }
        g_iSnapCount++;
    }

    g_iSnapAmmoSize = GetEntPropArraySize(bot, Prop_Send, "m_iAmmo");
    if (g_iSnapAmmoSize > 32)
    {
        g_iSnapAmmoSize = 32;
    }
    for (int i = 0; i < g_iSnapAmmoSize; i++)
    {
        g_iSnapAmmo[i] = GetEntProp(bot, Prop_Send, "m_iAmmo", 4, i);
    }
}

void ApplySnapshot(int human)
{
    // Remove everything the engine's respawn handed out.
    int slots = GetEntPropArraySize(human, Prop_Send, "m_hMyWeapons");
    for (int i = 0; i < slots; i++)
    {
        int w = GetEntPropEnt(human, Prop_Send, "m_hMyWeapons", i);
        if (w > MaxClients && IsValidEntity(w))
        {
            RemovePlayerItem(human, w);
        }
    }

    int activeEnt = -1;
    for (int i = 0; i < g_iSnapCount; i++)
    {
        int w = GivePlayerItem(human, g_sSnapWeapon[i]);
        if (w == -1)
        {
            continue;
        }
        if (HasEntProp(w, Prop_Send, "m_iClip1"))
        {
            SetEntProp(w, Prop_Send, "m_iClip1", g_iSnapClip[i]);
        }
        if (i == g_iSnapActive)
        {
            activeEnt = w;
        }
    }

    if (activeEnt != -1)
    {
        EquipPlayerWeapon(human, activeEnt);
        SetEntPropEnt(human, Prop_Send, "m_hActiveWeapon", activeEnt);
    }

    // EquipPlayerWeapon zeroes the player's reserve ammo (m_iAmmo), so write the
    // snapshot's ammo table AFTER equipping the active weapon.
    for (int i = 0; i < g_iSnapAmmoSize; i++)
    {
        SetEntProp(human, Prop_Send, "m_iAmmo", g_iSnapAmmo[i], 4, i);
    }

    SetEntityHealth(human, g_iSnapHealth);
    SetEntProp(human, Prop_Send, "m_ArmorValue", g_iSnapArmor);
    SetEntProp(human, Prop_Send, "m_bHasHelmet", g_bSnapHelmet ? 1 : 0);
    if (HasEntProp(human, Prop_Send, "m_bHasDefuser"))
    {
        SetEntProp(human, Prop_Send, "m_bHasDefuser", g_bSnapDefuser ? 1 : 0);
    }
    TeleportEntity(human, g_vecSnapOrigin, g_vecSnapAngles, g_vecSnapVelocity);
}

void RestoreBot(int bot)
{
    if (!g_bParked[bot])
    {
        return;
    }
    int human = g_iController[bot];
    g_bParked[bot] = false;
    g_iController[bot] = 0;
    if (human > 0 && human <= MaxClients && g_iControlledBot[human] == bot)
    {
        g_iControlledBot[human] = 0;
    }

    if (!IsClientInGame(bot))
    {
        return;
    }
    if (g_iSavedTeam[bot] >= CS_TEAM_T && GetClientTeam(bot) != g_iSavedTeam[bot])
    {
        CS_SwitchTeam(bot, g_iSavedTeam[bot]);
    }
    SetEntProp(bot, Prop_Data, "m_iFrags", g_iSavedFrags[bot]);
    SetEntProp(bot, Prop_Data, "m_iDeaths", g_iSavedDeaths[bot]);
    LogMessage("RESTORE bot=%N(%d) team=%d frags=%d deaths=%d money=%d",
               bot, bot, g_iSavedTeam[bot], g_iSavedFrags[bot], g_iSavedDeaths[bot],
               GetEntProp(bot, Prop_Send, "m_iAccount"));
}
