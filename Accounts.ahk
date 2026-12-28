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
;   Stop         closes its desktop, with the macro and Roblox (user 22/12/2026).
;                While another account plays, only the macro and Roblox: Roblox
;                crashes in the others when a desktop opens or closes
;                (RobloxBesides). The desktop closes once they have stopped
;   Start All    all the desktops first, then Roblox and the macros
;   Show / Hide  its window in front, or out of the way: it plays on. In front,
;                it is under a gray film: the mouse stays out until a click.
;                This window comes back in front of it, to have Hide at hand
;   + Add        makes a Windows account (AccountSetup.ahk, as administrator)
;   ••• > Delete deletes one made here, with all that is in it (same file)
;   Install RDP  puts RDP Wrapper in and turns Remote Desktop on (24/12/2026).
;                Shown when it is needed; "Repair RDP" when something is wrong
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
#Include %A_ScriptDir%\Lib\RemoteDesktop.ahk
#Include %A_ScriptDir%\Lib\PictureFile.ahk
#Include %A_ScriptDir%\Lib\Update.ahk

global MACRO_VERSION := VersionIn(A_ScriptDir)
global PANEL_TITLE := "BeepBoop Accounts", PANEL_W := 700, ROW_H := 58
global SLOW_S      := 90                ; an order not read after this: something is in the way
global MACRO_CLOSED := "Its macro is closed.", WINDOW_CLOSED := "Its window is closed: the macro cannot play."
global NEXT_DESKTOP_MS := 45000         ; Start All: a desktop that opens takes the PC for a while; the next one once its macro is open, or after this
global OPENING_MS := 60000              ; a desktop asked for with Show has this long to be on the screen (LookInFront)
global FRONT_MS := 1500                 ; ... then this long to be the active window
global MACRO_WAIT_S := 180              ; Start All: then its macro has this long to open (FIRST_S the first time)
global STATE_GREEN := "9ECE6A", STATE_BLUE := "7AA2F7", STATE_ORANGE := "E0AF68", STATE_RED := "F7768E", STATE_GRAY := "6B7394"
global ui := { win: 0, logoColor: LOGO_COLORS[Random(1, LOGO_COLORS.Length)] }      ; Popup.ahk, Look.ahk
global panel := { p: 0, rows: [], memory: 0, link: 0, remote: 0 }
global remote := { state: { kind: "ok", short: "", why: "" }, key: "ok|", next: "", busy: "" }     ; can several desktops be open here (RemoteDesktop.ahk)
global covered := { film: 0, hwnd: 0, place: "" }                 ; film over a window of Windows (ShowUnderFilm)
global REMOTE_LOOK_MS := 10000                                  ; Remote Desktop is looked at this often while all is well
global accounts := [], startQueue := []
global backInFront := 0                                         ; { a, until, seen }: Show was pressed, this window comes back in front of that desktop (ComeBack)
global newFilesFor := Map()                                     ; folder -> the macro (its Pid) opened before its new files (KeepCopiesFresh)
global copiesSeen := { marks: "", done: Map(), failed: Map() }

SetWorkingDir(A_ScriptDir)
OnError((e, *) => (AddToLog("Error: " e.Message " (" e.What ", line " e.Line ")"), 0))
if FileExist(LogoFile("ico"))
    TraySetIcon(LogoFile("ico"))        ; the window takes it
AddToLog("===== Opened, " (A_IsAdmin ? "as administrator, " : "") "Windows " A_OSVersion " " WindowsEdition() ", screen at " Round(A_ScreenDPI / 96 * 100) " %"
    . (InAccountDesktop() ? ", in the desktop of an account" : ""))
if (InAccountDesktop() && Popup(WrongDesktopText() "`n`nOpen it here anyway?", PANEL_TITLE, 0x134) != "Yes")
    ExitApp()
accounts := ReadAccounts()
KnowTheirMacros()
LookAtRemote(true)
BuildPanel()
SetTimer(LookAtAll, 2000)
SetTimer(KeepCopiesFresh, 10000)
InitUpdate({ found: ShowNewVersion, playing: (*) => false, again: (*) => newVersion.seen := "" })      ; again: OpenAgainIfUpdated

; Every 2 s. The list of the desktops that are open: asked once for all
LookAtAll() {
    LookAtRemote(), CloseRested()
    sessions := WindowsSessions()
    GiveRoblox(sessions), RefreshPanel(sessions), OpenAgainIfUpdated()
}

; ==============================================================================
; The window
; ==============================================================================
BuildPanel() {
    old := panel.p
    place := old && WinThere(old.hwnd) ? PlaceOf(old.hwnd) : PlaceGiven()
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
    if newVersion.found
        y := AddNotice(p, y, STATE_BLUE, "BeepBoop Macro " newVersion.found.version " is out",
                     "This one is " MACRO_VERSION ". The macros of the accounts get it at their next start.", ["Update", true, (*) => OfferVersion()]).y
    if (remote.busy != "" || remote.state.kind != "ok")
        y := AddRemoteRow(p, y)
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
    panel.memory := g.Add("Text", Format("x{} y{} w120 h20 +0x200 Background{}", POP_PAD + 136, y + 16, POP_FOOT_BG))
    links := []
    for label in ["Remote Desktop", "Desktop shortcut"]
        links.Push(g.Add("Text", Format("x{} y{} w100 h20 +0x200 Background{} c7AA2F7", POP_PAD + 156 + 106 * A_Index, y + 16, POP_FOOT_BG), label))
    links[1].OnEvent("Click", ShowRemoteMenu)
    links[2].OnEvent("Click", (*) => PutOnDesktop())
    panel.link := links[2], panel.link.Visible := !FileExist(A_Desktop "\" PANEL_TITLE ".lnk")
    SetFont(g)
    if (shown > 1)
        PopupFooterButtons(p, y, PANEL_W, [["Stop All", false, StopAll], ["Start All", true, StartAll]])
    PopupTitleBar(p, PANEL_W, true)
    RefreshPanel()
    g.Show((place ? "Hide " : "") "w" PANEL_W " h" (y + POP_FOOT_H))
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)          ; rounded corners
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "UInt*", POP_BORDER_REF, "UInt", 4)
    if place
        ShowAsBefore(g.Hwnd, place, old ? old.hwnd : 1)
    if old {
        popWindows.Delete(old.hwnd)
        old.g.Destroy()
    }
}

; Where a window is, and how: "front", "behind" the others, "low" (in the taskbar)
PlaceOf(hwnd) {
    was := WindowPlacement(hwnd)
    return { x: NumGet(was, 28, "Int"), y: NumGet(was, 32, "Int"),
             how: DllCall("IsIconic", "Ptr", hwnd) ? "low" : DllCall("GetForegroundWindow", "Ptr") = hwnd ? "front" : "behind" }
}

; The same, given by the window that closed (OpenAgainIfUpdated). 0 = none
PlaceGiven() => A_Args.Length && RegExMatch(A_Args[1], "^--place=(-?\d+),(-?\d+),(\w+)$", &m) ? { x: Integer(m[1]), y: Integer(m[2]), how: m[3] } : 0

; The window made again takes the place of the old one: it does not come in front
; of what the user looks at. under: the window it goes behind (1 = all)
ShowAsBefore(hwnd, place, under) {
    now := WindowPlacement(hwnd)
    w := NumGet(now, 36, "Int") - NumGet(now, 28, "Int"), h := NumGet(now, 40, "Int") - NumGet(now, 32, "Int")
    NumPut("UInt", place.how = "low" ? 7 : place.how = "behind" ? 4 : 1, now, 8)                            ; SW_SHOWMINNOACTIVE, SW_SHOWNOACTIVATE, SW_SHOWNORMAL
    NumPut("Int", place.x, "Int", place.y, "Int", place.x + w, "Int", place.y + h, now, 28)
    if (place.how != "front")
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", under, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)      ; not moved, sized or activated
    DllCall("SetWindowPlacement", "Ptr", hwnd, "Ptr", now)
}

WindowPlacement(hwnd) {
    was := Buffer(44, 0)
    NumPut("UInt", 44, was)
    DllCall("GetWindowPlacement", "Ptr", hwnd, "Ptr", was)
    return was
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

; Above the accounts, when Windows does not open several desktops here: what is
; wrong, and the button. While the button works: what it does
AddRemoteRow(p, y) {
    s := remote.state, busy := remote.busy != ""
    name := s.kind = "install" ? "Install RDP" : s.kind = "repair" ? "Repair RDP" : "Why?"
    row := AddNotice(p, y, busy || s.kind = "install" ? STATE_BLUE : s.kind = "repair" ? STATE_ORANGE : STATE_RED, "Remote Desktop",
                   busy ? remote.busy : s.short, busy ? 0 : [name, s.kind != "no", Guarded(name, RemoteButton)])
    panel.remote := row.text
    return row.y
}

; A line above the accounts: dot, title, text, and one button [label, main, fn]
; (0 = none). Returns its text and where the next one goes
AddNotice(p, y, color, title, text, button) {
    g := p.g, right := PANEL_W - POP_PAD
    g.Add("Text", Format("x{} y{} w{} h1 Background{}", POP_PAD, y, PANEL_W - 2 * POP_PAD, POP_LINE))
    SetFont(g, "s11 Norm c" color)
    g.Add("Text", Format("x{} y{} w18 h20 +0x200", POP_PAD, y + 9), "●")
    SetFont(g, "s10 Bold cFFFFFF")
    g.Add("Text", Format("x{} y{} w400 h20", POP_PAD + 22, y + 9), title)
    SetFont(g, "s9 Norm c" POP_HELP)
    said := g.Add("Text", Format("x{} y{} w{} h18 +0x4080", POP_PAD + 22, y + 31, right - POP_PAD - 22 - 122), text)
    SetFont(g)
    if button
        PopupButton(p, right - 112, y + (ROW_H - POP_BTN_H) // 2 + 1, 112, button*)
    return { text: said, y: y + ROW_H }
}

; A newer version of the macro (Update.ahk). The window is made again: not under a pop-up
ShowNewVersion(*) {
    if (popWindows.Count > 1 || remote.busy != "")
        return SetTimer(ShowNewVersion, -3000)
    BuildPanel()
}

; This folder was updated, here or by the macro: this window too is of the new version
OpenAgainIfUpdated() {
    if (popWindows.Count > 1 || newVersion.busy || remote.busy != "" || startQueue.Length || !UpdatedMeanwhile())
        return
    for a in accounts
        if a.deleting
            return
    place := PlaceOf(panel.p.hwnd)
    AddToLog("Updated to " VersionIn(A_ScriptDir) ": this window opens again")
    Run(Format('"{}" /restart "{}" --place={},{},{}', A_AhkPath, A_ScriptFullPath, place.x, place.y, place.how), A_ScriptDir)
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

RefreshPanel(sessions := 0) {
    if !panel.p
        return
    sessions := sessions ? sessions : WindowsSessions()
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
        if (InQueue(a) && !a.openAt)                      ; "Closed." for 45 s: the user thought Start All had forgotten it (27/12/2026)
            return S("Waiting for its turn: opens after " ((now := OpeningNow()) ? now.name : "the others") ".", STATE_BLUE)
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
    m := MacroState(a.folder, desk.id), rests := Waits(a) && !(waiting && waiting.what = "start")
    if (rests && !m.running)
        return S("Stopped. Its desktop closes when the others have stopped.", STATE_GRAY, "start", "Show")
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
    if (m.text = "" && !m.running && !m.paused)            ; written a moment after the rest
        return S("Opening its macro...", STATE_BLUE, , "Show")
    if (m.text = "")                                      ; it plays, but does not know its name (RepairFolder)
        m.text := "its preset is not known"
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
    if (InQueue(a) && (now := OpeningNow()) && now != a)       ; started now, its Roblox would crash when that desktop opens
        return S("Ready. Starts once " now.name " is open.", STATE_BLUE, "stop", "Show")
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
    MenuUnder(row.more, m)
}

MenuUnder(ctrl, m) {
    ctrl.GetPos(&x, &y, , &h)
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
    if !RemoteDesktopReady()
        return
    if (a.folder != MACRO_DIR) {
        MakeAccountFolder(a.folder, a.sid)
        AddToLog(a.name ": " CopyMacro(a.folder) " files copied" (CopySettings(a.folder) ? ", with the settings" : ""))
    }
    if (a.folder != MACRO_DIR && RightsMissing(a.folder, a.sid))                ; the folder was there already
        GiveRights(a.folder, a.sid)
    if (IniRead(a.folder "\Lib\Settings\account.ini", "Account", "Name", "") = "")
        WriteAccountFile(a.folder, a.name, a.user, a.folder = MACRO_DIR, a.fresh)   ; this macro is known already: no first steps
    if (!a.linked && !(a.profile != "" && MakeShortcuts(a.profile, a.folder)) && !SetUpAsAdmin(a))
        return
    a.set := true
    SaveAccount(a)
    SendOrder(a.folder, "name", a.user)
    if !DesktopActive(a)
        OpenDesktop(a)
}

; Set before 25/12/2026: their macro does not know whose it is
KnowTheirMacros() {
    for a in accounts
        if (a.set && !a.elsewhere && a.sid != "") {
            RepairFolder(a)
            CloseStrayAgent(a.folder, a.user)
        }
}

; What the folder of an account needs, given back if it is gone (28/12/2026, a user: "Opening its
; macro..." for ever, Start All did nothing, no log). Its folder deleted, then made again by a plain
; copy: without its name the macro does not say what it does; without the right to delete a file
; there it can't take the order "start", and it stays Ready.
RepairFolder(a) {
    if (a.folder != MACRO_DIR && (!DirExist(a.folder) || RightsMissing(a.folder, a.sid))) {
        try {
            if DirExist(a.folder)
                GiveRights(a.folder, a.sid)
            else {
                MakeAccountFolder(a.folder, a.sid)
                CopyMacro(a.folder), CopySettings(a.folder)
            }
            AddToLog(a.name ": its folder repaired: " a.folder)
        } catch as e
            AddToLog(a.name ": its folder could not be repaired: " e.Message)
    }
    path := a.folder "\Lib\Settings\account.ini"
    try {
        if (IniRead(path, "Account", "Name", "") = "") {
            DirCreate(a.folder "\Lib\Settings")
            WriteAccountFile(a.folder, a.name, a.user, IniRead(path, "Account", "Ready", 1) != 0)
            AddToLog(a.name ": its macro did not know its name, written again")
        } else
            WriteAccountUser(a.folder, a.user)
    } catch as e
        AddToLog(a.name ": its name could not be written: " e.Message)
}

; Number of its Windows session, "" = none
SessionOf(a, sessions := 0) {
    sessions := sessions ? sessions : WindowsSessions()
    return sessions.Has(StrLower(a.user)) ? sessions[StrLower(a.user)].id : ""
}

; The macros of the other accounts run from a copy of this folder. It was only made by the
; Start of this window: Stop then Start in their desktop loaded the old files again
; (27/12/2026, the portals). Now the copies follow by themselves, once the files of this
; folder have stayed the same between two looks (an update may be writing them).
KeepCopiesFresh() {
    others := []
    for a in accounts
        if (a.folder != MACRO_DIR && a.set && !a.elsewhere && FileExist(a.folder "\Lib\Settings\account.ini"))
            others.Push(a)
    if !others.Length
        return
    marks := ""
    try for path in MacroFiles()
        marks .= FileGetSize(MACRO_DIR "\" path) " " FileGetTime(MACRO_DIR "\" path) "|" path "`n"
    catch
        return                                                              ; a file is being replaced: next time
    if (marks != copiesSeen.marks) {
        copiesSeen.marks := marks
        return
    }
    for a in others {
        if (copiesSeen.done.Get(a.folder, "") = marks)
            continue
        its := MacroState(a.folder, SessionOf(a))
        try count := CopyMacro(a.folder)
        catch as e {
            if (copiesSeen.failed.Get(a.folder, "") != marks)               ; said once, tried again each time
                copiesSeen.failed[a.folder] := marks, AddToLog(a.name ": its new files could not be copied yet (" e.Message ")")
            continue
        }
        copiesSeen.done[a.folder] := marks
        if !count
            continue
        if its.open
            newFilesFor[a.folder] := its.pid
        AddToLog(a.name ": " count " new files copied, read at its next Stop or Start")
    }
}

StartAccount(a, ask := true) {
    if WindowWaits(a)
        TellWindow(a, false)
    a.closeAt := a.restAt := 0
    Forget(startQueue, a)
    RepairFolder(a)
    if !DesktopActive(a) {
        SendOrder(a.folder, "start", a.user)                                       ; read by its macro, which opens with the desktop
        if !OpenDesktop(a, ask)
            try FileDelete(a.folder "\Lib\Settings\command.ini")
        return
    }
    changed := a.folder != MACRO_DIR && CopyMacro(a.folder), its := MacroState(a.folder, SessionOf(a))
    older := its.pid && newFilesFor.Get(a.folder, 0) = its.pid
    SendOrder(a.folder, its.open && (changed || older || its.place = "old") ? "restart" : "start", a.user)      ; it was opened with older files
    AddToLog(a.name ": start" (changed ? " (" changed " files copied)" : ""))
}

; Its macro, Roblox and its desktop: all closed, its memory is free again. Its
; desktop waits when another account plays (now: it does not)
StopAccount(a, now := false) {
    Forget(startQueue, a)
    if (!now && (others := RobloxBesides(a.user, Resting())) != "") {
        if TellWindow(a, true)
            return
        SendOrder(a.folder, "stop", a.user, "Rest=1")
        a.restAt := A_TickCount, a.freeAt := 0
        AddToLog(a.name ": stop, its desktop stays open: Roblox is open in " others)
        return
    }
    SendOrder(a.folder, "close", a.user)
    a.closeAt := A_TickCount, a.restAt := 0
    AddToLog(a.name ": stop, close its desktop")
}

; To its window, which then does the waiting. false: not there, or an old one
TellWindow(a, waits) {
    if !(hwnd := OwnWindow(a) ? WindowOf(a) : 0)
        return false
    try return SendMessage(WM_LATER, waits, 0, , hwnd, , , , 2000) = 1
    return false
}

WindowWaits(a) => (hwnd := OwnWindow(a) ? WindowOf(a) : 0) && DllCall("GetPropW", "Ptr", hwnd, "Str", WAITS_PROP, "Ptr") != 0

Waits(a) => a.restAt || WindowWaits(a)

; The accounts whose desktop only waits for the others
Resting() {
    list := Map()
    for a in accounts
        if Waits(a)
            list[StrLower(a.user)] := true
    return list
}

; Every 2 s: they close once nobody plays. For a while, not at once: a macro that
; restarts does not say that it runs
CloseRested() {
    if !(idle := Resting()).Count
        return
    sessions := WindowsSessions(), free := RobloxBesides("", idle) = ""
    for a in accounts {
        if !a.restAt
            continue
        m := MacroState(a.folder, SessionOf(a, sessions))
        if (!sessions.Has(StrLower(a.user)) || (m.open && m.running && A_TickCount - a.restAt > 30000)) {      ; closed, or started again from the inside
            a.restAt := 0
            continue
        }
        if !free
            a.freeAt := 0
        else if !a.freeAt
            a.freeAt := A_TickCount
        else if (A_TickCount - a.freeAt >= REST_FREE_MS)
            StopAccount(a, true)
    }
}

; Every 2 s: the macro of an account asks for the Roblox of this desktop
GiveRoblox(sessions) {
    for a in accounts {
        try {
            if a.copying
                EndRobloxCopy(a)
            else if (a.set && !a.elsewhere && sessions.Has(StrLower(a.user)) && !DirExist(a.folder "\" ROBLOX_COPY_NAME)
                && (m := MacroState(a.folder, SessionOf(a, sessions))).open && m.need = "roblox")
                BeginRobloxCopy(a)
        } catch as e {
            AddToLog(a.name ": Roblox not copied: " e.Message)
            a.copying := 0
        }
    }
}

; A desktop is about to open while others play: the user decides
OthersMayClose(others, what) {
    return others = "" || Popup("Roblox is open in: " others ".`n`nIt crashes there when another desktop opens (a problem of Roblox). Its macro opens it again by itself, "
        . "but the match is lost.`n`n" what, PANEL_TITLE, 0x134) = "Yes"
}

; Those that don't play. All the desktops first, one after the other, then the
; macros: a desktop that opens closes the Roblox of the others
StartAll(*) {
    sessions := WindowsSessions(), closed := 0
    startQueue.Length := 0
    for a in accounts {
        m := MacroState(a.folder, SessionOf(a, sessions))
        if (a.hidden || !a.set || a.deleting || a.sid = "" || (m.open && m.running && DesktopActive(a, sessions)))
            continue
        a.openAt := 0
        startQueue.Push(a)
        closed += !sessions.Has(StrLower(a.user))
    }
    if (closed && !EnoughMemory(closed)) {
        startQueue.Length := 0
        return
    }
    if (closed && !OthersMayClose(RobloxBesides(""), "Open the desktops that are closed?")) {
        open := []
        for a in startQueue
            if sessions.Has(StrLower(a.user))
                open.Push(a)
        startQueue.Length := 0, startQueue.Push(open*)
    }
    if startQueue.Length {
        AddToLog("Start All: " startQueue.Length " account(s), " closed " desktop(s) to open")
        SetTimer(StartNext, -10)
    }
}

InQueue(a) {
    for other in startQueue
        if (other = a)
            return true
    return false
}

; Start All: the desktop that opens now, 0 = none
OpeningNow() {
    for a in startQueue
        if (a.openAt && A_TickCount - a.openAt < NEXT_DESKTOP_MS && !(DesktopActive(a) && MacroState(a.folder, SessionOf(a)).open))
            return a
    return 0
}

StartNext() {
    next := 0, more := 0
    for a in startQueue
        if (!a.openAt && !DesktopActive(a))
            next ? more++ : next := a
    if (next && OpeningNow()) {
        SetTimer(StartNext, -1000)
        return
    }
    if next {
        next.openAt := A_TickCount, done := false
        Guarded("Start", (*) => done := OpenDesktop(next, false))()
        if !done
            Forget(startQueue, next)
        SetTimer(StartNext, -(done || !more ? 2000 : 10))
        return
    }
    if !startQueue.Length
        return
    for a in startQueue
        if (a.openAt && A_TickCount - a.openAt < (NeverOpened(a) ? FIRST_S : MACRO_WAIT_S) * 1000 && !MacroState(a.folder, SessionOf(a)).open) {
            SetTimer(StartNext, -2000)
            return
        }
    a := startQueue.RemoveAt(1)
    Guarded("Start", (*) => StartAccount(a, false))()
    if startQueue.Length
        SetTimer(StartNext, -3000)
}

StopAll(*) {
    AddToLog("Stop All" (startQueue.Length ? ", during Start All" : ""))
    startQueue.Length := 0
    SetTimer(StartNext, 0)
    for a in accounts
        if (!a.hidden && a.set && !a.deleting && DesktopActive(a))
            Guarded("Stop", StopAccount.Bind(a, true))()         ; not a fat arrow: it would lose the "a" of this loop
}

CloseAccount(a) {
    if (ClosingFor(a) > CLOSE_SLOW_S) {
        AddToLog(a.name ": did not close: " WhyStillOpen(a))
        if (Popup(a.name " did not close by itself.`n`nWindows can close it now: it asks for your approval.", PANEL_TITLE, 0x31) = "OK")
            AddToLog(a.name ": closed by Windows: " (SignOutAsAdmin(a.user) ? "asked" : "no"))
        return
    }
    others := RobloxBesides(a.user, Resting()), again := Waits(a)
    if (Popup(others != "" && !again
        ? "Close the desktop of " a.name "?`n`nIts macro and Roblox close now. The desktop itself closes when " others " has stopped: now, Roblox would crash there."
        : "Close the desktop of " a.name " now?`n`nIts macro, Roblox and all that is open in it are closed."
        . (others = "" ? "" : "`n`nRoblox would crash in " others ". Left alone, it closes by itself when they have stopped."), PANEL_TITLE, 0x134) != "Yes")
        return
    StopAccount(a, others = "" || again)
}

RenameAccount(a) {
    r := AskText("Name shown here, by its macro and on Discord:", PANEL_TITLE, a.name)
    if (r.Result != "OK" || (name := CleanName(r.Value)) = "" || name = a.name)
        return
    a.name := name
    SaveAccount(a)
    WriteAccountFile(a.folder, name, a.user)
    if DesktopActive(a)
        SendOrder(a.folder, "name", a.user)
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
    open := WindowsSessions().Has(StrLower(a.user)), left := "", others := open ? RobloxBesides(a.user, Resting()) : ""
    if (Popup("Delete " a.name " for good?`n`n" (a.sid = "" ? "Its Windows account is gone already. Its macro and its settings are deleted from this PC. "
        : "Its Windows account " a.user ", all the files in it, its macro and its settings are deleted from this PC. ") "This cannot be undone.`n`n"
        . "The Roblox account that plays there is not touched." (open ? "`n`nIts desktop is open: it is closed first." (others = "" ? "" : " Roblox crashes when a desktop closes: it would close too in " others ".") : ""), PANEL_TITLE, 0x134) != "Yes")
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
    SetTimer(LookInFront, 0)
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

; After Show, this window comes back in front of the desktop, once, as if it was
; clicked: Hide is at hand (27/12/2026, user: "you have to move the window to take
; it away", "not on top, just as if it was active"). Any window can cover it after
ComeBack(a) {
    global backInFront := { a: a, until: A_TickCount + OPENING_MS, seen: 0 }
    SetTimer(LookInFront, 100)
}

; The desktop can take a while to open. The user is in another window by then: nothing
LookInFront() {
    s := backInFront, hwnd := WindowOf(s.a), front := DllCall("GetForegroundWindow", "Ptr")
    if (!panel.p || !WinThere(panel.p.hwnd) || DllCall("IsIconic", "Ptr", panel.p.hwnd))
        return SetTimer(LookInFront, 0)
    if !(hwnd && WinThere(hwnd) && !DllCall("IsIconic", "Ptr", hwnd) && DllCall("MonitorFromWindow", "Ptr", hwnd, "UInt", 0, "Ptr")) {
        if (A_TickCount > s.until)
            SetTimer(LookInFront, 0)
        return
    }
    s.seen := s.seen ? s.seen : A_TickCount
    ours := front = panel.p.hwnd, late := A_TickCount - s.seen > FRONT_MS
    if (front = hwnd || (covered.film && covered.film.Is(front)) || (late && ours)) {
        SetTimer(LookInFront, 0)
        SafeWinActivate(panel.p.hwnd)
    } else if late
        SetTimer(LookInFront, 0)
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
    if (OpenDesktop(a) || WindowOf(a))
        ComeBack(a)
}

; Its desktop moves from one window to the other, nothing in it stops
ChangeWindow(a) {
    a.own := OwnWindow(a) ? 0 : 1
    SaveAccount(a)
    AddToLog(a.name ": shown in the window of " (a.own ? "BeepBoop" : "Windows"))
    if (DesktopActive(a) && OpenDesktop(a))
        ComeBack(a)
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
    if !RemoteDesktopReady() {
        startQueue.Length := 0                                              ; Start All: asked once
        return false
    }
    if !WindowsSessions().Has(StrLower(a.user)) {
        if (ask && !(EnoughMemory(1) && OthersMayClose(RobloxBesides(a.user, Resting()), "To avoid it next time: Start All opens all the desktops before Roblox.`n`nOpen the desktop of " a.name " now?")))
            return false
        if (a.folder != MACRO_DIR)
            CopyMacro(a.folder)
    }
    if (ClosingFor(a) >= 0) {                                               ; of the last time: it would close again
        a.closeAt := 0
        try FileDelete(a.folder "\Lib\Settings\command.ini")
    }
    if a.set
        RepairFolder(a)
    AddToLog(a.name ": opening its desktop")
    if !OwnWindow(a) {
        if !FileExist(a.rdp)
            throw Error("Its Remote Desktop file is gone:`n" a.rdp)
        Run('mstsc.exe "' a.rdp '"')
    } else
        Run('"' A_AhkPath '" "' A_ScriptDir '\Lib\AccountWindow.ahk" ' a.user, A_ScriptDir "\Lib")
    if !OrderWaiting(a.folder)
        SendOrder(a.folder, "name", a.user)                                         ; "Opening its macro..." until it reads it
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
; Install RDP / Repair RDP (24/12/2026)
; ==============================================================================
; Every 2 s, every REMOTE_LOOK_MS while all is well. Something wrong is shown when it is
; seen twice: a service that restarts is not. What was never put on this PC is shown at once
LookAtRemote(first := false) {
    static at := 0
    if (remote.busy != "" || popWindows.Count > 1)                          ; the window is made again: not under a pop-up
        return
    if (!first && remote.key = "ok|" && remote.next = "ok|" && A_TickCount - at < REMOTE_LOOK_MS)
        return
    at := A_TickCount
    try s := RemoteDesktopState()
    catch
        return
    key := s.kind "|" s.short, before := remote.next
    remote.next := key
    if (key = remote.key || (first ? s.kind = "repair" : key != before))
        return
    remote.state := s, remote.key := key
    AddToLog("Remote Desktop: " (s.kind = "ok" ? "ready" : s.short))
    if !first
        BuildPanel()
}

; What is being done, in its line of the window. "" = done
RemoteBusy(text) {
    was := remote.busy, remote.busy := text
    if (text = "") {
        s := RemoteDesktopState()
        remote.state := s, remote.key := remote.next := s.kind "|" s.short
    }
    if (was != "" && text != "")
        panel.remote.Text := text
    else
        BuildPanel()
    Sleep(50)                                                               ; drawn before what follows
}

; The link at the bottom: this is about the PC, not about one account
ShowRemoteMenu(link, *) {
    m := Menu(), fix := (RemoteDesktopState().kind = "install" ? "Install" : "Repair") " Remote Desktop..."
    m.Add(fix, Guarded("Repair Remote Desktop", RemoteButton))
    m.Add("Remove RDP Wrapper...", Guarded("Remove RDP Wrapper", RemoveWrapper))
    if (InStr(AddOnFile(), WRAP_DIR "\") != 1)                              ; not put in from here
        m.Disable("Remove RDP Wrapper...")
    MenuUnder(link, m)
}

; Install RDP / Repair RDP / Why?
RemoteButton() {
    s := RemoteDesktopState()
    if FixRemoteDesktop(s.kind = "ok" ? { kind: "repair", short: "", why: "Nothing wrong is seen here." } : s)
        Popup("Remote Desktop is ready." (panel.rows.Length ? "" : "`n`nYou can add your first account: + Add Account."), PANEL_TITLE, 0x40)
}

; Several desktops can be open, or the user lets this window make it so
RemoteDesktopReady() {
    s := RemoteDesktopState()
    return remote.busy = "" && s.kind = "ok" || FixRemoteDesktop(s)
}

; Pressed again, or another button, while it works
RemoteAtWork() {
    if (remote.busy != "")
        Popup("Remote Desktop is being made ready: wait for the end.", PANEL_TITLE, 0x40)
    return remote.busy != ""
}

; Asks, then does it all. True: several desktops can be open now, and nothing
; else is to be said
FixRemoteDesktop(s) {
    if RemoteAtWork()
        return false
    if (s.kind = "no") {
        Popup(s.why, PANEL_TITLE, 0x30)
        return false
    }
    new := s.kind = "install", addOn := AddOnFile(), what := new ? "Install RDP" : "Repair RDP"
    wrap := !IsServer() && (addOn = "" || AddOnTrouble(addOn) != "")
    spare := !wrap && s.short != "" && addOn != "" && InStr(addOn, WRAP_DIR "\") != 1       ; the user's own add-on: replaced only if it does not work again
    if (Popup(new ? InstallText(wrap) : RepairText(s.why, wrap, spare), PANEL_TITLE, new ? 0x41 : 0x31) != "OK")
        return false
    AddToLog(what ": Windows " A_OSVersion ", termsrv.dll " (FileGone(TERMSRV) ? "-" : FileGetVersion(TERMSRV)) ", add-on " (addOn = "" ? "none" : addOn))
    done := "", why := "", zip := "", users := ""
    for a in accounts
        users .= a.sid = "" || a.elsewhere ? "" : a.user "|"
    try {
        if (wrap || spare)
            try {
                RemoteBusy("Getting RDP Wrapper from its page...")
                zip := GetWrap()
                RemoteBusy("Checking that it knows this Windows...")
                CheckWrap(zip)
            } catch as e {
                if wrap
                    throw e
                zip := ""
            }
        RemoteBusy("Windows asks for your approval, then it takes about a minute...")
        done := AdminJob(Map("Do", "remote", "Zip", zip, "Spare", spare ? 1 : 0, "Users", users))
    } catch as e
        why := e.Message
    if (done && done.Restart = 1)
        WaitForRestart()
    AddToLog(what ": " (why != "" ? why : !done ? "not approved" : done.Did = "" ? "done" : done.Did))
    RemoteBusy("")
    if (why != "")
        Popup(what " did not work:`n`n" why, PANEL_TITLE, 0x10)
    else if !done
        return false
    else if (remote.state.kind != "ok")
        Popup(remote.state.why, PANEL_TITLE, 0x30)
    else if (done.Refused != "")
        Popup("Remote Desktop works, but Windows does not let these accounts in: " done.Refused ".`n`nWhy: " LOG_FILE, PANEL_TITLE, 0x30)
    else
        return true
    return false
}

InstallText(wrap) => "Several accounts at the same time need this on your PC:`n`n"
    . "- Remote Desktop, turned on. The firewall is not opened: other PCs stay out.`n"
    . (wrap ? "- RDP Wrapper (TermWrap " WRAP_VERSION ", free, by llccd), downloaded from its page on GitHub. Without it, Windows opens one desktop at a time. "
        . "It is not made or supported by Microsoft, and an antivirus may block it.`n`n"
        . "To take it out later: `"Remote Desktop`" at the bottom of this window. The option `"Second Desktop (beta)`" does not work with it.`n" : "")
    . "`nInstall now? Windows asks for your approval."

RepairText(why, wrap, spare) => why "`n`nThe repair:`n"
    . "- starts the Remote Desktop service of Windows again. Desktops that are open are cut for a moment, then come back.`n"
    . "- lets the accounts of this list in.`n"
    . (wrap ? "- puts in RDP Wrapper (TermWrap " WRAP_VERSION ", free, by llccd), downloaded from its page on GitHub.`n" : "")
    . (spare ? "- if it is not enough: puts RDP Wrapper (TermWrap " WRAP_VERSION ", free, by llccd), from its page on GitHub, in place of yours.`n" : "")
    . "`nRepair now? Windows asks for your approval."

RemoveWrapper() {
    if RemoteAtWork()
        return
    sessions := WindowsSessions()
    for a in accounts
        if (a.user != A_UserName && sessions.Has(StrLower(a.user))) {
            Popup("Stop your accounts first: the desktop of " a.name " is open.", PANEL_TITLE, 0x30)
            return
        }
    if (Popup("Take RDP Wrapper out of this PC?`n`nWindows gets its own Remote Desktop back. Your accounts stay, but their desktops no longer open, until you install it again.",
        PANEL_TITLE, 0x134) != "Yes")
        return
    RemoteBusy("Windows asks for your approval...")
    try {
        done := AdminJob(Map("Do", "unremote"))
        AddToLog("Remove RDP Wrapper: " (done ? done.Did : "not approved"))
        if (done && done.Restart = 1)
            WaitForRestart()
    } finally
        RemoteBusy("")
}

; ==============================================================================
; + Add Account
; ==============================================================================
AskNewAccount(*) {
    if !RemoteDesktopReady()
        return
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
    }
    AddToLog(a.name ": Windows account " a.user (new ? " made" : " used") (done.Did != "" ? ", " done.Did : "") (done.Light != "" ? ", not made light: " done.Light : ""))
    if (done.Restart = 1)
        WaitForRestart()
    return true
}

; One job of AccountSetup.ahk for this account (AdminJob, AccountTools.ahk).
; "" = the user did not approve it
AsAdmin(a, what) {
    if !(done := AdminJob(what))
        AddToLog(a.name ": not approved")
    return done
}
