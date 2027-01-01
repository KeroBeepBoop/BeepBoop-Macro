; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Chrollo.ahk - Option "Chrollo" ("Lucil" in the game): steals the passive of one of your units
;
; Asked by the user on 25/12/2026 (on no wiki yet, told by the user):
; - an upgrade gives him his bookmark, only then his panel has an ability button;
; - click on this button, then on one of your units on the map: it is sacrificed and he
;   gets its passive, once in a match;
; - some units can't be stolen: the game writes an error, nothing else happens.
; So:
; - the slot to steal is chosen in the Units tab ("Chrollo steals slot", ChrolloSlot);
; - once every unit is placed (user 27/12/2026; not when yen is short: RaiseAbilities,
;   Placement.ahk) he is upgraded to level CHROLLO_LEVEL, which has
;   the button ("Phantom Tome", key E, on the user's picture of "Lucil (Bookmark)", UPG [3]);
; - as soon as a unit of that slot is there (now, or after the placements of its slot), the one
;   closest to him is eaten, then placed again and upgraded with the others;
; - what could not be done then is done at his turn in the upgrade order, or just before the turn
;   of that slot (no yen lost on a unit about to be eaten);
; - no unit of that slot on the map yet: he waits for one, the other upgrades go on;
; - refused CHROLLO_TRIES times: he stays a normal unit.
; ==============================================================================

global STEAL_SLOTS       := ["None", "1", "2", "3", "4", "5", "6"]
global CHROLLO_PICK_WAIT := 1000       ; ms at most for his panel to give way to "Select Ally"
global CHROLLO_EAT_WAIT  := 2500       ; ms at most for his panel to come back without the button
global CHROLLO_TRIES     := 3          ; clicks for nothing at most
global CHROLLO_FAILS     := 10         ; times he or the unit could not be opened at most
global CHROLLO_LATER     := 30000      ; ms before the next try when something is in the way
global CHROLLO_LEVEL     := 3          ; his level with the ability button
global CHROLLO_PLACING_WAIT := 10000   ; ms: the other slots wait no longer than that for a Buffer / Rukia click
global CHROLLO_NO_PREY   := 3000       ; ms between two looks while no unit of the slot to steal is placed
global CHROLLO_BACK_MAX  := 8          ; tries to place the eaten unit again...
global CHROLLO_ROOM      := 7000       ; ms: not with a Buffer / Rukia click due this soon
global CHROLLO_NEAR      := 60         ; px around the click: another unit may have been eaten instead (x UnitGap)
global CHROLLO_PANEL     := { x: 360, y1: 150, y2: 420 }      ; client: a unit there may be under his open panel
global CHROLLO_PAGE      := 50         ; orange points of a "Bookmark" button at least (31/12/2026: 96, "Phantom Tome" 6 at most)

; This match. from: slot to steal, turn: the time has come, asked: the unit clicked, not known yet if it was
; eaten, owed: the eaten unit to place again (0 = none), done: nothing left to do
global chrollo := NoChrollo()

NoChrollo() => { from: 0, turn: false, asked: 0, owed: 0, wasDone: false, back: 0, tries: 0, fails: 0, next: 0, done: false, shots: 0, told: false, placing: false, late: false, open: 0, two: false }

ResetChrollo() {
    global chrollo := NoChrollo()
    if !SlotWithOption("Chrollo") {
        chrollo.done := true
        return
    }
    from := chrollo.from := IsInteger(AppConfig.ChrolloSlot) ? PlacingOrder()[Integer(AppConfig.ChrolloSlot)] : 0
    if !from
        ChrolloStop("no slot to steal is chosen (Units tab), played as a normal unit")
    else if !SlotSettings(from).enabled
        ChrolloStop("slot " from " is switched off, nothing to steal")
    else if (SlotSettings(from).option = "Chrollo" || SlotSettings(from).option = "Griffin")
        ChrolloStop("a " SlotSettings(from).option " is never stolen, choose another slot")
}

ChrolloStop(text) {
    chrollo.done := true
    SendAlert("Chrollo: " text, true)
}

ChrolloShot(what) {
    if (++chrollo.shots <= 12)
        SaveDebugCapture("Chrollo" what, , true)
}

; ==============================================================================
; When
; ==============================================================================

; The turn of this slot in the upgrade order comes (0: every slot's)
ChrolloTurn(slot := 0) {
    if (chrollo.done || (slot && slot != chrollo.from && SlotSettings(slot).option != "Chrollo"))
        return
    chrollo.turn := true
    ChrolloTick()
}

; The placements of this slot are over (0: of every slot). His own: upgraded to his ability at
; once. Then he steals as soon as a unit of the other slot is on the map
ChrolloSlotPlaced(slot) {
    chrollo.placing := slot != 0
    if chrollo.done
        return
    if (slot && SlotSettings(slot).option = "Chrollo") {
        ready := 0
        for unit in SlotUnits(slot)
            ready += ReachBookmark(unit, CHROLLO_LEVEL) = 1
        if !ready {                                  ; (his Max Upg too low, or he can't be opened)
            AddToLog("Chrollo: no ability button at level " CHROLLO_LEVEL " yet, looked at again at his turn in the upgrades")
            CloseOpenPanel()
            ParkMouse()
            return
        }
        AddToLog("Chrollo: his ability is there")
        chrollo.turn := true
    }
    if !IsObject(chrollo.owed)                        ; (an eaten unit without a free spot keeps its own waits)
        chrollo.next := 0
    ChrolloTick()                                     ; (his panel is still open: the button at once)
    if UpgradeTabOpened() {
        CloseOpenPanel()
        ParkMouse()
    }
}

; At a safe moment (UnitEvents, Upgrade.ahk)
ChrolloTick() {
    static busy := false
    if (busy || chrollo.done || !chrollo.turn || A_TickCount < chrollo.next)
        return
    if (!IsObject(chrollo.owed) && !ChrolloPreyThere()) {        ; (user 26/12/2026: wait until one is placed)
        if !chrollo.told
            AddToLog("Chrollo: no unit of slot " chrollo.from " on the map yet, he waits for one")
        chrollo.told := true, chrollo.next := A_TickCount + CHROLLO_NO_PREY
        if !chrollo.placing
            chrollo.late := true
        return
    }
    busy := true
    try {
        wait := 0
        while (!wait && !chrollo.done)
            wait := IsObject(chrollo.owed) ? ChrolloGiveBack() : IsObject(unit := NextChrollo()) ? ChrolloSteals(unit) : (chrollo.done := true, 0)
        chrollo.next := A_TickCount + wait
    } finally {
        busy := false
        CloseOpenPanel()
        ParkMouse()
    }
}

; A Chrollo who has stolen nothing yet, 0 = none
NextChrollo() {
    for unit in successfulCoordinates
        if (UnitOption(unit) = "Chrollo" && !unit.HasOwnProp("stole"))
            return unit
    return 0
}

; ==============================================================================
; Stealing
; ==============================================================================

; Returns ms to wait when it can't be done now, 0 = go on
ChrolloSteals(unit) {
    if IsObject(chrollo.asked)
        return ChrolloAte(unit)
    if !IsObject(ChrolloPrey(unit, &why)) {
        if (why = "")
            return CHROLLO_LATER
        ChrolloStop(why)
        return 0
    }
    switch ReachBookmark(unit) {
        case 0: return ChrolloFailed("he can't be opened")
        case -1:
            ChrolloShot("NoButton")
            ChrolloStop("no ability button in his panel at level " (SlotSettings(unit.slot).levelCap || "max") ", nothing stolen" (SlotSettings(unit.slot).levelCap ? " (his Max Upg is too low?)" : ""))
            return 0
    }
    prey := ChrolloPrey(unit, &why)                  ; (things may have changed while the yen came)
    if !IsObject(prey)
        return why = "" ? CHROLLO_LATER : 1
    ; not taken the first time: opened to find the point that is really his. The first time
    ; his button is pressed at once (user 26/12/2026: "you can just activate ability insta")
    if PreyTries(prey) {
        PlacementChecks()
        if !OpenUnitPanel(prey) {
            prey.preyTries++
            return ChrolloFailed("the unit to steal can't be opened")
        }
        CloseOpenPanel()
    }
    start := A_TickCount
    while UnitClickDueWithin(CHROLLO_ROOM) {
        if (A_TickCount - start >= (chrollo.placing ? CHROLLO_PLACING_WAIT : CHROLLO_LATER))
            return 1000
        CheckScheduledTasks()
        SleepWithBufferTick(200)
    }
    PlacementChecks()
    if !ChrolloReady(unit) {
        WaitClearPicture()
        if (!OpenUnitPanel(unit) || PanelNameIs(unit.slot, PanelNameProfile()) = 0 || !WaitUntil(StealButtonSeen, 1000, 50)) {
            CloseOpenPanel()
            return ChrolloFailed("his button is not there any more")
        }
    }
    AddToLog("Chrollo: steals the unit of slot " prey.slot " at X" prey.x " Y" prey.y)
    ChrolloShot("Before")
    pt := BufferClickPoints(prey)[1]
    WaitUntil(() => !AbilityKeySmall(), 3000, 100)       ; it recharges: a moment, then pressed as it is
    chrollo.two := TwoAbilityKeys()
    ClickPoint(IsObject(button := StealButton()) ? button : SkyArkPt())
    WaitUntil(() => !UpgradeTabOpened(), CHROLLO_PICK_WAIT, 25)      ; "Select Ally" (no other unit may be clicked now: no Buffer tick)
    Sleep(100)
    if (UpgradeTabOpened() && UnderChrolloPanel(pt[1], pt[2])) {
        CloseOpenPanel()
        Sleep(100)
    }
    ChrolloShot("Pick")
    ClickUnit(pt[1], pt[2])
    chrollo.asked := prey
    ; the game opens his panel again, without the button ("Lucil stole ...!", 26/12/2026 00:53)
    sure := WaitUntil(() => ChrolloFed(unit), CHROLLO_EAT_WAIT, 50)
    ChrolloShot(sure ? "After" : "NotSure")
    if !sure
        SendGameKey("q"), Sleep(100)                 ; "Cancel": the next click must not give him another unit
    CloseOpenPanel()
    return ChrolloAte(unit, sure)
}

; What the click on chrollo.asked did. sure: his panel came back without the button. Else he is opened: the
; button is gone = he has eaten, whatever still opens where the eaten one was (31/12/2026: its neighbour,
; 14 px away: 6 thefts of 8 taken for a failure, he was upgraded to the max for nothing and the unit was
; not placed again)
ChrolloAte(unit, sure := false) {
    prey := chrollo.asked
    if !sure {
        PlacementChecks()
        WaitClearPicture()
        if !OpenUnitPanel(unit)
            return ChrolloFailed("he can't be opened after his click")
        left := WaitUntil(StealLeft, 1500, 50), open := UpgradeTabOpened()
        CloseOpenPanel()
        if (!left && !open)
            return ChrolloFailed("his panel was closed after his click")
        sure := !left
    }
    chrollo.asked := 0
    if sure {
        eaten := OneClickOpens(prey) ? EatenBeside(unit, prey) : prey
        unit.stole := true
        AddToLog("Chrollo: the unit of slot " eaten.slot " at X" eaten.x " Y" eaten.y " is eaten" (eaten = prey ? "" : " (not the one clicked)") ", he has its passive. It is placed again")
        chrollo.owed := eaten, chrollo.wasDone := IsMaxed(eaten), chrollo.back := 0
        ForgetEverywhere(eaten)
        return 0
    }
    prey.preyTries := PreyTries(prey) + 1
    if (++chrollo.tries < CHROLLO_TRIES) {
        AddToLog("Chrollo: the unit is still there, tried again")
        return 2000
    }
    ChrolloStop("the unit of slot " prey.slot " was not taken " CHROLLO_TRIES " times (the game refuses it?), nothing stolen")
    return 0
}

ChrolloFailed(text) {
    if (++chrollo.fails >= CHROLLO_FAILS) {
        ChrolloStop(text ", " CHROLLO_FAILS " times: nothing stolen")
        return 0
    }
    AddToLog("Chrollo: " text ", tried again later")
    return CHROLLO_LATER
}

PreyTries(unit) => unit.HasOwnProp("preyTries") ? unit.preyTries : 0

UnderChrolloPanel(x, y) => x <= CHROLLO_PANEL.x && y >= CHROLLO_PANEL.y1 && y <= CHROLLO_PANEL.y2

; The unit to steal: the least tried, out of his panel, the closest to him. 0 = none, why: the
; reason, "" = later
ChrolloPrey(unit, &why) {
    best := 0, bestD := 0, total := 0, why := ""
    if (SlotSettings(chrollo.from).option = "Rukia" && rukiaQueue.Length)       ; their clicks are not done yet
        return 0
    for u in SlotUnits(chrollo.from) {
        if (u.HasOwnProp("food") || u.HasOwnProp("fused"))
            continue
        total++
        if InBufferChain(u)
            continue
        d := Sqrt((u.x - unit.x) ** 2 + (u.y - unit.y) ** 2) + 1000 * UnderChrolloPanel(u.x, u.y) + 3000 * PreyTries(u)
        if (!best || d < bestD)
            best := u, bestD := d
    }
    if !best
        why := total ? "the units of slot " chrollo.from " are the 4 of the buff chain, none is stolen" : ""
    return best
}

ChrolloPreyThere() {
    for u in SlotUnits(chrollo.from)
        if !(u.HasOwnProp("food") || u.HasOwnProp("fused"))
            return true
    return false
}

InBufferChain(unit) => unit.HasOwnProp("chained")          ; (StartBufferChain: also once the chain runs by itself)

; The point of his "Phantom Tome" button, 0 = not there. Drawn smaller: it recharges, or no known
; reason (26/12/2026 10:24: taken for "no button", upgraded to the max first: 4 minutes lost). At a
; high level "Bookmark" is under it: the upper one
StealButton() {
    if TwoAbilityKeys()
        return [SkyArkPt()[1], SkyArkPt()[2] + ABILITY_TWO_DY[1]]
    return (AbilityKeySeen() || AbilityKeySmall()) && !OnlyBookmark() ? SkyArkPt() : 0
}

; The only button is "Bookmark" (an orange page): he has stolen. It copies a unit of another player, never
; ours (31/12/2026 20:35: pressed, refused by the game)
OnlyBookmark(dx := 0, dy := 0, shot := true) {
    pt := SkyArkPt(), n := 0
    for c in GridColors(pt[1] - 22, pt[2] - 22, 23, 23, 2, dx, dy, shot) {
        r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        n += r >= 170 && g >= 70 && g <= 185 && b <= 90 && r - b >= 100
    }
    return n >= CHROLLO_PAGE
}
StealButtonSeen() => IsObject(StealButton())

; His own panel is open with his button, left so by ReachBookmark
ChrolloReady(unit) => chrollo.open = unit && UpgradeTabOpened() && StealButtonSeen() && PanelNameIs(unit.slot, PanelNameProfile()) != 0

; "Phantom Tome" is still in his panel (once used, "Bookmark" may stay alone)
StealLeft() => chrollo.two ? TwoAbilityKeys() : StealButtonSeen()

; His panel (his name) without the button, twice: he has stolen
ChrolloFed(unit) {
    loop 2 {
        if (!UpgradeTabOpened() || StealLeft() || PanelNameIs(unit.slot, PanelNameProfile()) != 1)
            return false
        Sleep(150)
    }
    return true
}

; One click where this unit was: does a unit of its slot open? (StillThere tries for seconds)
OneClickOpens(unit) {
    pt := BufferClickPoints(unit)[1]
    ClickUnit(pt[1], pt[2])
    if !WaitUntil(UpgradeTabOpened, 500, 25)
        return false
    there := PanelNameIs(unit.slot, PanelNameProfile()) != 0
    CloseOpenPanel()
    return there
}

; Upgrades him until his ability button is there: CHROLLO_LEVEL levels at once, then (no button
; there, and not only upTo asked) one at a time. 1 = his panel is open with it, 0 = he can't be
; opened, -1 = max level (or his Max Upg, or the level upTo) without it
ReachBookmark(unit, upTo := 0) {
    global unitInHand
    if ChrolloReady(unit)
        return 1
    chrollo.open := 0
    PlacementChecks()
    WaitClearPicture()
    if (OpenUnitPanel(unit) && WaitUntil(StealButtonSeen, (level := ReadUnitLevel()) >= 0 && level < CHROLLO_LEVEL ? 1 : 600, 50)) {
        chrollo.open := unit
        return 1
    }
    AddToLog("Chrollo: upgraded until he has his bookmark")
    before := unitInHand, unitInHand := unit, cap := SlotSettings(unit.slot).levelCap
    first := cap ? Min(cap, CHROLLO_LEVEL) : CHROLLO_LEVEL, further := false
    try {
        loop {
            CheckScheduledTasks()
            UnitEvents()
            capped := UpgradeUnit(unit.x, unit.y, further ? 1 : CHROLLO_LEVEL, further ? cap : first)
            if !isAccessible
                return 0
            atMax := capped || IsMaxUpgrade()
            if WaitUntil(StealButtonSeen, atMax ? 2000 : 300, 50) {
                chrollo.open := unit
                return 1
            }
            if (atMax && UpgradeTabOpened() && !TimeStopped()) {
                if (upTo || further || cap = first || IsMaxUpgrade())
                    return -1
                further := true
            }
            CheckUpgradeMahoraga()
            if cardSelectorOpened()
                cardSelector()
            EndMatchIfOver()
            Sleep(100)
            Reconnect()
        }
    } finally
        unitInHand := before
}

; He has eaten, and a unit opens where he clicked: the one beside it that is not there any more, none = the
; one clicked
EatenBeside(unit, prey) {
    near := []
    for u in successfulCoordinates {
        if (u = unit || u = prey || (d := (u.x - prey.x) ** 2 + (u.y - prey.y) ** 2) > (CHROLLO_NEAR * UnitGap()) ** 2 || IsHidden(u))
            continue
        at := 1
        while (at <= near.Length && near[at][2] <= d)
            at++
        near.InsertAt(at, [u, d])
    }
    for u in near
        if (A_Index <= 4 && !StillThere(u[1]))
            return u[1]
    return prey
}

IsHidden(unit) {
    for u in hiddenUnits
        if (u = unit)
            return true
    return false
}

; ==============================================================================
; The eaten unit is placed again
; ==============================================================================

; Returns ms to wait when it could not be placed, 0 = done
ChrolloGiveBack() {
    unit := chrollo.owed, late := chrollo.back > 0
    CloseOpenPanel()
    spot := ReplaceUnit(unit.slot, unit.x, unit.y)
    if !IsObject(spot) {
        if (++chrollo.back < CHROLLO_BACK_MAX) {
            AddToLog("Chrollo: the eaten unit could not be placed again (money, placement limit or no free spot), tried again later")
            return CHROLLO_LATER
        }
        chrollo.owed := 0
        SendAlert("Chrollo: the unit of slot " unit.slot " he ate could not be placed again", true)
        return 0
    }
    MoveUnitTo(unit, spot[1], spot[2])
    for name in ["meguminCast", "rukiaChain", "preyTries", "again"]
        if unit.HasOwnProp(name)
            unit.DeleteProp(name)
    if (unit = enel.unit)
        enel.x := unit.x, enel.y := unit.y
    successfulCoordinates.Push(unit), chrollo.owed := 0
    AddToLog("Chrollo: the unit of slot " unit.slot " is back at X" unit.x " Y" unit.y)
    s := SlotSettings(unit.slot), option := UnitOption(unit)
    if (option = "Farm" || option = "Auto")
        ToggleAutoUpgrade(unit.x, unit.y)
    if (!late && !chrollo.wasDone && !chrollo.late)  ; its turn in the upgrade order is still to come (late: placed during the upgrades, its turn may be over)
        return 0
    MaxingUnit(unit, option, s.levelCap)
    if isAccessible {
        AddToLog("Max upgrade reached for: X" unit.x " Y" unit.y)
        maxedCoordinates.Push(unit)
    } else
        GiveUpUnit(unit)
    return 0
}
