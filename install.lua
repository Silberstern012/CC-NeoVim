-- install.lua - One-command installer for Neovim in CC:Tweaked
-- In-game: wget run https://raw.githubusercontent.com/YOUR_USERNAME/YOUR_REPO/main/install.lua
-- Or:      wget run https://raw.githubusercontent.com/YOUR_USERNAME/YOUR_REPO/main/install.lua <PC_IP>
-- Example: wget run https://raw.githubusercontent.com/YOUR_USERNAME/YOUR_REPO/main/install.lua 192.168.1.50

local args = {...}
local BRANCH = "main"
local REPO = "Silberstern012/CC-NeoVim"
local BASE = "https://raw.githubusercontent.com/" .. REPO .. "/" .. BRANCH .. "/"

local pcIP = args[1]

-- Colors
local function say(text, color)
  term.setTextColor(color or colors.white)
  print(text)
  term.setTextColor(colors.white)
end

local function download(url, dest, replacements)
  say("  Downloading " .. dest, colors.lightGray)
  local res, err = http.get(url)
  if not res then
    say("  FAILED: " .. dest .. " - " .. tostring(err), colors.red)
    return false
  end
  local content = res.readAll()
  res.close()

  -- Replace placeholders like {{PC_IP}} with real IP
  if replacements then
    for k, v in pairs(replacements) do
      content = content:gsub(k, v)
    end
  end

  -- Make parent dir
  local dir = fs.getDir(dest)
  if dir ~= "" and not fs.exists(dir) then
    fs.makeDir(dir)
  end

  local f = fs.open(dest, "w")
  f.write(content)
  f.close()
  return true
end

-- ===== Banner =====
term.clear()
term.setCursorPos(1, 1)
term.setBackgroundColor(colors.black)
term.setTextColor(colors.magenta)
print("+------------------------------------------+")
print("|          CC-NeoVim - Installer           |")
print("|       A modal editor for CC:Tweaked      |")
print("+------------------------------------------+")
term.setTextColor(colors.white)
print(" ")

if not http then
  say("ERROR: http API not enabled!", colors.red)
  say("Enable http.enabled = true in computercraft-common.toml", colors.yellow)
  say("and restart Minecraft / server.", colors.yellow)
  return
end

-- ===== Ask for PC IP if not given =====
if not pcIP or pcIP == "" then
  say("What is your PC's LAN IP? (for LiveSync + Git)", colors.yellow)
  say("Find it with: ipconfig (Win) / ip a (Linux/Mac)", colors.gray)
  say("Example: 192.168.1.50", colors.gray)
  say("Press Enter to skip (you can set it later with :GitSetBridge)", colors.gray)
  write("> ")
  pcIP = read()
  pcIP = pcIP:gsub("%s+", "")
end

local replacements = {}
if pcIP ~= "" then
  replacements["{{PC_IP}}"] = pcIP
  replacements["YOUR_PC_IP"] = pcIP
  replacements["192%.168%.1%.50"] = pcIP -- also replace example IP in git.lua
  say("Using PC IP: " .. pcIP, colors.green)
else
  replacements["{{PC_IP}}"] = "192.168.1.50"
  say("Skipping PC IP - using placeholder 192.168.1.50", colors.yellow)
  say("Run :GitSetBridge http://YOUR_IP:8766 in-game to fix it.", colors.gray)
end
print("")

-- ===== Files to install =====
local FILES = {
  -- { github path, local dest }
  { "nvim.lua", "nvim" }, -- main editor, installed as `nvim` command
  { "nvim.lua", "nvim.lua" }, -- also keep a copy
  { ".nvimrc", ".nvimrc" },
  { "plugins/hello.lua", "plugins/hello.lua" },
  { "plugins/livesync.lua", "plugins/livesync.lua" },
  { "plugins/git.lua", "plugins/git.lua" },
  { "plugins/computerrun.lua", "plugins/computerrun.lua" },
  { "README.md", "nvim_README.md" },
}

say("Installing CC-NeoVim files", colors.cyan)
say("------------------------------------------", colors.gray)
local okCount = 0
for _, entry in ipairs(FILES) do
  local ghPath, dest = entry[1], entry[2]
  -- Backup existing file
  if fs.exists(dest) then
    local backup = dest .. ".bak"
    if fs.exists(backup) then fs.delete(backup) end
    fs.copy(dest, backup)
    say("  Backed up " .. dest .. " -> " .. backup, colors.gray)
  end
  if download(BASE .. ghPath, dest, replacements) then
    okCount = okCount + 1
  end
end

-- Save bridge IP for plugins
if pcIP ~= "" then
  local f = fs.open("/.gitbridge", "w")
  f.write("http://" .. pcIP .. ":8766")
  f.close()
  local f2 = fs.open("/.livesync", "w")
  f2.write("ws://" .. pcIP .. ":8765")
  f2.close()
end

print("")
say("------------------------------------------", colors.gray)
say("Installed " .. okCount .. "/" .. #FILES .. " files", colors.green)
print("")
say("Ready to use", colors.cyan)
say("------------------------------------------", colors.gray)
say("  nvim test.lua", colors.yellow)
say("  :help", colors.yellow)
say("  Ctrl-p  - finder", colors.yellow)
say("  :ComputerRun", colors.yellow)
if pcIP ~= "" then
  say("  :SyncStart ws://" .. pcIP .. ":8765", colors.yellow)
  say("  :GitStatus", colors.yellow)
  print("")
  say("On your PC, run:", colors.cyan)
  say("  python bridge.py  (in ~/sync)", colors.white)
else
  say("  :GitSetBridge http://YOUR_IP:8766", colors.yellow)
  say("  :SyncStart ws://YOUR_IP:8765", colors.yellow)
end
print("")
say("------------------------------------------", colors.gray)
say("Update later with: nvim-update", colors.gray)
say("Uninstall with: nvim-uninstall", colors.gray)

-- ===== Install helper commands =====
-- nvim-update: re-run installer
local upd = fs.open("nvim-update", "w")
upd.writeLine("-- Auto-generated by install.lua")
upd.writeLine('shell.run("wget", "run", "' .. BASE .. 'install.lua", "' .. (pcIP or "") .. '")')
upd.close()

-- nvim-uninstall
local un = fs.open("nvim-uninstall", "w")
un.writeLine("-- Auto-generated by install.lua")
un.writeLine('if fs.exists("nvim") then fs.delete("nvim") end')
un.writeLine('if fs.exists("nvim.lua") then fs.delete("nvim.lua") end')
un.writeLine('if fs.exists(".nvimrc") then fs.delete(".nvimrc") end')
un.writeLine('for _,name in ipairs({"hello.lua","livesync.lua","git.lua","computerrun.lua"}) do if fs.exists(fs.combine("plugins",name)) then fs.delete(fs.combine("plugins",name)) end end')
un.writeLine('if fs.exists("nvim_README.md") then fs.delete("nvim_README.md") end')
un.writeLine('if fs.exists("/.gitbridge") then fs.delete("/.gitbridge") end')
un.writeLine('if fs.exists("/.livesync") then fs.delete("/.livesync") end')
un.writeLine('print("Neovim uninstalled.")')
un.close()

say("Created helpers: nvim-update, nvim-uninstall", colors.gray)
