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

; Legend Stages "Select World" list (user's captures 21/12/2026, UPD 21.6.0):
; map -> [scrolls, x, y]. No scroll: Magic Hills (232), Spirit Invasion,
; Space Center, Fabled Kingdom, Ruined City. 1 scroll: Dungeon Throne at
; 424-454 (420 was the gap above it). 2 scrolls: Dungeon Throne 355, Rain Village 405.
global LEGEND_WORLDS := Map(
    "Magic Hills",    [0, 695, 232],
    "Dungeon Throne", [1, 695, 438]
)
; Legend Stage 1 / 2 / 3 buttons (240 / 275 / 310; SelectStage clicked 270 /
; 300: stage 3 on its top edge)
global PT_LEGEND_STAGES := [[290, 240], [290, 275], [290, 310]]

; Raids: name -> {map: point in the raid list, act: act number}
global RAIDS := Map(
    "Sacred Planet Act4",       { map: [720, 290], act: 4 },
    "Ruined City (The Menace)", { map: [720, 390], act: 1 }
)

; Portals (inventory -> portals tab -> search)
global PORTALS := Map(
    "Shibuya Portal", {
        tab: [540, 225], search: "Shibuya",
        text: ShibuyaPortalText, textRegion: "",
        use: [330, 370],
        fallback: "Shibuya District Infinite"
    },
    "Deception Portal", {
        tab: [435, 225], search: "Deception",
        text: DeceptionPortalText, textRegion: [295, 215, 400, 250],
        use: [350, 380],
        fallback: "Dungeon"
    }
)

global currentActivity := "none"
global legendStageOrder := 1    ; rotation used by "Legend Stage 1-2-3"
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
        return GoToInfinite(m[1], !PlayMatchmaking(playItem := mode))
    if RegExMatch(mode, "^(Dungeon Throne|Magic Hills) Legend Stage (1-2-3|1|2|3)$", &m) {
        n := NextLegendStage(m[2])
        playItem := m[1] " Legend Stage " n
        return GoToLegendStage(m[1], n, !PlayMatchmaking(playItem))
    }
    if RAIDS.Has(mode)
        return GoToRaid(mode, !PlayMatchmaking(playItem := mode))
    if PORTALS.Has(mode)
        return GoToPortal(mode)

    switch mode {
        case "Dungeon":               GoToDungeon()
        case "Cursed Womb":           GoToCursedWomb()
        case "Infinity Castle":       GoToInfinityCastle(!PlayMatchmaking(playItem := mode))
        case "Summer Event":          GoToSummerEvent(!PlayMatchmaking(playItem := mode))
        case "Misty Village - Day":   GoToMistyVillage("Day", !PlayMatchmaking(playItem := mode))
        case "Misty Village - Night": GoToMistyVillage("Night", !PlayMatchmaking(playItem := mode))
        case "Misty Village - Blood Moon": GoToMistyVillage("BloodMoon", !PlayMatchmaking(playItem := mode))
        case "Misty Tower":           GoToMistyTower(!PlayMatchmaking(playItem := mode))
        case "Stadium Climb", "Stadium Fight", "Stadium Survival":
            ; Lib/Stadium.ahk (Climb at floor 200: Fight; Fight lost: Climb back;
            ; Survival with no Host Key left: players joined, or Fight)
            StadiumSurvivalPlan()            ; new Host Keys at 00:00 UTC: own Survival again
            GoToStadiumFight(StadiumPlaysFight(), StadiumPlaysSurvival())
        case "Artifacts":             GoToArtifacts(1, !PlayMatchmaking(playItem := mode))
        case "Artifacts2":            GoToArtifacts(2, !PlayMatchmaking(playItem := mode))
        default:                      SendAlert("Unknown activity: " mode)
    }
}

; Activity selected in the UI (can be overridden at runtime, e.g. low HP in dungeon)
CurrentMode() {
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
    global lastStartSolo := solo      ; end of match: Replay (solo) or Find Match (Match.ahk)
    if solo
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
    if !WeeklyPopUpSeen()
        return false
    AddToLog("'Don't Miss Out!' window closed")
    ClickWait(PT_WEEKLY_CLOSE[1], PT_WEEKLY_CLOSE[2], 500)
    return true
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

; Stage to play: "1", "2", "3" or "1-2-3" (rotates 1 -> 2 -> 3 each run)
NextLegendStage(stage) {
    global legendStageOrder
    if (stage != "1-2-3")
        return Integer(stage)
    n := legendStageOrder
    legendStageOrder := (legendStageOrder >= 3) ? 1 : legendStageOrder + 1
    return n
}

; stage: "1", "2", "3" or "1-2-3"
GoToLegendStage(mapName, stage, solo := true) {
    n := NextLegendStage(stage)

    SetActivity(StrReplace(mapName, " ") "Leg" n, "Going To " mapName " LegendStage" n)
    GoToPlayWaitingRoom(3)
    FindWeeklyPopUp()
    ClickWait(PT_LEGEND_TAB[1], PT_LEGEND_TAB[2], 1000)
    ClickWait(PT_STAGE_LIST[1], PT_STAGE_LIST[2], 500)   ; first world (Magic Hills), mouse over the list
    place := LEGEND_WORLDS.Has(mapName) ? LEGEND_WORLDS[mapName] : [0, PT_STAGE_LIST[1], PT_STAGE_LIST[2]]
    if (place[1] > 0) {
        ScrollDown(place[1])
        ClickWait(place[2], place[3], 500)
    }
    pt := PT_LEGEND_STAGES[n]
    ClickWait(pt[1], pt[2], 1000)
    PlaySolo(solo)
}

; ==============================================================================
; Raids / Challenges / Infinity Castle
; ==============================================================================
GoToRaid(raidName, solo := true) {
    raid := RAIDS[raidName]
    SetActivity(StrReplace(raidName, " "), "Going To " raidName)
    ClickWait(PT_AREAS[1], PT_AREAS[2], 500)
    ClickWait(PT_RAID_AREA[1], PT_RAID_AREA[2], 1000)
    HoldKey("w", 600)
    Sleep(500)
    HoldKey("a", 5000)
    Sleep(500)
    FindWeeklyPopUp()
    ClickWait(raid.map[1], raid.map[2], 500)
    SelectStage(raid.act)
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
            return GoToMistyVillage("Day", !PlayMatchmaking(playItem))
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
GoToPortal(portalName) {
    portal := PORTALS[portalName]
    SetActivity(StrReplace(portalName, " ") "s", "Going To " portalName)
    ClickWait(PT_INVENTORY[1], PT_INVENTORY[2], 1000)
    ClickWait(portal.tab[1], portal.tab[2], 1000)
    ClickWait(530, 190, 1000)  ; search box
    Send(portal.search)
    Sleep(500)
    ClickWait(220, 290, 1000)  ; first portal

    if Seen(portal.text, portal.textRegion) {
        AddToLog("Found " portalName)
        ClickWait(portal.use[1], portal.use[2], 1000)
        ClickWait(400, 350, 500)   ; play with friends
        ClickWait(400, 460, 500)   ; play
        WaitForLoadingScreen()
        return
    }

    AddToLog(portalName " not found")
    ClickWait(PT_CLOSE_LIST[1], PT_CLOSE_LIST[2], 500)
    StartActivity(portal.fallback)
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
