; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Rukia.ahk - "Rukia" units (new way, asked 13/12/2026)
; ==============================================================================
; 1. Every unit of the Rukia slot is placed, then the ones of the other slots
;    (user, 27/12/2026; not when yen is short: RaiseAbilities, Placement.ahk).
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
global RUKIA_PREPARE    := 6000    ; ms: open the panel this long before the click (4000 before 26/12/2026: a neighbour opened first, 5 s late)
global RUKIA_LATE_ALERT := 500     ; ms: log an alert when the click is this late
global RUKIA_TRIES      := 3       ; ON click tries per unit (panel not opened, "Off" not seen...)
global RUKIA_RETRY_WAIT := 2000    ; ms before trying a unit again
global RUKIA_AGAIN_WAIT := 10000   ; ms: not turned ON after RUKIA_TRIES, once more after the others

global RUKIA_PLAN_AHEAD := 10000   ; ms before the first ON click: its time is fixed, away from the Buffer casts
global UNITS_APART      := 3000    ; ms at least between a Buffer cast and a Rukia click (the end of one + opening the other's panel; 314 matches simulated)
global UNITS_SHIFT_MAX  := 12000   ; ms: a chain starts at most this much later for that (else the best start found)
global rukiaStartAt := 0      ; A_TickCount fixed for the first ON click (0: not yet)

global rukiaQueue  := []      ; units waiting for their ON click, in order: {unit, ready (placed at), tries, name}
global rukiaLastOn := 0       ; A_TickCount of the last ON click of the match (0: none yet)
global rukiaToCome := 0       ; Rukias of the chain whose ability is not there yet (RaiseRukias)
global rukiaBusy   := false   ; an ON click is running (no re-entry)

; A Rukia turned ON late leaves a gap in the slow at every turn, for the whole match (user 26/12/2026:
; "big gaps"): the others are turned OFF before their next cast, then ON again RUKIA_GAP apart after it
global RUKIA_TURN       := RUKIA_CHAIN * RUKIA_GAP   ; ms: the chain comes back to the same Rukia
global RUKIA_GAP_BAD    := 2500    ; ms: a gap longer than that is mended...
global RUKIA_RAISE_MAX  := 8000    ; ms: a Rukia without her ability at her time, upgraded this long at most (then her next try)
global RUKIA_MENDS      := 6       ; ...planned this many times in a match at most
global RUKIA_STOP_WAIT  := 4000    ; ms: a cast closer than that can't be stopped any more
global rukiaOn          := []      ; the Rukias turned ON: { unit, name, tick: their ON click, off: turned OFF since, cast: their last one then }
global rukiaMends       := 0

; New match: forget the Rukias of the previous one
ResetRukia() {
    global rukiaQueue := [], rukiaLastOn := 0, rukiaBusy := false, rukiaToCome := 0, rukiaStartAt := 0, rukiaOn := [], rukiaMends := 0
}

; Places the units of a Rukia slot. Returns the number of units placed.
PlaceRukiaUnits(slot, s, lotus) {
    StartLotusSlot(lotus)
    return PlaceLotusUnits(slot, s, lotus, 0, s.count)
}

; Upgrades each Rukia of the slot to its ability and queues its ON click
RaiseRukias(slot) {
    global rukiaToCome
    units := SlotUnits(slot)
    chain := Min(units.Length, RUKIA_CHAIN)
    AddToLog("Rukia slot " slot ": " units.Length " placed, the first " chain " upgraded to their ability (21 s chain)"
        . (units.Length > chain ? ", the others are normal units" : ""))
    missed := [], rukiaToCome := chain
    for i, unit in units {
        if (i > chain)
            break
        unit.rukiaChain := true                  ; "Auto Ability" never clicks it (UseAbilityIfOff)
        CheckScheduledTasks()
        name := "Rukia " i " (slot " slot ")"
        if !RukiaToAbility(unit, name)
            missed.Push({ unit: unit, name: name, why: RukiaMissedWhy() })
        rukiaToCome--
    }
    ; its switch not seen (an attack or an enemy over it, another unit opened):
    ; once more after the others (23/12/2026: 2 matches with a Rukia never ON)
    for one in missed {
        AddToLog(one.name ": ability switch not seen (" one.why "), tried once more")
        CheckScheduledTasks()
        if !RukiaToAbility(one.unit, one.name) {
            AddToLog(one.name ": ability switch not seen (" RukiaMissedWhy() "), its auto ability will not be turned ON")
            SaveDebugCapture("RukiaNoSwitch", , true)
        }
    }
}

; Why the switch of the unit just visited was not seen (for the log)
RukiaMissedWhy() => !isAccessible ? "the unit did not open" : MaxSeen() ? "read as maxed" : "its panel has no switch"

; Upgrades a Rukia to its ability and queues its ON click. False: not seen.
RukiaToAbility(unit, name) {
    CloseOpenPanel()                             ; the panel of the one before: its "Off" was taken for this one's (26/12/2026
    WaitUntil(() => !AbilityOffSeen(), 600, 50)  ; 08:01: "ability unlocked" without an upgrade, never ON in the whole match)
    if !UpgradeUnitToAbility(unit.x, unit.y, false)
        return false
    rukiaQueue.Push({ unit: unit, ready: unit.HasOwnProp("placedAt") ? unit.placedAt : A_TickCount,
        tries: 0, name: name })
    AddToLog(name ": ability unlocked, auto ability ON in "
        . Round((RukiaDue(rukiaQueue.Length) - A_TickCount) / 1000) " s at the earliest")
    return true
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
RukiaGoesFirst(tick) => rukiaQueue.Length && !rukiaBusy && !RukiaStillOn(rukiaQueue[1]) && rukiaQueue[1].tries = 0 && RukiaDue(1) < tick

; Called by CheckScheduledTasks(): prepares the ON click of the first queued
; Rukia RUKIA_PREPARE before it is due, then clicks on time.
; inBuffer: called by Buffer.ahk between two units of its chain's stop
RukiaTick(inBuffer := false) {
    global rukiaBusy, rukiaLastOn, rukiaStartAt
    if (rukiaQueue.Length = 0 || rukiaBusy || (bufferBusy && !inBuffer) || bufferPaused)
        return
    if (!inBuffer && RukiaTurnOff())
        return
    entry := rukiaQueue[1]
    if RukiaStillOn(entry)
        return
    due := RukiaDue(1)
    if (!rukiaLastOn && !rukiaStartAt && due - A_TickCount <= RUKIA_PLAN_AHEAD) {
        offsets := []
        loop rukiaQueue.Length + rukiaToCome           ; (placed long ago: the 1st may go ON before the next ones are ready)
            offsets.Push((A_Index - 1) * RUKIA_GAP)
        due := Max(due, A_TickCount + (unitsPacked ? UNIT_PACKED_PREPARE : RUKIA_PREPARE))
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
            for i, on in rukiaOn
                if (on.unit = entry.unit) {
                    rukiaOn.RemoveAt(i)
                    break
                }
            rukiaOn.Push({ unit: entry.unit, name: entry.name, tick: clickTick, off: false, cast: clickTick })
            if !rukiaQueue.Length
                MendRukiaChain()
        } else if (++entry.tries >= RUKIA_TRIES) {
            rukiaQueue.RemoveAt(1)
            if entry.HasOwnProp("again")
                SendAlert(entry.name ": auto ability not turned ON after " 2 * RUKIA_TRIES - 1 " tries")
            else {
                ; the others first, then this one again (22-23/12/2026: 3 Rukias
                ; left Off for a whole match)
                entry.again := true, entry.tries := 1, entry.ready := A_TickCount + RUKIA_AGAIN_WAIT - RUKIA_PLACE_WAIT
                rukiaQueue.Push(entry)
                AddToLog(entry.name ": not turned ON, tried again after the others")
            }
        } else
            entry.ready := A_TickCount + RUKIA_RETRY_WAIT - RUKIA_PLACE_WAIT   ; due again in RUKIA_RETRY_WAIT
    } finally {
        rukiaBusy := false
    }
}

; All were turned ON: the turn that comes back with RUKIA_GAP between two of them, the soonest one
; possible. The ones that would cast too early for it are queued (turned OFF first: RukiaTurnOff)
MendRukiaChain() {
    global rukiaMends, rukiaQueue
    if (rukiaOn.Length != RUKIA_CHAIN)
        return
    rukiaQueue := []
    order := [], start := 0
    for on in rukiaOn {
        free := RukiaNextCast(on), at := 1
        while (at <= order.Length && order[at].free <= free)
            at++
        order.InsertAt(at, { on: on, free: free })
    }
    for i, o in order
        start := Max(start, o.free - (i - 1) * RUKIA_GAP)
    names := "", most := 0
    for i, o in order {
        wait := start + (i - 1) * RUKIA_GAP - o.free
        if (!o.on.off && (wait <= RUKIA_GAP_BAD || rukiaMends >= RUKIA_MENDS))
            continue
        rukiaQueue.Push({ unit: o.on.unit, ready: o.free + wait - RUKIA_PLACE_WAIT, tries: 0, name: o.on.name, on: o.on, stop: o.free })
        if !o.on.off
            names .= (names = "" ? "" : ", ") o.on.name, most := Max(most, wait)
    }
    if (names != "")
        rukiaMends++, AddToLog("Rukia: chain " Round(most / 1000, 1) " s out of step, set right: " names " OFF, then ON again on time")
}

; When this Rukia casts next: by itself (ON), or at the earliest (turned OFF)
RukiaNextCast(on) {
    if on.off
        return Max(on.cast + RUKIA_TURN, A_TickCount + RUKIA_PREPARE)
    turns := Max(1, Ceil((A_TickCount + RUKIA_STOP_WAIT - on.tick) / RUKIA_TURN))
    return on.tick + turns * RUKIA_TURN
}

; Queued to be set right and still ON: not to be clicked ON
RukiaStillOn(entry) => entry.HasOwnProp("on") && !entry.on.off

; The next Rukia of a chain set right still ON: turned OFF. True when something was done
RukiaTurnOff() {
    global rukiaBusy
    for i, entry in rukiaQueue {
        if !RukiaStillOn(entry)
            continue
        if (entry.stop - A_TickCount < RUKIA_STOP_WAIT // 2) {      ; too late, it casts first: planned again
            MendRukiaChain()
            return true
        }
        for tick in BufferTimes()
            if (tick - A_TickCount < BUFFER_PREPARE + UNITS_APART)
                return false
        if (!RukiaStillOn(rukiaQueue[1]) && RukiaDue(1) - A_TickCount < RUKIA_PREPARE + UNITS_APART)
            return false
        rukiaBusy := true
        try {
            why := "its switch did not move"
            off := OpenUnitPanel(entry.unit, "on", &why) && SwitchStateWithin(BUFFER_OFF_WAIT) = "on" && SetSwitch("off")
            ClickPoint(PT_CLOSE_UPGRADE)
        } finally
            rukiaBusy := false
        if !off {
            rukiaQueue.RemoveAt(i)                ; still ON: left as it is
            AddToLog(entry.name ": not turned OFF (" why "), left as it is")
            return true
        }
        entry.on.off := true
        entry.on.cast := entry.on.tick + Floor((A_TickCount - entry.on.tick) / RUKIA_TURN) * RUKIA_TURN
        if (A_TickCount >= entry.stop)            ; it cast just before
            MendRukiaChain()
        AddToLog(entry.name ": OFF for now")
        return true
    }
    return false
}

; Opens the Rukia, its switch on "Off" (OpenUnitPanel, Buffer.ahk: the right
; unit, never Enel). Only its neighbours open: another Rukia of the queue,
; placed long enough ago, takes its turn (same unit, only the times matter).
; On time at the first try only: tried again, it is late already, all the spots
; are looked at (23/12/2026 22:18: 13 s on its own spot, the time was over, the
; spots of the others were never looked at).
OpenRukiaUnit(entry, due) {
    why := "", tooLate := () => !entry.tries && A_TickCount > due + 1000
    if OpenUnitPanel(entry.unit, "off", &why)
        return true
    AddToLog(entry.name ": " why)
    for other in rukiaQueue {
        if (other = entry || other.ready + RUKIA_PLACE_WAIT > due || tooLate())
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
        if (!unit.HasOwnProp("rukiaChain") || unit = entry.unit || tooLate())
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
        UnitShot()
        return 0
    }
    if !AbilityOffSeenWithin(BUFFER_OFF_WAIT) {
        ; no switch at all: its ability is not unlocked (26/12/2026 08:02, 5 tries for nothing)
        if (!entry.HasOwnProp("raised") && UpgradeTabOpened() && !MaxSeen() && SwitchState() = "") {
            entry.raised := true
            AddToLog(entry.name ": no switch in its panel, upgraded to its ability now")
            raiseEnd := A_TickCount + RUKIA_RAISE_MAX
            loop {                               ; (one level at a time: "On" may only have been hidden)
                UpgradeUnit(entry.unit.x, entry.unit.y, 1)
                if (!isAccessible || MaxSeen() || SwitchStateWithin(BUFFER_OFF_WAIT) != "" || A_TickCount > raiseEnd)
                    break
            }
            ClickPoint(PT_CLOSE_UPGRADE)
            return 0
        }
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
    Thread("NoTimers")                           ; no timer between the wait and the click, no key either in the last 0.1 s
    try {
        WaitUntilTick(due - KEYS_WAIT)
        Critical("On")
        WaitUntilTick(due)
        clickTick := A_TickCount
        MouseClick("Left", -1, 0, , 0, , "R")    ; auto ability ON -> the ability is used
    } finally {
        Critical("Off"), Thread("NoTimers", false)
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
