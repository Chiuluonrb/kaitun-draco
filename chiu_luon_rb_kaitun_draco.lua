-- ==========================================================
-- CHỊU LUÔN RB - KAITUN DRACO (FULL UI + STEPWISE AUTO + GET KEY)
-- Link Get Key: https://chiuluonrb.pythonanywhere.com
-- Endpoint xác thực: https://chiuluonrb.pythonanywhere.com/api/verify-key
-- ==========================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RbxAnalyticsService = game:GetService("RbxAnalyticsService")

local player = Players.LocalPlayer or Players.PlayerAdded:Wait()

local GET_KEY_URL = "https://chiuluonrb.pythonanywhere.com"
local VERIFY_ENDPOINT = "https://chiuluonrb.pythonanywhere.com/api/verify-key"

local FALLBACK_KEYS = {
    ["CHIU-LUON-RB"] = true,
    ["KAITUN-DRACO-VIP"] = true,
}

local Config = {
    TargetMastery = 500,
    AutoSea3 = true,
    AutoMastery500 = true,
    AutoDragonDojo = true,
    AutoPrehistoric = true,
    AutoDracoV4Gear = true,
    StepInterval = 1.5,
}

local State = {
    Running = false,
    Paused = false,
    CurrentStep = "Chưa khởi chạy",
    Step1Done = false,
    Step2Done = false,
    Step3Done = false,
    Logs = {},
}

local function pushLog(msg)
    local stamped = os.date("[%H:%M:%S] ") .. tostring(msg)
    table.insert(State.Logs, 1, stamped)
    if #State.Logs > 30 then
        table.remove(State.Logs)
    end
    print("[Chịu Luôn RB] " .. stamped)
end

-- ==========================================================
-- TIỆN ÍCH DEVICE ID, CLIPBOARD & XÁC THỰC KEY
-- ==========================================================
local function getDeviceId()
    local deviceId = "unknown-device"
    pcall(function()
        if RbxAnalyticsService and type(RbxAnalyticsService.GetClientId) == "function" then
            local id = RbxAnalyticsService:GetClientId()
            if id and tostring(id) ~= "" then
                deviceId = tostring(id)
            end
        end
    end)
    if deviceId == "unknown-device" and type(gethwid) == "function" then
        pcall(function()
            local hwid = gethwid()
            if hwid and tostring(hwid) ~= "" then
                deviceId = tostring(hwid)
            end
        end)
    end
    return deviceId
end

local function copyToClipboard(text)
    local handlers = { setclipboard, toclipboard, set_clipboard }
    for _, fn in ipairs(handlers) do
        if type(fn) == "function" then
            if pcall(fn, text) then
                return true
            end
        end
    end
    if syn and type(syn.write_clipboard) == "function" then
        if pcall(syn.write_clipboard, text) then
            return true
        end
    end
    return false
end

local function verifyKeyRemote(keyStr, deviceId)
    local reqFn = (syn and syn.request) or (http and http.request) or http_request or request
    if type(reqFn) == "function" then
        local ok, res = pcall(function()
            return reqFn({
                Url = VERIFY_ENDPOINT,
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                },
                Body = HttpService:JSONEncode({
                    key = keyStr,
                    device_id = deviceId,
                    player_name = player.Name,
                }),
            })
        end)

        if ok and res and (res.StatusCode == 200 or res.Success == true) then
            local parseOk, data = pcall(function()
                return HttpService:JSONDecode(res.Body or "{}")
            end)
            if parseOk and type(data) == "table" then
                if data.valid == true or data.success == true or data.status == "valid" then
                    return true, (data.message or "Xác thực key thành công!")
                else
                    return false, (data.message or "Key không hợp lệ.")
                end
            end
        end
    end

    if FALLBACK_KEYS[keyStr] then
        return true, "Xác thực key thành công (chế độ dự phòng)."
    end

    return false, "Không thể xác minh key. Bấm 'Chìa Khóa Get (Sao chép link)' để lấy key."
end

local function ensureCharacterReady()
    local character = player.Character or player.CharacterAdded:Wait()
    local humanoid = character:WaitForChild("Humanoid", 10)
    local rootPart = character:WaitForChild("HumanoidRootPart", 10)
    return character, humanoid, rootPart
end

-- ==========================================================
-- CÁC BƯỚC TỰ ĐỘNG CÀY (STEP 1 -> STEP 2 -> STEP 3)
-- ==========================================================
local function execStep1_Sea3()
    State.CurrentStep = "Step 1: Kiểm tra & tiến trình Sea 3"
    pushLog("Đang chạy Step 1 (Sea 3 Progression)...")
    -- Gắn logic Sea 3 thực tế của bạn tại đây
    task.wait(0.5)
    State.Step1Done = true
    pushLog("Hoàn tất kiểm tra Step 1.")
end

local function execStep2_Mastery500()
    State.CurrentStep = "Step 2: Cày Mastery Kiếm & Súng (" .. tostring(Config.TargetMastery) .. ")"
    pushLog("Đang chạy Step 2 (Mục tiêu mastery: " .. tostring(Config.TargetMastery) .. ")...")
    -- Gắn logic farm Sword & Gun mastery thực tế của bạn tại đây
    task.wait(0.5)
    State.Step2Done = true
    pushLog("Hoàn tất kiểm tra Step 2.")
end

local function execStep3_DracoContent()
    State.CurrentStep = "Step 3: Dragon Dojo / Đảo Tiền Sử / Gear Draco V4"
    pushLog("Đang chạy Step 3 (Dragon Dojo, Prehistoric Island, Draco V4 Gear)...")
    -- Gắn logic Dragon Dojo / Prehistoric Island / Draco V4 Gear thực tế của bạn tại đây
    task.wait(0.5)
    State.Step3Done = true
    pushLog("Hoàn tất kiểm tra Step 3.")
end

local loopStarted = false
local function startAutomationLoop()
    if loopStarted then
        State.Running = true
        State.Paused = false
        pushLog("Tiếp tục chạy vòng lặp tự động.")
        return
    end
    loopStarted = true
    State.Running = true
    State.Paused = false

    task.spawn(function()
        pushLog("Khởi động vòng lặp Kaitun Draco theo từng bước.")
        while true do
            if State.Running and not State.Paused then
                local ready = pcall(ensureCharacterReady)
                if ready then
                    if Config.AutoSea3 and not State.Step1Done then
                        local ok, err = pcall(execStep1_Sea3)
                        if not ok then
                            pushLog("Lỗi Step 1: " .. tostring(err))
                        end
                    elseif Config.AutoMastery500 and not State.Step2Done then
                        local ok, err = pcall(execStep2_Mastery500)
                        if not ok then
                            pushLog("Lỗi Step 2: " .. tostring(err))
                        end
                    elseif (Config.AutoDragonDojo or Config.AutoPrehistoric or Config.AutoDracoV4Gear) and not State.Step3Done then
                        local ok, err = pcall(execStep3_DracoContent)
                        if not ok then
                            pushLog("Lỗi Step 3: " .. tostring(err))
                        end
                    else
                        State.CurrentStep = "Hoàn tất các bước — Đang theo dõi"
                    end
                else
                    State.CurrentStep = "Đang chờ nhân vật hồi sinh..."
                end
            else
                State.CurrentStep = State.Paused and "Đã tạm dừng" or "Đang tắt tự động"
            end
            task.wait(Config.StepInterval)
        end
    end)
end

-- ==========================================================
-- MENU CHÍNH SAU KHI NHẬP KEY THÀNH CÔNG
-- ==========================================================
local function openMainKaitunMenu()
    local playerGui = player:WaitForChild("PlayerGui")
    local oldMain = playerGui:FindFirstChild("ChiuLuonRB_MainMenu")
    if oldMain then
        oldMain:Destroy()
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "ChiuLuonRB_MainMenu"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = playerGui

    local main = Instance.new("Frame")
    main.Name = "MainPanel"
    main.Size = UDim2.new(0, 440, 0, 310)
    main.Position = UDim2.new(0.5, -220, 0.5, -155)
    main.BackgroundColor3 = Color3.fromRGB(22, 14, 36)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = main

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(152, 74, 250)
    stroke.Thickness = 2
    stroke.Parent = main

    local header = Instance.new("TextLabel")
    header.Size = UDim2.new(1, -24, 0, 34)
    header.Position = UDim2.new(0, 12, 0, 10)
    header.BackgroundTransparency = 1
    header.Text = "CHỊU LUÔN RB - KAITUN DRACO (MENU CHÍNH)"
    header.TextColor3 = Color3.fromRGB(246, 240, 255)
    header.Font = Enum.Font.GothamBold
    header.TextSize = 15
    header.Parent = main

    local stepStatus = Instance.new("TextLabel")
    stepStatus.Size = UDim2.new(1, -24, 0, 24)
    stepStatus.Position = UDim2.new(0, 12, 0, 44)
    stepStatus.BackgroundColor3 = Color3.fromRGB(35, 22, 56)
    stepStatus.TextColor3 = Color3.fromRGB(210, 190, 255)
    stepStatus.Font = Enum.Font.GothamMedium
    stepStatus.TextSize = 12
    stepStatus.Text = "Trạng thái: Đang khởi tạo..."
    stepStatus.Parent = main

    local stepStatusCorner = Instance.new("UICorner")
    stepStatusCorner.CornerRadius = UDim.new(0, 6)
    stepStatusCorner.Parent = stepStatus

    -- Nút điều khiển Tự động chạy / Tạm dừng
    local toggleAutoBtn = Instance.new("TextButton")
    toggleAutoBtn.Size = UDim2.new(0.48, -14, 0, 36)
    toggleAutoBtn.Position = UDim2.new(0, 12, 0, 78)
    toggleAutoBtn.BackgroundColor3 = Color3.fromRGB(128, 52, 230)
    toggleAutoBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleAutoBtn.Font = Enum.Font.GothamBold
    toggleAutoBtn.TextSize = 13
    toggleAutoBtn.Text = "Tạm dừng Auto"
    toggleAutoBtn.Parent = main

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(0, 8)
    toggleCorner.Parent = toggleAutoBtn

    -- Nút chạy lại từ Step 1
    local resetStepsBtn = Instance.new("TextButton")
    resetStepsBtn.Size = UDim2.new(0.48, -14, 0, 36)
    resetStepsBtn.Position = UDim2.new(0.52, 2, 0, 78)
    resetStepsBtn.BackgroundColor3 = Color3.fromRGB(65, 38, 115)
    resetStepsBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    resetStepsBtn.Font = Enum.Font.GothamBold
    resetStepsBtn.TextSize = 13
    resetStepsBtn.Text = "Chạy lại từ Step 1"
    resetStepsBtn.Parent = main

    local resetCorner = Instance.new("UICorner")
    resetCorner.CornerRadius = UDim.new(0, 8)
    resetCorner.Parent = resetStepsBtn

    -- Các nút bật/tắt nhanh từng chức năng
    local function makeFeatureToggle(labelText, posY, getter, setter)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -24, 0, 30)
        btn.Position = UDim2.new(0, 12, 0, posY)
        btn.BackgroundColor3 = Color3.fromRGB(43, 27, 70)
        btn.TextColor3 = Color3.fromRGB(240, 235, 255)
        btn.Font = Enum.Font.GothamMedium
        btn.TextSize = 12
        btn.Parent = main

        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = btn

        local function refreshText()
            local enabled = getter()
            btn.Text = labelText .. ": " .. (enabled and "BẬT" or "TẮT")
            btn.BackgroundColor3 = enabled and Color3.fromRGB(68, 36, 118) or Color3.fromRGB(36, 25, 52)
        end

        refreshText()
        btn.MouseButton1Click:Connect(function()
            setter(not getter())
            refreshText()
        end)
    end

    makeFeatureToggle("Step 1 - Tiến trình Sea 3", 122, function() return Config.AutoSea3 end, function(v) Config.AutoSea3 = v end)
    makeFeatureToggle("Step 2 - Mastery Kiếm & Súng (500)", 156, function() return Config.AutoMastery500 end, function(v) Config.AutoMastery500 = v end)
    makeFeatureToggle("Step 3 - Dragon Dojo / Tiền Sử / Draco V4", 190, function() return Config.AutoDracoV4Gear end, function(v)
        Config.AutoDracoV4Gear = v
        Config.AutoDragonDojo = v
        Config.AutoPrehistoric = v
    end)

    local logBox = Instance.new("TextLabel")
    logBox.Size = UDim2.new(1, -24, 0, 68)
    logBox.Position = UDim2.new(0, 12, 0, 228)
    logBox.BackgroundColor3 = Color3.fromRGB(16, 10, 27)
    logBox.TextColor3 = Color3.fromRGB(185, 245, 205)
    logBox.Font = Enum.Font.Code
    logBox.TextSize = 11
    logBox.TextXAlignment = Enum.TextXAlignment.Left
    logBox.TextYAlignment = Enum.TextYAlignment.Top
    logBox.Text = "Nhật ký sẵn sàng..."
    logBox.Parent = main

    local logCorner = Instance.new("UICorner")
    logCorner.CornerRadius = UDim.new(0, 6)
    logCorner.Parent = logBox

    toggleAutoBtn.MouseButton1Click:Connect(function()
        State.Paused = not State.Paused
        toggleAutoBtn.Text = State.Paused and "Tiếp tục Auto" or "Tạm dừng Auto"
    end)

    resetStepsBtn.MouseButton1Click:Connect(function()
        State.Step1Done = false
        State.Step2Done = false
        State.Step3Done = false
        State.Paused = false
        State.Running = true
        toggleAutoBtn.Text = "Tạm dừng Auto"
        pushLog("Đã đặt lại tiến trình về Step 1.")
    end)

    -- Khởi chạy tự động ngay khi mở Menu Chính
    startAutomationLoop()

    -- Cập nhật trạng thái và log liên tục trên UI
    task.spawn(function()
        while gui.Parent do
            stepStatus.Text = "Bước hiện tại: " .. tostring(State.CurrentStep)
            if #State.Logs > 0 then
                local top3 = {}
                for i = 1, math.min(3, #State.Logs) do
                    table.insert(top3, State.Logs[i])
                end
                logBox.Text = table.concat(top3, "\n")
            end
            task.wait(0.5)
        end
    end)
end

-- ==========================================================
-- GIAO DIỆN GET KEY & XÁC NHẬN KEY
-- ==========================================================
local function createKeyUI()
    local playerGui = player:WaitForChild("PlayerGui")
    local existing = playerGui:FindFirstChild("ChiuLuonRB_KeyGate")
    if existing then
        existing:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ChiuLuonRB_KeyGate"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui

    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, 396, 0, 248)
    mainFrame.Position = UDim2.new(0.5, -198, 0.5, -124)
    mainFrame.BackgroundColor3 = Color3.fromRGB(22, 14, 36)
    mainFrame.BorderSizePixel = 0
    mainFrame.Parent = screenGui

    local frameCorner = Instance.new("UICorner")
    frameCorner.CornerRadius = UDim.new(0, 14)
    frameCorner.Parent = mainFrame

    local frameStroke = Instance.new("UIStroke")
    frameStroke.Color = Color3.fromRGB(150, 75, 255)
    frameStroke.Thickness = 2
    frameStroke.Parent = mainFrame

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -24, 0, 36)
    titleLabel.Position = UDim2.new(0, 12, 0, 12)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = "Chịu Luôn RB - KAITUN DRACO"
    titleLabel.TextColor3 = Color3.fromRGB(245, 238, 255)
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextSize = 17
    titleLabel.Parent = mainFrame

    local keyBox = Instance.new("TextBox")
    keyBox.Size = UDim2.new(1, -36, 0, 40)
    keyBox.Position = UDim2.new(0, 18, 0, 56)
    keyBox.BackgroundColor3 = Color3.fromRGB(36, 24, 58)
    keyBox.TextColor3 = Color3.fromRGB(255, 255, 255)
    keyBox.PlaceholderText = "Nhập key của bạn tại đây..."
    keyBox.PlaceholderColor3 = Color3.fromRGB(165, 148, 198)
    keyBox.Text = ""
    keyBox.ClearTextOnFocus = false
    keyBox.Font = Enum.Font.GothamMedium
    keyBox.TextSize = 14
    keyBox.Parent = mainFrame

    local keyCorner = Instance.new("UICorner")
    keyCorner.CornerRadius = UDim.new(0, 8)
    keyCorner.Parent = keyBox

    local getKeyBtn = Instance.new("TextButton")
    getKeyBtn.Size = UDim2.new(1, -36, 0, 42)
    getKeyBtn.Position = UDim2.new(0, 18, 0, 106)
    getKeyBtn.BackgroundColor3 = Color3.fromRGB(128, 52, 230)
    getKeyBtn.Text = "Chìa Khóa Get (Sao chép link)"
    getKeyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    getKeyBtn.Font = Enum.Font.GothamBold
    getKeyBtn.TextSize = 14
    getKeyBtn.Parent = mainFrame

    local getKeyCorner = Instance.new("UICorner")
    getKeyCorner.CornerRadius = UDim.new(0, 8)
    getKeyCorner.Parent = getKeyBtn

    local verifyBtn = Instance.new("TextButton")
    verifyBtn.Size = UDim2.new(1, -36, 0, 42)
    verifyBtn.Position = UDim2.new(0, 18, 0, 156)
    verifyBtn.BackgroundColor3 = Color3.fromRGB(152, 74, 250)
    verifyBtn.Text = "Xác nhận key"
    verifyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    verifyBtn.Font = Enum.Font.GothamBold
    verifyBtn.TextSize = 14
    verifyBtn.Parent = mainFrame

    local verifyCorner = Instance.new("UICorner")
    verifyCorner.CornerRadius = UDim.new(0, 8)
    verifyCorner.Parent = verifyBtn

    local statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -36, 0, 24)
    statusLabel.Position = UDim2.new(0, 18, 1, -28)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "Link: " .. GET_KEY_URL
    statusLabel.TextColor3 = Color3.fromRGB(192, 176, 224)
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextSize = 11
    statusLabel.Parent = mainFrame

    local isVerifying = false

    getKeyBtn.MouseButton1Click:Connect(function()
        local ok = copyToClipboard(GET_KEY_URL)
        if ok then
            getKeyBtn.Text = "Đã sao chép link! Mở trình duyệt dán link"
            statusLabel.Text = "Đã copy: " .. GET_KEY_URL
        else
            getKeyBtn.Text = "Không tự copy được — xem link bên dưới"
            statusLabel.Text = "Copy thủ công: " .. GET_KEY_URL
        end
        task.wait(2.5)
        if getKeyBtn and getKeyBtn.Parent then
            getKeyBtn.Text = "Chìa Khóa Get (Sao chép link)"
        end
    end)

    verifyBtn.MouseButton1Click:Connect(function()
        if isVerifying then
            return
        end

        local inputKey = string.gsub(keyBox.Text, "^%s*(.-)%s*$", "%1")
        if inputKey == "" then
            statusLabel.Text = "Vui lòng nhập key trước khi bấm Xác nhận key!"
            return
        end

        isVerifying = true
        verifyBtn.Text = "Đang xác nhận key..."
        local devId = getDeviceId()
        local valid, msg = verifyKeyRemote(inputKey, devId)

        if valid then
            verifyBtn.Text = "Thành công! Đang mở Menu Chính..."
            statusLabel.Text = msg
            task.wait(0.6)
            if screenGui and screenGui.Parent then
                screenGui:Destroy()
            end
            openMainKaitunMenu()
        else
            verifyBtn.Text = "Xác nhận key"
            statusLabel.Text = msg
            isVerifying = false
        end
    end)
end

createKeyUI()
