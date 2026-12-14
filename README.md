# CC-NeoVim

CC-NeoVim is a small, modal, Neovim-inspired text editor written in Lua for
[CC:Tweaked](https://tweaked.cc/) computers in Minecraft. It is intended for
writing and running Lua programs in-game while retaining a familiar Vim-style
workflow.

The repository is self-contained: `nvim.lua` is the editor, `plugins/` holds
optional in-game extensions, and `pc/` contains an optional Python bridge plus
a Neovim module for synchronising files with a PC.

## Features

- NORMAL, INSERT, VISUAL, COMMAND, and SEARCH modes.
- Motions and editing: `h j k l w b 0 $ gg G`, `i a A o O x dd yy p u v`.
- Vertical and horizontal splits, loaded buffers, and a fuzzy file finder.
- Horizontal scrolling keeps the cursor and long lines visible in narrow
  terminals.
- The status bar shows the current mode, and file commands provide completion
  for paths such as `:e nvim` or `:vsplit programs/`.
- Lua and CC:Tweaked API completion, syntax colouring, and configurable themes.
- `.nvimrc` support for line numbers, relative numbers, tab width, colours,
  and normal/insert/visual mappings.
- Optional LiveSync, Git, and in-game program execution plugins.

This is inspired by Neovim, not a full desktop Neovim replacement. It runs
within CC:Tweaked's terminal, filesystem, HTTP, multishell, and event APIs.

## Requirements

In Minecraft, use a CC:Tweaked computer with a writable filesystem. HTTP must
be enabled for the installer, Git, and LiveSync. `multishell` support is needed
for the `:ComputerRun` tab/split commands.

On the PC, the optional bridge needs Python 3.8+ and the `websockets` package.
Git is required for Git commands, and Neovim is required for the PC-side
LiveSync module.

## Install in-game

```text
wget run https://raw.githubusercontent.com/Silberstern012/CC-NeoVim/main/install.lua YOUR_PC_IP
```

Replace `YOUR_PC_IP` with the PC's LAN address. If omitted, the installer asks
interactively. Press Enter to skip it and configure the bridge later.

Then start the editor:

```text
nvim test.lua
```

Running `nvim` without a filename opens an empty buffer. From inside the
editor, commands such as `:e `, `:w `, `:split `, and `:vsplit ` offer
completion for files in the current directory and its subdirectories; use
`Tab` or `Ctrl-N`/`Ctrl-P` to choose a path. Shell completion before `nvim`
starts depends on the CC:Tweaked shell and is not controlled by the editor.

The installer downloads the editor, `.nvimrc`, plugins, and a local README.
Existing files are backed up as `.bak` before replacement.

## Run the PC bridge

```bash
git clone https://github.com/Silberstern012/CC-NeoVim.git
cd CC-NeoVim
python3 -m pip install websockets
mkdir -p sync
python3 pc/bridge.py
```

The default sync directory is `./sync`, relative to the directory where the
bridge starts. Set another location with:

```bash
CC_NEOVIM_SYNC_DIR="$HOME/my-computercraft-project" python3 pc/bridge.py
```

Ports are `8765` WebSocket for LiveSync and `8766` HTTP for PC pushes and Git.
The bridge has no authentication or TLS, so keep it on a trusted LAN and do
not expose those ports to the public internet.

## PC Neovim setup

```bash
mkdir -p ~/.config/nvim/lua
cp pc/livesync.lua ~/.config/nvim/lua/livesync.lua
```

Add this to `init.lua`:

```lua
require("livesync").setup()
```

The PC module only synchronises files physically inside the bridge sync
directory. It debounces local changes, polls for external changes, and keeps an
incoming version pending instead of overwriting a modified PC buffer. Review
the conflict, then run `:SyncAccept` when the incoming text should win.

## Editor commands

Press `:` to enter COMMAND mode.

| Command | Action |
| --- | --- |
| `:w [file]` | Save, optionally changing the filename. |
| `:q`, `:q!` | Quit/close, with or without unsaved-change protection. |
| `:wq`, `:x` | Save and quit/close. |
| `:e file` | Open or reload a file. |
| `:set number` / `nonumber` | Toggle line numbers. |
| `:set relativenumber` | Enable relative line numbers. |
| `:set tabstop=4` | Set spaces inserted by Tab. |
| `:set colorscheme nord` | Select `default`, `dracula`, `gruvbox`, `nord`, or `tokyonight`. |
| `:vsplit [file]`, `:split [file]` | Create a split. |
| `:only` | Close other splits. |
| `:ls`, `:bnext` | List/switch loaded buffers. |
| `:find`, `:help` | Open the finder or in-editor help. |

Default `.nvimrc` mappings include `<leader>w` save, `<leader>q` quit,
`H`/`L` line start/end, `J`/`K` five-line movement, and INSERT-mode `jj` to
return to NORMAL. `Ctrl-C` also returns from INSERT or VISUAL mode when Escape
is inconvenient. The leader is Space.

## Optional plugin commands

```text
:SyncStart ws://PC_IP:8765    :SyncStop    :SyncPush    :SyncAccept
:GitStatus :GitDiff [file]    :GitAdd [file]    :GitAddAll
:GitCommit "message"          :GitPush      :GitPull
:GitLog                        :GitBranch    :GitCheckout branch
:GitInit                       :GitSetBridge http://PC_IP:8766
:ComputerRun [args]           :ComputerRunSplit [args]
:ComputerRunHere [args]       :ComputerStop  :ComputerRestart [args]
:GlassShow                     :GlassHide     :GlassToggle
```

The installer stores bridge URLs in `/.gitbridge` and `/.livesync` when an IP
is supplied. `:GitSetBridge` updates the Git URL at runtime.

## Update and uninstall

```text
nvim-update
nvim-update NEW_PC_IP
nvim-uninstall
```

Uninstall removes the known editor/plugin files individually and the generated
bridge configuration. It does not remove unrelated files in `plugins/`.
Installation backups ending in `.bak` are retained for manual recovery.

## Troubleshooting

- HTTP disabled: enable HTTP in CC:Tweaked's configuration and restart the
  game/server.
- “No bridge”: start `pc/bridge.py`, verify the LAN IP, and allow TCP 8765 and
  8766 through the PC firewall. Override stale URLs with `:GitSetBridge` and
  `:SyncStart`.
- No PC sync: open a file inside `CC_NEOVIM_SYNC_DIR`; similarly named paths
  elsewhere are not eligible.
- Missing command: confirm its Lua file exists in `plugins/` and restart
  `nvim`. Plugin startup errors are printed during loading.
- Git failure: run `git status` from the sync directory and initialise it with
  `:GitInit` or `git init`.

## Repository layout

```text
nvim.lua                 Main CC:Tweaked editor
install.lua              In-game downloader and helper generator
.nvimrc                  Example configuration
plugins/                 In-game plugins and plugin API documentation
pc/bridge.py             WebSocket/HTTP bridge and Git adapter
pc/livesync.lua          PC Neovim LiveSync module
```

## Validation

The editor needs CC:Tweaked APIs for behavioural tests, but local syntax checks
are still useful:

```bash
luac -p nvim.lua install.lua plugins/*.lua pc/livesync.lua
python3 -m py_compile pc/bridge.py
git diff --check
```

For full testing, use a test CC computer and a PC Neovim instance on a private
LAN. No license file is currently included; add one before redistributing.
