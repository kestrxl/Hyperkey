# Hyperkey

**Turn Caps Lock into a "Hyper" key for Windows and give every key a second and third job.**
Built with [AutoHotkey v2](https://www.autohotkey.com/). No admin rights needed, nothing is sent over the internet, and
every shortcut can be switched on or off from a plain text file or from a built-in help window.

Hold **Caps Lock** and press a key for the **Meta** layer (written ◇). Hold **Caps Lock + Shift** for the **Hyper** layer (written ❖).
A tap of Caps Lock does nothing, and real Caps Lock is still on the two Shift keys pressed together.

## A few things it does

| Keys | What happens |
|---|---|
| ◇ **C** / ◇ **V** | Click, select the line, copy (◇C) or click and paste (◇V). No more click-drag-copy |
| ❖ **V** | Copy/paste mode: Meta+click copies, the next Meta+click pastes, until Esc |
| ◇ **D** | Date picker: arrow around a calendar grid, see "3 weeks 2 days from now", Enter inserts it in any format |
| ◇ **T** | Types a timestamp such as `26/12/03 Thu 9:40AM:` |
| ◇ **J** | Joins the selected lines into one line |
| ◇ **'**  ◇ **[**  ❖ **[**  ❖ **9** | Wrap the selection in quotes, brackets, braces or parentheses. ◇ **.** removes them again |
| ◇ **=** / ❖ **=** | Smart Title Case / ALL CAPS (Word-aware, one undo step) |
| ◇ **Insert** | Symbol picker: search `arrow`, `euro`, `e acute`, pin your favourites, Alt+1-9 to insert a pin |
| ◇ **Up/Down/Left/Right** | Context aware: browser = new tab / close tab / previous / next tab; Excel = first / last / previous / next sheet; Word = top / bottom / start / end of line |
| ◇ **Wheel** | Spin the mouse wheel to switch tabs (or windows of the program when there are no tabs) |
| ❖ **Wheel** | Switch virtual desktops from anywhere |
| ◇ **Esc** | Close the window |
| ◇ **A** | Awake: keep the computer and screen on. The tray icon turns amber |
| ◇ **PgUp** / ◇ **PgDn** | Record a quick keyboard/click macro, then play it once or hold to repeat |
| ◇ **Backspace** / ◇ **Delete** | Delete the line (Excel: the row) / table row. ❖ **Backspace** and ❖ **Delete** delete to the start / end of the line |
| ❖ **\\** and ◇ **]** | Add or delete a table column in Excel and Word |
| ❖ **R** | In Notepad: save the file, then run it with its default program |
| ◇ **R** | Read the selected text aloud |
| ◇ **/** | The help window (see below) |

**Mouse gestures:** hold Caps Lock and move the mouse 300 px: up = maximize, down = minimize, left / right = snap.
With Shift: restore everything, minimize all others, or send the window to the other monitor.
In a browser, move 50-250 px and then release Caps Lock: back, forward, top of page, or **jump to the next heading that is off screen**.

**Plus** a few plain-key tweaks: double-tap Ctrl to hold it until the next click, Shift+wheel scrolls sideways,
the wheel over the taskbar changes the volume, and Ctrl+H / Ctrl+K get smarter in Word and Notepad.

Every shortcut is listed in `Hyperkey_config.txt` with a description, and **all of it is changeable**.

## The help window (◇ /)

A dark, keyboard-friendly window built from the config file:

* search by function or by key, and browse by category (Browser, Documents, Windows, Gestures, Custom...)
* **Modify** mode switches any shortcut on or off, shows unused ("spare") keys, and **Save** writes your choices back to the config
* **Add code** gives a key its own small code file (see below)

## Addenda: your own code for any key

Every ◇ or ❖ key can have a small standalone AutoHotkey file in `Lib\Addendum`, for example `Meta_Q.ahk`.
It **replaces** the built-in behaviour of that key (or gives a spare key a job) and can be deleted again to bring the original back.
In the help, press Modify, select a key and press **Add code**: a heavily commented template opens in Notepad.
`Lib\Addendum\INSTRUCTIONS.txt` explains the file format, the names to avoid, and how to merge addenda into the main script
(it is written so you can paste it into an AI chat together with the scripts).

## Requirements

* Windows 10 or 11
* [AutoHotkey v2](https://www.autohotkey.com/) (v2 only, not v1)
* [UIA-v2](https://github.com/Descolada/UIA-v2) by Descolada, for the "next heading" browser gesture. Copy `UIA.ahk` and `UIA_Browser.ahk` into the `Lib` folder (download the ZIP or the "Raw" files; saving the GitHub web page by mistake gives an error). Check that project's licence before redistributing it.
* Word, Excel and Outlook features use the Office COM interface and only work with the desktop (classic) apps.
* Some shortcuts expect free tools such as PowerToys (Advanced Paste, Always on Top, Command Palette) or a launcher. They only send a key chord, so you can ignore them.

## Install

1. Install AutoHotkey v2.
2. Download this repository (green **Code** button, then **Download ZIP**) and unzip it somewhere you can write, such as `Documents\Hyperkey`.
3. Add `UIA.ahk` and `UIA_Browser.ahk` to the `Lib` folder (see above).
4. Open `Hyperkey_config.txt` and set `QuickFolder`, `TrackerFile` and anything else you want.
5. Double-click `Hyperkey.ahk`. The tray icon is a small star. Press Caps Lock + `/` for the help.

To start it with Windows, put a shortcut to `Hyperkey.ahk` in the Startup folder (Win+R, type `shell:startup`).

## Files

| File | What it is |
|---|---|
| `Hyperkey.ahk` | The main script: hotkeys and settings |
| `Hyperkey_config.txt` | One line per shortcut (on / off, description) plus settings |
| `Lib\Hyperkey_lib.ahk` | Shared helpers: config reader, sending keys, Word / Excel helpers, sounds |
| `Lib\window_script.ahk`, `modes_script.ahk`, `macro_script.ahk`, `date_script.ahk`, `symbol_script.ahk`, `heading_script.ahk`, `help_script.ahk`, `system_script.ahk`, `office_script.ahk`, `gesture_script.ahk`, `addendum_script.ahk` | One feature each |
| `Lib\Addendum\` | Your own per-key code files and the instructions for them |

## Reading the config

```
◇N        New Notepad note          <- Meta + N, on
;◇N       New Notepad note          <- the leading semicolon switches it off
❖N        Edit selected file(s)     <- Hyper + N
(^)H      Find & Replace            <- Ctrl + H     ()  = plain key,  (^) (!) (#) (+) = Ctrl, Alt, Win, Shift
```

Sounds use the standard Windows sounds and can be turned off (`Sounds = off`, or ❖M while running).

## Limitations

Written for one person's workflow, so some shortcuts are very personal. Everything is optional, so switch off what you don't want.
Most features are tested only in the apps named above. Issues and ideas are welcome.

## Licence

See the `LICENSE` file.
