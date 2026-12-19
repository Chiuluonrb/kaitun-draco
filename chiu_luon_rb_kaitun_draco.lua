-- ============================================================================
-- HRB | CHỊU LUÔN RB - KAITUN DRACO
-- Trình tự cứng 8 bước + Lớp dò trạng thái game (Probe) + Khóa điều khiển tay
-- ============================================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end
task.wait(1.2)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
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

local Config = {
    Title = "Chịu Luôn RB - KAITUN DRACO",
    MainHeader = "HRB | Chịu Luôn RB - KAITUN DRACO",
    GetKeyLink = "https://link-get-key-cua-ban.example/kaitun-draco",
    ValidKeys = {
        ["DRACO-VIP-2026"] = true,
        ["KAITUN-HRB-FREE"] = true,
        ["CHIU-LUON-RB"] = true,
    },
    AllowAnyNonEmptyKey = true,
    CherryBlossomBgAssetId = "rbxassetid://0",
    MaxFruitValueForRaid = 1000000,
    Presets = {
        Option1 = { Name = "1v 2d 1x", Yellow = 1, Red = 2, Blue = 1 },
        Option2 = { Name = "1v 2x 1d", Yellow = 1, Blue = 2, Red = 1 },
    },
    -- Trình tự cứng từ đầu đến cuối theo đúng thứ tự bạn đặt ra
    OrderedSteps = {
        "Step1_SeaAndPortal",
        "Step2_DragonTalonV3",
        "Step3_BeltsD1ToD8",
        "Step4_VolcanoMagnetAndRaid",
        "Step5_DragonWeapons500",
        "Step6_DracoRaceV1ToV3",
        "Step7_DracoV4Torch",
        "Step8_GearAndStableLoop",
    },
}

local RuntimeState = {
    IsUnlocked = false,
    KaitunEnabled = true,
    SelectedOption = 1,
    StepIndex = 1,
    CurrentTask = "Đang chờ kích hoạt Kaitun...",
    LoopDelay = 1.8,

    ManualControlLocked = false,
    ActiveBlockingPrompt = nil,

    -- Trạng thái dò được từ game (có thể đồng bộ lại qua GameProbe)
    SeaId = 3,
    HasPortalAccess = true,
    DragonTalonV3 = false,
    BeltCount = 5, -- Mặc định hỗ trợ test mốc đai Tím (5/8) nếu chưa đọc được remote
    BeltColor = "Tím",
    NeedsFruitTradeBelt = false,
    NeedsRandomDropBelt = false,
    NeedsEliteCount = 0,
    HasVolcanicMagnet = false,
    DragonheartMastery = 0,
    DragonstormMastery = 0,
    DracoRaceTier = 0,
    HasHydraHeartPull = false,
    V4TorchCompleted = false,
    CollectedGears = { Yellow = 0, Red = 0, Blue = 0 },
}

for _, name in ipairs({ "HRB_Gateway_UI", "HRB_KaitunDraco_MainUI", "HRB_BlockingPrompt_UI" }) do
    local oldGui = PlayerGui and PlayerGui:FindFirstChild(name)
    if oldGui then
        oldGui:Destroy()
    end
end

-- ----------------------------------------------------------------------------
-- LỚP DÒ TRẠNG THÁI GAME (GAME PROBE) - TRÁNH ĐỨNG IM MÙ
-- ----------------------------------------------------------------------------
local GameProbe = {}

function GameProbe.detectSea()
    local placeId = game.PlaceId
    if placeId == 2753915549 then
        RuntimeState.SeaId = 1
    elseif placeId == 4442272183 then
        RuntimeState.SeaId = 2
    elseif placeId == 7449423635 then
        RuntimeState.SeaId = 3
    end
    return RuntimeState.SeaId
end

function GameProbe.scanInventoryHints()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    local char = LocalPlayer.Character
    local containers = { backpack, char }
    for _, bag in ipairs(containers) do
        if bag then
            for _, item in ipairs(bag:GetChildren()) do
                local lower = string.lower(item.Name)
                if string.find(lower, "dragonheart") then
                    RuntimeState.DragonheartMastery = math.max(RuntimeState.DragonheartMastery, 1)
                elseif string.find(lower, "dragonstorm") then
                    RuntimeState.DragonstormMastery = math.max(RuntimeState.DragonstormMastery, 1)
                elseif string.find(lower, "magnet") then
                    RuntimeState.HasVolcanicMagnet = true
                end
            end
        end
    end
end

function GameProbe.refreshAndLog(prefix)
    GameProbe.detectSea()
    GameProbe.scanInventoryHints()
    print(string.format(
        "[HRB-PROBE][%s] Step=%d/%d (%s) | Sea=%d | Belt=%d (%s) | Unlocked=%s | Enabled=%s | Locked=%s | Delay=%.2f",
        tostring(prefix or "TICK"),
        RuntimeState.StepIndex,
        #Config.OrderedSteps,
        tostring(Config.OrderedSteps[RuntimeState.StepIndex]),
        RuntimeState.SeaId,
        RuntimeState.BeltCount,
        tostring(RuntimeState.BeltColor),
        tostring(RuntimeState.IsUnlocked),
        tostring(RuntimeState.KaitunEnabled),
        tostring(RuntimeState.ManualControlLocked),
        tonumber(RuntimeState.LoopDelay) or -1
    ))
end

-- ----------------------------------------------------------------------------
-- TIỆN ÍCH UI & THÔNG BÁO CHẶN ("BIẾT RỒI")
-- ----------------------------------------------------------------------------
local function addCorner(instance, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = instance
    return c
end

local function addStroke(instance, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1.5
    s.Transparency = transparency or 0
    s.Parent = instance
    return s
end

local function makeDraggable(frame, dragHandle)
    local handle = dragHandle or frame
    local dragging = false
    local dragInput, dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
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
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch then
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

local function showBlockingNotice(titleText, messageText, onAcknowledge)
    if not PlayerGui then
        return
    end
    RuntimeState.ManualControlLocked = true

    if RuntimeState.ActiveBlockingPrompt then
        RuntimeState.ActiveBlockingPrompt:Destroy()
        RuntimeState.ActiveBlockingPrompt = nil
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "HRB_BlockingPrompt_UI"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 10000
    gui.Parent = PlayerGui
    RuntimeState.ActiveBlockingPrompt = gui

    local box = Instance.new("Frame")
    box.Size = UDim2.new(0.78, 0, 0, 210)
    box.Position = UDim2.new(0.11, 0, 0.5, -105)
    box.BackgroundColor3 = Color3.fromRGB(24, 14, 38)
    box.BorderSizePixel = 0
    box.Parent = gui
    addCorner(box, 16)
    addStroke(box, Color3.fromRGB(244, 114, 182), 2, 0.1)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -24, 0, 32)
    title.Position = UDim2.new(0, 12, 0, 12)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16
    title.TextColor3 = Color3.fromRGB(254, 240, 138)
    title.Text = titleText
    title.Parent = box

    local body = Instance.new("TextLabel")
    body.Size = UDim2.new(1, -28, 0, 96)
    body.Position = UDim2.new(0, 14, 0, 48)
    body.BackgroundTransparency = 1
    body.TextWrapped = true
    body.Font = Enum.Font.GothamBold
    body.TextSize = 14
    body.TextColor3 = Color3.fromRGB(255, 255, 255)
    body.Text = messageText
    body.Parent = box

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 160, 0, 42)
    btn.Position = UDim2.new(0.5, -80, 1, -56)
    btn.BackgroundColor3 = Color3.fromRGB(236, 72, 153)
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 15
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = "Biết rồi"
    btn.Parent = box
    addCorner(btn, 10)

    btn.MouseButton1Click:Connect(function()
        if RuntimeState.ActiveBlockingPrompt then
            RuntimeState.ActiveBlockingPrompt:Destroy()
            RuntimeState.ActiveBlockingPrompt = nil
        end
        RuntimeState.ManualControlLocked = false
        if onAcknowledge then
            onAcknowledge()
        end
    end)
end

-- ----------------------------------------------------------------------------
-- BỘ THỰC THI CỨNG THEO TRÌNH TỰ (KHÔNG NHẢY CÓC)
-- ----------------------------------------------------------------------------
local Sequencer = {}

function Sequencer.getRoot()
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

function Sequencer.equipToolByKeyword(keyword)
    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not char or not backpack then
        return
    end
    local lowerKey = string.lower(keyword)
    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") and string.find(string.lower(item.Name), lowerKey) then
            return item
        end
    end
    for _, item in ipairs(backpack:GetChildren()) do
        if item:IsA("Tool") and string.find(string.lower(item.Name), lowerKey) then
            pcall(function()
                item.Parent = char
            end)
            return item
        end
    end
end

function Sequencer.travelToIsland(targetPos, portalPos)
    if RuntimeState.ManualControlLocked then
        return
    end
    local _, hrp = Sequencer.getRoot()
    if not hrp or not targetPos then
        return
    end
    local distToTarget = (targetPos - hrp.Position).Magnitude
    if distToTarget <= 350 or not RuntimeState.HasPortalAccess or not portalPos then
        pcall(function()
            hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 6, 0))
        end)
        return
    end
    local distToPortal = (portalPos - hrp.Position).Magnitude
    if distToPortal > 80 then
        pcall(function()
            hrp.CFrame = CFrame.new(portalPos + Vector3.new(0, 4, 0))
        end)
        task.wait(0.6)
    end
    pcall(function()
        hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 6, 0))
    end)
end

function Sequencer.sealVolcanoHoleRandom()
    if RuntimeState.ManualControlLocked then
        return
    end
    local loadouts = {
        { key = "melee", skills = { "Z", "X", "C" } },
        { key = "fruit", skills = { "Z", "X", "C" } },
        { key = "sword", skills = { "Z", "X" } },
        { key = "gun", skills = { "Z", "X" } },
    }
    local chosen = loadouts[math.random(1, #loadouts)]
    Sequencer.equipToolByKeyword(chosen.key)
    local skill = chosen.skills[math.random(1, #chosen.skills)]
    RuntimeState.CurrentTask = string.format("Bịt lỗ thủng núi lửa (%s - %s)", chosen.key, skill)
    pcall(function()
        local remote = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommF_")
        if remote then
            remote:InvokeServer("Skill", skill)
        end
    end)
    task.wait(0.65)
end

function Sequencer.clearLava()
    pcall(function()
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "lava") then
                obj:Destroy()
            end
        end
    end)
end

function Sequencer.groupEnemiesSafely(maxPullDistance, safeAttackDist)
    local _, hrp = Sequencer.getRoot()
    local enemiesFolder = workspace:FindFirstChild("Enemies")
    if not hrp or not enemiesFolder then
        return
    end
    for _, mob in ipairs(enemiesFolder:GetChildren()) do
        local root = mob:FindFirstChild("HumanoidRootPart")
        local hum = mob:FindFirstChildOfClass("Humanoid")
        if root and hum and hum.Health > 0 then
            local dist = (root.Position - hrp.Position).Magnitude
            if dist <= maxPullDistance and dist > safeAttackDist then
                pcall(function()
                    root.CFrame = CFrame.new(hrp.Position + hrp.CFrame.LookVector * safeAttackDist)
                end)
            end
        end
    end
end

local StepHandlers = {
    Step1_SeaAndPortal = function()
        if RuntimeState.SeaId ~= 3 then
            RuntimeState.CurrentTask = "1/8: Chuyển qua Sea 3..."
            task.wait(1.5)
            return
        end
        RuntimeState.CurrentTask = "1/8: Đã ở Sea 3 - Sẵn sàng cổng dịch chuyển"
        RuntimeState.StepIndex = 2
    end,

    Step2_DragonTalonV3 = function()
        if RuntimeState.DragonTalonV3 then
            RuntimeState.StepIndex = 3
            return
        end
        RuntimeState.CurrentTask = "2/8: Farm nguyên liệu nâng Vỏ Rồng V3 (Melee)"
        Sequencer.equipToolByKeyword("melee")
        task.wait(RuntimeState.LoopDelay)
    end,

    Step3_BeltsD1ToD8 = function()
        if RuntimeState.BeltCount >= 8 then
            RuntimeState.StepIndex = 4
            return
        end
        if RuntimeState.NeedsFruitTradeBelt then
            RuntimeState.CurrentTask = "3/8: Dừng hẳn - Trade 1 trái nhận đai"
            showBlockingNotice("DỪNG TỰ ĐỘNG - NHẬN ĐAI", "Bạn cần trade 1 trái bất kì để nhận đai!")
            return
        end
        if RuntimeState.NeedsRandomDropBelt then
            RuntimeState.CurrentTask = "3/8: Dừng hẳn - Random & thả trái nhận đai"
            showBlockingNotice(
                "DỪNG TỰ ĐỘNG - NHẬN ĐAI",
                "Bạn cần random trái rồi thả cho người khác (để người khác thả lại nhận đai). Hãy tự điều khiển!"
            )
            return
        end
        if RuntimeState.NeedsEliteCount > 0 then
            RuntimeState.CurrentTask = "3/8: Đổi server đánh Elite (còn " .. tostring(RuntimeState.NeedsEliteCount) .. ")"
            task.wait(2.0)
            return
        end
        RuntimeState.CurrentTask = string.format("3/8: Tiếp tục nhiệm vụ đai sau mốc %d/8 (%s)", RuntimeState.BeltCount, RuntimeState.BeltColor)
        Sequencer.equipToolByKeyword("melee")
        task.wait(RuntimeState.LoopDelay)
    end,

    Step4_VolcanoMagnetAndRaid = function()
        RuntimeState.CurrentTask = "4/8: Treo đảo Núi lửa, xóa lava & bịt lỗ thủng"
        Sequencer.clearLava()
        Sequencer.equipToolByKeyword("melee")
        Sequencer.groupEnemiesSafely(160, 18)
        task.wait(RuntimeState.LoopDelay)
        RuntimeState.StepIndex = 5
    end,

    Step5_DragonWeapons500 = function()
        if RuntimeState.DragonheartMastery < 500 then
            RuntimeState.CurrentTask = "5/8: Cày 500 thông thạo Kiếm Rồng (" .. tostring(RuntimeState.DragonheartMastery) .. "/500)"
            Sequencer.equipToolByKeyword("dragonheart")
            Sequencer.groupEnemiesSafely(150, 18)
            task.wait(RuntimeState.LoopDelay)
            return
        end
        if RuntimeState.DragonstormMastery < 500 then
            RuntimeState.CurrentTask = "5/8: Cày 500 thông thạo Súng Rồng (" .. tostring(RuntimeState.DragonstormMastery) .. "/500)"
            Sequencer.equipToolByKeyword("dragonstorm")
            Sequencer.groupEnemiesSafely(150, 24)
            task.wait(RuntimeState.LoopDelay)
            return
        end
        RuntimeState.StepIndex = 6
    end,

    Step6_DracoRaceV1ToV3 = function()
        if RuntimeState.DracoRaceTier < 3 then
            RuntimeState.CurrentTask = "6/8: Nâng Tộc Rồng lên V3 (hiện tại V" .. tostring(RuntimeState.DracoRaceTier) .. ")"
            Sequencer.equipToolByKeyword("melee")
            task.wait(RuntimeState.LoopDelay)
            return
        end
        if not RuntimeState.HasHydraHeartPull then
            RuntimeState.CurrentTask = "6/8: Dừng chờ kéo tim về Hydra"
            showBlockingNotice(
                "YÊU CẦU KÉO TIM HYDRA",
                "Bạn phải kéo tim về hyra thì kaitun mới hoạt động tiếp, bạn có thể vô shop admin mua đơn kéo tim về tiki/hydra giá 100k"
            )
            return
        end
        RuntimeState.StepIndex = 7
    end,

    Step7_DracoV4Torch = function()
        if RuntimeState.V4TorchCompleted then
            RuntimeState.StepIndex = 8
            return
        end
        RuntimeState.CurrentTask = "7/8: Thử thách úp cọc thắp đèn V4"
        task.wait(RuntimeState.LoopDelay)
    end,

    Step8_GearAndStableLoop = function()
        local preset = RuntimeState.SelectedOption == 2 and Config.Presets.Option2 or Config.Presets.Option1
        RuntimeState.CurrentTask = "8/8: Chạy ổn định theo Gear " .. preset.Name
        task.wait(RuntimeState.LoopDelay)
    end,
}

local function startOrderedLoop()
    GameProbe.refreshAndLog("INIT")
    task.spawn(function()
        -- Khởi động chậm -> tăng dần khi tải menu -> hạ về ổn định
        local rampUp = { 1.5, 1.0, 0.65, 0.45 }
        for _, d in ipairs(rampUp) do
            RuntimeState.LoopDelay = d
            task.wait(0.35)
        end

        local settle = { 0.55, 0.68, 0.78 }
        for _, d in ipairs(settle) do
            RuntimeState.LoopDelay = d
            task.wait(0.35)
        end

        RuntimeState.LoopDelay = 0.78
        local tick = 0

        while true do
            tick += 1
            if tick % 8 == 1 then
                GameProbe.refreshAndLog("LOOP#" .. tostring(tick))
            end

            if not RuntimeState.IsUnlocked then
                task.wait(1.0)
            elseif not RuntimeState.KaitunEnabled then
                RuntimeState.CurrentTask = "Đã tắt Kích hoạt tool Kaitun"
                task.wait(0.8)
            elseif RuntimeState.ManualControlLocked then
                task.wait(0.6)
            else
                local stepName = Config.OrderedSteps[RuntimeState.StepIndex]
                local handler = stepName and StepHandlers[stepName]
                if handler then
                    local ok, err = pcall(handler)
                    if not ok then
                        warn("[HRB-SEQUENCER] Lỗi tại " .. tostring(stepName) .. ":", err)
                        task.wait(1.2)
                    end
                else
                    RuntimeState.StepIndex = 1
                end
            end
        end
    end)
end

-- ----------------------------------------------------------------------------
-- GIAO DIỆN MENU CHÍNH & GATEWAY
-- ----------------------------------------------------------------------------
local function buildMainMenu()
    local mainGui = Instance.new("ScreenGui")
    mainGui.Name = "HRB_KaitunDraco_MainUI"
    mainGui.ResetOnSpawn = false
    mainGui.IgnoreGuiInset = true
    mainGui.DisplayOrder = 999
    mainGui.Parent = PlayerGui

    local mainWindow = Instance.new("Frame")
    mainWindow.Size = UDim2.new(0.84, 0, 0.84, 0)
    mainWindow.Position = UDim2.new(0.08, 0, 0.08, 0)
    mainWindow.BackgroundColor3 = Color3.fromRGB(48, 20, 56)
    mainWindow.BackgroundTransparency = 1
    mainWindow.BorderSizePixel = 0
    mainWindow.Parent = mainGui
    addCorner(mainWindow, 16)
    addStroke(mainWindow, Color3.fromRGB(244, 114, 182), 2, 0.15)

    local bgArt = Instance.new("ImageLabel")
    bgArt.Size = UDim2.new(1, 0, 1, 0)
    bgArt.BackgroundTransparency = 1
    bgArt.Image = Config.CherryBlossomBgAssetId
    bgArt.ScaleType = Enum.ScaleType.Crop
    bgArt.Parent = mainWindow

    TweenService:Create(mainWindow, TweenInfo.new(0.45), { BackgroundTransparency = 0 }):Play()

    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(0, 440, 0, 42)
    topBar.Position = UDim2.new(0.5, -220, 0, 14)
    topBar.BackgroundColor3 = Color3.fromRGB(45, 14, 54)
    topBar.BackgroundTransparency = 0.18
    topBar.BorderSizePixel = 0
    topBar.Parent = mainWindow
    addCorner(topBar, 10)
    addStroke(topBar, Color3.fromRGB(244, 114, 182), 1.6, 0.2)
    makeDraggable(mainWindow, topBar)

    local headerLabel = Instance.new("TextLabel")
    headerLabel.Size = UDim2.new(1, -20, 1, 0)
    headerLabel.Position = UDim2.new(0, 10, 0, 0)
    headerLabel.BackgroundTransparency = 1
    headerLabel.Font = Enum.Font.GothamBold
    headerLabel.TextSize = 15
    headerLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    headerLabel.Text = "HRB | " .. Config.Title
    headerLabel.Parent = topBar

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0.76, 0, 0.68, 0)
    panel.Position = UDim2.new(0.12, 0, 0.22, 0)
    panel.BackgroundColor3 = Color3.fromRGB(58, 22, 64)
    panel.BackgroundTransparency = 0.28
    panel.BorderSizePixel = 0
    panel.Parent = mainWindow
    addCorner(panel, 14)
    addStroke(panel, Color3.fromRGB(248, 165, 214), 1.4, 0.25)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.Parent = panel

    local function createSwitchRow(order, titleText, subtitleText, activeColor, initialState, onToggle)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -24, 0, 68)
        row.LayoutOrder = order
        row.BackgroundColor3 = Color3.fromRGB(72, 30, 78)
        row.BackgroundTransparency = 0.25
        row.BorderSizePixel = 0
        row.Parent = panel
        addCorner(row, 10)

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Size = UDim2.new(1, -96, 0, 24)
        titleLbl.Position = UDim2.new(0, 14, 0, subtitleText and 9 or 22)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 15
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        titleLbl.Text = titleText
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
            subLbl.Parent = row
        end

        local switchBtn = Instance.new("TextButton")
        switchBtn.Size = UDim2.new(0, 62, 0, 32)
        switchBtn.Position = UDim2.new(1, -76, 0.5, -16)
        switchBtn.BackgroundColor3 = initialState and activeColor or Color3.fromRGB(95, 92, 105)
        switchBtn.Text = ""
        switchBtn.BorderSizePixel = 0
        switchBtn.Parent = row
        addCorner(switchBtn, 999)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 26, 0, 26)
        knob.Position = initialState and UDim2.new(1, -29, 0.5, -13) or UDim2.new(0, 3, 0.5, -13)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.Parent = switchBtn
        addCorner(knob, 999)

        local isOn = initialState
        local function setState(state, fire)
            isOn = state
            switchBtn.BackgroundColor3 = isOn and activeColor or Color3.fromRGB(95, 92, 105)
            knob.Position = isOn and UDim2.new(1, -29, 0.5, -13) or UDim2.new(0, 3, 0.5, -13)
            if fire and onToggle then
                onToggle(isOn)
            end
        end

        switchBtn.MouseButton1Click:Connect(function()
            setState(not isOn, true)
        end)
        return setState
    end

    local setOpt1, setOpt2
    createSwitchRow(1, "Bật Kích hoạt tool Kaitun", nil, Color3.fromRGB(34, 197, 94), RuntimeState.KaitunEnabled, function(s)
        RuntimeState.KaitunEnabled = s
    end)
    setOpt1 = createSwitchRow(2, "Lựa chọn 1: 1v 2d 1x", "(1 Gear Vàng - 2 Gear Đỏ - 1 Gear Xanh)", Color3.fromRGB(236, 72, 153), RuntimeState.SelectedOption == 1, function(s)
        if s then
            RuntimeState.SelectedOption = 1
            if setOpt2 then setOpt2(false, false) end
        end
    end)
    setOpt2 = createSwitchRow(3, "Lựa chọn 2: 1v 2x 1d", "(1 Gear Vàng - 2 Gear Xanh - 1 Gear Đỏ)", Color3.fromRGB(236, 72, 153), RuntimeState.SelectedOption == 2, function(s)
        if s then
            RuntimeState.SelectedOption = 2
            if setOpt1 then setOpt1(false, false) end
        end
    end)

    startOrderedLoop()
end

local function buildGatewayMenu()
    if not PlayerGui then
        return
    end
    local gatewayGui = Instance.new("ScreenGui")
    gatewayGui.Name = "HRB_Gateway_UI"
    gatewayGui.ResetOnSpawn = false
    gatewayGui.IgnoreGuiInset = true
    gatewayGui.DisplayOrder = 999
    gatewayGui.Parent = PlayerGui

    local card = Instance.new("Frame")
    card.Size = UDim2.new(0.82, 0, 0, 268)
    card.Position = UDim2.new(0.09, 0, 0.5, -134)
    card.BackgroundColor3 = Color3.fromRGB(20, 11, 36)
    card.BorderSizePixel = 0
    card.Parent = gatewayGui
    addCorner(card, 18)
    addStroke(card, Color3.fromRGB(139, 92, 246), 2, 0.15)
    makeDraggable(card)

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -32, 0, 36)
    titleLabel.Position = UDim2.new(0, 16, 0, 22)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextSize = 19
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLabel.Text = Config.Title
    titleLabel.Parent = card

    local keyInput = Instance.new("TextBox")
    keyInput.Size = UDim2.new(1, -48, 0, 46)
    keyInput.Position = UDim2.new(0, 24, 0, 74)
    keyInput.BackgroundColor3 = Color3.fromRGB(29, 21, 44)
    keyInput.BorderSizePixel = 0
    keyInput.Font = Enum.Font.Gotham
    keyInput.TextSize = 14
    keyInput.PlaceholderText = "Nhập key của bạn tại đây..."
    keyInput.TextColor3 = Color3.fromRGB(255, 255, 255)
    keyInput.Parent = card
    addCorner(keyInput, 10)

    local verifyBtn = Instance.new("TextButton")
    verifyBtn.Size = UDim2.new(1, -48, 0, 46)
    verifyBtn.Position = UDim2.new(0, 24, 0, 194)
    verifyBtn.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
    verifyBtn.BorderSizePixel = 0
    verifyBtn.Font = Enum.Font.GothamBold
    verifyBtn.TextSize = 14
    verifyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    verifyBtn.Text = "Xác nhận key"
    verifyBtn.Parent = card
    addCorner(verifyBtn, 10)

    verifyBtn.MouseButton1Click:Connect(function()
        local cleaned = string.match(tostring(keyInput.Text or ""), "^%s*(.-)%s*$")
        if cleaned ~= "" and (Config.ValidKeys[cleaned] or (Config.AllowAnyNonEmptyKey and #cleaned >= 3)) then
            RuntimeState.IsUnlocked = true
            gatewayGui:Destroy()
            buildMainMenu()
        else
            keyInput.Text = ""
        end
    end)
end

buildGatewayMenu()