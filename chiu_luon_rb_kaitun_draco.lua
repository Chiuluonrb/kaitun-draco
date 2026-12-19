-- ============================================================================
-- HRB | CHỊU LUÔN RB - KAITUN DRACO
-- File code Lua tổng hợp luồng Gateway -> Menu Chính -> Thực thi nhiệm vụ
-- Sẵn sàng upload lên GitHub và chạy qua loadstring(game:HttpGet(...))()
-- ============================================================================

-- Đợi game tải xong hoàn toàn trước khi khởi động (khởi động chậm, tránh đơ)
if not game:IsLoaded() then
    game.Loaded:Wait()
end
task.wait(1.2)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()

local function resolveGuiParent()
    local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 15)
    if pgui then
        return pgui
    end
    local huiFn = (getgenv and getgenv().gethui) or gethui or get_hidden_gui
    if type(huiFn) == "function" then
        local ok, hiddenGui = pcall(huiFn)
        if ok and hiddenGui then
            return hiddenGui
        end
    end
    return nil
end

local PlayerGui = resolveGuiParent()

-- ----------------------------------------------------------------------------
-- CẤU HÌNH HỆ THỐNG & LINK GET KEY
-- ----------------------------------------------------------------------------
local Config = {
    Title = "Chịu Luôn RB - KAITUN DRACO",
    MainHeader = "HRB | Chịu Luôn RB - KAITUN DRACO",
    GetKeyLink = "https://link-get-key-cua-ban.example/kaitun-draco",
    ValidKeys = {
        ["DRACO-VIP-2026"] = true,
        ["KAITUN-HRB-FREE"] = true,
        ["CHIU-LUON-RB"] = true,
    },
    -- Đặt true nếu muốn cho phép nhập bất kỳ key nào không rỗng khi test
    AllowAnyNonEmptyKey = true,

    -- Hình nền cảnh chiều + cây hoa đào (thay Asset ID nếu bạn upload Decal lên Roblox)
    CherryBlossomBgAssetId = "rbxassetid://0",

    -- Cấu hình thông số Gear cho 2 lựa chọn
    Presets = {
        Option1 = {
            Name = "1v 2d 1x",
            Subtitle = "(1 Gear Vàng - 2 Gear Đỏ - 1 Gear Xanh)",
            Yellow = 1,
            Red = 2,
            Blue = 1,
        },
        Option2 = {
            Name = "1v 2x 1d",
            Subtitle = "(1 Gear Vàng - 2 Gear Xanh - 1 Gear Đỏ)",
            Yellow = 1,
            Blue = 2,
            Red = 1,
        },
    },
}

local RuntimeState = {
    IsUnlocked = false,
    KaitunEnabled = true,
    SelectedOption = 1, -- 1 = 1v 2d 1x | 2 = 1v 2x 1d
    CurrentTask = "Đang chờ kích hoạt Kaitun...",
    CycleCount = 0,
    CollectedGears = {
        Yellow = 0,
        Red = 0,
        Blue = 0,
    },
    -- Điều tiết nhịp chạy: khởi động chậm -> tăng dần khi tải menu -> hạ về ổn định
    LoopDelay = 1.8,
}

-- Dọn dẹp GUI cũ nếu chạy lại script
for _, name in ipairs({ "HRB_Gateway_UI", "HRB_KaitunDraco_MainUI" }) do
    local oldGui = PlayerGui and PlayerGui:FindFirstChild(name)
    if oldGui then
        oldGui:Destroy()
    end
end

-- ----------------------------------------------------------------------------
-- TIỆN ÍCH GIAO DIỆN & KÉO THẢ
-- ----------------------------------------------------------------------------
local function addCorner(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = instance
    return corner
end

local function addStroke(instance, color, thickness, transparency)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Thickness = thickness or 1.5
    stroke.Transparency = transparency or 0
    stroke.Parent = instance
    return stroke
end

local function makeDraggable(frame, dragHandle)
    local handle = dragHandle or frame
    local dragging = false
    local dragInput, dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

local function copyToClipboard(text)
    local clipFn = setclipboard or toclipboard or set_clipboard or (Clipboard and Clipboard.set)
    if type(clipFn) == "function" then
        pcall(clipFn, text)
        return true
    end
    return false
end

local function verifyKey(inputText)
    local cleaned = string.match(tostring(inputText or ""), "^%s*(.-)%s*$")
    if cleaned == "" then
        return false
    end
    if Config.ValidKeys[cleaned] then
        return true
    end
    if Config.AllowAnyNonEmptyKey and #cleaned >= 3 then
        return true
    end
    return false
end

-- ----------------------------------------------------------------------------
-- MODULE THỰC THI NHIỆM VỤ KAITUN DRACO (CHẠY LIÊN TỤC THEO LỰA CHỌN)
-- ----------------------------------------------------------------------------
local KaitunEngine = {}

function KaitunEngine.getActivePreset()
    if RuntimeState.SelectedOption == 2 then
        return Config.Presets.Option2
    end
    return Config.Presets.Option1
end

function KaitunEngine.getCharacterRoot()
    local char = LocalPlayer.Character
    if not char then
        return nil
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then
        return nil
    end
    return char, hrp, hum
end

function KaitunEngine.safeMoveTo(targetCFrame)
    local _, hrp = KaitunEngine.getCharacterRoot()
    if not hrp or not targetCFrame then
        return
    end
    pcall(function()
        hrp.CFrame = targetCFrame
    end)
end

function KaitunEngine.getWorkspaceEnemies()
    local enemies = {}
    local enemiesFolder = workspace:FindFirstChild("Enemies")
    if enemiesFolder then
        for _, obj in ipairs(enemiesFolder:GetChildren()) do
            local hum = obj:FindFirstChildOfClass("Humanoid")
            local root = obj:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then
                table.insert(enemies, { model = obj, humanoid = hum, root = root })
            end
        end
    end
    return enemies
end

function KaitunEngine.attackNearestTarget()
    local _, hrp = KaitunEngine.getCharacterRoot()
    if not hrp then
        return false
    end

    local enemies = KaitunEngine.getWorkspaceEnemies()
    local closest, bestDist = nil, math.huge

    for _, enemy in ipairs(enemies) do
        local dist = (enemy.root.Position - hrp.Position).Magnitude
        if dist < bestDist then
            bestDist = dist
            closest = enemy
        end
    end

    if closest then
        RuntimeState.CurrentTask = "Tiêu diệt mục tiêu: " .. closest.model.Name
        KaitunEngine.safeMoveTo(closest.root.CFrame * CFrame.new(0, 8, 0))
        pcall(function()
            local virtualUser = game:GetService("VirtualUser")
            virtualUser:CaptureController()
            virtualUser:ClickButton1(Vector2.new(500, 500))
        end)
        return true
    end

    return false
end

function KaitunEngine.farmGearPhase(gearLabel, currentCount, targetCount)
    if currentCount >= targetCount then
        return
    end

    RuntimeState.CurrentTask = string.format(
        "Thu thập %s (%d/%d) - Chế độ %s",
        gearLabel,
        currentCount,
        targetCount,
        KaitunEngine.getActivePreset().Name
    )

    local hasTarget = KaitunEngine.attackNearestTarget()
    if not hasTarget then
        -- Tránh quét toàn bộ workspace:GetDescendants() gây đơ trên map lớn
        pcall(function()
            local dropFolder = workspace:FindFirstChild("_WorldOrigin") or workspace:FindFirstChild("Drops")
            if dropFolder then
                for _, child in ipairs(dropFolder:GetChildren()) do
                    if child:IsA("BasePart") then
                        local lowerName = string.lower(child.Name)
                        if string.find(lowerName, "gear") or string.find(lowerName, "draco") or string.find(lowerName, "ember") or string.find(lowerName, "dragon") then
                            KaitunEngine.safeMoveTo(child.CFrame * CFrame.new(0, 4, 0))
                            break
                        end
                    end
                end
            end
        end)
    end

    task.wait(RuntimeState.LoopDelay)
end

function KaitunEngine.stepMissionCycle()
    if not RuntimeState.IsUnlocked then
        task.wait(1.0)
        return
    end

    if not RuntimeState.KaitunEnabled then
        RuntimeState.CurrentTask = "Đang tạm dừng (Bật 'Bật Kích hoạt tool Kaitun' để chạy)"
        task.wait(0.8)
        return
    end

    local _, _, hum = KaitunEngine.getCharacterRoot()
    if not hum then
        RuntimeState.CurrentTask = "Đang chờ nhân vật hồi sinh..."
        task.wait(1.2)
        return
    end

    local preset = KaitunEngine.getActivePreset()

    -- Chạy theo thứ tự cấu hình của lựa chọn đang bật
    if RuntimeState.SelectedOption == 1 then
        if RuntimeState.CollectedGears.Yellow < preset.Yellow then
            KaitunEngine.farmGearPhase("Gear Vàng", RuntimeState.CollectedGears.Yellow, preset.Yellow)
            return
        end
        if RuntimeState.CollectedGears.Red < preset.Red then
            KaitunEngine.farmGearPhase("Gear Đỏ", RuntimeState.CollectedGears.Red, preset.Red)
            return
        end
        if RuntimeState.CollectedGears.Blue < preset.Blue then
            KaitunEngine.farmGearPhase("Gear Xanh", RuntimeState.CollectedGears.Blue, preset.Blue)
            return
        end
    else
        if RuntimeState.CollectedGears.Yellow < preset.Yellow then
            KaitunEngine.farmGearPhase("Gear Vàng", RuntimeState.CollectedGears.Yellow, preset.Yellow)
            return
        end
        if RuntimeState.CollectedGears.Blue < preset.Blue then
            KaitunEngine.farmGearPhase("Gear Xanh", RuntimeState.CollectedGears.Blue, preset.Blue)
            return
        end
        if RuntimeState.CollectedGears.Red < preset.Red then
            KaitunEngine.farmGearPhase("Gear Đỏ", RuntimeState.CollectedGears.Red, preset.Red)
            return
        end
    end

    RuntimeState.CycleCount += 1
    RuntimeState.CurrentTask = string.format(
        "Hoàn tất bộ %s - Đang xử lý nhiệm vụ Draco (Vòng #%d)",
        preset.Name,
        RuntimeState.CycleCount
    )
    KaitunEngine.attackNearestTarget()
    task.wait(RuntimeState.LoopDelay)
end

-- Khởi chạy luồng nền theo cơ chế tăng tốc dần khi mở menu rồi hạ về ổn định
local function startKaitunLoop()
    task.spawn(function()
        -- Giai đoạn 1: Khởi động từ mức thấp -> tăng dần lên cao
        local rampUpDelays = { 1.5, 1.0, 0.65, 0.45 }
        for _, d in ipairs(rampUpDelays) do
            RuntimeState.LoopDelay = d
            task.wait(0.35)
        end

        -- Giai đoạn 2: Từ mức cao hạ xuống mức ổn định để chạy bền
        local settleDelays = { 0.55, 0.68, 0.78 }
        for _, d in ipairs(settleDelays) do
            RuntimeState.LoopDelay = d
            task.wait(0.35)
        end

        -- Giai đoạn 3: Duy trì nhịp ổn định xuyên suốt
        RuntimeState.LoopDelay = 0.78
        while true do
            local ok, err = pcall(function()
                KaitunEngine.stepMissionCycle()
            end)
            if not ok then
                warn("[KAITUN DRACO] Lỗi chu trình:", err)
                task.wait(1.2)
            end
        end
    end)
end

-- ----------------------------------------------------------------------------
-- MENU 2: MENU CHÍNH (NỀN CÂY HOA ĐÀO & CẢNH CHIỀU - KHỞI ĐỘNG & LỰA CHỌN)
-- ----------------------------------------------------------------------------
local buildMainMenu

buildMainMenu = function()
    local existing = PlayerGui and PlayerGui:FindFirstChild("HRB_KaitunDraco_MainUI")
    if existing then
        existing.Enabled = true
        return existing
    end

    local mainGui = Instance.new("ScreenGui")
    mainGui.Name = "HRB_KaitunDraco_MainUI"
    mainGui.ResetOnSpawn = false
    mainGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    mainGui.IgnoreGuiInset = true
    mainGui.DisplayOrder = 999
    mainGui.Parent = PlayerGui

    -- Khung chính nền cảnh chiều & cây hoa đào (tải từ từ từng bước)
    local mainWindow = Instance.new("Frame")
    mainWindow.Name = "MainWindow"
    mainWindow.Size = UDim2.new(0.84, 0, 0.84, 0)
    mainWindow.Position = UDim2.new(0.08, 0, 0.08, 0)
    mainWindow.BackgroundColor3 = Color3.fromRGB(48, 20, 56)
    mainWindow.BackgroundTransparency = 1
    mainWindow.BorderSizePixel = 0
    mainWindow.ClipsDescendants = true
    mainWindow.Parent = mainGui
    addCorner(mainWindow, 16)
    addStroke(mainWindow, Color3.fromRGB(244, 114, 182), 2, 0.15)

    -- Hiệu ứng hiện dần mượt mà cho MainWindow (từ thấp lên cao)
    TweenService:Create(
        mainWindow,
        TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { BackgroundTransparency = 0 }
    ):Play()
    task.wait(0.15)

    -- Lớp bầu trời cảnh chiều (hoàng hôn tím hồng -> cam đào -> vàng nắng chiều)
    local skyBg = Instance.new("Frame")
    skyBg.Name = "SunsetSky"
    skyBg.Size = UDim2.new(1, 0, 1, 0)
    skyBg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    skyBg.BorderSizePixel = 0
    skyBg.ZIndex = 1
    skyBg.Parent = mainWindow

    local skyGradient = Instance.new("UIGradient")
    skyGradient.Rotation = 25
    skyGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(92, 34, 118)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(214, 76, 126)),
        ColorSequenceKeypoint.new(0.78, Color3.fromRGB(251, 133, 86)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 204, 112)),
    })
    skyGradient.Parent = skyBg

    -- Mặt trời chiều tà phía chân trời
    local sunGlow = Instance.new("Frame")
    sunGlow.Name = "SunsetSun"
    sunGlow.Size = UDim2.new(0, 130, 0, 130)
    sunGlow.Position = UDim2.new(0.76, -65, 0.56, -65)
    sunGlow.BackgroundColor3 = Color3.fromRGB(255, 232, 163)
    sunGlow.BackgroundTransparency = 0.25
    sunGlow.BorderSizePixel = 0
    sunGlow.ZIndex = 2
    sunGlow.Parent = mainWindow
    addCorner(sunGlow, 999)

    task.wait(0.1)

    -- Đồi cỏ xanh & mặt hồ phản chiếu ánh chiều
    local meadow = Instance.new("Frame")
    meadow.Name = "MeadowAndLake"
    meadow.Size = UDim2.new(1, 0, 0.36, 0)
    meadow.Position = UDim2.new(0, 0, 0.64, 0)
    meadow.BackgroundColor3 = Color3.fromRGB(58, 122, 74)
    meadow.BorderSizePixel = 0
    meadow.ZIndex = 3
    meadow.Parent = mainWindow

    local meadowGrad = Instance.new("UIGradient")
    meadowGrad.Rotation = 90
    meadowGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(236, 134, 108)),
        ColorSequenceKeypoint.new(0.32, Color3.fromRGB(110, 148, 86)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(38, 86, 56)),
    })
    meadowGrad.Parent = meadow

    -- Ảnh nền tùy chỉnh (nếu bạn điền AssetId của ảnh cây hoa đào cảnh chiều)
    local customArt = Instance.new("ImageLabel")
    customArt.Name = "CherryBlossomArt"
    customArt.Size = UDim2.new(1, 0, 1, 0)
    customArt.BackgroundTransparency = 1
    customArt.Image = Config.CherryBlossomBgAssetId
    customArt.ScaleType = Enum.ScaleType.Crop
    customArt.ZIndex = 4
    customArt.Parent = mainWindow

    -- Cây hoa đào nghệ thuật bên trái (thân cây + tán hoa đào hồng)
    local treeArt = Instance.new("Frame")
    treeArt.Name = "CherryBlossomTree"
    treeArt.Size = UDim2.new(0.46, 0, 0.92, 0)
    treeArt.Position = UDim2.new(-0.03, 0, 0.08, 0)
    treeArt.BackgroundTransparency = 1
    treeArt.ZIndex = 5
    treeArt.Parent = mainWindow

    local trunk = Instance.new("Frame")
    trunk.Name = "Trunk"
    trunk.Size = UDim2.new(0, 26, 0, 195)
    trunk.Position = UDim2.new(0.34, 0, 0.36, 0)
    trunk.BackgroundColor3 = Color3.fromRGB(66, 34, 42)
    trunk.BorderSizePixel = 0
    trunk.ZIndex = 5
    trunk.Parent = treeArt
    addCorner(trunk, 8)

    local branch1 = Instance.new("Frame")
    branch1.Size = UDim2.new(0, 95, 0, 14)
    branch1.Position = UDim2.new(0.36, 0, 0.42, 0)
    branch1.Rotation = -24
    branch1.BackgroundColor3 = Color3.fromRGB(66, 34, 42)
    branch1.BorderSizePixel = 0
    branch1.ZIndex = 5
    branch1.Parent = treeArt
    addCorner(branch1, 6)

    local branch2 = Instance.new("Frame")
    branch2.Size = UDim2.new(0, 82, 0, 12)
    branch2.Position = UDim2.new(0.18, 0, 0.36, 0)
    branch2.Rotation = 18
    branch2.BackgroundColor3 = Color3.fromRGB(66, 34, 42)
    branch2.BorderSizePixel = 0
    branch2.ZIndex = 5
    branch2.Parent = treeArt
    addCorner(branch2, 6)

    local blossomClusters = {
        { pos = UDim2.new(0.08, 0, 0.14, 0), size = UDim2.new(0, 115, 0, 72), color = Color3.fromRGB(255, 130, 184) },
        { pos = UDim2.new(0.30, 0, 0.06, 0), size = UDim2.new(0, 135, 0, 82), color = Color3.fromRGB(255, 162, 206) },
        { pos = UDim2.new(0.46, 0, 0.20, 0), size = UDim2.new(0, 108, 0, 68), color = Color3.fromRGB(244, 105, 166) },
        { pos = UDim2.new(0.16, 0, 0.28, 0), size = UDim2.new(0, 100, 0, 62), color = Color3.fromRGB(255, 182, 218) },
    }
    for _, cl in ipairs(blossomClusters) do
        local puff = Instance.new("Frame")
        puff.Size = cl.size
        puff.Position = cl.pos
        puff.BackgroundColor3 = cl.color
        puff.BackgroundTransparency = 0.08
        puff.BorderSizePixel = 0
        puff.ZIndex = 6
        puff.Parent = treeArt
        addCorner(puff, 999)
    end

    task.wait(0.1)

    -- Cánh hoa đào rơi nhẹ trên khung cảnh (giới hạn số lượng để tránh dồn tween)
    task.spawn(function()
        task.wait(0.8) -- đợi menu ổn định trước rồi mới bắt đầu thả cánh hoa
        local activePetals = 0
        while mainGui.Parent do
            if mainGui.Enabled and activePetals < 10 then
                activePetals += 1
                local petal = Instance.new("Frame")
                local startX = math.random(5, 92) / 100
                petal.Size = UDim2.new(0, math.random(7, 11), 0, math.random(5, 8))
                petal.Position = UDim2.new(startX, 0, -0.05, 0)
                petal.Rotation = math.random(-35, 35)
                petal.BackgroundColor3 = Color3.fromRGB(255, 175, 214)
                petal.BorderSizePixel = 0
                petal.ZIndex = 7
                petal.Parent = mainWindow
                addCorner(petal, 4)

                local tween = TweenService:Create(
                    petal,
                    TweenInfo.new(math.random(35, 55) / 10, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
                    {
                        Position = UDim2.new(startX + (math.random(-12, 12) / 100), 0, 1.04, 0),
                        Rotation = petal.Rotation + math.random(90, 220),
                    }
                )
                tween:Play()
                tween.Completed:Connect(function()
                    activePetals = math.max(0, activePetals - 1)
                    petal:Destroy()
                end)
            end
            task.wait(1.1)
        end
    end)

    -- Thanh tiêu đề phía trên: HRB | Chịu Luôn RB - KAITUN DRACO
    local topBar = Instance.new("Frame")
    topBar.Name = "TopHeader"
    topBar.Size = UDim2.new(0, 440, 0, 42)
    topBar.Position = UDim2.new(0.5, -220, 0, 14)
    topBar.BackgroundColor3 = Color3.fromRGB(45, 14, 54)
    topBar.BackgroundTransparency = 0.18
    topBar.BorderSizePixel = 0
    topBar.ZIndex = 10
    topBar.Parent = mainWindow
    addCorner(topBar, 10)
    addStroke(topBar, Color3.fromRGB(244, 114, 182), 1.6, 0.2)
    makeDraggable(mainWindow, topBar)

    local badge = Instance.new("Frame")
    badge.Name = "HRBBadge"
    badge.Size = UDim2.new(0, 56, 0, 28)
    badge.Position = UDim2.new(0, 8, 0.5, -14)
    badge.BackgroundColor3 = Color3.fromRGB(14, 10, 20)
    badge.BorderSizePixel = 0
    badge.ZIndex = 11
    badge.Parent = topBar
    addCorner(badge, 6)

    local badgeText = Instance.new("TextLabel")
    badgeText.Size = UDim2.new(1, 0, 1, 0)
    badgeText.BackgroundTransparency = 1
    badgeText.Font = Enum.Font.GothamBold
    badgeText.TextSize = 13
    badgeText.TextColor3 = Color3.fromRGB(255, 72, 152)
    badgeText.Text = "HRB"
    badgeText.ZIndex = 12
    badgeText.Parent = badge

    local headerLabel = Instance.new("TextLabel")
    headerLabel.Name = "HeaderTitle"
    headerLabel.Size = UDim2.new(1, -76, 1, 0)
    headerLabel.Position = UDim2.new(0, 70, 0, 0)
    headerLabel.BackgroundTransparency = 1
    headerLabel.Font = Enum.Font.GothamBold
    headerLabel.TextSize = 15
    headerLabel.TextXAlignment = Enum.TextXAlignment.Left
    headerLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    headerLabel.Text = "Chịu Luôn RB - KAITUN DRACO"
    headerLabel.ZIndex = 11
    headerLabel.Parent = topBar

    -- Khung chứa các công tắc bật/tắt ở giữa
    local panel = Instance.new("Frame")
    panel.Name = "ControlsPanel"
    panel.Size = UDim2.new(0.76, 0, 0.68, 0)
    panel.Position = UDim2.new(0.12, 0, 0.22, 0)
    panel.BackgroundColor3 = Color3.fromRGB(58, 22, 64)
    panel.BackgroundTransparency = 0.28
    panel.BorderSizePixel = 0
    panel.ZIndex = 10
    panel.Parent = mainWindow
    addCorner(panel, 14)
    addStroke(panel, Color3.fromRGB(248, 165, 214), 1.4, 0.25)

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 10)
    listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Parent = panel

    local panelPadding = Instance.new("UIPadding")
    panelPadding.PaddingTop = UDim.new(0, 12)
    panelPadding.PaddingBottom = UDim.new(0, 12)
    panelPadding.PaddingLeft = UDim.new(0, 12)
    panelPadding.PaddingRight = UDim.new(0, 12)
    panelPadding.Parent = panel

    local function createSwitchRow(order, titleText, subtitleText, activeColor, initialState, onToggle)
        local row = Instance.new("Frame")
        row.Name = "Row_" .. tostring(order)
        row.Size = UDim2.new(1, 0, 0, 68)
        row.LayoutOrder = order
        row.BackgroundColor3 = Color3.fromRGB(72, 30, 78)
        row.BackgroundTransparency = 0.25
        row.BorderSizePixel = 0
        row.ZIndex = 11
        row.Parent = panel
        addCorner(row, 10)
        addStroke(row, Color3.fromRGB(245, 158, 210), 1.1, 0.45)

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Size = UDim2.new(1, -96, 0, 24)
        titleLbl.Position = UDim2.new(0, 14, 0, subtitleText and 9 or 22)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 15
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        titleLbl.Text = titleText
        titleLbl.ZIndex = 12
        titleLbl.Parent = row

        if subtitleText then
            local subLbl = Instance.new("TextLabel")
            subLbl.Size = UDim2.new(1, -96, 0, 20)
            subLbl.Position = UDim2.new(0, 14, 0, 34)
            subLbl.BackgroundTransparency = 1
            subLbl.Font = Enum.Font.GothamBold
            subLbl.TextSize = 12
            subLbl.TextXAlignment = Enum.TextXAlignment.Left
            subLbl.TextColor3 = Color3.fromRGB(254, 240, 138)
            subLbl.Text = subtitleText
            subLbl.ZIndex = 12
            subLbl.Parent = row
        end

        local switchBtn = Instance.new("TextButton")
        switchBtn.Name = "Switch"
        switchBtn.Size = UDim2.new(0, 62, 0, 32)
        switchBtn.Position = UDim2.new(1, -76, 0.5, -16)
        switchBtn.BackgroundColor3 = initialState and activeColor or Color3.fromRGB(95, 92, 105)
        switchBtn.Text = ""
        switchBtn.AutoButtonColor = false
        switchBtn.BorderSizePixel = 0
        switchBtn.ZIndex = 12
        switchBtn.Parent = row
        addCorner(switchBtn, 999)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 26, 0, 26)
        knob.Position = initialState and UDim2.new(1, -29, 0.5, -13) or UDim2.new(0, 3, 0.5, -13)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.ZIndex = 13
        knob.Parent = switchBtn
        addCorner(knob, 999)

        local isOn = initialState
        local function setState(state, triggerCallback)
            isOn = state
            TweenService:Create(
                switchBtn,
                TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { BackgroundColor3 = isOn and activeColor or Color3.fromRGB(95, 92, 105) }
            ):Play()
            TweenService:Create(
                knob,
                TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { Position = isOn and UDim2.new(1, -29, 0.5, -13) or UDim2.new(0, 3, 0.5, -13) }
            ):Play()
            if triggerCallback and onToggle then
                onToggle(isOn)
            end
        end

        switchBtn.MouseButton1Click:Connect(function()
            setState(not isOn, true)
        end)

        return setState
    end

    local setOpt1State, setOpt2State

    -- Nút 1: Bật Kích hoạt tool Kaitun
    createSwitchRow(
        1,
        "Bật Kích hoạt tool Kaitun",
        nil,
        Color3.fromRGB(34, 197, 94),
        RuntimeState.KaitunEnabled,
        function(state)
            RuntimeState.KaitunEnabled = state
            RuntimeState.CurrentTask = state
                and ("Đang khởi chạy Kaitun (" .. KaitunEngine.getActivePreset().Name .. ")")
                or "Đã tắt Kích hoạt tool Kaitun"
        end
    )

    -- Nút 2: Lựa chọn 1: 1v 2d 1x (1 Gear Vàng - 2 Gear Đỏ - 1 Gear Xanh)
    setOpt1State = createSwitchRow(
        2,
        "Lựa chọn 1: 1v 2d 1x",
        "(1 Gear Vàng - 2 Gear Đỏ - 1 Gear Xanh)",
        Color3.fromRGB(236, 72, 153),
        RuntimeState.SelectedOption == 1,
        function(state)
            if state then
                RuntimeState.SelectedOption = 1
                if setOpt2State then
                    setOpt2State(false, false)
                end
            elseif RuntimeState.SelectedOption == 1 then
                setOpt1State(true, false)
            end
        end
    )

    -- Nút 3: Lựa chọn 2: 1v 2x 1d (1 Gear Vàng - 2 Gear Xanh - 1 Gear Đỏ)
    setOpt2State = createSwitchRow(
        3,
        "Lựa chọn 2: 1v 2x 1d",
        "(1 Gear Vàng - 2 Gear Xanh - 1 Gear Đỏ)",
        Color3.fromRGB(236, 72, 153),
        RuntimeState.SelectedOption == 2,
        function(state)
            if state then
                RuntimeState.SelectedOption = 2
                if setOpt1State then
                    setOpt1State(false, false)
                end
            elseif RuntimeState.SelectedOption == 2 then
                setOpt2State(true, false)
            end
        end
    )

    -- Menu chính đã tải xong -> bắt đầu vòng lặp Kaitun theo nhịp tăng dần rồi ổn định
    startKaitunLoop()

    return mainGui
end

-- ----------------------------------------------------------------------------
-- MENU 1: MENU GATEWAY (GIỮ NGUYÊN BẢNG GATEWAY, HIỆN MƯỢT TỪ THẤP LÊN CAO)
-- ----------------------------------------------------------------------------
local function buildGatewayMenu()
    if not PlayerGui then
        warn("[KAITUN DRACO] Không tìm thấy GUI parent hợp lệ")
        return
    end

    local gatewayGui = Instance.new("ScreenGui")
    gatewayGui.Name = "HRB_Gateway_UI"
    gatewayGui.ResetOnSpawn = false
    gatewayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gatewayGui.IgnoreGuiInset = true
    gatewayGui.DisplayOrder = 999
    gatewayGui.Parent = PlayerGui

    local backdrop = Instance.new("Frame")
    backdrop.Name = "Backdrop"
    backdrop.Size = UDim2.new(1, 0, 1, 0)
    backdrop.BackgroundColor3 = Color3.fromRGB(10, 8, 18)
    backdrop.BackgroundTransparency = 1
    backdrop.BorderSizePixel = 0
    backdrop.Parent = gatewayGui

    local card = Instance.new("Frame")
    card.Name = "GatewayCard"
    card.Size = UDim2.new(0.82, 0, 0, 268)
    card.Position = UDim2.new(0.09, 0, 0.56, -134)
    card.BackgroundColor3 = Color3.fromRGB(20, 11, 36)
    card.BackgroundTransparency = 1
    card.BorderSizePixel = 0
    card.Parent = gatewayGui
    addCorner(card, 18)
    addStroke(card, Color3.fromRGB(139, 92, 246), 2, 0.15)
    makeDraggable(card)

    -- Hiệu ứng hiện dần nhẹ nhàng từ dưới lên khi mới vào game
    TweenService:Create(
        backdrop,
        TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { BackgroundTransparency = 0.45 }
    ):Play()
    TweenService:Create(
        card,
        TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Position = UDim2.new(0.09, 0, 0.5, -134), BackgroundTransparency = 0 }
    ):Play()

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Name = "Title"
    titleLabel.Size = UDim2.new(1, -32, 0, 36)
    titleLabel.Position = UDim2.new(0, 16, 0, 22)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextSize = 19
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLabel.Text = Config.Title
    titleLabel.Parent = card

    local keyInput = Instance.new("TextBox")
    keyInput.Name = "KeyInput"
    keyInput.Size = UDim2.new(1, -48, 0, 46)
    keyInput.Position = UDim2.new(0, 24, 0, 74)
    keyInput.BackgroundColor3 = Color3.fromRGB(29, 21, 44)
    keyInput.BorderSizePixel = 0
    keyInput.ClearTextOnFocus = false
    keyInput.Font = Enum.Font.Gotham
    keyInput.TextSize = 14
    keyInput.PlaceholderText = "Nhập key của bạn tại đây..."
    keyInput.PlaceholderColor3 = Color3.fromRGB(148, 142, 168)
    keyInput.TextColor3 = Color3.fromRGB(255, 255, 255)
    keyInput.Text = ""
    keyInput.Parent = card
    addCorner(keyInput, 10)
    addStroke(keyInput, Color3.fromRGB(76, 56, 118), 1, 0.3)

    local getKeyBtn = Instance.new("TextButton")
    getKeyBtn.Name = "GetKeyButton"
    getKeyBtn.Size = UDim2.new(1, -48, 0, 46)
    getKeyBtn.Position = UDim2.new(0, 24, 0, 134)
    getKeyBtn.BackgroundColor3 = Color3.fromRGB(124, 58, 237)
    getKeyBtn.BorderSizePixel = 0
    getKeyBtn.AutoButtonColor = true
    getKeyBtn.Font = Enum.Font.GothamBold
    getKeyBtn.TextSize = 14
    getKeyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    getKeyBtn.Text = "Chìa Khóa Get (Sao chép link)"
    getKeyBtn.Parent = card
    addCorner(getKeyBtn, 10)

    local verifyBtn = Instance.new("TextButton")
    verifyBtn.Name = "VerifyButton"
    verifyBtn.Size = UDim2.new(1, -48, 0, 46)
    verifyBtn.Position = UDim2.new(0, 24, 0, 194)
    verifyBtn.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
    verifyBtn.BorderSizePixel = 0
    verifyBtn.AutoButtonColor = true
    verifyBtn.Font = Enum.Font.GothamBold
    verifyBtn.TextSize = 14
    verifyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    verifyBtn.Text = "Xác nhận key"
    verifyBtn.Parent = card
    addCorner(verifyBtn, 10)

    getKeyBtn.MouseButton1Click:Connect(function()
        copyToClipboard(Config.GetKeyLink)
    end)

    verifyBtn.MouseButton1Click:Connect(function()
        if verifyKey(keyInput.Text) then
            RuntimeState.IsUnlocked = true
            gatewayGui:Destroy()
            buildMainMenu()
        else
            keyInput.Text = ""
        end
    end)
end

-- Khởi động luồng từ Menu Gateway
buildGatewayMenu()