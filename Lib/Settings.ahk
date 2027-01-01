; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Settings.ahk - Settings (AppConfig), presets (.ini) and activity lists
; ==============================================================================
; AppConfig is a plain object holding every setting. The .ini format is the
; same as before, so existing presets keep working.
;   - SETTINGS_SCHEMA lists the simple settings: one line = one value.
;   - Score / shop maps and the 6 unit slots are saved by section.
;   - QueueSave() saves 400 ms after the last change (no save per keystroke).
; ==============================================================================

#Requires AutoHotkey v2.0

global SETTINGS_DIR    := A_ScriptDir "\Lib\Settings"
global ACTIVE_INI      := SETTINGS_DIR "\active.ini"
global LEGACY_CONFIG   := SETTINGS_DIR "\config.txt"
global SHARED_MAPS_INI := SETTINGS_DIR "\maps.ini"   ; before 09/12/2026: one map file for every preset
global MAP_SECTION     := "Map."                      ; map setups in the preset file: [Map.<map key>]
global PRESET_COUNT    := 5      ; presets shown until one is added / deleted (PresetNumbers)
global CONFIG_VERSION  := 9
global SAVE_DELAY_MS   := 400

; ---------- Choices shown in the UI ----------
global UNIT_OPTIONS      := ["Other", "Farm", "Rukia", "Megumi", "Hill", "Fat", "Auto", "Enel", "Buffer", "Megumin", "Misty", "Vego", "Carrot", "Magician", "Griffin", "Chrollo"]  ; v1.7 order ("Other" = "none"), new ones at the end
global UNIT_TARGETS      := ["First", "Flying", "Strongest", "Closest", "Last", "Farthest", "Weakest", "Shields", "Spitters", "Bombers", "Wall Breakers"]   ; the last 4: list of the Stadium (user 19/12/2026)
global UNIT_MAX_UPGRADES := ["max", "1", "2", "3", "4", "5", "6", "7", "8", "9"]   ; level cap
global UNIT_COUNTS       := ["1", "2", "3", "4", "5", "6", "7", "8"]
global MEGUMI_FORMS       := ["Atk", "Boss", "Def"]
global MEGUMI_ADAPTATIONS := ["Divine Wings", "Heavenly Force", "AdaptedSlash"]

; The units of the dungeon (DungeonTeam.ahk, user 31/12/2026): TEAM_LINES lines for the DPS, the Buffers and the Slows, the first line =
; wanted first, each with its element, the same one as many times as wanted. "none": a few units have no element, never banned nor boosted.
; TEAM_PLACES: what goes in a slot (Support = Buffer or Slow). TEAM_FIELDS: what is kept of a unit, in one line of [DungeonUnits]:
; Element, Type (its damage) = "" until they are chosen, or read on its card in the game; Plain = quantity when a curse removes the traits
; (0 = the same), Curse = SPA curse of a Buffer, Seen = its name was found in the game,
; Always = a DPS used whatever the elements, until it is banned, Helps = whom a support makes stronger ("" = by its name or its role, HelpsOf),
; Effect = what a slow does to the enemies ("" = by its name, EffectOf; a time stop is a freeze: user 01/01/2027)
global ELEMENTS    := ["fire", "water", "storm", "wind", "rose", "light", "dark", "none"]
global DAMAGES     := ["physical", "magic", "true"]
global TEAM_HELPS  := ["everyone", "physical", "magic", "summons"]
global SLOW_EFFECTS := ["slow", "stun", "knockback", "freeze", "taunt"]
global TEAM_KINDS  := ["DPS", "Buffer", "Slow"]
global TEAM_LINES  := 10
global TEAM_FARMS  := 2
global TEAM_PLACES := ["DPS", "Support", "Buffer", "Slow", "Farm", "Off"]
global TEAM_FIELDS := [["Element", "str"], ["Type", "str"], ["Name", "str"], ["Option", "str"], ["Count", "int"], ["Plain", "int"], ["MaxUpgrade", "str"], ["Target", "str"],
    ["Curse", "float"], ["Summons", "bool"], ["Seen", "bool"], ["Always", "bool"], ["Helps", "str"], ["Effect", "str"]]
global TEAM_ROWS   := TeamKeys()                    ; "DPS.1"... "Slow.10", "Farm.1", "Farm.2"

TeamKeys() {
    keys := []
    for kind in TEAM_KINDS
        loop TEAM_LINES
            keys.Push(kind "." A_Index)
    loop TEAM_FARMS
        keys.Push("Farm." A_Index)
    return keys
}

NewTeamUnits() {
    units := Map()
    for key in TEAM_ROWS {
        kind := StrSplit(key, ".")[1], line := StrSplit(key, ".")[2]
        units[key] := Map("Element", kind != "Farm" && line <= ELEMENTS.Length ? ELEMENTS[line] : "", "Name", "", "Option", kind = "Farm" || kind = "Buffer" ? kind : "Other", "Count", kind = "Farm" ? 1 : kind = "Buffer" ? 4 : 3,
            "Plain", 0, "MaxUpgrade", "max", "Target", "First", "Curse", 0.0, "Summons", false, "Type", "", "Seen", false, "Always", false, "Helps", "", "Effect", "")
    }
    return units
}

; One unit <-> its line of the preset
TeamUnitLine(unit) {
    line := ""
    for part in TEAM_FIELDS
        line .= (A_Index = 1 ? "" : "|") StrReplace(ToIni(unit[part[1]], part[2]), "|")
    return line
}
ReadTeamUnit(unit, line) {
    said := StrSplit(line, "|")
    for i, part in TEAM_FIELDS
        if (i <= said.Length)
            unit[part[1]] := FromIni(said[i], part[2], unit[part[1]])
    unit["Name"] := CleanUnitName(unit["Name"]), unit["Element"] := StrLower(unit["Element"]), unit["Type"] := StrLower(unit["Type"])
    unit["Count"] := Min(Max(unit["Count"], 1), 8), unit["Plain"] := Min(Max(unit["Plain"], 0), 8)
    for known in [["Element", ELEMENTS, ""], ["Type", DAMAGES, ""], ["Option", UNIT_OPTIONS, "Other"], ["MaxUpgrade", UNIT_MAX_UPGRADES, "max"], ["Target", UNIT_TARGETS, "First"], ["Helps", TEAM_HELPS, ""], ["Effect", SLOW_EFFECTS, ""]]
        if !AlreadyInArray(known[2], unit[known[1]])
            unit[known[1]] := known[3]
}
CleanUnitName(name) => Trim(RegExReplace(name, "[\r\n\t|]", " "))

; The rooms of the dungeon, the most wanted first (Dungeon.ahk, user 31/12/2026: "peut-être qu'il y a un ordre"). For the two paths of a
; crossroads and for what the keys open; every other room is played when it can be
global DUNGEON_ORDER := ["Lotus", "Star", "Vault", "Key", "RareChest", "Cursed", "Shrine", "Treasure", "Shop", "Forge", "Secret", "Battle"]

; The treasures, the most wanted first (user 01/01/2027: "tu compares la value du treasure […] avec la curse"): what is taken when there
; is a choice (Vault, Star Room, Shop) and which ones are worth the curse of a Shrine. By default the Philosopher's Stone (every normal
; chest, also the ones kept, becomes a rare one), the luck, that improves every chest, then what makes every unit stronger, then what
; helps some of them only. Stolen Page: 2 more copies of a treasure to choose, its window was not seen yet. Hidden Treasure: what the
; Curse of Blindness shows
global TREASURE_ORDER := ["Philosopher's Stone", "Jackpot Token", "Pop Slingshot", "Heaven's Disc", "Lucky Cat", "Operating Room", "Inverted Spear", "Dragonslayer", "Wish Plush", "Omamori",
    "Warlord's Wheel", "Engine Boots", "Bloodcurdling Katana", "Great Tomb Ring", "Kanabo", "Ice Lily", "Grimoire", "Mist Katana", "Power Scouter", "Wisteria Stinger", "Mana Staff", "Golden Fruit", "Hidden Treasure",
    "Mage Coat", "Kusarigama", "Ninja Headband", "Spirit Bow", "Elf Staff", "Freezing Rapier", "Ignition Gloves", "Devil Chainsaw", "Gas Canister", "Burning Horn", "Katana", "Yumi", "Haori", "Kunai", "Shuriken", "Stolen Page"]
; The curse of a Shrine is accepted for: never, one of the first treasures of that list, whatever the treasure is
global SHRINE_DEALS := ["Never", "Top 3", "Top 5", "Top 10", "Top 15", "Any treasure"]

; Each one once, in that order; a missing one after the one before it in the usual order
KnownRooms(names) => KnownOrder(names, DUNGEON_ORDER)
KnownOrder(names, usual) {
    order := []
    for name in names
        if (AlreadyInArray(usual, name) && !AlreadyInArray(order, name))
            order.Push(name)
    for i, name in usual {
        if AlreadyInArray(order, name)
            continue
        at := 1
        for place, other in order
            if (i > 1 && other = usual[i - 1])
                at := place + 1
        order.InsertAt(at, name)
    }
    return order
}

; Default card order (names of textCards in imageForCS.ahk). The game offers
; either player + enemy cards ("Choose a card...") or 3 weather cards ("The
; weather shifts..."): sorted by SummerPearls bonus, highest first (same bonus:
; more secret drop rate first), then the cards without pearls (player cards,
; weather).
global DEFAULT_CARD_PRIORITY := [
    ; +150 % SummerPearls (+50 % secret drop rate)
    "random_curses2", "shield3", "speed3", "health3", "regen3", "explosive3", "resistant3", "spellproof3", "plated3",
    ; +100 %
    "doomsday", "whiteout", "phoenix", "cyclone", "arcane_storm", "tsunami", "torrent", "supercell", "haboob",
    ; +70 % (+25 % secret drop rate, except Plated Enemies II)
    "random_curses1", "shield2", "speed2", "health2", "regen2", "explosive2", "resistant2", "spellproof2", "plated2",
    ; +50 %
    "starforged", "cosmic_rays", "scorch", "heatwave", "hailstorm", "permafrost", "gale", "crosswind",
    "mana_shield", "arcane_ward", "rising_tide", "washout", "tidal_surge", "flash_flood", "squall", "thunderhead",
    "sand_armor", "dust_devil",
    ; +30 %
    "shield1", "speed1", "health1", "regen1", "explosive1", "resistant1", "spellproof1", "plated1",
    ; no SummerPearls
    "yen3", "yen2", "yen1", "random_blessings2", "random_blessings1",
    "double_attack", "double_range", "attack3", "attack2", "range3", "range2", "eye_of_storm", "boss_damage2", "cooldown3", "cooldown2", "leyline",
    "cooldown1", "active_cooldown2", "active_cooldown1",
    "attack1", "range1", "boss_damage1",
    "firebreak", "frostbite", "low_tide", "mud", "grounded", "cinders", "ice_breaker", "kite_strings", "mana_surge",
    "dispel", "clear_skies", "lightning_rod", "conductor", "sandblast",
    "bonfire", "stardust", "salvage", "rain_barrel", "buried_treasure", "wishing_star"
]

; Card order: the given names that exist in textCards (no duplicates); a card
; missing from them (new card) is put after the card before it in
; DEFAULT_CARD_PRIORITY (so at its SummerPearls rank, not at the end); cards
; of textCards in neither list go at the end.
; A card has a picture in the old font (textCards) or the new one (textCardsV2,
; Roblox update of 10/12/2026: Enemy Shield III, Attack III, Spellproof Enemies II,
; Yen III, Double Range only have this one) or a weather picture of the new font (textWeatherV2: the
; Sandstorm cards only have this one).
IsCard(name) => textCards.Has(name) || textCardsV2.Has(name) || textWeatherV2.Has(name)

KnownCards(names) {
    cards := [], seen := Map()
    for name in names {
        if IsCard(name) && !seen.Has(name)
            cards.Push(name), seen[name] := true
    }
    prev := 0                                  ; index in cards of the last default card seen
    for name in DEFAULT_CARD_PRIORITY {
        if !IsCard(name)
            continue
        if !seen.Has(name)
            cards.InsertAt(prev + 1, name), seen[name] := true
        for i, c in cards {
            if (c = name) {
                prev := i
                break
            }
        }
    }
    for list in [textCards, textCardsV2, textWeatherV2] {
        for name in list {
            if !seen.Has(name)
                cards.Push(name), seen[name] := true
        }
    }
    return cards
}

; ---------- Activities ----------
global ACTIVITY_CATEGORIES := ["Dungeon", "Legend Stages", "Infinites", "Raids", "Infinity Castle",
                               "Misty", "Heaven's Stadium", "Summer Event", "Portals", "Artifacts"]
; Legend Stages and raids, in the order of the game's "Select World" lists, with their number
; of stages ("Levels Cleared"; user's captures 26/12/2026, UPD 21.6.0). Where they are in the
; list: LEGEND_WORLDS and RAID_WORLDS (Navigation.ahk)
global LEGEND_STAGE_MAPS := ["Magic Hills", "Spirit Invasion", "Space Center", "Fabled Kingdom (Generals)",
                             "Ruined City (Midnight)", "Virtual Dungeon (Bosses)", "Dungeon Throne", "Rain Village"]
global LEGEND_STAGE_COUNT := Map("Spirit Invasion", 6, "Ruined City (Midnight)", 6)       ; the others: 3
global RAID_MAPS := ["Ant Kingdom (Midnight)", "Sacred Planet", "Strange Town", "Ruined City (The Menace)", "Cursed Festival",
                     "Future City (Tyrant's Invasion)", "Storm Hideout", "Future City", "Nightmare Train", "Sand Village"]
global RAID_ACT_COUNT := Map("Sacred Planet", 5, "Strange Town", 5, "Cursed Festival", 5,
                             "Future City (Tyrant's Invasion)", 5, "Storm Hideout", 5)    ; the others: 1
global LEGEND_NAME := "^(.+?) Legend Stage ([1-6]|1-2-3|1-2-3-4-5-6)$"      ; activity name: map, stage or all of them
LegendStages(map) => LEGEND_STAGE_COUNT.Get(map, 3)
LegendAll(map) => LegendStages(map) = 6 ? "1-2-3-4-5-6" : "1-2-3"           ; "All" in the window: one after the other
RaidActs(map) => RAID_ACT_COUNT.Get(map, 1)
RaidName(map, act) => RaidActs(map) > 1 ? map " Act" act : map

; "Sacred Planet Act4", "Sand Village"... -> { map, act }; "" = not a raid
ParseRaid(name) {
    for world in RAID_MAPS
        loop RaidActs(world)
            if (name = RaidName(world, A_Index))
                return { map: world, act: A_Index }
    return ""
}
global ARTIFACT_STAGES   := ["1", "2"]
global SURVIVAL_NO_KEYS  := ["Join Players", "Stadium Fight"]   ; Stadium Survival with no Host Key left
global SURVIVAL_HOST_KEYS := ["Use first", "Never"]            ; Stadium Survival: own Host Keys used, or only other players joined (user 21/12/2026)
global SURVIVAL_BOOSTS   := ["Never", "Best wave"]             ; Survival: "Use Boosts" at the end of a match (SurvivalWaves.ahk, user 22/12/2026)
global STADIUM_UNITS_AT  := ["Middle circle", "Path entry", "Deep in the path"]     ; Heaven's Stadium: where the units go (Placement.ahk, PlacementHomes)

; v1.7 config.txt saved the index of this list (IdleMap, lowHpMap, NoKeysMap)
global LEGACY_ACTIVITIES := [
    "Dungeon", "Haunted Academy Infinite", "Cursed Womb", "Infinity Castle",
    "Dungeon Throne Legend Stage 1-2-3", "Dungeon Throne Legend Stage 1",
    "Dungeon Throne Legend Stage 2", "Dungeon Throne Legend Stage 3",
    "Magic Hills Legend Stage 1-2-3", "Magic Hills Legend Stage 1",
    "Magic Hills Legend Stage 2", "Magic Hills Legend Stage 3",
    "Shibuya District Infinite", "Shibuya Portal", "Sacred Planet Act4",
    "Deception Portal", "Summer Event", "Space Center Infinite",
    "Ruined City (The Menace)", "Misty Village - Day", "Misty Village - Night",
    "Misty Tower", "Artifacts", "Artifacts2"
]

; ---------- Simple settings: [ini section, ini key, AppConfig property, value kind] ----------
global SETTINGS_SCHEMA := [
    ["Meta",    "Name",              "PresetName",        "str"],    ; "" = "Preset N" (PresetLabel)
    ["General", "Mode",              "Mode",              "str"],
    ["General", "AutoAbility",       "AutoAbility",       "bool"],
    ["General", "DoQuests",          "DoQuests",          "bool"],
    ["General", "DoChallenges",      "DoChallenges",      "bool"],
    ["General", "PriorityUpgrade",   "PriorityUpgrade",   "bool"],
    ["General", "UpgradeEqually",    "UpgradeEqually",    "bool"],
    ["General", "UpgradeOrder",      "UpgradeOrder",      "intlist"],
    ["General", "FarmsApart",        "FarmsApart",        "bool"],     ; Farm units far from the others (Placement.ahk, FarmHome)
    ["Team",    "InGame",            "InGameTeam",        "str"],      ; TEAM_CHOICES (Teams.ahk, user 22/12/2026)
    ["Megumi",  "Form",              "MegumiForm",        "str"],
    ["Megumi",  "Adapt1",            "MegumiAdapt1",      "str"],
    ["Megumi",  "Adapt2",            "MegumiAdapt2",      "str"],
    ["Megumi",  "Adapt3",            "MegumiAdapt3",      "str"],
    ["Chrollo", "StealSlot",         "ChrolloSlot",       "str"],      ; STEAL_SLOTS (Chrollo.ahk, user 25/12/2026)
    ["Dungeon", "ReplayDungeon",     "ReplayDungeon",     "bool"],
    ["Dungeon", "BuyKeys",           "BuyKeys",           "bool"],
    ["Dungeon", "StopAt2HP",         "StopAt2HP",         "bool"],
    ["Dungeon", "StopAt2HPMap",      "StopAt2HPMap",      "str"],
    ["Dungeon", "NoKeysMap",         "NoKeysMap",         "str"],
    ["Dungeon", "SaveCaptures",      "DungeonCaptures",   "bool"],   ; pictures of the map, shop, shrine, chests to Discord and Debug (DungeonShot, Dungeon.ahk)
    ["Dungeon", "MaxCurses",         "DungeonMaxCurses",  "int"],    ; the dungeon of 31/12/2026 (DungeonRefuses, Dungeon.ahk)
    ["Dungeon", "RoomOrder",         "DungeonOrder",      "list"],   ; DUNGEON_ORDER
    ["Dungeon", "TreasureOrder",     "DungeonTreasures",  "list"],   ; TREASURE_ORDER
    ["Dungeon", "EquipUnits",        "DungeonTeam",       "bool"],   ; its units equipped by the macro (DungeonTeam.ahk), else the 6 slots
    ["Dungeon", "Slots",             "DungeonSlots",      "list"],   ; TEAM_PLACES
    ["Team",    "DungeonTab",        "DungeonTab",        "str"],    ; the tab of the game's units window with these units
    ["Infinite", "Leave",            "InfiniteLeave",     "bool"],   ; infinite left at a wave (LeaveWave, Match.ahk; user 24/12/2026), off = never
    ["Infinite", "LeaveWave",        "InfiniteLeaveWave", "int"],
    ["Portal",  "PlayWhatGivesIt",   "PortalUsual",       "bool"],   ; no portal left: the Infinite that gives it (PlayWithoutPortal, Navigation.ahk), off = the next one
    ["Portal",  "NoPortalMap",       "PortalNoneMap",     "str"],
    ["Portal",  "Leave",             "PortalLeave",       "bool"],   ; the wave of the infinite played then (InfiniteWaveSet, Match.ahk; user 30/12/2026), off = never
    ["Portal",  "LeaveWave",         "PortalLeaveWave",   "int"],
    ["Survival", "HostKeys",         "SurvivalHostKeys",  "str"],    ; SURVIVAL_HOST_KEYS
    ["Survival", "NoKeys",           "SurvivalNoKeys",    "str"],
    ["Survival", "WaitFull",         "SurvivalWaitFull",  "bool"],   ; own lobby started at 4/4 (Stadium.ahk, SurvivalWaitFull)
    ["Survival", "Boosts",           "SurvivalBoosts",    "str"],    ; SURVIVAL_BOOSTS
    ["Survival", "BuyCandy",         "SurvivalBuyCandy",  "bool"],   ; Candy Buckets by 100 above 50,000 tickets (Candy.ahk)
    ["Survival", "SearchSeconds",    "SurvivalSearchSec", "int"],
    ["Stadium", "UnitsAt",           "StadiumUnitsAt",    "str"],    ; STADIUM_UNITS_AT (user 21/12/2026)
    ["Stadium", "TimeStop",          "StadiumTimeStop",   "bool"],   ; time stop charm (TimeStop.ahk)
    ["Stadium", "BuyUpgrades",       "StadiumBuyUpgrades", "bool"],  ; Climb: the shop's upgrades (StadiumUpgrades.ahk)
    ["Party",   "Role",              "PartyRole",         "str"],    ; PARTY_ROLES (Party.ahk); of each preset since 28/12/2026 (user), before: of the account
    ["Party",   "Players",           "PartyPlayers",      "int"],
    ["Party",   "WaitMin",           "PartyWaitMin",      "int"],
    ["Party",   "ServerID",          "PartyServerId",     "str"],
    ["Cards",   "Priority",          "CardPriority",      "list"],
    ["System",  "WebhookURL",        "WebhookURL",        "str"],
    ["System",  "WebhookEnabled",    "WebhookEnabled",    "bool"],
    ["System",  "WebhookDisconnect", "WebhookDisconnect", "bool"],
    ["System",  "SendChatEnabled",   "SendChatEnabled",   "bool"],
    ["System",  "SendChatText",      "SendChatText",      "str"],
    ["System",  "KeyAlign",          "KeyAlign",          "str"],
    ["System",  "KeyStart",          "KeyStart",          "str"],
    ["System",  "KeyStop",           "KeyStop",           "str"],
    ["System",  "KeyPause",          "KeyPause",          "str"],
    ["System",  "FindTextTolerance", "FindTextTolerance", "float"],
    ["System",  "RobustDetection",   "RobustDetection",   "bool"],
    ["System",  "RememberRobust",    "RememberRobust",    "bool"],
    ["Buffer",  "Curse",             "BuffCurse",         "float"],
    ["Buffer",  "Curse2",            "BuffCurse2",        "float"]    ; the second Buffer slot (one physical, one magic; user 25/12/2026)
]
; Map settings saved as a whole section: [AppConfig property, value type]
global MAP_SETTINGS := [["DungeonRooms", "bool"], ["DungeonCurses", "bool"],     ; rooms played, curses accepted in the Cursed Rooms (Dungeon.ahk)
                       ["DungeonShrines", "str"],   ; the curse of a Shrine: for which treasures (SHRINE_DEALS)
                       ["SkyTiers", "bool"],        ; tiers of the Sky Portals to open (SkyPortal.ahk)
                       ["Matchmaking", "bool"], ["Replay", "bool"]]   ; Play options (PlayItems)
; Unit slot fields (sections Unit1 .. Unit6)
global UNIT_FIELDS := [["Enabled", "bool"], ["Option", "str"], ["Count", "int"], ["MaxUpgrade", "str"], ["Target", "str"]]

global AppConfig := DefaultConfig()
global loadingConfig := false

DefaultConfig() {
    units := []
    loop 6
        units.Push(Map("Enabled", true, "Option", "Other", "Count", 3, "MaxUpgrade", "max", "Target", "First"))

    return {
        ActivePreset: 1, PresetName: "",
        Mode: "Dungeon",
        AutoAbility: true, DoQuests: false, DoChallenges: false,
        PriorityUpgrade: true, UpgradeEqually: true, UpgradeOrder: [1, 2, 3, 4, 5, 6],
        FarmsApart: true, InGameTeam: "Don't change",
        MegumiForm: "Atk", MegumiAdapt1: "Divine Wings", MegumiAdapt2: "Heavenly Force", MegumiAdapt3: "AdaptedSlash", ChrolloSlot: "None",
        ReplayDungeon: true, BuyKeys: false, StopAt2HP: true,
        StopAt2HPMap: "Shibuya Portal", NoKeysMap: "Shibuya Portal", DungeonCaptures: false,
        InfiniteLeave: true, InfiniteLeaveWave: 40,
        PortalUsual: true, PortalNoneMap: "Shibuya District Infinite", PortalLeave: true, PortalLeaveWave: 40,
        SurvivalHostKeys: "Use first", SurvivalNoKeys: "Join Players", SurvivalSearchSec: 60, SurvivalWaitFull: true, SurvivalBoosts: "Best wave", SurvivalBuyCandy: true,     ; Stadium Survival with no Host Key left (SURVIVAL_NO_KEYS)
        StadiumUnitsAt: "Path entry",                              ; Heaven's Stadium units: octagon point by the way in, or the way in (STADIUM_UNITS_AT)
        StadiumTimeStop: true, StadiumBuyUpgrades: true,
        PartyRole: "Off", PartyPlayers: 2, PartyWaitMin: 10, PartyServerId: "",
        DungeonRooms: Map("Battle", true, "Treasure", true, "Key", true, "Shop", true, "Vault", true, "RareChest", true, "Cursed", true,
            "Shrine", true, "Secret", true, "Star", true, "Lotus", true, "Forge", false),        ; (Forge: its screen was not seen yet)
        DungeonCurses: Map("Mage", true, "Undeath", true, "Resolve", true, "Blindness", true, "Adaptation", false,
            "Isolation", false, "Regen", false, "Flying", true, "Wind", true, "Poverty", true, "Locks", true),
        DungeonShrines: Map("Pallidification", "Any treasure", "Eruption", "Any treasure", "Banishment", "Never", "Exhaustion", "Never", "Rift", "Any treasure", "Vitality", "Never"),
        DungeonOrder: DUNGEON_ORDER.Clone(), DungeonTreasures: TREASURE_ORDER.Clone(), DungeonMaxCurses: 3,
        DungeonTeam: true, DungeonTab: "", DungeonSlots: ["DPS", "Support", "Farm", "DPS", "DPS", "Support"], DungeonUnits: NewTeamUnits(),
        SkyTiers: Map("T3", true, "T4", true, "T5", true, "T6", true, "T7", true, "T8", true, "T9", true, "T10", true, "T11", true, "T12", true),
        CardPriority: KnownCards([]),
        Units: units,
        WebhookURL: "", WebhookEnabled: false, WebhookDisconnect: false,
        SendChatEnabled: false, SendChatText: "",
        KeyAlign: "F1", KeyStart: "F2", KeyStop: "F3", KeyPause: "F4",
        FindTextTolerance: 0,
        RobustDetection: true,
        RememberRobust: true,      ; keep the pictures found by Robust detection (System tab > Image Tools)
        BuffCurse: 0.0, BuffCurse2: 0.0,
        Matchmaking: PlayDefaults("mm"),   ; Activity tab, Play options: item -> Find Match (else Play Here)
        Replay: PlayDefaults("replay")     ;   item -> play again at the end (else back to the lobby)
    }
}

; ==============================================================================
; Play options (Activity tab, user 21/12/2026): for each stage of Legend
; Stages, Infinites, Raids, Infinity Castle, Misty, Summer Event, Artifacts:
;   Matchmaking: Find Match instead of Play Here (solo)
;   Replay:      at the end of the match, play again (Replay / Find Match);
;                off = back to the lobby, then start again from there
; Item = activity name of one stage ("Dungeon Throne Legend Stage 2").
; ==============================================================================
PlayItems() {
    items := []
    for map in LEGEND_STAGE_MAPS {
        loop LegendStages(map)
            items.Push(map " Legend Stage " A_Index)
    }
    if IsSet(INFINITE_STAGES) {              ; Navigation.ahk, included after this file
        for stage in INFINITE_STAGES
            items.Push(stage[1] " Infinite")
    }
    for map in RAID_MAPS
        loop RaidActs(map)
            items.Push(RaidName(map, A_Index))
    for name in ["Infinity Castle",
                 "Misty Village - Day", "Misty Village - Night", "Misty Village - Blood Moon", "Misty Tower",
                 "Summer Event", "Artifacts", "Artifacts2"]
        items.Push(name)
    return items
}

; Defaults = how the macro played before (v1.7): Summer Event and Misty
; Village Night / Blood Moon with matchmaking, the rest solo; always replay
PlayDefaults(kind) {
    values := Map()
    for item in PlayItems()
        values[item] := (kind = "replay") ? true
            : (item = "Summer Event" || item = "Misty Village - Night" || item = "Misty Village - Blood Moon")
    return values
}

; Option of one item ("" or an unknown item: the default)
PlayMatchmaking(item) {
    m := AppConfig.Matchmaking
    return m.Has(item) ? m[item] : PlayDefaults("mm").Get(item, false)
}

PlayReplay(item) {
    return AppConfig.Replay.Get(item, true)
}

; Items shown in the Activity tab for an activity name: [item, label]
; (Legend Stages: all the stages of the map; Artifacts: both)
PlayItemsOf(mode) {
    if RegExMatch(mode, LEGEND_NAME, &m) {
        items := []
        loop LegendStages(m[1])
            items.Push([m[1] " Legend Stage " A_Index, "Stage " A_Index])
        return items
    }
    if (mode = "Artifacts" || mode = "Artifacts2")
        return [["Artifacts", "Stage 1"], ["Artifacts2", "Stage 2"]]
    for item in PlayItems() {
        if (item = mode)
            return [[item, item]]
    }
    return []
}

; ==============================================================================
; Reading / writing a setting by path
;   "AutoAbility"               -> AppConfig.AutoAbility
;   ["Units", 2, "Option"]      -> AppConfig.Units[2]["Option"]
;   ["DungeonRooms", "Vault"]   -> AppConfig.DungeonRooms["Vault"]
; ==============================================================================
ConfigGet(path) {
    if !IsObject(path)
        return AppConfig.%path%
    name := path[1]
    value := AppConfig.%name%
    loop path.Length - 1
        value := value[path[A_Index + 1]]
    return value
}

ConfigSet(path, value) {
    if !IsObject(path) {
        AppConfig.%path% := value
        return
    }
    name := path[1]
    container := AppConfig.%name%
    loop path.Length - 2
        container := container[path[A_Index + 1]]
    container[path[path.Length]] := value
}

; ==============================================================================
; Presets
; ==============================================================================
PresetPath(presetNum := 0) {
    return SETTINGS_DIR "\preset" (presetNum ? presetNum : AppConfig.ActivePreset) ".ini"
}

; Numbers of the presets, sorted (user 21/12/2026: as many presets as wanted).
; active.ini [Meta] Presets=1,2,3,... plus every presetN.ini found; no list
; saved yet: 1 to PRESET_COUNT.
PresetNumbers() {
    seen := Map()
    saved := IniRead(ACTIVE_INI, "Meta", "Presets", "")
    if (saved = "") {
        loop PRESET_COUNT
            seen[A_Index] := true
    } else {
        for part in StrSplit(saved, ",") {
            if IsInteger(part := Trim(part)) && Integer(part) >= 1
                seen[Integer(part)] := true
        }
    }
    loop files SETTINGS_DIR "\preset*.ini" {
        if RegExMatch(A_LoopFileName, "i)^preset(\d+)\.ini$", &m) && Integer(m[1]) >= 1
            seen[Integer(m[1])] := true
    }
    if !seen.Count
        seen[1] := true
    numbers := []
    for n in seen                           ; integer Map keys come out sorted
        numbers.Push(n)
    return numbers
}

; Name shown for a preset (21/12/2026): its own name, else "Preset N"
global PRESET_NAME_MAX := 32
PresetLabel(presetNum := 0) {
    n := presetNum ? presetNum : AppConfig.ActivePreset
    name := (n = AppConfig.ActivePreset) ? AppConfig.PresetName
          : FileExist(PresetPath(n)) ? IniRead(PresetPath(n), "Meta", "Name", "") : ""
    return (Trim(name) != "") ? Trim(name) : "Preset " n
}

; One simple setting (SETTINGS_SCHEMA) of any preset, without loading it
PresetSetting(presetNum, name) {
    if (presetNum = AppConfig.ActivePreset)
        return ConfigGet(name)
    for row in SETTINGS_SCHEMA {
        if (row[3] = name) {
            defValue := DefaultConfig().%name%
            return FromIni(IniRead(PresetPath(presetNum), row[1], row[2], ToIni(defValue, row[4])), row[4], defValue)
        }
    }
}

; A name typed by the player: one line, no "[" / "]" (ini), PRESET_NAME_MAX long
CleanPresetName(name) {
    name := Trim(RegExReplace(name, "[\r\n\t\[\]]", " "))
    return SubStr(RegExReplace(name, " {2,}", " "), 1, PRESET_NAME_MAX)
}

SavePresetNumbers(numbers) {
    try DirCreate(SETTINGS_DIR)
    IniWrite(ToIni(numbers, "list"), ACTIVE_INI, "Meta", "Presets")
}

; New preset: the next free number; copy = a copy of the current one (save it
; first). Returns its number (the caller loads it).
AddPreset(copy := false) {
    numbers := PresetNumbers()
    n := numbers[numbers.Length] + 1
    if (copy && FileExist(PresetPath()))
        FileCopy(PresetPath(), PresetPath(n), true)
    numbers.Push(n)
    SavePresetNumbers(numbers)
    return n
}

; Deletes a preset: its file goes to the Recycle Bin. Returns the preset to
; load next (the one before it, else the next one). Throws for the last one.
DeletePreset(presetNum) {
    numbers := PresetNumbers()
    if (numbers.Length <= 1)
        throw Error("This is the only preset: it cannot be deleted.")
    path := PresetPath(presetNum)
    if FileExist(path)
        FileRecycle(path)
    kept := [], next := 0
    for i, n in numbers {
        if (n = presetNum) {
            next := (i > 1) ? numbers[i - 1] : numbers[i + 1]
            continue
        }
        kept.Push(n)
    }
    SavePresetNumbers(kept)
    return next ? next : kept[1]
}

; Spawn setups of the Maps tab: in the preset file, one [Map.<map key>]
; section per changed map (09/12/2026; [Meta] MapsInside=1). Before, they
; were in maps.ini (shared by every preset), then for a few hours in mapsN.ini:
; moved once into the preset (mapsN.ini if there, else a copy of maps.ini),
; mapsN.ini is then deleted. maps.ini is kept (a new preset starts with it).
MoveMapsIntoPreset(presetNum) {
    path := PresetPath(presetNum)
    if (FileExist(path) && IniRead(path, "Meta", "MapsInside", "") = "1")
        return
    own := SETTINGS_DIR "\maps" presetNum ".ini"
    source := FileExist(own) ? own : FileExist(SHARED_MAPS_INI) ? SHARED_MAPS_INI : ""
    try {
        if (source != "") {
            for section in StrSplit(IniRead(source), "`n") {
                if (section != "")
                    IniWrite(IniRead(source, section), path, MAP_SECTION section)
            }
        }
        IniWrite("1", path, "Meta", "MapsInside")
        if (source = own)
            FileDelete(own)
    } catch as e {
        try AddToLog("Map setups of Preset " presetNum " not moved into " path ": " e.Message)
    }
}

InitSettings() {
    try DirCreate(SETTINGS_DIR)
    global AppConfig := DefaultConfig()  ; again: the Play options need INFINITE_STAGES (Navigation.ahk)
    numbers := PresetNumbers()
    for n in numbers {
        if FileExist(PresetPath(n))
            MoveMapsIntoPreset(n)
    }
    preset := IniRead(ACTIVE_INI, "Meta", "ActivePreset", 1)
    known := false
    for n in numbers
        known := known || (IsInteger(preset) && n = Integer(preset))
    preset := known ? Integer(preset) : numbers[1]
    MovePartyIntoPresets(numbers, preset)

    if FileExist(PresetPath(preset)) {
        LoadPreset(preset)
    } else {
        AppConfig.ActivePreset := preset
        if FileExist(LEGACY_CONFIG)
            ImportLegacyConfig(LEGACY_CONFIG)   ; first launch: migrate the v1.7 config.txt
        SavePreset()
    }
}

; Before 28/12/2026 one party for every preset (active.ini [Party]): its role goes to the
; preset shown, the others are Off; the players, the wait and the Server ID to all of them
MovePartyIntoPresets(numbers, shown) {
    if ((old := IniRead(ACTIVE_INI, "Party", , "")) = "")
        return
    try {
        for n in numbers {
            path := PresetPath(n)
            if (!FileExist(path) || IniRead(path, "Party", "Role", "") != "")
                continue
            for key in ["Players", "WaitMin", "ServerID"]
                if ((value := IniRead(ACTIVE_INI, "Party", key, "")) != "")
                    IniWrite(value, path, "Party", key)
            IniWrite(n = shown ? IniRead(ACTIVE_INI, "Party", "Role", "Off") : "Off", path, "Party", "Role")
        }
        IniDelete(ACTIVE_INI, "Party")
    } catch as e {
        try AddToLog("Party not moved into the presets: " e.Message)
    }
}

; Saves a little later, so typing in a field doesn't rewrite the file each key
QueueSave() {
    if !loadingConfig
        SetTimer(SavePreset, -SAVE_DELAY_MS)
}

SavePreset(*) {
    if loadingConfig
        return
    path := PresetPath()
    try DirCreate(SETTINGS_DIR)
    if (IniRead(ACTIVE_INI, "Meta", "ActivePreset", "") != AppConfig.ActivePreset)
        IniWrite(AppConfig.ActivePreset, ACTIVE_INI, "Meta", "ActivePreset")
    ; only the parts that changed: writing all of them took 0.3 s of each Stop (30/12/2026)
    for section, lines in PresetSections()
        if (IniRead(path, section, , "") !== lines)
            IniWrite(lines, path, section)
}

; The current settings as .ini sections: section name -> "key=value`n..."
PresetSections() {
    sections := Map()
    AddLine(section, key, value) {
        sections[section] := (sections.Has(section) ? sections[section] "`n" : "") key "=" value
    }
    for row in SETTINGS_SCHEMA
        AddLine(row[1], row[2], ToIni(ConfigGet(row[3]), row[4]))
    for entry in MAP_SETTINGS {
        name := entry[1]
        for key, value in AppConfig.%name%
            AddLine(name, key, ToIni(value, entry[2]))
    }
    for slot, unit in AppConfig.Units {
        for field in UNIT_FIELDS
            AddLine("Unit" slot, field[1], ToIni(unit[field[1]], field[2]))
    }
    for key in TEAM_ROWS
        AddLine("DungeonUnits", key, TeamUnitLine(AppConfig.DungeonUnits[key]))
    AddLine("Meta", "Version", CONFIG_VERSION)
    AddLine("Meta", "MapsInside", 1)    ; map setups in [Map.*] sections (MoveMapsIntoPreset)
    return sections
}

; The slots with that role in the match, in slot order, without the ones that this room of the dungeon bans (Dungeon.ahk)
SlotsOf(option) {
    slots := []
    for slot, unit in TeamUnits()                       ; DungeonTeam.ahk
        if (unit["Enabled"] && unit["Option"] = option && !IsBannedSlot(slot))
            slots.Push(slot)
    return slots
}
; The same in the 6 slots of the Units tab
SlotsSetTo(option) {
    slots := []
    for slot, unit in AppConfig.Units
        if (unit["Enabled"] && unit["Option"] = option)
            slots.Push(slot)
    return slots
}

LoadPreset(presetNum) {
    global AppConfig, loadingConfig, customSetupList
    path := PresetPath(presetNum)
    customSetupList := 0                ; map setups of this preset: read again (MapSetups.ahk)
    isNew := !FileExist(path)
    MoveMapsIntoPreset(presetNum)       ; before any save of this preset
    AppConfig := DefaultConfig()
    AppConfig.ActivePreset := presetNum
    IniWrite(presetNum, ACTIVE_INI, "Meta", "ActivePreset")
    if isNew {
        SavePreset()
        return
    }

    loadingConfig := true
    for row in SETTINGS_SCHEMA {
        raw := IniRead(path, row[1], row[2], "`a")      ; `a = key missing -> keep default
        if (raw != "`a")
            ConfigSet(row[3], FromIni(raw, row[4], ConfigGet(row[3])))
        else if (row[3] = "BuffCurse2")                 ; before 25/12/2026: one curse for every Buffer
            AppConfig.BuffCurse2 := AppConfig.BuffCurse
    }
    if (AppConfig.SurvivalBoosts = "Near best wave")    ; its name before 25/12/2026
        AppConfig.SurvivalBoosts := "Best wave"
    if (AppConfig.PartyRole != "Host" && AppConfig.PartyRole != "Guest")
        AppConfig.PartyRole := "Off"
    AppConfig.PartyPlayers := Min(Max(AppConfig.PartyPlayers, 2), 6), AppConfig.PartyWaitMin := Min(Max(AppConfig.PartyWaitMin, 1), 240)
    for entry in MAP_SETTINGS {
        name := entry[1]
        values := AppConfig.%name%
        for key, defValue in values.Clone()
            values[key] := FromIni(IniRead(path, name, key, ToIni(defValue, entry[2])), entry[2], defValue)
    }
    for curse, deal in AppConfig.DungeonShrines.Clone() {
        if (IniRead(path, "DungeonShrines", curse, "") = "" && (raw := IniRead(path, "DungeonCurses", curse, "")) != "")      ; before 01/01/2027: a box
            deal := raw = "1" ? "Any treasure" : "Never"
        AppConfig.DungeonShrines[curse] := AlreadyInArray(SHRINE_DEALS, deal) ? deal : DefaultConfig().DungeonShrines[curse]
    }
    for slot, unit in AppConfig.Units {
        for field in UNIT_FIELDS
            unit[field[1]] := FromIni(IniRead(path, "Unit" slot, field[1], ToIni(unit[field[1]], field[2])), field[2], unit[field[1]])
    }
    lines := IniRead(path, "DungeonUnits", , "")
    loop parse lines, "`n"
        if ((at := InStr(A_LoopField, "=")) && AppConfig.DungeonUnits.Has(key := SubStr(A_LoopField, 1, at - 1)))
            ReadTeamUnit(AppConfig.DungeonUnits[key], SubStr(A_LoopField, at + 1))
    known := AppConfig.DungeonSlots.Length = 6
    for place in AppConfig.DungeonSlots
        known := known && AlreadyInArray(TEAM_PLACES, place)
    if !known
        AppConfig.DungeonSlots := DefaultConfig().DungeonSlots
    AppConfig.DungeonOrder := KnownRooms(AppConfig.DungeonOrder), AppConfig.DungeonTreasures := KnownOrder(AppConfig.DungeonTreasures, TREASURE_ORDER)

    ; Presets saved by the first v2 rewrite used a 0.08 tolerance -> exact again
    version := Integer(IniRead(path, "Meta", "Version", 1))
    if (version < 2)
        AppConfig.FindTextTolerance := 0
    ; Robust detection: on again by default (it was turned off in version 4)
    if (version < 5)
        AppConfig.RobustDetection := true
    ; Auto Ability: on by default again, turned on once in the saved presets
    ; (06/12/2026; it was turned off once on 05/12/2026, version 6). It can be
    ; unchecked in the General tab, that choice is kept.
    if (version < 7)
        AppConfig.AutoAbility := true
    ; Card order: cards no longer in textCards (old cards, removed on
    ; 07/12/2026) are dropped, new ones appended in the default order
    ; New cards sorted by SummerPearls (07/12/2026, version 8): the presets
    ; still had the first order of the new cards, set once to the new default
    ; "Stadium Fight" was the Climb mode until 14/12/2026 (version 9): now
    ; "Stadium Climb", "Stadium Fight" is the new Fight mode
    if (version < 9) {
        for key in ["Mode", "StopAt2HPMap", "NoKeysMap"] {
            if (AppConfig.HasOwnProp(key) && AppConfig.%key% = "Stadium Fight")
                AppConfig.%key% := STADIUM_CLIMB
        }
    }
    cards := KnownCards(version < 8 ? [] : AppConfig.CardPriority)
    cardsChanged := (ToIni(cards, "list") != ToIni(AppConfig.CardPriority, "list"))
    AppConfig.CardPriority := cards
    loadingConfig := false
    if cardsChanged
        QueueSave()                     ; the preset file loses the old cards too
}

ToIni(value, kind) {
    switch kind {
        case "bool":    return value ? 1 : 0
        case "intlist", "list":
            text := ""
            for i, item in value
                text .= (i > 1 ? "," : "") item
            return text
        default:        return value
    }
}

; Converts an .ini string back; keeps the default when the value is invalid
FromIni(raw, kind, defValue) {
    switch kind {
        case "bool":  return (raw = "1")
        case "int":   return IsInteger(raw) ? Integer(raw) : defValue
        case "float": return IsNumber(raw) ? Float(raw) : defValue
        case "list":  return (raw != "") ? StrSplit(raw, ",") : defValue
        case "intlist":
            parts := StrSplit(raw, ",")
            if (parts.Length != defValue.Length)
                return defValue
            result := []
            for part in parts {
                if !IsInteger(part)
                    return defValue
                result.Push(Integer(part))
            }
            return result
        default:      return raw
    }
}

; ==============================================================================
; Preset file (Export / Import buttons, 09/12/2026): a preset shared as a
; file, the same .ini as presetN.ini (settings + [Map.*] setups), UTF-16.
; The Discord webhook URL is never written in an exported file (anyone with it
; can post in the channel), nor the in-game team and the tab of the dungeon units
; (of this account's own lists), nor the party (the ID of somebody's own server); an import ignores those of the file and keeps the ones of the preset
; it replaces.
; ==============================================================================
global PRESET_SECRETS := Map("System", ["WebhookURL"], "Team", ["InGame", "DungeonTab"], "Party", ["Role", "Players", "WaitMin", "ServerID"])

; .ini file -> Map(section -> "key=value`n...") (empty map: no file / no section)
ReadIniSections(path) {
    sections := Map()
    if !FileExist(path)
        return sections
    for section in StrSplit(IniRead(path), "`n") {
        if (section != "")
            sections[section] := IniRead(path, section)
    }
    return sections
}

; Same sections without the secret lines (PRESET_SECRETS)
WithoutSecrets(sections) {
    for section, keys in PRESET_SECRETS {
        if !sections.Has(section)
            continue
        kept := ""
        for line in StrSplit(sections[section], "`n") {
            secret := false
            for key in keys
                secret := secret || (SubStr(line, 1, StrLen(key) + 1) = key "=")
            if !secret
                kept .= line "`n"
        }
        if (kept = "")
            sections.Delete(section)
        else
            sections[section] := RTrim(kept, "`n")
    }
    return sections
}

; Writes the saved preset presetNum (save it first) in file, without secrets
ExportPresetFile(file, presetNum := 0) {
    sections := WithoutSecrets(ReadIniSections(PresetPath(presetNum)))
    if !sections.Count
        throw Error("Preset " (presetNum ? presetNum : AppConfig.ActivePreset) " is not saved yet.")
    WriteIniSections(file, sections)
}

; Reads a preset file to import: its sections, without secrets. Throws a
; readable error when it is not a preset (nothing is changed then).
ReadPresetFile(file) {
    sections := ReadIniSections(file)
    if !(sections.Has("Meta") && (sections.Has("General") || sections.Has("System")))
        throw Error("This file is not a BeepBoop preset (no [Meta] / [General] section).")
    return WithoutSecrets(sections)
}

; Replaces preset presetNum (settings and map setups) with a preset file: the
; files only, the caller loads the preset again. Keeps that preset's secrets.
ImportPresetFile(file, presetNum) {
    sections := ReadPresetFile(file)    ; throws before anything is changed
    path := PresetPath(presetNum)
    kept := []
    for section, keys in PRESET_SECRETS {
        for key in keys {
            value := FileExist(path) ? IniRead(path, section, key, "") : ""
            if (value != "")
                kept.Push([section, key, value])
        }
    }
    WriteIniSections(path, sections)
    for entry in kept
        IniWrite(entry[3], path, entry[1], entry[2])
    IniWrite("1", path, "Meta", "MapsInside")   ; no [Map.*] in the file = default setups
    return sections
}

; Number of map setups in sections (ReadIniSections)
MapSectionCount(sections) {
    n := 0
    for section in sections
        n += (SubStr(section, 1, StrLen(MAP_SECTION)) = MAP_SECTION)
    return n
}

; Replaces a whole .ini file (UTF-16, like the preset files)
WriteIniSections(path, sections) {
    if FileExist(path)
        FileDelete(path)
    FileAppend("", path, "UTF-16")
    for section, lines in sections
        IniWrite(RTrim(lines, "`n"), path, section)
}

; ==============================================================================
; Import of a v1.7 config.txt
; ==============================================================================
ImportLegacyConfig(txtPath) {
    if !FileExist(txtPath)
        return false
    kv := Map()
    for line in StrSplit(FileRead(txtPath), "`n", "`r") {
        if (pos := InStr(line, "=")) > 1
            kv[Trim(SubStr(line, 1, pos - 1))] := Trim(SubStr(line, pos + 1))
    }
    HasKey(key) => kv.Has(key) && kv[key] != ""
    Flag(key) => kv[key] = "1"
    ; v1.7 saved dropdown indexes: returns list[index] or "" if invalid
    Pick(key, list) => (HasKey(key) && IsInteger(kv[key]) && kv[key] >= 1 && kv[key] <= list.Length) ? list[Integer(kv[key])] : ""

    if (mode := Pick("IdleMap", LEGACY_ACTIVITIES))
        AppConfig.Mode := mode
    if (activity := Pick("lowHpMap", LEGACY_ACTIVITIES))
        AppConfig.StopAt2HPMap := activity
    if (activity := Pick("NoKeysMap", LEGACY_ACTIVITIES))
        AppConfig.NoKeysMap := activity

    for pair in [["AutoAbility", "AutoAbility"], ["DoQuests", "DoQuests"], ["DoChallenges", "DoChallenges"],
                 ["UUPEnabled", "PriorityUpgrade"], ["UpgradeEqually", "UpgradeEqually"],
                 ["DungeonReplay", "ReplayDungeon"], ["AutoBuyKeys", "BuyKeys"], ["StopLowHp", "StopAt2HP"],
                 ["ChatEnabled", "SendChatEnabled"], ["WebhookEnabled", "WebhookEnabled"], ["DCIEnabled", "WebhookDisconnect"]] {
        if HasKey(pair[1]) {
            prop := pair[2]
            AppConfig.%prop% := Flag(pair[1])
        }
    }
    for pair in [["MessageToSend", "SendChatText"], ["WebhookURL", "WebhookURL"],
                 ["Hotkey1", "KeyAlign"], ["Hotkey2", "KeyStart"], ["Hotkey3", "KeyStop"]] {
        if HasKey(pair[1]) {
            prop := pair[2]
            AppConfig.%prop% := kv[pair[1]]
        }
    }

    ; Upgrade priority order (UnitPriorityOrder1..6 = "slot_X")
    order := []
    loop 6 {
        slot := HasKey("UnitPriorityOrder" A_Index) ? StrReplace(kv["UnitPriorityOrder" A_Index], "slot_") : ""
        if IsInteger(slot) && slot >= 1 && slot <= 6
            order.Push(Integer(slot))
    }
    if (order.Length = 6)
        AppConfig.UpgradeOrder := order

    ; Card priority (Card1..Card40): names no longer in textCards (old cards)
    ; are dropped, cards not in the saved list are appended at the end
    saved := []
    loop 40 {
        if HasKey("Card" A_Index)
            saved.Push(kv["Card" A_Index])
    }
    AppConfig.CardPriority := KnownCards(saved)

    ; Unit slots
    loop 6 {
        unit := AppConfig.Units[A_Index]
        if HasKey("Unit" A_Index)
            unit["Enabled"] := Flag("Unit" A_Index)
        if HasKey("Placement" A_Index) && IsInteger(kv["Placement" A_Index])
            unit["Count"] := Integer(kv["Placement" A_Index])
        if (value := Pick("UnitOption" A_Index, UNIT_OPTIONS))
            unit["Option"] := value
        if (value := Pick("UnitUpgrade" A_Index, UNIT_MAX_UPGRADES))   ; v1.7 "0" (no cap) = "max"
            unit["MaxUpgrade"] := value
        if (value := Pick("UnitTarget" A_Index, UNIT_TARGETS))
            unit["Target"] := value
    }

    ; Megumi / Mahoraga
    if (value := Pick("MahoragaForm", MEGUMI_FORMS))
        AppConfig.MegumiForm := value
    loop 3 {
        if (value := Pick("MahoragaPrio" A_Index, MEGUMI_ADAPTATIONS))
            ConfigSet("MegumiAdapt" A_Index, value)
    }
    return true
}

; ==============================================================================
; Activity names: "<Map> Legend Stage 1|2|3|1-2-3" (LEGEND_NAME), "<Raid>" or "<Raid> Act4" (RaidName), "Artifacts" / "Artifacts2",
; "<Stage> Infinite" or one of the names below.
; ==============================================================================
ActivitiesOf(category) {
    switch category {
        case "Dungeon":         return ["Dungeon"]
        case "Legend Stages":   return LEGEND_STAGE_MAPS
        case "Infinites":
            names := []
            for stage in INFINITE_STAGES
                names.Push(stage[1] " Infinite")
            return names
        case "Raids":           return RAID_MAPS
        case "Infinity Castle": return ["Infinity Castle"]
        case "Misty":           return ["Misty Village - Day", "Misty Village - Night", "Misty Village - Blood Moon", "Misty Tower"]
        case "Heaven's Stadium": return [STADIUM_CLIMB, STADIUM_FIGHT, STADIUM_SURVIVAL]
        case "Summer Event":    return ["Summer Event"]
        case "Portals":         return ["Shibuya Portal", "Deception Portal", "Noble Portal", "Eclipse Portal", "Puppet Portal", "Demon Leader's Portal",
                                        "Explosion Mage's Portal", "Restriction Portal", "Divine Treasure Portal", "Sky Portal", "Cursed Womb"]
        case "Artifacts":       return ["Artifacts"]
        default:                return ["Dungeon"]
    }
}

; Stages to choose for an activity of the window, "" = none
StageChoicesOf(category, activity := "") {
    list := (category = "Legend Stages") ? ["All"] : []
    switch category {
        case "Legend Stages":
            loop LegendStages(activity)
                list.Push(String(A_Index))
            return list
        case "Raids":
            loop RaidActs(activity)
                list.Push(String(A_Index))
            return list.Length > 1 ? list : ""
        case "Artifacts":     return ARTIFACT_STAGES
        default:              return ""
    }
}

BuildActivityName(category, activity := "", stage := "") {
    if (category = "Legend Stages") {
        if (activity = "")
            activity := LEGEND_STAGE_MAPS[1]
        return activity " Legend Stage " (IsInteger(stage) && stage <= LegendStages(activity) ? stage : LegendAll(activity))
    }
    if (category = "Raids") {
        if (activity = "")
            activity := RAID_MAPS[1]
        return RaidName(activity, IsInteger(stage) && stage <= RaidActs(activity) ? stage : 1)
    }
    if (category = "Artifacts")
        return (stage = "2") ? "Artifacts2" : "Artifacts"
    return (activity != "") ? activity : ActivitiesOf(category)[1]
}

; Returns {category, activity, stage} for an activity name
ParseActivityName(name) {
    if RegExMatch(name, LEGEND_NAME, &m)
        return { category: "Legend Stages", activity: m[1], stage: IsInteger(m[2]) ? m[2] : "All" }
    if IsObject(raid := ParseRaid(name))
        return { category: "Raids", activity: raid.map, stage: RaidActs(raid.map) > 1 ? String(raid.act) : "" }
    if (name = "Artifacts" || name = "Artifacts2")
        return { category: "Artifacts", activity: "Artifacts", stage: (name = "Artifacts2") ? "2" : "1" }
    for category in ACTIVITY_CATEGORIES {
        if (category = "Legend Stages" || category = "Raids" || category = "Artifacts")
            continue
        for activity in ActivitiesOf(category) {
            if (activity = name)
                return { category: category, activity: activity, stage: "" }
        }
    }
    return { category: "Dungeon", activity: "Dungeon", stage: "" }
}
