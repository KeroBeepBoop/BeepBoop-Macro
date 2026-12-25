; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/SecondDesktop.ahk - the macro in a second desktop of the same PC
; ==============================================================================
; User (22/12/2026), after seeing one in another macro: "a built-in RDP, if you
; can make something clean". System tab > Second Desktop: the macro closes here
; and starts again in a second desktop, with Roblox, shown in a window that can
; be hidden (SecondDesktopWindow.ahk, a process of its own). The mouse and the
; keyboard of the PC stay free while it plays.
; It is a Windows feature ("child session", Windows 8 and later, not Home): a
; remote desktop session of the same Windows user on the same PC, that only
; this user's own session can open. Nothing to install, no Windows file
; changed, no port opened. Windows must allow it once (administrator).
;   https://learn.microsoft.com/en-us/windows/win32/termserv/child-sessions
; Same Windows user = same settings, same Roblox account. One at a time. It
; ends with the user's own session.
; ==============================================================================

#Requires AutoHotkey v2.0

global SECOND_WINDOW := A_ScriptDir "\Lib\SecondDesktopWindow.ahk"
global SECOND_INI    := SETTINGS_DIR "\second.ini"    ; [State] Pid = its window, Child = its Windows session

; "" = can be opened, "allow" = Windows must allow it first (or start its
; Remote Desktop service), "home" = not in this Windows, "open" = open,
; "inside" = this macro is in it
SecondDesktopState() {
    if SecondDesktopPid() {
        child := IniRead(SECOND_INI, "State", "Child", "")
        return child != "" && child = WindowsSession() ? "inside" : "open"
    }
    if (SubStr(RegRead("HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion", "EditionID", ""), 1, 4) = "Core")
        return "home"
    return SecondDesktopAllowed() && RemoteDesktopRuns() ? "" : "allow"
}

; Its window, 0 = not open (a number left by a crash may be another program's now)
SecondDesktopPid() {
    pid := IniRead(SECOND_INI, "State", "Pid", 0)
    try return (IsInteger(pid) && pid && ProcessGetPath(Integer(pid)) = A_AhkPath) ? Integer(pid) : 0
    return 0
}

SecondDesktopAllowed() {
    on := 0
    try DllCall("Wtsapi32\WTSIsChildSessionsEnabled", "Int*", &on, "Int")
    return on != 0
}

ShowSecondDesktop(*) {
    static title := "BeepBoop Macro - Second Desktop"
    state := SecondDesktopState()
    if (state = "home") {
        Popup("Windows Home cannot open a second desktop: Windows Pro, Enterprise or Education is needed.", title, 0x30)
        return
    }
    if (state = "inside") {
        Popup("The macro is in the second desktop.`n`nClose its window to come back.", title, 0x40)
        return
    }
    if (state = "open") {
        try WinActivate("ahk_pid " SecondDesktopPid())     ; hidden: comes back
        return
    }
    if isRunning {
        Popup("Stop the macro first.", title, 0x30)
        return
    }
    SecondDesktopPopup(state = "allow", title)
}

SecondDesktopPopup(allow, title) {
    pop := PopupWindow(title, PopupOwner()), w := 470, x := POP_PAD, fw := w - 2 * POP_PAD
    y := PopupBottom(PopupText(pop, x, POP_BAR_H + POP_PAD, fw, "The macro plays in a second desktop of this PC, shown in a window. "
        . "Hide this window: the macro plays on, your mouse and keyboard stay free.", , 10)) + 14
    lines := ["The macro closes here and opens there by itself, with Roblox. Then press Start.",
              "It is your own Windows account: same settings and same Roblox account. Don't play with this account elsewhere meanwhile.",
              "Programs that start with Windows start there too. Windows may ask for your password."]
    if allow
        lines.Push("Windows asks an administrator to allow it on this PC (it can be turned off again here).")
    for line in lines {
        PopupText(pop, x, y, 12, "•", POP_HELP)
        y := PopupBottom(PopupText(pop, x + 14, y, fw - 14, line, POP_HELP)) + 6
    }
    y += POP_PAD - 6
    Open(*) {
        PopupClose(pop)
        OpenSecondDesktop(title)
    }
    TurnOff(*) {
        PopupClose(pop)
        AllowSecondDesktop(false)
        Popup(SecondDesktopAllowed() ? "Not changed." : "Second desktops are off again in Windows.", title, 0x40)
    }
    buttons := [[allow ? "Allow and Open" : "Open", true, Open]]
    if !allow
        buttons.Push(["Turn Off in Windows", false, TurnOff])
    buttons.Push(["Cancel", false, (*) => PopupClose(pop)])
    pop.onEnter := Open
    PopupTitleBar(pop, w)
    PopupFooter(pop, y, w)
    PopupFooterButtons(pop, y, w, buttons)
    PopupShow(pop, w, y + POP_FOOT_H)
    return pop
}

; Windows asks for the administrator's approval (its own window)
AllowSecondDesktop(on) {
    try RunWait('*RunAs "' A_AhkPath '" "' SECOND_WINDOW '" ' (on ? "--allow" : "--forbid"))
    return SecondDesktopAllowed() = on
}

OpenSecondDesktop(title) {
    if (SecondDesktopState() = "allow" && !AllowSecondDesktop(true)) {
        Popup("Windows did not allow it: an administrator must approve.", title, 0x30)
        return
    }
    if (trouble := SecondDesktopTrouble()) {      ; said now: the macro stays open
        Popup(trouble, title, 0x30)
        return
    }
    FlushPresetSaves()
    try Run('"' A_AhkPath '" "' SECOND_WINDOW '"', A_ScriptDir "\Lib")
    catch as e {
        Popup("The second desktop did not open: " e.Message, title, 0x10)
        return
    }
    AddToLog("Second desktop: the macro goes on there")
    ExitApp()                       ; one macro at a time: same settings files
}

; First start in the second desktop (--second, SecondDesktopWindow.ahk): opens Roblox too
SecondDesktopStart() {
    for arg in A_Args
        if (arg = "--second")
            SetTimer(OpenRobloxThere, -2500)
}

OpenRobloxThere() {
    if (isRunning || RobloxHwnd())
        return
    AddToLog("Second desktop: opening Roblox...")
    if RejoinGame()
        AddToLog("Second desktop ready: press Start (" AppConfig.KeyStart ").")
    else if !isRunning
        AddToLog("Roblox did not reach the lobby: open it here yourself, then press Start.")
}
