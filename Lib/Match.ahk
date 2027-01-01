; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Match.ahk - Lobby cycle, match start, spawn setups, end of match,
;                 reconnect & captcha
; ==============================================================================

#Requires AutoHotkey v2.0

global hasReconnect := false

; Replay / Find Match at the end of a match of the main activity (08/12/2026)
global playingMain    := false  ; the match was started by StartActivity (not a challenge / quest / keys task)
global lastStartSolo  := ""     ; set by PlaySolo(): true = solo (Replay), false = matchmaking (Find Match)
global lobbyHour      := -1     ; hour when the main activity was started from the lobby (Misty Village)
global lastLobbyTick  := A_TickCount   ; last lobby visit (quests are checked there)
global afterMatch     := "lobby"       ; what EndMatchIfOver() does next: lobby / replay (dungeon) / again
global REPLAY_WAIT     := 60000    ; ms: Replay clicked, longest wait for the next match
global FIND_MATCH_WAIT := 180000   ; ms: Find Match clicked (queue + teleport)
global QUESTS_LOBBY_EVERY := 3600000   ; ms: with quests ON, back to the lobby at least this often
; After Replay the loading screen only shows for a moment (11/12/2026): it is
; looked for every PLAY_AGAIN_POLL ms, the other checks every PLAY_AGAIN_SLOW ms.
; Not seen: the map is the one of the last match (lastMapKey, same setup).
global PLAY_AGAIN_POLL := 100
global SURVIVAL_REPLAY_STUCK := 4000   ; ms: Survival's Replay button still there this long after the click
global PLAY_AGAIN_SLOW := 500
global lastMapKey      := ""     ; map found at the start of the last match (PlayMatch)
; Back in the lobby during the start of a match (failed teleport, kicked out...):
; "Areas" seen twice LOBBY_CONFIRM_MS apart (BackInLobbyCheck, 11/12/2026)
global LOBBY_CONFIRM_MS := 1000

; The map name shows at the same time as the loading screen text: a few passes
; are enough (was 10 until 11/12/2026, then 3)
global MAP_FIND_TRIES   := 2    ; passes over MAP_INTROS before "Normal"
global MAP_FIND_LONGER  := 3000 ; ms: more passes while the loading screen shows and no name is read
global MAGIC_NAME_TOLS  := [0.1, 0.2]
global MAGIC_NAMES      := Map(  ; blue letters: the word "Hills", the whole "Magic Town" (MagicMapName)
    "MagicHills", "|<HillsBlue>4EBBFD-303028$100.000000T0DU3s00000000003y1z0Tk00003s00DUTwDw3z00000Tk01z1zkzsDy00003zU0Dy7z3zUzs0000Dy00zsTwDy3zU0000zs03zVzUzsDy00003zU0Dy3y3zUzs0000Dy00zs3UDy3zU0000zs03zU00zsDy00003zU0Dy003zUzs0000Dy00zs00Dy3zU0000zs03zU00zsDy00003zU0Dy1w3zUzs01zsDy00zsDsDy3zU0Tzwzs03zVzkzsDy03zzvzU0Dy7z3zUzs0TzzzzzzzsTwDy3zU1zzyzzzzzVzkzsDy0Dzzvzzzzy7z3zUzs0zsTDzzzzsTwDy3zU3z08zzzzzVzkzsDy0Dw03zzzzy7z3zUzs0Tw0DzzzzsTwDw3zU1zzUzs03zVzkzkDy07zzXzU0Dy7z3z0zs0Dzzjy00zsTwDw3zU0Tzyzs03zVzkzkDy00zzzzU0Dy7z3z0zs00zzzy00zsTwDy1zU00Tzzs03zVzkzw7zk007zzU0Dy7z1zwTzkT0Tzy00zsTw7zlzzXz3zzs03zVzkTz7zyDzzzzU0Dy7z1zwDztzzzzw00TsTw3zkTzXzzyTk01z0zU7z0zyDzztz007w3y0Dw0zkDzy1k00703U0000007zUU",
    "MagicTown", "|<MagicTownBlue>4EBBFD-303028$285.000000000000000003y00000000000000000000000000000C0000700000000000zk0000001zzzzz00000000000000007w0003y00000000007z0000000zzzzzw0000000000000001zk000zk0000000000zs0000007zzzzzk000000000000000Dz000Dy00000000007z0000000zzzzzy0000000000000001zs003zs0000000000Tk0000007zzzzzk000000000000000DzU00zz00000000003y0000000zzzzzy0000000000000001zy007zs0000000000000000003zzzzzU000000000000000Dzs01zz000000000000000000000Tw000000000000000001zzU0Tzs000000000000000000003z000000000000000000Dzw07zz000000000000000000000Ts000000000000000001zzk0zzs000000000000000000003z000000000000000000Dzz0Dzz00C0w00S1s1s00Ts00000Ts001zU07U0k0S0S0w01zzw3zzs0DwTk0TwTkTk0Tzs00003z000zzU3y0TU7w7wTw0DzzUzzz07zvz07zry7y07zzU0000Ts00Tzy0zk7y0zlzbzk1zzy7zzs1zzzs1zzzkzs1zzy00003z007zzw7z0zkDyDzzz0Dzztzzz0Tzzz0Tzzy7z0Tzzk0000Ts01zzzkzs7y1zlzzzw1zrzzyzs7zzzs7zzzkzs7zzy00003z00Tzzy3z1zsDwDzzzkDyTzzbz1zzzz1zzzy7z1zzzk0000Ts07zzzsTwDz3zVzzzz1znzzszsDzzzsDzzzkzsDzzw00003z00zzzzVzXzwTwDzzzsDyDzz7z3zxzz3zszy7z3zsTU0000Ts0DzVzwDwTzXz1zzzzVzkzzkzsTy3zsTw3zkzsTy1s00003z01zk3zVznzwzsDz0zwDy3zw7z3zUDz3z0Dy7z3zU000000Ts0Dy0Dw7yzzry1zk3zVzkTz0zsTs0zsTs0zkzsTs0000003z01zU1zkzzzzzkDy0DwDy1zs7z3z07z3z07y7z3z0000000Ts0Dw0Dy3zzzzw1zk1zVzk7y0zsTs0zsTs0zkzsTs0000003z01zU1zkTzzzzUDy0DwDy0TU7z3z07z3z0Dy7z3z0000000Ts0Dw0Dy3zzzzw1zk1zVzk1s0zsTw1zsTw3zkzsTw0000003z01zk1zUDztzz0Dy0DwDy0007z3zkTz3zszy7z3zkD00000Ts0Dy0Tw1zzDzs1zk1zVzk000zsTzjzsDzzzkzsTzzw00003z01zwDzU7ztzy0Dy0DwDy0007z1zzzz1zzzy7z1zzzk0000Ts07zzzw0zy7zk1zk1zVzk000zsDzzzs7zzzkzsDzzy00003z00zzzz03zkzy0Dy0DwDy0007z0zzzz0Tzzy7z0zzzk0000Ts03zzzk0Ty7zU1zk1zVzk000zs3zzzs1zzzkzs3zzy00003z00Dzzy03zUTw0Dy0DwDy0007y0Dzzz07zzy7z0Dzzk0000Ts00zzzU0Dw3z01zk1zVzU000zk0zzTs0Twzkzk0Tzs00003z003zzk01z0Ds0Dw0Dw7w0003y01zny00S7y3y00zy00000Ds007zw007s0y00zU1zUC00007001k7U000zkD000w000000w000Dy000A03003k03k0000000000000007y0000000000000000000000000000004")
global MAP_ROBUST_EVERY := 2    ; pass 2 uses Robust detection (when ON), pass 1 is exact

; Map intro text -> spawn setup key. Order matters (same order as v1.7).
global MAP_INTROS := [
    { key: "AntKingdom",      pattern: AntKingdom,      region: [50, 100, 400, 160] },
    { key: "MagicHills",      pattern: MagicHills,      region: [50, 100, 500, 180] },
    { key: "SnowyTown",       pattern: SnowyTown,       region: [50, 100, 500, 180] },
    { key: "MountainTemple",  pattern: MountainTemple,  region: [50, 100, 400, 160] },
    { key: "SandVillage",     pattern: SandVillage,     region: [50, 100, 400, 160] },
    ; "Haunted Academy (Summer)": before HauntedAcademy, whose picture also
    ; matches this title. Its spawn is the other way round (MIRRORED_MAPS).
    { key: "HauntedAcademySummer", pattern: HauntedAcademySummer, region: [50, 105, 760, 180] },
    { key: "HauntedAcademy",  pattern: HauntedAcademy,  region: [50, 100, 500, 160] },
    { key: "MagicTown",       pattern: MagicTown,       region: [50, 90, 500, 180] },
    { key: "SpaceCenter",     pattern: SpaceCenter,     region: [50, 100, 500, 180] },
    { key: "ShibuyaDistrict", pattern: ShibuyaDistrict, region: [50, 100, 250, 160] },
    { key: "CursedFestival",  pattern: CursedFestival,  region: [50, 100, 500, 160] },
    { key: "HellishCity",     pattern: HellishCity,     region: [50, 100, 400, 160] },
    { key: "SkyIsland",       pattern: SkyIsland,       region: R_MAP_NAME },
    { key: "SkyAircraft",     pattern: SkyAircraft,     region: R_MAP_NAME },
    { key: "NightmareTrain",  pattern: NightmareTrain,  region: R_MAP_NAME },
    ; v2.0a: "Travelling to..." names of the infinite maps; found early, MapFinder stops
    ; instead of trying 15 times.
    { key: "PlanetGreenie",   pattern: PlanetGreenie,   region: R_MAP_INTRO },
    { key: "WalledCity",      pattern: WalledCity,      region: R_MAP_INTRO },
    { key: "NavyBay",         pattern: NavyBay,         region: R_MAP_INTRO },
    { key: "FiendCity",       pattern: FiendCity,       region: R_MAP_INTRO },
    { key: "SpiritWorld",     pattern: SpiritWorld,     region: R_MAP_INTRO },
    { key: "AlienSpaceship",  pattern: AlienSpaceship,  region: R_MAP_INTRO },
    { key: "FabledKingdom",   pattern: FabledKingdom,   region: R_MAP_INTRO },
    { key: "RuinedCity",      pattern: RuinedCity,      region: R_MAP_INTRO },
    { key: "VirtualDungeon",  pattern: VirtualDungeon,  region: R_MAP_INTRO },
    { key: "SnowyKingdom",    pattern: SnowyKingdom,    region: R_MAP_INTRO },
    { key: "DungeonThrone",   pattern: DungeonThrone,   region: R_MAP_INTRO },
    { key: "RainVillage",     pattern: RainVillage,     region: R_MAP_INTRO },
    { key: "PuppetIsland",    pattern: PuppetIsland,    region: R_MAP_INTRO },
    { key: "HauntedMansion",  pattern: HauntedMansion,  region: R_MAP_INTRO },
    { key: "StrangeTown",     pattern: StrangeTown,     region: R_MAP_INTRO },
    { key: "StormHideout",    pattern: StormHideout,    region: R_MAP_INTRO },
    { key: "OtherwordlyPlane", pattern: OtherwordlyPlane, region: R_MAP_INTRO },
    { key: "SacredPlanet",    pattern: SacredPlanet,    region: R_MAP_INTRO },
    { key: "AssassinPark",    pattern: AssassinPark,    region: R_MAP_INTRO },
    { key: "AdventurerTown",  pattern: AdventurerTown,  region: R_MAP_INTRO },
    { key: "FutureCity",      pattern: FutureCity,      region: R_MAP_INTRO },
    { key: "SpiritTown",      pattern: SpiritTown,      region: R_MAP_INTRO },
    { key: "LotusGarden",     pattern: LotusGarden,     region: R_MAP_INTRO },
    ; Heaven's Stadium (13/12/2026): units around the star where the player
    ; spawns (Lib/Stadium.ahk); setup: a step onto the star (SPAWN_SETUPS)
    { key: "HeavensStadium",  pattern: HeavensStadium,  region: R_MAP_INTRO },
    ; Same title for Day and Night: the setup is chosen with the activity
    ; (MISTY_SETUP_KEYS, SetupKeyFor)
    { key: "MistyVillage",    pattern: MistyVillage,    region: R_MAP_INTRO }
]

; Misty: one setup per stage, chosen with the activity started in the lobby
; (currentActivity, Navigation.ahk), whatever map was found on the loading
; screen. These keys replace "MistyVillage" in the Maps tab (MapKeys).
global MISTY_SETUP_KEYS := ["MistyVillageDay", "MistyVillageNight", "MistyVillageBloodMoon", "MistyTower"]

SetupKeyFor(mapKey) {
    for key in MISTY_SETUP_KEYS {
        if (currentActivity = key)
            return key
    }
    return mapKey
}

; Walk of the v1.7 Misty Night / Misty Tower (was played after the normal spawn
; setup): default setup of Misty Blood Moon and Misty Tower (author's maps.ini)
global MISTY_SPAWN_KEYS := ["shift up", "d up", "w up", "shift down", 100, "d down", 1200,
                            "w down", 1800, "d up", "w up", "shift up"]

global SKY_WALK_SIDE := ["s down", 36, "lshift down", 2306, "d down", 40, "s up", 3607, "w down", 21, "d up", 354, "w up", 32, "lshift up"]

; Default spawn setups, changed per map in the Maps tab (Lib/MapSetups.ahk).
; Since 08/12/2026: the setups of the author's maps.ini (camera turned with the
; minimap arrow, then the keys), instead of the v1.7 color setups. Updated
; 09/12/2026 (Spirit Town, Misty stages: Blood Moon and Tower = MISTY_SPAWN_KEYS,
; Day and Night = normal spawn setup).
; camera: { arrow: "top" } = Left / Right until the minimap arrow points up
; (Lib/MinimapArrow.ahk); { region, colors, variation } = Left arrow until a
; color is seen. keys: see PlayKeys() in Core.ahk.
global SPAWN_SETUPS := Map(
    "AntKingdom", {
        camera: { arrow: "top" },
        keys: ["lshift down", 7, "a down", 180, "s down", 1209, "a up", 520, "a down", 1620, "s up", 195,
               "w down", 2188, "a up", 561, "a down", 507, "w up", 801, "lshift up", 5, "a up"]
    },
    "MagicHills", {
        camera: { arrow: "top" },
        keys: ["lshift down", "a down", 601, "w down", 773, "w up", 277, "w down", 173, "w up", 691, "s down",
               568, "s up", 133, "s down", 153, "s up", 127, "s down", 787, "s up", 1908, "w down", 320,
               "a up", 87, "a down", 67, "a up", 627, "a down", 707, "w up", 589, "w down", 1239, "w up", 514,
               "s down", 3431, "lshift up", 26, "a up", 14, "lshift down", 39, "lshift up", 134, "s up"]
    },
    "SnowyTown", {
        camera: { arrow: "top" },
        keys: ["d down", 19, "lshift down", 300, "space down", 280, "space up", 2168, "space down", 321,
               "space up", 1321, "w down", 594, "w up", 6, "d up", 8, "lshift up"]
    },
    "MountainTemple", {
        camera: { arrow: "top" },
        keys: ["s down", 1500, "s up"]
    },
    "SandVillage", {
        camera: { arrow: "top" },
        keys: ["s down", 50, "space down", 4000, "s up", 50, "space up", 300, "d down", 600, "d up"]
    },
    "HauntedAcademy", {
        camera: { arrow: "top" },
        keys: ["d up", 100, "d down", 4000, "d up"]
    },
    "MagicTown", {
        camera: { arrow: "top" },
        keys: ["d up", 50, "s up", 50, "d down", 2500, "d up", 100, "s down", 1200, "s up", 150, "d down",
               5000, "d up", 100]
    },
    "SpaceCenter", {
        camera: { arrow: "top" },
        keys: ["s down", 48, "lshift down", 833, "a down", 1296, "a up", 66, "lshift up", 101, "s up"]
    },
    "ShibuyaDistrict", {
        camera: { arrow: "top" },
        keys: ["a down", 50, "lshift down", 375, "w down", 850, "w up", 225, "a up", 12, "lshift up"]
    },
    "CursedFestival", {
        camera: { arrow: "top" },
        keys: ["a up", 50, "a down", 1300, "a up", 50]
    },
    "HellishCity", {
        camera: { arrow: "top" },
        keys: ["lshift down", 17, "a down", 468, "s down", 1221, "a up", 288, "a down", 154, "s up", 653,
               "w down", 535, "w up", 414, "a up", 18, "lshift up"]
    },
    "SkyIsland", {
        camera: { arrow: "top" },
        keys: ["w up", 50, "a up", 100, "w down", 7500, "w up", 100, "a down", 6500, "a up", 50]
    },
    ; its 1 and 2 path sorts (MapPaths.ahk): recorded by the user, 29/12/2026
    "SkyIslandGreen",     { camera: { arrow: "top" }, keys: SKY_WALK_SIDE },
    "SkyIslandBlue",      { camera: { arrow: "top" }, keys: SKY_WALK_SIDE },
    "SkyIslandGreenBlue", { camera: { arrow: "top" }, keys: SKY_WALK_SIDE },
    "SkyIslandRed",       { camera: { arrow: "top" }, keys: ["s down", 26, "lshift down", 2314, "lshift up", 14, "s up"] },
    "SkyIslandBlueRed",   { camera: { arrow: "top" }, keys: ["w down", 50, "lshift down", 2658, "lshift up", 8, "w up"] },
    "SkyIslandGreenRed",  { camera: { arrow: "top" },
        keys: ["lshift down", 50, "w down", 94, "w up", 27, "a down", 253, "a up", 50, "lshift up"] },
    "SkyAircraft", {
        camera: { arrow: "top" },
        keys: ["lshift down", "s down", 93, "d down", 766, "d up", 14, "s up", 13, "lshift up"]
    },
    "NightmareTrain", {
        camera: { arrow: "top" },
        keys: ["lshift down", "a down", 3038, "space down", 386, "space up", 1487, "s down", 750, "s up", 200,
               "a up", 11, "lshift up"]
    },
    "PlanetGreenie", {
        camera: { arrow: "top" },
        keys: []
    },
    "WalledCity", {
        camera: { arrow: "top" },
        keys: ["lshift down", 353, "s down", 702, "s up", 12, "a down", 1195, "w down", 12, "a up", 250,
               "w up", 313, "lshift up"]
    },
    "NavyBay", {                           ; 13/12/2026: keys of the user's preset 1 (before: camera only)
        camera: { arrow: "top" },
        keys: ["lshift down", 20, "w down", 22, "d down", 250, "d up", 6, "w up", 47, "lshift up"]
    },
    "FiendCity", {
        camera: { arrow: "top" },
        keys: ["lshift down", 6, "s down", 715, "d down", 59, "d up", 1183, "a down", 520, "s up", 299,
               "a up", 267, "lshift up"]
    },
    "SpiritWorld", {
        camera: { arrow: "top" },
        keys: ["w down", 50, "lshift down", 100, "d down", 1862, "w up", 938, "w down", 612, "d up", 552,
               "a down", 1986, "a up", 400, "w up", 12, "lshift up"]
    },
    "AlienSpaceship", {
        camera: { arrow: "top" },
        keys: ["lshift down", "a down", 348, "w down", 554, "w up", 313, "w down", 88, "a up", 560, "a down",
               14, "w up", 200, "a up", 50, "lshift up"]
    },
    "FabledKingdom", {
        camera: { arrow: "top" },
        keys: ["s down", 19, "lshift down", 607, "space down", 270, "space up", 345, "space down", 213,
               "space up", 913, "space down", 226, "space up", 503, "a down", 4, "s up", 349, "a up", 50,
               "lshift up"]
    },
    "RuinedCity", {
        camera: { arrow: "top" },
        keys: ["w down", 15, "lshift down", 92, "d down", 307, "w up", 2055, "w down", 150, "w up", 100,
               "d up", 168, "lshift up"]
    },
    "VirtualDungeon", {
        camera: { arrow: "top" },
        keys: ["lshift down", 38, "d down", 762, "w down", 165, "w up", 87, "lshift up", 2, "d up"]
    },
    "SnowyKingdom", {
        camera: { arrow: "top" },
        keys: ["w down", 40, "lshift down", 155, "d down", 362, "d up", 692, "d down", 2175, "d up", 387,
               "w up", 13, "lshift up"]
    },
    "DungeonThrone", {
        camera: { arrow: "top" },
        keys: ["s down", 40, "lshift down", 2302, "d down", 27, "s up", 299, "d up", 307, "lshift up"]
    },
    "RainVillage", {
        camera: { arrow: "top" },
        keys: []
    },
    "PuppetIsland", {
        camera: { arrow: "top" },
        keys: ["w down", 25, "lshift down", 1250, "a down", 537, "lshift up", 1, "w up", 13, "a up"]
    },
    "HauntedMansion", {
        camera: { arrow: "top" },
        keys: ["d down", 5, "lshift down", 630, "s down", 73, "d up", 1960, "a down", 140, "s up", 46, "a up",
               34, "lshift up"]
    },
    "StrangeTown", {
        camera: { arrow: "top" },
        keys: ["lshift down", 347, "d down", 940, "s down", 48, "d up", 240, "s up", 414, "lshift up"]
    },
    "StormHideout", {
        camera: { arrow: "top" },
        keys: ["w down", 46, "lshift down", 968, "a down", 513, "w up", 214, "w down", 440, "a up", 288,
               "d down", 527, "w up", 501, "w down", 313, "d up", 66, "d down", 315, "w up", 240, "d up", 46,
               "s down", 107, "s up", 328, "lshift up"]
    },
    "OtherwordlyPlane", {
        camera: { arrow: "top" },
        keys: ["s down", 40, "lshift down", 233, "a down", 315, "a up", 600, "a down", 213, "s up", 1282,
               "s down", 133, "a up", 2015, "a down", 433, "s up", 114, "s down", 527, "a up", 555, "d down",
               259, "s up", 854, "s down", 734, "d up", 635, "a down", 639, "s up", 348, "s down", 334,
               "a up", "s up", 13, "lshift up"]
    },
    "SacredPlanet", {
        camera: { arrow: "top" },
        keys: ["lshift down", 8, "w down", 580, "a down", 661, "a up", 467, "a down", 540, "w up", 100,
               "a up", 22, "lshift up"]
    },
    "AssassinPark", {
        camera: { arrow: "top" },
        keys: ["w down", 19, "lshift down", 533, "a down", 21, "w up", 1000, "lshift up", "a up"]
    },
    "AdventurerTown", {
        camera: { arrow: "top" },
        keys: ["d down", 63, "lshift down", 12, "w down", 839, "d up", 1150, "d down", 174, "w up", 862,
               "w down", 200, "d up", 500, "d down", 264, "d up", 499, "lshift up", 12, "w up"]
    },
    "FutureCity", {
        camera: { arrow: "top" },
        keys: ["w down", 50, "lshift down", 4136, "lshift up", 14, "w up"]
    },
    "SpiritTown", {
        camera: { arrow: "top" },
        keys: ["s down", 62, "lshift down", 762, "a down", 925, "s up", 1464, "s down", 350, "s up", 11,
               "a up", 25, "lshift up"]
    },
    "LotusGarden", {
        camera: { arrow: "top" },
        keys: ["w down", 40, "lshift down", 6750, "a down", 127, "a up", 420, "lshift up", 14, "w up"]
    },
    ; Curse of the Rift, after the portal (DungeonRift.ahk): recorded by the user, 01/01/2027
    "LotusGardenRift", {
        camera: { arrow: "top" },
        keys: ["w down", 34, "lshift down", 3522, "a down", 53, "w up", 659, "a up", 62, "lshift up"]
    },
    "AdventurerTownRift", {
        camera: { arrow: "top" },
        keys: ["lshift down", "w down", 47, "d down", 713, "d up", 708, "a down", 20, "w up", 174, "a up", 33, "lshift up"]
    },
    "HauntedAcademyRift", {
        camera: { arrow: "top" },
        keys: ["w down", 26, "lshift down", 1842, "a down", 192, "a up", 1302, "d down", 619, "d up", 134, "w up", 13, "lshift up"]
    },
    "WalledCityRift", {
        camera: { arrow: "top" },
        keys: ["w down", 26, "lshift down", 340, "d down", 60, "w up", 1181, "d up", 21, "w down", 75, "w up", 7, "lshift up"]
    },
    "MistyVillageBloodMoon", {
        camera: "",
        keys: MISTY_SPAWN_KEYS
    },
    "MistyTower", {
        camera: "",
        keys: MISTY_SPAWN_KEYS
    },
    ; 14/12/2026 (user): the player in the very middle of the star, no picture
    ; search. After "Teleport back to Spawn" he is a bit up-right of it (capture
    ; 13/12 14:28: star ~23 px left and ~23 px under him, 12 px under him when in
    ; the middle on the user's captures of 14/12): a short step down-left.
    ; The camera follows him: the star moves on screen. After the TP he is
    ; ~20 px right of the star and ~12 px too high (user's capture 12:16: in
    ; the middle). 14/12, 3 matches: S moved him down (~0.11 px/ms after
    ; ~50 ms) but A never moved him left: the macro's A was not the A key for
    ; Roblox (keyboard layout, see GameKey in Core.ahk; the user's own A moves
    ; him). 14/12 16:30: the user's own setup (recorded in the Maps tab of his
    ; preset 5, it works) is now the default: Shift held, A and S together.
    "HeavensStadium", {                    ; always this one: not in the Maps tab (LOCKED_SETUPS)
        camera: "",
        keys: ["lshift down", 63, "a down", "s down", 150, "a up", 37, "s up", 50, "lshift up"]
    }
)

; Maps whose spawn is the other way round from another map: without a setup of
; their own (Maps tab), they use the setup of that map (its Maps tab setup if
; changed there) with the movement keys swapped: a <-> d, w <-> s
; (MirroredSetup(), Lib/MapSetups.ahk). Same camera step.
global MIRRORED_MAPS := Map(
    "HauntedAcademySummer", "HauntedAcademy"
)
global MIRROR_KEYS := Map("a", "d", "d", "a", "w", "s", "s", "w")

; ==============================================================================
; Lobby cycle (v1.7 GoToRaids)
; ==============================================================================
LobbyCycle() {
    global lastLobbyTick, playingMain, lastStartSolo, lobbyHour
    CheckDamageTab()
    CheckChatBox()
    if survivalPopupDue
        CloseSurvivalPopup(SURVIVAL_POPUP_WAIT)                          ; back from a Survival: it is coming (SurvivalWaves.ahk)
    CloseGameWindows(PlaysInfinite() ? INF_POPUP_WAIT : 0)               ; the last match was an infinite: it is coming
    CloseHolidayCalendar()
    PassClickToContinue()
    CheckScheduledTasks()
    PlaylistAdvance()                     ; playlist: the next preset when this one is done (Lib/Playlist.ahk)
    ; Heaven's Stadium lobby: back to the main lobby when another activity,
    ; a task or the quests need it (Elevator > Leave Stadium, Lib/Stadium.ahk)
    if (InStadium() && !PartyGuest() && StadiumNeedsMainLobby())
        LeaveStadium()
    EquipPresetTeam()                     ; the preset's in-game team (Lib/Teams.ahk)
    if PartyGuest() {                     ; the host starts the matches (Lib/Party.ahk)
        GuestWait(), PlayMatch()
        return
    }
    stadium := InStadium()
    if !stadium
        lastLobbyTick := A_TickCount      ; main lobby visit (quests checked here)
    if (AppConfig.DoQuests && !stadium)
        CheckQuests()
    stadium ? PartyInStadium() : PartyGather()        ; host of a party: everybody there first (Lib/Party.ahk)

    task := ""
    loop {
        if IsLoadingScreen()
            break
        if Seen(LoadingScreen, R_WAITING_ROOM) || Seen(LoadingScreen2) {
            AddToLog("Found Waiting Room, stopping loop")
            break
        }
        CloseGameWindows()
        if Seen(MatchmakingQueue) {
            AddToLog("Entered queue, stopping loop")
            break
        }
        if IsVoteStartVisible() {
            AddToLog("Found VoteStart, stopping loop")
            break
        }
        if PlaylistDue()                         ; its minutes passed without a match to play
            throw MatchOver("start")
        if Seen(ClaimText) {                     ; daily reward
            ClickWait(400, 390, 300)
            PassClickToContinue(2000)
        }
        CloseHolidayCalendar()
        FindWeeklyPopUp()                        ; "Don't Miss Out!" (Navigation.ahk)
        PassClickToContinue()                    ; an item screen left over (17/12: stuck on a Star Remnant)
        if Seen(ChatOpenCheck, R_CHAT_OPEN) {
            AddToLog("Turned Chat off.")
            BetterClick(137, 32)
        }

        ; A pending task (challenge / buy keys / infinite quest) has priority.
        ; The same task is retried until we load in; "buykeys" runs only once.
        ; Still in Heaven's Stadium (Leave Stadium failed): the Stadium mode
        ; chosen (Climb when another activity is chosen)
        if (stadium := InStadium()) {
            if StadiumNeedsMainLobby()
                AddToLog("Still in Heaven's Stadium: Stadium Climb for now")
            playingMain := true, lastStartSolo := "", lobbyHour := Integer(A_Hour)
            StartActivity(IsStadiumMode(CurrentMode()) ? CurrentMode() : STADIUM_CLIMB)
        } else if (toDoList.Length > 0 || (task != "" && task != "buykeys")) {
            if (task = "" || task = "buykeys")
                task := toDoList.Pop()
            playingMain := false
            RunTask(task)
        } else {
            playingMain := true, lastStartSolo := "", lobbyHour := Integer(A_Hour)
            StartActivity(CurrentMode())
        }
        ; not for the Stadium: its teleport to the Stadium lobby has a loading
        ; screen too, and the Stadium start waits by itself (Lib/Stadium.ahk)
        if !(stadium || (playingMain && IsStadiumMode(CurrentMode()))) && WaitMatchStart()
            break
        Reconnect()
    }
    PlayMatch()
}

; After a start from the lobby (user 21/12/2026): the loading screen is
; short and came while the loop started the activity again (Legend Stage,
; Summer Event, Dungeon). Watched without a pause for START_WAIT_MS: loading
; screen, vote, waiting room or matchmaking queue = the match is starting.
global START_WAIT_MS   := 12000
global START_WAIT_POLL := 100
WaitMatchStart() {
    end := A_TickCount + START_WAIT_MS
    loop {
        if IsLoadingScreen() || IsVoteStartVisible() {
            AddToLog("Loading screen / vote seen after the start")
            return true
        }
        if Seen(MatchmakingQueue) {
            AddToLog("Entered queue")
            return true
        }
        if Seen(LoadingScreen, R_WAITING_ROOM) || Seen(LoadingScreen2) {
            AddToLog("Found Waiting Room")
            return true
        }
        if CloseGameWindows()                    ; the start was made under it: again at once
            return false
        if (A_TickCount >= end)
            return false
        Sleep(START_WAIT_POLL)
    }
}

; "Infinite Mode Disconnect Detected!": the lobby opens it after an infinite left before its end
; (Return to Lobby > Leave, or a disconnection); the gems of the waves played are given already.
; It covers Areas > Play: the way to the next match was made three times for nothing until it was
; closed by hand (24/12/2026 15:35, Snapshot_20261224_153702). Its picture dated from before the
; new font of the game (10/12/2026): known by its shape now, whatever its text says.
global PT_INF_POPUP_X      := [552, 232]     ; its red cross
global PT_INF_POPUP_CLOSE  := [400, 343]     ; its green Close
global INF_POPUP_WAIT      := 8000           ; ms at most for it to come up, back from an infinite
global INF_POPUP_GONE_WAIT := 1500           ; ms for it to close after a click

; One green button in the middle, a red cross at the top right, dark around them (no point where
; our own mouse pointer is after a click)
InfiniteDisconnectSeen() {
    return ShowsColour("green", 335, 343) && ShowsColour("green", 465, 343) && ShowsColour("green", 352, 331) && ShowsColour("green", 448, 331)
        && ShowsColour("red", 536, 232) && ShowsColour("red", 567, 232)
        && ShowsColour("dark", 318, 343) && ShowsColour("dark", 482, 343) && ShowsColour("dark", 242, 343) && ShowsColour("dark", 558, 343)
        && ShowsColour("dark", 300, 369) && ShowsColour("dark", 500, 369) && ShowsColour("dark", 300, 236) && ShowsColour("dark", 500, 236)
}

; The windows a disconnection leaves in the lobby; true = one was closed
CloseGameWindows(waitMs := 0) {
    survival := CloseSurvivalPopup()
    return CloseInfiniteDisconnectPopup(waitMs) || survival
}

; Closes it (cross, then Close if it stays). waitMs: how long it is waited for; true = closed
CloseInfiniteDisconnectPopup(waitMs := 0) {
    if !WaitUntil(InfiniteDisconnectSeen, waitMs, 200)
        return false
    for pt in [PT_INF_POPUP_X, PT_INF_POPUP_CLOSE, PT_INF_POPUP_X] {
        ClickPoint(pt)
        if (gone := WaitUntil(() => !InfiniteDisconnectSeen(), INF_POPUP_GONE_WAIT))
            break
    }
    AddToLog("'Infinite Mode Disconnect' window " (gone ? "closed" : "still open"))
    return gone
}

; Holiday Calendar (event of 12/2026): pops up in the lobby when its daily
; reward is ready (after a reconnect too) and covers the middle of the screen.
; Claim, then wait for it to close; still open: one click outside the panel,
; and if that is not enough a capture in Debug (to see how it closes) and the
; macro goes on. Handled at most once per HOLIDAY_RETRY_MS (no Claim spam).
global HOLIDAY_CLOSE_WAIT := 3000          ; ms for the panel to close after Claim
global HOLIDAY_RETRY_MS   := 60000
global PT_OUTSIDE_POPUP   := [400, 80]     ; client: sky above the panel, nothing to click there
global HOLIDAY_ITEM_WAIT  := 6000          ; ms for the item received to come up after Claim (a Mythic shows late)

; "(Click anywhere to continue)" under an item received (calendar, daily
; reward, chests): one click on a neutral spot until it is gone. Waits up to
; waitMs for it to come up; 0 = only if it is there now. Returns the items passed.
; pt: the neutral spot; next: how long another item is waited for (-1: waitMs)
PassClickToContinue(waitMs := 0, pt := PT_REWARD_SKIP, next := -1) {
    passed := 0, t0 := A_TickCount
    loop {
        if Seen(ClickToContinueText) {
            if !passed
                AddToLog("Item received: click to continue")
            ClickWait(pt[1], pt[2], 400)
            passed++, t0 := A_TickCount          ; another item may follow
            if (passed >= 15)
                break
            continue
        }
        if (A_TickCount - t0 >= (passed && next >= 0 ? next : waitMs))
            break
        Sleep(150)
    }
    return passed
}

CloseHolidayCalendar() {
    static lastTry := -HOLIDAY_RETRY_MS
    if (A_TickCount - lastTry < HOLIDAY_RETRY_MS) || !Seen(HolidayCalendar, R_HOLIDAY_TITLE)
        return false
    lastTry := A_TickCount
    CalendarOpen() => Seen(HolidayCalendar, R_HOLIDAY_TITLE)
    if Seen(HolidayClaim, R_HOLIDAY_CLAIM, &x, &y) {
        AddToLog("Holiday Calendar: claiming the reward")
        ClickFound(x, y)
        ; the item received comes up: "(Click anywhere to continue)" (user
        ; 17/12: a Star Remnant stayed there, the macro was stuck)
        PassClickToContinue(HOLIDAY_ITEM_WAIT)
        if WaitUntil(() => !CalendarOpen(), HOLIDAY_CLOSE_WAIT, 200) {
            PassClickToContinue(1500)
            return true
        }
    }
    ClickWait(PT_OUTSIDE_POPUP[1], PT_OUTSIDE_POPUP[2], 500)
    if !CalendarOpen() {
        AddToLog("Holiday Calendar closed")
        return true
    }
    path := SaveDebugCapture("HolidayCalendar")
    AddToLog("Holiday Calendar still open" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; Waits to load in, detects the map, runs the spawn setup, then places units.
; replayMap: map of the last match (after Replay: same map), used when no
; loading screen was seen (loadingSeen) or its map name was not found.
PlayMatch(waitMs := 100000, replayMap := "", loadingSeen := false) {
    global lastMapKey, skySort, riftMatch, entranceDone, spotRun, guestInGame := false, leavingMatch := false
    if (replayMap = "")
        spotRun++                           ; maybe another map (SpotMemory.ahk)
    SurvivalWaveReset(), MatchWaveReset()
    if loadingSeen
        AddToLog("Found Loading Screen")
    else if WaitUntil(() => IsLoadingScreen() || IsVoteStartVisible(), waitMs)
        AddToLog("Found Loading Screen / Vote Start")
    if (PlaysDungeon() && dungeonRun.next)      ; it started while the macro did something else: the room is known all the same
        DungeonStarted()
    if (replayMap != "" && !loadingSeen) {
        mapKey := replayMap
        AddToLog("No loading screen after Replay: same setup as last match (" mapKey ")")
    } else {
        mapKey := MapFinder()
        if (mapKey = "Normal" && replayMap != "" && replayMap != "Normal") {
            AddToLog("Map name not seen after Replay: same setup as last match (" replayMap ")")
            mapKey := replayMap
        }
    }
    lastMapKey := mapKey, skySort := "", riftMatch := 0, entranceDone := ""
    BackInLobbyCheck("before loading in")
    LoadedLoop()
    StartedLoop(mapKey)
    TryPlacingUnits()
}

; Opens the map of the dungeon again at the end of a room
ReplayDungeon() {
    loop {
        if IsLoadingScreen() || IsVoteStartVisible()
            break
        if IsInLobby()
            throw MatchOver("lobby")
        if PixelSeen(COLOR_UPGRADE_MENU, 20, 350, 85, 380, 3)
            ClickPoint(PT_CLOSE_UPGRADE)
        AddToLog("Replaying Dungeon")
        ClickWait(PT_DUNGEON_IN_GAME[1], PT_DUNGEON_IN_GAME[2], 500)
        if DungeonMenu(true)                    ; the loading screen is there: read at once
            break
        Sleep(1000)
        Reconnect()
    }
    PlayMatch()
}

; v1.7 LobbyLoop (without the recursive call): wait until we are back in the lobby.
; Still in the match LEAVE_AGAIN_AFTER ms later (a click that was lost): left again
global leavingMatch := false          ; on the way to the lobby: "Leave party?" gets Leave, not Cancel (Party.ahk)
WaitForLobby() {
    global leavingMatch := true
    start := A_TickCount, away := AwayFromLobby()
    loop {
        CheckScheduledTasks()
        Sleep(1000)
        if PickPublicServer()
            start := A_TickCount
        else if LeaveWindowSeen()
            PressLeave()
        else
            ClickLobbyButton()
        if IsInLobby()
            break
        Reconnect()
        if (A_TickCount - start > LEAVE_AGAIN_AFTER && WaveTextSeen() && !LobbyButtonVisible()) {
            AddToLog("Still in the match after " LEAVE_AGAIN_AFTER // 1000 " s")
            TPtoLobby()
            start := A_TickCount
        }
        if away.TooLong()
            RelaunchStuck(away)
    }
    AddToLog("Returned to lobby, going back to raids")
}

; Not back in the lobby after LOBBY_STUCK_MS: something the macro does not know is on the screen
; (27/12/2026: 6 h 46 in front of a window). The log goes on meanwhile, so CheckStuck (Remote.ahk)
; sees nothing. A picture, a message on Discord, Roblox opened again (user 27/12/2026: yes).
global LOBBY_STUCK_MS   := 600000
global LOBBY_STUCK_STEP := 120000     ; ms counted at most between two looks: a pause, a locked session

class AwayFromLobby {
    ms := 0, last := A_TickCount, times := 0      ; times: RelaunchStuck called for it
    TooLong() {
        passed := A_TickCount
        this.ms += Min(passed - this.last, LOBBY_STUCK_STEP), this.last := passed
        if (this.ms < LOBBY_STUCK_MS)
            return false
        this.ms := 0                  ; the next one: as long again
        return true
    }
}

; Lobby reached with the new Roblox: back to the main loop. Else the caller goes on, and it comes again
; after LOBBY_STUCK_MS. "Restart the macro if it ... gets stuck" off (System tab): only told.
RelaunchStuck(away) {
    global hasReconnect, survivalPopupDue
    if WaitForScreen()                ; nothing can be seen: no reason to close Roblox
        return
    away.times++
    path := SaveDebugCapture("LobbyStuck", , true)
    text := "Not back in the lobby after " LOBBY_STUCK_MS // 60000 " min. " (remote.watchdog ? "Roblox is opened again." : "Check it.")
        . (path != "" ? "`nCapture: Debug\" RegExReplace(path, "^.*\\") : "")
    if (away.times <= 3 || !Mod(away.times, 6))                                ; a game that is down all night: not a message every 10 min
        RemoteNotify("⚠️ Stuck", text, true, true)
    else
        AddToLog("Stuck: " StrReplace(text, "`n", " "))
    if !remote.watchdog
        return
    if !RejoinGame() {
        AddToLog("Roblox opened again, but the lobby was not reached")
        return
    }
    AddToLog("Roblox opened again: in the lobby")
    hasReconnect := true, survivalPopupDue := StadiumPlaysSurvival()
    SafeWinActivate(RobloxWin())
    SnapGuiToRoblox()
    SyncZOrder(DllCall("GetForegroundWindow", "Ptr"))
    throw MatchOver("start")
}

; ==============================================================================
; Match start
; ==============================================================================
; 14 maps x 15 tries: Robust detection on every try was very slow, never using
; it missed maps whose picture changed a bit (Ant Kingdom). So: exact search
; on every try, Robust detection (when ON) on 1 try out of MAP_ROBUST_EVERY.
; Name not read while the loading screen is up (still coming up, slow PC): looked
; for again during MAP_FIND_LONGER ms (28/12/2026)
MapFinder() {
    global mapSure := false
    if ((key := DungeonRoomMap()) != "") {      ; (looked at again in the match, MapName.ahk)
        AddToLog(key " found! (the map of the room)")
        return key
    }
    start := A_TickCount
    while (A_Index <= MAP_FIND_TRIES || (A_TickCount - start < MAP_FIND_LONGER && IsLoadingScreen())) {
        exact := Mod(A_Index, MAP_ROBUST_EVERY) != 0
        if (!exact && (key := ReadMapIntro()) != "" && (key != "HeavensStadium" || StadiumMapAllowed())) {
            AddToLog(key " found! (name read)")
            GuestMapFound(key)
            return key
        }
        if (!exact && (key := MagicMapName()) != "") {
            AddToLog(key " found! (by the colour of its name)")
            GuestMapFound(key)
            return key
        }
        for intro in exact ? MAP_INTROS : WidestIntros() {
            ; Heaven's Stadium only when the Stadium was started (InStadiumMatch):
            ; read on another map's loading screen, it put the Stadium setup there
            ; Macro started during a match ("none"): exact picture only (the
            ; Robust pass could read it on another map)
            if (intro.key = "HeavensStadium" && (!StadiumMapAllowed() || (!exact && currentActivity != "StadiumFight")))
                continue
            if Seen(intro.pattern, intro.region, , , exact) {
                key := intro.key = "MagicTown" ? WhichMagicMap() : intro.key
                mapSure := exact && !(key ~= "^Magic")          ; else looked at again in the match (MapName.ahk)
                AddToLog(key " found!")
                GuestMapFound(key)
                return key
            }
        }
        Sleep(100)
    }
    if ((key := PortalMap()) != "") {                 ; a portal always opens the same map
        AddToLog(key ": the map of this portal (name not read)")
        return key
    }
    return "Normal"
}

; "Magic" was read: which of the two? The blue letters first, then the gray "Hills", moved a bit
WhichMagicMap() {
    if ((key := ReadMapIntro()) ~= "^Magic")
        return key
    if ((key := MagicMapName()) != "")
        return key
    return Seen(MagicHills, R_MAP_INTRO) ? "MagicHills" : "MagicTown"
}

; "Magic Hills" or "Magic Town" by the blue of the letters ("" = neither). Their gray
; pictures are only "Hills" and "Magic": on some PCs the picture of the map is light
; behind "Hills", the word was lost and Magic Hills was taken for Magic Town (28/12/2026)
MagicMapName() {
    for tol in MAGIC_NAME_TOLS {
        for key, pattern in MAGIC_NAMES {
            if FindText(, , R_MAP_INTRO[1], R_MAP_INTRO[2], R_MAP_INTRO[3], R_MAP_INTRO[4], tol, tol, pattern, A_Index = 1 && tol = MAGIC_NAME_TOLS[1] && !lookOnPicture, 0)
                return key
        }
    }
    return ""
}

; Robust detection: the longest pictures first. The short ones are only a part of
; a name, and it read them in longer names (26/12/2026, title still coming up:
; Snowy Town in "Snowy Kingdom", Sand Village in "Puppet Island")
WidestIntros() {
    static sorted := []
    if sorted.Length
        return sorted
    list := []
    for intro in MAP_INTROS {
        wide := RegExMatch(intro.pattern, "\$(\d+)\.", &m) ? Integer(m[1]) : 0, at := list.Length + 1
        while (at > 1 && list[at - 1].wide < wide)
            at--
        list.InsertAt(at, { wide: wide, intro: intro })
    }
    for item in list
        sorted.Push(item.intro)
    return sorted
}

; Start of a match: "Areas" (lobby) seen = the match did not start or we were
; sent back. Seen again LOBBY_CONFIRM_MS later (not a moment of the teleport):
; back to the lobby routine (the activity is started again) instead of doing
; the spawn setup in the lobby. EndMatchIfOver() does this once units are placed.
BackInLobbyCheck(where) {
    ; loading screen up: the teleport is still going on
    if !IsInLobby() || IsLoadingScreen()
        return
    Sleep(LOBBY_CONFIRM_MS)
    if !IsInLobby() || IsLoadingScreen()
        return
    AddToLog("Lobby seen " where ": the match did not start, back to the lobby routine")
    throw MatchOver("start")
}

LoadedLoop() {
    global StageStartTime, hasReconnect, matchLive
    AddToLog("Waiting to load in")
    loop 200 {
        CheckScheduledTasks()
        loop 4 {                                ; the icon 4 times a second (user 19/12/2026), the rest once
            Sleep(250)
            if IsPlayerLoaded()
                break
        }
        BackInLobbyCheck("while loading in")    ; before IsPlayerLoaded: the lobby may show the same icon
        if IsPlayerLoaded() {
            StageStartTime := A_TickCount
            matchLive := true                   ; Remote.ahk: longer stuck limit in a match
            AddToLog("Loaded in")
            if hasReconnect
                SendReconnectWebhook()
            hasReconnect := false
            break
        }
        Reconnect()
    }
    if (AppConfig.SendChatEnabled && StrLen(AppConfig.SendChatText) > 0) {
        AddToLog("Sending chat")
        SendChat()
    }
}

StartedLoop(mapKey := "Normal") {
    AddToLog("Spawn setup starting")
    CheckScheduledTasks()
    Sleep(100)
    BackInLobbyCheck("before the spawn setup")
    VotePlayersReset()                  ; players in the match, from the vote box (Lib/VoteCount.ahk)
    PartyAtVote()                       ; somebody of the party missing? (Lib/Party.ahk)
    if IsPlayerLoaded() {
        Sleep(100)
        DungeonWindowAway()
        CheckDamageTab()
        CheckChatBox()
        LookDown()
        Sleep(100)
        TPtoSpawn()
        Sleep(200)
        CloseLeaveParty()
        mapKey := GuestStadiumLook(mapKey)
        MapPathsLook(mapKey)            ; Sky Island: 1, 2 or 3 paths (MapPaths.ahk)
        RiftBefore()                    ; the enemies come out halfway (DungeonRift.ahk)
        RunSpawnSetup(MapSortKey(SetupKeyFor(mapKey)))
        BackOnTheMap(MapSortKey(SetupKeyFor(mapKey)))
        if InStadiumMatch() {           ; walls before the vote (Lib/StadiumWalls.ahk)
            WallLog("Stadium match (" StadiumMatchReason() ")")
            StadiumFloorCheck()         ; floor number of the panel: a lost Fight not seen? (Lib/Stadium.ahk)
            HealStadiumBase()           ; Fight: HP at 75 % or less -> Heal before the match (Lib/Stadium.ahk)
            Sleep(300)
            PlaceStadiumWalls()         ; walls and statues first, during the vote (user 17/12: "place everything before")
            BuyCandyBuckets()           ; Survival: more than 50,000 tickets (Candy.ahk)
            StadiumVoteNow()            ; then Yes at once, no waiting for the countdown (Lib/Stadium.ahk)
        }
        DungeonTeamAtVote()             ; the units for this room (Lib/DungeonTeam.ahk)
        RiftAfter(mapKey)
    }

    VotePlayersLook()
    AddToLog("Spawn setup done, waiting for vote start")
    BetterClick(350, 103) ; vote yes (3 slightly different spots)
    BetterClick(350, 100)
    BetterClick(350, 97)
    Sleep(100)
    loop {
        CheckScheduledTasks()
        Sleep(1000)
        BackInLobbyCheck("while waiting for the vote")
        ConfirmStartWithoutDefense()     ; "Are you sure you want to Start?" (Heaven's Stadium)
        if !IsVoteStartVisible()
            break
        VotePlayersLook()
    }
    if InStadiumMatch()
        StadiumDefensesAtStart()         ; players left before the start: their share comes now (StadiumWalls.ahk)

    ; No more 6 s wait for income here (removed 05/12/2026: units are placed
    ; as soon as the game starts)
    global guestInGame := PartyGuest()       ; a vote box from now on = another match (GuestNewMatch, Party.ahk)
    AddToLog("Game started")
    mapKey := MapSecondLook(mapKey)          ; map not found or not sure: its name is at the top now (MapName.ahk)
    RiftAfter(mapKey, true)
    EntranceLast()                           ; no setup for this map: its path was not seen during the vote
}

; A bug of the game (user 01/01/2027: "quand tu appuies sur TP to spawn, tu passes sous la map"): the player is then far from the path on the
; minimap, 40 and 59 px that day, 16 at most in the 32 other matches: nothing can be placed there. To the spawn again, twice at most.
; The same place again after it: the setup of this map ends there, not checked any more
global LOST_FROM_PATH := 28
BackOnTheMap(mapKey) {
    static usual := Map()
    if (InStadiumMatch() || riftMatch || usual.Has(mapKey) || !MapSetup(mapKey) || !(at := FarFromPath()))
        return
    loop 2 {
        AddToLog("The player is off the map (" Round(at.far) " px from the path on the minimap), teleporting to the spawn again")
        before := at
        TPtoSpawn()
        Sleep(500)
        RunSpawnSetup(mapKey)
        if !(at := FarFromPath())
            return
        if (Abs(at.x - before.x) <= 5 && Abs(at.y - before.y) <= 5) {
            usual[mapKey] := true
            return
        }
    }
    AddToLog("The player is still off the map")
}
; { x, y, far }: where the player is and how far from the path, twice the same, 0 = close to it, or not read
FarFromPath() {
    out := 0
    loop 2 {
        if (A_Index = 2)
            Sleep(500)
        if !(look := RiftLook())
            return 0
        far := 9999
        for pt in look.path.pts
            far := Min(far, Sqrt((pt.x - look.x) ** 2 + (pt.y - look.y) ** 2))
        if (far < LOST_FROM_PATH)
            return 0
        out := { x: look.x, y: look.y, far: far }
    }
    return out
}

; Setup of the Maps tab if changed there (maps.ini), else SPAWN_SETUPS
RunSpawnSetup(mapKey) {
    if (IsRiftKey(mapKey) && !MapSetup(mapKey)) {      ; The Rift, not changed in the Maps tab: the normal one, then along the path
        key := riftMatch && lastMapKey != "" ? SetupKeyFor(lastMapKey) : SubStr(mapKey, 1, -StrLen(RIFT_SUFFIX))
        RunSpawnSetup(key = "SkyIsland" && skySort != "" ? skySort : key)
        RiftWalk()
        return
    }
    if !(setup := MapSetup(mapKey)) {
        NormalSpawnSetup(mapKey)
        return
    }
    global entranceDone := ""
    AddToLog(mapKey " Spawn Setup" (IsCustomSetup(mapKey) ? " (Maps tab)."
        : MIRRORED_MAPS.Has(mapKey) ? " (" MIRRORED_MAPS[mapKey] " keys swapped)." : "."))
    if IsObject(setup.camera) && !AlignCamera(setup.camera, !riftMatch && !InStadiumMatch() && mapKey != "HauntedAcademySummer")
        return
    PlayKeys(setup.keys)
}

; A map that is not known, or without a setup: to the entrance of its path (DungeonRift.ahk). Emptied in the Maps tab: stays at the spawn.
; HauntedAcademySummer: as before, to the path shown by the game
NormalSpawnSetup(mapKey) {
    AddToLog("Normal Spawn Setup.")
    if (riftMatch || InStadiumMatch() || CustomSetups().Has(mapKey) || mapKey != "HauntedAcademySummer" && EntranceWalk())
        return
    if PlaysSummerEvent()
        searchForPath()
}

; The activity chosen, or the one played instead of a dungeon without a key (28/12/2026) or of a portal
PlaysSummerEvent() => CurrentMode() = "Summer Event" || (playingMain && (CurrentMode() = "Dungeon" || PORTALS.Has(CurrentMode())) && playItem = "Summer Event")

; Turns the camera left until a reference color is visible (8 tries), or until
; the minimap arrow points to the top (arrow setups, Maps tab, see
; Lib/MinimapArrow.ahk). Returns false if it fell back to searchForPath().
; entrance: then it walks to the entrance of the path, like on a map without a setup, whatever the angle is (user 01/01/2027: "au lieu de juste
; cliquer sur le path, tu fais le path finding")
AlignCamera(camera, entrance := false) {
    if (CameraMode(camera) = "arrow") {
        if AlignCameraToTop()
            return true
        AddToLog("Camera not turned with the minimap arrow: following the path instead")
        if !(entrance && EntranceWalk("Camera not turned"))
            searchForPath()
        return false
    }
    r := camera.region
    loop 8 {
        for color in camera.colors {
            if PixelSeen(color, r[1], r[2], r[3], r[4], camera.variation) {
                AddToLog("Correct Angle")
                return true
            }
        }
        if (A_Index = 8) {
            if !(entrance && EntranceWalk("Camera not turned"))
                searchForPath()
            return false
        }
        AddToLog("Incorrect Angle. Turning again.")
        PlayKeys(["Left up", 200, "Left down", 750, "Left up"])
        KeyWait("Left")
    }
}

; Moves towards the highlighted path (Summer Event / camera fallback)
searchForPath() {
    if cardSelectorOpened()
        cardSelector()
    ClickWait(640, 35, 2000) ; show path
    minX := 370, maxX := 430, minY := 270, maxY := 330
    colors := [0xECFF42, 0x58FF27, 0x8DFF00]
    loop 8 {
        loop 4 {
            for color in colors {
                if FindAndMoveToColor(color, minX, minY, maxX, maxY, 30) {
                    ClickWait(640, 35, 500)
                    return
                }
            }
        }
        minX -= 40, maxX += 40
        minY -= 30, maxY += 30
    }
    ClickWait(640, 35, 500) ; hide path
}

FindAndMoveToColor(color, minX, minY, maxX, maxY, variation := 30) {
    if !SafePixelSearch(&px, &py, minX, minY, maxX, maxY, color, variation)
        return false
    for key in ["w", "a", "s", "d", "space"] {
        Sleep(50)
        SendGameKey(key " up")
    }
    Sleep(50)
    MouseMove(px, py)
    dx := px - 400
    dy := py - 300
    SendInput("{space down}")
    Sleep(50)
    HoldDirection(dx > 0 ? "d" : "a", Abs(dx) * 6)
    Sleep(50)
    HoldDirection(dy > 0 ? "s" : "w", Abs(dy) * 6)
    SendInput("{space up}")
    KeyWait("space")
    Sleep(50)
    return true
}

HoldDirection(key, ms) {
    SendGameKey(key " down")
    Sleep(ms)
    SendGameKey(key " up")
}

; ==============================================================================
; In-game settings & camera
; ==============================================================================
CheckDamageTab() {
    if Seen(DamageTab, R_DAMAGE_TAB) {
        SendInput("{Tab}")
        Sleep(100)
        KeyWait("Tab")
    }
}

CheckChatBox() {
    if Seen(ChatBox, R_CHAT_BOX, &x, &y) {
        ClickFound(x, y)
        Sleep(100)
    }
}

CloseProfileIfOpen(region := "") {
    if ClosePlayerProfile()              ; by its colours (Navigation.ahk); the picture: the old place of its X
        return
    if Seen(closeProfile, region, &x, &y) {
        ClickFound(x, y)
        Sleep(200)
    }
}

LookDown() {
    loop {
        if cardSelectorOpened() {
            cardSelector()
            continue
        }
        BetterClick(400, 300)
        MouseGetPos(&mouseX, &mouseY)
        Sleep(100)
        Click("Up Right")
        Sleep(100)
        Click("Down Right")
        Sleep(200)
        SendInput(Format("{Click {} {} Left}", mouseX, mouseY + 200))
        Click("Up Right")
        KeyWait("RButton")
        Sleep(200)
        CloseProfileIfOpen(R_CLOSE_PROFILE)
        MouseMove(400, 300)
        Sleep(100)
        loop 20 {
            SendInput("{WheelDown}")
            Sleep(30)
        }
        if !cardSelectorOpened()
            return
    }
}

; Opens the in-game settings and teleports to the spawn. "Upgrade UI on Left"
; is checked too, until seen right once since the macro started: the game keeps
; it from one match to the next
; (user 19/12/2026: "faster in the settings menu").
global settingsOk      := false
global SETTINGS_OPEN_WAIT := 250       ; ms after the click on the settings button (+ 100 of the click)
global SETTINGS_ROW_WAIT  := 700       ; ms at most for a row to show and stop moving

; The two switches that must be OFF, looked at in each match (user 29/12/2026: on roblox2 the click for
; "Teleport back to Spawn" fell on the row above it, the window still opening: no unit panel after a
; placement any more, 39 "Infinite Placement" in 7 matches. The old check looked where the row no longer
; is, and only once since the start of the macro). Their titles (photo of 29/12 12:59).
global SETTINGS_OFF := [["Disable Auto-Open Upgrade UI", "|<SettingNoPanel>*130$115.zzDzztz7zzzzzzzzzzzkDbzzwzXzzyTzyTzzz1s1nzzyTlzzz7zz7zzz0Q0TzzzDszzz3zzXzzz06QAsS9UQS7zUwtUQDz3VD6M60k6C1zUQQEA3zXsblAr0M360Tl6C840zlwHsa76AMX6DkX76CATsy9sn0XaQFU7s0XX7CAAT4wNsFX68lzs0NlXX42720QmA1UA83wT40kk21U30CM60k761yTW0MA3zs3UTC7WN7nUzDvmSD3zz3k"],
                        ["Auto-Skip Card Votes", "|<SettingSkipCards>*130$109.zDzzzzzzz1tz7zzz1zz3zzszzzz0MTXzzy0DzVzzwTzzz04Dtzzy07zUTzyDzzzXa7zzzz1XzkD7a0wDzlz3CM3z3zlk3XV0M3zsDl6A0zXzks1lkU80zy0s360TlzkMMssMwATzUA3X27szsQ0AQQSC43y63lXXwTwS06CCD720rX0slly7yC01377VX0llUAMEzVl37sk3Us1zs0l2A0zk0U3wM1sA1zy0sl60Ty0MHzDAyDVzzVwxn4zzUz8"]]
global SETTING_TITLE_ERR := 0.15
global settingsLooked := false        ; this match: opened again because the placements are not seen

; Client y of the switch on the row with this title, 0 = not shown
SettingSwitchY(title) {
    return FindText(&x, &y, 271, 224, 500, 474, SETTING_TITLE_ERR, SETTING_TITLE_ERR, title, lookOnPicture ? 0 : 1) ? y - SCREEN_TO_CLIENT_Y + 7 : 0
}

; The switch there: 1 on (green, white knob on the right), 0 off (grey knob, dark red), -1 no switch
SettingSwitch(y) {
    if !y
        return -1
    on := 0, off := 0
    for i, c in GridColors(500, y, 12, 1, 4) {
        r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        on += i <= 6 ? g >= 200 && r <= 60 && b <= 130 : Min(r, g, b) >= 230
        off += i <= 4 ? Min(r, g, b) >= 110 && Max(r, g, b) <= 160 : r >= 70 && r <= 140 && g <= 30 && b <= 30
    }
    return on >= 9 ? 1 : off >= 9 ? 0 : -1
}

; The window open: turns them off again. Returns how many were on
FixSettings() {
    fixed := 0
    for row in SETTINGS_OFF {
        title := row[2]                       ; (the fat arrow below can't use the loop's own variable)
        if (SettingSwitch(SettingSwitchY(title)) != 1)
            continue
        fixed++, off := 0
        loop 3 {
            if !(y := SettingSwitchY(title))
                break
            if (SettingSwitch(y) = 1)
                BetterClick(SETTINGS_BUTTON_X, y)
            if (off := WaitUntil(() => SettingSwitch(SettingSwitchY(title)) = 0, 1200, 100))
                break
        }
        AddToLog("Settings: '" row[1] "' was ON, " (off ? "turned OFF" : "still ON after 3 clicks"))
    }
    return fixed
}

; The placements are not seen: maybe that switch. Once per match
CheckSettingsNow() {
    global settingsLooked
    if settingsLooked
        return
    settingsLooked := true
    ClickWait(PT_SETTINGS[1], PT_SETTINGS[2], SETTINGS_OPEN_WAIT)
    if WaitUntil(SettingsWindowSeen, 1500, 100) {
        Sleep(300)
        if !SettingSwitchY(SETTINGS_OFF[1][2])
            SettingsWheel("Up", SETTINGS_TOP_STEPS), Sleep(500)
        if !FixSettings()
            AddToLog("Settings: looked at, nothing to change")
        ClickPoint(PT_EXIT_SETTINGS)
        Sleep(300)
    }
}

TPtoSpawn() {
    global settingsOk, settingsLooked := false
    CheckScheduledTasks()
    AddToLog(settingsOk ? "Teleporting to the spawn (settings)..." : "Checking settings...")
    ClickWait(PT_SETTINGS[1], PT_SETTINGS[2], SETTINGS_OPEN_WAIT)
    wrong := false
    if !settingsOk {
        MouseMove(PT_SETTINGS_LIST[1], PT_SETTINGS_LIST[2])
        Sleep(250)
        if Seen(ShowUpgradeUILeftCheck, R_SETTINGS_LIST, &x, &y) {
            AddToLog("Wrong setting detected. Turning Upgrade UI on Left ON")
            ClickSettingsRow(y)        ; toggle of the found row
            wrong := true
            Sleep(300)
        }
    }
    WaitUntil(SettingsWindowSeen, SETTINGS_ROW_WAIT, 50)          ; at its place: it grows while it opens
    loop 3 {
        if !(found := FindSpawnRow(&y)) {
            AddToLog("Settings: 'Teleport back to Spawn' row not found")
            FixSettings()
            break
        }
        if (SettingSwitch(y - SCREEN_TO_CLIENT_Y + 1) >= 0) {     ; a switch there, not its button: the list moved
            Sleep(250)
            continue
        }
        ClickSettingsRow(y)
        Sleep(100)
        if !FixSettings()                                         ; one was on: maybe our click, so not teleported
            break
    }
    if !settingsOk {
        ; (no click at 720, 125 any more: it fell on the party's box and opened "Leave party?", 27/12/2026)
        ClosePlayerProfile()
        CloseProfileIfOpen(R_CLOSE_PROFILE)
        settingsOk := found && !wrong      ; menu really open, nothing to change
    }
    ClickPoint(PT_EXIT_SETTINGS)
}

; "Teleport back to Spawn" in the settings list, scrolled if needed: y = its
; screen y. Looked for as the list is first: the game keeps it where it was left
; from one Replay to the next (Heaven's Stadium was scrolled one step at each
; match before any look: found 3 times, then the row was above, 24 matches in a
; row without it on 23/12/2026). Then one step down, then from the top.
FindSpawnRow(&y) {
    global settingsShots
    if SettingsRowSeen(&y)
        return true
    SettingsWheel("Down")
    if SettingsRowSeen(&y)
        return true
    ; the wheel up only on the open window: over the game it zooms the camera in
    if SettingsWindowSeen() {
        SettingsWheel("Up", SETTINGS_TOP_STEPS)
        loop 4 {
            if SettingsRowSeen(&y)
                return true
            SettingsWheel("Down")
        }
        if SettingsRowSeen(&y)
            return true
    } else
        AddToLog("Settings: the window is not seen")
    if (settingsShots < 3)
        settingsShots++, SaveDebugCapture("SettingsRowMissing", , true)
    return false
}
global SETTINGS_TOP_STEPS := 30        ; wheel steps up: the whole list (~1900 px, ~65 px a step)
global settingsShots      := 0

SettingsRowSeen(&y) => SettingsRowStill(&y, SETTINGS_ROW_WAIT) || Seen(TP_SPAWN_ROW, R_SETTINGS_LIST, &x, &y)

; The settings window is open: its red X, white cross in the middle
SettingsWindowSeen() {
    return PixelSeen(0xFFFFFF, 574, 139, 582, 146, 12) && PixelSeen(0xF90B16, 561, 141, 567, 147, 24) && PixelSeen(0xF90B16, 588, 141, 594, 147, 24)
}

; Wheel steps on the settings list (the wheel scrolls what is under the mouse)
SettingsWheel(dir, steps := 1) {
    MouseMove(PT_SETTINGS_LIST[1], PT_SETTINGS_LIST[2], 0)
    Sleep(60)
    MouseMove(1, 0, 0, "R")
    Sleep(40)
    loop steps {
        SendInput("{Wheel" dir "}")
        if (steps > 1)
            Sleep(20)
    }
}

; "Teleport back to Spawn" seen at the same height twice in a row (the list no
; longer moves): true as soon as it is, y = its screen y
SettingsRowStill(&y, timeoutMs) {
    start := A_TickCount, last := ""
    loop {
        if Seen(TP_SPAWN_ROW, R_SETTINGS_LIST, &x, &y, true) {
            if (y = last)
                return true
            last := y
        } else
            last := ""
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep(50)
    }
}
; Used when leaving at wave 40/50: in the settings list, find "Teleport back
; to Spawn" and click the button of the row just under it, "Return to Lobby",
; then Leave in the window that opens.
TPtoLobby() {
    CheckScheduledTasks()
    global leavingMatch := true
    AddToLog("Going back to the lobby (settings > Return to Lobby)")
    if !SettingsWindowSeen()                                 ; (2nd time: it can still be open)
        ClickWait(PT_SETTINGS[1], PT_SETTINGS[2], 1000)
    loop SETTINGS_FIND_TRIES {
        if !FindSpawnRow(&y)
            break
        ; the row is the last one shown, Return to Lobby under it is hidden:
        ; one more step
        if (y + SETTINGS_ROW_HEIGHT > R_SETTINGS_LIST[4] - 10) {
            SettingsWheel("Down")
            Sleep(SETTINGS_SCROLL_WAIT)
            continue
        }
        ClickSettingsRow(y, 1)                               ; Return to Lobby
        PressLeave(LEAVE_WINDOW_WAIT)
        return true
    }
    AddToLog("Return to Lobby: 'Teleport back to Spawn' row not found in the settings")
    ClickPoint(PT_EXIT_SETTINGS)
    return false
}

; "Return to Lobby? Leave this game and go back to the lobby?": Leave / Cancel. Nobody pressed
; Leave before 24/12/2026 (Snapshot_20261224_144931: this window open, the macro waiting for the
; lobby, the match going on behind)
global PT_LEAVE          := [321, 343]
global LEAVE_WINDOW_WAIT := 3000      ; ms at most for the window to open
global LEAVE_GONE_WAIT   := 1500      ; ms for it to close after the click...
global LEAVE_TRIES       := 3         ; ...then clicked again
global LEAVE_AGAIN_AFTER := 30000     ; ms, still in the match: the settings again

; Its green button with the L of "Leave", its red button, dark between and around them
LeaveWindowSeen() {
    return ShowsColour("green", 262, 343) && ShowsColour("green", 380, 343) && ShowsColour("red", 412, 343) && ShowsColour("red", 540, 343)
        && ShowsColour("dark", 400, 343) && ShowsColour("dark", 242, 343) && ShowsColour("dark", 558, 343)
        && ShowsColour("white", 291, 338) && ShowsColour("white", 291, 344) && ShowsColour("white", 291, 350) && ShowsColour("white", 298, 351)
        && ShowsColour("green", 299, 338) && ShowsColour("green", 299, 344)
}

; "Back to Lobby?": Public Server / the user's own server. Asked sometimes after Return to lobby
; (27/12/2026, 03:00: not known, the macro waited 6 h 46 in front of it). Public Server, as for
; "Public or Private?" of the Stadium (same window, user 19/12/2026); the host of a party goes
; back to the own server. true: it was there
global PT_PUBLIC_SERVER := [335, 325]
global PT_OWN_SERVER    := [465, 325]
PickPublicServer() {
    static shots := 0
    if !PublicServerAsked()
        return false
    loop 3 {
        ClickPoint(PartyHost() ? PT_OWN_SERVER : PT_PUBLIC_SERVER)
        if (gone := WaitUntil(() => !PublicServerAsked(), 2000))
            break
    }
    path := gone ? "" : SaveDebugCapture("BackToLobby", , ++shots <= 3)
    AddToLog("Back to Lobby? -> " (PartyHost() ? "your own server" : "Public Server") (gone ? "" : ", but its window is still open") (path != "" ? " (capture: " path ")" : ""))
    return true
}

; Its red X, dark around the two cards, one of them at least (the one under the mouse may be drawn
; larger), and the light blue word of its title: "Select Mode:" of the Stadium is the same window, all yellow
PublicServerAsked() {
    if !(ShowsColour("red", 575, 206) && ShowsColour("red", 610, 190) && ShowsColour("dark", 240, 300) && ShowsColour("dark", 560, 300) && ShowsColour("dark", 230, 390))
        return false
    if !(ShowsColour("green", 281, 300) && ShowsColour("green", 281, 350) && ShowsColour("green", 390, 300)
        || ShowsColour("blue", 410, 300) && ShowsColour("blue", 519, 350) && ShowsColour("blue", 464, 271))
        return false
    blue := 0
    for c in GridColors(405, 224, 110, 28)
        blue += (c & 0xFF) >= 200 && ((c >> 8) & 0xFF) >= 170 && ((c >> 16) & 0xFF) <= 80
    return blue >= 200
}

; A window of the game known by its colours: the pixel x, y (client) is "green", "red", "blue", "white" or "dark"
ShowsColour(kind, x, y) {
    c := SafePixelGetColor(x, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
    return c >= 0 && (kind = "green" ? g >= 130 && g - r >= 80 && g - b >= 80 : kind = "red" ? r >= 120 && r - g >= 80 && r - b >= 80
        : kind = "blue" ? b >= 160 && b - r >= 80 : kind = "white" ? Min(r, g, b) >= 170 : Max(r, g, b) <= 48)
}

; Presses Leave, again if the window stays. Not seen in time: pressed all the same, where it always
; is (only a text of the settings list under it, or the loading screen)
PressLeave(waitMs := 0) {
    shown := WaitUntil(LeaveWindowSeen, waitMs)
    loop LEAVE_TRIES {
        ClickPoint(PT_LEAVE)
        if (!shown || WaitUntil(() => !LeaveWindowSeen(), LEAVE_GONE_WAIT))
            break
    }
    AddToLog("Return to Lobby: Leave pressed" (shown ? "" : " (its window was not seen)"))
}

; "Spawn" of "Teleport back to Spawn": old font, new font (Roblox update of 10/12/2026)
global TP_SPAWN_ROW := TPtoSpawnCheck TPtoSpawnCheck2


; Clicks the button of a settings row: y = screen y of a found row text,
; rowsBelow = 0 for that row, 1 for the row under it...
ClickSettingsRow(y, rowsBelow := 0) {
    BetterClick(SETTINGS_BUTTON_X, y - SCREEN_TO_CLIENT_Y + 1 + rowsBelow * SETTINGS_ROW_HEIGHT)
}

SendChat() {
    SendInput("/")
    Sleep(250)
    for char in StrSplit(AppConfig.SendChatText) {
        Send(InStr("!+^#{}", char) ? "{" char "}" : char)      ; alone, these are Alt / Shift / Ctrl / Win, not text
        Sleep(Random(100, 200))
    }
    Sleep(1200)
    SendInput("{Enter}")
    Sleep(250)
    BetterClick(130, 43)
}

; ==============================================================================
; End of match
; ==============================================================================
global LOBBY_ROW := [131, 154, 739, 184]      ; the row of buttons "lobby" always is in (its middle at y 169)
LobbyButtonVisible(&x := 0, &y := 0) {
    return SeenInPlace(LobbyText, R_LOBBY_BUTTON, LOBBY_ROW, &x, &y)
}

; Clicks "Return to lobby" where its text is. The buttons moved when the game
; added "Find Match" (Return to lobby / Replay / Find Match): the old fixed
; point (376, 117) is now Replay. fallback: click that old point when the text
; is not seen (dungeon, which kept the old buttons).
ClickLobbyButton(fallback := false) {
    if LobbyButtonVisible(&x, &y) {
        ClickFound(x, y)
        return true
    }
    if fallback
        ClickPoint(PT_BACK_TO_LOBBY)
    return false
}

; Replay the dungeon instead of going back to the lobby?
ShouldReplayDungeon() {
    return toDoList.Length < 1 && AppConfig.ReplayDungeon && !PlaylistDue() && !PartyNeedsLobby() && Seen(OpenDungeonText, R_OPEN_DUNGEON)
}

; End of a match of the main activity: "Replay" (started solo) or "FindMatch"
; (started with matchmaking), "NextPortal" (a portal), "" = back to the lobby: the match was a task
; (challenge / quest / keys), a task is waiting, Dungeon (Replay Dungeon /
; Open Dungeon already), Misty Village after the start of a new hour, or quests
; ON and no lobby visit for QUESTS_LOBBY_EVERY (quests are checked there).
PlayAgainChoice() {
    if (!playingMain || toDoList.Length > 0 || PartyBackToLobby())
        return ""
    if PlaylistDue() {
        AddToLog("Back to the lobby for the next preset")
        return ""
    }
    mode := CurrentMode()
    if (mode = "Dungeon")
        return ""
    if (InStr(mode, "Misty Village") && Integer(A_Hour) != lobbyHour) {
        AddToLog("Misty Village: new hour, back to the lobby")
        return ""
    }
    if (AppConfig.DoQuests && A_TickCount - lastLobbyTick > QUESTS_LOBBY_EVERY) {
        AddToLog("Quests: back to the lobby to check them")
        return ""
    }
    ; A portal: the next one from the end screen. The Infinite played to get some: the lobby, to
    ; look for one
    if PORTALS.Has(mode) {
        if (currentActivity = PortalActivity(mode))
            return "NextPortal"
        AddToLog("Back to the lobby to look for " mode)
        return ""
    }
    ; Heaven's Stadium: the mode changes (floor 200 reached, Fight lost, floor
    ; won back): from the Stadium lobby. Climb (or a lost floor climbed back):
    ; the next floor / Retry.
    StadiumKeysBack()                          ; Survival played as Fight: new Host Keys (sets stadiumToLobby)
    if (IsStadiumMode(mode) && stadiumToLobby)
        return ""
    ; Join or host: the choice of the Activity tab changed during the match
    ; (no Host Key left, or "Own Host Keys")
    if (mode = STADIUM_SURVIVAL && stadiumJoins != StadiumShouldJoin())
        return ""
    ; Survival: Replay (user 17/12: the end screen of a lost Survival has a
    ; Replay button; it was back to the Stadium lobby and Host Lobby before)
    ; In a player's Survival (no Host Key left): no Replay, another lobby
    ; "Wait for a full lobby": no Replay either, a new lobby (Stadium.ahk)
    if StadiumPlaysSurvival()
        return (stadiumJoins || SurvivalWaitsFull()) ? "" : "Replay"
    if (IsStadiumMode(mode) && !StadiumPlaysFight())
        return "NextFloor"
    ; Play options (Activity tab, 21/12/2026): Replay off for this stage, or
    ; Legend Stage 1-2-3 / 1-2-3-4-5-6 (the next stage is chosen in the lobby)
    if InStr(mode, "Legend Stage 1-2-3") {
        AddToLog("All the Legend Stages: back to the lobby for the next one")
        return ""
    }
    if (playItem != "" && !PlayReplay(playItem)) {
        AddToLog("Replay off for " playItem ": back to the lobby")
        return ""
    }
    ; Stadium Fight: Replay if the end screen has one (not seen yet, 14/12/2026);
    ; else a capture "NoReplay" and back to the Stadium lobby, then Play > last
    ; floor > Fight again. Never "Next Floor" (it would climb).
    return (lastStartSolo != "" && !lastStartSolo) ? "FindMatch" : "Replay"
}

; Clicks Replay / Find Match where its text is (row of "Return to lobby")
ClickPlayAgain(choice) {
    ; ...Text2: the new font (Roblox update of 10/12/2026). Next Floor: Heaven's
    ; Stadium, "Retry" at the same place after a lost floor (floor and HP kept).
    pattern := (choice = "FindMatch") ? (FindMatchText FindMatchText2)
        : (choice = "NextFloor") ? (NextFloorText RetryText) : (ReplayText ReplayText2 ReplayKeysText)   ; ...KeysText: "Replay (N/56 Keys)" of the Survival
    name := (choice = "FindMatch") ? "Find Match" : (choice = "NextFloor") ? "Next Floor / Retry" : (choice = "NextPortal") ? "Next portal" : "Replay"
    if (choice = "NextPortal" && PickNextPortal(CurrentMode()))
        return true
    loop choice = "NextPortal" ? 0 : 3 {
        ; Survival: its yellow "Replay (N/56 keys)" button, fixed click (the
        ; text pictures miss it: it moves with the key count)
        if (choice = "Replay" && StadiumPlaysSurvival() && SurvivalReplaySeen()) {
            ClickPoint(PT_SURVIVAL_REPLAY)
            AddToLog("Replay (Survival)")
            return true
        }
        if Seen(pattern, R_LOBBY_BUTTON, &x, &y) {
            retry := (choice = "NextFloor") && Seen(RetryText, R_LOBBY_BUTTON)
            ClickFound(x, y)
            AddToLog(choice = "FindMatch" ? "Find Match (matchmaking)" : choice = "Replay" ? "Replay (solo)"
                : retry ? "Retry (floor lost)" : "Next Floor")
            return true
        }
        Sleep(300)
    }
    ; picture of the end screen: the buttons may differ in some activities
    static portalEnd := false                       ; portals: their end screen was never seen, one picture is enough
    portal := !portalEnd && PORTALS.Has(CurrentMode()), portalEnd := portalEnd || portal
    path := SaveDebugCapture(portal ? "PortalEnd" : "No" choice, , portal || IsStadiumMode(CurrentMode()))   ; Stadium: always kept (Survival's end screen: no capture of it yet)
    AddToLog(name (choice = "NextPortal" ? " not picked" : " button not seen") ", back to the lobby" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; After Replay / Find Match: waits for the next match (loading screen / vote
; start; Replay: or the end buttons gone), then plays it. Nothing after
; REPLAY_WAIT / FIND_MATCH_WAIT: back to the lobby.
; The loading screen after Replay is almost instant: looked for every
; PLAY_AGAIN_POLL ms; the slower checks only every PLAY_AGAIN_SLOW ms.
PlayAgain() {
    if PartyGuest()
        return GuestPlayAgain()
    findMatch := (lastStartSolo != "" && !lastStartSolo)
    waitMs := findMatch ? FIND_MATCH_WAIT : REPLAY_WAIT
    endTick := A_TickCount + waitMs
    gone := 0, loading := false, nextSlow := 0
    ; Survival with no Host Key left: Replay does nothing (19/12 20:00: 60 s
    ; lost). Its button still there: clicked once more, then the lobby.
    stuckAt := !findMatch && StadiumPlaysSurvival() ? A_TickCount + SURVIVAL_REPLAY_STUCK : 0, again := false
    loop {
        if (loading := IsLoadingScreen()) || IsVoteStartVisible()
            break
        if (A_TickCount >= nextSlow) {
            nextSlow := A_TickCount + PLAY_AGAIN_SLOW
            if (stuckAt && A_TickCount >= stuckAt) {
                if !SurvivalReplaySeen()
                    stuckAt := 0
                else if !again
                    again := true, stuckAt := A_TickCount + SURVIVAL_REPLAY_STUCK, ClickPoint(PT_SURVIVAL_REPLAY)
                else {
                    AddToLog("Survival: Replay did nothing (no Host Key left?), back to the lobby")
                    ClickLobbyButton()
                    throw MatchOver("lobby")
                }
            }
            if IsInLobby()
                throw MatchOver("start")
            ; Replay restarts in the same server: maybe no loading screen
            gone := (!findMatch && !LobbyButtonVisible() && IsPlayerLoaded()) ? gone + 1 : 0
            if (gone >= 4)
                break
            if (A_TickCount > endTick) {
                AddToLog("No new match after " waitMs // 1000 " s, back to the lobby")
                ClickLobbyButton()
                throw MatchOver("lobby")
            }
            CheckScheduledTasks()
            Reconnect()
        }
        Sleep(PLAY_AGAIN_POLL)
    }
    AddToLog("New match")
    ; Replay: same map as the last match (Find Match may give another one)
    PlayMatch(gone >= 4 ? 15000 : 100000, findMatch ? "" : lastMapKey, loading)
}

; ==============================================================================
; Leaving a match by itself, at a wave (24/12/2026, user: "put the option back in
; the activities, mostly for the infinites: leave at any wave, 40, 50, or never")
; ==============================================================================
; - The infinite chosen in the Main tab: the wave of the Activity tab, 40 by
;   default. Box unchecked or no number: never, it is played until it is lost.
; - The infinite played because no portal is left (the portal of the Main tab): the
;   wave of the portal's options, the same way (user 30/12/2026).
; - Summer Event, Stadium Survival (endless waves, user 17/12/2026): never, also
;   when the macro did not start the match itself (PlaysMain).
; - Everything else, the infinites of the quests too: wave 40, or one hour.
; Then back to the lobby (TPtoLobby), where the activity is started again.
; The wave: the "Wave NN" counter at the top left (ReadWave, SurvivalWaves.ahk),
; at most every WAVE_CHECK_EVERY ms. Before, only "40", "50" and "51" were looked
; for: a wave 40 missed (a long placement) meant leaving at wave 50.
global WAVE_LEAVE_USUAL := 40
global WAVE_LEAVE_TYPED := 10000      ; ms: the number is obeyed once it stays the same ("5" while "50" is typed)
global WAVE_SHORTEST    := 3000       ; ms: no wave is shorter; a number too high for the time played is a misread
global WAVE_QUIET_LOG   := 1200000    ; ms without any log line: the next wave is written ("Macro stuck?", Remote.ahk)
global matchWave     := 0             ; wave of this match, 0 = not read yet
global matchWaveAt   := A_TickCount   ; when it was last read (else the start of the match)
global matchWaveSeen := 0             ; last number read
global matchCards    := false         ; a card was voted for: the Summer Event, the only one with cards (its map changes, 30/12/2026)

PlaysInfinite() => RegExMatch(currentActivity, "Inf$") > 0
; The activity of the Main tab. Only a task (challenge, quest) plays another one, and it gives its name: a match started by
; hand while the host waits for its party, or already going when the macro starts, has none (31/12/2026: two Survivals left at wave 40)
PlaysMain() => playingMain || currentActivity = "" || currentActivity = "none"
; the infinite of the Main tab, or the one played to get its portal: not the one of a quest
PlaysChosenInfinite() => PlaysMain() && (RegExMatch(AppConfig.Mode, " Infinite$") ? PlaysInfinite() || !playingMain : PORTALS.Has(AppConfig.Mode) && playingMain && PlaysInfinite())
; The wave set in the Activity tab, 0 = never
InfiniteWaveSet() {
    name := PORTALS.Has(AppConfig.Mode) ? "PortalLeave" : "InfiniteLeave"
    return AppConfig.%name% ? Max(0, AppConfig.%name "Wave"%) : 0
}

ShouldLeaveNow() {
    static nextLook := 0
    at := LeaveWave(), chosen := PlaysChosenInfinite()
    if (!at && !chosen)
        return false
    ; one hour; the infinite chosen: one hour without reading its wave
    if (at && MoreThanOneHourSince(chosen ? matchWaveAt : StageStartTime)) {
        AddToLog("One hour " (chosen ? "without reading the wave" : "in this match") ": leaving it")
        return true
    }
    if (A_TickCount < nextLook)
        return false
    nextLook := A_TickCount + WAVE_CHECK_EVERY
    MatchWaveLook()
    if (!at || matchWave < at)
        return false
    AddToLog("Wave " matchWave ": leaving the match" (chosen ? " (Activity tab: wave " at ")" : ""))
    return true
}

; Wave to leave the match at, 0 = never
LeaveWave() {
    static last := "", since := 0
    if PartyGuest()
        return GuestLeaveWave()
    if (matchCards || (PlaysMain() || InStadiumMatch()) && (PlaysSummerEvent() || StadiumPlaysSurvival()))      ; (cards: only in the Summer Event)
        return 0
    if !PlaysChosenInfinite()
        return WAVE_LEAVE_USUAL
    at := InfiniteWaveSet()
    if (at != last)
        since := (last = "") ? 0 : A_TickCount, last := at
    return (since && A_TickCount - since < WAVE_LEAVE_TYPED) ? 0 : at
}

; Start of a match (PlayMatch)
MatchWaveReset() {
    global matchWave := 0, matchWaveSeen := 0, matchWaveAt := A_TickCount, matchCards := false
}

; Reads the wave. Believed once read twice in a row, and when enough time went by
; since the last one.
MatchWaveLook() {
    global matchWave, matchWaveAt, matchWaveSeen
    n := ReadWave(), before := matchWaveSeen
    if (n < 0)
        n := WaveSeen()
    matchWaveSeen := n
    if (n < 1 || before < 1 || n < before || n > before + 2)
        return
    if (n < matchWave || n > matchWave + 2 + (A_TickCount - matchWaveAt) // WAVE_SHORTEST)
        return
    if (n > matchWave && PlaysInfinite() && (n // 10 > matchWave // 10 || A_TickCount - lastLogTick > WAVE_QUIET_LOG))
        AddToLog("Wave " n)
    matchWave := n, matchWaveAt := A_TickCount
}

; The number can't be read (new font...): the pictures of 40, 50 and 51, that can
; be captured again in the System tab. Returns one of them, -1 = none. They are
; pieces put side by side (FindText JoinText): the word "Wave", then one picture
; per digit (imageForCS.ahk), up to WAVE_JOIN_GAP px apart. The old whole
; "Wave 40/50/51" pictures only matched with 10-20 % tolerance, and at 10 %
; "Wave 51" already matched other waves (09/12/2026).
global WAVE_PICTURES := Map(40, "WaveWord|WaveDigit4|WaveDigit0", 50, "WaveWord|WaveDigit5|WaveDigit0"
    , 51, "WaveWord|WaveDigit5|WaveDigit1")
global WAVE_JOIN_GAP := 6

WaveSeen(screenshot := 1) {
    r := R_WAVE_COUNTER, m := FIND_MARGIN
    pieces := WaveWord "|" WaveWord2 "|" WaveDigit0 "|" WaveDigit0_2 "|" WaveDigit1 "|" WaveDigit4
        . "|" WaveDigit5 "|" WaveDigit5_2
    for n, joined in WAVE_PICTURES {
        if FindText(&x, &y, r[1] - m, r[2] - m, r[3] + m, r[4] + m, 0, 0, pieces, screenshot, 0, [joined], WAVE_JOIN_GAP, 2)
            return n
        screenshot := 0
    }
    return -1
}

; "Wave" of the counter, whatever its number: we are in a match
WaveTextSeen() => Seen(WaveWord, R_WAVE_COUNTER) || Seen(WaveWord2, R_WAVE_COUNTER)

; The wave or the hour to leave at is there
LeaveMatchNow() {
    global afterMatch := "lobby"
    SendInput("{Tab}")
    Sleep(100)
    RecordMatchResult("left")
    TPtoLobby()
}

; True when the match is over (and handles the end screen: webhook, lobby click)
ShouldStopUpgrading(sleepMs := 0) {
    global afterMatch := "lobby"
    GuestNewMatch()
    Sleep(sleepMs)
    if IsInLobby() {
        ForgetStadiumWalls()
        return true
    }
    if PixelSeen(COLOR_UPGRADE_MENU, 20, 350, 85, 380, 3)
        ClickPoint(PT_CLOSE_UPGRADE)

    if ShouldLeaveNow() {
        LeaveMatchNow()
        return true
    }

    PrizeWindow()                        ; dungeon, "Choose a treasure" over the end screen (Dungeon.ahk)

    ; Heaven's Stadium end screen: "Don't Use" of the "Extra Rewards!" panel
    ; before Next (user 14/12/2026: Don't Use, Next, rewards, heal, Replay;
    ; Lib/Stadium.ahk)
    if PlaysStadium()
        StadiumDontUse()

    ; 14/12/2026 (user): the "Next" text is sometimes covered by the "Not
    ; enough money!" messages; the "XP Progress" title of the same screen
    ; never is: seen (and no lobby button yet) = click the middle of Next
    xpEnd := false
    if (Seen(NextText, R_NEXT_BUTTON) || Seen(NextText2, R_NEXT_BUTTON)
        || (xpEnd := (Seen(XPProgressText, R_XP_PROGRESS) && !LobbyButtonVisible()))) {
        ForgetStadiumWalls()             ; end screen: no wall click over it
        if xpEnd
            AddToLog("End screen (XP Progress): Next")
        ClickPoint(xpEnd ? PT_NEXT_END : PT_NEXT)
        loop 30 {
            PrizeWindow()
            ClickPoint(PT_REWARDS_NEXT)  ; passes the rewards one by one
            if LobbyButtonVisible()
                break
            Sleep(300)
        }
    }

    if !LobbyButtonVisible()
        return false
    ForgetStadiumWalls()
    ResetRukia()
    ResetBufferChains()          ; 27/12/2026 21:17: the check of the Buffers went on in the next match, 28 s lost before the walls

    ; base HP bar at "0.0/..." = loss (DeathText_v2: new font, 12/12/2026)
    ; Exact search: with a tolerance "3.0/100" was taken for it (27/12/2026, a floor won counted lost)
    result := MatchLost() ? "loss" : "win"
    DungeonMatchResult(result)
    if DiscordPrefs().results {
        SendInput("{Tab}")      ; damage board on the screenshot
        Sleep(150)
        RecordMatchResult(result)
        SendInput("{Tab}")
        Sleep(100)
    } else {
        RecordMatchResult(result)
    }

    StadiumAfterMatch(result)   ; Stadium: floor 200 reached / Fight lost / floor won back (Lib/Stadium.ahk)
    HealStadiumBase()           ; Stadium Fight: player HP at 75 % or less -> Heal (Lib/Stadium.ahk)
    StadiumBuyGums()            ; Stadium Fight: Texture Gums bought again every 5 games
    ClimbBuyUpgrades()          ; Stadium Climb: walls and other defenses upgraded with the tickets (Lib/StadiumUpgrades.ahk)

    if PartyGuest() {
        afterMatch := "again"       ; at the end screen, the host decides (GuestPlayAgain, Party.ahk)
    } else if PartyGoneAtEnd() {
        ClickLobbyButton()          ; a player of the party left: waited for in the lobby (Party.ahk)
    } else if ShouldReplayDungeon() {
        afterMatch := "replay"
        if UpgradeTabOpened()
            ClickPoint(PT_CLOSE_UPGRADE)
    } else if ((choice := PlayAgainChoice()) != "" && ClickPlayAgain(choice)) {
        afterMatch := "again"
    } else {
        ClickLobbyButton()      ; the text was seen just above: no fixed-point fallback (it would be Replay)
    }
    return true
}

; The end screen says that the match is lost. "Next Floor" (Climb, Fight): only after a floor won,
; a lost one has "Retry" at the same place
MatchLost() {
    if !SeenAnyExact([DeathText_v2, DeathText], R_DEATH_TEXT)
        return false
    return !(PlaysStadium() && SeenExact(NextFloorText, R_LOBBY_BUTTON) && !SeenExact(RetryText, R_LOBBY_BUTTON))
}

; The end screen is up: "Next", "XP Progress", "Extra Rewards!" or "Return to
; lobby". Only looks, no click (EndMatchIfOver() does the rest).
MatchEndSeen() {
    return StadiumEndScreen() || LobbyButtonVisible() || PrizeWindowSeen()
}

; Ends the current run (jumps back to the main loop) if the match is over
EndMatchIfOver(sleepMs := 0) {
    if ShouldStopUpgrading(sleepMs)
        throw MatchOver(afterMatch)
}

; ==============================================================================
; Reconnect & captcha
; ==============================================================================
IsGameAlive() {
    return IsPlayerLoaded() || IsLoadingScreen()
}

; Roblox relaunched: time to load up to the lobby (as RejoinGame in Remote.ahk;
; it was 30 s: a slow PC was closed again before the end, audit 22/12/2026)
global RECONNECT_LOBBY_WAIT := 120000
global RECONNECT_GONE_WAIT  := 20000    ; ms without a Roblox window: it closed, launched again at once
global RECONNECT_MATCH_WAIT := 30000    ; ms with the match UI and no lobby: back in a match

; true: in the lobby. The new Roblox window can move / resize itself while it
; loads: put back each check (detection follows it anyway).
WaitForRejoin() {
    start := A_TickCount, gone := 0, playing := 0
    loop {
        KeepRobloxPlaced()
        if IsInLobby()
            return true
        if WaitForScreen()
            start := A_TickCount, gone := 0, playing := 0
        now := A_TickCount
        gone := RobloxHwnd() ? 0 : gone ? gone : now
        playing := !IsPlayerLoaded() ? 0 : playing ? playing : now
        if (gone && now - gone >= RECONNECT_GONE_WAIT) || (playing && now - playing >= RECONNECT_MATCH_WAIT)
            return false
        if (now - start >= RECONNECT_LOBBY_WAIT)
            return false
        Sleep(1000)
    }
}

Reconnect() {
    global hasReconnect, survivalPopupDue
    if IsGameAlive()
        return
    if (WaitForScreen() || WaitUntil(IsGameAlive, 15000, 300) || WaitForScreen())
        return                           ; (after a wait: the caller looks again)

    SendDisconnectWebhook()              ; once per disconnection, not at each try
    loop {
        WaitForScreen()
        AddToLog("Disconnected! Attempting to reconnect...")

        loop 2 {
            if RobloxHwnd()
                SafeWinClose(RobloxWin())
        }
        Sleep(2000)
        LaunchRoblox()
        if RobloxComes()
            AlignRoblox()

        CheckScheduledTasks()
        AddToLog("Reconnecting to Roblox...")
        Sleep(1000)
        if WaitForRejoin() {
            AddToLog("Reconnected Succesfully!")
            hasReconnect := true, survivalPopupDue := StadiumPlaysSurvival()
            KeepRobloxPlaced()
            SafeWinActivate(RobloxWin())
            SnapGuiToRoblox()           ; the new window may have moved since AlignRoblox
            SyncZOrder(DllCall("GetForegroundWindow", "Ptr"))
            throw MatchOver("start")
        }
        if IsGameAlive()
            throw MatchOver("lobby")
    }
}

AntiCaptcha() {
    x := 266, y := 309
    MacroToRealScreen(&x, &y)           ; OCR reads the real screen: where Roblox is
    ocrResult := OCR.FromRect(x, y, 603 - 266, 352 - 309, , 2)
    if IsLoadingScreen()
        return
    Reconnect()
    if ocrResult {
        BetterClick(414, 342)
        AddToLog("Captcha Detected: " ocrResult.Text)
        captcha := StrReplace(ocrResult.Text, " ")
        if (StrLen(captcha) <= 1 || RegExMatch(captcha, "[A-Za-z]")) {
            SendAlert("Invalid captcha, retrying.")
            BetterClick(584, 192) ; close captcha
            return
        }
        Send(RegExReplace(captcha, "[/.\-_,]"))
    } else {
        AddToLog("NO CAPTCHA FOUND.")
    }

    ClickWait(309, 386, 1500) ; select
    ClickWait(383, 221, 500)

    if WaitUntil(() => Seen(MatchmakingQueue) || IsLoadingScreen(), 10000)
        return
    if Seen(LoadingScreen, R_WAITING_ROOM) || IsVoteStartVisible()
        return
    Reconnect()
}
