# Neovim in CC:Tweaked

A full modal editor for Minecraft, with plugins, live sync, git, and in-game execution.

## Features
- Modes: NORMAL / INSERT / VISUAL / COMMAND / SEARCH
- Motions: `h j k l w b 0 $ gg G`, `H L` (config), `J K` (5 lines)
- Editing: `i a A o O x dd yy p u v`
- Commands: `:w :q :wq :q! :e :set :help`
- Config: `~/.nvimrc` - `set`, `map`, `imap`, `vmap`, `colorscheme`
- Autocomplete: Tab / Enter, Ctrl-n/p, Lua + CC:Tweaked API
- Finder: `Ctrl-p` / `F1` - fuzzy, with preview
- Splits: `:vsplit :split :only :ls :bnext`, `Ctrl-w h/j/k/l/q`
- Plugins: `/plugins/*.lua`
- LiveSync: `:SyncStart ws://PC_IP:8765`
- Git: `:GitStatus :GitCommit :GitPush ...` via bridge
- Run: `:ComputerRun :ComputerRunSplit :ComputerRunHere :ComputerStop :ComputerRestart`

## Install (in-game)
```bash
wget run https://raw.githubusercontent.com/Silberstern012/CC-NeoVim/main/install.lua YOUR_IP
```
or input your ip in the promt

## Install (PC)
```bash
pip install websockets
mkdir ~/sync && cd ~/sync && git init
python pc/bridge.py
# Neovim: copy pc/livesync.lua to ~/.config/nvim/lua/livesync.lua
# Add require("livesync").setup() to init.lua
