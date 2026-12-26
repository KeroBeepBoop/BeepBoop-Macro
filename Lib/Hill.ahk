; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Hill.ahk - Units that only go on hills (options "Hill" and "Carrot")
; ==============================================================================
; The game colors the hills green while such a unit is selected. They are looked
; for once in a match, 4 pictures (about 1 s):
;   unit not selected / selected / selected, a moment later / not selected again
; A hill point is green on the 2 pictures in the middle and not on the 2 others:
; grass and buttons are green on all of them, health bars and effects are not at
; the same place on 2 of them. Then the points are grouped into hills; what is
; tiny or thin is not one.
; Spots: well inside a hill first, the closest to the start point of the units.
; A spot that is refused rules out what is close to it, a hill that refuses
; several in a row is left. No spot left: the hills are looked for once more.
; No hill at all: this slot is tried again after the others (effects over the
; hills, no money to select the unit).
; Before (user 23/12/2026: "it was not well made"): 2 pictures before EVERY unit,
; a health bar or an effect could be a hill, and one refused spot ruled out a
; whole small hill.
; ==============================================================================

#Requires AutoHotkey v2.0

global HILL_BOUNDS       := { minX: 60, minY: 64, maxX: 735, maxY: 500 }   ; client: hills are looked for there (the game's buttons are left out)
global HILL_STEP         := 5      ; px between two points
global HILL_MIN_POINTS   := 14     ; smaller: not a hill (14 points = 19 x 19 px)
global HILL_MIN_DEEP     := 2      ; points from the border: thinner everywhere = not a hill (a bar, a line)
global HILL_GOOD_DEEP    := 3      ; a spot this far from the border is fine, closer = tried later...
global HILL_SHALLOW_PX   := 40     ; ...as if it were this many px farther, per missing point
global HILL_MIN_GREEN    := 170    ; the bright green of the game: G >= 170, R <= 100, B <= 150,
global HILL_MAX_RED      := 100    ;   G - R >= 90 and G - B >= 60
global HILL_MAX_BLUE     := 150
global HILL_MIN_CHANGE   := 40     ; R + G + B, for a point that was already green
global HILL_GAIN         := 30     ; nothing found: greener than before by this much (a pale, see-through green)
global HILL_MAX_PART     := 0.6    ; ...but not on more than this part of the screen (the light changed)
global HILL_SETTLE       := 200    ; ms: the green goes away once the unit is not selected any more
global HILL_SELECT_DELAY := 400    ; ms: ...and comes when it is selected (longer at each try)
global HILL_AGAIN_AFTER  := 180    ; ms between the 2 pictures with the unit selected
global HILL_TRIES        := 3      ; looks before "no hill"
global HILL_SCANS_MAX    := 3      ; times the hills are looked for in a match, per slot
global HILL_UNIT_GAP     := 23     ; px between two units (x UnitGap())
global HILL_REFUSED_R    := 12     ; px around a refused spot
global HILL_GIVE_UP      := 4      ; spots refused in a row on the same hill: this hill is left
global HILL_REFUSED_MAX  := 14     ; refused spots for one slot: the slot is left
global HILL_CAPTURES     := true   ; a picture in Debug when no hill is found (one per match, old ones are removed)
global PT_HILL_MOUSE     := [400, 584]   ; client, on the XP bar: the unit at the mouse must not cover a hill

; This match: spots [{x, y, deep, hill}], refused [[x, y]], bad: hill -> refused in a
; row, scans: slot -> looks, later: slots to try again at the end
global hills := { spots: [], refused: [], bad: Map(), scans: Map(), later: [], n: 0, shot: false }

ResetHills() {
    global hills := { spots: [], refused: [], bad: Map(), scans: Map(), later: [], n: 0, shot: false }
}

IsHillOption(option) => option = "Hill" || option = "Carrot"

; Places the units of a slot on the hills. home: the closest spots to it first.
; Returns the number of units placed. last: no other try after this one.
PlaceHillUnits(slot, s, home, last := false) {
    n := { refused: 0 }
    placed := PlaceOnSpots(slot, s, 0, () => n.refused >= HILL_REFUSED_MAX ? 0 : NextHillSpot(slot, home), HillTried, &none)
    HillTried(x, y, ok) {
        n.refused := ok ? 0 : n.refused + 1
        HillSpotDone(x, y, ok)
        AddToLog(ok ? "Hill unit placed at X:" x " Y:" y : "Hill spot refused at X:" x " Y:" y)
    }
    if (!none || placed >= s.count)
        return placed
    if (n.refused >= HILL_REFUSED_MAX)
        SendAlert("Slot " slot ": " n.refused " spots refused in a row on the hills, slot left (" placed " of " s.count " placed).", true)
    else if (!placed && !last && !hills.spots.Length) {
        AddToLog("Slot " slot ": no hill found, tried again after the other slots")
        hills.later.Push(slot)
    } else
        SendAlert(hills.spots.Length ? "Every hill is taken (slot " slot ": " placed " of " s.count " placed)." : "No hill found (slot " slot ").", true)
    return placed
}

; Slots that found no hill in their turn: once more, all the other units are placed
PlaceLateHillUnits(home) {
    for slot in hills.later.Clone() {
        s := SlotSettings(slot)
        AddToLog("Slot " slot ": hills looked for again")
        hills.scans[slot] := 0
        placed := PlaceHillUnits(slot, s, home, true)
        RememberSlotSpots(slot, s.option)
        AddToLog("Completed " placed " placements for Slot " slot ".")
    }
    hills.later := []
}

; The best spot left [x, y], 0 when there is none (the hills are looked for when
; nothing is known, or nothing is left)
NextHillSpot(slot, home) {
    loop {
        best := 0, bestD := 0, gap := HILL_UNIT_GAP * UnitGap()
        for spot in hills.spots {
            if (hills.bad.Has(spot.hill) && hills.bad[spot.hill] >= HILL_GIVE_UP)
                continue
            d := Sqrt((spot.x - home[1]) ** 2 + (spot.y - home[2]) ** 2) + Max(0, HILL_GOOD_DEEP - spot.deep) * HILL_SHALLOW_PX
            if (best && d >= bestD)
                continue
            if (NearOtherUnit(spot.x, spot.y, gap) || TooCloseToBigUnit(spot.x, spot.y) || HillRefusedNear(spot.x, spot.y) || OnGum(spot.x, spot.y) || InGriffinZone(spot.x, spot.y))
                continue
            best := spot, bestD := d
        }
        if best
            return [best.x, best.y]
        done := hills.scans.Has(slot) ? hills.scans[slot] : 0
        if (done >= HILL_SCANS_MAX || (done && !hills.spots.Length))
            return 0
        hills.scans[slot] := done + 1
        if !FindHills(slot)
            return 0
    }
}

HillRefusedNear(x, y) {
    for t in hills.refused
        if ((x - t[1]) ** 2 + (y - t[2]) ** 2 < HILL_REFUSED_R ** 2)
            return true
    return false
}

; A spot tried: taken or refused, counted for its hill
HillSpotDone(x, y, ok) {
    if !ok
        hills.refused.Push([x, y])
    for spot in hills.spots
        if (spot.x = x && spot.y = y) {
            hills.bad[spot.hill] := ok ? 0 : (hills.bad.Has(spot.hill) ? hills.bad[spot.hill] : 0) + 1
            return
        }
}

; ==============================================================================
; Looking for the hills
; ==============================================================================

; The hills shown while the unit of this slot is selected, kept in hills.spots.
; Returns the number of spots.
FindHills(slot) {
    b := HILL_BOUNDS, cols := (b.maxX - b.minX) // HILL_STEP + 1, rows := (b.maxY - b.minY) // HILL_STEP + 1
    look() => GridColors(b.minX, b.minY, cols, rows, HILL_STEP)
    hills.spots := [], hills.bad := Map(), try_ := 1
    while (try_ <= HILL_TRIES) {
        PlacementChecks()                    ; cards, end of the match
        CloseOpenPanel()
        HoverPoint(PT_HILL_MOUSE[1], PT_HILL_MOUSE[2])
        SendGameKey("q")
        Sleep(HILL_SETTLE)
        off1 := look()
        SendInput(String(slot))
        Sleep(HILL_SELECT_DELAY * try_)
        on1 := look()
        Sleep(HILL_AGAIN_AFTER)
        on2 := look()
        noMoney := NotEnoughMoneyVisible()
        pale := false, found := HillSpots(off1, on1, on2, off1, cols, rows, false)
        if !found.Length
            pale := true, found := HillSpots(off1, on1, on2, off1, cols, rows, true)
        if (HILL_CAPTURES && !hills.shot && !noMoney && (pale || !found.Length) && (found.Length || try_ = HILL_TRIES))
            hills.shot := true, SaveDebugCapture(found.Length ? "HillPale" : "HillNotFound", , true)   ; the unit is still selected
        SendGameKey("q")
        Sleep(HILL_SETTLE)
        if found.Length {
            found := HillSpots(off1, on1, on2, look(), cols, rows, pale)       ; still green without the unit: not a hill
            if found.Length {
                hills.spots := found
                AddToLog("Hills: " hills.n (pale ? " (pale green)" : "") ", " found.Length " possible spots")
                return found.Length
            }
        }
        if noMoney {                         ; it could not be selected: the same try again
            SleepWithBufferTick(1000)
            continue
        }
        try_++
    }
    return 0
}

; Spots of the hills seen on these 4 pictures (lists of colors, GridColors).
; pale: greener than before is enough. hills.n: number of hills.
HillSpots(off1, on1, on2, off2, cols, rows, pale) {
    points := [], n := 0, points.Length := cols * rows
    loop cols * rows {
        i := A_Index
        points[i] := HillPoint(on1[i], off1[i], pale) && HillPoint(on2[i], off1[i], pale) && HillPoint(on2[i], off2[i], pale)
        n += points[i]
    }
    spots := [], hills.n := 0
    if (n < HILL_MIN_POINTS || (pale && n > HILL_MAX_PART * cols * rows))
        return spots
    ; the buttons over the map are not a part of the hills
    loop rows {
        r := A_Index
        loop cols {
            i := (r - 1) * cols + A_Index
            if (points[i] && !UnitSpotOk(HILL_BOUNDS.minX + (A_Index - 1) * HILL_STEP, HILL_BOUNDS.minY + (r - 1) * HILL_STEP, HILL_BOUNDS))
                points[i] := false
        }
    }
    deep := HillDepths(points, cols, rows), group := []
    group.Length := cols * rows
    loop cols * rows {
        if (!points[A_Index] || group.Has(A_Index))
            continue
        list := HillGroup(A_Index, points, group, cols, rows), top := 0
        for i in list
            top := Max(top, deep[i])
        if (list.Length < HILL_MIN_POINTS || top < HILL_MIN_DEEP)
            continue
        hills.n++
        for i in list
            if (deep[i] >= Min(HILL_MIN_DEEP, top))
                spots.Push({ x: HILL_BOUNDS.minX + Mod(i - 1, cols) * HILL_STEP, y: HILL_BOUNDS.minY + (i - 1) // cols * HILL_STEP
                           , deep: deep[i], hill: hills.n })
    }
    return spots
}

; This point is green with the unit selected (on), and was not without it (off)
HillPoint(on, off, pale) {
    if !pale
        return IsHillGreen(on) && (!IsHillGreen(off) || ColorDistance(on, off) >= HILL_MIN_CHANGE)
    r := (on >> 16) & 0xFF, g := (on >> 8) & 0xFF, b := on & 0xFF, more := g - Max(r, b)
    return more >= 15 && g >= 70 && more - (((off >> 8) & 0xFF) - Max((off >> 16) & 0xFF, off & 0xFF)) >= HILL_GAIN
}

IsHillGreen(color) {
    r := (color >> 16) & 0xFF, g := (color >> 8) & 0xFF, b := color & 0xFF
    return g >= HILL_MIN_GREEN && r <= HILL_MAX_RED && b <= HILL_MAX_BLUE && g - r >= 90 && g - b >= 60
}

ColorDistance(c1, c2) {
    return Abs(((c1 >> 16) & 0xFF) - ((c2 >> 16) & 0xFF))
         + Abs(((c1 >> 8) & 0xFF) - ((c2 >> 8) & 0xFF))
         + Abs((c1 & 0xFF) - (c2 & 0xFF))
}

; How many points each one is from the border of its hill (1 = on the border):
; two passes over the grid
HillDepths(points, cols, rows) {
    deep := [], deep.Length := cols * rows
    at(c, r) => (c < 1 || r < 1 || c > cols || r > rows) ? 0 : deep[(r - 1) * cols + c]
    loop rows {
        r := A_Index
        loop cols {
            i := (r - 1) * cols + A_Index
            deep[i] := points[i] ? 1 + Min(at(A_Index - 1, r), at(A_Index, r - 1), at(A_Index - 1, r - 1), at(A_Index + 1, r - 1)) : 0
        }
    }
    loop rows {
        r := rows - A_Index + 1
        loop cols {
            c := cols - A_Index + 1, i := (r - 1) * cols + c
            if points[i]
                deep[i] := Min(deep[i], 1 + Min(at(c + 1, r), at(c, r + 1), at(c + 1, r + 1), at(c - 1, r + 1)))
        }
    }
    return deep
}

; The points touching this one, from one to the next (8 neighbours)
HillGroup(start, points, group, cols, rows) {
    list := [], queue := [start], group[start] := true
    while queue.Length {
        i := queue.Pop(), list.Push(i)
        c := Mod(i - 1, cols) + 1, r := (i - 1) // cols + 1
        for d in [[-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]] {
            c2 := c + d[1], r2 := r + d[2], j := (r2 - 1) * cols + c2
            if (c2 >= 1 && r2 >= 1 && c2 <= cols && r2 <= rows && points[j] && !group.Has(j))
                group[j] := true, queue.Push(j)
        }
    }
    return list
}
