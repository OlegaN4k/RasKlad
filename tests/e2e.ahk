#Requires AutoHotkey v2.0
#Include ..\Engine.ahk
; End-to-end test: RasKlad.ahk must be running. Opens its own window, types physical keys, checks the result.
; Usage: AutoHotkey64.exe e2e.ahk <outfile>
out := A_Args.Length ? A_Args[1] : A_ScriptDir "\e2e.txt"
layouts := RKEngine.InstalledLayouts()

; [layout to start in, physical keys (US letters), expected text]
cases := [
    ["en", "ghbdtn ", "привет "],
    ["en", "ghbdtn rfr ltkf ", "привет как дела "],
    ["ru", "akuo ", "שלום "],
    ["ru", "akuo nv akunl ", "שלום מה שלומך "],
    ["he", "hello ", "hello "],
    ["he", "ntv ", "מאה "],
    ["en", "hello world ", "hello world "],
    ["ru", "ghbdtn ", "привет "],
    ["en", "ghbdtn{Enter}", "привет`n"],
    ["en", "ghbdtn |{BS}", "ghbdtn"],          ; undo -> "ghbdtn" becomes an exception
    ["en", "ghbdtn |{BS}| ", "ghbdtn "],
    ["en", "ghbdtn ", "ghbdtn "],              ; exception is respected
    ["en", "ghb{Pause}", "при"]]
; "hello" typed on Hebrew layout gives "יקךךם"; "ntv" on Hebrew gives "אמה" (a word) -> stays

g := Gui(, "RasKlad e2e")
e := g.Add("Edit", "w700 h300 Multi")
g.Show()
WinWaitActive("RasKlad e2e", , 5)
SendLevel 1
SetKeyDelay 15, 15
res := "", pass := 0
for c in cases {
    ControlFocus(e)
    SendEvent "{vk1B}"          ; Esc: RasKlad forgets the previous word
    e.Value := ""
    PostMessage(0x50, 0, layouts[c[1]], e.Hwnd)
    Sleep 300
    for part in StrSplit(c[2], "|") {     ; "|" = a human pause
        if A_Index > 1
            Sleep 400
        SendEvent ToVk(part)
    }
    Sleep 600
    got := e.Value
    ok := got == c[3]
    pass += ok
    res .= (ok ? "PASS " : "FAIL ") c[1] " | " c[2] " | expected [" c[3] "] got [" got "]`n"
}
res := "Passed " pass "/" cases.Length "`n" res
try FileDelete(out)
FileAppend(res, out, "UTF-8")
ExitApp

ToVk(s) {
    r := "", i := 1
    while i <= StrLen(s) {
        ch := SubStr(s, i, 1)
        if ch = "{" {
            j := InStr(s, "}", , i)
            name := SubStr(s, i + 1, j - i - 1), i := j + 1
            r .= name = "BS" ? "{vk08}" : name = "Enter" ? "{vk0D}" : name = "Pause" ? "{vk13}" : ""
            continue
        }
        r .= ch = " " ? "{vk20}" : "{vk" Format("{:02X}", Ord(StrUpper(ch))) "}"
        i++
    }
    return r
}
