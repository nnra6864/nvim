# nvim

Personal Neovim config.<br>
One file per plugin in [`lua/plugins`](lua/plugins), every keymap in [`lua/config/keymaps.lua`](lua/config/keymaps.lua).

## Features

- **Languages**: LSP, treesitter, formatting and debugging for C/C++, C#, Zig, Dart/Flutter, Python, Lua, Bash, fish, Markdown, Typst and YAML.<br>
  Servers that aren't installed are skipped.
- **Theme**: colors from kosm, applied and live-reloaded by the plugin kosm writes into Neovim's data folder, with an oh-my-posh style statusline.
- **Notes**: replaces Obsidian inside any vault (a folder with `.obsidian`).<br>
  Links, backlinks, renames that fix links, notes named after their link (or the time, when unnamed), and TODO notes that carry open tasks over.<br>
  Completing a `[[link]]` lists the notes that match first, and creating a new one last.<br>
  Every new note starts from one template, however it's created (`on`, a link to a missing note, completion, `:e Name.md`, yazi): the one set in the app under *Unique note creator*. TODOs keep their own `type/todo` heading.<br>
  Notes autosave like in the app: a second after you stop typing, and on leaving insert mode or the buffer, or when Neovim loses focus. Files outside vaults never autosave.<br>
  Starting `nvim` with no files inside a vault opens the note you had open last, or with no history in that vault, the one edited last. That holds after a crash too (a killed tuios session), since the note is saved the moment you open it.<br>
  In Markdown, text and commit messages, `Enter` continues lists, checkboxes and quotes like the app does (`Shift+Enter` breaks the line inside the item),
  and lines pasted into a quote (terminal paste or `p`) stay in it.<br>
  The pinned context shows the headings above you and, in nested lists, the parent task of the subtask you're in.
- **Auto-closing**: brackets and quotes close themselves, depending on where you are.<br>
  In prose (Markdown, text, commit messages, Typst, code comments, inside strings) `'` and `"` only pair where a quotation can start,
  so `[[link]]'s` stays as typed. In code they also pair after a closing bracket: `(char)''`.
- **Bible**: an Orthodox Bible in the vault, in five languages with one numbering, so a reference is the same verse in all of them.<br>
  References and verse links in notes, every translation on hover, a parallel translation split, cross-references. See [Bible](#bible).
- **Git**: lazygit, VSCode-style diffs between any two commits, file and line history, blame, hunks in the gutter.
- **Files**: yazi as the file manager; opening a directory (`nvim .`) opens the files picker instead of netrw.<br>
  Renaming or moving a file updates imports and note links.
- **Formatting** on save only for languages with one official style (Zig, Dart, fish) or projects with their own formatter config.<br>
  Otherwise `<leader>f`.
- **Scrolling**: every view change is animated. `PageUp`/`PageDown` (and `Ctrl+b/f`, half a page with `Ctrl+u/d`)
  move the cursor and center it, stopping on the first/last line; holding them keeps up with the key.
- **Indent**: one width per buffer, from editorconfig, else detected from the file, else per language.

## Requirements (Arch)

- Everything:
```sh
sudo pacman -S --needed neovim git base-devel tree-sitter-cli ripgrep fd yazi lazygit clang lua-language-server marksman ruff ty tinymist bash-language-server shellcheck yaml-language-server stylua shfmt jq websocat imagemagick ghostscript typst tectonic gdb python-debugpy
dotnet tool install --global roslyn-language-server --prerelease
mkdir -p ~/.local/share/netcoredbg ~/.local/bin && curl -L https://github.com/Samsung/netcoredbg/releases/latest/download/netcoredbg-linux-amd64.tar.gz | tar xz -C ~/.local/share/netcoredbg --strip-components=1 && ln -sf ~/.local/share/netcoredbg/netcoredbg ~/.local/bin/netcoredbg
```

Or only what you need:

- Core:
```sh
sudo pacman -S --needed neovim git base-devel tree-sitter-cli ripgrep fd yazi lazygit
```
- Language servers:
```sh
sudo pacman -S --needed clang lua-language-server marksman ruff ty tinymist bash-language-server shellcheck yaml-language-server
```
- C# language server:
```sh
dotnet tool install --global roslyn-language-server --prerelease
```
- Formatters (clang, ruff, fish and zig bring their own):
```sh
sudo pacman -S --needed stylua shfmt jq
```
- Typst preview:
```sh
sudo pacman -S --needed websocat
```
- Images in the editor (any format but PNG, PDFs, Typst math, LaTeX math in Markdown):
```sh
sudo pacman -S --needed imagemagick ghostscript typst tectonic
```
- Debuggers for C/C++/Zig and Python (Dart/Flutter use the Flutter SDK):
```sh
sudo pacman -S --needed gdb python-debugpy
```
- C# debugger, Samsung's official release:
```sh
mkdir -p ~/.local/share/netcoredbg ~/.local/bin && curl -L https://github.com/Samsung/netcoredbg/releases/latest/download/netcoredbg-linux-amd64.tar.gz | tar xz -C ~/.local/share/netcoredbg --strip-components=1 && ln -sf ~/.local/share/netcoredbg/netcoredbg ~/.local/bin/netcoredbg
```

Also:

- Zig: `zls` matching your zig version (e.g. via zvm).
- fish (optional, nothing else needs it): [fish-lsp](https://github.com/ndonfris/fish-lsp) adds completion, hover docs and diagnostics.<br>
  It's a Node.js tool that isn't in the official repos; highlighting and formatting work without it.
- Flutter: the SDK from fvm.
- Theme: kosm's Neovim app writes its colors and plugin to `~/.local/share/nvim/site`, outside this repo.<br>
  Without kosm it's Neovim's default colorscheme.
- A [Nerd Font](https://www.nerdfonts.com).<br>
  Without one, set `vim.g.have_nerd_font = false` in `lua/config/options.lua`.
- Completion docs open with `Ctrl+Enter`, which most terminals don't pass through.<br>
  Ghostty needs this (it conflicts with many common binds, such as ones in lazygit):
```
keybind = ctrl+enter=unbind
```

## Keymaps

Leader is `Space`.<br>
Press a group key and wait for which-key to list the rest, or search them all with `<leader>sk`.<br>
Built-in Neovim keys are marked *(nvim)*.

| Editing | |
|---|---|
| `<leader>j` | Jump anywhere: type a spot's first chars, then its label (flash) |
| `gsa` `gsd` `gsr` | Add / delete / replace surrounding |
| `Alt+hjkl` | Move line or selection |
| `gcc`, `gc` | Comment *(nvim)* |
| `ii` `ai`, `[i` `]i` | Indent scope as a text object, jump to its edges |
| `]]` `[[` | Next / previous use of the symbol |
| `Ctrl+s` | While searching with `/`: toggle flash labels on the matches |
| `<leader>f` | Format |
| `za` `zR` `zM` | Toggle fold / open all / close all *(nvim)* |

| Completion (insert) | |
|---|---|
| `Ctrl+j` / `Ctrl+k` | Open menu, move down / up |
| `Enter`, `Ctrl+y` | Accept selection |
| `Tab` `Shift+Tab` | Next / previous item or snippet field |
| `Ctrl+e`, `Ctrl+Enter` | Close / toggle docs |
| `[[`, a letter, then `Ctrl+j` | Link to a note; the menu stays open through spaces in its name |
| `:sob` then `Ctrl+j` | Emoji (inserts 😭) in Markdown, commit messages and text |

| LSP | |
|---|---|
| `gd` `gD` | Definition / declaration |
| `grr` `gri` `grt` | References / implementations / type definition |
| `gO` `gW` | Symbols in file / workspace |
| `K`, `Ctrl+s` | Hover / signature help in insert *(nvim)* |
| `grn` `gra` | Rename / code action *(nvim)* |
| `]d` `[d`, `<leader>q` | Next / previous diagnostic *(nvim)*, diagnostics to loclist |

| Search `<leader>s` | |
|---|---|
| `<leader><leader>` `<leader>/` | Buffers / lines in buffer |
| `sf` `sg` `sw` `s.` | Files / grep / word under cursor / recent files |
| `sh` `sk` `sc` `sd` | Help / keymaps / commands / diagnostics |
| `st` `sn` `sr` `ss` | Themes (live preview) / config files / resume / all pickers |
| `sR` `sF` | Search and replace in project / file (grug-far) |

| Files and windows | |
|---|---|
| `<leader>ee` `ew` `eR` | Yazi at file / in cwd / resume |
| `<leader>er` `em` | Rename file / move it to a folder |
| `Ctrl+hjkl`, `Ctrl+w HJKL` | Focus window / move window *(nvim)* |
| `<leader>\|` `<leader>-` | Split vertically / horizontally |
| `<leader>z` `<leader>Z` | Zen mode / zoom window |
| `gC`, `<leader>n` | Jump to pinned context / notification history |

| Git `<leader>g` | |
|---|---|
| `gg` | Lazygit |
| `gd` `gc` | Changes and conflicts / diff commits (`Tab` marks two) |
| `gh` `gH` | History of file (or selected lines) / repo |
| `gb` `go` | Blame at cursor / inline diff overlay |
| `gB` `gY` | Open on remote / copy its URL |
| `]h` `[h`, `gh` `gH` | Next / previous hunk, apply / reset hunk (no leader) |

| Notes `<leader>o` | |
|---|---|
| `on` `ot` | New note / new TODO (takes over open tasks) |
| `od`, `]t` `[t` | Latest TODO, next / previous TODO |
| `oo` `os` | Find / search notes |
| `ob` `ol` `og` | Backlinks / links / tags |
| `op` `oN` `oT` | Paste image / new note from a template you pick / insert template |
| `Enter` | In notes: follow link or toggle checkbox |

| Bible `<leader>b` | |
|---|---|
| `bg` `bb` `bs` | Go to verse (`exo 3:14`, `exo i am who`) / books / search text |
| `bl`, `bp` `bP` | Reading language, parallel translation split / its language |
| `bx`, `bX` `bR` | Show cross-references under verses, of this verse / sets shown |
| `bn` | Normalize references in note (or selection) |
| `K` `gd` `gy` `grr` | On a reference or verse: every translation / open / yank quote / notes citing it (no leader) |
| `Alt+l` `Alt+h` | In Bible pickers: next / previous language |

| Debug `<leader>d` | |
|---|---|
| `F5` `F10` `F11` `F12` | Start or continue / step over / into / out |
| `db` `dB` `dC` | Breakpoint / conditional breakpoint / run to cursor |
| `dw` `dh` `dv` | Watch / value under cursor / toggle debug view |
| `dl` `dt` | Rerun last / stop |

| Toggles `<leader>t` | |
|---|---|
| `tg` `td` `tf` | Ghost text (off by default) / completion docs / format on save |
| `th` `tx` `tc` | Inlay hints / diagnostics / pinned context |
| `tw` `ts` `ti` `tS` | Wrap / spelling / indent guides / smooth scroll |
| `tm` `tp` | Markdown rendering / Typst preview |
| `<leader>i2` `i4` `i8` `it` | Indent width, tabs ↔ spaces (`ig` guess, `ir` retab) |

## Bible

The Bible lives in the vault as Markdown, one file per book and language (sr-Cyrl, sr-Latn, ru, el, en), built by a separate importer.
Every language uses the printed Russian Synodal numbering, so `Jn 3:16` is the same verse in all of them.
The plugin finds the Bible by its `books.json`, anywhere in the vault (or git repo) of the file you're in; `vim.g.bible_root` points it at one directly.
References, their keys and completion work only in a vault or repo that has a Bible. The pickers and `:Bible` work from anywhere, with the last Bible used.

**Citing in notes**, either way works in Neovim:

```markdown
Jn 3:16, Јн 3, 16, Ин. 3:16-18, 1 Cor 13:4-7; 14:1, Ps 50     plain text, any language's names
Jn 1:1 (el)                                                   pinned to a language
[[56 John#^3-16|Jn 3:16]]                                     a link to the verse
[[56 John#^3-16|Jn 3:16-18]]  [[56 John#3|Jn 3]]              a range (opens at 3:16), a chapter
```

- Links also work in the Obsidian app and show in its graph. Each verse line ends in a block id (`^3-16`), hidden in both.
  Plain-text references work only in Neovim.
- In `[[`, type `Jn 3:` and pick a verse to insert its link, or type a range (`[[Jn 3:16-18`) or chapter (`[[Jn 3`).
  Outside links, `Jn 3:` completes verse numbers. Books shared by name across languages (`38 Amos`) are linked by their path.
- On a reference: `K` shows the verse in every translation with its cross-references, `gd`/`Enter` opens it in the
  reading language (`Ctrl+w Enter` in a split), `gy` yanks it as a quote, `grr` lists the notes citing it.
  In the Bible itself they work on the verse under the cursor.
- `Jn 3:16a` (half a verse) opens the whole verse. Lettered verses that exist in the text (`Est 1:1a`) open exactly.

**Reading**: cross-references and footnotes are hidden like in a printed Bible. `K` shows them for one verse, `<leader>bx` under every verse.
The parallel split (`<leader>bp`) follows the verse you're reading in a second language.
Cross-references come from the Serbian and English editions, and optionally OpenBible.info (`<leader>bR`).

`:Bible jn 3:16` opens a reference; `:Bible lang|follow|search|xrefs|normalize` do what the keys do.

## Plugins

- [lazy.nvim](https://github.com/folke/lazy.nvim): plugin manager
- [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig), [lazydev.nvim](https://github.com/folke/lazydev.nvim): language server configs, Neovim Lua API
- [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter), [nvim-treesitter-context](https://github.com/nvim-treesitter/nvim-treesitter-context): parsers, pinned context
- [blink.cmp](https://github.com/saghen/blink.cmp), [friendly-snippets](https://github.com/rafamadriz/friendly-snippets), [blink-emoji.nvim](https://github.com/moyiz/blink-emoji.nvim): completion, snippets, emoji
- [conform.nvim](https://github.com/stevearc/conform.nvim): formatting
- [mini.nvim](https://github.com/nvim-mini/mini.nvim): statusline, icons, pairs, surround, text objects, align, move, highlights, git and diff signs
- [snacks.nvim](https://github.com/nnra6864/snacks.nvim) (fork of [folke/snacks.nvim](https://github.com/folke/snacks.nvim) with tuios image support and Markdown indent scope that follows list items): picker, notifications, indent guides, images, lazygit, zen, smooth scroll, toggles
- [which-key.nvim](https://github.com/folke/which-key.nvim): keymap hints
- [flash.nvim](https://github.com/folke/flash.nvim): jump motions
- [guess-indent.nvim](https://github.com/NMAC427/guess-indent.nvim): indent detection
- [keep-split-ratio.nvim](https://github.com/adlrwbr/keep-split-ratio.nvim): splits keep their ratio on resize
- [vim-abolish](https://github.com/tpope/vim-abolish): case-aware substitute and case conversion
- [yazi.nvim](https://github.com/mikavilpas/yazi.nvim): file manager
- [codediff.nvim](https://github.com/esmuellert/codediff.nvim): diffs, history, conflict resolution
- [grug-far.nvim](https://github.com/MagicDuck/grug-far.nvim): search and replace
- [nvim-dap](https://github.com/mfussenegger/nvim-dap), [nvim-dap-view](https://github.com/igorlfs/nvim-dap-view), [nvim-dap-python](https://github.com/mfussenegger/nvim-dap-python): debugging
- [flutter-tools.nvim](https://github.com/nvim-flutter/flutter-tools.nvim): Flutter and Dart
- [typst-preview.nvim](https://github.com/chomosuke/typst-preview.nvim): Typst live preview
- [render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim): Markdown rendering
- [obsidian.nvim](https://github.com/obsidian-nvim/obsidian.nvim): Obsidian vaults
- [plenary.nvim](https://github.com/nvim-lua/plenary.nvim): library used by flutter-tools and yazi.nvim

# ☦

```
   Ὤ
 Ὁ   Ν
Ι̅Ϲ̅ │ Χ̅Ϲ̅
───┼───
ΝΙ │ ΚΑ
   ☦
```

Εἰς δόξαν τοῦ Θεοῦ<br>
*To the glory of God*

Τῇ Ὑπεραγίᾳ Θεοτόκῳ δόξα<br>
*Glory to the Most Holy Theotokos*

Δόξα τῷ Θεῷ πάντων ἕνεκεν<br>
*Glory to God for all things*

ΑΜΗΝ

☦
