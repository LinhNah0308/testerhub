local BRAIN_URL = "https://raw.githubusercontent.com/LinhNah0308/testerhub/main/brain_obf.lua"

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "W-azure Auto Bounty",
        Text = "Dang tai he thong...",
        Duration = 3
    })
end)

local function fetchUrl(url)
    local body = nil
    pcall(function()
        if syn and syn.request then
            local res = syn.request({Url = url, Method = "GET"})
            body = res.Body
        elseif http_request then
            local res = http_request({Url = url, Method = "GET"})
            body = res.Body
        elseif request then
            local res = request({Url = url, Method = "GET"})
            body = res.Body
        else
            body = game:HttpGet(url)
        end
    end)
    return body
end

local code = fetchUrl(BRAIN_URL)

if code and code ~= "" then
    local execSuccess, execErr = pcall(function()
        local func = loadstring(code)
        if not func then error("Code khong hop le!") end
        func()
    end)
    
    if not execSuccess then
        warn("[AutoBounty] Loi Brain: " .. tostring(execErr))
    end
else
    warn("[AutoBounty] Loi tai file tu GitHub: Khong the lay du lieu!")
end
