; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Hill.ahk - Placement of "Hill" units
; ==============================================================================
; How hills are found (before EVERY placement):
;   1. unit deselected  -> capture a grid of pixels of the map   ("before")
;   2. unit selected    -> capture the same grid                 ("after")
;   3. a grid point is a hill point if it is green in "after" AND it was not
;      green / changed a lot compared to "before". Grass, green UI, health
;      bars... are green in both captures, so they are ignored.
;   4. hill points are grouped into blobs; tiny blobs are noise.
;   5. we click the free point (inside a blob, away from its border and from
;      units already placed) closest to the center of the screen.
; Only hill points are ever clicked: no spiral, no Lotus candidates.
; ==============================================================================

#Requires AutoHotkey v2.0

global HILL_SCAN_BOUNDS   := { minX: 120, minY: 90, maxX: 680, maxY: 480 }  ; client coords
global HILL_SCAN_STEP     := 6     ; px between two tested pixels
global HILL_MIN_POINTS    := 6     ; smaller green blobs are noise (6 points ~ 200 px²)
global HILL_MIN_GREEN     := 170   ; "green" = G >= 170, R <= 100, B <= 150,
global HILL_MAX_RED       := 100   ;           G - R >= 90 and G - B >= 60
global HILL_MAX_BLUE      := 150
global HILL_MIN_CHANGE    := 40    ; R+G+B difference when the pixel was already green
global HILL_SPOT_RADIUS   := 23    ; no click closer than this to a unit / refused spot
global HILL_SELECT_DELAY  := 400   ; ms for the highlight to appear
global HILL_SCAN_TRIES    := 3     ; scans before deciding there is no hill
global HILL_MONEY_RETRIES := 20    ; seconds waiting for money on one spot

; Places the hill units of a slot. Returns the new placement count.
PlaceHillUnits(slot, s, placed := 0) {
    refused := []        ; spots the game refused: never clicked again
    moneyWaits := 0
    while (placed < s.count) {
        CheckScheduledTasks()
        enableSkyArk()
        if cardSelectorOpened()
            cardSelector()

        spots := FindHillSpots(slot)
        spot := ClosestFreeHillSpot(spots, refused)
        if !IsObject(spot) {
            SendAlert(spots.Length ? "Every hill is taken (slot " slot ")." : "No hill found (slot " slot ").", true)
            return placed
        }

        if PlaceUnit(spot[1], spot[2], slot, s.target) {
            placed++
            moneyWaits := 0
            AddToLog("Hill unit placed at X:" spot[1] " Y:" spot[2])
            OnUnitPlaced(spot[1], spot[2], slot, s.option)
        } else if CardsCameDuringTry() {
            ; not refused: the same spot is picked again
        } else if CheckInfinitePlacement() {
            AddToLog("Placement limit reached for slot " slot ".")
            return s.count
        } else if (NotEnoughMoneyVisible() && moneyWaits < HILL_MONEY_RETRIES) {
            moneyWaits++     ; wait for money, the same spot will be picked again
            Sleep(1000)
        } else {
            AddToLog("Hill spot refused at X:" spot[1] " Y:" spot[2])
            refused.Push(spot)
            moneyWaits := 0
        }
        PlacementChecks()
    }
    return placed
}

; Returns the hill points (client coords) visible while the unit is selected
FindHillSpots(slot) {
    loop HILL_SCAN_TRIES {
        MouseMove(PT_PARK_MOUSE[1], PT_PARK_MOUSE[2])   ; unit preview must not cover the map
        SendGameKey("q")
        Sleep(150)
        before := ScanGridColors()
        SendInput(String(slot))
        Sleep(HILL_SELECT_DELAY * A_Index)   ; a bit longer at each try
        after := ScanGridColors()
        SendGameKey("q")
        Sleep(100)

        spots := HillSpotsFromScans(before, after)
        if (spots.Length > 0) {
            AddToLog("Hill scan: " spots.Length " possible spots.")
            return spots
        }
    }
    return []
}

; Colors of the scan grid. Key = col * 1000 + row (see GridPoint)
ScanGridColors() {
    b := HILL_SCAN_BOUNDS
    ft := FindText()
    ft.ScreenShot(b.minX + SCREEN_TO_CLIENT_X, b.minY + SCREEN_TO_CLIENT_Y,
                  b.maxX + SCREEN_TO_CLIENT_X, b.maxY + SCREEN_TO_CLIENT_Y)
    colors := Map()
    cols := (b.maxX - b.minX) // HILL_SCAN_STEP
    rows := (b.maxY - b.minY) // HILL_SCAN_STEP
    loop cols + 1 {
        col := A_Index - 1
        loop rows + 1 {
            row := A_Index - 1
            pt := GridPoint(col * 1000 + row)
            colors[col * 1000 + row] := ft.GetColor(pt[1] + SCREEN_TO_CLIENT_X, pt[2] + SCREEN_TO_CLIENT_Y, 0) & 0xFFFFFF
        }
    }
    return colors
}

GridPoint(key) {
    return [HILL_SCAN_BOUNDS.minX + (key // 1000) * HILL_SCAN_STEP,
            HILL_SCAN_BOUNDS.minY + Mod(key, 1000) * HILL_SCAN_STEP]
}

HillSpotsFromScans(before, after) {
    hillPoints := Map()
    for key, color in after {
        if IsHillGreen(color) && (!IsHillGreen(before[key]) || ColorDistance(color, before[key]) >= HILL_MIN_CHANGE)
            hillPoints[key] := true
    }

    spots := []
    for blob in GroupGridPoints(hillPoints) {
        if (blob.Length < HILL_MIN_POINTS)
            continue
        ; points whose 4 neighbours are also hill = safely inside the hill
        inside := []
        for key in blob {
            if hillPoints.Has(key - 1) && hillPoints.Has(key + 1) && hillPoints.Has(key - 1000) && hillPoints.Has(key + 1000)
                inside.Push(key)
        }
        if (inside.Length = 0)
            inside.Push(BlobMiddle(blob))
        for key in inside {
            pt := GridPoint(key)
            if !IsOnGameUI(pt[1], pt[2])
                spots.Push(pt)
        }
    }
    return spots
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

; Connected groups (8 neighbours) of grid points
GroupGridPoints(points) {
    blobs := []
    seen := Map()
    for start in points {
        if seen.Has(start)
            continue
        blob := []
        queue := [start]
        seen[start] := true
        while (queue.Length > 0) {
            key := queue.Pop()
            blob.Push(key)
            for offset in [-1001, -1000, -999, -1, 1, 999, 1000, 1001] {
                next := key + offset
                if points.Has(next) && !seen.Has(next) {
                    seen[next] := true
                    queue.Push(next)
                }
            }
        }
        blobs.Push(blob)
    }
    return blobs
}

; Point of the blob closest to its average position (always inside the blob)
BlobMiddle(blob) {
    sumX := 0, sumY := 0
    for key in blob {
        pt := GridPoint(key)
        sumX += pt[1], sumY += pt[2]
    }
    midX := sumX / blob.Length, midY := sumY / blob.Length
    best := blob[1], bestDist := ""
    for key in blob {
        pt := GridPoint(key)
        d := (pt[1] - midX) ** 2 + (pt[2] - midY) ** 2
        if (bestDist = "" || d < bestDist)
            best := key, bestDist := d
    }
    return best
}

; Closest spot to the center that is not near a placed unit or a refused spot
ClosestFreeHillSpot(spots, refused) {
    center := PlacementCenter()
    best := "", bestDist := ""
    for pt in spots {
        if IsNearPoint(pt, refused) || IsNearPlacedUnit(pt) || TooCloseToBigUnit(pt[1], pt[2])
            continue
        d := (pt[1] - center[1]) ** 2 + (pt[2] - center[2]) ** 2
        if (bestDist = "" || d < bestDist)
            best := pt, bestDist := d
    }
    return best
}

IsNearPoint(pt, points) {
    for other in points {
        if (pt[1] - other[1]) ** 2 + (pt[2] - other[2]) ** 2 < HILL_SPOT_RADIUS ** 2
            return true
    }
    return false
}

; Clicking an existing unit opens its upgrade panel, which looks like a
; successful placement: never pick a spot on top of a unit.
IsNearPlacedUnit(pt) {
    for unit in successfulCoordinates {
        if (pt[1] - unit.x) ** 2 + (pt[2] - unit.y) ** 2 < HILL_SPOT_RADIUS ** 2
            return true
    }
    return false
}
