; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Popup.ahk - the macro's own pop-ups, dark like its window (21/12/2026)
; ==============================================================================
; User: "a big white window with AutoHotkey's basic menu, a bit meh".
;   Popup(text, title, options)  instead of MsgBox: same options (buttons,
;                                icon, default button, OwnerN, Tn), same
;                                answers ("OK", "Cancel", "Yes", "No"...)
;   AskText(prompt, title, value) instead of InputBox: { Result, Value }
;   PopupWindow() and the helpers below: the macro's other small windows
;                                (Discord bot, picture picker, Robust Finds)
; Look: title bar of the macro (logo, title, X), dark background, flat
; buttons (the default one in the macro's blue), the bottom bar's color under
; the buttons, rounded corners (Windows 11). Keys: Enter = default button,
; Esc = Cancel / No / close, Ctrl+C = copy the text (as MsgBox did).
; Owned by the macro window (above it and Roblox), centered on it; no owner
; when it is minimized / hidden (centered on the screen then).
; If building one fails: the old MsgBox / InputBox instead.
; FileSelect (open / save a file) stays the Windows dialog.
; ==============================================================================

#Requires AutoHotkey v2.0

global POP_PAD         := 20
global POP_BAR_H       := 30          ; title bar, as the macro window's
global POP_FOOT_H      := 52          ; button bar
global POP_BTN_H       := 30
global POP_BTN_MIN_W   := 88
global POP_BTN_GAP     := 8
global POP_ICON_W      := 32
global POP_TEXT_MAX    := 440         ; wider text wraps
global POP_TEXT_MIN    := 200
global POP_SCROLL_H    := 380         ; taller text: in a box with a scroll bar
global POP_FIELD_H     := 28
global POP_TEXT        := "E6E8EE"
global POP_BTN_TEXT    := "E6E8EE"
global POP_CLOSE_HOVER := "0xD32F2F"  ; X of the title bar, as the macro window's
PopupColors()

; Those of the theme: at the start, and when it changes (ChangeTheme, Gui.ahk)
PopupColors() {
    global POP_FOOT_BG    := "0x" TINT.foot          ; the macro's bottom bar
    global POP_LINE       := "0x" TINT.edge          ; borders, line above the buttons
    global POP_BORDER_REF := ColorRef(TINT.edge)     ; POP_LINE as a COLORREF (0xBBGGRR), Windows 11 border
    global POP_HELP       := TINT.help               ; gray help text, as in the tabs
    global POP_BTN_BG     := "0x" TINT.field, POP_BTN_HOVER  := "0x" TINT.line
    global POP_MAIN_BG    := "0x" TINT.accent, POP_MAIN_HOVER := "0x" TINT.accentHover, POP_MAIN_TEXT := TINT.onAccent
    ; MsgBox icon value -> [glyph of Segoe Fluent Icons / MDL2 Assets, color, letter if no icon font]
    global POP_ICONS := Map(0x10, ["EA39", "F7768E", "×"], 0x20, ["E9CE", TINT.accent, "?"],
                            0x30, ["E7BA", "E0AF68", "!"], 0x40, ["E946", TINT.accent, "i"])
}
global POP_BUTTON_SETS := [["OK"], ["OK", "Cancel"], ["Abort", "Retry", "Ignore"], ["Yes", "No", "Cancel"],
                           ["Yes", "No"], ["Retry", "Cancel"], ["Cancel", "Try Again", "Continue"]]

global popWindows := Map()     ; hwnd -> popup object (keys, hover)
global popModal := Map()       ; owner hwnd -> modal pop-ups open on it (it comes back at 0)
global popIconFont := ""

OnMessage(0x0100, PopupKeyDown)   ; WM_KEYDOWN: Enter / Esc / Ctrl+C in a pop-up

; ==============================================================================
; Message (MsgBox)
; ==============================================================================
Popup(text := "", title := "BeepBoop Macro", options := 0) {
    try return PopupMessage(String(text), String(title), options)
    catch as e {
        try AddToLog("Pop-up not built (" e.Message "): Windows message instead")
        return MsgBox(text, title, options)
    }
}

PopupMessage(text, title, options) {
    o := PopupOptions(options)
    labels := POP_BUTTON_SETS[o.buttons < POP_BUTTON_SETS.Length ? o.buttons + 1 : 1]
    escape := PopupHas(labels, "Cancel") ? "Cancel" : PopupHas(labels, "No") ? "No" : labels[labels.Length]
    def := Min(o.def, labels.Length)
    p := PopupWindow(title, PopupOwner(o.owner))
    g := p.g
    answer := escape
    Finish(choice, *) {
        if p.closed
            return
        answer := choice
        PopupClose(p)
    }
    p.onEscape := Finish.Bind(escape)
    p.onEnter := Finish.Bind(labels[def])
    p.copy := text

    icon := POP_ICONS.Has(o.icon) ? POP_ICONS[o.icon] : 0
    tx := POP_PAD + (icon ? POP_ICON_W + 14 : 0)
    top := POP_BAR_H + POP_PAD
    SetFont(g, "s10 Norm c" POP_TEXT)
    size := PopupTextSize(g, text, POP_TEXT_MAX)
    tw := Max(size.w, POP_TEXT_MIN), th := size.h
    if (th > POP_SCROLL_H) {                      ; long text: scroll bar
        box := g.Add("Edit", Format("x{} y{} w{} h{} ReadOnly -E0x200 +VScroll Background{}", tx, top,
                     tw + 24, POP_SCROLL_H, COLOR_BG), StrReplace(StrReplace(text, "`r`n", "`n"), "`n", "`r`n"))
        PopupDarkTheme(box)
        tw += 24, th := POP_SCROLL_H
    } else {
        dy := (icon && th < POP_ICON_W) ? (POP_ICON_W - th) // 2 : 0
        g.Add("Text", Format("x{} y{} w{} h{} +0x80", tx, top + dy, tw, th), text)   ; 0x80: "&" shown as is
    }
    SetFont(g)
    if icon
        PopupIcon(g, POP_PAD, top, icon)

    widths := PopupButtonWidths(g, labels)
    w := Max(tx + tw + POP_PAD, widths.total + 2 * POP_PAD, 320)
    footY := top + Max(th, icon ? POP_ICON_W : 0) + POP_PAD
    PopupTitleBar(p, w)
    PopupFooter(p, footY, w)
    x := w - POP_PAD - widths.total
    for i, label in labels {
        PopupButton(p, x, footY + (POP_FOOT_H - POP_BTN_H) // 2, widths.each[i], label, i = def, Finish.Bind(label))
        x += widths.each[i] + POP_BTN_GAP
    }
    PopupShow(p, w, footY + POP_FOOT_H)
    if o.timeout
        SetTimer(Finish.Bind("Timeout"), -Round(o.timeout * 1000))
    PopupWait(p)
    return answer
}

; MsgBox options: number (buttons + icon + default button) and words OwnerN, Tn
PopupOptions(options) {
    o := { buttons: 0, icon: 0, def: 1, owner: 0, timeout: 0 }
    n := 0
    for part in StrSplit(Trim(String(options)), [" ", "`t"]) {
        if (part = "")
            continue
        if RegExMatch(part, "i)^Owner(\d+)$", &m)
            o.owner := Integer(m[1])
        else if RegExMatch(part, "i)^T(\d+(?:\.\d+)?)$", &m)
            o.timeout := Number(m[1])
        else if IsInteger(part)
            n |= Integer(part)
    }
    o.buttons := n & 0xF, o.icon := n & 0xF0, o.def := ((n >> 8) & 0xF) + 1
    return o
}

PopupHas(list, value) {
    for v in list
        if (v = value)
            return true
    return false
}

; ==============================================================================
; One line of text (InputBox): { Result: "OK" / "Cancel", Value }
; ==============================================================================
AskText(prompt, title := "BeepBoop Macro", value := "", width := 340) {
    try return PopupAskText(String(prompt), String(title), String(value), width)
    catch as e {
        try AddToLog("Pop-up not built (" e.Message "): Windows box instead")
        r := InputBox(prompt, title, "w" width " h130", value)
        return { Result: r.Result, Value: r.Value }
    }
}

PopupAskText(prompt, title, value, width) {
    p := PopupWindow(title, PopupOwner())
    g := p.g
    res := { Result: "Cancel", Value: value }
    top := POP_BAR_H + POP_PAD
    SetFont(g, "s10 Norm c" POP_TEXT)
    size := PopupTextSize(g, prompt, width)
    g.Add("Text", Format("x{} y{} w{} h{} +0x80", POP_PAD, top, width, size.h), prompt)
    edit := PopupField(p, POP_PAD, top + size.h + 10, width, value)
    SetFont(g)
    Finish(ok, *) {
        if p.closed
            return
        res.Result := ok ? "OK" : "Cancel"
        try res.Value := edit.Value
        PopupClose(p)
    }
    p.onEnter := Finish.Bind(true)
    p.onEscape := Finish.Bind(false)
    w := width + 2 * POP_PAD
    footY := top + size.h + 10 + POP_FIELD_H + POP_PAD
    PopupTitleBar(p, w)
    PopupFooter(p, footY, w)
    PopupFooterButtons(p, footY, w, [["OK", true, Finish.Bind(true)], ["Cancel", false, Finish.Bind(false)]])
    PopupShow(p, w, footY + POP_FOOT_H)
    try {
        edit.Focus()
        SendMessage(0x00B1, 0, -1, edit)           ; EM_SETSEL: all selected, typing replaces it
    }
    PopupWait(p)
    return res
}

; ==============================================================================
; Guide: short numbered steps (21/12/2026, user: "make the guide easier to
; read"). steps: [[title, details], ...] (details: "" or lines). extra:
; [[label, fn], ...] buttons left of OK (fn keeps the guide open). false: closed
; with the X or Escape, not with OK.
; ==============================================================================
PopupGuide(title, intro, steps, owner := 0, extra := []) {
    try return PopupGuideWindow(title, intro, steps, owner, extra)
    catch as e {
        try AddToLog("Pop-up not built (" e.Message "): Windows message instead")
        text := intro
        for i, s in steps
            text .= (text = "" ? "" : "`n`n") i ". " s[1] (s.Length > 1 && s[2] != "" ? "`n" s[2] : "")
        MsgBox(text, title, 0x40 (owner ? " Owner" owner : ""))
        return true
    }
}

PopupGuideWindow(title, intro, steps, owner, extra) {
    p := PopupWindow(title, PopupOwner(owner))
    g := p.g, w := 500, x := POP_PAD, fw := w - 2 * POP_PAD
    badge := 24, tx := x + badge + 14, tw := fw - badge - 14
    y := POP_BAR_H + 18
    if (intro != "")
        y := PopupBottom(PopupText(p, x, y, fw, intro, POP_HELP)) + 16
    for i, s in steps {
        SetFont(g, "s9 Bold c" POP_MAIN_TEXT)
        g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 Background{}", x, y, badge, badge, POP_MAIN_BG), i)
        SetFont(g)
        bottom := PopupBottom(PopupText(p, tx, y + 2, tw, s[1], "FFFFFF", 10, true))
        if (s.Length > 1 && s[2] != "")
            bottom := PopupBottom(PopupText(p, tx, bottom + 3, tw, s[2], POP_HELP))
        y := Max(bottom, y + badge) + 16
        if (i < steps.Length) {                      ; thin line between steps
            g.Add("Text", Format("x{} y{} w{} h1 Background{}", tx, y - 9, tw, POP_LINE))
        }
    }
    p.done := false
    Done(*) => (p.done := true, PopupClose(p))
    p.onEnter := Done, p.onEscape := (*) => PopupClose(p)
    specs := []
    for b in extra
        specs.Push([b[1], false, b[2]])
    specs.Push(["OK", true, Done])
    y += 4
    PopupTitleBar(p, w)
    PopupFooter(p, y, w)
    PopupFooterButtons(p, y, w, specs)
    PopupShow(p, w, y + POP_FOOT_H)
    PopupWait(p)
    return p.done
}

; ==============================================================================
; Window and parts (also for the macro's other small windows)
; ==============================================================================
; New pop-up window (hidden). owner: hwnd or 0. Returns the pop-up object:
;   g, hwnd, owner, closed, onEnter / onEscape (keys, X), copy (Ctrl+C text)
PopupWindow(title, owner := 0) {
    g := Gui("-Caption +ToolWindow +AlwaysOnTop" (owner ? " +Owner" owner : ""), title)
    g.BackColor := COLOR_BG
    g.MarginX := 0, g.MarginY := 0
    SetFont(g)
    p := { g: g, hwnd: g.Hwnd, title: title, owner: owner, closed: false, modal: false,
           onEnter: 0, onEscape: 0, copy: "", hover: [] }
    popWindows[g.Hwnd] := p
    g.OnEvent("Close", (*) => PopupEscape(p))      ; Alt+F4
    return p
}

; Owner of a new pop-up: this window if given and shown, else the macro
; window when it is shown (not minimized), else none
PopupOwner(hwnd := 0) {
    if (hwnd && DllCall("IsWindowVisible", "Ptr", hwnd))
        return hwnd
    if !ui.win
        return 0
    try hwnd := ui.win.Hwnd
    catch
        return 0
    return (DllCall("IsWindowVisible", "Ptr", hwnd) && !DllCall("IsIconic", "Ptr", hwnd)) ? hwnd : 0
}

; Title bar w wide: logo (drag), title (drag), X (= Esc). minimize: "-" too
PopupTitleBar(p, w, minimize := false) {
    g := p.g, x := 0
    if (hBmp := LogoBitmap(LogoFile("png"), LOGO_AREA[1], POP_BAR_H, LOGO_SIZE, COLOR_BAR)) {
        logo := g.Add("Picture", "x0 y0 w" LOGO_AREA[1] " h" POP_BAR_H, "HBITMAP:" hBmp)
        logo.OnEvent("Click", (*) => PopupDrag(p))
        x := LOGO_AREA[1]
    } else {
        g.Add("Text", "x0 y0 w12 h" POP_BAR_H " Background" COLOR_BAR).OnEvent("Click", (*) => PopupDrag(p))
        x := 12
    }
    SetFont(g, "s9 Bold cWhite")
    g.Add("Text", Format("x{} y0 w{} h{} +0x200 +0x80 Background{}", x, w - x - (minimize ? 60 : 30), POP_BAR_H, COLOR_BAR), p.title)
        .OnEvent("Click", (*) => PopupDrag(p))
    if minimize {
        SetFont(g, "s16 Bold cWhite")
        less := g.Add("Text", Format("x{} y0 w30 h{} Center +0x200 Background{}", w - 60, POP_BAR_H, COLOR_BAR), "-")
        less.OnEvent("Click", (*) => g.Minimize())
        PopupHover(p, less, COLOR_BAR, "0x" TINT.barHover)
    }
    SetFont(g, "s10 Bold cWhite")
    close := g.Add("Text", Format("x{} y0 w30 h{} Center +0x200 Background{}", w - 30, POP_BAR_H, COLOR_BAR), "X")
    close.OnEvent("Click", (*) => PopupEscape(p))
    PopupHover(p, close, COLOR_BAR, POP_CLOSE_HOVER)
    SetFont(g)
}

; Button bar from y to the bottom, w wide
PopupFooter(p, y, w) {
    p.g.Add("Text", Format("x0 y{} w{} h1 Background{}", y, w, POP_LINE))
    p.g.Add("Text", Format("x0 y{} w{} h{} Background{}", y + 1, w, POP_FOOT_H - 1, POP_FOOT_BG))
}

; Buttons on the right of the button bar: [[label, main, fn], ...]
PopupFooterButtons(p, footY, w, specs) {
    labels := []
    for s in specs
        labels.Push(s[1])
    widths := PopupButtonWidths(p.g, labels)
    x := w - POP_PAD - widths.total
    buttons := []
    for i, s in specs {
        buttons.Push(PopupButton(p, x, footY + (POP_FOOT_H - POP_BTN_H) // 2, widths.each[i], s[1], s[2], s[3]))
        x += widths.each[i] + POP_BTN_GAP
    }
    return buttons
}

PopupButtonWidths(g, labels) {
    SetFont(g, "s9 Bold")
    r := { each: [], total: 0 }
    for label in labels {
        bw := Max(POP_BTN_MIN_W, PopupTextSize(g, label).w + 32)
        r.each.Push(bw)
        r.total += bw + (A_Index > 1 ? POP_BTN_GAP : 0)
    }
    SetFont(g)
    return r
}

; Flat button (a Text control): main = the macro's blue (default button)
PopupButton(p, x, y, w, label, main, fn, h := POP_BTN_H) {
    g := p.g
    bg := main ? POP_MAIN_BG : POP_BTN_BG
    SetFont(g, "s9 Bold c" (main ? POP_MAIN_TEXT : POP_BTN_TEXT))
    b := g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x80 Background{}", x, y, w, h, bg), label)
    SetFont(g)
    b.OnEvent("Click", (*) => fn())
    PopupHover(p, b, bg, main ? POP_MAIN_HOVER : POP_BTN_HOVER)
    return b
}

; Text box: dark field with a thin border, the text 8 px in. Returns the Edit.
PopupField(p, x, y, w, value := "", options := "") {
    g := p.g
    g.Add("Text", Format("x{} y{} w{} h{} Background{}", x, y, w, POP_FIELD_H, POP_LINE))
    g.Add("Text", Format("x{} y{} w{} h{} Background{}", x + 1, y + 1, w - 2, POP_FIELD_H - 2, COLOR_INPUT))
    ; one line, as high as the font's line (h20 cut the bottom of the letters /
    ; dots at some screen scales, user 21/12/2026), centered in the box; s9 as
    ; the text boxes of the macro window
    SetFont(g, "s9 Norm c" POP_TEXT)
    lineH := PopupTextSize(g, "Ag").h              ; the font's line: the edit's own height
    edit := g.Add("Edit", Format("x{} y{} w{} h{} -E0x200 Background{} {}", x + 8,
                  y + Max(1, (POP_FIELD_H - lineH) // 2), w - 16, lineH, COLOR_INPUT, options), value)
    SetFont(g)
    return edit
}

; Section title in a pop-up (as SectionTitle in the tabs)
PopupSection(p, x, y, w, text) {
    SetFont(p.g, "s9 Bold c" TINT.help)
    t := p.g.Add("Text", Format("x{} y{} w{} h18 +0x80", x, y, w), text)
    SetFont(p.g)
    return t
}

; Text (wraps at w), color: POP_TEXT / POP_HELP. Returns the control.
PopupText(p, x, y, w, text, color := "", size := 9, bold := false) {
    g := p.g
    SetFont(g, "s" size (bold ? " Bold" : " Norm") " c" (color != "" ? color : POP_TEXT))
    s := PopupTextSize(g, text, w)
    t := g.Add("Text", Format("x{} y{} w{} h{} +0x80", x, y, w, s.h), text)
    SetFont(g)
    return t
}

; Bottom of a control (y + height), to place the next one under it
PopupBottom(ctrl) {
    ctrl.GetPos(, &y, , &h)
    return y + h
}

; Size of a text with the font set now (wraps at maxW): { w, h }
PopupTextSize(g, text, maxW := 0) {
    probe := g.Add("Text", "x0 y0 Hidden +0x80", text)
    probe.GetPos(, , &w, &h)
    if (maxW && w > maxW) {
        probe := g.Add("Text", "x0 y0 Hidden +0x80 w" maxW, text)
        probe.GetPos(, , &w, &h)
    }
    return { w: w, h: h }
}

; Icon of a message: a glyph of the Windows icon font, else a letter
PopupIcon(g, x, y, icon) {
    font := PopupIconFont()
    if (font != "") {
        g.SetFont("s20 Norm c" icon[2], font)
        g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 BackgroundTrans", x, y, POP_ICON_W, POP_ICON_W),
              Chr(Integer("0x" icon[1])))
    } else {
        SetFont(g, "s18 Bold c" icon[2])
        g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 BackgroundTrans", x, y, POP_ICON_W, POP_ICON_W), icon[3])
    }
    SetFont(g)
}

PopupIconFont() {
    global popIconFont
    if (popIconFont = "")
        popIconFont := FileExist(A_WinDir "\Fonts\SegoeIcons.ttf") ? "Segoe Fluent Icons"
                     : FileExist(A_WinDir "\Fonts\segmdl2.ttf") ? "Segoe MDL2 Assets" : "-"
    return popIconFont = "-" ? "" : popIconFont
}

; Dark scroll bars / list header (Windows 10 1809+; nothing before)
PopupDarkTheme(ctrl, theme := "DarkMode_Explorer") {
    try DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", theme, "Ptr", 0)
}

; ListView: dark rows and header
PopupDarkList(lv) {
    PopupDarkTheme(lv)
    try {
        if (header := SendMessage(0x101F, 0, 0, lv))            ; LVM_GETHEADER
            DllCall("uxtheme\SetWindowTheme", "Ptr", header, "Str", "DarkMode_ItemsView", "Ptr", 0)
    }
}

; Shows the pop-up (w x h, GUI units) centered on its owner, or on the screen
PopupShow(p, w, h) {
    if (VerCompare(A_OSVersion, "10.0.22000") < 0) {   ; Windows 10: no rounded border, a drawn one
        for r in [[0, 0, w, 1], [0, h - 1, w, 1], [0, 0, 1, h], [w - 1, 0, 1, h]]
            p.g.Add("Text", Format("x{} y{} w{} h{} Background{}", r[1], r[2], r[3], r[4], POP_LINE))
    }
    p.g.Show("Hide w" w " h" h)
    rect := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", p.hwnd, "Ptr", rect)
    pw := NumGet(rect, 8, "Int") - NumGet(rect, 0, "Int"), ph := NumGet(rect, 12, "Int") - NumGet(rect, 4, "Int")
    xy := PopupTarget(pw, ph, p.owner)
    DllCall("SetWindowPos", "Ptr", p.hwnd, "Ptr", 0, "Int", xy[1], "Int", xy[2], "Int", 0, "Int", 0, "UInt", 0x15)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", p.hwnd, "UInt", 33, "Int*", 2, "UInt", 4)   ; rounded corners
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", p.hwnd, "UInt", 34, "UInt*", POP_BORDER_REF, "UInt", 4)
    p.g.Show()
}

; Top left corner (screen px) of a pw x ph pop-up: centered on the owner,
; else on the screen of the mouse; kept inside that screen's work area
PopupTarget(pw, ph, owner) {
    if (owner && SafeWinGetPos(&ox, &oy, &ow, &oh, owner)) {
        cx := ox + ow // 2, cy := oy + oh // 2
    } else {
        pt := Buffer(8, 0)                        ; screen px (CoordMode of the caller untouched)
        DllCall("GetCursorPos", "Ptr", pt)
        cx := NumGet(pt, 0, "Int"), cy := NumGet(pt, 4, "Int")
    }
    left := 0, top := 0, right := A_ScreenWidth, bottom := A_ScreenHeight
    loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (cx >= l && cx < r && cy >= t && cy < b) {
            left := l, top := t, right := r, bottom := b
            break
        }
    }
    if !owner
        cx := (left + right) // 2, cy := (top + bottom) // 2
    x := Max(left, Min(cx - pw // 2, right - pw))
    y := Max(top, Min(cy - ph // 2, bottom - ph))
    return [x, y]
}

; Modal: waits for the answer, its owner can't be clicked meanwhile (as MsgBox)
PopupWait(p) {
    p.modal := true
    if p.owner {
        popModal[p.owner] := popModal.Get(p.owner, 0) + 1
        if DllCall("IsWindow", "Ptr", p.owner)
            DllCall("EnableWindow", "Ptr", p.owner, "Int", false)
    }
    try {
        while (!p.closed && DllCall("IsWindow", "Ptr", p.hwnd))
            Sleep(30)
    } finally
        PopupClose(p)
}

PopupClose(p) {
    if p.closed
        return
    p.closed := true
    if (p.modal && p.owner) {
        ; owner back before the pop-up goes: Windows gives it the focus again
        left := popModal.Get(p.owner, 1) - 1
        if (left > 0)
            popModal[p.owner] := left
        else {
            if popModal.Has(p.owner)
                popModal.Delete(p.owner)
            if DllCall("IsWindow", "Ptr", p.owner)
                DllCall("EnableWindow", "Ptr", p.owner, "Int", true)
        }
    }
    if popWindows.Has(p.hwnd)
        popWindows.Delete(p.hwnd)
    p.onEnter := 0, p.onEscape := 0, p.hover := []
    try p.g.Destroy()
}

PopupEscape(p) {
    if p.onEscape
        p.onEscape.Call()
    else
        PopupClose(p)
}

PopupDrag(p) {
    if DllCall("IsWindow", "Ptr", p.hwnd)
        try PostMessage(0xA1, 2, , , "ahk_id " p.hwnd)     ; WM_NCLBUTTONDOWN, title bar: Windows drags it
}

; ------------------------------------------------------------------------------
; Hover color of the flat buttons and of the X (mouse read only, never moved)
; ------------------------------------------------------------------------------
PopupHover(p, ctrl, normal, hover) {
    p.hover.Push({ ctrl: ctrl, hwnd: ctrl.Hwnd, normal: normal, hover: hover, on: false })
    SetTimer(PopupHoverTick, 40)
}

PopupHoverTick() {
    if !popWindows.Count {
        SetTimer(PopupHoverTick, 0)
        return
    }
    under := 0
    try MouseGetPos(, , , &under, 2)
    for hwnd, p in popWindows.Clone() {
        if !DllCall("IsWindow", "Ptr", hwnd) {
            popWindows.Delete(hwnd)
            continue
        }
        for h in p.hover {
            on := (under = h.hwnd)
            if (on = h.on)
                continue
            h.on := on
            try {
                h.ctrl.Opt("+Background" (on ? h.hover : h.normal))
                h.ctrl.Redraw()
            }
        }
    }
}

; ------------------------------------------------------------------------------
; Keys in a pop-up: Enter, Esc, Ctrl+C (not in a text box: it copies there)
; ------------------------------------------------------------------------------
PopupKeyDown(wParam, lParam, msg, hwnd) {
    if !popWindows.Count
        return
    root := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")   ; GA_ROOT
    if !popWindows.Has(root)
        return
    p := popWindows[root]
    if (wParam = 13 && p.onEnter) {
        p.onEnter.Call()
        return 0
    }
    if (wParam = 27) {
        PopupEscape(p)
        return 0
    }
    if (wParam = 0x43 && p.copy != "" && GetKeyState("Ctrl") && PopupClass(hwnd) != "Edit") {
        A_Clipboard := p.copy
        return 0
    }
}

PopupClass(hwnd) {
    buf := Buffer(128, 0)
    DllCall("GetClassName", "Ptr", hwnd, "Ptr", buf, "Int", 64)
    return StrGet(buf)
}
