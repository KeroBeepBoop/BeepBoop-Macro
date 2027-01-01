; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Look.ahk - colors, font and logo of the macro's windows
; ==============================================================================
; Used by the macro and by the Accounts window (Accounts.ahk).
; ==============================================================================

#Requires AutoHotkey v2.0

; Themes (29/12/2026, user): one per color of the logo, the windows and the logo go together.
; accent: what is chosen or on, and Start; onAccent, key: the words on it. bar: title bars.
; Red (Stop, errors), orange and green (states) mean something: the same in every theme.
global TINTS := Map(
    "Sky",      { bg: "181A20", panel: "1E2129", foot: "121419", input: "13151B", bar: "2B3350", barHover: "3F4A72",
                  field: "2A2E3A", hover: "363B4A", down: "23262F", line: "3A4052", edge: "2C3140",
                  dim: "8A93AD", off: "5B6278", help: "9AA5CE", log: "C0CAF5",
                  accent: "7AA2F7", accentHover: "9DBAFB", accentDown: "5F86DA", onAccent: "11131A", key: "33467A" },
    "Lavender", { bg: "1A1920", panel: "211F2A", foot: "141219", input: "15131B", bar: "3A3260", barHover: "524782",
                  field: "2F2B3C", hover: "3C374D", down: "272431", line: "433D58", edge: "322E41",
                  dim: "968FB0", off: "655F7A", help: "A9A2CF", log: "D3CBF7",
                  accent: "B7A6F6", accentHover: "CDC1FA", accentDown: "9685D8", onAccent: "15121F", key: "4A3E80" },
    "Peach",    { bg: "1D191C", panel: "251F23", foot: "161215", input: "181417", bar: "4E3142", barHover: "6C455B",
                  field: "352C32", hover: "443840", down: "2C2429", line: "4B3E46", edge: "3A3036",
                  dim: "AB959D", off: "75646B", help: "C4AAB2", log: "F0D9CC",
                  accent: "F6BC9A", accentHover: "FBD2B9", accentDown: "D59B7A", onAccent: "1F1412", key: "7E4B3C" },
    "Mint",     { bg: "181A1F", panel: "1E2128", foot: "121418", input: "13151A", bar: "2A4636", barHover: "3C624C", field: "2A2E37", hover: "363B46", down: "23262E", line: "3A404D", edge: "2C313B", dim: "8B94A3", off: "5C6473", help: "9DA8B8", log: "C9D6DC", accent: "8FD694", accentHover: "AEE5B1", accentDown: "72BA78", onAccent: "111A12", key: "2B5E33" })
global LIB_DIR        := A_ScriptDir (DirExist(A_ScriptDir "\Lib\Logo") ? "\Lib" : "")      ; some scripts are in Lib itself
global LOOK_INI       := LIB_DIR "\Settings\active.ini"    ; [Window] Theme
global TINT_NAME      := PickTint(), TINT := TINTS[TINT_NAME]
global COLOR_BG := "0x" TINT.bg, COLOR_BAR := "0x" TINT.bar, COLOR_INPUT := "0x" TINT.input
global FONT := "Segoe UI"

; App logo (10/12/2026): the color of the theme, the same for the logo on the left
; of the title bar and for the window / taskbar / tray icon. A click on the logo
; opens the Discord invite.
global LOGO_DIR       := LIB_DIR "\Logo"                    ; BeepBoop-Macro-<theme>.ico / .png
global LOGO_AREA      := [32, 30]                          ; clickable logo area (left of the title bar)
global LOGO_SIZE      := 16                                ; logo size, centered in it: 8 px left, 7 px above /
                                                           ; below, like the icon of a Windows title bar

; The theme chosen in the System tab, "Random" = another one at each opening
ChosenTint() {
    chosen := "Random"
    try chosen := IniRead(LOOK_INI, "Window", "Theme", "Random")
    return TINTS.Has(chosen) ? chosen : "Random"
}

; Random: kept in the environment, which the programs started from here receive: the same
; colors after a Stop (it opens the macro again), and in the windows opened by this one
PickTint() {
    if ((chosen := ChosenTint()) != "Random")
        return chosen
    if !TINTS.Has(kept := EnvGet("BEEPBOOP_THEME")) {
        names := [TINTS*]
        kept := names[Random(1, names.Length)]
        EnvSet("BEEPBOOP_THEME", kept)
    }
    return kept
}

; Another theme, for the windows built from now on
SetTint(name) {
    global TINT_NAME := name, TINT := TINTS[name]
    global COLOR_BG := "0x" TINT.bg, COLOR_BAR := "0x" TINT.bar, COLOR_INPUT := "0x" TINT.input
}

; Logo file of the theme (ext = "ico" / "png")
LogoFile(ext) {
    return LOGO_DIR "\BeepBoop-Macro-" TINT_NAME "." ext
}

; Bitmap w x h (GUI px) of the bg color with the picture file in the middle,
; size x size, smoothly scaled down (the png is 1024 px). Made at the screen
; DPI, so the Picture control does not scale it again. 0 = no file / error.
LogoBitmap(file, w, h, size, bg) {
    if !FileExist(file) || !(token := Gdip_Startup())
        return 0
    hBmp := 0
    try {
        dpi := A_ScreenDPI / 96
        bw := Round(w * dpi), bh := Round(h * dpi), s := Round(size * dpi)
        src := Gdip_CreateBitmapFromFile(file)
        bmp := Gdip_CreateBitmap(bw, bh)
        gr := Gdip_GraphicsFromImage(bmp)
        Gdip_SetInterpolationMode(gr, 7)          ; high quality bicubic
        Gdip_SetSmoothingMode(gr, 4)
        Gdip_GraphicsClear(gr, 0xFF000000 | Integer(bg))
        Gdip_DrawImage(gr, src, (bw - s) // 2, (bh - s) // 2, s, s)
        hBmp := Gdip_CreateHBITMAPFromBitmap(bmp)
        Gdip_DeleteGraphics(gr), Gdip_DisposeImage(bmp), Gdip_DisposeImage(src)
    }
    Gdip_Shutdown(token)
    return hBmp
}

SetFont(g, options := "s9 Norm cE6E8EE", fontName := "") {
    g.SetFont(options, fontName != "" ? fontName : FONT)
}

; "RRGGBB" -> the number Windows wants (0xBBGGRR)
ColorRef(hex) {
    n := Integer("0x" hex)
    return (n & 0xFF) << 16 | n & 0xFF00 | n >> 16
}
