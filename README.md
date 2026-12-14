# Neovim in CC:Tweaked

A full modal editor for Minecraft, with plugins, live sync, git, and in-game execution.

## How to use
- Open in Terminal `nvim` or `nvim FILE_NAME`
- Finder:

Press `Ctrl-p or F1`

Type: `nvl -> nvim.lua, rc -> .nvimrc`

`Enter to open, Esc to cancel` 

- Autocomplete:

just type something and then press `Enter`

use `Ctrl-n / Ctrl-p`  to move through suggestions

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
###### ip is for git and livesync

## Install (PC)
```bash
# Clone your own repo to get bridge.py
git clone https://github.com/Silberstern012/CC-NeoVim.git
cd YOUR_REPO/pc

# Or just download bridge.py directly:
wget https://raw.githubusercontent.com/Silberstern012/CC-NeoVim/main/pc/bridge.py

mkdir ~/sync
cp bridge.py ~/sync/
cd ~/sync
pip install websockets
python bridge.py
```

## Update
```bash
nvim-update
```
or
```bash
nvim-update NEW_IP
```
## Uninstall
```bash
nvim-uninstall
```
