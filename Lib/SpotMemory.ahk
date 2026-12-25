; ==============================================================================
; Unit spots kept from one match to the next on the same map (user 22/12/2026:
; "add the memory if the map is the same, it can save time")
; The spots that took a unit are tried first, before the search (spiral, spots
; around the placed units). What "the same map" is:
; - Heaven's Stadium: the same rock squares AND the units' start point at the
;   same place, 12 px at most (the rocks change from match to match: of the 665
;   matches of 17-22/12/2026 with rocks read, 267 had a layout already seen).
;   The spots are kept from the middle circle, seen a few px apart.
; - A map with a name (MAP_INTROS): its name. Kept on disk too.
; - "Normal" (name not read): only from a match to its Replay, not on disk.
; Never the walls or the defenses: they are read again in each match.
; A wrong spot costs one refused click; SPOT_MISS_MAX of them, more than the
; good ones: the memory is left for this match, and the spots found replace it.
; ==============================================================================
global SPOT_MEMORY_ON   := true
global SPOT_MEMORY_FILE := A_ScriptDir "\Lib\Settings\unit_spots.txt"
global SPOT_MEMORY_MAX  := 100     ; maps kept, the oldest used goes first
global SPOT_HOME_NEAR   := 12      ; px: same start point
global SPOT_MISS_MAX    := 3
global spotRecords := 0            ; [{ key, hx, hy, slots: Map(slot -> { opt, pts: [[x, y]...] }) }], last used at the end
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
    return lastMapKey = "Normal" ? "Normal run " spotRun : "Map2 " SetupKeyFor(lastMapKey)   ; "Map " before 22/12/2026 12:15: units spread around a Fat, not used any more
}

SpotKeyOnDisk(key) => SubStr(key, 1, 7) != "Normal "

; Farms far away or not: not the same spots
SpotOption(option) => option = "Farm" && AppConfig.FarmsApart ? "Farm apart" : option

; Start of the placements: home = the units' start point
SpotMemoryStart(home) {
    global spotNow
    spotNow := { key: SPOT_MEMORY_ON ? SpotMapKey() : "", ox: 0, oy: 0, rec: 0, left: Map(), known: 0, hits: 0, misses: 0, refused: 0, start: A_TickCount, yen: 0, yenFrom: 0 }
    if (spotNow.key = "")
        return
    if InStadiumMatch()
        spotNow.ox := stadiumCore[1], spotNow.oy := stadiumCore[2]
    LoadSpotRecords()
    hx := home[1] - spotNow.ox, hy := home[2] - spotNow.oy
    for i, r in spotRecords {
        if (r.key = spotNow.key && Abs(r.hx - hx) <= SPOT_HOME_NEAR && Abs(r.hy - hy) <= SPOT_HOME_NEAR) {
            spotNow.rec := spotRecords.RemoveAt(i), spotRecords.Push(spotNow.rec)
            break
        }
    }
    if !IsObject(spotNow.rec) {
        spotNow.rec := { key: spotNow.key, hx: hx, hy: hy, slots: Map() }
        return
    }
    for slot, kept in spotNow.rec.slots
        spotNow.left[slot] := kept.pts.Clone(), spotNow.known += kept.pts.Length
    AddToLog("Same map as before: " spotNow.known " unit spots remembered, tried first")
}

; The next remembered spot of this slot [x, y], 0 when there is none left
NextRememberedSpot(slot, option) {
    if (!IsObject(spotNow) || !spotNow.left.Has(slot) || spotNow.rec.slots[slot].opt != SpotOption(option))
        return 0
    left := spotNow.left[slot]
    while left.Length {
        pt := left.RemoveAt(1), x := pt[1] + spotNow.ox, y := pt[2] + spotNow.oy
        if UnitSpotOk(x, y) && !CoordAlreadyTested(x, y) && !TooCloseToBigUnit(x, y)
            return [x, y]
    }
    return 0
}

; Money or cards stopped the try: the same spot again
RememberedSpotAgain(slot, x, y) {
    spotNow.left[slot].InsertAt(1, [x - spotNow.ox, y - spotNow.oy])
}

; A spot tried: taken or refused
SpotTried(ok, remembered) {
    if !IsObject(spotNow)
        return
    if !ok
        spotNow.refused++
    if !remembered
        return
    if ok
        spotNow.hits++
    else if (++spotNow.misses >= SPOT_MISS_MAX && spotNow.misses > spotNow.hits) {
        spotNow.left := Map()
        AddToLog("Remembered unit spots refused " spotNow.misses " times: normal search")
    }
}

; Time spent waiting for yen (SpotMemoryDone)
SpotYenWait(waiting) {
    if !IsObject(spotNow)
        return
    if waiting
        spotNow.yenFrom := spotNow.yenFrom ? spotNow.yenFrom : A_TickCount
    else if spotNow.yenFrom
        spotNow.yen += A_TickCount - spotNow.yenFrom, spotNow.yenFrom := 0
}

; A slot is done: its units' spots replace the ones kept
RememberSlotSpots(slot, option) {
    if (!IsObject(spotNow) || !IsObject(spotNow.rec) || option = "Hill")       ; Hill.ahk looks for its own spots
        return
    pts := []
    for unit in SlotUnits(slot)
        pts.Push([unit.x - spotNow.ox, unit.y - spotNow.oy])
    if !pts.Length
        return
    if !spotNow.rec.slots.Count                    ; new map
        spotRecords.Push(spotNow.rec)
    spotNow.rec.slots[slot] := { opt: SpotOption(option), pts: pts }
    while (spotRecords.Length > SPOT_MEMORY_MAX)
        spotRecords.RemoveAt(1)
    SaveSpotRecords()
}

SpotMemoryDone() {
    if !IsObject(spotNow)
        return
    text := "unit spots: " successfulCoordinates.Length " placed, " spotNow.refused " refused, " Round((A_TickCount - spotNow.start) / 1000) " s (" Round(spotNow.yen / 1000) " s waiting for yen); "
        . (spotNow.key = "" ? "map not known" : spotNow.known ? spotNow.hits " of " spotNow.known " remembered spots used, " spotNow.misses " refused" : "new map, kept for the next time")
    if InStadiumMatch()
        WallLog(text)                              ; also in Debug\StadiumWalls.txt
    else
        AddToLog(text)
}

; One line per map: key, start point, then slot:option:x,y;x,y (tabs between)
SaveSpotRecords() {
    text := ""
    for r in spotRecords {
        if !SpotKeyOnDisk(r.key)
            continue
        text .= r.key "`t" r.hx "," r.hy
        for slot, kept in r.slots {
            text .= "`t" slot ":" kept.opt ":"
            for i, pt in kept.pts
                text .= (i > 1 ? ";" : "") pt[1] "," pt[2]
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
            r := { key: f[1], hx: Integer(h[1]), hy: Integer(h[2]), slots: Map() }
            loop f.Length - 2 {
                part := StrSplit(f[A_Index + 2], ":"), pts := []
                loop parse part[3], ";"
                    q := StrSplit(A_LoopField, ","), pts.Push([Integer(q[1]), Integer(q[2])])
                r.slots[Integer(part[1])] := { opt: part[2], pts: pts }
            }
            if r.slots.Count
                spotRecords.Push(r)
        }
    }
}
