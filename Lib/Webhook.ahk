; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Webhook.ahk - Discord webhooks
; ==============================================================================
; Messages sent (System tab):
;   "Results & Alerts"  -> macro started, win / loss / left at wave, alerts
;                          (no hill, 2 HP left, no dungeon key...)
;   "Disconnect Alerts" -> disconnected / reconnected (works on its own)
; Normal activity ("Going to...", "Path 1 detected...") only goes to the log.
;
; Messages are sent in the background: the macro never waits for Discord.
; No external library: the JSON and the screenshot upload are built here.
; ==============================================================================

#Requires AutoHotkey v2.0

global WEBHOOK_URL_PATTERN := "i)^https://(?:ptb\.|canary\.)?discord(?:app)?\.com/api/webhooks/\d+/[\w-]+"
global WEBHOOK_TIMEOUT_MS  := 30000
global WEBHOOK_SCREENSHOT  := A_Temp "\beepboop_webhook.png"
global WEBHOOK_FOOTER      := "BeepBoop Macro"

global COLOR_INFO := 0x5865F2, COLOR_WIN := 0x57F287, COLOR_LOSS := 0xED4245
global COLOR_LEFT := 0xFEE75C, COLOR_ALERT := 0xE67E22, COLOR_RECONNECT := 0x2ECC71

global JSON_TRUE := { json: "true" }   ; ToJson() writes these two as true / false
global JSON_FALSE := { json: "false" }
global pendingWebhooks := []           ; requests still uploading

; Session statistics (reset at every Start)
global stats := { wins: 0, losses: 0, left: 0, disconnects: 0 }
global MacroStartTime := A_TickCount   ; Start pressed
global StageStartTime := A_TickCount   ; current match loaded in

ResetStats() {
    global stats := { wins: 0, losses: 0, left: 0, disconnects: 0 }
    global MacroStartTime := A_TickCount
}

; ==============================================================================
; Messages
; ==============================================================================
; Discord settings of the preset. Never set up in it: in a playlist, those of
; another one (PlaylistDiscord, Playlist.ahk); asked by !preset, those of the
; preset before it (PlayAskedPreset).
DiscordPrefs() {
    own := { url: Trim(AppConfig.WebhookURL), results: AppConfig.WebhookEnabled, disconnect: AppConfig.WebhookDisconnect }
    if DiscordSetUp(own)
        return own
    if (!playlist.discord && (playlist.row || playlist.resume))
        playlist.discord := PlaylistDiscord()
    return playlist.discord ? playlist.discord : own
}

DiscordSetUp(prefs) => BotMode() ? (prefs.results || prefs.disconnect) : prefs.url != ""

; Messages can be sent, but the box of this preset is off ("" = nothing to say). 30/12/2026: a preset
; added with the box off, no victory on Discord, and the test of the bot worked (user)
DiscordOffNote() {
    if (DiscordPrefs().results || !(BotMode() ? BotReady() : Trim(AppConfig.WebhookURL) != ""))
        return ""
    return "Discord: 'Results & Alerts' is OFF in " PresetLabel() " (System tab): no victory or defeat message."
}

SendStartWebhook() {
    if ((off := DiscordOffNote()) != "")
        AddToLog(off)
    fields := [Field("Activity", CurrentMode()), Field("Preset", PresetLabel())]
    if PlaylistPlaying()
        fields.Push(Field("Playlist", PlaylistText()))
    SendEmbed(MakeEmbed("▶️ Macro started", "", COLOR_INFO, fields))
}

; result: "win", "loss" or "left" (left at wave 40/50 or after 1 hour)
RecordMatchResult(result) {
    switch result {
        case "win":  stats.wins++,   title := "✅ Victory",          color := COLOR_WIN
        case "loss": stats.losses++, title := "❌ Defeat",           color := COLOR_LOSS
        default:     stats.left++,   title := "⏱️ Left the match",  color := COLOR_LEFT
    }
    AddToLog(title " - " stats.wins "W / " stats.losses "L / " stats.left " left")
    SendEmbed(MakeEmbed(title, "", color, [
        Field("Activity", CurrentMode()),
        Field("Match time", FormatDuration(StageStartTime)),
        Field("Session", FormatDuration(MacroStartTime)),
        Field("Session record", stats.wins " W · " stats.losses " L · " stats.left " left", false)
    ]), true)
    PlaylistCount()                      ; one match more for the preset being played
}

SendDisconnectWebhook() {
    stats.disconnects++
    if !DiscordPrefs().disconnect
        return
    SendEmbed(MakeEmbed("🔌 Disconnected", "Relaunching Anime Adventures...", COLOR_LOSS, [
        Field("Session", FormatDuration(MacroStartTime)),
        Field("Disconnects", stats.disconnects)
    ]), true, true)
}

SendReconnectWebhook() {
    if !DiscordPrefs().disconnect
        return
    SendEmbed(MakeEmbed("🔁 Reconnected", "Back in the game.", COLOR_RECONNECT, [
        Field("Session", FormatDuration(MacroStartTime))
    ]), false, true)
}

; Last boss of a dungeon: picture of the chests right before they are all opened
; (DungeonChests, Dungeon.ahk)
SendChestMenuWebhook() {
    AddToLog("Last room: chest menu screenshot")
    SendEmbed(MakeEmbed("🎁 Last room - chests", "Chest menu before opening the chests.", COLOR_INFO, [
        Field("Activity", CurrentMode()),
        Field("Session", FormatDuration(MacroStartTime))
    ]), true, AppConfig.DungeonCaptures)
}

; A picture of the dungeon, what was read is written on it (DungeonShot, Dungeon.ahk). The box of
; the Activity tab asks for it: sent with "Results & Alerts" off too.
SendDungeonPicture(title, path) {
    static warned := false
    if DiscordSetUp(DiscordPrefs())
        return SendEmbed(MakeEmbed(title, "", COLOR_INFO), path, true)
    if !warned
        AddToLog("Dungeon pictures: Discord is not set up (System tab), they are only kept in Debug.")
    warned := true
    return false
}

; Something needs your attention (also written to the log)
SendAlert(message, screenshot := false) {
    AddToLog(message)
    SendEmbed(MakeEmbed("⚠️ Alert", message, COLOR_ALERT, [Field("Activity", CurrentMode())]), screenshot)
}

; "Test Webhook Now" button: waits for Discord's answer
SendTestWebhook() {
    ; always with a screenshot of the macro (and Roblox inside it)
    embed := MakeEmbed("🔔 Webhook connected", "Test from BeepBoop Macro. Screenshot of the macro below.",
                       COLOR_INFO, [Field("Preset", PresetLabel())])
    return SendEmbed(embed, true, true, true)
}

; ==============================================================================
; Embeds
; ==============================================================================
MakeEmbed(title, description, color, fields := "") {
    embed := Map("title", title, "color", color,
                 "timestamp", FormatTime(A_NowUTC, "yyyy-MM-dd'T'HH:mm:ss'.000Z'"),
                 "footer", Map("text", WEBHOOK_FOOTER " • " PresetLabel()))
    if (accountName != "")                   ; several accounts: which one (AccountInside.ahk)
        embed["author"] := Map("name", accountName)
    if (description != "")
        embed["description"] := description
    if IsObject(fields)
        embed["fields"] := fields
    return embed
}

Field(name, value, inline := true) {
    return Map("name", name, "value", String(value), "inline", inline ? JSON_TRUE : JSON_FALSE)
}

FormatDuration(startTick) {
    minutes := Floor((A_TickCount - startTick) / 60000)
    return (minutes >= 60) ? Format("{}h {:02}min", minutes // 60, Mod(minutes, 60)) : minutes " min"
}

; ==============================================================================
; Sending
; ==============================================================================
; force: send even if "Results & Alerts" is off (disconnect alerts, test)
; wait : wait for Discord and return true on success (test button only)
; screenshot: true = the macro window now, or the path of a picture already taken
SendEmbed(embed, screenshot := false, force := false, wait := false) {
    static botWarned := false
    prefs := DiscordPrefs()
    if (!prefs.results && !force)
        return false
    ; "Send with: Bot" (System tab): the same messages, by the bot in its channel
    if BotMode() {
        if BotReady()
            return BotSendEmbed(embed, screenshot, wait)
        if !botWarned
            AddToLog("Discord: 'Bot' chosen but not set up (System tab > Bot Setup).")
        botWarned := true
        return false
    }
    url := prefs.url
    if (url = "")
        return false
    if !RegExMatch(url, WEBHOOK_URL_PATTERN) {
        AddToLog("Webhook URL is not a Discord webhook URL.")
        return false
    }

    payload := ToJson(Map("embeds", [embed]))
    png := MessagePicture(screenshot)
    if (png != "") {
        embed["image"] := Map("url", "attachment://screenshot.png")
        payload := ToJson(Map("embeds", [embed]))
        request := MultipartBody(payload, png)
    } else {
        request := { body: payload, contentType: "application/json" }
    }
    return PostWebhook(url, request, wait)
}

PostWebhook(url, request, wait) {
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.Open("POST", url, !wait)
        http.SetRequestHeader("Content-Type", request.contentType)
        http.SetRequestHeader("User-Agent", "BeepBoop Macro")
        http.Send(request.body)
    } catch as err {
        AddToLog("Webhook not sent: " err.Message)
        return false
    }
    if wait
        return WebhookSucceeded(http)

    pendingWebhooks.Push({ http: http, start: A_TickCount })
    SetTimer(CheckPendingWebhooks, 500)
    return true
}

; Background check of the uploads (timer)
CheckPendingWebhooks() {
    brief := BriefThread()
    i := pendingWebhooks.Length
    while (i >= 1) {
        item := pendingWebhooks[i]
        try {
            if item.http.WaitForResponse(0) {
                WebhookSucceeded(item.http, item.HasOwnProp("who") ? item.who : "Webhook")
                pendingWebhooks.RemoveAt(i)
            } else if (A_TickCount - item.start > WEBHOOK_TIMEOUT_MS) {
                AddToLogQuiet("Webhook timed out.")
                try item.http.Abort()
                pendingWebhooks.RemoveAt(i)
            }
        } catch {
            AddToLogQuiet("Webhook failed (network error).")
            pendingWebhooks.RemoveAt(i)
        }
        i--
    }
    if (pendingWebhooks.Length = 0)
        SetTimer(CheckPendingWebhooks, 0)
}

; who: "Webhook" or "Discord bot" (Remote.ahk sends with this too). Refused:
; Discord's own reason in the log (21/12/2026: "HTTP 403" alone said nothing)
global lastDiscordError := { status: 0, code: "", reason: "" }   ; last refusal (Test Bot shows it)

WebhookSucceeded(http, who := "Webhook") {
    global lastDiscordError
    try status := http.Status
    catch {
        AddToLogQuiet(who " failed (network error).")
        return false
    }
    if (status >= 200 && status < 300)
        return true
    reason := "", code := ""
    try {
        answer := JsonParse(http.ResponseText)          ; {"message": "...", "code": 50013}
        reason := answer.Has("message") ? SubStr(answer["message"], 1, 120) : ""
        code := answer.Has("code") ? answer["code"] : ""
    }
    lastDiscordError := { status: status, code: code, reason: reason }
    hint := ""
    if (who = "Discord bot" && status = 403)
        hint := " The bot needs these permissions in its channel: View Channel, Send Messages, Embed Links, Attach Files."
    else if (who = "Webhook" && status = 404)
        hint := " This webhook was deleted: make a new one (System tab)."
    AddToLogQuiet(who " refused by Discord (HTTP " status (reason != "" ? ": " reason : "") (code != "" ? ", code " code : "") ")." hint)
    return false
}

; The picture of a message, as a file that MultipartBody() deletes: a picture already
; taken is copied, it stays in Debug
MessagePicture(screenshot) {
    if !InStr(screenshot, "\")
        return screenshot ? CaptureScreenshotPng() : ""
    try {
        FileCopy(screenshot, WEBHOOK_SCREENSHOT, true)
        return WEBHOOK_SCREENSHOT
    }
    return ""
}

; Screenshot of the macro window (Roblox is visible through it) as a PNG file.
; Without the macro window: Roblox only. Returns "" on failure.
CaptureScreenshotPng() {
    macro := 0
    if SafeWinGetPos(&x, &y, &w, &h, ui.win) {
        macro := ui.win.Hwnd                   ; macro window (Roblox seen through it)
    } else if ((hwnd := RobloxHwnd()) && SafeWinGetClientPos(&x, &y, &w, &h, hwnd)) {
        ; Roblox only
    } else {
        AddToLog("Webhook screenshot: no window to capture.")
        return ""
    }
    raised := RaiseGuiForCapture()
    path := CaptureRectPng(x, y, w, h, WEBHOOK_SCREENSHOT, , macro) ? WEBHOOK_SCREENSHOT : ""
    if (path = "")
        AddToLog("Webhook screenshot failed (GDI+).")
    if raised
        try SyncZOrder(WinExist("A"))    ; back to the normal order
    return path
}

; The capture copies the screen: the macro must be above Roblox at that moment,
; otherwise Roblox (title bar, borders) covers it in the picture.
RaiseGuiForCapture() {
    if !WinThere(ui.win)
        return false
    try {
        rHwnd := RobloxHwnd()
        loop 3 {
            if (rHwnd && (SafeWinGetExStyle(rHwnd) & 0x8))
                SetZOrder(rHwnd, -2)     ; HWND_NOTOPMOST
            SetZOrder(ui.win.Hwnd, -1)   ; HWND_TOPMOST
            Sleep(150)                   ; let the screen redraw
            if (!rHwnd || !RobloxIsAbove(ui.win.Hwnd, rHwnd))
                break
            AddToLogQuiet("Picture: Roblox came back over the macro, try " A_Index)
        }
        return true
    }
    return false
}

; multipart/form-data body: the JSON message + the PNG file
MultipartBody(payloadJson, pngPath) {
    boundary := "BeepBoopBoundary" A_TickCount
    head := Utf8Buffer("--" boundary "`r`n"
        . "Content-Disposition: form-data; name=`"payload_json`"`r`n"
        . "Content-Type: application/json`r`n`r`n"
        . payloadJson "`r`n"
        . "--" boundary "`r`n"
        . "Content-Disposition: form-data; name=`"files[0]`"; filename=`"screenshot.png`"`r`n"
        . "Content-Type: image/png`r`n`r`n")
    png := FileRead(pngPath, "RAW")
    try FileDelete(pngPath)
    tail := Utf8Buffer("`r`n--" boundary "--`r`n")

    body := ComObjArray(0x11, head.Size + png.Size + tail.Size)   ; VT_UI1 byte array
    pData := NumGet(ComObjValue(body), 8 + A_PtrSize, "Ptr")      ; SAFEARRAY.pvData
    offset := 0
    for part in [head, png, tail] {
        DllCall("RtlMoveMemory", "Ptr", pData + offset, "Ptr", part, "UPtr", part.Size)
        offset += part.Size
    }
    return { body: body, contentType: "multipart/form-data; boundary=" boundary }
}

Utf8Buffer(text) {
    buf := Buffer(StrPut(text, "UTF-8") - 1)
    StrPut(text, buf, buf.Size, "UTF-8")
    return buf
}

; Minimal JSON writer (Map / Array / string / number / JSON_TRUE)
ToJson(value) {
    if IsObject(value) {
        if (ObjPtr(value) = ObjPtr(JSON_TRUE) || ObjPtr(value) = ObjPtr(JSON_FALSE))
            return value.json
        parts := []
        if (value is Array) {
            for item in value
                parts.Push(ToJson(item))
            return "[" JoinStrings(parts) "]"
        }
        for key, item in value
            parts.Push(JsonString(key) ":" ToJson(item))
        return "{" JoinStrings(parts) "}"
    }
    if (value is Number)
        return String(value)
    return JsonString(value)
}

JsonString(text) {
    text := StrReplace(text, "\", "\\")
    text := StrReplace(text, '"', '\"')
    text := StrReplace(text, "`r", "\r")
    text := StrReplace(text, "`n", "\n")
    text := StrReplace(text, "`t", "\t")
    return '"' text '"'
}

JoinStrings(parts, separator := ",") {
    text := ""
    for i, part in parts
        text .= (i > 1 ? separator : "") part
    return text
}
