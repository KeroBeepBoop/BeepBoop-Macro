; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/SecondDesktopWindow.ahk - the window that shows the second desktop
; ==============================================================================
; Started by the macro (Lib/SecondDesktop.ahk), which closes itself then. Its
; own process: it stays while the macro inside restarts.
; The window and the Remote Desktop control in it: DesktopWindow.ahk. Connected
; here to the "child session" of this session. The macro starts in it by itself
; (RunOnce key of the registry, removed if it was not used).
;   X         asks, then logs the second desktop off (closes all it has open)
; SecondDesktopWindow.ahk --allow / --forbid (as administrator): allows (and
; starts Windows' Remote Desktop service) / no longer allows child sessions in
; Windows, then leaves.
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#Include %A_ScriptDir%\SecondDesktopCheck.ahk
#Include %A_ScriptDir%\AccountTools.ahk      ; MacroState
#Include %A_ScriptDir%\DesktopWindow.ahk

global STATE_INI  := A_ScriptDir "\Settings\second.ini"
global RUN_ONCE   := "HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce"
global RUN_NAME   := "BeepBoop Second Desktop"
global RUN_MAX    := 260                     ; longest command Windows runs from this key
global TITLE := "BeepBoop - Second Desktop"

if (A_Args.Length && (A_Args[1] = "--allow" || A_Args[1] = "--forbid")) {
    done := DllCall("Wtsapi32\WTSEnableChildSessions", "Int", A_Args[1] = "--allow", "Int")
    if (A_Args[1] = "--allow" && !RemoteDesktopRuns())
        try RunWait(A_WinDir "\System32\net.exe start TermService", , "Hide")
    ExitApp(done ? 0 : 1)
}

SetWorkingDir(A_ScriptDir)
OnExit(Leave)
IniWrite(ProcessExist(), STATE_INI, "State", "Pid")
IniWrite(ChildSession(), STATE_INI, "State", "Child")
bar.name := "Second Desktop", bar.folder := RegExReplace(A_ScriptDir, "i)\\Lib$")
BuildWindow(TITLE)
Connect()

; ==============================================================================
; The second desktop
; ==============================================================================
Connect() {
    now.connected := false, now.try++
    ShowPage("Opening the second desktop...", "Windows signs in to it with your account. It takes a few seconds.")
    try {
        if !screen
            AddScreen(ToSecondDesktop)
        if (ChildSession() = "")             ; not open yet: the macro starts with it
            StartMacroThere()
        try rdp.Connect()
        catch {                              ; a name is asked for, though it is not used
            rdp.Server := "localhost"
            rdp.Connect()
        }
    } catch as e
        Failed(e.Message)
}

; Windows session of the second desktop, "" = none
ChildSession() {
    id := 0
    try ok := DllCall("Wtsapi32\WTSGetChildSessionId", "UInt*", &id, "Int")
    catch
        ok := false
    return ok && id != 0xFFFFFFFF ? id : ""
}

ToSecondDesktop(control, settings, extended) {
    SetExtended(extended, "ConnectToChildSession", 0xB, -1)
    try SetExtended(extended, "EnableFrameBufferRedirection", 0xB, -1)       ; same PC: picture shared in memory
}

; The macro is started once, by Windows, when the second desktop opens
StartMacroThere() {
    SplitPath(A_ScriptDir, , &dir)
    command := '"' A_AhkPath '" "' dir '\Macro.ahk" --second'
    if (StrLen(command) <= RUN_MAX)
        RegWrite(command, "REG_SZ", RUN_ONCE, RUN_NAME)
}

ForgetMacroStart() {
    try RegDelete(RUN_ONCE, RUN_NAME)
}

Connected() {
    IniWrite(bar.session := ChildSession(), STATE_INI, "State", "Child")
    DesktopThere()
}

SignedIn() {
    IniWrite(bar.session := ChildSession(), STATE_INI, "State", "Child")
    SetTimer(ForgetMacroStart, -120000)      ; used by then, or it would start with the next Windows session
}

Disconnected(reason) {
    if now.leaving
        return
    if (now.connected && ChildSession() = "") {          ; signed out from the inside
        Finish()
        return
    }
    why := reason = 516 ? SecondDesktopTrouble(true) : ""       ; 516: nobody answers
    if (why = "")
        try why := Trim(RegExReplace(rdp.GetErrorDescription(reason, rdp.ExtendedDisconnectReason), "[ \t]*[\r\n]\s*", "`n"), " `t`n")
    Failed((why != "" ? why : "Disconnected.") "`nCode " reason)
}

Failed(why) {
    ForgetMacroStart()
    if now.hidden
        ShowWindow()
    ShowPage("The second desktop is not open", why, [["Try Again", Connect], ["Open the Macro Here", BackToMacro]])
}

BackToMacro() {
    SplitPath(A_ScriptDir, , &dir)
    try Run('"' A_AhkPath '" "' dir '\Macro.ahk"', dir)
    ExitApp()
}

; X of the window
AskClose(*) {
    if (now.leaving || !now.connected || ChildSession() = "")
        Finish()
    else
        ShowPage("Close the second desktop?", "The macro, Roblox and all that is open in it are closed.",
                 [["Go Back", ShowDesktop], ["Close It", LogOff]])
    return true
}

LogOff() {
    now.leaving := true
    ShowPage("Closing the second desktop...", "")
    child := ChildSession()
    if (child != "")
        DllCall("Wtsapi32\WTSLogoffSession", "Ptr", 0, "UInt", child, "Int", false)
    SetTimer(WaitLogOff.Bind(A_TickCount), 500)
}

WaitLogOff(since) {
    if (ChildSession() != "" && A_TickCount - since < 30000)
        return
    Finish()
}

Finish() {
    now.leaving := true
    ExitApp()
}

Leave(*) {
    ForgetMacroStart()
    if (IniRead(STATE_INI, "State", "Pid", 0) = ProcessExist())
        try FileDelete(STATE_INI)
    return 0
}
