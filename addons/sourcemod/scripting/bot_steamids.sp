#pragma semicolon 1

#include <sourcemod>
#include <sdktools>
#include <smlib>
#include <SteamIDConverter>
#pragma dynamic 262144

#define MAX_COMMUNITYID_LENGTH 18

// CS:GO player_info_t in the userinfo string table.
#define PLAYER_INFO_LENGTH 344
#define PLAYER_INFO_USER_ID 144
#define PLAYER_INFO_FAKE_PLAYER 316

bool g_bBotIdentityHidden[MAXPLAYERS+1];
int g_iAccountID[MAXPLAYERS+1];
char g_szSteamID64[MAXPLAYERS+1][MAX_COMMUNITYID_LENGTH]; 
StringMap g_smBotSteamIDs;
StringMap g_smBotCrosshairs;
StringMap g_smBotSteamIDsExact;
StringMap g_smBotCrosshairsExact;

public Plugin myinfo = 
{
	name = "BOT SteamIDs", 
	author = "manico", 
	description = "'Gives' BOTs SteamIDs", 
	version = "1.1.2", 
	url = "http://steamcommunity.com/id/manico001"
};

public APLRes AskPluginLoad2(Handle plugin, bool late, char[] error, int errMax)
{
	CreateNative("GetBotAccountID", Native_GetBotAccountID);
	CreateNative("GetBotSteamID64", Native_GetBotSteamID64);
	CreateNative("GetBotCrosshairCode", Native_GetBotCrosshairCode);
	CreateNative("IsBotInDatabase", Native_IsBotInDatabase);
	CreateNative("IsNameInBotDatabase", Native_IsNameInBotDatabase);
	
	RegPluginLibrary("bot_steamids");
	return APLRes_Success;
}

public void OnMapStart()
{
	LoadBotInfo();
	for (int client = 1; client <= MaxClients; client++)
		HideBotIdentity(client);
}

public void OnPluginEnd()
{
	for (int client = 1; client <= MaxClients; client++)
	{
		if (g_bBotIdentityHidden[client] && IsValidClient(client) && IsFakeClient(client))
			SetPlayerInfoBotFlag(client, true);
	}
}

void LoadBotInfo()
{
	delete g_smBotSteamIDs;
	delete g_smBotCrosshairs;
	delete g_smBotSteamIDsExact;
	delete g_smBotCrosshairsExact;
	g_smBotSteamIDs = new StringMap();
	g_smBotCrosshairs = new StringMap();
	g_smBotSteamIDsExact = new StringMap();
	g_smBotCrosshairsExact = new StringMap();

	char szPath[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, szPath, sizeof(szPath), "data/bot_info.json");
	
	int length = FileSize(szPath);
	File file = OpenFile(szPath, "rb");
	if (file == null || length <= 0)
	{
		delete file;
		SetFailState("Cannot read bot database %s (%d bytes)", szPath, length);
	}
	char[] json = new char[length + 1];
	int bytes = file.ReadString(json, length + 1, length);
	delete file;
	if (bytes != length)
		SetFailState("Incomplete bot database %s", szPath);
	json[length] = 0;

	char error[256];
	Database db = SQLite_UseDatabase(":memory:", error, sizeof(error));
	if (db == null)
		SetFailState("Cannot initialize SQLite: %s", error);
	DBStatement rows = SQL_PrepareQuery(db,
		"SELECT key, json_extract(value, '$.steamid'), json_extract(value, '$.crosshair_code') FROM json_each(?) WHERE type = 'object'",
		error, sizeof(error));
	if (rows == null)
		SetFailState("Cannot prepare bot database reader: %s", error);
	rows.BindString(0, json, false);
	if (!SQL_Execute(rows))
	{
		SQL_GetError(rows, error, sizeof(error));
		SetFailState("Invalid bot database %s: %s", szPath, error);
	}

	while (SQL_FetchRow(rows))
	{
		char szKey[MAX_NAME_LENGTH], szCrosshair[35];
		SQL_FetchString(rows, 0, szKey, sizeof(szKey));
		int iSteamID = SQL_FetchInt(rows, 1);
		SQL_FetchString(rows, 2, szCrosshair, sizeof(szCrosshair));

		char szKeyLower[MAX_NAME_LENGTH];
		strcopy(szKeyLower, sizeof(szKeyLower), szKey);
		String_ToLower(szKeyLower, szKeyLower, sizeof(szKeyLower));

		// Exact spelling distinguishes different players such as adeX and adex.
		g_smBotSteamIDsExact.SetValue(szKey, iSteamID);
		g_smBotCrosshairsExact.SetString(szKey, szCrosshair);
		g_smBotSteamIDs.SetValue(szKeyLower, iSteamID, false);
		g_smBotCrosshairs.SetString(szKeyLower, szCrosshair, false);
	}

	delete rows;
	delete db;
}

public int Native_GetBotAccountID(Handle plugins, int numParams)
{
	int client = GetNativeCell(1);
	if (!client || !IsClientInGame(client) || !IsFakeClient(client))
	{
		ThrowNativeError(SP_ERROR_NATIVE, "Invalid client index or not a bot [%i]", client);
		return -1;
	}

	return g_iAccountID[client];
}

public int Native_GetBotSteamID64(Handle plugins, int numParams)
{
	int client = GetNativeCell(1);
	if (!client || !IsClientInGame(client) || !IsFakeClient(client))
	{
		ThrowNativeError(SP_ERROR_NATIVE, "Invalid client index or not a bot [%i]", client);
		return -1;
	}
	
	return SetNativeString(2, g_szSteamID64[client], GetNativeCell(3)) == SP_ERROR_NONE;
}

public int Native_GetBotCrosshairCode(Handle plugins, int numParams)
{
	int client = GetNativeCell(1);
	if (!client || !IsClientInGame(client) || !IsFakeClient(client))
	{
		ThrowNativeError(SP_ERROR_NATIVE, "Invalid client index or not a bot [%i]", client);
		return 0;
	}

	char szBotName[MAX_NAME_LENGTH], szNameLower[MAX_NAME_LENGTH], szCrosshair[35];
	GetClientName(client, szBotName, sizeof(szBotName));
	strcopy(szNameLower, sizeof(szNameLower), szBotName);
	String_ToLower(szNameLower, szNameLower, sizeof(szNameLower));

	if (!g_smBotCrosshairsExact.GetString(szBotName, szCrosshair, sizeof(szCrosshair))
		&& !g_smBotCrosshairs.GetString(szNameLower, szCrosshair, sizeof(szCrosshair)))
		return 0;

	return SetNativeString(2, szCrosshair, GetNativeCell(3)) == SP_ERROR_NONE;
}

public int Native_IsBotInDatabase(Handle plugins, int numParams)
{
	int client = GetNativeCell(1);
	if (!client || !IsClientInGame(client) || !IsFakeClient(client))
	{
		ThrowNativeError(SP_ERROR_NATIVE, "Invalid client index or not a bot [%i]", client);
		return 0;
	}

	char szBotName[MAX_NAME_LENGTH], szNameLower[MAX_NAME_LENGTH];
	GetClientName(client, szBotName, sizeof(szBotName));
	strcopy(szNameLower, sizeof(szNameLower), szBotName);
	String_ToLower(szNameLower, szNameLower, sizeof(szNameLower));

	int iDummy;
	return g_smBotSteamIDs.GetValue(szNameLower, iDummy);
}

public int Native_IsNameInBotDatabase(Handle plugins, int numParams)
{
	char szName[MAX_NAME_LENGTH], szNameLower[MAX_NAME_LENGTH];
	GetNativeString(1, szName, sizeof(szName));
	strcopy(szNameLower, sizeof(szNameLower), szName);
	String_ToLower(szNameLower, szNameLower, sizeof(szNameLower));

	int iDummy;
	return g_smBotSteamIDs.GetValue(szNameLower, iDummy);
}

public void OnClientPutInServer(int client)
{
	if (IsFakeClient(client) && !IsClientSourceTV(client))
		RequestFrame(HideBotIdentityNextFrame, GetClientSerial(client));
}

void HideBotIdentityNextFrame(int serial)
{
	HideBotIdentity(GetClientFromSerial(serial));
}

void HideBotIdentity(int client)
{
	if (IsValidClient(client) && IsFakeClient(client) && SetPlayerInfoBotFlag(client, false))
		g_bBotIdentityHidden[client] = true;
}

bool SetPlayerInfoBotFlag(int client, bool fakePlayer)
{
	int table = FindStringTable("userinfo");
	int entry = client - 1;
	if (table == INVALID_STRING_TABLE || entry >= GetStringTableNumStrings(table))
		return false;

	if (GetStringTableDataLength(table, entry) != PLAYER_INFO_LENGTH)
		return false;

	char info[PLAYER_INFO_LENGTH];
	if (GetStringTableData(table, entry, info, sizeof(info)) != sizeof(info))
		return false;

	// The first eight bytes contain CDLL_PLAYER_INFO_S_VERSION_CURRENT in network order.
	for (int i = 0; i < 6; i++)
	{
		if ((info[i] & 0xFF) != 0xFF)
			return false;
	}
	if ((info[6] & 0xFF) != 0xF0 || info[7] != 0x02)
		return false;

	int userID;
	for (int i = 0; i < 4; i++)
		userID = (userID << 8) | (info[PLAYER_INFO_USER_ID + i] & 0xFF);
	if (userID != GetClientUserId(client))
		return false;

	int flag = fakePlayer ? 1 : 0;
	if (info[PLAYER_INFO_FAKE_PLAYER] == flag)
		return false;

	info[PLAYER_INFO_FAKE_PLAYER] = flag;
	bool wasLocked = LockStringTables(false);
	SetStringTableData(table, entry, info, sizeof(info));
	LockStringTables(wasLocked);
	return true;
}

public void OnClientSettingsChanged(int client)
{
	if (!IsValidClient(client) || !IsFakeClient(client))
		return;

	if (SetPlayerInfoBotFlag(client, false))
		g_bBotIdentityHidden[client] = true;

	int iAccountID;
	char szBotName[MAX_NAME_LENGTH];
	GetClientName(client, szBotName, sizeof(szBotName));
	if (!GetAccountID(szBotName, iAccountID))
		iAccountID = Math_GetRandomInt(3, 2147483647);

	char szSteamID3[32];
	Format(szSteamID3, sizeof(szSteamID3), "[U:1:%i]", iAccountID);
	SteamIDConverter(szSteamID3, g_szSteamID64[client], MAX_COMMUNITYID_LENGTH, STEAM64);
	g_iAccountID[client] = iAccountID;
}

public void OnClientDisconnect(int client)
{
	g_bBotIdentityHidden[client] = false;
	g_iAccountID[client] = 0;
	g_szSteamID64[client][0] = '\0';
}

bool GetAccountID(const char[] szName, int &iAccountID)
{
	char szNameLower[MAX_NAME_LENGTH];
	strcopy(szNameLower, sizeof(szNameLower), szName);
	String_ToLower(szNameLower, szNameLower, sizeof(szNameLower));

	return g_smBotSteamIDsExact.GetValue(szName, iAccountID)
		|| g_smBotSteamIDs.GetValue(szNameLower, iAccountID);
}

stock bool IsValidClient(int client)
{
	return client > 0 && client <= MaxClients && IsClientConnected(client) && IsClientInGame(client) && !IsClientSourceTV(client);
}
