local BRAIN_URL = "https://raw.githubusercontent.com/LinhNah0308/testerhub/main/brain_obf.lua"

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "W-azure Auto Bounty",
        Text = "Đang tải hệ thống...",
        Duration = 3
    })
end)

local success, code = pcall(function()
    return game:HttpGet(BRAIN_URL)
end)

if success and code and code ~= "" then
    local execSuccess, execErr = pcall(function()
        local func = loadstring(code)
        if not func then error("Code không hợp lệ hoặc bị lỗi cú pháp!") end
        func()
    end)
    
    if not execSuccess then
        warn("[AutoBounty] Lỗi bên trong Brain: " .. tostring(execErr))
        game.Players.LocalPlayer:Kick("Lỗi Brain: " .. tostring(execErr))
    end
else
    warn("[AutoBounty] Lỗi tải file từ GitHub: " .. tostring(code))
    game.Players.LocalPlayer:Kick("Không thể tải Brain từ GitHub. Hãy kiểm tra lại Link Raw!")
end
