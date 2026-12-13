local ROOT = "/Delta/scripts/venice/"

local function secret(name)
    local p = ROOT .. name
    if isfile and isfile(p) then
        return (readfile(p):gsub("%s+$", ""))
    end
    return ""
end

return {
    ROOT         = ROOT,
    GROQ_KEY     = secret("key.txt"),
    GEMINI_KEY   = secret("gemini.txt"),

    GROQ_MODEL   = "llama-3.1-8b-instant",
    GROQ_ESC     = "llama-3.3-70b-versatile",
    GEMINI_MODEL = "gemini-2.5-flash",

    VISION       = true,
    TEMPERATURE  = 0.55,
    MAX_TOKENS   = 320,
    REQUEST_GAP  = 1.6,
    MAX_STEPS    = 8,

    SPEED        = 14,
    TURN_RATE    = 200,
    PERCEPTION   = 60,
    SCALE        = 4.0,

    HIDE_CHAR    = true,
    TEXTURES     = true,
}
EOF