-- nvim.lua - Full Neovim for CC:Tweaked
-- Features: modes, config, autocomplete, finder, splits, plugins, git, livesync, computerrun
-- Usage: nvim [file]

local args = {...}
local filename = args[1]
local lines = {""}
local cx, cy = 1, 1
local left = 0
local top = 1
local mode = "NORMAL"
local cmdline = ""
local search = ""
local visual = nil
local yank = {}
local undoStack = {}
local showNumber = true
local msg = "Neovim for CC:Tweaked -- :help | Ctrl-p finder | :ComputerRun"
local dirty = false
local W, H = term.getSize()

local KEYWORDS = {}
for _, w in ipairs({"local","function","end","if","then","else","elseif","for","while","do","return","true","false","nil","and","or","not","in","repeat","until","break"}) do KEYWORDS[w]=true end

-- ===== THEMES / CONFIG =====
local THEMES = {
  default = { bg=colors.black, fg=colors.white, number=colors.gray, cursorLineNum=colors.yellow, keyword=colors.magenta, string=colors.green, comment=colors.gray, statusBg=colors.gray, statusFg=colors.black, visualBg=colors.blue },
  dracula = { bg=colors.black, fg=colors.white, number=colors.purple, cursorLineNum=colors.pink, keyword=colors.pink, string=colors.yellow, comment=colors.gray, statusBg=colors.purple, statusFg=colors.white, visualBg=colors.purple },
  gruvbox = { bg=colors.black, fg=colors.lightGray, number=colors.orange, cursorLineNum=colors.yellow, keyword=colors.orange, string=colors.green, comment=colors.gray, statusBg=colors.orange, statusFg=colors.black, visualBg=colors.brown },
  nord = { bg=colors.black, fg=colors.lightBlue, number=colors.cyan, cursorLineNum=colors.white, keyword=colors.cyan, string=colors.lime, comment=colors.gray, statusBg=colors.lightBlue, statusFg=colors.black, visualBg=colors.blue },
  tokyonight = { bg=colors.black, fg=colors.white, number=colors.blue, cursorLineNum=colors.cyan, keyword=colors.blue, string=colors.green, comment=colors.gray, statusBg=colors.blue, statusFg=colors.white, visualBg=colors.blue },
}
local THEME = THEMES.default
local remaps = { n={}, i={}, v={} }
local leader = " "
local tabstop = 2
local relativeNumber = false
local insertBuffer = ""
local suppressNextChar = nil

local function applyTheme(name)
  if THEMES[name] then THEME = THEMES[name] msg = "colorscheme " .. name
  else msg = "E185: Cannot find color scheme '"..name.."'" end
end

local function loadConfig()
  local path = nil
  if fs.exists(fs.combine(shell.dir(), ".nvimrc")) then path = fs.combine(shell.dir(), ".nvimrc")
  elseif fs.exists("/.nvimrc") then path = "/.nvimrc" end
  if not path then return end
  local f = fs.open(path, "r")
  for rawLine in f.readAll():gmatch("[^\n]+") do
    local line = rawLine:gsub("^%s+",""):gsub("%s+$","")
    if line ~= "" and line:sub(1,1) ~= '"' then
      local opt, val = line:match("^set%s+([^=%s]+)=?(.*)$")
      if opt then
        if opt=="number" then showNumber=true elseif opt=="nonumber" then showNumber=false
        elseif opt=="relativenumber" then relativeNumber=true elseif opt=="norelativenumber" then relativeNumber=false
        elseif opt=="colorscheme" then applyTheme(val) elseif opt=="tabstop" then tabstop=tonumber(val) or 2 end
      end
      local modeName, lhs, rhs = line:match("^(%a*map)%s+(%S+)%s+(.+)$")
      if modeName and lhs and rhs then
        local m="n" if modeName=="imap" then m="i" elseif modeName=="vmap" then m="v" end
        lhs = lhs:gsub("<leader>", leader):gsub("<space>"," ")
        rhs = rhs:gsub("<leader>", leader)
        remaps[m][lhs]=rhs
      end
    end
  end
  f.close()
end

-- ===== BUFFERS / WINDOWS / SPLITS =====
local windows = {}
local activeWin = 1
local buffers = {}
local function getBuf() return windows[activeWin].buffer end
local function syncGlobalsFromBuf()
  local b=getBuf() lines=b.lines cx=b.cx cy=b.cy top=b.top left=b.left filename=b.filename dirty=b.dirty
end
local function syncBufFromGlobals()
  local b=getBuf() b.lines=lines b.cx=cx b.cy=cy b.top=top b.left=left b.filename=filename b.dirty=dirty
end
local function newBuffer(fname)
  local b={filename=fname, lines={""}, cx=1, cy=1, top=1, left=0, dirty=false}
  table.insert(buffers,b) return b
end
local function loadBuffer(b)
  if not b.filename then return end
  if not fs.exists(b.filename) then b.lines={""} return end
  local f=fs.open(b.filename,"r") local content=f.readAll() or "" f.close()
  b.lines={} for line in (content.."\n"):gmatch("(.-)\n") do table.insert(b.lines,line) end
  if #b.lines==0 then b.lines={""} end
end
local function saveBuffer(b)
  if not b.filename then msg="No file name -- use :w name" return end
  local f=fs.open(b.filename,"w") f.write(table.concat(b.lines,"\n")) f.close() b.dirty=false msg='"'..b.filename..'" written'
end
local function layoutWindows()
  local n=#windows
  if n==1 then windows[1].x,windows[1].y=1,1 windows[1].w,windows[1].h=W,H-2 return end
  local first=windows[1]
  if first.splitType=="vertical" then
    local w1=math.floor(W/n)
    for i,win in ipairs(windows) do win.x=(i-1)*w1+1 win.y=1 win.w=w1-1 win.h=H-2 if i==n then win.w=W-win.x+1 end end
  else
    local h1=math.floor((H-2)/n)
    for i,win in ipairs(windows) do win.x=1 win.y=(i-1)*h1+1 win.w=W win.h=h1-1 if i==n then win.h=(H-2)-win.y+1 end end
  end
end
local function createWindow(fname, splitType)
  syncBufFromGlobals()
  local b=newBuffer(fname) loadBuffer(b)
  local win={buffer=b, x=1,y=1,w=W,h=H-2, splitType=splitType or "vertical"}
  table.insert(windows,win) activeWin=#windows
  for _,w in ipairs(windows) do w.splitType=splitType or "vertical" end
  layoutWindows() syncGlobalsFromBuf()
  msg='"'..(fname or "[No Name]")..'" opened in new split'
end
local function closeWindow(idx)
  idx=idx or activeWin
  if #windows==1 then msg="E444: Cannot close last window" return "stay" end
  syncBufFromGlobals() table.remove(windows,idx)
  if activeWin>#windows then activeWin=#windows end
  layoutWindows() syncGlobalsFromBuf() return "stay"
end
local function focusWindow(dir)
  syncBufFromGlobals()
  if dir=="h" then activeWin=math.max(1,activeWin-1) elseif dir=="l" then activeWin=math.min(#windows,activeWin+1)
  elseif dir=="k" then activeWin=math.max(1,activeWin-1) elseif dir=="j" then activeWin=math.min(#windows,activeWin+1) end
  layoutWindows() syncGlobalsFromBuf()
  msg="Window "..activeWin.."/"..#windows.." - "..(filename or "[No Name]")
end

-- ===== PLUGIN SYSTEM =====
local PLUGIN_API = {}
local plugins = {}
local pluginDir = fs.combine(shell.dir(), "plugins")
if not fs.exists(pluginDir) and fs.exists("/plugins") then pluginDir = "/plugins" end
PLUGIN_API.getBuffer=function() syncBufFromGlobals() return table.concat(lines,"\n") end
PLUGIN_API.setBuffer=function(content)
  local nl={} for line in (content.."\n"):gmatch("(.-)\n") do table.insert(nl,line) end
  if #nl==0 then nl={""} end lines=nl cx,cy,top=1,1,1 dirty=true syncBufFromGlobals()
end
PLUGIN_API.getFilename=function() return filename end
PLUGIN_API.getMode=function() return mode end
PLUGIN_API.getCursor=function() return cx,cy end
PLUGIN_API.notify=function(t) msg=t end
PLUGIN_API.registerCommand=function(name,fn) PLUGIN_API._commands=PLUGIN_API._commands or {} PLUGIN_API._commands[name]=fn end
local function loadPlugins()
  if not fs.exists(pluginDir) then return end
  for _,file in ipairs(fs.list(pluginDir)) do
    if file:match("%.lua$") then
      local fn,err=loadfile(fs.combine(pluginDir,file))
      if fn then
        local ok,factory=pcall(fn)
        if ok and type(factory)=="function" then ok,factory=pcall(factory,PLUGIN_API) end
        local plugin=factory
        if ok and type(plugin)=="table" then
          plugin._name=file
          table.insert(plugins,plugin)
          if plugin.setup then pcall(plugin.setup,PLUGIN_API) end
        elseif not ok then
          print("Plugin error "..file..": "..tostring(plugin))
        end
      else print("Plugin error "..file..": "..tostring(err)) end
    end
  end
end
local function runPluginHook(hook,...) for _,p in ipairs(plugins) do if p[hook] then pcall(p[hook],PLUGIN_API,...) end end end

-- ===== CORE FILE OPS =====
local function snapshot()
  local copy={} for i,l in ipairs(lines) do copy[i]=l end
  table.insert(undoStack,{lines=copy,cx=cx,cy=cy}) if #undoStack>100 then table.remove(undoStack,1) end
end
local function loadFile()
  local b=getBuf()
  -- Keep the window's buffer metadata in sync with the filename shown to the user.
  -- Without this, :e and the finder appear to open a file but :w still writes the
  -- file that was previously active in the window.
  b.filename=filename
  loadBuffer(b)
  syncGlobalsFromBuf()
  if b.filename then msg='"'..b.filename..'" '..#b.lines.."L" end
end
local function saveFile() syncBufFromGlobals() saveBuffer(getBuf()) syncGlobalsFromBuf() runPluginHook("onSave",filename) end
local function clampCursor()
  cy=math.max(1,math.min(#lines,cy)) cx=math.max(1,math.min(#lines[cy]+1,cx))
  if cy<top then top=cy end if cy>=top+H-2 then top=cy-(H-3) end if top<1 then top=1 end
  local win=windows[activeWin]
  local numberWidth=showNumber and 6 or 0
  local contentWidth=math.max(1,win.w-numberWidth)
  if cx-left>contentWidth then left=cx-contentWidth end
  if cx-left<1 then left=cx-1 end
  if left<0 then left=0 end
end
local function deleteLine() snapshot() table.remove(lines,cy) if #lines==0 then lines={""} end cx=1 dirty=true end

-- ===== AUTOCOMPLETE =====
local completion={active=false,items={},index=1,prefix="",startCol=1}
local cmdCompletion={active=false,items={},index=1,prefix="",startCol=1}
local API={
  ["print"]="print(...)",["pairs"]="pairs(t)",["ipairs"]="ipairs(t)",["tostring"]="tostring(v)",["tonumber"]="tonumber(v)",["type"]="type(v)",["pcall"]="pcall(f, ...)",
  ["table.insert"]="table.insert(t, v)",["table.concat"]="table.concat(t, [sep])",["string.format"]="string.format(fmt, ...)",["string.sub"]="string.sub(s, i, [j])",["string.find"]="string.find(s, pattern)",["math.floor"]="math.floor(x)",["math.random"]="math.random([m, n])",
  ["term.write"]="term.write(text)",["term.clear"]="term.clear()",["term.setCursorPos"]="term.setCursorPos(x, y)",["term.getSize"]="term.getSize() -> w, h",["term.setTextColor"]="term.setTextColor(color)",["term.setBackgroundColor"]="term.setBackgroundColor(color)",["term.blit"]="term.blit(text, fg, bg)",
  ["fs.open"]="fs.open(path, mode) -> handle",["fs.exists"]="fs.exists(path) -> bool",["fs.list"]="fs.list(path) -> {names}",["fs.isDir"]="fs.isDir(path) -> bool",["fs.makeDir"]="fs.makeDir(path)",["fs.delete"]="fs.delete(path)",
  ["os.pullEvent"]="os.pullEvent([filter])",["os.clock"]="os.clock() -> number",["os.sleep"]="os.sleep(seconds)",["os.getComputerID"]="os.getComputerID()",
  ["shell.run"]="shell.run(cmd, ...)",["shell.dir"]="shell.dir() -> path",["rednet.send"]="rednet.send(id, msg, [proto])",["rednet.receive"]="rednet.receive([proto, timeout])",["rednet.open"]="rednet.open(side)",
  ["peripheral.wrap"]="peripheral.wrap(side)",["peripheral.call"]="peripheral.call(side, method, ...)",["peripheral.find"]="peripheral.find(type)",
  ["colors.white"]="colors.white",["colors.black"]="colors.black",["colors.red"]="colors.red",["colors.green"]="colors.green",["colors.blue"]="colors.blue",
  ["keys.getName"]="keys.getName(code) -> name",["textutils.serialise"]="textutils.serialise(t)",["paintutils.drawPixel"]="paintutils.drawPixel(x, y, [color])",
  ["window.create"]="window.create(parent, x, y, w, h)",["multishell.launch"]="multishell.launch(env, path, ...)",["multishell.getCurrent"]="multishell.getCurrent()",
  ["http.get"]="http.get(url, [headers])",["http.post"]="http.post(url, body, [headers])",["http.websocket"]="http.websocket(url)",["turtle.forward"]="turtle.forward()",["turtle.dig"]="turtle.dig()",["turtle.detect"]="turtle.detect()",
}
local function getWordBeforeCursor() local before=lines[cy]:sub(1,cx-1) local prefix=before:match("[%a_][%w_%.]*$") or "" return prefix, cx-#prefix end
local function collectCompletions(prefix)
  local seen,items={},{} local function add(word,detail,kind) if word:sub(1,#prefix)==prefix and word~=prefix and not seen[word] then seen[word]=true table.insert(items,{word=word,detail=detail or "",kind=kind or "?"}) end end
  for w,s in pairs(API) do add(w,s,"API") end
  for w in table.concat(lines,"\n"):gmatch("[%a_][%w_%.]*") do add(w,"buffer","BUF") end
  for w in pairs(KEYWORDS) do add(w,"keyword","KW") end
  table.sort(items,function(a,b) return a.word<b.word end) return items
end
local function openCompletion() local prefix,sc=getWordBeforeCursor() if #prefix<2 then completion.active=false return end local items=collectCompletions(prefix) if #items==0 then completion.active=false return end completion.active=true completion.items=items completion.index=1 completion.prefix=prefix completion.startCol=sc end
local function closeCompletion() completion.active=false completion.items={} end
local function acceptCompletion()
  if not completion.active or #completion.items==0 then return false end
  local item=completion.items[completion.index]
  lines[cy]=lines[cy]:sub(1,completion.startCol-1)..item.word..lines[cy]:sub(cx)
  cx=completion.startCol+#item.word dirty=true closeCompletion() msg=item.detail~="" and item.detail or ("Completed: "..item.word) return true
end

-- ===== FINDER (Telescope) =====
local finder={active=false,query="",files={},filtered={},index=1,scroll=1,ignore={"%.nfp$","%.dfp$","%.bimg$"}}
local function scanFiles(dir,out) out=out or {} local ok,list=pcall(fs.list,dir) if not ok then return out end for _,name in ipairs(list) do local path=fs.combine(dir,name) if fs.isDir(path) then if name~=".git" and path~="rom" then scanFiles(path,out) end else local skip=false for _,pat in ipairs(finder.ignore) do if path:match(pat) then skip=true break end end if not skip then table.insert(out,path) end end end return out end
local function fuzzyScore(query,str)
  if query=="" then return 100 end query=query:lower() str=str:lower() local qPos,sPos=1,1 local score=0 local consecutive=0 local lastMatch=-10
  while qPos<=#query and sPos<=#str do if query:sub(qPos,qPos)==str:sub(sPos,sPos) then local bonus=0 if sPos==1 then bonus=15 elseif str:sub(sPos-1,sPos-1)=="/" then bonus=12 elseif str:sub(sPos-1,sPos-1)=="." then bonus=8 end if sPos==lastMatch+1 then consecutive=consecutive+1 bonus=bonus+consecutive*5 else consecutive=0 end score=score+10+bonus lastMatch=sPos qPos=qPos+1 end sPos=sPos+1 end
  if qPos<=#query then return -1 end return score-#str*0.5
end
local function updateFinder()
  finder.filtered={} for _,path in ipairs(finder.files) do local score=fuzzyScore(finder.query,path) if score>=0 then table.insert(finder.filtered,{path=path,display=path,score=score}) end end
  table.sort(finder.filtered,function(a,b) return a.score>b.score end) finder.index=1 finder.scroll=1
end
local function openFinder() finder.active=true finder.query="" finder.files=scanFiles("/") local lf=scanFiles(shell.dir()) for _,f in ipairs(lf) do local found=false for _,e in ipairs(finder.files) do if e==f then found=true break end end if not found then table.insert(finder.files,1,f) end end updateFinder() msg="Telescope: type to search, Enter to open, Esc to cancel" end
local function closeFinder() finder.active=false finder.query="" finder.filtered={} end
local function openFinderFile(path) if not path then return end if dirty then saveFile() end filename=path loadFile() cy,cx,top,left=1,1,1,0 closeFinder() end
local function getFinderPreview(path) if not path or not fs.exists(path) then return {"-- no preview --"} end local f=fs.open(path,"r") if not f then return {"-- cannot read --"} end local c=f.readAll() or "" f.close() local p={} for line in (c.."\n"):gmatch("(.-)\n") do table.insert(p,line) if #p>=20 then break end end return p end
local function closeCommandCompletion() cmdCompletion.active=false cmdCompletion.items={} end
local function updateCommandCompletion()
  local command,prefix=cmdline:match("^(%S+)%s+(.*)$")
  local allowed={e=true,edit=true,w=true,write=true,split=true,sp=true,vsplit=true,vs=true}
  if not command or not allowed[command] then closeCommandCompletion() return end
  local items={} local seen={}
  for _,path in ipairs(scanFiles(shell.dir())) do
    local display=path local base=shell.dir()
    if base=="/" and display:sub(1,1)=="/" then display=display:sub(2)
    elseif base~="" and display:sub(1,#base+1)==base.."/" then display=display:sub(#base+2) end
    if display:lower():sub(1,#prefix:lower())==prefix:lower() and not seen[display] then
      seen[display]=true table.insert(items,display)
    end
  end
  table.sort(items)
  if #items==0 then closeCommandCompletion() return end
  cmdCompletion.active=true cmdCompletion.items=items cmdCompletion.index=1 cmdCompletion.prefix=prefix cmdCompletion.startCol=#cmdline-#prefix+1
end
local function acceptCommandCompletion()
  if not cmdCompletion.active or #cmdCompletion.items==0 then return false end
  local item=cmdCompletion.items[cmdCompletion.index]
  cmdline=cmdline:sub(1,cmdCompletion.startCol-1)..item..cmdline:sub(#cmdline+1)
  closeCommandCompletion()
  return true
end

-- ===== DRAW =====
local function draw()
  term.setBackgroundColor(THEME.bg) term.clear()
  for wi,win in ipairs(windows) do
    local isActive=(wi==activeWin) local b=win.buffer
    for row=0,win.h-1 do local ln=b.top+row if ln>#b.lines then break end term.setCursorPos(win.x,win.y+row) local isCL=(ln==b.cy and isActive)
      if showNumber then local num=ln if relativeNumber and ln~=b.cy then num=math.abs(ln-b.cy) end term.setTextColor(isCL and THEME.cursorLineNum or THEME.number) term.write(string.format("%4d ",num)) end
      local text=b.lines[ln] local contentWidth=math.max(1,win.w-(showNumber and 6 or 0)) local visible=text:sub((b.left or 0)+1,(b.left or 0)+contentWidth) local i=1 while i<=#visible do local word=visible:match("^%a[%w_]*",i) if word and KEYWORDS[word] then term.setTextColor(THEME.keyword) term.write(word) i=i+#word elseif visible:sub(i,i)=='"' or visible:sub(i,i)=="'" then term.setTextColor(THEME.string) local j=visible:find(visible:sub(i,i),i+1) or #visible term.write(visible:sub(i,j)) i=j+1 elseif visible:sub(i,i)=="-" and visible:sub(i+1,i+1)=="-" then term.setTextColor(THEME.comment) term.write(visible:sub(i)) break else term.setTextColor(THEME.fg) term.write(visible:sub(i,i)) i=i+1 end end
    end
    term.setCursorPos(win.x,win.y+win.h)
    if isActive then term.setBackgroundColor(THEME.statusBg) term.setTextColor(THEME.statusFg) else term.setBackgroundColor(colors.gray) term.setTextColor(colors.black) end
    local statusLeft=" "..(b.filename or "[No Name]")..(b.dirty and " [+]" or "") local right=" "..b.cy..":"..b.cx.." "
    term.write((statusLeft..string.rep(" ",math.max(0,win.w-#statusLeft-#right))..right):sub(1,win.w))
    if win.splitType=="vertical" and wi<#windows then for row=0,win.h do term.setCursorPos(win.x+win.w,win.y+row) term.setBackgroundColor(THEME.bg) term.setTextColor(colors.gray) term.write("|") end end
  end
  term.setBackgroundColor(colors.black) term.setCursorPos(1,H)
  local modeLabel=" "..mode.." "
  local statusText=mode=="COMMAND" and (":"..cmdline) or mode=="SEARCH" and ("/"..cmdline) or msg
  term.setTextColor(mode=="NORMAL" and colors.lightGray or colors.white)
  term.write((statusText..string.rep(" ",math.max(0,W-#statusText-#modeLabel))):sub(1,math.max(0,W-#modeLabel)))
  term.setCursorPos(math.max(1,W-#modeLabel+1),H) term.setTextColor(colors.cyan) term.write(modeLabel)
  local win=windows[activeWin]
  if mode=="COMMAND" or mode=="SEARCH" then term.setCursorPos(math.min(W,2+#cmdline),H)
  else term.setCursorPos(win.x+(showNumber and 6 or 1)+cx-(left or 0)-2, win.y+(cy-top)) end
  term.setCursorBlink(true)
  -- Autocomplete popup
  if completion.active and #completion.items>0 then
    local popupX=(showNumber and 6 or 1)+completion.startCol-1 local popupY=cy-top+2 if popupY>H-2 then popupY=cy-top end
    local maxShow=8 local first=math.max(1,completion.index-4) local last=math.min(#completion.items,first+maxShow-1)
    for i=first,last do local item=completion.items[i] local y=popupY+(i-first) if y>=1 and y<=H-1 then term.setCursorPos(popupX,y) if i==completion.index then term.setBackgroundColor(THEME.visualBg) term.setTextColor(THEME.statusFg) else term.setBackgroundColor(colors.gray) term.setTextColor(colors.black) end local t=(i==completion.index and "> " or "  ")..item.word.."  "..item.detail term.write((t..string.rep(" ",math.max(0,W-popupX-#t+1))):sub(1,W-popupX+1)) term.setBackgroundColor(THEME.bg) end end
  end
  if mode=="COMMAND" and cmdCompletion.active and #cmdCompletion.items>0 then
    local y=H-1 local maxShow=4 local first=math.max(1,cmdCompletion.index-1) local last=math.min(#cmdCompletion.items,first+maxShow-1)
    for i=first,last do
      term.setCursorPos(1,y-(i-first))
      if i==cmdCompletion.index then term.setBackgroundColor(THEME.visualBg) term.setTextColor(THEME.statusFg) else term.setBackgroundColor(colors.gray) term.setTextColor(colors.black) end
      local item=cmdCompletion.items[i] local label=(i==cmdCompletion.index and "> " or "  ")..item term.write((label..string.rep(" ",math.max(0,W-#label))):sub(1,W))
    end
  end
  -- Finder overlay
  if finder.active then
    term.setBackgroundColor(colors.black) term.clear()
    term.setCursorPos(1,1) term.setBackgroundColor(THEME.statusBg) term.setTextColor(THEME.statusFg) term.write(" Find Files  "..string.rep(" ",W-12))
    term.setCursorPos(1,2) term.setBackgroundColor(colors.gray) term.setTextColor(colors.black) term.write("> "..finder.query..string.rep(" ",W-#finder.query-2))
    local listW=math.floor(W*0.6) local previewX=listW+2 local maxResults=H-4
    if finder.index<finder.scroll then finder.scroll=finder.index end if finder.index>=finder.scroll+maxResults then finder.scroll=finder.index-maxResults+1 end
    for i=0,maxResults-1 do local idx=finder.scroll+i if idx>#finder.filtered then break end local item=finder.filtered[idx] local y=3+i term.setCursorPos(1,y) if idx==finder.index then term.setBackgroundColor(THEME.statusBg) term.setTextColor(THEME.statusFg) else term.setBackgroundColor(colors.black) term.setTextColor(colors.white) end local t=item.display term.write((t..string.rep(" ",math.max(0,listW-#t))):sub(1,listW)) term.setCursorPos(listW+1,y) term.setBackgroundColor(colors.black) term.setTextColor(colors.gray) term.write("|") end
    if #finder.filtered>0 then local sel=finder.filtered[finder.index] local prev=getFinderPreview(sel.path) term.setCursorPos(previewX,3) term.setBackgroundColor(colors.black) term.setTextColor(colors.yellow) term.write(sel.display:sub(1,W-previewX)) for i,line in ipairs(prev) do local y=3+i if y>H-2 then break end term.setCursorPos(previewX,y) term.setBackgroundColor(colors.black) term.setTextColor(colors.lightGray) term.write(line:sub(1,W-previewX)) end end
    term.setCursorPos(1,H) term.setBackgroundColor(colors.lightGray) term.setTextColor(colors.black) local footer=" "..#finder.filtered.." files | Enter: open Esc: close" term.write(footer..string.rep(" ",W-#footer)) term.setCursorPos(3+#finder.query,2) term.setCursorBlink(true) return
  end
end

-- ===== COMMANDS =====
local function runCommand(cmd)
  syncBufFromGlobals()
  local name, arg = cmd:match("^(%S+)%s*(.*)$")
  if PLUGIN_API._commands and PLUGIN_API._commands[name] then PLUGIN_API._commands[name](arg) syncGlobalsFromBuf() return "stay" end
  if name=="w" then if arg~="" then filename=arg end saveFile()
  elseif name=="q" then if #windows>1 then if dirty then msg="No write since last change (add ! to override)" return "stay" end closeWindow() return "stay" else if dirty then msg="No write since last change (add ! to override)" return "stay" end return "quit" end
  elseif name=="q!" then if #windows>1 then closeWindow() return "stay" else return "quit" end
  elseif name=="wq" or name=="x" then saveFile() if #windows>1 then closeWindow() return "stay" else return "quit" end
  elseif name=="e" then if arg~="" then filename=arg loadFile() cy,cx,top,left=1,1,1,0 end
  elseif name=="set" then
    if arg=="number" then showNumber=true
    elseif arg=="nonumber" then showNumber=false
    elseif arg=="relativenumber" then relativeNumber=true
    elseif arg=="norelativenumber" then relativeNumber=false
    elseif arg:match("^tabstop=") then tabstop=tonumber(arg:match("^tabstop=(%d+)$")) or tabstop
    elseif arg:match("^colorscheme%s+") then applyTheme(arg:match("^colorscheme%s+(.+)$"))
    end
    msg=":set "..arg
  elseif name=="vsplit" or name=="vs" then createWindow(arg~="" and arg or nil,"vertical")
  elseif name=="split" or name=="sp" then createWindow(arg~="" and arg or nil,"horizontal")
  elseif name=="only" then syncBufFromGlobals() while #windows>1 do table.remove(windows,2) end activeWin=1 layoutWindows() syncGlobalsFromBuf()
  elseif name=="ls" or name=="buffers" then local l={} for i,b in ipairs(buffers) do table.insert(l,i..": "..(b.filename or "[No Name]")..(b.dirty and " [+]" or "")) end msg=table.concat(l," | ")
  elseif name=="bnext" or name=="bn" then syncBufFromGlobals() local idx=1 for i,b in ipairs(buffers) do if b==getBuf() then idx=i break end end windows[activeWin].buffer=buffers[idx%#buffers+1] syncGlobalsFromBuf()
  elseif name=="Telescope" or name=="find" or name=="Files" then openFinder()
  elseif name=="help" then lines={"== NVIM HELP ==","h j k l - move | w b - word | 0 $ - line | gg G - file","i a A - insert | o O - new line, then press i/a","x - delete char | dd - delete line | yy - copy line","p - paste | u - undo | v - visual","/text - search | n N - next/prev","Ctrl-C or jj - leave INSERT/VISUAL | Esc also works","Ctrl-p / F1 - finder | Tab - autocomplete",":w :q :wq :q! :e file :vsplit :split :only",":GitStatus :GitCommit :SyncStart :ComputerRun", "", "Press q to close this help."} cy,cx,top=1,1,1
  else msg="E492: Not an editor command: "..cmd end
  syncGlobalsFromBuf() return "stay"
end
PLUGIN_API.executeCommand=function(cmd) return runCommand(cmd) end
local function doSearch(forward)
  if search=="" then return end
  for i=1,#lines do local ln=cy+(forward and i or -i) if ln<1 then ln=ln+#lines end if ln>#lines then ln=ln-#lines end local pos=lines[ln]:find(search,1,true) if pos then cy,cx=ln,pos msg="/"..search return end end
  msg="Pattern not found: "..search
end

-- ===== STARTUP =====
loadConfig()
local firstBuf=newBuffer(filename) loadBuffer(firstBuf)
windows[1]={buffer=firstBuf,x=1,y=1,w=W,h=H-2,splitType="vertical"} activeWin=1 layoutWindows() syncGlobalsFromBuf()
if filename then msg='"'..filename..'" '..#lines.."L" end
loadPlugins()
local syncTimer=os.startTimer(0.5)
draw()

-- ===== MAIN LOOP =====
while true do
  local ev,p1,p2,p3=os.pullEvent()
  -- Plugins get raw events (websocket etc)
  local eventConsumed=false
  for _,p in ipairs(plugins) do
    if p.handleEvent then
      local ok,handled=pcall(p.handleEvent,ev,p1,p2,p3)
      if ok and handled then eventConsumed=true end
    end
  end
  if ev=="timer" and p1==syncTimer then runPluginHook("onTick") syncTimer=os.startTimer(0.5) end
  if _G._gitOpenFile then local f=_G._gitOpenFile _G._gitOpenFile=nil createWindow(f,"vertical") end

  if not eventConsumed and finder.active then
    if ev=="key" then local key=keys.getName(p1) if key=="escape" then closeFinder() elseif key=="enter" then if #finder.filtered>0 then openFinderFile(finder.filtered[finder.index].path) end elseif key=="up" then finder.index=math.max(1,finder.index-1) elseif key=="down" then finder.index=math.min(#finder.filtered,finder.index+1) elseif key=="backspace" then finder.query=finder.query:sub(1,-2) updateFinder() elseif key=="pageDown" then finder.index=math.min(#finder.filtered,finder.index+10) elseif key=="pageUp" then finder.index=math.max(1,finder.index-10) end
    elseif ev=="char" then finder.query=finder.query..p1 updateFinder()
    elseif ev=="mouse_click" then local y=p3-3+finder.scroll if y>=1 and y<=#finder.filtered then openFinderFile(finder.filtered[y].path) end end
    draw()
  elseif not eventConsumed and ev=="key" then
    local key=keys.getName(p1)
    if key=="leftCtrl" or key=="rightCtrl" then _G._ctrlHeld=true
    else
      local isCtrl=_G._ctrlHeld or false _G._ctrlHeld=false
      if isCtrl and (mode=="INSERT" or mode=="VISUAL") and key=="c" then
        closeCompletion()
        mode="NORMAL"
        visual=nil
        cx=math.max(1,cx-1)
      elseif isCtrl and mode=="COMMAND" then
        if key=="n" then if not cmdCompletion.active then updateCommandCompletion() end if cmdCompletion.active then cmdCompletion.index=cmdCompletion.index+1 if cmdCompletion.index>#cmdCompletion.items then cmdCompletion.index=1 end end
        elseif key=="p" then if not cmdCompletion.active then updateCommandCompletion() end if cmdCompletion.active then cmdCompletion.index=cmdCompletion.index-1 if cmdCompletion.index<1 then cmdCompletion.index=#cmdCompletion.items end end end
      elseif isCtrl and mode=="NORMAL" then
        if key=="w" then local _,pp=os.pullEvent("key") local nk=keys.getName(pp) if nk=="h" or nk=="j" or nk=="k" or nk=="l" then focusWindow(nk) elseif nk=="q" then closeWindow() elseif nk=="v" then createWindow(filename,"vertical") elseif nk=="s" then createWindow(filename,"horizontal") elseif nk=="o" then runCommand("only") end
        elseif key=="p" then openFinder() end
      elseif isCtrl and mode=="INSERT" then
        if key=="n" then if not completion.active then openCompletion() end if completion.active then completion.index=completion.index+1 if completion.index>#completion.items then completion.index=1 end end
        elseif key=="p" then if not completion.active then openCompletion() end if completion.active then completion.index=completion.index-1 if completion.index<1 then completion.index=#completion.items end end
        elseif key=="space" then openCompletion() end
      elseif mode=="COMMAND" or mode=="SEARCH" then
        if key=="enter" then if mode=="COMMAND" then if cmdCompletion.active and acceptCommandCompletion() then else if runCommand(cmdline)=="quit" then break end cmdline="" mode="NORMAL" end else search=cmdline doSearch(true) cmdline="" mode="NORMAL" end closeCommandCompletion()
        elseif key=="tab" and mode=="COMMAND" then if not acceptCommandCompletion() then updateCommandCompletion() acceptCommandCompletion() end
        elseif key=="backspace" then cmdline=cmdline:sub(1,-2) updateCommandCompletion() elseif key=="escape" then cmdline="" mode="NORMAL" closeCommandCompletion() end
      elseif mode=="INSERT" then
        if key=="escape" then closeCompletion() mode="NORMAL" cx=math.max(1,cx-1)
        elseif key=="tab" then if not acceptCompletion() then snapshot() lines[cy]=lines[cy]:sub(1,cx-1)..string.rep(" ",tabstop)..lines[cy]:sub(cx) cx=cx+tabstop dirty=true end
        elseif key=="enter" then if not acceptCompletion() then snapshot() local rest=lines[cy]:sub(cx) lines[cy]=lines[cy]:sub(1,cx-1) table.insert(lines,cy+1,rest) cy=cy+1 cx=1 dirty=true end
        elseif key=="backspace" then closeCompletion() if cx>1 then snapshot() lines[cy]=lines[cy]:sub(1,cx-2)..lines[cy]:sub(cx) cx=cx-1 dirty=true elseif cy>1 then snapshot() local cur=table.remove(lines,cy) cy=cy-1 cx=#lines[cy]+1 lines[cy]=lines[cy]..cur dirty=true end openCompletion()
        elseif key=="up" or key=="down" then if completion.active then if key=="down" then completion.index=completion.index+1 if completion.index>#completion.items then completion.index=1 end else completion.index=completion.index-1 if completion.index<1 then completion.index=#completion.items end end else if key=="up" then cy=cy-1 else cy=cy+1 end end
        elseif key=="pageDown" and completion.active then completion.index=math.min(#completion.items,completion.index+8)
        elseif key=="pageUp" and completion.active then completion.index=math.max(1,completion.index-8)
        elseif key=="left" then closeCompletion() cx=cx-1 elseif key=="right" then closeCompletion() cx=cx+1 end
      elseif mode=="VISUAL" then
        if key=="escape" then mode="NORMAL" visual=nil
        elseif key=="h" or key=="left" then cx=cx-1 elseif key=="l" or key=="right" then cx=cx+1 elseif key=="j" or key=="down" then cy=cy+1 elseif key=="k" or key=="up" then cy=cy-1
        elseif key=="y" then yank={} for i=math.min(visual.line,cy),math.max(visual.line,cy) do table.insert(yank,lines[i]) end msg=#yank.." lines yanked" mode="NORMAL" visual=nil
        elseif key=="d" then snapshot() for i=math.max(visual.line,cy),math.min(visual.line,cy),-1 do table.remove(lines,i) end if #lines==0 then lines={""} end cy=math.min(cy,#lines) cx=1 dirty=true mode="NORMAL" visual=nil end
      else -- NORMAL
        local pressed=key if key=="space" then pressed=" " end
        if remaps.n[pressed] then local rhs=remaps.n[pressed] if rhs:sub(1,1)==":" then local cmd=rhs:match("^:(.-)<CR>$") or rhs:sub(2) if runCommand(cmd)=="quit" then break end else for c in rhs:gmatch(".") do if c=="j" then cy=cy+1 elseif c=="k" then cy=cy-1 elseif c=="h" then cx=cx-1 elseif c=="l" then cx=cx+1 elseif c=="0" then cx=1 elseif c=="$" then cx=#lines[cy]+1 end end end
        elseif key=="h" or key=="left" then cx=cx-1 elseif key=="l" or key=="right" then cx=cx+1 elseif key=="j" or key=="down" then cy=cy+1 elseif key=="k" or key=="up" then cy=cy-1
        elseif key=="0" then cx=1 elseif key=="f1" then openFinder()
        elseif key=="w" then local pos=lines[cy]:find("%s%S",cx) cx=pos and (pos+1) or (#lines[cy]+1)
        elseif key=="b" then local pos=nil for i=cx-1,1,-1 do if lines[cy]:sub(i,i):match("%s") and lines[cy]:sub(i+1,i+1):match("%S") then pos=i+1 break end end cx=pos or 1
        elseif key=="g" then local _,pp=os.pullEvent("key") if keys.getName(pp)=="g" then cy,top,cx=1,1,1 end
        elseif key=="G" then cy=#lines
        elseif key=="i" then mode="INSERT" suppressNextChar="i"
        elseif key=="a" then mode="INSERT" cx=cx+1 suppressNextChar="a"
        elseif key=="A" then mode="INSERT" cx=#lines[cy]+1 suppressNextChar="A"
        elseif key=="o" then snapshot() table.insert(lines,cy+1,"") cy=cy+1 cx=1 dirty=true msg="New line created - press i or a to insert"
        elseif key=="O" then snapshot() table.insert(lines,cy,"") cx=1 dirty=true msg="New line created - press i or a to insert"
        elseif key=="x" then snapshot() lines[cy]=lines[cy]:sub(1,cx-1)..lines[cy]:sub(cx+1) dirty=true
        elseif key=="d" then local _,pp=os.pullEvent("key") if keys.getName(pp)=="d" then yank={lines[cy]} deleteLine() end
        elseif key=="y" then local _,pp=os.pullEvent("key") if keys.getName(pp)=="y" then yank={lines[cy]} msg="1 line yanked" end
        elseif key=="p" then if #yank>0 then snapshot() for i,l in ipairs(yank) do table.insert(lines,cy+i,l) end dirty=true end
        elseif key=="u" then local last=table.remove(undoStack) if last then lines,cx,cy=last.lines,last.cx,last.cy dirty=true end
        elseif key=="v" then mode="VISUAL" visual={line=cy,col=cx}
        elseif key=="colon" then mode="COMMAND" cmdline=""
        elseif key=="slash" then mode="SEARCH" cmdline=""
        elseif key=="n" then doSearch(true) elseif key=="N" then doSearch(false)
        elseif key=="comma" then local _,pp=os.pullEvent("key") if keys.getName(pp)=="w" then local _,pp2=os.pullEvent("key") local dir=keys.getName(pp2) if dir=="h" or dir=="j" or dir=="k" or dir=="l" then focusWindow(dir) elseif dir=="q" then closeWindow() elseif dir=="v" then createWindow(filename,"vertical") elseif dir=="s" then createWindow(filename,"horizontal") end end
        elseif key=="pageDown" then cy=cy+(H-3) elseif key=="pageUp" then cy=cy-(H-3) end
      end
    end
  elseif not eventConsumed and ev=="mouse_click" then
    for wi,win in ipairs(windows) do
      if p2>=win.x and p2<=win.x+win.w-1 and p3>=win.y and p3<=win.y+win.h then
        syncBufFromGlobals()
        activeWin=wi
        syncGlobalsFromBuf()
        if p3<win.y+win.h then
          local numberWidth=showNumber and 6 or 0
          cy=win.buffer.top+(p3-win.y)
          cx=(win.buffer.left or 0)+(p2-win.x-numberWidth)+1
        end
        break
      end
    end
  elseif not eventConsumed and ev=="char" then
    if suppressNextChar and suppressNextChar:find(p1,1,true) then suppressNextChar=nil
    else
      suppressNextChar=nil
      if mode=="COMMAND" or mode=="SEARCH" then cmdline=cmdline..p1 if mode=="COMMAND" then updateCommandCompletion() end
    elseif mode=="INSERT" then
      insertBuffer=(insertBuffer..p1):sub(-2)
      if remaps.i[insertBuffer]=="<Esc>" then lines[cy]=lines[cy]:sub(1,cx-3)..lines[cy]:sub(cx) cx=math.max(1,cx-2) mode="NORMAL" insertBuffer=""
      else snapshot() lines[cy]=lines[cy]:sub(1,cx-1)..p1..lines[cy]:sub(cx) cx=cx+1 dirty=true if p1:match("[%w_%.]") then openCompletion() else closeCompletion() end runPluginHook("onChange",filename) end
    elseif mode=="NORMAL" and p1==":" then mode="COMMAND" cmdline=""
    elseif mode=="NORMAL" and p1=="/" then mode="SEARCH" cmdline=""
      elseif mode=="NORMAL" and p1=="$" then cx=#lines[cy]+1 end
    end
  end
  clampCursor() syncBufFromGlobals() draw()
end
term.clear() term.setCursorPos(1,1) term.setTextColor(colors.white) print("Bye!")
