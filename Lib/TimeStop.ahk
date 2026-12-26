; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/TimeStop.ahk - Heaven's Stadium: the time stop charm
; ==============================================================================
; The charm with a bullet: a click on it stops the time for some seconds (nobody moves,
; the whole picture turns red), then it counts down (60 to 80 s). Option "Use the time
; stop charm" (Activity tab, Heaven's Stadium): clicked each time it is ready, never just
; before a Buffer / Rukia click.
; Ready = cyan frame around its slot, white "Use" in it, and the red tip and the brass of
; the bullet (user's captures of 23/12/2026: 1 to 3 charms, the slots move).
; Never in the 10 s after the end of a time stop, ours or another player's: the enemies
; can't be stopped again before (user 23/12/2026).
; Only the enemies are stopped: placing and upgrading go on under the red picture (user
; 23/12/2026, before the macro waited for its end). Read there as well as without it, on 53
; captures: the panel is open, the level, the max, the ability switch; the red texts with
; their own colour (RedTextInVeil). Not read: the unit's name, the walls and all that is
; found by its colours, these wait (TimeStopped, WaitClearPicture).
; ==============================================================================

#Requires AutoHotkey v2.0

global TIMESTOP_LOOK_EVERY := 800       ; ms
global TIMESTOP_REST       := 20000     ; ms after a use, or clicks that did nothing: not looked for
global TIMESTOP_IMMUNE     := 10500     ; ms after the end of a time stop: the enemies can't be stopped again (user: 9 to 10 s)
global TIMESTOP_SEE_EVERY  := 250       ; ms: the red picture is looked at this often at most
global TIMESTOP_ROOM       := 12000     ; ms: not with a Buffer / Rukia click due this soon...
global TIMESTOP_WAIT_MAX   := 45000     ; ...ready for this long without such a gap:
global TIMESTOP_ROOM_MIN   := 3000      ; a smaller one is enough
global TIMESTOP_PLACING    := 60000     ; ms: kept this long while the units are being placed (no enemy to stop yet)
global TIMESTOP_TRIES      := 3         ; clicks that did nothing, then TIMESTOP_REST
global TIMESTOP_VEIL_MAX   := 15000     ; ms: a red picture for longer is not a time stop...
global TIMESTOP_VEIL_OFF   := 60000     ; ...not looked at for this long
; client: the charm slots; the center of a slot is between first and last
global CHARM_SLOTS         := { x: 12, y: 499, cols: 152, rows: 51, first: 36, last: 139, cy: 524 }
global CHARM_FRAME         := [[-23, 0], [23, 0], [-22, -9], [-22, 10], [22, -9], [22, 10], [-9, -23], [0, -22], [9, -23], [-9, 23], [0, 22], [9, 23]]     ; from the center: all cyan
global CHARM_BULLET_RED    := [[9, -11], [10, -10], [8, -9]]
global CHARM_BULLET_BRASS  := [[-8, 10], [-9, 11], [3, -7]]
global CHARM_USE_MIN       := 60        ; white pixels of "Use" (126 on the captures)

; look, next: times of the next look / use; since: ready since then; placing: the units are
; being placed since then. The red picture: on: seen at the last look (at), from: since then,
; end: gone since then (0: none yet), mine: our charm, off: not looked at before
global timeStop := NoTimeStop()

NoTimeStop() => { look: 0, next: 0, since: 0, placing: 0, tries: 0, other: false, on: false, at: 0, from: 0, end: 0, mine: 0, off: 0 }

ResetTimeStop() {                                ; new match (a use just before it still counts: next)
    global timeStop
    next := timeStop.next, timeStop := NoTimeStop(), timeStop.next := next
}

; At a safe moment (CheckScheduledTasks, Tasks.ahk)
TimeStopTick() {
    t := timeStop
    if (A_TickCount < t.look || !InStadiumMatch())
        return
    t.look := A_TickCount + TIMESTOP_LOOK_EVERY
    if (TimeStopped() || !AppConfig.StadiumTimeStop || A_TickCount < t.next || (t.end && A_TickCount - t.end < TIMESTOP_IMMUNE)
        || wallBusy || bufferBusy || bufferPaused || rukiaBusy)
        return
    charm := CharmReady()
    if !(charm && charm.bullet) {
        t.since := 0
        if (charm && !t.other)
            t.other := true, AddToLog("A charm is ready, but not the time stop one: not used")
        return
    }
    if !t.since
        t.since := A_TickCount
    if stadiumUnitsPlaced
        t.placing := 0
    else if !t.placing
        t.placing := A_TickCount
    if (t.placing && A_TickCount - t.placing < TIMESTOP_PLACING)
        return
    if (UnitClickDueWithin(A_TickCount - t.since > TIMESTOP_WAIT_MAX ? TIMESTOP_ROOM_MIN : TIMESTOP_ROOM) || VoteBoxSeen() || MatchEndSeen())
        return
    BetterClick(charm.x, charm.y)
    if !WaitUntil(() => !CharmReady(), 1500, 100) {
        if (++t.tries >= TIMESTOP_TRIES) {
            t.tries := 0, t.next := A_TickCount + TIMESTOP_REST
            AddToLog("Time stop charm: " TIMESTOP_TRIES " clicks did nothing, tried again later")
            SaveDebugCapture("StadiumTimeStop", , true)
        }
        return
    }
    t.tries := 0, t.since := 0, t.next := A_TickCount + TIMESTOP_REST, t.mine := A_TickCount
    AddToLog("Time stop charm used")
}

; A time stop is on now, ours or another player's (the red picture)
TimeStopped() {
    t := timeStop
    if (!InStadiumMatch() || A_TickCount < t.off)
        return false
    if (A_TickCount - t.at < TIMESTOP_SEE_EVERY)
        return t.on
    was := t.on, t.on := VeilSeen(), t.at := A_TickCount
    if (t.on && !was) {
        t.from := t.at
        if (t.at - t.mine > 5000)
            AddToLog("Time stop of another player: placing and upgrading go on")
    } else if (was && !t.on) {
        t.end := t.at
        if AppConfig.StadiumTimeStop
            AddToLog("Time stop over (" Round((t.end - t.from) / 1000, 1) " s): no other one for " TIMESTOP_IMMUNE // 1000 " s")
    } else if (t.on && t.at - t.from > TIMESTOP_VEIL_MAX) {
        t.on := false, t.off := t.at + TIMESTOP_VEIL_OFF
        AddToLog("The picture is still red after " TIMESTOP_VEIL_MAX // 1000 " s: not a time stop")
    }
    return t.on
}

; For what can't be done without the colours or a unit's name: waits for the end of the time
; stop (10 s at most)
WaitClearPicture() {
    if !TimeStopped()
        return
    while TimeStopped()
        Sleep(100)
    Sleep(300)                                   ; the end of the fade
}

; The game's red texts under the red picture: darker (user's Stadium of 23/12/2026; 186
; captures with one of these texts and 156 without, under the same veil: no mistake)
RedTextInVeil(x1, y1, x2, y2, least) {
    if !TimeStopped()
        return false
    n := 0
    for c in GridColors(x1, y1, x2 - x1 + 1, y2 - y1 + 1) {
        r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        n += r >= 170 && g >= 38 && g <= 80 && b >= 38 && b <= 84 && Abs(g - b) <= 14 && r - g >= 125
    }
    return n >= least
}

; The team has units whose switch must be clicked at the right time, or never (Enel)
TimedUnitsInTeam() => SlotWithOption("Enel") || SlotWithOption("Buffer") || SlotWithOption("Rukia") || SlotWithOption("Megumin")

; A charm that can be used: { x, y (its center, client), bullet: it is the time stop one },
; 0 = none
CharmReady(dx := 0, dy := 0, shot := true) {
    s := CHARM_SLOTS, colors := GridColors(s.x, s.y, s.cols, s.rows, 1, dx, dy, shot), found := 0
    at := (x, y) => colors[(y - s.y) * s.cols + x - s.x + 1]
    loop s.last - s.first + 1 {
        x := s.first + A_Index - 1
        for pt in CHARM_FRAME
            if !IsCharmCyan(at(x + pt[1], s.cy + pt[2]))
                continue 2
        white := 0
        loop 12 {
            y := s.cy - 6 + A_Index
            loop 26 {
                c := at(x - 14 + A_Index, y)
                white += Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 200
            }
        }
        if (white < CHARM_USE_MIN)
            continue
        bullet := true
        for pt in CHARM_BULLET_RED
            c := at(x + pt[1], s.cy + pt[2]), bullet := bullet && IsBulletRed(c)
        for pt in CHARM_BULLET_BRASS
            c := at(x + pt[1], s.cy + pt[2]), bullet := bullet && IsBulletBrass(c)
        found := { x: x, y: s.cy, bullet: bullet }
        if bullet
            break
    }
    return found
}
IsCharmCyan(c) => ((c >> 16) & 0xFF) <= 60 && ((c >> 8) & 0xFF) >= 200 && (c & 0xFF) >= 200
IsBulletRed(c) => (r := (c >> 16) & 0xFF) >= 160 && r - ((c >> 8) & 0xFF) >= 100 && r - (c & 0xFF) >= 100
IsBulletBrass(c) => (g := (c >> 8) & 0xFF) >= 55 && ((c >> 16) & 0xFF) - g >= 20 && ((c >> 16) & 0xFF) <= 215 && g - (c & 0xFF) >= 20

; The whole picture is red (time stop): 11 points along its edges, 5 at most without it
VeilSeen(dx := 0, dy := 0, shot := true) {
    n := 0
    for z in [[3, 200, 1, 4, 100], [796, 200, 1, 4, 100], [200, 597, 3, 1, 200]]
        for c in GridColors(z[1], z[2], z[3], z[4], z[5], dx, dy, shot) {
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF
            n += r >= 215 && g >= 55 && g <= 180 && (c & 0xFF) <= 70 && r - g >= 70
        }
    return n >= 8
}
