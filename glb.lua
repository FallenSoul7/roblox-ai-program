local HS = game:GetService("HttpService")
local G = {}

function G.load(path)
    local buf = buffer.fromstring(readfile(path))
    assert(buffer.readstring(buf, 0, 4) == "glTF", "not a GLB")
    local offset, json, bin = 12, nil, nil
    while offset < buffer.len(buf) do
        local n = buffer.readu32(offset)
        local typ = buffer.readu32(offset + 4)
        offset += 8
        if typ == 0x4E4F534A then
            json = HS:JSONDecode(buffer.tostring(buf, offset, n):gsub("%z+$", ""))
        elseif typ == 0x004E4942 then
            bin = buf
            bin._start = offset
        end
        offset += n
    end
    assert(json and bin, "GLB missing chunk")
    return json, bin
end

local SIZES = { [5126] = 4, [5125] = 4, [5123] = 2, [5121] = 1 }
local WIDTH = { SCALAR = 1, VEC2 = 2, VEC3 = 3, VEC4 = 4 }

local function reader(ctype)
    if ctype == 5126 then return buffer.readf32 end
    if ctype == 5125 then return buffer.readu32 end
    if ctype == 5123 then return buffer.readu16 end
    if ctype == 5121 then return buffer.readu8 end
    error("unsupported componentType " .. ctype)
end

function G.accessor(gltf, bin, id)
    local a = gltf.accessors[id + 1]
    local v = gltf.bufferViews[a.bufferView + 1]
    local w = WIDTH[a.type]
    local sz = SIZES[a.componentType]
    local base = bin._start + (v.byteOffset or 0) + (a.byteOffset or 0)
    return bin, base, a.count, w, v.byteStride or (w * sz), reader(a.componentType)
end

return G
EOF