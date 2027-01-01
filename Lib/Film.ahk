; CREDIT NOTICE: BeepBoop Macro by @kero.exe. Using, copying or rewriting this
; code (by a person or an AI) requires crediting @kero.exe. See Macro.ahk.

; ==============================================================================
; Lib/Film.ahk - a gray film over the desktop of an account, until a click on it
; ==============================================================================
; User (22/12/2026): "when you press Show, the mouse is in the macro at once: a
; gray film at first, with a text that says to click. How do you leave if you
; don't know how?". Under it, the desktop gets neither the mouse nor the
; keyboard. Two windows: the film, that takes the clicks, and a box in the
; middle with the text. Set():
;   "on"      film and text
;   "clear"   nothing to see, to watch the game: it still takes the clicks
;   "off"     gone
; Used by DesktopWindow.ahk (our window) and Accounts.ahk (the one of Windows).
; Colors: Look.ahk.
; ==============================================================================

#Requires AutoHotkey v2.0

global FILM_COLOR := "101216", FILM_DARK := 140            ; 1 = not seen, 255 = nothing seen behind
global FILM_BOX_W := 340, FILM_BOX_H := 88

class GrayFilm {
    ; owner: the window it belongs to, 0 = above all of them
    __New(owner, onClick, help) {
        options := "-Caption +ToolWindow " (owner ? "+E0x8000000 +Owner" owner : "+AlwaysOnTop")       ; ours stays the active one
        this.onClick := onClick, this.state := "off", this.fits := true
        this.film := g := Gui(options " +E0x80000", "BeepBoop film")
        g.BackColor := FILM_COLOR
        this.box := g := Gui(options, "BeepBoop film")
        g.BackColor := COLOR_BG
        SetFont(g, "s13 Bold cWhite")
        g.Add("Text", Format("x0 y14 w{} h26 Center", FILM_BOX_W), "Click to interact")
        SetFont(g, "s9 Norm c" TINT.help)
        this.help := g.Add("Text", Format("x10 y44 w{} h34 Center", FILM_BOX_W - 20), help)
        try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)          ; rounded corners
        this.film.Show("Hide w100 h100"), g.Show("Hide w" FILM_BOX_W " h" FILM_BOX_H)
        DllCall("SetWindowPos", "Ptr", this.film.Hwnd, "Ptr", g.Hwnd, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x213)     ; under the text
        this.onDown := (wParam, lParam, msg, hwnd) => this.Is(hwnd) ? SetTimer(this.onClick, -1) : ""
        OnMessage(0x201, this.onDown)                      ; WM_LBUTTONDOWN
    }

    ; The colors of TINT have changed
    Tint() => (this.box.BackColor := COLOR_BG, this.help.SetFont("c" TINT.help))

    Is(hwnd) => hwnd = this.film.Hwnd || hwnd = this.box.Hwnd

    ; Where, in px of the screen
    Cover(x, y, w, h) {
        rect := Buffer(16, 0), DllCall("GetWindowRect", "Ptr", this.box.Hwnd, "Ptr", rect)
        bw := NumGet(rect, 8, "Int") - NumGet(rect, 0, "Int"), bh := NumGet(rect, 12, "Int") - NumGet(rect, 4, "Int")
        this.fits := bw < w && bh < h                      ; a very small window: the film alone
        DllCall("SetWindowPos", "Ptr", this.film.Hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x214)
        DllCall("SetWindowPos", "Ptr", this.box.Hwnd, "Ptr", 0, "Int", x + (w - bw) // 2, "Int", y + (h - bh) // 2, "Int", 0, "Int", 0, "UInt", 0x215)
        this.Seen(this.box, this.state = "on" && this.fits)
    }

    Set(state) {
        if (state = this.state)
            return
        this.state := state
        DllCall("SetLayeredWindowAttributes", "Ptr", this.film.Hwnd, "UInt", 0, "UChar", state = "on" ? FILM_DARK : 1, "UInt", 2)
        this.Seen(this.film, state != "off"), this.Seen(this.box, state = "on" && this.fits)
    }

    Seen(g, on) => DllCall("SetWindowPos", "Ptr", g.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x217 | (on ? 0x40 : 0x80))

    Remove() {
        OnMessage(0x201, this.onDown, 0)
        this.film.Destroy(), this.box.Destroy()
        this.onDown := this.onClick := 0
    }
}
