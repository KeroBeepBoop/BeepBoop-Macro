; ==============================================================================
; BeepBoop Macro v2 - How many players are in the match: the "0/4" of the Vote start box
; ==============================================================================
; User 25/12/2026: "for the vote start, look if it is 1, 2, 3... so you don't wait for
; nothing when you are alone". The number after the "/" = the players in the match. Read by
; its shape on 503 captures (12-25/12/2026: 1, 3 and 4; no capture with 2, its picture is
; the 2 of "2/4"). Not read (box gone, another picture size): 0, nothing changes then.
global VOTE_COUNT_ZONE  := [376, 66, 429, 87]   ; client
global VOTE_COUNT_WHITE := 150        ; each colour at least
global VOTE_DIGIT_APART := 14         ; pixels apart at most
; 15 rows from the top of the "/", its last column on the right edge
global VOTE_DIGITS := Map(1, "00000 00000 11111 11111 00111 00111 00111 00111 00111 00111 00111 00111 00111 00111 00111"
    , 2, "000000000 000000000 001111100 111111110 111001111 000000111 000000111 000000111 000001110 000011110 000111100 001111000 011110000 111111111 111111111"
    , 3, "0000000000 0000000000 1111111111 1111111111 0000011110 0000011100 0000111000 0001111100 0001111110 0000001111 0000000111 0000000111 1111001111 1111111110 0011111000"
    , 4, "100000000000 100000000000 100000111000 000001110000 000001110000 000011100000 000111000000 001110000000 001110011100 011100011100 111111111111 111111111111 000000011100 000000011100 000000011100")
global votePlayers      := 0          ; the last number read in this match, 0 = none yet
global votePlayersMost  := 0          ; the highest one of this match

VotePlayersReset() {
    global votePlayers := 0, votePlayersMost := 0
}

; Reads the number now (fresh capture) and keeps it. 0 = not read: the last one stays kept
VotePlayersLook() {
    global votePlayers, votePlayersMost
    if !(n := VotePlayersSeen())
        return 0
    if (n != votePlayers)
        AddToLog("Vote start: " (n = 1 ? "alone in the match" : n " players in the match"))
    votePlayers := n, votePlayersMost := Max(votePlayersMost, n)
    return n
}

VotePlayersSeen() {
    if !VoteBoxSeen()
        return 0
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, z := VOTE_COUNT_ZONE, ink := Map(), top := 0, right := 0
    ft.ScreenShot(z[1] + sx, z[2] + sy, z[3] + sx, z[4] + sy)
    loop z[4] - z[2] + 1 {
        y := z[2] + A_Index - 1
        loop z[3] - z[1] + 1 {
            x := z[1] + A_Index - 1, c := ft.GetColor(x + sx, y + sy, 0)
            if (Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) >= VOTE_COUNT_WHITE)
                ink[x * 1000 + y] := true, top := top || y, right := Max(right, x)
        }
    }
    if (ink.Count < 60)
        return 0
    best := 0, least := VOTE_DIGIT_APART + 1
    for n, shape in VOTE_DIGITS
        for dx in [0, -1, 1]
            for dy in [0, -1, 1] {
                apart := 0
                for row, line in StrSplit(shape, " ")
                    loop parse line
                        apart += ink.Has((right + dx - StrLen(line) + A_Index) * 1000 + top + dy + row - 1) != (A_LoopField = "1")
                if (apart < least)
                    least := apart, best := n
            }
    return best
}
