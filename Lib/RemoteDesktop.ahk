; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/RemoteDesktop.ahk - can Windows open several desktops on this PC?
; ==============================================================================
; 24/12/2026, the user: "a button that installs RDP Wrapper and turns RDP on, and
; that becomes Repair when there is a problem". Used by the Accounts window (the
; button), by the window of an account (why it does not open) and by
; AccountSetup.ahk. It takes three things:
;   - Windows' Remote Desktop service runs, and Remote Desktop is allowed
;   - RDP Wrapper stands in front of this service: without it Windows Home opens
;     no desktop, and Windows Pro one at a time
; RDP Wrapper here = TermWrap, by llccd (MIT licence). It finds its places in the
; file of Windows by itself, so it outlives most updates. It is not given with
; the macro: it is downloaded from its own page when the user asks for it.
; Nothing here changes Windows nor needs an administrator: RemoteDesktopSetup.ahk
; does. After AccountTools.ahk and SecondDesktopCheck.ahk.
; ==============================================================================

#Requires AutoHotkey v2.0
#Include Web.ahk

; The version tried with this macro (the 5 lines go together). SHA-256: as
; published by GitHub on its page. Another file is never installed
global WRAP_VERSION := "0.7"
global WRAP_ZIP     := "TermWrap-0.7.zip"
global WRAP_URL     := "https://github.com/llccd/TermWrap/releases/download/v0.7/TermWrap-0.7.zip"
global WRAP_SHA     := "096cc075e4d2ebbf2587f19d5e9a3003181e1d3ae44c514e0532ba222f82afc4"
global WRAP_PAGE    := "https://github.com/llccd/TermWrap"
global VISUAL_C     := "https://aka.ms/vs/17/release/vc_redist.x64.exe"

global WRAP_DIR      := A_ProgramFiles "\BeepBoop RDP Wrapper"        ; only an administrator can write there
global WRAP_NOTE     := WRAP_DIR "\installed.ini"                     ; how Remote Desktop was before (RemoteDesktopSetup.ahk)
global SERVICE_FILE  := "HKLM\SYSTEM\CurrentControlSet\Services\TermService\Parameters"        ; ServiceDll = the file it loads
global TERMINAL_RULE := "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services"
global TERMSRV       := A_WinDir "\System32\termsrv.dll"              ; Windows' own Remote Desktop service
global REMOTE_INI    := ACCOUNTS_DIR "\remote.ini"                    ; what was found out, for this Windows account
global TRY_MAX_S     := 20

; ==============================================================================
; What is wrong
; ==============================================================================
; kind: "ok"       several desktops can be open
;       "install"  what it takes was never put on this PC
;       "repair"   it was: something is wrong
;       "no"       nothing the button can do
; short: for the line in the window. why: for a pop-up (the same text if there is
; nothing to add)
RemoteDesktopState() {
    S(kind, short := "", why := "") => { kind: kind, short: short, why: why != "" ? why : short }
    service := ServiceState("TermService"), addOn := AddOnFile()
    if (!service.there || FileGone(TERMSRV))
        return S("no", "The Remote Desktop service is missing from this Windows.", "The Remote Desktop service is missing from this Windows: "
            . "some lightened versions of Windows take it out.`n`nSeveral accounts at the same time need a normal Windows 10 or 11.")
    if (RegRead(TERMINAL_RULE, "fDenyTSConnections", 0) = 1)
        return S("no", "A rule of this PC (group policy) keeps Remote Desktop off.", "A rule of this PC (group policy) keeps Remote Desktop off: "
            . "a tool that `"cleans`" Windows did it, or the PC belongs to a company.`n`nTurn it off there, then open this window again.")
    if RestartAwaited()
        return S("no", "Restart the PC once to finish.", "Restart the PC once to finish (Restart, not Shut Down), then open this window again.")
    if (addOn = "" && !IsServer())
        return FileExist(WRAP_NOTE) ? S("repair", "Windows put its own Remote Desktop file back (an update does it): RDP Wrapper is out.")
                                    : S("install", "Needed to open several accounts at the same time. One button does it all.")
    trouble := addOn = "" ? "" : AddOnTrouble(addOn)
    if (trouble = "gone")
        return S("repair", "The file of RDP Wrapper is gone. An antivirus may have taken it away.")
    if (trouble = "old")
        return S("repair", "RDP Wrapper does not know this version of Windows (Windows was updated).")
    if (RegRead(TERMINAL_KEY, "fDenyTSConnections", 1) != 0)
        return S(addOn != "" ? "repair" : "install", "Remote Desktop is off on this PC.")
    if (service.start = 4 || service.state = 1)
        return S("repair", 'The Windows service "Remote Desktop Services" is off.')
    if !RemoteDesktopAnswers()
        return S("repair", "Remote Desktop is on, but it does not answer.")
    return S("ok")
}

; "Core" = Windows Home. Windows Server opens several desktops by itself
WindowsEdition() => RegRead("HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion", "EditionID", "")
IsServer() => InStr(WindowsEdition(), "Server") != 0

; File loaded in place of Windows' own Remote Desktop service, "" = none
AddOnFile() {
    path := RegRead(SERVICE_FILE, "ServiceDll", ""), full := Buffer(2048, 0)
    if (path = "" || path ~= "i)\\system32\\termsrv\.dll$")
        return ""
    DllCall("ExpandEnvironmentStringsW", "Str", path, "Ptr", full, "UInt", 1024)           ; "%ProgramFiles%\..."
    return StrGet(full, "UTF-16")
}

; "gone" = its files are not there, "old" = it does not know this Windows, "" =
; nothing seen (another add-on: nothing is known of it)
AddOnTrouble(path) {
    SplitPath(path, &name, &dir)
    if (FileGone(path) || (name = "TermWrap.dll" && FileGone(dir "\Zydis.dll")))
        return "gone"
    if (name = "TermWrap.dll")
        return KnowsWindows(path) = 0 ? "old" : ""
    list := dir "\rdpwrap.ini"                               ; the first RDP Wrapper: one part for each version of Windows
    if (name = "rdpwrap.dll" && FileExist(list))
        try return IniRead(list, FileGetVersion(TERMSRV), , "") = "" ? "old" : ""
    return ""
}

; Really not there. A folder that may not be looked at is something else
FileGone(path) => DllCall("GetFileAttributesW", "Str", path, "UInt") = 0xFFFFFFFF && (A_LastError = 2 || A_LastError = 3)

; Windows waits for a connection (state 6 of its list of desktops)
RemoteDesktopAnswers() {
    list := 0, count := 0, found := false
    if !DllCall("Wtsapi32\WTSEnumerateSessionsW", "Ptr", 0, "UInt", 0, "UInt", 1, "Ptr*", &list, "UInt*", &count)
        return true                                          ; Windows does not say
    loop count {
        at := list + (A_Index - 1) * 24
        found := found || (NumGet(at, 16, "Int") = 6 && StrGet(NumGet(at, 8, "Ptr"), "UTF-16") = "RDP-Tcp")
    }
    DllCall("Wtsapi32\WTSFreeMemory", "Ptr", list)
    return found
}

; Windows did not let its service go: the new file is loaded at the next start of
; the PC. Shut Down is not enough, Windows then keeps its services asleep, and
; its clock (A_TickCount) runs on
WaitForRestart() => IniWrite(PcStart(), REMOTE_INI, "Restart", "After")
RestartAwaited() {
    before := IniRead(REMOTE_INI, "Restart", "After", "")
    return before ~= "^\d{14}$" && Abs(DateDiff(PcStart(), before, "Seconds")) < 120
}
PcStart() => DateAdd(A_NowUTC, -A_TickCount // 1000, "Seconds")

; ==============================================================================
; Does it know this Windows? (RemoteDesktopTry.ahk: nothing changes on the PC)
; ==============================================================================
; 1 = yes, 0 = no, "" = not known. The add-on in use: tried once for each version
; of Windows' file, meanwhile the window goes on
KnowsWindows(path) {
    static asked := ""
    try mark := path "|" FileGetTime(path) "|" FileGetVersion(TERMSRV)
    catch
        return ""
    if (IniRead(REMOTE_INI, "Try", "Of", "") = mark)
        return IniRead(REMOTE_INI, "Try", "Knows", "")
    if (asked != mark && PeMachine(path) = PeMachine(A_AhkPath)) {
        asked := mark
        DirCreate(ACCOUNTS_DIR)
        try Run(TryCommand(path, REMOTE_INI, mark), , "Hide")
    }
    return ""
}

TryCommand(dll, answer, mark := "") => '"' A_AhkPath '" "' MACRO_DIR '\Lib\RemoteDesktopTry.ahk" "' dll '" "' answer '" "' mark '"'

; The one just downloaded, before anything is changed: { knows, why }
TryWrap(dll) {
    answer := A_Temp "\BeepBoop_try_" A_TickCount ".ini"
    if (PeMachine(dll) != PeMachine(A_AhkPath))              ; Windows on ARM: AutoHotkey cannot load it
        return { knows: "", why: "" }
    Run(TryCommand(dll, answer), , "Hide", &pid)
    if ProcessWaitClose(pid, TRY_MAX_S)
        ProcessClose(pid)
    said := { knows: IniRead(answer, "Try", "Knows", ""), why: IniRead(answer, "Try", "Why", "") }
    try FileDelete(answer)
    return said
}

; ==============================================================================
; Its file
; ==============================================================================
; The zip of its page, checked. The one of the last installation if it is still
; there, else downloaded
GetWrap() {
    kept := WRAP_DIR "\" WRAP_ZIP, path := A_Temp "\BeepBoop_" WRAP_ZIP
    for there in [kept, path]
        try if (FileExist(there) && ShaOf(FileRead(there, "RAW")) = WRAP_SHA)
            return there
    try FileDelete(path)
    try Download(WRAP_URL, path)
    catch
        throw Error("RDP Wrapper could not be downloaded from github.com.`n`nCheck the Internet connection, then try again.")
    try right := ShaOf(FileRead(path, "RAW")) = WRAP_SHA
    catch
        throw Error(TakenAway())
    if !right {
        try FileDelete(path)
        throw Error("The file received from github.com is not the expected one, so it is not used.`n`nTry again later, or on another Internet connection.")
    }
    return path
}

TakenAway() => "The files of RDP Wrapper went away at once: an antivirus does it.`n`nIf you trust RDP Wrapper, allow it in your antivirus, then try again."

; Unzipped and tried here, as a normal user. An error: it is of no use on this PC
CheckWrap(zip) {
    dir := A_Temp "\BeepBoop_wrap_" A_TickCount
    try {
        Unzip(zip, dir)
        said := TryWrap(WrapFolder(dir) "\TermWrap.dll")
        if (InStr(said.why, "(126)") && FileGone(A_WinDir "\System32\vcruntime140.dll"))         ; its page asks for it
            throw Error("RDP Wrapper needs Visual C++ of Microsoft, which is not on this PC.`n`nInstall it (free), then try again: " VISUAL_C)
        if (said.why != "")
            throw Error("Windows refuses to load RDP Wrapper on this PC: " said.why "`n`nAn antivirus, or Smart App Control of Windows, blocks it.")
        if (said.knows = 0)
            throw Error("RDP Wrapper " WRAP_VERSION " does not know this version of Windows yet (" FileGetVersion(TERMSRV) ").`n`n"
                . "Nothing was changed. A newer version is needed: " WRAP_PAGE)
    } finally
        try DirDelete(dir, true)
}

; The zip holds one folder for each type of PC: the one of this PC, with both
; files in it. An error says why there is none
WrapFolder(dir) {
    others := false
    loop files dir "\TermWrap.dll", "FR" {
        if (PeMachine(A_LoopFilePath) = PcMachine() && PeMachine(A_LoopFileDir "\Zydis.dll") = PcMachine())
            return A_LoopFileDir
        others := others || FileExist(A_LoopFileDir "\Zydis.dll")
    }
    throw Error(others ? "RDP Wrapper " WRAP_VERSION " has no version for this type of PC." : TakenAway())
}

; Type of processor a program is made for (0x8664, 0xAA64 = ARM, 0x14C = 32 bits)
PeMachine(path) {
    try {
        f := FileOpen(path, "r")
        f.Pos := 0x3C, f.Pos := f.ReadUInt() + 4
        return Integer(f.ReadUShort())
    }
    return 0
}

PcMachine() {
    mine := 0, pc := 0
    DllCall("IsWow64Process2", "Ptr", -1, "UShort*", &mine, "UShort*", &pc)
    return pc
}
