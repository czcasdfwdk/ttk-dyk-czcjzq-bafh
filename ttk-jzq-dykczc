--[[
    TTK DYKPRO 
]]
--a


local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()
local cloneref = cloneref or function(obj) return obj end

-- ==================== 1. 环境初始化区 ====================
local Players = cloneref(game:GetService("Players"))
local RunService = cloneref(game:GetService("RunService"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local CollectionService = cloneref(game:GetService("CollectionService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local CoreGui = cloneref(game:GetService("CoreGui"))
local Lighting = cloneref(game:GetService("Lighting"))

local player = Players.LocalPlayer

-- ==================== 2. 远程事件连接区 ====================
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if remotes then
    local combat = remotes:FindFirstChild("Combat")
    if combat then
        WeaponFired = combat:FindFirstChild("WeaponFired")
        MercHitClaim = combat:FindFirstChild("MercHitClaim")
        if WeaponFired then WeaponFired = cloneref(WeaponFired) end
        if MercHitClaim then MercHitClaim = cloneref(MercHitClaim) end
    end
end

-- ==================== 3. 配置变量区 ====================
local Config = {
    Enabled = false,
    AttackSpeed = 0.08,
    ShowBeam = true,
    IgnoreFriends = true,
    AttackCount = 0,
    ESPEnabled = false,
    ESPTransparency = 0.5,
    UITransparency = 0.03,
    BackgroundImage = "",
    AcrylicEnabled = false,
    AcrylicBlur = 0.5,
    SnowEnabled = false,
}

-- 运行时变量
local lastAttackTime = 0
local shotSequence = 0
local currentTarget = "无"
local currentBodyPart = "无"
local cleanupTimer = 0
local activeBeams = {}
local maxBeams = 50
local friendsCache = {}
local espActive = false
local espObjects = {}
local window = nil
local authorNotified = {}
local snowParticles = {}
local snowRunning = false
local acrylicEffect = nil

-- ==================== 4. 工具函数区 ====================
local function safeDestroy(obj)
    if obj and obj.Parent then
        pcall(function() obj:Destroy() end)
    end
end

local beamFolder = Instance.new("Folder")
beamFolder.Name = "BulletTracers"
beamFolder.Parent = workspace

-- ==================== 5. 游戏逻辑区 ====================
local function getCurrentWeapon()
    local attrWeapon = player:GetAttribute("CurrentWeapon")
    if attrWeapon and typeof(attrWeapon) == "string" then return attrWeapon end
    local char = player.Character
    if char then
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") then return child.Name end
        end
    end
    return nil
end

local function isFriend(userId)
    if not Config.IgnoreFriends then return false end
    if friendsCache[userId] ~= nil then return friendsCache[userId] end
    local success, result = pcall(function()
        return player:IsFriendsWith(userId)
    end)
    friendsCache[userId] = success and result or false
    return friendsCache[userId]
end

local function refreshFriendsCache()
    friendsCache = {}
    if Config.IgnoreFriends then
        pcall(function()
            local friends = player:GetFriendsOnline(200)
            for _, friend in ipairs(friends) do
                friendsCache[friend.VisitorId] = true
            end
        end)
    end
end

local function isDead(part)
    local check = part
    while check and check ~= workspace do
        if check:GetAttribute("Dead") == true then return true end
        check = check.Parent
    end
    return false
end

local function hasWallBetween(fromPos, toPos)
    local direction = (toPos - fromPos)
    local distance = direction.Magnitude
    if distance < 0.1 then return false end
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    local filterList = {player.Character, workspace.CurrentCamera}
    local mercPlayers = workspace:FindFirstChild("MercPlayers")
    if mercPlayers then table.insert(filterList, mercPlayers) end
    raycastParams.FilterDescendantsInstances = filterList
    local rayResult = workspace:Raycast(fromPos, direction.Unit * (distance - 0.1), raycastParams)
    return rayResult ~= nil
end

local bodyParts = {"Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg"}

local function getClosestTarget()
    local char = player.Character
    if not char then return nil, nil, nil, nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil, nil, nil, nil end
    local myUserId = player.UserId
    local closestDist = math.huge
    local closestUserId, closestHitPos, closestBodyPart = nil, nil, nil
    local tagged = CollectionService:GetTagged("MercBodyPart")
    for _, part in ipairs(tagged) do
        if part:IsA("BasePart") and part.Parent and not isDead(part) then
            local ownerId = part:GetAttribute("OwnerUserId")
            local bodyPartName = part:GetAttribute("MercBodyPart")
            if not ownerId or not bodyPartName then
                local targetChar = part:FindFirstAncestorOfClass("Model")
                if targetChar then
                    ownerId = ownerId or targetChar:GetAttribute("OwnerUserId")
                    bodyPartName = bodyPartName or part.Name
                end
            end
            if ownerId and typeof(ownerId) == "number" and ownerId ~= myUserId and bodyPartName then
                -- 修复: 使用 if not 代替 continue
                if not isFriend(ownerId) then
                    local dist = (root.Position - part.Position).Magnitude
                    if dist < closestDist and not hasWallBetween(root.Position, part.Position) then
                        closestDist = dist
                        closestUserId = ownerId
                        closestHitPos = part.Position
                        closestBodyPart = bodyPartName
                    end
                end
            end
        end
    end
    if closestUserId and closestHitPos and closestBodyPart then
        return closestUserId, closestHitPos, (closestHitPos - root.Position).Unit, closestBodyPart
    end
    return nil, nil, nil, nil
end

-- ==================== 6. 弹道系统区 ====================
local function cleanupBeams()
    local now = tick()
    local toRemove = {}
    for i, data in ipairs(activeBeams) do
        if now - data.Created >= 3 then
            table.insert(toRemove, i)
            safeDestroy(data.Beam)
            safeDestroy(data.Att0)
            safeDestroy(data.Att1)
        end
    end
    for i = #toRemove, 1, -1 do
        table.remove(activeBeams, toRemove[i])
    end
end

local function getAnimatedGradient()
    local t = tick()
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(
            138 + math.sin(t * 1.2) * 20,
            43 + math.sin(t * 0.8) * 15,
            226 + math.sin(t * 0.6) * 15
        )),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(
            200 + math.sin(t * 1.0 + 1) * 30,
            90 + math.sin(t * 0.9) * 25,
            255 + math.sin(t * 0.7) * 10
        )),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(
            255,
            140 + math.sin(t * 0.7 + 2) * 20,
            math.abs(math.sin(t * 0.5)) * 30
        )),
    })
end

local function createBulletBeam(origin, hitPos)
    cleanupBeams()
    
    if #activeBeams >= maxBeams then
        local oldest = table.remove(activeBeams, 1)
        safeDestroy(oldest.Beam)
        safeDestroy(oldest.Att0)
        safeDestroy(oldest.Att1)
    end
    
    local gradient = getAnimatedGradient()
    
    local att0 = Instance.new("Attachment")
    att0.Position = Vector3.zero
    att0.Parent = workspace.Terrain
    att0.WorldPosition = origin
    
    local att1 = Instance.new("Attachment")
    att1.Position = Vector3.zero
    att1.Parent = workspace.Terrain
    att1.WorldPosition = hitPos
    
    local beam = Instance.new("Beam")
    beam.FaceCamera = true
    beam.Color = gradient
    beam.LightEmission = 0.5
    beam.LightInfluence = 0
    beam.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.2),
        NumberSequenceKeypoint.new(0.7, 0.4),
        NumberSequenceKeypoint.new(1, 1),
    })
    beam.Width0 = 0.22
    beam.Width1 = 0.06
    beam.Attachment0 = att0
    beam.Attachment1 = att1
    beam.Parent = beamFolder
    
    table.insert(activeBeams, {
        Beam = beam,
        Att0 = att0,
        Att1 = att1,
        Created = tick(),
    })
end

-- ==================== 7. 射击执行区 ====================
local function performShot()
    if not WeaponFired or not MercHitClaim then return false end
    local weapon = getCurrentWeapon()
    if not weapon then return false end
    local char = player.Character
    if not char then return false end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    local targetUserId, hitPos, direction, bodyPart = getClosestTarget()
    if not (targetUserId and hitPos and direction and bodyPart) then return false end
    
    bodyPart = bodyParts[math.random(1, #bodyParts)]
    
    local origin = root.Position
    shotSequence = shotSequence + 1
    Config.AttackCount = Config.AttackCount + 1
    currentTarget = tostring(targetUserId)
    currentBodyPart = bodyPart
    
    WeaponFired:FireServer(weapon, origin, direction, targetUserId, shotSequence)
    MercHitClaim:FireServer(weapon, targetUserId, bodyPart, origin, direction, hitPos, shotSequence)
    
    if Config.ShowBeam then
        createBulletBeam(origin, hitPos)
    end
    
    return true
end

-- ==================== 8. ESP系统 ====================
local function clearESP()
    for _, obj in ipairs(espObjects) do
        safeDestroy(obj)
    end
    espObjects = {}
end

local function toggleESP(enabled)
    espActive = enabled
    if not enabled then
        clearESP()
        return
    end
    
    clearESP()
    
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then
            local char = plr.Character
            if char then
                for _, part in ipairs(char:GetChildren()) do
                    if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                        local isEnemy = plr.Team ~= player.Team
                        local color = isEnemy and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(0, 255, 255)
                        
                        for _, face in ipairs({Enum.NormalId.Back, Enum.NormalId.Bottom, Enum.NormalId.Front, 
                                               Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top}) do
                            local sg = Instance.new("SurfaceGui")
                            sg.Face = face
                            sg.AlwaysOnTop = true
                            sg.Parent = part
                            
                            local frame = Instance.new("Frame")
                            frame.Parent = sg
                            frame.BackgroundColor3 = color
                            frame.BackgroundTransparency = Config.ESPTransparency
                            frame.Size = UDim2.new(1, 0, 1, 0)
                            
                            table.insert(espObjects, sg)
                            table.insert(espObjects, frame)
                        end
                    end
                end
            end
        end
    end
end

-- ==================== 9. 毛玻璃效果系统 ====================
local function toggleAcrylic(enabled, blurStrength)
    Config.AcrylicEnabled = enabled
    blurStrength = blurStrength or Config.AcrylicBlur or 0.5
    
    if window then
        window:ToggleAcrylic(enabled)
    end
end

-- ==================== 10. 雪花效果系统 ====================
local snowScreenGui = nil

local function createSnowParticle()
    local frame = Instance.new("Frame")
    local size = math.random(3, 8)
    frame.Size = UDim2.new(0, size, 0, size)
    frame.Position = UDim2.new(math.random() / 1.5, 0, math.random() / 2, 0)
    frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    frame.BackgroundTransparency = math.random(30, 70) / 100
    frame.BorderSizePixel = 0
    frame.Parent = snowScreenGui
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = frame
    
    local speed = 0.3 + math.random() * 1.5
    local drift = (math.random() - 0.5) * 1.5
    local rotationSpeed = (math.random() - 0.5) * 3
    
    return {
        Frame = frame,
        Speed = speed,
        Drift = drift,
        RotationSpeed = rotationSpeed,
        XOffset = math.random() * 100,
    }
end

local function toggleSnow(enabled)
    Config.SnowEnabled = enabled
    
    if not enabled then
        snowRunning = false
        for _, data in ipairs(snowParticles) do
            safeDestroy(data.Frame)
        end
        snowParticles = {}
        if snowScreenGui then
            safeDestroy(snowScreenGui)
            snowScreenGui = nil
        end
        return
    end
    
    snowScreenGui = Instance.new("ScreenGui")
    snowScreenGui.Name = "TTK_SnowEffect"
    snowScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    snowScreenGui.Parent = CoreGui
    
    for i = 1, 60 do
        local particle = createSnowParticle()
        table.insert(snowParticles, particle)
    end
    
    snowRunning = true
    
    task.spawn(function()
        while snowRunning do
            for _, data in ipairs(snowParticles) do
                if data.Frame and data.Frame.Parent then
                    local x = data.Frame.Position.X.Scale + data.Drift * 0.002
                    local y = data.Frame.Position.Y.Scale + 0.005 * data.Speed
                    
                    if y > 1 then
                        y = 0
                        x = math.random() / 1.5
                    end
                    if x > 1 then x = 0 end
                    if x < 0 then x = 1 end
                    
                    data.Frame.Position = UDim2.new(x, 0, y, 0)
                    data.Frame.Rotation = data.Frame.Rotation + data.RotationSpeed
                end
            end
            task.wait(0.05)
        end
    end)
end

-- ==================== 11. 作者进入检测系统 ====================
local AUTHOR_NAME = "hsuhsb213211"

local function notifyAuthorJoined(plrName)
    if not window then
        task.wait(0.5)
        if not window then return end
    end
    
    if authorNotified[plrName] then return end
    authorNotified[plrName] = true
    
    window:Notify({
        Title = "👑 作者进入游戏",
        Content = plrName .. " 进入了此游戏！",
        Duration = 8,
    })
    
    task.wait(0.3)
    window:Notify({
        Title = "⭐ 欢迎作者！",
        Content = "感谢使用 TTK DYKPRO",
        Duration = 5,
    })
end

local function checkAuthorJoin()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Name:lower() == AUTHOR_NAME:lower() then
            notifyAuthorJoined(plr.Name)
            break
        end
    end
end

Players.PlayerAdded:Connect(function(plr)
    if plr.Name:lower() == AUTHOR_NAME:lower() then
        task.wait(0.5)
        notifyAuthorJoined(plr.Name)
    end
end)

-- ==================== 12. WindUI 界面构建 ====================

local function CreateUI()
    window = WindUI:CreateWindow({
        Title = "TTK DYKPRO",
        Author = "RageBot + ESP",
        Folder = "TTK_DYKPRO",
        Size = UDim2.new(0, 360, 0, 520),
        Resizable = true,
        Transparent = false,
        AutoScale = true,
        Topbar = {
            Height = 44,
            ButtonsType = "Default",
        },
        Background = Color3.fromRGB(20, 20, 28),
        KeySystem = nil,
        IgnoreAlerts = true,
        Acrylic = false,
    })

    -- ===== RageBot 标签页 =====
    local rageTab = window:Tab({
        Title = "RageBot",
        IconThemed = true,
    })

    local enabledToggle = rageTab:Toggle({
        Title = "RageBot",
        Desc = "启用/禁用自动瞄准射击",
        Value = Config.Enabled,
        Callback = function(value)
            Config.Enabled = value
        end,
    })

    local settingsSection = rageTab:Section({
        Title = "功能设置",
        Box = true,
        Opened = true,
    })

    settingsSection:Toggle({
        Title = "弹道显示",
        Desc = "显示子弹轨迹特效",
        Value = Config.ShowBeam,
        Callback = function(value)
            Config.ShowBeam = value
        end,
    })

    settingsSection:Toggle({
        Title = "忽略好友",
        Desc = "不攻击好友列表中的玩家",
        Value = Config.IgnoreFriends,
        Callback = function(value)
            Config.IgnoreFriends = value
            if value then
                refreshFriendsCache()
            else
                friendsCache = {}
            end
        end,
    })

    settingsSection:Slider({
        Title = "攻击速度",
        Desc = "每次攻击之间的间隔时间",
        Value = {
            Min = 0.01,
            Max = 0.5,
            Default = Config.AttackSpeed,
        },
        Step = 0.01,
        IsTooltip = true,
        Callback = function(value)
            Config.AttackSpeed = value
        end,
    })

    local statsSection = rageTab:Section({
        Title = "实时统计",
        Box = true,
        Opened = true,
    })

    local statsDisplay = statsSection:Paragraph({
        Title = "状态信息",
        Desc = string.format(
            "武器: %s\n目标: %s | %s\n攻击次数: %d",
            getCurrentWeapon() or "无",
            currentTarget,
            currentBodyPart,
            Config.AttackCount
        ),
    })

    -- ===== ESP 标签页 =====
    local espTab = window:Tab({
        Title = "ESP",
        IconThemed = true,
    })

    local espToggle = espTab:Toggle({
        Title = "ESP",
        Desc = "启用/禁用玩家透视",
        Value = Config.ESPEnabled,
        Callback = function(value)
            Config.ESPEnabled = value
            toggleESP(value)
        end,
    })

    local espSettings = espTab:Section({
        Title = "ESP设置",
        Box = true,
        Opened = true,
    })

    espSettings:Slider({
        Title = "透明度",
        Desc = "ESP方框透明度",
        Value = {
            Min = 0.1,
            Max = 1,
            Default = Config.ESPTransparency,
        },
        Step = 0.05,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPTransparency = value
            if Config.ESPEnabled then
                toggleESP(true)
            end
        end,
    })

    espSettings:Button({
        Title = "刷新ESP",
        Desc = "重新加载所有ESP",
        Callback = function()
            if Config.ESPEnabled then
                toggleESP(true)
                window:Notify({
                    Title = "ESP",
                    Content = "ESP已刷新",
                    Duration = 1.5,
                })
            end
        end,
    })

    -- ===== UI美化 标签页 =====
    local uiTab = window:Tab({
        Title = "UI美化",
        IconThemed = true,
    })

    local uiSection = uiTab:Section({
        Title = "UI设置",
        Box = true,
        Opened = true,
    })

    uiSection:Slider({
        Title = "UI透明度",
        Desc = "调整UI背景透明度",
        Value = {
            Min = 0,
            Max = 0.5,
            Default = Config.UITransparency,
        },
        Step = 0.01,
        IsTooltip = true,
        Callback = function(value)
            Config.UITransparency = value
            if window then
                window:SetBackgroundTransparency(value)
            end
        end,
    })

    local acrylicToggle = uiSection:Toggle({
        Title = "毛玻璃效果",
        Desc = "启用UI背景模糊效果",
        Value = Config.AcrylicEnabled,
        Callback = function(value)
            Config.AcrylicEnabled = value
            toggleAcrylic(value)
        end,
    })

    uiSection:Slider({
        Title = "模糊强度",
        Desc = "调整毛玻璃模糊程度",
        Value = {
            Min = 0.1,
            Max = 1,
            Default = Config.AcrylicBlur,
        },
        Step = 0.05,
        IsTooltip = true,
        Callback = function(value)
            Config.AcrylicBlur = value
            if Config.AcrylicEnabled then
                toggleAcrylic(true, value)
            end
        end,
    })

    local snowToggle = uiSection:Toggle({
        Title = "雪花效果",
        Desc = "启用飘雪特效",
        Value = Config.SnowEnabled,
        Callback = function(value)
            Config.SnowEnabled = value
            toggleSnow(value)
        end,
    })

    local bgSection = uiTab:Section({
        Title = "自定义背景",
        Box = true,
        Opened = true,
    })

    local bgInput = bgSection:Input({
        Title = "背景图链接",
        Desc = "输入图片URL或rbxassetid",
        Placeholder = "rbxassetid://1234567890",
        Value = Config.BackgroundImage,
        Callback = function(value)
            Config.BackgroundImage = value
            if window and value ~= "" then
                window:SetBackgroundImage(value)
                window:SetBackgroundImageTransparency(Config.UITransparency)
                window:Notify({
                    Title = "背景已更新",
                    Content = "自定义背景图已应用",
                    Duration = 2,
                })
            end
        end,
    })

    bgSection:Button({
        Title = "清除背景图",
        Desc = "恢复默认背景",
        Callback = function()
            Config.BackgroundImage = ""
            if window then
                window:SetBackgroundImage("")
                bgInput:Set("")
                window:Notify({
                    Title = "背景已清除",
                    Content = "已恢复默认背景",
                    Duration = 1.5,
                })
            end
        end,
    })

    -- ===== 更新统计函数 =====
    local function updateStatsDisplay()
        local desc = string.format(
            "武器: %s\n目标: %s | %s\n攻击次数: %d",
            getCurrentWeapon() or "无",
            currentTarget,
            currentBodyPart,
            Config.AttackCount
        )
        statsDisplay:SetDesc(desc)
    end

    -- ===== 主循环 =====
    local statsUpdateTimer = 0
    local friendRefreshTimer = 0
    local espCheckTimer = 0

    RunService.Heartbeat:Connect(function()
        local dt = 0.016
        
        statsUpdateTimer = statsUpdateTimer + dt
        if statsUpdateTimer >= 0.3 then
            statsUpdateTimer = 0
            updateStatsDisplay()
        end
        
        cleanupTimer = cleanupTimer + dt
        if cleanupTimer >= 3 then
            cleanupTimer = 0
            cleanupBeams()
        end
        
        if Config.IgnoreFriends then
            friendRefreshTimer = friendRefreshTimer + dt
            if friendRefreshTimer >= 10 then
                friendRefreshTimer = 0
                refreshFriendsCache()
            end
        end
        
        if Config.ESPEnabled then
            espCheckTimer = espCheckTimer + dt
            if espCheckTimer >= 2 then
                espCheckTimer = 0
                toggleESP(true)
            end
        end
        
        if not Config.Enabled then return end
        if not getCurrentWeapon() then return end
        
        local currentTime = tick()
        if currentTime - lastAttackTime < Config.AttackSpeed then return end
        
        if performShot() then
            lastAttackTime = currentTime
        end
    end)

    -- ===== 角色重生清理 =====
    player.CharacterAdded:Connect(function()
        for _, data in ipairs(activeBeams) do
            safeDestroy(data.Beam)
            safeDestroy(data.Att0)
            safeDestroy(data.Att1)
        end
        activeBeams = {}
    end)

    -- ===== 初始刷新 =====
    refreshFriendsCache()
    updateStatsDisplay()
    
    task.wait(0.5)
    checkAuthorJoin()
    
    window:SetBackgroundTransparency(Config.UITransparency)

    return window
end

-- ==================== 13. 启动 ====================
pcall(CreateUI)
  
