-- smartglasses.lua - floating CC-NeoVim HUD for Advanced Peripherals 0.8.2a
-- Commands: :GlassShow :GlassHide :GlassToggle
-- Requires a Smart Glasses peripheral with the overlay module. The keyboard
-- module is optional; when it is opened, its input is used as a small command
-- line and is consumed by the editor instead of typing into the terminal.

return function(api)
  local plugin={visible=false,ready=false,inputOpen=false,input="",objects={},last="",error=nil}
  local overlay=nil
  local keyboard=nil

  local function call(object,name,...)
    if not object or type(object[name])~="function" then return nil end
    local ok,a,b,c=pcall(object[name],...)
    if ok then return a,b,c end
  end

  local function set(object,field,value)
    call(object,"set"..field,value)
  end

  local function findGlasses()
    -- Different Advanced Peripherals builds have used both spellings. Prefer
    -- the normal peripheral API, then inspect every connected peripheral so
    -- this still works when a computer exposes the module under a custom name.
    for _,kind in ipairs({"smartglasses","smart_glasses"}) do
      local ok,found=pcall(peripheral.find,kind)
      if ok and found then return found end
    end
    -- This is the documented fallback for a Smart Glasses computer. The
    -- overlay is not wrapped separately: it must come from glasses.modules.
    local backOk,back=pcall(peripheral.wrap,"back")
    if backOk and back and back.modules then return back end
    for _,name in ipairs(peripheral.getNames()) do
      local typeOk,kind=pcall(peripheral.getType,name)
      if typeOk and (kind=="smartglasses" or kind=="smart_glasses") then
        local wrappedOk,wrapped=pcall(peripheral.wrap,name)
        if wrappedOk and wrapped then return wrapped end
      end
    end
    -- Some setups expose the glasses through a generic peripheral name. A
    -- modules table is a safer identification signal than the peripheral type.
    for _,name in ipairs(peripheral.getNames()) do
      local wrappedOk,wrapped=pcall(peripheral.wrap,name)
      if wrappedOk and wrapped and type(wrapped.modules)=="table" then
        if wrapped.modules.overlay or wrapped.modules["advancedperipherals:overlay"] then
          return wrapped
        end
      end
    end
  end

  local function getModules(glasses)
    if not glasses then return nil end
    local modules=glasses.modules
    -- Keep compatibility with wrappers that expose modules through a getter.
    if type(modules)=="function" then
      local ok,result=pcall(modules,glasses)
      if ok then modules=result end
    end
    return modules
  end

  local function setup()
    plugin.error=nil
    local glasses=findGlasses()
    if not glasses then
      plugin.error="no Smart Glasses peripheral found"
      return false
    end
    local modules=getModules(glasses)
    if type(modules)~="table" then
      plugin.error="Smart Glasses has no modules table"
      return false
    end
    overlay=modules["advancedperipherals:overlay"] or modules.overlay
    keyboard=modules["advancedperipherals:keyboard"] or modules.keyboard
    if not overlay then
      plugin.error="overlay module not found; install or equip it"
      return false
    end

    local guiW,guiH=call(overlay,"getGuiSize")
    guiW=tonumber(guiW) or 1920 guiH=tonumber(guiH) or 1080
    local panelW=math.min(560,guiW*0.52) local panelH=math.min(360,guiH*0.48)
    local panelX=(guiW-panelW)/2 local panelY=(guiH-panelH)/2
    local panel=call(overlay,"createRectangle",{gui=true,x=panelX,y=panelY,sizeX=panelW,sizeY=panelH,color=0x101522,opacity=0.92})
    if not panel then
      plugin.error="overlay.createRectangle failed"
      return false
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
    plugin.ready=true
    return true
  end

  local function setVisible(value)
    if not plugin.ready and value then setup() end
    plugin.visible=value and plugin.ready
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
    local state=filename.."|"..mode.."|"..cx.."|"..cy.."|"..content.."|"..plugin.input
    if state==plugin.last then return end plugin.last=state
    set(plugin.info,"Content",filename.."   "..mode.."   line "..cy..":"..cx)
    local lines={} for line in (content.."\n"):gmatch("(.-)\n") do table.insert(lines,line) end
    for i=1,#plugin.lines do
      local value=lines[i] or ""
      value=value:gsub("\t","  "):sub(1,68)
      set(plugin.lines[i],"Content",string.format("%2d  %s",i,value))
    end
    set(plugin.inputLine,"Content",plugin.inputOpen and ("> "..plugin.input) or "Press the Smart Glasses keyboard to type a command")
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

  plugin.onTick=function() if not plugin.ready then setup() end refresh() end
  plugin.handleEvent=function(ev,p1)
    if ev=="keyboard_open" then plugin.inputOpen=true plugin.input="" refresh() return false end
    if ev=="keyboard_close" then plugin.inputOpen=false refresh() return false end
    if not plugin.inputOpen then return false end
    if ev=="char" then plugin.input=plugin.input..tostring(p1 or "") refresh() return true end
    if ev=="key" then
      local key=keys.getName(p1)
      if key=="backspace" then plugin.input=plugin.input:sub(1,-2)
      elseif key=="escape" then plugin.inputOpen=false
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
