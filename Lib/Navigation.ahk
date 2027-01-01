; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Navigation.ahk - Lobby navigation: going to every activity
; ==============================================================================
; All the click positions / walking times come from v1.7. The 22 copy-pasted
; GoToXxxInf() functions and the 6 legend stage functions are now driven by
; the tables below.
; ==============================================================================

#Requires AutoHotkey v2.0

; ---------- Lobby buttons (client coords) ----------
global PT_AREAS          := [765, 475]
global PT_PLAY_AREA      := [490, 330]
global PT_RAID_AREA      := [460, 410]
global PT_CHALLENGE_AREA := [310, 410]
global PT_INFINITY_AREA  := [296, 328]
global PT_EVENTS_BUTTON  := [85, 300]   ; "Play" button on the left: opens the "Pick Teleport" menu
; "Pick Teleport" menu (13/12/2026, 2 x 2 cards): Heaven's Stadium (286, 250),
; Summer Event (513, 250), Misty Village (286, 390), Regular Stages (513, 390).
; Before it was one row: Summer (270, 330), Misty (400, 330).
global PT_TELEPORT_SUMMER := [513, 250]
global PT_TELEPORT_MISTY  := [286, 390]   ; Heaven's Stadium card: PT_TELEPORT_STADIUM (Lib/Stadium.ahk)
global PT_INVENTORY      := [30, 302]
global PT_STAGE_LIST     := [720, 241]   ; first map of the list ("namek planet thing")
global PT_LEGEND_TAB     := [700, 150]
global PT_WEEKLY_CLOSE   := [760, 215]
global PT_CLOSE_LIST     := [660, 200]   ; close portal / key list

; ---------- Play buttons ----------
global PT_FRIENDS_ONLY   := [475, 435]
global PT_PLAY           := [400, 439]
global PT_PLAY_CONFIRM   := [340, 325]
global PT_CANCEL         := [400, 460]
global PT_MATCHMAKING    := [469, 340]
global PT_FRIENDS_ONLY_2 := [400, 365]   ; Misty / Infinity Castle start screen
global PT_MODE_PLAY_HERE := [286, 330]   ; Misty "Select Mode" popup (after Select): Play Here
global PT_MODE_FIND      := [400, 330]   ;   Find Match (Auto is at 514, 330: never clicked)
global MODE_POPUP_WAIT   := 2000         ; ms: longest wait for that popup after Select
global PT_BLOOD_MOON     := [700, 295]   ; Night Stages "Select World": 2nd world, under Misty Village (208-262)
global R_BLOOD_MOON_SLOT := [640, 288, 760, 312]   ; client zone of that 2nd world (BloodMoonListed)
global BLOOD_MOON_EMPTY_DIFF := 8        ; empty list = 0x101010 (+/- 1): more = something there
global PT_START_2        := [400, 450]

; Infinite stages, in the order of the in-game list: [name, scrolls, x, y]
; scrolls = 0 means the map is visible without opening/scrolling the list.
global INFINITE_STAGES := [
    ["Planet Greenie",   0,  720, 241],
    ["Walled City",      0,  690, 300],
    ["Snowy Town",       0,  690, 350],
    ["Sand Village",     0,  690, 400],
    ["Navy Bay",         1,  690, 350],
    ["Fiend City",       1,  690, 420],
    ["Spirit World",     2,  690, 380],
    ["Ant Kingdom",      2,  690, 420],
    ["Magic Town",       3,  690, 390],
    ["Haunted Academy",  3,  700, 425],
    ["Magic Hills",      4,  690, 400],
    ["Space Center",     4,  690, 420],
    ["Alien Spaceship",  5,  690, 380],
    ["Fabled Kingdom",   5,  690, 420],
    ["Ruined City",      6,  690, 400],
    ["Puppet Island",    6,  690, 440],
    ["Virtual Dungeon",  7,  690, 390],
    ["Snowy Kingdom",    7,  690, 440],
    ["Dungeon Throne",   8,  690, 420],
    ["Mountain Temple",  8,  690, 450],
    ["Rain Village",     9,  690, 420],
    ["Shibuya District", 10, 690, 420]
]

; "Select World" lists of the Legend Stages and of the raids (user's captures 21 and
; 26/12/2026, UPD 21.6.0): map -> [scrolls, x, y]. A map every 52 px, 100 px per scroll; more
; scrolls than needed = the end of the list (it stops there, 7 px lower with a map chosen).
global LEGEND_WORLDS := Map(
    "Magic Hills",               [0, 720, 241],
    "Spirit Invasion",           [0, 695, 285],
    "Space Center",              [0, 695, 337],
    "Fabled Kingdom (Generals)", [0, 695, 389],
    "Ruined City (Midnight)",    [0, 695, 438],
    "Virtual Dungeon (Bosses)",  [1, 695, 392],
    "Dungeon Throne",            [1, 695, 438],
    "Rain Village",              [4, 695, 412]
)
global RAID_WORLDS := Map(
    "Ant Kingdom (Midnight)",          [0, 720, 235],
    "Sacred Planet",                   [0, 720, 290],
    "Strange Town",                    [0, 720, 339],
    "Ruined City (The Menace)",        [0, 720, 390],
    "Cursed Festival",                 [0, 720, 440],
    "Future City (Tyrant's Invasion)", [1, 720, 395],
    "Storm Hideout",                   [2, 720, 346],
    "Future City",                     [2, 720, 398],
    "Nightmare Train",                 [5, 720, 364],
    "Sand Village",                    [5, 720, 415]
)
; Buttons of the stages / acts (the same on both screens). Of the 6th one only the top shows
; (398-402): clicked there (Stage6Chosen)
global PT_LEGEND_STAGES := [[290, 240], [290, 275], [290, 310], [290, 344], [290, 379], [290, 400]]
global PT_STAGE_6_MARK  := [292, 395]    ; light border of the 6th one once chosen, dark before
global PT_STAGE_6_DOWN  := [290, 388]    ; the 6th one with its list scrolled down

; Portals (inventory -> portals tab -> search)
; fallback: none left, the Infinite that gives this portal (user 29/12/2026: "tu fais les infinites
; pour avoir les portails"; none gives Deception: Shibuya, never the Dungeon, user 29/12), then the lobby and the portal again.
; map: its key in MAP_INTROS, read on the panels (user's captures 29/12/2026 13:53). text: old
; picture of the name, "" = none needed: the name is read (PortalRead)
global PORTALS := Map(
    "Shibuya Portal", {
        search: "Shibuya", text: ShibuyaPortalText, map: "ShibuyaDistrict",
        fallback: "Shibuya District Infinite"
    },
    "Deception Portal", {
        search: "Deception", text: DeceptionPortalText, map: "AssassinPark",
        fallback: "Shibuya District Infinite"
    },
    "Noble Portal", {
        search: "Noble", text: "", map: "MountainTemple",
        fallback: "Mountain Temple Infinite"
    },
    "Eclipse Portal", {
        search: "Eclipse", text: "", map: "OtherwordlyPlane",
        fallback: "Snowy Kingdom Infinite"
    },
    "Puppet Portal", {
        search: "Puppet", text: "", map: "PuppetIsland",
        fallback: "Puppet Island Infinite"
    },
    "Demon Leader's Portal", {
        search: "Demon Leader", text: "", map: "FabledKingdom",
        fallback: "Fabled Kingdom Infinite"
    },
    ; 29/12/2026, user: Explosion Mage and Sky come from the Summer Event, the 2 others from Shibuya
    "Explosion Mage's Portal", {
        search: "Explosion Mage", text: "", map: "HauntedAcademySummer",
        fallback: "Summer Event"
    },
    "Restriction Portal", {
        search: "Restriction", text: "", map: "ShibuyaDistrict",
        fallback: "Shibuya District Infinite"
    },
    "Divine Treasure Portal", {
        search: "Divine Treasure", text: "", map: "ShibuyaDistrict",
        fallback: "Shibuya District Infinite"
    },
    "Sky Portal", {
        search: "Sky", text: "", map: "SkyIsland",      ; its tier is chosen (SkyPortal.ahk)
        fallback: "Summer Event"
    }
)
global PT_NEXT_PORTAL   := [488, 121]   ; end screen: yellow "Pick Next Portal", right of "Return to lobby" (user's captures 29/12/2026 14:17)
global PORTAL_NAME_MISSES := 3           ; wrong letters at most in a name read on a panel
; Inventory window measured on the captures of 27/12/2026 01:51 (UPD 21.6): the tabs are
; 205-222 high, the search box 163-186. The old clicks (225, 190) were just under them.
global PT_INV_PORTALS    := [532, 214]   ; "Portals" tab
global PT_INV_SEARCH     := [500, 174]
global PT_INV_FIRST      := [220, 290]   ; first card
global PT_INV_CLOSE      := [660, 180]   ; red cross
global PT_PORTAL_FRIENDS := [400, 352]   ; "Open Portal?": Open (Friends Only)
global PORTAL_OPEN_WAIT  := 8000         ; ms: Open clicked -> "Game will begin soon..."
global PORTAL_USE_TRIES  := 3            ; clicks on Use, while its panel stays
global PORTAL_TRIES      := 2            ; then the fallback activity

global currentActivity := "none"
global legendStageOrder := 1    ; rotation used by "Legend Stage 1-2-3" and "1-2-3-4-5-6"
global playItem := ""           ; stage started by StartActivity (Play options), "" = none

; ==============================================================================
; Activity dispatcher (activity names: see ActivitiesOf() in Settings.ahk)
; ==============================================================================
; Play options (Activity tab, Settings.ahk): Find Match or Play Here for the
; stage started (playItem), and at the end Replay or back to the lobby
; (PlayAgainChoice, Match.ahk).
StartActivity(mode) {
    global playItem := ""
    ForgetActivity()
    if RegExMatch(mode, "^(.+) Infinite$", &m)
        return GoToInfinite(m[1], !UsesMatchmaking(playItem := mode))
    if (RegExMatch(mode, LEGEND_NAME, &m) && LEGEND_WORLDS.Has(m[1])) {
        n := NextLegendStage(m[2], LegendStages(m[1]))
        playItem := m[1] " Legend Stage " n
        return GoToLegendStage(m[1], n, !UsesMatchmaking(playItem))
    }
    if IsObject(ParseRaid(mode))
        return GoToRaid(mode, !UsesMatchmaking(playItem := mode))
    if PORTALS.Has(mode)
        return GoToPortal(mode)

    switch mode {
        case "Dungeon":               GoToDungeon()
        case "Cursed Womb":           GoToCursedWomb()
        case "Infinity Castle":       GoToInfinityCastle(!UsesMatchmaking(playItem := mode))
        case "Summer Event":          GoToSummerEvent(!UsesMatchmaking(playItem := mode))
        case "Misty Village - Day":   GoToMistyVillage("Day", !UsesMatchmaking(playItem := mode))
        case "Misty Village - Night": GoToMistyVillage("Night", !UsesMatchmaking(playItem := mode))
        case "Misty Village - Blood Moon": GoToMistyVillage("BloodMoon", !UsesMatchmaking(playItem := mode))
        case "Misty Tower":           GoToMistyTower(!UsesMatchmaking(playItem := mode))
        case "Stadium Climb", "Stadium Fight", "Stadium Survival":
            ; Lib/Stadium.ahk (Climb at floor 200: Fight; Fight lost: Climb back;
            ; Survival with no Host Key left: players joined, or Fight)
            StadiumSurvivalPlan()            ; new Host Keys at 00:00 UTC: own Survival again
            GoToStadiumFight(StadiumPlaysFight(), StadiumPlaysSurvival())
        case "Artifacts":             GoToArtifacts(1, !UsesMatchmaking(playItem := mode))
        case "Artifacts2":            GoToArtifacts(2, !UsesMatchmaking(playItem := mode))
        default:                      SendAlert("Unknown activity: " mode)
    }
}

; Find Match for this stage? The box of the Activity tab, for the host of a party too
; (user 30/12/2026; before: always Play Here with a party)
UsesMatchmaking(item) => PlayMatchmaking(item)

; Activity selected in the UI (can be overridden at runtime, e.g. low HP in dungeon)
CurrentMode() {
    if PartyGuest()                      ; the host chooses (Party.ahk)
        return PARTY_GUEST
    return (modeOverride != "") ? modeOverride : AppConfig.Mode
}

; ==============================================================================
; Shared steps
; ==============================================================================
; Select opens a "Select Mode" popup (Play Here / Find Match / Auto): Misty
; Village first (UPD 21.5, 09/12/2026), then the Summer Event and many other
; modes (user 17/12/2026: "regarde partout s'il y a Play Here, Find Match ou
; Auto, et clique que sur Find Match ou Play Here"). The old clicks missed it:
; the confirm click is between Play Here and Find Match, the matchmaking
; click (469, 340) is on Auto. Every start goes through the popup: Play Here
; (solo) or Find Match, never Auto. No popup within MODE_POPUP_WAIT: the old
; buttons (screens without it).
PlaySolo(solo := true) {
    PlayMisty(solo)
}

PlayMisty(solo := true) {
    solo := solo || PartyFindFails()
    global lastStartSolo := solo      ; end of match: Replay (solo) or Find Match (Match.ahk)
    if (solo && !PartyHost())         ; the party may not be friends
        ClickWait(PT_FRIENDS_ONLY[1], PT_FRIENDS_ONLY[2], 500)
    ClickPoint(PT_PLAY)
    if WaitUntil(() => Seen(SelectModeText, R_SELECT_MODE), MODE_POPUP_WAIT) {
        AddToLog("Select Mode: " (solo ? "Play Here" : "Find Match"))
        pt := solo ? PT_MODE_PLAY_HERE : PT_MODE_FIND
        ClickWait(pt[1], pt[2], 500)
        if !solo
            AntiCaptcha()
        return
    }
    if solo {
        ClickWait(PT_PLAY_CONFIRM[1], PT_PLAY_CONFIRM[2], 500)
        ClickWait(PT_CANCEL[1], PT_CANCEL[2], 500)
    } else {
        ClickWait(PT_MATCHMAKING[1], PT_MATCHMAKING[2], 2000)
        AntiCaptcha()
    }
}

; "Friends only" + "Start" on the Misty / Infinity Castle style start screen
StartFriendsOnly(delay := 200) {
    if !PartyHost()
        ClickWait(PT_FRIENDS_ONLY_2[1], PT_FRIENDS_ONLY_2[2], delay)
    ClickPoint(PT_START_2)
}

GoToPlayArea() {
    ClickWait(PT_AREAS[1], PT_AREAS[2], 500)
    ClickWait(PT_PLAY_AREA[1], PT_PLAY_AREA[2], 500)
}

GoToPlayWaitingRoom(roomNumber := 1) {
    GoToPlayArea()
    SendInput("{shift up}")
    Sleep(50)
    SendInput("{shift down}")
    HoldKey("d", (roomNumber - 1) * 1050 + 900)
    Sleep(500)
    HoldKey("w", 1800)
    SendInput("{shift up}")
    KeyWait("shift")
    Sleep(1000)
}

; "Don't Miss Out!" (this week's Tournament, today's Daily Challenge): a small
; window of the lobby, at the right of the screen (client 590-770, 205-330). It
; hides the stage lists, Quests and the scroll bar of the teams, and its green
; Accept starts something else: closed with its red X. Known by its colors since
; 23/12/2026: the picture of its X (WeekTournament) never matched since the new
; font of 10/12/2026 (0 of 168 captures with this window).
FindWeeklyPopUp() {
    CloseGameWindows()                       ; the other windows the lobby opens by itself (Match.ahk)
    ClosePlayerProfile()
    if !WeeklyPopUpSeen()
        return false
    AddToLog("'Don't Miss Out!' window closed")
    ClickWait(PT_WEEKLY_CLOSE[1], PT_WEEKLY_CLOSE[2], 500)
    return true
}

; The profile of another player (units, titles), opened by a click that fell on them: it stays over
; the "Select World" list until its red X is clicked. In the night of 27/12/2026 the way to Shibuya
; Infinite was made 5 times in 5 minutes, then 11 times in 15, for nothing.
; In a match it is higher, and lower again with the party's box above it: its X is looked for there.
; 27/12/2026 21:17 (user): never closed in a party, it hid the right of the field and the wall clicked
; there was refused.
global PT_PROFILE_X  := [765, 212]       ; lobby
global PROFILE_X_LOOK := [718, 100, 225] ; match: x, and y from .. to (156 with a party of 2); lobby too (212, 29/12/2026)
ClosePlayerProfile() {
    if !PlayerProfileSeen(&x, &y)
        return false
    ClickPoint([x, y])
    gone := WaitUntil(() => !PlayerProfileSeen(), 1000)
    AddToLog("Another player's profile " (gone ? "closed" : "still open"))
    Sleep(200)
    return gone
}

; The same under the window of the dungeon, that hides all of it but its X and its right edge: "Battle" and the name of a curse do nothing then
; (01/01/2027 14:52). Only looked for with that window open
CoveredProfileSeen(&y := 0) {
    look := PROFILE_X_LOOK, cols := 25, rows := look[3] - look[2] + 1, px := GridColors(look[1] - 12, look[2], cols, rows)
    loop rows - 16 {                                           ; the white cross in the middle of the red, on its four sides
        i := (A_Index + 7) * cols + 13
        if (White(px[i]) && Red(px[i - 10]) && Red(px[i + 10]) && Red(px[i - 8 * cols]) && Red(px[i + 8 * cols]) && White(px[i - 3 * cols - 3]) && White(px[i + 3 * cols + 3])) {
            y := look[2] + A_Index + 7
            return true
        }
    }
    return false
    Red(c) => (c >> 16 & 0xFF) >= 190 && (c >> 8 & 0xFF) <= 70 && (c & 0xFF) <= 100
    White(c) => Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= 170
}

PlayerProfileSeen(&x := 0, &y := 0) {
    if ProfileWindowAt(PT_PROFILE_X[1], PT_PROFILE_X[2]) {
        x := PT_PROFILE_X[1], y := PT_PROFILE_X[2]
        return !WeeklyPopUpSeen()        ; (over the list of the teams: Load and Accept, two green bars too)
    }
    ; one look at the column of its X: red on both sides of the white
    look := PROFILE_X_LOOK, cols := 17, px := GridColors(look[1] - 8, look[2], cols, look[3] - look[2] + 1)
    loop look[3] - look[2] + 1 {
        i := (A_Index - 1) * cols
        if (IsRed(px[i + 1]) && IsWhite(px[i + 9]) && IsRed(px[i + 17]) && ProfileWindowAt(look[1], at := look[2] + A_Index - 1)) {
            x := look[1], y := at
            return true
        }
    }
    return false
    IsRed(c) => (c >> 16 & 0xFF) >= 150 && (c >> 16 & 0xFF) - Max(c >> 8 & 0xFF, c & 0xFF) >= 80
    IsWhite(c) => Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= 170
}

; The window whose red X is at x, y: its two green tabs (Units, Titles) and the dark between them
ProfileWindowAt(x, y) {
    return ShowsColour("white", x, y) && ShowsColour("red", x - 8, y - 6) && ShowsColour("red", x + 8, y)
        && ShowsColour("green", x - 189, y + 84) && ShowsColour("green", x - 135, y + 84) && ShowsColour("green", x - 125, y + 84) && ShowsColour("green", x - 71, y + 84)
        && ((c := SafePixelGetColor(x - 131, y + 77)) >= 0 && Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) <= 110)      ; a light lobby is seen through it
}

; In the room of an Infinite / a Story, no match started: only its red Cancel (no green Start above)
global PT_ROOM_CANCEL := [400, 525]
LeaveRoom() {
    if !RoomSeen()
        return false
    ClosePlayerProfile()
    ClickPoint(PT_ROOM_CANCEL)
    gone := WaitUntil(() => !RoomSeen(), 2000)
    AddToLog("Still in the room of the last start: " (gone ? "left" : "Cancel clicked, still in it"))
    Sleep(500)
    return gone
}
RoomSeen() {
    return ShowsColour("red", 348, 525) && ShowsColour("red", 452, 525) && ShowsColour("red", 360, 512) && ShowsColour("red", 440, 512)
        && !ShowsColour("red", 330, 525) && !ShowsColour("red", 470, 525) && !ShowsColour("green", 360, 465) && !ShowsColour("green", 440, 465)
}

; Its red X (white cross in the middle), and its dark left side twice
WeeklyPopUpSeen() {
    Lit(x, y, red) {
        c := SafePixelGetColor(x, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        return red ? r >= 190 && g <= 70 && b <= 75 : Max(r, g, b) <= 48
    }
    return Lit(751, 216, true) && Lit(771, 216, true) && Lit(761, 208, true) && Lit(600, 250, false) && Lit(600, 320, false)
        && PixelSeen(0xFFFFFF, 759, 214, 763, 218, 20)
}

SelectStage(n := 1) {
    ClickWait(290, 210 + n * 30, 1000)
}

; Opens the stage list and selects a map (scrolls = 0: map visible directly)
SelectMapInList(scrolls, x, y) {
    if (scrolls > 0) {
        ClickWait(PT_STAGE_LIST[1], PT_STAGE_LIST[2], 500)
        ScrollDown(scrolls)
    }
    ClickWait(x, y, 500)
}

SetActivity(name, message) {
    global currentActivity := name
    AddToLog(message)
}

; Before any start from the lobby (21/12/2026): the activity of the last match
; is forgotten. Dungeon and Buy Keys set none: after a Stadium match they kept
; "StadiumFight", and every match after it was played as the Stadium (walls,
; statues, Stadium spawn). "" = started from the lobby ("none" = the macro was
; started during a match).
ForgetActivity() {
    global currentActivity := ""
}

; ==============================================================================
; Story / Infinite / Legend stages
; ==============================================================================
GoToInfinite(stageName, solo := true) {
    stage := FindInfiniteStage(stageName)
    if !IsObject(stage) {
        SendAlert("Unknown infinite stage: " stageName)
        return
    }
    SetActivity(StrReplace(stageName, " ") "Inf", "Going To " stageName " Infinite")
    GoToPlayWaitingRoom(3)
    FindWeeklyPopUp()
    SelectMapInList(stage[2], stage[3], stage[4])
    SelectStage(1) ; Infinite
    PlaySolo(solo)
}

FindInfiniteStage(stageName) {
    for stage in INFINITE_STAGES {
        if (stage[1] = stageName)
            return stage
    }
    return ""
}

; Stage to play: a number, or "1-2-3" (rotates 1 -> 2 -> 3 each run; count: stages of the map)
NextLegendStage(stage, count := 3) {
    global legendStageOrder
    if IsInteger(stage)
        return Integer(stage)
    n := legendStageOrder > count ? 1 : legendStageOrder      ; another map before, with more stages
    legendStageOrder := (n >= count) ? 1 : n + 1
    return n
}

; A map of a "Select World" list. first: the first one, clicked before a scroll (mouse over the list)
SelectWorld(place, first) {
    if place[1] {
        ClickWait(first[1], first[2], 500)
        ScrollDown(place[1])
        Sleep(200)
    }
    ClickWait(place[2], place[3], 500)
}

; Stage / act button n of the map chosen
SelectWorldStage(n) {
    pt := PT_LEGEND_STAGES[n]
    ClickWait(pt[1], pt[2], 1000)
    if (n < 6 || Stage6Chosen())
        return
    AddToLog("Legend Stage 6 not chosen by its top edge: its list scrolled down")
    ; the mouse is still over that list
    ScrollDown(3)
    Sleep(200)
    ClickWait(PT_STAGE_6_DOWN[1], PT_STAGE_6_DOWN[2], 1000)
}

Stage6Chosen() {
    c := SafePixelGetColor(PT_STAGE_6_MARK[1], PT_STAGE_6_MARK[2])
    return ((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) >= 170 && (c & 0xFF) >= 100
}

; stage: a number, or "1-2-3" (NextLegendStage)
GoToLegendStage(mapName, stage, solo := true) {
    n := NextLegendStage(stage, LegendStages(mapName))

    SetActivity(StrReplace(mapName, " ") "Leg" n, "Going To " mapName " LegendStage" n)
    GoToPlayWaitingRoom(3)
    FindWeeklyPopUp()
    ClickWait(PT_LEGEND_TAB[1], PT_LEGEND_TAB[2], 1000)
    SelectWorld(LEGEND_WORLDS[mapName], PT_STAGE_LIST)
    SelectWorldStage(n)
    PlaySolo(solo)
}

; ==============================================================================
; Raids / Challenges / Infinity Castle
; ==============================================================================
GoToRaid(raidName, solo := true) {
    raid := ParseRaid(raidName)
    SetActivity(StrReplace(raidName, " "), "Going To " raidName)
    ClickWait(PT_AREAS[1], PT_AREAS[2], 500)
    ClickWait(PT_RAID_AREA[1], PT_RAID_AREA[2], 1000)
    HoldKey("w", 600)
    Sleep(500)
    HoldKey("a", 5000)
    Sleep(500)
    FindWeeklyPopUp()
    SelectWorld(RAID_WORLDS[raid.map], PT_STAGE_LIST)
    SelectWorldStage(raid.act)
    PlaySolo(solo)
}

GoToChallenges(solo := true) {
    SetActivity("Challenges", "Going To Challenges")
    ClickWait(PT_AREAS[1], PT_AREAS[2], 500)
    ClickWait(PT_CHALLENGE_AREA[1], PT_CHALLENGE_AREA[2], 500)
    HoldKey("s", 4500)
    Sleep(500)
    PlaySolo(solo)
}

GoToInfinityCastle(solo := true) {
    SetActivity("InfinityCastle", "Going To Infinity Castle")
    ClickWait(PT_AREAS[1], PT_AREAS[2], 1500)
    ClickWait(PT_INFINITY_AREA[1], PT_INFINITY_AREA[2], 2500)
    ReleaseKeys("a", "w")
    PlayKeys([100, "a down", 2000, "a up", 100, "w down", 800, "w up", 500, "a down", 2000, "a up", 500])
    PlaySolo(solo)
    if solo {                            ; Find Match: the queue, no start screen
        StartFriendsOnly(100)
        WaitForLoadingScreen()
    }
}

; ==============================================================================
; Events (Summer, Misty)
; ==============================================================================
; Opens the event teleporter. Returns false if we are already loading.
OpenEventTeleporter(eventButton) {
    ClickWait(PT_EVENTS_BUTTON[1], PT_EVENTS_BUTTON[2], 200)
    ClickWait(eventButton[1], eventButton[2], 500)
    ReleaseKeys("shift", "w", "a", "s", "d")
    return !IsLoadingScreen()
}

GoToSummerEvent(solo := false) {
    SetActivity("SummerEvent", "Going To Summer Event")
    if !OpenEventTeleporter(PT_TELEPORT_SUMMER)
        return
    PlayKeys([100, "w down", 3000, "a down", 1000, "w up", "a up"])
    if IsLoadingScreen()
        return
    PlaySolo(solo)
}

; stage: "Day", "Night" or "BloodMoon". "Misty Village Stages" popup: Day
; Stages (335, 330) / Night Stages (460, 330). Blood Moon = 2nd world of the
; Night Stages "Select World" list, under Misty Village, when there is one.
; Night used to click that spot too (700, 280): it started Blood Moon when
; there was one (09/12/2026). Night now keeps Misty Village (selected first).
GoToMistyVillage(stage := "Day", solo := "") {
    if (solo = "")
        solo := (stage = "Day")   ; v1.7: Day is solo, Night uses matchmaking (Blood Moon: as Night)
    SetActivity("MistyVillage" stage, "Going To Misty Village " (stage = "BloodMoon" ? "Blood Moon" : stage))
    if !OpenEventTeleporter(PT_TELEPORT_MISTY)
        return
    PlayKeys(["shift down", 100, "d down", 1000, "s down", 1000, "d up", "s up", "shift up"])

    if (stage != "Day") {
        ClickWait(460, 330, 200)
        ; Night not available (red text) -> play Day instead
        if PixelSeen(COLOR_RED_TEXT, 380, 420, 440, 470) {
            ClickWait(590, 205, 200)
            global playItem := "Misty Village - Day"
            return GoToMistyVillage("Day", !UsesMatchmaking(playItem))
        }
        if (stage = "BloodMoon") {
            Sleep(300)                       ; stage panel drawn
            FindWeeklyPopUp()
            if BloodMoonListed() {
                ClickWait(PT_BLOOD_MOON[1], PT_BLOOD_MOON[2], 300)
            } else {
                AddToLog("No Blood Moon in the world list: Misty Village Night instead")
                SetActivity("MistyVillageNight", "Going To Misty Village Night")
            }
        }
        PlayMisty(solo)
        return
    }

    ClickWait(335, 330, 200)
    PlayMisty(solo)
    if solo
        StartFriendsOnly()
}

; True when the Night Stages "Select World" list has a 2nd world (Blood Moon)
; under Misty Village. Its slot is exactly 0x101010 when empty (09/12/2026
; captures: no channel more than 1 away). A world entry can be dark too (the
; Misty Village picture), but not that flat: several of the 15 points away
; from 0x101010 = a world there.
BloodMoonListed() {
    r := R_BLOOD_MOON_SLOT, lit := 0
    for y in [r[2], (r[2] + r[4]) // 2, r[4]] {
        loop 5 {
            x := r[1] + (A_Index - 1) * (r[3] - r[1]) // 4
            c := SafePixelGetColor(x, y)
            if (c >= 0 && Max(Abs(((c >> 16) & 0xFF) - 0x10), Abs(((c >> 8) & 0xFF) - 0x10)
                    , Abs((c & 0xFF) - 0x10)) > BLOOD_MOON_EMPTY_DIFF)
                lit++
        }
    }
    return lit >= 3
}

GoToMistyTower(solo := true) {
    SetActivity("MistyTower", "Going To Misty Tower")
    if !OpenEventTeleporter(PT_TELEPORT_MISTY)
        return
    PlayKeys(["shift down", 100, "w down", 1500, "w up", "shift up"])
    HoldKey("e", 100)
    Sleep(100)
    ClickWait(PT_SKIP_DIALOGUE[1], PT_SKIP_DIALOGUE[2], 200)
    ClickWait(280, 475, 200) ; open menu
    PlaySolo(solo)           ; no "Select Mode" popup here: Start is where Select is (400, 438)
    if solo
        StartFriendsOnly()
}

; ==============================================================================
; Artifacts
; ==============================================================================
GoToArtifacts(stage := 1, solo := true) {
    global lastStartSolo
    SetActivity("Artifacts", "Going To Artifacts")
    SendInput("{shift down}")
    HoldKey("a", 2700)
    Sleep(100)
    HoldKey("s", 2700)
    Sleep(100)
    SendInput("{shift up}")
    KeyWait("shift")
    HoldKey("e", 100)
    Sleep(100)
    ClickWait(PT_SKIP_DIALOGUE[1], PT_SKIP_DIALOGUE[2], 200)
    ClickWait(280, 475, 200)                     ; open menu
    FindWeeklyPopUp()
    ClickWait(700, 230 + (stage - 1) * 60, 200)  ; select stage
    ClickWait(400, 435, 200)                     ; select
    ; Find Match (Play options, 21/12/2026; not checked in game yet): the
    ; "Select Mode" popup's Find Match, as the other activities. No popup
    ; seen: played solo as before.
    if !solo {
        if WaitUntil(() => Seen(SelectModeText, R_SELECT_MODE), MODE_POPUP_WAIT) {
            lastStartSolo := false
            AddToLog("Select Mode: Find Match")
            ClickWait(PT_MODE_FIND[1], PT_MODE_FIND[2], 500)
            AntiCaptcha()
            return
        }
        AddToLog("Artifacts: no Select Mode popup, Play Here instead of Find Match")
    }
    lastStartSolo := true
    ClickWait(335, 320, 200)                     ; play here
    ClickWait(400, 350, 200)                     ; friends only
    ClickPoint([400, 465])                       ; start

    if WaitForLoadingScreen()
        return

    ; Did not load: cancel and walk back to the lobby spawn
    ClickWait(400, 525, 100)           ; cancel
    ClickWait(PT_AREAS[1], PT_AREAS[2], 100)
    MouseMove(500, 410)
    ScrollDown(3)
    Sleep(100)
    ClickWait(500, 280, 100)           ; cursed domain
    SendInput("{shift down}")
    HoldKey("d", 1150)                 ; 1000 stopped a bit short (11/12/2026)
    HoldKey("w", 1000)
    SendInput("{shift up}")
    KeyWait("shift")
}

; ==============================================================================
; Portals / Cursed Womb
; ==============================================================================
; Inventory > Portals > search > first card > Use > Open (Friends Only) > Start
; (27/12/2026, user: "macro doesn't manage to do shibuya portals"). A portal already
; open: only Start. None left, or not opened PORTAL_TRIES times: the fallback.
GoToPortal(portalName) {
    portal := PORTALS[portalName], result := ""
    SetActivity(PortalActivity(portalName), "Going To " portalName)
    if !PortalPanelSeen()
        LeaveRoom()                          ; (the inventory can't be opened there)
    loop PORTAL_TRIES {
        result := PortalPanelSeen() ? "open" : OpenPortal(portalName, portal)
        if (result != "failed")
            break
        path := SaveDebugCapture("PortalNotOpened", , true)
        AddToLog(portalName " not opened, try " A_Index "/" PORTAL_TRIES (path != "" ? " (capture: " path ")" : ""))
        ClosePortalWindows()
    }
    if (result = "open")
        return StartPortal()
    if (result = "none") {
        AddToLog(portalName " not found")
        ClosePortalWindows()
    }
    PlayWithoutPortal(portalName)
}

; No portal left (or not opened): what the Activity tab says (user 29/12/2026: "changer en tant
; qu'utilisateur ce que tu veux faire"), the activity that gives it by default. That choice is for
; the portal of the Main tab; and a portal or a dungeon chosen there, that can't be played either,
; never asks for another one, and so on without an end
PlayWithoutPortal(portalName) {
    static inside := false
    mode := (inside || portalName != CurrentMode()) ? PORTALS[portalName].fallback : PortalInstead(portalName)
    AddToLog("Playing " mode " instead")
    outer := inside, inside := true
    try StartActivity(mode)
    finally inside := outer
}

; What the Activity tab says to play when there is none left
PortalInstead(portalName) => (AppConfig.PortalUsual || AppConfig.PortalNoneMap = portalName) ? PORTALS[portalName].fallback : AppConfig.PortalNoneMap

; "open" (its lobby, or the loading screen already), "none" = no such portal, "failed"
OpenPortal(portalName, portal) {
    if !InventorySeen() {
        ClickPoint(PT_INVENTORY)
        WaitUntil(InventorySeen, 2000)
        Sleep(400)
    }
    if ((result := UsePortal(portalName, portal)) != "used")
        return result
    WaitUntil(PortalConfirmSeen, 2000)
    Sleep(200)
    ClickPoint(PT_PORTAL_FRIENDS)
    return WaitUntil(() => PortalPanelSeen() || IsLoadingScreen(), PORTAL_OPEN_WAIT, 200) ? "open" : "failed"
}

; Inventory open: "Portals" tab (at the end of a match it opens on "All", where the search finds no
; portal, roblox2 29/12/2026 14:38) > search > first card > Use. "used", "none" (no such portal) or
; "failed"
UsePortal(portalName, portal) {
    ClosePlayerProfile()                 ; it hides the Portals tab and cards
    ClickWait(PT_INV_PORTALS[1], PT_INV_PORTALS[2], 800)
    ClickWait(PT_INV_SEARCH[1], PT_INV_SEARCH[2], 400)
    Send("{End}{BackSpace 20}")          ; what an earlier search left
    Send(portal.search)
    typed := WaitUntil(PortalSearchTyped, 1000)
    Sleep(500)
    card := PT_INV_FIRST
    if (portalName = "Sky Portal" && !(card := SkyPortalCard()))
        return typed ? "none" : "failed"
    ClickPoint(card)
    use := 0
    WaitUntil(() => use := PortalUseButton(), 1500)
    if !use
        return typed ? "none" : "failed"
    ; only the right portal is used: its name is read. Nothing read (no text reader in this
    ; Windows): the search typed, or the old picture of the name
    read := PortalRead(use, &text)
    sure := read = portalName || (read = "" && typed)
    if (!sure && (PORTALS.Has(read) || portal.text = "" || !Seen(portal.text))) {
        AddToLog("The first card is not " portalName (text != "" ? ": " Trim(SubStr(text, 1, 40)) : ""))
        return "failed"
    }
    AddToLog("Found " portalName)
    return ClickPortalUse() ? "used" : "failed"
}

; Use (or Select) clicked where it is now, and seen to answer. 29/12/2026: found, then the name was
; read, then clicked: 4 clicks out of 6 on a Sky Portal changed nothing, and one opened the profile
; of the player behind (user). Never "Open (Friends Only)" while Use is still there: that click
; fell on another card
ClickPortalUse() {
    clicked := false
    loop PORTAL_USE_TRIES {
        ClosePlayerProfile()
        if !(use := SteadyUseButton())
            return clicked
        HoverPoint(use[1], use[2])
        Sleep(120)
        if (!(now := PortalUseButton()) || Abs(now[1] - use[1]) > 4 || Abs(now[2] - use[2]) > 4)
            continue                     ; its panel moved under the mouse
        ClickPoint(use), clicked := true
        if WaitUntil(() => PortalConfirmSeen() || PortalPanelSeen() || IsLoadingScreen() || !PortalUseButton(), 1500, 100)
            return true
        AddToLog("Use clicked at " use[1] "," use[2] ", its panel is still there (" A_Index "/" PORTAL_USE_TRIES ")")
    }
    return false
}

; Twice at the same place, 0 = not there
SteadyUseButton() {
    last := 0, start := A_TickCount
    loop {
        now := PortalUseButton()
        if (now && last && now[1] = last[1] && now[2] = last[2])
            return now
        last := now
        if (A_TickCount - start > 1500)
            return 0
        Sleep(120)
    }
}

; End of a portal's match: "Pick Next Portal" > the same inventory > Use, without the lobby (user
; 29/12/2026). What comes after Use there was not seen yet: one capture per run. true: the next
; match is coming (PlayAgain waits for it). false: back to the lobby as before
PickNextPortal(portalName) {
    static shot := false
    if !WaitUntil(NextPortalSeen, 900)
        return false
    loop 2 {
        ClickPoint(PT_NEXT_PORTAL)
        if WaitUntil(InventorySeen, 2000)
            break
    }
    if !InventorySeen()
        return IsLoadingScreen()
    Sleep(400)
    global portalPicking := true
    try result := UsePortal(portalName, PORTALS[portalName])
    finally
        portalPicking := false
    if (result = "used") {
        gone := () => PortalPanelSeen() || IsLoadingScreen() || (!InventorySeen() && !PortalConfirmSeen())
        WaitUntil(() => PortalConfirmSeen() || gone(), 2000)
        if !shot
            shot := true, SaveDebugCapture("PortalPick", , true)
        if PortalConfirmSeen() {
            Sleep(200)
            ClickPoint(PT_PORTAL_FRIENDS)
        }
        if WaitUntil(gone, PORTAL_OPEN_WAIT, 200) {
            AddToLog("Pick Next Portal: " portalName)
            if PortalPanelSeen()
                StartPortal()
            return true
        }
    }
    if !shot
        shot := true, SaveDebugCapture("PortalPick", , true)
    AddToLog("Pick Next Portal: " (result = "none" ? "no " portalName " left" : portalName " not opened"))
    ClosePortalWindows()
    return false
}

; The yellow button of the end screen, and its text when Windows can read it ("Replay" and others
; are yellow too)
NextPortalSeen() {
    if !LobbyButtonVisible()
        return false
    for pt in [[411, 111], [411, 133], [565, 111], [565, 133]] {
        c := SafePixelGetColor(pt[1], pt[2]), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        if (c < 0 || r < 170 || g < 100 || r - b < 110)
            return false
    }
    said := StrLower(RegExReplace(ReadInk([406, 106, 570, 138], InkWhite, 2), "[^A-Za-z]"))
    return said = "" || LettersWrong("picknextportal", said) <= 5
}

; The portal whose panel is open, "Use" being there: its name in PORTALS, "other" = a name that
; is no known portal, "" = nothing read. The name is 241-263 px above Use, 410 on a Sky Portal
PortalRead(use, &text := "") {
    text := ReadInk([use[1] - 66, Max(0, use[2] - 424), use[1] + 66, Max(30, use[2] - 396)], InkWhite, 3)
    if ((name := PortalInText(text)) = "Sky Portal")
        return name
    for times in [2, 3] {
        text := RegExReplace(ReadInk([use[1] - 66, Max(0, use[2] - 300), use[1] + 66, use[2] - 230], InkWhite, times), "\s+", " ")
        if ((name := PortalInText(text)) != "" && name != "other")
            return name
    }
    return name
}

InkWhite(c) => (Min(c >> 16 & 255, c >> 8 & 255, c & 255) - 110) * 2

PortalInText(text) {
    said := StrLower(RegExReplace(text, "[^A-Za-z]")), best := "", bestMisses := second := 99
    if (StrLen(said) < 6)
        return ""
    for portalName in PORTALS {
        name := StrLower(RegExReplace(portalName, "[^A-Za-z]")), misses := 99
        loop Max(1, StrLen(said) - StrLen(name) + 2)          ; it may be anywhere in the text
            misses := Min(misses, LettersWrong(name, SubStr(said, A_Index, StrLen(name))))
        if (StrLen(name) < 10 && misses > 1)                  ; "skyportal": 3 wrong letters make it of any "...portal"
            continue
        if (misses < bestMisses)
            second := bestMisses, bestMisses := misses, best := portalName
        else
            second := Min(second, misses)
    }
    return bestMisses <= PORTAL_NAME_MISSES && second >= bestMisses + 2 ? best : "other"
}

PortalActivity(portalName) => StrReplace(portalName, " ") "s"

; Map of the portal just started, "" = no portal
PortalMap() {
    for portalName, portal in PORTALS
        if (currentActivity = PortalActivity(portalName))
            return portal.map
    return ""
}

StartPortal() {
    loop 3 {
        if IsLoadingScreen()
            return
        AddToLog("Portal open, Start")
        ClickPoint(PT_STADIUM_PORTAL_START)
        if WaitForLoadingScreen()
            return
    }
    AddToLog("Portal: no loading screen after Start")
}

ClosePortalWindows() {
    ClosePlayerProfile()
    if PortalConfirmSeen()
        ClickWait(546, 352, 500)         ; its Cancel
    if InventorySeen()
        ClickWait(PT_INV_CLOSE[1], PT_INV_CLOSE[2], 500)
}

; "Game will begin soon...": the same panel as the Stadium's
PortalPanelSeen() => SeenExact(StadiumPortalText, R_STADIUM_PORTAL)

; Its red cross
InventorySeen() {
    return ShowsColour("red", 645, 180) && ShowsColour("red", 677, 180)
        && ShowsColour("red", 650, 166) && ShowsColour("red", 672, 190)
}

; "Open Portal?": Open (green), Friends Only, Cancel (red)
PortalConfirmSeen() {
    return ShowsColour("green", 200, 365) && ShowsColour("green", 305, 340)
        && ShowsColour("red", 495, 365) && ShowsColour("red", 600, 340)
        && ShowsColour("dark", 326, 352) && ShowsColour("dark", 474, 352)
}

; Black letters in the search box (none when it is empty)
PortalSearchTyped() {
    black := 0
    for c in GridColors(432, 167, 64, 8, 2)
        black += Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) <= 48
    return black >= 12
}

; Middle of the green "Use" of a card's panel, 0 = not there. Delete is 5 px under it and
; the panel's height changes with the portal's modifiers: never a fixed click. Use = a green
; bar 16-24 px high with a red one just under it. "Pick Next Portal" (end of a match): one
; blue "Select" in place of the three (29/12/2026: not known, "no portal left" every time).
; Select only there and in the lower half: in the lobby, something blue at the top was taken for it,
; and its name read outside the picture stopped the macro (roblox2, 29/12/2026 16:42)
global portalPicking := false            ; "Pick Next Portal" is being used
global PORTAL_SELECT_TOP := 300          ; client y
PortalUseButton() {
    static X0 := 200, Y0 := 60, STEP := 4, COLS := 101, ROWS := 130
    grid := GridColors(X0, Y0, COLS, ROWS, STEP), found := Map()
    loop COLS {
        col := A_Index, kinds := ""
        loop ROWS {
            c := grid[(A_Index - 1) * COLS + col], r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
            kinds .= g >= 130 && g - r >= 80 && g - b >= 80 ? "g" : r >= 120 && r - g >= 80 && r - b >= 80 ? "r"
                   : b >= 150 && b - r >= 80 && b - g >= 40 ? "b" : Max(r, g, b) <= 48 ? "d" : "."
        }
        blue := !RegExMatch(kinds, "(?<!g)(g{4,6})[.d]{1,2}r{4,6}(?!r)", &m)
        if (!blue || (portalPicking && RegExMatch(kinds, "(?<=d)[.b]?(b{4,6})[.b]?(?=d)", &m, (PORTAL_SELECT_TOP - Y0) // STEP))) {
            at := m.Pos[1], key := at "|" m.Len[1] (blue ? "|b" : "")
            if !found.Has(key)
                found[key] := { n: 0, left: col, right: col, top: at, rows: m.Len[1], blue: blue }
            found[key].n++, found[key].right := col
        }
    }
    best := 0
    for , bar in found
        if (bar.n >= 10 && (!bar.blue || (bar.right - bar.left >= 24 && bar.right - bar.left <= 33))
            && (!best || (best.blue && !bar.blue) || (best.blue = bar.blue && bar.n > best.n)))
            best := bar
    return best ? [X0 + (best.left + best.right - 2) * STEP // 2, Y0 + (2 * best.top + best.rows - 3) * STEP // 2] : 0
}

GoToCursedWomb() {
    SetActivity("CursedWomb", "Going To Cursed Womb")
    GoToPlayArea()
    ReleaseKeys("a")
    PlayKeys([100, "a down", 3000, "a up", 100, "s down", 3000, "s up"])
    KeyWait("s")
    Sleep(2000)

    if Seen(CancelBuy) {
        ClickWait(89, 302, 1000)   ; play (avoids another popup)
        ClickWait(310, 420, 500)   ; cancel buy cursed key
        ClickWait(310, 420, 500)
        ReleaseKeys("s")
    }
    ClickWait(310, 420, 500)       ; cancel buy cursed key
    ClickWait(220, 290, 500)       ; click on key

    if Seen(CursedWombKey) {
        AddToLog("Key found")
        BetterClick(350, 370)      ; select key
    } else {
        AddToLog("Key not found")
        BetterClick(PT_CLOSE_LIST[1], PT_CLOSE_LIST[2])
        GoToInfinite("Haunted Academy")
    }
}
