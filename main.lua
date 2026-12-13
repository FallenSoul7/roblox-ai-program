local CONFIG = require(script.Parent.config)
local Rig = require(script.Parent.rig)
local Brain = require(script.Parent.brain)
local Actions = require(script.Parent.actions)
local Players = game:GetService("Players")
local HS = game:GetService("HttpService")

assert(isfile(CONFIG.ROOT .. "assets/model.glb"), "run extract.lua first")

local rig = Rig.build()
Actions.bind(rig)

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = (gethui and gethui()) or Players.LocalPlayer:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(340, 220)
frame.Position = UDim2.new(0, 20, 0.5, -110)
frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
frame.BackgroundTransparency = 0.1
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local log = Instance.new("ScrollingFrame")
log.Size = UDim2.new(1, -20, 1, -64)
log.Position = UDim2.fromOffset(10, 10)
log.BackgroundTransparency = 1
log.ScrollBarThickness = 3
log.CanvasSize = UDim2.new()
log.AutomaticCanvasSize = Enum.AutomaticSize.Y
log.Parent = frame
Instance.new("UIListLayout", log)

local function out(t, c)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, 15)
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.Code
    l.TextSize = 12
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3 = c or Color3.fromRGB(200, 200, 210)
    l.TextWrapped = true
    l.Text = t
    l.Parent = log
end

local box = Instance.new("TextBox")
box.Size = UDim2.new(1, -20, 0, 36)
box.Position = UDim2.new(0, 10, 1, -46)
box.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
box.BorderSizePixel = 0
box.Font = Enum.Font.Code
box.TextSize = 13
box.TextColor3 = Color3.fromRGB(230, 230, 240)
box.PlaceholderText = "command..."
box.ClearTextOnFocus = false
box.Parent = frame
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

local busy = false

local function snapshot()
    local near = {}
    for _, p in ipairs(Players:GetPlayers()) do
        local c = p.Character
        if c and c.PrimaryPart and p ~= Players.LocalPlayer then
            local d = (c.PrimaryPart.Position - rig.root.Position).Magnitude
            if d <= CONFIG.PERCEPTION then
                table.insert(near, { name = p.Name, dist = math.floor(d) })
            end
        end
    end
    local pos = rig.root.Position
    return { pos = { math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z) }, nearby = near }
end

local function shoot()
    if not (syn and syn.screenshot) then return nil end
    local ok, s = pcall(syn.screenshot)
    return ok and s or nil
end

local function execute(cmd)
    if busy then out("busy", Color3.fromRGB(255, 170, 60)) return end
    busy = true
    out("> " .. cmd, Color3.fromRGB(110, 190, 255))
    local state = snapshot()

    for _ = 1, CONFIG.MAX_STEPS do
        local plan, err = Brain.step(state, cmd)
        if not plan then
            out("! " .. tostring(err), Color3.fromRGB(255, 90, 90))
            break
        end
        if plan.think then out("  " .. plan.think, Color3.fromRGB(140, 140, 155)) end

        local acts = {}
        for _, a in ipairs(plan.actions) do
            if a.look then
                local shot = shoot()
                if shot then
                    out("  [vision]", Color3.fromRGB(150, 150, 200))
                    out("  " .. Brain.vision(shot, "The avatar stands at " .. HS:JSONEncode(state.pos)), Color3.fromRGB(150, 200, 150))
                else
                    out("  [no screenshot support]", Color3.fromRGB(180, 140, 90))
                end
            else
                table.insert(acts, a)
            end
        end

        local ok, e = pcall(Actions.run, acts)
        if not ok then out("! " .. tostring(e), Color3.fromRGB(255, 90, 90)) end

        if plan.done then break end
        state = snapshot()
    end
    busy = false
end

box.FocusLost:Connect(function(enter)
    if not enter then return end
    local t = box.Text
    box.Text = ""
    if t ~= "" then task.spawn(execute, t) end
end)

if CONFIG.GROQ_KEY == "" then
    out("! no key.txt at " .. CONFIG.ROOT, Color3.fromRGB(255, 90, 90))
else
    out("ready", Color3.fromRGB(120, 255, 160))
end
EOF