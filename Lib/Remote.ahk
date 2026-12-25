; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Remote.ahk - Discord bot commands, restarts, stuck alert (21/12/2026)
; ==============================================================================
; System tab, "Send with": Webhook (as before) or Bot. A webhook can only send.
; With a bot (each user makes his own, see BOT_GUIDE_STEPS), the messages go to the
; bot's channel and the macro reads that channel every few seconds: commands
; typed there by the owner (his Discord user ID) are run (BOT_COMMANDS).
;
; Restarts: the macro starts a new copy of itself (#SingleInstance Force closes
; this one) with "--resume" (start the activity again), "--rejoin" (relaunch
; Roblox first), "--why=..." (said on Discord). Asked by !restart / !rejoin,
; after an error during a run, or when the macro looks stuck. Lib/Watchdog.ahk
; (its own process) restarts it when it was closed by a crash or froze.
;
; Settings: Lib\Settings\discord.ini (not in the presets: the bot token must
; not leave with an exported preset). State for the watchdog: watchdog.ini.
; ==============================================================================

#Requires AutoHotkey v2.0

global DISCORD_INI   := SETTINGS_DIR "\discord.ini"
global WATCHDOG_INI  := SETTINGS_DIR "\watchdog.ini"
global WATCHDOG_FILE := A_ScriptDir "\Lib\Watchdog.ahk"
global DISCORD_API   := "https://discord.com/api/v10"
global BOT_AGENT     := "DiscordBot (https://discord.gg/9Qub28VHY3, " SubStr(MACRO_VERSION, 2) ")"
global BOT_POLL_MS   := 5000      ; channel read every 5 s
global BOT_TIMEOUT_MS := 15000
global BOT_PREFIXES  := ["!", "/"]
global HEARTBEAT_MS  := 15000     ; watchdog.ini "Beat" written this often
global STUCK_MATCH_MIN := 75      ; in a match: the macro leaves after 1 hour by itself, logs can stop while it waits
global STUCK_RESTART_AFTER_MIN := 5   ; stuck alert sent, still stuck this long after it: restart
global RESTART_MAX_PER_HOUR := 5  ; automatic restarts (errors, stuck, watchdog), then it gives up
global RESTART_TRIES   := 3       ; new copy / Roblox not started: tried again, then said on Discord
global RESTART_PAUSE_MS := 10000
global RESTART_WAIT_MS := 30000   ; a new copy closes this one within a few seconds (slow PC: more)

global remote := {
    mode: "Webhook", token: "", channel: "", owner: "", watchdog: true, stuckMin: 10,
    lastId: "", req: 0, reqStart: 0, nextPoll: 0, badToken: false, hintEmpty: false,
    paused: false, stuckAlerted: false, ignored: Map()
}
global lastLogTick := A_TickCount   ; AddToLog (Lib/Core.ahk)
global lastLogLine := ""
global matchLive := false           ; a match is being played (LoadedLoop .. MatchOver)

; Bot setup guide (System tab > Bot Setup > Setup Guide): short steps
; (21/12/2026, user: the one block of text was hard to read)
global BOT_PORTAL_URL := "https://discord.com/developers/applications"
global BOT_GUIDE_INTRO := "About 5 minutes, free. Each user makes their own bot."
global BOT_GUIDE_STEPS := [
    ["Create the bot",
     "Developer Portal (button below) > New Application > give it a name."],
    ["Copy its token",
     "Bot page > Reset Token > copy it into 'Bot token'.`nSame page: turn ON 'Message Content Intent', then Save Changes."],
    ["Add it to your server",
     "OAuth2 page > URL Generator > tick 'bot', then these permissions:`n"
     . "View Channels, Send Messages, Embed Links,`nAttach Files, Read Message History.`n"
     . "Open the link at the bottom and pick your server."],
    ["Copy the two IDs",
     "Discord: User Settings > Advanced > Developer Mode ON.`n"
     . "Right click the channel > Copy Channel ID > 'Channel ID'.`n"
     . "Right click your name > Copy User ID > 'Your user ID'."],
    ["Test it",
     "'Send with': Bot (System tab), then Test Bot: it says what is missing.`nThen type !help in the channel."]
]
global BOT_GUIDE_NOTE := "Only your user ID can give commands. Never share the token: it stays in "
    . "Lib\Settings\discord.ini (not in exported presets)."

ShowBotGuide(owner := 0) {
    steps := BOT_GUIDE_STEPS.Clone()
    steps.Push(["Keep the token secret", BOT_GUIDE_NOTE])
    PopupGuide("BeepBoop Macro - Discord bot setup", BOT_GUIDE_INTRO, steps, owner,
        [["Developer Portal", (*) => OpenBotPortal()]])
}

OpenBotPortal() {
    try Run(BOT_PORTAL_URL)
    catch as e
        AddToLog("Could not open the Discord Developer Portal: " e.Message)
}
; ==============================================================================
; Start
; ==============================================================================
InitRemote() {
    LoadRemoteSettings()
    WriteWatchdogState(Map("Pid", ProcessExist(), "Exit", 0, "Running", 0, "Paused", 0, "Session", WindowsSession(),
        "Beat", A_NowUTC, "Script", A_ScriptFullPath, "Ahk", A_AhkPath, "Enabled", remote.watchdog ? 1 : 0,
        "Orders", 1, "Note", ""))                            ; for the Accounts window (AccountInside.ahk)
    OnError(OnMacroError)
    ; No "Pause Script" in the tray menu (21/12/2026): a pause stops the timers,
    ; so the heartbeat too, and the watchdog was not told (TogglePause tells it):
    ; 3 min later it closed the macro and started it again. Pause key only.
    try A_TrayMenu.Delete("&Pause Script")
    SetTimer(RemoteHeartbeat, HEARTBEAT_MS)
    ApplyRemoteSettings()
    args := ParseRestartArgs()
    if (args.resume || args.rejoin || args.why != "")
        SetTimer(() => ResumeAfterRestart(args), -2500)
}

LoadRemoteSettings() {
    remote.mode     := IniRead(DISCORD_INI, "Discord", "Mode", "Webhook") = "Bot" ? "Bot" : "Webhook"
    remote.token    := Trim(IniRead(DISCORD_INI, "Discord", "BotToken", ""))
    remote.channel  := Trim(IniRead(DISCORD_INI, "Discord", "ChannelID", ""))
    remote.owner    := Trim(IniRead(DISCORD_INI, "Discord", "OwnerID", ""))
    remote.watchdog := IniRead(DISCORD_INI, "Restart", "Watchdog", 1) = 1
    stuck := IniRead(DISCORD_INI, "Restart", "StuckMinutes", 10)
    remote.stuckMin := IsInteger(stuck) ? Max(0, Integer(stuck)) : 10
}

SaveRemoteSettings() {
    try {
        IniWrite(remote.mode,    DISCORD_INI, "Discord", "Mode")
        IniWrite(remote.token,   DISCORD_INI, "Discord", "BotToken")
        IniWrite(remote.channel, DISCORD_INI, "Discord", "ChannelID")
        IniWrite(remote.owner,   DISCORD_INI, "Discord", "OwnerID")
        IniWrite(remote.watchdog ? 1 : 0, DISCORD_INI, "Restart", "Watchdog")
        IniWrite(remote.stuckMin, DISCORD_INI, "Restart", "StuckMinutes")
    } catch as err
        AddToLog("Discord settings not saved: " err.Message)
}

; After a change of the settings: bot reading on / off, watchdog on / off
ApplyRemoteSettings() {
    remote.badToken := false, remote.hintEmpty := false
    if BotReady() {
        if (remote.lastId = "")
            remote.lastId := SnowflakeNow()      ; older messages are not commands for this run
        SetTimer(BotPoll, 1000)
    } else {
        SetTimer(BotPoll, 0)
    }
    WriteWatchdogState(Map("Enabled", remote.watchdog ? 1 : 0))
    if remote.watchdog
        StartWatchdog()
}

BotMode() => remote.mode = "Bot"
BotReady() => BotMode() && remote.token != "" && RegExMatch(remote.channel, "^\d{15,22}$")

; Discord IDs ("snowflakes") hold their time: one of now, as a string
SnowflakeNow() {
    ms := DateDiff(A_NowUTC, "19700101", "Seconds") * 1000
    return String((ms - 1420070400000) << 22)
}

IdAfter(a, b) => StrLen(a) != StrLen(b) ? StrLen(a) > StrLen(b) : StrCompare(a, b) > 0

; ==============================================================================
; Reading the channel (timer, never waits: the macro goes on meanwhile)
; ==============================================================================
BotPoll() {
    if !BotReady() || remote.badToken
        return
    if IsObject(remote.req) {
        http := remote.req
        try done := http.WaitForResponse(0)
        catch {
            remote.req := 0, remote.nextPoll := A_TickCount + BOT_POLL_MS
            return
        }
        if !done {
            if (A_TickCount - remote.reqStart > BOT_TIMEOUT_MS) {
                try http.Abort()
                remote.req := 0, remote.nextPoll := A_TickCount + BOT_POLL_MS
            }
            return
        }
        remote.req := 0
        remote.nextPoll := A_TickCount + BOT_POLL_MS
        try BotPollAnswer(http)
        catch as err
            AddToLog("Discord bot: " err.Message)
        return
    }
    if (A_TickCount < remote.nextPoll)
        return
    try {
        http := BotOpen("GET", "/channels/" remote.channel "/messages?limit=20&after=" remote.lastId, false)
        http.Send()
        remote.req := http, remote.reqStart := A_TickCount
    } catch as err {
        remote.nextPoll := A_TickCount + BOT_POLL_MS * 3
    }
}

BotPollAnswer(http) {
    status := http.Status
    if (status = 401) {
        remote.badToken := true
        AddToLog("Discord bot: the token is refused (401). System tab > Bot Setup.")
        return
    }
    if (status = 403 || status = 404) {
        remote.nextPoll := A_TickCount + 60000
        AddToLog("Discord bot: no access to the channel (" status "). Check the Channel ID and the bot's permissions.")
        return
    }
    if (status = 429) {
        wait := 5
        try wait := Number(JsonParse(http.ResponseText)["retry_after"])
        remote.nextPoll := A_TickCount + Ceil(wait * 1000) + 500
        return
    }
    if (status != 200)
        return
    messages := JsonParse(BotText(http))
    if !(messages is Array) || !messages.Length
        return
    ; newest first: run them oldest first
    ordered := []
    for msg in messages
        ordered.InsertAt(1, msg)
    for msg in ordered {
        id := msg["id"]
        if IdAfter(id, remote.lastId)
            remote.lastId := id
        author := msg.Has("author") ? msg["author"] : Map()
        if (author.Has("bot") && author["bot"])
            continue
        text := Trim(msg.Has("content") ? msg["content"] : "")
        if (!author.Has("id") || author["id"] != remote.owner) {
            ; a wrong user ID gave no sign at all (22/12/2026): said once per account
            if (author.Has("id") && !remote.ignored.Has(author["id"]) && BotCommandName(text) != "") {
                remote.ignored[author["id"]] := true
                AddToLog("Discord bot: command ignored, " DiscordName(author) " is not the account of 'Your user ID'. If it is you, your ID is " author["id"] " (Bot Setup).")
            }
            continue
        }
        if (text = "") {
            if !remote.hintEmpty
                AddToLog("Discord bot: your messages arrive empty: turn ON 'Message Content Intent' (developer portal, Bot page).")
            remote.hintEmpty := true
            continue
        }
        RunBotCommand(AccountOrder(text), id)
    }
}

; Answer as UTF-8 (WinHttp's ResponseText may read it as another charset)
BotText(http) {
    try {
        body := http.ResponseBody
        size := body.MaxIndex() + 1
        pData := NumGet(ComObjValue(body), 8 + A_PtrSize, "Ptr")
        return StrGet(pData, size, "UTF-8")
    }
    return http.ResponseText
}

; ==============================================================================
; Commands
; ==============================================================================
global BOT_COMMANDS := [
    ["help",    "this list"],
    ["ping",    "is the macro alive?"],
    ["status",  "activity, preset, session, wins / losses, last log line"],
    ["screen",  "screenshot of the game"],
    ["preset",  "your presets. ``!preset name`` changes it (after the match)"],
    ["start",   "start the macro (Roblox in the lobby)"],
    ["stop",    "stop the macro (same as the Stop key)"],
    ["restart", "restart the macro (it starts again if it was running)"],
    ["rejoin",  "relaunch Roblox, then start again if it was running"]
]

; The command of a message ("!help" -> "help"), "" = none of BOT_COMMANDS
BotCommandName(text) {
    cmd := ""
    for p in BOT_PREFIXES
        if (SubStr(text, 1, StrLen(p)) = p)
            cmd := StrLower(RegExReplace(SubStr(text, StrLen(p) + 1), "\s.*$"))
    if (cmd = "presets")
        cmd := "preset"
    for c in BOT_COMMANDS
        if (cmd != "" && c[1] = cmd)
            return cmd
    return ""
}

RunBotCommand(text, msgId) {
    cmd := BotCommandName(text)
    if (cmd = "")
        return
    AddToLog("Discord command: !" cmd)
    switch cmd {
        case "help":
            lines := "**BeepBoop Macro commands**"
            for c in BOT_COMMANDS
                lines .= "`n``!" c[1] "`` - " c[2]
            if (accountName != "")               ; several accounts in this channel (AccountInside.ahk)
                lines .= "`nEvery account does it. Only this one: ``!" StrReplace(accountName, " ") " status``"
            BotReply(lines, msgId)
        case "ping":
            BotReply("🏓 Pong! Macro " MacroStateText() ", Roblox " (RobloxHwnd() ? "open" : "not found") ".", msgId)
        case "status":
            BotReply(StatusText(), msgId)
        case "screen":
            BotReply("📸 " MacroStateText() " - " CurrentMode(), msgId, true)
        case "preset":
            BotReply(PresetCommand(Trim(RegExReplace(text, "s)^\S+"), " `t`r`n`"'``*")), msgId)
        case "start":
            BotStart(msgId)
        case "stop":
            BotReply("⏹️ Stopping the macro." ((n := AskedPreset()) ? " Preset: " PresetText(n) "." : ""), msgId, false, true)
            StopMacro()
        case "restart":
            BotReply("🔁 Restarting the macro" (isRunning ? " (it starts again by itself)." : "."), msgId, false, true)
            RestartMacro(isRunning ? "--resume --why=command" : "--why=command")
        case "rejoin":
            BotReply("🎮 Relaunching Roblox" (isRunning ? ", then the macro starts again." : "."), msgId, false, true)
            RestartMacro("--rejoin --why=rejoin" (isRunning ? " --resume" : ""))
    }
}

MacroStateText() => !isRunning ? "stopped" : (remote.paused ? "paused" : "running")

StatusText() {
    t := "**Status:** " MacroStateText()
    t .= "`n**Activity:** " CurrentMode() "`n**Preset:** " PresetLabel() (PresetTeam() ? ", " AppConfig.InGameTeam : "")
    if (n := AskedPreset())
        t .= "`n**Next preset:** " PresetText(n)
    if PlaylistPlaying()
        t .= "`n**Playlist:** " PlaylistText()
    if isRunning {
        t .= "`n**Session:** " FormatDuration(MacroStartTime)
        t .= "`n**Record:** " stats.wins " W · " stats.losses " L · " stats.left " left · " stats.disconnects " disconnects"
        if matchLive
            t .= "`n**Match time:** " FormatDuration(StageStartTime)
    }
    t .= "`n**Last log** (" Round((A_TickCount - lastLogTick) / 1000) " s ago): " (lastLogLine = "" ? "-" : lastLogLine)
    return t
}

BotStart(msgId) {
    if isRunning
        return BotReply("Already running.", msgId)
    if !RobloxHwnd()
        return BotReply("❌ Roblox is not open. Use ``!rejoin``.", msgId)
    AlignRoblox()
    if !IsInLobby()
        return BotReply("❌ The lobby is not detected (default camera?). ``!screen`` to look, ``!rejoin`` to relaunch Roblox.", msgId, true)
    row := playlist.on ? PlaylistFirst() : 0
    BotReply("▶️ Starting " PresetText(row ? playlist.rows[row].preset : AppConfig.ActivePreset) ".", msgId)
    SetTimer(StartMacro, -50)        ; its own thread: the run never ends, this timer must
}

; !preset (user 22/12/2026): the list. !preset <name or number>: plays this one,
; at once when the macro is stopped, else after the match (AskPreset,
; Playlist.ahk). Its in-game team is loaded with it (Teams.ahk).
PresetCommand(wanted) {
    if (wanted = "")
        return PresetListText()
    found := FindPresets(wanted)
    if (found.Length != 1)
        return (found.Length ? "❓ Several presets: " : "❌ No preset: ") SubStr(wanted, 1, 40) "`n" PresetListText()
    n := found[1]
    if (n = AppConfig.ActivePreset) {
        kept := AskedPreset()                ; another one was asked: no longer
        AskPreset(0)
        return "✅ " (kept ? "Stays on " : "Already on ") PresetText(n) "."
    }
    note := playlist.on && !PlaylistRow(n) ? "`nPlaylist off: this preset is not in it." : ""
    if !isRunning {
        try PlayAskedPreset(n)
        catch as err
            return "❌ Preset not changed: " err.Message
        return "✅ Preset: " PresetText(n) "." note "`n``!start`` to play it."
    }
    AskPreset(n)
    AddToLog("Next preset: " PresetLabel(n) (matchLive ? ", after this match" : ""))
    return "⏭️ Next: " PresetText(n) (matchLive ? ", after this " (CurrentMode() = "Dungeon" ? "dungeon" : "match") : "") "." note
        . (matchLive ? "`n``!rejoin`` to change now (leaves the match)." : "")
}

PresetListText() {
    text := "**Presets**", asked := AskedPreset()
    for n in PresetNumbers()
        text .= "`n``" n "`` " PresetText(n) (n = AppConfig.ActivePreset ? " ◀ now" : n = asked ? " ◀ next" : "")
    return text "`n``!preset name`` or its number to change."
}

; "**Stadium** (Stadium Survival, Team 5)"
PresetText(n) {
    team := PresetSetting(n, "InGameTeam")
    return "**" PresetLabel(n) "** (" PresetSetting(n, "Mode") (team = TEAM_CHOICES[1] ? "" : ", " team) ")"
}

; Presets meant by a text: this name, else this number, else names that begin
; with it, else names that contain it. Spaces don't count ("blood moon").
FindPresets(wanted) {
    Name(n) => StrReplace(PresetLabel(n), " ")
    wanted := StrReplace(wanted, " ")
    for test in [(n) => StrCompare(Name(n), wanted, "Locale") = 0, (n) => String(n) = wanted,
                 (n) => InStr(Name(n), wanted, "Locale") = 1, (n) => InStr(Name(n), wanted, "Locale")] {
        found := []
        for n in PresetNumbers()
            if test(n)
                found.Push(n)
        if found.Length
            return found
    }
    return []
}

; ==============================================================================
; Sending (bot): replies, and the webhook messages in "Bot" mode
; ==============================================================================
BotOpen(method, path, wait) {
    http := ComObject("WinHttp.WinHttpRequest.5.1")
    http.Open(method, DISCORD_API path, !wait)
    if wait
        http.SetTimeouts(5000, 5000, 10000, BOT_TIMEOUT_MS)
    http.SetRequestHeader("Authorization", "Bot " remote.token)
    http.SetRequestHeader("User-Agent", BOT_AGENT)
    return http
}

; wait: before a restart / stop (this process ends right after)
BotReply(text, msgId := "", screenshot := false, wait := false) {
    msg := Map("content", SubStr(AccountTag() text, 1, 1990), "allowed_mentions", Map("parse", []))
    if (msgId != "")
        msg["message_reference"] := Map("message_id", msgId, "fail_if_not_exists", JSON_FALSE)
    return BotSend(msg, screenshot, wait)
}

BotSendEmbed(embed, screenshot, wait) {
    msg := Map("embeds", [embed], "allowed_mentions", Map("parse", []))
    return BotSend(msg, screenshot, wait, embed)
}

BotSend(msg, screenshot, wait, embed := "") {
    if !BotReady()
        return false
    png := screenshot ? CaptureScreenshotPng() : ""
    if (png != "") {
        if IsObject(embed)
            embed["image"] := Map("url", "attachment://screenshot.png")
        request := MultipartBody(ToJson(msg), png)
    } else {
        request := { body: ToJson(msg), contentType: "application/json" }
    }
    try {
        http := BotOpen("POST", "/channels/" remote.channel "/messages", wait)
        http.SetRequestHeader("Content-Type", request.contentType)
        http.Send(request.body)
    } catch as err {
        AddToLog("Discord bot message not sent: " err.Message)
        return false
    }
    if wait
        return WebhookSucceeded(http, "Discord bot")
    pendingWebhooks.Push({ http: http, start: A_TickCount, who: "Discord bot" })
    SetTimer(CheckPendingWebhooks, 500)
    return true
}

; The name of an account: "Display name (username)"
DiscordName(user) {
    name := user.Has("username") ? user["username"] : "?"
    shown := user.Has("global_name") ? user["global_name"] : ""
    return (shown != "" && shown != name) ? shown " (" name ")" : name
}

; One question to Discord, waited for. status 0: no answer. data: "" if not JSON.
BotGet(path) {
    try {
        http := BotOpen("GET", path, true)
        http.Send()
        answer := { status: http.Status, data: "" }
        try answer.data := JsonParse(BotText(http))
        return answer
    }
    return { status: 0, data: "" }
}

; The bot can send: what would still stop its commands (user 22/12/2026: a bot
; that sent everything and answered no command, with nothing to tell why). Only
; what Discord clearly says; a question without an answer is no problem found.
; mode: "Send with". who: the account that can give commands, "" = not known.
BotCommandProblems(mode, botId, guildId, &who) {
    problems := [], who := ""
    if (mode != "Bot")
        problems.Push("'Send with' is on " mode ": commands are only read with Bot.`nFix: System tab > Send with: Bot.")

    a := BotGet("/applications/@me")          ; flags: bit 18 / 19 = Message Content Intent
    if (a.status = 200 && a.data is Map && a.data.Has("flags") && IsInteger(a.data["flags"])
        && !(Integer(a.data["flags"]) & ((1 << 18) | (1 << 19))))
        problems.Push("'Message Content Intent' is OFF: your messages reach the bot empty.`n"
            . "Fix: Developer Portal > your bot > Bot page > turn it ON > Save Changes.")

    howTo := "`nFix: Discord > right click YOUR name > Copy User ID."
    u := BotGet("/users/" remote.owner)
    if (remote.owner = botId || (u.status = 200 && u.data is Map && u.data.Has("bot") && u.data["bot"])) {
        problems.Push("'Your user ID' is the ID of a bot, not yours." howTo)
    } else if (u.status = 404) {
        problems.Push("'Your user ID' is not a Discord account (maybe the ID of a server, a channel or a message)." howTo)
    } else if (u.status = 200 && u.data is Map) {
        who := DiscordName(u.data)
        if (guildId != "") {
            m := BotGet("/guilds/" guildId "/members/" remote.owner)
            if (m.status = 404 && m.data is Map && m.data.Has("code") && m.data["code"] = 10007)     ; Unknown Member
                problems.Push("'Your user ID' is " who ", who is not on the bot's server." howTo)
        }
    }

    h := BotGet("/channels/" remote.channel "/messages?limit=1")     ; the test message was just sent there
    if (h.status = 200 && h.data is Array && !h.data.Length)
        problems.Push("The bot can't read the messages of the channel.`n"
            . "Fix: Edit Channel > Permissions > the bot's role > Read Message History ON.")
    return problems
}

; "Test Bot" button, both places. owner: "Owner<hwnd> " or ""
ShowTestBot(owner := "") {
    text := TestBot(&ok)
    Popup(text, "BeepBoop Macro - Discord bot", owner (ok ? "64" : "48"))
}

; "Test Bot" button: token, channel, a message there, then what the commands
; need. Returns the text to show; ok: everything works.
TestBot(&ok := false) {
    ok := false
    if (remote.token = "")
        return "No bot token."
    if !RegExMatch(remote.channel, "^\d{15,22}$")
        return "The Channel ID must be a number (right click the channel > Copy Channel ID)."
    if !RegExMatch(remote.owner, "^\d{15,22}$")
        return "Your user ID must be a number (right click your name > Copy User ID)."
    try {
        http := BotOpen("GET", "/users/@me", true)
        http.Send()
        if (http.Status = 401)
            return "The bot token is wrong (Discord refused it)."
        me := JsonParse(BotText(http)), name := me["username"]
        http := BotOpen("GET", "/channels/" remote.channel, true)
        http.Send()
        if (http.Status != 200)
            return "Bot " name ": no access to the channel (HTTP " http.Status "). Is the bot on your server, can it see this channel?"
        channel := JsonParse(BotText(http))
    } catch as err {
        return "Network error: " err.Message
    }
    saved := remote.mode
    remote.mode := "Bot"
    try {
        sent := BotSendEmbed(MakeEmbed("🤖 Bot connected", "Type ``!help`` here for the commands. Screenshot of the macro below.",
                                       COLOR_INFO, [Field("Preset", PresetLabel())]), true, true)
        if sent {
            problems := BotCommandProblems(saved, me["id"], channel.Has("guild_id") ? channel["guild_id"] : "", &who)
            if !problems.Length {
                ok := true
                return "Bot " name " works: a message was sent in the channel, and its commands are ready.`n`n"
                    . "Type !help in that channel" (who != "" ? ", with the account " who : "") "."
            }
            text := "Bot " name " can send messages, but its commands will not work:"
            for problem in problems
                text .= "`n`n" (problems.Length > 1 ? A_Index ". " : "") problem
            return text "`n`nThen press Test Bot again."
        }
        err := lastDiscordError
        if (err.status != 403)
            return "Bot " name " could not write in the channel: Discord answered HTTP " err.status
                . (err.reason != "" ? " (" err.reason ")" : "") "."
        ; Missing Permissions (user 21/12/2026: which one?): one message per
        ; kind, the first one refused is the missing permission
        missing := "Attach Files"
        if !BotSend(Map("content", "Permission check: text OK", "allowed_mentions", Map("parse", [])), false, true)
            missing := "Send Messages"
        else if !BotSendEmbed(MakeEmbed("Permission check: embed OK", "Embed Links works.", COLOR_INFO), false, true)
            missing := "Embed Links"
        return "Bot " name " can read the channel, but Discord refused its message: the bot is missing "
            . Chr(34) missing Chr(34) " in this channel.`n`n"
            . "Fix it in Discord: Server Settings > Roles > the bot's role > turn ON " missing ".`n"
            . "Also check the channel: Edit Channel > Permissions: nothing may deny " missing " there.`n`n"
            . "Ticking boxes in the Developer Portal (URL Generator) only counts when the bot is added again "
            . "with the new link."
    } finally
        remote.mode := saved
}

; ==============================================================================
; Restarts
; ==============================================================================
ParseRestartArgs() {
    a := { resume: false, rejoin: false, why: "" }
    for arg in A_Args {
        if (arg = "--resume")
            a.resume := true
        else if (arg = "--rejoin")
            a.rejoin := true
        else if RegExMatch(arg, "^--why=(\w+)$", &m)
            a.why := m[1]
    }
    return a
}

; Starts a new copy of the macro: #SingleInstance Force closes this one
RestartMacro(args) {
    WriteWatchdogState(Map("Exit", 0))
    SetTimer(SavePreset, 0)
    try SavePreset()
    loop RESTART_TRIES {
        if ((why := MacroLoadError()) = "") {
            pid := 0
            try Run('"' A_AhkPath '" "' A_ScriptFullPath '" ' args, A_ScriptDir, , &pid)
            catch as err
                why := err.Message
            if pid {
                WaitUntil(() => !ProcessExist(pid), RESTART_WAIT_MS, 500)   ; this copy is closed here
                why := "the new copy did not start"
                try ProcessClose(pid)
            }
        }
        AddToLog("Restart: " why " (try " A_Index " of " RESTART_TRIES ")")
        if (A_Index < RESTART_TRIES)
            Sleep(RESTART_PAUSE_MS)
    }
    RemoteNotify("❌ Restart failed", why "`nThe macro was not restarted (" RESTART_TRIES " tries). Check it.", true)
    return false
}

; Would a new copy load? "" = yes, else the error (a missing / damaged file).
; Loaded only, not run, no window (/validate).
MacroLoadError() {
    if !FileExist(A_ScriptFullPath)
        return "Macro.ahk was not found"
    try {
        check := ComObject("WScript.Shell").Exec('"' A_AhkPath '" /ErrorStdOut /validate "' A_ScriptFullPath '"')
        if !WaitUntil(() => check.Status, 20000, 100) {      ; waits on a warning window
            ProcessClose(check.ProcessID)
            return ""
        }
        text := check.StdErr.ReadAll()
        if (check.ExitCode = 0 || InStr(text, "Script file not found"))
            return ""
    } catch
        return ""                        ; not checked: the start itself will tell
    text := StrReplace(Trim(RegExReplace(text, "\s+", " ")), A_ScriptDir "\")
    return "the macro does not load" (text != "" ? ": " SubStr(text, 1, 200) : "")
}

; Windows session of this process (another account, a remote desktop: another number)
WindowsSession() {
    DllCall("ProcessIdToSessionId", "UInt", ProcessExist(), "UInt*", &id := 0)
    return id
}

; Automatic restart (error, stuck): at most RESTART_MAX_PER_HOUR an hour
AutoRestart(why, detail) {
    if !CountRestart() {
        RemoteNotify("🛑 Macro stopped", detail "`nToo many restarts in one hour (" RESTART_MAX_PER_HOUR "): no restart. Check it.", true)
        return
    }
    RemoteNotify("🔁 Restarting the macro", detail, false, true)
    RestartMacro("--resume --why=" why)
}

; Restart times of the last hour (watchdog.ini, shared with the watchdog)
CountRestart() {
    keep := []
    for t in StrSplit(IniRead(WATCHDOG_INI, "State", "Restarts", ""), ",")
        if (t != "" && DateDiff(A_NowUTC, t, "Minutes") < 60)
            keep.Push(t)
    if (keep.Length >= RESTART_MAX_PER_HOUR)
        return false
    keep.Push(A_NowUTC)
    WriteWatchdogState(Map("Restarts", JoinStrings(keep)))
    return true
}

; New copy started by a restart
ResumeAfterRestart(args) {
    static reasons := Map("command", "asked on Discord", "rejoin", "asked on Discord (rejoin)", "error", "after an error",
                          "stuck", "the macro looked stuck", "crash", "the macro was closed (crash)", "hung", "the macro was frozen")
    why := reasons.Has(args.why) ? reasons[args.why] : args.why
    AddToLog("Restarted" (why != "" ? " (" why ")" : ""))
    ; the playlist goes on where it was, unless another preset was asked (Playlist.ahk)
    playlist.resume := args.resume && !PlayAskedBefore()
    if ((args.resume || args.rejoin) && !ReachLobby(args.rejoin)) {
        RemoteNotify("❌ Restart", "Restarted (" why ") but the lobby was not reached after relaunching Roblox ("
            RESTART_TRIES " tries). Macro not started.", true)
        return
    }
    if !args.resume {
        RemoteNotify("🔁 Macro restarted", why != "" ? "Reason: " why : "", false)
        return
    }
    RemoteNotify("🔁 Macro restarted", (why != "" ? "Reason: " why "`n" : "") "Starting " AppConfig.Mode " again.", false)
    SetTimer(StartMacro, -50)
}

; In the lobby? (an error / freeze may have happened in a match) Else, or with
; rejoin, Roblox launched again: RESTART_TRIES times at most. True: in the lobby.
ReachLobby(rejoin := false) {
    if (!rejoin && RobloxHwnd() && AlignRoblox() && WaitUntil(IsInLobby, 8000, 500))
        return true
    loop RESTART_TRIES {
        AddToLog("Relaunching Roblox..." (A_Index > 1 ? " (try " A_Index " of " RESTART_TRIES ")" : ""))
        ; not in the lobby: one minute more before Roblox is closed again
        if (RejoinGame() || (A_Index < RESTART_TRIES
            && WaitUntil(() => RobloxHwnd() && (KeepRobloxPlaced(), IsInLobby()), 60000, 2000)))
            return true
    }
    return false
}

; Roblox closed and launched again, wait for the lobby (as Reconnect, without
; the jump back to the main loop). True: in the lobby.
RejoinGame() {
    loop 2 {
        if RobloxHwnd()
            SafeWinClose(RobloxWin())
        Sleep(1500)
    }
    try LaunchRoblox()
    catch as err {
        AddToLog("Roblox not launched: " err.Message)
        return false
    }
    if !WaitUntil(RobloxHwnd, 45000, 1000)
        return false
    Sleep(2000)
    if RobloxHwnd()
        AlignRoblox()
    return WaitUntil(() => (KeepRobloxPlaced(), IsInLobby()), 120000, 1000)
}

; An error during a run: no error window (nobody to click it), restart instead
OnMacroError(err, mode) {
    if !isRunning || !remote.watchdog
        return 0
    try what := err.Message " (" err.What ", line " err.Line ")"
    catch
        what := String(err)
    AddToLog("Error: " what)
    SetTimer(() => AutoRestart("error", "Error: " what), -100)
    return 1
}

; Message for the user: the bot in Bot mode, else the webhook (even with
; "Results & Alerts" off: it is about the macro itself)
RemoteNotify(title, text, screenshot := false, wait := false) {
    AddToLog(title (text != "" ? ": " StrReplace(text, "`n", " ") : ""))
    embed := MakeEmbed(title, text, COLOR_ALERT, [Field("Activity", CurrentMode())])
    if BotReady()
        return BotSendEmbed(embed, screenshot, wait)
    return SendEmbed(embed, screenshot, true, wait)
}

; ==============================================================================
; Heartbeat (watchdog) & stuck alert
; ==============================================================================
WriteWatchdogState(values) {
    for key, value in values
        try IniWrite(value, WATCHDOG_INI, "State", key)
}

RemoteHeartbeat() {
    WriteWatchdogState(Map("Beat", A_NowUTC, "Running", isRunning ? 1 : 0, "Paused", remote.paused ? 1 : 0))
    if (accountName != "")                                   ; Accounts window (AccountInside.ahk)
        WriteWatchdogState(Map("Text", AccountText(), "Note", AccountNoteText()))
    CheckStuck()
}

; Pause key (Macro.ahk TogglePause): no stuck alert / freeze restart while paused
RemoteSetPaused(paused) {
    global lastLogTick
    remote.paused := paused
    lastLogTick := A_TickCount
    WriteWatchdogState(Map("Paused", paused ? 1 : 0, "Beat", A_NowUTC))
}

; No new log line for StuckMinutes (STUCK_MATCH_MIN in a match): alert with a
; screenshot; still nothing STUCK_RESTART_AFTER_MIN later: restart. Only while
; running and not paused; a new log line resets it.
CheckStuck() {
    if (!isRunning || remote.paused || remote.stuckMin <= 0) {
        remote.stuckAlerted := false
        return
    }
    limit := (matchLive ? Max(STUCK_MATCH_MIN, remote.stuckMin) : remote.stuckMin) * 60000
    quiet := A_TickCount - lastLogTick
    if (quiet < limit) {
        remote.stuckAlerted := false
        return
    }
    if !remote.stuckAlerted {
        remote.stuckAlerted := true
        RemoteNotify("⚠️ Macro stuck?", "No new log line for " Round(quiet / 60000) " min.`nLast line: " lastLogLine
            . (remote.watchdog ? "`nRestart in " STUCK_RESTART_AFTER_MIN " min if nothing changes." : ""), true)
        return
    }
    if (remote.watchdog && quiet >= limit + STUCK_RESTART_AFTER_MIN * 60000)
        AutoRestart("stuck", "No new log line for " Round(quiet / 60000) " min.")
}

; The log (AddToLog): last line and when
NoteLogLine(text) {
    global lastLogTick := A_TickCount, lastLogLine := SubStr(text, 1, 300)
}

; ==============================================================================
; Watchdog process (Lib/Watchdog.ahk)
; ==============================================================================
StartWatchdog() {
    if !FileExist(WATCHDOG_FILE)
        return
    try Run('"' A_AhkPath '" "' WATCHDOG_FILE '"', A_ScriptDir "\Lib", "Hide")
}

; Exit (Lib/Gui.ahk OnMacroExit): closed on purpose -> the watchdog lets it be.
; Reload (Stop) and Single (a restart) start a new copy: not on purpose.
RemoteOnExit(reason) {
    SetTimer(RemoteHeartbeat, 0)
    SetTimer(BotPoll, 0)
    if !(reason = "Reload" || reason = "Single")
        WriteWatchdogState(Map("Exit", 1))
}

; ==============================================================================
; Minimal JSON reader (Discord answers): Map / Array / string; numbers as
; strings (ids are too big), true = 1, false = 0, null = ""
; ==============================================================================
JsonParse(text) {
    pos := 1
    return JsonValue(text, &pos)
}

JsonSkip(t, &p) {
    while (p <= StrLen(t) && InStr(" `t`r`n", SubStr(t, p, 1)))
        p++
}

JsonValue(t, &p) {
    JsonSkip(t, &p)
    c := SubStr(t, p, 1)
    if (c = "{") {
        obj := Map(), p++
        JsonSkip(t, &p)
        if (SubStr(t, p, 1) = "}") {
            p++
            return obj
        }
        loop {
            JsonSkip(t, &p)
            key := JsonStr(t, &p)
            JsonSkip(t, &p)
            if (SubStr(t, p, 1) != ":")
                throw Error("Bad JSON (no colon at " p ")")
            p++
            obj[key] := JsonValue(t, &p)
            JsonSkip(t, &p)
            c := SubStr(t, p, 1), p++
            if (c = "}")
                return obj
            if (c != ",")
                throw Error("Bad JSON (object at " p ")")
        }
    }
    if (c = "[") {
        arr := [], p++
        JsonSkip(t, &p)
        if (SubStr(t, p, 1) = "]") {
            p++
            return arr
        }
        loop {
            arr.Push(JsonValue(t, &p))
            JsonSkip(t, &p)
            c := SubStr(t, p, 1), p++
            if (c = "]")
                return arr
            if (c != ",")
                throw Error("Bad JSON (array at " p ")")
        }
    }
    if (c = '"')
        return JsonStr(t, &p)
    if RegExMatch(t, "-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?", &m, p) && m.Pos = p {
        p += m.Len
        return m[0]
    }
    for word in ["true", "false", "null"] {
        if (SubStr(t, p, StrLen(word)) == word) {
            p += StrLen(word)
            return word = "true" ? 1 : (word = "false" ? 0 : "")
        }
    }
    throw Error("Bad JSON at " p)
}

JsonStr(t, &p) {
    if (SubStr(t, p, 1) != '"')
        throw Error("Bad JSON (string at " p ")")
    p++
    out := ""
    loop {
        q := RegExMatch(t, '["\\]', &m, p)
        if !q
            throw Error("Bad JSON (open string)")
        out .= SubStr(t, p, q - p)
        if (m[0] = '"') {
            p := q + 1
            return out
        }
        e := SubStr(t, q + 1, 1)
        switch e, true {
            case "n": out .= "`n"
            case "r": out .= "`r"
            case "t": out .= "`t"
            case "b": out .= "`b"
            case "f": out .= "`f"
            case "u":
                try out .= Chr(Integer("0x" SubStr(t, q + 2, 4)))
                p := q + 6
                continue
            default: out .= e
        }
        p := q + 2
    }
}
