; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/AccountWindow.ahk <Windows account> - the desktop of an account, in a window
; ==============================================================================
; Several accounts at once: opened by Accounts.ahk for an account made by it, or
; whose password was typed here. One window, one process per account. The window
; and the Remote Desktop control in it: DesktopWindow.ahk. Here it connects to
; this PC itself, with the password kept in accounts.ini, that only the Windows
; account that opened this window can read.
; An account with a Remote Desktop file of the user (22/12/2026): its desktop,
; open in the window of Windows (mstsc), moves to this one, nothing in it stops.
; Its file is not changed; the password kept in it is never read.
;   X         asks, then AccountAgent.ahk signs the desktop out. Not done: Windows
;             does it, with the user's approval. X again: leaves it open.
;             Another account plays: signed out now, it would make Roblox crash
;             there. Its macro and Roblox stop, this window goes off the screen
;             and signs it out once nobody plays (CloseLater)
; Same way in as Windows' own Remote Desktop (mstsc): Remote Desktop must be on,
; and Windows able to open several desktops (RemoteDesktop.ahk).
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#Include %A_ScriptDir%\SecondDesktopCheck.ahk
#Include %A_ScriptDir%\AccountTools.ahk
#Include %A_ScriptDir%\RemoteDesktop.ahk
#Include %A_ScriptDir%\DesktopWindow.ahk

global THIS_PC := "127.0.0.2"                ; Windows refuses 127.0.0.1 and localhost for its own desktops
global RECONNECT_TRIES := 5                  ; cut while it was open: opened again by itself

MACRO_DIR := RegExReplace(A_ScriptDir, "i)\\Lib$")       ; AccountTools.ahk: this script is in Lib itself
global whose := { user: A_Args.Length ? A_Args[1] : "", name: "", rdp: "", other: 0 }

if (whose.user = "")
    ExitApp(2)
whose.name := IniRead(ACCOUNTS_INI, whose.user, "Name", whose.user)
if (open := FindWindow("AutoHotkeyGUI", OwnWindowTitle(whose.user))) {
    try WinActivate(open)
    ExitApp()
}
whose.rdp := IniRead(ACCOUNTS_INI, whose.user, "Rdp", "")
now.later := 0, now.freeAt := 0              ; waits for the others since, nobody plays since
OnMessage(WM_LATER, OnLater)
bar.name := whose.name, bar.folder := NewAccount(whose.user).folder
BuildWindow(OwnWindowTitle(whose.user))
Connect()

; ==============================================================================
; The desktop
; ==============================================================================
Connect() {
    now.connected := false
    password := ""
    try password := Unhide(IniRead(ACCOUNTS_INI, whose.user, "Password", ""))
    if (password = "") {
        ShowPage("Password needed", "Type the password of the Windows account " whose.user " (not a PIN). It is asked once, then kept on this PC: "
            . "only your Windows account can read it.", [["Type It", AskPassword], ["Close", Finish]])
        return
    }
    ShowPage("Opening the desktop of " whose.name "...", "The first time takes a few minutes: Windows makes the account ready.")
    try {
        KeepSize()
        if !screen
            AddScreen(ToAccount)
        rdp.AdvancedSettings9.ClearTextPassword := password
        whose.other := WindowOfFile()
        if (RegRead(TERMINAL_KEY, "fSingleSessionPerUser", 1) = 0)     ; Windows would open a second desktop for this account
            CloseWindowOfFile()
        rdp.Connect()
        AddToLog(whose.name ": its window connects")
    } catch as e
        Failed(e.Message)
}

; Of the desktop, when it is open already
KeepSize() {
    all := WindowsSessions(), user := StrLower(whose.user), size := { w: 0, h: 0 }
    if all.Has(user) {
        size := DesktopSize(all[user].id)
        if RegExMatch(MacroState(bar.folder).place, "^(-?\d+),(-?\d+),(\d+),(\d+)$", &m)      ; nobody shows it: at least room for its macro
            size.w := Max(size.w, m[1] + m[3]), size.h := Max(size.h, m[2] + m[4])
    }
    SetDesk(size.w, size.h)
}

; Process of the window of Windows that shows this account now, 0 = none
WindowOfFile() {
    SplitPath(whose.rdp, , , , &title)
    try if (title != "" && (hwnd := FindWindow("TscShellContainerClass", title " - ", true)) && WinGetProcessName(hwnd) = "mstsc.exe")
        return WinGetPID(hwnd)
    return 0
}

; The desktop is here now: that window has nothing left to show, only an error message
CloseWindowOfFile() {
    pid := whose.other, whose.other := 0
    if !pid
        return
    AddToLog(whose.name ": moved here from the window of Windows")
    try if (ProcessGetName(pid) = "mstsc.exe")
        ProcessClose(pid)
}

ToAccount(control, settings, extended) {
    control.Server := THIS_PC, control.Domain := A_ComputerName, control.UserName := whose.user
    settings.RDPPort := RegRead(TERMINAL_KEY "\WinStations\RDP-Tcp", "PortNumber", 3389)
    settings.RedirectClipboard := true                     ; a text copied here can be pasted there
    ; never Windows' own password window: a refused password comes back to Disconnected()
    ComCall(63, ComObjQuery(control, "{4F6996D5-D7B1-412C-B0FF-063718566907}"), "Short", 0)      ; IMsRdpClientNonScriptable5, AllowPromptingForCredentials
}

AskPassword() {
    r := InputBox("Password of the Windows account " whose.user ":", OwnWindowTitle(whose.user), "Password* w360 h130")
    if (r.Result != "OK" || r.Value = "")
        return
    IniWrite(Hide(r.Value), ACCOUNTS_INI, whose.user, "Password")
    Connect()
}

Connected() {
    DesktopThere()
}

SignedIn() {
    now.try := 0
    CloseWindowOfFile()
}

Disconnected(reason) {
    more := 0, wasOpen := now.connected, now.connected := false
    try more := rdp.ExtendedDisconnectReason
    AddToLog(whose.name ": its window is disconnected, code " reason " / " more)
    if now.leaving
        return
    if (wasOpen && (more = 2 || more = 12 || more = 25 || more = 26)) {      ; signed out from the inside, PC turned off
        Finish()
        return
    }
    if (reason = 2055 || reason = 768 || more = 768) {
        ShowWindow()
        ShowPage("Windows refused the password", "The password kept for the Windows account " whose.user " is not the right one.",
                 [["Type It", AskPassword], ["Close", Finish]])
        return
    }
    if (more = 5) {
        if (whose.rdp != "" && IniRead(ACCOUNTS_INI, whose.user, "Own", "") != 1)       ; back to the window of Windows (Accounts.ahk)
            Finish()
        ShowWindow()
        ShowPage(whose.name " is open in another window", "Its desktop can be shown in one window at a time.", [["Bring It Here", Connect], ["Close", Finish]])
        return
    }
    if ((wasOpen || now.try) && more != 1 && more != 11 && now.try < RECONNECT_TRIES) {      ; 1, 11: asked by somebody. Not there again yet: "Repair RDP" stops it for a moment
        now.try++
        SetTimer(Connect, -3000)
        return
    }
    why := "", pc := RemoteDesktopState()
    if (pc.kind != "ok")                                                     ; something is wrong on this PC
        why := pc.short (pc.kind = "no" ? "" : "`nPress " (pc.kind = "install" ? "Install" : "Repair") " RDP in the Accounts window.")
    else if (more = 9 || more = 7)                                           ; the account has no right to sign in this way
        why := "Windows does not let the account " whose.user " in over Remote Desktop yet.`nIn the Accounts window: Remote Desktop (at the bottom) > Repair."
    else
        try why := Trim(RegExReplace(rdp.GetErrorDescription(reason, more), "[ \t]*[\r\n]\s*", "`n"), " `t`n")
    Failed((why != "" ? why : "Disconnected.") "`nCode " reason (more ? " / " more : ""))
}

Failed(why) {
    ShowWindow()
    ShowPage("The desktop of " whose.name " is not open", why, [["Try Again", Connect], ["Close", Finish]])
}

; X of the window
AskClose(*) {
    if now.later
        TaskbarButton(false), GoOffScreen()                                  ; it still waits
    else if (now.leaving || !now.connected)
        Finish()
    else {
        others := RobloxBesides(whose.user)
        ShowPage("Close the desktop of " whose.name "?", (others = "" ? "Its macro, Roblox and all that is open in it are closed.`n"
            : "Its macro and Roblox close now, and this window. The desktop itself closes when " others " has stopped: now, Roblox would crash there.`n")
            . "To let it play, minimize this window instead ( - ).", [["Go Back", ShowDesktop], ["Close It", CloseLater]])
    }
    return true
}

; Its macro and Roblox now, the desktop once nobody plays (at once if nobody does)
CloseLater() {
    if ((others := RobloxBesides(whose.user)) = "") {
        CloseIt()
        return
    }
    try SendOrder(bar.folder, "stop", whose.user, "Rest=1")
    catch as e
        AddToLog(whose.name ": order not written: " e.Message)
    AddToLog(whose.name ": stop, its desktop closes later: Roblox is open in " others)
    SetLater(A_TickCount)
    ShowPage(whose.name " is stopped", "Its desktop closes by itself when " others " has stopped: now, Roblox would crash there.`n"
        . "You can close this window.", [["Go Back", GoBack], ["Close It Now", CloseIt]])
    TaskbarButton(false)
    GoOffScreen()
}

; since: 0 = it no longer waits
SetLater(since) {
    now.later := since, now.freeAt := 0
    DllCall("SetPropW", "Ptr", win.Hwnd, "Str", WAITS_PROP, "Ptr", since ? 1 : 0)
    SetTimer(LookOthers, since ? 2000 : 0)
}

; Closes once nobody plays, for a while: a macro that restarts does not say that it runs
LookOthers() {
    sessions := WindowsSessions(), user := StrLower(whose.user)
    if !sessions.Has(user) {
        AddToLog(whose.name ": closed")
        Finish()
    }
    m := MacroState(bar.folder, sessions[user].id)
    if (m.open && m.running && A_TickCount - now.later > 30000)              ; started again from the inside
        StopWaiting()
    else if (RobloxBesides(whose.user) != "")
        now.freeAt := 0
    else if !now.freeAt
        now.freeAt := A_TickCount
    else if (A_TickCount - now.freeAt >= REST_FREE_MS)
        CloseIt()
}

; Started again: its desktop stays
StopWaiting() {
    if !now.later
        return
    SetLater(0)
    TaskbarButton(true)
    ShowDesktop()
}

; "Stop" and "Start" of the Accounts window
OnLater(wParam, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd || !now.connected)
        return 0
    SetTimer(wParam ? CloseLater : StopWaiting, -10)
    return 1
}

; AccountAgent.ahk signs the desktop out. In a new Windows account it is not
; there before Windows has made the account ready: the order waits for it
CloseIt() {
    SetLater(0)
    a := NewAccount(whose.user), first := NeverOpened(a)
    try SendOrder(a.folder, "close", a.user)
    catch as e
        AddToLog(whose.name ": order not written: " e.Message)
    AddToLog(whose.name ": close its desktop (its window)")
    if first
        ShowPage("Closing the desktop of " whose.name "...", "Windows is still making this new account ready: it closes right after.`n"
            . "You can leave this window now.", [["Leave", Finish], ["Go Back", GoBack]])
    else
        ShowPage("Closing the desktop of " whose.name "...", "")
    WaitClosed(first ? FIRST_S : CLOSE_SLOW_S)
}

CloseNow() {
    ShowPage("Closing the desktop of " whose.name "...", "Windows asks for your approval.")
    done := SignOutAsAdmin(whose.user)
    AddToLog(whose.name ": closed by Windows: " (done ? "asked" : "no"))
    if done
        WaitClosed(CLOSE_SLOW_S)
    else
        NotClosed()
}

NotClosed() {
    ShowWindow()
    TaskbarButton(true)
    ShowPage(whose.name " is still open", "Windows can close it now: it asks for your approval.`nTo leave it open, use the X of this window: it keeps using memory.",
             [["Close It Now", CloseNow], ["Go Back", GoBack]])
}

GoBack() {
    SetLater(0)
    TaskbarButton(true)
    now.leaving := false
    SetTimer(LookClosed, 0)
    try FileDelete(NewAccount(whose.user).folder "\Lib\Settings\command.ini")      ; not to close by itself later
    ShowDesktop()
}

; This window goes away with the desktop. Still there after that many seconds: NotClosed
WaitClosed(seconds) {
    now.leaving := true, now.until := A_TickCount + seconds * 1000
    SetTimer(LookClosed, 500)
}

LookClosed() {
    if !WindowsSessions().Has(StrLower(whose.user)) {
        AddToLog(whose.name ": closed")
        Finish()
    }
    if (A_TickCount < now.until)
        return
    SetTimer(LookClosed, 0)
    AddToLog(whose.name ": did not close: " WhyStillOpen(NewAccount(whose.user)))
    NotClosed()
}

Finish() {
    now.leaving := true
    ExitApp()
}
