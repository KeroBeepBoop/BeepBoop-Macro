; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Helper.ahk - for the small programs that stay open out of sight
; ==============================================================================
; Watchdog.ahk and AccountAgent.ahk, one of each with every macro (26/12/2026).
; They look at a file now and then, and must take nothing from the PC meanwhile.
; ==============================================================================

#Requires AutoHotkey v2.0

; Waits without any work. While a script has a SetTimer, AutoHotkey wakes up 64 times a
; second to look at the time: 0.4 % of a core for each script. What Windows or another
; program sends (close, end of the Windows session) is still answered at once.
WaitQuietly(ms) {
    end := A_TickCount + ms
    while ((left := end - A_TickCount) > 0) {
        DllCall("MsgWaitForMultipleObjects", "UInt", 0, "Ptr", 0, "Int", false, "UInt", left, "UInt", 0x4FF, "UInt")
        Sleep(-1)
    }
}

; Is there another copy of this script, opened after this one? #SingleInstance Force closes
; one copy at most: when several macros had been opened within a few seconds, a second
; helper stayed for good (seen on 26/12/2026). The last one opened stays.
NewerCopyOpen() {
    me := ProcessExist(), mine := OpenedAt(me), newer := false
    hidden := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    for hwnd in WinGetList("ahk_class AutoHotkey") {
        try {
            if (InStr(WinGetTitle(hwnd), A_ScriptFullPath " - AutoHotkey") != 1)      ; title of a script's main window: its path
                continue
            pid := WinGetPID(hwnd), its := OpenedAt(pid)
            newer := newer || its > mine || (its = mine && pid > me)
        }
    }
    DetectHiddenWindows(hidden)
    return newer
}

; When a program was opened (0: not known)
OpenedAt(pid) {
    at := 0
    if (h := DllCall("OpenProcess", "UInt", 0x1000, "Int", false, "UInt", pid, "Ptr")) {
        DllCall("GetProcessTimes", "Ptr", h, "Int64*", &at, "Int64*", &x := 0, "Int64*", &y := 0, "Int64*", &z := 0)
        DllCall("CloseHandle", "Ptr", h)
    }
    return at
}
