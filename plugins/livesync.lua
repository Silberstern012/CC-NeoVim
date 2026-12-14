-- plugins/livesync.lua - Live sync CC <-> PC Neovim via bridge
-- :SyncStart ws://192.168.1.50:8765 | :SyncStop | :SyncPush | :SyncAccept
local ws=nil local wsUrl="ws://localhost:8765" local lastSent="" local lastReceived="" local lastSentTime=0 local connected=false
local function connect(api,url) wsUrl=url or wsUrl if ws then pcall(function() ws.close() end) end http.websocketAsync(wsUrl) api.notify("Connecting to "..wsUrl.."...") end
local function sendCurrent(api)
  if not ws or not connected then return end local content=api.getBuffer()
  if content==lastSent or content==lastReceived then return end if os.clock()-lastSentTime<0.5 then return end
  lastSent=content lastSentTime=os.clock()
  pcall(function() ws.send(textutils.serialiseJSON({type="update",file=api.getFilename() or "untitled.lua",content=content,from="cc",time=os.clock()})) end)
end
return function(api)
  local plugin={}
  plugin.onSave=function() sendCurrent(api) api.notify("Synced to PC ✓") end
  plugin.onTick=function() sendCurrent(api) end
  plugin.handleEvent=function(ev,p1,p2,p3)
    if ev=="websocket_success" then ws=p1 connected=true api.notify("LiveSync connected ✓") sendCurrent(api)
    elseif ev=="websocket_failure" then connected=false api.notify("LiveSync failed: "..tostring(p1))
    elseif ev=="websocket_closed" then connected=false ws=nil api.notify("LiveSync disconnected")
    elseif ev=="websocket_message" then local ok,data=pcall(textutils.unserialiseJSON,p2) if ok and data and data.type=="update" and data.from~="cc" then if data.content~=api.getBuffer() then if api.getBuffer()~=lastSent and api.getBuffer()~=lastReceived then api.notify("CONFLICT: PC changed file! :SyncAccept to overwrite") plugin._pending=data.content else lastReceived=data.content api.setBuffer(data.content) api.notify("Synced from PC ✓") end end end end
    return false
  end
  api.registerCommand("SyncStart",function(arg) connect(api, arg~="" and arg or wsUrl) end)
  api.registerCommand("SyncStop",function() if ws then pcall(function() ws.close() end) end connected=false ws=nil api.notify("LiveSync stopped") end)
  api.registerCommand("SyncAccept",function() if plugin._pending then lastReceived=plugin._pending api.setBuffer(plugin._pending) plugin._pending=nil api.notify("Accepted PC version") end end)
  api.registerCommand("SyncPush",function() sendCurrent(api) api.notify("Pushed to PC") end)
  return plugin
end
