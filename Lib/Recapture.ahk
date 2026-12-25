; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Recapture.ahk - Recapture a FindText picture from inside the macro
; ==============================================================================
; After a Roblox / game update (anti-aliasing, font, ...) a picture may stop
; matching. System tab > Recapture: pick the picture, draw a box around the text
; in Roblox; the macro builds the FindText string with the SAME threshold as the
; old picture, writes it into Lib\imageForCS.ahk and reloads.
;   Add Variant : old + new are both accepted (safe: old Roblox / new Roblox)
;   Replace     : only the new picture is kept
; The original file is copied once to Lib\imageForCS.backup.ahk.
; ==============================================================================

#Requires AutoHotkey v2.0

global PATTERN_FILE   := A_ScriptDir "\Lib\imageForCS.ahk"
global PATTERN_BACKUP := A_ScriptDir "\Lib\imageForCS.backup.ahk"
global RECAPTURE_SHADE := 70       ; darkness of the overlay while drawing (0-255)
global RECAPTURE_PREVIEW_W     := 400       ; max width of the picture preview (px)
global RECAPTURE_PREVIEW_SCALE := 4         ; max zoom of small pictures in the preview
global RECAPTURE_PREVIEW_GAP   := 10        ; px between Roblox and the preview window
global RECAPTURE_ZONE_COLOR    := "30FF30"  ; frame drawn on each search zone
global RECAPTURE_ZONE_BORDER   := 2         ; px
global ROBUST_FINDS_FILE := A_ScriptDir "\Lib\Settings\robust_finds.txt"
global ROBUST_SAVE_EVERY := 60000           ; save the counters at most this often (ms)
global ROBUST_REFINE_MARGIN := 4            ; px around a robust find searched again (best place)
global ROBUST_REFINE_STEP   := 0.02         ; tolerance step of that search
global robustFindList := 0                     ; name -> { name, info, count, last, text } (loaded on first use)
global robustFindsSaved := 0                ; A_TickCount of the last save

; Names of the pictures of imageForCS.ahk, sorted (for the picker)
PatternNames() {
    try text := FileRead(PATTERN_FILE)
    catch
        return []
    list := ""
    for entry in PatternEntries(text)
        list .= entry.name "`n"
    return StrSplit(Sort(RTrim(list, "`n"), "U"), "`n")
}

; Every 'name := "|<...>..."' of the file that is not inside a /* */ comment
PatternEntries(text) {
    comments := [], pos := 1
    while (pos := RegExMatch(text, "s)/\*.*?\*/", &c, pos)) {
        comments.Push([c.Pos, c.Pos + c.Len])
        pos := c.Pos + c.Len
    }
    entries := [], pos := 1
    while (pos := RegExMatch(text, 'm)^(\w+)[ \t]*:=[ \t]*\R?[ \t]*"(\|<[^"]*|)"', &m, pos)) {
        inComment := false
        for range in comments {
            if (m.Pos >= range[1] && m.Pos < range[2])
                inComment := true
        }
        if !inComment
            entries.Push({ name: m[1], value: m[2], pos: m.Pos(2), len: m.Len(2) })
        pos := m.Pos + m.Len
    }
    return entries
}

; Small window to choose a picture: type to filter, double-click or Enter = choose
ShowPatternPicker() {
    names := PatternNames()
    ; dark pop-up like the macro (Lib/Popup.ahk, 21/12/2026)
    p := PopupWindow("Choose a picture", PopupOwner())
    g := p.g, w := 300, x := POP_PAD, fw := w - 2 * POP_PAD
    y := POP_BAR_H + 16
    PopupText(p, x, y + 6, 54, "Search:")
    search := PopupField(p, x + 56, y, fw - 56)
    y += POP_FIELD_H + 10
    SetFont(g, "s9 Norm c" POP_TEXT)
    list := g.Add("ListBox", Format("x{} y{} w{} r18 -E0x200 Background{}", x, y, fw, COLOR_INPUT), names)
    SetFont(g)
    PopupDarkTheme(list)
    y := PopupBottom(list) + POP_PAD

    current := ui.recaptureName ? Trim(ui.recaptureName.Value) : ""
    for i, n in names {
        if (n = current) {
            list.Choose(i)
            break
        }
    }

    Filter(*) {
        shown := []
        for n in names {
            if (search.Value = "" || InStr(n, search.Value))
                shown.Push(n)
        }
        list.Delete()
        list.Add(shown)
        if (shown.Length = 1)
            list.Choose(1)
    }
    Pick(*) {
        if (list.Text = "")
            return
        if ui.recaptureName
            ui.recaptureName.Value := list.Text
        PopupClose(p)
    }
    search.OnEvent("Change", Filter)
    list.OnEvent("DoubleClick", Pick)
    p.onEnter := Pick
    PopupTitleBar(p, w)
    PopupFooter(p, y, w)
    PopupFooterButtons(p, y, w, [["OK", true, Pick], ["Cancel", false, (*) => PopupClose(p)]])
    PopupShow(p, w, y + POP_FOOT_H)
    search.Focus()
}

; mode: "add" (keep the old picture as a variant) or "replace"
RecapturePattern(name, mode) {
    if isRunning {
        Popup("Stop the macro first (the macro reloads after saving).", "BeepBoop Macro", 0x30)
        return
    }
    if (name = "")
        return
    text := FileRead(PATTERN_FILE)
    entry := 0
    for e in PatternEntries(text) {
        if (e.name = name) {
            entry := e
            break
        }
    }
    if !entry {
        Popup("Picture '" name "' not found in imageForCS.ahk.", "BeepBoop Macro", 0x30)
        return
    }
    ; same threshold as the old picture (e.g. "*150"), automatic if it had none
    threshold := RegExMatch(entry.value, "^\|<[^>]*>(\*\*?\d+)\$", &t) ? t[1] : ""

    ; live screen, or a saved picture (for things that only show a few seconds,
    ; like the loading screen: take a Snapshot while it is visible)
    source := Popup("Where is the text?`n`nYes = on the Roblox screen now`n"
        . "No = in a saved picture (Snapshot / Debug folder)", "BeepBoop Macro - Recapture", 0x23)
    if (source = "Cancel")
        return
    frozen := 0
    if (source = "No") {
        try DirCreate(DEBUG_DIR)
        path := FileSelect(1, DEBUG_DIR, "Picture of Roblox", "Pictures (*.png)")
        if (path = "")
            return
        if !(frozen := ShowFrozenPicture(path))
            return
    }
    help := []
    try {
        help := ShowRecaptureHelp(name, entry.value)   ; what to box, and where
        if !SelectScreenBox(&x1, &y1, &x2, &y2)
            return
        for win in help                          ; not in the capture
            win.Destroy()
        help := []
        Sleep(250)                               ; overlay gone, screen redrawn
        newText := FindText().GetTextFromScreen(x1, y1, x2, y2, threshold)
        if (newText = "" || !InStr(newText, "$")) {
            Popup("Nothing could be captured in this box.", "BeepBoop Macro", 0x30)
            return
        }
        newText := StrReplace(newText, "|<>", "|<" name ">", , , 1)
        m := 10
        tol := AppConfig.FindTextTolerance
        newOk := FindText(&fx, &fy, x1 - m, y1 - m, x2 + m, y2 + m, 0, 0, newText)
        oldOk := entry.value != "" && FindText(&fx, &fy, x1 - m, y1 - m, x2 + m, y2 + m, tol, tol, entry.value)
    } finally {
        for win in help
            win.Destroy()
        if frozen
            frozen.Destroy()
    }
    adding := (mode = "add" && entry.value != "")
    value := adding ? entry.value newText : newText

    ; is the new picture inside the zone(s) where the macro looks for it?
    zones := PatternZones(name)
    outside := []
    for zone in zones {
        if !BoxInside([x1, y1, x2, y2], zone.box, FIND_MARGIN)
            outside.Push(zone)
    }
    zoneText := ""
    if (outside.Length) {
        zoneText := "`n`nThe text is OUTSIDE its search zone:"
        for zone in outside
            zoneText .= Format("`n  {} = {},{} - {},{}", zone.name, zone.box*)
        zoneText .= "`nThe zone(s) will be widened to include it."
    }

    answer := Popup(Format("Picture '{}' captured ({}x{} px, threshold {}).`n`n"
        . "New picture found in the box: {}`nOld picture found in the box: {}{}`n`n"
        . "{} it in imageForCS.ahk and reload the macro?",
        name, x2 - x1 + 1, y2 - y1 + 1, threshold = "" ? "auto" : threshold,
        newOk ? "yes" : "NO", oldOk ? "yes" : "no", zoneText,
        adding ? "Add the new picture as a variant (the old one is kept)," : "Replace the old picture,"),
        "BeepBoop Macro - Recapture", newOk ? 0x24 : 0x34)
    if (answer != "Yes")
        return

    if !FileExist(PATTERN_BACKUP)
        FileCopy(PATTERN_FILE, PATTERN_BACKUP)
    text := SubStr(text, 1, entry.pos - 1) value SubStr(text, entry.pos + entry.len)
    WriteText(PATTERN_FILE, text)
    for zone in outside
        WidenZone(zone, [x1, y1, x2, y2])
    AddToLog("Picture '" name "' " (adding ? "variant added" : "replaced") ", reloading.")
    Sleep(300)
    Reload()
}

WriteText(path, text) {
    file := FileOpen(path, "w", "UTF-8-RAW")
    file.Write(text)
    file.Close()
}

; Shows a saved picture of Roblox exactly over the Roblox picture (1:1)
ShowFrozenPicture(path) {
    if !(hwnd := RobloxHwnd()) || !RobloxPicturePos(&cx, &cy, , , hwnd) {
        Popup("Roblox window not found.", "BeepBoop Macro", 0x30)
        return 0
    }
    pic := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale")
    pic.MarginX := 0, pic.MarginY := 0
    try {
        pic.Add("Picture", "x0 y0", path)
    } catch {
        pic.Destroy()
        Popup("Cannot open this picture.", "BeepBoop Macro", 0x30)
        return 0
    }
    pic.Show("x" cx " y" cy " NA")
    Sleep(150)
    return pic
}

; While the box is drawn: the current picture next to Roblox (what to box) and
; a green frame on each zone where the macro looks for it (where to look).
; Returns the windows to destroy.
ShowRecaptureHelp(name, value) {
    wins := []
    for zone in PatternZones(name)
        wins.Push(ShowZoneFrame(zone.box))
    if (preview := ShowPatternPreview(name, value))
        wins.Push(preview)
    return wins
}

; Bits of the first variant of a gray / edge picture: { bits, w, h }, 0 if none
PictureBits(value) {
    if !RegExMatch(value, "\$(\d+)\.([\w+/]+)", &m)
        return 0
    w := Integer(m[1])
    bits := FindText().base64tobit(m[2])
    h := w ? StrLen(bits) // w : 0
    return (w < 1 || h < 1) ? 0 : { bits: bits, w: w, h: h }
}

; The first variant of a gray / edge picture as FindText sees it: black =
; pixels on the "1" side of its threshold. 0 for pictures it can't draw.
ShowPatternPreview(name, value) {
    if !(p := PictureBits(value)) || !(hwnd := RobloxHwnd())
        return 0
    w := p.w, h := p.h
    scale := Max(1, Min(RECAPTURE_PREVIEW_SCALE, RECAPTURE_PREVIEW_W // w))
    hBmp := DrawBits(p.bits, w, h, scale)

    win := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +Border")
    win.BackColor := "202020"
    win.MarginX := 8, win.MarginY := 6
    win.SetFont("s10 Bold cFFFFFF", FONT)
    win.Add("Text", "xm ym", "Box this text: '" name "'")
    win.Add("Picture", Format("xm y+6 w{} h{}", w * scale, h * scale), "HBITMAP:*" hBmp)
    win.SetFont("s9 Norm cA0FFA0", FONT)
    win.Add("Text", "xm y+6", "Black = how the macro sees it.  Green frame on Roblox = where it looks.")
    DllCall("DeleteObject", "Ptr", hBmp)

    if !RobloxPicturePos(&cx, &cy, &cw, , hwnd) {   ; Roblox closed: shown at the top left
        win.Show("x0 y0 AutoSize NA")
        return win
    }
    win.Show(Format("x{} y{} AutoSize NA", cx + cw + RECAPTURE_PREVIEW_GAP, cy))
    return win
}

; HBITMAP of a 0/1 string (w per row), each pixel drawn scale x scale
DrawBits(bits, w, h, scale) {
    pToken := Gdip_Startup()
    pBmp := Gdip_CreateBitmap(w * scale, h * scale)
    G := Gdip_GraphicsFromImage(pBmp)
    white := Gdip_BrushCreateSolid(0xFFFFFFFF)
    black := Gdip_BrushCreateSolid(0xFF000000)
    Gdip_FillRectangle(G, white, 0, 0, w * scale, h * scale)
    loop h {
        row := A_Index - 1
        loop w {
            if (SubStr(bits, row * w + A_Index, 1) = "1")
                Gdip_FillRectangle(G, black, (A_Index - 1) * scale, row * scale, scale, scale)
        }
    }
    hBmp := Gdip_CreateHBITMAPFromBitmap(pBmp)
    Gdip_DeleteBrush(white), Gdip_DeleteBrush(black)
    Gdip_DeleteGraphics(G), Gdip_DisposeImage(pBmp)
    Gdip_Shutdown(pToken)
    return hBmp
}

; Click-through hollow frame around a search zone (macro screen coords, + FIND_MARGIN),
; drawn where Roblox really is
ShowZoneFrame(box) {
    m := FIND_MARGIN, t := RECAPTURE_ZONE_BORDER
    w := box[3] - box[1] + 2 * m, h := box[4] - box[2] + 2 * m
    fx := box[1] - m, fy := box[2] - m
    MacroToRealScreen(&fx, &fy)
    frame := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20")
    frame.BackColor := RECAPTURE_ZONE_COLOR
    frame.Show(Format("x{} y{} w{} h{} NA", fx, fy, w, h))
    SafeWinSetTransparent(220, frame)        ; layered: clicks go through
    ; outer ring then inner ring: the inside is a hole
    SafeWinSetRegion(Format("0-0 {1}-0 {1}-{2} 0-{2} 0-0 {3}-{3} {3}-{4} {5}-{4} {5}-{3} {3}-{3}",
                        w, h, t, h - t, w - t), frame)
    return frame
}

; System tab "Snapshot": saves the Roblox picture now (for Recapture > saved picture)
TakeSnapshot() {
    path := SaveDebugCapture("Snapshot", , true)   ; asked for: even with DEBUG_CAPTURES off
    if (path = "")
        AddToLog("Snapshot failed (Roblox window not found?).")
    else
        AddToLog("Snapshot saved: " path)
}

; Zones a picture is searched in: every "Seen(Name, R_ZONE" of the Lib files,
; with the [x1, y1, x2, y2] of "global R_ZONE := [...]".
PatternZones(name) {
    sources := []
    loop files A_ScriptDir "\Lib\*.ahk" {
        if !RegExMatch(A_LoopFileName, "i)^(FindText|Gdip_All|imageForCS|imageForCS\.backup)\.ahk$")
            sources.Push({ path: A_LoopFileFullPath, text: FileRead(A_LoopFileFullPath) })
    }
    zoneNames := Map()
    for src in sources {
        pos := 1
        ; Seen / SeenAny / SeenExact / SeenAnyExact(Name, R_ZONE  or  pattern: Name, region: R_ZONE (map intros)
        while (pos := RegExMatch(src.text, "(?:\bSeen(?:Any)?(?:Exact)?\(\s*|\bpattern:\s*)" name
                                 . "\s*,\s*(?:region:\s*)?(R_\w+)", &m, pos)) {
            zoneNames[m[1]] := true
            pos += m.Len
        }
    }
    zones := []
    for zoneName in zoneNames {
        for src in sources {
            if RegExMatch(src.text, "m)^global\s+" zoneName "\s*:=\s*\[\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*\]", &z) {
                zones.Push({ name: zoneName, path: src.path, box: [Integer(z[1]), Integer(z[2]), Integer(z[3]), Integer(z[4])] })
                break
            }
        }
    }
    return zones
}

BoxInside(box, zone, margin) {
    return box[1] >= zone[1] - margin && box[2] >= zone[2] - margin
        && box[3] <= zone[3] + margin && box[4] <= zone[4] + margin
}

; Grows a zone constant in its source file so that it contains box (+ 6 px)
WidenZone(zone, box) {
    pad := 6
    z := zone.box
    newBox := [Min(z[1], box[1] - pad), Min(z[2], box[2] - pad), Max(z[3], box[3] + pad), Max(z[4], box[4] + pad)]
    text := FileRead(zone.path)
    text := RegExReplace(text, "m)^(global\s+" zone.name "\s*:=\s*)\[[^\]]*\]",
                         "${1}[" newBox[1] ", " newBox[2] ", " newBox[3] ", " newBox[4] "]", , 1)
    WriteText(zone.path, text)
    AddToLog(Format("Zone {} widened to {},{} - {},{}.", zone.name, newBox*))
}

; Darkens the Roblox picture and lets the player draw a box with the mouse.
; Returns false on Esc / too small box. Coordinates are macro screen
; coordinates (as if Roblox were at SCREEN_TO_CLIENT_X/Y, like the zones).
SelectScreenBox(&x1, &y1, &x2, &y2) {
    if !(hwnd := RobloxHwnd()) || !RobloxPicturePos(&cx, &cy, &cw, &ch, hwnd) || !SafeWinActivate(hwnd)
        return false

    shade := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale")
    shade.BackColor := "000000"
    shade.SetFont("s12 Bold cFFFFFF", FONT)
    shade.Add("Text", "x12 y12 w" (cw - 24) " BackgroundTrans",
              "Hold left click and draw a box tightly around the text.   Esc = cancel")
    shade.Show("x" cx " y" cy " w" cw " h" ch)
    SafeWinSetTransparent(RECAPTURE_SHADE, shade)
    box := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20")   ; click-through
    box.BackColor := "FF3030"

    CoordMode("Mouse", "Screen")
    ok := false
    try {
        loop {
            if GetKeyState("Escape", "P")
                return false
            if GetKeyState("LButton", "P")
                break
            Sleep(10)
        }
        MouseGetPos(&sx, &sy)
        shown := false
        while GetKeyState("LButton", "P") {
            MouseGetPos(&mx, &my)
            box.Show(Format("x{} y{} w{} h{} NA", Min(sx, mx), Min(sy, my),
                            Max(Abs(mx - sx), 1), Max(Abs(my - sy), 1)))
            if !shown {
                SafeWinSetTransparent(90, box)
                shown := true
            }
            Sleep(15)
        }
        MouseGetPos(&ex, &ey)
        x1 := Min(sx, ex), y1 := Min(sy, ey), x2 := Max(sx, ex), y2 := Max(sy, ey)
        RealToMacroScreen(&x1, &y1), RealToMacroScreen(&x2, &y2)   ; as the zones / FindText count them
        ok := (x2 - x1 >= 3 && y2 - y1 >= 3)
    } finally {
        shade.Destroy()
        box.Destroy()
        CoordMode("Mouse", "Client")
    }
    return ok
}

; ==============================================================================
; Robust Finds: pictures found only with Robust detection (moved gray threshold
; or more tolerance). Option "Remember robust finds" (System tab): the macro
; keeps each one, with the text as it was on screen, taken again with the
; picture's own threshold. Later (macro stopped), System tab > Robust Finds:
; add it as a variant or replace the old picture -> found as it is next time.
; Kept in Lib\Settings\robust_finds.txt (one line per picture, tab separated).
; ==============================================================================

RobustFinds() {
    global robustFindList
    if IsObject(robustFindList)
        return robustFindList
    robustFindList := Map()
    try {
        loop parse FileRead(ROBUST_FINDS_FILE), "`n", "`r" {
            f := StrSplit(A_LoopField, "`t")
            if (f.Length >= 5 && f[1] != "")
                robustFindList[f[1]] := { name: f[1], info: f[2], count: IsInteger(f[3]) ? Integer(f[3]) : 0,
                                       last: f[4], text: f[5] }
        }
    }
    OnExit((*) => (SaveRobustFinds(), 0))   ; counters changed since the last save
    return robustFindList
}

SaveRobustFinds() {
    global robustFindsSaved := A_TickCount
    out := ""
    for _name, f in RobustFinds()
        out .= f.name "`t" f.info "`t" f.count "`t" f.last "`t" f.text "`n"
    try {
        DirCreate(SETTINGS_DIR)
        WriteText(ROBUST_FINDS_FILE, out)
    }
}

; Called by Seen() when a picture matched only with Robust detection (ok = the
; FindText result, the screen capture of that search is still in memory).
RecordRobustFind(pattern, variant, ok) {
    if !AppConfig.RememberRobust
        return
    name := PatternName(pattern)
    if (name = "?")                       ; not a picture of imageForCS.ahk
        return
    finds := RobustFinds()
    if !finds.Has(name)
        finds[name] := { name: name, info: "", count: 0, last: "", text: "" }
    f := finds[name]
    f.count++
    f.last := FormatTime(, "yyyy-MM-dd HH:mm")
    isNew := (f.text = "" || f.info != variant.info)
    if isNew {
        f.info := variant.info
        if ((captured := CaptureFoundPicture(name, pattern, variant, ok)) != "")
            f.text := captured
    }
    if (isNew || A_TickCount - robustFindsSaved > ROBUST_SAVE_EVERY)
        SaveRobustFinds()
}

; The box FindText found, taken again from the same screen capture with the
; threshold of the picture's variant of that width (the threshold it had
; before Robust detection moved it). "" for color pictures (Recapture by hand).
CaptureFoundPicture(name, pattern, variant, ok) {
    ; FindText result: an object {1: x, 2: y, 3: w, 4: h, x, y, id} (not an array)
    bx := ok[1].1, by := ok[1].2, bw := ok[1].3, bh := ok[1].4
    RefineFoundBox(variant, &bx, &by, bw, bh)
    threshold := "", pos := 1
    while (pos := RegExMatch(pattern, "\|<[^>]*>(\*\*?\d+)\$(\d+)\.", &m, pos)) {
        if (threshold = "" || Integer(m[2]) = bw)
            threshold := m[1]
        if (Integer(m[2]) = bw)
            break
        pos += m.Len
    }
    if (threshold = "")
        return ""
    text := FindText().GetTextFromScreen(bx, by, bx + bw - 1, by + bh - 1, threshold, 0)
    if (text = "" || !InStr(text, "$"))
        return ""
    return StrReplace(text, "|<>", "|<" name ">", , , 1)
}

; With much tolerance FindText stops at the first box that is good enough,
; which can be a few px off the text (tested: 2 px too high at 0.25, cutting
; the new picture). Search again around it with less tolerance first: the
; first tolerance that matches gives the best place.
RefineFoundBox(variant, &bx, &by, bw, bh) {
    m := ROBUST_REFINE_MARGIN
    t := 0
    while (t <= variant.tol + 0.001) {
        if (ok := FindText(&fx, &fy, bx - m, by - m, bx + bw - 1 + m, by + bh - 1 + m, t, t, variant.text, 0, 0)) {
            bx := ok[1].1, by := ok[1].2
            return
        }
        t += ROBUST_REFINE_STEP
    }
}

; System tab "Robust Finds": list, preview old / new picture, apply
ShowRobustFinds() {
    ; dark pop-up like the macro (Lib/Popup.ahk, 21/12/2026)
    p := PopupWindow("Robust Finds", PopupOwner())
    g := p.g, w := 600, x := POP_PAD, fw := w - 2 * POP_PAD
    y := POP_BAR_H + 16
    y := PopupBottom(PopupText(p, x, y, fw,
        "Pictures found only with Robust detection (moved gray threshold / more tolerance). Check the "
        . "new picture (taken on screen when it was found), then add it as a variant (safe) or replace the old one.",
        POP_HELP)) + 12
    ; column titles drawn here (21/12/2026, user: the Windows list header stayed
    ; dark text on gray, unreadable); the list itself has no header (-Hdr)
    cols := [["Picture", 115], ["Found with", 130], ["Times", 50], ["Last seen", 90], ["New picture", 0]]
    cx := x
    SetFont(g, "s9 Bold cA9B1D6")
    for i, c in cols {
        cw := c[2] ? c[2] : x + fw - cx                  ; the last one: the rest
        g.Add("Text", Format("x{} y{} w{} h24 +0x200 +0x80 Background{}", cx, y, cw - (i < cols.Length ? 1 : 0), POP_BTN_BG), "  " c[1])
        cx += cw
    }
    y += 25
    SetFont(g, "s9 Norm c" POP_TEXT)
    lv := g.Add("ListView", Format("x{} y{} w{} r9 -Hdr -E0x200 Background{}", x, y, fw, COLOR_INPUT),
                ["Picture", "Found with", "Times", "Last seen", "New picture"])
    SetFont(g)
    PopupDarkList(lv)
    y := PopupBottom(lv) + 12
    previewW := (fw - 10) // 2, previewH := 90
    PopupText(p, x, y, previewW, "Old picture (black = what the macro looks for):")
    PopupText(p, x + previewW + 10, y, previewW, "New picture:")
    y += 22
    oldPic := g.Add("Picture", Format("x{} y{} w{} h{} Border", x, y, previewW, previewH))
    newPic := g.Add("Picture", Format("x{} y{} w{} h{} Border", x + previewW + 10, y, previewW, previewH))
    y += previewH + POP_PAD

    values := Map()
    try {
        for entry in PatternEntries(FileRead(PATTERN_FILE))
            values[entry.name] := entry.value
    }

    Fill() {
        lv.Delete()
        for name, f in RobustFinds()
            lv.Add(, name, f.info, f.count, f.last, f.text = "" ? "none (Recapture by hand)" : "ready")
        rest := fw
        for i, c in cols {
            if (i < cols.Length) {
                lv.ModifyCol(i, c[2])
                rest -= c[2]
            }
        }
        lv.ModifyCol(cols.Length, rest - 4)          ; as the titles above
        ShowRow(lv.GetCount() ? 1 : 0)
        if lv.GetCount()
            lv.Modify(1, "Select Focus")
    }
    ShowRow(row) {
        name := row ? lv.GetText(row, 1) : ""
        f := (name != "" && RobustFinds().Has(name)) ? RobustFinds()[name] : 0
        SetBitsPicture(oldPic, f && values.Has(name) ? values[name] : "", previewW, previewH)
        SetBitsPicture(newPic, f ? f.text : "", previewW, previewH)
    }
    Selected() {
        names := [], row := 0
        while (row := lv.GetNext(row))
            names.Push(lv.GetText(row, 1))
        return names
    }
    Apply(mode, *) {
        if ApplyRobustFinds(Selected(), mode)
            PopupClose(p)             ; (the macro reloads)
    }
    Forget(*) {
        names := Selected()
        if !names.Length
            return
        for name in names
            RobustFinds().Delete(name)
        SaveRobustFinds()
        Fill()
    }
    lv.OnEvent("ItemFocus", (ctrl, row) => ShowRow(row))

    PopupTitleBar(p, w)
    PopupFooter(p, y, w)
    PopupFooterButtons(p, y, w, [["Add as Variant", true, Apply.Bind("add")], ["Replace", false, Apply.Bind("replace")],
                                 ["Forget", false, Forget], ["Close", false, (*) => PopupClose(p)]])
    Fill()
    PopupShow(p, w, y + POP_FOOT_H)
}

; Draws the first variant of a picture in a Picture control (fits in maxW x maxH)
SetBitsPicture(ctrl, value, maxW, maxH) {
    if !(p := PictureBits(value)) {
        try ctrl.Value := ""
        return
    }
    scale := Max(1, Min(RECAPTURE_PREVIEW_SCALE, maxW // p.w, maxH // p.h))
    fit := Min(1, maxW / (p.w * scale), maxH / (p.h * scale))   ; big pictures: shrink
    hBmp := DrawBits(p.bits, p.w, p.h, scale)
    try ctrl.Value := Format("*w{} *h{} HBITMAP:*{}", Round(p.w * scale * fit), Round(p.h * scale * fit), hBmp)
    DllCall("DeleteObject", "Ptr", hBmp)
}

; Writes the new pictures of these Robust Finds into imageForCS.ahk (mode "add":
; as a variant, "replace": instead of the old picture), then reloads.
ApplyRobustFinds(names, mode) {
    if isRunning {
        Popup("Stop the macro first (the macro reloads after saving).", "BeepBoop Macro", 0x30)
        return false
    }
    finds := RobustFinds()
    ready := Map()
    for name in names {
        if (finds.Has(name) && finds[name].text != "")
            ready[name] := finds[name].text
    }
    if !ready.Count {
        Popup("Select one or more lines with a new picture ('ready').", "BeepBoop Macro", 0x30)
        return false
    }
    list := ""
    for name in ready
        list .= "`n  " name
    question := (mode = "add")
        ? "Add the new picture as a variant (the old one is kept) for:"
        : "REPLACE the old picture (it is removed) by the new one for:"
    if (Popup(question list "`n`nWrite it into imageForCS.ahk and reload the macro?",
               "BeepBoop Macro - Robust Finds", 0x24) != "Yes")
        return false

    text := FileRead(PATTERN_FILE)
    entries := PatternEntries(text)
    changed := 0
    loop entries.Length {                 ; from the end: positions before stay valid
        e := entries[entries.Length - A_Index + 1]
        if !ready.Has(e.name)
            continue
        newText := ready[e.name]
        if (mode = "add") {
            if InStr(e.value, newText)
                continue
            value := e.value newText
        } else {
            value := newText
        }
        text := SubStr(text, 1, e.pos - 1) value SubStr(text, e.pos + e.len)
        changed++
    }
    for name in ready
        finds.Delete(name)
    SaveRobustFinds()
    if !changed {
        Popup("Nothing to change (already in imageForCS.ahk).", "BeepBoop Macro", 0x40)
        return true
    }
    if !FileExist(PATTERN_BACKUP)
        FileCopy(PATTERN_FILE, PATTERN_BACKUP)
    WriteText(PATTERN_FILE, text)
    AddToLog(changed " picture(s) " (mode = "add" ? "got a new variant" : "replaced") " from Robust Finds, reloading.")
    Sleep(300)
    Reload()
    return true
}
