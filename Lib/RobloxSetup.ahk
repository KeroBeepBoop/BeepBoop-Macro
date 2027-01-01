; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/RobloxSetup.ahk - installs Roblox in the desktop of an account (25/12/2026)
; ==============================================================================
; User: "je clique sur installer Roblox, ca ne l'installe pas". The button only
; opened the page of Roblox, and in a new Windows account its installer crashed
; each time (0xC0000409, a few seconds after its start, nothing downloaded).
;   1. the installer of Roblox, from roblox.com, under its plain name (the one of
;      the page carries a code in its name that it asks the site about first)
;   2. it did not work: the Roblox of the main desktop, copied by the Accounts
;      window (GiveRoblox) into ROBLOX_COPY, then put where the installer puts it
; Both are checked: signed by Roblox Corporation, or not used. What the installer
; wrote last goes in the log of the macro.
; ==============================================================================

#Requires AutoHotkey v2.0

global ROBLOX_INSTALLER_URL := "https://www.roblox.com/download/client?os=win"
global ROBLOX_COPY      := A_ScriptDir "\Roblox copy"     ; AccountTools.ahk: ROBLOX_COPY_NAME
global ROBLOX_LOCAL     := EnvGet("LOCALAPPDATA") "\Roblox"
global INSTALL_MAX_MS   := 600000
global COPY_BEGINS_MS   := 20000                          ; the Accounts window looks every 2 s
global COPY_MAX_MS      := 300000

; "" = Roblox is installed, else why not
InstallRoblox() {
    static going := false
    if RobloxInstalled()
        return ""
    if going
        return "it is being installed"
    going := true
    try {
        AddToLog("Installing Roblox...")
        AccountSays("Installing Roblox... (a few minutes)")
        try why := RunRobloxInstaller()
        catch as e
            why := e.Message
        if !RobloxInstalled() {
            AddToLog("The installer of Roblox did not work: " why)
            AccountSays("Copying Roblox from your main desktop...")
            try why := CopyRobloxHere()
            catch as e
                why := e.Message
        }
    } finally
        going := false
    if RobloxInstalled() {
        AddToLog("Roblox is installed")
        return ""
    }
    AddToLog("Roblox is not installed: " why)
    return why
}

RunRobloxInstaller() {
    dir := A_Temp "\BeepBoop", setup := dir "\RobloxPlayerInstaller.exe"
    DirCreate(dir)
    try FileDelete(setup)
    Download(ROBLOX_INSTALLER_URL, setup)
    if !SignedByRoblox(setup)
        return "the downloaded file is not signed by Roblox"
    start := A_TickCount, gone := 0
    Run('"' setup '"', dir, , &pid)
    loop {
        Sleep(500)
        if (ProcessExist(pid) || ProcessExist("RobloxPlayerInstaller.exe"))       ; it may start a newer copy of itself
            gone := 0
        else if !gone
            gone := A_TickCount
        else if (A_TickCount - gone > 4000)
            break
        if (A_TickCount - start > INSTALL_MAX_MS)
            break
    }
    if RobloxInstalled()
        return ""
    for line in LastInstallerLines()
        AddToLog("   its log: " line)
    return gone ? "it stopped by itself after " Round((gone - start) / 1000) " s" : "it is still open after " INSTALL_MAX_MS // 60000 " min"
}

; Last lines of the installer's own log, without what identifies somebody
LastInstallerLines(count := 5) {
    newest := "", time := 0, lines := []
    loop files ROBLOX_LOCAL "\logs\RobloxPlayerInstaller_*.log"
        if (A_LoopFileTimeModified > time)
            newest := A_LoopFilePath, time := A_LoopFileTimeModified
    if (newest = "")
        return ["none"]
    try loop parse FileRead(newest, "UTF-8"), "`n", "`r" {
        if (A_LoopField = "" || A_LoopField ~= "i)token|ticket|cookie|BTId|tracker|user ?id|https?:|LinkId")
            continue
        lines.Push(SubStr(RegExReplace(A_LoopField, "^[^\[]*\[", "["), 1, 180))
        if (lines.Length > count)
            lines.RemoveAt(1)
    }
    return lines
}

; The Accounts window reads Need in watchdog.ini and copies
CopyRobloxHere() {
    try DirDelete(ROBLOX_COPY, true)
    if DirExist(ROBLOX_COPY)
        return "the last copy could not be removed: " ROBLOX_COPY
    WriteWatchdogState(Map("Need", "roblox"))
    try {
        if !WaitUntil(() => DirExist(ROBLOX_COPY), COPY_BEGINS_MS, 500)
            return "the Accounts window is closed. Open it, then press Start again"
        if !WaitUntil(() => FileExist(ROBLOX_COPY "\done.ini"), COPY_MAX_MS, 500)
            return "the copy did not end"
        Sleep(300)                             ; written in two times
        version := IniRead(ROBLOX_COPY "\done.ini", "Copy", "Version", "")
        if !(version ~= "^version-\w+$")
            return IniRead(ROBLOX_COPY "\done.ini", "Copy", "Why", "nothing was copied")
        from := ROBLOX_COPY "\" version, to := ROBLOX_LOCAL "\Versions\" version
        if !SignedByRoblox(from "\RobloxPlayerBeta.exe")
            return "the copy is not signed by Roblox"
        DirCreate(ROBLOX_LOCAL "\Versions")
        DirCopy(from, to, true)
        RegisterRoblox(to, version)
        return ""
    } finally {
        WriteWatchdogState(Map("Need", ""))
        try DirDelete(ROBLOX_COPY, true)
    }
}

; What its installer writes: links roblox:// and roblox-player:// open it, and it
; knows its version (then it updates itself)
RegisterRoblox(dir, version, root := "HKCU\Software") {
    exe := dir "\RobloxPlayerBeta.exe"
    for link in ["roblox", "roblox-player"] {
        key := root "\Classes\" link
        RegWrite("URL: Roblox Protocol", "REG_SZ", key)
        RegWrite("", "REG_SZ", key, "URL Protocol")
        RegWrite(exe, "REG_SZ", key "\DefaultIcon")
        RegWrite('"' exe '" %1', "REG_SZ", key "\shell\open\command")
        RegWrite(version, "REG_SZ", key "\shell\open\command", "version")
    }
    key := root "\ROBLOX Corporation\Environments\roblox-player"
    RegWrite(dir "\RobloxPlayerInstaller.exe", "REG_SZ", key)
    RegWrite("www.roblox.com", "REG_SZ", key, "baseHost")
    RegWrite(version, "REG_SZ", key, "version")
    RegWrite(exe, "REG_SZ", key, "clientExe")
}

; ==============================================================================
; An update of Roblox that never ends (29/12/2026: roblox1 could not open Roblox any more)
; ==============================================================================
; Its installer downloads the new version, then looks at every Roblox that is open. The one of
; another Windows account can't be read ("Access is denied"): it stops there, and the links and
; the shortcuts still open the old version, which starts the same update again, for ever.
; The new version is whole in its folder: only what is left is done here, the links and the
; shortcuts. Nothing without the installer's own log saying both, nor with another launcher.
global UPDATE_MAX_MS := 300000       ; ms: its download, at most

; { version, dir }: downloaded, but the old one still opens. 0 = no
StuckUpdate(base := ROBLOX_LOCAL, root := "HKCU\Software") {
    logs := [], newest := 0
    loop files base "\logs\RobloxPlayerInstaller_*.log"
        logs.Push({ path: A_LoopFilePath, time: A_LoopFileTimeModified }), newest := Max(newest, A_LoopFileTimeModified)
    for entry in logs {                           ; the installer starts a second one: the last minute, not only the last file
        if (DateDiff(newest, entry.time, "Seconds") > 60)
            continue
        try text := FileRead(entry.path, "UTF-8")
        catch
            continue
        if !(InStr(text, "Download completed") && InStr(text, "FailFast") && InStr(text, "Access is denied")
            && RegExMatch(text, "version GUID: (version-\w+)", &m))
            continue
        dir := base "\Versions\" m[1], opened := ""
        try opened := RegRead(root "\Classes\roblox-player\shell\open\command")
        if !(RegExMatch(opened, 'i)^"([^"]+)\\(version-\w+)\\RobloxPlayerBeta\.exe"', &old) && old[1] = base "\Versions" && old[2] != m[1])
            continue
        whole := true
        for name in ["RobloxPlayerBeta.exe", "RobloxPlayerBeta.dll", "RobloxPlayerInstaller.exe", "AppSettings.xml", "content"]
            whole := whole && FileExist(dir "\" name) != ""
        if whole
            return { version: m[1], dir: dir }
    }
    return 0
}

; True: the new version opens from now on
FinishRobloxUpdate(base := ROBLOX_LOCAL, root := "HKCU\Software", places := 0) {
    static refused := ""
    if (!IsObject(update := StuckUpdate(base, root)) || update.version = refused)
        return false
    if !SignedByRoblox(update.dir "\RobloxPlayerBeta.exe") {
        refused := update.version
        AddToLog("Roblox's update is stuck, and its new version is not signed by Roblox: not used")
        return false
    }
    RegisterRoblox(update.dir, update.version, root)
    n := RobloxShortcuts(base, update.dir, places)
    AddToLog("Roblox's update was stuck (a Roblox is open in another Windows account): finished by the macro, " update.version " opens now" (n ? ", " n " shortcut(s) too" : ""))
    return true
}

; The shortcuts that open a Roblox of this folder open the new one. Returns how many
RobloxShortcuts(base, dir, places := 0) {
    n := 0
    if !IsObject(places)
        places := [A_Desktop, A_Programs, A_AppData "\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"]
    for place in places
        loop files place "\*Roblox*.lnk", "R" {
            try {
                link := ComObject("WScript.Shell").CreateShortcut(A_LoopFilePath)
                if !(RegExMatch(link.TargetPath, "i)^(.+)\\version-\w+\\RobloxPlayerBeta\.exe$", &m) && m[1] = base "\Versions")
                    continue
                link.TargetPath := dir "\RobloxPlayerBeta.exe"
                if InStr(link.WorkingDirectory, "\version-")
                    link.WorkingDirectory := dir
                if InStr(link.IconLocation, "\version-")
                    link.IconLocation := dir "\RobloxPlayerBeta.exe,0"
                link.Save(), n++
            }
        }
    return n
}

; After LaunchRoblox: its window comes. An update first: its download is waited for, and it is
; finished here when it gets stuck
RobloxComes(ms := 45000) {
    if WaitUntil(() => RobloxHwnd() || IsObject(StuckUpdate()), ms, 1000) && RobloxHwnd()
        return true
    if InstallerHere() {
        AddToLog("Roblox is updating...")
        WaitUntil(() => RobloxHwnd() || IsObject(StuckUpdate()) || !InstallerHere(), UPDATE_MAX_MS, 1000)
    }
    if (!RobloxHwnd() && IsObject(StuckUpdate())) {
        try LaunchRoblox()                       ; (it finishes the update first)
        catch as e
            AddToLog("Roblox not launched: " e.Message)
    }
    return WaitUntil(() => RobloxHwnd() != 0, 15000, 1000)
}

InstallerHere() {
    here := WindowsSession()
    for , session in RobloxProcesses("RobloxPlayerInstaller.exe")
        if (session = here)
            return true
    return false
}

; Windows checks the signature and whose it is
SignedByRoblox(file) {
    if !FileExist(file)
        return false
    command := "$s = Get-AuthenticodeSignature -LiteralPath '" StrReplace(file, "'", "''") "'; "
        . "if ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match 'O=Roblox Corporation,') { exit 0 }; exit 1"
    return RunWait('"' A_WinDir '\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "' command '"', , "Hide") = 0
}
