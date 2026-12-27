; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/FpsLimit.ahk - option "Roblox at 30 FPS" (System tab)
; ==============================================================================
; 26/12/2026, the user: as little processor as possible. Roblox alone took 2
; whole cores, the macro 4 % of one: half the pictures = less work for Roblox.
; The game's own menu starts at 60. The number is written in its settings file,
; FramerateCap in GlobalBasicSettings_<n>.xml (-1 = the game's default, 60).
; Roblox reads it when it opens and writes the whole file again when it closes:
; so it is only written while Roblox is closed, else it would be lost.
; Its window closed, Roblox starts itself again without a window, near the clock
; (its own log, 26/12: "launched new process in systray mode"): RobloxEnds().
; Not known: does Roblox accept a number under 60? The log tells it, once Roblox
; has written its file again (FpsLimitKept, KeepFpsLimit).
; The option is the one of this Windows account (active.ini), not of a preset.
; Turned off: the number found before is put back.
; ==============================================================================

#Requires AutoHotkey v2.0

global FPS_LIMIT      := 30
global FPS_CLOSE_WAIT := 10000     ; ms at most for a Roblox just closed to end (it takes about 3 s)
global FPS_HIDDEN_MS  := 5000      ; ms without a window before a Roblox is closed for good (the one that ends needs about 3 s)
global FPS_HIDDEN_WAIT := 25000    ; ms at most for all that
global FPS_MORE_WAIT  := 35        ; ms: 2 pictures at 30 FPS last this much longer than at 60
global fpsLimit       := { on: false, slow: false, told: false }      ; slow: the Roblox open now may be at 30 FPS

LoadFpsLimit() {
    chosen := IniRead(ACTIVE_INI, "Roblox", "Fps30", "")
    if (chosen = "")                                                  ; a new folder of the macro: as Roblox is now
        chosen := RobloxAtLimit()
    fpsLimit.on := chosen = 1
    FpsSlow()
}

; Turned off with Roblox open: it stays at 30 FPS until it is closed
FpsSlow() {
    fpsLimit.slow := fpsLimit.on || IniRead(ACTIVE_INI, "Roblox", "FpsBefore", "") != ""
}

; Short wait for the game to show what the mouse, a click or a key just did
PictureWait(ms) => Sleep(ms + (fpsLimit.slow ? FPS_MORE_WAIT : 0))

; The box of the System tab
OnFpsBox(ctrl, *) {
    fpsLimit.on := ctrl.Value = 1, fpsLimit.told := false
    IniWrite(fpsLimit.on ? 1 : 0, ACTIVE_INI, "Roblox", "Fps30")
    if (!fpsLimit.on && RobloxAtLimit() && IniRead(ACTIVE_INI, "Roblox", "FpsBefore", "") = "")
        IniWrite(-1, ACTIVE_INI, "Roblox", "FpsBefore")               ; written by another folder of the macro (the game's menu has no 30): its default
    FpsSlow()
    why := KeepFpsLimit()
    if (why = "")
        return
    if (why != "open") {
        AddToLog("Roblox's FPS not changed: " why)
        return
    }
    if (isRunning || Popup("Roblox only reads this when it opens.`n`nClose it and open it again now?",
                           "BeepBoop Macro - Roblox FPS", 0x24) != "Yes") {
        AddToLog("Roblox's FPS change the next time the macro opens it.")
        return
    }
    CloseRobloxWindow()
    try LaunchRoblox()
    catch as e
        AddToLog("Roblox not launched: " e.Message)
}

; Puts the right number in Roblox's file, when it is not there. waitMs: Roblox
; was just closed, time for it to end. Returns "" = done or nothing to do,
; "open" = not now, Roblox is open (tried again by RemoteHeartbeat, every 15 s),
; else what is wrong.
KeepFpsLimit(waitMs := 0) {
    before := IniRead(ACTIVE_INI, "Roblox", "FpsBefore", "")          ; the number the macro took the place of
    if !IsInteger(before)
        before := ""
    if (!fpsLimit.on && before = "")
        return ""
    if !(path := RobloxSettingsFile())
        return "Roblox has no settings file yet, open it once."
    if ((now := FpsInFile(path)) = "")
        return "FramerateCap not found in " path
    if (fpsLimit.on && now = FPS_LIMIT) {
        FpsLimitKept(path)
        return ""
    }
    if (!fpsLimit.on && now != FPS_LIMIT) {                           ; chosen since then in the game's menu: left as it is
        ForgetFpsBefore()
        return ""
    }
    if (fpsLimit.on && before != "" && !fpsLimit.told) {
        fpsLimit.told := true
        AddToLog("Roblox did not keep the limit of " FPS_LIMIT " FPS: its settings say " FpsText(now) ".")
    }
    if RobloxOpenHere()                                               ; (it writes its file last: looked at again after that)
        return waitMs && RobloxEnds(waitMs) ? KeepFpsLimit() : "open"

    if fpsLimit.on
        IniWrite(now, ACTIVE_INI, "Roblox", "FpsBefore")
    if (why := WriteFps(path, fpsLimit.on ? FPS_LIMIT : before))
        return why
    if fpsLimit.on
        IniWrite(FileGetTime(path), ACTIVE_INI, "Roblox", "FpsWritten")
    else
        ForgetFpsBefore()
    AddToLog("Roblox set to " FpsText(fpsLimit.on ? FPS_LIMIT : before) " (" FpsText(now) " before).")
    return ""
}

; Roblox has written its file again since the macro did, and 30 is still there:
; told once
FpsLimitKept(path) {
    written := IniRead(ACTIVE_INI, "Roblox", "FpsWritten", "")
    if (written = "" || written = FileGetTime(path))
        return
    IniDelete(ACTIVE_INI, "Roblox", "FpsWritten")
    AddToLog("Roblox kept the limit of " FPS_LIMIT " FPS in its settings.")
}

ForgetFpsBefore() {
    for key in ["FpsBefore", "FpsWritten"]
        try IniDelete(ACTIVE_INI, "Roblox", key)
    FpsSlow()
}

FpsText(n) => n < 0 ? "its default, 60 FPS" : n = 0 ? "no limit" : n " FPS"

; ==============================================================================
; Roblox's settings file
; ==============================================================================
; The one of the player with the highest number (not the one of Studio)
RobloxSettingsFile() {
    best := "", high := -1
    loop files EnvGet("LOCALAPPDATA") "\Roblox\GlobalBasicSettings_*.xml"
        if (RegExMatch(A_LoopFileName, "i)^GlobalBasicSettings_(\d+)\.xml$", &m) && Integer(m[1]) > high)
            high := Integer(m[1]), best := A_LoopFilePath
    return best
}

; true: its file says 30
RobloxAtLimit() {
    path := RobloxSettingsFile()
    return path != "" && FpsInFile(path) = FPS_LIMIT
}

; "" = not there, or the file can't be read
FpsInFile(path) {
    try return RegExMatch(FileRead(path, "UTF-8-RAW"), '<int name="FramerateCap">\s*(-?\d+)\s*</int>', &m) ? m[1] : ""
    return ""
}

; Only this number changes. Returns "" or what is wrong
WriteFps(path, value) {
    try {
        text := FileRead(path, "UTF-8-RAW")
        if !InStr(text, "</roblox>", true)                            ; not the whole file
            return "Roblox's settings file is not complete."
        text := RegExReplace(text, '(<int name="FramerateCap">)[^<]*(</int>)', "${1}" value "${2}", , 1)
        out := FileOpen(path, "w", "UTF-8-RAW")
        out.Write(text), out.Close()
    } catch as e
        return "Roblox's settings file can't be written (" e.Message ")."
    return FpsInFile(path) = value ? "" : "Roblox's settings file did not take the number."
}

; A Roblox runs in this desktop, also while it closes or without a window
RobloxOpenHere() {
    there := RobloxSessions()                                         ; SecondDesktopCheck.ahk
    return there.Count ? there.Has(WindowsSession()) : ProcessExist("RobloxPlayerBeta.exe") != 0
}

; Its window was just closed: waits for its end, then closes the Roblox it left
; near the clock. Only the ones of this desktop without a window: never the one
; of another account. waitMs: for a window that stays. True: no Roblox here
RobloxEnds(waitMs) {
    start := A_TickCount, since := Map(), here := WindowsSession()
    while RobloxOpenHere() {
        shown := false
        for pid, session in RobloxProcesses() {
            if (session != here)
                continue
            if RobloxShown(pid) {
                shown := true
                if since.Has(pid)
                    since.Delete(pid)
            } else if !since.Has(pid)
                since[pid] := A_TickCount
            else if (A_TickCount - since[pid] >= FPS_HIDDEN_MS) {
                since.Delete(pid)
                if CloseRoblox(pid)
                    AddToLog("Roblox had stayed open near the clock: closed, so that its FPS can change.")
            }
        }
        if (A_TickCount - start >= (shown ? waitMs : FPS_HIDDEN_WAIT))
            return false
        Sleep(300)
    }
    return true
}

; It has a window the user can see, or a minimized one
RobloxShown(pid) {
    try {
        for hwnd in WinGetList("ahk_pid " pid) {
            if !(SafeWinGetStyle(hwnd) & 0x10000000)                  ; WS_VISIBLE
                continue
            if (SafeWinGetMinMax(hwnd) = -1 || (SafeWinGetPos(, , &w, &h, hwnd) && w * h > 10000))
                return true
        }
        return false
    }
    return true                                                       ; not known: left alone
}

CloseRoblox(pid) {
    try return ProcessClose(pid) != 0
    return false
}
