# CC-NeoVim plugins

Each Lua file in this directory is loaded by `nvim.lua` at startup. A plugin
returns a factory function, receives the editor API, and returns a table of
optional event hooks.

## Included plugins

### `hello.lua`

Small example that registers `:hello` and displays a notification. It is the
best starting point for writing a custom command.

### `livesync.lua`

Connects the current in-game buffer to the PC bridge over WebSockets:

```text
:SyncStart [ws://host:8765]
:SyncStop
:SyncPush
:SyncAccept
```

The plugin sends the filename and text as JSON and warns when both sides have
changed since the last known update instead of silently overwriting text.

### `git.lua`

Runs Git on the PC through the bridge:

```text
:GitStatus       :GitDiff [file]       :GitAdd [file]
:GitAddAll       :GitCommit "message"  :GitPush
:GitPull         :GitLog               :GitBranch
:GitCheckout branch                    :GitInit
:GitSetBridge http://host:8766
```

The bridge must be running, and the sync directory must be a Git repository
for repository operations to succeed.

### `computerrun.lua`

Executes the current file on the CC computer:

```text
:ComputerRun [args]       :ComputerRunSplit [args]
:ComputerRunHere [args]   :ComputerStop
:ComputerRestart [args]
```

These commands execute code, so only run files you trust. Multishell support
is needed for the tab-based command.

## Plugin API

```lua
api.getBuffer()               -- current text as one string
api.setBuffer(text)           -- replace current text
api.getFilename()             -- current filename or nil
api.notify(message)           -- set the editor status message
api.registerCommand(name, fn) -- add :name; fn receives its argument string
```

Example:

```lua
return function(api)
  api.registerCommand("hello", function(argument)
    api.notify("Hello " .. argument)
  end)

  return {
    onSave = function(api, filename) end,
    onChange = function(api, filename) end,
    onTick = function(api) end,
    handleEvent = function(api, event, p1, p2, p3) end,
  }
end
```

`onTick` runs approximately twice per second. `handleEvent` receives raw
CC:Tweaked events, which is useful for WebSocket events. Hooks are protected
from crashing the editor, but blocking or repeatedly failing hooks can still
make the interface unpleasant to use.

## Loading rules

The editor checks `plugins/` beside the installation and falls back to
`/plugins` for root-based installs. Every `.lua` file there is loaded, so keep
unfinished experiments elsewhere or rename them so they do not activate.
