; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Upgrade.ahk - Upgrading units, abilities, Enel Sky Ark
; (Megumi: Megumi.ahk, fusion of Vego and Carrot: Fusion.ahk, Magician: Gums.ahk)
; ==============================================================================

#Requires AutoHotkey v2.0

global isAccessible := false   ; set by UpgradeUnit(): could we open the unit?
global defenseInFront := false ; set by UpgradeUnit(): not opened, a defense (decoy, wall...) opened instead
; The 1st Enel of the match. panel: his name in his panel (CaptureEnelPanel), misses: it did not
; match, times in a row. next: time of the next Sky Ark, fails: tries in a row that did not open him
global enel := NoEnel()
NoEnel() => { hasEnel: false, unit: 0, x: 0, y: 0, panel: "", misses: 0, next: 0, fails: 0, shot: false }
ResetEnel() {
    global enel := NoEnel()
}
global ENEL_PANEL_WAIT    := 1500   ; Sky Ark: wait this long for Enel's name in the panel after the click (ms)
global ENEL_RETAKE_AFTER  := 2      ; Sky Ark: name not matching this many times in a row on Enel's spot -> taken again

global R_UPGRADE_TAB     := [50, 110, 400, 460]
global FIRST_PLACE       := [48, 420, 110, 452]    ; where "First" always is in it (its middle at 79, 436)
global R_UNIT_EXISTENCE  := [280, 280, 300, 300]
global R_MAX_UPGRADE     := [220, 320, 260, 350]
global MAX_TAG           := { x: 199, y: 237, cols: 27, rows: 13, yellow: 45, dark: 90 }   ; client: "(MAX)" beside the level: its yellow points and the dark ones of the panel around it
global R_LEVEL_DIGIT     := [211, 282, 231, 296]   ; "[n]" of "UPG [n]" in the unit panel (client 176-196, 236-250)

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
global SKY_ARK_EVERY       := 180000 ; ms from one Sky Ark to the next
global SKY_ARK_RETRY       := [5000, 30000, 60000, 120000] ; ms before the next try when Enel can't be opened (then always the last one)
global SKY_ARK_ROOM        := 8000   ; ms: not with a Buffer / Rukia click due this soon...
global SKY_ARK_LATE        := 30000  ; ...due for this long without such a gap:
global SKY_ARK_ROOM_MIN    := 5000   ; a smaller one is enough
global MEGUMIN_CAST_LEVEL   := 6           ; Megumin casts her ability once at this upgrade level
; Megumin's ability: same button as Enel's Sky Ark (SkyArkPt(), moved in the Stadium)
global PT_GAME_CENTER       := [400, 300]  ; middle of the 800x600 game area (client coords)
global MEGUMIN_TARGET_DELAY := 300         ; between the ability click and the target click (ms)
global MISTY_PLACE_LEVEL    := 2           ; Misty is upgraded to this level as soon as he is placed
global MISTY_UPGRADE_TIMEOUT := 90000      ; ...for this long at most (no money), then the placement goes on (ms)

; The quickest first: this is asked all the time
UpgradeTabOpened() {
    return Seen(UnitExistence, R_UNIT_EXISTENCE) || SeenInPlace(FirstPriority, R_UPGRADE_TAB, FIRST_PLACE)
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
    return MaxSeen()
}

; "(MAX)" beside the level, or "Max Upgrade" in the middle of the panel: the white arrow over
; the open unit moves in front of the panel and hid the 2nd one (user 23/12/2026: a unit was
; upgraded for a minute after its max). It can't hide both. Only with a unit's panel open: the
; ground looked like it without one (24/12/2026 00:49: 3 Rukias left as maxed before they opened)
MaxSeen(strict := false) => (MaxTagSeen() || Seen(MaxUpgrade, R_MAX_UPGRADE, , , strict)) && UpgradeTabOpened()

MaxTagSeen(dx := 0, dy := 0, shot := true) {
    t := MAX_TAG, yellow := 0, dark := 0
    for c in GridColors(t.x, t.y, t.cols, t.rows, 1, dx, dy, shot) {
        r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        yellow += r >= 200 && g >= 150 && b <= 110
        dark += r <= 110 && g <= 100 && b <= 45
    }
    return yellow >= t.yellow && dark >= t.dark
}

; Clicks the ability button if it is OFF (only when Auto Ability is checked).
; Enel (Sky Ark timer), Buffer units (timed chain), Megumin (cast once at
; level 6) and the Rukias of the 21 s chain (Rukia.ahk) handle their own
; ability. coord: the unit (placed units); without it a Rukia is never clicked
; (just placed: Rukia.ahk decides which ones are in the chain), nor a Megumi (he
; leaves: ReplaceMegumi must follow), whose ability waits while Mahoraga is here.
; Vego and Carrot: their ability is the fusion (Fusion.ahk). Magician: his gums (Gums.ahk).
; Griffin: Sacrifice, and the Buffers he eats (Griffin.ahk). Chrollo: his bookmark (Chrollo.ahk).
UseAbilityIfOff(option := "", coord := "") {
    if (option = "Enel" || option = "Buffer" || option = "Megumin" || option = "Vego" || option = "Carrot" || option = "Magician" || option = "Griffin" || option = "Food" || option = "Chrollo")
        return false
    if (option = "Megumi" && (!IsObject(coord) || !MegumiMayCast()))
        return false
    if (option = "Rukia" && (!IsObject(coord) || coord.HasOwnProp("rukiaChain")))
        return false
    if (option = "Rukia" && rukiaQueue.Length)       ; a Rukia of the chain may have opened instead: not before the chain is done
        return false
    if (AppConfig.AutoAbility && AbilityOffSeen()) {
        if (TimedUnitsInTeam() && TimeStopped()) {   ; the names can't be read during a time stop
            WaitClearPicture()
            if !AbilityOffSeen()
                return false
        }
        if TimedUnitPanel(option) {                  ; its neighbour opened: a Buffer / Rukia waits for its time
            AddToLog("Auto Ability: the panel of a timed unit (Buffer / Rukia...) opened instead, not clicked")
            return false
        }
        ClickPoint(AbilityPt())
        return true
    }
    return false
}

; The open panel has an ability button (Fusion, gums, Sky Ark...): the white "E" of its
; key, the same pixels on every capture (2 px lower while it is pressed). A unit with
; no ability has none. dx, dy, shot: tests only.
global ABILITY_KEY_AT     := [346, 333]      ; client: top left of the letter (7 x 10 px)
global ABILITY_KEY_WHITE  := [[0, 0], [3, 0], [6, 0], [0, 3], [0, 5], [3, 4], [0, 8], [0, 9], [3, 9], [6, 9]]
global ABILITY_KEY_DARK   := [[3, 2], [6, 2], [3, 7], [6, 7], [-3, 0], [-3, 5], [-3, 9], [9, 0], [9, 5], [9, 9]]

AbilityKeySeen(dx := 0, dy := 0, shot := true) => KeyLetterAt(ABILITY_KEY_AT[1], ABILITY_KEY_AT[2], ABILITY_KEY_WHITE, ABILITY_KEY_DARK, dx, dy, shot)

; The button drawn smaller: while it recharges, and sometimes for a whole match although it is
; ready (Griffin 26/12/2026 04:28 and 10:08, Chrollo 10:24: taken for "no button")
global ABILITY_SMALL_AT    := [343, 332]
global ABILITY_SMALL_WHITE := [[0, 0], [2, 0], [4, 0], [0, 2], [0, 5], [2, 3], [2, 4], [0, 7], [2, 7], [4, 7]]
global ABILITY_SMALL_DARK  := [[2, 2], [4, 2], [2, 5], [4, 5], [-2, 0], [-2, 3], [-2, 7], [6, 0], [6, 3], [6, 7]]
AbilityKeySmall(dx := 0, dy := 0, shot := true) => KeyLetterAt(ABILITY_SMALL_AT[1], ABILITY_SMALL_AT[2], ABILITY_SMALL_WHITE, ABILITY_SMALL_DARK, dx, dy, shot)

; Two ability buttons, one above the other (Chrollo's "Phantom Tome" and "Bookmark", 26/12/2026 10:27)
global ABILITY_TWO_DY := [-35, 30]             ; px from the place of a single one
TwoAbilityKeys(dx := 0, dy := 0, shot := true) {
    for off in ABILITY_TWO_DY
        if !KeyLetterAt(ABILITY_KEY_AT[1], ABILITY_KEY_AT[2] + off, ABILITY_KEY_WHITE, ABILITY_KEY_DARK, dx, dy, shot)
            return false
    return true
}

; The letter with these white and dark points, its top left there (2 px around)
KeyLetterAt(x, y, white, dark, dx, dy, shot) {
    y += AbilityDy(), w := 18, h := 18                          ; from 5 px left of it, 4 px above
    grey := []
    for c in GridColors(x - 5, y - 4, w, h, 1, dx, dy, shot)
        grey.Push((((c >> 16) & 0xFF) * 38 + ((c >> 8) & 0xFF) * 75 + (c & 0xFF) * 15) >> 7)
    at := (px, py) => grey[(4 + py) * w + 5 + px + 1]
    for sy in [0, 1, 2, 3, -1, -2] {
        for sx in [0, -1, 1] {
            ok := true
            for pt in white
                ok := ok && at(sx + pt[1], sy + pt[2]) >= 170
            if ok
                for pt in dark
                    ok := ok && at(sx + pt[1], sy + pt[2]) <= 110
            if ok
                return true
        }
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

    for group in GroupBySlotPriority(successfulCoordinates) {
        ChrolloTurn(group[1].slot)                     ; his turn, or the one of the slot he steals (Chrollo.ahk)
        if (UnitOption(group[1]) = "Griffin") {        ; fed, not upgraded (Griffin.ahk)
            GriffinTurn()
            continue
        }
        if AppConfig.UpgradeEqually {
            MaxingSlot(group)
            continue
        }
        for coord in group {
            s := SlotSettings(coord.slot)
            CheckScheduledTasks()
            if IsMaxed(coord) {
                AddToLog("Unit already maxed at: X" coord.x " Y" coord.y ". Skipping upgrade.")
                continue
            }
            if !PlacedUnitAt(coord.x, coord.y)          ; merged into another one meanwhile (Fusion.ahk)
                continue
            option := UnitOption(coord)
            MaxingUnit(coord, option, s.levelCap)
            ; its last level may have brought its ability. Megumi: he leaves, placed and upgraded again
            if (UseAbilityIfOff(option, coord) && option = "Megumi" && ReplaceMegumi(coord, true))
                MaxingUnit(coord, option, s.levelCap)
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
; A unit that can't be opened: the next units are upgraded meanwhile, and it is tried
; again, behind a defense every HIDDEN_RETRY_EVERY ms (a decoy falls after some hits),
; else (an effect, somebody else's unit over it) twice as long after each try. Once it
; opens it is upgraded at once: its slot comes before the others in the order.
; Before 23/12/2026 only behind a defense: 8 units in 2 days stayed at their level, one
; of them for 20 minutes.
; ------------------------------------------------------------------------------
global HIDDEN_RETRY_EVERY := 60000    ; ms
global HIDDEN_RETRY_MAX   := 480000   ; ms
global HIDDEN_TURN_WAIT   := 20000    ; ms: units upgraded in turn (no priority order)
global hiddenUnits := []              ; this match's units waiting for that: unit.hiddenNext, .hiddenWait

; The unit can't be opened: the next one
GiveUpUnit(coord) {
    AddToLog("Unit inaccessible for: X" coord.x " Y" coord.y ". Moving onto next unit (" (defenseInFront ? "a defense is in front, " : "") "tried again later)")
    ForgetUnit(coord, hiddenUnits)
    maxedCoordinates.Push(coord), hiddenUnits.Push(coord)
    coord.hiddenWait := HIDDEN_RETRY_EVERY, coord.hiddenNext := A_TickCount + HIDDEN_RETRY_EVERY
    UnitShot()
}

; What was over a unit that did not open, to know why (3 pictures per match at most)
global unitShots := 0
UnitShot() {
    global unitShots
    if (++unitShots <= 3)
        SaveDebugCapture("UnitNotOpened", , true)
}

RetryHiddenUnits() {
    static busy := false
    if (busy || !hiddenUnits.Length)
        return
    busy := true
    try {
        for unit in hiddenUnits.Clone() {
            if (A_TickCount < unit.hiddenNext || unit = unitInHand || !PlacedUnitAt(unit.x, unit.y))
                continue
            s := SlotSettings(unit.slot)
            UpgradeUnit(unit.x, unit.y, UPGRADES_PER_VISIT, s.levelCap, true)
            if isAccessible {
                AddToLog("The unit at X" unit.x " Y" unit.y " can be opened again: upgraded now")
                MaxingUnit(unit, UnitOption(unit), s.levelCap)
                if isAccessible {                      ; maxed (else: later again)
                    AddToLog("Max upgrade reached for: X" unit.x " Y" unit.y)
                    ForgetUnit(unit, hiddenUnits)
                }
                unit.hiddenWait := HIDDEN_RETRY_EVERY
            } else if !defenseInFront
                unit.hiddenWait := Min(unit.hiddenWait * 2, HIDDEN_RETRY_MAX)
            unit.hiddenNext := A_TickCount + unit.hiddenWait
        }
    } finally
        busy := false
}

; What some units need after their placement, done between two units (no panel has to
; stay open). Each one looks at its clock first and has its own guard: a unit
; upgraded there comes back here for the others.
UnitEvents() {
    if TimeStopped()         ; they need the colours and the names: later (TimeStop.ahk)
        return
    enableSkyArk()           ; Enel's Sky Ark, every 3 minutes
    RetryHiddenUnits()       ; a unit that could not be opened
    MegumiTick()             ; Megumi gone: placed again (Megumi.ahk)
    FusionTick()             ; a Vego and a Carrot maxed: one unit (Fusion.ahk)
    GumTick()                ; Magician's gums that are not on the path yet (Gums.ahk)
    GriffinTick()            ; Griffin: his Buffers (Griffin.ahk)
    ChrolloTick()            ; Chrollo: the unit he steals, placed again (Chrollo.ahk)
}

; Nothing left to upgrade: keep skipping / picking cards until the match ends
WaitForMatchEnd() {
    GriffinTurn()
    ChrolloTurn()
    loop
        IdleStep()
}

; A second without upgrades
IdleStep() {
    EndMatchIfOver()
    Reconnect()
    CheckScheduledTasks()
    UnitEvents()
    ClickPoint(PT_NEXT)
    loop 5 {
        Sleep(200)
        StadiumWallTick()                      ; Stadium: a fallen wall seen at once
    }
    if cardSelectorOpened()
        cardSelector()
    CheckUpgradeMahoraga()
}

; No priority order: upgrade every unit a bit, in turn, until all are maxed
; (successfulCoordinates keeps them all: before, the maxed ones were taken out of it
; and nothing else knew they were still on the map)
UpgradeUnitsRoundRobin() {
    AddToLog("Beginning unit upgrades.")
    ChrolloTurn()                                  ; first: no yen lost on the unit he eats
    left := successfulCoordinates.Clone(), i := 1
    while left.Length {
        if (i > left.Length)
            i := 1
        coord := left[i]
        CheckScheduledTasks()
        UnitEvents()
        if (IsMaxed(coord) || !PlacedUnitAt(coord.x, coord.y)) {
            left.RemoveAt(i)
            continue
        }
        if (coord.HasOwnProp("hiddenNext") && A_TickCount < coord.hiddenNext) {
            if (left.Length = 1)                   ; only this one left, and it can't be opened
                GriffinTurn()
            Sleep(100)
            i++
        } else {
            switch UpgradeInTurn(coord) {
                case "done":
                    AddToLog("Max upgrade reached for: X" coord.x " Y" coord.y)
                    maxedCoordinates.Push(coord)
                    left.RemoveAt(i)
                case "gone":                       ; Megumi, not placed again
                    GiveUpUnit(coord)
                    left.RemoveAt(i)
                case "hidden":                     ; it can't be opened: not at each of its turns
                    coord.hiddenNext := A_TickCount + HIDDEN_TURN_WAIT
                    i++
                default:
                    i++
            }
        }
        if cardSelectorOpened()
            cardSelector()
        EndMatchIfOver()
        Reconnect()
    }
    WaitForMatchEnd()
}

; A unit's turn when several are upgraded a few levels each: "done" (max level, or
; its Max Upg), "more", "hidden" (it can't be opened) or "gone" (Megumi left the map
; and could not be placed again)
UpgradeInTurn(coord) {
    s := SlotSettings(coord.slot), option := UnitOption(coord)
    isCapped := UpgradeUnit(coord.x, coord.y, UPGRADES_PER_VISIT, s.levelCap)
    CastMeguminIfReady(coord, option)
    CheckUpgradeMahoraga()
    used := UseAbilityIfOff(option, coord)
    if (option = "Megumi" && (used || (!isAccessible && !defenseInFront)))
        return ReplaceMegumi(coord, used) ? "more" : "gone"
    if !isAccessible
        return "hidden"
    return (isCapped || IsMaxUpgrade()) ? "done" : "more"
}

; "Upgrade Equally": upgrades the units of one slot a few levels each, in turn
MaxingSlot(group) {
    i := 1
    while (group.Length >= 1) {
        if (i > group.Length)
            i := 1
        coord := group[i]
        CheckScheduledTasks()
        UnitEvents()

        if (IsMaxed(coord) || !PlacedUnitAt(coord.x, coord.y)) {     ; (or merged into another one, Fusion.ahk)
            AddToLog("Unit already maxed at: X" coord.x " Y" coord.y ". Skipping upgrade.")
            group.RemoveAt(i)
            ClickPoint(PT_NEXT)
            ClickPoint(PT_PARK_MOUSE)
            continue
        }

        switch UpgradeInTurn(coord) {
            case "done":
                AddToLog("Max upgrade reached for: X" coord.x " Y" coord.y ". Moving onto next unit")
                maxedCoordinates.Push(coord)
                group.RemoveAt(i)
            case "hidden", "gone":
                GiveUpUnit(coord)
                group.RemoveAt(i)
            default:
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

global unitInHand := 0        ; the unit MaxingUnit() is on (0: none)

; The unit placed at this spot (successfulCoordinates), 0 when none
PlacedUnitAt(x, y) {
    for unit in successfulCoordinates
        if (unit.x = x && unit.y = y)
            return unit
    return 0
}

; Option of a placed unit: its slot's, but the unit made by a fusion is a normal one, and a
; Buffer for Griffin is only food
UnitOption(unit) => unit.HasOwnProp("fused") ? "Other" : unit.HasOwnProp("food") ? "Food" : SlotSettings(unit.slot).option

; PanelWrongUnit() for a placed unit: the one made by a fusion has not its slot's name
WrongUnitOpened(unit, strict := false) => !unit.HasOwnProp("fused") && PanelWrongUnit(unit.slot, strict)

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

; The "Upgrade" button of the open panel: 1 bright green or yellow (enough money), 0 dark
; green or dark yellow (not enough), -1 not read
UpgradeAffordable() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, bright := 0, dark := 0
    Critical("On")
    ft.ScreenShot(156 + sx, 373 + sy, 264 + sx, 377 + sy)
    for pt in PT_UPGRADE_BUTTON {
        c := ft.GetColor(pt[1] + sx, pt[2] + sy, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF
        bright += gr >= 0xB0 && b <= 0x40 && (r <= 0x70 || r >= 0xE0)                        ; yellow: the next level brings an ability (29/12/2026)
        dark += gr >= 0x30 && gr <= 0x65 && b <= 0x20 && (r <= 0x30 || (r >= 0x40 && r <= 0x68 && gr < r))
    }
    Critical("Off")
    return bright = 2 ? 1 : dark = 2 ? 0 : -1
}

; The price on that button ("Upgrade: 2600¥"), -1 when it can't be read (a text over it).
; White on green (orange when the level brings an ability), grey when it is dark: the text is what
; has blue. It can also be green on the bright button, for minutes (28/12/2026, roblox2: 67 s
; without upgrading with 70,000 yen): no blue then, its red is the lower one. The game shrinks it to the
; button's width: the size of the digits is known from the word before them (4 digits: 53 px
; from its "U" to its ":", 5 digits: 50). dx, dy, shot: tests only
global COST_ZONE := [155, 372, 108, 20]            ; client: x, y, columns, rows
UpgradeCost(dx := 0, dy := 0, shot := true) {
    z := COST_ZONE, ink := [], most := 0, i := 0
    colors := GridColors(z[1], z[2], z[3], z[4], 1, dx, dy, shot)
    for c in colors                                ; (the last columns: the edge of the "R" key, up to 79)
        if Mod(A_Index - 1, z[3]) < z[3] - 5
            most := Max(most, c & 0xFF)
    green := most < 50
    loop z[4] {
        row := []
        loop z[3]
            c := colors[++i], row.Push(Max(0, Min(1, ((green ? GreenInk(c) : (c & 0xFF) / most) - 0.15) / 0.75)))
        ink.Push(row)
    }
    signs := [], sign := 0                         ; columns with ink side by side
    loop z[3] {
        x := A_Index, m := 0
        loop 12
            m := Max(m, ink[2 + A_Index][x])
        if (m < 0.45)
            sign := 0
        else if !sign
            signs.Push(sign := [x, x])
        else
            sign[2] := x
    }
    gap := 0, at := 0                              ; the price: after the widest gap in the middle
    for s in signs
        if (A_Index > 1 && s[1] >= 56 && s[1] <= 76 && s[1] - signs[A_Index - 1][2] > gap)
            gap := s[1] - signs[A_Index - 1][2], at := A_Index
    if !at
        return -1
    word := signs[at - 1][2] - signs[1][1] + 1
    if (word < 44 || word > 62)
        return -1
    wide := word / 53 * (word > 51 ? 0.64 : 0.655), high := word / 53 * (word > 51 ? 0.68 : 0.58)
    text := ReadDigits(ink, signs[at][1] - 1.5, signs[signs.Length][2] - 11.3 * wide, 9 - 7 * high, wide, high)      ; (then the "¥")
    return StrLen(text) >= 3 ? Integer(text) : -1
}

; The green text (9,246,4) in its black outline, on the green of the button (62,237,3 to 49,161,25)
GreenInk(c) => ((c >> 8) & 0xFF) / 246 * Max(0, Min(1, (46 - ((c >> 16) & 0xFF)) / 30))

; Heaven's Stadium: R only when the price of a wall is still there after the upgrade (user
; 24/12/2026, WallYenKept). The price is read on the button, the yen under it, twice: they may
; still be going down. last: what was read before the R just pressed, 0 = none pressed in this
; visit: the panel must have changed since. True = R may be pressed.
global KEEP_READ_WAIT   := 900      ; ms at most to read them (the button's text is green for a moment after an upgrade)
global KEEP_YEN_LAG     := 300      ; ms after the new level: the yen are right, even when they did not go down
global KEEP_BLIND_TIME  := 10000    ; a unit whose price or yen can't be read (a text over them) for this long (ms)...
global KEEP_BLIND_TIMES := 4        ; ...and this many times in a row: R as before
global KEEP_HOLD_MAX    := 300000   ; a unit held back for this long (ms) with enough yen for its upgrade alone: bought anyway, never stuck
global KEEP_FAR         := 10       ; yen left for this many times the price: the next levels of the visit without reading again (26/12/2026: "so slow upgrading")
global KEEP_BLIND_NEXT  := 60000    ; ms: the units visited after that one do not wait again (each Buffer did, one after the other)
global keepBlindUntil   := 0
global keepBlindShots   := 0        ; this match
global upgradeWhy       := ""       ; why the last MayUpgrade() said no (NoteUpgradeWait)
MayUpgrade(unit, &last) {
    global wallKeepTold, keepBlindShots, keepBlindUntil, upgradeWhy := ""
    static nobody := {}
    if (!isAccessible || !(keep := WallYenKept()))
        return true
    if (last && last.free > 0) {
        ; only the new level is waited for: maxed, the visit ends
        WaitUntil(() => MaxSeen() || ReadUnitLevel() > last.level, KEEP_YEN_LAG, 20)
        if MaxSeen()
            return false
        last.level := Max(last.level, ReadUnitLevel()), last.free--
        return true
    }
    who := unit || nobody, start := A_TickCount, changed := last ? 0 : start
    if !who.HasOwnProp("keepBlind")
        who.keepBlind := 0, who.keepBlindAt := 0, who.heldAt := 0
    known := start < keepBlindUntil
    blind := known || (who.keepBlind >= KEEP_BLIND_TIMES && start - who.keepBlindAt >= KEEP_BLIND_TIME)
    loop {
        if ((cost := UpgradeCost()) < 0 && MaxSeen())
            return false
        level := ReadUnitLevel()
        if (!changed && cost >= 0 && (cost != last.cost || (level >= 0 && level != last.level)))
            changed := A_TickCount
        if (cost >= 0 && changed) {
            yen := YenSeen()
            Sleep(40)
            again := yen < 0 ? -1 : YenSeen()
            if (again >= yen && again >= 0 && (again >= cost || UpgradeAffordable() != 1)      ; (bright with less than the price: misread)
                && (!last || again < last.yen || A_TickCount - changed >= KEEP_YEN_LAG)) {
                last := { cost: cost, level: level, yen: again, free: again - keep >= KEEP_FAR * cost ? UPGRADES_PER_VISIT - 1 : 0 }, who.keepBlind := 0
                who.heldAt := again < cost || again - cost >= keep ? 0 : who.heldAt || A_TickCount
                if (who.heldAt && A_TickCount - who.heldAt >= KEEP_HOLD_MAX) {
                    WallLog("upgrade held back for " KEEP_HOLD_MAX // 60000 " min: bought without keeping the price of a wall")
                    who.heldAt := 0
                    return true
                }
                if (again - cost >= keep)
                    return true
                if (wallKeepTold != keep)
                    wallKeepTold := keep, WallLog("upgrades wait: " again " yen, the next one costs " cost ", " keep " kept for a wall")
                upgradeWhy := again " yen, the next level costs " cost (again >= cost ? " and " keep " are kept for a wall" : "")
                return false
            }
        }
        if (blind || A_TickCount - start >= KEEP_READ_WAIT)
            break
        Sleep(40)
    }
    upgradeWhy := cost < 0 ? "its price can't be read" : !changed ? "R pressed, no new level yet" : "the yen can't be read"
    if (cost >= 0 && !changed)              ; nothing new since the last R: the next visit will tell
        return false
    if !who.keepBlind
        who.keepBlindAt := start
    who.keepBlind++
    if (blind || (who.keepBlind >= KEEP_BLIND_TIMES && start - who.keepBlindAt >= KEEP_BLIND_TIME)) {
        if !known
            keepBlindUntil := A_TickCount + KEEP_BLIND_NEXT
        if (!known && ++keepBlindShots <= 5) {
            WallLog("the yen or the price of the upgrade can't be read for " Round((A_TickCount - who.keepBlindAt) / 1000) " s: upgraded without keeping the price of a wall (the other units too, for " KEEP_BLIND_NEXT // 1000 " s)")
            SaveDebugCapture("StadiumUpgradeBlind", , STADIUM_WALL_CAPTURES)
        }
        return true
    }
    return false
}

; The same level for UPGRADE_NOTE_AFTER ms: the log says why, once a minute (user 29/12/2026: "je
; sais pas pourquoi il y a rien dans les logs", 85 s without a line). At the end of a visit, its panel open.
global UPGRADE_NOTE_AFTER := 15000     ; ms
global UPGRADE_NOTE_EVERY := 60000     ; ms
NoteUpgradeWait(unit) {
    if (!unit || !isAccessible || !UpgradeTabOpened() || MaxSeen())
        return
    level := ReadUnitLevel(), now := A_TickCount
    ; another level, or not visited for a while (the units before it, its neighbours in turn)
    if (!unit.HasOwnProp("noteAt") || (level >= 0 && level != unit.noteLevel) || now - unit.noteSeen > UPGRADE_NOTE_AFTER) {
        unit.noteLevel := level, unit.noteAt := unit.noteSeen := now, unit.noteNext := now + UPGRADE_NOTE_AFTER
        return
    }
    unit.noteSeen := now
    if (now < unit.noteNext)
        return
    unit.noteNext := now + UPGRADE_NOTE_EVERY
    why := upgradeWhy != "" ? upgradeWhy : (paid := UpgradeAffordable()) = 0 ? "not enough yen" : paid = 1 ? "enough yen, but R changes nothing" : "the Upgrade button can't be read"
    AddToLog("Upgrade waiting: slot " unit.slot " at X" unit.x " Y" unit.y (level >= 0 ? ", level " level : "") ", for " Round((now - unit.noteAt) / 1000) " s: " why)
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
    if MaxSeen(true) {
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
        else if MaxSeen(true)   ; maxed: nothing left to turn off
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
    if WaitUntil(() => ReadUnitLevel() > level || MaxSeen(true), AUTO_T_LAG, 30)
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
UpgradeToCap(level, nbUpgrade, levelCap, unit := 0) {
    wanted := Min(levelCap, level + nbUpgrade), last := 0
    if (level < wanted && UpgradeAffordable() = 0)     ; no money: no red text for nothing
        return false
    loop wanted - level {
        if !MayUpgrade(unit, &last)                    ; Stadium: the price of a wall stays aside
            return false
        SendGameKey("r")
        KeyWait("r")
        Sleep(UPGRADE_R_GAP)
    }
    if (level < wanted)                                ; the panel catches up: the next visit reads the right level
        WaitUntil(() => ReadUnitLevel() >= wanted, UPGRADE_R_WAIT, 30)
    return ReadUnitLevel() >= levelCap
}

; Neither a level nor an Upgrade button in what opens on this unit, this many visits in a
; row (Stadium / other maps): nothing to upgrade there (a panel not known yet, or a unit at
; its max with both of its "max" hidden: the macro stayed on it until the end)
global UPGRADE_BLIND_MAX       := 8
global UPGRADE_BLIND_MAX_OTHER := 15

NothingToUpgrade(unit) {
    if (ReadUnitLevel() >= 0 || UpgradeAffordable() >= 0) {
        unit.blind := 0
        return false
    }
    most := InStadiumMatch() ? UPGRADE_BLIND_MAX : UPGRADE_BLIND_MAX_OTHER
    unit.blind := (unit.HasOwnProp("blind") ? unit.blind : 0) + 1
    if (unit.blind = most) {
        AddToLog("Upgrade: no level and no Upgrade button in the panel at X" unit.x " Y" unit.y ", " most " times in a row: next unit")
        SaveDebugCapture(InStadiumMatch() ? "StadiumNothingToUpgrade" : "NothingToUpgrade", , STADIUM_WALL_CAPTURES)
    }
    return unit.blind >= most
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
    unit := PlacedUnitAt(x, y), points := unit ? BufferClickPoints(unit) : [[x, y + UNIT_CLICK_DY]], at := 1, failed := [], misses := 0
    loop 6 {
        ; Stadium walls followed: the panel is closed before the scheduled
        ; tasks, not just after (they don't look at the walls while a unit
        ; panel is open: 17/12, 121 looks put off, Misty's panel open)
        if ((WallsWatched() || wallLater.Length || wallToBuy.Length || DefenseLookDue()) && UpgradeTabOpened())
            ClickPoint(PT_CLOSE_UPGRADE)
        CheckScheduledTasks()
        if cardSelectorOpened()
            cardSelector()
        CloseProfileIfOpen(R_CLOSE_PROFILE)
        CheckUpgradeMahoraga()
        CloseOpenPanel()
        if (A_Index = 1)
            LookAtWallPrice()                ; Stadium: the unit panel is over the wall card

        ClickUnit(points[at][1], points[at][2], 0, at > 1 ? UNIT_HOVER_RETRY : 0, at - 1)   ; no other unit hovered on the way
        ; ClickUnit does not pause after the click: wait for the panel (was 100 ms
        ; fixed), longer after a miss (the game lags?). Nothing opened: the end screen
        ; may be up, no unit can be clicked then (user 20/12/2026: all the tries made
        ; for nothing, "inaccessible")
        if !WaitUntil(UpgradeTabOpened, 200 + Min(misses, 2) * 300, 25)
            EndMatchIfOver()
        other := ""
        if DefensePanelOpen()
            other := "a defense (decoy, wall...)", defenseInFront := true
        else if (unit && (A_Index < 6 || defenseInFront || misses) && UpgradeTabOpened()) {
            if WrongUnitOpened(unit)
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
            if (A_Index = 5 && !defenseInFront && !misses)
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
        ; nothing opened: a lag, or something over this point. Twice there, then once on
        ; other points of the unit (before 23/12/2026: 6 times the same point)
        if (++misses >= 2 && unit && at < points.Length)
            failed.Push(points[at]), NextUnitPoint(points, ++at, failed, unit)
    }
    nothing := isAccessible && unit && NothingToUpgrade(unit)
    if isAccessible {
        defenseInFront := false, isAccessible := !nothing
        if (unit && unit.HasOwnProp("still"))        ; ReplaceMegumi: he opens again
            unit.DeleteProp("still")
    }
    if (defenseInFront || nothing) {
        CloseOpenPanel()                     ; no R there
        return false
    }

    if (AUTO_T_UPGRADE && autoTMisses < AUTO_T_MISS_MAX && nbUpgrade > 1 && !levelCap) {
        if !isAccessible
            return false
        ; one unit at a time (priority): all the money; else nbUpgrade levels at most, then the next unit
        UpgradeByAuto(unit, (AppConfig.PriorityUpgrade && !AppConfig.UpgradeEqually) ? 99 : nbUpgrade)
        if WallsWatched()
            StadiumWallTick(true)
        return false
    }

    if (isAccessible && levelCap > 0 && (level := ReadUnitLevel()) >= 0) {
        capped := UpgradeToCap(level, nbUpgrade, levelCap, unit)
        if !capped
            NoteUpgradeWait(unit)
        if (!capped && WallsWatched())
            StadiumWallTick(true)
        return capped
    }

    last := 0, noted := false
    loop nbUpgrade {
        Sleep(50)
        if (levelCap > 0 && LevelSeen(levelCap))
            return true
        if !MayUpgrade(unit, &last) {        ; Stadium: the price of a wall stays aside
            NoteUpgradeWait(unit), noted := true
            if (WallsWatched() && StadiumWallTick(true))
                return false
            break
        }
        SendGameKey("r")
        KeyWait("r")
        Sleep(50)
        if (levelCap > 0 && LevelSeen(levelCap - 1))
            return false
        ; Stadium: "A wall has fallen!" and the walls looked at after each R,
        ; not once per cycle (user 19/12/2026). A wall placed closes the
        ; panel: the next visit opens it again.
        if (isAccessible && WallsWatched() && StadiumWallTick(true))
            return false
    }
    if !noted
        NoteUpgradeWait(unit)
    Sleep(100 + UPGRADE_CYCLE_WAIT)   ; end of the cycle, before the "max upgrade" check and the next cycle
    return false
}

; Upgrades one unit (coord = {x, y, slot}) until it is maxed (or capped / not
; accessible: isAccessible is then false).
MaxingUnit(coord, option := "", levelCap := 0) {
    global unitInHand
    before := unitInHand, unitInHand := coord
    try {
        ; (the panel of another unit may still be open: at least one visit)
        while (A_Index = 1 || !IsMaxUpgrade()) {
            CheckScheduledTasks()
            UnitEvents()
            isCapped := UpgradeUnit(coord.x, coord.y, UPGRADES_PER_VISIT, levelCap)
            CastMeguminIfReady(coord, option)
            used := UseAbilityIfOff(option, coord)
            ; Megumi summoned Mahoraga: by our click, or by the game's auto ability
            ; (then the button is already ON and only "Megumi is gone" tells it)
            if (option = "Megumi" && (used || (!isAccessible && !defenseInFront))) {
                if !ReplaceMegumi(coord, used)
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
    } finally
        unitInHand := before
    ParkMouse()
}

; Upgrade until the ability switch appears ("Off"), then turn it on when
; "activate" (Rukia.ahk turns it on later itself). True when "Off" was seen.
UpgradeUnitToAbility(x, y, activate := true) {
    unlocked := false
    while (!IsMaxUpgrade() && !AbilityOffSeen()) {
        CheckScheduledTasks()
        UpgradeUnit(x, y, 1)
        if (!isAccessible || IsMaxUpgrade())
            break
        if AbilityOffSeen() {
            ; 13/12/2026: was clicked even when !activate: the Rukias were turned
            ; ON at once, then "Off" was no longer seen ("ability switch not seen")
            unlocked := true
            break
        }
        if cardSelectorOpened()
            cardSelector()
        EndMatchIfOver()
        Sleep(100)
        Reconnect()
    }
    ; (clicked once: a second look just after the click could still see "Off"
    ; and turn it OFF again)
    if (unlocked := unlocked || AbilityOffSeen()) && activate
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
    return MaxSeen()
}

; ==============================================================================
; Enel: Sky Ark every 3 minutes, until the end of the match
; ==============================================================================
; The first one is used when he is placed (SetupPlacedUnit), then 3 minutes after the last
; one: between two placements, two units to upgrade, and once all are maxed (UnitEvents).
; Before 23/12/2026: only in the minutes of the clock that are a multiple of 3, not without
; priority order nor once all the units were maxed: 1 to 3 times in a match of 20 minutes.
; Enel's auto switch is never clicked (Storm Ark "already in the game" over and over).
enableSkyArk() {
    static busy := false
    if (busy || !enel.hasEnel || A_TickCount < enel.next || TimeStopped())
        return
    if UnitClickDueWithin(A_TickCount - enel.next > SKY_ARK_LATE ? SKY_ARK_ROOM_MIN : SKY_ARK_ROOM)
        return
    busy := true
    try {
        PlacementChecks()                        ; cards, end of the match
        if OpenEnelPanel() {
            ClickWait(SkyArkPt()[1], SkyArkPt()[2], 200)
            enel.next := A_TickCount + SKY_ARK_EVERY, enel.fails := 0
            AddToLog("Enel: Sky Ark used")
            if !enel.shot                        ; one picture per match: his button just after the click
                enel.shot := true, SaveDebugCapture("SkyArk", , true)
            ClickPoint(PT_CLOSE_UPGRADE)
            Sleep(1500)                          ; the text of the Sky Ark fades
        } else
            enel.next := A_TickCount + SKY_ARK_RETRY[Min(++enel.fails, SKY_ARK_RETRY.Length)]
    } finally
        busy := false
}

; Opens Enel's panel. False when it can't be: a defense or another unit in front of him,
; cards... (then closed). His name:
; - it is waited for (ENEL_PANEL_WAIT), the panel may still be opening;
; - the remembered one can be another unit's (a click of his slot that opened a neighbour): a
;   panel that opens on his own spot but never matches (ENEL_RETAKE_AFTER times in a row) is
;   his, its name is taken again (user 13/12/2026: "it says there is no Enel panel").
OpenEnelPanel() {
    unit := enel.unit
    if !OpenUnitPanel(unit, "", &why) {
        if !enel.fails
            AddToLog("Sky Ark: Enel can't be opened (" why "), tried again later")
        return false
    }
    if !IsObject(enel.panel)
        CaptureEnelPanel()
    if (!IsObject(enel.panel) || WaitUntil(EnelPanelOpen, ENEL_PANEL_WAIT, 100)) {
        enel.misses := 0
        return true
    }
    if (++enel.misses < ENEL_RETAKE_AFTER || unit.clickX != unit.x || unit.clickY != unit.y + UNIT_CLICK_DY) {
        AddToLog("Sky Ark: the panel on Enel's spot is not the remembered Enel name, trying again")
        unit.DeleteProp("clickX")                ; from his own spot
        CloseOpenPanel()
        return false
    }
    AddToLog("Sky Ark: Enel's name did not match " enel.misses " times on its own spot, taken again")
    enel.misses := 0, enel.panel := ""
    CaptureEnelPanel()
    return true
}

