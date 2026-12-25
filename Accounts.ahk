; ==============================================================================
; CREDIT NOTICE - BeepBoop Macro by kero.exe (Discord: @kero.exe)
; Using, copying or rewriting this code (by a person or an AI) requires
; crediting @kero.exe. See Macro.ahk.
; ==============================================================================

; ==============================================================================
; Accounts.ahk - several Roblox accounts at the same time (22/12/2026)
; ==============================================================================
; User: "a way to macro on several accounts, very simple to use".
; One Windows account of this PC for each Roblox account, all open at once over
; Remote Desktop, each in its own window with its own macro: the mouse of one
; does not disturb the others. This window (on the main desktop) opens them and
; starts / stops their macros, it plays nothing itself: it can be closed.
;   Set Up       an account found here (its .rdp file on the desktop) or added
;                gets its macro: this one when this folder is in its profile,
;                else a copy with the same settings. It opens with its desktop.
;   Start        its desktop, Roblox, the lobby, then the macro
;   Stop         closes its desktop, with the macro and Roblox (user 22/12/2026)
;   Show / Hide  its window in front, or out of the way: it plays on. In front,
;                it is under a gray film: the mouse stays out until a click
;   + Add        makes a Windows account (AccountSetup.ahk, as administrator)
;   ••• > Delete deletes one made here, with all that is in it (same file)
; The macro of each account does the work there: Lib/AccountInside.ahk (orders),
; Lib/AccountAgent.ahk (opens it again). Lib/AccountTools.ahk: what is behind
; the buttons here. Lib/AccountWindow.ahk: the desktop of an account made here.
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

#Include %A_ScriptDir%\Lib\Gdip_All.ahk
#Include %A_ScriptDir%\Lib\Look.ahk
#Include %A_ScriptDir%\Lib\SafeWin.ahk
#Include %A_ScriptDir%\Lib\Popup.ahk
#Include %A_ScriptDir%\Lib\Film.ahk
#Include %A_ScriptDir%\Lib\SecondDesktopCheck.ahk
#Include %A_ScriptDir%\Lib\AccountTools.ahk

global PANEL_TITLE := "BeepBoop Accounts", PANEL_W := 700, ROW_H := 58
global SLOW_S      := 90                ; an order not read after this: something is in the way
global MACRO_CLOSED := "Its macro is closed.", WINDOW_CLOSED := "Its window is closed: the macro cannot play."
global NEXT_DESKTOP_MS := 45000         ; Start All: a desktop that opens takes the PC for a while
global STATE_GREEN := "9ECE6A", STATE_BLUE := "7AA2F7", STATE_ORANGE := "E0AF68", STATE_RED := "F7768E", STATE_GRAY := "6B7394"
global ui := { win: 0, logoColor: LOGO_COLORS[Random(1, LOGO_COLORS.Length)] }      ; Popup.ahk, Look.ahk
global panel := { p: 0, rows: [], memory: 0, link: 0 }
global covered := { film: 0, hwnd: 0, place: "" }                 ; film over a window of Windows (ShowUnderFilm)
global accounts := [], startQueue := []

SetWorkingDir(A_ScriptDir)
OnError((e, *) => (AddToLog("Error: " e.Message " (" e.What ", line " e.Line ")"), 0))
if FileExist(LogoFile("ico"))
    TraySetIcon(LogoFile("ico"))        ; the window takes it
AddToLog("===== Opened, " (A_IsAdmin ? "as administrator, " : "") "Windows " A_OSVersion ", screen at " Round(A_ScreenDPI / 96 * 100) " %"
    . (InAccountDesktop() ? ", in the desktop of an account" : ""))
if (InAccountDesktop() && Popup(WrongDesktopText() "`n`nOpen it here anyway?", PANEL_TITLE, 0x134) != "Yes")
    ExitApp()
accounts := ReadAccounts()
BuildPanel()
SetTimer(RefreshPanel, 2000)

; ==============================================================================
; The window
; ==============================================================================
BuildPanel() {
    place := ""
    if (panel.p && WinThere(panel.p.hwnd)) {
        panel.p.g.GetPos(&oldX, &oldY)
        place := " x" oldX " y" oldY
    }
    old := panel.p
    g := Gui("-Caption", PANEL_TITLE)
    g.BackColor := COLOR_BG, g.MarginX := 0, g.MarginY := 0
    p := { g: g, hwnd: g.Hwnd, title: PANEL_TITLE, owner: 0, closed: false, modal: false,
           onEnter: 0, onEscape: (*) => ExitApp(), copy: "", hover: [] }       ; a pop-up of Popup.ahk that stays
    g.OnEvent("Close", (*) => ExitApp())
    popWindows[g.Hwnd] := p
    ui.win := g, panel.p := p, panel.rows := []
    inside := PANEL_W - 2 * POP_PAD
    y := PopupBottom(PopupText(p, POP_PAD, POP_BAR_H + 16, inside, "Each Roblox account plays in its own Windows account of this PC, all at the same time.`n"
        . "This window can be closed: they play on.", POP_HELP)) + 10
    shown := 0
    for a in accounts {
        if a.hidden
            continue
        g.Add("Text", Format("x{} y{} w{} h1 Background{}", POP_PAD, y, inside, POP_LINE))
        AddRow(p, a, y)
        y += ROW_H, shown++
    }
    if !shown
        y := PopupBottom(PopupText(p, POP_PAD, y + 14, inside, "No account yet. Add one with the button below.", , 10)) + 18
    PopupFooter(p, y, PANEL_W)
    PopupButton(p, POP_PAD, y + 11, 122, "+ Add Account", !shown, AskNewAccount)
    SetFont(g, "s9 Norm c" POP_HELP)
    panel.memory := g.Add("Text", Format("x{} y{} w170 h20 +0x200 Background{}", POP_PAD + 136, y + 16, POP_FOOT_BG))
    panel.link := g.Add("Text", Format("x{} y{} w130 h20 +0x200 Background{} c7AA2F7", POP_PAD + 306, y + 16, POP_FOOT_BG), "Desktop shortcut")
    panel.link.OnEvent("Click", (*) => PutOnDesktop())
    panel.link.Visible := !FileExist(A_Desktop "\" PANEL_TITLE ".lnk")
    SetFont(g)
    if (shown > 1)
        PopupFooterButtons(p, y, PANEL_W, [["Stop All", false, StopAll], ["Start All", true, StartAll]])
    PopupTitleBar(p, PANEL_W, true)
    RefreshPanel()
    g.Show("w" PANEL_W " h" (y + POP_FOOT_H) place)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)          ; rounded corners
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "UInt*", POP_BORDER_REF, "UInt", 4)
    if old {
        popWindows.Delete(old.hwnd)
        old.g.Destroy()
    }
}

; One account: dot, name and state, then its buttons (only those that make sense are shown)
AddRow(p, a, y) {
    g := p.g, right := PANEL_W - POP_PAD, row := { a: a, shown: "", said: "", closed: false }
    SetFont(g, "s11 Norm c" STATE_GRAY)
    row.dot := g.Add("Text", Format("x{} y{} w18 h20 +0x200", POP_PAD, y + 9), "●")
    SetFont(g, "s10 Bold cFFFFFF")
    row.name := g.Add("Text", Format("x{} y{} w400 h20 +0x4080", POP_PAD + 22, y + 9), a.name)            ; "..." at the end if too long
    SetFont(g, "s9 Norm c" POP_HELP)
    row.text := g.Add("Text", Format("x{} y{} w418 h18 +0x4080", POP_PAD + 22, y + 31))
    SetFont(g)
    y += (ROW_H - POP_BTN_H) // 2 + 1
    row.more := PopupButton(p, right - 34, y, 34, "•••", false, (*) => ShowRowMenu(row))
    row.open := PopupButton(p, right - 112, y, 70, "Open", false,
                            Guarded("Open", (*) => row.open.Text = "Hide" ? HideDesktop(a) : ShowAccount(a)))
    row.buttons := Map("start", PopupButton(p, right - 204, y, 84, "Start", true, Guarded("Start", (*) => StartAccount(a))),
                       "stop",  PopupButton(p, right - 204, y, 84, "Stop", false, Guarded("Stop", (*) => StopAccount(a))),
                       "setup", PopupButton(p, right - 204, y, 84, "Set Up", true, Guarded("Set Up", (*) => SetUpAccount(a))))
    panel.rows.Push(row)
}

; What a button does: an error is said, not a Windows error window
Guarded(what, fn) {
    Run_(*) {
        try fn()
        catch as e {
            AddToLog(what ": " e.Message " (" e.What ", line " e.Line ")")
            Popup(what " did not work:`n`n" e.Message, PANEL_TITLE, 0x10)
        }
        RefreshPanel()
    }
    return Run_
}

RefreshPanel() {
    if !panel.p
        return
    sessions := WindowsSessions()
    for row in panel.rows {
        s := AccountState(row.a, sessions)
        closed := s.text = MACRO_CLOSED || s.text = WINDOW_CLOSED
        if (closed && row.shown != "" && !row.closed) {
            row.closed := true            ; a macro that restarts, a desktop that connects: said if still so at the next look
            continue
        }
        row.closed := closed
        if (s.open = "Show" && InSight(row.a))
            s.open := "Hide"
        if (row.shown = (now := s.text "|" s.color "|" s.main "|" s.open))
            continue
        said := RegExReplace(s.text, "^(Running|Paused in its desktop) - .*", "$1")       ; not at each minute that goes by
        if (row.shown != "" && row.said != said)
            AddToLog(row.a.name ": " s.text)
        row.shown := now, row.said := said
        row.dot.SetFont("c" s.color)
        row.text.Text := s.text
        for key, button in row.buttons
            button.Visible := key = s.main
        row.open.Visible := s.open != ""
        if (s.open != "")
            row.open.Text := s.open
    }
    free := FreeMemory(), text := Format("Memory: {:.1f} GB free", free.ram)
    if (panel.memory.Text != text) {
        panel.memory.SetFont("c" (free.ram < ACCOUNT_RAM ? STATE_ORANGE : POP_HELP))
        panel.memory.Text := text
    }
}

; What a row shows. main: "start" / "stop" / "setup" / "" (its first button),
; open: text of the second one ("Show" becomes "Hide" when its window is in sight)
AccountState(a, sessions) {
    S(text, color, main := "", open := "") => { text: text, color: color, main: main, open: open }
    if a.deleting
        return S("Deleting... Windows asks for your approval, then it takes a minute or two.", STATE_BLUE)
    if (a.sid = "")
        return S("This Windows account is no longer on this PC.", STATE_RED)
    if a.elsewhere
        return S("Added from another Windows account of this PC: it opens only from there.", STATE_GRAY)
    if !a.set
        return S(a.folder = MACRO_DIR ? "New here. It plays with this macro." : "New here. It gets its own copy of this macro.",
                 STATE_BLUE, "setup")
    desk := sessions.Get(StrLower(a.user), 0)
    waiting := OrderWaiting(a.folder), slow := waiting && waiting.age > SLOW_S
    first := waiting && waiting.age <= FIRST_S && NeverOpened(a), closing := ClosingFor(a)
    if !desk {
        a.closeAt := 0
        if (closing >= 0)                                 ; it is closed
            waiting := 0
        if (waiting && !slow)
            return S("Opening its desktop...", STATE_BLUE, , "Show")
        return waiting ? S("Its desktop did not open. Open it to see why.", STATE_ORANGE, "start", "Open")
                       : S("Closed.", STATE_GRAY, "start", "Open")
    }
    if (closing >= 0) {
        if first
            return S("Windows is making this account ready. It closes right after.", STATE_BLUE, , "Show")
        return closing > CLOSE_SLOW_S ? S("Not closed yet. Close it again: ••• > Close Its Desktop.", STATE_ORANGE, , "Show")
                                      : S("Closing...", STATE_BLUE, , "Show")
    }
    if !desk.active
        return waiting && !slow ? S("Opening its desktop...", STATE_BLUE, , "Show") : S(WINDOW_CLOSED, STATE_ORANGE, "start", "Open")
    if MinimizedBlind(a)
        return S("Minimized: the macro sees nothing. Press Show, then Hide.", STATE_ORANGE, , "Show")
    m := MacroState(a.folder)
    if !m.open {
        if m.alive
            return S("Its macro does not answer.", STATE_ORANGE, , "Show")
        if first
            return S("Windows is making this account ready (a few minutes, once).", STATE_BLUE, , "Show")
        if (waiting && !slow)
            return S("Opening its macro...", STATE_BLUE, , "Show")
        return waiting ? S("Its macro does not open. Open it there, once: icon on its desktop.", STATE_ORANGE, "start", "Show")
                       : S(MACRO_CLOSED, STATE_GRAY, "start", "Show")
    }
    if !m.orders
        return S("Close its macro and open it again there, once: it was open before this update.", STATE_ORANGE, , "Show")
    if (m.text = "")                                      ; written a moment after the rest
        return S("Opening its macro...", STATE_BLUE, , "Show")
    if m.paused
        return S("Paused in its desktop - " m.text, STATE_ORANGE, , "Show")
    if (waiting && !slow && waiting.what != "name")
        return waiting.what = "stop" ? S("Stopping...", STATE_BLUE, , "Show") : S("Starting...", STATE_BLUE, "stop", "Show")
    if m.running
        return S("Running - " m.text, STATE_GREEN, "stop", "Show")
    if (m.note ~= "^First")
        return S(m.note, STATE_ORANGE, , "Show")
    if (m.note != "")
        return m.note ~= "^Not" ? S(m.note, STATE_RED, "start", "Show") : S(m.note, STATE_BLUE, "stop", "Show")
    return S("Ready - " m.text, STATE_BLUE, "start", "Show")
}

ShowRowMenu(row) {
    a := row.a, m := Menu(), desk := WindowsSessions().Has(StrLower(a.user))
    if a.deleting
        return
    m.Add("Rename...", Guarded("Rename", (*) => RenameAccount(a)))
    m.Add("Open Its Folder", Guarded("Open Its Folder", (*) => Run('explorer.exe "' a.folder '"')))
    m.Add("Close Its Desktop...", Guarded("Close Its Desktop", (*) => CloseAccount(a)))
    if (a.rdp != "" && a.set) {
        m.Add("Show in BeepBoop's Window", Guarded("Show in BeepBoop's Window", (*) => ChangeWindow(a)))
        if OwnWindow(a)
            m.Check("Show in BeepBoop's Window")
    }
    m.Add()
    m.Add("Remove From This List...", Guarded("Remove", (*) => RemoveAccount(a)))
    m.Add("Delete This Account...", Guarded("Delete", (*) => DeleteAccount(a)))
    if !DirExist(a.folder)
        m.Disable("Open Its Folder")
    if (!a.set || !desk)
        m.Disable("Close Its Desktop...")
    if !a.set
        m.Disable("Rename...")
    row.more.GetPos(&x, &y, , &h)
    k := A_ScreenDPI / 96, pt := Buffer(8)
    NumPut("Int", Round(x * k), "Int", Round((y + h) * k), pt)
    DllCall("ClientToScreen", "Ptr", panel.p.hwnd, "Ptr", pt)
    CoordMode("Menu", "Screen")
    m.Show(NumGet(pt, 0, "Int"), NumGet(pt, 4, "Int"))
}

; ==============================================================================
; The buttons
; ==============================================================================
; First time: its macro, which then opens with its desktop
SetUpAccount(a) {
    if (why := RemoteDesktopTrouble()) {
        Popup(why, PANEL_TITLE, 0x30)
        return
    }
    if (a.folder != MACRO_DIR) {
        MakeAccountFolder(a.folder, a.sid)
        AddToLog(a.name ": " CopyMacro(a.folder) " files copied" (CopySettings(a.folder) ? ", with the settings" : ""))
    }
    if !FileExist(a.folder "\Lib\Settings\account.ini")
        WriteAccountFile(a.folder, a.name, a.folder = MACRO_DIR, a.fresh)   ; this macro is known already: no first steps
    if (!a.linked && !(a.profile != "" && MakeShortcuts(a.profile, a.folder)) && !SetUpAsAdmin(a))
        return
    a.set := true
    SaveAccount(a)
    SendOrder(a.folder, "name")
    if !DesktopActive(a)
        OpenDesktop(a)
}

StartAccount(a, ask := true) {
    a.closeAt := 0
    if !DesktopActive(a) {
        SendOrder(a.folder, "start")                                       ; read by its macro, which opens with the desktop
        if !OpenDesktop(a, ask)
            try FileDelete(a.folder "\Lib\Settings\command.ini")
        return
    }
    changed := a.folder != MACRO_DIR && CopyMacro(a.folder), its := MacroState(a.folder)
    SendOrder(a.folder, its.open && (changed || its.place = "old") ? "restart" : "start")      ; it was opened with older files
    AddToLog(a.name ": start" (changed ? " (" changed " files copied)" : ""))
}

; Its macro, Roblox and its desktop: all closed, its memory is free again
StopAccount(a) {
    SendOrder(a.folder, "close")
    a.closeAt := A_TickCount
    AddToLog(a.name ": stop, close its desktop")
}

; Those that don't play, one after the other
StartAll(*) {
    sessions := WindowsSessions(), closed := 0
    startQueue.Length := 0
    for a in accounts {
        m := MacroState(a.folder)
        if (a.hidden || !a.set || a.deleting || a.sid = "" || (m.open && m.running && DesktopActive(a, sessions)))
            continue
        startQueue.Push(a)
        closed += !sessions.Has(StrLower(a.user))
    }
    if (startQueue.Length && !(closed && !EnoughMemory(closed)))
        SetTimer(StartNext, -10)
}

StartNext() {
    if !startQueue.Length
        return
    a := startQueue.RemoveAt(1), closed := !DesktopActive(a)
    Guarded("Start", (*) => StartAccount(a, false))()
    if startQueue.Length
        SetTimer(StartNext, -(closed ? NEXT_DESKTOP_MS : 3000))
}

StopAll(*) {
    startQueue.Length := 0
    SetTimer(StartNext, 0)
    for a in accounts
        if (!a.hidden && a.set && !a.deleting && DesktopActive(a))
            Guarded("Stop", StopAccount.Bind(a))()         ; not a fat arrow: it would lose the "a" of this loop
}

CloseAccount(a) {
    if (ClosingFor(a) > CLOSE_SLOW_S) {
        AddToLog(a.name ": did not close: " WhyStillOpen(a))
        if (Popup(a.name " did not close by itself.`n`nWindows can close it now: it asks for your approval.", PANEL_TITLE, 0x31) = "OK")
            AddToLog(a.name ": closed by Windows: " (SignOutAsAdmin(a.user) ? "asked" : "no"))
        return
    }
    if (Popup("Close the desktop of " a.name "?`n`nIts macro, Roblox and all that is open in it are closed.", PANEL_TITLE, 0x134) != "Yes")
        return
    StopAccount(a)
}

RenameAccount(a) {
    r := AskText("Name shown here, by its macro and on Discord:", PANEL_TITLE, a.name)
    if (r.Result != "OK" || (name := CleanName(r.Value)) = "" || name = a.name)
        return
    a.name := name
    SaveAccount(a)
    WriteAccountFile(a.folder, name)
    if DesktopActive(a)
        SendOrder(a.folder, "name")
    BuildPanel()
}

CleanName(text) => Trim(SubStr(RegExReplace(text, "[\x00-\x1F=\[\]*``]"), 1, 24))

; Out of the list only: the Windows account, its macro and its settings stay
RemoveAccount(a) {
    if (Popup("Remove " a.name " from this list?`n`n" (a.elsewhere ? "" : "Its macro no longer opens with its desktop. ") "Its Windows account, "
        . "its macro and its settings stay on the PC (to delete them: ••• > Delete This Account). To have it back: + Add Account, with the same name.",
        PANEL_TITLE, 0x134) != "Yes")
        return
    a.hidden := true, a.set := false
    SaveAccount(a)
    link := a.profile "\" STARTUP_PATH "\" SHORTCUT_NAME
    if (!a.elsewhere && FileExist(link))
        try FileRecycle(link)
    AddToLog(a.name ": removed from the list")
    BuildPanel()
}

; For good (22/12/2026, user: "be able to delete a whole account"): its Windows
; account with all its files, its macro, its settings. Only one made by this
; window: another one may hold files of the user
DeleteAccount(a) {
    if (a.sid != "" && !IsMade(a.user)) {
        if (Popup("The Windows account " a.user " was on this PC before this window: your own files may be in it, so it is not deleted from here.`n`n"
            . "Windows can do it: Settings > Accounts > Other users. Open this page?", PANEL_TITLE, 0x124) = "Yes")
            Run("ms-settings:otherusers")
        return
    }
    open := WindowsSessions().Has(StrLower(a.user)), left := ""
    if (Popup("Delete " a.name " for good?`n`n" (a.sid = "" ? "Its Windows account is gone already. Its macro and its settings are deleted from this PC. "
        : "Its Windows account " a.user ", all the files in it, its macro and its settings are deleted from this PC. ") "This cannot be undone.`n`n"
        . "The Roblox account that plays there is not touched." (open ? "`n`nIts desktop is open: it is closed first." : ""), PANEL_TITLE, 0x134) != "Yes")
        return
    Forget(startQueue, a)
    if (a.sid != "" || DirExist(COPIES_DIR "\" a.user)) {
        a.deleting := true
        RefreshPanel()
        try {
            if !(done := AsAdmin(a, Map("Do", "delete", "User", a.user)))
                return
            left := done.left
        } finally
            a.deleting := false
    }
    AddToLog(a.name ": deleted, with the Windows account " a.user (left != "" ? ". Still there: " left : ""))
    try IniDelete(ACCOUNTS_INI, a.user)
    Forget(accounts, a)
    BuildPanel()
    if (left != "")
        Popup(a.name " is deleted, but Windows still uses some of its files:`n`n" left "`n`nYou can delete this folder after a restart of the PC.", PANEL_TITLE, 0x40)
}

Forget(list, a) {
    for i, other in list
        if (other = a) {
            list.RemoveAt(i)
            return
        }
}

PutOnDesktop() {
    FileCreateShortcut(A_AhkPath, A_Desktop "\" PANEL_TITLE ".lnk", A_ScriptDir, '"' A_ScriptFullPath '"', PANEL_TITLE, LOGO_DIR "\BeepBoop-Macro-Sky.ico")
    panel.link.Visible := false
}

; ==============================================================================
; The desktop of an account
; ==============================================================================
DesktopActive(a, sessions := 0) {
    sessions := sessions ? sessions : WindowsSessions(), user := StrLower(a.user)
    return sessions.Has(user) && sessions[user].active
}

; Its window on this desktop, 0 = none
WindowOf(a) {
    if OwnWindow(a)
        return FindWindow("AutoHotkeyGUI", OwnWindowTitle(a.user))
    SplitPath(a.rdp, , , , &name)
    return FindWindow("TscShellContainerClass", name " - ", true)             ; Windows' Remote Desktop: "<file> - <address> - ..."
}

MinimizedBlind(a) => !OwnWindow(a) && SafeWinGetMinMax(WindowOf(a)) = -1 && MinimizeBlinds()

; Windows stops drawing a minimized Remote Desktop window, unless it was told not to
MinimizeBlinds() {
    static key := "\SOFTWARE\Microsoft\Terminal Server Client", value := "RemoteDesktop_SuppressWhenMinimized"
    return RegRead("HKLM" key, value, 0) != 2 && RegRead("HKCU" key, value, 0) != 2
}

; Most of its window can be seen now. What this window covers does not count
InSight(a) {
    hwnd := WindowOf(a), seen := 0, points := 0
    if !SafeWinGetPos(&x, &y, &w, &h, hwnd)
        return false
    loop 36 {
        px := Round(x + w * (Mod(A_Index - 1, 6) + 0.5) / 6), py := Round(y + h * ((A_Index - 1) // 6 + 0.5) / 6)
        point := py << 32 | px & 0xFFFFFFFF, at := DllCall("WindowFromPoint", "Int64", point, "Ptr")
        at := covered.film && covered.film.Is(at) ? covered.hwnd : DllCall("GetAncestor", "Ptr", at, "UInt", 3, "Ptr")       ; a film: the window under it
        points += at != panel.p.hwnd, seen += at = hwnd && DllCall("MonitorFromPoint", "Int64", point, "UInt", 0, "Ptr") != 0        ; not off the screen
    }
    return seen > points / 2
}

; Out of the way (22/12/2026, user: "a Hide button after Show"). It must still
; be drawn, or its macro sees nothing. Our own window goes off the screen when
; it is asked to minimize (DesktopWindow.ahk); the one of Windows is minimized
; where Windows still draws it then, else it goes behind the others
HideDesktop(a) {
    static told := false
    hwnd := WindowOf(a)
    RemoveFilm()
    if !WinThere(hwnd)
        return
    if OwnWindow(a) {
        try PostMessage(0x112, 0xF020, 0, , hwnd)                           ; WM_SYSCOMMAND, SC_MINIMIZE
        Sleep(150)
    } else if !MinimizeBlinds()
        SafeWinMinimize(hwnd)
    else {
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
        if !told
            Popup("The window of " a.name " is now behind the others.`n`nIt is not minimized: Windows would stop drawing it, and its macro would see nothing.",
                  PANEL_TITLE, 0x40)
        told := true
    }
}

; "Show" / "Open". The window of Windows cannot show the macro alone nor have
; another bar: once, ours is offered for an account that has a file of the user
ShowAccount(a) {
    if (a.rdp != "" && a.own = "") {
        a.own := Popup("Show " a.name " in the window of BeepBoop?`n`nIt shows only the macro, and your mouse stays free until you click in it. "
            . "The password of the Windows account " a.user " (not a PIN) is asked once, then kept on this PC.`n`n"
            . "No: the window of Windows, as before. To change later: •••.", PANEL_TITLE, 0x24) = "Yes" ? 1 : 0
        SaveAccount(a)
    }
    OpenDesktop(a)
}

; Its desktop moves from one window to the other, nothing in it stops
ChangeWindow(a) {
    a.own := OwnWindow(a) ? 0 : 1
    SaveAccount(a)
    AddToLog(a.name ": shown in the window of " (a.own ? "BeepBoop" : "Windows"))
    if DesktopActive(a)
        OpenDesktop(a)
}

; The window of Windows takes the mouse as soon as it is the active one: a gray
; film over it, active in its place, until a click. Gone as soon as another
; window is active, or this one has moved
ShowUnderFilm(hwnd) {
    RemoveFilm()
    if !SafeWinActivate(hwnd)
        return false
    if !SafeWinGetClientPos(&x, &y, &w, &h, hwnd)
        return true
    covered.film := GrayFilm(0, UseUnderFilm, "Your mouse and keyboard stay out of it until then.`nTo leave later: press the Windows key.")
    covered.hwnd := hwnd, covered.place := x "," y "," w "," h
    covered.film.Cover(x, y, w, h), covered.film.Set("on")
    SafeWinActivate(covered.film.film.Hwnd)
    SetTimer(WatchFilm, 150)
    return true
}

WatchFilm() {
    if (covered.film && WinActive(covered.film.film.Hwnd) && SafeWinGetClientPos(&x, &y, &w, &h, covered.hwnd) && x "," y "," w "," h = covered.place)
        return
    RemoveFilm()
}

UseUnderFilm() {
    hwnd := covered.hwnd
    RemoveFilm()
    SafeWinActivate(hwnd)
}

RemoveFilm() {
    SetTimer(WatchFilm, 0)
    if covered.film
        covered.film.Remove(), covered.film := 0
}

; Shows it, or opens it (with the macro of today). false: not opened
OpenDesktop(a, ask := true) {
    hwnd := WindowOf(a)
    if (hwnd && OwnWindow(a)) {
        try PostMessage(0x8001, 0, 0, , hwnd)                               ; WM_SHOWN of DesktopWindow.ahk: under its film
        return SafeWinActivate(hwnd)
    }
    if (hwnd && DesktopActive(a))
        return ShowUnderFilm(hwnd)
    if (why := RemoteDesktopTrouble()) {
        Popup(why, PANEL_TITLE, 0x30)
        return false
    }
    if !WindowsSessions().Has(StrLower(a.user)) {
        if (ask && !EnoughMemory(1))
            return false
        if (a.folder != MACRO_DIR)
            CopyMacro(a.folder)
    }
    if (ClosingFor(a) >= 0) {                                               ; of the last time: it would close again
        a.closeAt := 0
        try FileDelete(a.folder "\Lib\Settings\command.ini")
    }
    AddToLog(a.name ": opening its desktop")
    if !OwnWindow(a) {
        if !FileExist(a.rdp)
            throw Error("Its Remote Desktop file is gone:`n" a.rdp)
        Run('mstsc.exe "' a.rdp '"')
    } else
        Run('"' A_AhkPath '" "' A_ScriptDir '\Lib\AccountWindow.ahk" ' a.user, A_ScriptDir "\Lib")
    if !OrderWaiting(a.folder)
        SendOrder(a.folder, "name")                                         ; "Opening its macro..." until it reads it
    return true
}

; Room for n more desktops? If not: the user decides
EnoughMemory(n) {
    free := FreeMemory()
    if (free.ram >= n * ACCOUNT_RAM - 0.5 && free.promise >= n * ACCOUNT_RAM + 0.5)
        return true
    return Popup(Format("Only {:.1f} GB of memory free on this PC. An account uses about {} GB{}.`n`nClose a game or the browser first, "
        . "or Roblox may crash. Open anyway?", Min(free.ram, free.promise), ACCOUNT_RAM, n > 1 ? ", and " n " are to open" : ""),
        PANEL_TITLE, 0x134) = "Yes"
}


; ==============================================================================
; + Add Account
; ==============================================================================
AskNewAccount(*) {
    why := RemoteDesktopTrouble()
    if why {
        Popup(why, PANEL_TITLE, 0x30)
        return
    }
    r := AskText("Name of the account (as you like: Alt 2, Farm...).`n`nA new Windows account of this PC is made for it, with its own Roblox and "
        . "its own macro, without OneDrive, weather and other things the macro does not need. Windows asks for your approval.`n`nThere is already a Windows account for it? Type the name of this Windows account.",
        PANEL_TITLE " - Add", "", 420)
    name := CleanName(r.Value)
    if (r.Result != "OK" || name = "")
        return
    for a in accounts {
        if (a.name != name && a.user != name)
            continue
        if !a.hidden {
            Popup(name " is already in the list.", PANEL_TITLE, 0x40)
            return
        }
        a.hidden := false                                                   ; removed before: back
        SaveAccount(a)
        BuildPanel()
        return
    }
    Guarded("Add Account", (*) => AddAccount(name))()
}

AddAccount(name) {
    if (WindowsAccount(name).sid != "" && name != A_UserName) {             ; its password is asked by its window
        if (Popup("There is a Windows account " name " on this PC. Use it?", PANEL_TITLE " - Add", 0x24) != "Yes")
            return
        a := NewAccount(name)
    } else {
        a := NewAccount(NewUserName(name), name)
        if !SetUpAsAdmin(a, true)
            return
    }
    accounts.Push(a)
    BuildPanel()
    SetUpAccount(a)
}

; What only an administrator can do (AccountSetup.ahk; Windows asks): makes the
; Windows account (new), its profile and the shortcuts in it. false: not done
SetUpAsAdmin(a, new := false) {
    password := new ? NewPassword() : ""
    if !(done := AsAdmin(a, Map("User", a.user, "Name", a.name, "Folder", a.folder, "Ahk", A_AhkPath, "Password", new ? Hide(password, true) : "")))
        return false
    who := WindowsAccount(a.user)
    a.sid := who.sid, a.profile := who.profile, a.linked := true
    if new {
        a.fresh := true
        SaveAccount(a)
        IniWrite(Hide(password), ACCOUNTS_INI, a.user, "Password")
        AddToLog(a.name ": Windows account " a.user " made" (done.light != "" ? ", not made light: " done.light : ""))
    }
    return true
}

; One job of AccountSetup.ahk. false: the user did not approve it, else { left,
; light }: folders not deleted, settings refused. An error says why it failed
AsAdmin(a, what) {
    job := A_Temp "\BeepBoop_account_" A_TickCount ".ini"
    try {
        for key, value in what
            IniWrite(value, job, "Job", key)
        try RunWait('*RunAs "' A_AhkPath '" "' A_ScriptDir '\Lib\AccountSetup.ahk" "' job '"')
        catch {                                                              ; "No" in Windows' question
            AddToLog(a.name ": not approved")
            return false
        }
        if (IniRead(job, "Result", "Done", 0) != 1)
            throw Error(IniRead(job, "Result", "Why", "The administrator part gave no answer."))
        return { left: IniRead(job, "Result", "Left", ""), light: IniRead(job, "Result", "Light", "") }
    } finally
        try FileDelete(job)
}
