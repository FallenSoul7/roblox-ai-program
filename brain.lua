local CONFIG = require(script.Parent.config)
local H = require(script.Parent.http)
local HS = game:GetService("HttpService")

local SYSTEM = [[You are the motor cortex of one Roblox avatar. JSON only, no prose.

{"think":"max 10 words","actions":[...],"done":true|false}

Actions:
{"glide":[fwd,side]}   studs, negative fwd = back
{"turn":degrees}       negative = left
{"rise":studs}         up or down
{"pose":{"leftarm":[x,y,z],"rightarm":[x,y,z],"head":[x,y,z],"torso":[x,y,z],"leftleg":[x,y,z],"rightleg":[x,y,z]}}
                       degrees, holds until changed, [0,0,0] is neutral
{"reset":true}         all limbs neutral
{"say":"text"}         short, chat visible
{"wait":seconds}
{"look":true}          request a vision description of what is in front

Rules: max 5 actions. done=true when the command is complete. Keep glide under 40.
Walking does not animate legs; pose them only when asked. Speak briefly and like a person.]]

local B = { history = {}, fails = 0 }

local function parse(text)
    local s = text:find("{")
    if not s then return nil end
    local e = text:reverse():find("}")
    if not e then return nil end
    local ok, plan = pcall(HS.JSONDecode, HS, text:sub(s, #text - e + 1))
    if ok then return plan end
end

function B.vision(shot, prompt)
    if not CONFIG.VISION or CONFIG.GEMINI_KEY == "" then return "vision unavailable" end
    local ok, body = H.post(
        "https://generativelanguage.googleapis.com/v1beta/models/" .. CONFIG.GEMINI_MODEL ..
        ":generateContent?key=" .. CONFIG.GEMINI_KEY,
        { ["Content-Type"] = "application/json" },
        HS:JSONEncode({
            contents = { { parts = {
                { text = prompt .. "\nDescribe only what is visible and its direction relative to the camera. Under 60 words." },
                { inlineData = { mimeType = "image/jpeg", data = shot } },
            } } },
            generationConfig = { temperature = 0.2, maxOutputTokens = 200 },
        }))
    if not ok then return "vision failed: " .. tostring(body) end
    local ok2, data = pcall(HS.JSONDecode, HS, body)
    if not ok2 then return "vision unparsed" end
    local cand = data.candidates and data.candidates[1]
    local part = cand and cand.content and cand.content.parts and cand.content.parts[1]
    return (part and part.text) or "vision empty"
end

function B.step(state, command)
    local msgs = { { role = "system", content = SYSTEM } }
    for _, m in ipairs(B.history) do table.insert(msgs, m) end
    table.insert(msgs, { role = "user", content = HS:JSONEncode(state) .. "\nCOMMAND: " .. command })

    local model = B.fails >= 2 and CONFIG.GROQ_ESC or CONFIG.GROQ_MODEL
    local ok, body = H.post("https://api.groq.com/openai/v1/chat/completions", {
        ["Authorization"] = "Bearer " .. CONFIG.GROQ_KEY,
        ["Content-Type"] = "application/json",
    }, HS:JSONEncode({
        model = model,
        messages = msgs,
        temperature = CONFIG.TEMPERATURE,
        max_tokens = CONFIG.MAX_TOKENS,
        response_format = { type = "json_object" },
    }))

    if not ok then return nil, body end

    local ok2, data = pcall(HS.JSONDecode, HS, body)
    local text = ok2 and data.choices and data.choices[1].message.content
    if not text then return nil, "empty response" end

    local plan = parse(text)
    if not plan or not plan.actions then
        B.fails += 1
        return nil, "malformed json"
    end

    B.fails = 0
    table.insert(B.history, { role = "assistant", content = text })
    while #B.history > 8 do table.remove(B.history, 1) end
    return plan
end

function B.reset() B.history, B.fails = {}, 0 end

return B
EOF