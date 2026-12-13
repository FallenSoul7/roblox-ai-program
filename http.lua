local CONFIG = require(script.Parent.config)
local req = (syn and syn.request) or (http and http.request) or request or http_request
assert(req, "this executor has no HTTP function")

local H = {}
local last = 0

function H.post(url, headers, body)
    local gap = CONFIG.REQUEST_GAP - (os.clock() - last)
    if gap > 0 then task.wait(gap) end
    last = os.clock()

    for attempt = 1, 3 do
        local ok, res = pcall(req, { Url = url, Method = "POST", Headers = headers, Body = body })
        if ok and res and res.StatusCode == 200 then
            return true, res.Body
        end
        local code = (ok and res and res.StatusCode) or 0
        if code == 429 or code >= 500 then
            task.wait(2 ^ attempt)
        else
            return false, (res and res.Body) or tostring(res)
        end
    end
    return false, "retries exhausted"
end

function H.get(url)
    local ok, res = pcall(req, { Url = url, Method = "GET" })
    if ok and res and res.StatusCode == 200 then return res.Body end
end

return H
EOF