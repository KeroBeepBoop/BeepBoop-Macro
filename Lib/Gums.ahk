; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Gums.ahk - Option "Magician" (Hisoka): his bungee gums on the path
; ==============================================================================
; His ability puts a gum on the ground, a pink circle: his attacks stick the enemies to
; it. The number of gums is the map's, all the Magicians together (1 to 3, as many as it
; has paths), and a gum placed can't be moved (user 23/12/2026). Just after his placement:
; - the path is read on the minimap before any unit covers it (Heaven's Stadium: the
;   arrows of the vote), from the entrance (its round icon) on;
; - 1st gum at the entrance, or as close to it as can be clicked; the next ones come back
;   toward the base, one circle after the other, a path without a gum first. Heaven's Stadium:
;   never in the circle the enemies shoot the base from (user 29/12/2026: useless there);
; - never on a unit: a gum takes the clicks, the unit under it can't be opened any more.
;   The units placed later avoid the gums too;
; - in the Stadium, all the units want the same end of the path: the spots of the 3 gums,
;   one after the other along it, are kept free before the first unit (user 25/12/2026: only
;   2 of 3 placed, one on the base; "follow the path"): PlanStadiumGums;
; - the game tells the rest: "Gum placed!" (green) = done; "Gum limit reached" (red) or
;   the button of all of them gray for a while after a gum = finished for the whole match; none of
;   these after a click = refused there, the next spot along the path.
; ==============================================================================

#Requires AutoHotkey v2.0

global GUM_MAX            := 3        ; gums in a match at most
global GUM_RADIUS         := 109      ; px on the screen (user's match of 23/12/2026)...
global GUM_RADIUS_STADIUM := 58       ; ...in the Stadium, the camera is farther
global GUM_INSIDE         := 0.8      ; radiuses from the entrance to the 1st gum: the entrance is in its circle
global GUM_APART          := 1.7      ; radiuses between two gums at least
global GUM_STEP           := 0.5      ; radiuses from a refused spot to the next one
global GUM_UNIT_GAP       := 45       ; px between a unit and a gum (a Vego 12 px from its center could not be opened any more, another 20 px away could)...
global GUM_UNIT_GAP_MIN   := 32       ; ...when there is no other spot...
global GUM_GAP_UNIT       := 30       ; ...and between a gum and a unit placed later
global GUM_REACH          := 300      ; Stadium: px from the way in at most. No range seen: 121 gums of 26-29/12/2026, up to 186 px from him; refused = "It has to go on the ground!"
global GUM_ARROW_FAR      := 330      ; px from the core, x and y: the arrow is followed that far, to the edge of the screen that can be clicked...
global GUM_BASE           := 140      ; ...and px from the core at least: the enemies shoot the base from there, a gum closer is no use (user 29/12/2026)...
global GUM_BASE_FULL      := 185      ; ...better: its whole circle is out of it
global GUM_SURE           := 180      ; Stadium: he is placed this close (px) to all the spots of his gums, farther in the path if needed (user 29/12/2026: "avance Hisoka"). Accepted for sure up to 186
global GUM_MAGE_STEP      := 14       ; px between two of the spots looked at for him...
global GUM_MAGE_FAR       := 190      ; ...px from the way in at most...
global GUM_MAGE_REFUSED   := 10       ; ...that many refused: placed as the other units
global GUM_WALL_GAP       := 14       ; px between a gum and one of our walls
global GUM_SPREAD         := 150      ; Stadium: px between two gums, as much as the path allows: circles that touch are 116 px apart (user 29/12/2026: "spread them even more")...
global GUM_SPREAD_LOW     := 95       ; ...under that: spots GUM_SPREAD_BESIDE px beside the path are looked at too (still well in their circle)
global GUM_SPREAD_BESIDE  := 30
global GUM_SPREAD_STEP    := 9        ; px between two spots looked at
global GUM_PLAN_NEAR      := 0.6      ; radiuses between two of them at least: the path is short out there, their circles overlap
global GUM_BASE_LAST      := 105      ; ...no other spot left: its circle still comes out of it
global GUM_BESIDE         := [35, 50, 70]        ; Stadium: px beside the path when it has no spot left
global GUM_TRIES          := 8        ; spots tried at most each time...
global GUM_TIME_MAX       := 15000    ; ...and ms
global GUM_REFUSED_MAX    := 12       ; spots refused in a match: no more tries
global GUM_HOLD_WAIT      := 250      ; ms on the spot before the click
global GUM_LIMIT_WAIT     := 900      ; ms: "Gum limit reached" after the click on his button...
global GUM_PLACED_WAIT    := 1200     ; ..."Gum placed!" after the click on the path
global GUM_ROUND_WAITS    := [20000, 60000, 120000]     ; ms before the next tries when his button can't be used yet...
global GUM_ROUNDS_MAX     := 12       ; ...that many times
global GUM_RECHARGE_WAIT  := 6000     ; ms before another look when his button recharges...
global GUM_RECHARGE_MAX   := 30       ; ...that many times in a match
global GUM_GRAY_MAX       := 3        ; his button gray that many times in a row, on all of them: no gum left (it may only recharge)
global GUM_CLICK_ROOM     := 10000    ; ms: not with a Buffer / Rukia click due this soon

; What the game writes, where "Not enough money" is; the lines before move up
global R_GUM_TEXT         := [290, 451, 580, 524]
global GumPlaced := "|<GumPlaced>5FFF47-202020$83.007U00000000ss00D000000001lk00S000000003XU00w0000000077001s00000000CC6A3k3a0Q0Q0CQQTy7UTy3y3y1zsszyD1zwDyDy7zllzwS3zszszyDzXXswwDbnsnswyT77VtsS7bU7VtsSCD3nksDD0Dznkw0S7bVsSS0Tz7Vs0yDD3lwSAw0Dbk1zwTXzszsyQDzXXzsT7zkztzsTz77zUy7zUzVzkTyCDA00360Q0S0CQQS0000000000001"
global GumLimit := "|<GumLimit>FF494C-202020$151.D3k000Q00000000000D0000077Vs000C300000000007U00003XkQ00073k0000000003k00001ls000001s0000000001s00000sw000000w0000000000w00000QS33630szk1nUQ06Q1kSM0C06CD3nrrsQzw0zszkDy3yDz0TkDz7VtzzwCTy0TwzsDz3zbzkTwDzXkwzzz7Dy0DwzyDzXznzsTz7zlsSSDbXVs07US77XlslsST7bnswDD7Xlkw03UC3bVss0wDD3nkwS7bXkssS01kDznkQw0S7bztsSD3nlsQQD00s7zlsSC0D3nzswD7VtswCC7U0Q1s0yD7X7Vss0TDXwwwS771y0C0yQDzXznkwTC7zkySSD3XUz070Dz3zkztsS7z3zsTDD7VlkTU3U3zVzsDswD1zUzw0331Uks3U1k0S0CQ1kA30D06A0000000000000000000000000E"

; Minimap (client): its inside; its path fills it whatever the map is, so its scale is not
; the same on every map (screen px for one of its px, with the macro's camera). Known ones,
; then Lib\Settings\minimap_scales.txt: measured with the units (MeasureMinimapScale).
global MINIMAP_INSIDE     := { x: 654, y: 454, size: 132 }
global MINIMAP_SCALES     := Map("PlanetGreenie", 9.25, "AssassinPark", 17.3, "MagicHills", 17.3, "DungeonThrone", 17.3)
global MINIMAP_GUESSES    := [[17.3, 0], [9.25, 0.5], [13, 2.5], [21, 2.5], [11, 3], [7.5, 3]]      ; scale neither known nor measured: the ones tried, how unlikely each is (GuessScale)
global MINIMAP_SCALE_FILE := A_ScriptDir "\Lib\Settings\minimap_scales.txt"
global MINIMAP_PATH_MIN   := 25       ; pixels: fewer = no path read
global MINIMAP_SNAP       := 12       ; degrees: the camera this close to a quarter turn is on it (reading of the arrow, a few degrees off)
global MINIMAP_JOIN       := 40       ; px: a line cut for less than this (icons over it) is one line
global MINIMAP_DOTS_MIN   := 14       ; cyan pixels of the units: fewer = scale not measured
global MINIMAP_FIT_MIN    := 0.3      ; part of the dots that must fall where the units are

; This match. mini: the path on the minimap (MinimapPath), 0 = not read, heading: what is up on
; the screen, path: the path on the screen [{ x, y, c (its color), from (px from its
; entrance) }], measured: the units told the scale, guess: the scale supposed (0 = none is),
; empty: supposed ones without a spot left, at / refused: gums placed / spots refused
; [[x, y]], rounds, next: tries made and time of the next one, done: nothing left to do,
; shots: pictures taken, by: the Magician of the last gum, waits: looks while they recharge,
; grays: looks in a row with a gray button on all of them, why: what the last ones showed
global gums := NoGums()

NoGums() => { mini: 0, heading: 0, path: [], measured: false, guess: 0, empty: Map(), at: [], plan: [], refused: [], rounds: 0, next: 0, done: false, shots: 0, by: 0, waits: 0, grays: 0, why: "" }

; Start of the placements: the minimap is read now, the units will be over its path
ResetGums() {
    global gums := NoGums()
    if !SlotWithOption("Magician")
        return
    if InStadiumMatch() {
        gums.path := StadiumGumPath(), gums.plan := PlanStadiumGums()
        AddToLog("Magician: " (gums.path.Length ? "path known by the arrows, " gums.plan.Length " spot(s) kept for the gums" GumPlanText() : "path not known, gum placed near him"))
        return
    }
    zone := R_MINIMAP.Clone(), heading := MinimapArrowHeading(&zone), m := MINIMAP_INSIDE
    if (heading != "") {
        quarter := Round(heading / 90) * 90
        gums.heading := Abs(heading - quarter) <= MINIMAP_SNAP ? quarter : heading
        gums.mini := RiftCut(MinimapPath(GridColors(m.x, m.y, m.size, m.size), (zone[1] + zone[3]) / 2 - SCREEN_TO_CLIENT_X, (zone[2] + zone[4]) / 2 - SCREEN_TO_CLIENT_Y))
    }
    AddToLog("Magician: " (!IsObject(gums.mini) ? "path not read on the minimap, gum placed near him"
        : "path read (" gums.mini.pts.Length " points" (gums.mini.portals ? "" : ", entrance not seen") "), "
        . ((k := KnownMinimapScale()) ? "scale " Round(k, 2) : "scale to measure with the units")))
}

; ==============================================================================
; When
; ==============================================================================

; After his slot's placements (placing: other units still to come), then at a safe moment
; (UnitEvents, Upgrade.ahk)
GumTick(placing := false) {
    static busy := false
    if (busy || gums.done || A_TickCount < gums.next || !SlotWithOption("Magician"))
        return
    placed := false
    for unit in successfulCoordinates
        placed := placed || UnitOption(unit) = "Magician"
    if (!placed || UnitClickDueWithin(GUM_CLICK_ROOM) || TimeStopped() || !GumPathReady(placing))
        return
    busy := true
    try PlaceGums()
    finally busy := false
}

; The gums, one after the other, until the game says there is none left
PlaceGums() {
    start := A_TickCount, result := ""
    loop GUM_TRIES {
        if !IsObject(spot := NextGumSpot()) {
            if (gums.guess && GuessScale(true))
                continue
            gums.done := true
            AddToLog("Magician: " (gums.at.Length ? "no other spot for a gum" : "no spot for a gum: the path is out of reach or under the units"))
            break
        }
        if (A_TickCount - start > GUM_TIME_MAX)
            break
        PlacementChecks()
        result := ThrowGum(spot[1], spot[2])
        if (result = "refused") {
            gums.refused.Push(spot)
            if (gums.refused.Length >= GUM_REFUSED_MAX) {
                gums.done := true
                AddToLog("Magician: " GUM_REFUSED_MAX " spots refused, no other try")
                break
            }
            if gums.guess
                GuessScale()
            continue
        }
        if (result = "notready")                 ; another Magician may be ready
            continue
        if (result != "placed")
            break
        gums.at.Push(spot), gums.grays := 0
        AddToLog("Magician: gum " gums.at.Length " placed at X" spot[1] " Y" spot[2] (spot.Length > 2 ? ", " Round(spot[3]) " px from the entrance of the path" : ""))
        if (gums.at.Length >= GUM_MAX) {
            gums.done := true
            break
        }
        if gums.guess
            GuessScale()
    }
    if (result = "limit") {
        gums.done := true
        AddToLog("Magician: no gum left on this map, for any Magician" (gums.at.Length ? "" : " (none placed by the macro)"))
    }
    SendGameKey("q")                             ; nothing left in hand: it would take the clicks on the units
    CloseOpenPanel()
    ParkMouse()
    if gums.done
        return
    if ((result = "recharge" || result = "notready") && ++gums.waits <= GUM_RECHARGE_MAX) {
        gums.next := A_TickCount + GUM_RECHARGE_WAIT
        return
    }
    if (++gums.rounds >= GUM_ROUNDS_MAX) {
        gums.done := true
        AddToLog("Magician: no gum could be placed in this match")
    }
    gums.next := A_TickCount + GUM_ROUND_WAITS[Min(gums.rounds, GUM_ROUND_WAITS.Length)]
}

; One gum on the spot: "placed", "refused", "limit" (none left, for any of them), "recharge"
; (none is ready yet), "notready" (this one is not), "later" (he can't be opened, or has no button)
ThrowGum(x, y) {
    if gums.at.Length
        WaitUntil(() => !Seen(GumPlaced, R_GUM_TEXT, , , true), 4000, 100)       ; the text of the one before
    SendGameKey("q")
    if !IsObject(who := OpenMagician(x, y, &why)) {
        if (why != gums.why) {                   ; 28/12/2026: 1 gum of 3, and nothing told why
            gums.why := why
            AddToLog("Magician: no gum for now: " why)
            GumShot("NoButton")
        }
        if InStr(why, "gray")
            return gums.at.Length && ++gums.grays >= GUM_GRAY_MAX ? "limit" : gums.at.Length ? "recharge" : "later"
        gums.grays := 0
        return InStr(why, "recharges") ? "recharge" : "later"
    }
    small := !AbilityKeySeen()
    ClickPoint(SkyArkPt())
    limit := () => Seen(GumLimit, R_GUM_TEXT, , , true)
    if WaitUntil(() => limit() || !UpgradeTabOpened(), GUM_LIMIT_WAIT, 50) && limit()
        return "limit"
    if (UpgradeTabOpened() && UnderUnitPanel(x, y))
        ClickPoint(PT_CLOSE_UPGRADE)             ; his panel covers the spot
    HoverPoint(x, y)
    Sleep(GUM_HOLD_WAIT)
    if limit()
        return "limit"
    if !gums.shots
        GumShot("InHand")
    BetterClick(x, y)
    if WaitUntil(() => Seen(GumPlaced, R_GUM_TEXT, , , true), GUM_PLACED_WAIT, 50) {
        GumShot("Placed")
        gums.by := who
        return "placed"
    }
    if small {                                   ; the click on the small button did nothing: it recharged, the spot is not refused
        who.gumWait := A_TickCount + 3 * GUM_RECHARGE_WAIT
        return "notready"
    }
    GumShot("Refused")
    return "refused"
}

; Opens a Magician whose gum button can be used: the closest to the spot first, the one of the
; last gum at the end (he recharges). 0 = none, why: what they showed
OpenMagician(x, y, &why := "") {
    list := [], n := 0, gray := 0, wait := 0, shut := 0, why := ""
    for unit in successfulCoordinates {
        if (UnitOption(unit) != "Magician")
            continue
        d := (unit.x - x) ** 2 + (unit.y - y) ** 2 + (unit = gums.by ? 10 ** 7 : 0), at := 1
        while (at <= list.Length && list[at].d <= d)
            at++
        list.InsertAt(at, { unit: unit, d: d })
    }
    for m in list {
        if (A_Index > 4)
            break
        n++
        if (m.unit.HasOwnProp("gumWait") && A_TickCount < m.unit.gumWait)
            wait++
        else if !OpenUnitPanel(m.unit)
            shut++
        else if WaitUntil(() => AbilityKeySeen() || AbilityKeySmall(), FUSION_PANEL_WAIT, 50) {
            ; drawn smaller: it recharges, or is ready all the same (Griffin, Chrollo): pressed as it is
            if (!AbilityKeySeen() || WaitUntil(GumButtonLit, 400, 50))
                return m.unit
            gray++
        }
    }
    why := n && gray = n ? "the button of the " n " is gray" : wait || gray ? "the button recharges"
        : shut = n ? "not opened" : "no button in his panel"
    return 0
}

; "Gum" in white on his button: it can be used. Gray = no gum left. dx, dy, shot: tests only
GumButtonLit(dx := 0, dy := 0, shot := true) {
    white := 0
    for c in GridColors(294, 296 + AbilityDy(), 52, 34, 1, dx, dy, shot)
        white += Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 225
    return white >= 60                           ; 243 and 328 on the captures, 0 when gray
}

GumRadius() => InStadiumMatch() ? GUM_RADIUS_STADIUM : GUM_RADIUS

UnderUnitPanel(x, y) => x < 360 && y > 145 && y < 405

GumShot(what) {
    if (++gums.shots <= 6)
        SaveDebugCapture("Gum" what, , true)
}

; ==============================================================================
; Which spot
; ==============================================================================

; The next spot [x, y, px from the entrance], 0 = none left: on the path, away from the
; units, the other gums and the refused spots. A path without a gum first, then the closest
; to GUM_INSIDE radiuses from its entrance
NextGumSpot() {
    r := GumRadius(), onPath := Map()
    if !gums.path.Length
        return SpotNearMagician(r)
    for s in gums.plan
        if GumSpotFree(s[1], s[2], r, 0.8 * GUM_PLAN_NEAR, GUM_GAP_UNIT)
            return s
    for at in gums.at {
        there := Map()
        for pt in gums.path
            if ((pt.x - at[1]) ** 2 + (pt.y - at[2]) ** 2 <= r * r)
                there[pt.c] := true
        for c in there
            onPath[c] := (onPath.Has(c) ? onPath[c] : 0) + 1
    }
    stadium := InStadiumMatch() && IsObject(stadiumWallGrid)
    if (stadium && IsObject(best := FarGumSpot(r)))
        return best
    for pass in [[GUM_APART, GUM_UNIT_GAP], [GUM_APART, GUM_UNIT_GAP_MIN], [1, GUM_UNIT_GAP_MIN], [stadium ? 0.8 * GUM_PLAN_NEAR : 1, GUM_UNIT_GAP_MIN]] {
        best := 0, bestD := 0
        for pt in gums.path {
            if (stadium && !GumGroundOk(pt.x, pt.y))
                continue
            d := Abs(pt.from - GUM_INSIDE * r) + (onPath.Has(pt.c) ? onPath[pt.c] * 100000 : 0)
            if ((!best || d < bestD) && GumSpotFree(pt.x, pt.y, r, pass[1], pass[2]))
                best := pt, bestD := d
        }
        if best
            return [best.x, best.y, best.from]
    }
    return stadium ? GumBesidePath(r) : 0
}

; Stadium, a spot kept for a gum was refused: another one, the farthest from the gums already there
FarGumSpot(r) {
    best := 0, top := 0
    for s in GumChoices(GUM_SPREAD_BESIDE) {
        d := GUM_SPREAD
        for at in gums.at
            d := Min(d, Sqrt((at[1] - s[1]) ** 2 + (at[2] - s[2]) ** 2))
        score := d + Min(GumFar(s[1], s[2]), GUM_BASE_FULL) / 30
        if (score > top && GumSpotFree(s[1], s[2], r, 0.8 * GUM_PLAN_NEAR, GUM_UNIT_GAP_MIN))
            best := s, top := score
    }
    return best
}

GumSpotFree(x, y, r, apart, unitGap) => UnitSpotOk(x, y, HILL_BOUNDS) && !NearPoint(gums.at, x, y, apart * r)
    && !NearPoint(gums.refused, x, y, GUM_STEP * r) && !NearOtherUnit(x, y, unitGap)

; No path known: around the first Magician
; (Stadium: the farthest from the core)
SpotNearMagician(r) {
    stadium := InStadiumMatch(), core := StadiumCenter(), best := 0, bestD := 0
    for unit in successfulCoordinates
        if (UnitOption(unit) = "Magician")
            for k in stadium ? [0.6, 1, 1.6] : [0.6, 1]
                loop 8 {
                    a := 6.283185 * (A_Index - 1) / 8, x := Round(unit.x + k * r * Cos(a)), y := Round(unit.y + k * r * Sin(a))
                    if !GumSpotFree(x, y, r, 1, GUM_UNIT_GAP_MIN)
                        continue
                    if !stadium
                        return [x, y]
                    if ((d := (x - core[1]) ** 2 + (y - core[2]) ** 2) > bestD)
                        best := [x, y], bestD := d
                }
    return best
}

; ==============================================================================
; Where he goes (Heaven's Stadium)
; ==============================================================================

; His slot: by the way in, moved along the path only as far as needed to be GUM_SURE px from
; all the spots kept for the gums. The units of the slots before take the way in: he ended up
; on the other side of the base (29/12/2026 12:59). No spot kept, or refused too often: with
; the other units
PlaceMagicians(slot, s, lotus) {
    global CoordToTest
    placed := 0
    if (InStadiumMatch() && gums.plan.Length && IsObject(stadiumWayIn)) {
        refused := [], mainList := CoordToTest, CoordToTest := []
        try placed := PlaceOnSpots(slot, s, 0, () => refused.Length < GUM_MAGE_REFUSED ? NextMagicianSpot() : 0, (x, y, ok) => ok ? 0 : refused.Push([x, y]), &none)
        finally CoordToTest := mainList
        for unit in SlotUnits(slot)
            AddToLog("Magician: at X" unit.x " Y" unit.y ", " Round(Sqrt(WayInDist([unit.x, unit.y]))) " px from the way in, his farthest gum " Round(FarthestGum(unit.x, unit.y)) " px away")
        if !none
            return placed
        AddToLog("Magician: no other spot by the path, placed with the other units")
    }
    StartLotusSlot(lotus)
    return PlaceLotusUnits(slot, s, lotus, placed, s.count)
}

; The free spot the closest to the way in, 0 = none left
NextMagicianSpot() {
    best := 0, bestD := 0, n := GUM_MAGE_FAR // GUM_MAGE_STEP, room := Floor(SPOT_ROOM * UnitGap())
    loop 2 * n + 1 {
        x := stadiumWayIn[1] + (A_Index - n - 1) * GUM_MAGE_STEP
        loop 2 * n + 1 {
            y := stadiumWayIn[2] + (A_Index - n - 1) * GUM_MAGE_STEP, d := Sqrt(WayInDist([x, y])) + SPOT_DOUBT_PX * SpotDoubt(x, y)
            if (d > GUM_MAGE_FAR || (best && d >= bestD) || !MagicianNear(x, y) || !UnitSpotOk(x, y) || OnKnownRock(x, y)
                || CoordAlreadyTested(x, y) || NearOwnWall(x, y, GUM_WALL_GAP) || TooCloseToBigUnit(x, y) || NearOtherUnit(x, y, room))
                continue
            best := [x, y], bestD := d
        }
    }
    return best
}

MagicianNear(x, y) => FarthestGum(x, y) <= GUM_SURE

FarthestGum(x, y) {
    far := 0
    for s in gums.plan
        far := Max(far, Sqrt((s[1] - x) ** 2 + (s[2] - y) ** 2))
    return far
}

; A unit placed there would be under a gum
OnGum(x, y) => NearPoint(gums.at, x, y, GUM_GAP_UNIT) || (!gums.done && NearPoint(gums.plan, x, y, GUM_GAP_UNIT))

NearPoint(list, x, y, r) {
    for pt in list
        if ((pt[1] - x) ** 2 + (pt[2] - y) ** 2 < r * r)
            return true
    return false
}

; ==============================================================================
; The path
; ==============================================================================

; gums.path is known, or there is none to know. placing: other units still to come, they may
; tell the scale of the minimap
GumPathReady(placing) {
    if (!IsObject(gums.mini) || gums.measured)
        return true
    CloseOpenPanel()                             ; a unit selected: its range covers the minimap
    Sleep(150)
    if (k := MeasureMinimapScale())
        gums.measured := true, gums.guess := 0, KeepMinimapScale(k)
    else if !(k := KnownMinimapScale()) {
        if !placing
            GuessScale()
        return !placing
    }
    gums.path := PathOnScreen(gums.mini, gums.heading, k)
    return true
}

; The scale is only supposed: the one that agrees the most with the game's answers (a gum
; refused on the path it gives, or placed away from it, is against it). none: no spot left
; with the present one. false = no other one
GuessScale(none := false) {
    if none
        gums.empty[gums.guess] := true
    best := 0, bestCost := 0
    for g in MINIMAP_GUESSES {
        if gums.empty.Has(g[1])
            continue
        path := PathOnScreen(gums.mini, gums.heading, g[1]), cost := g[2]
        for at in gums.at
            d := OffPath(path, at), cost += d > 45 ? 3 : d > 25 ? 1 : 0
        for at in gums.refused
            cost += OffPath(path, at) <= 12 ? 1.5 : 0
        if (!best || cost < bestCost)
            best := g[1], bestCost := cost, bestPath := path
    }
    if !best
        return false
    if (best != gums.guess)
        AddToLog("Magician: scale of the minimap not known, " Round(best, 2) " tried")
    gums.guess := best, gums.path := bestPath
    return true
}

OffPath(path, at) {
    best := 9999 ** 2
    for pt in path
        best := Min(best, (pt.x - at[1]) ** 2 + (pt.y - at[2]) ** 2)
    return Sqrt(best)
}

; Heaven's Stadium: the arrow of the vote that comes in by the way left by the walls, outside
; the circle the enemies shoot the base from (GUM_BASE). from: px along the path from its end
; the farthest from the base
StadiumGumPath() {
    if (!IsObject(stadiumWallGrid) || !IsObject(stadiumWayIn))
        return []
    g := stadiumWallGrid, line := MiddleOfPath(GumArrow(g), 20, 10), way := [], long := 0, cut := false
    if !line.Length
        return []
    near := line[1]
    for pt in line
        if (GumFar(pt.x, pt.y) < GumFar(near.x, near.y))
            near := pt
    FromEntrance(line, [near.x, near.y])         ; px from the core's end, along the arrow
    loop 2 {
        for pt in line {
            pt.x := Round(pt.x), pt.y := Round(pt.y), d := GumFar(pt.x, pt.y)
            if cut
                pt.from := d
            if (pt.from < 9999 && d >= GUM_BASE)
                long := Max(long, pt.from), way.Push(pt)
        }
        if way.Length
            break
        cut := true                              ; the arrow seen does not touch the way in: measured from the core
    }
    for pt in way
        pt.from := long - pt.from
    return way
}

GumArrow(g) {
    pts := []
    for pt in WayInPath(g, stadiumPathsKept, stadiumWayIn, GUM_ARROW_FAR)
        if ((pt[1] - stadiumWayIn[1]) ** 2 + (pt[2] - stadiumWayIn[2]) ** 2 <= GUM_REACH ** 2)
            pts.Push([Round(pt[1]), Round(pt[2]), 1])
    ; the arrow stops too early: straight on, away from the core
    far := 0, d := GumFar(stadiumWayIn[1], stadiumWayIn[2])
    for pt in pts
        far := Max(far, GumFar(pt[1], pt[2]))
    if (far < Max(GUM_BASE_FULL, d + 30) && d > 20 && (far := d))
        while ((far += 10) <= Max(GUM_BASE_FULL, d) + GUM_RADIUS_STADIUM && far - d <= GUM_REACH)
            pts.Push([Round(g.cx + (stadiumWayIn[1] - g.cx) * far / d), Round(g.cy - WALL_DISK_DY + (stadiumWayIn[2] - g.cy + WALL_DISK_DY) * far / d), 1])
    return pts
}

; px from the core
GumFar(x, y) => Sqrt((x - stadiumWallGrid.cx) ** 2 + (y - stadiumWallGrid.cy + WALL_DISK_DY) ** 2)

; The spots of the gums [x, y, px from the end of the path]: the three the farthest from each other
; (user 29/12/2026: "much too close still, spread them even more"), GUM_SPREAD px at most, then the
; farthest from the base. A short path: beside it too, one side then the other
PlanStadiumGums() {
    best := SpreadGums(GumChoices(0))
    if (best.gap < GUM_SPREAD_LOW && (wide := SpreadGums(GumChoices(GUM_SPREAD_BESIDE))).gap >= best.gap + 10)
        best := wide
    return best.plan
}

; The spots looked at, one every GUM_SPREAD_STEP px of the path. beside: px beside it, 0 = on it only
GumChoices(beside) {
    list := []
    for pt in gums.path {
        if !NearPoint(list, pt.x, pt.y, GUM_SPREAD_STEP) && GumGroundOk(pt.x, pt.y)
            list.Push([pt.x, pt.y, pt.from])
    }
    if beside
        for pt in list.Clone()
            loop 8 {
                a := 0.785398 * (A_Index - 1), x := Round(pt[1] + beside * Cos(a)), y := Round(pt[2] + beside * Sin(a)), off := 9999
                for on in gums.path
                    off := Min(off, (on.x - x) ** 2 + (on.y - y) ** 2)
                if (off >= (beside - 8) ** 2 && !NearPoint(list, x, y, GUM_SPREAD_STEP) && GumGroundOk(x, y))
                    list.Push([x, y, pt[3]])
            }
    return list
}

; GUM_MAX spots of the list: { plan, gap: px between the two closest }. No room for all of them
; GUM_PLAN_NEAR apart: two, or one
SpreadGums(list) {
    n := list.Length, far := [], best := { plan: [], gap: 0 }, top := 0
    for s in list
        far.Push(Min(GumFar(s[1], s[2]), GUM_BASE_FULL))
    Gap(a, b) => Sqrt((list[a][1] - list[b][1]) ** 2 + (list[a][2] - list[b][2]) ** 2)
    loop n {
        i := A_Index
        loop n - i {
            j := i + A_Index, ij := Gap(i, j)
            if (Min(ij, GUM_SPREAD) + 40 < top)              ; can't be better any more
                continue
            loop n - j {
                k := j + A_Index, d := Min(ij, Gap(i, k), Gap(j, k), GUM_SPREAD)
                if (d >= GUM_PLAN_NEAR * GUM_RADIUS_STADIUM && (score := d + (far[i] + far[j] + far[k]) / 30) > top)
                    top := score, best := { plan: [list[i], list[j], list[k]], gap: d }
            }
        }
    }
    if (!best.plan.Length && n) {
        one := two := 1
        for s in list {
            if (s[3] < list[one][3])
                one := A_Index
        }
        for s in list
            if (Gap(one, A_Index) > Gap(one, two))
                two := A_Index
        best.plan := Gap(one, two) >= GUM_PLAN_NEAR * GUM_RADIUS_STADIUM ? [list[one], list[two]] : [list[one]]
    }
    plan := []                                               ; the farthest along the path first
    for s in best.plan {
        at := 1
        while (at <= plan.Length && plan[at][3] <= s[3])
            at++
        plan.InsertAt(at, s)
    }
    best.plan := plan
    return best
}

; Stadium: nothing of the map or of our walls there, and not in the circle the enemies shoot from
GumGroundOk(x, y, base := GUM_BASE) => UnitSpotOk(x, y, HILL_BOUNDS) && GumFar(x, y) >= base
    && Abs(x - stadiumWallGrid.cx) <= GUM_ARROW_FAR && Abs(y - stadiumWallGrid.cy) <= GUM_ARROW_FAR
    && !NearOwnWall(x, y, GUM_WALL_GAP) && !OnStadiumRock(stadiumWallGrid, x, y, 0)

; Stadium, no spot left on the path itself: beside it, the closest to its far end
GumBesidePath(r) {
    for base in [GUM_BASE, GUM_BASE_LAST]
        for off in GUM_BESIDE {
            best := 0
            for pt in gums.path
                loop 8 {
                    a := 0.785398 * (A_Index - 1), x := Round(pt.x + off * Cos(a)), y := Round(pt.y + off * Sin(a))
                    if ((!best || pt.from < best[3]) && GumGroundOk(x, y, base) && GumSpotFree(x, y, r, 0.8 * GUM_PLAN_NEAR, GUM_UNIT_GAP_MIN))
                        best := [x, y, pt.from]
                }
            if best
                return best
        }
    return 0
}

NearOwnWall(x, y, gap) {
    g := stadiumWallGrid
    for w in stadiumWalls
        if (w.vertical ? Abs(x - w.x) < gap && Abs(y - w.y) < g.ch / 2 + gap : Abs(y - w.y) < gap && Abs(x - w.x) < g.cw / 2 + gap)
            return true
    return false
}

GumPlanText() {
    text := ""
    for s in gums.plan
        text .= (A_Index = 1 ? ": " : " ") s[1] "," s[2]
    return text
}

; Other maps: { x, y (the player), pts: [{ x, y, c, from }] (middle of the lines, client; from:
; minimap px along the path from its entrance, 9999 = not known), portals: entrances seen, ways: colour -> [x, y] of them },
; 0 when there is no line. colors: MINIMAP_INSIDE, ax, ay: about where the player's arrow is.
MinimapPath(colors, ax, ay) {
    m := MINIMAP_INSIDE, pts := [], x1 := y1 := 9999, x2 := y2 := 0
    for i, c in colors {
        x := m.x + Mod(i - 1, m.size), y := m.y + (i - 1) // m.size
        if (kind := PathColor(c))
            pts.Push([x, y, kind])
        else if (Abs(x - ax) <= 6 && Abs(y - ay) <= 6 && Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 190)
            x1 := Min(x1, x), x2 := Max(x2, x), y1 := Min(y1, y), y2 := Max(y2, y)
    }
    if (pts.Length < MINIMAP_PATH_MIN)
        return 0
    if (x2 && x2 - x1 <= 10 && y2 - y1 <= 10)
        ax := (x1 + x2) / 2, ay := (y1 + y2) / 2
    line := MiddleOfPath(pts, 3, 0.7)
    PathUnderArrow(line, ax, ay)
    ways := MinimapPortals(pts), byColor := Map()
    for pt in line {
        if !byColor.Has(pt.c)
            byColor[pt.c] := []
        byColor[pt.c].Push(pt)
    }
    line := []
    for kind, part in byColor {
        if (!ways.Has(kind) && (ways.Count || kind != 1) && byColor.Count > 1)
            continue                             ; blue dots: another player's units, not a path
        FromEntrance(part, ways.Has(kind) ? ways[kind] : [ax, ay])      ; not seen: the player appears near the entrance on every map
        line.Push(part*)
    }
    return { x: ax, y: ay, pts: line, portals: ways.Count, ways: ways }
}

; The icons of the entrances, a round spiral at the end of each path, of its color: color =>
; [x, y]. A full disc with almost nothing around it (804 captures: never another place)
MinimapPortals(pts) {
    static disc := [], around := []
    if !disc.Length
        loop 289 {
            x := Mod(A_Index - 1, 17) - 8, y := (A_Index - 1) // 17 - 8, d := Sqrt(x * x + y * y)
            if (d >= 2.9 && d <= 4.2)
                disc.Push(y * 1000 + x)
            else if (d >= 6.4 && d <= 7.6)
                around.Push(y * 1000 + x)
        }
    kinds := Map(), found := Map(), best := Map()
    for pt in pts
        kinds[pt[2] * 1000 + pt[1]] := pt[3]
    for pt in pts {
        k := pt[2] * 1000 + pt[1], c := pt[3], n := 0, out := 0
        for d in disc
            n += kinds.Get(k + d, 0) = c
        if (n < 0.4 * disc.Length)
            continue
        for d in around
            out += kinds.Get(k + d, 0) = c
        score := n / disc.Length - 2 * out / around.Length
        if (score >= (c = 1 ? 0.4 : 0.3) && score > best.Get(c, 0))           ; the green one has fewer gaps
            best[c] := score, found[c] := [pt[1], pt[2]]
    }
    return found
}

; pt.from of every point of one path: how far it is from "start", along the line
FromEntrance(line, start) {
    cells := Map(), todo := [], size := 3, near := 0, nearD := 0
    for pt in line {
        k := Floor(pt.x / size) * 1000 + Floor(pt.y / size), pt.from := -1
        if !cells.Has(k)
            cells[k] := []
        cells[k].Push(pt)
        d := Sqrt((pt.x - start[1]) ** 2 + (pt.y - start[2]) ** 2)
        if (d <= 9)
            pt.from := d, todo.Push(pt)
        if (!near || d < nearD)
            near := pt, nearD := d
    }
    if !todo.Length
        near.from := nearD, todo.Push(near)
    loop {
        i := 0
        while (++i <= todo.Length) {
            at := todo[i], cx := Floor(at.x / size), cy := Floor(at.y / size)
            loop 9 {
                k := (cx + Mod(A_Index, 3) - 1) * 1000 + cy + (A_Index - 1) // 3 - 1
                if !cells.Has(k)
                    continue
                for q in cells[k]
                    if ((d := Sqrt((q.x - at.x) ** 2 + (q.y - at.y) ** 2)) <= 2.2 && (q.from < 0 || at.from + d < q.from - 0.01))
                        q.from := at.from + d, todo.Push(q)
            }
        }
        ; the part of a line behind an icon: from its closest point to the rest
        best := 0, bestD := MINIMAP_JOIN
        for pt in line
            if (pt.from < 0)
                for q in line
                    if (q.from >= 0 && (d := Sqrt((q.x - pt.x) ** 2 + (q.y - pt.y) ** 2)) < bestD)
                        best := pt, bestD := d, from := q.from + d
        if !best
            break
        best.from := from, todo := [best]
    }
    for pt in line
        if (pt.from < 0)
            pt.from := 9999
}

; Lines of the minimap: 1 green, 2 purple, 3 blue, 4 red, 0 something else (the dots of the
; units are lighter blue / cyan)
PathColor(c) {
    r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
    if (g >= 110 && b <= 70 && r <= 130 && g - r >= 70)
        return 1
    if (r >= 90 && r <= 190 && g <= 60 && b >= 130 && b - g >= 100)
        return 2
    if (r <= 30 && g >= 40 && g <= 110 && b >= 140 && b - g >= 80)
        return 3
    return r >= 140 && g <= 40 && b >= 30 && b <= 110 && r - b >= 80 ? 4 : 0
}

; Points brought to the middle of their line (the mean of those within r, same colour),
; one every "apart" px
MiddleOfPath(pts, r, apart) {
    line := [], cells := Map(), done := Map(), size := r
    for pt in pts {
        k := (pt[1] // size) * 100000 + (pt[2] // size) * 10 + pt[3]
        if !cells.Has(k)
            cells[k] := []
        cells[k].Push(pt)
    }
    for pt in pts {
        n := 0, sx := 0, sy := 0
        loop 9 {
            k := (pt[1] // size + Mod(A_Index, 3) - 1) * 100000 + (pt[2] // size + (A_Index - 1) // 3 - 1) * 10 + pt[3]
            if cells.Has(k)
                for q in cells[k]
                    if ((q[1] - pt[1]) ** 2 + (q[2] - pt[2]) ** 2 <= r * r)
                        n++, sx += q[1], sy += q[2]
        }
        x := sx / n, y := sy / n, k := Round(x / apart) * 1000000 + Round(y / apart) * 10 + pt[3]
        if !done.Has(k)
            done[k] := true, line.Push({ x: x, y: y, c: pt[3] })
    }
    return line
}

; The player's arrow hides the path under it: the lines that end around it are joined (not
; those that pass beside it)
PathUnderArrow(line, ax, ay) {
    ends := []                                   ; groups of points 3 to 10 px from the arrow, their closest one
    for pt in line {
        d := Sqrt((pt.x - ax) ** 2 + (pt.y - ay) ** 2)
        if (d <= 3)
            return                               ; seen there: nothing hidden
        if (d > 10)
            continue
        found := 0
        for e in ends
            if ((e.x - pt.x) ** 2 + (e.y - pt.y) ** 2 <= 5 ** 2) {
                found := e
                break
            }
        if !found
            ends.Push({ x: pt.x, y: pt.y, c: pt.c, d: d })
        else if (d < found.d)
            found.x := pt.x, found.y := pt.y, found.c := pt.c, found.d := d
    }
    for e in ends {
        n := 0, away := 0                        ; the points after an end are all farther from the arrow
        for pt in line
            if (pt.c = e.c && (pt.x - e.x) ** 2 + (pt.y - e.y) ** 2 <= 6 ** 2)
                n++, away += ((pt.x - e.x) * (e.x - ax) + (pt.y - e.y) * (e.y - ay)) / e.d
        e.stops := away / n >= 1.5
    }
    best := 0, facing := -0.2                    ; the two that face each other the most
    for i, a in ends
        for j, b in ends
            if (j > i && a.stops && b.stops && (turn := ((a.x - ax) * (b.x - ax) + (a.y - ay) * (b.y - ay)) / (a.d * b.d)) < facing)
                best := [a, b], facing := turn
    if !best
        return
    a := best[1], b := best[2], n := Ceil(Sqrt((a.x - b.x) ** 2 + (a.y - b.y) ** 2) / 0.7)
    loop n - 1
        line.Push({ x: a.x + (b.x - a.x) * A_Index / n, y: a.y + (b.y - a.y) * A_Index / n, c: a.c })
}

; From the minimap to the screen: the player is in the middle, "heading" is up, k: screen
; px for one of the minimap
PathOnScreen(mini, heading, k) {
    a := heading * 0.01745329252, center := PlacementCenter(), pts := []
    for pt in mini.pts {
        dx := pt.x - mini.x, dy := pt.y - mini.y
        x := center[1] + (dx * Cos(a) + dy * Sin(a)) * k, y := center[2] + (dy * Cos(a) - dx * Sin(a)) * k
        if (x > 0 && x < 800 && y > 0 && y < 600)
            pts.Push({ x: Round(x), y: Round(y), c: pt.c, from: pt.from * k })
    }
    return pts
}

; ==============================================================================
; The scale of the minimap
; ==============================================================================

; Our units are cyan dots on the minimap (dark blue: another player's): the scale that puts
; the units placed on these dots. 0 = can't tell (few units, all around the player).
MeasureMinimapScale(dx := 0, dy := 0, shot := true) {
    m := MINIMAP_INSIDE, on := Map(), center := PlacementCenter()
    a := gums.heading * 0.01745329252, ax := gums.mini.x, ay := gums.mini.y
    free := (x, y) => x >= m.x && x < m.x + m.size && y >= m.y && y < m.y + m.size && (Abs(x - ax) > 5 || Abs(y - ay) > 5)       ; not under the player's arrow
    for i, c in GridColors(m.x, m.y, m.size, m.size, 1, dx, dy, shot) {
        r := (c >> 16) & 0xFF, b := c & 0xFF
        if (b < 200 || ((c >> 8) & 0xFF) < 170 || r > 90 || b - r < 130)
            continue
        x := m.x + Mod(i - 1, m.size), y := m.y + (i - 1) // m.size
        if free(x, y)
            on[y * 1000 + x] := true
    }
    if (on.Count < MINIMAP_DOTS_MIN)
        return 0
    fits := [], best := 0, k := 5
    while (k < 27) {
        hit := 0, miss := 0, done := Map()
        for unit in successfulCoordinates {
            ux := (unit.x - center[1]) / k, uy := (unit.y - center[2]) / k
            x := Round(ax + ux * Cos(a) - uy * Sin(a)), y := Round(ay + ux * Sin(a) + uy * Cos(a))
            loop 21 {
                px := x + Mod(MINIMAP_DOT[A_Index], 5) - 2, py := y + MINIMAP_DOT[A_Index] // 5 - 2, cell := py * 1000 + px
                if (done.Has(cell) || !free(px, py))
                    continue
                done[cell] := true
                if on.Has(cell)
                    hit++
                else
                    miss++
            }
        }
        fits.Push([k, hit / (on.Count + miss)])
        if (!best || fits[fits.Length][2] > best[2])
            best := fits[fits.Length]
        k *= 1.025
    }
    if (best[2] < MINIMAP_FIT_MIN)
        return 0
    for f in fits                                ; as good far from it: not sure
        if (Abs(Ln(f[1] / best[1])) > 0.15 && f[2] > 0.8 * best[2])
            return 0
    ; the middle of the best ones
    sum := 0, n := 0
    for f in fits
        if (Abs(Ln(f[1] / best[1])) <= 0.15 && f[2] >= 0.93 * best[2])
            sum += f[1], n++
    return sum / n
}
global MINIMAP_DOT := [1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 21, 22, 23]      ; a dot: 5 x 5 px without its corners

; The scale known for this map, 0 = none. Measured ones first
KnownMinimapScale() {
    key := SetupKeyFor(lastMapKey)
    try loop parse FileRead(MINIMAP_SCALE_FILE, "UTF-8"), "`n", "`r" {
        part := StrSplit(A_LoopField, " ")
        if (part.Length = 2 && part[1] = key && IsNumber(part[2]) && part[2] >= 4 && part[2] <= 30)
            return Number(part[2])
    }
    return MINIMAP_SCALES.Has(key) ? MINIMAP_SCALES[key] : 0
}

KeepMinimapScale(k) {
    key := SetupKeyFor(lastMapKey), known := KnownMinimapScale()
    AddToLog("Magician: scale of the minimap measured with the units: " Round(k, 2) (known ? " (known: " Round(known, 2) ")" : ""))
    if (key = "" || key = "Normal" || (known && Abs(k / known - 1) <= 0.04))
        return
    text := ""
    try loop parse FileRead(MINIMAP_SCALE_FILE, "UTF-8"), "`n", "`r"
        if (A_LoopField != "" && StrSplit(A_LoopField, " ")[1] != key)
            text .= A_LoopField "`n"
    try {
        f := FileOpen(MINIMAP_SCALE_FILE, "w", "UTF-8-RAW")
        f.Write(text key " " Round(k, 2) "`n"), f.Close()
    }
}
