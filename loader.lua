local BRAIN_URL = "https://raw.githubusercontent.com/LinhNah0308/testerhub/main/brain_obf.lua"

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Tester Auto Bounty",
        Text = "Dang tai he thong...",
        Duration = 3
    })
end)

local success, code = pcall(function()
    return game:HttpGet(BRAIN_URL)
end)

if success and code and code ~= "" then
    local execSuccess, execErr = pcall(function()
        local func = loadstring(code)
        if not func then error("Code khong hop le hoac sai cu phap!") end
        func()
    end)
    
    if not execSuccess then
        warn("[AutoBounty] Loi Brain: " .. tostring(execErr))
    end
else
    warn("[AutoBounty] Loi tai file tu GitHub: " .. tostring(code))
end
