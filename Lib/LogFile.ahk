; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/LogFile.ahk - the log kept in a file (22/12/2026, user)
; ==============================================================================
; Every line of the log also goes to Logs\BeepBoop_<date>.txt: one file a day,
; the last LOG_KEEP_DAYS days kept. What happened during the night can be read
; later, also after a crash or a restart (the log box starts empty again then).
; Never in it: the Discord webhook URL and the bot token. The macro's folder is
; left out of the paths (no Windows account name in a log that is shared).
; ==============================================================================

#Requires AutoHotkey v2.0

global LOG_DIR       := A_ScriptDir "\Logs"
global LOG_KEEP_DAYS := 7

LogFilePath(day := "") => LOG_DIR "\BeepBoop_" (day != "" ? day : FormatTime(, "yyyy-MM-dd")) ".txt"

; One line in the file of the day. Opened and closed each time: nothing is lost
; in a crash, and two copies of the macro (during a restart) can write in it.
LogToFile(text) {
    static day := "", failed := false
    today := FormatTime(, "yyyy-MM-dd")
    try {
        if (today != day) {
            day := today
            DirCreate(LOG_DIR)
            TrimLogFiles()
        }
        FileAppend(FormatTime(, "HH:mm:ss") "  " CleanLogText(text) "`r`n", LogFilePath(today), "UTF-8")
        failed := false
    } catch as e {
        if !failed                         ; said once, not at each line
            try AppendLog("Log file not written: " e.Message)
        failed := true, day := ""          ; folder deleted meanwhile: made again at the next line
    }
}

; What must not be in a file that is shared, on one line
CleanLogText(text) {
    text := RegExReplace(String(text), "i)https?://[\w.]*discord(?:app)?\.com/api/webhooks/\S+", "(webhook URL)")
    text := RegExReplace(text, "[\w-]{23,30}\.[\w-]{6,7}\.[\w-]{27,}", "(bot token)")
    if (IsSet(remote) && remote.token != "")
        text := StrReplace(text, remote.token, "(bot token)")
    text := StrReplace(text, A_ScriptDir "\", "")
    return RegExReplace(text, "\R+", " ")
}

; First line of each launch: what is needed to understand a log sent for help
LogFileHeader() {
    LogToFile("===== BeepBoop Macro " MACRO_VERSION ", " PresetLabel() " (" AppConfig.Mode "), Windows " A_OSVersion
        . ", screen " A_ScreenWidth "x" A_ScreenHeight " at " Round(A_ScreenDPI / 96 * 100) " %"
        . (SysGet(0x1000) ? ", remote desktop" : "") " =====")       ; SM_REMOTESESSION
}

TrimLogFiles() {
    oldest := FormatTime(DateAdd(A_Now, -LOG_KEEP_DAYS, "Days"), "yyyy-MM-dd")
    old := []
    loop files LOG_DIR "\BeepBoop_*.txt" {
        if (RegExMatch(A_LoopFileName, "^BeepBoop_(\d{4}-\d{2}-\d{2})\.txt$", &m) && StrCompare(m[1], oldest) <= 0)
            old.Push(A_LoopFileFullPath)
    }
    for path in old
        try FileRecycle(path)
}

; "Open Logs" button (Main tab): the folder, with the file of the day selected
OpenLogFolder() {
    path := LogFilePath()
    try {
        if FileExist(path) {
            Run('explorer.exe /select,"' path '"')
        } else {
            DirCreate(LOG_DIR)
            Run('explorer.exe "' LOG_DIR '"')
        }
    } catch as e
        AddToLog("Log folder not opened: " e.Message)
}
