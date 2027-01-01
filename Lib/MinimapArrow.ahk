; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/MinimapArrow.ahk - Camera turned until the minimap arrow points to the
;                        top of the minimap ("Minimap arrow" camera, Maps tab)
; ==============================================================================
; The minimap (bottom right) does not turn: its white arrow shows where the
; camera looks, and it is where the player stands (not always in the middle).
; The arrow is searched in the whole minimap with pictures of it (every 5
; degrees, its two looks seen in game, white part only: gray > 180), which give
; its place and a first angle. Then only the arrow's own pixels are kept (the
; bright ones touching it: not the heart or a path dot next to it) and the
; precise angle is the axis that mirrors them best (FineArrowHeading). Left /
; Right is held the time needed to bring it to the top, the shorter way. The
; turning speed (and its direction) is learned from each move. At the top it
; looks again after ARROW_CONFIRM_MS (camera still sliding?) before stopping.
; The log line lists every angle read ("angles read: +85 > +12 > +0 > +0").
;
; Tested offline (no key sent, fake camera) on the two in-game screenshots, the
; arrow turned by 1 degree steps (GDI+ bicubic): always found; angle read
; within 3.4 degrees near the top. Camera turning 50 to 450 deg/s, either way,
; from 17 angles: stops within 2.4 (Magic Town) / 5.6 (dark map) degrees of
; the top, in 7 moves at most (800 deg/s: one frame = 13 degrees, 7.4).
; Arrow drawn over the heart (player on the base, Magic Town Summer Hunt): one
; white blob; read by drawing heart + arrow (HeartArrowHeading). Real capture:
; +3 (arrow pointing almost up; the old way read -15). Redrawn at 72 angles:
; within 8.5 degrees; whole alignment: 42/42, within 9.2, 9 moves at most.
; ==============================================================================

#Requires AutoHotkey v2.0

global R_MINIMAP           := [681, 492, 828, 639]  ; inside of the minimap (screen coords)
global ARROW_TOP_TOLERANCE := 1        ; read angle accepted as the top (degrees)
global ARROW_CROSS_TOLERANCE := 5      ; or: went past the top, now this close
global ARROW_TOP_TOLERANCE_LATE := 5   ; accepted after ARROW_LATE_MOVES moves (no endless back and forth)
global ARROW_LATE_MOVES    := 12
global ARROW_TOLERANCES    := [0.04, 0.07, 0.10, 0.13, 0.16, 0.20]  ; tried in this order
global ARROW_TURN_RATE     := 0.12     ; first guess: degrees per ms of Left/Right held
global ARROW_FIRST_HOLD_MAX := 250     ; ms: first move kept small (speed not known yet)
global ARROW_HOLD_MAX      := 1000     ; ms: longest hold of one move
global ARROW_HOLD_MIN      := 20       ; ms: shortest hold
global ARROW_SETTLE_MS     := 150      ; wait after a move before looking again
global ARROW_MAX_MOVES     := 20
global ARROW_NEAR_PX       := 15       ; once seen, searched again this close to its place
global ARROW_LEARN_MIN_DEG := 8        ; a move smaller than this does not teach the speed
global ARROW_FINE_RANGE    := 25       ; degrees searched around the angle of the pictures
global ARROW_FINE_CLIP     := 120      ; gray above this = part of the arrow (fine angle)
global ARROW_READ_TRIES := 6        ; arrow not seen: looked for again, 200 ms apart
global ARROW_CONFIRM_MS    := 400      ; at the top: wait this long and look again before stopping

; Last fine turn with the mouse (FineTurnWithMouse): a key turns the camera
; at least one frame (~2 degrees), so the keys stop within ~2 degrees; a
; right-button drag of a few pixels turns much less.
global ARROW_DRAG_ON        := true     ; false = no mouse fine turn (keys only, as before)
global ARROW_DRAG_TOLERANCE := 0.5     ; read angle accepted after the mouse turn
global ARROW_DRAG_PROBE_PX := 20       ; first drag (mouse speed and way not known yet)
global ARROW_DRAG_MAX_PX   := 300      ; longest drag
global ARROW_DRAG_MOVES    := 6        ; drags at most
global ARROW_DRAG_LEARN_DEG := 5       ; a drag turning less than this does not teach the speed
global ARROW_DRAG_STEP_PX  := 5        ; a drag is sent in steps this long
global PT_CAMERA_DRAG      := [400, 300]  ; client point where the drag starts (3D view)
global arrowDragRate       := 0        ; degrees per pixel of drag, learned (0 = not known yet)

; Arrow drawn over the heart (the base): on some maps (Magic Town Summer Hunt)
; the player starts on the base, the white arrow covers part of the white heart
; and the two make one white blob. See HeartArrowHeading().
global ARROW_BLOB_MAX      := 35       ; bright pixels: arrow alone 21-24, arrow on the heart ~48
global ARROW_BLOB_MIN      := 8        ; smaller white blobs are not the arrow (ArrowBlob)
global ARROW_BLOB_PEAK     := 180      ; and its brightest pixel at least this (not a light patch of the map)
global ARROW_OUTLINE       := 0.9      ; opacity of the dark outline (fits best on the Magic Town capture)
; heart and arrow as seen in game (Haunted Mansion capture, apart there): gray
; values, rows split by "/", -1 = not part of it (path, frame line). The heart
; is made symmetric. The arrow points ARROW_SPRITE_DIR degrees.
global HEART_SPRITE    := "20,17,15,14,15,16,15,14,15,17,20/13,16,42,47,23,8,23,47,42,16,13/20,119,202,215,153,77,153,215,202,119,20/80,233,253,254,251,222,251,254,253,233,80/138,251,255,255,254,254,254,255,255,251,138/127,251,255,255,255,255,255,255,255,251,127/57,244,255,255,255,255,255,255,255,244,57/22,139,240,254,255,255,255,254,240,139,22/-1,42,138,230,253,255,253,230,138,42,-1/-1,-1,32,99,222,254,222,99,32,-1,-1/-1,-1,13,7,77,219,77,7,13,-1,-1/-1,13,19,15,5,47,5,15,19,13,-1"
global HEART_SPRITE_BG := 16           ; gray of the background they were taken on
global ARROW_SPRITE    := "31,28,27,27,26,24,22,22,22,-1,-1,-1/31,29,28,27,26,25,24,19,16,-1,-1,-1/31,30,29,27,26,22,14,33,26,-1,-1,-1/31,30,29,29,19,25,70,169,95,-1,-1,-1/31,30,29,20,50,136,231,245,191,69,-1,-1/31,28,15,68,218,239,225,207,235,137,-1,-1/30,23,28,148,235,185,110,121,240,223,80,13/29,23,-1,122,138,63,-1,46,155,235,125,11/-1,-1,-1,-1,-1,-1,25,20,67,212,89,26/-1,-1,-1,-1,-1,27,27,23,22,64,14,16/-1,-1,-1,28,28,27,27,27,24,21,18,23/-1,27,26,27,27,27,27,27,26,24,22,23/28,27,26,26,27,27,27,26,26,26,25,24"
global ARROW_SPRITE_BG := 27
global ARROW_SPRITE_DIR := 12.5
global arrowOnHeart := ""              ; places found by the last reading (kept during one alignment)

; The arrow every 5 degrees, clockwise from the top (comment = angle), in the
; two looks seen in game: thin on a teal disc (Magic Town, 12 px box), and
; thick on the dark background (9 px box, next to the white heart). Made from
; screenshots, the arrow turned around its middle (GDI+ bicubic); the angle of
; each screenshot's arrow measured by symmetry (0 and +15 degrees).
global MINIMAP_ARROW_PICS := "
(Join
|<0>*180$12.wDwDtbvrU
|<5>*180$12.wDwDtbvrU
|<10>*180$12.yDsDvbzrU
|<15>*180$12.yDsDnbzrU
|<20>*180$12.wDsDnjzbzrU
|<25>*180$12.wDsDzjzbzbU
|<30>*180$12.wDkDzjzjzjU
|<35>*180$12.sDkDzjzjzjU
|<40>*180$12.sDsDzjzjzjU
|<45>*180$12.sDtDzjzDzDU
|<50>*180$12.sDzDzDzDzDU
|<55>*180$12.sDzDzDzDzDzTU
|<60>*180$12.sDzDzDzDzTzTU
|<65>*180$12.tzsDzDzDzDzTU
|<70>*180$12.tzwTzDzDzDyTyzU
|<75>*180$12.wzwTzDzDzDyTyzU
|<80>*180$12.wzyTzDzDzDyTU
|<85>*180$12.wzyDzDzDyDwTU
|<90>*180$12.wzyDzDzDyDwzU
|<95>*180$12.wzyDzDzDyDwzU
|<100>*180$12.yTzTzDzDyDwzU
|<105>*180$12.yzyTzTzDzDyDwzU
|<110>*180$12.yzyTzDzDzDwDtzU
|<115>*180$12.zTzDzDzDsDtzU
|<120>*180$12.zTzTzDzDzDsDU
|<125>*180$12.zTzDzDzDzDsDU
|<130>*180$12.zDzDzDzDsDU
|<135>*180$12.zDzDzjtDsDU
|<140>*180$12.zjzjzjsDsDU
|<145>*180$12.zjzjzjkDsDU
|<150>*180$12.zjzjzjkDwDU
|<155>*180$12.zbzbzjsDwDU
|<160>*180$12.zrzbnjsDwTU
|<165>*180$12.zbnbsDwTU
|<170>*180$12.zrvbsDwTU
|<175>*180$12.vrtbsDwTU
|<180>*180$12.xvwny7zDU
|<185>*180$12.vrtbwDwTU
|<190>*180$12.vztrw7wTU
|<195>*180$12.vztnw7wTU
|<200>*180$12.vztzxnw7wDU
|<205>*180$12.tztzxzw7wDU
|<210>*180$12.xzxzxzw3wDU
|<215>*180$12.xzxzxzw3w7U
|<220>*180$12.xzxzxzw7w7U
|<225>*180$12.wzwzxzwbw7U
|<230>*180$12.wzwzwzwzw7U
|<235>*180$12.yzwzwzwzwzw7U
|<240>*180$12.yzyzwzwzwzw7U
|<245>*180$12.yzwzwzwzw7zbU
|<250>*180$12.zTyTwzwzwzyDzbU
|<255>*180$12.zTyTwzwzwzyDzDU
|<260>*180$12.yTwzwzwzyTzDU
|<265>*180$12.yDwTwzwzwTzDU
|<270>*180$12.zDwTwzwzwTzDU
|<275>*180$12.zDwTwzwzyTzDU
|<280>*180$12.zDwTwzwzyzyTU
|<285>*180$12.zDwTwzwzyzyTzTU
|<290>*180$12.zbwDwzwzwzyTzTU
|<295>*180$12.zbw7wzwzwzyzU
|<300>*180$12.w7wzwzwzyzyzU
|<305>*180$12.w7wzwzwzwzyzU
|<310>*180$12.w7wzwzwzwzU
|<315>*180$12.w7wbxzwzwzU
|<320>*180$12.w7w7xzxzxzU
|<325>*180$12.w7w3xzxzxzU
|<330>*180$12.wDw3xzxzxzU
|<335>*180$12.wDw7xztztzU
|<340>*180$12.yDw7xntzvzU
|<345>*180$12.yDw7tntzU
|<350>*180$12.yDw7trvzU
|<355>*180$12.wDw7tbvrU
|<15>*180$9.wS3nDxzg
|<20>*180$9.wS3rDxzg
|<25>*180$9.wS3rDtzg
|<30>*180$9.wS3zTtzA
|<35>*180$9.sS3zTvzQ
|<40>*180$9.sS3zTvzTvU
|<45>*180$9.kS3zTvzQ
|<50>*180$9.kS3zTnzTrU
|<55>*180$9.kTXzTnyTrU
|<60>*180$9.kznzTnyTrU
|<65>*180$9.kznyTnyzbU
|<70>*180$9.vz7yTnyTrxw
|<75>*180$9.vz7yTnyTbxw
|<80>*180$9.tz7yTnyzbxw
|<85>*180$9.tzbyTnyzbvw
|<90>*180$9.tzbyTnwzbU
|<95>*180$9.tzbyTnwTDU
|<100>*180$9.wzbyTnwTDU
|<105>*180$9.wzbyTnwSDU
|<110>*180$9.wzryTnwSDU
|<115>*180$9.wzryTnsSDU
|<120>*180$9.yzryTnkSTU
|<125>*180$9.yznyTnkQ
|<130>*180$9.yznyTnUQ
|<135>*180$9.yTnyTnkQ
|<140>*180$9.yTnyRHkQ
|<145>*180$9.zTvyQHkQ
|<150>*180$9.zTvzQHkw
|<155>*180$9.zTvjQ3sw
|<160>*180$9.zBvkT7U
|<165>*180$9.zAvkT7U
|<170>*180$9.zAtkTbU
|<175>*180$9.jitkTbU
|<180>*180$9.ziNkTbU
|<185>*180$9.riNsT7U
|<190>*180$9.ryNsD7U
|<195>*180$9.vzTtbUwTzTw
|<200>*180$9.ryznj1sw
|<205>*180$9.ryTnj1sw
|<210>*180$9.nyTvz1sw
|<215>*180$9.vzTvz1sQ
|<220>*180$9.vzTvzTsD3U
|<225>*180$9.vzTvz1sA
|<230>*180$9.xzTtzTsD1U
|<235>*180$9.xzDtzTsz1U
|<240>*180$9.xzDtzTtzVU
|<245>*180$9.wzjtzDtzVU
|<250>*180$9.yzjtzDtzXzQ
|<255>*180$9.yzbtzDtzXzQ
|<260>*180$9.yzbxzDtzXyQ
|<265>*180$9.TzvwzjtzDwznU
|<270>*180$9.TzzwzbtzDwznU
|<275>*180$9.TzzyT7tzDwznU
|<280>*180$9.TzzyT7tzDwzbU
|<285>*180$9.TzzyD7tzDwzbU
|<290>*180$9.TzzyD7tzDxzbU
|<295>*180$9.yD3tzDxzbU
|<300>*180$9.zD1tzDxzjU
|<305>*180$9.sDDtzDxw
|<310>*180$9.s7DtzDxw
|<315>*180$9.sDDtzDtw
|<320>*180$9.sD+tzDtw
|<325>*180$9.sD8tzTvw
|<330>*180$9.wD8vzTvw
|<335>*180$9.wT0vrTvw
|<340>*180$9.wT1vqTU
|<345>*180$9.wT1vaTU
|<350>*180$9.wz1naTU
|<355>*180$9.wz1niyU
|<0>*180$9.wz1nCzU
|<5>*180$9.wT3nCxU
|<10>*180$9.wS3nDxU
)"

; Angle of the minimap arrow in degrees, clockwise from the top (-180 to 180),
; or "" when not seen. zone [x1, y1, x2, y2] (screen) is searched, then made
; smaller around the arrow (it stays where the player is while turning).
MinimapArrowHeading(&zone, shot := 1) {
    for tol in ARROW_TOLERANCES {
        ; the first try takes the screenshot, the next ones look at it again
        ok := FindText(&fx, &fy, zone[1], zone[2], zone[3], zone[4], tol, tol,
                       MINIMAP_ARROW_PICS, shot && A_Index = 1, 1)
        if !ok
            continue
        ; a big white blob = the arrow on the heart (or the heart alone): an
        ; arrow alone elsewhere is taken first, else heart + arrow are read
        first := ok[1], onHeart := false
        if (BrightBlobSize(first.x, first.y) > ARROW_BLOB_MAX) {
            onHeart := true
            for r in ok {
                if ((Abs(r.x - first.x) > 12 || Abs(r.y - first.y) > 12)
                    && BrightBlobSize(r.x, r.y) <= ARROW_BLOB_MAX) {
                    first := r, onHeart := false
                    break
                }
            }
            ; no picture on an arrow alone, but an arrow-sized white blob
            ; elsewhere (Planet Greenie: the pictures miss its arrow, the
            ; heart matches them): that is the arrow
            if (onHeart && (b := ArrowBlob(zone, first.x, first.y))) {
                p := ARROW_NEAR_PX
                zone := [b.x - p, b.y - p, b.x + p, b.y + p]
                return FineArrowHeading(b.x, b.y, 0, true)
            }
        }
        p := ARROW_NEAR_PX
        zone := [first.x - p, first.y - p, first.x + p, first.y + p]
        if onHeart
            return HeartArrowHeadingNear(first.x, first.y)
        ; nearby pictures match too: the arrow is between them (mean angle).
        ; Only the matches at the place of the first one.
        sx := 0, sy := 0
        for r in ok {
            if (Abs(r.x - first.x) > 8 || Abs(r.y - first.y) > 8)
                continue
            a := Integer(r.id) * 0.01745329252
            sx += Sin(a), sy += Cos(a)
        }
        coarse := DllCall("msvcrt\atan2", "double", sx, "double", sy, "double") / 0.01745329252
        return FineArrowHeading(first.x, first.y, coarse)
    }
    ; not seen: on the heart, the arrow can be too hidden for its pictures.
    ; Read where it was last time, else an arrow-sized white blob (look not in
    ; the pictures), else at the white blob of heart + arrow.
    if IsObject(arrowOnHeart)
        return HeartArrowHeading(arrowOnHeart.x, arrowOnHeart.y)
    if (b := ArrowBlob(zone)) {
        p := ARROW_NEAR_PX
        zone := [b.x - p, b.y - p, b.x + p, b.y + p]
        return FineArrowHeading(b.x, b.y, 0, true)
    }
    if (b := HeartBlob(zone)) {
        p := ARROW_NEAR_PX
        zone := [b.x - p, b.y - p, b.x + p, b.y + p]
        return HeartArrowHeading(b.x, b.y)
    }
    return ""
}

; Biggest compact white blob of the zone (picture already taken) bigger than
; an arrow alone: heart + arrow. Long ones (frame of the minimap) are skipped.
; { x, y } of its middle, or "".
HeartBlob(zone) {
    best := "", bestCount := 0
    for b in WhiteBlobs(zone)
        if (b.count > ARROW_BLOB_MAX && b.count > bestCount && b.w <= 20 && b.h <= 20)
            best := b, bestCount := b.count
    return best
}

; Biggest white blob of the zone the size of an arrow alone (ARROW_BLOB_MIN to
; ARROW_BLOB_MAX bright pixels, 12 px box at most), at least 12 px away from
; (nx, ny) (the heart) when given. { x, y } of its middle, or "".
ArrowBlob(zone, nx := "", ny := "") {
    best := "", bestCount := 0
    for b in WhiteBlobs(zone) {
        if (b.count < ARROW_BLOB_MIN || b.count > ARROW_BLOB_MAX || b.peak < ARROW_BLOB_PEAK || b.w > 12 || b.h > 12)
            continue
        if (nx != "" && Abs(b.x - nx) <= 12 && Abs(b.y - ny) <= 12)
            continue
        if (b.count > bestCount)
            best := b, bestCount := b.count
    }
    return best
}

; White / gray blobs of the zone (picture already taken): bright pixels, not
; colored (the green path and colored dots are skipped), touching (8
; neighbours). [{ x, y (middle), count, peak (brightest gray), w, h }]
WhiteBlobs(zone) {
    ft := FindText(), lit := Map()
    y := zone[2]
    while (y <= zone[4]) {
        x := zone[1]
        while (x <= zone[3]) {
            c := Integer(ft.GetColor(x, y)), cr := (c >> 16) & 255, cg := (c >> 8) & 255, cb := c & 255
            ; white / gray only: the green path and colored dots are not the heart
            if ((gr := (cr * 38 + cg * 75 + cb * 15) >> 7) > ARROW_FINE_CLIP && Max(cr, cg, cb) - Min(cr, cg, cb) <= 40)
                lit[y * 10000 + x] := gr
            x++
        }
        y++
    }
    seen := Map(), blobs := []
    for k in lit {
        if seen.Has(k)
            continue
        seen[k] := 1, todo := [k], count := 0, sx := 0, sy := 0, peak := 0
        x1 := x2 := Mod(k, 10000), y1 := y2 := k // 10000
        while todo.Length {
            q := todo.Pop(), qx := Mod(q, 10000), qy := q // 10000
            count++, sx += qx, sy += qy, peak := Max(peak, lit[q])
            x1 := Min(x1, qx), x2 := Max(x2, qx), y1 := Min(y1, qy), y2 := Max(y2, qy)
            for d in [-10001, -10000, -9999, -1, 1, 9999, 10000, 10001] {
                if (lit.Has(q + d) && !seen.Has(q + d))
                    seen[q + d] := 1, todo.Push(q + d)
            }
        }
        blobs.Push({ x: Round(sx / count), y: Round(sy / count), count: count, peak: peak, w: x2 - x1 + 1, h: y2 - y1 + 1 })
    }
    return blobs
}

; Precise angle by symmetry: the arrow's own pixels only (the bright pixels
; touching it: not the heart or a path dot next to it), then the line through
; their middle that mirrors them best = the axis of the arrow.
; full: the axis is searched all around (coarse not used), then the tip side
; (narrow end) gives the way: the arrow is a wide "^", narrow at its tip.
FineArrowHeading(x, y, coarse, full := false) {
    clip := ARROW_FINE_CLIP, range := full ? 90 : ARROW_FINE_RANGE
    if full
        coarse := 0
    ft := FindText()
    P := 12, N := 2 * P + 1, v := []
    loop N {
        yy := y - P + A_Index - 1, row := []
        loop N {
            c := Integer(ft.GetColor(x - P + A_Index - 1, yy))
            row.Push(Max(0, ((((c >> 16) & 255) * 38 + ((c >> 8) & 255) * 75 + (c & 255) * 15) >> 7) - clip))
        }
        v.Push(row)
    }
    ; brightest pixel near (x, y) = start of the arrow
    bi := 0, bj := 0, best := 0
    loop 9 {
        j := P - 4 + A_Index
        loop 9 {
            i := P - 4 + A_Index
            if (v[j][i] > best)
                best := v[j][i], bi := i, bj := j
        }
    }
    if !best
        return WrapAngle(coarse)
    ; bright pixels touching it (8 neighbours), up to 9 px from it
    m := [], seen := Map(), todo := [[bi, bj]], seen[bj * 100 + bi] := 1
    loop N {
        row := []
        loop N
            row.Push(0)
        m.Push(row)
    }
    sw := 0, sx := 0, sy := 0
    while todo.Length {
        p := todo.Pop(), i := p[1], j := p[2]
        m[j][i] := v[j][i], sw += v[j][i], sx += v[j][i] * i, sy += v[j][i] * j
        for d in [[-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]] {
            ni := i + d[1], nj := j + d[2]
            if (ni < 1 || nj < 1 || ni > N || nj > N || seen.Has(nj * 100 + ni) || !v[nj][ni])
                continue
            if ((ni - bi) ** 2 + (nj - bj) ** 2 > 81)
                continue
            seen[nj * 100 + ni] := 1, todo.Push([ni, nj])
        }
    }
    cx := sx / sw, cy := sy / sw
    Mirror(fx, fy) {                                 ; arrow only, bilinear
        local ix, iy, ax, ay, a, b, c, d
        ix := Floor(fx), iy := Floor(fy)
        if (ix < 1 || iy < 1 || ix >= N || iy >= N)
            return 0
        ax := fx - ix, ay := fy - iy
        a := m[iy][ix], b := m[iy][ix + 1], c := m[iy + 1][ix], d := m[iy + 1][ix + 1]
        return (a * (1 - ax) + b * ax) * (1 - ay) + (c * (1 - ax) + d * ax) * ay
    }
    pts := []
    for j, row in m
        for i, val in row
            if val
                pts.Push([i, j, val])
    Score(deg) {
        local t, ux, uy, s, p, dx, dy, k, e
        t := deg * 0.01745329252, ux := Sin(t), uy := -Cos(t), s := 0
        for p in pts {
            dx := p[1] - cx, dy := p[2] - cy, k := 2 * (dx * ux + dy * uy)
            e := p[3] - Mirror(cx + k * ux - dx, cy + k * uy - dy)
            s += e * e
        }
        return s
    }
    a0 := Round(coarse), bestA := a0, bestS := Score(a0), scores := Map()
    scores[a0] := bestS
    loop 2 * range + 1 {
        a := a0 - range + A_Index - 1
        if !scores.Has(a)
            scores[a] := Score(a)
        if (scores[a] < bestS)
            bestS := scores[a], bestA := a
    }
    ; between whole degrees: parabola through the best and its neighbours
    l := scores.Has(bestA - 1) ? scores[bestA - 1] : Score(bestA - 1)
    r := scores.Has(bestA + 1) ? scores[bestA + 1] : Score(bestA + 1)
    den := l - 2 * bestS + r
    off := den > 0 ? Max(-0.5, Min(0.5, 0.5 * (l - r) / den)) : 0
    ang := bestA + off
    if full {
        ; same axis both ways: the tip is the end where the arrow is narrow
        t := ang * 0.01745329252, ux := Sin(t), uy := -Cos(t)
        fw := 0, fs := 0, bw := 0, bs := 0
        for p in pts {
            dx := p[1] - cx, dy := p[2] - cy
            along := dx * ux + dy * uy, side := Abs(dy * ux - dx * uy)
            if (along > 0.5)
                fw += p[3], fs += p[3] * side
            else if (along < -0.5)
                bw += p[3], bs += p[3] * side
        }
        if (fw && bw && fs / fw > bs / bw)
            ang += 180
    }
    return WrapAngle(ang)
}

; Number of bright pixels (gray > ARROW_FINE_CLIP) in the white blob at (x, y)
; (picture already taken): arrow alone 21-24, arrow on the heart ~48.
BrightBlobSize(x, y) {
    ft := FindText(), R := 12, W := 2 * R + 1, lit := Map()
    loop W {
        yy := y - R + A_Index - 1
        loop W {
            xx := x - R + A_Index - 1, c := Integer(ft.GetColor(xx, yy))
            if (((((c >> 16) & 255) * 38 + ((c >> 8) & 255) * 75 + (c & 255) * 15) >> 7) > ARROW_FINE_CLIP)
                lit[yy * 10000 + xx] := 1
        }
    }
    ; start: the bright pixel closest to (x, y)
    start := "", bestD := 99
    for k in lit {
        d := Abs(Mod(k, 10000) - x) + Abs(k // 10000 - y)
        if (d < bestD)
            bestD := d, start := k
    }
    if (start = "" || bestD > 4)
        return 0
    seen := Map(start, 1), todo := [start], count := 0
    while todo.Length {
        k := todo.Pop(), count++
        for d in [-10001, -10000, -9999, -1, 1, 9999, 10000, 10001] {
            if (lit.Has(k + d) && !seen.Has(k + d))
                seen[k + d] := 1, todo.Push(k + d)
        }
    }
    return count
}

; Arrow on the heart seen at (x, y): read at the place found last time when it
; is the same blob (the pictures do not always match at the same pixel)
HeartArrowHeadingNear(x, y) {
    if (IsObject(arrowOnHeart) && Abs(arrowOnHeart.x - x) <= 12 && Abs(arrowOnHeart.y - y) <= 12)
        return HeartArrowHeading(arrowOnHeart.x, arrowOnHeart.y)
    return HeartArrowHeading(x, y)
}

; ---------- Arrow over the heart ----------
; The arrow is drawn on top of the heart: its white part does not show on the
; white heart, only its dark outline does. So heart and arrow are drawn (the
; heart where it fits best, then the arrow at every angle and place) and the
; drawing closest to the screen gives the angle. The places are kept for the
; next readings of the same alignment (the player does not move).
; Tested offline: see README (Maps tab, arrow mode).
HeartArrowHeading(x0, y0) {
    global arrowOnHeart
    static heart := 0, arrow := 0, coarseLists := Map()
    if !heart {
        heart := SpriteFromGrays(HEART_SPRITE, HEART_SPRITE_BG)
        arrow := SpriteFromGrays(ARROW_SPRITE, ARROW_SPRITE_BG)
    }
    ft := FindText(), R := 14, W := 2 * R + 1
    ; screen around (x0, y0): gray, and colored pixels (path, dots) kept as they are
    O := [], colored := []
    loop W {
        yy := y0 - R + A_Index - 1, ro := [], rc := []
        loop W {
            c := Integer(ft.GetColor(x0 - R + A_Index - 1, yy))
            cr := (c >> 16) & 255, cg := (c >> 8) & 255, cb := c & 255
            ro.Push((cr * 38 + cg * 75 + cb * 15) >> 7), rc.Push(Max(cr, cg, cb) - Min(cr, cg, cb) > 40)
        }
        O.Push(ro), colored.Push(rc)
    }
    ; background under heart and arrow: per column (the minimap frame line is
    ; vertical), from the rows above and below them
    all := [], cols := []
    loop W {
        u := A_Index, list := []
        loop W {
            v := A_Index
            if (Abs(v - R - 1) > 8 && !colored[v][u] && O[v][u] < 140)
                list.Push(O[v][u]), all.Push(O[v][u])
        }
        cols.Push(list)
    }
    dark := MedianOf(all, 25)
    Base := []
    loop W {
        v := A_Index, row := []
        loop W
            row.Push(colored[v][A_Index] ? O[v][A_Index] : MedianOf(cols[A_Index], dark))
        Base.Push(row)
    }
    known := IsObject(arrowOnHeart) && Abs(arrowOnHeart.x - x0) <= 6 && Abs(arrowOnHeart.y - y0) <= 6
    ; heart: where it fits best (its pixels hidden by the arrow count little)
    if known {
        hx := arrowOnHeart.hx - x0, hy := arrowOnHeart.hy - y0
    } else {
        best := 1e18, hx := 0, hy := 0
        loop 21 {
            oy := A_Index - 11
            loop 21 {
                ox := A_Index - 11, e := 0
                for j, row in heart.a {
                    v := R + 1 + oy + Round(j - heart.cy)
                    if (v < 1 || v > W)
                        continue
                    for i, al in row {
                        u := R + 1 + ox + Round(i - heart.cx)
                        if (u < 1 || u > W || !al)
                            continue
                        d := Base[v][u] * (1 - al) + heart.p[j][i] - O[v][u]
                        e += Min(d * d, 3600)
                    }
                }
                if (e < best)
                    best := e, hx := ox, hy := oy
            }
        }
    }
    for j, row in heart.a {
        v := R + 1 + hy + Round(j - heart.cy)
        for i, al in row {
            u := R + 1 + hx + Round(i - heart.cx)
            if (al && u >= 1 && v >= 1 && u <= W && v <= W)
                Base[v][u] := Base[v][u] * (1 - al) + heart.p[j][i]
        }
    }
    ; arrow: how much drawing it there makes the picture closer (lower = better)
    Gain(pts, ax, ay) {
        local e, q, u, v, m, d0, d1
        e := 0
        for q in pts {
            u := R + 1 + ax + q[1], v := R + 1 + ay + q[2]
            if (u < 1 || v < 1 || u > W || v > W)
                continue
            m := Base[v][u] * (1 - q[3]) + q[4], d1 := m - O[v][u], d0 := Base[v][u] - O[v][u]
            e += Min(d1 * d1, 6400) - Min(d0 * d0, 6400)
        }
        return e
    }
    ; every 10 degrees, at every place near (x0, y0) (or near the last one)
    if known
        cx := Round(arrowOnHeart.ax) - x0, cy := Round(arrowOnHeart.ay) - y0, reach := 1
    else
        cx := 0, cy := 0, reach := 6
    best := 1e18, bt := 0, bx := 0, by := 0
    t := 0
    while (t < 360) {
        if !coarseLists.Has(t)
            coarseLists[t] := SpritePoints(arrow, t - ARROW_SPRITE_DIR, 0, 0)
        pts := coarseLists[t]
        loop 2 * reach + 1 {
            ay := cy + A_Index - 1 - reach
            loop 2 * reach + 1 {
                ax := cx + A_Index - 1 - reach
                if ((e := Gain(pts, ax, ay)) < best)
                    best := e, bt := t, bx := ax, by := ay
            }
        }
        t += 10
    }
    ; then every 2 degrees around it, then every degree and half pixel
    t0 := bt
    loop 9 {
        t := t0 - 10 + 2 * A_Index, pts := SpritePoints(arrow, t - ARROW_SPRITE_DIR, 0, 0)
        loop 3 {
            ay := by + A_Index - 2
            loop 3 {
                ax := bx + A_Index - 2
                if ((e := Gain(pts, ax, ay)) < best)
                    best := e, bt := t, nx := ax, ny := ay
            }
        }
    }
    if IsSet(nx)
        bx := nx, by := ny
    ; every degree around it, the middle moved by half pixels (up to 1 px)
    scores := Map(), fx := 0, fy := 0, t0 := bt
    loop 7 {
        t := t0 - 4 + A_Index, scores[t] := 1e18
        loop 5 {
            oy := (A_Index - 3) / 2
            loop 5 {
                ox := (A_Index - 3) / 2
                e := Gain(SpritePoints(arrow, t - ARROW_SPRITE_DIR, ox, oy), bx, by)
                if (e < scores[t])
                    scores[t] := e
                if (e < best)
                    best := e, bt := t, fx := ox, fy := oy
            }
        }
    }
    off := 0
    if (scores.Has(bt - 1) && scores.Has(bt + 1)) {
        den := scores[bt - 1] - 2 * scores[bt] + scores[bt + 1]
        off := den > 0 ? Max(-0.5, Min(0.5, 0.5 * (scores[bt - 1] - scores[bt + 1]) / den)) : 0
    }
    arrowOnHeart := { x: x0, y: y0, hx: x0 + hx, hy: y0 + hy, ax: x0 + bx + fx, ay: y0 + by + fy, fit: best }
    return WrapAngle(bt + off)
}

; Gray values ("a,b,c/d,e,f", -1 = not part of it) seen on a dark background
; -> { a: opacity, p: white part (premultiplied), cx, cy: middle of the white }.
; Darker than the background = black; a dark outline (ARROW_OUTLINE) is added
; around the white: it does not show on a dark background, but over the heart.
SpriteFromGrays(data, bg) {
    s := { a: [], p: [] }
    for line in StrSplit(data, "/") {
        ra := [], rp := []
        for val in StrSplit(line, ",") {
            val := Integer(val)
            if (val < 0 || Abs(val - bg) < 8)
                ra.Push(0), rp.Push(0)
            else if (val > bg)
                al := (val - bg) / (255 - bg), ra.Push(al), rp.Push(255 * al)
            else
                ra.Push((bg - val) / bg), rp.Push(0)
        }
        s.a.Push(ra), s.p.Push(rp)
    }
    h := s.a.Length, w := s.a[1].Length, white := []
    for j, row in s.p {
        wr := []
        for i, pv in row
            wr.Push(pv / 255)
        white.Push(wr)
    }
    for j, row in white {
        for i, wv in row {
            mx := 0
            loop 3 {
                jj := j + A_Index - 2
                loop 3 {
                    ii := i + A_Index - 2
                    if (jj >= 1 && ii >= 1 && jj <= h && ii <= w)
                        mx := Max(mx, white[jj][ii])
                }
            }
            s.a[j][i] := Min(1, Max(s.a[j][i], wv + Max(0, ARROW_OUTLINE * mx - wv)))
        }
    }
    sw := 0, sx := 0, sy := 0
    for j, row in s.p
        for i, pv in row
            sw += pv, sx += pv * i, sy += pv * j
    s.cx := sx / sw, s.cy := sy / sw
    return s
}

; Sprite turned by rot degrees (clockwise), its middle at (ox, oy) from a
; pixel: [[du, dv, opacity, white], ...] for the pixels it covers
SpritePoints(s, rot, ox, oy) {
    t := rot * 0.01745329252, c := Cos(t), sn := Sin(t), pts := []
    Sample(m, fx, fy) {
        local ix, iy, ax, ay
        ix := Floor(fx), iy := Floor(fy)
        if (ix < 1 || iy < 1 || ix >= m[1].Length || iy >= m.Length)
            return 0
        ax := fx - ix, ay := fy - iy
        return (m[iy][ix] * (1 - ax) + m[iy][ix + 1] * ax) * (1 - ay)
             + (m[iy + 1][ix] * (1 - ax) + m[iy + 1][ix + 1] * ax) * ay
    }
    loop 17 {
        dv := A_Index - 9
        loop 17 {
            du := A_Index - 9, dx := du - ox, dy := dv - oy
            sx := s.cx + dx * c + dy * sn, sy := s.cy - dx * sn + dy * c
            if ((al := Sample(s.a, sx, sy)) > 0.04)
                pts.Push([du, dv, al, Sample(s.p, sx, sy)])
        }
    }
    return pts
}

MedianOf(list, default) {
    if !list.Length
        return default
    text := ""
    for val in list
        text .= val "`n"
    arr := StrSplit(Sort(RTrim(text, "`n"), "N"), "`n")
    return Integer(arr[Ceil(arr.Length / 2)])
}

; -180 < angle <= 180
WrapAngle(a) {
    a := Mod(a, 360)
    return a > 180 ? a - 360 : a <= -180 ? a + 360 : a
}

; Turns the camera until the minimap arrow points to the top (within
; ARROW_TOP_TOLERANCE degrees). Returns true when done, false if the arrow is
; not seen, the camera does not turn, or it is still not at the top after
; ARROW_MAX_MOVES moves (the caller falls back to searchForPath()).
; turn: function (key, ms) holding Left / Right (tests give a fake one)
; shot: false = look at the picture already loaded (tests)
; drag: function (px) for the last fine turn with the mouse (FineTurnWithMouse);
; the real mouse only when turn is not given; tests: a fake one or none.
AlignCameraToTop(turn := "", shot := 1, drag := "") {
    global arrowOnHeart := ""       ; places of heart / arrow: found again
    if !turn {
        turn := HoldCameraKey
        if !drag
            drag := DragCamera
    }
    zone := R_MINIMAP.Clone()
    rate := -ARROW_TURN_RATE        ; angle change per ms of Left: Left turns the arrow counter-clockwise
    prev := "", held := 0, stuck := 0, boost := 1, wentBack := false
    trail := ""                     ; angles read, for the log: "+85 > +12 > -1"
    Read() {
        local a
        ; not seen: everywhere on the minimap again, the zone is only around its last place (Nightmare Train, 01/01/2027: the character had moved
        ; since, just after the teleport, and the whole setup was dropped)
        loop ARROW_READ_TRIES {
            a := MinimapArrowHeading(&zone, shot)
            trail .= (trail = "" ? "" : " > ") (a = "" ? "?" : Format("{:+d}", Round(a)))
            if (a != "")
                break
            zone := R_MINIMAP.Clone(), arrowOnHeart := ""
            if (A_Index < ARROW_READ_TRIES)
                Sleep(200)
        }
        return a
    }
    loop ARROW_MAX_MOVES + 1 {
        h := Read()
        if (h = "") {
            path := SaveDebugCapture("ArrowNotFound", , true)
            AddToLog("Minimap arrow not found (angles read: " trail ")" (path != "" ? " (capture: " path ")" : ""))
            return false
        }
        if (prev != "") {
            moved := WrapAngle(h - prev)
            expected := rate * held
            if (Abs(moved) >= ARROW_LEARN_MIN_DEG) {
                stuck := 0, boost := 1
                r := moved / held                ; held: + ms of Left, - ms of Right
                if (Abs(r) >= 0.01 && Abs(r) <= 2)
                    rate := r
            } else if (Abs(moved) >= 3 && moved * expected < 0) {
                rate := -rate, boost := 1        ; small move, but the wrong way: the key turns the other way
            } else if (Abs(moved) < 2 && Abs(expected) >= 3 * ARROW_LEARN_MIN_DEG) {
                if (++stuck >= 3) {
                    AddToLog("The camera does not turn (is Roblox in front?) (angles read: " trail ")")
                    return false
                }
            } else if (Abs(moved) < 3) {
                boost := Min(boost * 2, 8)       ; hardly moved: hold longer next time
            }
        }
        ; Done when it reads ~0, or when it went past 0 by a small move.
        crossed := prev != "" && h * prev < 0 && Abs(h) <= ARROW_CROSS_TOLERANCE && Abs(prev) <= ARROW_CROSS_TOLERANCE
        tol := A_Index > ARROW_LATE_MOVES ? ARROW_TOP_TOLERANCE_LATE : ARROW_TOP_TOLERANCE
        ; Went past 0 with the shortest hold (fast camera: one frame turns more
        ; than the tolerance): no smaller step exists, keep the better side.
        ; Worse than before: one shortest hold back, then stop there.
        if (prev != "" && h * prev < 0 && Abs(held) <= ARROW_HOLD_MIN && !crossed && Abs(h) > tol) {
            if (Abs(h) <= Abs(prev) || wentBack) {
                crossed := true
            } else {
                key := held > 0 ? "Right" : "Left"
                turn(key, ARROW_HOLD_MIN)
                held := key = "Left" ? ARROW_HOLD_MIN : -ARROW_HOLD_MIN
                prev := h, wentBack := true
                Sleep(ARROW_SETTLE_MS)
                continue
            }
        }
        if (crossed || Abs(h) <= tol) {
            ; the camera may still slide a little after the key: look again
            Sleep(ARROW_CONFIRM_MS)
            if ((h2 := Read()) = "")
                h2 := h                     ; not seen any more: it was at the top a moment ago
            if (Abs(h2) <= Max(Abs(h), tol) + 2) {
                AddToLog("Correct Angle (minimap arrow at the top, " (A_Index - 1) " moves, angles read: " trail ")")
                if (drag && ARROW_DRAG_ON && Abs(h2) > ARROW_DRAG_TOLERANCE)
                    FineTurnWithMouse(h2, drag, () => MinimapArrowHeading(&zone, shot))
                return true
            }
            h := h2                         ; still moving: go on from there
        }
        if (A_Index > ARROW_MAX_MOVES)
            break
        ms := Abs(h / rate) * boost
        ms := Round(Min(Max(ms, ARROW_HOLD_MIN), A_Index = 1 ? ARROW_FIRST_HOLD_MAX : ARROW_HOLD_MAX))
        key := (h * rate < 0) ? "Left" : "Right"     ; the key bringing the angle towards 0
        turn(key, ms)
        held := key = "Left" ? ms : -ms
        prev := h
        Sleep(ARROW_SETTLE_MS)
    }
    AddToLog("Minimap arrow still not at the top after " ARROW_MAX_MOVES " moves (angles read: " trail ")")
    return false
}

HoldCameraKey(key, ms) {
    SendInput("{" key " down}")
    Sleep(ms)
    SendInput("{" key " up}")
}

; After the keys: brings the read angle h (degrees, the keys stopped within
; ~2) to ARROW_DRAG_TOLERANCE with small right-button drags. The mouse speed
; (degrees per pixel, and which way) is learned with the first drags and kept
; in arrowDragRate for the next alignments. Gives up (camera left as the keys
; put it, close enough) if the arrow is lost or the drag does not turn.
; dragFn: function (px) dragging px pixels sideways (DragCamera, tests: fake)
; readFn: function () returning the angle read now
FineTurnWithMouse(h, dragFn, readFn) {
    global arrowDragRate
    probe := ARROW_DRAG_PROBE_PX, drags := 0
    trail := Format("{:+.1f}", h)
    loop ARROW_DRAG_MOVES {
        if (Abs(h) <= ARROW_DRAG_TOLERANCE)
            break
        if arrowDragRate
            px := Round(-h / arrowDragRate)
        else
            px := h > 0 ? -probe : probe     ; guess: dragging right turns the arrow clockwise
        px := Max(-ARROW_DRAG_MAX_PX, Min(ARROW_DRAG_MAX_PX, px))
        if !px
            break                            ; less than one pixel
        dragFn(px), drags++
        Sleep(ARROW_SETTLE_MS)
        h2 := readFn()
        trail .= " > " (h2 = "" ? "?" : Format("{:+.1f}", h2))
        if (h2 = "") {
            AddToLog("Mouse fine turn: minimap arrow lost (angles read: " trail ")")
            return false
        }
        moved := WrapAngle(h2 - h)
        if (Abs(moved) >= ARROW_DRAG_LEARN_DEG) {
            arrowDragRate := moved / px
        } else if !arrowDragRate {
            if (probe >= ARROW_DRAG_MAX_PX) {
                AddToLog("Mouse fine turn: the drag does not turn the camera (angles read: " trail ")")
                return false
            }
            probe := Min(probe * 2, ARROW_DRAG_MAX_PX)   ; too short to learn: longer
        } else if (Abs(px * arrowDragRate) >= 2 * ARROW_DRAG_LEARN_DEG && Abs(moved) < 2) {
            arrowDragRate := 0                           ; did not turn as learned: learn again
        }
        h := h2
    }
    AddToLog("Mouse fine turn (" drags " drags, angles read: " trail ")")
    return Abs(h) <= ARROW_DRAG_TOLERANCE
}

; Right button held at PT_CAMERA_DRAG, the mouse moved px pixels sideways
; (steps of ARROW_DRAG_STEP_PX, one per frame), released.
; The steps are true relative moves (mouse_event, no vertical part): with the
; right button held Roblox reads raw mouse moves, and MouseMove(..., "R")
; sends absolute positions, which tilted the camera up (Debug/Snapshot of
; 04/12, 22h38).
DragCamera(px) {
    MouseMove(PT_CAMERA_DRAG[1], PT_CAMERA_DRAG[2], 0)
    Sleep(30)
    Click("Down Right")
    Sleep(60)
    rest := px
    while rest {
        d := Abs(rest) > ARROW_DRAG_STEP_PX ? (rest > 0 ? ARROW_DRAG_STEP_PX : -ARROW_DRAG_STEP_PX) : rest
        DllCall("mouse_event", "UInt", 0x0001, "Int", d, "Int", 0, "UInt", 0, "UPtr", 0)   ; MOUSEEVENTF_MOVE
        rest -= d
        Sleep(20)
    }
    Sleep(60)
    Click("Up Right")
}
