; ==============================================================================
; Unit spots kept from one match to the next on the same map (user 22/12/2026:
; "add the memory if the map is the same, it can save time")
; The spots that took a unit are tried first, before the search (spiral, spots
; around the placed units, corners for the Farms). What "the same map" is:
; - Heaven's Stadium: the same rock squares AND the units' start point at the
;   same place, 12 px at most (the rocks change from match to match: of the 665
;   matches of 17-22/12/2026 with rocks read, 267 had a layout already seen).
;   The spots are kept from the middle circle, seen a few px apart.
; - A map with a name (MAP_INTROS): its name, and the player at the same place. Kept
;   on disk too. The ground tells how far the view moved since (GroundShift.ahk), the
;   spots move with it; not recognised: they stay at their pixels, the arrow of the
;   minimap 1.5 px away at most (some maps have several start places).
; - "Normal" (name not read): only from a match to its Replay, not on disk.
;
;   Each start of a map has its own spots (user 01/01/2027: "il faut séparer les spots entre
;   le spawn de base et les autres spawns. Toutes les variantes de map"): SpotVariant.
;
; What is kept (user 24/12/2026: "once it worked, leave it first", "the ones that worked
; before going at random again"). Before, the spots of a match replaced the old ones: one
; refusal and a good spot was forgotten (Alien Spaceship 16:36, the Farm's corner).
; - For each slot and option, every spot that took a unit, in the order they were found.
; - A refused one keeps its place. SPOT_BEHIND matches in a row: behind the others;
;   SPOT_FORGET matches in a row: forgotten.
; - Alone and with other players: two memories (user 23/12/2026). Alone is the reference
;   (user 24/12/2026: "with others the place may be taken already, alone it is always the
;   best one"): with others, the spots known alone first, then the ones known with others,
;   and a spot known alone loses nothing when it is refused there. Alone, only the ones
;   known alone (and the corners of the Farms: as good as any other).
; - None left for this slot: the spots of the other slots, for units of the same size.
; - The spots of the slots still to come are left free for them (SpotKept).
; Never the walls or the defenses: they are read again in each match.
;
; A wrong spot costs one refused click; SPOT_MISS_MAX of them, more than the good ones:
; the memory is left for this match, and the spots found then go first the next time.
; ==============================================================================
global SPOT_MEMORY_ON   := true
global SPOT_MEMORY_FILE := A_ScriptDir "\Lib\Settings\unit_spots.txt"
global SPOT_MEMORY_MAX  := 200     ; maps kept (100 before 01/01/2027: a map has several starts now), the oldest used goes first
global SPOT_HOME_NEAR   := 12      ; px: same start point
global SPOT_MISS_MAX    := 3
global SPOT_ARROW_NEAR  := 1.5     ; px on the minimap...
global SPOT_ARROW_FAR   := 4       ; ...and with the ground recognised (GROUND_REACH px are 2 to 4 px there)
global SPOT_RIFT_NEAR   := 8       ; px on the minimap: The Rift comes out at the same place
global SPOT_BEHIND      := 2
global SPOT_FORGET      := 4
global SPOT_LOST        := 2       ; matches in a row where the ground is not recognised: the new one is taken (one only: an effect or a window was over it)
global SPOT_SPARE       := 8       ; spots kept above the number of units of a slot
global SPOT_ROOM        := 23      ; px between two units (x UnitGap()): closer, the spot is taken
global SPOT_GROUP_FAR   := 70      ; px between two Buffers at most (x UnitGap()): two places known apart are not mixed
global SPOT_SHOTS       := 8       ; captures of each sort (refused known spot, ground at the start) until the macro is restarted
global MINIMAP_OTHERS   := 4       ; pixels of the other players' blue on the minimap (alone: 0 on 386 captures; with somebody: 4 at least on 520)
; [{ key, hx, hy, mx, my, rx, ry (The Rift, 0 = not seen), ground, lost, lists: Map("slot|option" -> { slot, opt, pts: [{ x, y, miss }] }) }], last used at the end.
; ground: GroundPrint, lost: matches in a row where it was not recognised, miss: ...where the spot was refused
global spotRecords := 0
global spotNow     := 0            ; this match (SpotMemoryStart)
global spotRun     := 0            ; +1 at each match that is not a Replay (PlayMatch)

; "" = map not known for sure: nothing kept
SpotMapKey() {
    if InStadiumMatch() {
        if (!IsObject(stadiumWayIn) || !IsObject(stadiumCore) || !stadiumRocks.Count)
            return ""
        key := "Stadium"
        for k in stadiumRocks                ; a Map gives its keys sorted
            key .= " " k
        return key
    }
    if (lastMapKey = "" || lastMapKey = "HeavensStadium")
        return ""
    return lastMapKey = "Normal" ? "Normal run " spotRun SpotStart() : "Map2 " SpotVariant()   ; "Map " before 22/12/2026 12:15: units spread around a Fat, not used any more
}

; The map and where the units start on it: its normal start, its Rift, or after the entrance of its path (no setup). Sky Island: by the
; paths open, Misty Village: by its stage, in The Rift too (their setups of The Rift are the same for all, not the spots)
SpotVariant() {
    key := SetupKeyFor(lastMapKey)
    return (key = "SkyIsland" && skySort != "" ? skySort : key) SpotStart()
}
SpotStart() => riftMatch ? RIFT_SUFFIX : entranceDone = "yes" ? "Entrance" : ""

SpotKeyOnDisk(key) => SubStr(key, 1, 7) != "Normal "

; Farms far away or not: not the same spots. Other words than before 23/12/2026 for the Farms
; (one per corner) and Vego (beside Carrot): their old spots are not used any more
SpotOption(option) => option = "Farm" && AppConfig.FarmsApart ? "Farm corner" : option = "Vego" ? "Vego middle" : option

; Units of the same kind can take each other's spots: same size, same sort of place
SpotKind(opt) => opt = "Carrot" ? "Hill" : opt = "Hill" || opt = "Fat" || opt = "Farm" || opt = "Farm corner" || opt = "Griffin" ? opt : "unit"

; Start of the placements: home = the units' start point.
; sources: what is known of this map (SpotSource), left: the spots of each slot, in the order
; they are tried, pool: all of them, hand: the one given last, over: slots done, done: their spots
SpotMemoryStart(home) {
    global spotNow
    spotNow := { key: SPOT_MEMORY_ON ? SpotMapKey() : "", multi: false, ox: 0, oy: 0, hx: 0, hy: 0, mx: 0, my: 0, rx: 0, ry: 0, view: 0
        , sources: [], left: Map(), pool: [], hand: 0, over: Map(), done: Map()
        , known: 0, hits: 0, misses: 0, refused: 0, start: A_TickCount, yen: 0, yenFrom: 0 }
    n := spotNow
    if (n.key = "")
        return
    n.multi := PlaysWithOthers()
    if InStadiumMatch()
        n.ox := stadiumCore[1], n.oy := stadiumCore[2]
    else {
        zone := R_MINIMAP.Clone()
        if (MinimapArrowHeading(&zone) != "")
            n.mx := (zone[1] + zone[3]) / 2, n.my := (zone[2] + zone[4]) / 2
        n.view := GroundView()
        if (riftMatch && riftMatch.sure)
            n.rx := Round(riftMatch.x), n.ry := Round(riftMatch.y)
    }
    LoadSpotRecords()
    n.hx := home[1] - n.ox, n.hy := home[2] - n.oy
    alone := SpotSource(false), others := SpotSource(true)
    if IsObject(alone)
        n.sources.Push(alone)
    if IsObject(others)
        n.sources.Push(others)
    ListKnownSpots()
    first := n.sources.Length ? n.sources[1] : 0, lost := IsObject(n.view) && IsObject(first) && first.rec.ground != "" && !first.fit
    if IsObject(n.view)
        SpotShot(lost ? "GroundNotRecognised" : IsObject(first) && first.fit ? "GroundRecognised" : "GroundNew")
    if !n.pool.Length
        return AddToLog(SpotMode() ": no unit spot remembered on this map yet")
    AddToLog(SpotMode() ", same map as before: " (n.known ? n.known " unit spots" : "the spots of other units") " remembered, tried first"
        . (first.fit ? " (ground recognised " Round(first.fit, 2) ", the view moved by " (first.ox - n.ox) "," (first.oy - n.oy) " px)" : lost ? " (ground not recognised)" : ""))
}

; Kept with DEBUG_CAPTURES off too, among the last pictures (STADIUM_CAPTURE_NAME)
SpotShot(label) {
    static shots := Map()
    if ((shots[label] := shots.Has(label) ? shots[label] + 1 : 1) <= SPOT_SHOTS)
        SaveDebugCapture(label, , true)
}

SpotMode() => spotNow.multi ? "With other players" : "Alone"

; What is kept for this map, alone or with others: { rec, multi, ox, oy: what to add to its
; spots, fit: ground recognised (0 = not), hits, misses, off: left for this match }, 0 = nothing yet
SpotSource(multi) {
    n := spotNow, best := 0
    for r in spotRecords {
        if (r.key != n.key (multi ? " multi" : " solo") || Abs(r.hx - n.hx) > SPOT_HOME_NEAR || Abs(r.hy - n.hy) > SPOT_HOME_NEAR)
            continue
        if (r.rx && n.rx && Max(Abs(r.rx - n.rx), Abs(r.ry - n.ry)) > SPOT_RIFT_NEAR)
            continue
        far := r.mx && n.mx ? Max(Abs(r.mx - n.mx), Abs(r.my - n.my)) : 0
        if (far > SPOT_ARROW_FAR)
            continue
        moved := IsObject(n.view) && r.ground != "" ? GroundShift(r.ground, n.view) : 0
        if (!IsObject(moved) && far > SPOT_ARROW_NEAR)
            continue
        fit := IsObject(moved) ? moved.fit : 0
        if (!IsObject(best) || fit > best.fit)
            best := { rec: r, multi: multi, ox: n.ox + (fit ? moved.x : 0), oy: n.oy + (fit ? moved.y : 0), fit: fit, hits: 0, misses: 0, off: false }
    }
    return best
}

; The spots of each slot in the order they are tried (the refused ones at the end), and all of
; them for the slots that have none left
ListKnownSpots() {
    n := spotNow
    for source in n.sources
        for id, list in source.rec.lists
            for pt in list.pts {
                pt.seen := ""
                if (n.multi || !source.multi || list.opt = "Farm corner")
                    n.pool.Push({ x: pt.x + source.ox, y: pt.y + source.oy, pt: pt, source: source, id: id, kind: SpotKind(list.opt), again: false })
            }
    for slot, u in TeamUnits() {
        if !u["Enabled"]
            continue
        id := SpotListId(slot, SpotOption(u["Option"])), good := [], behind := []
        for spot in n.pool
            if (spot.id = id)
                (spot.pt.miss < SPOT_BEHIND ? good : behind).Push(spot)
        good.Push(behind*)
        if good.Length
            n.left[slot] := good, n.known += Min(good.Length, Integer(u["Count"]))
    }
}

SpotListId(slot, opt) => slot "|" opt

; Another player is in the match: read in the vote box (VoteCount.ahk), else known by the way it
; was started, or seen on the minimap
PlaysWithOthers() => (votePlayers ? votePlayers > 1 : InStadiumMatch() ? stadiumJoins : lastStartSolo != "" && !lastStartSolo) || OthersOnMinimap()

; Other players' arrows and units: blue. No unit selected then: its range is blue too
OthersOnMinimap(dx := 0, dy := 0, shot := true) {
    n := 0, m := MINIMAP_INSIDE
    for c in GridColors(m.x, m.y, m.size, m.size, 1, dx, dy, shot) {
        r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        n += b >= 190 && r >= 45 && r <= 125 && g >= 85 && g <= 170 && b - g >= 60 && g - r >= 15
    }
    return n >= MINIMAP_OTHERS
}

; The next known spot for this slot [x, y], 0 when there is none left: its own ones, then
; the ones of the other slots. group: the Buffers already placed, it must be near them
NextRememberedSpot(slot, option, group := 0) {
    if (!IsObject(spotNow) || !spotNow.sources.Length)
        return 0
    n := spotNow, n.hand := 0
    if n.left.Has(slot)
        for i, spot in n.left[slot]
            if KnownSpotFree(spot, option, group) {
                n.left[slot].RemoveAt(i), n.hand := spot
                break
            }
    if !IsObject(n.hand)
        n.hand := OtherSlotSpot(slot, option, group)
    return IsObject(n.hand) ? [n.hand.x, n.hand.y] : 0
}

KnownSpotFree(spot, option, group) {
    x := spot.x, y := spot.y
    if (option = "Griffin")                     ; far from the others (Griffin.ahk)
        return !spot.source.off && GriffinSpotOk(x, y)
    if (option = "Magician" && InStadiumMatch() && !MagicianNear(x, y))      ; too far from his gums (Gums.ahk)
        return false
    if (spot.source.off || !UnitSpotOk(x, y, IsHillOption(option) ? HILL_BOUNDS : option = "Farm" ? FarmBounds() : LOTUS_BOUNDS) || CoordAlreadyTested(x, y)
        || TooCloseToBigUnit(x, y) || NearOtherUnit(x, y, Floor(SPOT_ROOM * UnitGap())))
        return false
    if IsObject(group)
        for u in group
            if ((u[1] - x) ** 2 + (u[2] - y) ** 2 > (SPOT_GROUP_FAR * UnitGap()) ** 2)
                return false
    return true
}

; A spot that took a unit of the same kind in another slot: the closest to the start point (to
; the group for the Buffers), known alone before known with others. 0 = none
OtherSlotSpot(slot, option, group) {
    n := spotNow, kind := SpotKind(SpotOption(option)), best := 0, at := 0, least := 0
    for i, spot in n.pool {
        if (spot.kind != kind || !KnownSpotFree(spot, option, group) || SpotKept(slot, spot.x, spot.y, option))
            continue
        d := (spot.source.multi ? 5000 : 0) + (spot.pt.miss < SPOT_BEHIND ? 0 : 2000)
        if (IsObject(group) && group.Length) {
            for u in group
                d += Sqrt((u[1] - spot.x) ** 2 + (u[2] - spot.y) ** 2)
        } else if (kind != "Farm corner")
            d += Sqrt((n.hx + n.ox - spot.x) ** 2 + (n.hy + n.oy - spot.y) ** 2)
        if (!IsObject(best) || d < least)
            best := spot, at := i, least := d
    }
    if IsObject(best)
        n.pool.RemoveAt(at)
    return best
}

; x, y is needed by a slot still to come: as many of its known spots as it has units
SpotKept(slot, x, y, option) {
    if !IsObject(spotNow)
        return false
    for other, left in spotNow.left {
        if (other = slot || spotNow.over.Has(other))
            continue
        u := TeamUnits()[other], units := Integer(u["Count"]), big := IsBigUnit(option) || IsBigUnit(u["Option"])
        gap := Floor((big ? BIG_UNIT_RADIUS : SPOT_ROOM) * UnitGap())
        for spot in left {
            if spot.source.off
                continue
            if (--units < 0)
                break
            if (big ? Abs(spot.x - x) <= gap && Abs(spot.y - y) <= gap : (spot.x - x) ** 2 + (spot.y - y) ** 2 < gap * gap)
                return true
        }
    }
    return false
}

; Money, cards or a lost click stopped the try: the same spot again
RememberedSpotAgain(slot) {
    if !spotNow.left.Has(slot)
        spotNow.left[slot] := []
    spotNow.left[slot].InsertAt(1, spotNow.hand)
}

; A known spot refused and no red text on the screen: the game did not answer (the click was
; lost, or its answer is late). Once more
SpotNotAnswered(remembered) {
    if (!remembered || spotNow.hand.again || RedTextVisible())
        return false
    return spotNow.hand.again := true
}

; A spot tried: taken or refused
SpotTried(ok, remembered, slot := 0) {
    n := spotNow
    if !IsObject(n)
        return
    if !ok
        n.refused++
    if !remembered
        return
    spot := n.hand, source := spot.source, spot.pt.seen := ok ? "ok" : "no"
    if ok {
        n.hits++, source.hits++
        return
    }
    n.misses++, source.misses++
    AddToLog("Known spot refused: slot " slot " at X" spot.x " Y" spot.y (source.multi ? " (known with others)" : "") (spot.again ? ", tried twice" : ""))
    SpotShot("KnownSpotRefused")
    if (source.misses >= SPOT_MISS_MAX && source.misses > source.hits && !source.off) {
        source.off := true
        AddToLog("Remembered unit spots refused " source.misses " times" (n.sources.Length > 1 ? " (known " (source.multi ? "with others)" : "alone)") : "") ": left for this match")
    }
}

SpotYenWaited() => IsObject(spotNow) ? spotNow.yen : 0

; Time spent waiting for yen (SpotMemoryDone)
SpotYenWait(waiting) {
    if !IsObject(spotNow)
        return
    if waiting
        spotNow.yenFrom := spotNow.yenFrom ? spotNow.yenFrom : A_TickCount
    else if spotNow.yenFrom
        spotNow.yen += A_TickCount - spotNow.yenFrom, spotNow.yenFrom := 0
}

; A slot is done: its units' spots, kept at the end of the placements (SpotMemoryDone)
RememberSlotSpots(slot, option) {
    if (!IsObject(spotNow) || spotNow.key = "")
        return
    spotNow.over[slot] := true, pts := []
    for unit in SlotUnits(slot)
        pts.Push([unit.x, unit.y])
    if pts.Length
        spotNow.done[slot] := { opt: SpotOption(option), pts: pts, count: Integer(TeamUnits()[slot]["Count"]) }
}

; The spots of this match go with the ones kept. The other players are looked for once more:
; at the start they can be hidden under our own arrow
KeepSpots() {
    global spotRecords
    n := spotNow
    if (n.key = "" || !n.done.Count)
        return
    if !n.multi {
        CloseOpenPanel()
        Sleep(150)
        if (n.multi := OthersOnMinimap())
            AddToLog("Other players seen on the minimap: these unit spots are kept for the matches with others")
    }
    source := { rec: { key: n.key (n.multi ? " multi" : " solo"), ground: "", rx: 0, ry: 0, lists: Map() }, ox: n.ox, oy: n.oy, fit: 0, off: false }     ; new map
    others := [], used := []
    for known in n.sources
        if (known.multi = n.multi)
            source := known
        else
            used.Push(known.rec)
    rec := source.rec
    rec.lost := source.fit || rec.ground = "" ? 0 : rec.lost + 1
    if (rec.ground = "" || source.off || rec.lost >= SPOT_LOST) {     ; seen from here from now on (Stadium: from the circle)
        for id, list in rec.lists
            for pt in list.pts
                pt.x += source.ox - n.ox, pt.y += source.oy - n.oy
        source.ox := n.ox, source.oy := n.oy
        rec.hx := n.hx, rec.hy := n.hy, rec.mx := n.mx, rec.my := n.my, rec.ground := IsObject(n.view) ? GroundPrint(n.view) : "", rec.lost := 0
    }
    if n.rx
        rec.rx := n.rx, rec.ry := n.ry
    for slot, done in n.done
        AddSpots(source, slot, done)
    used.Push(rec)                               ; the maps used now go last: the first ones are dropped
    for r in spotRecords
        if !AlreadyInArray(used, r)
            others.Push(r)
    others.Push(used*), spotRecords := others
    while (spotRecords.Length > SPOT_MEMORY_MAX)
        spotRecords.RemoveAt(1)
    SaveSpotRecords()
}

; The units of a slot into its list: the old spots keep their order, the new ones behind (the
; other way round when the memory was left)
AddSpots(source, slot, done) {
    lists := source.rec.lists, id := SpotListId(slot, done.opt), units := done.pts.Clone(), first := [], last := []
    if lists.Has(id)
        for pt in lists[id].pts {
            took := false
            for i, u in units
                if (Abs(u[1] - source.ox - pt.x) <= SAME_SPOT && Abs(u[2] - source.oy - pt.y) <= SAME_SPOT) {
                    units.RemoveAt(i), took := true
                    break
                }
            pt.miss := took ? 0 : pt.miss + (pt.HasOwnProp("seen") && pt.seen = "no")
            if (pt.miss < SPOT_FORGET)
                (took || (pt.miss < SPOT_BEHIND && !source.off) ? first : last).Push(pt)
        }
    for u in units
        first.Push({ x: u[1] - source.ox, y: u[2] - source.oy, miss: 0 })
    first.Push(last*)
    while (first.Length > done.count + SPOT_SPARE)
        first.Pop()
    lists[id] := { slot: slot, opt: done.opt, pts: first }
}

SpotMemoryDone() {
    n := spotNow
    if !IsObject(n)
        return
    KeepSpots()
    n.view := 0
    text := "unit spots: " successfulCoordinates.Length " placed, " n.refused " refused, " Round((A_TickCount - n.start) / 1000) " s (" Round(n.yen / 1000) " s waiting for yen); "
        . (n.key = "" ? "map not known" : (n.multi ? "with others, " : "alone, ")
            . (n.known || n.hits ? n.hits " of " Max(n.known, n.hits) " remembered spots used, " n.misses " refused" : "new map, kept for the next time"))
    if InStadiumMatch()
        WallLog(text)                              ; also in Debug\StadiumWalls.txt
    else
        AddToLog(text)
}

; One line per map: key, start point, player on the minimap, ground and lost, then
; slot:option:x,y;x,y,miss (tabs between)
SaveSpotRecords() {
    text := ""
    for r in spotRecords {
        if !SpotKeyOnDisk(r.key)
            continue
        text .= r.key "`t" r.hx "," r.hy "," r.mx "," r.my "," r.ground "," r.lost (r.rx ? "," r.rx "," r.ry : "")
        for id, list in r.lists {
            text .= "`t" list.slot ":" list.opt ":"
            for i, pt in list.pts
                text .= (i > 1 ? ";" : "") pt.x "," pt.y (pt.miss ? "," pt.miss : "")
        }
        text .= "`n"
    }
    try {
        f := FileOpen(SPOT_MEMORY_FILE, "w", "UTF-8-RAW")
        f.Write(text), f.Close()
    }
}

LoadSpotRecords() {
    global spotRecords
    if IsObject(spotRecords)
        return
    spotRecords := [], text := ""
    try text := FileRead(SPOT_MEMORY_FILE, "UTF-8")
    loop parse text, "`n", "`r" {
        try {                                      ; a damaged line is left out
            f := StrSplit(A_LoopField, "`t"), h := StrSplit(f[2], ",")
            if !(f[1] ~= " (solo|multi)$")          ; before 23/12/2026: both together
                continue
            r := { key: f[1], hx: Integer(h[1]), hy: Integer(h[2]), mx: Number(h[3]), my: Number(h[4]), ground: h.Length > 4 ? h[5] : "", lost: h.Length > 5 ? Integer(h[6]) : 0, rx: h.Length > 7 ? Integer(h[7]) : 0, ry: h.Length > 7 ? Integer(h[8]) : 0, lists: Map() }     ; no ground before 24/12/2026
            loop f.Length - 2 {
                part := StrSplit(f[A_Index + 2], ":"), pts := []
                loop parse part[3], ";"
                    q := StrSplit(A_LoopField, ","), pts.Push({ x: Integer(q[1]), y: Integer(q[2]), miss: q.Length > 2 ? Integer(q[3]) : 0 })
                r.lists[SpotListId(Integer(part[1]), part[2])] := { slot: Integer(part[1]), opt: part[2], pts: pts }
            }
            if r.lists.Count
                spotRecords.Push(r)
        }
    }
}
