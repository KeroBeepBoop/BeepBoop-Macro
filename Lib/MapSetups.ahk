; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/MapSetups.ahk - Spawn setups editable per map (Maps tab)
; ==============================================================================
; A spawn setup = optional camera turn + a key script (walk to the placement
; spot), see RunSpawnSetup() / AlignCamera() in Match.ahk. Camera turn:
;   - color : Left arrow (750 ms) until a reference color is seen in a zone
;             (v1.7 way)
;   - arrow : Left / Right until the white arrow of the minimap (bottom right)
;             points to the top of the minimap. The minimap does not turn,
;             the arrow shows where the camera looks (Lib/MinimapArrow.ahk).
; Defaults: SPAWN_SETUPS (Match.ahk, the author's maps.ini). A setup changed in the Maps
; tab is saved in the preset file (Lib\Settings\presetN.ini, section [Map.<map
; key>], since 09/12/2026; before, in maps.ini for every preset: moved into
; each preset once, MoveMapsIntoPreset() in Settings.ahk) and is used instead
; of the default. A saved setup with no camera and no key = the normal spawn
; setup (turns a default off).
;
; [Map.<map key>] sections (MapKeys):
;   Camera=color   Zone=520,460,640,600   Colors=0xFFD100,0xC4961C   Variation=3
;   Camera=arrow   (nothing else: always the top of the minimap)
;   Keys=space up|50|w down|8000|w up      (step = "key down" / "key up" / ms)
; ("Camera=1" / "Camera=0" of the first version = color / none; Arrow= and
; ArrowZone= of the first arrow version are not used any more)
; ==============================================================================

#Requires AutoHotkey v2.0

global MAP_ZONE_PICK_PAD  := 60     ; Pick: zone = clicked point +/- this (client px)
global MAP_PICK_VARIATION := 3      ; Pick: color variation
global MAP_KEY_MAX_WAIT   := 60000  ; longest wait step accepted (ms)
global MAPS_AUTOSAVE_MS   := 700    ; Maps tab: saved this long after the last change
global CAMERA_MODES       := ["No camera turn", "Color in a zone", "Minimap arrow to the top"]
global CAMERA_MODE_KEYS   := ["none", "color", "arrow"]
global customSetupList := 0         ; map key -> setup saved in the preset (loaded on first use, reset by LoadPreset)

; Always their default setup, a changed one in a preset too: not in the Maps tab. Heaven's Stadium:
; the player hardly moves there, a step onto the star is all (user 29/12/2026: "tu bloques")
global LOCKED_SETUPS := Map("HeavensStadium", 1)

; Keys of the maps of the Maps tab, in MAP_INTROS order. Mirrored maps
; (MIRRORED_MAPS, e.g. Haunted Academy (Summer)) are not listed: they always use
; their base map's setup with the keys swapped, nothing to set for them.
MapKeys() {
    keys := []
    for intro in MAP_INTROS {
        if (intro.key = "MistyVillage")       ; one setup per Misty stage (SetupKeyFor, Match.ahk)
            keys.Push(MISTY_SETUP_KEYS*)
        else if (!MIRRORED_MAPS.Has(intro.key) && !LOCKED_SETUPS.Has(intro.key))
            keys.Push(intro.key)
        if (intro.key = "SkyIsland")          ; one setup more for 1 or 2 open paths; 3 = "SkyIsland" itself (MapPaths.ahk)
            for skyKey in SKY_SORTS
                if (skyKey != SKY_ALL_PATHS)
                    keys.Push(skyKey)
    }
    return keys
}

; The second setup of each map, for the Curse of the Rift (DungeonRift.ahk)
RiftKeys() {
    keys := []
    for key in MapKeys()
        if !AlreadyInArray(keys, RiftKey(key))
            keys.Push(RiftKey(key))
    return keys
}

; Lines of the Maps tab, sorted by name: { key, name, words, sorts }. sorts: the setups of a map that
; has several ({ key, name }), words: their names, found by the search too
MapLines() {
    byName := Map(), lines := []
    for key in MapKeys() {
        if SKY_SORTS.Has(key)
            continue
        misty := false
        for one in MISTY_SETUP_KEYS
            misty := misty || one = key
        name := misty ? "Misty Village" : MapDisplayName(key)
        if !byName.Has(name)
            byName[name] := { key: key, name: name, words: "", sorts: [] }
        line := byName[name]
        if misty
            AddSort(line, key, key = "MistyTower" ? "Misty Tower" : LTrim(StrReplace(MapDisplayName(key), name)))
        else if (key = "SkyIsland") {
            AddSort(line, key, SKY_PATHS_TEXT[SKY_ALL_PATHS])
            for skyKey in ["SkyIslandGreenBlue", "SkyIslandGreenRed", "SkyIslandBlueRed", "SkyIslandGreen", "SkyIslandBlue", "SkyIslandRed"]
                AddSort(line, skyKey, SKY_PATHS_TEXT[skyKey])
        }
    }
    for , line in byName {               ; a Map gives its keys sorted
        if !line.sorts.Length
            line.sorts.Push({ key: line.key, name: "Normal" })
        line.sorts.Push({ key: RiftKey(line.key), name: "The Rift" })
        lines.Push(line)
    }
    return lines
    AddSort(line, key, name) => (line.sorts.Push({ key: key, name: name }), line.words .= "|" name)
}

; "AntKingdom" -> "Ant Kingdom"
MapDisplayName(key) {
    if IsRiftKey(key)
        return MapDisplayName(SubStr(key, 1, -StrLen(RIFT_SUFFIX))) " (The Rift)"
    if SKY_SORTS.Has(key)
        return SKY_SORTS[key]
    return RegExReplace(key, "(?<=[a-z])(?=[A-Z])", " ")
}

; "none" / "color" / "arrow" of a setup's camera
CameraMode(camera) {
    if !IsObject(camera)
        return "none"
    return camera.HasOwnProp("arrow") ? "arrow" : "color"
}

; Setup used for this map: { camera, keys } (camera = "", { region, colors,
; variation } or { arrow: "top" }), or 0 = normal spawn setup
MapSetup(key) {
    setups := CustomSetups()
    if (IsRiftKey(key) && MIRRORED_MAPS.Has(base := SubStr(key, 1, -StrLen(RIFT_SUFFIX))))
        setup := (own := MapSetup(RiftKey(MIRRORED_MAPS[base]))) ? MirroredSetup(own) : 0
    else if MIRRORED_MAPS.Has(key)
        setup := (base := MapSetup(MIRRORED_MAPS[key])) ? MirroredSetup(base) : 0
    else if setups.Has(key)
        setup := setups[key]
    else if (key = SKY_ALL_PATHS)
        setup := MapSetup("SkyIsland")
    else
        setup := SPAWN_SETUPS.Has(key) ? SPAWN_SETUPS[key] : 0
    if (!setup || (!IsObject(setup.camera) && setup.keys.Length = 0))
        return 0
    return setup
}

IsCustomSetup(key) {
    return CustomSetups().Has(key)
}

; Default setup of a map (never 0: empty setup when it has none)
DefaultSetup(key) {
    return SPAWN_SETUPS.Has(key) ? SPAWN_SETUPS[key] : { camera: "", keys: [] }
}

; Same setup, movement keys the other way round (MIRROR_KEYS: a <-> d, w <-> s)
MirroredSetup(setup) {
    steps := []
    for step in setup.keys {
        if (!IsNumber(step) && RegExMatch(step, "^(\S+)(\s+.*)$", &m) && MIRROR_KEYS.Has(StrLower(m[1])))
            step := MIRROR_KEYS[StrLower(m[1])] m[2]
        steps.Push(step)
    }
    return { camera: setup.camera, keys: steps }
}

CustomSetups() {
    global customSetupList
    if IsObject(customSetupList)
        return customSetupList
    customSetupList := Map()
    ini := PresetPath()                ; [Map.<key>] sections of the preset file (Settings.ahk)
    if !FileExist(ini)
        return customSetupList
    keys := MapKeys(), keys.Push(RiftKeys()*)
    for key in keys {
        if (IniRead(ini, MAP_SECTION key, "Keys", "`n") = "`n")      ; no section for this map
            continue
        try {
            mode := IniRead(ini, MAP_SECTION key, "Camera", "none")
            mode := (mode = "1") ? "color" : (mode = "0") ? "none" : mode
            customSetupList[key] := ParseSetup({
                mode: mode,
                zone: IniRead(ini, MAP_SECTION key, "Zone", ""),
                colors: IniRead(ini, MAP_SECTION key, "Colors", ""),
                variation: IniRead(ini, MAP_SECTION key, "Variation", MAP_PICK_VARIATION),
                keys: StrReplace(IniRead(ini, MAP_SECTION key, "Keys", ""), "|", "`n")
            })
        } catch as e {
            AddToLog("Preset " AppConfig.ActivePreset ", map " key ": " e.Message " (default setup used)")
        }
    }
    return customSetupList
}

; Builds a setup from the texts of the Maps tab fields:
;   { mode, zone, colors, variation, keys }
; Throws a readable error.
ParseSetup(f) {
    camera := ""
    switch f.mode {
        case "none":
        case "color":
            zone := ParseZone(f.zone, "Zone", 0, 0, 800, 600)
            colors := []
            for c in StrSplit(f.colors, [",", " ", "`n"]) {
                c := Trim(c)
                if (c = "")
                    continue
                if !RegExMatch(c, "i)^(?:0x|#)?([0-9a-f]{6})$", &m)
                    throw Error("Colors: '" c "' is not a color like 0xFFD100")
                colors.Push(Integer("0x" m[1]))
            }
            if (colors.Length = 0)
                throw Error("Colors: at least one color (or choose another camera turn)")
            v := Trim(f.variation)
            if !IsInteger(v) || Integer(v) < 0 || Integer(v) > 255
                throw Error("Variation: a number from 0 to 255")
            camera := { region: zone, colors: colors, variation: Integer(v) }
        case "arrow":
            camera := { arrow: "top" }         ; always the top of the minimap
        default:
            throw Error("Camera: unknown mode '" f.mode "'")
    }
    return { camera: camera, keys: ParseKeySteps(f.keys) }
}

; "x1, y1, x2, y2" -> [x1, y1, x2, y2] inside minX,minY - maxX,maxY
ParseZone(text, label, minX, minY, maxX, maxY) {
    nums := StrSplit(RegExReplace(Trim(text), "\s+"), ",")
    if (nums.Length != 4)
        throw Error(label ": 4 numbers needed (x1, y1, x2, y2)")
    for n in nums {
        if !IsInteger(n)
            throw Error(label ": '" n "' is not a number")
    }
    z := [Integer(nums[1]), Integer(nums[2]), Integer(nums[3]), Integer(nums[4])]
    if (z[1] < minX || z[2] < minY || z[3] > maxX || z[4] > maxY || z[1] >= z[3] || z[2] >= z[4])
        throw Error(label ": x1 < x2 and y1 < y2, inside " minX "," minY " - " maxX "," maxY)
    return z
}

; Keys a setup may press. A preset can come from someone else: with the Windows
; key and Enter, its key script could run any command on the PC (25/12/2026).
; Names only: "vk5B" or "sc15B" (the Windows key too) are refused.
IsWalkKey(name) => name ~= "i)^(?:[a-z0-9]|space|[lr]?shift|left|right|up|down)$"

; One step per line: "d down", "d up" or a wait in ms. Throws on a bad line.
ParseKeySteps(text) {
    steps := []
    loop parse text, "`n", "`r" {
        line := Trim(A_LoopField)
        if (line = "")
            continue
        if IsInteger(line) {
            if (Integer(line) < 0 || Integer(line) > MAP_KEY_MAX_WAIT)
                throw Error("Keys, line " A_Index ": a wait goes from 0 to " MAP_KEY_MAX_WAIT " ms")
            steps.Push(Integer(line))
            continue
        }
        if !RegExMatch(line, "i)^(\S+)\s+(down|up)$", &m)
            throw Error("Keys, line " A_Index ": '" line "' should be like 'd down', 'd up' or 500")
        if !IsWalkKey(m[1])
            throw Error("Keys, line " A_Index ": '" m[1] "' is not allowed (letters, numbers, space, shift and arrows only)")
        steps.Push(m[1] " " StrLower(m[2]))
    }
    return steps
}

KeyStepsText(steps) {
    text := ""
    for step in steps
        text .= step "`n"
    return RTrim(text, "`n")
}

ColorsText(colors) {
    text := ""
    for c in colors
        text .= Format("0x{:06X}, ", c)
    return RTrim(text, ", ")
}

ZoneText(z) {
    return z[1] ", " z[2] ", " z[3] ", " z[4]
}

SaveCustomSetup(key, setup) {
    ini := PresetPath()
    try DirCreate(SETTINGS_DIR)
    try IniDelete(ini, MAP_SECTION key)
    cam := setup.camera
    mode := CameraMode(cam)
    IniWrite(mode, ini, MAP_SECTION key, "Camera")
    if (mode = "color") {
        IniWrite(StrReplace(ZoneText(cam.region), " "), ini, MAP_SECTION key, "Zone")
        IniWrite(StrReplace(ColorsText(cam.colors), " "), ini, MAP_SECTION key, "Colors")
        IniWrite(cam.variation, ini, MAP_SECTION key, "Variation")
    }
    keys := ""
    for step in setup.keys
        keys .= step "|"
    IniWrite(RTrim(keys, "|"), ini, MAP_SECTION key, "Keys")
    CustomSetups()[key] := setup
}

ResetCustomSetup(key) {
    ini := PresetPath()
    try IniDelete(ini, MAP_SECTION key)
    if CustomSetups().Has(key)
        CustomSetups().Delete(key)
}

; Pick: the player clicks a point of the Roblox game area. Returns
; { x, y, color } in client coordinates, or 0 (Esc / outside Roblox).
PickRobloxPoint() {
    if !(hwnd := RobloxHwnd()) || !SafeWinActivate(hwnd) || !RobloxPicturePos(&cx, &cy, &cw, &ch, hwnd) {
        Popup("Roblox window not found.", "BeepBoop Macro", 0x30)
        return 0
    }
    CoordMode("Mouse", "Screen")
    CoordMode("Pixel", "Screen")
    try {
        loop {
            if GetKeyState("Escape", "P")
                return 0
            if GetKeyState("LButton", "P")
                break
            MouseGetPos(&mx, &my)
            TipInside("Click the reference color in Roblox (seen only at the right camera angle).   Esc = cancel`n"
                . Format("{}, {}   color 0x{:06X}", mx - cx, my - cy, PixelGetColor(mx, my)), mx, my, 1)
            Sleep(30)
        }
        MouseGetPos(&mx, &my)
        KeyWait("LButton")
        if (mx < cx || my < cy || mx >= cx + cw || my >= cy + ch)
            return 0
        return { x: mx - cx, y: my - cy, color: Integer(PixelGetColor(mx, my)) }
    } finally {
        ToolTip()
        CoordMode("Mouse", "Client")
        CoordMode("Pixel", "Client")
    }
}

; Maps tab "Test": runs the setup of this map now (stand at the spawn first)
TestSpawnSetup(key) {
    if isRunning {
        Popup("Stop the macro first.", "BeepBoop Macro", 0x30)
        return
    }
    if !(hwnd := RobloxHwnd()) {
        Popup("Roblox window not found.", "BeepBoop Macro", 0x30)
        return
    }
    if (Popup("Test the spawn setup of " MapDisplayName(key) " now?`n`nBe in the match, at the spawn, before the vote.",
             "BeepBoop Macro - Maps", 0x21) != "OK")
        return
    if !SafeWinActivate(hwnd) {     ; closed while the question was open
        Popup("Roblox window not found.", "BeepBoop Macro", 0x30)
        return
    }
    Sleep(300)
    AddToLog("Test of the " MapDisplayName(key) " spawn setup")
    LookDown()
    Sleep(200)
    RunSpawnSetup(key)
    AddToLog("Test done")
}

; ==============================================================================
; Key recorder (Maps tab "Record Keys"): the player walks in Roblox, the keys
; become the key script. The time starts at the first key pressed (no wait
; before it) and stops at the last key released (no wait after it).
; ==============================================================================
global KEY_RECORD_STOP := "Escape"   ; ends a recording (not sent to Roblox)

; Pure part (tested offline): events in, steps out. t = time in ms.
class KeyRecording {
    __New() {
        this.steps := []
        this.held := Map()              ; keys down now (to drop key repeats)
        this.t0 := ""                   ; time of the first key
        this.lastMs := 0                ; ms from t0 of the last step written
    }
    Add(name, dir, t) {
        if (dir = "down") {
            if this.held.Has(name)      ; key repeat of a held key
                return
            this.held[name] := true
        } else {
            if !this.held.Has(name)     ; pressed before the recording started
                return
            this.held.Delete(name)
        }
        if (this.t0 = "") {
            this.t0 := t                ; first key: no wait before it
        } else {
            ms := Round(t - this.t0)    ; from t0, so rounding never adds up
            if (ms - this.lastMs > 0)
                this.steps.Push(ms - this.lastMs)
            this.lastMs := ms
        }
        this.steps.Push(name " " dir)
    }
    ; steps, with the keys still held released at the end (no wait)
    Finish() {
        for name in this.held
            this.steps.Push(name " up")
        this.held := Map()
        return this.steps
    }
}

; Listens to the keyboard while Roblox is in front. The keys still reach the
; game. Ends with Esc or Stop(); onDone(steps) is called once.
class KeyRecorder {
    __New(onDone, isRecording := "") {
        this.onDone := onDone
        this.rec := KeyRecording()
        ; key events only count while Roblox is the active window
        this.isRecording := isRecording ? isRecording : (*) => (h := RobloxHwnd()) && WinActive("ahk_id " h)
        this.skip := Map()              ; the macro hotkeys (F1-F4...) are not part of a setup
        for action in ["Align", "Start", "Stop", "Pause"] {
            k := RegExReplace(ConfigGet("Key" action), "^[\^!+#<>*~$]+")
            if (k != "")
                this.skip[StrLower(k)] := true
        }
        ih := InputHook("V I L0")       ; V: keys go through, I: not our own SendInput
        ih.KeyOpt("{All}", "N")
        ih.KeyOpt("{" KEY_RECORD_STOP "}", "-N +S +E")
        ih.OnKeyDown := ObjBindMethod(this, "Key", "down")
        ih.OnKeyUp := ObjBindMethod(this, "Key", "up")
        ih.OnEnd := ObjBindMethod(this, "Ended")
        this.ih := ih
        ih.Start()
    }
    Key(dir, ih, vk, sc) {
        if !this.isRecording()
            return
        ; a letter: the US one at that place (what Roblox reads, see GameKey in Core.ahk)
        ; Same for the numbers of the top row (0x02-0x0B): "&", "é"... on a French keyboard
        name := (k := UsKeyAt(sc)) != "" ? k : (sc >= 2 && sc <= 11) ? String(Mod(sc - 1, 10)) : StrLower(GetKeyName(Format("vk{:X}sc{:X}", vk, sc)))
        if (!IsWalkKey(name) || this.skip.Has(name))        ; Alt, Ctrl, Windows... are not part of a walk
            return
        this.rec.Add(name, dir, KeyRecordNow())
    }
    Stop() {
        if this.ih.InProgress
            this.ih.Stop()              ; -> Ended()
    }
    Ended(*) {
        ih := this.ih
        ih.OnKeyDown := ih.OnKeyUp := ih.OnEnd := ""   ; breaks the ih <-> this cycle
        done := this.onDone, this.onDone := ""
        if done
            done(this.rec.Finish())
    }
}

KeyRecordNow() {
    static freq := 0
    if !freq
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    DllCall("QueryPerformanceCounter", "Int64*", &count := 0)
    return count * 1000 / freq
}

; Before a recording: same start as a match (look down, camera turn of the
; setup being edited), so the recorded walk starts from the same place.
; camera: as in a setup ("" = no turn). false = Roblox not found.
PrepareKeyRecording(camera) {
    if !(hwnd := RobloxHwnd()) || !SafeWinActivate(hwnd) {
        Popup("Roblox window not found.", "BeepBoop Macro", 0x30)
        return false
    }
    Sleep(300)
    LookDown()
    Sleep(200)
    if IsObject(camera)
        AlignCamera(camera)
    return SafeWinActivate(hwnd)     ; false: Roblox closed meanwhile
}
