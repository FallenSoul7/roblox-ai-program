local BASE = "https://raw.githubusercontent.com/YOURNAME/roblox-ai-program/main/"
local CONFIG = require(script.Parent.config)
local H = require(script.Parent.http)

local FILES = {
    "main.lua", "config.lua", "http.lua", "glb.lua",
    "rig.lua", "brain.lua", "actions.lua", "extract.lua", "update.lua",
}

for _, f in ipairs(FILES) do
    local body = H.get(BASE .. f)
    if body and #body > 0 then
        writefile(CONFIG.ROOT .. f, body)
        print("updated " .. f)
    else
        print("failed " .. f)
    end
end
print("done")
EOF