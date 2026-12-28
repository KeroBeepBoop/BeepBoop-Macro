; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Buffer.ahk - "Buffer" units: infinite buff with 4 units (e.g. Erwin)
; ==============================================================================
; Facts (AA wiki + tests in game):
;   - one buff lasts D = 30 s; a unit that casts while buffed gives a stronger
;     buff (up to 100 %). A unit must cast again only after the previous buff
;     of its pair has ended ("as soon as the 30 % disappears").
;   - cooldown C = 60 s x (1 + SPA curse / 100)  (the +SPA curse changes it).
;
; Formula (2 pairs: units 1/3 and 2/4, each pair alternates):
;   P  = C with auto ability (the game recasts every C)
;        max(C + slack, 2 x (D + 0.5 s)) when the macro casts itself
;   (with auto ability the curse must give C >= 61 s, i.e. >= 1.7 %)
;   h  = P / 2                               1st -> 3rd and 2nd -> 4th
;   d  = max(4 s, h - D + 2 s)               1st -> 2nd
;   unit 1: t0 + k.P   unit 2: t0 + d + k.P   unit 3: t0 + h + k.P   unit 4: t0 + d + h + k.P
; h = P/2 puts every cast in the MIDDLE of what is allowed: after the end of the
; previous buff of its pair (margin h - D) and while the other pair's buff is
; still on it (margin d + D - h >= 2 s), so small delays don't break the chain.
;
; Why it broke after a while: with auto ability ON, the game recasts every
; unit C after ITS previous cast, plus a little lag each time; the lags add up
; and the casts slowly drift out of the old 0.5 s margins. The formula above
; gives ~2 s of margin on each side. BUFFER_MANAGED := true would make the
; macro cast every time itself on a fixed clock (auto ON then OFF at once).
;
; During the waits the macro goes on placing / upgrading: every
; CheckScheduledTasks() call runs BufferTick(), which takes over
; BUFFER_PREPARE ms before a cast, opens the unit and clicks on time.
; The general "Auto Ability" option never touches Buffer units (UseAbilityIfOff).
; ==============================================================================

#Requires AutoHotkey v2.0

global BUFFER_UNITS         := 4
global BUFFER_BUFF_TIME     := 30000   ; one buff lasts 30 s (animation included)
global BUFFER_AFTER_END     := 500     ; cast this long after the previous buff ended (tested: 30.5 s)
global BUFFER_BASE_COOLDOWN := 60000   ; ability cooldown without curse
global BUFFER_COOLDOWN_SLACK := 1000   ; cast this long after the cooldown is over (must be ready)
global BUFFER_MIN_SECOND    := 4000    ; 1st -> 2nd at least (tested: 4 s)
global BUFFER_CAST_MARGIN   := 2000    ; the other pair's buff must still last this long
global BUFFER_MANAGED       := false   ; false: auto ability after the 1st round / true: the macro casts every time
global BUFFER_PREPARE       := 4000    ; stop other work this long before a cast (ms): longer than
                                       ; one placement / upgrade step + opening the panel
global BUFFER_FIRST_LEAD    := 1500    ; 1st cast this long after the chain starts (time to open the panel)
global BUFFER_LATE_ALERT    := 500     ; alert when a cast is this late (ms)
global BUFFER_PANEL_WAIT    := 600     ; wait this long for the unit panel to open (ms)
global BUFFER_OFF_WAIT      := 300     ; then this long for its "Off" switch (ms)
global BUFFER_OPEN_TRIES    := 10      ; clicks to open a unit panel (same point if nothing opened, another one after Enel)
global BUFFER_ENEL_STEPS    := [6, 12] ; click opened Enel: try this far (px) from the unit, away from Enel
global BUFFER_RING_OFFSETS  := [[0, -10], [0, 8], [-10, 0], [10, 0], [-8, -8], [8, -8], [-7, 7], [7, 7],
                               [0, -14], [0, 13], [-14, 0], [14, 0], [-10, -10], [10, -10], [-10, 10], [10, 10]]   ; then around the unit
global BUFFER_MISSES        := 4       ; clicks with nothing opened: given up (twice its spot, then 2 other points)
global UNIT_WRONG_TRIES     := 6       ; points of a unit tried when they open its neighbour
global UNIT_BODY_R          := 10.5    ; px from its spot: a click there is on the unit itself
global UNIT_HOVER_RETRY     := 150     ; ms on the park point before clicking again: the neighbour must not stay hovered
global UNIT_PACKED_PREPARE  := 7000    ; ms: BUFFER_PREPARE / RUKIA_PREPARE once a neighbour opened in this match (more points to try)
global unitsPacked          := false   ; a click on a unit opened its neighbour in this match
global BUFFER_NOCAST_WAIT   := 3000    ; ms: the chain starts again this soon when none of its units was cast yet
global BUFFER_MISS_MAX      := 5       ; a unit not cast: tried again at its time of the next rounds, this many times at most
global BUFFER_MAX_RESTARTS  := 3       ; missed chain: restarted at most this many times in a row (then stopped)
global BUFFER_UNLOCK_UPGRADES := 0    ; no "Off" seen: upgrade at most this many times (0 = never: the switch is clicked anyway)

global BUFFER_CHECK_WAIT    := 1500    ; ms after the last cast: every unit opened again, is its switch really ON?
global BUFFER_CHECK_ROOM    := 9000    ; ms: no other timed click due this soon (4 units to open)
global BUFFER_CHECK_MAX     := 3       ; checks of a chain at most
global bufferChains := []          ; running chains
global bufferChecks := []          ; chains cast, to look at (BufferCheckTick)
global bufferBusy := false         ; a cast is running (no re-entry)
global bufferPaused := false       ; card picker on screen: don't click units

; Timing for a SPA curse (%): { cooldown, period, second (1st->2nd), half (1st->3rd) } in ms
BufferTiming(curse) {
    cooldown := Round(BUFFER_BASE_COOLDOWN * (1 + curse / 100))
    period := BUFFER_MANAGED ? Max(cooldown + BUFFER_COOLDOWN_SLACK, 2 * (BUFFER_BUFF_TIME + BUFFER_AFTER_END))
                             : cooldown      ; auto ability: the game recasts every cooldown
    half := period // 2
    second := Max(BUFFER_MIN_SECOND, half - BUFFER_BUFF_TIME + BUFFER_CAST_MARGIN)
    second := Min(second, BUFFER_BUFF_TIME - BUFFER_CAST_MARGIN)
    return { cooldown: cooldown, period: period, second: second, half: half }
}

BufferTimingText(curse) {
    t := BufferTiming(curse)
    return Format("every {:.1f} s · 2nd +{:.1f} · 3rd +{:.1f} · 4th +{:.1f}",
                  t.period / 1000, t.second / 1000, t.half / 1000, (t.second + t.half) / 1000)
}

; Units of a slot, in placement order
SlotUnits(slot) {
    units := []
    for unit in successfulCoordinates {
        if (unit.slot = slot)
            units.Push(unit)
    }
    return units
}

; SPA curse (%) of a Buffer slot: the second Buffer slot has its own (one physical and
; one magic buffer, user 25/12/2026; before, one curse for both)
BufferCurse(slot) {
    slots := SlotsOf("Buffer")
    return slots.Length >= 2 && slots[1] != slot ? AppConfig.BuffCurse2 : AppConfig.BuffCurse
}

; New match: forget the chains of the previous one
ResetBufferChains() {
    global bufferChains := [], bufferChecks := [], bufferBusy := false, bufferPaused := false, unitsPacked := false
}

; Places the units of a Buffer slot and starts the buff chain.
; Returns the number of units placed.
PlaceBufferUnits(slot, s, lotus) {
    if (s.count < BUFFER_UNITS && GriffinEats()) {         ; no chain with these: Griffin's food, placed beside him later (Griffin.ahk)
        AddToLog("Buffer slot " slot ": quantity under " BUFFER_UNITS ", kept for Griffin")
        return 0
    }
    StartLotusSlot(lotus)
    PlaceLotusUnits(slot, s, lotus, 0, Min(s.count, BUFFER_UNITS), true)   ; the 4 side by side (one start point)
    ; Count the units really placed: PlaceLotusUnits() returns the target when
    ; the placement limit is hit ("infinite placement"), even with fewer units.
    ; Padding the list to 4 then left empty items ("Item has no value" crash).
    units := SlotUnits(slot)
    if (s.count < BUFFER_UNITS) {
        SendAlert("Buffer slot " slot ": quantity must be " BUFFER_UNITS " or more. No buff chain.")
    } else if (units.Length < BUFFER_UNITS) {
        SendAlert("Buffer slot " slot ": only " units.Length " units placed. No buff chain.", true)
    } else {
        units.Length := BUFFER_UNITS
        StartBufferChain(slot, units)
    }
    if GriffinEats()                                        ; the others are for him
        return SlotUnits(slot).Length
    return PlaceLotusUnits(slot, s, lotus, SlotUnits(slot).Length, s.count)   ; units after the 4th
}

StartBufferChain(slot, units) {
    curse := BufferCurse(slot), t := BufferTiming(curse)
    AddToLog(Format("Buffer slot {}: curse {:.1f}% -> cooldown {:.2f} s, {}", slot, curse,
                    t.cooldown / 1000, BufferTimingText(curse)))
    if (!BUFFER_MANAGED && t.cooldown < 2 * (BUFFER_BUFF_TIME + BUFFER_AFTER_END))
        SendAlert(Format("Buffer slot {}: a {:.1f}% SPA curse is too low for auto ability "
            . "(cooldown {:.1f} s < 61 s): the chain will break. A curse of 1.7% or more is needed.",
            slot, curse, t.cooldown / 1000))
    ; The 1st cast is planned too (not "now"): opening its panel used to make
    ; it ~700 ms late, which shifted every other cast of the chain.
    for unit in units
        unit.chained := true          ; for the whole match: the chain leaves bufferChains once it runs by itself
    chain := { slot: slot, units: units, timing: t, round: 1, next: [], lastClick: [], restarts: 0, missed: 0, turns: [0, 0, 0, 0], checks: 0 }
    PlanBufferRound(chain, A_TickCount + BUFFER_FIRST_LEAD)
    bufferChains.Push(chain)
    RunDueBufferActivations()     ; 1st at once (start is within BUFFER_PREPARE)
}

; Plans the 4 casts of a round from "start" (A_TickCount), a bit later when
; they would be too close to the Rukia clicks already fixed (Rukia.ahk) or to
; the casts of another Buffer slot
PlanBufferRound(chain, start) {
    t := chain.timing, offsets := [0, t.second, t.half, t.second + t.half], others := RukiaTimes()
    for tick in BufferTimes(chain)
        others.Push(tick)
    from := FreeStart(start, offsets, others)
    if (from > start)
        AddToLog("Buffer slot " chain.slot ": chain " Round((from - start) / 1000, 1) " s later, away from the "
            . (bufferChains.Length ? "other timed clicks" : "Rukia clicks"))
    chain.next := [], chain.lastClick := []
    for offset in offsets
        chain.next.Push(from + offset), chain.lastClick.Push(0)
}

; Ticks of all the Buffer casts planned (those of the chain "but" left out)
BufferTimes(but := 0) {
    times := []
    for chain in bufferChains {
        if (chain = but)
            continue
        for tick in chain.next {
            if !tick
                continue
            times.Push(tick)
            if BUFFER_MANAGED
                times.Push(tick + chain.timing.period)
        }
    }
    return times
}

; The chain missed (a unit did not cast, or cast too late to keep the buff):
; auto ability OFF on every Buffer unit, then the whole chain again once every
; cooldown is over (cooldown + slack from now: the last cast was before now,
; and every buff, 30 s, is over by then). Before, the chain simply stopped.
; At most BUFFER_MAX_RESTARTS times in a row, then it stops.
; Returns false (the caller stops casting this chain for now).
RestartBufferChain(chain, why) {
    chain.restarts++
    if (chain.restarts > BUFFER_MAX_RESTARTS) {
        SendAlert("Buffer slot " chain.slot ": buff chain missed (" why ") after " BUFFER_MAX_RESTARTS
            " restarts. Buff chain stopped.", true)
        loop BUFFER_UNITS
            chain.next[A_Index] := 0
        return false
    }
    wait := ChainNotCast(chain) ? BUFFER_NOCAST_WAIT : chain.timing.cooldown + BUFFER_COOLDOWN_SLACK
    SendAlert(Format("Buffer slot {}: buff chain missed ({}). Auto abilities OFF, chain restarted in {:.0f} s "
        . "(restart {}/{}).", chain.slot, why, wait / 1000, chain.restarts, BUFFER_MAX_RESTARTS), true)
    if !BUFFER_MANAGED            ; managed: every unit is already OFF after its cast
        BufferAutoOff(chain)
    PlanBufferRound(chain, A_TickCount + wait)
    return false
}

; None of the chain's units was cast in this round (nothing to wait for)
ChainNotCast(chain) {
    for tick in chain.lastClick
        if tick
            return false
    return true
}

; Turns OFF the auto ability of the chain units the macro turned ON (cast in
; this round). The others were never cast: still OFF, never clicked (a click
; would turn it ON = a cast). One click only: the unit is known to be ON, a
; 2nd click (when the "Off" is hidden by the position arrow) would turn it ON again.
BufferAutoOff(chain) {
    for index, unit in chain.units {
        RukiaTick(true)                  ; a Rukia click due during these clicks: on time
        if !chain.lastClick[index]
            continue
        why := ""
        if !OpenUnitPanel(unit, "on", &why) {
            AddToLog("Buffer unit " index ": not turned OFF (" why ")")
            continue
        }
        AddToLog("Buffer unit " index ": auto ability " (SetSwitch("off") ? "OFF" : "still ON after 2 clicks"))
        ClickPoint(PT_CLOSE_UPGRADE)
    }
}

; Called by CheckScheduledTasks(): runs the casts that are due soon
BufferTick() {
    if (bufferChains.Length > 0 && !bufferBusy && !bufferPaused)
        RunDueBufferActivations()
    if (bufferChecks.Length && !bufferBusy && !bufferPaused)
        BufferCheckTick()
}

; User 27/12/2026: "it says the buff chain is done but one of them was not clicked": the cast was
; believed when the "Off" was no longer read. Once the 4 are cast, each is opened again and its switch
; read; one still OFF is cast at its own time of a next round, then they are looked at again.
BufferCheckTick() {
    global bufferBusy
    chain := bufferChecks[1]
    if (A_TickCount < chain.checkAt || UnitClickDueWithin(BUFFER_CHECK_ROOM) || TimeStopped())
        return
    bufferChecks.RemoveAt(1), chain.checks++
    if CardBannerSeen() || MatchEndSeen()
        return
    bufferBusy := true, off := "", unread := "", ons := 0
    try {
        for index, unit in chain.units {
            why := "", state := ""
            if (!UnitClickDueWithin(2500) && OpenUnitPanel(unit, "", &why)) {
                Sleep(120)                          ; the panel just opened
                state := SwitchStateWithin(500)
            }
            ClickPoint(PT_CLOSE_UPGRADE)
            if (state = "on")
                ons++
            else if (state = "off") {
                period := chain.timing.period, next := (chain.turns[index] ? chain.turns[index] : A_TickCount) + period
                while (next - A_TickCount < UNIT_PACKED_PREPARE)
                    next += period
                chain.next[index] := next, chain.lastClick[index] := 0
                off .= " " index, AddToLog("Buffer unit " index ": still OFF, not cast. Again at its time (" Round((next - A_TickCount) / 1000) " s)")
            } else
                unread .= " " index
        }
    } finally {
        bufferBusy := false
    }
    if (off != "") {
        bufferChains.Push(chain)
        return
    }
    AddToLog("Buffer slot " chain.slot ": checked, " ons " of " chain.units.Length " ON" (unread != "" ? " (not read:" unread ")" : ""))
    if (unread != "" && chain.checks < BUFFER_CHECK_MAX)
        chain.checkAt := A_TickCount + 15000, bufferChecks.Push(chain)
}

; (two chains: always the cast that comes first)
RunDueBufferActivations() {
    global bufferBusy := true
    try {
        loop {
            chain := 0, i := bufferChains.Length
            while (i >= 1) {
                c := bufferChains[i]
                if !(at := NextBufferCast(c))
                    bufferChains.RemoveAt(i)     ; over
                else if (!chain || c.next[at] <= chain.next[index])
                    chain := c, index := at
                i--
            }
            if (!chain || chain.next[index] - A_TickCount > (unitsPacked ? UNIT_PACKED_PREPARE : BUFFER_PREPARE))
                break
            if RukiaGoesFirst(chain.next[index])
                break                            ; RukiaTick() runs next, then this cast
            if !CastBufferUnit(chain, index)
                break                            ; missed: planned again, seen at the next call
        }
    } finally {
        bufferBusy := false
    }
}

; Index of the unit that casts first, 0 when the chain is over
NextBufferCast(chain) {
    best := 0
    for index, tick in chain.next {
        if (tick && (!best || tick < chain.next[best]))
            best := index
    }
    return best
}

; One cast of one unit, then plans its next one. False if the chain stopped.
CastBufferUnit(chain, index) {
    turn := chain.next[index], first := ChainNotCast(chain)
    clickTick := ActivateBufferUnit(chain, turn, index, BUFFER_MANAGED)
    if !clickTick {
        if (first || BUFFER_MANAGED)
            return RestartBufferChain(chain, "unit " index " did not cast")
        ; The others go on (their auto ability is ON): turning them all OFF and
        ; starting again did not open this one. It joins them at its time of
        ; the next round (the game recasts the others every period).
        if (++chain.missed > BUFFER_MISS_MAX) {
            chain.next[index] := 0
            SendAlert("Buffer slot " chain.slot ": unit " index " could not be opened, the others go on without it.", true)
        } else {
            chain.next[index] := turn + chain.timing.period
            AddToLog("Buffer unit " index ": not cast, tried again in its next round (" Round((chain.next[index] - A_TickCount) / 1000) " s)")
        }
        return true
    }
    chain.lastClick[index] := clickTick, chain.turns[index] := turn
    ; later than the margin: its buff no longer meets the other pair's one
    if (first && clickTick - turn > BUFFER_LATE_ALERT) {     ; the 1st cast sets the clock: the others move with it
        for j, tick in chain.next
            if (tick && j != index)
                chain.next[j] := tick + clickTick - turn
    } else if (clickTick - turn > BUFFER_CAST_MARGIN)
        return RestartBufferChain(chain, "unit " index " cast " (clickTick - turn) " ms late")
    if (index = BUFFER_UNITS)
        chain.restarts := 0              ; a whole round went fine
    if !BUFFER_MANAGED {
        chain.next[index] := 0           ; auto ability ON: the game goes on alone
        if (NextBufferCast(chain) = 0) {
            AddToLog("Buffer slot " chain.slot ": buff chain started (auto ability)" (chain.checks < BUFFER_CHECK_MAX ? ", checked now" : "") ".")
            if (chain.checks < BUFFER_CHECK_MAX)
                chain.checkAt := A_TickCount + BUFFER_CHECK_WAIT, bufferChecks.Push(chain)
        }
        return true
    }
    ; fixed clock: next = planned + P (not click + P), but never before the cooldown is over
    chain.next[index] := Max(turn + chain.timing.period,
                             clickTick + chain.timing.cooldown + BUFFER_COOLDOWN_SLACK)
    return true
}

; Opens the unit, waits for "turn" (A_TickCount) and uses its ability:
; auto ability ON (= cast now), then OFF again at once when managed.
; Returns the click time, or 0 on failure.
ActivateBufferUnit(chain, turn, index, turnOffAgain) {
    first := ChainNotCast(chain)
    lead := turn - A_TickCount        ; time left when the macro got here
    if !OpenAbilityPanel(chain, index, turn)   ; panel stays open until the click
        return 0
    if (!first && !turnOffAgain && A_TickCount - turn > BUFFER_CAST_MARGIN) {
        AddToLog("Buffer unit " index ": opened " (A_TickCount - turn) " ms too late, not cast now")
        ClickPoint(PT_CLOSE_UPGRADE)
        return 0
    }
    hidden := SwitchState() = ""      ; neither "On" nor "Off" readable
    ready := turn - A_TickCount       ; time left once the panel is open
    ; Mouse on the button BEFORE the turn (moves are slow with SendMode Event,
    ; BetterClick also sleeps 160 ms): at the turn only the click is left.
    pt := AbilityPt()                 ; moved in the Stadium
    MouseMove(pt[1], pt[2], 0)
    Sleep(10)
    MouseMove(1, 0, 0, "R")           ; Roblox needs a hover move before a click
    ; Critical: no timer (webhooks, preset save) or GUI event may run
    ; between the wait and the click and delay it.
    Critical("On")
    try {
        WaitUntilTick(turn)
        clickTick := A_TickCount
        MouseClick("Left", -1, 0, , 0, , "R")   ; auto ability ON -> the ability is used
    } finally {
        Critical("Off")
    }
    late := clickTick - turn
    Sleep(150)
    ok := hidden ? SwitchStateWithin(400) != "off" : WaitUntil(() => !AbilityOffSeen(), 400, 50)
    if (hidden && !ok) {                   ; it was ON (a unit already cast): the click turned it OFF, put back
        AddToLog("Buffer unit " index ": the unit opened was already ON, put back ON")
        SetSwitch("on")
    }
    if (ok && turnOffAgain) {
        Sleep(150)
        loop 2 {                           ; OFF again: the macro decides the next cast
            MouseClick("Left", -1, 0, , 0, , "R")
            Sleep(200)
            if AbilityOffSeen()
                break
        }
    }
    ClickPoint(PT_CLOSE_UPGRADE)

    ; lead < 0: the macro was busy elsewhere (no CheckScheduledTasks() in time)
    ; ready < 0: opening the panel took too long
    AddToLog(Format("Buffer unit {} {} ({} ms late; {} ms left on arrival, {} ms once the panel was open)",
                    index, ok ? "cast" : "NOT cast!", late, lead, ready))
    if (late > BUFFER_LATE_ALERT && !first)
        SendAlert("Buffer unit " index " cast " late " ms late. The chain may break.")
    return ok ? clickTick : 0
}

; Opens the unit panel. No "Off" switch: upgrade at most BUFFER_UNLOCK_UPGRADES
; times (0 since 05/12/2026: the "Off" is often only hidden: never upgrade).
; Before, it upgraded until
; "Off" was seen: when the position arrow hid the switch (or the panel opened
; late), the unit was upgraded to the max. Then the switch is clicked anyway.
; The panel is left open (ability not clicked).
OpenAbilityPanel(chain, index, turn) {
    if !OpenCastUnit(chain, index, turn)
        return false
    upgrades := 0
    loop {
        if AbilityOffSeenWithin(BUFFER_OFF_WAIT)
            return true
        if (upgrades >= BUFFER_UNLOCK_UPGRADES || IsMaxUpgrade()) {
            AddToLog("Buffer unit: 'Off' switch not seen (hidden by the position arrow?), clicking it anyway")
            return true
        }
        upgrades++
        AddToLog("Buffer unit: no ability switch, upgrade " upgrades "/" BUFFER_UNLOCK_UPGRADES)
        SendGameKey("r")
        KeyWait("r")
        Sleep(200)
    }
}

; Opens the unit to cast, its switch on "Off". When only its neighbours open
; (packed units, 18/12/2026), another unit of the chain still "Off" takes its
; turn: the 4 are the same unit, only the times matter. The units already cast
; are looked at too, last: the click for one may have opened another one, then
; the one still "Off" is on its spot. A unit missed before: the search starts
; one unit further each round.
OpenCastUnit(chain, index, turn) {
    why := "", limit := turn + (ChainNotCast(chain) ? 15000 : BUFFER_CAST_MARGIN // 2)   ; the very first cast can wait
    order := [index]
    for j, u in chain.units
        if (j != index && !chain.lastClick[j])
            order.Push(j)
    for j, u in chain.units
        if (j != index && chain.lastClick[j])
            order.Push(j)
    loop Mod(chain.missed, order.Length)
        order.Push(order.RemoveAt(1))
    for j in order {
        if (A_Index > 1 && A_TickCount > limit)
            break
        unit := chain.units[j]
        if !OpenUnitPanel(unit, "off", &why) {
            AddToLog("Buffer unit " j ": " why)
            continue
        }
        if (j != index && SwitchState() != "off") {
            ClickPoint(PT_CLOSE_UPGRADE)
            continue
        }
        if (j != index) {
            AddToLog("Buffer unit " j "'s spot: a unit still Off, it casts now as unit " index)
            chain.units[j] := chain.units[index], chain.units[index] := unit
        }
        return true
    }
    UnitShot()
    return false
}
; Opens the upgrade panel of this unit. False if it did not open (why: the
; reason). Checked (user 18/12/2026: the neighbour of a Buffer / Rukia opened,
; its ability was turned OFF): the name in the panel is the slot's, and the
; switch does not read the opposite of want ("on" / "off": a neighbour of the
; same slot already / not yet cast). Else the next point of the unit. Enel's
; switch must never be clicked: when the click selects Enel (Enel placed right
; next to the unit), the next tries click a bit further away from Enel
; (BufferClickPoints). Before, the same point was clicked 3 times: it opened
; Enel every time, the ability was never used and the buff chain stopped.
; The point that opened the unit is kept (unit.clickX/Y) for its next casts.
OpenUnitPanel(unit, want := "", &why := "") {
    if (want = "" || enel.hasEnel)           ; a time stop (TimeStop.ahk): the timed clicks don't wait for its end, but Enel must be recognized
        WaitClearPicture()
    points := BufferClickPoints(unit)
    i := 1, misses := 0, wrong := 0, names := 0, unread := 0, failed := [], why := "panel not opened", isEnel := UnitOption(unit) = "Enel"
    ; points that opened a neighbour the times before: not tried again (until
    ; every point was)
    if (want = "off" && unit.HasOwnProp("badPts") && unit.badPts.Length) {
        left := []
        for pt in points {
            known := false
            for b in unit.badPts
                known := known || (b[1] = pt[1] && b[2] = pt[2])
            if !known
                left.Push(pt)
        }
        if left.Length {
            points := left, failed := unit.badPts.Clone()
            if !unit.HasOwnProp("clickX")
                NextUnitPoint(points, 1, failed)
        } else
            unit.badPts := []
    }
    loop BUFFER_OPEN_TRIES {
        ; not a timed click itself: the Buffer / Rukia clicks due go first (26/12/2026 10:23: 13 s
        ; looking for a unit, a Rukia 6 s late and a Buffer left out)
        if (want = "") {
            BufferTick()
            RukiaTick()
            BufferTick()
        }
        if (i > points.Length || misses >= BUFFER_MISSES || wrong >= UNIT_WRONG_TRIES)
            break
        pt := points[i]
        if CardBannerSeen()                      ; card screen: never click a unit through it
            break
        CloseProfileIfOpen(R_CLOSE_PROFILE)
        CloseOpenPanel()
        ; a try again: the mouse comes from another side each time (the next
        ; one is remembered for the unit's next turn)
        if (wrong || misses)
            unit.fromTry := (unit.HasOwnProp("fromTry") ? unit.fromTry : 0) + 1
        ClickUnit(pt[1], pt[2], 0, (wrong || misses) ? UNIT_HOVER_RETRY : 0, unit.HasOwnProp("fromTry") ? unit.fromTry : 0)   ; no other unit hovered on the way (packed units)
        endTick := A_TickCount + BUFFER_PANEL_WAIT
        loop {
            defense := DefensePanelOpen()        ; a decoy, a wall... (Upgrade.ahk)
            if (defense || UpgradeTabOpened()) {
                if (defense || isEnel || !EnelPanelOpen()) {
                    bad := "", state := ""
                    if defense
                        bad := "a defense (decoy, wall...) opened"
                    else if WrongUnitOpened(unit, !wrong)
                        bad := panelOtherSlot ? "the unit of slot " panelOtherSlot " opened" : "another unit opened", names++
                    else if (want != "" && (state := SwitchStateWithin(BUFFER_OFF_WAIT)) != "" && state != want)
                        bad := "its switch is already " state " (its neighbour?)"
                    else if (want != "" && state = "" && ++unread < 2)
                        break                    ; switch not readable: opened once more
                    else if (want != "" && state = "" && wrong)
                        bad := "its switch is hidden and a neighbour opened before"
                    if (bad != "") {
                        why := bad
                        AddToLog("Unit of slot " unit.slot ": the click at " pt[1] ", " pt[2] ": " bad ", not touched")
                        if (unit.HasOwnProp("clickX") && unit.clickX = pt[1] && unit.clickY = pt[2])
                            unit.DeleteProp("clickX")    ; not the point to keep
                        global unitsPacked := true
                        wrong++, failed.Push(pt)
                        if (want = "off") {
                            if !unit.HasOwnProp("badPts")
                                unit.badPts := []
                            unit.badPts.Push(pt)
                        }
                        NextUnitPoint(points, ++i, failed)
                        break
                    }
                    if ((pt[1] != unit.x || pt[2] != unit.y + UNIT_CLICK_DY)
                        && (!unit.HasOwnProp("clickX") || unit.clickX != pt[1] || unit.clickY != pt[2]))
                        AddToLog("Unit of slot " unit.slot ": opened by clicking " pt[1] ", " pt[2] " (point kept)")
                    unit.clickX := pt[1], unit.clickY := pt[2]
                    return true
                }
                AddToLog("Buffer unit: the click at " pt[1] ", " pt[2] " opened Enel's panel, clicking further from Enel")
                i++                  ; Enel: another point
                break
            }
            if (A_TickCount >= endTick) {
                if MatchEndSeen()    ; no unit opens over the end screen: no other try
                    misses := BUFFER_MISSES
                else if wrong        ; looking for a free point of the unit: the next one
                    i++
                else if (++misses >= 2)      ; nothing opened twice: something is over this point, another one of the unit
                    failed.Push(pt), NextUnitPoint(points, ++i, failed, unit)
                break
            }
            Sleep(50)
        }
    }
    CloseOpenPanel()             ; e.g. Enel's panel: close it, never touch its switch
    if (names && names = wrong)
        PanelNameFailed(unit.slot)
    return false
}

; Puts at points[i] the point left that is the farthest from the failed ones:
; the neighbour that opens is on their side. unit: nothing opened there, only the
; points close to it (UNIT_BODY_R px: the farther ones miss it)
NextUnitPoint(points, i, failed, unit := 0) {
    best := 0, bestD := -1
    loop Max(0, points.Length - i + 1) {
        k := i + A_Index - 1, d := 1000
        if (unit && (points[k][1] - unit.x) ** 2 + (points[k][2] - unit.y - UNIT_CLICK_DY) ** 2 > UNIT_BODY_R ** 2)
            continue
        for pt in failed
            d := Min(d, Sqrt((points[k][1] - pt[1]) ** 2 + (points[k][2] - pt[2]) ** 2))
        if (d > bestD + 0.5)
            best := k, bestD := d
    }
    if (best > i)
        points.InsertAt(i, points.RemoveAt(best))
}

; Points to click to open a Buffer unit: the one that worked last time (else
; the placement point, see UNIT_CLICK_DY), then points moving away from Enel, then
; around the unit, the points farthest from the other units first (14 px at
; most: units are ~23 px apart).
BufferClickPoints(unit) {
    x := unit.x, y := unit.y + UNIT_CLICK_DY
    points := []
    if unit.HasOwnProp("clickX")
        points.Push([unit.clickX, unit.clickY])
    points.Push([x, y])
    if (enel.hasEnel) {
        dx := unit.x - enel.x, dy := unit.y - enel.y
        len := Sqrt(dx * dx + dy * dy)
        if (len > 0) {
            ux := dx / len, uy := dy / len           ; from Enel towards the unit
            for d in BUFFER_ENEL_STEPS               ; straight away from Enel
                points.Push([Round(x + ux * d), Round(y + uy * d)])
            for side in [1, -1]                       ; away and to the side
                points.Push([Round(x + ux * 8 - uy * 8 * side), Round(y + uy * 8 + ux * 8 * side)])
        }
    }
    ring := []
    for off in BUFFER_RING_OFFSETS {
        pt := [x + off[1], y + off[2]], room := 60
        for other in successfulCoordinates
            if (other.x != unit.x || other.y != unit.y)
                room := Min(room, Sqrt((other.x - pt[1]) ** 2 + (other.y + UNIT_CLICK_DY - pt[2]) ** 2))
        at := 1
        while (at <= ring.Length && ring[at][3] >= room)
            at++
        ring.InsertAt(at, [pt[1], pt[2], room])
    }
    for pt in ring
        points.Push([pt[1], pt[2]])
    return points
}

; "Off" switch seen within ms (the panel may still be opening)
AbilityOffSeenWithin(ms) {
    endTick := A_TickCount + ms
    loop {
        if AbilityOffSeen()
            return true
        if (A_TickCount >= endTick)
            return false
        Sleep(50)
    }
}

; Sleep is ~15 ms late each time: sleep most of the wait, then spin
WaitUntilTick(tick) {
    while (tick - A_TickCount > 30)
        Sleep(tick - A_TickCount - 30)
    while (A_TickCount < tick)
        Sleep(-1)
}

; Sleep that still lets due Buffer casts and Rukia clicks run (long waits elsewhere)
SleepWithBufferTick(ms) {
    endTick := A_TickCount + ms
    while (A_TickCount < endTick) {
        BufferTick()
        RukiaTick()
        Sleep(Min(100, Max(endTick - A_TickCount, 0)))
    }
}
