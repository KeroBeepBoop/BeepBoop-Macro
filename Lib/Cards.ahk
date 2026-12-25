; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Cards.ahk - Card picker (priority order from the "Cards" tab)
; ==============================================================================
; credits: raynnpjl for the card selector
;
; The 3 offered cards are read first (title of each card, textCards in
; imageForCS.ahk), then the one highest in the priority list is voted for.
; Each card is the picture that matches its title with the SMALLEST tolerance:
; "Enemy Speed I" and "Enemy Speed II" differ by a few pixels only, the right
; one matches exactly (or nearly), the other one only from ~0.02-0.05.
; A card that is not recognized (new card, shine over the title) is read again;
; if it stays unknown, a picture is saved in Debug\cards to add it.
; ==============================================================================

#Requires AutoHotkey v2.0

global R_CARD_PICK    := [130, 400, 630, 500]
global R_CARD_CONFIRM := [350, 520, 400, 560]
; Click before the cards are read (closes / untargets the unit): the "x6" icon right of
; the units, same as PT_REWARDS_NEXT. Before: 59, 572, where the game added a bell
; (notifications, client x 54-87, y 556-590) next to the settings (22/12/2026).
global PT_UNTARGET    := [607, 555]
; Banner of the card screen (screen; client 295-505, 146-180): "Choose a card..."
; / "The weather shifts...". Found on 83 card screens at <= 0.04 tolerance and on
; no other screen even at 0.3 (23 pictures): searched at CARD_BANNER_TOL.
global R_CARD_BANNER   := [330, 192, 540, 226]
global CARD_BANNER_TOL := 0.1
global CARD_VOTE_TIMEOUT := 40000     ; ms: longest wait for the end of the vote
; Vote button (client): always at the same place, centre 340, 498. It has 2
; sizes: large (x 282-398, y 484-512) and small (x 290-388, y 485-510). The
; old points (288,486 ...) were outside the small one: never seen when small
; (07/12/2026, every CardNoVote capture). Points inside both sizes, same colors
; in both: green Vote at 296,489 / 340,489 / 384,489 / 300,500, red Cancel at
; 460,489 / 510,500.
global PT_CARD_VOTE := [340, 498]
global CARD_VOTE_PIXELS := [[296, 489, 0x4DF200], [340, 489, 0x4DF200], [384, 489, 0x4DF200], [300, 500, 0x36B40E],
                            [460, 489, 0xF00000], [510, 500, 0xB30F0F]]
global CARD_VOTE_CLICKS := 3          ; Vote clicks at most (the button stays: click again)
global CARD_CLICK_DY    := 10         ; px under the card title where the card is clicked
; The Vote button is often shown before any card is clicked (32 of 69
; CardUnknown123 captures, taken before the click): it cannot tell that the
; game took the card. A Vote click too early is caught: the button stays and
; is clicked again (ConfirmCardVote).
global CARD_VOTE_DELAY  := 500        ; ms between the card click and the first Vote click (before: 1500, 700)
global CARD_VOTE_HOVER  := 250        ; ms the mouse rests on Vote before clicking (before: 60)
global CARD_VOTE_RETRY  := 1200       ; ms at most after a Vote click for the button to go (checked every 100 ms) before clicking again
global CARD_CLOSE_WAIT  := 300        ; ms after the card screen is gone before clicking units again (before: 1000)

; Title zone of each card (screen; client x 150-298 / 327-474 / 505-652, y 210-252).
; y down to 252 (was 246 until 12/12/2026): a card drawn smaller with a white border
; has its title ~12 px lower (pictures card_*_v2s, Lib/imageForCS.ahk)
global R_CARD_SLOTS := [[185, 256, 333, 298], [362, 256, 509, 298], [540, 256, 687, 298]]
; Tolerances tried in order: the first one where a picture matches gives the card.
; Tested on 77 card selects (07/12/2026): right card at <= 0.08, other cards
; from 0.02 (same card, other tier) / 0.17 (other card); 0.3 matches anything.
global CARD_TOL_STEPS := [0.0001, 0.005, 0.01, 0.015, 0.02, 0.03, 0.04, 0.05, 0.06, 0.08, 0.1, 0.12]
; Titles in the font of the Roblox update of 10/12/2026 (textCardsV2, imageForCS.ahk):
; accepted only up to this tolerance. On 54 titles in the new font (10/12/2026) the
; right picture matched at <= 0.005, the closest wrong one at 0.015 (a tier picture on
; the next tier's title): a card whose tier has no picture yet stays unknown instead of being
; read as another tier. (Never 0: FindText then retries at 0.05 by itself.)
global CARD_V2_MAX_TOL := 0.01        ; last step of CARD_V2_STEPS
; Steps tried in the new font, finer: the closest picture wins. With the steps
; above (0.0001, 0.005, 0.01) two tiers often matched at the same step and the
; first one in the list was taken: "Spellproof Enemies II" read as "I" (night of
; 11/12/2026). On 332 titles with these steps: right card at <= 0.009, always
; closer than any other picture (closest: Spellproof II picture on a I title,
; 0.006 vs 0.003). A tier with no picture yet can still be read as a near tier
; (Spellproof I picture on II titles: 0.0075).
global CARD_V2_STEPS := [0.0001, 0.001, 0.002, 0.003, 0.004, 0.005, 0.006, 0.0075, 0.009, 0.01]
; Weather screen in the new font (textWeatherV2): steps up to 0.04.
; On the 255 weather titles of 10-11/12/2026 (21 cards): right card at <= 0.03 when
; no shine is over it, no other card at <= 0.1 (weather names share no tiers). At
; 0.05 a Rain Barrel half under the shine was once read as Mud with fewer pictures:
; the shine is waited out instead (CARD_READ_TRIES).
global CARD_WEATHER_STEPS := [0.0001, 0.005, 0.01, 0.015, 0.02, 0.025, 0.03, 0.04]
global CARD_READ_TRIES := 5           ; reads when a card is not recognized (shine over a title: 3 were not enough, 07/12/2026)
global CARD_READ_WAIT  := 400         ; ms between two reads

; Name -> [title in game, effect] (log and Cards tab tooltip)
global CARD_INFO := Map(
    ; enemy cards (red): more SummerPearls, harder enemies
    "resistant1",     ["Resistant Enemies I",   "+30% SummerPearls`n+50 enemy physical resist`n+50 enemy magic resist"],
    "resistant2",     ["Resistant Enemies II",  "+70% SummerPearls`n+100 enemy physical resist`n+100 enemy magic resist"],
    "resistant3",     ["Resistant Enemies III", "+150% SummerPearls`n+50% secret drop rate`n+200 enemy physical resist`n+200 enemy magic resist"],
    "health1",        ["Enemy Health I",        "+30% SummerPearls`n+50% enemy health"],
    "health2",        ["Enemy Health II",       "+70% SummerPearls`n+80% enemy health`n+25% secret drop rate"],
    "health3",        ["Enemy Health III",      "+150% SummerPearls`n+200% enemy health`n+50% secret drop rate"],
    "speed1",         ["Enemy Speed I",         "+30% SummerPearls`n+25% enemy speed"],
    "speed2",         ["Enemy Speed II",        "+70% SummerPearls`n+50% enemy speed`n+25% secret drop rate"],
    "speed3",         ["Enemy Speed III",       "+150% SummerPearls`n+100% enemy speed`n+50% secret drop rate"],
    "regen1",         ["Enemy Regen I",         "+30% SummerPearls`n+0.5% enemy regen"],
    "regen2",         ["Enemy Regen II",        "+70% SummerPearls`n+2% enemy regen`n+25% secret drop rate"],
    "regen3",         ["Enemy Regen III",       "+150% SummerPearls`n+5% enemy regen`n+50% secret drop rate"],
    "shield1",        ["Enemy Shield I",        "+30% SummerPearls`n+3 enemy shield"],
    "shield2",        ["Enemy Shield II",       "+70% SummerPearls`n+6 enemy shield`n+25% secret drop rate"],
    "shield3",        ["Enemy Shield III",      "+150% SummerPearls`n+10 enemy shield`n+50% secret drop rate"],   ; 11/12/2026, new font only
    "plated1",        ["Plated Enemies I",      "+30% SummerPearls`n+75 enemy physical resist"],
    "plated2",        ["Plated Enemies II",     "+70% SummerPearls`n+150 enemy physical resist"],
    "spellproof1",    ["Spellproof Enemies I",  "+30% SummerPearls`n+75 enemy magic resist"],
    "spellproof2",    ["Spellproof Enemies II", "+70% SummerPearls`n+150 enemy magic resist"],   ; 11/12/2026, new font only
    "spellproof3",    ["Spellproof Enemies III", "+150% SummerPearls`n+50% secret drop rate`n+300 enemy magic resist"],
    "explosive1",     ["Explosive Deaths I",    "+30% SummerPearls`n+6 explosive deaths range"],
    "explosive2",     ["Explosive Deaths II",   "+70% SummerPearls`n+12 explosive deaths range`n+25% secret drop rate"],
    "explosive3",     ["Explosive Deaths III",  "+150% SummerPearls`n+24 explosive deaths range`n+50% secret drop rate"],
    "random_curses1", ["Random Curses I",       "+70% SummerPearls`n2 random tier 1 curses`n+25% secret drop rate"],
    "random_curses2", ["Random Curses II",      "+150% SummerPearls`n2 random tier 2 curses`n+50% secret drop rate"],
    ; player cards (green)
    "attack1",        ["Attack I",              "+12% attack"],
    "attack2",        ["Attack II",             "+25% attack"],
    "attack3",        ["Attack III",            "+40% attack"],   ; 11/12/2026, new font only
    "range1",         ["Range I",               "+15% range"],
    "range2",         ["Range II",              "+25% range"],
    "range3",         ["Range III",             "+35% range"],
    "cooldown1",      ["Cooldown I",            "-5% cooldown"],
    "cooldown2",      ["Cooldown II",           "-10% cooldown"],
    "yen1",           ["Yen I",                 "+3000 yen"],
    "yen2",           ["Yen II",                "+6000 yen"],
    "yen3",           ["Yen III",               "+12000 yen"],
    "boss_damage1",   ["Boss Damage I",         "+35% boss damage"],
    "boss_damage2",   ["Boss Damage II",        "+50% boss damage"],
    "random_blessings1", ["Random Blessings I", "2 random tier 1 blessings"],
    ; weather Starfall (blue, "The weather shifts...")
    "cosmic_rays",    ["Cosmic Rays",           "Starfall card`n+50% SummerPearls`n+15% cooldown"],
    "wishing_star",   ["Wishing Star",          "Starfall card`n+100% Star Golem chance"],
    "doomsday",       ["Doomsday",              "Starfall card`n+100% SummerPearls`n+100% secret drop rate`n+100% enemy health"],
    "stardust",       ["Stardust",              "Starfall card`n+6000 yen"],
    "starforged",     ["Starforged",            "Starfall card`n+50% SummerPearls`n+50% secret drop rate`n+50% enemy health"],
    ; weather Inferno (orange, "The weather shifts...")
    "scorch",         ["Scorch",                "Inferno card`n+50% SummerPearls`n+15% cooldown"],
    "firebreak",      ["Firebreak",             "Inferno card`n-30% enemy speed"],
    "heatwave",       ["Heatwave",              "Inferno card`n+50% SummerPearls`n+25% enemy speed"],
    "phoenix",        ["Phoenix",               "Inferno card`n+100% SummerPearls`n+50% enemy health`n+25% enemy speed"],
    "cinders",        ["Cinders",               "Inferno card`n+50% boss damage"],
    ; weather Blizzard (light blue, "The weather shifts...")
    "frostbite",      ["Frostbite",             "Blizzard card`n-30% enemy speed"],
    "permafrost",     ["Permafrost",            "Blizzard card`n+50% SummerPearls`n+3 enemy shield"],
    "ice_breaker",    ["Ice Breaker",           "Blizzard card`n+50% boss damage"],
    "hailstorm",      ["Hailstorm",             "Blizzard card`n+50% SummerPearls`n+50% enemy health"],
    "whiteout",       ["Whiteout",              "Blizzard card`n+100% SummerPearls`n+50% enemy health`n-15% range"],
    "bonfire",        ["Bonfire",               "Blizzard card`n+75% fire damage taken"],
    ; weather Windy (green glow, "The weather shifts...")
    "cyclone",        ["Cyclone",               "Windy card`n+100% SummerPearls`n+30% enemy flying chance`n+25% enemy speed"],
    "gale",           ["Gale",                  "Windy card`n+50% SummerPearls`n+15% enemy flying chance"],
    "crosswind",      ["Crosswind",             "Windy card`n+50% SummerPearls`n+15% cooldown"],
    "grounded",       ["Grounded",              "Windy card`n-20% enemy flying chance"],
    "kite_strings",   ["Kite Strings",          "Windy card`n+75% damage vs flying"],
    ; weather Magical (purple, "The weather shifts...")
    "arcane_storm",   ["Arcane Storm",          "Magical card`n+100% SummerPearls`n+50% enemy health`n+150 enemy physical resist"],
    "mana_shield",    ["Mana Shield",           "Magical card`n+50% SummerPearls`n+3 enemy shield"],
    "arcane_ward",    ["Arcane Ward",           "Magical card`n+50% SummerPearls`n+75 enemy physical resist"],
    "leyline",        ["Leyline",               "Magical card`n-15% cooldown"],
    "mana_surge",     ["Mana Surge",            "Magical card`n+40% magic damage taken"],
    "dispel",         ["Dispel",                "Magical card`n-110 enemy physical resist"],
    ; weather Flooded (blue, wave icon, "The weather shifts...")
    "tsunami",        ["Tsunami",               "Flooded card`n+100% SummerPearls`n+50% enemy speed`n+50% enemy health"],
    "rising_tide",    ["Rising Tide",           "Flooded card`n+50% SummerPearls`n+50% enemy health"],
    "tidal_surge",    ["Tidal Surge",           "Flooded card`n+50% SummerPearls`n+50% burst enemy speed"],
    "low_tide",       ["Low Tide",              "Flooded card`n-25% enemy speed"],
    "salvage",        ["Salvage",               "Flooded card`n+6000 yen"],
    ; weather Stormy (storm cloud icon)
    "supercell",      ["Supercell",             "Stormy card`n+100% SummerPearls`n+50% enemy health`n-15% range"],
    "squall",         ["Squall",                "Stormy card`n+50% SummerPearls`n+25% enemy speed"],
    "thunderhead",    ["Thunderhead",           "Stormy card`n+50% SummerPearls`n-15% range"],
    "eye_of_storm",   ["Eye of the Storm",      "Stormy card`n+25% range"],
    "lightning_rod",  ["Lightning Rod",         "Stormy card`n-50% lightning strikes"],
    "conductor",      ["Conductor",             "Stormy card`n+75% storm damage taken"],
    ; weather Sandstorm (gold, desert icon; 10/12/2026, new font only)
    "haboob",         ["Haboob",                "Sandstorm card`n+100% SummerPearls`n+50% enemy health`n+75 enemy magic resist"],
    "sand_armor",     ["Sand Armor",            "Sandstorm card`n+50% SummerPearls`n+3 enemy shield"],
    "dust_devil",     ["Dust Devil",            "Sandstorm card`n+50% SummerPearls`n+40 enemy magic resist"],
    "sandblast",      ["Sandblast",             "Sandstorm card`n+40% physical damage taken"],
    "clear_skies",    ["Clear Skies",           "Sandstorm card`n-55 enemy magic resist"],
    "buried_treasure", ["Buried Treasure",      "Sandstorm card`n+6000 yen"],
    ; weather Rainy (rain cloud icon)
    "torrent",        ["Torrent",               "Rainy card`n+100% SummerPearls`n+50% enemy speed`n+50% enemy health"],
    "washout",        ["Washout",               "Rainy card`n+50% SummerPearls`n+50% enemy health"],
    "flash_flood",    ["Flash Flood",           "Rainy card`n+50% SummerPearls`n+25% enemy speed"],
    "mud",            ["Mud",                   "Rainy card`n-25% enemy speed"],
    "rain_barrel",    ["Rain Barrel",           "Rainy card`n+6000 yen"],
    ; player cards
    "active_cooldown1", ["Active Cooldown I",   "-20% active cooldown"],
    "active_cooldown2", ["Active Cooldown II",  "-30% active cooldown"],
    "cooldown3",      ["Cooldown III",          "-15% cooldown"],
    "random_blessings2", ["Random Blessings II", "2 random tier 2 blessings"],
    "double_attack",  ["Double Attack, Half Range", "Doubles attack`nHalves range"],
    "double_range",   ["Double Range",          "Doubles range"],
    ; enemy card
    "plated3",        ["Plated Enemies III",    "+150% SummerPearls`n+50% secret drop rate`n+300 enemy physical resist"]
)

CardTitle(name) => CARD_INFO.Has(name) ? CARD_INFO[name][1] : name

; Tooltip text of a card (Cards tab)
CardTooltip(name) {
    if !CARD_INFO.Has(name)
        return name
    return CARD_INFO[name][1] "`n" CARD_INFO[name][2]
}

; Card screen on screen? The banner first: the Vote button is not always shown
; (07/12/2026: a card screen with "Vote ends in: 6s (4 players voting)" and no
; button was not seen, the macro clicked a unit through the cards until
; "Unit inaccessible" and never upgraded it again).
; Vote / pick_card: strict (no Robust retries). pick_card is a tiny 12 px
; picture: with Robust tolerance 0.15 in its 500x100 zone it was "found" on
; screens without cards (7 times, 07/12/2026 21:15: "Weather Alert" message
; at wave 1), the macro then stopped clicking units and waited for nothing.
cardSelectorOpened() {
    return CardBannerSeen() || Seen(confirmCard confirmCard2, R_CARD_CONFIRM, , , true)
        || Seen(pick_card, R_CARD_PICK, , , true)
}

; card_choose2 / confirmCard2: same text in the font of the Roblox update of 10/12/2026
CardBannerSeen() {
    r := R_CARD_BANNER
    return FindText(&x, &y, r[1], r[2], r[3], r[4], CARD_BANNER_TOL, CARD_BANNER_TOL,
                    card_choose card_choose2 card_weather card_weather2, 1, 0)
}

cardSelector() {
    global bufferPaused := true       ; no unit click (buffer) while the cards are on screen
    try {
        picked := PickBestCard()
        ; the cards stay until the vote ends (timer): wait, clicking nothing,
        ; instead of clicking units through the card screen
        endTick := A_TickCount + CARD_VOTE_TIMEOUT
        while (cardSelectorOpened() && A_TickCount < endTick) {
            CheckScheduledTasks()
            Sleep(100)
        }
        if cardSelectorOpened()
            AddToLog("Card screen still open after " CARD_VOTE_TIMEOUT // 1000 " s")
        bufferPaused := false
        SleepWithBufferTick(CARD_CLOSE_WAIT)  ; cards closing; buffer activations may run
    } finally {
        bufferPaused := false
    }
}

; Reads the 3 offered cards on one screenshot: names ("" = not recognized)
; and where each title was found (screen).
ReadOfferedCards(&pos, shot := true) {
    ft := FindText()
    if shot
        ft.ScreenShot()
    ; one set of pictures only: in the new font the OLD pictures matched other
    ; tiers (Enemy Speed II / III read as Enemy Speed I at 0.08, 10/12/2026)
    kind := CardScreenKind(ft)
    cards := ReadCardTitles(ft, kind, &pos)
    ; weather banner not seen (bright background, 12/12/2026) and no card read
    ; with the other pictures: the weather pictures are tried too
    if (kind = "new" && cards[1] = "" && cards[2] = "" && cards[3] = "")
        cards := ReadCardTitles(ft, "weather", &pos)
    return cards
}

; The 3 titles with the pictures of one kind of card screen (CardScreenKind)
ReadCardTitles(ft, kind, &pos) {
    cards := [], pos := []
    titles := (kind = "weather") ? textWeatherV2 : (kind = "new") ? textCardsV2 : textCards
    steps := (kind = "weather") ? CARD_WEATHER_STEPS : (kind = "new") ? CARD_V2_STEPS : CARD_TOL_STEPS
    for r in R_CARD_SLOTS {
        name := "", px := 0, py := 0
        for tol in steps {
            for cardName, pattern in titles {
                if ft.FindText(&x, &y, r[1], r[2], r[3], r[4], tol, tol, pattern, 0, 0) {
                    name := cardName, px := x, py := y
                    break
                }
            }
            if (name != "")
                break
        }
        cards.Push(name), pos.Push([px, py])
    }
    return cards
}

; Card screen on the last screenshot: "weather" (weather banner of the new font,
; Roblox update of 10/12/2026: textWeatherV2), "new" (other banner / Vote button
; of the new font: textCardsV2), "old" (old font: textCards). Nothing seen: "new",
; the old font is gone.
CardScreenKind(ft) {
    b := R_CARD_BANNER, c := R_CARD_CONFIRM, m := FIND_MARGIN, t := CARD_BANNER_TOL
    Found(pattern, r) => ft.FindText(&x, &y, r[1] - m, r[2] - m, r[3] + m, r[4] + m, t, t, pattern, 0, 0)
    if Found(card_weather2 card_weather3, b)
        return "weather"
    if Found(card_choose2, b) || Found(confirmCard2, c)
        return "new"
    if Found(card_choose card_weather, b) || Found(confirmCard, c)
        return "old"
    return "new"
}

OfferedCardsText(cards) {
    text := ""
    for i, name in cards
        text .= (i > 1 ? " | " : "") (name = "" ? "?" : CardTitle(name))
    return text
}

; Votes for the offered card highest in the priority list
PickBestCard() {
    AddToLog("Picking card in priority order")
    if UpgradeTabOpened() {
        ClickPoint(PT_CLOSE_UPGRADE)
        Sleep(100)
    }
    ClickWait(PT_UNTARGET[1], PT_UNTARGET[2], 100)
    CheckScheduledTasks()

    ; a card can be hidden for a moment (shine animation over its title)
    loop CARD_READ_TRIES {
        cards := ReadOfferedCards(&pos)
        unknown := 0
        for name in cards
            unknown += (name = "")
        if !unknown
            break
        if (A_Index < CARD_READ_TRIES)
            Sleep(CARD_READ_WAIT)
    }
    AddToLog("Cards offered: " OfferedCardsText(cards))
    ; picture when one of the 3 cards is not recognized, in Debug\cards (to add
    ; it); the name says which card: CardUnknown2_... = the middle one
    if unknown {
        slots := ""
        for i, name in cards
            slots .= (name = "") ? i : ""
        if (path := SaveDebugCapture("CardUnknown" slots, "cards"))
            AddToLog("Unknown card (" slots "): picture saved in " path)
    }

    best := 0
    for cardName in AppConfig.CardPriority {
        for i, name in cards {
            if (name = cardName) {
                best := i
                break 2
            }
        }
    }
    if !best {
        AddToLog("Failed to pick a card (no offered card recognized)")
        return false
    }

    ; ONE click (BetterClick: small move first, Roblox needs it). Before it was a
    ; double click: the 2nd click took the vote back, the Vote button stayed and
    ; nothing was voted (07/12/2026, "Picked card" logged but no card chosen).
    ClickCard(pos[best])
    AddToLog("Picked card: " CardTitle(cards[best]))
    Sleep(CARD_VOTE_DELAY)            ; the game takes the card first, then Vote
    ConfirmCardVote()
    return true
}

; Vote click, slower than BetterClick (10 + 50 ms): the mouse rests on the button
; first so Roblox sees it over the button (hover) before the click.
ClickVoteButton() {
    MouseMove(PT_CARD_VOTE[1], PT_CARD_VOTE[2])
    Sleep(CARD_VOTE_HOVER)
    MouseMove(1, 0, , "R")
    Sleep(100)
    MouseClick("Left", -1, 0, , , , "R")
    Sleep(100)
}

; Click a card (its title position from ReadOfferedCards, screen), a bit under the title
ClickCard(p) {
    ClickFound(p[1], p[2] + CARD_CLICK_DY)
}

; Vote button (MVP: "your card vote counts twice"; without it, clicking the
; card is the vote). Clicked at its fixed place, then checked: still there =
; the click was not taken, click again (before: one click, never checked).
VoteButtonSeen() {
    if Seen(confirmCard confirmCard2, R_CARD_CONFIRM)
        return true
    for p in CARD_VOTE_PIXELS {
        if !PixelSeen(p[3], p[1] - 2, p[2] - 2, p[1] + 2, p[2] + 2, 40)
            return false
    }
    return true
}

; The card is never clicked again here: the button can stay while the card is
; voted (capture CardNoVote_20261207_210600: picked Cyclone has 2 votes, Vote
; still shown), and a 2nd click on the card can take the vote back.
ConfirmCardVote() {
    clicks := 0, seen := false
    endTick := A_TickCount + 6000
    while (A_TickCount < endTick && clicks < CARD_VOTE_CLICKS) {
        if VoteButtonSeen() {
            seen := true
            ClickVoteButton()
            clicks++
            ; done as soon as the button goes (before: always 1.2 s)
            if WaitUntil(() => !VoteButtonSeen(), CARD_VOTE_RETRY, 100) {
                AddToLog("Card vote confirmed" (clicks > 1 ? " (" clicks " clicks)" : ""))
                return true
            }
            continue
        }
        if (!seen && !cardSelectorOpened())   ; cards already gone
            return true
        Sleep(200)
    }
    if seen {
        AddToLog("Vote button still shown after " clicks " clicks")
    } else if cardSelectorOpened() {
        ; picture once per run: shows whether a button was there but not seen
        static noButtonShot := false
        AddToLog("No Vote button seen (not the MVP: the card click is the vote)")
        if noButtonShot
            return true
        noButtonShot := true
    }
    ; picture of what is on screen, to see why (Debug\cards)
    if (path := SaveDebugCapture("CardNoVote", "cards"))
        AddToLog("Card vote: picture saved in " path)
    return false
}
