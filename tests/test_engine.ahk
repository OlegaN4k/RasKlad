#Requires AutoHotkey v2.0
#Include ..\Engine.ahk
; Offline accuracy test. Usage: AutoHotkey64.exe test_engine.ahk <outfile>
out := A_Args.Length ? A_Args[1] : A_ScriptDir "\results.txt"
langs := ["en", "ru", "he"]
t0 := A_TickCount
RKEngine.Load(A_ScriptDir "\..\dict", langs)
res := "Load time: " (A_TickCount - t0) " ms`n`n"

; words by rank
words := Map()
for L in langs {
    arr := []
    for w, r in RKEngine.Dict[L]
        arr.Push(0)
    for w, r in RKEngine.Dict[L]
        arr[r] := w
    words[L] := arr
}

buckets := [[1, 1000], [1001, 10000], [10001, 50000]]
RunSuite(hide) {
    global res, words, langs, buckets
    RKEngine.HideDict := ""
    res .= hide ? "=== Dictionary hidden for the intended language (trigram fallback) ===`n" : "=== Full dictionaries ===`n"
    for L in langs {
        for b in buckets {
            ok := miss := wrong := 0, fp := 0, fpN := 0, fpEx := "", wrEx := ""
            arr := words[L]
            i := b[1]
            while i <= Min(b[2], arr.Length) {
                w := arr[i], i += 7
                if StrLen(w) < 2
                    continue
                keys := RKEngine.TextToKeys(w, L)
                if !keys
                    continue
                ; false positive: typed correctly, must stay
                ; (in hide mode: a correct word that is missing from the dictionary)
                {
                    fpN++
                    RKEngine.HideDict := hide ? L : ""
                    r := RKEngine.Decide(keys, L)
                    RKEngine.HideDict := ""
                    if r != "" {
                        fp++
                        if StrLen(fpEx) < 200
                            fpEx .= w ">" RKEngine.KeysToText(keys, r) " "
                    }
                }
                ; typed in each wrong layout: must come back to L
                for M in langs {
                    if M = L
                        continue
                    RKEngine.HideDict := hide ? L : ""
                    r := RKEngine.Decide(keys, M)
                    RKEngine.HideDict := ""
                    if r = L
                        ok++
                    else if r = ""
                        miss++
                    else {
                        wrong++
                        if StrLen(wrEx) < 200
                            wrEx .= w "(" M "->" r ") "
                    }
                }
            }
            tot := ok + miss + wrong
            line := Format("{1} ranks {2}-{3}: fixed {4:.1f}%  missed {5:.1f}%  wrong {6:.1f}%", L, b[1], b[2], 100 * ok / tot, 100 * miss / tot, 100 * wrong / tot)
            line .= Format("  | false alarms {1:.2f}% ({2}/{3})", 100 * fp / fpN, fp, fpN)
            res .= line "`n"
            if fpEx != ""
                res .= "   FP: " fpEx "`n"
            if wrEx != ""
                res .= "   WRONG: " wrEx "`n"
        }
    }
    res .= "`n"
}
if A_Args.Length >= 4
    RKEngine.PLAUSIBLE_MAX_RANK := Integer(A_Args[2]), RKEngine.PLAUSIBLE_MARGIN := Float(A_Args[3]), RKEngine.TRI_MARGIN := Float(A_Args[4])
res .= Format("Params: plausible rank {1}, margin {2}, tri margin {3}`n", RKEngine.PLAUSIBLE_MAX_RANK, RKEngine.PLAUSIBLE_MARGIN, RKEngine.TRI_MARGIN)
RunSuite(false)
RunSuite(true)

; sentences typed entirely in the wrong layout
sentences := [
    ["ru", "en", "привет как дела я сегодня работаю на объекте кондиционер не охлаждает"],
    ["ru", "he", "завтра приеду к вам в десять утра поставлю новый блок"],
    ["he", "en", "שלום מה שלומך אני מגיע מחר בבוקר להתקין את המזגן"],
    ["he", "ru", "תודה רבה על העבודה המזגן עובד מצוין"],
    ["en", "ru", "hello please send me the invoice for the air conditioner"],
    ["en", "he", "the meeting is tomorrow morning at the office"]]
res .= "=== Sentences ===`n"
for s in sentences {
    L := s[1], M := s[2], typed := "", fixed := "", ctx := ""
    Loop Parse s[3], " " {
        keys := RKEngine.TextToKeys(A_LoopField, L)
        t := RKEngine.KeysToText(keys, M)
        r := RKEngine.Decide(keys, M, ctx)
        ctx := r != "" ? r : M
        typed .= t " "
        fixed .= (r != "" ? RKEngine.KeysToText(keys, r) : "[" t "]") " "
    }
    res .= "typed: " typed "`nfixed: " fixed "`n`n"
}
; timing
keys := RKEngine.TextToKeys("кондиционер", "ru")
t0 := A_TickCount
Loop 1000
    RKEngine.Decide(keys, "en")
res .= "Decide x1000: " (A_TickCount - t0) " ms`n"

try FileDelete(out)
FileAppend(res, out, "UTF-8")
ExitApp
