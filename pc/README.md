# PC bridge and Neovim integration

This directory is the optional desktop half of CC-NeoVim. The in-game editor
works without it, but LiveSync and the in-game Git commands use the bridge.

## Components

`bridge.py` runs two servers:

| Port | Protocol | Purpose |
| --- | --- | --- |
| `8765` | WebSocket | CC:Tweaked LiveSync clients and update broadcasts. |
| `8766` | HTTP POST | PC pushes and Git operations. |

The default sync directory is `./sync`, resolved from the directory where the
bridge starts. Override it with `CC_NEOVIM_SYNC_DIR`:

```bash
CC_NEOVIM_SYNC_DIR="$HOME/projects/computercraft" python3 pc/bridge.py
```

Incoming file names are restricted to paths inside that directory; absolute
paths and parent-directory traversal are rejected.

`livesync.lua` is a PC Neovim module. Install and enable it with:

```bash
mkdir -p ~/.config/nvim/lua
cp pc/livesync.lua ~/.config/nvim/lua/livesync.lua
```

```lua
require("livesync").setup()
```

The module sends local changes after a debounce and polls for files changed by
CC:Tweaked. It does not overwrite a modified PC buffer automatically; review
the incoming version and run `:SyncAccept` when it should replace the buffer.

## Install and start

```bash
python3 -m pip install websockets
mkdir -p sync
python3 pc/bridge.py
```

The bridge prints the absolute sync directory. It listens on all interfaces,
so allow TCP 8765 and 8766 only from the Minecraft machine on a trusted LAN.
There is no authentication or TLS; never forward these ports to the public
internet.

## HTTP API

All endpoints accept JSON with `Content-Type: application/json` and return a
JSON object containing `success` and, where useful, `output`.

`POST /` or `POST /push` writes and broadcasts an update:

```json
{"file":"programs/main.lua","content":"print('hello')","from":"pc"}
```

Git endpoints run with the sync directory as the working directory:

- `POST /git/status` — branch, ahead/behind, staged, modified, and untracked.
- `POST /git/diff` with `{ "file": "path.lua" }`.
- `POST /git/add` with `{ "file": "path.lua" }`; use `"."` for all files.
- `POST /git/commit` with `{ "message": "description" }`.
- `POST /git/push` and `POST /git/pull`.
- `POST /git/log` with optional `{ "n": 10 }`.
- `POST /git/branch`.
- `POST /git/checkout` with `{ "branch": "branch-name" }`.
- `POST /git/init`.

Git subprocesses have a 30-second timeout. Configure credentials and remotes
on the PC; the bridge does not manage authentication.

## WebSocket messages

Updates use this shape:

```json
{"type":"update","file":"program.lua","content":"print('hello')","from":"cc"}
```

The bridge writes the update and broadcasts it to all other WebSocket clients,
excluding the sender to avoid an immediate echo.

## Troubleshooting

- Missing `websockets`: run `python3 -m pip install websockets`.
- Connection refused: start the bridge, verify the LAN IP, and check the
  firewall for ports 8765 and 8766.
- Git failure: run `git status` from the sync directory and initialise it with
  `git init` or the in-game `:GitInit` command.
- No PC sync: the current buffer must be physically inside
  `CC_NEOVIM_SYNC_DIR`.
- Conflict warning: inspect both versions and use `:SyncAccept` only when the
  incoming text should win.

## Local smoke checks

```bash
python3 -m py_compile pc/bridge.py
luac -p pc/livesync.lua
```

Complete testing still requires a test CC computer and a PC Neovim instance.
