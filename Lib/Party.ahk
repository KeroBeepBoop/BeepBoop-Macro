; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Party.ahk - several players in the same matches (Party tab)
; ==============================================================================
; User 27/12/2026: "the host makes the server and the party, the guest types the code
; and lets the host do everything; the host waits for a number of players; somebody gone:
; back to the lobby, wait for them, 10 minutes at most, then go on without them".
;
; Host:  own server of the game (Servers > Manage: made if there is none), everybody in it
;        invited, the activity of the Main tab started once the party is full. Missing at the
;        vote of a match ("1/2"): back to the lobby and the same wait. After the wait: played
;        with who is there, looked at again every PARTY_AGAIN_EVERY.
; Guest: Servers > Join with the host's Server ID, waits, plays what the host starts. Never
;        starts, chooses or leaves anything by itself, except when the host is gone.
; The options belong to the preset ([Party], user 28/12/2026: a Dungeon preset was still
; "Guest"); before: one party for every preset (MovePartyIntoPresets, Settings.ahk).
;
; Seen (captures 27/12/2026 12:08 to 12:18): the Servers window from the Stadium lobby, the
; Party Invite window with one member; the invite on the guest's screen (14:24, "Party Invite" on
; the right, Accept / Decline); both already in the server (14:38). NOT seen yet: the party with 2 members.
; ==============================================================================

#Requires AutoHotkey v2.0

global PARTY_ROLES := ["Off", "Host", "Guest"]
global PARTY_SIZES := ["2", "3", "4", "5", "6"]
global PARTY_GUEST := "Party Guest"                  ; what CurrentMode() says for a guest
global PARTY_ID    := "^[A-Z0-9]{4}-[A-Z0-9]{4}$"    ; Server ID: K7Q2-PX9M

global PARTY_AGAIN_EVERY := 1800000   ; ms: playing with somebody missing: looked at again...
global PARTY_AGAIN_WAIT  := 60000     ; ms: ...and waited for that long only
global PARTY_LOOK_EVERY  := 2500      ; ms between two looks at the party window (5000 before 27/12/2026 21:49)
global PARTY_INVITE_EVERY := 30000    ; ms between two invites of the same players...
global PARTY_INVITE_AGAIN := 10000    ; ms: ...the 2nd one sooner (the 1st one is lost while the guest is still loading)
global PARTY_LOAD_WAIT   := 25000     ; ms at the vote for the others to load in
global PARTY_STADIUM_WAIT := 45000    ; ms for the party to follow to the Stadium lobby
global PARTY_MISS_MAX    := 3         ; full in the lobby, not in the match, that many times in a row: it does not follow
global GUEST_SERVER_EVERY := 240000   ; ms: still in the host's server? (its clicks also keep Roblox from closing after 20 min)
global GUEST_JOIN_EVERY  := 30000     ; ms between two tries to join it, longer each time...
global GUEST_JOIN_SLOW   := 300000    ; ms: ...up to that
global GUEST_STADIUM_MAX := 120000    ; ms in the Stadium lobby without a match: back to the host's server (10 min before 27/12/2026: the host waited in the main lobby)
global GUEST_STADIUM_FRESH := 10000   ; ms there when this run has not joined the host yet: the host gathers in the main lobby
global GUEST_VOTE_AFTER  := 15000     ; ms at the end screen: the host's Replay is waited for, then the guest's own click
global GUEST_ALONE_WAIT  := 5000      ; ms alone there ("0/1"), then the lobby
global GUEST_END_MAX     := 120000    ; ms at the end screen, then the lobby

global partyNow     := 0        ; host: players of the party at the last start, 0 = not gathered yet
global partyShort   := false    ; host: somebody was missing at a vote
global partySkipped := false    ; host: playing without everybody
global partyAt      := 0        ; host: when the party was gathered
global partyMiss    := 0        ; host: times in a row the party did not follow
global partyOffUntil := 0       ; host: played without it until then
global guestJoined  := false    ; guest: the host's server was joined with its ID
global guestInviteAt := 0       ; guest: since when
global guestTries   := 0        ; guest: tries to join it that failed, in a row

PartyHost()  => AppConfig.PartyRole = "Host"
PartyGuest() => AppConfig.PartyRole = "Guest"

; What the party depends on: another preset with the same goes on with it
PartyOptions() => AppConfig.PartyRole "|" AppConfig.PartyPlayers "|" AppConfig.PartyServerId

; Another role or party: gathered / joined again
PartyForget() {
    global partyNow := 0, partyShort := false, partySkipped := false, partyMiss := 0, partyOffUntil := 0, guestJoined := false
}

; "k7q2 px9m", "K7Q2PX9M" -> K7Q2-PX9M ("" = not an ID)
PartyIdOf(text) {
    text := RegExReplace(StrUpper(text), "[^A-Z0-9]")
    return StrLen(text) = 8 ? SubStr(text, 1, 4) "-" SubStr(text, 5) : ""
}

BuildPartyTab(g) {
    SectionTitle(g, "x832 y108 w410 h20", "Party")
    g.Add("Text", "x832 y138 w110 h20", "This account is:")
    role := NewList(g, "x946 y134 w90", PARTY_ROLES)
    AddSync(() => ChooseText(role, PARTY_ROLES, AppConfig.PartyRole))
    role.OnEvent("Change", (c, *) => PartyRoleChosen(c.Text))
    g.Add("Text", "x832 y166 w410 h20 c" TINT.help, "Play the same matches together. Saved in this preset.")

    SectionTitle(g, "x832 y200 w410 h20", "Host")
    g.Add("Text", "x832 y230 w200 h20", "Players (you too):")
    BindList(g, "x1040 y226 w50", PARTY_SIZES, "PartyPlayers", true)
    g.Add("Text", "x832 y262 w200 h20", "Wait at most (min):")
    wait := g.Add("Edit", "x1040 y259 w50 h22 Number Limit3 Center Background" COLOR_INPUT)
    AddSync(() => wait.Value := AppConfig.PartyWaitMin)
    wait.OnEvent("Change", (c, *) => IsInteger(c.Value) && c.Value > 0 ? (AppConfig.PartyWaitMin := Min(Integer(c.Value), 240), QueueSave()) : 0)
    g.Add("Text", "x832 y290 w410 h64 c" TINT.help,
        "Invites everybody in your own server, starts once all are there. "
        . "Give the guests your Server ID (sent to Discord).`n"
        . "Somebody gone: waits again, then plays on without them. Find Match: the box of the Activity tab.")

    SectionTitle(g, "x832 y370 w410 h20", "Guest")
    g.Add("Text", "x832 y400 w200 h20", "Host's Server ID:")
    id := g.Add("Edit", "x1040 y397 w110 h22 Uppercase Limit11 Center Background" COLOR_INPUT)
    AddSync(() => id.Value := AppConfig.PartyServerId)
    id.OnEvent("Change", (c, *) => (AppConfig.PartyServerId := PartyIdOf(c.Value), QueueSave()))
    g.Add("Text", "x832 y428 w410 h50 c" TINT.help,
        "Joins the host and plays what they start, with your units and options.`n"
        . "Infinites: left at your own wave.")
}

PartyRoleChosen(role) {
    AppConfig.PartyRole := role
    PartyForget()
    QueueSave()
    AddToLog("Party: " (role = "Off" ? "off" : role) (isRunning ? " (from the next lobby)" : ""))
}

; ==============================================================================
; The Servers window (same place in both lobbies, its button too)
; ==============================================================================
global PT_SERVERS         := [86, 404]     ; both lobbies since 31/12/2026 ("Dungeon" is beside it, where the Stadium had it)
global PT_SERVERS_JOIN    := [142, 285]    ; its tabs, on the left
global PT_SERVERS_MANAGE  := [142, 352]
global PT_SERVERS_X       := [623, 178]
global PT_SERVER_BUTTON   := [521, 272]    ; the first green button: Join (by ID), Create or Join (own server)
global PT_SERVER_FIELD    := [318, 286]    ; "Server ID (e.g. K7Q2-PX9M)"

ServersSeen() {
    return ShowsColour("red", 612, 178) && ShowsColour("red", 638, 178) && ShowsColour("white", 623, 178)
        && ShowsColour("dark", 180, 140) && ShowsColour("dark", 180, 300) && ShowsColour("dark", 620, 400) && ShowsColour("white", 230, 140)
}

OpenServers() {
    static shots := 0
    if ServersSeen()
        return true
    loop 2 {
        if !IsInLobby()
            return false
        ClickPoint(PT_SERVERS)
        if WaitUntil(ServersSeen, 2500, 200) {
            Sleep(300)
            return true
        }
    }
    path := SaveDebugCapture("PartyServers", , ++shots <= 3)
    AddToLog("Party: the Servers window did not open" (path != "" ? " (capture: " path ")" : ""))
    return false
}

CloseServers() {
    if ServersSeen()
        ClickPoint(PT_SERVERS_X), WaitUntil(() => !ServersSeen(), 1500, 150)
}

; Its title says "Public Server": the word Public, white, one pixel of play
global PARTY_PUBLIC := "111111100000000000000001100000000111000111000000"
    . " 111111110000000000000011100000000111000111000000"
    . " 111111111000000000000011100000000111000111000000"
    . " 111000111100000000000011100000000111000000000000"
    . " 111000011100110000110011101110000111000111000011"
    . " 111000011101110000111011111111000111000111000111"
    . " 111000111101110000111011111111100111000111001111"
    . " 111111111001110000111011110011100111000111001110"
    . " 111111111001110000111011100001110111000111011100"
    . " 111111100001110000111011100001110111000111011100"
    . " 111000000000111001111011110011100111000111001110"
    . " 111000000000111111111011111111100111000111001111"
    . " 111000000000011111111011111111000111110111000111"
    . " 110000000000001110110001101110000011110111000011"
ServerIsPublic() {
    rows := StrSplit(PARTY_PUBLIC, " "), wide := StrLen(rows[1]), cols := wide + 2, lit := []
    for c in GridColors(226, 131, cols, rows.Length + 2)
        lit.Push(Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 170)
    least := 9999
    loop 3 {
        dy := A_Index - 1
        loop 3 {
            dx := A_Index - 1, apart := 0
            for r, line in rows
                loop parse line
                    apart += lit[(r - 1 + dy) * cols + dx + A_Index] != (A_LoopField = "1")
            least := Min(least, apart)
        }
    }
    return least <= 60             ; of 672
}

; Two points of a button of the Manage tab, beside its text (they are narrower since 31/12/2026), 0 = no button there
ServerButton(y) {
    left := right := 0
    for c in GridColors(436, y, 166, 1)
        if (Max((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 120)
            left := left ? left : 435 + A_Index, right := 435 + A_Index
    return right - left > 110 ? [left + 6, right - 6] : 0
}

; Manage tab: "none" (no server yet: Lock is grey, "No Server"), "mine", "here" (in it already: the grey
; "You're here!" instead of Join, 27/12/2026 14:38), "" (tab not shown)
OwnServerState() {
    if !(ends := ServerButton(272))
        return ""
    here := true
    for x in ends {
        c := SafePixelGetColor(x, 272), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        here := here && c >= 0 && Min(r, g, b) >= 120 && Max(r, g, b) <= 215 && Max(r, g, b) - Min(r, g, b) <= 14
    }
    if !(here || ShowsColour("green", ends[1], 272) && ShowsColour("green", ends[2], 272)) || ShowsColour("blue", 455, 335)      ; blue: Leave, the Join tab
        return ""
    grey := 0, lit := 0
    for x in ends {
        c := SafePixelGetColor(x, 335), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        lit += Max(r, g, b) >= 120, grey += Max(r, g, b) >= 120 && Max(r, g, b) - Min(r, g, b) <= 14
    }
    return lit < 2 ? "" : grey = 2 ? (here ? "" : "none") : here ? "here" : "mine"
}

; "[Open]", green, after "My Server"
OwnServerOpen() {
    n := 0
    for c in GridColors(334, 252, 58, 17)
        n += ((c >> 8) & 0xFF) >= 200 && ((c >> 16) & 0xFF) <= 140 && (c & 0xFF) <= 190
    return n >= 40
}

; The red answer under the Join tab: "here" ("You're already in this server!": its word already), "no"
; ("Please try again in 1 seconds!", a wrong ID...), "" (none)
global PARTY_ALREADY := "000000000111000000000000000000000000000000000000000000000000000011000000000000000"
    . " 000000000111100000000000000000000000000000000000000000000000000111100000000000000"
    . " 000000000111100000000000000000000000000000000000000000000000000111100000000000000"
    . " 000000000111100000000000000000000000000000000000000000000000000111100000000000000"
    . " 000000000111100000000000000000000000000000000000000000000000000111100000000000000"
    . " 000000000111100000000000000000000000000000000000000000000000000111100000000000000"
    . " 100111000111100001110011100000011110000000001110011100000001110111100011000000010"
    . " 111111100111100001111111110001111111100000011111111110000111111111100111000000111"
    . " 111111100111100001111111110011111111110000111111111110001111111111100111100000111"
    . " 111111100111100001111111100111111111110001111111111110011111111111100111110001111"
    . " 001111100111100001111000000111100001111001111000111110011110001111100011110001111"
    . " 001111100111100001110000000111100001111011110000111110011110000111100011111011110"
    . " 000111100111100001110000000111111111110011110000011110011100000111100001111011110"
    . " 001111100111100001110000000111111111100011110000111110011110000111100000111111110"
    . " 001111100111100001110000000111100000000001111000111110011110001111100000111111100"
    . " 111111100111111001110000000111111011110001111111111110011111111111100000011111100"
    . " 111111100111111001110000000011111111110000111111111110001111111111100000011111000"
    . " 111111100011111001110000000001111111110000011111111110000111111111100000001111000"
    . " 100111000000000001110000000000011111000000001110011100000001110011000000011110000"
PartyJoinAnswer() {
    rows := StrSplit(PARTY_ALREADY, " "), wide := StrLen(rows[1]), cols := wide + 2, lit := [], n := 0
    for c in GridColors(318, 452, cols, rows.Length + 4)
        lit.Push(((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) <= 110 && (c & 0xFF) <= 110), n += lit[lit.Length]
    if (n < 250)
        return ""
    least := 9999
    loop 5 {
        dy := A_Index - 1
        loop 3 {
            dx := A_Index - 1, apart := 0
            for r, line in rows
                loop parse line
                    apart += lit[(r - 1 + dy) * cols + dx + A_Index] != (A_LoopField = "1")
            least := Min(least, apart)
        }
    }
    return least <= 170 ? "here" : "no"
}

; Host: in the own server (true), made and joined when needed
PartyOwnServer() {
    static told := false, warned := false, shots := 0
    Failed(label, text) {
        path := SaveDebugCapture(label, , ++shots <= 4)
        AddToLog("Party: " text (path != "" ? " (capture: " path ")" : ""))
        CloseServers()
        return false
    }
    if !OpenServers()
        return false
    ClickPoint(PT_SERVERS_MANAGE)
    if !WaitUntil(() => OwnServerState() != "", 2500, 200)
        return Failed("PartyManage", "Servers > Manage not seen")
    if (OwnServerState() = "none") {
        AddToLog("Party: no server of your own yet, Create")
        ClickPoint(PT_SERVER_BUTTON)
        if !WaitUntil(() => OwnServerState() = "mine", 15000, 300)
            return Failed("PartyCreate", "the server was not made")
        Sleep(1000)
    }
    if (!warned && !OwnServerOpen())
        warned := true, SendAlert("Party: your server does not look open, the guests may not be able to join it (Servers > Manage > Lock Server).", true)
    if !told
        told := true, PartySendId()
    if (OwnServerState() = "here") {
        AddToLog("Party: in your own server")
        CloseServers()
        return true
    }
    AddToLog("Party: joining your own server")
    ClickPoint(PT_SERVER_BUTTON)
    if !PartyTeleported()
        return Failed("PartyOwnServer", "your own server was not joined")
    return true
}

; The lobby goes away, then a lobby is there again
PartyTeleported() {
    out := 0
    Gone() {
        out := (IsLoadingScreen() || !IsInLobby()) ? out + 1 : 0
        return out >= 3
    }
    if !WaitUntil(Gone, 20000, 300) || !WaitUntil(() => !IsLoadingScreen() && IsInLobby(), 90000, 500)
        return false
    Sleep(1500)
    CloseHolidayCalendar()
    return true
}

; The Manage window with the ID, to Discord and in Debug
PartySendId() {
    path := ""
    if (hwnd := RobloxHwnd()) && SafeWinGetClientPos(&x, &y, &w, &h, hwnd) {
        try DirCreate(DEBUG_DIR)
        path := DEBUG_DIR "\PartyServerID_" FormatTime(, "yyyyMMdd_HHmmss") ".png"
        if !CaptureRectPng(x + 165, y + 118, 485, 384, path)
            path := ""
    }
    RemoteNotify("👥 Party: your Server ID", "Under `"My Server`". The guests type it in their Party tab.", path != "" ? path : true)
}

; ==============================================================================
; The Party Invite window ("+" of the party box, top right)
; ==============================================================================
global PT_PARTY_X     := [662, 193]
global PARTY_ROWS     := [267, 325, 383, 437]      ; its Invite buttons (x 571), the 4th one half hidden
global PARTY_PLUS     := [600, 112, 98, 75]        ; client x, y, then points 2 px apart: where the "+" is looked for
; Digits of the game's font, 6 x 8 (0 to 9 = how much of each part is white), and width / height
global PARTY_DIGITS := Map(0, { grid: "169721695992950393950179950179950393695992169721", wide: 0.73 }
    , 1, { grid: "012583258999799999146899002599002599002599002583", wide: 0.44 }
    , 2, { grid: "127721695992950398630297004792059710599844499999", wide: 0.73 }
    , 4, { grid: "154045295059293059693169997699777789000059000045", wide: 0.7 }
    , 5, { grid: "199995398442897110999992333598220288996895239931", wide: 0.59 }
    , 6, { grid: "002897059974298100899852997589982189498786148951", wide: 0.65 }
    , 7, { grid: "899998444698000593004961017820049400187100186000", wide: 0.66 }
    , 8, { grid: "025941397797584279199998697378971079597689037942", wide: 0.64 }
    , 9, { grid: "049940597485972179679999013379002598459961396210", wide: 0.64 })

; Never its ends (150 and 600, 184): their colour changes all the time (27/12/2026 14:51: "2/6" on
; screen, the window not recognized). Nor the bottom: "Party invite sent!" comes over it
PartyWindowSeen() {
    return ShowsColour("green", 300, 175) && ShowsColour("green", 400, 184) && ShowsColour("green", 400, 200) && ShowsColour("green", 500, 200)
        && ShowsColour("red", 648, 193) && ShowsColour("red", 676, 193) && ShowsColour("white", 662, 193)
        && ShowsColour("dark", 300, 240) && ShowsColour("dark", 200, 227) && ShowsColour("dark", 560, 227)
}

; The light green "+" of the party box: a cross with black corners
PartyPlusSeen(&x, &y) {
    z := PARTY_PLUS, cols := z[3], px := GridColors(z[1], z[2], z[3], z[4], 2)
    Lit(i)  => ((px[i] >> 8) & 0xFF) >= 235 && ((px[i] >> 16) & 0xFF) >= 100 && ((px[i] >> 16) & 0xFF) <= 190 && (px[i] & 0xFF) <= 60
    Dark(i) => ((px[i] >> 8) & 0xFF) <= 45 && ((px[i] >> 16) & 0xFF) <= 45 && (px[i] & 0xFF) <= 60
    loop z[4] - 12 {
        row := A_Index + 5
        loop cols - 12 {
            i := row * cols + A_Index + 6
            if (Lit(i) && Lit(i - 5) && Lit(i + 5) && Lit(i - 5 * cols) && Lit(i + 5 * cols)
                && Dark(i - 5 - 5 * cols) && Dark(i + 5 - 5 * cols) && Dark(i - 5 + 5 * cols) && Dark(i + 5 + 5 * cols)) {
                x := z[1] + (A_Index + 5) * 2, y := z[2] + row * 2
                return true
            }
        }
    }
    return false
}

OpenPartyWindow() {
    static shots := 0
    if PartyWindowSeen()
        return true
    loop 2 {
        if !PartyPlusSeen(&x, &y) {
            Sleep(400)
            continue
        }
        ClickPoint([x, y])
        if WaitUntil(PartyWindowSeen, 2500, 200) {
            Sleep(400)
            return true
        }
    }
    path := SaveDebugCapture("PartyInviteWindow", , ++shots <= 3)
    AddToLog("Party: the Party Invite window did not open" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; "Party Members: 2/6" -> 2, 0 = not read (the green part, right of x 440)
PartyMembers() {
    cols := 62, rows := 19, on := []
    for c in GridColors(440, 218, cols, rows)
        on.Push(((c >> 8) & 0xFF) >= 170 && ((c >> 16) & 0xFF) <= 190)
    glyphs := [], from := 0
    loop cols + 1 {
        x := A_Index, lit := false
        if (x <= cols)
            loop rows
                lit := lit || on[(A_Index - 1) * cols + x]
        if (lit && !from)
            from := x
        else if (!lit && from)
            glyphs.Push([from, x - 1]), from := 0
    }
    while (glyphs.Length && glyphs[1][2] < 14)       ; the ":" before it
        glyphs.RemoveAt(1)
    if (glyphs.Length != 3 || PartyDigit(on, cols, rows, glyphs[3]*) != 6)
        return 0
    n := PartyDigit(on, cols, rows, glyphs[1]*)
    return (n >= 1 && n <= 6) ? n : 0
}

; The digit between two columns of a picture, -1 = none
PartyDigit(on, cols, rows, x1, x2) {
    top := 0, bottom := 0
    loop rows {
        y := A_Index
        loop x2 - x1 + 1
            if on[(y - 1) * cols + x1 + A_Index - 1] {
                top := top || y, bottom := y
                break
            }
    }
    if (!top || bottom - top < 7)
        return -1
    w := x2 - x1 + 1, h := bottom - top + 1, grid := []
    loop 8 {
        j := A_Index - 1
        loop 6 {
            i := A_Index - 1, full := 0, all := 0
            loop h {
                y := A_Index - 1, oy := Min(y + 1, (j + 1) * h / 8) - Max(y, j * h / 8)
                if (oy <= 0)
                    continue
                loop w {
                    x := A_Index - 1, ox := Min(x + 1, (i + 1) * w / 6) - Max(x, i * w / 6)
                    if (ox > 0)
                        all += ox * oy, full += on[(top + y - 1) * cols + x1 + x] ? ox * oy : 0
                }
            }
            grid.Push(9 * full / all)
        }
    }
    best := -1, least := 9999, second := 9999
    for digit, d in PARTY_DIGITS {
        apart := 20 * Abs(d.wide - w / h)
        loop parse d.grid
            apart += Abs(grid[A_Index] - A_LoopField)
        if (apart < least)
            second := least, least := apart, best := digit
        else
            second := Min(second, apart)
    }
    return (least <= 90 && second - least >= 20) ? best : -1
}

InviteSeen(y) {
    for x in [518, 625] {
        c := SafePixelGetColor(x, y)
        if !(((c >> 16) & 0xFF) >= 220 && ((c >> 8) & 0xFF) >= 160 && (c & 0xFF) <= 70)
            return false
    }
    return true
}

; "Invited": the same button, grey for a moment after the click
InvitedSeen(y) {
    for x in [518, 625] {
        c := SafePixelGetColor(x, y), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
        if (Min(r, g, b) < 80 || Max(r, g, b) > 135 || Max(r, g, b) - Min(r, g, b) > 12)
            return false
    }
    return true
}

; Host: how many are in the party now (0 = not read). sent (host's wait only): everybody of the list is
; invited, as soon as somebody new is in it, else when it is time: { next, times, listed }.
; Before 27/12/2026 21:49 the 30 s also went by when the list was empty: the guest, there 20 s
; after the host, was invited up to 30 s late
PartyRound(sent := 0, want := 6) {
    static shots := 0, last := 0, lastTick := 0
    if !OpenPartyWindow()
        return 0
    n := PartyMembers(), asked := 0
    if (IsObject(sent) && n < want) {
        free := [], listed := 0
        for y in PARTY_ROWS
            if InviteSeen(y)
                free.Push(y), listed++
            else if InvitedSeen(y)
                listed++
        if (listed > sent.listed)
            sent.next := 0, sent.times := 0
        sent.listed := listed
        if (A_TickCount >= sent.next)
            for y in free
                ClickPoint([571, y]), Sleep(400), asked++
        if asked {
            sent.next := A_TickCount + (++sent.times = 1 ? PARTY_INVITE_AGAIN : PARTY_INVITE_EVERY)
            if (asked != last || A_TickCount - lastTick >= 60000)
                last := asked, lastTick := A_TickCount, AddToLog("Party: inviting " asked " player" (asked > 1 ? "s" : "") " of your server")
            if (shots < 3)                    ; what an invited player looks like: not known yet
                shots++, SaveDebugCapture("PartyInvited", , true)
        }
    }
    ClickPoint(PT_PARTY_X)
    WaitUntil(() => !PartyWindowSeen(), 1500, 150)
    return n
}

; ==============================================================================
; Host
; ==============================================================================
; Somebody is missing, or it is time to look again: the main lobby is needed
PartyNeedsLobby() => PartyHost() && !PartyOff() && (!partyNow || partyShort || PartyDue())
PartyOff() => A_TickCount < partyOffUntil
PartyDue() => partySkipped && A_TickCount - partyAt >= PARTY_AGAIN_EVERY

; Host, Find Match: that many starts in a row without a match = Play Here once (the game may refuse a
; party in the queue: not seen yet)
global PARTY_FIND_TRIES := 3
global partyFinds := 0
PartyFindFails() {
    global partyFinds
    if (!PartyHost() || partyNow < 2 || ++partyFinds <= PARTY_FIND_TRIES)
        return false
    partyFinds := 0
    AddToLog("Party: Find Match gave no match " PARTY_FIND_TRIES " times, Play Here this time")
    return true
}

; The end of a match (Match.ahk): no Replay then
PartyBackToLobby() {
    global partyShort
    ; started with Find Match: again from the lobby, the whole party together. Its button of the end
    ; screen could take the host alone
    if (PartyHost() && !PartyOff() && partyNow >= 2 && lastStartSolo != "" && !lastStartSolo) {
        partyShort := true
        AddToLog("Party: Find Match, back to the lobby to start again together")
        return true
    }
    if !PartyNeedsLobby()
        return false
    AddToLog("Party: back to the lobby " (partyShort ? "to wait for who is missing" : "to look for the others"))
    return true
}

; In the main lobby, before the activity is started: the party full, or the wait over
PartyGather() {
    global partyNow, partyShort, partySkipped, partyAt
    if (!PartyHost() || PartyOff())
        return
    first := !partySkipped || partyShort, due := PartyDue()       ; not the first wait: a short one when it is time, else one look
    want := AppConfig.PartyPlayers, start := A_TickCount, limit := first ? AppConfig.PartyWaitMin * 60000 : due ? PARTY_AGAIN_WAIT : 0
    own := false, nextServer := 0, sent := { next: 0, times: 0, listed: 0 }, nextLog := start + 60000, n := 0, before := -1
    if limit
        AddToLog("Party: waiting for " want " players (" Round(limit / 60000) " min at most)")
    loop {
        if IsLoadingScreen() || IsVoteStartVisible() || !PartyHost()
            return
        CheckScheduledTasks(), CloseGameWindows(), CloseHolidayCalendar(), PassClickToContinue()
        loop 5                                       ; "Don't Miss Out!", several on top of one another: over the Servers window
            if !FindWeeklyPopUp()
                break
        if PlaylistDue()
            throw MatchOver("start")
        if (!own && A_TickCount >= nextServer && IsInMainLobby())
            own := PartyOwnServer(), nextServer := A_TickCount + 20000
        if (own && IsInMainLobby()) {
            n := PartyRound(sent, want)
            if (n && n != before)
                before := n, AddToLog("Party: " n " of " want " players")
            if (n >= want)
                break
        }
        if (A_TickCount - start >= limit)
            break
        if (A_TickCount >= nextLog)
            nextLog := A_TickCount + 60000, AddToLog("Party: still waiting, " (n ? n " of " want : "number of players not read") " (" (A_TickCount - start) // 60000 " min)")
        Reconnect()
        Sleep(PARTY_LOOK_EVERY)
    }
    partyNow := Max(n, 1), partyShort := false, partySkipped := n < want
    if (first || due)
        partyAt := A_TickCount
    if (n >= want)
        AddToLog("Party: everybody is here, starting")
    else if first
        RemoteNotify("👥 Party", (n ? n " of " want " players" : "Nobody seen in the party") " after " Round(limit / 60000) " min: playing on without the others.", true)
    else
        AddToLog("Party: " partyNow " of " want " players, going on")
}

; In the Stadium lobby: did the party come along? Else back to the main lobby once, then without it
PartyInStadium() {
    if (!PartyHost() || partyNow < 2 || PartyOff())
        return
    start := A_TickCount
    loop {
        if IsLoadingScreen()
            return
        n := PartyRound()
        if (n >= partyNow)
            return
        if (A_TickCount - start >= PARTY_STADIUM_WAIT)
            break
        Sleep(3000)
    }
    if !n                                   ; not read: played as it is
        return
    path := SaveDebugCapture("PartyStadium", , true)
    AddToLog("Party: " n " of " partyNow " players in the Stadium lobby" (path != "" ? " (capture: " path ")" : ""))
    if !PartyMissed(n, partyNow)
        return
    LeaveStadium()
    throw MatchOver("start")
}

; The party was full in the lobby and is not here. True: back to the main lobby for it. False: too
; many times in a row, played without it (looked at again after PARTY_AGAIN_EVERY)
PartyMissed(n, want) {
    global partyNow, partyShort, partyMiss, partyOffUntil
    if (++partyMiss < PARTY_MISS_MAX)
        return partyShort := true
    RemoteNotify("👥 Party", "The party did not follow " partyMiss " times in a row (" n " of " want " players): playing on without the others for " PARTY_AGAIN_EVERY // 60000 " min."
        . (lastStartSolo != "" && !lastStartSolo ? " Started with Find Match: untick it in the Activity tab to stay together." : ""), true)
    partyNow := 0, partyShort := false, partyMiss := 0, partyOffUntil := A_TickCount + PARTY_AGAIN_EVERY
    return false
}

; At the vote of a match, the box says "1/2": host: somebody is missing, back to the lobby
; (a Survival or a dungeon already paid for is played first). Guest: alone, the host is gone.
PartyAtVote() {
    global partyMiss, partyFinds := 0
    want := PartyGuest() ? 2 : PartyHost() && !PartyOff() ? Min(partyNow, 4) : 0          ; (the box is read up to 4)
    if (want < 2)
        return
    start := A_TickCount, n := 0
    loop {
        n := Max(n, VotePlayersLook()), box := PartyBoxLess(want)      ; its own squares: strangers do not count
        if (n >= want && !box) {
            partyMiss := 0
            return
        }
        if (A_TickCount - start >= (n ? PARTY_LOAD_WAIT : 5000))
            break
        Sleep(400)
    }
    n := box || n
    if !n
        return
    if PartyHost() {
        AddToLog("Party: " n " of " want " players in the match, somebody is missing")
        if (!PartyMissed(n, want) || StadiumPlaysSurvival() || CurrentMode() = "Dungeon" || !VoteBoxSeen())
            return
    } else
        AddToLog("Party: alone in the match, the host is not here")
    TPtoLobby()
    throw MatchOver("lobby")
}

; ==============================================================================
; Guest
; ==============================================================================
; In a lobby: in the host's server, until a match starts
GuestWait() {
    global currentActivity, playingMain, stadiumJoins, guestJoined, guestQueued := false
    ForgetActivity()
    currentActivity := "Party", playingMain := false, stadiumJoins := false
    start := A_TickCount, nextServer := 0, nextLog := start + 300000, stadiumAt := 0, dead := 0, nextKey := start + GUEST_SERVER_EVERY, there := false
    AddToLog("Party: guest, waiting for the host to start a match")
    loop {
        if IsLoadingScreen() || IsVoteStartVisible() || Seen(LoadingScreen, R_WAITING_ROOM) || Seen(LoadingScreen2) {
            AddToLog("Party: a match is starting")
            return
        }
        if (!guestQueued && Seen(MatchmakingQueue))
            guestQueued := true, AddToLog("Party: in the queue with the host (Find Match)")
        if GuestAccept()                             ; before the windows closed below
            continue
        CheckScheduledTasks(), CloseGameWindows(), CloseHolidayCalendar(), PassClickToContinue(), FindWeeklyPopUp()
        if Seen(ClaimText)
            ClickWait(400, 390, 300), PassClickToContinue(2000)
        if (PlaylistDue() || !PartyGuest())
            throw MatchOver("start")
        window := GuestWindowLook()
        GuestInvitePictures()
        if IsInMainLobby() {
            stadiumAt := 0
            if (!window && A_TickCount >= nextServer)
                nextServer := A_TickCount + ((there := GuestServer(there)) ? GUEST_SERVER_EVERY : GuestJoinWait())
        } else if IsInStadiumLobby() {
            stadiumAt := stadiumAt || A_TickCount
            ; Start pressed here (27/12/2026 21:03): the guest only waited, the host was in its own server
            fresh := !guestJoined && AppConfig.PartyServerId ~= PARTY_ID
            if (A_TickCount - stadiumAt >= (fresh ? GUEST_STADIUM_FRESH : GUEST_STADIUM_MAX)) {
                AddToLog(fresh ? "Party: in the Stadium lobby, not in the host's server: going there" : "Party: nothing started from the Stadium lobby, back to the host's server")
                LeaveStadium(), stadiumAt := 0, nextServer := 0, there := false, guestJoined := false
            } else if (A_TickCount >= nextKey)
                nextKey := A_TickCount + GUEST_SERVER_EVERY, SendInput("{space}")      ; not closed by Roblox after 20 min
        }
        ; taken along to another place (Stadium): neither a lobby nor a loading screen for a while
        dead := IsGameAlive() ? 0 : dead || A_TickCount
        if (dead && A_TickCount - dead >= 60000)
            Reconnect()
        if (A_TickCount >= nextLog)
            nextLog := A_TickCount + 300000, AddToLog("Party: still waiting for the host (" (A_TickCount - start) // 60000 " min)")
        Sleep(700)
    }
}

; In the host's server? Else joined with its ID. True: there, and the game said so.
; known: already checked since the last match
GuestServer(known := false) {
    global guestJoined, guestInviteAt, guestTries
    static told := false, toldId := false, shots := 0
    if !OpenServers()
        return false
    public := ServerIsPublic()
    if (!public && guestJoined && known) {
        CloseServers()
        return true
    }
    if !(AppConfig.PartyServerId ~= PARTY_ID) {
        if !toldId
            toldId := true, SendAlert("Party: no Server ID of the host in the Party tab. Type it there, or join the host's server yourself.")
        CloseServers()
        return guestJoined := !public            ; joined by hand: its invite is accepted too
    }
    AddToLog("Party: joining the host's server")
    ClickWait(PT_SERVERS_JOIN[1], PT_SERVERS_JOIN[2], 800)
    loop 3 {
        ClickWait(PT_SERVER_FIELD[1], PT_SERVER_FIELD[2], 300)
        SendInput("{End}{Backspace 14}")
        Sleep(150)
        for char in StrSplit(AppConfig.PartyServerId) {
            Send(char)
            Sleep(Random(60, 120))
        }
        Sleep(400)
        if ServerFieldFilled()
            break
    }
    answer := ""
    loop 4 {                                     ; "Please try again in 1 seconds!": clicked again
        ClickPoint(PT_SERVER_BUTTON)
        WaitUntil(() => (answer := PartyJoinAnswer()) != "" || !ServersSeen(), 2500, 100)
        if (answer = "no")                       ; the text may just be coming
            WaitUntil(() => (answer := PartyJoinAnswer()) = "here", 500, 100)
        if (answer = "here") {
            AddToLog("Party: already in the host's server, waiting for the invite")
            CloseServers()
            guestInviteAt := A_TickCount, guestTries := 0
            return guestJoined := true
        }
        if (answer = "" || !ServersSeen())
            break
        answer := "no"
        Sleep(1500)
    }
    ; a window over the lobby can look like a teleport: "Public Server" still there = not joined
    if ((answer != "no" || !ServersSeen()) && PartyTeleported() && !(OpenServers() && (public := ServerIsPublic()))) {
        CloseServers()
        AddToLog("Party: in the host's server, waiting for the invite")
        guestInviteAt := A_TickCount, guestTries := 0
        return guestJoined := true
    }
    path := SaveDebugCapture("PartyJoin", , ++shots <= 3)
    CloseServers()
    guestJoined := !public && answer != "no"         ; maybe there: its invite is accepted, but asked again
    guestTries++
    AddToLog("Party: the host's server was not joined (wrong ID, closed or full?), again in " GuestJoinWait() // 1000 " s" (path != "" ? " (capture: " path ")" : ""))
    if !told
        told := true, SendAlert("Party: the host's server can't be joined for now. Check the Server ID (Party tab) and that the host is in the game.", true)
    return false
}

GuestJoinWait() => Min(GUEST_JOIN_EVERY * Max(1, guestTries), GUEST_JOIN_SLOW)

; Something white typed in the Server ID field (its own text is grey)
ServerFieldFilled() {
    n := 0
    for c in GridColors(200, 279, 118, 8, 2)
        n += Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= 200
    return n >= 15
}

; "Party Invite: @... invited you to their party!", on the right of the lobby (picture of 27/12/2026 14:24)
global PT_INVITE_ACCEPT := [638, 313]
global GUEST_ACCEPT_AGAIN := 3000         ; ms between two clicks on it

GuestInviteSeen() {
    return ShowsColour("green", 604, 306) && ShowsColour("green", 672, 306) && ShowsColour("red", 688, 306) && ShowsColour("red", 756, 306)
        && ShowsColour("red", 752, 244) && ShowsColour("red", 770, 262) && ShowsColour("white", 761, 254)
        && ShowsColour("dark", 604, 300) && ShowsColour("dark", 680, 300) && ShowsColour("dark", 756, 300) && ShowsColour("dark", 680, 326)
}

; Clicks Accept, only in the server joined with the host's ID (anybody can invite in a public one).
; True: the invite was there
GuestAccept() {
    global guestInviteAt
    static last := -60000, tries := 0, shots := 0
    if (!guestJoined || !IsInLobby() || !GuestInviteSeen())
        return false
    if (A_TickCount - last < (tries < 3 ? GUEST_ACCEPT_AGAIN : 60000)) {
        Sleep(300)
        return tries < 3
    }
    tries := A_TickCount - last < 15000 ? tries + 1 : 1, last := A_TickCount
    ClickPoint(PT_INVITE_ACCEPT)
    if WaitUntil(() => !GuestInviteSeen(), 2000, 150) {
        AddToLog("Party: invite accepted"), guestInviteAt := 0
        Sleep(1500)
        SaveDebugCapture("PartyJoined", , ++shots <= 2)
    } else if (tries = 3) {
        path := SaveDebugCapture("PartyWindow", , true)
        SendAlert("Party: the invite stays open after 3 clicks on Accept (capture: " path "). Click it yourself.", true)
    }
    return true
}

; The first times in the host's server: what the invite looks like (maybe without a big green button)
GuestInvitePictures() {
    static delays := [8000, 20000, 32000, 45000, 70000, 100000], n := 0
    if (!guestInviteAt || n >= delays.Length || A_TickCount - guestInviteAt < delays[n + 1] || !IsInLobby())
        return
    n++, SaveDebugCapture("PartyWindow", , true)
}

; A window with a green button, in the lobby: maybe the party invite. Not known yet, so never
; clicked: pictures for the next version, and a message once. True: one is there
GuestWindowLook() {
    static shots := 0, last := -60000
    if !IsInLobby() || !GreenButtonSeen(&x, &y)
        return false
    if (shots < 8 && A_TickCount - last >= 15000) {
        shots++, last := A_TickCount
        path := SaveDebugCapture("PartyWindow", , true)
        AddToLog("Party: a window with a green button at " x ", " y ", not clicked (capture: " path ")")
        if (shots = 1)
            SendAlert("Party: a window the macro does not know is open (its picture is in Debug). If it is an invite, click Accept yourself.", true)
    }
    return true
}

; A plain green button at least 64 x 16 in the middle of the screen
GreenButtonSeen(&x, &y) {
    cols := 126, rows := 104, i := 0, tops := Map()
    px := GridColors(150, 150, cols, rows, 4)
    loop rows {
        row := A_Index, now := Map(), wide := 0
        loop cols {
            c := px[++i], g := (c >> 8) & 0xFF
            wide := (g >= 130 && g - ((c >> 16) & 0xFF) >= 80 && g - (c & 0xFF) >= 60) ? wide + 1 : 0
            if (wide >= 16)
                now[A_Index] := tops.Get(A_Index, 0) + 1
            if (wide >= 16 && now[A_Index] >= 4) {
                x := 150 + (A_Index - 8) * 4, y := 150 + (row - 2) * 4
                return true
            }
        }
        tops := now
    }
    return false
}

; The map read on the loading screen (Match.ahk): the guest did not choose it
PartyPicture(hex) {
    grey := []
    loop parse hex
        grey.Push(Integer("0x" A_LoopField))
    return grey
}

; How many players the party's box shows (top right of a match, user 30/12/2026): one square each, 0 = not
; read. With Find Match the numbers of the match count the strangers too, this box never does. The squares
; are lined up on the right; free = the last one is the "+" (always the same colours). The list of players
; can lie over it: the same colours, darker. No "+" and one square: something hides the others, not read.
global PARTY_BOX_PLUS  := [[758, 97, 0xBFFF00], [758, 106, 0xA3FF00], [758, 115, 0x82FF00], [749, 106, 0x98FF00], [767, 106, 0xAEFF00],
                           [749, 97, 0x141414], [767, 97, 0x141414], [749, 115, 0x141414], [767, 115, 0x141414]]
global PARTY_BOX_EDGES := [[740, 775], [698, 733], [656, 690]]       ; left and right edge of a square, from the right
PartyBoxPlayers(&free := false) {
    px := GridColors(650, 92, 136, 25), at := (x, y) => px[(y - 92) * 136 + x - 649]
    free := PartyPlusShown(at, 1, 0) || PartyPlusShown(at, 0.3, 13)
    n := 0
    loop PARTY_BOX_EDGES.Length - free {
        e := PARTY_BOX_EDGES[A_Index + free]
        if !(PartySquareEdge(at, e[1], 1) && PartySquareEdge(at, e[2], -2))
            break
        n++
    }
    return (n = 1 && !free) ? 0 : n
}
; Somebody of the party has left: fewer squares than want. Only with the "+" after them (seen so in every
; picture; three squares or more in one row: not seen yet)
PartyBoxLess(want) => (n := PartyBoxPlayers(&free)) && free && n < want ? n : 0

PartyPlusShown(at, scale, add) {
    for spot in PARTY_BOX_PLUS {
        c := at(spot[1], spot[2])
        for shift in [16, 8, 0]
            if (Abs((c >> shift & 0xFF) - (spot[3] >> shift & 0xFF) * scale - add) > 16)
                return false
    }
    return true
}

; The coloured edge of a square, 25 px of its height: a bright line whose colour changes slowly, darker
; inside (side: 1 = the inside is on the right of it, -2 = on the left, 2 px away) and outside
PartySquareEdge(at, x0, side) {
    loop 5 {
        x := x0 + [0, -1, 1, -2, 2][A_Index], last := at(x, 92), line := true
        loop 7 {
            y := 88 + A_Index * 4, c := at(x, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF, most := Max(r, g, b)
            if (most - Min(r, g, b) < 22 || Max(Abs(r - (last >> 16 & 0xFF)), Abs(g - (last >> 8 & 0xFF)), Abs(b - (last & 0xFF))) > 24
                || most - Brightest(at(x + side, y)) < 24 || most - Brightest(at(x + (side > 0 ? -3 : 3), y)) < 24) {
                line := false
                break
            }
            last := c
        }
        if line
            return true
    }
    return false
}
Brightest(c) => Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF)

; "Waiting for Players: 0/N" of the end screen: 1 = nobody else in this server, 2 = two or more, 0 = not
; read (damage texts pass over it). Its end only, always at the same place: a digit, "/", then the last
; digit, a "1" being narrower (19 px with the "/", 25 for the others; 20 pictures with "0/2", "0/1" made up).
EndPlayers() {
    cols := 88, rows := 15, colors := GridColors(476, 160, cols, rows), on := [], signs := [], sign := 0
    loop cols {
        x := A_Index, n := 0, low := 0
        loop rows {
            c := colors[(A_Index - 1) * cols + x], g := (c >> 8) & 0xFF
            if (((c >> 16) & 0xFF) >= 200 && g >= 130 && g <= 225 && (c & 0xFF) <= 90)
                n++, low += A_Index >= 9
        }
        on.Push([n, low])
        if !n
            sign := 0
        else if !sign
            signs.Push(sign := [x, x])
        else
            sign[2] := x
    }
    for i, s in signs {
        if (i = signs.Length || s[2] - s[1] < 4 || s[2] - s[1] > 13 || s[2] > 45)            ; the digit before "/"
            continue
        from := signs[i + 1][1], to := signs[i + 1][2], j := i + 1
        while (j < signs.Length && signs[j + 1][1] - to <= 3)
            to := signs[++j][2]
        ; the "/": its first columns only at the bottom; nothing after the last digit
        if (from - s[2] > 5 || on[from][1] != on[from][2] || on[from + 1][1] != on[from + 1][2] || (j < signs.Length ? signs[j + 1][1] : cols + 1) - to < 7)
            continue
        wide := to - from + 1
        if (wide >= 15 && wide <= 28)
            return wide <= 21 ? 1 : 2
    }
    return 0
}

; End screen of the host (user 27/12/2026: "check at the end of the match if somebody left"): seen before
; Next Floor / Replay, not only at the next vote. True: back to the lobby, to wait for them there
PartyGoneAtEnd() {
    static shots := 0
    if (!PartyHost() || PartyOff() || partyNow < 2)
        return false
    if (shots < 3)                                       ; the number of players on Replay: its look is not known yet
        shots++, SaveDebugCapture("PartyEnd", , true)
    loop 3 {
        if !(n := EndPlayers() = 1 ? 1 : PartyBoxLess(partyNow))
            return false
        Sleep(250)
    }
    AddToLog("Party: " n " of " partyNow " players at the end screen, somebody left")
    return PartyMissed(n, partyNow)
}

; The host can go to the next floor in 4 s, while the guest is still placing its units: the end screen is
; missed and the guest went on as in the old match, no wall, no defense (user 27/12/2026 21:21). A vote box
; once the game has started = a new match.
global guestInGame := false              ; guest: "Game started" passed, until the next match
GuestNewMatch() {
    global guestInGame
    static next := 0
    if (!guestInGame || A_TickCount < next)
        return
    next := A_TickCount + 1000
    if !(VoteBoxSeen() && IsVoteStartVisible())
        return
    Sleep(300)
    if !(VoteBoxSeen() && IsVoteStartVisible())
        return
    guestInGame := false
    ForgetStadiumWalls(), ResetRukia(), ResetBufferChains()
    SendGameKey("q")                     ; nothing left in hand
    if UpgradeTabOpened()
        ClickPoint(PT_CLOSE_UPGRADE)
    AddToLog("Party: the host has already started the next match")
    throw MatchOver("again")
}

; "Leave party?" (Leave / Cancel): a click fell on the party's box. 27/12/2026 20:29: opened by the host
; in the settings, then the click of a cannon fell on Leave: the party was gone. Always Cancel.
global PARTY_LEAVE_TITLE := "0000000000000000000000000000000000000000000000000000000000000000000000000000027BDCB72000000000000000000000000000000000000000000000000000006CDB50000000"
    . "00000000000000005DDDDDDDC50000000000000000000000000000000000000000000000000000CDDDB00000000000000000000004DDDDDDDDDD4000000000000000000000000000000000"
    . "000000000000000000DDDDB0000000000000000000001CDDDDDDDDDDC100000000000000000000000000000000000000000000000000DDDDB0000000000000000000005DDDDB77ADDDD500"
    . "000000000000000000000000000000000000000000000000DDDDB0000000000000000000006DDDC2001CDDD8004BCB529CCA50000000028BCB618CCA2004BCB617BCB602BCCCCCCCCC7039"
    . "C700000008C94018CC80000ACCC800ACCCBCCCCCC91000005CCCCCCACCCC700ACCCCACCCCC46CCCCCCCCCCC4CCCC4000004CCCC4001310003CCCC700BCCCCCCCCCCC910005CCCCCCCCCCCC"
    . "800BCCCCCCCCCC57CCCCCCCCCCC7CCCCB100009CCCC600000027CCCCC300BCCCCCCCCCCCC6002CCCCCCCCCCCCC800BCCCCCCCCCC26CCCCCCCCCCC2CCCCC70003CCCCC2000005CCCCCC9000"
    . "BCCCCCCBCCCCCC108CCCCCCCCCCCCC800BCCCCC98BC7029ACCCCCAAA506CCCCC2009CCCC8000000BCCCCC91000BCCCCA102BCCCC51CCCCC7105CCCCC800BCCCC6000100000CCCCB000001A"
    . "CCCC902CCCCC2000002CCCCA500000ACCCC40005CCCC73CCCCA10009CCCC800ACCCC1000000000CCCCB0000003CCCCC57CCCC80000001CCCC4000000ACCCC10003CCCC83CCCC800006CCCC"
    . "800ACCCC1000000000CCCCB00000007CCCCBBCCCC3000000047861000000ACCCC30005CCCC73CCCCA00008CCCC700ACCCC1000000000CCCCA00000001BCCCCCCCC90000000000000000000"
    . "ACCCC9102ACCCC51BCCCC7105CCCCC700ACCCC1000000000BCCCB000000005CCCCCCCC40000000012210000000ABBBBBB9BBBBBB108BBBBBBBBBBBBB700ABBBB1000000000ABBBB9750000"
    . "009BBBBBBA000000002BBBB3000000ABBBBBBBBBBBB6002BBBBBBBBBBBBB700ABBBB10000000008BBBBBBB4000002BBBBBB5000000006BBBB7000000ABBBBBBBBBBB910005BBBBBBBBBBBB"
    . "700ABBBB10000000004BBBBBBB50000007BBBBA1000000006BBBB8000000ABBBBBBBBBB81000005BBBBBBABBBB6009BBBB100000000006BBBBBB40000009BBBB50000000005BBBB6000000"
    . "ABBBA38AB950000000027ABA617AB920049BA500000000000037ABB81000003BBBBA100000000018BB92000000ABBBA0000000000000000000000000000000000000000000000000000000"
    . "008BBBB600000000000000000000009BBBA000000000000000000000000000000000000000000000000000000003BBBBB200000000000000000000009BBBA0000000000000000000000000"
    . "00000000000000000000000000000007BBBB7000000000000000000000009AAAA00000000000000000000000000000000000000000000000000000001AAAAA200000000000000000000000"
    . "9AAA9000000000000000000000000000000000000000000000000000000019AAA700000000000000000000000049AA40000000000000000000000000000000000000000000000000000000"
    . "016992000000000000000000000000"
global R_PARTY_LEAVE    := [435, 292, 524, 318]          ; screen: "party?" (client 400-489, 246-272)
global PT_PARTY_STAY    := [478, 344]
LeavePartySeen() {
    static title := PartyPicture(PARTY_LEAVE_TITLE)
    return LeaveWindowSeen() && GreyPictureSeen(title, R_PARTY_LEAVE, 1, 1, 0.70)
}
; From the scheduled tasks, called up to 21 times between two units: 2 s lost after each unit when the
; PC draws two games (user 27/12/2026 21:53)
global PARTY_LEAVE_EVERY := 1500         ; ms
LeavePartyTick() {
    static next := 0
    if (leavingMatch || A_TickCount < next)      ; asked by the game itself on the way to the lobby: "Going back to the lobby
        return                                   ; alone takes you out of your party!" (30/12/2026 00:45: cancelled, stuck in the match)
    next := A_TickCount + PARTY_LEAVE_EVERY
    CloseLeaveParty()
}
CloseLeaveParty() {
    if !LeavePartySeen()
        return false
    path := SaveDebugCapture("PartyLeave", , true)
    loop 3 {
        ClickPoint(PT_PARTY_STAY)
        if (gone := WaitUntil(() => !LeavePartySeen(), 1000, 100))
            break
    }
    AddToLog("Party: 'Leave party?' " (gone ? "cancelled" : "still open") (path != "" ? " (capture: " path ")" : ""))
    return true
}

; The guest does not choose the map: the Stadium is known by its "Defenses" panel too. 27/12/2026 20:35:
; its name missed on the loading screen, so no defenses, and the ability switch looked for 30 px too low
global STADIUM_PANEL := "01BDDDDC94000222222222221005ACC2012222222222222222222222222222222222222222222222222203EEEEEEEE91012222222222006EEEE50122222222222222222222222222222222"
    . "22222222222222222204EEEEEEEEEA00111000001100DEEEE4011000001210000000012211000001221000001222100000122204EEE446CEEE60000000000001EEE6300000000000000000"
    . "00001100000000000000000010000000002204FFE0001BFFD0003AEED8106FFFFEE80029DEDA2007ED4BED700005BEEC710007CEEB40003ADED9201204FFE00003FFF306FFFFFFC0BFFFFF"
    . "FD03EFFFFFE20BFFFFFFF9005FFFFFF701CFFFFFF502EFFFFFA00204FFE00100EFF43FFFFFFFF69FFFFFFB0DFFFFFFFA0CFFFFFFFF30AFFB9DE20AFFFFFFFE06FFC9CF401204FFF00100EF"
    . "F49FFE309FFA04FFF5315FFF605FFE0CFFE66EFF90AFF941001FFF912FFF26FFC520001204FFF00003FFF2CFFEBBEFF901FFF2008FFFBBDFFD0CFF7007FFC05FFFFFB14FFFBBCFFF22FFFF"
    . "FC300204FFF0001CFFD0CFFFFFFFD201FFF2008FFFFFFFE50CFF6006FFC008FFFFFA4FFFFFFFF8005EFFFFE00204FFF456DFFF609FFD10032001FFF2005FFF3002300CFF6006FFC027359F"
    . "FE1FFF700140007348FFF20104FFFFFFFFFB003FFFFDEFE001FFF2000EFFFDEFF30CFF6006FFC0CFFBBFFD0AFFFEDFF708FFCAFFF10204FFFFFFFFA00007FFFFFFF200FFF20004FFFFFFF6"
    . "0BFF6006FFC0EFFFFFF701DFFFFFFA0AFFFFFFB00201CFFFFEB50001004BEFEC6000BFB0010029DFED8007ED2002DE7028DFEC600018DFFDA2007CFED81012"
global R_STADIUM_PANEL  := [82, 350, 165, 363]           ; screen: "Defenses" (client 47-130, 304-317)
StadiumPanelSeen() {
    static title := PartyPicture(STADIUM_PANEL)
    return GreyPictureSeen(title, R_STADIUM_PANEL, 1, 1, 0.60)
}
GuestStadiumLook(mapKey) {
    global lastMapKey
    if (!PartyGuest() || mapKey != "Normal" || !WaitUntil(StadiumPanelSeen, 1500, 150))
        return mapKey
    AddToLog("Heaven's Stadium: known by its Defenses panel")
    GuestMapFound("HeavensStadium")
    return lastMapKey := "HeavensStadium"
}

GuestMapFound(mapKey) {
    global currentActivity, stadiumJoins
    if !PartyGuest()
        return
    stadium := mapKey = "HeavensStadium"
    currentActivity := stadium ? "StadiumFight" : "Party", stadiumJoins := stadium      ; the host's walls first
}

; The wave a guest leaves at, 0 = never: the host leaves its infinites, the others end by themselves.
; The Summer Event is known by its cards: its map changes (30/12/2026 00:45: left at wave 40 on Haunted Mansion)
; A portal chosen: its infinite or the portal itself, not known here: never before the usual wave 40
GuestLeaveWave() => (InStadiumMatch() || GuestInSummer() || !(at := InfiniteWaveSet())) ? 0
    : PORTALS.Has(AppConfig.Mode) ? Max(at, WAVE_LEAVE_USUAL) : at
GuestInSummer() => matchCards || lastMapKey = "HauntedAcademySummer" || AppConfig.Mode = "Summer Event"

; In a match of the Stadium, whoever started it
PlaysStadium() => IsStadiumMode(CurrentMode()) || (PartyGuest() && InStadiumMatch())

; Find Match: other players are here too, and the host goes back to its lobby at the end. Replay would
; start again with them, without the host. Known by the queue seen, else by more players than the
; party (Players of the Party tab) on a stage whose Find Match box is ticked
; (Summer Event: the number of players was not read on 30/12/2026, the box alone tells then)
GuestWithStrangers() => guestQueued || (!InStadiumMatch() && (votePlayersMost ? votePlayersMost > AppConfig.PartyPlayers : GuestInSummer())
    && PlayMatchmaking(GuestInSummer() ? "Summer Event" : AppConfig.Mode))

; The end screen of a guest: the host's click restarts the match; else its own one is needed (a
; vote). Never the Survival's "Replay (n/56 keys)": it takes a key of the guest.
global guestQueued := false               ; guest: this match came from the queue of Find Match
GuestPlayAgain() {
    if GuestWithStrangers() {
        AddToLog("Party: match of Find Match, back to the lobby to join the host again")
        ClickLobbyButton()
        throw MatchOver("lobby")
    }
    start := A_TickCount, nextSlow := 0, gone := 0, alone := 0, voted := false, loading := false
    AddToLog("Party: waiting for the host at the end screen")
    loop {
        if (loading := IsLoadingScreen()) || IsVoteStartVisible()
            break
        if (A_TickCount >= nextSlow) {
            nextSlow := A_TickCount + PLAY_AGAIN_SLOW
            if IsInLobby()
                throw MatchOver("start")
            gone := (!LobbyButtonVisible() && IsPlayerLoaded()) ? gone + 1 : 0
            if (gone >= 4)
                break
            ; "0/1": the host has left (user 29/12/2026: its Roblox had closed, 2 min here for nothing)
            ; The party's box first: a match of Find Match counts the strangers too
            if (players := PartyBoxLess(2) || EndPlayers())
                alone := players > 1 ? 0 : alone || A_TickCount
            if (alone && A_TickCount - alone >= GUEST_ALONE_WAIT) {
                AddToLog("Party: nobody else of the party here any more, back to the lobby to join the host again")
                ClickLobbyButton()
                throw MatchOver("lobby")
            }
            if (!voted && !alone && A_TickCount - start >= GUEST_VOTE_AFTER) {
                voted := true
                if (!SurvivalReplaySeen() && Seen(NextFloorText RetryText ReplayText ReplayText2, R_LOBBY_BUTTON, &x, &y))
                    ClickFound(x, y), AddToLog("Party: Replay / Next Floor")
            }
            if (A_TickCount - start >= GUEST_END_MAX) {
                AddToLog("Party: no new match after " GUEST_END_MAX // 1000 " s, back to the lobby")
                ClickLobbyButton()
                throw MatchOver("lobby")
            }
            CheckScheduledTasks()
            Reconnect()
        }
        Sleep(PLAY_AGAIN_POLL)
    }
    AddToLog("New match")
    PlayMatch(gone >= 4 ? 15000 : 100000, lastMapKey, loading)
}
