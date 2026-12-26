; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/RemoteDesktopSetup.ahk - what the "Install RDP" / "Repair RDP" button does
; ==============================================================================
; Part of AccountSetup.ahk, as administrator (24/12/2026). RemoteDesktop.ahk says
; what is wrong and brings the file of RDP Wrapper, already tried on this PC.
;   PutRemoteDesktop  RDP Wrapper in front of Windows' Remote Desktop service
;                     (its own file is not touched), Remote Desktop on, the
;                     service with Windows. It does not work: as before
;   TakeOutWrap       "Remove RDP Wrapper": Windows' own file again, Remote Desktop
;                     off if it was off before the first installation
;   LetIn             lets a normal Windows account sign in over Remote Desktop
; Never done here: open the firewall (the accounts connect from this PC itself),
; tell an antivirus to look away, change a rule (group policy) of the PC.
; ==============================================================================

#Requires AutoHotkey v2.0

global OWN_SERVICE_FILE := "%SystemRoot%\System32\termsrv.dll"
global RDP_DOOR     := TERMINAL_KEY "\WinStations\RDP-Tcp"
global RDP_HELPERS  := TERMINAL_KEY "\AddIns"
global SID_ADMINS   := "S-1-5-32-544", SID_USERS := "S-1-5-32-545", SID_REMOTE := "S-1-5-32-555"
global USERS_MAY    := "(A;;CCWPCR;;;BU)"           ; "Users may sign in", as Windows writes it for Remote Desktop Users

; Job: Do = remote / unremote, Zip = file to install ("" = the one in place is
; good), Spare = 1: only if the one in place does not work, Users = Windows
; accounts to let in, with | between them.
; Answer: Done, Did (for the log), Refused = accounts Windows does not let in,
; Restart = 1: the PC must restart once
RemoteJob() {
    Job(key) => IniRead(JOB_FILE, "Job", key, "")
    did := []
    try {
        restart := Job("Do") = "unremote" ? TakeOutWrap(did) : PutRemoteDesktop(Job("Zip"), Job("Spare") = 1, StrSplit(Job("Users"), "|"), did)
        IniWrite(restart ? 1 : 0, JOB_FILE, "Result", "Restart")
        IniWrite(1, JOB_FILE, "Result", "Done")
        return true
    } catch as e {
        IniWrite(RegExReplace(Trim(e.Message), "[ \t]*[\r\n]\s*", "|"), JOB_FILE, "Result", "Why")   ; "|": a new line
        return false
    } finally {
        said := ""
        for text in did
            said .= (said = "" ? "" : ", ") text
        IniWrite(said, JOB_FILE, "Result", "Did")
    }
}

; ==============================================================================
; Install / repair
; ==============================================================================
; True: the PC must restart once. An error says why it does not work. before: how
; it all was (second go, when the user's own add-on did not work again)
PutRemoteDesktop(zip, spare, users, did, before := 0) {
    again := IsObject(before)
    if !again
        before := { file: RegRead(SERVICE_FILE, "ServiceDll", OWN_SERVICE_FILE), off: RegRead(TERMINAL_KEY, "fDenyTSConnections", 1),
                    start: ServiceState("TermService").start }
    try dll := zip != "" && !spare ? PutWrap(zip, before) : ""  ; its files only: nothing uses them yet
    catch as e {
        if again
            PutBack(before)
        throw e
    }
    try {
        stopped := StopRemoteDesktop()                          ; it reads its file when it starts
        if (dll != "") {
            RegWrite(dll, "REG_EXPAND_SZ", SERVICE_FILE, "ServiceDll")
            did.Push("RDP Wrapper " WRAP_VERSION " put in place of " before.file)
        }
        RegWrite(0, "REG_DWORD", TERMINAL_KEY, "fDenyTSConnections")
        if (before.off && !again)
            did.Push("Remote Desktop turned on")
        if (RegRead(RDP_DOOR, "fEnableWinStation", 1) = 0) {
            RegWrite(1, "REG_DWORD", RDP_DOOR, "fEnableWinStation")
            did.Push("its connection turned on")
        }
        for name in ["UmRdpService", "SessionEnv"]              ; helpers of the service, some "cleaning" tools turn them off
            if (ServiceState(name).start = 4 && !Sc("config " name " start= demand"))
                did.Push(name " no longer disabled")
        if AddHelpers()
            before.added := true, did.Push("helpers of the connection added")
        if !again
            LetAllIn(users, did)
        Sc("config TermService start= auto")
        why := stopped ? StartRemoteDesktop() : ""              ; not stopped: all is read at the next start of the PC
    } catch as e {
        PutBack(before)
        throw e
    }
    if (why = "") {
        if (dll != "" && InStr(before.file, "rdpwrap.dll"))     ; this task of the first RDP Wrapper would put it back
            RunWait(A_WinDir '\System32\schtasks.exe /Change /TN "RDP Wrapper Autoupdate" /Disable', , "Hide")
        if !stopped
            did.Push("the service did not stop")
        return !stopped
    }
    did.Push(why)
    if (zip != "" && spare)
        return PutRemoteDesktop(zip, false, users, did, before)
    if (dll = "")
        throw Error("Remote Desktop is on, but it does not work: " why ".`n`nA system file of Windows may be damaged ("
            . "`"cleaning`" tools do it). Windows can repair itself: Settings > System > Recovery > Fix problems using Windows Update.")
    gone := FileGone(dll)
    PutBack(before)
    throw Error(gone ? TakenAway() : "Windows does not accept RDP Wrapper on this PC: " why ".`n`nRemote Desktop was put back as it was.")
}

; What a connection uses for the clipboard and its extra channels, as in Windows
; Pro. It may be missing from Windows Home (the first RDP Wrapper adds it too).
; True: added now
AddHelpers() {
    loop reg RDP_HELPERS, "K"
        return false
    for name, value in Map("Clip Redirector", "RDPClip", "DND Redirector", "RDPDND") {
        RegWrite(value, "REG_SZ", RDP_HELPERS "\" name, "Name")
        RegWrite(3, "REG_DWORD", RDP_HELPERS "\" name, "Type")
    }
    RegWrite(0xFFFFFFFF, "REG_DWORD", RDP_HELPERS "\Dynamic VC", "Type")
    return true
}

; The accounts of the list. One that cannot be let in does not stop the repair
LetAllIn(users, did) {
    refused := ""
    for user in users {
        if (user = "" || WindowsAccount(user).sid = "")
            continue
        try how := LetIn(user)
        catch as e
            how := "not let in: " e.Message, refused .= (refused = "" ? "" : ", ") user
        if (how != "")
            did.Push(user " " how)
    }
    try if (GroupName(SID_REMOTE) = "" && OpenToUsers(true))
        did.Push("connection open to normal accounts")
    catch as e
        did.Push("connection not open to normal accounts: " e.Message)
    IniWrite(refused, JOB_FILE, "Result", "Refused")
}

; Its two files, in Program Files. What is checked is what is installed: the zip
; is read once. Returns the file the service must load
PutWrap(zip, before) {
    data := FileRead(zip, "RAW")
    if (ShaOf(data) != WRAP_SHA)
        throw Error("The file of RDP Wrapper is not the expected one.")
    try {
        DirCreate(WRAP_DIR)
        if !FileExist(WRAP_NOTE)                                ; first installation
            for key, value in Map("Off", before.off, "Start", before.start, "File", before.file)
                IniWrite(value, WRAP_NOTE, "Before", key)
        kept := WRAP_DIR "\" WRAP_ZIP, out := WRAP_DIR "\new"
        WriteFile(kept, data)                                   ; a repair does not need the Internet
        if DirExist(out)
            DeleteTree(out)
        Unzip(kept, out)
        from := WrapFolder(out)
        for name in ["Zydis.dll", "TermWrap.dll"]
            WriteFile(WRAP_DIR "\" name, FileRead(from "\" name, "RAW"))
        DeleteTree(out)
        loop files WRAP_DIR "\*.old"
            try FileDelete(A_LoopFilePath)
    } catch as e {
        LeaveNothing(before)
        throw e
    }
    return WRAP_DIR "\TermWrap.dll"
}

; Its folder goes too, unless the service was using it before
LeaveNothing(before) {
    if (InStr(before.file, WRAP_DIR "\") != 1 && DirExist(WRAP_DIR))
        DeleteTree(WRAP_DIR)
}

; A file in use cannot be written, but Windows lets it be renamed
WriteFile(path, data) {
    try if (FileExist(path) && ShaOf(FileRead(path, "RAW")) = ShaOf(data))
        return
    if FileExist(path)
        try FileDelete(path)
        catch
            FileMove(path, path "." A_TickCount ".old")
    out := FileOpen(path, "w")
    out.RawWrite(data), out.Close()
}

; As it was. The file it had, if it is still there: else Windows' own
PutBack(before) {
    StopRemoteDesktop()
    try {
        RegWrite(before.file, "REG_EXPAND_SZ", SERVICE_FILE, "ServiceDll")
        if ((other := AddOnFile()) != "" && FileGone(other))
            RegWrite(OWN_SERVICE_FILE, "REG_EXPAND_SZ", SERVICE_FILE, "ServiceDll")
        RegWrite(before.off, "REG_DWORD", TERMINAL_KEY, "fDenyTSConnections")
        if before.HasOwnProp("added")
            RegDeleteKey(RDP_HELPERS)
    }
    Sc("config TermService start= " Map(2, "auto", 4, "disabled").Get(before.start, "demand"))
    if (!before.off && before.start != 4)
        StartRemoteDesktop()
    LeaveNothing(before)
}

TakeOutWrap(did) {
    off := IniRead(WRAP_NOTE, "Before", "Off", 0) = 1, stopped := StopRemoteDesktop()
    RegWrite(OWN_SERVICE_FILE, "REG_EXPAND_SZ", SERVICE_FILE, "ServiceDll")
    if off
        RegWrite(1, "REG_DWORD", TERMINAL_KEY, "fDenyTSConnections")
    if (GroupName(SID_REMOTE) = "")
        try OpenToUsers(false)
    Sc("config TermService start= " (IniRead(WRAP_NOTE, "Before", "Start", 3) = 2 ? "auto" : "demand"))
    try FileDelete(WRAP_NOTE)
    did.Push("RDP Wrapper taken out" (off ? ", Remote Desktop off again" : ""))
    if !stopped {                                               ; still in use: Windows deletes them when it restarts
        loop files WRAP_DIR "\*"
            DllCall("MoveFileExW", "Str", A_LoopFilePath, "Ptr", 0, "UInt", 4)
        DllCall("MoveFileExW", "Str", WRAP_DIR, "Ptr", 0, "UInt", 4)
        return true
    }
    if !off
        StartRemoteDesktop()
    DeleteTree(WRAP_DIR)
    return false
}

; ==============================================================================
; The service
; ==============================================================================
; Windows' own tool for services: 0 = done, else its error number
Sc(what) => RunWait(A_WinDir "\System32\sc.exe " what, , "Hide")

; False: Windows does not let it go (30 s). Disabled meanwhile, or it is started
; again at once: the caller always gives its start type back
StopRemoteDesktop() {
    if (ServiceState("TermService").state = 1)
        return true
    Sc("config TermService start= disabled")
    end := A_TickCount + 30000
    while (A_TickCount < end) {
        if (ServiceState("UmRdpService").state != 1)            ; it uses the other one, which does not stop before it
            Sc("stop UmRdpService")
        Sc("stop TermService")
        loop 4 {
            Sleep(250)
            if (ServiceState("TermService").state = 1)
                return true
        }
    }
    return false
}

; "" = it runs and waits for connections, else why not (up to 30 s)
StartRemoteDesktop() {
    code := Sc("start TermService"), stopped := 0
    loop 120 {
        state := ServiceState("TermService").state
        if (state = 4 && RemoteDesktopAnswers()) {
            Sc("start UmRdpService")
            return ""
        }
        stopped := state = 1 ? stopped + 1 : 0
        if (stopped > 12)
            return "its service does not start (error " (code ? code : "of the service") ")"
        Sleep(250)
    }
    return "its service runs, but nobody answers"
}

; ==============================================================================
; Which Windows accounts may sign in over Remote Desktop
; ==============================================================================
; Windows has a group for it, "Remote Desktop Users", but not Windows Home
; (24/12/2026, a user there: "+ Add Account" stopped with "(1332) no mapping
; between account names and security IDs was done"). There the account gets what
; this group gives: the right to sign in, for itself, and the use of the
; connection, for all normal accounts (OpenToUsers). It stays a normal account.
; Returns what was done, "" = it may already
LetIn(user) {
    if (InGroup(user, SID_ADMINS) || InGroup(user, SID_REMOTE))
        return ""
    if (GroupName(SID_REMOTE) != "") {
        AddToGroup(user, SID_REMOTE)
        return "put in the group " GroupName(SID_REMOTE)
    }
    SignInRight(WindowsAccount(user).sid, true)
    return "given the right to sign in"
}

; Name of a group of Windows: it depends on the language. "" = no such group here
GroupName(sid) {
    ptr := 0, name := Buffer(512, 0), domain := Buffer(512, 0), a := 256, b := 256, use := 0
    if !DllCall("advapi32\ConvertStringSidToSidW", "Str", sid, "Ptr*", &ptr)
        throw OSError()
    ok := DllCall("advapi32\LookupAccountSidW", "Ptr", 0, "Ptr", ptr, "Ptr", name, "UInt*", &a, "Ptr", domain, "UInt*", &b, "Int*", &use), why := A_LastError
    DllCall("LocalFree", "Ptr", ptr)
    if (!ok && why != 1332)                                     ; 1332: Windows does not know it
        throw OSError(why)
    return ok ? StrGet(name, "UTF-16") : ""
}

InGroup(user, sid) {
    group := GroupName(sid), list := 0, count := 0, total := 0, found := false
    if (group = "" || DllCall("netapi32\NetUserGetLocalGroups", "Ptr", 0, "Str", user, "UInt", 0, "UInt", 1, "Ptr*", &list, "UInt", -1, "UInt*", &count, "UInt*", &total, "UInt"))
        return false
    loop count
        found := found || StrGet(NumGet(list, (A_Index - 1) * 8, "Ptr"), "UTF-16") = group
    DllCall("netapi32\NetApiBufferFree", "Ptr", list)
    return found
}

AddToGroup(user, sid) => ComObjGet("WinNT://" A_ComputerName "/" GroupName(sid) ",group").Add("WinNT://" A_ComputerName "/" user ",user")

; The right to sign in over Remote Desktop, given to one account. give = false:
; all the rights it has are taken back (it is deleted)
SignInRight(sid, give) {
    asked := Buffer(48, 0), policy := 0, who := 0
    NumPut("UInt", 48, asked)
    if !DllCall("advapi32\ConvertStringSidToSidW", "Str", sid, "Ptr*", &who)
        throw OSError()
    try {
        LsaDone(DllCall("advapi32\LsaOpenPolicy", "Ptr", 0, "Ptr", asked, "UInt", 0x811, "Ptr*", &policy, "UInt"))      ; look up names, make accounts, read
        if !give {
            DllCall("advapi32\LsaRemoveAccountRights", "Ptr", policy, "Ptr", who, "UChar", 1, "Ptr", 0, "UInt", 0, "UInt")
            return
        }
        DllCall("advapi32\LsaRemoveAccountRights", "Ptr", policy, "Ptr", who, "UChar", 0, "Ptr", LsaText("SeDenyRemoteInteractiveLogonRight"), "UInt", 1, "UInt")   ; most often it is not there
        LsaDone(DllCall("advapi32\LsaAddAccountRights", "Ptr", policy, "Ptr", who, "Ptr", LsaText("SeRemoteInteractiveLogonRight"), "UInt", 1, "UInt"))
    } finally {
        if policy
            DllCall("advapi32\LsaClose", "Ptr", policy)
        DllCall("LocalFree", "Ptr", who)
    }
}

LsaDone(status) {
    if status
        throw OSError(DllCall("advapi32\LsaNtStatusToWinError", "UInt", status, "UInt"))
}

; A text as LSA wants it: its length in bytes, its place, then the text itself
LsaText(text) {
    b := Buffer(16 + 2 * (StrLen(text) + 1), 0)
    NumPut("UShort", 2 * StrLen(text), "UShort", 2 * StrLen(text) + 2, b), NumPut("Ptr", b.Ptr + 16, b, 8)
    StrPut(text, b.Ptr + 16, "UTF-16")
    return b
}

; The connection of Remote Desktop (RDP-Tcp) has its own list of who may use it:
; all normal accounts are put in it, or taken out. The right above still decides
; who gets in. The list is the value "Security" of the connection, else the
; "DefaultSecurity" of all of them: WTSSetListenerSecurity writes the same, and
; the service reads it when it starts. True: changed, it must restart
OpenToUsers(open) {
    all := RegRead(TERMINAL_KEY "\WinStations", "DefaultSecurity", ""), its := RegRead(RDP_DOOR, "Security", "")
    list := RightsText(its != "" ? its : all)
    if ((InStr(list, USERS_MAY) != 0) = open)
        return false
    if open {
        at := (i := InStr(list, ")S:")) ? i + 1 : StrLen(list) + 1          ; D:(...)(...)S:(...): at the end of D
        list := SubStr(list, 1, at - 1) USERS_MAY SubStr(list, at)
    } else
        list := StrReplace(list, USERS_MAY)
    if (!open && all != "" && list = RightsText(all))
        RegDelete(RDP_DOOR, "Security")
    else
        RegWrite(RightsData(list), "REG_BINARY", RDP_DOOR, "Security")
    return true
}

; Rights as Windows keeps them (hexadecimal) -> as text "O:..G:..D:(..)S:(..)"
RightsText(hex) {
    if (hex = "")
        throw Error("Windows has no list of who may use Remote Desktop.")
    data := Buffer(StrLen(hex) // 2), text := 0
    loop data.Size
        NumPut("UChar", Integer("0x" SubStr(hex, A_Index * 2 - 1, 2)), data, A_Index - 1)
    if !DllCall("advapi32\ConvertSecurityDescriptorToStringSecurityDescriptorW", "Ptr", data, "UInt", 1, "UInt", 0xF, "Ptr*", &text, "Ptr", 0)
        throw OSError()
    said := StrGet(text, "UTF-16")
    DllCall("LocalFree", "Ptr", text)
    return said
}

RightsData(text) {
    data := 0, size := 0, hex := ""
    if !DllCall("advapi32\ConvertStringSecurityDescriptorToSecurityDescriptorW", "Str", text, "UInt", 1, "Ptr*", &data, "UInt*", &size)
        throw OSError()
    loop size
        hex .= Format("{:02X}", NumGet(data, A_Index - 1, "UChar"))
    DllCall("LocalFree", "Ptr", data)
    return hex
}
