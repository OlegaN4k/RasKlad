#Requires AutoHotkey v2.0
; RasKlad engine: keyboard positions, dictionaries, language model, decision.
; A typed word is kept as an array of keys: {pos: 1..47, shift: 0/1}.

class RKEngine {
    ; 47 printable keys in order: ` 1..0 - =  q..p [ ] \  a..l ; '  z..m , . /
    static LOWER := Map(
        "en", "``1234567890-=qwertyuiop[]\asdfghjkl;'zxcvbnm,./",
        "ru", "ё1234567890-=йцукенгшщзхъ\фывапролджэячсмитьбю.",
        "he", ";1234567890-=/'קראטוןםפ][\שדגכעיחלךף,זסבהנמצתץ.")
    static UPPER := Map(
        "en", "~!@#$%^&*()_+QWERTYUIOP{}|ASDFGHJKL:`"ZXCVBNM<>?",
        "ru", "Ё!`"№;%:?*()_+ЙЦУКЕНГШЩЗХЪ/ФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,",
        "he", "~!@#$%^&*()_+QWERTYUIOP{}|ASDFGHJKL:`"ZXCVBNM<>?")
    static LETTERS := Map(
        "en", "abcdefghijklmnopqrstuvwxyz'",
        "ru", "абвгдеёжзийклмнопрстуфхцчшщъыьэюя",
        "he", "אבגדהוזחטיךכלםמןנסעףפץצקרשת")
    static ALPHA := Map("en", 27, "ru", 33, "he", 27)
    ; real one-letter words (Hebrew has none: its one-letter forms are prefixes)
    static ONE_LETTER := Map("en", "ai", "ru", "явксуоиа", "he", "")

    static PLAUSIBLE_MAX_RANK := 1000
    static PLAUSIBLE_MARGIN := 1.0
    static TRI_MARGIN := 1.5

    static Langs := []            ; languages in use (installed layouts)
    static Dict := Map()          ; lang -> Map(word -> rank)
    static Tri := Map()           ; lang -> Map(3-gram -> weight)
    static Bi := Map()            ; lang -> Map(2-gram -> weight)
    static Exceptions := Map()    ; typed text (lowercase) -> 1 : never fix
    static ExceptionsFile := ""
    static HideDict := ""         ; tests only: pretend this language has no dictionary

    ; ---------- setup ----------
    static Load(dictDir, langs) {
        this.Langs := langs
        for L in langs
            this.LoadLang(L, dictDir "\" L "_50k.txt")
    }

    static LoadLang(L, path) {
        d := Map(), tri := Map(), bi := Map()
        letters := this.LETTERS[L]
        rank := 0
        Loop Parse FileRead(path, "UTF-8"), "`n", "`r" {
            sp := InStr(A_LoopField, " ")
            if !sp
                continue
            w := StrLower(SubStr(A_LoopField, 1, sp - 1))
            if !this.AllIn(w, letters) || d.Has(w)
                continue
            rank++
            d[w] := rank
            if rank > 30000
                continue
            wt := Ln(1 + Integer(SubStr(A_LoopField, sp + 1)))
            p := "^" w "$"
            Loop StrLen(p) - 2 {
                t := SubStr(p, A_Index, 3), b := SubStr(t, 1, 2)
                tri[t] := tri.Get(t, 0) + wt
                bi[b] := bi.Get(b, 0) + wt
            }
        }
        this.Dict[L] := d, this.Tri[L] := tri, this.Bi[L] := bi
    }

    static LoadExceptions(path) {
        this.ExceptionsFile := path
        if FileExist(path)
            Loop Parse FileRead(path, "UTF-8"), "`n", "`r"
                if A_LoopField != ""
                    this.Exceptions[A_LoopField] := 1
    }

    static AddException(text) {
        t := StrLower(text)
        if this.Exceptions.Has(t)
            return
        this.Exceptions[t] := 1
        if this.ExceptionsFile
            try FileAppend(t "`n", this.ExceptionsFile, "UTF-8")
    }

    ; ---------- keys <-> text ----------
    static CharToKey(ch, lang) {
        if lang != "" && (k := this.FindChar(ch, lang))
            return k
        for L in ["he", "ru", "en"]
            if (k := this.FindChar(ch, L))
                return k
        return 0
    }

    static FindChar(ch, L) {
        if (p := InStr(this.LOWER[L], ch, true))
            return {pos: p, shift: 0}
        if (p := InStr(this.UPPER[L], ch, true))
            return {pos: p, shift: 1}
        return 0
    }

    static KeysToText(keys, L) {
        s := ""
        for k in keys
            s .= SubStr(k.shift ? this.UPPER[L] : this.LOWER[L], k.pos, 1)
        return s
    }

    static TextToKeys(text, L) {
        keys := []
        Loop Parse text {
            k := this.FindChar(A_LoopField, L)
            if !k
                return 0
            keys.Push(k)
        }
        return keys
    }

    ; ---------- word analysis ----------
    static AllIn(w, letters) {
        if w = ""
            return false
        Loop Parse w
            if !InStr(letters, A_LoopField, true)
                return false
        return true
    }

    ; Lowercase word without leading/trailing punctuation; "" if not a word of L.
    static Core(text, L) {
        letters := this.LETTERS[L]
        w := StrLower(text)
        while w != "" && !InStr(letters, SubStr(w, 1, 1), true) || SubStr(w, 1, 1) = "'"
            w := SubStr(w, 2)
        while w != "" && !InStr(letters, SubStr(w, -1), true) || SubStr(w, -1) = "'"
            w := SubStr(w, 1, -1)
        return this.AllIn(w, letters) ? w : ""
    }

    ; Average log-probability per letter under the trigram model.
    static Score(core, L) {
        tri := this.Tri[L], bi := this.Bi[L], V := this.ALPHA[L] + 1
        p := "^" core "$", s := 0, n := StrLen(p) - 2
        Loop n {
            t := SubStr(p, A_Index, 3)
            s += Ln((tri.Get(t, 0) + 0.1) / (bi.Get(SubStr(t, 1, 2), 0) + 0.1 * V))
        }
        return s / n
    }

    static Analyze(keys) {
        info := Map()
        for L in this.Langs {
            text := this.KeysToText(keys, L)
            core := this.Core(text, L)
            rank := 0
            if core != "" && L != this.HideDict
                rank := this.Dict[L].Get(core, 0)
            info[L] := {text: text, core: core, rank: rank}
        }
        return info
    }

    ; Returns the language the word was meant to be typed in, or "" to leave it alone.
    ; ctx = language of the word typed just before (for one-letter words).
    static Decide(keys, cur, ctx := "") {
        if keys.Length = 0 || !this.Dict.Has(cur)
            return ""
        info := this.Analyze(keys)
        ci := info[cur]
        if this.Exceptions.Has(StrLower(ci.text))
            return ""

        if keys.Length = 1 {
            if ctx = "" || ctx = cur || !info.Has(ctx)
                return ""
            if InStr(this.ONE_LETTER[cur], ci.core, true) && ci.core != ""
                return ""
            c := info[ctx].core
            return c != "" && InStr(this.ONE_LETTER[ctx], c, true) ? ctx : ""
        }

        ; 1) dictionary: another layout gives a known word
        best := "", bestRank := 0
        for L in this.Langs {
            if L = cur
                continue
            r := info[L].rank
            if r && StrLen(info[L].core) >= 2 && (!bestRank || r < bestRank)
                best := L, bestRank := r
        }
        if best {
            n := StrLen(info[best].core)
            ; "t," -> "את": a shorter word left after stripping punctuation doesn't count
            if StrLen(ci.core) < n
                ci := {text: ci.text, core: ci.core, rank: 0}
            if n = 2 && bestRank > 300
                return ""
            if n = 3 && bestRank > 5000
                return ""
            if !ci.rank {
                ; unknown word that still looks like a normal word of the current language
                ; (a name, a rare form): switch only to a really common word
                if StrLen(ci.core) = n && bestRank > this.PLAUSIBLE_MAX_RANK
                    && this.Score(info[best].core, best) - this.Score(ci.core, cur) < this.PLAUSIBLE_MARGIN
                    return ""
                return best
            }
            ; current text is itself a word: switch only if it's rare and the other is far more common
            if ci.rank > 5000 && bestRank * 200 < ci.rank
                return best
            return ""
        }

        ; 2) no dictionary hit: compare how "language-like" the letters are
        if ci.rank || keys.Length < 5
            return ""
        sc := ci.core != "" ? this.Score(ci.core, cur) : -99
        bestS := -99
        for L in this.Langs {
            if L = cur || StrLen(info[L].core) < 5
                continue
            s := this.Score(info[L].core, L)
            if s > bestS
                best := L, bestS := s
        }
        if best != "" && bestS > -2.6 && bestS - sc > this.TRI_MARGIN
            return best
        return ""
    }

    ; For the manual hotkey: best other language regardless of thresholds.
    static BestOther(keys, cur) {
        info := this.Analyze(keys)
        best := "", bestVal := -1e9
        for L in this.Langs {
            if L = cur || info[L].core = ""
                continue
            v := info[L].rank ? 100 - Ln(info[L].rank) : this.Score(info[L].core, L)
            if v > bestVal
                best := L, bestVal := v
        }
        if best != ""
            return best
        ; nothing word-like: just cycle to the next layout
        for i, L in this.Langs
            if L = cur
                return this.Langs[Mod(i, this.Langs.Length) + 1]
        return this.Langs[1]
    }

    ; ---------- Windows layouts ----------
    static LangFromId(primary) {
        switch primary {
            case 0x09: return "en"
            case 0x19: return "ru"
            case 0x0D: return "he"
        }
        return ""
    }

    ; Language of a keyboard layout handle. The low word is the input language; for custom
    ; locales such as ru-IL it is 0x2000, then the high word (the layout id) tells the language.
    static LangFromHkl(hkl) {
        L := this.LangFromId(hkl & 0x3FF)
        if L = "" && ((hkl >> 28) & 0xF) != 0xF
            L := this.LangFromId((hkl >> 16) & 0x3FF)
        return L
    }

    static InstalledLayouts() {
        res := Map()
        n := DllCall("GetKeyboardLayoutList", "Int", 0, "Ptr", 0)
        buf := Buffer(n * A_PtrSize)
        DllCall("GetKeyboardLayoutList", "Int", n, "Ptr", buf)
        Loop n {
            hkl := NumGet(buf, (A_Index - 1) * A_PtrSize, "Ptr")
            L := this.LangFromHkl(hkl)
            if L != "" && !res.Has(L)
                res[L] := hkl
        }
        return res
    }

    ; Read the real characters of each installed layout from Windows (layout variants differ in punctuation).
    static VKS := [0xC0, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x30, 0xBD, 0xBB
        , 0x51, 0x57, 0x45, 0x52, 0x54, 0x59, 0x55, 0x49, 0x4F, 0x50, 0xDB, 0xDD, 0xDC
        , 0x41, 0x53, 0x44, 0x46, 0x47, 0x48, 0x4A, 0x4B, 0x4C, 0xBA, 0xDE
        , 0x5A, 0x58, 0x43, 0x56, 0x42, 0x4E, 0x4D, 0xBC, 0xBE, 0xBF]

    static LoadLayoutsFromSystem(layouts) {
        for L, hkl in layouts {
            if !this.LOWER.Has(L)
                continue
            this.LOWER[L] := this.ReadLayout(hkl, false, this.LOWER[L])
            this.UPPER[L] := this.ReadLayout(hkl, true, this.UPPER[L])
        }
    }

    static ReadLayout(hkl, shift, fallback) {
        state := Buffer(256, 0)
        if shift
            NumPut("UChar", 0x80, state, 0x10)
        out := Buffer(16)
        s := ""
        for i, vk in this.VKS {
            sc := DllCall("MapVirtualKeyEx", "UInt", vk, "UInt", 0, "Ptr", hkl, "UInt")
            n := DllCall("ToUnicodeEx", "UInt", vk, "UInt", sc, "Ptr", state, "Ptr", out, "Int", 8, "UInt", 4, "Ptr", hkl, "Int")
            ch := n = 1 ? StrGet(out, 1, "UTF-16") : SubStr(fallback, i, 1)
            ; a character already used by another key would make the mapping ambiguous
            s .= InStr(s, ch, true) ? Chr(0xE000 + i) : ch
        }
        return s
    }
}
