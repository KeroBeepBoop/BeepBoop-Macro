; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Fusion.ahk - Vego + Carrot = one unit (options "Vego" and "Carrot")
; ==============================================================================
; Vego stands on the ground, Carrot on a hill only (Hill.ahk). When both are maxed
; and in range of each other, "Fusion" (the ability button of their panel) makes one
; new unit of them. It stands in Vego's place, on the ground, and has its own levels
; ("Fused Hero", seen in a match of the user on 23/12/2026).
; - Placement: each in the turn of his slot, Vego in the middle as any other unit. They
;   are in range from any hill of the screen once maxed (35.9 and 40.2).
; - FusionTick(), between two units: as soon as a Carrot and a Vego are maxed, Fusion
;   is clicked on Carrot, then on Vego if nothing came of it. The new unit is upgraded
;   at once, with no Max Upg.
; - Nothing came of it on both: tried again later, for the whole match.
; ==============================================================================

#Requires AutoHotkey v2.0

global FUSION_PANEL_WAIT := 800      ; ms: the ability button of a panel that just opened
global FUSION_WAIT       := 9000     ; ms at most for the new unit after the click
global FUSION_REOPEN     := 1500     ; ms: the panel closed meanwhile, the new unit is looked for
global FUSION_RETRY      := 15000    ; ms between two tries...
global FUSION_RETRY_LATE := 60000    ; ...and from the FUSION_TRIES-th one on
global FUSION_TRIES      := 5
global FUSION_CLICK_ROOM := 12000    ; ms: no try with a Buffer / Rukia click due this soon

; This match: next: not before, tries: in a row for nothing, shots: pictures taken,
; done: units made
global fusion := { next: 0, tries: 0, shots: 0, done: 0 }

ResetFusion() {
    global fusion := { next: 0, tries: 0, shots: 0, done: 0 }
    vego := SlotWithOption("Vego"), carrot := SlotWithOption("Carrot")
    if (!vego && !carrot)
        return
    if (!vego || !carrot)
        AddToLog("Fusion: " (vego ? "no slot with the option Carrot" : "no slot with the option Vego") ", played as a normal unit")
    else if (SlotSettings(vego).levelCap || SlotSettings(carrot).levelCap)
        AddToLog("Fusion: Max Upg must be " Chr(34) "max" Chr(34) " for Vego and Carrot, else they can't merge")
}

; ==============================================================================
; Fusion
; ==============================================================================

; At a safe moment (UnitEvents, Upgrade.ahk)
FusionTick() {
    static busy := false
    if (busy || A_TickCount < fusion.next || !SlotWithOption("Vego") || !SlotWithOption("Carrot"))
        return
    if (!IsObject(pair := FusionPair()) || UnitClickDueWithin(FUSION_CLICK_ROOM))
        return
    busy := true
    try {
        if IsObject(unit := TryFusion(pair[1], pair[2]))
            fusion.tries := 0, UpgradeFused(unit)
        else if (++fusion.tries = FUSION_TRIES)
            SendAlert("Vego and Carrot did not merge after " FUSION_TRIES " tries (out of range of each other?). Tried again every " FUSION_RETRY_LATE // 1000 " s.", true)
    } finally
        busy := false, fusion.next := A_TickCount + (fusion.tries < FUSION_TRIES ? FUSION_RETRY : FUSION_RETRY_LATE)
}

; [Carrot, Vego]: the two maxed ones closest to each other, 0 when there are none
FusionPair() {
    best := 0, bestD := 0
    for carrot in maxedCoordinates {
        if (UnitOption(carrot) != "Carrot" || SlotSettings(carrot.slot).levelCap)
            continue
        for vego in maxedCoordinates {
            if (UnitOption(vego) != "Vego" || SlotSettings(vego.slot).levelCap)
                continue
            d := (carrot.x - vego.x) ** 2 + (carrot.y - vego.y) ** 2
            if (!best || d < bestD)
                best := [carrot, vego], bestD := d
        }
    }
    return best
}

; One try, on Carrot then on Vego. Returns the new unit, 0 when nothing came of it.
TryFusion(carrot, vego) {
    AddToLog("Vego and Carrot are maxed: fusion")
    for unit in [carrot, vego] {
        if !FusionPanel(unit) {
            if (unit = carrot && FusedThere(vego))         ; he is gone: merged already (the game's auto ability)
                return MergedInto(carrot, vego)
            continue
        }
        if !MaxSeen() {                                    ; left before its max
            MaxingUnit(unit, UnitOption(unit))
            if (!isAccessible || !FusionPanel(unit))
                continue
        }
        if !WaitUntil(AbilityKeySeen, FUSION_PANEL_WAIT, 50) {
            AddToLog("Fusion: no button in the panel of " UnitOption(unit))
            CloseOpenPanel()
            continue
        }
        FusionShot("Before")
        level := ReadUnitLevel()
        ClickPoint(SkyArkPt())
        if BecameNewUnit(vego, level)
            return MergedInto(carrot, vego)
        AddToLog("Fusion: nothing came of the click on " UnitOption(unit))
        FusionShot("Nothing")
        CloseOpenPanel()
    }
    return 0
}

; Opens the panel of this unit (cards and end of the match looked at first)
FusionPanel(unit) {
    loop 2 {
        PlacementChecks()
        if OpenUnitPanel(unit)
            return true
        if !cardSelectorOpened()
            break
    }
    return false
}

; After the click: the open panel shows the new unit (not "MAX" any more, a lower level),
; else it is looked for in Vego's place. level: the one read before the click.
BecameNewUnit(vego, level) {
    start := A_TickCount, closed := 0, isNew := () => UpgradeTabOpened() && !MaxSeen() && (now := ReadUnitLevel()) >= 0 && now != level
    while (A_TickCount - start < FUSION_WAIT) {
        SleepWithBufferTick(200)
        if UpgradeTabOpened() {
            closed := 0
            if (isNew() && !WaitUntil(() => !isNew(), 400, 100))          ; it stays so
                return true
        } else if !closed
            closed := A_TickCount
        else if (A_TickCount - closed >= FUSION_REOPEN) {
            if FusedThere(vego)
                return true
            CloseOpenPanel(), closed := A_TickCount
        }
    }
    return FusedThere(vego)
}

; A new unit stands in Vego's place: its panel opens and is not "MAX" (left open)
FusedThere(vego) {
    vego.fused := true                       ; another name in its panel from now on (WrongUnitOpened)
    if (FusionPanel(vego) && !MaxSeen() && ReadUnitLevel() >= 0)
        return true
    vego.DeleteProp("fused")
    return false
}

; Carrot is gone, the new unit is in Vego's place, to be upgraded from its first level
MergedInto(carrot, vego) {
    for list in [successfulCoordinates, maxedCoordinates, hiddenUnits]
        ForgetUnit(carrot, list)
    MoveUnitTo(vego, vego.x, vego.y)
    vego.fused := true, fusion.done++
    AddToLog("Fusion done: new unit at X" vego.x " Y" vego.y)
    return vego
}

UpgradeFused(unit) {
    target := SlotSettings(unit.slot).target
    if (target != "First" && PRIORITY_PATTERNS.Has(target) && FusionPanel(unit))
        SetTargetPriority(target)                ; a new unit starts on First
    FusionShot("Done")
    CloseOpenPanel()
    MaxingUnit(unit, "Other")
    if isAccessible {
        AddToLog("Max upgrade reached for the new unit at X" unit.x " Y" unit.y)
        maxedCoordinates.Push(unit)
    } else
        GiveUpUnit(unit)
}

; A few pictures per match in Debug: its panels are not well known yet
FusionShot(what) {
    if (++fusion.shots <= 4)
        SaveDebugCapture("Fusion" what, , true)
}
