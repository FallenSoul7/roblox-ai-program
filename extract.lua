-- one-time: pulls the GLB and textures out of the generated module
local CONFIG = require(script.Parent.config)
local HS = game:GetService("HttpService")
local SRC = CONFIG.ROOT .. "model.lua.txt"
local AS = CONFIG.ROOT .. "assets/"

assert(isfile(SRC), "put the generated module at " .. SRC)
if not isfolder(AS) then makefolder(AS) end

local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local LUT = table.create(256, -1)
for i = 1, 64 do LUT[string.byte(ALPHA, i)] = i - 1 end

local function b64decode(s)
    s = s:gsub("[^%w%+/=]", "")
    local pad = 0
    if s:sub(-2) == "==" then pad = 2 elseif s:sub(-1) == "=" then pad = 1 end
    local out = buffer.create((#s // 4) * 3 - pad)
    local w, i = 0, 1
    while i <= #s do
        local a, b = LUT[string.byte(s, i)], LUT[string.byte(s, i + 1)]
        local c = LUT[string.byte(s, i + 2)] or 0
        local d = LUT[string.byte(s, i + 3)] or 0
        buffer.writeu8(out, w,     a * 4 + b // 16)
        buffer.writeu8(out, w + 1, (b % 16) * 16 + c // 4)
        buffer.writeu8(out, w + 2, (c % 4) * 64 + d)
        w += 3
        i += 4
        if i % 200000 == 1 then task.wait() end
    end
    return out, w
end

local src = readfile(SRC)
local open, close = src:find("GLB_DATA%s*=%s*(%[=*%[)")
assert(open, "GLB_DATA not found")
local eq = src:sub(open, close):match("%[(=*)%[") or ""
local bodyEnd = src:find("]" .. eq .. "]", close + 1, true) - 1
local payload = src:sub(close + 1, bodyEnd)

print("payload chars: " .. #payload)
local buf, len = b64decode(payload)
writefile(AS .. "model.glb", buffer.tostring(buf, 0, len))
print("wrote model.glb (" .. len .. " bytes)")

local jl = buffer.readu32(buf, 12)
local json = HS:JSONDecode(buffer.tostring(buf, 20, jl):gsub("%z+$", ""))
local binStart = 20 + jl + 8
for i, img in ipairs(json.images) do
    local bv = json.bufferViews[img.bufferView + 1]
    local off = binStart + (bv.byteOffset or 0)
    writefile(AS .. "tex" .. i .. ".png", buffer.tostring(buf, off, bv.byteLength))
    print("wrote tex" .. i .. ".png (" .. bv.byteLength .. " bytes)")
end
print("done")
EOF