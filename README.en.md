# Answer Typer

Type clipboard text into any input box — as **real keystrokes**.

Built for one specific annoyance: rich-text answer boxes that block pasting. `Ctrl+V` either does nothing, or the text appears but vanishes the moment you switch questions or reload.

```text
Copy your text  →  click into the field  →  press [Start]  →  it types itself
```

[中文说明](README.md)

![demo](docs/demo.gif)

---

## The problem

Many online quiz / homework systems use controlled rich-text editors (wangEditor, Quill, TinyMCE). The content lives in the editor's internal model; what you see on screen is just a rendering of it.

| Approach | What happens |
| --- | --- |
| `Ctrl+V` | Text shows up, then disappears after switching questions (model never updated) |
| DOM edits / `execCommand` from the console | Same — overwritten on the next render |
| Synthetic `paste` events | Works on some sites, still fails model validation on others |
| **Typing by hand** | Saved correctly |

This tool automates the typing.

## How it works

It uses Windows `SendInput` with `KEYEVENTF_UNICODE`, sending each character as a genuine keyboard event:

```csharp
INPUT[] a = new INPUT[2];
a[0].u.ki.wScan   = (ushort)c;
a[0].u.ki.dwFlags = KEYEVENTF_UNICODE;                    // key down
a[1] = a[0];
a[1].u.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;  // key up
SendInput(2, a, Marshal.SizeOf(typeof(INPUT)));
```

To the OS and the browser this is indistinguishable from you pressing keys. It never touches the clipboard, never fires a `paste` event, and the editor updates its own model — so **the text survives question switches**.

Because it sends code points directly, Chinese, punctuation and newlines need no IME and produce no candidate window.

## Download

Grab the latest zip from [Releases](https://github.com/Mercuria0321/answer-typer/releases/latest) and unzip anywhere. No installation.

The archive contains five files at the top level (no subfolders):

```
answer-typer.ps1    the program
answer-typer.cmd    launcher — double-click this
使用说明.txt         Chinese quick manual
README.md
LICENSE
```

Requires Windows 10 / 11 with the bundled PowerShell 5.1.

> Why no .exe: a self-compiled binary has no code-signing reputation, so Microsoft Defender SmartScreen blocks it on every launch. Hosting the UI in PowerShell avoids that entirely.

## Usage

1. Copy the text you want (Ctrl+C)
2. Launch `打字机` (or the command below)
3. Click into the target field so the caret blinks there
4. Check that the bottom line reads `目标窗口: <your window>`
5. Press **开始输入** (Start)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\answer-typer.ps1
```

Optional:

```powershell
# 2 ms per character (default 6; lower is faster)
powershell -NoProfile -ExecutionPolicy Bypass -File .\answer-typer.ps1 -Speed 2
```

### UI

| Control | What it does |
| --- | --- |
| **开始输入** | Types the clipboard into the remembered target window |
| **重新读取剪贴板** | Re-reads the clipboard and updates the character count |
| **归位** | Moves the window back to the bottom-right corner |
| **自动清洗 Markdown** | On by default; strips ` ** `, ` ✳ `, ` # ` and table pipes before typing |
| Bottom grey line | The remembered target window — where the text will go |
| Status line | Progress, character count, and any error reason |

### Markdown cleanup

Text copied from web pages, chat assistants or note apps is often **Markdown source** rather than plain text, so typing it verbatim produces things like `✳**Frame generation**：…`.

With **自动清洗 Markdown 符号** checked (the default), the following is stripped before typing:

| Input | Output |
| --- | --- |
| `**bold**`, `__bold__`, `~~strike~~` | `bold`, `bold`, `strike` |
| `*italic*`, `_italic_` | `italic` |
| `## Heading` | `Heading` |
| `- item`, `* item` | `item` (indentation kept) |
| `> quote` | `quote` |
| `[text](https://…)`, `![img](a.png)` | `text`, `img` |
| Table data rows (｜ a ｜ b ｜) | Pipes dropped, inner pipes become spaces |
| Table divider row (｜---｜---｜) | Dropped entirely |
| Inline code `` `code` `` | `code` |
| Ornaments `✳ ✱ ✲ ✻ ✼ ✨ ✅` | removed |
| Zero-width chars, 3+ blank lines | removed / collapsed to one |

Deliberately untouched: arithmetic like `2*3*4` and identifiers like `snake_case_name` — a lone `*` or `_` only counts as emphasis when it is not adjacent to a word character.

The second line of the window shows `剪贴板 83 字 → 清洗后 78 字` and previews the result. Uncheck the box to type the clipboard verbatim.
### Window position

- Opens at the bottom-right, 24 px from the edges, clear of the taskbar
- Drag the title bar to move it; the position is remembered on close
- A remembered position off-screen (monitor change, resolution change) falls back to the bottom-right
- Stored in `answer-typer-position.txt` next to the script; delete it to reset

## Why PowerShell instead of an .exe

An earlier build shipped as a compiled exe. On the development machine, Microsoft Defender **SmartScreen** blocked it every time — "Windows protected your PC", because a self-compiled binary has no code-signing reputation, and AV exclusions do not affect SmartScreen.

Hosting the WinForms UI inside PowerShell (signed by Microsoft, present on every Windows install) avoids the prompt entirely and leaves no binary behind.

## Known limitations

- Plain text only — no images, tables or formatting
- Fields with a `maxlength` drop the overflow (same as typing)
- Some password fields and banking security controls reject synthetic input
- A few characters (surrogate pairs, e.g. some emoji) may render as a box
- The target must accept keyboard input
- Roughly 6 ms/char — 1000 characters in about 6 s

## Security

- Runs entirely locally, no network access
- Reads the clipboard and synthesizes keystrokes; writes nothing except the position file and an error log
- The source is `answer-typer.ps1` — readable line by line in Notepad

Worth stating plainly: "reads the clipboard + synthesizes keystrokes" is also the behavioural signature of a keylogger, and some security products will flag it. That comes with the territory; judge for yourself whether you trust it.

## Scope

This tool only delivers text you already have. It does not write answers for you and does not change any site's rules. Before submitting anything with it, make sure doing so is allowed where you study or work.

## Requirements

- Windows 10 / 11
- PowerShell 5.1 (built in)

## License

[MIT](LICENSE)