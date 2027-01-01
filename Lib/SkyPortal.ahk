; ==============================================================================
; Sky Portal: tiers (user 29/12/2026: "il faudrait qu'on puisse choisir les tiers qu'on veut",
; from 3 to 12)
; ==============================================================================
; Each card says its tier at its top left, "[T6]". Measured on the user's 12 captures of 29/12/2026
; 14:36 (T3 to T10): the letters have one exact hue per tier, from yellow-green (T3) to red (T10),
; and nearly the same red from T10 on. T10, T11 and T12 are told apart by the shape of the second
; figure: two strokes = 0, a wide foot = 2, else 1. T11 and T12 were never seen: only this rule.
global SKY_TIERS      := [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
global SKY_LIST       := [183, 236, 412, 150]      ; cards on screen: left, top, width, height read (lower = darkened)
global SKY_COLUMNS    := [0, 74, 148, 223, 297, 371]
global SKY_HUES       := [0.851, 0.623, 0.453, 0.325, 0.235, 0.167]     ; T4 to T9: (middle - lowest) / (highest - lowest)
global SKY_SCROLLS    := 70           ; wheel steps at most (200 cards = 34 rows of 73 px)
global SKY_SCROLL_GAP := 250          ; ms after a wheel step

; Middle of a card of a tier ticked in the Activity tab, the highest one of the first screen that
; has some; 0 = none in the whole list
SkyPortalCard() {
    wanted := SkyTiersWanted(), before := "", same := 0
    loop SKY_SCROLLS {
        if (card := SkyBestCard(wanted)) {
            Sleep(200)                                     ; the list may still be moving
            if (card := SkyBestCard(wanted)) {
                AddToLog("Sky Portal: tier " card.tier)
                return [card.x, card.y]
            }
        }
        now := ""
        for card in SkyCards()
            now .= card.tier ":" card.x ":" card.y " "
        same := (now = before) ? same + 1 : 0, before := now
        if (same >= 2)                                     ; the end of the list
            break
        HoverPoint(400, 330)
        ScrollDown(1, SKY_SCROLL_GAP)
    }
    AddToLog("Sky Portal: no portal of the tiers chosen")
    return 0
}

; Tiers ticked in the Activity tab, all of them when none is
SkyTiersWanted() {
    wanted := Map()
    for tier in SKY_TIERS
        if AppConfig.SkyTiers["T" tier]
            wanted[tier] := true
    if !wanted.Count
        for tier in SKY_TIERS
            wanted[tier] := true
    return wanted
}

SkyBestCard(wanted) {
    best := 0
    for card in SkyCards()
        if (wanted.Has(card.tier) && (!best || card.tier > best.tier))
            best := card
    return best
}

; The cards on screen whose tier is read: [{tier, x, y}], x y = a point of the card to click
SkyCards() {
    left := SKY_LIST[1], top := SKY_LIST[2], w := SKY_LIST[3], h := SKY_LIST[4]
    grid := GridColors(left, top, w, h), cards := []
    for dx in SKY_COLUMNS {
        y := 0
        while (y < h - 10) {
            if !SkyInk(grid, w, dx, y) {
                y++
                continue
            }
            ; "[T6]": coloured pixels on 5 lines, sometimes 4. The frame of a card has 3 at most, 1 or 2 pixels each
            lines := n := sum := 0
            loop 9 {
                hits := SkyInk(grid, w, dx, y + A_Index - 1, &hues)
                lines += hits > 0, n += hits, sum += hues
            }
            if (lines < 4 || n < 14) {
                y++
                continue
            }
            tier := SkyTier(sum / n, grid, w, dx, y)
            if (top + y + 30 <= 412)
                cards.Push({ tier: tier, x: left + dx + 38, y: top + y + 30 })
            y += 40
        }
    }
    return cards
}

; Pixels of the full colour of a tier on one line of a label, hues = their hues added
SkyInk(grid, w, dx, y, &hues := 0) {
    hues := n := 0
    loop 26 {
        c := grid[y * w + dx + 7 + A_Index], r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        if (b < 44 || b > 66 || Max(r, g) < 246 || Max(r, g) > 250 || Min(r, g) < b)
            continue
        n++, hues += r >= g ? (g - b) / (r - b) : 2 - (r - b) / (g - b)       ; green above red: T3
    }
    return n
}

SkyTier(hue, grid, w, dx, y) {
    if (hue > 1)
        return 3
    if (hue < 0.142)
        return SkySecondFigure(grid, w, dx, y)
    best := 1
    for i, h in SKY_HUES
        if (Abs(h - hue) < Abs(SKY_HUES[best] - hue))
            best := i
    return best + 3
}

; "[T1?]": 10, 11 or 12. y = first line of the figures
SkySecondFigure(grid, w, dx, y) {
    two := foot := 0
    loop 6 {
        line := A_Index, runs := [], was := false
        loop 27 {
            c := grid[(y + line - 1) * w + dx + 7 + A_Index], r := c >> 16 & 0xFF, b := c & 0xFF
            if (ink := r >= 175 && r - b >= 95)
                was ? runs[runs.Length]++ : runs.Push(1)
            was := ink
        }
        if (line >= 2 && line <= 4)
            two += runs.Length >= 6                        ; [ T 1 0 0 ]
        else if (line >= 5 && runs.Length >= 3)
            foot := Max(foot, runs[runs.Length - 1])       ; what is before the last "]"
    }
    return two >= 2 ? 10 : foot >= 4 ? 12 : 11
}
