; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Dungeon.ahk - the dungeon run: which room, shop, treasures, curses, chests, keys
; ==============================================================================
; Rework of the game of 31/12/2026: 3 floors, each one a whole map with rooms, room keys,
; a shop, curses kept for the run, and all the chests opened at the end with the luck gained.
; The screens are read by Lib/DungeonRead.ahk. The macro only acts on what it reads:
;   DungeonMenu    one screen after the other until a battle starts
;   DungeonMap     reads the rooms of the floor, takes the best one (DungeonChoose)
; Order (user 31/12/2026: the most rewards without too many unbearable curses, mind the elements):
; keys, treasures and coins first, then the better path of a crossroads, the shop, what the keys open, the rare chests,
; the curses last (they are kept as little time as possible), the boss at the very end.
; When not everything can be had (paths, keys), the list of the Activity tab says what is wanted first.
; ==============================================================================

#Requires AutoHotkey v2.0

global PT_DUNGEON_LOBBY    := [30, 400]      ; Dungeon button in the lobby
global PT_DUNGEON_IN_GAME  := [520, 120]     ; "Open Dungeon" at the end of a match
global PT_DUNGEON_CLOSE    := [659, 123]     ; red X of the window
global PT_DUNGEON_ENTER    := [399, 439]     ; "Enter Dungeon", "Resume Dungeon", "Next Floor", "End Dungeon" once won, "Open Later"
global PT_DUNGEON_MENU     := [455, 439]     ; "Menu" of the map. On its left: "End Dungeon", never clicked before the last boss is beaten
global PT_DUNGEON_NEUTRAL  := [330, 150]     ; under the title of the window, no button there
global PT_MAP_CENTER       := [454, 400]     ; "Center": the room in the middle of the floor, zoomed in
global PT_MAP_MIDDLE       := [330, 270]     ; the mouse there for the wheel: the middle of the map, that "-" zooms out around
global PT_MAP_MINUS        := [410, 400]     ; "-": zooms out, nothing more once the rooms are the smallest
global ASKED_YES_X         := 321            ; green button of a question, y: DungeonPicture.Pair()
global ASKED_NO_X          := 478            ; the red one
global BATTLE_CLOSE        := [552, 576]     ; X of "Start Battle?": as far above the middle of the window as its buttons are below
global PT_KEEP_OLD         := [276, 439]     ; "Keep Old" of "Choose a Run". On its right: "Use New", never clicked
global PT_DUNGEON_OK       := [400, 384]     ; "Depths Unlocked!"
global PT_SHOP_LEAVE       := [344, 439]
global PT_SHRINE_ACCEPT    := [535, 342]
global PT_SHRINE_REJECT    := [343, 449]
global PT_CURSE_ICON       := [562, 272]     ; on the panel of a Cursed Room: its name comes up under the mouse
global PT_LEAVE_PARTY      := [782, 114]     ; red X of the party box
global PT_DIED_CONTINUE    := [400, 385]     ; "You Died!": Continue (green button 310-490, 362-406)
global R_DIED_TEXT         := [285, 245, 585, 315]
global PT_TRADE_DECLINE    := [760, 245]
global PT_REWARD_SKIP      := [240, 300]     ; passes an item received (character picture of the chest menu: no button there)

global DUNGEON_STEPS        := 120           ; screens passed at most before the caller tries again
global DUNGEON_UNKNOWN_WAIT := 8000          ; ms on a screen that is not known
global DUNGEON_START_WAIT   := 12000         ; ms for the loading screen after "Battle"
global DUNGEON_TRIES        := 2             ; a room lost that many times is left alone
global DUNGEON_SAME_CLICKS  := 4             ; the same button clicked that many times for nothing: the room is left alone
global DUNGEON_TURNS        := 40            ; the map read that many times without a battle in between: another activity for one match
global DUNGEON_STOP_LOSSES  := 3             ; defeats in a row ("Stop after 3 losses")
global DUNGEON_BOSS_TRIES   := 5             ; without that option: another activity for one match after that many
global DUNGEON_BLIND        := 3             ; rooms not read (clicks lost): looked at again that many times per floor before a curse or the boss
global DUNGEON_GIVE_UP      := 5             ; times it was opened without starting a battle: another activity for one match
global DUNGEON_CAPTURE_MAX  := 500           ; pictures per run and per folder with the option "Send the dungeon pictures to Discord" (~0.7 MB each)
global UNKNOWN_CAPTURE_MAX  := 10            ; without it: only a screen, a treasure or a curse that is not known, to add it

; A room by the name on its panel. key: its line in the Activity tab ("" = always played); rank: when it is played; last: what is left of
; its worth on the last floor, where a treasure or a key has little time left to help
global DUNGEON_ROOMS := Map(
    "Crossroads",      { key: "",          rank: 1 },                 ; "Reveal" is free
    "Star Room",       { key: "Star",      rank: 3 },
    "Key Room",        { key: "Key",       rank: 4,  last: 0.55 },
    "Vault",           { key: "Vault",     rank: 5,  last: 0.6 },
    "Treasure Room",   { key: "Treasure",  rank: 6,  last: 0.5 },
    "Battle Room",     { key: "Battle",    rank: 7,  last: 0.6 },
    "Normal Chest Room", { key: "RareChest", rank: 6.5, part: 0.5 },  ; on the paths of a crossroads (01/01/2027): a chest, half of a rare one
    "Coin Room",       { key: "Battle",    rank: 7,  last: 0.6 },     ; the same: 300 coins
    "Secret Room",     { key: "Secret",    rank: 7.2 },               ; free: keys 30 %, coins 25 %, a treasure 15 %, a chest 15 %, a curse 15 %
    "Shop",            { key: "Shop",      rank: 8,  last: 0.4 },
    "Rare Chest Room", { key: "RareChest", rank: 10 },
    "Lotus Garden",    { key: "Lotus",     rank: 12 },
    "Shrine",          { key: "Shrine",    rank: 13 },
    "Cursed Room",     { key: "Cursed",    rank: 14 },
    "Forge",           { key: "Forge",     rank: 16, last: 0.4 },     ; its screen is not known yet: after everything else
    "Floor Boss",      { key: "",          rank: 20 },
    "Final Boss",      { key: "",          rank: 20 })
global RANK_PATH := 7.5                      ; the rooms of a crossroads at the earliest: everything else that is free was won, the keys are known
global RANK_KEYS := 9                        ; after the shop: the rooms opened with keys
global RANK_CURSE := 13                      ; from there: a curse, or the end of the floor
; The shop closes for good: it waits until no room can give coins any more (user 01/01/2027: "il vaut mieux attendre qu'elle ait tout"), even after
; the curses. Not with enough coins for everything in it
global RANK_SHOP_LAST := 14.5
global SHOP_RICH      := 2500                ; the 2 room keys (600) and 3 treasures
global SHOP_CHEAPEST  := 200                 ; nothing under that price: not entered for nothing
; What a room is worth by its place in the list of the Activity tab (DungeonOrder), to choose a path of a crossroads and what the keys open.
; A key kept for the next floor: this much of a Key Room, the first one, the second one... (user 01/01/2027: "peser le pour et le contre", "les garder
; pour les prochaines floors"): one key opens a treasure, two of them (99) a Vault (130) or a closed path with a rare chest, not a treasure (60)
global ROOM_WORTHS := [160, 150, 130, 110, 100, 90, 70, 60, 50, 45, 40, 25]
global SPARE_KEYS  := [0.5, 0.4, 0.25, 0.15]
; Which treasure is behind a padlock or on a path (user 01/01/2027: "savoir si ce qu'il y a derrière, ça vaut le coup ou pas"): its name comes up under
; the mouse. The worth of its room is the one above for a treasure of PRIZE_USUAL (TREASURE_WORTHS), more or less for the others. A Vault that is
; still closed shows a cup: not known before its keys are paid
global PRIZE_USUAL := Map("Treasure Room", 65, "Vault", 90)
global PRIZE_MOST  := 3, PRIZE_LEAST := 0.4
; Activity tab, each room by its key: its name, its tooltip
global DUNGEON_ROOM_TEXTS := Map(
    "Lotus",     ["Lotus Garden", "Floor 3, 2 keys. Difficulty x9, 3 elements banned."],
    "Star",      ["Star Room", "No fight: a treasure to choose."],
    "Vault",     ["Vault", "2 keys: a treasure to choose and a chest."],
    "Key",       ["Key Room", "A battle that gives a room key."],
    "RareChest", ["Rare Chest Room", "A harder battle for a rare chest, 2 elements banned.`nAlso the Normal Chest Rooms, worth half of it."],
    "Cursed",    ["Cursed Room", "A rare chest and +20% luck, but a curse until the end of the run.`nPlayed just before the boss, with the curses ticked in Curses only."],
    "Shrine",    ["Shrine", "No fight: a Legendary treasure, a chest and +20% luck, but a super curse.`nJust before the boss. Taken when the treasure is worth the curse: see Treasures."],
    "Treasure",  ["Treasure Room", "A battle for one treasure. Some of them need a key."],
    "Shop",      ["Shop", "Treasures and room keys for the coins of the run."],
    "Forge",     ["Forge", "Not known yet: played last."],
    "Secret",    ["Secret Room", "Free: keys, coins, a chest or a treasure, but a curse in 15% of cases.`nOpened once the battles are won."],
    "Battle",    ["Battle Room", "A battle for coins. Also the Coin Rooms."])

; What a treasure is worth when there is a choice (Vault, Star Room, Shop) by its place in the list of the Activity tab (DungeonTreasures,
; the usual order: TREASURE_ORDER, Settings.ahk). The first one: more than anything else in a shop
global TREASURE_WORTHS := [400, 150, 140, 130, 100, 98, 96, 96, 95, 90, 85, 84, 80, 78, 76, 75, 75, 74, 74, 72, 70, 68, 65, 62, 60, 60, 55, 50, 48, 47, 46, 45, 45, 42, 40, 35, 30, 25, 20]
; Activity tab: what the ones seen do (their text in the game)
global TREASURE_TEXTS := Map("Philosopher's Stone", "Your normal chests become rare ones.", "Inverted Spear", "+555% True Damage.", "Dragonslayer", "+150% Physical Damage.",
    "Warlord's Wheel", "Units with your team's most common element: +120% damage.", "Great Tomb Ring", "Summons: +75% health, damage and range.",
    "Hidden Treasure", "With the Curse of Blindness: a treasure you can't see.", "Stolen Page", "More copies of a treasure to choose.",
    "Operating Room", "The first locked room opened on each floor is free.", "Kanabo", "+75% Physical Damage.", "Power Scouter", "Boosted elements are 40% stronger.",
    "Ignition Gloves", "Burning enemies take +80% damage.", "Devil Chainsaw", "Bleeding enemies take +75% damage.", "Katana", "+15% Attack.", "Mist Katana", "+30% Attack.",
    "Spirit Bow", "+75% Range.", "Shuriken", "+15% Range.", "Yumi", "+20% Range.", "Omamori", "+20% Luck (+230% at most).", "Engine Boots", "-20% Attack Cooldown (-60% at most).",
    "Ninja Headband", "-10% Attack Cooldown (-60% at most).", "Bloodcurdling Katana", "Attacks add 15% of their damage as Bleed over 10s, +75% if they bleed already.", "Grimoire", "+75% Magic Damage.",
    "Mage Coat", "+40% Magic Damage.", "Ice Lily", "-18% Enemy Speed (-50% at most).", "Freezing Rapier", "Stunned, frozen and slowed enemies take +75% damage.",
    "Gas Canister", "Poisoned enemies take +90% damage.", "Burning Horn", "Burns deal +60% damage to bleeding enemies.")
global TREASURE_BY_RARITY := Map("Secret", 120, "Mythic", 90, "Legendary", 65, "Epic", 45, "Rare", 25)      ; one not in the list
global SHOP_PRICES        := Map("Secret", 1200, "Mythic", 800, "Legendary", 500, "Epic", 300, "Rare", 200)  ; read on 31/12/2026 (Secret, Mythic: not seen yet)
global ROOM_KEY_PRICES    := [200, 400]                                                      ; the first one, the second one

; The curses by the word that names them. The first ones: Cursed Rooms, from SUPER_CURSES_FROM: Shrines. Accepted by default
; (Settings.ahk, the Shrines with their treasures: DungeonShrines): the ones that the user took by hand on 31/12/2026, Blindness, that makes no match harder, and Flying, that
; changes nothing (user: every unit hits what flies, only the "soaring" ones are a problem, never in the dungeon)
global DUNGEON_CURSES := ["Mage", "Undeath", "Resolve", "Blindness", "Adaptation", "Isolation", "Regen", "Flying", "Wind", "Poverty", "Locks", "Pallidification", "Eruption", "Banishment", "Exhaustion", "Rift", "Vitality"]
global SUPER_CURSES_FROM := 12
; Activity tab, in the same order: its name, its tooltip
global DUNGEON_CURSE_TEXTS := [
    ["The Mage", "Magic damage is halved."],
    ["Undeath", "Enemies revive once at half health."],
    ["Resolve", "Enemies can't be stunned, frozen or knocked back:`nof your Slows, the macro takes those with the effect Slow or Taunt."],
    ["Blindness", "You can't see what a treasure is until you own it."],
    ["Adaptation", "Enemies immune to physical in one room, to magic in another:`nthe macro takes your units of the other kind."],
    ["Isolation", "Units can't buff other units: your Buffers stay out."],
    ["Regen", "Enemies heal 2%."],
    ["Flying", "Every enemy flies. Your units hit them all the same.`nThe Magician is not taken as a slow: his gums only slow what walks."],
    ["Wind", "Enemies are 25% faster."],
    ["Poverty", "You earn half the yen."],
    ["Locks", "Locked rooms cost 1 more key."],
    ["Pallidification", "+80 enemy elemental resistance."],
    ["Eruption", "Enemies that explode reach farther."],
    ["Banishment", "Your last 3 slots are locked."],
    ["Exhaustion", "Units used in a room can't be used in the next one:`nwrite a second DPS."],
    ["The Rift", "Enemies come out halfway down the path, bosses are slower."],
    ["Vitality", "Enemies have 3x health, except bosses."]]

; The run, as long as the macro is running. floor: its number; map: "column,row" -> look of each room, rooms: the same -> what
; its panel says (DungeonLook), lost: -> defeats, clicks: -> buttons that did nothing, left: -> left alone; next: the room whose
; battle was asked for, playing: once it has started, result: how it ended; losses: in a row; asked: the question expected after
; a click; empty: opened for nothing; turns: the map read, since the last battle; hard: the level lost twice, usual: the highest one of
; the ordinary rooms of this floor; looked: places on the map when its left end was looked at; names: the same as map -> the name read;
; had: the top of the map before a room opened without a fight; again: every room read once more before the boss, or a room refused; cross: the crossroads revealed; doors: the rooms that need keys (for
; the shop).
; For the units (DungeonTeam.ahk): curses, owned (treasures) taken by the macro, types: what the treasures add to a kind of damage,
; tired: the units used in the last room won
global dungeonRun := NewDungeonRun()
NewDungeonRun(losses := 0) => { floor: 0, map: Map(), rooms: Map(), lost: Map(), clicks: Map(), names: Map(), left: Map(), cross: Map(), doors: [], next: 0, playing: 0, result: "",
    losses: losses, begun: false, asked: "", empty: 0, turns: 0, hard: 99, usual: 0, looked: 0, had: 0, blind: 0, again: false, secondTry: false, otherOnce: false, line: "", curses: Map(), owned: Map(), types: Map(), tired: [], odd: [], under: [], leftSeen: false, near: "", paths: Map(), asks: 0, bag: "", passed: [], prizes: Map(), noPrize: 0, keysSaid: "", freeLock: false, lockOpened: 0 }

PlaysDungeon() => currentActivity = "Dungeon"

CloseLobbyPopups() {
    FindWeeklyPopUp()
    CloseHolidayCalendar()
    if Seen(TradeRequest)
        ClickWait(PT_TRADE_DECLINE[1], PT_TRADE_DECLINE[2], 500)
}

; ==============================================================================
; Entering, leaving
; ==============================================================================
GoToDungeon() {
    if dungeonRun.otherOnce {                ; it could not go on, from inside a match (DungeonGiveUp)
        dungeonRun.otherOnce := false
        return ChooseNoKeysMap()
    }
    SetActivity("Dungeon", "Going To Dungeon")
    DungeonTeamCheck()
    ClickWait(PT_DUNGEON_LOBBY[1], PT_DUNGEON_LOBBY[2], 500)
    DungeonMenu()
}

; Closes the window, that covers "Return to lobby", and goes back to the lobby (from inside a dungeon)
LeaveDungeonToLobby() {
    loop 4 {
        gone := 0                                              ; (seen closed twice in a row)
        ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 100)
        if WaitUntil(() => (gone := DungeonPicture().Screen() = "" ? gone + 1 : 0) >= 2, 1500, 150)
            break
    }
    ClickLobbyButton(true)
    Sleep(100)
    throw MatchOver("lobby")
}

; No key, or the dungeon can't go on: the "No-Keys Fallback" activity for one match, then the dungeon is tried again
DungeonGiveUp(why, replaying, capture := true) {
    dungeonRun.empty := dungeonRun.turns := 0, dungeonRun.asked := ""
    if capture
        SaveDebugCapture("DungeonStopped", , true)
    SendAlert(why ": playing " AppConfig.NoKeysMap " instead.", capture)
    if replaying {
        dungeonRun.otherOnce := true
        LeaveDungeonToLobby()
    }
    CloseLobbyPopups()                                         ; "Don't Miss Out!" over the cross (14/12)
    ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)
    ChooseNoKeysMap()
}

; The activity chosen for when the dungeon can't be played ("No-Keys Fallback", Activity tab)
ChooseNoKeysMap() {
    if TeamWanted()                                            ; the units of the dungeon are equipped: the ones of the preset for this activity
        EquipPresetTeam(true)
    if (AppConfig.NoKeysMap = "Sacred Planet Act4")
        GoToRaid("Sacred Planet Act4", false)                  ; v1.7: matchmaking for this one
    else
        StartActivity(AppConfig.NoKeysMap)
}

; "Enter Dungeon" (one key) or "Resume Dungeon": true = the macro has gone to something else
PressEnterDungeon(pic, screen) {
    keys := pic.RunKeys()
    if (screen = "resume") {
        AddToLog("Dungeon: going on with the run" (keys >= 0 ? " (" keys " dungeon keys left)" : ""))
    } else if (keys = 0 || (screen = "menu" && keys < 1)) {
        if (AppConfig.BuyKeys && !AlreadyInArray(toDoList, "buykeys"))        ; only with "Auto-Buy Keys"
            toDoList.Push("buykeys")
        DungeonGiveUp("No dungeon key", false, false)
        return true
    }
    loop 3 {                                                   ; (a click can be lost)
        ClickPoint(PT_DUNGEON_ENTER)
        if !WaitUntil(() => !AlreadyInArray(["enter", "resume", "menu"], DungeonPicture().Screen()), 3000, 250)
            continue
        if (screen = "enter") {
            global dungeonRun := NewDungeonRun(dungeonRun.losses)
            dungeonRun.asked := "enter"                        ; (no question was seen there)
            dungeonTeam.fails := 0
            AddToLog("Dungeon: new run" (keys > 0 ? " (" keys - 1 " dungeon keys left)" : ""))
        }
        return false
    }
    ; Refused, a red text under the window: "Leave your party to play this alone!" (31/12/2026, an account still in the party of another one)
    if (AppConfig.PartyRole = "Off" && ShowsColour("red", PT_LEAVE_PARTY[1] - 6, PT_LEAVE_PARTY[2]) && ++dungeonRun.empty <= 2) {
        AddToLog("Dungeon: not opened, leaving the party to play it alone")
        ClickPoint(PT_LEAVE_PARTY)
        if WaitUntil(LeaveWindowSeen, 2000)
            ClickPoint(PT_LEAVE), Sleep(1000)
        return false
    }
    DungeonGiveUp("The dungeon does not open", false)
    return true
}

; ==============================================================================
; The window, one screen after the other
; ==============================================================================
; true = a battle starts. false = not yet, the callers open the window again, or something else was started instead
;   replaying = true when called from inside a dungeon (Replay Dungeon)
DungeonMenu(replaying := false) {
    since := 0, dungeonRun.begun := false
    if (++dungeonRun.empty > DUNGEON_GIVE_UP) {
        DungeonGiveUp("The dungeon was opened " DUNGEON_GIVE_UP " times without a battle", replaying)
        return false
    }
    loop DUNGEON_STEPS {
        CheckScheduledTasks()
        if (IsLoadingScreen() || IsVoteStartVisible())
            return DungeonStarted()
        pic := DungeonPicture(), screen := pic.Screen()
        if (screen != "")
            since := 0
        done := false
        switch screen {
            case "enter", "menu", "resume":
                if (replaying && screen != "resume")           ; the run is over: a new one starts from the lobby
                    LeaveDungeonToLobby()
                done := PressEnterDungeon(pic, screen)
            case "map":      done := DungeonMap(replaying)
            case "battle?":
                if DungeonBattleAsked(pic)
                    return true
            case "secret?":
                if DungeonAnswer(pic, dungeonRun.asked = "secret", "Open Secret Room?")
                    SecretRoomCurse()
            case "sure?":    DungeonSure(pic)
            case "ok":       ClickWait(PT_DUNGEON_OK[1], PT_DUNGEON_OK[2], 600)
            case "shop":     DungeonShop(pic)
            case "shrine":   DungeonShrine(pic)
            case "treasure": DungeonPickTreasure(pic)
            case "chests":   DungeonChests(pic)
            case "cleared":
                DungeonShot("FloorCleared", "dungeon", "🗺️ Dungeon - floor cleared", "Floor " dungeonRun.floor " cleared")
                if dungeonRun.playing                          ; its boss was won
                    DungeonAfterMatch(true)
                AddToLog("Dungeon: floor " dungeonRun.floor " cleared, next floor")
                dungeonRun.losses := 0
                ClickWait(PT_DUNGEON_ENTER[1], PT_DUNGEON_ENTER[2], 1500)
            case "won":                                        ; every chest is opened: this run is only good for the Depths
                AddToLog("Dungeon: last boss beaten, the run is over")
                dungeonRun.playing := 0, dungeonRun.losses := 0, dungeonRun.asked := "end"
                ClickWait(PT_DUNGEON_ENTER[1], PT_DUNGEON_ENTER[2], 700)
            case "runs":                                       ; "Choose a Run" for the Depths: always the old one (user 01/01/2027)
                dungeonRun.asked := "keep"
                ClickWait(PT_KEEP_OLD[1], PT_KEEP_OLD[2], 700)
            case "over":                                       ; the menu, in a match: no "Enter Dungeon" there
                if replaying
                    LeaveDungeonToLobby()
                ClickPoint(PT_DUNGEON_CLOSE)
                done := true
            default:
                since := since || A_TickCount
                if (Seen(DiedText, R_DIED_TEXT)) {
                    AddToLog("You died")
                    if replaying
                        LeaveDungeonToLobby()
                    ClickWait(PT_DIED_CONTINUE[1], PT_DIED_CONTINUE[2], 1000)
                } else if Seen(ClickToContinueText) {
                    ClickWait(PT_DUNGEON_NEUTRAL[1], PT_DUNGEON_NEUTRAL[2], 300)
                    since := A_TickCount
                } else if (replaying && A_TickCount - since > 2000 && Seen(OpenDungeonText, R_OPEN_DUNGEON)) {
                    done := true                               ; the window is not open (a click that was lost): opened again
                } else if (A_TickCount - since > DUNGEON_UNKNOWN_WAIT) {
                    path := DungeonShot("Unknown", "dungeon", "❓ Dungeon - unknown screen", "Screen not known", true)
                    AddToLog("Dungeon: this screen is not known" (path != "" ? " (capture: " path ")" : "") ", the window is opened again")
                    ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)
                    done := true
                } else {
                    if !replaying
                        CloseLobbyPopups()
                    Sleep(200)
                }
        }
        if dungeonRun.begun                                    ; the loading screen is there: no time to lose, the name of the map is on it
            return true
        if done
            return false
        Sleep(100)
    }
    return false
}

DungeonStarted() {
    trip := dungeonRun, trip.begun := true
    trip.playing := trip.next, trip.next := 0, trip.result := "", trip.empty := trip.turns := trip.looked := 0, trip.asked := "", trip.clicks := Map()
    return true
}

; "Start Battle?" (Battle, Review Units)
DungeonBattleAsked(pic) {
    y := pic.Pair().y
    if (dungeonRun.asked != "battle" && dungeonRun.asked != "boss") {
        ClickWait(BATTLE_CLOSE[1], BATTLE_CLOSE[2] - y, 500)
        return false
    }
    ClickPoint([ASKED_YES_X, y])
    return DungeonWaitBattle()
}

; After "Battle": the window closes, and the game takes a few seconds before its loading screen, which is short (user 01/01/2027: "tu
; loupes le load"). Nothing else is done meanwhile: opened again then, the window stayed over the match. false = it did not start, or a
; question to answer. map: the click came from the panel of the room (still there after 3 s: it was lost)
DungeonWaitBattle(map := false) {
    since := A_TickCount
    loop {
        if (IsLoadingScreen() || IsVoteStartVisible())
            return DungeonStarted()
        screen := DungeonPicture().Screen(), passed := A_TickCount - since
        if (map && screen != "" && (screen != "map" || passed > 3000) || !map && screen != "" && passed > 4000)
            return false
        if (passed > DUNGEON_START_WAIT)
            break
        Sleep(50)
    }
    AddToLog("Dungeon: the battle did not start")
    return false
}
; The map of the room that starts, said by its panel: known without the loading screen. "" = not known
DungeonRoomMap() => PlaysDungeon() && dungeonRun.playing ? MapInText(dungeonRun.playing.map) : ""
; Its window left open hides the match: the slots, the elements, the minimap
DungeonWindowAway() {
    if !PlaysDungeon()
        return
    loop 3 {
        if (DungeonPicture().Screen() = "")
            return
        AddToLog("Dungeon: its window was still open over the match, closed")
        ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 600)
    }
}

; A question with a green and a red button. Never confirmed when it is not the one expected: "Leave Shop" and
; "End Dungeon" (the whole run) are at the same place
DungeonSure(pic) {
    question := pic.Question(), asked := dungeonRun.asked
    if (question != asked && AlreadyInArray(["shop", "boss", "shrine", "end", "enter shop", "keep"], asked))      ; the window was still opening
        WaitUntil(() => (pic := DungeonPicture()).Pair() && (question := pic.Question()) = asked, 1500, 120)
    if !pic.Pair()                                             ; gone meanwhile
        return
    ok := asked != "" && (question = asked || (question = "" && AlreadyInArray(["enter", "treasure", "accept"], asked)))
    if !DungeonAnswer(pic, ok, question = "" ? "a question not known" : question)
        return
    if (asked = "end") {
        AddToLog("Dungeon: run ended")
        global dungeonRun := NewDungeonRun()
    } else if (asked = "keep") {
        AddToLog("Dungeon: 'Choose a Run', the old run is kept for the Depths")
        dungeonRun.asked := ""
    } else if (asked = "boss")                                 ; then the loading screen, or "Start Battle?"
        WaitUntil(() => IsLoadingScreen() || IsVoteStartVisible() || DungeonPicture().Screen() = "battle?", DUNGEON_START_WAIT, 150)
}

DungeonAnswer(pic, yes, what) {
    if !yes {
        path := DungeonShot("NotAsked", "dungeon", "", "Cancelled", true)
        AddToLog("Dungeon: '" what "' was not asked for, cancelled" (path != "" ? " (capture: " path ")" : ""))
    }
    question := pic.Question(), y := pic.Pair().y, closed := false
    if (yes && what = "boss")
        AddToLog("Dungeon: 'Enter Boss Room?', Enter clicked")
    loop 3 {                                                   ; clicked again when the same question is still there
        gone := 0
        ClickWait(yes ? ASKED_YES_X : ASKED_NO_X, y, 400)
        if WaitUntil(() => (gone := (pic := DungeonPicture()).Pair() && pic.Question() = question ? 0 : gone + 1) >= 2, 2500, 120) {
            closed := true
            break
        }
    }
    if !closed {
        path := DungeonShot("NotClosed", "dungeon", "", "Clicked 3 times", true)
        AddToLog("Dungeon: the question is still there after 3 clicks" (path != "" ? " (capture: " path ")" : ""))
    }
    Sleep(200)
    return yes
}

; ==============================================================================
; The map
; ==============================================================================
; The whole floor: "Center", which zooms in on the room in the middle of the floor (64 pixels wide, as when the map opens), then "-"
; to the end (x0.85 each, 5 of them; more clicks do nothing and some get lost). User 01/01/2027: "-" keeps the floor in the middle, the wheel zooms
; around the mouse. The wheel: only when the rooms are still not the smallest after two times (30 pixels wide). 0 = not seen
DungeonFloor() {
    before := same := 0, DungeonPopupAway()
    loop 5 {
        tries := A_Index
        ClickPoint(PT_MAP_CENTER)
        Sleep(350)
        loop 3 {
            if (A_Index = 3) {
                WheelAt(PT_MAP_MIDDLE, "Down", 9, 60)
                HoverPoint(PT_MAP_MINUS*)                      ; (off the rooms)
            } else
                loop 8
                    BetterClick(PT_MAP_MINUS[1], PT_MAP_MINUS[2], , , 50)
            Sleep(150)
            plan := DungeonStillFloor(&pic, tries > 1)
            if !pic                                            ; another screen
                return 0
            if (plan && plan.s <= MAP_SMALLEST + 1.5)
                break
        }
        if (!plan || plan.s > MAP_SMALLEST + 1.5 && A_Index <= 3)
            continue
        plan.pic := pic, same := before && SameFloorView(plan, before) ? same + 1 : 0
        if (DungeonCentred(plan) || same >= 1)                 ; (not in the middle: the click was lost. The same again: it is right)
            return plan
        before := plan
    }
    return before
}
; "Don't Miss Out!" comes up over the panel of the room too, and the profile of a player who was clicked stays under it: closed with their red X
DungeonPopupAway() {
    if CoveredProfileSeen(&y) {
        ClickPoint([PROFILE_X_LOOK[1], y])
        gone := WaitUntil(() => !CoveredProfileSeen(), 1000)
        AddToLog("Dungeon: another player's profile under the window, " (gone ? "closed" : "still open"))
        Sleep(200)
        return true
    }
    if !WeeklyPopUpSeen()
        return false
    AddToLog("'Don't Miss Out!' window closed")
    ClickWait(PT_WEEKLY_CLOSE[1], PT_WEEKLY_CLOSE[2], 400)
    return true
}
; The floor once it does not move any more, 0 = not read. pic: 0 = the map is not there. wide: wherever "Center" put it (slower)
DungeonStillFloor(&pic, wide := false) {
    last := blank := 0
    loop wide ? 4 : 10 {
        pic := DungeonPicture()
        if ((screen := pic.Screen()) != "map") {
            if (screen != "" || ++blank > 4)
                return pic := 0
            Sleep(100)
            continue
        }
        plan := pic.Floor(wide)
        if (plan && last && SameFloorView(plan, last))
            return plan
        last := plan
        Sleep(80)
    }
    return 0
}
SameFloorView(a, b) => a.s = b.s && Abs(a.x0 - b.x0) <= 0.6 && Abs(a.y0 - b.y0) <= 0.6 && a.n = b.n

; The middle of the rooms is near the one of the map: half a room away at most, and the rooms not drawn yet (secret ones). The left end of a
; wide floor can be under the treasures
DungeonCentred(plan) {
    left := top := 9999, right := bottom := 0
    for at, cell in plan.rooms {
        x := plan.x0 + cell.i * plan.s, y := plan.y0 + cell.j * plan.s * MAP_RATIO
        left := Min(left, x), right := Max(right, x), top := Min(top, y), bottom := Max(bottom, y)
    }
    return Abs((top + bottom) / 2 - MAP_CENTER[2]) <= plan.s * MAP_RATIO + 3 && (Abs((left + right) / 2 - MAP_CENTER[1]) <= plan.s / 2 + 3 || 2 * MAP_CENTER[1] - right < Min(left, 206))
}

; Where a room is now, and if it can be clicked there: not under the bag, the treasures and the curses (on the left), not under
; "-", "+" and "Center"
DungeonRoomAt(plan, cell, &x, &y) {
    x := plan.x0 + cell.i * plan.s, y := plan.y0 + cell.j * plan.s * MAP_RATIO
    return x >= 206 && x <= 476 && y >= 190 && y <= 402 && !(x > 396 && y > 384)
}

; "Center" again: where the rooms of that floor are now. Another room may have the white frame, their numbers start from it
DungeonRecenter(plan) {
    if (!(now := DungeonFloor()) || !DungeonShift(now.rooms, dungeonRun.map, &di, &dj))
        return false
    plan.s := now.s, plan.x0 := now.x0 + (plan.di - di) * now.s, plan.y0 := now.y0 + (plan.dj - dj) * now.s * MAP_RATIO
    return true
}

; Clicks a room and waits for its white frame (the map then slides to put it at MAP_PICKED) and for its panel. The picture
; with it, 0 = not selected. The room clicked before still has its frame there for a moment: the rooms around tell them apart
DungeonPickRoom(plan, cell, again := true) {
    if !DungeonRoomAt(plan, cell, &x, &y) {
        ; out of sight: the room in sight nearest to it goes to the middle first, "Center" (slow) only when this is not enough
        if !(again && DungeonPickNear(plan, x, y) && DungeonRoomAt(plan, cell, &x, &y)) {
            if !DungeonRecenter(plan)
                return 0
            if (!DungeonRoomAt(plan, cell, &x, &y) && !(again && DungeonPickNear(plan, x, y) && DungeonRoomAt(plan, cell, &x, &y)))
                return 0
        }
    }
    before := DungeonPicture().PanelMark(), last := 0, since := 0
    ClickPoint([Round(x), Round(y)])
    loop 24 {
        Sleep(60)
        pic := DungeonPicture()
        if !since {
            if !(near := pic.PickedIs(plan, cell, MAP_PICKED[1], MAP_PICKED[2])) && (A_Index < 8 || !(near := pic.PickedIs(plan, cell, x, y)))
                continue
            plan.x0 := near.x0 - cell.i * plan.s, plan.y0 := near.y0 - cell.j * plan.s * MAP_RATIO
            since := A_TickCount
        }
        mark := pic.PanelMark()                                ; its panel: not the one of before, and it does not change any more
        if (mark = last && (mark != before || A_TickCount - since > 400))
            return pic
        last := mark
    }
    return since ? pic : 0
}

DungeonPickNear(plan, x, y) {
    next := 0
    for at, other in plan.rooms
        if (DungeonRoomAt(plan, other, &ox, &oy) && (!next || (ox - x) ** 2 + (oy - y) ** 2 < far))
            next := other, far := (ox - x) ** 2 + (oy - y) ** 2
    return next && DungeonPickRoom(plan, next, false)
}
; Takes out of the list the room nearest to the middle of what is in sight: the map slides less, and the next ones stay in sight
DungeonNearest(plan, list) {
    best := 0
    for at, cell in list {
        x := plan.x0 + cell.i * plan.s - MAP_PICKED[1], y := plan.y0 + cell.j * plan.s * MAP_RATIO - MAP_PICKED[2]
        if (!best || x * x + y * y < far)
            best := at, far := x * x + y * y
    }
    return list.RemoveAt(best)
}

; What the panel of a room says, and what it means for the units: { name, map, level, keys, boosts, boosted, banned, locks,
; button, y, curse, kind }. 0 = not read
DungeonLook(plan, cell) {
    if !(pic := DungeonPickRoom(plan, cell))
        return 0
    room := pic.Panel()
    if (room.name = "") {
        if !DungeonPopupAway()
            Sleep(200)
        room := (pic := DungeonPicture()).Panel()
    }
    room.kind := cell.kind, room.boosted := 0, room.banned := 0, room.curse := "", room.nobody := false, bar := pic.Units(), locked := able := mine := 0
    for slot, unit in bar {
        locked += unit.locked
        if (TeamWanted() || !AppConfig.Units[slot]["Enabled"] || AppConfig.Units[slot]["Option"] = "Farm")       ; farms: never banned, no damage
            continue
        room.banned += unit.banned, able += !unit.banned && !unit.locked, mine++
        room.boosted += !unit.banned && AlreadyInArray(room.boosts, unit.element)
    }
    if TeamWanted() {                                          ; the units that the macro would take there
        team := TeamChoice(NewRules(room.boosts, room.bans, locked ? 3 : 6))
        room.nobody := !TeamHas(team, "DPS") && TeamHas(TeamChoice(NewRules([], [], locked ? 3 : 6)), "DPS")      ; (no DPS anywhere: not this room)
        for one in team
            room.boosted += one && one.kind = "DPS" && one.boosted
    } else
        room.nobody := mine && !able                           ; not one of the 6 slots can play there
    room.prizes := PrizesOf(room, pic, cell.key)
    if (room.name = "Cursed Room" && (room.button = "battle" || room.keys)) {
        DungeonPopupAway()
        HoverPoint(PT_CURSE_ICON[1], PT_CURSE_ICON[2])
        if WaitUntil(() => (room.curse := ReadCurseTip()) != "", 1500, 100)
            room.curseText := room.curse
        else {
            room.curseText := (text := CurseTipText()) = "" ? "not read" : text
            if (tip := DungeonPicture().TipText())
                KeepIcon("Curse", tip, text)
        }
        HoverPoint(PT_CURSE_ICON[1], 188)                      ; off the icon: what it shows hides a part of the panel
    }
    if (room.name = "") {
        path := DungeonShot("RoomUnknown", "dungeon", "", "Name of this room not read", true)
        AddToLog("Dungeon: name of a room not read (" cell.kind ")" (path != "" ? " (capture: " path ")" : ""))
    }
    return room
}

; The treasures of a room that needs a key, or of a path of a crossroads: [{ name, rarity, known }], [] = not known. Asked once for each room
PrizesOf(room, pic, key) {
    trip := dungeonRun
    if (!PRIZE_USUAL.Has(room.name) || !(room.keys || room.locks || room.shut) || room.name = "Vault" && room.keys || trip.curses.Has("Blindness") || trip.noPrize >= 3)
        return []
    if trip.prizes.Has(key)
        return trip.prizes[key]
    spots := pic.PrizeSpots(), out := [], before := ""
    if (room.name = "Vault" && spots.Length > 1)               ; its chest
        spots.Pop()
    for x in spots {
        item := 0, said := "", since := A_TickCount
        HoverPoint(x, PT_CURSE_ICON[2] - 6)
        while (!item && A_TickCount - since < 700) {
            Sleep(60)
            if (!(now := DungeonPicture().TipPrize()) || now.name = "")
                continue
            ; (the box of the icon before can still be there; a name that is not one of the list: read twice)
            if ((now.name != before || A_TickCount - since > 350) && (now.known || now.name = said))
                item := now
            said := now.name
        }
        if !item
            continue
        before := item.name, out.Push(item)
        if !item.known
            KeepIcon("Item", DungeonPicture().TipText())
    }
    if spots.Length {
        trip.noPrize := out.Length ? 0 : trip.noPrize + 1      ; (three rooms without an answer: not asked any more in this run)
        HoverPoint(PT_CURSE_ICON[1], 188)                      ; off the icon: its box hides a part of the panel
        Sleep(100)
    }
    if out.Length
        trip.prizes[key] := out
    return out
}
; What these treasures make of the worth of their room: 1 = the usual one
PrizePart(room) {
    if !(room.HasOwnProp("prizes") && room.prizes.Length)
        return 1
    best := 0
    for item in room.prizes
        best := Max(best, TreasureWorth(item))
    part := Min(Max(best / PRIZE_USUAL[room.name], PRIZE_LEAST), PRIZE_MOST)
    return room.name = "Vault" ? (1 + part) / 2 : part         ; (and its chest)
}

; The name of the curse under the mouse, on the right of it or on its left
global CURSE_TIPS := [[620, 288, 795, 360], [400, 288, 556, 360]]
ReadCurseTip() {
    pic := DungeonPicture()
    for area in CURSE_TIPS
        if ((name := pic.Curse(area*)) != "")
            return name
    return ""
}
; The same for the log, when it is not one of DUNGEON_CURSES
CurseTipText() {
    pic := DungeonPicture(), out := ""
    for area in CURSE_TIPS
        if (StrLen(text := pic.RedText(area*)) > StrLen(out))
            out := text
    return out
}

PrizeNames(room) {
    names := []
    for item in room.prizes
        names.Push(item.name)
    return JoinList(names, " or ")
}

; "Rare Chest Room, Fiend City x2.6 (2 units boosted, 1 banned)"
RoomText(room) {
    more := []
    if (room.name = "Cursed Room")
        more.Push("curse: " (room.curse != "" ? room.curse : room.HasOwnProp("curseText") ? room.curseText : "?"))
    if (room.HasOwnProp("prizes") && room.prizes.Length)
        more.Push(PrizeNames(room))
    if room.boosts.Length
        more.Push(JoinList(room.boosts, "/") " boosted: " room.boosted " of the units")
    if room.banned
        more.Push(room.banned " banned")
    if (room.nobody && room.level)
        more.Push("no DPS of yours for it")
    if room.keys
        more.Push(room.keys (room.keys = 1 ? " key" : " keys"))
    if (room.locks || room.shut)
        more.Push(room.locks ? "a path of the crossroads" : "path closed")
    return (room.name = "" ? "?" : room.name) (room.map = "" ? "" : ", " room.map) (room.level ? " x" room.level : "")
        . (more.Length ? " (" JoinList(more) ")" : "")
}

; The shift that puts the most of these rooms on the ones of a map ("column,row" -> look): how many, 0 = it is not the same floor
; (that share of them at least. Nearly all of them are still hidden when a floor starts)
DungeonShift(rooms, known, &di, &dj, share := 0.75) {
    best := di := dj := found := 0
    loop 25 {
        i := A_Index - 13
        loop 25 {
            j := A_Index - 13, score := count := 0
            for at, cell in rooms {
                if ((old := known.Get((cell.i + i) "," (cell.j + j), "none")) = "none")
                    continue
                look := CellFamily(cell.kind), worth := old != "" && old = look ? 2 : old = "" || look = "" ? 1 : 0
                score += worth, count += worth > 0
            }
            if (score > best)
                best := score, found := count, di := i, dj := j
        }
    }
    return found && found >= share * Min(known.Count, rooms.Count) ? found : 0
}
CellFamily(kind) => kind = "hidden" || kind = "new" ? "" : kind = "lit" || kind = "dim" ? "plain" : RegExReplace(kind, "dim$")

; The same names as the last time for the rooms of this look (cell.key): their numbers start from the room selected, and the
; middle of the floor moves when rooms are found. false = another floor, nothing kept
DungeonSameRooms(plan, trip) {
    if !(same := DungeonShift(plan.rooms, trip.map, &di, &dj))
        trip.map := Map(), trip.rooms := Map(), trip.names := Map(), trip.lost := Map(), trip.left := Map(), trip.clicks := Map(), trip.cross := Map(), trip.under := [], trip.leftSeen := false, di := dj := 0
    plan.di := di, plan.dj := dj
    for at, cell in plan.rooms
        cell.key := (cell.i + di) "," (cell.j + dj), trip.map[cell.key] := CellFamily(cell.kind)
    return same
}

; Rooms under the bag, the treasures and the curses, at the left end of a wide floor: the first room in sight goes to the middle,
; the ones that come up on its left are added. Then a second one, lower or higher, when rows of the floor are out of sight there.
; false = not looked at (clicks lost)
DungeonLookLeft(plan, trip) {
    row := plan.s * MAP_RATIO, top := 99, low := -99, middle := 2 * (MAP_CENTER[2] - plan.y0) / row      ; (the floor is centred: as many rows over it as under)
    for at, cell in plan.rooms
        top := Min(top, cell.j), low := Max(low, cell.j)
    top := Min(top, Round(middle - low)), low := Max(low, Round(middle - top)), want := (top + low) / 2
    loop 2 {
        first := 0
        for at, cell in plan.rooms
            if (DungeonRoomAt(plan, cell, &x, &y) && (!first || Round(x) < least || Round(x) = least && Abs(cell.j - want) < away))
                first := cell, least := Round(x), away := Abs(cell.j - want)
        if (!first || A_Index = 1 && least - plan.s >= 206)
            return true
        if !((DungeonPickRoom(plan, first) || DungeonPickRoom(plan, first)) && DungeonAddRooms(plan, trip))
            return false
        over := first.j - Floor((MAP_PICKED[2] - 195) / row), under := first.j + Floor((398 - MAP_PICKED[2]) / row)
        if (over <= top && under >= low)
            return true
        want := under < low ? low : top
    }
    return true
}
; A new room is at most 3 places away from the one just played or opened: can one be out of sight on the left?
DungeonNearLeft(plan, key) => key = "" || plan.x0 + (StrSplit(key, ",")[1] - plan.di - 3) * plan.s < 206
; The rooms found under the treasures before: still there
DungeonKnownLeft(plan, trip) {
    for cell in trip.under {
        part := StrSplit(cell.key, ","), i := part[1] - plan.di, j := part[2] - plan.dj
        if !plan.rooms.Has(i "," j)
            again := cell.Clone(), again.i := i, again.j := j, plan.rooms[i "," j] := again
    }
}
; The rooms in sight that the plan does not have. false = not read
DungeonAddRooms(plan, trip) {
    last := 0
    loop 12 {
        now := DungeonPicture().Floor()
        if (now && last && SameFloorView(now, last))
            break
        last := now
        Sleep(80)
    }
    if (!now || !DungeonShift(now.rooms, trip.map, &di, &dj, 0.4))            ; (part of the floor is out of sight there)
        return false
    for at, cell in now.rooms {
        cell.key := (cell.i + di) "," (cell.j + dj), cell.i += di - plan.di, cell.j += dj - plan.dj
        if plan.rooms.Has(cell.i "," cell.j)
            continue
        trip.map[cell.key] := CellFamily(cell.kind), plan.rooms[cell.i "," cell.j] := cell, trip.under.Push(cell.Clone())
        AddToLog("Dungeon: a room under the treasures found (" cell.kind ")")
    }
    return true
}

; The curses of the run by the icons of the bag, on the left of the map, and the Great Tomb Ring: all there, also those taken by hand, before the
; macro was started, or won in a Secret Room. An icon that is not known: its name under the mouse, asked once
ReadBag() {
    trip := dungeonRun, pic := DungeonPicture(), count := pic.Screen() = "map" ? pic.Status().curses : 0
    if (!trip.owned.Has(BAG_RING[1]) && pic.BagHas(BAG_RING))
        trip.owned[BAG_RING[1]] := true
    if (pic.Screen() = "map")
        ReadItems(pic)
    if (count < 1)
        return
    names := []
    for icon in pic.BagCurses(count) {
        name := icon.name
        if (name = "") {
            for other in trip.odd
                if (LooksAlike(icon.look, other.look) >= BAG_SAME)
                    name := other.name
            if (name = "")                                     ; kept with its look, in a run before
                for other in IconsKnown().curses
                    if (LooksAlike(icon.look, other[2]) >= BAG_SAME)
                        name := other[1]
            if (name = "" && trip.odd.Length < 6)              ; (more than 6 curses: their places were never seen, no more questions than that)
                name := AskCurse(icon), trip.odd.Push({ name: name, look: icon.look })
            name := name = "" ? "?" : name
        }
        names.Push(name)
        if AlreadyInArray(DUNGEON_CURSES, name)
            trip.curses[name] := true
    }
    if ((line := JoinList(names)) != trip.bag)
        AddToLog("Dungeon: curses in the bag: " (trip.bag := line))
}
AskCurse(icon) {
    said := "", before := ""
    HoverPoint(icon.x, icon.y)
    WaitUntil(() => (before := said, AlreadyInArray(DUNGEON_CURSES, said := DungeonPicture().TipCurse()) || said != "" && said = before), 1200, 80)
    known := AlreadyInArray(DUNGEON_CURSES, said)
    if known
        AddToLog("Dungeon: curse icon not known, under the mouse: " said)
    KeepIcon("Curse", DungeonPicture().TipText(), said, icon.look, known)
    HoverPoint(PT_CURSE_ICON[1], 188)                          ; off the icon: its box hides a part of the map
    Sleep(150)
    return said = "" ? "?" : said
}

; The Operating Room (a treasure): the first locked room opened on each floor is free. The locked rooms are read again once it is owned, and after
; each padlock: their panel says what they cost now
global FREE_LOCK := "Operating Room"
LockedAgain() {
    old := []
    for key, room in dungeonRun.rooms
        if (room.keys || FreeLock(room, 0))
            old.Push(key)
    for key in old
        dungeonRun.rooms.Delete(key)
}
; "Unlock" can be pressed without giving keys: the panel asks for none, or for more than there are, or no padlock was opened on this floor yet
FreeLock(room, keys) {
    if (!dungeonRun.owned.Has(FREE_LOCK) || room.button != "green" || IsDungeonBoss(room.name)
        || AlreadyInArray(["Shop", "Secret Room", "Crossroads", "Shrine", "Star Room", "Forge", "Start", "Empty Room", "Unknown Room"], room.name))
        return false
    return !room.keys || room.keys > Max(keys, 0) || (!room.shut && dungeonRun.lockOpened != dungeonRun.floor)
}

; What the macro does not know of the bag and of the Cursed Rooms (user 01/01/2027): the mouse goes over the icon, the picture is kept under its name
; and sent, its name and its effect are written in Debug\dungeon\Curses and items.txt. Once for each of them: ITEMS_FILE, "kind`tname`ticon"
global ITEMS_FILE    := A_ScriptDir "\Lib\Settings\dungeon_items.txt"
global ITEMS_TEXT    := DEBUG_DIR "\dungeon\Curses and items.txt"
global ITEMS_AT_ONCE := 3                                      ; icons looked at each time the map is read: the others the next time
IconsKnown() {
    static known := 0
    if !known {
        known := { names: Map(), items: BAG_ITEMS.Clone(), curses: [] }
        try
            for line in StrSplit(FileRead(ITEMS_FILE, "UTF-8"), "`n", "`r")
                if ((part := StrSplit(line, "`t")).Length = 3) {
                    if (part[1] = "Item" && (said := TreasureSaid(part[2])) != "")        ; (kept with a part of its second line)
                        part[2] := said
                    known.names[part[1] " " part[2]] := known.names.Get(part[1] " " part[2], 0) + 1
                    if (StrLen(part[3]) = 49)
                        known.%part[1] = "Item" ? "items" : "curses"%.Push([part[2], part[3]])
                }
    }
    return known
}
; The treasures of the bag: all there, also after a restart of the macro
ReadItems(pic) {
    trip := dungeonRun, asked := 0
    for icon in pic.BagItems(IconsKnown().items) {
        name := icon.name
        if (name = "") {
            if (asked >= ITEMS_AT_ONCE || trip.asks >= 15)
                continue
            asked++, trip.asks++, tip := last := 0
            HoverPoint(icon.x, icon.y)
            WaitUntil(() => (last := tip, tip := DungeonPicture().TipText(TREASURE_ORDER), tip && last && tip.title != "" && tip.title = last.title), 1200, 80)
            name := KeepIcon("Item", tip, "", icon.look)
        }
        if AlreadyInArray(TREASURE_ORDER, name)
            trip.owned[name] := true
    }
    if asked {
        HoverPoint(PT_CURSE_ICON[1], 188)                      ; off the icons: the box hides a part of the map
        Sleep(150)
    }
}
; The box under the mouse: its picture, its name and its effect, unless they are kept already. Its name, "" = not read
KeepIcon(kind, tip, said := "", look := 0, sure := false) {
    title := tip ? RegExReplace(tip.title, "\s+(?:S[A-Z]{3,5} )?[A-Z]{4,6}$") : ""      ; ("SUPER CURSE", under the name)
    name := sure ? said : tip && tip.name != "" ? tip.name : title != "" ? title : said
    if (kind = "Curse")
        name := RegExReplace(name, "i)^cur\w* of (?:the )?")
    name := Trim(RegExReplace(name, "[^\w' -]"))
    if (StrLen(name) < 3) {
        AddToLog("Dungeon: " StrLower(kind) " of the bag, nothing read under the mouse")
        return ""
    }
    known := IconsKnown(), id := kind " " name, times := known.names.Get(id, 0), line := ""
    if look
        for part in look
            line .= Format("{:x}", Min(15, Round(part / 272)))
    if (times < 3) {                                           ; (an icon that shines: a few looks of it at most)
        known.names[id] := times + 1
        if (line != "")
            known.%kind = "Item" ? "items" : "curses"%.Push([name, line])
        try FileAppend(kind "`t" name "`t" line "`n", ITEMS_FILE, "UTF-8")
    }
    if times
        return name
    effect := tip && tip.text != "" ? tip.text : "effect not read"
    path := SaveDebugCapture(kind "_" RegExReplace(name, "\W+", "_"), "dungeon", true, name ": " effect)
    AddToLog("Dungeon: new " StrLower(kind) ": " name ": " effect (path != "" ? " (capture: " path ")" : ""))
    try DirCreate(DEBUG_DIR "\dungeon"), FileAppend(kind ": " name ": " effect "`n", ITEMS_TEXT, "UTF-8")
    if (path != "" && DiscordSetUp(DiscordPrefs()))
        SendDungeonPicture("📖 Dungeon - new " StrLower(kind) ": " name, path)
    return name
}

; Reads the floor and takes the best room. true = nothing more to do here (something else was started)
DungeonMap(replaying) {
    trip := dungeonRun
    if !(plan := DungeonFloor()) {                             ; (or the window of the button clicked before: it was late)
        if (DungeonPicture().Screen() = "map") {
            path := DungeonShot("MapNotRead", "dungeon", "", "The rooms are not seen", true)
            AddToLog("Dungeon: the rooms of the map are not seen" (path != "" ? " (capture: " path ")" : ""))
            ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)
            return true
        }
        return false
    }
    trip.asked := "", now := plan.pic.Status()
    if !now.floor {                                            ; "DEPTHS": a run without rewards, entered by hand
        path := DungeonShot("NotAFloor", "dungeon", "", "Not a floor of the dungeon", true)
        AddToLog("Dungeon: not a floor of the dungeon, back to the menu" (path != "" ? " (capture: " path ")" : ""))
        ClickWait(PT_DUNGEON_MENU[1], PT_DUNGEON_MENU[2], 1000)
        return ++trip.empty > DUNGEON_GIVE_UP
    }
    if (++trip.turns > DUNGEON_TURNS) {
        DungeonGiveUp("The map of the dungeon was read " DUNGEON_TURNS " times without a battle", replaying)
        return true
    }
    if (now.floor != trip.floor) {
        if (trip.playing && trip.floor)                        ; (its boss was won, "cleared" was not seen)
            DungeonAfterMatch(true)
        trip.floor := now.floor, trip.map := Map(), trip.prizes := Map(), trip.playing := 0, trip.usual := trip.looked := trip.blind := 0, trip.secondTry := trip.leftSeen := false, trip.under := []
    }
    if (trip.owned.Has(FREE_LOCK) && !trip.freeLock)
        trip.freeLock := true, LockedAgain()
    rooms := [], missed := 0, played := DungeonSameRooms(plan, trip) ? trip.playing : 0
    if (trip.again || plan.rooms.Count != trip.looked) {       ; (looked := 0 when a room was played or opened: another one may be there now)
        places := plan.rooms.Count
        if (trip.leftSeen && !trip.again && !DungeonNearLeft(plan, trip.near))
            DungeonKnownLeft(plan, trip), trip.looked := places
        else {
            trip.under := [], missed += !(trip.leftSeen := DungeonLookLeft(plan, trip))
            trip.looked := missed || plan.rooms.Count > places ? 0 : places
        }
    }
    for at, cell in plan.rooms {
        if (played && played.key = cell.key)
            DungeonAfterMatch(cell.what = "cleared")
        if (cell.what = "cleared" && trip.rooms.Has(cell.key))
            trip.rooms.Delete(cell.key)
        if (cell.what = "icon")
            rooms.Push(cell)
    }
    if trip.playing                                            ; not on this map any more
        DungeonAfterMatch(trip.result = "win")
    if (AppConfig.StopAt2HP && trip.losses >= DUNGEON_STOP_LOSSES) {
        SendAlert(trip.losses " dungeon matches lost in a row: switching to " AppConfig.StopAt2HPMap ".", true)
        SetModeOverride(AppConfig.StopAt2HPMap)
        trip.losses := 0
        if replaying
            LeaveDungeonToLobby()
        ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)
        return true
    }
    ReadBag()
    ; the rooms not known yet, or that changed (a path opened, a key found...). A dark one has no button: out of reach
    fresh := [], toRead := rooms.Clone()
    while toRead.Length {
        cell := DungeonNearest(plan, toRead), old := trip.rooms.Get(cell.key, 0)
        if (old && old.kind = cell.kind && (old.button != "" || cell.kind ~= "dim$"))
            continue
        if !(room := DungeonLook(plan, cell) || DungeonLook(plan, cell)) {            ; twice: a click can be lost
            missed++
            continue
        }
        if (room.name != "")
            trip.names[cell.key] := room.name
        else
            room.name := trip.names.Get(cell.key, "")          ; read before
        if (!old || RoomText(old) != RoomText(room))
            fresh.Push(RoomText(room))
        trip.rooms[cell.key] := room
        if AlreadyInArray(["Battle Room", "Coin Room", "Key Room", "Treasure Room"], room.name)
            trip.usual := Max(trip.usual, room.level)
    }
    line := "Dungeon floor " now.floor ": " now.keys " key" (now.keys = 1 ? "" : "s") ", " now.coins " coins, " now.curses " curse" (now.curses = 1 ? "" : "s")
        . ", luck x" (now.luck = "" ? "?" : now.luck) ", chests " now.chests " + " now.rare " rare"
    if (line != trip.line)
        AddToLog(trip.line := line)
    for text in fresh
        AddToLog("  room: " text)
    choice := DungeonChoose(plan, rooms, now, &why)
    ends := !choice || choice.HasOwnProp("no") || IsDungeonBoss(choice.room.name)
    if (ends && !trip.again) {                                 ; the rooms badly read are read once more first, and the ones that did not open are
        doubt := []                                            ; tried again once. Not the others (user 01/01/2027: "elle peut le faire qu'une fois")
        for key, room in trip.rooms
            if (room.name = "" || room.name = "Cursed Room" && room.button != "" && room.curse = "" || trip.left.Has(key) && !trip.secondTry)
                doubt.Push(key)
        if (trip.left.Count && !trip.secondTry)
            trip.left := Map(), trip.secondTry := true, trip.again := true
        for key in doubt
            trip.rooms.Delete(key), trip.again := true
        if trip.again
            return false
    }
    if (missed && (ends || choice.room.name = "Shop" || DungeonRank(choice.room) >= RANK_CURSE) && ++trip.blind <= DUNGEON_BLIND) { ; (a key may be there)
        AddToLog("Dungeon: part of the floor not read, looked at again first")
        return false
    }
    trip.again := false
    if !choice {
        path := DungeonShot("NoRoom", "dungeon", "", line "`nNo room to play", true)
        AddToLog("Dungeon: no room to play" (path != "" ? " (capture: " path ")" : ""))
        trip.left := Map()                                     ; (another try later)
        DungeonGiveUp("No room to play in the dungeon", replaying)
        return true
    }
    if (trip.lost.Get(choice.key, 0) >= DUNGEON_BOSS_TRIES) {
        trip.lost.Delete(choice.key)
        DungeonGiveUp(choice.room.name " of the dungeon lost " DUNGEON_BOSS_TRIES " times", replaying)
        return true
    }
    choice.text := "-> " RoomText(choice.room) (why = "" ? "" : ": " why)
    if IsDungeonBoss(choice.room.name)                         ; what is left behind, and why
        for text in trip.passed
            AddToLog("  not played: " text)
    AddToLog(choice.text)
    DungeonPlay(plan, choice, line "`n" (fresh.Length ? JoinList(fresh, "`n") "`n" : "") choice.text)
    return false
}

; "win" or "loss", at the end screen (Match.ahk)
DungeonMatchResult(result) {
    if PlaysDungeon()
        dungeonRun.result := result
}

; The room played last: its cell has a green tick now, or not. Not lost when the end screen was not seen (disconnected, stopped)
DungeonAfterMatch(won) {
    trip := dungeonRun, played := trip.playing, trip.playing := 0
    if won {
        if (played.curse != "")
            trip.curses[played.curse] := true
        if (played.HasOwnProp("onPath") && played.onPath)
            DungeonPathsChanged(played.key)
        trip.tired := []
        for unit in TeamReady() ? dungeonTeam.units : []
            if unit["Enabled"]
                trip.tired.Push(NameKey(unit["Name"]))
    }
    if (won || trip.result != "loss") {
        trip.losses := won ? 0 : trip.losses
        AddToLog("Dungeon: " played.name (won ? " won" : " not finished"))
        return
    }
    trip.losses++, times := trip.lost[played.key] := trip.lost.Get(played.key, 0) + 1
    path := DungeonShot("Lost", "dungeon", "💀 Dungeon - room lost", played.name " x" played.level " lost", true)
    AddToLog("Dungeon: " played.name " x" played.level " lost (" times (times = 1 ? " time" : " times") ")" (path != "" ? " (capture: " path ")" : ""))
    if (times >= DUNGEON_TRIES && !IsDungeonBoss(played.name) && played.level && played.level < trip.hard) {
        trip.hard := played.level
        AddToLog("Dungeon: the rooms of x" played.level " and more are left alone for this run")
    }
}

IsDungeonBoss(name) => name = "Floor Boss" || name = "Final Boss"

; A room of a crossroads was won, or its padlock opened: the rooms of this crossroads do not need the same keys any more, they are read again. All the
; others do not change until the next floor (user 01/01/2027)
DungeonPathsChanged(where) {
    old := [], paths := dungeonRun.paths, mine := paths.Get(where, 0)
    for key, room in dungeonRun.rooms
        if ((room.locks || room.shut) && (!mine || !paths.Has(key) || paths[key].cross = mine.cross))
            old.Push(key)
    for key in old
        dungeonRun.rooms.Delete(key)
}

; Clicks the button of the room chosen: a battle, or something to open. The next screen says what happened
DungeonPlay(plan, choice, read) {
    trip := dungeonRun
    if (!DungeonClicked(choice) || !(pic := DungeonPickRoom(plan, choice.cell) || DungeonPickRoom(plan, choice.cell)))
        return
    panel := pic.Panel()
    trip.rooms.Delete(choice.key)                              ; read again next time: it has changed
    if (panel.name != choice.room.name || panel.button = "" || panel.button = "dark")        ; not what was read before
        return
    DungeonShot("Map", "dungeon", "🗺️ Dungeon - floor " trip.floor, read)
    battle := panel.button = "battle", opening := false
    if battle {
        trip.asked := IsDungeonBoss(panel.name) ? "boss" : "battle"
        trip.next := { key: choice.key, name: panel.name, map: panel.map, level: panel.level, boosts: panel.boosts, bans: panel.bans, curse: choice.room.curse, onPath: panel.locks || panel.shut || choice.room.locks || choice.room.shut }
    } else
        trip.had := pic.Status(), trip.asked := panel.name = "Secret Room" ? "secret" : panel.name = "Star Room" ? "treasure" : panel.name = "Shop" ? "enter shop" : "", trip.looked := 0
    if (panel.name = "Crossroads")
        trip.cross[choice.key] := true
    trip.near := choice.key
    if (panel.keys && (panel.shut || choice.room.shut))
        DungeonPathsChanged(choice.key)
    if (panel.button = "green" && (panel.keys || choice.gift)) {
        opening := true, opened := trip.lockOpened, trip.lockOpened := trip.floor
        if trip.freeLock
            LockedAgain()
    }
    DungeonPopupAway()
    ClickPoint([PT_CURSE_ICON[1], panel.y])
    ; "Start Battle?", "Enter Boss Room?" (something is left on this floor), or straight into the match. Else another window, or
    ; the panel changes ("Unlock", "Reveal"). Not the map again before that: its window would come up under the next clicks
    if battle {
        if DungeonWaitBattle(true)
            return true
        if (DungeonPicture().Screen() = "map") {               ; something may be over it: the window is closed and opened again, without what is there
            AddToLog("Dungeon: 'Battle' did nothing, the window is opened again")
            ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)
            lobby := IsInLobby()
            if lobby
                CloseLobbyPopups()
            else
                ClosePlayerProfile()
            ClickPoint(lobby ? PT_DUNGEON_LOBBY : PT_DUNGEON_IN_GAME)
            Sleep(500)
        }
        return false
    }
    WaitUntil(() => IsLoadingScreen() || IsVoteStartVisible() || DungeonAnswered(), 3000, 150)
    Sleep(400)
    if (opening && (pic := DungeonPicture()).Screen() = "map" && (now := pic.Panel()).button = "green" && now.name = panel.name && now.keys = panel.keys)
        trip.lockOpened := opened                              ; the click was lost: the free padlock was not used
}

DungeonAnswered() {
    pic := DungeonPicture(), screen := pic.Screen()
    return screen != "" && (screen != "map" || pic.Panel().button != "green")
}

; Once more for this button of a room. false = clicked DUNGEON_SAME_CLICKS times already, for nothing: left alone, tried again once
; before the end of this floor. Never the boss, the only way to the next one (DUNGEON_TURNS ends it)
DungeonClicked(choice) {
    trip := dungeonRun, id := choice.key " " choice.room.button choice.room.keys, n := trip.clicks[id] := trip.clicks.Get(id, 0) + 1
    if (n <= DUNGEON_SAME_CLICKS || IsDungeonBoss(choice.room.name))
        return true
    trip.left[choice.key] := true, trip.clicks.Delete(id)
    path := DungeonShot("RoomRefused", "dungeon", "", choice.room.name " does not open", true)
    AddToLog("Dungeon: " choice.room.name " does not open, left alone" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; ==============================================================================
; Which room
; ==============================================================================
; The best one: { cell, key, room }, 0 = none. why: for the log
DungeonChoose(plan, cells, now, &why := "") {
    trip := dungeonRun, trip.passed := [], why := "", free := [], doors := [], refused := [], boss := gift := 0, crossed := Map(), paths := trip.paths := DungeonPaths(plan)
    hidden := false, coming := now.coins < SHOP_RICH && DungeonCoinsLeft(plan, now, &hidden)
    for cell in cells {
        room := trip.rooms.Get(cell.key, 0)
        if (!room || room.button = "" || trip.left.Has(cell.key) || (room.button = "dark" && !room.keys))
            continue                                           ; out of reach, or done
        ; keys: to open it; gain: a key comes back; lock: the padlock that is the same for all the rooms of a path closed; later: that path
        ; is still open, it closes when the other one is taken
        one := { cell: cell, key: cell.key, room: room, rank: room.name = "Shop" && coming ? RANK_SHOP_LAST : DungeonRank(room), worth: DungeonWorth(room, now.floor), keys: room.keys, gain: room.name = "Key Room",
            lock: "", later: false, why: "", gift: FreeLock(room, now.keys) }
        if IsDungeonBoss(room.name)
            boss := one
        else if ((no := DungeonRefuses(room, now, cell.key)) != "" || room.name = "Shop" && !coming && !hidden && now.coins >= 0 && now.coins < SHOP_CHEAPEST
            && (no := now.coins " coins, nothing to buy with that"))
            one.no := no, room.button != "dark" && !room.keys ? refused.Push(one) : 0, trip.passed.Push(RoomText(room) ": " no)
        else if room.locks {                                   ; both paths of a crossroads are open
            at := paths.Get(cell.key, 0) || { cross: "", path: cell.key }
            if !crossed.Has(at.cross)
                crossed[at.cross] := Map()
            if !(sides := crossed[at.cross]).Has(at.path)
                sides[at.path] := { free: [], doors: [] }
            (one.keys ? sides[at.path].doors : sides[at.path].free).Push(one)
        } else if one.gift {
            if (!gift || one.worth > gift.worth)
                gift := one
        } else if one.keys {
            if room.shut
                one.lock := "path " (paths.Has(cell.key) ? paths[cell.key].cross : "")
            doors.Push(one)
        } else
            free.Push(one)
    }
    ; A crossroads: the path that gives the most when it is taken first. Those of the other one wait until then: keys may be kept for them
    trip.doors := doors.Clone()
    for cross, sides in crossed {
        best := 0, told := ""
        for name, side in sides {
            PathWorth(name, sides, doors, now)
            if (!best || side.worth > best.worth || side.worth = best.worth && side.rank < best.rank)
                best := side
        }
        for name, side in sides
            told .= side = best ? "" : " against " Round(side.worth)
        told := sides.Count > 1 ? "the better path, " Round(best.worth) told : ""
        for one in best.free
            one.rank := Max(one.rank, RANK_PATH), one.why := told, free.Push(one)
        for one in best.doors
            one.why := told
        trip.doors.Push(best.doors*), trip.doors.Push(best.others*)
    }
    best := 0
    for one in free
        if (!best || DungeonBefore(one, best))
            best := one
    if (gift && (!best || best.rank >= RANK_KEYS)) {           ; before the keys: only the first one is free
        why := "free, " FREE_LOCK
        return gift
    }
    if (!best || best.rank >= RANK_KEYS) {
        first := 0, use := DungeonKeySet(trip.doors, now.keys), KeysWeighed(trip.doors, now.keys, use)
        for one in use.set
            if (!one.later && one.keys <= now.keys && (!first || DungeonBefore(one, first)))
                first := one
        if first {
            why := "opened with " first.keys " of " now.keys (now.keys = 1 ? " key" : " keys") (first.why = "" ? "" : ", " first.why)
            return first
        }
    }
    if best {
        why := best.why
        return best
    }
    if boss
        return boss
    for one in refused                                         ; the only way on
        if (!best || DungeonBefore(one, best))
            best := one
    if best
        why := "the only way on (" best.no ")"
    return best
}

; Can a room of this floor still give coins: a battle or a secret room to play, or a room not seen yet (hidden)?
DungeonCoinsLeft(plan, now, &hidden) {
    left := false
    for at, cell in plan.rooms {
        if (cell.what = "?")
            hidden := left := true
        if (cell.what != "icon" || dungeonRun.left.Has(cell.key) || !(room := dungeonRun.rooms.Get(cell.key, 0)))
            continue
        if ((room.name = "Battle Room" || room.name = "Coin Room" || room.name = "Secret Room") && room.keys <= Max(now.keys, 0) && DungeonRefuses(room, now, cell.key) = "")
            left := true
    }
    return left
}
DungeonRank(room) => DUNGEON_ROOMS.Has(room.name) ? DUNGEON_ROOMS[room.name].rank : 15
DungeonWorth(room, floor) {
    about := DUNGEON_ROOMS.Get(room.name, 0)
    return about && about.key != "" ? RoomWorth(about.key) * (about.HasOwnProp("part") ? about.part : 1) * (floor = 3 && about.HasOwnProp("last") ? about.last : 1) * PrizePart(room) : 0
}
RoomWorth(key) => (at := CodeIndexOf(AppConfig.DungeonOrder, key)) ? ROOM_WORTHS[at] : 0

; The path of each room of a crossroads: room key -> { cross: key of the crossroads, path }. Once it is revealed, the rooms of its two
; paths are all in sight, and their panel says so. They go from the places around the crossroads: each room is on the path of the nearest one
DungeonPaths(plan) {
    trip := dungeonRun, out := Map()
    for at, cell in plan.rooms {
        room := trip.rooms.Get(cell.key, 0)
        if !(trip.cross.Has(cell.key) || room && room.name = "Crossroads")
            continue
        line := [{ cell: cell, path: 0 }], known := Map(at, true)
        while (A_Index <= line.Length) {
            from := line[A_Index]
            if from.path {
                room := trip.rooms.Get(from.cell.key, 0)
                if (room && (room.locks || room.shut))
                    out[from.cell.key] := out.Get(from.cell.key, 0) || { cross: cell.key, path: from.path }
                else if (from.cell.what != "" || from.cell.kind = "hidden")          ; (only through its rooms and the corridors)
                    continue
            }
            for way in [[1, 0], [-1, 0], [0, 1], [0, -1]] {
                next := (from.cell.i + way[1]) "," (from.cell.j + way[2])
                if (plan.rooms.Has(next) && !known.Has(next))
                    known[next] := true, line.Push({ cell: plan.rooms[next], path: from.path || A_Index })
            }
        }
    }
    return out
}

; What is won when this path is taken first (worth): its rooms, then the best use of the keys, also on the other path, that has one padlock more
; then (others: its rooms). rank: of the first room played there
PathWorth(name, sides, doors, now) {
    mine := sides[name], mine.worth := 0, mine.rank := 99, mine.others := [], keys := now.keys, all := doors.Clone()
    for one in mine.free
        mine.worth += one.gain ? 10 : one.worth, keys += one.gain, mine.rank := Min(mine.rank, one.rank)
    for other, side in sides
        if (other != name)
            for list in [side.free, side.doors]
                for one in list
                    mine.others.Push({ cell: one.cell, key: one.key, room: one.room, rank: one.rank, worth: one.worth, keys: one.keys + 1, gain: one.gain, lock: "the other path", later: true, why: "" })
    all.Push(mine.doors*), all.Push(mine.others*), use := DungeonKeySet(all, keys), mine.worth += use.worth
    for one in use.set
        if AlreadyInArray(mine.doors, one)
            mine.rank := Min(mine.rank, one.rank)
}

; Played before the other one? The order of DUNGEON_ROOMS, then the units boosted, then the easier one
DungeonBefore(a, b) {
    if (a.rank != b.rank)
        return a.rank < b.rank
    if (a.room.boosted - a.room.banned != b.room.boosted - b.room.banned)
        return a.room.boosted - a.room.banned > b.room.boosted - b.room.banned
    return a.room.level < b.room.level
}

; Why a room is not played, "" = it is
DungeonRefuses(room, now, key) {
    about := DUNGEON_ROOMS.Get(room.name, 0)
    if !about
        return "room not known"
    if (about.key != "" && !AppConfig.DungeonRooms.Get(about.key, false))
        return "not ticked"
    if (room.level && room.level >= dungeonRun.hard)
        return "x" dungeonRun.hard " was too hard"
    if (!room.level && room.keys && dungeonRun.usual >= dungeonRun.hard)      ; (a Vault says its level once its keys are paid)
        return "probably too hard"
    if (dungeonRun.lost.Get(key, 0) >= DUNGEON_TRIES)
        return "lost " DUNGEON_TRIES " times"
    if (room.nobody && room.level)
        return "no DPS for it"
    if (room.name = "Cursed Room" && (no := CurseRefused(room.curse, now)) != "")
        return no
    return room.name = "Shrine" && now.curses >= AppConfig.DungeonMaxCurses ? "enough curses" : ""
}

CurseRefused(curse, now) {
    if (now.curses >= AppConfig.DungeonMaxCurses)
        return now.curses " curses, your limit is " AppConfig.DungeonMaxCurses (curse != "" && AppConfig.DungeonCurses.Has(curse) && !AppConfig.DungeonCurses[curse] ? ", and " curse " is not ticked" : "")
    return curse = "" ? "curse not known" : AppConfig.DungeonCurses.Get(curse, AppConfig.DungeonShrines.Get(curse, "") = "Any treasure") ? "" : "curse of " curse " refused"
}

; The deal of a Shrine (user 01/01/2027: "tu compares la value du treasure que tu vas avoir avec la curse"): "" = accepted, else why not
ShrineRefused(curse, item) {
    if (curse = "")
        return "curse not known"
    deal := AppConfig.DungeonShrines.Get(curse, AppConfig.DungeonCurses.Get(curse, false) ? "Any treasure" : "Never")
    if (deal = "Never" || deal = "Any treasure")
        return deal = "Never" ? "curse refused" : ""
    place := TreasurePlace(item)
    return place <= Integer(SubStr(deal, 5)) ? "" : "not worth it: number " place " of your treasures, " deal " wanted"
}

; The rooms worth the most that these keys can open: { set, worth }. A key kept for the next floor is worth something too: not used for a poor room.
; The padlock of a path is in the keys of each of its rooms and is paid once, a Key Room gives a key back
DungeonKeySet(doors, keys) {
    best := [], most := SpareKeys(keys), count := Min(doors.Length, 10)
    loop (1 << count) - 1 {
        bits := A_Index, need := 0, worth := 0, gain := 0, set := [], paid := Map()
        loop count {
            if !(bits >> (A_Index - 1) & 1)
                continue
            one := doors[A_Index], set.Push(one), need += one.keys - paid.Has(one.lock)
            if one.gain
                gain++
            else
                worth += one.worth
            if (one.lock != "")
                paid[one.lock] := true
        }
        left := keys + gain - need
        if (left >= 0 && (worth += SpareKeys(left)) > most && (!gain || KeysInOrder(set, keys)))
            most := worth, best := set
    }
    return { set: best, worth: most }
}
; The same for the log: each room alone, what is chosen, and the keys kept
KeysWeighed(doors, keys, use) {
    if (keys < 1 || !doors.Length)
        return
    names := [], said := []
    for one in use.set
        names.Push(DoorText(one))
    for one in doors
        if (one.keys <= keys && !(use.set.Length = 1 && use.set[1] = one))
            said.Push(DoorText(one) " " Round((one.gain ? SpareKeys(keys + 1 - one.keys) : one.worth + SpareKeys(keys - one.keys))))
    if (said.Length + names.Length = 0)
        return
    line := (names.Length ? JoinList(names, " + ") " " Round(use.worth) : "keys kept " Round(use.worth)) (said.Length ? ", against " JoinList(said) : "") (names.Length ? ", keys kept " Round(SpareKeys(keys)) : "")
    if (line != dungeonRun.keysSaid)
        AddToLog("Dungeon: " keys (keys = 1 ? " key: " : " keys: ") (dungeonRun.keysSaid := line))
}
DoorText(one) => one.room.name (one.room.HasOwnProp("prizes") && one.room.prizes.Length ? " (" PrizeNames(one.room) ")" : one.room.map = "" ? "" : " (" one.room.map ")")
; With Key Rooms among them: can they be opened one after the other?
KeysInOrder(set, keys) {
    left := set.Clone(), paid := Map()
    while left.Length {
        at := 0
        for i, one in left
            if (one.keys - paid.Has(one.lock) <= keys && (!at || one.gain && !left[at].gain))
                at := i
        if !at
            return false
        one := left.RemoveAt(at), keys += one.gain - one.keys + paid.Has(one.lock)
        if (one.lock != "")
            paid[one.lock] := true
    }
    return true
}
SpareKeys(keys) {
    worth := 0
    if (dungeonRun.floor < 3)
        loop Max(Min(keys, SPARE_KEYS.Length), 0)
            worth += SPARE_KEYS[A_Index] * RoomWorth("Key")
    return worth
}

; ==============================================================================
; Shop, Shrine, treasure to choose, chests
; ==============================================================================
; The room keys first, always (user 01/01/2027), then the treasures worth the most with the coins left. Read again after each one: the
; coins, what is too expensive now. Then leaves: the shop closes for good
DungeonShop(pic) {
    now := pic.Status(), lines := ShopOnSale(pic), text := "", keys := Max(now.keys, 0), coins := now.coins, names := []
    for line in lines
        text .= (A_Index = 1 ? "" : ", ") line.name (line.known ? "" : " (not known, " line.rarity ")") (line.state = "dear" ? " (too expensive)" : " " ShopPrice(line, lines))
    AddToLog("Dungeon shop, " (coins < 0 ? "coins not read" : coins " coins") ", " keys " keys: " (text = "" ? "nothing read" : text))
    path := DungeonShot("Shop", "dungeon", "🛒 Dungeon - shop", "Dungeon shop, " coins " coins: " text, ShopHasUnknown(lines) ? 2 : 0)
    if (path != "")
        AddToLog("Dungeon shop: capture " path)
    left := coins >= 0 ? coins : 99999                         ; (not read: what is not written in red can be paid)
    tries := Map()
    loop 8 {
        if !(line := ShopNext(lines, left, tries))
            break
        price := ShopPrice(line, lines), y := line.y
        ClickWait(601, y, 700)
        PassClickToContinue(0, PT_DUNGEON_NEUTRAL)
        pic := DungeonPicture()
        if (pic.Screen() = "sure?" && pic.Question() = "")     ; not seen up to now: "Buy ...?"
            ClickWait(ASKED_YES_X, pic.Pair().y, 700)
        if !WaitUntil(() => (pic := DungeonPicture()).Screen() = "shop", 3000, 150)
            break
        lines := ShopOnSale(pic), sold := true
        for other in lines
            sold := sold && Abs(other.y - y) > 8
        if !sold                                               ; (a click that was lost: once more, then it is left there)
            tries[y] := tries.Get(y, 0) + 1
        now := pic.Status()
        if sold
            names.Push(line.name), dungeonRun.owned[line.name] := true
        left := now.coins >= 0 ? now.coins : left = 99999 ? left : left - (sold ? price : 0)
    }
    AddToLog("Dungeon shop: " (names.Length ? "bought " JoinList(names) : "nothing bought") (left = 99999 ? "" : ", " left " coins left"))
    dungeonRun.asked := "shop"
    ClickWait(PT_SHOP_LEAVE[1], PT_SHOP_LEAVE[2], 700)
}
ShopOnSale(pic) {
    lines := []
    for line in pic.ShopLines()
        if (line.state != "")
            lines.Push(line)
    return lines
}
ShopHasUnknown(lines) {
    for line in lines
        if !line.known
            return true
    return false
}

; The price of a line, as it is written. Not read: by its rarity; the second Room Key costs more
ShopPrice(line, lines) {
    if line.price
        return line.price
    if (line.name != "Room Key")
        return SHOP_PRICES[line.rarity = "" ? "Legendary" : line.rarity]
    n := 0
    for other in lines
        n += other.name = "Room Key" && other.y >= line.y
    return ROOM_KEY_PRICES[n = 2 ? 1 : 2]
}

; The next one to buy, 0 = nothing more: a room key as long as one can be paid, then the treasure worth the most of the best set
ShopNext(lines, coins, tries) {
    can := [], most := 0, pick := 0, best := [], spent := 0
    for line in lines {
        if (line.state != "buy" || tries.Get(line.y, 0) >= 2 || (price := ShopPrice(line, lines)) > coins && line.price)
            continue
        if (line.name = "Room Key") {                          ; (the cheap one is above)
            if (!pick || line.y < pick.y)
                pick := line
        } else
            can.Push({ line: line, price: Min(price, coins), worth: TreasureWorth(line) })
    }
    if pick
        return pick
    loop (1 << can.Length) - 1 {
        bits := A_Index, price := worth := 0, set := []
        for i, one in can
            if (bits >> (i - 1) & 1)
                set.Push(one), price += one.price, worth += one.worth
        if (price <= coins && (worth > most || worth = most && price < spent))
            most := worth, best := set, spent := price
    }
    for one in best
        if (!pick || one.worth > pick.worth)
            pick := one
    return pick ? pick.line : 0
}

TreasureWorth(item) => item.known && (at := CodeIndexOf(AppConfig.DungeonTreasures, item.name)) ? TREASURE_WORTHS[at] : TREASURE_BY_RARITY.Get(item.rarity, 45)
; Its place among the treasures: one that is not known goes by its rarity
TreasurePlace(item) {
    if (item.known && (at := CodeIndexOf(AppConfig.DungeonTreasures, item.name)))
        return at
    worth := TreasureWorth(item), place := 1
    for other in TREASURE_WORTHS
        place += other > worth
    return place
}

; A Secret Room gives a curse in 15 % of cases, told by a red message, at the bottom (user 01/01/2027; not seen on a picture yet), not in a window.
; Looked for during 3.5 s, unless the map shows that something else was won, or "Click anywhere to continue" (a chest...: passed at once; the
; icons of the bag would still tell a curse). A curse whose name is not read: pictures, to add it
global SECRET_LOOK  := 3500
global SECRET_ZONES := [[150, 452, 650, 592], [150, 170, 650, 428]]      ; client: under the buttons of the map, then the map
InkRedSoft(c) => ((c >> 16 & 255) - Max(c >> 8 & 255, c & 255) - 60) * 2
; A chest or a treasure won comes up over everything, with "Click anywhere to continue"
SecretPrizePassed() {
    if !Seen(ClickToContinueText)
        return false
    PassClickToContinue(0, PT_DUNGEON_NEUTRAL)
    return true
}
SecretRoomCurse() {
    had := dungeonRun.had, since := A_TickCount, said := "", path := "", risen := false, late := 0
    loop {
        for zone in SECRET_ZONES {
            if SecretPrizePassed()
                return DropPicture(path)
            if ((text := Trim(RegExReplace(ReadSmall(zone, InkRedSoft, 2), "\s+", " "))) = "")
                continue
            if ((curse := CurseSaid(text)) != "") {
                AddToLog("Dungeon: Secret Room, curse of " curse " (" text ")")
                dungeonRun.curses[curse] := true
                DropPicture(path)
                return
            }
            if (StrLen(RegExReplace(text, "[^A-Za-z]")) > StrLen(RegExReplace(said, "[^A-Za-z]")) + 3)      ; the message, as whole as it gets
                DropPicture(path), said := text, path := SaveDebugCapture("SecretRoomCurse", "dungeon", true, "Red text: " text)
        }
        if SecretPrizePassed()
            break
        now := DungeonPicture().Status()
        if (had && had.curses >= 0 && now.curses > had.curses)
            risen := true, late := late || A_TickCount
        else if (had && !risen && (had.keys >= 0 && now.keys > had.keys || had.coins >= 0 && now.coins > had.coins || had.chests >= 0 && now.chests > had.chests))
            break                                              ; keys, coins or a chest: no curse
        if (A_TickCount - since > SECRET_LOOK || late && A_TickCount - late > 1200)
            break
        Sleep(100)
    }
    if (!risen && !InStr(said, "curse")) {
        DropPicture(path)
        return
    }
    path := path || SaveDebugCapture("SecretRoomCurse", "dungeon", true, "One more curse, its message was not read")
    AddToLog("Dungeon: Secret Room, a curse that is not known: " (said = "" ? "its message was not read" : said) (path != "" ? " (capture: " path ")" : ""))
    if (path != "" && DiscordSetUp(DiscordPrefs()))
        SendDungeonPicture("❓ Dungeon - unknown curse (Secret Room)", path)
}
DropPicture(path) {
    if (path != "")
        try FileDelete(path)
}

; The curse named in a red text, or told by what it does, a few letters read wrong. "" = none
CurseSaid(text) {
    static more := [["Undeath", "revive"], ["Regen", "regenerate"], ["Eruption", "explosive"], ["Banishment", "locked"], ["Exhaustion", "copies"], ["Rift", "portal"], ["Blindness", "blinded"]]
    words := LettersOnly(text)
    for word in words
        for curse in DUNGEON_CURSES
            if (word = curse || StrLen(curse) >= 7 && LettersWrong(word, curse) <= (StrLen(curse) >= 10 ? 2 : 1))
                return curse
    if ((locked := LockedCurse(words)) != "")
        return locked
    for list in [CURSE_WORDS, more]
        for one in list
            for word in words
                if (word = one[2] || StrLen(one[2]) >= 6 && LettersWrong(word, one[2]) <= 1)
                    return one[1]
    return ""
}

; "CHOOSE A TREASURE" (Vault, Star Room...): the best one
DungeonPickTreasure(pic) {
    best := 0, text := "", unknown := false
    for y in pic.Picks() {
        item := pic.PickName(y)
        item.y := y, item.worth := TreasureWorth(item), unknown := unknown || !item.known
        text .= (text = "" ? "" : ", ") item.name (item.known ? "" : " (not known, " item.rarity ")")
        if (!best || item.worth > best.worth)
            best := item
    }
    if !best                                                   ; (the window was still moving)
        return
    text := "Dungeon treasure: " text "`n-> " best.name
    path := DungeonShot("Treasure", "dungeon", "🏆 Dungeon - treasure", text, unknown ? 2 : 0)
    AddToLog(StrReplace(text, "`n", " ") (path != "" ? " (capture: " path ")" : ""))
    dungeonRun.asked := "treasure", dungeonRun.owned[best.name] := true
    ClickWait(524, best.y, 900)
}

; "Choose a treasure" over the end of a match (Vault, 01/01/2027 17:25): it hides "Next" and the lobby button, nothing goes on until one is picked.
; true = it was there
PrizeWindowSeen() => PlaysDungeon() && ShowsColour("red", 356, 438) && ShowsColour("red", 444, 438) && DungeonPicture().Screen() = "treasure"
PrizeWindow() {
    if !PrizeWindowSeen()
        return false
    Sleep(400)                                                 ; (it may still be moving)
    loop 8 {
        pic := DungeonPicture(), screen := pic.Screen()
        if (screen = "treasure")
            DungeonPickTreasure(pic)
        else if (screen = "sure?")
            DungeonSure(pic)
        else if (A_Index > 1)
            break
        Sleep(300)
    }
    return true
}

; A Legendary treasure and a chest against a super curse
DungeonShrine(pic) {
    loop 2 {                                                   ; (twice: the window may still move)
        item := pic.Treasure(378, 272, 506, 298) || { name: "?", rarity: "", known: false }
        if ((curse := pic.Curse(378, 312, 510, 344, 0.68)) != "" && item.known)
            break
        if (A_Index = 1)
            Sleep(400), pic := DungeonPicture()
    }
    read := ""
    if (item.name != "?") {                                    ; the curse read a second time, by its letters: one that is not known looks like another one
        texts := ShrineCurseTexts()
        if (curse = "" || !CurseFits(texts, curse))
            curse := "", read := texts.Length ? texts[1] : pic.RedText(378, 312, 510, 344)
    }
    no := ShrineRefused(curse, item)
    text := "Dungeon shrine: " item.name " / curse of " (curse = "" ? (read = "" ? "?" : read) : curse) "`n-> " (no = "" ? "accepted" : no ", rejected")
    path := DungeonShot("Shrine", "dungeon", "⛩️ Dungeon - shrine", text, curse = "" || !item.known ? 2 : 0)
    AddToLog(StrReplace(text, "`n", " ") (path != "" ? " (capture: " path ")" : ""))
    dungeonRun.asked := no = "" ? "accept" : "shrine"           ; "Reject" is over "End Dungeon" of the map: only its own question is confirmed
    if (no = "")
        dungeonRun.curses[curse] := true, dungeonRun.owned[item.name] := true
    pt := no = "" ? PT_SHRINE_ACCEPT : PT_SHRINE_REJECT
    ClickWait(pt[1], pt[2], 700)
}

; What is written in red after "Curse of" in the window of a Shrine, letters only, read several times. [] = nothing could be read
ShrineCurseTexts() {
    out := []
    for ink in [InkShrineRed, InkShrineRed2]
        for times in [4, 5, 6, 3]
            if (RegExMatch(ReadSmall([375, 306, 512, 372], ink, times), "i)\bo[ft]\s+(?:th[eo]\s+)?([^\r\n]+)", &m)
                && StrLen(said := RegExReplace(m[1], "[^A-Za-z]")) >= 3)
                out.Push(said)
    return out
}
InkShrineRed(c)  => ((c >> 16 & 255) - Max(c >> 8 & 255, c & 255) - 30) * 2
InkShrineRed2(c) => ((c >> 16 & 255) - Max(c >> 8 & 255, c & 255) - 60) * 2.6

; These texts name that curse: a third of its letters wrong at most, and no other curse is nearer. Nothing read: nothing against it
CurseFits(texts, curse) {
    best := 1, name := ""
    for other in DUNGEON_CURSES
        for said in texts
            loop 3                                             ; (a letter more or less, then what follows it: "[*]" read as "tRJ")
                if ((wrong := LettersWrong(StrLower(other), StrLower(SubStr(said, 1, StrLen(other) + A_Index - 2))) / StrLen(other)) < best)
                    best := wrong, name := other
    return !texts.Length || name = curse && best <= 0.34
}

; "OPEN CHESTS" after a boss. "Open Later" is there on floors 1 and 2: the chests are kept, the luck gained on the next floors
; improves them all. On the last floor they are all opened, then the window goes on by itself
DungeonChests(pic) {
    if (pic.Button(348, 451, 428) = "green") {
        AddToLog("Dungeon: the chests are kept for the end of the run (more luck)")
        ClickWait(PT_DUNGEON_ENTER[1], PT_DUNGEON_ENTER[2], 900)
        return
    }
    if (pic.ChestButton(246) = 2 || pic.ChestButton(305) = 2)
        SendChestMenuWebhook()                                 ; picture of the last chests, not opened yet
    opened := 0, last := A_TickCount
    loop {
        CheckScheduledTasks()
        pic := DungeonPicture(), screen := pic.Screen()
        if (screen = "chests") {
            y := pic.ChestButton(246) = 2 ? 252 : pic.ChestButton(305) = 2 ? 311 : 0
            if !y {                                            ; none left
                if (A_TickCount - last > 3000) {
                    ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)
                    WaitUntil(() => DungeonPicture().Screen() != "chests", 3000, 150)
                    break
                }
                Sleep(200)
                continue
            }
            ClickWait(562, y, 350)
            opened++, last := A_TickCount
        } else if (screen != "") {
            break                                              ; the map: "End Dungeon"
        } else if Seen(ClickToContinueText) {
            ClickWait(PT_REWARD_SKIP[1], PT_REWARD_SKIP[2], 250)
            last := A_TickCount
        } else if (A_TickCount - last > 20000 || A_TickCount - last > 2000 && Seen(OpenDungeonText, R_OPEN_DUNGEON)) {
            break                                              ; (or the window is closed)
        } else
            Sleep(100)                                         ; an item still coming up (Mythic: longer)
    }
    AddToLog("Dungeon: " opened " chests opened")
}

; ==============================================================================
; In the match
; ==============================================================================
; Some rooms ban elements: their units have a red line across them and can't be placed ("Rose units can't be placed, except
; Farm units!"). Their slots are skipped for this match (SlotSettings, SlotWithOption, SlotsOf)
global bannedSlots := []
IsBannedSlot(slot) => bannedSlots.Length && AlreadyInArray(bannedSlots, slot)

LookForBannedUnits() {
    global bannedSlots := []
    if !PlaysDungeon()
        return
    last := "", found := []
    loop 6 {                                                   ; the same twice in a row
        found := []
        for slot, unit in DungeonPicture().Units()
            if (TeamUnits()[slot]["Enabled"] && (unit.locked || unit.banned && TeamUnits()[slot]["Option"] != "Farm"))
                found.Push(slot)
        if (A_Index > 1 && JoinList(found) = last)
            break
        last := JoinList(found)
        Sleep(120)
    }
    if found.Length
        AddToLog("Units banned or locked in this room: slot " JoinList(found) " skipped")
    bannedSlots := found
}

; ==============================================================================
; Pictures for Discord, small tools
; ==============================================================================
; Picture of a dungeon screen in Debug\<subDir> and on Discord, with the option "Send the
; dungeon pictures to Discord" (Activity tab, user 26/12/2026). needed: kept in Debug
; without it too, a few per run. title: "" = not sent (the last chests: SendChestMenuWebhook).
; Always after the screen was read: read = what was found, written under the picture and not in
; the message (user 27/12/2026: "put in the image the log but not in the embed").
DungeonShot(label, subDir, title := "", read := "", needed := false) {
    static taken := Map()
    most := AppConfig.DungeonCaptures || DEBUG_CAPTURES ? DUNGEON_CAPTURE_MAX : needed ? UNKNOWN_CAPTURE_MAX : 0
    count := taken.Get(subDir, 0)
    if (count >= most || !(path := SaveDebugCapture(label, subDir, true, read)))
        return ""
    taken[subDir] := count + 1
    if (title != "" && (AppConfig.DungeonCaptures || needed = 2 && DiscordSetUp(DiscordPrefs())))
        SendDungeonPicture(title, path)
    return path
}

JoinList(items, sep := ", ") {
    s := ""
    for i, item in items
        s .= (i > 1 ? sep : "") item
    return s
}

; ==============================================================================
; Dungeon keys of the shop (task "buykeys", option "Auto-Buy Keys")
; ==============================================================================
GoToBuyKeys() {
    AddToLog("Buying keys")
    ClickWait(85, 350, 500) ; summon area
    ; walk to the gambler
    ReleaseKeys("s", "d", "e", "shift")
    PlayKeys([50, "shift down", 50, "s down", 2550, "s up"])
    KeyWait("s")
    PlayKeys([100, "d down", 1400, "d up"])
    KeyWait("d")
    PlayKeys([50, "shift up"])
    KeyWait("shift")
    PlayKeys([100, "e down", 500, "e up"])
    KeyWait("e")
    Sleep(100)
    ClickWait(PT_SKIP_DIALOGUE[1], PT_SKIP_DIALOGUE[2], 100)
    ClickWait(285, 480, 500) ; open shop
    AddToLog("Checking key shop")
    loop 6 {
        ClickWait(475, 320, 300) ; dungeon key
        if Seen(BuyText, R_FULL, &x, &y) {
            ClickFound(x, y) ; buy
            Sleep(500)
            ClickFound(x, y) ; claim
            Sleep(500)
        }
        Sleep(300)
    }
    ClickWait(580, 235, 500) ; close menu
}
