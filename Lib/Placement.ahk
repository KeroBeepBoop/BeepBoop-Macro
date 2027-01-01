; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Placement.ahk - Spiral Lotus placement (v1.7 logic)
; ==============================================================================
; Spiral from the center, candidate spots around every placed unit, waits for
; money, infinite placement backtracking. "Hill" units: see Hill.ahk, Vego and
; Carrot: Fusion.ahk.
; ==============================================================================

#Requires AutoHotkey v2.0

global successfulCoordinates := []   ; {x, y, slot} of every placed unit
global maxedCoordinates := []        ; units that are done upgrading
global CoordToTest := []             ; Spiral Lotus: candidates to try next (LIFO)
global TestedCoord := []             ; Spiral Lotus: already tried / forbidden
global RefusedCoord := []            ; Spiral Lotus: refused by the game (SpotDoubt)

global SPIRAL_START_STEP := 30
global SPIRAL_STEP_GROWTH := 15
global SPIRAL_JITTER := 15
global SPIRAL_DIRECTIONS := [[1, 0], [0, 1], [-1, 0], [0, -1]]

; Heaven's Stadium: the camera is farther (user 17/12/2026: "the gaps are much
; bigger there"). Bulby's yellow square: ~145 x 117 px on Magic Hills
; (12/12 16:38), ~72 x 60 px in the Stadium (14/12 15:22 / 15:35): half the
; size. The gaps between units (Lotus candidates, spiral, Farm / Fat radius)
; are halved there; a bit more than half since 17/12 (user: "augmente un peu
; l'espacement pour le stadium"): 0.5 -> 0.6.
global STADIUM_UNIT_SCALE := 0.6
UnitGap() => InStadiumMatch() ? STADIUM_UNIT_SCALE : 1

; Placement bounds (client coords). A point outside goes back to the center.
global LOTUS_BOUNDS  := { minX: 120, minY: 120, maxX: 680, maxY: 480 }

; Game UI rectangles where we must never click to place a unit. CLIENT coords,
; measured on captures (before 22/12/2026 they were screen coords, 35 / 46 px off).
global GAME_UI_RECTS := [
    { x: 0,   y: 0,   width: 800, height: 56 },     ; Roblox and game buttons, life bar
    { x: 685, y: 56,  width: 115, height: 75 },     ; party
    { x: 750, y: 278, width: 50,  height: 45 },     ; "F" arrow
    { x: 640, y: 438, width: 160, height: 162 },    ; minimap
    { x: 0,   y: 505, width: 800, height: 95 }      ; units bar, settings, charm
]
; Dungeon: the small map, treasures and curses, "View Dungeon" (31/12/2026)
global DUNGEON_PANEL_RECT := { x: 0, y: 175, width: 190, height: 315 }
; Heaven's Stadium: more buttons (and OnMatchButton, StadiumWalls.ahk)
global STADIUM_UI_ZONES := [[0, 0, 215, 166], [0, 166, 172, 560]]   ; HP panel; Units, Stadium Shop, Defenses, Charms
; Vote Yes / No, then Return to lobby / Replay / Find Match at the end
global END_BUTTONS_RECT := { x: 135, y: 95, width: 530, height: 48 }

; Spiral Lotus candidates around a placed unit ([dy, dx])
global LOTUS_NEAR_OFFSETS := [
    [23, 0], [0, 23], [23, 23], [-23, -23], [-23, 23], [-23, 0], [0, -23], [23, -23],
    [46, 0], [0, 46], [46, 46], [-46, -46], [-46, 46], [-46, 0], [0, -46], [46, -46]
]
global BIG_UNIT_RADIUS := 46   ; px: no unit this close (x and y) to a Farm / Fat unit
global LOTUS_FAR_OFFSETS_BIG := [[69, 0], [0, 69], [69, 69], [-69, -69], [-69, 69], [-69, 0], [0, -69], [69, -69]]
global LOTUS_FAR_OFFSETS := [[69, 0], [-69, 0], [0, 69], [0, -69]]
; Not in the Stadium: closer spots tried first beside a Farm / Fat unit (refused = one click each)
global LOTUS_BIG_CLOSE_OFFSETS := [[52, 0], [0, 52], [0, -52], [-52, 0]]

; Pictures of each name: the Stadium's list first (smaller letters: the old
; pictures missed "Strongest" there), then the list of the other maps
global PRIORITY_PATTERNS := Map(
    "First", [FirstPriority], "Flying", [FlyingPriority], "Strongest", [StrongestPrioritySmall, StrongestPriority],
    "Closest", [ClosestPrioritySmall, ClosestPriority], "Last", [LastPriority], "Farthest", [FarthestPriority],
    "Weakest", [WeakestPrioritySmall, WeakestPriority], "Shields", [ShieldsPrioritySmall], "Spitters", [SpittersPrioritySmall],
    "Bombers", [BombersPrioritySmall], "Wall Breakers", [WallBreakersPrioritySmall]
)
; Client: their places in the Stadium's list, clicked when no picture is found
global PRIORITY_POINTS := Map(
    "Strongest", [45, 369], "Closest", [45, 349], "Weakest", [45, 330], "Shields", [45, 311],
    "Spitters", [45, 292], "Bombers", [45, 273], "Wall Breakers", [45, 254]
)
global PT_PRIORITY_TAB := [45, 390]
global R_PRIORITY_LIST := [45, 285, 125, 450]   ; screen: from "Wall Breakers" (client y 254) down to the button
global PT_SKY_ARK      := [320, 315]
global PT_ABILITY      := [315, 270]   ; client: the Off/On switch of the unit panel (290-350, 257-282)
global R_ABILITY_OFF   := [355, 305, 375, 325]   ; screen: the "Off" text of that switch (client 320-340, 259-279)
; Heaven's Stadium (user, 13/12/2026, capture 14:56): a "Move" button was
; added under the ability button of the unit panel, the switch and the ability
; button moved up 30 px (switch 290-350, 225-252; ability button 292-347,
; 258-312). The other modes were not changed (user). Always use AbilityPt(),
; SkyArkPt() and AbilityOffRegion(), never the 3 globals above directly.
global STADIUM_ABILITY_DY := -30
global R_PANEL_NAME    := [47, 275, 175, 294]    ; screen: unit name at the top of the unit panel (client 12-140, 229-248)
; Enel's name is compared in grey levels (as the level digits, ReadUnitLevel):
; the game draws the name a fraction of a pixel left / right / up / down from
; one opening to the next, and a black and white picture (the old "*150"
; FindText picture, tolerance 0.08) then no longer matched at all, even at 0.30
; (test 13/12/2026 on the 15:31 capture moved by half a pixel).
global ENEL_NAME_MIN_CORR := 0.80   ; same name: grey correlation at least this (1 = same picture)
global ENEL_NAME_SHIFT_X  := 2      ; whole pixels the name may move, left / right...
global ENEL_NAME_SHIFT_Y  := 1      ; ...and up / down
global ENEL_NAME_CONTRAST := 60     ; darkest to brightest grey below this: no name there

; ==============================================================================
; Settings of a unit slot (from the UI)
; ==============================================================================
SlotSettings(slot) {
    u := TeamUnits()[slot]                       ; the Units tab, or what the macro equipped for the dungeon (DungeonTeam.ahk)
    return {
        enabled: u["Enabled"] && !IsBannedSlot(slot),
        count: Integer(u["Count"]),
        option: u["Option"],
        target: u["Target"],
        levelCap: IsInteger(u["MaxUpgrade"]) ? Integer(u["MaxUpgrade"]) : 0   ; 0 = no cap
    }
}

; First enabled slot with this option, 0 when there is none
SlotWithOption(option) {
    for slot, u in TeamUnits()
        if (u["Enabled"] && u["Option"] = option && !IsBannedSlot(slot))
            return slot
    return 0
}

; Farm & Fat units take more space: wider candidate grid in Spiral Lotus
IsBigUnit(option) {
    return (option = "Farm" || option = "Fat")
}

; No unit (Farm / Fat included) within BIG_UNIT_RADIUS (46 px included, x and
; y: a square) of a Farm / Fat unit. A Farm / Fat may be placed close to the
; other units. Checked on every spot (Lotus candidates, spiral, hills, Megumi
; replacement). Before, only 16 points of the grid around a big unit were
; blocked: the 8 others at 46 px ([23, 46], [46, 23]...) and every spiral spot
; (random) could still land next to it.
TooCloseToBigUnit(x, y) {
    r := Round(BIG_UNIT_RADIUS * UnitGap())
    for unit in successfulCoordinates {
        if (Abs(x - unit.x) <= r && Abs(y - unit.y) <= r
            && IsBigUnit(SlotSettings(unit.slot).option))
            return true
    }
    return false
}

; ==============================================================================
; Placing one unit
; ==============================================================================
PlaceUnit(x, y, slot, target := "First") {
    if IsOnGameUI(x, y) {             ; last check before the click, whatever chose the spot
        AddToLog("Spot " x "," y " is under a game button: not clicked")
        return false
    }
    option := TeamUnits()[slot]["Option"]
    if (IsTimedOption(option) && (!panelNames.Has(slot) || option = "Enel"))
        WaitClearPicture()            ; its name is read just after: not during a time stop (TimeStop.ahk)
    CloseDefensePanel()               ; left open by the try before: it would be read as the answer of this one
    redBefore := RedTextVisible()     ; red text of an older try (see IsPlacementSuccessful)
    SendInput(String(slot))
    PictureWait(50)
    BetterClick(x, y)
    Sleep(50)
    SendGameKey("q")
    Sleep(50)
    SendGameKey("q")

    placed := IsPlacementSuccessful(redBefore)
    ; A defense stands there and the click opened it: no unit placed (22/12/2026:
    ; a decoy 3 px from the spot counted as the unit, its name was the slot's)
    if DefensePanelOpen() {
        AddToLog("Clicked on a defense (decoy, wall...) instead of placing slot " slot ": spot skipped")
        ClickPoint(PT_CLOSE_UPGRADE)
        return false
    }
    if !placed
        return false

    if PlacedOnOtherUnit(slot) {
        ClickPoint(PT_CLOSE_UPGRADE)
        return false
    }

    if (option = "Enel") {
        if !IsObject(enel.panel)
            CaptureEnelPanel()
    } else if EnelPanelOpen() {
        ; The spot was Enel's: the click selected Enel instead of placing the
        ; unit. Before, this counted as a placement and the Auto Ability click
        ; turned Enel's auto ability ON (Storm Ark "already in the game" spam).
        AddToLog("Clicked on Enel instead of placing the unit: spot skipped")
        ClickPoint(PT_CLOSE_UPGRADE)
        return false
    }
    AddToLog("placed unit successfully")
    LearnPanelName(slot)

    SetupPlacedUnit(option, target)
    return true
}

; The panel of a unit just placed (or found again by backtracking) is open:
; target priority, Sky Ark for the 1st Enel of the match / the unit's ability,
; then the panel is closed.
SetupPlacedUnit(option, target) {
    Sleep(50)
    if (target != "First" && PRIORITY_PATTERNS.Has(target))
        SetTargetPriority(target)
    if (option = "Enel") {
        ; Sky Ark only for the 1st Enel of the match (enel.hasEnel is set by
        ; OnUnitPlaced just after): the other Enels never get their ability
        ; clicked (enableSkyArk() also only uses the 1st one).
        if !enel.hasEnel
            ClickWait(SkyArkPt()[1], SkyArkPt()[2], 200)    ; no need to wait for the sky ark text here (was 1500 ms, 12/12/2026)
        else
            AddToLog("Enel placed: not the first one, ability not used")
    } else {
        UseAbilityIfOff(option)
    }
    ClickPoint(PT_CLOSE_UPGRADE)
}

; Opens the target list of the unit panel and picks this name
SetTargetPriority(target) {
    ClickWait(PT_PRIORITY_TAB[1], PT_PRIORITY_TAB[2], 200)
    loop 3 {
        for pattern in PRIORITY_PATTERNS[target] {
            if Seen(pattern, R_PRIORITY_LIST, &px, &py, true) {
                ClickFound(px, py)
                AddToLog("Target priority set: " target)
                return true
            }
        }
        Sleep(100)                               ; the list may still be opening
    }
    if (PlaysStadium() && PRIORITY_POINTS.Has(target)) {
        ClickPoint(PRIORITY_POINTS[target])
        AddToLog("Target priority: " target " clicked at its place in the list (picture not found)")
        return true
    }
    pattern := PRIORITY_PATTERNS[target][PRIORITY_PATTERNS[target].Length]
    if Seen(pattern, R_PRIORITY_LIST, &px, &py) {     ; higher tolerances, as before
        ClickFound(px, py)
        AddToLog("Target priority set: " target)
        return true
    }
    AddToLog("Target priority " target " not in this list: the unit stays on First")
    return false
}

; redBefore: red text was already there before the click. Red text that
; appears after the click ("Cannot place unit here!") ends the wait at once
; (~150 ms saved on each bad spot). Not when it was already there: an old
; message still on screen would make a good placement look failed.
IsPlacementSuccessful(redBefore := true) {
    loop 2 {
        PictureWait(100)
        if UpgradeTabOpened()
            return true
        if NotEnoughMoneyVisible()
            return false
        if (!redBefore && RedTextVisible())
            return false
    }
    return false
}

; Red text on the right: this unit reached its placement limit. Seen twice in
; a row; a picture of it is kept. Not just after a defense was placed: the game's
; answers to it are as wide and at the same place (24/12/2026 00:25, on its picture: "You've
; placed all 3 Crusader Decoys this match!", slot 6 given up with 0 of 1 units; 2 more on
; 23/12/2026 came 2 and 3 s after a cannon and walls. The 11 others of 22-23/12/2026, on a
; Buffer slot most of the time, are not explained: no picture of them)
global DEFENSE_TEXT_TIME := 4500       ; ms after a defense's key or click
CheckInfinitePlacement() {
    global limitShots
    if (A_TickCount - defenseKeyAt < DEFENSE_TEXT_TIME)
        return false
    if !(PlacementLimitText() && (Sleep(60), PlacementLimitText()))
        return false
    if (limitShots < 4 && (path := SaveDebugCapture("PlacementLimit", , true)))
        limitShots++, AddToLog("   capture: " path)
    return true
}
PlacementLimitText() => PixelSeen(COLOR_RED_TEXT, 600, 420, 620, 470) || RedTextInVeil(600, 420, 620, 470, 30)
global limitShots := 0

; One message on Discord per slot and match
PlacementLimitAlert(slot, placed, count) {
    text := "Slot " slot ": the game says its placement limit is reached, with " placed " of " count " units placed. Check the number of units of this slot, or if another player uses the same unit."
    if limitTold.Has(slot)
        return AddToLog(text)
    limitTold[slot] := true
    SendAlert(text, true)
}
global limitTold := Map()              ; slots told in this match (TryPlacingUnits)

; What happens right after a unit is placed
OnUnitPlaced(x, y, slot, option) {
    global enel
    successfulCoordinates.Push({ x: x, y: y, slot: slot, placedAt: A_TickCount })   ; placedAt: Rukia.ahk (40 s after placement)
    if (option = "Farm" || option = "Auto") {
        AddToLog("Auto Upgrading the unit")
        ToggleAutoUpgrade(x, y)
    } else if (option = "Misty") {
        cap := SlotSettings(slot).levelCap           ; never above the slot's upgrade limit
        level := (cap > 0) ? Min(MISTY_PLACE_LEVEL, cap) : MISTY_PLACE_LEVEL
        AddToLog("Misty: upgrading to level " level)
        UpgradeUnitToLevel(x, y, level)
    } else if (option = "Enel" && !enel.hasEnel) {
        enel.hasEnel := true, enel.unit := successfulCoordinates[successfulCoordinates.Length]
        enel.x := x, enel.y := y
        enel.next := A_TickCount + SKY_ARK_EVERY     ; the first one was just used (SetupPlacedUnit)
    } else if (option = "Griffin" && !IsObject(griffin.unit))
        GriffinPlaced(successfulCoordinates[successfulCoordinates.Length])
}

; Opens the unit and presses T (in-game auto upgrade).
; Card screen (10/12/2026): before, when the cards came up just then, the click
; and the T landed on the card screen and the auto upgrade was never turned on.
; Now T is pressed only when no card screen is there: else the card is picked
; and the unit opened again (AUTO_UPGRADE_TRIES in all). The unit panel is
; waited for (AUTO_UPGRADE_OPEN_WAIT at most); not seen without cards = T
; pressed anyway, as before.
global AUTO_UPGRADE_TRIES     := 3
global AUTO_UPGRADE_OPEN_WAIT := 600    ; ms

ToggleAutoUpgrade(x, y) {
    loop AUTO_UPGRADE_TRIES {
        if cardSelectorOpened() {
            if (A_Index > 1)
                AddToLog("Card screen came up during the auto upgrade: unit opened again after the cards")
            cardSelector()
        }
        ClickUnit(x, y + UNIT_CLICK_DY)
        WaitUntil(UpgradeTabOpened, AUTO_UPGRADE_OPEN_WAIT)
        if cardSelectorOpened()         ; T would go to the card screen, not to the unit
            continue
        SendGameKey("t")
        KeyWait("t")
        ClickPoint(PT_CLOSE_UPGRADE)
        Sleep(200)
        if UpgradeTabOpened()
            ClickPoint(PT_CLOSE_UPGRADE)
        return true
    }
    if cardSelectorOpened()
        cardSelector()
    AddToLog("Auto upgrade not turned on: card screen in the way " AUTO_UPGRADE_TRIES " times")
    return false
}

; Card picker, end of match and disconnect checks between two placements
PlacementChecks() {
    if cardSelectorOpened()
        cardSelector()
    EndMatchIfOver(1)
    Reconnect()
}

; After a failed try: did the card screen come up during it? (the click then
; does not place the unit and the unit panel never opens) Picks the card,
; the caller tries the same spot again instead of skipping it. If the unit was
; placed after all, the new click opens its panel: counted as placed.
CardsCameDuringTry() {
    if !cardSelectorOpened()
        return false
    AddToLog("Card screen came up during the placement: same spot again after the cards")
    cardSelector()
    return true
}

; Between two Spiral Lotus tries: the cards are checked just before each
; click (PlaceLotusUnits), end of match / disconnect at most every
; MATCH_CHECK_EVERY ms (~130 ms each time, a try takes ~0.5 s).
QuickPlacementChecks() {
    static lastCheck := 0
    if (A_TickCount - lastCheck < MATCH_CHECK_EVERY)
        return
    lastCheck := A_TickCount
    if (!ExtraRewardsSeen() && OnePicture(MatchGoesOn)) {
        if !ShouldLeaveNow()
            return                   ; the usual case: 3 looks at the screen instead of 11
        LeaveMatchNow()
        throw MatchOver(afterMatch)
    }
    EndMatchIfOver(1)
    Reconnect()
}
; Nothing that EndMatchIfOver and Reconnect look for, all on the same picture (OnePicture)
MatchGoesOn() => IsPlayerLoaded() && !IsInLobby() && !PixelSeenNear(COLOR_UPGRADE_MENU, 20, 350, 85, 380, 3)
    && !Seen(NextText, R_NEXT_BUTTON) && !Seen(NextText2, R_NEXT_BUTTON) && !Seen(XPProgressText, R_XP_PROGRESS) && !LobbyButtonVisible()
; On the picture of OnePicture()
PixelSeenNear(color, x1, y1, x2, y2, variation) {
    for c in GridColors(x1, y1, x2 - x1 + 1, y2 - y1 + 1, 1, , , false)
        if (Abs((c >> 16 & 0xFF) - (color >> 16 & 0xFF)) <= variation && Abs((c >> 8 & 0xFF) - (color >> 8 & 0xFF)) <= variation && Abs((c & 0xFF) - (color & 0xFF)) <= variation)
            return true
    return false
}

; ==============================================================================
; Spiral movement
; ==============================================================================
NewSpiral() {
    return { dirIndex: 0, directionCount: 0, steps: SPIRAL_START_STEP }
}

; Moves (x, y) one step along the spiral, back to (homeX, homeY) when it
; would click on the game UI or leave the bounds.
MoveSpiral(spiral, &x, &y, homeX, homeY, bounds) {
    dir := SPIRAL_DIRECTIONS[spiral.dirIndex + 1], s := UnitGap()
    x += Round((dir[1] * spiral.steps + Random(-SPIRAL_JITTER, SPIRAL_JITTER)) * s)
    y += Round((dir[2] * spiral.steps + Random(-SPIRAL_JITTER, SPIRAL_JITTER)) * s)
    if !UnitSpotOk(x, y, bounds) {
        spiral.steps := SPIRAL_START_STEP
        x := homeX
        y := homeY
    }
}

; Turns the spiral; the step grows every 2 turns
TurnSpiral(spiral) {
    spiral.directionCount++
    if (spiral.directionCount = 2) {
        spiral.steps += SPIRAL_STEP_GROWTH
        spiral.directionCount := 0
    }
    spiral.dirIndex := Mod(spiral.dirIndex + 1, 4)
}

; Is the ability button of the open unit panel OFF? (even half hidden by the arrow)
; (A half picture "ff" was tried for when the position arrow hides the "O":
; it matched other buttons, e.g. Enel's, and was removed.)
; Never true on Enel's panel: a click on another unit can select Enel, and
; clicking its switch turns its auto ability ON.
AbilityOffSeen() {
    off := SwitchOffSeen()
    if (off && enel.hasEnel && TimeStopped())        ; his name can't be read then
        WaitClearPicture(), off := SwitchOffSeen()
    return off && !EnelPanelOpen()
}

; The switch of the open panel shows "Off" (whatever the unit)
SwitchOffSeen() {
    return Seen(AbilityOFF, AbilityOffRegion()) || SwitchState() = "off"
}

; Picture of Enel's name in its panel, taken in game when it is placed (the
; panel of the unit just placed is open). Kept only if it matches again a
; moment later (panel fully open, not a picture of the opening animation).
; enel.panel: grey values of the name zone (a list, see PanelNameZone), "" when
; unknown. dx, dy, shot: tests only (picture loaded with FindText().ShowPic).
CaptureEnelPanel(dx := 0, dy := 0, shot := true) {
    global enel
    if shot
        Sleep(300)
    zone := PanelNameZone(0, 0, dx, dy, shot)
    lo := 255, hi := 0, flat := []
    for row in zone
        for g in row
            flat.Push(g), lo := Min(lo, g), hi := Max(hi, g)
    enel.panel := (hi - lo >= ENEL_NAME_CONTRAST) ? flat : ""
    if !IsObject(enel.panel)
        return
    if shot
        Sleep(200)
    if EnelPanelOpen(dx, dy, shot)
        AddToLog("Enel's panel remembered (its auto ability will never be clicked)")
    else
        enel.panel := ""
}

; Is the open unit panel Enel's? (false while Enel's panel was never seen)
; The name zone, grown by ENEL_NAME_SHIFT_X / _Y, is compared with the
; remembered one at each whole-pixel shift (no shift first): the best grey
; correlation must reach ENEL_NAME_MIN_CORR.
EnelPanelOpen(dx := 0, dy := 0, shot := true) {
    return IsObject(enel.panel)
        && GreyPictureSeen(enel.panel, R_PANEL_NAME, ENEL_NAME_SHIFT_X, ENEL_NAME_SHIFT_Y, ENEL_NAME_MIN_CORR, dx, dy, shot)
}

; This grey picture (list of values, row after row) is in the region r (screen),
; moved by mx / my whole pixels at most: grey correlation of minCorr or more
GreyPictureSeen(picture, r, mx, my, minCorr, dx := 0, dy := 0, shot := true) {
    zone := GreyZone(r, mx, my, dx, dy, shot)
    h := zone.Length - 2 * my, w := zone[1].Length - 2 * mx
    for sy in ShiftOrder(my) {
        for sx in ShiftOrder(mx) {
            win := []
            loop h {
                row := zone[my + sy + A_Index]
                loop w
                    win.Push(row[mx + sx + A_Index])
            }
            if (Correlation(picture, win) >= minCorr)
                return true
        }
    }
    return false
}

; 0, -1, 1, -2, 2... up to n
ShiftOrder(n) {
    order := [0]
    loop n
        order.Push(-A_Index, A_Index)
    return order
}

; Grey values (rows) of the panel name zone R_PANEL_NAME / of a region r (screen),
; grown by mx / my px
PanelNameZone(mx := 0, my := 0, dx := 0, dy := 0, shot := true) => GreyZone(R_PANEL_NAME, mx, my, dx, dy, shot)
GreyZone(r, mx := 0, my := 0, dx := 0, dy := 0, shot := true) {
    x1 := r[1] - mx + dx, y1 := r[2] - my + dy, x2 := r[3] + mx + dx, y2 := r[4] + my + dy
    ft := FindText(), zone := []
    Critical("On")      ; nothing else may take a capture between these lines
    if shot
        ft.ScreenShot(x1, y1, x2, y2)
    loop y2 - y1 + 1 {
        y := y1 + A_Index - 1, row := []
        loop x2 - x1 + 1 {
            c := ft.GetColor(x1 + A_Index - 1, y, 0)
            row.Push((((c >> 16) & 0xFF) * 38 + ((c >> 8) & 0xFF) * 75 + (c & 0xFF) * 15) >> 7)
        }
        zone.Push(row)
    }
    Critical("Off")
    return zone
}

; ------------------------------------------------------------------------------
; Is the open panel the right unit's? (user 18/12/2026: the click on a Buffer /
; Rukia sometimes opens its neighbour; "Off" not seen there = clicked anyway =
; the neighbour's ability turned OFF)
; - the switch: ON = bright green on the left, OFF = very dark green on the
;   right (both gradients, b = half of g). Read by its colours: the text alone
;   is easily hidden by the position arrow.
; - the name: the white of each column of the name zone (top / bottom half),
;   remembered for each slot when its first unit is placed. Same name = same
;   profile, up to 2 px left / right.
; ------------------------------------------------------------------------------
global SWITCH_ON_MIN    := 16      ; bright green points, of 49
global SWITCH_OFF_MIN   := 24      ; dark green points, of 63
global NAME_SAME        := 0.85    ; correlation at least this: same name
global NAME_OTHER       := 0.65    ; under this: another unit (between the two: can't tell)
global NAME_MIN_WHITE   := 6000    ; less white than this: no name to read
global NAME_OTHER_WAIT  := 500     ; ms: the name of another slot must still be there after this (the panel may first show the unit opened before)
global NAME_UNKNOWN_WAIT := 150    ; ms: a name of no slot (panel opening, arrow over it, unit that changed its name)
global panelOtherSlot   := 0       ; slot recognized by the last PanelWrongUnit()
global NAME_REFUSE_MAX  := 5       ; placements in a row refused as "another slot's unit opened", then accepted (the same unit in 2 slots)
global panelNames       := Map()   ; slot -> { p: profile, hits, fails, refused }

; "on", "off" or "" (no switch there, or hidden). dx, dy, shot: tests only
SwitchState(dx := 0, dy := 0, shot := true) {
    ft := FindText(), ox := SCREEN_TO_CLIENT_X + dx, oy := SCREEN_TO_CLIENT_Y + dy + 30 + AbilityDy()
    on := 0, off := 0
    Critical("On")
    if shot
        ft.ScreenShot(292 + ox, 227 + oy, 344 + ox, 249 + oy)
    loop 7 {
        y := 226 + A_Index * 3 + oy
        loop 7 {
            c := ft.GetColor(291 + A_Index * 3 + ox, y, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            on += r <= 12 && g >= 70 && g <= 180 && Abs(b - g / 2) <= 8
        }
        loop 9 {
            c := ft.GetColor(315 + A_Index * 3 + ox, y, 0), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            off += r <= 12 && g >= 18 && g <= 55 && Abs(b - g / 2) <= 6 && g - r >= 14
        }
    }
    Critical("Off")
    return on >= SWITCH_ON_MIN ? "on" : off >= SWITCH_OFF_MIN ? "off" : ""
}

; White of the name zone, column by column: [top half..., bottom half...],
; 0 when there is no name to read
PanelNameProfile(dx := 0, dy := 0, shot := true) {
    r := R_PANEL_NAME, ft := FindText(), prof := [], white := 0
    x1 := r[1] - 2 + dx, x2 := r[3] + 2 + dx, y1 := r[2] + dy, h := r[4] - r[2] + 1
    Critical("On")
    if shot
        ft.ScreenShot(x1, y1, x2, y1 + h - 1)
    for half in [0, 1] {
        line := []
        loop x2 - x1 + 1 {
            x := x1 + A_Index - 1, s := 0
            loop h // 2 {
                c := ft.GetColor(x, y1 + half * (h // 2) + A_Index - 1, 0)
                s += Max(0, Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) - 110)
            }
            line.Push(s), white += s
        }
        prof.Push(line)
    }
    Critical("Off")
    return white >= NAME_MIN_WHITE ? prof : 0
}

; Best correlation of two profiles (up to 2 px apart)
PanelNameScore(a, b) {
    best := -1, w := a[1].Length
    for s in [0, -1, 1, -2, 2] {
        u := [], v := []
        for half in [1, 2] {
            loop w - 4
                u.Push(a[half][A_Index + 2]), v.Push(b[half][A_Index + 2 + s])
        }
        best := Max(best, Correlation(u, v))
        if (best >= 0.97)
            break
    }
    return best
}

; Does this profile show the name of the slot? 1 yes, 0 another unit, -1 can't tell
PanelNameIs(slot, prof) {
    if (!IsObject(prof) || !panelNames.Has(slot))
        return -1
    score := PanelNameScore(panelNames[slot].p, prof)
    return score >= NAME_SAME ? 1 : score < NAME_OTHER ? 0 : -1
}

; The slot whose name is in the open panel, 0 when none (or not readable)
PanelSlot() {
    prof := PanelNameProfile()
    for slot in panelNames
        if (PanelNameIs(slot, prof) = 1)
            return slot
    return 0
}

; The open panel is surely another unit's than this slot's. User 20/12/2026:
; "it says another unit opened, when it is not the case": a name that does not
; look like the slot's was enough, and the right name reads 0.17 - 0.62 while
; the panel opens or with an arrow over it. Now the name of ANOTHER slot must
; be recognized, and still be there after NAME_OTHER_WAIT.
; strict (Buffer / Rukia, 1st try only): a name of no slot counts too, when the
; slot's own name was already recognized before (their switch must not be
; clicked on a neighbour).
PanelWrongUnit(slot, strict := false) {
    global panelOtherSlot := 0
    if !panelNames.Has(slot)
        return false
    start := A_TickCount
    loop {
        prof := PanelNameProfile(), same := PanelNameIs(slot, prof)
        if (same = 1)
            panelNames[slot].hits++
        if same
            return false
        panelOtherSlot := 0
        for other in panelNames
            if (other != slot && PanelNameIs(other, prof) = 1) {
                panelOtherSlot := other
                break
            }
        if (A_TickCount - start >= (panelOtherSlot || strict ? NAME_OTHER_WAIT : NAME_UNKNOWN_WAIT))
            return panelOtherSlot ? true : strict && panelNames[slot].hits > 0
        Sleep(50)
    }
}

; Nothing but "wrong unit" on every point, and the name never matched since it
; was taken: it was taken on another unit, forgotten (then not checked)
PanelNameFailed(slot) {
    if !panelNames.Has(slot)
        return
    n := panelNames[slot]
    if (n.hits = 0 && ++n.fails >= 2) {
        AddToLog("Slot " slot ": remembered unit name never seen again, forgotten")
        panelNames.Delete(slot)
    }
}

; The panel of a unit just placed is open: its name is the slot's (once)
LearnPanelName(slot) {
    if panelNames.Has(slot)
        return
    prof := PanelNameProfile()
    Sleep(120)
    q := PanelNameProfile()
    if (IsObject(prof) && IsObject(q) && PanelNameScore(prof, q) >= NAME_SAME && !TimeStopped())
        panelNames[slot] := { p: q, hits: 0, fails: 0 }
}

; The click meant to place a unit of this slot opened a unit of another slot
; (its hitbox is bigger than its spot): not a placement
PlacedOnOtherUnit(slot) {
    static refusedSlot := 0, refused := 0
    other := PanelSlot()
    if (!other || other = slot || (panelNames.Has(slot) && PanelNameIs(slot, PanelNameProfile()) != 0)) {
        refusedSlot := 0, refused := 0
        return false
    }
    if (refusedSlot != slot)
        refusedSlot := slot, refused := 0
    if (refused >= NAME_REFUSE_MAX)              ; the same unit in 2 slots: accepted
        return false
    refused++
    AddToLog("Clicked on a unit of slot " other " instead of placing slot " slot ": spot skipped")
    return true
}

; The open panel is a unit whose ability is timed by the macro (Buffer, Rukia,
; Megumin, Enel), opened while handling a unit of another kind
TimedUnitPanel(option) {
    slot := PanelSlot()
    if !slot
        return false
    o := SlotSettings(slot).option
    return o != option && IsTimedOption(o)
}
IsTimedOption(o) => o = "Buffer" || o = "Rukia" || o = "Megumin" || o = "Enel"

; "on" / "off" as soon as it is read, "" after ms
SwitchStateWithin(ms) {
    endTick := A_TickCount + ms
    loop {
        if (state := SwitchState())
            return state
        if (A_TickCount >= endTick)
            return ""
        Sleep(40)
    }
}

; Puts the switch of the open panel (the right unit's, checked by the caller)
; on "on" / "off". Never clicked when it already reads so. Not readable: one
; click, taken back if it then reads the other way. True unless it surely failed.
SetSwitch(want) {
    state := SwitchStateWithin(BUFFER_OFF_WAIT)
    loop 2 {
        if (state = want)
            return true
        ClickPoint(AbilityPt())
        Sleep(150)
        state := SwitchStateWithin(400)
        if (state = "")
            return true
    }
    return state = want
}

; A Heaven's Stadium match: map found on the loading screen, or the Stadium
; activity started it (map not read). Not the UI mode: a challenge played
; while the mode is Stadium Fight is a normal map.
; 21/12/2026: a Magic Hills Legend Stage was played as the Stadium (walls,
; statues, Stadium spawn): the map name alone is no longer enough. The
; Stadium activity must have started the match, or the macro was started in
; the match (no activity started yet: currentActivity "none").
InStadiumMatch() {
    return currentActivity = "StadiumFight"
        || (currentActivity = "none" && lastMapKey = "HeavensStadium" && IsStadiumMode(AppConfig.Mode))
}
StadiumMapAllowed() => currentActivity = "StadiumFight" || PartyGuest() || (currentActivity = "none" && IsStadiumMode(AppConfig.Mode))

; Why the match is played as the Stadium (in the log before the walls)
StadiumMatchReason() {
    return "activity " (currentActivity = "" ? "(none yet)" : currentActivity) ", map " lastMapKey ", mode " AppConfig.Mode
}

; Ability switch / ability button / "Off" region of the unit panel, moved in
; the Stadium (STADIUM_ABILITY_DY)
AbilityDy() {
    return InStadiumMatch() ? STADIUM_ABILITY_DY : 0
}
AbilityPt() {
    return [PT_ABILITY[1], PT_ABILITY[2] + AbilityDy()]
}
SkyArkPt() {
    return [PT_SKY_ARK[1], PT_SKY_ARK[2] + AbilityDy()]
}
AbilityOffRegion() {
    dy := AbilityDy(), r := R_ABILITY_OFF
    return [r[1], r[2] + dy, r[3], r[4] + dy]
}

IsOnGameUI(x, y) {
    for rect in GAME_UI_RECTS {
        if IsInsideRect(rect, x, y)
            return true
    }
    if (PlaysDungeon() && IsInsideRect(DUNGEON_PANEL_RECT, x, y))
        return true
    return OnMahoragaWheel(x, y) || (InStadiumMatch() && (InZones(STADIUM_UI_ZONES, x, y) || OnMatchButton(x, y)))
}

; A spot the grid / the spiral may try: in the bounds, no button there
UnitSpotOk(x, y, bounds := LOTUS_BOUNDS) {
    return x > bounds.minX && x <= bounds.maxX && y >= bounds.minY && y <= bounds.maxY
        && !IsOnGameUI(x, y) && !IsInsideRect(END_BUTTONS_RECT, x, y)
}

PlacementCenter() {
    ; middle of the Roblox picture (800x600 -> 400, 300): first unit, start of
    ; the spiral. Was (397, 285), the v1.7 formula, 15 px too high.
    return [CLIENT_W // 2, CLIENT_H // 2]
}

; Heaven's Stadium (asked 13/12/2026): 8 start points instead of 1, a star
; around the middle circle. Capture 14:28 at maximum zoom out: circle center
; (379, 326), radius ~45, the player at its top edge. Points: left, right, top
; and bottom at STADIUM_HOME_DIST px from the center (first quarter of the way
; from the circle edge (45) to 75 px, too far), then top-left, top-right,
; bottom-left and bottom-right at the same distance: a regular octagon (the
; corners of the square around the first 4 were too far, said the user). The
; units are placed one point after the other, in this order (each point has its
; own candidates, see NextLotusHome).
; The camera follows the player: when he moves, the circle moves on screen
; (user, 14/12/2026: "everything is tied to him"). The octagon is centered on
; the circle seen at the start of the match (stadiumCore, read with the walls,
; Lib/StadiumWalls.ahk); STADIUM_CIRCLE only when it was not seen: the circle
; with the player in its middle (user's capture 14/12 12:16, the spawn setup
; puts him there; was 379,326 with the player at its top edge).
global STADIUM_CIRCLE    := [398, 309]
global STADIUM_HOME_DIST := 53

StadiumHomes(center) {
    homes := []
    for d in [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]] {
        f := (d[1] && d[2]) ? STADIUM_HOME_DIST / Sqrt(2) : STADIUM_HOME_DIST   ; diagonal: same distance
        homes.Push([center[1] + Round(d[1] * f), center[2] + Round(d[2] * f)])
    }
    return homes
}

StadiumCenter() => IsObject(stadiumCore) ? stadiumCore : STADIUM_CIRCLE

; The middle circle of the Stadium: no unit can be placed on it (user
; 14/12/2026: "you know you can't place them there, don't test them").
; Counted as already tested (CoordAlreadyTested): no click there, no candidate
; added there. Radius measured on 3 captures (14/12 15:10-15:33): its bright
; edge at 44-48 px left / right / up, 50-52 px down; the octagon points (53 px)
; take units.
global STADIUM_NO_UNIT_R := 50

InStadiumCircle(x, y) {
    if !InStadiumMatch()
        return false
    c := StadiumCenter()
    return (x - c[1]) ** 2 + (y - c[2]) ** 2 < STADIUM_NO_UNIT_R ** 2
}

PlacementHomes() {
    if !InStadiumMatch()
        return [PlacementCenter()]
    c := StadiumCenter()
    homes := StadiumHomes(c)
    ; All the units on the octagon point by the way in left by the walls
    ; (user 14/12/2026: "they are all together, it's better"); no way in
    ; known (walls off / not seen): the 8 points, one after the other.
    if IsObject(stadiumWayIn) {
        ; Activity tab "Units placed at: Path entry" (user 21/12/2026: closer
        ; to the path entry): the spiral starts at the way in itself (where
        ; the arrows reach the walls), 60-100 px farther out than the octagon
        if (DeepUnits() && IsObject(stadiumDeepSpot)) {
            AddToLog("Heaven's Stadium: units deep in the path " stadiumDeepSpot.x "," stadiumDeepSpot.y " (way in " stadiumWayIn[1] "," stadiumWayIn[2] ")")
            return [[stadiumDeepSpot.x, stadiumDeepSpot.y]]
        }
        if (DeepUnits() || (AppConfig.HasOwnProp("StadiumUnitsAt") && AppConfig.StadiumUnitsAt = "Path entry")) {
            h := StadiumEntryHome(c)
            AddToLog("Heaven's Stadium: units at the path entry " h[1] "," h[2] " (way in " stadiumWayIn[1] "," stadiumWayIn[2] ")")
            return [h]
        }
        best := 1
        for h in homes
            if (WayInDist(h) < WayInDist(homes[best]))
                best := A_Index
        AddToLog("Heaven's Stadium: units at " homes[best][1] "," homes[best][2] ", the octagon point by the way in " stadiumWayIn[1] "," stadiumWayIn[2])
        return [homes[best]]
    }
    AddToLog("Heaven's Stadium: octagon around " c[1] "," c[2] (IsObject(stadiumCore) ? " (circle seen)" : " (circle not seen, default spot)"))
    return homes
}

WayInDist(pt) => (pt[1] - stadiumWayIn[1]) ** 2 + (pt[2] - stadiumWayIn[2]) ** 2

; Start point of the units at the path entry: the way in; under the game's
; buttons or out of LOTUS_BOUNDS (the spiral would go back there all the
; time): moved toward the circle c, a fifth of the way each time
StadiumEntryHome(c) {
    x := stadiumWayIn[1], y := stadiumWayIn[2]
    loop 10 {
        if UnitSpotOk(x, y)
            break
        x := Round(x + (c[1] - x) / 5), y := Round(y + (c[2] - y) / 5)
    }
    return [x, y]
}

; Places every unit, then upgrades them (ends with MatchOver)
TryPlacingUnits() {
    global stadiumUnitsPlaced, defenseNext
    SpiralLotusPlacement()
    stadiumUnitsPlaced := true        ; Stadium: the missing walls can be bought (BuyMissingWalls)
    defenseNext := 0                  ; ... and the defenses that waited for the units placed (StadiumDefenseTick)
    UpgradeUnits()
}

; ==============================================================================
; Spiral Lotus
; ==============================================================================
SpiralLotusPlacement() {
    global successfulCoordinates, maxedCoordinates, hiddenUnits, unitShots, CoordToTest, TestedCoord, RefusedCoord
    LookForBannedUnits()      ; dungeon: the units that this room bans, before everything that looks at the slots (Dungeon.ahk)
    ResetEnel()               ; his name too: taken again in each match (13/12/2026: a wrong picture was kept for the whole run)
    panelNames.Clear()        ; names of the units, by slot: taken again in each match
    ResetBufferChains()
    ResetRukia()
    ResetMahoraga()
    ResetHills()
    ResetFusion()
    ResetGums()
    ResetGriffin()
    ResetChrollo()
    ResetTimeStop()
    limitTold.Clear()
    successfulCoordinates := []
    maxedCoordinates := []
    hiddenUnits := [], unitShots := 0

    lotus := NewLotus()
    for home in lotus.homes                    ; one candidate list per start point
        lotus.stacks.Push([[home[1], home[2]]])
    CoordToTest := lotus.stacks[1]
    TestedCoord := [], RefusedCoord := []
    if (lotus.homes.Length > 1)
        AddToLog("Heaven's Stadium: units on 8 points around the middle circle (octagon)")
    SpotMemoryStart(lotus.home)                ; same map as before: its spots first (SpotMemory.ahk)
    PlanGriffin(lotus.home)                    ; the place kept for him (Griffin.ahk)
    farms := { corners: 0, turn: 1, at: [], bad: [], ring: 1, miss: 0 }          ; PlaceFarmUnits
    later := []                                ; slots placed whose abilities come after the other units (RaiseAbilities)

    for slot in PlacingOrder() {               ; 1 to 6, always in this order (user 23/12/2026: Carrot went before a Vego of a slot above his)
        CheckScheduledTasks()
        s := SlotSettings(slot)
        if !s.enabled
            continue
        AddToLog("Starting placements for Slot " slot " with " s.count " placements.")

        switch s.option {
            case "Hill", "Carrot": placed := PlaceHillUnits(slot, s, lotus.home)
            case "Buffer": placed := PlaceBufferUnits(slot, s, lotus)
            case "Griffin": placed := PlaceGriffin(slot, s)             ; Griffin.ahk: out of reach of the others
            case "Magician": placed := PlaceMagicians(slot, s, lotus)   ; Gums.ahk: Stadium, close enough to his gums
            case "Rukia":  placed := PlaceRukiaUnits(slot, s, lotus)    ; Rukia.ahk: ability after the other units, ON 21 s apart
            case "Farm":
                if AppConfig.FarmsApart {
                    placed := PlaceFarmUnits(slot, s, farms, lotus)   ; far from the other units
                } else {
                    StartLotusSlot(lotus)
                    placed := PlaceLotusUnits(slot, s, lotus, 0, s.count)
                }
            default:
                StartLotusSlot(lotus)
                placed := PlaceLotusUnits(slot, s, lotus, 0, s.count)
        }
        RememberSlotSpots(slot, s.option)
        AddToLog("Completed " placed " placements for Slot " slot ".")
        GumTick(true)                          ; a Magician is there: his gums (Gums.ahk)
        if (s.option = "Rukia" || s.option = "Chrollo")
            later.Push(slot)
        if (s.option != "Chrollo")
            ChrolloSlotPlaced(slot)            ; a unit he can steal, once he is ready (Chrollo.ahk)
        if (SpotYenWaited() >= ABILITIES_YEN_SHORT)
            RaiseAbilities(later)
    }
    PlaceLateHillUnits(lotus.home)             ; no hill was found in their turn (Hill.ahk)
    PlaceLeftSlots(lotus)
    SellSpareBuffers()                         ; Griffin will eat others (Griffin.ahk)
    RaiseAbilities(later)
    ChrolloSlotPlaced(0)                       ; the units placed late can be stolen too
    SpotMemoryDone()
    AddToLog("All slot placements completed.")
}

; User 27/12/2026: every unit is placed first, then the Rukias and Chrollo are upgraded to their
; ability (the last unit came 35 s later). Yen already short in this match: right after their slot
; as before, else they would wait for the price of all the other units.
global ABILITIES_YEN_SHORT := 10000    ; ms spent waiting for yen since the first unit
RaiseAbilities(later) {
    if !later.Length
        return
    slots := later.Clone(), later.Length := 0
    for option in ["Rukia", "Chrollo"]
        for slot in slots
            if (SlotSettings(slot).option = option) {
                CheckScheduledTasks()
                if (option = "Rukia")
                    RaiseRukias(slot)          ; ability, then ON 21 s apart (Rukia.ahk)
                else
                    ChrolloSlotPlaced(slot)    ; upgraded to his ability, his theft (Chrollo.ahk)
            }
}

; Spiral state shared by every slot
; homes: start points (1, or 4 in Heaven's Stadium), cur: the one in use,
; stacks: their candidate lists (CoordToTest is the one of cur), left: slots
; left after SPOTS_REFUSED_MAX refused spots
NewLotus() {
    homes := PlacementHomes()
    return { home: homes[1], x: homes[1][1], y: homes[1][2], spiral: NewSpiral()
        , homes: homes, cur: 1, stacks: [], left: Map() }
}

; ------------------------------------------------------------------------------
; Nothing but refused spots: no unit in this slot of the team, or a unit that only goes
; on hills. The slot is left after SPOTS_REFUSED_MAX in a row, tried once more after the
; others. Before 23/12/2026 the macro went on until the end of the match, and nothing was
; upgraded. (user's matches of 22-23/12/2026: 27 refused at most, for all the slots)
; ------------------------------------------------------------------------------
global SPOTS_REFUSED_MAX   := 50
global SPOTS_REFUSED_AGAIN := 20

PlaceLeftSlots(lotus) {
    for slot in lotus.left.Clone() {
        s := SlotSettings(slot), units := SlotUnits(slot).Length
        lotus.left.Delete(slot)
        AddToLog("Slot " slot ": tried once more")
        StartLotusSlot(lotus)
        placed := PlaceLotusUnits(slot, s, lotus, units, s.count, , SPOTS_REFUSED_AGAIN)
        RememberSlotSpots(slot, s.option)
        if (placed < s.count)
            SendAlert("Slot " slot ": every spot refused, " placed " of " s.count " units placed. Is there a unit in this slot of your team? A unit that only goes on hills needs the option Hill.", true)
        AddToLog("Completed " placed " placements for Slot " slot ".")
    }
}

; Several start points: after each placed unit, the next one (its candidates,
; its spiral). x, y: where the next try starts.
NextLotusHome(lotus, &x, &y) {
    global CoordToTest
    if (lotus.homes.Length < 2)
        return
    lotus.stacks[lotus.cur] := CoordToTest
    lotus.cur := Mod(lotus.cur, lotus.homes.Length) + 1
    CoordToTest := lotus.stacks[lotus.cur]
    lotus.home := lotus.homes[lotus.cur]
    x := lotus.home[1], y := lotus.home[2]
    lotus.spiral.steps := SPIRAL_START_STEP
}

; Each slot starts its spiral from the center again
StartLotusSlot(lotus) {
    lotus.x := lotus.home[1]
    lotus.y := lotus.home[2]
    lotus.spiral.steps := SPIRAL_START_STEP
}

; ------------------------------------------------------------------------------
; Farms far away (21/12/2026, user): a Farm is big and does not attack, it went among
; the other units and took their room. With "Farms far away" (Units tab):
; - all along the edges of the screen (user 26/12/2026: "all the sides, at the edge of the
;   screen"; 72 s for one Farm in the 4 corners of Cursed Festival), each spot far from the
;   refused ones and from the units, until one takes a Farm. Heaven's Stadium: the 4 corners
;   in turn as before (its sides are walls and paths);
; - the next Farms around it, at the distance that works.
; Before 23/12/2026: one Farm per corner, and the same corner until a spot worked (the
; user's match on Planet Greenie: 29 s for one Farm, all refused in the first corner).
; Corners (Stadium): inside LOTUS_BOUNDS, clear of the game's buttons.
; ------------------------------------------------------------------------------
global FARM_CORNERS     := [[220, 200], [600, 180], [220, 440], [600, 440]]   ; client: top left, top right, bottom left, bottom right
global FARM_BOUNDS      := { minX: 60, minY: 143, maxX: 735, maxY: 500 }   ; client: the edges (not in the Stadium)
global FARM_SELL_RECT   := { x: 70, y: 370, width: 75, height: 40 }       ; "Sell" of the unit panel: no Farm to click there
global FARM_EDGE_STEP   := 25      ; px between two of the spots looked at
global FARM_EDGE_FAR    := 170     ; px: the next try this far from the refused ones, as long as there is an edge left
global FARM_CORNER_STEP := 36      ; px between two spots of a corner...
global FARM_CORNER_SIZE := 3       ; ...and how many on each side of it
global FARM_RINGS       := [52, 69, 92, 115]   ; px between two Farms, the closest first...
global FARM_RING_MISS   := 2       ; ...a distance refused this many times in a row is left
global FARM_ROCK_GAP    := 14      ; Stadium: px between a Farm and a rock (placed 9-19 px away on 22/12/2026)

; farms: shared by the Farm slots of the match. corners: in the order they are tried, turn:
; the next one, at: Farms placed around the same place, bad: refused spots, ring: index in
; FARM_RINGS, miss: refused in a row there
PlaceFarmUnits(slot, s, farms, lotus) {
    global CoordToTest
    if !IsObject(farms.corners)
        farms.corners := FarmCorners()
    mainList := CoordToTest, CoordToTest := []      ; the spots around a Farm are not for the other units (BacktrackPlacements)
    try placed := PlaceOnSpots(slot, s, 0, () => NextFarmSpot(farms), (x, y, ok) => FarmSpotDone(farms, x, y, ok), &none)
    finally CoordToTest := mainList
    if (none && placed < s.count) {
        AddToLog("Slot " slot ": no room left for a Farm far away, placed with the other units")
        StartLotusSlot(lotus)
        placed := PlaceLotusUnits(slot, s, lotus, placed, s.count)
    }
    return placed
}

; The corners, the farthest from the units already placed (their closest one) first
FarmCorners() {
    corners := [], far := []
    for c in FARM_CORNERS {
        d := 0x7FFFFFFF
        for u in successfulCoordinates
            if !IsBigUnit(SlotSettings(u.slot).option)
                d := Min(d, (c[1] - u.x) ** 2 + (c[2] - u.y) ** 2)
        at := 1
        while (at <= far.Length && far[at] >= d)
            at++
        corners.InsertAt(at, c), far.InsertAt(at, d)
    }
    return corners
}

; The next spot for a Farm: around the ones already there, else the next corner. 0 = none left
NextFarmSpot(farms) {
    while (farms.at.Length && farms.ring <= FARM_RINGS.Length) {
        if IsObject(spot := BesideFarms(farms))
            return spot
        farms.ring++, farms.miss := 0
    }
    if !InStadiumMatch()
        return EdgeSpot(farms)
    loop farms.corners.Length
        if IsObject(spot := CornerSpot(farms.corners[Mod(farms.turn + A_Index - 2, farms.corners.Length) + 1]))
            return spot
    return 0
}

FarmSpotDone(farms, x, y, ok) {
    beside := farms.at.Length && farms.ring <= FARM_RINGS.Length
    if ok {
        if !beside                                  ; first one of this place
            farms.at := [], farms.ring := 1
        farms.at.Push([x, y]), farms.miss := 0
        return
    }
    farms.bad.Push([x, y])
    if (!beside && !InStadiumMatch())
        return
    if !beside {                                    ; the corner after this one (a known spot may be in any of them)
        near := 1
        for i, c in farms.corners
            near := (c[1] - x) ** 2 + (c[2] - y) ** 2 < (farms.corners[near][1] - x) ** 2 + (farms.corners[near][2] - y) ** 2 ? i : near
        farms.turn := Mod(near, farms.corners.Length) + 1
    } else if (++farms.miss >= FARM_RING_MISS)
        farms.ring++, farms.miss := 0
}

; Around the Farms placed, at the distance tried now: close to the first one, away from the
; other units and from the refused spots
BesideFarms(farms) {
    gap := Round(FARM_RINGS[farms.ring] * UnitGap()), first := farms.at[1], best := 0, bestD := 0
    for at in farms.at
        for way in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]] {
            x := at[1] + way[1] * gap, y := at[2] + way[2] * gap
            if !FarmSpotFree(x, y)
                continue
            room := 150
            for u in successfulCoordinates
                if !IsBigUnit(SlotSettings(u.slot).option)
                    room := Min(room, Sqrt((u.x - x) ** 2 + (u.y - y) ** 2))
            d := Sqrt((x - first[1]) ** 2 + (y - first[2]) ** 2) - 0.5 * room
            for bad in farms.bad
                d += Sqrt((bad[1] - x) ** 2 + (bad[2] - y) ** 2) < gap ? 60 : 0
            if (!best || d < bestD)
                best := [x, y], bestD := d
        }
    return best
}

; The next spot along the edges of the screen: close to an edge, far from the refused ones and
; from the other units. 0 = none left
EdgeSpot(farms) {
    b := FARM_BOUNDS, best := 0, bestS := 0, units := [], y := b.minY + 1
    for u in successfulCoordinates
        if !IsBigUnit(SlotSettings(u.slot).option)
            units.Push([u.x, u.y])
    while (y <= b.maxY) {
        x := b.minX + 1
        while (x <= b.maxX) {
            if FarmSpotFree(x, y) {
                open := FARM_EDGE_FAR ** 2, room := 250 ** 2
                for bad in farms.bad
                    open := Min(open, (bad[1] - x) ** 2 + (bad[2] - y) ** 2)
                for u in units
                    room := Min(room, (u[1] - x) ** 2 + (u[2] - y) ** 2)
                s := Sqrt(open) + 0.4 * Sqrt(room) - 0.9 * Min(x - b.minX, b.maxX - x, y - b.minY, b.maxY - y)
                if (!best || s > bestS)
                    best := [x, y], bestS := s
            }
            x += FARM_EDGE_STEP
        }
        y += FARM_EDGE_STEP
    }
    return best
}

; The free spot closest to this corner, rather away from the middle
CornerSpot(corner) {
    step := FARM_CORNER_STEP * UnitGap(), c := PlacementCenter(), best := 0, bestD := 0, n := 2 * FARM_CORNER_SIZE + 1
    loop n {
        dx := (A_Index - FARM_CORNER_SIZE - 1) * step
        loop n {
            dy := (A_Index - FARM_CORNER_SIZE - 1) * step, x := Round(corner[1] + dx), y := Round(corner[2] + dy)
            d := Sqrt(dx * dx + dy * dy) - 0.1 * Sqrt((x - c[1]) ** 2 + (y - c[2]) ** 2)
            if ((!best || d < bestD) && FarmSpotFree(x, y))
                best := [x, y], bestD := d
        }
    }
    return best
}

FarmBounds() => InStadiumMatch() ? LOTUS_BOUNDS : FARM_BOUNDS
FarmSpotFree(x, y) => UnitSpotOk(x, y, FarmBounds()) && !IsInsideRect(FARM_SELL_RECT, x, y) && !CoordAlreadyTested(x, y) && !TooCloseToBigUnit(x, y) && !OnKnownRock(x, y, FARM_ROCK_GAP)

; Places the units of a slot on spots chosen as they are tried (Farms, hills). next(): the
; best spot left [x, y], the same one again until it is done, 0 = none; done(x, y, ok): what
; became of it. none: there was no spot left. Returns the number of units placed.
PlaceOnSpots(slot, s, placed, next, done, &none := false) {
    none := false
    while (placed < s.count) {
        CheckScheduledTasks()
        enableSkyArk()
        if cardSelectorOpened()
            cardSelector()
        remembered := IsObject(spot := NextRememberedSpot(slot, s.option))       ; same map as before (SpotMemory.ahk)
        if (!remembered && !IsObject(spot := next())) {
            none := true
            return placed
        }
        x := spot[1], y := spot[2], again := false, noYen := false
        if PlaceUnit(x, y, slot, s.target) {
            placed++, done(x, y, true)
            SpotTried(true, remembered)
            OnUnitPlaced(x, y, slot, s.option)
        } else if CardsCameDuringTry() {
            again := true                    ; the cards stopped the try
        } else if CheckInfinitePlacement() {
            AddToLog("Placement limit reached for slot " slot)
            placed := BacktrackPlacements(slot, s, placed, s.count)
            if (placed < s.count)
                PlacementLimitAlert(slot, placed, s.count)
            return placed
        } else if NotEnoughMoneyVisible() {
            again := noYen := true
            Sleep(1000)
        } else if SpotNotAnswered(remembered) {
            again := true
        } else {
            done(x, y, false)
            SpotTried(false, remembered, slot)
        }
        SpotYenWait(noYen)
        if !again
            TestedCoord.Push([x, y])         ; no other unit there, and looked at if the limit is reached (BacktrackPlacements)
        else if remembered
            RememberedSpotAgain(slot)
        QuickPlacementChecks()
    }
    return placed
}

; Heaven's Stadium: how doubtful a spot is, the doubtful ones are tried last
; (user 22/12/2026: ~16 refused clicks per match). Measured on 6 matches, 130
; clicks: refused 31 % of the time with no refused spot beside it, 51 % with one,
; 66 % with two or more, 78 % on a rock square. Never forbidden, only later.
global SPOT_DOUBT_NEAR := 16     ; px, x and y: "beside" (the closest spots are 14 px apart)
global SPOT_DOUBT_PX   := 12     ; Buffers (closest spot first): one doubt = this many px farther
global SPOT_BUFFER_REACH := 24   ; Buffers: px between two of them at most, as long as there is a spot left

SpotDoubt(x, y) {
    if !InStadiumMatch()
        return 0
    n := OnKnownRock(x, y) ? 2 : 0
    for t in RefusedCoord
        n += Abs(x - t[1]) <= SPOT_DOUBT_NEAR && Abs(y - t[2]) <= SPOT_DOUBT_NEAR
    return n
}

; On a rock square read at the start of the match, or closer than gap px to it
OnKnownRock(x, y, gap := 0) => InStadiumMatch() && IsObject(stadiumWallGrid) && OnStadiumRock(stadiumWallGrid, x, y, gap)

; Places units of a slot until "target" of them are placed (placed = already
; placed). Returns the new count (= target when the slot hit its limit).
; The next candidate. Not in the Stadium, with spots around a Farm / Fat unit in
; the list (tagged by PushCoordsGrid): the one closest to the start point and to
; the units already placed. Before, with a Fat as the first unit, the next 8
; units went all around it, 69 px away on every side (user 22/12/2026, Misty
; Tower: "the units are much too far"). No Farm / Fat: same order as always.
TakeNextCoord(home) {
    if InStadiumMatch() {                ; usual order, the least doubtful first
        best := 0, bestN := 0
        loop CoordToTest.Length {
            i := CoordToTest.Length - A_Index + 1, n := SpotDoubt(CoordToTest[i][1], CoordToTest[i][2])
            if (!best || n < bestN)
                best := i, bestN := n
            if !n
                break
        }
        return CoordToTest.RemoveAt(best)
    }
    tagged := 0
    for pt in CoordToTest
        tagged += pt.Length > 2
    if (!tagged || tagged = CoordToTest.Length)
        return CoordToTest.Pop()
    group := []
    for u in successfulCoordinates
        if (!IsBigUnit(option := SlotSettings(u.slot).option) && !IsHillOption(option))      ; not pulled toward the hills
            group.Push(u)
    best := 0, bestD := 0
    for i, pt in CoordToTest {
        d := 0
        for u in group
            d += Sqrt((pt[1] - u.x) ** 2 + (pt[2] - u.y) ** 2)
        d := (group.Length ? d / group.Length : 0) + Sqrt((pt[1] - home[1]) ** 2 + (pt[2] - home[2]) ** 2)
        if (!best || d < bestD)
            best := i, bestD := d
    }
    return CoordToTest.RemoveAt(best)
}

; Removes from CoordToTest and returns the spot closest to the units of
; "group" (sum of the distances: the group stays packed)
TakeClosestCoord(group) {
    best := 0, bestD := 0
    for i, pt in CoordToTest {
        d := 0
        for u in group
            d += Sqrt((pt[1] - u[1]) ** 2 + (pt[2] - u[2]) ** 2)
        if InStadiumMatch() {
            d += SpotDoubt(pt[1], pt[2]) * SPOT_DOUBT_PX * group.Length
            for u in group                   ; too far from one of them: only when nothing else is left
                d += Sqrt((pt[1] - u[1]) ** 2 + (pt[2] - u[2]) ** 2) > SPOT_BUFFER_REACH ? 1000 : 0
        }
        if (!best || d < bestD)
            best := i, bestD := d
    }
    return CoordToTest.RemoveAt(best)
}

; sameHome: all these units around the same start point, each on the free spot
; closest to the ones already placed (Buffers, 14/12/2026: in the Heaven's
; Stadium octagon each unit went to the next corner, the 4 Buffers were too far
; apart for their buffs to reach each other)
; most: refused spots in a row, then the slot is left (PlaceLeftSlots)
PlaceLotusUnits(slot, s, lotus, placed, target, sameHome := false, most := SPOTS_REFUSED_MAX) {
    x := lotus.x, y := lotus.y
    group := []                      ; sameHome: units placed by this call
    skipped := 0, refused := 0, aside := []
    while (placed < target && !lotus.left.Has(slot)) {
        CheckScheduledTasks()
        enableSkyArk()

        remembered := IsObject(kept := NextRememberedSpot(slot, s.option, sameHome ? group : 0))
        if remembered {
            x := kept[1], y := kept[2]
        } else if (CoordToTest.Length >= 1) {
            pt := (sameHome && group.Length) ? TakeClosestCoord(group) : TakeNextCoord(lotus.home)
            x := pt[1], y := pt[2]
            if CoordAlreadyTested(x, y)
                continue
            if SpotKept(slot, x, y, s.option) {      ; a slot still to come needs this place
                aside.Push(pt)
                continue
            }
        } else {
            MoveSpiral(lotus.spiral, &x, &y, lotus.home[1], lotus.home[2], LOTUS_BOUNDS)
            TurnSpiral(lotus.spiral)
            if InStadiumCircle(x, y)    ; the middle circle: no unit there
                continue
            if ((CoordAlreadyTested(x, y) || OnKnownRock(x, y) || SpotKept(slot, x, y, s.option)) && ++skipped <= SPIRAL_SKIP_MAX)
                continue
            skipped := 0
        }
        if TooCloseToBigUnit(x, y)
            continue

        if cardSelectorOpened()
            cardSelector()

        retrySpot := false           ; spot tried again later (money, cards)
        noYen := false
        nextHome := false            ; unit placed: Heaven's Stadium goes to the next corner
        if PlaceUnit(x, y, slot, s.target) {
            placed++, refused := 0
            SpotTried(true, remembered)
            OnUnitPlaced(x, y, slot, s.option)
            PushCoordsGrid(x, y, s.option)
            group.Push([x, y])
            nextHome := !sameHome
        } else if CardsCameDuringTry() {
            remembered ? RememberedSpotAgain(slot) : CoordToTest.Push([x, y])     ; the cards stopped the try: same spot again
            retrySpot := true
        } else if CheckInfinitePlacement() {
            AddToLog("Infinite Placement Detected. Backtracking")
            CheckSettingsNow()
            placed := BacktrackPlacements(slot, s, placed, target)
            if (placed < target) {
                PlacementLimitAlert(slot, placed, target)
                placed := target
            }
            Sleep(1000)
        } else if NotEnoughMoneyVisible() {
            remembered ? RememberedSpotAgain(slot) : CoordToTest.Push([x, y])     ; retry this spot when we have money
            retrySpot := true, noYen := true
            Sleep(1000)
        } else if SpotNotAnswered(remembered) {
            RememberedSpotAgain(slot), retrySpot := true
        } else {
            SpotTried(false, remembered, slot)
            RefusedCoord.Push([x, y])
            if (++refused >= most) {
                lotus.left[slot] := true
                AddToLog("Slot " slot ": " refused " spots refused in a row (" placed " of " target " placed), next slot")
            }
        }
        SpotYenWait(noYen)
        if !retrySpot
            TestedCoord.Push([x, y])
        if nextHome                  ; after TestedCoord: x, y become the next corner
            NextLotusHome(lotus, &x, &y)

        QuickPlacementChecks()
    }
    if aside.Length
        CoordToTest.InsertAt(1, aside*)
    lotus.x := x, lotus.y := y
    return placed
}

; Infinite placement: a unit may already be on a "tested" spot. Click them
; (newest first) and count the ones that open an upgrade panel.
; 12/12/2026: a unit found this way gets what a normal placement gives
; (SetupPlacedUnit: Sky Ark for the 1st Enel, ability, target), and Enel is
; saved for the Sky Ark every 3 minutes (OnUnitPlaced). Before, the panel was
; only closed. TestedCoord holds the spots of every slot: an Enel whose
; placement was not seen, found while another slot backtracks, is now taken as
; Enel (its own slot), not as a unit of that slot.
BacktrackPlacements(slot, s, placed, target) {
    loop TestedCoord.Length {
        if (placed >= target)
            break
        tested := TestedCoord[TestedCoord.Length - A_Index + 1]
        if IsAlreadyPlaced(tested[1], tested[2])
            continue
        CloseProfileIfOpen(R_CLOSE_PROFILE)
        ClickUnit(tested[1], tested[2] + UNIT_CLICK_DY, 200)    ; no other unit hovered on the way (packed units)
        if DefensePanelOpen() {                  ; a decoy, a wall...: no unit
            ClickPoint(PT_CLOSE_UPGRADE)
            continue
        }
        if !(UpgradeTabOpened() && !IsMaxUpgrade())
            continue
        if (s.option = "Enel" && !IsObject(enel.panel))
            CaptureEnelPanel()
        if (s.option != "Enel" && EnelPanelOpen()) {
            BacktrackFoundEnel(tested[1], tested[2])
            continue
        }
        if ((other := PanelSlot()) && other != slot && (!panelNames.Has(slot) || PanelWrongUnit(slot))) {
            ClickPoint(PT_CLOSE_UPGRADE)         ; a unit of another slot, not one of this slot
            continue
        }
        AddToLog("Backtracking: unit found at X" tested[1] " Y" tested[2])
        SetupPlacedUnit(s.option, s.target)          ; closes the panel
        Sleep(150)
        placed++
        OnUnitPlaced(tested[1], tested[2], slot, s.option)
        PushCoordsGrid(tested[1], tested[2], s.option)
    }
    return placed
}

; Enel's panel opened while another slot was backtracking: an Enel placed
; earlier whose placement was not seen. Kept as Enel (its slot), Sky Ark if it
; is the first one of the match. Enel's panel is open.
BacktrackFoundEnel(x, y) {
    enelSlot := 0
    for i, u in TeamUnits() {
        if (u["Option"] = "Enel") {
            enelSlot := i
            break
        }
    }
    AddToLog("Backtracking: Enel found at X" x " Y" y (enelSlot ? " (slot " enelSlot ")" : ""))
    if !enelSlot {                               ; no Enel slot: only close it
        ClickWait(PT_CLOSE_UPGRADE[1], PT_CLOSE_UPGRADE[2], 200)
        return
    }
    es := SlotSettings(enelSlot)
    SetupPlacedUnit("Enel", es.target)           ; Sky Ark if it is the first Enel, closes the panel
    Sleep(150)
    OnUnitPlaced(x, y, enelSlot, "Enel")         ; saved for the Sky Ark every 3 minutes
}

IsAlreadyPlaced(x, y) {
    for unit in successfulCoordinates {
        if (unit.x == x && unit.y == y)
            return true
    }
    return false
}

; ------------------------------------------------------------------------------
; Clicking a placed unit (12/12/2026). A hovered unit gets a bigger hitbox:
; when the mouse slid over a packed unit on its way, the click opened that
; unit instead of the wanted one (backtracking, upgrading). The mouse now
; jumps (no slide) onto the spot and clicks. Only when it is on / near a known
; unit (that unit may be hovered) does it first jump to a park point on the UI
; far from every known unit and wait for the game to drop the hover.
; ------------------------------------------------------------------------------
global UNIT_CLICK_DY    := 0     ; px from the placement point where a placed unit is clicked (-3 = 3 px above, before 18/12/2026: removed to see if it opened the wrong unit)
global UNIT_PARK_POINTS := [[400, 584], [250, 584], [560, 584], [620, 584]]   ; client: middle of the XP bar at the bottom (UI, no unit there)
global UNIT_PARK_CLEAR  := 60    ; px: park point at least this far (x and y) from every placed unit
global UNIT_HOVER_WAIT  := 60    ; ms on the park point: the game drops the hover

; hoverMs: longer wait on the park point, always parked first (a try again: the
; click before opened another unit, maybe still hovered)
; from: 1, 2, 3...: a try again, the mouse comes onto the spot from another
; side each time (user 18/12/2026: "if you came from the left, try from the
; top"...), the side with no other unit first. 0: it jumps onto it.
ClickUnit(x, y, waitMs := 0, hoverMs := 0, from := 0) {
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModeMouse
    CoordMode("Mouse", "Screen")
    try {
        MouseGetPos(&mx, &my)
        ; mouse far from every unit (UI, empty ground): nothing can be hovered,
        ; the jump below crosses nothing: no park, no wait (~70 ms saved)
        if (hoverMs || NearPlacedUnit(mx - ox, my - oy, UNIT_PARK_CLEAR)) {
            park := UNIT_PARK_POINTS[1]
            for pt in UNIT_PARK_POINTS {
                if !NearPlacedUnit(pt[1], pt[2], UNIT_PARK_CLEAR) {
                    park := pt
                    break
                }
            }
            MouseMove(ox + park[1], oy + park[2], 0)
            PictureWait(Max(UNIT_HOVER_WAIT, hoverMs))
        }
        if from {
            side := UnitApproachSide(x, y, from)
            loop UNIT_APPROACH_STEPS {
                left := UNIT_APPROACH * (1 - (A_Index - 1) / UNIT_APPROACH_STEPS)
                MouseMove(ox + Round(x + side[1] * left), oy + Round(y + side[2] * left), 0)
                Sleep(UNIT_APPROACH_WAIT)
            }
        }
    } finally {
        CoordMode("Mouse", mode)
    }
    BetterClick(x, y, , 0, 0)            ; jump onto the spot: nothing hovered on the way; no pause after
                                         ; the click (every caller waits for the unit panel)
    if waitMs
        Sleep(waitMs)
}

global UNIT_APPROACH       := 45   ; px from the spot where the mouse starts
global UNIT_APPROACH_STEPS := 5
global UNIT_APPROACH_WAIT  := 12   ; ms per step

; Side the mouse comes from at the nth try again: [-1, 0] left, [0, -1] top,
; [1, 0] right, [0, 1] bottom, the freest way (far from the other units) first
UnitApproachSide(x, y, n) {
    own := 0, ownD := 1000
    for unit in successfulCoordinates
        if ((d := Sqrt((unit.x - x) ** 2 + (unit.y + UNIT_CLICK_DY - y) ** 2)) < ownD)
            own := unit, ownD := d
    sides := []
    for s in [[-1, 0], [0, -1], [1, 0], [0, 1]] {
        free := 100
        for unit in successfulCoordinates
            if (unit != own)
                for part in [0.5, 1]
                    free := Min(free, Sqrt((unit.x - x - s[1] * UNIT_APPROACH * part) ** 2 + (unit.y + UNIT_CLICK_DY - y - s[2] * UNIT_APPROACH * part) ** 2))
        i := 1
        while (i <= sides.Length && sides[i][3] >= free)
            i++
        sides.InsertAt(i, [s[1], s[2], free])
    }
    return sides[Mod(n - 1, 4) + 1]
}

; A placed unit is within r px (x and y) of this client point
NearPlacedUnit(x, y, r) {
    for unit in successfulCoordinates {
        if (Abs(unit.x - x) <= r && Abs(unit.y - y) <= r)
            return true
    }
    return false
}

; A spot this close to one already tried is the same one (user 20/12/2026: "it
; tries again where it already tried, for the Buffers"). It had to be the same
; pixel: in the Stadium the gaps x 0.6 are rounded, 41 px from a unit and 14 +
; 28 = 42 px from its neighbour were two spots.
global SAME_SPOT       := 4      ; px, x and y (the closest spots are 14 px apart in the Stadium, 23 elsewhere)
global SPIRAL_SKIP_MAX := 40     ; spiral spots already tried skipped in a row, then one is tried again
global DEFENSE_UNIT_GAP := 12    ; px: no unit closer than this to our own decoys, towers and cannons (~16 px wide)

CoordAlreadyTested(x, y) {
    if (InStadiumCircle(x, y) || OnOwnDefense(x, y) || OnGum(x, y) || InGriffinZone(x, y))     ; no unit there: never tried
        return true
    for t in TestedCoord {
        if (Abs(x - t[1]) <= SAME_SPOT && Abs(y - t[2]) <= SAME_SPOT)
            return true
    }
    return false
}

CoordAlreadyInToTest(x, y) {
    for t in CoordToTest {
        if (Abs(x - t[1]) <= SAME_SPOT && Abs(y - t[2]) <= SAME_SPOT)
            return true
    }
    return false
}

; Adds the spots around a placed unit as next candidates.
; Big units (Farm/Fat) only get far candidates: nothing may be placed within
; BIG_UNIT_RADIUS of them (TooCloseToBigUnit).
; Never a spot under a button or out of LOTUS_BOUNDS: from unit to unit, the
; grid went up to the game's UI (user 22/12/2026).
PushCoordsGrid(startX, startY, option := "") {
    if IsHillOption(option)              ; around it is still the hill: no spot for the other units
        return
    offsets := []
    if (big := IsBigUnit(option)) {
        if !InStadiumMatch()
            offsets.Push(LOTUS_BIG_CLOSE_OFFSETS*)
        offsets.Push(LOTUS_FAR_OFFSETS_BIG*)
    } else {
        offsets.Push(LOTUS_NEAR_OFFSETS*)
        offsets.Push(LOTUS_FAR_OFFSETS*)
    }

    s := UnitGap()                       ; Stadium: half the gaps
    CheckScheduledTasks()                ; once: it was at each of the 20 spots
    for offset in offsets {
        gx := startX + Round(offset[2] * s), gy := startY + Round(offset[1] * s)
        if !UnitSpotOk(gx, gy) || CoordAlreadyTested(gx, gy) || CoordAlreadyInToTest(gx, gy)
            continue
        CoordToTest.InsertAt(1, big ? [gx, gy, "big"] : [gx, gy])      ; "big": see TakeNextCoord
    }
}
