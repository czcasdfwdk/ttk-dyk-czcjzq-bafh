--[[
    TTK DYKPRO 
]]
--a


local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()
local cloneref = cloneref or function(obj) return obj end

local CONFIG = {
    BG_IMAGE = "https://img.remit.ee/api/file/BQACAgUAAyEGAASHRsPbAAEYcuNqcNpzx1IsMK5hKOjui4TpOy1n_wACaCMAApvPiVcPJw_0x-DN_j0E.png",
    BG_TRANSPARENCY = 0.15,
    WINDOW_WIDTH = 778,
    WINDOW_HEIGHT = 765,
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
    UITransparency = 0.52,
    ESPBox = true,
    ESPBoxColor = Color3.fromRGB(0, 255, 255),
    ESPBoxThickness = 1.5,
    ESPLine = true,
    ESPLineColor = Color3.fromRGB(160, 32, 240),
    ESPLineThickness = 1.5,
    ESPName = true,
    ESPNameColor = Color3.fromRGB(255, 255, 255),
    ESPNameSize = 12,
    ESPDistance = true,
    ESPDistanceColor = Color3.fromRGB(255, 255, 255),
    ESPDistanceSize = 11,
    ESPBone = true,
    ESPBoneColor = Color3.fromRGB(0, 255, 0),
    ESPBoneThickness = 1.5,
    ESPCount = true,
    ESPCountColor = Color3.fromRGB(255, 255, 255),
    ESPRenderDist = 500,
    ESPColorType = "Static",
    ESPDynamicSpeed = 1,
    ESPTeamColor = false,
    ESPRenderRate = 0.03,
    SnowEnabled = true,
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
local window = nil
local bgInput = nil
local espColorHue = 0
local authorDetected = false

local espDrawings = {
    boxes = {},
    lines = {},
    names = {},
    distances = {},
    bones = {},
    countText = nil,
}

-- ==================== 雪花系统（不可点击） ====================
local snowParticles = {}
local snowRunning = false
local snowContainer = nil
local snowThread = nil

local function safeDestroy(obj)
    if obj and obj.Parent then
        pcall(function() obj:Destroy() end)
    end
end

local function createSnowParticle()
    local frame = Instance.new("Frame")
    local size = math.random(3, 8)
    frame.Size = UDim2.new(0, size, 0, size)
    frame.Position = UDim2.new(math.random() / 1.5, 0, math.random() / 2, 0)
    frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    frame.BackgroundTransparency = math.random(30, 70) / 100
    frame.BorderSizePixel = 0
    frame.Active = false
    frame.Selectable = false
    frame.Parent = snowContainer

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
    }
end

local function toggleSnow(enabled)
    Config.SnowEnabled = enabled

    if not enabled then
        snowRunning = false
        if snowThread then
            task.cancel(snowThread)
            snowThread = nil
        end
        for _, data in ipairs(snowParticles) do
            safeDestroy(data.Frame)
        end
        snowParticles = {}
        if snowContainer then
            safeDestroy(snowContainer)
            snowContainer = nil
        end
        return
    end

    if not window or not window.UIElements or not window.UIElements.Main then
        return
    end

    if snowContainer then
        safeDestroy(snowContainer)
        snowContainer = nil
        snowParticles = {}
    end

    snowContainer = Instance.new("Frame")
    snowContainer.Name = "SnowContainer"
    snowContainer.Size = UDim2.new(1, 0, 1, 0)
    snowContainer.BackgroundTransparency = 1
    snowContainer.ClipsDescendants = true
    snowContainer.ZIndex = 0
    snowContainer.Active = false
    snowContainer.Selectable = false
    snowContainer.Parent = window.UIElements.Main

    for i = 1, 60 do
        local particle = createSnowParticle()
        table.insert(snowParticles, particle)
    end

    snowRunning = true

    if snowThread then
        task.cancel(snowThread)
        snowThread = nil
    end

    snowThread = task.spawn(function()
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
-- ==================== 雪花系统结束 ====================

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

local function getEspColor(plr)
    if Config.ESPColorType == "Dynamic" then
        espColorHue = (espColorHue + 0.003 * Config.ESPDynamicSpeed) % 1
        return Color3.fromHSV(espColorHue, 1, 1)
    elseif Config.ESPColorType == "Team" then
        if plr.Team == player.Team then
            return Color3.fromRGB(0, 255, 0)
        else
            return Color3.fromRGB(255, 0, 0)
        end
    elseif Config.ESPColorType == "Rainbow" then
        local hue = (tick() * 0.05 + plr.UserId * 0.001) % 1
        return Color3.fromHSV(hue, 1, 1)
    else
        return Config.ESPBoxColor
    end
end

local function worldToScreen(pos)
    local cam = workspace.CurrentCamera
    local vec, onScreen = cam:WorldToViewportPoint(pos)
    return Vector2.new(vec.X, vec.Y), onScreen
end

local function clearESP()
    for _, obj in ipairs(espDrawings.boxes) do
        pcall(function() obj.Visible = false end)
        pcall(function() obj:Remove() end)
    end
    for _, obj in ipairs(espDrawings.lines) do
        pcall(function() obj.Visible = false end)
        pcall(function() obj:Remove() end)
    end
    for _, obj in ipairs(espDrawings.names) do
        pcall(function() obj.Visible = false end)
        pcall(function() obj:Remove() end)
    end
    for _, obj in ipairs(espDrawings.distances) do
        pcall(function() obj.Visible = false end)
        pcall(function() obj:Remove() end)
    end
    for _, obj in ipairs(espDrawings.bones) do
        pcall(function() obj.Visible = false end)
        pcall(function() obj:Remove() end)
    end
    if espDrawings.countText then
        pcall(function() espDrawings.countText.Visible = false end)
        pcall(function() espDrawings.countText:Remove() end)
        espDrawings.countText = nil
    end
    espDrawings.boxes = {}
    espDrawings.lines = {}
    espDrawings.names = {}
    espDrawings.distances = {}
    espDrawings.bones = {}
end

local function toggleESP(enabled)
    espActive = enabled
    if not enabled then
        clearESP()
        return
    end
end

local function updateESP()
    if not Config.ESPEnabled then
        clearESP()
        return
    end

    clearESP()

    local playersList = Players:GetPlayers()
    local count = 0
    local cam = workspace.CurrentCamera
    local viewportSize = cam.ViewportSize
    local playerChar = player.Character
    local playerRoot = playerChar and playerChar:FindFirstChild("HumanoidRootPart")
    local screenCenterX = viewportSize.X / 2

    for _, plr in ipairs(playersList) do
        if plr == player then continue end
        local char = plr.Character
        if not char then continue end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then continue end
        if isDead(root) then continue end
        if Config.IgnoreFriends and isFriend(plr.UserId) then continue end

        local rootPos = root.Position
        local dist = playerRoot and (playerRoot.Position - rootPos).Magnitude or 999
        if dist > Config.ESPRenderDist then continue end

        count = count + 1

        local parts = {}
        local headPart = nil
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("BasePart") then
                table.insert(parts, child)
                if child.Name == "Head" then
                    headPart = child
                end
            end
        end

        if #parts == 0 then continue end

        local minX, minY = math.huge, math.huge
        local maxX, maxY = -math.huge, -math.huge
        local headPos = nil

        for _, part in ipairs(parts) do
            local pos, onScreen = worldToScreen(part.Position)
            if onScreen then
                if pos.X < minX then minX = pos.X end
                if pos.Y < minY then minY = pos.Y end
                if pos.X > maxX then maxX = pos.X end
                if pos.Y > maxY then maxY = pos.Y end
            end
            if part == headPart then
                headPos = pos
            end
        end

        if minX == math.huge or maxX == -math.huge then
            if headPart then
                local pos, onScreen = worldToScreen(headPart.Position)
                if onScreen then
                    minX = pos.X - 30
                    maxX = pos.X + 30
                    minY = pos.Y - 40
                    maxY = pos.Y + 20
                    headPos = pos
                else
                    continue
                end
            else
                continue
            end
        end

        if not headPos and headPart then
            headPos, _ = worldToScreen(headPart.Position)
        end
        if not headPos then
            headPos = Vector2.new((minX + maxX) / 2, minY)
        end

        local padding = 10
        local topLeft = Vector2.new(minX - padding, minY - padding)
        local bottomRight = Vector2.new(maxX + padding, maxY + padding)

        local espColor = getEspColor(plr)

        if Config.ESPBox then
            local box = Drawing.new("Square")
            box.Position = topLeft
            box.Size = bottomRight - topLeft
            box.Color = espColor
            box.Thickness = Config.ESPBoxThickness
            box.Filled = false
            box.Transparency = 1
            box.Visible = true
            table.insert(espDrawings.boxes, box)
        end

        if Config.ESPLine then
            local line = Drawing.new("Line")
            line.From = Vector2.new(screenCenterX, 0)
            line.To = headPos
            line.Color = Config.ESPLineColor
            line.Thickness = Config.ESPLineThickness
            line.Transparency = 1
            line.Visible = true
            table.insert(espDrawings.lines, line)
        end

        if Config.ESPName then
            local nameText = plr.Name
            if #nameText > 20 then nameText = nameText:sub(1, 18) .. ".." end
            local txt = Drawing.new("Text")
            txt.Text = nameText
            txt.Position = Vector2.new((minX + maxX) / 2, minY - padding - 16)
            txt.Color = Config.ESPNameColor
            txt.Size = Config.ESPNameSize
            txt.Center = true
            txt.Outline = true
            txt.OutlineColor = Color3.fromRGB(0, 0, 0)
            txt.Transparency = 1
            txt.Visible = true
            table.insert(espDrawings.names, txt)
        end

        if Config.ESPDistance then
            local distText = tostring(math.floor(dist)) .. "m"
            local txt = Drawing.new("Text")
            txt.Text = distText
            txt.Position = Vector2.new((minX + maxX) / 2, maxY + padding + 14)
            txt.Color = Config.ESPDistanceColor
            txt.Size = Config.ESPDistanceSize
            txt.Center = true
            txt.Outline = true
            txt.OutlineColor = Color3.fromRGB(0, 0, 0)
            txt.Transparency = 1
            txt.Visible = true
            table.insert(espDrawings.distances, txt)
        end

        if Config.ESPBone then
            local joints = {}
            local boneMap = {
                Head = "Head",
                Neck = "UpperTorso",
                Spine = "LowerTorso",
                LeftShoulder = "LeftUpperArm",
                LeftElbow = "LeftLowerArm",
                LeftWrist = "LeftHand",
                RightShoulder = "RightUpperArm",
                RightElbow = "RightLowerArm",
                RightWrist = "RightHand",
                LeftHip = "LeftUpperLeg",
                LeftKnee = "LeftLowerLeg",
                LeftAnkle = "LeftFoot",
                RightHip = "RightUpperLeg",
                RightKnee = "RightLowerLeg",
                RightAnkle = "RightFoot",
            }
            for name, partName in pairs(boneMap) do
                local part = char:FindFirstChild(partName)
                if part and part:IsA("BasePart") then
                    joints[name] = part
                end
            end
            
            local connections = {
                {"Head", "Neck"},
                {"Neck", "Spine"},
                {"Spine", "LeftShoulder"},
                {"LeftShoulder", "LeftElbow"},
                {"LeftElbow", "LeftWrist"},
                {"Spine", "RightShoulder"},
                {"RightShoulder", "RightElbow"},
                {"RightElbow", "RightWrist"},
                {"Spine", "LeftHip"},
                {"LeftHip", "LeftKnee"},
                {"LeftKnee", "LeftAnkle"},
                {"Spine", "RightHip"},
                {"RightHip", "RightKnee"},
                {"RightKnee", "RightAnkle"},
            }
            for _, conn in ipairs(connections) do
                local p1 = joints[conn[1]]
                local p2 = joints[conn[2]]
                if p1 and p2 then
                    local pos1, on1 = worldToScreen(p1.Position)
                    local pos2, on2 = worldToScreen(p2.Position)
                    if on1 and on2 then
                        local line = Drawing.new("Line")
                        line.From = pos1
                        line.To = pos2
                        line.Color = Config.ESPBoneColor
                        line.Thickness = Config.ESPBoneThickness
                        line.Transparency = 1
                        line.Visible = true
                        table.insert(espDrawings.bones, line)
                    end
                end
            end
        end
    end

    if Config.ESPCount then
        local txt = Drawing.new("Text")
        txt.Text = "玩家: " .. count
        txt.Position = Vector2.new(viewportSize.X / 2, 20)
        txt.Color = Config.ESPCountColor
        txt.Size = 18
        txt.Center = true
        txt.Outline = true
        txt.OutlineColor = Color3.fromRGB(0, 0, 0)
        txt.Transparency = 1
        txt.Visible = true
        espDrawings.countText = txt
    end
end

-- ★★★ 检测特定用户名进入游戏 ★★★
local function checkAuthorJoin(name)
    local prefixes = {"hsu", "czc", "adf"}
    local lowerName = string.lower(name)
    for _, prefix in ipairs(prefixes) do
        if string.sub(lowerName, 1, #prefix) == prefix then
            return true
        end
    end
    return false
end

-- ★★★ 循环发送消息（只在检测到作者后启动） ★★★
local function startMessageLoop()
    local function sendAuthorMessage(msg)
        local Event = game:GetService("ReplicatedStorage").Remotes.Chat.ServerChatMessage
        pcall(function()
            firesignal(Event.OnClientEvent, msg, nil, true)
        end)
    end

    task.spawn(function()
        local messages = {
            "dyk:如果喜欢做我做的脚本的话可以加我的q群目前没有喵",
            "脚本为缝合me也不怎么会做脚本喵",
            "如果觉得我脚本很垃圾的话就把me脚本从你的粘贴板里消失吧喵"
        }
        
        -- 先发送进入消息
        sendAuthorMessage("czc进来一起玩了喵")
        
        -- 然后循环发送
        while true do
            local delayTime = math.random(35, 50)
            task.wait(delayTime)
            local selected = messages[math.random(1, #messages)]
            sendAuthorMessage(selected)
        end
    end)
end

-- ★★★ 检测当前已在游戏中的玩家 ★★★
task.spawn(function()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and checkAuthorJoin(plr.Name) then
            authorDetected = true
            startMessageLoop()
            break
        end
    end
end)

-- ★★★ 监听新玩家加入 ★★★
Players.PlayerAdded:Connect(function(plr)
    if plr ~= player and checkAuthorJoin(plr.Name) and not authorDetected then
        authorDetected = true
        startMessageLoop()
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

    task.wait(0.1)
    if window then
        window:SetBackgroundImageTransparency(Config.UITransparency)
    end

    -- RageBot标签页
    local rageTab = window:Tab({
        Title = "RageBot",
        IconThemed = true,
    })

    rageTab:Toggle({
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
        Opened = false,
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
        Opened = false,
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

    -- ESP标签页
    local espTab = window:Tab({
        Title = "ESP",
        IconThemed = true,
    })

    espTab:Toggle({
        Title = "ESP",
        Desc = "启用/禁用ESP透视",
        Value = Config.ESPEnabled,
        Callback = function(value)
            Config.ESPEnabled = value
            toggleESP(value)
            if value then
                updateESP()
            end
        end,
    })

    local espGeneral = espTab:Section({
        Title = "通用设置",
        Box = true,
        Opened = false,
    })

    espGeneral:Slider({
        Title = "渲染距离",
        Desc = "ESP显示的最大距离",
        Value = {
            Min = 50,
            Max = 1000,
            Default = Config.ESPRenderDist,
        },
        Step = 10,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPRenderDist = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espGeneral:Toggle({
        Title = "队伍颜色",
        Desc = "根据队伍显示不同颜色",
        Value = Config.ESPTeamColor,
        Callback = function(value)
            Config.ESPTeamColor = value
            if value then
                Config.ESPColorType = "Team"
            elseif Config.ESPColorType == "Team" then
                Config.ESPColorType = "Static"
            end
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espGeneral:Dropdown({
        Title = "颜色模式",
        Desc = "选择ESP颜色风格",
        Values = {"Static", "Dynamic", "Rainbow", "Team"},
        Value = Config.ESPColorType,
        Callback = function(value)
            Config.ESPColorType = value
            if value == "Team" then
                Config.ESPTeamColor = true
            end
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espGeneral:Slider({
        Title = "动态速度",
        Desc = "动态/彩虹颜色变化速度",
        Value = {
            Min = 0.1,
            Max = 5,
            Default = Config.ESPDynamicSpeed,
        },
        Step = 0.1,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPDynamicSpeed = value
        end,
    })

    espGeneral:Slider({
        Title = "更新速度",
        Desc = "ESP刷新速度（越低越流畅）",
        Value = {
            Min = 0.01,
            Max = 0.2,
            Default = Config.ESPRenderRate,
        },
        Step = 0.005,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPRenderRate = value
        end,
    })

    local espVisual = espTab:Section({
        Title = "视觉元素",
        Box = true,
        Opened = false,
    })

    espVisual:Toggle({
        Title = "方框",
        Desc = "显示玩家方框（全身包裹）",
        Value = Config.ESPBox,
        Callback = function(value)
            Config.ESPBox = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Slider({
        Title = "方框粗细",
        Desc = "方框边框粗细",
        Value = {
            Min = 0.5,
            Max = 5,
            Default = Config.ESPBoxThickness,
        },
        Step = 0.5,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPBoxThickness = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Colorpicker({
        Title = "方框颜色",
        Desc = "静态模式下的方框颜色",
        Default = Config.ESPBoxColor,
        Callback = function(value)
            Config.ESPBoxColor = value
            if Config.ESPEnabled and Config.ESPColorType == "Static" then updateESP() end
        end,
    })

    espVisual:Toggle({
        Title = "天线",
        Desc = "从屏幕顶部正中央延伸到玩家",
        Value = Config.ESPLine,
        Callback = function(value)
            Config.ESPLine = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Slider({
        Title = "天线粗细",
        Desc = "天线线条粗细",
        Value = {
            Min = 0.5,
            Max = 5,
            Default = Config.ESPLineThickness,
        },
        Step = 0.5,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPLineThickness = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Colorpicker({
        Title = "天线颜色",
        Desc = "天线的颜色",
        Default = Config.ESPLineColor,
        Callback = function(value)
            Config.ESPLineColor = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Toggle({
        Title = "骨骼",
        Desc = "显示玩家骨骼关节连线",
        Value = Config.ESPBone,
        Callback = function(value)
            Config.ESPBone = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Slider({
        Title = "骨骼粗细",
        Desc = "骨骼线条粗细",
        Value = {
            Min = 0.5,
            Max = 5,
            Default = Config.ESPBoneThickness,
        },
        Step = 0.5,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPBoneThickness = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Colorpicker({
        Title = "骨骼颜色",
        Desc = "骨骼的颜色",
        Default = Config.ESPBoneColor,
        Callback = function(value)
            Config.ESPBoneColor = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Toggle({
        Title = "名字显示",
        Desc = "显示玩家用户名",
        Value = Config.ESPName,
        Callback = function(value)
            Config.ESPName = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Slider({
        Title = "名字大小",
        Desc = "名字字体大小",
        Value = {
            Min = 8,
            Max = 24,
            Default = Config.ESPNameSize,
        },
        Step = 1,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPNameSize = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Colorpicker({
        Title = "名字颜色",
        Desc = "名字的颜色",
        Default = Config.ESPNameColor,
        Callback = function(value)
            Config.ESPNameColor = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Toggle({
        Title = "距离显示",
        Desc = "显示与玩家的距离",
        Value = Config.ESPDistance,
        Callback = function(value)
            Config.ESPDistance = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Slider({
        Title = "距离大小",
        Desc = "距离字体大小",
        Value = {
            Min = 8,
            Max = 24,
            Default = Config.ESPDistanceSize,
        },
        Step = 1,
        IsTooltip = true,
        Callback = function(value)
            Config.ESPDistanceSize = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Colorpicker({
        Title = "距离颜色",
        Desc = "距离文字颜色",
        Default = Config.ESPDistanceColor,
        Callback = function(value)
            Config.ESPDistanceColor = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Toggle({
        Title = "人数显示",
        Desc = "屏幕上方显示玩家数量",
        Value = Config.ESPCount,
        Callback = function(value)
            Config.ESPCount = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Colorpicker({
        Title = "人数颜色",
        Desc = "人数文字颜色",
        Default = Config.ESPCountColor,
        Callback = function(value)
            Config.ESPCountColor = value
            if Config.ESPEnabled then updateESP() end
        end,
    })

    espVisual:Button({
        Title = "刷新ESP",
        Desc = "立即刷新所有ESP元素",
        Callback = function()
            if Config.ESPEnabled then
                updateESP()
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
        Opened = false,
    })

    uiSection:Slider({
        Title = "UI透明度",
        Desc = "调整UI背景透明度（背景图同步变化）",
        Value = {
            Min = 0,
            Max = 0.8,
            Default = Config.UITransparency,
        },
        Step = 0.01,
        IsTooltip = true,
        Callback = function(value)
            Config.UITransparency = value
            if window then
                window:SetBackgroundTransparency(value)
                window:SetBackgroundImageTransparency(value)
            end
        end,
    })

    uiSection:Slider({
        Title = "窗口宽度",
        Desc = "调整窗口宽度",
        Value = {
            Min = 400,
            Max = 1000,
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
            Min = 300,
            Max = 900,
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

    uiSection:Toggle({
        Title = "雪花效果",
        Desc = "显示飘雪特效",
        Value = Config.SnowEnabled,
        Callback = function(value)
            toggleSnow(value)
        end,
    })

    local bgSection = uiTab:Section({
        Title = "自定义背景",
        Box = true,
        Opened = false,
    })

    bgInput = bgSection:Input({
        Title = "背景图链接",
        Desc = "输入新链接后点击下方按钮应用",
        Placeholder = "https://example.com/image.png",
        Value = "",
        Callback = function(value) end,
    })

    bgSection:Button({
        Title = "应用背景图",
        Desc = "使用输入框中的链接更换背景",
        Callback = function()
            local value = bgInput and bgInput.Value or ""
            if value and value ~= "" then
                if window then
                    window:SetBackgroundImage(value)
                    window:SetBackgroundImageTransparency(Config.UITransparency)
                    window:Notify({
                        Title = "背景已更新",
                        Content = "已更换为用户自定义背景图",
                        Duration = 2,
                    })
                end
            else
                window:Notify({
                    Title = "错误",
                    Content = "请输入有效的图片链接",
                    Duration = 2,
                })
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
                window:SetBackgroundImageTransparency(Config.UITransparency)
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
                window:SetBackgroundImageTransparency(Config.UITransparency)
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
    local espUpdateTimer = 0

    task.spawn(function()
        task.wait(0.5)
        if Config.SnowEnabled then
            toggleSnow(true)
        end
    end)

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
            espUpdateTimer = espUpdateTimer + dt
            if espUpdateTimer >= Config.ESPRenderRate then
                espUpdateTimer = 0
                updateESP()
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
        if Config.ESPEnabled then
            updateESP()
        end
    end)

    refreshFriendsCache()
    updateStatsDisplay()
    task.wait(0.5)
    window:SetBackgroundTransparency(Config.UITransparency)
    window:SetBackgroundImageTransparency(Config.UITransparency)
    updateESP()

    return window
end

pcall(CreateUI)
                            

                                        })
                    
