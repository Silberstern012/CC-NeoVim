-- plugins/hello.lua - example plugin
return function(api)
  api.registerCommand("hello", function()
    api.notify("Hello from a plugin!")
  end)
  return {}
end
