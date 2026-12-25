; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Playlist.ahk - several presets one after the other (22/12/2026, user)
; ==============================================================================
; "Playlist" button (Main tab): up to PLAYLIST_ROWS presets, each for a number
; of matches or minutes. Start: the preset shown in the macro if it is in the
; list, else the first one. When its matches / minutes are done, the macro goes
; back to the lobby at the end of the match (no Replay) and loads the next
; preset: its activity, units, options and in-game team (Lib/Teams.ahk). A
; match is never left for it. After the last one: again from the top, or the
; last one goes on.
; Counted: the matches of the preset's activity (1 dungeon room = 1 match), not
; the challenges / quests / key runs in between.
; !preset on Discord changes the preset the same way (AskPreset).
; Kept in Lib\Settings\playlist.ini; [State] = where the run is, for an
; automatic restart (Lib/Remote.ahk).
; ==============================================================================

#Requires AutoHotkey v2.0

global PLAYLIST_INI   := SETTINGS_DIR "\playlist.ini"
global PLAYLIST_ROWS  := 6
global PLAYLIST_UNITS := ["matches", "minutes"]
; rows: [{ preset, amount, unit }]; row: the one being played (0 = no playlist
; run); matches / start (tick): what it did; discord: settings used when the
; preset has none (DiscordPrefs); asked: AskPreset()
global playlist := { on: false, repeat: true, rows: [], row: 0, matches: 0, start: 0, resume: false, discord: 0, asked: 0 }

LoadPlaylist() {
    playlist.on := IniRead(PLAYLIST_INI, "Playlist", "On", 0) = "1"
    playlist.repeat := IniRead(PLAYLIST_INI, "Playlist", "Repeat", 1) = "1"
    playlist.rows := []
    loop PLAYLIST_ROWS {
        v := StrSplit(IniRead(PLAYLIST_INI, "Playlist", "Row" A_Index, ""), ",", " ")
        if (v.Length = 3 && IsInteger(v[1]) && IsInteger(v[2]) && Integer(v[1]) > 0 && Integer(v[2]) > 0)
            playlist.rows.Push({ preset: Integer(v[1]), amount: Integer(v[2]), unit: v[3] = "minutes" ? "minutes" : "matches" })
    }
}

SavePlaylist() {
    try {
        IniWrite(playlist.on ? 1 : 0, PLAYLIST_INI, "Playlist", "On")
        IniWrite(playlist.repeat ? 1 : 0, PLAYLIST_INI, "Playlist", "Repeat")
        loop PLAYLIST_ROWS {
            r := A_Index <= playlist.rows.Length ? playlist.rows[A_Index] : 0
            IniWrite(r ? r.preset "," r.amount "," r.unit : "", PLAYLIST_INI, "Playlist", "Row" A_Index)
        }
    } catch as e
        AddToLog("Playlist not saved: " e.Message)
}

; Where the run is: read again after an automatic restart
SavePlaylistState() {
    try IniWrite(playlist.row "," playlist.matches "," PlaylistMinutes(), PLAYLIST_INI, "State", "Now")
}

PlaylistMinutes() => playlist.row ? (A_TickCount - playlist.start) // 60000 : 0
PlaylistPlaying() => isRunning && playlist.row > 0

; Next row to play after a row; 0 = none (the end, or nothing else to play)
PlaylistNext(from) {
    n := playlist.rows.Length
    loop n {
        row := from + A_Index
        if (row > n) {
            if (from && !playlist.repeat)
                return 0
            row -= n
        }
        if (row != from && PresetThere(playlist.rows[row].preset))
            return row
    }
    return 0
}

PresetThere(presetNum) {
    for n in PresetNumbers()
        if (n = presetNum)
            return true
    return false
}

; Row of a preset, 0 = not in the playlist (or playlist off)
PlaylistRow(presetNum) {
    if playlist.on
        for i, r in playlist.rows
            if (r.preset = presetNum)
                return i
    return 0
}

; Row a Start begins with: the preset shown, else the first one
PlaylistFirst() => (row := PlaylistRow(AppConfig.ActivePreset)) ? row : PlaylistNext(0)

; ==============================================================================
; During a run
; ==============================================================================
; Start (StartMacro, Macro.ahk), before the first lobby cycle
PlaylistStart() {
    resume := playlist.resume
    playlist.row := 0, playlist.resume := false
    AskPreset(0)                         ; one left from an older run
    if !playlist.on
        return
    row := 0, matches := 0, minutes := 0
    if resume {
        v := StrSplit(IniRead(PLAYLIST_INI, "State", "Now", ""), ",")
        if (v.Length = 3 && IsInteger(v[1]) && IsInteger(v[2]) && IsInteger(v[3]) && v[1] >= 1 && v[1] <= playlist.rows.Length)
            row := Integer(v[1]), matches := Integer(v[2]), minutes := Integer(v[3])
    }
    if (!row || !PresetThere(playlist.rows[row].preset))
        row := PlaylistFirst(), matches := minutes := 0
    if !row {
        AddToLog("Playlist: empty, " PresetLabel() " only")
        return
    }
    PlaylistPlay(row, matches, minutes)
}

PlaylistPlay(row, matches := 0, minutes := 0) {
    global modeOverride
    r := playlist.rows[row]
    if (r.preset != AppConfig.ActivePreset)
        SwitchPreset(r.preset)
    modeOverride := ""
    playlist.row := row, playlist.matches := matches, playlist.start := A_TickCount - minutes * 60000
    SavePlaylistState()
    SetStatus("Running - " AppConfig.Mode)
    AddToLog("Playlist " PlaylistText() ": " PresetLabel() " (" AppConfig.Mode ")")
}

; "2 of 3, 4 / 10 matches"
PlaylistText() {
    r := playlist.rows[playlist.row]
    return playlist.row " of " playlist.rows.Length ", " (r.unit = "minutes" ? PlaylistMinutes() : playlist.matches) " / " r.amount " " r.unit
}

; A match of the preset's activity ended (RecordMatchResult, Webhook.ahk)
PlaylistCount() {
    if (!PlaylistPlaying() || !playingMain)
        return
    playlist.matches++
    SavePlaylistState()
    AddToLog("Playlist " PlaylistText())
}

; Another preset to play: asked on Discord, or the matches / minutes of this
; one are done and the playlist has another one
PlaylistDue() {
    if AskedPreset()
        return true
    if !PlaylistPlaying()
        return false
    r := playlist.rows[playlist.row]
    return (r.unit = "minutes" ? PlaylistMinutes() : playlist.matches) >= r.amount && PlaylistNext(playlist.row) > 0
}

; In the lobby (LobbyCycle, Match.ahk)
PlaylistAdvance() {
    if !PlaylistDue()
        return
    if (asked := AskedPreset())
        PlayAskedPreset(asked)
    else
        PlaylistPlay(PlaylistNext(playlist.row))
    fields := [Field("Activity", CurrentMode()), Field("Preset", PresetLabel())]
    if PlaylistPlaying()
        fields.Push(Field("Playlist", PlaylistText()))
    SendEmbed(MakeEmbed("⏭️ Next preset", "", COLOR_INFO, fields), false, asked != 0)
}

; ==============================================================================
; A preset asked on Discord (!preset, Remote.ahk), during a run: played from the
; lobby, after the match, as the playlist does. Until then it waits in the file
; too: a restart (!rejoin, !restart, a crash) or a stop makes the change at once.
; ==============================================================================
AskPreset(presetNum) {
    playlist.asked := presetNum
    if (IniRead(PLAYLIST_INI, "State", "Asked", 0) != presetNum)
        try IniWrite(presetNum, PLAYLIST_INI, "State", "Asked")
}

; The one that waits, 0 = none
AskedPreset() => playlist.asked && playlist.asked != AppConfig.ActivePreset && PresetThere(playlist.asked) ? playlist.asked : 0

; Changes to it. The playlist goes on from there, or is turned off when this
; preset is not in it (else it would take the macro back to its own presets).
PlayAskedPreset(presetNum) {
    global modeOverride
    AskPreset(0)
    row := PlaylistRow(presetNum)
    if (row && isRunning) {
        PlaylistPlay(row)
        return
    }
    if (playlist.on && !row) {
        playlist.on := false, playlist.row := 0
        SavePlaylist()
        RefreshPlaylistButton()
        AddToLog("Playlist off: " PresetLabel(presetNum) " is not in it")
    }
    prefs := DiscordPrefs()
    SwitchPreset(presetNum)
    if DiscordSetUp(prefs)
        playlist.discord := prefs        ; Discord never set up in this preset: the messages go on (DiscordPrefs)
    modeOverride := ""
    if isRunning
        SetStatus("Running - " AppConfig.Mode)
}

; After a restart: the one asked before it, not played yet. True: changed.
PlayAskedBefore() {
    n := IniRead(PLAYLIST_INI, "State", "Asked", 0)
    playlist.asked := IsInteger(n) ? Integer(n) : 0
    if !(n := AskedPreset()) {
        AskPreset(0)
        return false
    }
    try PlayAskedPreset(n)
    catch as e {
        AddToLog("Preset not changed: " e.Message)      ; the run must go on
        return false
    }
    return true
}

; Discord settings of the first preset of the list where they are set up. Used
; for the presets where they never were (DiscordPrefs, Webhook.ahk): no
; message lost because the playlist changed the preset.
PlaylistDiscord() {
    for r in playlist.rows {
        path := PresetPath(r.preset)
        if !FileExist(path)
            continue
        d := { url: Trim(IniRead(path, "System", "WebhookURL", "")), results: IniRead(path, "System", "WebhookEnabled", 0) = "1",
               disconnect: IniRead(path, "System", "WebhookDisconnect", 0) = "1" }
        if DiscordSetUp(d)
            return d
    }
    return 0
}

; A preset was deleted: its number may be given to a new one (AddPreset)
PlaylistForget(presetNum) {
    kept := []
    for r in playlist.rows
        if (r.preset != presetNum)
            kept.Push(r)
    if (kept.Length = playlist.rows.Length)
        return
    playlist.rows := kept
    if !kept.Length
        playlist.on := false
    SavePlaylist()
    RefreshPlaylistButton()
}

; ==============================================================================
; Window ("Playlist" button of the Main tab)
; ==============================================================================
PlaylistButtonText() => "Playlist: " (playlist.on && playlist.rows.Length ? playlist.rows.Length " preset" (playlist.rows.Length = 1 ? "" : "s") : "Off")

RefreshPlaylistButton() {
    if ui.HasOwnProp("playlistBtn")
        ui.playlistBtn.Text := PlaylistButtonText()
}

ShowPlaylistWindow() {
    if isRunning {
        Popup("Stop the macro first.", "BeepBoop Macro - Playlist", 0x30)
        return
    }
    PopupWait(PlaylistWindow())
}

PlaylistWindow() {
    pop := PopupWindow("Preset Playlist", PopupOwner())
    g := pop.g, w := 470, x := POP_PAD, fw := w - 2 * POP_PAD
    y := POP_BAR_H + 16
    y := PopupBottom(PopupText(pop, x, y, fw, "Plays several presets one after the other, each with its own activity, units and "
        . "in-game team (Main tab). The change is made in the lobby, between two matches.", POP_HELP)) + 14
    SetFont(g, "s9 Norm c" POP_TEXT)
    on := g.Add("CheckBox", Format("x{} y{} w{} h22", x, y, fw), "Use the playlist")
    on.Value := playlist.on ? 1 : 0
    y += 34
    PopupSection(pop, x + 24, y, 200, "Preset")
    PopupSection(pop, x + 252, y, 150, "Play for")
    y += 22

    numbers := [0], names := ["-"]
    for n in PresetNumbers()
        numbers.Push(n), names.Push(PresetLabel(n))
    lines := []
    loop PLAYLIST_ROWS {
        r := A_Index <= playlist.rows.Length ? playlist.rows[A_Index] : { preset: 0, amount: 10, unit: "matches" }
        PopupText(pop, x, y + 5, 20, A_Index ".", POP_HELP)
        SetFont(g, "s9 Norm c" POP_TEXT)
        list := g.Add("DropDownList", Format("x{} y{} w216", x + 24, y), names)
        for i, n in numbers
            if (n = r.preset)
                list.Choose(i)
        if !list.Value
            list.Choose(1)
        amount := g.Add("Edit", Format("x{} y{} w50 h24 Number Limit5 Center Background{}", x + 252, y, COLOR_INPUT), r.amount)
        unit := g.Add("DropDownList", Format("x{} y{} w90", x + 310, y), PLAYLIST_UNITS)
        unit.Choose(r.unit = "minutes" ? 2 : 1)
        lines.Push({ list: list, amount: amount, unit: unit })
        y += 31
    }
    y += 6
    SetFont(g, "s9 Norm c" POP_TEXT)
    repeat := g.Add("CheckBox", Format("x{} y{} w{} h22", x, y, fw), "At the end, start again from the top (else the last one goes on)")
    repeat.Value := playlist.repeat ? 1 : 0
    SetFont(g)
    y += 32
    y := PopupBottom(PopupText(pop, x, y, fw, "Start begins with the preset shown in the macro if it is in the list, else with the first one. "
        . "Dungeon: 1 room = 1 match.", POP_HELP)) + POP_PAD

    Save(*) {
        rows := []
        for l in lines {
            n := numbers[Max(l.list.Value, 1)]
            if !n
                continue
            rows.Push({ preset: n, amount: IsInteger(l.amount.Value) ? Max(1, Integer(l.amount.Value)) : 10, unit: l.unit.Text })
        }
        if (on.Value && !rows.Length) {
            Popup("Choose at least one preset.", "BeepBoop Macro - Playlist", "Owner" pop.hwnd " 48")
            return
        }
        playlist.on := on.Value = 1, playlist.repeat := repeat.Value = 1, playlist.rows := rows
        SavePlaylist()
        RefreshPlaylistButton()
        AddToLog("Playlist " (playlist.on ? "on: " rows.Length " preset" (rows.Length = 1 ? "" : "s") : "off"))
        PopupClose(pop)
    }
    pop.onEnter := Save
    PopupTitleBar(pop, w)
    PopupFooter(pop, y, w)
    PopupFooterButtons(pop, y, w, [["Save", true, Save], ["Cancel", false, (*) => PopupClose(pop)]])
    PopupShow(pop, w, y + POP_FOOT_H)
    return pop
}
