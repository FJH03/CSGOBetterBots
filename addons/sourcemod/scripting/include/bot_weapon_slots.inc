#if defined _bot_weapon_slots_included
    #endinput
#endif
#define _bot_weapon_slots_included

#include <cstrike>

// CS:GO item definition indices, grouped by the slots used by Bot AI and replays.
// Equipment such as the Zeus stays unclassified so bots do not treat it as a knife.
stock int GetBotWeaponSlot(int defIndex)
{
    switch (defIndex)
    {
        case 7, 8, 9, 10, 11, 13, 14, 16, 17, 19, 23, 24,
             25, 26, 27, 28, 29, 33, 34, 35, 38, 39, 40, 60:
            return CS_SLOT_PRIMARY;
        case 1, 2, 3, 4, 30, 32, 36, 61, 63, 64:
            return CS_SLOT_SECONDARY;
        case 41, 42, 59, 69, 75, 76, 78, 500, 503, 505, 506, 507, 508,
             509, 512, 514, 515, 516, 517, 518, 519, 520, 521, 522, 523, 525:
            return CS_SLOT_KNIFE;
        case 43, 44, 45, 46, 47, 48, 68, 81, 82, 83, 84:
            return CS_SLOT_GRENADE;
        case 49:
            return CS_SLOT_C4;
    }
    return -1;
}
