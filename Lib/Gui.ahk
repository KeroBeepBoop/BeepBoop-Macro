; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Gui.ahk - Overlay window around Roblox (5 tabs, auto-save)
; ==============================================================================
; Every control is created with a Bind*() helper: it shows the current value,
; writes changes into AppConfig (then QueueSave) and registers itself so
; SyncGui() can refresh it after a preset change. No per-setting code anywhere
; else.
; ==============================================================================

#Requires AutoHotkey v2.0

global GUI_W := 1266, GUI_H := 692
global GUI_HOLE := [6, 30, 806, 630]          ; transparent area over Roblox
global PRESET_LIST_DROP_W := 230       ; px: open preset list (names up to PRESET_NAME_MAX)

global DISCORD_INVITE := "https://discord.gg/9Qub28VHY3"   ; invite link opened by the logo

; Window messages watched by the overlay: [message, handler]
global GUI_MESSAGES := [
    [0x0006, OnGuiActivate],    ; WM_ACTIVATE
    [0x0200, OnGuiMouseMove],   ; WM_MOUSEMOVE (close / minimize hover)
    [0x0201, OnSortDown],       ; WM_LBUTTONDOWN (a line of a list to sort: cards, rooms of the dungeon)
    [0x0203, OnSortDown],       ; WM_LBUTTONDBLCLK
    [0x0201, OnRoleListDown],   ; (the roles of the Units tab: a menu)
    [0x0203, OnRoleListDown],
    [0x00A3, BlockTitleDrag],   ; WM_NCLBUTTONDBLCLK (no maximize)
    [0x0112, BlockSysMove],     ; WM_SYSCOMMAND
    [0x0231, OnGuiEnterMove],   ; WM_ENTERSIZEMOVE (title bar drag starts: Roblox moves with it)
    [0x0216, OnGuiMoving],      ; WM_MOVING
    [0x0232, OnGuiExitMove],    ; WM_EXITSIZEMOVE
    [0x0020, OnGuiSetCursor]    ; WM_SETCURSOR (hand over the logo)
]

global ui := {
    win: 0, tab: 0, status: 0, log: 0, btnMin: 0, btnClose: 0,
    sorters: Map(), sortDrag: 0,   ; lists to sort with the mouse (NewSorter), by their window; the line dragged
    tips: Map(),               ; tooltips by control (WithTip)
    winDrag: 0,                ; macro window dragged by its title bar: where it and Roblox started
    buttons: Map(),            ; "Align" / "Start" / "Stop" / "Pause" -> button
    hotkeys: Map(),            ; same keys -> Hotkey control
    syncers: [],               ; functions refreshing a control from AppConfig
    pickers: [],               ; activity pickers (category / activity / stage)
    dungeonViews: Map("General", [], "Rooms", [], "Curses", [], "Treasures", []   ; Activity tab: the Dungeon views,
        , "Buttons", [], "Stadium", [], "Survival", [], "Climb", [], "Portal", [], "Other", []),   ; their buttons, the Stadium, the other activities
    dungeonView: "General",    ; view shown in the Activity tab
    dungeonPage: "General",    ; last Dungeon view opened
    systemViews: Map("General", [], "Webhook", [], "Bot", [], "Images", []),   ; System tab: its 2 views (Webhook / Bot: parts of General)
    systemView: "General",
    noOptions: 0,              ; Activity tab: "No options" text
    syncingWin: false, winEventCb: 0, winEventHook: 0,
    hoverClose: false, hoverMin: false,
    logo: 0,                   ; title bar logo (Picture)
    discordBtn: 0,             ; "Join Discord" button of the bottom bar
    updateBtn: 0,              ; title bar: "Update to v2.6" (Update.ahk)
    recaptureName: 0,          ; picture name box of the Recapture section (System tab)
    presetList: 0,             ; preset dropdown, and the preset number of each line
    presetNumbers: [],
    playTitle: 0, playRows: [], ; Activity tab, Play options: title, rows {label, mm, replay, item}
    playLeave: [],             ; and the wave to leave an infinite at
    border: 0,                 ; the left edge (ChangeTheme)
    portalTitle: 0, portalUsual: 0, portalOther: 0, skyTiers: [],   ; Activity tab, portals
    roleLists: [],             ; Units tab: the Role box of each slot, then the ones of the dungeon's table
    farmsApart: 0, megumiBox: [], bufferTitle: 0, bufferRows: [], unitHint: 0,  ; Units tab: shown with their unit only
    unitViews: Map("Buttons", [], "Fallback", [], "Order", [], "Team", [], "Table", []),   ; Units tab: its parts (DungeonTeamPage.ahk)
    unitView: "Team", unitShown: "", teamTable: [], teamLine: 1, teamMore: 0
}

; ==============================================================================
; Build
; ==============================================================================
global THEME_LINES := ["Random", "Sky", "Lavender", "Peach", "Mint"]       ; System tab, lines of the Theme box
global GUI_TABS := ["Main", "Units", "Activity", "Maps", "Cards", "Party", "System"]

BuildGui() {
    ThemeMenus()
    ; window icon first: the GUI windows and dialogs take the tray icon
    if FileExist(ico := LogoFile("ico"))
        try TraySetIcon(ico)
    g := Gui("-Caption", "BeepBoop Macro")
    g.BackColor := COLOR_BG
    g.SetFont("s9 cE6E8EE", FONT)
    ui.win := g
    g.OnEvent("Size", OnGuiSize)
    g.OnEvent("Close", (*) => ExitApp())
    for entry in GUI_MESSAGES
        OnMessage(entry[1], entry[2])
    OnExit(OnMacroExit)

    BuildTitleBar(g)
    BuildBottomBar(g)

    ; --- Right panel header & preset switcher ---
    SetFont(g, "s11 Bold c" TINT.accent)
    g.Add("Text", "x822 y40 w185 h24 BackgroundTrans", "BeepBoop Macro")
    SetFont(g)
    g.Add("Text", "x1078 y44 w42 h20 BackgroundTrans", "Preset:")
    ; as many presets as wanted, with names (21/12/2026): the "•••" button opens
    ; the preset menu (New, Duplicate, Rename, Delete, Export, Import). The box
    ; keeps its old size (user); its open list is wider: whole names there
    ui.presetList := NewList(g, "x1120 y40 w96", [])
    SendMessage(0x0160, PRESET_LIST_DROP_W, 0, ui.presetList.Hwnd)   ; CB_SETDROPPEDWIDTH
    ui.presetList.OnEvent("Change", (c, *) => SwitchPreset(ui.presetNumbers[c.Value]))
    ui.presetList.OnCommand(7, (c, *) => UiLater(() => PresetListOpened(c)))       ; CBN_DROPDOWN
    RefreshPresetList()
    ui.presetMenuBtn := g.Add("Button", "x1220 y40 w34 h24", "•••")
    ui.presetMenuBtn.OnEvent("Click", ShowPresetMenu)

    tab := g.Add("Tab3", "x818 y72 w440 h554 +0x02000000 Background0x" TINT.panel, GUI_TABS)
    tab.OnEvent("Change", (*) => (ShowUnitOptions(), ShowActivityOptions(), RefreshActivityPickers()))
    ui.tab := tab

    tab.UseTab(1), BuildMainTab(g)
    tab.UseTab(2), BuildUnitsTab(g)
    tab.UseTab(3), BuildDungeonTab(g)
    tab.UseTab(4), BuildMapsTab(g)
    tab.UseTab(5), BuildCardsTab(g)
    tab.UseTab(6), BuildPartyTab(g)                                       ; Party.ahk
    tab.UseTab(7), BuildSystemTab(g)
    tab.UseTab()
    ThemeWindow(g), ThemeTabs(g, tab, GUI_TABS)                           ; Theme.ahk
    ThemeButton(ui.buttons["Start"], "main"), ThemeButton(ui.buttons["Stop"], "stop"), ThemeButton(ui.discordBtn, "discord")
    if (opened := EnvGet("BEEPBOOP_TAB")) {                               ; opened again by the Theme box
        EnvSet("BEEPBOOP_TAB", "")
        ThemeOpenTab(opened)
    }

    LoadRobloxHome()       ; where the macro window was dragged last time (Roblox picture at 35, 46 by default)
    g.Show("x" (robloxHome[1] - GUI_HOLE[1]) " y" (robloxHome[2] - 24) " w" GUI_W " h" GUI_H)
    SafeWinSetRegion(GuiRegion(GUI_HOLE[1], GUI_HOLE[2], GUI_HOLE[3], GUI_HOLE[4]), g)
    SnapGuiToRoblox()
    InitZOrderHook()
    InitNoFocusFrames(g)
}

; ------------------------------------------------------------------------------
; No focus frame after a click (21/12/2026, user): no dotted frame around a
; clicked button / checkbox, and a dropdown lets go of the focus once closed
; (no blue box left on it, the mouse wheel no longer changes it by accident).
; Pressing Tab still shows the frames, as Windows does everywhere.
; ------------------------------------------------------------------------------
InitNoFocusFrames(g) {
    for , ctrl in g
        if (ctrl.Type = "DDL" || ctrl.Type = "ComboBox")
            ctrl.OnCommand(8, DropDownClosed)   ; CBN_CLOSEUP
    HideFocusFrames()
}

HideFocusFrames() {
    if WinThere(ui.win)
        try PostMessage(0x0127, 0x30001, 0, , ui.win)   ; WM_CHANGEUISTATE: UIS_SET, hide focus + accel
}

DropDownClosed(ctrl, *) {
    UiLater(() => DropFocusOf(ctrl), 50)   ; after its Change event
}

DropFocusOf(ctrl) {
    if !WinThere(ui.win)
        return
    try {
        if (DllCall("GetFocus", "Ptr") = ctrl.Hwnd)
            DllCall("SetFocus", "Ptr", 0)
    }
    HideFocusFrames()
}

BuildTitleBar(g) {
    ; logo (click = Discord invite), then the rest of the left corner drags
    logoW := 0
    if (hBmp := LogoBitmap(LogoFile("png"), LOGO_AREA[1], LOGO_AREA[2], LOGO_SIZE, COLOR_BAR)) {
        logoW := LOGO_AREA[1]
        ui.logo := g.Add("Picture", "x0 y0 w" LOGO_AREA[1] " h" LOGO_AREA[2], "HBITMAP:" hBmp)
        ui.logo.OnEvent("Click", (*) => OpenDiscordInvite())
    }
    left := g.Add("Text", "x" logoW " y0 w" (60 - logoW) " h30 Background" COLOR_BAR, "")
    left.OnEvent("Click", (*) => DragGui())
    SetFont(g, "s10 cWhite w700")
    title := g.Add("Text", "x206 y0 w854 h30 Background" COLOR_BAR " Center +0x0200",
        "BeepBoop Macro " MACRO_VERSION (accountName != "" ? " - " StrReplace(accountName, "&", "&&") : ""))
    title.OnEvent("Click", (*) => DragGui())
    g.Add("Text", "x60 y0 w146 h30 Background" COLOR_BAR, "").OnEvent("Click", (*) => DragGui())
    ; a part of the bar as the others, until there is a newer version (ShowNewVersion)
    SetFont(g, "s9 c" POP_MAIN_TEXT " w700")
    ui.updateBtn := g.Add("Text", "x1060 y0 w146 h30 Background" COLOR_BAR " Center +0x0200", "")
    ui.updateBtn.OnEvent("Click", (*) => newVersion.found ? OfferVersion() : DragGui())

    SetFont(g, "s16 cWhite w700")
    ui.btnMin := g.Add("Text", "x1206 y0 w30 h30 Background" COLOR_BAR " Center +0x0200", "-")
    ui.btnMin.OnEvent("Click", (*) => ui.win.Minimize())
    SetFont(g, "s10 cWhite w700")
    ui.btnClose := g.Add("Text", "x1236 y0 w30 h30 Background" COLOR_BAR " Center +0x0200", "X")
    ui.btnClose.OnEvent("Click", (*) => ExitApp())
    SetFont(g)

    ui.border := border := g.Add("Text", "x0 y30 w6 h604 Background" COLOR_BG, "")
    border.OnEvent("Click", (*) => DragGui())
}

; A newer version is out (Update.ahk): its button in the title bar. What is new
; is shown once, when the user has just opened the macro and nobody else drives it
ShowNewVersion(*) {
    ui.updateBtn.Opt("Background" POP_MAIN_BG)
    ui.updateBtn.Text := "Update to " newVersion.found.version
    ui.updateBtn.Redraw()
    if (!A_Args.Length && accountName = "" && !isRunning)
        SetTimer(() => OfferVersion(true), -10)
}

; Click on the logo: the Discord invite in the browser / Discord app
OpenDiscordInvite() {
    if !RegExMatch(DISCORD_INVITE, "i)^https://(discord\.gg|discord\.com/invite)/\w+$") {
        AddToLog("Discord invite link not set (DISCORD_INVITE, Lib/Gui.ahk)")
        return
    }
    try Run(DISCORD_INVITE)
    catch as e
        AddToLog("Could not open the Discord invite: " e.Message)
}

; Hand cursor over the logo and the Discord button (they are links), and over
; the update button
OnGuiSetCursor(wParam, lParam, msg, hwnd) {
    if (ui.win && ((ui.logo && wParam = ui.logo.Hwnd) || (ui.discordBtn && wParam = ui.discordBtn.Hwnd)
        || (newVersion.found && ui.updateBtn && wParam = ui.updateBtn.Hwnd))) {
        DllCall("SetCursor", "Ptr", DllCall("LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr"))   ; IDC_HAND
        return true
    }
}

BuildBottomBar(g) {
    g.Add("Text", "x0 y634 w1266 h58 Background0x" TINT.foot, "")
    buttons := [
        ["Align", "x12",  AlignRoblox],
        ["Start", "x135", StartMacro],
        ["Stop",  "x258", StopMacro],
        ["Pause", "x381", TogglePause]
    ]
    for b in buttons {
        action := b[1], fn := b[3]
        btn := g.Add("Button", b[2] " y646 w115 h34", action " [" ConfigGet("Key" action) "]")
        btn.OnEvent("Click", CallIgnoringArgs.Bind(fn))
        ui.buttons[action] := btn
    }
    g.Add("Button", "x504 y646 w95 h34", "Quick Guide").OnEvent("Click", (*) => ShowGuide())
    ; Discord invite, in Discord's colour (users 17/12/2026: the logo of the
    ; title bar was not seen as a link)
    SetFont(g, "s10 cWhite w700")
    ui.discordBtn := g.Add("Button", "x611 y646 w130 h34", "Join Discord")
    ui.discordBtn.OnEvent("Click", (*) => OpenDiscordInvite())

    SetFont(g, "s10 Bold c" TINT.accent)
    ui.status := g.Add("Text", "x753 y652 w498 h24 Right BackgroundTrans", "Status: Ready (" PresetLabel() ")")
    SetFont(g)
}

CallIgnoringArgs(fn, *) {
    fn()
}

BuildMainTab(g) {
    SectionTitle(g, "x832 y108 w410 h20", "Activity && Map Selection")
    g.Add("Text", "x832 y134 w110 h20", "Target Activity:")
    AddActivityPicker(g, 130, 946, 112, 1062, 125, "Mode")

    BindCheck(g, "x832 y168 w125 h22",  "Auto Ability",    "AutoAbility")
    BindCheck(g, "x966 y168 w125 h22",  "Auto Quests",     "DoQuests")
    BindCheck(g, "x1101 y168 w140 h22", "Auto Challenges", "DoChallenges")

    ; the in-game team of this preset, several presets in a row (user 22/12/2026)
    g.Add("Text", "x832 y200 w88 h20", "Preset's team:")
    BindList(g, "x921 y196 w110", TEAM_CHOICES, "InGameTeam")
    ui.playlistBtn := g.Add("Button", "x1102 y195 w140 h24", PlaylistButtonText())
    ui.playlistBtn.OnEvent("Click", (*) => ShowPlaylistWindow())

    SectionTitle(g, "x832 y232 w250 h20", "Live Activity Log")
    g.Add("Button", "x1152 y228 w90 h22", "Open Logs").OnEvent("Click", (*) => OpenLogFolder())
    SetFont(g, "s8 Norm c" TINT.log, "Consolas")
    ui.log := g.Add("Edit", "x832 y254 w412 h358 ReadOnly Multi VScroll Background" COLOR_INPUT,
        "Macro initialized. Press " AppConfig.KeyAlign " to align Roblox, then " AppConfig.KeyStart " to start.`r`n")
    SendMessage(0x00C5, 0, 0, ui.log)          ; EM_SETLIMITTEXT: no limit (AppendLog)
    SetFont(g)
}

BuildUnitsTab(g) {
    ui.slotsTitle := SectionTitle(g, "x832 y106 w260 h18", "Team Slots (Auto-Saved on Change)")
    ui.farmsApart := BindCheck(g, "x1100 y104 w142 h20", "Farms far away", "FarmsApart")
    NewControls(g)
    SetFont(g, "s8 Bold c" TINT.dim)
    for header in [["x832 w32", "On"], ["x864 w36", "Slot"], ["x902 w86", "Role"],
                   ["x994 w48", "Qty"], ["x1048 w68", "Max Upg"], ["x1122 w118", "Target"]]
        g.Add("Text", header[1] " y128 h18", header[2])
    SetFont(g)

    loop 6 {
        slot := A_Index
        y := 148 + (slot - 1) * 32
        BindCheck(g, "x834 y" (y + 2) " w24 h20", "", ["Units", slot, "Enabled"]).OnEvent("Click", ShowUnitOptions)
        g.Add("Text", "x864 y" (y + 3) " w34 h20", "#" slot)
        ui.roleLists.Push(BindList(g, "x900 y" y " w88", UNIT_OPTIONS, ["Units", slot, "Option"]))
        ui.roleLists[slot].OnEvent("Change", ShowUnitOptions)
        BindList(g, "x992 y" y " w50",   UNIT_COUNTS,       ["Units", slot, "Count"], true)
        BindList(g, "x1046 y" y " w70",  UNIT_MAX_UPGRADES, ["Units", slot, "MaxUpgrade"])
        BindList(g, "x1120 y" y " w122", UNIT_TARGETS,      ["Units", slot, "Target"])
    }
    ui.unitViews["Fallback"] := NewControls(g)

    SectionTitle(g, "x832 y352 w210 h18", "Upgrade Priority Order")
    BindCheck(g, "x832 y374 w160 h22",  "Use Priority Order",       "PriorityUpgrade")
    BindCheck(g, "x1006 y374 w190 h22", "Upgrade Equally (1 by 1)", "UpgradeEqually")
    loop 6 {
        x := 832 + Mod(A_Index - 1, 3) * 138
        y := 404 + Floor((A_Index - 1) / 3) * 30
        g.Add("Text", "x" x " y" (y + 3) " w42 h20", A_Index ". Slot:")
        BindOrder(g, "x" (x + 44) " y" y " w75", A_Index)
    }
    ui.unitViews["Order"] := NewControls(g)

    ui.chrolloBox := [g.Add("Text", "x1048 y352 w118 h18", "Chrollo steals slot:"),
        BindList(g, "x1168 y348 w74", STEAL_SLOTS, "ChrolloSlot")]        ; Chrollo.ahk

    ; Options of one kind of unit: only when that unit is in a slot switched on (user 25/12/2026)
    ui.megumiBox := [SectionTitle(g, "x832 y476 w410 h18", "Megumi / Mahoraga Form && Adaptation"),
        g.Add("Text", "x832 y502 w45 h20", "Form:"),
        BindList(g, "x878 y498 w85", MEGUMI_FORMS, "MegumiForm"),
        g.Add("Text", "x976 y502 w30 h20", "1st:"),
        BindList(g, "x1008 y498 w232", MEGUMI_ADAPTATIONS, "MegumiAdapt1"),
        g.Add("Text", "x832 y534 w30 h20", "2nd:"),
        BindList(g, "x866 y530 w175", MEGUMI_ADAPTATIONS, "MegumiAdapt2"),
        g.Add("Text", "x1048 y534 w30 h20", "3rd:"),
        BindList(g, "x1080 y530 w160", MEGUMI_ADAPTATIONS, "MegumiAdapt3")]

    ; Two Buffer slots at most (one physical, one magic), each with its curse
    ui.bufferTitle := SectionTitle(g, "x832 y476 w410 h18", "Buffer (4 units, infinite buff)"), ui.bufferRows := []
    for path in ["BuffCurse", "BuffCurse2"]
        ui.bufferRows.Push(BuildBufferRow(g, path))
    ui.unitHint := g.Add("Text", "x832 y478 w410 h34 c" TINT.help, "")
    BuildTeamPage(g)                                                      ; the dungeon: its units by element (DungeonTeamPage.ahk)
    for list in [ui.unitViews["Order"], ui.chrolloBox, ui.megumiBox]
        for ctrl in list
            ctrl.GetPos(, &y), ctrl.homeY := y
    AddSync(ShowUnitOptions)
}

; Roles of the Units tab (user 29/12/2026: "ça commence à être bien rempli"): a menu in two groups,
; with what each one does. A role missing here is added at the end by itself
global ROLE_GROUPS := [
    ["Any unit", [["Other", "normal unit"], ["Farm", "money unit"], ["Auto", "game upgrades it"], ["Hill", "on hills only"], ["Fat", "more space"]]],
    ["These units only", [["Buffer", "Qty 4, infinite buff"], ["Carrot", "fused with Vego"], ["Chrollo", "Lucil, steals ability"], ["Enel", "uses Sky Ark"],
        ["Griffin", "eats your Buffers"], ["Magician", "Hisoka, his gums"], ["Megumi", "Mahoraga's form"], ["Megumin", "ability at level 6"],
        ["Misty", "level 2 at once"], ["Rukia", "Qty 3, infinite slow"], ["Vego", "fused with Carrot"]]]]

; Click on a Role box: the menu in place of its list (0 = the list does not open)
OnRoleListDown(wParam, lParam, msg, hwnd) {
    for slot, ctrl in ui.roleLists
        if (hwnd = ctrl.Hwnd) {
            ui.roleAsked := (ui.HasOwnProp("roleAsked") ? ui.roleAsked : 0) + 1
            UiLater(ShowRoleMenu.Bind(slot, ui.roleAsked))
            return 0
        }
}

; Something the window does just after a click. A paused macro (F4) runs no timer of AutoHotkey: the
; click did nothing, and each one opened its menu at the end of the pause (user 29/12/2026): Windows' own
UiLater(fn, ms := 10) {
    static jobs := Map(), tick := 0
    if !A_IsPaused
        return SetTimer(fn, -ms)
    if !tick
        tick := CallbackCreate(Run_, , 4)
    jobs[DllCall("SetTimer", "Ptr", 0, "Ptr", 0, "UInt", ms, "Ptr", tick, "Ptr")] := fn
    Run_(hwnd, msg, id, now) {
        DllCall("KillTimer", "Ptr", 0, "Ptr", id)
        if jobs.Has(id)
            todo := jobs.Delete(id), todo()
    }
}

; asked: the number of the click. Several clicks while the macro was busy: one menu, the last one
ShowRoleMenu(slot, asked := 0) {
    static open := false
    if (open || (asked && asked != ui.roleAsked))
        return
    open := true
    try OpenRoleMenu(slot)
    finally
        open := false
}

; The role of a box: the slots, then the lines of the dungeon's table (DungeonTeamPage.ahk)
RolePath(slot) => slot <= 6 ? ["Units", slot, "Option"] : ["DungeonUnits", TEAM_TABLES[ui.unitView] "." (slot - 6), "Option"]

OpenRoleMenu(slot) {
    if (slot > 6)
        TeamLineChosen(slot - 6)
    m := RoleMenu(slot), ui.roleLists[slot].GetPos(, &y, , &h)
    tall := DllCall("GetMenuItemCount", "Ptr", m.Handle) * 22 + 6          ; a little more than its real height
    ShowMenuLeftOf(m, 1256, Min(y + h, GUI_H - 4 - tall))                  ; the last slots: higher, whole in the window
}

RoleMenu(slot) {
    m := Menu(), listed := Map()
    AddRole(role, text) {
        listed[role] := true, name := role (text = "" ? "" : "`t" text)
        m.Add(name, (*) => SetRole(slot, role))
        if (ConfigGet(RolePath(slot)) = role)
            m.Check(name)
    }
    for i, group in ROLE_GROUPS {
        if (i > 1)
            m.Add()
        m.Add(group[1], (*) => 0), m.Disable(group[1])          ; one column: Windows draws a menu in columns in white
        for item in group[2]
            AddRole(item*)
    }
    for role in UNIT_OPTIONS
        if !listed.Has(role)
            AddRole(role, "")
    return m
}

SetRole(slot, role) {
    ConfigSet(RolePath(slot), role), QueueSave()
    ChooseText(ui.roleLists[slot], UNIT_OPTIONS, role)
    ShowUnitOptions()
}

; One Buffer slot: its curse, and the times that go with it (placed by ShowUnitOptions)
BuildBufferRow(g, path) {
    row := { label: g.Add("Text", "x832 y500 w98 h18", ""), curse: BindNumber(g, "x932 y497 w42 h20", path, true),
             timing: g.Add("Text", "x982 y500 w260 h18 c" TINT.help, "") }
    showTiming := (*) => row.timing.Text := BufferTimingText(ConfigGet(path))
    AddSync(showTiming)
    row.curse.OnEvent("Change", showTiming)
    return row
}

; Units tab: its view (the 6 slots, or one of the dungeon), and the options of the units that
; are in a slot, the others hidden. Only when the tab is on screen (as ShowActivityOptions)
ShowUnitOptions(*) {
    if (ui.tab && ui.tab.Text != "Units")
        return
    dungeon := AppConfig.Mode = "Dungeon", view := dungeon ? ui.unitView : "Fallback"
    if (ui.unitShown = view dungeon)
        return SetUnitView(view, dungeon)
    ui.unitShown := view dungeon
    DrawOnce(SetUnitView.Bind(view, dungeon))                  ; another view: some 60 controls hidden and 60 shown
}

SetUnitView(view, dungeon) {
    slots := view = "Fallback", table := TEAM_TABLES.Has(view), role := table ? TeamLine(ui.teamLine)["Option"] : "", more := ui.teamMore
    if table
        FillTeamTable()
    SetVisible(ui.slotsTitle, !dungeon)
    for part, shown in Map("Buttons", dungeon, "Fallback", slots, "Order", slots || view = "Team", "Team", view = "Team", "Table", table, "Damage", table && view != "Slows", "Effect", view = "Slows")
        for ctrl in ui.unitViews[part]
            SetVisible(ctrl, shown)
    SetVisible(more.summons, table && role != "Buffer")
    if !more.always.HasOwnProp("homeY")
        more.always.homeY := more.helps.homeY := 476, more.helpsText.homeY := 479
    MoveFromHome([more.always, more.helpsText, more.helps], role = "Buffer" ? 26 : 0, role = "Buffer" ? -144 : 0)
    SetVisible(more.always, view = "DPS"), SetVisible(more.helpsText, table && view != "DPS"), SetVisible(more.helps, table && view != "DPS")
    for ctrl in [more.curseText, more.curse, more.timing]
        SetVisible(ctrl, table && role = "Buffer")
    MoveFromHome(ui.unitViews["Order"], view = "Team" ? 68 : 0)
    farms := slots ? !dungeon && SlotsSetTo("Farm").Length > 0 : view = "Team"
    ui.farmsApart.Move(, slots ? 104 : 310), SetVisible(ui.farmsApart, farms)
    megumi := slots ? SlotsSetTo("Megumi").Length > 0 : role = "Megumi", buffers := slots ? SlotsSetTo("Buffer") : [], y := megumi ? 558 : 476
    MoveFromHome(ui.chrolloBox, table ? 154 : 0, table ? -216 : 0), MoveFromHome(ui.megumiBox, table ? 30 : 0)
    SetVisible(more.help, table && !megumi)
    for ctrl in ui.chrolloBox
        SetVisible(ctrl, slots ? SlotsSetTo("Chrollo").Length > 0 : role = "Chrollo")
    for ctrl in ui.megumiBox
        SetVisible(ctrl, megumi)
    ui.bufferTitle.Move(, y), SetVisible(ui.bufferTitle, buffers.Length > 0)
    for i, row in ui.bufferRows {
        at := y - 3 + i * 23, shown := i <= buffers.Length
        if shown
            row.label.Text := "#" buffers[i] " SPA Curse %:"
        row.label.Move(, at + 3), row.curse.Move(, at), row.timing.Move(, at + 3)
        for ctrl in [row.label, row.curse, row.timing]
            SetVisible(ctrl, shown)
    }
    hint := dungeon ? "For the activities played in place of the dungeon (no key, 3 losses)." : "Megumi and Buffer add their options here."
    if (ui.unitHint.Text != hint)
        ui.unitHint.Text := hint
    SetVisible(ui.unitHint, slots && !megumi && !buffers.Length)
}

; Controls moved from where they were built
MoveFromHome(ctrls, dy, dx := 0) {
    for ctrl in ctrls {
        if !ctrl.HasOwnProp("homeX")
            ctrl.GetPos(&x), ctrl.homeX := x
        ctrl.GetPos(&x, &y)
        if (x != ctrl.homeX + dx || y != ctrl.homeY + dy)
            ctrl.Move(ctrl.homeX + dx, ctrl.homeY + dy)
    }
}

; Activity tab ("Dungeon" before 20/12/2026, user): the options of the main
; activity (Main tab). Dungeon: its 4 views (31/12/2026: General, Rooms, Curses; 01/01/2027: Treasures); Heaven's Stadium (+ Survival); the others have
; none. Auto-Buy Keys: Dungeon only.
BuildDungeonTab(g) {
    for view in [["General", "x832"], ["Rooms", "x936"], ["Curses", "x1040"], ["Treasures", "x1144"]] {
        name := view[1]
        btn := g.Add("Button", view[2] " y106 w98 h26", name)
        btn.OnEvent("Click", ShowDungeonView.Bind(name))
        ui.dungeonViews["Buttons"].Push(btn), ThemeButton(btn, "view", ThemeIsPage.Bind(name))
    }

    ; --- General ---
    general := ui.dungeonViews["General"]
    general.Push(
        BindCheck(g, "x832 y144 w124 h22",  "Replay Dungeon", "ReplayDungeon"),
        BindCheck(g, "x962 y144 w120 h22",  "Auto-Buy Keys",  "BuyKeys"),
        BindCheck(g, "x1088 y144 w154 h22", "Stop after 3 losses", "StopAt2HP"),
        g.Add("Text", "x832 y180 w115 h20", "No-Keys Fallback:"))
    AddActivityPicker(g, 176, 951, 108, 1063, 124, "NoKeysMap", "General")   ; shown with the General view
    general.Push(g.Add("Text", "x832 y212 w115 h20", "3-Losses Fallback:"))
    AddActivityPicker(g, 208, 951, 108, 1063, 124, "StopAt2HPMap", "General")
    general.Push(
        BindCheck(g, "x832 y244 w410 h22", "Send the dungeon pictures to Discord", "DungeonCaptures"),
        g.Add("Text", "x850 y268 w392 h20 c" TINT.help, "An unknown curse or treasure is always sent, to be added."),
        SectionTitle(g, "x832 y304 w410 h18", "How it plays"),
        g.Add("Text", "x832 y330 w410 h110 c" TINT.help,
            "Keys, treasures and coins first, then the shop.`n"
            . "Then what the keys open. The curses just before the boss.`n"
            . "Two rooms alike: the one that boosts your units, then the easier.`n"
            . "Chests are kept for the end of the run: more luck."))

    ; --- Rooms to play (DUNGEON_ROOMS, Dungeon.ahk) ---
    rooms := ui.dungeonViews["Rooms"]
    sorter := NewSorter(g, "x832 y170 w196 h268", "DungeonOrder", (i, key) => DUNGEON_ROOM_TEXTS[key][1], (key) => DUNGEON_ROOM_TEXTS[key][2], "DungeonRooms")
    rooms.Push(SectionTitle(g, "x832 y144 w410 h18", "Rooms to play (drag to sort, top = wanted first)"), sorter.list,
        g.Add("Text", "x1040 y172 w204 h190 c" TINT.help,
            "Ticked: played whenever it can`nbe reached.`n`n"
            . "The order counts when you can't`nhave them all: the two paths of a`ncrossroads, what your keys open.`n`n"
            . "Cursed Rooms and Shrines wait`nuntil just before the boss."),
        btn := g.Add("Button", "x1040 y406 w115 h32", "Reset Default"))
    btn.OnEvent("Click", (*) => ResetRooms(sorter))
    ; --- Curses accepted (DUNGEON_CURSES, Dungeon.ahk) ---
    curses := ui.dungeonViews["Curses"], y := 182 + Ceil((SUPER_CURSES_FROM - 1) / 3) * 28
    curses.Push(SectionTitle(g, "x832 y144 w410 h18", "Cursed Rooms: rare chest, +20% luck"))
    loop SUPER_CURSES_FROM - 1
        curses.Push(WithTip(BindCheck(g, Format("x{} y{} w134 h22", 832 + Mod(A_Index - 1, 3) * 138, 170 + (A_Index - 1) // 3 * 28), DUNGEON_CURSE_TEXTS[A_Index][1], ["DungeonCurses", DUNGEON_CURSES[A_Index]]), DUNGEON_CURSE_TEXTS[A_Index][2]))
    curses.Push(
        g.Add("Text", "x832 y" (y + 7) " w160 h20", "Curses per run, at most:"),
        BindNumber(g, "x1000 y" (y + 4) " w46 h22 Number Limit2 Center", "DungeonMaxCurses"),
        g.Add("Text", "x832 y" (y + 40) " w410 h36 c" TINT.help, "Ticked: accepted. Mouse over a curse: what it does.`nShrines: their curses are in Treasures."))

    ; --- Treasures: their order, and the curses of the Shrines that they are worth (SHRINE_DEALS, user 01/01/2027) ---
    treasures := ui.dungeonViews["Treasures"]
    wanted := NewSorter(g, "x832 y170 w196 h268", "DungeonTreasures", (i, name) => i ". " name, (name) => TREASURE_TEXTS.Get(name, ""))
    treasures.Push(SectionTitle(g, "x832 y144 w196 h18", "Drag to sort, top = best"), wanted.list,
        SectionTitle(g, "x1040 y144 w202 h18", "Shrines: take the curse for"))
    loop DUNGEON_CURSES.Length - SUPER_CURSES_FROM + 1 {
        i := SUPER_CURSES_FROM + A_Index - 1, y := 170 + (A_Index - 1) * 28
        treasures.Push(WithTip(g.Add("Text", "x1040 y" (y + 3) " w92 h20", DUNGEON_CURSE_TEXTS[i][1]), DUNGEON_CURSE_TEXTS[i][2]),
            WithTip(BindList(g, "x1134 y" y " w108", SHRINE_DEALS, ["DungeonShrines", DUNGEON_CURSES[i]]), DUNGEON_CURSE_TEXTS[i][2]))
    }
    treasures.Push(
        g.Add("Text", "x1040 y344 w204 h58 c" TINT.help,
            "Top 5: only when the Shrine gives`none of the first 5 of your list.`nElse the deal is rejected."),
        btn := g.Add("Button", "x1040 y406 w115 h32", "Reset Default"),
        g.Add("Text", "x832 y452 w410 h20 c" TINT.help, "The list also counts in the Shop, the Vaults and the Star Rooms."))
    btn.OnEvent("Click", (*) => (AppConfig.DungeonTreasures := TREASURE_ORDER.Clone(), RefreshSorter(wanted), QueueSave()))

    ; --- Heaven's Stadium (the 3 Stadium modes, user 21/12/2026) ---
    ui.dungeonViews["Stadium"].Push(
        SectionTitle(g, "x832 y108 w410 h20", "Heaven's Stadium"),
        g.Add("Text", "x832 y138 w150 h20", "Units placed at:"),
        BindList(g, "x986 y134 w130", STADIUM_UNITS_AT, "StadiumUnitsAt"),
        g.Add("Text", "x832 y166 w410 h34 c" TINT.help,
            "Middle circle: near the base. Path entry: where enemies come in.`n"
            . "Deep in the path: as far as possible."),
        BindCheck(g, "x832 y204 w300 h22", "Use the time stop charm when it is ready", "StadiumTimeStop"))

    ; --- Stadium Climb (under the Stadium options, user 27/12/2026) ---
    ui.dungeonViews["Climb"].Push(
        SectionTitle(g, "x832 y238 w410 h20", "Stadium Climb"),
        BindCheck(g, "x832 y264 w400 h22", "Buy upgrades with the tickets (Stadium Shop)", "StadiumBuyUpgrades"),
        g.Add("Text", "x832 y294 w410 h52 c" TINT.help,
            "Walls first, then the other defenses. Max Health last."))

    ; --- Stadium Survival (under the Stadium options) ---
    ui.dungeonViews["Survival"].Push(
        SectionTitle(g, "x832 y238 w410 h20", "Stadium Survival"),
        g.Add("Text", "x832 y268 w150 h20", "Own Host Keys:"),
        BindList(g, "x986 y264 w130", SURVIVAL_HOST_KEYS, "SurvivalHostKeys"),
        g.Add("Text", "x832 y300 w150 h20", "When out of Host Keys:"),
        BindList(g, "x986 y296 w130", SURVIVAL_NO_KEYS, "SurvivalNoKeys"),
        g.Add("Text", "x832 y332 w150 h20", "Change server after (s):"),
        BindNumber(g, "x986 y328 w65 h22", "SurvivalSearchSec"),
        BindCheck(g, "x832 y362 w300 h22", "Own lobby: wait for players (4/4)", "SurvivalWaitFull"),
        g.Add("Text", "x832 y396 w150 h20", "Use boosts (match end):"),
        BindList(g, "x986 y392 w130", SURVIVAL_BOOSTS, "SurvivalBoosts"),
        BindCheck(g, "x832 y422 w400 h22", "Buy 100 Candy Buckets above 50,000 tickets", "SurvivalBuyCandy"),
        g.Add("Text", "x832 y452 w410 h130 c" TINT.help,
            "Own Host Keys, Never: only joins other players (free).`n"
            . "Wait for players: starts at 4/4 or when the timer ends. No Replay.`n"
            . "No lobby found in time: another public server.`n"
            . "Best wave: boosts kept for your best wave (after 10 matches).`n"
            . "Candy Buckets: 50,000 tickets for 100, bought during the vote."))

    ; --- Play options (21/12/2026): Matchmaking / Replay for each stage of the
    ; main activity (Settings.ahk, PlayItemsOf). 6 rows at most (Legend Stage
    ; 1, 2, 3), filled by FillPlayView with the stages of the main activity.
    play := ui.dungeonViews["Play"] := []
    ui.playTitle := SectionTitle(g, "x832 y108 w410 h20", "Play Options")
    SetFont(g, "s8 Bold c" TINT.accent)
    play.Push(ui.playTitle,
        g.Add("Text", "x1040 y136 w100 h18", "Matchmaking"),
        g.Add("Text", "x1160 y136 w80 h18", "Replay"))
    SetFont(g)
    loop 6 {
        y := 158 + (A_Index - 1) * 30
        row := { item: "",
                 label: g.Add("Text", "x832 y" (y + 3) " w200 h20", ""),
                 mm: g.Add("CheckBox", "x1040 y" y " w110 h22", "Find Match"),
                 replay: g.Add("CheckBox", "x1160 y" y " w80 h22", "Replay") }
        row.mm.OnEvent("Click", PlayOptionClick.Bind(row, "Matchmaking"))
        row.replay.OnEvent("Click", PlayOptionClick.Bind(row, "Replay"))
        ui.playRows.Push(row)
        play.Push(row.label, row.mm, row.replay)
    }
    ; Infinites (one row above): the wave to leave at (user 24/12/2026; LeaveWave,
    ; Match.ahk). An empty number = never, like the box unchecked.
    ui.playLeave := [BindCheck(g, "x832 y196 w176 h22", "Leave the match at wave:", "InfiniteLeave"),
        BindNumber(g, "x1010 y196 w46 h22 Number Limit3 Center", "InfiniteLeaveWave", , 0),
        g.Add("Text", "x1066 y199 w176 h20 c" TINT.help, "Unchecked: never")]
    play.Push(ui.playLeave*)
    ui.playHelp := g.Add("Text", "x832 y254 w410 h170 c" TINT.help, "")
    play.Push(ui.playHelp)

    ; --- Portals: what to play when there is none left (user 29/12/2026) ---
    ui.portalTitle := SectionTitle(g, "x832 y108 w410 h20", "Portal")
    ui.portalUsual := BindCheck(g, "x832 y164 w410 h22", "", "PortalUsual")
    ui.portalUsual.OnEvent("Click", (*) => ShowActivityOptions())
    ui.portalOther := g.Add("Text", "x832 y196 w115 h20", "Play instead:")
    AddActivityPicker(g, 192, 951, 108, 1063, 124, "PortalNoneMap", "Portal")
    ui.dungeonViews["Portal"].Push(ui.portalTitle,
        g.Add("Text", "x832 y138 w410 h20", "When there is no portal left:"), ui.portalUsual,
        g.Add("Text", "x832 y260 w410 h30 c" TINT.help,
            "Then looks for the portal again."))
    ; the infinite played then: the wave to leave at (user 30/12/2026), like the row of the infinites
    ui.portalLeave := [BindCheck(g, "x832 y228 w186 h22", "Leave the infinite at wave:", "PortalLeave"),
        BindNumber(g, "x1020 y228 w46 h22 Number Limit3 Center", "PortalLeaveWave", , 0),
        g.Add("Text", "x1076 y231 w166 h20 c" TINT.help, "Unchecked: never")]
    ui.skyTiers.Push(g.Add("Text", "x832 y300 w410 h20", "Tiers to open (none ticked = all):"))
    for i, tier in SKY_TIERS
        ui.skyTiers.Push(BindCheck(g, "x" (832 + Mod(i - 1, 5) * 80) " y" (324 + (i - 1) // 5 * 28) " w74 h22", "Tier " tier, ["SkyTiers", "T" tier]))
    ui.dungeonViews["Portal"].Push(ui.skyTiers*)

    ; --- Activities without options ---
    ui.noOptions := g.Add("Text", "x832 y112 w410 h20 c" TINT.help, "")
    ui.dungeonViews["Other"].Push(ui.noOptions)

    ShowDungeonView(ActivityView())
    AddSync(ShowActivityOptions)
}

BuildCardsTab(g) {
    SectionTitle(g, "x832 y108 w410 h20", "Card Priority (drag to sort, top = first pick)")
    sorter := NewSorter(g, "x832 y134 w285 h470", "CardPriority", (i, name) => Format("{:02d}. {}", i, CardTitle(name)), CardTooltip)
    g.Add("Button", "x1126 y134 w115 h32", "Move to Top").OnEvent("Click", (*) => SortToTop(sorter))
    g.Add("Button", "x1126 y174 w115 h32", "Reset Default").OnEvent("Click", (*) => ResetCards(sorter))
}

; Spawn setup of each map (Lib/MapSetups.ahk), saved with the preset: in
; presetN.ini ([Map.*] sections) by itself a moment after each change (like the other tabs), when
; switching map and when the macro closes. A change that is not valid yet
; (half-typed zone...) is kept as a draft of the map until it is fixed.
BuildMapsTab(g) {
    ; One line per map, sorted by name, a search above (user 29/12/2026: "il commence à être bien rempli").
    ; A map with several setups (Sky Island, Misty): its sorts in a list under the maps
    maps := MapLines(), names := [], lines := [], sortMap := 0       ; lines: the maps on screen; sortMap: whose sorts are listed
    for m in maps
        names.Push(m.name), lines.Push(m)

    SectionTitle(g, "x832 y108 w410 h20", "Spawn Setup per Map")
    searchBox := g.Add("Edit", "x832 y131 w150 h21 Background" COLOR_INPUT)
    SendMessage(0x1501, 1, StrPtr("Search a map..."), searchBox)          ; EM_SETCUEBANNER
    mapList := g.Add("ListBox", THEME_LINE_STYLE " x832 y156 w150 h190 Background" COLOR_INPUT, names)
    mapList.GetPos(, , , &tall)
    sortList := NewList(g, "x832 y322 w150 Hidden", [])
    status := g.Add("Text", "x992 y132 w250 h20 c" TINT.help, "")
    g.Add("Text", "x992 y158 w55 h20", "Camera:")
    modeList := NewList(g, "x1050 y154 w192", CAMERA_MODES)

    ; "Color in a zone"
    colorCtrls := []
    colorCtrls.Push(g.Add("Text", "x992 y188 w62 h20", "Zone:"))
    colorCtrls.Push(zone := g.Add("Edit", "x1056 y184 w186 h22 Background" COLOR_INPUT))
    colorCtrls.Push(g.Add("Text", "x992 y216 w62 h20", "Colors:"))
    colorCtrls.Push(colors := g.Add("Edit", "x1056 y212 w186 h22 Background" COLOR_INPUT))
    colorCtrls.Push(g.Add("Text", "x992 y244 w62 h20", "Variation:"))
    colorCtrls.Push(variation := g.Add("Edit", "x1056 y240 w50 h22 Number Background" COLOR_INPUT))
    colorCtrls.Push(pickBtn := g.Add("Button", "x1112 y239 w130 h24", "Pick in Roblox"))

    ; "Minimap arrow to the top": nothing to set, the arrow pointing to the top
    arrowCtrls := []
    arrowCtrls.Push(g.Add("Text", "x992 y188 w130 h70 c" TINT.help,
        "Nothing to capture: same arrow on every map."))
    arrowCtrls.Push(arrowPic := g.Add("Picture", "x1132 y184 w110 h78 Border"))
    SetBitsPicture(arrowPic, SubStr(MINIMAP_ARROW_PICS, 1, InStr(MINIMAP_ARROW_PICS, "|", , 2) - 1), 110, 78)

    help := g.Add("Text", "x992 y270 w250 h76 c" TINT.help, "")
    drafts := Map()                     ; map key -> fields not valid yet
    pendingKey := ""                    ; map whose change waits to be saved
    shown := ""                         ; fields as Show() filled them (not a change)
    g.Add("Text", "x832 y354 w300 h20", "Then the keys (or a wait in ms):")
    recordBtn := g.Add("Button", "x1132 y350 w110 h24", "Record Keys")
    recorder := ""                      ; KeyRecorder while recording
    recordKey := ""                     ; map being recorded
    keysEdit := g.Add("Edit", "x832 y376 w410 h176 Multi WantReturn VScroll Background" COLOR_INPUT)
    saveBtn := g.Add("Button", "x832 y560 w130 h28", "Save")
    resetBtn := g.Add("Button", "x970 y560 w130 h28", "Reset Default")
    testBtn := g.Add("Button", "x1108 y560 w134 h28", "Test Now")
    g.Add("Text", "x832 y594 w410 h28 c" TINT.help,
        "Saved by itself in the preset. Empty = normal spawn setup.")

    SelectedKey() {
        if !mapList.Value
            return ""
        m := lines[mapList.Value]
        return m.sorts.Length ? m.sorts[sortMap = m && sortList.Value ? sortList.Value : 1].key : m.key
    }
    ; The list of the sorts of the chosen map, or none
    ShowSorts(at := 1) {
        m := mapList.Value ? lines[mapList.Value] : 0
        if (m = sortMap && at = 1)
            return
        sortMap := m, sorted := IsObject(m) && m.sorts.Length, sortList.Delete()
        if sorted {
            for one in m.sorts
                sortList.Add([one.name])
            sortList.Choose(at)
        }
        mapList.Move(, , , sorted ? tall - 28 : tall)
        SetVisible(sortList, sorted)
    }
    ; Only the maps with these letters in their name (or in one of their sorts). None: all of them
    Search(*) {
        AutoSave()
        text := StrReplace(Trim(searchBox.Value), " "), had := mapList.Value ? lines[mapList.Value] : 0, found := [], at := 1
        for m in maps
            if (text = "" || InStr(StrReplace(m.name m.words, " "), text)) {
                found.Push(m)
                if (m = had)
                    at := found.Length
            }
        searchBox.SetFont(found.Length ? "cE6E8EE" : "cFF7A7A")
        if !found.Length
            return                      ; the list stays as it was
        lines := found, names := []
        for m in lines
            names.Push(m.name)
        mapList.Delete(), mapList.Add(names), mapList.Choose(at)
        if (lines[at] != had)
            ShowSorts(), Show()
    }
    ; The map (and its sort) of this key on screen
    SelectKey(key) {
        searchBox.Value := "", Search()
        for i, m in lines {
            if (m.key = key)
                mapList.Choose(i), ShowSorts()
            for j, one in m.sorts
                if (one.key = key)
                    mapList.Choose(i), ShowSorts(j)
        }
    }
    SelectedMode() => CAMERA_MODE_KEYS[modeList.Value ? modeList.Value : 1]
    Fields() => { mode: SelectedMode(), zone: zone.Value, colors: colors.Value,
                  variation: variation.Value, keys: keysEdit.Value }
    FieldsText(f) => f.mode "|" f.zone "|" f.colors "|" f.variation "|" StrReplace(f.keys, "`r")

    ; fields <- setup of the selected map (or its draft)
    Show(*) {
        if !(key := SelectedKey())
            return
        custom := IsCustomSetup(key)
        if drafts.Has(key) {
            f := drafts[key]
        } else {
            setup := custom ? CustomSetups()[key] : DefaultSetup(key)
            cam := setup.camera
            isColor := CameraMode(cam) = "color"
            f := { mode: CameraMode(cam), zone: isColor ? ZoneText(cam.region) : "",
                   colors: isColor ? ColorsText(cam.colors) : "",
                   variation: isColor ? cam.variation : MAP_PICK_VARIATION,
                   keys: StrReplace(KeyStepsText(setup.keys), "`n", "`r`n") }
        }
        for i, m in CAMERA_MODE_KEYS {
            if (m = f.mode)
                modeList.Choose(i)
        }
        zone.Value := f.zone, colors.Value := f.colors
        variation.Value := f.variation, keysEdit.Value := f.keys
        shown := FieldsText(Fields())
        status.Value := drafts.Has(key) ? "Not saved yet (see below)"
                      : custom ? "Changed in this tab (saved)"
                      : IsRiftKey(key) && !SPAWN_SETUPS.Has(key) ? "By itself: goes after the portal"
                      : SKY_SORTS.Has(key) ? "Same as Sky Island - All"
                      : SPAWN_SETUPS.Has(key) ? "Default setup" : "No setup (normal spawn setup)"
        ModeChanged()
        if drafts.Has(key)
            ShowError(ParseError(f))
    }
    ParseError(f) {
        try ParseSetup(f)
        catch as e
            return e.Message
        return ""
    }
    ShowError(msg) {
        help.SetFont("cFF7A7A")
        help.Value := "Not saved: " msg
    }
    ; a field changed: saved a moment later (one save for a few keystrokes)
    Changed(*) {
        if !(key := SelectedKey()) || FieldsText(Fields()) = shown
            return                      ; filled by Show(), not changed by the player
        pendingKey := key
        SetTimer(AutoSave, -MAPS_AUTOSAVE_MS)
    }
    ; saves the waiting change of pendingKey (the fields still show that map).
    ; false = not valid: kept as a draft
    AutoSave(*) {
        SetTimer(AutoSave, 0)
        if ((key := pendingKey) = "")
            return true
        pendingKey := ""
        f := Fields()
        try {
            setup := ParseSetup(f)
        } catch as e {
            drafts[key] := f
            if (key = SelectedKey()) {
                status.Value := "Not saved yet (see below)"
                ShowError(e.Message)
            }
            return false
        }
        if drafts.Has(key)
            drafts.Delete(key)
        SaveCustomSetup(key, setup)
        shown := FieldsText(f)
        if (key = SelectedKey()) {
            status.Value := "Changed in this tab (saved)"
            ModeChanged()
        }
        return true
    }
    MapChanged(*) {
        AutoSave()                      ; the fields still show the previous map
        ShowSorts()
        Show()
    }
    ModeChanged(*) {
        mode := SelectedMode()
        for ctrl in colorCtrls
            ctrl.Visible := mode = "color"
        for ctrl in arrowCtrls
            ctrl.Visible := mode = "arrow"
        help.Value := (mode = "color")
            ? "Turns left until the color is in the zone (x1,y1,x2,y2). Pick: click a color seen only at the right angle."
            : (mode = "arrow")
            ? "Turns the camera until the white arrow points to the top."
            : IsRiftKey(SelectedKey()) && !IsCustomSetup(SelectedKey()) ? "Enemies come out halfway. The normal setup, then a walk along the path, after the portal. Record Keys to use yours."
            : "Camera not turned: only the keys are played."
        help.SetFont("c" TINT.help)
    }
    ModeSwitched(*) {
        ModeChanged()
        Changed()
    }
    ; Save: now, with a message box when not valid
    Save(*) {
        if !(key := SelectedKey())
            return
        if ((msg := ParseError(Fields())) != "") {
            Popup(msg, "BeepBoop Macro - Maps", 0x30)
            return
        }
        pendingKey := key
        AutoSave()
        AddToLog(MapDisplayName(key) " spawn setup saved.")
    }
    Reset(*) {
        if !(key := SelectedKey())
            return
        if (IsCustomSetup(key) && Popup("Forget the changes of " MapDisplayName(key) " and use the default setup again?",
                                         "BeepBoop Macro - Maps", 0x21) != "OK")
            return
        SetTimer(AutoSave, 0), pendingKey := ""
        if drafts.Has(key)
            drafts.Delete(key)
        ResetCustomSetup(key)
        AddToLog(MapDisplayName(key) " spawn setup back to default.")
        Show()
    }
    Pick(*) {
        if !(p := PickRobloxPoint())
            return
        pad := MAP_ZONE_PICK_PAD
        zone.Value := Max(0, p.x - pad) ", " Max(0, p.y - pad) ", " Min(800, p.x + pad) ", " Min(600, p.y + pad)
        colors.Value := Format("0x{:06X}", p.color)
        variation.Value := MAP_PICK_VARIATION
        SafeWinActivate(ui.win)
        Changed()
    }
    ; Record Keys: the keys pressed in Roblox replace the key script
    Record(*) {
        if IsObject(recorder) {
            recorder.Stop()             ; -> Recorded()
            return
        }
        if !(key := SelectedKey())
            return
        if isRunning {
            Popup("Stop the macro first.", "BeepBoop Macro", 0x30)
            return
        }
        try camera := ParseSetup(Fields()).camera
        catch
            camera := ""
        if (Popup("Record the keys of " MapDisplayName(key) "?`n`nBe in the match, at the spawn, before the vote.`n"
                 . "The camera is set first. Clicks are not recorded.`n`nStop with Esc."
                 . (Trim(keysEdit.Value) != "" ? "`n`nThe old keys will be replaced." : ""),
                 "BeepBoop Macro - Maps", 0x21) != "OK")
            return
        if !PrepareKeyRecording(camera)
            return
        recordKey := key
        recordBtn.Text := "Stop (Esc)"
        help.SetFont("cFFD166")
        help.Value := "Recording " MapDisplayName(key) ": walk in Roblox. Esc to stop."
        AddToLog("Recording the keys of " MapDisplayName(key) " (Esc to stop)")
        recorder := KeyRecorder(Recorded)
    }
    Recorded(steps) {
        recorder := ""
        recordBtn.Text := "Record Keys"
        SafeWinActivate(ui.win)
        if (SelectedKey() != recordKey) {   ; another map was chosen meanwhile
            AutoSave()
            SelectKey(recordKey)
            Show()
        }
        ModeChanged()
        if (steps.Length = 0) {
            help.Value := "Nothing recorded (no key pressed while Roblox was in front). Keys not changed."
            AddToLog("Key recording: nothing recorded")
            return
        }
        keysEdit.Value := StrReplace(KeyStepsText(steps), "`n", "`r`n")
        Changed()
        ms := 0
        for step in steps
            ms += IsNumber(step) ? step : 0
        help.Value := "Recorded: " steps.Length " steps, " Round(ms / 1000, 1) " s. Saved in a moment. "
                    . "Test Now plays it."
        AddToLog("Key recording of " MapDisplayName(recordKey) ": " steps.Length " steps, " Round(ms / 1000, 1) " s")
    }
    Test(*) {
        if !(key := SelectedKey())
            return
        if (pendingKey = key)
            AutoSave()
        if drafts.Has(key) {
            Popup("This setup is not valid yet: " ParseError(drafts[key]), "BeepBoop Macro - Maps", 0x30)
            return
        }
        TestSpawnSetup(key)
    }

    mapList.OnEvent("Change", MapChanged)
    sortList.OnEvent("Change", MapChanged)
    searchBox.OnEvent("Change", Search)
    modeList.OnEvent("Change", ModeSwitched)
    for ctrl in [zone, colors, variation, keysEdit]
        ctrl.OnEvent("Change", Changed)
    OnExit((*) => (AutoSave(), 0))      ; a change typed just before closing
    saveBtn.OnEvent("Click", Save)
    resetBtn.OnEvent("Click", Reset)
    pickBtn.OnEvent("Click", Pick)
    testBtn.OnEvent("Click", Test)
    recordBtn.OnEvent("Click", Record)
    mapList.Choose(1)
    ShowSorts()
    Show()
    ; The setups belong to the preset: a change waiting to be saved goes to the
    ; old preset before a preset change / import (SwitchPreset), then the tab
    ; shows the setups of the new one (SyncGui)
    ; The fields are filled again only when the Maps tab is on screen: changing
    ; them on a hidden tab repaints their place over the tab in front (the help
    ; text over the Live Activity Log, like RefreshCardList / IsShown)
    ui.mapsFlush := AutoSave
    AddSync(PresetChanged)
    stale := false
    PresetChanged() {
        drafts.Clear()
        if (ui.tab.Text = "Maps")
            Show()
        else
            stale := true
    }
    ui.tab.OnEvent("Change", MapsTabOpened)
    MapsTabOpened(*) {
        if (stale && ui.tab.Text = "Maps") {
            stale := false
            Show()
        }
    }
}

; Two views (22/12/2026, user: too much on this tab): "General" = what everybody
; sets, "Image Tools" = only when the macro no longer recognises the game.
BuildSystemTab(g) {
    for view in [["General", "x832", "General"], ["Images", "x1041", "Image Tools"]]
        btn := g.Add("Button", view[2] " y106 w201 h26", view[3]), btn.OnEvent("Click", ShowSystemView.Bind(view[1])),
            ThemeButton(btn, "view", ThemeIsSystemView.Bind(view[1]))

    ; --- General ---
    ; "Send with" (21/12/2026, user): Webhook as before (nothing to set up), or
    ; Bot: same messages by a Discord bot + commands (Lib/Remote.ahk). Saved in
    ; discord.ini, not in the preset.
    general := ui.systemViews["General"]
    sendWith := NewList(g, "x921 y172 w116", ["Webhook", "Bot"])
    sendWith.Choose(BotMode() ? 2 : 1)
    sendWith.OnEvent("Change", (c, *) => (remote.mode := c.Text, ShowSystemView("General"),
                                          SaveRemoteSettings(), ApplyRemoteSettings(),
                                          AddToLog("Discord messages sent with: " c.Text)))
    test := g.Add("Button", "x1047 y171 w80 h26", "Test")
    test.OnEvent("Click", TestDiscordFromGui)
    more := g.Add("Button", "x832 y270 w245 h26", "Bot Setup && Auto Restart...")
    more.OnEvent("Click", (*) => ShowRemoteSettings())
    general.Push(
        SectionTitle(g, "x832 y148 w410 h20", "Discord"),
        g.Add("Text", "x832 y176 w85 h20", "Send with:"), sendWith, test,
        BindCheck(g, "x832 y238 w185 h22",  "Results && Alerts", "WebhookEnabled"),
        BindCheck(g, "x1024 y238 w185 h22", "Disconnect Alerts", "WebhookDisconnect"), more,
        SectionTitle(g, "x832 y318 w410 h20", "Auto-Chat"),
        BindCheck(g, "x832 y342 w125 h22", "At match start:", "SendChatEnabled"),
        BindText(g, "x961 y342 w280 h22", "SendChatText"),
        SectionTitle(g, "x832 y384 w410 h20", "Keybinds"))
    ui.systemViews["Webhook"].Push(                     ; Send with: Webhook only
        g.Add("Text", "x832 y210 w85 h20", "Webhook URL:"),
        BindText(g, "x921 y206 w320 h22 Password", "WebhookURL", true))
    ui.systemViews["Bot"].Push(                         ; Send with: Bot only
        g.Add("Text", "x832 y210 w410 h20 c" TINT.help, "Your bot sends the messages and reads your commands."))
    for k in [["Align", "x832", "x884", 408], ["Start", "x1026", "x1078", 408],
              ["Stop", "x832", "x884", 438], ["Pause", "x1026", "x1078", 438]] {
        action := k[1]
        label := g.Add("Text", k[2] " y" (k[4] + 4) " w50 h20", action ":")
        hk := g.Add("Hotkey", k[3] " y" k[4] " w120 h22", ConfigGet("Key" action))
        hk.OnEvent("Change", OnHotkeyControlChange.Bind(action))
        ui.hotkeys[action] := hk
        general.Push(label, hk)
    }
    AddSync(SyncHotkeyControls)
    second := g.Add("Button", "x832 y500 w245 h26", "Second Desktop (beta)...")      ; SecondDesktop.ahk
    second.OnEvent("Click", ShowSecondDesktop)
    several := g.Add("Button", "x1087 y500 w155 h26", "Several Accounts...")          ; AccountInside.ahk
    several.OnEvent("Click", ShowAccounts)
    general.Push(SectionTitle(g, "x832 y476 w410 h20", "More Desktops"), second, several)
    fpsBox := g.Add("CheckBox", "x832 y566 w195 h22", "30 FPS, less CPU (beta)")               ; FpsLimit.ahk
    fpsBox.Value := fpsLimit.on, fpsBox.OnEvent("Click", OnFpsBox)
    tintList := NewList(g, "x1041 y566 w201", ["Random (at each opening)", "Sky (blue)", "Lavender (purple)", "Peach (orange)", "Mint (green)"])
    tintList.Choose(TintLine(ChosenTint())), tintList.OnEvent("Change", OnThemeBox)
    general.Push(SectionTitle(g, "x832 y542 w195 h20", "Roblox"), fpsBox,
        g.Add("Text", "x832 y592 w195 h20 c" TINT.help, "Clicks missed? Turn it off."),
        SectionTitle(g, "x1041 y542 w201 h20", "Theme"), tintList)

    ; --- Image Tools ---
    images := ui.systemViews["Images"]
    Tool(options, text, fn) {
        btn := g.Add("Button", options, text)
        btn.OnEvent("Click", (*) => fn())
        images.Push(btn)
    }
    images.Push(
        g.Add("Text", "x832 y144 w410 h20 c" TINT.help, "Only if the macro no longer recognises the game."),
        SectionTitle(g, "x832 y176 w410 h20", "Detection"),
        g.Add("Text", "x832 y240 w70 h20", "Tolerance:"),
        BindNumber(g, "x905 y236 w70 h22", "FindTextTolerance", true),
        BindCheck(g, "x1000 y236 w240 h22", "Robust detection", "RobustDetection"),
        ; Robust Finds: pictures found only with Robust detection, kept to fix
        ; them for good later (Lib/Recapture.ahk)
        BindCheck(g, "x1000 y268 w240 h22", "Remember robust finds", "RememberRobust"),
        SectionTitle(g, "x832 y316 w410 h20", "Recapture a Picture"),
        g.Add("Text", "x832 y344 w50 h20", "Picture:"),
        g.Add("Text", "x832 y408 w410 h34 c" TINT.help,
            "Show the text in Roblox, click Add Variant, draw a box around it.`n"
            . "Gone too fast? Take a Snapshot first."))
    Tool("x832 y200 w201 h26", "Check Detection", CheckDetection)
    Tool("x1041 y200 w201 h26", "Snapshot", TakeSnapshot)
    Tool("x832 y266 w143 h26", "Robust Finds...", ShowRobustFinds)
    ; an Edit + a picker window instead of a dropdown: the dropdown list was hidden
    ; behind the (always on top) macro, and 300+ names need a search box anyway
    ui.recaptureName := g.Add("Edit", "x884 y340 w320 h22 Background" COLOR_INPUT, "AreasText")
    images.Push(ui.recaptureName)
    Tool("x1208 y339 w34 h24", "...", ShowPatternPicker)
    Tool("x832 y372 w132 h26", "Add Variant", () => RecapturePattern(Trim(ui.recaptureName.Value), "add"))
    Tool("x971 y372 w132 h26", "Replace", () => RecapturePattern(Trim(ui.recaptureName.Value), "replace"))
    Tool("x1110 y372 w132 h26", "FindText Tool", () => FindText().Gui("Show"))

    ShowSystemView("General")
}

; Colors of the windows and the logo (Look.ahk). Line of the box <-> theme
TintLine(name) {
    for i, one in THEME_LINES
        if (one = name)
            return i
    return 1
}

; At once, a match going on too: only colors (user 29/12/2026: before, the whole macro opened again)
OnThemeBox(ctrl, *) {
    if ((name := THEME_LINES[ctrl.Value]) = ChosenTint())
        return
    IniWrite(name, LOOK_INI, "Window", "Theme")
    EnvSet("BEEPBOOP_THEME", "")
    if (name = "Random") {                       ; another one than now, kept for what opens from here (PickTint)
        others := []
        for one in TINTS
            if (one != TINT_NAME)
                others.Push(one)
        EnvSet("BEEPBOOP_THEME", name := others[Random(1, others.Length)])
    }
    ChangeTheme(name)
    WriteWatchdogState(Map("Theme", TINT_NAME))              ; the Accounts window follows (TakeTint, DesktopWindow.ahk)
    AddToLog("Theme: " name)
}

; The colors of the macro window, changed in place. Each text and box is asked its colors, as
; Windows does before it paints one: those of the old theme become the same ones of the new
ChangeTheme(name) {
    global THEME
    static icons := Map()                                    ; loaded once each
    if (name = TINT_NAME)
        return
    roles := Map(), next := []
    for role, hex in TINT.OwnProps()                         ; no color is twice in a theme
        roles[ColorRef(hex)] := role
    dc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    for , ctrl in ui.win {
        if !(ctrl.Type = "Text" || ctrl.Type = "Edit" || ctrl.Type = "ListBox")
            continue
        DllCall("SetTextColor", "Ptr", dc, "UInt", 0xFFFFFF), DllCall("SetBkColor", "Ptr", dc, "UInt", 0xFFFFFF)
        SendMessage(ctrl.Type = "Text" ? 0x138 : ctrl.Type = "Edit" ? 0x133 : 0x134, dc, ctrl.Hwnd, ui.win.Hwnd)      ; WM_CTLCOLOR...
        ink := roles.Get(DllCall("GetTextColor", "Ptr", dc, "UInt"), ""), back := roles.Get(DllCall("GetBkColor", "Ptr", dc, "UInt"), "")
        if (back = "bg" || back = "panel")                   ; nothing of its own: what is behind it
            back := ""
        if (ink != "" || back != "")
            next.Push([ctrl, ink, back])
    }
    DllCall("DeleteDC", "Ptr", dc)
    was := THEME, SetTint(name), THEME := ThemeColors(), PopupColors()
    ui.win.BackColor := COLOR_BG
    ui.tab.Opt("+Background0x" TINT.panel), ui.border.Opt("+Background" COLOR_BG)
    for one in next {
        if (one[2] != "")
            one[1].SetFont("c" TINT.%one[2]%)
        if (one[3] != "")
            one[1].Opt("+Background0x" TINT.%one[3]%)
    }
    for , t in themed
        for role in ["bg", "panel", "foot"]
            if (t.behind = was.%role%) {
                t.behind := THEME.%role%
                break
            }
    if (ui.logo && (picture := LogoBitmap(LogoFile("png"), LOGO_AREA[1], LOGO_AREA[2], LOGO_SIZE, COLOR_BAR)))
        ui.logo.Value := "HBITMAP:" picture
    try {
        TraySetIcon(LogoFile("ico"))
        for big in [0, 1] {                                  ; WM_SETICON: title and taskbar
            if !icons.Has(name big)
                icons[name big] := LoadPicture(LogoFile("ico"), "Icon1 w" (big ? 32 : 16), &kind)
            SendMessage(0x80, big, icons[name big], ui.win.Hwnd)
        }
    }
    DllCall("RedrawWindow", "Ptr", ui.win.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x485)      ; all of it, frames too
}

ShowSystemView(name, *) {
    ui.systemView := name, ThemeRedraw("view")
    for viewName, controls in ui.systemViews {
        shown := viewName = name || (name = "General" && viewName = (BotMode() ? "Bot" : "Webhook"))
        for ctrl in controls
            SetVisible(ctrl, shown)
    }
}

; ==============================================================================
; Small layout helpers
; ==============================================================================
SectionTitle(g, options, text) {
    SetFont(g, "s10 Bold cE6E8EE")
    ctrl := g.Add("Text", options, text)
    SetFont(g)
    return ctrl
}

GuiRegion(left, top, right, bottom) {
    return Format("0-0 {5}-0 {5}-{6} 0-{6} 0-0   {1}-{2} {3}-{2} {3}-{4} {1}-{4} {1}-{2}",
                  left, top, right, bottom, GUI_W, GUI_H)
}

; ==============================================================================
; Bindings: control <-> AppConfig (path: see ConfigGet in Settings.ahk)
; ==============================================================================
AddSync(fn) {
    ui.syncers.Push(fn)
    fn()
}

; Refreshes every control from AppConfig (after loading / importing a preset)
SyncGui() {
    for fn in ui.syncers
        fn()
    SetStatus("Ready (" PresetLabel() ")")
}

BindCheck(g, options, label, path) {
    ctrl := g.Add("CheckBox", options, label)
    ctrl.OnEvent("Click", (c, *) => (ConfigSet(path, c.Value = 1), QueueSave()))
    AddSync(() => ctrl.Value := ConfigGet(path) ? 1 : 0)
    return ctrl
}

BindList(g, options, items, path, asInteger := false) {
    ctrl := NewList(g, options, items)
    ctrl.OnEvent("Change", (c, *) => (ConfigSet(path, asInteger ? Integer(c.Text) : c.Text), QueueSave()))
    AddSync(() => ChooseText(ctrl, items, ConfigGet(path)))
    return ctrl
}

; One place of the Upgrade Priority Order. A slot chosen twice left another one out: never upgraded (28/12/2026)
BindOrder(g, options, at) {
    static lists := Map()
    lists[at] := BindList(g, options, ["1", "2", "3", "4", "5", "6"], ["UpgradeOrder", at], true)
    lists[at].OnEvent("Change", (c, *) => (AppConfig.UpgradeOrder := OrderWith(AppConfig.UpgradeOrder, at, Integer(c.Text), c.before), ShowOrder(lists)))
    AddSync(() => ShowOrder(lists))
}

ShowOrder(lists) {
    for at, ctrl in lists
        ctrl.before := AppConfig.UpgradeOrder[at], ctrl.Choose(ctrl.before)
}

; slot is now at that place: the place that had it takes the one that was here (before),
; then a slot still there twice (older presets) leaves its second place to a missing one
OrderWith(order, at, slot, before) {
    order := order.Clone(), order[at] := slot, there := Map(slot, at), again := []
    for i, s in order
        if (i != at && s = slot) {
            order[i] := before
            break
        }
    for i, s in order
        if (i != at)
            there.Has(s) ? again.Push(i) : there[s] := i
    loop 6
        if (!there.Has(A_Index) && again.Length)
            order[again.RemoveAt(1)] := A_Index
    return order
}

; empty: value of an empty box ("" = the last number is kept)
BindNumber(g, options, path, isFloat := false, empty := "") {
    ctrl := g.Add("Edit", options " Background" COLOR_INPUT)
    ctrl.OnEvent("Change", (c, *) => OnNumberChange(c, path, isFloat, empty))
    AddSync(() => ctrl.Value := FormatNumber(ConfigGet(path)))
    return ctrl
}

OnNumberChange(ctrl, path, isFloat, empty := "") {
    value := (ctrl.Value = "") ? empty : ctrl.Value
    if !(isFloat ? IsNumber(value) : IsInteger(value))
        return   ; ignore "-" or "" while typing
    ConfigSet(path, isFloat ? Float(value) : Integer(value))
    QueueSave()
}

; trimSpaces: never name it "trim", it would hide the built-in Trim() (AHK names
; are case-insensitive): "Integer has no method named Call" on every key typed.
BindText(g, options, path, trimSpaces := false) {
    ctrl := g.Add("Edit", options " Background" COLOR_INPUT)
    ctrl.OnEvent("Change", (c, *) => (ConfigSet(path, trimSpaces ? Trim(c.Value) : c.Value), QueueSave()))
    AddSync(() => ctrl.Value := ConfigGet(path))
    return ctrl
}

; Selects the item equal to value (by text). Returns false if not in the list.
ChooseText(ctrl, items, value) {
    for i, item in items {
        if (String(item) = String(value)) {
            ctrl.Choose(i)
            return true
        }
    }
    return false
}

FormatNumber(value) {
    if IsInteger(value)
        return String(value)
    return RTrim(RTrim(Format("{:.4f}", value), "0"), ".")
}

; ==============================================================================
; Activity picker: category / activity / stage dropdowns bound to one setting
; ==============================================================================
; dungeonView: "" = always shown, "General" = only in that Activity tab view
AddActivityPicker(g, y, catX, catW, subX, subW, path, dungeonView := "") {
    picker := {
        category: NewList(g, "x" catX " y" y " w" catW, ACTIVITY_CATEGORIES),
        activity: NewList(g, "x" subX " y" y " w" subW, ["Dungeon"]),
        stage: NewList(g, "x1191 y" y " w50", ["All"]),
        subX: subX, narrowW: subW, wideW: subW + 54,
        items: [], hasActivity: false, hasStage: false,
        path: path, dungeonView: dungeonView
    }
    SendMessage(0x160, 230, 0, picker.activity)       ; CB_SETDROPPEDWIDTH: the open list shows the long names whole
    picker.category.OnEvent("Change", (*) => (FillActivityPicker(picker), SaveActivityPicker(picker)))
    picker.activity.OnEvent("Change", (*) => (FillStagePicker(picker, picker.stage.Text), SaveActivityPicker(picker)))
    picker.stage.OnEvent("Change", (*) => SaveActivityPicker(picker))
    ui.pickers.Push(picker)
    AddSync(() => ShowActivityInPicker(picker))
    return picker
}

ShowActivityInPicker(picker) {
    parsed := ParseActivityName(ConfigGet(picker.path))
    if !ChooseText(picker.category, ACTIVITY_CATEGORIES, parsed.category)
        picker.category.Choose(1)
    FillActivityPicker(picker, parsed.activity, parsed.stage)
}

; Fills the activity / stage lists for the selected category
FillActivityPicker(picker, activity := "", stage := "") {
    category := picker.category.Text
    picker.items := ActivitiesOf(category)
    picker.activity.Delete()
    FillList(picker.activity, picker.items)
    if !ChooseText(picker.activity, picker.items, activity)
        picker.activity.Choose(1)

    FillStagePicker(picker, stage)
}

; The stages of the activity chosen (some raids have only one: no list)
FillStagePicker(picker, stage := "") {
    stages := StageChoicesOf(picker.category.Text, picker.activity.Text)
    picker.hasStage := IsObject(stages)
    picker.hasActivity := picker.items.Length > 1
    if picker.hasActivity
        picker.activity.Move(picker.subX, , picker.hasStage ? picker.narrowW : picker.wideW)
    if picker.hasStage {
        picker.stage.Delete()
        FillList(picker.stage, stages)
        picker.stage.Move(picker.hasActivity ? picker.subX + picker.narrowW + 4 : picker.subX)
        if !ChooseText(picker.stage, stages, stage)
            picker.stage.Choose(1)
    }
    ApplyPickerVisibility(picker)
}

; Shows only the dropdowns that are needed (changes nothing if already right)
ApplyPickerVisibility(picker) {
    shown := (picker.dungeonView = "" || picker.dungeonView = ui.dungeonView)
        && !(picker.dungeonView = "Portal" && AppConfig.PortalUsual)
    SetVisible(picker.category, shown)
    SetVisible(picker.activity, shown && picker.hasActivity)
    SetVisible(picker.stage, shown && picker.hasStage)
}

; Really on screen: ctrl.Visible stays 1 for a control of a tab that is not
; shown, and Redraw() on such a control erases its rectangle in the shown tab
IsShown(ctrl) => DllCall("IsWindowVisible", "Ptr", ctrl.Hwnd)

SetVisible(ctrl, visible) {
    if (ctrl.Visible != visible)
        ctrl.Visible := visible
}

SaveActivityPicker(picker) {
    ConfigSet(picker.path, BuildActivityName(picker.category.Text, picker.activity.Text, picker.stage.Text))
    QueueSave()
    if (picker.path = "PortalNoneMap")
        ShowPortalLeave()
}

; After a tab switch: no refill (that made the dropdowns vanish until hovered),
; only the visibility check and a repaint
RefreshActivityPickers() {
    for picker in ui.pickers {
        ApplyPickerVisibility(picker)
        for ctrl in [picker.category, picker.activity, picker.stage] {
            if IsShown(ctrl)                ; not ctrl.Visible: see IsShown
                ctrl.Redraw()
        }
    }
}

ShowLogTab() {
    if (ui.tab && ui.tab.Value != 1) {
        ui.tab.Choose(1), ThemeRedraw("tab")
        RefreshActivityPickers()
    }
}

; ==============================================================================
; Activity tab views / shop / cards
; ==============================================================================
; View of the Activity tab for the main activity
ActivityView() {
    return AppConfig.Mode = "Dungeon" ? ui.dungeonPage
        : AppConfig.Mode = STADIUM_SURVIVAL ? "Survival"          ; Stadium options + Survival ones
        : AppConfig.Mode = STADIUM_CLIMB ? "Climb"                ; Stadium options + Climb ones
        : IsStadiumMode(AppConfig.Mode) ? "Stadium"
        : PORTALS.Has(AppConfig.Mode) ? "Portal"
        : PlayItemsOf(AppConfig.Mode).Length ? "Play" : "Other"
}

; Play options view <- the stages of the main activity (rows not needed: hidden)
FillPlayView() {
    items := PlayItemsOf(AppConfig.Mode)
    ui.playTitle.Text := "Play Options: " RegExReplace(AppConfig.Mode, " Legend Stage [-\d]+$", " Legend Stages")
    for i, row in ui.playRows {
        has := i <= items.Length
        row.item := has ? items[i][1] : ""
        if has {
            row.label.Text := items[i][2]
            row.mm.Value := PlayMatchmaking(row.item) ? 1 : 0
            row.replay.Value := PlayReplay(row.item) ? 1 : 0
        }
        for ctrl in [row.label, row.mm, row.replay]
            SetVisible(ctrl, has)
    }
    infinite := RegExMatch(AppConfig.Mode, " Infinite$") > 0
    for ctrl in ui.playLeave
        SetVisible(ctrl, infinite)
    ui.playHelp.Move(, 254 + Max(0, items.Length - 3) * 30)
    ui.playHelp.Text := "Find Match: with other players. Off: solo.`n"
        . "Replay: plays again right away. Off: back to the lobby first."
        . (infinite ? "`nLeave at wave: then the infinite starts again. For quests: always wave 40." : "")
        . (InStr(AppConfig.Mode, "Legend Stage 1-2-3") ? "`nStage All: back to the lobby after each match (no Replay)." : "")
}

PlayOptionClick(row, kind, ctrl, *) {
    if (row.item = "")
        return
    AppConfig.%kind%[row.item] := (ctrl.Value = 1)
    QueueSave()
}

; The main activity or the preset may have changed: only when the tab is on
; screen (changing a hidden tab's controls repaints over the one in front)
ShowActivityOptions() {
    if (ui.tab && ui.tab.Text = "Activity")
        ShowDungeonView(ActivityView())
}

ShowDungeonView(name, *) {
    ; another view: some 60 controls hidden and 60 shown. Play: its rows change too
    if (name != ui.dungeonView || name = "Play")
        DrawOnce(SetDungeonView.Bind(name))
    else
        SetDungeonView(name)
}

; Many controls of the tab in front changed at once: Windows draws the tab once,
; at the end, and not after each of them (seen as slow over Remote Desktop)
DrawOnce(change) {
    box := DllCall("GetParent", "Ptr", ui.noOptions.Hwnd, "Ptr")       ; what holds the controls of all the tabs
    if !DllCall("IsWindowVisible", "Ptr", box)                         ; minimized, or being built
        return change()
    DllCall("SendMessageW", "Ptr", box, "UInt", 0x000B, "Ptr", 0, "Ptr", 0)            ; WM_SETREDRAW off
    try change()
    finally {
        DllCall("SendMessageW", "Ptr", box, "UInt", 0x000B, "Ptr", 1, "Ptr", 0)
        ; the tab first: just clicked, it was still to be drawn, and its background went over the
        ; options (26/12/2026: nothing in the Activity tab for an infinite)
        DllCall("RedrawWindow", "Ptr", ui.tab.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105) ; invalidate, erase, now
        DllCall("RedrawWindow", "Ptr", box, "Ptr", 0, "Ptr", 0, "UInt", 0x185)         ; invalidate, erase, children, now
    }
}

SetDungeonView(name) {
    ui.dungeonView := name
    isDungeon := (name != "Stadium" && name != "Survival" && name != "Climb" && name != "Portal" && name != "Other" && name != "Play")
    if isDungeon
        ui.dungeonPage := name, ThemeRedraw("view")
    if (ui.noOptions && ui.noOptions.Text != (none := "No options for " AppConfig.Mode "."))
        ui.noOptions.Text := none
    for viewName, controls in ui.dungeonViews {
        shown := viewName = "Buttons" ? isDungeon : (viewName = name || (viewName = "Stadium" && (name = "Survival" || name = "Climb")))
        for ctrl in controls
            SetVisible(ctrl, shown)
    }
    if (name = "Play")
        FillPlayView()
    if (name = "Portal") {
        ui.portalTitle.Text := AppConfig.Mode, usual := PORTALS[AppConfig.Mode].fallback
        ui.portalUsual.Text := (AppConfig.Mode = "Deception Portal") ? "Play " usual " (no infinite gives this portal)" : "Play the " (InStr(usual, " Infinite") ? "infinite" : "activity") " that gives it (" RegExReplace(usual, " Infinite$") ")"
    }
    SetVisible(ui.portalOther, name = "Portal" && !AppConfig.PortalUsual)
    ShowPortalLeave()
    for ctrl in ui.skyTiers
        SetVisible(ctrl, name = "Portal" && AppConfig.Mode = "Sky Portal")
    for picker in ui.pickers
        ApplyPickerVisibility(picker)
}

; Portal view: the wave to leave at, only when an infinite is played with no portal left
ShowPortalLeave() {
    shown := ui.dungeonView = "Portal" && PORTALS.Has(AppConfig.Mode) && RegExMatch(PortalInstead(AppConfig.Mode), " Infinite$")
    for ctrl in ui.portalLeave
        SetVisible(ctrl, shown ? true : false)
}

; ==============================================================================
; Lists to sort with the mouse (Cards tab, rooms of the dungeon)
; ==============================================================================
; order: the list of names in AppConfig, first = wanted first; text(i, name): its line, tip(name): its tooltip; ticks: the names that are on
; (AppConfig too): a box is drawn in front of each line (ThemeLines)
NewSorter(g, options, order, text, tip, ticks := "") {
    list := g.Add("ListBox", THEME_LINE_STYLE " " options " Background" COLOR_INPUT (ticks = "" ? "" : " +0x100"))      ; LBS_NOINTEGRALHEIGHT: its lines are higher
    ui.sorters[list.Hwnd] := sorter := { list: list, order: order, text: text, tip: tip, ticks: ticks }
    if (ticks != "")
        list.ticks := (line) => ConfigGet([ticks, ConfigGet(order)[line]]), list.tall := 22
    AddSync(() => RefreshSorter(sorter))
    return sorter
}

RefreshSorter(sorter, selected := 0) {
    list := sorter.list, lines := []
    for i, name in ConfigGet(sorter.order)
        lines.Push(sorter.text.Call(i, name))
    top := SendMessage(0x018E, 0, 0, list.Hwnd)      ; LB_GETTOPINDEX: keep the scroll
    ; Redraw only when the list is on screen (IsShown): Redraw() repaints the
    ; list's rectangle in the parent, even when its tab is not shown, and that
    ; erased the Main tab's log after a preset change (SyncGui, 09/12/2026)
    shown := IsShown(list)
    if shown
        SendMessage(0x000B, 0, 0, list.Hwnd)         ; WM_SETREDRAW off
    list.Delete()
    list.Add(lines)
    SendMessage(0x0197, top, 0, list.Hwnd)           ; LB_SETTOPINDEX
    if shown
        SendMessage(0x000B, 1, 0, list.Hwnd)
    if selected
        list.Choose(selected)
    if shown
        list.Redraw()
}

; The line at this place of the list, 0 = none
SorterLine(sorter, x, y) {
    r := SendMessage(0x01A9, 0, (y << 16) | (x & 0xFFFF), sorter.list.Hwnd)      ; LB_ITEMFROMPOINT
    return (r >> 16) || (r & 0xFFFF) >= ConfigGet(sorter.order).Length ? 0 : (r & 0xFFFF) + 1
}

; Press a line and slide it up or down. It moves with the mouse; above / below
; the list, the list scrolls. Saved when the button is released. On its box: on
; or off. (The list's own click handling is skipped: it would capture the mouse
; and scroll by itself.)
OnSortDown(wParam, lParam, msg, hwnd) {
    if (!ui.win || !(sorter := ui.sorters.Get(hwnd, 0)))
        return
    if !(at := SorterLine(sorter, x := lParam & 0xFFFF, (lParam >> 16) & 0xFFFF))
        return 0
    sorter.list.Focus()
    sorter.list.Choose(at)
    if (sorter.ticks != "" && x < 26) {
        path := [sorter.ticks, ConfigGet(sorter.order)[at]]
        ConfigSet(path, !ConfigGet(path)), QueueSave(), sorter.list.Redraw()
        return 0
    }
    ui.sortDrag := { sorter: sorter, at: at, moved: false }
    SetTimer(SortDragTick, 40)
    if A_IsPaused
        UiLater(SortDragTick, 40)
    return 0
}

SortDragTick() {
    drag := ui.sortDrag, names := drag ? ConfigGet(drag.sorter.order) : []
    if !ui.win || !drag || drag.at > names.Length {
        SetTimer(SortDragTick, 0), ui.sortDrag := 0
        return
    }
    if !GetKeyState("LButton", "P") {                       ; released: the line stays where it is
        SetTimer(SortDragTick, 0)
        if drag.moved
            QueueSave()
        ui.sortDrag := 0
        return
    }
    list := drag.sorter.list
    pt := Buffer(8)
    DllCall("GetCursorPos", "Ptr", pt)
    DllCall("ScreenToClient", "Ptr", list.Hwnd, "Ptr", pt)
    y := NumGet(pt, 4, "Int")
    rc := Buffer(16)
    DllCall("GetClientRect", "Ptr", list.Hwnd, "Ptr", rc)
    h := NumGet(rc, 12, "Int")
    itemH := Max(SendMessage(0x01A1, 0, 0, list.Hwnd), 1)   ; LB_GETITEMHEIGHT
    top := SendMessage(0x018E, 0, 0, list.Hwnd)             ; LB_GETTOPINDEX (0 = first)
    visible := Max(h // itemH, 1)
    if (y < 0) {                                            ; above the list: scroll up
        top := Max(top - 1, 0)
        SendMessage(0x0197, top, 0, list.Hwnd)
        target := top + 1
    } else if (y >= h) {                                    ; below the list: scroll down
        top := Min(top + 1, Max(names.Length - visible, 0))
        SendMessage(0x0197, top, 0, list.Hwnd)
        target := top + visible
    } else {
        target := top + y // itemH + 1
    }
    target := Min(Max(target, 1), names.Length)
    if (target != drag.at) {
        names.InsertAt(target, names.RemoveAt(drag.at))
        drag.at := target, drag.moved := true
        RefreshSorter(drag.sorter, target)
    }
    if A_IsPaused
        UiLater(SortDragTick, 40)
}

SortToTop(sorter) {
    names := ConfigGet(sorter.order), at := sorter.list.Value
    if (at <= 0 || at > names.Length)
        return
    names.InsertAt(1, names.RemoveAt(at))
    RefreshSorter(sorter, 1)
    QueueSave()
}

ResetCards(sorter) {
    AppConfig.CardPriority := KnownCards([])
    RefreshSorter(sorter)
    QueueSave()
}

ResetRooms(sorter) {
    usual := DefaultConfig(), AppConfig.DungeonOrder := usual.DungeonOrder, AppConfig.DungeonRooms := usual.DungeonRooms
    RefreshSorter(sorter)
    QueueSave()
}

; ==============================================================================
; Presets & hotkeys
; ==============================================================================
SwitchPreset(presetNum, flush := true) {
    if flush
        FlushPresetSaves()
    party := PartyOptions()
    LoadPreset(presetNum)
    if (PartyOptions() != party)
        PartyForget()                   ; Party.ahk
    playlist.discord := 0               ; DiscordPrefs (Webhook.ahk)
    RefreshPresetList()
    SyncGui()
    BindAllHotkeys()
    AddToLog("Loaded " PresetLabel() (PresetTeam() ? " (" AppConfig.InGameTeam ")" : "") (AppConfig.PartyRole = "Off" ? "" : ", party " StrLower(AppConfig.PartyRole)) ".")
}

; Preset dropdown <- the preset files (PresetNumbers) by name, the current one chosen
RefreshPresetList() {
    if !ui.presetList
        return
    ui.presetNumbers := PresetNumbers()
    names := []
    for n in ui.presetNumbers
        names.Push(PresetLabel(n))
    ui.presetList.Delete()
    FillList(ui.presetList, names)
    for i, n in ui.presetNumbers {
        if (n = AppConfig.ActivePreset)
            ui.presetList.Choose(i)
    }
}

; "•••" button: the preset menu, opened under the button
ShowPresetMenu(*) {
    m := Menu()
    m.Add("New preset...", (*) => NewPresetFromGui(false))
    m.Add("Duplicate", (*) => NewPresetFromGui(true))
    m.Add("Rename...", (*) => RenamePresetFromGui())
    m.Add("Delete", (*) => DeletePresetFromGui())
    m.Add()
    m.Add("Copy code", CopyPresetCode)                   ; PresetCode.ahk
    m.Add("Paste code...", PastePresetCode)
    m.Add()
    m.Add("Export...", ExportPresetFromGui)
    m.Add("Import...", ImportPresetFromGui)
    if (PresetNumbers().Length <= 1)
        m.Disable("Delete")
    ui.presetMenuBtn.GetPos(&x, &y, &w, &h)
    ShowMenuLeftOf(m, x + w, y + h)
}

; A menu whose top right corner is at x, y of the macro window. Menu.Show() opens it to the right:
; it went out of the window, and "Macro Only" of the Accounts window (DesktopWindow.ahk) showed a
; piece of it only (user 29/12/2026)
; The menu is kept until the next one: the choice comes just after it closed, and was lost when the
; menu was already gone ("New preset..." did nothing the first time, user 29/12/2026)
ShowMenuLeftOf(m, x, y) {
    static kept := 0
    if !WinThere(ui.win)
        return
    kept := m
    pt := Buffer(8), NumPut("Int", x, "Int", y, pt)
    DllCall("ClientToScreen", "Ptr", ui.win.Hwnd, "Ptr", pt)
    ; the match waits while a menu is open: one forgotten is closed
    late := isRunning ? DllCall("SetTimer", "Ptr", 0, "Ptr", 0, "UInt", MENU_OPEN_MAX, "Ptr", EndMenuCallback(), "Ptr") : 0
    DllCall("TrackPopupMenuEx", "Ptr", m.Handle, "UInt", 0x8, "Int", NumGet(pt, 0, "Int"), "Int", NumGet(pt, 4, "Int"),
        "Ptr", A_ScriptHwnd, "Ptr", 0)          ; 0x8: TPM_RIGHTALIGN; the choice goes to the script's window, as with Menu.Show()
    if late
        DllCall("KillTimer", "Ptr", 0, "Ptr", late)
}

global MENU_OPEN_MAX := 20000          ; ms a menu stays open during a match
EndMenuCallback() {
    static cb := CallbackCreate((hwnd, msg, id, now) => (DllCall("KillTimer", "Ptr", 0, "Ptr", id), DllCall("EndMenu")), , 4)
    return cb
}

; The open list of the presets is wider than its box: its right edge under the one of the box
; (it went out of the window, as the menu above)
PresetListOpened(ctrl, *) {
    info := Buffer(40 + 3 * A_PtrSize, 0), NumPut("UInt", info.Size, info), rc := Buffer(16, 0), box := Buffer(16, 0)
    if !DllCall("GetComboBoxInfo", "Ptr", ctrl.Hwnd, "Ptr", info)
        return
    list := NumGet(info, 40 + 2 * A_PtrSize, "Ptr")
    DllCall("GetWindowRect", "Ptr", list, "Ptr", rc), DllCall("GetWindowRect", "Ptr", ctrl.Hwnd, "Ptr", box)
    DllCall("SetWindowPos", "Ptr", list, "Ptr", 0, "Int", NumGet(box, 8, "Int") - (NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")),
        "Int", NumGet(rc, 4, "Int"), "Int", 0, "Int", 0, "UInt", 0x15)          ; same size, same order, not active
}

; Asks a preset name (one line). "" = cancelled
AskPresetName(title, prompt, suggested) {
    r := AskText(prompt, "BeepBoop Macro - " title, suggested)          ; dark pop-up (Lib/Popup.ahk)
    return (r.Result = "OK") ? CleanPresetName(r.Value) : ""
}

; New preset: default settings, or a copy of the current one (Duplicate)
NewPresetFromGui(copy) {
    if isRunning {
        Popup("Stop the macro first.", "BeepBoop Macro - Presets", 0x30)
        return
    }
    numbers := PresetNumbers()
    suggested := copy ? SubStr(PresetLabel() " (copy)", 1, PRESET_NAME_MAX) : "Preset " (numbers[numbers.Length] + 1)
    name := AskPresetName(copy ? "Duplicate" : "New preset",
        copy ? "Name of the copy of " PresetLabel() ":" : "Name of the new preset (default settings):", suggested)
    if (name = "")
        return
    FlushPresetSaves()
    from := PresetLabel(), discord := Map()
    for key in ["WebhookURL", "WebhookEnabled", "WebhookDisconnect"]       ; a new preset keeps sending to Discord (user 30/12/2026)
        discord[key] := AppConfig.%key%
    n := AddPreset(copy)
    SwitchPreset(n, false)
    AppConfig.PresetName := name
    for key, value in discord
        AppConfig.%key% := value
    SavePreset(), SyncGui()
    RefreshPresetList()
    SetStatus("Ready (" name ")")
    AddToLog("Preset " Chr(34) name Chr(34) " added" (copy ? " (copy of " from ")." : "."))
}

RenamePresetFromGui() {
    old := PresetLabel(), n := AppConfig.ActivePreset
    name := AskPresetName("Rename", "New name of " old ":", old)
    if (name = "" || name == old || n != AppConfig.ActivePreset)      ; changed meanwhile (!preset on Discord)
        return
    AppConfig.PresetName := name
    FlushPresetSaves()
    RefreshPresetList()
    SetStatus("Ready (" name ")")
    AddToLog("Preset " Chr(34) old Chr(34) " renamed " Chr(34) name Chr(34) ".")
}

; Deletes the current preset (its file goes to the Recycle Bin)
DeletePresetFromGui() {
    if isRunning {
        Popup("Stop the macro first.", "BeepBoop Macro - Presets", 0x30)
        return
    }
    n := AppConfig.ActivePreset, name := PresetLabel()
    if (PresetNumbers().Length <= 1) {
        Popup("This is the only preset: it cannot be deleted.", "BeepBoop Macro - Presets", 0x30)
        return
    }
    if (Popup("Delete " Chr(34) name Chr(34) "?`n`nIts settings and map setups go to the Recycle Bin.",
               "BeepBoop Macro - Presets", 0x31) != "OK")
        return
    FlushPresetSaves()
    try {
        next := DeletePreset(n)
    } catch as e {
        Popup("Delete failed: " e.Message, "BeepBoop Macro - Presets", 0x30)
        return
    }
    PlaylistForget(n)                   ; Playlist.ahk
    SwitchPreset(next, false)           ; no save: it would write the deleted preset again
    AddToLog("Preset " Chr(34) name Chr(34) " deleted (Recycle Bin).")
}

; Writes now what waits to be saved in the current preset (settings, Maps tab)
FlushPresetSaves() {
    SetTimer(SavePreset, 0)
    SavePreset()
    if ui.HasOwnProp("mapsFlush")
        ui.mapsFlush.Call()
}

; Export: the current preset (settings + map setups, not the webhook) saved
; as a file to share (Settings.ahk, ExportPresetFile)
ExportPresetFromGui(*) {
    n := AppConfig.ActivePreset, name := PresetLabel()
    fileName := Trim(RegExReplace(name, '[\\/:*?"<>|]', " "))
    file := FileSelect("S16", A_MyDocuments "\BeepBoop " (InStr(fileName, "Preset") ? "" : "Preset ") fileName ".ini",
                       "Export " name, "BeepBoop preset (*.ini)")
    if (file = "")
        return
    SplitPath(file, , , &ext)
    if (ext = "")
        file .= ".ini"
    for p in PresetNumbers() {
        if (file = PresetPath(p)) {
            Popup("This is the file of " PresetLabel(p) ": choose another place (Documents, Desktop...).", "BeepBoop Macro - Export", 0x30)
            return
        }
    }
    FlushPresetSaves()
    try {
        ExportPresetFile(file, n)
    } catch as e {
        Popup("Export failed: " e.Message, "BeepBoop Macro - Export", 0x30)
        return
    }
    AddToLog(name " exported to " file ".")
    Popup(name " is saved in:`n" file "`n`nSend this file to share it.`nNot inside: Discord webhook, in-game team, party.", "BeepBoop Macro - Export", 0x40)
}

; Import: a preset file replaces the current preset. The webhook URL of this
; preset is kept (the one of the file, if any, is ignored).
ImportPresetFromGui(*) {
    n := AppConfig.ActivePreset, name := PresetLabel(), oldName := AppConfig.PresetName
    file := FileSelect(1, A_MyDocuments, "Import a preset into " name, "BeepBoop preset (*.ini)")
    if (file = "")
        return
    try {
        sections := ReadPresetFile(file)
    } catch as e {
        Popup(e.Message, "BeepBoop Macro - Import", 0x30)
        return
    }
    if (Popup("Replace " Chr(34) name Chr(34) " with this file?`n`n" file "`n`nEverything in it is replaced, except your Discord webhook, in-game team and party.", "BeepBoop Macro - Import", 0x21) != "OK")
        return
    FlushPresetSaves()
    try {
        ImportPresetFile(file, n)
    } catch as e {
        Popup("Import failed: " e.Message, "BeepBoop Macro - Import", 0x30)
    }
    LoadPreset(n)
    if (AppConfig.PresetName = "" && oldName != "") {   ; a file without a name: the preset keeps its own
        AppConfig.PresetName := oldName
        SavePreset()
    }
    RefreshPresetList()
    SyncGui()
    BindAllHotkeys()
    AddToLog(PresetLabel() " imported from " file " (" MapSectionCount(sections) " map setups).")
}

OnHotkeyControlChange(action, ctrl, *) {
    UpdateHotkey(action, ctrl.Value)
}

SyncHotkeyControls() {
    for action, ctrl in ui.hotkeys
        ctrl.Value := ConfigGet("Key" action)
}

SetHotkeyButtonLabel(action, keyName) {
    if ui.buttons.Has(action)
        ui.buttons[action].Text := action " [" keyName "]"
}

; ==============================================================================
; Status, log, guide
; ==============================================================================
SetStatus(msg) {
    if ui.status
        ui.status.Text := "Status: " msg
}

; One line added at the end of the box (22/12/2026: the whole text was written
; again for each line, 137 ms a line after some hours, the macro waited for
; it). The box keeps the last lines only, the file (LogFile.ahk) has them all.
global LOG_BOX_MAX := 60000                    ; characters (about 700 lines), then the older half goes
AppendLog(msg) {
    if !ui.log
        return
    line := "[" FormatTime(, "HH:mm:ss") "] " msg "`r`n"
    try {
        end := SendMessage(0x000E, 0, 0, ui.log)          ; WM_GETTEXTLENGTH
        if (end > LOG_BOX_MAX) {
            text := ui.log.Value                          ; `n only here
            ui.log.Value := "(older lines: Open Logs)`n" SubStr(text, InStr(text, "`n", , StrLen(text) // 2) + 1)
            end := SendMessage(0x000E, 0, 0, ui.log)
        }
        SendMessage(0x00B1, end, end, ui.log)             ; EM_SETSEL: at the end
        SendMessage(0x00C2, 0, StrPtr(line), ui.log)      ; EM_REPLACESEL
        SendMessage(0x0115, 7, 0, ui.log)                 ; WM_VSCROLL SB_BOTTOM
    }                                                     ; (log closed: nothing)
}

; Quick Guide (bottom bar): short steps (21/12/2026, user: easier to read)
ShowGuide() {
    PopupGuide("BeepBoop Macro - Quick Guide", "Before the first start:", [
        ["Anime Adventures settings",
         "'Disable Auto-Open Upgrade UI': OFF`n'Show Upgrade UI on Left': ON`n"
         . "Graphics Quality: Low (1 bar)`nUI layout: Desktop (not Mobile)"],
        ["Align Roblox",
         "Press " AppConfig.KeyAlign ": Roblox takes the right size and place."],
        ["Choose what to play",
         "Activity, units, maps... Saved by itself."],
        ["Start",
         AppConfig.KeyStart " start   ·   " AppConfig.KeyPause " pause   ·   " AppConfig.KeyStop " stop"]
    ])
}
; ==============================================================================
; Exit (X button, Stop = Reload, ExitApp): clean up BEFORE the window is
; destroyed, otherwise message handlers and the foreground hook still fire
; on a dead window while the script shuts down.
; ==============================================================================
OnMacroExit(reason := "", *) {
    try RemoteOnExit(reason)           ; Remote.ahk: the watchdog lets a closed macro be
    ui.win := 0                         ; every handler checks this first
    for entry in GUI_MESSAGES
        OnMessage(entry[1], entry[2], 0)
    if ui.winEventHook {
        DllCall("UnhookWinEvent", "Ptr", ui.winEventHook)
        ui.winEventHook := 0
    }
    if ui.winEventCb {
        CallbackFree(ui.winEventCb)
        ui.winEventCb := 0
    }
    SetTimer(KeepAboveRoblox, 0)
    SetTimer(SavePreset, 0)             ; write the last change now
    try SavePreset()
}

; ==============================================================================
; Window: stays glued around Roblox, above it, minimizes with it
; ==============================================================================
; Moves the overlay around Roblox and cuts the hole over its client area
SnapGuiToRoblox() {
    if !WinThere(ui.win) || !(rHwnd := RobloxHwnd())
        return
    mm := SafeWinGetMinMax(rHwnd)
    if (mm = "" || mm = -1)          ; Roblox minimized or gone
        return
    if !SafeWinGetPos(&wx, &wy, , , rHwnd) || !RobloxPicturePos(&cx, &cy, &cw, &ch, rHwnd)
        return
    if (cw <= 0 || ch <= 0)
        return
    gx := cx - GUI_HOLE[1]
    gy := wy
    if SafeWinMove(gx, gy, GUI_W, GUI_H, ui.win)
        SafeWinSetRegion(GuiRegion(GUI_HOLE[1], Max(GUI_HOLE[2], cy - gy),
                                   Min(GUI_HOLE[3], cx + cw - gx), Min(GUI_HOLE[4], cy + ch - gy)), ui.win)
}

DragGui() {
    if WinThere(ui.win)
        try PostMessage(0xA1, 2, , , ui.win)
}

; Maximize (title bar double click) is disabled: the overlay is glued to Roblox
BlockTitleDrag(wParam, lParam, msg, hwnd) {
    if (ui.win && wParam = 2 && DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") = ui.win.Hwnd)
        return 0
}

BlockSysMove(wParam, lParam, msg, hwnd) {
    cmd := wParam & 0xFFF0
    if (ui.win && hwnd = ui.win.Hwnd && cmd = 0xF030)   ; SC_MAXIMIZE (SC_MOVE: allowed, Roblox follows)
        return 0
}

; ------------------------------------------------------------------------------
; Title bar drag (12/12/2026): Roblox moves with the macro window. Detection
; follows Roblox wherever it is (Lib/Core.ahk, RobloxOrigin), and the new
; place becomes robloxHome (Align / reconnect put Roblox there, saved in
; active.ini for the next launch).
; ------------------------------------------------------------------------------
OnGuiEnterMove(wParam, lParam, msg, hwnd) {
    if (!ui.win || hwnd != ui.win.Hwnd || !SafeWinGetPos(&gx, &gy, , , hwnd))
        return
    d := { gx: gx, gy: gy, rHwnd: 0, px: robloxHome[1] - gx, py: robloxHome[2] - gy }
    rHwnd := RobloxHwnd()
    if (rHwnd && SafeWinGetMinMax(rHwnd) = 0 && SafeWinGetPos(&rx, &ry, , , rHwnd)
            && RobloxPicturePos(&cx, &cy, , , rHwnd))
        d.rHwnd := rHwnd, d.rx := rx, d.ry := ry, d.px := cx - gx, d.py := cy - gy
    ui.winDrag := d
}

; While dragging: keeps the whole Roblox picture on the screens (else the
; macro could not see / click it) and moves Roblox by the same distance.
OnGuiMoving(wParam, lParam, msg, hwnd) {
    d := ui.winDrag
    if (!d || !ui.win || hwnd != ui.win.Hwnd)
        return
    left := NumGet(lParam, 0, "Int"), top := NumGet(lParam, 4, "Int")
    right := NumGet(lParam, 8, "Int"), bottom := NumGet(lParam, 12, "Int")
    vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)   ; all screens
    nx := Max(vx - d.px, Min(left, vx + vw - CLIENT_W - d.px))
    ny := Max(vy - d.py, Min(top, vy + vh - CLIENT_H - d.py))
    clamped := (nx != left || ny != top)
    if clamped
        NumPut("Int", nx, "Int", ny, "Int", nx + right - left, "Int", ny + bottom - top, lParam)
    if d.rHwnd   ; SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_ASYNCWINDOWPOS (never wait for Roblox)
        DllCall("SetWindowPos", "Ptr", d.rHwnd, "Ptr", 0, "Int", d.rx + nx - d.gx, "Int", d.ry + ny - d.gy,
                "Int", 0, "Int", 0, "UInt", 0x4015)
    if clamped
        return true
}

; Drag over: Roblox exactly in place (the moves above are asynchronous), the
; new place saved, Roblox back in front (clicks / keys go to it)
OnGuiExitMove(wParam, lParam, msg, hwnd) {
    d := ui.winDrag
    if (!d || !ui.win || hwnd != ui.win.Hwnd)
        return
    ui.winDrag := 0
    if !SafeWinGetPos(&gx, &gy, , , hwnd) || (gx = d.gx && gy = d.gy)
        return
    SaveRobloxHome(gx + d.px, gy + d.py)
    ResetRobloxOrigin()
    AddToLog("Macro window moved: Roblox picture now at " robloxHome[1] "," robloxHome[2])
    if (d.rHwnd && WinThere(d.rHwnd)) {
        Sleep(50)
        KeepRobloxPlaced()
        SafeWinActivate(d.rHwnd)
    }
}

; Red / grey highlight of the close and minimize buttons
OnGuiMouseMove(*) {
    if !ui.win
        return
    MouseGetPos(, , , &ctrlHwnd, 2)
    ui.hoverClose := SetHover(ui.btnClose, ctrlHwnd, ui.hoverClose, "0xD32F2F")
    ui.hoverMin := SetHover(ui.btnMin, ctrlHwnd, ui.hoverMin, "0x" TINT.barHover)
    ShowTip()
}

; A control that says more when the mouse is on it
WithTip(ctrl, text) {
    ui.tips[ctrl.Hwnd] := text
    return ctrl
}

; The tooltip of what is under the mouse: a line of a list to sort (the effect
; of a card, what a room is), or a control with one (WithTip). Hidden when the mouse
; leaves it (checked by a timer: no mouse message comes once the mouse is
; outside the macro window).
ShowTip() {
    static last := ""
    pt := Buffer(8), DllCall("GetCursorPos", "Ptr", pt), found := { on: "", text: "" }
    try {
        MouseGetPos(, , , &ctrlHwnd, 2)
        found := TipOf(DllCall("WindowFromPoint", "Int64", NumGet(pt, 0, "Int64"), "Ptr"), ctrlHwnd, pt)
    }
    if (found.on != last)
        last := found.on, TipInside(found.text, NumGet(pt, 0, "Int"), NumGet(pt, 4, "Int")), SetTimer(ShowTip, last = "" ? 0 : 200)
    if (A_IsPaused && last != "")
        UiLater(ShowTip, 200)
}
; A tooltip that stays whole in the macro window (user 01/01/2027: over Remote Desktop, nothing else of the desktop is seen). x, y: the mouse,
; screen. Its size is known after it was shown once, and measured the first time
TipInside(text, x, y, which := 2) {
    static sizes := Map()
    if (text = "")
        return ToolTip(, , , which)
    size := sizes.Get(text, 0) || TextSize(text)
    if (!ui.win || !SafeWinGetPos(&wx, &wy, &ww, &wh, ui.win.Hwnd))
        return ToolTip(text, , , which)
    A_CoordModeToolTip := "Screen", at := TipPlace(x, y, size, [wx, wy, wx + ww, wy + wh])
    tip := ToolTip(text, at[1], at[2], which)
    if (tip && SafeWinGetPos(, , &w, &h, tip) && w && (w != size[1] || h != size[2])) {
        if (sizes.Count > 300)                                 ; (the colour under the mouse, MapSetups.ahk)
            sizes.Clear()
        sizes[text] := [w, h], now := TipPlace(x, y, [w, h], [wx, wy, wx + ww, wy + wh])
        if (now[1] != at[1] || now[2] != at[2])
            ToolTip(text, now[1], now[2], which)
    }
}
; Under the mouse, to its right; further left, or above the mouse, near the edges of the window [left, top, right, bottom]
TipPlace(x, y, size, box) {
    left := Max(box[1] + 6, Min(x + 16, box[3] - 6 - size[1]))
    top := y + 18 + size[2] <= box[4] - 6 ? y + 18 : y - 10 - size[2]
    return [left, Max(box[2] + 6, top)]
}
; About the size of a tooltip with that text: its letters, its margins
TextSize(text) {
    static font := 0
    if !font {
        info := Buffer(92, 0), DllCall("uxtheme\GetThemeSysFont", "Ptr", 0, "Int", 803, "Ptr", info)      ; TMT_STATUSFONT, also of the tooltips
        font := DllCall("CreateFontIndirectW", "Ptr", info, "Ptr")
    }
    dc := DllCall("GetDC", "Ptr", 0, "Ptr"), old := DllCall("SelectObject", "Ptr", dc, "Ptr", font, "Ptr"), rc := Buffer(16, 0)
    DllCall("DrawTextW", "Ptr", dc, "Str", text, "Int", -1, "Ptr", rc, "UInt", 0x440)               ; DT_CALCRECT | DT_EXPANDTABS
    DllCall("SelectObject", "Ptr", dc, "Ptr", old, "Ptr"), DllCall("ReleaseDC", "Ptr", 0, "Ptr", dc)
    return [NumGet(rc, 8, "Int") + 12, NumGet(rc, 12, "Int") + 8]
}

; { on: what it is ("" = nothing), text }. ctrlHwnd: the control there, a text too (hwnd is its window then); pt: the mouse, screen
TipOf(hwnd, ctrlHwnd, pt) {
    if (!ui.win || ui.sortDrag)
        return { on: "", text: "" }
    if (sorter := ui.sorters.Get(hwnd, 0)) {
        DllCall("ScreenToClient", "Ptr", hwnd, "Ptr", pt)
        at := SorterLine(sorter, NumGet(pt, 0, "Int"), NumGet(pt, 4, "Int"))
        return at ? { on: hwnd " " at, text: sorter.tip.Call(ConfigGet(sorter.order)[at]) } : { on: "", text: "" }
    }
    return ui.tips.Has(ctrlHwnd) ? { on: ctrlHwnd, text: ui.tips[ctrlHwnd] } : { on: "", text: "" }
}

SetHover(btn, ctrlHwnd, wasHovered, hoverColor) {
    if !IsObject(btn)
        return wasHovered
    try {
        hovered := (ctrlHwnd = btn.Hwnd)
        if (hovered != wasHovered) {
            btn.Opt("Background" (hovered ? hoverColor : COLOR_BAR))
            btn.Redraw()
        }
        return hovered
    }
    return wasHovered
}

; Minimizing the overlay also minimizes Roblox
OnGuiSize(guiObj, minMax, *) {
    if (minMax = -1 && (rHwnd := RobloxHwnd())) {
        mm := SafeWinGetMinMax(rHwnd)
        if (mm != "" && mm != -1)
            SafeWinMinimize(rHwnd)
    }
}

; Activating the overlay restores Roblox and keeps the overlay above it
OnGuiActivate(wParam, lParam, msg, hwnd) {
    if (!ui.win || hwnd != ui.win.Hwnd || ui.syncingWin || (wParam & 0xFFFF) = 0)
        return
    HideFocusFrames()                ; Alt+Tab back showed them again
    mm := SafeWinGetMinMax(hwnd)
    if (mm = "" || mm = -1)          ; overlay minimized or gone
        return
    if !(rHwnd := RobloxHwnd())
        return
    ui.syncingWin := true
    try {
        if (SafeWinGetMinMax(rHwnd) = -1) {
            if SafeWinRestore(rHwnd)
                SafeWinActivate(hwnd)
        }
        if !WinThere(rHwnd) || !WinThere(hwnd)
            return
        SetZOrder(rHwnd, -2)   ; HWND_NOTOPMOST
        SetZOrder(hwnd, -1)    ; HWND_TOPMOST
    } finally {
        ui.syncingWin := false
    }
}

SetZOrder(hwnd, insertAfter) {
    DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", insertAfter, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
}

; Keeps the overlay topmost only while Roblox or the macro is in front
InitZOrderHook() {
    if !ui.winEventHook {
        ui.winEventCb := CallbackCreate(OnForegroundChange, "F", 7)
        ui.winEventHook := DllCall("SetWinEventHook", "UInt", 0x0003, "UInt", 0x0003, "Ptr", 0,
                                   "Ptr", ui.winEventCb, "UInt", 0, "UInt", 0, "UInt", 0, "Ptr")   ; EVENT_SYSTEM_FOREGROUND
    }
    SyncZOrder(WinExist("A"))
    SetTimer(KeepAboveRoblox, 500)
}

; The window really in front now, not the one of the event: it can come late
OnForegroundChange(hHook, event, hwnd, idObject, idChild, idThread, dwmsTime) {
    if ui.win
        try SyncZOrder((fg := DllCall("GetForegroundWindow", "Ptr")) ? fg : hwnd)
}

; Windows does not always tell that the window in front changed: twice a second,
; the overlay found under Roblox goes back above it (nothing done otherwise)
KeepAboveRoblox() {
    brief := BriefThread()
    if (!ui.win || ui.winDrag || ui.syncingWin)
        return
    try {
        if ((rHwnd := RobloxHwnd()) && RobloxIsAbove(ui.win.Hwnd, rHwnd))
            SyncZOrder(DllCall("GetForegroundWindow", "Ptr"))
    }
}

; Is Roblox above the overlay in the pile of windows? (no when one is minimized)
RobloxIsAbove(gHwnd, rHwnd) {
    if (SafeWinGetMinMax(gHwnd) = -1 || SafeWinGetMinMax(rHwnd) = -1)
        return false
    h := gHwnd
    loop 2000 {      ; the pile can change meanwhile: never endless
        if !(h := DllCall("GetWindow", "Ptr", h, "UInt", 3, "Ptr"))   ; GW_HWNDPREV: the one above
            return false
        if (h = rHwnd)
            return true
    }
    return false
}

; Overlay no longer topmost, right above Roblox: so behind the application in
; front, and never under Roblox. Before (22/12/2026, user: Alt+Tab), it went
; right behind the window in front: during Alt+Tab this is a hidden Windows
; window, often at the bottom of the pile, so the overlay ended under Roblox.
PutJustAboveRoblox(gHwnd, rHwnd) {
    SetZOrder(gHwnd, -2)             ; HWND_NOTOPMOST: top of the normal windows
    above := DllCall("GetWindow", "Ptr", rHwnd, "UInt", 3, "Ptr")
    if (above && above != gHwnd && !(SafeWinGetExStyle(above) & 0x8))
        SetZOrder(gHwnd, above)
    else if RobloxIsAbove(gHwnd, rHwnd)      ; Roblox is the highest of the normal windows: Windows ignores -2 for a window
        SetZOrder(gHwnd, -1), SetZOrder(gHwnd, -2)       ; already normal, the overlay stayed under it (29/12/2026)
}

SyncZOrder(fgHwnd) {
    if !ui.win
        return
    try gHwnd := ui.win.Hwnd
    catch {
        ui.win := 0
        return
    }
    if !gHwnd || !WinExist("ahk_id " gHwnd)
        return
    rHwnd := RobloxHwnd()
    isTop := (SafeWinGetExStyle(gHwnd) & 0x8) != 0   ; WS_EX_TOPMOST

    isMacro := false, isRoblox := false
    if fgHwnd {
        isMacro := (fgHwnd = gHwnd || SafeWinGetPID(fgHwnd) = DllCall("GetCurrentProcessId", "UInt"))
        ; any Roblox window: after a reconnect, the new Roblox window comes to
        ; the front before it is shown / picked by RobloxHwnd(). Before, the
        ; overlay then went behind it and stayed there (Roblox bar above it).
        isRoblox := (fgHwnd = rHwnd || IsRobloxWindow(fgHwnd))
    }

    if (isRoblox || isMacro) {
        if (rHwnd && (SafeWinGetExStyle(rHwnd) & 0x8) != 0)
            SetZOrder(rHwnd, -2)
        if (isRoblox && fgHwnd != rHwnd && (SafeWinGetExStyle(fgHwnd) & 0x8) != 0)
            SetZOrder(fgHwnd, -2)
        ; macro window itself in front (clicked from Roblox): OnGuiActivate
        ; already raised it. Raising it again here (this hook comes late)
        ; put it over the list a dropdown had just opened: only the part of
        ; the list past the window's right edge stayed visible (21/12/2026)
        ; (the same for the lists of our pop-ups, always on top too: Playlist)
        inFront := isTop && (fgHwnd = gHwnd || popWindows.Has(fgHwnd))
        if !inFront
            SetZOrder(gHwnd, -1)
        if (isMacro && fgHwnd != gHwnd && !inFront)
            SetZOrder(fgHwnd, -1)    ; our MsgBox / file dialogs
    } else if (rHwnd && SafeWinGetMinMax(rHwnd) != -1) {
        if (SafeWinGetExStyle(rHwnd) & 0x8)      ; Roblox put itself above everything: the overlay stayed under it
            SetZOrder(rHwnd, -2)
        if (isTop || RobloxIsAbove(gHwnd, rHwnd))
            PutJustAboveRoblox(gHwnd, rHwnd)
    } else if isTop {                ; no Roblox: behind the application in front
        SetZOrder(gHwnd, -2)
        if (fgHwnd && fgHwnd != gHwnd)
            SetZOrder(gHwnd, fgHwnd)
    }
}

; ==============================================================================
; Discord: test button, bot & auto restart window (Lib/Remote.ahk)
; ==============================================================================
TestDiscordFromGui(*) {
    owner := ui.win ? ("Owner" ui.win.Hwnd " ") : ""
    if BotMode() {
        ShowTestBot(owner)
        return
    }
    if SendTestWebhook()
        off := DiscordOffNote(), Popup("Test webhook sent successfully!" (off != "" ? "`n`n" off : ""), "BeepBoop Macro", owner (off != "" ? "48" : "64"))
    else
        Popup("Invalid Webhook URL or network error.", "BeepBoop Macro", owner "48")
}

ShowRemoteSettings() {
    static open := 0
    if (IsObject(open) && !open.closed && DllCall("IsWindow", "Ptr", open.hwnd)) {
        SafeWinActivate(open.hwnd)
        return
    }
    ; dark pop-up like the macro (Lib/Popup.ahk, 21/12/2026)
    p := open := PopupWindow("Discord Bot & Auto Restart", PopupOwner())
    g := p.g, w := 480, x := POP_PAD, fw := w - 2 * POP_PAD, lx := x + 110, lw := fw - 110
    y := POP_BAR_H + 16
    y := PopupBottom(PopupText(p, x, y, fw, "Commands in Discord: !screen, !status, !preset... "
        . "Needs your own bot, and 'Send with: Bot' (System tab).", POP_HELP)) + 16
    PopupSection(p, x, y, fw, "Discord Bot")
    y += 26
    fields := []
    for f in [["Bot token:", remote.token, "Password•"], ["Channel ID:", remote.channel, ""], ["Your user ID:", remote.owner, ""]] {
        PopupText(p, x, y + 6, 105, f[1])
        fields.Push(PopupField(p, lx, y, lw, f[2], f[3]))
        y += POP_FIELD_H + 8
    }
    token := fields[1], channel := fields[2], owner := fields[3]
    y := PopupBottom(PopupText(p, lx, y - 2, lw, "Only this Discord account can give commands.", POP_HELP)) + 10
    PopupButton(p, lx, y, 120, "Setup Guide", false,
        (*) => ShowBotGuide(p.hwnd))
    PopupButton(p, lx + 128, y, 120, "Test Bot", false,
        (*) => (TakeFields(), ShowTestBot("Owner" p.hwnd " ")))
    y += POP_BTN_H + 20

    PopupSection(p, x, y, fw, "Auto Restart")
    y += 26
    SetFont(g, "s9 Norm c" POP_TEXT)
    watchdog := g.Add("CheckBox", Format("x{} y{} w{} h22", x, y, fw), "Restart the macro if it crashes, freezes or gets stuck")
    watchdog.Value := remote.watchdog ? 1 : 0, ThemeButton(watchdog, "check")
    SetFont(g)
    y += 32
    PopupText(p, x, y + 6, 105, "Stuck alert after")
    stuck := PopupField(p, lx, y, 60, remote.stuckMin, "Number")
    PopupText(p, lx + 70, y + 6, lw - 70, "min with no new log line (0 = off)", POP_HELP)
    y += POP_FIELD_H + POP_PAD

    Save(*) {
        TakeFields()
        SaveRemoteSettings()
        ApplyRemoteSettings()
        AddToLog("Discord bot / auto restart settings saved.")
        PopupClose(p)
    }
    Cancel(*) {
        LoadRemoteSettings()           ; also after Test Bot: what was typed is not kept
        PopupClose(p)
    }
    TakeFields() {
        remote.token    := Trim(token.Value)
        remote.channel  := Trim(channel.Value)
        remote.owner    := Trim(owner.Value)
        remote.watchdog := watchdog.Value = 1
        remote.stuckMin := IsInteger(stuck.Value) ? Integer(stuck.Value) : 10
    }
    p.onEnter := Save, p.onEscape := Cancel
    PopupTitleBar(p, w)
    PopupFooter(p, y, w)
    PopupFooterButtons(p, y, w, [["Save", true, Save], ["Cancel", false, Cancel]])
    PopupShow(p, w, y + POP_FOOT_H)
}
