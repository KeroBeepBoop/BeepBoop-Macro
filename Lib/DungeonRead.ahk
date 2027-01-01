; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/DungeonRead.ahk - reads the screens of the dungeon (rework of 31/12/2026)
; ==============================================================================
; One picture of Roblox is kept in memory (DungeonPicture) and everything is read on it: which
; screen it is (its big buttons), the rooms of the floor, the panel of a room, the numbers of
; the bar at the top, the names. Nothing waits or clicks here (Lib/Dungeon.ahk does).
; The texts of this window are drawn with a font of 8 x 8 squares: each letter is known exactly,
; at any size, so no picture of a text is needed. All of it measured on the user's captures of
; 31/12/2026. Client coordinates.
; ==============================================================================

#Requires AutoHotkey v2.0

; Each letter, then its 8 rows of 8 squares: 2 hex digits a row, the square on the left first
global PIXEL_FONT := "A386CC6C6FEC6C600BFCC6C6FCC6C6FC00C3C66C0C0C0663C00DF8CCC6C6C6CCF800EFEC0C0FCC0C0FE00FFEC0C0FCC0C0C000G3E60C0CEC6663E00HC6C6C6FEC6C6C600"
    . "I7E18181818187E00J0606060606C67C00KC6CCD8F0F8DCCE00L6060606060607E00MC6EEFEFED6C6C600NC6E6F6FEDECEC600O7CC6C6C6C6C67C00PFCC6C6C6FCC0C000"
    . "Q7CC6C6C6DECC7A00RFCC6C6CEF8DCCE00S78CCC07C06C67C00T7E18181818181800UC6C6C6C6C6C67C00VC6C6C6EE7C381000WC6C6D6FEFEEEC600XC6EE7C387CEEC600"
    . "Y6666663C18181800ZFE0E1C3870E0FE00a00007C067EC67E00bC0C0FCC6C6C67C00c00007EC0C0C07E00d06067EC6C6C67E00e00007CC6FEC07C00f0E187E1818181800"
    . "g00007EC6C67E067ChC0C0FCC6C6C6C600i1800381818187E00j0C001C0C0C0C0C78kC0C0CEFCF8DCCE00l3818181818187E00m0000FCB6B6B6B600n0000FCC6C6C6C600"
    . "o00007CC6C6C67C00p0000FCC6C6FCC0C0q00007EC6C67E0606r00006E7060606000s00007CC07C06FC00t18187E1818181800u0000C6C6C6C67E00v00006666663C1800"
    . "w0000B6B6B6B67E00x0000C6FE38FEC600y0000C6C6C67E067Cz0000FE1C3870FE000384CC6C6C664380011838181818187E0027CC60E3C78E0FE0037E0C183C06C67C00"
    . "41C3C6CCCFE0C0C005FCC0FC0606C67C0063C60C0FCC6C67C007FEC60C1830303000878C4E4789E867C0097CC6C67E060C7800.0000000000303000:0030300030300000"
    . "(0C18303030180C00)6030181818306000/0204081020408000!3838383030003000?7CFEC60C38003800'3030300000000000-0000007E00000000+0018187E18180000"
    . "%62A4C810264A8C00,0000000000303060[3C30303030303C00]7818181818187800*006C38FE386C0000"

; A letter: its squares (0-63, row after row), the first and last columns and rows it uses
PixelLetter(c) {
    static all := 0
    if !all {
        all := Map()
        loop StrLen(PIXEL_FONT) // 17 {
            at := A_Index * 17 - 16, on := [], left := 7, right := 0, top := 7, bottom := 0
            loop 8 {
                y := A_Index - 1, row := Integer("0x" SubStr(PIXEL_FONT, at + 2 * A_Index - 1, 2))
                loop 8 {
                    if !(row >> (8 - A_Index) & 1)
                        continue
                    x := A_Index - 1, on.Push(y * 8 + x)
                    left := Min(left, x), right := Max(right, x), top := Min(top, y), bottom := Max(bottom, y)
                }
            }
            all[SubStr(PIXEL_FONT, at, 1)] := { on: on, left: left, right: right, top: top, bottom: bottom }
        }
    }
    return all[c]
}

; A whole text: its squares (64 for each letter, from 1), and the part of them that is drawn
PixelText(text) {
    static known := Map()
    if known.Has(text)
        return known[text]
    on := [], top := 7, bottom := 0
    loop parse text {
        if (A_LoopField = " ")
            continue
        letter := PixelLetter(A_LoopField), box := A_Index * 64 - 63
        for square in letter.on
            on.Push(box + square)
        top := Min(top, letter.top), bottom := Max(bottom, letter.bottom)
    }
    n := StrLen(text), left := PixelLetter(SubStr(text, 1, 1)).left
    known[text] := { on: on, n: n, left: left, top: top, high: bottom - top + 1
        , wide: 8 * (n - 1) + PixelLetter(SubStr(text, -1)).right - left + 1 }
    return known[text]
}

; ---------- Names ----------
global DUNGEON_ROOM_NAMES := ["Battle Room", "Treasure Room", "Key Room", "Crossroads", "Floor Boss", "Shop", "Vault", "Cursed Room",
    "Shrine", "Secret Room", "Forge", "Lotus Garden", "Star Room", "Rare Chest Room", "Final Boss", "Unknown Room", "Empty Room", "Start", "Coin Room", "Normal Chest Room"]
global WHICH_CLOSE    := 0.2        ; a name this much under the best one at the first look is not looked at closer (checked on 352 captures)
global ROOM_NAME_MIN  := 0.72       ; the same text: 1; the right names 0.81 to 0.95, another one 0.70 at most
global PIXEL_LETTERS  := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'"
; The icons of the bag as 7 x 7 squares, from 0 (dark) to f: a curse by what was written beside the same icon in the matches of 31/12/2026 and
; 01/01/2027. Regen, Adaptation, Exhaustion: not seen there yet, read under the mouse.
; The same icon: 0.95 at least, another one: 0.91 at most
global BAG_SAME   := 0.93
global BAG_CURSES := [
    ["Blindness", "234543235a79844b6a4d55afdac648cefa636ace852467653"],
    ["Eruption", "24554215bbbb527c58d749c00ca48f02e846fadf634677632"],
    ["Resolve", "2467753369b78548cf5765aa9cc6465ac95376a8642355542"],
    ["Rift", "47997427fcbe73a9cb9c5bab94e59aadca46c98b633566532"],
    ["Wind", "36be9744899da66eeda995cccfeb49cafa724697531233322"],
    ["Banishment", "58b88527ecce749f69e948b77b946c33c6336776322233321"],
    ["Pallidification", "235654238edbd55bb89e76b7d79c6f6a6cd4dd9bf7259cc63"],
    ["Undeath", "345543259769537e11e748f95f848eebe8467aa7734777742"],
    ["Mage", "2345543389a9744a3aca65cecfb748cfdc7469bca52467663"],
    ["Flying", "356765358beca36bf79c57f54dc56c3af844adc8532345432"],
    ["Isolation", "46886426acea639ccfca5a79d6c59ccdcb458ac8533455432"],
    ["Pallidification", "35665336dfbd639db9ed4d99dcd5fa68ca58fdafa447cc742"],
    ["Eruption", "23454314bbbb726c979a47c008c57e127b55ffddb43567642"],
    ["Banishment", "48b9b636d8dc947f497c57b073c55c236b335787421233321"],
    ["Vitality", "1334321397785255ab84356011945a1058347a5a522455431"],
    ["Poverty", "1234432259688338b88c548b35c64b1008538723b42356643"]]
global BAG_ITEMS  := [                      ; the treasures, from the runs of 01/01/2027
    ["Dragonslayer", "35779a94799577698578568569965558a7545677533344432"],
    ["Devil Chainsaw", "1112364112587313586523488421588421156421112321111"],
    ["Power Scouter", "1334311131331114337627623853dda7342cc965213743211"],
    ["Ignition Gloves", "4578931b9ada51dedcc61adce961addab214cc72111342111"],
    ["Operating Room", "27bba517b559b6c9327aaba768b97ba9ba5159b9311132211"],
    ["Freezing Rapier", "11115561113a6212268211475211147611134341115633111"],
    ["Engine Boots", "3976654399664329765311365111138411167653113332111"],
    ["Great Tomb Ring", "148b71139adc61788cbb27539ac33415a812379a211257211"],
    ["Ice Lily", "11163118a7b4212dfced34ada5111cb9c2119239211211111"],
    ["Mist Katana", "1547ca386969926ca999355686835a7685168689513433311"],
    ["Freezing Rapier", "1111556111392213499221685212146611244531123312112"],
    ["Omamori", "1114311125631116ac83116aa831168983115998311233311"],
    ["Gas Canister", "1114ee51157fe818d9ac63cbb5276ed93125cb61113572111"],
    ["Burning Horn", "136311113a321143983435a4b8922758cc31115b721111111"]]
global BAG_RING   := ["Great Tomb Ring", "15ad8116abfeb1997cdf38518be34446c71138b7111123111"]
; How much two icons look alike, 1 = the same. The second one can be written in digits
LooksAlike(a, b) {
    static read := Map()
    if !IsObject(b) {
        if !read.Has(b) {
            read[b] := []
            loop parse b
                read[b].Push(Integer("0x" A_LoopField))
        }
        b := read[b]
    }
    n := a.Length, sa := sb := saa := sbb := sab := 0
    loop n
        u := a[A_Index], v := b[A_Index], sa += u, sb += v, saa += u * u, sbb += v * v, sab += u * v
    da := saa - sa * sa / n, db := sbb - sb * sb / n
    return da > 0 && db > 0 ? (sab - sa * sb / n) / Sqrt(da * db) : 0
}
global DUNGEON_TEXT_MIN := 0.60     ; smaller letters (maps, treasures, curses): 0.66 to 0.91, another one 0.60 at most

; Family of a colour of the game's big buttons, "" = none of them
ButtonColour(c) {
    r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF, m := Max(r, g, b)
    if (m < 90)
        return ""
    if (g = m && r <= 0.5 * g && b <= 0.35 * g)
        return "green"
    if (r = m && g >= 0.78 * r && b <= 0.35 * r)
        return "yellow"
    if (r = m && g >= 0.25 * r && g < 0.72 * r && b <= 0.3 * r)
        return "orange"
    if (r = m && g <= 0.2 * r && b <= 0.2 * r)
        return "red"
    if (g >= 0.92 * b && b >= 0.9 * g && r <= 0.25 * b)
        return "cyan"
    if (b = m && g >= 0.7 * b && g < 0.92 * b && r <= 0.25 * b)
        return "blue"
    return b = m && r >= 0.5 * b && r <= 0.85 * b && g <= 0.62 * b ? "purple" : ""
}

; What a point of the icons of a unit is: an element, "physical" or "magic", "" = something else
IconColour(c) {
    r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF, m := Max(r, g, b), d := m - Min(r, g, b)
    if (m < 45 || d < 0.25 * m)
        return ""
    hue := m = r ? 60 * (g - b) / d : m = g ? 120 + 60 * (b - r) / d : 240 + 60 * (r - g) / d
    hue += hue < -30 ? 360 : 0
    for look in ICON_COLOURS
        if (hue >= look[2] && hue <= look[3] && d >= look[4] * m && d <= look[5] * m)
            return look[1]
    return ""
}
; Element of a colour (icons of the bans, on the map and in a match), "" = grey or dark
ElementColour(c) {
    r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF, m := Max(r, g, b), d := m - Min(r, g, b)
    if (m < 77 || d < 0.22 * m)
        return ""
    hue := m = r ? 60 * (g - b) / d : m = g ? 120 + 60 * (b - r) / d : 240 + 60 * (r - g) / d
    hue += hue < 0 ? 360 : 0
    return hue < 28 || hue >= 345 ? "fire" : hue < 75 ? "light" : hue < 165 ? "wind"
        : hue < 232 ? (d >= 0.62 * m ? "water" : "storm") : hue < 285 ? "dark" : "rose"
}

; The red line across a banned element
BanRed(c) {
    r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
    return r >= 190 && g >= 40 && g <= 105 && b >= 50 && b <= 115 && b >= g - 12
}
; "x2.8" of a boost in the list of a match ("Level info"), exactly that colour
global BOOST_COLOURS := Map("fire", 0xFC4611, "water", 0x1090FF, "storm", 0x69E2FF, "wind", 0x7AFF81, "rose", 0xFF78DC, "light", 0xFFF764, "dark", 0x7B36B9)

; The icons of a unit: hue from, to, saturation from, to (both stay the same when the card is darkened). Measured on the cards of 14
; units and on 188 bars: the comet has no other colour than blue, the elements are paler
global ICON_COLOURS := [["fire", 10, 28, 0.80, 1.01], ["water", 201, 214, 0.78, 0.98], ["storm", 186, 203, 0.28, 0.74], ["wind", 95, 130, 0.28, 0.62],
    ["light", 48, 62, 0.30, 0.68], ["dark", 252, 284, 0.42, 0.78], ["rose", 304, 329, 0.33, 0.64], ["physical", -9, 9, 0.40, 0.70], ["magic", 186, 203, 0.90, 1.01]]

; ---------- The rooms of the map: colours of their frame and of their inside ----------
global DUNGEON_CELLS := Map(
    "lit",       [0x3F4861, 0x131621],      ; it can be entered (or a corridor, no icon)
    "dim",       [0x1B202E, 0x0A0C15],      ; locked, out of reach or cleared
    "hidden",    [0x131521, 0x05060B],      ; "?", or nothing yet
    "boss",      [0x901527, 0x200419],
    "curse",     [0x4A4288, 0x141520], "cursedim",  [0x1D1C3B, 0x0B0B15],
    "gold",      [0xDCAA28, 0x4E230D], "golddim",   [0x4F3D18, 0x1F110F],
    "shop",      [0xA76D44, 0x3E231C], "shopdim",   [0x412C22, 0x1B1214],
    "shrine",    [0xAFABA6, 0x434040], "shrinedim", [0x444449, 0x1C1C22],
    "vault",     [0x3E404D, 0x1D100F],
    "lotus",     [0x4AB2D0, 0x192E5C], "lotusdim",  [0x1C3B50, 0x0C152C],
    "secret",    [0x3C3D50, 0x0A0B12])
global CELL_MAX_OFF  := 30                   ; farther from all of these colours: a kind of room not known yet ("new")
global FRAME_WHITE   := 225                  ; each of the 3 colours of a frame at least: the room selected (255; the frame of a Shrine: 192)
global MAP_ZONE      := [156, 183, 483, 410] ; client: left, top (in it), right, bottom (out of it)
global MAP_RATIO     := 0.71875              ; height of a room / its width
global MAP_CENTER    := [330, 277.5]         ; after "Center", and "-" to the end: the room in the middle of the floor is there
global MAP_PICKED    := [329.75, 286.25]     ; a room clicked comes there (its middle)
global MAP_LEAST     := 7                    ; rooms and corridors shown at least: 8 to 27 seen
global MAP_STEPS     := [36, 30.2, 25]         ; width of its rooms on the captures (25: never seen)
global MAP_SMALLEST  := 30.2                 ; "-" does not make them smaller

; The colour the farthest from another one, channel by channel
ColourGap(a, b) => Max(Abs((a >> 16 & 0xFF) - (b >> 16 & 0xFF)), Abs((a >> 8 & 0xFF) - (b >> 8 & 0xFF)), Abs((a & 0xFF) - (b & 0xFF)))

; How far these colours are from another one: 40 % of them are at least that near (the others: an icon, a neighbour)
ColoursGap(colours, c) {
    gaps := []
    for one in colours {
        gap := ColourGap(one, c), at := gaps.Length + 1
        while (at > 1 && gaps[at - 1] > gap)
            at--
        gaps.InsertAt(at, gap)
    }
    return gaps.Length ? gaps[Integer(0.4 * (gaps.Length - 1)) + 1] : 0
}

InkOfTitle(c) => (Max(c >> 16 & 255, c >> 8 & 255, c & 255) - 130) * 2.5
InkOfBox(c) => (Max(c >> 16 & 255, c >> 8 & 255, c & 255) - 70) * 1.8

; The treasure whose name starts a text read letter by letter ("Great Tonb Ring LEGENDAQV..."), "" = none of TREASURE_ORDER
TreasureSaid(said) {
    Alike(text) => StrReplace(StrReplace(StrReplace(NameKey(text), "l", "i"), "y", "u"), "v", "u")       ; ("Ice Li Iu")
    said := Alike(said), best := "", least := 99
    for name in TREASURE_ORDER {
        key := Alike(name), off := 99
        loop 3                                                 ; (a letter more or less)
            off := Min(off, LettersWrong(SubStr(said, 1, StrLen(key) + A_Index - 2), key))
        if (off <= StrLen(key) // 5 && off < least)
            least := off, best := name
    }
    return best
}

class DungeonPicture {
    __New() {
        this.px := Buffer(800 * 600 * 4, 0), this.light := Buffer(800 * 600, 0)
        this.ok := OnePicture(ObjBindMethod(this, "Keep"))
    }
    Keep() {
        bits := FindText().GetBitsFromScreen(, , , , 0, &zx, &zy, &zw, &zh)
        x := SCREEN_TO_CLIENT_X - zx, y := SCREEN_TO_CLIENT_Y - zy
        if (!bits.Scan0 || x < 0 || y < 0 || x + 800 > zw || y + 600 > zh)
            return false
        loop 600
            DllCall("RtlMoveMemory", "Ptr", this.px.Ptr + (A_Index - 1) * 3200, "Ptr", bits.Scan0 + (y + A_Index - 1) * bits.Stride + x * 4, "Ptr", 3200)
        return true
    }
    Colour(x, y) => NumGet(this.px, (y * 800 + x) * 4, "UInt") & 0xFFFFFF

    ; ---------- Which screen ----------
    ; The colour that covers this row of a button (above its letters), "" = no button there
    Button(x1, x2, y, share := 0.7) {
        n := Map(), all := 0, x := x1 + 5
        while (x < x2 - 4)
            k := ButtonColour(this.Colour(x, y)), n[k] := n.Get(k, 0) + 1, all++, x += 2
        for k, count in n
            if (k != "" && count >= share * all)
                return k
        return ""
    }

    ; "map", "cleared" (floor), "won" (the last boss is beaten, "End Dungeon" is green), "shop", "shrine",
    ; "treasure", "chests", "enter" / "resume" / "menu" (the menu, in the lobby), "over" (the menu, in a match),
    ; "battle?" / "secret?" / "sure?" / "ok" (a window over it), "" = something else
    Screen() {
        if (pair := this.Pair())
            return pair.right = "blue" ? "battle?" : pair.y > 410 ? "secret?" : "sure?"
        b := ObjBindMethod(this, "Button")
        if (b(329, 472, 371) = "green" && b(292, 395, 428) = "cyan")
            return "ok"
        if (b(292, 395, 428) = "cyan" && b(404, 507, 428) = "purple")
            return "over"
        if (b(293, 392, 436) = "yellow" && b(406, 506, 436) = "red")
            return "shrine"
        if (b(228, 331, 428) = "cyan" && b(468, 571, 428) = "purple")
            return (k := b(340, 459, 428)) = "green" ? "enter" : k = "yellow" ? "resume" : "menu"
        if (b(292, 394, 428) = "red" && b(404, 507, 428) = "yellow")
            return "map"
        if (b(232, 336, 428) = "red" && b(463, 567, 428) = "yellow")
            return "cleared"
        if (b(348, 451, 428) = "green" && b(463, 567, 428) = "yellow")
            return "won"
        if (b(292, 394, 428) = "green" && b(404, 507, 428) = "cyan")
            return "shop"
        if (this.RunsWindow())
            return "runs"
        if (this.ChestButton(246) || this.ChestButton(305))
            return "chests"
        return b(349, 450, 436) = "red" && this.Picks().Length ? "treasure" : ""
    }

    ; "Choose a Run" (the old one or the new one for the Depths, once the last boss is beaten): "Keep Old", "Use New"
    RunsWindow() => this.Button(216, 337, 428) = "cyan" && this.Button(462, 584, 428) = "green"

    ; The two buttons of a question, a green one and a red or blue one on its right: { y: their middle, right: its colour },
    ; 0 = none. The window is as high as its text: "Start Battle?" is higher when elements are banned in the room
    Pair() {
        y := 320
        while (y <= 420) {
            if (ButtonColour(this.Colour(262, y)) = "green" && this.Button(251, 391, y) = "green"
                && ((k := this.Button(409, 547, y)) = "red" || k = "blue"))
                return { y: y + 17, right: k }
            y += 2
        }
        return 0
    }

    ; What "sure?" asks, by the width of its yellow title: "shop" (Leave Shop?), "boss" (Enter Boss Room?), "shrine"
    ; (Reject the Shrine?), "end" (End Dungeon?), "depths" (End Depths?), "enter shop"
    ; (Enter Shop? You have 0 coins!), "" = another one. "Leave Shop" and
    ; "End Dungeon" are at the same place: never confirm a question that was not asked for
    ; The same a little smaller (94 % at least): the window grows when it opens, "Enter Boss Room?" was read at 97 % (01/01/2027 14:30)
    ; The closest one: "Enter Shop?" looks like "End Depths?" at 97 % (01/01/2027 15:20)
    Question() {
        left := top := 999, right := 0, bottom := 0, n := 0
        loop 40 {
            y := 234 + A_Index
            loop 280 {
                x := 239 + A_Index, c := this.Colour(x, y), g := c >> 8 & 0xFF
                if ((c >> 16 & 0xFF) >= 225 && g >= 170 && g <= 235 && (c & 0xFF) <= 90)
                    left := Min(left, x), right := Max(right, x), top := Min(top, y), bottom := y, n++
            }
        }
        found := "", least := 9
        for name, t in Map("shop", [317, 483, 245, 270, 1385], "boss", [280, 518, 246, 266, 2075], "shrine", [279, 519, 245, 270, 2107]
            , "end", [304, 494, 245, 270, 1725], "depths", [317, 482, 245, 270, 1538], "enter shop", [319, 479, 245, 270, 1433]) {
            s := (right - left) / (t[2] - t[1])
            if (s >= 0.94 && s <= 1.02 && Abs(left + right - t[1] - t[2]) <= 4 && Abs(bottom - t[4]) <= 2
                && Abs(bottom - top - s * (t[4] - t[3])) <= 1.6 && Abs(n - s * s * t[5]) <= 0.04 * t[5]
                && (off := 3 * Abs(s - 1) + Abs(n / (s * s * t[5]) - 1)) < least)
                found := name, least := off
        }
        return found = "end" && this.RunsWindow() ? "keep" : found          ; ("Keep Old Run?" is as wide as "End Dungeon?")
    }

    ; "Open x1" of a chest, on this row: 2 it can be clicked (purple), 1 none left (dark purple), 0 no such button
    ChestButton(y) {
        bright := dark := 0
        for x in [540, 548, 556, 564, 572, 580] {
            c := this.Colour(x, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
            if (g <= 0.3 * b && r >= 0.55 * b && r <= 0.85 * b)
                bright += b >= 200, dark += b >= 55 && b <= 110
        }
        return bright >= 5 ? 2 : dark >= 5 ? 1 : 0
    }

    ; y of the "Pick" buttons (a treasure to choose), from the top: green in a Vault, light blue in a Star Room
    Picks() => (out := this.Bands("green", 494, 552, 236, 400, 14)).Length ? out : this.Bands("cyan", 494, 552, 236, 400, 14)
    ; y of the middle of each button of that colour in a column
    Bands(kind, x1, x2, y1, y2, least) {
        out := [], from := 0, last := 0
        loop y2 - y1 + 1 {
            y := y1 + A_Index - 1, hits := 0
            for x in [x1, x1 + 4, x2 - 4, x2]
                hits += ButtonColour(this.Colour(x, y)) = kind
            if (hits >= 3 && y < y2) {
                from := from || y, last := y
            } else if from {
                if (last - from + 1 >= least)
                    out.Push((from + last) // 2)
                from := 0
            }
        }
        return out
    }

    ; ---------- Texts ----------
    ; Light of the pixels of a zone (the brightest of red, green, blue), and a bit around it
    Lighten(x1, y1, x2, y2) {
        x1 := Max(x1 - 10, 0), y1 := Max(y1 - 6, 0), wide := Min(x2 + 10, 799) - x1 + 1
        loop Min(y2 + 6, 599) - y1 + 1 {
            at := (y1 + A_Index - 1) * 800 + x1 - 1, from := this.px.Ptr + at * 4, to := this.light.Ptr + at
            loop wide {
                c := NumGet(from + A_Index * 4, "UInt")
                NumPut("UChar", Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF), to + A_Index)
            }
        }
    }

    ; x of the pixels of letters on this row: light, between two black edges close to each other
    LetterPixels(y, x1, x2) {
        out := [], row := this.light.Ptr + y * 800, a := x1
        while (a < x2) {
            if (NumGet(row + a, "UChar") < 110) {
                a++
                continue
            }
            b := a
            while (b + 1 < x2 && NumGet(row + b + 1, "UChar") > 48)
                b++
            if (a > x1 && b + 1 < x2 && b - a <= 11) {
                k := a
                while (k > x1 && NumGet(row + k - 1, "UChar") > 48)
                    k--
                if (k > x1 && a - k <= 3)
                    loop b - a + 1
                        if (NumGet(row + a + A_Index - 1, "UChar") >= 110)
                            out.Push(a + A_Index - 1)
            }
            a := b + 1
        }
        return out
    }

    ; The lines of text of a zone, from the top: { left, right, top, bottom } of what is drawn
    Lines(x1, y1, x2, y2, least := 5) {
        this.Lighten(x1, y1, x2, y2)
        lines := [], cols := 0
        loop y2 - y1 + 1 {
            y := y1 + A_Index - 1, xs := y >= y2 ? [] : this.LetterPixels(y, x1, x2)
            if (xs.Length >= 3) {
                if !cols
                    cols := Map(), top := y
                bottom := y
                for x in xs
                    cols[x] := cols.Get(x, 0) + 1
            } else if cols {
                if (bottom - top + 1 >= least)
                    lines.Push(this.TextBox(cols, top, bottom))
                cols := 0
            }
        }
        return lines
    }
    ; Its ends without a few lone pixels, away from the rest (the background)
    TextBox(cols, top, bottom) {
        groups := []
        for x, n in cols {
            if (groups.Length && x - groups[groups.Length].right <= 9)
                groups[groups.Length].right := x, groups[groups.Length].n += n
            else
                groups.Push({ left: x, right: x, n: n })
        }
        while (groups.Length > 1 && groups[1].n < 7)
            groups.RemoveAt(1)
        while (groups.Length > 1 && groups[groups.Length].n < 7)
            groups.Pop()
        return { left: groups[1].left, right: groups[groups.Length].right, top: top, bottom: bottom }
    }

    ; The numbers of a row: a box for each group of letters
    Numbers(x1, y1, x2, y2) {
        this.Lighten(x1, y1, x2, y2)
        cols := Map(), out := []
        loop y2 - y1 {
            y := y1 + A_Index - 1
            for x in this.LetterPixels(y, x1, x2) {
                if !cols.Has(x)
                    cols[x] := { top: y, bottom: y, n: 0 }
                cols[x].bottom := y, cols[x].n++
            }
        }
        for x, col in cols {
            if (out.Length && x - (g := out[out.Length]).right <= 4)
                g.right := x, g.top := Min(g.top, col.top), g.bottom := Max(g.bottom, col.bottom), g.n += col.n
            else
                out.Push({ left: x, right: x, top: col.top, bottom: col.bottom, n: col.n })
        }
        i := out.Length
        while i {
            if (out[i].n < 6 || out[i].bottom - out[i].top < 4)
                out.RemoveAt(i)
            i--
        }
        return out
    }

    ; Light of each square of n letters, the first one at x0, y0, squares s wide and sy high
    Squares(x0, y0, s, sy, n) {
        v := [], v.Length := 64 * n, sum := 0, sum2 := 0, light := this.light.Ptr, xs := []
        loop 8 * n
            xs.Push(Integer(x0 + (A_Index - 0.75) * s), Integer(x0 + (A_Index - 0.25) * s))
        loop 8 {
            row := (A_Index - 1) * 8 + 1
            a := light + Integer(y0 + (A_Index - 0.75) * sy) * 800, b := light + Integer(y0 + (A_Index - 0.25) * sy) * 800
            loop 8 * n {
                i := A_Index - 1, u := xs[2 * i + 1], w := xs[2 * i + 2]
                q := (NumGet(a + u, "UChar") + NumGet(a + w, "UChar") + NumGet(b + u, "UChar") + NumGet(b + w, "UChar")) / 4
                v[(i >> 3) * 64 + row + (i & 7)] := q, sum += q, sum2 += q * q
            }
        }
        mean := sum / (64 * n)
        return { v: v, mean: mean, spread: Sqrt(Max(1, sum2 - 64 * n * mean * mean)) }
    }

    ; Which of these texts is written in that box? { name, score (1 = the same), next: score of the second one }. scale: the size of the
    ; letters when it is known, a text of another length is not even compared
    Which(box, names, scale := 0) {
        best := { name: "", score: 0, next: 0 }, looks := Map()
        wide := box.right - box.left + 1, high := box.bottom - box.top + 1
        if (names.Length > 3) {                      ; a first look without the fractions of a pixel: most of them are far from it
            firsts := Map(), top := 0
            for name in names
                top := Max(top, firsts[name] := this.Alike(box, name, scale, looks, [3]))
        }
        for name in names {
            if (names.Length > 3 && firsts[name] < top - WHICH_CLOSE)
                mine := firsts[name]
            else
                mine := this.Alike(box, name, scale, looks, [1, 2, 3, 4, 5])
            if (mine > best.score)
                best := { name: name, score: mine, next: best.score }
            else
                best.next := Max(best.next, mine)
        }
        return best
    }
    ; How much this text looks like what is in the box, 0 to 1. shifts: 1 to 5, a fraction of a pixel higher or lower (3 = none)
    Alike(box, name, scale, looks, shifts) {
        wide := box.right - box.left + 1, high := box.bottom - box.top + 1
        t := PixelText(name), s := wide / t.wide, mine := 0, x0 := box.left - t.left * s
        if (scale && Abs(t.wide * scale - wide) > 3)
            return 0
        for sy in [(high - 0.5) / t.high, s] {
            if (sy < 0.78 * s || sy > 1.32 * s || (A_Index = 2 && Abs(s - (high - 0.5) / t.high) < 0.04 * s))
                continue
            for shift in shifts {
                y0 := (box.top + box.bottom + 1) / 2 - (t.high / 2 + t.top) * sy + (shift - 3) * 0.3
                key := t.n "|" Round(s, 3) "|" Round(sy, 3) "|" Round(x0, 2) "|" Round(y0, 2)
                if !looks.Has(key)
                    looks[key] := this.Squares(x0, y0, s, sy, t.n)
                look := looks[key], sum := 0, g := t.on.Length
                for square in t.on
                    sum += look.v[square]
                mine := Max(mine, (sum - look.mean * g) / (look.spread * Sqrt(g - g * g / (64 * t.n))))
            }
        }
        return mine
    }
    ; The first line of a zone that is one of these texts, "" = none. at: its box
    Find(x1, y1, x2, y2, names, least, &at := 0) {
        for box in this.Lines(x1, y1, x2, y2) {
            if ((found := this.Which(box, names)).score >= least) {
                at := box
                return found.name
            }
        }
        return ""
    }

    ; The text of a box, letter by letter among these ones (numbers, or a name that is not known)
    Read(box, letters := "0123456789", &score := 0) {
        wide := box.right - box.left + 1, high := box.bottom - box.top + 1, best := "", score := 0, most := 0
        loop high {
            y := box.top + A_Index - 1
            loop wide
                most := Max(most, NumGet(this.light, y * 800 + box.left + A_Index - 1, "UChar"))
        }
        for rows in [7, 8] {
            tried := Map()
            for first in [0, 1, 2] {                 ; first column used by the first letter
                for last in [6, 5, 4] {              ; last one of the last letter
                    about := Round((wide * rows / high + first + 7 - last) / 8)
                    for n in [about - 1, about, about + 1] {
                        if (n < 1 || Abs((s := wide / (8 * n - (7 - last) - first)) * rows - high) > 1.2)
                            continue
                        x0 := box.left - first * s, key := n "|" Round(s, 2) "|" Round(x0, 1)
                        if tried.Has(key)
                            continue
                        tried[key] := true
                        for shift in [-0.4, 0, 0.4] {
                            look := this.Squares(x0, (box.top + box.bottom + 1) / 2 - rows * s / 2 + shift, s, s, n)
                            text := this.Spell(look.v, n, letters, most, &mark)
                            if (mark > score)
                                score := mark, best := Trim(text)
                        }
                    }
                }
            }
        }
        return best
    }
    Spell(v, n, letters, most, &mark) {
        text := "", total := 0, read := 0
        loop n {
            from := A_Index * 64 - 63, sum := 0, sum2 := 0, top := 0
            loop 64
                q := v[from + A_Index - 1], sum += q, sum2 += q * q, top := Max(top, q)
            if (top < 0.45 * most) {
                text .= " "
                continue
            }
            mean := sum / 64, spread := Sqrt(Max(1, sum2 - 64 * mean * mean)), best := -1, c := "?"
            loop parse letters {
                on := PixelLetter(A_LoopField).on, g := on.Length, part := 0
                for square in on
                    part += v[from + square]
                if ((q := (part - mean * g) / (spread * Sqrt(g - g * g / 64))) > best)
                    best := q, c := A_LoopField
            }
            text .= c, total += best, read++
        }
        mark := read ? total / read : 0
        return text
    }

    ; ---------- The bar at the top ----------
    ; { floor, chests, rare, luck, curses, keys, coins }, -1 (luck: "") = not read. The numbers move to the
    ; left when the coins get longer: only their order and the "x" of the keys and of the luck are sure
    Status() {
        out := { floor: 0, chests: -1, rare: -1, luck: "", curses: -1, keys: -1, coins: -1 }
        if ((name := this.Find(174, 156, 256, 174, ["FLOOR 1/3", "FLOOR 2/3", "FLOOR 3/3"], ROOM_NAME_MIN)) != "")
            out.floor := Integer(SubStr(name, 7, 1))
        groups := this.Numbers(300, 157, 650, 173), read := []
        for box in groups {
            text := this.Read(box, "x.0123456789", &score)
            if (score < 0.8 && read.Length && (last := read[read.Length]).luck = "?" && box.left - last.box.right <= 12) {
                last.box.right := box.right                              ; (never merged twice)
                continue
            }
            read.Push({ box: box, text: text, score: score, luck: "" })
        }
        for i, one in read {
            mid := (one.box.left + one.box.right) // 2
            if (RegExMatch(one.text, "^x(\d+)$", &m) && one.score >= 0.8 && mid > 540)
                out.keys := Integer(m[1])
            else if (RegExMatch(one.text, "^x\d+\.\d$") && one.score >= 0.75)
                out.luck := SubStr(one.text, 2)
            else if (RegExMatch(one.text, "^\d+$") && one.score >= 0.75) {
                if (one.box.right >= 632)
                    out.coins := Integer(one.text)
                else if (mid >= 470 && mid <= 520)
                    out.curses := Integer(one.text)
                else if (mid >= 350 && mid <= 390)
                    out.rare := Integer(one.text)
                else if (mid <= 330)
                    out.chests := Integer(one.text)
            }
        }
        return out
    }

    ; ---------- The panel of the room chosen ----------
    ; The button of the panel: { kind: "battle" (orange), "green", "dark", y } or 0
    PanelButton() {
        best := 0, cur := 0
        loop 102 {
            y := 299 + A_Index, n := Map("battle", 0, "green", 0, "dark", 0), x := 516
            while (x < 609) {
                c := this.Colour(x, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF, x += 2
                if (r >= 150 && r >= g && g >= 0.2 * r && g < 0.72 * r && b <= 0.2 * r)
                    n["battle"]++
                else if (g >= 60 && g >= r && b <= 0.35 * g && r <= 0.45 * g)
                    n[g >= 140 ? "green" : "dark"]++
            }
            for kind, count in n {
                if (count < 26)                              ; of 47 points
                    continue
                if (cur && cur.kind = kind && y - cur.bottom <= 12)
                    cur.bottom := y
                else
                    cur := { kind: kind, top: y, bottom: y }
                if (!best || cur.bottom - cur.top > best.bottom - best.top)
                    best := cur
            }
        }
        return best && best.bottom - best.top >= 16 ? { kind: best.kind, y: (best.top + best.bottom) // 2 } : 0
    }

    ; The look of the panel: the same twice = it does not change any more
    PanelMark() {
        mark := 0, y := 190
        while (y < 400) {
            x := 490
            while (x < 636)
                mark := (mark * 31 + this.Colour(x, y)) & 0xFFFFFFFFFFFF, x += 5
            y += 4
        }
        return mark
    }

    ; { name, map, button, y, level (0 = none), keys (needed, 0 = none), boosts: [elements], bans: [elements], locks: it is on one of the
    ; two paths of a crossroads, winning it closes the other one; shut: on the path closed, whose padlock is counted in its keys }
    Panel() {
        out := { name: "", map: "", button: "", y: 0, level: 0, keys: 0, boosts: [], bans: [], locks: false, shut: false }
        if (button := this.PanelButton())
            out.button := button.kind, out.y := button.y
        out.name := this.Find(488, 186, 638, 306, DUNGEON_ROOM_NAMES, ROOM_NAME_MIN, &at)
        if (out.name != "")
            out.map := this.Find(488, at.top + 12, 638, at.top + 42, DungeonMapNames(), DUNGEON_TEXT_MIN)
        top := 0, banned := 0, bottom := 0
        for box in this.Lines(488, 284, 574, 376) {
            found := this.Which(box, ["DIFFICULTY:", "BANNED:"])
            if (found.score < DUNGEON_TEXT_MIN)
                continue
            if (found.name = "BANNED:")
                banned := box.top
            else
                out.level := RegExMatch(this.Beside(box), "(\d+\.\d)$", &m) ? m[1] : 0, top := banned || this.BannedRow(box), bottom := box.bottom
        }
        for box in this.Lines(488, bottom ? bottom + 3 : 300, 595, bottom ? bottom + 26 : 346, 4)        ; "REQUIRED KEYS:", longer, small under "BANNED:"
            if (this.Which(box, ["REQUIRED KEYS:"]).score >= DUNGEON_TEXT_MIN)
                out.keys := RegExMatch(this.Beside(box), "/(\d)$", &m) ? Integer(m[1]) : 1, bottom := Max(bottom, box.bottom)
        if top
            out.boosts := this.Elements(500, top - 38, 626, top - 6), out.bans := this.Bans(556, top - 7, 630, top + 5, 11)
        if (bottom && out.button != "" && this.Amber(500, bottom + 5, 626, out.y - 14) >= 60) {        ; a sentence under them
            said := this.Sentence(bottom + 3, out.y - 13)
            out.locks := said = "Winning" || said = "" && !out.keys, out.shut := said = "Locked" || said = "" && out.keys > 0
        }
        return out
    }
    ; The first word of the small sentence between the numbers and the button, "" = not read. "Winning here locks the other path!", "Locked because
    ; you took the other path." (and "This room also has a separate lock!"), "Warning: This optional level is very difficult!"
    Sentence(y1, y2) {
        static STARTS := ["Winning here locks the", "Winning here locks the other", "Locked because you took the", "Locked because you took the other",
            "Warning: This optional", "Warning: This optional level"]
        for box in this.Lines(490, y1, 636, y2, 3)
            if ((found := this.Which(box, STARTS)).score >= 0.5)
                return RegExReplace(found.name, "\W.*")
        return ""
    }
    ; y of "BANNED:" above "DIFFICULTY:" when its line was not cut out of the background, else y of "DIFFICULTY:"
    BannedRow(box) {
        wide := box.right - box.left + 1, best := DUNGEON_TEXT_MIN, y := box.top
        for less in [0, 1, 2]
            loop 5 {
                top := box.top - Round(0.28 * wide) + A_Index - 3
                at := { left: box.left, right: box.left + Round(0.565 * wide) - less, top: top, bottom: top + box.bottom - box.top }
                if ((score := this.Which(at, ["BANNED:"]).score) >= best)
                    best := score, y := top
            }
        return y
    }
    ; The number on the right of a label
    Beside(box) {
        best := 0
        for line in this.Lines(box.right + 6, box.top - 3, 634, box.bottom + 5, Min(box.bottom - box.top + 1, 5))
            if (!best || line.right - line.left > best.right - best.left)
                best := line
        return best ? this.Read(best, "x.0123456789/") : ""
    }
    ; The elements of a zone: 40 bright points of their colour at least
    Elements(x1, y1, x2, y2) {
        n := Map(), out := []
        loop y2 - y1 {
            y := y1 + A_Index - 1
            loop x2 - x1 {
                c := this.Colour(x1 + A_Index - 1, y)
                if (Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= 165 && (k := ElementColour(c)) != "")
                    n[k] := n.Get(k, 0) + 1
            }
        }
        for k, count in n
            if (count >= 40)
                out.Push(k)
        return out
    }
    ; The elements crossed out by a red line (from the top left of the icon to its bottom right, at least that long) whose
    ; first point is in this zone
    Bans(x1, y1, x2, y2, long) {
        found := [], out := []
        loop y2 - y1 {
            y := y1 + A_Index - 1
            loop x2 - x1 {
                x := x1 + A_Index - 1, n := 0
                if !BanRed(this.Colour(x, y))
                    continue
                while BanRed(this.Colour(x + n, y + n))
                    n++
                if (n < long)
                    continue
                for one in found
                    if (Abs(one.x - x) <= 8 && Abs(one.y - y) <= 8)
                        continue 2
                found.Push({ x: x, y: y, n: n })
            }
        }
        for one in found {
            votes := Map(), most := 0, element := ""
            loop one.n {
                dy := A_Index - 1
                loop one.n
                    if (Abs(A_Index - 1 - dy) >= 3 && (k := ElementColour(this.Colour(one.x + A_Index - 1, one.y + dy))) != "")
                        votes[k] := votes.Get(k, 0) + 1
            }
            for k, count in votes
                if (count > most)
                    most := count, element := k
            if (element != "" && !AlreadyInArray(out, element))
                out.Push(element)
        }
        return out
    }
    ; "Level info", on the right during a match: { shown, boosts: [elements], bans: [elements] }. A boost ("x2.8") is written in the
    ; very colour of its element, a banned one is its icon crossed out; 4 on a line at most, then a second line
    LevelInfo() {
        out := { shown: this.Amber(655, 222, 757, 235) >= 150, boosts: [], bans: [] }
        if !out.shown
            return out
        n := Map()
        loop 57 {
            y := 236 + A_Index
            loop 102 {
                c := this.Colour(654 + A_Index, y)
                for element, colour in BOOST_COLOURS
                    if (ColourGap(c, colour) <= 5) {
                        n[element] := n.Get(element, 0) + 1
                        break
                    }
            }
        }
        for element, count in n
            if (count >= 10)
                out.boosts.Push(element)
        out.bans := this.Bans(655, 242, 750, 249, 14)
        for element in this.Bans(655, 266, 750, 273, 14)
            if !AlreadyInArray(out.bans, element)
                out.bans.Push(element)
        return out
    }
    ; Yellow points of a text ("Winning here locks the other path!")
    Amber(x1, y1, x2, y2) {
        n := 0
        loop Max(y2 - y1, 0) {
            y := y1 + A_Index - 1
            loop x2 - x1 {
                c := this.Colour(x1 + A_Index - 1, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF
                n += r >= 130 && g >= 0.55 * r && g <= 0.9 * r && (c & 0xFF) <= 0.35 * r
            }
        }
        return n
    }

    ; ---------- Shop, treasures, curses, keys ----------
    ; The 5 lines of the shop: { y, state: "buy" (enough coins), "dear" (its price is red), "" (bought), name, rarity, known }
    ShopLines() {
        out := []
        loop 5 {
            y := 206 + Round(44.7 * (A_Index - 1)), gold := white := red := 0
            for x in [571, 575, 627, 630]
                for dy in [-4, 3] {
                    c := this.Colour(x, y + dy), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF
                    gold += r >= 180 && g >= 0.45 * r && g <= 0.98 * r && (c & 0xFF) <= 0.47 * r
                }
            loop 14 {
                dy := A_Index - 8
                loop 36 {
                    c := this.Colour(592 + A_Index, y + dy), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
                    white += Min(r, g, b) >= 200, red += r >= 235 && g >= 60 && g <= 110 && b >= 60 && b <= 110
                }
            }
            line := { y: y, state: gold < 7 ? "" : red > white ? "dear" : "buy", name: "", rarity: "", known: false, price: 0 }
            if (line.state != "" && (item := this.Treasure(420, y - 18, 562, y + 12)))
                line.name := item.name, line.rarity := item.rarity, line.known := item.known
            if (line.state = "buy")
                line.price := this.Cost(y)
            if (line.price && line.name ~= "^Hidden")          ; (Curse of Blindness: its name is white, the price tells what it is)
                for rarity, price in SHOP_PRICES
                    if (price = line.price)
                        line.rarity := rarity
            out.Push(line)
        }
        return out
    }
    ; The treasure (or key) whose name is the first line of a zone: { name, rarity, known (one of TREASURE_ORDER) }, 0 = no text
    ; The price, in white on the gold button at this height, by its first digit: 200 to 500. 0 = not read, or another one
    Cost(y) {
        static shapes := CostDigits()
        left := top := 999, right := bottom := 0, v := []
        loop 17 {
            row := y - 9 + A_Index
            loop 40
                if (this.Low(589 + A_Index, row) >= 200)
                    left := Min(left, 589 + A_Index), right := Max(right, 589 + A_Index), top := Min(top, row), bottom := Max(bottom, row)
        }
        if (right - left < 16 || right - left > 21 || bottom - top < 6 || bottom - top > 8)
            return 0
        best := 0, least := next := 999
        for digit, shape in shapes
            for dx in [-1, 0, 1]
                for dy in [-1, 0, 1] {
                    off := 0
                    for i, light in shape
                        off += Abs(light - this.Low(left + dx + Mod(i - 1, 6), top + dy + (i - 1) // 6))
                    off /= shape.Length
                    if (digit = best)
                        least := Min(least, off)
                    else if (off < least)
                        next := least, least := off, best := digit
                    else
                        next := Min(next, off)
                }
        return least <= 45 && next - least >= 20 ? best * 100 : 0
    }
    Low(x, y) => (c := this.Colour(x, y), Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF))

    Treasure(x1, y1, x2, y2) {
        static names := 0
        if !names {
            names := ["Room Key", "Bloodcurdling", "Philosopher's"]      ; (these two can take 2 lines)
            for name in TREASURE_ORDER
                names.Push(name)
        }
        for box in this.Lines(x1, y1, x2, y2) {
            found := this.Which(box, names), known := found.score >= DUNGEON_TEXT_MIN
            if (!known && (said := this.TreasureSpelt(box)) != "")
                found.name := said, known := true              ; (over a match, its letters are not drawn the same)
            name := !known ? this.Read(box, PIXEL_LETTERS) : found.name = "Bloodcurdling" ? "Bloodcurdling Katana" : found.name = "Philosopher's" ? "Philosopher's Stone" : found.name
            return { name: name, rarity: this.Rarity(box), known: known }
        }
        return 0
    }
    ; The treasure on the row of this "Pick" button. Its title first, alone: the text under it touches it in the other reading, and with 4 lines of
    ; text it is higher (Bloodcurdling Katana, 01/01/2027 18:18)
    PickName(y) {
        item := this.Treasure(302, y - 20, 500, y + 14) || { name: "?", rarity: "Legendary", known: false }
        for times in [4, 3, 5]
            if ((name := TreasureSaid(ReadSmall([320, y - 32, 484, y - 2], InkOfTitle, times))) != "")
                return { name: name, rarity: item.rarity, known: true }
        return item
    }
    ; The same letter by letter, larger and brighter until it is one of the list
    TreasureSpelt(box) {
        for ink in [InkOfBox, InkOfTitle]
            for times in [4, 5, 3]
                if ((name := TreasureSaid(ReadSmall([box.left - 4, box.top - 4, box.right + 5, box.bottom + 4], ink, times))) != "")
                    return name
        return ""
    }
    ; By the colour of its name: blue Rare, purple Epic, orange Legendary, green to blue Secret, red or from blue to pink Mythic
    Rarity(box) {
        n := Map("Rare", 0, "Epic", 0, "Legendary", 0), all := green := 0
        loop box.bottom - box.top + 1 {
            y := box.top + A_Index - 1
            loop box.right - box.left + 1 {
                c := this.Colour(box.left + A_Index - 1, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
                m := Max(r, g, b), d := m - Min(r, g, b)
                if (m < 130 || d < 0.35 * m)
                    continue
                hue := m = r ? 60 * (g - b) / d : m = g ? 120 + 60 * (b - r) / d : 240 + 60 * (r - g) / d
                all++, green += hue >= 120 && hue < 180
                if (hue >= 185 && hue < 230)
                    n["Rare"]++
                else if (hue >= 240 && hue < 290)
                    n["Epic"]++
                else if (hue >= 25 && hue < 62)
                    n["Legendary"]++
            }
        }
        for rarity, count in n
            if (all && count >= 0.75 * all)
                return rarity
        return !all ? "" : green >= 0.3 * all ? "Secret" : "Mythic"            ; (white: "Hidden Treasure")
    }

    ; The curse written in red in a zone: its key in DUNGEON_CURSES, "" = none. scale: the size of its letters, 1 = 8 pixels each (beside
    ; the mouse), 0.68 = in a Shrine. Only the names as long as what is written there are compared: more than a second for all of them
    Curse(x1, y1, x2, y2, scale := 1) {
        best := 0, second := 0, name := ""
        for box in this.RedLines(x1, y1, x2, y2)
            for curse in DUNGEON_CURSES {
                ways := []
                for way in [curse, "the " curse, "Curse of " curse, "Curse of the " curse]
                    ways.Push(way, way " [*]")
                if (curse = "Flying")                          ; its name was not seen yet, what it does was
                    ways.Push("Every enemy is Flying")
                mine := this.Which(box, ways, scale).score
                if (mine > best)
                    second := best, best := mine, name := curse
                else
                    second := Max(second, mine)
            }
        return best >= (scale = 1 ? 0.72 : DUNGEON_TEXT_MIN) && best - second >= 0.08 ? name : ""      ; (0.85 to 0.90 on the map, another one 0.63 at most)
    }
    ; What is written in red in that zone, letter by letter, for the log (slow): a curse that is not known. "" = nothing
    RedText(x1, y1, x2, y2) {
        text := ""
        for box in this.RedLines(x1, y1, x2, y2)
            if (box.right - box.left >= 28 && box.bottom - box.top <= 9)
                text .= (text = "" ? "" : " ") this.Read(box, PIXEL_LETTERS)
        return text
    }
    RedLines(x1, y1, x2, y2) {
        this.Lighten(x1, y1, x2, y2)
        lines := [], cols := 0
        loop y2 - y1 + 1 {
            y := y1 + A_Index - 1, xs := []
            if (y < y2)
                loop x2 - x1 {
                    c := this.Colour(x1 + A_Index - 1, y), r := c >> 16 & 0xFF
                    if (r >= 150 && (c >> 8 & 0xFF) <= 0.62 * r && (c & 0xFF) <= 0.66 * r)
                        xs.Push(x1 + A_Index - 1)
                }
            if (xs.Length >= 4) {
                if !cols
                    cols := Map(), top := y
                bottom := y
                for x in xs
                    cols[x] := cols.Get(x, 0) + 1
            } else if cols {
                if (bottom - top >= 4) {
                    best := 0, cur := 0
                    for x, n in cols {
                        if (cur && x - cur.right <= 14)
                            cur.right := x, cur.n += n
                        else
                            cur := { left: x, right: x, n: n }
                        if (!best || cur.n >= best.n)
                            best := cur
                    }
                    lines.Push({ left: best.left, right: best.right, top: top, bottom: bottom })
                }
                cols := 0
            }
        }
        return lines
    }

    ; ---------- The bag, on the left of the map: the treasures, then the curses, two by two ----------
    ; The curses by their icons, count: the number written at the top: [{ name, look, x, y }], name "" = an icon that is not known
    BagCurses(count) {
        out := [], top := count <= 4 ? 352 : 367 - 16 * (Ceil(count / 2) - 1)
        loop count {
            x := Mod(count, 2) && A_Index = count ? 179 : Mod(A_Index, 2) ? 170 : 188, y := top + 16 * ((A_Index - 1) // 2)
            found := this.BagIcon(x, y, BAG_CURSES)
            out.Push({ name: found.name, look: found.look, x: x, y: y })
        }
        return out
    }
    ; That treasure is in the bag (its icon)
    BagHas(icon) {
        loop 14
            if (this.BagIcon(Mod(A_Index, 2) ? 170 : 188, Round(217 + 17.2 * ((A_Index - 1) // 2)), [icon], 3).name != "")
                return true
        return this.BagIcon(179, 217, [icon], 3).name != ""    ; alone
    }
    ; The icon drawn around that point, among these ones: { name, look }. Half a pixel more or less changes its look: tried too
    BagIcon(x, y, icons, tries := 25) {
        static shifts := 0
        if !shifts {
            shifts := [[0, 0], [1, 0], [-1, 0]]
            for hx in [0, 1, -1, 2, -2]
                for hy in [0, 1, -1, 2, -2]
                    if (hy || Abs(hx) = 2)
                        shifts.Push([hx, hy])
        }
        best := 0, name := "", first := 0
        for shift in shifts {
            if (A_Index > tries)
                break
            look := this.IconLook(x, y, shift[1], shift[2]), first := first || look
            for icon in icons
                if ((same := LooksAlike(look, icon[2])) > best)
                    best := same, name := icon[1]
            if (best >= 0.97)
                break
        }
        return { name: best >= BAG_SAME ? name : "", look: first }
    }
    ; 7 x 7 squares of 2 pixels around that point, moved by half pixels
    IconLook(x, y, hx, hy) {
        out := [], ax := hx & 1, ay := hy & 1, x += (hx - ax) // 2 - 8, y += (hy - ay) // 2 - 8
        loop 7 {
            row := y + A_Index * 2 - 1
            loop 7 {
                col := x + A_Index * 2 - 1, sum := 0
                for dy in (ay ? [0, 1, 1, 2] : [0, 0, 1, 1])
                    for dx in (ax ? [0, 1, 1, 2] : [0, 0, 1, 1])
                        c := this.Colour(col + dx, row + dy), sum += Max(c >> 16 & 255, c >> 8 & 255, c & 255)
                out.Push(sum)
            }
        }
        return out
    }
    ; The box that comes up under the mouse: { left, right, top }, 0 = none
    TipBox() {
        y := 98
        while ((y += 2) < 590) {
            flat := 0, x := 100
            while ((x += 4) < 799) {
                c := this.Colour(x, y)
                if (c = 0x1E1F2C || c = 0x262637) {
                    flat++
                    continue
                }
                if (flat >= 35)
                    return { left: x - flat * 4, right: x, top: y }
                flat := 0
            }
        }
        return 0
    }
    ; What this box says: { name (one of these, "" = none), title, text (the effect) }, 0 = no box
    TipText(names := []) {
        if !(box := this.TipBox())
            return 0
        low := box.top, y := box.top
        while (++y < Min(box.top + 130, 598)) {                ; its last row
            flat := 0, x := box.left
            while ((x += 4) < box.right)
                flat += (c := this.Colour(x, y)) = 0x1E1F2C || c = 0x262637
            if (flat >= 20)
                low := y
        }
        title := [box.left + 47, box.top, box.right, Min(box.top + 46, 598)], clean := (said) => Trim(RegExReplace(said, "\s+", " "))
        out := { title: clean(ReadSmall(title, InkOfBox, 4)), text: "", name: "" }
        if (names.Length && (out.name := TreasureSaid(out.title)) = "")
            out.name := this.Find(title[1], title[2], title[3], title[4], names, ROOM_NAME_MIN)
        if (low - box.top > 54)
            out.text := clean(ReadSmall([box.left, box.top + 46, box.right, low], InkOfBox, 4))
        return out
    }
    ; What a Treasure Room or a Vault gives, on its panel: the middle of each icon, from the white "x1" under it ("or" between them, the chest of
    ; a Vault last): [x]
    PrizeSpots() {
        White(x, y) => (c := this.Colour(x, y), Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= 215)
        out := [], last := first := n := 0, low := 299
        loop 25 {                                              ; the last row of the "x1"
            lit := 0, low--
            loop 125
                lit += White(499 + A_Index, low)
            if (lit >= 3)
                break
        }
        if (lit < 3)
            return out
        loop 127 {
            x := 499 + A_Index, lit := 0
            loop 8
                lit += White(x, low + 1 - A_Index)
            if lit
                first := last && x - last <= 6 ? first : x, n := first = x ? lit : n + lit, last := x
            else if (last && x - last > 6) {
                if (n >= 8 && last - first >= 6 && last - first <= 24)
                    out.Push((first + last) // 2)
                last := 0
            }
        }
        return out
    }
    ; The treasure named in the box under the mouse: { name, rarity, known }, 0 = no box
    TipPrize() {
        if !(box := this.TipBox())
            return 0
        title := [box.left + 47, box.top, box.right, Min(box.top + 50, 598)], said := ReadSmall(title, InkOfBox, 4)
        name := TreasureSaid(said)
        return { name: name != "" ? name : Trim(said), rarity: this.Rarity({ left: title[1], top: title[2], right: title[3], bottom: title[4] }), known: name != "" }
    }
    ; The treasures of the bag, under its button, 14 at most: [{ x, y, look, name ("" = not one of these icons) }]
    BagItems(icons) {
        out := []
        loop 7 {
            y := Round(217 + 17.2 * (A_Index - 1)), lit := Map(170, 0, 179, 0, 188, 0)
            loop 33 {
                x := 161 + A_Index, n := 0
                loop 13
                    c := this.Colour(x, y - 7 + A_Index), n += Max(c >> 16 & 255, c >> 8 & 255, c & 255) >= 110
                if (x <= 175 || x >= 181 || x >= 177 && x <= 179)
                    lit[x <= 175 ? 170 : x >= 181 ? 188 : 179] += n
            }
            for x in lit[179] >= 6 ? [179] : [170, 188]        ; alone on its row: in the middle
                if (lit[x] >= 10 || x = 179)
                    found := this.BagIcon(x, y, icons, 9), out.Push({ x: x, y: y, look: found.look, name: found.name })
            if (lit[179] >= 6 || lit[188] < 10)
                break
        }
        return out
    }
    ; The curse that this box names: its key, or what is written there. "" = no box, or not read
    TipCurse() {
        if !(box := this.TipBox())
            return ""
        area := [box.left + 44, box.top + 2, Min(box.right, 790), Min(box.top + 50, 598)]
        if ((name := this.Curse(area*)) != "")
            return name
        text := Trim(this.RedText(area*))                      ; (smaller letters in a match)
        return InStr(text, "curse") && (name := CurseSaid(text)) != "" ? name : text
    }

    ; "Dungeon Keys: 13/10" of the menu: 13, -1 = not read
    RunKeys() {
        for box in this.Numbers(556, 130, 618, 146)
            if RegExMatch(this.Read(box, "0123456789/"), "^(\d+)/", &m)
                return Integer(m[1])
        return -1
    }

    ; ---------- The units at the bottom ----------
    ; For each slot: { element ("" = it has none), type of its damage: "physical", "magic", "true" (UnitIcons), banned (a red line
    ; across it: its element is not allowed in this room), locked (the red padlock of the Curse of Banishment) }
    Units() {
        out := []
        for x0 in [210, 275, 339, 403, 467, 531] {
            red := 0
            loop 21 {
                c := this.Colour(Round(x0 + 13 + (A_Index - 1) * 1.75), Round(527 + (A_Index - 1) * 1.62)), r := c >> 16 & 0xFF
                red += r >= 170 && (c >> 8 & 0xFF) <= 95 && (c & 0xFF) <= 105
            }
            lock := key := 0
            loop 34 {
                y := 530 + A_Index
                loop 28 {
                    x := x0 + 15 + A_Index, c := this.Colour(x, y)
                    lock += (c >> 16 & 0xFF) >= 200 && (c >> 8 & 0xFF) <= 80 && (c & 0xFF) <= 95
                    key += y >= 548 && y <= 560 && x >= x0 + 21 && x <= x0 + 38 && Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) <= 22
                }
            }
            locked := lock >= 140 && key >= 70
            icons := locked ? { element: "", type: "" } : this.UnitIcons([x0 + 41, 518, x0 + 52, 529], [x0 + 43, 536, x0 + 53, 547])
            out.Push({ element: icons.element, type: icons.type, banned: red >= 9 && !locked, locked: locked })
        }
        return out
    }

    ; The two icons at the right of a unit (user 31/12/2026). Above: its damage, physical (red fist) or magic (blue comet), and below its
    ; element, or nothing. True damage (a white shield with a black arrow) comes after the element: the element above, the shield below.
    ; least: the pixels of an icon, more than what the drawing of the unit has in its colour
    UnitIcons(above, below, least := 12) {
        top := this.UnitIcon(above, true, least), low := this.UnitIcon(below, false, least)
        if (top = "physical" || top = "magic" || top = "")
            return { element: low, type: top = "" && this.WhiteIcon(above) ? "true" : top }
        return { element: top, type: "true" }
    }
    ; The icon drawn in that area, by its exact colours. harm: the ones of the damage too
    UnitIcon(area, harm, least) {
        n := Map(), out := "", most := least - 1
        loop area[4] - area[2] + 1 {
            y := area[2] + A_Index - 1
            loop area[3] - area[1] + 1
                if ((k := IconColour(this.Colour(area[1] + A_Index - 1, y))) != "")
                    n[k] := n.Get(k, 0) + 1
        }
        for k, count in n
            if (count > most && (harm || k != "physical" && k != "magic"))
                most := count, out := k
        return out
    }
    ; Something white with black in it, no colour
    WhiteIcon(area) {
        white := black := 0
        loop area[4] - area[2] + 1 {
            y := area[2] + A_Index - 1
            loop area[3] - area[1] + 1 {
                c := this.Colour(area[1] + A_Index - 1, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF, m := Max(r, g, b)
                white += m >= 80 && m - Min(r, g, b) <= 0.12 * m, black += m <= 60
            }
        }
        return white >= 25 && black >= 12
    }

    ; ---------- The map ----------
    ; A point of the map without the shade of the left panel (treasures, curses): 72 % of a dark blue up to x 204, nothing from 218
    MapColour(x, y) {
        c := NumGet(this.px, (y * 800 + x) * 4, "UInt") & 0xFFFFFF
        if (x >= 218)
            return c
        k := x <= 204 ? 0.72 : 0.72 * (218 - x) / 14, left := 1 - k
        return Max(0, Min(255, Integer(((c >> 16 & 0xFF) - 3 * k) / left))) << 16
            | Max(0, Min(255, Integer(((c >> 8 & 0xFF) - 5.5 * k) / left))) << 8 | Max(0, Min(255, Integer(((c & 0xFF) - 15 * k) / left)))
    }
    ; A room drawn around this point, s wide: how many of its four sides have a frame lighter than its inside, 0 = less than
    ; three, no room there. shown: the sides in sight, locked: those under two padlocks. frames, insides: the colours found
    Sides(cx, cy, s, &shown, &locked, frames := 0, insides := 0) {
        static UPRIGHT := [-0.3, -0.2, 0.2, 0.3], FLAT := [-0.36, -0.29, 0.29, 0.36]      ; beside the pin and a padlock alone
        static LOCK := Map(0x050403, 1, 0xD6A851, 1, 0xEFDD91, 1, 0xB47538, 1, 0xC9D4FD, 1, 0x8AA1F6, 1)
        q := s * MAP_RATIO, ok := shown := locked := 0
        loop 4 {
            side := A_Index, n := edges := locks := 0, dx := side = 1 ? 1 : side = 2 ? -1 : 0, dy := side = 3 ? 1 : side = 4 ? -1 : 0
            line := side = 1 ? Round(cx - s / 2) : side = 2 ? Round(cx + s / 2) - 1 : side = 3 ? Round(cy - q / 2) : Round(cy + q / 2) - 1
            for f in dx ? UPRIGHT : FLAT {
                x := dx ? line : Round(cx + s * f), y := dx ? Round(cy + q * f) : line
                if (x < MAP_ZONE[1] || x >= MAP_ZONE[3] || y < MAP_ZONE[2] || y >= MAP_ZONE[4])
                    continue
                if LOCK.Has(this.Colour(x, y)) {
                    locks++
                    continue
                }
                n++, frame := this.MapColour(x, y), next := this.MapColour(x + dx, y + dy), inner := this.MapColour(x + dx * 6, y + dy * 6)
                if (ColourLight(next) > ColourLight(frame))
                    frame := next
                dark := Max(ColourLight(inner), 6)
                if insides
                    insides.Push(inner)
                if (ColourLight(frame) < Max(1.45 * dark, dark + 8))
                    continue
                edges++
                if frames
                    frames.Push(frame)
            }
            if (n >= 2)
                shown++, ok += edges >= 0.5 * n
            else
                locked += locks >= 2
            if (side - ok >= 2 + (locked > 0))               ; most of the places
                return 0
        }
        return ok + locked >= 3 ? ok : 0
    }
    ; The room drawn around this point, s wide: { kind (DUNGEON_CELLS), what: "" (nothing in it), "icon", "start",
    ; "cleared" or "?" }, "" = no room there
    Cell(cx, cy, s) {
        frames := [], insides := []
        if !(ok := this.Sides(cx, cy, s, &shown, &locked, frames, insides))
            return ""
        kind := "", least := 999, white := 0
        for c in frames
            white += Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) >= FRAME_WHITE
        picked := white >= 0.4 * frames.Length               ; the one clicked
        for name, look in DUNGEON_CELLS {
            off := ColoursGap(insides, look[2])
            if (off < least && !picked)
                off += ColoursGap(frames, look[1]) / 2
            if (off < least)
                least := off, kind := name
        }
        if (ok + locked = 3 && least > (shown + locked = 4 ? 4 : 10))      ; an empty place between the frames of three rooms, or the end of the map
            || (least > 8 && (kind = "dim" || kind = "hidden"))      ; the floor of the picture behind (a real one: 5 at most)
            return ""
        return { kind: least > CELL_MAX_OFF ? "new" : kind, what: this.Icon(cx, cy, s, kind), off: Round(least, 1), picked: picked }
    }
    Icon(cx, cy, s, kind) {
        q := s * MAP_RATIO, green := cyan := lit := grey := 0
        x1 := Integer(cx - 0.26 * s), wide := Integer(cx + 0.26 * s) - x1 + 1, y1 := Integer(cy - 0.27 * q)
        loop Integer(cy + 0.27 * q) - y1 + 1 {
            y := y1 + A_Index - 1
            loop wide {
                c := this.MapColour(x1 + A_Index - 1, y), r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
                if ((m := Max(r, g, b)) < 62)
                    continue
                lit++
                green += g >= 150 && b <= 90 && r <= 0.86 * g
                cyan += g >= 120 && b >= 120 && r <= 0.62 * g
                grey += Min(r, g, b) >= 130 && m - Min(r, g, b) <= 30
            }
        }
        plain := kind = "lit" || kind = "dim"
        return green >= 12 ? "cleared" : cyan >= 7 && plain ? "start" : grey >= 8 && kind = "hidden" ? "?"
            : lit <= 22 && (plain || kind = "hidden") ? "" : "icon"
    }
    ; The places in sight of a grid (one at x0, y0, the others s apart): [{ i (column), j (row), x, y (its middle) }]
    Places(x0, y0, s) {
        out := [], q := s * MAP_RATIO, j := Ceil((MAP_ZONE[2] - y0) / q) - 1
        while (y0 + ++j * q < MAP_ZONE[4]) {
            i := Ceil((MAP_ZONE[1] - x0) / s) - 1
            while (x0 + ++i * s < MAP_ZONE[3])
                if !OnTheBag(x0 + i * s, y0 + j * q)
                    out.Push({ i: i, j: j, x: x0 + i * s, y: y0 + j * q })
        }
        return out
    }
    ; The rooms of a grid. Map: "column,row" -> room
    Rooms(x0, y0, s) {
        out := Map()
        for at in this.Places(x0, y0, s)
            if (cell := this.Cell(at.x, at.y, s))
                cell.i := at.i, cell.j := at.j, out[at.i "," at.j] := cell
        return out
    }
    ; How many rooms of a grid have their four sides, minus 1/100 of those with three only
    Fits(x0, y0, s) {
        fit := 0
        for at in this.Places(x0, y0, s)
            ok := this.Sides(at.x, at.y, s, &shown, &locked), fit += ok + locked = 4 ? 1 : ok + locked = 3 ? -0.01 : 0
        return fit
    }
    ; The best grid around this one: { x0, y0, s, fit }. offs: how far away it can be, 1 px at most
    Around(x0, y0, s, offs := [-0.5, 0.5, -1, 1]) {
        best := { x0: x0, y0: y0, s: s, fit: this.Fits(x0, y0, s) }
        for way in [[1, 0], [0, 1]] {
            x := best.x0, y := best.y0
            for d in offs
                if ((fit := this.Fits(x + way[1] * d, y + way[2] * d, s)) > best.fit)
                    best := { x0: x + way[1] * d, y0: y + way[2] * d, s: s, fit: fit }
        }
        return best
    }
    ; The white frame of the room selected: { x, y (its middle), w (of the room) }, 0 = not in sight. Its top and bottom lines:
    ; the same ends, a room apart. Padlocks, the pin of the player or a passage can hide a part of a line, or a whole side
    WhiteFrame() {
        rows := Map(), best := 0, most := 0
        loop MAP_ZONE[4] - MAP_ZONE[2] {
            y := MAP_ZONE[2] + A_Index - 1, bits := this.WhiteBits(y), spans := []
            for i, a in bits {
                n := 0
                loop bits.Length - i + 1
                    if (n += (b := bits[i + A_Index - 1]).n, (wide := b.r - a.l + 1) >= 22 && wide <= 46)
                        spans.Push({ l: a.l, r: b.r, n: n, full: a.full && b.full })
            }
            if !spans.Length
                continue
            rows[y] := spans
            for low in spans                                 ; the top line of this one
                loop 6 {
                    if !rows.Has(top := y - Round((low.r - low.l + 1) * MAP_RATIO) - 5 + A_Index)
                        continue
                    for high in rows[top] {
                        off := low.full && high.full ? 1 : 3
                        if (Abs(high.l - low.l) > off || Abs(high.r - low.r) > off)
                            continue
                        a := high.full || !low.full ? high : low, b := low.full || !high.full ? low : high        ; the ends of the whiter one
                        cx := (a.l + a.r + b.l + b.r) / 4, s := (a.r - a.l + b.r - b.l) / 2 + 1
                        if (Abs(y - top - s * MAP_RATIO) > 2.6 || !(n := this.FrameSides(cx, (top + y) / 2, s, y - top)))
                            continue
                        if ((n := 50 * n + high.n + low.n) > most)       ; as many sides: the whitest
                            most := n, best := { x: cx, y: (top + y) / 2, w: s, q: y - top }
                    }
                }
        }
        return best ? this.FrameMiddle(best) : 0
    }
    ; The exact middle of this white frame { x, y, w, q (its height) }: half way between the lines in front of each other. "sure" =
    ; its four sides are in sight
    FrameMiddle(frame) {
        Line(down, way) {
            all := "", n := 0, from := Round(down ? frame.y + way * frame.q / 2 : frame.x + way * frame.w / 2) - 4
            loop 13 {
                at := Round(down ? frame.x + (A_Index - 7) * 0.06 * frame.w : frame.y + (A_Index - 7) * 0.06 * frame.q), whites := [], peak := 2
                loop 9 {
                    c := down ? this.Colour(at, from + A_Index - 1) : this.Colour(from + A_Index - 1, at)
                    whites.Push(Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF))
                    if (A_Index > 2 && A_Index < 9 && whites[A_Index] > whites[peak])
                        peak := A_Index
                }
                if (whites[peak] < 140)
                    continue
                sum := far := 0                              ; a line is 1.5 px wide: the whitest pixel and the two around it
                loop 3
                    if ((c := whites[peak + A_Index - 2] - 60) >= 80)
                        sum += c, far += c * (peak + A_Index - 2)
                all .= (n++ ? "`n" : "") Round(from - 1 + far / sum, 2)
            }
            return n >= 7 ? StrSplit(Sort(all, "N"), "`n")[(n + 1) // 2] : 0
        }
        left := Line(false, -1), right := Line(false, 1), top := Line(true, -1), bottom := Line(true, 1)
        frame.sure := left && right && top && bottom
        if (left && right)
            frame.x := (left + right) / 2
        if (top && bottom)
            frame.y := (top + bottom) / 2
        return frame
    }
    ; The white parts of this line of the map, 4 px long at least: [{ l, r (its ends), n (white pixels), full (0 = half white) }]
    WhiteBits(y) {
        line := this.px.Ptr + y * 3200, bits := [], x := MAP_ZONE[1]
        White(x) => FrameWhite(NumGet(line, x * 4, "UInt"))
        while (x < MAP_ZONE[3]) {
            if !White(x) {
                x += 4
                continue
            }
            l := r := x
            while (l > MAP_ZONE[1] && White(l - 1))
                l--
            while (r < MAP_ZONE[3] - 1 && White(r + 1))
                r++
            x := l, n := 0, known := bits.Length
            loop r - l + 2                                   ; its white parts, else the whole of it
                if (x + A_Index - 1 <= r && White(x + A_Index - 1) = 2)
                    n++
                else {
                    if (n >= 4)
                        bits.Push({ l: x + A_Index - 1 - n, r: x + A_Index - 2, n: n, full: 1 })
                    n := 0
                }
            if (bits.Length = known && r - l >= 3)
                bits.Push({ l: l, r: r, n: 0, full: 0 })
            x := r + 4
        }
        return bits
    }
    ; A white frame around this point, on rooms s wide: how white its four sides are together, 0 = it is not one. Two sides
    ; in front of each other are enough (padlocks can hide the others): the frame of the next room has one of them only.
    ; Not quite white: a line between two rows of pixels, or the frame of a Shrine, that has the four of them like that
    FrameSides(x, y, s, q := 0) {
        q := q || s * MAP_RATIO
        Side(across, way) {
            least := 2
            for f in [-0.34, 0.34] {
                hit := 0
                loop 7 {
                    off := A_Index - 4
                    hit := Max(hit, FrameWhite(across ? this.Colour(Round(x + f * s), Round(y + way * q / 2) + off) : this.Colour(Round(x + way * s / 2) + off, Round(y + f * q))))
                }
                least := Min(least, hit)
            }
            return least
        }
        top := Side(true, -1), bottom := Side(true, 1), left := Side(false, -1), right := Side(false, 1)
        ok := top + bottom = 4 || left + right = 4 || (top + bottom = 3 && Max(left, right) = 2) || (left + right = 3 && Max(top, bottom) = 2)
        return ok ? top + bottom + left + right : 0
    }
    ; The whole floor, after a click on "Center": { x0, y0, s, rooms, n }, 0 = not seen (yet). The white frame of the room
    ; selected gives the grid, whatever the zoom. Not in sight: the middle of the floor is at MAP_CENTER, so 4 grids are
    ; possible for each width (an even or odd number of columns and rows). wide: the other heights too (FloorAnywhere, up to a second)
    Floor(wide := false) {
        best := 0, second := 0
        if (frame := this.WhiteFrame()) {
            steps := [frame.w, frame.w - 0.5, frame.w + 0.5]
            for s in MAP_STEPS
                if (Abs(s - steps[1]) <= 1.5) {
                    steps := [s]
                    break
                }
            for s in steps {
                fit := this.Fits(frame.x, frame.y, s)
                if (!best || fit > best.fit)
                    best := { s: s, fit: fit }
            }
            best := this.Around(frame.x, frame.y, best.s, frame.sure ? [-0.25, 0.25, -0.5, 0.5] : unset)
            if (best.fit >= 2.9)
                return this.Whole(best)
            best := 0
        }
        for s in [MAP_SMALLEST]
            for dx in [0, 0.5]
                for dy in [0, 0.5] {
                    x := MAP_CENTER[1] + dx * s, y := MAP_CENTER[2] + dy * s * MAP_RATIO, fit := this.Fits(x, y, s)
                    if (!best || fit > best.fit)
                        second := best ? best.fit : 0, best := { x0: x, y0: y, s: s, fit: fit }
                    else
                        second := Max(second, fit)
                }
        if (best.fit > 1.5 * second && (best := this.Around(best.x0, best.y0, best.s)).fit >= MAP_LEAST - 0.1 && (plan := this.Whole(best)))
            return plan
        return wide ? this.FloorAnywhere() : 0
    }
    ; The same when "Center" did not put the middle of the floor there (01/01/2027: a quarter of a room higher, the frame of the room won was not
    ; white): every height, by quarters of a room from left to right. One place only must fit
    FloorAnywhere() {
        s := MAP_SMALLEST, q := s * MAP_RATIO
        for dxs in [[0, 0.5], [0.25, 0.75]] {
            tries := [], best := 0, second := 0
            for dx in dxs
                loop Ceil(q)
                    tries.Push({ x: MAP_CENTER[1] + dx * s, y: MAP_CENTER[2] + A_Index - 1, fit: this.Fits(MAP_CENTER[1] + dx * s, MAP_CENTER[2] + A_Index - 1, s) })
            for one in tries
                if (!best || one.fit > best.fit)
                    best := one
            for one in tries                                   ; (the lines just above and below it fit nearly as well)
                if (one.x != best.x || (gap := Abs(one.y - best.y)) > 2.5 && q - gap > 2.5)
                    second := Max(second, one.fit)
            if (best.fit < MAP_LEAST - 1 || best.fit <= 1.5 * second)
                continue
            best := this.Around(best.x, best.y, s)
            if (best.fit >= MAP_LEAST - 0.1)
                return this.Whole(best)
        }
        return 0
    }
    ; That grid with its rooms, 0 = half of them do not have the colours of rooms
    Whole(grid) {
        grid.rooms := this.Rooms(grid.x0, grid.y0, grid.s), grid.n := grid.rooms.Count, sure := 0
        for at, room in grid.rooms
            sure += room.off <= 10
        return sure >= 0.5 * grid.n ? grid : 0
    }
    ; The room "cell" of that floor is at this point, with the white frame: the rooms around it are where they should be.
    ; { x0, y0 (its middle, to the half pixel) }, 0 = not there
    PickedIs(floor, cell, x, y) {
        if !this.FrameSides(x, y, floor.s)
            return 0
        frame := this.FrameMiddle({ x: x, y: y, w: floor.s, q: floor.s * MAP_RATIO })
        near := this.Around(frame.x, frame.y, floor.s, frame.sure ? [-0.25, 0.25, -0.5, 0.5] : unset), rooms := this.Rooms(near.x0, near.y0, near.s), n := same := 0
        for at, room in floor.rooms {
            cx := x + (room.i - cell.i) * floor.s, cy := y + (room.j - cell.j) * floor.s * MAP_RATIO
            if (cx - floor.s / 2 < 200 || cx + floor.s / 2 > MAP_ZONE[3] || Abs(cy - 296) > 113 - floor.s * MAP_RATIO / 2)      ; (200: the treasures)
                continue
            n++, look := rooms.Get((room.i - cell.i) "," (room.j - cell.j), 0), same += look && look.kind = room.kind
        }
        return same >= 0.7 * n ? near : 0
    }
}

; 2 = the white of the frame around the room selected (255), 1 = half of it (or the frame of a Shrine: 192), 0 = not white
FrameWhite(c) => (low := Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF)) >= FRAME_WHITE ? 2 : low >= 140

; The "BAG" button with the treasures under it, and "- + Center", over the map: no room can be read there
OnTheBag(x, y) => x < 206 || (x > 396 && y > 392)

ColourLight(c) => Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF)

; The maps as the game writes them, from MAP_INTROS: "FutureCity" -> "Future City"
DungeonMapNames() {
    static names := 0
    if !names {
        names := []
        for intro in MAP_INTROS
            names.Push(RegExReplace(intro.key, "([a-z])([A-Z])", "$1 $2"))
    }
    return names
}

; First digit of the prices of the dungeon's shop, 6 x 8, how white (captures of 01/01/2027)
CostDigits() => Map(
    2, [85, 213, 244, 199, 56, 21, 254, 255, 255, 255, 242, 31, 255, 147, 11, 181, 255, 113, 206, 48, 9, 200, 255, 109, 0, 57, 212, 255, 215, 13, 152, 255, 252, 165, 20, 0, 255, 255, 255, 255, 255, 184, 253, 255, 255, 255, 255, 182],
    3, [87, 213, 246, 213, 87, 11, 253, 255, 250, 255, 254, 61, 222, 143, 5, 173, 255, 128, 0, 67, 251, 255, 236, 47, 0, 60, 234, 255, 246, 73, 222, 82, 0, 120, 255, 178, 255, 255, 242, 255, 255, 111, 114, 218, 247, 218, 114, 3],
    4, [176, 219, 26, 141, 247, 70, 249, 254, 22, 172, 255, 100, 255, 211, 0, 172, 255, 100, 255, 145, 0, 172, 255, 100, 255, 255, 255, 255, 255, 100, 215, 216, 216, 242, 255, 100, 3, 3, 1, 172, 255, 100, 47, 47, 14, 140, 248, 66],
    5, [232, 255, 255, 255, 136, 12, 255, 251, 244, 243, 130, 3, 255, 253, 224, 109, 0, 65, 255, 255, 255, 255, 95, 107, 125, 50, 109, 255, 191, 107, 154, 18, 109, 255, 191, 68, 255, 255, 255, 255, 99, 5, 170, 240, 228, 120, 3, 20])
