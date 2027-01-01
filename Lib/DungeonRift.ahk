
; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/DungeonRift.ahk - Curse of the Rift: the enemies come out halfway down the path; a map without a setup: walks to its entrance
; ==============================================================================
; "Enemies come out of a portal halfway down the path, but Bosses have 0.7x Speed". The units of the normal spawn setup stand before that
; portal: nobody walks past them (user 01/01/2027: "le setup, faut le changer, faut en avoir plusieurs"). So each map has a second setup:
;   - the player's own, recorded in the Maps tab ("The Rift" in the list of the map), from the spawn as the others
;   - none: the normal setup, then the macro walks along the path, seen on the minimap, to a place a little after the portal
; The portal is a round red icon on the path of the minimap, there from the first wave (captures of 01/01/2027 13:31); during the vote: not
; seen yet, so it is looked for before the setup, after the team, and once the match has started.
; The units and the gums of such a match have their own spots (MapSortKey, MapPaths.ahk).

; A map that is not known (new in the game) or has no setup yet: the same walk, a little after the green portal of its path, where the
; enemies come out (EntranceWalk, user 01/01/2027). The usual setups stand 17 to 54 px after it on the minimap (142 captures).

#Requires AutoHotkey v2.0

global RIFT_SUFFIX    := "Rift"       ; key of the second setup of a map: "AdventurerTownRift"
global RIFT_AFTER     := [11, 30]     ; px of the minimap after the portal, along the path: where the player may stand
global RIFT_STEP_MAX  := 700          ; ms: the longest step
global RIFT_WALK_TIME := 40000        ; ms at most
global RIFT_NEAR      := 2.5          ; px of the minimap: there
global ENTRANCE_AFTER := [18, 42]     ; the same after the entrance of the path, on a map without a setup
global entranceDone   := ""           ; this match: "" = not needed, "no" = its path was not read yet, "yes" = walked
global riftMatch      := 0            ; this match: { x, y, sure (seen, not supposed) } of the portal on the minimap (client), 0 = no Rift

IsRiftKey(key) => StrLen(key) > 4 && SubStr(key, -StrLen(RIFT_SUFFIX)) == RIFT_SUFFIX
; One for a map, whatever its open paths (Sky Island) or its mirror
RiftKey(key) => (InStr(key, "SkyIsland") = 1 ? "SkyIsland" : InStr(key, "Misty") = 1 ? "MistyVillage" : key) RIFT_SUFFIX

; The red icon on these pixels of the minimap (MINIMAP_INSIDE): [x, y] client, 0 = none. Full, round and alone: a red path is a line
RiftIcon(colors) {
    static disc := [], around := []
    if !disc.Length
        loop 441 {
            x := Mod(A_Index - 1, 21) - 10, y := (A_Index - 1) // 21 - 10, d := Sqrt(x * x + y * y)
            if (d <= 5)
                disc.Push([x, y])
            else if (d >= 7.5 && d <= 9)
                around.Push([x, y])
        }
    m := MINIMAP_INSIDE, red := Map(), best := 0, most := 0
    for i, c in colors {
        r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        if (r >= 85 && r - g >= 55 && r - b >= 50 && Abs(g - b) <= 30)
            red[i - 1] := true
    }
    for at in red {
        x := Mod(at, m.size), y := at // m.size, n := out := 0
        if (x < 9 || y < 9 || x > m.size - 10 || y > m.size - 10)
            continue
        for p in disc
            n += red.Has((y + p[2]) * m.size + x + p[1])
        if (n < 0.6 * disc.Length || n < most)
            continue
        for p in around
            out += red.Has((y + p[2]) * m.size + x + p[1])
        if (out > 0.3 * around.Length)
            continue
        if (n > most)
            most := n, sx := sy := k := 0
        sx += x, sy += y, k++, best := [m.x + sx / k, m.y + sy / k]
    }
    return best
}

; The point of the path where that icon is: { from, c, far (length of its path) }, 0 = it is not in the middle of a path (the entrance of a
; red path is round and red too, at its end)
RiftOnPath(mini, icon) {
    near := 0, nearD := 12, far := 0
    for pt in mini.pts
        if (pt.from != 9999 && (d := Sqrt((pt.x - icon[1]) ** 2 + (pt.y - icon[2]) ** 2)) < nearD)
            near := pt, nearD := d
    if !near
        return 0
    for pt in mini.pts
        if (pt.c = near.c && pt.from != 9999)
            far := Max(far, pt.from)
    return near.from >= 0.2 * far && near.from <= 0.85 * far ? { from: near.from, c: near.c, far: far } : 0
}

; The minimap now: { x, y (the player), heading, path (MinimapPath), rift (RiftOnPath), icon }, 0 = not read. half: no icon, but the curse is
; there: the portal is taken for in the middle of the path
RiftLook(half := false) {
    if !(me := RiftPlayer())
        return 0
    m := MINIMAP_INSIDE, colors := GridColors(m.x, m.y, m.size, m.size)
    if !(path := MinimapPath(colors, me.x, me.y))
        return 0
    me.path := path, me.icon := RiftIcon(colors), me.rift := me.icon ? RiftOnPath(path, me.icon) : 0
    if (!me.rift && half) {
        far := 0, color := 0
        for pt in path.pts
            if (pt.from != 9999 && pt.from > far)
                far := pt.from, color := pt.c
        me.rift := far ? { from: far / 2, c: color, far: far } : 0
        for pt in path.pts
            if (me.rift && pt.c = color && Abs(pt.from - far / 2) < 1)
                me.icon := [pt.x, pt.y]
    }
    return me
}
; Where the player is on the minimap (client), and what is up on the screen. 0 = not read
RiftPlayer() {
    zone := R_MINIMAP.Clone(), heading := MinimapArrowHeading(&zone)
    if (heading = "")
        return 0
    x := Round((zone[1] + zone[3]) / 2) - SCREEN_TO_CLIENT_X, y := Round((zone[2] + zone[4]) / 2) - SCREEN_TO_CLIENT_Y, sx := sy := n := 0
    for i, c in GridColors(x - 6, y - 6, 13, 13)
        if (Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= 190)
            sx += x - 6 + Mod(i - 1, 13), sy += y - 6 + (i - 1) // 13, n++
    return { x: n ? sx / n : x, y: n ? sy / n : y, heading: heading }
}

; The curse is there: known from the map, or written in the list of the room (RoomRules, DungeonTeam.ahk)
RiftKnown() => dungeonRun.curses.Has("Rift") || dungeonTeam.rift

; The portal on the path now, 0 = none. Not known from a text: an enemy is a round red icon too, but it walks (seen 31/12/2026): the
; same place twice, a second apart
RiftSeen(ms) {
    known := RiftKnown(), look := 0
    WaitUntil(() => (look := RiftLook()) && look.rift, known ? ms : 1, 250)
    if !(look && look.rift)
        return 0
    if !known {
        Sleep(1200)
        again := RiftLook()
        if !(again && again.rift && Abs(again.icon[1] - look.icon[1]) <= 1 && Abs(again.icon[2] - look.icon[2]) <= 1)
            return 0
    }
    return look
}

; Before the spawn setup: is it one of these matches?
RiftBefore() {
    global riftMatch := 0
    if (PlaysDungeon() && look := RiftSeen(2000))
        RiftFound(look)
}
; After the team (its curses are read then), and once the match has started (last). Written in the list but not on the minimap yet: the
; middle of the path, then the right place once the portal is seen
RiftAfter(mapKey, last := false) {
    if (riftMatch && riftMatch.sure || !PlaysDungeon())
        return
    if !(look := RiftSeen(last ? 2000 : 1)) {
        if (!RiftKnown() || last && riftMatch)
            return
        path := SaveDebugCapture("Rift", , true)
        AddToLog("The Rift: its portal is not seen on the minimap" (path != "" ? " (capture: " path ")" : "") ", the middle of the path is used")
        if (!(look := RiftLook(true)) || !look.rift)
            return
        look.sure := false
    }
    had := riftMatch, RiftFound(look), key := MapSortKey(SetupKeyFor(mapKey))
    if !MapSetup(key)
        RiftWalk()
    else if !had {
        TPtoSpawn()
        Sleep(200)
        RunSpawnSetup(key)
    }
}
RiftFound(look) {
    global riftMatch := { x: look.icon[1], y: look.icon[2], sure: !look.HasOwnProp("sure") }
    AddToLog("The Rift: the enemies come out at " Round(100 * look.rift.from / look.rift.far) " % of the path")
}

; The place to stand: after the portal, where the most of the path is close by (a corner), { from, x, y }, 0 = none
RiftPlace(path, rift) {
    best := 0, most := 0, line := []
    for pt in path.pts
        if (pt.c = rift.c && pt.from != 9999 && pt.from > rift.from + 4)
            line.Push(pt)
    for pt in line {
        if (pt.from < rift.from + RIFT_AFTER[1] || pt.from > rift.from + RIFT_AFTER[2])
            continue
        n := 0
        for q in line
            n += (q.x - pt.x) ** 2 + (q.y - pt.y) ** 2 <= 121
        n -= 0.15 * (pt.from - rift.from)                      ; (as good: the closest one to the portal)
        if (!best || n > most)
            best := pt, most := n
    }
    return best
}

; Walks along the path to that place, a step after the other, the minimap read after each one. false = not reached
RiftWalk() {
    global riftMatch
    if !(look := RiftLook(true)) || !look.rift || !(goal := RiftPlace(look.path, look.rift)) {
        path := SaveDebugCapture("RiftWalk", , true)
        AddToLog("The Rift: the path is not read on the minimap, the units stay at the usual place" (path != "" ? " (capture: " path ")" : ""))
        return false
    }
    return PathWalk(look, look.rift.c, goal, "The Rift", "after the portal", "RiftWalk")
}
; look: the player and the path (RiftLook), color: the path followed, goal: one of its points
PathWalk(look, color, goal, title, place, capture) {
    line := [], since := A_TickCount, me := look, speed := 0.008, stuck := steps := lost := at := 0, best := 9999
    for pt in look.path.pts
        if (pt.c = color && pt.from != 9999)
            line.Push({ x: pt.x, y: pt.y, c: pt.c, from: 0 })
    FromEntrance(line, [goal.x, goal.y])                       ; (from: what is left to walk)
    loop {
        last := at, at := 0, away := most := 9999
        for pt in line {                                       ; where the player is along the path: not on another turn of it close by
            d := Sqrt((pt.x - me.x) ** 2 + (pt.y - me.y) ** 2)
            if ((cost := d + (last ? Max(0, Abs(pt.from - last.from) - 8) : 0)) < most)
                at := pt, most := cost, away := d
        }
        left := at.from, best := Min(best, left + away)
        if (left <= RIFT_NEAR && away <= RIFT_NEAR || Sqrt((goal.x - me.x) ** 2 + (goal.y - me.y) ** 2) <= RIFT_NEAR) {
            AddToLog(title ": walked " place " (" steps " steps, " Round((A_TickCount - since) / 1000) " s)")
            return true
        }
        if (A_TickCount - since > RIFT_WALK_TIME || stuck >= 7)
            break
        ; the first point of the path a little farther (the icon of the portal hides some of them), on the same branch
        to := goal, off := 9999
        for pt in line
            if ((d := at.from - pt.from) >= Min(left, 5) && d < off && Sqrt((pt.x - at.x) ** 2 + (pt.y - at.y) ** 2) <= d + 1.5)
                to := pt, off := d
        dx := to.x - me.x, dy := to.y - me.y, size := Max(0.1, Sqrt(dx * dx + dy * dy)), turn := me.heading * 0.01745329252
        right := (dx * Cos(turn) + dy * Sin(turn)) / size, down := (dy * Cos(turn) - dx * Sin(turn)) / size
        keys := []
        if (Abs(right) > 0.38)
            keys.Push(right > 0 ? "d" : "a")
        if (Abs(down) > 0.38)
            keys.Push(down > 0 ? "s" : "w")
        if (stuck >= 2 && Mod(stuck, 3) = 0)                   ; (something in the way: round it, one key only)
            keys := [["d", "s", "a", "w"][Mod(steps, 4) + 1]]
        ms := Round(Min(RIFT_STEP_MAX, Max(60, size / speed)))
        RiftStep(keys, ms, stuck > 0), steps++
        now := RiftPlayer()
        if !now {
            if (++lost > 5)
                break
            continue
        }
        lost := 0, moved := Sqrt((now.x - me.x) ** 2 + (now.y - me.y) ** 2), me := now
        if (moved < Max(0.5, 0.25 * ms * speed))
            stuck++
        else {
            stuck := 0
            if (ms >= 150)
                speed := Min(0.06, Max(0.002, 0.5 * speed + 0.5 * moved / ms))
        }
    }
    path := SaveDebugCapture(capture, , true)
    AddToLog(title ": the place " place " was not reached (" Round(best) " px left on the minimap)" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; A map without a setup: walks from the spawn to a little after the entrance of the path. Several paths: the green one, where the others are
; the closest. false = not done (the path is not seen, or the place was not reached)
EntranceWalk(title := "Map without a setup") {
    global entranceDone := "no"
    if (title = "Map without a setup")                         ; (else: just tried)
        AlignCameraToTop()
    me := 0
    if !WaitUntil(() => me := RiftPlayer(), 2000, 200)
        return false
    m := MINIMAP_INSIDE, color := 0
    if !(path := MinimapPath(GridColors(m.x, m.y, m.size, m.size), me.x, me.y))
        return false
    for kind in [1, 3, 2, 4]
        if (path.ways.Has(kind) && !color)
            color := kind
    for pt in path.pts                                         ; its icon is not seen: the player appears near it
        color := color || pt.c
    me.path := path
    if !(goal := EntrancePlace(path, color))
        return false
    AddToLog(title ": walking to the entrance of the path" (path.portals ? "" : " (its portal is not seen: the one of the spawn)"))
    entranceDone := "yes"                                      ; (not reached: not tried again once the enemies are there)
    return PathWalk(me, color, goal, title, "after the entrance", "EntranceWalk")
}
EntrancePlace(path, color) {
    best := 0, most := 0
    for pt in path.pts {
        if (pt.c != color || pt.from < ENTRANCE_AFTER[1] || pt.from > ENTRANCE_AFTER[2])
            continue
        n := 0
        for q in path.pts
            n += q.from != 9999 && (q.x - pt.x) ** 2 + (q.y - pt.y) ** 2 <= 121
        n -= 0.15 * pt.from                                    ; (as good: the closest one to the entrance)
        if (!best || n > most)
            best := pt, most := n
    }
    return best
}
; The match has started: the path was not seen during the vote, and the map still has no setup
EntranceLast() {
    if (entranceDone = "no" && !riftMatch)
        EntranceWalk()
}
RiftStep(keys, ms, jump) {
    steps := ["lshift down"]
    for key in keys
        steps.Push(key " down")
    if jump
        steps.Push("space down", 60, "space up")
    steps.Push(ms)
    for key in keys
        steps.Push(key " up")
    steps.Push("lshift up", 120)
    PlayKeys(steps)
}

; The gums of the Magician: the path before the portal does not count, nobody walks there
RiftCut(path) {
    if (!riftMatch || !IsObject(path) || !(rift := RiftOnPath(path, [riftMatch.x, riftMatch.y])))
        return path
    kept := []
    for pt in path.pts
        if (pt.c != rift.c)
            kept.Push(pt)
        else if (pt.from != 9999 && pt.from >= rift.from + 2)
            pt.from -= rift.from, kept.Push(pt)
    path.pts := kept
    return path
}
