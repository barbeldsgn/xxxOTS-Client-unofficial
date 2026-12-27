-- Agregator definicji opcji (laczy option_defs_core.lua i option_defs_media.lua).

local coreDefs = dofile('option_defs_core.lua')
local mediaDefs = dofile('option_defs_media.lua')

local M = {}

for k, v in pairs(coreDefs) do
  M[k] = v
end
for k, v in pairs(mediaDefs) do
  M[k] = v
end

function M.get(key)
  return M[key]
end

function M.readValue(key)
  local def = M[key]
  if def and type(def.get) == 'function' then
    return def.get()
  end
  if modules.client_options and modules.client_options.getOption then
    return modules.client_options.getOption(key)
  end
  return nil
end

function M.writeValue(key, value)
  local def = M[key]
  if def and type(def.set) == 'function' then
    def.set(value)
    return
  end
  if modules.client_options and modules.client_options.setOption then
    modules.client_options.setOption(key, value)
  end
end

return M
