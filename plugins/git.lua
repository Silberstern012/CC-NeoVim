-- plugins/git.lua - Git via bridge
-- :GitStatus :GitDiff :GitAdd :GitAddAll :GitCommit "msg" :GitPush :GitPull :GitLog :GitBranch :GitCheckout <b> :GitInit :GitSetBridge <url>
local BRIDGE_HTTP="http://192.168.1.50:8766" -- CHANGE TO YOUR PC LAN IP
local function httpPost(path,data)
  local ok,res=pcall(function() local h=http.post(BRIDGE_HTTP..path,textutils.serialiseJSON(data),{["Content-Type"]="application/json"}) if not h then return nil end local b=h.readAll() h.close() return b end)
  if not ok or not res then return nil,"no bridge" end local ok2,parsed=pcall(textutils.unserialiseJSON,res) if ok2 then return parsed end return {success=false,output=res}
end
local function show(title,contentLines) local tmp="/tmp/git_"..title:gsub("%s+","_")..".txt" local f=fs.open(tmp,"w") for _,l in ipairs(contentLines) do f.writeLine(l) end f.close() _G._gitOpenFile=tmp end
return function(api)
  if fs.exists("/.gitbridge") then local f=fs.open("/.gitbridge","r") local s=f.readAll() f.close() if s~="" then BRIDGE_HTTP=s:gsub("%s+","") end end
  api.registerCommand("GitStatus",function()
    local res=httpPost("/git/status",{}) if not res or not res.success then api.notify("Git: "..(res and res.output or "no bridge")) return end
    local L={"== GIT STATUS ==","Branch: "..(res.branch or "?"),"","-- Staged --"} for _,f in ipairs(res.staged or {}) do table.insert(L,"  + "..f) end table.insert(L,"") table.insert(L,"-- Modified --") for _,f in ipairs(res.modified or {}) do table.insert(L,"  M "..f) end table.insert(L,"") table.insert(L,"-- Untracked --") for _,f in ipairs(res.untracked or {}) do table.insert(L,"  ? "..f) end show("status",L)
  end)
  api.registerCommand("GitDiff",function(arg) local file=arg~="" and arg or api.getFilename() local res=httpPost("/git/diff",{file=file}) if not res or not res.success then api.notify("Diff failed") return end local L={"== GIT DIFF: "..(file or "all").." ==",""} for line in (res.output.."\n"):gmatch("(.-)\n") do table.insert(L,line) end show("diff",L) end)
  api.registerCommand("GitAdd",function(arg) local file=arg~="" and arg or api.getFilename() local res=httpPost("/git/add",{file=file}) if res and res.success then api.notify("Staged: "..(file or "")) end end)
  api.registerCommand("GitAddAll",function() local res=httpPost("/git/add",{file="."}) if res and res.success then api.notify("Staged all ✓") end end)
  api.registerCommand("GitCommit",function(arg) local m=arg:gsub('^"',""):gsub('"$',"") if m=="" then api.notify('Usage: :GitCommit "msg"') return end local res=httpPost("/git/commit",{message=m}) if res and res.success then api.notify("Committed ✓") else api.notify("Commit failed: "..(res and res.output or "")) end end)
  api.registerCommand("GitPush",function() local res=httpPost("/git/push",{}) api.notify(res and res.success and "Pushed ✓" or "Push failed") end)
  api.registerCommand("GitPull",function() local res=httpPost("/git/pull",{}) api.notify(res and res.success and "Pulled ✓ - :e to reload" or "Pull failed") end)
  api.registerCommand("GitLog",function() local res=httpPost("/git/log",{n=10}) if not res or not res.success then return end local L={"== GIT LOG ==",""} for _,c in ipairs(res.commits or {}) do table.insert(L,c.hash:sub(1,7).." | "..c.date.." | "..c.author) table.insert(L,"  "..c.message) table.insert(L,"") end show("log",L) end)
  api.registerCommand("GitBranch",function() local res=httpPost("/git/branch",{}) if not res then return end local L={"== BRANCHES ==",""} for _,b in ipairs(res.branches or {}) do table.insert(L,(b.current and "* " or "  ")..b.name) end show("branches",L) end)
  api.registerCommand("GitCheckout",function(arg) if arg=="" then api.notify("Usage: :GitCheckout <branch>") return end local res=httpPost("/git/checkout",{branch=arg}) api.notify(res and res.success and ("Checked out "..arg) or "Checkout failed") end)
  api.registerCommand("GitInit",function() local res=httpPost("/git/init",{}) api.notify(res and res.success and "Git init ✓" or "Init failed") end)
  api.registerCommand("GitSetBridge",function(arg) if arg=="" then api.notify("Bridge: "..BRIDGE_HTTP) return end BRIDGE_HTTP=arg local f=fs.open("/.gitbridge","w") f.write(arg) f.close() api.notify("Bridge set") end)
  return {}
end
