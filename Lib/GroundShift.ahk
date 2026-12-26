; ==============================================================================
; How far the view moved since another match on the same map
; The macro walks at the start of most maps (SPAWN_SETUPS) and the character never stops
; at the same pixel. Measured 24/12/2026 on the captures of the Summer Event: the whole
; picture was 3 to 12 px away from one match to the next on 9 maps, 0 px on Planet
; Greenie, where there is no walk. A unit spot kept in screen pixels was then another
; place of the ground: refused beside an obstacle (2 to 4 of 14 on Alien Spaceship).
; So the ground is kept with the spots (SpotMemory.ahk): points all around the character,
; each one lighter or darker than what surrounds it (the light and the colour of the
; match do not count). The next match looks where they fit best.
; Not in Heaven's Stadium: its middle circle tells the same.
; ==============================================================================
global GROUND_X := 170, GROUND_Y := 164, GROUND_STEP := 14, GROUND_COLS := 34, GROUND_ROWS := 22     ; client: the points
global GROUND_HOLE   := [350, 230, 450, 350]     ; client: the character and its name, no point there
global GROUND_REACH  := 36       ; px, x and y: a view that moved more is another start place
global GROUND_FIT    := 0.30     ; how well the points must fit (1 = the same picture; two different maps: 0.22 at most on 96 pairs of captures)...
global GROUND_BETTER := 0.10     ; ...and how much better than 8 px away or more (two different maps: 0.02 at most)
global GROUND_LIMIT  := 40       ; levels of grey: a point stands out by this at most

; The points: [x, y] in cells of 2 px, from the top left of GroundView
GroundPoints() {
    static points := 0
    if IsObject(points)
        return points
    points := [], hole := GROUND_HOLE
    loop GROUND_ROWS {
        y := GROUND_Y + (A_Index - 1) * GROUND_STEP
        loop GROUND_COLS {
            x := GROUND_X + (A_Index - 1) * GROUND_STEP
            if !(x >= hole[1] && x <= hole[3] && y >= hole[2] && y <= hole[4])
                points.Push([(x - GROUND_X + GROUND_REACH) // 2, (y - GROUND_Y + GROUND_REACH) // 2])
        }
    }
    return points
}

; The ground now, one value every 2 px: a square of 6 px against the 18 px around it.
; { w, h, v } (v: line by line), 0 = nothing read
GroundView(dx := 0, dy := 0, shot := true) {
    m := 4                                        ; cells around a value
    w := ((GROUND_COLS - 1) * GROUND_STEP + 2 * GROUND_REACH) // 2 + 1
    h := ((GROUND_ROWS - 1) * GROUND_STEP + 2 * GROUND_REACH) // 2 + 1
    cols := w + 2 * m, rows := h + 2 * m
    colors := GridColors(GROUND_X - GROUND_REACH - 2 * m, GROUND_Y - GROUND_REACH - 2 * m, cols, rows, 2, dx, dy, shot)
    sums := [], sums.Capacity := (cols + 1) * (rows + 1)      ; grey levels of everything above and to the left
    loop cols + 1
        sums.Push(0)
    i := 0, up := 0
    loop rows {
        line := 0, sums.Push(0), up++
        loop cols {
            c := colors[++i], line += 0.3 * (c >> 16 & 0xFF) + 0.59 * (c >> 8 & 0xFF) + 0.11 * (c & 0xFF)
            sums.Push(sums[++up] + line)
        }
    }
    v := [], v.Capacity := w * h, across := cols + 1
    loop h {
        big1 := (A_Index - 1) * across, big2 := big1 + 9 * across, small1 := big1 + 3 * across + 3, small2 := small1 + 3 * across
        loop w {
            small1++, small2++, big1++, big2++
            d := (sums[small2 + 3] - sums[small1 + 3] - sums[small2] + sums[small1]) / 9 - (sums[big2 + 9] - sums[big1 + 9] - sums[big2] + sums[big1]) / 81
            v.Push(d > GROUND_LIMIT ? GROUND_LIMIT : d < -GROUND_LIMIT ? -GROUND_LIMIT : d)
        }
    }
    return { w: w, h: h, v: v }
}

; What is kept: one character per point ("0" to "o", 64 levels)
GroundPrint(view) {
    text := ""
    for pt in GroundPoints()
        text .= Chr(48 + Round((view.v[pt[2] * view.w + pt[1] + 1] + GROUND_LIMIT) * 63 / (2 * GROUND_LIMIT)))
    return text
}

; How far the ground of this print is from its old place: { x, y, fit, next } in px, 0 = not
; recognised. fit: 1 = the same picture, next: the best one 8 px away or more
GroundShift(print, view) {
    points := GroundPoints()
    if (StrLen(print) != points.Length)
        return 0
    all := [], half := []
    for pt in points {
        one := [pt[2] * view.w + pt[1] + 1, Ord(SubStr(print, A_Index, 1)) - 79.5]
        all.Push(one)
        if (A_Index & 1)
            half.Push(one)
    }
    reach := GROUND_REACH // 2, tries := []
    loop reach + 1 {                              ; every 4 px, half of the points...
        y := (A_Index - 1) * 2 - reach
        loop reach + 1
            x := (A_Index - 1) * 2 - reach, tries.Push([x, y, GroundFit(half, view.v, y * view.w + x)])
    }
    best := tries[1]
    for t in tries
        best := t[3] > best[3] ? t : best
    next := -1
    for t in tries
        if (Abs(t[1] - best[1]) >= 4 || Abs(t[2] - best[2]) >= 4)
            next := Max(next, t[3])
    at := best, fit := -1
    loop 25 {                                     ; ...then every 2 px around the best one, all the points
        x := best[1] + Mod(A_Index - 1, 5) - 2, y := best[2] + (A_Index - 1) // 5 - 2
        if (Abs(x) <= reach && Abs(y) <= reach && (f := GroundFit(all, view.v, y * view.w + x)) > fit)
            fit := f, at := [x, y]
    }
    if (fit < GROUND_FIT || fit - next < GROUND_BETTER)
        return 0
    return { x: GroundPeak(all, view, at, fit, 1), y: GroundPeak(all, view, at, fit, 2), fit: fit, next: next }
}

; To the pixel: between two steps of 2 px, from how well the ones beside fit
GroundPeak(points, view, at, fit, axis) {
    if (Abs(at[axis]) >= GROUND_REACH // 2)
        return at[axis] * 2
    i := at[2] * view.w + at[1], step := axis = 1 ? 1 : view.w
    before := GroundFit(points, view.v, i - step), after := GroundFit(points, view.v, i + step)
    bend := 2 * fit - before - after
    return at[axis] * 2 + (bend > 0 ? Round(Max(-1, Min(1, (after - before) / bend))) : 0)
}

; Correlation of the points with what is "off" cells farther
GroundFit(points, v, off) {
    a := aa := b := bb := ab := 0
    for pt in points
        q := pt[2], u := v[pt[1] + off], a += q, aa += q * q, b += u, bb += u * u, ab += q * u
    n := points.Length, va := aa - a * a / n, vb := bb - b * b / n
    return va > 0 && vb > 0 ? (ab - a * b / n) / Sqrt(va * vb) : 0
}
