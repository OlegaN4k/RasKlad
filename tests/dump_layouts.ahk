#Requires AutoHotkey v2.0
#Include ..\Engine.ahk
lay := RKEngine.InstalledLayouts()
RKEngine.LoadLayoutsFromSystem(lay)
s := ""
for L, hkl in lay
    s .= L " " Format("0x{:X}", hkl) "`n  " RKEngine.LOWER[L] "`n  " RKEngine.UPPER[L] "`n"
FileAppend(s, A_Args[1], "UTF-8")
