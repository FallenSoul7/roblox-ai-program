local CONFIG = require(script.Parent.config)
local RS = game:GetService("RunService")

local A = {}
local st

function A.bind(r) st = r end

local function lerp(motor, goal, dur)
    local from = motor.C0
    local t0 = os.clock()
    while true do
        local a = math.min((os.clock() - t0) / dur, 1)
        motor.C0 = from:Lerp(goal, a)
        if a >= 1 then break end
        RS.Heartbeat:Wait()
    end
end

function A.turn(deg)
    local left = math.rad(deg or 0)
    while math.abs(left) > 0.01 do
        local s = math.clamp(math.rad(CONFIG.TURN_RATE) * RS.Heartbeat:Wait(), -math.abs(left), math.abs(left))
        st.root.CFrame *= CFrame.Angles(0, s, 0)
        left -= s
    end
end

function A.glide(d)
    local fwd, side = d[1] or 0, d[2] or 0
    local v = Vector3.new(side, 0, -fwd)
    local dist = v.Magnitude
    if dist < 0.01 then return end
    local dir = st.root.CFrame:VectorToWorldSpace(v.Unit)
    local done = 0
    while done < dist do
        local step = math.min(CONFIG.SPEED * RS.Heartbeat:Wait(), dist - done)
        st.root.CFrame += dir * step
        done += step
    end
end

function A.rise(h)
    st.root.CFrame += Vector3.new(0, h or 0, 0)
end

function A.pose(t)
    for key, ang in pairs(t) do
        local p = st.parts[key]
        local m = p and p:FindFirstChildWhichIsA("Motor6D")
        if m then
            lerp(m, m.C0.Rotation * CFrame.Angles(
                math.rad(ang[1] or 0), math.rad(ang[2] or 0), math.rad(ang[3] or 0)), 0.25)
        end
    end
end

function A.reset()
    for _, p in pairs(st.parts) do
        local m = p:FindFirstChildWhichIsA("Motor6D")
        if m then lerp(m, m.C0.Rotation, 0.3) end
    end
end

function A.say(t)
    pcall(function()
        game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(t, "All")
    end)
end

function A.wait(s) task.wait(s or 0.5) end

function A.run(list)
    for _, act in ipairs(list) do
        for name, arg in pairs(act) do
            local fn = A[name:lower()]
            if fn then
                if type(arg) == "table" then fn(arg) else fn(arg) end
            end
        end
    end
end

return A
EOF