local AS = game:GetService("AssetService")
local CONFIG = require(script.Parent.config)
local GLB = require(script.Parent.glb)

local Rig = {}
local CHUNK = 15000

local REGIONS = {
    { key = "torso", bone = "Spine_83",     parent = nil,     match = { "Pelvis", "Spine", "Clavicle" } },
    { key = "head",  bone = "Head1_40",     parent = "torso", match = { "Head1", "Neck1", "Eye_", "Hair", "Ears", "Halo" } },
    { key = "larm",  bone = "L_UpperArm_78", parent = "torso", match = { "L_UpperArm", "L_Forearm", "L_Hand", "L_Finger" } },
    { key = "rarm",  bone = "R_UpperArm_59", parent = "torso", match = { "R_UpperArm", "R_Forearm", "R_Hand", "R_Finger" } },
    { key = "lleg",  bone = "L_Thigh_3",    parent = "torso", match = { "L_Thigh", "L_Calf", "L_Foot", "L_Toe" } },
    { key = "rleg",  bone = "R_Thigh_7",    parent = "torso", match = { "R_Thigh", "R_Calf", "R_Foot", "R_Toe" } },
}

local LABEL = { torso = "Torso", head = "Head", larm = "Left Arm", rarm = "Right Arm", lleg = "Left Leg", rleg = "Right Leg" }

local function regionFor(boneName)
    for _, r in ipairs(REGIONS) do
        for _, m in ipairs(r.match) do
            if boneName:find(m, 1, true) then return r.key end
        end
    end
    return "torso"
end

local function worldBuilder(gltf)
    local parents = {}
    for pi, n in ipairs(gltf.nodes) do
        for _, c in ipairs(n.children or {}) do parents[c] = pi end
    end
    local cache = {}
    local function world(i)
        if cache[i] then return cache[i] end
        local n = gltf.nodes[i + 1]
        local t = n.translation or { 0, 0, 0 }
        local r = n.rotation or { 0, 0, 0, 1 }
        local cf = CFrame.new(t[1], t[2], t[3], r[1], r[2], r[3], r[4])
        local p = parents[i]
        cache[i] = p and (world(p) * cf) or cf
        return cache[i]
    end
    return world
end

local function textureFor(gltf, materialIndex, cache)
    if not CONFIG.TEXTURES or not materialIndex then return nil end
    if cache[materialIndex] ~= nil then return cache[materialIndex] or nil end
    cache[materialIndex] = false
    local mat = gltf.materials[materialIndex + 1]
    local tex = mat and mat.pbrMetallicRoughness and mat.pbrMetallicRoughness.baseColorTexture
    if not tex then return nil end
    local img = gltf.textures[tex.index + 1]
    local src = img and img.source
    if not src then return nil end
    local path = CONFIG.ROOT .. "assets/tex" .. (src + 1) .. ".png"
    if not isfile(path) then return nil end
    local ok, id = pcall(getcustomasset, path)
    if ok and id then
        cache[materialIndex] = id
        return id
    end
    return nil
end

function Rig.build()
    local gltf, bin = GLB.load(CONFIG.ROOT .. "assets/model.glb")
    local world = worldBuilder(gltf)
    local S, XF = CONFIG.SCALE, CFrame.Angles(0, -math.pi / 2, 0)

    local model = Instance.new("Model")
    model.Name = "VeniceAvatar"

    local root = Instance.new("Part")
    root.Name = "Root"
    root.Size = Vector3.new(2, 2, 1)
    root.Anchored = true
    root.CanCollide = false
    root.Transparency = 1
    root.CFrame = CFrame.new(0, 5, 0)
    root.Parent = model

    local parts = {}
    for _, r in ipairs(REGIONS) do
        local idx
        for i, n in ipairs(gltf.nodes) do
            if n.name and n.name:find(r.bone, 1, true) then idx = i - 1 break end
        end
        if not idx then warn("bone not found: " .. r.bone) end

        local p = Instance.new("Part")
        p.Name = LABEL[r.key]
        p.Size = Vector3.new(0.4, 0.4, 0.4)
        p.Transparency = 1
        p.CanCollide = false
        p.Massless = true
        p.Anchored = false
        p.Parent = model

        if idx then
            local w = world(idx)
            p.CFrame = XF * CFrame.new(w.Position * S) * (w - w.Position)
        end

        local parentPart = (r.parent and parts[r.parent]) or root
        local m = Instance.new("Motor6D")
        m.Name = r.key
        m.Part0, m.Part1 = parentPart, p
        m.C0 = parentPart.CFrame:Inverse() * p.CFrame
        m.C1 = CFrame.identity
        m.Parent = parentPart
        parts[r.key] = p
    end

    local texCache = {}

    for meshIndex, meshDef in ipairs(gltf.meshes) do
        local prim = meshDef.primitives[1]
        local attrs = prim.attributes
        if attrs.POSITION and attrs.JOINTS_0 and attrs.WEIGHTS_0 and prim.indices then
            local pb, pBase, pCount, _, pStride, pRead = GLB.accessor(gltf, bin, attrs.POSITION)
            local nb, nBase, _, _, nStride, nRead = GLB.accessor(gltf, bin, attrs.NORMAL)
            local ub, uBase, _, _, uStride, uRead = GLB.accessor(gltf, bin, attrs.TEXCOORD_0)
            local jb, jBase, _, _, jStride, jRead = GLB.accessor(gltf, bin, attrs.JOINTS_0)
            local wb, wBase, _, _, wStride, wRead = GLB.accessor(gltf, bin, attrs.WEIGHTS_0)
            local ib, iBase, iCount, _, iStride, iRead = GLB.accessor(gltf, bin, prim.indices)

            local region = table.create(pCount)
            for v = 0, pCount - 1 do
                local best, bestW = 0, -1
                for k = 0, 3 do
                    local wt = wRead(wb, wBase + v * wStride + k * 4)
                    if wt > bestW then
                        bestW, best = wt, jRead(jb, jBase + v * jStride + k * 2)
                    end
                end
                local nodeName = gltf.nodes[gltf.skins[1].joints[best + 1] + 1].name
                region[v] = regionFor(nodeName)
            end

            local tris = {}
            for _, r in ipairs(REGIONS) do tris[r.key] = {} end
            for t = 0, iCount // 3 - 1 do
                local a = iRead(ib, iBase + t * 3 * iStride)
                local b = iRead(ib, iBase + (t * 3 + 1) * iStride)
                local c = iRead(ib, iBase + (t * 3 + 2) * iStride)
                local ra, rb, rc = region[a], region[b], region[c]
                local pick = ra
                if rb == rc then pick = rb elseif ra == rb then pick = ra elseif ra == rc then pick = ra end
                table.insert(tris[pick], { a, b, c })
            end

            local texture = textureFor(gltf, prim.material, texCache)

            for key, list in pairs(tris) do
                for start = 1, #list, CHUNK do
                    local stop = math.min(start + CHUNK - 1, #list)
                    local em = AS:CreateEditableMesh()
                    local map, ids, n = {}, table.create((stop - start + 1) * 3), 0

                    for t = start, stop do
                        for k = 1, 3 do
                            local g = list[t][k]
                            local id = map[g]
                            if not id then
                                local o = g * pStride
                                local pos = XF * (Vector3.new(
                                    pRead(pb, pBase + o),
                                    pRead(pb, pBase + o + 4),
                                    pRead(pb, pBase + o + 8)) * S)
                                id = em:AddVertex(pos)
                                if attrs.NORMAL then
                                    em:SetVertexNormal(id, Vector3.new(
                                        nRead(nb, nBase + g * nStride),
                                        nRead(nb, nBase + g * nStride + 4),
                                        nRead(nb, nBase + g * nStride + 8)))
                                end
                                if attrs.TEXCOORD_0 then
                                    em:SetVertexUV(id, Vector2.new(
                                        uRead(ub, uBase + g * uStride),
                                        1 - uRead(ub, uBase + g * uStride + 4)))
                                end
                                map[g] = id
                            end
                            n += 1
                            ids[n] = id
                        end
                    end
                    for t = 1, n, 3 do em:AddTriangle(ids[t], ids[t + 1], ids[t + 2]) end

                    local ok, part = pcall(AS.CreateMeshPartAsync, AS, Content.fromObject(em), {
                        CollisionFidelity = Enum.CollisionFidelity.Box,
                        RenderFidelity = Enum.RenderFidelity.Precise,
                    })
                    em:Destroy()

                    if ok then
                        part.Name = key .. "_" .. meshIndex
                        part.Anchored = false
                        part.CanCollide = false
                        part.Massless = true
                        pcall(function() part.DoubleSided = true end)
                        if texture then pcall(function() part.TextureID = texture end) end
                        part.CFrame = CFrame.identity
                        part.Parent = model

                        local bp = parts[key]
                        if bp then
                            local w = Instance.new("Weld")
                            w.Part0, w.Part1 = bp, part
                            w.C0 = bp.CFrame:Inverse()
                            w.Parent = bp
                        end
                    else
                        warn("mesh " .. meshIndex .. " chunk failed: " .. tostring(part))
                    end
                    task.wait()
                end
            end
        end
    end

    model.Parent = workspace

    local plr = game:GetService("Players").LocalPlayer
    if CONFIG.HIDE_CHAR and plr.Character then
        for _, d in ipairs(plr.Character:GetDescendants()) do
            if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
        end
    end

    return { model = model, root = root, parts = parts }
end

return Rig
EOF