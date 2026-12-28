; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Dungeon.ahk - Dungeon menu: path scoring, shop, shrine, chests, keys
; ==============================================================================
; Same logic as v1.7; the long copy-pasted FindText chains are now tables.
; Scores and shop choices come from the "Activity" tab (AppConfig).
; ==============================================================================

#Requires AutoHotkey v2.0

global PT_DUNGEON_LOBBY     := [30, 400]    ; dungeon button in the lobby
global PT_DUNGEON_LOBBY_2   := [89, 400]
global PT_DUNGEON_CHEST_BTN := [35, 400]
global PT_DUNGEON_IN_GAME   := [520, 120]
global PT_DUNGEON_CONTINUE  := [500, 400]
global PT_DIED_CONTINUE     := [400, 385]   ; "You Died!": Continue (green button 310-490, 362-406)
global PT_DUNGEON_ENTER     := [390, 390]
global PT_DUNGEON_CLOSE     := [668, 144]   ; red X of the "Dungeon Run" window (641-695, 124-164). (89, 400) was the Servers button.
global PT_TRADE_DECLINE     := [760, 245]
global PT_REWARD_SKIP       := [240, 300]   ; passes an item received (character picture of the chest menu: no button there)
global BossRoomEntered := false   ; set when the boss room is entered: its chest menu is opened directly

global R_SHRINE_MENU  := [180, 260, 410, 300]
; "Leave Dungeon?" pop-up of the last room: new title first, then the old text
global LEAVE_POPUP_PATTERNS := [LeaveDungeonText, LastRoomText]
global CHEST_MENU_PATTERNS := [ChestMenu_v2, ChestMenu]   ; title "OPEN CHESTS" (12/12/2026), then the old line under it
global R_ENTER_DUNGEON := [330, 400, 530, 450]
global R_DIED_TEXT     := [285, 245, 585, 315]   ; "You Died!", title of the window
global R_NO_KEY       := [290, 480, 430, 530]
global R_NO_KEY_TEXT  := [135, 485, 735, 540]   ; red "Need a [Dungeon Run Key]..." (client 100-700, 439-494)
; ... and by its colour (28/12/2026: the picture was never found on the real screen, the letters are
; drawn a bit narrower or wider): about 1220 points, one row out of 2, on the user's capture, from 197 to 603
global COLOR_NO_KEY   := 0xFF494C
global NO_KEY_ZONE    := [100, 440, 700, 492]    ; client: from the bottom of the window to the gems
global NO_KEY_POINTS  := 600
global NO_KEY_WIDTH   := 250
global DUNGEON_ENTER_WAIT := 4000                ; ms: after a click on "Enter Dungeon" (a real entry: under 2 s)
global R_NO_MORE_CHESTS      := [390, 280, 440, 330]
global R_NO_MORE_RARE_CHESTS := [390, 340, 440, 390]

; The 3 next rooms of the dungeon map
global DUNGEON_PATH_REGIONS := [[380, 350, 490, 450], [220, 350, 410, 450], [460, 350, 650, 450]]
global NORMAL_ROOM_PATTERNS := [NormalDungeon, NormalDungeon2, NormalDungeon3, NormalDungeon4, NormalDungeon5, NormalDungeon6]
global UPPER_ROOM_PATTERNS  := [UpperDungeonPurple, UpperDungeonPurple2, UpperDungeonGreen, UpperDungeonGreen2]
global UPPER_ROOM_BONUS := 15          ; bonus per room reachable after this path
global LIFE_X := [245, 400, 554], LIFE_Y := 397, LIFE_STEP := 13      ; the 5 hearts under a room (client): the middle one of each path, then their spacing
global PATH_SAME_FOR   := 1000         ; ms: the paths are read the same for that long = they are all loaded
global PATH_READ_MAX   := 4000         ; ms at most
global PATH_CURSE_WAIT := 10000        ; ms at most when the icon of a curse is not recognized (maybe not loaded yet)
global DUNGEON_CAPTURE_MAX := 500      ; pictures per run and per folder with the option "Save pictures of the dungeon" (~0.7 MB each)
global UNKNOWN_CAPTURE_MAX := 10       ; without it: only a shop / shrine with something not recognized, to add it
global COLOR_UPPER_CURSE := 0x1B002C   ; purple background of a cursed room (upper and big rooms)
global COLOR_GRAYED_ROOM := 0x050C04   ; dark green background of a grayed path (another path is already chosen)

; Curses (debuffs) on a room, checked in this order. key = DungeonScores key
global ROOM_DEBUFFS := [
    { key: "Explosive", patterns: [ExplosiveDebuff5, ExplosiveDebuff6, ExplosiveDebuff, ExplosiveDebuff2, ExplosiveDebuff3, ExplosiveDebuff4] },
    { key: "Flying",    patterns: [FlyingDebuff8, FlyingDebuff7, FlyingDebuff1, FlyingDebuff2, FlyingDebuff3, FlyingDebuff4, FlyingDebuff5, FlyingDebuff6] },
    { key: "Speed",     patterns: [SpeedDebuff, SpeedDebuff2, SpeedDebuff3, SpeedDebuff4] },
    { key: "Shield",    patterns: [ShieldDebuff, ShieldDebuff2, ShieldDebuff3] },
    { key: "Regen",     patterns: [RegenDebuff3, RegenDebuff, RegenDebuff2] },
    { key: "ShopPrice", patterns: [ShopPriceDebuff1, ShopPriceDebuff2, ShopPriceDebuff3, ShopPriceDebuff4, ShopPriceDebuff5] },
    { key: "Health",    patterns: [HealthDebuff, HealthDebuff2, HealthDebuff3, HealthDebuff4] },
    { key: "HoardDrop", patterns: [HoardDropDebuff, HoardDropDebuff2, HoardDropDebuff3, HoardDropDebuff4] },
    { key: "Random",    patterns: [RandomDebuff, RandomDebuff2, RandomDebuff3, RandomDebuff4] }
]
global UPPER_ROOM_DEBUFFS := [
    ; current icons first (12/12/2026), each checked before every old picture
    { key: "Flying",    patterns: [FlyingSmall, FlyingSmall2] },
    { key: "HoardDrop", patterns: [HoardDropSmall] },
    { key: "ShopPrice", patterns: [ShopPriceSmall] },
    { key: "Regen",     patterns: [RegenSmall5, RegenSmall2, RegenSmall3, RegenSmall4] },
    { key: "Speed",     patterns: [SpeedSmall3, SpeedSmall, SpeedSmall2] },
    { key: "Random",    patterns: [RandomSmall5, RandomSmall7] },   ; dim icon (13/12/2026)
    ; old pictures (FlyingUpperDungeon5 removed: it matched the ShopPrice icon)
    { key: "Explosive", patterns: [ExplosiveUpperDungeon, ExplosiveUpperDungeon2, ExplosiveUpperDungeon3, ExplosiveUpperDungeon4] },
    { key: "Flying",    patterns: [FlyingUpperDungeon, FlyingUpperDungeon2, FlyingUpperDungeon3, FlyingUpperDungeon4, FlyingUpperDungeon6] },
    { key: "Speed",     patterns: [SpeedUpperDungeon, SpeedUpperDungeon2, SpeedUpperDungeon3, SpeedUpperDungeon4, SpeedUpperDungeon5, SpeedUpperDungeon6] },
    { key: "Shield",    patterns: [ShieldUpperDungeon, ShieldUpperDungeon2, ShieldUpperDungeon3, ShieldUpperDungeon4, ShieldUpperDungeon5] },
    { key: "Regen",     patterns: [RegenSmall, RegenUpperDungeon, RegenUpperDungeon2, RegenUpperDungeon3, RegenUpperDungeon4, RegenUpperDungeon5, RegenUpperDungeon6, RegenUpperDungeon7] },
    { key: "ShopPrice", patterns: [ShopPriceUpperDungeon, ShopPriceUpperDungeon2, ShopPriceUpperDungeon3, ShopPriceUpperDungeon4, ShopPriceUpperDungeon5, ShopPriceUpperDungeon6, ShopPriceUpperDungeon7] },
    { key: "HoardDrop", patterns: [HoardDropUpperDungeon, HoardDropUpperDungeon2, HoardDropUpperDungeon3, HoardDropUpperDungeon4] },
    { key: "Health",    patterns: [HealthUpperDungeon, HealthUpperDungeon2, HealthUpperDungeon3] },
    { key: "Random",    patterns: [RandomUpperDungeon, RandomUpperDungeon2, RandomUpperDungeon3, RandomUpperDungeon4] }
]

; Room types (key = DungeonScores key)
global ROOM_TYPES := [
    { key: "Shop",   patterns: [ShopLabel, ShopText] },       ; label under the icon (12/12/2026), then the old picture
    { key: "Shrine", patterns: [ShrineLabel, ShrineText] },
    { key: "Hoard",  patterns: [HoardLabel, HoardText] },
    { key: "Chest",  patterns: [ChestLabel, ChestText] }
]
global UPPER_ROOM_TYPES := [
    { key: "Shop",   patterns: [ShopSmall, ShopSmall2, ShopSmall3, ShopSmall4, ShopSmall5, ShopSmall6, ShopUpperDungeon3, ShopUpperDungeon, ShopUpperDungeon2] },
    { key: "Shrine", patterns: [ShrineSmall, ShrineSmall2, ShrineSmall3, ShrineSmall4, ShrineSmall5, ShrineUpperDungeon, ShrineUpperDungeon2, ShrineUpperDungeon3, ShrineUpperDungeon4] },
    { key: "Hoard",  patterns: [HoardLabelSmall, HoardLabelSmall2, HoardSmall3, HoardUpperDungeon3, HoardUpperDungeon, HoardUpperDungeon2] },
    { key: "Chest",  patterns: [ChestSmall, ChestSmall2, ChestSmall3, ChestSmall4, ChestSmall5, ChestSmall6, ChestUpperDungeon4, ChestUpperDungeon, ChestUpperDungeon2, ChestUpperDungeon3] }
]

; Shop items, in buy order. key = AppConfig.ShopBuy key, buy = offset of the
; buy button from the found text, skipIfNear = cheaper bundle shown with it.
; desc = Mythic ("[*]", rainbow animated name): the name is never read, only
; these pictures of the white description under it (empty = no picture yet:
; "NOT RECOGNIZED" + capture in Debug\shop to make one).
global SHOP_ITEMS := [
    { key: "MaskOfRiches",     pattern: MaskOfRiches,     buy: [80, 0], desc: [MaskOfRichesShopDesc],
      skipIfNear: [{ pattern: GoldenBranch, area: [50, 30, 50, 0] }, { pattern: GoldenMushroom, area: [60, 30, 60, 10] }] },
    { key: "GenieLamp",        pattern: GenieLamp,        buy: [90, 0], desc: [GenieLampShopDesc] },
    { key: "PhilosopherStone", pattern: PhilosopherStone, buy: [90, 0], desc: [PhilosopherStoneShopDesc] },
    { key: "ShimmeringMoon",   pattern: ShimmeringMoon,   buy: [80, 0], desc: [ShimmeringMoonShopDesc] },
    { key: "GoldenFishhook",   pattern: GoldenFishhook,   buy: [120, 10] },
    { key: "Fishhook",         pattern: Fishhook,         buy: [120, 10] },
    { key: "ArchmageHat",      pattern: ArchMageHat,      buy: [90, 0], desc: [ArchMageHatShopDesc] },
    { key: "SolarCleaver",     pattern: SolarCleaver,     buy: [120, 10] },
    { key: "HeadSplitter",     pattern: HeadSplitter,     buy: [120, 10] },   ; in the shop again (12/12/2026)
    { key: "Sylvanthorn",      pattern: SylvanthornShop,  buy: [90, 0] },
    { key: "StormBringer",     pattern: StormBringer,     buy: [90, 0], desc: [],
      skipIfNear: [{ pattern: NinjaBelt, area: [50, 30, 50, 0] }, { pattern: SpeedyBoots, area: [50, 30, 50, 0] }] },
    { key: "GoldenMushroom",   pattern: GoldenMushroom,   buy: [120, 10] },
    { key: "MagicTome",        pattern: MagicTome,        buy: [120, 10] },
    { key: "GoldenBranch",     pattern: GoldenBranch,     buy: [120, 10] },
    { key: "Scimitar",         pattern: Scimitar,         buy: [120, 10] },
    { key: "ElfBow",           pattern: ElfBow,           buy: [120, 10] },
    { key: "MageCoat",         pattern: MageCoat,         buy: [120, 10] },
    { key: "Sword",            pattern: Sword,            buy: [120, 10] },
    { key: "LongBow",          pattern: Longbow,          buy: [120, 10] },
    { key: "SpeedyBoots",      pattern: SpeedyBoots,      buy: [120, 10] },
    { key: "NinjaBelt",        pattern: NinjaBelt,        buy: [120, 10] },
    { key: "GlacialAxe",       pattern: GlacialAxe,       buy: [120, 10] },
    { key: "Axe",              pattern: Axe,              buy: [120, 10] },
    { key: "ReaperScythe",     pattern: ReaperScythe,     buy: [120, 10] },
    { key: "NimbleCloak",      pattern: NimbleCloak,      buy: [120, 10] },
    { key: "Bow",              pattern: Bow,              buy: [120, 10] },
    { key: "IceDagger",        pattern: IceDagger,        buy: [120, 10] },
    { key: "Dagger",           pattern: Dagger,           buy: [120, 10] }
]

; Shrine: the first item found + the first curse found give the score.
; A list = several pictures (current font first, then the old one).
; Mythic items ("[*]" before the name): the title is rainbow and animated, so it
; is never used for them, only the white description line (asked 12/12/2026).
global SHRINE_ITEMS := [
    ["ArchMageHat", []], ["MagicTome", [MagicTome_v3, MagicTome]], ["AureusMaul", AureusMaulShrine],
    ["SolarCleaver", [SolarCleaverDesc, SolarCleaverShrine]], ["HeadSplitter", [HeadSplitter_v2, HeadSplitter]],
    ["GoldenMushroom", [GoldenMushroom_v3, GoldenMushroom_v2, GoldenMushroom]],
    ["MaskOfRiches", [MaskOfRichesDesc]], ["PhilosopherStone", [PhilosopherStoneDesc]],
    ["StormBringer", [StormBringerDesc]], ["GenieLamp", [GenieLampDesc]], ["ShimmeringMoon", [ShimmeringMoonDesc]],
    ["Sylvanthorn", [SylvanthornDesc, Sylvanthorn]], ["Scimitar", [Scimitar_v2, Scimitar]], ["ElfBow", [ElfBow_v3, ElfBow]],
    ["GoldenFishhook", [GoldenFishhook_v2, GoldenFishhook]],
    ["SpeedyBoots", [SpeedyBoots_v2, SpeedyBoots]], ["CelestialBlade", [CelestialBladeDesc]],
    ["GlacialAxe", [GlacialAxe_v3]]
]
global SHRINE_CURSES := [
    ["CurseOfVitality", [CurseOfVitality_v2, CurseOfVitality]], ["CurseOfRandom", CurseOfRandom], ["CurseOfBurst", [CurseOfBurst_v2, CurseOfBurst]],
    ["CurseOfFrenzy", [CurseOfFrenzy_v2, CurseOfFrenzy]], ["CurseOfVampirism", [CurseOfVampirism_v2, CurseOfVampirism]],
    ["CurseOfArmor", [CurseOfArmor_v2, CurseOfArmor]], ["CurseOfEruption", [CurseOfEruption_v2, CurseOfEruption]]
]

ShrineEntrySeen(entry) => IsObject(entry[2]) ? SeenAny(entry[2]) : Seen(entry[2])

DungeonScore(key) {
    return AppConfig.DungeonScores.Has(key) ? AppConfig.DungeonScores[key] : 0
}

ShrineScore(key) {
    return AppConfig.ShrineScores.Has(key) ? AppConfig.ShrineScores[key] : 0
}

CloseLobbyPopups() {
    FindWeeklyPopUp()
    CloseHolidayCalendar()
    if Seen(TradeRequest) {
        ClickWait(PT_TRADE_DECLINE[1], PT_TRADE_DECLINE[2], 500)
    }
}

; ==============================================================================
; Entering the dungeon
; ==============================================================================
GoToDungeon() {
    SetActivity("Dungeon", "Going To Dungeon")
    ClickWait(PT_DUNGEON_LOBBY[1], PT_DUNGEON_LOBBY[2], 500)
    DungeonMenu()
}

; Closes the dungeon menu and goes back to the lobby (from inside a dungeon)
LeaveDungeonToLobby() {
    ClickWait(PT_CLOSE_MENU[1], PT_CLOSE_MENU[2], 100)
    ClickLobbyButton(true)
    Sleep(100)
    throw MatchOver("lobby")
}

; Handles everything the dungeon menu can show, then enters the best room.
;   replaying = true when called from inside a dungeon (Replay Dungeon)
DungeonMenu(replaying := false) {
    global InDungeon := true

    if Seen(DiedText, R_DIED_TEXT) {
        AddToLog("You died")
        global BossRoomEntered := false
        if replaying
            LeaveDungeonToLobby()
        ClickPoint(PT_DIED_CONTINUE)
        WaitUntil(() => Seen(EnterDungeonText, R_ENTER_DUNGEON), 3000, 200)
        Sleep(300)
    }
    if IsLoadingScreen()
        return

    loop 3 {
        if Seen(ShrineMenu, R_SHRINE_MENU) {
            AddToLog("Shrine Menu Found")
            ShrineMenuSelect()
            Sleep(1500)
        }
        if Seen(ShopMenu) {
            AddToLog("Shop Menu Found")
            ShopMenuSelect()
            Sleep(1500)
        }
        if SeenAny(CHEST_MENU_PATTERNS) {
            AddToLog("Chest Menu Found")
            ChestMenuSelect(replaying)
            Sleep(1500)
        }
    }
    if IsLoadingScreen()
        return

    ; Dungeon finished: "Enter dungeon" is shown again
    if Seen(EnterDungeonText, R_ENTER_DUNGEON) {
        global BossRoomEntered := false
        if replaying
            LeaveDungeonToLobby()
        if (answer := PressEnterDungeon()) != "entered" {
            if (answer = "nokey")
                SendAlert("No dungeon key: playing " AppConfig.NoKeysMap " instead.")
            else {
                SaveDebugCapture("DungeonNotEntered", , true)
                SendAlert("The dungeon does not open: playing " AppConfig.NoKeysMap " instead.", true)
            }
            CloseLobbyPopups()                                         ; "Don't Miss Out!" over the cross (14/12)
            ClickWait(PT_DUNGEON_CLOSE[1], PT_DUNGEON_CLOSE[2], 500)   ; close the Dungeon Run window
            if (AppConfig.BuyKeys && !AlreadyInArray(toDoList, "buykeys"))   ; only with "Auto-Buy Keys"
                toDoList.Push("buykeys")
            return ChooseNoKeysMap()
        }
        AddToLog("Entered Dungeons")
    }
    if IsLoadingScreen()
        return

    if StopAtLowLives(replaying)
        return
    if IsLoadingScreen()
        return

    AddToLog("Checking Dungeons")
    if SeenAny([BossSkull2, BossSkull, BossRoom], R_FULL, &x, &y) {
        AddToLog("Boss Room found")
        DungeonShot("BossRoom", "pathFinding", "💀 Dungeon - boss room", "Boss Room found")
        global BossRoomEntered := true
        ClickFound(x, y)
        Sleep(500)
    } else {
        global BossRoomEntered := false   ; a normal room: its chest menu is a checkpoint
        room := DungeonPicker()
        if StopAtLowLives(replaying)      ; again: the menu was still opening the first time
            return
        if !IsObject(room) {
            ClickWait(PT_CLOSE_MENU[1], PT_CLOSE_MENU[2], 10000)
            return
        }
        ClickWait(room[1], room[2], 500)
    }
    Sleep(1000)

    if Seen(EnterText, R_FULL, &x, &y) {
        AddToLog("Entering Dungeon")
        Sleep(500)
        ClickFound(x, y)
        WaitForLoadingScreen(6000)
    }
    Sleep(1000)
    ClickWait(PT_CLOSE_MENU[1], PT_CLOSE_MENU[2], 1000)
}

; "Stop at 2 HP": 2 lives left or less, the "2-HP Fallback" activity is played instead
StopAtLowLives(replaying) {
    if (!AppConfig.StopAt2HP || !(lives := OnePicture(LivesLeft)) || lives > 2)
        return false
    SendAlert(lives (lives = 1 ? " life" : " lives") " left: stopping dungeons, switching to " AppConfig.StopAt2HPMap ".")
    SetModeOverride(AppConfig.StopAt2HPMap)
    if replaying
        LeaveDungeonToLobby()
    ClickPoint(PT_CLOSE_MENU)
    return true
}

; Lives left: the red hearts under the room, once a room was lost ("2/5"). 0 = no hearts there.
; Counted by their colour (26/12/2026: the old picture of the "2" was not found any more on any of
; 17 screens): full = pure red, darker to the right, empty = always 352B42. The 5 must be there.
LivesLeft() {
    for middle in LIFE_X {
        lives := 0, empty := 0
        loop 5 {
            color := PictureColor(middle + (A_Index - 3) * LIFE_STEP, LIFE_Y)
            r := color >> 16, g := color >> 8 & 0xFF, b := color & 0xFF
            if (!empty && r >= 110 && r <= 210 && g <= 12 && b <= 12)
                lives++
            else if (Abs(r - 0x35) <= 8 && Abs(g - 0x2B) <= 8 && Abs(b - 0x42) <= 8)
                empty++
        }
        if (lives && lives + empty = 5)
            return lives
    }
    return 0
}

; Clicks "Enter Dungeon" and looks at what happens: "entered" (the window is gone), "nokey" (the red
; text), or "stuck": still there after 2 clicks. Before, one look 500 ms after the click, then
; "Entered Dungeons" whatever was on screen: 190 tries in a row without a key (28/12/2026).
PressEnterDungeon() {
    loop 2 {
        ClickPoint(PT_DUNGEON_ENTER)
        end := A_TickCount + DUNGEON_ENTER_WAIT
        loop {
            Sleep(250)
            if NoDungeonKeySeen()
                return "nokey"
            if IsLoadingScreen()
                return "entered"
            if !Seen(EnterDungeonText, R_ENTER_DUNGEON) {
                Sleep(250)                       ; twice in a row: not a blink
                if NoDungeonKeySeen()
                    return "nokey"
                if !Seen(EnterDungeonText, R_ENTER_DUNGEON)
                    return "entered"
            }
        } until (A_TickCount >= end)
    }
    return "stuck"
}

; The red text by its colour, on one picture: enough points of it, on a wide line, under the
; "Enter Dungeon" button ("Cannot place unit here!" has the same red, in a match)
NoKeyTextOnPicture() {
    if !Seen(EnterDungeonText, R_ENTER_DUNGEON)
        return false
    bits := FindText().GetBitsFromScreen(, , , , 0, &zx, &zy, &zw, &zh)
    x1 := NO_KEY_ZONE[1] + SCREEN_TO_CLIENT_X - zx, y1 := NO_KEY_ZONE[2] + SCREEN_TO_CLIENT_Y - zy
    wide := NO_KEY_ZONE[3] - NO_KEY_ZONE[1], high := NO_KEY_ZONE[4] - NO_KEY_ZONE[2]
    if (!bits.Scan0 || x1 < 0 || y1 < 0 || x1 + wide >= zw || y1 + high >= zh)
        return false
    count := 0, left := wide, right := 0
    r := COLOR_NO_KEY >> 16, v := COLOR_NO_KEY >> 8 & 0xFF, b := COLOR_NO_KEY & 0xFF
    loop high // 2 {                                ; one row out of 2
        at := bits.Scan0 + (y1 + A_Index * 2 - 2) * bits.Stride + (x1 - 1) * 4
        loop wide {
            c := NumGet(at + A_Index * 4, "UInt")
            if (Abs((c >> 16 & 0xFF) - r) <= 12 && Abs((c >> 8 & 0xFF) - v) <= 12 && Abs((c & 0xFF) - b) <= 12)
                count++, left := Min(left, A_Index), right := Max(right, A_Index)
        }
    }
    return count >= NO_KEY_POINTS && right - left >= NO_KEY_WIDTH
}

; "Need a [Dungeon Run Key] to enter!" (red, searched across the whole width:
; the text is centred, it moves if the key is renamed), or the older message
NoDungeonKeySeen() {
    return OnePicture(NoKeyTextOnPicture) || SeenExact(NoDungeonKey2, R_NO_KEY_TEXT) || Seen(NoDungeonKey, R_NO_KEY)
}

; No dungeon key: play the "No keys" activity chosen in the Activity tab
ChooseNoKeysMap() {
    if (AppConfig.NoKeysMap = "Sacred Planet Act4")
        GoToRaid("Sacred Planet Act4", false)   ; v1.7: matchmaking for this one
    else
        StartActivity(AppConfig.NoKeysMap)
}

; ==============================================================================
; Path scoring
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
    if (title != "" && AppConfig.DungeonCaptures)
        SendDungeonPicture(title, path)
    return path
}

; Returns the client position of the best next room, or "" if none was found.
; The log tells everything seen on each path (room type, curse, rooms after it)
; and its points, so a missing picture shows (12/12/2026).
DungeonPicker() {
    CloseLobbyPopups()
    start := A_TickCount
    if !IsObject(paths := WatchPaths())
        return ""                                    ; loading screen
    best := "", bestIndex := 0, lines := ""
    for index, path in paths {
        AddToLog("Path" index ": " path.text)
        lines .= "Path" index ": " path.text "`n"
        if (path.room && (!IsObject(best) || path.points > best.points))
            best := path, bestIndex := index
    }
    choice := !IsObject(best) ? "No Dungeon found"
        : Format("Best path: Path{} ({} points, seen in {:.1f} s)", bestIndex, best.points, (A_TickCount - start) / 1000)
    AddToLog(choice)
    if (shot := DungeonShot("Paths", "pathFinding", "🗺️ Dungeon - paths", lines choice))
        AddToLog("Path screen saved: " shot)
    if !IsObject(best)
        return ""
    return [best.x - 30, best.y]                     ; v1.7: clicked at (x - 30, y), just under the room name
}

; The 3 paths, once they are read the same for PATH_SAME_FOR ms (an icon may still
; be loading). Not in time: for each path, the reading that recognized the most.
; "" = loading screen
WatchPaths() {
    start := A_TickCount, last := "", since := 0, most := []
    loop {
        if IsLoadingScreen()
            return ""
        FindWeeklyPopUp()
        paths := OnePicture(ReadPaths), now := A_TickCount
        text := "", rooms := 0, unknown := false
        for index, path in paths {
            text .= path.text "`n", rooms += path.room, unknown := unknown || path.unknown
            if (most.Length < index)
                most.Push(path)
            else if (path.seen >= most[index].seen)
                most[index] := path
        }
        if (text != last)
            last := text, since := now
        else if (rooms && !unknown && now - since >= PATH_SAME_FOR)
            return paths
        if (now - start >= (unknown ? PATH_CURSE_WAIT : PATH_READ_MAX))
            return most
        Sleep(200)
    }
}

; One reading, on one picture (OnePicture). room: it can be chosen, at x, y (screen);
; seen: how many things were recognized; unknown: a curse without its icon
ReadPaths() {
    paths := []
    for index, region in DUNGEON_PATH_REGIONS {
        path := { room: false, points: 0, seen: 0, unknown: false, x: 0, y: 0, text: "no room seen" }
        if PathGrayed(region)
            path.text := "grayed (another path is already chosen), ignored", path.seen := 1
        else if SeenAnyExact(NORMAL_ROOM_PATTERNS, region, &x, &y) {
            roomPoints := EvaluateRoom([x - 46, y - 8, x + 46, y + 84], x, y, path, &roomDesc)   ; the room found only: the 3 zones overlap
            upperPoints := MaxPointsUpperDungeon(x, y, path, &upperDesc)
            path.room := true, path.seen += 1, path.x := x, path.y := y, path.points := roomPoints + upperPoints
            path.text := path.points " points = room " roomPoints " (" roomDesc ") + next rooms " upperPoints " (" upperDesc ")"
        }
        paths.Push(path)
    }
    return paths
}

; A grayed path can't be chosen any more: its middle is dark green (12/12/2026,
; Paths_20261212_101108: 050C04 on the 2 grayed rooms only). Only the middle of
; the zone is looked at, the 3 zones overlap.
PathGrayed(region) {
    cx := (region[1] + region[3]) // 2 - SCREEN_TO_CLIENT_X
    return PixelSeen(COLOR_GRAYED_ROOM, cx - 25, 330, cx + 25, 390)
}

; Score of a room: curse (rare chest + debuff) + room type.
; desc: what was seen, with the points of each part. path: what is noted for WatchPaths.
; Curses and rare chests only exist in purple rooms (and a purple room always
; has both): the curse is only looked for there. Purple = the "CURSE" label, or
; the purple background of the upper rooms, looked for inside the room found at
; (x, y) only (the 3 path zones overlap) (12/12/2026: in case the label picture is
; out of date).
EvaluateRoom(region, x, y, path, &desc := "") {
    points := 0, parts := []
    if SeenExact(CurseText, region)
        || PixelSeen(COLOR_UPPER_CURSE, x - 30 - SCREEN_TO_CLIENT_X, y + 5 - SCREEN_TO_CLIENT_Y,
                     x + 30 - SCREEN_TO_CLIENT_X, y + 70 - SCREEN_TO_CLIENT_Y) {
        debuffPts := DebuffPoints(ROOM_DEBUFFS, region, path, &debuffName)
        points += DungeonScore("RareChest") + debuffPts
        parts.Push("purple room: rare chest " Signed(DungeonScore("RareChest")) ", curse "
            . (debuffName = "" ? "NOT RECOGNIZED" : debuffName " " Signed(debuffPts)))
    }
    for roomType in ROOM_TYPES {
        if SeenAnyExact(roomType.patterns, region) {
            points += DungeonScore(roomType.key), path.seen++
            parts.Push(roomType.key " " Signed(DungeonScore(roomType.key)))
        }
    }
    desc := parts.Length ? JoinList(parts) : "not purple, no room type seen"
    return points
}

; First debuff found. name: its key, "" when none was recognized
DebuffPoints(debuffs, region, path, &name := "") {
    name := ""
    for debuff in debuffs {
        if SeenAnyExact(debuff.patterns, region) {
            name := debuff.key, path.seen++
            return DungeonScore(debuff.key)
        }
    }
    path.unknown := true
    return 0
}

; Score of a small "upper" room icon found at (x, y) (screen coords)
EvaluateUpperRoom(x, y, path, &desc := "") {
    region := [x - 27, y, x + 27, y + 40]
    points := 0, parts := []
    if PixelSeen(COLOR_UPPER_CURSE, region[1] - SCREEN_TO_CLIENT_X, region[2] - SCREEN_TO_CLIENT_Y,
                 region[3] - SCREEN_TO_CLIENT_X, region[4] - SCREEN_TO_CLIENT_Y) {
        debuffPts := DebuffPoints(UPPER_ROOM_DEBUFFS, region, path, &debuffName)
        points += DungeonScore("RareChest") + debuffPts
        parts.Push("curse " (debuffName = "" ? "NOT RECOGNIZED" : debuffName " " Signed(debuffPts))
            . " + rare chest " Signed(DungeonScore("RareChest")))
    }
    for roomType in UPPER_ROOM_TYPES {
        if SeenAnyExact(roomType.patterns, region) {
            points += DungeonScore(roomType.key), path.seen++
            parts.Push(roomType.key " " Signed(DungeonScore(roomType.key)))
        }
    }
    desc := parts.Length ? JoinList(parts, " + ") : "nothing"
    return points
}

; Best upper room reachable after the path at (x, y) + 15 per reachable room
MaxPointsUpperDungeon(x, y, path, &desc := "") {
    region := [x - 83, y - 110, x + 83, y - 40]
    best := 0
    count := 0
    rooms := []
    for pattern in UPPER_ROOM_PATTERNS {
        if (found := SeenExact(pattern, region)) {
            for room in found {
                points := EvaluateUpperRoom(room.x, room.y, path, &roomDesc), path.seen++
                rooms.Push(roomDesc " = " points)
                best := (count = 0) ? points : Max(best, points)
                count++
            }
        }
    }
    desc := count ? count " room" (count > 1 ? "s" : "") ": " JoinList(rooms, "; ") "; best " best
        . " + " count " x " UPPER_ROOM_BONUS : "none seen"
    return best + count * UPPER_ROOM_BONUS
}

; "+50" / "-20" / "0"
Signed(n) => (n > 0 ? "+" : "") n

JoinList(items, sep := ", ") {
    s := ""
    for i, item in items
        s .= (i > 1 ? sep : "") item
    return s
}

; ==============================================================================
; Shop / Shrine / Chests
; ==============================================================================
; Shop: always 3 slots, one item each (never twice), buy button at the same
; place in each slot (12/12/2026). Client coords of slot 1, slot n = + (n-1) * step.
global SHOP_SLOT_COUNT  := 3
global SHOP_SLOT_STEP   := 54
global SHOP_NAME_LEFT   := 430                ; left edge of the item names
global SHOP_NAME_ROWS   := [208, 225]         ; y of the name (with p, g, y tails)
global SHOP_BUY_BUTTON  := [562, 226]         ; yellow price button (535-590, 215-238)
global COLOR_SHOP_NAME  := 0xFFB700           ; orange name: tells a slot has an item
global COLOR_SHOP_BUY   := 0xFFBD11           ; yellow price button (left side, x 537-543): also tells it (a Mythic name is rainbow, not orange)
; Names in the current font (Lib/imageForCS.ahk), looked for before the old picture
global SHOP_NAMES_V2 := Map(
    "NimbleCloak",  [NimbleCloak_v2],
    "ReaperScythe", [ReaperScythe_v2],
    "Dagger",       [Dagger_v2],
    "HeadSplitter", [HeadSplitter_v2],
    "MageCoat",     [MageCoat_v2],
    "IceDagger",    [IceDagger_v2],
    "GoldenBranch",   [GoldenBranch_v2],
    "GoldenMushroom", [GoldenMushroom_v2],
    "NinjaBelt",      [NinjaBelt_v2],
    "GoldenFishhook", [GoldenFishhook_v2],
    "Fishhook",       [Fishhook_v2],
    "Bow",            [Bow_v2, Bow_v2b],
    "GlacialAxe",     [GlacialAxe_v2],
    "Axe",            [Axe_v2],
    "SpeedyBoots",    [SpeedyBoots_v2],
    "Scimitar",       [Scimitar_v2],
    "Sword",          [Sword_v2, Sword_v2b],
    "LongBow",        [Longbow_v2, Longbow_v2b],
    "ElfBow",         [ElfBow_v2],
    "MagicTome",      [MagicTome_v2]
)

; Reads the 3 slots, logs them, then buys the ticked ones. A slot with an item
; not recognized: picture of the shop in Debug\shop (taken before any click).
ShopMenuSelect() {
    slots := ReadShopSlots()
    parts := [], missing := 0
    for i, s in slots {
        if (s.item = "")
            parts.Push(i ": " (s.hasName ? "NOT RECOGNIZED" : "empty")), missing += s.hasName
        else
            parts.Push(i ": " s.item.key " (" ShopSlotState(s) ")")
    }
    line := "Shop: " JoinList(parts, ", ")
    if (path := DungeonShot(missing ? "Shop" missing "Unknown" : "Shop", "shop", "🛒 Dungeon - shop", StrReplace(line, ", ", "`n"), missing))
        line .= " (capture: " path ")"
    AddToLog(line)
    ; Buy order = SHOP_ITEMS order (priority: the coins may run out). After a buy
    ; the items below move up one slot, so their slot number is updated.
    toBuy := []
    for i, s in slots
        if (s.item != "" && ShopSlotState(s) = "buy")
            toBuy.Push({ slot: i, rank: ShopItemRank(s.item.key), key: s.item.key })
    while toBuy.Length {
        best := 1
        for j, b in toBuy
            if (b.rank < toBuy[best].rank)
                best := j
        b := toBuy.RemoveAt(best)
        btn := ShopSlotPoint(SHOP_BUY_BUTTON, b.slot)
        AddToLog(b.key " bought (slot " b.slot ", priority " b.rank ")")
        ClickWait(btn[1], btn[2], 500)
        for other in toBuy
            if (other.slot > b.slot)
                other.slot--
    }
    ClickPoint(PT_DUNGEON_CONTINUE)
}

; Place of an item in SHOP_ITEMS (1 = bought first)
ShopItemRank(key) {
    for i, item in SHOP_ITEMS
        if (item.key = key)
            return i
    return SHOP_ITEMS.Length + 1
}

; [{ item: SHOP_ITEMS entry or "", hasName: true/false }] for the 3 slots
ReadShopSlots() {
    slots := [], used := Map()
    loop SHOP_SLOT_COUNT {
        n := A_Index
        y1 := SHOP_NAME_ROWS[1] + (n - 1) * SHOP_SLOT_STEP
        y2 := SHOP_NAME_ROWS[2] + (n - 1) * SHOP_SLOT_STEP
        by := SHOP_BUY_BUTTON[2] + (n - 1) * SHOP_SLOT_STEP
        hasName := PixelSeen(COLOR_SHOP_NAME, SHOP_NAME_LEFT, y1, SHOP_NAME_LEFT + 30, y2, 20)
            || PixelSeen(COLOR_SHOP_BUY, 537, by - 4, 543, by + 4, 10)
        found := ""
        for item in SHOP_ITEMS {
            if used.Has(item.key)
                continue
            if ShopNameSeen(item, y1, y2) {
                found := item, used[item.key] := true
                break
            }
        }
        slots.Push({ item: found, hasName: hasName || found != "", row: [y1, y2] })
    }
    return slots
}

; The item name, starting at the left edge of the names (so "Axe" is not read
; inside "Glacial Axe", "Bow" inside "Elf Bow"...). Exact search only.
ShopNameSeen(item, y1, y2) {
    if item.HasOwnProp("desc")
        return ShopDescSeen(item.desc, y1)
    patterns := SHOP_NAMES_V2.Has(item.key) ? SHOP_NAMES_V2[item.key].Clone() : []
    patterns.Push(item.pattern)
    for pic in patterns {
        w := RegExMatch(pic, "\$(\d+)\.", &m) ? Integer(m[1]) : 120
        zone := [SHOP_NAME_LEFT + SCREEN_TO_CLIENT_X, y1 + SCREEN_TO_CLIENT_Y,
                 SHOP_NAME_LEFT + w + SCREEN_TO_CLIENT_X, y2 + SCREEN_TO_CLIENT_Y]
        if SeenExact(pic, zone)
            return true
    }
    return false
}

; Mythic: its white description, under the (rainbow) name, left of the price
; button (13/12/2026 captures: lines from y1 + 15 to y1 + 25)
ShopDescSeen(pics, y1) {
    zone := [428 + SCREEN_TO_CLIENT_X, y1 + 8 + SCREEN_TO_CLIENT_Y,
             535 + SCREEN_TO_CLIENT_X, y1 + 40 + SCREEN_TO_CLIENT_Y]
    for pic in pics
        if SeenExact(pic, zone)
            return true
    return false
}

; "buy", "not ticked" or "cheaper bundle next to it: not bought" (skipIfNear:
; looked for in the slot of the item only)
ShopSlotState(s) {
    item := s.item
    if !(AppConfig.ShopBuy.Has(item.key) && AppConfig.ShopBuy[item.key])
        return "not ticked"
    if item.HasOwnProp("skipIfNear") {
        zone := [380 + SCREEN_TO_CLIENT_X, s.row[1] - 5 + SCREEN_TO_CLIENT_Y,
                 610 + SCREEN_TO_CLIENT_X, s.row[2] + 25 + SCREEN_TO_CLIENT_Y]
        for rule in item.skipIfNear
            if SeenExact(rule.pattern, zone)
                return "cheaper bundle next to it: not bought"
    }
    return "buy"
}

ShopSlotPoint(pt, n) => [pt[1], pt[2] + (n - 1) * SHOP_SLOT_STEP]

ShrineMenuSelect() {
    if (ShrinePoints() >= 0)
        BetterClick(420, 400) ; accept
    else
        BetterClick(540, 400) ; refuse
}

; The first item found + the first curse found give the score. The log lists
; every item and curse recognized (12/12/2026: to see when one is missing or a
; picture matches the wrong one); item or curse not recognized: picture in Debug.
ShrinePoints() {
    points := 0, items := [], curses := []
    for entry in SHRINE_ITEMS {
        if ShrineEntrySeen(entry) {
            if !items.Length
                points += ShrineScore(entry[1])
            items.Push(entry[1] " " Signed(ShrineScore(entry[1])))
        }
    }
    for entry in SHRINE_CURSES {
        if ShrineEntrySeen(entry) {
            if !curses.Length
                points += ShrineScore(entry[1])
            curses.Push(entry[1] " " Signed(ShrineScore(entry[1])))
        }
    }
    line := "Shrine: item " (items.Length ? JoinList(items) : "NOT RECOGNIZED")
        . ", curse " (curses.Length ? JoinList(curses) : "NOT RECOGNIZED")
        . (items.Length > 1 || curses.Length > 1 ? " (several seen: the first one counts)" : "")
        . " -> " points (points >= 0 ? ", accept" : ", refuse")
    missing := !items.Length || !curses.Length
    if (path := DungeonShot(missing ? "ShrineNotRecognized" : "Shrine", "shrine", "⛩️ Dungeon - shrine", line, missing))
        line .= " (capture: " path ")"
    AddToLog(line)
    Sleep(500)
    return points
}

; Last room: the chests are opened, then "Finish". Last room = the boss room was
; entered (the chest menu that follows is opened directly, 12/12/2026), or the
; "Leave Dungeon?" pop-up shows after "Continue".
ChestMenuSelect(replaying := false) {
    global BossRoomEntered
    if (path := DungeonShot(BossRoomEntered ? "ChestMenuLast" : "ChestMenu", "chests", BossRoomEntered ? "" : "🧰 Dungeon - chest menu"
        , BossRoomEntered ? "Chest menu after the boss room" : "Chest menu"))
        AddToLog("Chest menu saved: " path)
    if BossRoomEntered {
        AddToLog("Chest menu after the boss room: opening every chest directly")
    } else {
        ClickWait(PT_DUNGEON_CONTINUE[1], PT_DUNGEON_CONTINUE[2], 700)
        if !SeenAny(LEAVE_POPUP_PATTERNS, [0, 0, 800, 600]) {
            AddToLog('Chest menu: no "Leave Dungeon?" pop-up, not the last room')
            return
        }
        AddToLog('Last room: "Leave Dungeon?" pop-up seen, Cancel, then opening every chest')
        ClickWait(480, 340, 500) ; cancel
    }
    BossRoomEntered := false

    SendChestMenuWebhook()   ; screenshot of the last chest menu, chests not opened yet
    OpenAllChests([570, 255], NoMoreChestsText, R_NO_MORE_CHESTS, PT_DUNGEON_CHEST_BTN, replaying, "no more chests")
    OpenAllChests([570, 320], NoMoreRareChestsText, R_NO_MORE_RARE_CHESTS, PT_DUNGEON_LOBBY_2, replaying, "no more rare chests")
    ClickWait(PT_DUNGEON_CONTINUE[1], PT_DUNGEON_CONTINUE[2], 500)
    ClickWait(320, 344, 500) ; Finish (green button 250-392, 327-360)
}

; Opens chests until the "no more chests" text shows up. One click per chest on
; its button, then every item received is passed: "(Click anywhere to continue)"
; seen -> one click on a neutral spot, about every 0.25 s, until the "OPEN
; CHESTS" menu is back (a Mythic shows several seconds before it can be passed).
; No click while the menu is shown: blind clicks used to close it or to open an
; extra chest that was not counted (12/12/2026). Menu really gone: reopened
; (log + picture of the screen in Debug\chests).
OpenAllChests(chestButton, doneText, doneRegion, lobbyDungeonButton, replaying, doneMessage) {
    opened := 0, items := 0
    loop 1000 {
        if SeenAny(LEAVE_POPUP_PATTERNS) {
            ClickWait(480, 340, 300) ; cancel
        }
        if !SeenAny(CHEST_MENU_PATTERNS) {
            items += SkipRewards()
            if !SeenAny(CHEST_MENU_PATTERNS) {
                path := DungeonShot("ChestMenuClosed", "chests", "🧰 Dungeon - chest menu", "Chest menu closed: " opened " chests opened, " items " items passed")
                AddToLog("Chest menu closed" (path ? " (capture: " path ")" : ""))
                reopen := replaying ? PT_DUNGEON_IN_GAME : lobbyDungeonButton
                t0 := A_TickCount
                loop 3 {
                    ClickWait(reopen[1], reopen[2], 300)
                    if WaitChestMenu(2000)
                        break
                }
                AddToLog("Chest menu reopened in " Round((A_TickCount - t0) / 1000, 1) " s")
            }
        }
        Sleep(150)
        if Seen(doneText, doneRegion) {
            AddToLog(doneMessage " (" opened " opened, " items " items passed)")
            break
        }
        ClickWait(chestButton[1], chestButton[2], 250)
        opened++
        items += SkipRewards()
    }
}

; Passes the items shown after a chest until the "OPEN CHESTS" menu is back
; (20 s at most). Returns the number of items passed.
SkipRewards() {
    passed := 0, t0 := A_TickCount
    while (A_TickCount - t0 < 20000) {
        if SeenAny(CHEST_MENU_PATTERNS)
            return passed
        if Seen(ClickToContinueText) {
            ClickWait(PT_REWARD_SKIP[1], PT_REWARD_SKIP[2], 250)
            passed++
        } else {
            Sleep(100)   ; item still appearing (Mythic: longer)
        }
    }
    return passed
}

; true as soon as the "OPEN CHESTS" menu is seen, false after timeoutMs
WaitChestMenu(timeoutMs) {
    t0 := A_TickCount
    loop {
        if SeenAny(CHEST_MENU_PATTERNS)
            return true
        if (A_TickCount - t0 >= timeoutMs)
            return false
        Sleep(50)
    }
}

; ==============================================================================
; Dungeon keys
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
