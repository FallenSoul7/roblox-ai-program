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

-- ============================ Compact AI chat bar ============================

-- A second, wide+short bar that acts as a chat toggle. Clicking "Chat" opens
-- a command input box; submitting runs the command through the existing
-- execute(cmd) path. A "Bring" button teleports the avatar root in front of
-- the camera. The "X" button removes the UI entirely.

local function bringAvatar()
	local cam = workspace.CurrentCamera
	if not rig or not rig.root or not cam then return end
	rig.root.CFrame = cam.CFrame * CFrame.new(0, 0, -8)
end

local barGui = Instance.new("ScreenGui")
barGui.Name = "AIChatBar"
barGui.ResetOnSpawn = false
barGui.Parent = (gethui and gethui()) or Players.LocalPlayer:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.Size = UDim2.fromOffset(420, 40)
bar.Position = UDim2.new(0.5, -210, 0, 10)
bar.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
bar.BackgroundTransparency = 0.1
bar.BorderSizePixel = 0
bar.Active = true
bar.Parent = barGui
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 8)

local function barBtn(name, text, x, bg)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(94, 30)
	b.Position = UDim2.new(0, x, 0.5, -15)
	b.Text = text
	b.TextColor3 = Color3.fromRGB(230, 230, 240)
	b.TextSize = 13
	b.Font = Enum.Font.Code
	b.BackgroundColor3 = bg or Color3.fromRGB(28, 28, 36)
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Parent = bar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local chatBtn = barBtn("Chat", "Chat", 10)
local bringBtn = barBtn("Bring", "Bring", 112)

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "Close"
closeBtn.Size = UDim2.fromOffset(28, 28)
closeBtn.Position = UDim2.new(1, -36, 0.5, -14)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.fromRGB(200, 200, 210)
closeBtn.TextSize = 14
closeBtn.Font = Enum.Font.Code
closeBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
closeBtn.BorderSizePixel = 0
closeBtn.AutoButtonColor = false
closeBtn.Parent = bar
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

-- Chat input panel (shown when Chat is pressed).
local input = Instance.new("Frame")
input.Name = "Input"
input.Size = UDim2.fromOffset(420, 72)
input.Position = UDim2.new(0.5, -210, 0, 58)
input.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
input.BackgroundTransparency = 0.1
input.BorderSizePixel = 0
input.Visible = false
input.Parent = barGui
Instance.new("UICorner", input).CornerRadius = UDim.new(0, 8)

local box2 = Instance.new("TextBox")
box2.Name = "Box"
box2.Size = UDim2.new(1, -102, 0, 32)
box2.Position = UDim2.new(0, 10, 0, 12)
box2.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
box2.BorderSizePixel = 0
box2.Font = Enum.Font.Code
box2.TextSize = 13
box2.TextColor3 = Color3.fromRGB(230, 230, 240)
box2.PlaceholderText = "command..."
box2.ClearTextOnFocus = false
box2.Parent = input
Instance.new("UICorner", box2).CornerRadius = UDim.new(0, 6)

local send = Instance.new("TextButton")
send.Name = "Send"
send.Size = UDim2.fromOffset(86, 32)
send.Position = UDim2.new(1, -96, 0, 12)
send.Text = "Send"
send.TextColor3 = Color3.fromRGB(230, 230, 240)
send.TextSize = 13
send.Font = Enum.Font.Code
send.BackgroundColor3 = Color3.fromRGB(110, 190, 255)
send.BorderSizePixel = 0
send.AutoButtonColor = false
send.Parent = input
Instance.new("UICorner", send).CornerRadius = UDim.new(0, 6)

local open = false
local function setInput(v)
	open = v
	input.Visible = v
	if v then box2:CaptureFocus() end
end

chatBtn.MouseButton1Click:Connect(function()
	setInput(not open)
end)

send.MouseButton1Click:Connect(function()
	local t = box2.Text
	box2.Text = ""
	if t ~= "" then task.spawn(execute, t) end
	setInput(false)
end)

box2.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		local t = box2.Text
		box2.Text = ""
		if t ~= "" then task.spawn(execute, t) end
		setInput(false)
	end
end)

bringBtn.MouseButton1Click:Connect(bringAvatar)

closeBtn.MouseButton1Click:Connect(function()
	barGui:Destroy()
end)
EOF