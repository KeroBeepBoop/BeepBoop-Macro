; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/AccountTidy.ahk - takes the useless apps out of a new account (22/12/2026)
; ==============================================================================
; User: "debloat the whole account, so that there is only what the macro needs".
; Started by AccountAgent.ahk with the desktop of a new account, twice (Tidy in
; account.ini): Windows installs some of these apps after the first sign-in.
; Does nothing outside of a Windows account made by the Accounts window (IsMade)
; or on the main desktop of the PC. The apps leave this Windows account only,
; the others keep them; the Microsoft Store brings one back.
; Kept: Store, Photos, Notepad, Paint..., the codecs, the tools of the graphics
; card, and Xbox Game Bar (without it Windows asks for an app over the game).
; What starts with Windows, the weather, the notifications: AccountSetup.ahk.
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Ignore
#NoTrayIcon
#Include %A_ScriptDir%\SecondDesktopCheck.ahk
#Include %A_ScriptDir%\AccountTools.ahk

global ACCOUNT_INI := A_ScriptDir "\Settings\account.ini"
global TIDY_MAX_S  := 900
global USELESS := ["Clipchamp.Clipchamp", "Microsoft.549981C3F5F10", "Microsoft.BingNews", "Microsoft.BingSearch", "Microsoft.BingWeather", "Microsoft.Copilot",
    "Microsoft.GamingApp", "Microsoft.GetHelp", "Microsoft.Getstarted", "Microsoft.MicrosoftOfficeHub", "Microsoft.MicrosoftSolitaireCollection",
    "Microsoft.MicrosoftStickyNotes", "Microsoft.MixedReality.Portal", "Microsoft.Office.OneNote", "Microsoft.OutlookForWindows", "Microsoft.People",
    "Microsoft.PowerAutomateDesktop", "Microsoft.SkypeApp", "Microsoft.StartExperiencesApp", "Microsoft.Todos", "Microsoft.WidgetsPlatformRuntime",
    "Microsoft.Windows.DevHome", "Microsoft.WindowsAlarms", "Microsoft.WindowsCamera", "microsoft.windowscommunicationsapps", "Microsoft.WindowsFeedbackHub",
    "Microsoft.WindowsMaps", "Microsoft.WindowsSoundRecorder", "Microsoft.YourPhone", "Microsoft.ZuneMusic", "Microsoft.ZuneVideo",
    "MicrosoftCorporationII.MicrosoftFamily", "MicrosoftCorporationII.QuickAssist", "MicrosoftTeams", "MicrosoftWindows.Client.WebExperience",
    "MicrosoftWindows.CrossDevice", "MSTeams"]

Tidy()
ExitApp()

Tidy() {
    times := IniRead(ACCOUNT_INI, "Account", "Tidy", 0)
    if (!IsInteger(times) || times < 1 || !InAccountDesktop() || !IsMade(A_UserName))
        return
    PlainBackground()
    left := RemoveApps(USELESS)
    IniWrite(times - 1, ACCOUNT_INI, "Account", "Tidy")
    IniWrite(left, ACCOUNT_INI, "Account", "AppsLeft")
}

PlainBackground() {
    rgb := StrSplit(LIGHT_COLOR, " ")
    DllCall("SystemParametersInfoW", "UInt", 0x14, "UInt", 0, "Str", "", "UInt", 3)                       ; no wallpaper, kept
    DllCall("SetSysColors", "Int", 1, "Int*", 1, "UInt*", rgb[1] | rgb[2] << 8 | rgb[3] << 16)            ; the color behind it
    try RegWrite(LIGHT_COLOR, "REG_SZ", "HKCU\Control Panel\Colors", "Background")
}

; One after the other, without hurry: the macro opens at the same time. Returns
; how many are still there ("" = not known)
RemoveApps(names) {
    list := ""
    for name in names
        list .= (A_Index > 1 ? "," : "") "'" name "'"
    command := "$ErrorActionPreference = 'SilentlyContinue'; $ProgressPreference = 'SilentlyContinue'; $names = " list "; "
        . "foreach ($n in $names) { Get-AppxPackage -Name $n | Remove-AppxPackage }; "
        . "exit @(Get-AppxPackage | Where-Object { $names -contains $_.Name }).Count"
    Run('"' A_WinDir '\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "' command '"', , "Hide", &pid)
    handle := DllCall("OpenProcess", "UInt", 0x101000, "Int", 0, "UInt", pid, "Ptr"), code := ""         ; SYNCHRONIZE, QUERY_LIMITED_INFORMATION
    try ProcessSetPriority("BelowNormal", pid)
    if ProcessWaitClose(pid, TIDY_MAX_S)
        ProcessClose(pid)
    else if (handle && DllCall("GetExitCodeProcess", "Ptr", handle, "UInt*", &n := 0))
        code := n
    if handle
        DllCall("CloseHandle", "Ptr", handle)
    return code
}
