; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Core.ahk - Constants & low-level helpers shared by every module
; ==============================================================================
; Coordinates convention (same as v1.7):
;   - FindText regions / results are SCREEN coordinates.
;   - Clicks (BetterClick) and PixelSearch are CLIENT coordinates
;     (default CoordMode in AHK v2).
;   - Regions are written for the Roblox PICTURE (client area) at screen
;     (35, 46), 800x600, so screen -> client = (-35, -46). AlignRoblox() places the client area,
;     not the window, so a new Roblox title bar / border size changes nothing.
;   - Roblox can be elsewhere (macro window dragged by its title bar, Roblox
;     moved by a reconnect): every FindText capture is then taken at the real
;     Roblox position (GetBitsFromScreen2 below), so zones, results, OCR and
;     GetColor keep these coordinates. PixelSearch / PixelGetColor (Safe*) and
;     BetterClick use the real Roblox picture position too.
; ==============================================================================

#Requires AutoHotkey v2.0

; ---------- Roblox window ----------
global ROBLOX_WINDOW    := "ahk_exe RobloxPlayerBeta.exe"
global ROBLOX_PLACE_ID  := 8304191830
global WIN_X := 27, WIN_Y := 15, WIN_W := 800, WIN_H := 600
global SCREEN_TO_CLIENT_X := 35         ; where the Roblox picture starts on screen
global SCREEN_TO_CLIENT_Y := 46
global CLIENT_W := 800, CLIENT_H := 600  ; size of the Roblox picture (1 px less changes the UI scale)
global robloxHome := [SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y]   ; where Align puts the Roblox picture (moved by dragging the macro window, saved in active.ini)
global robloxSeenAt := { hwnd: 0, tick: 0, x: SCREEN_TO_CLIENT_X, y: SCREEN_TO_CLIENT_Y }   ; real Roblox picture position (cache)
global ROBLOX_ORIGIN_CACHE_MS := 200     ; how long the real position is reused before asking Windows again
global FOLLOW_ROBLOX := true             ; false: FindText captures exactly the zones (tests)
global FIND_MARGIN := 4                  ; px added around every search zone (small UI shifts)
; Robust detection (System tab): when a picture is not found as it is, retry
; with the gray threshold moved (anti-aliasing / brightness change the edges of
; the text) then with a bit more tolerance (small zones only: no false positives).
global ROBUST_THRESHOLD_STEPS := [-10, 10, -20, 20, -30, 30]
global ROBUST_EXTRA_TOL       := [0.05, 0.10, 0.15]   ; each one also with the threshold -10 / +10
global ROBUST_MAX_TOL         := 0.25
global ROBUST_MAX_AREA        := 400 * 300   ; px, bigger zones only get the threshold retries
global seenBest := Map()                     ; picture -> variant that matched last time
global seenNames := 0                        ; picture string -> name (for the log)
global DEBUG_DIR := A_ScriptDir "\Debug"  ; pictures saved when a detection check fails
; Automatic pictures in the Debug folder (dungeon paths / shop / shrine /
; chests, Heaven's Stadium, cards, end screens, Holiday Calendar, failed
; checks). Off (user 17/12/2026: "enlève tous les screens de debug, garde le
; toggle"): true = back on. The System tab's Snapshot always works.
global DEBUG_CAPTURES := false

; ---------- FindText regions (screen coords) [x1, y1, x2, y2] ----------
global R_FULL              := [0, 0, 850, 650]
global R_LOADING           := [85, 85, 115, 105]
global R_LOADING_TO        := [144, 98, 183, 110]    ; bottom of "to..." of the same text (client 112-145, 56-60)
global R_WAITING_ROOM      := [10, 70, 350, 205]
global R_VOTE_START        := [326, 60, 547, 173]
global R_AREAS             := [746, 476, 862, 569]
global R_AA_SETTINGS       := [44, 600, 82, 668]
global R_AA_SETTINGS_NL    := [40, 600, 80, 640]
global R_LOBBY_BUTTON      := [135, 100, 735, 220]   ; "lobby" of "Return to lobby" anywhere in the end-of-match button row (client 100-700, 54-174)
global R_NEXT_BUTTON       := [330, 430, 380, 450]
global R_XP_PROGRESS       := [595, 166, 765, 216]   ; "XP Progress" of the end screen (client 560-730, 120-170)
global R_DEATH_TEXT        := [368, 90, 497, 130]
global R_OPEN_DUNGEON      := [500, 140, 600, 180]
global R_CLOSE_PROFILE     := [740, 160, 760, 185]
global R_DAMAGE_TAB        := [660, 110, 690, 130]
global R_CHAT_BOX          := [100, 70, 140, 90]
global R_CHAT_OPEN         := [146, 50, 196, 103]
global R_SETTINGS_LIST     := [263, 217, 601, 487]
global PT_SETTINGS_LIST    := [400, 287]   ; middle of the settings list (mouse here to scroll it)
global SETTINGS_BUTTON_X   := 523          ; x (client) of the toggles / buttons of the settings rows
global SETTINGS_ROW_HEIGHT := 50           ; px between two settings rows
global SETTINGS_SCROLL_WAIT := 600         ; ms for the list to stop moving after a scroll
global SETTINGS_FIND_TRIES := 3
global R_AUTO_OPEN_UPGRADE := [500, 400, 580, 420]
global R_MAP_NAME          := [50, 40, 500, 200]
global R_CANNOT_PLACE      := [296, 495, 574, 529]   ; red "Cannot place unit here!" (client 266-534, 454-478), old FindText picture (Recapture only)
global R_CANNOT_PLACE_LEFT  := [262, 448, 282, 484]  ; CLIENT: start of "Cannot place unit here!" (red from x 267; "Not enough money!" only from x 290)
global R_CANNOT_PLACE_RIGHT := [520, 448, 538, 484]  ; CLIENT: end of it (red up to x 532; "Not enough money!" only up to x 509)
global R_WAVE_COUNTER      := [155, 86, 365, 141]   ; "Wave NN" counter at the top left (client 120-330, 40-95; "Wave 50" found centred at 198, 66)
global WAVE_CHECK_EVERY    := 2000                  ; ms between two looks at the wave number (ShouldLeaveNow)
global MATCH_CHECK_EVERY   := 2000                  ; ms between two end of match / disconnect checks while placing (Spiral Lotus)
global R_SELECT_MODE       := [320, 261, 450, 311]   ; "Select" of the Misty "Select Mode" popup (client 285-415, 215-265)
global R_HOLIDAY_TITLE     := [428, 178, 623, 218]   ; "CALENDAR" of the Holiday Calendar title (client 393-588, 132-172)
global R_HOLIDAY_CLAIM     := [399, 530, 471, 558]   ; text of its Claim button (client 364-436, 484-512)
global R_MAP_INTRO         := [50, 110, 530, 175]   ; big blue map name of the "Travelling to..." screen (530: Otherwordly Plane is 459 px wide, ends at x 514)

; ---------- Click points (client coords) [x, y] ----------
global PT_CLOSE_UPGRADE  := [275, 225]   ; close the unit upgrade panel
global PT_NEXT           := [284, 400]   ; "next" / skip button during a match
global PT_NEXT_END       := [320, 395]   ; middle of "Next" of the VICTORY / DEFEAT screen (XP Progress seen)
global PT_PARK_MOUSE     := [620, 590]   ; move the mouse out of the way
global PT_PARK_MOUSE_2   := [60, 450]
global PT_REWARDS_NEXT   := [607, 555]   ; the "x6" icon right of the units: passes the rewards after Next (user 18/12/2026, fixed click)
global PT_BACK_TO_LOBBY  := [376, 117]   ; fallback only (dungeon): since "Find Match" was added, this is the Replay button
global PT_CLOSE_MENU     := [670, 145]   ; close dungeon menu
global PT_SETTINGS       := [27, 574]
global PT_EXIT_SETTINGS  := [580, 150]
global PT_SKIP_DIALOGUE  := [400, 400]

; ---------- Pixel colors ----------
global COLOR_RED_TEXT     := 0xFF494C   ; red text: "not enough money", invalid placement, locked stage
global COLOR_UPGRADE_MENU := 0x1AE7FF   ; cyan upgrade menu (left side)

; ==============================================================================
; Logging
; ==============================================================================
AddToLog(text) {
    NoteLogLine(text)                   ; Remote.ahk: stuck alert, !status
    AddToLogQuiet(text)
}

; A line that is no sign of life of the run (the "stuck" alert itself, Discord's
; answers, a command read on Discord): the count of the stuck alert goes on
; (CheckStuck, Remote.ahk)
AddToLogQuiet(text) {
    AppendLog(text)
    LogToFile(text)                     ; LogFile.ahk: Logs\, one file a day
}

; ==============================================================================
; Mouse / keyboard
; ==============================================================================

; credits to yuh: Roblox needs a tiny mouse move before a click registers.
; x, y: client coordinates of the Roblox picture, wherever Roblox is (also
; while the macro window is the active one). speed: of the move to x, y
; ("" = AHK default, the mouse slides; 0 = jump, see ClickUnit).
; afterMs: pause after the click (0 for unit clicks: the caller waits for the
; unit panel itself).
BetterClick(x, y, button := "Left", speed := "", afterMs := 100) {
    if (speed = "")                      ; MouseMove / MouseClick refuse "": the default speed
        speed := A_DefaultMouseSpeed
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModeMouse
    CoordMode("Mouse", "Screen")
    try MouseMove(ox + x, oy + y, speed)
    finally CoordMode("Mouse", mode)
    Sleep(10)
    MouseMove(1, 0, speed, "R")
    PictureWait(50)                      ; FpsLimit.ahk
    MouseClick(button, -1, 0, , speed, , "R")
    if afterMs
        Sleep(afterMs)
}

; Click a [x, y] point constant
ClickPoint(pt, button := "Left") {
    BetterClick(pt[1], pt[2], button)
}

; Click a position returned by FindText (screen coords -> client coords)
ClickFound(x, y) {
    BetterClick(x - SCREEN_TO_CLIENT_X, y - SCREEN_TO_CLIENT_Y)
}

; Click, then wait
ClickWait(x, y, waitMs) {
    BetterClick(x, y)
    Sleep(waitMs)
}

; Roblox reads where a key is on the keyboard, not its letter (14/12/2026:
; on the macro's account, A and Q sent by the macro did nothing in game while
; S worked, and the user's own A moves him: a French AZERTY layout swaps A/Q
; and W/Z). Letters are sent with both the US key code and the US scan code:
; the key a QWERTY keyboard has there, whatever the layout. Typed text (chat,
; search boxes) keeps Send() of the characters.
global US_KEY_SC := Map("q", 0x10, "w", 0x11, "e", 0x12, "r", 0x13, "t", 0x14, "y", 0x15, "u", 0x16,
    "i", 0x17, "o", 0x18, "p", 0x19, "a", 0x1E, "s", 0x1F, "d", 0x20, "f", 0x21, "g", 0x22, "h", 0x23,
    "j", 0x24, "k", 0x25, "l", 0x26, "z", 0x2C, "x", 0x2D, "c", 0x2E, "v", 0x2F, "b", 0x30, "n", 0x31, "m", 0x32)

; "a" -> "vk41sc01E"; other keys (shift, space, 7...) unchanged
GameKey(key) {
    k := StrLower(key)
    return US_KEY_SC.Has(k) ? Format("vk{:X}sc{:03X}", Ord(StrUpper(k)), US_KEY_SC[k]) : key
}

; One key step to the game: "a", "a down", "lshift up"
global defenseKeyAt := 0       ; A_TickCount of the last Defense card selected (its red answers: CheckInfinitePlacement)
SendGameKey(step) {
    global defenseKeyAt
    parts := StrSplit(Trim(step), " ", , 2)
    if RegExMatch(parts[1], "^(?:[7890]|vkBDsc00C)$")       ; a card of the Stadium's Defenses
        defenseKeyAt := A_TickCount
    SendInput("{" GameKey(parts[1]) (parts.Length > 1 ? " " parts[2] : "") "}")
}

; US letter at a scan code (key recorder: what Roblox will read), "" if none
UsKeyAt(sc) {
    for k, code in US_KEY_SC {
        if (code = sc)
            return k
    }
    return ""
}

HoldKey(key, duration) {
    SendGameKey(key " up")
    Sleep(100)
    SendGameKey(key " down")
    Sleep(duration)
    SendGameKey(key " up")
    KeyWait(key)
}

; Plays a key script: strings are sent as {key down}/{key up}, numbers are sleeps.
;   e.g. ["shift down", 100, "d down", 1000, "d up", "shift up"]
PlayKeys(steps) {
    for step in steps {
        if IsNumber(step)
            Sleep(step)
        else
            SendGameKey(step)
    }
}

ReleaseKeys(keys*) {
    for key in keys
        SendGameKey(key " up")
}

ScrollDown(times := 1, delay := 150) {
    Loop times {
        SendInput("{WheelDown 1}")
        Sleep(delay)
    }
}

; ==============================================================================
; Detection (FindText wrappers)
; ==============================================================================

; Returns the FindText result (array or 0). region is [x1, y1, x2, y2] (screen).
; strict: never use Robust detection (tiny pictures that look alike, e.g. the
; level digits: with a moved threshold / more tolerance a 6 can match a 9).
; place: the same tries, in this part of the region only (SeenInPlace).
Seen(pattern, region := "", &x := 0, &y := 0, strict := false, place := "") {
    if (pattern = "")
        return 0
    r := IsObject(region) ? region : R_FULL
    m := FIND_MARGIN
    x1 := r[1] - m, y1 := r[2] - m, x2 := r[3] + m, y2 := r[4] + m
    tol := AppConfig.FindTextTolerance
    robust := AppConfig.RobustDetection && !strict
    smallZone := (x2 - x1) * (y2 - y1) <= ROBUST_MAX_AREA
    if IsObject(place)
        x1 := place[1], y1 := place[2], x2 := place[3], y2 := place[4]
    shot := lookOnPicture ? 0 : 1                    ; 0: the picture OnePicture() took

    ; what matched last time first (the screen is captured once, then reused)
    if (robust && seenBest.Has(pattern)) {
        best := seenBest[pattern]
        if (ok := FindText(&x, &y, x1, y1, x2, y2, best.tol, best.tol, best.text, shot)) {
            RecordRobustFind(pattern, best, ok)
            return ok
        }
        if (ok := FindText(&x, &y, x1, y1, x2, y2, tol, tol, pattern, 0))
            return ok
    } else if (ok := FindText(&x, &y, x1, y1, x2, y2, tol, tol, pattern, shot)) {
        return ok
    }
    if !robust
        return 0

    ; Most looks find nothing, and their 15 tries were most of the work of the macro
    ; (26/12/2026). First what sees all that they can see: nothing there = none of them.
    variants := RobustVariants(pattern, tol, smallZone), there := 0
    for wide in variants.widest {
        if (there := FindText(&wideX, &wideY, x1, y1, x2, y2, wide.tol, wide.tol, wide.text, 0, 0))
            break
    }
    if !there
        return 0
    for variant in variants {
        ; FindAll = 0: stop at the first match (high tolerances can match in many places)
        if (ok := FindText(&x, &y, x1, y1, x2, y2, variant.tol, variant.tol, variant.text, 0, 0)) {
            if (!seenBest.Has(pattern) || seenBest[pattern].text != variant.text)
                AddToLog("Detection: '" PatternName(pattern) "' found with " variant.info
                    . " (System tab > Image Tools > Robust Finds to fix it for good).")
            seenBest[pattern] := variant
            RecordRobustFind(pattern, variant, ok)
            return ok
        }
    }
    return 0
}

; Seen() for a text looked for all the time that is always at the same place (1203
; captures, 26/12/2026): only there, and in its whole region every WHOLE_REGION_EVERY ms,
; in case the game moves it one day. Found elsewhere: in the whole region from then on.
; place: [x1, y1, x2, y2] (screen), with some room around the text.
global WHOLE_REGION_EVERY := 30000
SeenInPlace(pattern, region, place, &x := 0, &y := 0) {
    static next := Map()             ; pattern -> A_TickCount of the next look in the whole region, 0 = always
    at := next.Get(pattern, 1)
    if (at > A_TickCount)
        return Seen(pattern, region, &x, &y, , place)
    ok := Seen(pattern, region, &x, &y)
    if at
        next[pattern] := ok && !(x > place[1] && x < place[3] && y > place[2] && y < place[4]) ? 0 : A_TickCount + WHOLE_REGION_EVERY
    return ok
}

; Retry list for a picture: threshold moved, then a bit more tolerance.
; Its .widest: what sees all that the list can see, in as few searches as possible
RobustVariants(pattern, tol, withTolerance) {
    static cache := Map()
    key := pattern "|" tol "|" withTolerance
    if cache.Has(key)
        return cache[key]
    variants := []
    for step in ROBUST_THRESHOLD_STEPS {
        if ((text := ShiftThreshold(pattern, step)) != "")
            variants.Push({ text: text, tol: tol, info: "gray threshold " (step > 0 ? "+" : "") step })
    }
    if withTolerance {
        for extra in ROBUST_EXTRA_TOL {
            t := Min(tol + extra, ROBUST_MAX_TOL)
            if (t <= tol)
                continue
            variants.Push({ text: pattern, tol: t, info: Format("tolerance {:.2f}", t) })
            for step in [-10, 10] {
                if ((text := ShiftThreshold(pattern, step)) != "")
                    variants.Push({ text: text, tol: t, info: Format("tolerance {:.2f} + gray threshold {:+d}", t, step) })
            }
        }
    }
    variants.widest := WidestTries(variants)
    cache[key] := variants
    return variants
}

; Each text of the list once, with its widest tolerance (it sees at least what a smaller
; one sees); the texts of the same tolerance together, in one search
WidestTries(variants) {
    most := Map(), list := []
    for v in variants
        most[v.text] := Max(most.Get(v.text, 0), v.tol)
    for text, tol in most {
        for one in list {
            if (one.tol = tol) {
                one.text .= "|" text
                continue 2
            }
        }
        list.Push({ text: text, tol: tol })
    }
    return list
}

; Same picture with every "*N" gray threshold moved by step ("" if none can move).
; "**N" (edge mode) and color pictures are left as they are.
ShiftThreshold(pattern, step) {
    out := "", pos := 1, changed := false
    while (found := RegExMatch(pattern, "(\|<[^>]*>\*)(\d+)(\$)", &m, pos)) {
        n := Integer(m[2]) + step
        if (n < 1 || n > 254)
            return ""
        out .= SubStr(pattern, pos, found - pos) m[1] n m[3]
        pos := found + m.Len
        changed := true
    }
    return changed ? out SubStr(pattern, pos) : ""
}

; Points of a color picture that must be on screen for it to be found with that
; tolerance: { color: "RRGGBB-DRDGDB", points }. points: 0 = another kind of picture
ColorNeeded(text, tol) {
    pic := FindText().PicInfo(Trim(text, "|"))
    if (!RegExMatch(text, "^\|?<[^>]*>(\w{6}-\w{6})\$[^|]*$", &m) || !IsObject(pic) || pic[7] != 1)
        return { color: "", points: 0 }
    StrReplace(StrGet(pic[1], pic[2] * pic[3], "CP0"), "1", , , &points)
    return { color: m[1], points: points - Floor(points * tol) }
}

; How many points of that color there are in a zone of the last capture (screen
; coordinates), "most" at most. Counted by FindText's own search, in one go
CountColor(color, x1, y1, x2, y2, most) {
    ft := FindText(), x := x1, y := y1, w := x2 - x1 + 1, h := y2 - y1 + 1
    bits := ft.GetBitsFromScreen(&x, &y, &w, &h, 0, &zx, &zy)
    if (w < 1 || h < 1 || !bits.Scan0)
        return 0
    work := Buffer(w * (h + 3)), ones := Buffer(4), zeros := Buffer(4), found := Buffer(most * 4)
    how := { bits: bits, ss: work.Ptr, s1: ones.Ptr, s0: zeros.Ptr, err1: 0.01, err0: 0.01, allpos_max: most, zoomW: 1, zoomH: 1 }
    return ft.PicFind(how, ft.PicInfo("<>" color "$1.k"), 1, x - zx, y - zy, w, h, found.Ptr)       ; 1.k: one point
}

; Name of a picture in imageForCS.ahk (for the log), "?" if unknown
PatternName(pattern) {
    global seenNames
    if !IsObject(seenNames) {
        seenNames := Map()
        try {
            for entry in PatternEntries(FileRead(PATTERN_FILE, "UTF-8"))
                seenNames[entry.value] := entry.name
        }
    }
    return seenNames.Has(pattern) ? seenNames[pattern] : "?"
}

; Same as Seen() but with a list of pattern variants
SeenAny(patterns, region := "", &x := 0, &y := 0, strict := false) {
    for pattern in patterns {
        if (ok := Seen(pattern, region, &x, &y, strict))
            return ok
    }
    return 0
}

; Exact search only (no Robust detection), for scans over many candidate
; pictures where most are NOT on screen (map intros, dungeon rooms / debuffs,
; quest list...). Robust detection tries up to 15 variants on every miss:
; on those scans it made the macro very slow (and could see wrong pictures).
SeenExact(pattern, region := "", &x := 0, &y := 0) {
    return Seen(pattern, region, &x, &y, true)
}

SeenAnyExact(patterns, region := "", &x := 0, &y := 0) {
    return SeenAny(patterns, region, &x, &y, true)
}

; Region helper: [x1, y1, x2, y2] around a found point
Around(x, y, left, top, right, bottom) {
    return [x - left, y - top, x + right, y + bottom]
}

; Everything look() looks for with Seen... / PixelSeen is looked for on one picture of
; Roblox: a picture of the screen costs far more than a search in it (26/12/2026, the
; paths of the dungeon: some 40 searches for each room). look() must not wait or click.
global lookOnPicture := false
OnePicture(look) {
    global lookOnPicture
    before := Critical("On")                         ; nothing else may take a capture meanwhile
    try {
        FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
        lookOnPicture := true
        return look()
    } finally {
        lookOnPicture := false
        Critical(before)
    }
}

; The color of a point (client) on that picture, -1 = outside
PictureColor(x, y) {
    bits := FindText().GetBitsFromScreen(, , , , 0, &zx, &zy, &zw, &zh)
    x += SCREEN_TO_CLIENT_X - zx, y += SCREEN_TO_CLIENT_Y - zy
    return bits.Scan0 && x >= 0 && y >= 0 && x < zw && y < zh ? NumGet(bits.Scan0 + y * bits.Stride + x * 4, "UInt") & 0xFFFFFF : -1
}

; PixelSeen (exact color) on that picture
PictureHasColor(color, x1, y1, x2, y2) {
    bits := FindText().GetBitsFromScreen(, , , , 0, &zx, &zy, &zw, &zh)
    if !bits.Scan0
        return false
    x1 := Max(x1 + SCREEN_TO_CLIENT_X - zx, 0), x2 := Min(x2 + SCREEN_TO_CLIENT_X - zx, zw - 1)
    y1 := Max(y1 + SCREEN_TO_CLIENT_Y - zy, 0), y2 := Min(y2 + SCREEN_TO_CLIENT_Y - zy, zh - 1)
    loop Max(y2 - y1 + 1, 0) {
        at := bits.Scan0 + (y1 + A_Index - 1) * bits.Stride + (x1 - 1) * 4
        loop Max(x2 - x1 + 1, 0)
            if (NumGet(at + A_Index * 4, "UInt") & 0xFFFFFF = color)
                return true
    }
    return false
}

PixelSeen(color, x1, y1, x2, y2, variation := 0) {
    if (lookOnPicture && !variation)
        return PictureHasColor(color, x1, y1, x2, y2)
    return SafePixelSearch(&px, &py, x1, y1, x2, y2, color, variation)
}

; PixelSearch that never throws. Windows sometimes refuses the screen DC for a
; moment (UAC prompt, lock screen, display change, Ctrl+Alt+Del...) and the
; built-in PixelSearch then throws "(6) The handle is invalid": count it as
; "not found", the calling loop simply tries again later.
; PixelGetColor that never throws (same reason as SafePixelSearch): -1 if refused
; Both take client coordinates of the Roblox picture and read the screen where
; Roblox really is (not in the active window: it can be the macro window).
SafePixelGetColor(x, y) {
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModePixel
    CoordMode("Pixel", "Screen")
    try {
        return Integer(PixelGetColor(ox + x, oy + y))
    } catch as e {
        AddToLog("PixelGetColor failed (" e.Message "), counted as unknown")
        return -1
    } finally {
        CoordMode("Pixel", mode)
    }
}

SafePixelSearch(&px, &py, x1, y1, x2, y2, color, variation := 0) {
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModePixel
    CoordMode("Pixel", "Screen")
    try {
        if !PixelSearch(&px, &py, ox + x1, oy + y1, ox + x2, oy + y2, color, variation)
            return false
        px -= ox, py -= oy                       ; back to client coordinates
        return true
    } catch as e {
        AddToLog("PixelSearch failed (" e.Message "), counted as not found")
        px := py := ""
        return false
    } finally {
        CoordMode("Pixel", mode)
    }
}

; Can the screen be read? Not while the session is locked, nor (another account,
; Accounts window) once its remote desktop window is closed: Windows then refuses
; every capture ("(6) The handle is invalid"), nothing is seen on it.
ScreenReadable() {
    try PixelSearch(&px, &py, 0, 0, 1, 1, 0x123456)
    catch
        return false
    return true
}

; Nothing can be seen but the game may be fine: waits until the screen can be
; read again (22/12/2026 23:56: "Disconnected!" after 15 s of that, Roblox closed
; in the middle of a match). True when it had to wait.
global SCREEN_ALERT_AFTER := 60000     ; ms: one message on Discord
global SCREEN_LOG_EVERY   := 300000    ; ms: a line in the log (none for long = "stuck", Remote.ahk)
WaitForScreen() {
    if ScreenReadable()
        return false
    AddToLog("The screen can't be read (session locked, or its window closed): waiting for it, Roblox is left open")
    start := A_TickCount, told := false, logged := start
    loop {
        Sleep(1000)
        if ScreenReadable()
            break
        if (!told && A_TickCount - start >= SCREEN_ALERT_AFTER) {
            told := true
            SendAlert("The macro can't see the screen: this Windows session is locked, or its window was closed. It goes on by itself once it is open again.")
        }
        if (A_TickCount - logged >= SCREEN_LOG_EVERY)
            logged := A_TickCount, AddToLog("Still waiting for the screen (" (A_TickCount - start) // 60000 " min)")
    }
    AddToLog("The screen can be read again, after " (A_TickCount - start) // 1000 " s")
    Sleep(2000)
    return true
}

; Colors (0xRRGGBB) of a grid of points, row after row: cols x rows points, step px
; apart, the first one at x1, y1 (client). One picture of the zone, read straight
; from its memory: much faster than GetColor() point by point. dx, dy, shot: tests
; only (picture loaded with FindText().ShowPic, no capture).
GridColors(x1, y1, cols, rows, step := 1, dx := 0, dy := 0, shot := true) {
    ft := FindText(), x1 += SCREEN_TO_CLIENT_X + dx, y1 += SCREEN_TO_CLIENT_Y + dy
    colors := [], colors.Capacity := cols * rows
    Critical("On")      ; nothing else may take a capture between these lines
    if shot
        ft.ScreenShot(x1, y1, x1 + (cols - 1) * step, y1 + (rows - 1) * step)
    bits := ft.GetBitsFromScreen(, , , , 0, &zx, &zy, &zw, &zh)
    x1 -= zx, y1 -= zy
    ok := bits.Scan0 && x1 >= 0 && y1 >= 0 && x1 + (cols - 1) * step < zw && y1 + (rows - 1) * step < zh
    loop rows {
        at := ok ? bits.Scan0 + (y1 + (A_Index - 1) * step) * bits.Stride + (x1 - step) * 4 : 0
        loop cols
            colors.Push(ok ? NumGet(at + A_Index * step * 4, "UInt") & 0xFFFFFF : 0xFFFFFF)
    }
    Critical("Off")
    return colors
}

IsLoadingScreen() {
    return Seen(LoadingScreen4, R_LOADING_TO) || Seen(LoadingScreen3, R_LOADING)
}

global VOTE_START_PLACE := [380, 80, 442, 116]      ; where "Vote start" always is (its middle at 411, 98)
IsVoteStartVisible() {
    return SeenInPlace(VoteStart, R_VOTE_START, VOTE_START_PLACE)
}

; Main lobby or Heaven's Stadium lobby (its own place, 13/12/2026: "Elevator"
; where "Areas" is, see Lib/Stadium.ahk)
IsInLobby() {
    return IsInMainLobby() || IsInStadiumLobby()
}

IsInMainLobby() {
    return Seen(AreasText, R_AREAS)
}

IsPlayerLoaded() {
    return Seen(AASettings, R_AA_SETTINGS) || Seen(AASettingsNotLoaded, R_AA_SETTINGS_NL)
}

; Red "not enough money" text under the cursor area.
; "Cannot place unit here!" is the same red at the same place: it is NOT a
; money problem. Before, it was taken for one: the spot went back to the
; "retry when we have money" list and the macro clicked it forever.
NotEnoughMoneyVisible() {
    return RedTextVisible() && !CannotPlaceVisible()
}

; Red text in the middle bottom: "not enough money" or "Cannot place unit here!"
RedTextVisible() {
    return PixelSeen(COLOR_RED_TEXT, 400, 400, 410, 470) || RedTextInVeil(400, 400, 410, 470, 12)     ; (during a time stop: TimeStop.ahk)
}

; Red "Cannot place unit here!" (spot taken, on the path, out of the map...).
; PixelSearch since 12/12/2026: the FindText picture stopped matching after a
; Roblox update (new font) and every bad spot was taken for "not enough
; money" (tried again forever). The red did not change. The texts are centered,
; the red goes (client x): "Not enough money!" 290-509, "Cannot place unit
; here!" 267-532, "Cannot place more than 3 of this unit!" 183-615 (limit,
; also CheckInfinitePlacement). Red in both zones = not a money problem.
; Zones narrowed the same day: at 262-290 / 508-538 the money text reached
; them and "not enough money" was no longer seen. Nothing else in 580 Debug
; captures has that red there.
CannotPlaceVisible() {
    l := R_CANNOT_PLACE_LEFT, r := R_CANNOT_PLACE_RIGHT
    return (PixelSeen(COLOR_RED_TEXT, l[1], l[2], l[3], l[4]) && PixelSeen(COLOR_RED_TEXT, r[1], r[2], r[3], r[4]))
        || (RedTextInVeil(l[1], l[2], l[3], l[4], 40) && RedTextInVeil(r[1], r[2], r[3], r[4], 40))
}

; Waits until fn() is true. Returns true if it happened before the timeout.
WaitUntil(fn, timeoutMs, intervalMs := 100) {
    start := A_TickCount
    loop {
        if fn()
            return true
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep(intervalMs)
    }
}

WaitForLoadingScreen(timeoutMs := 10000) {
    return WaitUntil(IsLoadingScreen, timeoutMs)
}

; ==============================================================================
; Misc
; ==============================================================================
AlreadyInArray(arr, value) {
    for v in arr {
        if (v == value)
            return true
    }
    return false
}

MoreThanOneHourSince(tick) {
    return (A_TickCount - tick) / 1000 / 3600 >= 1
}

; ==============================================================================
; Roblox window
; ==============================================================================
; The real Roblox window: visible, biggest one of RobloxPlayerBeta.exe
; (Roblox can open hidden helper windows that WinExist() would pick first).
RobloxHwnd() {
    for criteria in [ROBLOX_WINDOW, "Roblox ahk_class WINDOWSCLIENT"] {
        best := 0, bestArea := 0
        for hwnd in WinGetList(criteria) {
            if !(SafeWinGetStyle(hwnd) & 0x10000000)   ; WS_VISIBLE (0 when gone)
                continue
            if !SafeWinGetPos(, , &w, &h, hwnd)
                continue
            if (w * h > bestArea)
                best := hwnd, bestArea := w * h
        }
        if best
            return best
    }
    return 0
}

; A window of the Roblox process, also while the game window is not shown yet
; or not the one RobloxHwnd() picks (relaunch after a disconnect)
IsRobloxWindow(hwnd) {
    if !WinThere(hwnd)
        return false
    try return (WinGetProcessName(hwnd) = "RobloxPlayerBeta.exe" || WinGetClass(hwnd) = "WINDOWSCLIENT")
    return false
}

; In a match, closing its window only opens Roblox's "Leave" menu: it has to be
; closed a second time (the user, 26/12/2026). True: no window left
CloseRobloxWindow() {
    loop 3 {
        if !RobloxHwnd()
            return true
        SafeWinClose(RobloxWin())
        if WaitUntil(() => !RobloxHwnd(), 2000, 100)
            return true
    }
    return false
}

; Opens the game. Always through here: Roblox may have put itself in full screen
LaunchRoblox() {
    try {                                ; option "30 FPS" (FpsLimit.ahk), first: it may wait for the end of the old Roblox
        if (KeepFpsLimit(FPS_CLOSE_WAIT) = "open")
            AddToLog("The Roblox closed before is still there: its FPS change the next time.")
    } catch as err
        AddToLog("Roblox's FPS not checked: " err.Message)
    try {
        if (changed := FixRobloxSettings(EnvGet("LOCALAPPDATA") "\Roblox"))
            AddToLog("Roblox was set to full screen: back in a window, lowest graphics (" changed " settings).")
    } catch as err
        AddToLog("Roblox settings not checked: " err.Message)
    try FinishRobloxUpdate()             ; an update that got stuck (RobloxSetup.ahk): else the old version opens and updates again
    catch as err
        AddToLog("Roblox's update not checked: " err.Message)
    Run("roblox://placeID=" ROBLOX_PLACE_ID)
}

; Full screen in the settings file of Roblox (22/12/2026: on by itself, with the
; graphics at the maximum, between two launches): a window again, and the
; graphics the guide asks for (1 bar; 1 and 3 are what Roblox writes for it).
; Not in full screen: nothing is touched. Returns how many settings it changed.
FixRobloxSettings(dir) {
    changed := 0
    loop files dir "\GlobalBasicSettings_*.xml" {
        if !(A_LoopFileName ~= "i)^GlobalBasicSettings_\d+\.xml$")       ; not the one of Studio
            continue
        text := FileRead(A_LoopFilePath, "UTF-8-RAW")
        if !InStr(text, '<bool name="Fullscreen">true</bool>')
            continue
        for name, value in Map("Fullscreen", "false", "SavedQualityLevel", "1", "GraphicsQualityLevel", "3")
            text := RegExReplace(text, '(name="' name '">)[^<]*(<)', "${1}" value "${2}", &n), changed += n
        out := FileOpen(A_LoopFilePath, "w", "UTF-8-RAW")
        out.Write(text), out.Close()
    }
    return changed
}

; WinTitle of the Roblox window, for WinActivate / WinClose / ...
RobloxWin() {
    return (hwnd := RobloxHwnd()) ? "ahk_id " hwnd : ROBLOX_WINDOW
}

; Where the picture of the GAME is: the inside of the Roblox window. On its home
; page, Roblox draws its own title bar in there (800x631), and takes the Windows
; one back when a game starts, without moving the window (seen in Roblox's own
; log, 22/12/2026). There: the place the game will have.
RobloxPicturePos(&x := 0, &y := 0, &w := 0, &h := 0, hwnd := 0) {
    if !SafeWinGetClientPos(&x, &y, &w, &h, hwnd)
        return false
    if (SafeWinGetPos(&wx, &wy, , , hwnd) && x - wx >= 3 && y - wy < 3) {   ; borders on the sides, none above
        top := wy + WindowsTitleBarH(hwnd)
        h -= top - y, y := top
    }
    return true
}

; Height of the Windows title bar + border above the inside of a window (31 px at 100 %)
WindowsTitleBarH(hwnd) {
    r := Buffer(16, 0)
    try {
        if DllCall("AdjustWindowRectExForDpi", "Ptr", r, "UInt", 0xCF0000, "Int", 0, "UInt", 0
                 , "UInt", DllCall("GetDpiForWindow", "Ptr", hwnd, "UInt"))
            return -NumGet(r, 4, "Int")
    }
    return SCREEN_TO_CLIENT_Y - WIN_Y
}

; Moves / resizes Roblox so its PICTURE is exactly at robloxHome (by default
; SCREEN_TO_CLIENT_X/Y, moved by dragging the macro window), CLIENT_W x
; CLIENT_H, whatever the size of its title bar and borders.
; False if it could not (size refused, or the Roblox window closed / crashed
; meanwhile: WinMove / WinGetPos then throw "Target window not found").
PlaceRobloxClient(hwnd) {
    lost := "Roblox window lost while placing it"
    hx := robloxHome[1], hy := robloxHome[2]
    ResetRobloxOrigin()
    if !SafeWinMove(WIN_X + hx - SCREEN_TO_CLIENT_X, WIN_Y + hy - SCREEN_TO_CLIENT_Y, WIN_W, WIN_H, hwnd) {     ; first guess: v1.7 window
        AddToLog(lost)
        return false
    }
    loop 4 {
        Sleep(80)
        ResetRobloxOrigin()
        if !SafeWinGetPos(&wx, &wy, &ww, &wh, hwnd) || !RobloxPicturePos(&cx, &cy, &cw, &ch, hwnd) {
            AddToLog(lost)
            return false
        }
        dx := hx - cx, dy := hy - cy
        dw := CLIENT_W - cw, dh := CLIENT_H - ch
        if !(dx || dy || dw || dh)
            return true
        if !SafeWinMove(wx + dx, wy + dy, ww + dw, wh + dh, hwnd) {
            AddToLog(lost)
            return false
        }
    }
    ResetRobloxOrigin()
    AddToLog(RobloxGeometryText(hwnd))
    return false
}

; ------------------------------------------------------------------------------
; Real Roblox position (12/12/2026). The zones stay written for the picture at
; SCREEN_TO_CLIENT_X/Y ("macro screen" coordinates); FindText captures are
; shifted by the difference, pixels and clicks use the real position.
; ------------------------------------------------------------------------------
; Real screen position of the Roblox picture (cached ROBLOX_ORIGIN_CACHE_MS).
; Roblox not found / minimized: the last position known (robloxHome at first).
RobloxOrigin(&x, &y) {
    o := robloxSeenAt
    if (A_TickCount - o.tick >= ROBLOX_ORIGIN_CACHE_MS) {
        o.tick := A_TickCount
        hwnd := o.hwnd
        if !(hwnd && WinThere(hwnd) && (SafeWinGetStyle(hwnd) & 0x10000000))
            hwnd := o.hwnd := RobloxHwnd()
        if (hwnd && SafeWinGetMinMax(hwnd) != -1 && RobloxPicturePos(&cx, &cy, &cw, &ch, hwnd) && cw > 0 && ch > 0)
            o.x := cx, o.y := cy
    }
    x := o.x, y := o.y
}

; Forget the cached position (Roblox just moved, or a new Roblox window)
ResetRobloxOrigin() {
    robloxSeenAt.tick := 0
    robloxSeenAt.hwnd := 0
}

; How far the real Roblox picture is from where the zones expect it
RobloxOffset(&dx, &dy) {
    dx := dy := 0
    if !FOLLOW_ROBLOX
        return
    RobloxOrigin(&x, &y)
    dx := x - SCREEN_TO_CLIENT_X, dy := y - SCREEN_TO_CLIENT_Y
}

; Macro screen point (FindText coordinates) <-> real screen point
MacroToRealScreen(&x, &y) {
    RobloxOffset(&dx, &dy)
    x += dx, y += dy
}

RealToMacroScreen(&x, &y) {
    RobloxOffset(&dx, &dy)
    x -= dx, y -= dy
}

; Hook of Lib/FindText.ahk (GetBitsFromScreen calls it when it exists): copies
; the screen into FindText's buffer from the real Roblox position, so every
; FindText search, OCR (GetTextFromScreen / Ocr) and GetColor works in macro
; screen coordinates. x, y: place in the buffer (screen - bits.zx / bits.zy).
; False = Roblox where the zones expect it: FindText captures normally.
GetBitsFromScreen2(bits, x, y, w, h) {
    RobloxOffset(&dx, &dy)
    if (!(dx || dy) || bits.BindWindow)
        return false
    mDC := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    oBM := DllCall("SelectObject", "Ptr", mDC, "Ptr", bits.hBM, "Ptr")
    desk := DllCall("GetDesktopWindow", "Ptr")
    hDC := DllCall("GetWindowDC", "Ptr", desk, "Ptr")
    DllCall("BitBlt", "Ptr", mDC, "Int", x, "Int", y, "Int", w, "Int", h
        , "Ptr", hDC, "Int", bits.zx + x + dx, "Int", bits.zy + y + dy, "UInt", 0xCC0020)
    DllCall("ReleaseDC", "Ptr", desk, "Ptr", hDC)
    DllCall("SelectObject", "Ptr", mDC, "Ptr", oBM)
    DllCall("DeleteDC", "Ptr", mDC)
    return true
}

; robloxHome from active.ini (back to the default if that place is no longer
; on the screens: monitor removed / resolution changed)
LoadRobloxHome() {
    global robloxHome
    try {
        x := Integer(IniRead(ACTIVE_INI, "Meta", "RobloxX", SCREEN_TO_CLIENT_X))
        y := Integer(IniRead(ACTIVE_INI, "Meta", "RobloxY", SCREEN_TO_CLIENT_Y))
    } catch {
        x := SCREEN_TO_CLIENT_X, y := SCREEN_TO_CLIENT_Y
    }
    if !RobloxPictureOnScreen(x, y)
        x := SCREEN_TO_CLIENT_X, y := SCREEN_TO_CLIENT_Y
    ; title bars on the screen: a place saved while Roblox was on its home page was 31 px too high (until 22/12/2026)
    y := Max(y, SysGet(77) + SCREEN_TO_CLIENT_Y - WIN_Y)
    ; saved on a screen of another size (22/12/2026: 1920x1080, then 1440x810 in
    ; the window of BeepBoop): the macro window was cut on the right and under the taskbar
    if (IniRead(ACTIVE_INI, "Meta", "Screen", "") != A_ScreenWidth "x" A_ScreenHeight) {
        loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
            if (x + CLIENT_W // 2 >= l && x + CLIENT_W // 2 < r && y + CLIENT_H // 2 >= t && y + CLIENT_H // 2 < b)
                KeepMacroWhole(&x, &y, l, t, r, b)
        }
    }
    robloxHome := [x, y]
    robloxSeenAt.x := x, robloxSeenAt.y := y
}

; Moves the Roblox picture x, y so the whole macro window around it (Gui.ahk) is
; in this area. Larger than the area: nothing changes.
KeepMacroWhole(&x, &y, l, t, r, b) {
    if (r - l >= GUI_W)
        x := Max(l + GUI_HOLE[1], Min(x, r - GUI_W + GUI_HOLE[1]))
    if (b - t >= GUI_H)
        y := Max(t + GUI_HOLE[2], Min(y, b - GUI_H + GUI_HOLE[2]))
}

SaveRobloxHome(x, y) {
    global robloxHome
    robloxHome := [x, y]
    try {
        IniWrite(x, ACTIVE_INI, "Meta", "RobloxX")
        IniWrite(y, ACTIVE_INI, "Meta", "RobloxY")
        IniWrite(A_ScreenWidth "x" A_ScreenHeight, ACTIVE_INI, "Meta", "Screen")
    }
}

; The whole Roblox picture at x, y is on the screens (virtual screen)
RobloxPictureOnScreen(x, y) {
    return x >= SysGet(76) && y >= SysGet(77)
        && x + CLIENT_W <= SysGet(76) + SysGet(78) && y + CLIENT_H <= SysGet(77) + SysGet(79)
}

; "Roblox picture: x,y wxh (expected ...)" + what to do when it is wrong
RobloxGeometryText(hwnd) {
    if !RobloxPicturePos(&cx, &cy, &cw, &ch, hwnd)
        return "Roblox window not found"
    text := Format("Roblox picture: {},{} {}x{} (expected {},{} {}x{})",
                   cx, cy, cw, ch, robloxHome[1], robloxHome[2], CLIENT_W, CLIENT_H)
    if (cx = robloxHome[1] && cy = robloxHome[2] && cw = CLIENT_W && ch = CLIENT_H)
        return text " OK"
    if (cw >= A_ScreenWidth || ch >= A_ScreenHeight)
        return text " - Roblox is in fullscreen: press F11 in Roblox, then Align."
    return text " - Roblox refuses this size: the game UI is drawn at another scale and the pictures may not match."
}

; Pictures of things known to work, about 2 out of 3 of the forced ones: only taken with
; DEBUG_CAPTURES on (user 26/12/2026: "limite les screenshots plus très utiles").
; Left: the start and the end of the walls, what goes wrong, what was never seen yet.
global ROUTINE_CAPTURE := "^(?:Stadium(?:Cannon|Gummy|CannonTurn|GummyTurn|MineTurn|Boosts|Deep)|KnownSpotRefused|SurvivalPortal_\w+|Gum(?:InHand|Placed)|Fusion(?:Before|Done)|Griffin(?:Panel|Before|After|Fed)|Chrollo(?:Before|Pick|After))$"

; Takes a picture of the Roblox client area into the Debug folder (or one of
; its subfolders). Returns the path ("" = none: DEBUG_CAPTURES off, unless
; forced, as the Snapshot button). under: text written under the picture.
SaveDebugCapture(label, subDir := "", force := false, under := "") {
    if (!DEBUG_CAPTURES && (!force || RegExMatch(label, ROUTINE_CAPTURE)))
        return ""
    if !(hwnd := RobloxHwnd()) || !SafeWinGetClientPos(&x, &y, &w, &h, hwnd)
        return ""
    dir := subDir = "" ? DEBUG_DIR : DEBUG_DIR "\" subDir
    DirCreate(dir)
    path := dir "\" label "_" FormatTime(, "yyyyMMdd_HHmmss") "_" A_MSec ".png"
    return CaptureRectPng(x, y, w, h, path, under) ? path : ""
}

; The Stadium / Survival pictures are saved even with DEBUG_CAPTURES off (up to
; 700 MB a day): only the last ones are kept, the older ones go to the Recycle
; Bin (user 22/12/2026). After each match, CAPTURES_TRIM_MAX files at most.
; Snapshots and the other pictures are never touched.
global STADIUM_CAPTURES_KEPT := 300
global CAPTURES_TRIM_MAX     := 15
global STADIUM_CAPTURE_NAME  := "^(?:Stadium\w*|Hill(?:Pale|NotFound)|Fusion\w+|Gum\w+|Griffin\w+|Chrollo\w+|SkyArk|UnitNotOpened|PlacementLimit|RukiaNoSwitch|SettingsRowMissing|WallNotPlacedAgain|KnownSpotRefused|Ground\w+|SurvivalPortal_\w+|SurvivalNoKey|DungeonNotEntered|Portal(?:NotOpened|End|Pick)|SkyPaths)_(\d{8}_\d{6}_\d{3})\.png$"

OldStadiumCaptures(dir, kept, most) {
    list := "", count := 0, old := []
    loop files dir "\*.png" {
        if RegExMatch(A_LoopFileName, STADIUM_CAPTURE_NAME, &m)
            list .= (count++ ? "`n" : "") m[1] "|" A_LoopFilePath
    }
    if (count <= kept)
        return old
    for line in StrSplit(Sort(list), "`n") {     ; by date, the oldest first
        if (A_Index > count - kept || old.Length >= most)
            break
        old.Push(SubStr(line, InStr(line, "|") + 1))
    }
    return old
}

TrimStadiumCaptures() {
    for path in OldStadiumCaptures(DEBUG_DIR, STADIUM_CAPTURES_KEPT, CAPTURES_TRIM_MAX)
        try FileRecycle(path)
}

CaptureRectPng(x, y, w, h, path, under := "", win := 0) {
    if !(pToken := Gdip_Startup())
        return false
    ok := false
    try {
        pBitmap := Gdip_BitmapFromScreen(x "|" y "|" w "|" h)
        if win
            try WindowOver(pBitmap, win, w, h)
        if (under != "")
            pBitmap := TextUnder(pBitmap, w, h, under)
        ok := (Gdip_SaveBitmapToFile(pBitmap, path) = 0)
        Gdip_DisposeImage(pBitmap)
    }
    Gdip_Shutdown(pToken)
    return ok
}

; Our window drawn on the picture of the screen, only where it has its own surface (its hole stays the
; game): Roblox can never cover it there, whatever is in front (user 29/12/2026: "Roblox is in front again
; in the victory pictures"). False: nothing drawn, the picture stays as the screen was
WindowOver(pBitmap, win, w, h) {
    rgn := DllCall("CreateRectRgn", "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Ptr"), done := false
    if (DllCall("GetWindowRgn", "Ptr", win, "Ptr", rgn) >= 2) {                ; no hole known: not drawn over the game
        mem := CreateCompatibleDC(), dib := CreateDIBSection(w, h), was := SelectObject(mem, dib)
        if DllCall("PrintWindow", "Ptr", win, "Ptr", mem, "UInt", 2) {         ; PW_RENDERFULLCONTENT
            gr := Gdip_GraphicsFromImage(pBitmap)
            if !DllCall("gdiplus\GdipGetDC", "Ptr", gr, "Ptr*", &to := 0) {
                DllCall("SelectClipRgn", "Ptr", to, "Ptr", rgn)
                done := DllCall("BitBlt", "Ptr", to, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", mem, "Int", 0, "Int", 0, "UInt", 0xCC0020)
                DllCall("SelectClipRgn", "Ptr", to, "Ptr", 0)
                DllCall("gdiplus\GdipReleaseDC", "Ptr", gr, "Ptr", to)
            }
            Gdip_DeleteGraphics(gr)
        }
        SelectObject(mem, was), DeleteObject(dib), DeleteDC(mem)
    }
    DllCall("DeleteObject", "Ptr", rgn)
    return done
}

; The picture with a dark strip under it where text is written (user 26/12/2026: what was
; read in the dungeon, with the points). The game itself stays as it was, at the same place.
TextUnder(pBitmap, w, h, text) {
    Draw(gr, y, height, measure) => Gdip_TextToGraphics(gr, text, "x6 y" y " w" (w - 12) " h" height " cffe8e8ee r4 s18", "Segoe UI", w, height, measure)
    small := Gdip_GraphicsFromImage(pBitmap), box := StrSplit(Draw(small, 0, 2000, 1), "|"), Gdip_DeleteGraphics(small)
    if (box.Length < 4 || !IsNumber(box[4]))
        return pBitmap                              ; not measured: the picture alone
    strip := Ceil(box[4]) + 10
    if !(both := Gdip_CreateBitmap(w, h + strip))
        return pBitmap
    gr := Gdip_GraphicsFromImage(both), Gdip_GraphicsClear(gr, 0xFF1A1A22)
    Gdip_SetInterpolationMode(gr, 5)                ; pixel for pixel
    Gdip_DrawImage(gr, pBitmap, 0, 0, w, h, 0, 0, w, h)
    Draw(gr, h + 5, strip, 0)
    Gdip_DeleteGraphics(gr), Gdip_DisposeImage(pBitmap)
    return both
}

; One macro at a time (26/12/2026), instead of #SingleInstance Force: it closes one macro at
; most, and none that opens at the same moment; the icon opened 4 times in 10 s on a busy PC left 4 of them,
; 3 hidden under the last one. They came back in front at each click on Roblox (user: "when I
; click on roblox the system tab opens") and could take F2. The last one opened stays, closes
; all the others, and only then reads the settings. They save theirs when they close: one by
; one, the oldest first, so those of the last one used are kept.
global REPLACED_PROP := "BeepBoopReplaced"
OnlyThisMacro() {
    me := DllCall("GetCurrentProcessId", "UInt"), mine := ProcessBirth(me), old := []
    before := DetectHiddenWindows(true)
    for hwnd in WinGetList("ahk_class AutoHotkey") {
        try {
            if (hwnd = A_ScriptHwnd || InStr(WinGetTitle(hwnd), A_ScriptFullPath " - AutoHotkey") != 1)
                continue
            pid := WinGetPID(hwnd), birth := ProcessBirth(pid)
        } catch
            continue                                       ; closed meanwhile
        if (birth > mine || (birth = mine && pid > me))
            ExitApp()                                      ; opened after this one: that one stays
        at := 1
        while (at <= old.Length && (old[at].birth < birth || (old[at].birth = birth && old[at].pid < pid)))
            at += 1
        old.InsertAt(at, { hwnd: hwnd, pid: pid, birth: birth })
    }
    for one in old {
        DllCall("SetPropW", "Ptr", one.hwnd, "Str", REPLACED_PROP, "Ptr", 1)      ; RemoteOnExit
        try PostMessage(0x111, 65307, 0, , one.hwnd)       ; "Exit" of its tray menu: it saves its settings
        if ProcessWaitClose(one.pid, 3)                    ; still there: stuck
            try ProcessClose(one.pid), ProcessWaitClose(one.pid, 2)
    }
    DetectHiddenWindows(before)
}

; When a process was opened (0: not known)
ProcessBirth(pid) {
    birth := 0
    if (h := DllCall("OpenProcess", "UInt", 0x1000, "Int", false, "UInt", pid, "Ptr")) {
        DllCall("GetProcessTimes", "Ptr", h, "Int64*", &birth, "Int64*", &x := 0, "Int64*", &y := 0, "Int64*", &z := 0)
        DllCall("CloseHandle", "Ptr", h)
    }
    return birth
}

; Display scale of Windows, in %: of the screen the macro is on, else of the main one
; (A_ScreenDPI, as it was when the macro opened). Another than 100 on either of them
; and the picture of Roblox and the clicks no longer have their size.
ScreenScale() {
    before := 0, dpi := 0
    try {
        before := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")      ; else Windows answers with the main screen
        screen := DllCall("MonitorFromWindow", "Ptr", ui.win ? ui.win.Hwnd : 0, "UInt", ui.win ? 2 : 1, "Ptr")      ; its screen, 1: the main one
        DllCall("Shcore\GetDpiForMonitor", "Ptr", screen, "Int", 0, "UInt*", &dpi, "UInt*", &dpiY := 0)
    }
    if before
        DllCall("SetThreadDpiAwarenessContext", "Ptr", before, "Ptr")
    return Round((dpi && dpi != 96 ? dpi : A_ScreenDPI) / 96 * 100)
}

; When the macro opens, before its window (user 26/12/2026: "dont open the macro app if its
; not 100 scale only put the error"). The desktops of the accounts are always at 100 %.
CheckScreenScale() {
    if ((scale := ScreenScale()) = 100)
        return
    LogToFile("Windows display scale is " scale "%: the macro did not open, it only works at 100%.")
    if (Popup("The macro can't open: your Windows display scale is " scale "%. It only works at 100%.`n`n"
        . "Set Scale to 100% in Windows Settings > System > Display, then open the macro again. "
        . "Already at 100%? Sign out of Windows and sign in again.`n`nOpen these settings now?",
        "BeepBoop Macro - Display scale", 0x14) = "Yes")
        try Run("ms-settings:display")
    ExitApp()
}

; A detection check failed although the player says the game is in the right
; place: finds out why and says what to do (log + returned text).
DiagnoseDetection(label, pattern, region) {
    lines := []
    if !(hwnd := RobloxHwnd())
        return "Roblox window not found."
    lines.Push(RobloxGeometryText(hwnd))
    if ((scale := ScreenScale()) != 100)
        lines.Push("Windows display scale is " scale "%: set it to 100%.")

    tol := AppConfig.FindTextTolerance
    if FindText(&x, &y, 0, 0, A_ScreenWidth, A_ScreenHeight, tol, tol, pattern) {
        lines.Push(Format("The {} picture was found at {},{} but is expected in {},{} - {},{}: "
            . "the Roblox picture moved. Press Align and try again.",
            label, x, y, region[1], region[2], region[3], region[4]))
    } else {
        found := 0
        for t in [0.10, 0.15, 0.20, 0.25] {
            if (t > tol && FindText(&x, &y, region[1] - 20, region[2] - 20, region[3] + 20, region[4] + 20, t, t, pattern)) {
                found := t
                break
            }
        }
        if found
            lines.Push(Format("The {} picture only matches with a tolerance of {:.2f}: the image changed a bit. "
                . "Set 'Tolerance' to {:.2f} (System tab > Image Tools), or recapture it there.", label, found, found))
        else
            lines.Push("The " label " picture is not on screen at all: the image changed. "
                . "Recapture it: System tab > Image Tools > " label " > Add Variant.")
    }
    if (path := SaveDebugCapture(label))
        lines.Push("Picture of Roblox saved: " path)
    try ui.recaptureName.Value := label     ; ready in System tab > Image Tools
    text := ""
    for line in lines {
        AddToLog(line)
        text .= line "`n"
    }
    return RTrim(text, "`n")
}

IsInsideRect(rect, x, y) {
    return (x >= rect.x && x <= rect.x + rect.width && y >= rect.y && y <= rect.y + rect.height)
}

; Thrown from anywhere during a run to jump back to the main loop.
; NextStep: "lobby" (wait for the lobby, then start again),
;           "replay" (replay the dungeon), "again" (Replay / Find Match clicked),
;           "start" (already in the lobby).
class MatchOver extends Error {
    __New(nextStep) {
        super.__New("Match over -> " nextStep)
        this.NextStep := nextStep
    }
}
