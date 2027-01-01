; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Candy.ahk - Stadium Survival: Candy Buckets bought with the tickets left
; over (user 25/12/2026, captures 11:41)
; ==============================================================================
; A Candy Bucket (Stadium Shop > Boosts, 500 tickets, 1000 at most) is what "Use
; Boosts" spends at the end of a Survival match (SurvivalWaves.ahk). Above
; CANDY_TICKETS tickets: "Buy 100" (50,000), again while there are more than that.
; Bought during the vote, once the walls are placed: the tickets are on screen
; (top left), and the shop is where the captures show it. The vote over: next match.
; The tickets are read twice: the small counter first (no click), then the bigger
; one of the open shop, just before each purchase. That one not read: nothing is bought.
; ==============================================================================
#Requires AutoHotkey v2.0

global CANDY_TICKETS      := 50000        ; bought above that many tickets
global CANDY_PACKS_MAX    := 3            ; packs at most in one vote (a few seconds each)
global CANDY_PAUSE        := 5            ; nothing bought (1000 in hand?): the shop is left alone for that many matches
global PT_SHOP_IN_VOTE    := [50, 265]    ; "Stadium Shop" during the vote (moved on 31/12/2026: over "Defenses", as in the match)
global PT_SHOP_BOOSTS     := [204, 267]   ; "Boosts" category
global PT_SHOP_CANDY      := [333, 290]   ; "Candy Bucket"
global PT_SHOP_BESIDE_CANDY := [330, 430]   ; empty part of the shop, not under that panel
global CANDY_BUY_LEFT     := 397          ; its panel: "Buy", "Buy 10", "Buy 100" (y 352, 383, 414)
global CANDY_BUY_LAST     := [404, 424]   ; rows where the middle of "Buy 100" is
global candyPause         := 0
global TICKET_ZONE        := [18, 118, 64, 139]     ; client: the counter under the HP bar, without its ticket
global SHOP_TICKET_ZONE   := [535, 446, 619, 474]   ; the one of the open shop

; Survival, vote on screen, walls placed: Candy Buckets while there are more than CANDY_TICKETS tickets
BuyCandyBuckets() {
    global candyPause
    if (!StadiumPlaysSurvival() || !AppConfig.SurvivalBuyCandy || !VoteBoxSeen())
        return
    if (candyPause > 0) {
        candyPause--
        return
    }
    tickets := TicketsSeen()
    if (tickets = "" || (tickets >= 0 && tickets <= CANDY_TICKETS))
        return
    if !OpenShopInVote() {
        path := SaveDebugCapture("StadiumShopNotOpen", , true), candyPause := CANDY_PAUSE
        AddToLog("Stadium Shop: did not open, no Candy Bucket bought" (path != "" ? " (capture: " path ")" : ""))
        return
    }
    bought := 0, why := ""
    loop CANDY_PACKS_MAX {
        have := ShopTicketsTwice()
        if (have < 0)
            why := "tickets not read"
        if (have <= CANDY_TICKETS || !VoteBoxSeen())
            break
        if !BuyCandyPack(&why)
            break
        bought++
        AddToLog("Stadium Shop: 100 Candy Buckets bought (" have " tickets before)")
        if (have - 50000 <= CANDY_TICKETS)       ; not enough for another one
            break
        if !(WaitUntil(StadiumShopOpen, 1500, 150) || (VoteBoxSeen() && OpenShopInVote()))
            break
    }
    if (why != "") {
        path := SaveDebugCapture("StadiumShopCandy", , true)
        AddToLog("Stadium Shop: " why ", no " (bought ? "more " : "") "Candy Bucket bought" (path != "" ? " (capture: " path ")" : ""))
        if !bought
            candyPause := CANDY_PAUSE
    }
    PassClickToContinue(0, PT_SHOP_BESIDE_CANDY)
    if StadiumShopOpen()
        CloseStadiumShop()
}

OpenShopInVote() {
    loop 2 {
        ClickPoint(PT_SHOP_IN_VOTE)
        if WaitUntil(StadiumShopOpen, SHOP_OPEN_WAIT, 200) {
            Sleep(400)
            return true
        }
        if !VoteBoxSeen()
            break
    }
    return false
}

; One "Buy 100". Clicked once: it spends 50,000 tickets. true once the item is received
BuyCandyPack(&why) {
    rows := ShopBuyWait(300, CANDY_BUY_LEFT)     ; the panel may still be open
    loop 2 {
        if (rows.Length = 3)
            break
        ClickWait(PT_SHOP_BOOSTS[1], PT_SHOP_BOOSTS[2], 500)
        ClickPoint(PT_SHOP_CANDY)
        rows := ShopBuyWait(SHOP_PANEL_WAIT, CANDY_BUY_LEFT)
    }
    if (rows.Length != 3 || rows[3] < CANDY_BUY_LAST[1] || rows[3] > CANDY_BUY_LAST[2]) {
        why := "Buy 100 not green (Candy Buckets full?)"
        return false
    }
    ClickPoint([CANDY_BUY_LEFT + 76, rows[3]])
    if PassClickToContinue(SHOP_ITEM_WAIT, PT_SHOP_BESIDE_CANDY, 600)
        return true
    why := "Buy 100 clicked, nothing received"
    return false
}

; The tickets of the open shop, read the same twice (they may still be going down), -1 if not
ShopTicketsTwice() {
    last := ""
    loop 8 {
        now := ShopTicketsSeen()
        if (now != "" && now >= 0 && now = last)
            return now
        last := now
        Sleep(150)
    }
    return -1
}

; The tickets, -1 when they can't be read, "" when no counter is there
TicketsSeen() => TicketNumber(TICKET_ZONE)
ShopTicketsSeen() => TicketNumber(SHOP_TICKET_ZONE)

; A "123,456" in yellow on black. Its size changes with its length (8 to 15 px high):
; measured on the picture, then the digits are read (ReadDigits, StadiumWalls.ahk) at a
; few sizes around it, until one number came 3 times (twice at the end, the others less).
TicketNumber(z) {
    cols := z[3] - z[1] + 1, rows := z[4] - z[2] + 1, colors := GridColors(z[1], z[2], cols, rows), i := 0, ink := []
    loop rows {
        row := []
        loop cols
            c := colors[++i], row.Push(Max(0, Min(1, (Min((c >> 8) & 0xFF, ((c >> 16) & 0xFF) * 0.8) - (c & 0xFF) * 0.6 - 30) / 90)))
        ink.Push(row)
    }
    top := 0, low := 0, first := 0, last := 0
    for y, row in ink {                          ; rows of the digits: the comma alone goes lower
        n := 0
        for x, v in row
            n += v >= 0.5
        if (n >= 4)
            top := top ? top : y, low := y
    }
    if (!top || low - top < 6 || top = 1 || low = rows)
        return ""
    comma := 0, from := 0                        ; columns with ink; the comma has some under the digits
    loop cols {
        x := A_Index, m := 0
        loop low - top + 1
            m := Max(m, ink[top + A_Index - 1][x])
        if (m >= 0.5)
            first := first ? first : x, last := x
        if (low < rows && ink[low + 1][x] >= 0.35)
            comma := comma ? comma : x, from := x
    }
    if !first
        return -1
    votes := Map(), best := ""
    for sizes in [[0, 1], [0.5, 1], [0, 0.94], [1, 0.94], [0, 1.06], [-0.5, 1.06], [1, 1], [-0.5, 1]]
        for dy in [0, 0.5, -0.5] {
            high := (low - top + 1 + sizes[1]) / 14, wide := high * sizes[2], y := top - 1 + dy - sizes[1] / 2, text := ""
            if comma {
                a := ReadDigits(ink, first - 1.5, comma - 1.2 - 0.3 * high, y, wide, high)
                b := a = "" || StrLen(a) > 3 ? "" : ReadDigits(ink, from + 0.2, last + 0.5, y, wide, high)
                if (StrLen(b) = 3)
                    text := a b
            } else if (StrLen(a := ReadDigits(ink, first - 1.5, last + 0.5, y, wide, high)) <= 3)
                text := a
            if (text = "")
                continue
            votes[text] := (votes.Has(text) ? votes[text] : 0) + 1
            if (best = "" || votes[text] > votes[best])
                best := text
            if (votes[best] >= 3 && votes.Count = 1)
                return Integer(best)
        }
    if (best = "" || votes[best] < 2)
        return -1
    for text, n in votes
        if (text != best && n * 2 > votes[best])
            return -1
    return Integer(best)
}
