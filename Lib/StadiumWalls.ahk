; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/StadiumWalls.ahk - Heaven's Stadium walls (14/12/2026, Climb and Fight)
; ==============================================================================
; The Stadium arena is a grid of big squares, the core (star) in the middle of
; 4 red squares. The pink arrows show where the enemies walk to the core. Key 7
; (first Defense, "x10" in the Defenses panel: the walls are counted) takes a
; wall; the click puts it on the side of the square the mouse is closest to
; (user, 14/12/2026). Walls are placed before the vote, so that all the arrows
; come in by one place only (user's captures 12:15: 3 walls on the edge of the
; arena, only one arrow left).
; The arena changes with the floor (rocks, walls, openings: the minimaps of
; floors 6, 15 and of 14/12 are all different), so nothing is fixed: each wall
; is read on screen.
;   1. grid: the red lines of the 4 middle squares (core and square size), else
;      the core's yellow disk
;   2. ring (14/12 12:54: one wall at a time let the enemies go around it, the
;      user wants all the walls placed at the start): the 16 sides around the
;      4x4 squares, except the rock ones and the 2 under the vote box (the
;      opening, where all the arrows come in)
;   3. ways in still there (a side refused): arrows read, each other way in
;      closed on a side it crosses, the arrows read again after each wall
;   A wall is seen placed by its yellow bricks on the side.
; Never on the 4 red squares (no wall there, user). Spots under the UI (panels,
; vote box, unit bar) are skipped.
; ==============================================================================

#Requires AutoHotkey v2.0

global STADIUM_WALLS_ON   := true
global STADIUM_WALL_KEY   := "7"       ; first Defense = the walls
global STADIUM_WALLS_MAX  := 10        ; walls placed at most (Defenses panel: x10)
global STADIUM_WALL_TRIES := 30        ; clicks at most, refused spots included
global STADIUM_STATUE_ON  := true
global STADIUM_STATUE_KEY := "8"       ; second Defense ("the statue", user 14/12/2026)
global STATUE_DIST        := 119       ; px from the circle's center: the first spot (red squares' edge + 30). Not closer: no statue in a circle around the core (user 14/12; 85 was refused)
; As close to the base as the game allows, in every mode (user 25/12/2026: "bring the statues closer to the base, as much
; as possible"; Survival had them at 132 px and 185 px on the path since 24/12). 85 px was refused (14/12), 104 accepted
; 28 times out of 31. Each distance is tried from the closest; refused = the next one.
global STATUE_STEPS       := [88, 93, 98, 104, 111, 119, 132]     ; px from the circle's center
global STATUE_STEPS_DEEP  := [200, 180, 160, 140]                ; the one on the path first there (user 26/12/2026: "put the dummy that is on the path deeper")
global STATUE_STEPS_PATH  := [155, 185]                          ; the one on the path only, when all of these are refused
; The one on the path stands in the middle of the way in's square: its zone (110 px wide) then covers
; all of the way in, 90 px wide (user 28/12/2026: "sometimes they pass beside it, there is a small
; hole"). The game puts it on a grid of a quarter of a square, not where it is clicked: 149 decoys
; measured (45 px, the middle of a square, is between 2 places of that grid)
global DECOY_GRID         := 22.5
global DECOY_GATE_OUT     := 45        ; px at most from the way in's line
global DECOY_GATE_TRIES   := 4         ; clicks at most there, then on the arrow as before
global STATUE_NO_MAX      := 2         ; refused that many times, never accepted: that distance is not tried again
global statueNo           := Map()     ; distance -> times refused, -1 = accepted once
global statueNear         := 0         ; px accepted in this match: the next ones start there
global STATUE_TRIES       := 14        ; clicks around the base at most (stops when none is left)
global STATUE_FRONT_MAX   := 1         ; statues on the path at most (user 22/12/2026), the others around the base
global STATUE_FRONT_TRIES := 9         ; clicks at most for these
global STATUE_COUNT_WAIT  := 500       ; ms at most for the counter to change after one of these
global STATUE_AROUND_GAP  := 60        ; px between two statues around the base
global STATUE_AROUND_MAX  := 170       ; px from the circle's center at most, around the base
global STATUE_AROUND_TURN := 25        ; degrees at most from the wanted side
global STATUE_AROUND_PATH := 45        ; px from every arrow at least
global statuesFront       := 0         ; statues placed on the path in this match
global R_DECOYS_ALL       := [335, 441, 615, 541]   ; "Crusader Decoys" of the "placed all" message (client 300-580, 395-495)
global decoysDone         := false
; The towers: 6th Defense, right of the "-" one (user 18/12/2026; 2 of them at
; level 5, 1 at level 1). No key on its card: the card is clicked.
global STADIUM_TOWER_ON   := true
global PT_TOWER_CARD      := [135, 388]   ; client
global R_TOWER_COUNT      := [125, 398, 157, 414]   ; client: its "2/2", 51-68 orange pixels; a card at "0/N" has none (the statues' card, 17 matches)
global TOWER_COUNT_MIN    := 20
global R_PLACED_ALL       := [135, 426, 735, 566]   ; "placed all" of the "You've placed all N ... this match!" message (client 100-700, 380-520)
global TOWER_TRIES        := 10        ; clicks at most (stops at the "placed all" message or a card at 0)
global TOWER_PATH_MIN     := 45        ; px from the enemies' path: beside it, not on it (14/12 14:48: defenses across the only way in, the enemies broke every wall)
global TOWER_PATH_MAX     := 110
global TOWER_GAP          := 45        ; px between two tower spots
; The mines: 3rd Defense, key 9. Just behind each wall, inside (user 23/12/2026: "if
; something breaks the wall, the mine kills it, that leaves the time to place the wall
; again"; outside from 19 to 23/12). The walls far from the path first, one mine per wall,
; then more per wall if some are left; in a Survival, not all of them (MinesToPlace).
; Square under the mine in hand: red = refused, the next point is tried.
global STADIUM_MINE_ON    := true
global STADIUM_MINE_KEY   := "9"
global R_MINE_COUNT       := [120, 338, 163, 368]   ; client: its "8/8" (73-87 orange pixels, none at "0/N")
global MINE_IN            := [42, 36, 50]           ; px from the wall's life line toward the base: the middle of the square (user 29/12/2026: not against the wall)...
global MINE_IN_MORE       := [42, 50, 60, 36]       ; ...the 2nd and 3rd ones...
global MINE_WALL_GAP      := 32        ; ...and px from the line of any wall at least: one on the line of the next wall, that wall could not be placed again ("A unit is standing in the way!", 29/12/2026 23:06)
global MINE_FREE          := 20        ; px from the towers, statues and cannons
global MINE_NO_CLICK      := [[300, 91, 500, 120], [0, 0, 215, 165], [576, 0, 800, 56]]   ; client: Yes / No, HP panel, top right buttons
global MINE_ALONG         := 26        ; px along the wall between two mines of the same wall
global MINE_PATH_MIN      := 70        ; px from the enemies' path at least
global MINE_TRIES         := 24        ; clicks at most
global MINE_TIME_MAX      := 45000     ; ms since the first wall (the vote countdown shows ~54 s then)
global mineShots          := 0
; Survival: the mines are spent with care (user 24/12/2026: "they are not infinite, so
; watch out for that"). One blows up a few times, then it is gone, and it never comes back
; on the card: 6 of the 7 whose wall had fallen were gone (captures). So they go where this
; map needs them, and some stay in hand:
;  - on the path, close to the base: the enemies only get there at the end of a match (those
;    of 22-24/12 were still there after 14 to 42 min), and that is where it is lost;
;  - behind the walls the farthest from the opening, on any map the ones that fall the most
;    (300 px from it or more: 41 of 270 walls fell, closer: 15 of 274);
;  - in hand: one goes behind a wall that is badly hurt (a whole one lasts 5 to 20 s under a
;    strong attack), or that has just fallen (MineWeakWalls);
;  - MINE_LATE_BEFORE waves before the usual end: nothing stays in hand any more.
global MINE_HELD          := 0.17      ; part of them that stays in hand (user 25/12/2026: "place more of them", 7 of 12 were left; was 0.45)...
global MINE_HELD_MAX      := 2         ; ...that many at most (was 4)
global MINE_PATH_PART     := 0.6       ; of the others, the part that goes on the path: own match (30 of 34 lost with no wall down)
global MINE_PATH_JOINED   := 0.35      ; ... another player's match (lost by a side whose wall fell)
global MINE_PATH_BEST     := 150       ; px from the core: they stop at about 140 px to shoot at the base, a mine blows up 24 px from them
global MINE_PATH_FAR      := 190       ; not farther: used up by the first waves
global MINE_UNIT_GAP      := 12        ; px from our units (a click on one of them opens it)
global MINE_LATE_BEFORE   := 10
global MINE_LATE_WAVE     := 30        ; that wave, as long as fewer than MINE_LATE_GAMES matches are known
global MINE_LATE_GAMES    := 5
global MINE_LATE_TIME     := 960000    ; ms after the vote: the same, when the wave is not read
global MINE_APART         := 20        ; px between two mines behind the walls (2nd ones of a corner)
global MINE_SHARED        := 35        ; px: the places of two walls of the same square (a corner) are 4 to 27 px apart: one mine does for both
global MINE_WEAK_TRIES    := 2         ; for a wall with no room behind it
global MINE_WEAK_REST     := 10000     ; ms: no mine left in hand, before the card is looked at again
global stadiumMines       := NewMines()      ; those of this match
global mineWeakNext       := 0
; The last figure of the card's "5/5" (3 other players), "7/7" (2), its orange pixels: 11 columns from
; x 144, 10 rows from y 352. "12/12" (alone, or 1 other player) starts left of x 127.
global MINE_SIGNS         := Map(5, "00011110000 00111111000 00111000000 00110000000 00011110000 00011111000 00011001100 00000001100 00000000000 00000000000"
                               , 7, "00011111000 01111111000 00111111000 00000011000 00000010000 00000110000 00000110000 00000100000 00000100000 00000000000")
global MINE_SIGN_APART    := 14        ; pixels that differ at most
; The cannon: 4th Defense, key 0, aimed at the path (user 18/12/2026). R turns
; it anticlockwise before the click. It starts up when the Stadium opens, and
; the game keeps the turn for the next cannon, even after a Replay (19/12
; 11:34 ended down; 11:50 counted from "up": 1 R = right, the next one up).
; So the direction is read on the screen, not counted.
global STADIUM_CANNON_ON  := true
global STADIUM_CANNON_KEY := "0"
global R_CANNON_COUNT     := [26, 386, 70, 416]     ; client: its "2/2" (67-92 orange pixels)
global CANNON_TURNS       := ["up", "left", "down", "right"]   ; each R: the next one
global CANNON_START       := "up"
global cannonAimed        := CANNON_START     ; where it looked last; used only when it can't be read
global CANNON_ZONE_LOOK   := 215       ; px around the mouse where its blue shooting zone is looked for
global CANNON_ZONE_STEP   := 5
global CANNON_ZONE_BLUE   := 25        ; green - red at least: the blue zone
global CANNON_ZONE_MIN    := 60        ; points of the zone seen at least
global CANNON_ZONE_WAIT   := 400       ; ms at most for the zone to show
global CANNON_R_MAX       := 8         ; R pressed at most for one cannon
global CANNON_TRIES       := 8
global CANNON_ON_PATH     := 12        ; px from the arrows at most: in the path (user 28/12/2026: "les 2 canons dans le path"), one behind the other, so that the way in stays open
global CANNON_ON_CLOSE    := 100       ; px from the circle's center, when 2 don't fit in the path farther than STATUE_DIST (decoys are accepted from 88)
global CANNON_ON_TRIES    := 3         ; spots in the path tried at most, then beside it
global CANNON_ON_EDGE     := 45        ; px from the outer line of the squares at least, in the path: closer the game refuses it (18-29/12/2026: 19 of 27 under 36 px, none of 76 above 42)
global CANNON_PATH_MIN    := 28        ; px from the path: beside it, not on it
global CANNON_PATH_MAX    := 110       ; and not farther: on the path's side of the circle
global CANNON_RANGE       := 220       ; px in front of it where the path is looked for
global CANNON_BEAM        := 24        ; px each side of its line
global CANNON_BEAM_FACING := 40        ; the same when it faces the enemies straight on (they walk along its line)
global CANNON_FACING_MIN  := 0.35      ; 1 = straight at where they come from, 0.7 = diagonal, 0 = sideways (not used)
global CANNON_BASE_SIDE   := 60        ; the base is never in front of it, this many px each side of its line (user 18/12: "not toward the base")
global CANNON_GAP         := 45        ; px from the other cannon, the towers and the statues
global CANNON_GAP_TIGHT   := 32        ; the same when there is no room for 2 cannons
; Zone not read: the turn is checked on the picture of the cannon held at the
; mouse: R again only when the cannon was seen there and did not move.
global CANNON_R_WAIT      := 180       ; ms after each R before the look
global CANNON_R_HOLD      := 50        ; ms R is held
global CANNON_HELD_WAIT   := 600       ; ms at most for the cannon to show at the mouse
global CANNON_MOVED       := 0.05      ; part of the pixels around the mouse that change: it showed up / it turned
global CANNON_R_TRIES     := 2         ; R pressed at most for one turn
global CANNON_LOOK        := 20        ; px around the mouse looked at
; All the cannons go in the path since 28/12/2026 (user). Against a bottom wall,
; shooting along it (19 to 28/12), only when no place is left by the path.
global WALL_CANNON_ON     := true
global cannonKept         := []        ; the 2 best spots for them, kept free by the towers
global WALL_CANNON_GAPS   := [0, 8, 18, 28]        ; px from the wall's line, the closest first: the game's squares are 22 px, 0 = the one against the wall (19/12: 10 left one empty)
global WALL_CANNON_LONG   := 205       ; px its zone reaches
global WALL_CANNON_MIN    := 60        ; px of wall in front of it at least
global WALL_CANNON_TRIES  := 6         ; clicks at most
global wallCannons        := []        ; [x, y] of those of this match
; The gummy balls (5th Defense card, the key after 0; user 19/12/2026): the
; ball goes straight and bounces between two walls or rocks; its launcher
; disappears. The band shown before the click goes both ways, from one wall to
; the other: pink when it bounces, yellow when they are too far (the ball is
; lost). Square under the launcher: light blue = allowed, red = refused.
; Placed across the enemies' path, far from the base: they shoot it from there, a
; ball that touches them only then is no use (user 29/12/2026). First on the path
; just before the way in, if the game shows it bounces there, else inside the walls.
global STADIUM_GUMMY_ON   := true
global STADIUM_GUMMY_KEY  := "vkBDsc00C"   ; "-" by its place on the keyboard, whatever the layout
global R_GUMMY_COUNT      := [73, 386, 117, 416]     ; client: its "3/3"
global GUMMY_MAX          := 3         ; balls placed at most
global GUMMY_TRIES        := 10        ; spots tried at most (refused, yellow band)
global GUMMY_WIDTH        := 14        ; px each side of its line: the band, where the ball touches the enemies
global GUMMY_PATH_MIN     := 22        ; px from the path, when there is room
global GUMMY_END          := 20        ; px from the wall or rock behind it
global GUMMY_TOP_DY       := 20        ; the top walls' line is drawn that much lower than the grid's
global GUMMY_LINE_GAP     := 28        ; px between two balls' lines going the same way...
global GUMMY_LINE_TIGHT   := 14        ; ...when the other lines only meet the path close to the base
global GUMMY_CORE         := 50        ; px each side of the circle's center: no ball through the base
global GUMMY_BASE         := 140       ; px from the core: the path closer than that counts for almost nothing (as GUM_BASE, Gums.ahk)...
global GUMMY_DEEP         := 100       ; ...and up to 3 times more, that many px farther
global GUMMY_OUT          := [170, 270]     ; px from the core: where a ball is tried before the way in, outside the walls (a corner left outside too)
global GUMMY_OUT_FIRST    := 235       ; ...the closest to that first: the decoy of the way in is accepted there
global GUMMY_LAUNCHER_GAP := 24        ; px from another defense: its launcher disappears
global GUMMY_OUT_BOTTOM   := 485       ; y: the units' bar is under it
global GUMMY_OUT_TRIES    := 3         ; ...tries at most in a match
global GUMMY_OUT_FAILS    := 9         ; ...refused that many times in a row: not tried any more until the macro restarts
global gummyOutFails      := 0
global GUMMY_BAND_PART    := 0.5       ; part of the band seen on one side: read for sure
global GUMMY_WAIT         := 400       ; ms at most for its band to show
global gummyShots         := 0
global CANNON_TURN_SHOTS  := 6       ; pictures "StadiumCannonTurn" (before the click) since the macro started
global cannonTurnShots    := 0
global defenseSpots       := []        ; towers, statues and cannons clicked in this match
global stadiumRocks       := Map()     ; ring squares read as rocks (WallRing): "i,j"
; A cross, not a square (Survival, user 26/12/2026, with a drawing: "do the corners toward the
; inside"; Climb and Fight too since 27/12/2026, user: "oui, mets la croix"). The 4 corner squares stay outside, closed by their 2 sides on the base's side: as many
; walls at most, closer to the base, and fewer next to a rock. The game takes them there (more than
; 300 placed so in the log, the top left most of all).
global WALL_CROSS_ON      := true
global stadiumOut         := Map()     ; corner squares left outside in this match: "i,j"
global stadiumRing        := []        ; the sides walled in this match (WallRing)
global wallLater          := []        ; sides under the vote box to wall once it is gone
global wallCover          := Map()     ; sides refused with "Can't place a wall flat against cover!" in this match: never clicked again
global WALL_COVER_ZONE    := [150, 330, 650, 500] ; client zone of the red messages at the bottom middle
; Pictures of the walls in Debug, even with DEBUG_CAPTURES off (user 17/12:
; "remettre les captures murs"): start, end of the placement, a repair that
; failed, a wall given up (a few per match)
global STADIUM_WALL_CAPTURES := true
; Wall counter ("x10" of the walls' card, Defenses panel): goes down by one
; for each wall placed, whatever the wall's skin (gold, diamond, plain; user
; 17/12: "il y a des gens qui n'ont ni le diamant ni le golden"). It does
; not go up when a wall breaks (user). Read as the mask of its orange digits:
; the same number = the same mask (0 px apart on 9 captures), another number
; = 26 px apart or more.
global R_WALL_COUNT       := [26, 338, 70, 368]   ; client
global WALL_COUNT_CHANGED := 12        ; mask pixels apart = the number changed
global WALL_COUNT_MIN     := 10        ; orange pixels at least (else the panel is covered: unknown)
global WALL_COUNT_WAIT    := 100       ; ms after the Q before the counter is read (the card no longer selected)
; The number itself (columns 17-32, rows 14-24 of that mask; pictures of 14 to 28/12/2026)
global WALL_COUNT_SIGNS := Map(1, "0000000000000110 0000000000001110 0000000000001110 0000000000011110 0000000010000110 0001000110000011 0001111100000011 0000111100000011 0000011100000010 0000011110000000 0000000000000000"
    , 2, "0000000000110000 0000000001111100 0000000011100110 0000000011000110 0000000011000010 0000010000000110 1100110000000100 1111100000011000 0111100000011000 0011110000000000 0010000000000000"
    , 3, "0000000000111000 0000000001111110 0000000011100110 0000000001000110 0000000000001110 0000010000001110 1100110000000011 1111100000000001 0111100000000000 0011110000000000 0010000000000000"
    , 4, "0000000000000100 0000000001000110 0000000001100110 0000000001100110 0000000001000010 0000010001000010 1100110001111111 1111100001111111 0111100000000010 0011110000000000 0010000000000000"
    , 5, "0000000000111100 0000000001111100 0000000001110000 0000000001100000 0000000000111100 0000011000111110 0110011000110011 0011110000000011 0001110000000000 0001111000000000 0001000000000000"
    , 6, "0000000000001100 0000000000111100 0000000001110000 0000000001100000 0000000001100000 0000010001111100 1100110001110110 1111100001100010 0111100001100010 0011110000000000 0010000000000000"
    , 7, "0000000000111100 0000000011111110 0000000011101110 0000000000001100 0000000000001100 0000010000001000 1100110000011000 1111100000011000 0111100000010000 0011110000000000 0010000000000000"
    , 8, "0000000000110000 0000000001111100 0000000011100110 0000000011000110 0000000001111110 0000010001111110 1100110001100010 1111100001000011 0111100001100010 0011110000000000 0010000000000000"
    , 9, "0000000000110000 0000000001111100 0000000011100110 0000000011000110 0000000011001110 0000010001111110 1100110000000110 1111100000000110 0111100000000100 0011110000000000 0010000000000000")
global WALL_FIX_SHOTS     := 2         ; pictures of failed repairs per match
global WALL_IDLE_LOG      := 3000      ; ms: walls not looked at for longer than this = a line in the log (why)
global wallFixShots       := 0
global wallLastLook       := 0         ; A_TickCount of the last look at the walls
global wallIdleLogged     := 0
global WALL_LATER_TRIES   := 2
global STATUE_PATH_MAX    := 220       ; px from the circle's center: arrow points farther are not used for statues
global WALL_COMES_IN_MIN  := 8         ; arrow points 14-40 px out AND 14-40 px in of a side: an arrow comes in by it (way in choice)
global WALL_OPEN_ARROWS   := 20        ; arrow points behind the UI sides to call them a way in
global WALL_TIME_MAX      := 38000     ; ms for all the walls (the vote countdown shows ~50 s when they start)
global WALL_RING_SETTLE   := 600       ; ms after a ring click (only the bricks are read, not the arrows)
global WALL_OUTLINE_BAND_H := [-8, 22]  ; px around a horizontal side where a rock outline is looked for (+ = lower)
global WALL_OUTLINE_BAND_V := [-10, 16] ; px around a vertical side (+ = right)
global WALL_OUTLINE_PART  := 0.4       ; part of a side with a rock outline on it = already closed (0.5 missed the top-right rock 17/12 10:22: 42 %, the rock hides its outline; floor sides read < 20 %)
global WALL_OUTLINE_SURE  := 0.75      ; under this the outline may be a piece of the next rock's (18/12 23:45: 41 %, the top right called closed, a 2nd way in): a wall is clicked there too, the game refuses it on a rock
global SECOND_WAY_NEAR    := 30        ; px from a side with no wall to the arrow of a 2nd way in
global SECOND_WAY_POINTS  := 6         ; arrow points that close at least
global SECOND_WAY_TRIES   := 3         ; sides closed at most after the ring (0.5 s each)
global SECOND_WAY_WAIT    := 500       ; ms for the arrows to change after a wall
global WALL_OUTLINE_SEEN  := 0.6      ; an arrow crosses the side and less than this part of it can be read (the arrows hide the rest): no outline, a way in
global WALL_CORE_DEFAULT  := [397, 311]  ; core (client) when the red lines are not seen (capture 12:16, player in the middle)
global WALL_CELL_DEFAULT  := [90, 89]    ; square size (client px) at the macro's zoom
global WALL_DISK_MIN      := 150       ; core disk pixels read (1 in 4) to trust it
global WALL_DISK_DY       := -3        ; the disk's center is 3 px under the crossing of the red lines (12:15 captures)
global WALL_STEP          := 2         ; px between two pixels read for the arrows
global WALL_LINK          := 10        ; pink pixels up to this many steps apart = same path
global WALL_PLAY_AREA     := [5, 42, 795, 505]   ; client zone read for the arrows
; UI over the arena (client): stats, left panels, vote box (not its texts, a click goes
; through them), level info, minimap
global WALL_UI_ZONES := [[0, 0, 215, 165], [0, 165, 172, 560], [298, 25, 502, 127],
                         [632, 140, 800, 432], [640, 438, 800, 600], [0, 505, 800, 600], [0, 0, 800, 40]]
global WALL_RED_MARGIN    := 8         ; px around the red squares not read (their lines, the core)
global WALL_ENTRY_NEAR    := 24        ; a path this close to the red squares comes in
global WALL_PATH_MIN      := 12        ; pixels read: smaller pink spots are not a path
global WALL_LINE_NEAR     := 4         ; px: a path pixel this close to a side's line is on it
global WALL_CROSS_MIN     := 2         ; path pixels on a side to say the path crosses it
global WALL_ALONG_MAX     := 0.5       ; more of the side covered = the path runs along it (a wall there would not cut it)
global WALL_HOVER_DEEP    := 16        ; px in the square: a top side under the vote box, the mouse below the box (the "Starts in" text lets the click through, user 17/12)
global WALL_HOVER_IN      := 4         ; mouse on the side's line (user, 14/12: click the line itself), 4 px in the square closer to the core
global WALL_BRICK_MIN     := 40        ; (not used since 14/12 15:10: the bricks' colour depends on the wall) more brick pixels than before on the side = wall placed
global WALL_SEEN_MIN      := 60        ; (not used) brick pixels on a side clicked = a wall there (followed during the match)
global WALL_VIEW_MID      := [400, 300]  ; middle of the view (the player): walls lean away from it
; not read for bricks: the vote box and its texts, the money text, the unit bar
global WALL_BRICK_SKIP    := [[295, 25, 505, 185], [330, 484, 480, 512], [0, 508, 800, 600]]
global WALL_KEY_WAIT      := 150       ; after the key 7
global WALL_QUICK_KEY_WAIT   := 90     ; ring (fast): after the key 7 (units: 50 ms)
global WALL_QUICK_CLICK_WAIT := 60     ; ring: after the click, after the Q
global WALL_QUICK_SETTLE     := 500    ; ring: before the look at all the walls
global WALL_ARROW_LOOP    := false     ; after the ring, close the ways in still seen one by one (slow: off, user 14/12 14:10)
global WALL_SETTLE_MS     := 900       ; after a click: wall built, arrows moved
global WALL_SAME_ENTRY    := 30        ; px: same way in
; During the match (user, 14/12/2026): zombies can break the walls, a broken
; wall is placed again (StadiumWallTick, called by CheckScheduledTasks)
global WALL_CHECK_EVERY   := 700       ; ms between two looks at the walls
global WALL_LINE_SEARCH   := 8         ; px around the place of a wall's life line
global WALL_LINE_ON       := 0.55      ; part of the side with a life line: a wall there
global WALL_LINE_OFF      := 0.25      ; under this: no wall (broken)
global WALL_LINE_SKIP     := [[0, 508, 800, 600]]   ; the unit bar
; Top sides, under the game's texts (client zone): the orange "+N" (pumpkins of
; the run, always on screen in Survival), "High-Score / Score", the red banners
; ("WARNING: Auto Send Hordes...") sit on their life line. Only green counts
; there, and the columns under a text are left out: a hidden line is neither a
; wall (17/12 22:49: the orange "+1154" read as a hurt wall, a hole) nor a
; broken one (18/12: a standing wall clicked 5 times, "There is already a wall
; there!", then given up for the match, 30 times out of 30 on the top left one).
; Fewer columns than WALL_TEXT_READ_MIN left: can't tell (-1). Captures of
; 17-18/12: a standing wall is green on all its columns left (14 of 14, 36 of 36).
global WALL_TEXT_ZONE     := [125, 95, 680, 165]
global WALL_TEXT_READ_MIN := 10
global WALL_BLIND_EVERY   := 30000     ; ms: a top wall not readable for that long is clicked (standing: the game says so, nothing is lost)
global WALL_FIX_REST      := 30000     ; ms: after WALL_FIX_TRIES failed repairs, before the next ones (was: given up for the match)
; A wall that can't be told for sure (user 19/12/2026 11:11: 2 walls broken at
; once, one placed again; the other read 0.30 for minutes: the red HP bars of
; the enemies in the hole, "can't tell", so nothing was done). A standing wall
; keeps some green on its line: nearly none = clicked soon, else much later
; (standing: the game says "There is already a wall there!", nothing is lost).
global WALL_GREEN_MIN     := 0.12      ; part of the side green at least
global WALL_UNSURE_WAIT   := 1500      ; ms read that way with no green
global WALL_UNSURE_PAIR   := 500       ; the same just after another wall was placed again: they often break together
global WALL_PAIR_TIME     := 15000     ; ms after that repair
global WALL_UNSURE_SLOW   := 15000     ; ms with some green
global WALL_UNSURE_REST   := 15000     ; ms before that wall is clicked again when it was standing (x2, x3, x4 after)
global WALL_RED_WHOLE     := 0.75      ; a red line this long is a nearly dead wall, not enemies' bars: standing
global wallFixedAt        := 0         ; A_TickCount of the last wall really placed again
; "A wall has fallen!" (user 19/12/2026: several can fall at once, look at
; more than one): for a while after it, looks close together, one look is
; enough to call a wall broken, the unsure ones are clicked at once.
global WALL_ALERT_TIME    := 8000      ; ms after the text
global WALL_ALERT_EVERY   := 300       ; ms between two looks in that time
global wallAlertAt        := 0
; "There is already a wall there!" on a click: that wall stands, kept in
; memory until the next "A wall has fallen!" (user 19/12/2026). The text can be
; missed (hidden, macro busy): forgotten after WALL_MEMORY_TIMES anyway.
; Found standing again and again (a line that can't be read: effects, texts):
; kept in memory longer. Log of 19-22/12/2026 (397 matches): 3136 clicks after
; the 90 s for 37 real repairs; with these times 1758 clicks, 9 of these
; repairs later, by 53 s on average.
global WALL_MEMORY_TIMES  := [90000, 150000, 150000, 240000]    ; by times found standing in a row
; The other way round: a wall kept in memory whose line was well seen since,
; and is gone for a while: clicked at once, not at the end of the memory (these
; repairs came 93-97 s after). One false alarm: not again for that wall.
global WALL_CLEAR_LINE    := 0.8       ; its line that long and green ...
global WALL_CLEAR_READS   := 3         ; ... this many looks: a wall that can be read
global WALL_GONE_TIME     := 5000      ; ms read broken in a row
global WALL_GONE_FROM     := 20000     ; ms since it was found standing, at least
; A part of a wall's line is often hidden for the whole match: a farm or a unit
; in front of it, a rock, the texts on the left (22-23/12/2026, 134 matches:
; 2600 clicks on standing walls for 160 real repairs, the same 5 or 6 walls each
; time). Once the game has said that a wall stands, the part of its line that
; can be seen is learnt (WallLearnLook): the wall is then read on that part
; only, and seen broken at once. Nothing to see: no more clicks for its reading,
; only on "A wall has fallen!", and one now and then.
global WALL_LEARN_LOOKS   := 6         ; looks at a wall that stands
global WALL_LEARN_TIME    := 20000     ; ms after the game's answer at most (it can fall later)
global WALL_LEARN_COLS    := 8         ; columns of its line seen at least (1 px in 2, ~37 for a wall)
global WALL_LEARN_READ    := 5         ; of these, readable at a look at least (a text can pass over them)
global WALL_HIDDEN_TIMES  := 2         ; nothing seen that many times: a hidden wall
global WALL_HIDDEN_EVERY  := 240000    ; ms between two clicks on a hidden wall (standing: nothing is lost)
global WALL_MOUSE_WAIT    := 80        ; ms for the game to draw a wall again once the mouse is off it
; Hurt walls. The line of a wall does not get shorter with its life, its colour changes: green,
; yellow at half, orange, red. A click on it: "Wall repaired!", its whole life back, for the price
; of a new wall. Not done (user 25/12/2026: "avoid repairing the walls, you lose money for nothing.
; Only when they break"; repaired just before they broke on 24/12): the hurt ones are kept in
; memory (w.low), and when a wall falls they are looked at first, the most hurt one before all.
global WALL_HURT_PART     := 0.5       ; looked at more closely from that life on (yellow)
global WALL_HURT_LOOKS    := 2         ; looks that say so in a row
global WALL_HURT_APART    := 200       ; ms between two of them at least
global WALL_HURT_KEEP     := 6000      ; ms: an older look does not count
global WALL_HURT_CHECK    := 3000      ; ms: a hurt one no longer seen, with no "A wall has fallen!", is clicked after that only: an attack over it, the click would be paid
global WALL_YEN_TIMES     := 4         ; a missing wall is bought with that many times its price in yen at least
global WALL_LIFE_RED      := 0.05      ; under this the line is red, as the enemies' bars
global WALL_LIFE_SAME     := 0.12      ; the columns of a line tell the same life, this far apart at most
global WALL_YEN_TOP       := 490       ; from this row on, a yellow pixel is one of the yen number's (bottom walls)

; Unit panel open (client): the walls behind it are not looked at, the others are
global WALL_PANEL_ZONE    := [0, 172, 372, 432]
global WALL_PANEL_EVERY   := 400       ; ms between two looks with the panel open
global wallPanelNext      := 0
global WALL_STOOD_MAX     := 4       ; a wall found standing again and again waits up to this many times WALL_STOOD_WAIT
global WALL_STOOD_WAIT    := 8000      ; ms: a wall read broken but standing (the counter did not move): not clicked again before (unless "A wall has fallen!")
global WALL_WEAK_LINE     := 0.8       ; "A wall has fallen!" and none read broken: walls read under this are clicked again, weakest first
global WALL_WEAK_TRIES    := 3
global WALL_NOTICE_ON     := true      ; the yellow "A wall has fallen!" text (a picture of it since 17/12; the old yellow pixel count read the money and the tips)
global WALL_BROKEN_PART   := 0.35      ; (not used) bricks left under this part of the wall's own = broken
global WALL_CONFIRM_MS    := 250       ; a wall read broken once: looked at again this soon (was the next look, 2 s later)
global WALL_REPAIR_SETTLE := 450       ; ms after a repair click before its life line is read
global WALL_BROKEN_READS  := 2         ; looks in a row (an enemy standing on it hides bricks too)
global WALL_FIX_RETRY     := 3000      ; ms before trying again a wall not placed again
global WALL_FIX_TRIES     := 5         ; then that wall is given up (no wall left?)
global WALL_FIX_MARGIN    := 1000      ; ms: no wall clicks this close to a Buffer / Rukia click (a wall takes ~1.5 s; 5 s let few looks through)

; Another player's Survival (stadiumJoins, user 20/12/2026: "if you join
; someone you place no walls, only if after 30 s there are still several
; paths"): they close the ways in, the macro waits for one path to be left.
global GUEST_WALL_WAIT := 30000        ; ms at most with several paths, then the walls as usual
global PARTY_WALL_WAIT := 15000        ; guest of a party: its host is done sooner (27/12/2026: after 30 s the vote was nearly over)...
global PARTY_WALL_STILL := 7000        ; ... and for good when the paths have not changed for this long
global GUEST_LOOK_WAIT := 1000         ; ms between two looks at the paths
global GUEST_ONE_READS := 3            ; looks in a row with one path: the others are closed
global GUEST_ALONE_READS := 2          ; looks in a row with "0/1" in the vote box: nobody to wait for (user 25/12/2026)
global GUEST_CORE_BAND := [58, 108]    ; px from the core where the arrows are counted: they all end there (20/12: 2 to 4 before the walls, 1 after)
global GUEST_ARROW_MIN := 30           ; arrow pixels in 15 degrees at least (an arrow: 40-120, units and circles: up to 20)
; Their life bars and characters hide part of the core (20/12 15:04: read at
; 383,310): out of where it always is (1000 matches), its usual place.
global GUEST_CORE_X    := [387, 403]
global GUEST_CORE_Y    := [290, 307]
global GUEST_CORE      := [396, 298]
; Mines on the enemies' path, in the player's own Survival too since 24/12/2026
global PATH_MINE_GAP  := 30            ; px between two of them
global PATH_MINE_CLOSE := 20          ; ...those in between
global PATH_MINE_FROM := 120           ; px from the core at least
global PATH_MINE_LINE := 200           ; px from the core: a hidden arrow is followed that far, straight
global PATH_MINE_FREE := 20            ; px from the towers, statues and cannons
global PATH_MINE_SIDE := [0, 30, -30, 14, -14]  ; px beside the path: on it first, then each side, then between them (a narrow way in)
global PATH_MINE_WALL := 28            ; px from the line of any wall
global PATH_MINE_ARROW := 45           ; arrow points at least (fewer: a unit's circle)
global GUEST_TURNED    := 45           ; degrees: the path comes from another side since the first look
; One path left: our own row of walls behind theirs, all around but on the
; path, placed again when it breaks (user 20/12/2026). 6 walls only there (12
; alone): the rocks close the rest, the squares that cost too many walls are
; left out of it.
global GUEST_ROW_ON    := true
global GUEST_ROW_WALLS := 6
global GUEST_ROW_ROUNDS := 4           ; plans at most: the sides of the ring first, then again with the walls really left, then around the sides refused
global GUEST_ROW_REFUSED := 3          ; a side refused twice counts as that many walls: another way round if there is one
global GUEST_ROW_CROSS := 3            ; arrow points on both sides of a side: the path may go through it, no wall
global GUEST_ROW_NEAR  := 40           ; degrees each side of the path with no wall, when it is not seen crossing a side
global stadiumWalls    := []           ; walls placed in this match (sides, with their brick counts)
global stadiumWallGrid := 0
global stadiumOtherWalls := []         ; another player's match: their walls, seen during the vote
global wallNextCheck   := 0
global wallBusy        := false
global wallNoticeNext  := 0
global wallNoticeShots := 0
global WALL_NOTICE_EVERY := 350        ; ms between two looks for the yellow "wall broken" text
global WALL_NOTICE_ZONE  := [100, 380, 700, 520]   ; client: where "A wall has fallen!" is looked for (seen at 169-324 x 461-478)
global WALL_NOTICE_TOL   := 0.15
global WALL_NOTICE_HOLD  := 4000      ; ms the same text is not counted again once seen
global WALL_NOTICE_MIN   := 40         ; yellow pixels read (1 in 4) to call it a text
global stadiumCore     := 0            ; [x, y] of the circle (disk center) seen at the start of the match
global stadiumWayIn    := 0            ; [x, y] where the enemies come in (the opening left by the walls): the units go there (Placement.ahk)

; End of the match (end screen, lobby, MatchOver): no more wall checks
ForgetStadiumWalls() {
    global stadiumWalls := [], wallBusy := false, stadiumCore := 0, stadiumWayIn := 0, wallLater := [], wallToBuy := [], defenseWatch := 0
    global wallVoteGone := false, wallCover := Map(), stadiumFarWalls := [], wallOpenSides := [], wallNewWay := 0
}

; Number of "Can't place a wall flat against cover!" on screen (red, bottom
; middle, stacked upwards, the newest at the bottom: 17/12 10:50). One more
; after a click = that click was refused: the side lies against a rock
; (user 17/12: "c'est un cover, tu peux pas mettre de wall et tu pourras
; sans doute jamais le faire"; 10:50: a top wall clicked 5 times on it).
CoverMessages() {
    z := WALL_COVER_ZONE, sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ok := FindText(&fx, &fy, z[1] + sx, z[2] + sy, z[3] + sx, z[4] + sy, 0.15, 0.15, WallCoverText, 1, 1)
    return ok ? ok.Length : 0
}

; The game's answers to a click with a wall in hand, on screen now, same place
; (one look for the three): cover = refused against a rock, already = "There is
; already a wall there!", repaired = "Wall repaired!" (green; a click on a wall
; that was hurt but stands gives it its life back for yen: 23/12/2026, taken for
; a failed click until then, the wall no longer followed)
WallAnswers() {
    z := WALL_COVER_ZONE, sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    n := { cover: 0, already: 0, repaired: 0 }
    ok := FindText(&fx, &fy, z[1] + sx, z[2] + sy, z[3] + sx, z[4] + sy, 0.15, 0.15, WallCoverText . WallAlreadyText . WallRepairedText, 1, 1)
    if !ok
        return n
    for f in ok {
        if (f.id = "CoverText")
            n.cover++
        else if (f.id = "WallAlreadyText")
            n.already++
        else
            n.repaired++
    }
    return n
}

; A side refused against a rock: kept for the match, never clicked again
WallIsCover(e) {
    wallCover[e.key] := true
    WallLog("side " e.key " at " e.x "," e.y ": " Chr(34) "Can't place a wall flat against cover!" Chr(34) " (a rock there): never tried again in this match")
}

; Places the walls (vote time of a Heaven's Stadium match). Returns the walls placed.
PlaceStadiumWalls() {
    global stadiumWalls := [], stadiumWallGrid, wallNextCheck, stadiumCore := 0, wallNoticeShots := 0, stadiumWayIn := 0, stadiumDeepSpot := 0, decoysDone := false, statuesFront := 0, statueNear := 0, wallLater := [], defenseSpots := [], stadiumRocks := Map(), stadiumOut := Map(), stadiumRing := []
    global wallToBuy := [], stadiumUnitsPlaced := false, wallBuyNext := 0, wallBuyOther := false, defenseWatch := 0, wallPriceNow := 0, wallPriceSeen := 0, wallKeepTold := 0, keepBlindShots := 0
    global stadiumMines := NewMines(), mineWeakNext := 0, stadiumOtherWalls := []
    global stadiumFarWalls := [], wallOpenSides := [], wallNewWay := 0
    global wallCannons := [], wallFixShots := 0, wallLastLook := 0, wallIdleLogged := 0, wallAlertAt := 0, wallFixedAt := 0, wallPanelNext := 0, stadiumPathsKept := 0
    ClosePlayerProfile()          ; opened by the clicks on the middle, where the other player stands: over the right side
    SaveDebugCapture("StadiumWallsStart", , STADIUM_WALL_CAPTURES)      ; the arrows before any wall (Debug folder)
    g := FindWallGrid()
    if (stadiumJoins && (g.cx < GUEST_CORE_X[1] || g.cx > GUEST_CORE_X[2] || g.cy < GUEST_CORE_Y[1] || g.cy > GUEST_CORE_Y[2])) {
        WallLog("core read at " g.cx "," g.cy " (players over it): its usual place")
        g.cx := GUEST_CORE[1], g.cy := GUEST_CORE[2], g.found := "usual place"
    }
    if (g.found != "")                         ; the circle: center of the units' octagon (Placement.ahk)
        stadiumCore := [g.cx, g.cy - WALL_DISK_DY]
    if !STADIUM_WALLS_ON
        return 0
    stadiumWallGrid := g, wallNextCheck := A_TickCount + WALL_CHECK_EVERY
    WallLog("core " g.cx "," g.cy ", squares " g.cw "x" g.ch " (" (g.found != "" ? "found by the " g.found : "core not seen, middle of the screen") ")")
    ; another player's match: their walls, ours only if several paths stay
    guest := stadiumJoins && GuestWaitOnePath(g)       ; (false too when everybody left: our walls, at once)
    st := { placed: 0, tries: 0, tried: Map(), edges: Map(), start: A_TickCount }
    openAt := guest ? GuestRing(g, st) : WallRing(g, st)
    if st.HasOwnProp("elbow")
        openAt := ElbowCheck(g, st, openAt)
    ownRow := guest ? GuestRow(g, st, &openAt) : []
    if (WALL_ARROW_LOOP && !guest) {
        WallArrowLoop(g, st, openAt)
        FollowSeenWalls(g, st)
    }
    paths := 0
    stadiumWayIn := FindWayIn(g, openAt, &paths)
    if (!guest && CloseSecondWays(g, st, openAt, paths))
        stadiumWayIn := FindWayIn(g, openAt, &paths)
    if !guest {
        FillCross(g, st, openAt, paths)
        if IsObject(w := OpenBaseAgain(g, st, openAt))
            openAt := [w.x, w.y], stadiumWayIn := FindWayIn(g, openAt, &paths)
    }
    WallLog("way in (units and statues there): " stadiumWayIn[1] "," stadiumWayIn[2])
    DeepSpotLook(g)
    ; the towers first: their "placed all" message can't be the statues' one
    KeepCannonSpot(g, stadiumWayIn, openAt, paths)
    if STADIUM_TOWER_ON
        PlaceStadiumTowers(g, stadiumWayIn, paths)
    if STADIUM_STATUE_ON
        PlaceStadiumStatue(g, stadiumWayIn, paths, openAt)
    if (STADIUM_CANNON_ON && A_TickCount - st.start < WALL_TIME_MAX)
        PlaceStadiumCannons(g, stadiumWayIn, openAt, paths)
    if (STADIUM_GUMMY_ON && A_TickCount - st.start < WALL_TIME_MAX)
        PlaceStadiumGummies(g, stadiumWayIn, openAt, paths)
    if guest                                  ; they go on placing walls: the path can have changed (20/12 15:04)
        openAt := GuestLookAgain(g, st, openAt, &paths)
    if (STADIUM_MINE_ON && A_TickCount - st.start < WALL_TIME_MAX)
        PlaceStadiumMines(g, openAt, paths, st.start)
    SendGameKey("q")              ; nothing left in hand (user 14/12: a wall still selected, the units' clicks failed)
    DeepSpotLook(g)
    if st.HasOwnProp("few")
        FindFarWalls(g)
    path := SaveDebugCapture("StadiumWalls", , STADIUM_WALL_CAPTURES)
    WallLog(st.placed " wall(s) placed, " st.tries " tries, " Round((A_TickCount - st.start) / 1000) " s"
        . (path != "" ? " (capture: " path ")" : ""))
    wallLastLook := A_TickCount               ; the walls were just looked at
    stadiumOtherWalls := []
    if guest {                                ; the other players' walls: they place them again themselves
        stadiumOtherWalls := stadiumWalls.Clone()
        stadiumWalls := GuestRowKept(g, ownRow, paths, st, openAt)
    }
    stadiumMines.since := A_TickCount
    DefenseWatchStart(openAt, paths)          ; Survival: the mines in hand; another player's match: the defenses left, placed later
    return st.placed
}

; ==============================================================================
; Defenses placed again in another player's match (user 21/12/2026: "if
; everybody leaves a lobby you joined, you can place again the traps you
; couldn't"). After the vote, the Defense cards are read every
; DEFENSE_LOOK_EVERY (unit panel closed):
;  - a card back from 0 (its count orange again): placed at once;
;  - a card never emptied (spots refused: the others' walls, statues...):
;    tried again every DEFENSE_RETRY_EVERY, DEFENSE_RETRIES times at most
;    (a card back from 0 starts them again).
; One card at a time: the upgrades and the Buffer / Rukia clicks go on between
; two cards (22/12/2026 07:18: the 5 cards in a row took 30 s).
; Statues' card: 68-77 orange pixels at "2/2", none at "0/2" (80 captures 21/12).
; The mines, in the player's own Survival too: some stay in hand (MinesToPlace), so what
; counts is how many should be on the ground.
; ==============================================================================
global DEFENSE_REFILL_ON   := true
global DEFENSE_LOOK_EVERY  := 15000     ; ms
global DEFENSE_RETRY_EVERY := 90000     ; ms
global DEFENSE_RETRIES     := 3
global DEFENSE_MINE_TIME   := 6000      ; ms of mine clicks at most each time
global DEFENSE_NEXT_CARD   := 1500      ; ms: the next card, after one was placed
global DEFENSE_CLICK_ROOM  := 7000      ; ms: no card placed with a Buffer / Rukia click due this soon
global R_STATUE_COUNT      := [73, 338, 117, 368]   ; client: the 2nd card's "2/2"
global defenseWatch        := 0         ; Map card -> {left (DefenseWanted), back, tries, lastTry}; 0 = not watched
global defenseNext         := 0
global stadiumOpenAt       := 0         ; the opening and the paths of the vote (PlaceStadiumWalls)
global stadiumPathsKept    := 0

DefenseCards() => [["statues", R_STATUE_COUNT], ["mines", R_MINE_COUNT], ["cannon", R_CANNON_COUNT], ["gummy balls", R_GUMMY_COUNT], ["towers", R_TOWER_COUNT]]
DefenseLookDue() => IsObject(defenseWatch) && A_TickCount >= defenseNext

DefenseWatchStart(openAt, paths) {
    global defenseWatch := 0, defenseNext, stadiumOpenAt := openAt, stadiumPathsKept := paths
    if (!DEFENSE_REFILL_ON || !StadiumPlaysSurvival())
        return
    defenseWatch := Map()
    for c in DefenseCards()             ; all of them, even alone: a player may still join before the start (26/12/2026 23:50: "Item has no value")
        defenseWatch[c[1]] := { left: DefenseWanted(c), back: false, tries: 0, lastTry: A_TickCount }
    defenseNext := A_TickCount + DEFENSE_LOOK_EVERY
}

; The defenses are shared between the players of a match: some come back when one leaves
DefensesShared() => stadiumJoins || votePlayersMost > 1

; Right after the start. The share of the players who left during the vote only comes now
; (25/12/2026 23:11, "0/1" in the vote box, the cards still for 4: 6 walls, 2 decoys, 7 mines,
; 1 cannon, 2 gummy balls and 1 tower more at the start, the 6 walls never placed). There is
; little time (user 25/12): the walls first, then the decoys, then the units; the other cards
; once the units are placed (StadiumDefenseTick).
global START_CARDS_WAIT := 2000       ; ms for the cards to go up, when the vote box said "alone"
global START_CARDS_LOOK := 500        ; ms otherwise
global DEFENSE_UNITS_MAX := 240000    ; ms: the units are taking too long, the other cards all the same
global stadiumStartAt   := 0          ; tick of the start
StadiumDefensesAtStart() {
    global stadiumStartAt := A_TickCount, wallBusy, wallVoteGone, decoysDone, defenseNext
    if (!IsObject(defenseWatch) || !DefensesShared() || !IsObject(stadiumWallGrid) || !IsObject(stadiumWayIn) || VoteBoxSeen())
        return
    wallVoteGone := true, wallBusy := true
    try {
        CloseDefensePanel()
        w := defenseWatch["statues"], open := OpenSidesNow(), left := false, hand := false
        loop {
            hand := open.Length && WallCardLevel()
            left := DefenseLeft(R_STATUE_COUNT) && (!w.left || votePlayers = 1)
            if ((hand || !open.Length) && left)
                break
            Sleep(150)
        } until (A_TickCount - stadiumStartAt >= (votePlayers = 1 ? START_CARDS_WAIT : START_CARDS_LOOK))
        if hand
            PlaceOpenSides(open)
        if left {
            WallLog("start of the match: decoys on their card, placed before the units")
            decoysDone := false, PlaceStadiumStatue(stadiumWallGrid, stadiumWayIn, stadiumPathsKept, stadiumOpenAt)
            SendGameKey("q")
            Sleep(WALL_QUICK_CLICK_WAIT)
            w.left := DefenseWanted(["statues", R_STATUE_COUNT]), w.lastTry := A_TickCount
        }
        defenseNext := A_TickCount + DEFENSE_LOOK_EVERY
    } finally
        wallBusy := false
}

; The sides still open with no wall in hand at the vote, and the walls of the other players that
; went away with them. Never the opening.
OpenSidesNow() {
    list := [], keys := Map(), o := stadiumOpenAt
    for from in [wallToBuy, stadiumOtherWalls]
        for e in from
            if !(keys.Has(e.key) || !e.HasOwnProp("hx") || wallCover.Has(e.key) || SideOfAny(stadiumWalls, e.key) || SideOfAny(wallLater, e.key)
                || (IsObject(o) && Abs(e.x - o[1]) + Abs(e.y - o[2]) <= 30)) {
                keys[e.key] := true, there := WallThere(stadiumWallGrid, e)
                if (from == wallToBuy ? there != 1 : there = 0)      ; theirs: only when it is sure
                    list.Push(e)
            }
    return list
}

; Walls in hand on these sides, as long as there are some. The sides left stay in wallToBuy
PlaceOpenSides(open) {
    global wallToBuy
    keep := [], n := 0
    WallLog("start of the match: walls in hand again, " open.Length " side(s) still open")
    for e in open {
        e.why := "start"
        if !e.HasOwnProp("buyTries")
            e.buyTries := 0
        looks := 0
        while (!(hand := WallCardLevel()) && ++looks < 4)          ; (the red alert goes over the card)
            Sleep(100)
        if !hand {
            keep.Push(e)
            continue
        }
        WallLog("side " e.key " at " e.x "," e.y ": wall")
        if TryStadiumWall(stadiumWallGrid, e, WALL_RING_SETTLE) {
            e.broken := 0, e.fails := 0, e.nextTry := 0, n++
            stadiumWalls.Push(e)
            WallLog("   wall placed (life line " e.line ")")
        } else if !wallCover.Has(e.key)
            keep.Push(e)
    }
    wallToBuy := keep
    AddToLog("Heaven's Stadium: " n " more wall(s) placed at the start")
}

; How many of a Defense card should go on the ground now: the mines still missing (the others stay
; in hand), 1 for another card with some left
DefenseWanted(c) {
    if !DefenseLeft(c[2])
        return 0
    if (c[1] != "mines")
        return 1
    todo := MinesToPlace()
    return todo[1] + todo[2]
}

StadiumDefenseTick() {
    global defenseNext, decoysDone, wallBusy
    if (!DefenseLookDue() || wallBusy || !IsObject(stadiumWallGrid) || !IsObject(stadiumWayIn))
        return
    if (bufferBusy || bufferPaused || rukiaBusy || UnitClickDueWithin(DEFENSE_CLICK_ROOM) || TimeStopped())
        return
    CloseDefensePanel()
    if UpgradeTabOpened()
        return                                ; the next call (the unit panel covers the cards)
    defenseNext := A_TickCount + DEFENSE_LOOK_EVERY
    if VoteBoxSeen()
        return
    todo := [], later := !stadiumUnitsPlaced && A_TickCount - stadiumStartAt < DEFENSE_UNITS_MAX
    for c in DefenseCards() {
        if !(DefensesShared() || c[1] = "mines")
            continue
        w := defenseWatch[c[1]], left := DefenseWanted(c)
        if (left > w.left)
            w.back := true, w.tries := 0      ; kept until its turn
        else if !left
            w.back := false
        w.left := left
        if (later && c[1] != "statues")       ; walls and decoys, then the units, then the rest (user 25/12/2026)
            continue
        if (left && (w.back || (w.tries < DEFENSE_RETRIES && A_TickCount - w.lastTry >= DEFENSE_RETRY_EVERY)))
            todo.Push(c)
    }
    if !todo.Length
        return
    if StadiumEndScreen() {
        ForgetStadiumWalls()
        return
    }
    g := stadiumWallGrid, way := stadiumWayIn, open := IsObject(stadiumOpenAt) ? stadiumOpenAt : stadiumWayIn, paths := stadiumPathsKept
    wallBusy := true
    try {
        name := todo[1][1], w := defenseWatch[name], w.tries++, w.lastTry := A_TickCount
        if (name = "mines")
            WallLog((MineLate() ? "the end is near (wave " (survivalWave ? survivalWave : "not read") "): the mines in hand" : "mines still to place (" w.left ")")
                . ", try " w.tries "/" DEFENSE_RETRIES)
        else
            WallLog("another player's match: " name (w.back ? " back on their Defense card (players left?)" : " still on their Defense card")
                . ", placed again (" w.tries "/" DEFENSE_RETRIES ")")
        w.back := false
        switch name {
            case "statues":     decoysDone := false, PlaceStadiumStatue(g, way, paths, open)
            case "mines":       PlaceStadiumMines(g, open, paths, A_TickCount - MINE_TIME_MAX + DEFENSE_MINE_TIME)
            case "cannon":      PlaceStadiumCannons(g, way, open, paths)
            case "gummy balls": PlaceStadiumGummies(g, way, open, paths)
            case "towers":      PlaceStadiumTowers(g, way, paths)
        }
        SendGameKey("q")                      ; nothing left in hand
        Sleep(WALL_QUICK_CLICK_WAIT)
        w.left := DefenseWanted(todo[1])
        if (todo.Length > 1)
            defenseNext := A_TickCount + DEFENSE_NEXT_CARD
    } finally
        wallBusy := false
}

; Another player's match: looks at the paths until only one is left. true: no
; wall to place; false: still several after GUEST_WALL_WAIT, walls as usual.
GuestWaitOnePath(g) {
    global wallVoteGone
    start := A_TickCount, ones := 0, last := -1, alone := 0, most := PartyGuest() ? PARTY_WALL_WAIT : GUEST_WALL_WAIT, waysWere := [], stillSince := start
    AddToLog("Heaven's Stadium: another player's match, waiting for one path to be left (" most // 1000 " s at most)")
    loop {
        BackInLobbyCheck("while the other players place their walls")
        wallVoteGone := !VoteBoxSeen()                  ; started meanwhile: the top can be read
        alone := VotePlayersLook() = 1 ? alone + 1 : 0
        if (alone >= GUEST_ALONE_READS) {
            AddToLog("Heaven's Stadium: everybody left, no one to wait for: walls placed now")
            return false
        }
        ways := CorePaths(g), n := ways.Length
        if (n != last) {
            WallLog("another player's match: " n " path(s) after " Round((A_TickCount - start) / 1000) " s" (n ? ", at " JoinList(ways, " ") " degrees" : ""))
            last := n
        }
        ones := n = 1 ? ones + 1 : 0
        if (ones >= GUEST_ONE_READS) {
            AddToLog("Heaven's Stadium: one path left")
            return true
        }
        same := ways.Length = waysWere.Length
        for i, a in waysWere                               ; (a degree or two of play)
            same := same && Min(Abs(a - ways[i]), 360 - Abs(a - ways[i])) <= 8
        if !same
            waysWere := ways, stillSince := A_TickCount
        if (A_TickCount - start >= most || (PartyGuest() && n > 1 && A_TickCount - stillSince >= PARTY_WALL_STILL))
            break
        Sleep(GUEST_LOOK_WAIT)
    }
    if (n < 2) {                                       ; none read, or one just now: no walls (only for several paths)
        WallLog("another player's match: " n " path(s) at the end of the wait, no walls")
        return true
    }
    AddToLog("Heaven's Stadium: still " n " paths after " Round((A_TickCount - start) / 1000) " s, walls placed")
    return false
}

; The arrows that end at the core: their angles (degrees, 0 = right, 90 =
; down), the clearest first. Read close to the core: the ring's sides are too
; far (two arrows out of three missed on 2 captures, vote box and panels).
CorePaths(g, shot := true) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ox := g.cx, oy := g.cy - WALL_DISK_DY, far := GUEST_CORE_BAND[2], bins := [], sums := [], found := []
    loop 72
        bins.Push(0), sums.Push([0, 0])
    if shot
        ft.ScreenShot(ox - far + sx, oy - far + sy, ox + far + sx, oy + far + sy)
    dy := -far
    while (dy <= far) {
        dx := -far
        while (dx <= far) {
            d := dx * dx + dy * dy
            if (d >= GUEST_CORE_BAND[1] ** 2 && d <= far ** 2 && !InWallUi(ox + dx, oy + dy)
                && IsArrowPink(ft.GetColor(ox + dx + sx, oy + dy + sy, 0)))
                i := Min(72, Floor(AngleAt(dx, dy) / 5) + 1), bins[i]++, sums[i][1] += dx, sums[i][2] += dy
            dx += 2
        }
        dy += 2
    }
    loop 12 {
        best := 0, at := 0
        loop 72 {
            n := bins[A_Index] + bins[Mod(A_Index + 70, 72) + 1] + bins[Mod(A_Index, 72) + 1]
            if (n > best)
                best := n, at := A_Index
        }
        if (best < GUEST_ARROW_MIN)
            break
        a := sums[Mod(at + 70, 72) + 1], b := sums[at], c := sums[Mod(at, 72) + 1]
        found.Push(Round(AngleAt(a[1] + b[1] + c[1], a[2] + b[2] + c[2])))
        loop 13                                        ; 30 degrees each side: a bent arrow is still one
            bins[Mod(at + A_Index + 64, 72) + 1] := 0
    }
    return found
}

; Angle of a direction in degrees (0 = right, 90 = down, 0-360)
AngleAt(dx, dy) {
    a := DllCall("msvcrt\atan2", "double", dy, "double", dx, "cdecl double") * 57.29577951
    return a < 0 ? a + 360 : a
}

; A side of this square ("i,j") was refused: a real rock
RefusedAt(refused, square) {
    q := StrSplit(square, ",")
    for k in refused
        if SideOfSquare(k, Integer(q[1]), Integer(q[2]))
            return true
    return false
}

; Walls left in hand, nothing left to close: the corner squares are closed on the base's side
; too (the walls of the cross, accepted by the game), the corners the farthest from the way in
; first (the enemies that kill come by a side without units). Never a corner the path goes
; through, or beside the opening. The sides of at most "hand" walls, whole corners only.
GuestSecondRow(g, paths, angle, openAt, plan, refused, hand) {
    list := [], corners := []
    for c in [[-2, -2, [-2, -2, -1, -2], [-2, -2, -2, -1]], [1, -2, [0, -2, 1, -2], [1, -2, 1, -1]],
              [1, 1, [1, 0, 1, 1], [0, 1, 1, 1]], [-2, 1, [-2, 1, -1, 1], [-2, 0, -2, 1]]] {
        sq := [c[1], c[2]], x := g.cx + (c[1] + 0.5) * g.cw, y := g.cy + (c[2] + 0.5) * g.ch
        d := Abs(AngleAt(x - g.cx, y - g.cy) - angle), d := Min(d, 360 - d)
        if (stadiumRocks.Has(c[1] "," c[2]) || ArrowsInSquare(g, paths, sq) >= WALL_PATH_MIN || (!plan.sure && d <= GUEST_ROW_NEAR) || (plan.top && c[2] = -2)
            || (Abs(openAt[1] - x) <= g.cw / 2 + 5 && Abs(openAt[2] - y) <= g.ch / 2 + 5))
            continue
        need := [], ok := true
        for s in [c[3], c[4]] {
            k := SideKey(s), other := (s[1] = c[1] && s[2] = c[2]) ? s[3] "," s[4] : s[1] "," s[2]
            if (stadiumRocks.Has(other) || SideOfAny(stadiumWalls, k))
                continue
            e := WallEdge(g, s*)
            if (!IsObject(e) || e.hidden || refused.Has(k) || wallCover.Has(k) || ArrowCrossing(g, e, paths) >= WALL_COMES_IN_MIN) {
                ok := false
                break
            }
            if (WallThere(g, e, false) = 1)          ; another player's
                continue
            e.why := "row", e.mine := true, e.outer := false, e.arrows := 0, e.cross := 0, e.corner := c[1] "," c[2], need.Push(e)
        }
        if (!ok || !need.Length)
            continue
        far := (x - openAt[1]) ** 2 + (y - openAt[2]) ** 2, at := 1
        while (at <= corners.Length && corners[at].far >= far)
            at++
        corners.InsertAt(at, { far: far, need: need })
    }
    for c in corners
        if (list.Length + c.need.Length <= hand)
            list.Push(c.need*)
    return list
}

; Which sides get our walls: the widest zone around the base that
; "budget" walls close (the rocks and the walls already there count as
; closed), else the one that needs the fewest. The squares the path goes
; through are always in it, the sides it crosses never get a wall. Nothing is
; clicked. Returns { list: sides to wall now, later: under the vote box, need }
GuestRowPlan(g, st, paths, angle, openAt, budget := GUEST_ROW_WALLS, refused := Map()) {
    static ring := [[-2, -2], [-1, -2], [0, -2], [1, -2], [1, -1], [1, 0], [1, 1], [0, 1], [-1, 1], [-2, 1], [-2, 0], [-2, -1]]
    num := Map(), must := 0, rock := 0
    for sq in ring
        num[sq[1] "," sq[2]] := A_Index
    loop 4
        num[(Mod(A_Index, 2) - 1) "," (A_Index > 2 ? 0 : -1)] := 13      ; the 4 middle squares
    ringSide := RingSides(), sure := false, free := Map(), theirs := Map()
    for w in stadiumWalls
        theirs[w.key] := true
    ; a rock next to the middle read by a piece of its outline only (20/12 15:47:
    ; 44 %, no rock there, a hole beside the path): a wall is tried; a real rock
    ; refuses it, no wall lost
    rocks := stadiumRocks.Clone(), doubt := Map()
    for c in [["-1,-2", "-1,-2,-1,-1"], ["0,-2", "0,-2,0,-1"], ["1,-1", "0,-1,1,-1"], ["1,0", "0,0,1,0"],
              ["0,1", "0,0,0,1"], ["-1,1", "-1,0,-1,1"], ["-2,0", "-2,0,-1,0"], ["-2,-1", "-2,-1,-1,-1"]]
        if (rocks.Has(c[1]) && st.outl.Get(c[2], 1) < WALL_OUTLINE_SURE && !RefusedAt(refused, c[1]))
            rocks.Delete(c[1]), doubt[c[1]] := true
    Near(x, y) {
        d := Abs(AngleAt(x - g.cx, y - g.cy) - angle)
        return Min(d, 360 - d) <= GUEST_ROW_NEAR
    }
    for s in ringSide {
        k := s[1] "," s[2] "," s[3] "," s[4], e := GridSide(g, s*), n := ArrowCrossing(g, e, paths)
        if (n >= GUEST_ROW_CROSS)
            free[k] := true
        if (n >= WALL_COMES_IN_MIN && Near(e.x, e.y))
            sure := true
    }
    ; from the top (the vote box hides it), or not seen crossing: nothing on that side
    top := angle > 225 && angle < 315
    for s in ringSide {
        k := s[1] "," s[2] "," s[3] "," s[4], e := GridSide(g, s*)
        if ((top && WallTopSide(g, e)) || (!sure && Near(e.x, e.y)) || (Abs(e.x - openAt[1]) < 5 && Abs(e.y - openAt[2]) < 5))
            free[k] := true
    }
    for sq in ring {
        i := A_Index
        if rocks.Has(sq[1] "," sq[2]) {
            rock |= 1 << i
            continue
        }
        x := g.cx + (sq[1] + 0.5) * g.cw, y := g.cy + (sq[2] + 0.5) * g.ch
        ; a square next to the 4 middle ones is always in it: no wall goes between
        ; them, the game says "too close to the base" (user 20/12 16:12, 3 walls
        ; refused; none ever placed there). Only the corners can be left out.
        ; So is the corner that the way in goes through: closed on the base's side, no way in left
        if (Abs(sq[1] + 0.5) < 1 || Abs(sq[2] + 0.5) < 1 || (Abs(openAt[1] - x) <= g.cw / 2 + 5 && Abs(openAt[2] - y) <= g.ch / 2 + 5) || ArrowsInSquare(g, paths, sq) >= WALL_PATH_MIN || (!sure && Near(x, y)) || (top && sq[2] = -2 && Abs(sq[1] + 0.5) < 1))
            must |= 1 << i
    }
    ; every side between two squares, or a square and the outside: its cost in walls
    sides := []
    AddSide(s) {
        k := s[1] "," s[2] "," s[3] "," s[4], a := num.Get(s[1] "," s[2], 0), b := num.Get(s[3] "," s[4], 0)
        if (a = b)
            return
        outer := !a || !b, e := 0, cost := 1, later := false
        if (free.Has(k) || theirs.Has(k) || wallCover.Has(k) || rocks.Has(s[1] "," s[2]) || rocks.Has(s[3] "," s[4]))
            cost := 0
        else if (!(doubt.Has(s[1] "," s[2]) || doubt.Has(s[3] "," s[4])) && (outer ? st.tried.Has(k) : st.outl.Get(k, 0) >= WALL_OUTLINE_PART))
            cost := 0
        else if !(e := WallEdge(g, s*)) {
            global wallVoteGone
            was := wallVoteGone, wallVoteGone := true, e2 := WallEdge(g, s*), wallVoteGone := was
            later := IsObject(e2) && !was, cost := later ? 1 : 4        ; under another panel: can't be walled
        } else if (!e.hidden && WallThere(g, e, false) = 1)      ; another player's, maybe placed just now
            cost := 0
        else if (!outer && ArrowCrossing(g, e, paths) >= GUEST_ROW_CROSS)
            cost := 50
        else if refused.Has(k)
            cost := GUEST_ROW_REFUSED
        sides.Push({ a: a, b: b, cost: cost, e: e, later: later, s: s, key: k, outer: outer })
    }
    for s in ringSide
        AddSide(s)
    loop 4 {
        i := A_Index - 3
        loop 3 {
            j := A_Index - 3
            AddSide([j, i, j + 1, i]), AddSide([i, j, i, j + 1])
        }
    }
    costly := []
    for s in sides
        if s.cost
            costly.Push(s)
    ; A cross here too (Survival: user 26/12/2026, "la macro a pas l'air de placer en croix"; Climb and
    ; Fight, forgotten until the party's guest of 27/12/2026 22:13: "en carré plutôt qu'en croix"): the
    ; fewest walls, and a corner is left outside when its 2 sides toward the base don't cost more
    cross := WALL_CROSS_ON
    best := 0, bestScore := -100000
    loop 1 << 12 {
        m := (A_Index - 1) << 1
        if ((m & rock) || (m & must) != (must & ~rock))
            continue
        z := m | (1 << 13), need := 0, size := 0
        for s in costly
            if (((z >> s.a) ^ (z >> s.b)) & 1)
                need += s.cost
        loop 12
            size += (m >> A_Index) & 1
        score := cross ? -100 * need - size : (need <= budget ? 0 : -100 * need) + size
        if (score > bestScore)
            best := z, bestScore := score, bestNeed := need, bestSize := size
    }
    plan := { list: [], later: [], need: bestNeed, size: bestSize, sure: sure, top: top, out: [] }
    if cross
        for sq in [[-2, -2], [1, -2], [1, 1], [-2, 1]]
            if !((best >> num[sq[1] "," sq[2]]) & 1 || rocks.Has(sq[1] "," sq[2]))
                plan.out.Push(sq[1] "," sq[2])
    for s in costly {
        if !(((best >> s.a) ^ (best >> s.b)) & 1)
            continue
        if s.later
            plan.later.Push(s.s)
        else if s.e {
            e := s.e, e.why := "row", e.mine := true, e.outer := s.outer, e.arrows := 0, e.cross := 0
            for k in plan.out
                if (!s.outer && (k = s.s[1] "," s.s[2] || k = s.s[3] "," s.s[4]))
                    e.corner := k
            e.toWayIn := (e.x - openAt[1]) ** 2 + (e.y - openAt[2]) ** 2, i := 1
            while (i <= plan.list.Length && plan.list[i].toWayIn <= e.toWayIn)
                i++
            plan.list.InsertAt(i, e)               ; the closest to the way in first
        }
    }
    return plan
}

; Places that row (one path only). openAt: changed if the path turned meanwhile.
; Returns our walls, followed during the match (StadiumWallTick).
GuestRow(g, st, &openAt) {
    global stadiumWalls
    if !GUEST_ROW_ON
        return []
    angles := CorePaths(g)
    if (angles.Length != 1) {
        WallLog("our row of walls: " angles.Length " path(s) read, none placed")
        return []
    }
    paths := ArrowPaths(g), hand := GUEST_ROW_WALLS, refused := Map(), out := false, a := WALL_PLAY_AREA
    AddToLog("Heaven's Stadium: our own walls behind theirs, the way in left open")
    NoneLeft() => WallCardBuy() != "" || StrLen(StrReplace(WallCountMask(), "0")) < WALL_COUNT_MIN
    Place(e) {
        BackInLobbyCheck("while our walls are placed")
        QuickWall(e, st)
        if (e.counted != 0)
            hand--
        if NoneLeft()                              ; no wall left in hand (read twice)
            Sleep(150), out := NoneLeft()
    }
    loop GUEST_ROW_ROUNDS {
        turn := A_Index
        FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
        plan := GuestRowPlan(g, st, paths, angles[1], openAt, Max(hand, 1), refused), keys := "", now := [], inner := false
        for e in plan.list
            keys .= " " e.key, inner := inner || !e.outer
        if !plan.list.Length
            break
        WallLog("our row of walls: path at " angles[1] " degrees" (plan.sure ? "" : " (not seen crossing: its side left open)") ", " plan.need " wall(s) needed, " hand " in hand:"
            . keys (plan.later.Length ? ", " plan.later.Length " more once the vote box is gone" : ""))
        ; a side refused twice is not clicked again (26/12/2026 00:37: 8 clicks on the same one,
        ; against a rock, 0 wall placed and 6 left in hand)
        ; 1st plan: only the sides of the ring, the farthest from the base. Another
        ; player may have walled one of them: the walls saved go to a wider row
        ; (20/12 15:47: the top walled close to the base, 2 walls left in hand)
        for e in plan.list
            if ((turn > 1 || !inner || e.outer) && !refused.Has(e.key))
                now.Push(e)
        if !now.Length {
            if (turn > 1)
                break
            continue
        }
        PlaceAll(now)
        if out
            break
    }
    PlaceAll(now) {
        done := []
        for e in now {
            if out
                break
            st.edges[e.key] := e, Place(e), done.Push(e)
        }
        again := [], asked := Map()
        for e in (done.Length ? CheckRingWalls(g, st, done) : []) {      ; once more, the mouse in the other square
            asked[e.key] := true
            if (out || wallCover.Has(e.key))
                continue
            e2 := e.Clone()
            e2.hx := e.vertical ? e.x + (e.x - e.hx) * 3 : e.x
            e2.hy := e.vertical ? e.y : e.y + (e.y - e.hy) * 3
            if (e2.hx < a[1] || e2.hx > a[3] || e2.hy < a[2] || e2.hy > a[4] || InWallUi(e2.hx, e2.hy))
                continue
            Place(e2), again.Push(e2)
        }
        if again.Length
            CheckRingWalls(g, st, again, true)
        for k in asked
            if !SideOfAny(stadiumWalls, k)
                refused[k] := true
    }
    st.refused := refused
    ; still open with walls in hand: tried again during the match
    if !out {
        FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
        plan := GuestRowPlan(g, st, paths, angles[1], openAt, Max(hand, 1), refused)
        if plan.later.Length
            WallUiSidesLater(g, plan.later)
        for e in plan.list
            e.why := "later", wallLater.Push(e), WallLog("our row of walls: side " e.key " still open, tried again during the match")
        ; the others have closed the rest: the walls left go behind theirs, in the corners
        second := GuestSecondRow(g, paths, angles[1], openAt, plan, refused, hand - plan.list.Length - plan.later.Length), keys := ""
        for e in second
            keys .= " " e.key
        if second.Length {
            WallLog("our row of walls: " hand " left in hand, second row in the corners:" keys)
            PlaceAll(second)
        }
    }
    ; the corners closed on the base's side: our defenses stay inside
    st.out := plan.out
    for k in plan.out
        stadiumOut[k] := true
    if plan.out.Length
        WallLog("our row of walls: a cross, corner square(s) left outside: " JoinList(plan.out, " "))
    for e in wallLater
        e.mine := true
    own := []
    for w in stadiumWalls
        if w.HasOwnProp("mine")
            own.Push(w)
    WallLog("our row of walls: " own.Length " placed, " (out ? "none" : hand) " left in hand")
    now := CorePaths(g)
    if (now.Length = 1 && (d := Abs(now[1] - angles[1]), Min(d, 360 - d) > GUEST_TURNED)) {
        WallLog("our row of walls: the path turned, now at " now[1] " degrees")
        st.tried := Map(), stadiumWalls := [], openAt := GuestRing(g, st)
    }
    return own
}

; Our walls followed during the match: not the ones the enemies now go
; through (the path changed), nor a top side not walled yet when they come
; from the top.
GuestRowKept(g, own, paths, st := 0, openAt := 0) {
    global wallLater
    keep := [], later := []
    for w in own {
        if (IsObject(paths) && ArrowCrossing(g, w, paths) >= WALL_COMES_IN_MIN)
            WallLog("our wall " w.key ": the path goes through it now, not placed again")
        else
            keep.Push(w)
    }
    up := IsObject(stadiumWayIn) && WallEdgeName(g, stadiumWayIn[1], stadiumWayIn[2]) = "up"
    for e in wallLater
        if !(up && WallTopSide(g, e))
            later.Push(e)
    wallLater := later
    if keep.Length
        WallLog("our row of walls: " keep.Length " followed during the match")
    for w in keep
        if w.HasOwnProp("corner")                      ; closed on the base's side: our defenses stay inside
            stadiumOut[w.corner] := true
    if (WALL_BUY_ON && keep.Length && IsObject(st) && IsObject(openAt))
        ListWallsToBuy(g, st, openAt, keep)
    return keep
}

; ---------- Walls bought with yen ----------
; Another player's match: 6 walls in hand, often 8 needed. The sides still open
; are bought during the match (user 20/12/2026: "Oui, achete-les", at 2,500 yen).
; Nothing left in hand: the card shows "BUY" and the price, dim without the
; money, bright with it; key 7 and a click then buy a wall. The price goes up by half at
; each wall bought: more than WALL_BUY_PRICE is paid only with WALL_YEN_TIMES times the
; price in yen (24/12/2026, as for a repair). The units are placed first.
global WALL_BUY_ON     := true
global WALL_BUY_PRICE  := 2500        ; yen, the first one
global WALL_BUY_TRIES  := 2            ; per side
global WALL_BUY_EVERY  := 1500         ; ms between two looks at the card
global WALL_YEN_WAIT   := 2000         ; ms: a broken wall, not enough yen: the card is looked at again
global WALL_BUY_WAIT   := 5000         ; ms: the path seems to go through the sides left
global wallToBuy          := []
global wallBuyNext        := 0
global wallBuyOther       := false     ; another price: one line in the log
global stadiumUnitsPlaced := false     ; the units' first placement is over (TryPlacingUnits)
; Card, client, pixels exact from one capture to the next: "BUY" (24-41 x
; 329-335), 1 = bright
global WALL_BUY_WORD  := "011100100010000000010110100010100100010010100010010100010110100010011000010010100010001000010110110100001000011100011000000000"
global WALL_BUY_APART := 15            ; pixels apart at most

; The fewest sides that close the row for good, what is placed left as it is
ListWallsToBuy(g, st, openAt, own) {
    global wallToBuy := [], wallVoteGone
    for w in own
        if !SideOfAny(stadiumWalls, w.key)
            stadiumWalls.Push(w)
    angles := CorePaths(g)
    if (angles.Length != 1)
        return
    FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
    plan := GuestRowPlan(g, st, ArrowPaths(g, false), angles[1], openAt, 0, st.HasOwnProp("refused") ? st.refused : Map()), keys := ""
    was := wallVoteGone, wallVoteGone := true
    for s in plan.later                        ; under the vote box now, free during the match
        if (e := WallEdge(g, s*))
            e.hidden := true, e.mine := true, plan.list.Push(e)
    wallVoteGone := was
    for e in plan.list {
        if (SideOfAny(wallLater, e.key) || SideOfAny(stadiumWalls, e.key))
            continue
        e.why := "buy", e.buyTries := 0, wallToBuy.Push(e), keys .= " " e.key
    }
    if wallToBuy.Length
        WallLog("our row of walls: " wallToBuy.Length " side(s) still open, bought at " WALL_BUY_PRICE " yen during the match:" keys)
}

; "BUY" on the wall card = no wall left in hand: "dim" (not enough yen),
; "bright" (enough), "" (walls in hand, card covered). A click without the yen
; only writes "Not enough Yen for a wall!" (user 20/12/2026, 20:01: 6 walls in
; hand, 10 sides to close, 5 clicks for nothing with 0 yen).
WallCardBuy() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(24 + sx, 329 + sy, 41 + sx, 335 + sy)
    dim := 0, bright := 0, i := 0
    loop 7 {
        y := 328 + A_Index + sy
        loop 18 {
            c := ft.GetColor(23 + A_Index + sx, y, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF, i++
            bright += (r >= 200 && gr >= 160 && b <= 130 ? "1" : "0") != SubStr(WALL_BUY_WORD, i, 1)
            dim += (r >= 95 && r <= 160 && gr >= 75 && b <= 75 ? "1" : "0") != SubStr(WALL_BUY_WORD, i, 1)
        }
    }
    return bright <= WALL_BUY_APART ? "bright" : dim <= WALL_BUY_APART ? "dim" : ""
}

; Walls in hand: the card shows "Lv.5" in green (at least 30 pixels on 418 captures, 0 on the 101 with
; "BUY"), not covered
WallCardLevel() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, n := 0
    ft.ScreenShot(23 + sx, 328 + sy, 42 + sx, 336 + sy)
    loop 9 {
        y := 327 + A_Index + sy
        loop 20 {
            c := ft.GetColor(22 + A_Index + sx, y, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF
            n += gr >= 170 && r <= 150 && b <= 170 && gr - r >= 60 && gr - b >= 60
        }
    }
    return n >= 20
}

; The price of a wall on its card ("BUY", bright), 0 when it is not one of these. Its whole text
; is compared (client 24-59 x 352-369, 4 pixels per character, 1 = orange): the same price is
; 15 pixels apart at most from one capture to the next, another one 80 at least.
global WALL_PRICES := [[2500, 36, "00000000000000000000000010C000001B880003311D8000F130F8180C1E0787C0C1E070660F1E030460F9F83C4600D9C300C00C84001C07880003827000003F20000003C0000000000000000000000000"]
    , [5000, 36, "00000000C00000060C00000671800198639800F98C1F801F8DC0F800C0F80F800C0F81F000FCF803000FCFE07C00CE470F0000E63800001E6100000FC60000007800000000000000000000000000000000"]
    , [7500, 36, "00000000000000000400000010C00002198C001F330D8001E370F8F8183607CFC183C078181F1E018181F9F03C180199C78300198C00300F98000304F0000030C400000300000000200000000000000000"]
    , [11250, 18, "000000000000000180000009F8000031DF800007DFC00030FFF800470FFF000E70CFF800EF8DEF800E781CF8007383CE0003387FE00031BFF400031B700000318008000300000000000010000000000000"]
    , [17000, 36, "00000000C00000061C00000671800198E31803FD8C1F013FCDC0F8391CF81F87818F81F0F838F80707830FE0FC1C30C70F01C30638200C70610000C70600000C60000000E60000000C0000000000000000"]
    , [25250, 36, "00000000000000000000000004600000026400006223C0000F941C00F089C3C38E089C0E34F01131C66903110004187C000081A700001E70000003E0000000000000000000000000000000000000000000"]]
WallPrice(dim := false) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, rows := []
    ft.ScreenShot(24 + sx, 352 + sy, 59 + sx, 369 + sy)
    loop 18 {
        y := 351 + A_Index + sy, row := []
        loop 36 {
            c := ft.GetColor(23 + A_Index + sx, y, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF
            row.Push(dim ? r >= 90 && gr >= 30 && b <= 60 && r - b >= 65 && r - gr >= 15 : r >= 190 && gr >= 60 && b <= 90 && r - b >= 130 && r - gr >= 40)
        }
        rows.Push(row)
    }
    for price in WALL_PRICES {                   ; [yen, its columns known, its picture]
        apart := 0
        for y, row in rows
            loop price[2]
                apart += row[A_Index] != ((Integer("0x" SubStr(price[3], (y - 1) * 9 + (A_Index + 3) // 4, 1)) >> (3 - Mod(A_Index - 1, 4))) & 1)
        if (apart <= price[2])
            return price[1]
    }
    return 0
}

; The wall card now: "hand" (walls in hand), the price of a wall, "" (covered, or a price not known)
WallCard() {
    if (buy := WallCardBuy())
        return WallPrice(buy = "dim") || ""
    return WallCardLevel() ? "hand" : ""
}

; Since the card was "before", a wall was taken from it: the last one in hand (a price now), or
; one bought (the price went up). The counter tells it for the others (WallCountChange): a dim
; price can't be read by it (24/12/2026 00:26 and 00:51: a wall bought at 2.5K, the card at
; 5K, "no wall", never followed).
WallCardTaken(before) {
    if (before = "")
        return false
    now := WallCard()
    return now != "" && now != "hand" && (before = "hand" || now > before)
}

; ---------- The price of a wall kept aside (user 24/12/2026: "Oui, garde-le") ----------
; No wall left in hand: placing a fallen one again costs yen, and the upgrades spent them all
; (match lost at wave 41: two walls stayed open 11 and 12 s). Once the units are placed, an
; upgrade is bought only when the price of a wall is still there after it (MayUpgrade,
; Upgrade.ahk). Not for the units on the game's own auto upgrade (Farm / Auto): it buys alone.
global WALL_KEEP_ON    := true
global WALL_KEEP_AFTER := 38000        ; "BUY" and a price not known yet after the last of WALL_PRICES: half as much again
global WALL_KEEP_LOOK  := 5000         ; ms: card not seen for this long: up to 3 looks (the unit panel is just closing)
global wallPriceNow    := 0            ; a wall's price at the last look at its card, 0 = walls in hand, or not seen yet
global wallPriceSeen   := 0            ; tick of that look
global wallKeepTold    := 0            ; the price for which "the upgrades wait" is in the log

; The yen an upgrade must leave, 0 = none to keep
WallYenKept() {
    if (!WALL_KEEP_ON || !wallPriceNow || !stadiumUnitsPlaced || !InStadiumMatch())
        return 0
    if (wallLater.Length || wallToBuy.Length)
        return wallPriceNow
    for w in stadiumWalls
        if (w.fails < WALL_FIX_TRIES && !wallCover.Has(w.key))       ; one that can still be placed again
            return wallPriceNow
    return 0
}

; The card looked at before a unit is opened (its panel is over it). Covered: the last price stays.
LookAtWallPrice() {
    global wallPriceNow, wallPriceSeen
    if (!WALL_KEEP_ON || !stadiumUnitsPlaced || !(stadiumWalls.Length || wallLater.Length || wallToBuy.Length))
        return
    looks := A_TickCount - wallPriceSeen > WALL_KEEP_LOOK ? 3 : 1
    while ((buy := WallCardBuy()) = "" && !(hand := WallCardLevel()) && A_Index < looks)
        Sleep(100)
    if (buy != "" || hand || looks > 1)
        wallPriceSeen := A_TickCount
    if (buy = "")
        price := hand ? 0 : wallPriceNow
    else if !(price := WallPrice(buy = "dim"))
        price := wallPriceNow = WALL_PRICES[WALL_PRICES.Length][1] ? WALL_KEEP_AFTER : wallPriceNow
    if (price = wallPriceNow)
        return
    wallPriceNow := price
    WallLog(price ? price " yen kept for a wall before each upgrade" : "walls in hand: no yen kept for one before the upgrades")
}

; ---------- Numbers in the game's font: the yen, the price of an upgrade ----------
; Each digit is the picture it looks the most like (as StadiumFloorSeen does for the floor;
; pictures: mean of 19 captures of 14-23/12/2026, 14 rows, 0-9 = ink). Since 24/12/2026 it is
; compared to a part of a pixel: an "8" half a pixel to the side was too close to a "3", one
; number out of five with an 8 was not read.
global YEN_DIGITS := Map("0", "00189995000 03999999800 09999999950 49997399990 79970029992 99950009993 99940008993 99940008993 99940009993 79970029992 59997499990 19999999950 03999999800 00189995000"
    , "1", "0004993 0059993 0599993 5999993 9999993 6999993 0007993 0007993 0007993 0007993 0007993 0007993 0007993 0005993"
    , "2", "00599991000 08999999300 69999999920 99993599960 99920069990 99910069990 69300299970 00005999930 00199999500 06999994000 69999952200 99999999992 99999999993 79999999992"
    , "3", "00089999000 00999999920 09999999990 09996049994 04980009995 00008999990 00009999920 00009999990 00000149997 89950007999 79994039999 09999999991 05999999950 00099999000"
    , "4", "0099500898 0399901999 0699802999 0899602999 1999402999 3999102999 5998002999 8999999999 9999999999 7999999999 0000002999 0000002999 0000001999 0000000898"
    , "5", "029999998 099999999 099999999 199940000 299930000 399999930 599999994 599999999 039402999 000000999 299627999 899999998 299999991 006999800"
    , "6", "0000499970 0029999991 0299999991 0899983100 5999500000 7998000000 9999998200 9999999940 9999999992 9994019993 8995029993 5999999991 0899999930 0069998100"
    , "7", "9999999991 9999999997 9999999995 0111199990 0000099990 0000999900 0003999700 0009999000 0059992000 0099990000 0099920000 0399900000 0499900000 0099700000"
    , "8", "0049999100 0899999930 5999999991 8999139993 8998019993 4999999991 0899999960 7999999992 9996008997 9991006998 9998029997 8999999992 0899999950 0049999100"
    , "9", "0069997100 1899999920 6999999960 8994059993 9992018993 9993059993 6999999993 1899999993 0059999992 0000079950 0136999930 6999999300 7999993000 6999610000")
global DIGIT_LIKE  := 0.62        ; likeness at least (correlation, 1 = the same)...
global DIGIT_APART := 0.06        ; ...and more than any other digit by this

; The number written in "ink" (rows of 0 to 1) from an edge to another (px, 0 = left of the
; first column), "" when a part of it can't be read. top: upper edge of the digits, wide, high:
; size of one point of the pictures (px)
ReadDigits(ink, at, to, top, wide, high) {
    static pics := DigitPictures()
    text := "", most := []                       ; the strongest ink of each column
    loop ink[1].Length {
        x := A_Index, m := 0
        loop Round(14 * high)
            m := Max(m, ink[Max(1, Min(ink.Length, Round(top) + A_Index))][x])
        most.Push(m)
    }
    while (to - at > 4 * wide) {
        c := from := Max(1, Round(at) + 1)       ; the left edge of the next digit
        while (c <= most.Length && most[c] < 0.5)
            c++
        if (c > most.Length || c - 1 >= to || StrLen(text) >= 8)
            return ""
        edge := c - most[c] - (c > from ? most[c - 1] : 0), best := 0, second := 0
        for dx in [0, 0.35, -0.35, 0.7, -0.7, 1.05, 1.4, 1.75] {
            grid := []                           ; 14 rows of 11 points
            loop 14 {
                y := top + (A_Index - 0.5) * high + 0.5
                loop 11
                    grid.Push(SampleBilinear(ink, edge + dx + (A_Index - 0.5) * wide + 0.5, y))
            }
            for pic in pics {
                sa := 0, saa := 0, sab := 0, i := 0
                loop 14 {
                    left := (A_Index - 1) * 11
                    loop pic.w
                        a := grid[left + A_Index], sa += a, saa += a * a, sab += a * pic.v[++i]
                }
                va := saa - sa * sa / i, like := va <= 0 ? 0 : (sab - sa * pic.s / i) / Sqrt(va * (pic.ss - pic.s * pic.s / i))
                if (!best || like > best.like) {
                    if (best && pic.digit != best.digit)
                        second := best.like
                    best := { digit: pic.digit, like: like, end: edge + dx + pic.w * wide }
                } else if (like > second && pic.digit != best.digit)
                    second := like
            }
        }
        if (best.like < DIGIT_LIKE || best.like - second < DIGIT_APART)
            return ""
        text .= best.digit, at := best.end
    }
    return text
}

; YEN_DIGITS as numbers: { digit, w: columns, v: its points row by row, s, ss: their sum, of their squares }
DigitPictures() {
    pics := []
    for digit, text in YEN_DIGITS {
        rows := StrSplit(text, " "), v := [], s := 0, ss := 0
        for row in rows
            loop parse row
                v.Push(Integer(A_LoopField)), s += A_LoopField, ss += A_LoopField * A_LoopField
        pics.Push({ digit: digit, w: StrLen(rows[1]), v: v, s: s, ss: ss })
    }
    return pics
}

; The yen of the match (the number over the unit bar), -1 when it can't be read; the last sign is
; the "¥", smaller
global YEN_ZONE := [318, 488, 478, 507]          ; client
YenSeen() {
    z := YEN_ZONE, cols := z[3] - z[1] + 1, ink := [], i := 0
    colors := GridColors(z[1], z[2], cols, z[4] - z[2] + 1)
    loop z[4] - z[2] + 1 {                       ; the ink of each pixel (0 to 1: orange)
        row := []
        loop cols
            c := colors[++i], row.Push(Max(0, Min(1, (Min((c >> 16) & 0xFF, ((c >> 8) & 0xFF) * 1.7) - (c & 0xFF) - 60) / 110)))
        ink.Push(row)
    }
    ClearAround(ink)
    for low in [505, 504, 503]                   ; the last row of the digits
        if ((yen := YenNumber(ink, low - z[2] + 1)) >= 0)
            return yen
    return -1
}

; What touches the edges of the picture is not the number (bricks behind it, 24/12/2026): the signs have
; a black outline
ClearAround(ink) {
    todo := [], h := ink.Length, w := ink[1].Length
    loop w
        todo.Push([A_Index, 1], [A_Index, h])
    loop h
        todo.Push([1, A_Index], [w, A_Index])
    while todo.Length {
        at := todo.Pop(), x := at[1], y := at[2]
        if (x < 1 || y < 1 || x > w || y > h || ink[y][x] < 0.3)
            continue
        ink[y][x] := 0, todo.Push([x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1])
    }
}

; The number whose digits stand on that row, -1 when there is none or when a part of it can't be read
YenNumber(ink, low) {
    signs := [], sign := 0                       ; columns with ink side by side
    loop ink[1].Length {
        x := A_Index, top := 0
        loop 14
            if (ink[low - 14 + A_Index][x] >= 0.8) {
                top := A_Index
                break
            }
        if !top
            sign := 0
        else if !sign
            signs.Push(sign := { x1: x, x2: x, top: top })
        else
            sign.x2 := x, sign.top := Min(sign.top, top)
    }
    last := 0                                    ; the "¥": 10 rows of the 14, a digit just before it
    for i, s in signs
        if (i > 1 && s.top = 5 && s.x2 - s.x1 >= 6 && s.x2 - s.x1 <= 9 && signs[i - 1].top <= 2 && s.x1 - signs[i - 1].x2 <= 6)
            last := i
    if !last
        return -1
    first := last - 1
    while (first > 1 && signs[first].x1 - signs[first - 1].x2 <= 6)
        first--
    text := ReadDigits(ink, signs[first].x1 - 1.5, signs[last].x1 - 1, low - 14, 1, 1)
    return text = "" ? -1 : Integer(text)
}

; The sides of a ring that the 6 walls could not close: bought during the match
BuyRingLeft(missing) {
    if (!WALL_BUY_ON || !DefensesShared() || WallCardBuy() = "")
        return
    keys := ""
    for e in missing {
        if (wallCover.Has(e.key) || SideOfAny(stadiumWalls, e.key) || SideOfAny(wallLater, e.key) || SideOfAny(wallToBuy, e.key))
            continue
        e.why := "buy", e.buyTries := 0, wallToBuy.Push(e), keys .= " " e.key
    }
    if (keys != "")
        WallLog("ring: no wall left in hand, side(s) still open bought at " WALL_BUY_PRICE " yen during the match:" keys)
}

; One missing wall bought when the card says the yen are there
BuyMissingWalls() {
    global wallToBuy, wallBuyNext, wallBuyOther
    wallBuyNext := A_TickCount + WALL_BUY_EVERY
    if ((price := WallCard()) = "" || (price != "hand" && (!stadiumUnitsPlaced || WallCardBuy() != "bright")))
        return
    if (price != "hand" && price > WALL_BUY_PRICE && YenSeen() < price * WALL_YEN_TIMES) {       ; (it goes up by half at each wall bought)
        if !wallBuyOther
            wallBuyOther := true, WallLog("a wall costs " price " now: bought only with " WALL_YEN_TIMES " times that in yen")
        return
    }
    if StadiumEndScreen()
        return
    g := stadiumWallGrid, keep := [], done := false
    FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
    paths := ArrowPaths(g, false)
    for e in wallToBuy {
        if done {
            keep.Push(e)
            continue
        }
        if (wallCover.Has(e.key) || SideOfAny(stadiumWalls, e.key))
            continue
        if (WallThere(g, e, false) = 1) {
            WallLog("side " e.key ": a wall is there now (another player's), none bought")
            continue
        }
        if (ArrowCrossing(g, e, paths) >= WALL_COMES_IN_MIN) {       ; the path: never closed
            keep.Push(e)
            continue
        }
        done := true, e.buyTries++
        WallLog("side " e.key " at " e.x "," e.y " still open: wall " (price = "hand" ? "from the hand (a player left)" : "bought at " price " yen") ", try " e.buyTries)
        if TryStadiumWall(g, e, WALL_RING_SETTLE) {
            if e.said {
                WallLog("   a wall was there already, nothing bought")
                continue
            }
            e.broken := 0, e.fails := 0, e.nextTry := 0, e.stood := false
            stadiumWalls.Push(e)
            WallLog("   wall placed (life line " e.line "), followed")
            if (e.line < WALL_LINE_ON && (shotPath := SaveDebugCapture("WallNotPlacedAgain", , STADIUM_WALL_CAPTURES)))
                WallLog("   its life line is not seen: " shotPath)
            AddToLog("Heaven's Stadium: missing wall " (price = "hand" ? "placed" : "bought"))
        } else if wallCover.Has(e.key)
            continue
        else if (e.buyTries < WALL_BUY_TRIES) {
            if e.vertical                      ; next time from the other square
                e.hx := e.x + (e.x - e.hx)
            else
                e.hy := e.y + (e.y - e.hy)
            keep.Push(e)
        } else
            WallLog("   not placed after " WALL_BUY_TRIES " tries, given up")
    }
    wallToBuy := keep
    if (!done && keep.Length)
        wallBuyNext := A_TickCount + WALL_BUY_WAIT
}

; Before the mines: the walls placed since the first look, and the path if it
; now comes from another side (the units go there). Returns the opening.
GuestLookAgain(g, st, openAt, &paths) {
    global stadiumWalls, stadiumWayIn, stadiumDeepSpot
    st.tried := Map(), stadiumWalls := []
    angles := CorePaths(g), now := GuestRing(g, st), new := ArrowPaths(g)
    was := AngleAt(stadiumWayIn[1] - g.cx, stadiumWayIn[2] - g.cy)
    if (angles.Length != 1) {                          ; hidden by the defenses, or several: the first look stays
        WallLog("another player's match: " angles.Length " path(s) read now, the opening stays")
        return openAt
    }
    d := Abs(angles[1] - was), d := Min(d, 360 - d)
    if (d > GUEST_TURNED) {
        stadiumWayIn := FindWayIn(g, now, &new), stadiumDeepSpot := 0
        WallLog("another player's match: the path changed, way in now " stadiumWayIn[1] "," stadiumWayIn[2] " (units there)")
    }
    paths := new
    return d > GUEST_TURNED ? now : openAt
}

; The ring of another player's match, nothing placed: the rocks and the walls
; already there are read (for the cannons and the mines), the opening is the
; side the arrow left comes in by. Returns the opening's middle [x, y].
GuestRing(g, st) {
    WallRing(g, st, , false)
    if st.HasOwnProp("out")                            ; our cross (WallRing forgets it)
        for k in st.out
            stadiumOut[k] := true
    paths := ArrowPaths(g), angles := CorePaths(g), open := 0, best := -1000
    for e in st.open {                                 ; the sides with no rock and no wall
        ; an arrow seen crossing it, else the one the arrow's end looks at; the top last
        n := ArrowCrossing(g, e, paths), score := n >= WALL_COMES_IN_MIN ? 200 + n : Min(60, 2 * ArrowsOnSide(g, e, paths))
        if angles.Length {
            d := Abs(AngleAt(e.x - g.cx, e.y - g.cy) - angles[1]), d := Min(d, 360 - d)
            score := (d > 60 ? 0 : score) - d          ; far from the path: not an arrow (20/12 15:48: the top left)
        } else if WallTopSide(g, e)
            score -= 30
        if (score > best)
            open := e, best := score
    }
    if !open
        open := GridSide(g, 0, 1, 0, 2), open.key := "0,1,0,2"
    keys := ""
    for w in stadiumWalls
        keys .= " " w.key
    WallLog("another player's match: opening on side " open.key " at " open.x "," open.y ", walls seen:" (keys != "" ? keys : " none"))
    return [open.x, open.y]
}

; A 2nd way in still there once the ring is up (user 18/12/2026 23:45: "2
; paths again"): the enemies went around by a side called closed, the arrow
; at the start did not show it. The arrows are read again, the side with no
; wall they go through is closed. The way in by the opening stays. Returns how
; many were closed.
CloseSecondWays(g, st, openAt, paths) {
    closed := 0, done := Map(), few := st.HasOwnProp("few") ? st.few : 0
    loop (few ? few + SECOND_WAY_TRIES : SECOND_WAY_TRIES) {
        if (few && (closed >= few || (n := CorePaths(g).Length) = 1)) {
            WallLog(closed >= few ? "no wall left in hand" : "one path left: " few - closed " wall(s) kept in hand")
            break
        }
        if (WallCardBuy() != "")
            break
        if !(e := few ? FewWaySide(g, openAt, paths, done) : SecondWaySide(g, openAt, paths, done)) {
            if few
                WallLog(n " paths, but no open side found on the other one(s): " few - closed " wall(s) left")
            break
        }
        done[e.key] := true, st.edges[e.key] := e, st.tried[e.key] := true
        was := CorePaths(g).Length
        WallLog("2nd way in by side " e.key " at " e.x "," e.y " (" e.arrows " arrow points): wall, mouse " e.hx "," e.hy)
        QuickWall(e, st)
        if (e.counted != 1 && ClosePlayerProfile())      ; the click fell on it
            QuickWall(e, st)
        if (e.counted != 1) {
            WallLog("   refused")
            continue
        }
        closed++, st.placed++
        e.broken := 0, e.fails := 0, e.nextTry := 0
        Sleep(SECOND_WAY_WAIT)
        if (e.hidden && !wallVoteGone)                  ; its line is read once the vote box is gone
            e.line := "under the vote box, counter went down"
        else if (WallThere(g, e) != 1)
            e.noLine := true, e.line := "counter went down, life line not seen"
        stadiumWalls.Push(e)
        if WallBringsPaths(g, e, st, was)
            closed--
        paths := ArrowPaths(g)
    }
    if (few >= SPARE_WALLS_FROM && few - closed > WALLS_SPARE)
        closed += SpareOnOpenSides(g, st, few - closed - WALLS_SPARE)
    return closed
}

; One path left and still many walls (user 27/12/2026: "place more walls, there are still too many left",
; 6 in hand): on the open sides where the next path would come, WALLS_SPARE kept for the ones that
; fall. Stops as soon as the arrows change. A low account (under SPARE_WALLS_FROM) keeps them all.
global SPARE_WALLS_FROM := 6
SpareOnOpenSides(g, st, most) {
    list := [], n := 0, keys := ""
    for o in wallOpenSides {
        if (SideOfAny(stadiumWalls, o.key) || wallCover.Has(o.key) || st.tried.Has(o.key) || (o.HasOwnProp("hidden") && o.hidden) || !(e := WallEdge(g, StrSplit(o.key, ",")*)))
            continue
        e.arrows := 0, e.rank := o.rank, at := 1
        while (at <= list.Length && list[at].rank <= e.rank)
            at++
        list.InsertAt(at, e)
    }
    for e in list {
        if (n >= most || WallCardBuy() != "" || CorePaths(g).Length != 1)       ; (none: the match has started)
            break
        st.edges[e.key] := e, st.tried[e.key] := true
        QuickWall(e, st)
        if (e.counted != 1)
            continue
        n++, st.placed++, keys .= " " e.key
        e.why := "spare", e.cross := 0, e.broken := 0, e.fails := 0, e.nextTry := 0
        Sleep(SECOND_WAY_WAIT)
        if (WallThere(g, e) != 1)
            e.noLine := true, e.line := "counter went down, life line not seen"
        stadiumWalls.Push(e)
        if WallBringsPaths(g, e, st, 1)
            n--, keys := SubStr(keys, 1, -StrLen(" " e.key))
    }
    if n
        WallLog(n " more wall(s) on the open sides:" keys)
    return n
}

; The ring side with no wall that an arrow not coming by the opening goes
; through (most arrow points close to it), 0 if none
; crossed: the side the arrow goes through first, not one it passes by (few walls in hand)
global FEW_CROSS_MIN := 3                ; arrow points on both sides of it, slantwise too
; slack: px past the ends of a side. 27/12/2026 21:06: the arrow went 7 px past the end of a wall, by the
; next side: no side found, 2 paths left with 1 wall in hand (host) and 6 (guest)
global WALL_END_SLACK := 25
SecondWaySide(g, openAt, paths, done, crossed := false, slack := 0, only := 0) {
    best := 0
    for way in paths {
        byOpening := false
        for pt in way.pts
            byOpening := byOpening || (pt[1] - openAt[1]) ** 2 + (pt[2] - openAt[2]) ** 2 < 70 ** 2
        if byOpening
            continue
        for s in (only ? only : stadiumRing.Length ? stadiumRing : RingSides()) {
            if !(e := WallEdge(g, s*))
                continue
            if (done.Has(e.key) || wallCover.Has(e.key) || SideOfAny(stadiumWalls, e.key) || (Round(e.x) = Round(openAt[1]) && Round(e.y) = Round(openAt[2])))
                continue
            half := (e.vertical ? g.ch : g.cw) / 2 + slack, n := 0
            for pt in way.pts
                n += Abs(e.vertical ? pt[1] - e.x : pt[2] - e.y) <= SECOND_WAY_NEAR && Abs(e.vertical ? pt[2] - e.y : pt[1] - e.x) <= half
            e.score := crossed && ArrowCrossing(g, e, [way], 20 + slack) >= FEW_CROSS_MIN ? 1000 + ArrowsOnSide(g, e, [way]) : n
            if (n >= SECOND_WAY_POINTS && (!best || e.score > best.score))
                e.why := "2nd way", e.arrows := n, e.cross := 0, best := e
        }
    }
    return best
}

; Few walls: the side of another path. The open sides first (one the arrow crosses, one it goes by the end
; of a wall, then one its end at the core looks at), last a side called closed
FewWaySide(g, openAt, paths, done) {
    open := []
    for o in wallOpenSides
        open.Push(StrSplit(o.key, ","))
    if (open.Length && ((e := SecondWaySide(g, openAt, paths, done, true, , open)) || (e := SecondWaySide(g, openAt, paths, done, true, WALL_END_SLACK, open)) || (e := CoreWaySide(g, openAt, done, open))))
        return e
    return SecondWaySide(g, openAt, paths, done, true)
}

; 27/12/2026 21:14 (user's picture): the arrow was hidden by the light of the defenses, only its end at the
; core was read: 2 paths, 1 wall in hand, no side found. The open side in that direction. The end closest
; to the opening's direction is the way in.
global CORE_WAY_ANGLE := 25              ; degrees at most between that end and the side
CoreWaySide(g, openAt, done, open) {
    Turn(a, b) => Min(Abs(a - b), 360 - Abs(a - b))
    ways := CorePaths(g), home := AngleAt(openAt[1] - g.cx, openAt[2] - g.cy), own := 1, best := 0
    if (ways.Length < 2)
        return 0
    for a in ways
        if (Turn(a, home) < Turn(ways[own], home))
            own := A_Index
    for a in ways {
        if (A_Index = own)
            continue
        for s in open {
            if (!(e := WallEdge(g, s*)) || done.Has(e.key) || wallCover.Has(e.key) || SideOfAny(stadiumWalls, e.key))
                continue
            e.off := 360
            loop 5 {                                   ; along the side, one end to the other
                k := (A_Index - 3) / 4
                e.off := Min(e.off, Turn(a, AngleAt(e.x + (e.vertical ? 0 : k * g.cw) - g.cx, e.y + (e.vertical ? k * g.ch : 0) - g.cy)))
            }
            e.far := (e.x - g.cx) ** 2 + (e.y - g.cy) ** 2
            if (e.off <= CORE_WAY_ANGLE && (!best || Round(e.off / 5) < Round(best.off / 5) || (Round(e.off / 5) = Round(best.off / 5) && e.far < best.far)))
                e.why := "2nd way", e.arrows := 0, e.cross := 0, best := e
        }
    }
    return best
}

SideOfAny(list, key) {
    for e in list
        if (e.key = key)
            return true
    return false
}

; Where the enemies come in after the walls: the arrow path by the ring's
; opening (else the biggest one; no arrow: the opening). [x, y]
FindWayIn(g, openAt, &paths := 0) {
    paths := ArrowPaths(g)
    way := 0, best := 70 ** 2
    for p2 in paths {
        for pt in p2.pts {
            if ((d := (pt[1] - openAt[1]) ** 2 + (pt[2] - openAt[2]) ** 2) < best)
                way := p2, best := d
        }
    }
    ; no arrow by the opening: the opening itself (not another arrow, 17/12:
    ; the statues went on the top arrow, walled later)
    return way ? [way.ex, way.ey] : [openAt[1], openAt[2]]
}

; The towers (6th Defense, user 18/12/2026: "near the path, like the statues,
; until there is an error text"): card, click beside the path, Q, until the
; game says they are all placed, at most TOWER_TRIES clicks.
PlaceStadiumTowers(g, wayIn, paths := 0) {
    if !TowersLeft() {
        WallLog("towers: none on the 6th Defense card")
        return 0
    }
    spots := TowerSpots(g, paths, wayIn)
    WallLog("towers (6th Defense card): " spots.Length " spot(s) beside the path")
    n := 0, done := false
    for s in spots {
        ClickPoint(PT_TOWER_CARD)
        Sleep(WALL_QUICK_KEY_WAIT)
        if (done := TowersAllPlaced()) {
            SendGameKey("q")
            break
        }
        WallLog("   tower at " s[1] "," s[2])
        defenseSpots.Push(s)
        PlaceClick(s[1], s[2])
        Sleep(WALL_QUICK_CLICK_WAIT)
        SendGameKey("q")
        Sleep(WALL_QUICK_CLICK_WAIT)
        n++
        if (done := TowersAllPlaced())
            break
    }
    WallLog("   " n " tower click(s)" (done ? ", all placed" : ", not all placed"))
    return n
}

; "You've placed all N ... this match!" on screen, or the card at 0 (read twice)
TowersAllPlaced() {
    if Seen(PlacedAllText, R_PLACED_ALL, , , true)     ; exact: the counter of the card tells it too
        return true
    if TowersLeft()
        return false
    Sleep(100)
    return !TowersLeft()
}

; Towers left on their card: its count is orange (dark red at "0/N")
TowersLeft() => DefenseLeft(R_TOWER_COUNT)

; Some left on a Defense card (r: its count, client)
DefenseLeft(r) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(r[1] + sx, r[2] + sy, r[3] + sx, r[4] + sy)
    n := 0, y := r[2]
    while (y <= r[4]) {
        x := r[1]
        while (x <= r[3]) {
            c := ft.GetColor(x + sx, y + sy, 0), cg := (c >> 8) & 0xFF
            n += ((c >> 16) & 0xFF) >= 220 && cg >= 120 && cg <= 215 && (c & 0xFF) <= 70
            x++
        }
        y++
    }
    return n >= TOWER_COUNT_MIN
}

; The arrows seen of the way that comes in there, without the straight lines WayInPath adds
WayArrows(g, paths, wayIn, far := 0) {
    list := [], fx := far ? far : 2 * g.cw + 40, fy := far ? far : 2 * g.ch + 40
    if IsObject(paths)
        for way in paths
            if ((way.ex - wayIn[1]) ** 2 + (way.ey - wayIn[2]) ** 2 <= STATUE_WAY_NEAR ** 2)
                for pt in way.pts
                    if (Mod(A_Index, 4) = 1 && Abs(pt[1] - g.cx) <= fx && Abs(pt[2] - g.cy) <= fy)
                        list.Push(pt)
    return list
}

; Points of the enemies' path: the arrow that comes in by the way in (inside
; the walls and 80 px around), then the line from the way in to the circle
; (the whole path if no arrow is seen). far: px from the core instead of these 80
WayInPath(g, paths, wayIn, far := 0) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, path := WayArrows(g, paths, wayIn, far)
    loop 11
        path.Push([wayIn[1] + (ox - wayIn[1]) * (A_Index - 1) / 10, wayIn[2] + (oy - wayIn[2]) * (A_Index - 1) / 10])
    return path
}

; The ring's edge a side is on: "left", "right", "up", "down"
WallEdgeName(g, x, y) {
    dx := (x - g.cx) / g.cw, dy := (y - g.cy) / g.ch
    return Abs(dx) >= Abs(dy) ? (dx < 0 ? "left" : "right") : (dy < 0 ? "up" : "down")
}

; The cannons (4th Defense, key 0): key, R until it looks the right way,
; click, Q. In the path, else beside it; no place there: along a bottom wall.
; Until the card is at 0, CANNON_TRIES clicks at most.
PlaceStadiumCannons(g, wayIn, openAt, paths := 0) {
    if !DefenseLeft(R_CANNON_COUNT) {
        WallLog("cannon: none on the 4th Defense card")
        return 0
    }
    spots := PathCannonSpots(g, wayIn, openAt, paths)
    WallLog("cannon (key " STADIUM_CANNON_KEY "): " spots.Length " spot(s), opening on the " WallEdgeName(g, openAt[1], openAt[2]) " side")
    n := 0, placed := 0
    clicked := []
    loop 2 {
        for s in spots {
            if (n >= CANNON_TRIES || !CannonsLeft())
                break 2
            if (!CannonFree(s[1], s[2], CANNON_GAP_TIGHT) || NearPoint(clicked, s[1], s[2], 10))     ; too close to the one just placed, or refused there
                continue
            clicked.Push(s), n++, ok := PlaceCannon(s[1], s[2], s[3], 0, &how)
            WallLog("   cannon at " s[1] "," s[2] (s[6] ? " in the path" : " beside the path") " to the " s[3] " (" how ", " s[4] " path points in front)" (ok = 0 ? ": refused" : ""))
            if (ok != 0)
                placed++, defenseSpots.Push(s)
        }
        ; one left: closer to the first one, or to the base, rather than along a wall (user
        ; 29/12/2026: "il faut vraiment que les canons soient devant le path")
        spots := CannonSpots(g, paths, wayIn, openAt, , CANNON_GAP_TIGHT, , true, CANNON_ON_CLOSE)
        spots.Push(CannonSpots(g, paths, wayIn, openAt, , CANNON_GAP_TIGHT, , , CANNON_ON_CLOSE)*)
    }
    if (WALL_CANNON_ON && CannonsLeft()) {
        r := PlaceWallCannons(g, wayIn, openAt, paths)
        placed += r[1], n += r[2]
    }
    path := placed ? SaveDebugCapture("StadiumCannon", , STADIUM_WALL_CAPTURES) : ""
    WallLog("   " placed " cannon(s) placed, " n " click(s)" (path != "" ? " (capture: " path ")" : ""))
    return placed
}

; Read twice: the card says "0/2" a moment after the last one (25/12/2026: a 3rd one was tried)
CannonsLeft() => DefenseLeft(R_CANNON_COUNT) && (Sleep(150), DefenseLeft(R_CANNON_COUNT))

; Before the towers (25/12/2026: way in on the left between two rocks, they took
; the only room beside the path, both cannons went to the bottom walls, 32 times)
KeepCannonSpot(g, wayIn, openAt, paths) {
    global cannonKept := []
    if (STADIUM_CANNON_ON && DefenseLeft(R_CANNON_COUNT))
        for s in CannonPlaces(g, paths, wayIn, openAt)
            if (A_Index <= 2)
                cannonKept.Push(s)
}

; Those in the path, then those beside it
CannonPlaces(g, paths, wayIn, openAt) {
    list := []
    on := CannonSpots(g, paths, wayIn, openAt, , , , true)
    if (on.Length < 2 && (closer := CannonSpots(g, paths, wayIn, openAt, , , , true, CANNON_ON_CLOSE)).Length > on.Length)
        on := closer
    for s in on
        if (A_Index <= CANNON_ON_TRIES)
            list.Push(s)
    list.Push(CannonSpots(g, paths, wayIn, openAt)*)
    return list
}

; The spot kept for it first, then the others
PathCannonSpots(g, wayIn, openAt, paths) {
    list := []
    for s in cannonKept
        if CannonFree(s[1], s[2], CANNON_GAP_TIGHT)
            list.Push(s)
    for s in CannonPlaces(g, paths, wayIn, openAt)
        if !NearPoint(cannonKept, s[1], s[2], CANNON_GAP_TIGHT)
            list.Push(s)
    return list
}

; The cannons against the bottom walls, shooting along them. [placed, clicks]
; Refused: a bit farther from the wall, then another place.
PlaceWallCannons(g, wayIn, openAt, paths) {
    placed := 0, n := 0, covered := Map(), tried := [], from := 0
    while (n < WALL_CANNON_TRIES && CannonsLeft()) {
        if !(s := WallCannonSpot(g, wayIn, openAt, paths, covered, tried)) {
            if !n
                WallLog("   no bottom wall for a cannon along it")
            break
        }
        n++, y := s.y, ok := PlaceCannon(s.x, &y, s.dir, s.wallY, &how, from), gap := s.wallY - y
        WallLog("   cannon at " s.x "," y " to the " s.dir " (" how "), along the bottom wall(s) " JoinList(s.keys, " ") (ok = 0 ? ": refused" : ""))
        if (ok = 0) {
            from := gap + 1
            if (from > WALL_CANNON_GAPS[WALL_CANNON_GAPS.Length])
                tried.Push(s.x), from := 0
            continue
        }
        from := 0, tried.Push(s.x)
        placed++, defenseSpots.Push([s.x, y]), wallCannons.Push([s.x, y])
        for k in s.keys
            covered[k] := true
    }
    return [placed, n]
}

; The best place against a bottom wall: the most px of bottom walls in its
; zone (the ones another cannon covers already count less), toward the
; enemies' side when equal. Not on a rock, a tower, a statue or the path.
; A cross: its bottom walls, else the ones of its bottom corners, a square higher.
WallCannonSpot(g, wayIn, openAt, paths, covered, tried) {
    low := [], high := []
    for w in stadiumWalls
        if (!w.vertical && w.y > g.cy && !wallCover.Has(w.key))
            (w.y > g.cy + 1.5 * g.ch ? low : high).Push(w)
    for walls in [low, high]
        if (walls.Length && IsObject(s := WallCannonOn(walls, g, wayIn, openAt, paths, covered, tried)))
            return s
    return 0
}

WallCannonOn(walls, g, wayIn, openAt, paths, covered, tried) {
    wallY := walls[1].y, y := wallY - WALL_CANNON_GAPS[WALL_CANNON_GAPS.Length], best := 0
    path := WayInPath(g, paths, wayIn), path.Push(openAt)
    x := Round(g.cx - 2 * g.cw + 16)
    while (x <= g.cx + 2 * g.cw - 16) {
        free := !NoDefenseThere(x, y) && !NotInside(g, x, y) && CannonFree(x, y, CANNON_GAP_TIGHT) && CannonFree(x, wallY - 12, CANNON_GAP_TIGHT)
        if (openAt[2] > wallY - 60 && Abs(openAt[1] - x) < g.cw / 2 + 12)      ; the way in is at the bottom: not in it
            free := false
        for t in tried
            free := free && Abs(t - x) >= 14
        for pt in path
            free := free && (pt[1] - x) ** 2 + (pt[2] - y) ** 2 >= CANNON_PATH_MIN ** 2
        if (free) {
            for dir in ["left", "right"] {
                a := dir = "left" ? x - WALL_CANNON_LONG : x + 10, b := dir = "left" ? x - 10 : x + WALL_CANNON_LONG
                seen := 0, score := 0, keys := []
                for w in walls {
                    part := Min(b, w.x + g.cw / 2) - Max(a, w.x - g.cw / 2)
                    if (part < 20)
                        continue
                    seen += part, score += covered.Has(w.key) ? part * 0.4 : part, keys.Push(w.key)
                }
                score += (openAt[1] < x) = (dir = "left") ? 10 : 0
                if (seen >= WALL_CANNON_MIN && (!best || score > best.score))
                    best := { x: x, y: y, wallY: wallY, dir: dir, score: score, keys: keys }
            }
        }
        x += 6
    }
    return best
}

; The gummy balls: key, R once if its band goes the wrong way, click, Q.
; Red square (refused) or yellow band (too far, the ball would be lost):
; another spot.
PlaceStadiumGummies(g, wayIn, openAt, paths := 0) {
    if !DefenseLeft(R_GUMMY_COUNT) {
        WallLog("gummy balls: none on the 5th Defense card")
        return 0
    }
    WallLog("gummy balls (key after 0):")
    global gummyOutFails
    placed := 0, n := 0, lines := [], tried := [], tooFar := 10 ** 6, outs := 0
    while (placed < GUMMY_MAX && n < GUMMY_TRIES && DefenseLeft(R_GUMMY_COUNT)) {
        s := outs < GUMMY_OUT_TRIES && gummyOutFails < GUMMY_OUT_FAILS ? GummyOutside(g, wayIn, paths, tried) : 0
        if (out := IsObject(s))
            outs++
        else if !(s := GummySpot(g, wayIn, openAt, paths, lines, tried, tooFar))
            break
        n++, tried.Push([s.x, s.y])
        what := "   gummy ball at " s.x "," s.y " " (s.vertical ? "up-down" : "left-right") ", " (out ? "before the way in" : Round(s.len) " px between two walls")
            . ", path " Round(s.far) " px from the base"
        HoverPoint(s.x, s.y)
        PictureWait(80)
        ground := GummyColors(s.x, s.y), before := WallCountMask(R_GUMMY_COUNT)
        SendGameKey(STADIUM_GUMMY_KEY)
        Sleep(WALL_QUICK_KEY_WAIT)
        color := TurnGummy(s.x, s.y, s.vertical, ground, &how)
        square := GummySquare(s.x, s.y)
        if (out && (color != "pink" || square != "blue")) {        ; nothing known of the walls there: only what the game shows for sure
            SendGameKey("q")
            Sleep(WALL_QUICK_CLICK_WAIT)
            gummyOutFails++
            WallLog(what " (" how ", " (square = "" ? "square not read" : square " square") "): not clicked")
            continue
        }
        if (color = "yellow" || square = "red") {
            SendGameKey("q")
            Sleep(WALL_QUICK_CLICK_WAIT)
            if (square != "red")
                tooFar := Min(tooFar, s.len)
            WallLog(what " (" how "): " (square = "red" ? "red square, refused there" : "yellow band, too far") ", not clicked")
            continue
        }
        PlaceClick(s.x, s.y)
        Sleep(WALL_QUICK_CLICK_WAIT)
        SendGameKey("q")
        PictureWait(WALL_QUICK_CLICK_WAIT + WALL_COUNT_WAIT)
        ok := WallCountChange(before, R_GUMMY_COUNT)
        WallLog(what " (" how ", " (square = "" ? "square not read" : square " square") ")" (ok = 0 ? ": refused" : ""))
        if out
            gummyOutFails := ok = 0 ? gummyOutFails + 1 : 0
        if (ok != 0)
            placed++, out ? 0 : lines.Push(s)
    }
    path := placed ? SaveDebugCapture("StadiumGummy", , STADIUM_WALL_CAPTURES) : ""
    WallLog("   " placed " gummy ball(s) placed, " n " spot(s) tried" (path != "" ? " (capture: " path ")" : ""))
    return placed
}

; Across the arrows just before the way in. The launcher is on them, or beside them if a defense is there.
; { x, y, vertical, pos, len: 0 (not known), far: px from the base to the path }, 0 if none
GummyOutside(g, wayIn, paths, tried) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, best := 0
    if !IsObject(paths)
        return 0
    for way in paths {
        if ((way.ex - wayIn[1]) ** 2 + (way.ey - wayIn[2]) ** 2 > STATUE_WAY_NEAR ** 2)
            continue
        for pt in way.pts {
            far := Sqrt((pt[1] - ox) ** 2 + (pt[2] - oy) ** 2), off := Abs(far - GUMMY_OUT_FIRST)
            if (far < GUMMY_OUT[1] || far > GUMMY_OUT[2] || (best && off >= best.off) || !OutsideWalls(g, pt[1], pt[2]))
                continue
            across := 0, along := 0, n := 0                ; the way the path goes there
            for q in way.pts
                if ((q[1] - pt[1]) ** 2 + (q[2] - pt[2]) ** 2 <= 30 ** 2)
                    across += Abs(q[1] - pt[1]), along += Abs(q[2] - pt[2]), n++
            if (n < 5)
                continue
            vertical := across > along
            for shift in [0, 24, -24, 40, -40] {
                x := Round(pt[1] + (vertical ? 0 : shift)), y := Round(pt[2] + (vertical ? shift : 0))
                if (y > GUMMY_OUT_BOTTOM || !OutsideWalls(g, x, y) || NoDefenseThere(x, y) || !CannonFree(x, y, GUMMY_LAUNCHER_GAP))
                    continue
                ok := true
                for s in tried                             ; another line, not the same one from another place
                    ok := ok && Abs(vertical ? s[1] - x : s[2] - y) >= GUMMY_LINE_GAP - 8
                if !ok
                    continue
                best := { x: x, y: y, vertical: vertical, pos: vertical ? x : y, len: 0, off: off, far: far }
                break
            }
        }
    }
    return best
}

; Outside the ring of walls, or in a corner square left outside
OutsideWalls(g, x, y) => Max(Abs(x - g.cx) - 2 * g.cw, Abs(y - g.cy) - 2 * g.ch) >= 20 || InRingSquare(g, stadiumOut, x, y, -8)

; The best spot left for a ball: the line that meets the most of the enemies'
; path for its length (short = it comes back often), far from the base,
; between two walls or rocks of the ring.
; { x, y, vertical, pos, len: between the two walls, far: px from the base to the path it meets }, 0 if none
GummySpot(g, wayIn, openAt, paths, lines, tried, maxLen := 10 ** 6) {
    s := GummyInside(g, wayIn, openAt, paths, lines, tried, maxLen, GUMMY_LINE_GAP, CANNON_GAP_TIGHT)
    if (lines.Length && (!s || s.far < GUMMY_BASE))              ; nothing else far from the base: closer to the first ball's line
        if ((near := GummyInside(g, wayIn, openAt, paths, lines, tried, maxLen, GUMMY_LINE_TIGHT, GUMMY_LAUNCHER_GAP)) && (!s || near.far > s.far))
            return near
    return s
}

GummyInside(g, wayIn, openAt, paths, lines, tried, maxLen, lineGap, defenseGap) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, path := WayInPath(g, paths, wayIn)
    loop 11                                    ; the opening to the way in
        path.Push([openAt[1] + (wayIn[1] - openAt[1]) * (A_Index - 1) / 10, openAt[2] + (wayIn[2] - openAt[2]) * (A_Index - 1) / 10])
    ; one point for each 8x8 px of the path
    cells := Map(), pts := []
    for pt in path
        cells[Round(pt[1] / 8) * 1000 + Round(pt[2] / 8)] := true
    for k in cells {
        px := (k // 1000) * 8, py := Mod(k, 1000) * 8
        d := Sqrt((px - ox) ** 2 + (py - oy) ** 2)
        pts.Push([px, py, d < GUMMY_BASE ? 0.02 : 1 + 2 * Min(1, (d - GUMMY_BASE) / GUMMY_DEEP), d])
    }
    best := 0
    for vertical in [true, false] {
        size := vertical ? g.cw : g.ch, along := vertical ? g.ch : g.cw
        mid := vertical ? g.cx : g.cy, start := vertical ? g.cy : g.cx
        loop 4 {
            lane := A_Index - 3, from := mid + lane * size
            ; the free squares in a row between two rocks / ring sides
            first := -2
            while (first <= 1) {
                if ShutSquare(vertical ? lane "," first : first "," lane) {
                    first++
                    continue
                }
                last := first
                while (last < 1 && !ShutSquare(vertical ? lane "," (last + 1) : (last + 1) "," lane))
                    last++
                a := start + first * along, b := start + (last + 1) * along, next := last + 2
                ; the enemies' opening at one end: nothing to bounce on
                c := from + size / 2
                if (GummyAtOpening(vertical ? c : a, vertical ? a : c, openAt) || GummyAtOpening(vertical ? c : b, vertical ? b : c, openAt)) {
                    first := next
                    continue
                }
                if (vertical && first = -2)
                    a += GUMMY_TOP_DY
                pos := Round(from + 18)
                while (pos <= from + size - 18) {
                    if (Abs(pos - (vertical ? ox : oy)) >= GUMMY_CORE && b - a < maxLen) {
                        if ((s := GummyOnLine(g, vertical, pos, a, b, pts, lines, tried, lineGap, defenseGap)) && (!best || s.score > best.score))
                            best := s
                    }
                    pos += 6
                }
                first := next
            }
        }
    }
    return best
}

GummyAtOpening(x, y, openAt) => (x - openAt[1]) ** 2 + (y - openAt[2]) ** 2 < 35 ** 2

; The best place for the launcher on one line (x = pos or y = pos, from a to
; b), 0 if none: not on a defense, beside the path if there is room
GummyOnLine(g, vertical, pos, a, b, pts, lines, tried, lineGap, defenseGap) {
    for l in lines
        if (l.vertical = vertical && Abs(l.pos - pos) < lineGap)
            return 0
    hits := 0, met := 0, far := 0
    for pt in pts {
        at := vertical ? pt[2] : pt[1]
        if (Abs((vertical ? pt[1] : pt[2]) - pos) <= GUMMY_WIDTH && at > a + 5 && at < b - 5)
            hits += pt[3], met++, far := Max(far, pt[4])
    }
    if (met < 2)
        return 0
    best := 0, at := a + GUMMY_END
    while (at <= b - GUMMY_END) {
        x := Round(vertical ? pos : at), y := Round(vertical ? at : pos), at += 6
        if (NoDefenseThere(x, y) || !CannonFree(x, y, defenseGap))
            continue
        ok := true
        for s in tried
            ok := ok && (s[1] - x) ** 2 + (s[2] - y) ** 2 >= 14 ** 2
        if !ok
            continue
        near := 10 ** 9
        for pt in pts
            near := Min(near, (pt[1] - x) ** 2 + (pt[2] - y) ** 2)
        score := 100 * hits / (b - a) * (near >= GUMMY_PATH_MIN ** 2 ? 1 : 0.8)
        if (!best || score > best.score)
            best := { x: x, y: y, vertical: vertical, pos: pos, len: b - a, score: score, far: far }
    }
    return best
}

; Turns the ball held at the mouse until its band goes up-down (vertical) or
; left-right. "pink", "yellow" or "" (band not read: R counted from the last
; cannon's side, the game keeps the same side from one defense to the next)
TurnGummy(x, y, vertical, ground, &how) {
    global cannonAimed, gummyShots
    start := A_TickCount, pressed := 0, reads := ""
    while (!(r := GummyBand(x, y, ground)) && A_TickCount - start < GUMMY_WAIT)
        Sleep(50)
    loop {
        if (r && r.vertical != GummyUpDown(cannonAimed))       ; the screen is right
            cannonAimed := CANNON_TURNS[Mod(ArrayIndexOf(CANNON_TURNS, cannonAimed), 4) + 1]
        reads .= (reads = "" ? "" : ", ") (r ? (r.vertical ? "up-down" : "left-right") : (GummyUpDown(cannonAimed) ? "up-down" : "left-right") "?")
        if (GummyUpDown(cannonAimed) = vertical || pressed >= 4)
            break
        SendGameKey("r down")
        Sleep(CANNON_R_HOLD)
        SendGameKey("r up")
        pressed++, cannonAimed := CANNON_TURNS[Mod(ArrayIndexOf(CANNON_TURNS, cannonAimed), 4) + 1]
        ; until it shows the new way
        start := A_TickCount
        loop {
            Sleep(60)
            r := GummyBand(x, y, ground)
        } until ((r && r.vertical = vertical) || A_TickCount - start >= GUMMY_WAIT)
    }
    how := pressed " R, band " reads (r ? ", " r.color : "")
    if (gummyShots++ < CANNON_TURN_SHOTS)
        SaveDebugCapture("StadiumGummyTurn", , STADIUM_WALL_CAPTURES)
    return r ? r.color : ""
}

GummyUpDown(dir) => dir = "up" || dir = "down"

; The square under the launcher held at the mouse: "blue" = allowed, "red" =
; refused, "" = can't tell (19/12 14:19: 44-117 px light blue, or 115 px red)
GummySquare(x, y) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, blue := 0, red := 0
    ft.ScreenShot(x - 28 + sx, y - 18 + sy, x + 18 + sx, y + 18 + sy)
    loop 37 {
        py := y - 19 + A_Index
        loop 47 {
            c := ft.GetColor(x - 29 + A_Index + sx, py + sy, 0), r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF, b := c & 0xFF
            blue += r <= 130 && gr >= 190 && b >= 190
            red += r >= 190 && gr <= 40 && b <= 90        ; not the red texts (green 48-70)
        }
    }
    return blue >= 20 && blue > red ? "blue" : red >= 40 && blue < 10 ? "red" : ""
}

; The colours around the mouse, on the 4 sides: [side][step][across]
GummyColors(x, y) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, all := Map()
    ft.ScreenShot(Max(0, x - 92) + sx, Max(0, y - 92) + sy, Min(799, x + 92) + sx, Min(599, y + 92) + sy)
    for dir, v in Map("up", [0, -1], "down", [0, 1], "left", [-1, 0], "right", [1, 0]) {
        rows := []
        loop 17 {
            d := 20 + A_Index * 4, row := []
            loop 13 {
                w := (A_Index - 7) * 2, px := x + v[1] * d + (v[1] ? 0 : w), py := y + v[2] * d + (v[2] ? 0 : w)
                row.Push(px < 0 || py < 0 || px > 799 || py > 599 ? -1 : ft.GetColor(px + sx, py + sy, 0))
            }
            rows.Push(row)
        }
        all[dir] := rows
    }
    return all
}

; The band of the ball held at the mouse: see-through, so what got more pink
; or more yellow than the ground. { vertical, color }, 0 if not read
GummyBand(x, y, ground) {
    look := GummyColors(x, y), part := Map(), color := Map()
    for dir, rows in look {
        steps := 0, pink := 0, yellow := 0
        for i, row in rows {
            n := 0, p := 0, q := 0
            for j, c in row {
                o := ground[dir][i][j]
                if (c < 0 || o < 0)
                    continue
                r1 := (o >> 16) & 0xFF, g1 := (o >> 8) & 0xFF, b1 := o & 0xFF
                if (r1 - g1 >= 140 || r1 >= 215)       ; already that pink, or white: it can't show there
                    continue
                r2 := (c >> 16) & 0xFF, g2 := (c >> 8) & 0xFF, b2 := c & 0xFF, n++
                p += (r2 - g2) - (r1 - g1) >= 20 && b2 - b1 >= 5
                q += (r2 - b2) - (r1 - b1) >= 30 && g2 - g1 >= 10
            }
            if (n < 5)
                continue
            steps++, pink += p >= n * 0.5, yellow += q >= n * 0.5
        }
        part[dir] := steps >= 5 ? Max(pink, yellow) / steps : 0, color[dir] := yellow > pink ? "yellow" : "pink"
    }
    v := part["up"] >= part["down"] ? "up" : "down", h := part["left"] >= part["right"] ? "left" : "right"
    best := part[v] >= part[h] ? v : h
    if (part[best] < GUMMY_BAND_PART || Abs(part[v] - part[h]) < 0.2)
        return 0
    return { vertical: best = v, color: color[best] }
}

; No tower, statue or cannon that close
CannonFree(x, y, gap) {
    for s in defenseSpots
        if ((s[1] - x) ** 2 + (s[2] - y) ** 2 < gap ** 2)
            return false
    return true
}

; On one of our decoys, towers or cannons: no unit goes there (CoordAlreadyTested, Placement.ahk)
OnOwnDefense(x, y) => InStadiumMatch() && (!CannonFree(x, y, DEFENSE_UNIT_GAP) || OnCrossWall(x, y))

; One cannon: key 0, turned, click, Q. wallY: a wall's line under it, moved as
; close to it as the game allows (its zone is blue there, red when refused); y
; is then the height used. Returns the counter's answer: 1 placed, 0 refused,
; -1 not readable.
PlaceCannon(x, yIn, dir, wallY, &how, gapFrom := 0) {
    y := IsObject(yIn) ? %yIn% : yIn
    before := WallCountMask(R_CANNON_COUNT)
    HoverPoint(x, y)
    PictureWait(60)
    empty := CannonLook(x, y), ground := CannonZone(x, y)
    SendGameKey(STADIUM_CANNON_KEY)
    Sleep(WALL_QUICK_KEY_WAIT)
    how := TurnCannon(x, y, dir, empty, ground)
    if wallY {
        ; the closest square to the wall that is not red (refused)
        y := wallY - WALL_CANNON_GAPS[WALL_CANNON_GAPS.Length]
        for gap in WALL_CANNON_GAPS {
            if (gap < gapFrom)
                continue
            HoverPoint(x, wallY - gap)
            PictureWait(90)
            square := GummySquare(x, wallY - gap)
            if (square != "red") {             ; not read (a text over it): clicked, the counter tells
                y := wallY - gap, how .= ", " gap " px from the wall, " (square = "" ? "square not read" : square " square")
                break
            }
        }
        HoverPoint(x, y)
        if IsObject(yIn)
            %yIn% := y
    }
    PlaceClick(x, y)
    Sleep(WALL_QUICK_CLICK_WAIT)
    SendGameKey("q")
    PictureWait(WALL_QUICK_CLICK_WAIT + WALL_COUNT_WAIT)
    return WallCountChange(before, R_CANNON_COUNT)
}
; Turns the cannon held at the mouse until it looks to dir. Returns what was
; seen, for the log. ground: the blue points already there before the key.
TurnCannon(x, y, dir, empty, ground) {
    global cannonTurnShots, cannonAimed
    start := A_TickCount, look := CannonLook(x, y)
    while (CannonChange(empty, look) < CANNON_MOVED && A_TickCount - start < CANNON_HELD_WAIT) {
        HoverPoint(x + Mod(A_Index, 2), y)        ; a small move: the game draws the cannon at the mouse
        Sleep(60)
        look := CannonLook(x, y)
    }
    held := CannonChange(empty, look), start := A_TickCount
    while ((seen := HeldCannonDir(x, y, ground)) = "" && A_TickCount - start < CANNON_ZONE_WAIT)
        Sleep(60)
    from := seen != "" ? seen : cannonAimed, sure := seen != "", now := from, pressed := 0
    ; never read: 4 R at most to get one reading (4 R = back where it was)
    while ((now != dir || (!sure && pressed < 4)) && pressed < CANNON_R_MAX) {
        loop CANNON_R_TRIES {
            SendGameKey("r down")
            Sleep(CANNON_R_HOLD)
            SendGameKey("r up")
            Sleep(CANNON_R_WAIT)
            pressed++
            after := CannonLook(x, y), part := CannonChange(look, after), look := after
            if ((seen := HeldCannonDir(x, y, ground)) != "") {
                if (seen = now) {                  ; not turned yet on the screen? read once more
                    Sleep(CANNON_R_WAIT)
                    seen := HeldCannonDir(x, y, ground)
                }
                break
            }
            if (held < CANNON_MOVED || part >= Max(0.02, held / 4))
                break
        }
        if (seen != "")
            now := seen, sure := true
        else
            now := CANNON_TURNS[Mod(ArrayIndexOf(CANNON_TURNS, now), 4) + 1]
    }
    cannonAimed := now
    if (cannonTurnShots++ < CANNON_TURN_SHOTS)
        SaveDebugCapture("StadiumCannonTurn", , STADIUM_WALL_CAPTURES)
    return "it looked " from (sure ? "" : "?") ", " pressed " R, now " now (seen != "" ? " (read)" : " (counted)")
}

; The blue points around a client point (the cannon's shooting zone is blue)
CannonZone(x, y) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, r := CANNON_ZONE_LOOK
    k := CANNON_ZONE_STEP                     ; always the same points: two looks from two places can be compared
    x1 := Ceil(Max(170, x - r) / k) * k, y1 := Ceil(Max(60, y - r) / k) * k, x2 := Min(640, x + r), y2 := Min(485, y + r)
    ft.ScreenShot(x1 + sx, y1 + sy, x2 + sx, y2 + sy)
    pts := Map(), py := y1
    while (py <= y2) {
        px := x1
        while (px <= x2) {
            c := ft.GetColor(px + sx, py + sy, 0), cr := (c >> 16) & 0xFF, cg := (c >> 8) & 0xFF, cb := c & 0xFF
            if (cg - cr >= CANNON_ZONE_BLUE && cb >= 100 && cb - cg >= 15)
                pts[py * 1000 + px] := true
            px += CANNON_ZONE_STEP
        }
        py += CANNON_ZONE_STEP
    }
    return pts
}

; Where the cannon held at the mouse looks: "left", "up"... or "" (not sure).
; The game draws its shooting zone on the ground, a big blue rectangle that
; starts at the cannon (about 210 x 120 px): the side its middle is on.
HeldCannonDir(x, y, ground) {
    n := 0, tx := 0, ty := 0
    for k in CannonZone(x, y)
        if !ground.Has(k)
            n++, tx += Mod(k, 1000) - x, ty += k // 1000 - y
    if (n < CANNON_ZONE_MIN)
        return ""
    tx /= n, ty /= n
    if (Max(Abs(tx), Abs(ty)) < 18 || Max(Abs(tx), Abs(ty)) < 1.5 * Min(Abs(tx), Abs(ty)))
        return ""
    return Abs(tx) > Abs(ty) ? (tx < 0 ? "left" : "right") : (ty < 0 ? "up" : "down")
}
; The mouse on a client point, no click (it moves 1 px: Roblox sees it)
HoverPoint(x, y) {
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModeMouse
    CoordMode("Mouse", "Screen")
    try MouseMove(ox + x, oy + y, 0)
    finally CoordMode("Mouse", mode)
    Sleep(10)
    MouseMove(1, 0, 0, "R")
}

; Grey levels around a client point (every 2nd pixel)
CannonLook(x, y) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, r := CANNON_LOOK, list := []
    ft.ScreenShot(x - r + sx, y - r + sy, x + r + sx, y + r + sy)
    loop r + 1 {
        py := y - r + (A_Index - 1) * 2
        loop r + 1 {
            c := ft.GetColor(x - r + (A_Index - 1) * 2 + sx, py + sy, 0)
            list.Push((((c >> 16) & 0xFF) * 3 + ((c >> 8) & 0xFF) * 6 + (c & 0xFF)) // 10)
        }
    }
    return list
}

; Part of the pixels that changed between two looks
CannonChange(a, b) {
    n := 0
    for i, v in a
        n += Abs(v - b[i]) >= 25
    return n / a.Length
}

; True when the base is in front of a cannon there
CannonAtBase(x, y, dir, ox, oy) {
    ahead := dir = "left" ? x - ox : dir = "right" ? ox - x : dir = "up" ? y - oy : oy - y
    return ahead > 0 && Abs(dir = "left" || dir = "right" ? y - oy : x - ox) < CANNON_BASE_SIDE
}


; Cannon spots [x, y, direction, path points in front, score, in the path], best
; first: beside the path (on: in it, on the arrows), out of the circle, inside the walls; the direction with the most of
; the path in front of it, turned toward where the enemies come from (user
; 18/12/2026: "look where they come from"): the path from the bottom left =
; to the left or down, never to the right or up.
CannonSpots(g, paths, wayIn, openAt, maxDist := CANNON_PATH_MAX, gap := CANNON_GAP, need := 2, on := false, fromBase := STATUE_DIST) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, path := WayInPath(g, paths, wayIn)
    arrows := on ? WayArrows(g, paths, wayIn) : [], step := on ? 6 : 10
    loop 11                                    ; the opening to the way in
        path.Push([openAt[1] + (wayIn[1] - openAt[1]) * (A_Index - 1) / 10, openAt[2] + (wayIn[2] - openAt[2]) * (A_Index - 1) / 10])
    ; where they come from: the path's points far from the circle, seen from it
    fx := 0, fy := 0, far := 0
    for pt in path
        far := Max(far, (pt[1] - ox) ** 2 + (pt[2] - oy) ** 2)
    for pt in path
        if ((pt[1] - ox) ** 2 + (pt[2] - oy) ** 2 >= far * 0.6)
            fx += pt[1] - ox, fy += pt[2] - oy
    fl := Max(1, Sqrt(fx * fx + fy * fy)), fx /= fl, fy /= fl
    facing := Map("left", -fx, "right", fx, "up", -fy, "down", fy)
    edge := on ? CANNON_ON_EDGE : 25, cand := [], y := g.cy - 2 * g.ch + edge
    ; around the circle the path is not worth aiming at (the shot ends on it)
    aim := []
    for pt in path
        if ((pt[1] - ox) ** 2 + (pt[2] - oy) ** 2 >= (STATUE_DIST - 20) ** 2)
            aim.Push(pt)
    while (y <= g.cy + 2 * g.ch - edge) {
        x := g.cx - 2 * g.cw + edge
        while (x <= g.cx + 2 * g.cw - edge) {
            if ((x - ox) ** 2 + (y - oy) ** 2 >= fromBase ** 2 && !NoDefenseThere(x, y) && !NotInside(g, x, y)) {
                near := 10 ** 9, hit := Map("left", 0, "down", 0, "right", 0, "up", 0)
                for pt in on ? arrows : path
                    near := Min(near, (pt[1] - x) ** 2 + (pt[2] - y) ** 2)
                for pt in (on ? near <= CANNON_ON_PATH ** 2 : near >= CANNON_PATH_MIN ** 2 && near <= maxDist ** 2) ? aim : [] {
                    dx := pt[1] - x, dy := pt[2] - y
                    side := dx < 0 ? "left" : "right"
                    if (Abs(dx) <= CANNON_RANGE && Abs(dy) <= (facing[side] >= 0.85 ? CANNON_BEAM_FACING : CANNON_BEAM))
                        hit[side]++
                    side := dy < 0 ? "up" : "down"
                    if (Abs(dy) <= CANNON_RANGE && Abs(dx) <= (facing[side] >= 0.85 ? CANNON_BEAM_FACING : CANNON_BEAM))
                        hit[side]++
                }
                best := "", score := 0
                for dir, k in hit
                    if (!CannonAtBase(x, y, dir, ox, oy) && facing[dir] >= CANNON_FACING_MIN && k * facing[dir] ** 2 > score)
                        best := dir, score := k * facing[dir] ** 2
                if (best != "")
                    cand.Push([Round(x), Round(y), best, hit[best], score - Sqrt(near) / (on ? 4 : 20), on])
            }
            x += step
        }
        y += step
    }
    spots := []
    while (spots.Length < CANNON_TRIES) {
        best := 0
        for c in cand {
            if (best && c[5] <= best[5])
                continue
            free := true
            for list in [defenseSpots, spots]
                for s in list
                    free := free && (c[1] - s[1]) ** 2 + (c[2] - s[2]) ** 2 >= gap ** 2
            if free
                best := c
        }
        if !best
            break
        spots.Push(best)
    }
    if (spots.Length < need && gap > CANNON_GAP_TIGHT)
        return CannonSpots(g, paths, wayIn, openAt, maxDist, CANNON_GAP_TIGHT, need, on, fromBase)
    if (on && need = 2 && spots.Length = 1) {                       ; the best spot alone takes all the room: the best two together
        two := 0
        for i, a in cand
            if CannonFree(a[1], a[2], gap)
                for j, b in cand
                    if (j > i && (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2 >= gap ** 2 && (!two || a[5] + b[5] > two[1][5] + two[2][5]) && CannonFree(b[1], b[2], gap))
                        two := a[5] >= b[5] ? [a, b] : [b, a]
        if two
            return two
    }
    if (!on && spots.Length < need && maxDist < CANNON_RANGE)      ; rocks and defenses everywhere near the path: farther
        return CannonSpots(g, paths, wayIn, openAt, CANNON_RANGE, gap, need)
    return spots
}

; In a ring square read as a rock (15 px around it too)
OnStadiumRock(g, x, y, gap := 15) => InRingSquare(g, stadiumRocks, x, y, gap)
; The same, or in a corner left outside the walls: no cannon, tower or decoy there
NotInside(g, x, y, gap := 15) => OnStadiumRock(g, x, y, gap) || InRingSquare(g, stadiumOut, x, y, gap)
InRingSquare(g, squares, x, y, gap) {
    for k in squares {
        q := StrSplit(k, ",")
        if (x > g.cx + q[1] * g.cw - gap && x < g.cx + (q[1] + 1) * g.cw + gap && y > g.cy + q[2] * g.ch - gap && y < g.cy + (q[2] + 1) * g.ch + gap)
            return true
    }
    return false
}

; On the line of a wall of the cross's corners, closer to the base than the others: no unit there
; (the wall could not be placed again, a click on the unit would open the wall)
global WALL_UNIT_GAP := 14       ; px
OnCrossWall(x, y) {
    if (!stadiumOut.Count || !IsObject(g := stadiumWallGrid))
        return false
    for list in [stadiumWalls, wallToBuy]
        for w in list
            for k in stadiumOut {
                q := StrSplit(k, ",")
                if (SideOfSquare(w.key, Integer(q[1]), Integer(q[2])) && Abs(w.vertical ? x - w.x : y - w.y) < WALL_UNIT_GAP
                    && Abs(w.vertical ? y - w.y : x - w.x) < (w.vertical ? g.ch : g.cw) / 2 + 6)
                    return true
            }
    return false
}

; The mines (3rd Defense, key 9). Climb and Fight: one behind each wall, then a 2nd one, a
; 3rd one... until the card is at 0. Survival: PlaceSurvivalMines
PlaceStadiumMines(g, openAt, paths := 0, start := 0) {
    if !DefenseLeft(R_MINE_COUNT) {
        WallLog("mines: none on the 3rd Defense card")
        return 0
    }
    if StadiumPlaysSurvival()
        return PlaceSurvivalMines(g, openAt, paths, start)
    WallLog("mines (key " STADIUM_MINE_KEY "):")
    n := 0, placed := PlaceMinesAtWalls(g, openAt, paths, start, &n, 99, 3)
    if !placed                                 ; no wall to put them behind (27/12/2026: 5 mines left in hand)
        placed := PlaceMinesOnPath(g, openAt, paths, start, &n, 99)
    WallLog("   " placed " mine(s) placed, " n " tries" (DefenseLeft(R_MINE_COUNT) ? ", some left" : ", none left"))
    return placed
}

; ---------- Survival: the mines are spent with care (see MINE_HELD) ----------
; path: how many were placed on it, behind: behind the walls, walls: side -> [x, y] of the mine
; behind that wall, due: sides whose wall has just fallen, tries: sides with no room for one, out:
; where the path comes from (PathMineSpots), since: end of the placement
NewMines() => { at: [], path: 0, behind: 0, walls: Map(), due: Map(), tries: Map(), out: 0, since: 0 }

; How many mines this match has, whatever is left of them: 12 alone or with 1 other player, 7
; with 2, 5 with 3 (level 5, 24/12/2026; the number goes up when a player leaves). Another
; number (a lower level): 12 if it has two figures, else 6
MinesTotal() {
    s := WallCountMask(R_MINE_COUNT), wide := R_MINE_COUNT[3] - R_MINE_COUNT[1] + 1, n := 0
    Lit(col, row) => col >= 0 && col < wide && SubStr(s, row * wide + col + 1, 1) = "1"
    loop 7 {
        col := A_Index - 1
        loop StrLen(s) // wide
            n += Lit(col, A_Index - 1)
    }
    if (n >= 3)
        return 12
    best := 6, least := MINE_SIGN_APART + 1
    for total, sign in MINE_SIGNS
        for dx in [0, 1, -1]
            for dy in [0, 1, -1] {
                apart := 0
                for row, line in StrSplit(sign, " ")
                    loop parse line
                        apart += Lit(24 + dx + A_Index - 1, 14 + dy + row - 1) != (A_LoopField = "1")
                if (apart < least)
                    least := apart, best := total
            }
    return best
}

; Mines that should go on the ground now: [on the path, behind the walls]; the others stay in hand
MinesToPlace() {
    if MineLate()
        return [99, 99]
    total := MinesTotal(), m := stadiumMines
    if !stadiumWalls.Length                    ; no wall to follow: nothing to keep them for
        return [Max(0, total - m.path - m.behind), 0]
    now := total - Min(MINE_HELD_MAX, Round(total * MINE_HELD))
    path := Max(1, Round(now * (stadiumJoins ? MINE_PATH_JOINED : MINE_PATH_PART)))
    path := Max(0, path - m.path), left := Max(0, now - m.path - m.behind)
    return [Min(path, left), Max(0, left - path)]
}

; The end of the match is near: MINE_LATE_BEFORE waves before the one that 3 of the last matches
; out of 4 went past
MineLate() {
    if !stadiumMines.since
        return false
    return survivalWave ? survivalWave >= MineLateWave() : A_TickCount - stadiumMines.since >= MINE_LATE_TIME
}

MineLateWave() {
    SurvivalWavesLoad()
    if (survivalWaves.Length < MINE_LATE_GAMES)
        return MINE_LATE_WAVE
    waves := StrSplit(Sort(JoinList(survivalWaves, ","), "N D,"), ",")
    return Max(1, waves[Ceil(waves.Length / 4)] - MINE_LATE_BEFORE)
}

; The mines that go on the ground now, where this map needs them; near the end, all those in hand:
; where that kind of match is lost first (the path; in another player's match, the walls)
PlaceSurvivalMines(g, openAt, paths, start) {
    todo := MinesToPlace(), late := MineLate(), n := 0, placed := 0
    WallLog("mines (key " STADIUM_MINE_KEY "): " MinesTotal() " in this match, " (late ? "all those in hand now"
        : todo[1] " to place on the path, " todo[2] " behind the walls far from the opening, the others stay in hand"))
    for walls in (late && stadiumJoins ? [true, false] : [false, true]) {
        if walls {
            most := late ? todo[2] : todo[1] + todo[2] - placed      ; no room for all of them on the path (two rocks beside it): the walls get them
            put := PlaceMinesAtWalls(g, openAt, paths, start, &n, most, late ? 3 : 1), placed += put
            if (!late && put && put < most)                          ; one for each: then a 2nd one
                placed += PlaceMinesAtWalls(g, openAt, paths, start, &n, most - put, 2)
        } else
            placed += PlaceMinesOnPath(g, openAt, paths, start, &n, todo[1])
    }
    WallLog("   " placed " mine(s) placed, " n " tries" (DefenseLeft(R_MINE_COUNT) ? ", some in hand" : ", none left"))
    return placed
}

; A wall fell for sure (it was just placed again, the counter went down): the enemies went through,
; the mine that was behind it is used up most of the time
WallFell(w) {
    if !StadiumPlaysSurvival()
        return
    stadiumMines.due[w.key] := A_TickCount
    if stadiumMines.tries.Has(w.key)
        stadiumMines.tries.Delete(w.key)
}

; Half of its life lost or more, and still losing it (WallHurtLook)
WallBadlyHurt(w) => w.HasOwnProp("hurtLooks") && w.hurtLooks >= WALL_HURT_LOOKS && A_TickCount - w.hurtAt <= WALL_HURT_KEEP && w.hurtLife <= WALL_HURT_PART

; One of the mines in hand behind a wall that has just fallen, else behind a badly hurt one that has
; none. A mine still there: its spot is red, none is spent. One per look at the walls. Returns true
; when the mine key was pressed.
MineWeakWalls() {
    global mineWeakNext
    m := stadiumMines, weak := 0
    if (!STADIUM_MINE_ON || !m.since || A_TickCount < mineWeakNext || !wallVoteGone || !StadiumPlaysSurvival())
        return false
    for w in stadiumWalls {
        if (m.tries.Has(w.key) && m.tries[w.key] >= MINE_WEAK_TRIES)
            continue
        if m.due.Has(w.key) {
            weak := w
            break
        }
        if (!weak && !m.walls.Has(w.key) && WallBadlyHurt(w))
            weak := w
    }
    if (!weak || UnitClickDueWithin(2 * WALL_FIX_MARGIN))
        return false
    if !DefenseLeft(R_MINE_COUNT) {
        mineWeakNext := A_TickCount + MINE_WEAK_REST
        return false
    }
    if StadiumEndScreen() {
        ForgetStadiumWalls()
        return false
    }
    key := weak.key, fell := m.due.Has(key), had := m.walls.Has(key) || MineShared(stadiumWallGrid, weak), points := had ? [m.walls[key]] : []
    if !had
        loop 3
            points.Push(MinePoints(stadiumWallGrid, weak, A_Index)*)
    ok := points.Length ? PlaceMine(points, &at, &square) : 0
    text := "mine in hand, behind wall " key " (" (fell ? "it has just fallen" : "about " Round(weak.hurtLife * 100) " % of its life left") ")"
    if ok
        m.walls[key] := at, m.behind++, m.at.Push(at), WallLog(text ": at " at[1] "," at[2] (DefenseLeft(R_MINE_COUNT) ? ", some left in hand" : ", the last one"))
    else if had
        WallLog(text ": the one placed there is still there")
    else
        m.tries[key] := (m.tries.Has(key) ? m.tries[key] : 0) + 1, WallLog(text ": no room for it")
    if (fell && (ok || had))
        m.due.Delete(key)
    return points.Length > 0
}

; One mine behind each wall, the farthest from the opening first; turns: then a 2nd one beside it,
; a 3rd one. "most" of them at most. Returns how many were placed, n goes up by the tries
PlaceMinesAtWalls(g, openAt, paths, start, &n, most, turns) {
    lists := MineWalls(g, openAt, paths), placed := 0, tries := 0, left := true
    if most
        WallLog("   behind the walls: " lists[1].Length " far from the path, " lists[2].Length " other(s) for the mines left")
    for list in lists {
        loop turns {
            turn := A_Index
            for w in list {
                if (!left || placed >= most || tries >= MINE_TRIES || (!placed && tries >= 6) || (start && A_TickCount - start > MINE_TIME_MAX))
                    break 3
                if (turn = 1 && (stadiumMines.walls.Has(w.key) || (turns = 1 && MineShared(g, w))))
                    continue
                points := MinePoints(g, w, turn)
                if !points.Length
                    continue
                tries++, ok := PlaceMine(points, &at, &square)
                WallLog("   mine at " at[1] "," at[2] " (behind wall " w.key ", " (square = "" ? "square not read" : square " square") ")"
                    . (ok = 0 ? ": refused" : ""))
                if (ok = 0)
                    continue
                placed++, stadiumMines.behind++, stadiumMines.at.Push(at), left := DefenseLeft(R_MINE_COUNT)
                if (turn = 1)
                    stadiumMines.walls[w.key] := at
            }
        }
    }
    n += tries
    return placed
}

; "most" mines at most on the path the enemies take. Returns how many were placed
PlaceMinesOnPath(g, openAt, paths, start, &n, most) {
    if !(most && DefenseLeft(R_MINE_COUNT))
        return 0
    spots := PathMineSpots(g, openAt, paths), placed := 0, tries := 0
    WallLog("   on the enemies' path: " spots.Length " spot(s)")
    for s in spots {
        if (placed >= most || tries >= MINE_TRIES || (!placed && tries >= 8) || (start && A_TickCount - start > MINE_TIME_MAX))
            break
        tries++, ok := PlaceMine([s], &at, &square)
        WallLog("   mine at " at[1] "," at[2] " on the path (" (square = "" ? "square not read" : square " square") ")" (ok = 0 ? ": refused" : ""))
        if (ok = 0)
            continue
        placed++, stadiumMines.path++, stadiumMines.at.Push(at)
        if !DefenseLeft(R_MINE_COUNT)
            break
    }
    n += tries
    return placed
}

; The middle of the enemies' path, close to the base (PATH_MINE_FROM to MINE_PATH_FAR px from the
; core), the points the closest to MINE_PATH_BEST first: the arrow that comes in by the opening;
; where it is hidden (gummy balls' bands) the way its end looks at, else the line from the
; opening to the core. Then beside it.
PathMineSpots(g, openAt, paths) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, arrow := [], line := [], spots := []
    if IsObject(paths)
        for way in paths {
            near := 10 ** 9
            for pt in way.pts
                near := Min(near, (pt[1] - openAt[1]) ** 2 + (pt[2] - openAt[2]) ** 2)
            if (near <= 70 ** 2 && way.n >= PATH_MINE_ARROW)
                arrow.Push(way.pts*)
        }
    if !IsObject(stadiumMines.out) {           ; read once: the arrows are gone after the vote
        stadiumMines.out := openAt, angles := CorePaths(g)
        if (angles.Length = 1)
            stadiumMines.out := [ox + PATH_MINE_LINE * Cos(angles[1] / 57.29577951), oy + PATH_MINE_LINE * Sin(angles[1] / 57.29577951)]
    }
    out := stadiumMines.out
    loop 21
        line.Push([out[1] + (ox - out[1]) * (A_Index - 1) / 20, out[2] + (oy - out[2]) * (A_Index - 1) / 20])
    long := Max(1, Sqrt((out[1] - ox) ** 2 + (out[2] - oy) ** 2)), px := -(out[2] - oy) / long, py := (out[1] - ox) / long
    mid := []                                          ; the arrow's middle, not its edges
    for pt in arrow {
        if Mod(A_Index, 5)                             ; enough points
            continue
        x := y := k := 0
        for q in arrow
            if ((q[1] - pt[1]) ** 2 + (q[2] - pt[2]) ** 2 <= 12 ** 2)
                x += q[1], y += q[2], k++
        mid.Push([x / k, y / k])
    }
    for side in PATH_MINE_SIDE {
        for pts in [mid, line] {
            list := []
            for pt in pts {
                x := Round(pt[1] + side * px), y := Round(pt[2] + side * py), d := Sqrt((x - ox) ** 2 + (y - oy) ** 2)
                if (d < PATH_MINE_FROM || d > MINE_PATH_FAR || y > WALL_PLAY_AREA[4] - 20 || NoDefenseThere(x, y) || InZones(MINE_NO_CLICK, x, y)
                    || OnStadiumRock(g, x, y) || !CannonFree(x, y, PATH_MINE_FREE) || MineOnUnit(x, y) || MineOnWall(g, x, y, PATH_MINE_WALL))
                    continue
                far := Abs(d - MINE_PATH_BEST), i := 1
                while (i <= list.Length && list[i][3] <= far)
                    i++
                list.InsertAt(i, [x, y, far])
            }
            for s in list {
                free := true
                for o in spots
                    free := free && (o[1] - s[1]) ** 2 + (o[2] - s[2]) ** 2 >= (Abs(side) = 30 || !side ? PATH_MINE_GAP : PATH_MINE_CLOSE) ** 2
                if free
                    spots.Push([s[1], s[2]])
            }
        }
    }
    return spots
}

; One of our units stands there (none is placed before the end of the vote: the list is the last match's)
MineOnUnit(x, y) => stadiumMines.since && NearOtherUnit(x, y, MINE_UNIT_GAP)

; One mine: key, the first point whose square is not red, click, Q. Returns the
; counter's answer: 1 placed, 0 refused, -1 not readable.
PlaceMine(points, &at, &square) {
    global mineShots
    before := WallCountMask(R_MINE_COUNT)
    SendGameKey(STADIUM_MINE_KEY)
    Sleep(WALL_QUICK_KEY_WAIT)
    for point in points {
        at := point
        HoverPoint(at[1], at[2])
        PictureWait(70)
        if ((square := GummySquare(at[1], at[2])) != "red")
            break
    }
    if (mineShots < CANNON_TURN_SHOTS)
        mineShots++, SaveDebugCapture("StadiumMineTurn", , STADIUM_WALL_CAPTURES)
    if (square != "red") {
        PlaceClick(at[1], at[2])
        Sleep(WALL_QUICK_CLICK_WAIT)
    }
    SendGameKey("q")
    Sleep(WALL_QUICK_CLICK_WAIT)
    if (square = "red")
        return 0
    PictureWait(WALL_COUNT_WAIT)
    if (placed := WallCountChange(before, R_MINE_COUNT))
        defenseSpots.Push(at)                 ; no unit on it
    return placed
}

; Walls to mine: not on the opening's edge, MINE_PATH_MIN px from the path at
; least, the farthest from the opening first; then those of the opening's edge
; (only for the mines left). [far, same edge]
MineWalls(g, openAt, paths) {
    open := WallEdgeName(g, openAt[1], openAt[2]), far := [], same := []
    for w in stadiumWalls {
        d := MinePathDist(w.x, w.y, openAt, paths)
        if (d < MINE_PATH_MIN)
            continue
        list := WallEdgeName(g, w.x, w.y) = open ? same : far, i := 1
        w.mineFar := (w.x - openAt[1]) ** 2 + (w.y - openAt[2]) ** 2
        while (i <= list.Length && list[i].mineFar >= w.mineFar)
            i++
        list.InsertAt(i, w)
    }
    return [far, same]
}

; px from a point to the nearest arrow point (and the opening)
MinePathDist(x, y, openAt, paths) {
    near := (x - openAt[1]) ** 2 + (y - openAt[2]) ** 2
    if IsObject(paths)
        for way in paths
            for pt in way.pts
                near := Min(near, (x - pt[1]) ** 2 + (y - pt[2]) ** 2)
    return Sqrt(near)
}

; The points to try, in order, for the n-th mine of a wall (its middle, then each side), just
; behind it: the base's side. None: something of ours is there, or a game button
MinePoints(g, w, n) {
    points := []
    for along in (n = 1 ? [0, 14, -14] : [n = 2 ? MINE_ALONG : -MINE_ALONG])         ; a corner: away from the next wall
        for d in (n = 1 ? MINE_IN : MINE_IN_MORE) {
            at := MineBehind(g, w, d, along)
            if !(NoDefenseThere(at[1], at[2]) || InZones(MINE_NO_CLICK, at[1], at[2]) || !CannonFree(at[1], at[2], MINE_FREE) || MineOnUnit(at[1], at[2]) || MineOnWall(g, at[1], at[2]) || NearPoint(stadiumMines.at, at[1], at[2], MINE_APART))
                points.Push(at)
        }
    return points
}

; "deep" px behind the wall's line, inside, and "along" px beside its middle
MineBehind(g, w, deep, along := 0) {
    at := WallLineAt(g, w, along)
    return w.vertical ? [Round(at[1] + (w.x < g.cx ? deep : -deep)), Round(at[2])] : [Round(at[1]), Round(at[2] + (w.y < g.cy ? deep : -deep))]
}

; Too close to a wall, there now or still to come: it could not be placed again once broken
MineOnWall(g, x, y, gap := MINE_WALL_GAP) {
    for list in [stadiumWalls, wallLater, wallToBuy]
        for w in list {
            at := WallLineAt(g, w), half := (w.vertical ? g.ch : g.cw) / 2
            across := Abs(w.vertical ? x - at[1] : y - at[2]), past := Max(0, Abs(w.vertical ? y - at[2] : x - at[1]) - half)
            if (across ** 2 + past ** 2 < gap ** 2)
                return true
        }
    return false
}

; Another wall of the same square has its mine: it does for both, whatever comes in crosses the
; middle of the square. Returns true, and keeps it as this wall's mine too
MineShared(g, w) {
    here := MineBehind(g, w, MINE_IN[1])
    for key, at in stadiumMines.walls {
        if ((at[1] - here[1]) ** 2 + (at[2] - here[2]) ** 2 > MINE_SHARED ** 2)
            continue
        stadiumMines.walls[w.key] := at
        return true
    }
    return false
}

; Tower spots: inside the walls, out of the circle (STATUE_DIST) and of the
; UI, TOWER_PATH_MIN to TOWER_PATH_MAX px from the path that comes in by the
; way in, the nearest to the path and the circle first, TOWER_GAP px apart.
; No arrow there: the path is the line from the way in to the circle.
; Those on a rock last (refused there: four clicks for two towers, 25/12/2026).
; Never on the spot kept for a cannon.
TowerSpots(g, paths, wayIn, gap := CANNON_GAP) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY
    x1 := g.cx - 2 * g.cw + 20, x2 := g.cx + 2 * g.cw - 20
    y1 := g.cy - 2 * g.ch + 20, y2 := g.cy + 2 * g.ch - 20
    path := WayInPath(g, paths, wayIn)
    cand := [], y := y1
    while (y <= y2) {
        x := x1
        while (x <= x2) {
            d := Sqrt((x - ox) ** 2 + (y - oy) ** 2)
            if (d >= STATUE_DIST && !NoDefenseThere(x, y) && !NearPoint(cannonKept, x, y, gap)) {
                near := 10 ** 9
                for pt in path
                    near := Min(near, (x - pt[1]) ** 2 + (y - pt[2]) ** 2)
                near := Sqrt(near)
                if (near >= TOWER_PATH_MIN && near <= TOWER_PATH_MAX)
                    cand.Push([x, y, near + 0.5 * (d - STATUE_DIST) + (NotInside(g, x, y, 0) ? 1000 : 0)])
            }
            x += 10
        }
        y += 10
    }
    spots := []
    while (spots.Length < TOWER_TRIES) {
        best := 0
        for c in cand {
            if (best && c[3] >= best[3])
                continue
            free := true
            for s in spots
                free := free && (c[1] - s[1]) ** 2 + (c[2] - s[2]) ** 2 >= TOWER_GAP ** 2
            if free
                best := c
        }
        if !best
            break
        spots.Push([best[1], best[2]])
    }
    if (gap > CANNON_GAP_TIGHT) {              ; two at least off the rocks
        good := 0
        for s in spots
            good += !NotInside(g, s[1], s[2], 0)
        if (good < 2)
            return TowerSpots(g, paths, wayIn, CANNON_GAP_TIGHT)
    }
    return spots
}

; The second Defense (key 8, "the statue", user 14/12/2026): the "Crusader Decoys"
; (capture 14/12 15:06). STATUE_FRONT_MAX on the path (user 22/12/2026: 2, then "only
; one"), the others all around the base, each one as close to it as the game allows
; (user 25/12/2026, STATUE_STEPS); the one on the path farther out (STATUE_STEPS_DEEP). Placed until none is left on the card or the game says
; "You've placed all 3 Crusader Decoys this match!" (user 14/12). Q after each: nothing
; left in hand.
PlaceStadiumStatue(g, wayIn, paths := 0, openAt := 0) {
    global statuesFront
    WallLog("statues (key " STADIUM_STATUE_KEY "): way in " wayIn[1] "," wayIn[2])
    n := 0, tried := 0
    ; on the arrow of the way in; none there: beside the way in, not in it (14/12 14:48: the
    ; enemies broke every wall)
    if (statuesFront < STATUE_FRONT_MAX)
        for c in StatueGatePoints(g, openAt, wayIn, paths) {
            if (decoysDone || tried >= DECOY_GATE_TRIES)
                break
            if !CannonFree(c[1], c[2], 16)
                continue
            tried++, n++
            if (PlaceOneStatue(c, "in the middle of the way in", STATUE_COUNT_WAIT)) {
                statuesFront++
                break
            }
        }
    tried := 0
    if (statuesFront < STATUE_FRONT_MAX) {
        cand := StatuePointsOnPath(g, paths, wayIn), where := "on the path"
        if !cand.Length
            cand := StatuePointsBeside(g, wayIn), where := "beside the way in"
        steps := StatueSteps(true)
        if (where = "on the path")
            steps.InsertAt(1, STATUE_STEPS_DEEP*)
        if StatueAsClose(cand, where, steps, STATUE_FRONT_TRIES, &tried, &n)
            statuesFront++
    }
    cand := StatuePointsAround(g, paths, wayIn), sides := StatueSides(g, wayIn), tried := 0
    WallLog("   around the base: " cand.Length " point(s) free")
    loop 2
        for side in sides {
            if (decoysDone || tried >= STATUE_TRIES)
                break 2
            StatueAsClose(StatuePointsOfSide(cand, side[1]), side[2], StatueSteps(), STATUE_TRIES, &tried, &n)
        }
    ; nothing accepted at any distance: not the distance's fault, these refusals teach nothing
    if (n && !statueNear)
        for d in STATUE_STEPS
            if (statueNo.Has(d) && statueNo[d] > 0)
                statueNo.Delete(d)
    WallLog("   " n " statue click(s)" (decoysDone ? ", none left" : ", no " Chr(34) "placed all" Chr(34) " message seen"))
    return n
}

; Distances to try, the closest first: not the ones the game always refuses, nothing closer
; than what it accepted in this match
StatueSteps(path := false) {
    steps := []
    for i, d in STATUE_STEPS
        if ((i = STATUE_STEPS.Length || STATUE_STEPS[i + 1] > statueNear) && (d = STATUE_STEPS[STATUE_STEPS.Length] || !statueNo.Has(d) || statueNo[d] < STATUE_NO_MAX))
            steps.Push(d)
    if path
        steps.Push(STATUE_STEPS_PATH*)
    return steps
}

; One statue on the first of these points ([x, y, px from the center, less = better]) that the
; game accepts, from the closest distance. True = placed (counter not read: taken as placed).
StatueAsClose(cand, where, steps, most, &tried, &n) {
    global statueNear
    last := 0
    for i, d in steps {
        if (decoysDone || tried >= most)
            return false
        s := StatueBestPoint(cand, Max(d, statueNear - 0.5))
        if !s                                              ; no arrow that far
            continue
        if (last && s[1] = last[1] && s[2] = last[2])      ; the same point: refused just before
            continue
        last := s, tried++
        placed := PlaceOneStatue([s[1], s[2]], where " (" Round(s[3]) " px)", STATUE_COUNT_WAIT)
        if (placed = "")
            return false
        n++
        ; what the game says of that distance: only from a point really at it, before the units
        ; are there (one of them can refuse a click)
        exact := s[3] < (i < steps.Length ? steps[i + 1] : d + 10)
        if placed {
            if (placed = 1 && exact && d <= STATUE_STEPS[STATUE_STEPS.Length])
                statueNo[d] := -1, statueNear := statueNear ? Min(statueNear, s[3]) : s[3]
            return true
        }
        if (exact && !stadiumUnitsPlaced && (!statueNo.Has(d) || statueNo[d] >= 0))
            statueNo[d] := (statueNo.Has(d) ? statueNo[d] : 0) + 1
    }
    return false
}

; The best of these points at "near" px or more, STATUE_AROUND_GAP from the statues, towers
; and cannons already there (0 = none)
StatueBestPoint(cand, near) {
    best := 0, kept := cannonKept
    loop 2 {                                    ; off the places kept for the cannons first
        for c in cand
            if (c[3] >= near && (!best || c[4] < best[4]) && CannonFree(c[1], c[2], c.Length > 4 ? c[5] : STATUE_AROUND_GAP)
                && !NearPoint(kept, c[1], c[2], CANNON_GAP_TIGHT))
                best := c
        if best
            break
        kept := []
    }
    return best
}

; Key 8, click, Q. The counter's answer: 1 placed, 0 refused, -1 not readable,
; "" = none left, not clicked. waitMs: longest wait for the counter to change.
PlaceOneStatue(s, where, waitMs := 0) {
    global decoysDone
    before := WallCountMask(R_STATUE_COUNT), had := DefenseLeft(R_STATUE_COUNT)
    SendGameKey(STADIUM_STATUE_KEY)
    Sleep(WALL_QUICK_KEY_WAIT)
    if DecoysAllPlaced() {
        SendGameKey("q")
        return ""
    }
    defenseSpots.Push(s)
    PlaceClick(s[1], s[2])
    Sleep(WALL_QUICK_CLICK_WAIT)
    SendGameKey("q")
    PictureWait(WALL_QUICK_CLICK_WAIT)
    start := A_TickCount
    loop {
        if (had && !DefenseLeft(R_STATUE_COUNT)) {     ; the card at "0/N" (read twice)
            Sleep(100)
            if !DefenseLeft(R_STATUE_COUNT) {
                decoysDone := true
                WallLog("   statue at " s[1] "," s[2] " " where ": placed, the last one")
                return 1
            }
        }
        placed := WallCountChange(before, R_STATUE_COUNT)
        if (placed || A_TickCount - start >= waitMs)
            break
        Sleep(60)
    }
    if (placed = 0)                            ; refused: nothing stands there
        defenseSpots.Pop()
    WallLog("   statue at " s[1] "," s[2] " " where (placed = 1 ? ": placed" : placed = 0 ? ": counter not changed" : ""))
    DecoysAllPlaced()
    return placed
}

; The sides of the base for the statues, in order: the one opposite to the way in, then the
; top, then the bottom (user 23/12/2026; a way in below: left, then right), then the corners
; between them, then the ones beside the way in. [degrees, name]: 0 right, 90 bottom, 180 left
StatueSides(g, wayIn) {
    dx := wayIn[1] - g.cx, dy := wayIn[2] - (g.cy - WALL_DISK_DY)
    if (Abs(dx) >= Abs(dy))
        back := dx > 0 ? 180 : 0, first := 270, second := 90
    else
        back := dy > 0 ? 270 : 90, first := 180, second := 0
    corner := (a, b) => AngleAt(Cos(a / 57.29577951) + Cos(b / 57.29577951), Sin(a / 57.29577951) + Sin(b / 57.29577951))
    return [[back, "opposite to the way in"], [first, back = 0 || back = 180 ? "top" : "left"], [second, back = 0 || back = 180 ? "bottom" : "right"]
        , [corner(back, first), "corner"], [corner(back, second), "corner"], [corner(back + 180, first), "beside the way in"], [corner(back + 180, second), "beside the way in"]]
}

; Points around the base for the statues: inside the walls, not on a rock, a unit, a button or
; an arrow. [x, y, px from the circle's center, angle]
StatuePointsAround(g, paths, wayIn) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, cand := []
    y := g.cy - 2 * g.ch + 30
    while (y <= g.cy + 2 * g.ch - 30) {
        x := g.cx - 2 * g.cw + 30
        while (x <= g.cx + 2 * g.cw - 30) {
            d := Sqrt((x - ox) ** 2 + (y - oy) ** 2)
            if (d >= STATUE_STEPS[1] && d <= STATUE_AROUND_MAX && !NoDefenseThere(x, y) && !NotInside(g, x, y) && !MineOnUnit(x, y)
                && MinePathDist(x, y, wayIn, paths) >= STATUE_AROUND_PATH)
                cand.Push([Round(x), Round(y), d, AngleAt(x - ox, y - oy)])
            x += 4
        }
        y += 4
    }
    return cand
}

; Those at STATUE_AROUND_TURN degrees at most from a side: [x, y, px, less = better]
StatuePointsOfSide(cand, angle) {
    list := []
    for c in cand {
        turn := Abs(Mod(c[4] - angle + 540, 360) - 180)
        if (turn <= STATUE_AROUND_TURN)
            list.Push([c[1], c[2], c[3], c[3] + turn / 4])     ; the distance first: as close as possible
    }
    return list
}

; Points of the arrow that comes in by the way in (its entry STATUE_WAY_NEAR px from it or
; less): the others end on walls (17/12 09:42: a decoy on the top arrow, walled once the vote
; box was gone). [x, y, px, px, px free around it]
global STATUE_WAY_NEAR := 100   ; px: an arrow's entry this near the way in = the arrow that comes in by it
StatuePointsOnPath(g, paths, wayIn) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, cand := []
    if !IsObject(paths)
        return cand
    for way in paths
        if ((way.ex - wayIn[1]) ** 2 + (way.ey - wayIn[2]) ** 2 <= STATUE_WAY_NEAR ** 2)
            for pt in way.pts {
                d := Sqrt((pt[1] - ox) ** 2 + (pt[2] - oy) ** 2)
                if (d >= STATUE_STEPS[1] && d <= STATUE_PATH_MAX && !NoDefenseThere(pt[1], pt[2]) && !MineOnUnit(pt[1], pt[2]))
                    cand.Push([pt[1], pt[2], d, d, 16])
            }
    return cand
}

; The places of the decoy from which its zone covers all of the way in (openAt: the middle of its
; side), the farthest from the base first, then the nearest to the arrow. [] = that side is not known
StatueGatePoints(g, openAt, wayIn, paths) {
    if !(IsObject(openAt) && IsObject(e := GateSide(g, openAt)))
        return []
    ; along the way in: the 2 places around the middle of its square; across: the ones around its line
    mid := e.vertical ? e.j + 0.5 : e.i + 0.5, line := e.vertical ? e.i2 : e.j2, out := line > 0 ? 1 : -1, list := []
    for k in [1.5, 0.5, -0.5, -1.5] {
        if (k * DECOY_GRID > DECOY_GATE_OUT)
            continue
        two := []
        for side in [-0.5, 0.5] {
            a := mid * 4 * DECOY_GRID + side * DECOY_GRID, b := line * 4 * DECOY_GRID + out * k * DECOY_GRID
            y := (e.vertical ? a : b) + 4, x := Round(g.cx + (e.vertical ? b : a) * (1 + 0.0006 * y)), y := Round(g.cy + y)
            if (NoDefenseThere(x, y) || OnStadiumRock(g, x, y, 0) || MineOnUnit(x, y))
                continue
            near := MinePathDist(x, y, wayIn, paths)
            two.InsertAt(two.Length && near < two[1][3] ? 1 : two.Length + 1, [x, y, near])
        }
        list.Push(two*)
    }
    return list
}

; The side of the squares whose middle is there: { i, j, i2, j2, vertical }, 0 = none
GateSide(g, at) {
    loop 6 {
        i := A_Index - 4
        loop 6 {
            j := A_Index - 4
            for s in [[i, j, i + 1, j], [i, j, i, j + 1]] {
                e := GridSide(g, s*)
                if (Abs(e.x - at[1]) <= 6 && Abs(e.y - at[2]) <= 6)
                    return { i: i, j: j, i2: s[3], j2: s[4], vertical: s[3] > i }
            }
        }
    }
    return 0
}

; No arrow by the way in: the 2 lanes beside it (columns or rows of the ring)
StatuePointsBeside(g, wayIn) {
    ox := g.cx, oy := g.cy - WALL_DISK_DY, dx := wayIn[1] - g.cx, dy := wayIn[2] - g.cy, cand := []
    horiz := Abs(dy) / g.ch >= Abs(dx) / g.cw         ; way in above / below the red squares
    out := horiz ? (dy < 0 ? -1 : 1) : (dx < 0 ? -1 : 1)
    for l in StatueLanes(horiz ? Floor(dx / g.cw) : Floor(dy / g.ch)) {
        along := (l + 0.5) * (horiz ? g.cw : g.ch), across := 40
        while (across <= 170) {
            x := Round(horiz ? g.cx + along : ox + out * across), y := Round(horiz ? oy + out * across : g.cy + along)
            d := Sqrt((x - ox) ** 2 + (y - oy) ** 2)
            if (d >= STATUE_STEPS[1] && !NoDefenseThere(x, y) && !NotInside(g, x, y) && !MineOnUnit(x, y))
                cand.Push([x, y, d, d + A_Index / 100])
            across += 3
        }
    }
    return cand
}

; "You've placed all 3 Crusader Decoys this match!" on screen (red, bottom
; middle, its y moves with the other messages: 416-478 on 14/12 15:06)
DecoysAllPlaced() {
    global decoysDone
    r := R_DECOYS_ALL                         ; one search (0.10: found there), not all the Robust ones at each statue
    if FindText(&fx, &fy, r[1], r[2], r[3], r[4], 0.1, 0.1, DecoysAllPlacedText, 1, 0)
        decoysDone := true
    return decoysDone
}

; The 2 lanes (columns or rows of the ring, -2..1) nearest to the way in's
; lane, not that one
StatueLanes(lane) {
    lanes := []
    for l in [lane - 1, lane + 1, lane - 2, lane + 2] {
        if (l >= -2 && l <= 1 && lanes.Length < 2)
            lanes.Push(l)
    }
    return lanes
}

; Out of walls, of clicks or of time (the vote countdown: ~50 s left here)
WallsDone(st) => st.placed >= STADIUM_WALLS_MAX || st.tries >= STADIUM_WALL_TRIES
    || A_TickCount - st.start > WALL_TIME_MAX || WallCardBuy() != ""

; 1. The ring (user, 14/12/2026: the obstacles are random, all the walls
; possible are placed at the start, nothing waits for the arrows to show a
; way in). Sides of the 4x4 squares around the 4 middle ones (16 sides, one
; square away from the red ones: walls are not allowed on those). Sides under
; the UI can't be clicked (the 2 top ones, under the vote box): they are the
; opening; else the side the most arrows cross stays open. A side on a rock's
; outline (white / green) is already closed. The sides arrows cross first,
; then the others. Returns the opening's middle [x, y] (kept open after).
; place := false: another player's match, nothing placed (GuestRing)
WallRing(g, st, shot := true, place := true) {
    paths := ArrowPaths(g, shot)
    ; Rocks: one capture, the outline (white / green line) on the sides of the
    ; 12 ring squares. An outline is between floor and rock (or out of the
    ; arena), on either side (14/12 captures: around a rock, or around the
    ; floor). The 4 middle squares are floor: a square next to them is a rock
    ; if the side between them is outlined; a corner square is a rock only if
    ; both its neighbours in the ring say so (else floor: a wall too many is
    ; better than a way left open). The ring sides of a rock need no wall.
    if shot {
        ft := FindText(), a := WALL_PLAY_AREA
        ft.ScreenShot(a[1] + SCREEN_TO_CLIENT_X, a[2] + SCREEN_TO_CLIENT_Y, a[3] + SCREEN_TO_CLIENT_X, a[4] + SCREEN_TO_CLIENT_Y)
    }
    outl := Map()
    Outlined(s) {
        k := s[1] "," s[2] "," s[3] "," s[4]
        if !outl.Has(k) {
            ; arrows across the side, hiding most of it: the bit of outline
            ; left beside them is the next rock's, not this side's (18/12
            ; 13:39: 12 px of a rock's corner read "57 %", the bottom right
            ; way in called closed, a hole). A rock with an arrow along it:
            ; not crossed, or its outline can be read.
            local side := GridSide(g, s*), readable := 1, cross := 0      ; local: WallRing's own "e" is in use
            outl[k] := SideOutline(g, side, false, &readable)
            if (outl[k] >= WALL_OUTLINE_PART && readable < WALL_OUTLINE_SEEN
                && (cross := ArrowCrossing(g, side, paths)) >= WALL_COMES_IN_MIN) {
                WallLog("ring: side " k " crossed by an arrow (" cross " points each side), only " Round(readable * 100) "% of it readable: not a rock")
                outl[k] := 0
            }
        }
        return outl[k] >= WALL_OUTLINE_PART
    }
    rock := Map(), rockList := []
    ; squares next to the middle ones: [square, side between it and the middle]
    for c in [[-1, -2, [-1, -2, -1, -1]], [0, -2, [0, -2, 0, -1]], [1, -1, [0, -1, 1, -1]], [1, 0, [0, 0, 1, 0]],
              [0, 1, [0, 0, 0, 1]], [-1, 1, [-1, 0, -1, 1]], [-2, 0, [-2, 0, -1, 0]], [-2, -1, [-2, -1, -1, -1]]]
        rock[c[1] "," c[2]] := Outlined(c[3])
    ; corners: [square, neighbour 1, side 1, neighbour 2, side 2]
    for c in [[-2, -2, "-1,-2", [-2, -2, -1, -2], "-2,-1", [-2, -2, -2, -1]],
              [1, -2, "0,-2", [0, -2, 1, -2], "1,-1", [1, -2, 1, -1]],
              [1, 1, "0,1", [0, 1, 1, 1], "1,0", [1, 0, 1, 1]],
              [-2, 1, "-1,1", [-2, 1, -1, 1], "-2,0", [-2, 0, -2, 1]]]
        rock[c[1] "," c[2]] := (rock[c[3]] != Outlined(c[4])) && (rock[c[5]] != Outlined(c[6]))
    for k, v in rock
        if v
            rockList.Push(k)
    parts := ""
    for k, v in outl
        if (v >= 0.2)
            parts .= " " k "=" Round(v * 100) "%"
    WallLog("ring: outlines" (parts != "" ? parts : " none") ", rock square(s): " (rockList.Length ? JoinList(rockList, " ") : "none"))
    rocks := Map()
    for k in rockList
        rocks[k] := true
    global stadiumRocks := rocks, stadiumOut := Map(), stadiumRing := RingSides()
    if (place && WALL_CROSS_ON)
        stadiumRing := CrossSides(g, rocks, Outlined, outl, stadiumOut)
    if place {                                         ; FillCross: read now, a wall's life line looks like an outline later
        for s in RingSides()
            Outlined(s)
        for s in CornerInnerSides()
            Outlined(s)
        st.outl := outl
    }
    sides := [], weakS := [], uiSides := [], uiInner := [], uiS := [], ux := 0, uy := 0
    for s in stadiumRing {
        k := s[1] "," s[2] "," s[3] "," s[4]
        inner := (Abs(s[1] + 0.5) < Abs(s[3] + 0.5) || Abs(s[2] + 0.5) < Abs(s[4] + 0.5)) ? s[1] "," s[2] : s[3] "," s[4]
        ; under the UI first: its white texts ("Starts in: 49") are no rock
        ; outline (14/12 15:25: the top side, the real way in, called closed
        ; by the vote box's text; the bottom side was kept open too: 2 holes)
        e := rocks.Has(inner) ? 0 : WallEdge(g, s*)
        if (rocks.Has(inner) || (e && !e.hidden && Outlined(s))) {     ; under the vote box: its texts are no outline
            ; a wall of the game already there (its life line, green, reads as
            ; an outline): followed and placed again when it breaks (user 14/12
            ; 15:35: the bottom one broke, not seen, lost)
            ; not under the vote box: its green Yes button reads as a life
            ; line (17/12 12:08: a "wall" followed on a rock at 350,123, 5
            ; useless repairs while the others waited)
            w := e ? e : WallEdge(g, s*), why := ""
            if (w && !(w.HasOwnProp("hidden") && w.hidden) && WallThere(g, w, false) = 1) {
                w.why := "game", w.broken := 0, w.fails := 0, w.nextTry := 0
                stadiumWalls.Push(w)
                why := ", a wall there (life line " w.line "): followed"
            }
            if (why = "" && e && !rocks.Has(inner) && outl[k] < WALL_OUTLINE_SURE) {
                WallLog("ring: side " k " maybe closed (rock outline " Round(outl[k] * 100) "% only): a wall there too")
                e.why := "weak", e.arrows := 0, e.cross := 0
                weakS.Push(e)
                continue
            }
            WallLog("ring: side " k " already closed (" (rocks.Has(inner) ? "rock square " inner : "rock outline " Round(outl[k] * 100) "%") ")" why)
            st.tried[k] := true
            continue
        }
        if !e {
            uiSides.Push(s[1] "," s[2] "," s[3] "," s[4]), uiInner.Push(inner), uiS.Push(s)
            v := (s[3] = s[1] + 1)
            ux += v ? g.cx + s[3] * g.cw : g.cx + (s[1] + 0.5) * g.cw
            uy += v ? g.cy + (s[2] + 0.5) * g.ch : g.cy + s[4] * g.ch
            continue
        }
        e.why := "ring", e.arrows := ArrowsOnSide(g, e, paths), e.cross := ArrowCrossing(g, e, paths)
        if e.hidden                           ; under the vote box: its arrows can't be seen, the ones in the square below count
            e.arrows := Max(e.arrows, ArrowsInSquare(g, paths, StrSplit(inner, ",")))
        sides.Push(e)
    }
    if !place {
        st.weak := weakS, st.outl := outl, st.ui := uiS       ; GuestRowPlan
        st.open := []                          ; the sides with no rock and no wall
        for e in sides {
            if (!e.hidden && WallThere(g, e, false) = 1)
                stadiumWalls.Push(e)
            else
                st.open.Push(e)
        }
        return 0
    }
    ; Always a way in left open (user 14/12 14:55: all closed, the enemies
    ; went straight at the walls and broke them all). The sides under the UI
    ; can't be clicked, so they stay open, but they may lead nowhere (a rock
    ; out of sight): they are the way in only if arrows are seen coming in by
    ; them (in the inner squares behind them, out of the UI), or if no arrow
    ; crosses any other side. Else the side with the most arrows (an enemy
    ; way seen) gets no wall.
    uiOk := false
    if uiSides.Length {
        openAt := [Round(ux / uiSides.Length), Round(uy / uiSides.Length)]
        n := 0
        for k in uiInner
            n += ArrowsInSquare(g, paths, StrSplit(k, ","))
        best := 0
        for e in sides
            best := Max(best, e.arrows)
        ; never the way in now (user 17/12 09:49: "the top, under the vote
        ; bar, can't be seen": a mountain behind it, the arrows went by other
        ; sides). Walled once the vote box is gone, like the whole top.
        uiOk := false
        WallLog("ring: " uiSides.Length " side(s) under the UI: " JoinList(uiSides, " ") " (" n " arrow points behind them)"
            . ": never the way in (top, not seen)")
    }
    ; ONE way in, on a side an arrow really comes in by (user 17/12/2026:
    ; "keep one arrow so there is always that one, the others don't matter"),
    ; on the left, the right or the bottom, never the top (user 17/12 09:49:
    ; "always close the top", it is under the vote bar, not seen): the side
    ; an arrow crosses the most (ArrowCrossing), else the side with the most
    ; arrow pixels. Every other side gets a wall, arrows or not.
    ; Only one path, and it comes by the top or under a panel (user 27/12/2026: "sometimes there was
    ; a path alone at the top, you cut it and then it was a mess"): that side stays open.
    wayIn := 0
    for e in sides
        if (!WallTopSide(g, e) && e.cross >= WALL_COMES_IN_MIN && (!wayIn || e.cross > wayIn.cross))
            wayIn := e
    ways := CorePaths(g, shot)
    if (!wayIn && ways.Length = 1 && IsObject(alone := AlonePathSide(g, ways[1], sides, uiS, paths))) {
        openAt := [alone.x, alone.y]
        WallLog("ring: opening kept on side " alone.key " at " openAt[1] "," openAt[2] " (the only path comes by it, " alone.arrows " arrow points): no wall there")
        if (at := ArrayIndexOf(sides, alone))
            sides.RemoveAt(at)
        else
            uiS := ArrayWithout(uiS, alone.side)
        WallUiSidesLater(g, uiS, sides, st, paths)
    } else if wayIn {
        openAt := [wayIn.x, wayIn.y]
        WallLog("ring: opening kept on side " wayIn.key " at " openAt[1] "," openAt[2] " (an arrow comes in by it, " wayIn.cross " points each side): no wall there")
        sides.RemoveAt(ArrayIndexOf(sides, wayIn))
        WallUiSidesLater(g, uiS, sides, st, paths)
        if IsObject(plan := ElbowPlan(g, sides, weakS.Length + wallLater.Length, wayIn, paths, Outlined, outl))
            openAt := ElbowRing(g, st, plan), sides := plan.sides
    } else if (!uiOk && sides.Length) {
        best := 0
        for e in sides
            if (!WallTopSide(g, e) && (!best || e.arrows > sides[best].arrows))
                best := A_Index
        if !best
            best := 1
        openAt := [sides[best].x, sides[best].y]
        WallLog("ring: opening kept on side " sides[best].key " at " openAt[1] "," openAt[2] " (" sides[best].arrows " arrow pixels): no wall there")
        sides.RemoveAt(best)
        WallUiSidesLater(g, uiS, sides, st, paths)
    }
    loop sides.Length {                       ; most arrow pixels first
        i := A_Index
        while (i > 1 && sides[i].arrows > sides[i - 1].arrows) {
            t := sides[i], sides[i] := sides[i - 1], sides[i - 1] := t
            i--
        }
    }
    ; Few walls in hand (a low account in Climb: 4), not enough to close the base: a wall only where
    ; another path really comes in, the arrows read again after each (CloseSecondWays). The others
    ; stay in hand for the ones that fall (user 27/12/2026: "an account that doesn't have many walls
    ; places them where they are not much use"; 11:17: 1 path, 4 walls placed, 2 paths after)
    if (!StadiumPlaysSurvival() && ways.Length && (hand := WallsRead()) > 0 && hand < 10 && hand < (need := sides.Length + wallLater.Length)) {
        WallLog("ring: " hand " wall(s) in hand, " need " needed to close the base: only where another path comes in (" ways.Length " path(s) now)")
        st.few := hand
        global wallOpenSides := sides.Clone()                ; walled if a wall of the map falls (CloseOpenSides)
        wallOpenSides.Push(weakS*), wallOpenSides.Push(wallLater*), wallLater.Length := 0
        for e in wallOpenSides
            e.rank := NewWayRank(e, paths, openAt)
        return openAt
    }
    for e in weakS                             ; last: never the opening, the sure sides get their wall first
        if !SideOfAny(sides, e.key)
            sides.Push(e)
    ; Fast (user, 14/12 14:10: "way too slow", 40 s): every side clicked in a
    ; row (key, click, Q: ~0.4 s each), no wait for each wall; then one look
    ; at all of them, and the missing ones clicked once more with the mouse
    ; in the other square, then a last look. A side refused (rock, "Can't
    ; place a wall flat against cover!") or out of walls costs only its click.
    for e in sides {
        st.tried[e.key] := true, st.edges[e.key] := e
        if (WallCardBuy() != "") {
            e.counted := 0
            continue
        }
        WallLog("ring: side " e.key " at " e.x "," e.y (e.vertical ? " (vertical)" : " (horizontal)")
            . ", mouse " e.hx "," e.hy ", " e.arrows " arrow pixels")
        QuickWall(e, st)
    }
    missing := CheckRingWalls(g, st, sides)
    again := []
    for e in missing {
        if (st.placed + again.Length >= STADIUM_WALLS_MAX || WallCardBuy() != "")
            break
        if wallCover.Has(e.key)
            continue
        e2 := e.Clone()
        e2.hx := e.vertical ? e.x + (e.x - e.hx) * 3 : e.x
        e2.hy := e.vertical ? e.y : e.y + (e.y - e.hy) * 3
        a := WALL_PLAY_AREA
        if (e2.hx < a[1] || e2.hx > a[3] || e2.hy < a[2] || e2.hy > a[4] || InWallUi(e2.hx, e2.hy)) {
            ; a top side under the vote box, no wall (the counter did not
            ; move), its other square in the vote box: walled once the vote
            ; box is gone (17/12 21:09: 2 top sides dropped here, a way in
            ; at the top all the match)
            if (e.HasOwnProp("hidden") && e.hidden) {
                e.why := "later"
                wallLater.Push(e)
                WallLog("ring: side " e.key " under the vote box, no wall placed: walled when the vote box is gone")
            }
            continue
        }
        WallLog("ring: side " e.key " not seen, again with the mouse at " e2.hx "," e2.hy " (other square)")
        QuickWall(e2, st)
        again.Push(e2)
    }
    if again.Length
        CheckRingWalls(g, st, again, true)
    BuyRingLeft(missing)
    return openAt
}

; The side the only path comes in by, when no side is seen crossed (the top, or a side under a
; panel): the most arrow points on it, or in its square when it can't be seen, on the side the path
; comes from (angle: CorePaths). 0 = not sure
global ALONE_PATH_POINTS := 5
global ALONE_PATH_ANGLE  := 60           ; degrees
AlonePathSide(g, angle, sides, uiS, paths) {
    list := sides.Clone(), best := 0
    for s in uiS {
        e := GridSide(g, s*), e.key := SideKey(s), e.side := s, e.cross := 0
        inner := (Abs(s[1] + 0.5) < Abs(s[3] + 0.5) || Abs(s[2] + 0.5) < Abs(s[4] + 0.5)) ? [s[1], s[2]] : [s[3], s[4]]
        e.arrows := ArrowsInSquare(g, paths, inner), list.Push(e)
    }
    for e in list {
        d := Abs(AngleAt(e.x - g.cx, e.y - g.cy) - angle), d := Min(d, 360 - d)
        if (d <= ALONE_PATH_ANGLE && e.arrows >= ALONE_PATH_POINTS && (!best || e.cross * 100 + e.arrows > best.cross * 100 + best.arrows))
            best := e
    }
    return best
}

ArrayWithout(list, item) {
    kept := []
    for v in list
        if !(v == item)
            kept.Push(v)
    return kept
}

; The sides under the UI are not a way in (no arrow seen behind them): walled
; as soon as the vote box is gone (user 14/12 15:22: 2 ways in, the top one
; under the vote box and the one kept open)
; A side under the vote box: walled as soon as it is gone (wallLater, right
; after the vote). A side under a panel that stays (17/12 09:54: the left side
; of the top-left square, under the HP panel, never walled: a 2nd way in): its
; square is closed from the inside, walls on its 2 sides toward the middle
; (not the ring's), added to sides (placed now, before the vote).
WallUiSidesLater(g, uiS, sides := 0, st := 0, paths := 0) {
    global wallVoteGone
    if IsObject(sides) {
        voteS := []
        for s in uiS {
            k := s[1] "," s[2] "," s[3] "," s[4]
            was := wallVoteGone, wallVoteGone := true      ; seen once the vote box is gone?
            e0 := WallEdge(g, s*), wallVoteGone := was
            if (e0 && !was) {
                voteS.Push(s)
                continue
            }
            if e0 {                                        ; vote box already gone: a ring side
                e0.key := k, e0.why := "ring", e0.arrows := IsObject(paths) ? ArrowsOnSide(g, e0, paths) : 0, e0.cross := 0
                sides.Push(e0)
                continue
            }
            sq := (Abs(s[1] + 0.5) < Abs(s[3] + 0.5) || Abs(s[2] + 0.5) < Abs(s[4] + 0.5)) ? [s[1], s[2]] : [s[3], s[4]]
            a := sq[1], b := sq[2], n := 0, need := 0
            ; arrow points in the hidden square: these walls come as early as
            ; an arrow side (10 walls at most: the empty sides go last)
            behind := IsObject(paths) ? ArrowsInSquare(g, paths, [a, b]) : 0
            for c in [[a, b - 1, a, b], [a, b, a, b + 1], [a - 1, b, a, b], [a, b, a + 1, b]] {
                ck := c[1] "," c[2] "," c[3] "," c[4]
                if (ck = k || Min(c[1], c[2], c[3], c[4]) < -2 || Max(c[1], c[2], c[3], c[4]) > 1)
                    continue                      ; the hidden side itself, or a side of the ring
                need++
                if (IsObject(st) && st.tried.Has(ck))
                    continue
                dup := false
                for e in sides
                    dup := dup || e.key = ck
                if dup
                    continue
                if !(e := WallEdge(g, c*)) {
                    WallLog("ring: side " ck " (closing square " a "," b " from inside) under the UI too")
                    continue
                }
                e.why := "seal", e.arrows := behind, e.cross := 0
                sides.Push(e), n++
            }
            WallLog("ring: side " k " under a panel (not the vote box): square " a "," b " closed from inside (" n " wall(s))")
            if (n && n = need) {
                ; its other ring sides lead nowhere now: no wall spent there (10 at most)
                i := 1
                while (i <= sides.Length) {
                    e := sides[i]
                    if (e.why = "ring" && SideOfSquare(e.key, a, b)) {
                        WallLog("ring: side " e.key " not walled (square " a "," b " closed from inside)")
                        sides.RemoveAt(i)
                    } else
                        i++
                }
            }
        }
        uiS := voteS
    }
    for s in uiS {
        e := GridSide(g, s*), e.key := s[1] "," s[2] "," s[3] "," s[4], e.why := "later"
        e.hx := e.vertical ? e.x + (e.x < g.cx ? 4 : -4) : e.x
        e.hy := e.vertical ? e.y : e.y + (e.y < g.cy ? 4 : -4)
        wallLater.Push(e)
    }
    if uiS.Length
        WallLog("ring: " uiS.Length " side(s) under the UI walled when the vote box is gone")
}

; An arrow crosses side e (comes in by it): for one arrow path, the fewest of
; its points 14-40 px outside and 14-40 px inside the side, along the side's
; length (an arrow along the side, not across it, has none of them)
; more: px looked at past each end of the side (an arrow that goes through it slantwise)
ArrowCrossing(g, e, paths, more := 0) {
    half := (e.vertical ? g.ch : g.cw) / 2 - 2 + more
    out := e.vertical ? (e.x < g.cx ? -1 : 1) : (e.y < g.cy ? -1 : 1)
    best := 0
    for way in paths {
        nIn := 0, nOut := 0
        for pt in way.pts {
            if (Abs(e.vertical ? pt[2] - e.y : pt[1] - e.x) > half)
                continue
            d := (e.vertical ? pt[1] - e.x : pt[2] - e.y) * out      ; > 0: outside the ring
            if (d >= 14 && d <= 40)
                nOut++
            else if (d <= -14 && d >= -40)
                nIn++
        }
        best := Max(best, Min(nIn, nOut))
    }
    return best
}

; x, y under the vote box only (no other panel there)
InVoteBoxOnly(x, y) {
    for z in WALL_UI_ZONES {
        if ((x >= z[1] && x <= z[3] && y >= z[2] && y <= z[4]) != (A_Index = 3))
            return false
    }
    return true
}

; Side key "i,j,i2,j2" is one of the 4 sides of square a,b
SideOfSquare(key, a, b) {
    for c in [[a, b - 1, a, b], [a, b, a, b + 1], [a - 1, b, a, b], [a, b, a + 1, b]]
        if (key = c[1] "," c[2] "," c[3] "," c[4])
            return true
    return false
}

; A side of the ring's top edge (horizontal, above the core's rows)
WallTopSide(g, e) => !e.vertical && e.y < g.cy - 1.5 * g.ch

ArrayIndexOf(arr, item) {
    for v in arr
        if (v == item)
            return A_Index
    return 0
}

; Key 7, click on the side's line, Q (nothing left in hand). No check here.
QuickWall(e, st) {
    if (WallCardBuy() != "") {                ; no wall left in hand: nothing is bought at the start
        e.counted := 0
        return
    }
    st.tries++
    before := CoverMessages(), count := WallCountMask()
    SendGameKey(STADIUM_WALL_KEY)
    Sleep(WALL_QUICK_KEY_WAIT)
    PlaceClick(e.hx, e.hy)
    Sleep(WALL_QUICK_CLICK_WAIT)
    SendGameKey("q")
    Sleep(WALL_QUICK_CLICK_WAIT)
    if (CoverMessages() > before)
        WallIsCover(e)
    PictureWait(WALL_COUNT_WAIT)
    e.counted := WallCountChange(count)
}

; Walls in hand, read on their card: 1 to 9, 10 = ten or more, -1 = not sure
WallsRead() {
    s := WallCountMask(), wide := R_WALL_COUNT[3] - R_WALL_COUNT[1] + 1, left := 0
    Lit(col, row) => col >= 0 && col < wide && SubStr(s, row * wide + col + 1, 1) = "1"
    if (StrLen(StrReplace(s, "0")) < WALL_COUNT_MIN)
        return -1
    loop StrLen(s) // wide {
        row := A_Index - 1
        loop 16
            left += Lit(A_Index - 1, row)
    }
    if (left >= 10)                                  ; the "x" is farther left: two figures
        return left <= 25 ? 10 : -1
    best := -1, least := WALL_COUNT_CHANGED + 1
    for n, sign in WALL_COUNT_SIGNS
        for dx in [0, 1, -1]
            for dy in [0, 1, -1] {
                apart := 0
                for row, line in StrSplit(sign, " ")
                    loop parse line
                        apart += Lit(17 + dx + A_Index - 1, 14 + dy + row - 1) != (A_LoopField = "1")
                if (apart < least)
                    least := apart, best := n
            }
    return best
}

; Orange digits of the wall counter, as a string of 0 / 1 (fresh capture)
; r: another Defense card's count
WallCountMask(r := R_WALL_COUNT) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(r[1] + sx, r[2] + sy, r[3] + sx, r[4] + sy)
    s := "", y := r[2]
    while (y <= r[4]) {
        x := r[1]
        while (x <= r[3]) {
            c := ft.GetColor(x + sx, y + sy, 0)
            s .= ((c >> 16) & 0xFF) >= 220 && ((c >> 8) & 0xFF) >= 120 && ((c >> 8) & 0xFF) <= 215 && (c & 0xFF) <= 70 ? "1" : "0"
            x++
        }
        y++
    }
    return s
}

; Did the wall counter change since that mask? 1 yes (a wall placed), 0 no,
; -1 unknown (the counter was not seen)
WallCountChange(before, r := R_WALL_COUNT) {
    if (StrLen(StrReplace(before, "0")) < WALL_COUNT_MIN)
        return -1
    now := WallCountMask(r)
    if (StrLen(StrReplace(now, "0")) < WALL_COUNT_MIN)
        return -1
    n := 0
    loop StrLen(before)
        n += SubStr(before, A_Index, 1) != SubStr(now, A_Index, 1)
    return n >= WALL_COUNT_CHANGED ? 1 : 0
}

; One look at the sides (one capture): bricks on a side = a wall there,
; followed for repairs. Returns the sides with no wall.
CheckRingWalls(g, st, list, last := false) {
    Sleep(WALL_QUICK_SETTLE)
    ft := FindText()
    ft.ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
    missing := [], seenList := ""
    ; Only the life line tells (user 14/12 15:10: the walls are gold, grey or
    ; blue (diamond), their bricks tell nothing; 15:06: a side with no wall,
    ; the bricks of the 2 walls next to it counted as one, then "broken").
    for e in list {
        if wallCover.Has(e.key)               ; against a rock: no wall, none to look for
            continue
        ; under the vote box: its line can't be seen yet, counted as placed
        ; (followed, read once the vote box is gone)
        ; the wall counter says if the click placed a wall: any wall skin, and
        ; the sides under the vote box too (17/12 12:56: one counted placed
        ; there, the counter said 4 walls placed, the macro 8)
        c := e.HasOwnProp("counted") ? e.counted : -1
        if (e.HasOwnProp("hidden") && e.hidden && !wallVoteGone) {
            there := (c = 0) ? 0 : 1
            e.line := (c = 0) ? 0 : (c = 1) ? "under the vote box, counter went down" : "under the vote box"
        } else {
            there := WallThere(g, e, false)
            ; its line could be the rock's green outline: the counter only
            if (e.HasOwnProp("why") && e.why = "weak" && c != 1) {
                WallLog("ring: side " e.key " refused: a rock closes it")
                continue
            }
            if (there != 1 && c = 1)         ; placed, its life line not seen (another wall skin?)
                there := 1, e.noLine := true, e.line := "counter went down, life line not seen"
        }
        ; last look: half a line is a wall too (14/12 15:33: a wall placed next
        ; to a rock, moved 45 px aside by the game, line 0.42: called missing,
        ; never followed, broken later without a repair). Followed: placed
        ; again when its line is gone.
        if (there != 1 && !(last && e.line >= WALL_LINE_OFF)) {
            missing.Push(e)
            continue
        }
        followed := false
        for w in stadiumWalls
            followed := followed || w.key = e.key
        if followed
            continue
        e.broken := 0, e.fails := 0, e.nextTry := 0
        stadiumWalls.Push(e), st.placed++
        seenList .= " " e.key "(" e.line ")"
    }
    WallLog("ring: walls seen:" (seenList != "" ? seenList : " none") ", " missing.Length " side(s) without one")
    return missing
}

; Middle of the side between squares (i, j) and (i2, j2) (right or bottom one)
GridSide(g, i, j, i2, j2) {
    v := (i2 = i + 1)
    return { vertical: v, x: Round(v ? g.cx + i2 * g.cw : g.cx + (i + 0.5) * g.cw),
             y: Round(v ? g.cy + (j + 0.5) * g.ch : g.cy + j2 * g.ch) }
}

; The 16 sides around the 4x4 squares, clockwise from the top left
RingSides() {
    sides := []
    loop 4
        sides.Push([A_Index - 3, -3, A_Index - 3, -2])      ; top, left to right
    loop 4
        sides.Push([1, A_Index - 3, 2, A_Index - 3])        ; right, top to bottom
    loop 4
        sides.Push([2 - A_Index, 1, 2 - A_Index, 2])        ; bottom, right to left
    loop 4
        sides.Push([-3, 2 - A_Index, -2, 2 - A_Index])      ; left, bottom to top
    return sides
}

; The same, each corner square left outside: its 2 sides toward the base instead of its 2 outer ones.
; Not a corner that is a rock (closed already), nor one that takes fewer walls with its outer sides.
; closed(s): side s is on a rock's outline, outl: how much of it. out: gets the squares left outside
CornerInnerSides() => [[-2, -2, -1, -2], [-2, -2, -2, -1], [0, -2, 1, -2], [1, -2, 1, -1], [1, 0, 1, 1], [0, 1, 1, 1], [-2, 1, -1, 1], [-2, 0, -2, 1]]

; ==============================================================================
; The walls left once the base is closed (Survival, alone: the game gives 12)
; ==============================================================================
; User 28/12/2026: "the way the enemies come in must not face the base. There must be a corner that
; cuts their sight, else they shoot at it". The way in goes through a corner square of the cross,
; straight on into the square beside the base, and turns there: the wall between the corner and the
; base hides it. Chosen before the walls (ElbowPlan), looked at once they are placed (ElbowCheck).
; (The L of 26/12, made after the ring by taking walls away, never worked once: 28 tries, on corners
; closed by rocks. On 150 real starts a corner is free 115 times, 1 wall more.)
global ELBOW_ON       := true
global ELBOW_OPEN     := 0.25      ; rock outline seen on a side at most, for the enemies to go through it
global ELBOW_ARROWS   := 4         ; arrow points in a square: the enemies walk there
global ELBOW_NEAR     := 45        ; px from the way in where the arrow is looked for...
global ELBOW_POINTS   := 5         ; ... this many points of it at least
global WALLS_ALONE    := 12        ; walls of a player alone in the match
global WALLS_SPARE    := 2         ; kept in hand to replace the ones that fall
global FILL_CROSS_TIME := 20000
global ONE_PATH_WAIT  := 900       ; ms for the arrows to move

WallsInHand(st) => VotePlayersSeen() = 1 && WallCardBuy() = "" ? WALLS_ALONE - st.placed : 0

; The best corner for the way in, 0 = none: { corner, enter, open: sides gone through, sides: the walls
; to place, hall: a wall outside that hides the rest, was, door: the straight way in and its wall }
; closed(s): a rock's outline on side s, outl: how much of it
ElbowPlan(g, sides, more, wayIn, paths, closed, outl) {
    hand := StadiumPlaysSurvival() && VotePlayersSeen() = 1 ? WALLS_ALONE : WallsRead()
    if (!ELBOW_ON || !WALL_CROSS_ON || hand <= WALLS_SPARE)
        return 0
    best := 0, why := ""
    ; corner, the square before it, enter, open, the wall that hides the base, the outer one, the hall, the square after it, its side to the base
    for c in [["1,1", "2,1", [1, 1, 2, 1], [0, 1, 1, 1], [1, 0, 1, 1], [1, 1, 1, 2], [2, 1, 2, 2], "0,1", [0, 0, 0, 1]],
              ["1,1", "1,2", [1, 1, 1, 2], [1, 0, 1, 1], [0, 1, 1, 1], [1, 1, 2, 1], 0, "1,0", [0, 0, 1, 0]],
              ["-2,1", "-3,1", [-3, 1, -2, 1], [-2, 1, -1, 1], [-2, 0, -2, 1], [-2, 1, -2, 2], [-3, 1, -3, 2], "-1,1", [-1, 0, -1, 1]],
              ["-2,1", "-2,2", [-2, 1, -2, 2], [-2, 0, -2, 1], [-2, 1, -1, 1], [-3, 1, -2, 1], 0, "-2,0", [-2, 0, -1, 0]]] {
        why .= ", " SideKey(c[3])
        if (stadiumRocks.Has(c[1]) || stadiumRocks.Has(c[8]) || closed(c[9])) {
            why .= " rock"
            continue
        }
        free := true
        for s in [c[3], c[4]]
            free := free && IsObject(WallEdge(g, s*)) && !closed(s) && outl[SideKey(s)] <= ELBOW_OPEN
        if (!free || !(sure := ElbowReached(g, c[2], c[1], paths, closed))) {
            why .= free ? " not reached" : " closed"
            continue
        }
        list := [], door := 0
        for e in sides
            if (e.key != SideKey(c[3]) && e.key != SideKey(c[4]))
                list.Push(e)
        if (wayIn.key != SideKey(c[3]) && wayIn.key != SideKey(c[4]))
            list.Push(door := wayIn)
        shut := []
        for s in [c[5], c[6]] {
            if (closed(s) && outl[SideKey(s)] >= WALL_OUTLINE_SURE)
                continue
            if SideOfAny(list, SideKey(s)) {
                shut.Push(list[SideIndex(list, SideKey(s))])
                continue
            }
            if !IsObject(e := SpareEdge(g, s)) {
                free := false
                break
            }
            e.arrows := 0, e.cross := 0, list.Push(e), shut.Push(e)
        }
        if (!free || (left := hand - WALLS_SPARE - list.Length - more) < 0) {
            why .= free ? " " list.Length + more " walls" : " under a panel"
            continue
        }
        out := GridSide(g, c[4]*), hall := left && c[7] ? SpareEdge(g, c[7]) : 0
        score := (sure = 2 ? 0 : 2000) + (IsObject(hall) ? 0 : 1000) + Sqrt((out.x - wayIn.x) ** 2 + (out.y - wayIn.y) ** 2)
        if (!best || score < best.score)
            best := { corner: c[1], enter: c[3], open: c[4], inner: c[5], outer: c[6], sides: list, shut: shut, hall: hall, door: door, was: [wayIn.x, wayIn.y], sure: sure = 2, score: score }
    }
    if !best
        WallLog("way in by a corner: none (" hand " walls" why ")")
    return best
}

SideIndex(list, key) {
    for e in list
        if (e.key = key)
            return A_Index
    return 0
}

; Do the enemies get to that square without the inside of the ring: from the squares their arrows are
; seen in, no rock's outline on the way. 2 = yes, 1 = maybe (a side on the way is under a panel, not read), 0 = no
ElbowReached(g, square, corner, paths, closed, hidden := false) {
    arrows := Map(), got := Map(), todo := []
    Inside(i, j) => i >= -2 && i <= 1 && j >= -2 && j <= 1 && !stadiumOut.Has(i "," j)
    for way in paths
        for pt in way.pts {
            i := Floor((pt[1] - g.cx) / g.cw), j := Floor((pt[2] - g.cy) / g.ch), k := i "," j
            if (k != corner && !Inside(i, j))
                arrows[k] := arrows.Get(k, 0) + 1
        }
    for k, n in arrows
        if (n >= ELBOW_ARROWS)
            got[k] := true, todo.Push(k)
    while todo.Length {
        if ((k := todo.Pop()) = square)
            return hidden ? 1 : 2
        q := StrSplit(k, ","), x := Integer(q[1]), y := Integer(q[2])
        for d in [[1, 0], [-1, 0], [0, 1], [0, -1]] {
            i := x + d[1], j := y + d[2], k := i "," j
            if (i < -5 || i > 4 || j < -4 || j > 3 || got.Has(k) || k = corner || Inside(i, j) || stadiumRocks.Has(k))
                continue
            s := d[1] + d[2] > 0 ? [x, y, i, j] : [i, j, x, y], e := GridSide(g, s*), a := WALL_PLAY_AREA
            if (e.x < a[1] || e.x > a[3] || e.y < a[2] || e.y > a[4] || InWallUi(e.x, e.y) ? !hidden : closed(s))
                continue
            got[k] := true, todo.Push(k)
        }
    }
    return hidden ? 0 : ElbowReached(g, square, corner, paths, closed, true)
}

; The ring with the way in by that corner (WallRing). Returns openAt
ElbowRing(g, st, plan) {
    global stadiumRing
    drop := Map(), ring := []
    for s in [plan.enter, plan.open, plan.inner, plan.outer]
        drop[SideKey(s)] := true
    for s in stadiumRing
        if !drop.Has(SideKey(s))
            ring.Push(s)
    ring.Push(plan.open, plan.inner, plan.outer), stadiumRing := ring, stadiumOut[plan.corner] := true, st.elbow := plan
    e := GridSide(g, plan.open*)
    WallLog("way in by a corner: the enemies go by " SideKey(plan.enter) " then " SideKey(plan.open) ", the base hidden by " SideKey(plan.inner) (plan.door ? ", the straight way in " plan.door.key " walled" : "") (plan.sure ? "" : " (part of their way is under a panel, not read)"))
    return [e.x, e.y]
}

; Only one path left, and it comes by the opening? Read again before saying no (the arrows move for a moment)
ElbowSeen(g, plan, openAt, &n) {
    loop 3 {
        Sleep(A_Index = 1 ? ONE_PATH_WAIT : 400)
        paths := ArrowPaths(g), near := 0
        if ((n := CorePaths(g).Length) != 1 || (plan.door && ArrowCrossing(g, plan.door, paths) >= WALL_COMES_IN_MIN))
            continue
        for way in paths
            for pt in way.pts
                near += (pt[1] - openAt[1]) ** 2 + (pt[2] - openAt[2]) ** 2 <= ELBOW_NEAR ** 2
        if (near >= ELBOW_POINTS)
            return true
    }
    return false
}

; The walls are placed: do the enemies come by the corner? No (every path back = the base is closed):
; the straight way in is opened again. Returns openAt
ElbowCheck(g, st, openAt) {
    plan := st.elbow
    if ElbowSeen(g, plan, openAt, &n) {
        WallLog("way in by a corner: made, one path left")
        if (IsObject(plan.hall) && WallCardBuy() = "" && !SideOfAny(stadiumWalls, plan.hall.key)) {
            if (PlaceSpare(g, st, [plan.hall]) && !ElbowSeen(g, plan, openAt, &n)) {
                WallLog("way in by a corner: " n " path(s) with the wall outside " plan.hall.key ": taken away")
                DestroyWall(g, plan.hall, st)
            } else if (i := SideIndex(stadiumWalls, plan.hall.key))
                stadiumWalls.RemoveAt(i)               ; not followed: no yen spent on it, no mine beside it
        }
        SaveDebugCapture("StadiumEntryL", , STADIUM_WALL_CAPTURES)
        return openAt
    }
    SaveDebugCapture("StadiumEntryLBack", , STADIUM_WALL_CAPTURES)
    WallLog("way in by a corner: " n " path(s), not by the corner: the straight way in again")
    if (!plan.door || !SideOfAny(stadiumWalls, plan.door.key) || DestroyWall(g, plan.door, st)) {
        if !plan.door
            for w in plan.shut
                if (SideOfAny(stadiumWalls, w.key) && DestroyWall(g, w, st))
                    break
        if (plan.door && IsObject(e := SpareEdge(g, plan.open)))
            PlaceSpare(g, st, [e])
        return plan.was
    }
    for w in plan.shut                                 ; the base must never stay closed: any of them is enough
        if (SideOfAny(stadiumWalls, w.key) && DestroyWall(g, w, st)) {
            WallLog("way in by a corner: the straight one could not be opened, wall " w.key " taken away")
            return openAt
        }
    WallLog("way in by a corner: no wall could be taken away: THE BASE MAY BE CLOSED")
    return openAt
}

; A side as WallEdge, also when its middle is under a panel of the game: clicked farther along. 0 = can't be
SpareEdge(g, s) {
    if (IsObject(e := WallEdge(g, s*)) && !e.hidden) {
        e.why := "L"
        return e
    }
    e := GridSide(g, s*), a := WALL_PLAY_AREA, out := e.vertical ? (e.x > g.cx ? -1 : 1) : (e.y > g.cy ? -1 : 1)
    for off in [15, -15, 28, -28] {
        x := e.x + (e.vertical ? out * WALL_HOVER_IN : off), y := e.y + (e.vertical ? off : out * WALL_HOVER_IN)
        if !(x < a[1] || x > a[3] || y < a[2] || y > a[4] || InWallUi(x, y) || OnMatchButton(x, y))
            return { key: SideKey(s), x: e.x, y: e.y, hx: x, hy: y, vertical: e.vertical, hidden: false, why: "L"
                   , dist: Round(Sqrt((e.x - g.cx) ** 2 + (e.y - g.cy) ** 2)) }
    }
    return 0
}

; Walls of the hand on these sides. True: all there
PlaceSpare(g, st, list) {
    if !list.Length
        return true
    for e in list
        st.edges[e.key] := e, QuickWall(e, st)
    missing := CheckRingWalls(g, st, list), again := []
    for e in missing
        if !wallCover.Has(e.key)
            QuickWall(e, st), again.Push(e)
    if again.Length
        CheckRingWalls(g, st, again, true)
    for e in list
        if !SideOfAny(stadiumWalls, e.key)
            return false
    return true
}

; One of our walls taken away: clicked, X (its panel has "Destroy"). X sells a unit: only with a
; panel titled "Defense"
DestroyWall(g, w, st) {
    SendGameKey("q")
    for at in WallBricks(g, w) {
        x := at[1], y := at[2]
        if (InWallUi(x, y) || OnMatchButton(x, y))
            continue
        CloseDefensePanel()
        BetterClick(x, y, , , 0)
        if !WaitUntil(DefensePanelSeen, 600, 40)
            continue
        SaveDebugCapture("StadiumWallPanel", , STADIUM_WALL_CAPTURES)
        SendGameKey("x")
        WaitUntil(() => !DefensePanelSeen(), 800, 40)
        CloseDefensePanel()
        if !WaitUntil(() => WallThere(g, w) != 1, 800, 80)
            continue
        i := stadiumWalls.Length
        while (i >= 1) {
            if (stadiumWalls[i].key = w.key)
                stadiumWalls.RemoveAt(i)
            i--
        }
        st.placed--
        WallLog("wall " w.key " destroyed")
        return true
    }
    path := SaveDebugCapture("StadiumWallNotBroken", , true)
    WallLog("wall " w.key ": not destroyed" (path != "" ? " (capture: " path ")" : ""))
    return false
}

; Where a wall can be clicked: its bricks are drawn past its line, away from the base. On the line
; itself the click fell on the ground half of the time (29/12/2026: 6 matches with the base left closed)
WallBricks(g, w) {
    points := []
    for spot in [[0, 11], [-18, 11], [18, 11], [0, 16], [0, 6]] {
        at := WallLineAt(g, w, spot[1])
        points.Push(w.vertical ? [at[1] + (w.x >= g.cx ? spot[2] : -spot[2]), at[2]] : [at[1], at[2] + (w.y >= g.cy ? spot[2] : -spot[2])])
    }
    return points
}

; The life line of a wall on the screen, "along" px from its middle (as WallLineCover)
WallLineAt(g, w, along := 0) => w.vertical
    ? [w.x + (w.x >= g.cx ? 1 : -1) * Round(-6 + 0.075 * (w.y + along - g.cy)), w.y + along]
    : [w.x + along, w.y + Round(15.5 - 0.031 * (w.y - g.cy))]

; How many paths now. More than before: read again, the arrows move for a moment
PathsNow(g, was) {
    n := CorePaths(g).Length
    loop 2 {
        if (n <= was)
            break
        Sleep(400)
        n := Min(n, CorePaths(g).Length)
    }
    return n
}

; One wall more and there are MORE paths than before: it closed the last way in, the enemies come from
; everywhere again (user 29/12/2026: "2 paths, you put one, a third one appears: break it"). Taken away,
; never placed again on that side in this match. True: it was that
WallBringsPaths(g, e, st, was) {
    if (!was || (n := PathsNow(g, was)) <= was)
        return false
    WallLog("side " e.key ": " was " path(s) before this wall, " n " with it: every way in was closed, taken away")
    if !DestroyWall(g, e, st)
        return false
    wallCover[e.key] := true
    AddToLog("Heaven's Stadium: a wall closed every way in, taken away")
    Sleep(ONE_PATH_WAIT)
    return true
}

; Everything is placed and the enemies still come from everywhere: no way in is left. The wall the
; closest to an arrow is taken away (those of the way in by a corner first). Returns that wall, 0 = none
global BASE_CLOSED_PATHS := 3
OpenBaseAgain(g, st, openAt) {
    if (st.HasOwnProp("few") || !stadiumWalls.Length || (n := PathsNow(g, BASE_CLOSED_PATHS - 1)) < BASE_CLOSED_PATHS)
        return 0
    WallLog(n " paths with the walls up: every way in is closed")
    list := [], paths := ArrowPaths(g), first := Map()
    if st.HasOwnProp("elbow") {
        if st.elbow.door
            first[st.elbow.door.key] := true
        for w in st.elbow.shut
            first[w.key] := true
    }
    for w in stadiumWalls {
        if ((w.HasOwnProp("hidden") && w.hidden) || WallTopSide(g, w))
            continue
        w.openRank := MinePathDist(w.x, w.y, openAt, paths) + (first.Has(w.key) ? -1000 : 0), i := 1
        while (i <= list.Length && list[i].openRank <= w.openRank)
            i++
        list.InsertAt(i, w)
    }
    for w in list {
        if (A_Index > 3)
            break
        if !DestroyWall(g, w, st)
            continue
        Sleep(ONE_PATH_WAIT)
        if ((now := PathsNow(g, BASE_CLOSED_PATHS - 1)) < n) {
            wallCover[w.key] := true
            WallLog("wall " w.key " taken away: " now " path(s) now")
            AddToLog("Heaven's Stadium: every way in was closed, one wall taken away")
            return w
        }
        QuickWall(w, st)                       ; not that one: back
        if (w.counted != 0)
            st.placed++, stadiumWalls.Push(w)
    }
    WallLog("no wall changed the paths: THE BASE MAY BE CLOSED")
    return 0
}

; The corners still walled on their outer sides: closed on the base's side too (user 26/12/2026:
; "je veux la croix moi aussi"). Not the ones that rocks close
FillCross(g, st, openAt, paths) {
    if (!WALL_CROSS_ON || !StadiumPlaysSurvival() || A_TickCount - st.start > FILL_CROSS_TIME || (hand := WallsInHand(st) - WALLS_SPARE) < 1 || (angles := CorePaths(g)).Length != 1)
        return
    rock := Map()
    for c in [["-2,-2", "-3,-2,-2,-2", "-2,-3,-2,-2"], ["1,-2", "1,-2,2,-2", "1,-3,1,-2"], ["1,1", "1,1,2,1", "1,1,1,2"], ["-2,1", "-3,1,-2,1", "-2,1,-2,2"]]
        if !(SideOfAny(stadiumWalls, c[2]) || SideOfAny(stadiumWalls, c[3]))
            rock[c[1]] := true
    list := [], corners := Map(), keys := ""
    for e in GuestSecondRow(g, paths, angles[1], openAt, { sure: true, top: false }, Map(), hand + 2 * rock.Count)
        if (!rock.Has(e.corner) && st.outl.Get(e.key, 0) < WALL_OUTLINE_SURE && list.Length < hand)
            list.Push(e), corners[e.corner] := true, keys .= " " e.key
    if !list.Length
        return
    WallLog("ring: " hand + WALLS_SPARE " wall(s) in hand, corner(s) closed on the base's side too:" keys)
    all := PlaceSpare(g, st, list), i := list.Length
    while (i >= 1) {                           ; the last ones first, until one path is left again
        e := list[i--]
        if (SideOfAny(stadiumWalls, e.key) && WallBringsPaths(g, e, st, 1))
            all := false
    }
    if all
        for k in corners
            stadiumOut[k] := true
}

CrossSides(g, rocks, closed, outl, out) {
    sides := RingSides()
    ; corner square, its outer sides, its inner ones, each with the square on the base's side
    for c in [[-2, -2, [[-2, -3, -2, -2], [-3, -2, -2, -2]], [[[-2, -2, -1, -2], "-1,-2"], [[-2, -2, -2, -1], "-2,-1"]]],
              [1, -2, [[1, -3, 1, -2], [1, -2, 2, -2]], [[[0, -2, 1, -2], "0,-2"], [[1, -2, 1, -1], "1,-1"]]],
              [1, 1, [[1, 1, 2, 1], [1, 1, 1, 2]], [[[1, 0, 1, 1], "1,0"], [[0, 1, 1, 1], "0,1"]]],
              [-2, 1, [[-2, 1, -2, 2], [-3, 1, -2, 1]], [[[-2, 1, -1, 1], "-1,1"], [[-2, 0, -2, 1], "-2,0"]]]] {
        if rocks.Has(c[1] "," c[2])
            continue
        outer := 0, inner := 0
        for s in c[3] {
            e := WallEdge(g, s*)                 ; (under the vote box or a panel: its texts are no outline)
            outer += !(IsObject(e) && !e.hidden && closed(s) && outl[SideKey(s)] >= WALL_OUTLINE_SURE)
        }
        for q in c[4]
            inner += !(rocks.Has(q[2]) || (closed(q[1]) && outl[SideKey(q[1])] >= WALL_OUTLINE_SURE))
        if (outer < inner)
            continue
        out[c[1] "," c[2]] := true, kept := [], added := false
        for s in sides {
            if (SideKey(s) != SideKey(c[3][1]) && SideKey(s) != SideKey(c[3][2]))
                kept.Push(s)
            else if !added
                added := true, kept.Push(c[4][1][1], c[4][2][1])
        }
        sides := kept
    }
    keys := ""
    for k in out
        keys .= " " k
    WallLog("ring: a cross, corner square(s) left outside:" (keys != "" ? keys : " none"))
    return sides
}

SideKey(s) => s[1] "," s[2] "," s[3] "," s[4]
; Nothing of ours in that ring square: a rock, or a corner left outside
ShutSquare(k) => stadiumRocks.Has(k) || stadiumOut.Has(k)

; A wall on side e: the mouse on the line, in the square on the core's side;
; refused, once more 12 px in the other square (14/12 12:54: a wall refused
; at 333,479). Pushed in stadiumWalls (repairs during the match).
PlaceWallOn(g, e, st, settle) {
    st.tries++
    st.edges[e.key] := e
    ok := TryStadiumWall(g, e, settle)
    if (!ok && !WallsDone(st) && !wallCover.Has(e.key)) {
        e2 := e.Clone()
        e2.hx := e.vertical ? e.x + (e.x - e.hx) * 3 : e.x
        e2.hy := e.vertical ? e.y : e.y + (e.y - e.hy) * 3
        a := WALL_PLAY_AREA
        if !(e2.hx < a[1] || e2.hx > a[3] || e2.hy < a[2] || e2.hy > a[4] || InWallUi(e2.hx, e2.hy)) {
            WallLog("   again, mouse " e2.hx "," e2.hy " (other square)")
            st.tries++
            if (ok := TryStadiumWall(g, e2, settle))
                e := e2
        }
    }
    if ok {
        st.placed++
        e.broken := 0, e.fails := 0, e.nextTry := 0
        stadiumWalls.Push(e)
        WallLog("wall " st.placed " placed (life line " e.line ")")
    }
    return ok
}

; Arrow pixels on a side (crossing it: within 12 px of its line)
; Arrow points in the square (i, j), out of the UI
ArrowsInSquare(g, paths, sq) {
    x1 := g.cx + sq[1] * g.cw, y1 := g.cy + sq[2] * g.ch, n := 0
    for way in paths {
        for pt in way.pts {
            if (pt[1] >= x1 && pt[1] < x1 + g.cw && pt[2] >= y1 && pt[2] < y1 + g.ch && !InWallUi(pt[1], pt[2]))
                n++
        }
    }
    return n
}

ArrowsOnSide(g, e, paths) {
    n := 0
    for way in paths {
        for pt in way.pts {
            if e.vertical ? (Abs(pt[1] - e.x) <= 12 && Abs(pt[2] - e.y) <= g.ch / 2)
                          : (Abs(pt[2] - e.y) <= 12 && Abs(pt[1] - e.x) <= g.cw / 2)
                n++
        }
    }
    return n
}

; Part of a side along which a rock's outline is drawn (white or green line).
; The outlines are not exactly on the computed grid (17/12 10:22: 9 to 20 px
; lower, up to 14 px right; 4 rocks, 1 seen, walls clicked on the others):
; looked for from 8 px above to 22 px below a horizontal side, 10 px left to
; 16 px right of a vertical one. A piece hidden by an arrow (pink) does not
; count (10:22: the top-left rock's side under an arrow, 27 %).
; readable: part of the side not hidden by arrows
SideOutline(g, e, shot := true, &readable := 1) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    half := (e.vertical ? g.ch : g.cw) // 2 - 6
    b := e.vertical ? WALL_OUTLINE_BAND_V : WALL_OUTLINE_BAND_H
    if e.vertical
        x1 := e.x + b[1], x2 := e.x + b[2], y1 := e.y - half, y2 := e.y + half
    else
        x1 := e.x - half, x2 := e.x + half, y1 := e.y + b[1], y2 := e.y + b[2]
    Critical("On")
    if shot
        ft.ScreenShot(x1 + sx, y1 + sy, x2 + sx, y2 + sy)
    hit := 0, n := 0, t := -half
    while (t <= half) {
        d := b[1], found := false, pink := false
        while (d <= b[2]) {
            x := e.vertical ? e.x + d : e.x + t, y := e.vertical ? e.y + t : e.y + d
            c := ft.GetColor(x + sx, y + sy, 0)
            ; the white of an arrow's chevrons is no outline (17/12 12:56: a
            ; side crossed by arrows read 54 %, called closed: a 2nd hole)
            if (IsRockOutline(c) && !NearArrowPink(ft, x + sx, y + sy)) {
                found := true
                break
            }
            pink := pink || IsArrowPink(c)
            d += 2
        }
        if (found || !pink)
            n++, hit += found
        t += 3
    }
    Critical("Off")
    readable := n / ((2 * half) // 3 + 1)
    return n >= 6 ? hit / n : 0
}

; Arrow pink within 4 px (the white middle of a chevron has pink edges; a
; rock's outline has floor or rock around it)
NearArrowPink(ft, x, y) {
    for o in [[-2, 0], [2, 0], [0, -2], [0, 2], [-4, 0], [4, 0], [0, -4], [0, 4], [-3, -3], [3, 3], [-3, 3], [3, -3]] {
        if IsArrowPink(ft.GetColor(x + o[1], y + o[2], 0))
            return true
    }
    return false
}

; White (not the pink-white of the arrows) or pure green outline (00A7..00FF,
; no red, no blue: not the light green 5FFF47 of the "+100 HP! You have
; 400/400 HP" text of the heal, read as rock outlines under it, 17/12 21:09:
; a bottom side called closed, the way in all the match)
IsRockOutline(c) {
    r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
    return (r >= 215 && g >= 215 && b >= 215 && Abs(r - g) < 18 && Abs(r - b) < 18 && Abs(g - b) < 18)
        || (g >= 170 && r <= 40 && b <= 40)
}

; 2. Ways in still there after the ring (a side refused, a rock not seen):
; the arrows are read, the way in by the opening stays open, the others are
; closed one by one on the sides they cross.
WallArrowLoop(g, st, openAt) {
    stuck := []
    loop {
        paths := ArrowPaths(g)
        list := ""
        for way in paths
            list .= " [" way.ex "," way.ey " n" way.n (NearEntry(stuck, way) ? " can't close" : "") "]"
        WallLog(paths.Length " way(s) in:" list)
        if (paths.Length <= 1 || WallsDone(st))
            break
        ; The way in that stays open: the one going by the ring's opening,
        ; else one that can't be closed (e.g. under the vote box), else the
        ; biggest. All the others are closed, the smallest first.
        open := 0, openD := 70 ** 2
        for way in paths {
            for pt in way.pts {
                if ((d := (pt[1] - openAt[1]) ** 2 + (pt[2] - openAt[2]) ** 2) < openD)
                    open := way, openD := d
            }
        }
        for way in paths {
            if (!open && NearEntry(stuck, way)) {
                open := way
                break
            }
        }
        target := 0
        i := paths.Length
        while (i >= 1 && !target) {
            way := paths[i--]
            if (way != (open ? open : paths[1]) && !NearEntry(stuck, way))
                target := way
        }
        if !target
            break
        ok := false
        for e in PathEdges(g, target) {
            if (st.tried.Has(e.key) || wallCover.Has(e.key))
                continue
            st.tried[e.key] := true
            WallLog("way in " target.ex "," target.ey ": side " e.key " at " e.x "," e.y (e.vertical ? " (vertical)" : " (horizontal)")
                . ", mouse " e.hx "," e.hy (e.HasOwnProp("why") ? " (" e.why ")" : ""))
            if PlaceWallOn(g, e, st, WALL_SETTLE_MS) {
                ok := true
                ; the arrows move around the new wall: a way in that could not
                ; be closed may now go through another side (obstacles are
                ; random, user 14/12: nothing is known before the screen)
                stuck := []
                break
            }
            if WallsDone(st)
                break
        }
        if !ok {
            WallLog("way in " target.ex "," target.ey ": can't be closed")
            stuck.Push([target.ex, target.ey])
        }
    }
    WallLog(paths.Length <= 1 ? (paths.Length ? "one way in left" : "no arrow seen") : paths.Length " ways in left")
}

; Macro log + Debug\StadiumWalls.txt (every choice, to check the walls later)
WallLog(text) {
    AddToLog("Stadium walls: " text)
    if DirExist(A_ScriptDir "\Debug")
        try FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " text "`n", A_ScriptDir "\Debug\StadiumWalls.txt", "UTF-8-RAW")
}

NearEntry(list, p) {
    for q in list {
        if (Abs(q[1] - p.ex) <= WALL_SAME_ENTRY && Abs(q[2] - p.ey) <= WALL_SAME_ENTRY)
            return true
    }
    return false
}

; One wall: key 7, mouse in the square near the side, click, q (as PlaceUnit).
; The answer (counter down, "already a wall there", "against cover") is taken
; as soon as it shows, "settle" ms at most (user 19/12/2026: "much faster").
; e.stood: it was standing, nothing placed; e.sure: the game said so to this
; click (e.said: with a text; e.paid: "Wall repaired!", it was hurt).
TryStadiumWall(g, e, settle := WALL_SETTLE_MS) {
    e.stood := false, e.sure := false, e.said := false, e.paid := false
    if (WallCardBuy() = "dim") {              ; "Not enough Yen for a wall!": no click
        if !e.HasOwnProp("line")
            e.line := -1
        return false
    }
    e.askedAt := A_TickCount
    CloseDefensePanel()                       ; opened by a click on a wall: over the card's counter and the left walls
    before := WallAnswers(), count := WallCountMask(), card := WallCard()
    SendGameKey(STADIUM_WALL_KEY)             ; same key as the ring (US scan code, any keyboard layout)
    Sleep(WALL_QUICK_KEY_WAIT)
    PlaceClick(e.hx, e.hy)
    Sleep(WALL_QUICK_CLICK_WAIT)
    SendGameKey("q")
    Sleep(50)
    SendGameKey("q")
    PictureWait(WALL_COUNT_WAIT)                    ; the card no longer selected: its counter can be read
    start := A_TickCount
    loop {
        ; refused against a rock: no wall, whatever the life line seems to say
        ; (17/12 10:50: the top wall's line read under the red banner)
        now := WallAnswers()
        if (now.cover > before.cover) {
            WallIsCover(e)
            return false
        }
        if (WallCountChange(count) = 1 || WallCardTaken(card)) {     ; placed, or a hurt wall repaired (that takes a wall too): the text tells
            if (now.repaired <= before.repaired)
                Sleep(60), now := WallAnswers()
            if (now.repaired <= before.repaired) {
                e.noLine := (WallThere(g, e) != 1)      ; its line may come a bit later: followed from there
                return true
            }
        }
        ; "There is already a wall there!" or "Wall repaired!": it was standing,
        ; its line not readable
        if (now.already > before.already || now.repaired > before.repaired) {
            WallThere(g, e)                   ; e.line up to date
            e.stood := true, e.sure := true, e.said := true, e.paid := now.repaired > before.repaired
            return true
        }
        if (A_TickCount - start >= settle)
            break
        Sleep(40)
    }
    if (now.already || now.repaired) {        ; the text of the wall clicked just before, or of this one
        WallThere(g, e)
        e.stood := true, e.said := true
        return true
    }
    if (WallThere(g, e) = 1) {                ; its life line is there (the only sign: the bricks' colour depends on the wall)
        ; ...but the wall counter did not move: nothing placed, the wall was
        ; standing (its line hidden by enemies when read; 17/12 22:03: "placed
        ; again" at 215,434, counter still x2, the fallen wall never looked for)
        e.stood := (WallCountChange(count) = 0) || (IsNumber(card) && WallCard() = card), e.sure := e.stood
        return true
    }
    ; built a bit late: looked at once more (14/12 13:15: walls counted as
    ; missing were there, a 2nd one was clicked on top: "There is already a
    ; wall there!")
    Sleep(300)
    if (WallThere(g, e) = 1)
        return true
    if WallCountedPlaced(e, count, card)
        return true
    WallLog((e.HasOwnProp("noLine") && e.noLine) ? "   wall at " e.x "," e.y " still there (the wall counter did not move)"
        : "no wall at " e.x "," e.y " (life line " e.line ")")
    ; a player stood there: the click opened their profile, over the right walls
    ; (22/12/2026 08:17 and 09:15)
    CloseProfileIfOpen(R_CLOSE_PROFILE)
    return false
}

; The game said this wall stands, and no "A wall has fallen!" since
WallKnown(w) => w.HasOwnProp("known") && w.known && A_TickCount - w.known < WallMemory(w)
WallMemory(w) => WALL_MEMORY_TIMES[Min(Max(w.HasOwnProp("confirms") ? w.confirms : 1, 1), WALL_MEMORY_TIMES.Length)]

; The game said "There is already a wall there!"
WallConfirmed(w) {
    w.known := A_TickCount, w.unsureAt := 0, w.stoodOnce := true
    w.confirms := (w.HasOwnProp("confirms") ? w.confirms : 0) + 1
    w.clear := 0, w.goneAt := 0, w.hurtLooks := 0, w.low := 1      ; (hurt: the click has repaired it)
    if (w.HasOwnProp("early") && w.early)
        w.noEarly := true
    w.early := false
    w.learn := { n: 0, seen: Map(), since: A_TickCount }      ; it stands and was not read so: what can be seen of it?
}

; One more look at a wall that stands for sure (WallConfirmed, or just placed
; with no line seen): the columns of its line seen green on more than half of
; WALL_LEARN_LOOKS looks are the ones it is read on from now on.
WallLearnLook(w) {
    if !(w.HasOwnProp("learn") && w.learn)
        return
    l := w.learn
    if (A_TickCount - l.since > WALL_LEARN_TIME || w.HasOwnProp("badMask")) {
        w.learn := 0
        return
    }
    l.n++
    for t in w.lit
        l.seen[t] := l.seen.Get(t, 0) + 1
    if (l.n < WALL_LEARN_LOOKS)
        return
    w.learn := 0, mask := Map()
    for t, n in l.seen
        if (n * 2 > l.n)
            mask[t] := true
    old := w.HasOwnProp("mask") && w.mask
    if (mask.Count >= WALL_LEARN_COLS) {
        w.hiddenTimes := 0
        if (mask.Count * 10 >= w.cols * 9) {     ; all of it can be seen: something passed over it
            w.mask := 0
            return
        }
        w.mask := mask, w.clear := 0
        if !(w.HasOwnProp("learnt") && w.learnt)
            w.learnt := true, w.known := 0       ; it can be read from now on: no need to wait for the end of the memory
        if !old
            WallLog("wall at " w.x "," w.y ": " mask.Count " of its " w.cols " columns can be seen, read on these only")
        return
    }
    if old                                       ; its part was hidden just now (enemies, an attack): kept
        return
    w.hiddenTimes := (w.HasOwnProp("hiddenTimes") ? w.hiddenTimes : 0) + 1
    if (w.hiddenTimes >= WALL_HIDDEN_TIMES && !(w.HasOwnProp("noLine") && w.noLine)) {
        w.noLine := true, w.broken := 0, w.unsureAt := 0
        WallLog("wall at " w.x "," w.y ": its line can't be seen (" mask.Count " of " w.cols " columns): clicked when a wall falls, else every "
            WALL_HIDDEN_EVERY // 60000 " min")
    }
}

; Time to click a hidden wall, to be sure that it still stands
WallHiddenDue(w) => w.HasOwnProp("hiddenTimes") && w.hiddenTimes >= WALL_HIDDEN_TIMES
    && A_TickCount - (w.HasOwnProp("askedAt") ? w.askedAt : 0) >= WALL_HIDDEN_EVERY && A_TickCount >= w.nextTry

; The mouse on a wall followed: the game draws that wall and its line in white,
; it would read as broken. Moved to the XP bar (UNIT_PARK_POINTS).
WallMouseAway() {
    RobloxOrigin(&ox, &oy)
    mode := A_CoordModeMouse
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my)
    CoordMode("Mouse", mode)
    mx -= ox, my -= oy
    for w in stadiumWalls {
        if (Abs(mx - w.x) <= (w.vertical ? 50 : 55) && Abs(my - w.y) <= (w.vertical ? 55 : 45)) {
            HoverPoint(UNIT_PARK_POINTS[1][1], UNIT_PARK_POINTS[1][2])
            return true
        }
    }
    return false
}

; Placed again, or "A wall has fallen!": what was known of it is over
WallForget(w, placed := false) {
    w.known := 0, w.confirms := 0, w.clear := 0, w.goneAt := 0, w.early := false
    if placed
        w.noEarly := false, w.hurtLooks := 0, w.low := 1
}

; A wall in memory: its line was well seen since, and now it is gone
WallGoneEarly(w, there) {
    if !w.HasOwnProp("clear")
        w.clear := 0, w.goneAt := 0
    ; (half a line is not a wall that was well seen: the enemies' bars in the hole)
    if (there = 1 || w.line < 0) {
        w.goneAt := 0
        if (there = 1 && w.line >= WALL_CLEAR_LINE && w.green >= WALL_CLEAR_LINE)
            w.clear++
        return false
    }
    if (w.clear < WALL_CLEAR_READS || (w.HasOwnProp("noEarly") && w.noEarly))
        return false
    if !w.goneAt
        w.goneAt := A_TickCount
    return A_TickCount - w.goneAt >= WALL_GONE_TIME && A_TickCount - w.known >= WALL_GONE_FROM
}

; That wall's line is behind the open unit panel
WallUnderPanel(w) {
    z := WALL_PANEL_ZONE, hx := w.vertical ? 12 : 45, hy := w.vertical ? 45 : 12, y := w.vertical ? w.y : w.y + 16
    return w.x + hx > z[1] && w.x - hx < z[3] && y + hy > z[2] && y - hy < z[4]
}
; The wall counter went down since that mask: the wall is placed, its life
; line not seen (another wall skin?)
WallCountedPlaced(e, count, card := "") {
    if (WallCountChange(count) != 1 && !WallCardTaken(card))
        return false
    e.noLine := true
    WallLog("wall at " e.x "," e.y " placed (the wall counter went down; its life line is not seen: another wall skin?)")
    return true
}

; After the walls: every side clicked with bricks on it is a wall, even one
; not seen at the time (14/12 13:15: 7 walls placed, 4 followed): all are
; followed during the match.
FollowSeenWalls(g, st) {
    ft := FindText()
    ft.ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
    for k, e in st.edges {
        followed := false
        for w in stadiumWalls
            followed := followed || w.key = e.key
        if (followed || WallThere(g, e, false) != 1)
            continue
        e.broken := 0, e.fails := 0, e.nextTry := 0
        stadiumWalls.Push(e)
        WallLog("wall seen at " e.x "," e.y " (life line " e.line "): followed too")
    }
}

; ==============================================================================
; Few walls in hand: the walls of the map, away from the base
; ==============================================================================
; User 27/12/2026: "as it places few walls, when one falls there is a new path and the macro does
; not fill it". The map has walls of its own (green life line); the paths go around them. One falls:
; the enemies come by a side that no arrow crossed at the start, so left open. 14:07, 14:10, 14:16:
; "the fallen wall was not found", 4 or 5 walls still in hand. They are kept in a list, looked at only when the
; game says "A wall has fallen!": the one gone is placed again. Not found, or refused: the open sides of the
; base are walled, never the way in.
global stadiumFarWalls := []
global wallOpenSides   := []         ; sides of the base left open at the start (few walls in hand)
global wallNewWay      := 0          ; tick: a wall fell and was not found yet
global FAR_WALL_FROM   := 0.8        ; part of the side with a life line at the start: a wall of the map
global FAR_WALL_SIDES  := 2          ; base sides walled when that wall can't be placed again (the closest ones)
global NEW_WAY_TIME    := 30000      ; ms at most to deal with it

WallsWatched() => stadiumWalls.Length || stadiumFarWalls.Length || wallOpenSides.Length

FindFarWalls(g, shot := true) {
    global stadiumFarWalls := []
    if shot
        FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
    ring := Map(), names := ""
    for s in stadiumRing                           ; (closed or open, these are known already)
        ring[SideKey(s)] := true
    loop 11 {
        i := A_Index - 7
        loop 9 {
            j := A_Index - 6
            for s in [[i, j, i + 1, j], [i, j, i, j + 1]] {
                if (Min(s*) >= -1 && Max(s*) <= 0)          ; between the 4 middle squares
                    continue
                if (ring.Has(SideKey(s)) || SideOfAny(stadiumWalls, SideKey(s)) || !(e := WallEdge(g, s*)) || e.hidden)
                    continue
                if (WallThere(g, e, false) != 1 || e.green < FAR_WALL_FROM)
                    continue
                e.why := "far", e.placed := false, stadiumFarWalls.Push(e), names .= " " e.x "," e.y
            }
        }
    }
    WallLog(stadiumFarWalls.Length " wall(s) of the map away from the base" (names != "" ? ":" names : "") ", " wallOpenSides.Length " side(s) of the base left open: used if one falls")
}

; A wall has fallen, none of the base's: the map's one that is gone is placed again. Returns 1 = done,
; 0 = none seen gone, else the wall of the map that can't be placed again
FixFarWalls() {
    global stadiumFarWalls
    gone := []
    loop 2 {                                       ; seen gone twice
        if (A_Index = 2 && !gone.Length)
            break
        if (A_Index = 2)
            Sleep(250)
        FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
        now := []
        for w in (A_Index = 1 ? stadiumFarWalls : gone)
            if (WallThere(stadiumWallGrid, w, false) = 0)
                now.Push(w)
        gone := now
    }
    done := false, lost := 0
    for w in gone {
        if (UnitClickDueWithin(WALL_FIX_MARGIN) || StadiumEndScreen() || WallCardBuy() = "dim")
            break
        WallLog("wall of the map at " w.x "," w.y " gone (life line " w.line "): a wall there")
        ok := TryStadiumWall(stadiumWallGrid, w, WALL_REPAIR_SETTLE)
        if (ok && w.stood) {
            WallLog("   it was standing")
            continue
        }
        if ok {
            done := w.placed := true
            WallLog("   placed")
            continue
        }
        WallLog("   not placed there")
        lost := w, at := ArrayIndexOf(stadiumFarWalls, w)
        if at
            stadiumFarWalls.RemoveAt(at)
    }
    return lost ? lost : done
}

; Which open side first when the fallen wall is not seen: the closest to a path that did not come by the
; way in (the enemies are there), then the farthest from the way in (no unit there). The smallest first
NewWayRank(e, paths, openAt) {
    near := 200
    for way in paths {
        d := 200, byOpening := false
        for pt in way.pts {
            byOpening := byOpening || (pt[1] - openAt[1]) ** 2 + (pt[2] - openAt[2]) ** 2 < 70 ** 2
            d := Min(d, Sqrt((pt[1] - e.x) ** 2 + (pt[2] - e.y) ** 2))
        }
        if !byOpening
            near := Min(near, d)
    }
    return Round(near * 10 - Sqrt((e.x - openAt[1]) ** 2 + (e.y - openAt[2]) ** 2))
}

; The sides of the base left open at the start: walled now. from: the fallen wall, only the closest
; ones; 0 = not known, as many as the walls in hand but one. True: over (else called again)
CloseOpenSides(from := 0) {
    global wallOpenSides
    hand := WallsRead(), most := from ? FAR_WALL_SIDES : hand > 1 ? hand - 1 : hand = -1 && WallCardBuy() = "" ? FAR_WALL_SIDES : 1
    list := []
    for o in wallOpenSides {
        if (SideOfAny(stadiumWalls, o.key) || wallCover.Has(o.key) || !(e := WallEdge(stadiumWallGrid, StrSplit(o.key, ",")*)))
            continue
        e.arrows := 0, e.far := from ? (e.x - from.x) ** 2 + (e.y - from.y) ** 2 : o.rank
        at := 1
        while (at <= list.Length && list[at].far <= e.far)
            at++
        list.InsertAt(at, e)
    }
    if !list.Length {
        WallLog("   every side of the base is closed already")
        return true
    }
    n := 0
    for e in list {
        if (n >= most)
            break
        if (UnitClickDueWithin(WALL_FIX_MARGIN))
            return false
        if StadiumEndScreen()
            return true
        if (WallCardBuy() != "") {                 ; none left in hand: bought when the yen are there (BuyMissingWalls)
            if (WALL_BUY_ON && !SideOfAny(wallToBuy, e.key))
                e.why := "buy", e.buyTries := 0, wallToBuy.Push(e), n++, WallLog("side " e.key " at " e.x "," e.y " open, no wall left in hand: bought during the match")
            continue
        }
        WallLog("new way in: side " e.key " at " e.x "," e.y " of the base walled")
        if TryStadiumWall(stadiumWallGrid, e, WALL_REPAIR_SETTLE) {
            e.why := "new way", e.broken := 0, e.fails := 0, e.nextTry := 0, stadiumWalls.Push(e), n++
            WallLog(e.stood ? "   a wall was there" : "   placed")
        } else
            WallLog("   not placed")
        for o in wallOpenSides
            if (o.key = e.key) {
                o.newTries := (o.HasOwnProp("newTries") ? o.newTries : 0) + 1
                if (SideOfAny(stadiumWalls, e.key) || o.newTries >= 2)       ; refused: once more at the next fall
                    wallOpenSides.RemoveAt(A_Index)
                break
            }
    }
    return true
}

; A wall fell (few walls in hand) and it is none of the base's
FillNewWay() {
    global wallNewWay, wallVoteGone := true        ; the enemies are here: the vote is over
    if (A_TickCount - wallNewWay > NEW_WAY_TIME) {
        wallNewWay := 0
        return
    }
    from := FixFarWalls()
    if UnitClickDueWithin(WALL_FIX_MARGIN)         ; a Buffer / Rukia click first: the rest at the next look
        return
    if (IsObject(from) || !from) {
        if !IsObject(from)
            WallLog("   the fallen wall is not seen: the open sides of the base are walled")
        if !CloseOpenSides(from)
            return
    }
    wallNewWay := 0
}

; ==============================================================================
; During the match: broken walls placed again
; ==============================================================================
; Every WALL_CHECK_EVERY: the life line of each wall placed is looked at
; again. Gone (WallThere = 0) WALL_BROKEN_READS times in a row = broken:
; placed again on the same side (key 7, same mouse spot).
; Not while a Buffer / Rukia click is near (their timing comes first), the card
; picker is on screen or a unit panel is open (the left panel covers the
; left walls). A wall not placed again (no wall left?) is tried again after
; WALL_FIX_RETRY, at most WALL_FIX_TRIES times.
; The game writes "A wall has fallen! The zombies have a new way in!!!" in
; yellow at the bottom when a wall breaks (picture of 17/12): looked for every
; WALL_NOTICE_EVERY, even with a unit panel open (then closed). Seen: the
; walls are looked at now, one look under the line is enough (no 2nd read),
; and if no followed wall reads broken, the walls with no life line seen are
; tried (FixUnseenWalls).
; inPanel: called in the middle of an upgrade, the unit panel is open. The text
; "A wall has fallen!" and the walls not behind the panel are looked at; it is
; closed only to place a wall. Returns true when it closed the panel.
StadiumWallTick(inPanel := false) {
    global wallNextCheck, wallBusy, wallNoticeNext, wallNoticeShots, wallFixShots, wallLastLook, wallFixedAt, wallAlertAt, wallPanelNext, wallNewWay
    if ((!WallsWatched() && !wallLater.Length && !wallToBuy.Length) || wallBusy)
        return false
    if (bufferBusy || bufferPaused || rukiaBusy) {
        WallIdleLog(bufferBusy ? "a Buffer click" : bufferPaused ? "card picker on screen" : "a Rukia click")
        return false
    }
    notice := false
    if (WALL_NOTICE_ON && A_TickCount >= wallNoticeNext) {
        wallNoticeNext := A_TickCount + WALL_NOTICE_EVERY
        if (notice := WallNoticeSeen()) {
            wallNoticeNext := A_TickCount + WALL_NOTICE_HOLD, wallAlertAt := A_TickCount
            for w in stadiumWalls
                WallForget(w), w.nextTry := 0        ; any of them may have fallen
            WallLog('"A wall has fallen!" on screen' (inPanel ? " (unit panel open)" : "") ': walls looked at now')
        }
    }
    alert := wallAlertAt && A_TickCount - wallAlertAt < WALL_ALERT_TIME
    if (!notice && !wallNewWay && A_TickCount < (inPanel ? wallPanelNext : wallNextCheck))
        return false
    ; the next look is set only once this one is done (a look put off by a
    ; unit panel is made at the next call, once the panel is closed)
    if UnitClickDueWithin(WALL_FIX_MARGIN) {
        WallIdleLog("a Buffer / Rukia click due")
        return false
    }
    if TimeStopped() {                           ; red picture: every wall would read as broken (TimeStop.ahk)
        WallIdleLog("a time stop")
        return false
    }
    if !inPanel
        CloseDefensePanel()                      ; a decoy's or a wall's, left open: the walls behind it read as broken
    closed := false, panel := inPanel || UpgradeTabOpened()
    if (panel && !notice && !wallNewWay && A_TickCount < wallPanelNext)
        return false
    ; a wall has fallen: the panel is closed (it covers the left walls;
    ; the upgrade loop closes and opens it again each cycle anyway). 17/12
    ; 09:59 and 17:09: the text came with Misty's panel open, no look.
    if (panel && (notice || wallNewWay)) {
        ClickPoint(PT_CLOSE_UPGRADE)
        WallLog("   unit panel closed to look at the walls")
        closed := true, panel := false
    }
    if panel                                     ; the left walls are still to be looked at once it is closed
        wallPanelNext := A_TickCount + WALL_PANEL_EVERY
    else
        wallNextCheck := A_TickCount + (alert ? WALL_ALERT_EVERY : WALL_CHECK_EVERY)
    wallLastLook := A_TickCount
    wallBusy := true
    fixedNow := 0
    try {
        if (!panel && wallLater.Length && !VoteBoxSeen())
            PlaceLaterWalls()
        if (!panel && !alert && !notice && wallToBuy.Length && A_TickCount >= wallBuyNext && !VoteBoxSeen())
            BuyMissingWalls()                  ; after the repairs: a fallen wall first
        if !panel {
            CloseProfileIfOpen(R_CLOSE_PROFILE)      ; a player's, opened by a click near them: over the right walls
            if WallMouseAway()
                PictureWait(WALL_MOUSE_WAIT)
        }
        ; one capture for all the walls (several can break at once, user 14/12)
        fresh := false, clicked := false, touched := false
        for w in (notice || alert ? WallsByLife() : stadiumWalls.Clone()) {      ; a wall has fallen: the hurt ones first
            if (w.fails >= WALL_FIX_TRIES || !stadiumWalls.Length || wallCover.Has(w.key))
                continue
            if (panel && WallUnderPanel(w))
                continue
            ; its life line only (the bricks' colour depends on the wall: gold,
            ; grey, blue). Can't tell (a text over it): no change, next look.
            if (w.HasOwnProp("hidden") && w.hidden && !wallVoteGone)
                continue                     ; under the vote box: not seen yet
            ; taken again after a repair: it reads small zones, the other walls
            ; are no longer in the capture (they read as broken)
            if !fresh {
                if clicked                   ; the click on a wall may have opened its panel
                    clicked := false, CloseDefensePanel()
                FindText().ScreenShot(SCREEN_TO_CLIENT_X, SCREEN_TO_CLIENT_Y, 799 + SCREEN_TO_CLIENT_X, 599 + SCREEN_TO_CLIENT_Y)
            }
            fresh := true
            there := WallThere(stadiumWallGrid, w, false)
            WallHurtLook(w)
            if (w.HasOwnProp("noLine") && w.noLine && !w.HasOwnProp("learn"))
                w.learn := { n: 0, seen: Map(), since: A_TickCount }      ; placed, its line not seen: a part of it can be?
            if (there != -1 || w.HasOwnProp("lit") && w.lit.Length)
                WallLearnLook(w)
            blind := false
            if (!panel && (WallBlindDue(w, there) || (there != 1 && WallHiddenDue(w)))) {
                fresh := false                 ; the counter is read: another capture
                if !(blind := StrLen(StrReplace(WallCountMask(), "0")) >= WALL_COUNT_MIN)
                    w.seenAt := A_TickCount      ; no wall left in hand
            }
            ; placed (the counter said so) with no life line seen: another
            ; wall skin; nothing to follow until its line is seen
            if (w.HasOwnProp("noLine") && w.noLine && !blind) {
                if (there != 1)
                    continue
                w.noLine := false
            }
            ; a top wall (placed under the vote box): its line is under the
            ; red banners of the match ("WARNING: Auto Send Hordes...", 17/12
            ; 10:22: read 0, placed again 5 times each, walls wasted). Repaired
            ; only once its line has been seen there at least once.
            if (w.HasOwnProp("hidden") && w.hidden) {
                if (there = 1)
                    w.lineSeen := true
                if (!(w.HasOwnProp("lineSeen") && w.lineSeen) && !blind)
                    continue
            }
            if WallKnown(w) {                  ; the game said it stands, no wall has fallen since
                if !WallGoneEarly(w, there) {
                    w.broken := 0, w.unsureAt := 0
                    continue
                }
                w.known := 0, w.early := true, w.broken := WALL_BROKEN_READS, w.brokeAt := 0, w.nextTry := 0
                WallLog("wall at " w.x "," w.y ": its line was well seen, gone for " WALL_GONE_TIME // 1000 " s")
            }
            unsure := !blind && UnsureWallDue(w, there, alert)
            if (panel && (unsure || (there = 0 && A_TickCount >= w.nextTry && (alert || (w.broken + 1 >= WALL_BROKEN_READS && !WallHurtWait(w)))))) {
                ClickPoint(PT_CLOSE_UPGRADE)   ; a wall to place: the panel covers the wall card
                closed := true, panel := false, fresh := false
                Sleep(80)
            }
            if unsure {
                fresh := false                 ; the counter is read: another capture
                if (StrLen(StrReplace(WallCountMask(), "0")) < WALL_COUNT_MIN)
                    continue                   ; no wall left in hand
            }
            if (there = 1 && !unsure) {
                w.broken := 0
                if (w.green >= WALL_GREEN_MIN)
                    w.stoods := 0
                continue
            }
            if (there = -1 && !blind && !unsure)
                continue
            if (!w.broken)
                w.brokeAt := A_TickCount
            if (!blind && !unsure && (++w.broken < WALL_BROKEN_READS || WallHurtWait(w)) && !notice && !alert) {
                ; read again very soon, not at the next look (user 14/12 16:10:
                ; "a wall takes far too long to be replaced, half the match lost")
                wallNextCheck := Min(wallNextCheck, A_TickCount + WALL_CONFIRM_MS)
                wallPanelNext := Min(wallPanelNext, A_TickCount + WALL_CONFIRM_MS)
                continue
            }
            ; (a wall found standing, or not placed, waits, unless
            ; "A wall has fallen!" is on screen)
            if (A_TickCount < w.nextTry && !notice)
                continue
            if UnitClickDueWithin(WALL_FIX_MARGIN)
                break
            ; the end screen (VICTORY / DEFEAT, Next, Extra Rewards) hides
            ; the walls: no repair, the walls are forgotten (user 17/12: "il
            ; essaie de passer des walls sur l'écran de fin, on perd du temps";
            ; 12:56 and 13:06: 3 useless repairs each over "VICTORY!!!")
            fresh := false
            if StadiumEndScreen() {
                WallLog("end screen (Next / Extra Rewards / XP Progress): walls no longer followed")
                ForgetStadiumWalls()
                break
            }
            if (WallCardBuy() = "dim") {        ; not enough yen for it yet: not clicked, not a failed try
                w.nextTry := A_TickCount + WALL_YEN_WAIT, w.unsureAt := 0
                if !(w.HasOwnProp("noYen") && w.noYen)      ; (no mine there yet: 20 of 237 were really down, 19-24/12)
                    w.noYen := true, WallLog("wall at " w.x "," w.y " to place again (life line " w.line "), not enough yen yet: waits")
                continue
            }
            w.noYen := false
            WallLog(unsure ? "wall at " w.x "," w.y " can't be told (life line " w.line ", green " w.green "), clicked to check"
                : blind ? "wall at " w.x "," w.y " not readable for " (w.HasOwnProp("noLine") && w.noLine ? WALL_HIDDEN_EVERY : WALL_BLIND_EVERY) // 1000 " s (hidden, or a text over it), clicked to check"
                : "wall at " w.x "," w.y " broken (life line " w.line (w.HasOwnProp("mask") && w.mask ? " on " w.mask.Count " columns" : "") "), placed again")
            w.seenAt := A_TickCount, clicked := true, touched := true
            if TryStadiumWall(stadiumWallGrid, w, WALL_REPAIR_SETTLE) {
                w.broken := 0, w.fails := 0
                if (w.stood && w.sure) {
                    WallConfirmed(w)
                    WallLog(w.paid ? "   it was standing but hurt: repaired (" Chr(34) "Wall repaired!" Chr(34) ")"
                        : "   it is standing: not clicked again before the next " Chr(34) "A wall has fallen!" Chr(34))
                } else if w.stood {
                    w.stoods := Min((w.HasOwnProp("stoods") ? w.stoods : 0) + 1, WALL_STOOD_MAX)
                    rest := (unsure ? WALL_UNSURE_REST : WALL_STOOD_WAIT) * w.stoods
                    w.nextTry := A_TickCount + rest, w.unsureAt := 0
                    WallLog("   it was standing: not clicked again for " rest // 1000 " s")
                } else {
                    WallForget(w, true), WallFell(w)
                    w.stoods := 0, w.unsureAt := 0, fixedNow++, wallFixedAt := A_TickCount, w.nextTry := A_TickCount + WALL_FIX_RETRY
                    WallLog("   placed" (closed ? " (unit panel closed for it)" : ""))
                    wallNextCheck := Min(wallNextCheck, A_TickCount + WALL_CONFIRM_MS)     ; the others are looked at again soon
                }
                continue
            }
            if ((blind || unsure) && !wallCover.Has(w.key)) {
                w.unsureAt := 0, w.nextTry := A_TickCount + (unsure ? 5000 : WALL_FIX_RETRY)
                continue                       ; no answer: looked at again in WALL_BLIND_EVERY / WALL_UNSURE_WAIT
            }
            if (wallFixShots < WALL_FIX_SHOTS && (shotPath := SaveDebugCapture("WallNotPlacedAgain", , STADIUM_WALL_CAPTURES)))
                wallFixShots++, WallLog("   capture: " shotPath)
            if wallCover.Has(w.key) {
                w.fails := WALL_FIX_TRIES      ; against a rock: never placed again
            } else if (w.HasOwnProp("why") && w.why = "game" && !w.HasOwnProp("stoodOnce")) {
                ; "a wall there" at the start on a rock side, and no wall goes
                ; there: its "life line" was the rock's green outline (same
                ; green; 17/12 12:09: 5 useless repairs at 350,123). One try only.
                w.fails := WALL_FIX_TRIES
                WallLog("   the line seen at the start was the rock's green outline (no wall goes there): not followed any more")
            } else if (++w.fails >= WALL_FIX_TRIES) {
                w.fails := 0, w.nextTry := A_TickCount + WALL_FIX_REST
                WallLog("wall at " w.x "," w.y " not placed again after " WALL_FIX_TRIES " tries, tried again in " WALL_FIX_REST // 1000 " s")
            } else {
                ; next try soon, the mouse in the other square (the ring does the
                ; same: one side refused from one square takes the wall from the other)
                w.nextTry := A_TickCount + WALL_FIX_RETRY
                wallNextCheck := Min(wallNextCheck, w.nextTry)
                if w.vertical
                    w.hx := w.x + (w.x - w.hx)
                else
                    w.hy := w.y + (w.y - w.hy)
            }
        }
        ; a wall has fallen and none of the followed ones reads broken: it is
        ; one whose life line is never seen (another wall skin)
        ; (several can fall at once: also after one was placed again)
        found := fixedNow
        if (notice && stadiumWalls.Length)
            touched := true, found := FixUnseenWalls(fixedNow)
        if (stadiumFarWalls.Length || wallOpenSides.Length) {      ; few walls in hand: a wall of the map?
            if (notice && !found)
                wallNewWay := A_TickCount
            else if fixedNow
                wallNewWay := 0
            if (wallNewWay && !panel)
                touched := true, FillNewWay()
        }
        ; the walls are all looked at: a mine behind the one that needs it the most
        if (!panel && MineWeakWalls())
            touched := true
        if touched                             ; the wall clicked last is under the mouse: white, it would read as broken
            WallMouseAway()
    } finally {
        wallBusy := false
    }
    return closed
}

; A wall read "can't tell" (or as a wall, but with no green at all) for a
; while: true when it is time to click it to know
UnsureWallDue(w, there, alert := false) {
    weak := w.green < WALL_GREEN_MIN && w.life < WALL_LIFE_RED     ; (yellow or orange: hurt, but standing)
    if (there = 1 && (!weak || w.line >= WALL_RED_WHOLE)) {
        w.unsureAt := 0
        return false
    }
    if (there = 0 || w.line < 0)             ; read broken, or under a text: other rules
        return false
    if (!w.HasOwnProp("unsureAt") || !w.unsureAt)
        w.unsureAt := A_TickCount
    pair := wallFixedAt && A_TickCount - wallFixedAt < WALL_PAIR_TIME
    return A_TickCount - w.unsureAt >= (weak ? (alert ? 0 : WallLow(w) < 1 ? WALL_HURT_CHECK : pair ? WALL_UNSURE_PAIR : WALL_UNSURE_WAIT) : WALL_UNSURE_SLOW)
        && A_TickCount >= w.nextTry
}

; A top wall whose line has been under the texts for WALL_BLIND_EVERY: time to
; click it (the +N of the Survival stays there all match). The tick checks that
; a wall is left in hand (the counter is orange).
WallBlindDue(w, there) {
    if (there != -1 || !w.HasOwnProp("seenAt")) {
        w.seenAt := A_TickCount
        return false
    }
    return w.line = -1 && !w.vertical && A_TickCount - w.seenAt >= WALL_BLIND_EVERY * (WallLow(w) < 1 ? 2 : 1) && A_TickCount >= w.nextTry
}

; The part of a wall's whole line that is lit (not only of what can be seen of it)
WallWholeLine(w) => w.HasOwnProp("raw") && w.raw < w.line ? w.raw : w.line

; A look at a wall's colour (e.life, WallLineLife): how many say in a row that it is hurt, and
; the life it has then, kept (w.low) until it is whole or placed again
WallHurtLook(w) {
    if !w.HasOwnProp("hurtLooks")
        w.hurtLooks := 0, w.hurtAt := 0, w.hurtLife := 1
    if (w.hurtLooks && A_TickCount - w.hurtAt > WALL_HURT_KEEP)
        w.hurtLooks := 0
    if (w.life < 0 || !wallVoteGone)         ; can't be told this time
        return
    if (w.life > WALL_HURT_PART) {
        w.hurtLooks := 0, w.low := 1
        return
    }
    ; red: the enemies' bars are too (lying ones). A wall gets there by yellow and orange, or its line is red from end to end
    if (w.life < WALL_LIFE_RED && !w.hurtLooks && w.hurtPart < (w.vertical ? 0.7 : 0.9))
        return
    if (w.hurtLooks && A_TickCount - w.hurtAt < WALL_HURT_APART)
        return
    w.hurtLooks++, w.hurtAt := A_TickCount, w.hurtLife := w.life
    if (w.hurtLooks >= WALL_HURT_LOOKS) {
        if (WallLow(w) = 1)
            WallLog("wall at " w.x "," w.y " hurt (about " Round(w.life * 100) " % of its life left): not repaired, looked at first when a wall falls")
        w.low := w.life
    }
}

; The life that wall had the last time it was told, 1 = whole, or never seen hurt
WallLow(w) => w.HasOwnProp("low") ? w.low : 1

; A hurt wall read broken for less than WALL_HURT_CHECK
WallHurtWait(w) => WallLow(w) < 1 && A_TickCount - (w.broken && w.HasOwnProp("brokeAt") ? w.brokeAt : A_TickCount) < WALL_HURT_CHECK

; Hurt, and its colour can be told now: it stands
WallSeenHurt(w) => WallLow(w) < 1 && w.life >= WALL_LIFE_RED && w.hurtPart >= WALL_LINE_ON

; The walls followed, the most hurt first (the others in their order)
WallsByLife() {
    list := []
    for w in stadiumWalls {
        at := list.Length + 1
        while (at > 1 && WallLow(list[at - 1]) > WallLow(w))
            at--
        list.InsertAt(at, w)
    }
    return list
}

; "A wall has fallen!" and no wall seen broken: the walls placed with no
; life line seen (gold, diamond, plain... skins: user 17/12, "fais-le sans
; regarder la couleur") are clicked again in turn. A wall still standing
; refuses the click ("There is already a wall there!") and the wall counter
; stays; the fallen one is placed again and the counter goes down.
FixUnseenWalls(found := 0) {
    if (WallCardBuy() = "dim")                ; not enough yen: nothing can be placed again
        return found > 0
    tried := 0
    FixWeakWalls(true, &found, &tried)
    for w in stadiumWalls.Clone() {
        if !(w.HasOwnProp("noLine") && w.noLine) || wallCover.Has(w.key) || w.fails >= WALL_FIX_TRIES || WallKnown(w) || A_TickCount < w.nextTry
            continue
        if (UnitClickDueWithin(WALL_FIX_MARGIN) || !stadiumWalls.Length)
            break
        tried++
        WallLog("wall at " w.x "," w.y " (life line never seen) clicked again: was it the fallen one?")
        count := WallCountMask()
        if TryStadiumWall(stadiumWallGrid, w, WALL_REPAIR_SETTLE) {
            if (WallCountChange(count) = 1) {
                WallForget(w, true), WallFell(w)
                w.broken := 0, w.nextTry := A_TickCount + WALL_FIX_RETRY, found++
                WallLog("   yes: placed again (the wall counter went down)")
                continue
            }
            if w.sure
                WallConfirmed(w)
            if (w.line >= WALL_LINE_ON)
                w.noLine := false            ; its life line is seen now: followed like the others
        }
    }
    FixWeakWalls(false, &found, &tried)
    if found
        return true
    WallLog(tried ? "   the fallen wall was not found" : "   no wall seen broken, and no wall without a life line to try")
    return false
}

; Then the walls whose life line reads weakest (a text over it: 17/12
; 22:49, the "+N" of the Survival on the top left wall's line), WALL_WEAK_TRIES at most. hurt:
; only those that were hurt before the fall, the most hurt first
FixWeakWalls(hurt, &found, &tried) {
    weak := []
    for w in stadiumWalls {
        if (w.HasOwnProp("noLine") && w.noLine) || wallCover.Has(w.key) || w.fails >= WALL_FIX_TRIES || WallKnown(w) || A_TickCount < w.nextTry
            continue
        if (w.HasOwnProp("hidden") && w.hidden && !(w.HasOwnProp("lineSeen") && w.lineSeen) && !(w.HasOwnProp("line") && w.line = -1))
            continue
        ; one found: only those not read as standing. None: the whole line counts,
        ; not only the part that can be seen (it could be something else's green)
        if (hurt != (WallLow(w) < 1) || WallSeenHurt(w))
            continue
        if (w.HasOwnProp("line") && (found ? w.line < WALL_LINE_ON : hurt || WallWholeLine(w) < WALL_WEAK_LINE))
            weak.Push(w)
    }
    loop weak.Length - 1 {                     ; weakest first
        i := A_Index
        loop weak.Length - i {
            j := A_Index
            if (hurt ? WallLow(weak[j]) > WallLow(weak[j + 1]) : WallWholeLine(weak[j]) > WallWholeLine(weak[j + 1]))
                tmp := weak[j], weak[j] := weak[j + 1], weak[j + 1] := tmp
        }
    }
    for w in weak {
        if (A_Index > WALL_WEAK_TRIES || UnitClickDueWithin(WALL_FIX_MARGIN) || !stadiumWalls.Length)
            break
        if (found && w.line >= WALL_LINE_ON)
            continue
        tried++, fooled := w.HasOwnProp("mask") && w.mask && w.line >= WALL_LINE_ON
        WallLog("wall at " w.x "," w.y " (life line read " w.line (WallWholeLine(w) < w.line ? ", " w.raw " of the whole line" : "") (hurt ? ", hurt before" : "") ") clicked again: was it the fallen one?")
        if TryStadiumWall(stadiumWallGrid, w, WALL_REPAIR_SETTLE) {
            if w.stood {
                if w.sure
                    WallConfirmed(w)
                continue
            }
            if fooled                        ; read as standing on its columns: they were something else's green
                w.mask := 0, w.badMask := true
            WallForget(w, true), WallFell(w)
            w.broken := 0, w.fails := 0, w.nextTry := A_TickCount + WALL_FIX_RETRY, found++
            WallLog("   yes: placed again")
        }
    }
}

; End screen of a match on screen: Next (both fonts), "Extra Rewards!"
; buttons or "XP Progress" (found on the 6 repair captures taken over
; "VICTORY!!!" on 17/12, on none of the 21 taken during matches)
StadiumEndScreen() {
    return Seen(NextText, R_NEXT_BUTTON) || Seen(NextText2, R_NEXT_BUTTON)
        || ExtraRewardsSeen() || Seen(XPProgressText, R_XP_PROGRESS)
}

; Walls not looked at for longer than WALL_IDLE_LOG: one line in the log
; (once per wait) with the reason, to see why a broken wall waits (user
; 17/12: "beaucoup trop lente pour remplacer les murs")
WallIdleLog(why) {
    global wallIdleLogged
    if (!wallLastLook || A_TickCount - wallLastLook < WALL_IDLE_LOG || wallIdleLogged = wallLastLook)
        return
    wallIdleLogged := wallLastLook
    WallLog("walls not looked at for " Round((A_TickCount - wallLastLook) / 1000, 1) " s (" why ")")
}

; The sides left for later (under the vote box at the start), now that it
; is gone: WALL_LATER_TRIES tries each, then followed like the others
PlaceLaterWalls() {
    global wallLater
    keep := [], buy := WallCardBuy() != ""
    for e in wallLater {
        if buy {                               ; no wall left in hand: bought once the units are placed
            if (WALL_BUY_ON && !SideOfAny(wallToBuy, e.key))
                WallLog("side " e.key " still open, no wall left in hand: bought at " WALL_BUY_PRICE " yen during the match")
                    , e.why := "buy", e.buyTries := 0, wallToBuy.Push(e)
            continue
        }
        e.laterTries := (e.HasOwnProp("laterTries") ? e.laterTries : 0) + 1
        WallLog("side " e.key " at " e.x "," e.y " (under the vote box at the start, visible now): wall, try " e.laterTries)
        if TryStadiumWall(stadiumWallGrid, e, WALL_RING_SETTLE) {
            e.broken := 0, e.fails := 0, e.nextTry := 0
            stadiumWalls.Push(e)
            WallLog("   wall placed (life line " e.line ")")
        } else if wallCover.Has(e.key)
            continue                           ; against a rock: dropped
        else if (e.laterTries < WALL_LATER_TRIES)
            keep.Push(e)
        else
            WallLog("   not placed after " WALL_LATER_TRIES " tries, given up")
    }
    wallLater := keep
}

; The "Vote start" box (start of the match): its Yes (green 4FF500) and No
; (red F50000) buttons on their top row (y 97, captures 14/12 15:21)
VoteBoxSeen() {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    ft.ScreenShot(315 + sx, 97 + sy, 475 + sx, 97 + sy)
    green := 0, red := 0
    loop 15 {
        c := ft.GetColor(315 + (A_Index - 1) * 5 + sx, 97 + sy, 0)
        green += (((c >> 8) & 0xFF) >= 200 && ((c >> 16) & 0xFF) <= 110 && (c & 0xFF) <= 40)
        c := ft.GetColor(405 + (A_Index - 1) * 5 + sx, 97 + sy, 0)
        red += (((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) <= 40 && (c & 0xFF) <= 40)
    }
    return green >= 10 && red >= 10
}

; "A wall has fallen!" on screen (the game's text when a wall breaks). 1 / 0
; Looked for 3 times a second (26/12/2026): first the points of its yellow are counted, 10
; times quicker. Fewer in the zone than the text must have, all those that may be missing
; taken off (712 of its 837) = it is not there: so 9 times out of 10.
WallNoticeSeen() {
    static need := ColorNeeded(WallFallenText, WALL_NOTICE_TOL)
    z := WALL_NOTICE_ZONE, x1 := z[1] + SCREEN_TO_CLIENT_X, y1 := z[2] + SCREEN_TO_CLIENT_Y, x2 := z[3] + SCREEN_TO_CLIENT_X, y2 := z[4] + SCREEN_TO_CLIENT_Y
    if need.points {
        FindText().ScreenShot(x1, y1, x2, y2)
        if (CountColor(need.color, x1, y1, x2, y2, need.points) < need.points)
            return 0
    }
    return FindText(&fx, &fy, x1, y1, x2, y2, WALL_NOTICE_TOL, WALL_NOTICE_TOL, WallFallenText, need.points ? 0 : 1, 0) ? 1 : 0
}

; A Buffer cast or a Rukia ON click is due within ms
UnitClickDueWithin(ms) {
    for chain in bufferChains {
        if ((i := NextBufferCast(chain)) && chain.next[i] - A_TickCount < ms)
            return true
    }
    return rukiaQueue.Length && RukiaDue(1) - A_TickCount < ms
}

; ---------- Screen reading ----------
; shot: take a capture (false: offline tests, the picture is already loaded)

; Arrow strip: thin bright pink edges and pink-white chevrons, see-through
; inside (captures 12:15: FFA9BB, D484A2, FF6D72, FFE3E6, FFF1F2). The see-through
; magenta inside is not used: the red squares out of the middle have the same.
; Not white (UI text), not yellow (core light, texts), not the red lines.
; Arrow pink: white-pink to pink chevrons, blue close to green (b - g -30..+30
; on the captures). Not the magenta lines (FF40FF) of the squares that come
; after the walls, nor their blend with the white square outlines (FF9FFF:
; blue far above green). 17/12 09:42: those were read as arrows and 2 of the
; 3 decoys went on them.
IsArrowPink(c) {
    r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
    return r >= 200 && g >= 100 && g <= 248 && b >= 100 && r - g >= 6 && b >= g - 25 && b - g <= 45
}

; Pure magenta (the squares' lines) 3 px or less around x, y: a pink pixel
; there is the line's edge, not an arrow
NearMagenta(ft, x, y) {
    for d in [[-3, 0], [3, 0], [0, -3], [0, 3], [-2, -2], [2, 2], [-2, 2], [2, -2]] {
        c := ft.GetColor(x + d[1], y + d[2], 0)
        if (((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) <= 95 && (c & 0xFF) >= 200)
            return true
    }
    return false
}

IsRedLine(c) {
    return ((c >> 16) & 0xFF) >= 190 && ((c >> 8) & 0xFF) <= 80 && (c & 0xFF) <= 80
}

; Yellow-brown bricks of a wall (the floor is blue, the red glow has no green)
IsWallBrick(c) {
    r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
    return b <= 40 && r >= 50 && g >= 30 && r > g && r - b >= 45 && g - b >= 20
        && r <= 185 && g <= 140              ; not the bright yellow texts (money, vote: R 255; bricks R <= 170, 14/12 13:15)
}

; Buttons of the match never clicked by a wall, a defense or a unit (user
; 22/12/2026). Always kept clear, also while they are not on screen: 22/12 01:49
; a mine was clicked at 531,87 as the vote ended, "Auto Hordes" came up under
; the mouse and went to ASK for the whole night.
;  - "Auto Hordes: NO / ASK / YES" (y 62-87; it slides in, seen from 40 to 102);
;  - "Send Next Horde?" Yes / No / X (with ASK).
global STADIUM_BUTTONS := [[455, 0, 655, 105], [585, 190, 785, 283]]
OnMatchButton(x, y) => InZones(STADIUM_BUTTONS, x, y)
; Where a defense may be clicked
NoDefenseThere(x, y) => InWallUi(x, y) || OnMatchButton(x, y)

; Every wall / defense click: the last check before it. false: not clicked
PlaceClick(x, y) {
    global defenseKeyAt := A_TickCount        ; the game answers to the key and to the click (CheckInfinitePlacement)
    if OnMatchButton(x, y) {
        WallLog("   " x "," y " is under a game button: not clicked")
        return false
    }
    BetterClick(x, y, , , 0)
    return true
}

; ------------------------------------------------------------------------------
; "Auto Hordes" put back on YES when it is on ASK or NO (user 22/12/2026: ASK
; slows every match, and the game keeps it from match to match). Read on one
; line of the 3 buttons, above their text: not chosen = grey-blue 61,69,88;
; ASK chosen = yellow, YES chosen = red (captures 22/12; NO chosen never seen).
; ------------------------------------------------------------------------------
global HORDES_YES_ON      := true
global HORDES_LOOK_EVERY  := 5000      ; ms
global HORDES_TRIES       := 3         ; clicks in a row without YES, then a rest
global HORDES_REST        := 120000    ; ms
global PT_HORDES_YES      := [617, 75] ; client
global HORDES_LINE_Y      := 63
global HORDES_BUTTONS     := Map("NO", [474, 516], "ASK", [536, 578], "YES", [596, 638])   ; x of the line
global hordesNext         := 0
global hordesTries        := 0

; "YES" / "ASK" / "NO": the one chosen. "": buttons not there, or not sure.
HordesState(shot := true) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, y := HORDES_LINE_Y
    if shot
        ft.ScreenShot(474 + sx, y + sy, 638 + sx, y + sy)
    chosen := "", off := 0
    for name, xs in HORDES_BUTTONS {
        grey := 0, lit := 0
        loop 8 {
            c := ft.GetColor(xs[1] + (A_Index - 1) * 6 + sx, y + sy, 0)
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            grey += Abs(r - 61) <= 10 && Abs(g - 69) <= 10 && Abs(b - 88) <= 10
            lit += Max(r, g, b) >= 170 && Max(r, g, b) - Min(r, g, b) >= 120
        }
        if (grey >= 7)
            off++
        else if (lit >= 7)
            chosen := name
    }
    return off = 2 ? chosen : ""
}

StadiumHordesTick() {
    global hordesNext, hordesTries
    if (!HORDES_YES_ON || A_TickCount < hordesNext || !InStadiumMatch() || wallBusy || bufferBusy || bufferPaused || rukiaBusy)
        return
    hordesNext := A_TickCount + HORDES_LOOK_EVERY
    state := HordesState()
    if (state = "YES")
        hordesTries := 0
    if (state = "" || state = "YES")
        return
    if (UnitClickDueWithin(WALL_FIX_MARGIN) || UpgradeTabOpened()) {
        hordesNext := A_TickCount + 500       ; very soon, once the panel is closed
        return
    }
    hordesTries++
    BetterClick(PT_HORDES_YES[1], PT_HORDES_YES[2])
    ok := WaitUntil(() => HordesState() = "YES", 1500, 150)
    WallLog("Auto Hordes was on " state ": YES clicked" (ok ? "" : ", not seen on YES (" hordesTries "/" HORDES_TRIES ")"))
    if ok {
        hordesTries := 0
    } else if (hordesTries >= HORDES_TRIES) {
        SaveDebugCapture("StadiumHordes", , STADIUM_WALL_CAPTURES)
        hordesTries := 0, hordesNext := A_TickCount + HORDES_REST
    }
}

; The vote box gone (voted at once, user 17/12): its zone is only the top bar
; of the match (floor title, HP bar, "Auto Hordes NO / ASK / YES")
global WALL_UI_TOP_BAR := [150, 20, 650, 92]
global wallVoteGone    := false
InWallUi(x, y) {
    for z in WALL_UI_ZONES {
        if (wallVoteGone && A_Index = 3)
            z := WALL_UI_TOP_BAR
        if (x >= z[1] && x <= z[3] && y >= z[2] && y <= z[4])
            return true
    }
    return false
}

; Core and square size from the red lines of the 4 middle squares
FindWallGrid(shot := true) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    x1 := 250, y1 := 170, x2 := 550, y2 := 450
    cols := Map(), rows := Map()
    Critical("On")
    if shot
        ft.ScreenShot(x1 + sx, y1 + sy, x2 + sx, y2 + sy)
    disk := []                       ; pale yellow pixels of the core's disk
    y := y1
    while (y <= y2) {
        x := x1
        while (x <= x2) {
            c := ft.GetColor(x + sx, y + sy, 0)
            if IsRedLine(c) {
                cols[x] := (cols.Has(x) ? cols[x] : 0) + 1
                rows[y] := (rows.Has(y) ? rows[y] : 0) + 1
            } else if (!(x & 1) && !(y & 1) && IsCoreDisk(c))
                disk.Push([x, y])
            x++
        }
        y++
    }
    Critical("Off")
    mx := PeakIn(cols, 360, 440), my := PeakIn(rows, 260, 350)
    if (mx && my && (cw := SideStep(cols, mx)) && (ch := SideStep(rows, my)))
        return { cx: mx, cy: my, cw: cw, ch: ch, found: "red lines" }
    ; 14/12/2026 (floor 156, capture 12:45): no red squares on every floor, and
    ; the player is not always in the middle: the core is found by its disk
    ; (the grid's lines cross at its center), the squares keep their size
    g := { cx: WALL_CORE_DEFAULT[1], cy: WALL_CORE_DEFAULT[2], cw: WALL_CELL_DEFAULT[1], ch: WALL_CELL_DEFAULT[2], found: "" }
    if (disk.Length < WALL_DISK_MIN)
        return g
    cx := 0, cy := 0
    for pt in disk
        cx += pt[1], cy += pt[2]
    cx /= disk.Length, cy /= disk.Length
    for r in [60, 45, 40] {          ; again, closer each time (glow and arrows around)
        n := 0, ax := 0, ay := 0
        for pt in disk {
            if ((pt[1] - cx) ** 2 + (pt[2] - cy) ** 2 <= r * r)
                ax += pt[1], ay += pt[2], n++
        }
        if n
            cx := ax / n, cy := ay / n
    }
    g.cx := Round(cx), g.cy := Round(cy) + WALL_DISK_DY, g.found := "core"
    return g
}

; Inside of the core's disk: pale yellow (the vote texts are out of the zone)
IsCoreDisk(c) {
    r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
    return r >= 245 && g >= 238 && b >= 160 && b <= 230
}

; Position with the most red pixels between a and b (at least 30), else 0
PeakIn(counts, a, b) {
    best := 0, bestN := 29
    loop b - a + 1 {
        at := a + A_Index - 1
        if (counts.Has(at) && counts[at] > bestN)
            best := at, bestN := counts[at]
    }
    return best
}

; Square size: the line on each side of the middle one (75-105 px away)
SideStep(counts, mid) {
    lo := PeakIn(counts, mid - 105, mid - 75), hi := PeakIn(counts, mid + 75, mid + 105)
    if (lo && hi)
        return Round((hi - lo) / 2)
    return lo ? mid - lo : hi ? hi - mid : 0
}

; The pixels of the enemies' arrows, out of the red squares: Map of
; (x // WALL_STEP) * 10000 + y // WALL_STEP. tinted: also under a statue's purple zone
ArrowPixels(g, shot := true, tinted := false) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y, a := WALL_PLAY_AREA, s := WALL_STEP
    rx1 := g.cx - g.cw - WALL_RED_MARGIN, rx2 := g.cx + g.cw + WALL_RED_MARGIN
    ry1 := g.cy - g.ch - WALL_RED_MARGIN, ry2 := g.cy + g.ch + WALL_RED_MARGIN
    pink := Map()
    Critical("On")
    if shot
        ft.ScreenShot(a[1] + sx, a[2] + sy, a[3] + sx, a[4] + sy)
    y := a[2]
    while (y <= a[4]) {
        x := a[1]
        while (x <= a[3]) {
            if !(x >= rx1 && x <= rx2 && y >= ry1 && y <= ry2) && !InWallUi(x, y)
                && ((IsArrowPink(c := ft.GetColor(x + sx, y + sy, 0)) && !NearMagenta(ft, x + sx, y + sy)) || (tinted && IsArrowTinted(c)))
                pink[(x // s) * 10000 + y // s] := true
            x += s
        }
        y += s
    }
    Critical("Off")
    return pink
}

; ------------------------------------------------------------------------------
; "Units placed at: Deep in the path" (user 22/12/2026: the others make long
; winding paths with their walls: "follow the path and put the units as far as
; possible"). The arrows are followed from the way in, bend after bend, to the
; farthest point where units can go (UnitSpotOk). Read during the vote: the
; arrows are gone once the match starts.
; ------------------------------------------------------------------------------
global DEEP_CELL      := 12       ; px: the arrow pixels are put together in cells this big
global DEEP_CELL_MIN  := 3        ; pixels in a cell at least
global DEEP_START     := 45       ; px from the way in: the path starts there
global DEEP_LINK      := 48       ; px between two cells of the path at most (chevrons apart, a unit over it)
global DEEP_ROOM      := 24       ; px around the spot where units can go too
global DEEP_THICK     := 4        ; px both ways: a thinner cell is a line (a rock's white frame), not an arrow
global DEEP_GAPS      := 0.35     ; part of the way made of jumps (over DEEP_JUMP px) at most: more = characters, not arrows
global DEEP_JUMP      := 24
global DEEP_WIDE      := [0.7, 2.3]    ; cells per DEEP_CELL px of path: arrows 0.91-2.10, a cannon's glow 2.52-4.35 (124 captures, 22/12/2026; 0.9 refused a good path at 16:18)
global DEEP_LOOKS     := 2        ; screens read when no spot is found (the arrows move)
global DEEP_BACK      := 10       ; px closer to the base than the way in at most
global DEEP_MIN       := 60       ; px along the path: shorter = the path entry
global stadiumDeepSpot := 0       ; { x, y, len } of this match

; An arrow under a statue's purple zone (255,77-177,190-255 on 22/12/2026; the
; zone itself: red under 240, its frame: green under 45)
IsArrowTinted(c) {
    r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
    return r >= 248 && g >= 85 && g <= 215 && b >= 165 && b - g >= 20 && b - g <= 115
}

DeepUnits() => AppConfig.HasOwnProp("StadiumUnitsAt") && AppConfig.StadiumUnitsAt = "Deep in the path"

DeepSpotFree(g, x, y) {
    for d in [[0, 0], [DEEP_ROOM, 0], [-DEEP_ROOM, 0], [0, DEEP_ROOM], [0, -DEEP_ROOM]]
        if !UnitSpotOk(x + d[1], y + d[2])
            return false
    return !OnStadiumRock(g, x, y)
}

; The cells of the path that starts at the way in: { x, y, len, gap } (len: px along
; the path, gap: px of it jumped over), nearest first. Shortest ways, a gap counts double.
PathCells(pink, wayIn) {
    cells := Map(), s := WALL_STEP
    for key in pink {
        x := (key // 10000) * s, y := Mod(key, 10000) * s, k := (x // DEEP_CELL) * 1000 + y // DEEP_CELL
        if !cells.Has(k)
            cells[k] := [0, 0, 0, x, x, y, y]
        c := cells[k], c[1] += x, c[2] += y, c[3]++
        c[4] := Min(c[4], x), c[5] := Max(c[5], x), c[6] := Min(c[6], y), c[7] := Max(c[7], y)
    }
    left := [], done := []
    for k, c in cells {
        if (c[3] < DEEP_CELL_MIN || c[5] - c[4] < DEEP_THICK || c[7] - c[6] < DEEP_THICK)
            continue
        n := { x: Round(c[1] / c[3]), y: Round(c[2] / c[3]), cost: 10 ** 9, len: 0, gap: 0 }
        d := Sqrt((n.x - wayIn[1]) ** 2 + (n.y - wayIn[2]) ** 2)
        if (d <= DEEP_START)
            n.cost := d, n.len := d
        left.Push(n)
    }
    while left.Length {
        best := 1
        for i, n in left
            if (n.cost < left[best].cost)
                best := i
        n := left.RemoveAt(best)
        if (n.cost >= 10 ** 9)
            break
        done.Push(n)
        for m in left {
            if (Abs(m.x - n.x) > DEEP_LINK || Abs(m.y - n.y) > DEEP_LINK)
                continue
            d := Sqrt((m.x - n.x) ** 2 + (m.y - n.y) ** 2)
            if (d <= DEEP_LINK && (c := n.cost + (d > DEEP_JUMP ? 2 * d : d)) < m.cost)
                m.cost := c, m.len := n.len + d, m.gap := n.gap + (d > DEEP_JUMP ? d : 0)
        }
    }
    return done
}

; The farthest spot along the path. 0: none past DEEP_MIN.
DeepPathSpot(g, wayIn, pink) {
    best := 0, near := Sqrt((wayIn[1] - g.cx) ** 2 + (wayIn[2] - g.cy) ** 2) - DEEP_BACK
    for n in PathCells(pink, wayIn)
        if (n.len >= DEEP_MIN && n.gap <= DEEP_GAPS * n.len && (!best || n.len > best.len)
            && Sqrt((n.x - g.cx) ** 2 + (n.y - g.cy) ** 2) >= near && DeepSpotFree(g, n.x, n.y))
            best := { x: n.x, y: n.y, len: Round(n.len) }
    if !best
        return 0
    count := 0
    for n in PathCells(pink, wayIn)
        count += n.len <= best.len
    wide := count * DEEP_CELL / best.len
    return wide >= DEEP_WIDE[1] && wide <= DEEP_WIDE[2] ? best : 0
}

; Looked at twice (before our defenses hide the arrows, then at the end: the
; others go on with their walls). The first spot is kept while it is still on
; the path.
DeepSpotLook(g) {
    global stadiumDeepSpot
    if (!DeepUnits() || !IsObject(stadiumWayIn))
        return
    old := stadiumDeepSpot
    if !IsObject(old)
        SaveDebugCapture("StadiumDeep", , STADIUM_WALL_CAPTURES)       ; what the arrows looked like (Debug folder)
    loop DEEP_LOOKS {
        pink := ArrowPixels(g, , true)
        if (IsObject(new := DeepPathSpot(g, stadiumWayIn, pink)) || IsObject(old))
            break
        Sleep(120)
    }
    ; Not on another path still open (22/12/2026 14:43, a wall refused on the right):
    ; deep in one, the units would leave the other; the entry is between the two.
    if (IsObject(old) && IsObject(new)) {
        near := 0
        for key in pink
            near += Abs((key // 10000) * WALL_STEP - old.x) <= 30 && Abs(Mod(key, 10000) * WALL_STEP - old.y) <= 30
        if (near >= DEEP_CELL_MIN)
            return
    }
    if IsObject(new)
        stadiumDeepSpot := new
    WallLog("deep in the path: " (IsObject(stadiumDeepSpot) ? "units at " stadiumDeepSpot.x "," stadiumDeepSpot.y ", " stadiumDeepSpot.len " px along it" : "no spot found farther than the path entry"))
}

; Arrow paths coming in (touching the red squares), biggest first:
; { n, pts: [[x, y]...], ex, ey (where it comes in) }
ArrowPaths(g, shot := true) {
    s := WALL_STEP
    rx1 := g.cx - g.cw - WALL_RED_MARGIN, rx2 := g.cx + g.cw + WALL_RED_MARGIN
    ry1 := g.cy - g.ch - WALL_RED_MARGIN, ry2 := g.cy + g.ch + WALL_RED_MARGIN
    pink := ArrowPixels(g, shot)
    ; groups: pink pixels up to WALL_LINK steps apart (gaps between the chevrons)
    paths := [], linked := Map()
    for key in pink {
        if linked.Has(key)
            continue
        linked[key] := true
        stack := [key], pts := [], nearX := 0, nearY := 0, nearN := 0
        while stack.Length {
            k := stack.Pop()
            px := (k // 10000) * s, py := Mod(k, 10000) * s
            pts.Push([px, py])
            dx := Max(rx1 - px, 0, px - rx2), dy := Max(ry1 - py, 0, py - ry2)
            if (Max(dx, dy) <= WALL_ENTRY_NEAR)
                nearX += px, nearY += py, nearN++
            loop 2 * WALL_LINK + 1 {
                ox := A_Index - WALL_LINK - 1
                loop 2 * WALL_LINK + 1 {
                    k2 := k + ox * 10000 + (A_Index - WALL_LINK - 1)
                    if (pink.Has(k2) && !linked.Has(k2))
                        linked[k2] := true, stack.Push(k2)
                }
            }
        }
        if (pts.Length >= WALL_PATH_MIN && nearN)
            paths.Push({ n: pts.Length, pts: pts, ex: Round(nearX / nearN), ey: Round(nearY / nearN) })
    }
    ; the two edges of one arrow can be read apart: same way in = one path
    i := 1
    while (i <= paths.Length) {
        j := i + 1
        while (j <= paths.Length) {
            pa := paths[i], pb := paths[j]
            if (Abs(pa.ex - pb.ex) <= WALL_SAME_ENTRY && Abs(pa.ey - pb.ey) <= WALL_SAME_ENTRY) {
                pa.ex := Round((pa.ex * pa.n + pb.ex * pb.n) / (pa.n + pb.n))
                pa.ey := Round((pa.ey * pa.n + pb.ey * pb.n) / (pa.n + pb.n))
                pa.pts.Push(pb.pts*), pa.n += pb.n
                paths.RemoveAt(j)
            } else
                j++
        }
        i++
    }
    ; biggest first
    loop paths.Length {
        i := A_Index
        while (i > 1 && paths[i].n > paths[i - 1].n) {
            t := paths[i], paths[i] := paths[i - 1], paths[i - 1] := t
            i--
        }
    }
    return paths
}

IsRedCell(i, j) => (i = -1 || i = 0) && (j = -1 || j = 0)

AddCrossing(acc, key, v) {
    if !acc.Has(key)
        acc[key] := [v, v, 0]
    a := acc[key]
    a[1] := Min(a[1], v), a[2] := Max(a[2], v), a[3]++
}

; Sides of squares a path crosses, farthest from the core first. A side is
; crossed when the path has pixels on its line (WALL_LINE_NEAR px); a path
; running along the line (pixels on more than WALL_ALONG_MAX of the side) does
; not cross it. Not the sides of the red squares.
PathEdges(g, p) {
    acc := Map()                     ; "V|k|j" / "H|k|i" -> [min, max, n] along the side
    for pt in p.pts {
        k := Round((pt[1] - g.cx) / g.cw)
        if (Abs(pt[1] - (g.cx + k * g.cw)) <= WALL_LINE_NEAR)
            AddCrossing(acc, "V|" k "|" Floor((pt[2] - g.cy) / g.ch), pt[2])
        k := Round((pt[2] - g.cy) / g.ch)
        if (Abs(pt[2] - (g.cy + k * g.ch)) <= WALL_LINE_NEAR)
            AddCrossing(acc, "H|" k "|" Floor((pt[1] - g.cx) / g.cw), pt[1])
    }
    edges := []
    for key, a in acc {
        f := StrSplit(key, "|"), k := Integer(f[2]), m := Integer(f[3])
        if (a[3] < WALL_CROSS_MIN || a[2] - a[1] > WALL_ALONG_MAX * (f[1] = "V" ? g.ch : g.cw))
            continue
        if (f[1] = "V")
            i := k - 1, j := m, i2 := k, j2 := m
        else
            i := m, j := k - 1, i2 := m, j2 := k
        if (IsRedCell(i, j) || IsRedCell(i2, j2) || !CrossesSide(g, p, f[1] = "V", k, m))
            continue
        if (e := WallEdge(g, i, j, i2, j2))
            e.why := "crossed", edges.Push(e)
    }
    loop edges.Length {
        i := A_Index
        while (i > 1 && edges[i].dist > edges[i - 1].dist) {
            t := edges[i], edges[i] := edges[i - 1], edges[i - 1] := t
            i--
        }
    }
    if edges.Length
        return edges
    ; No side seen crossed (the path goes on under the UI or around the end of
    ; a wall): the square of its farthest pixel; the way the arrow goes there
    ; (from its pixels just behind) gives the sides it crosses: across it,
    ; never along it (user, 14/12: a wall along the arrow cuts nothing). The
    ; outer side first (the edge of the arena), then the inner one.
    far := p.pts[1], farD := -1
    for pt in p.pts {
        if ((d := (pt[1] - g.cx) ** 2 + (pt[2] - g.cy) ** 2) > farD)
            far := pt, farD := d
    }
    bx := 0, by := 0, n := 0
    for pt in p.pts {
        if ((pt[1] - far[1]) ** 2 + (pt[2] - far[2]) ** 2 <= 50 ** 2)
            bx += pt[1], by += pt[2], n++
    }
    dx := far[1] - bx / n, dy := far[2] - by / n          ; outward way of the arrow
    if (Abs(dx) < 3 && Abs(dy) < 3)
        dx := far[1] - g.cx, dy := far[2] - g.cy
    i := Floor((far[1] - g.cx) / g.cw), j := Floor((far[2] - g.cy) / g.ch)
    sides := []
    if (Abs(dx) >= Abs(dy))          ; goes left / right: vertical sides
        sides.Push(dx > 0 ? [i, j, i + 1, j] : [i - 1, j, i, j], dx > 0 ? [i - 1, j, i, j] : [i, j, i + 1, j])
    else                             ; goes up / down: horizontal sides
        sides.Push(dy > 0 ? [i, j, i, j + 1] : [i, j - 1, i, j], dy > 0 ? [i, j - 1, i, j] : [i, j, i, j + 1])
    for s in sides {
        if !(IsRedCell(s[1], s[2]) || IsRedCell(s[3], s[4])) && (e := WallEdge(g, s*))
            e.why := "end of the arrow seen", edges.Push(e)
    }
    return edges
}

; The path has pixels on both sides of the side (8-35 px away, in its row /
; column): it goes through it, it does not only touch it or run along it
CrossesSide(g, p, vertical, k, m) {
    a := 0, b := 0
    if vertical {
        x := g.cx + k * g.cw, y1 := g.cy + m * g.ch, y2 := y1 + g.ch
        for pt in p.pts {
            if (pt[2] < y1 || pt[2] > y2)
                continue
            d := pt[1] - x
            if (d <= -8 && d >= -35)
                a++
            else if (d >= 8 && d <= 35)
                b++
        }
    } else {
        y := g.cy + k * g.ch, x1 := g.cx + m * g.cw, x2 := x1 + g.cw
        for pt in p.pts {
            if (pt[1] < x1 || pt[1] > x2)
                continue
            d := pt[2] - y
            if (d <= -8 && d >= -35)
                a++
            else if (d >= 8 && d <= 35)
                b++
        }
    }
    return a >= 2 && b >= 2
}

; Side between squares (i, j) and (i2, j2) (right or bottom neighbour); the
; mouse goes in the one closer to the core. 0 when the spot is under the UI.
WallEdge(g, i, j, i2, j2) {
    vertical := (i2 = i + 1)
    if vertical
        ex := g.cx + i2 * g.cw, ey := Round(g.cy + (j + 0.5) * g.ch)
    else
        ex := Round(g.cx + (i + 0.5) * g.cw), ey := g.cy + j2 * g.ch
    ; centers of the two squares: the closer one to the core gets the mouse
    d1 := (i + 0.5) ** 2 + (j + 0.5) ** 2, d2 := (i2 + 0.5) ** 2 + (j2 + 0.5) ** 2
    sign := (d1 <= d2) ? -1 : 1               ; -1: first square (left / top)
    hx := vertical ? ex + sign * WALL_HOVER_IN : ex
    hy := vertical ? ey : ey + sign * WALL_HOVER_IN
    a := WALL_PLAY_AREA, hidden := false
    if (hx < a[1] || hx > a[3] || hy < a[2] || hy > a[4] || InWallUi(hx, hy) || InWallUi(ex, ey)) {
        ; a top side under the vote box: walled at the start anyway, the mouse
        ; lower in the square, under the box (user 17/12: the top was walled
        ; after the vote only, and the statues went on its arrow). Its life
        ; line can't be read until the vote is over: not checked till then.
        if (vertical || wallVoteGone || !InVoteBoxOnly(ex, ey))
            return 0
        hy := ey + sign * WALL_HOVER_DEEP
        if (hx < a[1] || hx > a[3] || hy < a[2] || hy > a[4] || InWallUi(hx, hy))
            return 0
        hidden := true
    }
    return { key: i "," j "," i2 "," j2, x: ex, y: ey, hx: hx, hy: hy, vertical: vertical, hidden: hidden,
             dist: Round(Sqrt((ex - g.cx) ** 2 + (ey - g.cy) ** 2)) }
}

; Brick pixels of the wall on a side. A wall is tall and the camera looks
; down from above the player (middle of the screen): its picture leans
; outwards, away from the middle (14/12 13:15: left walls 8 to 36 px left of
; their line, right ones up to 28 px right, bottom ones 12 to 44 px down,
; under the unit bar). The box goes 10 px in, 42 px out, and is stretched
; outwards along the side too. Not read: the vote texts, the money text and
; the unit bar (yellow texts, cards over the walls).
BrickCount(g, e, shot := true) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    m := WALL_VIEW_MID
    if e.vertical {
        d := e.x >= m[1] ? 1 : -1, lean := Round((e.y - m[2]) * 0.25)
        x1 := Min(e.x - d * 10, e.x + d * 42), x2 := Max(e.x - d * 10, e.x + d * 42)
        y1 := e.y - g.ch // 2 + 4 + Min(0, lean), y2 := e.y + g.ch // 2 - 4 + Max(0, lean)
    } else {
        d := e.y >= m[2] ? 1 : -1, lean := Round((e.x - m[1]) * 0.25)
        y1 := Min(e.y - d * 10, e.y + d * 42), y2 := Max(e.y - d * 10, e.y + d * 42)
        x1 := e.x - g.cw // 2 + 4 + Min(0, lean), x2 := e.x + g.cw // 2 - 4 + Max(0, lean)
    }
    x1 := Max(x1, 0), y1 := Max(y1, 0), x2 := Min(x2, 799), y2 := Min(y2, 599)
    Critical("On")
    if shot
        ft.ScreenShot(x1 + sx, y1 + sy, x2 + sx, y2 + sy)
    n := 0, y := y1
    while (y <= y2) {
        x := x1
        while (x <= x2) {
            if (!InZones(WALL_BRICK_SKIP, x, y) && IsWallBrick(ft.GetColor(x + sx, y + sy, 0)))
                n++
            x += 2
        }
        y += 2
    }
    Critical("Off")
    return n
}

; The life line of a wall: the game draws a thin line along each wall,
; green (full), yellow / orange (hit), red (low); no line = no wall (user,
; 14/12 14:38: a wall broken on the right was not seen, a whole one top left
; was placed again: the bricks count was fooled). Its place on screen
; (perspective, measured on 12 walls, captures 14/12 14:35-14:37):
; horizontal side: 15.5 - 0.031 * (y - core y) px below the side (top +21,
; bottom +10); vertical side: -6 + 0.075 * (y - core y) px toward the
; outside (top -16, bottom +4). Looked for WALL_LINE_SEARCH px around that
; place (the grid read may be a few px off), 3 px thick. Returns the best part
; (0..1) of the side's length with a line pixel, -1 if under the unit bar.
; e.mask (WallLearnLook): only these columns count; e.raw: the same for the
; whole line, e.lit: its green columns, e.cols: how many columns it has.
; e.life, e.hurtPart: the wall's life left by its colour (WallLineLife).
WallLineCover(g, e, shot := true) {
    ft := FindText(), sx := SCREEN_TO_CLIENT_X, sy := SCREEN_TO_CLIENT_Y
    v := e.vertical, dir := v ? (e.x >= g.cx ? 1 : -1) : 0
    half := (v ? g.ch : g.cw) // 2 - 8, R := WALL_LINE_SEARCH
    y0 := v ? 0 : e.y + Round(15.5 - 0.031 * (e.y - g.cy))
    if shot {
        x1 := v ? e.x - 42 : e.x - half, x2 := v ? e.x + 42 : e.x + half      ; (+ 4 px each side: GreenUnderGlow)
        y1 := v ? e.y - half : y0 - R - 6, y2 := v ? e.y + half : y0 + R + 6
        ft.ScreenShot(Max(x1, 0) + sx, Max(y1, 0) + sy, Min(x2, 799) + sx, Min(y2, 599) + sy)
    }
    ; a top side: under the game's texts (WALL_TEXT_ZONE)
    z := WALL_TEXT_ZONE
    under := !v && y0 >= z[2] && y0 <= z[4] && e.x >= z[1] && e.x <= z[3]
    cols := [], t := -half
    while (t <= half) {
        if v
            py := e.y + t, base := e.x + dir * Round(-6 + 0.075 * (py - g.cy))
        else
            px := e.x + t, base := y0
        place := t, t += 2
        if (v ? InZones(WALL_LINE_SKIP, base, py) : InZones(WALL_LINE_SKIP, px, base))
            continue
        f := [], gr := [], colors := [], covered := false
        loop 2 * R + 3 {                         ; offsets -R-1 .. R+1
            o := A_Index - R - 2
            x := v ? base + dir * o : px, y := v ? py : base + o
            c := (x >= 0 && x <= 799 && y >= 0 && y <= 599) ? ft.GetColor(x + sx, y + sy, 0) : 0
            green := IsLifeLineGreen(c) || (((c >> 8) & 0xFF) >= 110 && GreenUnderGlow(ft, x + sx, y + sy, c, v))
            gr.Push(green), colors.Push(!v && y >= WALL_YEN_TOP ? 0 : c)
            if under {
                f.Push(green)
                covered := covered || IsRedText(c)
            } else
                f.Push(green || IsLifeLine(c))
        }
        cols.Push({ at: place, f: f, g: gr, c: colors, covered: covered })
    }
    whole := WallLineHits(cols), least := under ? WALL_TEXT_READ_MIN : 6
    e.green := 0, e.cols := cols.Length, e.lit := []
    e.raw := whole.total < least ? -1 : Round(whole.best / whole.total, 2)
    for col in cols
        if (col.g[whole.at] || col.g[whole.at + 1] || col.g[whole.at + 2])
            e.lit.Push(col.at)
    mask := e.HasOwnProp("mask") ? e.mask : 0
    if mask
        whole := WallLineHits(cols, mask), least := WALL_LEARN_READ
    n := 0                                   ; its green columns (not hurt; the enemies' bars are red)
    for col in cols
        if (!mask || mask.Has(col.at))
            n += col.g[whole.at] || col.g[whole.at + 1] || col.g[whole.at + 2]
    if (whole.total >= least)
        e.green := Round(n / whole.total, 2)
    WallLineLife(e, cols, mask, whole.at, under || whole.best < whole.total * WALL_LINE_ON)
    return whole.total < least ? -1 : Round(whole.best / whole.total, 2)
}

; The life left (0 to 1) told by a pixel of a wall's line, -1 when it is not one. Green (full),
; yellow (half) and red (nothing left) are mixed as light is, not as the numbers are: FFFF00 =
; 50 %, 92FF00 = 85 %, FFE100 = 38 % (checked on the small life bar the game draws in the middle
; of the walls, 12 walls of the captures of 14-23/12/2026)
LineLife(c) {
    r := (c >> 16) & 0xFF, gr := (c >> 8) & 0xFF
    if ((c & 0xFF) > 45 || Max(r, gr) < 235)
        return -1
    return r > gr ? 0.5 * (gr / r) ** 2.2 : 1 - 0.5 * (r / gr) ** 2.2
}

; e.life: the life left that the colour of a wall's line tells, -1 when it can't be told. A hurt
; wall: one and the same colour along a thin line, on most of its columns (a text, an effect, the
; enemies' bars are not that), and its green nowhere. e.hurtPart: the part of the columns with it; they
; are added to e.lit (they can be seen: WallLearnLook). all: looked for at every place around
; the line's, not at "at" only (under the texts only green counts for the line).
WallLineLife(e, cols, mask, at, all) {
    e.life := -1, e.hurtPart := 0
    if (e.green >= 0.5) {
        e.life := 1
        return
    }
    n := 0, green := 0
    for col in cols {
        col.l := []
        for c in col.c
            col.l.Push(LineLife(c))
        if (mask && !mask.Has(col.at))
            continue
        n++
        for lit in col.g {
            if lit {
                green++
                break
            }
        }
    }
    if (n < WALL_LEARN_READ)
        return
    ; that column's life with the line at this place (3 px thick), 4 px away on both sides it is not there
    Life(col, place) {
        for i in [place + 1, place, place + 2]
            if (col.l[i] >= 0 && (i < 5 || col.l[i - 4] < 0) && (i + 4 > col.l.Length || col.l[i + 4] < 0))
                return col.l[i]
        return -1
    }
    best := [], where := at
    loop all ? 2 * WALL_LINE_SEARCH + 1 : 1 {
        place := all ? A_Index : at, lives := []
        for col in cols
            if ((!mask || mask.Has(col.at)) && (one := Life(col, place)) >= 0) {
                i := lives.Length + 1                ; in order
                while (i > 1 && lives[i - 1] > one)
                    i--
                lives.InsertAt(i, one)
            }
        if (lives.Length > best.Length)
            best := lives, where := place
    }
    if !best.Length
        return
    middle := best[(best.Length + 1) // 2], same := 0
    for one in best
        same += Abs(one - middle) <= WALL_LIFE_SAME
    if (same < WALL_LEARN_READ || same < n * (all ? 0.7 : 0.5) || (middle <= 0.9 && green >= n * 0.3))
        return
    e.life := middle, e.hurtPart := Round(same / n, 2)
    for col in cols
        if (!(col.g[where] || col.g[where + 1] || col.g[where + 2]) && Abs(Life(col, where) - middle) <= WALL_LIFE_SAME)
            e.lit.Push(col.at)
}

; Of these columns (of the mask's only, when there is one): how many can be
; read, and the place (offset) where the most of them are lit.
; Under a text: a column with red / orange in it, or next to one (the letters'
; black edge), can't be read: left out, unless green is seen
WallLineHits(cols, mask := 0) {
    hits := [], total := 0
    loop 2 * WALL_LINE_SEARCH + 1
        hits.Push(0)
    for k, col in cols {
        if (mask && !mask.Has(col.at))
            continue
        lit := false
        loop hits.Length {
            i := A_Index + 1
            if (col.f[i - 1] || col.f[i] || col.f[i + 1])
                hits[A_Index]++, lit := true
        }
        if (lit || !(col.covered || (k > 1 && cols[k - 1].covered) || (k < cols.Length && cols[k + 1].covered)))
            total++
    }
    best := 0, place := 1
    for i, h in hits
        if (h > best)
            best := h, place := i
    return { total: total, best: best, at: place }
}

; Green, yellow / orange or red, bright (the walls' life line; not the white
; rock outlines, not the magenta of the defenses, not the heal's light green
; text 5FFF47: its green has blue)
IsLifeLine(c) {
    r := (c >> 16) & 0xFF, gg := (c >> 8) & 0xFF, b := c & 0xFF
    return (gg >= 190 && r <= 140 && b <= 30) || (b <= 90 && ((r >= 200 && gg >= 120) || (r >= 190 && gg <= 80)))
}

; Red, orange or yellow text (banners, "+N", vote texts), faded ones included
IsRedText(c) {
    r := (c >> 16) & 0xFF, gg := (c >> 8) & 0xFF, b := c & 0xFF
    return r >= 130 && r - b >= 50 && (r - gg >= 25 || (r >= 180 && gg >= 150 && b <= 100))
}

; The green of a life line only (a wall not hurt)
IsLifeLineGreen(c) {
    r := (c >> 16) & 0xFF, gg := (c >> 8) & 0xFF, b := c & 0xFF
    return gg >= 190 && r <= 140 && b <= 30
}

; The same green with the light of an attack on it (blue, pink, white: 00FF41, 31FF8B, B1FF79;
; 23/12/2026: a whole line read 8 %, the wall called broken again and again). Still much
; greener than red or blue, and thin: dark 4 px away on both sides (a text or an effect is not).
GreenUnderGlow(ft, x, y, c, v) {
    g := (c >> 8) & 0xFF
    if (g - ((c >> 16) & 0xFF) < 50 || g - (c & 0xFF) < 50)
        return false
    a := (ft.GetColor(v ? x - 4 : x, v ? y : y - 4, 0) >> 8) & 0xFF
    b := (ft.GetColor(v ? x + 4 : x, v ? y : y + 4, 0) >> 8) & 0xFF
    return g - a >= 40 && g - b >= 40
}

; A wall on this side? 1 yes, 0 no, -1 can't tell (the line is half there:
; a text over it, or under the unit bar): then the bricks tell.
WallThere(g, e, shot := true) {
    c := WallLineCover(g, e, shot)
    ; hurt (yellow, orange), under a text or of a colour the line is not looked for: it stands
    if (c < WALL_LINE_ON && wallVoteGone && e.life >= WALL_LIFE_RED && e.hurtPart >= WALL_LINE_ON) {
        c := e.hurtPart
        if (!e.HasOwnProp("mask") || !e.mask)
            e.raw := c
    }
    e.line := c
    return c >= WALL_LINE_ON ? 1 : (c >= 0 && c < WALL_LINE_OFF) ? 0 : -1
}

InZones(zones, x, y) {
    for z in zones {
        if (x >= z[1] && x <= z[3] && y >= z[2] && y <= z[4])
            return true
    }
    return false
}
