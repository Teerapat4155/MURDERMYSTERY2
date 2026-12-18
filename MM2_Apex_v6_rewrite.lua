--[[
    ============================================================
    MURDER MYSTERY 2 — APEX V6 (FULL REWRITE)
    สร้างใหม่ตั้งแต่ต้น: โครงสร้างสะอาด / กัน error ครบ / กดลื่น
    ============================================================
    ฟีเจอร์:
      • Anti-AFK
      • Aura Kill (ฆาตกร + มีด, ปรับระยะได้)
      • Auto Coin Farm (หลบฆาตกร 25 ม. / หลบวัตถุขึ้นต้น K, กันตกแมพ)
      • Sheriff Aimbot (ปรับระยะได้)
      • Fling ฆาตกร / นายอำเภอ / คนบริสุทธิ์ (God Fling)
      • Fling คนที่เลือกจาก Dropdown
      • ESP แยกสีตามบทบาท (ฆาตกรแดง / นายอำเภอฟ้า / คนบริสุทธิ์เขียว)
        และแสดงตามบทบาทของผู้เล่นเอง
      • Noclip
      • Speed Boost (ปรับระดับได้)
    UI:
      • ไอคอนลากได้ กดเปิด/ปิด UI (แยกการลากกับการคลิก)
      • หน้าต่างหลักลากได้จากแถบหัวเรื่อง
      • ปุ่ม X กากบาทปิดทุกอย่างจริง (ฟีเจอร์ + connection + UI)
      • กด RightShift เปิด/ปิด UI ได้
    ============================================================
]]

--// ================= SERVICES =================
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser       = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer

--// ================= STATE =================
local State = {
    AntiAFK       = true,
    Noclip        = false,
    Speed         = false,
    Aura          = false,
    Aimbot        = false,
    AutoCoin      = false,
    ESP           = false,
    FlingMurderer = false,
    FlingSheriff  = false,
    FlingInnocent = false,
    AuraRange     = 300,
    AimRange      = 100,
    SpeedValue    = 25,
    SelectedTarget = nil,
}

--// ================= REGISTRY / CACHE =================
local Connections  = {}
local Highlights   = {}
local RoleCache    = {}
local CoinCache    = {}
local OriginalCollide = {}
local IsDead       = false

local function addConnection(conn)
    if typeof(conn) == "RBXScriptConnection" then
        table.insert(Connections, conn)
    end
    return conn
end

-- ปิดสคริปต์เก่าหากรันซ้ำ (re-execute)
pcall(function() if _G.MM2_Cleanup then _G.MM2_Cleanup() end end)
pcall(function() if _G.MM2_GUI then _G.MM2_GUI:Destroy() end end)

--// ================= UTILITIES =================
local function getHRP(char)  return char and char:FindFirstChild("HumanoidRootPart") end
local function getHum(char)  return char and char:FindFirstChildOfClass("Humanoid") end

local function alive(plr)
    local char = plr.Character
    local hum  = getHum(char)
    return char ~= nil and hum ~= nil and hum.Health > 0
end

-- บทบาทดิบ (ค้นจาก Tool ในตัว/เป้ + ทีมสำรอง)
local function getRoleRaw(plr)
    if not plr then return "Innocent" end
    local char = plr.Character

    local function scanTools(container)
        if not container then return nil end
        for _, tool in ipairs(container:GetChildren()) do
            if tool:IsA("Tool") then
                local n = string.lower(tool.Name)
                if n:find("knife") or n:find("blade") or n:find("cuchillo") or n:find("murder") then
                    return "Murderer"
                end
                if n:find("gun") or n:find("revolver") or n:find("pistol") or n:find("sheriff") then
                    return "Sheriff"
                end
            end
        end
        return nil
    end

    local role = scanTools(char)
    if role then return role end
    role = scanTools(plr:FindFirstChildOfClass("Backpack"))
    if role then return role end

    local team = plr.Team
    if team then
        local n = string.lower(team.Name)
        if n:find("murder") then return "Murderer" end
        if n:find("sheriff") or n:find("hero") or n:find("deputy") then return "Sheriff" end
        if n:find("innocent") or n:find("survivor") or n:find("civilian") then return "Innocent" end
    end
    return "Innocent"
end

-- เวอร์ชันมี cache (เรียกถี่ได้ไม่หนัก)
local function getRole(plr)
    if not plr then return "Innocent" end
    local cached = RoleCache[plr]
    if cached then return cached end
    local r = getRoleRaw(plr)
    RoleCache[plr] = r
    return r
end

local function refreshRoleCache()
    for _, plr in ipairs(Players:GetPlayers()) do
        RoleCache[plr] = getRoleRaw(plr)
    end
end

-- จัดการ cache ตอนผู้เล่นเกิดใหม่/ออกจากเกม
addConnection(Players.PlayerRemoving:Connect(function(plr)
    RoleCache[plr] = nil
    local hl = Highlights[plr]
    if hl then pcall(function() hl:Destroy() end) end
    Highlights[plr] = nil
end))
local function hookCharacterAdded(plr)
    addConnection(plr.CharacterAdded:Connect(function()
        RoleCache[plr] = nil
        if plr == LocalPlayer then
            IsDead = false
            CoinCache = {}
            if State.Speed then
                task.wait(0.2)
                local hum = getHum(LocalPlayer.Character)
                if hum then pcall(function() hum.WalkSpeed = State.SpeedValue end) end
            end
        end
    end))
end
for _, plr in ipairs(Players:GetPlayers()) do hookCharacterAdded(plr) end
addConnection(Players.PlayerAdded:Connect(hookCharacterAdded))

-- Anti-AFK (ห่อ pcall กัน executor ที่ไม่มี Idled/VirtualUser ทำให้สคริปต์พังตอนโหลด)
pcall(function()
    addConnection(LocalPlayer.Idled:Connect(function()
        if not State.AntiAFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end))
end)

--// ================= CORE: GOD FLING =================
local spinAngle = 0
local function godFling(targetHRP)
    if not targetHRP then return end
    local myChar = LocalPlayer.Character
    local myHRP  = getHRP(myChar)
    local myHum  = getHum(myChar)
    if not myHRP or not myHum or myHum.Health <= 0 then return end

    spinAngle = (spinAngle + 180) % 360
    local offset = Vector3.new(
        math.cos(math.rad(spinAngle)) * 1.2,
        0.5,
        math.sin(math.rad(spinAngle)) * 1.2
    )
    pcall(function() myHRP.CFrame = targetHRP.CFrame + offset end)
    pcall(function() myHRP.Velocity             = Vector3.new(0, 50, 0) end)
    pcall(function() myHRP.AssemblyLinearVelocity = Vector3.new(0, 50, 0) end)
    pcall(function() myHRP.RotVelocity          = Vector3.new(0, 999999, 0) end)
    pcall(function() myHRP.AssemblyAngularVelocity = Vector3.new(0, 999999, 0) end)

    local up  = 9999999
    local rx1, rz1 = math.random(-9999999, 9999999), math.random(-9999999, 9999999)
    local rx2, rz2 = math.random(-9999999, 9999999), math.random(-9999999, 9999999)
    pcall(function() targetHRP.Velocity             = Vector3.new(rx1, up, rz1) end)
    pcall(function() targetHRP.AssemblyLinearVelocity = Vector3.new(rx1, up, rz1) end)
    pcall(function() targetHRP.RotVelocity           = Vector3.new(rx2, up, rz2) end)
    pcall(function() targetHRP.AssemblyAngularVelocity = Vector3.new(rx2, up, rz2) end)
end

local function flingPlayer(plr)
    if plr == LocalPlayer then return end
    if alive(plr) then
        godFling(getHRP(plr.Character))
    end
end

--// ================= CORE: AURA KILL =================
local function findKnife()
    local myChar = LocalPlayer.Character
    if not myChar then return nil end
    for _, tool in ipairs(myChar:GetChildren()) do
        if tool:IsA("Tool") and string.lower(tool.Name):find("knife") then return tool end
    end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") and string.lower(tool.Name):find("knife") then return tool end
        end
    end
    return nil
end

local function equipKnife()
    local knife = findKnife()
    if not knife then return nil end
    local myHum = getHum(LocalPlayer.Character)
    if myHum then pcall(function() myHum:EquipTool(knife) end) end
    return knife
end

local function executeKill(targetChar, targetHRP)
    if not targetChar then return end
    local hum = getHum(targetChar)
    if not hum or hum.Health <= 0 then return end

    local myChar = LocalPlayer.Character
    local myHRP  = getHRP(myChar)
    local myHum  = getHum(myChar)
    local knife  = findKnife()
    local handle = knife and (knife:FindFirstChild("Handle") or knife:FindFirstChildWhichIsA("BasePart"))
    local head   = targetChar:FindFirstChild("Head")
    local strikePart = head or targetHRP
    local abovePos   = (head and head.Position or targetHRP.Position) + Vector3.new(0, 4.2, 0)

    -- ยืนบนหัวเป้าหมาย (กัน NaN: ถ้าจุดเหมือนกันมากให้ใช้ CFrame ธรรมดา)
    if myHRP and myHum and myHum.Health > 0 then
        pcall(function()
            myHRP.AssemblyLinearVelocity  = Vector3.new(0, 0, 0)
            myHRP.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
            local dir = abovePos - strikePart.Position
            if dir.Magnitude > 0.1 then
                myHRP.CFrame = CFrame.lookAt(abovePos, strikePart.Position)
            else
                myHRP.CFrame = CFrame.new(abovePos)
            end
        end)
    end

    -- แตะมีดด้วย firetouchinterest (มี guard ถ้า executor ไม่มีฟังก์ชันนี้)
    if handle and firetouchinterest then
        pcall(function() firetouchinterest(handle, strikePart, 0) end)
        task.wait(0.02)
        pcall(function() firetouchinterest(handle, strikePart, 1) end)
        if strikePart ~= targetHRP then
            pcall(function() firetouchinterest(handle, targetHRP, 0) end)
            task.wait(0.02)
            pcall(function() firetouchinterest(handle, targetHRP, 1) end)
        end
    end

    -- ย้ายด้ามมีดไปเหนือหัวสั้น ๆ แล้วคืนตำแหน่ง
    if handle then
        pcall(function()
            local old = handle.CFrame
            handle.CFrame = CFrame.new(abovePos) * CFrame.Angles(math.rad(-75), 0, 0)
            task.wait(0.02)
            handle.CFrame = old
        end)
    end

    -- ยิง RemoteEvent ใต้เครื่องมือ + เรียก Activate
    if knife then
        pcall(function()
            for _, desc in ipairs(knife:GetDescendants()) do
                if desc:IsA("RemoteEvent") then
                    pcall(function() desc:FireServer(targetChar) end)
                    pcall(function() desc:FireServer(strikePart) end)
                    pcall(function() desc:FireServer(targetHRP) end)
                end
            end
        end)
        pcall(function() knife:Activate() end)
    end

    -- คืนความเร็ว/ตำแหน่งกันไถลตกแมพหลังฆ่า
    if myHRP and myHum and myHum.Health > 0 then
        pcall(function()
            myHRP.AssemblyLinearVelocity  = Vector3.new(0, 0, 0)
            myHRP.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
            myHRP.CFrame = CFrame.new(abovePos)
        end)
    end
end

--// ================= CORE: ESP =================
local ROLE_COLORS = {
    Murderer = Color3.fromRGB(255, 40, 40),
    Sheriff  = Color3.fromRGB(40, 120, 255),
    Innocent = Color3.fromRGB(40, 255, 80),
}

local function shouldShowESP(targetRole, myRole)
    if myRole == "Murderer" then return true end                       -- ฆาตกรเห็นทุกคน
    if myRole == "Sheriff"  then return targetRole == "Murderer" end   -- นายอำเภอเห็นแค่ฆาตกร
    if myRole == "Innocent" then                                       -- ชาวบ้านเห็นฆาตกร+นายอำเภอ
        return targetRole == "Murderer" or targetRole == "Sheriff"
    end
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
                    hl.FillTransparency   = 0.45
                    hl.OutlineTransparency = 0
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Parent = char
                    Highlights[plr] = hl
                end
                local c = ROLE_COLORS[role] or Color3.new(1, 1, 1)
                hl.FillColor = c
                hl.OutlineColor = c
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

--// ================= LOOPS =================

-- 1) Role cache refresh (ทุก 0.4 วินาที)
local roleTimer = 0
addConnection(RunService.Heartbeat:Connect(function(dt)
    if IsDead then return end
    roleTimer = roleTimer + dt
    if roleTimer >= 0.4 then
        roleTimer = 0
        refreshRoleCache()
    end
end))

-- 2) Noclip + Fling/AutoCoin เปิด noclip อัตโนมัติ พร้อมคืนค่าเดิม
addConnection(RunService.Stepped:Connect(function()
    if IsDead then return end
    local flingActive = State.FlingMurderer or State.FlingSheriff or State.FlingInnocent
    local active = State.Noclip or flingActive or State.AutoCoin
    local char = LocalPlayer.Character
    if active and char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if OriginalCollide[part] == nil then
                    OriginalCollide[part] = part.CanCollide
                end
                pcall(function()
                    part.CanCollide = false
                    part.CanTouch   = true
                end)
            end
        end
    else
        for part, canCollide in pairs(OriginalCollide) do
            if part and part.Parent then
                pcall(function() part.CanCollide = canCollide end)
            end
        end
        for part in pairs(OriginalCollide) do OriginalCollide[part] = nil end
    end
end))

-- 3) Speed Boost (ทุก 0.15 วินาที ไม่กด CPU รัว)
local speedTimer = 0
addConnection(RunService.Heartbeat:Connect(function(dt)
    if IsDead then return end
    speedTimer = speedTimer + dt
    if speedTimer < 0.15 then return end
    speedTimer = 0
    if State.Speed then
        local hum = getHum(LocalPlayer.Character)
        if hum then pcall(function() hum.WalkSpeed = State.SpeedValue end) end
    end
end))

-- 4) ESP render update (ทุก 12 RenderStepped ≈ 0.2 วินาที)
local espTick = 0
addConnection(RunService.RenderStepped:Connect(function()
    if IsDead then return end
    espTick = espTick + 1
    if espTick % 12 == 0 then updateESP() end
end))

-- 5) Aura Kill loop (ฆาตกร + มีดเท่านั้น; throttle กัน task ระเบิด)
local auraTick = 0
addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not State.Aura then return end
    if getRole(LocalPlayer) ~= "Murderer" then return end

    auraTick = auraTick + 1
    if auraTick % 10 ~= 0 then return end

    local myChar = LocalPlayer.Character
    if not myChar then return end
    local knife = findKnife()
    if not knife then
        knife = equipKnife()
        if not knife then return end
    end
    local myHRP = getHRP(myChar)
    if not myHRP then return end

    local used = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and alive(plr) and not used[plr] then
            local tHRP = getHRP(plr.Character)
            if tHRP then
                local dist = (myHRP.Position - tHRP.Position).Magnitude
                if dist <= State.AuraRange then
                    used[plr] = true
                    local tChar = plr.Character
                    task.spawn(executeKill, tChar, tHRP)
                end
            end
        end
    end
end))

-- 6) God Fling ตามบทบาท (2 คนต่อเฟรม สลับกัน; แต่ละคนได้รับแรงทุก ~0.08 วินาที)
local flingIndex = 0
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
    for _ = 1, 2 do
        flingIndex = (flingIndex % #targets) + 1
        godFling(targets[flingIndex])
    end
end))

-- 7) Sheriff Aimbot (ล็อกหัวฆาตกรขณะถือปืนและกดเมาส์)
addConnection(RunService.RenderStepped:Connect(function()
    if IsDead then return end
    if not State.Aimbot then return end
    if getRole(LocalPlayer) ~= "Sheriff" then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end

    local myChar = LocalPlayer.Character
    local myHRP = getHRP(myChar)
    if not myHRP then return end

    local holdingGun = false
    for _, tool in ipairs(myChar:GetChildren()) do
        if tool:IsA("Tool") then
            local n = string.lower(tool.Name)
            if n:find("gun") or n:find("revolver") or n:find("pistol") then holdingGun = true break end
        end
    end
    if not holdingGun then return end

    local aiming = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
                or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if not aiming then return end

    local best, bestDist = nil, State.AimRange
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and alive(plr) and getRole(plr) == "Murderer" then
            local head = plr.Character and plr.Character:FindFirstChild("Head")
            if head then
                local d = (myHRP.Position - head.Position).Magnitude
                if d < bestDist then
                    bestDist = d
                    best = head
                end
            end
        end
    end
    if best then
        pcall(function()
            cam.CFrame = CFrame.new(cam.CFrame.Position, best.Position + Vector3.new(0, 0.2, 0))
        end)
    end
end))

-- 8) Auto Coin Farm (scan cache ทุก 0.2 วิ / กันตกเหว / หลบฆาตกรและวัตถุขึ้นต้น K)
local COIN_EVADE_DIST = 25
local coinScanTimer = 0

local function coinIsReady(coinItem, part)
    if not part or not part.Parent or not part:IsA("BasePart") then return false end
    if part.Transparency >= 0.95 then return false end
    if part:GetAttribute("Collected") == true then return false end
    if coinItem and coinItem ~= part and coinItem:GetAttribute("Collected") == true then return false end
    return true
end

local function scanCoinContainer()
    CoinCache = {}
    local container = Workspace:FindFirstChild("CoinContainer")
    if not container then
        for _, v in ipairs(Workspace:GetChildren()) do
            local child = v:FindFirstChild("CoinContainer")
            if child then container = child break end
            if string.lower(v.Name):find("coin") then container = v break end
        end
    end
    if not container then return end
    for _, coin in ipairs(container:GetDescendants()) do
        local isCoinThing = coin.Name == "Coin" or coin:FindFirstChild("CoinVisual")
        if not isCoinThing and coin:IsA("BasePart") then
            local n = string.lower(coin.Name)
            local pn = coin.Parent and string.lower(coin.Parent.Name) or ""
            isCoinThing = (n:find("coin") ~= nil or pn:find("coin") ~= nil)
        end
        if isCoinThing then
            local part = coin:IsA("BasePart") and coin or coin:FindFirstChildWhichIsA("BasePart")
            if part then table.insert(CoinCache, { item = coin, part = part }) end
        end
    end
end

addConnection(RunService.Heartbeat:Connect(function(dt)
    if IsDead then return end
    if not State.AutoCoin then return end

    local char = LocalPlayer.Character
    local hrp  = getHRP(char)
    local hum  = getHum(char)
    if not hrp or not hum or hum.Health <= 0 then return end

    pcall(function()
        if hum:GetState() == Enum.HumanoidStateType.Climbing or hum:GetState() == Enum.HumanoidStateType.Seated then
            hum:ChangeState(Enum.HumanoidStateType.Running)
        end
    end)
    pcall(function()
        hrp.AssemblyLinearVelocity  = Vector3.new(0, 0, 0)
        hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
    end)

    -- ระบุฆาตกรที่อยู่ใกล้
    local murdererHRP = nil
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and alive(plr) and getRole(plr) == "Murderer" then
            local mHRP = getHRP(plr.Character)
            if mHRP and (hrp.Position - mHRP.Position).Magnitude <= COIN_EVADE_DIST then
                murdererHRP = mHRP
            end
        end
    end

    -- หลบวัตถุที่ชื่อขึ้นต้น K (มีดตัว K) รัศมี 25 ม.
    local allChars = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character then table.insert(allChars, plr.Character) end
    end
    local threat = nil
    pcall(function()
        local params = OverlapParams.new()
        params.FilterDescendantsInstances = allChars
        params.FilterType = Enum.RaycastFilterType.Exclude
        local parts = Workspace:GetPartBoundsInRadius(hrp.Position, COIN_EVADE_DIST, params)
        local minD = COIN_EVADE_DIST
        for _, part in ipairs(parts) do
            local pName  = string.lower(part.Name)
            local pParent = part.Parent and string.lower(part.Parent.Name) or ""
            if (pName:sub(1, 1) == "k" or pParent:sub(1, 1) == "k") then
                local d = (hrp.Position - part.Position).Magnitude
                if d < minD then
                    minD = d
                    threat = part
                end
            end
        end
    end)

    if threat and threat.Parent then
        pcall(function()
            local away = hrp.Position - threat.Position
            local flat = Vector3.new(away.X, 0, away.Z)
            local dir = flat.Magnitude > 0.001 and flat.Unit or Vector3.new(1, 0, 0)
            local step = math.clamp(38 * (dt or 0.016), 0.4, 4.5)
            local escape = hrp.Position + dir * step
            local rp = RaycastParams.new()
            rp.FilterDescendantsInstances = allChars
            rp.FilterType = Enum.RaycastFilterType.Exclude
            local ground = Workspace:Raycast(escape + Vector3.new(0, 5, 0), Vector3.new(0, -30, 0), rp)
            local safeY = ground and (ground.Position.Y + 2.5) or hrp.Position.Y
            safeY = math.min(safeY, hrp.Position.Y + 2.5)
            hrp.CFrame = CFrame.new(Vector3.new(escape.X, safeY, escape.Z))
        end)
        return
    end

    -- สแกนเหรียญแบบ throttle
    coinScanTimer = coinScanTimer + (dt or 0.016)
    if coinScanTimer >= 0.2 then
        coinScanTimer = 0
        scanCoinContainer()
    end

    local nearest, nearestDist = nil, math.huge
    for _, entry in ipairs(CoinCache) do
        local part = entry.part
        if part and part.Parent and coinIsReady(entry.item, part) then
            local skip = false
            if murdererHRP and (part.Position - murdererHRP.Position).Magnitude <= COIN_EVADE_DIST then
                skip = true
            end
            if not skip then
                local d = (hrp.Position - part.Position).Magnitude
                if d < nearestDist then
                    nearestDist = d
                    nearest = part
                end
            end
        end
    end

    if nearest then
        local rp = RaycastParams.new()
        rp.FilterDescendantsInstances = { char }
        rp.FilterType = Enum.RaycastFilterType.Blacklist
        local ground = Workspace:Raycast(nearest.Position, Vector3.new(0, -50, 0), rp)
        local groundY = ground and ground.Position.Y or (nearest.Position.Y - 3)
        groundY = math.max(groundY, hrp.Position.Y - 14) -- กันตกเหว
        local maxAllowedY = groundY + 2.5
        local targetY = math.min(nearest.Position.Y, maxAllowedY)
        local safeY = math.min(targetY + 0.25, hrp.Position.Y + 2.5)
        local targetPos = Vector3.new(nearest.Position.X, safeY, nearest.Position.Z)

        local delta = targetPos - hrp.Position
        local dist = delta.Magnitude
        local moveSpeed = math.clamp((State.SpeedValue or 25) * 0.75, 16, 42)
        local maxStep = math.max(moveSpeed * (dt or 0.016), 0.2)

        pcall(function()
            if dist <= maxStep or dist <= 3 then
                hrp.CFrame = CFrame.new(targetPos)
            elseif dist > 0.001 then
                local stepPos = hrp.Position + delta.Unit * math.min(maxStep, dist)
                hrp.CFrame = CFrame.new(stepPos)
            end
        end)

        if firetouchinterest and (hrp.Position - nearest.Position).Magnitude <= 7 then
            pcall(function()
                firetouchinterest(hrp, nearest, 0)
                firetouchinterest(hrp, nearest, 1)
            end)
        end
    elseif murdererHRP then
        pcall(function()
            local diff = hrp.Position - murdererHRP.Position
            if diff.Magnitude > 0.001 then
                local fleePos = hrp.Position + diff.Unit * (COIN_EVADE_DIST + 3)
                hrp.CFrame = hrp.CFrame:Lerp(CFrame.new(fleePos), 0.25)
            end
        end)
    else
        local rp = RaycastParams.new()
        rp.FilterDescendantsInstances = { char }
        rp.FilterType = Enum.RaycastFilterType.Blacklist
        local ground = Workspace:Raycast(hrp.Position, Vector3.new(0, -20, 0), rp)
        if ground then
            local safeCF = CFrame.new(ground.Position + Vector3.new(0, 2.0, 0))
            pcall(function() hrp.CFrame = hrp.CFrame:Lerp(safeCF, 0.2) end)
        end
    end
end))

--// ================= UI HELPERS =================
local function makeDraggable(frame, dragArea)
    local dragging, dragInput, dragStart, startPos
    addConnection(dragArea.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            pcall(function()
                local changedConn
                changedConn = input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                        -- ตัด connection นี้ทันที กันสะสมทุกครั้งที่ลาก
                        pcall(function() changedConn:Disconnect() end)
                    end
                end)
                addConnection(changedConn)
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

--// ================= UI BUILD =================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MM2_APEX_V6"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
    if gethui then ScreenGui.Parent = gethui()
    else ScreenGui.Parent = game:GetService("CoreGui") end
end)
_G.MM2_GUI = ScreenGui

-- ไอคอนลอย (ลากได้ / กดเปิดปิด)
local Icon = Instance.new("TextButton")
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
local icCorner = Instance.new("UICorner"); icCorner.CornerRadius = UDim.new(0, 12); icCorner.Parent = Icon
local icStroke = Instance.new("UIStroke"); icStroke.Color = Color3.fromRGB(255, 60, 60); icStroke.Thickness = 1.5; icStroke.Parent = Icon
makeDraggable(Icon, Icon)

-- หน้าต่างหลัก
local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 360, 0, 430)
Main.Position = UDim2.new(0.5, -180, 0.5, -215)
Main.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
Main.BorderSizePixel = 0
Main.Visible = false
Main.Parent = ScreenGui
local mainCorner = Instance.new("UICorner"); mainCorner.CornerRadius = UDim.new(0, 12); mainCorner.Parent = Main
local mainStroke = Instance.new("UIStroke"); mainStroke.Color = Color3.fromRGB(80, 80, 120); mainStroke.Thickness = 1; mainStroke.Parent = Main

local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 42)
TitleBar.BackgroundColor3 = Color3.fromRGB(28, 28, 42)
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Main
local tbCorner = Instance.new("UICorner"); tbCorner.CornerRadius = UDim.new(0, 12); tbCorner.Parent = TitleBar
local tbCover = Instance.new("Frame")
tbCover.Size = UDim2.new(1, 0, 0.5, 0)
tbCover.Position = UDim2.new(0, 0, 0.5, 0)
tbCover.BackgroundColor3 = Color3.fromRGB(28, 28, 42)
tbCover.BorderSizePixel = 0
tbCover.Parent = TitleBar
makeDraggable(Main, TitleBar)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -60, 1, 0)
Title.Position = UDim2.new(0, 14, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "MM2 APEX V6"
Title.Font = Enum.Font.GothamBold
Title.TextSize = 15
Title.TextColor3 = Color3.fromRGB(255, 70, 70)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TitleBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -36, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "X"
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.AutoButtonColor = false
CloseBtn.Parent = TitleBar
local clCorner = Instance.new("UICorner"); clCorner.CornerRadius = UDim.new(0, 6); clCorner.Parent = CloseBtn
addConnection(CloseBtn.MouseEnter:Connect(function()
    TweenService:Create(CloseBtn, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(255, 70, 70)}):Play()
end))
addConnection(CloseBtn.MouseLeave:Connect(function()
    TweenService:Create(CloseBtn, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(220, 50, 50)}):Play()
end))

local Content = Instance.new("ScrollingFrame")
Content.Size = UDim2.new(1, -16, 1, -54)
Content.Position = UDim2.new(0, 8, 0, 48)
Content.BackgroundTransparency = 1
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 3
Content.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 140)
Content.CanvasSize = UDim2.new(0, 0, 0, 0)
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.Parent = Main
local cLayout = Instance.new("UIListLayout"); cLayout.Padding = UDim.new(0, 6); cLayout.SortOrder = Enum.SortOrder.LayoutOrder; cLayout.Parent = Content
local cPad = Instance.new("UIPadding"); cPad.PaddingBottom = UDim.new(0, 8); cPad.Parent = Content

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
end

local function createToggle(name, stateKey, color)
    yIndex = yIndex + 1
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 36)
    row.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
    row.BorderSizePixel = 0
    row.LayoutOrder = yIndex
    row.Parent = Content
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 6); rc.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -62, 1, 0)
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
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(1, 0); tc.Parent = toggle

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = UDim2.new(0, 3, 0.5, -8)
    knob.BackgroundColor3 = Color3.fromRGB(220, 220, 220)
    knob.BorderSizePixel = 0
    knob.Parent = toggle
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1, 0); kc.Parent = knob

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
    addConnection(toggle.MouseButton1Click:Connect(function()
        State[stateKey] = not State[stateKey]
        updateVisual()
        if stateKey == "ESP" and not State.ESP then clearHighlights() end
        -- ปิด Speed ต้องคืนความเร็วปกติทันที (ไม่งั้นเร็วค้างจนรีสปอว์น)
        if stateKey == "Speed" and not State.Speed then
            pcall(function()
                local h = getHum(LocalPlayer.Character)
                if h then h.WalkSpeed = 16 end
            end)
        end
    end))
    updateVisual()
    return row
end

local function createSlider(name, stateKey, minVal, maxVal, suffix)
    yIndex = yIndex + 1
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 46)
    row.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
    row.BorderSizePixel = 0
    row.LayoutOrder = yIndex
    row.Parent = Content
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 6); rc.Parent = row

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
    track.Position = UDim2.new(0, 10, 0, 30)
    track.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
    track.BorderSizePixel = 0
    track.Parent = row
    local trc = Instance.new("UICorner"); trc.CornerRadius = UDim.new(1, 0); trc.Parent = track

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(255, 120, 60)
    fill.BorderSizePixel = 0
    fill.Parent = track
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

    local knob = Instance.new("TextButton")
    knob.Size = UDim2.new(0, 14, 0, 14)
    knob.Position = UDim2.new(0, -4, 0.5, -7)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.Text = ""
    knob.AutoButtonColor = false
    knob.Parent = track
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1, 0); kc.Parent = knob

    local function setFromX(absX)
        local tPos = track.AbsolutePosition.X
        local tSize = track.AbsoluteSize.X
        if not tSize or tSize <= 0 then return end
        local p = math.clamp((absX - tPos) / tSize, 0, 1)
        local val = math.floor(minVal + (maxVal - minVal) * p + 0.5)
        State[stateKey] = val
        valLbl.Text = tostring(val) .. (suffix or "")
        fill.Size = UDim2.new(p, 0, 1, 0)
        knob.Position = UDim2.new(p, -7, 0.5, -7)
    end

    local dragging = false
    addConnection(knob.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = true end
    end))
    addConnection(track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end))
    addConnection(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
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

-- ====== BUILD SECTIONS ======
sectionLabel("● ทั่วไป")
createToggle("Anti-AFK (กันหลุดจากเกม)", "AntiAFK", Color3.fromRGB(100, 200, 255))

sectionLabel("● ต่อสู้")
createToggle("Aura Kill (ฆาตกรถือมีด)", "Aura", Color3.fromRGB(255, 80, 80))
createSlider("ระยะ Aura", "AuraRange", 10, 500, " ม.")
createToggle("Sheriff Aimbot (ล็อกฆาตกร)", "Aimbot", Color3.fromRGB(120, 220, 255))
createSlider("ระยะ Aimbot", "AimRange", 20, 300, " ม.")

sectionLabel("● ปั่นผู้เล่น (God Fling)")
createToggle("ปั่นฆาตกร", "FlingMurderer", Color3.fromRGB(255, 60, 60))
createToggle("ปั่นนายอำเภอ", "FlingSheriff", Color3.fromRGB(60, 140, 255))
createToggle("ปั่นคนบริสุทธิ์", "FlingInnocent", Color3.fromRGB(60, 220, 100))

-- แถบเลือกเป้าหมายเฉพาะคน
yIndex = yIndex + 1
local TargetRow = Instance.new("Frame")
TargetRow.Size = UDim2.new(1, 0, 0, 40)
TargetRow.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
TargetRow.BorderSizePixel = 0
TargetRow.LayoutOrder = yIndex
TargetRow.Parent = Content
local tCorner = Instance.new("UICorner"); tCorner.CornerRadius = UDim.new(0, 6); tCorner.Parent = TargetRow

local TargetLbl = Instance.new("TextLabel")
TargetLbl.Size = UDim2.new(0, 56, 1, 0)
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
DropBtn.Position = UDim2.new(0, 66, 0.5, -13)
DropBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
DropBtn.BorderSizePixel = 0
DropBtn.Text = "เลือกผู้เล่น..."
DropBtn.Font = Enum.Font.Gotham
DropBtn.TextSize = 12
DropBtn.TextColor3 = Color3.fromRGB(200, 200, 220)
DropBtn.AutoButtonColor = false
DropBtn.Parent = TargetRow
local dCorner = Instance.new("UICorner"); dCorner.CornerRadius = UDim.new(0, 5); dCorner.Parent = DropBtn

local FlingBtn = Instance.new("TextButton")
FlingBtn.Size = UDim2.new(0, 60, 0, 26)
FlingBtn.Position = UDim2.new(1, -66, 0.5, -13)
FlingBtn.BackgroundColor3 = Color3.fromRGB(180, 60, 200)
FlingBtn.BorderSizePixel = 0
FlingBtn.Text = "ปั่น"
FlingBtn.Font = Enum.Font.GothamBold
FlingBtn.TextSize = 11
FlingBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
FlingBtn.AutoButtonColor = false
FlingBtn.Parent = TargetRow
local fCorner = Instance.new("UICorner"); fCorner.CornerRadius = UDim.new(0, 5); fCorner.Parent = FlingBtn

addConnection(FlingBtn.MouseButton1Click:Connect(function()
    if not State.SelectedTarget then
        -- กดปั่นโดยยังไม่เลือกใคร ให้แจ้งบนปุ่มเลือกชั่วคราว
        DropBtn.Text = "เลือกเป้าหมายก่อน!"
        task.delay(1.5, function()
            if not State.SelectedTarget then DropBtn.Text = "เลือกผู้เล่น..." end
        end)
        return
    end
    local plr = Players:FindFirstChild(State.SelectedTarget)
    if not plr then return end
    task.spawn(function()
        for _ = 1, 30 do
            if IsDead then break end
            if not alive(plr) then break end
            godFling(getHRP(plr.Character))
            task.wait(0.03)
        end
    end)
end))

-- Dropdown list (parent = Main เพื่อไม่ถูก ScrollingFrame ตัด)
local DropList = Instance.new("Frame")
DropList.Size = UDim2.new(0, 200, 0, 110)
DropList.Position = UDim2.new(0, 66, 0, 180)
DropList.BackgroundColor3 = Color3.fromRGB(40, 40, 58)
DropList.BorderSizePixel = 0
DropList.Visible = false
DropList.ZIndex = 50
DropList.Parent = Main
local dlCorner = Instance.new("UICorner"); dlCorner.CornerRadius = UDim.new(0, 6); dlCorner.Parent = DropList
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
local dlLayout = Instance.new("UIListLayout"); dlLayout.Padding = UDim.new(0, 2); dlLayout.Parent = DropScroll

local function positionDropList()
    local aPos = DropBtn.AbsolutePosition
    local mPos = Main.AbsolutePosition
    DropList.Position = UDim2.new(0, aPos.X - mPos.X, 0, aPos.Y - mPos.Y + DropBtn.AbsoluteSize.Y + 4)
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
            addConnection(btn.MouseButton1Click:Connect(function()
                State.SelectedTarget = plr.Name
                DropBtn.Text = plr.Name
                DropList.Visible = false
            end))
        end
    end
end

addConnection(DropBtn.MouseButton1Click:Connect(function()
    DropList.Visible = not DropList.Visible
    if DropList.Visible then
        positionDropList()
        refreshDropList()
    end
end))
addConnection(Players.PlayerAdded:Connect(function() task.wait(1) if DropList.Visible then refreshDropList() end end))
addConnection(Players.PlayerRemoving:Connect(function(plr)
    -- เป้าหมายที่เลือกไว้ออกจากเกม ต้องเคลียร์ค่าค้างและอัปเดตรายชื่อ
    if State.SelectedTarget == plr.Name then
        State.SelectedTarget = nil
        DropBtn.Text = "เลือกผู้เล่น..."
    end
    task.wait(0.5)
    if DropList.Visible then refreshDropList() end
end))

sectionLabel("● ฟาร์ม")
createToggle("ฟาร์มเหรียญอัตโนมัติ (หลบ 25 ม.)", "AutoCoin", Color3.fromRGB(255, 215, 0))

sectionLabel("● มองทะลุ (ESP)")
createToggle("แสดงตัวละครตามบทบาท", "ESP", Color3.fromRGB(160, 80, 255))

sectionLabel("● ตัวละคร")
createToggle("เดินทะลุกำแพง (Noclip)", "Noclip", Color3.fromRGB(255, 180, 40))
createToggle("เพิ่มความเร็ววิ่ง", "Speed", Color3.fromRGB(80, 220, 200))
createSlider("ระดับความเร็ว", "SpeedValue", 16, 200, "")

-- ====== ICON / WINDOW TOGGLE LOGIC ======
local uiOpen = false
local pressTime, pressPos = nil, nil
addConnection(Icon.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        pressTime = tick()
        pressPos  = input.Position
    end
end))
addConnection(Icon.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if pressTime and pressPos then
            local dur = tick() - pressTime
            local moved = (input.Position - pressPos).Magnitude
            if dur < 0.35 and moved < 6 then
                uiOpen = not uiOpen
                Main.Visible = uiOpen
            end
            pressTime, pressPos = nil, nil
        end
    end
end))
addConnection(Icon.MouseEnter:Connect(function()
    TweenService:Create(Icon, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(40, 40, 55)}):Play()
end))
addConnection(Icon.MouseLeave:Connect(function()
    TweenService:Create(Icon, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(20, 20, 28)}):Play()
end))
addConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        uiOpen = not uiOpen
        Main.Visible = uiOpen
    end
end))

-- ====== FULL CLEANUP (ปุ่ม X ปิดทุกอย่างจริง) ======
local function fullCleanup()
    IsDead = true
    for k, v in pairs(State) do
        if type(v) == "boolean" then State[k] = false end
    end
    clearHighlights()
    pcall(function()
        for part, canCollide in pairs(OriginalCollide) do
            if part and part.Parent then part.CanCollide = canCollide end
        end
        for part in pairs(OriginalCollide) do OriginalCollide[part] = nil end
    end)
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    Connections = {}
    for plr in pairs(RoleCache) do RoleCache[plr] = nil end
    CoinCache = {}
    pcall(function()
        local hum = getHum(LocalPlayer.Character)
        if hum then hum.WalkSpeed = 16 end
    end)
    task.wait(0.05)
    pcall(function() ScreenGui:Destroy() end)
    _G.MM2_GUI = nil
    _G.MM2_Cleanup = nil
end

addConnection(CloseBtn.MouseButton1Click:Connect(fullCleanup))
_G.MM2_Cleanup = fullCleanup

print("[MM2 APEX V6] โหลดสำเร็จ — กดไอคอน M หรือ RightShift เพื่อเปิด UI")
