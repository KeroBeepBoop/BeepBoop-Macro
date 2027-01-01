; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/DungeonTeamPage.ahk - the Units tab when the activity of the preset is the dungeon (user 31/12/2026)
; ==============================================================================
; The units for DungeonTeam.ahk, in place of the 6 slots. Five views:
;   Team                 what goes in each slot, the farms, the upgrade order
;   DPS, Buffers, Slows  10 units, the first line = wanted first, with their element (the same one as many times as wanted) and their
;                        damage (one table, filled again for each view), then the options of the line clicked last
;   Fallback             the 6 usual slots, for the activities played in place of the dungeon (no key, 3 losses)
; ShowUnitOptions (Gui.ahk) shows the view.
; ==============================================================================

#Requires AutoHotkey v2.0

global UNIT_VIEWS      := ["Team", "DPS", "Buffers", "Slows", "Fallback"]
global TEAM_TABLES     := Map("DPS", "DPS", "Buffers", "Buffer", "Slows", "Slow")
global PLAIN_COUNTS    := ["=", "1", "2", "3", "4", "5", "6", "7", "8"]          ; quantity without the traits, "=": the same
global ELEMENT_NAMES   := ["Fire", "Water", "Storm", "Wind", "Rose", "Light", "Dark", "None"]        ; ELEMENTS (Settings.ahk)
global DAMAGE_NAMES    := ["Physical", "Magic", "True"]                                              ; DAMAGES
global HELP_NAMES      := ["Everyone", "Physical", "Magic", "Summons"]                                ; TEAM_HELPS
global EFFECT_NAMES    := ["Slow", "Stun", "Knock", "Freeze", "Taunt"]                                    ; SLOW_EFFECTS
global PLAIN_TIP       := "Quantity when a curse removes the traits: a Unique unit`ncan then be placed more than once. = : the same as Qty."
global ELEMENT_COLOURS := Map("fire", "FF7A4D", "water", "4DA8FF", "storm", "7DE5FF", "wind", "86F08C", "rose", "FF8FE0", "light", "FFF38A", "dark", "BE8CF0", "none", "B9BEC9", "", "555A66")

BuildTeamPage(g) {
    for i, name in UNIT_VIEWS {
        btn := g.Add("Button", Format("x{} y103 w80 h23", 832 + Round((i - 1) * 82.5)), name)
        btn.OnEvent("Click", (c, *) => (ui.unitView := c.Text, ThemeRedraw("view"), ShowUnitOptions()))
        ui.unitViews["Buttons"].Push(btn), ThemeButton(btn, "view", ThemeIsUnitView.Bind(name))
    }
    NewControls(g)
    BuildTeamSlots(g)
    ui.unitViews["Team"] := NewControls(g)
    BuildTeamTable(g)
}
ThemeIsUnitView(name) => ui.unitView = name

; The controls added since the last call
NewControls(g) {
    static known := Map()
    fresh := []
    for hwnd, ctrl in g
        if !known.Has(hwnd)
            known[hwnd] := true, fresh.Push(ctrl)
    return fresh
}

BuildTeamSlots(g) {
    BindCheck(g, "x832 y138 w410 h20", "Search and equip the units for each room", "DungeonTeam")
    g.Add("Text", "x832 y167 w62 h18", "Game tab:")
    BindText(g, "x896 y164 w120 h20", "DungeonTab", true)
    g.Add("Text", "x1024 y167 w218 h18 c" TINT.help, "Optional: your tab of the units window.")
    SectionTitle(g, "x832 y198 w200 h18", "Slots")
    loop 6 {
        x := 832 + Mod(A_Index - 1, 3) * 138, y := 222 + (A_Index - 1) // 3 * 30
        g.Add("Text", "x" x " y" (y + 3) " w24 h20", "#" A_Index)
        BindList(g, "x" (x + 26) " y" y " w93", TEAM_PLACES, ["DungeonSlots", A_Index])
    }
    g.Add("Text", "x832 y283 w410 h18 c" TINT.help, "3 slots locked by a curse: a DPS, a support and a farm stay.")
    SectionTitle(g, "x832 y311 w200 h18", "Farms")
    SetFont(g, "s8 Bold c" TINT.dim)
    for header in [["x854 w130", "Unit"], ["x1002 w42", "Qty"], ["x1062 w60", "No trait"], ["x1126 w70", "Max Upg"]] {
        ctrl := g.Add("Text", header[1] " y332 h16", header[2])
        if (header[2] = "No trait")
            WithTip(ctrl, PLAIN_TIP)
    }
    SetFont(g)
    loop TEAM_FARMS {
        key := "Farm." A_Index, y := 350 + (A_Index - 1) * 28
        g.Add("Text", "x832 y" (y + 3) " w18 h20", A_Index ".")
        TeamNameBox(g, "x854 y" (y + 1) " w138 h20", key)
        BindList(g, "x1000 y" y " w50", UNIT_COUNTS, ["DungeonUnits", key, "Count"], true)
        TeamPlainList(g, "x1060 y" y " w54", key)
        BindList(g, "x1124 y" y " w70", UNIT_MAX_UPGRADES, ["DungeonUnits", key, "MaxUpgrade"])
    }
    g.Add("Text", "x832 y540 w410 h68 c" TINT.help,
        "Write your units in DPS, Buffers and Slows, the best ones first.`n"
        . "In each room: the DPS of a boosted element, then your order,`n"
        . "never a banned unit. Your curses and your treasures count too.`n"
        . "In DPS and in Slows or Buffers: a DPS only when one is missing.")
}
TeamNameBox(g, options, key) {
    ctrl := g.Add("Edit", options " Background" COLOR_INPUT)
    ctrl.OnEvent("Change", (c, *) => TeamNameTyped(AppConfig.DungeonUnits[key], c.Value))
    AddSync(() => ctrl.Value := AppConfig.DungeonUnits[key]["Name"])
}
TeamPlainList(g, options, key) {
    ctrl := NewList(g, options, PLAIN_COUNTS)
    ctrl.OnEvent("Change", (c, *) => (AppConfig.DungeonUnits[key]["Plain"] := c.Value - 1, QueueSave()))
    AddSync(() => ctrl.Choose(AppConfig.DungeonUnits[key]["Plain"] + 1))
    WithTip(ctrl, PLAIN_TIP)
}

; true = another name: searched in the game again (DungeonTeamCheck). The damage read there was the one of the unit before
TeamNameTyped(unit, typed) {
    if ((name := CleanUnitName(typed)) == unit["Name"])
        return false
    if unit["Seen"]
        unit["Type"] := "", unit["Helps"] := "", unit["Effect"] := "", unit["Seen"] := false
    unit["Name"] := name
    QueueSave()
    return true
}

; ---------- DPS, Buffers, Slows ----------
BuildTeamTable(g) {
    heads := {}
    SetFont(g, "s8 Bold c" TINT.dim)
    for header in [["x852 w60", "Element", "None: a unit without an element.`nSet right by the macro from its card in the game."],
        ["x921 w90", "Unit", "Its name in the game, the start is enough: Remi."],
        ["x1017 w70", "Damage", "Physical (fist), Magic (comet) or True (shield).`nSet right by the macro from its card in the game."],
        ["x1092 w70", "Role", "Units with something of their own to do. Other: all the rest."],
        ["x1171 w30", "Qty", "How many are placed."], ["x1200 w44", "No trait", PLAIN_TIP]]
        heads.%StrReplace(header[2], " ")% := WithTip(g.Add("Text", header[1] " y134 h16", header[2]), header[3])
    heads.Effect := WithTip(g.Add("Text", "x1017 y134 w70 h16", "Effect"), "What it does to the enemies. Knock: knockback. Freeze: time stop too.`nThe macro takes two different effects when it can.`nCurse of Resolve: only Slow and Taunt work.")
    SetFont(g)
    loop TEAM_LINES
        BuildTeamLine(g, A_Index)
    more := ui.teamMore := { title: SectionTitle(g, "x832 y422 w296 h18", "") }
    for way, name in Map(-1, "Up", 1, "Down")
        WithTip(btn := g.Add("Button", "x" (way < 0 ? 1134 : 1190) " y419 w52 h22", name), "The first line is wanted first."), btn.OnEvent("Click", TeamLineMove.Bind(way))
    g.Add("Text", "x832 y449 w56 h18", "Max Upg:"), more.max := NewList(g, "x890 y446 w70", UNIT_MAX_UPGRADES)
    g.Add("Text", "x976 y449 w46 h18", "Target:"), more.target := NewList(g, "x1024 y446 w122", UNIT_TARGETS)
    ui.unitViews["Table"] := NewControls(g)
    for part, head in Map("Damage", heads.Damage, "Effect", heads.Effect) {      ; one column or the other (SetUnitView, Gui.ahk)
        ui.unitViews[part] := [head]
        for row in ui.teamTable
            ui.unitViews[part].Push(part = "Effect" ? row.effect : row.harm)
        for ctrl in ui.unitViews[part]
            ui.unitViews["Table"].RemoveAt(CodeIndexOf(ui.unitViews["Table"], ctrl))
    }
    ; shown by the role of that line (SetUnitView, Gui.ahk)
    more.summons := g.Add("CheckBox", "x832 y476 w130 h20", "Summons units")
    more.curseText := g.Add("Text", "x832 y478 w80 h18", "SPA Curse %:"), more.curse := g.Add("Edit", "x914 y475 w46 h20 Background" COLOR_INPUT)
    more.timing := g.Add("Text", "x976 y478 w266 h18 c" TINT.help, "")
    more.always := WithTip(g.Add("CheckBox", "x976 y476 w262 h20", "Always use it, unless it is banned"),
        "For a very strong DPS: used in every room, even when`nthe element of another one is boosted.")
    help := "Which DPS this unit makes stronger.`nRole Buffer: not taken when your main DPS is of the other kind.`nOther roles: after the ones that help your main DPS."
    more.helpsText := WithTip(g.Add("Text", "x976 y479 w46 h18", "Helps:"), help), more.helps := WithTip(NewList(g, "x1024 y476 w122", HELP_NAMES), help)
    more.help := g.Add("Text", "x832 y540 w410 h52 c" TINT.help,
        TeamTableHelp("DPS"))
    more.max.OnEvent("Change", (c, *) => TeamLineSet(ui.teamLine, "MaxUpgrade", c.Text))
    more.target.OnEvent("Change", (c, *) => TeamLineSet(ui.teamLine, "Target", c.Text))
    more.summons.OnEvent("Click", (c, *) => TeamLineSet(ui.teamLine, "Summons", c.Value = 1))
    more.always.OnEvent("Click", (c, *) => TeamLineSet(ui.teamLine, "Always", c.Value = 1))
    more.helps.OnEvent("Change", (c, *) => TeamLineSet(ui.teamLine, "Helps", TEAM_HELPS[c.Value]))
    more.curse.OnEvent("Change", (c, *) => IsNumber(c.Value) && (TeamLineSet(ui.teamLine, "Curse", Float(c.Value)), more.timing.Text := BufferTimingText(Float(c.Value))))
}

TeamTableHelp(view) => (view = "DPS" ? "The first line is wanted first, a boosted element goes before it.`n" : "The first line is wanted first. Its element only counts when banned.`n")
    . (view = "Slows" ? "Effect: two different ones are taken, not twice the same.`n" : "Unit: its name in the game, the start is enough (Remi).`n")
    . (view = "Slows" ? "Element: set right from its card in the game." : "Element and Damage: set right from its card in the game.")

; (its own function: each line keeps its number i)
BuildTeamLine(g, i) {
    y := 152 + (i - 1) * 26
    SetFont(g, "s8 Bold c" TINT.foot)
    mark := g.Add("Text", "x832 y" y " w16 h22 Center 0x200 Background" ELEMENT_COLOURS[""], i)
    SetFont(g)
    row := { mark: mark, element: NewList(g, "x852 y" y " w66", ELEMENT_NAMES), name: g.Add("Edit", "x921 y" (y + 1) " w93 h20 Background" COLOR_INPUT),
        harm: NewList(g, "x1017 y" y " w72", DAMAGE_NAMES), effect: NewList(g, "x1017 y" y " w72", EFFECT_NAMES), role: NewList(g, "x1092 y" y " w76", UNIT_OPTIONS),
        count: NewList(g, "x1171 y" y " w34", UNIT_COUNTS), plain: WithTip(NewList(g, "x1208 y" y " w34", PLAIN_COUNTS), PLAIN_TIP) }
    ui.teamTable.Push(row), ui.roleLists.Push(row.role)            ; (their menu: ShowRoleMenu, Gui.ahk)
    row.element.OnEvent("Change", TeamElementChosen.Bind(i))
    for ctrl in [row.element, row.name, row.harm, row.effect, row.count, row.plain]
        ctrl.OnEvent("Focus", TeamLineChosen.Bind(i))
    row.name.OnEvent("Change", TeamLineNamed.Bind(i))
    row.harm.OnEvent("Change", (c, *) => (TeamLineSet(i, "Type", DAMAGES[c.Value]), FillTeamMore()))
    row.effect.OnEvent("Change", (c, *) => TeamLineSet(i, "Effect", SLOW_EFFECTS[c.Value]))
    row.role.OnEvent("Change", (c, *) => SetRole(i + 6, c.Text))
    row.count.OnEvent("Change", (c, *) => TeamLineSet(i, "Count", c.Value))
    row.plain.OnEvent("Change", (c, *) => TeamLineSet(i, "Plain", c.Value - 1))
}

; The unit on a line of the table
TeamLine(i) => AppConfig.DungeonUnits[TEAM_TABLES.Get(ui.unitView, "DPS") "." i]

; (also called when a view is filled: the same value, nothing to save)
TeamLineSet(i, name, value) {
    unit := TeamLine(i)
    if (unit[name] != value)
        unit[name] := value, QueueSave()
}

TeamElementChosen(i, ctrl, *) {
    TeamLineSet(i, "Element", ELEMENTS[ctrl.Value])
    TeamLineMark(i), TeamLineChosen(i), FillTeamMore()
}
; Its number on the colour of its element; up to the box of the element on the line whose options are shown
TeamLineMark(i) {
    mark := ui.teamTable[i].mark, colour := ELEMENT_COLOURS[TeamElement(TeamLine(i))], wide := i = ui.teamLine ? 21 : 16
    if (mark.HasOwnProp("shown") && mark.shown = colour wide)
        return
    mark.shown := colour wide
    mark.Opt("Background" colour), mark.Move(, , wide), mark.Redraw()
}

TeamLineNamed(i, ctrl, *) {
    unit := TeamLine(i)
    if !TeamNameTyped(unit, ctrl.Value)
        return
    for known in TEAM_KNOWN_ROLES                              ; its role by its name, unless another one was chosen
        if (InStr(unit["Name"], known[1]) = 1 && (unit["Option"] = "Other" || unit["Option"] = "Buffer"))
            SetRole(i + 6, known[2])
    ui.teamTable[i].harm.Choose(TeamDamage(unit)), ui.teamTable[i].effect.Choose(TeamEffect(unit)), TeamLineChosen(i), FillTeamMore()
}
; What the lists show: never empty (user 01/01/2027). Not chosen and not read yet (""): Physical, no element
TeamDamage(unit) => CodeIndexOf(DAMAGES, DamageOf(unit))
TeamEffect(unit) => CodeIndexOf(SLOW_EFFECTS, EffectOf(unit))
TeamElement(unit) => unit["Element"] = "" ? "none" : unit["Element"]

; The line clicked last goes up (-1) or down (1): the first one is wanted first
TeamLineMove(way, *) {
    units := AppConfig.DungeonUnits, table := TEAM_TABLES[ui.unitView] ".", from := ui.teamLine, to := from + way
    if (to < 1 || to > TEAM_LINES)
        return
    unit := units[table from], units[table from] := units[table to], units[table to] := unit
    ui.teamLine := to
    QueueSave(), FillTeamTable()
}

TeamLineChosen(i, *) {
    if (ui.teamLine = i)
        return
    ui.teamLine := i
    ShowUnitOptions()
}

FillTeamTable() {
    for i, row in ui.teamTable {
        unit := TeamLine(i)
        if (row.name.Value != unit["Name"])
            row.name.Value := unit["Name"]
        ChooseText(row.element, ELEMENT_NAMES, StrTitle(TeamElement(unit)))
        row.harm.Choose(TeamDamage(unit)), row.effect.Choose(TeamEffect(unit)), ChooseText(row.role, UNIT_OPTIONS, unit["Option"]), row.count.Choose(unit["Count"]), row.plain.Choose(unit["Plain"] + 1)
        TeamLineMark(i)
    }
    FillTeamMore()
}
; The macro read the element or the damage of a unit in the game
TeamPageRead() {
    if (ui.teamMore && TEAM_TABLES.Has(ui.unitView))
        FillTeamTable()
}

; The options of the line clicked last
FillTeamMore() {
    unit := TeamLine(ui.teamLine), more := ui.teamMore
    more.title.Text := "Line " ui.teamLine ": " (unit["Name"] = "" ? "no unit" : unit["Name"])
    ChooseText(more.max, UNIT_MAX_UPGRADES, unit["MaxUpgrade"]), ChooseText(more.target, UNIT_TARGETS, unit["Target"])
    more.summons.Value := unit["Summons"], more.always.Value := unit["Always"], more.helps.Choose(CodeIndexOf(TEAM_HELPS, HelpsOf(unit)))
    if (more.help.Text != (said := TeamTableHelp(ui.unitView)))
        more.help.Text := said
    if (!IsNumber(more.curse.Value) || more.curse.Value != unit["Curse"])
        more.curse.Value := FormatNumber(unit["Curse"])
    more.timing.Text := BufferTimingText(unit["Curse"])
}
