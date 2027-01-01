; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/DesktopWindow.ahk - a window that shows another Windows desktop of this PC
; ==============================================================================
; Shared by SecondDesktopWindow.ahk (second desktop of the same Windows account)
; and AccountWindow.ahk (the desktop of another one). The desktop is shown by
; Windows' own Remote Desktop control. When there is none to show, or something
; to ask: a page with a heading, a text and up to 2 buttons.
; 22/12/2026, user: "show only what it takes to see the macro", "a nicer bar,
; with the design of the macro", "the mouse is in the macro at once":
;   picture   the macro window without its own title bar (the bar here replaces
;             it). It says where it is: Place in watchdog.ini. "Whole Desktop"
;             in the bar shows the rest too
;   mouse     stays out until a click on the picture (gray film, Film.ahk).
;             The left Alt key alone is leaving (user 22/12/2026). While the
;             macro plays, moving it out of the picture too
;   minimize  the window goes off the screen, not really minimized: Windows
;             stops drawing a minimized remote desktop, the macro would be blind
; The script gives bar.name, bar.folder (the macro there), bar.session (its
; Windows session, if the macro of that folder may also be in another one) and
; defines: Connected(), SignedIn(), Disconnected(reason), Failed(why) (events of
; the control) and AskClose() (X of the window).
; ==============================================================================

#Requires AutoHotkey v2.0
#Include %A_ScriptDir%\Gdip_All.ahk
#Include %A_ScriptDir%\Look.ahk
#Include %A_ScriptDir%\Film.ahk

global DESK_W := 1440, DESK_H := 810         ; smallest desktop: the macro window and the taskbar fit in it
global MACRO_PART := { x: 0, y: 0, w: 1266, h: 662 }       ; size of the macro window (GUI_W x GUI_H, Gui.ahk) under its title bar
global MACRO_BAR := 30 / 692                 ; its title bar: this part of its height
global BAR_H := 30, BAR_VIEW_W := 112, BAR_HOVER := "0x" TINT.barHover, BAR_CLOSE := "0xD32F2F"
global FILM_START_MS := 5000, FILM_AGAIN_MS := 2500        ; the film is seen this long: at first, when the mouse moves on it
global MACRO_WAIT_MS := 45000                ; the desktop is there, its macro not yet: a page meanwhile
global MACRO_GONE_MS := 15000                ; its macro starts again: the picture stays as it is
global WM_SHOWN := 0x8001                    ; from the Accounts window: "Show" was pressed
global LEAVE_TEXT := "to leave: press the left Alt key"
A_MaxHotkeysPerInterval := 300               ; Alt held down repeats itself: no warning

global win := 0, rdp := 0                    ; window, Remote Desktop control
global frame := 0, screen := 0               ; the picture: what is seen of the desktop, the control behind it
global film := 0
global desk := { w: DESK_W, h: DESK_H }      ; size of the desktop
global bar := { name: "", folder: "", session: "", logo: 0, title: 0, view: 0, less: 0, close: 0 }
global page := { shown: true, title: 0, body: 0, buttons: [] }               ; there is one at first
global now := { connected: false, hidden: false, leaving: false, resized: false, x: 0, y: 0, try: 0,
                using: false, playing: false, state: "", alt: false,          ; the mouse is in it, the macro plays, what it says, Alt is down
                macro: 0, macroAt: 0, whole: false, scale: 1, waitUntil: 0, filmUntil: 0 }

; ==============================================================================
; The Remote Desktop control
; ==============================================================================
; setup(control, its settings, its other settings): what is special to one script
AddScreen(setup) {
    global screen := 0, rdp := 0
    name := ""
    for version in [12, 11, 10, 9] {         ; checked first: AutoHotkey makes a web page out of an unknown name
        try clsid := RegRead("HKCR\MsTscAx.MsTscAx." version "\CLSID")
        catch
            continue
        name := "MsTscAx.MsTscAx." version
        break
    }
    if (name = "")
        throw Error("Remote Desktop is not in this Windows.")
    holder := frame.Add("ActiveX", "x0 y0 w640 h360 Hidden", name), control := holder.Value
    control.DesktopWidth := desk.w, control.DesktopHeight := desk.h
    try control.ColorDepth := 32
    more := control.AdvancedSettings9
    ; its own clipboard, no sound, nothing of this PC shared twice. No wallpaper nor
    ; animated menus, smooth letters (PerformanceFlags)
    for name, value in Map("SmartSizing", true, "EnableCredSspSupport", true, "AuthenticationLevel", 0, "RedirectClipboard", false,
                           "RedirectDrives", false, "RedirectPrinters", false, "RedirectPorts", false, "RedirectSmartCards", false,
                           "AudioRedirectionMode", 2, "EnableAutoReconnect", true, "ContainerHandledFullScreen", 1, "PerformanceFlags", 0x187)
        try more.%name% := value
    try control.SecuredSettings3.KeyboardHookMode := 0    ; Alt+Tab, Windows key: this desktop
    extended := ComObjQuery(control, "{302D8188-0052-4807-806A-362B628F9AC5}")  ; IMsRdpExtendedSettings
    try SetExtended(extended, "DesktopScaleFactor", 0x13, 100)               ; the macro's pictures are at 100 %
    try SetExtended(extended, "DeviceScaleFactor", 0x13, 100)
    try KeepMouseFree()
    setup(control, more, extended)
    ComObjConnect(control, RdpEvents)
    screen := holder, rdp := control
    Arrange()
    screen.Visible := true
}

; type: 0xB = yes / no (-1 / 0), 0x13 = number
SetExtended(settings, name, type, value) {
    v := Buffer(24, 0), NumPut("UShort", type, v), NumPut(type = 0xB ? "Short" : "UInt", value, v, 8)
    text := DllCall("OleAut32\SysAllocString", "Str", name, "Ptr")
    try ComCall(3, settings, "Ptr", text, "Ptr", v)
    finally DllCall("OleAut32\SysFreeString", "Ptr", text)
}

; The macro there moves its mouse at each click, and Windows' control pulls the
; user's mouse to the same place (SetCursorPos): no way out while it plays. In
; this program only, that function of the control does nothing: its line in the
; control's list of borrowed functions leads to a "return 1". false: not found
KeepMouseFree() {
    static nothing := 0
    dll := DllCall("GetModuleHandleW", "Str", "mstscax.dll", "Ptr")
    real := DllCall("GetProcAddress", "Ptr", DllCall("GetModuleHandleW", "Str", "user32.dll", "Ptr"), "AStr", "SetCursorPos", "Ptr")
    if (A_PtrSize != 8 || !dll || !real)
        return false
    if !nothing {
        nothing := DllCall("VirtualAlloc", "Ptr", 0, "Ptr", 4096, "UInt", 0x3000, "UInt", 4, "Ptr")
        NumPut("UInt", 0x1B8, "UShort", 0xC300, nothing)                     ; mov eax, 1 / ret
        DllCall("VirtualProtect", "Ptr", nothing, "Ptr", 4096, "UInt", 0x20, "UInt*", 0)                   ; read, run
    }
    list := dll + NumGet(dll, 0x3C, "UInt") + 24 + 112 + 12 * 8              ; directory 12: addresses of the borrowed functions
    at := dll + NumGet(list, 0, "UInt"), found := false
    loop NumGet(list, 4, "UInt") // 8 {
        slot := at + (A_Index - 1) * 8, address := NumGet(slot, "Ptr")
        if (address = nothing)
            return true                                                      ; done already
        if (address != real || !DllCall("VirtualProtect", "Ptr", slot, "Ptr", 8, "UInt", 4, "UInt*", &rights := 0))
            continue
        NumPut("Ptr", nothing, slot), found := true
        DllCall("VirtualProtect", "Ptr", slot, "Ptr", 8, "UInt", rights, "UInt*", 0)
    }
    return found
}

; Events of the Remote Desktop control. Handled a little later (SetTimer): the
; control waits for the answer.
class RdpEvents {
    static OnConnected(*) => SetTimer(Connected, -10)
    static OnLoginComplete(*) => SetTimer(SignedIn, -10)
    static OnDisconnected(reason, *) => SetTimer(Disconnected.Bind(reason), -10)
    static OnFatalError(code, *) => SetTimer(Failed.Bind("Remote Desktop error " code "."), -10)
}

; ==============================================================================
; The window
; ==============================================================================
BuildWindow(title) {
    global win, frame, film
    TakeTint(MacroState(bar.folder).theme)                 ; the colors its macro had last
    try TraySetIcon(LogoFile("ico"))                       ; the window takes this icon
    win := Gui("+Resize +MinSize420x230", title)
    win.BackColor := COLOR_BG
    win.MarginX := 0, win.MarginY := 0
    BuildBar()
    SetFont(win, "s14 Bold cE6E8EE")
    page.title := win.Add("Text", "x0 y40 w100 h30 Center")
    SetFont(win, "s10 Norm c" TINT.help)
    page.body := win.Add("Text", "x0 y80 w100 h60 Center")
    loop 2 {
        i := A_Index
        SetFont(win, "s9 Bold c" (i = 1 ? TINT.onAccent : "E6E8EE"))
        b := win.Add("Text", "x0 y150 w150 h32 Center +0x200 Background" (i = 1 ? TINT.accent : TINT.field))
        b.OnEvent("Click", (ctrl, *) => ctrl.Run.Call())
        b.Run := () => 0
        page.buttons.Push(b)
    }
    frame := Gui("-Caption -DPIScale +Parent" win.Hwnd)
    frame.BackColor := "000000", frame.MarginX := 0, frame.MarginY := 0
    frame.Show("NA x0 y2000 w64 h36")
    film := GrayFilm(win.Hwnd, UseDesktop, "Your mouse and keyboard stay out of it until then.`nTo leave: press the left Alt key.")
    win.OnEvent("Close", AskClose)
    win.OnEvent("Size", (*) => Arrange())
    Listen(5)
    OnExit((*) => Listen(0))                               ; the window goes away after the variables: no message to it then
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", win.Hwnd, "UInt", 20, "Int*", 1, "UInt", 4)               ; dark borders
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", win.Hwnd, "UInt", 34, "UInt*", ColorRef(TINT.edge), "UInt", 4)       ; as the pop-ups'
    win.Show("Hide w640 h360")
    DllCall("SetWindowPos", "Ptr", win.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x37)     ; OnFrameSize, from now on
    FitWindow(true)
    DllCall("ShowWindow", "Ptr", win.Hwnd, "Int", 5)       ; not win.Show(): it would add the height of Windows' title bar
    SetTimer(WatchMouse, 80)
    SetTimer(WatchMacro, 1000)
}

; times: 5 = on, 0 = off. Returns nothing (OnExit)
Listen(times) {
    for msg, fn in Map(0x0083, OnFrameSize, 0x0084, OnHitTest, 0x0214, OnSizing, 0x0232, OnSized, 0x0003, OnMoved,
                       0x0112, OnSysCommand, 0x0006, OnActivate, WM_SHOWN, OnShown)
        OnMessage(msg, fn, times)
    for msg in [0x100, 0x101, 0x102, 0x104, 0x105, 0x106]
        OnMessage(msg, KeysToDesktop, times)
}

; The title bar of the macro window: logo, name and what the macro does, then
; the view, "-" and "X"
BuildBar() {
    if (picture := LogoBitmap(LogoFile("png"), LOGO_AREA[1], BAR_H, LOGO_SIZE, COLOR_BAR))
        bar.logo := win.Add("Picture", "x0 y0 w" LOGO_AREA[1] " h" BAR_H, "HBITMAP:" picture)
    else
        bar.logo := win.Add("Text", "x0 y0 w" LOGO_AREA[1] " h" BAR_H " Background" COLOR_BAR)
    Add(font, text, fn, more := "Center +0x200") {
        SetFont(win, font " cWhite")
        ctrl := win.Add("Text", "x40 y0 w30 h" BAR_H " Background" COLOR_BAR " " more, text)
        if fn
            ctrl.OnEvent("Click", fn), ctrl.Lit := false
        return ctrl
    }
    bar.title := Add("s9 Bold", bar.name, 0, "+0x4280")    ; one line, "..." at the end if too long
    bar.view  := Add("s9 Norm", "Whole Desktop", (*) => ChangeView())
    bar.less  := Add("s16 Bold", "-", (*) => PostMessage(0x112, 0xF020, 0, , win.Hwnd))
    bar.close := Add("s10 Bold", "X", (*) => AskClose())
    SetFont(win)
}

; This window has the colors of the macro in it (user, 29/12/2026), also when its theme
; changes. "" = a macro from before: they stay
TakeTint(name) {
    global BAR_HOVER
    static icons := Map()                                  ; loaded once each
    if (!TINTS.Has(name) || name = TINT_NAME)
        return
    SetTint(name), BAR_HOVER := "0x" TINT.barHover
    if !win
        return
    win.BackColor := COLOR_BG
    page.body.SetFont("c" TINT.help)
    for i, b in page.buttons
        b.Opt("+Background" (i = 1 ? TINT.accent : TINT.field)), b.SetFont("c" (i = 1 ? TINT.onAccent : "E6E8EE"))
    if (bar.logo.Type = "Pic" && (picture := LogoBitmap(LogoFile("png"), LOGO_AREA[1], BAR_H, LOGO_SIZE, COLOR_BAR)))
        bar.logo.Value := "HBITMAP:" picture
    for ctrl in [bar.title, bar.view, bar.less, bar.close]
        ctrl.Opt("+Background" COLOR_BAR)
    for ctrl in [bar.view, bar.less, bar.close]
        ctrl.Lit := false
    film.Tint()
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", win.Hwnd, "UInt", 34, "UInt*", ColorRef(TINT.edge), "UInt", 4)
    try {
        TraySetIcon(LogoFile("ico"))
        for big in [0, 1] {                                ; WM_SETICON: title and taskbar
            if !icons.Has(name big)
                icons[name big] := LoadPicture(LogoFile("ico"), "Icon1 w" (big ? 32 : 16), &kind)
            SendMessage(0x80, big, icons[name big], win.Hwnd)
        }
    }
    DllCall("RedrawWindow", "Ptr", win.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x85)      ; all of it, erased first
    ArrangeBar()
}

ShowBar() {
    text := bar.name (now.using ? "  -  " LEAVE_TEXT : now.state != "" ? "  -  " now.state : "")
    if (bar.title.Text != text)
        bar.title.Text := text
    if (bar.view.Text != (text := now.whole ? "Macro Only" : "Whole Desktop"))
        bar.view.Text := text
    seen := now.connected && !page.shown && IsObject(now.macro)
    if (bar.view.Visible != seen)
        bar.view.Visible := seen, ArrangeBar()
}

ArrangeBar() {
    k := A_ScreenDPI / 96, w := ClientSize().w, h := Round(BAR_H * k), one := Round(BAR_H * k), view := bar.view.Visible ? Round(BAR_VIEW_W * k) : 0
    left := Round(LOGO_AREA[1] * k), right := Max(left + 10, w - 2 * one - view)
    for item in [[bar.logo, 0, left], [bar.title, left, right - left], [bar.view, right, Max(view, 1)], [bar.less, right + view, one],
                 [bar.close, right + view + one, Max(one, w - right - view - one)]]
        MoveTo(item[1].Hwnd, item[2], 0, item[3], h), item[1].Redraw()
}

ShowPage(heading, text, buttons := []) {
    page.shown := true, now.waitUntil := 0
    page.title.Text := heading, page.body.Text := text
    for i, b in page.buttons {
        b.Visible := i <= buttons.Length
        if (i <= buttons.Length)
            b.Text := buttons[i][1], b.Run := buttons[i][2]
    }
    page.title.Visible := page.body.Visible := true
    KeepOut()
    ShowBar()
    Arrange()
}

ShowDesktop() {
    page.shown := false, now.waitUntil := 0
    for ctrl in [page.title, page.body, page.buttons*]
        ctrl.Visible := false
    ShowBar()
    FitWindow()
    KeepOut(FILM_START_MS)
}

; Connected. Not Windows starting, then its desktop: the macro, as soon as it is
; there. A new account: all of it, there is something to do in it
DesktopThere() {
    now.connected := true, now.waitUntil := A_TickCount + MACRO_WAIT_MS
    if (IniRead(bar.folder "\Lib\Settings\account.ini", "Account", "Ready", 1) = 0)
        ShowDesktop()
    WatchMacro()
    if now.waitUntil {
        ShowPage("Opening the macro of " bar.name "...", "It is shown here as soon as it is ready.", [["Show the Desktop", ShowDesktop]])
        now.waitUntil := A_TickCount + MACRO_WAIT_MS
    }
}

; What the macro there says of itself (watchdog.ini), every second
WatchMacro() {
    m := MacroState(bar.folder), here := m.open && (bar.session = "" || bar.session = m.session), first := InStr(m.note, "First steps") = 1
    if here
        TakeTint(m.theme)
    now.playing := here && m.running && !m.paused
    now.state := !here || !now.connected ? "" : m.note != "" && !m.running ? m.note
               : (m.paused ? "Paused" : m.running ? "Running" : "Ready") (m.text != "" ? " - " m.text : "")
    part := here && !first ? MacroPart(m.place) : 0
    if part
        now.macroAt := A_TickCount
    else if (now.macro && !first && A_TickCount - now.macroAt < MACRO_GONE_MS)
        part := now.macro
    if (PartText(part) != PartText(now.macro)) {
        now.macro := part
        if !page.shown
            FitWindow()
    }
    if (now.waitUntil && (part || first || (here && m.place = "old") || A_TickCount > now.waitUntil))
        ShowDesktop()
    ShowBar()
}

; "x,y,w,h" of its window: the part of the desktop to show, 0 = not known
MacroPart(place) {
    if !RegExMatch(place, "^(-?\d+),(-?\d+),(\d+),(\d+)$", &m)
        return 0
    x := Max(0, Integer(m[1])), y := Max(0, m[2] + Round(m[4] * MACRO_BAR)), right := Min(desk.w, m[1] + m[3]), bottom := Min(desk.h, m[2] + m[4])
    return right - x > 400 && bottom - y > 300 ? { x: x, y: y, w: right - x, h: bottom - y } : 0
}

PartText(p) => p ? p.x "," p.y "," p.w "," p.h : ""

; The desktop keeps the size it has, so its windows stay where they are
SetDesk(width, height) {
    desk.w := Max(DESK_W, width), desk.h := Max(DESK_H, height)
    if rdp
        rdp.DesktopWidth := desk.w, rdp.DesktopHeight := desk.h
}

; The part of the desktop that is shown. While a page hides it: the size of the macro
ShownPart() => now.macro && !now.whole ? now.macro : page.shown ? MACRO_PART : { x: 0, y: 0, w: desk.w, h: desk.h }

ChangeView() {
    now.whole := !now.whole
    ShowBar()
    FitWindow()
}

; ==============================================================================
; Sizes, in px of the screen
; ==============================================================================
ClientSize() {
    rect := Buffer(16, 0), DllCall("GetClientRect", "Ptr", win.Hwnd, "Ptr", rect)
    return { w: NumGet(rect, 8, "Int"), h: NumGet(rect, 12, "Int") }
}

WindowRect(hwnd) {
    rect := Buffer(16, 0), DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rect)
    x := NumGet(rect, 0, "Int"), y := NumGet(rect, 4, "Int")
    return { x: x, y: y, w: NumGet(rect, 8, "Int") - x, h: NumGet(rect, 12, "Int") - y }
}

; What the borders and the bar add to the picture
Around() {
    all := WindowRect(win.Hwnd), inside := ClientSize()
    return { w: all.w - inside.w, h: all.h - inside.h + Round(BAR_H * A_ScreenDPI / 96) }
}

MoveTo(hwnd, x, y, w, h) => DllCall("MoveWindow", "Ptr", hwnd, "Int", x, "Int", y, "Int", w, "Int", h, "Int", true)

; The window takes the shape of what it shows: 1 px for 1 px, or the scale the
; user gave it, never larger than the screen
FitWindow(center := false) {
    hwnd := win.Hwnd
    if DllCall("IsZoomed", "Ptr", hwnd) {
        Arrange()
        return
    }
    at := WindowRect(hwnd), more := Around(), p := ShownPart()
    if now.hidden
        at.x := now.x, at.y := now.y
    middle := (at.y + at.h // 2) << 32 | (at.x + at.w // 2) & 0xFFFFFFFF, info := Buffer(40, 0), NumPut("UInt", 40, info)
    DllCall("GetMonitorInfoW", "Ptr", DllCall("MonitorFromPoint", "Int64", center ? 0 : middle, "UInt", 2, "Ptr"), "Ptr", info)
    left := NumGet(info, 20, "Int"), top := NumGet(info, 24, "Int"), right := NumGet(info, 28, "Int"), bottom := NumGet(info, 32, "Int")
    s := Min(now.scale, (right - left - more.w) / p.w, (bottom - top - more.h) / p.h)
    w := Round(p.w * s) + more.w, h := Round(p.h * s) + more.h
    x := center ? left + (right - left - w) // 2 : Max(left, Min(at.x, right - w))
    y := center ? top + (bottom - top - h) // 2 : Max(top, Min(at.y, bottom - h))
    if now.hidden
        now.x := x, now.y := y
    DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x14 | (now.hidden ? 2 : 0))
    Arrange()
}

; The bar, then the picture: what is shown of the desktop fills the window, its
; shape kept. The page: in the middle, the desktop put beside the window
; meanwhile (it stays connected)
Arrange() {
    if (!win || !frame)
        return
    size := ClientSize(), w := size.w, k := A_ScreenDPI / 96, top := Round(BAR_H * k), h := size.h - top
    if (w < 1 || h < 1)
        return
    ArrangeBar()
    p := ShownPart(), s := Min(w / p.w, h / p.h), pw := Round(p.w * s), ph := Round(p.h * s)
    if screen
        MoveTo(screen.Hwnd, -Round(p.x * s), -Round(p.y * s), Round(desk.w * s), Round(desk.h * s))
    MoveTo(frame.Hwnd, page.shown ? w + 50 : (w - pw) // 2, top + (page.shown ? 0 : (h - ph) // 2), pw, ph)
    OnMoved()
    if !page.shown
        return
    w := Round(w / k), h := Round(h / k)
    bw := Min(w - 40, 560), th := TextHeight(page.body, bw)
    y := BAR_H + Max(16, (h - th - 112) // 2)
    page.title.Move((w - bw) // 2, y, bw, 32)
    page.body.Move((w - bw) // 2, y + 42, bw, th)
    shown := 0
    for b in page.buttons
        shown += b.Visible
    x := (w - shown * 150 - (shown - 1) * 10) // 2
    for i, b in page.buttons
        b.Move(x + (i - 1) * 160, y + th + 66, 150, 32)
    for ctrl in [page.title, page.body, page.buttons*]
        ctrl.Redraw()
}

; Height of a text wrapped at that width
TextHeight(ctrl, width) {
    k := A_ScreenDPI / 96, box := Buffer(16, 0), NumPut("Int", Round(width * k), box, 8)
    dc := DllCall("GetDC", "Ptr", ctrl.Hwnd, "Ptr"), old := DllCall("SelectObject", "Ptr", dc, "Ptr", SendMessage(0x31, 0, 0, ctrl), "Ptr")
    DllCall("DrawTextW", "Ptr", dc, "Str", ctrl.Text, "Int", -1, "Ptr", box, "UInt", 0x410)      ; word break, size only
    DllCall("SelectObject", "Ptr", dc, "Ptr", old), DllCall("ReleaseDC", "Ptr", ctrl.Hwnd, "Ptr", dc)
    return Ceil(NumGet(box, 12, "Int") / k) + 2
}

; ==============================================================================
; The borders and the bar, in place of Windows' title bar
; ==============================================================================
; Windows' title bar is taken away, not the borders: they still resize the window
OnFrameSize(wParam, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd || !wParam)
        return
    top := NumGet(lParam, 4, "Int")
    DllCall("DefWindowProcW", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
    NumPut("Int", top + (DllCall("IsZoomed", "Ptr", hwnd) ? SysGet(33) + SysGet(92) : 0), lParam, 4)      ; maximized: its border is off the screen
    return 0
}

; The bar moves the window, a double click on it: the whole screen
OnHitTest(wParam, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd)
        return
    at := Buffer(8), NumPut("Int", lParam << 48 >> 48, "Int", lParam << 32 >> 48, at)
    DllCall("ScreenToClient", "Ptr", hwnd, "Ptr", at)
    x := NumGet(at, 0, "Int"), y := NumGet(at, 4, "Int"), size := ClientSize(), k := A_ScreenDPI / 96
    if (x < 0 || y < 0 || x >= size.w || y >= size.h)
        return                                             ; a border
    return y >= BAR_H * k ? 1 : (y < 4 * k && !DllCall("IsZoomed", "Ptr", hwnd)) ? 12 : 2          ; inside, top border, title bar
}

; Resized by its borders: the shape of the picture is kept
OnSizing(edge, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd)
        return
    p := ShownPart(), more := Around()
    left := NumGet(lParam, 0, "Int"), top := NumGet(lParam, 4, "Int"), right := NumGet(lParam, 8, "Int"), bottom := NumGet(lParam, 12, "Int")
    if (edge = 3 || edge = 6)                              ; top, bottom
        NumPut("Int", left + more.w + Round((bottom - top - more.h) * p.w / p.h), lParam, 8)
    else {
        h := more.h + Round((right - left - more.w) * p.h / p.w), up := edge = 4 || edge = 5       ; up: a corner of the top
        NumPut("Int", up ? bottom - h : top + h, lParam, up ? 4 : 12)
    }
    now.resized := true
    return true
}

OnSized(wParam, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd || !now.resized)
        return
    now.resized := false, now.scale := Max(0.2, (WindowRect(hwnd).w - Around().w) / ShownPart().w)
}

; The film follows
OnMoved(wParam := 0, lParam := 0, msg := 0, hwnd := 0) {
    if (!film || (hwnd && hwnd != win.Hwnd))
        return
    at := WindowRect(frame.Hwnd)
    film.Cover(at.x, at.y, at.w, at.h)
}

; ==============================================================================
; The mouse: out of the desktop, or in it
; ==============================================================================
; Out: gray film, seen for that long, and the desktop gets nothing
KeepOut(ms := 0) {
    now.using := false, now.filmUntil := A_TickCount + ms
    LeaveKey("Off")
    DllCall("EnableWindow", "Ptr", frame.Hwnd, "Int", false)
    if ((focus := DllCall("GetFocus", "Ptr")) = frame.Hwnd || DllCall("IsChild", "Ptr", frame.Hwnd, "Ptr", focus))
        DllCall("SetFocus", "Ptr", win.Hwnd)
    ShowBar()
    WatchMouse()
}

; In: the film was clicked
UseDesktop() {
    if (page.shown || !now.connected || now.hidden)
        return
    now.using := true
    LeaveKey("On")
    DllCall("EnableWindow", "Ptr", frame.Hwnd, "Int", true)
    film.Set("off")
    try WinActivate(win.Hwnd)
    try screen.Focus()
    ShowBar()
}

; The left Alt key, pressed and released alone: out, whether the macro plays or
; not. Only watched while the mouse is in. Alt+Tab and the others work as before,
; and so does AltGr (@ # on many keyboards), which is the right one
LeaveKey(state) {
    now.alt := false
    try Hotkey("~LAlt", LeaveKeyDown, state), Hotkey("~LAlt Up", LeaveKeyUp, state)
}

; The desktop gets this key too: with a Ctrl in between, Windows does not open the
; menu of the game there (it would take the next keys of the macro)
LeaveKeyDown(*) {
    if (now.alt || !now.using || !WinActive(win.Hwnd))
        return
    now.alt := true
    SendEvent("{Blind}{LCtrl}")
}

; A little later: the desktop has to know first that the key is up
LeaveKeyUp(*) {
    alone := now.alt && AltAlone(), now.alt := false
    if (alone && now.using && WinActive(win.Hwnd))
        SetTimer(LeaveDesktop, -80)
}

AltAlone() => A_PriorKey = "LAlt"            ; no other key since it went down

LeaveDesktop() {
    if now.using
        KeepOut(FILM_START_MS)
}

; The film comes back by itself while the macro plays: the mouse went out of the
; picture, or to another window. Else the desktop is used as any window
WatchMouse() {
    static lastX := 0, lastY := 0
    at := Buffer(8, 0), DllCall("GetCursorPos", "Ptr", at), x := NumGet(at, 0, "Int"), y := NumGet(at, 4, "Int")
    under := DllCall("WindowFromPoint", "Int64", NumGet(at, "Int64"), "Ptr"), moved := x != lastX || y != lastY, lastX := x, lastY := y
    for ctrl in [bar.view, bar.less, bar.close]
        if (ctrl.Lit != (on := under = ctrl.Hwnd))
            ctrl.Lit := on, ctrl.Opt("+Background" (!on ? COLOR_BAR : ctrl = bar.close ? BAR_CLOSE : BAR_HOVER)), ctrl.Redraw()
    if (page.shown || !now.connected || now.hidden) {
        film.Set("off")
        return
    }
    if now.using {
        if (now.playing && !(WinActive(win.Hwnd) && InPicture(x, y)))
            KeepOut(FILM_AGAIN_MS)
        return
    }
    if (moved && film.Is(under))
        now.filmUntil := Max(now.filmUntil, A_TickCount + FILM_AGAIN_MS)
    film.Set(A_TickCount < now.filmUntil ? "on" : "clear")
}

InPicture(x, y) {
    at := WindowRect(frame.Hwnd)
    return x >= at.x && y >= at.y && x < at.x + at.w && y < at.y + at.h
}

; Keys typed in the desktop: straight to it (else Tab, Enter, Esc and the
; arrows would move between the controls of this window)
KeysToDesktop(wParam, lParam, msg, hwnd) {
    if (!screen || page.shown || !now.using || !DllCall("IsChild", "Ptr", screen.Hwnd, "Ptr", hwnd))
        return
    return DllCall("SendMessageW", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
}

; ==============================================================================
; Off the screen and back
; ==============================================================================
; Minimize: off the screen instead (see the top), last of the windows
OnSysCommand(wParam, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd || (wParam & 0xFFF0) != 0xF020)       ; SC_MINIMIZE
        return
    GoOffScreen()
    return 0
}

GoOffScreen() {
    if now.hidden
        return
    win.GetPos(&x, &y)
    now.x := x, now.y := y, now.hidden := true
    KeepOut()
    far := SysGet(76) + SysGet(78) + 200                               ; right of all the screens
    active := WinActive(win.Hwnd)                                      ; not when the Accounts window hides it
    DllCall("SetWindowPos", "Ptr", win.Hwnd, "Ptr", 1, "Int", far, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x11)
    if active
        SetTimer(FocusNextWindow, -10)
}

; Its button in the taskbar
TaskbarButton(there) {
    try {
        bars := ComObject("{56FDF344-FD6D-11D0-958A-006097C9A090}", "{56FDF342-FD6D-11D0-958A-006097C9A090}")      ; ITaskbarList
        ComCall(3, bars), ComCall(there ? 4 : 5, bars, "Ptr", win.Hwnd)                                            ; HrInit, AddTab / DeleteTab
    }
}

ShowWindow() {
    if !now.hidden
        return
    now.hidden := false
    DllCall("SetWindowPos", "Ptr", win.Hwnd, "Ptr", 0, "Int", now.x, "Int", now.y, "Int", 0, "Int", 0, "UInt", 0x41)
    if !page.shown
        KeepOut(FILM_START_MS)
}

; "Show" in the Accounts window: the film again, wherever the window was
OnShown(wParam, lParam, msg, hwnd) {
    if (!win || hwnd != win.Hwnd)
        return
    ShowWindow()
    if !page.shown
        KeepOut(FILM_START_MS)
}

; Taskbar button, Alt+Tab, or the macro's button: back on the screen
OnActivate(wParam, lParam, msg, hwnd) {
    if (win && hwnd = win.Hwnd && (wParam & 0xFFFF) && now.hidden)
        SetTimer(ShowWindow, -10)
}

FocusNextWindow() {
    for hwnd in WinGetList() {
        try {
            if (hwnd = win.Hwnd || WinGetMinMax(hwnd) = -1 || WinGetTitle(hwnd) = "" || WinGetExStyle(hwnd) & 0x8000080)
                continue                                               ; tool window / cannot be activated
            cloaked := 0
            DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "Int*", &cloaked, "UInt", 4)
            if cloaked
                continue
            WinActivate(hwnd)
            return
        }
    }
    try WinActivate("ahk_class Shell_TrayWnd")
}
