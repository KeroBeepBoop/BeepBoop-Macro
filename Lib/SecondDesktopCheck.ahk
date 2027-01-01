; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/SecondDesktopCheck.ahk - why Windows does not open a second desktop
; ==============================================================================
; Used by the macro (SecondDesktop.ahk) and its window (SecondDesktopWindow.ahk),
; and by the Accounts window (is this the desktop of an account?).
; 22/12/2026, the user's PC: 3 tries, each cut after 16 s with "Code 516" =
; nobody answers. Windows' Remote Desktop service makes the door of the second
; desktops, if its licence allows them ("Max Debug Sessions": 1 on Windows Pro).
; RDP Wrapper (there TermWrap.dll) loads in front of this service and marks the
; licence as read without reading it: the number stays 0, so no door, PC
; restarted or not. Read in both programs, then seen by loading them in a test
; program: allowed = 1 without the wrapper, 0 with it. The settings of the first
; RDP Wrapper say the same (ulMaxDebugSessions=0, bInitialized=1):
;   https://github.com/stascorp/rdpwrap/blob/master/res/rdpwrap.ini
; ==============================================================================

#Requires AutoHotkey v2.0

; This desktop is itself in a Remote Desktop window of this same PC: the one of
; an account (Accounts.ahk). A PC used from another PC: no.
InAccountDesktop() {
    client := SessionText(0xFFFFFFFF, 10)                                    ; this session, WTSClientName
    return client != "" && client = A_ComputerName
}

; 22/12/2026: the user opened the Accounts window in the desktop of roblox1. The
; other accounts open on top of the game there, and stop with it.
WrongDesktopText() {
    main := SessionText(DllCall("WTSGetActiveConsoleSessionId", "UInt"), 5)      ; WTSUserName
    return "You are in the desktop of " A_UserName ".`n`nOpen the Accounts window on " (main != "" ? "the desktop of " main : "the main desktop of the PC")
        . " instead, outside this one. Here, the other accounts open on top of the game, and stop when this desktop is closed."
}

SessionText(session, what) {
    text := 0, size := 0
    if !DllCall("Wtsapi32\WTSQuerySessionInformationW", "Ptr", 0, "UInt", session, "Int", what, "Ptr*", &text, "UInt*", &size)
        return ""
    said := StrGet(text, "UTF-16")
    DllCall("Wtsapi32\WTSFreeMemory", "Ptr", text)
    return said
}

; Numbers of the sessions where Roblox is open, as the keys of a Map
RobloxSessions() {
    found := Map()
    for , session in RobloxProcesses()
        found[session] := true
    return found
}

; Every Roblox of the PC, of all accounts: process number -> session
RobloxProcesses(program := "RobloxPlayerBeta.exe") {
    found := Map(), list := 0, count := 0
    if !DllCall("Wtsapi32\WTSEnumerateProcessesW", "Ptr", 0, "UInt", 0, "UInt", 1, "Ptr*", &list, "UInt*", &count)
        return found
    loop count {
        at := list + (A_Index - 1) * 24, name := NumGet(at, 8, "Ptr")          ; WTS_PROCESS_INFO: session, process, name, account
        if (name && StrGet(name, "UTF-16") = program)
            found[NumGet(at, 4, "UInt")] := NumGet(at, 0, "UInt")
    }
    DllCall("Wtsapi32\WTSFreeMemory", "Ptr", list)
    return found
}

; What to tell the user, "" = nothing seen. failed: the connection was just refused.
; Windows keeps one door per user and gives the same again: asking first does not
; disturb the connection. Asked first only with an add-on: without one, the
; connection is tried anyway.
SecondDesktopTrouble(failed := false) {
    if !RemoteDesktopRuns()
        return 'The Windows service "Remote Desktop Services" is off on this PC.`n`n'
            . "Turn it on in services.msc (startup type Manual, then Start) and try again."
    addOn := RemoteDesktopAddOn()
    if ((addOn = "" && !failed) || SecondDesktopDoor())
        return ""
    if (addOn != "")
        return "RDP Wrapper or a similar add-on is on this PC (" addOn "). With it, Windows cannot open a second desktop.`n`n"
            . "Keep it and play in another Windows account over Remote Desktop, or uninstall it, restart the PC and try again."
    return "Windows did not make its second desktop ready.`n`nRestart the PC once, then try again."
}

; false = Windows has no door for a second desktop ("not found")
SecondDesktopDoor() {
    name := Buffer(256, 0)
    try return DllCall("winsta\WinStationCreateChildSessionTransport", "Ptr", name, "UInt", 128, "UInt") != 0x80070490
    return true
}

; File loaded in place of Windows' own Remote Desktop service, "" = none
RemoteDesktopAddOn() {
    loaded := ""
    try loaded := RegRead("HKLM\SYSTEM\CurrentControlSet\Services\TermService\Parameters", "ServiceDll")
    if (loaded = "" || loaded ~= "i)\\system32\\termsrv\.dll$")
        return ""
    SplitPath(loaded, &name)
    return name
}

; Windows' Remote Desktop service runs (true too when Windows does not say)
RemoteDesktopRuns() => ServiceState("TermService").state = 4

; A Windows service. there: it exists. state: 1 stopped, 2 starts, 3 stops, 4
; runs (4 too when Windows does not say). start: 2 with Windows, 3 when it is
; needed, 4 never (disabled)
ServiceState(name) {
    found := { there: true, state: 4, start: RegRead("HKLM\SYSTEM\CurrentControlSet\Services\" name, "Start", 3) }
    all := DllCall("advapi32\OpenSCManagerW", "Ptr", 0, "Ptr", 0, "UInt", 1, "Ptr")
    one := all ? DllCall("advapi32\OpenServiceW", "Ptr", all, "Str", name, "UInt", 4, "Ptr") : 0
    if (all && !one && A_LastError = 1060)              ; no service of this name
        found.there := false
    status := Buffer(28, 0)
    if (one && DllCall("advapi32\QueryServiceStatus", "Ptr", one, "Ptr", status))
        found.state := NumGet(status, 4, "UInt")
    for handle in [one, all]
        if handle
            DllCall("advapi32\CloseServiceHandle", "Ptr", handle)
    return found
}
