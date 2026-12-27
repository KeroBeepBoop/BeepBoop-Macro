; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Watchdog.ahk - restarts BeepBoop Macro when it crashed or froze
; ==============================================================================
; Started (hidden, no tray icon) by the macro when "Restart the macro if it
; crashes..." is on (Lib/Remote.ahk). Its own process: it still runs when the
; macro died. Every CHECK_MS it reads Lib\Settings\watchdog.ini, written by
; the macro:
;   Pid      the macro's process        Exit     1: closed on purpose -> leave
;   Beat     last sign of life (UTC)    Enabled  0: option off -> leave
;   Running  a run was going on         Paused   1: paused, no freeze check
;   Restarts restart times of the last hour (shared with the macro)
;   Session  Windows session of the macro: another one than ours -> leave (the
;            macro there has its own watchdog)
; Process gone (twice in a row: a Stop / restart starts a new one meanwhile)
; -> the macro is started again (--resume if it was running). No sign of life
; for HUNG_S while not paused -> closed and started again (not right after the
; PC woke up: the macro's last sign of life is from before the sleep). At most
; RESTART_MAX_PER_HOUR restarts an hour, then a Discord message and it stops.
; The new copy does not start (22/12/2026: it writes its Pid when it does):
; START_TRIES tries, then a Discord message with the reason.
; Never touches the mouse, the keyboard or Roblox.
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#Include %A_ScriptDir%\Helper.ahk

global STATE_INI := A_ScriptDir "\Settings\watchdog.ini"
global CHECK_MS := 15000
global HUNG_S := 180
global RESTART_MAX_PER_HOUR := 5
global START_TRIES := 3
global START_WAIT_MS := 60000      ; a new copy writes its Pid within a few seconds
global goneSince := 0, gonePid := 0
global started := 0                ; copy just started: { pid, tick, tries, why, error }
global lastCheck := A_TickCount    ; the PC slept: a check much later than CHECK_MS (Check)

ProcessSetPriority("BelowNormal")
loop {
    WaitQuietly(CHECK_MS)
    if NewerCopyOpen()
        ExitApp()
    try Check()                    ; a file that can't be read or written for a moment: next time
}

Check() {
    global goneSince, gonePid, lastCheck, started
    ; PC woke up (21/12/2026): the macro's last Beat is from before the sleep,
    ; its heartbeat may come right after this check. No freeze check this time.
    ; (A_TickCount goes on during sleep: the gap is seen.)
    woke := (A_TickCount - lastCheck > CHECK_MS * 3)
    lastCheck := A_TickCount
    st := ReadState()
    if (st.exit || !st.enabled || (st.session != "" && st.session != WindowsSession()))
        ExitApp()
    if (st.pid = 0) {
        CheckStarted(st)
        return
    }
    started := 0
    if !ProcessExist(st.pid) {
        ; first time: wait one more check (a Stop / restart starts a new copy)
        if (gonePid != st.pid) {
            goneSince := A_TickCount, gonePid := st.pid
            return
        }
        Restart(st, "crash")
        return
    }
    goneSince := 0, gonePid := 0
    if woke
        return
    if (!st.paused && st.beat != "" && DateDiff(A_NowUTC, st.beat, "Seconds") > HUNG_S) {
        try ProcessClose(st.pid)
        Sleep(2000)
        Restart(st, "hung")
    }
}

ReadState() {
    r(key, def := "") => IniRead(STATE_INI, "State", key, def)
    pid := r("Pid", 0)
    return { pid: IsInteger(pid) ? Integer(pid) : 0, exit: r("Exit", 0) = 1, enabled: r("Enabled", 1) = 1,
             running: r("Running", 0) = 1, paused: r("Paused", 0) = 1, beat: r("Beat"),
             script: r("Script"), ahk: r("Ahk"), restarts: r("Restarts"), session: r("Session") }
}

WindowsSession() {
    DllCall("ProcessIdToSessionId", "UInt", ProcessExist(), "UInt*", &id := 0)
    return id
}

Restart(st, why) {
    global gonePid
    gonePid := 0
    keep := []
    for t in StrSplit(st.restarts, ",")
        if (t != "" && DateDiff(A_NowUTC, t, "Minutes") < 60)
            keep.Push(t)
    if (keep.Length >= RESTART_MAX_PER_HOUR)
        GiveUp("🛑 BeepBoop Macro " (why = "crash" ? "closed" : "frozen") " - too many restarts in one hour ("
            RESTART_MAX_PER_HOUR "), not restarted. Check it.")
    keep.Push(A_NowUTC)
    list := ""
    for t in keep
        list .= (list = "" ? "" : ",") t
    IniWrite(list, STATE_INI, "State", "Restarts")
    StartCopy(st, why, 1)
}

StartCopy(st, why, tries) {
    global started
    IniWrite(0, STATE_INI, "State", "Pid")          ; the new copy writes its own
    started := { pid: 0, tick: A_TickCount, tries: tries, why: why, error: LoadError(st) }
    if (started.error != "")
        return
    try {
        Run('"' st.ahk '" "' st.script '" --why=' why (st.running ? " --resume" : ""), A_ScriptDir "\..", , &pid)
        started.pid := pid
    } catch as e
        started.error := e.Message
}

; The copy started has not written its Pid
CheckStarted(st) {
    global started
    if !started
        started := { pid: 0, tick: A_TickCount, tries: 1, why: "crash", error: "" }
    if (started.error = "" && A_TickCount - started.tick < START_WAIT_MS)
        return
    try {
        if (started.pid && ProcessGetPath(started.pid) = st.ahk)      ; still ours, waiting on an error window...
            ProcessClose(started.pid)
    }
    if (started.tries >= START_TRIES)
        GiveUp("🛑 BeepBoop Macro closed and could not be started again (" START_TRIES " tries)"
            (started.error != "" ? ": " started.error : "") ". Check the PC.")
    StartCopy(st, started.why, started.tries + 1)
}

; Would the macro load? "" = yes, else the error. Loaded only, not run, no window.
LoadError(st) {
    if (st.script = "" || !FileExist(st.script))
        return "its file Macro.ahk was not found"
    if (st.ahk = "" || !FileExist(st.ahk))
        return "AutoHotkey was not found"
    try {
        check := ComObject("WScript.Shell").Exec('"' st.ahk '" /ErrorStdOut /validate "' st.script '"')
        since := A_TickCount
        while (!check.Status && A_TickCount - since < 20000)
            Sleep(100)
        if !check.Status {                                   ; waits on a warning window
            ProcessClose(check.ProcessID)
            return ""
        }
        text := check.StdErr.ReadAll()
        if (check.ExitCode = 0 || InStr(text, "Script file not found"))
            return ""
    } catch
        return ""
    SplitPath(st.script, , &dir)
    text := StrReplace(Trim(RegExReplace(text, "\s+", " ")), dir "\")
    return "the macro does not load" (text != "" ? " (" SubStr(text, 1, 200) ")" : "")
}

GiveUp(text) {
    Notify(text)
    IniWrite(1, STATE_INI, "State", "Exit")
    ExitApp()
}

; Only when it gives up (the restarted macro says the rest itself): the bot
; channel in Bot mode, else the webhook of the active preset (none there: of
; the first preset of the playlist that has one)
Notify(text) {
    dir := A_ScriptDir "\Settings"
    discord := dir "\discord.ini"
    if ((account := Trim(IniRead(dir "\account.ini", "Account", "Name", ""))) != "")     ; several accounts: which one
        text := "**" account "** · " text
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        body := '{"content":"' JsonEsc(text) '"}'
        if (IniRead(discord, "Discord", "Mode", "Webhook") = "Bot") {
            channel := IniRead(discord, "Discord", "ChannelID", "")
            http.Open("POST", "https://discord.com/api/v10/channels/" channel "/messages", false)
            http.SetRequestHeader("Authorization", "Bot " IniRead(discord, "Discord", "BotToken", ""))
            http.SetRequestHeader("User-Agent", "DiscordBot (https://discord.gg/9Qub28VHY3, 2)")
        } else {
            presets := [IniRead(dir "\active.ini", "Meta", "ActivePreset", 1)], url := ""
            loop 6
                presets.Push(StrSplit(IniRead(dir "\playlist.ini", "Playlist", "Row" A_Index, "") ",", ",")[1])
            for preset in presets {
                url := Trim(IniRead(dir "\preset" preset ".ini", "System", "WebhookURL", ""))
                if RegExMatch(url, "i)^https://(?:ptb\.|canary\.)?discord(?:app)?\.com/api/webhooks/")
                    break
                url := ""
            }
            if (url = "")
                return
            http.Open("POST", url, false)
            http.SetRequestHeader("User-Agent", "BeepBoop Macro")
        }
        http.SetRequestHeader("Content-Type", "application/json")
        http.Send(body)
    }
}

JsonEsc(text) {
    text := StrReplace(text, "\", "\\")
    text := StrReplace(text, '"', '\"')
    return StrReplace(text, "`n", "\n")
}
