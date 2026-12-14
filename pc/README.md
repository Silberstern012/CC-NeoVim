
# PC Bridge + Neovim Plugin

## bridge.py
Relays files between CC Neovim and PC Neovim, and runs git on PC.

Ports:
- `8765` WebSocket - CC connects here
- `8766` HTTP - PC Neovim plugin + Git endpoints

Endpoints:
- `POST /` - LiveSync push `{file, content, from}`
- `POST /git/status|diff|add|commit|push|pull|log|branch|checkout|init`

Run:
```bash
pip install websockets
python bridge.py# NeoVim Computercraft Bridge
> Syncs your ~/sync folder with the computercraft folder
# Setup
```bash
pip install websockets
mkdir ~/sync
cd ~/sync
git init
python /path/to/bridge.py
```
