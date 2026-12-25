; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Upgrade.ahk - Upgrading units, abilities, Megumi/Mahoraga, Enel Sky Ark
; ==============================================================================

#Requires AutoHotkey v2.0

global isAccessible := false   ; set by UpgradeUnit(): could we open the unit?
global defenseInFront := false ; set by UpgradeUnit(): not opened, a defense (decoy, wall...) opened instead
global enel := { hasEnel: false, alreadyEnabledSkyArk: false, x: 0, y: 0, panel: "", misses: 0 }   ; panel: CaptureEnelPanel(), misses: enableSkyArk()
global ENEL_PANEL_WAIT    := 1500   ; Sky Ark: wait this long for Enel's name in the panel after the click (ms)
global ENEL_RETAKE_AFTER  := 2      ; Sky Ark: name not matching this many times in a row on Enel's spot -> taken again

global R_UPGRADE_TAB     := [50, 110, 400, 460]
global R_UNIT_EXISTENCE  := [280, 280, 300, 300]
global R_MAX_UPGRADE     := [220, 320, 260, 350]
global R_LEVEL_DIGIT     := [211, 282, 231, 296]   ; "[n]" of "UPG [n]" in the unit panel (client 176-196, 236-250)
global R_MAHORAGA_ADAPT  := [285, 346, 365, 450]
global R_MAHORAGA_FORM   := [310, 530, 350, 560]
global PT_MAHORAGA_FORM  := [290, 515]
global MAHORAGA_ADAPT_Y  := 410
global MAHORAGA_ADAPT_X  := Map("Divine Wings", 230, "Heavenly Force", 290, "AdaptedSlash", 350)
global MAHORAGA_FORMS    := Map("Atk", AtkForm, "Boss", BossForm, "Def", DefForm)

; Unit level reader (ReadUnitLevel). The game draws "[n]" a fraction of a pixel
; to the left or right from one game to the next, which changes its anti
; aliasing: exact pictures (the old UpgradeCap0-9) then match no digit at all.
global LEVEL_MID_ROWS     := [5, 11]  ; zone rows (1-based) where the brackets are bars only (no serifs)
global LEVEL_BRIGHT       := 0.7      ; "bright" = above 70 % of the zone's dark-to-bright range
global LEVEL_GRID_W       := 8        ; digit picture compared, centred on the digit (px)
global LEVEL_GRID_H       := 14
global LEVEL_MIN_SCORE    := 0.75     ; below: not a digit (panel closed / covered) -> -1
global LEVEL_MIN_MARGIN   := 0.03     ; best digit must beat the 2nd best by this much, else -1
global UPGRADES_PER_VISIT := 3
global UPGRADE_CYCLE_WAIT  := 100   ; extra wait between two upgrade cycles (asked 12/12/2026): "Not enough money!" partly covered "max upgrade"
; Upgrading with the game's auto upgrade (user 20/12/2026: "instead of R three
; times, T once to turn it on and T once to turn it off: faster, and no Not
; enough money! text"). The panel shows its state ("Auto: Off", grey) and if
; the next upgrade can be paid (green button, bright or dark).
global AUTO_T_UPGRADE      := false  ; false = R three times, as before (user 21/12/2026: back to R, safer)
global AUTO_T_HOLD         := 200    ; ms between the two T (user 20/12/2026: "T, 200 ms later T again", it upgrades very fast)
global AUTO_T_HOLD_MORE    := 200    ; ms more from the 2nd visit in a row with money and no new level (kept)
global autoTHold           := AUTO_T_HOLD
global AUTO_T_SEEN_WAIT    := 800    ; ms at most for "Auto: Off" to be back after the 2nd T
global AUTO_T_LAG          := 300    ; ms: "Auto: Off" never left the screen after the 2nd T: it is off
global AUTO_T_MISS_MAX     := 4      ; visits in a row with money and no new level: back to R
global autoTMisses         := 0
global PT_AUTO_OFF         := [[[148, 344], [150, 344], [152, 344]], [[156, 349], [160, 349], [168, 349], [172, 349], [182, 349], [186, 349]]]   ; client: the grey button, the letters of "Auto: Off" (5 captures, same pixels)
global PT_UPGRADE_BUTTON   := [[158, 375], [262, 375]]   ; client: ends of the "Upgrade" button
global UPGRADE_R_GAP       := 100    ; ms between two R
global UPGRADE_R_WAIT      := 400    ; ms at most for the panel to show the new level
global MAHORAGA_SUMMON_WAIT := 12000  ; after Megumi's ability, wait this long for Mahoraga (ms)
global MAHORAGA_POLL        := 500    ; check for Mahoraga this often while waiting (ms)
global MEGUMI_REPLACE_TRIES := 40     ; spots tried to place Megumi again before giving up
global MEGUMI_MONEY_WAIT    := 1000   ; not enough money: wait this long, then retry the same spot (ms)
global SKY_ARK_EVERY_MINUTES := 3
global MEGUMIN_CAST_LEVEL   := 6           ; Megumin casts her ability once at this upgrade level
; Megumin's ability: same button as Enel's Sky Ark (SkyArkPt(), moved in the Stadium)
global PT_GAME_CENTER       := [400, 300]  ; middle of the 800x600 game area (client coords)
global MEGUMIN_TARGET_DELAY := 300         ; between the ability click and the target click (ms)
global MISTY_PLACE_LEVEL    := 2           ; Misty is upgraded to this level as soon as he is placed
global MISTY_UPGRADE_TIMEOUT := 90000      ; ...for this long at most (no money), then the placement goes on (ms)

UpgradeTabOpened() {
    return Seen(FirstPriority, R_UPGRADE_TAB) || Seen(UnitExistence, R_UNIT_EXISTENCE)
}

; ------------------------------------------------------------------------------
; A defense's panel instead of a unit's (user 22/12/2026: "the macro looped on a
; defense instead of the unit and stayed stuck"). The decoy of the path stood
; 3 px from the spot of slot 1. Its panel has the (i) button of a unit's: it
; counted as the unit placed, then was upgraded forever (its grey "Max" is lower
; than a unit's). What tells them apart: the title of the box, "Defense" where a
; unit has "UPG [n]" (grey correlation: 0.80 at least on the 3 captures with such
; a panel, even moved by parts of a pixel, 0.31 at most on the 3206 others).
; A wall's panel has no (i) button: UpgradeTabOpened() does not see it, nothing
; closed it and the walls behind it read as broken (21/12/2026 22:43).
; ------------------------------------------------------------------------------
global R_DEFENSE_TITLE    := [184, 284, 232, 294]   ; screen: "Defense" (client 149-197, 238-248)
global DEFENSE_TITLE_MIN  := 0.60
global DEFENSE_PANEL_STAY := 500    ; ms the title must stay (the panel may first show what was opened before)

; One look, Stadium only. dx, dy, shot: tests only
DefensePanelSeen(dx := 0, dy := 0, shot := true) {
    static word := 0
    if (shot && !InStadiumMatch())
        return false
    if !IsObject(word) {
        word := []
        loop parse DEFENSE_TITLE
            word.Push(Integer("0x" A_LoopField))
    }
    return GreyPictureSeen(word, R_DEFENSE_TITLE, 2, 1, DEFENSE_TITLE_MIN, dx, dy, shot)
}

; The panel that just opened is a defense's, for sure
DefensePanelOpen() {
    return DefensePanelSeen() && !WaitUntil(() => !DefensePanelSeen(), DEFENSE_PANEL_STAY, 50)
}

; A defense's panel left open hides the left walls and the Defense cards: closed.
; True when there was one.
CloseDefensePanel() {
    if !DefensePanelSeen()
        return false
    ClickPoint(PT_CLOSE_UPGRADE)
    Sleep(80)
    return true
}

; Closes the open panel, a unit's or a defense's
CloseOpenPanel() {
    if UpgradeTabOpened()
        ClickPoint(PT_CLOSE_UPGRADE)
    else
        CloseDefensePanel()
}

; Open unit panel shows this upgrade level (0-9)
LevelSeen(level) {
    return ReadUnitLevel() = level
}

; Upgrade level 0-9 of the open unit panel, -1 when it cannot be read (panel
; closed or covered, digit unlike every example).
; How: find the digit between the two bracket bars, centre on it to a fraction
; of a pixel, then compare its grey levels with examples of each digit
; (LEVEL_DIGIT_EXAMPLES, imageForCS.ahk) by correlation: the closest digit
; wins if it is close enough and clearly closer than the others.
; dx, dy, shot: tests only (picture loaded with FindText().ShowPic, no capture).
ReadUnitLevel(dx := 0, dy := 0, shot := true) {
    grid := LevelDigitGrid(dx, dy, shot)
    if !IsObject(grid)
        return -1
    best := -1, bestScore := -2, second := -2
    for digit, examples in LevelDigitExamples() {
        score := -2
        for example in examples
            score := Max(score, Correlation(grid, example))
        if (score > bestScore)
            second := bestScore, bestScore := score, best := digit
        else if (score > second)
            second := score
    }
    return (bestScore >= LEVEL_MIN_SCORE && bestScore - second >= LEVEL_MIN_MARGIN) ? best : -1
}

; Grey picture of the digit (LEVEL_GRID_W x LEVEL_GRID_H values, centred on
; it), or "" when there is no "[n]" in the zone.
LevelDigitGrid(dx := 0, dy := 0, shot := true) {
    r := R_LEVEL_DIGIT
    x1 := r[1] + dx, y1 := r[2] + dy, w := r[3] - r[1] + 1, h := r[4] - r[2] + 1
    ft := FindText()
    zone := [], lo := 255, hi := 0
    Critical("On")      ; nothing else may take a capture between these lines
    if shot
        ft.ScreenShot(x1, y1, x1 + w - 1, y1 + h - 1)
    loop h {
        y := y1 + A_Index - 1, row := []
        loop w {
            c := ft.GetColor(x1 + A_Index - 1, y, 0)
            g := (((c >> 16) & 0xFF) * 38 + ((c >> 8) & 0xFF) * 75 + (c & 0xFF) * 15) >> 7
            row.Push(g), lo := Min(lo, g), hi := Max(hi, g)
        }
        zone.Push(row)
    }
    Critical("Off")
    if (hi - lo < 60)
        return ""

    ; bright column groups on the bar-only rows: "[" bar, digit, "]" bar
    bright := lo + LEVEL_BRIGHT * (hi - lo)
    groups := [], inGroup := false
    loop w {
        x := A_Index, top := 0
        loop LEVEL_MID_ROWS[2] - LEVEL_MID_ROWS[1] + 1
            top := Max(top, zone[LEVEL_MID_ROWS[1] + A_Index - 1][x])
        if (top >= bright) {
            if !inGroup
                groups.Push([x, x]), inGroup := true
            else
                groups[groups.Length][2] := x
        } else
            inGroup := false
    }
    if (groups.Length < 3)
        return ""
    dx1 := groups[1][2] + 3, dx2 := groups[groups.Length][1] - 2   ; skip the bracket serifs
    if (dx2 - dx1 < 1 || dx2 - dx1 > 9)
        return ""

    ; only the digit columns, dark = 0; centre of brightness
    digit := [], sx := 0, sy := 0, s := 0
    for y, row in zone {
        out := []
        for x, g in row {
            v := (x >= dx1 && x <= dx2) ? g - lo : 0
            out.Push(v), sx += x * v, sy += y * v, s += v
        }
        digit.Push(out)
    }
    if (s = 0)
        return ""
    cx := sx / s, cy := sy / s

    grid := []
    loop LEVEL_GRID_H {
        gy := cy - (LEVEL_GRID_H - 1) / 2 + A_Index - 1
        loop LEVEL_GRID_W
            grid.Push(SampleBilinear(digit, cx - (LEVEL_GRID_W - 1) / 2 + A_Index - 1, gy))
    }
    return grid
}

; Value between pixels (1-based array of rows), 0 outside
SampleBilinear(img, x, y) {
    x0 := Floor(x), y0 := Floor(y)
    if (x0 < 1 || y0 < 1 || y0 >= img.Length || x0 >= img[1].Length)
        return 0
    fx := x - x0, fy := y - y0
    return (img[y0][x0] * (1 - fx) + img[y0][x0 + 1] * fx) * (1 - fy)
         + (img[y0 + 1][x0] * (1 - fx) + img[y0 + 1][x0 + 1] * fx) * fy
}

; Normalized correlation of two same-size lists: 1 = same picture
Correlation(a, b) {
    n := a.Length, sa := 0, sb := 0, saa := 0, sbb := 0, sab := 0
    loop n {
        x := a[A_Index], y := b[A_Index]
        sa += x, sb += y, saa += x * x, sbb += y * y, sab += x * y
    }
    va := saa - sa * sa / n, vb := sbb - sb * sb / n
    return (va <= 0 || vb <= 0) ? -1 : (sab - sa * sb / n) / Sqrt(va * vb)
}

; LEVEL_DIGIT_EXAMPLES ("v,v,v..." strings) as number lists, once
LevelDigitExamples() {
    static parsed := 0
    if IsObject(parsed)
        return parsed
    parsed := Map()
    for digit, texts in LEVEL_DIGIT_EXAMPLES {
        lists := []
        for text in texts {
            values := []
            for v in StrSplit(text, ",")
                values.Push(Number(v))
            lists.Push(values)
        }
        parsed[digit] := lists
    }
    return parsed
}

IsMaxUpgrade() {
    Sleep(250)
    return Seen(MaxUpgrade, R_MAX_UPGRADE)
}

; Clicks the ability button if it is OFF (only when Auto Ability is checked).
; Enel (Sky Ark timer), Buffer units (timed chain), Megumin (cast once at
; level 6) and the Rukias of the 21 s chain (Rukia.ahk) handle their own
; ability. coord: the unit (placed units); without it a Rukia is never clicked
; (just placed: Rukia.ahk decides which ones are in the chain).
UseAbilityIfOff(option := "", coord := "") {
    if (option = "Enel" || option = "Buffer" || option = "Megumin")
        return false
    if (option = "Rukia" && (!IsObject(coord) || coord.HasOwnProp("rukiaChain")))
        return false
    if (option = "Rukia" && rukiaQueue.Length)       ; a Rukia of the chain may have opened instead: not before the chain is done
        return false
    if (AppConfig.AutoAbility && AbilityOffSeen()) {
        if TimedUnitPanel(option) {                  ; its neighbour opened: a Buffer / Rukia waits for its time
            AddToLog("Auto Ability: the panel of a timed unit (Buffer / Rukia...) opened instead, not clicked")
            return false
        }
        ClickPoint(AbilityPt())
        return true
    }
    return false
}

ParkMouse() {
    ClickPoint(PT_PARK_MOUSE)
    Sleep(50)
    ClickPoint(PT_PARK_MOUSE)
}

IsMaxed(coord) {
    for maxed in maxedCoordinates {
        if (maxed.x = coord.x && maxed.y = coord.y)
            return true
    }
    return false
}

; ==============================================================================
; Upgrade phase (after all units are placed). Always ends with MatchOver.
; ==============================================================================
UpgradeUnits() {
    if AppConfig.PriorityUpgrade
        UpgradeUnitsByPriority()
    else
        UpgradeUnitsRoundRobin()
}

; Groups placed units by slot, in the "Upgrade Priority Order" of the UI
GroupBySlotPriority(units) {
    groups := []
    for slot in AppConfig.UpgradeOrder {
        group := []
        for unit in units {
            if (unit.slot = slot)
                group.Push(unit)
        }
        if (group.Length > 0)
            groups.Push(group)
    }
    return groups
}

UpgradeUnitsByPriority() {
    AddToLog("Beginning prioritized unit upgrades.")
    mahoragaOut := false

    for group in GroupBySlotPriority(successfulCoordinates) {
        if AppConfig.UpgradeEqually {
            MaxingSlot(group)
            continue
        }
        for coord in group {
            s := SlotSettings(coord.slot)
            CheckScheduledTasks()
            enableSkyArk()
            if IsMaxed(coord) {
                AddToLog("Unit already maxed at: X" coord.x " Y" coord.y ". Skipping upgrade.")
                continue
            }
            mahoragaOut := MaxingUnit(coord, s.option, mahoragaOut, s.levelCap)
            UseAbilityIfOff(s.option, coord)
            CheckUpgradeMahoraga()
            if cardSelectorOpened()
                cardSelector()
            ClickPoint(PT_PARK_MOUSE)
            if isAccessible {
                AddToLog("Max upgrade reached for: X" coord.x " Y" coord.y ". Moving onto next unit")
                maxedCoordinates.Push(coord)
            } else
                GiveUpUnit(coord)
        }
    }

    AddToLog("All units upgraded or maxed.")
    WaitForMatchEnd()
}

; ------------------------------------------------------------------------------
; A unit behind a defense (its points open the defense): the next units are
; upgraded meanwhile, and it is tried again every HIDDEN_RETRY_EVERY ms (a decoy
; falls after some hits). Once it opens it is upgraded at once: its slot comes
; before the others in the order.
; ------------------------------------------------------------------------------
global HIDDEN_RETRY_EVERY := 60000    ; ms
global hiddenUnits := []              ; this match's units waiting for that
global hiddenNext  := 0

; The unit can't be opened: the next one
GiveUpUnit(coord) {
    global hiddenNext
    later := defenseInFront && SlotSettings(coord.slot).option != "Megumi"     ; Megumi is placed again (ReplaceMegumi)
    AddToLog("Unit inaccessible for: X" coord.x " Y" coord.y ". Moving onto next unit" (later ? " (a defense is in front, tried again later)" : ""))
    maxedCoordinates.Push(coord)
    if later
        hiddenUnits.Push(coord), hiddenNext := A_TickCount + HIDDEN_RETRY_EVERY
}

RetryHiddenUnits() {
    global hiddenNext
    static busy := false
    if (busy || !hiddenUnits.Length || A_TickCount < hiddenNext)
        return
    busy := true
    try {
        for unit in hiddenUnits.Clone() {
            s := SlotSettings(unit.slot)
            UpgradeUnit(unit.x, unit.y, UPGRADES_PER_VISIT, s.levelCap, true)
            if !isAccessible
                continue
            AddToLog("The unit at X" unit.x " Y" unit.y " can be opened again: upgraded now")
            MaxingUnit(unit, s.option, false, s.levelCap)
            if isAccessible {                          ; maxed (else: later again)
                AddToLog("Max upgrade reached for: X" unit.x " Y" unit.y)
                loop hiddenUnits.Length
                    if (hiddenUnits[A_Index] = unit) {
                        hiddenUnits.RemoveAt(A_Index)
                        break
                    }
            }
        }
    } finally
        busy := false, hiddenNext := A_TickCount + HIDDEN_RETRY_EVERY
}

; Nothing left to upgrade: keep skipping / picking cards until the match ends
WaitForMatchEnd() {
    loop {
        EndMatchIfOver()
        Reconnect()
        CheckScheduledTasks()
        RetryHiddenUnits()
        ClickPoint(PT_NEXT)
        loop 5 {
            Sleep(200)
            StadiumWallTick()                  ; Stadium: a fallen wall seen at once
        }
        if cardSelectorOpened()
            cardSelector()
        CheckUpgradeMahoraga()
    }
}

; No priority order: upgrade every unit a bit, in turn, until all are maxed
UpgradeUnitsRoundRobin() {
    AddToLog("Beginning unit upgrades.")
    loop {
        CheckScheduledTasks()
        i := 1
        while (i <= successfulCoordinates.Length) {
            coord := successfulCoordinates[i]
            CheckScheduledTasks()
            UpgradeUnit(coord.x, coord.y)
            CastMeguminIfReady(coord, SlotSettings(coord.slot).option)
            if (!isAccessible && SlotSettings(coord.slot).option = "Megumi") {
                if !ReplaceMegumi(coord) {         ; Megumi gone and not placed again
                    maxedCoordinates.Push(coord)
                    successfulCoordinates.RemoveAt(i)
                    continue
                }
                i++
                continue
            }
            if IsMaxUpgrade() {
                AddToLog("Max upgrade reached for: X" coord.x " Y" coord.y)
                maxedCoordinates.Push(coord)
                successfulCoordinates.RemoveAt(i)
                continue
            }
            Sleep(200)
            UseAbilityIfOff(SlotSettings(coord.slot).option, coord)
            if cardSelectorOpened()
                cardSelector()
            CheckUpgradeMahoraga()
            EndMatchIfOver()
            Reconnect()
            i++
        }

        if (successfulCoordinates.Length = 0) {
            Reconnect()
            CheckUpgradeMahoraga()
            if cardSelectorOpened()
                cardSelector()
            ClickPoint(PT_NEXT)
            EndMatchIfOver()
            Sleep(2000)
        }
        Reconnect()
    }
}

; "Upgrade Equally": upgrades the units of one slot a few levels each, in turn
MaxingSlot(group) {
    i := 1
    while (group.Length >= 1) {
        if (i > group.Length)
            i := 1
        coord := group[i]
        s := SlotSettings(coord.slot)
        CheckScheduledTasks()
        enableSkyArk()
        RetryHiddenUnits()

        if IsMaxed(coord) {
            AddToLog("Unit already maxed at: X" coord.x " Y" coord.y ". Skipping upgrade.")
            maxedCoordinates.Push(coord)
            group.RemoveAt(i)
            ClickPoint(PT_NEXT)
            ClickPoint(PT_PARK_MOUSE)
            continue
        }

        isCapped := UpgradeUnit(coord.x, coord.y, UPGRADES_PER_VISIT, s.levelCap)
        CastMeguminIfReady(coord, s.option)
        CheckUpgradeMahoraga()
        UseAbilityIfOff(s.option, coord)

        if !isAccessible {
            ; Megumi disappears when Mahoraga is summoned: place a new one.
            ; (Before: if Mahoraga was not detected, Megumi stayed in the
            ; group forever and the macro looped here until the match ended.)
            if (s.option = "Megumi" && ReplaceMegumi(coord)) {
                i++
            } else {
                GiveUpUnit(coord)
                group.RemoveAt(i)
            }
        } else if (IsMaxUpgrade() || isCapped) {
            AddToLog("Max upgrade reached for: X" coord.x " Y" coord.y ". Moving onto next unit")
            maxedCoordinates.Push(coord)
            group.RemoveAt(i)
        } else {
            i++
        }

        if cardSelectorOpened()
            cardSelector()
        EndMatchIfOver()
        Reconnect()
    }
}

; ==============================================================================
; Upgrading one unit
; ==============================================================================

; The unit placed at this spot (successfulCoordinates), 0 when none
PlacedUnitAt(x, y) {
    for unit in successfulCoordinates
        if (unit.x = x && unit.y = y)
            return unit
    return 0
}

; "Auto: Off" in the open unit panel (the game's auto upgrade is off)
AutoUpgradeOffSeen() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    Critical("On")
    ft.ScreenShot(146 + sx, 342 + sy, 190 + sx, 351 + sy)
    ok := true
    for i, pts in PT_AUTO_OFF
        for pt in pts {
            c := ft.GetColor(pt[1] + sx, pt[2] + sy, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF
            lo := i = 1 ? 0x38 : 0x66, hi := i = 1 ? 0x62 : 0x98
            ok := ok && Min(r, gr, b) >= lo && Max(r, gr, b) <= hi && Max(r, gr, b) - Min(r, gr, b) <= 20
        }
    Critical("Off")
    return ok
}

; The "Upgrade" button of the open panel: 1 bright green (enough money), 0 dark
; green (not enough), -1 not read
UpgradeAffordable() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, bright := 0, dark := 0
    Critical("On")
    ft.ScreenShot(156 + sx, 373 + sy, 264 + sx, 377 + sy)
    for pt in PT_UPGRADE_BUTTON {
        c := ft.GetColor(pt[1] + sx, pt[2] + sy, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF
        bright += gr >= 0xB0 && r <= 0x70 && b <= 0x40
        dark += gr >= 0x30 && gr <= 0x65 && r <= 0x30 && b <= 0x20
    }
    Critical("Off")
    return bright = 2 ? 1 : dark = 2 ? 0 : -1
}

PressAutoUpgrade() {
    SendGameKey("t")
    KeyWait("t")
}

; One visit with the auto upgrade: T, AUTO_T_HOLD ms (less once "levels" new
; levels are seen), T. Then "Auto: Off" is checked: still on = a T was lost,
; pressed once more. unit.autoOn: turned on by the macro and not seen off since
; (card screen, panel closed...): the next visit turns it off.
UpgradeByAuto(unit, levels) {
    global autoTMisses, autoTHold
    if Seen(MaxUpgrade, R_MAX_UPGRADE, , , true) {
        AutoUpgradeIsOff(unit)
        return
    }
    option := IsObject(unit) ? SlotSettings(unit.slot).option : ""
    off := AutoUpgradeOffSeen()
    if (option = "Farm" || option = "Auto") {          ; its auto upgrade stays on
        if off
            PressAutoUpgrade()
        return
    }
    left := !off && IsObject(unit) && unit.HasOwnProp("autoOn")
    level := ReadUnitLevel(), paid := UpgradeAffordable(), seenOn := left
    if !left {
        if (off && paid = 0)                           ; no money: nothing to do
            return
        start := A_TickCount
        PressAutoUpgrade()
        if IsObject(unit)
            unit.autoOn := true
        if !off {
            Sleep(AUTO_T_LAG)
            if AutoUpgradeOffSeen() {                  ; it was on: off now
                AutoUpgradeIsOff(unit)
                return
            }
        }
        while ((rest := autoTHold - (A_TickCount - start)) > 0) {
            Sleep(Min(rest, 20))
            seenOn := seenOn || (off && !AutoUpgradeOffSeen())
            if (level >= 0 && ReadUnitLevel() >= level + levels)
                break
        }
    }
    PressAutoUpgrade()
    isOff := !(off || left)                            ; its button can't be read here: two T = as it was
    start := A_TickCount
    while (!isOff && A_TickCount - start < AUTO_T_SEEN_WAIT) {
        Sleep(20)
        if AutoUpgradeOffSeen()
            isOff := seenOn || A_TickCount - start >= AUTO_T_LAG
        else if Seen(MaxUpgrade, R_MAX_UPGRADE, , , true)   ; maxed: nothing left to turn off
            isOff := true
        else
            seenOn := true
    }
    if (!isOff && UpgradeTabOpened() && !cardSelectorOpened()) {   ; (else the T went elsewhere: turned off at the next visit)
        PressAutoUpgrade()                             ; one T lost
        isOff := WaitUntil(AutoUpgradeOffSeen, AUTO_T_SEEN_WAIT, 30)
    }
    if isOff
        AutoUpgradeIsOff(unit)

    ; enough money and no new level: the time between the two T is too short here
    if (left || paid != 1 || level < 0)
        return
    if WaitUntil(() => ReadUnitLevel() > level || Seen(MaxUpgrade, R_MAX_UPGRADE, , , true), AUTO_T_LAG, 30)
        autoTMisses := 0
    else {
        if (++autoTMisses >= 2)
            autoTHold += AUTO_T_HOLD_MORE
        if (autoTMisses = AUTO_T_MISS_MAX)
            AddToLog("Auto upgrade (T): no new level " AUTO_T_MISS_MAX " times in a row with enough money, back to R")
    }
}
AutoUpgradeIsOff(unit) {
    if (IsObject(unit) && unit.HasOwnProp("autoOn"))
        unit.DeleteProp("autoOn")
}

; The level is read once, then R just as many times as needed: never above the
; cap (user 20/12/2026: "0, 1 then 2 in one go", the unit was opened again for
; each level). True when the cap is reached.
UpgradeToCap(level, nbUpgrade, levelCap) {
    wanted := Min(levelCap, level + nbUpgrade)
    if (level < wanted && UpgradeAffordable() = 0)     ; no money: no red text for nothing
        return false
    loop wanted - level {
        SendGameKey("r")
        KeyWait("r")
        Sleep(UPGRADE_R_GAP)
    }
    if (level < wanted)                                ; the panel catches up: the next visit reads the right level
        WaitUntil(() => ReadUnitLevel() >= wanted, UPGRADE_R_WAIT, 30)
    return ReadUnitLevel() >= levelCap
}

; Neither a level nor an Upgrade button in what opens on this unit, UPGRADE_BLIND_MAX
; visits in a row: nothing to upgrade there (a panel not known yet). Stadium only.
global UPGRADE_BLIND_MAX := 8

NothingToUpgrade(unit) {
    if (!InStadiumMatch() || ReadUnitLevel() >= 0 || UpgradeAffordable() >= 0) {
        unit.blind := 0
        return false
    }
    unit.blind := (unit.HasOwnProp("blind") ? unit.blind : 0) + 1
    if (unit.blind = UPGRADE_BLIND_MAX) {
        AddToLog("Upgrade: no level and no Upgrade button in the panel at X" unit.x " Y" unit.y ", " UPGRADE_BLIND_MAX " times in a row: next unit")
        SaveDebugCapture("StadiumNothingToUpgrade", , STADIUM_WALL_CAPTURES)
    }
    return unit.blind >= UPGRADE_BLIND_MAX
}

; Opens the unit and upgrades it: T on, T off (UpgradeByAuto), or R up to
; nbUpgrade times when the level must be exact (level cap, one level wanted).
; Returns true when the level cap (levelCap > 0) is reached.
; retry: a unit that was behind a defense, one click is enough to see it still is.
UpgradeUnit(x, y, nbUpgrade := 3, levelCap := 0, retry := false) {
    global isAccessible := false, defenseInFront := false
    maxRetries := 0
    ; its neighbour opened instead (name of the panel), or a defense: another
    ; point of the unit; the last try takes the unit that opens, as before (not
    ; when a defense is in front: its neighbour would be upgraded in its place)
    unit := PlacedUnitAt(x, y), points := unit ? BufferClickPoints(unit) : [[x, y + UNIT_CLICK_DY]], at := 1, failed := []
    loop 6 {
        ; Stadium walls followed: the panel is closed before the scheduled
        ; tasks, not just after (they don't look at the walls while a unit
        ; panel is open: 17/12, 121 looks put off, Misty's panel open)
        if ((stadiumWalls.Length || wallLater.Length || wallToBuy.Length || DefenseLookDue()) && UpgradeTabOpened())
            ClickPoint(PT_CLOSE_UPGRADE)
        CheckScheduledTasks()
        if cardSelectorOpened()
            cardSelector()
        CloseProfileIfOpen(R_CLOSE_PROFILE)
        CheckUpgradeMahoraga()
        CloseOpenPanel()

        ClickUnit(points[at][1], points[at][2], 0, at > 1 ? UNIT_HOVER_RETRY : 0, at - 1)   ; no other unit hovered on the way
        ; ClickUnit does not pause after the click: wait for the panel (was 100 ms
        ; fixed). Nothing opened: the end screen may be up, no unit can be clicked
        ; then (user 20/12/2026: all the tries made for nothing, "inaccessible")
        if !WaitUntil(UpgradeTabOpened, 200, 25)
            EndMatchIfOver()
        other := ""
        if DefensePanelOpen()
            other := "a defense (decoy, wall...)", defenseInFront := true
        else if (unit && (A_Index < 6 || defenseInFront) && UpgradeTabOpened()) {
            if PanelWrongUnit(unit.slot)
                other := "the unit of slot " panelOtherSlot
            else if (at > 1)
                unit.clickX := points[at][1], unit.clickY := points[at][2]
        }
        if (other != "") {
            if (!unit || (retry && defenseInFront))
                break
            if (at = 1)
                AddToLog("Upgrade: " other " opened instead of the unit of slot " unit.slot ", clicking another point of it")
            if (unit.HasOwnProp("clickX") && unit.clickX = points[at][1] && unit.clickY = points[at][2])
                unit.DeleteProp("clickX")
            if (A_Index = 5 && !defenseInFront)
                PanelNameFailed(unit.slot)
            failed.Push(points[at]), at := Min(at + 1, points.Length)
            NextUnitPoint(points, at, failed)
            continue
        }
        if (IsMaxUpgrade() && maxRetries < 5) {
            ClickPoint(PT_CLOSE_UPGRADE)
            maxRetries++
            continue
        }
        if UpgradeTabOpened() {
            if DefensePanelSeen() {          ; its title came later than its (i) button
                defenseInFront := true
                continue
            }
            isAccessible := true
            break
        }
    }
    nothing := isAccessible && unit && NothingToUpgrade(unit)
    if isAccessible
        defenseInFront := false, isAccessible := !nothing
    if (defenseInFront || nothing) {
        CloseOpenPanel()                     ; no R there
        return false
    }

    if (AUTO_T_UPGRADE && autoTMisses < AUTO_T_MISS_MAX && nbUpgrade > 1 && !levelCap) {
        if !isAccessible
            return false
        ; one unit at a time (priority): all the money; else nbUpgrade levels at most, then the next unit
        UpgradeByAuto(unit, (AppConfig.PriorityUpgrade && !AppConfig.UpgradeEqually) ? 99 : nbUpgrade)
        if stadiumWalls.Length
            StadiumWallTick(true)
        return false
    }

    if (isAccessible && levelCap > 0 && (level := ReadUnitLevel()) >= 0) {
        capped := UpgradeToCap(level, nbUpgrade, levelCap)
        if (!capped && stadiumWalls.Length)
            StadiumWallTick(true)
        return capped
    }

    loop nbUpgrade {
        Sleep(50)
        if (levelCap > 0 && LevelSeen(levelCap))
            return true
        SendGameKey("r")
        KeyWait("r")
        Sleep(50)
        if (levelCap > 0 && LevelSeen(levelCap - 1))
            return false
        ; Stadium: "A wall has fallen!" and the walls looked at after each R,
        ; not once per cycle (user 19/12/2026). A wall placed closes the
        ; panel: the next visit opens it again.
        if (isAccessible && stadiumWalls.Length && StadiumWallTick(true))
            return false
    }
    Sleep(100 + UPGRADE_CYCLE_WAIT)   ; end of the cycle, before the "max upgrade" check and the next cycle
    return false
}

; Upgrades one unit (coord = {x, y, slot}) until it is maxed (or capped /
; not accessible). Returns true once Mahoraga has been summoned (Megumi).
MaxingUnit(coord, option := "", mahoragaOut := false, levelCap := 0) {
    while !IsMaxUpgrade() {
        CheckScheduledTasks()
        RetryHiddenUnits()
        isCapped := UpgradeUnit(coord.x, coord.y, UPGRADES_PER_VISIT, levelCap)
        CastMeguminIfReady(coord, option)
        abilityUsed := UseAbilityIfOff(option, coord)
        ; Megumi summoned Mahoraga: by our click, or by the game's auto ability
        ; (then the button is already ON and only "Megumi is gone" tells it)
        if (option = "Megumi" && !mahoragaOut && (abilityUsed || !isAccessible)) {
            mahoragaOut := true
            if !ReplaceMegumi(coord)
                break
            continue
        }
        if (isCapped || !isAccessible || IsMaxUpgrade())
            break
        CheckUpgradeMahoraga()
        if cardSelectorOpened()
            cardSelector()
        EndMatchIfOver()
        Sleep(100)
        Reconnect()
    }
    ParkMouse()
    return mahoragaOut
}

; Upgrade until the ability switch appears ("Off"), then turn it on when
; "activate" (Rukia.ahk turns it on later itself). True when "Off" was seen.
UpgradeUnitToAbility(x, y, activate := true) {
    while (!IsMaxUpgrade() && !AbilityOffSeen()) {
        CheckScheduledTasks()
        UpgradeUnit(x, y, 1)
        if (!isAccessible || IsMaxUpgrade())
            break
        if AbilityOffSeen() {
            ; 13/12/2026: was clicked even when !activate: the Rukias were turned
            ; ON at once, then "Off" was no longer seen ("ability switch not seen")
            if activate
                ClickPoint(AbilityPt())
            break
        }
        if cardSelectorOpened()
            cardSelector()
        EndMatchIfOver()
        Sleep(100)
        Reconnect()
    }
    unlocked := AbilityOffSeen()
    if (unlocked && activate)
        ClickPoint(AbilityPt())
    ParkMouse()
    return unlocked
}

; Misty (asked 13/12/2026): upgraded to "level" just after his placement, then
; the placement goes on. He is not counted as maxed: the upgrade phase takes
; him to the max like the others, in his slot's priority. Waits for money
; (MISTY_UPGRADE_TIMEOUT at most). UpgradeToCap() presses R only for the levels
; missing; the level is read again on the next visit (not enough money).
UpgradeUnitToLevel(x, y, level) {
    start := A_TickCount
    loop {
        CheckScheduledTasks()
        capped := UpgradeUnit(x, y, level, level)      ; from 0: all its levels in one visit
        if (capped || !isAccessible || IsMaxUpgrade() || ReadUnitLevel() >= level)
            break
        if (A_TickCount - start > MISTY_UPGRADE_TIMEOUT) {
            AddToLog("Level " level " not reached in " MISTY_UPGRADE_TIMEOUT // 1000 " s: placement goes on")
            break
        }
        if cardSelectorOpened()
            cardSelector()
        EndMatchIfOver()
        Sleep(100)
        Reconnect()
    }
    if UpgradeTabOpened()
        ClickPoint(PT_CLOSE_UPGRADE)
    ParkMouse()
}

; Megumin is upgraded in the upgrade phase like the other units. Called right
; after UpgradeUnit() (panel still open): once her level is
; MEGUMIN_CAST_LEVEL or more, uses her ability once (Enel's Sky Ark button)
; and aims it at the middle of the screen. True when it cast.
CastMeguminIfReady(coord, option) {
    if (option != "Megumin" || !isAccessible || coord.HasOwnProp("meguminCast"))
        return false
    if !MeguminLevelReached()
        return false
    coord.meguminCast := true
    ClickPoint(SkyArkPt())
    Sleep(MEGUMIN_TARGET_DELAY)
    ClickPoint(PT_GAME_CENTER)
    Sleep(MEGUMIN_TARGET_DELAY)
    if UpgradeTabOpened()
        ClickPoint(PT_CLOSE_UPGRADE)
    AddToLog("Megumin: ability used on the middle of the screen")
    return true
}

; Open panel shows level MEGUMIN_CAST_LEVEL or more (3 upgrades per visit
; can jump over level 6 itself)
MeguminLevelReached() {
    if (ReadUnitLevel() >= MEGUMIN_CAST_LEVEL)
        return true
    return Seen(MaxUpgrade, R_MAX_UPGRADE)
}

; ==============================================================================
; Enel: Sky Ark every 3 minutes
; ==============================================================================
enableSkyArk() {
    global enel
    if !enel.hasEnel
        return
    if (Mod(Integer(FormatTime(, "m")), SKY_ARK_EVERY_MINUTES) != 0) {
        enel.alreadyEnabledSkyArk := false
        return
    }
    if enel.alreadyEnabledSkyArk
        return
    if UpgradeTabOpened()
        ClickPoint(PT_CLOSE_UPGRADE)
    ClickUnit(enel.x, enel.y + UNIT_CLICK_DY, 200)
    if DefensePanelOpen() {              ; its name must never be taken for Enel's
        AddToLog("Sky Ark: a defense (decoy, wall...) opened on Enel's spot, trying again")
        ClickPoint(PT_CLOSE_UPGRADE)
        return
    }
    if !IsObject(enel.panel)
        CaptureEnelPanel()
    ; Enel's auto switch is never clicked here (before: when its "Off" was not
    ; seen yet, the macro clicked Auto). Sky Ark only on Enel's own panel.
    ; 13/12/2026 (user: "it clicks on Enel and says there is no Enel panel"):
    ; - the name is waited for (ENEL_PANEL_WAIT): checked once 200 ms after the
    ;   click before, the panel could still be opening;
    ; - the remembered name can be another unit's: taken when a placement or
    ;   backtracking click of Enel's slot opened a neighbour (packed units), and
    ;   it was kept for the whole run. A panel that opens on Enel's own spot
    ;   but never matches (ENEL_RETAKE_AFTER times in a row) is Enel's: its
    ;   name is taken again from it.
    if (IsObject(enel.panel) && !WaitUntil(EnelPanelOpen, ENEL_PANEL_WAIT, 100)) {
        if !UpgradeTabOpened() {
            AddToLog("Sky Ark: no unit panel opened on Enel's spot, trying again")
            return
        }
        enel.misses++
        if (enel.misses < ENEL_RETAKE_AFTER) {
            AddToLog("Sky Ark: the panel on Enel's spot is not the remembered Enel name, trying again")
            ClickPoint(PT_CLOSE_UPGRADE)
            return
        }
        AddToLog("Sky Ark: Enel's name did not match " enel.misses " times on its own spot, taken again")
        enel.panel := ""
        CaptureEnelPanel()
    }
    enel.misses := 0
    ClickWait(SkyArkPt()[1], SkyArkPt()[2], 200)
    ClickPoint(PT_CLOSE_UPGRADE)
    Sleep(1500) ; wait for the sky ark text to fade
    enel.alreadyEnabledSkyArk := true
}

; ==============================================================================
; Megumi / Mahoraga
; ==============================================================================
MahoragaOut() {
    for _, formPattern in MAHORAGA_FORMS {
        if Seen(formPattern, R_MAHORAGA_ADAPT)
            return true
    }
    return false
}

; Picks the adaptations in the order chosen in the UI
CheckUpgradeMahoraga() {
    for adaptation in [AppConfig.MegumiAdapt1, AppConfig.MegumiAdapt2, AppConfig.MegumiAdapt3] {
        if !Seen(AdaptationText, R_MAHORAGA_ADAPT)
            return
        if MAHORAGA_ADAPT_X.Has(adaptation)
            BetterClick(MAHORAGA_ADAPT_X[adaptation], MAHORAGA_ADAPT_Y)
    }
}

setFormMahoraga() {
    formPattern := MAHORAGA_FORMS.Has(AppConfig.MegumiForm) ? MAHORAGA_FORMS[AppConfig.MegumiForm] : DefForm
    loop 10 {
        if Seen(formPattern, R_MAHORAGA_FORM)
            return
        ClickWait(PT_MAHORAGA_FORM[1], PT_MAHORAGA_FORM[2], 1000)
    }
}

; Megumi used her ability: Mahoraga is summoned and Megumi disappears.
; Waits for Mahoraga, sets its form, then places Megumi again and updates
; coord (x, y). False when Megumi could not be placed again.
ReplaceMegumi(coord) {
    AddToLog("Megumi gone (Mahoraga summoned?): waiting for Mahoraga")
    if UpgradeTabOpened()
        ClickPoint(PT_CLOSE_UPGRADE)
    if WaitForMahoraga(MAHORAGA_SUMMON_WAIT)
        setFormMahoraga()
    else
        AddToLog("Mahoraga not seen, placing Megumi again anyway")
    newPos := ReplaceUnit(coord.slot, coord.x, coord.y)
    if !newPos {
        AddToLog("Megumi could not be placed again (placement limit, money or no free spot)")
        return false
    }
    coord.x := newPos[1], coord.y := newPos[2]
    AddToLog("Megumi placed again at X" coord.x " Y" coord.y)
    return true
}

; True as soon as Mahoraga is on screen, false after timeout ms
WaitForMahoraga(timeout) {
    endTick := A_TickCount + timeout
    loop {
        CheckUpgradeMahoraga()
        if MahoragaOut()
            return true
        if (A_TickCount >= endTick)
            return false
        SleepWithBufferTick(MAHORAGA_POLL)
    }
}

; Places the unit of this slot again: first on its old spot (freed when
; Megumi left), then Lotus candidates, then a spiral from the center.
; Returns [x, y], or 0 after MEGUMI_REPLACE_TRIES spots / placement limit.
ReplaceUnit(slot, oldX, oldY) {
    center := PlacementCenter()
    spiral := NewSpiral()
    CoordToTest.Push([oldX, oldY])
    x := center[1], y := center[2]
    tries := 0
    while (tries < MEGUMI_REPLACE_TRIES) {
        CheckScheduledTasks()
        if (CoordToTest.Length >= 1) {
            pt := CoordToTest.Pop()
            x := pt[1], y := pt[2]
            if (CoordAlreadyTested(x, y) && !(x = oldX && y = oldY))
                continue
        } else {
            MoveSpiral(spiral, &x, &y, center[1], center[2], REPLACE_BOUNDS)
            TurnSpiral(spiral)
        }
        if TooCloseToBigUnit(x, y) {
            tries++
            continue
        }
        if PlaceUnit(x, y, slot)
            return [x, y]
        if CardsCameDuringTry() {            ; cards during the try: same spot again, not a try
            CoordToTest.Push([x, y])
            continue
        }
        if CheckInfinitePlacement()          ; red text: this unit hit its placement limit
            return 0
        if NotEnoughMoneyVisible() {
            CoordToTest.Push([x, y])         ; retry this spot once we have money
            SleepWithBufferTick(MEGUMI_MONEY_WAIT)
        } else {
            tries++
            if !CoordAlreadyTested(x, y)
                TestedCoord.Push([x, y])
        }
        ClickPoint(PT_NEXT)
        ClickPoint(PT_PARK_MOUSE_2)
        PlacementChecks()                    ; cards, end of match, disconnect
    }
    return 0
}
