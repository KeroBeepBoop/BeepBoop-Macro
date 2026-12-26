; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Web.ahk - answers and files from the Internet: JSON, zip, fingerprint
; ==============================================================================
; Used by the Discord bot (Remote.ahk), the updates (Update.ahk) and RDP Wrapper
; (RemoteDesktop.ahk): Macro.ahk, Accounts.ahk and the small programs of Lib.
; ==============================================================================

#Requires AutoHotkey v2.0

; Answer as UTF-8 (WinHttp's ResponseText may read it as another charset)
HttpText(http) {
    try {
        body := http.ResponseBody
        size := body.MaxIndex() + 1
        pData := NumGet(ComObjValue(body), 8 + A_PtrSize, "Ptr")
        return StrGet(pData, size, "UTF-8")
    }
    return http.ResponseText
}

; Windows has a tool for it since 2018, else its own zip folders
Unzip(zip, dir) {
    DirCreate(dir)
    tool := A_WinDir "\System32\tar.exe"
    if !(FileExist(tool) && RunWait('"' tool '" -xf "' zip '" -C "' dir '"', , "Hide") = 0)
        DirCopy(zip, dir, true)
}

; SHA-256 of a Buffer, as text
ShaOf(data) {
    hash := Buffer(32), text := ""
    if DllCall("bcrypt\BCryptHash", "Ptr", 0x41, "Ptr", 0, "UInt", 0, "Ptr", data, "UInt", data.Size, "Ptr", hash, "UInt", 32, "UInt")     ; 0x41 = SHA-256
        throw Error("Windows could not check the file.")
    loop 32
        text .= Format("{:02x}", NumGet(hash, A_Index - 1, "UChar"))
    return text
}

; ==============================================================================
; Minimal JSON reader (answers of Discord and GitHub): Map / Array / string;
; numbers as strings (ids are too big), true = 1, false = 0, null = ""
; ==============================================================================
JsonParse(text) {
    pos := 1
    return JsonValue(text, &pos)
}

JsonSkip(t, &p) {
    while (p <= StrLen(t) && InStr(" `t`r`n", SubStr(t, p, 1)))
        p++
}

JsonValue(t, &p) {
    JsonSkip(t, &p)
    c := SubStr(t, p, 1)
    if (c = "{") {
        obj := Map(), p++
        JsonSkip(t, &p)
        if (SubStr(t, p, 1) = "}") {
            p++
            return obj
        }
        loop {
            JsonSkip(t, &p)
            key := JsonStr(t, &p)
            JsonSkip(t, &p)
            if (SubStr(t, p, 1) != ":")
                throw Error("Bad JSON (no colon at " p ")")
            p++
            obj[key] := JsonValue(t, &p)
            JsonSkip(t, &p)
            c := SubStr(t, p, 1), p++
            if (c = "}")
                return obj
            if (c != ",")
                throw Error("Bad JSON (object at " p ")")
        }
    }
    if (c = "[") {
        arr := [], p++
        JsonSkip(t, &p)
        if (SubStr(t, p, 1) = "]") {
            p++
            return arr
        }
        loop {
            arr.Push(JsonValue(t, &p))
            JsonSkip(t, &p)
            c := SubStr(t, p, 1), p++
            if (c = "]")
                return arr
            if (c != ",")
                throw Error("Bad JSON (array at " p ")")
        }
    }
    if (c = '"')
        return JsonStr(t, &p)
    if RegExMatch(t, "-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?", &m, p) && m.Pos = p {
        p += m.Len
        return m[0]
    }
    for word in ["true", "false", "null"] {
        if (SubStr(t, p, StrLen(word)) == word) {
            p += StrLen(word)
            return word = "true" ? 1 : (word = "false" ? 0 : "")
        }
    }
    throw Error("Bad JSON at " p)
}

JsonStr(t, &p) {
    if (SubStr(t, p, 1) != '"')
        throw Error("Bad JSON (string at " p ")")
    p++
    out := ""
    loop {
        q := RegExMatch(t, '["\\]', &m, p)
        if !q
            throw Error("Bad JSON (open string)")
        out .= SubStr(t, p, q - p)
        if (m[0] = '"') {
            p := q + 1
            return out
        }
        e := SubStr(t, q + 1, 1)
        switch e, true {
            case "n": out .= "`n"
            case "r": out .= "`r"
            case "t": out .= "`t"
            case "b": out .= "`b"
            case "f": out .= "`f"
            case "u":
                try out .= Chr(Integer("0x" SubStr(t, q + 2, 4)))
                p := q + 6
                continue
            default: out .= e
        }
        p := q + 2
    }
}
