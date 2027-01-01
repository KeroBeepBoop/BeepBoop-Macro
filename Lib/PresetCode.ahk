; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/PresetCode.ahk - a preset as a very short code (22/12/2026, user: "the old
; code was huge, I want a really tiny one")
; ==============================================================================
; Preset menu ("•••"): Copy code / Paste code, such as BB7kQ2mZx9RtW4a. In it:
; the activity, the 6 unit slots, the upgrade settings, and the options that
; this activity uses (Stadium, Survival, Dungeon, Play options, wave to leave an
; infinite at, card order of the Summer Event). Not in it: Discord, keybinds, chat, detection, map setups
; (Maps tab) and in-game team: pasting makes a new preset that takes them from
; the preset shown (in-game team: none, party: Off).
;
; Why it is short: every value takes the room of its number of choices, not a
; whole character, and the usual choice takes less room than the others (the
; whole preset is one big number, "arithmetic coding"). It is written in base
; 58 (no 0 O I l, nothing Discord changes), after "BB". A check value finds a
; missing or changed character. About 14 to 18 characters; a Summer Event with
; its own card order up to 60.
;
; Codes already shared must stay readable:
; - CODE_ tables: new names at the END only, never moved nor removed (CODE_CARDS
;   too, wherever the new card is in the default order);
; - PresetCodeWalk: a new setting at its END only, 0 = as before;
; - else change CODE_SEED (the old codes are refused then).
; ==============================================================================

#Requires AutoHotkey v2.0

global CODE_SEED  := 1
global CODE_CHECK := 1021              ; check value: 1 wrong code in 1021 is not seen
global CODE_CHARS := "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

global CODE_ACTIVITIES := ["Dungeon",
    "Dungeon Throne Legend Stage 1-2-3", "Dungeon Throne Legend Stage 1", "Dungeon Throne Legend Stage 2", "Dungeon Throne Legend Stage 3",
    "Magic Hills Legend Stage 1-2-3", "Magic Hills Legend Stage 1", "Magic Hills Legend Stage 2", "Magic Hills Legend Stage 3",
    "Planet Greenie Infinite", "Walled City Infinite", "Snowy Town Infinite", "Sand Village Infinite", "Navy Bay Infinite",
    "Fiend City Infinite", "Spirit World Infinite", "Ant Kingdom Infinite", "Magic Town Infinite", "Haunted Academy Infinite",
    "Magic Hills Infinite", "Space Center Infinite", "Alien Spaceship Infinite", "Fabled Kingdom Infinite", "Ruined City Infinite",
    "Puppet Island Infinite", "Virtual Dungeon Infinite", "Snowy Kingdom Infinite", "Dungeon Throne Infinite", "Mountain Temple Infinite",
    "Rain Village Infinite", "Shibuya District Infinite",
    "Sacred Planet Act4", "Ruined City (The Menace)", "Infinity Castle",
    "Misty Village - Day", "Misty Village - Night", "Misty Village - Blood Moon", "Misty Tower",
    "Stadium Climb", "Stadium Fight", "Stadium Survival", "Summer Event",
    "Shibuya Portal", "Deception Portal", "Cursed Womb", "Artifacts", "Artifacts2",
    ; 26/12/2026: every Legend Stage and raid
    "Spirit Invasion Legend Stage 1-2-3-4-5-6", "Spirit Invasion Legend Stage 1", "Spirit Invasion Legend Stage 2", "Spirit Invasion Legend Stage 3", "Spirit Invasion Legend Stage 4", "Spirit Invasion Legend Stage 5", "Spirit Invasion Legend Stage 6",
    "Space Center Legend Stage 1-2-3", "Space Center Legend Stage 1", "Space Center Legend Stage 2", "Space Center Legend Stage 3",
    "Fabled Kingdom (Generals) Legend Stage 1-2-3", "Fabled Kingdom (Generals) Legend Stage 1", "Fabled Kingdom (Generals) Legend Stage 2", "Fabled Kingdom (Generals) Legend Stage 3",
    "Ruined City (Midnight) Legend Stage 1-2-3-4-5-6", "Ruined City (Midnight) Legend Stage 1", "Ruined City (Midnight) Legend Stage 2", "Ruined City (Midnight) Legend Stage 3", "Ruined City (Midnight) Legend Stage 4", "Ruined City (Midnight) Legend Stage 5", "Ruined City (Midnight) Legend Stage 6",
    "Virtual Dungeon (Bosses) Legend Stage 1-2-3", "Virtual Dungeon (Bosses) Legend Stage 1", "Virtual Dungeon (Bosses) Legend Stage 2", "Virtual Dungeon (Bosses) Legend Stage 3",
    "Rain Village Legend Stage 1-2-3", "Rain Village Legend Stage 1", "Rain Village Legend Stage 2", "Rain Village Legend Stage 3",
    "Ant Kingdom (Midnight)",
    "Sacred Planet Act1", "Sacred Planet Act2", "Sacred Planet Act3", "Sacred Planet Act5",
    "Strange Town Act1", "Strange Town Act2", "Strange Town Act3", "Strange Town Act4", "Strange Town Act5",
    "Cursed Festival Act1", "Cursed Festival Act2", "Cursed Festival Act3", "Cursed Festival Act4", "Cursed Festival Act5",
    "Future City (Tyrant's Invasion) Act1", "Future City (Tyrant's Invasion) Act2", "Future City (Tyrant's Invasion) Act3", "Future City (Tyrant's Invasion) Act4", "Future City (Tyrant's Invasion) Act5",
    "Storm Hideout Act1", "Storm Hideout Act2", "Storm Hideout Act3", "Storm Hideout Act4", "Storm Hideout Act5",
    "Future City",
    "Nightmare Train",
    "Sand Village",
    ; 29/12/2026: more portals
    "Noble Portal", "Eclipse Portal", "Puppet Portal", "Demon Leader's Portal",
    "Explosion Mage's Portal", "Restriction Portal", "Divine Treasure Portal", "Sky Portal"]
global CODE_ROLES      := ["Other", "Farm", "Rukia", "Megumi", "Hill", "Fat", "Auto", "Enel", "Buffer", "Megumin", "Misty", "Vego", "Carrot", "Magician", "Griffin", "Chrollo"]      ; full: 16 at most (c.Pick(…, 16)), one more needs another CODE_SEED
global CODE_STEAL      := ["None", "1", "2", "3", "4", "5", "6"]
global CODE_TARGETS    := ["First", "Flying", "Strongest", "Closest", "Last", "Farthest", "Weakest", "Shields", "Spitters", "Bombers", "Wall Breakers"]
global CODE_FORMS      := ["Atk", "Boss", "Def"]
global CODE_ADAPT      := ["Divine Wings", "Heavenly Force", "AdaptedSlash"]
; the default of 22/12/2026 first (costs nothing at the end of a code)
global CODE_UNITS_AT   := ["Path entry", "Middle circle", "Deep in the path"]
global CODE_HOST_KEYS  := ["Use first", "Never"]
global CODE_NO_KEYS    := ["Join Players", "Stadium Fight"]
global CODE_BOOSTS     := ["Best wave", "Never"]
; the dungeon of 31/12/2026
global CODE_ROOMS      := ["Battle", "Treasure", "Key", "Shop", "Vault", "RareChest", "Cursed", "Shrine", "Secret", "Star", "Lotus", "Forge"]     ; 16 at most
global CODE_CURSES     := ["Mage", "Undeath", "Resolve", "Blindness", "Adaptation", "Pallidification", "Eruption", "Banishment", "Exhaustion", "Isolation", "Rift", "Regen", "Flying", "Wind", "Vitality", "Poverty"]     ; 16 at most: full
; 01/01/2027: the treasures in the order of a code (new ones at the end only), for which ones a Shrine is accepted (8 at most)
global CODE_TREASURES  := ["Philosopher's Stone", "Jackpot Token", "Pop Slingshot", "Heaven's Disc", "Lucky Cat", "Inverted Spear", "Wish Plush", "Omamori",
    "Warlord's Wheel", "Engine Boots", "Bloodcurdling Katana", "Great Tomb Ring", "Mist Katana", "Wisteria Stinger", "Mana Staff", "Golden Fruit", "Hidden Treasure",
    "Mage Coat", "Kusarigama", "Ninja Headband", "Spirit Bow", "Elf Staff", "Gas Canister", "Burning Horn", "Yumi", "Haori", "Kunai", "Shuriken", "Stolen Page", "Dragonslayer",
    "Operating Room", "Kanabo", "Power Scouter", "Ignition Gloves", "Devil Chainsaw", "Katana", "Grimoire", "Ice Lily", "Freezing Rapier"]
global CODE_SHRINES    := ["Pallidification", "Eruption", "Banishment", "Exhaustion", "Rift", "Vitality"]
global CODE_DEALS      := ["Any treasure", "Top 3", "Top 5", "Top 10", "Top 15"]
global CODE_CARDS      := StrSplit("random_curses2 shield3 speed3 health3 regen3 explosive3 resistant3 spellproof3 plated3 doomsday whiteout "
    . "phoenix cyclone arcane_storm tsunami torrent supercell haboob random_curses1 shield2 speed2 health2 "
    . "regen2 explosive2 resistant2 spellproof2 plated2 starforged cosmic_rays scorch heatwave hailstorm "
    . "permafrost gale crosswind mana_shield arcane_ward rising_tide washout tidal_surge flash_flood squall "
    . "thunderhead sand_armor dust_devil shield1 speed1 health1 regen1 explosive1 resistant1 spellproof1 plated1 "
    . "yen3 yen2 yen1 random_blessings2 random_blessings1 double_attack double_range attack3 attack2 range3 "
    . "range2 eye_of_storm boss_damage2 cooldown3 cooldown2 leyline cooldown1 active_cooldown2 active_cooldown1 "
    . "attack1 range1 boss_damage1 firebreak frostbite low_tide mud grounded cinders ice_breaker kite_strings "
    . "mana_surge dispel clear_skies lightning_rod conductor sandblast bonfire stardust salvage rain_barrel "
    . "buried_treasure wishing_star", " ")

; ==============================================================================
; Settings <-> values
; ==============================================================================
; Writes the values (coding) or reads them (decoding): Num() returns the value
; in both cases, so PresetCodeWalk is the only description of the format.
;   Num(value, count, first, rest)   0 to count-1; the value 0 is counted as
;       "first" when each other one is counted as "rest": the usual value takes
;       less room (Flag(on, 7): 0.2 bit when off, 3 bits when on).
class PresetCodeWriter {
    values := []
    Num(value, count, first := 1, rest := 1) {
        if (value < 0 || value >= count)
            throw Error("This preset has a value that cannot be written in a code.")
        this.values.Push({ from: value ? first + (value - 1) * rest : 0, room: value ? rest : first, all: first + (count - 1) * rest })
        return value
    }
    Flag(on, first := 1, rest := 1) => this.Num(on ? 1 : 0, 2, first, rest) = 1
    Pick(text, table, count, first := 1) {
        for i, name in table
            if (name = text)
                return table[this.Num(i - 1, count, first) + 1]
        throw Error('"' text '" cannot be written in a code.')
    }
}

class PresetCodeReader {
    __New(digits) => this.digits := digits
    Num(value, count, first := 1, rest := 1) {
        at := CodeDivide(this.digits, first + (count - 1) * rest)
        value := at < first ? 0 : (at - first) // rest + 1
        CodeMultiply(this.digits, value ? rest : first, value ? Mod(at - first, rest) : at)
        return value
    }
    Flag(on, first := 1, rest := 1) => this.Num(0, 2, first, rest) = 1
    Pick(text, table, count, first := 1) {
        i := this.Num(0, count, first) + 1
        if (i > table.Length)
            throw Error(CODE_NEWER)
        return table[i]
    }
}
global CODE_NEWER := "This code was made with a newer version of the macro: update yours."

; c: writer or reader; cfg: settings (CodeSettings), changed in place
PresetCodeWalk(c, cfg) {
    static NEW := Map("Enabled", false, "Option", "Other", "Count", 3, "MaxUpgrade", "max", "Target", "First")
    cfg.Mode := c.Pick(cfg.Mode, CODE_ACTIVITIES, 128)

    ; --- Unit slots (off: nothing but that) ---
    capped := false, roles := Map()
    for u in cfg.Units {
        capped := capped || (u["Enabled"] && u["MaxUpgrade"] != "max")
        if c.Flag(!u["Enabled"], 6) {
            for key, value in NEW
                u[key] := value
            continue
        }
        u["Enabled"] := true
        u["Count"] := c.Num(Min(Max(u["Count"], 1), 8) - 1, 8) + 1
        u["Option"] := c.Pick(u["Option"], CODE_ROLES, 16, 8)
        u["Target"] := c.Pick(u["Target"], CODE_TARGETS, 16, 30)
        roles[u["Option"]] := true
    }

    ; --- Upgrades ---
    cfg.PriorityUpgrade := !c.Flag(!cfg.PriorityUpgrade, 3)
    order := cfg.PriorityUpgrade ? cfg.UpgradeOrder : [1, 2, 3, 4, 5, 6]
    if cfg.PriorityUpgrade {                     ; 0: 1 to 6, 1: each slot once, 2: any
        rank := CodeOrderRank(order)
        switch c.Num(rank = 0 ? 0 : rank > 0 ? 1 : 2, 3, 2) {
            case 0: order := [1, 2, 3, 4, 5, 6]
            case 1: order := CodeOrderFrom(c.Num(rank, 720))
            case 2:
                loop 6
                    order[A_Index] := c.Num(order[A_Index] - 1, 6) + 1
        }
    }
    cfg.UpgradeOrder := order
    cfg.UpgradeEqually := !c.Flag(!cfg.UpgradeEqually, 3)
    capped := c.Flag(capped, 3)
    for u in cfg.Units {
        if u["Enabled"]
            u["MaxUpgrade"] := (capped && (n := c.Num(u["MaxUpgrade"] = "max" ? 0 : Integer(u["MaxUpgrade"]), 10, 4))) ? String(n) : "max"
    }
    cfg.FarmsApart := !c.Flag(!cfg.FarmsApart, 3)

    ; --- Units with settings of their own (else: the ones of the preset shown) ---
    if roles.Has("Megumi") {
        cfg.MegumiForm := c.Pick(cfg.MegumiForm, CODE_FORMS, 4)
        loop 3
            cfg.MegumiAdapt%A_Index% := c.Pick(cfg.MegumiAdapt%A_Index%, CODE_ADAPT, 4)
    }
    if roles.Has("Buffer")
        cfg.BuffCurse := CodeCurse(c, cfg.BuffCurse)

    ; --- Main tab ---
    cfg.AutoAbility  := !c.Flag(!cfg.AutoAbility, 7)
    cfg.DoQuests     := c.Flag(cfg.DoQuests, 3)
    cfg.DoChallenges := c.Flag(cfg.DoChallenges, 3)

    ; --- Options of the activity ---
    played := [cfg.Mode]
    if (cfg.Mode = "Dungeon") {
        cfg.ReplayDungeon := !c.Flag(!cfg.ReplayDungeon, 3)
        cfg.BuyKeys       := c.Flag(cfg.BuyKeys, 3)
        cfg.StopAt2HP     := !c.Flag(!cfg.StopAt2HP, 3)
        usual := "Shibuya Portal"
        for key in ["NoKeysMap", "StopAt2HPMap"] {   ; the second one: often the same as the first
            usual := cfg.%key% := c.Flag(cfg.%key% != usual, 3) ? c.Pick(cfg.%key%, CODE_ACTIVITIES, 128) : usual
            if (usual != played[played.Length])
                played.Push(usual)
        }
        CodeOldDungeon(c)
    }
    for mode in played {
        if IsStadiumMode(mode)
            cfg.StadiumUnitsAt := c.Pick(cfg.StadiumUnitsAt, CODE_UNITS_AT, 8, 5)
        if (mode = STADIUM_SURVIVAL) {
            cfg.SurvivalHostKeys  := c.Pick(cfg.SurvivalHostKeys, CODE_HOST_KEYS, 4, 3)
            cfg.SurvivalNoKeys    := c.Pick(cfg.SurvivalNoKeys, CODE_NO_KEYS, 4, 3)
            cfg.SurvivalWaitFull  := !c.Flag(!cfg.SurvivalWaitFull, 3)
            cfg.SurvivalBoosts    := c.Pick(cfg.SurvivalBoosts, CODE_BOOSTS, 4, 3)
            cfg.SurvivalSearchSec := c.Flag(cfg.SurvivalSearchSec != 60, 7) ? c.Num(Min(Max(cfg.SurvivalSearchSec, 0), 3600), 3601) : 60
        }
        for item in PlayItemsOf(mode) {          ; Matchmaking / Replay: 1 = not as by default
            mm := PlayDefaults("mm")[item[1]]
            cfg.Matchmaking[item[1]] := c.Flag(cfg.Matchmaking[item[1]] != mm, 3) ? !mm : mm
            cfg.Replay[item[1]] := !c.Flag(!cfg.Replay[item[1]], 7)
        }
        if (mode = "Summer Event")
            CodeCards(c, cfg)
    }
    for mode in played                           ; after everything else: 0 (an older code) = on
        if IsStadiumMode(mode) {
            cfg.StadiumTimeStop := !c.Flag(!cfg.StadiumTimeStop, 7)
            break
        }
    if RegExMatch(cfg.Mode, " Infinite$")        ; the same: 0 (an older code) = left at wave 40
        CodeLeaveWave(c, cfg, "InfiniteLeave")
    for mode in played                           ; the same: 0 (an older code) = on
        if (mode = STADIUM_SURVIVAL) {
            cfg.SurvivalBuyCandy := !c.Flag(!cfg.SurvivalBuyCandy, 7)
            break
        }
    buffers := 0
    for u in cfg.Units
        buffers += u["Enabled"] && u["Option"] = "Buffer"
    if (buffers >= 2)                            ; the same: 0 (an older code) = the curse of the first one
        cfg.BuffCurse2 := c.Flag(Round(cfg.BuffCurse2, 2) != Round(cfg.BuffCurse, 2), 2) ? CodeCurse(c, cfg.BuffCurse2) : cfg.BuffCurse
    if roles.Has("Chrollo")                      ; (no older code has him)
        cfg.ChrolloSlot := c.Pick(cfg.ChrolloSlot, CODE_STEAL, 8)
    for mode in played                           ; the same: 0 (an older code) = on
        if (mode = STADIUM_CLIMB) {
            cfg.StadiumBuyUpgrades := !c.Flag(!cfg.StadiumBuyUpgrades, 7)
            break
        }
    if PORTALS.Has(cfg.Mode) {                   ; the same: 0 (an older code) = the Infinite that gives it
        cfg.PortalUsual := !c.Flag(!cfg.PortalUsual, 7)
        if !cfg.PortalUsual
            cfg.PortalNoneMap := c.Pick(cfg.PortalNoneMap, CODE_ACTIVITIES, 128)
    }
    if (cfg.Mode = "Sky Portal") {               ; the tiers left out, 0 = none
        out := 0
        for i, tier in SKY_TIERS
            out += cfg.SkyTiers["T" tier] ? 0 : 1 << (i - 1)
        out := c.Num(out, 1024)
        for i, tier in SKY_TIERS
            cfg.SkyTiers["T" tier] := !(out >> (i - 1) & 1)
    }
    if PORTALS.Has(cfg.Mode)                     ; the same: 0 (an older code) = its infinite left at wave 40
        CodeLeaveWave(c, cfg, "PortalLeave")
    if (cfg.Mode = "Dungeon") {                  ; the same: 0 (an older code) = the defaults of the new dungeon
        static asNew := DefaultConfig()
        CodeBoxes(c, cfg.DungeonRooms, asNew.DungeonRooms, CODE_ROOMS)
        CodeBoxes(c, boxes := CurseBoxes(cfg), CurseBoxes(asNew), CODE_CURSES)
        CodeUsual(c, 100, 100, 1000), CodeUsual(c, 2, 2, 7)          ; before 01/01/2027: the hardest difficulty, the banned units
        most := Min(cfg.DungeonMaxCurses, 99), cfg.DungeonMaxCurses := CodeUsual(c, most, 3, 10)     ; 9 at most here, the rest at the end
        CodeRoomOrder(c, cfg)
        for curse, on in boxes                   ; the same: 0 (an older code) = its box was ticked: whatever the treasure is
            if !AlreadyInArray(CODE_SHRINES, curse)
                cfg.DungeonCurses[curse] := on
        for curse in CODE_SHRINES
            cfg.DungeonShrines[curse] := boxes[curse] ? c.Pick(cfg.DungeonShrines[curse] = "Never" ? CODE_DEALS[1] : cfg.DungeonShrines[curse], CODE_DEALS, 8) : "Never"
        CodeTreasures(c, cfg)
        if c.Flag(most > 9, 15)                  ; the same: 0 (an older code) = 9 curses at most, the box had one digit
            cfg.DungeonMaxCurses := 10 + c.Num(most - 10, 90)
        cfg.DungeonCurses["Locks"] := !c.Flag(!cfg.DungeonCurses["Locks"], 7)       ; the same: 0 (an older code) = accepted
    }
}

; The curses accepted, each one with its box: a code knows them like that since 31/12/2026. In a Shrine: accepted for some treasures at least
CurseBoxes(cfg) {
    boxes := cfg.DungeonCurses.Clone()
    for curse, deal in cfg.DungeonShrines
        boxes[curse] := deal != "Never"
    return boxes
}

; Tick boxes: the ones that are not as by default
CodeBoxes(c, boxes, usual, keys) {
    changed := 0
    for i, key in keys
        changed += (boxes[key] ? 1 : 0) != (usual[key] ? 1 : 0) ? 1 << (i - 1) : 0
    changed := c.Num(changed, 65536, 458752)
    if (changed >> keys.Length)
        throw Error(CODE_NEWER)
    for i, key in keys
        boxes[key] := (changed >> (i - 1) & 1) ? !usual[key] : usual[key]
}

; The order of the treasures: 0 = as by default, else how many the code knows, then the place of each one among those left
CodeTreasures(c, cfg) {
    changed := false, order := []
    for i, name in cfg.DungeonTreasures
        changed := changed || name != TREASURE_ORDER[i]
    if c.Flag(changed, 7) {
        if ((count := c.Num(CODE_TREASURES.Length, 64)) > CODE_TREASURES.Length)
            throw Error(CODE_NEWER)
        left := CODE_TREASURES.Clone()
        left.Length := count
        while (left.Length > 1)
            order.Push(left.RemoveAt(c.Num(CodeIndexOf(left, cfg.DungeonTreasures[A_Index]) - 1, left.Length) + 1))
        order.Push(left*)
    }
    cfg.DungeonTreasures := KnownOrder(order, TREASURE_ORDER)
}

; The order of the rooms of the dungeon: 0 = as by default, else the place of each one among those left
CodeRoomOrder(c, cfg) {
    left := DUNGEON_ORDER.Clone(), changed := false, order := []
    for i, key in cfg.DungeonOrder
        changed := changed || key != left[i]
    if c.Flag(changed, 7) {
        while (left.Length > 1)
            order.Push(left.RemoveAt(c.Num(CodeIndexOf(left, cfg.DungeonOrder[A_Index]) - 1, left.Length) + 1))
    }
    order.Push(left*), cfg.DungeonOrder := order
}

; A number from 0 to count - 1, shorter when it is the usual one
CodeUsual(c, value, usual, count) {
    value := Min(Max(value, 0), count - 1)
    n := c.Num(value = usual ? 0 : value + 1, count + 1, 7 * count)
    return n ? n - 1 : usual
}

; The wave to leave an infinite at. name: InfiniteLeave or PortalLeave
CodeLeaveWave(c, cfg, name) {
    at := cfg.%name% ? Min(Max(cfg.%name "Wave"%, 0), 999) : 0
    switch c.Num(at = 40 ? 0 : !at ? 1 : (at <= 200 && !Mod(at, 10)) ? 2 : 3, 4, 7) {
        case 0: at := 40
        case 1: at := 0                          ; never
        case 2: at := c.Num(at // 10 - 1, 20) * 10 + 10
        case 3: at := c.Num(at, 1000)
    }
    cfg.%name% := at > 0, cfg.%name "Wave"% := at ? at : 40
}

; A SPA curse (%), the usual ones shorter
CodeCurse(c, curse) {
    curse := Round(Min(Max(curse, -100), 300), 2), tenth := Round(curse, 1) = curse
    switch c.Num(curse = 0 ? 0 : (curse > 0 && curse < 64 && Round(curse) = curse) ? 1 : tenth ? 2 : 3, 4) {
        case 0: return 0.0
        case 1: return c.Num(Round(curse), 64)
        case 2: return (c.Num(Round(curse * 10) + 1000, 4001) - 1000) / 10
        case 3: return (c.Num(Round(curse * 100) + 10000, 40001) - 10000) / 100
    }
}

; The dungeon before 31/12/2026: 14 weights, 25 scores of the shrine, 28 boxes of the shop. Read in an older code and
; forgotten; "none changed" in a new one (their place stays: the codes already shared must be read)
CodeOldDungeon(c) {
    same := changed := 0
    loop 14 + 25 + 28 {
        if !c.Flag(false, 6 + 2 * same, 1 + 2 * changed) {
            same++
            continue
        }
        changed++
        if (A_Index > 14 + 25)
            continue
        switch c.Num(0, 4, 2) {
            case 0: c.Num(0, 81)
            case 2: c.Num(0, 2001)
            case 3: c.Num(0, 2000001)
        }
    }
}

; Card order of the Summer Event: each card tells the next one. Mostly the one
; after it in CODE_CARDS (nearly free), else the first one not used yet (after
; a card moved up), else another one, the nearer the shorter.
CodeCards(c, cfg) {
    if !c.Flag(ToIni(KnownCards(cfg.CardPriority), "list") != ToIni(KnownCards([]), "list")) {
        cfg.CardPriority := KnownCards([])
        return
    }
    n := 95 + c.Num(CODE_CARDS.Length - 95, 128, 40)       ; cards known by the macro that made the code
    if (n > CODE_CARDS.Length)
        throw Error(CODE_NEWER)
    want := []
    for name in KnownCards(cfg.CardPriority)
        if (i := CodeIndexOf(CODE_CARDS, name))
            want.Push(i)
    left := [], cards := [], next := jump := home := far := 0, at := 1
    loop n
        left.Push(A_Index)
    loop n {                                     ; at: place in left of the card after the last one
        m := left.Length, i := CodeIndexOf(left, want[Min(A_Index, want.Length)])
        if (at > m)
            at := 1
        if (m = 1)
            i := 1
        else if !c.Flag(i != at, 2 + 2 * next, 1 + 2 * jump)
            i := at, next++
        else {
            jump++
            if (at > 1 && !c.Flag(i != 1, 1 + 4 * home, 1 + 4 * far))
                i := 1, home++
            else {
                far++
                i := Mod(at + CodeNear(c, Mod(i - at - 1 + 2 * m, m), m - 1), m) + 1
            }
        }
        cards.Push(CODE_CARDS[left[i]]), left.RemoveAt(i), at := i
    }
    cfg.CardPriority := KnownCards(cards)
}

; 0 to count-1, the small ones shorter
CodeNear(c, value, count) {
    sizes := 0
    while ((1 << sizes) - 1 < count)
        sizes++
    size := 0
    while ((2 << size) - 1 <= value)
        size++
    size := c.Num(Min(size, sizes - 1), sizes), from := (1 << size) - 1
    return from + c.Num(value - from, Min(1 << size, count - from))
}

CodeIndexOf(list, value) {
    for i, v in list
        if (v = value)
            return i
    return 0
}

; Order of the 6 slots: its rank among the 720 (0 = 1 to 6), -1 = a slot twice
CodeOrderRank(order) {
    rank := 0
    for i, slot in order {
        after := 0
        loop 6 - i {
            if (order[i + A_Index] = slot)
                return -1
            after += order[i + A_Index] < slot
        }
        rank := rank * (7 - i) + after
    }
    return rank
}

CodeOrderFrom(rank) {
    afters := []
    loop 6
        afters.InsertAt(1, Mod(rank, A_Index)), rank //= A_Index
    left := [1, 2, 3, 4, 5, 6], order := []
    for after in afters
        order.Push(left.RemoveAt(after + 1))
    return order
}

; ==============================================================================
; Values <-> text
; ==============================================================================
; The settings that a code can hold, as a copy
CodeSettings(from) {
    cfg := {}
    for name in ["Mode", "AutoAbility", "DoQuests", "DoChallenges", "PriorityUpgrade", "UpgradeEqually", "FarmsApart",
                 "MegumiForm", "MegumiAdapt1", "MegumiAdapt2", "MegumiAdapt3", "ChrolloSlot", "BuffCurse", "BuffCurse2", "ReplayDungeon", "BuyKeys",
                 "StopAt2HP", "StopAt2HPMap", "NoKeysMap", "DungeonMaxCurses", "SurvivalHostKeys", "SurvivalNoKeys", "SurvivalSearchSec",
                 "SurvivalWaitFull", "SurvivalBoosts", "SurvivalBuyCandy", "StadiumUnitsAt", "StadiumTimeStop", "StadiumBuyUpgrades", "InfiniteLeave", "InfiniteLeaveWave",
                 "PortalUsual", "PortalNoneMap", "PortalLeave", "PortalLeaveWave"]
        cfg.%name% := from.%name%
    for name in ["UpgradeOrder", "CardPriority", "DungeonOrder", "DungeonRooms", "DungeonCurses", "DungeonShrines", "DungeonTreasures", "Matchmaking", "Replay", "SkyTiers"]
        cfg.%name% := from.%name%.Clone()
    cfg.Units := []
    for u in from.Units
        cfg.Units.Push(u.Clone())
    return cfg
}

; Code of the settings from (AppConfig). Throws a readable error.
; One big number: written from the last value to the first, so reading it gives
; the first one first. number := (number // room) * all + from + rest of the division
PresetToCode(from) {
    c := PresetCodeWriter()
    PresetCodeWalk(c, CodeSettings(from))
    digits := []
    loop c.values.Length {
        v := c.values[c.values.Length + 1 - A_Index]
        rest := CodeDivide(digits, v.room)
        CodeMultiply(digits, v.all, v.from + rest)
    }
    CodeMultiply(digits, CODE_CHECK, CodeCheckOf(digits))
    text := ""
    loop digits.Length
        text .= SubStr(CODE_CHARS, digits[digits.Length + 1 - A_Index] + 1, 1)
    return "BB" text
}

; Settings of a code, over a copy of the settings base (what the code does not
; hold stays as in base). Throws a readable error.
CodeToSettings(code, base) {
    digits := []
    loop parse SubStr(code, 3)
        digits.InsertAt(1, InStr(CODE_CHARS, A_LoopField, true) - 1)
    check := CodeDivide(digits, CODE_CHECK)
    if (check != CodeCheckOf(digits))
        throw Error("This code is wrong: a character is missing or was changed.")
    cfg := CodeSettings(base)
    PresetCodeWalk(PresetCodeReader(digits), cfg)
    if digits.Length                             ; something left that this version does not know
        throw Error(CODE_NEWER)
    return cfg
}

; Code found in a text (a whole Discord message may be pasted), "" = none
FindPresetCode(text) => RegExMatch(text, "\bBB[1-9A-HJ-NP-Za-km-z]{4,250}\b", &m) ? m[0] : ""

; digits: base 58, lowest first, no zero on top. digits := digits * by + add
CodeMultiply(digits, by, add) {
    for i, d in digits
        add += d * by, digits[i] := Mod(add, 58), add //= 58
    while add
        digits.Push(Mod(add, 58)), add //= 58
}

; digits := digits // by, returns the rest
CodeDivide(digits, by) {
    if (by = 1)
        return 0
    rest := 0, i := digits.Length
    while (i >= 1) {
        rest := rest * 58 + digits[i]
        digits[i] := rest // by, rest := Mod(rest, by)
        i--
    }
    while (digits.Length && digits[digits.Length] = 0)
        digits.Pop()
    return rest
}

CodeCheckOf(digits) {
    h := CODE_SEED
    for d in digits
        h := Mod(h * 59 + d + 1, CODE_CHECK)
    return h
}

; ==============================================================================
; Preset menu ("•••" button, Gui.ahk)
; ==============================================================================

CopyPresetCode(*) {
    static title := "BeepBoop Macro - Copy code"
    try {
        code := PresetToCode(AppConfig)
    } catch as e {
        Popup(e.Message "`n`nUse Export instead.", title, 0x30)
        return
    }
    A_Clipboard := code
    AddToLog("Code of " PresetLabel() " copied: " code)
    maps := FileExist(PresetPath()) && MapSectionCount(ReadIniSections(PresetPath()))
    Popup(code "`n`nCopied: paste it in Discord.`nHolds: " AppConfig.Mode ", unit slots, upgrades.`n`nTell which unit goes in each slot."
        . (maps ? "`nMap setups are not in it: use Export." : ""), title, 0x40)
}

PastePresetCode(*) {
    static title := "BeepBoop Macro - Paste code"
    if isRunning {
        Popup("Stop the macro first.", title, 0x30)
        return
    }
    try found := FindPresetCode(A_Clipboard)
    catch
        found := ""
    r := AskText("Preset code (BB...):", title, found)
    if (r.Result != "OK" || Trim(r.Value) = "")
        return
    if ((code := FindPresetCode(r.Value)) = "") {
        Popup("This is not a preset code. A code starts with BB, for example:`nBB7kQ2mZx9RtW4a", title, 0x30)
        return
    }
    try {
        cfg := CodeToSettings(code, AppConfig)
    } catch as e {
        Popup(e.Message, title, 0x30)
        return
    }
    name := AskPresetName("Paste code", "Name of the new preset (" cfg.Mode "):", SubStr(cfg.Mode, 1, PRESET_NAME_MAX))
    if (name = "")
        return
    AddPresetFromCode(cfg, name)
    AddToLog('Preset "' name '" added from the code ' code " (" cfg.Mode ").")
    Popup('Preset "' name '" added: ' cfg.Mode ".`n`nPut your units in the same slots as the player who gave it.`n"
        . "Discord, keybinds and map setups stay yours.", title, 0x40)
}

; New preset: a copy of the one shown, with the settings of a code
AddPresetFromCode(cfg, name) {
    FlushPresetSaves()
    SwitchPreset(AddPreset(true), false)
    for key, value in cfg.OwnProps()
        AppConfig.%key% := value
    AppConfig.PresetName := name, AppConfig.InGameTeam := TEAM_CHOICES[1], AppConfig.PartyRole := "Off"
    SavePreset()
    RefreshPresetList()
    SyncGui()
}
