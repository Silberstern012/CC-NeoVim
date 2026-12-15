-- smartglasses.lua - floating CC-NeoVim HUD for Advanced Peripherals 0.8.2a
-- Commands: :GlassShow :GlassHide :GlassToggle
-- Requires a Smart Glasses peripheral with the overlay module. The keyboard
-- module is optional; when it is opened, its input is used as a small command
-- line and is consumed by the editor instead of typing into the terminal.

return function(api)
  local plugin={visible=false,ready=false,inputOpen=false,input="",objects={},last="",error=nil,lastErrorLogged=nil}
  local overlay=nil
  local keyboard=nil
  local logPath=nil

  local function writeLog(message)
    -- Keep one readable log per plugin session. fs APIs are used instead of
    -- shell commands so this also works on ComputerCraft computers.
    local ok=pcall(function()
      if not fs.exists("logs") then fs.makeDir("logs") end
      if not logPath then
        logPath="logs/"..os.date("%Y-%m-%d_%H-%M-%S")..".log"
      end
      local file=fs.open(logPath,"a")
      if file then
        file.writeLine(os.date("[%Y-%m-%d %H:%M:%S] ")..tostring(message))
        file.close()
      end
    end)
    return ok
  end

  local function fail(message)
    plugin.error=message
    if plugin.lastErrorLogged~=message then
      plugin.lastErrorLogged=message
      writeLog(message)
    end
    return false
  end

  local function call(object,name,...)
    if not object then
      writeLog("Cannot call "..name..": module object is missing")
      return nil
    end
    if type(object[name])~="function" then
      writeLog("Cannot call "..name..": function is missing")
      return nil
    end
    local ok,a,b,c=pcall(object[name],...)
    if ok then return a,b,c end
    writeLog("Smart Glasses API error in "..name..": "..tostring(a))
  end

  local function set(object,field,value)
    call(object,"set"..field,value)
  end

  local function setKeyboardCapture(enabled)
    if not keyboard then return end
    call(keyboard,"setCaptureMouse",enabled)
    -- Prevent normal attack/use/pick interaction while the glasses UI is
    -- active. Advanced Peripherals uses 1=attack, 2=use, 3=pick.
    for interaction=1,3 do
      call(keyboard,"setHandlingInteraction",interaction,enabled)
    end
  end

  local function getModules()
    -- Advanced Peripherals exposes this global directly. It is intentionally
    -- not retrieved with peripheral.wrap("back"): the raw back peripheral
    -- and the ComputerCraft smartglasses object do not have the same shape.
    local ok,modules=pcall(function() return smartglasses.modules end)
    if ok then return modules end
  end

  local function setup()
    local modules=getModules()
    if type(modules)~="table" then
      return fail("smartglasses.modules is unavailable")
    end
    overlay=modules["advancedperipherals:overlay"] or modules.overlay
    keyboard=modules["advancedperipherals:keyboard"] or modules.keyboard
    if not overlay then
      return fail("overlay module not found; install or equip it")
    end

    -- Overlay objects can survive a computer/editor restart. Clear them
    -- before rebuilding so an old rectangle cannot remain at the previous
    -- coordinate scale while the new text is centered correctly.
    call(overlay,"clear")
    plugin.objects={}

    local rawW,rawH,guiScale=call(overlay,"getGuiSize")
    rawW=tonumber(rawW) or 1920 rawH=tonumber(rawH) or 1080
    guiScale=tonumber(guiScale) or 1
    -- getGuiSize returns the physical client size plus Minecraft's GUI
    -- scale. GUI overlays use the scaled/logical coordinate space.
    local guiW=rawW/guiScale local guiH=rawH/guiScale
    local panelW=math.min(560,guiW*0.52) local panelH=math.min(360,guiH*0.48)
    local panelX=(guiW-panelW)/2 local panelY=(guiH-panelH)/2
    -- Text follows logical GUI coordinates. AP 0.8.2a rectangles use the
    -- physical GUI-scaled coordinates, so convert only the backdrop.
    local panel=call(overlay,"createRectangle",{gui=true,x=panelX*guiScale,y=panelY*guiScale,sizeX=panelW*guiScale,sizeY=panelH*guiScale,color=0x101522,opacity=0.92})
    if not panel then
      return fail("overlay.createRectangle failed")
    end
    table.insert(plugin.objects,panel)
    local function text(content,x,y,size,color)
      local object=call(overlay,"createText",{gui=true,x=x,y=y,fontSize=size or 1,color=color or 0xffffff,content=content,shadow=true})
      if object then table.insert(plugin.objects,object) end
      return object
    end
    plugin.title=text("CC-NeoVim",panelX+24,panelY+22,2,0x66ccff)
    plugin.info=text("",panelX+24,panelY+58,1.2,0xffffff)
    plugin.lines={}
    for i=1,10 do plugin.lines[i]=text("",panelX+24,panelY+86+(i-1)*21,1,0xd8e6ff) end
    plugin.inputLine=text("",panelX+24,panelY+panelH-30,1.1,0xffd166)
    -- Overlay objects default to enabled. Keep the HUD hidden until
    -- :GlassShow explicitly enables it.
    for _,object in ipairs(plugin.objects) do set(object,"Enabled",false) end
    plugin.ready=true
    return true
  end

  local function setVisible(value)
    if not plugin.ready and value then setup() end
    plugin.visible=value and plugin.ready
    setKeyboardCapture(plugin.visible and plugin.inputOpen)
    for _,object in ipairs(plugin.objects) do set(object,"Enabled",plugin.visible) end
    if plugin.visible then
      api.notify("Smart Glasses overlay shown")
    elseif value and plugin.error then
      api.notify("Smart Glasses unavailable: "..plugin.error)
    else
      api.notify("Smart Glasses overlay hidden")
    end
  end

  local function refresh()
    if not plugin.ready or not plugin.visible then return end
    local content=api.getBuffer() or "" local filename=api.getFilename() or "[No Name]"
    local mode=api.getMode and api.getMode() or "?" local cx,cy=api.getCursor and api.getCursor() or 1,1
    local state=filename.."|"..mode.."|"..cx.."|"..cy.."|"..content.."|"..plugin.input.."|"..tostring(plugin.inputOpen)
    if state==plugin.last then return end plugin.last=state
    set(plugin.info,"Content",filename.."   "..mode.."   line "..cy..":"..cx)
    local lines={} for line in (content.."\n"):gmatch("(.-)\n") do table.insert(lines,line) end
    for i=1,#plugin.lines do
      local value=lines[i] or ""
      value=value:gsub("\t","  "):sub(1,68)
      set(plugin.lines[i],"Content",string.format("%2d  %s",i,value))
    end
    set(plugin.inputLine,"Content",plugin.inputOpen and ("> "..plugin.input) or "Open the Smart Glasses keyboard with its configured keybind")
  end

  api.registerCommand("GlassShow",function() setVisible(true) end)
  api.registerCommand("GlassHide",function() setVisible(false) end)
  api.registerCommand("GlassToggle",function() setVisible(not plugin.visible) end)
  api.registerCommand("GlassStatus",function()
    if plugin.ready then
      api.notify(plugin.visible and "Smart Glasses overlay is visible" or "Smart Glasses overlay is ready but hidden")
    else
      setup()
      api.notify("Smart Glasses: "..(plugin.error or "not initialized"))
    end
  end)
  api.registerCommand("GlassLog",function()
    if logPath then
      api.notify("Smart Glasses log: "..logPath)
    else
      writeLog("Log requested")
      api.notify("Smart Glasses log: "..tostring(logPath or "logs/"))
    end
  end)

  plugin.onTick=function()
    if not plugin.ready then setup() end
    if plugin.visible and keyboard then
      -- keyboard_open/keyboard_close are the normal signals, but polling this
      -- function keeps the HUD correct if an event is missed during reload.
      local capturing=call(keyboard,"isCapturingKeys")
      local wasOpen=plugin.inputOpen
      if capturing==true then
        plugin.inputOpen=true
      elseif capturing==false then
        plugin.inputOpen=false
      end
      if wasOpen~=plugin.inputOpen then
        setKeyboardCapture(plugin.inputOpen)
      end
    end
    refresh()
  end
  plugin.handleEvent=function(ev,p1)
    if ev=="keyboard_open" then
      if not plugin.visible then return false end
      plugin.inputOpen=true plugin.input="" setKeyboardCapture(true) refresh() return false
    end
    if ev=="keyboard_close" then plugin.inputOpen=false setKeyboardCapture(false) refresh() return false end
    if not plugin.visible then return false end
    if ev=="player_interaction" then return plugin.visible and plugin.inputOpen end
    if not plugin.inputOpen then return false end
    if ev=="char" then plugin.input=plugin.input..tostring(p1 or "") refresh() return true end
    if ev=="key" then
      local key=keys.getName(p1)
      if key=="backspace" then plugin.input=plugin.input:sub(1,-2)
      elseif key=="escape" then plugin.inputOpen=false setKeyboardCapture(false)
      elseif key=="enter" then
        local command=plugin.input
        plugin.input=""
        if command:sub(1,1)==":" and api.executeCommand then api.executeCommand(command:sub(2)) else api.notify("Glasses input: "..command) end
      else return true end
      refresh() return true
    end
    return false
  end
  return plugin
end
