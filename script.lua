--[[
    Arsenal Script By Toddyx
    Versão: 3.0 ULTRA
]]

-- ========================
-- SERVIÇOS
-- ========================
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Cam = game.Workspace.CurrentCamera
local localPlayer = Players.LocalPlayer

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local currentPlatform = isMobile and "Mobile" or "PC"

-- ========================
-- MÓDULO: CONFIG SYSTEM
-- ========================
local Config = {
    Aim = {
        Enabled = false,
        FOV = 100,
        Smooth = 0.1,
        Bone = "Head",
        Prediction = false,
        VisibleCheck = false,
        Keybind = Enum.UserInputType.MouseButton2,
        TargetLock = false,
        TargetLockKey = Enum.KeyCode.E,
        Priority = "Closest to Crosshair",
        AntiSwitch = true,
        AntiSwitchTime = 1.5,
        DynamicSmooth = false,
    },
    ESP = {
        Enabled = false,
        Boxes = false,
        Tracers = false,
        Names = false,
        Skeleton = false,
        HealthBar = false,
        Distance = false,
        Offscreen = false,
        Chams = false,
        VisibleOnly = false,
        FadeDistance = false,
        PriorityHighlight = false,
        PriorityRange = 30,
        TeamCheck = true,
        Color = Color3.fromRGB(255, 0, 0),
        SkeletonColor = Color3.fromRGB(255, 255, 255),
        KeyToggle = false,
        KeyBind = Enum.KeyCode.Z,
        Visible = true,
    },
    Player = {
        WalkSpeed = 16,
        WSEnabled = false,
        JumpPower = 50,
        JPEnabled = false,
        FlyEnabled = false,
        FlySpeed = 50,
        Noclip = false,
        AntiRagdoll = false,
        AntiFall = false,
        BunnyHop = false,
        Strafe = false,
        VelocityControl = false,
        VelocityAmount = 1.0,
    },
    Combat = {
        Hitbox = false,
        HitboxTeamCheck = true,
        NoRecoil = false,
        NoSpread = false,
        HitSound = false,
        HitSoundId = "rbxassetid://4612378535",
    },
    Misc = {
        AntiAFK = false,
        FPSBoost = false,
        DebugMode = false,
        KeybindOverlay = false,
        SpectatorDetection = false,
        AntiLock = false,
        FakeMovement = false,
        EnemyWarning = false,
        EnemyWarningRange = 50,
        FPSLimit = 60,
    },
}

-- ========================
-- MÓDULO: STATE SYSTEM
-- ========================
local State = {
    currentTarget = nil,
    lastTargetSwitchTime = 0,
    lockedTarget = nil,
    lockEnabled = false,
    spectators = {},
    flyConnection = nil,
    flyEnabled = false,
    mobileAimbotEnabled = false,
    mobileFlyUp = false,
    mobileFlyDown = false,
    dashCooldown = false,
    teleportEnabled = false,
    teleportConnection = nil,
    radarDots = {},
    skeletonLines = {},
    healthBars = {},
    crosshairLines = {},
    offscreenArrows = {},
    distanceLabels = {},
    originalSizes = {},
    removedEffects = {},
    mobileGui = nil,
    mobileButtons = {},
    keybindOverlayGui = nil,
    warningLabel = nil,
    debugLabel = nil,
    autoReloadEnabled = false,
}

-- ========================
-- MÓDULO: UTILS
-- ========================
local Utils = {}

function Utils.isEnemy(player)
    if player.Team == nil or localPlayer.Team == nil then return true end
    return player.Team ~= localPlayer.Team
end

function Utils.isVisible(player)
    if not player.Character then return false end
    local head = player.Character:FindFirstChild("Head")
    if not head then return false end
    local ray = Ray.new(Cam.CFrame.Position, (head.Position - Cam.CFrame.Position).Unit * 999)
    local hit = game.Workspace:FindPartOnRayWithIgnoreList(ray, {localPlayer.Character, Cam})
    return hit and hit:IsDescendantOf(player.Character)
end

function Utils.getScreenPos(pos)
    return Cam:WorldToViewportPoint(pos)
end

function Utils.getDistance(player)
    local myHRP = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if myHRP and hrp then
        return (hrp.Position - myHRP.Position).Magnitude
    end
    return math.huge
end

function Utils.getHP(player)
    local hum = player.Character and player.Character:FindFirstChild("Humanoid")
    return hum and hum.Health or math.huge
end

function Utils.getCrosshairDist(player, bone)
    local char = player.Character
    if not char then return math.huge end
    local part = char:FindFirstChild(bone) or char:FindFirstChild("Head")
    if not part then return math.huge end
    local pos, vis = Cam:WorldToViewportPoint(part.Position)
    if not vis then return math.huge end
    local center = Vector2.new(Cam.ViewportSize.X / 2, Cam.ViewportSize.Y / 2)
    return (Vector2.new(pos.X, pos.Y) - center).Magnitude
end

-- ========================
-- MÓDULO: AIM
-- ========================
local AimModule = {}

local BONES = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
}

function AimModule.getBonePos(character, bone)
    if bone == "Random" then
        local b = {"Head","UpperTorso","LowerTorso"}
        bone = b[math.random(1, #b)]
    end
    local part = character:FindFirstChild(bone) or character:FindFirstChild("UpperTorso")
    return part and part.Position
end

function AimModule.getPredicted(player, bone)
    if not player.Character then return nil end
    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
    local bonePos = AimModule.getBonePos(player.Character, bone)
    if not hrp or not bonePos then return nil end
    if Config.Aim.Prediction then
        local vel = hrp.Velocity
        local dist = (bonePos - Cam.CFrame.Position).Magnitude
        return bonePos + vel * (dist / 600)
    end
    return bonePos
end

function AimModule.getSmooth(target)
    if not Config.Aim.DynamicSmooth then return Config.Aim.Smooth end
    local dist = Utils.getDistance(target)
    local base = Config.Aim.Smooth
    local factor = math.clamp(dist / 200, 1, 3)
    return base * factor
end

function AimModule.getBestTarget()
    -- Se target lock ativo e alvo vivo, mantém
    if State.lockEnabled and State.lockedTarget then
        local t = State.lockedTarget
        if t.Character and t.Character:FindFirstChild("Humanoid") and t.Character.Humanoid.Health > 0 then
            return t
        else
            State.lockedTarget = nil
        end
    end

    -- Anti-switch: evita trocar alvo muito rápido
    local now = tick()
    if Config.Aim.AntiSwitch and State.currentTarget and (now - State.lastTargetSwitchTime) < Config.Aim.AntiSwitchTime then
        local t = State.currentTarget
        if t.Character and t.Character:FindFirstChild("Humanoid") and t.Character.Humanoid.Health > 0 then
            local crossDist = Utils.getCrosshairDist(t, Config.Aim.Bone)
            if crossDist <= Config.Aim.FOV then return t end
        end
    end

    local candidates = {}
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            if Config.Aim.VisibleCheck and not Utils.isVisible(player) then continue end
            local crossDist = Utils.getCrosshairDist(player, Config.Aim.Bone)
            if crossDist <= Config.Aim.FOV then
                table.insert(candidates, {
                    player = player,
                    crossDist = crossDist,
                    hp = Utils.getHP(player),
                    dist = Utils.getDistance(player),
                })
            end
        end
    end

    if #candidates == 0 then return nil end

    -- Priority system
    table.sort(candidates, function(a, b)
        local p = Config.Aim.Priority
        if p == "Lowest HP" then return a.hp < b.hp
        elseif p == "Closest" then return a.dist < b.dist
        else return a.crossDist < b.crossDist end
    end)

    local best = candidates[1].player
    if best ~= State.currentTarget then
        State.lastTargetSwitchTime = now
        State.currentTarget = best
    end
    return best
end

-- FOV Sound
local fovSound = Instance.new("Sound")
fovSound.SoundId = "rbxassetid://6042053626"
fovSound.Volume = 0.5
fovSound.Parent = game.Workspace

-- Hit Sound
local hitSound = Instance.new("Sound")
hitSound.SoundId = Config.Combat.HitSoundId
hitSound.Volume = 0.7
hitSound.Parent = game.Workspace

-- ========================
-- MÓDULO: ESP
-- ========================
local ESPModule = {}

function ESPModule.getAlpha(player)
    if not Config.ESP.FadeDistance then return 1 end
    local dist = Utils.getDistance(player)
    return math.clamp(1 - (dist / 500), 0.15, 1)
end

function ESPModule.getPriorityColor(player)
    if not Config.ESP.PriorityHighlight then return Config.ESP.Color end
    local dist = Utils.getDistance(player)
    if dist <= Config.ESP.PriorityRange then
        return Color3.fromRGB(255, 100, 0)
    end
    return Config.ESP.Color
end

function ESPModule.clearAll()
    for _, l in pairs(State.skeletonLines) do l:Remove() end
    State.skeletonLines = {}
    for _, b in pairs(State.healthBars) do
        if b.bg then b.bg:Remove() end
        if b.fill then b.fill:Remove() end
    end
    State.healthBars = {}
    for _, l in pairs(State.distanceLabels) do l:Remove() end
    State.distanceLabels = {}
    for _, a in pairs(State.offscreenArrows) do a:Remove() end
    State.offscreenArrows = {}
end

function ESPModule.updateSkeleton()
    for _, l in pairs(State.skeletonLines) do l:Remove() end
    State.skeletonLines = {}
    if not Config.ESP.Skeleton or not Config.ESP.Visible then return end
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            if Config.ESP.VisibleOnly and not Utils.isVisible(player) then continue end
            local alpha = ESPModule.getAlpha(player)
            local color = ESPModule.getPriorityColor(player)
            for _, bone in pairs(BONES) do
                local p0 = player.Character:FindFirstChild(bone[1])
                local p1 = player.Character:FindFirstChild(bone[2])
                if p0 and p1 then
                    local pos0, vis0 = Cam:WorldToViewportPoint(p0.Position)
                    local pos1, vis1 = Cam:WorldToViewportPoint(p1.Position)
                    if vis0 and vis1 then
                        local line = Drawing.new("Line")
                        line.From = Vector2.new(pos0.X, pos0.Y)
                        line.To = Vector2.new(pos1.X, pos1.Y)
                        line.Color = Config.ESP.SkeletonColor
                        line.Thickness = 1.5
                        line.Transparency = alpha
                        line.Visible = true
                        table.insert(State.skeletonLines, line)
                    end
                end
            end
        end
    end
end

function ESPModule.updateHealthBars()
    for _, b in pairs(State.healthBars) do
        if b.bg then b.bg:Remove() end
        if b.fill then b.fill:Remove() end
    end
    State.healthBars = {}
    if not Config.ESP.HealthBar or not Config.ESP.Visible then return end
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            if Config.ESP.VisibleOnly and not Utils.isVisible(player) then continue end
            local hum = player.Character:FindFirstChild("Humanoid")
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            if hum and hrp then
                local pos, vis = Cam:WorldToViewportPoint(hrp.Position)
                if vis then
                    local hp = hum.Health / hum.MaxHealth
                    local alpha = ESPModule.getAlpha(player)
                    local bh, bw = 40, 5
                    local x, y = pos.X - 20, pos.Y - bh / 2
                    local bg = Drawing.new("Square")
                    bg.Size = Vector2.new(bw, bh)
                    bg.Position = Vector2.new(x, y)
                    bg.Color = Color3.fromRGB(0,0,0)
                    bg.Filled = true
                    bg.Visible = true
                    bg.Transparency = 0.5 * alpha
                    local fill = Drawing.new("Square")
                    fill.Size = Vector2.new(bw, bh * hp)
                    fill.Position = Vector2.new(x, y + bh * (1 - hp))
                    fill.Color = Color3.fromRGB(0, 255 * hp, 0)
                    fill.Filled = true
                    fill.Visible = true
                    fill.Transparency = 1 - alpha
                    table.insert(State.healthBars, {bg=bg, fill=fill})
                end
            end
        end
    end
end

function ESPModule.updateDistance()
    for _, l in pairs(State.distanceLabels) do l:Remove() end
    State.distanceLabels = {}
    if not Config.ESP.Distance or not Config.ESP.Visible then return end
    local myHRP = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myHRP then return end
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            if Config.ESP.VisibleOnly and not Utils.isVisible(player) then continue end
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local pos, vis = Cam:WorldToViewportPoint(hrp.Position)
                if vis then
                    local dist = math.floor((hrp.Position - myHRP.Position).Magnitude)
                    local alpha = ESPModule.getAlpha(player)
                    local color = ESPModule.getPriorityColor(player)
                    local label = Drawing.new("Text")
                    label.Text = dist .. "m"
                    label.Size = 14
                    label.Color = color
                    label.Outline = true
                    label.Transparency = 1 - alpha
                    label.Position = Vector2.new(pos.X + 10, pos.Y)
                    label.Visible = true
                    table.insert(State.distanceLabels, label)
                end
            end
        end
    end
end

function ESPModule.updateOffscreen()
    for _, a in pairs(State.offscreenArrows) do a:Remove() end
    State.offscreenArrows = {}
    if not Config.ESP.Offscreen or not Config.ESP.Visible then return end
    local center = Vector2.new(Cam.ViewportSize.X / 2, Cam.ViewportSize.Y / 2)
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local pos, vis = Cam:WorldToViewportPoint(hrp.Position)
                if not vis or pos.Z < 0 then
                    local dir = (Vector2.new(pos.X, pos.Y) - center)
                    if dir.Magnitude == 0 then continue end
                    dir = dir.Unit
                    local angle = math.atan2(dir.Y, dir.X)
                    local radius = math.min(center.X, center.Y) - 30
                    local arrowPos = center + Vector2.new(math.cos(angle), math.sin(angle)) * radius
                    local arrow = Drawing.new("Triangle")
                    arrow.PointA = arrowPos + Vector2.new(math.cos(angle)*10, math.sin(angle)*10)
                    arrow.PointB = arrowPos + Vector2.new(math.cos(angle+2.5)*8, math.sin(angle+2.5)*8)
                    arrow.PointC = arrowPos + Vector2.new(math.cos(angle-2.5)*8, math.sin(angle-2.5)*8)
                    arrow.Color = ESPModule.getPriorityColor(player)
                    arrow.Filled = true
                    arrow.Visible = true
                    table.insert(State.offscreenArrows, arrow)
                end
            end
        end
    end
end

function ESPModule.updateChams()
    if not Config.ESP.Chams then return end
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            for _, part in pairs(player.Character:GetDescendants()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                    part.Material = Enum.Material.Neon
                    part.Color = ESPModule.getPriorityColor(player)
                end
            end
        end
    end
end

-- ========================
-- MÓDULO: WARNING SYSTEM
-- ========================
local WarningSystem = {}
State.warningLabel = Drawing.new("Text")
State.warningLabel.Visible = false
State.warningLabel.Size = 20
State.warningLabel.Color = Color3.fromRGB(255, 80, 80)
State.warningLabel.Outline = true
State.warningLabel.Center = true
State.warningLabel.Position = Vector2.new(Cam.ViewportSize.X / 2, Cam.ViewportSize.Y * 0.2)

function WarningSystem.update()
    if not Config.Misc.EnemyWarning then
        State.warningLabel.Visible = false
        return
    end
    local nearest = nil
    local nearestDist = math.huge
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            local dist = Utils.getDistance(player)
            if dist < nearestDist then
                nearestDist = dist
                nearest = player
            end
        end
    end
    if nearest and nearestDist <= Config.Misc.EnemyWarningRange then
        State.warningLabel.Text = "⚠ ENEMY NEARBY! [" .. math.floor(nearestDist) .. "m] " .. nearest.Name
        State.warningLabel.Visible = true
        State.warningLabel.Position = Vector2.new(Cam.ViewportSize.X / 2, Cam.ViewportSize.Y * 0.2)
    else
        State.warningLabel.Visible = false
    end
end

-- ========================
-- MÓDULO: DEBUG
-- ========================
State.debugLabel = Drawing.new("Text")
State.debugLabel.Visible = false
State.debugLabel.Size = 14
State.debugLabel.Color = Color3.fromRGB(100, 255, 100)
State.debugLabel.Outline = true
State.debugLabel.Position = Vector2.new(10, 50)

local function updateDebug()
    if not Config.Misc.DebugMode then
        State.debugLabel.Visible = false
        return
    end
    State.debugLabel.Visible = true
    local target = State.currentTarget
    local targetName = target and target.Name or "None"
    local targetDist = target and math.floor(Utils.getDistance(target)) or 0
    local targetHP = target and math.floor(Utils.getHP(target)) or 0
    local locked = State.lockEnabled and "YES" or "NO"
    local fps = math.floor(1 / math.max(RunService.RenderStepped:Wait(), 0.001))
    State.debugLabel.Text = string.format(
        "[DEBUG]\nTarget: %s\nDist: %dm\nHP: %d\nLocked: %s\nFPS: %d\nMode: %s\nSpectators: %d",
        targetName, targetDist, targetHP, locked, fps, currentPlatform, #State.spectators
    )
end

-- ========================
-- MÓDULO: SPECTATOR DETECTION
-- ========================
local function updateSpectatorDetection()
    if not Config.Misc.SpectatorDetection then return end
    State.spectators = {}
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer then
            local cam = player.Character and player.Character:FindFirstChildOfClass("Camera")
            -- Detecta via CurrentCamera subject
            if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
                -- Player sem corpo = possível espectador
                table.insert(State.spectators, player.Name)
            end
        end
    end
end

-- ========================
-- MÓDULO: ANTI LOCK
-- ========================
local antiLockConn = nil

local function startAntiLock()
    antiLockConn = RunService.Heartbeat:Connect(function()
        if not Config.Misc.AntiLock then return end
        local char = localPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            -- Movimento imprevisível leve
            local offset = Vector3.new(
                math.sin(tick() * 7) * 0.3,
                0,
                math.cos(tick() * 5) * 0.3
            )
            hrp.CFrame = hrp.CFrame * CFrame.new(offset)
        end
    end)
end

-- ========================
-- MÓDULO: FAKE MOVEMENT
-- ========================
local fakeMovConn = nil

local function startFakeMovement()
    fakeMovConn = RunService.Heartbeat:Connect(function()
        if not Config.Player.FakeMovement then return end
        local char = localPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChild("Humanoid")
        if hrp and hum and hum.MoveDirection.Magnitude > 0 then
            -- Adiciona micro variações no movimento
            local t = tick()
            local sway = Vector3.new(
                math.sin(t * 3) * 0.1,
                0,
                math.cos(t * 4) * 0.1
            )
            hrp.CFrame = hrp.CFrame * CFrame.new(sway)
        end
    end)
end

-- ========================
-- MÓDULO: KEYBIND OVERLAY
-- ========================
local function createKeybindOverlay()
    if State.keybindOverlayGui then State.keybindOverlayGui:Destroy() end
    local gui = Instance.new("ScreenGui")
    gui.Name = "KeybindOverlay"
    gui.ResetOnSpawn = false
    gui.Parent = localPlayer.PlayerGui

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 160, 0, 180)
    frame.Position = UDim2.new(0, 10, 0.5, -90)
    frame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    frame.BackgroundTransparency = 0.3
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = frame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 25)
    title.BackgroundTransparency = 1
    title.Text = "⌨ KEYBINDS"
    title.TextColor3 = Color3.fromRGB(255, 200, 50)
    title.TextSize = 13
    title.Font = Enum.Font.GothamBold
    title.Parent = frame

    local binds = {
        {"Q", "Dash"},
        {"E", "Target Lock"},
        {"Z", "ESP Toggle"},
        {"RMB", "Aimbot"},
        {"Space", "BHop/Fly Up"},
        {"Shift", "Fly Down"},
    }

    for i, bind in pairs(binds) do
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -10, 0, 22)
        label.Position = UDim2.new(0, 5, 0, 20 + (i - 1) * 24)
        label.BackgroundTransparency = 1
        label.Text = "[" .. bind[1] .. "] " .. bind[2]
        label.TextColor3 = Color3.fromRGB(200, 200, 200)
        label.TextSize = 12
        label.Font = Enum.Font.Gotham
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Parent = frame
    end

    State.keybindOverlayGui = gui
end

-- ========================
-- MÓDULO: WEAPON SYSTEM
-- ========================
local WeaponSystem = {}
local weaponConfigs = {}
local lastWeapon = nil

local function getCurrentWeapon()
    local char = localPlayer.Character
    if not char then return nil end
    for _, tool in pairs(char:GetChildren()) do
        if tool:IsA("Tool") then return tool.Name end
    end
    return nil
end

RunService.Heartbeat:Connect(function()
    local weapon = getCurrentWeapon()
    if weapon and weapon ~= lastWeapon then
        lastWeapon = weapon
        -- Carrega config da arma se existir
        if weaponConfigs[weapon] then
            local wc = weaponConfigs[weapon]
            if wc.FOV then Config.Aim.FOV = wc.FOV end
            if wc.Smooth then Config.Aim.Smooth = wc.Smooth end
        end
    end
end)

-- ========================
-- FOV RINGS
-- ========================
local FOVring = Drawing.new("Circle")
FOVring.Visible = false
FOVring.Thickness = 2
FOVring.Color = Color3.fromRGB(255, 0, 0)
FOVring.Filled = false
FOVring.Radius = 100
FOVring.Position = Cam.ViewportSize / 2

local FOVring2 = Drawing.new("Circle")
FOVring2.Visible = false
FOVring2.Thickness = 2
FOVring2.Color = Color3.fromRGB(0, 255, 0)
FOVring2.Filled = false
FOVring2.Radius = 100
FOVring2.Position = Cam.ViewportSize / 2

RunService:BindToRenderStep("FOVUpdate", 1, function()
    FOVring.Position = Cam.ViewportSize / 2
    FOVring2.Position = Cam.ViewportSize / 2
end)

-- FPS / TIMER
local fpsLabel = Drawing.new("Text")
fpsLabel.Visible = false
fpsLabel.Size = 16
fpsLabel.Color = Color3.fromRGB(255,255,255)
fpsLabel.Outline = true
fpsLabel.Position = Vector2.new(10, 10)

local sessionStart = os.time()
local timerLabel = Drawing.new("Text")
timerLabel.Visible = false
timerLabel.Size = 16
timerLabel.Color = Color3.fromRGB(255,255,255)
timerLabel.Outline = true
timerLabel.Position = Vector2.new(10, 30)

-- ========================
-- MÓDULO: PLAYER MOVEMENT
-- ========================
local PlayerModule = {}

local originalBrightness = Lighting.Brightness
local originalAmbient = Lighting.Ambient
local originalOutdoor = Lighting.OutdoorAmbient

function PlayerModule.enableFullbright()
    Lighting.Brightness = 10
    Lighting.Ambient = Color3.fromRGB(255,255,255)
    Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
end

function PlayerModule.disableFullbright()
    Lighting.Brightness = originalBrightness
    Lighting.Ambient = originalAmbient
    Lighting.OutdoorAmbient = originalOutdoor
end

function PlayerModule.enableFPSBoost()
    for _, obj in pairs(Lighting:GetDescendants()) do
        if obj:IsA("PostEffect") or obj:IsA("Sky") then
            obj.Enabled = false
            table.insert(State.removedEffects, obj)
        end
    end
    for _, obj in pairs(game.Workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
            obj.Enabled = false
            table.insert(State.removedEffects, obj)
        end
    end
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 9e9
end

function PlayerModule.disableFPSBoost()
    for _, obj in pairs(State.removedEffects) do
        pcall(function() obj.Enabled = true end)
    end
    State.removedEffects = {}
    Lighting.GlobalShadows = true
end

function PlayerModule.stopFly()
    State.flyEnabled = false
    if State.flyConnection then State.flyConnection:Disconnect() State.flyConnection = nil end
    local char = localPlayer.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChild("Humanoid")
        if hrp then
            local bv = hrp:FindFirstChild("FlyBodyVelocity")
            local bg = hrp:FindFirstChild("FlyBodyGyro")
            if bv then bv:Destroy() end
            if bg then bg:Destroy() end
            hrp.AssemblyLinearVelocity = Vector3.new(0,0,0)
        end
        if hum then hum.PlatformStand = false end
    end
end

function PlayerModule.startFly(mobile)
    local char = localPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChild("Humanoid")
    if not hrp or not hum then return end
    hum.PlatformStand = true
    local bg = Instance.new("BodyGyro")
    bg.Name = "FlyBodyGyro"
    bg.MaxTorque = Vector3.new(9e9,9e9,9e9)
    bg.D = 100
    bg.CFrame = hrp.CFrame
    bg.Parent = hrp
    local bv = Instance.new("BodyVelocity")
    bv.Name = "FlyBodyVelocity"
    bv.MaxForce = Vector3.new(9e9,9e9,9e9)
    bv.P = 1000
    bv.Velocity = Vector3.new(0,0,0)
    bv.Parent = hrp
    State.flyEnabled = true
    State.flyConnection = RunService.RenderStepped:Connect(function()
        if not State.flyEnabled then return end
        local c = localPlayer.Character
        if not c then return end
        local h = c:FindFirstChild("HumanoidRootPart")
        local b = h and h:FindFirstChild("FlyBodyGyro")
        local v = h and h:FindFirstChild("FlyBodyVelocity")
        if not h or not b or not v then return end
        local move = Vector3.new(0,0,0)
        local cf = Cam.CFrame
        if mobile then
            local hum2 = c:FindFirstChild("Humanoid")
            if hum2 then
                local md = hum2.MoveDirection
                if md.Magnitude > 0 then move = move + md * Config.Player.FlySpeed end
            end
            if State.mobileFlyUp then move = move + Vector3.new(0,1,0) end
            if State.mobileFlyDown then move = move - Vector3.new(0,1,0) end
        else
            if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + cf.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.S) then move = move - cf.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.A) then move = move - cf.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + cf.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0,1,0) end
            if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0,1,0) end
        end
        v.Velocity = move.Magnitude > 0 and move.Unit * Config.Player.FlySpeed or Vector3.new(0,0,0)
        b.CFrame = CFrame.new(h.Position, h.Position + cf.LookVector)
    end)
end

-- ========================
-- MÓDULO: HITBOX
-- ========================
local function applyHitbox()
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character then
            if Config.Combat.HitboxTeamCheck and not Utils.isEnemy(player) then continue end
            local parts = {"RightUpperLeg","LeftUpperLeg","HeadHB","HumanoidRootPart"}
            for _, pn in pairs(parts) do
                local part = player.Character:FindFirstChild(pn)
                if part then
                    if not State.originalSizes[player.Name] then State.originalSizes[player.Name] = {} end
                    if not State.originalSizes[player.Name][pn] then
                        State.originalSizes[player.Name][pn] = part.Size
                    end
                    part.CanCollide = false
                    part.Transparency = 0.75
                    part.Size = Vector3.new(21,21,21)
                end
            end
        end
    end
end

local function removeHitbox()
    for _, player in pairs(Players:GetPlayers()) do
        if player.Character and State.originalSizes[player.Name] then
            for pn, sz in pairs(State.originalSizes[player.Name]) do
                local part = player.Character:FindFirstChild(pn)
                if part then part.Size = sz part.Transparency = 0 end
            end
        end
    end
    State.originalSizes = {}
end

-- ========================
-- MÓDULO: RADAR
-- ========================
local function updateRadar(radarEnabled, radarSize, radarRange)
    for _, d in pairs(State.radarDots) do d:Remove() end
    State.radarDots = {}
    if not radarEnabled then return end
    local cx = Cam.ViewportSize.X - radarSize / 2 - 10
    local cy = radarSize / 2 + 10
    local bg = Drawing.new("Circle")
    bg.Position = Vector2.new(cx, cy)
    bg.Radius = radarSize / 2
    bg.Color = Color3.fromRGB(0,0,0)
    bg.Transparency = 0.5
    bg.Filled = true
    bg.Visible = true
    table.insert(State.radarDots, bg)
    local border = Drawing.new("Circle")
    border.Position = Vector2.new(cx, cy)
    border.Radius = radarSize / 2
    border.Color = Color3.fromRGB(255,255,255)
    border.Thickness = 1
    border.Filled = false
    border.Visible = true
    table.insert(State.radarDots, border)
    local myHRP = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myHRP then return end
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character and Utils.isEnemy(player) then
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local delta = hrp.Position - myHRP.Position
                if delta.Magnitude <= radarRange then
                    local angle = math.atan2(delta.Z, delta.X)
                    local camAngle = math.atan2(Cam.CFrame.LookVector.Z, Cam.CFrame.LookVector.X)
                    local relAngle = angle - camAngle
                    local scale = (delta.Magnitude / radarRange) * (radarSize / 2)
                    local color = ESPModule.getPriorityColor(player)
                    local dot = Drawing.new("Circle")
                    dot.Position = Vector2.new(cx + math.cos(relAngle) * scale, cy + math.sin(relAngle) * scale)
                    dot.Radius = 4
                    dot.Color = color
                    dot.Filled = true
                    dot.Visible = true
                    table.insert(State.radarDots, dot)
                end
            end
        end
    end
end

-- ========================
-- CROSSHAIR
-- ========================
local crosshairEnabled = false
local crosshairColor = Color3.fromRGB(255,255,255)
local crosshairSize = 10
local crosshairThickness = 2
local crosshairGap = 5

local function updateCrosshair()
    for _, l in pairs(State.crosshairLines) do l:Remove() end
    State.crosshairLines = {}
    if not crosshairEnabled then return end
    local cx = Cam.ViewportSize.X / 2
    local cy = Cam.ViewportSize.Y / 2
    local lines = {
        {Vector2.new(cx-crosshairSize-crosshairGap,cy), Vector2.new(cx-crosshairGap,cy)},
        {Vector2.new(cx+crosshairGap,cy), Vector2.new(cx+crosshairSize+crosshairGap,cy)},
        {Vector2.new(cx,cy-crosshairSize-crosshairGap), Vector2.new(cx,cy-crosshairGap)},
        {Vector2.new(cx,cy+crosshairGap), Vector2.new(cx,cy+crosshairSize+crosshairGap)},
    }
    for _, l in pairs(lines) do
        local line = Drawing.new("Line")
        line.From = l[1]
        line.To = l[2]
        line.Color = crosshairColor
        line.Thickness = crosshairThickness
        line.Visible = true
        table.insert(State.crosshairLines, line)
    end
end

-- ========================
-- INPUT SYSTEM
-- ========================
local radarEnabled = false
local radarSize = 150
local radarRange = 100

UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end

    -- Target Lock
    if input.KeyCode == Config.Aim.TargetLockKey then
        if not State.lockEnabled then
            local t = AimModule.getBestTarget()
            if t then
                State.lockedTarget = t
                State.lockEnabled = true
            end
        else
            State.lockEnabled = false
            State.lockedTarget = nil
        end
    end

    -- ESP Toggle
    if Config.ESP.KeyToggle and input.KeyCode == Config.ESP.KeyBind then
        Config.ESP.Visible = not Config.ESP.Visible
    end

    -- Dash
    if input.KeyCode == Enum.KeyCode.Q and not State.dashCooldown then
        local char = localPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            State.dashCooldown = true
            hrp.Velocity = hrp.CFrame.LookVector * 100
            task.wait(0.5)
            State.dashCooldown = false
        end
    end
end)

-- ========================
-- RUNEVENTS (EVENT-BASED)
-- ========================
local lastFOVTarget = nil
local lastFPSLimitTime = 0

RunService.RenderStepped:Connect(function()
    -- FPS Limiter
    local now = tick()
    if Config.Misc.FPSLimit > 0 then
        local interval = 1 / Config.Misc.FPSLimit
        if (now - lastFPSLimitTime) < interval then return end
        lastFPSLimitTime = now
    end

    -- AIMBOT
    if Config.Aim.Enabled then
        local isKeybindPressed = false
        if Config.Aim.Keybind == Enum.UserInputType.MouseButton2 then
            isKeybindPressed = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        elseif Config.Aim.Keybind == Enum.UserInputType.MouseButton1 then
            isKeybindPressed = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        else
            isKeybindPressed = UIS:IsKeyDown(Config.Aim.Keybind)
        end

        if isKeybindPressed or State.mobileAimbotEnabled then
            local target = AimModule.getBestTarget()
            if target and target.Character then
                local bonePos = AimModule.getPredicted(target, Config.Aim.Bone)
                if bonePos then
                    local smooth = AimModule.getSmooth(target)
                    Cam.CFrame = Cam.CFrame:Lerp(CFrame.new(Cam.CFrame.Position, bonePos), smooth)
                end
            end
        end
    end

    -- FOV Highlight + Sound
    local t = AimModule.getBestTarget()
    if FOVring.Visible or FOVring2.Visible then
        local hasTarget = t ~= nil
        FOVring.Color = hasTarget and Color3.fromRGB(255,255,0) or Color3.fromRGB(255,0,0)
        FOVring2.Color = hasTarget and Color3.fromRGB(255,255,0) or Color3.fromRGB(0,255,0)
    end

    if t and t ~= lastFOVTarget and Config.Misc.FPSLimit > 0 then
        -- fovSound:Play() -- descomente se quiser som no FOV
    end
    lastFOVTarget = t

    -- Target Lock indicador
    if State.lockEnabled and State.lockedTarget and State.lockedTarget.Character then
        local hrp = State.lockedTarget.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            local pos, vis = Cam:WorldToViewportPoint(hrp.Position)
            if vis then
                -- Desenha indicador de lock
                local dot = Drawing.new("Circle")
                dot.Position = Vector2.new(pos.X, pos.Y)
                dot.Radius = 6
                dot.Color = Color3.fromRGB(255, 200, 0)
                dot.Filled = true
                dot.Visible = true
                task.delay(0.05, function() dot:Remove() end)
            end
        end
    end

    -- ESP Updates
    if Config.ESP.Skeleton then ESPModule.updateSkeleton() end
    if Config.ESP.HealthBar then ESPModule.updateHealthBars() end
    if Config.ESP.Distance then ESPModule.updateDistance() end
    if Config.ESP.Offscreen then ESPModule.updateOffscreen() end
    if Config.ESP.Chams then ESPModule.updateChams() end
    if radarEnabled then updateRadar(radarEnabled, radarSize, radarRange) end
    if crosshairEnabled then updateCrosshair() end
    if Config.Combat.Hitbox then applyHitbox() end

    -- Warning
    WarningSystem.update()

    -- FPS Label
    if fpsLabel.Visible then
        fpsLabel.Text = "FPS: " .. math.floor(1 / math.max(RunService.RenderStepped:Wait(), 0.001))
    end
    if timerLabel.Visible then
        local e = os.time() - sessionStart
        timerLabel.Text = string.format("Sessão: %02d:%02d", math.floor(e/60), e%60)
    end

    -- Debug
    updateDebug()
end)

RunService.Heartbeat:Connect(function()
    local char = localPlayer.Character
    local hum = char and char:FindFirstChild("Humanoid")
    if hum then
        if Config.Player.WSEnabled then hum.WalkSpeed = Config.Player.WalkSpeed end
        if Config.Player.JPEnabled then hum.JumpPower = Config.Player.JumpPower end
    end

    -- Bunny Hop
    if Config.Player.BunnyHop and char then
        local h = char:FindFirstChild("Humanoid")
        if h and h.FloorMaterial ~= Enum.Material.Air then
            if UIS:IsKeyDown(Enum.KeyCode.Space) then
                h:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end
    end

    -- Velocity Control
    if Config.Player.VelocityControl and char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local h = char:FindFirstChild("Humanoid")
        if hrp and h and h.FloorMaterial == Enum.Material.Air then
            local vel = hrp.Velocity
            if vel.Magnitude > 1 then
                local dir = vel.Unit
                hrp.Velocity = Vector3.new(dir.X*(vel.Magnitude*Config.Player.VelocityAmount), vel.Y, dir.Z*(vel.Magnitude*Config.Player.VelocityAmount))
            end
        end
    end

    -- Anti Ragdoll
    if Config.Player.AntiRagdoll and char then
        local h = char:FindFirstChild("Humanoid")
        if h then
            h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        end
    end

    -- Anti Fall
    if Config.Player.AntiFall and char then
        local h = char:FindFirstChild("Humanoid")
        if h then h:SetStateEnabled(Enum.HumanoidStateType.Freefall, false) end
    end

    -- Noclip
    if Config.Player.Noclip and char then
        for _, part in pairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = false end
        end
    end

    -- Spectator detection
    updateSpectatorDetection()
end)

RunService.Stepped:Connect(function()
    -- Strafe Assist
    if Config.Player.Strafe then
        local char = localPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChild("Humanoid")
        if hrp and hum and hum.FloorMaterial == Enum.Material.Air then
            local vel = hrp.Velocity
            if vel.Magnitude > 1 then
                hrp.Velocity = Vector3.new(vel.X * 1.002, vel.Y, vel.Z * 1.002)
            end
        end
    end
end)

localPlayer.CharacterAdded:Connect(function(char)
    local hum = char:WaitForChild("Humanoid")
    task.wait(0.5)
    if Config.Player.WSEnabled then hum.WalkSpeed = Config.Player.WalkSpeed end
    if Config.Player.JPEnabled then hum.JumpPower = Config.Player.JumpPower end
    if State.flyEnabled then task.wait(0.5) PlayerModule.startFly(isMobile) end
end)

-- ========================
-- CARREGAR RAYFIELD
-- ========================
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Arsenal Script By Toddyx",
    LoadingTitle = "Arsenal Script",
    LoadingSubtitle = "By Toddyx | v3.0 ULTRA",
    Theme = "Default",
    DisableRayfieldPrompts = true,
    DisableBuildWarnings = true,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "ArsenalScript",
        FileName = "Config"
    },
    KeySystem = false,
})

-- ========================
-- ABA: Main
-- ========================
local MainTab = Window:CreateTab("Main", "home")
MainTab:CreateSection("Arsenal Script v3.0 ULTRA")
MainTab:CreateLabel("By Toddyx | " .. currentPlatform)

MainTab:CreateButton({
    Name = "Discord",
    Callback = function()
        setclipboard("discord.gg/M2dHpEQy")
        Rayfield:Notify({ Title = "Discord", Content = "Link copiado!", Duration = 3 })
    end,
})

MainTab:CreateSection("Perfis Rápidos")

MainTab:CreateButton({
    Name = "⚡ Modo Legit",
    Callback = function()
        Config.Aim.Smooth = 0.05
        Config.Aim.FOV = 80
        Config.Player.WalkSpeed = 20
        Config.Player.FlySpeed = 30
        Config.Aim.DynamicSmooth = true
        Config.Aim.AntiSwitch = true
        Rayfield:Notify({ Title = "Perfil Legit", Content = "Ativado! Parece natural.", Duration = 3 })
    end,
})

MainTab:CreateButton({
    Name = "😈 Modo Rage",
    Callback = function()
        Config.Aim.Smooth = 0.8
        Config.Aim.FOV = 300
        Config.Player.WalkSpeed = 100
        Config.Player.FlySpeed = 200
        Config.Aim.DynamicSmooth = false
        Config.Aim.AntiSwitch = false
        Rayfield:Notify({ Title = "Perfil Rage", Content = "FULL RAGE ativado!", Duration = 3 })
    end,
})

MainTab:CreateButton({
    Name = "🎯 Legit Assist",
    Callback = function()
        Config.Aim.Enabled = true
        Config.Aim.Smooth = 0.03
        Config.Aim.FOV = 60
        Config.Aim.VisibleCheck = true
        Config.Aim.Prediction = true
        Config.Aim.DynamicSmooth = true
        Config.Aim.AntiSwitch = true
        Config.Aim.Priority = "Closest to Crosshair"
        Config.Player.WalkSpeed = 16
        Rayfield:Notify({ Title = "Legit Assist", Content = "Parece jogador normal!", Duration = 4 })
    end,
})

-- ========================
-- ABA: Aim
-- ========================
local AimTab = Window:CreateTab("🎯 Aim", "crosshair")

AimTab:CreateSection("Aimbot")

AimTab:CreateToggle({
    Name = "Aimbot",
    CurrentValue = false,
    Flag = "AimbotEnabled",
    Callback = function(v) Config.Aim.Enabled = v end,
})

AimTab:CreateSlider({
    Name = "FOV",
    Range = {10, 400},
    Increment = 5,
    Suffix = "px",
    CurrentValue = 100,
    Flag = "AimbotFOV",
    Callback = function(v) Config.Aim.FOV = v FOVring.Radius = v FOVring2.Radius = v end,
})

AimTab:CreateSlider({
    Name = "Smooth",
    Range = {1, 20},
    Increment = 1,
    Suffix = "x",
    CurrentValue = 2,
    Flag = "AimbotSmooth",
    Callback = function(v) Config.Aim.Smooth = v / 20 end,
})

AimTab:CreateDropdown({
    Name = "Aim Bone",
    Options = {"Head", "UpperTorso", "LowerTorso", "Random"},
    CurrentOption = {"Head"},
    Flag = "AimbotBone",
    Callback = function(v) Config.Aim.Bone = v[1] end,
})

AimTab:CreateToggle({
    Name = "Aim Prediction",
    CurrentValue = false,
    Flag = "AimbotPrediction",
    Callback = function(v) Config.Aim.Prediction = v end,
})

AimTab:CreateToggle({
    Name = "Visible Check",
    CurrentValue = false,
    Flag = "VisibleCheck",
    Callback = function(v) Config.Aim.VisibleCheck = v end,
})

AimTab:CreateToggle({
    Name = "Dynamic Smooth",
    CurrentValue = false,
    Flag = "DynamicSmooth",
    Callback = function(v)
        Config.Aim.DynamicSmooth = v
        Rayfield:Notify({ Title = "Dynamic Smooth", Content = v and "Smooth ajusta com distância!" or "Desativado!", Duration = 3 })
    end,
})

AimTab:CreateDropdown({
    Name = "Aim Keybind",
    Options = {"Mouse2", "Mouse1", "LeftAlt", "CapsLock", "V", "F"},
    CurrentOption = {"Mouse2"},
    Flag = "AimbotKeybind",
    Callback = function(v)
        local b = {
            ["Mouse2"] = Enum.UserInputType.MouseButton2,
            ["Mouse1"] = Enum.UserInputType.MouseButton1,
            ["LeftAlt"] = Enum.KeyCode.LeftAlt,
            ["CapsLock"] = Enum.KeyCode.CapsLock,
            ["V"] = Enum.KeyCode.V,
            ["F"] = Enum.KeyCode.F,
        }
        Config.Aim.Keybind = b[v[1]] or Enum.UserInputType.MouseButton2
    end,
})

AimTab:CreateSection("Target System")

AimTab:CreateToggle({
    Name = "Target Lock (Tecla E)",
    CurrentValue = false,
    Flag = "TargetLock",
    Callback = function(v)
        Config.Aim.TargetLock = v
        if not v then State.lockEnabled = false State.lockedTarget = nil end
        Rayfield:Notify({ Title = "Target Lock", Content = v and "Pressione E para travar alvo!" or "Desativado!", Duration = 3 })
    end,
})

AimTab:CreateDropdown({
    Name = "Target Priority",
    Options = {"Closest to Crosshair", "Lowest HP", "Closest"},
    CurrentOption = {"Closest to Crosshair"},
    Flag = "TargetPriority",
    Callback = function(v) Config.Aim.Priority = v[1] end,
})

AimTab:CreateToggle({
    Name = "Anti-Switch",
    CurrentValue = true,
    Flag = "AntiSwitch",
    Callback = function(v) Config.Aim.AntiSwitch = v end,
})

AimTab:CreateSlider({
    Name = "Anti-Switch Delay",
    Range = {5, 30},
    Increment = 1,
    Suffix = "x0.1s",
    CurrentValue = 15,
    Flag = "AntiSwitchDelay",
    Callback = function(v) Config.Aim.AntiSwitchTime = v / 10 end,
})

AimTab:CreateSection("FOV Visual")

AimTab:CreateToggle({
    Name = "FOV V1",
    CurrentValue = false,
    Flag = "FOVV1",
    Callback = function(v) FOVring.Visible = v end,
})

AimTab:CreateToggle({
    Name = "FOV V2",
    CurrentValue = false,
    Flag = "FOVV2",
    Callback = function(v) FOVring2.Visible = v end,
})

AimTab:CreateColorPicker({
    Name = "FOV V1 Color",
    Color = Color3.fromRGB(255, 0, 0),
    Flag = "FOV1Color",
    Callback = function(v) FOVring.Color = v end,
})

AimTab:CreateColorPicker({
    Name = "FOV V2 Color",
    Color = Color3.fromRGB(0, 255, 0),
    Flag = "FOV2Color",
    Callback = function(v) FOVring2.Color = v end,
})

-- ========================
-- ABA: ESP
-- ========================
local ESPTab = Window:CreateTab("👀 ESP", "eye")

local ESPLib = loadstring(game:HttpGet("https://kiriot22.com/releases/ESP.lua"))()
ESPLib:Toggle(true)
ESPLib.Players = false
ESPLib.Tracers = false
ESPLib.Boxes = false
ESPLib.Names = false
ESPLib.TeamColor = false
ESPLib.TeamMates = false

ESPTab:CreateSection("ESP Base")

ESPTab:CreateToggle({
    Name = "Enable ESP",
    CurrentValue = false,
    Flag = "ESPEnabled",
    Callback = function(v)
        Config.ESP.Enabled = v
        ESPLib.Players = v
        ESPLib:Toggle(v)
    end,
})

ESPTab:CreateToggle({
    Name = "Boxes",
    CurrentValue = false,
    Flag = "ESPBoxes",
    Callback = function(v) Config.ESP.Boxes = v ESPLib.Boxes = v end,
})

ESPTab:CreateToggle({
    Name = "Tracers",
    CurrentValue = false,
    Flag = "ESPTracers",
    Callback = function(v) Config.ESP.Tracers = v ESPLib.Tracers = v end,
})

ESPTab:CreateToggle({
    Name = "Names",
    CurrentValue = false,
    Flag = "ESPNames",
    Callback = function(v) Config.ESP.Names = v ESPLib.Names = v end,
})

ESPTab:CreateToggle({
    Name = "Skeleton",
    CurrentValue = false,
    Flag = "ESPSkeleton",
    Callback = function(v) Config.ESP.Skeleton = v end,
})

ESPTab:CreateToggle({
    Name = "Health Bar",
    CurrentValue = false,
    Flag = "ESPHealthBar",
    Callback = function(v) Config.ESP.HealthBar = v end,
})

ESPTab:CreateToggle({
    Name = "Distance",
    CurrentValue = false,
    Flag = "ESPDistance",
    Callback = function(v) Config.ESP.Distance = v end,
})

ESPTab:CreateToggle({
    Name = "Off-Screen Arrows",
    CurrentValue = false,
    Flag = "ESPOffscreen",
    Callback = function(v) Config.ESP.Offscreen = v end,
})

ESPTab:CreateToggle({
    Name = "Chams",
    CurrentValue = false,
    Flag = "ESPChams",
    Callback = function(v) Config.ESP.Chams = v end,
})

ESPTab:CreateSection("ESP Inteligente")

ESPTab:CreateToggle({
    Name = "Visible Only ESP",
    CurrentValue = false,
    Flag = "ESPVisibleOnly",
    Callback = function(v)
        Config.ESP.VisibleOnly = v
        Rayfield:Notify({ Title = "Visible Only", Content = v and "ESP só quando visível!" or "Desativado!", Duration = 3 })
    end,
})

ESPTab:CreateToggle({
    Name = "Fade ESP (Distância)",
    CurrentValue = false,
    Flag = "ESPFade",
    Callback = function(v)
        Config.ESP.FadeDistance = v
        Rayfield:Notify({ Title = "Fade ESP", Content = v and "Longe = transparente!" or "Desativado!", Duration = 3 })
    end,
})

ESPTab:CreateToggle({
    Name = "Priority Highlight",
    CurrentValue = false,
    Flag = "ESPPriority",
    Callback = function(v)
        Config.ESP.PriorityHighlight = v
        Rayfield:Notify({ Title = "Priority", Content = v and "Inimigo perto = cor diferente!" or "Desativado!", Duration = 3 })
    end,
})

ESPTab:CreateSlider({
    Name = "Priority Range",
    Range = {10, 100},
    Increment = 5,
    Suffix = "m",
    CurrentValue = 30,
    Flag = "ESPPriorityRange",
    Callback = function(v) Config.ESP.PriorityRange = v end,
})

ESPTab:CreateToggle({
    Name = "Team Check",
    CurrentValue = true,
    Flag = "ESPTeamCheck",
    Callback = function(v)
        Config.ESP.TeamCheck = v
        ESPLib.TeamMates = not v
        ESPLib.TeamColor = not v
    end,
})

ESPTab:CreateToggle({
    Name = "Toggle ESP por Tecla (Z)",
    CurrentValue = false,
    Flag = "ESPKeyToggle",
    Callback = function(v) Config.ESP.KeyToggle = v end,
})

ESPTab:CreateColorPicker({
    Name = "ESP Color",
    Color = Color3.fromRGB(255, 0, 0),
    Flag = "ESPColor",
    Callback = function(v) Config.ESP.Color = v ESPLib.Color = v end,
})

ESPTab:CreateColorPicker({
    Name = "Skeleton Color",
    Color = Color3.fromRGB(255, 255, 255),
    Flag = "SkeletonColor",
    Callback = function(v) Config.ESP.SkeletonColor = v end,
})

ESPTab:CreateSection("Radar")

local radarToggle = false
ESPTab:CreateToggle({
    Name = "Radar",
    CurrentValue = false,
    Flag = "RadarEnabled",
    Callback = function(v)
        radarEnabled = v
        if not v then
            for _, d in pairs(State.radarDots) do d:Remove() end
            State.radarDots = {}
        end
    end,
})

ESPTab:CreateSlider({
    Name = "Radar Range",
    Range = {50, 500},
    Increment = 10,
    Suffix = "studs",
    CurrentValue = 100,
    Flag = "RadarRange",
    Callback = function(v) radarRange = v end,
})

-- ========================
-- ABA: Player
-- ========================
local PlayerTab = Window:CreateTab("🚶 Player", "user")
PlayerTab:CreateSection("Movement")

PlayerTab:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "FlyEnabled",
    Callback = function(v)
        if v then PlayerModule.startFly(false) else PlayerModule.stopFly() end
        Rayfield:Notify({ Title = "Fly", Content = v and "WASD + Space/Shift" or "Desativado!", Duration = 3 })
    end,
})

PlayerTab:CreateSlider({
    Name = "Fly Speed",
    Range = {10, 400},
    Increment = 5,
    Suffix = "Speed",
    CurrentValue = 50,
    Flag = "FlySpeed",
    Callback = function(v) Config.Player.FlySpeed = v end,
})

PlayerTab:CreateToggle({
    Name = "Walk Speed",
    CurrentValue = false,
    Flag = "WSEnabled",
    Callback = function(v)
        Config.Player.WSEnabled = v
        if not v then
            local char = localPlayer.Character
            if char and char:FindFirstChild("Humanoid") then char.Humanoid.WalkSpeed = 16 end
        end
    end,
})

PlayerTab:CreateSlider({
    Name = "Walk Speed Value",
    Range = {16, 500},
    Increment = 1,
    Suffix = "Speed",
    CurrentValue = 16,
    Flag = "WalkSpeed",
    Callback = function(v) Config.Player.WalkSpeed = v end,
})

PlayerTab:CreateToggle({
    Name = "Jump Power",
    CurrentValue = false,
    Flag = "JPEnabled",
    Callback = function(v)
        Config.Player.JPEnabled = v
        if not v then
            local char = localPlayer.Character
            if char and char:FindFirstChild("Humanoid") then char.Humanoid.JumpPower = 50 end
        end
    end,
})

PlayerTab:CreateSlider({
    Name = "Jump Power Value",
    Range = {50, 500},
    Increment = 1,
    Suffix = "Power",
    CurrentValue = 50,
    Flag = "JumpPower",
    Callback = function(v) Config.Player.JumpPower = v end,
})

PlayerTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "Noclip",
    Callback = function(v) Config.Player.Noclip = v end,
})

PlayerTab:CreateToggle({
    Name = "Anti-Ragdoll",
    CurrentValue = false,
    Flag = "AntiRagdoll",
    Callback = function(v) Config.Player.AntiRagdoll = v end,
})

PlayerTab:CreateToggle({
    Name = "Anti-Fall Damage",
    CurrentValue = false,
    Flag = "AntiFall",
    Callback = function(v) Config.Player.AntiFall = v end,
})

PlayerTab:CreateToggle({
    Name = "Bunny Hop",
    CurrentValue = false,
    Flag = "BunnyHop",
    Callback = function(v)
        Config.Player.BunnyHop = v
        Rayfield:Notify({ Title = "Bunny Hop", Content = v and "Segure Space!" or "Desativado!", Duration = 3 })
    end,
})

PlayerTab:CreateToggle({
    Name = "Strafe Assist",
    CurrentValue = false,
    Flag = "StrafeAssist",
    Callback = function(v) Config.Player.Strafe = v end,
})

PlayerTab:CreateToggle({
    Name = "Velocity Control",
    CurrentValue = false,
    Flag = "VelocityControl",
    Callback = function(v)
        Config.Player.VelocityControl = v
        Rayfield:Notify({ Title = "Velocity Control", Content = v and "Controle de velocidade no ar!" or "Desativado!", Duration = 3 })
    end,
})

PlayerTab:CreateSlider({
    Name = "Velocity Amount",
    Range = {10, 20},
    Increment = 1,
    Suffix = "x0.1",
    CurrentValue = 10,
    Flag = "VelocityAmount",
    Callback = function(v) Config.Player.VelocityAmount = v / 10 end,
})

PlayerTab:CreateLabel("Dash: Pressione Q")

PlayerTab:CreateSection("Teleport")

local teleportEnabled = false

PlayerTab:CreateToggle({
    Name = "Click TP",
    CurrentValue = false,
    Flag = "ClickTP",
    Callback = function(v)
        teleportEnabled = v
        if v then
            State.teleportConnection = UIS.InputBegan:Connect(function(input, gpe)
                if gpe then return end
                if input.UserInputType == Enum.UserInputType.MouseButton1 and teleportEnabled then
                    local unitRay = Cam:ScreenPointToRay(input.Position.X, input.Position.Y)
                    local ray = Ray.new(unitRay.Origin, unitRay.Direction * 500)
                    local hit, pos = game.Workspace:FindPartOnRay(ray, localPlayer.Character)
                    if hit then
                        local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
                        if hrp then hrp.CFrame = CFrame.new(pos + Vector3.new(0,3,0)) end
                    end
                end
            end)
        else
            if State.teleportConnection then State.teleportConnection:Disconnect() end
        end
        Rayfield:Notify({ Title = "Click TP", Content = v and "Clique no chão!" or "Desativado!", Duration = 3 })
    end,
})

PlayerTab:CreateDropdown({
    Name = "TP para Player",
    Options = (function()
        local names = {}
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= localPlayer then table.insert(names, p.Name) end
        end
        if #names == 0 then names = {"Nenhum"} end
        return names
    end)(),
    CurrentOption = {},
    Flag = "TPPlayer",
    Callback = function(v)
        local t = Players:FindFirstChild(v[1])
        if t and t.Character then
            local hrp = t.Character:FindFirstChild("HumanoidRootPart")
            local myHRP = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hrp and myHRP then
                myHRP.CFrame = hrp.CFrame + Vector3.new(0,3,0)
                Rayfield:Notify({ Title = "TP", Content = "Teleportado para " .. v[1], Duration = 3 })
            end
        end
    end,
})

-- ========================
-- ABA: Combat
-- ========================
local CombatTab = Window:CreateTab("🔫 Combat", "sword")

CombatTab:CreateSection("Hitbox")

CombatTab:CreateToggle({
    Name = "Hitbox",
    CurrentValue = false,
    Flag = "Hitbox",
    Callback = function(v)
        Config.Combat.Hitbox = v
        if not v then removeHitbox() end
    end,
})

CombatTab:CreateToggle({
    Name = "Team Check Hitbox",
    CurrentValue = true,
    Flag = "HitboxTeamCheck",
    Callback = function(v) Config.Combat.HitboxTeamCheck = v end,
})

CombatTab:CreateSection("Gun Mods")

CombatTab:CreateButton({
    Name = "Inf Ammo",
    Callback = function()
        task.spawn(function()
            while task.wait() do
                local gui = localPlayer.PlayerGui
                local guiMain = gui:FindFirstChild("GUI")
                if guiMain then
                    local client = guiMain:FindFirstChild("Client")
                    local vars = client and client:FindFirstChild("Variables")
                    if vars then
                        if vars:FindFirstChild("ammocount") then vars.ammocount.Value = 999 end
                        if vars:FindFirstChild("ammocount2") then vars.ammocount2.Value = 999 end
                    end
                end
            end
        end)
        Rayfield:Notify({ Title = "Inf Ammo", Content = "Ativado!", Duration = 3 })
    end,
})

CombatTab:CreateButton({
    Name = "Rapid Fire",
    Callback = function()
        local rs = game.ReplicatedStorage
        if rs:FindFirstChild("Weapons") then
            for _, v in pairs(rs.Weapons:GetDescendants()) do
                if v.Name == "FireRate" then v.Value = 0.01 end
            end
        end
        Rayfield:Notify({ Title = "Rapid Fire", Content = "Ativado!", Duration = 3 })
    end,
})

CombatTab:CreateToggle({
    Name = "No Recoil",
    CurrentValue = false,
    Flag = "NoRecoil",
    Callback = function(v)
        Config.Combat.NoRecoil = v
        if v then
            local rs = game.ReplicatedStorage
            if rs:FindFirstChild("Weapons") then
                for _, obj in pairs(rs.Weapons:GetDescendants()) do
                    if obj.Name == "Recoil" or obj.Name == "VerticalRecoil" or obj.Name == "HorizontalRecoil" then
                        obj.Value = 0
                    end
                end
            end
        end
    end,
})

CombatTab:CreateToggle({
    Name = "No Spread",
    CurrentValue = false,
    Flag = "NoSpread",
    Callback = function(v)
        Config.Combat.NoSpread = v
        if v then
            local rs = game.ReplicatedStorage
            if rs:FindFirstChild("Weapons") then
                for _, obj in pairs(rs.Weapons:GetDescendants()) do
                    if obj.Name == "Spread" or obj.Name == "SpreadAngle" then
                        obj.Value = 0
                    end
                end
            end
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Hit Sound",
    CurrentValue = false,
    Flag = "HitSound",
    Callback = function(v)
        Config.Combat.HitSound = v
        if v then
            -- Detecta hit via dano em inimigos
            for _, player in pairs(Players:GetPlayers()) do
                if player ~= localPlayer and player.Character then
                    local hum = player.Character:FindFirstChild("Humanoid")
                    if hum then
                        hum.HealthChanged:Connect(function(health)
                            if health < hum.MaxHealth and Config.Combat.HitSound then
                                hitSound:Play()
                            end
                        end)
                    end
                end
            end
        end
    end,
})

CombatTab:CreateSection("Weapon Config")

CombatTab:CreateButton({
    Name = "Salvar Config Arma Atual",
    Callback = function()
        local weapon = getCurrentWeapon()
        if weapon then
            weaponConfigs[weapon] = {
                FOV = Config.Aim.FOV,
                Smooth = Config.Aim.Smooth,
            }
            Rayfield:Notify({ Title = "Weapon Config", Content = "Config salva para: " .. weapon, Duration = 3 })
        else
            Rayfield:Notify({ Title = "Weapon Config", Content = "Nenhuma arma equipada!", Duration = 3 })
        end
    end,
})

CombatTab:CreateButton({
    Name = "Ver Arma Atual",
    Callback = function()
        local w = getCurrentWeapon() or "Nenhuma"
        Rayfield:Notify({ Title = "Arma Atual", Content = w, Duration = 3 })
    end,
})

-- ========================
-- ABA: Mobile
-- ========================
local MobileTab = Window:CreateTab("📱 Mobile", "smartphone")
MobileTab:CreateSection("Mobile Config")
MobileTab:CreateLabel("Detectado: " .. (isMobile and "✅ Mobile" or "❌ PC"))

local function createMobileButtons()
    if State.mobileGui then State.mobileGui:Destroy() end
    local gui = Instance.new("ScreenGui")
    gui.Name = "ArsenalMobileGui"
    gui.ResetOnSpawn = false
    gui.Parent = localPlayer.PlayerGui
    State.mobileGui = gui

    local function makeBtn(text, pos, size, color, cb)
        local btn = Instance.new("TextButton")
        btn.Size = size or UDim2.new(0, 80, 0, 50)
        btn.Position = pos
        btn.BackgroundColor3 = color or Color3.fromRGB(30, 30, 30)
        btn.BackgroundTransparency = 0.3
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Text = text
        btn.TextSize = 13
        btn.Font = Enum.Font.GothamBold
        btn.BorderSizePixel = 0
        btn.Parent = gui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = btn
        btn.MouseButton1Click:Connect(cb)
        return btn
    end

    makeBtn("▲ UP", UDim2.new(1,-95,0.65,0), nil, Color3.fromRGB(0,120,255), function()
        State.mobileFlyUp = true task.wait(0.1) State.mobileFlyUp = false
    end)
    makeBtn("▼ DOWN", UDim2.new(1,-95,0.75,0), nil, Color3.fromRGB(0,80,200), function()
        State.mobileFlyDown = true task.wait(0.1) State.mobileFlyDown = false
    end)

    local flyBtn = makeBtn("FLY: OFF", UDim2.new(1,-95,0.55,0), nil, Color3.fromRGB(50,50,50), function() end)
    flyBtn.MouseButton1Click:Connect(function()
        State.flyEnabled = not State.flyEnabled
        if State.flyEnabled then
            PlayerModule.startFly(true)
            flyBtn.Text = "FLY: ON"
            flyBtn.BackgroundColor3 = Color3.fromRGB(0,180,80)
        else
            PlayerModule.stopFly()
            flyBtn.Text = "FLY: OFF"
            flyBtn.BackgroundColor3 = Color3.fromRGB(50,50,50)
        end
    end)

    local aimBtn = makeBtn("AIM: OFF", UDim2.new(1,-95,0.45,0), nil, Color3.fromRGB(50,50,50), function() end)
    aimBtn.MouseButton1Click:Connect(function()
        State.mobileAimbotEnabled = not State.mobileAimbotEnabled
        aimBtn.Text = State.mobileAimbotEnabled and "AIM: ON" or "AIM: OFF"
        aimBtn.BackgroundColor3 = State.mobileAimbotEnabled and Color3.fromRGB(200,50,50) or Color3.fromRGB(50,50,50)
    end)

    local espBtn = makeBtn("ESP: OFF", UDim2.new(1,-95,0.35,0), nil, Color3.fromRGB(50,50,50), function() end)
    espBtn.MouseButton1Click:Connect(function()
        Config.ESP.Visible = not Config.ESP.Visible
        espBtn.Text = Config.ESP.Visible and "ESP: ON" or "ESP: OFF"
        espBtn.BackgroundColor3 = Config.ESP.Visible and Color3.fromRGB(180,120,0) or Color3.fromRGB(50,50,50)
    end)

    local spdBtn = makeBtn("SPD: OFF", UDim2.new(1,-95,0.25,0), nil, Color3.fromRGB(50,50,50), function() end)
    spdBtn.MouseButton1Click:Connect(function()
        Config.Player.WSEnabled = not Config.Player.WSEnabled
        spdBtn.Text = Config.Player.WSEnabled and "SPD: ON" or "SPD: OFF"
        spdBtn.BackgroundColor3 = Config.Player.WSEnabled and Color3.fromRGB(0,160,160) or Color3.fromRGB(50,50,50)
        if not Config.Player.WSEnabled then
            local char = localPlayer.Character
            if char and char:FindFirstChild("Humanoid") then char.Humanoid.WalkSpeed = 16 end
        end
    end)

    local hitBtn = makeBtn("HIT: OFF", UDim2.new(1,-95,0.15,0), nil, Color3.fromRGB(50,50,50), function() end)
    hitBtn.MouseButton1Click:Connect(function()
        Config.Combat.Hitbox = not Config.Combat.Hitbox
        hitBtn.Text = Config.Combat.Hitbox and "HIT: ON" or "HIT: OFF"
        hitBtn.BackgroundColor3 = Config.Combat.Hitbox and Color3.fromRGB(180,0,180) or Color3.fromRGB(50,50,50)
        if not Config.Combat.Hitbox then removeHitbox() end
    end)
end

MobileTab:CreateToggle({
    Name = "Ativar Botões Mobile",
    CurrentValue = isMobile,
    Flag = "MobileButtons",
    Callback = function(v)
        if v then
            createMobileButtons()
            Rayfield:Notify({ Title = "Mobile", Content = "Botões ativados!", Duration = 3 })
        else
            if State.mobileGui then State.mobileGui:Destroy() State.mobileGui = nil end
        end
    end,
})

MobileTab:CreateToggle({
    Name = "Auto Aim Mobile",
    CurrentValue = false,
    Flag = "MobileAutoAim",
    Callback = function(v)
        State.mobileAimbotEnabled = v
        Config.Aim.Enabled = v
    end,
})

MobileTab:CreateSlider({
    Name = "FOV Mobile",
    Range = {10, 400},
    Increment = 5,
    Suffix = "px",
    CurrentValue = 150,
    Flag = "MobileFOV",
    Callback = function(v) Config.Aim.FOV = v end,
})

MobileTab:CreateToggle({
    Name = "FPS Boost Mobile",
    CurrentValue = false,
    Flag = "MobileFPSBoost",
    Callback = function(v)
        if v then PlayerModule.enableFPSBoost() else PlayerModule.disableFPSBoost() end
    end,
})

-- ========================
-- ABA: PC
-- ========================
local PCTab = Window:CreateTab("💻 PC", "monitor")
PCTab:CreateSection("PC Config")
PCTab:CreateLabel("Detectado: " .. (not isMobile and "✅ PC" or "❌ Mobile"))

PCTab:CreateToggle({
    Name = "Keybind Overlay",
    CurrentValue = false,
    Flag = "KeybindOverlay",
    Callback = function(v)
        Config.Misc.KeybindOverlay = v
        if v then
            createKeybindOverlay()
        else
            if State.keybindOverlayGui then State.keybindOverlayGui:Destroy() end
        end
    end,
})

PCTab:CreateToggle({
    Name = "FPS Counter",
    CurrentValue = false,
    Flag = "FPSCounter",
    Callback = function(v) fpsLabel.Visible = v end,
})

PCTab:CreateToggle({
    Name = "Session Timer",
    CurrentValue = false,
    Flag = "SessionTimer",
    Callback = function(v) timerLabel.Visible = v end,
})

PCTab:CreateToggle({
    Name = "Full Bright",
    CurrentValue = false,
    Flag = "FullBright",
    Callback = function(v)
        if v then PlayerModule.enableFullbright() else PlayerModule.disableFullbright() end
    end,
})

PCTab:CreateToggle({
    Name = "FPS Boost PC",
    CurrentValue = false,
    Flag = "FPSBoost",
    Callback = function(v)
        if v then PlayerModule.enableFPSBoost() else PlayerModule.disableFPSBoost() end
    end,
})

PCTab:CreateSlider({
    Name = "FPS Limiter",
    Range = {10, 144},
    Increment = 5,
    Suffix = "FPS",
    CurrentValue = 60,
    Flag = "FPSLimit",
    Callback = function(v) Config.Misc.FPSLimit = v end,
})

PCTab:CreateToggle({
    Name = "Crosshair",
    CurrentValue = false,
    Flag = "Crosshair",
    Callback = function(v)
        crosshairEnabled = v
        if not v then
            for _, l in pairs(State.crosshairLines) do l:Remove() end
            State.crosshairLines = {}
        end
    end,
})

-- ========================
-- ABA: Misc
-- ========================
local MiscTab = Window:CreateTab("🧠 Misc", "star")

MiscTab:CreateSection("Sistema")

MiscTab:CreateToggle({
    Name = "Debug Mode",
    CurrentValue = false,
    Flag = "DebugMode",
    Callback = function(v)
        Config.Misc.DebugMode = v
        State.debugLabel.Visible = v
        Rayfield:Notify({ Title = "Debug", Content = v and "Mostra target/dist/hp/fps!" or "Desativado!", Duration = 3 })
    end,
})

MiscTab:CreateToggle({
    Name = "Spectator Detection",
    CurrentValue = false,
    Flag = "SpectatorDetection",
    Callback = function(v)
        Config.Misc.SpectatorDetection = v
        Rayfield:Notify({ Title = "Spectator", Content = v and "Detectando espectadores!" or "Desativado!", Duration = 3 })
    end,
})

MiscTab:CreateToggle({
    Name = "Anti-Lock",
    CurrentValue = false,
    Flag = "AntiLock",
    Callback = function(v)
        Config.Misc.AntiLock = v
        if v then startAntiLock() end
        Rayfield:Notify({ Title = "Anti-Lock", Content = v and "Movimento imprevisível!" or "Desativado!", Duration = 3 })
    end,
})

MiscTab:CreateToggle({
    Name = "Enemy Warning",
    CurrentValue = false,
    Flag = "EnemyWarning",
    Callback = function(v)
        Config.Misc.EnemyWarning = v
        Rayfield:Notify({ Title = "Enemy Warning", Content = v and "Alerta quando inimigo perto!" or "Desativado!", Duration = 3 })
    end,
})

MiscTab:CreateSlider({
    Name = "Warning Range",
    Range = {10, 200},
    Increment = 5,
    Suffix = "m",
    CurrentValue = 50,
    Flag = "WarningRange",
    Callback = function(v) Config.Misc.EnemyWarningRange = v end,
})

MiscTab:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = false,
    Flag = "AntiAFK",
    Callback = function(v)
        Config.Misc.AntiAFK = v
        if v then
            task.spawn(function()
                while Config.Misc.AntiAFK do
                    task.wait(60)
                    local VU = game:GetService("VirtualUser")
                    VU:CaptureController()
                    VU:ClickButton2(Vector2.new())
                end
            end)
        end
    end,
})

MiscTab:CreateSection("Tema")

local themes = {"Default", "Ocean", "Amethyst", "Green", "Light", "Dark"}
for _, theme in pairs(themes) do
    MiscTab:CreateButton({
        Name = "Tema: " .. theme,
        Callback = function()
            Rayfield:SetTheme(theme)
            Rayfield:Notify({ Title = "Tema", Content = theme .. " aplicado!", Duration = 3 })
        end,
    })
end

-- ========================
-- ABA: Config
-- ========================
local ConfigTab = Window:CreateTab("⚙ Config", "settings")
ConfigTab:CreateLabel("Arsenal Script By Toddyx v3.0 ULTRA")
ConfigTab:CreateLabel("E = Lock | Q = Dash | Z = ESP")

ConfigTab:CreateButton({
    Name = "Hot Reload Config",
    Callback = function()
        Rayfield:LoadConfiguration()
        Rayfield:Notify({ Title = "Config", Content = "Config recarregada!", Duration = 3 })
    end,
})

ConfigTab:CreateButton({
    Name = "Destroy UI",
    Callback = function()
        PlayerModule.stopFly()
        PlayerModule.disableFullbright()
        PlayerModule.disableFPSBoost()
        removeHitbox()
        ESPModule.clearAll()
        for _, d in pairs(State.radarDots) do d:Remove() end
        for _, l in pairs(State.crosshairLines) do l:Remove() end
        if State.mobileGui then State.mobileGui:Destroy() end
        if State.keybindOverlayGui then State.keybindOverlayGui:Destroy() end
        State.warningLabel:Remove()
        State.debugLabel:Remove()
        fpsLabel:Remove()
        timerLabel:Remove()
        FOVring:Remove()
        FOVring2:Remove()
        RunService:UnbindFromRenderStep("FOVUpdate")
        if State.teleportConnection then State.teleportConnection:Disconnect() end
        if antiLockConn then antiLockConn:Disconnect() end
        Rayfield:Destroy()
    end,
})

Rayfield:LoadConfiguration()

-- Auto mobile
if isMobile then
    task.wait(2)
    createMobileButtons()
    Rayfield:Notify({
        Title = "📱 Mobile Detectado!",
        Content = "Botões e auto-aim configurados!",
        Duration = 5,
    })
end
