#Requires AutoHotkey v2.0
r := ""
for f in [A_WinDir "\Media\Speech On.wav", A_WinDir "\Media\Windows Ding.wav"] {
    ok := DllCall("winmm\PlaySoundW", "Str", f, "Ptr", 0, "UInt", 0x00020001)   ; sync, to measure
    r .= f " -> " ok "`n"
}
FileAppend(r, A_Args[1], "UTF-8")
