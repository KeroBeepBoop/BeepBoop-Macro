; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/RemoteDesktopTry.ahk "<TermWrap.dll>" "<answer file>" "<mark>"
; ==============================================================================
; Does this RDP Wrapper know this version of Windows? (24/12/2026)
; It changes Windows' Remote Desktop service only in the memory of the program
; that loads it, and says nothing when it does not find its places (Windows was
; updated). So it is loaded here, in a small program made for that, as a normal
; user: the file of Windows is compared before and after, then all is forgotten.
; Nothing changes on the PC. Under a second.
; Answer: [Try] Why = Windows does not load it, Knows = 1 / 0, Of = mark, last.
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

if (A_Args.Length < 2)
    ExitApp(2)
OnError((*) => ExitApp(3))
DllCall("SetErrorMode", "UInt", 0x8001)                ; no window of Windows for a file it cannot load
TryIt(A_Args[1])

TryIt(dll) {
    at := DllCall("LoadLibraryExW", "Str", "termsrv.dll", "Ptr", 0, "UInt", 0x800, "Ptr")          ; the one of System32
    if !at
        Answer("", "termsrv.dll: " OSError().Message)
    head := at + NumGet(at, 0x3C, "UInt"), first := head + 24 + NumGet(head, 20, "UShort"), parts := []
    loop NumGet(head, 6, "UShort") {                   ; its parts: code (0x20), values it may write (0x80000000)
        one := first + (A_Index - 1) * 40, flags := NumGet(one, 36, "UInt")
        if !(flags & 0x80000020)
            continue
        part := { at: at + NumGet(one, 12, "UInt"), was: Buffer(NumGet(one, 8, "UInt")), code: flags & 0x20 }
        DllCall("RtlMoveMemory", "Ptr", part.was, "Ptr", part.at, "Ptr", part.was.Size)
        parts.Push(part)
    }
    if !DllCall("LoadLibraryExW", "Str", dll, "Ptr", 0, "UInt", 8, "Ptr")            ; 8: its own folder is searched for Zydis.dll
        Answer("", OSError().Message)
    several := false, allowed := 0
    for part in parts {
        i := 0
        while (i + 8 <= part.was.Size) {
            if (NumGet(part.was, i, "Int64") != NumGet(part.at, i, "Int64")) {
                if part.code
                    several := several || WritesIt(part, i)
                else
                    loop 2
                        allowed += (k := i + (A_Index - 1) * 4, NumGet(part.at, k, "UInt") = 1 && NumGet(part.was, k, "UInt") != 1)
            }
            i += 8
        }
    }
    Answer(several && allowed >= 3 ? 1 : 0)            ; 26H2: 1 place, 6 values
}

; Its change for "several desktops" is the only one that writes the number 0x100
; in the code (CDefPolicy::Query, all its versions)
WritesIt(part, i) {
    k := Max(i - 3, 0), last := Min(i + 7, part.was.Size - 4)
    while (k <= last) {
        if (NumGet(part.at, k, "UInt") = 0x100 && NumGet(part.was, k, "UInt") != 0x100)
            return true
        k++
    }
    return false
}

Answer(knows, why := "") {
    IniWrite(why, A_Args[2], "Try", "Why")
    IniWrite(knows, A_Args[2], "Try", "Knows")
    IniWrite(A_Args.Length > 2 ? A_Args[3] : "", A_Args[2], "Try", "Of")
    ExitApp(0)
}
