--[[
    TTK DYKPRO 
]]
--a


local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()
local cloneref = cloneref or function(obj) return obj end

local CONFIG = {
    BG_IMAGE = "https://img.remit.ee/api/file/BQACAgUAAyEGAASHRsPbAAEYcuNqcNpzx1IsMK5hKOjui4TpOy1n_wACaCMAApvPiVcPJw_0x-DN_j0E.png",
    BG_TRANSPARENCY = 0.15,
    WINDOW_WIDTH = 560,
    WINDOW_HEIGHT = 420,
}

local DEFAULT_BG_IMAGE = CONFIG.BG_IMAGE

local Players = cloneref(game:GetService("Players"))
local RunService = cloneref(game:GetService("RunService"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local CollectionService = cloneref(game:GetService("CollectionService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local CoreGui = cloneref(game:GetService("CoreGui"))

local player = Players.LocalPlayer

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

local Config = {
    Enabled = false,
    AttackSpeed = 0.08,
    ShowBeam = true,
    IgnoreFriends = true,
    AttackCount = 0,
    ESPEnabled = false,
    ESPTransparency = 0.5,
    UITransparency = 0.03,
}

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
local bgInput = nil

local function safeDestroy(obj)
    if obj and obj.Parent then
        pcall(function() obj:Destroy() end)
    end
end

local beamFolder = Instance.new("Folder")
beamFolder.Name = "BulletTracers"
beamFolder.Parent = workspace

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

local function CreateUI()
    window = WindUI:CreateWindow({
        Title = "TTK DYKPRO",
        Author = "RageBot + ESP",
        Folder = "TTK_DYKPRO",
        Size = UDim2.new(0, CONFIG.WINDOW_WIDTH, 0, CONFIG.WINDOW_HEIGHT),
        Resizable = true,
        Transparent = false,
        AutoScale = true,
        Topbar = {
            Height = 44,
            ButtonsType = "Default",
        },
        Background = CONFIG.BG_IMAGE,
        BackgroundTransparency = CONFIG.BG_TRANSPARENCY,
        KeySystem = nil,
        IgnoreAlerts = true,
    })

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

    uiSection:Slider({
        Title = "窗口宽度",
        Desc = "调整窗口宽度",
        Value = {
            Min = 300,
            Max = 800,
            Default = CONFIG.WINDOW_WIDTH,
        },
        Step = 10,
        IsTooltip = true,
        Callback = function(value)
            if window then
                local currentSize = window.UIElements.Main.Size
                window:SetSize(UDim2.new(0, value, 0, currentSize.Y.Offset))
                CONFIG.WINDOW_WIDTH = value
            end
        end,
    })

    uiSection:Slider({
        Title = "窗口高度",
        Desc = "调整窗口高度",
        Value = {
            Min = 200,
            Max = 600,
            Default = CONFIG.WINDOW_HEIGHT,
        },
        Step = 10,
        IsTooltip = true,
        Callback = function(value)
            if window then
                local currentSize = window.UIElements.Main.Size
                window:SetSize(UDim2.new(0, currentSize.X.Offset, 0, value))
                CONFIG.WINDOW_HEIGHT = value
            end
        end,
    })

    local bgSection = uiTab:Section({
        Title = "自定义背景",
        Box = true,
        Opened = true,
    })

    bgInput = bgSection:Input({
        Title = "背景图链接",
        Desc = "输入新链接覆盖当前背景图",
        Placeholder = "https://example.com/image.png",
        Value = "",
        Callback = function(value)
            if value and value ~= "" then
                if window then
                    window:SetBackgroundImage(value)
                    window:SetBackgroundImageTransparency(CONFIG.BG_TRANSPARENCY)
                    window:Notify({
                        Title = "背景已更新",
                        Content = "已更换为用户自定义背景图",
                        Duration = 2,
                    })
                end
            end
        end,
    })

    bgSection:Button({
        Title = "恢复默认背景",
        Desc = "恢复为脚本默认背景图",
        Callback = function()
            if bgInput then
                bgInput:Set("")
            end
            if window then
                window:SetBackgroundImage(DEFAULT_BG_IMAGE)
                window:SetBackgroundImageTransparency(CONFIG.BG_TRANSPARENCY)
                window:Notify({
                    Title = "背景已恢复",
                    Content = "已恢复默认背景图",
                    Duration = 1.5,
                })
            end
        end,
    })

    bgSection:Button({
        Title = "清除背景图",
        Desc = "切换为纯色背景",
        Callback = function()
            if bgInput then
                bgInput:Set("")
            end
            if window then
                window:SetBackgroundImage("")
                window:Notify({
                    Title = "背景已清除",
                    Content = "已切换为纯色背景",
                    Duration = 1.5,
                })
            end
        end,
    })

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

    player.CharacterAdded:Connect(function()
        for _, data in ipairs(activeBeams) do
            safeDestroy(data.Beam)
            safeDestroy(data.Att0)
            safeDestroy(data.Att1)
        end
        activeBeams = {}
    end)

    refreshFriendsCache()
    updateStatsDisplay()
    task.wait(0.5)
    checkAuthorJoin()
    window:SetBackgroundTransparency(Config.UITransparency)

    return window
end

pcall(CreateUI)



