; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/AccountAgent.ahk - stays in the desktop of an account (22/12/2026)
; ==============================================================================
; Several accounts at once (Accounts.ahk): a program can't open another one in
; the desktop of another Windows account. This one is already in it, without a
; window, and opens the macro there:
;   --open   started with the desktop (its Startup folder): opens the macro,
;            unless the desktop was asked to close meanwhile. In a new account
;            it also starts AccountTidy.ahk
;   then     an order of the Accounts window waits (command.ini) and the macro
;            is closed: opens it, it reads the order itself
;   close    done here, never by the macro: a pop-up, a pause or a freeze there
;            would hold it back. Closes the macro, then signs this desktop out.
; Never touches the mouse, the keyboard or Roblox.
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Force                       ; the macro starts it again each time: the newest one stays
#NoTrayIcon
#Include %A_ScriptDir%\Helper.ahk

global COMMAND_INI := A_ScriptDir "\Settings\command.ini"
global COMMAND_OLD_S := 600                 ; as the macro (AccountInside.ahk)
global OPEN_WAIT_MS := 20000                ; the macro opened: it reads the order within a few seconds
global opened := 0

SplitPath(A_ScriptDir, , &MACRO_DIR)
DetectHiddenWindows(true)
SetTitleMatchMode(1)                        ; title starts with
if (IniRead(COMMAND_INI, "Command", "Do", "") = "closing" && OrderForMe())      ; done: this is the next time
    try FileDelete(COMMAND_INI)
for arg in A_Args {
    if (arg != "--open" || (ReadOrder() = "close" && OrderForMe()))
        continue
    if !MacroOpen()
        OpenMacro()
    if (IniRead(A_ScriptDir "\Settings\account.ini", "Account", "Tidy", 0) != 0)
        try Run('"' A_AhkPath '" "' A_ScriptDir '\AccountTidy.ahk"', A_ScriptDir)
}
loop {
    WaitQuietly(2000)
    if (Mod(A_Index, 15) = 1 && NewerCopyOpen())
        ExitApp()
    try LookForOrder()             ; a file that can't be read for a moment: next time
}

; The main (hidden) window of a script has its path as title
MacroOpen() => WinExist(MACRO_DIR "\Macro.ahk ahk_class AutoHotkey") != 0

OpenMacro() {
    global opened := A_TickCount
    try Run('"' A_AhkPath '" "' MACRO_DIR '\Macro.ahk"', MACRO_DIR)
}

; The folder can be open in another Windows account too: only the one named in the
; order takes it (25/12/2026)
OrderForMe() {
    who := IniRead(COMMAND_INI, "Command", "User", "")
    return who = "" || who = A_UserName
}

; "" = none, or too old
ReadOrder() {
    at := IniRead(COMMAND_INI, "Command", "At", "")
    if (!(at ~= "^\d{14}$") || Abs(DateDiff(A_NowUTC, at, "Seconds")) > COMMAND_OLD_S)
        return ""
    return IniRead(COMMAND_INI, "Command", "Do", "")
}

LookForOrder() {
    if !FileExist(COMMAND_INI)
        return
    if !OrderForMe()                        ; this desktop is not the one of the account: nothing to do here
        ExitApp()
    order := ReadOrder()
    if (order = "close") {
        CloseDesktop()
        return
    }
    if (MacroOpen() || order = "closing" || (opened && A_TickCount - opened < OPEN_WAIT_MS))
        return
    if (order = "start" || order = "restart") {
        OpenMacro()                         ; reads the order itself
        return
    }
    try FileDelete(COMMAND_INI)
}

; Signs out: closes all that is open in this Windows account. Never the main
; desktop of the PC. Not Shutdown(4) (22/12/2026, "I cant close it"): it first
; asks Windows for the right to turn the PC off, and gives up without a word
; when this account does not have it (read in AutoHotkey64.exe 2.0.26). Signing
; out needs no right.
CloseDesktop() {
    if MainDesktop() {
        try FileDelete(COMMAND_INI)
        return
    }
    try IniWrite("closing", COMMAND_INI, "Command", "Do")        ; once; the Accounts window says it meanwhile
    if MacroOpen()                                               ; as with its X: it saves its settings
        try WinClose(MACRO_DIR "\Macro.ahk ahk_class AutoHotkey", , 3)
    DllCall("SetProcessShutdownParameters", "UInt", 0x100, "UInt", 0)      ; Windows closes this program last: ForceOut can still run
    SetTimer(ForceOut, -8000)
    if DllCall("ExitWindowsEx", "UInt", 0x10, "UInt", 0)         ; EWX_LOGOFF, what does not answer is closed
        Said("signing out")
    else
        Said("ExitWindowsEx: error " A_LastError), ForceOut()
}

; Still here after 8 s: a program refused to close
ForceOut() {
    if !DllCall("Wtsapi32\WTSLogoffSession", "Ptr", 0, "UInt", 0xFFFFFFFF, "Int", 0)      ; this session
        Said("WTSLogoffSession: error " A_LastError)
}

; Kept for the log of the Accounts window, if the desktop is still there
Said(text) {
    try IniWrite(text, COMMAND_INI, "Command", "Said")
}

MainDesktop() {
    DllCall("ProcessIdToSessionId", "UInt", ProcessExist(), "UInt*", &session := 0)
    return session = DllCall("WTSGetActiveConsoleSessionId", "UInt")
}
