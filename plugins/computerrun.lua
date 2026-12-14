-- plugins/computerrun.lua - :ComputerRun on THIS in-game computer
-- :ComputerRun [args] | :ComputerRunSplit [args] | :ComputerRunHere [args] | :ComputerStop | :ComputerRestart
local running={tab=nil,coroutine=nil,isRunning=false,filename=nil,args={}}
local function saveCurrent(api) local content=api.getBuffer() local fname=api.getFilename() if not fname then api.notify("No filename - :w file.lua first") return nil end local f=fs.open(fname,"w") f.write(content) f.close() return fname end
local function parseArgs(s) local a={} for w in (s or ""):gmatch("%S+") do table.insert(a,w) end return a end
return function(api)
  local plugin={}
  api.registerCommand("ComputerRun",function(arg)
    local fname=saveCurrent(api) if not fname then return end
    if running.tab then pcall(function() multishell.terminate(running.tab) end) end
    running.filename=fname running.args=parseArgs(arg)
    local tabId=multishell.launch({},fname,table.unpack(running.args))
    if tabId then running.tab=tabId running.isRunning=true api.notify("Running "..fname.." in tab "..tabId.." - Ctrl+Tab to switch back") multishell.setFocus(tabId)
    else api.notify("Failed to launch - multishell?") end
  end)
  api.registerCommand("ComputerStop",function()
    if running.tab then pcall(function() multishell.terminate(running.tab) end) running.tab=nil running.isRunning=false api.notify("Stopped") 
    elseif running.coroutine then running.coroutine=nil running.isRunning=false api.notify("Stopped") else api.notify("Nothing running") end
  end)
  api.registerCommand("ComputerRestart",function(arg) api._commands["ComputerStop"]() os.sleep(0.1) api._commands["ComputerRun"](arg or table.concat(running.args," ")) end)
  api.registerCommand("ComputerRunSplit",function(arg)
    local fname=saveCurrent(api) if not fname then return end running.filename=fname running.args=parseArgs(arg) running.isRunning=true
    local tmp="/tmp/computer_output.txt" local f=fs.open(tmp,"w") f.writeLine("== Running "..fname.." ==") f.writeLine("Args: "..(arg or "(none)")) f.close() _G._gitOpenFile=tmp
    local w,h=term.getSize() local win=window.create(term.current(),1,1,w,h-2,false) local old=term.current() term.redirect(win)
    local fn,err=loadfile(fname) if not fn then term.redirect(old) api.notify("Load error: "..tostring(err)) return end
    running.coroutine=coroutine.create(function(...) local ok,res=pcall(fn,table.unpack(running.args)) term.redirect(old) api.notify(ok and "Finished ✓" or ("Error: "..tostring(res))) running.isRunning=false running.coroutine=nil end)
    api.notify("Running "..fname.." in split")
  end)
  api.registerCommand("ComputerRunHere",function(arg)
    local fname=saveCurrent(api) if not fname then return end local args=parseArgs(arg) local out={} local oldPrint=print
    _G.print=function(...) local p={} for i,v in ipairs({...}) do p[i]=tostring(v) end table.insert(out,table.concat(p,"\t")) oldPrint(...) end
    local fn,err=loadfile(fname) if not fn then _G.print=oldPrint api.notify("Load error: "..tostring(err)) return end
    local ok,res=pcall(fn,table.unpack(args)) _G.print=oldPrint
    if not ok then table.insert(out,1,"ERROR: "..tostring(res)) end
    local tmp="/tmp/computer_run_output.txt" local f=fs.open(tmp,"w") f.writeLine("== Output: "..fname.." ==") f.writeLine("") for _,l in ipairs(out) do f.writeLine(l) end f.writeLine("") f.writeLine("== Exit: "..(ok and "OK" or "ERROR").." ==") f.close() _G._gitOpenFile=tmp
    api.notify(ok and "Finished ✓" or "Error - see output")
  end)
  plugin.onTick=function()
    if running.coroutine and coroutine.status(running.coroutine)~="dead" then local ok,err=coroutine.resume(running.coroutine) if not ok then api.notify("Error: "..tostring(err)) running.coroutine=nil running.isRunning=false end end
    if running.tab then local ok,title=pcall(multishell.getTitle,running.tab) if not ok or not title then running.tab=nil running.isRunning=false end end
  end
  return plugin
end
