#include <sourcemod>
#include <sdktools>

float g_fTimer = 0.0;

ConVar g_hMinPing;
ConVar g_hMaxPing;
ConVar g_hInterval;

#define PLUGIN_VERSION "1.0.2"

public Plugin myinfo =
{
	name = "Bot Ping",
	author = "Knagg0",
	description = "Changes the ping of a BOT on the scoreboard",
	version = PLUGIN_VERSION,
	url = "http://www.mfzb.de"
};

public void OnPluginStart()
{
	CreateConVar("bp_version", PLUGIN_VERSION, "", FCVAR_REPLICATED | FCVAR_NOTIFY);

	g_hMinPing = CreateConVar("bp_minping", "25");
	g_hMaxPing = CreateConVar("bp_maxping", "100");
	g_hInterval = CreateConVar("bp_interval", "5");
}

public void OnMapStart()
{
	g_fTimer = 0.0;
}

public void OnGameFrame()
{
	float fNow = GetGameTime();
	if (fNow - g_fTimer <= g_hInterval.IntValue)
		return;

	g_fTimer = fNow;

	int iResource = GetPlayerResourceEntity();
	if (iResource == -1 || !HasEntProp(iResource, Prop_Send, "m_iPing"))
		return;

	int iPingCount = GetEntPropArraySize(iResource, Prop_Send, "m_iPing");
	int iMinPing = g_hMinPing.IntValue;
	int iMaxPing = g_hMaxPing.IntValue;
	if (iMinPing > iMaxPing)
	{
		int iSwap = iMinPing;
		iMinPing = iMaxPing;
		iMaxPing = iSwap;
	}

	for (int i = 1; i <= MaxClients && i < iPingCount; i++)
	{
		if (!IsClientInGame(i) || !IsFakeClient(i) || IsClientSourceTV(i) || IsClientReplay(i))
			continue;

		int iPing = GetRandomInt(iMinPing, iMaxPing);
		if (iPing != GetEntProp(iResource, Prop_Send, "m_iPing", 4, i))
			SetEntProp(iResource, Prop_Send, "m_iPing", iPing, 4, i);
	}
}
