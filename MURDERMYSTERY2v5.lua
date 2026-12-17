--[[
    ============================================================
    MURDER MYSTERY 2 - APEX HUNTER EDITION (Thai UI - Top Target)
    ฟีเจอร์เด่น:
    - Smart Aura Kill (ออร่าฆ่าจากด้านบนหัว 300 เมตร ลดอาการตกแมพหลังฆ่าเสร็จ, ดึงมีดให้อัตโนมัติ, ทำงานเฉพาะตอนเป็นฆาตกร)
    - Safe Auto Coin Farm (ระบบฟาร์มเหรียญอัตโนมัติแบบปลอดภัย จำกัดความสูงป้องกันชนเพดาน/จุดตาย + หลบ 25ม. & หลบมีดตัว K)
    - Fling System (ระบบเหวี่ยงผู้เล่น: ฆาตกร / นายอำเภอ / คนบริสุทธิ์)
    - Role-Aware ESP (ระบบมองทะลุกำแพงแยกตามบทบาท แก้ไขการเช็คบทบาทให้แม่นยำ)
    - Noclip & Touch-Optimized Sliders & Speed Boost (เดินทะลุกำแพง, แถบปรับแต่ง และเพิ่มความเร็ว)
    ============================================================
]]

--// SERVICES
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser       = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local Mouse       = LocalPlayer:GetMouse()

--// STATE
local State = {
    AntiAFK        = true,
    Noclip         = false,
    Speed          = false,
    Aura           = false, -- ปิดไว้ เปิดใช้งานเมื่อเป็นฆาตกร
    ESP            = false,
    AutoCoin       = false,
    FlingMurderer  = false,
    FlingSheriff   = false,
    FlingInnocent  = false,
    AuraRange      = 300,   -- รัศมี 300 เมตร
    SelectedTarget = nil,
    SpeedValue     = 25,
}

local Connections = {}
local Highlights  = {}
local IsDead      = false

local function addConnection(conn)
    table.insert(Connections, conn)
    return conn
end

--// ANTI-AFK SYSTEM
addConnection(LocalPlayer.Idled:Connect(function()
    if State.AntiAFK then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end
end))

--// UTILITY: accurate role detection
local function getRoleRaw(plr)
    if not plr or not plr.Character then return "Innocent" end
    local char = plr.Character
    
    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") then
            local name = item.Name:lower()
            if name:find("gun") or name:find("revolver") or name:find("sheriff") then
                return "Sheriff"
            elseif name:find("knife") or name:find("blade") or name:find("murderer") or name:find("cuchillo") then
                return "Murderer"
            end
        end
    end

    local bp = plr:FindFirstChildOfClass("Backpack")
    if bp then
        local hasGun, hasKnife = false, false
        for _, item in ipairs(bp:GetChildren()) do
            if item:IsA("Tool") then
                local name = item.Name:lower()
                if name:find("gun") or name:find("revolver") then hasGun = true end
                if name:find("knife") or name:find("blade") then hasKnife = true end
            end
        end
        if hasKnife and not hasGun then
            return "Murderer"
        elseif hasGun and not hasKnife then
            return "Sheriff"
        end
    end

    return "Innocent"
end

local RoleCache = {}
local LastRoleUpdate = 0

local function getRole(plr)
    if not plr then return "Innocent" end
    if RoleCache[plr] ~= nil then return RoleCache[plr] end
    local role = getRoleRaw(plr)
    RoleCache[plr] = role
    return role
end

addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if tick() - LastRoleUpdate < 0.5 then return end
    LastRoleUpdate = tick()
    for _, plr in ipairs(Players:GetPlayers()) do
        RoleCache[plr] = getRoleRaw(plr)
    end
end))

addConnection(Players.PlayerRemoving:Connect(function(plr)
    RoleCache[plr] = nil
end))
local coinNoclipChar = nil -- อ้างอิงตัวละครที่สแกน noclip ฟาร์มเหรียญแล้ว (กันสวนซ้ำทุกเฟรม)
local function hookCharAdded(plr)
    addConnection(plr.CharacterAdded:Connect(function()
        RoleCache[plr] = nil
        if plr == LocalPlayer then
            IsDead = false
            coinNoclipChar = nil
            task.wait(0.2)
            local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
            if hum and State.Speed then
                pcall(function() hum.WalkSpeed = State.SpeedValue end)
            end
        end
    end))
end
for _, plr in ipairs(Players:GetPlayers()) do hookCharAdded(plr) end
addConnection(Players.PlayerAdded:Connect(hookCharAdded))

local function getHRP(char)
    return char and char:FindFirstChild("HumanoidRootPart")
end
local function getHum(char)
    return char and char:FindFirstChildOfClass("Humanoid")
end
local function alive(plr)
    local char = plr.Character
    local hum  = getHum(char)
    return char and hum and hum.Health > 0
end

--// GOD FLING
local spinAngle = 0
local function godFling(targetHRP)
    if not targetHRP then return end
    local myChar = LocalPlayer.Character
    local myHRP  = getHRP(myChar)
    local myHum  = getHum(myChar)
    if not myHRP or not myHum or myHum.Health <= 0 then return end

    spinAngle = spinAngle + 180
    local offset = Vector3.new(
        math.cos(math.rad(spinAngle)) * 1.2,
        0.5,
        math.sin(math.rad(spinAngle)) * 1.2
    )
    -- ย้ายตัวเราไปติดเป้าหมาย (สร้าง collision force) แยก pcall
    pcall(function() myHRP.CFrame = targetHRP.CFrame + offset end)

    -- ความเร็วของเรา: ลองทั้งค่าเก่า Velocity และค่าใหม่ AssemblyLinearVelocity แยก pcall
    pcall(function() myHRP.Velocity = Vector3.new(0, 50, 0) end)
    pcall(function() myHRP.AssemblyLinearVelocity = Vector3.new(0, 50, 0) end)
    pcall(function() myHRP.RotVelocity = Vector3.new(0, 999999, 0) end)
    pcall(function() myHRP.AssemblyAngularVelocity = Vector3.new(0, 999999, 0) end)

    -- เป้าหมาย: ยิงด้วยความเร็วมหาศาลทั้งแนวดิ่ง/แนวราบ แต่ละบรรทัดแยก pcall
    local up  = 9999999
    local rx1 = math.random(-9999999, 9999999)
    local rz1 = math.random(-9999999, 9999999)
    local rx2 = math.random(-9999999, 9999999)
    local rz2 = math.random(-9999999, 9999999)
    pcall(function() targetHRP.Velocity = Vector3.new(rx1, up, rz1) end)
    pcall(function() targetHRP.AssemblyLinearVelocity = Vector3.new(rx1, up, rz1) end)
    pcall(function() targetHRP.RotVelocity = Vector3.new(rx2, up, rz2) end)
    pcall(function() targetHRP.AssemblyAngularVelocity = Vector3.new(rx2, up, rz2) end)
end

--// AURA KILL & AUTO-EQUIP SYSTEM
local function getAndEquipKnife()
    local myChar = LocalPlayer.Character
    if not myChar then return nil end
    
    local function findKnife(container)
        if not container then return nil end
        for _, tool in ipairs(container:GetChildren()) do
            if tool:IsA("Tool") then
                return tool
            end
        end
        return nil
    end

    local activeTool = myChar:FindFirstChildOfClass("Tool")
    if activeTool then return activeTool end

    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    local knife = findKnife(bp) or findKnife(myChar)
    if knife then
        pcall(function()
            local hum = getHum(myChar)
            if hum then hum:EquipTool(knife) end
        end)
        return knife
    end
    return nil
end

local function executeKill(targetChar, targetHRP)
    if not targetChar then return end
    local hum = getHum(targetChar)
    if not hum or hum.Health <= 0 then return end

    local myChar = LocalPlayer.Character
    local myHRP = getHRP(myChar)
    local myHum = getHum(myChar)
    local knife = myChar and myChar:FindFirstChildOfClass("Tool")
    local handle = knife and (knife:FindFirstChild("Handle") or knife:FindFirstChildWhichIsA("BasePart"))
    local head = targetChar:FindFirstChild("Head")

    -- ✅ ฆ่าจากด้านบนหัว (Above Head) เพื่อลดโอกาสตัวละครหลุดลงพื้นหรือตกแมพหลังฆ่าเสร็จ
    local abovePos = (head and head.Position or targetHRP.Position) + Vector3.new(0, 4.2, 0)
    local strikePart = head or targetHRP

    if myHRP and myHum and myHum.Health > 0 then
        pcall(function()
            myHRP.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            myHRP.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
            -- กัน NaN: ถ้าจุดมองกับตำแหน่งเหมือนกัน (ระยะใกล้ 0) ห้ามเรียก lookAt เด็ดขาด
            local lookDir = abovePos - strikePart.Position
            if lookDir.Magnitude > 0.1 then
                myHRP.CFrame = CFrame.lookAt(abovePos, strikePart.Position)
            else
                myHRP.CFrame = CFrame.new(abovePos)
            end
        end)
    end

    if handle and firetouchinterest then
        pcall(function() firetouchinterest(handle, strikePart, 0) end)
        task.wait()
        pcall(function() firetouchinterest(handle, strikePart, 1) end)
        if strikePart ~= targetHRP then
            pcall(function() firetouchinterest(handle, targetHRP, 0) end)
            task.wait()
            pcall(function() firetouchinterest(handle, targetHRP, 1) end)
        end
    end

    if handle then
        pcall(function()
            local old = handle.CFrame
            handle.CFrame = CFrame.new(abovePos) * CFrame.Angles(math.rad(-75), 0, 0)
            task.wait(0.02)
            handle.CFrame = old
        end)
    end

    if knife then
        pcall(function()
            for _, desc in ipairs(knife:GetDescendants()) do
                if desc:IsA("RemoteEvent") then
                    desc:FireServer(targetChar)
                    desc:FireServer(strikePart)
                    desc:FireServer(targetHRP)
                end
            end
        end)
        pcall(function() knife:Activate() end)
    end

    -- คงตำแหน่งไว้ด้านบนหัวและรีเซ็ตความเร็วไม่ให้ไถลตกแมพหลังฆ่าเสร็จ
    if myHRP and myHum and myHum.Health > 0 then
        pcall(function()
            myHRP.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            myHRP.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
            myHRP.CFrame = CFrame.new(abovePos)
        end)
    end
end

--// ESP SYSTEM
local ROLE_COLORS = {
    Murderer = Color3.fromRGB(255, 40, 40),
    Sheriff  = Color3.fromRGB(40, 120, 255),
    Innocent = Color3.fromRGB(40, 255, 80),
}

local function shouldShowESP(targetRole, myRole)
    if myRole == "Murderer" then return true end
    if myRole == "Sheriff" then return targetRole == "Murderer" end
    if myRole == "Innocent" then return targetRole == "Murderer" or targetRole == "Sheriff" end
    return false
end

local function clearHighlights()
    for plr, hl in pairs(Highlights) do
        pcall(function() hl:Destroy() end)
        Highlights[plr] = nil
    end
end

local function updateESP()
    if not State.ESP then
        clearHighlights()
        return
    end
    local myRole = getRole(LocalPlayer)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and alive(plr) then
            local role = getRole(plr)
            local show = shouldShowESP(role, myRole)
            local char = plr.Character
            if show and char then
                local hl = Highlights[plr]
                if not hl or not hl.Parent then
                    hl = Instance.new("Highlight")
                    hl.Name = "ESP_" .. plr.Name
                    hl.FillTransparency = 0.45
                    hl.OutlineTransparency = 0
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Parent = char
                    Highlights[plr] = hl
                end
                hl.FillColor = ROLE_COLORS[role] or Color3.new(1,1,1)
                hl.OutlineColor = ROLE_COLORS[role] or Color3.new(1,1,1)
                hl.Enabled = true
            else
                local hl = Highlights[plr]
                if hl then
                    pcall(function() hl:Destroy() end)
                    Highlights[plr] = nil
                end
            end
        else
            local hl = Highlights[plr]
            if hl then
                pcall(function() hl:Destroy() end)
                Highlights[plr] = nil
            end
        end
    end
end

--// LOOPS
local OriginalCanCollide = {}
addConnection(RunService.Stepped:Connect(function()
    if IsDead then return end
    local flingActive = State.FlingMurderer or State.FlingSheriff or State.FlingInnocent
    if State.Noclip or flingActive or State.AutoCoin then
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    if OriginalCanCollide[part] == nil then
                        OriginalCanCollide[part] = part.CanCollide
                    end
                    pcall(function()
                        part.CanCollide = false
                        part.CanTouch = true
                    end)
                end
            end
        end
    else
        for part, canCollide in pairs(OriginalCanCollide) do
            if part and part.Parent then
                pcall(function() part.CanCollide = canCollide end)
            end
        end
        OriginalCanCollide = {}
    end
end))

addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if State.Speed then
        local char = LocalPlayer.Character
        local hum  = getHum(char)
        if hum then
            pcall(function() hum.WalkSpeed = State.SpeedValue end)
        end
    end
end))

addConnection(RunService.RenderStepped:Connect(function()
    if IsDead then return end
    if not _G._espTick then _G._espTick = 0 end
    _G._espTick = _G._espTick + 1
    if _G._espTick % 12 == 0 then
        updateESP()
    end
end))

-- AURA KILL LOOP
addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not State.Aura then return end
    if getRole(LocalPlayer) ~= "Murderer" then return end

    if not _G._auraTick then _G._auraTick = 0 end
    _G._auraTick = _G._auraTick + 1
    if _G._auraTick % 10 ~= 0 then return end

    local myChar = LocalPlayer.Character
    if myChar then
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        -- เช็คให้ชัดว่ามีมีดจริง ๆ (ไม่นับปืนหรือเครื่องมืออื่น)
        local hasKnife = false
        for _, tool in ipairs(myChar:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("knife") then hasKnife = true break end
        end
        if not hasKnife and bp then
            for _, tool in ipairs(bp:GetChildren()) do
                if tool:IsA("Tool") and tool.Name:lower():find("knife") then hasKnife = true break end
            end
        end

        if hasKnife then
            getAndEquipKnife()
            local myHRP = getHRP(myChar)
            if myHRP then
                local spawnedThisPass = {}
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer and alive(plr) and not spawnedThisPass[plr] then
                        local tChar = plr.Character
                        local tHRP = getHRP(tChar)
                        if tHRP then
                            local dist = (myHRP.Position - tHRP.Position).Magnitude
                            if dist <= State.AuraRange then
                                spawnedThisPass[plr] = true
                                task.spawn(executeKill, tChar, tHRP)
                            end
                        end
                    end
                end
            end
        end
    end
end))

-- AUTO COIN FARM LOOP (แตะแล้วไปต่อทันที ไม่รอเอฟเฟคหาย + หลบ 25ม. + สแกนหลบวัตถุ/มีดตัว K โดยไม่สแกนชื่อคน)
local COIN_EVADE_DIST = 25
-- ตัวแปรคาเช่เหรียญ: สแกนใหม่ทุก 0.2 วินาที แทนที่จะสแกน GetDescendants ทุกเฟรม (ลด lag มาก)
local coinScanTimer = 0
local coinCacheList = {}

local function isCoinReady(coinItem, part)
    if not part or not part.Parent or not part:IsA("BasePart") then return false end
    if part.Transparency >= 0.95 then return false end
    if part:GetAttribute("Collected") == true then return false end
    if coinItem and coinItem ~= part then
        if coinItem:GetAttribute("Collected") == true then return false end
        local visual = coinItem:FindFirstChild("CoinVisual")
        if visual and visual:IsA("BasePart") and visual.Transparency >= 0.95 then
            return false
        end
    end
    return true
end

local function startsWithK(nameStr)
    if type(nameStr) ~= "string" or #nameStr == 0 then return false end
    local ch = nameStr:sub(1, 1)
    return ch == "k" or ch == "K"
end

local function isPlayerModelOrPart(inst, allPlayerChars)
    if not inst then return false end
    for _, pChar in ipairs(allPlayerChars) do
        if inst == pChar or inst:IsDescendantOf(pChar) then
            return true
        end
    end
    local ancestorModel = inst:FindFirstAncestorOfClass("Model")
    if ancestorModel and ancestorModel:FindFirstChildOfClass("Humanoid") then
        return true
    end
    return false
end

local function scanNearbyKThreat(centerPos, radius, allPlayerChars)
    local closestThreat = nil
    local minDist = radius

    local ok, foundParts = pcall(function()
        local overlapParams = OverlapParams.new()
        overlapParams.FilterDescendantsInstances = allPlayerChars
        overlapParams.FilterType = Enum.RaycastFilterType.Exclude
        return Workspace:GetPartBoundsInRadius(centerPos, radius, overlapParams)
    end)

    if ok and type(foundParts) == "table" then
        for _, part in ipairs(foundParts) do
            if part and part.Parent and part:IsA("BasePart") and not isPlayerModelOrPart(part, allPlayerChars) then
                local parentObj = part.Parent
                local matchK = startsWithK(part.Name) or (parentObj and parentObj ~= Workspace and startsWithK(parentObj.Name))
                if matchK then
                    local d = (centerPos - part.Position).Magnitude
                    if d < minDist then
                        minDist = d
                        closestThreat = part
                    end
                end
            end
        end
    end

    return closestThreat
end

local function applyFullBodyNoclipForCoin(char)
    if not char then return end
    -- สแกนแค่ครั้งเดียวต่อตัวละคร ไม่ใช่ทุกเฟรม (ลด lag อย่างมาก)
    if coinNoclipChar == char then return end
    coinNoclipChar = char
    for _, desc in ipairs(char:GetDescendants()) do
        if desc:IsA("BasePart") then
            if OriginalCanCollide[desc] == nil then
                OriginalCanCollide[desc] = desc.CanCollide
            end
            pcall(function()
                desc.CanCollide = false
            end)
        end
    end
end

addConnection(RunService.Heartbeat:Connect(function(deltaTime)
    if IsDead then return end
    if not State.AutoCoin then return end

    local char = LocalPlayer.Character
    if not char then return end
    local hrp = getHRP(char)
    local hum = getHum(char)
    if not hrp or not hum or hum.Health <= 0 then return end

    -- ✅ เปิด Noclip ทั้งตัว (หัวจรดเท้า) ทันทีเมื่อฟาร์มเหรียญทำงาน เพื่อไม่ให้หัว/เท้า/แขนขาติดกำแพงหรือขอบ
    applyFullBodyNoclipForCoin(char)
    pcall(function()
        if hum:GetState() == Enum.HumanoidStateType.Climbing or hum:GetState() == Enum.HumanoidStateType.Seated then
            hum:ChangeState(Enum.HumanoidStateType.Running)
        end
    end)

    pcall(function()
        hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
    end)

    local allPlayerChars = {}
    local murdererHRP = nil
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character then
            table.insert(allPlayerChars, plr.Character)
        end
        if plr ~= LocalPlayer and alive(plr) then
            if getRole(plr) == "Murderer" then
                local mChar = plr.Character
                local mHRP = getHRP(mChar)
                if mHRP then
                    local distToMurderer = (hrp.Position - mHRP.Position).Magnitude
                    if distToMurderer <= COIN_EVADE_DIST then
                        murdererHRP = mHRP
                    end
                end
            end
        end
    end

    local kThreatPart = scanNearbyKThreat(hrp.Position, COIN_EVADE_DIST, allPlayerChars)
    if kThreatPart and kThreatPart.Parent then
        pcall(function()
            local away = hrp.Position - kThreatPart.Position
            local flatAway = Vector3.new(away.X, 0, away.Z)
            local dir = (flatAway.Magnitude > 0.001) and flatAway.Unit or Vector3.new(1, 0, 0)
            local stepDist = math.clamp(38 * (deltaTime or 0.016), 0.4, 4.5)
            local escapePos = hrp.Position + (dir * stepDist)

            local raycastParams = RaycastParams.new()
            raycastParams.FilterDescendantsInstances = allPlayerChars
            raycastParams.FilterType = Enum.RaycastFilterType.Exclude
            local groundRay = Workspace:Raycast(escapePos + Vector3.new(0, 5, 0), Vector3.new(0, -30, 0), raycastParams)
            local safeY = groundRay and (groundRay.Position.Y + 2.5) or hrp.Position.Y
            safeY = math.min(safeY, hrp.Position.Y + 2.5)

            hrp.CFrame = CFrame.new(Vector3.new(escapePos.X, safeY, escapePos.Z))
        end)
        return
    end

    local coinContainer = Workspace:FindFirstChild("CoinContainer") or Workspace:FindFirstChild("Normal")
    if not coinContainer then
        coinScanTimer = 0
        coinCacheList = {}
        for _, v in ipairs(Workspace:GetChildren()) do
            if v:FindFirstChild("CoinContainer") or v.Name:lower():find("coin") then
                coinContainer = v:FindFirstChild("CoinContainer") or v
                break
            end
        end
    end

    if coinContainer then
        -- throttle: สแกนรายการเหรียญใหม่ทุก 0.2 วินาที เก็บลง cache
        -- (เดิมเรียก GetDescendants ทุก Heartbeat ~60 ครั้ง/วินาที ทำให้กระตุก)
        coinScanTimer = coinScanTimer + (deltaTime or 0.016)
        if coinScanTimer >= 0.2 then
            coinScanTimer = 0
            coinCacheList = {}
            for _, coin in ipairs(coinContainer:GetDescendants()) do
                if coin.Name == "Coin" or coin:FindFirstChild("CoinVisual") or coin:IsA("BasePart") then
                    local coinPart = coin:IsA("BasePart") and coin or coin:FindFirstChildWhichIsA("BasePart")
                    if coinPart then
                        table.insert(coinCacheList, {item = coin, part = coinPart})
                    end
                end
            end
        end

        local nearestCoin = nil
        local shortestDist = math.huge

        for _, entry in ipairs(coinCacheList) do
            local coin, coinPart = entry.item, entry.part
            if coinPart and coinPart.Parent and isCoinReady(coin, coinPart) then
                local skipThisCoin = false
                if murdererHRP then
                    if (coinPart.Position - murdererHRP.Position).Magnitude <= COIN_EVADE_DIST then
                        skipThisCoin = true
                    end
                end

                if not skipThisCoin then
                    local dist = (hrp.Position - coinPart.Position).Magnitude
                    if dist < shortestDist then
                        shortestDist = dist
                        nearestCoin = coinPart
                    end
                end
            end
        end

        if nearestCoin and nearestCoin.Parent then
            local raycastParams = RaycastParams.new()
            raycastParams.FilterDescendantsInstances = {char}
            raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
            local groundRay = Workspace:Raycast(nearestCoin.Position, Vector3.new(0, -50, 0), raycastParams)
            local groundY = groundRay and groundRay.Position.Y or (nearestCoin.Position.Y - 3)
            -- กันตกเหว/ตกแมพ: ห้ามให้จุดหมายต่ำกว่าตัวเรามากเกิน 14 สตั๊ด
            groundY = math.max(groundY, hrp.Position.Y - 14)
            
            local maxAllowedY = groundY + 2.5
            local targetY = math.min(nearestCoin.Position.Y, maxAllowedY)
            -- ✅ แก้ไม่ให้ลอยฟ้าและกันโดนเตะ Invalid position (Error Code: 267): จำกัดระยะก้าวต่อเฟรม + ความสูงปลอดภัย
            local safeTargetY = math.min(targetY + 0.25, hrp.Position.Y + 2.5)
            local targetPos = Vector3.new(nearestCoin.Position.X, safeTargetY, nearestCoin.Position.Z)
            
            local deltaVec = targetPos - hrp.Position
            local distToTarget = deltaVec.Magnitude
            local moveSpeed = math.clamp((State.SpeedValue or 25) * 0.75, 16, 42)
            local maxStep = math.max(moveSpeed * (deltaTime or 0.016), 0.2)

            pcall(function()
                if distToTarget <= maxStep or distToTarget <= 3 then
                    hrp.CFrame = CFrame.new(targetPos)
                elseif distToTarget > 0.001 then
                    local stepPos = hrp.Position + (deltaVec.Unit * math.min(maxStep, distToTarget))
                    hrp.CFrame = CFrame.new(stepPos)
                end
            end)

            if firetouchinterest and (hrp.Position - nearestCoin.Position).Magnitude <= 7 then
                pcall(function()
                    firetouchinterest(hrp, nearestCoin, 0)
                    firetouchinterest(hrp, nearestCoin, 1)
                end)
            end
        elseif murdererHRP then
            local diff = hrp.Position - murdererHRP.Position
            if diff.Magnitude > 0.001 then
                local fleeDir = diff.Unit
                local fleePos = hrp.Position + (fleeDir * (COIN_EVADE_DIST + 3))
                pcall(function()
                    hrp.CFrame = hrp.CFrame:Lerp(CFrame.new(fleePos), 0.25)
                end)
            end
        else
            local raycastParams = RaycastParams.new()
            raycastParams.FilterDescendantsInstances = {char}
            raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
            local raycastResult = Workspace:Raycast(hrp.Position, Vector3.new(0, -20, 0), raycastParams)
            
            if raycastResult then
                local groundPos = raycastResult.Position + Vector3.new(0, 2.0, 0)
                local safeCF = CFrame.new(groundPos)
                pcall(function()
                    hrp.CFrame = hrp.CFrame:Lerp(safeCF, 0.2)
                end)
            end
        end
    end
end))

local flingIndex = 0
local FLING_PER_FRAME = 2
addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not (State.FlingMurderer or State.FlingSheriff or State.FlingInnocent) then
        spinAngle = 0
        return
    end
    local targets = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and alive(plr) then
            local role = getRole(plr)
            if (role == "Murderer" and State.FlingMurderer)
            or (role == "Sheriff"  and State.FlingSheriff)
            or (role == "Innocent" and State.FlingInnocent) then
                local tHRP = getHRP(plr.Character)
                if tHRP then table.insert(targets, tHRP) end
            end
        end
    end
    if #targets == 0 then return end
    for i = 1, FLING_PER_FRAME do
        flingIndex = (flingIndex % #targets) + 1
        godFling(targets[flingIndex])
    end
end))

addConnection(Players.PlayerRemoving:Connect(function(plr)
    local hl = Highlights[plr]
    if hl then pcall(function() hl:Destroy() end) Highlights[plr] = nil end
end))

--// UI CREATION
local function makeDraggable(frame, dragArea)
    local dragging, dragInput, dragStart, startPos
    addConnection(dragArea.InputBegan:Connect(function(input)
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
    end))
    addConnection(dragArea.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))
    addConnection(UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))
end

pcall(function()
    if _G.MM2_Cleanup then _G.MM2_Cleanup() end
end)
pcall(function()
    if _G.MM2_GUI then _G.MM2_GUI:Destroy() end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MM2_Apex_GUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
    if gethui then
        ScreenGui.Parent = gethui()
    else
        ScreenGui.Parent = game:GetService("CoreGui")
    end
end)
_G.MM2_GUI = ScreenGui


-- TOGGLE ICON
local Icon = Instance.new("TextButton")
Icon.Name = "ToggleIcon"
Icon.Size = UDim2.new(0, 50, 0, 50)
Icon.Position = UDim2.new(1, -65, 1, -65)
Icon.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
Icon.BorderSizePixel = 0
Icon.Text = "M"
Icon.Font = Enum.Font.GothamBold
Icon.TextSize = 22
Icon.TextColor3 = Color3.fromRGB(255, 60, 60)
Icon.AutoButtonColor = false
Icon.Parent = ScreenGui
local IconCorner = Instance.new("UICorner")
IconCorner.CornerRadius = UDim.new(0, 12)
IconCorner.Parent = Icon
local IconStroke = Instance.new("UIStroke")
IconStroke.Color = Color3.fromRGB(255, 60, 60)
IconStroke.Thickness = 1.5
IconStroke.Parent = Icon

makeDraggable(Icon, Icon)

-- MAIN FRAME
local Main = Instance.new("Frame")
Main.Name = "MainFrame"
Main.Size = UDim2.new(0, 350, 0, 400)
Main.Position = UDim2.new(0.5, -175, 0.5, -200)
Main.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
Main.BorderSizePixel = 0
Main.Visible = false
Main.Parent = ScreenGui
local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = Main
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(80, 80, 120)
MainStroke.Thickness = 1
MainStroke.Parent = Main

local TitleBar = Instance.new("Frame")
TitleBar.Name = "TitleBar"
TitleBar.Size = UDim2.new(1, 0, 0, 40)
TitleBar.BackgroundColor3 = Color3.fromRGB(28, 28, 42)
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Main
local TitleCorner = Instance.new("UICorner")
TitleCorner.CornerRadius = UDim.new(0, 12)
TitleCorner.Parent = TitleBar

local TitleBarCover = Instance.new("Frame")
TitleBarCover.Size = UDim2.new(1, 0, 0.5, 0)
TitleBarCover.Position = UDim2.new(0, 0, 0.5, 0)
TitleBarCover.BackgroundColor3 = Color3.fromRGB(28, 28, 42)
TitleBarCover.BorderSizePixel = 0
TitleBarCover.Parent = TitleBar

makeDraggable(Main, TitleBar)

local Title = Instance.new("TextLabel")
Title.Name = "Title"
Title.Size = UDim2.new(1, -50, 1, 0)
Title.Position = UDim2.new(0, 12, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "MM2 APEX HUNTER"
Title.Font = Enum.Font.GothamBold
Title.TextSize = 15
Title.TextColor3 = Color3.fromRGB(255, 70, 70)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TitleBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Name = "CloseBtn"
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -34, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "X"
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.AutoButtonColor = false
CloseBtn.Parent = TitleBar
local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

addConnection(CloseBtn.MouseEnter:Connect(function()
    TweenService:Create(CloseBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(255, 70, 70)}):Play()
end))
addConnection(CloseBtn.MouseLeave:Connect(function()
    TweenService:Create(CloseBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(220, 50, 50)}):Play()
end))

local Content = Instance.new("ScrollingFrame")
Content.Name = "Content"
Content.Size = UDim2.new(1, -16, 1, -52)
Content.Position = UDim2.new(0, 8, 0, 46)
Content.BackgroundTransparency = 1
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 3
Content.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 140)
Content.CanvasSize = UDim2.new(0, 0, 0, 0)
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.Parent = Main
local ContentLayout = Instance.new("UIListLayout")
ContentLayout.Padding = UDim.new(0, 6)
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Parent = Content
local ContentPad = Instance.new("UIPadding")
ContentPad.PaddingBottom = UDim.new(0, 8)
ContentPad.Parent = Content

local yIndex = 0
local function sectionLabel(text)
    yIndex = yIndex + 1
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 22)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(255, 90, 90)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.LayoutOrder = yIndex
    lbl.Parent = Content
    return lbl
end

local function createToggle(name, stateKey, color)
    yIndex = yIndex + 1
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 36)
    row.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
    row.BorderSizePixel = 0
    row.LayoutOrder = yIndex
    row.Parent = Content
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(0, 6)
    rc.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.Font = Enum.Font.GothamSemibold
    lbl.TextSize = 13
    lbl.TextColor3 = Color3.fromRGB(220, 220, 235)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local toggle = Instance.new("TextButton")
    toggle.Size = UDim2.new(0, 40, 0, 22)
    toggle.Position = UDim2.new(1, -48, 0.5, -11)
    toggle.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
    toggle.BorderSizePixel = 0
    toggle.Text = ""
    toggle.AutoButtonColor = false
    toggle.Parent = row
    local tc = Instance.new("UICorner")
    tc.CornerRadius = UDim.new(1, 0)
    tc.Parent = toggle

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = UDim2.new(0, 3, 0.5, -8)
    knob.BackgroundColor3 = Color3.fromRGB(220, 220, 220)
    knob.BorderSizePixel = 0
    knob.Parent = toggle
    local kc = Instance.new("UICorner")
    kc.CornerRadius = UDim.new(1, 0)
    kc.Parent = knob

    local onColor = color or Color3.fromRGB(60, 200, 90)
    local function updateVisual()
        if State[stateKey] then
            TweenService:Create(toggle, TweenInfo.new(0.12), {BackgroundColor3 = onColor}):Play()
            TweenService:Create(knob, TweenInfo.new(0.12), {Position = UDim2.new(1, -19, 0.5, -8)}):Play()
        else
            TweenService:Create(toggle, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(60, 60, 80)}):Play()
            TweenService:Create(knob, TweenInfo.new(0.12), {Position = UDim2.new(0, 3, 0.5, -8)}):Play()
        end
    end
    toggle.MouseButton1Click:Connect(function()
        State[stateKey] = not State[stateKey]
        updateVisual()
        if stateKey == "ESP" and not State.ESP then
            clearHighlights()
        elseif stateKey == "AutoCoin" and State.AutoCoin then
            applyFullBodyNoclipForCoin(LocalPlayer.Character)
        end
    end)
    updateVisual()
    return row
end

local function createSlider(name, stateKey, minVal, maxVal, suffix)
    yIndex = yIndex + 1
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 48)
    row.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
    row.BorderSizePixel = 0
    row.LayoutOrder = yIndex
    row.Parent = Content
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(0, 6)
    rc.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -70, 0, 18)
    lbl.Position = UDim2.new(0, 10, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.Font = Enum.Font.GothamSemibold
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(220, 220, 235)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(0, 60, 0, 18)
    valLbl.Position = UDim2.new(1, -65, 0, 4)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(State[stateKey]) .. (suffix or "")
    valLbl.Font = Enum.Font.GothamBold
    valLbl.TextSize = 12
    valLbl.TextColor3 = Color3.fromRGB(255, 120, 60)
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.Parent = row

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, -20, 0, 5)
    track.Position = UDim2.new(0, 10, 0, 32)
    track.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
    track.BorderSizePixel = 0
    track.Parent = row
    local trc = Instance.new("UICorner")
    trc.CornerRadius = UDim.new(1, 0)
    trc.Parent = track

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(255, 120, 60)
    fill.BorderSizePixel = 0
    fill.Parent = track
    local fc = Instance.new("UICorner")
    fc.CornerRadius = UDim.new(1, 0)
    fc.Parent = fill

    local knob = Instance.new("TextButton")
    knob.Size = UDim2.new(0, 14, 0, 14)
    knob.Position = UDim2.new(0, -4, 0.5, -7)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.Text = ""
    knob.AutoButtonColor = false
    knob.Parent = track
    local kc = Instance.new("UICorner")
    kc.CornerRadius = UDim.new(1, 0)
    kc.Parent = knob

    local function setFromX(absX)
        local tPos = track.AbsolutePosition.X
        local tSize = track.AbsoluteSize.X
        if not tSize or tSize <= 0 then return end
        local p = math.clamp((absX - tPos) / tSize, 0, 1)
        local val = minVal + (maxVal - minVal) * p
        val = math.floor(val + 0.5)
        State[stateKey] = val
        valLbl.Text = tostring(val) .. (suffix or "")
        fill.Size = UDim2.new(p, 0, 1, 0)
        knob.Position = UDim2.new(p, -7, 0.5, -7)
    end

    local dragging = false
    addConnection(knob.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
        end
    end))
    addConnection(track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end))
    addConnection(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    addConnection(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end))

    local p0 = (State[stateKey] - minVal) / (maxVal - minVal)
    fill.Size = UDim2.new(p0, 0, 1, 0)
    knob.Position = UDim2.new(p0, -7, 0.5, -7)

    return row
end

-- BUILD UI SECTIONS (จัดเรียงหมวดหมู่ใหม่ ย้ายเป้าหมายขึ้นมาไว้ด้านบน)
sectionLabel("🛡️  ระบบช่วยเหลือทั่วไป")
createToggle("ป้องการหลุด (Anti-AFK)", "AntiAFK", Color3.fromRGB(100, 200, 255))

sectionLabel("🎯  เป้าหมายเฉพาะบุคคล")
yIndex = yIndex + 1
local TargetRow = Instance.new("Frame")
TargetRow.Size = UDim2.new(1, 0, 0, 40)
TargetRow.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
TargetRow.BorderSizePixel = 0
TargetRow.LayoutOrder = yIndex
TargetRow.Parent = Content
local trc2 = Instance.new("UICorner")
trc2.CornerRadius = UDim.new(0, 6)
trc2.Parent = TargetRow

local TargetLbl = Instance.new("TextLabel")
TargetLbl.Size = UDim2.new(0, 50, 1, 0)
TargetLbl.Position = UDim2.new(0, 10, 0, 0)
TargetLbl.BackgroundTransparency = 1
TargetLbl.Text = "เป้าหมาย:"
TargetLbl.Font = Enum.Font.GothamSemibold
TargetLbl.TextSize = 13
TargetLbl.TextColor3 = Color3.fromRGB(220, 220, 235)
TargetLbl.TextXAlignment = Enum.TextXAlignment.Left
TargetLbl.Parent = TargetRow

local DropBtn = Instance.new("TextButton")
DropBtn.Size = UDim2.new(1, -135, 0, 26)
DropBtn.Position = UDim2.new(0, 65, 0.5, -13)
DropBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
DropBtn.BorderSizePixel = 0
DropBtn.Text = "เลือกผู้เล่น..."
DropBtn.Font = Enum.Font.Gotham
DropBtn.TextSize = 12
DropBtn.TextColor3 = Color3.fromRGB(200, 200, 220)
DropBtn.AutoButtonColor = false
DropBtn.Parent = TargetRow
local drc = Instance.new("UICorner")
drc.CornerRadius = UDim.new(0, 5)
drc.Parent = DropBtn

local FlingSelectedBtn = Instance.new("TextButton")
FlingSelectedBtn.Size = UDim2.new(0, 60, 0, 26)
FlingSelectedBtn.Position = UDim2.new(1, -66, 0.5, -13)
FlingSelectedBtn.BackgroundColor3 = Color3.fromRGB(180, 60, 200)
FlingSelectedBtn.BorderSizePixel = 0
FlingSelectedBtn.Text = "ปั่น"
FlingSelectedBtn.Font = Enum.Font.GothamBold
FlingSelectedBtn.TextSize = 11
FlingSelectedBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
FlingSelectedBtn.AutoButtonColor = false
FlingSelectedBtn.Parent = TargetRow
local fsc = Instance.new("UICorner")
fsc.CornerRadius = UDim.new(0, 5)
fsc.Parent = FlingSelectedBtn

FlingSelectedBtn.MouseButton1Click:Connect(function()
    if State.SelectedTarget then
        local plr = Players:FindFirstChild(State.SelectedTarget)
        if plr then
            task.spawn(function()
                for i = 1, 30 do
                    if IsDead then break end
                    if not alive(plr) then break end
                    local tHRP = getHRP(plr.Character)
                    if tHRP then godFling(tHRP) end
                    task.wait(0.03)
                end
            end)
        end
    end
end)

local DropList = Instance.new("Frame")
DropList.Name = "DropList"
DropList.Size = UDim2.new(0, 200, 0, 110)
DropList.Position = UDim2.new(0, 65, 0, 180)
DropList.BackgroundColor3 = Color3.fromRGB(40, 40, 58)
DropList.BorderSizePixel = 0
DropList.Visible = false
DropList.ZIndex = 50
DropList.Parent = Main
local dlc = Instance.new("UICorner")
dlc.CornerRadius = UDim.new(0, 6)
dlc.Parent = DropList
local DropScroll = Instance.new("ScrollingFrame")
DropScroll.Size = UDim2.new(1, -6, 1, -6)
DropScroll.Position = UDim2.new(0, 3, 0, 3)
DropScroll.BackgroundTransparency = 1
DropScroll.BorderSizePixel = 0
DropScroll.ScrollBarThickness = 3
DropScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
DropScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
DropScroll.ZIndex = 51
DropScroll.Parent = DropList
local DropLayout = Instance.new("UIListLayout")
DropLayout.Padding = UDim.new(0, 2)
DropLayout.Parent = DropScroll

local function positionDropList()
    local absPos  = DropBtn.AbsolutePosition
    local mainAbs = Main.AbsolutePosition
    DropList.Position = UDim2.new(
        0, absPos.X - mainAbs.X,
        0, absPos.Y - mainAbs.Y + DropBtn.AbsoluteSize.Y + 4
    )
    DropList.Size = UDim2.new(0, DropBtn.AbsoluteSize.X, 0, 110)
end

local function refreshDropList()
    for _, child in ipairs(DropScroll:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, 0, 0, 22)
            btn.BackgroundColor3 = Color3.fromRGB(50, 50, 72)
            btn.BorderSizePixel = 0
            btn.Text = "  " .. plr.Name .. "  [" .. getRole(plr) .. "]"
            btn.Font = Enum.Font.Gotham
            btn.TextSize = 11
            btn.TextColor3 = Color3.fromRGB(220, 220, 235)
            btn.TextXAlignment = Enum.TextXAlignment.Left
            btn.AutoButtonColor = false
            btn.ZIndex = 52
            btn.Parent = DropScroll
            btn.MouseButton1Click:Connect(function()
                State.SelectedTarget = plr.Name
                DropBtn.Text = plr.Name
                DropList.Visible = false
            end)
        end
    end
end

DropBtn.MouseButton1Click:Connect(function()
    DropList.Visible = not DropList.Visible
    if DropList.Visible then
        positionDropList()
        refreshDropList()
    end
end)

addConnection(Players.PlayerAdded:Connect(function() task.wait(1) if DropList.Visible then refreshDropList() end end))
addConnection(Players.PlayerRemoving:Connect(function() task.wait(0.5) if DropList.Visible then refreshDropList() end end))

sectionLabel("⚔️  ระบบต่อสู้")
createToggle("ออร่าฆ่าจากบนหัว (300ม.)", "Aura", Color3.fromRGB(255, 80, 80))
createSlider("ระยะออร่าฆ่า", "AuraRange", 10, 500, " เมตร")

sectionLabel("🪙  ระบบฟาร์ม")
createToggle("ฟาร์มเหรียญออโต้ (หลบฆาตกร/มีด <25ม.)", "AutoCoin", Color3.fromRGB(255, 215, 0))

sectionLabel("🌪️  ระบบปั่นผู้เล่น (Fling)")
createToggle("ปั่นฆาตกร (Murderer)", "FlingMurderer", Color3.fromRGB(255, 60, 60))
createToggle("ปั่นนายอำเภอ (Sheriff)", "FlingSheriff", Color3.fromRGB(60, 140, 255))
createToggle("ปั่นคนบริสุทธิ์ (Innocent)", "FlingInnocent", Color3.fromRGB(60, 220, 100))

sectionLabel("👁️  ระบบมองทะลุ (ESP)")
createToggle("แสดงตัวละครตามบทบาท (ESP)", "ESP", Color3.fromRGB(160, 80, 255))

sectionLabel("🏃  ปรับแต่งตัวละคร")
createToggle("เดินทะลุกำแพง (Noclip)", "Noclip", Color3.fromRGB(255, 180, 40))
createToggle("เพิ่มความเร็ววิ่ง", "Speed", Color3.fromRGB(80, 220, 200))
createSlider("ระดับความเร็ว", "SpeedValue", 16, 200, "")

-- ICON CLICK & DRAG LOGIC
local uiOpen = false
local iconPressTime = nil
local iconPressPos  = nil
addConnection(Icon.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        iconPressTime = tick()
        iconPressPos  = input.Position
    end
end))
addConnection(Icon.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if iconPressTime and iconPressPos then
            local duration = tick() - iconPressTime
            local moved    = (input.Position - iconPressPos).Magnitude
            if duration < 0.35 and moved < 6 then
                uiOpen = not uiOpen
                Main.Visible = uiOpen
            end
            iconPressTime = nil
            iconPressPos  = nil
        end
    end
end))

addConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        uiOpen = not uiOpen
        Main.Visible = uiOpen
    end
end))

addConnection(Icon.MouseEnter:Connect(function()
    TweenService:Create(Icon, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(40, 40, 55)}):Play()
end))
addConnection(Icon.MouseLeave:Connect(function()
    TweenService:Create(Icon, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(20, 20, 28)}):Play()
end))

-- FULL CLEANUP (กากบาทปิดทุกอย่างจริง: ปิดทุกฟีเจอร์ คืนค่าร่างกาย ตัด connection ทั้งหมด แล้วลบ UI)
local function fullCleanup()
    IsDead = true
    -- ปิดทุก boolean ใน State (ไม่เว้นฟีเจอร์ไหนทั้ง AntiAFK และ Aura)
    for k, v in pairs(State) do
        if type(v) == "boolean" then State[k] = false end
    end
    clearHighlights()
    -- คืนค่า CanCollide เดิมให้ร่างกาย (กันเดินทะลุกำแพงค้างหลังกดกากบาท)
    pcall(function()
        for part, canCollide in pairs(OriginalCanCollide) do
            if part and part.Parent then
                part.CanCollide = canCollide
            end
        end
        table.clear(OriginalCanCollide)
    end)
    -- ตัด connection ทุกตัวที่เคยลงทะเบียนไว้
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    Connections = {}
    -- เคลียร์ cache และตัวนับ global กันค้างตอนรันสคริปต์ซ้ำ
    RoleCache = {}
    coinCacheList = {}
    coinScanTimer = 0
    _G._espTick = nil
    _G._auraTick = nil
    -- คืนความเร็ววิ่งมาตรฐาน
    pcall(function()
        local hum = getHum(LocalPlayer.Character)
        if hum then hum.WalkSpeed = 16 end
    end)
    task.wait(0.05)
    pcall(function() ScreenGui:Destroy() end)
    _G.MM2_GUI = nil
    _G.MM2_Cleanup = nil
end

CloseBtn.MouseButton1Click:Connect(fullCleanup)

_G.MM2_Cleanup = fullCleanup
print("[MM2 Apex Hunter] อัปเดตฟาร์มเหรียญไว + หลบ 25 เมตร + หลบมีดตัว K เรียบร้อยแล้วครับ!")
