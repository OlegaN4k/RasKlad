# RasKlad

**Automatic keyboard layout fixer for Windows: Hebrew, Russian, English.**

Typed `ghbdtn` instead of «привет», or `akuo` instead of «שלום»? When you press Space or Enter,
RasKlad notices the word was typed in the wrong layout, retypes it correctly, switches the
keyboard layout for you and plays a short sound.

Free and open source. Works fully offline: nothing you type is saved or sent anywhere.

[Русская версия ниже](#по-русски)

## Installation

1. Install [AutoHotkey v2](https://www.autohotkey.com/) (the portable version is fine).
2. Download RasKlad: the ZIP from the [Releases](../../releases) page, or
   **Code → Download ZIP** on this page. Unpack it to any folder.
3. Double-click `RasKlad.ahk` (or run `AutoHotkey64.exe RasKlad.ahk`).
   An icon appears in the system tray.

To start it with Windows, put a shortcut to `RasKlad.ahk` into the Startup folder
(press Win+R, type `shell:startup`, press Enter).

**Requirements:** Windows 10 or 11 with at least two of the three keyboard layouts installed:
Hebrew, Russian, English. Layouts are read from Windows, so non-standard variants also work.

## How to use

| Action | What happens |
|---|---|
| Space / Enter after a word | a word typed in the wrong layout is fixed automatically |
| Backspace right after a fix | the original word comes back and is remembered as an exception |
| Pause, or Ctrl+Alt+Space | fix the current / last word manually |
| Tray icon menu | on/off, sound on/off, choose sound, exception list |

RasKlad stays out of password managers, command prompts, terminals and Remote Desktop
(the list is in `RasKlad.ini`, key `exclude`, created on first run).

The tray menu and messages are in Russian.

## Known limitations

- One-letter words are fixed only when the previous word gives a hint about the language.
- Punctuation typed right after a word can sometimes be read as a letter of another layout.
- Only Hebrew, Russian and English. Ukrainian and other layouts are ignored.

## How it works

- `Engine.ahk`: recognition. A word is stored as a sequence of **physical keys** and turned
  into all three layouts. Each variant is checked against a list of the 50,000 most frequent
  words, and if it is not there, against a letter-trigram language model.
- `RasKlad.ahk`: keyboard capture (InputHook), word replacement, layout switching, sound, tray menu.
- `dict/`: word frequency lists.
- `tests/test_engine.ahk`: accuracy test on dictionary words.
  `tests/e2e.ahk`: live typing test (needs RasKlad running).

## License

The code is under the [MIT License](LICENSE). The word lists in `dict/` come from
[FrequencyWords](https://github.com/hermitdave/FrequencyWords) by Hermit Dave (OpenSubtitles data),
licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

---

## По-русски

**Автоисправление раскладки клавиатуры для Windows: иврит, русский, английский.**

Набрали `ghbdtn` вместо «привет» или `akuo` вместо «שלום»? После пробела или Enter RasKlad сам
исправит слово, переключит раскладку и подаст короткий звук. Программа бесплатная и работает
без интернета: набранный текст никуда не сохраняется и не отправляется.

### Установка

1. Установите [AutoHotkey v2](https://www.autohotkey.com/) (подойдёт переносная версия).
2. Скачайте RasKlad: ZIP со страницы [Releases](../../releases) или кнопкой
   **Code → Download ZIP**. Распакуйте в любую папку.
3. Дважды щёлкните `RasKlad.ahk`. В трее появится значок программы.

Чтобы RasKlad запускался вместе с Windows, положите ярлык на `RasKlad.ahk` в папку автозагрузки
(Win+R → `shell:startup` → Enter).

Нужны Windows 10 или 11 и хотя бы две раскладки из трёх: иврит, русский, английский.

### Как пользоваться

| Действие | Что происходит |
|---|---|
| Пробел / Enter после слова | слово в неправильной раскладке исправляется само |
| Backspace сразу после исправления | слово возвращается, и программа запоминает его как исключение |
| Pause или Ctrl+Alt+Пробел | исправить текущее/последнее слово вручную |
| Меню в трее | включить/выключить, звук, выбор звука, слова-исключения |

Программа не вмешивается в менеджеры паролей, командную строку, терминал и удалённый рабочий стол
(список в `RasKlad.ini`, ключ `exclude`).

### Ограничения

- Слова из одной буквы исправляются, только если предыдущее слово подсказывает язык.
- Знак препинания сразу после слова иногда принимается за букву другой раскладки.
- Только иврит, русский и английский; украинская и другие раскладки не учитываются.

### Лицензия

Код распространяется по лицензии [MIT](LICENSE). Словари в `dict/` взяты из проекта
[FrequencyWords](https://github.com/hermitdave/FrequencyWords) (Hermit Dave), лицензия
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
