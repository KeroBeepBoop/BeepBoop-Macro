; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/AccountTools.ahk - several accounts at once: the work behind the window
; ==============================================================================
; Used by Accounts.ahk. An account = a Windows account of this PC:
;   user     its Windows name (section of accounts.ini)
;   name     shown in the window, by its macro and on Discord
;   rdp      the user's own Remote Desktop file for it. "" = made by the window:
;            its password is kept here, only this Windows account can read it
;   own      an account with such a file: 1 = shown in our window all the same
;            (AccountWindow.ahk), 0 = in the one of Windows, "" = not asked yet
;   folder   its macro: a copy of it in C:\ProgramData\BeepBoop\<user>, or this
;            folder: when it is in the profile of that account, or when the
;            account is set up and has no copy (this folder was moved)
; accounts.ini is in the profile of the Windows account that opens the window,
; not in the macro's folder: it never leaves with it.
; Nothing here needs an administrator: AccountSetup.ahk does, asked by AdminJob.
; Can Windows open several desktops on this PC: RemoteDesktop.ahk.
; ==============================================================================

#Requires AutoHotkey v2.0

global MACRO_DIR     := A_ScriptDir
global ACCOUNTS_DIR  := A_AppData "\BeepBoop"
global ACCOUNTS_INI  := ACCOUNTS_DIR "\accounts.ini"
global COPIES_DIR    := A_AppDataCommon "\BeepBoop"
global RDP_FOLDERS   := [A_Desktop, A_DesktopCommon]
global PROFILE_LIST  := "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\"
global TERMINAL_KEY  := "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server"
global LOG_FILE      := ACCOUNTS_DIR "\accounts.log", LOG_MAX := 300000
global ORDER_KEEP_S  := 600           ; as the macro (AccountInside.ahk): an older order is forgotten
global CLOSE_SLOW_S  := 25            ; "close" not done after this: Windows can do it, with the user's approval
global FIRST_S       := 420           ; first sign-in to a new Windows account: it takes minutes
global BEAT_MAX_S    := 60            ; the macro writes its sign of life every 15 s
global ACCOUNT_RAM   := 3             ; GB, measured on 22/12/2026: Windows desktop, Roblox and the macro = 2.9
global USER_MAX      := 20            ; longest Windows account name
global ACCOUNT_MARK  := "BeepBoop Macro"      ; description of the Windows accounts made here: only these can be deleted
global LIGHT_COLOR   := "24 26 32"    ; background of the desktop of a new account: the macro's (COLOR_BG)
global TIDY_TIMES    := 2             ; AccountTidy.ahk in a new account: Windows installs some apps after the first sign-in
global STARTUP_PATH  := "AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup"    ; in a profile
global SHORTCUT_NAME := "BeepBoop Macro.lnk"
global ROBLOX_COPY_NAME := "Roblox copy"      ; in the folder of a macro, for a moment (RobloxSetup.ahk)

; ==============================================================================
; The accounts
; ==============================================================================
; Those kept in accounts.ini, then those found: the Remote Desktop files of the
; desktop that open another Windows account of this PC, and the accounts made by
; this window for another Windows user (elsewhere: that one has the password,
; here they can only be deleted)
ReadAccounts() {
    list := [], known := Map()
    known.CaseSense := "Off"
    known[A_UserName] := true
    for user in StrSplit(IniRead(ACCOUNTS_INI, , , ""), "`n") {
        if (user = "")
            continue
        a := NewAccount(user, IniRead(ACCOUNTS_INI, user, "Name", ""), IniRead(ACCOUNTS_INI, user, "Rdp", ""))
        a.set := IniRead(ACCOUNTS_INI, user, "Set", 0) = 1
        a.hidden := IniRead(ACCOUNTS_INI, user, "Hidden", 0) = 1
        a.own := IniRead(ACCOUNTS_INI, user, "Own", "")
        known[user] := true
        list.Push(a)
    }
    for dir in RDP_FOLDERS {
        loop files dir "\*.rdp" {
            user := RdpUser(A_LoopFilePath)
            if (user = "")
                continue
            if !known.Has(user) {
                a := NewAccount(user, "", A_LoopFilePath)
                if (a.sid = "")
                    continue
                known[user] := true
                list.Push(a)
            } else {
                for a in list                  ; the file was moved or renamed
                    if (a.user = user && a.rdp != "" && !FileExist(a.rdp))
                        a.rdp := A_LoopFilePath
            }
        }
    }
    ; made by this window, it had its own copy: that one is gone, made again (RepairFolder). With the
    ; folder of this macro, two macros would share the same orders and settings
    for a in list
        if (a.folder = MACRO_DIR && a.rdp = "" && a.set && !(a.profile != "" && InStr(MACRO_DIR "\", a.profile "\") = 1) && IsMade(a.user))
            a.folder := COPIES_DIR "\" a.user
    for made in MadeAccounts() {
        if !known.Has(made.user)
            list.Push(NewAccount(made.user, made.name))
        for a in list
            if (a.user = made.user && a.rdp = "" && IniRead(ACCOUNTS_INI, a.user, "Password", "") = "")
                a.elsewhere := true, a.set := false
    }
    return list
}

; The Windows accounts of this PC made by this window: [{ user, name }]
MadeAccounts() {
    list := [], users := 0, count := 0, total := 0
    if DllCall("netapi32\NetUserEnum", "Ptr", 0, "UInt", 10, "UInt", 2, "Ptr*", &users, "UInt", -1, "UInt*", &count, "UInt*", &total, "Ptr", 0, "UInt")
        return list
    Read(at) => (where := NumGet(users, at, "Ptr")) ? StrGet(where, "UTF-16") : ""
    loop count {                               ; USER_INFO_10: name, description, comment, full name
        i := (A_Index - 1) * 32
        if (Read(i + 8) = ACCOUNT_MARK)
            list.Push({ user: Read(i), name: Read(i + 24) })
    }
    DllCall("netapi32\NetApiBufferFree", "Ptr", users)
    return list
}

IsMade(user) {
    for made in MadeAccounts()
        if (made.user = user)
            return true
    return false
}

NewAccount(user, name := "", rdp := "") {
    who := WindowsAccount(user), copy := COPIES_DIR "\" user
    here := (who.profile != "" && InStr(MACRO_DIR "\", who.profile "\") = 1) || (IniRead(ACCOUNTS_INI, user, "Set", 0) = 1 && !DirExist(copy))
    return { user: user, name: name != "" ? name : user, rdp: rdp, own: "", set: false, hidden: false, linked: false, closeAt: 0,
             restAt: 0, freeAt: 0, openAt: 0, copying: 0, ; Accounts.ahk: StopAccount, StartNext, GiveRoblox
             elsewhere: false, deleting: false, fresh: false,
             sid: who.sid, profile: who.profile,
             folder: here ? MACRO_DIR : copy }
}

; Its desktop is shown by our window
OwnWindow(a) => a.rdp = "" || a.own = 1

; Title of the window that shows its desktop, when it is ours (AccountWindow.ahk)
OwnWindowTitle(user) => "BeepBoop Desktop - " user

; To that window (1): stop, its desktop closes once the others have stopped; (0):
; it stays. It answers 1; one opened before 25/12/2026 does not know it
global WM_LATER := 0x8002
global WAITS_PROP := "BeepBoopWaits"         ; on that window meanwhile
global REST_FREE_MS := 15000                 ; nobody plays for so long: the desktops that waited for it close

; Window of that class with this title (start: that begins with it), 0 = none
FindWindow(class_, title, start := false) {
    for hwnd in WinGetList("ahk_class " class_) {
        try {
            text := WinGetTitle(hwnd)
            if (start ? InStr(text, title) = 1 : text = title)
                return hwnd
        }
    }
    return 0
}

SaveAccount(a) {
    DirCreate(ACCOUNTS_DIR)
    for key, value in Map("Name", a.name, "Rdp", a.rdp, "Set", a.set ? 1 : 0, "Hidden", a.hidden ? 1 : 0, "Own", a.own)
        IniWrite(value, ACCOUNTS_INI, a.user, key)
}

; The Windows account a Remote Desktop file opens on this PC, "" = another PC.
; Its other lines (a password may be kept in it) are not looked at.
RdpUser(path) {
    try text := FileRead(path)
    catch
        return ""
    address := RegExMatch(text, "im`a)^full address:s:(.*)$", &m) ? RegExReplace(Trim(m[1]), ":\d+$") : ""
    user := RegExMatch(text, "im`a)^username:s:(.*)$", &m) ? RegExReplace(Trim(m[1]), "^.*\\") : ""      ; "PC\name", ".\name"
    return (address ~= "i)^(127\.\d+\.\d+\.\d+|localhost)$" || address = A_ComputerName) ? user : ""
}

; { sid, profile } of a Windows account of this PC ("" = none, never signed in)
WindowsAccount(user) {
    who := { sid: "", profile: "" }
    sid := Buffer(68, 0), size := 68, domain := Buffer(512, 0), length := 256, use := 0
    if !DllCall("advapi32\LookupAccountNameW", "Ptr", 0, "Str", A_ComputerName "\" user, "Ptr", sid, "UInt*", &size,
                "Ptr", domain, "UInt*", &length, "Int*", &use) || use != 1                 ; 1 = a user, not a group
        return who
    who.sid := SidText(sid.Ptr)
    who.profile := ProfileOf(who.sid)
    return who
}

; Its folder in C:\Users, "" = it has none
ProfileOf(sid) => RTrim(RegRead(PROFILE_LIST sid, "ProfileImagePath", ""), "\")

SidText(sid) {
    text := 0
    if !DllCall("advapi32\ConvertSidToStringSidW", "Ptr", sid, "Ptr*", &text)
        throw OSError()
    result := StrGet(text, "UTF-16")
    DllCall("LocalFree", "Ptr", text)
    return result
}

; SID of the Windows account this window runs in
MySid() {
    token := 0, info := Buffer(256, 0), size := 0
    if !DllCall("advapi32\OpenProcessToken", "Ptr", -1, "UInt", 8, "Ptr*", &token)          ; TOKEN_QUERY
        throw OSError()
    ok := DllCall("advapi32\GetTokenInformation", "Ptr", token, "Int", 1, "Ptr", info, "UInt", 256, "UInt*", &size)
    DllCall("CloseHandle", "Ptr", token)
    if !ok
        throw OSError()
    return SidText(NumGet(info, 0, "Ptr"))
}

; ==============================================================================
; What is open now
; ==============================================================================
; Windows account (lower case) -> { id, active } of its desktop. active = false:
; nobody shows it (its window is closed), the mouse does not work in it
; One question to Windows for all of it (26/12/2026): one more for each name took 6
; times as much work, every 2 s
WindowsSessions() {
    found := Map(), list := 0, count := 0, level := 1
    if !DllCall("Wtsapi32\WTSEnumerateSessionsExW", "Ptr", 0, "UInt*", &level, "UInt", 0, "Ptr*", &list, "UInt*", &count)
        return found
    loop count {
        at := list + (A_Index - 1) * 56, state := NumGet(at, 4, "Int"), name := NumGet(at, 32, "Ptr")      ; WTS_SESSION_INFO_1
        user := name ? StrLower(StrGet(name, "UTF-16")) : ""
        if (user != "" && !(found.Has(user) && found[user].active))
            found[user] := { id: NumGet(at, 8, "UInt"), active: state = 0 }
    }
    DllCall("Wtsapi32\WTSFreeMemoryExW", "Int", 2, "Ptr", list, "UInt", count)
    return found
}

; Names of the others that play now, "" = nobody. A desktop that opens or closes
; makes Roblox crash in all the others (25/12/2026, "ca delete Roblox": in the
; same second, each time there is a log of; Roblox's own fault, nothing to set).
; A macro that runs counts too: it may be opening Roblox again. but: accounts
; (lower case) that don't count
RobloxBesides(user, but := 0) {
    names := "", there := RobloxSessions()
    for other, s in WindowsSessions() {
        if (other = StrLower(user) || (but && but.Has(other)))
            continue
        if !there.Has(s.id) {
            m := MacroState(NewAccount(other).folder, s.id)
            if !(m.open && m.running)
                continue
        }
        names .= (names = "" ? "" : ", ") (other = StrLower(A_UserName) ? "this desktop" : IniRead(ACCOUNTS_INI, other, "Name", other))
    }
    return names
}

; Size of the desktop of that session, 0 = not known
DesktopSize(id) {
    at := 0, size := 0, found := { w: 0, h: 0 }
    if !DllCall("Wtsapi32\WTSQuerySessionInformationW", "Ptr", 0, "UInt", id, "Int", 15, "Ptr*", &at, "UInt*", &size)         ; WTSClientDisplay
        return found
    if (size >= 8)
        found.w := NumGet(at, 0, "UInt"), found.h := NumGet(at, 4, "UInt")
    DllCall("Wtsapi32\WTSFreeMemory", "Ptr", at)
    return found
}

; Is that program open? For one of another Windows account, ProcessExist goes through all
; the programs of the PC: 15-20 ms of processor, asked every second (26/12/2026). Windows
; does not let us look at such a program, and says it does not exist once it is gone. It
; can keep the number of a program that has ended: the long way too, every 10 s.
ProcessOpen(pid) {
    static sure := Map()                     ; pid -> A_TickCount of the last long way
    if (h := DllCall("OpenProcess", "UInt", 0x100000, "Int", false, "UInt", pid, "Ptr")) {        ; SYNCHRONIZE
        runs := DllCall("WaitForSingleObject", "Ptr", h, "UInt", 0, "UInt") = 258                  ; it has not ended
        DllCall("CloseHandle", "Ptr", h)
        return runs
    }
    if (A_LastError != 5)                    ; not "access denied": nobody has this number
        return false
    if (A_TickCount - sure.Get(pid, -10000) < 10000)
        return true
    if !ProcessExist(pid)
        return false
    sure[pid] := A_TickCount
    return true
}

; What the macro of that folder says (watchdog.ini, Remote.ahk). place: "old" =
; it does not say it (from before 22/12/2026)
; session: the one of its account; a macro of this folder open in another one is
; not its macro
MacroState(folder, session := "") {
    path := folder "\Lib\Settings\watchdog.ini", text := ""
    while (A_Index <= 6 && FileExist(path) && !(text ~= "im)^Pid=" && text ~= "im)^Exit=")) {
        if (A_Index > 1)                   ; its macro is writing in it: again (nothing else runs meanwhile)
            DllCall("Sleep", "UInt", 15)
        try text := FileRead(path)
    }
    Key(name, def := "") => RegExMatch(text, "im`a)^" name "=(.*)$", &m) ? Trim(m[1]) : def
    pid := Key("Pid", 0), beat := Key("Beat"), paused := Key("Paused", 0) = 1
    alive := (session = "" || Key("Session") = "" || Key("Session") = session) && Key("Exit", 1) = 0 && IsInteger(pid) && pid && ProcessOpen(Integer(pid))
    fresh := beat ~= "^\d{14}$" && Abs(DateDiff(A_NowUTC, beat, "Seconds")) <= BEAT_MAX_S
    return { pid: pid, alive: alive, open: alive && (paused || fresh), running: Key("Running", 0) = 1, paused: paused,
             text: Key("Text"), note: Key("Note"), place: Key("Place", "old"), session: Key("Session"),
             orders: Key("Orders", 0) = 1, need: Key("Need"), theme: Key("Theme") }
}

; Free memory in GB: ram, and what Windows can still promise (page file included)
FreeMemory() {
    m := Buffer(64, 0)
    NumPut("UInt", 64, m)
    if !DllCall("GlobalMemoryStatusEx", "Ptr", m)
        return { ram: 99, promise: 99 }
    return { ram: NumGet(m, 16, "UInt64") / 2 ** 30, promise: NumGet(m, 32, "UInt64") / 2 ** 30 }
}


; ==============================================================================
; Orders to the macro of an account (AccountInside.ahk)
; ==============================================================================
; In one go (made beside, then renamed): never read half written. User: the only
; Windows account that may take it. This desktop can have the same folder open
; (25/12/2026: the macro had been opened here once, its AccountAgent.ahk stayed,
; took the "start" of roblox1 and played here, and took its "close" away)
; more: another line of the order ("Rest=1": with "stop", Roblox is closed too)
SendOrder(folder, what, user, more := "") {
    path := folder "\Lib\Settings\command.ini"
    CloseStrayAgent(folder, user)
    try FileDelete(path ".new")
    FileAppend("[Command]`r`nDo=" what "`r`nAt=" A_NowUTC "`r`nUser=" user "`r`n" (more = "" ? "" : more "`r`n"), path ".new", "UTF-16")
    FileMove(path ".new", path, 1)
}

; An AccountAgent.ahk of that folder in this desktop, which is not the one of its
; account: closed (one from before 25/12/2026 takes the orders away)
CloseStrayAgent(folder, user) {
    if (user = A_UserName)
        return
    hidden := A_DetectHiddenWindows, mode := A_TitleMatchMode
    DetectHiddenWindows(true), SetTitleMatchMode(1)              ; title of a script's main window: its path
    try {
        for hwnd in WinGetList(folder "\Lib\AccountAgent.ahk ahk_class AutoHotkey")
            try ProcessClose(WinGetPID(hwnd)), AddToLog("The AccountAgent of " user " was open in this desktop: closed")
    }
    DetectHiddenWindows(hidden), SetTitleMatchMode(mode)
}

; Order not read yet: { what, age } in seconds, 0 = none
OrderWaiting(folder) {
    path := folder "\Lib\Settings\command.ini"
    if !FileExist(path)
        return 0
    at := IniRead(path, "Command", "At", "")
    if !(at ~= "^\d{14}$")
        return 0
    age := Abs(DateDiff(A_NowUTC, at, "Seconds"))
    return age <= ORDER_KEEP_S ? { what: IniRead(path, "Command", "Do", ""), age: age } : 0
}

; ==============================================================================
; The macro of an account
; ==============================================================================
; Made by the window, and its macro has never opened: Windows is still making
; the Windows account ready, nothing there can read an order
NeverOpened(a) => a.rdp = "" && !FileExist(a.folder "\Lib\Settings\watchdog.ini")

; Seconds since this desktop was asked to close, -1: it was not. closeAt: the
; macro there may have taken the order away without closing (before 22/12/2026)
ClosingFor(a) {
    age := a.closeAt ? (A_TickCount - a.closeAt) // 1000 : -1
    if ((waiting := OrderWaiting(a.folder)) && waiting.what ~= "^clos")         ; "close", then "closing" (AccountAgent.ahk)
        age := Max(age, waiting.age)
    return age <= ORDER_KEEP_S ? age : -1
}

; What is known of a desktop that does not close, for the log
WhyStillOpen(a) {
    path := a.folder "\Lib\Settings\command.ini"
    if !FileExist(path)
        return "the order was taken, nothing was done"
    order := IniRead(path, "Command", "Do", "?")
    return order = "close" ? "nothing there read the order" : order ", " IniRead(path, "Command", "Said", "no answer")
}

; Log: %AppData%\BeepBoop\accounts.log, of the Accounts window and of the
; windows it opens
AddToLog(text) {
    try {
        DirCreate(ACCOUNTS_DIR)
        if (FileExist(LOG_FILE) && FileGetSize(LOG_FILE) > LOG_MAX)
            FileMove(LOG_FILE, LOG_FILE ".old", 1)
        FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " RegExReplace(text, "\R+", " ") "`r`n", LOG_FILE, "UTF-8")
    }
}

; Folder only for Windows, the administrators, this Windows account and the one
; that plays in it: the Discord settings are copied too
MakeAccountFolder(path, sid) {
    SplitPath(path, , &dir)
    DirCreate(dir)
    text := "D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;" MySid() ")(A;OICI;0x1301bf;;;" sid ")"
    rights := 0
    if !DllCall("advapi32\ConvertStringSecurityDescriptorToSecurityDescriptorW", "Str", text, "UInt", 1, "Ptr*", &rights, "Ptr", 0)
        throw OSError()
    holder := Buffer(24, 0), NumPut("UInt", 24, holder), NumPut("Ptr", rights, holder, 8)
    ok := DllCall("CreateDirectoryW", "Str", path, "Ptr", holder), why := A_LastError
    DllCall("LocalFree", "Ptr", rights)
    if ok
        return
    if (why != 183)                               ; 183: already there
        throw OSError(why)
    try DirCreate(path "\Lib")
    catch
        throw Error(path "`nis the folder of an account added from another Windows account of this PC. Choose another name.")
}

; Last way to close a desktop: Windows' own command, as administrator (asks for
; the approval). Never this desktop nor the main one. False: not done.
SignOutAsAdmin(user) {
    all := WindowsSessions(), user := StrLower(user), tool := A_WinDir "\System32\logoff.exe"
    if (!all.Has(user) || user = StrLower(A_UserName) || all[user].id = DllCall("WTSGetActiveConsoleSessionId", "UInt"))
        return false
    if !FileExist(tool)                                ; not in every Windows
        try return AdminJob(Map("Do", "signout", "User", user)) != ""
        catch
            return false
    try RunWait('*RunAs "' tool '" ' all[user].id, , "Hide")
    catch
        return false
    return true
}

; One job of AccountSetup.ahk: Windows asks for the approval. "" = it was not
; given, else what it answered. An error says why it failed
AdminJob(what) {
    job := A_Temp "\BeepBoop_account_" A_TickCount ".ini", answer := {}
    try {
        for key, value in what
            IniWrite(value, job, "Job", key)
        try RunWait('*RunAs "' A_AhkPath '" "' MACRO_DIR '\Lib\AccountSetup.ahk" "' job '"')
        catch                                          ; "No" in Windows' question
            return ""
        for key in ["Left", "Light", "Did", "Refused", "Restart"]
            answer.%key% := IniRead(job, "Result", key, "")
        if (IniRead(job, "Result", "Done", 0) = 1)
            return answer
        if (answer.Did != "")
            AddToLog("Done before it failed: " answer.Did)
        throw Error(StrReplace(IniRead(job, "Result", "Why", "The administrator part gave no answer."), "|", "`n`n"))
    } finally
        try FileDelete(job)
}

; Can that Windows account write and delete in this folder: named in its rights (MakeAccountFolder)
RightsMissing(path, sid) {
    rights := 0, text := 0
    if (sid = "" || DllCall("advapi32\GetNamedSecurityInfoW", "Str", path, "Int", 1, "UInt", 4, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr*", &rights, "UInt"))
        return false                              ; not known
    if DllCall("advapi32\ConvertSecurityDescriptorToStringSecurityDescriptorW", "Ptr", rights, "UInt", 1, "UInt", 4, "Ptr*", &text, "Ptr", 0)
        said := StrGet(text, "UTF-16"), DllCall("LocalFree", "Ptr", text)
    DllCall("LocalFree", "Ptr", rights)
    return IsSet(said) && !InStr(said, ";" sid ")")
}

; Windows' own tool. What is in the folder gets them too
GiveRights(path, sid) {
    RunWait(A_WinDir '\System32\icacls.exe "' path '" /grant "*' sid ':(OI)(CI)M" /C /Q', , "Hide")
    if RightsMissing(path, sid)
        throw Error("Windows did not give its account the right to write in " path)
}

; The files of this macro that changed since the last copy (copied.txt: size and
; date of each one then). A picture captured again in the account stays as long
; as its file does not change here. Returns how many were copied.
CopyMacro(folder) {
    noted := folder "\Lib\Settings\copied.txt", before := Map(), after := "", count := 0
    if FileExist(noted)
        loop parse FileRead(noted, "UTF-8"), "`n", "`r"
            if (i := InStr(A_LoopField, "|"))
                before[SubStr(A_LoopField, i + 1)] := SubStr(A_LoopField, 1, i - 1)
    for path in MacroFiles() {
        from := MACRO_DIR "\" path, to := folder "\" path, mark := FileGetSize(from) " " FileGetTime(from)
        after .= mark "|" path "`n"
        if (before.Get(path, "") = mark && FileExist(to))
            continue
        SplitPath(to, , &dir)
        DirCreate(dir)
        FileCopy(from, to, 1)
        count++
    }
    if count {
        DirCreate(folder "\Lib\Settings")
        out := FileOpen(noted, "w", "UTF-8-RAW")
        out.Write(after), out.Close()
    }
    return count
}

; Paths in this folder: the code and its pictures, never the settings
MacroFiles() {
    files := ["Macro.ahk"]
    loop files MACRO_DIR "\Lib\*", "FR" {
        path := SubStr(A_LoopFilePath, StrLen(MACRO_DIR) + 2)
        if (InStr(path, "Lib\Settings\") != 1)
            files.Push(path)
    }
    return files
}

; Once: the settings of this macro to begin with, then each account has its own.
; Not copied: what the macro learnt or writes while it plays, the in-game team
; (a row of the other account's own list), the role in the party, the place of the windows
CopySettings(folder) {
    from := MACRO_DIR "\Lib\Settings\", to := folder "\Lib\Settings\"
    if FileExist(to "active.ini")
        return false
    DirCreate(to)
    for mask in ["preset*.ini", "maps*.ini", "playlist.ini", "discord.ini", "robust_finds.txt", "active.ini"]      ; active.ini last
        loop files from mask
            FileCopy(A_LoopFilePath, to A_LoopFileName, 1)
    loop files to "preset*.ini" {
        try IniDelete(A_LoopFilePath, "Team", "InGame")
        try IniDelete(A_LoopFilePath, "Party", "Role")     ; two hosts (Party.ahk)
    }
    try IniDelete(to "active.ini", "Party")                ; before 28/12/2026
    for key in ["RobloxX", "RobloxY", "Screen"]
        try IniDelete(to "active.ini", "Meta", key)
    for key in ["FpsBefore", "FpsWritten"]                 ; of the other account's Roblox (FpsLimit.ahk)
        try IniDelete(to "active.ini", "Roblox", key)
    return true
}

; Roblox of this Windows account: { dir, version }, 0 = none
RobloxHere() {
    try if (RegExMatch(RegRead("HKCR\roblox\shell\open\command"), '^"(([^"]+\\(version-\w+))\\RobloxPlayerBeta\.exe)"', &m) && FileExist(m[1]))
        return { dir: m[2], version: m[3] }
    return 0
}

; Asked by the macro of an account where the installer of Roblox does not work.
; Not copied: the web pages Roblox kept, they are those of this Windows account
BeginRobloxCopy(a) {
    to := a.folder "\" ROBLOX_COPY_NAME, here := RobloxHere()
    DirCreate(to)
    if !here {
        IniWrite("Roblox is not on your main desktop either. Install it there, then press Start again", to "\done.ini", "Copy", "Why")
        AddToLog(a.name ": asks for Roblox, there is none here to copy")
        return
    }
    AddToLog(a.name ": Roblox is copied to it (" here.version ")")
    Run('"' A_WinDir '\System32\robocopy.exe" "' here.dir '" "' to "\" here.version '" /E /XJ /XD "' here.dir '\RobloxPlayerBeta.exe.WebView2" /R:2 /W:1 /NFL /NDL /NJH /NJS', , "Hide", &pid)
    a.copying := { pid: pid, from: here, to: to }
}

EndRobloxCopy(a) {
    c := a.copying
    if ProcessExist(c.pid)
        return
    a.copying := 0, exe := "\RobloxPlayerBeta.exe", there := c.to "\" c.from.version exe
    ok := FileExist(there) && FileGetSize(there) = FileGetSize(c.from.dir exe)
    IniWrite(ok ? c.from.version : "The copy from your main desktop did not work", c.to "\done.ini", "Copy", ok ? "Version" : "Why")
    AddToLog(a.name ": Roblox " (ok ? "copied" : "not copied"))
}

; The macro there knows its name. ready = false: it shows the first steps.
; fresh: Windows account just made, its useless apps go (AccountTidy.ahk)
WriteAccountFile(folder, name, user, ready := "", fresh := false) {
    path := folder "\Lib\Settings\account.ini"
    IniWrite(name, path, "Account", "Name")
    WriteAccountUser(folder, user)
    if (ready != "")
        IniWrite(ready ? 1 : 0, path, "Account", "Ready")
    if fresh
        IniWrite(TIDY_TIMES, path, "Account", "Tidy")
}

; Whose macro it is: opened by another Windows account, it is a macro alone
WriteAccountUser(folder, user) {
    path := folder "\Lib\Settings\account.ini"
    if (IniRead(path, "Account", "User", "") != user)
        IniWrite(user, path, "Account", "User")
}

; The macro opens with the desktop of that account (its Startup folder), and has
; an icon there. false: this Windows account may not write in its profile.
MakeShortcuts(profile, folder, ahk := A_AhkPath) {
    try {
        start := profile "\" STARTUP_PATH
        DirCreate(start)
        for dir in [start, profile "\Desktop"]
            FileCreateShortcut(ahk, dir "\" SHORTCUT_NAME, folder, '"' folder '\Lib\AccountAgent.ahk" --open', "BeepBoop Macro",
                               folder "\Lib\Logo\BeepBoop-Macro-Sky.ico")
        return true
    }
    return false
}

; ==============================================================================
; New Windows account: its name and its password
; ==============================================================================
; "Alt 2" -> "BB-Alt2", another number when it is taken
NewUserName(name) {
    base := SubStr("BB-" RegExReplace(name, "[^A-Za-z0-9]"), 1, USER_MAX - 2)
    if (base = "BB-")
        base := "BB-Account"
    user := base, n := 1
    while (WindowsAccount(user).sid != "" || IniRead(ACCOUNTS_INI, user, "Name", "") != "" || DirExist(COPIES_DIR "\" user))
        user := base (++n)
    return user
}

; 24 characters picked by Windows, of the 4 kinds a password rule may ask for
NewPassword() {
    kinds := ["abcdefghijkmnpqrstuvwxyz", "ABCDEFGHJKLMNPQRSTUVWXYZ", "23456789", "!#%+-=?@"], all := ""
    for kind in kinds
        all .= kind
    loop {
        text := "", seen := 0
        loop 24
            text .= SubStr(all, RandomBelow(StrLen(all)) + 1, 1)
        for kind in kinds
            seen += RegExMatch(text, "[\Q" kind "\E]") != 0
    } until (seen = kinds.Length)
    return text
}

RandomBelow(n) {
    b := Buffer(4, 0)
    loop {
        if DllCall("bcrypt\BCryptGenRandom", "Ptr", 0, "Ptr", b, "UInt", 4, "UInt", 2, "UInt")            ; the system's generator
            throw Error("Windows gave no random number.")
        value := NumGet(b, "UInt")
    } until (value < 0x100000000 - Mod(0x100000000, n))
    return Mod(value, n)
}

; Text that only this Windows account can read again (wide: any of this PC, for
; a file deleted at once), as hexadecimal
Hide(text, wide := false) {
    plain := Buffer(StrPut(text, "UTF-16")), StrPut(text, plain, "UTF-16")
    return ProtectData("CryptProtectData", plain, wide ? 5 : 1, (b) => ToHex(b))
}

Unhide(hex) {
    if (hex = "")
        return ""
    data := Buffer(StrLen(hex) // 2)
    loop data.Size
        NumPut("UChar", Integer("0x" SubStr(hex, A_Index * 2 - 1, 2)), data, A_Index - 1)
    return ProtectData("CryptUnprotectData", data, 1, (b) => StrGet(b, "UTF-16"))
}

ProtectData(fn, data, flags, read) {
    given := Buffer(16, 0), made := Buffer(16, 0)
    NumPut("UInt", data.Size, given), NumPut("Ptr", data.Ptr, given, 8)
    if !DllCall("crypt32\" fn, "Ptr", given, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", flags, "Ptr", made)
        throw OSError()
    at := NumGet(made, 8, "Ptr"), size := NumGet(made, 0, "UInt"), copy := Buffer(size)
    DllCall("RtlMoveMemory", "Ptr", copy, "Ptr", at, "Ptr", size)
    DllCall("LocalFree", "Ptr", at)
    return read(copy)
}

ToHex(b) {
    text := ""
    loop b.Size
        text .= Format("{:02X}", NumGet(b, A_Index - 1, "UChar"))
    return text
}
