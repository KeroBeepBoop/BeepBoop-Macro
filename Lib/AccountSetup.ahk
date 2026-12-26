; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/AccountSetup.ahk "<job file>" - the administrator part of Accounts.ahk
; ==============================================================================
; Started by the Accounts window (SetUpAsAdmin), Windows asks for the approval.
; Job file: [Job] User, Name, Folder, Ahk, Password (hidden, taken out at once;
; "" = the Windows account is there already). Answer: [Result] Done / Why.
;   1. makes the Windows account: a normal one, not an administrator, its
;      password never expires. One that is there already: nothing of it changes
;      but the right to sign in over Remote Desktop (LetIn: also on Windows Home)
;   2. makes its profile folder, as its first sign-in would
;   3. a new account: turns off what the macro does not need (LightenAccount)
;   4. puts the macro in its Startup folder and on its desktop
; Something fails: the account just made is deleted, nothing is left.
; Do = delete (22/12/2026, user: "be able to delete a whole account"): closes
; its desktop, then deletes its folder in C:\Users, the Windows account and its
; macro. Only an account made here: its description in Windows says so.
; Do = signout: closes a desktop, on a Windows that has no logoff.exe.
; Do = remote / unremote: RDP Wrapper and Remote Desktop (RemoteDesktopSetup.ahk).
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#Include %A_ScriptDir%\SecondDesktopCheck.ahk
#Include %A_ScriptDir%\AccountTools.ahk
#Include %A_ScriptDir%\RemoteDesktop.ahk
#Include %A_ScriptDir%\RemoteDesktopSetup.ahk

MACRO_DIR := RegExReplace(A_ScriptDir, "i)\\Lib$")       ; AccountTools.ahk: this script is in Lib itself
global JOB_FILE := A_Args.Length ? A_Args[1] : ""
global JOBS := Map("", DoJob, "delete", DeleteJob, "signout", SignOutJob, "remote", RemoteJob, "unremote", RemoteJob)
if (JOB_FILE = "" || !FileExist(JOB_FILE) || !JOBS.Has(what := IniRead(JOB_FILE, "Job", "Do", "")))
    ExitApp(2)
ExitApp(JOBS[what]() ? 0 : 1)

DoJob() {
    Job(key) => IniRead(JOB_FILE, "Job", key, "")
    user := Job("User"), password := Job("Password"), made := false
    try IniDelete(JOB_FILE, "Job", "Password")
    try {
        if (password != "") {
            if (WindowsAccount(user).sid != "")
                throw Error("There is already a Windows account " user ".")
            MakeUser(user, Unhide(password), Job("Name"))
            made := true
            AddToGroup(user, SID_USERS)
        } else if (WindowsAccount(user).sid = "")
            throw Error("There is no Windows account " user ".")
        did := LetIn(user)
        IniWrite(did (did != "" ? OpenOnce() : ""), JOB_FILE, "Result", "Did")
        profile := MakeProfile(user)
        if made
            IniWrite(LightenAccount(profile), JOB_FILE, "Result", "Light")
        if !MakeShortcuts(profile, Job("Folder"), Job("Ahk"))
            throw Error("The macro was not put in " profile ".")
        IniWrite(1, JOB_FILE, "Result", "Done")
        return true
    } catch as e {
        if made {
            sid := WindowsAccount(user).sid
            try DeleteProfile(user, sid)
            ForgetRights(sid)
            try ThisPc().Delete("user", user)
        }
        IniWrite(RegExReplace(Trim(e.Message), "\s+", " "), JOB_FILE, "Result", "Why")
        return false
    }
}

; What the job says is looked at again here: this part can delete anything
DeleteJob() {
    user := IniRead(JOB_FILE, "Job", "User", "")
    try {
        if (user = "" || user ~= '[\\/:*?"<>|]' || user ~= "^[. ]+$")
            throw Error("No Windows account has this name: " user)
        who := WindowsAccount(user), copy := COPIES_DIR "\" user
        for dir in [who.profile, copy]
            if (dir != "" && InStr(A_ScriptDir "\", dir "\") = 1)
                throw Error("This macro is itself in the folder of " user ".")
        if (who.sid != "") {
            if (ThisPc().GetObject("user", user).Description != ACCOUNT_MARK)
                throw Error("The Windows account " user " was not made by the Accounts window.")
            if (user = A_UserName || user = SessionText(DllCall("WTSGetActiveConsoleSessionId", "UInt"), 5))
                throw Error("The Windows account " user " is the one in use.")
            SignOut(user)
            DeleteProfile(user, who.sid)
            ForgetRights(who.sid)
            ThisPc().Delete("user", user)
        }
        if DirExist(copy)
            DeleteTree(copy)
        left := ""
        for dir in [who.profile, copy]
            left .= dir != "" && DirExist(dir) ? " " dir : ""
        IniWrite(Trim(left), JOB_FILE, "Result", "Left")
        IniWrite(1, JOB_FILE, "Result", "Done")
        return true
    } catch as e {
        IniWrite(RegExReplace(Trim(e.Message), "\s+", " "), JOB_FILE, "Result", "Why")
        return false
    }
}

; Windows Home: its Remote Desktop must be open to normal accounts, once. The
; service restarts to read it: the desktops that are open come back by themselves
OpenOnce() {
    if (GroupName(SID_REMOTE) != "")
        return ""
    try {
        if !OpenToUsers(true)
            return ""
        stopped := StopRemoteDesktop()
        Sc("config TermService start= auto")
        IniWrite(stopped ? 0 : 1, JOB_FILE, "Result", "Restart")
        why := stopped ? StartRemoteDesktop() : "the service did not stop"
        return ", connection open to normal accounts" (why != "" ? ": " why : "")
    } catch as e
        return ", connection not open to normal accounts: " e.Message
}

; Windows Home: the right given to that account alone goes with it
ForgetRights(sid) {
    if (sid != "" && GroupName(SID_REMOTE) = "")
        try SignInRight(sid, false)
}

; What logoff.exe does. Never this desktop nor the main one
SignOutJob() {
    user := IniRead(JOB_FILE, "Job", "User", ""), all := WindowsSessions()
    if (!all.Has(StrLower(user)) || user = A_UserName || user = SessionText(DllCall("WTSGetActiveConsoleSessionId", "UInt"), 5))
        return false
    ok := DllCall("Wtsapi32\WTSLogoffSession", "Ptr", 0, "UInt", all[StrLower(user)].id, "Int", 0)
    IniWrite(ok ? 1 : 0, JOB_FILE, "Result", "Done")
    return ok
}

SignOut(user) {
    if (hwnd := FindWindow("AutoHotkeyGUI", OwnWindowTitle(user)))         ; it would connect again
        try ProcessClose(WinGetPID(hwnd))
    loop 120 {                                                             ; 60 s
        all := WindowsSessions()
        if !all.Has(StrLower(user))
            return
        if (Mod(A_Index, 40) = 1)
            DllCall("Wtsapi32\WTSLogoffSession", "Ptr", 0, "UInt", all[StrLower(user)].id, "Int", 0)
        Sleep(500)
    }
    throw Error("The desktop of " user " does not close. Restart the PC, then delete it again.")
}

; Windows' own way. It lets go of the files a moment after the sign-out
DeleteProfile(user, sid) {
    start := A_TickCount
    while (ProfileOf(sid) != "") {
        if DllCall("userenv\DeleteProfileW", "Str", sid, "Ptr", 0, "Ptr", 0)
            return
        why := A_LastError
        if (A_TickCount - start > 60000)
            throw Error("Windows still uses the files of " user " (error " why "). Restart the PC, then delete it again.")
        Sleep(1000)
    }
}

; A folder with all that is in it. A link to another folder is taken away, never
; followed: what is behind it is not part of the account
DeleteTree(dir) {
    if !(DllCall("GetFileAttributesW", "Str", dir, "UInt") & 0x400)        ; REPARSE_POINT
        loop files dir "\*", "FD" {
            if InStr(A_LoopFileAttrib, "D")
                DeleteTree(A_LoopFileFullPath)
            else {
                DllCall("SetFileAttributesW", "Str", A_LoopFileFullPath, "UInt", 0x80)       ; read-only: refused
                DllCall("DeleteFileW", "Str", A_LoopFileFullPath)
            }
        }
    DllCall("SetFileAttributesW", "Str", dir, "UInt", 0x80)
    DllCall("RemoveDirectoryW", "Str", dir)
}

ThisPc() => ComObjGet("WinNT://" A_ComputerName ",computer")

MakeUser(user, password, name) {
    account := ThisPc().Create("user", user)
    account.SetPassword(password)
    account.SetInfo()                                              ; made here
    account.FullName := name
    account.Description := ACCOUNT_MARK
    account.UserFlags := account.UserFlags | 0x10000               ; its password never expires (Windows: 42 days)
    account.SetInfo()
}


; Its folder in C:\Users, made now if it never signed in
MakeProfile(user) {
    who := WindowsAccount(user)
    if (who.profile = "" || !DirExist(who.profile)) {
        path := Buffer(520, 0)
        result := DllCall("userenv\CreateProfile", "Str", who.sid, "Str", user, "Ptr", path, "UInt", 260, "Int")
        if (result < 0 && result != -2147024713)                   ; 0x800700B7: there already
            throw OSError(result)
        who := WindowsAccount(user)
    }
    if (who.profile = "")
        throw Error("Windows did not make the folder of " user ".")
    return who.profile
}

; ==============================================================================
; A new account without what the macro does not need (22/12/2026, user: "only
; what it takes for the macro to work well")
; ==============================================================================
; Written in the settings file of the new account (its HKCU) before its first
; sign-in: no other account of the PC changes. Its useless apps are taken away
; from the inside: AccountTidy.ahk. Returns what went wrong, "" = nothing: the
; account works all the same
LightenAccount(profile) {
    name := "HKU\BeepBoop_" A_TickCount, reg := A_WinDir "\System32\reg.exe"
    if RunWait(reg ' load "' name '" "' profile '\NTUSER.DAT"', , "Hide")
        return "its settings file was not opened"
    refused := WriteLightSettings(name)
    loop 40 {                                          ; an antivirus may look at it for a moment
        if !RunWait(reg ' unload "' name '"', , "Hide")
            return refused
        Sleep(500)
    }
    throw Error("Windows did not let go of the settings of the new account.")          ; it could not sign in
}

; root: the HKCU of that account. Returns the names Windows refused
WriteLightSettings(root) {
    win := "Software\Microsoft\Windows\CurrentVersion\", rule := "Software\Policies\Microsoft\", tips := win "ContentDeliveryManager", refused := ""
    settings := [
        ; started with every account of the PC: tools of the sound card, of other games... (services are not touched)
        [win "Policies\Explorer", "DisableLocalMachineRun", 1],
        ; questions and offers of the first sign-in, apps Windows installs by itself, tips
        [rule "Windows\OOBE", "DisablePrivacyExperience", 1], [win "UserProfileEngagement", "ScoobeSystemSettingEnabled", 0],
        [tips, "ContentDeliveryAllowed", 0], [tips, "SilentInstalledAppsEnabled", 0], [tips, "PreInstalledAppsEnabled", 0], [tips, "OemPreInstalledAppsEnabled", 0],
        [tips, "SoftLandingEnabled", 0], [tips, "SystemPaneSuggestionsEnabled", 0], [tips, "SubscribedContent-310093Enabled", 0], [tips, "SubscribedContent-338389Enabled", 0],
        ; notifications: they come over the game
        [rule "Windows\CurrentVersion\PushNotifications", "NoToastApplicationNotification", 1],
        ; taskbar: chat, Copilot, search box, task view (Windows refuses the one of the
        ; weather, TaskbarDa: its app is removed, AccountTidy.ahk)
        [win "Explorer\Advanced", "TaskbarMn", 0], [win "Explorer\Advanced", "ShowCopilotButton", 0], [rule "Windows\WindowsCopilot", "TurnOffWindowsCopilot", 1], [rule "Windows\WindowsAI", "RemoveMicrosoftCopilotApp", 1],
        [win "Search", "SearchboxTaskbarMode", 0], [win "Explorer\Advanced", "ShowTaskViewButton", 0],
        ; Edge (to get Roblox): no welcome pages, closed when it is closed
        [rule "Edge", "HideFirstRunExperience", 1], [rule "Edge", "StartupBoostEnabled", 0], [rule "Edge", "BackgroundModeEnabled", 0],
        ; game recording, apps in the background
        [win "GameDVR", "AppCaptureEnabled", 0], ["System\GameConfigStore", "GameDVR_Enabled", 0], ["Software\Microsoft\GameBar", "UseNexusForGameBarEnabled", 0],
        [win "BackgroundAccessApplications", "GlobalUserDisabled", 1],
        ; plain dark background (AccountTidy.ahk again: the first sign-in puts a picture)
        [rule "Windows\CloudContent", "DisableWindowsSpotlightFeatures", 1], [rule "Windows\CloudContent", "DisableSpotlightCollectionOnDesktop", 1],
        ["Control Panel\Desktop", "Wallpaper", ""], ["Control Panel\Colors", "Background", LIGHT_COLOR],
        [win "Themes\Personalize", "EnableTransparency", 0], [win "Themes\Personalize", "AppsUseLightTheme", 0], [win "Themes\Personalize", "SystemUsesLightTheme", 0]]
    for s in settings {
        try RegWrite(s[3], s[3] is Integer ? "REG_DWORD" : "REG_SZ", root "\" s[1], s[2])
        catch
            refused .= " " s[2]
    }
    for key in ["Run", "RunOnce"] {                    ; OneDrive installs itself from here
        names := []
        loop reg root "\" win key, "V"
            names.Push(A_LoopRegName)
        for name in names
            try RegDelete(root "\" win key, name)
    }
    return Trim(refused)
}
