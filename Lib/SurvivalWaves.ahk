; ==============================================================================
; Stadium Survival: the wave reached, and the boosts (user 22/12/2026: "after 10
; games at least, see the max of waves the macro can do, and use the boosts if
; you get to that wave"; 25/12: only at the best one, no longer one below)
; The "Wave NN" counter is read during the match (no click). At the end, the
; "Extra Rewards!" panel: "Use Boosts" spends items (up to 12 of each, the
; sliders are left as they are) for a bonus on that run, "Don't Use" keeps them.
; Use Boosts only when the Activity tab says "Best wave", with at least
; SURVIVAL_BOOST_GAMES games kept and a wave as high as the best of them.
; Any doubt (wave not read) = Don't Use.
; The waves of the last SURVIVAL_WAVES_KEPT games are kept on disk: one lucky
; game with strong players doesn't count for ever.
; ==============================================================================
global SURVIVAL_BOOST_GAMES := 10
global SURVIVAL_WAVES_KEPT  := 30
global SURVIVAL_WAVES_FILE  := A_ScriptDir "\Lib\Settings\survival_waves.txt"
global PT_STADIUM_USE_BOOSTS := [585, 376]
global WAVE_READ_EVERY := 3000            ; ms between two looks
global WAVE_READ_JUMP  := 20              ; waves at most between two good reads
global WAVE_ZONE       := [200, 58, 262, 75]   ; client: the end of "Wave" and the number (3 digits)
global WAVE_FIRST_X    := 218             ; the number's first column (217 for a 4 or a 7), its first row
global WAVE_FIRST_Y    := 60
global WAVE_DIGIT_MIN  := 0.76            ; correlation with a digit's picture (847 captures: digits 0.80 and up, anything else 0.65 at most)
global WAVE_SAME_MAX   := 3               ; difference with the points of the last look (one from white to black: 1). Two digits: 15 at least
global survivalWave     := 0              ; best wave read in this match
global survivalWaveSeen := 0              ; last read (a wave counts once read twice in a row)
global survivalWaveNext := 0
global survivalWaves    := 0              ; waves of the last games, oldest first
global survivalBoostsOn := ""             ; this end screen: true / false once decided

; Digits of the counter, the mean of 787 captures (10-24/12/2026): 0-9 = how white,
; "." = not compared (more than one pixel away from the digit: the scenery). Each
; picture has one pixel around the digit.
global WAVE_DIGITS := Map(
    "0", "..004899610.. .00899999940. .079999999910 0199996899970 0599910079990 089980.029991 099960..09993 099950..09993 089960..09993 079980.029992 0599910069990 0199996799970 .079999999910 .00899999940. ..003788510.. ....000000...",
    "1", "..003981 .0059994 00699994 07999994 49999994 29999994 03619994 .0009994 ...09994 ...09994 ...09994 ...09994 ...09994 ...09994 ...05880 ...00000",
    "2", ".0026998400.. .05999999800. 049999999970. 0899976999920 1999500199950 299910.089960 09991.0299950 0000002999910 ...005999960. .00399999600. 006999982000. 0699999655530 1999999999991 2999999999991 0589999999960 0000000000000",
    "3", ".0037998500.. 007999999920. 059999999980. 0799954799940 0179200199950 .000089999920 ....29999930. ....19999960. 0000035899940 1785000079980 3999100079980 1999954799950 0699999999910 007999999820. .0026887400.. ...000000....",
    "4", "..03971007980 ..08996019993 ..19995019993 .039991019993 .069980.19993 .089970.19993 .199940019993 1399999999993 1599999999993 1499999999993 .012222249993 ........19993 ........19993 ........19992 ........06870 ........00000",
    "5", ".0399999991 .0999999994 .0999999994 .2999644440 049990000.. 0599999600. 07999999920 08999999990 04999589995 .0010008998 00420008997 07997579995 09999999990 02999999920 .004788500. ...000000..",
    "6", "...000479950 ..0059999980 ..0699999980 .04999986410 .199982000.. 0499820000.. 07999999710. 189999999920 199999999980 199980049992 189960019992 059983269981 019999999960 .03999999700 ..016887300. ...000000...",
    "7", "0499999999950 1799999999981 1699999999971 1145555799950 ..00000699920 .....0499950. ....01899820. ....0699930.. ...0399960... ...0799920... ...289950.... ..0499920.... ..069971..... ..069960..... ..048830..... ...0000......",
    "8", ".0026998300.. .05999999810. 039999999960. 079995489991. 079980059991. 049999999960. .08999999910. 049999999970. 0899832799920 2999200089950 1999300189940 089994489992. 049999999970. .05999999700. .0016887300.. ...000000....",
    "9", ".016998500.. 03999999810. 18999999970. 59995269992. 799700089940 699931599950 299999999950 049999999950 .01699899920 ..000069991. .0000599960. 03568999810. 2999999920.. 299999810... 07886200.... 000000......"
)

; The number after "Wave", -1 when it can't be read. A digit is compared on its
; strokes and on the black outline right around them, nothing else: over snow or
; white sand (infinites) the 4 and the 7 were missed, "40" too (24/12/2026).
; Most of the time it is the same as at the last look (26/12/2026): its points are first
; compared with those read then, 30 times quicker. Not the same ones: it is read again.
ReadWave(shot := true) {
    static pics := 0, last := { text: "", digits: [], after: 0, img: 0 }
    z := WAVE_ZONE, cols := z[3] - z[1] + 1
    if !IsObject(pics) {
        pics := []
        for d, pic in WAVE_DIGITS {
            tpl := { d: d, w: InStr(pic, " ") - 3, at: [], a: [], s: 0, v: 0 }
            for y, row in StrSplit(pic, " ") {
                loop parse row
                    if (A_LoopField != ".")
                        a := A_LoopField / 9, tpl.at.Push((y - 1) * cols + A_Index - 1), tpl.a.Push(a), tpl.s += a, tpl.v += a * a
            }
            tpl.v -= tpl.s * tpl.s / tpl.a.Length
            pics.Push(tpl)
        }
    }
    img := GridColors(z[1], z[2], cols, z[4] - z[2] + 1, , , , shot)
    Spot(x, y) => (y - z[2]) * cols + x - z[1] + 1
    loop 8 {                                     ; the bar of the "e" of "Wave": the counter is there, in its place
        c := img[Spot(201 + A_Index, 68)]
        if (Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) < 190)
            return -1
    }
    for i, c in img                              ; how white: 0-1
        img[i] := Max(0, Min(1, (Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) - 60) / 180))

    ; How much it looks like that digit there (correlation). k: corner of its picture
    Fit(tpl, k) {
        sb := sbb := sab := 0
        for i, there in tpl.at
            b := img[k + there], sb += b, sbb += b * b, sab += tpl.a[i] * b
        i := tpl.at.Length, vb := sbb - sb * sb / i
        return vb > 0 ? (sab - tpl.s * sb / i) / Sqrt(tpl.v * vb) : 0
    }
    ; Where the next digit would begin: something as white as a digit, that was not there
    NewAt(x) {
        white := false, moved := 0
        loop z[4] - z[2] + 1 {
            y := z[2] - 1 + A_Index
            loop Min(11, z[3] - x + 2)
                i := Spot(x - 2 + A_Index, y), white := white || img[i] >= 0.5, moved += Abs(img[i] - last.img[i])
        }
        return white && moved > WAVE_SAME_MAX
    }
    changed := 0
    for one in last.digits
        for there in one.tpl.at
            changed += Abs(img[one.k + there] - last.img[one.k + there])
    same := last.text != "" && changed <= WAVE_SAME_MAX
    if (same && (last.digits.Length = 3 || !NewAt(last.after)))
        return Integer(last.text)

    text := same ? last.text : "", at := same ? last.after : WAVE_FIRST_X, digits := same ? last.digits.Clone() : []
    while (digits.Length < 3) {
        best := 0, bestS := 0, bestX := 0, bestK := 0
        for tpl in pics {
            for ox in (digits.Length ? [-1, 0, 1, 2] : [-1, 0, 1]) {
                if (at + ox + tpl.w > z[3])
                    continue
                for oy in [0, -1, 1]
                    if ((s := Fit(tpl, k := Spot(at + ox - 1, WAVE_FIRST_Y - 1 + oy))) > bestS)
                        best := tpl, bestS := s, bestX := at + ox, bestK := k
            }
        }
        if (bestS < WAVE_DIGIT_MIN)
            break
        text .= best.d, at := bestX + best.w + 2, digits.Push({ tpl: best, k: bestK })
    }
    if (text = "")
        return -1
    last := { text: text, digits: digits, after: at, img: img }
    return Integer(text)
}

; During a Survival match (CheckScheduledTasks): keeps the best wave read
SurvivalWaveTick() {
    global survivalWave, survivalWaveSeen, survivalWaveNext
    if (A_TickCount < survivalWaveNext || !StadiumPlaysSurvival() || !InStadiumMatch() || !matchLive)
        return
    survivalWaveNext := A_TickCount + WAVE_READ_EVERY
    n := ReadWave()
    if (n < 1)
        return
    if (n = survivalWaveSeen && n > survivalWave && (!survivalWave || n <= survivalWave + WAVE_READ_JUMP))
        survivalWave := n
    survivalWaveSeen := n
}

; Start of a match (PlayMatch)
SurvivalWaveReset() {
    global survivalWave := 0, survivalWaveSeen := 0, survivalWaveNext := 0, survivalBoostsOn := ""
}

SurvivalWavesLoad() {
    global survivalWaves
    if IsObject(survivalWaves)
        return
    survivalWaves := []
    try {
        loop parse FileRead(SURVIVAL_WAVES_FILE), ",", " `r`n"
            if (IsInteger(A_LoopField) && A_LoopField > 0)
                survivalWaves.Push(Integer(A_LoopField))
    }
}

SurvivalBestWave() {
    SurvivalWavesLoad()
    best := 0
    for n in survivalWaves
        best := Max(best, n)
    return best
}

; "Extra Rewards!" is on screen: use the boosts for this run?
SurvivalUsesBoosts() {
    global survivalBoostsOn
    if !StadiumPlaysSurvival()
        return false
    if (survivalBoostsOn != "")                  ; decided once per match
        return survivalBoostsOn
    best := SurvivalBestWave(), games := survivalWaves.Length
    survivalBoostsOn := AppConfig.HasOwnProp("SurvivalBoosts") && AppConfig.SurvivalBoosts = "Best wave"
        && survivalWave > 0 && games >= SURVIVAL_BOOST_GAMES && survivalWave >= best
    WallLog("Survival boosts: wave " (survivalWave ? survivalWave : "not read") ", best of the last " games " game(s) " best
        . (games < SURVIVAL_BOOST_GAMES ? " (" SURVIVAL_BOOST_GAMES " needed)" : "") ": " (survivalBoostsOn ? "Use Boosts" : "Don't Use"))
    SaveDebugCapture("StadiumBoosts", , STADIUM_WALL_CAPTURES)
    return survivalBoostsOn
}

; Clicks "Use Boosts". One click only (it spends items): still there after it,
; the caller clicks "Don't Use". Returns true once the panel is gone.
SurvivalUseBoosts() {
    global survivalBoostsOn := false             ; never twice in a match
    AddToLog("Extra Rewards: Use Boosts (wave " survivalWave ")")
    ClickPoint(PT_STADIUM_USE_BOOSTS)
    loop 10 {
        Sleep(300)
        if !ExtraRewardsSeen()
            return true
    }
    WallLog("Survival boosts: panel still there after Use Boosts, Don't Use now")
    return false
}

; "Survival Boosts!": after a Survival match lost by a disconnection, the main lobby asks there what
; the end screen asks (user 25/12/2026: "elle a la pop-up pour si elle veut utiliser ses boosts ou
; non [...] elle se bloque": 19:11, the way to the Stadium made 3 times under it, 90 s each).
; Captures 18:53 and 18:54 (Snapshot_20261225): "Pick Teleport" opened under it moves it up.
global SURVIVAL_POPUP_UP   := [0, 174]         ; px it is moved up by: alone, over "Pick Teleport"
global PT_SURVIVAL_USE     := [338, 379]
global PT_SURVIVAL_DONT    := [461, 379]
global PT_SURVIVAL_X       := [519, 206]
global SURVIVAL_POPUP_WAIT := 8000             ; ms at most for it to come up, back from a disconnection
global SURVIVAL_POPUP_GONE := 1500             ; ms for it to close after a click
global survivalPopupDue    := false            ; reconnected from a Survival: it is coming

; Its two buttons side by side, its red cross, dark around them. up: how far it is moved up
SurvivalPopupSeen(&up := 0) {
    for y in SURVIVAL_POPUP_UP {
        if (ShowsColour("green", 286, 379 - y) && ShowsColour("green", 391, 379 - y) && ShowsColour("green", 338, 369 - y)
            && ShowsColour("red", 409, 379 - y) && ShowsColour("red", 514, 379 - y) && ShowsColour("red", 461, 369 - y)
            && ShowsColour("dark", 400, 379 - y) && ShowsColour("dark", 275, 379 - y) && ShowsColour("dark", 526, 379 - y)
            && ShowsColour("dark", 400, 358 - y) && ShowsColour("red", 504, 206 - y) && ShowsColour("red", 535, 206 - y))
            return (up := y, true)
    }
    return false
}

; Same choice as at the end of a match (Activity tab, "Use boosts"): Use Boosts one time at most,
; else Don't Use, then its cross. waitMs: how long it is waited for; true = closed
CloseSurvivalPopup(waitMs := 0) {
    global survivalBoostsOn, survivalPopupDue := false
    if !WaitUntil(() => SurvivalPopupSeen(), waitMs, 200)
        return false
    Sleep(400)                                 ; it slides in
    clicks := [["Don't Use", PT_SURVIVAL_DONT], ["Don't Use", PT_SURVIVAL_DONT], ["its cross", PT_SURVIVAL_X]]
    if SurvivalUsesBoosts() {
        survivalBoostsOn := false              ; it spends items: never twice
        clicks.InsertAt(1, ["Use Boosts", PT_SURVIVAL_USE])
    }
    for click in clicks {
        if !SurvivalPopupSeen(&up)
            return true
        AddToLog("Survival Boosts window: " click[1])
        ClickPoint([click[2][1], click[2][2] - up])
        if WaitUntil(() => !SurvivalPopupSeen(), SURVIVAL_POPUP_GONE)
            return true
    }
    AddToLog("Survival Boosts window: still open")
    SaveDebugCapture("SurvivalBoostsWindow", , true)
    return false
}

; End of a match: its wave is kept
SurvivalWaveDone() {
    global survivalWave
    if !survivalWave
        return
    SurvivalWavesLoad()
    survivalWaves.Push(survivalWave)
    while (survivalWaves.Length > SURVIVAL_WAVES_KEPT)
        survivalWaves.RemoveAt(1)
    WallLog("Survival: wave " survivalWave " reached (best of the last " survivalWaves.Length " game(s): " SurvivalBestWave() ")")
    survivalWave := 0
    text := ""
    for n in survivalWaves
        text .= (text = "" ? "" : ",") n
    try {
        f := FileOpen(SURVIVAL_WAVES_FILE, "w", "UTF-8-RAW")
        f.Write(text), f.Close()
    }
}
