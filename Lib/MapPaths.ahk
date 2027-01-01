; ==============================================================================
; Sky Island: which paths are open (user 29/12/2026: "différencier ça pour avoir des setups
; différents par rapport au type de path")
; ==============================================================================
; The map has 3 paths, named by their colour on the minimap (user 29/12/2026: "R pour red, G pour
; green et B pour blue"): green (left), blue (right), red (middle). 1 to 3 open in a match: 7 sorts.
; The minimap draws the open ones, at the same pixels in every match (captures of 28/12 18:05 with
; 3 paths, 29/12 14:55 with 2: "Tier: 7 (2 Lanes)"). Read before the spawn setup, by their place
; and not by their colour: never seen yet if a path keeps its colour when it is alone (SkyColorNote).
; Each sort has its setup in the Maps tab (3 paths, or not read: the one of Sky Island itself, user
; 29/12/2026: "all" and the 3 paths were twice the same) and its own unit spots (SpotMemory.ahk).
; Client px, on the lines: "own" = points no other path goes through; "line" = the corners
global SKY_PATHS := Map(
    "Green", { own: [[662, 502], [662, 508], [662, 514], [662, 520], [672, 524], [690, 524], [708, 524], [738, 524], [748, 524], [751, 530], [751, 536], [751, 542]],
        line: [[663, 478], [686, 478], [686, 498], [662, 498], [662, 524], [751, 524], [751, 549], [768, 549], [768, 562]] },
    "Blue", { own: [[705, 484], [705, 490], [712, 498], [720, 498], [736, 498], [743, 491], [743, 484], [752, 478], [766, 486], [766, 498], [775, 510], [781, 517], [766, 531]],
        line: [[663, 478], [705, 478], [705, 498], [743, 498], [743, 478], [766, 478], [766, 510], [781, 510], [781, 524], [766, 524], [766, 540], [784, 540]] },
    "Red", { own: [[727, 484], [727, 490], [727, 505], [727, 511], [727, 517], [727, 531], [727, 537], [727, 543], [727, 549], [669, 484], [669, 490]],
        line: [[663, 478], [727, 478], [727, 562], [727, 478], [686, 478], [686, 498], [669, 498], [669, 478]] })
; Key of each sort, its name in the Maps tab
global SKY_SORTS := Map("SkyIslandGreen", "Sky Island: G", "SkyIslandBlue", "Sky Island: B", "SkyIslandRed", "Sky Island: R",
    "SkyIslandGreenBlue", "Sky Island: G + B", "SkyIslandGreenRed", "Sky Island: G + R", "SkyIslandBlueRed", "Sky Island: B + R",
    "SkyIslandGreenBlueRed", "Sky Island: R + G + B")
; ...and in the list of its paths there
global SKY_PATHS_TEXT := Map("SkyIslandGreen", "G (green only)", "SkyIslandBlue", "B (blue only)", "SkyIslandRed", "R (red only)",
    "SkyIslandGreenBlue", "G + B", "SkyIslandGreenRed", "G + R", "SkyIslandBlueRed", "B + R", "SkyIslandGreenBlueRed", "R + G + B (3 paths)")
global SKY_ALL_PATHS := "SkyIslandGreenBlueRed"
global SKY_PATH_WAIT := 2000          ; ms: the minimap may come after the map
global skySort := ""                  ; this match: a key of SKY_SORTS, "" = not Sky Island, or not read

; Before the spawn setup of a match
MapPathsLook(mapKey) {
    global skySort := ""
    why := ""
    if (mapKey != "SkyIsland")
        return
    if WaitUntil(() => (skySort := SkySortRead(&why)) != "", SKY_PATH_WAIT, 250)
        return AddToLog("Sky Island: " SkySortText(skySort) SkyColorNote(skySort))
    path := SaveDebugCapture("SkyPaths", , true)
    AddToLog("Sky Island: paths not recognised (" why "), its usual setup" (path != "" ? " (capture: " path ")" : ""))
}

SkySortText(skyKey) {
    ways := ""
    for way in ["Green", "Blue", "Red"]
        if InStr(skyKey, way)
            ways .= (ways = "" ? "" : " + ") StrLower(way)
    return StrSplit(ways, "+").Length " path" (InStr(ways, "+") ? "s" : "") " open (" ways ")"
}

; A path drawn in another colour than its name: told in the log
SkyColorNote(skyKey) {
    m := MINIMAP_INSIDE, grid := GridColors(m.x, m.y, m.size, m.size), note := ""
    for way, kind in Map("Green", 1, "Blue", 3, "Red", 4) {
        good := other := 0
        if InStr(skyKey, way)
            for pt in SKY_PATHS[way].own
                if (ink := PathColor(grid[(pt[2] - m.y) * m.size + pt[1] - m.x + 1]))
                    ink = kind ? good++ : other++
        if (other > good)
            note .= ", the " StrLower(way) " one is drawn in another colour"
    }
    return note
}

; Setup and unit spots of a map: the sort of Sky Island of this match, else the map itself
MapSortKey(key) => riftMatch ? RiftKey(key) : (key = "SkyIsland" && skySort != "") ? skySort : key

SkySortRead(&why := "") {
    m := MINIMAP_INSIDE, grid := GridColors(m.x, m.y, m.size, m.size), key := "", lines := [], why := ""
    Ink(x, y) => PathColor(grid[(y - m.y) * m.size + x - m.x + 1])
    for way in ["Green", "Blue", "Red"] {
        n := 0, own := SKY_PATHS[way].own
        for pt in own {
            hit := false
            loop 9
                hit := hit || Ink(pt[1] + Mod(A_Index - 1, 3) - 1, pt[2] + (A_Index - 1) // 3 - 1) > 0
            n += hit
        }
        why .= (why = "" ? "" : ", ") StrLower(way) " " n "/" own.Length
        if (n >= 0.7 * own.Length)
            key .= way, lines.Push(SKY_PATHS[way].line)
        else if (n > 0.3 * own.Length)
            return ""
    }
    if (key = "")
        return ""
    ; nothing coloured elsewhere: another drawing of the map is not taken for one of these
    all := away := 0
    loop m.size * m.size {
        x := m.x + Mod(A_Index - 1, m.size), y := m.y + (A_Index - 1) // m.size
        if PathColor(grid[A_Index])
            all++, away += !NearLines(x, y, lines, 9)       ; 9: the round icons at the ends
    }
    why .= ", " away " of " all " px elsewhere"
    return away <= 0.08 * all ? "SkyIsland" key : ""
}

; x, y at most far px from one of the lines (corners joined by level or upright strokes)
NearLines(x, y, lines, far) {
    for line in lines
        loop line.Length - 1 {
            a := line[A_Index], b := line[A_Index + 1]
            if (x >= Min(a[1], b[1]) - far && x <= Max(a[1], b[1]) + far && y >= Min(a[2], b[2]) - far && y <= Max(a[2], b[2]) + far)
                return true
        }
    return false
}
