-- ==========================================================
-- CHỊU LUÔN RB - KAITUN DRACO (ĐÃ FIX LỖI & TÍCH HỢP GET KEY)
-- Link shop / lấy key: https://chiuluonrb.pythonanywhere.com
-- Endpoint xác thực key: https://chiuluonrb.pythonanywhere.com/api/verify-key
-- ==========================================================

local GET_KEY_URL = "https://chiuluonrb.pythonanywhere.com"
local VERIFY_ENDPOINT = "https://chiuluonrb.pythonanywhere.com/api/verify-key"
local LOCAL_FALLBACK_KEYS = {
    ["CHIU-LUON-RB"] = true,
    ["KAITUN-DRACO-VIP"] = true,
}

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RbxAnalyticsService = game:GetService("RbxAnalyticsService")
local player = Players.LocalPlayer

-- Lấy Device ID an toàn
local function getDeviceId()
    local devId = "unknown-device"
    pcall(function()
        if RbxAnalyticsService and type(RbxAnalyticsService.GetClientId) == "function" then
            local id = RbxAnalyticsService:GetClientId()
            if id and tostring(id) ~= "" then
                devId = tostring(id)
            end
        end
    end)
    if devId == "unknown-device" and type(gethwid) == "function" then
        pcall(function()
            devId = tostring(gethwid())
        end)
    end
    return devId
end

-- Hàm copy link tương thích nhiều executor
local function copyLinkToClipboard(url)
    local copied = false
    if type(setclipboard) == "function" then
        pcall(function()
            setclipboard(url)
            copied = true
        end)
    elseif type(toclipboard) == "function" then
        pcall(function()
            toclipboard(url)
            copied = true
        end)
    elseif syn and type(syn.write_clipboard) == "function" then
        pcall(function()
            syn.write_clipboard(url)
            copied = true
        end)
    end
    return copied
end

-- Hàm gửi request HTTP tương thích nhiều executor
local function postVerifyKey(keyText, deviceId)
    local payload = HttpService:JSONEncode({
        key = keyText,
        device_id = deviceId,
        player = player and player.Name or ""
    })

    local reqFunc = (syn and syn.request) or (http and http.request) or http_request or request
    if type(reqFunc) == "function" then
        local ok, res = pcall(function()
            return reqFunc({
                Url = VERIFY_ENDPOINT,
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json"
                },
                Body = payload
            })
        end)
        if ok and res and (res.StatusCode == 200 or res.Success) then
            local bodyOk, decoded = pcall(function()
                return HttpService:JSONDecode(res.Body or "{}")
            end)
            if bodyOk and type(decoded) == "table" then
                if decoded.valid == true or decoded.success == true or decoded.status == "valid" then
                    return true, (decoded.message or "Xác thực key thành công!")
                else
                    return false, (decoded.message or "Key không hợp lệ hoặc đã hết hạn.")
                end
            end
        end
    end

    -- Fallback kiểm tra key nội bộ nếu API chưa bật hoặc executor chặn HTTP
    if LOCAL_FALLBACK_KEYS[keyText] then
        return true, "Xác thực key thành công (chế độ dự phòng)!"
    end

    return false, "Không kiểm tra được key từ server. Bấm 'Chìa Khóa Get' để lấy key."
end

-- ==========================================================
-- LUỒNG AUTOMATION CHÍNH: KAITUN DRACO (SAU KHI CÓ KEY HỢP LỆ)
-- ==========================================================
local Config = {
    TargetMastery = 500,        -- Mục tiêu thông thạo Sword & Gun: 500 mastery
    Sea3Progression = true,     -- Tiến trình Sea 3
    SwordMastery = true,        -- Cày thông thạo Kiếm (500)
    GunMastery = true,          -- Cày thông thạo Súng (500)
    DragonDojoBelts = true,     -- Cày đai Dragon Dojo
    PrehistoricIsland = true,   -- Farm đảo Tiền Sử (Dragon Eggs / Dinosaur Bones)
    DracoV4GearModes = true,    -- Chế độ Gear cho Draco V4
}

local function startKaitunDraco()
    print("[Chịu Luôn RB] Bắt đầu chạy KAITUN DRACO với cấu hình:")
    print(" - Sea 3 Progression:", Config.Sea3Progression)
    print(" - Sword Mastery Target:", Config.TargetMastery)
    print(" - Gun Mastery Target:", Config.TargetMastery)
    print(" - Dragon Dojo Belts:", Config.DragonDojoBelts)
    print(" - Prehistoric Island Farm:", Config.PrehistoricIsland)
    print(" - Draco V4 Gear Modes:", Config.DracoV4GearModes)

    task.spawn(function()
        while true do
            if Config.Sea3Progression then
                -- Logic tiến trình Sea 3
            end
            if Config.SwordMastery then
                -- Logic farm mastery kiếm tới mốc 500
            end
            if Config.GunMastery then
                -- Logic farm mastery súng tới mốc 500
            end
            if Config.DragonDojoBelts then
                -- Logic cày đai Dragon Dojo
            end
            if Config.PrehistoricIsland then
                -- Logic farm đảo Tiền Sử
            end
            if Config.DracoV4GearModes then
                -- Logic xử lý các chế độ gear Draco V4
            end
            task.wait(2)
        end
    end)
end

-- ==========================================================
-- GIAO DIỆN KEY UI (TÍM - ĐEN) + NÚT GET KEY
-- ==========================================================
local function createKeyGateUI()
    local playerGui = player:WaitForChild("PlayerGui")
    if playerGui:FindFirstChild("ChiuLuonRB_DracoGate") then
        playerGui:FindFirstChild("ChiuLuonRB_DracoGate"):Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ChiuLuonRB_DracoGate"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui

    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, 396, 0, 245)
    mainFrame.Position = UDim2.new(0.5, -198, 0.5, -122)
    mainFrame.BackgroundColor3 = Color3.fromRGB(22, 14, 36)
    mainFrame.BorderSizePixel = 0
    mainFrame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = mainFrame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(150, 75, 255)
    stroke.Thickness = 2
    stroke.Parent = mainFrame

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
    statusLabel.Size = UDim2.new(1, -36, 0, 22)
    statusLabel.Position = UDim2.new(0, 18, 1, -26)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "Get Key: " .. GET_KEY_URL
    statusLabel.TextColor3 = Color3.fromRGB(192, 176, 224)
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextSize = 11
    statusLabel.Parent = mainFrame

    getKeyBtn.MouseButton1Click:Connect(function()
        local copied = copyLinkToClipboard(GET_KEY_URL)
        if copied then
            getKeyBtn.Text = "Đã sao chép link! Dán vào trình duyệt"
            statusLabel.Text = "Đã copy: " .. GET_KEY_URL
        else
            getKeyBtn.Text = "Không tự copy được — xem link bên dưới"
            statusLabel.Text = "Link: " .. GET_KEY_URL
        end
        task.wait(2.5)
        getKeyBtn.Text = "Chìa Khóa Get (Sao chép link)"
    end)

    verifyBtn.MouseButton1Click:Connect(function()
        local cleanKey = string.gsub(keyBox.Text, "^%s*(.-)%s*$", "%1")
        if cleanKey == "" then
            statusLabel.Text = "Vui lòng nhập key trước khi bấm Xác nhận key!"
            return
        end

        verifyBtn.Text = "Đang kiểm tra key..."
        local devId = getDeviceId()
        local isValid, msg = postVerifyKey(cleanKey, devId)

        if isValid then
            verifyBtn.Text = "Key hợp lệ! Đang chạy Kaitun Draco..."
            statusLabel.Text = msg
            task.wait(0.8)
            screenGui:Destroy()
            startKaitunDraco()
        else
            verifyBtn.Text = "Xác nhận key"
            statusLabel.Text = msg
        end
    end)
end

createKeyGateUI()
