; ==============================================================================
; Lib/Theme.ahk - the look of the macro window (user 29/12/2026: "un meilleur design")
; ==============================================================================
; Windows' white boxes on a dark window all asked for attention, and Start looked like any
; other button. One accent color for what is chosen or on, one filled button (Start), the
; rest quiet. Only the look: every control stays a normal Windows control, at its place.
; - Buttons, check boxes, tabs: drawn here when Windows is about to (NM_CUSTOMDRAW), asked of the
;   window they are in. Not with OnNotify: AutoHotkey skips it while the macro is busy, and Windows
;   then drew its own box, blue or white (user, 29/12/2026).
; - Drop-down boxes, key boxes, frames of the text boxes: drawn here (ThemeProc).
; - Open lists: a window of their own, drawn here too (ThemeLines).
; - Scroll bars, menus: Windows' own dark theme (Windows 10 1809+; before: as they were).
; ==============================================================================

global THEME := ThemeColors()      ; those of TINT (Look.ahk), as numbers
global themed := Map()          ; hwnd -> { ctrl, kind, behind, on }  on: function telling if it is the chosen one
global THEME_LINE_STYLE := "+0x50"       ; a ListBox whose lines are drawn by ThemeLines (LBS_OWNERDRAWFIXED, LBS_HASSTRINGS)
global THEME_LIST_STYLE := "+0x210 "     ; the same for a drop-down box (CBS_OWNERDRAWFIXED, CBS_HASSTRINGS): its open list was white (user 29/12/2026)
global themeParents := Map()    ; the windows these buttons are in
global themeGdip := 0, themeProc := 0

ThemeColors() {
    colors := { text: 0xE6E8EE, stop: 0xF7768E }
    for name, hex in TINT.OwnProps()
        colors.%name% := Integer("0x" hex)
    return colors
}

; Menus of the macro in dark (before the first one is shown)
ThemeMenus() {
    try {
        ux := DllCall("GetModuleHandle", "Str", "uxtheme", "Ptr")
        DllCall(DllCall("GetProcAddress", "Ptr", ux, "Ptr", 135, "Ptr"), "Int", 2)      ; SetPreferredAppMode(ForceDark)
        DllCall(DllCall("GetProcAddress", "Ptr", ux, "Ptr", 136, "Ptr"))                ; FlushMenuThemes
    }
}

; Every control of the window. kinds: ctrl.Hwnd -> kind of the special buttons
ThemeWindow(g) {
    global themeGdip
    if !themeGdip {
        DllCall("LoadLibrary", "Str", "gdiplus")
        si := Buffer(24, 0), NumPut("UInt", 1, si)
        DllCall("gdiplus\GdiplusStartup", "Ptr*", &token := 0, "Ptr", si, "Ptr", 0), themeGdip := token
    }
    ThemeStart()
    for , ctrl in g
        switch ctrl.Type {
            case "Button":   themed.Has(ctrl.Hwnd) || ThemeButton(ctrl, "button")
            case "CheckBox": ThemeButton(ctrl, "check")
            case "DDL", "ComboBox": ThemeList(ctrl)
            case "Edit", "ListBox": ThemeBox(ctrl)
            case "Hotkey": ThemeWatch(ctrl, "keys")
        }
}

ThemeStart() {
    global themeProc
    if !themeProc
        themeProc := CallbackCreate(ThemeMessage, "F", 6), OnExit(ThemeOff)
}

ThemeButton(ctrl, kind, on := 0) {
    if themed.Has(ctrl.Hwnd) {
        themed[ctrl.Hwnd].kind := kind, themed[ctrl.Hwnd].on := on
        return
    }
    ctrl.GetPos(, &y), parent := DllCall("GetParent", "Ptr", ctrl.Hwnd, "Ptr"), ThemeStart()
    inTab := parent != ctrl.Gui.Hwnd
    themed[ctrl.Hwnd] := { ctrl: ctrl, kind: kind, on: on, behind: inTab ? THEME.panel : y > 630 ? THEME.foot : THEME.bg }
    DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", "Explorer", "Ptr", 0)      ; AutoHotkey takes it off a colored check box
    DllCall("comctl32\SetWindowSubclass", "Ptr", parent, "Ptr", themeProc, "Ptr", 2, "Ptr", 0)      ; once for each window
    themed[ctrl.Hwnd].parent := parent, themeParents[parent] := 1
}

; A drop-down box and its lines
NewList(g, options, items) {
    ctrl := g.Add("DropDownList", THEME_LIST_STYLE options)
    FillList(ctrl, items)
    return ctrl
}

; Lines added with the list frozen: Windows measures it again at each line, 5 times slower
; (0.3 s less when the macro opens, 30/12/2026)
FillList(ctrl, items) {
    list := ListOfBox(ctrl)
    DllCall("SendMessageW", "Ptr", list, "UInt", 0xB, "Ptr", 0, "Ptr", 0)      ; WM_SETREDRAW
    ctrl.Add(items)
    DllCall("SendMessageW", "Ptr", list, "UInt", 0xB, "Ptr", 1, "Ptr", 0)
}

; The window of its open list, 0 = none
ListOfBox(ctrl) {
    info := Buffer(40 + 3 * A_PtrSize, 0), NumPut("UInt", info.Size, info)
    return DllCall("GetComboBoxInfo", "Ptr", ctrl.Hwnd, "Ptr", info) ? NumGet(info, 40 + 2 * A_PtrSize, "Ptr") : 0
}

ThemeList(ctrl) {
    DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", "DarkMode_CFD", "Ptr", 0)       ; what Windows still paints
    ThemeWatch(ctrl, "list")
    if !(list := ListOfBox(ctrl))
        return
    DllCall("uxtheme\SetWindowTheme", "Ptr", list, "Str", "DarkMode_Explorer", "Ptr", 0)
    SendMessage(0x153, -1, 17, ctrl.Hwnd), SendMessage(0x153, 0, 15, ctrl.Hwnd)             ; CB_SETITEMHEIGHT: the box, its lines, as they were
    themed[list] := { ctrl: ctrl, kind: "drop", on: 0, behind: THEME.input, seen: "" }
    DllCall("comctl32\SetWindowSubclass", "Ptr", list, "Ptr", themeProc, "Ptr", 1, "Ptr", 0)
}

ThemeBox(ctrl) {
    DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)      ; its scroll bar
    ThemeWatch(ctrl, ctrl.Type = "ListBox" ? "lines" : "box")
    if (ctrl.Type = "ListBox")
        SendMessage(0x1A0, 0, ctrl.HasOwnProp("tall") ? ctrl.tall : 15, ctrl.Hwnd)      ; LB_SETITEMHEIGHT: 15 as it was
}

; A list, its lines too: Windows' bright blue on the chosen one goes with no theme. With a box in front of each line when its control has
; "ticks" (line -> on or off, NewSorter)
ThemeLines(hwnd, dc, x := 2) {
    rc := Buffer(16), DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rc), w := NumGet(rc, 8, "Int"), h := NumGet(rc, 12, "Int")
    mem := DllCall("CreateCompatibleDC", "Ptr", dc, "Ptr"), bmp := DllCall("CreateCompatibleBitmap", "Ptr", dc, "Int", w, "Int", h, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", mem, "Ptr", bmp, "Ptr")
    ThemeFill(mem, 0, 0, w, h, THEME.input), DllCall("SetBkMode", "Ptr", mem, "Int", 1)
    oldFont := DllCall("SelectObject", "Ptr", mem, "Ptr", SendMessage(0x31, 0, 0, hwnd), "Ptr")
    count := SendMessage(0x18B, 0, 0, hwnd), top := SendMessage(0x18E, 0, 0, hwnd)              ; LB_GETCOUNT, LB_GETTOPINDEX
    tall := Max(1, SendMessage(0x1A1, 0, 0, hwnd)), chosen := SendMessage(0x188, 0, 0, hwnd)     ; LB_GETITEMHEIGHT, LB_GETCURSEL
    ticks := (t := themed.Get(hwnd, 0)) && t.ctrl.HasOwnProp("ticks") ? t.ctrl.ticks : 0
    loop Min(count - top, h // tall + 1) {
        line := top + A_Index - 1, y := (A_Index - 1) * tall
        if ((n := SendMessage(0x18A, line, 0, hwnd)) < 0 || n > 0xFFFF)                           ; LB_GETTEXTLEN
            continue
        text := Buffer(2 * n + 2, 0), SendMessage(0x189, line, text, hwnd)                         ; LB_GETTEXT
        ink := line = chosen ? THEME.onAccent : THEME.text
        if (line = chosen)
            ThemeFill(mem, 0, y, w, tall, THEME.accent)
        if ticks {
            on := ticks.Call(line + 1), side := y + (tall - 15) // 2, ink := on || line = chosen ? ink : THEME.off
            ThemeRound(mem, 5, side, 15, 15, 4, line = chosen ? THEME.onAccent : on ? THEME.accent : THEME.off)
            if on
                ThemeTick(mem, side, line = chosen ? THEME.accent : THEME.onAccent, 5)
            else
                ThemeRound(mem, 6, side + 1, 13, 13, 3, line = chosen ? THEME.accent : THEME.input)
        }
        ThemeText(mem, StrGet(text), ticks ? 27 : x, y, w, y + tall, ink, 0x824)
    }
    DllCall("BitBlt", "Ptr", dc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", mem, "Int", 0, "Int", 0, "UInt", 0xCC0020)
    DllCall("SelectObject", "Ptr", mem, "Ptr", oldFont), DllCall("SelectObject", "Ptr", mem, "Ptr", oldBmp)
    DllCall("DeleteObject", "Ptr", bmp), DllCall("DeleteDC", "Ptr", mem)
}

; The macro closes: Windows must not call ThemeMessage any more
ThemeOff(*) {
    for hwnd, t in themed
        DllCall("comctl32\RemoveWindowSubclass", "Ptr", hwnd, "Ptr", themeProc, "Ptr", 1)
    for hwnd in themeParents
        DllCall("comctl32\RemoveWindowSubclass", "Ptr", hwnd, "Ptr", themeProc, "Ptr", 2)
    themed.Clear(), themeParents.Clear()
    return 0
}

; Its messages go through ThemeMessage first
ThemeWatch(ctrl, kind) {
    inTab := DllCall("GetParent", "Ptr", ctrl.Hwnd, "Ptr") != ctrl.Gui.Hwnd
    themed[ctrl.Hwnd] := { ctrl: ctrl, kind: kind, on: 0, behind: inTab ? THEME.panel : THEME.bg }
    DllCall("comctl32\SetWindowSubclass", "Ptr", ctrl.Hwnd, "Ptr", themeProc, "Ptr", 1, "Ptr", 0)
}

; "list", "keys" and "lines": painted here. "box": Windows paints it, then its frame is drawn over the white one
ThemeMessage(hwnd, msg, wParam, lParam, id, data) {
    static again := Map(0x7, 1, 0x8, 1, 0xA, 1, 0xC, 1, 0x100, 1, 0x101, 1, 0x111, 1, 0x14D, 1, 0x14E, 1, 0x14F, 1, 0x201, 1, 0x202, 1, 0x20A, 1, 0x2A3, 1, 0x401, 1,
        0x115, 1, 0x180, 1, 0x181, 1, 0x182, 1, 0x184, 1, 0x186, 1, 0x197, 1)      ; the last ones: a list, its lines, its place
    if (id = 2) {                        ; a window with buttons: WM_NOTIFY, NM_CUSTOMDRAW of one of them
        if (msg = 0x4E && NumGet(lParam, 16, "Int") = -12 && (t := themed.Get(NumGet(lParam, "Ptr"), 0)))
            try return ThemeDraw(t.ctrl, lParam)
        if (msg = 0x82) {                ; closed (a pop-up): another window can get these numbers
            DllCall("comctl32\RemoveWindowSubclass", "Ptr", hwnd, "Ptr", themeProc, "Ptr", 2), gone := []
            for one, t in themed
                if (t.HasOwnProp("parent") && t.parent = hwnd)
                    gone.Push(one)
            for one in gone
                themed.Delete(one)
            themeParents.Has(hwnd) && themeParents.Delete(hwnd)
        }
        return DllCall("comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
    }
    t := themed.Get(hwnd, 0)
    if (!t || msg = 0x82) {              ; WM_NCDESTROY
        if t
            themed.Delete(hwnd)
        DllCall("comctl32\RemoveWindowSubclass", "Ptr", hwnd, "Ptr", themeProc, "Ptr", 1)
        return DllCall("comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
    }
    if (msg = 0xF && t.kind != "box") {  ; WM_PAINT
        ps := Buffer(72, 0), dc := DllCall("BeginPaint", "Ptr", hwnd, "Ptr", ps, "Ptr")
        try (t.kind = "lines") ? ThemeLines(hwnd, dc) : (t.kind = "drop") ? ThemeLines(hwnd, dc, 6) : ThemeField(t, hwnd, dc)
        DllCall("EndPaint", "Ptr", hwnd, "Ptr", ps)
        return 0
    }
    if (msg = 0x14 && (t.kind = "lines" || t.kind = "drop"))      ; WM_ERASEBKGND: painted whole
        return 1
    if (t.kind = "drop")
        return ThemeDrop(t, hwnd, msg, wParam, lParam)
    ; its frame: not by Windows at all, it was white for an instant (user 01/01/2027: a white flash when another
    ; page is shown). With a scroll bar (WS_VSCROLL, WS_HSCROLL) Windows still has to draw that one
    if (msg = 0x85 && t.kind != "list" && !(DllCall("GetWindowLongW", "Ptr", hwnd, "Int", -16, "Int") & 0x300000)) {
        try ThemeFrame(hwnd)
        return 0
    }
    ; a drop-down box: the line it already has is not chosen again, and Windows does not paint it by itself, in its own look, when a line
    ; is chosen or the focus changes (user 01/01/2027: a click on a line of the DPS table painted its 50 boxes that way for an instant)
    if (t.kind = "list" && msg = 0x14E && wParam = DllCall("SendMessageW", "Ptr", hwnd, "UInt", 0x147, "Ptr", 0, "Ptr", 0, "Ptr"))      ; CB_SETCURSEL, CB_GETCURSEL
        return wParam
    quiet := t.kind = "list" && (msg = 0x14E || msg = 0x7 || msg = 0x8) && DllCall("IsWindowVisible", "Ptr", hwnd)
    if quiet
        DllCall("comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0, "Ptr")      ; WM_SETREDRAW
    r := DllCall("comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
    if quiet
        DllCall("comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0, "Ptr")
    if (t.kind != "list" && (msg = 0x85 || msg = 0x7 || msg = 0x8))      ; WM_NCPAINT, focus
        try ThemeFrame(hwnd)
    if (t.kind != "box" && (again.Has(msg) || (msg = 0x200 && wParam & 1)))             ; Windows may have painted it by itself
        DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", 0)
    return r
}

; The open list of a drop-down box
ThemeDrop(t, hwnd, msg, wParam, lParam) {
    if (msg = 0x318) {                   ; WM_PRINTCLIENT: while Windows unrolls it
        try ThemeLines(hwnd, wParam, 6)
        return 0
    }
    r := DllCall("comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
    if (msg = 0x85)                      ; WM_NCPAINT: its line around
        try {
            rc := Buffer(16), DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rc)
            w := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int"), h := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
            dc := DllCall("GetWindowDC", "Ptr", hwnd, "Ptr")
            for side in [[0, 0, w, 1], [0, h - 1, w, 1], [0, 0, 1, h], [w - 1, 0, 1, h]]
                ThemeFill(dc, side[1], side[2], side[3], side[4], THEME.line)
            DllCall("ReleaseDC", "Ptr", hwnd, "Ptr", dc)
        }
    ; the line under the mouse is the chosen one, the list scrolls: no message says so
    if (msg = 0x200 || msg = 0x20A || msg = 0x115 || msg = 0x186 || msg = 0x197 || msg = 0x100 || msg = 0x113) {
        now := SendMessage(0x188, 0, 0, hwnd) "," SendMessage(0x18E, 0, 0, hwnd)        ; LB_GETCURSEL, LB_GETTOPINDEX
        if (now != t.seen)
            t.seen := now, DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", 0)
    }
    return r
}

; A closed drop-down box, or a key box
ThemeField(t, hwnd, dc) {
    c := THEME, rc := Buffer(16), DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rc), w := NumGet(rc, 8, "Int"), h := NumGet(rc, 12, "Int")
    off := !DllCall("IsWindowEnabled", "Ptr", hwnd)
    mem := DllCall("CreateCompatibleDC", "Ptr", dc, "Ptr"), bmp := DllCall("CreateCompatibleBitmap", "Ptr", dc, "Int", w, "Int", h, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", mem, "Ptr", bmp, "Ptr")
    ThemeFill(mem, 0, 0, w, h, t.behind), DllCall("SetBkMode", "Ptr", mem, "Int", 1)
    oldFont := DllCall("SelectObject", "Ptr", mem, "Ptr", SendMessage(0x31, 0, 0, hwnd), "Ptr")
    if (t.kind = "keys") {
        ThemeFill(mem, 0, 0, w, h, THEME.input)
        ThemeText(mem, ThemeKeyName(t.ctrl.Value), 4, 0, w - 4, h, c.text, 0x24)
    } else {
        pt := Buffer(8), DllCall("GetCursorPos", "Ptr", pt)
        hot := DllCall("WindowFromPoint", "Int64", NumGet(pt, 0, "Int64"), "Ptr") = hwnd || SendMessage(0x157, 0, 0, hwnd)      ; CB_GETDROPPEDSTATE
        ThemeRound(mem, 0, 0, w, h, 5, off ? c.down : hot ? c.hover : c.field)
        ThemeText(mem, t.ctrl.Text, 7, 0, w - 18, h, off ? c.off : c.text, 0x824)      ; 0x800: no "&" underlined
        ThemeArrow(mem, w - 13, h / 2 - 1.5, off ? c.off : hot ? c.text : c.dim)
    }
    DllCall("BitBlt", "Ptr", dc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", mem, "Int", 0, "Int", 0, "UInt", 0xCC0020)
    DllCall("SelectObject", "Ptr", mem, "Ptr", oldFont), DllCall("SelectObject", "Ptr", mem, "Ptr", oldBmp)
    DllCall("DeleteObject", "Ptr", bmp), DllCall("DeleteDC", "Ptr", mem)
}

; "^!a" -> "Ctrl + Alt + A"
ThemeKeyName(key) {
    if (key = "")
        return "None"
    for pair in [["^", "Ctrl + "], ["!", "Alt + "], ["+", "Shift + "]]
        if InStr(SubStr(key, 1, -1), pair[1])
            before := (IsSet(before) ? before : "") pair[2]
    key := LTrim(SubStr(key, 1, -1), "^!+") SubStr(key, -1)
    return (IsSet(before) ? before : "") (StrLen(key) = 1 ? StrUpper(key) : key)
}

; The 2 px around a text box or a list: a quiet line, in the accent color when it is being typed in
ThemeFrame(hwnd) {
    rc := Buffer(16), DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rc)
    w := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int"), h := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
    dc := DllCall("GetWindowDC", "Ptr", hwnd, "Ptr"), color := DllCall("GetFocus", "Ptr") = hwnd ? THEME.accent : THEME.line
    for i, c in [color, THEME.input] {
        k := i - 1
        ThemeFill(dc, k, k, w - 2 * k, 1, c), ThemeFill(dc, k, h - i, w - 2 * k, 1, c)
        ThemeFill(dc, k, k, 1, h - 2 * k, c), ThemeFill(dc, w - i, k, 1, h - 2 * k, c)
    }
    DllCall("ReleaseDC", "Ptr", hwnd, "Ptr", dc)
}

ThemeArrow(dc, x, y, color) {
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", dc, "Ptr*", &gr := 0), DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF000000 | color, "Float", 1.4, "Int", 2, "Ptr*", &pen := 0)
    DllCall("gdiplus\GdipDrawLine", "Ptr", gr, "Ptr", pen, "Float", x - 3.5, "Float", y, "Float", x, "Float", y + 3.5)
    DllCall("gdiplus\GdipDrawLine", "Ptr", gr, "Ptr", pen, "Float", x, "Float", y + 3.5, "Float", x + 3.5, "Float", y)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen), DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
}

; The look of what is chosen changed: these are drawn again
ThemeRedraw(kind) {
    for hwnd, t in themed
        if (t.kind = kind)
            DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", 0)
}

; NMCUSTOMDRAW: stage at 24, hdc at 32, rect at 40, state at 64 (64 bits)
ThemeDraw(ctrl, lParam) {
    stage := NumGet(lParam, 24, "UInt")
    if (stage != 1)                       ; CDDS_PREPAINT
        return 0
    if !(t := themed.Get(ctrl.Hwnd, 0))
        return 0
    dc := NumGet(lParam, 32, "Ptr"), state := NumGet(lParam, 64, "UInt")
    w := NumGet(lParam, 48, "Int"), h := NumGet(lParam, 52, "Int")
    look := { off: state & 4, hot: state & 0x40, down: state & 1 }        ; CDIS_DISABLED, CDIS_HOT, CDIS_SELECTED
    ThemeFill(dc, 0, 0, w, h, t.behind)
    DllCall("SetBkMode", "Ptr", dc, "Int", 1)
    old := DllCall("SelectObject", "Ptr", dc, "Ptr", SendMessage(0x31, 0, 0, ctrl.Hwnd), "Ptr")
    if (t.kind = "check")
        ThemeCheck(ctrl, dc, h, w, look)
    else
        ThemeFace(ctrl, t, dc, w, h, look)
    DllCall("SelectObject", "Ptr", dc, "Ptr", old)
    return 4                              ; CDRF_SKIPDEFAULT
}

ThemeFace(ctrl, t, dc, w, h, look) {
    c := THEME, chosen := t.on && t.on.Call(), ink := look.off ? c.off : c.text
    if (t.kind = "main")
        face := look.off ? c.field : look.down ? c.accentDown : look.hot ? c.accentHover : c.accent, ink := look.off ? c.off : c.onAccent
    else if (t.kind = "tab" || t.kind = "view") {
        ; "view": a button too when it is not the chosen one (user 29/12/2026: "fondu dans la masse")
        face := chosen ? (t.kind = "tab" ? c.accent : c.key) : look.down ? c.down : t.kind = "view" ? (look.hot ? c.hover : c.field) : look.hot ? c.field : -1
        ink := chosen ? (t.kind = "tab" ? c.onAccent : c.text) : look.hot ? c.text : t.kind = "view" ? c.help : c.dim
    } else
        face := look.off ? c.down : look.down ? c.down : look.hot ? c.hover : c.field
    if (t.kind = "stop" && !look.off)
        ink := c.stop
    if (t.kind = "discord")
        face := look.down ? 0x4752C4 : look.hot ? 0x6E7AF5 : 0x5865F2, ink := 0xFFFFFF
    if (t.kind = "tab")                   ; the seven of them on one dark band
        ThemeFill(dc, 0, 0, w, h, c.foot)
    if (face != -1)
        ThemeRound(dc, t.kind = "tab" ? 2 : 0, t.kind = "tab" ? 2 : 0, t.kind = "tab" ? w - 4 : w, t.kind = "tab" ? h - 4 : h, 6, face)
    text := ctrl.Text
    if RegExMatch(text, "^(.+) \[(.+)\]$", &m) {               ; "Start [F2]": the key quieter than the word
        sz := Buffer(8, 0), DllCall("GetTextExtentPoint32W", "Ptr", dc, "Str", m[1] "  ", "Int", StrLen(m[1]) + 2, "Ptr", sz), a := NumGet(sz, 0, "Int")
        DllCall("GetTextExtentPoint32W", "Ptr", dc, "Str", m[2], "Int", StrLen(m[2]), "Ptr", sz), b := NumGet(sz, 0, "Int")
        x := (w - a - b) // 2
        ThemeText(dc, m[1], x, 0, x + a, h, ink, 0x24)
        ThemeText(dc, m[2], x + a, 0, w, h, t.kind = "main" && !look.off ? c.key : c.dim, 0x24)
    } else
        ThemeText(dc, text, 2, 0, w - 2, h, ink, 0x25)
}

ThemeCheck(ctrl, dc, h, w, look) {
    c := THEME, on := SendMessage(0xF0, 0, 0, ctrl.Hwnd), s := 15, y := (h - s) // 2       ; BM_GETCHECK
    if on
        ThemeRound(dc, 0, y, s, s, 4, look.off ? c.line : look.hot ? c.accentHover : c.accent)
    else
        ThemeRound(dc, 0, y, s, s, 4, look.hot ? c.dim : c.off), ThemeRound(dc, 1, y + 1, s - 2, s - 2, 3, look.down ? c.field : THEME.input)
    if on
        ThemeTick(dc, y, look.off ? c.off : c.onAccent)
    if (ctrl.Text != "")
        ThemeText(dc, ctrl.Text, s + 6, 0, w, h, look.off ? c.off : c.text, 0x24)
}

ThemeFill(dc, x, y, w, h, color) {
    rc := Buffer(16), NumPut("Int", x, "Int", y, "Int", x + w, "Int", y + h, rc)
    brush := DllCall("CreateSolidBrush", "UInt", ThemeBgr(color), "Ptr")
    DllCall("FillRect", "Ptr", dc, "Ptr", rc, "Ptr", brush), DllCall("DeleteObject", "Ptr", brush)
}

ThemeText(dc, text, x1, y1, x2, y2, color, format) {
    rc := Buffer(16), NumPut("Int", x1, "Int", y1, "Int", x2, "Int", y2, rc)
    DllCall("SetTextColor", "Ptr", dc, "UInt", ThemeBgr(color))
    DllCall("DrawTextW", "Ptr", dc, "Str", text, "Int", -1, "Ptr", rc, "UInt", format)     ; 0x24: middle, one line; 0x25: centered too
}

ThemeBgr(c) => (c & 0xFF) << 16 | c & 0xFF00 | c >> 16

; Smooth round corners (GDI+)
ThemeRound(dc, x, y, w, h, r, color) {
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", dc, "Ptr*", &gr := 0), DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path := 0)
    for a in [[x, y, 180], [x + w - 2 * r, y, 270], [x + w - 2 * r, y + h - 2 * r, 0], [x, y + h - 2 * r, 90]]
        DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", a[1], "Float", a[2], "Float", 2 * r, "Float", 2 * r, "Float", a[3], "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF000000 | color, "Ptr*", &brush := 0)
    DllCall("gdiplus\GdipFillPath", "Ptr", gr, "Ptr", brush, "Ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush), DllCall("gdiplus\GdipDeletePath", "Ptr", path), DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
}

ThemeTick(dc, y, color, x := 0) {
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", dc, "Ptr*", &gr := 0), DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF000000 | color, "Float", 1.8, "Int", 2, "Ptr*", &pen := 0)
    DllCall("gdiplus\GdipDrawLine", "Ptr", gr, "Ptr", pen, "Float", x + 3.5, "Float", y + 7.5, "Float", x + 6.2, "Float", y + 10.3)
    DllCall("gdiplus\GdipDrawLine", "Ptr", gr, "Ptr", pen, "Float", x + 6.2, "Float", y + 10.3, "Float", x + 11.2, "Float", y + 4.6)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen), DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
}

; The tabs: buttons on a band in place of the headers of Windows, which stay under them, not drawn
ThemeTabs(g, tab, names) {
    DllCall("SetWindowRgn", "Ptr", tab.Hwnd, "Ptr", DllCall("CreateRectRgn", "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Ptr"), "Int", 0)
    for i, name in names {
        x := 818 + Round((i - 1) * 440 / names.Length), w := 818 + Round(i * 440 / names.Length) - x
        btn := g.Add("Button", Format("x{} y68 w{} h28", x, w), name)
        ThemeButton(btn, "tab", ThemeIsTab.Bind(i))
        btn.OnEvent("Click", (c, *) => ThemeOpenTab(c.Text))
    }
    tab.OnEvent("Change", (*) => ThemeRedraw("tab"))
}

ThemeIsTab(i) => ui.tab.Value = i
ThemeIsPage(name) => ui.dungeonPage = name
ThemeIsSystemView(name) => ui.systemView = name

; As a click on the header: Windows tells the tab, its Change event follows
ThemeOpenTab(name) {
    for i, one in GUI_TABS
        if (one = name && ui.tab.Value != i)
            SendMessage(0x1330, i - 1, 0, ui.tab.Hwnd)          ; TCM_SETCURFOCUS
}
