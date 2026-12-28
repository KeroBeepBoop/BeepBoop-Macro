; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/SafeWin.ahk - window calls that never fail on a window that is gone
; ==============================================================================
; Used by the macro and by the Accounts window (Accounts.ahk).
; ==============================================================================

#Requires AutoHotkey v2.0

; ------------------------------------------------------------------------------
; Window calls. A window (Roblox above all) can close or crash at any moment,
; and the Win* functions then throw "Target window not found". Every window
; call of the macro goes through these: they check that the window exists
; first, and also catch it closing between the check and the call.
; win: hwnd number, Gui object or WinTitle text. They return false / 0 / ""
; (positions: 0) when the window is gone.
; ------------------------------------------------------------------------------
WinThere(win) {
    if !win
        return 0
    try return WinExist(IsObject(win) ? win.Hwnd : win)
    return 0
}

SafeWinActivate(win) {
    if !WinThere(win)
        return false
    try {
        WinActivate(win)
        return true
    }
    return false
}

SafeWinRestore(win) {
    if !WinThere(win)
        return false
    try {
        WinRestore(win)
        return true
    }
    return false
}

SafeWinMinimize(win) {
    if !WinThere(win)
        return false
    try {
        WinMinimize(win)
        return true
    }
    return false
}

SafeWinClose(win) {
    if !WinThere(win)
        return false
    try {
        WinClose(win)
        return true
    }
    return false
}

SafeWinMove(x, y, w, h, win) {
    if !WinThere(win)
        return false
    try {
        WinMove(x, y, w, h, win)
        return true
    }
    return false
}

SafeWinGetPos(&x := 0, &y := 0, &w := 0, &h := 0, win := "") {
    x := y := w := h := 0
    if !WinThere(win)
        return false
    try {
        WinGetPos(&x, &y, &w, &h, win)
        return true
    }
    x := y := w := h := 0
    return false
}

SafeWinGetClientPos(&x := 0, &y := 0, &w := 0, &h := 0, win := "") {
    x := y := w := h := 0
    if !WinThere(win)
        return false
    try {
        WinGetClientPos(&x, &y, &w, &h, win)
        return true
    }
    x := y := w := h := 0
    return false
}

; -1 minimized, 1 maximized, 0 neither, "" gone
SafeWinGetMinMax(win) {
    if !WinThere(win)
        return ""
    try return WinGetMinMax(win)
    return ""
}

SafeWinGetStyle(win) {
    if !WinThere(win)
        return 0
    try return WinGetStyle(win)
    return 0
}

SafeWinGetExStyle(win) {
    if !WinThere(win)
        return 0
    try return WinGetExStyle(win)
    return 0
}

SafeWinGetPID(win) {
    if !WinThere(win)
        return 0
    try return WinGetPID(win)
    return 0
}

SafeWinSetRegion(options, win) {
    if !WinThere(win)
        return false
    try {
        WinSetRegion(options, win)
        return true
    }
    return false
}

SafeWinSetTransparent(n, win) {
    if !WinThere(win)
        return false
    try {
        WinSetTransparent(n, win)
        return true
    }
    return false
}

; Kept here: Update.ahk is also loaded by Accounts.ahk and Make Release.ahk, which have no Remote.ahk
; First line of each repeated timer: brief := BriefThread() (gone when its function returns)
class BriefThread {
    static open := 0
    __New() => BriefThread.open++
    __Delete() => BriefThread.open--
}
