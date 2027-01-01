; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Megumi.ahk - Option "Megumi": Mahoraga's form and adaptations, Megumi
;                  placed again after each summon
; ==============================================================================
; Megumi's ability summons Mahoraga and Megumi leaves the map. From then on:
;   - a small wheel above the units bar shows Mahoraga's form (DEF, BOSS or ATK),
;     a click on it = the next form;
;   - from time to time the box "Choose an Adaptation:" comes up, one button per
;     adaptation, dark once taken;
;   - Megumi can be placed and upgraded again.
; Everything is read by its colours at fixed places. 23/12/2026 (user: "BOSS, DEF
; and ATK are not recognized any more, the Divine Wings buttons moved too"): the
; game had moved the wheel and the box, the old black and white pictures matched
; nothing. Measured on 8 captures (same pixels on all of them), seen on none of
; the 1929 others. Moved again one day: the wheel is looked for in the whole
; middle of the screen (FindMahoragaWheel), the box is always at the same place
; from the wheel.
; ==============================================================================

#Requires AutoHotkey v2.0

global PT_MAHORAGA_WHEEL := [260, 473]      ; client: middle of the wheel
global MAHORAGA_WHEEL_R  := 34              ; px: no unit placed this close to it, it is a button
; From the middle of the wheel: its white balls (the one on top is not used, the
; box can cover it), then points above and under the letters (red BOSS, green
; DEF, blue ATK)
global MAHORAGA_BALLS    := [[26, 0], [18, 18], [0, 26], [-18, 18], [-26, 1], [-18, -17], [18, -17]]
global MAHORAGA_INSIDE   := [[-10, -10], [0, -10], [10, -10], [-10, 9], [0, 9], [10, 9]]
; The box: points of its yellow frame, dark points in it, its 3 buttons
global MAHORAGA_BOX_EDGE := [[-100, -174], [-40, -174], [40, -174], [100, -174], [-100, -79], [-40, -79], [40, -79], [100, -79]
                           , [-127, -153], [-127, -103], [126, -153], [126, -103]]
global MAHORAGA_BOX_DARK := [[-38, -128], [38, -128], [-115, -163], [-115, -88]]
; Stadium: the Defenses panel is over the left of the box (up to this x, client): its points there
; are left out, the others must nearly all be right (user's report of 28/12/2026: the box stayed open)
global MAHORAGA_BOX_LEFT := 166
global MAHORAGA_ADAPTS   := Map("Divine Wings", [-76, -114], "Heavenly Force", [0, -114], "AdaptedSlash", [77, -114])
global MAHORAGA_ADAPT_BALLS := [[0, -19], [13, -13], [13, 13], [0, 18], [-13, 13], [-13, -13]]   ; of a button that can be taken: white

global MAHORAGA_SUMMON_WAIT := 12000   ; ms: after Megumi's ability, Mahoraga is waited for this long
global MAHORAGA_LATE_WAIT   := 4000    ; ms: Megumi gone and no Mahoraga yet (the game's own auto ability)
global MAHORAGA_SEARCH_FROM := 3000    ; ms of that wait before the wheel is looked for elsewhere on the screen
global MAHORAGA_BOX_WAIT    := 1500    ; ms for the box to close after a click
global MAHORAGA_BOX_RETRY   := 10000   ; ms: box that no click closes, looked at again only this often
global MAHORAGA_FORM_WAIT   := 1200    ; ms for the wheel to show the next form
global MAHORAGA_FORM_CLICKS := 6       ; clicks on the wheel at most for one Mahoraga
global MAHORAGA_GONE_LOOKS  := 6       ; looks in a row (1 s apart at least) without the wheel...
global MAHORAGA_GONE_AFTER  := 8000    ; ...over this long (ms): Mahoraga is gone
global MAHORAGA_NEW_AFTER   := 1500    ; ms without the wheel, then the wheel again: another Mahoraga
global MAHORAGA_IDLE_LOOK   := 1000    ; ms between two looks when no slot has the option Megumi
global MAHORAGA_BLIND_WAIT  := 90000   ; ms: ability used and Mahoraga never seen: not used again before
global MEGUMI_REPLACE_TRIES := 24      ; spots tried to place Megumi again
global MEGUMI_SAME_SPOT     := 4       ; tries on his old spot first (the game may still hold it)
global MEGUMI_SPOT_WAIT     := 700     ; ms between them
global MEGUMI_MONEY_WAIT    := 1000    ; ms: no money, same spot again
global MEGUMI_MONEY_MAX     := 60000   ; ms: ...this long at most, then later
global MEGUMI_LOOK_EVERY    := 90000   ; ms: is Megumi still there? (done upgrading)
global MEGUMI_AGAIN_MAX     := 4       ; placed again this many times...
global MEGUMI_AGAIN_SPAN    := 120000  ; ...in this time (ms): something is wrong, left alone for a while
global MEGUMI_STILL_MAX     := 3       ; he is there but his upgrades don't open him, times in a row

; x, y: the wheel, kept from one match to the next. out: Mahoraga is here.
; missFrom, missAt, misses: looks without the wheel. clicks: on the wheel.
; check: look at the Megumis at the next safe moment.
global mahoraga := { x: PT_MAHORAGA_WHEEL[1], y: PT_MAHORAGA_WHEEL[2], out: false, missFrom: 0, missAt: 0, misses: 0
    , clicks: 0, boxFails: 0, boxNext: 0, lookAt: 0, blindUntil: 0, check: false, nextLook: 0 }

; New match
ResetMahoraga() {
    global mahoraga
    mahoraga := { x: mahoraga.x, y: mahoraga.y, out: false, missFrom: 0, missAt: 0, misses: 0
        , clicks: 0, boxFails: 0, boxNext: 0, lookAt: 0, blindUntil: 0, check: false, nextLook: 0 }
}

; ==============================================================================
; Reading the screen
; ==============================================================================

; One look: { form: "Atk" / "Boss" / "Def", "" = no wheel; box: the box is open;
; free: the adaptations that can be taken }.
; dx, dy, shot: tests only (picture loaded with FindText().ShowPic, no capture)
MahoragaLook(dx := 0, dy := 0, shot := true) {
    cx := mahoraga.x + SCREEN_TO_CLIENT_X + dx, cy := mahoraga.y + SCREEN_TO_CLIENT_Y + dy
    ft := FindText(), look := { form: "", box: false, free: [] }
    Critical("On")      ; nothing else may take a capture between these lines
    if shot
        ft.ScreenShot(cx - 128, cy - 175, cx + 128, cy + 28)
    look.form := WheelForm(ft, cx, cy)
    edge := 0, dark := 0, edges := 0, darks := 0, left := InStadiumMatch() ? MAHORAGA_BOX_LEFT : 0
    for pt in MAHORAGA_BOX_EDGE {
        if (mahoraga.x + pt[1] < left)
            continue
        edges++
        c := ft.GetColor(cx + pt[1], cy + pt[2], 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        edge += r >= (left ? 225 : 235) && g >= 205 && g <= 245 && b >= 40 && b <= (left ? 155 : 120)
    }
    for pt in MAHORAGA_BOX_DARK {
        if (mahoraga.x + pt[1] < left)
            continue
        darks++
        c := ft.GetColor(cx + pt[1], cy + pt[2], 0)
        dark += Max((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) <= 0x50
    }
    look.box := edges = 12 ? edge >= 9 && dark >= 3 : edge >= edges - 1 && dark >= Min(darks, 2)
    if look.box
        for name, at in MAHORAGA_ADAPTS
            if (WhitePoints(ft, cx + at[1], cy + at[2], MAHORAGA_ADAPT_BALLS) >= 5)
                look.free.Push(name)
    Critical("Off")
    return look
}

; Form shown by a wheel whose middle is there (screen, picture already taken), ""
WheelForm(ft, cx, cy) {
    if (WhitePoints(ft, cx, cy, MAHORAGA_BALLS) < 6)
        return ""
    n := Map("Atk", 0, "Boss", 0, "Def", 0)
    for pt in MAHORAGA_INSIDE {
        c := ft.GetColor(cx + pt[1], cy + pt[2], 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        if (r - Max(g, b) >= 40)
            n["Boss"]++
        else if (g - Max(r, b) >= 40)
            n["Def"]++
        else if (b - r >= 40 && b >= g)
            n["Atk"]++
    }
    for form, count in n
        if (count >= 5)
            return form
    return ""
}

; Points (from cx, cy) that are white, even tinted
WhitePoints(ft, cx, cy, points) {
    n := 0
    for pt in points {
        c := ft.GetColor(cx + pt[1], cy + pt[2], 0)
        n += Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 0xB0
    }
    return n
}

; The wheel is not at its place: looked for in the middle of the screen. True when
; found (kept for the next looks). dx, dy, shot: tests only
FindMahoragaWheel(dx := 0, dy := 0, shot := true) {
    static text := ""
    if (text = "") {
        for pt in MAHORAGA_BALLS
            text .= (text = "" ? "" : ",") (pt[1] + 26) "/" (pt[2] + 17) "/DEF0E6"
        ; not a white area: inside the wheel, then the dark edge of the balls
        for pt in [[-10, -10], [10, -10], [-10, 9], [10, 9], [26, -7], [26, 7], [-26, -6], [-26, 8], [-7, 26], [7, 26]]
            text .= "," (pt[1] + 26) "/" (pt[2] + 17) "/-DEF0E6"
        text := "|<wheel>##211019$" text
    }
    x1 := 60 + SCREEN_TO_CLIENT_X + dx, y1 := 120 + SCREEN_TO_CLIENT_Y + dy
    Critical("On")
    ok := FindText(&fx, &fy, x1, y1, x1 + 680, y1 + 400, 0, 0, text, shot, 1)
    first := 0, sx := 0, sy := 0, n := 0
    if ok
        for hit in ok {
            if !IsObject(first) {
                if (WheelForm(FindText(), hit.1 + 26, hit.2 + 17) = "")
                    continue
                first := hit
            }
            if (Abs(hit.1 - first.1) <= 5 && Abs(hit.2 - first.2) <= 5)     ; found a few px around: their middle
                sx += hit.1, sy += hit.2, n++
        }
    Critical("Off")
    if !n
        return false
    ; (+1, +2: the middle of the hits is that much above and left of the wheel's middle)
    x := Round(sx / n) + 27 - SCREEN_TO_CLIENT_X - dx, y := Round(sy / n) + 19 - SCREEN_TO_CLIENT_Y - dy
    if (Abs(x - mahoraga.x) > 3 || Abs(y - mahoraga.y) > 3) {
        AddToLog("Mahoraga's wheel is at " x "," y " now (it was at " mahoraga.x "," mahoraga.y "): followed there")
        mahoraga.x := x, mahoraga.y := y
        if shot
            SaveDebugCapture("MahoragaMoved")
    }
    return true
}

; A click there would turn the wheel: no unit placed on it
OnMahoragaWheel(x, y) => Abs(x - mahoraga.x) <= MAHORAGA_WHEEL_R && Abs(y - mahoraga.y) <= MAHORAGA_WHEEL_R && SlotWithOption("Megumi")

; ==============================================================================
; Mahoraga: called often, between two clicks on units (the box covers some)
; ==============================================================================
CheckUpgradeMahoraga() {
    static busy := false
    if (busy || (!SlotWithOption("Megumi") && A_TickCount - mahoraga.lookAt < MAHORAGA_IDLE_LOOK))
        return
    busy := true
    try {
        mahoraga.lookAt := A_TickCount
        look := MahoragaLook()
        if (look.box && A_TickCount >= mahoraga.boxNext)
            TakeAdaptation(look.free), look := MahoragaLook()
        if (look.form = "" && mahoraga.out && TimeStopped())
            return                               ; red picture (TimeStop.ahk): he is not gone
        NoteMahoraga(look.form)
        if (look.form != "")
            SetMahoragaForm(look.form)
    } finally
        busy := false
}

; Mahoraga came / left
NoteMahoraga(form) {
    now := A_TickCount
    if (form != "") {
        ; the wheel went away and came back: another Mahoraga (the game's own auto ability)
        again := mahoraga.out && mahoraga.missFrom && now - mahoraga.missFrom >= MAHORAGA_NEW_AFTER
        mahoraga.missFrom := 0, mahoraga.misses := 0
        if (!mahoraga.out || again) {
            mahoraga.out := true, mahoraga.clicks := 0, mahoraga.check := true
            AddToLog("Mahoraga is here (" StrUpper(form) ")")
        }
        return
    }
    if !mahoraga.out
        return
    if !mahoraga.missFrom
        mahoraga.missFrom := now, mahoraga.missAt := now, mahoraga.misses := 1
    else if (now - mahoraga.missAt >= 1000)
        mahoraga.missAt := now, mahoraga.misses++
    if (mahoraga.misses >= MAHORAGA_GONE_LOOKS && now - mahoraga.missFrom >= MAHORAGA_GONE_AFTER) {
        mahoraga.out := false, mahoraga.check := true
        AddToLog("Mahoraga is gone")
    }
}

; Clicks the wheel until it shows the form of the Units tab
SetMahoragaForm(form) {
    want := AppConfig.MegumiForm
    if (form = want || mahoraga.clicks >= MAHORAGA_FORM_CLICKS || !AlreadyInArray(MEGUMI_FORMS, want) || !SlotWithOption("Megumi"))
        return
    while (form != "" && form != want && mahoraga.clicks < MAHORAGA_FORM_CLICKS) {
        mahoraga.clicks++
        BetterClick(mahoraga.x, mahoraga.y)
        form := NextMahoragaForm(form)
    }
    if (form = want)
        AddToLog("Mahoraga's form: " StrUpper(form))
    else if (form != "")
        AddToLog("Mahoraga's form stays on " StrUpper(form) " (wanted: " StrUpper(want) ")")
}

; The form once it is not "before" any more; "before" when it did not change in time
NextMahoragaForm(before) {
    endTick := A_TickCount + MAHORAGA_FORM_WAIT, form := ""
    loop {
        Sleep(100)
        now := MahoragaLook().form
        if (now != "")
            form := now
        if (now != "" && now != before) || A_TickCount >= endTick
            return form
    }
}

; The box is open: takes the first adaptation of the Units tab's order that is left
; (then any other one left: the box would stay over the units)
TakeAdaptation(free) {
    names := []
    for list in [[AppConfig.MegumiAdapt1, AppConfig.MegumiAdapt2, AppConfig.MegumiAdapt3], MEGUMI_ADAPTATIONS]
        for name in list
            if (MAHORAGA_ADAPTS.Has(name) && !AlreadyInArray(names, name) && (!free.Length || AlreadyInArray(free, name)))
                names.Push(name)
    CloseOpenPanel()                         ; a unit's panel is over the left half of the box
    for name in names {
        at := MAHORAGA_ADAPTS[name]
        BetterClick(mahoraga.x + at[1], mahoraga.y + at[2])
        if WaitUntil(() => !MahoragaLook().box, MAHORAGA_BOX_WAIT, 100) {
            AddToLog("Mahoraga: " name " taken")
            mahoraga.boxFails := 0
            return true
        }
    }
    if (++mahoraga.boxFails = 1)
        AddToLog("Mahoraga: the adaptation box did not close, tried again later")
    mahoraga.boxNext := A_TickCount + MAHORAGA_BOX_RETRY
    return false
}

; True as soon as Mahoraga is on screen (his form is set), false after ms
WaitForMahoraga(ms) {
    start := A_TickCount, searched := start
    loop {
        CheckUpgradeMahoraga()
        if mahoraga.out
            return true
        waited := A_TickCount - start
        if (waited >= MAHORAGA_SEARCH_FROM && A_TickCount - searched >= 2000) {
            searched := A_TickCount
            if FindMahoragaWheel()
                continue
        }
        if (waited >= ms)
            return false
        PlacementChecks()                    ; cards, end of the match, disconnect
        CheckScheduledTasks()
        SleepWithBufferTick(250)
    }
}

; ==============================================================================
; Megumi placed again
; ==============================================================================

; His ability may be used now: not while Mahoraga is here (he would leave for nothing)
MegumiMayCast() => !mahoraga.out && A_TickCount >= mahoraga.blindUntil

; Is Megumi still at his spot? 1 yes (his panel is left open), 0 no, -1 a defense
; (decoy...) opens there instead
MegumiStands(unit) {
    loop 2 {
        PlacementChecks()
        if OpenUnitPanel(unit, "", &why)
            return 1
        if !cardSelectorOpened()             ; (cards on the screen: looked at again after them)
            break
    }
    EndMatchIfOver()
    return InStr(why, "defense") ? -1 : 0
}

; Megumi's ability was just used (used), or he can't be opened any more: waits for
; Mahoraga, then places Megumi again (unit.x / y updated). True when he is on the
; map, again or still; false (isAccessible too) when he is not and could not be placed.
ReplaceMegumi(unit, used := false) {
    global isAccessible
    CloseOpenPanel()
    stands := 0
    if used {
        AddToLog("Megumi: ability used, waiting for Mahoraga")
        if !WaitForMahoraga(MAHORAGA_SUMMON_WAIT) {
            mahoraga.blindUntil := A_TickCount + MAHORAGA_BLIND_WAIT
            AddToLog("Mahoraga not seen")
            stands := MegumiStands(unit)
        }
    } else {
        stands := MegumiStands(unit)
        if !stands
            WaitForMahoraga(mahoraga.out ? 0 : MAHORAGA_LATE_WAIT)
    }
    if (stands = 1) {
        CloseOpenPanel()
        unit.still := (unit.HasOwnProp("still") ? unit.still : 0) + 1
        if (used || unit.still <= MEGUMI_STILL_MAX)
            return true
    }
    isAccessible := false
    if (stands = 1 || (stands = -1 && !mahoraga.out) || !MayPlaceMegumiAgain(unit))
        return false
    AddToLog("Megumi left the map: placed again")
    spot := ReplaceUnit(unit.slot, unit.x, unit.y)
    if !IsObject(spot) {
        if (MegumiStands(unit) = 1) {
            CloseOpenPanel()
            return true
        }
        AddToLog("Megumi could not be placed again (money, placement limit or no free spot): tried again later")
        unit.failed := (unit.HasOwnProp("failed") ? unit.failed : 0) + 1
        return false
    }
    MoveUnitTo(unit, spot[1], spot[2])
    unit.again.Push(A_TickCount)
    if used
        mahoraga.check := false              ; he is the one that left: no need to look at the others
    AddToLog("Megumi placed again at X" unit.x " Y" unit.y)
    return true
}

; Not over and over: 2 failures in this match, or MEGUMI_AGAIN_MAX times in a short time
MayPlaceMegumiAgain(unit) {
    if !unit.HasOwnProp("again")
        unit.again := []
    if (unit.HasOwnProp("failed") && unit.failed >= 2)
        return false
    n := unit.again.Length
    return n < MEGUMI_AGAIN_MAX || A_TickCount - unit.again[n - MEGUMI_AGAIN_MAX + 1] > MEGUMI_AGAIN_SPAN
}

; The unit stands there now: what was known about its old spot is forgotten, it has
; to be upgraded again
MoveUnitTo(unit, x, y) {
    ForgetUnit(unit, maxedCoordinates), ForgetUnit(unit, hiddenUnits)
    for name in ["clickX", "clickY", "badPts", "fromTry", "blind", "autoOn", "still", "failed"]
        if unit.HasOwnProp(name)
            unit.DeleteProp(name)
    unit.x := x, unit.y := y, unit.placedAt := A_TickCount
}

; Takes the unit (or what stands at its spot) out of one of the lists of units
ForgetUnit(unit, list) {
    i := list.Length
    while (i >= 1) {
        if (list[i] = unit || (list[i].x = unit.x && list[i].y = unit.y))
            list.RemoveAt(i)
        i--
    }
}

; Places a unit of this slot again: its old spot first (some tries), then the spots
; around it, the closest first. Returns [x, y], 0 when it could not.
ReplaceUnit(slot, oldX, oldY) {
    s := SlotSettings(slot), spots := SpotsAround(oldX, oldY), i := 1, same := 0, poorFrom := 0
    while (i <= spots.Length && i <= MEGUMI_REPLACE_TRIES) {
        CheckScheduledTasks()
        PlacementChecks()
        CheckUpgradeMahoraga()               ; the adaptation box would take the click
        x := spots[i][1], y := spots[i][2]
        if PlaceUnit(x, y, slot, s.target)
            return [x, y]
        if CardsCameDuringTry()              ; same spot again
            continue
        if CheckInfinitePlacement() {
            AddToLog("Slot " slot ": placement limit reached")
            return 0
        }
        if NotEnoughMoneyVisible() {
            poorFrom := poorFrom ? poorFrom : A_TickCount
            if (A_TickCount - poorFrom >= MEGUMI_MONEY_MAX)
                return 0
            SleepWithBufferTick(MEGUMI_MONEY_WAIT)
            continue
        }
        poorFrom := 0
        if (i = 1 && ++same < MEGUMI_SAME_SPOT) {
            SleepWithBufferTick(MEGUMI_SPOT_WAIT)
            continue
        }
        i++
        ClickPoint(PT_NEXT)
        ClickPoint(PT_PARK_MOUSE_2)
    }
    return 0
}

; The spot itself, then free spots on circles around it, closest first: no button,
; rock, defense, other unit or spot already refused there
SpotsAround(x, y, rings := 6) {
    spots := [[x, y]], gap := LOTUS_NEAR_OFFSETS[1][1] * UnitGap()
    loop rings {
        r := gap * A_Index, n := 6 * A_Index
        loop n {
            a := 6.283185 * (A_Index - 1) / n
            px := Round(x + r * Cos(a)), py := Round(y + r * Sin(a))
            if (UnitSpotOk(px, py) && !InStadiumCircle(px, py) && !OnOwnDefense(px, py) && !OnGum(px, py) && !InGriffinZone(px, py) && !OnKnownRock(px, py)
                && !TooCloseToBigUnit(px, py) && !NearOtherUnit(px, py, gap * 0.8, x, y) && !RefusedSpot(px, py))
                spots.Push([px, py])
        }
    }
    return spots
}

; A placed unit closer than r px, not counting the one at (ownX, ownY)
NearOtherUnit(x, y, r, ownX := "", ownY := "") {
    for unit in successfulCoordinates
        if ((unit.x != ownX || unit.y != ownY) && (unit.x - x) ** 2 + (unit.y - y) ** 2 < r * r)
            return true
    return false
}

RefusedSpot(x, y) {
    for t in RefusedCoord
        if (Abs(x - t[1]) <= SAME_SPOT && Abs(y - t[2]) <= SAME_SPOT)
            return true
    return false
}

; ==============================================================================
; At a safe moment (UnitEvents, Upgrade.ahk): Mahoraga came or left, or it is time
; to look: every Megumi but the one being upgraded is opened. Gone = placed again,
; and upgraded again when he was done; there, and Mahoraga gone = his ability again.
; ==============================================================================
MegumiTick() {
    static busy := false
    if (busy || (!mahoraga.check && A_TickCount < mahoraga.nextLook) || !SlotWithOption("Megumi"))
        return
    busy := true
    try {
        first := !mahoraga.nextLook && !mahoraga.check      ; 1st call of the match: only starts the clock
        mahoraga.check := false
        if !first
            for unit in successfulCoordinates.Clone()
                if (unit != unitInHand && UnitOption(unit) = "Megumi")
                    VisitMegumi(unit)
    } finally
        busy := false, mahoraga.nextLook := A_TickCount + MEGUMI_LOOK_EVERY
}

VisitMegumi(unit) {
    s := SlotSettings(unit.slot), wasDone := IsMaxed(unit), used := false
    if (stands := MegumiStands(unit)) {
        used := stands = 1 && UseAbilityIfOff("Megumi", unit)
        CloseOpenPanel()
        if !used
            return
    }
    if (!ReplaceMegumi(unit, used) || !wasDone || IsMaxed(unit))
        return
    MaxingUnit(unit, "Megumi", s.levelCap)
    if isAccessible {
        AddToLog("Max upgrade reached for: X" unit.x " Y" unit.y)
        maxedCoordinates.Push(unit)
    }
}
