local BRAIN_URL = "https://raw.githubusercontent.com/LinhNah0308/testerhub/refs/heads/main/brain_obf.lua"

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "W-azure Auto Bounty",
        Text = "Loading ScriptHub system...",
        Duration = 3
    })
end)

local success, err = pcall(function()
    local code = game:HttpGet(BRAIN_URL)
    loadstring(code)()
end)

if not success then
    warn("[AutoBounty] Error System: " .. tostring(err))
end
