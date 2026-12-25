; ==============================================================================
; Stadium Survival: the wave reached, and the boosts (user 22/12/2026: "after 10
; games at least, see the max of waves the macro can do, and use the boosts if
; you get to that wave, maybe one below")
; The "Wave NN" counter is read during the match (no click). At the end, the
; "Extra Rewards!" panel: "Use Boosts" spends items (up to 12 of each, the
; sliders are left as they are) for a bonus on that run, "Don't Use" keeps them.
; Use Boosts only when the Activity tab says "Near best wave", with at least
; SURVIVAL_BOOST_GAMES games kept and a wave at most SURVIVAL_BOOST_UNDER below
; the best of them. Any doubt (wave not read) = Don't Use.
; The waves of the last SURVIVAL_WAVES_KEPT games are kept on disk: one lucky
; game with strong players doesn't count for ever.
; ==============================================================================
global SURVIVAL_BOOST_GAMES := 10
global SURVIVAL_BOOST_UNDER := 1
global SURVIVAL_WAVES_KEPT  := 30
global SURVIVAL_WAVES_FILE  := A_ScriptDir "\Lib\Settings\survival_waves.txt"
global PT_STADIUM_USE_BOOSTS := [585, 376]
global WAVE_READ_EVERY := 3000            ; ms between two looks
global WAVE_READ_JUMP  := 20              ; waves at most between two good reads
global WAVE_ZONE       := [200, 58, 252, 75]   ; client: the end of "Wave" and the number
global WAVE_FIRST_X    := 218             ; the number's first column (217 for a 4 or a 7), its first row
global WAVE_FIRST_Y    := 60
global WAVE_DIGIT_MIN  := 0.76            ; correlation with a digit's picture (847 captures: digits 0.80 and up, anything else 0.65 at most)
global survivalWave     := 0              ; best wave read in this match
global survivalWaveSeen := 0              ; last read (a wave counts once read twice in a row)
global survivalWaveNext := 0
global survivalWaves    := 0              ; waves of the last games, oldest first
global survivalBoostsOn := ""             ; this end screen: true / false once decided

; Digits of the counter (white 0-9, 14 rows; captures of 14-22/12/2026)
global WAVE_DIGITS := Map(
    "0", "00999999900 09999999990 09999999994 99990009999 99990004999 99940000999 99940000999 99940000999 99990000999 49990009999 09999999994 09999999990 00999999900 00009999000",
    "1", "009999 099999 999999 999999 999999 090999 000999 000999 000999 000999 000999 000999 000999 000999",
    "2", "07999999900 09999999990 99999999990 99920009992 99900009999 99900009992 00000099990 00007999990 00099999900 09999990000 99999999990 99999999999 99999999999 79999999999",
    "3", "08999999910 09999999991 89999089991 08910009999 00008999991 00009999910 00009999990 00000899999 89900008999 99910008999 99999099999 89999999991 08999999910 00089991000",
    "4", "01999702999 02999002999 02998002999 09997002999 19997002999 29990002999 29999999999 99999999999 29999999999 00000002999 00000002999 00000002999 00000002998 00000000997",
    "5", "099999999 999999999 999900000 999900000 999999000 999999990 999999999 999999999 000000999 000000999 999999999 999999999 999999990 009999000",
    "6", "0009999999 0099999990 0999999900 0999900000 9999000000 9999999900 9999999990 9999999999 9999009999 9990009999 9999009999 9999999990 0999999900 0009999000",
    "7", "99999999999 99999999999 03999999996 00000039990 00000399960 00000999900 00003999600 00039999000 00099990000 00099960000 00399900000 00399900000 00399600000 00399600000",
    "8", "00999999900 09999999990 09999099990 09990009990 09999999990 00999999900 09999999990 99990009999 99990009999 99990009999 99999099999 09999999990 00999999900 00009990000",
    "9", "0999999900 9999999990 9999009999 9990009999 9999009999 9999999999 0999999999 0099999999 0000009990 0000099990 0099999900 9999999900 9999990000 9999000000"
)

; The number after "Wave", -1 when it can't be read
ReadWave(shot := true) {
    static pics := 0
    if !IsObject(pics) {
        pics := []
        for d, pic in WAVE_DIGITS {
            t := StrSplit(pic, " "), tpl := { d: d, w: StrLen(t[1]), a: [], s: 0, v: 0 }
            for row in t
                loop parse row
                    tpl.a.Push(Number(A_LoopField) / 9)
            for a in tpl.a
                tpl.s += a, tpl.v += a * a
            tpl.v -= tpl.s * tpl.s / tpl.a.Length
            pics.Push(tpl)
        }
    }
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, z := WAVE_ZONE
    if shot
        ft.ScreenShot(z[1] + sx, z[2] + sy, z[3] + sx, z[4] + sy)
    white(x, y) {
        c := ft.GetColor(x + sx, y + sy, 0)
        return Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)
    }
    loop 8                                       ; the bar of the "e" of "Wave": the counter is there, in its place
        if (white(201 + A_Index, 68) < 190)
            return -1
    img := Map()
    loop 16 {
        y := WAVE_FIRST_Y - 2 + A_Index
        loop z[3] - WAVE_FIRST_X + 3
            x := WAVE_FIRST_X - 3 + A_Index, img[y * 1000 + x] := Max(0, Min(1, (white(x, y) - 60) / 180))
    }
    text := "", at := WAVE_FIRST_X
    loop 3 {
        best := 0, bestS := 0, bestX := 0
        for tpl in pics {
            for ox in (A_Index = 1 && text = "" ? [-1, 0, 1] : [-1, 0, 1, 2]) {
                x0 := at + ox
                if (x0 + tpl.w - 1 > z[3])
                    continue
                for oy in [0, -1, 1] {
                    sb := sbb := sab := 0, i := 0
                    loop 14 {
                        k := (WAVE_FIRST_Y + oy + A_Index - 1) * 1000 + x0 - 1
                        loop tpl.w
                            b := img[k + A_Index], i++, sb += b, sbb += b * b, sab += tpl.a[i] * b
                    }
                    vb := sbb - sb * sb / i, s := vb > 0 ? (sab - tpl.s * sb / i) / Sqrt(tpl.v * vb) : 0
                    if (s > bestS)
                        best := tpl, bestS := s, bestX := x0
                }
            }
        }
        if (bestS < WAVE_DIGIT_MIN)
            break
        text .= best.d, at := bestX + best.w + 2
    }
    return text = "" ? -1 : Integer(text)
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
    survivalBoostsOn := AppConfig.HasOwnProp("SurvivalBoosts") && AppConfig.SurvivalBoosts = "Near best wave"
        && survivalWave > 0 && games >= SURVIVAL_BOOST_GAMES && survivalWave >= best - SURVIVAL_BOOST_UNDER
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
