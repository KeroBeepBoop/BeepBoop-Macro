; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/PictureFile.ahk - the pictures of imageForCS.ahk, and those of the user
; ==============================================================================
; Read and changed by Recapture.ahk (System tab > Image Tools). A picture the
; user captured again must outlive an update (Update.ahk): the file as it came
; with this version is kept beside (imageForCS.backup.ahk), the pictures that
; differ from it are his. pictures.ini: the version of that file ([Original]),
; and the boxes for which a search zone was widened ([Zones]).
; ==============================================================================

#Requires AutoHotkey v2.0

global PATTERN_FILE   := A_ScriptDir "\Lib\imageForCS.ahk"
global PATTERN_BACKUP := A_ScriptDir "\Lib\imageForCS.backup.ahk"
global MY_PICTURES    := A_ScriptDir "\Lib\Settings\pictures.ini"

; Every 'name := "|<...>..."' of the file that is not inside a /* */ comment
PatternEntries(text) {
    comments := [], pos := 1
    while (pos := RegExMatch(text, "s)/\*.*?\*/", &c, pos)) {
        comments.Push([c.Pos, c.Pos + c.Len])
        pos := c.Pos + c.Len
    }
    entries := [], pos := 1
    while (pos := RegExMatch(text, 'm)^(\w+)[ \t]*:=[ \t]*\R?[ \t]*"(\|<[^"]*|)"', &m, pos)) {
        inComment := false
        for range in comments {
            if (m.Pos >= range[1] && m.Pos < range[2])
                inComment := true
        }
        if !inComment
            entries.Push({ name: m[1], value: m[2], pos: m.Pos(2), len: m.Len(2) })
        pos := m.Pos + m.Len
    }
    return entries
}

WriteText(path, text) {
    out := FileOpen(path, "w", "UTF-8-RAW")
    out.Write(text)
    out.Close()
}

; Zones a picture is searched in: every "Seen(Name, R_ZONE" of the Lib files,
; with the [x1, y1, x2, y2] of "global R_ZONE := [...]".
PatternZones(name, lib := A_ScriptDir "\Lib") {
    sources := []
    loop files lib "\*.ahk" {
        if !RegExMatch(A_LoopFileName, "i)^(FindText|Gdip_All|imageForCS|imageForCS\.backup)\.ahk$")
            sources.Push({ path: A_LoopFileFullPath, text: FileRead(A_LoopFileFullPath, "UTF-8") })
    }
    zoneNames := Map()
    for src in sources {
        pos := 1
        ; Seen / SeenAny / SeenExact / SeenAnyExact(Name, R_ZONE  or  pattern: Name, region: R_ZONE (map intros)
        while (pos := RegExMatch(src.text, "(?:\bSeen(?:Any)?(?:Exact)?\(\s*|\bpattern:\s*)" name
                                 . "\s*,\s*(?:region:\s*)?(R_\w+)", &m, pos)) {
            zoneNames[m[1]] := true
            pos += m.Len
        }
    }
    zones := []
    for zoneName in zoneNames {
        for src in sources {
            if RegExMatch(src.text, "m)^global\s+" zoneName "\s*:=\s*\[\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*\]", &z) {
                zones.Push({ name: zoneName, path: src.path, box: [Integer(z[1]), Integer(z[2]), Integer(z[3]), Integer(z[4])] })
                break
            }
        }
    }
    return zones
}

BoxInside(box, zone, margin) {
    return box[1] >= zone[1] - margin && box[2] >= zone[2] - margin
        && box[3] <= zone[3] + margin && box[4] <= zone[4] + margin
}

; Grows a zone constant in its source file so that it contains box (+ 6 px)
WidenZone(zone, box) {
    pad := 6
    z := zone.box
    newBox := [Min(z[1], box[1] - pad), Min(z[2], box[2] - pad), Max(z[3], box[3] + pad), Max(z[4], box[4] + pad)]
    text := FileRead(zone.path, "UTF-8")
    text := RegExReplace(text, "m)^(global\s+" zone.name "\s*:=\s*)\[[^\]]*\]",
                         "${1}[" newBox[1] ", " newBox[2] ", " newBox[3] ", " newBox[4] "]", , 1)
    WriteText(zone.path, text)
    AddToLog(Format("Zone {} widened to {},{} - {},{}.", zone.name, newBox*))
}

; ==============================================================================
; The user's own pictures
; ==============================================================================
; Before a picture of the user goes in: the file as it came with this version
KeepOriginal() {
    if IsOriginalKept()
        return
    FileCopy(PATTERN_FILE, PATTERN_BACKUP, 1)
    IniWrite(VersionIn(A_ScriptDir), MY_PICTURES, "Original", "Version")
}

; The version of the files (Update.ahk), not of this program: the Accounts window
; may have updated them since it was opened
IsOriginalKept() => FileExist(PATTERN_BACKUP) && IniRead(MY_PICTURES, "Original", "Version", "") = VersionIn(A_ScriptDir)

NoteZone(name, box) {
    was := IniRead(MY_PICTURES, "Zones", name, "")
    IniWrite(was (was = "" ? "" : "|") box[1] "," box[2] "," box[3] "," box[4], MY_PICTURES, "Zones", name)
}

; Puts the user's pictures and zones in the files of a new version (lib: its Lib
; folder), before they are used. Returns the number of pictures
PutMyPictures(lib) {
    path := lib "\imageForCS.ahk", backup := lib "\imageForCS.backup.ahk", count := 0
    if FileExist(backup)                         ; a file of the author's, not of this version
        FileDelete(backup)
    if IsOriginalKept() {
        new := FileRead(path, "UTF-8")
        mixed := MixPictures(FileRead(PATTERN_FILE, "UTF-8"), FileRead(PATTERN_BACKUP, "UTF-8"), new, &count)
        if count
            WriteText(backup, new), WriteText(path, mixed)
    }
    loop parse IniRead(MY_PICTURES, "Zones", , ""), "`n" {
        if !(at := InStr(A_LoopField, "="))
            continue
        for text in StrSplit(SubStr(A_LoopField, at + 1), "|") {
            box := StrSplit(text, ",")
            if (box.Length != 4)
                continue
            for i, value in box
                box[i] := Integer(value)
            for zone in PatternZones(SubStr(A_LoopField, 1, at - 1), lib)
                if !BoxInside(box, zone.box, 0)
                    WidenZone(zone, box)
        }
    }
    return count
}

; new, with what the user changed in his file: mine, against the same one as it
; came. Changed by the new version too: both are accepted (a picture may hold several)
MixPictures(mine, original, new, &count := 0) {
    was := Map(), own := Map(), count := 0
    for e in PatternEntries(original)
        was[e.name] := e.value
    for e in PatternEntries(mine)
        if (was.Has(e.name) && was[e.name] !== e.value)
            own[e.name] := e.value
    entries := PatternEntries(new)
    loop entries.Length {                        ; from the end: positions before stay valid
        e := entries[entries.Length - A_Index + 1]
        if (!own.Has(e.name) || own[e.name] == e.value)
            continue
        value := own[e.name]
        if (e.value !== was[e.name]) {
            value := e.value
            for part in StrSplit(own[e.name], "|<") {
                if (part != "" && !InStr(was[e.name] e.value, "|<" part, true))
                    value .= "|<" part
            }
        }
        if (value == e.value)
            continue
        new := SubStr(new, 1, e.pos - 1) value SubStr(new, e.pos + e.len)
        count++
    }
    return new
}
