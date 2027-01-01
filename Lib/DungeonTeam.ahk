; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/DungeonTeam.ahk - the units of the dungeon, chosen for each room (user 31/12/2026)
; ==============================================================================
; A room bans some elements and boosts others (x2.6 to x3), and the curses of the run make some units useless. Units
; tab, when the activity of the preset is the dungeon: the DPS, the Buffers and the Slows, the most wanted on the first line, each with
; its element, its damage and the name to search in the game, the farms (never banned), and what goes in each slot. During the vote:
;   RoomRules     what the room says ("Level info", on the right): boosts, bans, curses, slots locked
;   TeamChoice    the units for these rules
;   EquipTeam     puts them in the slots, with the game's Collection window. Its buttons Fuse, Feed, Unlock Cosmetic are
;                 never clicked: only "Search", a card found with it, "Equip" (found by its text) and the unit to replace
;   TeamUnits     the 6 slots of the game as they are now, for the whole macro
; In the lobby, before a key is used, the names never searched yet are searched once (DungeonTeamCheck): a wrong one is told.
; No name written on the page, or its box not ticked: the 6 slots of the Units tab, as for the other activities.
; ==============================================================================

#Requires AutoHotkey v2.0

global PT_UNITS_MATCH  := [179, 543]                       ; "Units" (K), at the bottom of a match
global PT_UNIT_SEARCH  := [487, 187]                       ; "Search (Ctrl+F)" of the Collection window
global PT_SEARCH_CLEAR := [548, 186]                       ; its cross, there when something is written
global PT_UNIT_TABS    := [599, 224]                       ; "All Tabs"
global TAB_LIST        := [478, 238, 632, 480]             ; its list, once opened
global PT_UNEQUIP_ALL  := [404, 470]
global PT_SWAP_CLOSE   := [630, 228]                       ; X of "Select an equipped Unit to replace:"
global CARDS_X         := [216, 292, 367, 442, 517, 592]   ; middle of the cards: the 6 units equipped, then the list
global SWAP_X          := [213, 288, 363, 438, 513, 587]   ; the same in "Select an equipped Unit to replace:"
global CARDS_TOP       := 254, CARDS_LIST := 340, CARDS_SWAP := 296      ; y of their "Lv."
global UNITS_ZONE      := [175, 205, 655, 446]             ; the window without its title and "Unequip All"
global LEVEL_TEXTS     := [642, 240, 768, 438]             ; the list of "Level info", on the right of a match
global TEAM_BOOST      := 2.8                              ; x2.6 to x3 seen
global TEAM_WHEEL      := 2.2                              ; Warlord's Wheel: +120 % for the element that the team has the most
global TEAM_ORDER      := 0.9                              ; a line of a table, compared with the one before it: a boosted element goes first anyway, then the order
global TEAM_ALWAYS     := 1000                             ; a DPS with "Always use it": before all the others, whatever the elements
global TEAM_MAIN       := 1.5                              ; a support that is also a DPS, that much better than the DPS of the team: it is one of them
global TEAM_TIME       := 120000                           ; ms: then the match starts with the units that are there
global TEAM_REFILL     := 60000                            ; ms more at least once everybody is taken out
global TEAM_FAILS      := 3                                ; matches in a row without it: the 6 slots of the Units tab, until the next Start

; Units that the page knows by their name in the game: their role is filled in (Units tab)
global TEAM_KNOWN_ROLES := [["Snow Reaper", "Rukia"], ["Magician", "Magician"], ["Griffin", "Griffin"], ["Lucil", "Chrollo"], ["Sky God", "Enel"]]

; Supports that help some units only (user 01/01/2027): another one is set in the tables (Helps)
global TEAM_KNOWN_EFFECTS := [["Snow Reaper", "freeze"], ["Magician", "slow"], ["Armored Crusader", "taunt"]]      ; (Armored Crusader: user)
global RESOLVE_STOPS := ["stun", "freeze", "knockback"]         ; "Enemies can't be stunned, frozen or knocked back"
global TEAM_SAME_EFFECT := 0.3                          ; a slow that does the same as another one of the team: after all those that do something else
global TEAM_KNOWN_HELPS := [["Chuuni", "magic"], ["Zombie", "summons"], ["Gambler", "everyone"]]

; ready: units = the 6 slots of the game, order: these slots in the order of the page; names: the unit that the macro put in each
; slot ("" = not known), marks: the element and the damage read there then; misses: names searched for nothing, missing: given up;
; found: seen in the units window since Start; plain: the card (element, damage) where a name was not read; fails: matches in a row
; without a team; tabTold: its tab was not found; tab: the one chosen, with its colour; filled: the slots left were given to Limit Broken units (FillWithLimitBreaks); weak: told as not Limit Broken; farmsRest: seen in the game, the Curse of Exhaustion counts for the farms too
global dungeonTeam := NewDungeonTeam()
NewDungeonTeam() => { rift: false, ready: false, units: [], order: [1, 2, 3, 4, 5, 6], names: ["", "", "", "", "", ""], marks: [], misses: Map(), missing: Map(), found: Map(), typed: Map(), plain: Map()
    , fails: 0, tabTold: false, tab: { name: "", colour: 0 }, farmsRest: false, filled: false, weak: Map() }

; A team of the game was loaded (Teams.ahk): what is in the slots is not known any more
ForgetTeamSlots() {
    dungeonTeam.ready := dungeonTeam.filled := false, dungeonTeam.names := ["", "", "", "", "", ""], dungeonTeam.marks := []
}

; Does this preset let the macro choose the units of the dungeon?
TeamWanted() {
    if (AppConfig.Mode != "Dungeon" || !AppConfig.DungeonTeam || dungeonTeam.fails >= TEAM_FAILS)
        return false
    for key, unit in AppConfig.DungeonUnits
        if (unit["Name"] != "")
            return true
    return false
}

; The 6 slots of the game now: the units that the macro put there, else the ones of the Units tab
TeamUnits() => TeamReady() ? dungeonTeam.units : AppConfig.Units
TeamReady() => dungeonTeam.ready && AppConfig.Mode = "Dungeon" && AppConfig.DungeonTeam
; The slots in the order of the page: placed in that order (Placement.ahk)...
PlacingOrder() => TeamReady() ? dungeonTeam.order : [1, 2, 3, 4, 5, 6]
; ...and in the Upgrade Priority Order (Upgrade.ahk)
UpgradeOrderNow() {
    if !TeamReady()
        return AppConfig.UpgradeOrder
    order := []
    for place in AppConfig.UpgradeOrder
        order.Push(dungeonTeam.order[place])
    return order
}

; ==============================================================================
; What the room says
; ==============================================================================
; { boosts, bans: [elements], curses: Map(name -> true), types: Map(damage or element -> what the treasures add, 1.15 = +115 %),
; immune (Curse of Adaptation: the damage that does nothing in this room, "" = not read), ring (treasure: summons +75 %), wheel (TEAM_WHEEL), slots (3 when
; the others are locked), tired: Map(names used in the room before, Curse of Exhaustion), out: Map(names not to take), failed (units that could not be
; equipped) }. The list on the right comes a moment after the vote box: the same twice in a row
RoomRules() {
    trip := dungeonRun, room := IsObject(trip.playing) ? trip.playing : 0, last := "", info := 0, open := 6, ups := 0
    loop 32 {
        if (A_Index = 17)                                      ; nothing read: something is over the match
            DungeonWindowAway(), CloseUnitsWindow()
        pic := DungeonPicture(), now := pic.LevelInfo(), free := SlotsOpen(pic.Units())
        mark := now.shown " " JoinList(now.boosts) " " JoinList(now.bans) " " free
        if (now.shown && mark = last) {
            info := now, open := free
            break
        }
        last := mark
        if (!now.shown && A_Index >= 3 && ups < 8 && LevelListCut())       ; longer than its panel, and not at its top (4 rooms of 01/01/2027)
            WheelAt([706, 340], "Up", 1), ups++
        Sleep(200)
    }
    if (ups && !info)                                          ; (in case the wheel moved the camera: as far as it goes again)
        WheelAt([400, 300], "Down", 10, 30)
    if !info {                                                 ; (the slots, read alone)
        open := SlotsOpen(StableBar()), path := SaveDebugCapture("DungeonRules", , true)
        AddToLog("Dungeon team: 'Level info' was not read" (room ? ", the elements seen on the map are used" : "") (path != "" ? " (capture: " path ")" : ""))
    }
    rules := NewRules(info ? info.boosts : [], info ? info.bans : [], open)
    if (room && room.HasOwnProp("bans")) {                     ; what the map said of it
        if !info
            rules.boosts := room.boosts
        for element in room.bans
            if !AlreadyInArray(rules.bans, element)
                rules.bans.Push(element)
    }
    if info
        ReadLevelTexts(rules)
    for name, has in Map("Great Tomb Ring", rules.ring, "Warlord's Wheel", rules.wheel)
        if has                                                 ; kept for the choice of the next rooms
            dungeonRun.owned[name] := true
    if rules.curses.Has("Banishment")                          ; ("your last 3 unit slots are locked": the padlocks were not seen)
        rules.slots := 3
    if (dungeonTeam.rift := rules.curses.Has("Rift"))          ; (DungeonRift.ahk) a curse stays until the end of the run
        dungeonRun.curses["Rift"] := true
    return rules
}

; Curse of Banishment: a padlock on the last 3 slots (one of them can be read wrong), 3 are left
SlotsOpen(bar) => bar[4].locked + bar[5].locked + bar[6].locked >= 2 ? 3 : 6

; What the run knows (Dungeon.ahk): the curses and the treasures taken, the units used in the room won before (Curse of Exhaustion)
NewRules(boosts, bans, slots) {
    trip := dungeonRun, rules := { boosts: boosts, bans: bans, curses: trip.curses.Clone(), types: trip.types.Clone(), immune: "", ring: trip.owned.Has("Great Tomb Ring"),
        wheel: trip.owned.Has("Warlord's Wheel"), slots: slots, tired: Map(), out: Map(), failed: 0 }
    if rules.curses.Has("Exhaustion")
        for name in trip.tired
            rules.tired[name] := true
    return rules
}

; The treasures (green, a few in all colours) and the curses (red) written in that list, by the words that matter for the units.
; Longer than the panel: the wheel, down only (up would bring the camera nearer if the mouse was not on it)
global CURSE_WORDS := [["Poverty", "yen"], ["Mage", "halved"], ["Banishment", "locked"], ["Rift", "portal"], ["Adaptation", "immune"], ["Isolation", "buff"], ["Flying", "flying"], ["Traits", "trait"], ["Traits", "traits"],
    ["Summons", "summon"], ["Summons", "summons"], ["Summons", "summoned"], ["Pallidification", "elemental"], ["Resolve", "stunned"], ["Resolve", "frozen"]]
global BONUS_WORDS := ["true", "magic", "physical", "fire", "water", "storm", "wind", "rose", "light", "dark"]
InkRedText(c)   => ((c >> 16 & 255) - 2 * Max(c >> 8 & 255, c & 255) - 90) * 1.6
InkGreenText(c) => ((c >> 8 & 255) - 2 * Max(c >> 16 & 255, c & 255) - 60) * 1.4
; Any bright colour, not white nor grey
InkVivid(c) {
    r := c >> 16 & 255, g := c >> 8 & 255, b := c & 255, m := Max(r, g, b)
    return m < 150 || m - Min(r, g, b) < 0.45 * m ? 0 : (m - 120) * 2
}
ReadLevelTexts(rules) {
    last := "", bonus := Map()
    loop 9 {
        red := green := ""
        for times in [3, 4] {
            red .= (said := ReadSmall(LEVEL_TEXTS, InkRedText, times)) " ", rules.immune := rules.immune = "" ? ImmuneTo(LettersOnly(said)) : rules.immune
            for ink in [InkGreenText, InkVivid]
                DamageBonus(said := ReadSmall(LEVEL_TEXTS, ink, times), bonus), green .= said " "
        }
        for word in LettersOnly(red)
            for one in CURSE_WORDS
                if (one[2] = "locked" ? false : word = one[2] || StrLen(one[2]) >= 6 && LettersWrong(word, one[2]) <= 1)
                    rules.curses[one[1]] := true
        if ((locked := LockedCurse(LettersOnly(red))) != "" && !(locked = "Banishment" && dungeonRun.curses.Has("Locks")))
            rules.curses[locked] := true
        for word in LettersOnly(green)
            rules.ring := rules.ring || LettersWrong(word, "summons") <= 1, rules.wheel := rules.wheel || LettersWrong(word, "common") <= 1
        if (red green = last || !LevelListCut())
            break
        last := red green
        WheelAt([706, 340], "Down", 1)
    }
    rules.types := Map()
    for word, said in bonus
        rules.types[word] := MostSaid(said) / 100
    if dungeonRun.owned.Has("Dragonslayer")                   ; its own text, whatever was read
        rules.types["physical"] := Max(rules.types.Get("physical", 0), 1.5)
    dungeonRun.types := rules.types.Clone()                    ; for the next room of the map
}
; "locked" is in the text of two curses: "Your last 3 unit slots are locked" (Banishment), "Locked rooms cost 1 more key" (Locks, seen 01/01/2027)
LockedCurse(words) {
    locked := slots := rooms := false
    for word in words {
        locked := locked || LettersWrong(word, "locked") <= 1
        slots := slots || word = "slots" || word = "slot"
        for other in ["rooms", "room", "cost", "costs", "key", "keys"]
            rooms := rooms || word = other
    }
    return slots ? "Banishment" : !locked ? "" : rooms ? "Locks" : "Banishment"
}
LettersOnly(text) => StrSplit(StrLower(Trim(RegExReplace(text, "[^A-Za-z]+", " "))), " ")

; "immune to Magic" -> "magic": the damage that the enemies of this room do not feel (Curse of Adaptation, user 31/12/2026: one room for the physical units,
; one for the magic ones). "" = not written, or both ("Physical or Magic": not known which one)
ImmuneTo(words) {
    for i, word in words {
        if (LettersWrong(StrReplace(word, "rn", "m"), "immune") > 1)
            continue
        found := ""
        loop Min(7, words.Length - i) {
            at := i + A_Index, now := words[at], two := now (at < words.Length ? words[at + 1] : "")      ; ("Phys1cal": two words)
            for harm in ["physical", "magic"]
                if (Min(LettersWrong(now, harm), LettersWrong(two, harm)) <= (harm = "magic" ? 1 : 2)) {
                    if (found = "")
                        found := harm
                    else if (found != harm && (words[at - 1] = "or" || words[at - 1] = "and"))
                        return ""
                }
        }
        if (found != "")
            return found
    }
    return ""
}

; "+115% Magic Damage" (the total of the treasures) -> bonus["magic"] gets 115. The "+" is often read as a 4, a 5 as an S, a 1 as an f ("4fSO%" = +150%). Each reading
; adds its number, the most frequent one counts, then the smallest
DamageBonus(said, bonus) {
    at := 1
    while (at := RegExMatch(said, "(?<![0-9A-Za-z+])(\+?)([0-9SOIlf|]{2,5})[^0-9A-Za-z]{0,4} +([A-Za-z]{4,8})[^A-Za-z]{1,3}([A-Za-z_]{5,7})", &m, at)) {
        at += StrLen(m[1] m[2])
        if (LettersWrong(StrLower(m[4]), "damage") > 2)
            continue
        n := Integer(StrReplace(StrReplace(StrReplace(StrReplace(StrReplace(StrReplace(m[2], "S", "5", true), "O", "0", true), "I", "1", true), "l", "1", true), "f", "1", true), "|", "1", true))
        if (m[1] = "")
            n := Integer(RegExReplace(n, "^4(?=\d\d)"))
        for word in BONUS_WORDS
            if (LettersWrong(StrLower(m[3]), word) <= (StrLen(word) >= 5 ? 1 + (word = "magic" || word = "physical") : 0)) {
                bonus[word] := bonus.Get(word, []), bonus[word].Push(n)
                break
            }
    }
}
MostSaid(numbers) {
    best := most := 0
    for n in numbers {
        count := 0
        for other in numbers
            count += other = n
        if (count > most || count = most && n < best)
            best := n, most := count
    }
    return best
}

; Its scroll bar, on the right: a white frame, black inside, only there when the list can be longer than the panel
LevelListCut() {
    pic := DungeonPicture(), n := 0
    loop 128 {
        y := 177 + 2 * A_Index
        n += DarkestPart(pic.Colour(770, y)) >= 190 && DarkestPart(pic.Colour(774, y)) >= 190 && ColourLight(pic.Colour(772, y)) <= 45
    }
    return n >= 25
}
DarkestPart(c) => Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF)

; ==============================================================================
; Which units
; ==============================================================================
; What each slot of the page holds. Only 3 slots left (Curse of Banishment): a DPS, a support and a farm are in these 3 all the
; same, when the page has them
TeamPlaces(slots := 6) {
    kinds := AppConfig.DungeonSlots.Clone()
    if (slots >= 6)
        return kinds
    family(kind) => kind = "Buffer" || kind = "Slow" ? "Support" : kind
    loop 3 {
        at := 0, twice := 0, count := Map()
        loop 3
            count[family(kinds[A_Index])] := count.Get(family(kinds[A_Index]), 0) + 1
        for need in ["DPS", "Support", "Farm"] {
            if count.Has(need)
                continue
            loop 3
                if (family(kinds[A_Index + 3]) = need && !at)
                    at := A_Index + 3
            if at
                break
        }
        loop 3
            if (family(kinds[A_Index]) = "Off" || !twice && count[family(kinds[A_Index])] > 1)
                twice := A_Index
        if (!at || !twice)
            break
        kinds[twice] := kinds[at], kinds[at] := "Off"
    }
    loop 3
        kinds[A_Index + 3] := "Off"
    return kinds
}

; The units for these rules, slot by slot of the page. A unit written in the DPS and in the Slows or the Buffers (user 01/01/2027: "si tu manques
; un DPS, tu l'utilises en DPS, et sinon en slow ou en buffer") is a support first. A DPS: when a DPS slot has nobody else, when the supports
; before it took the places, or when it is much better here than all the DPS of the team (its element is boosted, none of theirs) and another support stays
TeamChoice(rules) {
    held := TwoListUnits(), team := FillTeam(rules, held)
    loop held.Count {
        free := "", lead := 0, inTeam := Map()
        for one in team
            if one {
                inTeam[NameKey(one.name)] := true
                if (one.kind = "DPS")
                    lead := Max(lead, UnitScore("DPS", one.unit, rules, []))
            }
        for name, unit in held
            if (!inTeam.Has(name) && UnitScore("DPS", unit, rules, [])) {
                free := name
                break
            }
        if (spare := free != "")
            held.Delete(free)
        else {
            most := lead * TEAM_MAIN
            for one in team
                if (one && (one.kind = "Slow" || one.kind = "Buffer") && held.Has(NameKey(one.name)) && (score := UnitScore("DPS", held[NameKey(one.name)], rules, [])) > most)
                    free := NameKey(one.name), most := score
            if (free = "" || !lead)
                break
            held.Delete(free)
        }
        now := FillTeam(rules, held)
        if (!spare && !TeamHas(now, "Slow", "Buffer"))         ; it was the only support: it stays one
            break
        team := now
    }
    return team
}
; The units written in the DPS and in the Slows or the Buffers: Map(name -> its line of the DPS). Not one that is always wanted as a DPS
TwoListUnits() {
    supports := Map(), held := Map()
    for key, unit in AppConfig.DungeonUnits
        if (unit["Name"] != "" && (KindOf(key) = "Slow" || KindOf(key) = "Buffer"))
            supports[NameKey(unit["Name"])] := true
    for key in TEAM_ROWS {
        unit := AppConfig.DungeonUnits[key], name := NameKey(unit["Name"])
        if (KindOf(key) = "DPS" && supports.Has(name) && !held.Has(name) && !unit["Always"])
            held[name] := unit
    }
    return held
}
; [{ key, name, kind, element, unit, score, boosted } or 0]. First what each slot asks for (the DPS, then the best Buffer...), then the
; slots left empty take what is left. held: not a DPS as long as there is another one
FillTeam(rules, held) {
    team := [0, 0, 0, 0, 0, 0], used := Map(), kinds := TeamPlaces(rules.slots), have := Map("DPS", 0, "Buffer", 0, "Slow", 0, "Farm", 0)
    most := TeamRest(rules)
    Take(place, from*) => TakeBut(Map(), place, from*)
    TakeBut(but, place, from*) {
        left := []
        for kind in from
            if (have[kind] < most[kind])
                left.Push(kind)
        if !(best := BestUnit(left, rules, used, team, but))
            return
        team[place] := best, used[NameKey(best.name)] := true, have[best.kind]++
    }
    for waiting in [held, Map()]                               ; the DPS only, then the supports that are DPS too
        for place, kind in kinds
            if (kind = "DPS" && !team[place])
                TakeBut(waiting, place, kind)
    for place, kind in kinds
        if (kind != "DPS" && kind != "Support" && kind != "Off")
            Take(place, kind)
    for place, kind in kinds
        if (kind = "Support") {                                ; one of each before two of the same
            first := have["Slow"] < have["Buffer"] ? ["Slow"] : have["Buffer"] < have["Slow"] ? ["Buffer"] : ["Buffer", "Slow"]
            Take(place, first*)
            if !team[place]
                Take(place, "Buffer", "Slow")
        }
    static instead := Map("DPS", [["Slow", "Buffer"], ["Farm"]], "Buffer", [["Slow"], ["DPS"]], "Slow", [["Buffer"], ["DPS"]], "Support", [["DPS"]], "Farm", [["DPS"], ["Slow", "Buffer"]])
    for place, kind in kinds
        if (kind != "Off")
            for from in instead[kind]
                if !team[place]
                    Take(place, from*)
    return SupportsInOrder(team, kinds, rules)
}
; Of the supports that could change places, the one wanted the most goes first (user 01/01/2027: "prendre Magician, qui est tout en haut, puis en
; deuxieme..."): a slot "Slow" is filled before the slots "Support", whatever its place
SupportsInOrder(team, kinds, rules) {
    fighters := []
    for one in team
        if (one && one.kind = "DPS")
            fighters.Push(one)
    Wanted(one) => UnitScore(one.kind, one.unit, rules, fighters) * TEAM_ORDER ** (Integer(SubStr(one.key, InStr(one.key, ".") + 1)) - 1)
    for place, kind in kinds
        loop kinds.Length - place {
            other := place + A_Index, a := team[place], b := team[other]
            if (a && b && a.kind = b.kind && (a.kind = "Slow" || a.kind = "Buffer") && (kind = "Support" || kind = a.kind) && (kinds[other] = "Support" || kinds[other] = b.kind)
                && Wanted(b) > Wanted(a))
                team[place] := b, team[other] := a
        }
    return team
}

; How many units of each kind can go together. Exhaustion: those of a room that was won rest during the next one, half of them are kept for it
TeamRest(rules) {
    most := Map("DPS", 6, "Buffer", 6, "Slow", 6, "Farm", 6)
    if !rules.curses.Has("Exhaustion")
        return most
    all := Map("DPS", Map(), "Buffer", Map(), "Slow", Map(), "Farm", Map())
    for key, unit in AppConfig.DungeonUnits
        if (unit["Name"] != "" && !dungeonTeam.missing.Has(NameKey(unit["Name"])))
            all[KindOf(key)][NameKey(unit["Name"])] := true
    for kind, names in all
        most[kind] := Ceil(names.Count / 2)
    return most
}
; The best unit of these tables that is not in the team yet, 0 = none. Each line counts a little less than the one before it (TEAM_ORDER): the first
; one is the most wanted (user 31/12/2026: "un ordre de DPS que tu veux en premier"). but: names that are not taken as a DPS
BestUnit(from, rules, used, team, but) {
    best := 0, lines := Map("DPS", 0, "Buffer", 0, "Slow", 0, "Farm", 0)
    for key in TEAM_ROWS {
        unit := AppConfig.DungeonUnits[key], kind := KindOf(key), name := unit["Name"]
        if (name = "")
            continue
        rank := lines[kind]++
        if (!AlreadyInArray(from, kind) || used.Has(NameKey(name)) || kind = "DPS" && but.Has(NameKey(name)) || !(score := UnitScore(kind, unit, rules, team)))
            continue
        score *= TEAM_ORDER ** rank
        if (!best || score > best.score)                       ; (as good: the first one)
            best := { key: key, name: name, kind: kind, element: unit["Element"], unit: unit, score: score, boosted: kind = "DPS" && AlreadyInArray(rules.boosts, unit["Element"]) }
    }
    return best
}
; The same unit written in two ways ("Shadow Girl" in a list, "ShadowGirl" in the other one): the letters only
NameKey(name) => (key := StrLower(RegExReplace(name, "[^A-Za-z0-9]"))) = "" ? StrLower(name) : key
KindOf(key) => SubStr(key, 1, InStr(key, ".") - 1)

; Its damage, as the Units tab shows it: physical until it is chosen or read on its card (kept "" so that no card is refused for it)
DamageOf(unit) => unit["Type"] = "" ? DAMAGES[1] : unit["Type"]

; How good a unit is in this room, 0 = not to be used. 1 = a DPS with nothing for it nor against it
UnitScore(kind, unit, rules, team) {
    name := NameKey(unit["Name"]), element := unit["Element"], harm := DamageOf(unit), curses := rules.curses, tired := rules.tired.Has(name), score := 1, lead := 0
    if (dungeonTeam.missing.Has(name) || rules.out.Has(name))
        return 0
    if (kind = "Farm")                                         ; never banned, no damage. It may rest too after a room (Exhaustion): another one if there is one
        return tired ? (dungeonTeam.farmsRest ? 0 : 0.01) : 1
    if (tired || AlreadyInArray(rules.bans, element) || kind = "Buffer" && curses.Has("Isolation") || unit["Summons"] && curses.Has("Summons"))
        return 0
    if (kind != "DPS" && curses.Has("Flying") && (unit["Option"] = "Magician" || InStr(name, "magician") = 1))      ; his gums only slow what walks (user 01/01/2027)
        return 0
    if (kind != "DPS") {                                       ; there to help the DPS: its element only counts when it is banned (user 01/01/2027)
        effect := kind = "Slow" ? EffectOf(unit) : unit["Option"] = "Rukia" ? "freeze" : "slow"
        score := HelpsTeam(unit, team) * (curses.Has("Resolve") && AlreadyInArray(RESOLVE_STOPS, effect) ? 0.02 : 1)
        for one in team                                        ; not twice the same effect while there is another one (user 01/01/2027)
            if (kind = "Slow" && one && one.kind = "Slow" && EffectOf(one.unit) = effect)
                return score * TEAM_SAME_EFFECT
        return score
    }
    if (unit["Always"] && !(rules.immune != "" && harm = rules.immune))
        return TEAM_ALWAYS
    if rules.wheel                                             ; the same element as the first DPS
        for one in team
            lead := lead || (one && one.kind = "DPS" ? one : 0)
    score *= (AlreadyInArray(rules.boosts, element) ? TEAM_BOOST : 1) * (1 + rules.types.Get(harm, 0) + rules.types.Get(element, 0)) * (lead && lead.element = element ? TEAM_WHEEL : 1)
    if (curses.Has("Mage") && harm = "magic")
        score *= 0.5
    if (unit["Summons"] && rules.ring)
        score *= 1.75
    if (curses.Has("Pallidification") && element != "none" && element != "") ; "+80 enemy elemental resistance"
        score *= 0.7
    if (rules.immune != "" && harm = rules.immune)             ; it does nothing in this room: only when there is nobody else
        score *= 0.01
    else if (curses.Has("Adaptation") && rules.immune = "" && (harm = "magic" || harm = "physical")) {      ; one of the two does nothing, not known which one: one of each
        score *= 0.5
        for one in team
            if (one && one.kind = "DPS" && DamageOf(one.unit) = harm)
                score *= 0.5
    }
    return score
}

; What a slow does to the enemies: what was chosen in its table, else by its role or its name, else it slows them
EffectOf(unit) {
    if (unit["Effect"] != "")
        return unit["Effect"]
    for known in TEAM_KNOWN_EFFECTS
        if (InStr(unit["Name"], known[1]) = 1)
            return known[2]
    return unit["Option"] = "Rukia" ? "freeze" : "slow"
}

; Whom a support makes stronger: what was chosen in its table, else by its name, else a unit with the role Buffer helps the damage that it does itself
HelpsOf(unit) {
    if (unit["Helps"] != "")
        return unit["Helps"]
    for known in TEAM_KNOWN_HELPS
        if (InStr(unit["Name"], known[1]) = 1)
            return known[2]
    return unit["Option"] = "Buffer" && (unit["Type"] = "physical" || unit["Type"] = "magic") ? unit["Type"] : "everyone"
}
; User 01/01/2027: "si ton main DPS, c'est un physique, ça sert à rien de prendre un buffer magique et inversement". The main DPS = the first one
; of the team. The other supports fight or slow too: they stay possible, after the ones that help. True damage: any buffer, not known
HelpsTeam(unit, team) {
    helps := HelpsOf(unit), main := 0, other := false
    if (helps = "everyone")
        return 1
    Fits(one) => helps = "summons" ? one.unit["Summons"] : DamageOf(one.unit) = helps || DamageOf(one.unit) = "true"
    for one in team
        if (one && one.kind = "DPS")
            main ? (other := other || Fits(one)) : main := { fits: Fits(one) }
    if (!main || main.fits)
        return 1
    return unit["Option"] = "Buffer" ? 0 : other ? 0.5 : 0.1
}

TeamHas(team, kinds*) {
    for one in team
        if (one && AlreadyInArray(kinds, one.kind))
            return true
    return false
}

; "1 Elyssia (water, boosted), 2 Windsong (wind)...", "as a slow" for a unit written in two lists
TeamText(team) {
    static words := Map("DPS", " as a DPS", "Slow", " as a slow", "Buffer", " as a buffer")
    out := [], two := TwoListUnits()
    for place, one in team
        if one
            out.Push(place " " one.name (two.Has(NameKey(one.name)) ? words.Get(one.kind, "") : "") (one.kind = "Slow" ? ", " EffectOf(one.unit) : "") (one.element = "" || one.element = "none" ? "" : " (" one.element (one.boosted && one.kind = "DPS" ? ", boosted" : "") ")"))
    return out.Length ? JoinList(out) : "nobody"
}

; ==============================================================================
; During the vote (StartedLoop, Match.ahk)
; ==============================================================================
DungeonTeamAtVote() {
    if !PlaysDungeon()
        return
    dungeonTeam.ready := dungeonTeam.rift := false
    if !TeamWanted()
        return
    latest := A_TickCount + TEAM_TIME, rules := RoomRules(), told := []
    for harm, more in rules.types
        told.Push("+" Round(more * 100) " % " harm)
    AddToLog("Dungeon team: boosted " (rules.boosts.Length ? JoinList(rules.boosts, "/") : "-") ", banned " (rules.bans.Length ? JoinList(rules.bans, "/") : "-")
        . (rules.curses.Count ? ", curses " JoinList(MapNames(rules.curses), "/") : "") (rules.immune = "" ? "" : ", enemies immune to " rules.immune)
        . (rules.tired.Count ? ", at rest " JoinList(MapNames(rules.tired), "/") : "") (told.Length ? ", treasures " JoinList(told) : "") (rules.slots = 3 ? ", only 3 slots" : ""))
    CurseShot(rules)
    at := 0
    loop 12 {                                                  ; again without a unit that is not there, or that the room bans
        team := TeamChoice(rules)
        if !TeamHas(team, "DPS", "Buffer", "Slow", "Farm") {
            why := "no unit of the Units tab can be used here"
            break
        }
        why := ""
        if !(at := EquipTeam(team, rules, &again, &why, latest)) {
            if !again
                break
            AddToLog("Dungeon team: " why)
            continue
        }
        if !TeamBanned(team, at, rules)
            break
        at := 0
    }
    CloseUnitsWindow()
    if !at {
        path := SaveDebugCapture("DungeonTeam", , true)
        AddToLog("Dungeon team: " (why = "" ? "not done" : why) (path != "" ? " (capture: " path ")" : ""))
        if (TeamHas(team, "DPS", "Buffer", "Slow", "Farm") && ++dungeonTeam.fails = TEAM_FAILS)
            SendAlert("The units of the dungeon could not be equipped (" why "): the 6 slots of the Units tab are used.", true)
        if !KeepLastTeam(rules)
            return
    } else {
        dungeonTeam.fails := 0
        AddToLog("Dungeon team: " TeamText(team))
        UseTeam(team, at, rules)
    }
}

; One picture of the first match with each of these curses: what the game writes and shows then was not seen yet
CurseShot(rules) {
    static taken := Map()
    for curse in ["Adaptation", "Exhaustion", "Traits", "Summons"]
        if (rules.curses.Has(curse) && !taken.Has(curse))
            taken[curse] := SaveDebugCapture("DungeonCurse", , true, "Curse: " curse)
}

; In the lobby, before a key is used (GoToDungeon): the names of the page that were never searched. Their element and their damage are read
; on their card and kept in the preset, a name that is not in the game is told
DungeonTeamCheck() {
    if !TeamWanted()
        return
    todo := []
    for key in TEAM_ROWS {
        unit := AppConfig.DungeonUnits[key]
        if (unit["Name"] != "" && !unit["Seen"] && !dungeonTeam.missing.Has(NameKey(unit["Name"])))
            todo.Push({ key: key, name: unit["Name"], kind: KindOf(key), element: unit["Element"], unit: unit })
    }
    if !todo.Length
        return
    AddToLog("Dungeon team: " todo.Length (todo.Length = 1 ? " unit" : " units") " of the Units tab never searched yet, looking for them")
    why := ""
    CloseLobbyPopups()
    if OpenUnitsWindow(&why, PT_UNITS)
        while (A_Index <= todo.Length) {
            one := todo[A_Index]
            if (one.kind != "Farm" && one.unit["Seen"])        ; read on its other line
                continue
            if (found := SearchUnit(one, &why)) {
                LearnUnit(one, found.card)
                AddToLog("Dungeon team: " one.name " found (" (one.kind = "Farm" || one.element = "none" ? "no element" : one.element) (one.unit["Type"] = "" ? "" : ", " one.unit["Type"] " damage") ")")
                if (found.alike > 1)
                    AddToLog("Dungeon team: " found.alike " units have '" one.name "' in their name, the one equipped or of the highest level is taken: write more of it, or use a tab of the game")
            } else if (why != "")
                break
            else if !UnitNotFound(one)                         ; once more after the others
                todo.Push(one)
        }
    CloseUnitsWindow()
    if (why != "") {
        path := SaveDebugCapture("DungeonTeam", , true)
        AddToLog("Dungeon team: " why (path != "" ? " (capture: " path ")" : ""))
    }
}

; What its card says: its damage and its element, whatever its line says. An element that is not on the card: only when its damage was read, else
; the icons are not seen. true = its line said something else
LearnUnit(one, card) {
    unit := one.unit, harm := card.type != "" ? card.type : unit["Type"], wrong := []
    element := one.kind = "Farm" ? "" : card.element != "" ? card.element : card.type != "" || unit["Element"] = "" ? "none" : unit["Element"]
    if (unit["Seen"] && unit["Type"] = harm && unit["Element"] = element)
        return false
    if (unit["Element"] != "" && unit["Element"] != element)
        wrong.Push(element = "none" ? "without an element" : element)
    if (unit["Type"] != "" && unit["Type"] != harm)
        wrong.Push(harm " damage")
    if wrong.Length
        AddToLog("Dungeon team: " one.name " is " JoinList(wrong) " in the game, its line said something else: corrected")
    other := wrong.Length > 0 || unit["Element"] != element
    unit["Type"] := harm, unit["Element"] := one.element := element, unit["Seen"] := true
    if (one.kind != "Farm")
        for key, twin in AppConfig.DungeonUnits              ; written in two lists: read once
            if (KindOf(key) != "Farm" && NameKey(twin["Name"]) = NameKey(one.name))
                twin["Type"] := harm, twin["Element"] := element, twin["Seen"] := true
    QueueSave(), TeamPageRead()
    return other
}

; Not found, twice: true, told, not searched any more. It was found before: letters were lost, only after 4 times in a row
UnitNotFound(one) {
    name := NameKey(one.name), times := dungeonTeam.misses[name] := dungeonTeam.misses.Get(name, 0) + 1
    if (times < (dungeonTeam.found.Has(name) ? 4 : 2)) {
        AddToLog("Dungeon team: " one.name " not found, searched again later")
        return false
    }
    dungeonTeam.missing[name] := true
    SaveDebugCapture("DungeonUnitMissing", , true)
    SendAlert("Dungeon: '" one.name "' was not found in your units" (AppConfig.DungeonTab = "" ? "" : " (tab " AppConfig.DungeonTab ")") ". Check its name in the Units tab.", true)
    return true
}

; The slots of this match from the team in the game: at[place of the page] = slot of the game
UseTeam(team, at, rules) {
    plain := rules.curses.Has("Traits"), units := [], order := []
    loop 6
        units.Push(Map("Enabled", false, "Option", "Other", "Count", 1, "MaxUpgrade", "max", "Target", "First", "Curse", 0.0, "Name", ""))
    for place, one in team {
        if (!one || !at[place])
            continue
        u := one.unit, order.Push(at[place])
        units[at[place]] := Map("Enabled", true, "Option", u["Option"], "Count", plain && u["Plain"] ? u["Plain"] : u["Count"], "MaxUpgrade", u["MaxUpgrade"],
            "Target", u["Target"], "Curse", u["Curse"], "Name", one.name)
    }
    dungeonTeam.units := units, dungeonTeam.order := TeamOrder(at), dungeonTeam.ready := true
}
; Place of the page -> slot of the game, for the 6: the places without a unit take the slots that are left
TeamOrder(at) {
    order := at.Clone(), left := []
    loop 6
        if !AlreadyInArray(order, A_Index)
            left.Push(A_Index)
    for place, slot in order
        if !slot
            order[place] := left.RemoveAt(1)
    return order
}

; The team could not be put in the slots, or only a part: the units known to be there are used
KeepLastTeam(rules) {
    known := SlotsKnown(), team := [0, 0, 0, 0, 0, 0], at := [0, 0, 0, 0, 0, 0], kept := false, two := TwoListUnits(), alone := true
    for name in known
        for key, unit in AppConfig.DungeonUnits
            alone := alone && !(name != "" && unit["Name"] = name && KindOf(key) = "DPS" && !two.Has(NameKey(name)))
    for slot, name in known {
        if (name = "")
            continue
        for key, unit in AppConfig.DungeonUnits
            if (unit["Name"] = name && !team[slot] && !(two.Has(NameKey(name)) && (KindOf(key) = "DPS") != alone))      ; (in two lists: a DPS when there is no other one)
                team[slot] := { key: key, name: name, kind: KindOf(key), element: unit["Element"], unit: unit, score: 1, boosted: false }, at[slot] := slot, kept := true
    }
    if !dungeonTeam.marks.Length
        MarkSlots(StableBar())
    if kept {
        AddToLog("Dungeon team: the units known in the slots are used: " TeamText(team))
        UseTeam(team, at, rules)
    }
    return kept
}

; A unit of the team with a red line in this room (its line of the page is not the one of its element): out for this room. A farm can be placed with that
; line, unless it was used in the room before: then the Curse of Exhaustion counts for the farms too. Nothing else gives that line to a farm
; without an element (curse taken by hand, not known yet)
TeamBanned(team, at, rules) {
    found := [], bar := StableBar()
    for place, one in team {
        if (!one || !at[place])
            continue
        unit := bar[at[place]], name := NameKey(one.name)
        if (one.kind = "Farm" && (rules.tired.Has(name) ? unit.locked || unit.banned && !AlreadyInArray(rules.bans, unit.element) : unit.banned && unit.element = "")) {
            dungeonTeam.farmsRest := rules.out[name] := true, found.Push(name)
            AddToLog("Dungeon team: the farms rest too with the Curse of Exhaustion")
        } else if (unit.banned && one.kind != "Farm")          ; (a red line over its icons)
            rules.out[name] := true, found.Push(name)
    }
    if found.Length
        AddToLog("Dungeon team: can't be used in this room: " JoinList(found))
    return found.Length > 0
}
MapNames(m) {
    out := []
    for name in m
        out.Push(name)
    return out
}

; The units at the bottom, the same twice
StableBar() {
    last := ""
    loop 8 {
        bar := DungeonPicture().Units(), mark := ""
        for unit in bar
            mark .= unit.element "/" unit.type "/" unit.banned "/" unit.locked " "
        if (mark = last)
            break
        last := mark
        Sleep(120)
    }
    return bar
}

; The unit in each slot, "" = not known. marks empty: EquipTeam stopped half way in this match, the names are the ones that it saw. Else what
; the macro put there before, when the bar still says the same
SlotsKnown() {
    if !dungeonTeam.marks.Length
        return dungeonTeam.names.Clone()
    same := other := 0
    for slot, unit in StableBar()
        if (!unit.locked && dungeonTeam.marks[slot] != "") {
            if (BarMark(unit) = dungeonTeam.marks[slot])
                same++
            else
                other++
        }
    return other || same < 2 ? ["", "", "", "", "", ""] : dungeonTeam.names.Clone()
}
MarkSlots(bar) {
    dungeonTeam.marks := []
    for unit in bar
        dungeonTeam.marks.Push(BarMark(unit))
}
BarMark(unit) => unit.locked ? "" : unit.element "/" unit.type

; ==============================================================================
; The game's window
; ==============================================================================
; Puts the units of the team in the slots: [slot of the game for each place of the page], 0 = not done (why). again: choose
; again, a unit is not there. Nothing is touched when they are all there already
EquipTeam(team, rules, &again, &why, latest) {
    again := false, why := "", at := [0, 0, 0, 0, 0, 0], cards := [0, 0, 0, 0, 0, 0], known := SlotsKnown()
    dungeonTeam.names := known
    for place, one in team
        if one
            loop 6
                if (known[A_Index] = one.name)
                    at[place] := A_Index
    if !NeedsWindow(team, at, rules.slots) {
        if !dungeonTeam.marks.Length
            MarkSlots(StableBar())
        return at
    }
    if !OpenUnitsWindow(&why, PT_UNITS_MATCH)
        return 0
    dungeonTeam.marks := []                                    ; the slots change from here
    gap := GapInSlots()
    if gap
        at := [0, 0, 0, 0, 0, 0]
    else if LookAtSlots(team, at, cards) {
        why := "the element of a unit was read in the game, the team is chosen again", again := true
        return 0
    }
    ; 6 slots and some of the team are there: only the others are changed (user 01/01/2027, 17:50: 30 s lost for one unit)
    if (!gap && rules.slots = 6 && NeedsWindow(team, at, 6) && Max(at*) && !SwapUnits(team, at, cards, rules, &again, &why, latest)) {
        if again
            return 0
        AddToLog("Dungeon team: " why ", all of them are taken out")
        why := ""
    }
    ; one of them is missing, or in a slot that is locked: all of them are taken out (user 01/01/2027: Elfy, in a locked slot, is not found by
    ; the search), then the first ones go in the first slots
    empty := false
    if NeedsWindow(team, at, rules.slots) {
        if (empty := UnequipAll(&why))                         ; (and the time to equip them all: never a match without units)
            at := [0, 0, 0, 0, 0, 0], latest := Max(latest, A_TickCount + TEAM_REFILL)
        else if (gap || rules.slots < 6)
            return 0
        else
            why := ""                                          ; (the units are replaced one by one)
    }
    ; where the others are. shown: the card of the last one, still on the screen
    shown := shownPlace := 0
    for place, one in team {
        if (!one || at[place])
            continue
        if (empty && one.unit["Seen"]) {                       ; known, and in no slot: searched once, to equip it
            cards[place] := { element: one.element = "none" ? "" : one.element, type: one.unit["Type"] }
            continue
        }
        if (A_TickCount > latest) {
            why := "too long"
            return 0
        }
        if ((found := SearchUnit(one, &why)) && found.slot && AlreadyInArray(at, found.slot))
            found := SearchUnit(one, &why)                     ; (its element read wrong: the card of another one)
        if !found {
            if (why != "")
                return 0
            UnitNotFound(one), rules.out[NameKey(one.name)] := true
            again := true, why := one.name " is not in the units of the game"
            return 0
        }
        if (found.slot && AlreadyInArray(at, found.slot)) {
            why := TwiceInTeam(one, team, at, found.slot, rules), again := true
            return 0
        }
        if LearnUnit(one, found.card) {
            why := one.name ": its element was read in the game, the team is chosen again", again := true
            return 0
        }
        cards[place] := found.card, shown := found, shownPlace := place
        if found.slot
            at[place] := found.slot, dungeonTeam.names[found.slot] := one.name
    }
    ; one of them in a slot that is locked: the only way is to take them all out, then the first ones go in the first slots
    for place, slot in at
        if (slot > rules.slots) {
            if !UnequipAll(&why)
                return 0
            at := [0, 0, 0, 0, 0, 0], shown := shownPlace := 0, latest := Max(latest, A_TickCount + TEAM_REFILL)
            break
        }
    loop 2 {
        todo := []
        for place, one in team
            if (one && !at[place])
                todo.InsertAt(place = shownPlace && !empty ? 1 : todo.Length + 1, place)      ; (nobody equipped: in the order, each one goes to the first free slot)
        while todo.Length {
            place := todo.RemoveAt(1), one := team[place]
            if (A_TickCount > latest) {
                why := "too long"
                return 0
            }
            slot := place <= rules.slots && !AlreadyInArray(at, place) ? place : 0
            loop rules.slots
                if (!slot && !AlreadyInArray(at, A_Index))
                    slot := A_Index
            if !(now := EquipUnit(one, slot, at, &there, &why, place = shownPlace ? shown : 0)) {
                if there
                    return 0                                   ; the window does not answer any more
                if (why = one.name " is not in the list any more")
                    UnitNotFound(one)
                rules.out[NameKey(one.name)] := true, again := ++rules.failed < 3
                return 0
            }
            shownPlace := 0
            for other, taken in at
                if (taken = now) {
                    if there {
                        why := TwiceInTeam(one, team, at, now, rules), again := true
                        return 0
                    }
                    at[other] := 0, todo.Push(other)           ; the card next to the right one was clicked: that unit has to come back
                }
            AddToLog("Dungeon team: " one.name " in slot " now)
            at[place] := now, dungeonTeam.names[now] := one.name
            global teamLoaded := 0                             ; the team of the game chosen in the preset is not the one equipped any more (Teams.ahk)
            if (now > rules.slots)                             ; it went to a free slot, a locked one
                break
        }
        if (Max(at*) <= rules.slots)
            break
        if (A_Index = 2 || !UnequipAll(&why)) {
            why := why = "" ? "a unit stays in a locked slot" : why
            return 0
        }
        at := [0, 0, 0, 0, 0, 0], shown := shownPlace := 0, latest := Max(latest, A_TickCount + TEAM_REFILL)
    }
    if !dungeonTeam.filled
        FillWithLimitBreaks(team, at)
    CloseUnitsWindow()
    Sleep(300)                                                 ; (the bar at the bottom)
    CheckSlots(team, at, cards)
    return at
}

; The units of the team that are not equipped take the place of those that are not in it: true = all there. false = why, to do it with Unequip All;
; again: the team is chosen again
SwapUnits(team, at, cards, rules, &again, &why, latest) {
    for place, one in team {
        if (!one || at[place])
            continue
        if (A_TickCount > latest) {
            why := "too long"
            return false
        }
        if !(found := SearchUnit(one, &why)) {
            why := why = "" ? one.name " not found" : why
            return false
        }
        if (found.slot && AlreadyInArray(at, found.slot)) {
            why := one.name " not told from another unit of the team"
            return false
        }
        if LearnUnit(one, found.card) {
            why := one.name ": its element was read in the game, the team is chosen again", again := true
            return false
        }
        cards[place] := found.card, slot := 0
        loop 6                                                 ; a unit of the rooms before stays when it can: it may come back
            if (!AlreadyInArray(at, A_Index) && (!slot || dungeonTeam.names[slot] != "" && dungeonTeam.names[A_Index] = ""))
                slot := A_Index
        if (!slot || !(now := found.slot || EquipUnit(one, slot, at, &there, &why, found))) {
            why := why = "" ? one.name " not equipped" : why
            return false
        }
        if AlreadyInArray(at, now) {
            why := one.name " took the slot of another unit of the team"
            return false
        }
        AddToLog("Dungeon team: " one.name " in slot " now (found.slot || dungeonTeam.names[now] = "" ? "" : ", instead of " dungeonTeam.names[now]))
        at[place] := now, dungeonTeam.names[now] := one.name
        global teamLoaded := 0
    }
    return true
}

; A free slot before a unit? The units window shows the units equipped one after the other: its places would not be the slots
GapInSlots() {
    loop 2 {                                                   ; (seen twice)
        n := 0
        for card in CardRow(DungeonPicture(), CARDS_X, CARDS_TOP)
            n += card.equipped
        if (n = 6)
            return false
        Sleep(150)
    }
    for slot, unit in StableBar()
        if (slot > n && (unit.type != "" || unit.element != ""))
            return true
    return false
}

; The units of the team that are equipped already, by the name on their card: not searched. true = the element of one was not known yet
LookAtSlots(team, at, cards) {
    if !ClearSearch()
        return false
    learned := false, row := CardRow(DungeonPicture(), CARDS_X, CARDS_TOP)
    for place, one in team {
        if (!one || at[place])
            continue
        for slot, card in row
            if (card.state = "on" && card.equipped && !AlreadyInArray(at, slot) && SameElement(card, one) && NameSeen(CARDS_X[slot], CARDS_TOP, one.name)) {
                learned := LearnUnit(one, card) || learned, at[place] := slot, cards[place] := card, dungeonTeam.names[slot] := one.name
                break
            }
    }
    return learned
}

; Two lines of the page are the same unit of the game ("Zombie" and "Zombie (Risen)"): the second one is not taken in this room
TwiceInTeam(one, team, at, slot, rules) {
    rules.out[NameKey(one.name)] := true
    for place, other in team
        if (other && at[place] = slot)
            return one.name " and " other.name " are the same unit"
    return one.name " was not seen in its slot"
}

; The slots are the ones of the bar at the bottom. The units window shows them in the same order (seen with 6 units): with a slot
; empty between two others, it may not. A unit that is not where that window showed it is looked for in the bar
CheckSlots(team, at, cards) {
    bar := StableBar(), taken := Map(), lost := []
    for place, one in team
        if (one && at[place]) {
            if (!cards[place] || SameUnit(cards[place], bar[at[place]]))
                taken[at[place]] := one.name
            else
                lost.Push(place)
        }
    moved := []
    for place in lost {
        spots := []
        for slot, unit in bar
            if (!taken.Has(slot) && SameUnit(cards[place], unit))
                spots.Push(slot)
        if (spots.Length != 1) {                               ; the bar is covered, or two of the same kind: as the window showed them
            SaveDebugCapture("DungeonTeam", , true)
            AddToLog("Dungeon team: " team[place].name " is not seen in slot " at[place] " of the bar")
            moved := []
            break
        }
        moved.Push([place, spots[1]]), taken[spots[1]] := team[place].name
    }
    if moved.Length {
        for one in moved
            AddToLog("Dungeon team: " team[one[1]].name " is in slot " one[2] ", not " at[one[1]]), at[one[1]] := one[2]
        dungeonTeam.names := ["", "", "", "", "", ""]
        for place, one in team
            if (one && at[place])
                dungeonTeam.names[at[place]] := one.name
    }
    MarkSlots(bar)
}
; A card of the units window and a slot of the bar: the same unit? (No element on the card: the bar may see one in its picture)
SameUnit(card, unit) => (card.element = "" || unit.element = card.element) && (card.type = "" || unit.type = "" || unit.type = card.type)

NeedsWindow(team, at, slots) {
    for place, one in team
        if (one && (!at[place] || at[place] > slots))
            return true
    return false
}

UnitsWindowOpen() => ReadTeamWindow().open = "units"

OpenUnitsWindow(&why, pt := 0) {
    static button := PT_UNITS_MATCH                            ; (opened again: the same button)
    button := pt || button
    if UnitsWindowOpen() {
        FilterAway()
        return CloseSwapWindow()
    }
    loop 4 {
        ClickPoint(button)
        if WaitUntil(UnitsWindowOpen, 2500, 200) {
            Sleep(500)                                         ; opening animation
            FilterAway()                                       ; (left on by a stop of the macro, or by the player: units would not be found)
            ChooseUnitsTab()
            return true
        }
    }
    why := "the units window did not open"
    return false
}
; (the text searched would stay in the box)
CloseUnitsWindow() {
    if (UnitsWindowOpen() && CloseSwapWindow())
        FilterAway(), ClearSearch()
    if (ReadTeamWindow().open != "")
        CloseTeamWindows()
}

; The tab of the game made by the player ("Game tab" of the page): only the units wanted, so never two of the same name. Its button opens
; the list: "All" (grey), then the player's tabs in their colour, a white frame around the one shown; a click on one closes the list.
; A name has up to 16 letters, too small to be read on the button: then its colour is kept
ChooseUnitsTab() {
    name := AppConfig.DungeonTab
    if (name = "" || dungeonTeam.tabTold || TabIs(name))
        return
    before := TabColour()
    loop 5 {
        if !FindWords("All", TAB_LIST)
            ClickWait(PT_UNIT_TABS[1], PT_UNIT_TABS[2], 600)
        if !(pt := FindWords(name, TAB_LIST))
            continue
        if TabFramed(pt[2]) {                                  ; it was the one shown
            dungeonTeam.tab := { name: name, colour: TabColour() }
            ClickWait(PT_UNIT_TABS[1], PT_UNIT_TABS[2], 400)   ; the list closed again
            return
        }
        ClickWait(pt[1], pt[2], 600)
        if WaitUntil(() => TabIs(name) || ColourFar(TabColour(), before), 1500, 200) {
            dungeonTeam.tab := { name: name, colour: TabColour() }
            return
        }
    }
    SaveDebugCapture("DungeonTab", , true)
    dungeonTeam.tabTold := true
    loop 3 {                                                   ; all the units, not those of another tab
        if (pt := FindWords("All", TAB_LIST)) {
            ClickWait(pt[1], pt[2], 400)
            break
        }
        ClickWait(PT_UNIT_TABS[1], PT_UNIT_TABS[2], 600)
    }
    SendAlert("Dungeon: the tab '" name "' of your units was not found, all the units are searched.", true)
}
TabIs(name) => dungeonTeam.tab.name = name && !ColourFar(TabColour(), dungeonTeam.tab.colour) || TabShown(name)
TabColour() => DungeonPicture().Colour(575, 219)               ; the button of the tabs, above its words
ColourFar(a, b) => Abs((a >> 16 & 255) - (b >> 16 & 255)) + Abs((a >> 8 & 255) - (b >> 8 & 255)) + Abs((a & 255) - (b & 255)) > 60
; The white frame at the left of a row of the list
TabFramed(y) {
    pic := DungeonPicture()
    loop 8
        if (DarkestPart(pic.Colour(476 + A_Index, y)) >= 200)
            return true
    return false
}
TabShown(name) {
    for times in [3, 4, 2]
        if SameWords(ReadSmall([570, 215, 628, 233], InkWhite, times), name)
            return true
    return false
}
; The same letters, one wrong letter in 5 at most. The arrow of the button is read as a "v"
SameWords(said, name) {
    said := StrLower(RegExReplace(said, "[^A-Za-z0-9]")), name := StrLower(RegExReplace(name, "[^A-Za-z0-9]")), most := StrLen(name) // 5
    return name != "" && (LettersWrong(said, name) <= most || LettersWrong(RTrim(said, "v"), name) <= most)
}

; Middle of a name of one or more words written in white in an area, 0 = not there
FindWords(name, area) {
    count := StrSplit(Trim(name), " ").Length
    for times in [3, 4, 2] {
        words := InkWords(area, InkWhite, times)
        for i, word in words {
            said := "", last := 0
            loop count {
                if (i + A_Index - 1 > words.Length || last && (Abs(words[i + A_Index - 1].y - last.y) > 6 || words[i + A_Index - 1].left - last.right > 14))
                    break
                last := words[i + A_Index - 1], said .= last.text
            }
            if SameWords(said, name)
                return [(word.left + last.right) // 2, word.y]
        }
    }
    return 0
}

; ---------- Cards ----------
; A row of 6 cards: [{ state: "on" (white "Lv."), "off" (dark: it does not have the name searched), "" (no card), equipped (green check),
; element, type (of its damage) }]
CardRow(pic, xs, y0) {
    out := []
    for x in xs {
        bright := top := 0
        loop 10 {
            y := y0 + A_Index - 1
            loop 14 {
                low := DarkestPart(pic.Colour(x - 30 + A_Index, y))
                bright += low > 200, top := Max(top, low)
            }
        }
        icons := pic.UnitIcons([x + 15, y0 + 1, x + 30, y0 + 14], [x + 16, y0 + 18, x + 28, y0 + 30], 40)      ; (51 pixels or more, the yellow face of Bulby 20)
        out.Push({ state: bright >= 14 ? "on" : top >= 60 ? "off" : "", equipped: CardChecked(pic, x, y0), element: icons.element, type: icons.type })
    }
    return out
}
; The green check over an equipped card, dark or not. The frame of some cards goes through all the colours: its green has less blue
CardChecked(pic, x, y0) {
    n := 0
    for at in [[18, -4], [20, 0], [22, 2], [24, 2]] {
        c := pic.Colour(x + at[1], y0 + at[2]), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        n += g >= 90 && r >= 0.45 * g && r <= 0.72 * g && b >= 0.23 * g && b <= 0.36 * g
    }
    return n >= 3
}
CountCards(row, state) {
    n := 0
    for card in row
        n += card.state = state
    return n
}
; The card of this unit in the rows where its name was searched: { slot (0 = not equipped), pt, card, y0, alike }, 0 = none. The one of its element,
; then of its damage ("Zombie" also finds "Zombie (Risen)"), else the first one. alike: how many are as good, others: those not equipped
PickCard(row, one) {
    best := 0, most := -1
    for line in [[row.top, CARDS_TOP, true], [row.list, CARDS_LIST, false], [row.top, CARDS_TOP, false]]        ; (nobody equipped: the list may start at the top)
        for i, card in line[1] {
            if (card.state != "on" || card.equipped != line[3])
                continue
            good := 2 * SameElement(card, one) + (one.unit["Type"] = "" || card.type = one.unit["Type"])
            if (good > most)
                most := good, best := { slot: line[3] ? i : 0, pt: [CARDS_X[i], line[2] + 27], card: card, y0: line[2], alike: 1, others: [] }
            else if (good = most)
                best.alike++, best.others.Push({ pt: [CARDS_X[i], line[2] + 27], card: card, y0: line[2] })
        }
    return best
}
; Several units of that name and that element, none equipped: the one of the highest level (the newest ones, Lv. 1, come first in the
; list; user's picture of 01/01/2027, "Armored Crusader": two Lv. 1, then the Lv. 100 one)
HighestLevel(hit) {
    if (hit.slot || !hit.others.Length)
        return hit
    most := CardLevel(hit.pt[1], hit.y0)
    for other in hit.others
        if ((level := CardLevel(other.pt[1], other.y0)) > most)
            most := level, hit.pt := other.pt, hit.card := other.card, hit.y0 := other.y0
    return hit
}
; "Lv. 100" at the top of a card, 0 = not read
CardLevel(x, y0) {
    for times in [4, 3, 5]
        if (RegExMatch(ReadSmall([x - 33, y0 - 3, x + 12, y0 + 12], InkBright, times), "i)[vy]\W*([\dlitoc|]+)", &m)
            && (level := Integer("0" RegExReplace(RegExReplace(m[1], "i)[lit|]", "1"), "i)[oc]", "0"))) && level <= 999)
            return level
    return 0
}
InkBright(c) => (Max(c >> 16 & 255, c >> 8 & 255, c & 255) - 130) * 2
; ("" = a farm, or an element not known yet; "none": no element on the card)
SameElement(card, one) => one.element = "" || card.element = (one.element = "none" ? "" : one.element)

; ---------- Search ----------
SearchHasText(pic := 0) {
    pic := pic || DungeonPicture()
    return ColourLight(pic.Colour(544, 186)) <= 40 && ColourLight(pic.Colour(552, 186)) <= 40 && ColourLight(pic.Colour(548, 186)) >= 180
}
; Something black in the box: letters (the grey text "Search" is brown), or the cursor
SearchTaken() {
    pic := DungeonPicture(), n := 0
    if SearchHasText(pic)
        return true
    loop 12 {
        y := 180 + A_Index
        loop 104
            n += ColourLight(pic.Colour(434 + A_Index, y)) <= 24
    }
    return n >= 5
}
ClearSearch() {
    loop 3 {
        if !SearchHasText()
            return true
        ClickWait(PT_SEARCH_CLEAR[1], PT_SEARCH_CLEAR[2], 250)
    }
    return !SearchHasText()
}

; Writes a name in "Search". Its first letter alone first: outside of the box, letters are keys of the game
WriteSearch(name, gap) {
    why := ""
    loop 4 {
        if !OpenUnitsWindow(&why)                              ; (closed by such a key)
            return false
        if !ClearSearch()
            continue
        ClickWait(PT_UNIT_SEARCH[1], PT_UNIT_SEARCH[2], 200)
        for i, char in StrSplit(name) {
            Send(InStr("!+^#{}", char) ? "{" char "}" : char)
            Sleep(gap)
            if (i = 1 && !WaitUntil(SearchTaken, 1000, 80))
                continue 2
        }
        Sleep(120)
        Send("{Enter}")                                        ; out of the box: the next keys are for the game again
        Sleep(150)
        return true
    }
    return false
}

; Looks for a unit: { slot (0 = not equipped), pt (its card), card }, 0 = not there (why = "") or the window does not answer (why).
; A letter can be lost ("Ob" finds "Cat Shinobi", not "Orb"): without its name on the card, it is written again, slower
SearchUnit(one, &why) {
    why := "", name := NameKey(one.name), plain := dungeonTeam.plain, texts := SearchTexts(one.name), tries := texts.Length, useless := ""
    loop tries {
        text := texts[A_Index]
        if (text = useless && A_Index < tries)                 ; (written right, and nothing has it)
            continue
        if (A_Index = 3 && !ReopenUnits(&why))                 ; (the menu of a card may hide the others)
            return 0
        if !WriteSearch(text, [50, 140, 200, 200, 200][Min(A_Index, 5)]) {
            why := "the search of the units window does not work"
            return 0
        }
        if !(hit := PickCard(row := SearchedCards(one), one)) {
            if (row.done && SearchSays(text))
                useless := text
            continue
        }
        if (text = NameStart(one.name) && StrLen(text) < StrLen(one.name)) {      ; only its start: the name has to be read on the card
            if !(hit := NamedCard(row, one))
                continue
            dungeonTeam.misses[name] := 0, dungeonTeam.found[name] := true, dungeonTeam.typed[name] := text
            return hit
        }
        hit := HighestLevel(hit)
        now := hit.card.element " " hit.card.type
        if (NameSeen(hit.pt[1], hit.y0, one.name) || row.done && SameElement(hit.card, one) && SearchSays(text)) {
            if plain.Has(name)
                plain.Delete(name)
        } else if (plain.Get(name, "") != now) {               ; (the same card a second time: Windows does not read that name)
            plain[name] := now
            if (A_Index < tries || !one.unit["Seen"] || !SameElement(hit.card, one) || one.unit["Type"] != "" && hit.card.type != one.unit["Type"])
                continue
        }
        dungeonTeam.misses[name] := 0, dungeonTeam.found[name] := true
        if (text != one.name)
            dungeonTeam.typed[name] := text
        return hit
    }
    return 0
}
; What is written in the search, try after try: the name, then with a space less or more ("Shadow Girl" is "Shadowgirl" in the game: user's
; page, 01/01/2027), then its start. The one that worked the last time goes first
SearchTexts(name) {
    other := InStr(name, " ") ? StrReplace(name, " ") : RegExReplace(name, "([a-z])([A-Z(#])", "$1 $2"), start := NameStart(name)
    out := [name, name], known := dungeonTeam.typed.Get(NameKey(name), "")
    if (known != "")
        out := [known, known, known]
    if (other != name)
        out.Push(other)
    if (start != name)
        out.Push(start)
    out.Push(name)
    while (out.Length < (dungeonTeam.found.Has(NameKey(name)) ? 5 : 3))
        out.Push(name)
    return out
}
NameStart(name) {
    first := StrSplit(name, " ")[1]
    return StrLen(first) < StrLen(name) && StrLen(first) >= 3 ? first : SubStr(name, 1, 3)
}
; The card with that whole name on it, among all those that the search left
NamedCard(row, one) {
    hit := 0
    for line in [[row.top, CARDS_TOP, true], [row.list, CARDS_LIST, false], [row.top, CARDS_TOP, false]]
        for i, card in line[1] {
            if (card.state != "on" || card.equipped != line[3] || one.unit["Seen"] && !SameElement(card, one) || !NameSeen(CARDS_X[i], line[2], one.name, true))
                continue
            if !hit
                hit := { slot: line[3] ? i : 0, pt: [CARDS_X[i], line[2] + 27], card: card, y0: line[2], alike: 1, others: [] }
            else
                hit.alike++, hit.others.Push({ pt: [CARDS_X[i], line[2] + 27], card: card, y0: line[2] })
        }
    return hit ? HighestLevel(hit) : 0
}

; The two rows of cards once the search is done: the equipped units without that name are dark, or fewer than 6 units are in the
; list; the same twice; and the name of the unit on the card (not always read: 1.5 s is enough for the list to follow the text)
SearchedCards(one) {
    last := "", since := A_TickCount
    loop {
        pic := DungeonPicture(), row := { top: CardRow(pic, CARDS_X, CARDS_TOP), list: CardRow(pic, CARDS_X, CARDS_LIST) }, mark := ""
        for card in row.top
            mark .= card.state card.element card.type ","
        for card in row.list
            mark .= card.state card.element card.type ","
        alone := row.top[1].state = "on" && !row.top[1].equipped && CountCards(row.top, "on") < 6 && !CountCards(row.list, "on")      ; (nobody equipped: what is found starts at the top)
        done := alone || CountCards(row.top, "off") || CountCards(row.top, "on") <= 1 && CountCards(row.list, "on") < 6
        if (A_TickCount - since > 2500 || done && mark = last && (A_TickCount - since > 1500 || SearchedName(row, one))) {
            row.done := done && mark = last
            return row
        }
        last := mark
        Sleep(130)
    }
}
SearchedName(row, one) => (hit := PickCard(row, one)) && SameElement(hit.card, one) && NameSeen(hit.pt[1], hit.y0, one.name)

; Is it the name written in the search box, each letter of it? (a name on two lines, "Armored Crusader (Noble)", is too small on its card)
SearchSays(name) {
    for times in [3, 2]
        if (RoughName(ReadSmall([431, 177, 542, 197], InkDark, times)) = RoughName(name))
            return true
    return false
}
InkDark(c) => (150 - Max(c >> 16 & 255, c >> 8 & 255, c & 255)) * 2

; Is it that name, at the bottom of this card? Small letters: Windows takes some for others that look the same
NameSeen(x, y0, name, whole := false) {
    for times in [4, 3, 5]
        if NameLike(ReadSmall([x - 36, y0 + 45, x + 38, y0 + 62], InkWhite, times), name, whole)
            return true
    return false
}
; The name is in the text read, from the start of a word ("Remi S" is not in "Fire Fist"), or the text read is a part of the name (a long one,
; on two lines)
NameLike(said, name, whole := false) {
    words := StrSplit(Trim(RegExReplace(said, "\s+", " ")), " "), said := RoughName(said), name := RoughName(name)
    most(part) => StrLen(part) // 5 + (StrLen(part) >= 8)
    if (name = "")
        return false
    if (StrLen(name) < 4) {                                    ; a short one: each letter right
        for word in words
            if (SubStr(RoughName(word), 1, StrLen(name)) = name)
                return true
        return said = name
    }
    while words.Length {
        if (PartWrong(name, RoughName(JoinList(words, " ")), true) <= most(name))
            return true
        words.RemoveAt(1)
    }
    return !whole && StrLen(said) >= 6 && PartWrong(said, name) <= most(said)
}
; "Magician" is read "Hogicion", "Bulby" "Outby", "Elyssia" "Etyssio"
RoughName(text) {
    text := StrLower(text), out := ""
    for char in StrSplit(text)
        out .= InStr("a04öäåòóôõàáâã", char) ? "o" : InStr("l1|", char) ? "t" : char = "9" ? "g" : char
    return RegExReplace(out, "[^a-z0-9]")
}
; How many letters are wrong in the place of this text that looks the most like part. first: only at the start of the text
PartWrong(part, whole, first := false) {
    row := []
    loop StrLen(whole) + 1
        row.Push(first ? A_Index - 1 : 0)
    for i, a in StrSplit(part) {
        before := row[1], row[1] := i
        for j, b in StrSplit(whole)
            up := row[j + 1], row[j + 1] := Min(up + 1, row[j] + 1, before + (a != b)), before := up
    }
    return Min(row*)
}

; ---------- Equip ----------
; "Select an equipped Unit to replace:" its red X, and a card
SwapWindowOpen() {
    pic := DungeonPicture()
    red(x, y) => ((c := pic.Colour(x, y)) >> 16 & 0xFF) >= 200 && (c >> 8 & 0xFF) <= 60 && (c & 0xFF) <= 60
    return red(618, 228) && red(642, 228) && !red(630, 228) && CountCards(CardRow(pic, SWAP_X, CARDS_SWAP), "on") > 0
}
CloseSwapWindow() {
    loop 3 {
        if !SwapWindowOpen()
            return true
        ClickWait(PT_SWAP_CLOSE[1], PT_SWAP_CLOSE[2], 500)
    }
    return !SwapWindowOpen()
}
; Where it is equipped now (its name is still in the search box), 0 = not yet, or the search is not shown yet. Not the slots of at: the
; other units of the team ("Zombie" is in "Zombie (Risen)")
EquippedAt(one, at) {
    pic := DungeonPicture(), row := CardRow(pic, CARDS_X, CARDS_TOP)
    if (!SearchHasText(pic) || !CountCards(row, "off") && CountCards(row, "on") > 2)
        return 0
    for slot, card in row
        if (card.state = "on" && card.equipped && SameElement(card, one) && !AlreadyInArray(at, slot))
            return slot
    return 0
}

; The menu of a card ("Equip", "Fuse", "Feed", "View"), by the colour of its buttons. pt: where "Equip" was read. "equip" = "Equip" is still there,
; "open" = the menu without it, "" = no menu. As long as it is open, the other cards are dark and two of them are under it (captures of 01/01/2027)
CardMenuShown(pt) {
    pic := DungeonPicture()
    Near(dy, r, g, b) {
        c := pic.Colour(pt[1] - 52, pt[2] + dy)
        return Abs((c >> 16 & 0xFF) - r) <= 45 && Abs((c >> 8 & 0xFF) - g) <= 45 && Abs((c & 0xFF) - b) <= 45
    }
    for dy in [0, -3, 3]                                       ; (the words are not always read at the same height)
        if (Near(24 + dy, 133, 29, 219) && Near(49 + dy, 219, 47, 219) && Near(73 + dy, 219, 157, 15))
            return Near(dy, 45, 169, 15) ? "equip" : "open"
    return ""
}
; "Equip" is not there any more, for more than a second: the unit went to a free slot
EquipGone(pt, &gone) {
    if (CardMenuShown(pt) = "equip")
        gone := 0
    else
        gone := gone || A_TickCount
    return gone && A_TickCount - gone > 1200
}
; A click on the unit chosen closes it (user, 01/01/2027). It is the only card that is not dark
CloseCardMenu(pt, &why) {
    CloseSwapWindow()
    loop 3 {
        if (CardMenuShown(pt) = "")
            return true
        if !(card := CardChosen())
            break
        ClickWait(card[1], card[2], 300)
    }
    return CardMenuShown(pt) = "" || ReopenUnits(&why)
}
CardChosen() {
    pic := DungeonPicture(), at := 0, n := 0
    for y0 in [CARDS_TOP, CARDS_LIST]
        for i, card in CardRow(pic, CARDS_X, y0)
            if (card.state = "on")
                at := [CARDS_X[i], y0 + 27], n++
    return n = 1 ? at : 0
}
; Closed and opened again: no menu is left over the cards
ReopenUnits(&why) {
    CloseSwapWindow(), CloseTeamWindows()
    return OpenUnitsWindow(&why)
}

; Takes a unit of the list (found: just searched) and puts it in that slot, in the place of the one that is there: its slot, 0 = not done.
; there: it was equipped before any click; with 0, the window does not answer
EquipUnit(one, slot, at, &there, &why, found := 0) {
    there := false, clicked := false
    loop 4 {
        if (A_Index > 1 || !found)
            found := SearchUnit(one, &why)
        if !found {
            there := why != "", why := why = "" ? one.name " is not in the list any more" : why
            return 0
        }
        if found.slot {
            there := !clicked
            return found.slot
        }
        ClickPoint(found.pt)
        pt := now := 0
        if !WaitUntil(() => pt := FindWords("Equip", UNITS_ZONE), 3000, 200) {
            why := "the Equip button of " one.name " was not found", SaveDebugCapture("DungeonEquip", , true)
            if !ReopenUnits(&why)                              ; (a menu may be open, over the cards)
                return 0
            continue
        }
        ClickPoint(pt), gone := 0
        if !WaitUntil(() => SwapWindowOpen() || EquippedAt(one, at) || EquipGone(pt, &gone), 3000, 150) {
            why := one.name ": nothing after Equip", SaveDebugCapture("DungeonEquip", , true)
            if !CloseCardMenu(pt, &why)
                return 0
            continue
        }
        clicked := true
        loop 3 {
            if !SwapWindowOpen()
                break
            Sleep(250)
            ClickPoint([SWAP_X[slot], CARDS_SWAP + 27])        ; it only opens when no slot is free: its cards are the 6 slots
            WaitUntil(() => !SwapWindowOpen(), 1500, 150)
        }
        WaitUntil(() => (now := EquippedAt(one, at)) || CardMenuShown(pt) != "", 1500, 150)
        if !CloseCardMenu(pt, &why)                            ; (always: the next search needs all the cards)
            return 0
        if WaitUntil(() => now := EquippedAt(one, at), 2000, 150)
            return now
        why := one.name " was not seen in its slot"            ; (looked for once more)
    }
    return 0
}

UnequipAll(&why) {
    ClearSearch()
    AddToLog("Dungeon team: Unequip All, the team changes")    ; always clicked, even when nobody seems equipped (user 01/01/2027)
    loop 4 {
        ClickPoint(PT_UNEQUIP_ALL)
        if (WaitUntil(AllOut, 2500, 200) || A_Index > 1 && NobodyEquipped() && NobodyEquipped())
            return NoNames()
    }
    why := "Unequip All did nothing"
    return false
}
; The window shows cards, none of them equipped, and the bar at the bottom is empty
AllOut() {
    if (!NobodyEquipped() || !CountCards(CardRow(DungeonPicture(), CARDS_X, CARDS_TOP), "on") && !CountCards(CardRow(DungeonPicture(), CARDS_X, CARDS_LIST), "on"))
        return false
    for unit in DungeonPicture().Units()
        if (unit.type != "" || unit.element != "")
            return false
    return true
}
NoNames() {
    dungeonTeam.filled := false
    dungeonTeam.names := ["", "", "", "", "", ""]
    global teamLoaded := 0
    return true
}
NobodyEquipped() {
    for card in CardRow(DungeonPicture(), CARDS_X, CARDS_TOP)
        if card.equipped
            return false
    return true
}

; ---------- Limit Break ----------
; Each Limit Broken unit equipped gives +5 % damage to all, also in a slot that is locked (user 01/01/2027: "3 unités, 15%, si tu en as 6, 30%").
; The slots that the team leaves get any Limit Broken unit: it is not placed, it is only there for that. The game's filter shows them: the
; funnel, its list down to the end, "Limit Broken". It stays on when the window is closed: always taken away with "Clear"
global PT_FILTER       := [593, 188]                       ; the funnel: white when a filter is on
global PT_FILTER_LIST  := [719, 340]                       ; the mouse has to be over the list to scroll it
global PT_LIMIT_BROKEN := [692, 367]                       ; the list at its end
global PT_FILTER_CLEAR := [719, 411]
global PT_FILTER_CLOSE := [779, 247]
global FILL_TIME       := 40000                            ; ms at most for these slots

; { open: the window of the filters, on: a filter is used, button: "Limit Broken", "lit", "off", "" = not there (the list is not at its end) }
FilterSeen() {
    pic := DungeonPicture(), button := ""
    Like(x, y, rgb) => !ColourFar(pic.Colour(x, y), rgb)
    White(x, y) => DarkestPart(pic.Colour(x, y)) >= 225
    open := Like(771, 247, 0xF80A14) && Like(787, 247, 0xF80B14) && White(779, 247)
    if (open && Like(672, 367, 0xCF4FF1) && Like(712, 367, 0xCF4FF1))
        button := "lit"
    else if (open && Like(672, 367, 0x3E1848) && Like(712, 367, 0x3E1848) && !Like(672, 367, 0x232323))
        button := "off"
    return { open: open, on: White(593, 184) && White(593, 190) && White(593, 193) || open && Like(699, 405, 0xFFEE00) && Like(739, 405, 0xFFEE00), button: button }
}

; Only the Limit Broken units in the list. true = done
LimitBrokenOnly() {
    loop 3 {
        now := FilterSeen()
        if (now.button = "lit")
            return true
        if !now.open {
            ClickPoint(PT_FILTER)
            if !WaitUntil(() => FilterSeen().open, 1500, 100)
                continue
            Sleep(200)
        }
        loop 3 {
            WheelAt(PT_FILTER_LIST, "Down", 4)                 ; (4 are enough: user's pictures)
            if (FilterSeen().button != "")
                break
        }
        if (FilterSeen().button = "off")
            ClickPoint(PT_LIMIT_BROKEN)
        if WaitUntil(() => FilterSeen().button = "lit", 1500, 100) {
            Sleep(400)                                         ; (the list follows)
            return true
        }
    }
    return false
}
; No filter any more, its window closed
FilterAway() {
    loop 4 {
        now := FilterSeen()
        if (!now.on && !now.open)
            return true
        if (now.on && !now.open) {
            ClickPoint(PT_FILTER)
            WaitUntil(() => FilterSeen().open, 1500, 100)
            continue
        }
        if now.on {
            ClickPoint(PT_FILTER_CLEAR)
            if !WaitUntil(() => !FilterSeen().on, 1500, 100)
                continue
        }
        ClickPoint(PT_FILTER_CLOSE)
        WaitUntil(() => !FilterSeen().open, 1500, 100)
    }
    if !FilterSeen().on
        return true
    SaveDebugCapture("DungeonFilter", , true)
    AddToLog("Dungeon team: the filter of the units window is still on")
    return false
}

; Is the unit of this card Limit Broken? Its level is written in all colours, all of them pale; in plain yellow without it (the counter beside the
; units, "x3", said the same on 15 captures of both accounts). "" = not seen
CardBroken(x, y0) {
    pic := DungeonPicture(), dots := [], top := yellow := pale := 0
    loop 11 {
        y := y0 + A_Index - 1
        loop 23 {
            c := pic.Colour(x - 21 + A_Index, y), dots.Push(c), top := Max(top, ColourLight(c))
        }
    }
    if (top < 200)
        return ""
    for c in dots {
        if ((high := ColourLight(c)) < 0.85 * top || (low := DarkestPart(c)) >= 0.88 * high)
            continue
        if ((c >> 16 & 0xFF) = high && (c >> 8 & 0xFF) >= 0.7 * high && (c >> 8 & 0xFF) <= 0.9 * high && (c & 0xFF) <= 0.4 * high)
            yellow++
        else if (low >= 0.4 * high)
            pale++
    }
    return yellow >= 6 ? false : pale >= 25 ? true : ""
}

; Once the team is equipped: which of its units are not Limit Broken (told once), then the slots left
FillWithLimitBreaks(team, at) {
    dungeonTeam.filled := true, latest := A_TickCount + FILL_TIME, weak := [], added := skip := 0, why := "", end := ""
    if !ClearSearch()
        return
    Sleep(200)
    Equipped() {
        n := 0
        for card in CardRow(DungeonPicture(), CARDS_X, CARDS_TOP)
            n += card.equipped
        return n
    }
    for place, one in team
        if (one && at[place] && !dungeonTeam.weak.Has(NameKey(one.name)) && (broken := CardBroken(CARDS_X[at[place]], CARDS_TOP)) != "" && !broken)
            dungeonTeam.weak[NameKey(one.name)] := true, weak.Push(one.name)
    if weak.Length
        SendAlert("Dungeon team: not Limit Broken: " JoinList(weak) " (5 % less damage each).", true)
    free := 6 - Equipped()
    while (added < free && A_Index <= 8) {
        if (A_TickCount > latest) {
            end := "too long"
            break
        }
        if !LimitBrokenOnly() {
            end := "the filter 'Limit Broken' was not found", SaveDebugCapture("DungeonFilter", , true)
            break
        }
        before := Equipped(), x := 0
        for i, card in CardRow(DungeonPicture(), CARDS_X, CARDS_LIST)
            if (i > skip && card.state = "on" && !card.equipped && CardBroken(CARDS_X[i], CARDS_LIST)) {
                x := CARDS_X[i]
                break
            }
        if !x {
            end := "no other Limit Broken unit" (AppConfig.DungeonTab = "" || dungeonTeam.tabTold ? "" : " in the tab " AppConfig.DungeonTab)
            break
        }
        ClickPoint([x, CARDS_LIST + 27]), pt := 0
        if !WaitUntil(() => pt := FindWords("Equip", UNITS_ZONE), 3000, 200) {
            skip++
            if !ReopenUnits(&why)                              ; (a menu may be open, over the cards)
                break
            continue
        }
        ClickPoint(pt), gone := 0
        done := WaitUntil(() => SwapWindowOpen() || Equipped() > before || EquipGone(pt, &gone), 3000, 150)
        if SwapWindowOpen() {                                  ; no slot is free: the units of the team stay
            CloseSwapWindow(), CloseCardMenu(pt, &why)
            break
        }
        done ? added++ : skip++
        if !CloseCardMenu(pt, &why)
            break
    }
    FilterAway()
    if (added || end != "" || why != "")
        AddToLog("Dungeon team: " added " Limit Broken " (added = 1 ? "unit" : "units") " in the slots left" (end why = "" ? "" : ": " (end != "" ? end : why)))
}
