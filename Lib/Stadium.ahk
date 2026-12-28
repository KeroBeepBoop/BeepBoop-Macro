; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Stadium.ahk - Heaven's Stadium: "Stadium Fight" (13/12/2026)
; ==============================================================================
; A tower like Infinity Castle / Misty Tower: one floor after the other.
;   lobby Play button (left) > "Pick Teleport" > Heaven's Stadium card
;   > "Stadium Elevator" popup: "Go to Floors N" (the game picks the lobby of
;     the player's floors, the number does not matter) > loading
;   > Heaven's Stadium lobby: its own place, "Elevator" where "Areas" is
;   > Play (same spot, red) > "Select Mode": Stadium Fight (Survival Mode is
;     never clicked) > floors panel: "Climb Floor N" (always the next floor)
;   > portal "Game will begin soon...": Start > "Travelling to... Heaven's Stadium"
; In the match there is no clear path, paths come from everywhere: everything
; is built in the middle, on the star where the player spawns (Spiral Lotus
; starts from the middle of the screen). Map key "HeavensStadium" (Maps tab:
; no setup by default). Vote start with no Defense placed asks "Are you sure
; you want to Start?": Start (StartedLoop, Match.ahk). End: "Next Floor" where
; Replay is in the other modes (PlayAgainChoice / ClickPlayAgain).
; Challenges, quests and the other tasks need the main lobby: at the end of a
; floor the macro goes back to the Stadium lobby (as for the other modes), then
; Elevator > Leave Stadium (LeaveStadium, called by LobbyCycle).
; ==============================================================================

#Requires AutoHotkey v2.0

; Activity names (Settings.ahk, "Heaven's Stadium" category, 14/12/2026):
;   Climb: the next floor each time ("Climb Floor N", then "Next Floor")
;   Fight: the last floor cleared again and again (repeatable farm, "Fight",
;          never "Training (Auto)"); before 14/12 "Stadium Fight" was the Climb
global STADIUM_CLIMB := "Stadium Climb"
global STADIUM_FIGHT := "Stadium Fight"
;   Survival (user 17/12/2026): Play > "Survival Mode" card > "Host Lobby (1
;   Key)" (Leaderboard never clicked) > portal > Start. Endless waves: the
;   match ends with a loss, that's normal. 56 Host Keys at most (+28 a day):
;   none left = Stadium Fight (see StadiumNoKeys)
global STADIUM_SURVIVAL := "Stadium Survival"
IsStadiumMode(mode) => (mode = STADIUM_CLIMB || mode = STADIUM_FIGHT || mode = STADIUM_SURVIVAL)

; No Host Key left ("Host Lobby (1 Key)" greyed, or it did nothing twice):
; other players' Survival joined (StadiumJoinSurvival), or Stadium Fight
; (Activity tab), until the keys come back, at 00:00 UTC (user 19/12/2026: the
; game said "More keys in 3h 6m (at 1:00 AM)" at 20:54 UTC, its 1:00 AM is the
; PC's time). The Fight going on is finished first, then Survival again.
global STADIUM_KEYS_MARGIN := 3        ; minutes after 00:00 UTC (the PC's clock may be ahead)
global STADIUM_KEYS_LATE   := 30       ; minutes after it: still no key then = looked at again soon, not the next day
global stadiumNoKeysUntil  := ""       ; UTC time (YYYYMMDDHH24MISS), "" = keys left as far as we know
StadiumNoKeys() => stadiumNoKeysUntil != ""
global stadiumJoins := false     ; no Host Key left: other players' Survival is joined. Set between two matches only
StadiumWantsJoin() => SurvivalJoinOnly() || AppConfig.SurvivalNoKeys != "Stadium Fight"
; "Own Host Keys: Never" (Activity tab, user 21/12/2026): other players' Survival only, keys kept
SurvivalJoinOnly() => AppConfig.HasOwnProp("SurvivalHostKeys") && AppConfig.SurvivalHostKeys = "Never"
; Other players' Survival should be joined now (never in Climb or Fight: 27/12/2026, a Climb with
; "Own Host Keys: Never" was taken for another player's match)
StadiumShouldJoin() => CurrentMode() = STADIUM_SURVIVAL && (SurvivalJoinOnly() || (StadiumNoKeys() && StadiumWantsJoin()))

; Before going to the Stadium: own Survival, a player's Survival, or the Fight
StadiumSurvivalPlan() {
    global stadiumJoins
    StadiumKeysBack()
    stadiumJoins := StadiumShouldJoin()
}

; When to try Survival again, seen from the UTC time now
StadiumKeysBackAt(now) {
    today := SubStr(now, 1, 8) "000000"
    if (DateDiff(now, today, "Minutes") < STADIUM_KEYS_LATE)
        return DateAdd(now, STADIUM_KEYS_LATE // 2, "Minutes")
    return DateAdd(DateAdd(today, 1, "Days"), STADIUM_KEYS_MARGIN, "Minutes")
}

; The keys are back: true once, Survival is played from then on. Called only
; between two matches (the mode must not change during one).
StadiumKeysBack() {
    global stadiumNoKeysUntil, stadiumToLobby
    if (stadiumNoKeysUntil = "" || CurrentMode() != STADIUM_SURVIVAL || DateDiff(A_NowUTC, stadiumNoKeysUntil, "Seconds") < 0)
        return false
    stadiumNoKeysUntil := "", stadiumToLobby := true
    AddToLog("Heaven's Stadium: new Host Keys (00:00 UTC), back to Survival")
    return true
}

; No Host Key left: players joined, or Fight, from now on
StadiumKeysGone(why) {
    global stadiumNoKeysUntil := StadiumKeysBackAt(A_NowUTC), stadiumJoins := StadiumWantsJoin()
    path := SaveDebugCapture("SurvivalNoKey", , true)
    AddToLog("Heaven's Stadium: no Host Key left (" why "), " (stadiumJoins ? "joining other players" : "Stadium Fight") " until "
        . FormatTime(DateAdd(A_Now, DateDiff(stadiumNoKeysUntil, A_NowUTC, "Minutes"), "Minutes"), "HH:mm") (path != "" ? " (capture: " path ")" : ""))
    if !stadiumJoins                    ; the open lobbies are in this menu
        ClickWait(PT_SURVIVAL_CLOSE[1], PT_SURVIVAL_CLOSE[2], 500)
}
; A Survival is played: with an own key, or joined
StadiumPlaysSurvival() => CurrentMode() = STADIUM_SURVIVAL && (!StadiumNoKeys() || stadiumJoins)

; Floor 200 and losses (user 17/12/2026):
;  - floor 200 is the last one: once it is cleared the floors panel has no
;    "Climb: Floor N" row (yellow, top of the list), the list starts with
;    "Floors 191-200" then Floor 200, Floor 199 (capture 17/12 09:01). The
;    Fight then plays Floor 200 (2nd row), not the 3rd one (199).
;  - Stadium Climb at the top (no Climb button, or no "Next Floor" after a
;    floor won): played as Fight from then on (Replay, heals), else the
;    climb would stop healing and lose floors (user).
;  - a Fight lost: the match's HP bar is the player HP, a loss = 0 HP = one
;    floor down (user 17/12: "you can't lose otherwise"; 14/12 15:35: 160 ->
;    159). Climb until the floor is won back, then Fight again. If the floor
;    is still there anyway (floor 200: no Climb button), the Fight is played.
global stadiumTop     := false   ; Climb mode: floor 200 reached, played as Fight
global stadiumRecover := false   ; a Fight lost: Climb until the floor fought on is won back
global stadiumToLobby := false   ; this end screen: back to the Stadium lobby (the mode changes)

global PT_STADIUM_TOP_FLOOR := [201, 275]   ; floors panel at the top: Floor 200 (2nd row)

; The Stadium is played as Fight now (Fight mode, or Climb at the top), not
; while a lost floor is climbed back
StadiumPlaysFight() {
    mode := CurrentMode()
    return !stadiumRecover && (mode = STADIUM_FIGHT || (mode = STADIUM_CLIMB && stadiumTop)
        || (mode = STADIUM_SURVIVAL && StadiumNoKeys() && !stadiumJoins))
}

; Fight or the climb back after a lost Fight: the base HP is healed, Texture
; Gums are bought
StadiumHealsBase() => IsStadiumMode(CurrentMode()) && (StadiumPlaysFight() || stadiumRecover)

; First row of the floors list: "climb" (yellow "Climb: Floor N"), "top"
; (dark red "Floors 191-200": floor 200 cleared), "" (panel not seen).
; Dark red by its hue, not an exact colour: the white frame of the floor selected under it
; lightens the bottom of the row (18/12 11:45: Floor 200 already selected, 741D26
; at the top but 87464A at the bottom, not seen as dark red: 199 was played)
StadiumFloorsTopRow() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(170 + sx, 246 + sy, 245 + sx, 258 + sy)
    yellow := 0, dark := 0
    for y in [246, 258] {
        for x in [175, 195, 215, 235] {
            c := ft.GetColor(x + sx, y + sy, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            yellow += (r >= 200 && g >= 110 && b <= 60)
            dark += (r >= 85 && r <= 170 && r - g >= 50 && r - b >= 50 && Abs(g - b) <= 25)
        }
    }
    return yellow >= 6 ? "climb" : dark >= 6 ? "top" : ""
}

; Floors lost and won back (user 18/12/2026: after a Fight lost on floor 200
; and the climb back, floor 198 was played again and again). Two causes:
;  - the loss not seen at the end (17/12 20:50, 18/12 16:49): the next Fight
;    was on 198, the last floor left (a loss on 200 costs 2 floors);
;  - one floor won back was enough to Fight again, with 2 lost.
; The floor number of the panel is read at the start and at the end of each
; match: under the floor played before = lost, climbed back until it is there
; again (200: until the floors list has no Climb row).
global stadiumGoal      := 0       ; the floor to fight on (highest one seen since the macro started; 200 at the top)
global stadiumFloorNow  := 0       ; floor number at the start of this match (0: not read)
global stadiumWasted    := false   ; this match is a Fight on a floor too low: its win wins nothing back

; Start of a Stadium match (before the walls)
StadiumFloorCheck() {
    global stadiumGoal, stadiumFloorNow, stadiumRecover, stadiumWasted
    stadiumFloorNow := 0, stadiumWasted := false
    if (!IsStadiumMode(CurrentMode()) || StadiumPlaysSurvival())
        return
    if !(stadiumFloorNow := StadiumFloorSeen())
        return
    AddToLog("Heaven's Stadium: floor " stadiumFloorNow (stadiumGoal ? " (goal " stadiumGoal ")" : ""))
    if !StadiumPlaysFight()
        return
    if (stadiumFloorNow < stadiumGoal) {
        stadiumRecover := true, stadiumWasted := true
        AddToLog("Heaven's Stadium: a lost Fight was not seen, Climb back to floor " stadiumGoal " after this match")
    } else
        stadiumGoal := stadiumFloorNow
}

; After the result of a Stadium match (end screen, before the heal)
StadiumAfterMatch(result) {
    global stadiumTop, stadiumRecover, stadiumToLobby, stadiumGoal, stadiumWasted
    stadiumToLobby := false
    if StadiumPlaysSurvival()
        SurvivalWaveDone()
    if (!IsStadiumMode(CurrentMode()) || StadiumPlaysSurvival())   ; Survival: a loss is its normal end, no endFloor lost
        return
    if (result = "win" && Seen(RetryText, R_LOBBY_BUTTON))         ; Retry: only after a lost endFloor
        result := "loss"
    endFloor := StadiumFloorSeen()
    if stadiumWasted {
        stadiumWasted := false, stadiumToLobby := true
        return
    }
    if stadiumRecover {
        if (result != "win")
            return
        ; the panel may still show the number from before the win
        won := Max(endFloor, stadiumFloorNow ? stadiumFloorNow + 1 : 0)
        if (won ? won >= stadiumGoal : stadiumGoal < 200) {        ; not read: one endFloor, as before (200: the floors list tells)
            stadiumRecover := false, stadiumToLobby := true
            AddToLog("Heaven's Stadium: floor won back, Fight again")
        } else
            AddToLog("Heaven's Stadium: floor " (won ? won : "?") " of " stadiumGoal " won back, still climbing")
        return
    }
    if StadiumPlaysFight() {
        if (result = "loss" || (endFloor && endFloor < stadiumGoal)) {
            stadiumRecover := true, stadiumToLobby := true
            AddToLog("Heaven's Stadium: Fight lost" (endFloor ? " (floor " endFloor " now)" : "") ", Climb to win it back")
        }
        return
    }
    ; Climb: floor 200 won: no "Next Floor" (Replay instead), or its number
    if (result = "win" && (endFloor >= 200
        || (!Seen(NextFloorText, R_LOBBY_BUTTON) && Seen(ReplayText ReplayText2, R_LOBBY_BUTTON)))) {
        stadiumTop := true, stadiumToLobby := true, stadiumGoal := 200
        AddToLog("Heaven's Stadium: last floor reached, Fight on it from now on")
    }
}

; The floors list is open: Fight (true) or Climb (false) now?
; row: StadiumFloorsTopRow
StadiumFightOnRow(row, fight) {
    global stadiumTop, stadiumRecover, stadiumGoal
    if (row = "top") {
        stadiumGoal := 200, stadiumRecover := false
        if (CurrentMode() = STADIUM_CLIMB)
            stadiumTop := true
        if !fight
            AddToLog("Heaven's Stadium: no Climb button (floor 200 cleared): Fight on floor 200")
        return true
    }
    if (fight && row = "climb" && stadiumGoal >= 200) {
        stadiumRecover := true
        AddToLog("Heaven's Stadium: floor 200 is not won back yet, Climb Floor")
        return false
    }
    return fight
}
; Floor number of the Stadium panel (top left, lobby and match: the last floor
; cleared), 0 when not read. Its yellow digits are compared with a small
; picture of each digit (mean of the captures of 13-18/12/2026, floors 1-200).
; Match and end screen only: the lobby's panel is drawn smaller, not read.
global STADIUM_FLOOR_ZONE := [36, 76, 71, 97]   ; client
global STADIUM_FLOOR_MIN  := 0.7               ; likeness of each digit at least (1 = the same)
global STADIUM_DIGITS := Map(
    "0", "1158840 1698884 0995488 0891088 4851058 4851058 0891088 0994488 1598884 1148840",
    "1", "00090 00990 09990 99990 00990 00990 00990 00990 00990 00090",
    "2", "1198800 1999880 1891988 8811188 0811888 0118881 1199880 1998800 8999988 1999988",
    "3", "0299710 2999971 2972897 0200497 0029971 0029995 2700297 4970497 2999995 0299710",
    "4", "0093077 0695077 0793077 0792077 0792077 6999777 6999777 0022077 0022077 0022077",
    "5", "0999990 0999990 1990000 1990000 1999900 9999990 0000990 0901990 9999980 0199800",
    "6", "0009990 0099990 0999000 0990000 4999900 9999990 9950990 4950990 0999990 0099900",
    "7", "9999931 9999991 0007920 0008922 0079201 0799202 0792001 0892000 0891001 0820000",
    "8", "0099900 0999990 0990990 2990990 0999990 0999990 2970299 2990897 0999990 0099900",
    "9", "0099900 0999990 1980990 9980990 0999998 0099990 0000990 0009980 1999900 0998000")
StadiumFloorSeen(shot := true) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, z := STADIUM_FLOOR_ZONE
    if shot
        ft.ScreenShot(z[1] + sx, z[2] + sy, z[3] + sx, z[4] + sy)
    w := z[3] - z[1] + 1, rows := [], top := 0, last := 0
    loop z[4] - z[2] + 1 {
        y := z[2] + A_Index - 1, row := [], high := 0
        loop w {
            c := ft.GetColor(z[1] + A_Index - 1 + sx, y + sy, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            if (b > 120 || g > r + 10)            ; not the panel (its ground is dark red, its digits yellow)
                return 0
            v := Max(0, Min(1, (g - 40) / 150)), row.Push(v), high := Max(high, v)
        }
        rows.Push(row)
        if (high > 0.3)
            last := A_Index, top := top ? top : A_Index
    }
    h := last - top + 1
    if (!top || h < 7 || h > 12)
        return 0
    ; 10 rows high, like the digit pictures (the panel is drawn a bit smaller at times)
    k := h / 10, wide := Min(36, Floor(w / k)), img := []
    loop 10 {
        fy := top + (A_Index - 0.5) * k - 0.5, y0 := Max(1, Min(rows.Length - 1, Floor(fy))), ty := Max(0, Min(1, fy - y0)), line := []
        loop wide {
            fx := (A_Index - 0.5) * k + 0.5, x0 := Max(1, Min(w - 1, Floor(fx))), tx := Max(0, Min(1, fx - x0))
            line.Push((rows[y0][x0] * (1 - tx) + rows[y0][x0 + 1] * tx) * (1 - ty) + (rows[y0 + 1][x0] * (1 - tx) + rows[y0 + 1][x0 + 1] * tx) * ty)
        }
        img.Push(line)
    }
    ink(x) {                                     ; a column with a digit on it
        local sum := 0
        if (x <= wide)
            loop 10
                sum += img[A_Index][x]
        return sum > 0.9
    }
    pos := 1, text := ""
    while (pos <= wide && !ink(pos))
        pos++
    while (StrLen(text) < 3 && (ink(pos) || ink(pos + 1))) {
        best := "", bestS := 0, bestX := 0
        for d, pic in STADIUM_DIGITS {
            t := StrSplit(pic, " "), tw := StrLen(t[1])
            for o in [-1, 0, 1] {
                x := pos + o
                if (x < 1 || x + tw - 1 > wide)
                    continue
                sa := sb := saa := sbb := sab := 0
                loop 10 {
                    i := A_Index
                    loop tw
                        a := Number(SubStr(t[i], A_Index, 1)) / 9, b := img[i][x + A_Index - 1], sa += a, sb += b, saa += a * a, sbb += b * b, sab += a * b
                }
                n := 10 * tw, va := saa - sa * sa / n, vb := sbb - sb * sb / n
                s := (va > 0 && vb > 0) ? (sab - sa * sb / n) / Sqrt(va * vb) : 0
                if (s > bestS)
                    best := d, bestS := s, bestX := x + tw
            }
        }
        if (bestS < STADIUM_FLOOR_MIN)
            return 0
        text .= best, pos := bestX
        while (pos <= wide && !ink(pos) && pos < bestX + 2)
            pos++
    }
    num := text = "" ? 0 : Integer(text)
    return num <= 200 ? num : 0
}

; ---------- Click points (client coords) ----------
global PT_TELEPORT_STADIUM     := [286, 250]   ; Heaven's Stadium card of "Pick Teleport" (main lobby)
global PT_STADIUM_GO_FLOORS    := [400, 441]   ; "Go to Floors N" of the Stadium Elevator popup (main lobby)
global PT_STADIUM_PUBLIC       := [334, 323]   ; "Public Lobby" of the "Public or Private?" popup (Private Lobby: 464, 323)
global PT_STADIUM_PLAY         := [85, 300]    ; Play button of the Stadium lobby
global PT_STADIUM_ENTER        := [348, 360]   ; "Enter Stadium" of the welcome popup
global PT_STADIUM_FIGHT        := [335, 325]   ; "Select Mode": Stadium Fight card
global PT_STADIUM_SURVIVAL     := [465, 325]   ; "Select Mode": Survival Mode card (capture 17/12 21:26)
global PT_SURVIVAL_HOST        := [400, 405]   ; "Host Lobby (1 Key)" of the Survival Mode menu (Leaderboard: 343, 364, never)
global PT_SURVIVAL_CLOSE       := [604, 200]   ; red X of the Survival Mode menu
; End screen of a Survival: "Replay (51/56 keys)", the yellow button right of
; "Return to lobby" (captures NoReplay 17/12 22:23 and 22:35). Its text moves
; and changes with the key count ("Keys" / "keys"): no text picture, the
; yellow of the button (604 and 666 pixels, 1 in 3 across) and a fixed click.
global PT_SURVIVAL_REPLAY      := [488, 122]
global R_SURVIVAL_REPLAY       := [405, 104, 570, 142]   ; client
global SURVIVAL_REPLAY_MIN     := 300
global PT_STADIUM_CLIMB        := [405, 393]   ; "Climb Floor N" button of the floors panel
global PT_STADIUM_LAST_FLOOR   := [201, 296]   ; floors panel: 1st floor of the open list = the last floor cleared (Fight)
global PT_STADIUM_FIGHT_CARD   := [335, 300]   ; "Fight" card of that floor ("Training (Auto)": 465, 300, never clicked)
global PT_STADIUM_START_FIGHT  := [400, 393]   ; "Start Floor N Fight" (where Climb Floor is)
global PT_STADIUM_PORTAL_START := [400, 465]   ; Start of the portal (Cancel: 400, 525)
global PT_STADIUM_PROMPT_START := [321, 344]   ; Start of "Are you sure you want to Start?" (Cancel: 478, 344)

; ---------- FindText regions (screen coords = client + 35, 46) ----------
global R_STADIUM_LOBBY       := [770, 521, 830, 551]   ; "Elevator" label (client 735-795, 475-505)
global R_STADIUM_GO_FLOORS   := [350, 466, 535, 511]   ; "Go to Floors N" (client 315-500, 420-465)
global R_STADIUM_PUBLIC_PRIVATE := [255, 256, 465, 321] ; "Public or" of "Public or Private?" (client 220-430, 210-275)
global R_STADIUM_WELCOME     := [270, 268, 495, 298]   ; client 235-460, 222-252
global R_STADIUM_SELECT_MODE := [315, 261, 555, 308]   ; client 280-520, 215-262
global R_STADIUM_CLIMB       := [390, 424, 485, 454]   ; client 355-450, 378-408
global R_STADIUM_PORTAL      := [65, 241, 235, 271]    ; client 30-200, 195-225
global R_STADIUM_PROMPT      := [285, 286, 585, 321]   ; client 250-550, 240-275
global R_SURVIVAL_MODE       := [326, 215, 543, 255]   ; "Survival Mode" title (client 291-508, 169-209)

; ---------- Waits (ms) ----------
global STADIUM_TELEPORT_WAIT := 90000   ; main lobby -> Stadium lobby (loading screen)
global STADIUM_PORTAL_WAIT   := 8000    ; Climb clicked -> portal (Start clicked after this even if the portal is not seen)
global STADIUM_LOADING_WAIT  := 30000   ; portal Start clicked -> loading screen
global STADIUM_START_TRIES   := 3       ; Play > Fight > Climb > Start tries before giving up (capture in Debug)
global STADIUM_STEP_WAIT     := 1500    ; after each fixed click of the menus

; Heaven's Stadium lobby ("Elevator" at the bottom right). Exact search: called
; by IsInLobby(), often, also during matches.
IsInStadiumLobby() {
    return SeenExact(StadiumElevatorText, R_STADIUM_LOBBY)
}

; A Stadium menu is open (the "Elevator" can be hidden: portal)
StadiumMenuOpen() {
    return SeenExact(StadiumPortalText, R_STADIUM_PORTAL)
        || SurvivalMenuSeen()
        || SeenExact(StadiumClimbText, R_STADIUM_CLIMB)
        || SeenExact(StadiumSelectModeText, R_STADIUM_SELECT_MODE)
        || SeenExact(StadiumWelcomeText, R_STADIUM_WELCOME)
}

SurvivalMenuSeen() => Seen(SurvivalModeText, R_SURVIVAL_MODE)

; "Host Lobby (1 Key)" of the Survival Mode menu: "on" (bright green, 36B20F),
; "off" (greyed: dark green 235B12, no Host Key left), "" (not seen)
SurvivalHostButton() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, n := 0, on := 0, off := 0
    ft.ScreenShot(352 + sx, 392 + sy, 448 + sx, 418 + sy)
    loop 14 {
        y := 390 + A_Index * 2
        loop 49 {
            c := ft.GetColor(350 + A_Index * 2 + sx, y + sy, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF, n++
            on += g >= 140 && g - r >= 60 && g - b >= 60
            off += g >= 65 && g < 135 && r <= 70 && g - r >= 35 && g - b >= 45
        }
    }
    return on >= n * 0.4 ? "on" : off >= n * 0.4 && on < n * 0.05 ? "off" : ""
}

; Greyed for sure: 3 looks in a row (the menu fades in)
SurvivalNoKeySeen() {
    loop 3 {
        if (A_Index > 1)
            Sleep(250)
        if (SurvivalHostButton() != "off")
            return false
    }
    return true
}

; The yellow Replay button of a Survival end screen (fresh capture)
SurvivalReplaySeen() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, r := R_SURVIVAL_REPLAY
    ft.ScreenShot(r[1] + sx, r[2] + sy, r[3] + sx, r[4] + sy)
    n := 0, y := r[2]
    while (y <= r[4]) {
        x := r[1]
        while (x <= r[3]) {
            c := ft.GetColor(x + sx, y + sy, 0), cr := (c >> 16) & 0xFF, cg := (c >> 8) & 0xFF
            n += cr >= 200 && cg >= 150 && cg <= 215 && (c & 0xFF) <= 80
            x += 3
        }
        y++
    }
    return n >= SURVIVAL_REPLAY_MIN
}
InStadium() {
    return IsInStadiumLobby() || StadiumMenuOpen()
}

; "Go to Floors N" of the Stadium Elevator popup (opened from the main lobby)
StadiumGoToFloorsSeen() {
    return Seen(StadiumGoToFloors, R_STADIUM_GO_FLOORS)
}

; "Public or Private?" popup (new, 13/12/2026) after "Go to Floors": not always
; there, so only clicked when seen (a blind click would hit the elevator).
; Public Lobby (user 19/12/2026; Private before). True when it was clicked.
StadiumPickPublicLobby() {
    if !Seen(StadiumPublicPrivate, R_STADIUM_PUBLIC_PRIVATE)
        return false
    AddToLog("Heaven's Stadium: Public or Private? -> Public Lobby")
    ClickWait(PT_STADIUM_PUBLIC[1], PT_STADIUM_PUBLIC[2], 500)
    return true
}

; Wait test while teleporting: the Stadium lobby, or the popup (Public clicked)
StadiumTeleported() {
    StadiumPickPublicLobby()
    return InStadium()
}

; fight: Fight mode (last floor cleared again), else Climb. survival: Survival
; Mode (Host Lobby); no Host Key left: Fight instead
GoToStadiumFight(fight := false, survival := false) {
    SetActivity("StadiumFight", "Going To Heaven's Stadium (" (survival ? "Survival" : fight ? "Fight" : "Climb") ")")
    if !InStadium() {
        if !IsInMainLobby() {
            AddToLog("Heaven's Stadium: neither the lobby nor the Stadium seen, trying again")
            return
        }
        ; "Public or Private?" still open from a try before: Public, then teleporting
        if !StadiumPickPublicLobby() {
            if !StadiumGoToFloorsSeen() {    ; the popup may still be open from a try before
                ClickWait(PT_EVENTS_BUTTON[1], PT_EVENTS_BUTTON[2], 200)
                ClickWait(PT_TELEPORT_STADIUM[1], PT_TELEPORT_STADIUM[2], 500)
            }
            ; 13/12/2026 (user): the card opens the "Stadium Elevator" popup, its
            ; "Go to Floors N" button teleports. Fixed click: the picture only
            ; shortens the wait, the button is clicked even when it is not seen.
            floors := WaitUntil(StadiumGoToFloorsSeen, STADIUM_STEP_WAIT, 200)
            if CloseGameWindows()                ; these clicks went under it: from the start
                return
            if !floors
                AddToLog("Heaven's Stadium: 'Go to Floors' not seen, clicked anyway")
            AddToLog("Heaven's Stadium: Stadium Elevator, Go to Floors")
            ClickPoint(PT_STADIUM_GO_FLOORS)
        }
        ReleaseKeys("shift", "w", "a", "s", "d")
        AddToLog("Heaven's Stadium: teleporting")
        covered := false
        if !WaitUntil(() => StadiumTeleported() || (covered := CloseGameWindows()), STADIUM_TELEPORT_WAIT, 500) {
            path := SaveDebugCapture("StadiumTeleport")
            AddToLog("Heaven's Stadium lobby not seen after " STADIUM_TELEPORT_WAIT // 1000 " s"
                . (path != "" ? " (capture: " path ")" : ""))
            return
        }
        if covered                           ; it came up late, over the elevator: from the start
            return
        AddToLog("Heaven's Stadium lobby")
        Sleep(1000)                          ; welcome popup / UI drawn
        PartyInStadium()                     ; host of a party: did it come along? (Party.ahk)
    }
    if survival {
        if (!stadiumJoins && !StadiumNoKeys() && (StadiumStartSurvival() || !StadiumNoKeys()))
            return
        if stadiumJoins {                    ; no Host Key left, or "Own Host Keys: Never": a player's lobby
            StadiumJoinSurvival()
            return
        }
        fight := StadiumPlaysFight()         ; no Host Key left: Fight (or the Climb back)
    }
    StadiumStartFight(fight)
}

; Opens Play > Survival Mode from the Stadium lobby; true: its title was seen
StadiumOpenSurvival() {
    if SeenExact(StadiumWelcomeText, R_STADIUM_WELCOME) {
        AddToLog("Heaven's Stadium: welcome popup, Enter Stadium")
        ClickWait(PT_STADIUM_ENTER[1], PT_STADIUM_ENTER[2], STADIUM_STEP_WAIT)
    }
    StadiumResetMenus()
    ClickWait(PT_STADIUM_PLAY[1], PT_STADIUM_PLAY[2], STADIUM_STEP_WAIT)
    ClickPoint(PT_STADIUM_SURVIVAL)
    return WaitUntil(SurvivalMenuSeen, STADIUM_STEP_WAIT, 200)
}

; Survival Mode (user 17/12/2026, captures 21:24 and 21:26): Play > Survival
; Mode card > "Host Lobby (1 Key)" > portal > Start. Fixed clicks like the
; Fight; the "Survival Mode" title only shortens the wait, and tells when Host
; Lobby did nothing: the menu still open and no portal = no Host Key left
; (twice in a row, to be sure): StadiumNoKeys, the Fight is played. Its button
; greyed: the same at once, without a click (19/12/2026).
StadiumStartSurvival() {
    noKey := 0, newLobby := true         ; newLobby: its players not waited for yet
    loop STADIUM_START_TRIES {
        if IsLoadingScreen()
            return true
        if !SeenExact(StadiumPortalText, R_STADIUM_PORTAL) {   ; portal already open: only Start
            AddToLog("Heaven's Stadium: Play > Survival Mode > Host Lobby")
            if !StadiumOpenSurvival()
                AddToLog("Heaven's Stadium: Survival Mode menu not seen, Host Lobby clicked anyway")
            else if SurvivalNoKeySeen() {
                StadiumKeysGone("Host Lobby greyed")
                return false
            }
            ClickPoint(PT_SURVIVAL_HOST)
            WaitUntil(() => SeenExact(StadiumPortalText, R_STADIUM_PORTAL) || IsLoadingScreen(), STADIUM_PORTAL_WAIT, 300)
            if IsLoadingScreen()
                return true
            if (!SeenExact(StadiumPortalText, R_STADIUM_PORTAL) && SurvivalMenuSeen()) {
                if (++noKey >= 2) {
                    StadiumKeysGone("Host Lobby did nothing twice")
                    return false
                }
                AddToLog("Heaven's Stadium: Survival Mode still open after Host Lobby, again")
                continue
            }
            newLobby := true
        }
        if newLobby {                        ; the portal before Start (each lobby opened, not only at the 1st try)
            newLobby := false
            SurvivalPortalShot("host")
            SurvivalWaitFull()               ; "Wait for a full lobby" (Activity tab)
            if IsLoadingScreen()
                return true
        }
        AddToLog("Heaven's Stadium: portal, Start")
        ClickPoint(PT_STADIUM_PORTAL_START)
        if WaitForLoadingScreen(STADIUM_LOADING_WAIT)
            return true
        AddToLog("Heaven's Stadium: no loading screen, try " A_Index "/" STADIUM_START_TRIES)
    }
    path := SaveDebugCapture("SurvivalMenu", , true)
    AddToLog("Heaven's Stadium: Survival not started" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; ==============================================================================
; No Host Key left: the Survival of other players (user 20/12/2026, captures
; 13:39 and 13:40; joining is free). Play > Survival Mode > "Open Lobbies": one
; row per lobby, its green "Join" > the portal, only "Cancel" for a guest, the
; host starts. The Cancel button gone without a loading screen = kicked.
;  - the player who kicked is tried last, and twice at most;
;  - 2 kicks in a row in this server, or no lobby to join for SurvivalSearchSec
;    (Activity tab, 60 s): Elevator > Switch Lobby Server > Public Lobby.
; Returns true when the match loads; false: to be looked at again by LobbyCycle
; (new Host Keys, choice changed). A task due: MatchOver (Leave Stadium).
; ==============================================================================
global SURVIVAL_JOIN_X       := 577         ; green "Join" of a row (563-592). The cyan button left of it (544): never clicked
global SURVIVAL_JOIN_ROWS    := [255, 382]  ; first and last row of the "Open Lobbies" list
global SURVIVAL_JOIN_WAIT    := 5000        ; ms: Join clicked -> the portal and its Cancel
global SURVIVAL_KICK_WAIT    := 8000        ; ms: Cancel gone, no loading screen, still in the lobby = kicked
global SURVIVAL_LOAD_WAIT    := 30000       ; ms: Cancel gone and the lobby too: the match may be loading
global SURVIVAL_HOST_WAIT    := 180000      ; ms: the host never starts: Cancel, another lobby
global SURVIVAL_KICKS_MAX    := 2           ; kicks in a row in a server before another server
global PT_STADIUM_SWITCH     := [462, 441]  ; "Switch Lobby Server" of the Stadium Elevator popup (capture 13/12 14:08)
global PT_STADIUM_PUBLIC_X   := [592, 205]  ; close "Public or Private?"
global STADIUM_SWITCH_WAIT   := 20000       ; ms: Public Lobby clicked -> the lobby gone

; Survival portal captures (user 21/12/2026: an option to wait for a full
; lobby, 4 players, before Start; how the players show in the portal is not
; known yet): Debug\SurvivalPortal_*.png while in a portal. Guest: at the join,
; then every SURVIVAL_PORTAL_SHOT_EVERY, SURVIVAL_PORTAL_SHOTS at most per
; lobby; host: before Start. SURVIVAL_PORTAL_SHOTS_MAX at most per run.
global SURVIVAL_PORTAL_CAPTURES  := true
global SURVIVAL_PORTAL_SHOT_EVERY := 20000
global SURVIVAL_PORTAL_SHOTS     := 4
global SURVIVAL_PORTAL_SHOTS_MAX := 40
global survivalPortalShots := 0

SurvivalPortalShot(who) {
    global survivalPortalShots
    if (!SURVIVAL_PORTAL_CAPTURES || survivalPortalShots >= SURVIVAL_PORTAL_SHOTS_MAX)
        return
    survivalPortalShots++
    path := SaveDebugCapture("SurvivalPortal_" who, , true)
    if (path != "")
        AddToLog("Survival: portal capture (" who "): " path)
}

; ==============================================================================
; Own lobby started when full (Activity tab "Wait for a full lobby", user
; 21/12/2026): the host's portal stays open until 4/4, then Start. Not full:
; the portal's own timer starts the match (user: "at the end of the timer it
; starts anyway", no time to set); Start clicked only after
; SURVIVAL_FULL_WAIT_MAX if nothing loaded. No Replay then (Match.ahk): a new lobby
; after each match. The count: "N/4" at the right of the blue bar of the
; portal panel (capture 21/12 20:42, a guest: "Waiting for the host... 2/4",
; "2" at 169-176, "/" 176-181, "4" 182-189, rows 308-319). Only "full" is
; needed: the digit before "/" is compared with the "4" after it (same font,
; same picture), no picture of each digit.
; ==============================================================================
global SURVIVAL_FULL_WAIT_MAX := 600000   ; ms: the portal's timer should have started it long before
global R_PORTAL_COUNT    := [140, 302, 200, 324]   ; client
global PORTAL_DIGIT_W    := 9        ; columns of the "4" (182-189 + 1 of margin)
global PORTAL_NUM_DX     := [-18, -10]   ; the digit before "/": that many px left of the "4" (13 for "2/4")
global PORTAL_FULL_MATCH := 0.6      ; likeness (common pixels / all pixels) of that digit and the "4"
SurvivalWaitsFull() => AppConfig.HasOwnProp("SurvivalWaitFull") && AppConfig.SurvivalWaitFull

; "full" (4/4), "open" (less), "" (no count seen). Fresh capture.
SurvivalPortalFull() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, r := R_PORTAL_COUNT, on := Map()
    ft.ScreenShot(r[1] + sx, r[2] + sy, r[3] + sx, r[4] + sy)
    y := r[2]
    while (y <= r[4]) {
        x := r[1]
        while (x <= r[3]) {
            c := ft.GetColor(x + sx, y + sy, 0)
            if (((c >> 16) & 0xFF) >= 150 && ((c >> 8) & 0xFF) >= 150 && (c & 0xFF) >= 150)
                on[x * 1000 + y] := true
            x++
        }
        y++
    }
    return PortalCountFull(on)
}

; on: the white pixels (x * 1000 + y) of R_PORTAL_COUNT
PortalCountFull(on) {
    xr := 0
    for k in on
        xr := Max(xr, k // 1000)
    four := []                               ; the "4": the last PORTAL_DIGIT_W columns
    for k in on
        if (k // 1000 > xr - PORTAL_DIGIT_W)
            four.Push(k)
    if (four.Length < 12)
        return ""
    best := 0
    loop PORTAL_NUM_DX[2] - PORTAL_NUM_DX[1] + 1 {
        dx := PORTAL_NUM_DX[1] + A_Index - 1
        loop 3 {
            dy := A_Index - 2, hits := 0, inWin := 0
            for k in four
                hits += on.Has(k + dx * 1000 + dy)
            for k in on {                    ; the pixels of the window looked at
                x := k // 1000
                inWin += x > xr - PORTAL_DIGIT_W + dx && x <= xr + dx
            }
            best := Max(best, hits / (four.Length + inWin - hits))
        }
    }
    return best >= PORTAL_FULL_MATCH ? "full" : "open"
}

SurvivalWaitFull() {
    if !SurvivalWaitsFull()
        return
    limit := SURVIVAL_FULL_WAIT_MAX, start := A_TickCount, nextShot := A_TickCount + SURVIVAL_PORTAL_SHOT_EVERY
    nextSlow := 0, gone := 0, said := ""
    AddToLog("Survival: waiting for a full lobby (4/4), else the portal's timer starts the match")
    loop {
        if IsLoadingScreen() || !SurvivalWaitsFull()
            return
        state := SurvivalPortalFull()
        if (state = "full") {
            AddToLog("Survival: lobby full (4/4), Start")
            Sleep(1000)
            return
        }
        if (state != said) {
            said := state
            AddToLog("Survival: lobby " (state = "open" ? "not full yet" : "count not seen"))
        }
        if (A_TickCount - start >= limit) {
            AddToLog("Survival: nothing loaded after " limit // 60000 " min (portal timer?), Start")
            return
        }
        if SurvivalJoined()                  ; its red Cancel: still in the portal
            gone := 0
        else if (!gone)
            gone := A_TickCount
        else if (A_TickCount - gone >= 3000) {
            if WaitForLoadingScreen(15000)   ; the portal's timer ended: the match loads by itself
                return
            AddToLog("Survival: the portal closed while waiting for players")
            return
        }
        if (A_TickCount >= nextShot) {
            nextShot := A_TickCount + SURVIVAL_PORTAL_SHOT_EVERY
            SurvivalPortalShot("host")
        }
        if (A_TickCount >= nextSlow) {
            nextSlow := A_TickCount + 2000
            CheckScheduledTasks()
        }
        Sleep(500)
    }
}

StadiumJoinSurvival() {
    kicks := 0, tried := [], closed := 0, searchStart := A_TickCount
    AddToLog("Survival: looking for a lobby to join")
    loop {
        if IsLoadingScreen()
            return true
        if StadiumJoinStop()
            return false
        if !SurvivalJoined() {
            if !SurvivalMenuSeen() {
                if (!StadiumOpenSurvival() && ++closed >= 3) {
                    path := SaveDebugCapture("SurvivalMenu", , true)
                    AddToLog("Survival: menu not seen" (path != "" ? " (capture: " path ")" : ""))
                    return false
                }
                continue
            }
            closed := 0
            if !(row := SurvivalPickLobby(SurvivalLobbies(), tried)) {
                if (A_TickCount - searchStart >= Max(AppConfig.SurvivalSearchSec, 10) * 1000) {
                    StadiumSwitchServer("no lobby to join for " Max(AppConfig.SurvivalSearchSec, 10) " s")
                    kicks := 0, tried := [], searchStart := A_TickCount
                }
                Sleep(700)
                continue
            }
            AddToLog("Survival: joining a player's lobby" (row.tries ? " (2nd try)" : ""))
            ClickPoint([SURVIVAL_JOIN_X, row.y])
            row.tries++
            if !WaitUntil(() => SurvivalJoined() || IsLoadingScreen(), SURVIVAL_JOIN_WAIT, 200) {
                AddToLog("Survival: not joined (full or closed?)")
                continue
            }
        }
        result := SurvivalWaitHost()
        if (result = "match") {
            AddToLog("Survival: the match is loading")
            return true
        }
        searchStart := A_TickCount
        if (result = "stop")
            continue                       ; StadiumJoinStop tells what to do
        kicks++
        AddToLog(result = "kicked" ? "Survival: kicked from the lobby (" kicks " in a row)" : "Survival: the host did not start, lobby left")
        if (kicks >= SURVIVAL_KICKS_MAX) {
            StadiumSwitchServer(kicks " lobbies without a match")
            kicks := 0, tried := [], searchStart := A_TickCount
        }
    }
}

; The search must stop: new Host Keys or another choice (true, LobbyCycle
; starts again), or a task / another activity (back to the main lobby; at most
; every 10 min, if Leave Stadium fails)
global survivalLeftAt := -600000
StadiumMustLeave() => StadiumNeedsMainLobby() && A_TickCount - survivalLeftAt >= 600000

StadiumJoinStop() {
    global survivalLeftAt
    CheckScheduledTasks()
    if PlaylistDue() {
        AddToLog("Next preset")
        throw MatchOver("start")
    }
    if StadiumMustLeave() {
        survivalLeftAt := A_TickCount
        throw MatchOver("start")
    }
    if (CurrentMode() != STADIUM_SURVIVAL || !StadiumShouldJoin() || (StadiumKeysBack() && !SurvivalJoinOnly()))
        return true
    Reconnect()
    return false
}

; In a player's portal: "match" (it loads), "kicked", "host" (never started,
; Cancel clicked), "stop" (a task, new keys...: Cancel clicked)
SurvivalWaitHost() {
    start := A_TickCount, gone := 0, nextSlow := 0, nextShot := A_TickCount + 1500, shots := 0
    LeaveLobby() {
        ClickPoint(PT_STADIUM_PORTAL_CANCEL)
        if !WaitUntil(() => !SurvivalJoined(), 3000, 200)
            ClickWait(PT_STADIUM_PORTAL_CANCEL[1], PT_STADIUM_PORTAL_CANCEL[2], 800)
    }
    loop {
        if IsLoadingScreen()
            return "match"
        if SurvivalJoined() {
            gone := 0
            if (A_TickCount - start >= SURVIVAL_HOST_WAIT) {
                LeaveLobby()
                return "host"
            }
            if (shots < SURVIVAL_PORTAL_SHOTS && A_TickCount >= nextShot) {
                nextShot := A_TickCount + SURVIVAL_PORTAL_SHOT_EVERY, shots++
                SurvivalPortalShot("guest")
            }
            if (A_TickCount >= nextSlow) {
                nextSlow := A_TickCount + 2000
                CheckScheduledTasks()
                if (StadiumMustLeave() || !StadiumShouldJoin() || PlaylistDue()) {
                    LeaveLobby()
                    return "stop"
                }
            }
        } else {
            if !gone
                gone := A_TickCount
            if IsVoteStartVisible()
                return "match"
            if (A_TickCount - gone >= SURVIVAL_KICK_WAIT && IsInStadiumLobby())
                return "kicked"
            if (A_TickCount - gone >= SURVIVAL_LOAD_WAIT)
                return "match"             ; neither the lobby nor the portal: PlayMatch / LobbyCycle look further
        }
        Sleep(150)
    }
}

; In a portal as a guest (or a host): its red "Cancel" at the bottom (fresh capture)
SurvivalJoined() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, n := 0
    ft.ScreenShot(350 + sx, 512 + sy, 450 + sx, 540 + sy)
    for y in [512, 518, 524, 530, 536] {
        for x in [352, 356, 360, 364, 436, 440, 444, 448] {
            c := ft.GetColor(x + sx, y + sy, 0)
            n += ((c >> 16) & 0xFF) >= 140 && ((c >> 8) & 0xFF) <= 45 && (c & 0xFF) <= 45
        }
    }
    return n >= 36
}

; Green "Join" buttons of "Open Lobbies" (fresh capture), top to bottom: {y, name}.
; name: the bright pixels of the player's name, only to know the same row again
SurvivalLobbies() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, rows := [], first := 0
    y := SURVIVAL_JOIN_ROWS[1], last := SURVIVAL_JOIN_ROWS[2]
    ft.ScreenShot(436 + sx, y - 14 + sy, 592 + sx, last + 14 + sy)
    while (y <= last + 1) {
        n := 0
        if (y <= last) {
            for x in [565, 566, 567, 568, 587, 588, 589, 590] {
                c := ft.GetColor(x + sx, y + sy, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
                n += g >= 140 && g - r >= 70 && g - b >= 90
            }
        }
        if (n >= 7) {
            if !first
                first := y
        } else if first {
            if (y - first >= 12) {
                mid := (first + y) // 2, name := ""
                loop 12 {
                    ny := mid - 14 + A_Index
                    loop 33 {
                        c := ft.GetColor(438 + A_Index * 2 + sx, ny + sy, 0)
                        name .= ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF) >= 420 ? "1" : "0"
                    }
                }
                rows.Push({ y: mid, name: name })
            }
            first := 0
        }
        y++
    }
    return rows
}

; The lobby to join: the one tried the least, 0 = none (each one twice at most
; in a server). tried: the players seen in this server, with their tries.
SurvivalPickLobby(rows, tried) {
    best := 0
    for lobby in rows {
        known := 0
        for entry in tried {
            if SurvivalSameName(entry.name, lobby.name)
                known := entry
        }
        if !known
            tried.Push(known := { name: lobby.name, tries: 0, y: 0 })
        known.y := lobby.y
        if (known.tries < 2 && (!best || known.tries < best.tries))
            best := known
    }
    return best
}

SurvivalSameName(a, b) {
    both := 0, any := 0
    loop parse a {
        other := SubStr(b, A_Index, 1)
        both += A_LoopField = "1" && other = "1", any += A_LoopField = "1" || other = "1"
    }
    return any && both / any >= 0.7
}

; Another lobby server: Elevator > Switch Lobby Server > Public Lobby. Fixed
; clicks, the pictures only shorten the waits.
StadiumSwitchServer(why) {
    static shots := 0
    AddToLog("Heaven's Stadium: " why ", another lobby server")
    out := 0
    LobbyGone() {                           ; 3 looks in a row without the lobby
        out := (IsLoadingScreen() || !IsInStadiumLobby()) ? out + 1 : 0
        return out >= 3
    }
    loop 2 {
        StadiumResetMenus()
        ClickPoint(PT_STADIUM_ELEVATOR)
        WaitUntil(() => Seen(StadiumLeaveButton, R_STADIUM_LEAVE), STADIUM_STEP_WAIT, 200)
        ClickPoint(PT_STADIUM_SWITCH)
        WaitUntil(() => Seen(StadiumPublicPrivate, R_STADIUM_PUBLIC_PRIVATE) || IsLoadingScreen(), 2500, 200)
        if !IsLoadingScreen()
            ClickPoint(PT_STADIUM_PUBLIC)
        out := 0
        if WaitUntil(LobbyGone, STADIUM_SWITCH_WAIT, 300) {
            if WaitUntil(() => !IsLoadingScreen() && InStadium(), STADIUM_TELEPORT_WAIT, 500) {
                AddToLog("Heaven's Stadium: new lobby server")
                Sleep(1000)
                return true
            }
            AddToLog("Heaven's Stadium: lobby not back after the server change")
            return false
        }
        path := SaveDebugCapture("StadiumSwitchServer", , ++shots <= 3)
        AddToLog("Heaven's Stadium: server not changed" (path != "" ? " (capture: " path ")" : ""))
        if Seen(StadiumPublicPrivate, R_STADIUM_PUBLIC_PRIVATE)
            ClickWait(PT_STADIUM_PUBLIC_X[1], PT_STADIUM_PUBLIC_X[2], 500)
        if Seen(StadiumLeaveButton, R_STADIUM_LEAVE)
            ClickWait(PT_STADIUM_ELEVATOR_X[1], PT_STADIUM_ELEVATOR_X[2], 500)
    }
    return false
}

; From the Stadium lobby to the portal Start, with fixed clicks (user,
; 13/12/2026): the buttons never move in the Stadium lobby, so a picture that
; is not recognized must not stop the macro. Before, each step waited for its
; picture: the "Climb" picture matched 1 floors panel out of 6, the macro
; clicked Play again and again. Pictures are only used where a blind click
; could do harm or is not needed: the welcome popup, a portal already open,
; closing menus. Each try: close what is open, Play > Stadium Fight card >
; Climb Floor > (portal) Start, then wait for the loading screen.
; The blind clicks land on harmless spots when their menu is not there: the
; Stadium Fight card spot is the edge of the "Climb" box of the floors panel
; (when Play opens it directly), Climb Floor is the bottom of the Select Mode
; box, Start is under the floors panel.
; fight (14/12/2026, user, captures 08:13): in the floors panel, the last floor
; cleared (1st of the open list) > its "Fight" card (never Training) >
; "Start Floor N Fight", instead of "Climb Floor N". Then the same portal.
StadiumStartFight(fight := false) {
    loop STADIUM_START_TRIES {
        if IsLoadingScreen()
            return true
        if !SeenExact(StadiumPortalText, R_STADIUM_PORTAL) {   ; portal already open: only Start
            if SeenExact(StadiumWelcomeText, R_STADIUM_WELCOME) {   ; before the reset: its X would close it without Enter
                AddToLog("Heaven's Stadium: welcome popup, Enter Stadium")
                ClickWait(PT_STADIUM_ENTER[1], PT_STADIUM_ENTER[2], STADIUM_STEP_WAIT)
            }
            StadiumResetMenus()
            AddToLog("Heaven's Stadium: Play > Stadium Fight > " (fight ? "last floor > Fight > Start Floor Fight" : "Climb Floor"))
            ClickWait(PT_STADIUM_PLAY[1], PT_STADIUM_PLAY[2], STADIUM_STEP_WAIT)
            ClickWait(PT_STADIUM_FIGHT[1], PT_STADIUM_FIGHT[2], STADIUM_STEP_WAIT)
            ; floor 200 cleared: no Climb row, the floor won is the 2nd row
            row := StadiumFloorsTopRow(), waited := 0
            while (row = "" && waited < 1000)
                Sleep(200), waited += 200, row := StadiumFloorsTopRow()
            top := (row = "top")
            fight := StadiumFightOnRow(row, fight)
            if fight {
                pt := top ? PT_STADIUM_TOP_FLOOR : PT_STADIUM_LAST_FLOOR
                ClickWait(pt[1], pt[2], STADIUM_STEP_WAIT)
                ClickWait(PT_STADIUM_FIGHT_CARD[1], PT_STADIUM_FIGHT_CARD[2], 500)
                ClickPoint(PT_STADIUM_START_FIGHT)
            } else
                ClickPoint(PT_STADIUM_CLIMB)
            ; the portal picture only shortens the wait: Start is clicked anyway
            WaitUntil(() => SeenExact(StadiumPortalText, R_STADIUM_PORTAL) || IsLoadingScreen(), STADIUM_PORTAL_WAIT, 300)
            if IsLoadingScreen()
                return true
        }
        AddToLog("Heaven's Stadium: portal, Start")
        ClickPoint(PT_STADIUM_PORTAL_START)
        if WaitForLoadingScreen(STADIUM_LOADING_WAIT)
            return true
        AddToLog("Heaven's Stadium: no loading screen, try " A_Index "/" STADIUM_START_TRIES)
    }
    path := SaveDebugCapture("StadiumMenu")
    AddToLog("Heaven's Stadium: Stadium Fight not started" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; Closes the Stadium menus before a try: by picture (CloseStadiumMenus), then
; the two close buttons by fixed clicks (Select Mode X, then floors panel X).
; Each fixed click is harmless when its menu is not open: the Select Mode X
; spot is the "Milestones" title of the floors panel, the panel X spot is the
; title bar of Select Mode or the lobby itself.
StadiumResetMenus() {
    if !CloseTeamWindows()               ; the "Switch Team" window: SAVE is under these clicks (Lib/Teams.ahk)
        return
    CloseStadiumMenus()
    ClickWait(PT_STADIUM_CLOSE_SELECT[1], PT_STADIUM_CLOSE_SELECT[2], 400)
    ClickWait(PT_STADIUM_CLOSE_PANEL[1], PT_STADIUM_CLOSE_PANEL[2], 400)
}

; ==============================================================================
; Back to the main lobby (user, 13/12/2026, captures 14:08): "Elevator" (bottom
; right) > "Stadium Elevator" popup > "Leave Stadium" (bottom left of the popup,
; "Switch Lobby Server" next to it: never clicked) > "Leave Heaven's Stadium?
; Return to Neo-Tokyo?" > Leave
; ==============================================================================
global PT_STADIUM_ELEVATOR      := [765, 470]   ; Elevator button (label "Elevator" at 765, 490)
global PT_STADIUM_LEAVE         := [305, 441]   ; "Leave Stadium" of the Stadium Elevator popup
global PT_STADIUM_LEAVE_OK      := [321, 344]   ; "Leave" of the confirmation (Cancel: 478, 344)
global PT_STADIUM_ELEVATOR_X    := [562, 157]   ; close the "Stadium Elevator" popup
global PT_STADIUM_CLOSE_SELECT  := [593, 205]   ; close "Select Mode"
global PT_STADIUM_CLOSE_PANEL   := [537, 205]   ; close the floors panel / the welcome popup
global PT_STADIUM_PORTAL_CANCEL := [400, 525]
global R_STADIUM_LEAVE          := [280, 471, 400, 504]   ; "Leave Stadium" (client 245-365, 425-458)
global R_STADIUM_LEAVE_CONFIRM  := [280, 281, 590, 324]   ; "Leave Heaven's Stadium?" (client 245-555, 235-278)
global STADIUM_LEAVE_TRIES      := 2

; The main lobby is needed: other activity chosen, a task waiting (challenge,
; keys...) or quests to check (same rule as PlayAgainChoice)
StadiumNeedsMainLobby() {
    return !IsStadiumMode(CurrentMode()) || toDoList.Length > 0 || PartyNeedsLobby()
        || (AppConfig.DoQuests && A_TickCount - lastLobbyTick > QUESTS_LOBBY_EVERY)
}

LeaveStadium() {
    static away := 0                    ; since the first time it was not left (RelaunchStuck, Match.ahk)
    away := away && A_TickCount - away.last < 300000 ? away : AwayFromLobby()       ; an old one: from the start
    AddToLog("Leaving Heaven's Stadium (Elevator > Leave Stadium)")
    loop STADIUM_LEAVE_TRIES {
        StadiumResetMenus()
        ; fixed clicks (user, 13/12/2026): the pictures only shorten the waits,
        ; each button is clicked even when its picture is not seen
        ClickPoint(PT_STADIUM_ELEVATOR)
        WaitUntil(() => Seen(StadiumLeaveButton, R_STADIUM_LEAVE), STADIUM_STEP_WAIT, 200)
        ClickPoint(PT_STADIUM_LEAVE)
        WaitUntil(() => Seen(StadiumLeaveConfirm, R_STADIUM_LEAVE_CONFIRM), STADIUM_STEP_WAIT, 200)
        ClickPoint(PT_STADIUM_LEAVE_OK)
        if WaitUntil(() => (PickPublicServer(), IsInMainLobby()), STADIUM_TELEPORT_WAIT, 500) {     ; "Back to Lobby?" can be asked
            AddToLog("Back in the main lobby")
            away := 0
            Sleep(1000)
            return true
        }
        path := SaveDebugCapture("StadiumLeave")
        AddToLog("Heaven's Stadium: not left" (path != "" ? " (capture: " path ")" : ""))
        if away.TooLong()
            RelaunchStuck(away)
        if !IsInMainLobby() && Seen(StadiumLeaveButton, R_STADIUM_LEAVE)
            ClickWait(PT_STADIUM_ELEVATOR_X[1], PT_STADIUM_ELEVATOR_X[2], 500)
    }
    return false
}

; Closes a Stadium menu left open (it can hide the Elevator button)
CloseStadiumMenus() {
    if SeenExact(StadiumPortalText, R_STADIUM_PORTAL)
        ClickWait(PT_STADIUM_PORTAL_CANCEL[1], PT_STADIUM_PORTAL_CANCEL[2], 800)
    if SeenExact(StadiumSelectModeText, R_STADIUM_SELECT_MODE)
        ClickWait(PT_STADIUM_CLOSE_SELECT[1], PT_STADIUM_CLOSE_SELECT[2], 500)
    if SurvivalMenuSeen()
        ClickWait(PT_SURVIVAL_CLOSE[1], PT_SURVIVAL_CLOSE[2], 500)
    if SeenExact(StadiumClimbText, R_STADIUM_CLIMB) || SeenExact(StadiumWelcomeText, R_STADIUM_WELCOME)
        ClickWait(PT_STADIUM_CLOSE_PANEL[1], PT_STADIUM_CLOSE_PANEL[2], 500)
}
; Heaven's Stadium: vote Yes as soon as the walls and statues are placed (user
; 17/12/2026: "no need to wait" for the countdown, but "don't start before the
; walls and the statues are placed"; the arrows are gone once it starts, 10:02).
; "Are you sure you want to Start?" -> Start. Up to 4 s. Then the sides that
; were under the vote box get their walls at once.
StadiumVoteNow() {
    global wallVoteGone
    VotePlayersLook()
    AddToLog("Heaven's Stadium: walls placed, vote Yes now")
    start := A_TickCount
    loop {
        if (A_Index <= 3 || Mod(A_Index, 4) = 0)
            BetterClick(350, 103), BetterClick(350, 100)
        Sleep(250)
        ConfirmStartWithoutDefense()
        if !VoteBoxSeen() {
            Sleep(300)
            if !VoteBoxSeen()
                break
        }
    } until (A_TickCount - start > 4000)
    wallVoteGone := !VoteBoxSeen()
    if !wallVoteGone
        AddToLog("Heaven's Stadium: vote box still there, top walls when it goes")
    else if wallLater.Length
        PlaceLaterWalls()
}

; Vote start with no Defense placed: "Are you sure you want to Start?" -> Start
ConfirmStartWithoutDefense() {
    if !Seen(StadiumStartPrompt, R_STADIUM_PROMPT)
        return false
    AddToLog("No Defense placed: Start anyway")
    ClickPoint(PT_STADIUM_PROMPT_START)
    return true
}

; ==============================================================================
; End of a Stadium match: "Extra Rewards!" and the base HP (14/12/2026)
; ==============================================================================
; Captures 14/12 14:46-14:47 (Stadium Fight, floor 158). The end screen has an
; "Extra Rewards!" panel on the right (boosts of this run): "Use Boosts"
; (green) / "Don't Use" (red). The user: always "Don't Use" for now (unused
; boosts stay). Seen by its 2 buttons: pure green 50F700 / 45D000 and red
; F70000 / D00000 on their top (y 366) and bottom (y 386) edges.
global PT_STADIUM_DONT_USE  := [700, 376]
global STADIUM_REWARD_ROWS  := [366, 386]
global STADIUM_REWARD_WAIT  := 2500    ; ms: Next seen, the panel waited for

; Base HP (top left panel, "290/400" and "Heal +100", captures 14:46-14:47):
; the bar fills x 44..99 (56 px = STADIUM_BASE_MAX HP), bright red B92A2A on
; row 102 (above the text), the rest dark red 450000. Only in Stadium Fight
; (user: not in the Climb): at the end of each match, while at least
; STADIUM_HEAL_AT, "Heal +100" (green 4AEF00 when it can heal,
; one donut each; grey "Full HP" when full).
global STADIUM_BASE_MAX     := 400     ; for the logs only (the bar is read as a part of the max)
global STADIUM_HEAL_AT      := 0.755   ; part of the max HP: at 75 % or less, Heal (one Texture Gum = 25 % of the max)
global STADIUM_HEAL_MAX     := 4       ; heals at most per match end
global STADIUM_HP_BAR       := [44, 99, 101]   ; first x, last x, first row read (101 and 102)
global PT_STADIUM_HEAL      := [155, 106]

; End screen of a Stadium match: "Don't Use" before Next. The panel can
; come in a moment after the Next button (user 14/12 15:20: Next was clicked
; before Don't Use): when Next / "XP Progress" is seen first, the panel is
; waited for STADIUM_REWARD_WAIT. Clicked again while it is still there (3
; times at most). Returns true if the panel was there.
StadiumDontUse() {
    if !ExtraRewardsSeen() {
        if !(Seen(NextText, R_NEXT_BUTTON) || Seen(NextText2, R_NEXT_BUTTON) || Seen(XPProgressText, R_XP_PROGRESS))
            return false
        start := A_TickCount
        loop {
            if (A_TickCount - start > STADIUM_REWARD_WAIT)
                return false
            Sleep(250)
        } until ExtraRewardsSeen()
    }
    ForgetStadiumWalls()                 ; end screen: no wall click over it
    if (SurvivalUsesBoosts() && SurvivalUseBoosts())       ; Survival, at the best wave (SurvivalWaves.ahk)
        return true
    loop 3 {
        AddToLog("Extra Rewards: Don't Use")
        ClickPoint(PT_STADIUM_DONT_USE)
        Sleep(700)
        if !ExtraRewardsSeen()
            return true
    }
    AddToLog("Extra Rewards: still there after 3 clicks on Don't Use")
    return true
}

; "Extra Rewards!" buttons on screen (colours a bit loose: the mouse over a
; button lightens it)
ExtraRewardsSeen() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    rows := STADIUM_REWARD_ROWS
    ft.ScreenShot(530 + sx, rows[1] - 1 + sy, 760 + sx, rows[2] + 1 + sy)
    for y in rows {
        green := 0, red := 0, n := 0
        loop 21 {
            n++
            c := ft.GetColor(540 + (A_Index - 1) * 4 + sx, y + sy, 0)
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            green += (g >= 160 && g - r >= 80 && g - b >= 100)
            c := ft.GetColor(660 + (A_Index - 1) * 4 + sx, y + sy, 0)
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            red += (r >= 170 && r - g >= 120 && r - b >= 120)
        }
        if (green >= n * 0.7 && red >= n * 0.7)
            return true
    }
    return false
}

; Base HP read on its bar (-1: bar not seen). The "24/400" text is drawn over
; the bar (17/12 09:18: its black outline on row 102 hid the bar, no heal at
; 24 HP): rows 101 and 102 are read, the cleaner one is kept, and a few
; pixels of text are allowed (bright red = HP, dark red = HP lost).
StadiumBaseHP() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    b := STADIUM_HP_BAR, w := b[2] - b[1] + 1
    ft.ScreenShot(b[1] - 2 + sx, b[3] + sy, b[2] + 3 + sx, b[3] + 1 + sy)
    best := -1, bestRed := 0
    loop 2 {
        y := b[3] + A_Index - 1
        c := ft.GetColor(b[2] + 1 + sx, y + sy, 0)          ; white edge after the bar
        if (((c >> 16) & 0xFF) < 200 || ((c >> 8) & 0xFF) < 200)
            c := ft.GetColor(b[2] + 2 + sx, y + sy, 0)
        if (((c >> 16) & 0xFF) < 200 || ((c >> 8) & 0xFF) < 200)
            continue
        fill := 0, red := 0, x := b[1]
        while (x <= b[2]) {
            c := ft.GetColor(x + sx, y + sy, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF
            if (r >= 150 && g <= 70)
                fill := x - b[1] + 1, red++
            else if (r >= 40 && r <= 100 && g <= 25)
                red++
            x++
        }
        if (red >= w * 0.75 && red > bestRed)
            best := fill, bestRed := red
    }
    return best < 0 ? -1 : Round(best / w * STADIUM_BASE_MAX)
}

; Part of the max HP (0..1, -1: bar not seen)
StadiumBasePart() {
    hp := StadiumBaseHP()
    return hp < 0 ? -1 : hp / STADIUM_BASE_MAX
}

; "Heal +100" green (it can heal)
StadiumHealReady() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(144 + sx, 102 + sy, 168 + sx, 102 + sy)
    n := 0
    loop 7 {
        c := ft.GetColor(144 + (A_Index - 1) * 4 + sx, 102 + sy, 0)
        n += (((c >> 8) & 0xFF) >= 190 && ((c >> 16) & 0xFF) <= 110)
    }
    return n >= 5
}

; End of each Fight match (and of the climb back after a lost Fight, user
; 17/12: "heal every game"; not in a plain Climb): heals while the player HP
; is at 75 % of its max or less (user 17/12: 25 % of the max missing, not
; 25 HP; one heal = 25 % of the max: nothing wasted). The bar is read as a
; part of its length: right whatever the max (Max Health upgrades).
HealStadiumBase() {
    global stadiumGumsUsed
    if !StadiumHealsBase()
        return
    loop STADIUM_HEAL_MAX {
        part := StadiumBasePart()
        if (part < 0) {
            AddToLog("Stadium base HP: bar not seen, no heal")
            return
        }
        pct := Round(part * 100)
        if (part > STADIUM_HEAL_AT) {
            if (A_Index = 1)
                AddToLog("Stadium base HP ~" pct "%: no heal")
            return
        }
        if !StadiumHealReady() {
            AddToLog("Stadium base HP ~" pct "%: Heal button not there (no Texture Gum left?)")
            return
        }
        AddToLog("Stadium base HP ~" pct "%: Heal (+25 %)")
        ClickPoint(PT_STADIUM_HEAL)
        Sleep(900)
        if (StadiumBasePart() <= part) {
            AddToLog("Stadium base HP: no change after Heal, stopped")
            return
        }
        stadiumGumsUsed++
    }
}

; ==============================================================================
; Texture Gums ("rings", the heals) bought again (user 17/12/2026: every 5
; games). Stadium Shop (captures 17/12 09:01-09:04): Upgrades > Texture Gum
; (500 tickets, heals 25 % of the max HP, "Hold up to 15") > Buy.
; 20/12/2026 (user, captures 13:28): two buttons, "Buy" and under it "Buy xN"
; (all that is missing). The old fixed click fell in the gap between them, and
; the item received ("Click anywhere to continue", over the shop) was not
; passed. Now: the lowest green button, the item passed, again until no button
; is green (15/15). The buttons are looked for by their green: they move with
; the length of the text. First at the end of the first match, then every
; STADIUM_GUM_EVERY games if some were used.
; ==============================================================================
global STADIUM_GUM_EVERY     := 5       ; games between two purchases
global STADIUM_GUM_MAX       := 15      ; the game holds 15 at most (so 15 purchases at most, one by one)
global PT_STADIUM_SHOP_MATCH := [50, 258]   ; "Stadium Shop" button of the match screen (left)
global PT_SHOP_UPGRADES      := [204, 351]  ; "Upgrades" category
global PT_SHOP_GUM           := [425, 292]  ; "Texture Gum" item
global SHOP_BUY_X            := 563         ; "Buy" / "Buy xN" of its panel (both 487-639)
global SHOP_BUY_LEFT         := 487         ; their left edge
global SHOP_BUY_ROWS         := [320, 440]  ; first and last row where they are looked for
global PT_SHOP_NEUTRAL       := [380, 430]  ; empty part of "Items for Sale": passes the item received (PT_REWARD_SKIP is on "Defense Upgrades" here)
global SHOP_OPEN_WAIT        := 3000        ; ms: Stadium Shop clicked -> shop open
global SHOP_PANEL_WAIT       := 1500        ; ms: Texture Gum clicked -> its green buttons
global SHOP_ITEM_WAIT        := 4000        ; ms: Buy clicked -> the item received
global PT_SHOP_CLOSE         := [668, 155]  ; red X of the shop
; the shop's red X: ~250 red pixels (every 2nd one) with the shop open, 46 at
; most without it (111 captures, 17/12)
global R_SHOP_CLOSE          := [645, 135, 695, 175]
global SHOP_X_RED_MIN        := 120
global SHOP_CLOSE_TRIES      := 4
global stadiumGames    := 0
global stadiumGumsUsed := 0
global stadiumGumsChecked := false   ; the shop was seen with nothing left to buy since the macro started

StadiumBuyGums() {
    global stadiumGames, stadiumGumsUsed, stadiumGumsChecked
    if !StadiumHealsBase()
        return
    if (Mod(stadiumGames++, STADIUM_GUM_EVERY) != 0)
        return
    if (stadiumGumsUsed <= 0 && stadiumGumsChecked) {
        AddToLog("Stadium Shop: no Texture Gum used in the last " STADIUM_GUM_EVERY " games, nothing bought")
        return
    }
    AddToLog("Stadium Shop: buying Texture Gums (" stadiumGumsUsed " used since the last purchase)")
    ClickPoint(PT_STADIUM_SHOP_MATCH)
    if !WaitUntil(StadiumShopOpen, SHOP_OPEN_WAIT, 200) {
        ClickPoint(PT_STADIUM_SHOP_MATCH)
        if !WaitUntil(StadiumShopOpen, SHOP_OPEN_WAIT, 200) {
            path := SaveDebugCapture("StadiumShopNotOpen", , true)
            AddToLog("Stadium Shop: did not open, nothing bought" (path != "" ? " (capture: " path ")" : ""))
            return
        }
    }
    Sleep(400)
    bought := StadiumBuyAllGums()
    PassClickToContinue(0, PT_SHOP_NEUTRAL)
    if (bought >= 0) {
        stadiumGumsUsed := 0, stadiumGumsChecked := true
        AddToLog(bought ? "Stadium Shop: " bought " purchase(s), nothing left to buy" : "Stadium Shop: nothing to buy (already 15/15?)")
    }
    CloseStadiumShop()
}

; Closed for sure: one click on the X could leave it open (user 17/12: the shop
; stayed over the end screen, Next Floor / Replay not seen, the macro went back
; to the lobby)
CloseStadiumShop() {
    loop SHOP_CLOSE_TRIES {
        ClickWait(PT_SHOP_CLOSE[1], PT_SHOP_CLOSE[2], 600)
        if !StadiumShopOpen()
            break
        if (A_Index < SHOP_CLOSE_TRIES) {
            AddToLog("Stadium Shop: still open, its X clicked again")
        } else {
            path := SaveDebugCapture("StadiumShopOpen", , true)
            AddToLog("Stadium Shop: still open after " SHOP_CLOSE_TRIES " clicks on its X" (path != "" ? " (capture: " path ")" : ""))
        }
    }
}

; Shop open: Upgrades > Texture Gum, then its lowest green button ("Buy xN", or
; "Buy" when it is the only green one) until none is green. Returns the
; purchases made, -1 if the clicks on Buy gave nothing (tried again later).
StadiumBuyAllGums() {
    bought := 0, misses := 0
    loop STADIUM_GUM_MAX + 2 {
        rows := bought || misses ? ShopBuyWait(600) : []       ; its panel may still be open
        if !rows.Length {
            ClickWait(PT_SHOP_UPGRADES[1], PT_SHOP_UPGRADES[2], 700)
            ClickPoint(PT_SHOP_GUM)
            rows := ShopBuyWait(SHOP_PANEL_WAIT)
        }
        if !rows.Length {
            if !bought                                         ; greyed buttons: never seen yet, the first one is kept
                SaveDebugCapture("StadiumShopNoBuy", , !stadiumGumsChecked)
            return misses ? -1 : bought
        }
        ClickPoint([SHOP_BUY_X, misses ? rows[1] : rows[rows.Length]])   ; "Buy xN" gave nothing: "Buy"
        if PassClickToContinue(SHOP_ITEM_WAIT, PT_SHOP_NEUTRAL, 600) {
            bought++, misses := 0
            WaitUntil(StadiumShopOpen, SHOP_OPEN_WAIT, 200)
            continue
        }
        if (++misses >= 2) {
            path := SaveDebugCapture("StadiumShopBuy", , true)
            AddToLog("Stadium Shop: Buy clicked twice, no item received (no more tickets?)" (path != "" ? " (capture: " path ")" : ""))
            return -1
        }
    }
    return bought
}

; Waits for green Buy buttons, seen twice at the same place (the panel slides in)
ShopBuyWait(waitMs, x := SHOP_BUY_LEFT) {
    start := A_TickCount, last := ""
    loop {
        rows := ShopBuyButtons(x), key := ""
        for rowY in rows
            key .= rowY ","
        if (key != "" && key = last)
            return rows
        last := key
        if (A_TickCount - start >= waitMs)
            return []
        Sleep(120)
    }
}

; Middle rows (client) of the green Buy buttons of the shop's panel, from top
; to bottom (fresh capture). Read left and right of their text; a greyed
; button is darker (green under 120) and does not count. x: left edge of the buttons
; (the panel is beside its item).
ShopBuyButtons(x0 := SHOP_BUY_LEFT) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, rows := [], first := 0
    y := SHOP_BUY_ROWS[1]
    ft.ScreenShot(x0 + 3 + sx, y + sy, x0 + 149 + sx, SHOP_BUY_ROWS[2] + sy)
    while (y <= SHOP_BUY_ROWS[2] + 1) {
        n := 0
        if (y <= SHOP_BUY_ROWS[2]) {
            for x in [5, 11, 17, 23, 129, 135, 141, 147] {
                c := ft.GetColor(x0 + x + sx, y + sy, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
                n += g >= 140 && g - r >= 70 && g - b >= 90
            }
        }
        if (n >= 7) {
            if !first
                first := y
        } else if first {
            if (y - first >= 12)
                rows.Push((first + y) // 2)
            first := 0
        }
        y++
    }
    return rows
}

; The Stadium Shop is open: its red X is on screen (fresh capture)
StadiumShopOpen() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, r := R_SHOP_CLOSE
    ft.ScreenShot(r[1] + sx, r[2] + sy, r[3] + sx, r[4] + sy)
    n := 0, y := r[2]
    while (y <= r[4]) {
        x := r[1]
        while (x <= r[3]) {
            c := ft.GetColor(x + sx, y + sy, 0)
            n += ((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) <= 70 && (c & 0xFF) <= 80
            x += 2
        }
        y += 2
    }
    return n >= SHOP_X_RED_MIN
}