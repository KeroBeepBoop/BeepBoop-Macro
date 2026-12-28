; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Update.ahk - a newer version of the macro, from its GitHub page (25/12/2026)
; ==============================================================================
; User: "it would be good to make an auto-updater".
; Each version is a "release" of the GitHub page: its name is the version, its
; file the zip of the macro (Make Release.ahk makes both). The last one is asked
; when the macro or the Accounts window opens, then every few hours. Newer than
; this one: a button in the title bar of the macro (and once, at the opening, a
; pop-up with what is new), a line in the Accounts window. One click does it all:
;   1. the zip is downloaded beside, and checked: size and SHA-256 as GitHub says
;   2. the version in it is the one announced, and AutoHotkey can load it
;   3. the pictures the user captured again go in it (PictureFile.ahk)
;   4. the files that change are copied to Backup\<version>, then replaced. If
;      one can't be: all are put back, nothing has changed
;   5. the macro opens again, and starts again if it was playing
; Never touched: Lib\Settings, Logs, Debug. Nothing is installed without a click.
; Not looked for: in the copy of an account (it gets the files of this macro at
; its next start: CopyMacro), in the author's folder (Make Release.ahk is there).
; Used by Macro.ahk and Accounts.ahk (MACRO_VERSION, AddToLog, Popup.ahk).
; ==============================================================================

#Requires AutoHotkey v2.0

global UPDATE_REPO      := "KeroBeepBoop/BeepBoop-Macro"   ; the GitHub page of the macro: "owner/name". "" = no updates
global UPDATE_ASK       := "https://api.github.com/repos/" UPDATE_REPO "/releases/latest"
global UPDATE_PAGE      := "https://github.com/" UPDATE_REPO "/releases/latest"
global UPDATE_FROM      := "i)^https://github\.com/[\w.-]+/[\w.-]+/releases/download/"      ; the zip comes from nowhere else
global UPDATE_INI       := A_ScriptDir "\Lib\Settings\update.ini"
global UPDATE_FIRST_MS  := 2500
global UPDATE_EVERY_MS  := 4 * 3600000   ; GitHub answers 60 questions an hour for one Internet connection
global UPDATE_ANSWER_MS := 20000
global UPDATE_KEEP      := "i)^(Lib\\Settings|Logs|Debug|Backup)\\|^Make Release\.ahk$"     ; of the user or of the author: never replaced
global UPDATE_TITLE     := "BeepBoop Macro - Update"
; found: the newer version (LastVersion), 0 = none. hooks: what the macro and the Accounts window do differently
global newVersion := { found: 0, hooks: 0, ask: 0, since: 0, popup: 0, busy: false, seen: "" }

; ==============================================================================
; Is there a newer one?
; ==============================================================================
; hooks: found shows it, playing: a run is going on, again opens the new version
; (functions called as methods: they get the hooks first)
InitUpdate(hooks) {
    newVersion.hooks := hooks
    newVersion.seen := IniRead(UPDATE_INI, "Update", "At", "")
    for arg in A_Args
        if RegExMatch(arg, "^--updated=(\S+)$", &m)
            AddToLog("Updated: " m[1] " -> " MACRO_VERSION ". The files of before are in Backup\" m[1])
    if !NoUpdatesHere()
        SetTimer(AskLastVersion, -UPDATE_FIRST_MS)
}

NoUpdatesHere() => UPDATE_REPO = "" || A_IsCompiled || FileExist(A_ScriptDir "\Lib\Settings\copied.txt") || FileExist(A_ScriptDir "\Make Release.ahk")

; Never waited for: read by a timer, the macro goes on meanwhile
AskLastVersion() {
    brief := BriefThread()
    SetTimer(AskLastVersion, -UPDATE_EVERY_MS)
    if (newVersion.busy || newVersion.ask)
        return
    try newVersion.ask := AskGitHub(), newVersion.since := A_TickCount
    if newVersion.ask
        SetTimer(ReadLastVersion, 500)
}

AskGitHub() {
    http := ComObject("WinHttp.WinHttpRequest.5.1")
    http.Open("GET", UPDATE_ASK, true)
    http.SetRequestHeader("Accept", "application/vnd.github+json")
    http.Send()
    return http
}

ReadLastVersion() {
    brief := BriefThread()
    http := newVersion.ask, answer := -1
    try answer := http.WaitForResponse(0) ? http.Status : 0
    if (answer = 0 && A_TickCount - newVersion.since < UPDATE_ANSWER_MS)
        return
    SetTimer(ReadLastVersion, 0)
    newVersion.ask := 0
    if (answer <= 0) {                             ; no Internet: asked again later
        try http.Abort()
        return
    }
    try v := answer = 200 ? LastVersion(HttpText(http)) : 0
    catch as e
        return AddToLog("Updates: GitHub's answer was not understood (" e.Message ")")
    if (answer != 200)                             ; 404: no version there yet, 403: asked too often
        AddToLog("Updates: GitHub answers " answer)
    if (v && VersionAfter(v.version, MACRO_VERSION) && !(newVersion.found && newVersion.found.version = v.version)) {
        newVersion.found := v
        AddToLog("New version: " v.version " (this one is " MACRO_VERSION ")")
        newVersion.hooks.found()
    }
}

; GitHub's answer about the last release -> { version, notes, url, size, sha }.
; 0: not a version, or its zip is not there
LastVersion(text) {
    r := JsonParse(text)
    if !(r is Map && VersionParts(tag := r.Get("tag_name", "")))
        return 0
    for asset in r.Get("assets", []) {
        url := asset.Get("browser_download_url", "")
        if (asset.Get("name", "") ~= "i)\.zip$" && asset.Get("state", "") = "uploaded" && url ~= UPDATE_FROM)
            return { version: "v" LTrim(tag, "vV "), notes: r.Get("body", ""), url: url, size: Integer(asset.Get("size", 0)),
                     sha: RegExMatch(asset.Get("digest", ""), "i)^sha256:([0-9a-f]{64})$", &m) ? StrLower(m[1]) : "" }
    }
    return 0
}

; "v2.3a" -> [2, 3, 0, 1], 0 = not a version
VersionParts(text) {
    if !RegExMatch(Trim(text), "i)^v?(\d{1,6})(?:\.(\d{1,6}))?(?:\.(\d{1,6}))?([a-z]?)$", &m)
        return 0
    return [Integer(m[1]), Integer("0" m[2]), Integer("0" m[3]), m[4] = "" ? 0 : Ord(StrLower(m[4])) - 96]
}

VersionAfter(a, b) {
    a := VersionParts(a), b := VersionParts(b)
    if (!a || !b)
        return false
    loop 4
        if (a[A_Index] != b[A_Index])
            return a[A_Index] > b[A_Index]
    return false
}

; The version of the macro in a folder, "" = none
VersionIn(folder) {
    try return RegExMatch(FileRead(folder "\Macro.ahk", "UTF-8"), 'm)^global MACRO_VERSION := "([^"]+)"', &m) ? m[1] : ""
    return ""
}

; ==============================================================================
; The pop-up
; ==============================================================================
; once: at the opening, not again for a version put off with "Later"
OfferVersion(once := false) {
    v := newVersion.found
    if (!v || newVersion.busy || (newVersion.popup && !newVersion.popup.closed) || (once && IniRead(UPDATE_INI, "Update", "Later", "") = v.version))
        return
    p := PopupWindow(UPDATE_TITLE, PopupOwner())
    p.version := v.version, p.onEscape := CloseOffer
    newVersion.popup := p
    w := 480, inside := w - 2 * POP_PAD
    y := PopupBottom(PopupText(p, POP_PAD, POP_BAR_H + 16, inside, "BeepBoop Macro " v.version " is out", "FFFFFF", 12, true)) + 4
    y := PopupBottom(PopupText(p, POP_PAD, y, inside, "You have " MACRO_VERSION ". Your settings are kept."
        . (newVersion.hooks.playing() ? " The macro is playing: it stops now, and starts again by itself." : ""), POP_HELP)) + 14
    if ((notes := PlainNotes(v.notes)) != "") {
        SetFont(p.g, "s9 Norm c" POP_TEXT)
        high := PopupTextSize(p.g, notes, inside - 40).h + 14, scroll := high > 260 ? "+" : "-", high := Min(high, 260)
        p.g.Add("Text", Format("x{} y{} w{} h{} Background{}", POP_PAD, y, inside, high + 2, POP_LINE))
        box := p.g.Add("Edit", Format("x{} y{} w{} h{} ReadOnly Multi -TabStop -E0x200 {}VScroll Background{}", POP_PAD + 1, y + 1, inside - 2, high,
                       scroll, COLOR_INPUT), StrReplace(notes, "`n", "`r`n"))
        PopupDarkTheme(box)
        rect := Buffer(16, 0), DllCall("GetClientRect", "Ptr", box.Hwnd, "Ptr", rect)            ; after the theme, which puts the edges back
        NumPut("Int", 9, "Int", 6, "Int", NumGet(rect, 8, "Int") - 9, "Int", NumGet(rect, 12, "Int") - 4, rect)
        SendMessage(0x00B3, 0, rect, box)                                                       ; EM_SETRECT: room around the text
        SetFont(p.g)
        y += high + 16
    }
    PopupTitleBar(p, w)
    PopupFooter(p, y, w)
    SetFont(p.g, "s9 Norm c" POP_HELP)
    p.says := p.g.Add("Text", Format("x{} y{} w{} h20 +0x4200 Background{}", POP_PAD, y + 16, inside - 220, POP_FOOT_BG))
    SetFont(p.g)
    p.buttons := PopupFooterButtons(p, y, w, [["Update Now", true, (*) => GetNewVersion(p, v)], ["Later", false, CloseOffer]])
    PopupShow(p, w, y + POP_FOOT_H)
    if !newVersion.hooks.playing()                 ; waiting here would hold the run
        PopupWait(p)
}

; "Later", or the macro starts: nothing in front of the game (Macro.ahk
; StartMacro). This version has only its button from now on
CloseOffer(*) {
    offer := newVersion.popup
    if (!offer || offer.closed || newVersion.busy)
        return
    try IniWrite(offer.version, UPDATE_INI, "Update", "Later")
    PopupClose(offer)
}

; The text of the release without its Markdown signs, in short lines
PlainNotes(text) {
    out := ""
    loop parse Trim(StrReplace(text, "`r"), " `t`n"), "`n" {
        line := RegExReplace(RTrim(A_LoopField), "^#+\s*")
        line := RegExReplace(line, "^(\s*)[-*]\s+", "$1• ")
        line := RegExReplace(line, "\[([^\]]+)\]\([^)]*\)", "$1")
        line := RegExReplace(line, "\*\*|__|``")
        out .= RegExReplace(line, "(?<![\w*])\*([^*\s][^*]*)\*(?![\w*])", "$1") "`n"
    }
    return SubStr(Trim(RegExReplace(out, "\n{3,}", "`n`n"), "`n"), 1, 6000)
}

; "Update Now"
GetNewVersion(p, v) {
    if newVersion.busy
        return
    newVersion.busy := true, why := "", sure := "nothing was changed."
    for button in p.buttons
        button.Visible := false
    Say(text) {
        try p.says.Text := text
        Sleep(20)                                  ; drawn before what follows
    }
    try InstallVersion(v, Say)
    catch as e {
        why := e.Message
        if e.HasOwnProp("lost")
            sure := "and some files could not be put back."
        AddToLog("Update to " v.version " not done, " sure " " StrReplace(why, "`n", " "))
    }
    newVersion.busy := false
    if (why = "") {
        AddToLog("Updated to " v.version ": opening it")
        Say("Opening " v.version "...")
        newVersion.hooks.again()
        return PopupClose(p)
    }
    PopupClose(p)
    if (Popup(v.version " was not installed, " sure "`n`n" why "`n`nOpen its page, to download it yourself?", UPDATE_TITLE,
              "0x34" (newVersion.hooks.playing() ? " T60" : "")) = "Yes")                       ; T60: the run goes on after a minute
        Run(UPDATE_PAGE)
}

; Another program (the macro or the Accounts window) updated this folder since this one was opened
UpdatedMeanwhile() => IniRead(UPDATE_INI, "Update", "At", "") != newVersion.seen

; ==============================================================================
; The installation
; ==============================================================================
; say(text): what is being done. An error says why, and nothing has changed
InstallVersion(v, say) {
    if (UpdatedMeanwhile() && !VersionAfter(v.version, VersionIn(A_ScriptDir)))
        return                                     ; it is there already: only this program is still the old one
    try lock := FileOpen(UPDATE_INI ".lock", "w-rwd")
    catch
        throw Error(DirExist(A_ScriptDir "\Lib\Settings") && FileExist(UPDATE_INI ".lock") ? "An update is already going on: wait for its end."
            : "Windows does not let the macro write in its own folder:`n" A_ScriptDir "`n`nMove this folder to your Desktop, then open the macro from there.")
    dir := A_Temp "\BeepBoop_update_" A_TickCount
    try {
        DirCreate(dir)
        say("Downloading...")
        DownloadVersion(v, dir "\macro.zip")
        say("Checking...")
        new := UnpackVersion(v, dir)
        kept := PutMyPictures(new "\Lib")
        if (why := LoadError(new "\Macro.ahk")) || (FileExist(new "\Accounts.ahk") && (why := LoadError(new "\Accounts.ahk")))
            throw Error(v.version " does not open on this PC:`n" why)
        say("Installing...")
        Critical("On")                             ; Stop or Start pressed now: after the last file
        count := ReplaceFiles(new, A_ScriptDir "\Backup\" MACRO_VERSION)
        ; from here it is done: nothing below may say it is not
        if FileExist(MY_PICTURES)
            try kept ? IniWrite(v.version, MY_PICTURES, "Original", "Version") : IniDelete(MY_PICTURES, "Original")
        try IniWrite(newVersion.seen := A_NowUTC, UPDATE_INI, "Update", "At")
        AddToLog(count " files replaced by " v.version (kept ? ", your own pictures are in it (" kept ")" : ""))
    } finally {
        Critical("Off")
        lock.Close()
        try FileDelete(UPDATE_INI ".lock")
        try DirDelete(dir, true)
    }
}

DownloadVersion(v, path) {
    loop 2 {
        why := "It could not be downloaded from github.com. Check the Internet connection."
        try Download(v.url, path)
        catch
            continue
        why := "The file received from github.com is not the expected one."
        try if (FileGetSize(path) = v.size && (v.sha = "" || ShaOf(FileRead(path, "RAW")) = v.sha))
            return
    }
    throw Error(why)
}

; The folder of the macro in the zip: at its root, or in a folder of its own
UnpackVersion(v, dir) {
    try Unzip(dir "\macro.zip", dir "\new")
    catch
        throw Error("The zip on GitHub could not be opened: it is damaged. Its author has to know.")
    new := ""
    loop files dir "\new\Macro.ahk", "FR"
        if (new = "" || StrLen(A_LoopFileDir) < StrLen(new))
            new := A_LoopFileDir
    if (new = "" || !FileExist(new "\Lib\imageForCS.ahk"))
        throw Error("The file on GitHub is not a version of the macro. Its author has to know.")
    if (VersionAfter(has := VersionIn(new), v.version) || VersionAfter(v.version, has) || !VersionParts(has))
        throw Error("The file on GitHub is " (has != "" ? has : "without a version") ", not " v.version ". Its author has to know.")
    return new
}

; Would this program load? "" = yes, else the error (a missing or damaged file).
; Loaded only, not run, no window (/validate). strict: a warning is an error too
LoadError(path, strict := false) {
    if !FileExist(path)
        return RegExReplace(path, ".*\\") " was not found"
    try {
        check := ComObject("WScript.Shell").Exec('"' A_AhkPath '" /ErrorStdOut /validate "' path '"'), since := A_TickCount
        while !check.Status {
            if (A_TickCount - since > 20000) {              ; waits on a warning window
                ProcessClose(check.ProcessID)
                return strict ? "a warning shows when it opens" : ""
            }
            Sleep(100)
        }
        text := check.StdErr.ReadAll()
        if (check.ExitCode = 0 || InStr(text, "Script file not found"))
            return ""
    } catch
        return ""                        ; not checked: the start itself will tell
    text := StrReplace(Trim(RegExReplace(text, "\s+", " ")), RegExReplace(path, "[^\\]*$"))
    return "the macro does not load" (text != "" ? ": " SubStr(text, 1, 200) : "")
}

; The files that differ: kept in backup, then replaced. All or nothing.
; Returns how many
ReplaceFiles(new, backup) {
    changed := [], done := []
    loop files new "\*", "FR" {
        path := SubStr(A_LoopFilePath, StrLen(new) + 2)
        if !(path ~= UPDATE_KEEP || SameFile(A_LoopFilePath, A_ScriptDir "\" path))
            changed.Push(path)
    }
    for path in changed
        if FileExist(A_ScriptDir "\" path)
            PutFile(A_ScriptDir "\" path, backup "\" path)
    try {
        for path in changed
            done.Push(path), PutFile(new "\" path, A_ScriptDir "\" path)
        if (why := LoadError(A_ScriptDir "\Macro.ahk"))
            throw Error(why)
    } catch as e {
        lost := ""
        for path in done
            try RestoreFile(backup "\" path, A_ScriptDir "\" path)
            catch
                lost .= "`n" path
        if (lost = "")
            throw e
        err := Error(e.Message "`n`nCopy these files yourself, from " backup ":" lost)
        err.lost := lost
        throw err
    }
    return changed.Length
}

; was: the file kept before. None: it came with the new version
RestoreFile(was, path) {
    if !FileExist(was) {
        if FileExist(path)
            FileDelete(path)
    } else if !SameFile(was, path)
        PutFile(was, path)
}

SameFile(a, b) {
    if (!FileExist(b) || FileGetSize(a) != FileGetSize(b))
        return false
    x := FileRead(a, "RAW"), y := FileRead(b, "RAW")
    return x.Size = y.Size && DllCall("ntdll\RtlCompareMemory", "Ptr", x, "Ptr", y, "UPtr", x.Size, "UPtr") = x.Size
}

; Copied over the one there. An antivirus may hold it for a moment: a few tries
PutFile(from, to) {
    SplitPath(to, &name, &dir)
    DirCreate(dir)
    loop 8 {
        try {
            if InStr(FileExist(to), "R")
                FileSetAttrib("-R", to)
            return FileCopy(from, to, 1)
        } catch as e
            why := e.Message
        Sleep(250)
    }
    throw Error(name " could not be written:`n" why)
}
