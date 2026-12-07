#Requires AutoHotkey v2.0
; RasKlad — fixes words typed in the wrong keyboard layout (Hebrew / Russian / English).
#SingleInstance Force
Persistent
#Include Engine.ahk
SetWorkingDir A_ScriptDir
SendMode "Input"

global APP := "RasKlad"
global INI := A_ScriptDir "\RasKlad.ini"
global gEnabled := IniRead(INI, "main", "enabled", "1") = "1"
global gSound := IniRead(INI, "main", "sound", "1") = "1"
global gSoundFile := IniRead(INI, "main", "sound_file", A_WinDir "\Media\Speech On.wav")
global SOUNDS := [
    ["Мягкий сигнал (Speech On)", A_WinDir "\Media\Speech On.wav"],
    ["Динь (Windows Ding)", A_WinDir "\Media\Windows Ding.wav"],
    ["Короткий динь (ding)", A_WinDir "\Media\ding.wav"],
    ["Уведомление (Notify)", A_WinDir "\Media\Windows Notify System Generic.wav"],
    ["Щелчок (Navigation Start)", A_WinDir "\Media\Windows Navigation Start.wav"]]
global gSoundMenu := ""
global gExclude := Map()
for exe in StrSplit(IniRead(INI, "main", "exclude", "keepass.exe,keepassxc.exe,1password.exe,bitwarden.exe,cmd.exe,powershell.exe,pwsh.exe,windowsterminal.exe,mstsc.exe"), ",")
    if Trim(exe) != ""
        gExclude[StrLower(Trim(exe))] := 1

global gKeys := []        ; keys of the word being typed
global gLang := ""        ; layout the word is being typed in
global gHwnd := 0         ; window the word is being typed in
global gPrevLang := ""    ; language of the previous word (context for one-letter words)
global gLastWord := ""    ; last finished word, for the manual hotkey
global gUndo := ""        ; last automatic correction, Backspace right after it undoes it
global gUndoneAt := 0

; ---------- startup ----------
global gLayouts := RKEngine.InstalledLayouts()
langs := []
for L in ["he", "ru", "en"]
    if gLayouts.Has(L)
        langs.Push(L)
if langs.Length < 2 {
    MsgBox("RasKlad нужны хотя бы две раскладки из: иврит, русский, английский.`nСейчас в Windows найдено: " langs.Length, APP, "Icon!")
    ExitApp
}
RKEngine.LoadLayoutsFromSystem(gLayouts)
RKEngine.Load(A_ScriptDir "\dict", langs)
RKEngine.LoadExceptions(A_ScriptDir "\exceptions.txt")
BuildTray()

ih := InputHook("V I L0")
ih.OnChar := OnChar
ih.OnKeyDown := OnKeyDown
ih.KeyOpt("{All}", "N")
ih.Start()
TrayTip("Следит за раскладкой. Pause или Ctrl+Alt+Пробел — исправить слово вручную.", APP " запущен", "Mute")

; ---------- typing ----------
OnChar(ih, ch) {
    global gKeys, gLang, gHwnd, gLastWord, gUndo
    if !gEnabled
        return
    if ch = " " {
        WordEnd(" ")
        return
    }
    if Ord(ch) < 32
        return
    hwnd := WinExist("A")
    if hwnd != gHwnd
        ResetWord(), gHwnd := hwnd
    lang := CurrentLang()
    k := RKEngine.CharToKey(ch, lang)
    if !k || lang = "" {
        ResetWord()
        return
    }
    if gKeys.Length = 0
        gLastWord := ""
    gKeys.Push(k), gLang := lang, gUndo := ""
}

OnKeyDown(ih, vk, sc) {
    global gKeys, gUndo, gLastWord
    if !gEnabled
        return
    if vk = 0x10 || vk = 0x14 || (vk >= 0xA0 && vk <= 0xA1) || vk = 0x13   ; Shift, CapsLock, Pause
        return
    if GetKeyState("Ctrl") || GetKeyState("Alt") || GetKeyState("LWin") || GetKeyState("RWin") {
        if vk = 0x20 && GetKeyState("Ctrl") && GetKeyState("Alt")          ; Ctrl+Alt+Space = manual fix
            return
        if vk < 0xA2 || vk > 0xA5
            ResetAll()
        return
    }
    if vk = 0x0D {                                            ; plain Enter: the hotkey finishes the word
        if GetKeyState("Shift")
            ResetAll()
        gUndo := "", gLastWord := ""
        return
    }
    if vk = 0x08 {                                            ; Backspace
        if UndoAvailable() || A_TickCount - gUndoneAt < 300   ; the Backspace hotkey does the undo
            return
        gUndo := "", gLastWord := ""
        if gKeys.Length
            gKeys.Pop()
        return
    }
    if vk = 0x20                                              ; Space is handled in OnChar
        return
    if IsCharKey(vk)
        return
    ResetAll()                                                ; arrows, Tab, Esc, Delete, F-keys...
}

IsCharKey(vk) => (vk >= 0x30 && vk <= 0x39) || (vk >= 0x41 && vk <= 0x5A) || (vk >= 0x60 && vk <= 0x6F)
    || (vk >= 0xBA && vk <= 0xC0) || (vk >= 0xDB && vk <= 0xDF) || vk = 0xE2

WordEnd(trail) {
    global gKeys, gLang, gPrevLang, gLastWord
    keys := gKeys, lang := gLang, ctx := gPrevLang
    gKeys := []
    if keys.Length = 0 {
        gLastWord := ""
        return
    }
    gPrevLang := lang
    gLastWord := trail = " " ? {keys: keys, lang: lang, trail: trail} : ""
    if IsExcludedWindow()
        return
    target := RKEngine.Decide(keys, lang, ctx)
    if target != ""
        Replace(keys, lang, target, trail, true)
}

Replace(keys, fromLang, toLang, trail, auto) {
    global gUndo, gLastWord, gPrevLang
    orig := RKEngine.KeysToText(keys, fromLang)
    fixed := RKEngine.KeysToText(keys, toLang)
    Send "{Backspace " (keys.Length + StrLen(trail)) "}"
    SendText fixed trail
    SwitchLayout(toLang)
    if gSound
        PlaySound()
    gPrevLang := toLang
    gUndo := auto && trail = " " ? {keys: keys, orig: orig, fixed: fixed, from: fromLang, time: A_TickCount} : ""
    gLastWord := trail = " " ? {keys: keys, lang: toLang, trail: trail} : ""
}

; Backspace right after an automatic fix: put the original word back and remember it.
UndoAvailable() => IsObject(gUndo) && gKeys.Length = 0 && A_TickCount - gUndo.time < 10000

Undo() {
    global gUndo, gKeys, gLang, gPrevLang, gUndoneAt
    u := gUndo, gUndo := "", gUndoneAt := A_TickCount
    ; the user's Backspace was swallowed by the hotkey: remove the fixed word and its space
    Send "{Backspace " (StrLen(u.fixed) + 1) "}"
    SendText u.orig
    SwitchLayout(u.from)
    RKEngine.AddException(u.orig)
    gKeys := u.keys.Clone(), gLang := u.from, gPrevLang := u.from
    TrayTip("«" u.orig "» больше не будет исправляться", APP, "Mute")
}

ManualFix() {
    global gKeys, gLang
    if !gEnabled
        return
    if gKeys.Length {                       ; word still being typed
        keys := gKeys, lang := gLang
        target := RKEngine.BestOther(keys, lang)
        Replace(keys, lang, target, "", false)
        gKeys := keys, gLang := target
    } else if IsObject(gLastWord) {         ; word just finished with a space
        w := gLastWord
        target := RKEngine.BestOther(w.keys, w.lang)
        Replace(w.keys, w.lang, target, w.trail, false)
    } else {
        lang := CurrentLang()               ; nothing to fix: just switch layout
        SwitchLayout(lang = "" ? RKEngine.Langs[1] : RKEngine.BestOther([], lang))
    }
}

ResetWord() {
    global gKeys := []
}
ResetAll() {
    global gKeys := [], gUndo := "", gLastWord := "", gPrevLang := ""
}

; ---------- hotkeys ----------
#HotIf gEnabled && !IsExcludedWindow()
$Enter:: {
    Sleep 10                 ; let the last typed letters reach OnChar first
    if gKeys.Length
        WordEnd("")
    Send "{Enter}"
}
#HotIf gEnabled && UndoAvailable()
$Backspace::Undo()
#HotIf
Pause::ManualFix()
^!Space::ManualFix()
~LButton::ResetAll()
~RButton::ResetAll()
~MButton::ResetAll()

; ---------- Windows helpers ----------
CurrentLang() {
    hwnd := WinExist("A")
    if !hwnd
        return ""
    tid := DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "Ptr", 0, "UInt")
    gti := Buffer(A_PtrSize = 8 ? 72 : 48, 0)
    NumPut("UInt", gti.Size, gti)
    if DllCall("GetGUIThreadInfo", "UInt", tid, "Ptr", gti) {
        focus := NumGet(gti, A_PtrSize = 8 ? 16 : 12, "Ptr")
        if focus
            tid := DllCall("GetWindowThreadProcessId", "Ptr", focus, "Ptr", 0, "UInt")
    }
    hkl := DllCall("GetKeyboardLayout", "UInt", tid, "Ptr")
    L := RKEngine.LangFromHkl(hkl)
    return RKEngine.Dict.Has(L) ? L : ""
}

SwitchLayout(lang) {
    if !gLayouts.Has(lang)
        return
    hkl := gLayouts[lang]
    target := 0
    try target := ControlGetFocus("A")
    if !target
        target := WinExist("A")
    try PostMessage(0x50, 0, hkl, , "ahk_id " target)   ; WM_INPUTLANGCHANGEREQUEST
}

IsExcludedWindow() {
    try return gExclude.Has(StrLower(WinGetProcessName("A")))
    return false
}

PlaySound(file := "") {
    f := file != "" ? file : gSoundFile
    if !FileExist(f) {
        SoundBeep(1200, 60)
        return
    }
    ; SND_ASYNC | SND_FILENAME | SND_NODEFAULT
    if !DllCall("winmm\PlaySoundW", "Str", f, "Ptr", 0, "UInt", 0x00020003)
        SoundBeep(1200, 60)
}

ChooseSound(name, *) {
    global gSoundFile
    for s in SOUNDS
        if s[1] = name
            gSoundFile := s[2]
    IniWrite(gSoundFile, INI, "main", "sound_file")
    UpdateTray()
    PlaySound()
}

; ---------- tray ----------
BuildTray() {
    A_IconTip := APP " — исправление раскладки"
    m := A_TrayMenu
    m.Delete()
    m.Add("Включено", (*) => ToggleEnabled())
    m.Add("Звук при исправлении", (*) => ToggleSound())
    global gSoundMenu
    gSoundMenu := Menu()
    for s in SOUNDS
        if FileExist(s[2])
            gSoundMenu.Add(s[1], ChooseSound)
    m.Add("Выбрать звук", gSoundMenu)
    m.Add("Проверить звук", (*) => PlaySound())
    m.Add()
    m.Add("Слова-исключения", (*) => Run('notepad.exe "' A_ScriptDir '\exceptions.txt"'))
    m.Add("Открыть папку программы", (*) => Run(A_ScriptDir))
    m.Add()
    m.Add("Выход", (*) => ExitApp())
    m.Default := "Включено"
    if !FileExist(A_ScriptDir "\exceptions.txt")
        FileAppend("", A_ScriptDir "\exceptions.txt", "UTF-8")
    UpdateTray()
}

UpdateTray() {
    m := A_TrayMenu
    gEnabled ? m.Check("Включено") : m.Uncheck("Включено")
    gSound ? m.Check("Звук при исправлении") : m.Uncheck("Звук при исправлении")
    for s in SOUNDS
        try (s[2] = gSoundFile) ? gSoundMenu.Check(s[1]) : gSoundMenu.Uncheck(s[1])
    A_IconTip := APP (gEnabled ? " — работает" : " — на паузе")
}

ToggleEnabled() {
    global gEnabled := !gEnabled
    ResetAll()
    IniWrite(gEnabled ? 1 : 0, INI, "main", "enabled")
    UpdateTray()
}

ToggleSound() {
    global gSound := !gSound
    IniWrite(gSound ? 1 : 0, INI, "main", "sound")
    UpdateTray()
}
