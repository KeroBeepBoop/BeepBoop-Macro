; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Tasks.ahk - To-do list: challenges, dungeon keys, infinite quests
; ==============================================================================
; toDoList items: "challenge", "buykeys" or an infinite stage name
; (e.g. "Planet Greenie"). They run before the selected activity.
; ==============================================================================

#Requires AutoHotkey v2.0

global toDoList := []

global R_QUEST_LIST    := [250, 250, 560, 530]
global PT_QUESTS       := [760, 260]
global PT_QUEST_DAILY  := [350, 150]
global PT_QUEST_INF    := [450, 150]
global PT_QUEST_LIST   := [400, 200]
global PT_QUEST_CLOSE  := [600, 100]

; Infinite quests the macro can pick up: [stage name, quest pattern] (v1.7 order)
global INFINITE_QUESTS := [
    ["Planet Greenie",   PlanetGreenieQuest],
    ["Walled City",      WalledCityQuest],
    ["Snowy Town",       SnowyTownQuest],
    ["Sand Village",     SandVillageQuest],
    ["Navy Bay",         NavyBayQuest],
    ["Fiend City",       FiendCityQuest],
    ["Spirit World",     SpiritWorldQuest],
    ["Ant Kingdom",      AntKingdomQuest],
    ["Magic Town",       MagicTownQuest],
    ["Haunted Academy",  HauntedAcademyQuest],
    ["Magic Hills",      MagicHillsQuest],
    ["Space Center",     SpaceCenterQuest],
    ["Alien Spaceship",  AlienSpaceshipQuest],
    ["Fabled Kingdom",   FabledKingdomQuest],
    ["Ruined City",      RuinedCityQuest],
    ["Puppet Island",    PuppetIslandQuest],
    ["Virtual Dungeon",  VirtualDungeonQuest],
    ["Snowy Kingdom",    SnowyKingdomQuest],
    ["Dungeon Throne",   DungeonThroneQuest],
    ["Mountain Temple",  MountainTempleQuest],
    ["Rain Village",     RainVillageQuest],
    ["Shibuya District", ShibuyaDistrictQuest]
]
global MAX_QUEUED_QUESTS := 3

RunTask(task) {
    ForgetActivity()      ; no Stadium leftover (Navigation.ahk)
    switch task {
        case "challenge": GoToChallenges()
        case "buykeys":   GoToBuyKeys()
        default:          GoToInfinite(task)
    }
}

; Called very often: queues time based tasks (challenges, dungeon keys)
; and runs the buffer activations that are due
CheckScheduledTasks() {
    GuestNewMatch()       ; guest of a party: the host is already in the next match (Party.ahk)
    LeavePartyTick()      ; "Leave party?" (Party.ahk)
    CheckChallengeAvailable()
    CheckBuyKeys()
    TimeStopTick()        ; Heaven's Stadium: the time stop charm (TimeStop.ahk)
    BufferTick()          ; buffer activations due soon (Buffer.ahk)
    RukiaTick()           ; Rukia auto ability ON, 21 s apart (Rukia.ahk)
    BufferTick()          ; a cast that let a Rukia go first
    StadiumWallTick()     ; Heaven's Stadium: broken walls placed again (StadiumWalls.ahk)
    StadiumDefenseTick()  ; ... and, in another player's match, the defenses left (StadiumWalls.ahk)
    StadiumHordesTick()   ; ... and "Auto Hordes" back on YES (StadiumWalls.ahk)
    SurvivalWaveTick()    ; Survival: wave number read (SurvivalWaves.ahk)
}

; Challenges (every 30 min) and key shop (every 3 h): the slot of the day last
; seen. Queued once per slot, also when the macro was busy during its first
; minute; a task taken in that minute is not queued again (audit 22/12/2026).
global lastChallengeSlot := ""
global lastKeySlot       := ""

; true once for each new slot. First look since Start (last = ""): only in the
; first minute of the slot (isStart), as before.
NewTimeSlot(slot, isStart, &last) {
    isNew := last = "" ? isStart : slot != last
    last := slot
    return isNew
}

; Challenges reset at :00 and :30
CheckChallengeAvailable() {
    global lastChallengeSlot
    if !AppConfig.DoChallenges {
        lastChallengeSlot := ""
        return false
    }
    now := FormatTime(, "yyyyMMddHHmm"), minute := Integer(SubStr(now, 11, 2))
    isNew := NewTimeSlot(SubStr(now, 1, 10) (minute >= 30 ? "b" : "a"), Mod(minute, 30) = 0, &lastChallengeSlot)
    if AlreadyInArray(toDoList, "challenge")
        return true
    if !isNew
        return false
    AddToLog("challenge Available")
    toDoList.Push("challenge")
    return true
}

; Dungeon key shop refreshes every 3 hours. Only with the Dungeon activity
; (user 20/12/2026).
CheckBuyKeys() {
    global lastKeySlot
    if (!AppConfig.BuyKeys || AppConfig.Mode != "Dungeon") {
        lastKeySlot := ""
        return false
    }
    now := FormatTime(, "yyyyMMddHHmm"), hour := Integer(SubStr(now, 9, 2)), minute := Integer(SubStr(now, 11, 2))
    isNew := NewTimeSlot(SubStr(now, 1, 8) "-" hour // 3, Mod(hour, 3) = 0 && minute = 0, &lastKeySlot)
    if AlreadyInArray(toDoList, "buykeys")
        return true
    if !isNew
        return false
    AddToLog("Let's buy keys")
    toDoList.Push("buykeys")
    return true
}

; ==============================================================================
; Quests
; ==============================================================================
CheckQuests() {
    Sleep(100)
    FindWeeklyPopUp()                   ; over the Quests button (Navigation.ahk)
    ClickWait(PT_QUESTS[1], PT_QUESTS[2], 1000)
    ClaimQuestReward()

    ClickPoint(PT_QUEST_DAILY)
    AddToLog("Checking Daily Quests")
    Sleep(1000)
    if !Seen(QuestTabCompleted) {
        ClickWait(PT_QUEST_LIST[1], PT_QUEST_LIST[2], 100)
        loop 3 {
            ClaimQuestReward()
            SendInput("{WheelDown 1}")
            Sleep(300)
        }
    }
    Sleep(100)

    ClickPoint(PT_QUEST_INF)
    AddToLog("Checking Infinite Quests")
    Sleep(1000)
    if !Seen(QuestTabCompleted) {
        ClickWait(PT_QUEST_LIST[1], PT_QUEST_LIST[2], 100)
        loop 5 {
            if Seen(claim) {
                loop 4 {
                    ClaimQuestReward()
                }
            }
            SendInput("{WheelDown 1}")
            Sleep(300)
        }
        Sleep(1000)
        if (toDoList.Length = 0)
            QueueInfiniteQuests()
    }
    Sleep(100)
    ClickWait(PT_QUEST_CLOSE[1], PT_QUEST_CLOSE[2], 1000)
}

ClaimQuestReward() {
    if Seen(claim, R_FULL, &x, &y) {
        AddToLog("claimed reward")
        ClickFound(x, y)                ; FindText().Click would click the macro coordinates, not where Roblox is
        Sleep(300)
    }
}

; Scrolls back up the infinite quest list and queues up to 3 quest maps
QueueInfiniteQuests() {
    loop 6 {
        for quest in INFINITE_QUESTS {
            stageName := quest[1]
            if !AlreadyInArray(toDoList, stageName) && SeenExact(quest[2], R_QUEST_LIST) {
                AddToLog("Found " stageName " Quest")
                toDoList.Push(stageName)
                if (toDoList.Length >= MAX_QUEUED_QUESTS)
                    return
            }
        }
        Sleep(100)
        SendInput("{WheelUp 1}")
    }
}
