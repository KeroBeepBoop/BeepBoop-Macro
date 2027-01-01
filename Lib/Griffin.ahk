; ==============================================================================
; Lib/Griffin.ahk - Option "Griffin" (Griffith): fed with Buffers until he is reborn
;
; Asked by the user on 25/12/2026. The game (wiki, 25/12/2026):
; - "Sacrifice", the button of his panel (5 s between two), deletes EVERY unit in his
;   range: 1 % for each 1,000 yen spent on them (placement + upgrades).
; - 100 % (100,000 yen) of BUFF units: Griffin (Reincarnation), +100 % damage for all the
;   units of the map. Anything else in the meal gives another, damage only, form.
; - Buffers: 6 at most on the map, all the players together. The buff chain needs 4.
; So:
; - he stands alone: a spot farther from the other units than his range, and no unit of
;   another slot is placed in his range before he is reborn. He stays at level 0: his
;   upgrade makes the range bigger (20 -> 24).
; - at his turn in the upgrade order: one Buffer beside him at once, upgraded as the yen come,
;   eaten, and again. One at a time: one free place out of the 6 is enough. The last one is
;   upgraded only until the 100,000 are reached: what a unit has cost is 4 times the price on
;   its Sell button (UnitPaid). No waiting for 100,000 yen first (user 26/12/2026: "if you read
;   the cost using the sell button you dont need to wait").
; - Buffers that can't make a chain (fewer than 4 could be placed) are sold, only when he
;   is on the map and only when the name in the open panel is their slot's.
; ==============================================================================

global GRIFFIN_STUDS     := 25                 ; range supposed until his panel is read (20, more with a good grade or a trait)
global GRIFFIN_STUDS_LOW := 21.5               ; ...then this, when no spot is far enough
global GRIFFIN_PX        := 12.5               ; px on the screen for 1 of range (captures: 22.4 = 281 px)...
global GRIFFIN_PX_STAD   := 5.8                ; ...in the Stadium (24.8 = 144 px)
global GRIFFIN_MARGIN    := 25                 ; px: no other unit this close to his range either (x UnitGap)
global GRIFFIN_STAD_ZONE := { minX: 225, minY: 140, maxX: 630, maxY: 470 }      ; client: inside the Stadium's walls (elsewhere: HILL_BOUNDS)
global GRIFFIN_STEP      := 30                 ; px between two of the spots looked at
global GRIFFIN_BAD_NEAR  := 45                 ; px: no spot this close to a refused one
global GRIFFIN_TRIES     := 30                 ; refused spots at most
global GRIFFIN_FOOD      := [0.2, 0.7]         ; part of his range: the Buffers to eat are placed between the two
global GRIFFIN_FOOD_TRY  := 12                 ; spots tried for one of them
global GRIFFIN_MEALS_MAX := 30                 ; meals in a match (the big Buffers: 4 or 5 are enough)
global GRIFFIN_COOLDOWN  := 5500               ; ms between two Sacrifices
global GRIFFIN_EAT_TRIES := 3                  ; clicks on Sacrifice for one meal...
global GRIFFIN_ROUNDS    := 6                  ; ...as many times, GRIFFIN_LATER apart, before giving up (26/12/2026: given up after 3 clicks, 3 matches of 25)
global GRIFFIN_CLICK_ROOM := 8000              ; ms: not with a Buffer / Rukia click due this soon
global GRIFFIN_LATER     := 30000              ; ms before the next try when something was in the way...
global GRIFFIN_FULL      := 60000              ; ...when no Buffer can be placed (6 on the map)
global GRIFFIN_MONEY_MAX := 60000              ; ms spent waiting for the price of one
global GRIFFIN_LEVELS    := 3                  ; levels at once for a Buffer...
global GRIFFIN_FAR       := 10                 ; ...while the yen he still needs are this many times the price of the next one
global GRIFFIN_NEED      := 100000             ; yen of Buffers for the new form...
global GRIFFIN_MORE      := 10000              ; ...and this much more each time it was not enough

; This match. slot: his, home: start point of the other units, at: { x, y } his spot (planned, then real), 0 = none, unit: him,
; reach: his range (px), read: read in his panel, own: he or his food is being placed (his
; zone does not count), refused: [[x, y]], turn: his turn in the upgrade order has come, food:
; the Buffer to eat, spent: yen eaten, need: yen he needs, full: what a maxed Buffer costs (0 = not known), meal: the last good spot for one, meals: eaten so far, lost: Buffers that
; vanished before their meal, look: he ate enough and was not looked at since, blind: the price of a meal is not known, named: times his panel had another name, next: time of the next try, done: reborn, or given up
global griffin := NoGriffin()

NoGriffin() => { slot: 0, home: [0, 0], at: 0, unit: 0, reach: 0, read: false, spent: 0, need: GRIFFIN_NEED, full: 0, own: false, refused: [], turn: false, food: 0, meal: 0, meals: 0, lost: 0, look: false, blind: false, named: 0, rounds: 0, next: 0, done: false, told: Map(), shots: 0 }

ResetGriffin() {
    global griffin := NoGriffin()
}

; He is in the team and may still eat: the Buffers outside a chain are for him
GriffinEats() => !griffin.done && SlotWithOption("Griffin")

GriffinReach(studs) => studs * (InStadiumMatch() ? GRIFFIN_PX_STAD : GRIFFIN_PX)
GriffinRoom() => griffin.reach + GRIFFIN_MARGIN * UnitGap()

; No unit of another slot there: he would eat it
InGriffinZone(x, y) => !griffin.own && !griffin.done && IsObject(griffin.at)
    && (griffin.at.x - x) ** 2 + (griffin.at.y - y) ** 2 < GriffinRoom() ** 2

; Something said once per match
GriffinTell(text, alert := false) {
    if griffin.told.Has(text)
        return
    griffin.told[text] := true
    alert ? SendAlert(text, true) : AddToLog(text)
}

GriffinStop(text) {
    griffin.done := true
    GriffinTell("Griffin: " text, true)
}

GriffinShot(what) {
    if (++griffin.shots <= 20)
        SaveDebugCapture("Griffin" what, , true)
}

; ==============================================================================
; His spot
; ==============================================================================

; Start of the placements (the known spots of the map are loaded): the place kept for him,
; the other slots may come before his. home: the start point of the other units
PlanGriffin(home) {
    if !(slots := SlotsOf("Griffin")).Length
        return
    griffin.slot := slots[1], griffin.home := home, griffin.reach := GriffinReach(GRIFFIN_STUDS)
    if (IsObject(spotNow) && spotNow.left.Has(griffin.slot))
        for spot in spotNow.left[griffin.slot]
            if GriffinSpotOk(spot.x, spot.y) {
                griffin.at := { x: spot.x, y: spot.y }
                break
            }
    if (!IsObject(griffin.at) && IsObject(spot := NextGriffinSpot()))
        griffin.at := { x: spot[1], y: spot[2] }
    if IsObject(griffin.at)
        AddToLog("Griffin: place kept at X" griffin.at.x " Y" griffin.at.y ", no other unit closer than " Round(GriffinRoom()) " px")
}

GriffinBounds() => InStadiumMatch() ? GRIFFIN_STAD_ZONE : HILL_BOUNDS

; He may stand there: every other unit, and their start point, out of his range
GriffinSpotOk(x, y) {
    room := GriffinRoom()
    if (!UnitSpotOk(x, y, GriffinBounds()) || (griffin.home[1] - x) ** 2 + (griffin.home[2] - y) ** 2 < room * room
        || InStadiumCircle(x, y) || OnOwnDefense(x, y) || OnGum(x, y) || OnKnownRock(x, y) || NearOtherUnit(x, y, room))
        return false
    near := GRIFFIN_BAD_NEAR * UnitGap()
    for bad in griffin.refused
        if ((bad[1] - x) ** 2 + (bad[2] - y) ** 2 < near * near)
            return false
    return true
}

; A spot far from the other units [x, y], 0 = none left. The place kept for him comes first
NextGriffinSpot() {
    if (griffin.refused.Length >= GRIFFIN_TRIES)
        return 0
    if (IsObject(griffin.at) && GriffinSpotOk(griffin.at.x, griffin.at.y))
        return [griffin.at.x, griffin.at.y]
    room := GriffinRoom(), b := GriffinBounds(), step := Round(GRIFFIN_STEP * UnitGap()), best := 0, bestD := 0
    y := b.minY + 1
    while (y <= b.maxY) {
        x := b.minX + 1
        while (x <= b.maxX) {
            if GriffinSpotOk(x, y) {
                d := (griffin.home[1] - x) ** 2 + (griffin.home[2] - y) ** 2
                for u in successfulCoordinates
                    d := Min(d, (u.x - x) ** 2 + (u.y - y) ** 2)
                d := Sqrt(d), d := Min(d, room + 70) - 0.1 * d       ; far enough: rather not in the corner of the screen (often out of the map)
                if (!best || d > bestD)
                    best := [x, y], bestD := d
            }
            x += step
        }
        y += step
    }
    if IsObject(best) {
        griffin.at := { x: best[1], y: best[2] }
        return best
    }
    if (griffin.reach <= GriffinReach(GRIFFIN_STUDS_LOW))
        return 0
    griffin.reach := GriffinReach(GRIFFIN_STUDS_LOW)
    return NextGriffinSpot()
}

; His slot's turn. One of him only: one is enough for the +100 %
PlaceGriffin(slot, s) {
    if (slot != griffin.slot)
        return 0
    one := s.Clone(), one.count := 1, griffin.own := true
    if (s.count > 1)
        AddToLog("Griffin: one is enough, " s.count " asked")
    if !SlotsOf("Buffer").Length
        GriffinTell("Griffin: no slot with the option Buffer in the team, he has nothing to eat", true)
    try placed := PlaceOnSpots(slot, one, 0, NextGriffinSpot, (x, y, ok) => ok ? 0 : griffin.refused.Push([x, y]), &none)
    finally griffin.own := false
    if !placed {
        griffin.at := 0
        GriffinStop("no spot far enough from the other units, he is not placed")
    }
    return placed
}

; He is on the map (OnUnitPlaced, Placement.ahk): never upgraded, his range is read
GriffinPlaced(unit) {
    griffin.unit := unit, griffin.at := { x: unit.x, y: unit.y }
    maxedCoordinates.Push(unit)
    PlacementChecks()
    if OpenUnitPanel(unit) {
        GriffinShot("Panel")
        GriffinReadRange()
    }
    CloseOpenPanel()
}

; His panel is open
GriffinReadRange() {
    if griffin.read
        return
    loop 6 {
        if ((studs := ReadUnitRange()) >= 10 && studs <= 60)
            break
        Sleep(100)
    }
    if (studs < 10 || studs > 60)
        return
    griffin.read := true, griffin.reach := GriffinReach(studs)
    AddToLog("Griffin: range " Round(studs, 1) ", " Round(griffin.reach) " px on the screen")
}

; The range of the open panel ("22.4", beside the bow), -1 when it can't be read. The dot is
; taken out, the digits are read like the yen (ReadDigits, StadiumWalls.ahk)
global RANGE_ZONE := [168, 190, 33, 20]        ; client: x, y, columns, rows
ReadUnitRange(dx := 0, dy := 0, shot := true) {
    z := RANGE_ZONE, ink := [], i := 0, last := 0, top := 3.7, high := 0.82
    colors := GridColors(z[1], z[2], z[3], z[4], 1, dx, dy, shot)
    loop z[4] {
        row := []
        loop z[3]
            c := colors[++i], row.Push(Max(0, Min(1, (Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) - 90) / 140)))
        ink.Push(row)
    }
    loop z[3] {
        x := A_Index, up := 0, low := 0
        loop z[4]
            (A_Index <= top + 14 * high - 4.5) ? up := Max(up, ink[A_Index][x]) : low := Max(low, ink[A_Index][x])
        if (up >= 0.3 || low >= 0.3)
            last := x
        if (up < 0.45)                           ; ink at the bottom only: the dot
            loop z[4]
                ink[A_Index][x] := 0
    }
    text := last ? ReadDigits(ink, 0, last + 0.5, top, 0.75, high) : ""
    return StrLen(text) = 3 ? Integer(text) / 10 : -1
}

; ==============================================================================
; Selling
; ==============================================================================
global PT_SELL := [108, 389]                   ; client: "Sell: 275¥" of the unit panel

; End of the placements: Buffers without a chain are sold, he will eat others (user 25/12/2026:
; "only when there is Griffith", and never another unit by mistake)
SellSpareBuffers() {
    if (!IsObject(griffin.unit) || griffin.done)
        return
    for slot in SlotsOf("Buffer") {
        chained := false, units := SlotUnits(slot)
        for unit in units                              ; (not bufferChains: 26/12/2026 00:53, a chain just started was sold)
            chained := chained || unit.HasOwnProp("chained")
        if chained
            continue
        if units.Length
            AddToLog("Griffin: the " units.Length " Buffer(s) of slot " slot " make no chain, sold")
        for unit in units.Clone()
            SellUnit(unit)
    }
}

; Sells this unit. Nothing is clicked when the name in the panel is not surely its slot's.
; True when it is gone
SellUnit(unit) {
    PlacementChecks()
    WaitClearPicture()
    if (!OpenUnitPanel(unit) || !WaitUntil(() => PanelNameIs(unit.slot, PanelNameProfile()) = 1, 600, 100) || !SellButtonSeen()) {
        AddToLog("The unit at X" unit.x " Y" unit.y " is not surely the Buffer of slot " unit.slot ": not sold")
        CloseOpenPanel()
        return false
    }
    GriffinShot("Sell")
    ClickPoint(PT_SELL)
    WaitUntil(() => !UpgradeTabOpened(), 1000, 50)
    CloseOpenPanel()
    if StillThere(unit) {
        GriffinShot("NotSold")
        AddToLog("The Buffer at X" unit.x " Y" unit.y " could not be sold")
        return false
    }
    ForgetEverywhere(unit)
    AddToLog("Buffer at X" unit.x " Y" unit.y " sold")
    return true
}

; The red of the Sell button around its text
SellButtonSeen(dx := 0, dy := 0, shot := true) {
    red := 0
    for c in GridColors(82, 382, 13, 4, 4, dx, dy, shot)
        red += ((c >> 16) & 0xFF) >= 130 && ((c >> 8) & 0xFF) < 80 && (c & 0xFF) < 90
    return red >= 14
}

ForgetEverywhere(unit) {
    for list in [successfulCoordinates, maxedCoordinates, hiddenUnits]
        ForgetUnit(unit, list)
}

; The unit opens, or something (a decoy, cards) hides it
StillThere(unit) {
    loop 2 {
        PlacementChecks()
        if OpenUnitPanel(unit, "", &why) {
            CloseOpenPanel()
            return true
        }
        if !cardSelectorOpened()
            break
    }
    EndMatchIfOver()
    return InStr(why, "defense") > 0
}

; ==============================================================================
; Meals
; ==============================================================================

; His turn in the upgrade order (or nothing else to upgrade)
GriffinTurn() {
    griffin.turn := true
    GriffinTick()
}

; At a safe moment (UnitEvents, Upgrade.ahk): Buffers placed beside him, maxed and eaten, one
; after the other, until he is reborn or something is in the way
GriffinTick() {
    static busy := false
    if (busy || !griffin.turn || griffin.done || !IsObject(griffin.unit) || A_TickCount < griffin.next || !SlotsOf("Buffer").Length)
        return
    busy := true
    try {
        while !griffin.done
            if (wait := GriffinMeal()) {
                griffin.next := A_TickCount + wait
                break
            }
    } finally {
        busy := false
        CloseOpenPanel()
        ParkMouse()
    }
}

; One meal. Returns ms to wait when it can't be done now, 0 = go on
GriffinMeal() {
    if (griffin.meals >= GRIFFIN_MEALS_MAX || griffin.lost >= 5) {
        GriffinStop(griffin.meals " Buffers eaten, " griffin.lost " lost, and he is still not reborn: no more Buffers for him")
        return 0
    }
    if IsObject(unit := UnitInHisRange()) {
        GriffinStop("the unit of slot " unit.slot " at X" unit.x " Y" unit.y " is in his range, Sacrifice is not used")
        return 0
    }
    if (griffin.look && GriffinReborn())         ; before a Buffer is paid for
        return 0
    if griffin.look                              ; he could not be opened
        return 5000
    if (griffin.spent >= griffin.need)           ; it was not enough
        griffin.need := griffin.spent + GRIFFIN_MORE
    if !IsObject(griffin.food) {
        CloseOpenPanel()                         ; the panel of another unit would be read as the answer of the placement
        if (wait := PlaceFood())
            return wait
    }
    food := griffin.food
    if !food.HasOwnProp("ready") {
        if !FattenFood(food) {
            if StillThere(food)
                return GRIFFIN_LATER
            ForgetEverywhere(food), griffin.food := 0, griffin.lost++
            AddToLog("Griffin: the Buffer beside him is gone")
            return 0
        }
        food.ready := true
    }
    return Sacrifice(food)
}

; Upgrades the Buffer to eat: maxed while all of it is needed, else one level at a time until
; the yen he needs are reached. False when it can't be opened
FattenFood(food) {
    global isAccessible, unitInHand
    left := griffin.need - griffin.spent, food.paid := 0, misses := 0
    if (griffin.full && left >= griffin.full) {
        MaxingUnit(food, "Food")
        if !isAccessible
            return false
        food.paid := OpenUnitPanel(food) && (paid := UnitPaid()) > 0 ? paid : griffin.full
        return true
    }
    before := unitInHand, unitInHand := food, cap := SlotSettings(food.slot).levelCap, paid := -1
    try {
        if OpenUnitPanel(food) && WaitUntil(() => (paid := UnitPaid()) > 0, 1000, 50)
            food.paid := paid
        loop {
            if (UpgradeTabOpened() && (paid := UnitPaid()) > food.paid)
                food.paid := paid
            if (food.paid >= left) {
                AddToLog("Griffin: this Buffer has cost " food.paid " yen, no need for more upgrades")
                return isAccessible := true
            }
            CheckScheduledTasks()
            UnitEvents()
            ; far from the yen he needs: GRIFFIN_LEVELS levels at once (26/12/2026 01:01: 57 s one by one, 25 s else)
            more := 0
            if (UpgradeTabOpened() && (cost := UpgradeCost()) > 0 && (level := ReadUnitLevel()) >= 0 && left - food.paid >= GRIFFIN_FAR * cost)
                more := cap ? Min(cap, level + GRIFFIN_LEVELS) : level + GRIFFIN_LEVELS
            capped := UpgradeUnit(food.x, food.y, more ? GRIFFIN_LEVELS : 1, more || cap)
            if !isAccessible
                return false
            capped := capped && (!more || more = cap)
            ; the price follows the level a moment later: one R too many would be yen lost
            paid := -1, was := food.paid
            WaitUntil(() => (paid := UnitPaid()) > was || UpgradeAffordable() = 0, 1500, 50)
            atMax := capped || IsMaxUpgrade()
            if (paid > 0)
                food.paid := Max(food.paid, paid), misses := 0
            else if (!atMax && ++misses >= 5) {
                AddToLog("Griffin: the price of the Buffer can't be read, maxed")
                MaxingUnit(food, "Food")
                return isAccessible
            }
            if atMax {
                griffin.full := food.paid
                return true
            }
            CheckUpgradeMahoraga()
            if cardSelectorOpened()
                cardSelector()
            EndMatchIfOver()
            Sleep(100)
            Reconnect()
        }
    } finally
        unitInHand := before
}

; What the unit of the open panel has cost, all its upgrades counted, -1 when it can't be read.
; A unit is sold for 25 % of it (wiki, and the captures: 1,000 yen = "Sell: 250¥")
UnitPaid() {
    if (TimeStopped() || !UpgradeTabOpened() || (price := SellPrice()) < 0)
        return -1
    Sleep(40)
    return SellPrice() = price ? price * 4 : -1
}

; The number of "Sell: 275¥", -1 when it can't be read. White on red; the game shrinks the text to
; the button: its size is known from the word before the number (3 digits: 21 px from its "S" to
; its ":", 5 digits: 16)
global SELL_ZONE := [80, 381, 55, 16]            ; client: x, y, columns, rows
SellPrice(dx := 0, dy := 0, shot := true) {
    if !SellButtonSeen(dx, dy, shot)
        return -1
    z := SELL_ZONE, ink := [], i := 0, first := 0, last := 0, prev := 0, gap := 0, at := 0, colon := 0, up := 0
    colors := GridColors(z[1], z[2], z[3], z[4], 1, dx, dy, shot)
    loop z[4] {
        row := []
        loop z[3]
            c := colors[++i], row.Push(Max(0, Min(1, (Min((c >> 8) & 0xFF, c & 0xFF) - 60) / 170)))
        ink.Push(row)
    }
    loop z[3] {
        x := A_Index, m := 0
        for row in ink
            m := Max(m, row[x])
        if (m < 0.4)
            continue
        first := first || x
        if (prev && x >= 18 && x <= 34 && x - prev > gap)       ; the number: after the widest gap in the middle
            gap := x - prev, at := x, colon := prev
        prev := last := x
    }
    word := colon - first + 1
    if (!at || word < 14 || word > 23 || last - at < 12)
        return -1
    for row in ink {                                 ; the upper edge of the digits
        m := 0, x := at
        while (x <= last)
            m := Max(m, row[x++])
        if (m >= 0.5) {
            up := A_Index
            break
        }
    }
    wide := word > 18 ? 0.55 : 0.445, high := word > 18 ? 0.53 : 0.46
    for top in [up - 0.8, up - 1.1, up - 0.5] {
        text := ReadDigits(ink, at - 1.5, last - 11.3 * wide, top, wide, high)      ; (then the "¥")
        if (StrLen(text) >= 2 && SubStr(text, 1, 1) != "0")
            return Integer(text)
    }
    return -1
}

; A unit he must not eat, in his range (0 = none)
UnitInHisRange() {
    room := griffin.reach + 10 * UnitGap()
    for unit in successfulCoordinates
        if (unit != griffin.unit && !unit.HasOwnProp("food") && (unit.x - griffin.at.x) ** 2 + (unit.y - griffin.at.y) ** 2 < room * room)
            return unit
    return 0
}

; A Buffer well inside his range. Returns ms to wait when none can be placed now
PlaceFood() {
    full := 0, slots := SlotsOf("Buffer"), poorFrom := 0
    griffin.own := true
    try {
        for slot in slots {
            spots := FoodSpots(), i := 1
            while (i <= spots.Length && i <= GRIFFIN_FOOD_TRY) {
                CheckScheduledTasks()
                PlacementChecks()
                CheckUpgradeMahoraga()               ; the adaptation box would take the click
                x := spots[i][1], y := spots[i][2]
                if PlaceUnit(x, y, slot, "First") {
                    griffin.food := { x: x, y: y, slot: slot, placedAt: A_TickCount, food: true }, griffin.meal := [x, y]
                    successfulCoordinates.Push(griffin.food)
                    AddToLog("Griffin: Buffer " griffin.meals + 1 " placed beside him at X" x " Y" y)
                    return 0
                }
                if CardsCameDuringTry()              ; same spot again
                    continue
                if CheckInfinitePlacement() {
                    full++
                    break
                }
                if NotEnoughMoneyVisible() {
                    poorFrom := poorFrom || A_TickCount
                    if (A_TickCount - poorFrom >= GRIFFIN_MONEY_MAX)
                        return GRIFFIN_LATER
                    SleepWithBufferTick(1500)
                    continue
                }
                RefusedCoord.Push([x, y]), poorFrom := 0, i++
                ClickPoint(PT_NEXT)
                ClickPoint(PT_PARK_MOUSE_2)
            }
        }
    } finally
        griffin.own := false
    if full
        GriffinTell("Griffin: no Buffer can be placed for him, the game's limit is reached (6 for all the players). Tried again every " GRIFFIN_FULL // 1000 " s.")
    else if (griffin.lost++ >= 2)
        GriffinStop("no spot for a Buffer beside him")
    return GRIFFIN_FULL
}

; Spots for his food: the last good one, then around him, the closest first
FoodSpots() {
    spots := [], low := (GRIFFIN_FOOD[1] * griffin.reach) ** 2, high := (GRIFFIN_FOOD[2] * griffin.reach) ** 2
    if IsObject(griffin.meal)
        spots.Push(griffin.meal)
    for spot in SpotsAround(griffin.at.x, griffin.at.y) {
        d := (spot[1] - griffin.at.x) ** 2 + (spot[2] - griffin.at.y) ** 2
        if (d >= low && d <= high)
            spots.Push(spot)
    }
    return spots
}

; Clicks Sacrifice with this Buffer in his range. Returns ms to wait when it can't be now
Sacrifice(food) {
    loop GRIFFIN_EAT_TRIES {
        start := A_TickCount
        while UnitClickDueWithin(GRIFFIN_CLICK_ROOM) {
            if (A_TickCount - start >= GRIFFIN_LATER)
                return 1000
            CheckScheduledTasks()
            SleepWithBufferTick(500)
        }
        PlacementChecks()
        WaitClearPicture()                       ; a time stop: his name can't be read
        if !OpenUnitPanel(griffin.unit)
            return GRIFFIN_LATER
        if (PanelNameIs(griffin.slot, PanelNameProfile()) = 0 && !GriffinNamedAgain()) {
            CloseOpenPanel()
            continue
        }
        GriffinReadRange()
        if IsObject(UnitInHisRange())            ; the range just read is bigger than the one supposed
            return 1
        ; drawn smaller: some time to be ready again, then pressed as it is
        if !(WaitUntil(AbilityKeySeen, 1000, 50) || (AbilityKeySmall() && (WaitUntil(AbilityKeySeen, GRIFFIN_COOLDOWN, 100) || UpgradeTabOpened()))) {
            GriffinShot("NoButton")
            CloseOpenPanel()
            SleepWithBufferTick(GRIFFIN_COOLDOWN)
            continue
        }
        GriffinShot("Before")
        if (A_Index = 2)                         ; the click did nothing: the key of the button
            SendGameKey("e")
        else
            ClickPoint(SkyArkPt())
        SleepWithBufferTick(500)
        GriffinShot("After")                     ; the game writes his percentage
        SleepWithBufferTick(1000)
        CloseOpenPanel()
        if !StillThere(food) {
            ForgetEverywhere(food), griffin.food := 0, griffin.meals++, griffin.spent += food.paid, griffin.rounds := 0
            griffin.blind := griffin.blind || !food.paid
            griffin.look := griffin.blind || griffin.spent >= griffin.need      ; (before 100,000 yen he can't be reborn: user 26/12/2026)
            AddToLog("Griffin: Buffer " griffin.meals " eaten" (food.paid ? ", " food.paid " yen (" griffin.spent " in all)" : ""))
            return 0
        }
        AddToLog("Griffin: the Buffer is still there after Sacrifice")
        SleepWithBufferTick(GRIFFIN_COOLDOWN)
    }
    GriffinShot("NotEaten")
    if (++griffin.rounds < GRIFFIN_ROUNDS) {
        AddToLog("Griffin: Sacrifice did nothing " GRIFFIN_EAT_TRIES " times, tried again in " GRIFFIN_LATER // 1000 " s")
        return GRIFFIN_LATER
    }
    GriffinStop("Sacrifice did nothing " GRIFFIN_ROUNDS * GRIFFIN_EAT_TRIES " times, no more Buffers for him")
    return 0
}

; The panel opened on him has not the name taken when he was placed (31/12/2026, 2 matches of 17: nothing
; pressed, "did nothing" 18 times in a row). It is his when no other slot has this name and it shows an
; ability at its max level (he is there at level 0): this name is taken
GriffinNamedAgain() {
    his := !PanelSlot() && IsMaxUpgrade() && WaitUntil(() => AbilityKeySeen() || AbilityKeySmall(), 1000, 50)
    if (++griffin.named <= 2) {
        GriffinShot("OtherName")
        AddToLog("Griffin: another name in the panel opened on him" (his ? ", with his Sacrifice button: it is him" : ", without a Sacrifice button"))
    }
    if his {
        panelNames.Delete(griffin.slot)
        LearnPanelName(griffin.slot)
    }
    return his
}

; Is he another unit now (his name says "Reincarnation")? One of these, seen twice: another name,
; no Sacrifice button any more. Never "MAX": "Griffin (Ascension)" is at "UPG [0] (MAX)" from the
; start (first real meal, 25/12/2026 23:19). The button is smaller, not recognized, while it recharges:
; 5 s for it at each look
GriffinReborn() {
    unit := griffin.unit, unit.fused := true, seen := 0, signs := ""       ; another name in his panel is not an error (WrongUnitOpened)
    WaitClearPicture()
    if OpenUnitPanel(unit) {
        griffin.look := false
        loop 2 {
            Sleep(400)
            signs := !UpgradeTabOpened() ? "" : PanelNameIs(griffin.slot, PanelNameProfile()) = 0 ? "another name"
                : WaitUntil(AbilityKeySeen, 5000, 100) || AbilityKeySmall() || !UpgradeTabOpened() ? "" : "no Sacrifice button"
            seen += signs != ""
        }
        GriffinShot(seen = 2 ? "Reborn" : "Fed")
    }
    CloseOpenPanel()
    if (seen < 2) {
        unit.DeleteProp("fused")
        return false
    }
    griffin.done := true
    AddToLog("Griffin is reborn after " griffin.meals " Buffers (" signs "): +100% damage for all the units")
    return true
}
