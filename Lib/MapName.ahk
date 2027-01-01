; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/MapName.ahk - the name of the map read as text (28/12/2026)
; ==============================================================================
; The pictures of MAP_INTROS (Match.ahk) fit the PC they were taken on: for other
; users Magic Hills was taken for Magic Town, or no map was found. Here only the
; colour of the name is kept, black on white, and Windows' own text reader (OCR)
; reads it; the closest known name is the map.
;   ReadMapIntro   loading screen, big blue name: when no picture fits exactly
;   MapSecondLook  the match has started, the game shows the name in green at the
;                  top: a map that was not found or not sure is looked at again,
;                  and the right spawn setup is played
; ==============================================================================

global MAP_INTRO_AREA  := [15, 58, 725, 130]     ; client: the big name of the loading screen
global MAP_TITLE_AREA  := [200, 24, 600, 43]     ; client: "Magic Hills Dungeon Room (Depth 17)"
global MAP_TITLE_WAIT  := 2500                   ; ms: it may come a moment after the vote box
global MAP_NAME_MISSES := 2                      ; wrong letters at most
global mapSure := false                          ; the picture of the map fitted exactly

; How much of a letter a pixel is, 0-255 (more is cut)
InkBlue(c)   => ((c & 255) - (c >> 16 & 255) - 40) * 2
InkGreen(c)  => ((c >> 8 & 255) - Max(c >> 16 & 255, c & 255)) * 2
InkYellow(c) => (Min(c >> 16 & 255, c >> 8 & 255) - (c & 255)) * 1.6       ; portals: the whole title

; Text of that colour in that area, times bigger. "" = none, or no text reader in this Windows
ReadInk(area, ink, times) {
    w := area[3] - area[1] + 1, h := area[4] - area[2] + 1, text := ""
    if (w < 1 || h < 1)                              ; outside the picture
        return ""
    colors := GridColors(area[1], area[2], w, h, 1, 0, 0, !lookOnPicture)
    info := Buffer(40, 0)
    NumPut("UInt", 40, "Int", w * times, "Int", -h * times, "UShort", 1, "UShort", 32, info)
    picture := DllCall("CreateDIBSection", "Ptr", 0, "Ptr", info, "UInt", 0, "Ptr*", &bits := 0, "Ptr", 0, "UInt", 0, "Ptr")
    if !picture
        return ""
    for c in colors {
        gray := 255 - Max(0, Min(255, Round(ink(c)))), color := gray | gray << 8 | gray << 16 | 0xFF000000
        at := bits + (((A_Index - 1) // w) * w * times + Mod(A_Index - 1, w)) * times * 4
        loop times {
            line := at + (A_Index - 1) * w * times * 4
            loop times
                NumPut("UInt", color, line + (A_Index - 1) * 4)
        }
    }
    try text := OCR.FromBitmap(picture).Text
    DllCall("DeleteObject", "Ptr", picture)
    return text
}

; The same for small letters: made bigger smoothly (GDI+), with a white margin. What Windows read (its Text, its Words), 0 = no
; text reader in this Windows
InkPage(area, ink, times, margin := 8) {
    static token := Gdip_Startup()                   ; kept: the captures start and stop their own
    w := area[3] - area[1] + 1, h := area[4] - area[2] + 1, page := 0
    colors := GridColors(area[1], area[2], w, h, 1, 0, 0, !lookOnPicture)
    info := Buffer(40, 0)
    NumPut("UInt", 40, "Int", w, "Int", -h, "UShort", 1, "UShort", 32, info)
    if !(small := DllCall("CreateDIBSection", "Ptr", 0, "Ptr", info, "UInt", 0, "Ptr*", &bits := 0, "Ptr", 0, "UInt", 0, "Ptr"))
        return 0
    for c in colors {
        gray := 255 - Max(0, Min(255, Round(ink(c))))
        NumPut("UInt", gray | gray << 8 | gray << 16 | 0xFF000000, bits + (A_Index - 1) * 4)
    }
    from := Gdip_CreateBitmapFromHBITMAP(small), big := Gdip_CreateBitmap(w * times + 2 * margin, h * times + 2 * margin), g := Gdip_GraphicsFromImage(big)
    Gdip_GraphicsClear(g, 0xFFFFFFFF), Gdip_SetInterpolationMode(g, 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", g, "Int", 2)
    Gdip_DrawImage(g, from, margin, margin, w * times, h * times, 0, 0, w, h)
    picture := Gdip_CreateHBITMAPFromBitmap(big)
    try page := OCR.FromBitmap(picture)
    DllCall("DeleteObject", "Ptr", picture), DllCall("DeleteObject", "Ptr", small)
    Gdip_DeleteGraphics(g), Gdip_DisposeImage(big), Gdip_DisposeImage(from)
    return page
}
ReadSmall(area, ink, times) => (page := InkPage(area, ink, times)) ? page.Text : ""

; The words written in that colour in an area: [{ text, x, y (client, its middle), left, right }]
InkWords(area, ink, times, margin := 8) {
    out := []
    if (page := InkPage(area, ink, times, margin))
        for word in page.Words {
            at := word.BoundingRect
            out.Push({ text: word.Text, x: Round(area[1] + (at.x + at.w / 2 - margin) / times), y: Round(area[2] + (at.y + at.h / 2 - margin) / times)
                , left: Round(area[1] + (at.x - margin) / times), right: Round(area[1] + (at.x + at.w - margin) / times) })
        }
    return out
}

; The known map in that text, "" = none for sure. The longest name first:
; "Haunted Academy (Summer)" also holds "Haunted Academy"
MapInText(text) {
    said := StrLower(RegExReplace(text, "[^A-Za-z]")), best := "", bestMisses := 99, second := 99, found := ""
    if (StrLen(said) < 6)
        return ""
    for intro in MAP_INTROS {
        name := StrLower(intro.key)
        if (InStr(said, name) && StrLen(name) > StrLen(found))
            found := intro.key
        misses := 99
        loop 3                                   ; a letter more or less was read
            misses := Min(misses, LettersWrong(name, SubStr(said, 1, StrLen(name) + A_Index - 2)))
        if (misses < bestMisses)
            second := bestMisses, bestMisses := misses, best := intro.key
        else
            second := Min(second, misses)
    }
    return found != "" ? found : bestMisses <= MAP_NAME_MISSES && second >= bestMisses + 2 ? best : ""
}

; Letters to change, add or take away to go from one word to the other
LettersWrong(a, b) {
    row := [], lb := StrLen(b)
    loop lb + 1
        row.Push(A_Index - 1)
    loop parse a {
        before := row[1], row[1] := A_Index, letter := A_LoopField
        loop parse b {
            now := row[A_Index + 1]
            row[A_Index + 1] := Min(now + 1, row[A_Index] + 1, before + (letter = A_LoopField ? 0 : 1)), before := now
        }
    }
    return row[lb + 1]
}

ReadMapIntro() {
    for times in [2, 1] {
        if ((key := MapInText(ReadInk(MAP_INTRO_AREA, InkBlue, times))) != "")
            return key
    }
    return ""
}

; The map named at the top of the match. text: what was read
ReadMapTitle(&text := "") {
    for look in [[InkGreen, 3], [InkGreen, 2], [InkGreen, 4], [InkYellow, 3]] {        ; a clear name may not be read at one size
        if ((key := MapInText(text := ReadInk(MAP_TITLE_AREA, look[1], look[2]))) != "")
            return key
    }
    return ""
}

; Once the match has started. Not in Heaven's Stadium (its walls are placed
; already). Returns the map to use; the setup is played again if it was another one
MapSecondLook(mapKey) {
    global lastMapKey, mapSure
    if (mapSure || InStadiumMatch())
        return mapKey
    key := text := ""
    if !WaitUntil(() => (key := ReadMapTitle(&text)) != "", MAP_TITLE_WAIT, 300) {
        if (mapKey = "Normal")
            AddToLog("Map not known. Name read at the top: " (Trim(text) = "" ? "nothing" : SubStr(Trim(text), 1, 60)))
        return mapKey
    }
    mapSure := true                              ; Replay: the same map
    if (key = mapKey || (key = "HauntedAcademy" && mapKey = "HauntedAcademySummer") || key = "HeavensStadium")
        return mapKey
    AddToLog(key " found at the top of the match (" (mapKey = "Normal" ? "no map was found before" : mapKey " before") ")")
    lastMapKey := key
    GuestMapFound(key)
    if (SetupKeyFor(key) != SetupKeyFor(mapKey) && MapSetup(SetupKeyFor(key))) {
        TPtoSpawn()
        Sleep(200)
        MapPathsLook(key)
        RunSpawnSetup(MapSortKey(SetupKeyFor(key)))
    }
    return key
}
