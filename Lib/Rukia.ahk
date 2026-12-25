; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Rukia.ahk - "Rukia" units (new way, asked 13/12/2026)
; ==============================================================================
; 1. Every unit of the Rukia slot is placed first.
; 2. Then each one is upgraded until its ability switch shows ("Off"); the
;    switch is not clicked yet.
; 3. Then their auto ability is turned ON one by one: never before
;    RUKIA_PLACE_WAIT (42 s) after the unit was PLACED (user, 13/12/2026),
;    then RUKIA_GAP (21 s) apart for an infinite slow. The click is timed as the
;    Buffer casts: the panel is opened RUKIA_PREPARE before, the mouse waits on
;    the switch and clicks at the planned tick (not when the macro gets there).
; The ON clicks run in the background: every CheckScheduledTasks() call runs
; RukiaTick(), so placing / upgrading the other units goes on during the waits.
; Before: each Rukia was upgraded to its ability and turned ON right after its
; own placement. The general "Auto Ability" option never touches Rukia units
; (UseAbilityIfOff): only this file turns them ON.
;
; With Buffer units (user, 18/12/2026: "make sure the two don't click at the
; same time"): both take over 4 s before their click. The first clicks of a
; chain can wait, the others can't (21 s exactly / the Buffer formula): so the
; chain planned second starts a bit later, when all its clicks are UNITS_APART
; away from the other's (FreeStart). Clicks still close to each other (a try
; again, a chain restarted): the one due first goes first.
; ==============================================================================

#Requires AutoHotkey v2.0

global RUKIA_CHAIN      := 3       ; Rukias in the 21 s chain (user, 13/12/2026): the first 3 placed. The others are
                                   ; normal units (no cap on the quantity): upgraded in the upgrade phase, ability by "Auto Ability"
global RUKIA_PLACE_WAIT := 42000   ; ms: a Rukia is turned ON at least this long after it was placed (user: 42 s)
global RUKIA_GAP        := 21000   ; ms between two Rukias, clicked on time (user: 21 s exactly)
global RUKIA_PREPARE    := 4000    ; ms: open the panel this long before the click (as BUFFER_PREPARE)
global RUKIA_LATE_ALERT := 500     ; ms: log an alert when the click is this late
global RUKIA_TRIES      := 3       ; ON click tries per unit (panel not opened, "Off" not seen...)
global RUKIA_RETRY_WAIT := 2000    ; ms before trying a unit again

global RUKIA_PLAN_AHEAD := 10000   ; ms before the first ON click: its time is fixed, away from the Buffer casts
global UNITS_APART      := 3000    ; ms at least between a Buffer cast and a Rukia click (the end of one + opening the other's panel; 314 matches simulated)
global UNITS_SHIFT_MAX  := 12000   ; ms: a chain starts at most this much later for that (else the best start found)
global rukiaStartAt := 0      ; A_TickCount fixed for the first ON click (0: not yet)

global rukiaQueue  := []      ; units waiting for their ON click, in order: {unit, ready (placed at), tries, name}
global rukiaLastOn := 0       ; A_TickCount of the last ON click of the match (0: none yet)
global rukiaBusy   := false   ; an ON click is running (no re-entry)

; New match: forget the Rukias of the previous one
ResetRukia() {
    global rukiaQueue := [], rukiaLastOn := 0, rukiaBusy := false, rukiaStartAt := 0
}

; Places the units of a Rukia slot, then upgrades each to its ability and
; queues its ON click. Returns the number of units placed.
PlaceRukiaUnits(slot, s, lotus) {
    StartLotusSlot(lotus)
    placed := PlaceLotusUnits(slot, s, lotus, 0, s.count)
    units := SlotUnits(slot)
    chain := Min(units.Length, RUKIA_CHAIN)
    AddToLog("Rukia slot " slot ": " units.Length " placed, the first " chain " upgraded to their ability (21 s chain)"
        . (units.Length > chain ? ", the others are normal units" : ""))
    for i, unit in units {
        if (i > chain)
            break
        unit.rukiaChain := true                  ; "Auto Ability" never clicks it (UseAbilityIfOff)
        CheckScheduledTasks()
        name := "Rukia " i " (slot " slot ")"
        if UpgradeUnitToAbility(unit.x, unit.y, false) {
            rukiaQueue.Push({ unit: unit, ready: unit.HasOwnProp("placedAt") ? unit.placedAt : A_TickCount,
                tries: 0, name: name })
            AddToLog(name ": ability unlocked, auto ability ON in "
                . Round((RukiaDue(rukiaQueue.Length) - A_TickCount) / 1000) " s at the earliest")
        } else
            AddToLog(name ": ability switch not seen, its auto ability will not be turned ON")
    }
    return placed
}

; When the n-th queued unit may be turned ON: RUKIA_PLACE_WAIT after its
; placement (e.ready) and RUKIA_GAP after the ON click before it (the units
; before it in the queue go first)
RukiaDue(n) {
    due := rukiaLastOn ? rukiaLastOn + RUKIA_GAP : rukiaStartAt
    loop n {
        e := rukiaQueue[A_Index]
        due := Max(due, e.ready + RUKIA_PLACE_WAIT)
        if (A_Index < n)
            due += RUKIA_GAP
    }
    return due
}

; The earliest start, from "start" on, with every click (start + offsets)
; UNITS_APART or more away from the ticks in "others". None within
; UNITS_SHIFT_MAX: the start with the most room.
FreeStart(start, offsets, others) {
    best := start, bestRoom := -1
    loop UNITS_SHIFT_MAX // 250 + 1 {
        try1 := start + (A_Index - 1) * 250, room := UNITS_APART
        for offset in offsets
            for tick in others
                room := Min(room, Abs(try1 + offset - tick))
        if (room > bestRoom)
            best := try1, bestRoom := room
        if (room >= UNITS_APART)
            break
    }
    return best
}

; Ticks of the Rukia clicks to come, once their start is fixed (before that,
; the Rukias adapt to the Buffers)
RukiaTimes() {
    times := []
    if (rukiaLastOn || rukiaStartAt)
        loop rukiaQueue.Length
            times.Push(RukiaDue(A_Index))
    return times
}

; A Rukia click is due before "tick" (a Buffer cast): it goes first. Not a
; Rukia tried again: the Buffers don't wait for it.
RukiaGoesFirst(tick) => rukiaQueue.Length && !rukiaBusy && rukiaQueue[1].tries = 0 && RukiaDue(1) < tick

; Called by CheckScheduledTasks(): prepares the ON click of the first queued
; Rukia RUKIA_PREPARE before it is due, then clicks on time.
; inBuffer: called by Buffer.ahk between two units of its chain's stop
RukiaTick(inBuffer := false) {
    global rukiaBusy, rukiaLastOn, rukiaStartAt
    if (rukiaQueue.Length = 0 || rukiaBusy || (bufferBusy && !inBuffer) || bufferPaused)
        return
    entry := rukiaQueue[1]
    due := RukiaDue(1)
    if (!rukiaLastOn && !rukiaStartAt && due - A_TickCount <= RUKIA_PLAN_AHEAD) {
        offsets := []
        loop rukiaQueue.Length
            offsets.Push((A_Index - 1) * RUKIA_GAP)
        due := Max(due, A_TickCount)
        rukiaStartAt := FreeStart(due, offsets, inBuffer ? [] : BufferTimes())
        if (rukiaStartAt > due)
            AddToLog("Rukia: 1st auto ability ON " Round((rukiaStartAt - due) / 1000, 1) " s later, away from the Buffer casts")
        due := rukiaStartAt
    }
    if (due - A_TickCount > (unitsPacked ? UNIT_PACKED_PREPARE : RUKIA_PREPARE))
        return
    ; a Buffer cast comes before it (or close to a click tried again): Buffer first
    if !inBuffer {
        for tick in BufferTimes()
            if (tick <= due || (entry.tries && tick - due < UNITS_APART))
                return
    }
    rukiaBusy := true
    try {
        if (clickTick := RukiaAutoOn(entry, due)) {
            rukiaLastOn := clickTick
            rukiaQueue.RemoveAt(1)
        } else if (++entry.tries >= RUKIA_TRIES) {
            SendAlert(entry.name ": auto ability not turned ON after " RUKIA_TRIES " tries")
            rukiaQueue.RemoveAt(1)
        } else
            entry.ready := A_TickCount + RUKIA_RETRY_WAIT - RUKIA_PLACE_WAIT   ; due again in RUKIA_RETRY_WAIT
    } finally {
        rukiaBusy := false
    }
}

; Opens the Rukia, its switch on "Off" (OpenUnitPanel, Buffer.ahk: the right
; unit, never Enel). Only its neighbours open: another Rukia of the queue,
; placed long enough ago, takes its turn (same unit, only the times matter).
OpenRukiaUnit(entry, due) {
    why := ""
    if OpenUnitPanel(entry.unit, "off", &why)
        return true
    AddToLog(entry.name ": " why)
    for other in rukiaQueue {
        if (other = entry || other.ready + RUKIA_PLACE_WAIT > due || A_TickCount > due + 1000)
            continue
        if !OpenUnitPanel(other.unit, "off")
            continue
        if (SwitchState() != "off") {
            ClickPoint(PT_CLOSE_UPGRADE)
            continue
        }
        AddToLog(other.name " turned ON now instead of " entry.name)
        unit := entry.unit, entry.unit := other.unit, other.unit := unit
        return true
    }
    ; the click for a Rukia already ON may have opened this one: look on its spot
    for unit in successfulCoordinates {
        if (!unit.HasOwnProp("rukiaChain") || unit = entry.unit || A_TickCount > due + 1000)
            continue
        queued := false
        for other in rukiaQueue
            queued := queued || other.unit = unit
        if (queued || !OpenUnitPanel(unit, "off"))
            continue
        if (SwitchState() = "off") {
            AddToLog(entry.name ": found still Off on the spot of another Rukia")
            entry.unit := unit
            return true
        }
        ClickPoint(PT_CLOSE_UPGRADE)
    }
    return false
}

; Opens the unit, waits on its "Off" switch and clicks it at "due" (A_TickCount;
; auto ability ON = the ability is used), as ActivateBufferUnit (Buffer.ahk).
; Never clicked when "Off" is not seen: the switch may already be ON, a click
; would turn it OFF. Returns the click time, 0 on failure.
RukiaAutoOn(entry, due) {
    lead := due - A_TickCount                    ; time left when the macro got here
    if !OpenRukiaUnit(entry, due) {
        SaveDebugCapture("UnitNotOpened")
        return 0
    }
    if !AbilityOffSeenWithin(BUFFER_OFF_WAIT) {
        AddToLog(entry.name ": 'Off' not seen (already ON or hidden), switch not clicked")
        ClickPoint(PT_CLOSE_UPGRADE)
        return 0
    }
    ready := due - A_TickCount                   ; time left once the panel is open
    ; Mouse on the switch BEFORE the time: at the time only the click is left
    pt := AbilityPt()                            ; moved in the Stadium
    MouseMove(pt[1], pt[2], 0)
    Sleep(10)
    MouseMove(1, 0, 0, "R")                      ; Roblox needs a hover move before a click
    Critical("On")                               ; no timer / GUI event between the wait and the click
    try {
        WaitUntilTick(due)
        clickTick := A_TickCount
        MouseClick("Left", -1, 0, , 0, , "R")    ; auto ability ON -> the ability is used
    } finally {
        Critical("Off")
    }
    late := clickTick - due
    Sleep(150)
    ok := WaitUntil(() => !AbilityOffSeen(), 400, 50)
    ClickPoint(PT_CLOSE_UPGRADE)
    AddToLog(Format("{}: auto ability {} ({} ms late; {} ms left on arrival, {} ms once the panel was open)",
        entry.name, ok ? "ON" : "NOT turned ON ('Off' still seen)", late, lead, ready))
    if (ok && late > RUKIA_LATE_ALERT)
        SendAlert(entry.name " turned ON " late " ms late. The slow chain may have a gap.")
    return ok ? clickTick : 0
}
