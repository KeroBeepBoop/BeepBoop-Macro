; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Teams.ahk - the in-game team of a preset (22/12/2026, user)
; ==============================================================================
; "Preset's team" (Main tab), saved in each preset (user: linked to the preset,
; not to the activity): "Don't change", or Team 1 to 6 = the rows of the
; game's "Switch Team" window, from the top. In the lobby, at Start and each
; time the preset changes during a run (playlist, !preset on Discord:
; Lib/Playlist.ahk), before the activity
; is started: Units > Teams > a click on the units of that row (user: anywhere
; on them selects the team), then the windows are closed.
;
; Fixed clicks (user's captures, 22/12/2026 17:41), except in the list. Never
; on SAVE (would replace the team with the units equipped now) nor CLEAR: the
; row is clicked on its units, only where its green LOAD button is seen, else
; the macro says it and plays with the team equipped. LOAD itself: only when
; the click on the units did nothing.
; Which row is it? Rows are 84 px apart and 3 fit in the window. The scroll
; bar tells how far the list went down: 1.34 px for each px of the bar (its look
; since 31/12/2026: a white outline of always the same length). No guess about
; the size of a wheel notch (100 px here).
; The row of the team in use has a green frame (the others: white): checked
; after the click.
; ==============================================================================

#Requires AutoHotkey v2.0

global TEAM_CHOICES := ["Don't change", "Team 1", "Team 2", "Team 3", "Team 4", "Team 5", "Team 6"]
global PT_UNITS     := [35, 244]       ; "Units" (K) of the left menu, same place in both lobbies
global PT_UNITS_X   := [662, 191]      ; X of its "Collection" window
global PT_TEAMS     := [463, 224]      ; "Teams" of that window (31/12/2026; before: 399, 224)
global PT_TEAMS_X   := [610, 127]      ; X of the "Switch Team" window
global PT_TEAM_LIST := [400, 300]      ; mouse here for the wheel
global TEAM_LOAD_X  := 556             ; LOAD buttons: x 528-584, read at the two ends (no letters there)
global TEAM_LOAD_ENDS := [533, 580]
global TEAM_LOAD_Y  := 231             ; the one of row 1, list at the top
global TEAM_ROW_H   := 84
global TEAM_ROW_X   := 398, TEAM_ROW_UP := 34    ; the units of a row (middle of the 4th): this far above its LOAD
global TEAM_LIST_Y  := [158, 478]      ; the list on screen
global TEAM_LOAD_H  := [17, 25]        ; a whole LOAD button is 21 px high (cut at the edges: not used)
global TEAM_BAR_X   := 609             ; scroll bar: the right side of its white outline
global TEAM_BAR_Y   := [165, 489]
global TEAM_BAR_LONG := [150, 170]     ; its length, always about 160: another one = not read right
global TEAM_BAR_STEP := 1.34           ; the list goes down that much for 1 px of the bar (measured at 100, 200 and 221 px)

global teamLoaded := 0                 ; row loaded last (0: none since Start)
global teamFailed := 0                 ; row not loaded at the last lobby visit

; Row chosen in the preset (0: don't change the team)
PresetTeam() => RegExMatch(AppConfig.InGameTeam, "^Team (\d+)$", &m) ? Integer(m[1]) : 0

; Start (StartMacro, Macro.ahk): the team may have been changed by hand since
ResetPresetTeam() {
    global teamLoaded := 0, teamFailed := 0
}

; Called in the lobby (LobbyCycle, Match.ahk): works only when the team of the
; preset is not the one loaded last. Not for the dungeon when the macro chooses
; its units (DungeonTeam.ahk), instead: another activity in its place
EquipPresetTeam(instead := false) {
    global teamLoaded, teamFailed
    team := PresetTeam()
    if (!team || team = teamLoaded || !instead && CurrentMode() = "Dungeon" && TeamWanted())
        return
    if InStadium()
        StadiumResetMenus()                      ; its menus closed (Lib/Stadium.ahk)
    if !WaitUntil(() => IsInLobby() || ReadTeamWindow().open != "", 5000, 300) {
        AddToLog("In-game team: lobby not seen, Team " team " later")
        return
    }
    AddToLog("In-game team: loading Team " team)
    loop 2 {
        FindWeeklyPopUp()                        ; over the scroll bar of the list (22/12/2026: "Team 5 was not found", Navigation.ahk)
        why := LoadTeam(team, A_Index > 1)
        path := why = "" ? "" : SaveDebugCapture("Team", , true)
        CloseTeamWindows()
        if (why = "") {
            teamLoaded := team, teamFailed := 0
            ForgetTeamSlots()
            AddToLog("In-game team: Team " team " loaded")
            return
        }
        AddToLog("In-game team: " why (path != "" ? " (capture: " path ")" : ""))
        Sleep(700)
    }
    if (teamFailed = team) {                     ; 2nd lobby visit without it: never again
        teamLoaded := team
        return
    }
    teamFailed := team                           ; a disconnect...: once more at the next visit
    SendAlert("Team " team " not loaded (" why "): playing with the team equipped now.", true)
}

; "" = the team is loaded, else what went wrong. again: 2nd try, the 1st one
; may have worked without being seen (window closed by itself after the click).
LoadTeam(team, again := false) {
    if (ReadTeamWindow().open = "") {
        ClickPoint(PT_UNITS)
        if !WaitUntil(() => ReadTeamWindow().open != "", 3000, 200)
            return "the units window did not open"
        Sleep(500)                               ; opening animation
    }
    if (ReadTeamWindow().open != "teams") {
        ClickPoint(PT_TEAMS)
        if !WaitUntil(() => ReadTeamWindow().open = "teams", 3000, 200)
            return "the Switch Team window did not open"
        Sleep(500)
    }
    y := FindTeamRow(team, &bar)
    if !y
        return "Team " team " was not found in the list"
    if (again && TeamRowInUse(y))
        return ""
    loop 3 {                                     ; its units, again, then its LOAD button
        if (A_Index < 3)
            BetterClick(TEAM_ROW_X, y - TEAM_ROW_UP)
        else
            BetterClick(TEAM_LOAD_X, y)
        if WaitUntil(() => TeamRowInUse(y), 2000, 250)
            return ""
        if (StableTeamRows(bar).Get(team, 0) != y)       ; window closed, list moved
            break
        if (A_Index = 3) {                       ; LOAD itself was pressed on the right row: loaded, only its frame is not as expected
            path := SaveDebugCapture("Team", , true)
            AddToLog("In-game team: LOAD pressed, the frame of Team " team " is not green, taken as loaded" (path != "" ? " (capture: " path ")" : ""))
            return ""
        }
    }
    return "Team " team " clicked, but its row is not the one in use"
}

; LOAD button (y) of a row: the list from the top, one wheel notch at a time;
; 0 = not there. bar: length of the scroll bar, for StableTeamRows
FindTeamRow(team, &bar) {
    bar := 0
    loop 5 {
        t := ReadTeamWindow()
        if (t.open != "teams")
            return 0
        if (!t.thumb || t.thumb[1] <= TEAM_BAR_Y[1] + 1)
            break
        WheelAt(PT_TEAM_LIST, "Up", 4)
    }
    if t.thumb                                   ; whole bar on screen: its length
        bar := t.thumb[2] - t.thumb[1] + 1
    before := ""
    loop 15 {
        rows := StableTeamRows(bar)
        if rows.Has(team)
            return rows[team]
        now := ""
        for n, y in rows
            now .= n "@" y " "
        if (now = "" || now = before)            ; nothing read, or the end of the list
            return 0
        before := now
        WheelAt(PT_TEAM_LIST, "Down", 1)
    }
    return 0
}

; The wheel with the mouse at a client point
WheelAt(pt, dir, notches, pause := 150) {
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModeMouse
    CoordMode("Mouse", "Screen")
    try MouseMove(ox + pt[1], oy + pt[2])
    finally CoordMode("Mouse", mode)
    Sleep(150)
    loop notches {
        SendInput("{Wheel" dir "}")
        Sleep(pause)
    }
    Sleep(200)
}

; Closes the windows of LoadTeam: each X only when its window is seen. False:
; one is still open. Also called before the fixed clicks that close the menus
; of Heaven's Stadium (StadiumResetMenus): two of them are on SAVE.
CloseTeamWindows() {
    loop 4 {
        switch ReadTeamWindow().open {
            case "teams": ClickWait(PT_TEAMS_X[1], PT_TEAMS_X[2], 700)
            case "units": ClickWait(PT_UNITS_X[1], PT_UNITS_X[2], 700)
            default: return true
        }
    }
    AddToLog("In-game team: a window is still open")
    return false
}

; ==============================================================================
; Reading the windows
; ==============================================================================
; Fresh capture of the two windows: color at a client point
TeamPixels() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(190 + sx, 105 + sy, 690 + sx, 495 + sy)
    return (x, y) => ft.GetColor(x + sx, y + sy, 0)
}

ReadTeamWindow() => TeamWindowFrom(TeamPixels())

; { open: "teams" (Switch Team) / "units" (Collection) / "",
;   loads: middle of each whole LOAD button seen (client y), from the top,
;   thumb: [first, last] y of the scroll bar, 0 = none }
TeamWindowFrom(px) {
    t := { open: "", loads: [], thumb: 0 }
    red(x, y) {
        c := px(x, y)
        return (c >> 16 & 0xFF) >= 200 && (c >> 8 & 0xFF) <= 60 && (c & 0xFF) <= 60
    }
    bar(y) {
        c := px(TEAM_BAR_X, y)
        return Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= 150
    }
    ; the X of each window: red, white cross in the middle. Points that are red at
    ; both its sizes: once clicked, it stays smaller (x 0.8) the next time its
    ; window opens (22/12/2026 20:33: "the units window did not open")
    if (red(610, 114) && red(594, 127) && red(626, 127) && !red(610, 127))
        t.open := "teams"
    else if (red(662, 181) && red(650, 191) && red(674, 191) && !red(662, 191))
        t.open := "units"
    if (t.open != "teams")
        return t
    first := 0, y := TEAM_LIST_Y[1]
    while (y <= TEAM_LIST_Y[2] + 1) {
        if (y <= TEAM_LIST_Y[2] && IsTeamGreen(px(TEAM_LOAD_ENDS[1], y)) && IsTeamGreen(px(TEAM_LOAD_ENDS[2], y))) {
            if !first
                first := y
        } else if first {
            if (y - first >= TEAM_LOAD_H[1] && y - first <= TEAM_LOAD_H[2])
                t.loads.Push((first + y - 1) // 2)
            first := 0
        }
        y++
    }
    first := 0, y := TEAM_BAR_Y[1] - 3
    while (y <= TEAM_BAR_Y[2]) {
        if bar(y)
            first := first ? first : y, last := y
        else if first
            break
        y++
    }
    if (first && last - first >= 20)
        t.thumb := [first, last]
    return t
}

IsTeamGreen(c) {
    r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
    return g >= 80 && g > r + 40 && g > b + 40
}

; Map(row number -> y of its LOAD button) of the rows on screen. bar: length of
; the scroll bar at the top (0 = the list does not scroll)
TeamRows(t, bar) {
    rows := Map()
    if (t.open != "teams" || (t.thumb && !bar))
        return rows
    if (t.thumb && (bar < TEAM_BAR_LONG[1] || bar > TEAM_BAR_LONG[2]) && t.thumb[1] > TEAM_BAR_Y[1] + 1)
        return rows
    down := t.thumb ? (t.thumb[1] - TEAM_BAR_Y[1]) * TEAM_BAR_STEP : 0
    for y in t.loads {
        n := Round((y - TEAM_LOAD_Y + down) / TEAM_ROW_H)
        if (n >= 0 && Abs(y - TEAM_LOAD_Y + down - n * TEAM_ROW_H) <= 12)     ; else: not read right
            rows[n + 1] := y
    }
    return rows
}

; Same rows twice (the list stopped moving), 3 s at most
StableTeamRows(bar) {
    last := ""
    loop 12 {
        rows := TeamRows(ReadTeamWindow(), bar), now := ""
        for n, y in rows
            now .= n "@" y " "
        if (now != "" && now = last)
            return rows
        last := now
        Sleep(250)
    }
    return Map()
}

; Is the row with its LOAD button at y the team in use (green frame)? The left
; side of the frame is at x 195-202.
TeamRowInUse(y) => TeamFrameGreen(TeamPixels(), y)

TeamFrameGreen(px, y) {
    n := 0
    for dy in [-40, -25, -10] {
        loop 10 {
            if IsTeamGreen(px(193 + A_Index, y + dy)) {
                n++
                break
            }
        }
    }
    return n >= 2
}
