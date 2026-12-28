; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/StadiumUpgrades.ahk - Stadium Climb: the shop's upgrades bought with the
; tickets, floor after floor (user 27/12/2026, captures 11:44)
; ==============================================================================
; End screen of a floor, before "Next Floor". The red number on the "Stadium Shop"
; button says that something can be bought: without it the shop is not opened.
; Stadium Shop > Defense Upgrades: a card with a red "!" can be bought now; one
; with a price and no "!" is on sale but too expensive (all dim: Concrete Wall, 4000,
; seen 27/12/2026 21:53); the others wait for a floor.
; Every defense that can be bought is bought, walls first (user 27/12/2026 21:55: the
; gummy balls were not bought). The tickets left are kept while one is too expensive:
; Max Health only when no defense is on sale (user: "only if there are no more
; defenses to buy").
; A card's panel covers the others: the category is chosen again before each look.
; ==============================================================================
#Requires AutoHotkey v2.0

global UPG_CARDS := [["Walls", 333, 292], ["Mines", 514, 292], ["Cannons", 604, 292], ["Gummy balls", 333, 382], ["Towers", 424, 382], ["Decoys", 424, 292]]      ; middle of each card, the first ones first
global UPG_HEALTH        := ["Max Health", 333, 292]
global PT_SHOP_DEFENSES  := [204, 309]   ; "Defense Upgrades" category (PT_SHOP_UPGRADES: Stadium.ahk)
global PT_SHOP_EMPTY     := [330, 450]   ; under the cards, beside their panels
global UPG_MAX           := 12           ; purchases at most after one floor
global UPG_HEALTH_MAX    := 5            ; Max Health: at most that many of them
global UPG_PAUSE         := 2            ; nothing bought: the shop is left alone for that many floors
global UPG_CLICK_WAIT    := 2500         ; ms: Upgrade clicked -> its button changes, or an item is received
global upgPause          := 0

ClimbBuyUpgrades() {
    global upgPause
    if (CurrentMode() != STADIUM_CLIMB || !AppConfig.StadiumBuyUpgrades)
        return
    if (upgPause > 0) {
        upgPause--
        return
    }
    if !ShopBadgeSeen()
        return
    loop 2 {
        ClickPoint(PT_STADIUM_SHOP_MATCH)
        if (open := WaitUntil(StadiumShopOpen, SHOP_OPEN_WAIT, 200))
            break
    }
    if !open {
        path := SaveDebugCapture("StadiumShopNotOpen", , true), upgPause := UPG_PAUSE
        AddToLog("Stadium Shop: did not open, no upgrade bought" (path != "" ? " (capture: " path ")" : ""))
        return
    }
    Sleep(400)
    why := "", bought := BuyUpgrades(&why)
    AddToLog("Stadium Shop: " (bought ? bought " upgrade(s) bought" : "no upgrade bought") (why != "" ? ", " why : ""))
    if !bought
        upgPause := UPG_PAUSE
    ShopCategory(PT_SHOP_UPGRADES, false)        ; no panel left over the X
    CloseStadiumShop()
}

; Returns the number bought. why: what stopped it
BuyUpgrades(&why) {
    bought := 0, health := 0
    loop UPG_MAX {
        if !ShopCategory(PT_SHOP_DEFENSES, true) {
            why := "Defense Upgrades not seen" ShopProof()
            break
        }
        next := 0, waits := ""
        for i, card in UPG_CARDS {
            if ShopCardReady(card) {
                next := card
                break
            }
            if (ShopCardOnSale(card) || ShopCardTooDear(card))
                waits := waits = "" ? card[1] : waits
        }
        if (!next && waits != "") {
            why := "waiting for more tickets (" StrLower(waits) ")"
            break
        }
        if !next {                               ; no defense on sale: Max Health
            if (health >= UPG_HEALTH_MAX)
                break
            if !ShopCategory(PT_SHOP_UPGRADES, false) {
                why := "Upgrades not seen" ShopProof()
                break
            }
            if !ShopCardReady(UPG_HEALTH)
                break
            next := UPG_HEALTH
        }
        if !BuyUpgrade(next) {
            why := next[1] ": nothing bought" ShopProof()
            break
        }
        bought++, health += next = UPG_HEALTH
    }
    return bought
}

ShopProof() => (path := SaveDebugCapture("StadiumShopUpgrade", , true)) != "" ? " (capture: " path ")" : ""

; Its card, then the green button of its panel. true: the tickets went down
BuyUpgrade(card) {
    before := ShopTicketsTwice()
    ClickPoint([card[2], card[3]])
    if !(button := ShopGreenWait(SHOP_PANEL_WAIT))
        return false
    ClickPoint(button)
    start := A_TickCount, item := 0
    loop {
        Sleep(150)
        if (item := PassClickToContinue(0, PT_SHOP_EMPTY))
            break
        now := ShopGreenButton(), left := ShopTicketsSeen()
        if (!now || Abs(now[2] - button[2]) > 4 || (left != "" && left >= 0 && left < before) || A_TickCount - start > UPG_CLICK_WAIT)
            break
    }
    Sleep(300)
    if !WaitUntil(StadiumShopOpen, 1500, 150)    ; the panel may be over its X
        ShopCategory(PT_SHOP_UPGRADES, false)
    after := ShopTicketsTwice()
    if (before < 0 || after < 0 || after >= before) {    ; the counter may be under the panel, or not down yet
        ShopCategory(PT_SHOP_DEFENSES, true)
        after := ShopTicketsTwice()
    }
    if (before >= 0 && after >= 0 ? after >= before : !item)
        return false
    AddToLog("Stadium Shop: " card[1] " upgraded" (before >= 0 && after >= 0 ? " (" before - after " tickets, " after " left)" : ""))
    return true
}

; Shows a category without any panel over it: another one first, so that the panel of a card
; is gone. defenses: Defense Upgrades, else Upgrades. false: not seen
ShopCategory(pt, defenses) {
    other := defenses ? PT_SHOP_UPGRADES : PT_SHOP_DEFENSES
    loop 2 {
        ClickWait(other[1], other[2], 350)
        ClickPoint(pt)
        if WaitUntil(() => ShopCategorySeen(defenses), 1500, 150) {
            Sleep(200)
            return true
        }
        ClickWait(PT_SHOP_EMPTY[1], PT_SHOP_EMPTY[2], 400)
    }
    return false
}

; Its title ("Defense Upgrades:" is longer than "Items for Sale:"), and nothing over the shop:
; a card's panel hides a part of the line under "Stadium Shop", or of the X
ShopCategorySeen(defenses) {
    long := ShopInk(430, 220, 34, 18, ShopYellow) >= 60, short := ShopInk(390, 220, 34, 18, ShopYellow) >= 60
    return short && long = !!defenses && ShopInk(500, 187, 50, 15, ShopPale) >= 60 && ShopInk(565, 187, 50, 15, ShopPale) >= 60 && ShopXWhole()
}
ShopPale(r, g, b) => r >= 225 && g >= 200 && b >= 100 && b <= 210 && r - b >= 45
ShopXWhole() => ShopInk(645, 135, 51, 41, (r, g, b) => r >= 200 && g <= 70 && b <= 80) >= 800

; The red number of the "Stadium Shop" button (end screen)
ShopBadgeSeen() => ShopInk(8, 229, 20, 20, (r, g, b) => r >= 200 && g <= 40 && b <= 50) >= 60

; A red "!" on the card: enough tickets, right floor
ShopCardReady(card) => ShopInk(card[2] + 24, card[3] - 46, 22, 24, (r, g, b) => r >= 190 && g <= 60 && b <= 70) >= 120

; A price on it: right floor. The others have a dim name and "Next Upg:" / "Unlocks at:"
ShopCardOnSale(card) {
    x := card[2], y := card[3]
    return ShopInk(x - 14, y + 6, 38, 15, (r, g, b) => r >= 200 && g >= 130 && g <= 225 && b <= 90) >= 60
        && ShopInk(x - 38, y + 22, 76, 16, (r, g, b) => Min(r, g, b) >= 225) >= 60
}

; Too expensive: its price is there, dim like the rest of the card ("Next Upg: Floor 45" is bright)
ShopCardTooDear(card) {
    x := card[2], y := card[3]
    return ShopInk(x - 14, y + 6, 38, 15, (r, g, b) => r >= 200 && g >= 130 && g <= 225 && b <= 90) <= 15
        && ShopInk(x - 14, y + 6, 38, 15, (r, g, b) => r >= 110 && r < 200 && g >= 80 && g <= 170 && b <= 60 && r - g >= 15 && r - g <= 70) >= 60
        && ShopInk(x - 38, y + 22, 76, 16, (r, g, b) => Min(r, g, b) >= 120 && Min(r, g, b) < 225 && Max(r, g, b) - Min(r, g, b) < 25) >= 120
}

ShopYellow(r, g, b) => r >= 200 && g >= 170 && b <= 90
; Points of a zone (client) with that colour
ShopInk(x, y, w, h, fits) {
    n := 0
    for c in GridColors(x, y, w, h)
        n += fits((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)
    return n
}

; The green button of a card's panel (its place depends on the card), seen twice at the same place
ShopGreenWait(waitMs) {
    start := A_TickCount, last := 0
    loop {
        now := ShopGreenButton()
        if (now && last && now[1] = last[1] && now[2] = last[2])
            return now
        last := now
        if (A_TickCount - start >= waitMs)
            return 0
        Sleep(120)
    }
}

; Its middle, 0 = none: a line green all along (above its text), then green at both ends under it.
; (27/12/2026: the gummy balls' panel is longer, its button at y 535, looked for down to 510 only; the text
; of Max Health goes up to 10 px from the ends: neither was ever bought)
; The highest one when there are several ("Buy", "Buy xN"). A greyed one is darker
ShopGreenButton() {
    static X0 := 272, Y0 := 240, STEP := 2, COLS := 262, ROWS := 160, LONG := 65
    colors := GridColors(X0, Y0, COLS, ROWS, STEP)
    Green(row, col) {
        c := colors[(row - 1) * COLS + col], g := (c >> 8) & 0xFF
        return g >= 140 && g - ((c >> 16) & 0xFF) >= 70 && g - (c & 0xFF) >= 90
    }
    loop ROWS {
        row := A_Index, streak := 0, best := 0, last := 0
        loop COLS {
            streak := Green(row, A_Index) ? streak + 1 : 0
            if (streak > best)
                best := streak, last := A_Index
        }
        if (best < LONG)
            continue
        first := last - best + 1, low := row
        while (low < ROWS && Green(low + 1, first + 2) + Green(low + 1, first + 3) + Green(low + 1, last - 2) + Green(low + 1, last - 3) >= 3)
            low++
        if (low - row >= 6 && low - row <= 18)               ; 12 to 36 px high
            return [X0 + STEP * ((first + last) // 2 - 1), Y0 + STEP * ((row + low) // 2 - 1)]
    }
    return 0
}
