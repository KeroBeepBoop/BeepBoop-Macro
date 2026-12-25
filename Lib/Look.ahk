; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Look.ahk - colors, font and logo of the macro's windows
; ==============================================================================
; Used by the macro and by the Accounts window (Accounts.ahk). ui.logoColor: the
; color of the logo picked for this launch.
; ==============================================================================

#Requires AutoHotkey v2.0

global COLOR_BG := "0x181A20", COLOR_BAR := "0x333333", COLOR_INPUT := "0x13151B"
global FONT := "Segoe UI"

; App logo (10/12/2026): one of the 4 pastel colors, picked at random at each
; launch, the same for the logo on the left of the title bar and for the
; window / taskbar / tray icon. A click on the logo opens the Discord invite.
global LOGO_DIR       := A_ScriptDir "\Lib\Logo"           ; BeepBoop-Macro-<color>.ico / .png
global LOGO_COLORS    := ["Lavender", "Peach", "Sky"]   ; pastels only (Mint is a bright green)
global LOGO_AREA      := [32, 30]                          ; clickable logo area (left of the title bar)
global LOGO_SIZE      := 16                                ; logo size, centered in it: 8 px left, 7 px above /
                                                           ; below, like the icon of a Windows title bar

; Logo file of this launch's color (ext = "ico" / "png")
LogoFile(ext) {
    return LOGO_DIR "\BeepBoop-Macro-" ui.logoColor "." ext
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
