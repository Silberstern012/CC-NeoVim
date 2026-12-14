-- pc/livesync.lua - PC side of LiveSync
local M={}
local BRIDGE="http://localhost:8766"
local SYNC_DIR=vim.fn.expand("~/sync")
local last_sent="" local last_received="" local timer=nil
local function rel_path() local f=vim.api.nvim_buf_get_name(0) if not vim.startswith(f,SYNC_DIR) then return nil end return f:sub(#SYNC_DIR+2) end
local function push()
  local rel=rel_path() if not rel then return end
  local content=table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false),"\n")
  if content==last_sent or content==last_received then return end last_sent=content
  vim.fn.jobstart({"curl","-s","-X","POST",BRIDGE,"-d",vim.fn.json_encode({type="update",file=rel,content=content,from="pc"})},{detach=true})
end
local function poll()
  local rel=rel_path() if not rel then return end local path=SYNC_DIR.."/"..rel
  local ok,stat=pcall(vim.loop.fs_stat,path) if not ok or not stat then return end
  if M._mtime==stat.mtime.sec then return end M._mtime=stat.mtime.sec
  local f=io.open(path,"r") if not f then return end local content=f:read("*a") f:close()
  local cur=table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false),"\n")
  if content~=cur and content~=last_sent then
    if vim.bo.modified then vim.notify("LiveSync: file changed on disk, buffer modified - :SyncAccept",vim.log.levels.WARN) M._pending=content
    else last_received=content vim.api.nvim_buf_set_lines(0,0,-1,false,vim.split(content,"\n")) vim.notify("LiveSync: Synced from CC ✓") end
  end
end
function M.setup()
  vim.api.nvim_create_autocmd({"BufWritePost","TextChanged","TextChangedI"},{pattern=SYNC_DIR.."/*",callback=function() if timer then vim.fn.timer_stop(timer) end timer=vim.fn.timer_start(500,function() push() end) end})
  vim.fn.timer_start(1000,function() poll() end,{["repeat"]=-1})
  vim.api.nvim_create_user_command("SyncAccept",function() if M._pending then vim.api.nvim_buf_set_lines(0,0,-1,false,vim.split(M._pending,"\n")) last_received=M._pending M._pending=nil end end,{})
end
return M
