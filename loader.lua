repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer
assert(getgenv().Setting, "[AutoBounty] Thieu getgenv().Setting!")

getgenv().EXTRAS = getgenv().EXTRAS or {}
local S = getgenv().Setting
local EX = getgenv().EXTRAS

local TWEEN_SPEED = tonumber(EX.TweenSpeed) or 250
local TARGET_DIST = tonumber(EX.TargetDistance) or 28
local TIME_TO_KILL = tonumber(EX.TimeToKill) or 30
local DODGE_DIST = 30

local IGNORE_FRIENDS = S.IgnoreFriends == true
local PVP_ONLY = S.PvpOnly == true
local SAFE_MODE = S.SafeMode == true
local SAFE_MIN_HP = S.SafeModeHealth and tonumber(S.SafeModeHealth[1]) or 4500
local SAFE_MAX_PERCENT = S.SafeModeHealth and tonumber(S.SafeModeHealth[2]) or 65
local MY_TEAM_CFG = tostring(S.Team or "Pirate"):lower()

local ATK = S.AttackSetting or {}
local FORCE_MELEE = ATK.ForceMelee == true
local FORCE_MELEE_TIME = tonumber(ATK.ForceMeleeTime) or 3.5
local STOP_ATTACK = ATK.StopAttack == true
local STOP_ATTACK_HP = tonumber(ATK.StopAttackAtHealth) or 75
local FAST_ATTACK = ATK.FastAttack == true
local AUTO_SWITCH = ATK.AutoSwitchWeapons == true

local USKILL = S.UseSkillSetting and S.UseSkillSetting.LowHealthTargetCondition or {}
local LOW_HP_ENABLE = USKILL.Enable == true
local LOW_HP_TARGET = tonumber(USKILL.Health) or 30
local LOW_HP_DELAY_ENABLE = USKILL.DelayFirstTime and USKILL.DelayFirstTime[1] == true
local LOW_HP_DELAY_TIME = USKILL.DelayFirstTime and tonumber(USKILL.DelayFirstTime[2]) or 2
local LOW_HP_METHOD = USKILL.Method or "Normal"
local LOW_HP_WAIT = tonumber(USKILL.WaitTime) or 1.5

local THEME = EX.Theme and EX.Theme.Custom or {Enable = false, ImageUrl = ""}
local USE_THEME_IMG = THEME.Enable == true
local THEME_URL = THEME.ImageUrl

local FOLDER_NAME = "TestAutobounty"
local FILE_THEME = FOLDER_NAME .. "/ThemeURL.txt"
local FILE_BOUNTY = FOLDER_NAME .. "/TotalBounty.txt"
local FILE_IMG = FOLDER_NAME .. "/theme_img.png"

if makefolder and not isfolder(FOLDER_NAME) then pcall(makefolder, FOLDER_NAME) end
if isfile and isfile(FILE_THEME) then
    local success, content = pcall(readfile, FILE_THEME)
    if success and content and content ~= "" then THEME_URL = content end
elseif THEME_URL and THEME_URL ~= "" then
    pcall(writefile, FILE_THEME, THEME_URL)
end

local totalBounty = 0
if isfile and isfile(FILE_BOUNTY) then
    local success, content = pcall(readfile, FILE_BOUNTY)
    if success and tonumber(content) then totalBounty = tonumber(content) end
end
local function saveTotalBounty(val) if writefile then pcall(writefile, FILE_BOUNTY, tostring(val)) end end

local lastForceMelee, originalWeapon, lowHpDelayStart, lastWebhookTime = 0, nil, 0, 0
local lastHakiTime, lastRaceTime, lastWeaponSwitch = 0, 0, 0
local lastTeamCheck = 0

local function num(v, default)
    local n = tonumber(v)
    if n and n > 0 then return n end
    return default
end

local SZ_ENABLE = S.SafeZone and S.SafeZone.Enable == true
local SZ_LOW_HP = S.SafeZone and num(S.SafeZone.LowHealth, 4500) or 4500
local SZ_TP_Y = S.SafeZone and num(S.SafeZone["Teleport Y"], 8000) or 8000
local RS_CFG = S["Use random skill if player target low health"] or {}
local RS_ENABLE = RS_CFG.Enabled == true
local RS_LOW_HP = num(RS_CFG["Low Health"] or RS_CFG.LowHealth, 4000)
local CLICK_DELAY = num(S["Method Click"] and S["Method Click"]["Delay Click"], 0.3)
local AIM_PRED = num(S["Aim Prediction"], 0.5)

local USE_NUMBER = S["Method Use Skill"] and S["Method Use Skill"]["Use Number"] == true
local SPAM_DASH = S["Spam Dash"] == true
local DODGE_SKILL = S["Dodge Skill Player"] == true
local USE_SKILL_FAST = S["Use Skill Fast"] == true

local RACE_V3_ENABLE = S["Race V3"] and S["Race V3"].Enable == true
local RACE_V4_ENABLE = S["Race V4"] and S["Race V4"].Enable == true
local RACE_ENABLE = RACE_V3_ENABLE or RACE_V4_ENABLE

local REGION_CODE = {
    ["Singapore"] = "sg", ["United States"] = "us", ["Netherlands"] = "nl",
    ["Germany"] = "de", ["India"] = "in", ["Australia"] = "au",
}

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local currentTween, flyBV, lastClick, targetLock, targetSince = nil, nil, 0, nil, 0
local killedCache, lastBounty = {}, nil
local skipTargets = {}
local lastServerHop, hopFailCount = 0, 0
local sessionStart = tick()
local currentTargetName = "None"
local lastDodgeTime = 0

local inSafeMode = false
local safeModePos = nil
local lastSafeTick = 0
local lastHopAttempt = 0
local lastPvpCheck = 0
local pvpCache = {}
local lastPvpCacheUpdate = 0
local lastSkillTime = 0

-- =========================================================
-- HÀM QUÉT SIÊU CẤP TÌM CURRENT BOUNTY (FIX 100%)
-- =========================================================
local function getCurrentBounty()
    local player = LocalPlayer
    -- 1. Leaderstats
    local ls = player:FindFirstChild("leaderstats")
    if ls then
        local b = ls:FindFirstChild("Bounty") or ls:FindFirstChild("bounty")
        if b and (b:IsA("IntValue") or b:IsA("NumberValue")) then return b.Value end
    end
    -- 2. Data
    local data = player:FindFirstChild("Data")
    if data then
        local b = data:FindFirstChild("Bounty") or data:FindFirstChild("bounty")
        if b and (b:IsA("IntValue") or b:IsA("NumberValue")) then return b.Value end
    end
    -- 3. Attributes
    local attrBounty = player:GetAttribute("Bounty") or player:GetAttribute("bounty")
    if attrBounty then return attrBounty end
    -- 4. Deep Scan
    for _, v in pairs(player:GetDescendants()) do
        if (v:IsA("IntValue") or v:IsA("NumberValue")) and v.Name:lower():find("bounty") then
            return v.Value
        end
    end
    return 0
end

-- =========================================================
-- AUTO CHOOSE TEAM (Quét UI, Click chuột ảo)
-- =========================================================
local function autoChooseTeam()
    if LocalPlayer:GetAttribute("Team") and LocalPlayer:GetAttribute("Team") ~= "" then return end 
    if tick() - lastTeamCheck < 2 then return end
    lastTeamCheck = tick()
    
    local targetTeamName = (MY_TEAM_CFG == "marine") and "marine" or "pirate"
    
    -- Quét cả PlayerGui và CoreGui (Màn hình chọn Phe thường nằm ở CoreGui)
    local guis = {LocalPlayer:FindFirstChild("PlayerGui"), game:GetService("CoreGui")}
    
    for _, gui in ipairs(guis) do
        if gui then
            for _, obj in ipairs(gui:GetDescendants()) do
                if obj:IsA("TextButton") or obj:IsA("ImageButton") then
                    local text = tostring(obj.Text or ""):lower()
                    local name = tostring(obj.Name):lower()
                    
                    -- Nếu nút có chữ Pirate hoặc Marine (hoặc tên tương ứng)
                    if text:find(targetTeamName) or name:find(targetTeamName) then
                        pcall(function()
                            -- Giả lập click
                            if VirtualUser then
                                local pos = obj.AbsolutePosition + (obj.AbsoluteSize / 2)
                                VirtualUser:Button1Down(Vector2.new(pos.X, pos.Y))
                                VirtualUser:Button1Up(Vector2.new(pos.X, pos.Y))
                            end
                            obj:Activate()
                        end)
                        return
                    end
                end
            end
        end
    end
end
-- =========================================================

local function loadImageFromUrl(url)
    if not url or url == "" then return nil end
    if url:match("^rbxassetid://") then return url end
    if not (writefile and (getcustomasset or getsynasset) and game.HttpGet) then return nil end
    local success, response = pcall(function() return game:HttpGet(url) end)
    if not success or not response then return nil end
    local writeSuccess = pcall(function() writefile(FILE_IMG, response) end)
    if not writeSuccess then return nil end
    local ok, assetId = pcall(getcustomasset or getsynasset, FILE_IMG)
    if ok then return assetId end
    return nil
end

pcall(function()
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        if not checkcaller() then
            local mLower = tostring(method):lower()
            if mLower == "kick" and (self == LocalPlayer or self == Players or self == game) then return nil end
        end
        return oldNamecall(self, ...)
    end)
end)

local function getChar() return LocalPlayer.Character end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function getTool() local c = getChar(); return c and c:FindFirstChildOfClass("Tool") end
local function getFruit(p)
    local c = p.Character; if not c then return nil end
    for _, v in pairs(c:GetChildren()) do
        if v:IsA("Tool") and (v.Name:lower():find("fruit") or v:GetAttribute("FruitId")) then return v.Name end
    end
end

local function createHover()
    local hrp = getHRP(); if not hrp then return end
    if not flyBV then
        flyBV = Instance.new("BodyVelocity")
        flyBV.Name = "AutoBountyFly"
        flyBV.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        flyBV.Velocity = Vector3.new(0, 0, 0)
        flyBV.Parent = hrp
    elseif flyBV.Parent ~= hrp then
        flyBV.Parent = hrp
    end
end

local function removeHover()
    if flyBV then flyBV:Destroy() flyBV = nil end
    local hum = getHum(); if hum then hum.PlatformStand = false end
end

local function smoothTween(targetPos, speed)
    local hrp = getHRP(); local hum = getHum()
    if not hrp then return end
    if hum then hum.PlatformStand = true end
    createHover()
    
    if currentTween then currentTween() currentTween = nil end
    
    local startPos = hrp.Position
    local distance = (startPos - targetPos).Magnitude
    if distance < 5 then return end
    
    local steps = math.ceil(distance / 15)
    local currentStep = 0
    
    local connection
    connection = RunService.Heartbeat:Connect(function()
        if not getHRP() or currentStep >= steps then
            if connection then connection:Disconnect() end
            currentTween = nil
            return
        end
        currentStep = currentStep + 1
        local alpha = currentStep / steps
        local newPos = startPos:Lerp(targetPos, alpha)
        hrp.CFrame = CFrame.lookAt(newPos, newPos + hrp.CFrame.LookVector)
        if flyBV then flyBV.Velocity = Vector3.new(0,0,0) end
    end)
    currentTween = function() connection:Disconnect() end
end

local function stopTween()
    if currentTween then currentTween() currentTween = nil end
    removeHover()
end

local function safeTeleport(targetPos)
    stopTween()
    local hrp = getHRP(); if not hrp then return end
    local distance = (hrp.Position - targetPos).Magnitude
    
    if distance < 50 then
        hrp.CFrame = CFrame.new(targetPos)
    else
        local steps = math.ceil(distance / 50)
        for i = 1, steps do
            if not getHRP() then break end
            local alpha = i / steps
            hrp.CFrame = CFrame.new(hrp.Position:Lerp(targetPos, alpha))
            task.wait(0.01)
        end
    end
end

local function formatNumber(n)
    local i, j, minus = tostring(math.floor(n)):find("^%-?(%d+)()")
    if i then
        local formatted = minus:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return formatted
    end
    return tostring(n)
end

local function teamMatch(strA, strB)
    if not strA or not strB then return false end
    strA = strA:lower(); strB = strB:lower()
    return strA:find(strB) ~= nil or strB:find(strA) ~= nil
end

local function isCombat()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, v in ipairs(pg:GetDescendants()) do
            if v:IsA("TextLabel") and v.Visible and v.Text ~= "" then
                if v.Text:lower():find("in combat") then return true end
            end
        end
    end
    return false
end

local function enablePvP()
    local state = LocalPlayer:GetAttribute("PvpState")
    if state == true then return end
    pcall(function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if pg then
            local main = pg:FindFirstChild("Main")
            if main then
                local btn = main:FindFirstChild("Pvp")
                if btn then btn:Activate() end
            end
        end
    end)
    pcall(function()
        VirtualUser:Button1Down(Vector2.new(0,0))
        VirtualUser:Button1Up(Vector2.new(0,0))
    end)
end

local function isPvpEnabled(p)
    if not PVP_ONLY then return true end
    if tick() - lastPvpCacheUpdate > 2 then pvpCache = {}; lastPvpCacheUpdate = tick() end
    if pvpCache[p] ~= nil then return pvpCache[p] end

    local isPvp = false
    local foundInfo = false
    pcall(function()
        local attr1 = p:GetAttribute("PvpState")
        if attr1 ~= nil then isPvp = attr1; foundInfo = true return end
        local pg = p:FindFirstChild("PlayerGui")
        if pg then
            local main = pg:FindFirstChild("Main")
            if main then
                local pvpBtn = main:FindFirstChild("Pvp")
                if pvpBtn and pvpBtn:IsA("ImageButton") then
                    if pvpBtn.Image == "rbxassetid://3223783427" then isPvp = false else isPvp = true end
                    foundInfo = true
                end
            end
        end
    end)
    if not foundInfo then isPvp = true end
    pvpCache[p] = isPvp
    return isPvp
end

local function hasFriendInServer()
    if not IGNORE_FRIENDS then return false end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local ok, isFriend = pcall(function() return LocalPlayer:IsFriendsWith(p.UserId) end)
            if ok and isFriend then return true end
        end
    end
    return false
end

local VK = { Z=90, X=88, C=67, V=86, F=70, Y=89, Q=81, P=80, J=74, ONE=49, TWO=50, THREE=51, FOUR=52, FIVE=53, SIX=54, SEVEN=55, EIGHT=56, NINE=57 }
local function pressKey(k, hold)
    hold = tonumber(hold) or 0.1
    local v = VK[k] or (type(k) == "number" and k or nil)
    if not v then return end
    pcall(function()
        if keypress and keyrelease then keypress(v); task.wait(hold); keyrelease(v) end
    end)
end

local function isMelee(t) return (t.ToolTip and t.ToolTip:lower():find("melee")) or t.Name:match("Combat") or t:FindFirstChild("Punch") end
local function isGun(t) return (t.ToolTip and t.ToolTip:lower():find("gun")) or t.Name:match("Gun") end
local function isSword(t) return (t.ToolTip and t.ToolTip:lower():find("sword")) or t.Name:match("Sword") end
local function isFruit(t) return t.Name:lower():find("fruit") or t:GetAttribute("FruitId") end

local function autoHaki()
    if tick() - lastHakiTime > 2 then lastHakiTime = tick(); pressKey("J", 0.1) end
end

local function autoRace()
    if not RACE_ENABLE then return end
    if tick() - lastRaceTime > 3 then lastRaceTime = tick(); pressKey("Y", 0.1) end
end

local function autoEquipWeapon()
    local char, hum = getChar(), getHum(); if not char or not hum then return end
    
    local now = tick()
    if tick() - lastWeaponSwitch < 3 then return end
    lastWeaponSwitch = now
    
    local weaponOrder = {"Melee", "Blox Fruit", "Sword", "Gun"}
    local availableWeapons = {}
    
    for _, weaponType in ipairs(weaponOrder) do
        local cfg = S.Weapons[weaponType]
        if cfg and cfg.Enable then
            local searchIn = {char, LocalPlayer:FindFirstChild("Backpack")}
            for _, container in ipairs(searchIn) do
                if container then
                    for _, tool in ipairs(container:GetChildren()) do
                        if tool:IsA("Tool") then
                            local isMatch = false
                            if weaponType == "Melee" and isMelee(tool) then isMatch = true
                            elseif weaponType == "Gun" and isGun(tool) then isMatch = true
                            elseif weaponType == "Sword" and isSword(tool) then isMatch = true
                            elseif weaponType == "Blox Fruit" and isFruit(tool) then isMatch = true end
                            
                            if isMatch then table.insert(availableWeapons, tool) end
                        end
                    end
                end
            end
        end
    end
    
    if #availableWeapons == 0 then return end
    local currentTool = getTool()
    local targetWeapon = nil
    
    if AUTO_SWITCH then
        if currentTool then
            for i, v in ipairs(availableWeapons) do
                if v == currentTool then
                    targetWeapon = availableWeapons[(i % #availableWeapons) + 1]
                    break
                end
            end
        end
        if not targetWeapon then targetWeapon = availableWeapons[1] end
    else
        if currentTool and table.find(availableWeapons, currentTool) then return end
        targetWeapon = availableWeapons[1]
    end
    
    if targetWeapon and currentTool ~= targetWeapon then
        if targetWeapon.Parent ~= char then hum:EquipTool(targetWeapon) end
    end
end

local function clickAllowed()
    local t = getTool(); if not t then return false end
    local M = S["Method Click"] or {}
    if M["Click Melee"] and isMelee(t) then return true end
    if M["Click Gun"] and isGun(t) then return true end
    if M["Click Sword"] and isSword(t) then return true end
    if M["Click Fruit"] and isFruit(t) then return true end
    return false
end

local function isEnemy(p)
    if p == LocalPlayer then return false end
    local c = p.Character; if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid"); if not h or h.Health <= 0 then return false end
    if not isPvpEnabled(p) then return false end
    if IGNORE_FRIENDS then
        local ok, isFriend = pcall(function() return LocalPlayer:IsFriendsWith(p.UserId) end)
        if ok and isFriend then return false end
    end
    local fruit = getFruit(p)
    if fruit and S["Ignore Devil Fruit"] then
        for _, ign in ipairs(S["Ignore Devil Fruit"]) do
            if fruit:lower():find(ign:lower()) then return false end
        end
    end
    local pTeamAttr = p:GetAttribute("Team")
    if pTeamAttr and MY_TEAM_CFG == "marine" then
        if teamMatch(pTeamAttr, "marine") then return false end
    end
    return true
end

local function getNearestEnemy()
    local myHRP = getHRP(); if not myHRP then return nil end
    local best, bestDist = nil, math.huge
    local now = tick()
    
    for _, p in ipairs(Players:GetPlayers()) do
        if isEnemy(p) and (not skipTargets[p] or now > skipTargets[p]) then
            local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if h then
                local d = (h.Position - myHRP.Position).Magnitude
                if d < bestDist then best, bestDist = p, d end
            end
        end
    end
    return best
end

local function sendWebhook(action, targetName, diff, currentBounty)
    if not S.Webhook or not S.Webhook.Enabled or S.Webhook["Url Webhook"] == "" then return end
    if tick() - lastWebhookTime < 2 then return end
    lastWebhookTime = tick()
    local http = syn and syn.request or http_request or request
    if not http then return end
    local elapsedSec = math.floor(tick() - sessionStart)
    local timeStr = string.format("%dh:%dm:%ds", math.floor(elapsedSec/3600), math.floor((elapsedSec%3600)/60), elapsedSec%60)
    local isKill = action == "KILL"
    local embedColor = isKill and 65491 or 16711680
    local diffStr = (diff > 0 and "+" or "") .. formatNumber(diff)
    local titleText = isKill and "Target Eliminated" or "You Died in Combat"
    local embed = {
        title = titleText, color = embedColor,
        fields = {
            { name = "Player:", value = "```" .. LocalPlayer.Name .. "```", inline = false },
            { name = "Bounty Change:", value = "```" .. diffStr .. "```", inline = false },
            { name = "Current Bounty:", value = "```" .. formatNumber(currentBounty) .. "```", inline = false },
            { name = "Client Elapsed:", value = "```" .. timeStr .. "```", inline = false },
            { name = (isKill and "Targeted:" or "Last Target:"), value = "```" .. targetName .. "```", inline = false }
        },
        footer = { text = "W-azure Auto Bounty | " .. os.date("%d/%m/%Y %H:%M") }
    }
    pcall(function() http({ Url = S.Webhook["Url Webhook"], Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = HttpService:JSONEncode({ embeds = { embed } }) }) end)
end

local function doSafeZone()
    if not SZ_ENABLE then return false end
    local h = getHum()
    if h and h.Health <= SZ_LOW_HP then
        local hrp = getHRP()
        if hrp then 
            stopTween()
            safeTeleport(hrp.Position + Vector3.new(0, SZ_TP_Y, 0))
            return true 
        end
    end
    return false
end

local function executeBypass(targetPos)
    local hum = getHum()
    local hrp = getHRP()
    if not hum or not hrp then return end
    
    stopTween()
    
    local bypassPos = targetPos + Vector3.new(0, 50, 0)
    hrp.CFrame = CFrame.new(bypassPos)
    hum.Health = 0
    
    local startT = tick()
    local heartbeatConn
    
    heartbeatConn = RunService.Heartbeat:Connect(function()
        local newHrp = getHRP()
        if newHrp then
            newHrp.CFrame = CFrame.new(bypassPos)
        end
        
        if tick() - startT > 4 then
            if heartbeatConn then heartbeatConn:Disconnect() end
        end
    end)
end

local function initiateHop()
    if not getHRP() then return end
    stopTween()
    safeTeleport(getHRP().Position + Vector3.new(0, 20000, 0))
    task.spawn(function()
        task.wait(3)
        local http = syn and syn.request or http_request or request
        if not http then return end
        pcall(function()
            local res = http({ Url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100", Method = "GET" })
            if res and res.StatusCode == 200 and res.Body then
                local data = HttpService:JSONDecode(res.Body)
                if data and data.data then
                    local pool = {}
                    for _, srv in ipairs(data.data) do
                        if srv.playing < 12 and srv.playing > 0 then table.insert(pool, srv) end
                    end
                    if #pool > 0 then
                        local srv = pool[math.random(1, #pool)]
                        TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
                    end
                end
            end
        end)
    end)
end

-- =========================================================
-- LOGIC BOUNTY (Chuẩn xác 100%)
-- =========================================================
task.spawn(function()
    -- Chờ đến khi chọn Team xong và vào game
    repeat task.wait(1) until LocalPlayer:GetAttribute("Team") ~= nil and LocalPlayer:GetAttribute("Team") ~= ""
    task.wait(5) -- Chờ 5 giây để Blox Fruits tải xong dữ liệu
    
    lastBounty = getCurrentBounty()
    print("[AutoBounty] Đã vào game. Bounty hiện tại của bạn:", lastBounty)
    
    while task.wait(0.5) do
        pcall(function()
            local currentBounty = getCurrentBounty()
            if lastBounty ~= nil then
                local diff = currentBounty - lastBounty
                -- Nếu Bounty tăng (kill được địch)
                if diff > 0 then
                    totalBounty = totalBounty + diff
                    saveTotalBounty(totalBounty)
                    sendWebhook("KILL", currentTargetName, diff, currentBounty)
                -- Nếu Bounty giảm (bị giết)
                elseif diff < 0 then
                    sendWebhook("DEATH", currentTargetName, diff, currentBounty)
                end
                lastBounty = currentBounty
            end
        end)
    end
end)
-- =========================================================

pcall(function() RunService:UnbindFromRenderStep("BountyAutoAim") end)
RunService:BindToRenderStep("BountyAutoAim", Enum.RenderPriority.Camera.Value + 1, function()
    if not targetLock or not targetLock.Character then return end
    local tChar = targetLock.Character
    local tHRP = tChar:FindFirstChild("HumanoidRootPart")
    local tHead = tChar:FindFirstChild("Head")
    if not tHRP then return end
    
    local aimPart = tHead or tHRP
    local aimPos = aimPart.Position + (tHRP.AssemblyLinearVelocity * AIM_PRED)
    local camPos = Camera.CFrame.Position
    local targetCF = CFrame.lookAt(camPos, aimPos)
    
    Camera.CFrame = Camera.CFrame:Lerp(targetCF, 0.4) 
end)

task.spawn(function()
    while task.wait(0.1) do
        pcall(function()
            autoChooseTeam()
            if not LocalPlayer:GetAttribute("Team") or LocalPlayer:GetAttribute("Team") == "" then
                return
            end
            
            local char, hum = getChar(), getHum()
            if not char or not hum or hum.Health <= 0 then targetLock = nil; stopTween(); currentTargetName = "None"; return end
            
            if tick() - lastPvpCheck > 5 then
                lastPvpCheck = tick()
                if not inSafeMode then enablePvP() end
            end

            if doSafeZone() then return end

            if hasFriendInServer() and tick() - lastHopAttempt > 15 then
                lastHopAttempt = tick()
                initiateHop()
                return
            end

            if SAFE_MODE then
                local maxHP = hum.MaxHealth
                local recoverHP = maxHP * (SAFE_MAX_PERCENT / 100)
                
                if not inSafeMode and hum.Health <= SAFE_MIN_HP then
                    inSafeMode = true
                    safeModePos = getHRP().Position
                    targetLock = nil 
                    stopTween()
                    safeTeleport(safeModePos + Vector3.new(0, 20000, 0))
                    lastSafeTick = tick()
                end
                
                if inSafeMode then
                    if hum.Health >= recoverHP then
                        inSafeMode = false
                        safeTeleport(safeModePos)
                        lastSafeTick = 0
                    else
                        local paused = tick() - lastSafeTick
                        if targetLock then targetSince = targetSince + paused end
                        lastSafeTick = tick()
                        safeTeleport(safeModePos + Vector3.new(0, 20000, 0))
                        return 
                    end
                end
            end

            autoHaki()
            autoRace()
            autoEquipWeapon()

            local target = (targetLock and targetLock.Character and targetLock.Character:FindFirstChild("HumanoidRootPart") and targetLock) or getNearestEnemy()
            if target ~= targetLock then targetLock, targetSince = target, tick(); currentTargetName = target and target.Name or "None"; lowHpDelayStart = 0 end
            if not target then 
                stopTween()
                if tick() - lastHopAttempt > 5 then
                    lastHopAttempt = tick()
                    initiateHop()
                end
                return 
            end
            
            if (tick() - targetSince) > TIME_TO_KILL then 
                skipTargets[target] = tick() + 15
                targetLock = nil; stopTween(); currentTargetName = "None"; return 
            end

            local tChar = target.Character
            local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
            local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
            if not tHRP or not tHum then targetLock = nil; currentTargetName = "None"; return end

            local myHRP = getHRP()
            if not myHRP then return end
            
            local distToTarget = (myHRP.Position - tHRP.Position).Magnitude

            if distToTarget > 500 then
                if not isCombat() then
                    executeBypass(tHRP.Position)
                    return
                end
            end

            if DODGE_SKILL and (tick() - lastDodgeTime > 1.5) then
                local isCasting = false
                local playingAnims = tHum:GetPlayingAnimationTracks()
                for _, anim in ipairs(playingAnims) do
                    local aName = anim.Animation.Name:lower()
                    if not (aName:find("idle") or aName:find("walk") or aName:find("run") or aName:find("jump") or aName:find("fall") or aName:find("swim") or aName:find("climb") or aName:find("tool")) then
                        isCasting = true
                        break
                    end
                end
                if isCasting and distToTarget < 40 then
                    lastDodgeTime = tick()
                    local dodgeDir = (myHRP.Position - tHRP.Position).Unit
                    if dodgeDir.Magnitude < 0.1 then dodgeDir = Vector3.new(0,0,-1) end
                    local dodgePos = tHRP.Position + (dodgeDir * DODGE_DIST)
                    smoothTween(dodgePos, TWEEN_SPEED * 1.5)
                    pressKey("Q", 0.1)
                    return
                end
            end

            local aimPos = tHRP.Position + (tHRP.AssemblyLinearVelocity * AIM_PRED) + Vector3.new(0, 3, 0)
            smoothTween(aimPos, TWEEN_SPEED)

            if SPAM_DASH then pressKey("Q", 0.05) end

            if distToTarget < TARGET_DIST then
                local now = tick()
                local tool = getTool()
                local tHpPercent = (tHum.Health / tHum.MaxHealth) * 100
                local isTargetLowHp = STOP_ATTACK and (tHpPercent <= STOP_ATTACK_HP)

                if not isTargetLowHp then
                    if FORCE_MELEE and (now - lastForceMelee > FORCE_MELEE_TIME) then
                        if tool and not isMelee(tool) then
                            originalWeapon = tool.Name
                            local melee = nil
                            for _, v in ipairs(char:GetChildren()) do
                                if v:IsA("Tool") and isMelee(v) then melee = v; break end
                            end
                            if melee then hum:EquipTool(melee); lastForceMelee = now end
                        end
                    elseif originalWeapon and (now - lastForceMelee > 0.5) then
                        if tool and isMelee(tool) then
                            local bp = LocalPlayer:FindFirstChild("Backpack")
                            local oldTool = bp and bp:FindFirstChild(originalWeapon)
                            if oldTool then hum:EquipTool(oldTool) end
                            originalWeapon = nil
                        end
                    end

                    if FAST_ATTACK or (S["Fast Auto Click"] and S["Fast Auto Click"].Enable) then
                        if clickAllowed() then pcall(function() tool:Activate() end) end
                    elseif now - lastClick >= CLICK_DELAY then
                        lastClick = now
                        if clickAllowed() then pcall(function() tool:Activate() end) end
                    end
                end

                local useLowHpSkill = false
                if LOW_HP_ENABLE and tHpPercent <= LOW_HP_TARGET then
                    if LOW_HP_DELAY_ENABLE and lowHpDelayStart == 0 then
                        lowHpDelayStart = now
                    elseif not LOW_HP_DELAY_ENABLE or (now - lowHpDelayStart >= LOW_HP_DELAY_TIME) then
                        useLowHpSkill = true
                    end
                else
                    lowHpDelayStart = 0
                end

                if useLowHpSkill or isTargetLowHp then
                    if now - lastSkillTime >= (LOW_HP_METHOD == "Normal" and LOW_HP_WAIT or (LOW_HP_METHOD == "Fast" and 0.1 or 0.05)) then
                        lastSkillTime = now
                        local keys = { "Z","X","C","V","F" }
                        if LOW_HP_METHOD == "SpamAll" then
                            for _, k in ipairs(keys) do pressKey(k, 0.05) end
                        elseif LOW_HP_METHOD == "Spam" then
                            pressKey(keys[math.random(1, #keys)], 0.05)
                        elseif LOW_HP_METHOD == "Fast" then
                            for _, k in ipairs(keys) do pressKey(k, 0.05) task.wait(0.05) end
                        else
                            for _, k in ipairs(keys) do pressKey(k, 0.3) task.wait(LOW_HP_WAIT) end
                        end
                    end
                else
                    if S.Weapons then
                        for _, wcfg in pairs(S.Weapons) do
                            if wcfg.Enable and wcfg.Skills then
                                for k, scfg in pairs(wcfg.Skills) do
                                    if scfg.Enable then
                                        local keyToPress = k
                                        if USE_NUMBER and scfg.Number and scfg.Number > 0 then keyToPress = scfg.Number end
                                        local hold = USE_SKILL_FAST and 0.01 or (tonumber(scfg.HoldTime) or 0.3)
                                        pressKey(keyToPress, hold)
                                    end
                                end
                            end
                        end
                    end
                end

                if RS_ENABLE and tHum.Health <= RS_LOW_HP then
                    if USE_RANDOM_SKILL then
                        local keys = { "Z","X","C","V","F" }
                        pressKey(keys[math.random(1, #keys)], 0.1)
                    end
                end

                if tHum.Health <= 0 and not killedCache[target] then
                    killedCache[target] = true
                    targetLock = nil
                    currentTargetName = "None"
                end
            end
        end)
    end
end)

-- UI SETUP
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TesterAutoBountyUI"
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 999
screenGui.Parent = game:GetService("CoreGui")

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 725, 0, 400)
mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
mainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
mainFrame.BackgroundTransparency = 1
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 16)
mainCorner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 150, 255)
stroke.Thickness = 2
stroke.Transparency = 0.2
stroke.Parent = mainFrame

if USE_THEME_IMG then
    local assetId = loadImageFromUrl(THEME_URL)
    local img = Instance.new("ImageLabel")
    img.Size = UDim2.new(1, 0, 1, 0)
    img.BackgroundTransparency = 1
    img.ScaleType = Enum.ScaleType.Crop
    img.ResampleMode = Enum.ResamplerMode.Default
    img.Image = assetId or ""
    img.ZIndex = 0
    img.Parent = mainFrame
    
    local imgCorner = Instance.new("UICorner")
    imgCorner.CornerRadius = UDim.new(0, 16)
    imgCorner.Parent = img
    
    local darkOverlay = Instance.new("Frame")
    darkOverlay.Size = UDim2.new(1, 0, 1, 0)
    darkOverlay.BackgroundColor3 = Color3.fromRGB(5, 15, 30)
    darkOverlay.BackgroundTransparency = 0.2
    darkOverlay.BorderSizePixel = 0
    darkOverlay.ZIndex = 1
    darkOverlay.Parent = mainFrame
    
    local overlayCorner = Instance.new("UICorner")
    overlayCorner.CornerRadius = UDim.new(0, 16)
    overlayCorner.Parent = darkOverlay

    local uiGradient = Instance.new("UIGradient")
    uiGradient.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 30, 70)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(10, 40, 80)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 15, 25))
    }
    uiGradient.Rotation = 0
    uiGradient.Transparency = NumberSequence.new{
        NumberSequenceKeypoint.new(0, 0.1),
        NumberSequenceKeypoint.new(0.5, 0.6),
        NumberSequenceKeypoint.new(1, 0.9)
    }
    uiGradient.Parent = darkOverlay
else
    mainFrame.BackgroundColor3 = Color3.fromRGB(15, 25, 45)
    mainFrame.BackgroundTransparency = 0.1
end

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -50, 0, 60); title.Position = UDim2.new(0, 25, 0, 20)
title.BackgroundTransparency = 1; title.Text = "W-azure Auto Bounty"
title.TextColor3 = Color3.fromRGB(255, 255, 255); title.Font = Enum.Font.GothamBold; title.TextSize = 34
title.TextXAlignment = Enum.TextXAlignment.Left; title.ZIndex = 2; title.Parent = mainFrame

local currentLabel = Instance.new("TextLabel")
currentLabel.Size = UDim2.new(1, -50, 0, 35); currentLabel.Position = UDim2.new(0, 25, 0, 90)
currentLabel.BackgroundTransparency = 1; currentLabel.Text = "Current Bounty: 0$"
currentLabel.TextColor3 = Color3.fromRGB(200, 230, 255); currentLabel.Font = Enum.Font.Gotham
currentLabel.TextSize = 24; currentLabel.TextXAlignment = Enum.TextXAlignment.Left; currentLabel.ZIndex = 2; currentLabel.Parent = mainFrame

local totalLabel = Instance.new("TextLabel")
totalLabel.Size = UDim2.new(1, -50, 0, 35); totalLabel.Position = UDim2.new(0, 25, 0, 140)
totalLabel.BackgroundTransparency = 1; totalLabel.Text = "Bounty Earned: 0$"
totalLabel.TextColor3 = Color3.fromRGB(200, 230, 255); totalLabel.Font = Enum.Font.Gotham
totalLabel.TextSize = 24; totalLabel.TextXAlignment = Enum.TextXAlignment.Left; totalLabel.ZIndex = 2; totalLabel.Parent = mainFrame

local targetLabel = Instance.new("TextLabel")
targetLabel.Size = UDim2.new(1, -50, 0, 35); targetLabel.Position = UDim2.new(0, 25, 0, 190)
targetLabel.BackgroundTransparency = 1; targetLabel.Text = "Target: None"
targetLabel.TextColor3 = Color3.fromRGB(200, 230, 255); targetLabel.Font = Enum.Font.Gotham
targetLabel.TextSize = 24; targetLabel.TextXAlignment = Enum.TextXAlignment.Left; targetLabel.ZIndex = 2; targetLabel.Parent = mainFrame

local timeLabel = Instance.new("TextLabel")
timeLabel.Size = UDim2.new(1, -50, 0, 35); timeLabel.Position = UDim2.new(0, 25, 0, 240)
timeLabel.BackgroundTransparency = 1; timeLabel.Text = "Client Time Elapsed: 0h:0m:0s"
timeLabel.TextColor3 = Color3.fromRGB(200, 230, 255); timeLabel.Font = Enum.Font.Gotham
timeLabel.TextSize = 24; timeLabel.TextXAlignment = Enum.TextXAlignment.Left; timeLabel.ZIndex = 2; timeLabel.Parent = mainFrame

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(0, 150, 0, 50); resetBtn.Position = UDim2.new(0, 25, 1, -70)
resetBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255); resetBtn.BackgroundTransparency = 0.8
resetBtn.Text = "Reset"
resetBtn.TextColor3 = Color3.fromRGB(255, 255, 255); resetBtn.Font = Enum.Font.GothamBold
resetBtn.TextSize = 24; resetBtn.ZIndex = 2; resetBtn.Parent = mainFrame

local btnCorner = Instance.new("UICorner"); btnCorner.CornerRadius = UDim.new(0, 10); btnCorner.Parent = resetBtn
local btnStroke = Instance.new("UIStroke"); btnStroke.Color = Color3.fromRGB(255, 255, 255); btnStroke.Thickness = 1; btnStroke.Transparency = 0.5; btnStroke.Parent = resetBtn

resetBtn.MouseButton1Click:Connect(function() 
    totalBounty = 0 
    saveTotalBounty(0)
end)

task.spawn(function()
    while screenGui.Parent do
        local currentB = getCurrentBounty()
        
        local elapsedSec = math.floor(tick() - sessionStart)
        local timeStr = string.format("%dh:%dm:%ds", math.floor(elapsedSec/3600), math.floor((elapsedSec%3600)/60), elapsedSec%60)
        
        currentLabel.Text = "Current Bounty: " .. formatNumber(currentB) .. "$"
        totalLabel.Text = "Bounty Earned: " .. formatNumber(totalBounty) .. "$"
        targetLabel.Text = "Target: " .. currentTargetName
        timeLabel.Text = "Client Time Elapsed: " .. timeStr
        
        task.wait(0.2)
    end
end)

print("[AutoBounty] Brain Loaded (UI Fixed, Bounty Logic Perfected)")
