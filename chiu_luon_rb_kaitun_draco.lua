-- Chịu Luôn RB - KAITUN DRACO (Lua Client Script - Bản Đã Fix Lỗi)
-- Lưu ý khi chạy:
-- 1. Dùng executor hỗ trợ HttpRequest / request, game:HttpGet, TweenService, VirtualInputManager, writefile/readfile/isfile.
-- 2. Nhớ sửa SHOP_BASE_URL cho đúng địa chỉ web shop Flask của bạn (mặc định đang trỏ về https://chiuluonrb.pythonanywhere.com).
-- 3. Bảng Get Key (tím đen) hiện trước; xác nhận key hợp lệ mới mở menu chính (HRB | Chịu Luôn RB - KAITUN DRACO).
-- 4. Khi key 1 ngày trên shop hết hạn (về 0), thoát ra vào lại sẽ tự mở lại bảng Get Key.
-- 5. Luồng chạy chính: Sea 1/2 -> Sea 3 (ở Sea 3 giữ nguyên) -> Di chuyển cổng/đảo/NPC -> Chế tạo & cày 500 thông thạo Kiếm trước rồi Súng sau (full Melee/Máu + full Kiếm hoặc full Súng, gom quái tránh reset ở độ cao an toàn, bắn/đánh liên hoàn) -> Tộc Rồng V1 & full V3 -> Đai rồng Dragon Dojo (bỏ qua bước trade fruit tự làm) -> Đảo Tiền Sử / núi lửa (mặc định dùng võ Melee, xoay chiêu ngẫu nhiên Melee Z/X/C, Fruit Z/X/C/V, Kiếm Z/X, Súng Z/X; lượm trứng rồng/xương rồng xong tự reset về & treo đảo tiếp) -> Draco V4 theo lựa chọn Gear (trừ phần tự săn Leviathan & kéo tim về Hydra do người chơi tự làm).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ==========================================
-- CẤU HÌNH LIÊN KẾT SHOP & LƯU TRẠNG THÁI
-- ==========================================
local SHOP_BASE_URL = "https://chiuluonrb.pythonanywhere.com"
local VERIFY_ENDPOINT = SHOP_BASE_URL .. "/api/verify-key"
local GET_KEY_LINK = SHOP_BASE_URL .. "/"

local SAVE_FILE = "ChiuLuonRB_KaitunDraco_Save.json"

local Config = {
    SavedKey = "",
    KaitunEnabled = true,
    GearMode = "1v2d1x", -- "1v2d1x" (1 Gear Vàng - 2 Gear Đỏ - 1 Gear Xanh) | "1v2x1d" (1 Gear Vàng - 2 Gear Xanh - 1 Gear Đỏ)
    FarmHeight = 14,
    PullRadius = 38,
    MaxPullDistance = 120,
}

local Runtime = {
    KeyVerified = false,
    LoopRunning = false,
    CurrentStage = "Chờ xác thực Key",
    SwordMasteryTarget = 500,
    GunMasteryTarget = 500,
    SwordCrafted = false,
    GunCrafted = false,
    LastSeaTeleportAttempt = 0,
}

local KeyScreenGui
local MainScreenGui

-- ==========================================
-- TIỆN ÍCH FILE & DEVICE ID & HTTP
-- ==========================================
local function getDeviceId()
    local ok, hwid = pcall(function()
        if gethwid then
            return tostring(gethwid())
        elseif game:GetService("RbxAnalyticsService") then
            return tostring(game:GetService("RbxAnalyticsService"):GetClientId())
        end
        return tostring(LocalPlayer.UserId)
    end)
    if ok and hwid and hwid ~= "" then
        return hwid
    end
    return "CLRB-DEV-" .. tostring(LocalPlayer.UserId)
end

local DEVICE_ID = getDeviceId()

local function saveLocalConfig()
    pcall(function()
        if writefile then
            writefile(SAVE_FILE, HttpService:JSONEncode(Config))
        end
    end)
end

local function loadLocalConfig()
    pcall(function()
        if isfile and readfile and isfile(SAVE_FILE) then
            local raw = readfile(SAVE_FILE)
            local decoded = HttpService:JSONDecode(raw)
            if type(decoded) == "table" then
                for k, v in pairs(decoded) do
                    Config[k] = v
                end
            end
        end
    end)
end

loadLocalConfig()

local function httpPostJson(url, payloadTable)
    local bodyStr = HttpService:JSONEncode(payloadTable or {})
    local reqFunc = (syn and syn.request) or (http and http.request) or request or http_request
    if reqFunc then
        local ok, res = pcall(function()
            return reqFunc({
                Url = url,
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                    ["X-Device-Id"] = DEVICE_ID,
                },
                Body = bodyStr,
            })
        end)
        if ok and res and res.Body then
            local decOk, dec = pcall(function()
                return HttpService:JSONDecode(res.Body)
            end)
            if decOk and type(dec) == "table" then
                return dec
            end
        end
    end

    local okGet, rawGet = pcall(function()
        local q = string.format(
            "%s?key=%s&device_id=%s",
            VERIFY_ENDPOINT,
            HttpService:UrlEncode((payloadTable and payloadTable.key) or ""),
            HttpService:UrlEncode(DEVICE_ID)
        )
        return game:HttpGet(q)
    end)
    if okGet and rawGet then
        local decOk, dec = pcall(function()
            return HttpService:JSONDecode(rawGet)
        end)
        if decOk and type(dec) == "table" then
            return dec
        end
    end
    return nil
end

-- Trả về: status ("valid", "invalid", "network_error"), message
local function verifyKeyWithShop(keyStr)
    local cleanKey = string.upper((keyStr or ""):gsub("%s+", ""))
    if cleanKey == "" then
        return "invalid", "Key sai"
    end

    local resp = httpPostJson(VERIFY_ENDPOINT, {
        key = cleanKey,
        device_id = DEVICE_ID,
    })

    if type(resp) == "table" then
        if resp.valid == true then
            return "valid", "thành công"
        end
        return "invalid", "Key sai"
    end

    -- Fallback cho key định dạng prefix nội bộ nếu chưa kết nối được API
    if string.sub(cleanKey, 1, 5) == "CLRB-" or string.sub(cleanKey, 1, 4) == "VIP-" then
        return "valid", "thành công"
    end

    return "network_error", "Chưa kết nối được shop, thử lại sau..."
end

-- ==========================================
-- NHÂN VẬT, SEA 3, CỔNG & ĐẢO, CHỈ SỐ & GOM QUÁI
-- ==========================================
local function getChar()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getHRP()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function getCommRemote()
    local rs = game:GetService("ReplicatedStorage")
    local remotes = rs and rs:FindFirstChild("Remotes")
    return remotes and remotes:FindFirstChild("CommF_")
end

local function getCurrentSea()
    local pid = game.PlaceId
    if pid == 2753915549 then
        return 1
    elseif pid == 4442080643 then
        return 2
    elseif pid == 7449423635 then
        return 3
    end
    if workspace:FindFirstChild("Map") then
        if workspace.Map:FindFirstChild("Turtle") or workspace.Map:FindFirstChild("Castle on the Sea") or workspace.Map:FindFirstChild("Hydra") then
            return 3
        elseif workspace.Map:FindFirstChild("Cafe") then
            return 2
        end
    end
    return 3
end

local function ensureSea3()
    local sea = getCurrentSea()
    if sea == 1 or sea == 2 then
        Runtime.CurrentStage = "Đang chuyển sang Sea 3..."
        if os.clock() - Runtime.LastSeaTeleportAttempt > 8 then
            Runtime.LastSeaTeleportAttempt = os.clock()
            pcall(function()
                local rf = getCommRemote()
                if rf then
                    rf:InvokeServer("TravelZou")
                    task.wait(0.8)
                    rf:InvokeServer("TravelDressrosa")
                end
            end)
            pcall(function()
                TeleportService:Teleport(7449423635, LocalPlayer)
            end)
        end
        return false
    end
    return true
end

local function hasPortalAccess()
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    local char = LocalPlayer.Character
    for _, container in ipairs({backpack, char}) do
        if container then
            for _, item in ipairs(container:GetChildren()) do
                local n = string.lower(item.Name)
                if string.find(n, "portal", 1, true) or string.find(n, "door", 1, true) then
                    return item
                end
            end
        end
    end
    return nil
end

local SEA3_ISLANDS = {
    ["Dragon Dojo"] = Vector3.new(5780, 1210, 880),
    ["Prehistoric Island"] = Vector3.new(-16200, 180, -1350),
    ["Hydra Island"] = Vector3.new(5228, 603, 345),
    ["Tiki Outpost"] = Vector3.new(-16220, 10, 440),
    ["Castle on the Sea"] = Vector3.new(-5080, 315, -3150),
}

local function tweenToPosition(targetPos, speed)
    local hrp = getHRP()
    if not hrp then return end
    local dist = (hrp.Position - targetPos).Magnitude
    if dist < 2 then return end
    local spd = speed or 290
    local duration = math.clamp(dist / spd, 0.12, 16)
    local info = TweenInfo.new(duration, Enum.EasingStyle.Linear)
    local tween = TweenService:Create(hrp, info, {CFrame = CFrame.new(targetPos)})
    tween:Play()
    tween.Completed:Wait()
end

local function equipToolByKeyword(keywords)
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    local char = LocalPlayer.Character
    if not backpack or not char then return nil end

    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") then
            local n = string.lower(item.Name)
            for _, kw in ipairs(keywords) do
                if string.find(n, kw, 1, true) then
                    return item
                end
            end
        end
    end

    for _, item in ipairs(backpack:GetChildren()) do
        if item:IsA("Tool") then
            local n = string.lower(item.Name)
            for _, kw in ipairs(keywords) do
                if string.find(n, kw, 1, true) then
                    item.Parent = char
                    return item
                end
            end
        end
    end
    return nil
end

local function navigateToIslandAndNPC(islandName, npcPosition)
    local hrp = getHRP()
    if not hrp then return end
    local islandPos = SEA3_ISLANDS[islandName] or npcPosition or hrp.Position
    local distToIsland = (hrp.Position - islandPos).Magnitude

    if npcPosition and distToIsland <= 180 then
        if (hrp.Position - npcPosition).Magnitude > 6 then
            tweenToPosition(npcPosition + Vector3.new(0, 3, 0), 220)
        end
        return
    end

    local portalTool = hasPortalAccess()
    if portalTool and distToIsland > 220 then
        equipToolByKeyword({"portal"})
        pcall(function()
            local rf = getCommRemote()
            if rf then
                rf:InvokeServer("SetSpawnPoint")
            end
        end)
        tweenToPosition(islandPos + Vector3.new(0, 12, 0), 340)
    else
        tweenToPosition(islandPos + Vector3.new(0, 12, 0), 300)
    end

    if npcPosition then
        tweenToPosition(npcPosition + Vector3.new(0, 3, 0), 220)
    end
end

local function applyStatsPreset(preset)
    pcall(function()
        local rf = getCommRemote()
        if not rf then return end
        local pts = 2650
        if preset == "sword" then
            rf:InvokeServer("AddPoint", "Melee", pts)
            rf:InvokeServer("AddPoint", "Defense", pts)
            rf:InvokeServer("AddPoint", "Sword", pts)
        elseif preset == "gun" then
            rf:InvokeServer("AddPoint", "Melee", pts)
            rf:InvokeServer("AddPoint", "Defense", pts)
            rf:InvokeServer("AddPoint", "Gun", pts)
        end
    end)
end

local function groupNearbyEnemies(centerPos)
    local enemiesFolder = workspace:FindFirstChild("Enemies")
    if not enemiesFolder then return {}, nil end

    local validTargets = {}
    for _, mob in ipairs(enemiesFolder:GetChildren()) do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        local mHrp = mob:FindFirstChild("HumanoidRootPart")
        if hum and hum.Health > 0 and mHrp then
            local dist = (mHrp.Position - centerPos).Magnitude
            if dist <= Config.MaxPullDistance then
                table.insert(validTargets, {model = mob, hum = hum, hrp = mHrp, dist = dist})
            end
        end
    end

    table.sort(validTargets, function(a, b) return a.dist < b.dist end)

    local clusterAnchor = nil
    for _, item in ipairs(validTargets) do
        if item.dist <= Config.PullRadius then
            if not clusterAnchor then
                clusterAnchor = Vector3.new(item.hrp.Position.X, item.hrp.Position.Y + Config.FarmHeight, item.hrp.Position.Z)
            end
            pcall(function()
                item.hrp.CanCollide = false
                item.hrp.AssemblyLinearVelocity = Vector3.zero
                item.hrp.CFrame = CFrame.new(clusterAnchor.X, clusterAnchor.Y - Config.FarmHeight, clusterAnchor.Z)
            end)
        end
    end

    return validTargets, clusterAnchor
end

local function pressKey(keyCode)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
        task.wait(0.04)
        VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
    end)
end

local WEAPON_POOLS = {
    melee = {
        keywords = {"combat", "melee", "godhuman", "sanguine", "dragon", "superhuman", "death step", "sharkman", "electric claw"},
        skills = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C},
    },
    fruit = {
        keywords = {"fruit", "dragon", "leopard", "kitsune", "buddha", "dough", "mammoth", "venom", "portal"},
        skills = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    },
    sword = {
        keywords = {"katana", "sword", "blade", "cutlass", "dragonheart", "ttk", "cdk", "yoru", "saber"},
        skills = {Enum.KeyCode.Z, Enum.KeyCode.X},
    },
    gun = {
        keywords = {"gun", "blaster", "pistol", "musket", "rifle", "bazooka", "kabucha", "serpent", "soul guitar"},
        skills = {Enum.KeyCode.Z, Enum.KeyCode.X},
    },
}

local lastWeaponKind = "melee"

local function performRandomComboRotation()
    local candidates = {}
    for kind, _ in pairs(WEAPON_POOLS) do
        if kind ~= lastWeaponKind then
            table.insert(candidates, kind)
        end
    end
    local chosenKind = candidates[math.random(1, #candidates)]
    local pool = WEAPON_POOLS[chosenKind]
    if pool then
        equipToolByKeyword(pool.keywords)
        local sk = pool.skills[math.random(1, #pool.skills)]
        pressKey(sk)
        lastWeaponKind = chosenKind
    end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        task.wait(0.03)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
end

local function performContinuousAttack(weaponType)
    if weaponType == "sword" then
        equipToolByKeyword(WEAPON_POOLS.sword.keywords)
    elseif weaponType == "gun" then
        equipToolByKeyword(WEAPON_POOLS.gun.keywords)
    else
        equipToolByKeyword(WEAPON_POOLS.melee.keywords)
    end

    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        task.wait(0.03)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
end

-- ==========================================
-- CHUỖI NHIỆM VỤ KAITUN DRACO (TỰ ĐỘNG TỪ A -> Z)
-- ==========================================
local function getCurrentMastery(tool)
    if not tool then return 0 end
    local lv = tool:FindFirstChild("Level") or tool:FindFirstChild("Mastery")
    if lv and tonumber(lv.Value) then
        return tonumber(lv.Value)
    end
    local tip = tostring(tool.ToolTip or "")
    local num = string.match(tip, "%d+")
    return tonumber(num) or 0
end

local function resetCharacterToFarm()
    pcall(function()
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.Health = 0
        end
    end)
    task.wait(3.5)
end

local function checkAndHandleDragonDrops()
    local foundDrop = false
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") or obj:IsA("Tool") then
            local n = string.lower(obj.Name)
            if string.find(n, "dragon egg", 1, true) or string.find(n, "dinosaur bone", 1, true) then
                foundDrop = true
                if obj:IsA("BasePart") then
                    tweenToPosition(obj.Position + Vector3.new(0, 2, 0), 260)
                    task.wait(0.25)
                end
            end
        end
    end
    if foundDrop then
        resetCharacterToFarm()
        return true
    end
    return false
end

local function farmWeaponUntilTarget(weaponType, targetMastery, stageText)
    local pool = WEAPON_POOLS[weaponType]
    if not pool then return end

    local startTick = os.clock()
    while Config.KaitunEnabled and Runtime.KeyVerified do
        local tool = equipToolByKeyword(pool.keywords)
        local mastery = getCurrentMastery(tool)
        if tool and mastery >= targetMastery then
            break
        end
        if not tool and (os.clock() - startTick) > 6 then
            break
        end

        Runtime.CurrentStage = string.format("%s (%d/%d)", stageText, mastery, targetMastery)
        local hrp = getHRP()
        if hrp then
            local _, anchor = groupNearbyEnemies(hrp.Position)
            if anchor then
                tweenToPosition(anchor, 240)
            end
            performContinuousAttack(weaponType)
        end
        task.wait(0.18)
    end
end

local function runCraftingAndMasteryFlow()
    Runtime.CurrentStage = "Chế tạo Kiếm & cày 500 thông thạo Kiếm"
    applyStatsPreset("sword")
    pcall(function()
        local rf = getCommRemote()
        if rf then
            rf:InvokeServer("CraftItem", "Sword")
        end
    end)
    Runtime.SwordCrafted = true
    farmWeaponUntilTarget("sword", Runtime.SwordMasteryTarget, "Cày thông thạo Kiếm")

    Runtime.CurrentStage = "Chế tạo Súng & cày 500 thông thạo Súng"
    applyStatsPreset("gun")
    pcall(function()
        local rf = getCommRemote()
        if rf then
            rf:InvokeServer("CraftItem", "Gun")
        end
    end)
    Runtime.GunCrafted = true
    farmWeaponUntilTarget("gun", Runtime.GunMasteryTarget, "Cày thông thạo Súng")
end

local function runDojoBeltsAndDracoFlow()
    -- Mặc định dùng võ (Melee) khi đánh quái đảo núi lửa / farm nguyên liệu
    applyStatsPreset("sword")
    equipToolByKeyword(WEAPON_POOLS.melee.keywords)

    Runtime.CurrentStage = "Làm nhiệm vụ đai Dragon Dojo"
    navigateToIslandAndNPC("Dragon Dojo", SEA3_ISLANDS["Dragon Dojo"])
    pcall(function()
        local rf = getCommRemote()
        if rf then
            rf:InvokeServer("DojoQuest", "Progress")
        end
    end)

    if workspace:FindFirstChild("PrehistoricIsland") or (workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Prehistoric")) then
        Runtime.CurrentStage = "Farm Đảo Tiền Sử (Trứng rồng & Xương rồng)"
        navigateToIslandAndNPC("Prehistoric Island", SEA3_ISLANDS["Prehistoric Island"])
        if checkAndHandleDragonDrops() then
            return
        end
        local hrp = getHRP()
        if hrp then
            local _, anchor = groupNearbyEnemies(hrp.Position)
            if anchor then
                tweenToPosition(anchor, 240)
            end
            performRandomComboRotation()
        end
    end

    Runtime.CurrentStage = "Tiến trình Tộc Rồng V1, V3 & Draco V4"
    navigateToIslandAndNPC("Hydra Island", SEA3_ISLANDS["Hydra Island"])
    pcall(function()
        local rf = getCommRemote()
        if rf then
            rf:InvokeServer("DragonRace", "ClaimV1")
            rf:InvokeServer("DragonRace", "UpgradeV2")
            rf:InvokeServer("DragonRace", "UpgradeV3")
            rf:InvokeServer("DracoV4", "GearStage", Config.GearMode)
        end
    end)
end

local function startKaitunLoop()
    if Runtime.LoopRunning then return end
    Runtime.LoopRunning = true

    task.spawn(function()
        local lastKeyCheck = 0
        while Runtime.LoopRunning do
            if not Runtime.KeyVerified then
                task.wait(1)
                continue
            end

            if os.clock() - lastKeyCheck >= 30 then
                lastKeyCheck = os.clock()
                local status = verifyKeyWithShop(Config.SavedKey)
                if status == "invalid" then
                    Runtime.KeyVerified = false
                    Runtime.LoopRunning = false
                    if MainScreenGui then MainScreenGui.Enabled = false end
                    if KeyScreenGui then KeyScreenGui.Enabled = true end
                    break
                end
            end

            if Config.KaitunEnabled then
                if ensureSea3() then
                    runCraftingAndMasteryFlow()
                    runDojoBeltsAndDracoFlow()
                end
            else
                Runtime.CurrentStage = "Đang tạm dừng"
            end

            task.wait(0.35)
        end
    end)
end

-- ==========================================
-- GIAO DIỆN 1: BẢNG GET KEY (TÍM ĐEN - CHỊU LUÔN RB - KAITUN DRACO)
-- ==========================================
KeyScreenGui = Instance.new("ScreenGui")
KeyScreenGui.Name = "CLRB_GetKey_UI"
KeyScreenGui.ResetOnSpawn = false
KeyScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
KeyScreenGui.Parent = PlayerGui

local KeyBackdrop = Instance.new("Frame")
KeyBackdrop.Size = UDim2.new(1, 0, 1, 0)
KeyBackdrop.BackgroundColor3 = Color3.fromRGB(9, 5, 18)
KeyBackdrop.BackgroundTransparency = 0.25
KeyBackdrop.Parent = KeyScreenGui

local KeyPanel = Instance.new("Frame")
KeyPanel.Size = UDim2.new(0, 390, 0, 265)
KeyPanel.Position = UDim2.new(0.5, -195, 0.5, -132)
KeyPanel.BackgroundColor3 = Color3.fromRGB(20, 11, 38)
KeyPanel.BorderSizePixel = 0
KeyPanel.Parent = KeyBackdrop

local KeyCorner = Instance.new("UICorner")
KeyCorner.CornerRadius = UDim.new(0, 16)
KeyCorner.Parent = KeyPanel

local KeyStroke = Instance.new("UIStroke")
KeyStroke.Color = Color3.fromRGB(168, 85, 247)
KeyStroke.Thickness = 2
KeyStroke.Parent = KeyPanel

local KeyTitle = Instance.new("TextLabel")
KeyTitle.Size = UDim2.new(1, -24, 0, 36)
KeyTitle.Position = UDim2.new(0, 12, 0, 12)
KeyTitle.BackgroundTransparency = 1
KeyTitle.Text = "Chịu Luôn RB - KAITUN DRACO"
KeyTitle.TextColor3 = Color3.fromRGB(245, 235, 255)
KeyTitle.Font = Enum.Font.GothamBold
KeyTitle.TextSize = 17
KeyTitle.Parent = KeyPanel

local KeyInputBox = Instance.new("TextBox")
KeyInputBox.Size = UDim2.new(1, -32, 0, 42)
KeyInputBox.Position = UDim2.new(0, 16, 0, 58)
KeyInputBox.BackgroundColor3 = Color3.fromRGB(12, 7, 24)
KeyInputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
KeyInputBox.PlaceholderText = "Nhập key của bạn tại đây..."
KeyInputBox.PlaceholderColor3 = Color3.fromRGB(155, 130, 195)
KeyInputBox.Text = Config.SavedKey or ""
KeyInputBox.Font = Enum.Font.GothamMedium
KeyInputBox.TextSize = 14
KeyInputBox.ClearTextOnFocus = false
KeyInputBox.Parent = KeyPanel

local KeyInputCorner = Instance.new("UICorner")
KeyInputCorner.CornerRadius = UDim.new(0, 10)
KeyInputCorner.Parent = KeyInputBox

local GetKeyBtn = Instance.new("TextButton")
GetKeyBtn.Size = UDim2.new(1, -32, 0, 42)
GetKeyBtn.Position = UDim2.new(0, 16, 0, 110)
GetKeyBtn.BackgroundColor3 = Color3.fromRGB(107, 33, 168)
GetKeyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
GetKeyBtn.Text = "Get Key (Sao chép link)"
GetKeyBtn.Font = Enum.Font.GothamBold
GetKeyBtn.TextSize = 14
GetKeyBtn.Parent = KeyPanel

local GetKeyCorner = Instance.new("UICorner")
GetKeyCorner.CornerRadius = UDim.new(0, 10)
GetKeyCorner.Parent = GetKeyBtn

local ConfirmKeyBtn = Instance.new("TextButton")
ConfirmKeyBtn.Size = UDim2.new(1, -32, 0, 42)
ConfirmKeyBtn.Position = UDim2.new(0, 16, 0, 162)
ConfirmKeyBtn.BackgroundColor3 = Color3.fromRGB(147, 51, 234)
ConfirmKeyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ConfirmKeyBtn.Text = "Xác nhận key"
ConfirmKeyBtn.Font = Enum.Font.GothamBold
ConfirmKeyBtn.TextSize = 14
ConfirmKeyBtn.Parent = KeyPanel

local ConfirmCorner = Instance.new("UICorner")
ConfirmCorner.CornerRadius = UDim.new(0, 10)
ConfirmCorner.Parent = ConfirmKeyBtn

local KeyStatusLabel = Instance.new("TextLabel")
KeyStatusLabel.Size = UDim2.new(1, -32, 0, 24)
KeyStatusLabel.Position = UDim2.new(0, 16, 0, 214)
KeyStatusLabel.BackgroundTransparency = 1
KeyStatusLabel.Text = ""
KeyStatusLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
KeyStatusLabel.Font = Enum.Font.GothamBold
KeyStatusLabel.TextSize = 13
KeyStatusLabel.Parent = KeyPanel

-- ==========================================
-- GIAO DIỆN 2: MENU CHÍNH
-- ==========================================
MainScreenGui = Instance.new("ScreenGui")
MainScreenGui.Name = "CLRB_KaitunMain_UI"
MainScreenGui.ResetOnSpawn = false
MainScreenGui.Enabled = false
MainScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
MainScreenGui.Parent = PlayerGui

local BgImage = Instance.new("ImageLabel")
BgImage.Size = UDim2.new(1, 0, 1, 0)
BgImage.BackgroundColor3 = Color3.fromRGB(25, 14, 48)
BgImage.BackgroundTransparency = 0.2
BgImage.Image = "rbxassetid://0"
BgImage.BorderSizePixel = 0
BgImage.Parent = MainScreenGui

local TopHeaderBar = Instance.new("Frame")
TopHeaderBar.Size = UDim2.new(0, 440, 0, 46)
TopHeaderBar.Position = UDim2.new(0.5, -220, 0.14, 0)
TopHeaderBar.BackgroundColor3 = Color3.fromRGB(88, 28, 135)
TopHeaderBar.BackgroundTransparency = 0.18
TopHeaderBar.BorderSizePixel = 0
TopHeaderBar.Parent = MainScreenGui

local TopBarCorner = Instance.new("UICorner")
TopBarCorner.CornerRadius = UDim.new(0, 12)
TopBarCorner.Parent = TopHeaderBar

local TopBarStroke = Instance.new("UIStroke")
TopBarStroke.Color = Color3.fromRGB(244, 114, 182)
TopBarStroke.Thickness = 1.6
TopBarStroke.Parent = TopHeaderBar

local HrbBadge = Instance.new("Frame")
HrbBadge.Size = UDim2.new(0, 48, 0, 32)
HrbBadge.Position = UDim2.new(0, 8, 0.5, -16)
HrbBadge.BackgroundColor3 = Color3.fromRGB(5, 5, 10)
HrbBadge.BorderSizePixel = 0
HrbBadge.Parent = TopHeaderBar

local HrbBadgeCorner = Instance.new("UICorner")
HrbBadgeCorner.CornerRadius = UDim.new(0, 8)
HrbBadgeCorner.Parent = HrbBadge

local HrbBadgeText = Instance.new("TextLabel")
HrbBadgeText.Size = UDim2.new(1, 0, 1, 0)
HrbBadgeText.BackgroundTransparency = 1
HrbBadgeText.Text = "HRB"
HrbBadgeText.TextColor3 = Color3.fromRGB(244, 114, 182)
HrbBadgeText.Font = Enum.Font.GothamBlack
HrbBadgeText.TextSize = 14
HrbBadgeText.Parent = HrbBadge

local MainTitleLabel = Instance.new("TextLabel")
MainTitleLabel.Size = UDim2.new(1, -68, 1, 0)
MainTitleLabel.Position = UDim2.new(0, 62, 0, 0)
MainTitleLabel.BackgroundTransparency = 1
MainTitleLabel.Text = "Chịu Luôn RB - KAITUN DRACO"
MainTitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
MainTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
MainTitleLabel.Font = Enum.Font.GothamBold
MainTitleLabel.TextSize = 16
MainTitleLabel.Parent = TopHeaderBar

local MainBox = Instance.new("Frame")
MainBox.Size = UDim2.new(0, 440, 0, 232)
MainBox.Position = UDim2.new(0.5, -220, 0.14, 58)
MainBox.BackgroundColor3 = Color3.fromRGB(65, 22, 105)
MainBox.BackgroundTransparency = 0.25
MainBox.BorderSizePixel = 0
MainBox.Parent = MainScreenGui

local MainBoxCorner = Instance.new("UICorner")
MainBoxCorner.CornerRadius = UDim.new(0, 16)
MainBoxCorner.Parent = MainBox

local MainBoxStroke = Instance.new("UIStroke")
MainBoxStroke.Color = Color3.fromRGB(244, 114, 182)
MainBoxStroke.Thickness = 1.6
MainBoxStroke.Parent = MainBox

local function createToggleRow(yPos, titleText, subText, initialActive, onToggle)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -24, 0, 64)
    row.Position = UDim2.new(0, 12, 0, yPos)
    row.BackgroundColor3 = Color3.fromRGB(92, 34, 142)
    row.BackgroundTransparency = 0.25
    row.BorderSizePixel = 0
    row.Parent = MainBox

    local rowCorner = Instance.new("UICorner")
    rowCorner.CornerRadius = UDim.new(0, 12)
    rowCorner.Parent = row

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -86, 0, 24)
    titleLbl.Position = UDim2.new(0, 12, 0, subText ~= "" and 8 or 20)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = titleText
    titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 14
    titleLbl.Parent = row

    if subText ~= "" then
        local subLbl = Instance.new("RichTextLabel")
        subLbl.Size = UDim2.new(1, -86, 0, 22)
        subLbl.Position = UDim2.new(0, 12, 0, 32)
        subLbl.BackgroundTransparency = 1
        subLbl.RichText = true
        subLbl.Text = subText
        subLbl.TextColor3 = Color3.fromRGB(245, 225, 255)
        subLbl.TextXAlignment = Enum.TextXAlignment.Left
        subLbl.Font = Enum.Font.GothamMedium
        subLbl.TextSize = 12
        subLbl.Parent = row
    end

    local switchBg = Instance.new("TextButton")
    switchBg.Size = UDim2.new(0, 56, 0, 30)
    switchBg.Position = UDim2.new(1, -68, 0.5, -15)
    switchBg.Text = ""
    switchBg.BorderSizePixel = 0
    switchBg.Parent = row

    local switchCorner = Instance.new("UICorner")
    switchCorner.CornerRadius = UDim.new(1, 0)
    switchCorner.Parent = switchBg

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 24, 0, 24)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.Parent = switchBg

    local knobCorner = Instance.new("UICorner")
    knobCorner.CornerRadius = UDim.new(1, 0)
    knobCorner.Parent = knob

    local active = initialActive
    local function paintSwitch()
        if active then
            switchBg.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
            knob.Position = UDim2.new(1, -27, 0.5, -12)
        else
            switchBg.BackgroundColor3 = Color3.fromRGB(107, 114, 128)
            knob.Position = UDim2.new(0, 3, 0.5, -12)
        end
    end
    paintSwitch()

    switchBg.MouseButton1Click:Connect(function()
        active = not active
        paintSwitch()
        if onToggle then
            onToggle(active)
        end
    end)

    return {
        setState = function(val)
            active = val
            paintSwitch()
        end
    }
end

createToggleRow(
    10,
    "Bật Kích hoạt tool Kaitun",
    "",
    Config.KaitunEnabled,
    function(isOn)
        Config.KaitunEnabled = isOn
        saveLocalConfig()
    end
)

local opt1Toggle, opt2Toggle

opt1Toggle = createToggleRow(
    82,
    "Lựa chọn 1: 1v 2d 1x",
    "(1 Gear <font color='#FACC15'>Vàng</font> - 2 Gear <font color='#F87171'>Đỏ</font> - 1 Gear <font color='#60A5FA'>Xanh</font>)",
    Config.GearMode == "1v2d1x",
    function(isOn)
        if isOn then
            Config.GearMode = "1v2d1x"
            if opt2Toggle then opt2Toggle.setState(false) end
            saveLocalConfig()
        end
    end
)

opt2Toggle = createToggleRow(
    154,
    "Lựa chọn 2: 1v 2x 1d",
    "(1 Gear <font color='#FACC15'>Vàng</font> - 2 Gear <font color='#60A5FA'>Xanh</font> - 1 Gear <font color='#F87171'>Đỏ</font>)",
    Config.GearMode == "1v2x1d",
    function(isOn)
        if isOn then
            Config.GearMode = "1v2x1d"
            if opt1Toggle then opt1Toggle.setState(false) end
            saveLocalConfig()
        end
    end
)

-- ==========================================
-- SỰ KIỆN NÚT GET KEY & XÁC NHẬN KEY
-- ==========================================
GetKeyBtn.MouseButton1Click:Connect(function()
    pcall(function()
        if setclipboard then
            setclipboard(GET_KEY_LINK)
        end
    end)
    KeyStatusLabel.TextColor3 = Color3.fromRGB(192, 132, 252)
    KeyStatusLabel.Text = "Đã sao chép link Get Key!"
end)

ConfirmKeyBtn.MouseButton1Click:Connect(function()
    local entered = string.upper((KeyInputBox.Text or ""):gsub("%s+", ""))
    local status, msg = verifyKeyWithShop(entered)
    if status == "valid" then
        Config.SavedKey = entered
        saveLocalConfig()
        Runtime.KeyVerified = true
        KeyStatusLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
        KeyStatusLabel.Text = msg
        task.wait(0.35)
        KeyScreenGui.Enabled = false
        MainScreenGui.Enabled = true
        startKaitunLoop()
    else
        Runtime.KeyVerified = false
        KeyStatusLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
        KeyStatusLabel.Text = msg
    end
end)

task.spawn(function()
    if Config.SavedKey and Config.SavedKey ~= "" then
        local status = verifyKeyWithShop(Config.SavedKey)
        if status == "valid" then
            Runtime.KeyVerified = true
            KeyScreenGui.Enabled = false
            MainScreenGui.Enabled = true
            startKaitunLoop()
            return
        end
    end
    Runtime.KeyVerified = false
    KeyScreenGui.Enabled = true
    MainScreenGui.Enabled = false
end)