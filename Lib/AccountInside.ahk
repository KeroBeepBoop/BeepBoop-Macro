; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/AccountInside.ahk - this macro, one of several accounts (22/12/2026)
; ==============================================================================
; User: "a way to macro on several accounts, very simple to use". The window
; Accounts.ahk (main desktop of the PC) opens one Windows account per Roblox
; account, each with its own copy of the macro. Here, the macro's side:
;   account.ini   made by that window; no file = the macro alone, nothing changes.
;                 Name: shown in the title bar and on Discord. All the accounts
;                 can share a bot and its channel: "!stop" is for all of them,
;                 "!<name> stop" for this one. Ready = 0: first steps to show.
;                 User: its Windows account. The same folder opened by another
;                 one is a macro alone: no order, nothing said to that window
;   command.ini   an order of that window (name, start, stop, restart): read
;                 every second, deleted, then done. close: AccountAgent.ahk
;   watchdog.ini  Text, Note: what that window says about this account. Place:
;                 where the macro window is, only it is shown (DesktopWindow.ahk).
;                 Orders = 1 (InitRemote): this macro reads command.ini (since
;                 v2.4 of 22/12)
; AccountAgent.ahk stays in the desktop and opens the macro again on an order.
; The name (often the Windows account's) is never written in the log file.
; ==============================================================================

#Requires AutoHotkey v2.0

global ACCOUNT_INI    := SETTINGS_DIR "\account.ini"
global COMMAND_INI    := SETTINGS_DIR "\command.ini"
global COMMAND_OLD_S  := 600          ; an order not read for so long (macro closed, paused) is forgotten
global ACCOUNT_AGENT  := A_ScriptDir "\Lib\AccountAgent.ahk"
global accountName := ""              ; "" = the macro alone
global accountElsewhere := ""         ; the Windows account whose macro this is, when it is not this one
global accountNote := ""              ; what a start asked by that window is doing, or why it did not work
global ACCOUNT_OPENING := "Opening Roblox..."

; Before the window is built (its title)
LoadAccount() {
    global accountElsewhere := "", accountName := Trim(IniRead(ACCOUNT_INI, "Account", "Name", ""))
    whose := Trim(IniRead(ACCOUNT_INI, "Account", "User", ""))
    if (whose != "" && whose != A_UserName && WindowsUserHere(whose))
        accountElsewhere := whose, accountName := ""
}

; A Windows account of this PC (deleted, or the folder copied from another PC: no)
WindowsUserHere(user) {
    sid := Buffer(68, 0), size := 68, domain := Buffer(512, 0), length := 256, use := 0
    return DllCall("advapi32\LookupAccountNameW", "Ptr", 0, "Str", A_ComputerName "\" user, "Ptr", sid, "UInt*", &size,
                   "Ptr", domain, "UInt*", &length, "Int*", &use) && use = 1
}

InitAccount() {
    global accountNote
    for arg in A_Args
        if (arg = "--start" && accountName != "") {      ; "restart": files changed, then start
            accountNote := ACCOUNT_OPENING
            SetTimer(AccountStart, -2500)
        }
    WriteWatchdogState(Map("Note", AccountNoteText(), "Text", accountName != "" ? AccountText() : "", "Need", ""))
    SetTimer(AccountPoll, 1000)       ; always: that window may name this macro later
    if (accountElsewhere != "")
        AddToLog("This macro is the one of another Windows account (Accounts window). Opened here, it plays here: to start that account, use Start in the Accounts window.")
    if (accountName = "")
        return
    StartAccountAgent()
    if !AccountReady()
        SetTimer(AccountFirstSteps, -1500)
}

; One is enough: a second one leaves by itself
StartAccountAgent() {
    if FileExist(ACCOUNT_AGENT)
        try Run('"' A_AhkPath '" "' ACCOUNT_AGENT '"', A_ScriptDir "\Lib")
}

AccountReady() => accountName = "" || IniRead(ACCOUNT_INI, "Account", "Ready", 1) != 0

; ==============================================================================
; Orders of the Accounts window
; ==============================================================================
AccountPoll() {
    brief := BriefThread()
    static asked := 0, place := "?"
    if (place != (new := WindowPlace()))
        WriteWatchdogState(Map("Place", place := new))
    if !FileExist(COMMAND_INI)
        return
    order := IniRead(COMMAND_INI, "Command", "Do", ""), at := IniRead(COMMAND_INI, "Command", "At", "")
    if ((whose := IniRead(COMMAND_INI, "Command", "User", "")) != "" && whose != A_UserName)
        return                        ; for the same folder in another desktop
    age := at ~= "^\d{14}$" ? Abs(DateDiff(A_NowUTC, at, "Seconds")) : COMMAND_OLD_S + 1
    if (order ~= "^clos" && age <= COMMAND_OLD_S) {      ; done by AccountAgent.ahk: nothing here can hold it back
        if (order = "close" && age >= 5 && A_TickCount - asked > 10000)
            asked := A_TickCount, StartAccountAgent()    ; it is not there
        return
    }
    rest := IniRead(COMMAND_INI, "Command", "Rest", 0) = 1
    try FileDelete(COMMAND_INI)
    catch as e {                      ; still there: later, never done twice
        static said := ""
        if (said != at && age >= 5)
            said := at, AddToLog("The Accounts window asked: " order ", but this Windows account can't write in the folder of its macro (" e.Message "). Close and open the Accounts window: it repairs it.")
        return
    }
    if (age > COMMAND_OLD_S)
        return
    LoadAccount()
    ; each in its own thread: the next order is read meanwhile
    switch order {
        case "name":                  ; named or renamed by that window
            StartAccountAgent()
            RemoteHeartbeat()
        case "start":
            SetTimer(AccountStart, -50)
        case "stop":
            AddToLog("Stop asked by the Accounts window" (rest ? ": Roblox closed, this desktop stays open while the others play" : ""))
            SetTimer(rest ? AccountRest : StopMacro, -50)
        case "restart":
            AddToLog("New files: restart asked by the Accounts window")
            SetTimer(() => RestartMacro("--start"), -50)
    }
}

; Stopped while another account plays: the desktop stays (closed, it would make
; Roblox crash in the other one), Roblox gives its memory back
AccountRest() {
    CloseRobloxWindow()
    StopMacro()
}

; Where this window is on its desktop, "" = minimized
WindowPlace() {
    x := y := w := h := 0
    return SafeWinGetMinMax(ui.win) != -1 && SafeWinGetPos(&x, &y, &w, &h, ui.win) ? x "," y "," w "," h : ""
}

; Roblox opened if needed, the lobby, then Start
AccountStart() {
    static going := false
    if (isRunning || going)
        return
    if !AccountReady() {
        AccountFirstSteps()
        return
    }
    going := true
    AddToLog("Start asked by the Accounts window")
    AccountSays(ACCOUNT_OPENING)
    trouble := "Not started: error, see its log."
    try {
        trouble := !RobloxInstalled() ? InstallThenSignIn()
                 : !ReachLobby() ? "Not started: no lobby. Is Roblox signed in there?" : ""
    } finally {
        going := false
        if (trouble != "")
            AccountSays(trouble)
    }
    if (trouble = "")
        SetTimer(AccountGo, -50)
    else
        RemoteNotify("❌ Not started", trouble, RobloxHwnd() != 0)
}

; Start in a new account: Roblox first. It then waits for the user, who signs in once
InstallThenSignIn() {
    if (InstallRoblox() != "")
        return "Not started: Roblox was not installed, see its log."
    OpenGameHere()
    return "Not started: sign in to Roblox there, then Start."
}

; The note stays unwritten when it starts (AccountNoteText): StartMacro comes
; back, or waits for a click, only when it did not
AccountGo() {
    if StartMustWait(AccountGo)
        return
    global accountNote := "Not started: see its desktop."
    StartMacro()
    RemoteHeartbeat()
}

AccountSays(note) {
    global accountNote := note
    RemoteHeartbeat()
}


; What that window shows, written with the heartbeat (Remote.ahk)
AccountText() {
    return isRunning ? PresetLabel() " - " stats.wins " W, " stats.losses " L - " FormatDuration(MacroStartTime) : PresetLabel()
}

AccountNoteText() => !AccountReady() ? "First steps to do in its desktop." : isRunning ? "" : accountNote

; ==============================================================================
; First time in this Windows account
; ==============================================================================
AccountFirstSteps() {
    static shown := false
    if shown
        return
    shown := true, ready := RobloxInstalled()
    steps := ready ? [] : [["Install Roblox", "Button below: it does it all, in a few minutes. Its progress is in the log of the macro."]]
    steps.Push(["Sign in to Roblox", "With the account that plays here. Open the game and wait for the lobby."],
               ["Check the settings", "They are a copy of your other macro: preset, units, keys. The in-game team is to choose again."],
               ["Press Start", "Next time, Start in the Accounts window does it all: Roblox, the lobby, the macro."])
    PopupGuide("BeepBoop Macro - New account", "The desktop of " accountName ", with its own copy of the macro. To do once:",
        steps, 0, [ready ? ["Open the Game", (*) => OpenGameHere()] : ["Install Roblox", (*) => SetTimer(InstallFromGuide, -10)]])
    try IniWrite(1, ACCOUNT_INI, "Account", "Ready")
    shown := false
    RemoteHeartbeat()
}

; Its links open a Roblox that is there
RobloxInstalled() {
    try return RegExMatch(RegRead("HKCR\roblox\shell\open\command"), '^"([^"]+)"', &m) && FileExist(m[1]) != ""
    return false
}

InstallFromGuide() {
    if RobloxInstalled() {
        OpenGameHere()
        return
    }
    why := InstallRoblox()
    AccountSays("")
    if (why = "it is being installed")
        return
    if (why = "")
        OpenGameHere()
    Popup(why = "" ? "Roblox is installed. It opens now: sign in with the account that plays here."
        : "Roblox was not installed: " why ".", "BeepBoop Macro - Install Roblox", why = "" ? 0x40 : 0x30)
}

OpenGameHere() {
    try LaunchRoblox()
    catch as e
        AddToLog("Roblox not launched: " e.Message)
}

; System tab > Several Accounts
ShowAccounts(*) {
    path := A_ScriptDir "\Accounts.ahk"
    if (InAccountDesktop() || !FileExist(path)) {
        Popup("Several Roblox accounts at once: one Windows account of this PC for each, with its own macro.`n`n"
            . (FileExist(path) ? WrongDesktopText() "`n`nFile to open there:`n" path : "Accounts.ahk is not in the folder of the macro."),
            "BeepBoop Macro - Several accounts", 0x40)
        return
    }
    try Run('"' A_AhkPath '" "' path '"', A_ScriptDir)
    catch as e
        AddToLog("Accounts window not opened: " e.Message)
}

; ==============================================================================
; Discord: one channel for all the accounts
; ==============================================================================
; "!roblox2 stop" -> "!stop" for the macro of this name (spaces don't count);
; the others don't know this command and stay silent. Any other text: unchanged
; (also when the account has the name of a command).
AccountOrder(text) {
    if (accountName = "")
        return text
    for prefix in BOT_PREFIXES
        if (SubStr(text, 1, StrLen(prefix)) = prefix && RegExMatch(SubStr(text, StrLen(prefix) + 1), "s)^(\S+)\s+[!/]?(\S.*)$", &m)
            && m[1] = StrReplace(accountName, " ") && BotCommandName(prefix m[1]) = "")
            return prefix m[2]
    return text
}

; Who answers, "" = the macro alone
AccountTag() => accountName = "" ? "" : "**" accountName "** · "
