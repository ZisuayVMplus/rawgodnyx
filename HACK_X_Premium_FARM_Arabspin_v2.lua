local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local lp = Players.LocalPlayer
local XXSpin = RS:WaitForChild("XXSpin")
local XXNet = require(XXSpin:WaitForChild("XXNet"))
local ShopAction = XXSpin:WaitForChild("ShopAction")
local BankAction = XXSpin:WaitForChild("BankAction")
local FishingAction = XXSpin:WaitForChild("FishingAction")
local FishingEvent = XXSpin:WaitForChild("FishingEvent")
local CrateAction = XXSpin:FindFirstChild("CrateAction")
local JobEvent = XXSpin:FindFirstChild("JobEvent")
local BaysideJobAction = XXSpin:FindFirstChild("BaysideJobAction")

local scriptStartTime = tick()
local lastVec = nil
local lastRod = nil
local currentSid = nil
local busy = false
local casting = false
local autoFish = false
local afkMode = true
local autoFarm = false
local whaleFarm = false
local farmRunning = false
local whaleRunning = false
local autoSnow = false
local snowRunning = false
local lastActivity = tick()
local castFailCount = 0
local outOfBaitFlag = false
local selectedEng = {}
local selectedJob = "FISHING"
local selectedRod = "AUTO"
local selectedBait = "AUTO"
local selectedCase = "Basic"
local selectedBaitQty = 50
local farmBaitCount = 0
local farmCatchCount = 0
local farmEarnedCash = 0
local SELL_EVERY = 10
local renameEnabled = false
local InputText = ""

local POS_BANK = Vector3.new(112.36054229736328, 254.923583984375, 464.0791320800781)
local POS_SHOP = Vector3.new(-134.27, 254.98, 157.02)
local POS_SELL = Vector3.new(-255.10, 256.07, 379.57)
local POS_WHALE = Vector3.new(2266.7099609375, 242.29052734375, 1284.6861572265625)
local POS_WASH_APPLY = Vector3.new(538.75341796875, 255.24771118164062, 87.59334564208984)
local POS_WASH_WORK  = Vector3.new(470.3401184082031, 255.4389190673828, 61.04747772216797)

local POS_BOX_APPLY = Vector3.new(164.92478942871094, 255.0234375, 202.2976837158203)
local POS_BOX_X25   = Vector3.new(119.23344421386719, 237.00042724609375, 208.41697692871094)
local POS_BOX_PICK  = Vector3.new(146.10279846191406, 255.02345275878906, 208.1538543701172)
local POS_BOX_SHELF = Vector3.new(120.4922103881836, 255.0234375, 198.8130645751953)

local POS_DELIVERY_APPLY = Vector3.new(1545.1602783203125, 255.54888916015625, -528.179931640625)
local MAX_DELIVERY_DIST = 2500

local boxShelfWait = 10.5
local shelfTargetQueue = {}
local lastPlacedShelf = nil
local x25BoxesTaken = 0
local MAX_X25_BOXES = 5
local clickedSnowCache = {}
local deliveryCustomerQueue = {}

local sitAnimId = "rbxassetid://111648609455184"

local function safeToken()
    local ok, tok = pcall(function()
        return XXNet.token()
    end)
    return ok and tok or nil
end

local function isAnyFishingModeActive()
    return autoFish or (autoFarm and selectedJob == "FISHING") or whaleFarm
end

local function getCash()
    local dataCash = nil
    local hudCash = nil
    pcall(function()
        for _, attr in ipairs({"Cash", "Money", "Coins", "Wallet", "XXCash", "XXMoney"}) do
            local v = lp:GetAttribute(attr)
            if type(v) == "number" then
                dataCash = math.max(dataCash or 0, v)
            end
        end
        for k, v in pairs(lp:GetAttributes()) do
            local kl = tostring(k):lower()
            if (kl:find("cash") or kl:find("money") or kl:find("wallet")) and not kl:find("bank") and type(v) == "number" then
                dataCash = math.max(dataCash or 0, v)
            end
        end
        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, obj in ipairs(ls:GetChildren()) do
                local n = obj.Name:lower()
                if (n:find("cash") or n:find("money") or n:find("wallet")) and not n:find("bank") and typeof(obj.Value) == "number" then
                    dataCash = math.max(dataCash or 0, obj.Value)
                end
            end
        end
        for _, folderName in ipairs({"Stats", "Data", "PlayerData", "Economy"}) do
            local folder = lp:FindFirstChild(folderName)
            if folder then
                for _, name in ipairs({"Cash", "Money", "Coins", "Wallet"}) do
                    local obj = folder:FindFirstChild(name)
                    if obj and typeof(obj.Value) == "number" then
                        dataCash = math.max(dataCash or 0, obj.Value)
                    end
                end
            end
        end

        local pgui = lp:FindFirstChild("PlayerGui")
        if pgui then
            local cam = workspace.CurrentCamera
            local screenW = cam and cam.ViewportSize.X or 1280
            for _, lbl in ipairs(pgui:GetDescendants()) do
                if lbl:IsA("TextLabel") and lbl.Visible then
                    local txt = lbl.Text
                    if txt:find("%$") then
                        local clean = txt:gsub(",", "")
                        local numStr = clean:match("^%s*%$(%d+)%s*$")
                        if numStr then
                            local n = tonumber(numStr)
                            if n ~= nil then
                                if lbl.AbsolutePosition.Y < 140 and lbl.AbsolutePosition.X > (screenW * 0.5) then
                                    hudCash = math.max(hudCash or 0, n)
                                elseif hudCash == nil and lbl.AbsolutePosition.Y < 140 then
                                    hudCash = n
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
    return dataCash or hudCash or 0
end

local function getBankCash()
    local ok, v = pcall(function()
        for _, attr in ipairs({"Bank", "BankBalance", "BankCash", "BankMoney", "XXBank", "Savings"}) do
            local val = lp:GetAttribute(attr)
            if type(val) == "number" then return val end
        end
        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, name in ipairs({"Bank", "BankBalance", "BankCash", "BankMoney", "Savings"}) do
                local obj = ls:FindFirstChild(name)
                if obj and typeof(obj.Value) == "number" then return obj.Value end
            end
        end
        for _, folderName in ipairs({"Stats", "Data", "PlayerData", "Economy", "BankData"}) do
            local folder = lp:FindFirstChild(folderName)
            if folder then
                for _, name in ipairs({"Bank", "BankBalance", "BankCash", "BankMoney", "Balance", "Savings"}) do
                    local obj = folder:FindFirstChild(name)
                    if obj and typeof(obj.Value) == "number" then return obj.Value end
                end
            end
        end
        for _, obj in ipairs(lp:GetDescendants()) do
            if (obj:IsA("IntValue") or obj:IsA("NumberValue")) and obj.Name:lower():find("bank") then
                return obj.Value
            end
        end
        return nil
    end)
    return (ok and v) or 0
end

local function triggerAntiAfkPulse()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0), workspace.CurrentCamera and workspace.CurrentCamera.CFrame or CFrame.new())
    end)
end

lp.Idled:Connect(function()
    triggerAntiAfkPulse()
end)

task.spawn(function()
    while task.wait(240) do
        triggerAntiAfkPulse()
    end
end)

local fishSpots = {
    {name="LilPond",      minLv=1,  pos=Vector3.new(286.954,283.252,-742.538),  castVec=Vector3.new(254.343,249.425,-784.767)},
    {name="LakeOLoot",    minLv=10, pos=Vector3.new(734.491,254.651,-1078.836), castVec=Vector3.new(742.807,249.477,-1031.848)},
    {name="BigCatchPier", minLv=40, pos=Vector3.new(-370.403,244.893,865.743),  castVec=Vector3.new(-362.506,244.906,920.682)},
    {name="GoFishDocks",  minLv=70, pos=Vector3.new(153.554,255.514,568.005),   castVec=Vector3.new(152.731,244.040,721.705)},
    {name="DeepSeaIsland",minLv=75, pos=Vector3.new(1593.536,249.649,1046.462), castVec=Vector3.new(1565.731,242.283,1009.623), bait="Squidtec"},
}

local rodTiers = {
    {minLv=60, item="FishingRodUltimate"},
    {minLv=35, item="FishingRodAdvanced"},
    {minLv=20, item="FishingRodPro"},
    {minLv=1,  item="FishingRodRegular"},
}

local baitTiers = {
    {minLv=85, item="LeviathanLure"},
    {minLv=75, item="Squidtec"},
    {minLv=45, item="PrawntecUltimate"},
    {minLv=30, item="PrawntecPro"},
    {minLv=1,  item="PrawntecPro"},
}

local allBaitNames = {
    "WormtecRegular", "WormtecPro", "WormtecUltimate",
    "PrawntecRegular", "PrawntecPro", "PrawntecUltimate",
    "Squidtec", "LeviathanLure"
}

local jobSelectMap = {
    ["งานตกปลาหาเงิน"]        = "FISHING",
    ["งานคาร์แคร์ล้างรถ"]     = "CARWASH",
    ["งานเติมของขึ้นเชลฟ์"]   = "BOXSTOCK",
    ["งานไรเดอร์ส่งอาหาร"]    = "DELIVERY",
}

local rodSelectMap = {
    ["จัดเบ็ดอัตโนมัติตามเลเวล"] = "AUTO",
    ["เบ็ดเริ่มต้น (Regular)"]   = "FishingRodRegular",
    ["เบ็ดมือโปร (Pro)"]         = "FishingRodPro",
    ["เบ็ดระดับสูง (Advanced)"]  = "FishingRodAdvanced",
    ["เบ็ดสุดยอด (Ultimate)"]   = "FishingRodUltimate",
    ["เบ็ดก้นสมุทร (Abyss)"]     = "FishingRodAbyss",
}

local baitSelectMap = {
    ["จัดเหยื่ออัตโนมัติตามเลเวล"] = "AUTO",
    ["ไส้เดือนแดง (Red Worm)"]      = "WormtecRegular",
    ["ไส้เดือนยักษ์ (Crawler)"]     = "WormtecPro",
    ["ไส้เดือนทองคำ (Golden Worm)"] = "WormtecUltimate",
    ["กุ้งฝอยทะเล (Sea Shrimp)"]    = "PrawntecRegular",
    ["กุ้งลายเสือ (Tiger Prawn)"]   = "PrawntecPro",
    ["กุ้งมังกร (King Prawn)"]      = "PrawntecUltimate",
    ["หมึกยักษ์น้ำลึก (Deep Squid)"] = "Squidtec",
    ["เหยื่อล่อคราเคน (Kraken Lure)"] = "LeviathanLure",
}

local caseSelectMap = {
    ["กล่องสุ่มพื้นฐาน (Basic)"]  = "Basic",
    ["กล่องสุ่มหายาก (Rare)"]     = "Rare",
    ["กล่องสุ่มระดับสูง (Elite)"] = "Elite",
    ["กล่องสุ่มโอเมก้า (Omega)"]  = "Omega",
}

local rodPrices = {
    ["FishingRodAbyss"]    = 1500000,
    ["FishingRodUltimate"] = 5000,
    ["FishingRodAdvanced"] = 2300,
    ["FishingRodPro"]      = 800,
    ["FishingRodRegular"]  = 100,
}

local baitPrices = {
    ["LeviathanLure"]    = 2000,
    ["Squidtec"]         = 100,
    ["PrawntecUltimate"] = 45,
    ["PrawntecPro"]      = 40,
    ["PrawntecRegular"]  = 35,
    ["WormtecUltimate"]  = 30,
    ["WormtecPro"]       = 25,
    ["WormtecRegular"]   = 20,
}

local fishMap = {
    ["ตกปลาทุกชนิด"]       = "ALL",
    ["ปลากระโทงร่ม"]       = "Sailfish",
    ["ปลากระโทงแทง"]       = "Marlin",
    ["ปลาทูน่าครีบน้ำเงิน"] = "Tuna",
    ["ปลาซีลาแคนท์โบราณ"]  = "Coelacanth",
    ["ปลาอีโต้มอญ"]        = "Dolphinfish",
    ["ปลาไพค์แดนเหนือ"]    = "Northern Pike",
    ["ปลาเพิร์ชลาย"]       = "Perch",
    ["ปลาแซลมอนแดง"]       = "Salmon",
    ["ปลาแบสปากกว้าง"]     = "Bass",
    ["ปลาฉลามขาว"]         = "Shark",
    ["ปลาตกเบ็ดน้ำลึก"]    = "Anglerfish",
    ["ปลาปักเป้าหนาม"]     = "Pufferfish",
    ["ปลาพญานาคออร์ฟิช"]   = "Oarfish",
    ["ปลาวาฬยักษ์"]        = "Whale",
    ["ฉลามเมกาโลดอน"]      = "Megalodon",
    ["อสูรคราเคน"]         = "Kraken",
    ["ปลาผีเสื้อดวงดาว"]   = "Astral Mothfish",
    ["ปลาไพค์วิญญาณ"]      = "Ghostfin Pike",
    ["ปลาคาร์ปอักขระรูน"]   = "Rune Carp",
    ["คางคกม่วงต้องสาป"]   = "Violet Toad",
    ["ปลาคาร์ปจักรพรรดิ"]  = "Crowned Koi",
    ["ปลาม่านหัวใจ"]       = "Veilheart",
}

local fishKeywords = {
    "sailfish", "marlin", "tuna", "coelacanth", "dolphinfish",
    "pike", "perch", "salmon", "bass", "shark", "angler",
    "puffer", "oarfish", "whale", "megalodon", "kraken",
    "mothfish", "carp", "toad", "koi", "veilheart", "fish"
}

local function extractSingleDropdownValue(v)
    if type(v) == "string" then
        return v
    elseif type(v) == "table" then
        for k, val in pairs(v) do
            if type(k) == "string" and val == true then
                return k
            elseif type(k) == "number" and type(val) == "string" then
                return val
            end
        end
    end
    return nil
end

local function formatCommas(num)
    local str = tostring(math.floor(tonumber(num) or 0))
    while true do
        local k
        str, k = string.gsub(str, "^(-?%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return str
end

local function isFishItemName(name)
    local lower = name:lower()
    if lower:find("rod") or lower:find("bait") or lower:find("worm") or lower:find("prawn") or lower:find("squid") or lower:find("lure") then
        return false
    end
    for _, kw in ipairs(fishKeywords) do
        if lower:find(kw) then
            return true
        end
    end
    return false
end

local function getFishInventoryCount()
    local total = 0
    local function scan(container)
        if not container then return end
        for _, item in ipairs(container:GetChildren()) do
            if isFishItemName(item.Name) then
                local q = item:GetAttribute("Quantity") or item:GetAttribute("Amount") or item:GetAttribute("Count") or item:GetAttribute("Qty")
                if type(q) == "number" then
                    total += q
                else
                    local valObj = item:FindFirstChild("Quantity") or item:FindFirstChild("Amount") or item:FindFirstChild("Count") or item:FindFirstChild("Qty")
                    if valObj and typeof(valObj.Value) == "number" then
                        total += valObj.Value
                    elseif item:IsA("IntValue") or item:IsA("NumberValue") then
                        total += item.Value
                    else
                        total += 1
                    end
                end
            end
        end
    end
    pcall(function()
        scan(lp:FindFirstChildOfClass("Backpack"))
        scan(lp.Character)
        scan(lp:FindFirstChild("Inventory"))
        scan(lp:FindFirstChild("FishInventory"))
    end)
    return math.max(total, farmCatchCount)
end

local function getCarCrate()
    local ok, crate = pcall(function()
        local map = workspace:FindFirstChild("Map")
        local tiles = map and map:FindFirstChild("Tiles")
        local p = tiles and tiles:FindFirstChild("PrestigeDealerAndHousing")
        local dealer = p and p:FindFirstChild("PrestigeCarDealer")
        local interior = dealer and dealer:FindFirstChild("Interior")
        local crates = interior and interior:FindFirstChild("Crates")
        return crates and crates:FindFirstChild("Car Crate")
    end)
    if ok and crate then return crate end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "Car Crate" and obj.Parent and obj.Parent.Name == "Crates" then
            return obj
        end
    end
    return nil
end

local function openCarCase(caseName)
    local remote = CrateAction or XXSpin:FindFirstChild("CrateAction")
    local crate = getCarCrate()
    local tok = safeToken()
    if not remote or not crate or not tok then return end
    pcall(function()
        if remote:IsA("RemoteFunction") then
            remote:InvokeServer(tok, "open", crate, caseName)
        elseif remote:IsA("RemoteEvent") then
            remote:FireServer(tok, "open", crate, caseName)
        end
    end)
end

local function getCarWashBeacon()
    local ok, beacon = pcall(function()
        local map = workspace:FindFirstChild("Map")
        local tiles = map and map:FindFirstChild("Tiles")
        if not tiles then return nil end
        for _, child in ipairs(tiles:GetChildren()) do
            local cw = child:FindFirstChild("CarWash")
            if cw then
                local shop = cw:FindFirstChild("SparkleCarWashShop")
                local b = shop and shop:FindFirstChild("CarWashBeacon")
                if b then return b end
            end
        end
        return nil
    end)
    if ok and beacon then return beacon end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "CarWashBeacon" then
            return obj
        end
    end
    return nil
end

local function applyCarWashJob()
    local remote = JobEvent or XXSpin:FindFirstChild("JobEvent")
    local beacon = getCarWashBeacon()
    local tok = safeToken()
    if not remote or not beacon or not tok then return end
    pcall(function()
        if remote:IsA("RemoteEvent") then
            remote:FireServer(tok, "apply", beacon)
        elseif remote:IsA("RemoteFunction") then
            remote:InvokeServer(tok, "apply", beacon)
        end
    end)
end

local function sprayCarWash(state)
    local remote = BaysideJobAction or XXSpin:FindFirstChild("BaysideJobAction")
    local tok = safeToken()
    if not remote or not tok then return end
    pcall(function()
        if remote:IsA("RemoteFunction") then
            remote:InvokeServer(tok, "spray", state)
        elseif remote:IsA("RemoteEvent") then
            remote:FireServer(tok, "spray", state)
        end
    end)
end

local function getShelfStockLevel()
    local bestLv = 1
    pcall(function()
        for k, v in pairs(lp:GetAttributes()) do
            local kl = tostring(k):lower()
            if (kl:find("shelf") or kl:find("stock")) and type(v) == "number" and v > bestLv then
                bestLv = v
            end
        end
        local sl = lp:FindFirstChild("SkillLevels")
        if sl then
            for _, child in ipairs(sl:GetChildren()) do
                local n = child.Name:lower()
                if (n:find("shelf") or n:find("stock")) and typeof(child.Value) == "number" and child.Value > bestLv then
                    bestLv = child.Value
                end
            end
        end
        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, child in ipairs(ls:GetChildren()) do
                local n = child.Name:lower()
                if (n:find("shelf") or n:find("stock")) and typeof(child.Value) == "number" and child.Value > bestLv then
                    bestLv = child.Value
                end
            end
        end
        for _, obj in ipairs(lp:GetDescendants()) do
            if obj:IsA("IntValue") or obj:IsA("NumberValue") then
                local n = obj.Name:lower()
                if (n:find("shelf") or n:find("stock")) and obj.Value > bestLv then
                    bestLv = obj.Value
                end
            end
        end
    end)
    return bestLv
end

local function getMaxCarryBoxes()
    local lv = getShelfStockLevel()
    if lv >= 40 then
        return 4
    elseif lv >= 25 then
        return 3
    elseif lv >= 15 then
        return 2
    end
    return 1
end

local function getInstancePos(inst)
    if not inst or not inst.Parent then return nil end
    if inst:IsA("BasePart") then
        return inst.Position
    elseif inst:IsA("Model") then
        return inst:GetPivot().Position
    elseif inst:IsA("Attachment") then
        return inst.WorldPosition
    elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
        local anchor = inst.Adornee or inst.Parent
        return getInstancePos(anchor)
    elseif inst:IsA("ProximityPrompt") or inst:IsA("ClickDetector") then
        return getInstancePos(inst.Parent)
    end
    return nil
end

local function getX25StockStatus()
    local foundRemaining = nil
    local hasCooldownTimer = false
    local promptAvailable = false

    pcall(function()
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Visible and obj.Text ~= "" then
                local gui = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
                local anchor = gui and (gui.Adornee or gui.Parent)
                local pos = getInstancePos(anchor)
                if pos and (pos - POS_BOX_X25).Magnitude <= 20 then
                    local txt = obj.Text
                    local curStr, maxStr = txt:match("(%d+)%s*/%s*(%d+)")
                    if curStr and maxStr and tonumber(maxStr) == 5 then
                        foundRemaining = tonumber(curStr)
                    end
                    if txt:match("%d%d:%d%d:%d%d") or txt:match("%d%d:%d%d") then
                        hasCooldownTimer = true
                    end
                end
            elseif obj:IsA("ProximityPrompt") then
                local parent = obj.Parent
                local pos = nil
                if parent then
                    if parent:IsA("BasePart") then
                        pos = parent.Position
                    elseif parent:IsA("Attachment") and parent.Parent and parent.Parent:IsA("BasePart") then
                        pos = parent.WorldPosition
                    elseif parent:IsA("Model") then
                        pos = parent:GetPivot().Position
                    end
                end
                if pos and (pos - POS_BOX_X25).Magnitude <= 16 then
                    if obj.Enabled then
                        promptAvailable = true
                    end
                end
            end
        end
    end)

    if foundRemaining ~= nil then
        return foundRemaining, (foundRemaining <= 0 or hasCooldownTimer)
    end
    if hasCooldownTimer then
        return 0, true
    end
    if not promptAvailable then
        return nil, false
    end
    return MAX_X25_BOXES, false
end

local function getQuick11Beacon()
    local ok, beacon = pcall(function()
        local map = workspace:FindFirstChild("Map")
        local tiles = map and map:FindFirstChild("Tiles")
        local gas = tiles and tiles:FindFirstChild("GasStationTile")
        local q11 = gas and gas:FindFirstChild("Quick11")
        local interior = q11 and q11:FindFirstChild("Interior")
        return interior and interior:FindFirstChild("Quick11Beacon")
    end)
    if ok and beacon then return beacon end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "Quick11Beacon" then
            return obj
        end
    end
    return nil
end

local function getWacdonlasBeacon()
    local ok, beacon = pcall(function()
        local map = workspace:FindFirstChild("Map")
        local tiles = map and map:FindFirstChild("Tiles")
        local bside = tiles and tiles:FindFirstChild("BaysideTile")
        local wac = bside and bside:FindFirstChild("Wacdonlas")
        return wac and wac:FindFirstChild("WacdonlasBeacon")
    end)
    if ok and beacon then return beacon end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "WacdonlasBeacon" then
            return obj
        end
    end
    return nil
end

local function getDeliveryLevel()
    local bestLv = 1
    pcall(function()
        for k, v in pairs(lp:GetAttributes()) do
            local kl = tostring(k):lower()
            if (kl:find("deliver") or kl:find("delivery") or kl:find("wacdonlas") or kl:find("bayside")) and type(v) == "number" and v > bestLv then
                bestLv = v
            end
        end
        local sl = lp:FindFirstChild("SkillLevels")
        if sl then
            for _, child in ipairs(sl:GetChildren()) do
                local n = child.Name:lower()
                if (n:find("deliver") or n:find("delivery") or n:find("wacdonlas") or n:find("bayside")) and typeof(child.Value) == "number" and child.Value > bestLv then
                    bestLv = child.Value
                end
            end
        end
        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, child in ipairs(ls:GetChildren()) do
                local n = child.Name:lower()
                if (n:find("deliver") or n:find("delivery") or n:find("wacdonlas") or n:find("bayside")) and typeof(child.Value) == "number" and child.Value > bestLv then
                    bestLv = child.Value
                end
            end
        end
        for _, obj in ipairs(lp:GetDescendants()) do
            if obj:IsA("IntValue") or obj:IsA("NumberValue") then
                local n = obj.Name:lower()
                if (n:find("deliver") or n:find("delivery") or n:find("wacdonlas") or n:find("bayside")) and obj.Value > bestLv then
                    bestLv = obj.Value
                end
            end
        end
    end)
    return bestLv
end

local function getDeliveryOrderPriorityList()
    local lv = getDeliveryLevel()
    if lv >= 45 then
        return {"family", "combo", "burger", "drink"}
    elseif lv >= 25 then
        return {"combo", "burger", "drink"}
    elseif lv >= 10 then
        return {"burger", "drink"}
    end
    return {"drink"}
end

local function closeWacdonlasOrderUI()
    pcall(function()
        local pgui = lp:FindFirstChild("PlayerGui")
        if not pgui then return end
        for _, gui in ipairs(pgui:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Enabled then
                for _, desc in ipairs(gui:GetDescendants()) do
                    if desc:IsA("TextLabel") and desc.Text:lower():find("wacdonlas orders") then
                        for _, btn in ipairs(gui:GetDescendants()) do
                            if btn:IsA("TextButton") and (btn.Text == "X" or btn.Text == "x") and btn.Visible then
                                if firesignal then
                                    firesignal(btn.MouseButton1Click)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

local function applyDeliveryJob()
    local remote = JobEvent or XXSpin:FindFirstChild("JobEvent")
    local beacon = getWacdonlasBeacon()
    local tok = safeToken()
    if not remote or not tok then return end
    pcall(function()
        if beacon then
            if remote:IsA("RemoteEvent") then
                remote:FireServer(tok, "apply", beacon)
            elseif remote:IsA("RemoteFunction") then
                remote:InvokeServer(tok, "apply", beacon)
            end
        else
            if remote:IsA("RemoteEvent") then
                remote:FireServer(tok, "apply", "WacdonlasBeacon")
            elseif remote:IsA("RemoteFunction") then
                remote:InvokeServer(tok, "apply", "WacdonlasBeacon")
            end
        end
    end)
end

local function requestDeliveryOrderRemote()
    local remote = BaysideJobAction or XXSpin:FindFirstChild("BaysideJobAction")
    if not remote then return false end

    local orders = getDeliveryOrderPriorityList()
    for _, ord in ipairs(orders) do
        local tok = safeToken()
        if tok then
            local ok, res = pcall(function()
                if remote:IsA("RemoteFunction") then
                    return remote:InvokeServer(tok, "order", ord)
                elseif remote:IsA("RemoteEvent") then
                    remote:FireServer(tok, "order", ord)
                    return true
                end
                return false
            end)
            if ok and res ~= false then
                closeWacdonlasOrderUI()
                return true
            end
        end
        task.wait(0.15)
    end
    closeWacdonlasOrderUI()
    return false
end

local function isValidDeliveryPos(p)
    if typeof(p) ~= "Vector3" then return false end
    local dFromApply = (p - POS_DELIVERY_APPLY).Magnitude
    return dFromApply > 60 and dFromApply <= MAX_DELIVERY_DIST
end

local function isIrrelevantDeliveryText(txt)
    local low = tostring(txt or ""):lower()
    return low:find("pick up")
        or low:find("pickup")
        or low:find("drive-thru")
        or low:find("drive thru")
        or low:find("window")
        or low:find("wacdonlas")
        or low:find("order menu")
        or low:find("gun")
        or low:find("wrap")
        or low:find("taxi")
        or low:find("ends in")
        or low:find("limited time")
end

local function enqueueDeliveryTarget(val)
    if typeof(val) == "Instance" and val.Parent then
        local p = getInstancePos(val)
        if isValidDeliveryPos(p) then
            table.insert(deliveryCustomerQueue, val)
        end
    elseif typeof(val) == "Vector3" then
        if isValidDeliveryPos(val) then
            table.insert(deliveryCustomerQueue, val)
        end
    elseif typeof(val) == "CFrame" then
        if isValidDeliveryPos(val.Position) then
            table.insert(deliveryCustomerQueue, val.Position)
        end
    elseif type(val) == "table" then
        for _, v in pairs(val) do
            enqueueDeliveryTarget(v)
        end
    end
end

local function isCustomerDeliverPrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then return false end
    local act = prompt.ActionText:lower()
    local objTxt = prompt.ObjectText:lower()
    local combined = (prompt.Name .. " " .. act .. " " .. objTxt .. " " .. (prompt.Parent and prompt.Parent.Name or "") .. " " .. (prompt.Parent and prompt.Parent.Parent and prompt.Parent.Parent.Name or "")):lower()

    if isIrrelevantDeliveryText(combined) then
        return false
    end

    if act:find("deliver") or objTxt:find("house") or combined:find("deliver") then
        return true
    end

    return false
end

local function findNextDeliveryCustomer()
    while #deliveryCustomerQueue > 0 do
        local cand = table.remove(deliveryCustomerQueue, 1)
        if typeof(cand) == "Vector3" then
            if isValidDeliveryPos(cand) then
                return nil, cand
            end
        elseif cand and cand.Parent then
            local p = getInstancePos(cand)
            if isValidDeliveryPos(p) then
                return cand, p
            end
        end
    end

    local bestInst, bestPos = nil, nil
    local bestDist = math.huge
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local refPos = hrp and hrp.Position or POS_DELIVERY_APPLY

    pcall(function()
        for _, obj in ipairs(workspace:GetDescendants()) do
            if isCustomerDeliverPrompt(obj) then
                local anchor = obj.Parent
                local p = getInstancePos(anchor)
                if isValidDeliveryPos(p) then
                    local d = (p - refPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestInst = anchor
                        bestPos = p
                    end
                end
            end
        end

        if not bestPos then
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("BillboardGui") and obj.Enabled then
                    local anchor = obj.Adornee or obj.Parent
                    local p = getInstancePos(anchor)
                    if isValidDeliveryPos(p) then
                        local matched = false
                        local rejected = false
                        local n = (obj.Name .. " " .. (anchor and anchor.Name or "")):lower()
                        if isIrrelevantDeliveryText(n) then
                            rejected = true
                        end
                        if n:find("deliver") or n:find("house") or n:find("customer") then
                            matched = true
                        end
                        for _, lbl in ipairs(obj:GetDescendants()) do
                            if lbl:IsA("TextLabel") and lbl.Visible and lbl.Text ~= "" then
                                local lt = lbl.Text:lower()
                                if isIrrelevantDeliveryText(lt) then
                                    rejected = true
                                    break
                                end
                                if lt:find("studs") or lt:find("deliver") or lt:find("house") or lt:find("drink") or lt:find("burger") or lt:find("combo") or lt:find("family") then
                                    matched = true
                                end
                            end
                        end
                        if matched and not rejected then
                            local d = (p - refPos).Magnitude
                            if d < bestDist then
                                bestDist = d
                                bestInst = anchor
                                bestPos = p
                            end
                        end
                    end
                end
            end
        end
    end)

    return bestInst, bestPos
end

local function equipOrderToolIfAny()
    pcall(function()
        local char = lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local backpack = lp:FindFirstChildOfClass("Backpack")
        if not char or not hum or not backpack then return end
        for _, t in ipairs(backpack:GetChildren()) do
            if t:IsA("Tool") then
                local n = t.Name:lower()
                if not n:find("rod") and not n:find("bait") and not n:find("worm") and not n:find("prawn") and not n:find("squid") and not n:find("lure") then
                    hum:EquipTool(t)
                    task.wait(0.2)
                    break
                end
            end
        end
    end)
end

local function getStandPosNearShelf(shelfInst, rawPos)
    local basePos = rawPos or POS_BOX_SHELF
    if shelfInst and shelfInst.Parent then
        local cf = nil
        if shelfInst:IsA("BasePart") then
            cf = shelfInst.CFrame
        elseif shelfInst:IsA("Model") then
            cf = shelfInst:GetPivot()
        end
        if cf then
            local char = lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local p1 = cf.Position + (cf.LookVector * 3.2)
            local p2 = cf.Position - (cf.LookVector * 3.2)
            local p3 = cf.Position + (cf.RightVector * 3.2)
            local p4 = cf.Position - (cf.RightVector * 3.2)
            local candidates = {p1, p2, p3, p4}
            if hrp then
                table.sort(candidates, function(a, b)
                    return (a - hrp.Position).Magnitude < (b - hrp.Position).Magnitude
                end)
            end
            for _, cand in ipairs(candidates) do
                return Vector3.new(cand.X, basePos.Y, cand.Z)
            end
        end
    end
    return basePos
end

local function popNextShelfTarget()
    while #shelfTargetQueue > 0 do
        local candidate = table.remove(shelfTargetQueue, 1)
        if candidate and candidate.Parent then
            local pos = getInstancePos(candidate)
            if pos then
                return candidate, getStandPosNearShelf(candidate, pos)
            end
        end
    end

    local ok, foundInst, foundPos = pcall(function()
        local map = workspace:FindFirstChild("Map")
        local tiles = map and map:FindFirstChild("Tiles")
        local gas = tiles and tiles:FindFirstChild("GasStationTile")
        local q11 = gas and gas:FindFirstChild("Quick11")
        local interior = q11 and q11:FindFirstChild("Interior")
        local job = interior and interior:FindFirstChild("ShelfStockingJob")
        local shelves = job and job:FindFirstChild("Shelves")
        if not shelves then return nil, nil end

        local fallbackShelf = nil
        for _, shelf in ipairs(shelves:GetChildren()) do
            if shelf ~= lastPlacedShelf then
                for _, desc in ipairs(shelf:GetDescendants()) do
                    if (desc:IsA("Highlight") and desc.Enabled) or (desc:IsA("Beam") and desc.Enabled) or (desc:IsA("ProximityPrompt") and desc.Enabled) then
                        local p = getInstancePos(shelf)
                        if p then return shelf, getStandPosNearShelf(shelf, p) end
                    end
                end
            end
            if not fallbackShelf and shelf ~= lastPlacedShelf then
                fallbackShelf = shelf
            end
        end

        for _, shelf in ipairs(shelves:GetChildren()) do
            for _, desc in ipairs(shelf:GetDescendants()) do
                if (desc:IsA("Highlight") and desc.Enabled) or (desc:IsA("Beam") and desc.Enabled) or (desc:IsA("ProximityPrompt") and desc.Enabled) then
                    local p = getInstancePos(shelf)
                    if p then return shelf, getStandPosNearShelf(shelf, p) end
                end
            end
        end

        local pick = fallbackShelf or shelves:FindFirstChild("Shelf") or shelves:GetChildren()[1]
        if pick then
            local p = getInstancePos(pick)
            return pick, getStandPosNearShelf(pick, p)
        end
        return nil, nil
    end)

    if ok and foundPos then
        return foundInst, foundPos
    end
    return nil, POS_BOX_SHELF
end

local function applyBoxStockJob()
    local remote = JobEvent or XXSpin:FindFirstChild("JobEvent")
    local beacon = getQuick11Beacon()
    local tok = safeToken()
    if not remote or not beacon or not tok then return end
    pcall(function()
        if remote:IsA("RemoteEvent") then
            remote:FireServer(tok, "apply", beacon)
        elseif remote:IsA("RemoteFunction") then
            remote:InvokeServer(tok, "apply", beacon)
        end
    end)
end

local function triggerPromptNear(targetInst, targetPos, maxDist)
    local bestPrompt = nil
    local bestDist = maxDist or 16

    pcall(function()
        if targetInst and targetInst.Parent then
            for _, obj in ipairs(targetInst:GetDescendants()) do
                if obj:IsA("ProximityPrompt") and obj.Enabled then
                    bestPrompt = obj
                    break
                end
            end
        end

        if not bestPrompt then
            local char = lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local origin = targetPos or (hrp and hrp.Position)
            if origin then
                for _, obj in ipairs(workspace:GetDescendants()) do
                    if obj:IsA("ProximityPrompt") and obj.Enabled then
                        local pPos = nil
                        local parent = obj.Parent
                        if parent then
                            if parent:IsA("BasePart") then
                                pPos = parent.Position
                            elseif parent:IsA("Attachment") and parent.Parent and parent.Parent:IsA("BasePart") then
                                pPos = parent.WorldPosition
                            elseif parent:IsA("Model") then
                                pPos = parent:GetPivot().Position
                            end
                        end
                        if pPos then
                            local d = (pPos - origin).Magnitude
                            if d <= bestDist then
                                bestDist = d
                                bestPrompt = obj
                            end
                        end
                    end
                end
            end
        end
    end)

    if bestPrompt then
        pcall(function()
            if fireproximityprompt then
                fireproximityprompt(bestPrompt)
            else
                bestPrompt:InputHoldBegin()
                task.wait((bestPrompt.HoldDuration or 0) + 0.1)
                bestPrompt:InputHoldEnd()
            end
        end)
        return true
    end
    return false
end

local function isBoxTool(t)
    if not t or not t:IsA("Tool") then return false end
    local n = t.Name:lower()
    return n:find("box") or n:find("stock") or n:find("crate") or n:find("package")
end

local function countBoxesCarried()
    local total = 0
    local char = lp.Character
    local backpack = lp:FindFirstChildOfClass("Backpack")

    local function countContainer(container)
        if not container then return end
        for _, t in ipairs(container:GetChildren()) do
            if isBoxTool(t) then
                local q = t:GetAttribute("Quantity") or t:GetAttribute("Amount") or t:GetAttribute("Count") or t:GetAttribute("Boxes")
                if type(q) == "number" and q > 0 then
                    total += q
                else
                    total += 1
                end
            end
        end
    end

    countContainer(char)
    countContainer(backpack)

    local charAttr = lp:GetAttribute("BoxesCarried") or lp:GetAttribute("CarriedBoxes") or lp:GetAttribute("BoxCount")
    if type(charAttr) == "number" and charAttr > total then
        total = charAttr
    end

    return total
end

local function hasBoxInHandsOrBag()
    return countBoxesCarried() > 0
end

local function equipBoxTool()
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local backpack = lp:FindFirstChildOfClass("Backpack")
    if not char or not hum then return false end

    for _, t in ipairs(char:GetChildren()) do
        if isBoxTool(t) then
            return true
        end
    end
    if backpack then
        for _, t in ipairs(backpack:GetChildren()) do
            if isBoxTool(t) then
                hum:EquipTool(t)
                task.wait(0.2)
                return true
            end
        end
    end
    return false
end

local function applyCustomName()
    pcall(function()
        local char = lp.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local targetName = (renameEnabled and InputText ~= "") and InputText or lp.DisplayName
        if hum then
            hum.DisplayName = targetName
        end
        for _, obj in ipairs(char:GetDescendants()) do
            if obj:IsA("TextLabel") then
                local t = obj.Text
                if t == lp.DisplayName or t == lp.Name or (InputText ~= "" and t == InputText) then
                    obj.Text = targetName
                end
            end
        end
        for _, gui in ipairs(workspace:GetDescendants()) do
            if gui:IsA("BillboardGui") and gui.Adornee and gui.Adornee:IsDescendantOf(char) then
                for _, lbl in ipairs(gui:GetDescendants()) do
                    if lbl:IsA("TextLabel") then
                        lbl.Text = targetName
                    end
                end
            end
        end
    end)
end

lp.CharacterAdded:Connect(function()
    task.wait(0.5)
    applyCustomName()
end)

task.spawn(function()
    while task.wait(1) do
        if renameEnabled and InputText ~= "" then
            applyCustomName()
        end
    end
end)

local function isWhaleFish(fishName)
    if type(fishName) ~= "string" then return false end
    local low = fishName:lower()
    return low:find("whale", 1, true) ~= nil or fishName:find("วาฬ", 1, true) ~= nil
end

local function wantFish(fishName)
    if whaleFarm then
        return isWhaleFish(fishName)
    end
    if #selectedEng == 0 then return true end
    for _, eng in ipairs(selectedEng) do
        if eng == "ALL" then return true end
        if eng == fishName then return true end
    end
    return false
end

local function getFishingLevel()
    local ok, v = pcall(function()
        local a = lp:GetAttribute("FishingLevel")
        if a then return a end
        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            local f = ls:FindFirstChild("FishingLevel") or ls:FindFirstChild("Fishing")
            if f then return f.Value end
        end
        local sl = lp:FindFirstChild("SkillLevels")
        if sl then
            local f = sl:FindFirstChild("fishing")
            if f then return f.Value end
        end
        return nil
    end)
    return (ok and v) or 1
end

local function hasRod(rodName)
    for _, parent in ipairs({lp:FindFirstChildOfClass("Backpack"), lp.Character}) do
        if not parent then continue end
        for _, item in ipairs(parent:GetChildren()) do
            if item.Name == rodName then
                return true
            end
        end
    end
    return false
end

local function hasAnyUsableRod()
    if selectedRod ~= "AUTO" then
        return hasRod(selectedRod)
    end
    for _, parent in ipairs({lp:FindFirstChildOfClass("Backpack"), lp.Character}) do
        if not parent then continue end
        for _, item in ipairs(parent:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower():find("rod") then
                return true
            end
        end
    end
    return false
end

local function isBaitItemName(name, targetBait)
    if targetBait and targetBait ~= "AUTO" and targetBait ~= "" then
        return name == targetBait
    end
    local lower = name:lower()
    return lower:find("wormtec") or lower:find("prawntec") or lower:find("squidtec") or lower:find("leviathanlure") or lower:find("bait")
end

local function getBaitCount(baitName)
    local foundAnyData = false
    local count = 0
    local checkSpecific = (baitName and baitName ~= "AUTO" and baitName ~= "")

    pcall(function()
        if checkSpecific then
            local attrVal = lp:GetAttribute(baitName) or lp:GetAttribute("Bait_" .. baitName)
            if type(attrVal) == "number" then
                foundAnyData = true
                count += attrVal
            end
        else
            for _, bName in ipairs(allBaitNames) do
                local attrVal = lp:GetAttribute(bName) or lp:GetAttribute("Bait_" .. bName)
                if type(attrVal) == "number" then
                    foundAnyData = true
                    count += attrVal
                end
            end
        end

        for k, v in pairs(lp:GetAttributes()) do
            local kl = tostring(k):lower()
            if type(v) == "number" and (kl:find("bait") or kl:find("worm") or kl:find("prawn") or kl:find("squid") or kl:find("lure")) then
                if not checkSpecific or tostring(k):find(baitName, 1, true) then
                    foundAnyData = true
                    if v > count then count = v end
                end
            end
        end

        local function checkContainer(container)
            if not container then return end
            for _, item in ipairs(container:GetDescendants()) do
                if isBaitItemName(item.Name, checkSpecific and baitName or nil) then
                    foundAnyData = true
                    local q = item:GetAttribute("Quantity") or item:GetAttribute("Amount") or item:GetAttribute("Count") or item:GetAttribute("Qty")
                    if type(q) == "number" then
                        count += q
                    else
                        local valObj = item:FindFirstChild("Quantity") or item:FindFirstChild("Amount") or item:FindFirstChild("Count") or item:FindFirstChild("Qty")
                        if valObj and typeof(valObj.Value) == "number" then
                            count += valObj.Value
                        elseif item:IsA("IntValue") or item:IsA("NumberValue") then
                            count += item.Value
                        elseif item:IsA("Tool") then
                            count += 1
                        end
                    end
                end
            end
        end

        checkContainer(lp:FindFirstChildOfClass("Backpack"))
        checkContainer(lp.Character)
        checkContainer(lp:FindFirstChild("Inventory"))
        checkContainer(lp:FindFirstChild("BaitInventory"))
        checkContainer(lp:FindFirstChild("Data"))
        checkContainer(lp:FindFirstChild("PlayerData"))
        checkContainer(lp:FindFirstChild("Stats"))

        local pgui = lp:FindFirstChild("PlayerGui")
        if pgui then
            for _, lbl in ipairs(pgui:GetDescendants()) do
                if lbl:IsA("TextLabel") and lbl.Visible and lbl.Text ~= "" then
                    local t = lbl.Text
                    local nStr = t:match("^[xX]%s*(%d+)$") or t:match("^(%d+)%s*[xX]$")
                    if nStr and lbl.Parent then
                        local pName = (lbl.Parent.Name .. " " .. (lbl.Parent.Parent and lbl.Parent.Parent.Name or "")):lower()
                        if pName:find("bait") or pName:find("worm") or pName:find("prawn") or pName:find("squid") or pName:find("lure") then
                            local num = tonumber(nStr)
                            if num and num > 0 then
                                foundAnyData = true
                                count = math.max(count, num)
                            end
                        end
                    end
                end
            end
        end
    end)

    if foundAnyData then
        return count
    end
    return farmBaitCount
end

local function getPurchaseCost(rodItem, baitItem, baitQty, needRod, needBait)
    local cost = 0
    if needRod then
        cost += (rodPrices[rodItem] or 0)
    end
    if needBait then
        cost += ((baitPrices[baitItem] or 0) * baitQty)
    end
    return cost > 0 and (cost + 500) or 0
end

local function withdrawAmount(amount)
    local amt = math.floor(tonumber(amount) or 0)
    if amt <= 0 then return end
    triggerPromptNear(nil, POS_BANK, 20)
    task.wait(0.3)
    pcall(function()
        BankAction:InvokeServer(XXNet.token(), "withdraw", amt)
    end)
    task.wait(0.5)
end

local function depositAllCash()
    triggerPromptNear(nil, POS_BANK, 20)
    task.wait(0.35)

    for _ = 1, 5 do
        local currentCash = math.floor(getCash())
        if currentCash <= 0 then break end

        local beforeCash = currentCash
        pcall(function()
            BankAction:InvokeServer(XXNet.token(), "deposit", currentCash)
        end)
        task.wait(0.75)

        local afterCash = math.floor(getCash())
        if afterCash <= 0 or afterCash >= beforeCash then
            break
        end
    end
end

local function getBest(tiers, level)
    for _, t in ipairs(tiers) do
        if level >= t.minLv then return t.item end
    end
    return tiers[#tiers].item
end

local function getBestSpot(level)
    local best = fishSpots[1]
    for _, s in ipairs(fishSpots) do
        if level >= s.minLv then best = s end
    end
    return best
end

local function humanDelay()
    return (math.random(150, 280) + math.random(50, 100)) / 1000
end

local function getDefaultCastVec()
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end

    if whaleFarm and (hrp.Position - POS_WHALE).Magnitude < 120 then
        return hrp.Position + (hrp.CFrame.LookVector * 28) - Vector3.new(0, 4, 0)
    end

    local closestSpot = nil
    local shortestDist = 150
    for _, spot in ipairs(fishSpots) do
        local dist = (hrp.Position - spot.pos).Magnitude
        if dist < shortestDist then
            shortestDist = dist
            closestSpot = spot
        end
    end

    if closestSpot then
        return closestSpot.castVec
    end
    return hrp.Position + (hrp.CFrame.LookVector * 25) - Vector3.new(0, 5, 0)
end

local function getRod()
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local backpack = lp:FindFirstChildOfClass("Backpack")

    if selectedRod ~= "AUTO" then
        if char then
            local target = char:FindFirstChild(selectedRod)
            if target and target:IsA("Tool") then
                lastRod = target
                return target
            end
        end
        if backpack and hum then
            local target = backpack:FindFirstChild(selectedRod)
            if target and target:IsA("Tool") then
                hum:EquipTool(target)
                task.wait(0.3)
                lastRod = target
                return target
            end
        end
    end

    if char then
        local abyss = char:FindFirstChild("FishingRodAbyss")
        if abyss and abyss:IsA("Tool") then
            lastRod = abyss
            return abyss
        end
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") and t.Name:lower():find("rod") then
                lastRod = t
                return t
            end
        end
    end

    if backpack and hum then
        local abyss = backpack:FindFirstChild("FishingRodAbyss")
        if abyss and abyss:IsA("Tool") then
            hum:EquipTool(abyss)
            task.wait(0.3)
            lastRod = abyss
            return abyss
        end
        for _, t in ipairs(backpack:GetChildren()) do
            if t:IsA("Tool") and t.Name:lower():find("rod") then
                hum:EquipTool(t)
                task.wait(0.3)
                lastRod = t
                return t
            end
        end
    end

    if lastRod and lastRod.Parent then
        return lastRod
    end
    return nil
end

local function stopFishingNow()
    autoFish = false
    busy = false
    casting = false
    if currentSid then
        local sidToClose = currentSid
        currentSid = nil
        local tok = safeToken()
        if tok then
            pcall(function()
                FishingAction:InvokeServer(tok, "finish", nil, false, sidToClose)
            end)
        end
    end
end

local function cast()
    if not isAnyFishingModeActive() or casting or busy then return end
    if autoFarm and selectedJob == "FISHING" and not whaleFarm and (farmCatchCount >= SELL_EVERY or getFishInventoryCount() >= SELL_EVERY) then
        stopFishingNow()
        return
    end
    if not lastVec then
        lastVec = getDefaultCastVec()
    end
    if not lastVec then return end

    local rod = getRod()
    if not rod then return end

    local tok = safeToken()
    if not tok then return end

    casting = true
    lastActivity = tick()

    local ok, r, msg = pcall(function()
        return FishingAction:InvokeServer(tok, "cast", rod, lastVec)
    end)

    if not ok or r == false then
        casting = false
        castFailCount += 1
        local errStr = tostring(r) .. " " .. tostring(msg)
        if errStr:lower():find("bait") or castFailCount >= 3 then
            outOfBaitFlag = true
            farmBaitCount = 0
            castFailCount = 0
            if autoFarm and not whaleFarm then
                stopFishingNow()
            end
        end
    else
        castFailCount = 0
    end
end

local function cancelFish(sid)
    local tok = safeToken()
    if tok then
        pcall(function()
            FishingAction:InvokeServer(tok, "finish", nil, false, sid)
        end)
    end
    currentSid = nil
    busy = false
    casting = false
    lastActivity = tick()
    task.wait(0.1)
    if isAnyFishingModeActive() then
        cast()
    end
end

local function buyItem(item, qty)
    local tok = safeToken()
    if not tok then return false end
    local ok, res = pcall(function()
        return ShopAction:InvokeServer(tok, "buy", item, qty)
    end)
    task.wait(0.5)
    return ok and res ~= false
end

local function sellFish()
    local tok = safeToken()
    if not tok then return end
    pcall(function()
        ShopAction:InvokeServer(tok, "sell_fish", "ALL")
    end)
    task.wait(1)
end

local function equipRod()
    local char = lp.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    task.wait(0.5)

    if selectedRod ~= "AUTO" then
        for _, parent in ipairs({lp:FindFirstChildOfClass("Backpack"), char}) do
            if not parent then continue end
            local target = parent:FindFirstChild(selectedRod)
            if target and target:IsA("Tool") then
                hum:EquipTool(target)
                task.wait(0.8)
                lastRod = target
                return
            end
        end
    end

    for _, parent in ipairs({lp:FindFirstChildOfClass("Backpack"), char}) do
        if not parent then continue end
        local abyss = parent:FindFirstChild("FishingRodAbyss")
        if abyss and abyss:IsA("Tool") then
            hum:EquipTool(abyss)
            task.wait(0.8)
            lastRod = abyss
            return
        end
    end
    for _, parent in ipairs({lp:FindFirstChildOfClass("Backpack"), char}) do
        if not parent then continue end
        for _, t in ipairs(parent:GetChildren()) do
            if t:IsA("Tool") and t.Name:lower():find("rod") then
                hum:EquipTool(t)
                task.wait(0.8)
                lastRod = t
                return
            end
        end
    end
end

local function sitThenTP(targetPos)
    pcall(function()
        local char = lp.Character or lp.CharacterAdded:Wait()
        local hrp = char:WaitForChild("HumanoidRootPart")
        local hum = char:WaitForChild("Humanoid")
        local animator = hum:WaitForChild("Animator")

        local oldWalk = hum.WalkSpeed
        local oldAutoRotate = hum.AutoRotate

        hum.Sit = true
        hum:ChangeState(Enum.HumanoidStateType.Seated)
        hum.WalkSpeed = 0
        hum.AutoRotate = false
        hum.UseJumpPower = true
        hum.JumpPower = 0

        local anim = Instance.new("Animation")
        anim.AnimationId = sitAnimId
        local track = animator:LoadAnimation(anim)
        track.Priority = Enum.AnimationPriority.Action4
        track:Play()

        hrp.Anchored = true
        task.wait(1.5)
        hrp.Anchored = false
        hrp.CFrame = CFrame.new(targetPos)

        track:Stop()
        hum.Sit = false
        hum.WalkSpeed = oldWalk
        hum.AutoRotate = oldAutoRotate
        hum.UseJumpPower = true
        hum.JumpPower = 50
    end)
end

local function ensureAtPos(targetPos, maxDist)
    local limit = maxDist or 25
    for _ = 1, 3 do
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and (hrp.Position - targetPos).Magnitude <= limit then
            return true
        end
        sitThenTP(targetPos)
        task.wait(0.8)
    end
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    return (hrp ~= nil and (hrp.Position - targetPos).Magnitude <= limit)
end

local function doSellOnly()
    if not ensureAtPos(POS_SELL, 25) then return end
    task.wait(0.5)
    local cashBeforeSell = getCash()
    sellFish()
    task.wait(1)

    local cashAfterSell = getCash()
    for _ = 1, 8 do
        if cashAfterSell > cashBeforeSell then break end
        task.wait(0.25)
        cashAfterSell = getCash()
    end

    farmCatchCount = 0
    local gained = math.max(0, cashAfterSell - cashBeforeSell)
    farmEarnedCash += gained
end

local function doSellAndDeposit()
    if not ensureAtPos(POS_SELL, 25) then return end
    task.wait(0.5)
    local cashBeforeSell = getCash()
    sellFish()
    task.wait(1)

    local cashAfterSell = getCash()
    for _ = 1, 8 do
        if cashAfterSell > cashBeforeSell then break end
        task.wait(0.25)
        cashAfterSell = getCash()
    end

    farmCatchCount = 0

    local gained = math.max(0, cashAfterSell - cashBeforeSell)
    farmEarnedCash += gained

    if cashAfterSell > 0 then
        if ensureAtPos(POS_BANK, 25) then
            task.wait(0.6)
            depositAllCash()
        end
    end
end

local function runCarWashFarm()
    stopFishingNow()
    sitThenTP(POS_WASH_APPLY)
    task.wait(1.2)
    applyCarWashJob()
    task.wait(1)
    if not autoFarm or selectedJob ~= "CARWASH" then return end

    sitThenTP(POS_WASH_WORK)
    task.wait(1.2)

    local lastCash = getCash()
    while autoFarm and selectedJob == "CARWASH" do
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and (hrp.Position - POS_WASH_WORK).Magnitude > 25 then
            sitThenTP(POS_WASH_WORK)
            task.wait(1)
        end

        sprayCarWash(true)
        task.wait(1.8)
        sprayCarWash(false)
        task.wait(0.4)

        if not autoFarm or selectedJob ~= "CARWASH" then break end

        sprayCarWash(true)
        task.wait(1.8)
        sprayCarWash(false)
        task.wait(0.8)

        local nowCash = getCash()
        if nowCash > lastCash then
            farmEarnedCash += (nowCash - lastCash)
        end
        lastCash = nowCash
    end
    sprayCarWash(false)
end

local function pickupBoxesUpTo(pickPos, maxToPick)
    local limit = math.max(1, maxToPick)
    local startCount = countBoxesCarried()
    local targetTotal = startCount + limit
    local failStreak = 0

    for _ = 1, (limit * 2 + 2) do
        if not autoFarm or selectedJob ~= "BOXSTOCK" then break end
        if countBoxesCarried() >= targetTotal then break end

        local before = countBoxesCarried()
        triggerPromptNear(nil, pickPos, 16)
        task.wait(0.55)
        local after = countBoxesCarried()

        if after > before then
            failStreak = 0
        else
            failStreak += 1
            if failStreak >= 2 then
                break
            end
        end
    end

    return math.max(0, countBoxesCarried() - startCount)
end

local function deliverAllCarriedBoxes()
    local safetyGuard = 0
    while autoFarm and selectedJob == "BOXSTOCK" and hasBoxInHandsOrBag() and safetyGuard < 10 do
        safetyGuard += 1
        local beforeBoxes = countBoxesCarried()

        local shelfInst, shelfPos = popNextShelfTarget()
        sitThenTP(shelfPos)
        task.wait(0.55)

        if not autoFarm or selectedJob ~= "BOXSTOCK" then break end

        equipBoxTool()
        task.wait(0.15)
        triggerPromptNear(shelfInst, shelfPos, 16)
        lastPlacedShelf = shelfInst

        local waited = 0
        while autoFarm and selectedJob == "BOXSTOCK" and waited < boxShelfWait do
            task.wait(0.25)
            waited += 0.25
            if countBoxesCarried() < beforeBoxes and waited >= 1.5 then
                break
            end
        end

        if countBoxesCarried() >= beforeBoxes then
            equipBoxTool()
            triggerPromptNear(shelfInst, shelfPos, 16)
            task.wait(1.5)
        end
    end
end

local function runBoxStockFarm()
    stopFishingNow()
    sprayCarWash(false)
    shelfTargetQueue = {}
    lastPlacedShelf = nil

    sitThenTP(POS_BOX_APPLY)
    task.wait(1.5)
    applyBoxStockJob()
    task.wait(1.2)
    if not autoFarm or selectedJob ~= "BOXSTOCK" then return end

    local lastCash = getCash()

    local preStockRemain, preOnCooldown = getX25StockStatus()
    if preOnCooldown or (preStockRemain ~= nil and preStockRemain <= 0) then
        x25BoxesTaken = MAX_X25_BOXES
    elseif preStockRemain ~= nil then
        x25BoxesTaken = math.max(0, MAX_X25_BOXES - preStockRemain)
    else
        x25BoxesTaken = 0
    end

    while autoFarm and selectedJob == "BOXSTOCK" and x25BoxesTaken < MAX_X25_BOXES do
        local stockRemain, isCooldown = getX25StockStatus()
        if isCooldown or (stockRemain ~= nil and stockRemain <= 0) then
            x25BoxesTaken = MAX_X25_BOXES
            break
        end

        local effectiveRemaining = stockRemain or (MAX_X25_BOXES - x25BoxesTaken)
        local maxCanCarry = getMaxCarryBoxes()
        local pickAmount = math.min(effectiveRemaining, maxCanCarry)
        if pickAmount <= 0 then
            x25BoxesTaken = MAX_X25_BOXES
            break
        end

        sitThenTP(POS_BOX_X25)
        task.wait(0.85)
        if not autoFarm or selectedJob ~= "BOXSTOCK" then break end

        local liveRemain, liveCooldown = getX25StockStatus()
        if liveCooldown or (liveRemain ~= nil and liveRemain <= 0) then
            x25BoxesTaken = MAX_X25_BOXES
            break
        end
        if liveRemain ~= nil then
            pickAmount = math.min(liveRemain, maxCanCarry)
        end

        local pickedNow = pickupBoxesUpTo(POS_BOX_X25, pickAmount)
        if pickedNow <= 0 and not hasBoxInHandsOrBag() then
            x25BoxesTaken = MAX_X25_BOXES
            break
        end

        x25BoxesTaken += pickedNow
        equipBoxTool()
        task.wait(0.25)

        deliverAllCarriedBoxes()

        local nowCash = getCash()
        if nowCash > lastCash then
            farmEarnedCash += (nowCash - lastCash)
        end
        lastCash = nowCash
    end

    while autoFarm and selectedJob == "BOXSTOCK" do
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and (hrp.Position - POS_BOX_PICK).Magnitude > 140 then
            sitThenTP(POS_BOX_APPLY)
            task.wait(1.2)
            applyBoxStockJob()
            task.wait(1)
        end

        local maxCanCarry = getMaxCarryBoxes()
        sitThenTP(POS_BOX_PICK)
        if not autoFarm or selectedJob ~= "BOXSTOCK" then break end
        task.wait(0.6)

        pickupBoxesUpTo(POS_BOX_PICK, maxCanCarry)
        equipBoxTool()
        task.wait(0.25)
        if not autoFarm or selectedJob ~= "BOXSTOCK" then break end

        deliverAllCarriedBoxes()

        local nowCash = getCash()
        if nowCash > lastCash then
            farmEarnedCash += (nowCash - lastCash)
        end
        lastCash = nowCash
    end
end

local function runDeliveryFarm()
    stopFishingNow()
    sprayCarWash(false)
    table.clear(deliveryCustomerQueue)

    local lastCash = getCash()

    sitThenTP(POS_DELIVERY_APPLY)
    task.wait(0.8)
    applyDeliveryJob()
    task.wait(0.5)
    requestDeliveryOrderRemote()
    task.wait(0.7)

    while autoFarm and selectedJob == "DELIVERY" and not whaleFarm do
        local custInst, custPos = findNextDeliveryCustomer()

        if not custPos then
            if not ensureAtPos(POS_DELIVERY_APPLY, 25) then
                task.wait(0.5)
                continue
            end
            applyDeliveryJob()
            task.wait(0.35)
            requestDeliveryOrderRemote()
            task.wait(0.75)
            custInst, custPos = findNextDeliveryCustomer()
        end

        if custPos then
            local deliverGuard = 0
            while autoFarm and selectedJob == "DELIVERY" and not whaleFarm and custPos and deliverGuard < 8 do
                deliverGuard += 1
                sitThenTP(custPos)
                task.wait(0.45)
                if not autoFarm or selectedJob ~= "DELIVERY" or whaleFarm then break end

                equipOrderToolIfAny()
                triggerPromptNear(custInst, custPos, 30)
                task.wait(0.75)

                local nowCash = getCash()
                if nowCash > lastCash then
                    farmEarnedCash += (nowCash - lastCash)
                    lastCash = nowCash
                end

                local nextInst, nextPos = findNextDeliveryCustomer()
                if nextPos and (nextPos - custPos).Magnitude > 6 then
                    custInst, custPos = nextInst, nextPos
                else
                    break
                end
            end
        else
            task.wait(0.5)
        end

        local endCash = getCash()
        if endCash > lastCash then
            farmEarnedCash += (endCash - lastCash)
            lastCash = endCash
        end
        task.wait(0.2)
    end
end

local function runFishingFarm()
    while autoFarm and selectedJob == "FISHING" and not whaleFarm do
        if getFishInventoryCount() >= SELL_EVERY then
            stopFishingNow()
            doSellAndDeposit()
            if not autoFarm or selectedJob ~= "FISHING" or whaleFarm then break end
        end

        local level = getFishingLevel()
        local spot = getBestSpot(level)
        local rodItem = (selectedRod ~= "AUTO") and selectedRod or getBest(rodTiers, level)
        local baitItem = (selectedBait ~= "AUTO") and selectedBait or (spot.bait or getBest(baitTiers, level))
        local baitQty = math.clamp(math.floor(tonumber(selectedBaitQty) or 50), 1, 300)

        local alreadyHasRod = hasAnyUsableRod()
        local existingBait = getBaitCount(selectedBait == "AUTO" and nil or baitItem)
        if existingBait > 0 then
            outOfBaitFlag = false
        end

        local needRod = not alreadyHasRod
        local needBait = (existingBait <= 0 and outOfBaitFlag) or (existingBait <= 0 and farmBaitCount <= 0)

        if needRod or needBait then
            stopFishingNow()
            local neededCost = getPurchaseCost(rodItem, baitItem, baitQty, needRod, needBait)
            local currentCash = getCash()

            if currentCash < neededCost then
                if ensureAtPos(POS_BANK, 25) then
                    task.wait(0.6)
                    withdrawAmount(neededCost - currentCash)
                end
            end

            if ensureAtPos(POS_SHOP, 25) then
                task.wait(0.8)
                local cashBeforeBuy = getCash()
                if needRod and not hasAnyUsableRod() then
                    buyItem(rodItem, 1)
                end
                if needBait and getBaitCount(selectedBait == "AUTO" and nil or baitItem) <= 0 then
                    local boughtOk = buyItem(baitItem, baitQty)
                    task.wait(0.4)
                    local cashAfterBuy = getCash()
                    local liveBaitAfter = getBaitCount(selectedBait == "AUTO" and nil or baitItem)
                    if boughtOk or cashAfterBuy < cashBeforeBuy or liveBaitAfter > 0 then
                        farmBaitCount = math.max(liveBaitAfter, baitQty)
                        outOfBaitFlag = false
                        castFailCount = 0
                    end
                end
            end
        else
            farmBaitCount = math.max(existingBait, farmBaitCount)
        end

        if not autoFarm or selectedJob ~= "FISHING" or whaleFarm then break end

        farmCatchCount = getFishInventoryCount()
        if farmCatchCount >= SELL_EVERY then
            doSellAndDeposit()
            continue
        end

        equipRod()
        task.wait(0.4)

        if not ensureAtPos(spot.pos, 30) then
            task.wait(1)
            continue
        end
        task.wait(0.8)

        lastVec = spot.castVec
        lastRod = getRod()

        autoFish = true
        busy = false
        casting = false
        castFailCount = 0
        outOfBaitFlag = false
        lastActivity = tick()
        task.spawn(cast)

        while autoFarm and selectedJob == "FISHING" and not whaleFarm and not outOfBaitFlag and farmBaitCount > 0 and farmCatchCount < SELL_EVERY and getFishInventoryCount() < SELL_EVERY do
            local activeBaitItem = (selectedBait ~= "AUTO") and selectedBait or nil
            local liveBait = getBaitCount(activeBaitItem)
            if liveBait <= 0 and farmBaitCount <= 0 then
                outOfBaitFlag = true
                farmBaitCount = 0
                break
            end
            task.wait(0.25)
        end

        if not autoFarm or selectedJob ~= "FISHING" or whaleFarm then break end

        stopFishingNow()
        task.wait(0.5)

        if farmCatchCount >= SELL_EVERY or getFishInventoryCount() >= SELL_EVERY then
            doSellAndDeposit()
        end
    end
end

local function ensureDeepSquidStock(minNeeded)
    local targetBuy = math.clamp(math.floor(tonumber(selectedBaitQty) or 50), 1, 300)
    local needTarget = minNeeded or math.min(25, targetBuy)
    local currentSquid = getBaitCount("Squidtec")
    if currentSquid >= needTarget then
        farmBaitCount = math.max(farmBaitCount, currentSquid)
        outOfBaitFlag = false
        return true
    end

    local needMoney = (baitPrices["Squidtec"] or 100) * targetBuy + 1000
    if getCash() < needMoney then
        if ensureAtPos(POS_BANK, 25) then
            task.wait(0.6)
            withdrawAmount(math.max(0, needMoney - getCash()))
        end
    end

    if not ensureAtPos(POS_SHOP, 25) then
        return false
    end
    task.wait(0.8)

    local beforeSquid = getBaitCount("Squidtec")
    local beforeCash = getCash()
    buyItem("Squidtec", targetBuy)
    task.wait(0.35)
    local afterSquid = getBaitCount("Squidtec")
    local afterCash = getCash()
    if afterSquid > beforeSquid then
        farmBaitCount = afterSquid
    elseif afterCash < beforeCash then
        farmBaitCount += targetBuy
    end

    outOfBaitFlag = false
    castFailCount = 0
    return true
end

local function runWhaleFarm()
    if whaleRunning then return end
    whaleRunning = true

    pcall(function()
        while whaleFarm do
            if not ensureDeepSquidStock(25) then
                task.wait(1)
                continue
            end
            if not whaleFarm then break end

            if not hasAnyUsableRod() then
                if ensureAtPos(POS_SHOP, 25) then
                    task.wait(0.6)
                    buyItem("FishingRodRegular", 1)
                end
            end

            equipRod()
            task.wait(0.4)

            if not ensureAtPos(POS_WHALE, 25) then
                task.wait(1)
                continue
            end
            task.wait(0.8)

            local char = lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local originPos = hrp and hrp.Position or POS_WHALE
            lastVec = originPos + ((hrp and hrp.CFrame.LookVector or Vector3.new(0, 0, 1)) * 28) - Vector3.new(0, 4, 0)
            lastRod = getRod()

            autoFish = true
            busy = false
            casting = false
            castFailCount = 0
            lastActivity = tick()
            task.spawn(cast)

            local caughtWhaleThisCycle = false
            while whaleFarm do
                local currentBaitNow = getBaitCount("Squidtec")
                if currentBaitNow <= 0 and farmBaitCount <= 0 then
                    outOfBaitFlag = true
                    break
                end

                local fishNow = getFishInventoryCount()
                if fishNow > 0 then
                    caughtWhaleThisCycle = true
                    break
                end

                local cNow = lp.Character
                local hNow = cNow and cNow:FindFirstChild("HumanoidRootPart")
                if hNow and (hNow.Position - POS_WHALE).Magnitude > 40 then
                    if not ensureAtPos(POS_WHALE, 25) then break end
                    busy = false
                    casting = false
                    lastActivity = tick()
                    task.spawn(cast)
                end
                task.wait(0.25)
            end

            stopFishingNow()
            if not whaleFarm then break end

            if caughtWhaleThisCycle or getFishInventoryCount() > 0 then
                doSellOnly()
            end
            task.wait(0.3)
        end
    end)

    stopFishingNow()
    whaleRunning = false
end

local function runFarm()
    if farmRunning then return end
    farmRunning = true

    pcall(function()
        while autoFarm and not whaleFarm do
            if selectedJob == "CARWASH" then
                runCarWashFarm()
            elseif selectedJob == "BOXSTOCK" then
                runBoxStockFarm()
            elseif selectedJob == "DELIVERY" then
                runDeliveryFarm()
            else
                runFishingFarm()
            end
            task.wait(0.2)
        end
    end)

    stopFishingNow()
    sprayCarWash(false)
    farmRunning = false
end

local function findNextSnowTarget()
    local bestObj = nil
    local bestDist = math.huge
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local refPos = hrp and hrp.Position or Vector3.zero

    pcall(function()
        for _, obj in ipairs(workspace:GetDescendants()) do
            if clickedSnowCache[obj] then continue end
            local n = obj.Name:lower()
            if n:find("snow") then
                if obj:IsA("ProximityPrompt") and obj.Enabled then
                    local p = getInstancePos(obj.Parent)
                    local d = p and (p - refPos).Magnitude or 0
                    if d < bestDist then
                        bestDist = d
                        bestObj = obj
                    end
                elseif obj:IsA("ClickDetector") then
                    local p = getInstancePos(obj.Parent)
                    local d = p and (p - refPos).Magnitude or 0
                    if d < bestDist then
                        bestDist = d
                        bestObj = obj
                    end
                elseif obj:IsA("BasePart") or obj:IsA("Model") then
                    local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                    local click = obj:FindFirstChildWhichIsA("ClickDetector", true)
                    if (prompt and prompt.Enabled) or click then
                        local p = getInstancePos(obj)
                        local d = p and (p - refPos).Magnitude or 0
                        if d < bestDist then
                            bestDist = d
                            bestObj = prompt or click or obj
                        end
                    end
                end
            end
        end

        if not bestObj then
            table.clear(clickedSnowCache)
            for _, obj in ipairs(workspace:GetDescendants()) do
                local n = obj.Name:lower()
                if n:find("snow") then
                    if obj:IsA("ProximityPrompt") and obj.Enabled then
                        bestObj = obj
                        break
                    elseif obj:IsA("ClickDetector") then
                        bestObj = obj
                        break
                    elseif obj:IsA("BasePart") or obj:IsA("Model") then
                        local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                        local click = obj:FindFirstChildWhichIsA("ClickDetector", true)
                        if (prompt and prompt.Enabled) or click then
                            bestObj = prompt or click
                            break
                        end
                    end
                end
            end
        end
    end)

    return bestObj
end

local function pressSnowTarget(target)
    if not target then return false end
    local okPress = false

    pcall(function()
        if target:IsA("ProximityPrompt") and target.Enabled then
            local pPos = getInstancePos(target.Parent)
            local char = lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if pPos and hrp and (hrp.Position - pPos).Magnitude > (target.MaxActivationDistance or 12) then
                sitThenTP(pPos)
                task.wait(0.35)
            end
            if fireproximityprompt then
                fireproximityprompt(target)
            else
                target:InputHoldBegin()
                task.wait((target.HoldDuration or 0) + 0.08)
                target:InputHoldEnd()
            end
            okPress = true
        elseif target:IsA("ClickDetector") then
            local pPos = getInstancePos(target.Parent)
            local char = lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if pPos and hrp and (hrp.Position - pPos).Magnitude > (target.MaxActivationDistance or 32) then
                sitThenTP(pPos)
                task.wait(0.35)
            end
            if fireclickdetector then
                fireclickdetector(target)
            end
            okPress = true
        elseif target:IsA("GuiButton") and target.Visible then
            firesignal(target.MouseButton1Click)
            okPress = true
        end
    end)

    clickedSnowCache[target] = tick()
    return okPress
end

local function runAutoSnow()
    if snowRunning then return end
    snowRunning = true

    pcall(function()
        while autoSnow do
            local target = findNextSnowTarget()
            if target then
                pressSnowTarget(target)
                task.wait(0.25)
            else
                local pgui = lp:FindFirstChild("PlayerGui")
                local pressedGui = false
                if pgui then
                    for _, btn in ipairs(pgui:GetDescendants()) do
                        if not autoSnow then break end
                        if btn:IsA("TextButton") or btn:IsA("ImageButton") then
                            local txt = (btn:IsA("TextButton") and btn.Text or "") .. " " .. btn.Name
                            if txt:lower():find("snow") and btn.Visible then
                                pcall(function()
                                    if firesignal then
                                        firesignal(btn.MouseButton1Click)
                                    end
                                end)
                                pressedGui = true
                                task.wait(0.2)
                            end
                        end
                    end
                end
                if not pressedGui then
                    task.wait(0.5)
                end
            end
        end
    end)

    snowRunning = false
end

if hookmetamethod and getnamecallmethod then
    pcall(function()
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            if checkcaller and checkcaller() then
                return oldNamecall(self, ...)
            end
            local method = getnamecallmethod()
            if method == "InvokeServer" and self == FishingAction then
                local args = {...}
                if args[2] == "cast" and typeof(args[4]) == "Vector3" then
                    lastVec = args[4]
                    lastRod = args[3]
                end
            end
            return oldNamecall(self, ...)
        end)
    end)
end

FishingEvent.OnClientEvent:Connect(function(action, sid, fishName, rounds)
    if sid then
        currentSid = sid
    end
    if not isAnyFishingModeActive() then return end
    lastActivity = tick()

    if action == "bite" or action == "Bite" then
        if busy then return end
        if autoFarm and selectedJob == "FISHING" and not whaleFarm and (farmCatchCount >= SELL_EVERY or getFishInventoryCount() >= SELL_EVERY) then
            stopFishingNow()
            return
        end
        castFailCount = 0

        if not wantFish(fishName) then
            task.spawn(function() cancelFish(sid) end)
            return
        end

        casting = false
        busy = true
        local activeSid = sid or currentSid
        local totalRounds = math.max(1, tonumber(rounds) or 1)

        task.spawn(function()
            for i = 1, totalRounds do
                if not isAnyFishingModeActive() then
                    busy = false
                    return
                end
                task.wait(humanDelay())
                local tok = safeToken()
                if tok then
                    pcall(function()
                        FishingAction:InvokeServer(tok, "reel_step", nil, i)
                    end)
                end
                lastActivity = tick()
            end
            if not isAnyFishingModeActive() then
                busy = false
                return
            end
            task.wait(humanDelay())
            lastActivity = tick()
            local tok = safeToken()
            local okFinish, resFinish = false, false
            if tok then
                okFinish, resFinish = pcall(function()
                    return FishingAction:InvokeServer(tok, "finish", nil, true, activeSid)
                end)
                if not okFinish or resFinish == false then
                    task.wait(0.25)
                    okFinish, resFinish = pcall(function()
                        return FishingAction:InvokeServer(tok, "finish", nil, true, activeSid)
                    end)
                end
            end
            currentSid = nil
            lastActivity = tick()

            if okFinish and resFinish ~= false then
                farmCatchCount += 1
                farmBaitCount = math.max(0, farmBaitCount - 1)
            end

            if whaleFarm then
                busy = false
                casting = false
                lastActivity = tick()
                if not isWhaleFish(fishName) then
                    task.wait(0.25)
                    cast()
                end
                return
            end

            local totalFishNow = getFishInventoryCount()
            if farmBaitCount <= 0 or farmCatchCount >= SELL_EVERY or totalFishNow >= SELL_EVERY then
                if farmBaitCount <= 0 then
                    outOfBaitFlag = true
                end
                stopFishingNow()
                return
            end

            task.wait(math.random(10, 16) / 10)
            busy = false
            casting = false
            lastActivity = tick()
            cast()
        end)

    elseif action == "Idle" or action == "idle" then
        if not busy then
            currentSid = nil
            casting = false
            lastActivity = tick()
        end
    elseif type(action) == "string" and action:lower():find("bait") then
        outOfBaitFlag = true
        farmBaitCount = 0
        if autoFarm and not whaleFarm then
            stopFishingNow()
        end
    end
end)

if JobEvent then
    JobEvent.OnClientEvent:Connect(function(action, targetObj, extraObj)
        if action == "direct_to_shelf" and typeof(targetObj) == "Instance" then
            table.insert(shelfTargetQueue, targetObj)
        elseif action == "shelf_start" and type(targetObj) == "number" then
            boxShelfWait = targetObj + 0.5
        elseif type(action) == "string" and (action:lower():find("deliver") or action:lower():find("customer") or action:lower():find("order")) then
            enqueueDeliveryTarget(targetObj)
            enqueueDeliveryTarget(extraObj)
        end
    end)
end

if BaysideJobAction and BaysideJobAction:IsA("RemoteEvent") then
    BaysideJobAction.OnClientEvent:Connect(function(action, targetObj, extraObj)
        enqueueDeliveryTarget(action)
        enqueueDeliveryTarget(targetObj)
        enqueueDeliveryTarget(extraObj)
    end)
end

task.spawn(function()
    while task.wait(0.5) do
        if isAnyFishingModeActive() and not busy and not casting then
            pcall(cast)
        end
    end
end)

task.spawn(function()
    while task.wait(2) do
        if not isAnyFishingModeActive() or busy then continue end
        if tick() - lastActivity > 10 then
            casting = false
            lastActivity = tick()
            pcall(cast)
        end
    end
end)

task.spawn(function()
    while task.wait(math.random(45, 75)) do
        if not afkMode then continue end
        triggerAntiAfkPulse()
        if not autoFarm and not whaleFarm and not autoFish then
            pcall(function()
                local char = lp.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if root and hum then
                    local orig = root.CFrame
                    hum:Move(Vector3.new(1, 0, 0))
                    task.wait(0.25)
                    hum:Move(Vector3.new(0, 0, 0))
                    root.CFrame = orig
                end
            end)
        end
    end
end)

pcall(function()
    for _, parent in ipairs({CoreGui, lp:FindFirstChild("PlayerGui")}) do
        if parent then
            for _, gui in ipairs(parent:GetChildren()) do
                if gui:IsA("ScreenGui") and (gui.Name:find("RanxHub") or gui.Name:find("SR HUB") or gui.Name:find("HACK X") or gui.Name == "WindUI_Toggle") then
                    gui:Destroy()
                end
            end
        end
    end
end)

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Window = WindUI:CreateWindow({
    Title = "HACK X | Premium FARM[Arabspin] ",
    Folder = "HUB",
    Size = UDim2.fromOffset(700, 540),
    Transparent = true,
    Resizable = true
})

Window:EditOpenButton({
    Enabled = false
})

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WindUI_Toggle"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = CoreGui

local ToggleBtn = Instance.new("ImageButton")
ToggleBtn.Parent = ScreenGui
ToggleBtn.Size = UDim2.fromOffset(40, 40)
ToggleBtn.Position = UDim2.new(0.5, -20, 0, 10)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
ToggleBtn.BackgroundTransparency = 0
ToggleBtn.Image = "rbxassetid://105362748275485"
ToggleBtn.Active = true
ToggleBtn.Draggable = true
ToggleBtn.AutoButtonColor = false

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 10)
Corner.Parent = ToggleBtn

ToggleBtn.MouseButton1Click:Connect(function()
    ToggleBtn:TweenSize(
        UDim2.fromOffset(44, 44),
        Enum.EasingDirection.Out,
        Enum.EasingStyle.Quad,
        0.12,
        true,
        function()
            ToggleBtn:TweenSize(
                UDim2.fromOffset(40, 40),
                Enum.EasingDirection.Out,
                Enum.EasingStyle.Quad,
                0.12,
                true
            )
        end
    )
    Window:Toggle()
end)

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.T then
        Window:Toggle()
    end
end)

local StatusTab   = Window:Tab({ Title = "ข้อมูลภาพรวม", Icon = "bar-chart-2" })
local FishTab     = Window:Tab({ Title = "ระบบประมง", Icon = "anchor" })
local FarmTab     = Window:Tab({ Title = "ฟาร์มอัตโนมัติ", Icon = "coins" })
local EventTab    = Window:Tab({ Title = "อีเวนต์พิเศษ", Icon = "snowflake" })
local ShopTab     = Window:Tab({ Title = "สุ่มกล่องรถ", Icon = "car" })
local TPTab       = Window:Tab({ Title = "เคลื่อนย้ายด่วน", Icon = "map-pin" })
local SettingsTab = Window:Tab({ Title = "ปรับแต่งระบบ", Icon = "settings" })

local RuntimeInfo = StatusTab:Button({
    Title = "ระยะเวลาเปิดใช้งาน",
    Desc = "0 นาที"
})

local HandBalance = StatusTab:Button({
    Title = "ยอดเงินสดในกระเป๋า",
    Desc = "$0"
})

local BankBalance = StatusTab:Button({
    Title = "ยอดเงินฝากธนาคาร",
    Desc = "$0"
})

local FarmProfitInfo = StatusTab:Button({
    Title = "กำไรสะสมจากการฟาร์ม",
    Desc = "$0"
})

StatusTab:Button({
    Title = "ล้างตัวเลขกำไรสะสมเป็นศูนย์",
    Desc = "รีเซ็ตสถิติยอดเงินที่ฟาร์มได้ในรอบนี้",
    Callback = function()
        farmEarnedCash = 0
    end
})

task.spawn(function()
    while task.wait(1) do
        if not ScreenGui or not ScreenGui.Parent then break end
        local elapsedMinutes = math.floor((tick() - scriptStartTime) / 60)
        pcall(function()
            RuntimeInfo:SetDesc(tostring(elapsedMinutes) .. " นาที")
            HandBalance:SetDesc("$" .. formatCommas(getCash()))
            BankBalance:SetDesc("$" .. formatCommas(getBankCash()))
            FarmProfitInfo:SetDesc("$" .. formatCommas(farmEarnedCash))
        end)
    end
end)

FishTab:Toggle({
    Title = "เปิดบอทตกปลาออโต้",
    Default = false,
    Callback = function(v)
        if autoFarm or whaleFarm then return end
        autoFish = v
        busy = false
        casting = false
        if v then
            task.spawn(cast)
        else
            stopFishingNow()
        end
    end
})

FishTab:Toggle({
    Title = "เปิดโหมดกันหลุดเวลาไม่อยู่หน้าจอ",
    Default = true,
    Callback = function(v)
        afkMode = v
        if v then
            triggerAntiAfkPulse()
        end
    end
})

FishTab:Dropdown({
    Title = "คัดกรองชนิดปลาเป้าหมาย",
    Values = {
        "ตกปลาทุกชนิด", "ปลากระโทงร่ม", "ปลากระโทงแทง", "ปลาทูน่าครีบน้ำเงิน",
        "ปลาซีลาแคนท์โบราณ", "ปลาอีโต้มอญ", "ปลาไพค์แดนเหนือ", "ปลาเพิร์ชลาย",
        "ปลาแซลมอนแดง", "ปลาแบสปากกว้าง", "ปลาฉลามขาว", "ปลาตกเบ็ดน้ำลึก",
        "ปลาปักเป้าหนาม", "ปลาพญานาคออร์ฟิช", "ปลาวาฬยักษ์", "ฉลามเมกาโลดอน", "อสูรคราเคน",
        "ปลาผีเสื้อดวงดาว", "ปลาไพค์วิญญาณ", "ปลาคาร์ปอักขระรูน",
        "คางคกม่วงต้องสาป", "ปลาคาร์ปจักรพรรดิ", "ปลาม่านหัวใจ",
    },
    Multi = true,
    Default = {},
    Callback = function(v)
        selectedEng = {}
        if type(v) == "table" then
            for k, val in pairs(v) do
                if type(k) == "string" and val == true then
                    local eng = fishMap[k]
                    if eng then table.insert(selectedEng, eng) end
                elseif type(k) == "number" and type(val) == "string" then
                    local eng = fishMap[val]
                    if eng then table.insert(selectedEng, eng) end
                end
            end
        end
    end
})

FarmTab:Dropdown({
    Title = "สายอาชีพที่ต้องการรันบอท",
    Values = {
        "งานตกปลาหาเงิน",
        "งานคาร์แคร์ล้างรถ",
        "งานเติมของขึ้นเชลฟ์",
        "งานไรเดอร์ส่งอาหาร",
    },
    Multi = false,
    Default = "งานตกปลาหาเงิน",
    Callback = function(v)
        local picked = extractSingleDropdownValue(v)
        if picked and jobSelectMap[picked] then
            selectedJob = jobSelectMap[picked]
        else
            selectedJob = "FISHING"
        end
    end
})

FarmTab:Toggle({
    Title = "เดินเครื่องฟาร์มตามสายอาชีพที่เลือก",
    Default = false,
    Callback = function(v)
        autoFarm = v
        if v then
            whaleFarm = false
            outOfBaitFlag = false
            castFailCount = 0
            task.spawn(runFarm)
        else
            stopFishingNow()
            sprayCarWash(false)
        end
    end
})

FarmTab:Toggle({
    Title = "ล่าปลาวาฬน้ำลึกครบวงจร",
    Default = false,
    Callback = function(v)
        whaleFarm = v
        if v then
            autoFarm = false
            autoFish = false
            sprayCarWash(false)
            busy = false
            casting = false
            outOfBaitFlag = false
            castFailCount = 0
            task.spawn(runWhaleFarm)
        else
            stopFishingNow()
        end
    end
})

FarmTab:Dropdown({
    Title = "รุ่นเบ็ดตกปลาที่ใช้ฟาร์ม",
    Values = {
        "จัดเบ็ดอัตโนมัติตามเลเวล",
        "เบ็ดเริ่มต้น (Regular)",
        "เบ็ดมือโปร (Pro)",
        "เบ็ดระดับสูง (Advanced)",
        "เบ็ดสุดยอด (Ultimate)",
        "เบ็ดก้นสมุทร (Abyss)",
    },
    Multi = false,
    Default = "จัดเบ็ดอัตโนมัติตามเลเวล",
    Callback = function(v)
        local picked = extractSingleDropdownValue(v)
        if picked and rodSelectMap[picked] then
            selectedRod = rodSelectMap[picked]
        else
            selectedRod = "AUTO"
        end
    end
})

FarmTab:Dropdown({
    Title = "ชนิดเหยื่อตกปลาที่ใช้ฟาร์ม",
    Values = {
        "จัดเหยื่ออัตโนมัติตามเลเวล",
        "ไส้เดือนแดง (Red Worm)",
        "ไส้เดือนยักษ์ (Crawler)",
        "ไส้เดือนทองคำ (Golden Worm)",
        "กุ้งฝอยทะเล (Sea Shrimp)",
        "กุ้งลายเสือ (Tiger Prawn)",
        "กุ้งมังกร (King Prawn)",
        "หมึกยักษ์น้ำลึก (Deep Squid)",
        "เหยื่อล่อคราเคน (Kraken Lure)",
    },
    Multi = false,
    Default = "จัดเหยื่ออัตโนมัติตามเลเวล",
    Callback = function(v)
        local picked = extractSingleDropdownValue(v)
        if picked and baitSelectMap[picked] then
            selectedBait = baitSelectMap[picked]
        else
            selectedBait = "AUTO"
        end
    end
})

FarmTab:Slider({
    Title = "โควตาซื้อเหยื่อต่อรอบ (ชิ้น)",
    Step = 1,
    Value = {
        Min = 1,
        Max = 300,
        Default = 50
    },
    Callback = function(v)
        selectedBaitQty = math.clamp(math.floor(tonumber(v) or 50), 1, 300)
    end
})

EventTab:Toggle({
    Title = "ตามเก็บกองหิมะอีเวนต์อัตโนมัติ",
    Default = false,
    Callback = function(v)
        autoSnow = v
        if v then
            table.clear(clickedSnowCache)
            task.spawn(runAutoSnow)
        end
    end
})

EventTab:Button({
    Title = "รีเซ็ตคิวพิกัดหิมะที่เคยเก็บ",
    Desc = "ล้างรายการพิกัดกองหิมะที่เก็บไปแล้วเพื่อวนเก็บใหม่",
    Callback = function()
        table.clear(clickedSnowCache)
    end
})

ShopTab:Dropdown({
    Title = "ระดับกล่องสุ่มยานพาหนะ",
    Values = {
        "กล่องสุ่มพื้นฐาน (Basic)",
        "กล่องสุ่มหายาก (Rare)",
        "กล่องสุ่มระดับสูง (Elite)",
        "กล่องสุ่มโอเมก้า (Omega)",
    },
    Multi = false,
    Default = "กล่องสุ่มพื้นฐาน (Basic)",
    Callback = function(v)
        local picked = extractSingleDropdownValue(v)
        if picked and caseSelectMap[picked] then
            selectedCase = caseSelectMap[picked]
        elseif picked and picked ~= "" then
            selectedCase = picked
        end
    end
})

ShopTab:Button({
    Title = "กดสุ่มเปิดกล่องรถทันที",
    Desc = "เปิดกล่องสุ่มยานพาหนะตามระดับที่เลือกไว้",
    Callback = function()
        task.spawn(function()
            openCarCase(selectedCase)
        end)
    end
})

local GunShopCrates = workspace:WaitForChild("Map"):WaitForChild("Tiles"):WaitForChild("GunShopTile"):WaitForChild("PatriotWeapons"):WaitForChild("Interior"):WaitForChild("Crates")

local CrateList = {
    ["[Weapon] Basic ($55)"] = { crate = "Weapon Crate", tier = "Basic" },
    ["[Weapon] Advance ($110)"] = { crate = "Weapon Crate", tier = "Advance" },
    ["[Weapon] Superior ($590)"] = { crate = "Weapon Crate", tier = "Superior" },
    ["[Weapon] Elite ($4,550)"] = { crate = "Weapon Crate", tier = "Elite" },
    ["[Weapon] Legendary ($23,800)"] = { crate = "Weapon Crate", tier = "Legendary" },
    
    ["[Ammo] Pistol ($720)"] = { crate = "Ammo Crate", tier = "Pistol" },
    ["[Ammo] Rifle ($1,600)"] = { crate = "Ammo Crate", tier = "Rifle" },
    ["[Ammo] Shotgun ($1,850)"] = { crate = "Ammo Crate", tier = "Shotgun" },
    ["[Ammo] Special ($3,600)"] = { crate = "Ammo Crate", tier = "Special" },
    
    ["[Gunsmith] Grips & Mags 1"] = { crate = "Gunsmith Crate", tier = "Grips and Mags 1" },
    ["[Gunsmith] Sights 1"] = { crate = "Gunsmith Crate", tier = "Sights 1" },
    ["[Gunsmith] Barrel & Underbarrel ($20,500)"] = { crate = "Gunsmith Crate", tier = "Barrel and Underbarrel" },
    ["[Gunsmith] Wraps I ($9,650)"] = { crate = "Gunsmith Crate", tier = "Wraps 1" },
    ["[Gunsmith] Wraps II ($44,800)"] = { crate = "Gunsmith Crate", tier = "Wraps 2" },
}

local SelectedCrateName = "[Weapon] Basic ($55)"

local DropdownValues = {}
for name, _ in pairs(CrateList) do
    table.insert(DropdownValues, name)
end
table.sort(DropdownValues)

CrateTab:Dropdown({
    Title = "เลือกกล่องที่จะสุ่ม",
    Values = DropdownValues,
    Value = SelectedCrateName,
    Callback = function(option)
        SelectedCrateName = option
    end
})

CrateTab:Button({
    Title = "สุ่มกล่องที่เลือก (1 ครั้ง)",
    Callback = function()
        local data = CrateList[SelectedCrateName]
        if data then
            local targetCrate = GunShopCrates:FindFirstChild(data.crate)
            if targetCrate then
                CrateRemote:FireServer(XXNet.token(), "open", targetCrate, data.tier)
            end
        end
    end
})

local selectedTargetPlayer = ""

local function getOtherPlayerNames()
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp then
            table.insert(list, plr.Name)
        end
    end
    table.sort(list)
    if #list == 0 then
        table.insert(list, "ไม่มีผู้เล่นอื่นในเซิร์ฟ")
    end
    return list
end

local initialPlayerList = getOtherPlayerNames()
selectedTargetPlayer = initialPlayerList[1]

local PlayerSelectDropdown = TPTab:Dropdown({
    Title = "เลือกผู้เล่นเป้าหมาย",
    Values = initialPlayerList,
    Multi = false,
    Default = selectedTargetPlayer,
    Callback = function(v)
        local picked = extractSingleDropdownValue(v)
        if picked then
            selectedTargetPlayer = picked
        end
    end
})

local function refreshPlayerSelectDropdown()
    local updated = getOtherPlayerNames()
    if not table.find(updated, selectedTargetPlayer) then
        selectedTargetPlayer = updated[1]
    end
    pcall(function()
        if PlayerSelectDropdown.Refresh then
            PlayerSelectDropdown:Refresh(updated)
        elseif PlayerSelectDropdown.SetValues then
            PlayerSelectDropdown:SetValues(updated)
        end
    end)
end

Players.PlayerAdded:Connect(refreshPlayerSelectDropdown)
Players.PlayerRemoving:Connect(function()
    task.wait(0.1)
    refreshPlayerSelectDropdown()
end)

TPTab:Button({
    Title = "วาร์ปไปหาผู้เล่นที่เลือก",
    Callback = function()
        if selectedTargetPlayer == "" or selectedTargetPlayer == "ไม่มีผู้เล่นอื่นในเซิร์ฟ" then
            return
        end
        local targetPlr = Players:FindFirstChild(selectedTargetPlayer)
        local targetChar = targetPlr and targetPlr.Character
        local targetHRP = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        if targetHRP then
            local destPos = (targetHRP.CFrame * CFrame.new(0, 0, 3)).Position
            task.spawn(sitThenTP, destPos)
        end
    end
})

TPTab:Button({
    Title = "ไปยังธนาคารกลาง",
    Desc = "วาร์ปไปที่จุดฝาก-ถอนเงินธนาคาร",
    Callback = function() task.spawn(sitThenTP, POS_BANK) end
})

TPTab:Button({
    Title = "ไปยังร้านขายอุปกรณ์ตกปลา",
    Desc = "วาร์ปไปที่ร้านซื้อเบ็ดและเหยื่อตกปลา",
    Callback = function() task.spawn(sitThenTP, POS_SHOP) end
})

TPTab:Button({
    Title = "ไปยังจุดรับซื้อปลา",
    Desc = "วาร์ปไปที่จุดขายปลาทั้งหมด",
    Callback = function() task.spawn(sitThenTP, POS_SELL) end
})

TPTab:Button({
    Title = "ไปยังน่านน้ำล่าปลาวาฬ",
    Desc = "วาร์ปไปยังจุดตกปลาวาฬน้ำลึก",
    Callback = function() task.spawn(sitThenTP, POS_WHALE) end
})

TPTab:Button({
    Title = "ไปยังจุดรับออเดอร์ร้านแวกโดนัลด์",
    Desc = "วาร์ปไปยังจุดรับงานไรเดอร์ส่งอาหาร",
    Callback = function() task.spawn(sitThenTP, POS_DELIVERY_APPLY) end
})

TPTab:Button({
    Title = "ไปยังจุดสมัครงานคาร์แคร์",
    Desc = "วาร์ปไปรับงานล้างรถที่คาร์แคร์",
    Callback = function() task.spawn(sitThenTP, POS_WASH_APPLY) end
})

TPTab:Button({
    Title = "ไปยังซองฉีดน้ำล้างรถ",
    Desc = "วาร์ปเข้าซองฉีดน้ำทำความสะอาดรถ",
    Callback = function() task.spawn(sitThenTP, POS_WASH_WORK) end
})

TPTab:Button({
    Title = "ไปยังจุดสมัครงานร้านควิก 11",
    Desc = "วาร์ปไปสมัครงานเติมของร้านสะดวกซื้อ",
    Callback = function() task.spawn(sitThenTP, POS_BOX_APPLY) end
})

TPTab:Button({
    Title = "ไปยังจุดเบิกกล่องโบนัส x25",
    Desc = "วาร์ปไปหยิบกล่องสินค้าพิเศษ x25",
    Callback = function() task.spawn(sitThenTP, POS_BOX_X25) end
})

TPTab:Button({
    Title = "ไปยังกองเบิกสินค้าหลังร้าน",
    Desc = "วาร์ปไปจุดเบิกกล่องสินค้าทั่วไป",
    Callback = function() task.spawn(sitThenTP, POS_BOX_PICK) end
})

TPTab:Button({
    Title = "ไปยังจุดจัดเรียงสินค้าขึ้นชั้น",
    Desc = "วาร์ปไปหน้าชั้นวางสินค้าในร้าน",
    Callback = function() task.spawn(sitThenTP, POS_BOX_SHELF) end
})

TPTab:Button({
    Title = "หมายตกปลา บึงลิลพอนด์ (เลเวล 1)",
    Desc = "วาร์ปไปหมายตกปลา LilPond",
    Callback = function() task.spawn(sitThenTP, fishSpots[1].pos) end
})

TPTab:Button({
    Title = "หมายตกปลา ทะเลสาบเลคโอลูท (เลเวล 10)",
    Desc = "วาร์ปไปหมายตกปลา LakeOLoot",
    Callback = function() task.spawn(sitThenTP, fishSpots[2].pos) end
})

TPTab:Button({
    Title = "หมายตกปลา สะพานบิ๊กแคช (เลเวล 40)",
    Desc = "วาร์ปไปหมายตกปลา BigCatchPier",
    Callback = function() task.spawn(sitThenTP, fishSpots[3].pos) end
})

TPTab:Button({
    Title = "หมายตกปลา ท่าเรือโกฟิช (เลเวล 70)",
    Desc = "วาร์ปไปหมายตกปลา GoFishDocks",
    Callback = function() task.spawn(sitThenTP, fishSpots[4].pos) end
})

TPTab:Button({
    Title = "หมายตกปลา เกาะน้ำลึกดีปซี (เลเวล 75)",
    Desc = "วาร์ปไปหมายตกปลา DeepSeaIsland",
    Callback = function() task.spawn(sitThenTP, fishSpots[5].pos) end
})

SettingsTab:Toggle({
    Title = "เปิดระบบพรางชื่อบนหัวตัวละคร",
    Default = false,
    Callback = function(v)
        renameEnabled = v
        applyCustomName()
    end
})

SettingsTab:Input({
    Title = "กำหนดชื่อแสดงผลใหม่",
    Placeholder = "ระบุข้อความชื่อที่ต้องการ...",
    Callback = function(v)
        InputText = v
        applyCustomName()
    end
})
