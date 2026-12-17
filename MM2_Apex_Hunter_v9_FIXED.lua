--[[
    ============================================================
    MURDER MYSTERY 2 - APEX HUNTER EDITION (Thai UI - Mobile Build)
    ฟีเจอร์เด่น:
    - Unified Noclip: เปิดอัตโนมัติทุกฟีเจอร์ที่เคลื่อนที่ (ฟาร์ม/วาป/Sheriffบิน/Fling) คืนค่าอัตโนมัติ
    - Safe Auto Coin Farm: นับเหรียญที่เก็บได้จริง 1 ต่อ 1, หลบฆาตกร/มีด, ดิ่งลงจากหลังคาได้, กันติดที่สูง
    - Auto Roof Warp: วาปครั้งเดียวต่อรอบเมื่อเก็บครบเป้า (ค่าเริ่ม 40) พักบนหลังคา 3 วิ แล้วลงเก็บต่อ
    - Auto Respawn: รีสปอร์นเมื่อเก็บเหรียญครบตามสไลเดอร์
    - Sheriff: Auto Shoot + Wallbang + บินเหนือหัว Murder
    - ESP Highlight + Tracers (ฆาตกรแดง / อำเภอน้ำเงิน)
    - Fling (Murderer / Sheriff / Innocent) + Speed Boost + Anti-AFK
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
    -- ✅ เพิ่ม: ระบบนายอำเภอ (Sheriff)
    SheriffShoot   = false, -- ยิงฆาตกรอัตโนมัติ
    SheriffWallBang= true,  -- ยิงทะลุกำแพง/สิ่งกีดขวาง (ไม่เช็คสายตา)
    SheriffFlyAbove= false, -- บินขึ้นเหนือหัว Murder แล้วยิง
    -- ✅ เพิ่ม: วาปขึ้นที่สูงเมื่อเหรียญครบเป้าหมาย
    AutoWarpRoof   = false,
    CoinThreshold  = 40,    -- เหรียญที่จะวัดว่า "ครบเป๋า" (เกมเต็มจริง 40 เหรียญ/รอบ)
    RoofHeight     = 38,    -- ระดับความสูงที่วาฬขึ้น (หน่วย Stud)
    -- ✅ เพิ่ม: เส้นชี้เป้า (Tracers)
    Tracers        = false, -- ฆาตกร = เส้นแดง, นายอำเภอ = เส้นน้ำเงิน
    -- ✅ เพิ่ม: รีสปอร์นอัตโนมัติเมื่อเหรียญครบ
    AutoRespawn    = false,
    RespawnThreshold = 40,  -- เกมเต็มจริงได้ 40 เหรียญ/รอบ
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
local function hookCharAdded(plr)
    addConnection(plr.CharacterAdded:Connect(function(char)
        RoleCache[plr] = nil
        if plr == LocalPlayer then
            IsDead = false
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                -- ✅ ตั้ง IsDead ทันทีเมื่อตาย เพื่อไม่ให้ลูปเดินขณะหายใจไม่อยู่
                addConnection(hum.Died:Connect(function() IsDead = true end))
                task.wait(0.2)
                if State.Speed then
                    pcall(function() hum.WalkSpeed = State.SpeedValue end)
                end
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
    pcall(function()
        spinAngle = spinAngle + 180
        local offset = Vector3.new(
            math.cos(math.rad(spinAngle)) * 1.2,
            0.5,
            math.sin(math.rad(spinAngle)) * 1.2
        )
        myHRP.CFrame = targetHRP.CFrame + offset
        -- ✅ ใช้สมบัติสมัยใหม่ (รองรับ executor ปัจจุบัน) + เก็บ fallback แบบเก่าไว้เผื่อ
        pcall(function() myHRP.AssemblyLinearVelocity = Vector3.new(0, 50, 0) end)
        pcall(function() myHRP.AssemblyAngularVelocity = Vector3.new(0, 999999, 0) end)
        local tv = Vector3.new(math.random(-9999999, 9999999), 9999999, math.random(-9999999, 9999999))
        local tr = Vector3.new(math.random(-9999999, 9999999), 9999999, math.random(-9999999, 9999999))
        pcall(function() targetHRP.AssemblyLinearVelocity = tv end)
        pcall(function() targetHRP.AssemblyAngularVelocity = tr end)
    end)
end

--// AURA KILL & AUTO-EQUIP SYSTEM
local function getAndEquipKnife()
    local myChar = LocalPlayer.Character
    if not myChar then return nil end
    
    local function findKnife(container)
        if not container then return nil end
        local fallback = nil
        for _, tool in ipairs(container:GetChildren()) do
            if tool:IsA("Tool") then
                local nm = tool.Name:lower()
                if nm:find("knife") or nm:find("blade") or nm:find("dagger") or nm:find("cuchillo") then
                    return tool
                end
                if not (nm:find("gun") or nm:find("revolver")) then
                    fallback = fallback or tool
                end
            end
        end
        return fallback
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
            myHRP.CFrame = CFrame.lookAt(abovePos, strikePart.Position)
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

--// TRACERS (Drawing API) — ฆาตกร = เส้นแดง / นายอำเภอ = เส้นน้ำเงิน
local TRACER_COLORS = {
    Murderer = Color3.fromRGB(255, 45, 45),
    Sheriff  = Color3.fromRGB(45, 120, 255),
}

local TracerObjects = {}
local TracerSupported = false
pcall(function()
    if Drawing and Drawing.new then
        local probe = Drawing.new("Line")
        if probe then
            TracerSupported = true
            pcall(function() probe:Remove() end)
        end
    end
end)

local function clearTracers()
    for plr, obj in pairs(TracerObjects) do
        pcall(function()
            obj.Visible = false
            obj:Remove()
        end)
        TracerObjects[plr] = nil
    end
end

local function getTracer(plr)
    local obj = TracerObjects[plr]
    if obj then return obj end
    local made = nil
    pcall(function()
        made = Drawing.new("Line")
        if made then
            made.Thickness = 2
            made.Transparency = 0.9
            made.Visible = false
        end
    end)
    if made then TracerObjects[plr] = made end
    return made
end

local function updateTracers()
    if not State.Tracers or not TracerSupported then
        if next(TracerObjects) ~= nil then clearTracers() end
        return
    end
    local cam = Workspace.CurrentCamera
    if not cam then return end

    local viewSize = cam.ViewportSize
    local origin = Vector2.new(viewSize.X * 0.5, viewSize.Y - 6)

    -- จุดเริ่มเส้น = ตัวเราเอง (มุมมองบุคคลที่ 1 จะเริ่มจากกลางจอ)
    local myHRP = getHRP(LocalPlayer.Character)
    if myHRP then
        local okS, sp = pcall(function()
            return cam:WorldToViewportPoint(myHRP.Position - Vector3.new(0, 2.5, 0))
        end)
        if okS and sp and sp.Z > 0 then
            origin = Vector2.new(sp.X, math.clamp(sp.Y, 0, viewSize.Y - 4))
        end
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local obj = TracerObjects[plr]
            local role = (plr.Character and alive(plr)) and getRole(plr) or nil
            local color = role and TRACER_COLORS[role] or nil
            local targetHRP = color and getHRP(plr.Character) or nil
            local shown = false

            if color and targetHRP then
                local okP, sp = pcall(function()
                    return cam:WorldToViewportPoint(targetHRP.Position)
                end)
                if okP and sp and sp.Z > 0
                    and sp.X > -50 and sp.X < viewSize.X + 50
                    and sp.Y > -50 and sp.Y < viewSize.Y + 50 then
                    obj = obj or getTracer(plr)
                    if obj then
                        pcall(function()
                            obj.From = origin
                            obj.To = Vector2.new(sp.X, sp.Y)
                            obj.Color = color
                            obj.Visible = true
                        end)
                        shown = true
                    end
                end
            end

            if not shown and obj then
                pcall(function() obj.Visible = false end)
            end
        end
    end

    -- เก็บกวาดเส้นของผู้เล่นที่ออกจากเกมไปแล้ว
    for plr, obj in pairs(TracerObjects) do
        if not plr.Parent then
            pcall(function()
                obj.Visible = false
                obj:Remove()
            end)
            TracerObjects[plr] = nil
        end
    end
end

--// LOOPS
local OriginalCanCollide = {}

-- ✅ ตัวนับ/สถานะฟาร์ม (ต้องประกาศก่อนลูป noclip เพราะใช้ร่วมกัน)
local FarmCoinCount  = 0
local FarmTouched    = {}
local FarmContainer  = nil
local FarmCurrentChar= nil
local RoofWarpDone   = false
local RoofHoldUntil  = 0
local RoofWarpChar   = nil

-- ✅ เงื่อนไขที่ต้องเปิด Noclip ทั้งตัว รวมทุกฟีเจอร์ที่เคลื่อนที่ผ่านที่แคบ/สูง
local function noclipActive()
    if State.Noclip then return true end
    if State.FlingMurderer or State.FlingSheriff or State.FlingInnocent then return true end
    if State.AutoCoin then return true end
    if State.AutoWarpRoof then return true end
    if State.SheriffFlyAbove then return true end
    if tick() < RoofHoldUntil then return true end
    return false
end

-- ✅ ปิดการชนของทุกชิ้นส่วนในตัว (บันทึกค่าเดิมไว้คืนตอนปิด)
local function applyNoclipOnce(char)
    if not char then return end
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

addConnection(RunService.Stepped:Connect(function()
    if IsDead then return end
    local char = LocalPlayer.Character
    if noclipActive() then
        applyNoclipOnce(char)
    elseif next(OriginalCanCollide) ~= nil then
        for part, canCollide in pairs(OriginalCanCollide) do
            if part and part.Parent then
                pcall(function() part.CanCollide = canCollide end)
            end
        end
        table.clear(OriginalCanCollide)
        -- กันชิ้นส่วนใหม่ที่ไม่ถูกบันทึกแต่ถูกปิดชนไว้หลงเหลืออยู่
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide == false then
                    local ancestorTool = part:FindFirstAncestorOfClass("Tool")
                    if not ancestorTool then
                        pcall(function() part.CanCollide = true end)
                    end
                end
            end
        end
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
    -- ✅ เส้นชี้เป้าอัปเดตทุก 2 เฟรม (ลื่นพอ แต่ไม่กินแรงเครื่องมือถือ)
    if _G._espTick % 2 == 0 then
        updateTracers()
    end
end))

-- AURA KILL LOOP
addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not State.Aura then return end
    if getRole(LocalPlayer) ~= "Murderer" then return end

    if not _G._auraTick then _G._auraTick = 0 end
    _G._auraTick = _G._auraTick + 1
    if _G._auraTick % 6 ~= 0 then return end

    local myChar = LocalPlayer.Character
    if myChar then
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local hasAnyTool = myChar:FindFirstChildOfClass("Tool") or (bp and bp:FindFirstChildOfClass("Tool"))
        
        if hasAnyTool then
            getAndEquipKnife()
            local myHRP = getHRP(myChar)
            if myHRP then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer and alive(plr) then
                        local tChar = plr.Character
                        local tHRP = getHRP(tChar)
                        if tHRP then
                            local dist = (myHRP.Position - tHRP.Position).Magnitude
                            if dist <= State.AuraRange then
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

local function isCoinReady(coinItem, part)
    if not part or not part.Parent or not part:IsA("BasePart") then return false end
    if part.Transparency >= 0.98 then return false end
    if part:GetAttribute("Collected") == true then return false end
    if coinItem and coinItem ~= part then
        if coinItem:GetAttribute("Collected") == true then return false end
        local visual = coinItem:FindFirstChild("CoinVisual")
        if visual and visual:IsA("BasePart") and visual.Transparency >= 0.98 then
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
                -- ✅ กันจับชิ้นส่วนแมพผิด: ภัยมีดต้องลอย/ไม่ยึด และมีขนาดเล็กเท่านั้น
                if matchK and (not part.Anchored) and part.Size.Magnitude <= 7 then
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

-- คงชื่อเดิมไว้เรียกใช้ในฟาร์ม (ตัวจริงอยู่ที่ applyNoclipOnce)
local function applyFullBodyNoclipForCoin(char)
    applyNoclipOnce(char)
end

-- ✅ แคชสำหรับสแกนแบบถี่ห่าง (กันแลคบนมือถือ) ไม่สแกนทุกเฟรม
local CoinCache = { LastScan = 0, Coin = nil, Threat = nil, ThreatLast = 0, Container = nil }

addConnection(RunService.Heartbeat:Connect(function(deltaTime)
    if IsDead then return end
    if not State.AutoCoin then
        CoinCache.Coin = nil
        CoinCache.Threat = nil
        return
    end
    -- ✅ ถ้าโหมดบินเหนือหัว Sheriff ทำงานอยู่ ห้ามลูปฟาร์มแย่ง CFrame กัน
    if State.SheriffFlyAbove then return end

    local char = LocalPlayer.Character
    if not char then return end
    local hrp = getHRP(char)
    local hum = getHum(char)
    if not hrp or not hum or hum.Health <= 0 then return end

    -- ✅ ตัวละครใหม่ (เกิดใหม่/รีสปอร์น) = นับเหรียญรอบใหม่ทันที
    if char ~= FarmCurrentChar then
        FarmCurrentChar = char
        FarmCoinCount   = 0
        FarmTouched     = {}
        FarmContainer   = nil
        RoofWarpDone    = false
        LastWarpAt      = 0
    end

    -- ✅ เพิ่งวาปขึ้นหลังคา: พักบนหลังคา 3 วิ แล้วค่อยลงไปเก็บเหรียญต่อ
    if tick() < RoofHoldUntil then
        hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
        return
    end

    -- ✅ เปิด Noclip ทั้งตัว (หัวจรดเท้า) ทันทีเมื่อฟาร์มเหรียญทำงาน เพื่อไม่ให้หัว/เท้า/แขนขาติดกำแพงหรือขอบ
    applyFullBodyNoclipForCoin(char)
    pcall(function()
        if hum:GetState() == Enum.HumanoidStateType.Climbing or hum:GetState() == Enum.HumanoidStateType.Seated then
            hum:ChangeState(Enum.HumanoidStateType.Running)
        end
    end)

    hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
    hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)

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

    -- ✅ สแกนภัยมีด/K แบบ throttle ทุก 0.2 วินาที (ไม่เรียก OverlapParams ทุกเฟรม)
    if tick() - CoinCache.ThreatLast > 0.2 then
        CoinCache.ThreatLast = tick()
        CoinCache.Threat = scanNearbyKThreat(hrp.Position, COIN_EVADE_DIST, allPlayerChars)
    end
    local kThreatPart = CoinCache.Threat
    if kThreatPart and kThreatPart.Parent and kThreatPart.Position then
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

    -- ✅ ค้นกล่องเหรียญใหม่ทุกรอบสแกน (ไม่ผูกติดกับโฟลเดอร์ผิด/ว่าง)
    local coinContainer = Workspace:FindFirstChild("CoinContainer") or Workspace:FindFirstChild("Normal")
    if not coinContainer then
        for _, v in ipairs(Workspace:GetChildren()) do
            if v:FindFirstChild("CoinContainer") or tostring(v.Name):lower():find("coin") then
                coinContainer = v:FindFirstChild("CoinContainer") or v
                break
            end
        end
    end

    if coinContainer then
        -- ✅ ขึ้นรอบใหม่ (กล่องเหรียญถูกสร้างใหม่) = รีเซ็ตตัวนับ ไม่ให้ยอดข้ามรอบมาปนกัน
        if coinContainer ~= FarmContainer then
            FarmContainer = coinContainer
            FarmCoinCount = 0
            FarmTouched   = {}
            RoofWarpDone  = false
        end

        -- ตรวจเหรียญที่แคชไว้แบบเบา ๆ ก่อน ถ้าหาย/เก็บแล้วค่อยสแกนใหม่
        local cached = CoinCache.Coin
        -- เช็คเฉพาะที่จำเป็น: หายไป/ไม่ใช่ชิ้นส่วน/ถูกเก็บแล้ว (ไม่ใช้ Transparency กันเหรียญใหม่โดนผิด)
        if cached and (not cached:IsA("BasePart") or not cached.Parent or not cached.Position or cached:GetAttribute("Collected") == true) then
            cached = nil
            CoinCache.Coin = nil
        end

        if not cached and tick() - CoinCache.LastScan > 0.22 then
            CoinCache.LastScan = tick()
            local nearestCoin, shortestDist = nil, math.huge

            for _, coin in ipairs(coinContainer:GetDescendants()) do
                local visual = coin:FindFirstChild("CoinVisual")
                -- ✅ กล่องนี้มีแต่เหรียญ จึงรับ BasePart ทุกชิ้น ใช้ Visual เมื่อมี
                local coinPart = nil
                if coin:IsA("BasePart") then
                    coinPart = visual or coin
                elseif visual and visual:IsA("BasePart") then
                    coinPart = visual
                end
                if coinPart and coinPart:IsA("BasePart") and coinPart.Position then
                    if isCoinReady(visual or coin, coinPart) then
                        local skipThisCoin = false
                        if murdererHRP and (coinPart.Position - murdererHRP.Position).Magnitude <= COIN_EVADE_DIST then
                            skipThisCoin = true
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
            end
            CoinCache.Coin = nearestCoin
        end
        local nearestCoin = cached or CoinCache.Coin

        if nearestCoin and nearestCoin.Parent and nearestCoin.Position then
            local raycastParams = RaycastParams.new()
            raycastParams.FilterDescendantsInstances = {char}
            raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
            local groundRay = Workspace:Raycast(nearestCoin.Position, Vector3.new(0, -50, 0), raycastParams)
            local groundY = groundRay and groundRay.Position.Y or (nearestCoin.Position.Y - 3)
            
            local maxAllowedY = groundY + 2.5
            local targetY = math.min(nearestCoin.Position.Y, maxAllowedY)
            -- ✅ แก้ไม่ให้ลอยฟ้าและกันโดนเตะ Invalid position (Error Code: 267): จำกัดระยะก้าวต่อเฟรม + ความสูงปลอดภัย
            local safeTargetY = math.min(targetY + 0.25, hrp.Position.Y + 2.5)
            local targetPos = Vector3.new(nearestCoin.Position.X, safeTargetY, nearestCoin.Position.Z)
            
            local deltaVec = targetPos - hrp.Position
            local distToTarget = deltaVec.Magnitude
            local moveSpeed = math.clamp((State.SpeedValue or 25) * 0.75, 16, 42)
            local maxStep = math.max(moveSpeed * (deltaTime or 0.016), 0.2)

            -- ✅ ถ้าอยู่สูงกว่าเป้ามาก (เช่น เพิ่งวาปขึ้นหลังคา) ให้ดิ่งลงพร้อมเลื้อยเข้าเป้า
            local heightAbove = hrp.Position.Y - targetPos.Y
            if heightAbove > 5 then
                local dropStep = math.min(heightAbove, math.max(moveSpeed * (deltaTime or 0.016) * 4, 4))
                local flat = Vector3.new(deltaVec.X, 0, deltaVec.Z)
                local hStep = (flat.Magnitude > 0.1) and (flat.Unit * math.min(maxStep * 2, flat.Magnitude)) or Vector3.new(0, 0, 0)
                hrp.CFrame = CFrame.new(hrp.Position + Vector3.new(hStep.X, -dropStep, hStep.Z))
            elseif distToTarget <= maxStep or distToTarget <= 3 then
                hrp.CFrame = CFrame.new(targetPos)
            elseif distToTarget > 0.001 then
                local stepPos = hrp.Position + (deltaVec.Unit * math.min(maxStep, distToTarget))
                hrp.CFrame = CFrame.new(stepPos)
            end

            if (hrp.Position - nearestCoin.Position).Magnitude <= 7 then
                -- ✅ นับเฉพาะเหรียญที่ยังไม่เคยนับ (1 เหรียญ = 1 ครั้ง)
                if not FarmTouched[nearestCoin] then
                    FarmTouched[nearestCoin] = true
                    FarmCoinCount = FarmCoinCount + 1
                end
                if firetouchinterest then
                    pcall(function()
                        firetouchinterest(hrp, nearestCoin, 0)
                        firetouchinterest(hrp, nearestCoin, 1)
                    end)
                end
            end
        elseif murdererHRP then
            local diff = hrp.Position - murdererHRP.Position
            if diff.Magnitude > 0.001 then
                local fleeDir = diff.Unit
                local fleePos = hrp.Position + (fleeDir * (COIN_EVADE_DIST + 3))
                hrp.CFrame = hrp.CFrame:Lerp(CFrame.new(fleePos), 0.25)
            end
        else
            -- ✅ ไม่มีเหรียญที่เลือกไว้: ถ้าตัวอยู่สูง (หลังคา) ให้ดิ่งลงก่อน แล้วค่อยเดินเข้าแปลงเหรียญ
            local refY = hrp.Position.Y - 10
            pcall(function()
                if coinContainer:IsA("Model") then
                    local boxCF = coinContainer:GetBoundingBox()
                    if boxCF then refY = boxCF.Position.Y - 2 end
                elseif coinContainer:IsA("BasePart") then
                    refY = coinContainer.Position.Y - 2
                end
            end)
            local raycastParams = RaycastParams.new()
            raycastParams.FilterDescendantsInstances = {char}
            raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
            local deepHit = Workspace:Raycast(hrp.Position, Vector3.new(0, -160, 0), raycastParams)
            if deepHit then refY = math.min(refY, deepHit.Position.Y) end

            local descended = false
            if (hrp.Position.Y - refY) > 6 then
                local dropStep = math.min(hrp.Position.Y - refY - 4, 4)
                hrp.CFrame = CFrame.new(Vector3.new(hrp.Position.X, hrp.Position.Y - dropStep, hrp.Position.Z))
                descended = true
            end

            -- เดินเข้าหากลางแปลงเหรียญ (แนวนอน)
            local wandered = false
            if not descended then
                pcall(function()
                    local boxCF = nil
                    if coinContainer:IsA("Model") then
                        boxCF = coinContainer:GetBoundingBox()
                    elseif coinContainer:IsA("BasePart") then
                        boxCF = coinContainer.CFrame
                    end
                    if boxCF then
                        local dir = Vector3.new(boxCF.Position.X - hrp.Position.X, 0, boxCF.Position.Z - hrp.Position.Z)
                        if dir.Magnitude > 4 then
                            local step = math.clamp((State.SpeedValue or 25) * 0.75 * (deltaTime or 0.016), 0.2, 2)
                            hrp.CFrame = CFrame.new(hrp.Position + dir.Unit * step)
                            wandered = true
                        end
                    end
                end)
            end

            if not descended and not wandered then
                local raycastResult = Workspace:Raycast(hrp.Position, Vector3.new(0, -20, 0), raycastParams)
                if raycastResult then
                    local groundPos = raycastResult.Position + Vector3.new(0, 2.0, 0)
                    hrp.CFrame = hrp.CFrame:Lerp(CFrame.new(groundPos), 0.2)
                end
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

-- ============================================================
-- ✅ SHERIFF SYSTEM: ยิงฆาตกรอัตโนมัติ + ยิงทะลุ (Wallbang) + บินเหนือหัว
-- ============================================================
local SheriffLastFire = 0

-- หาเครื่องยิงปืน (รองรับทุกชื่อสกิน: gun/revolver/pistol/sheriff)
local function findGunTool()
    local char = LocalPlayer.Character
    if not char then return nil end
    local pool = {}
    for _, t in ipairs(char:GetChildren()) do if t:IsA("Tool") then table.insert(pool, t) end end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if bp then for _, t in ipairs(bp:GetChildren()) do if t:IsA("Tool") then table.insert(pool, t) end end end
    local fallback = nil
    for _, t in ipairs(pool) do
        local nm = t.Name:lower()
        if nm:find("gun") or nm:find("revolver") or nm:find("pistol") or nm:find("sheriff") then
            return t
        end
        fallback = fallback or t
    end
    return fallback
end

local function equipGun()
    local char = LocalPlayer.Character
    local hum  = char and getHum(char)
    local gun  = char and char:FindFirstChildOfClass("Tool")
    if not gun then gun = findGunTool() end
    if gun and hum and not gun:IsDescendantOf(char) then
        pcall(function() hum:EquipTool(gun) end)
    end
    return gun
end

-- หาฆาตกรที่ใกล้ที่สุด (ไม่สนกำแพง)
local function nearestMurderer()
    local myHRP = getHRP(LocalPlayer.Character)
    if not myHRP then return nil end
    local best, bestDist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and alive(p) and getRole(p) == "Murderer" then
            local tHRP = getHRP(p.Character)
            if tHRP then
                local d = (myHRP.Position - tHRP.Position).Magnitude
                if d < bestDist and d <= 600 then bestDist = d; best = p end
            end
        end
    end
    return best
end

-- เช็คสายตา (ใช้เมื่อปิด Wallbang เท่านั้น)
local function hasLineOfSight(targetPart)
    local myChar = LocalPlayer.Character
    local myHRP = myChar and getHRP(myChar)
    if not myChar or not myHRP or not targetPart then return true end
    local ok, hit = pcall(function()
        local rp = RaycastParams.new()
        rp.FilterDescendantsInstances = {myChar}
        rp.FilterType = Enum.RaycastFilterType.Exclude
        local dir = targetPart.Position - myHRP.Position
        return Workspace:Raycast(myHRP.Position, dir, rp)
    end)
    if not ok or not hit then return true end
    local root = targetPart.Parent or targetPart
    if hit.Instance:IsDescendantOf(root) then return true end
    return false
end

-- ยิงปืนใส่เป้า: ยิงทุก Remote ในเครื่องมือ + Activate + touch interaction กันไม่ยิงออกไม่ติด
local function fireGunAt(targetChar)
    local gun = findGunTool()
    if not gun then return end
    local head = targetChar and (targetChar:FindFirstChild("Head") or getHRP(targetChar))
    pcall(function()
        for _, d in ipairs(gun:GetDescendants()) do
            if d:IsA("RemoteEvent") then
                pcall(function() d:FireServer(head and head.Position, targetChar) end)
            elseif d:IsA("RemoteFunction") then
                pcall(function() d:InvokeServer(head and head.Position) end)
            end
        end
    end)
    pcall(function() gun:Activate() end)
    if firetouchinterest and head then
        local handle = gun:FindFirstChild("Handle") or gun:FindFirstChildWhichIsA("BasePart")
        if handle then
            -- ✅ ย้าย touch interaction ไป thread แยก ไม่ให้ yield ค้างใน Heartbeat
            task.spawn(function()
                pcall(function() firetouchinterest(handle, head, 0) end)
                task.wait()
                pcall(function() firetouchinterest(handle, head, 1) end)
            end)
        end
    end
end

addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not State.SheriffShoot then return end
    if getRole(LocalPlayer) ~= "Sheriff" then return end

    local myChar = LocalPlayer.Character
    local myHRP  = getHRP(myChar)
    local myHum  = myChar and getHum(myChar)
    if not myHRP or not myHum or myHum.Health <= 0 then return end

    local target = nearestMurderer()
    if not target then return end
    local tChar = target.Character
    local tHRP  = getHRP(tChar)
    local tHead = tChar and (tChar:FindFirstChild("Head") or tHRP)
    if not tHRP or not tHead then return end

    equipGun()

    -- Wallbang ปิด = เช็คสายตาก่อน, เปิด = ยิงทะลุทุกสิ่ง
    if not State.SheriffWallBang and not hasLineOfSight(tHead) then return end

    if State.SheriffFlyAbove then
        -- บินชี้ขึ้นเหนือหัว Murder ประมาณ 4.5 สตั๊ด แล้วล็อกตำแหน่งเหนือเป้า
        local abovePos = tHRP.Position + Vector3.new(0, 4.5, 0)
        pcall(function()
            myHRP.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            myHRP.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
            myHRP.CFrame = myHRP.CFrame:Lerp(CFrame.new(abovePos, tHRP.Position), 0.35)
        end)
    else
        pcall(function()
            myHRP.CFrame = CFrame.lookAt(myHRP.Position, tHead.Position)
        end)
    end

    -- ยิงอัตโนมัติถี่ทุก 0.35 วินาที (กันยิงถี่เกินจนถูกตี error/แบน)
    if tick() - SheriffLastFire > 0.35 then
        SheriffLastFire = tick()
        fireGunAt(tChar)
    end
end))

-- ============================================================
-- ✅ AUTO ROOF WARP: เมื่อเหรียญครบเป้าหมาย -> วาปขึ้นที่สูง/หลังคา
-- ============================================================
local LastWarpAt   = 0

local function warpUpToRoof()
    local char = LocalPlayer.Character
    local hrp  = getHRP(char)
    if not hrp then return end
    applyNoclipOnce(char) -- ✅ ปิดชนก่อนวาป ไม่ให้ติดขอบหลังคาทันทีหลังไปถึง

    local p = hrp.Position
    local maxRise = tonumber(State.RoofHeight) or 38
    local targetY = p.Y + maxRise

    -- หาพื้นผิวทึบ CanCollide ที่อยู่ใกล้แนวตั้ง (ไม่เอาตึกไกล) สูงสุดในรัศมี 50 สตั๊ด
    pcall(function()
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {char}
        local parts = Workspace:GetPartBoundsInRadius(p, 50, params)
        for _, part in ipairs(parts) do
            if part:IsA("BasePart") and part.CanCollide and part.Position.Y > p.Y then
                local horiz = Vector3.new(part.Position.X - p.X, 0, part.Position.Z - p.Z).Magnitude
                if horiz <= 45 then
                    local topY = part.Position.Y + part.Size.Y * 0.5
                    if topY > targetY then targetY = topY + 2.5 end
                end
            end
        end
        if targetY > p.Y + maxRise then targetY = p.Y + maxRise end
    end)

    pcall(function()
        hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
        hrp.CFrame = CFrame.new(Vector3.new(p.X, targetY, p.Z))
    end)
end

addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not State.AutoWarpRoof then
        RoofWarpChar = nil
        return
    end
    -- ✅ เกิดใหม่/เปลี่ยนตัว = เริ่มนับรอบใหม่ (กันค้างสถานะ "วาปแล้ว" ข้ามรอบ)
    local myCharNow = LocalPlayer.Character
    if myCharNow ~= RoofWarpChar then
        RoofWarpChar  = myCharNow
        RoofWarpDone  = false
        FarmCoinCount = 0
        FarmTouched   = {}
        FarmCurrentChar = myCharNow
        LastWarpAt    = 0
    end

    if RoofWarpDone then return end

    local need = tonumber(State.CoinThreshold) or 40
    if need < 1 then need = 1 end

    -- ✅ ใช้ยอดเหรียญที่สคริปต์เก็บได้จริงเท่านั้น (ยอดเงินรวมของเกมเชื่อถือไม่ได้)
    if FarmCoinCount < need then return end

    -- กันวาปรัว และกันกรณีอยู่สูงอยู่แล้ว
    if tick() - LastWarpAt < 12 then return end
    local hrpNow = getHRP(LocalPlayer.Character)
    if not hrpNow then return end
    local okG, groundHit = pcall(function()
        local rp = RaycastParams.new()
        rp.FilterDescendantsInstances = {LocalPlayer.Character}
        rp.FilterType = Enum.RaycastFilterType.Exclude
        return Workspace:Raycast(hrpNow.Position, Vector3.new(0, -300, 0), rp)
    end)
    if okG and groundHit and (hrpNow.Position.Y - groundHit.Position.Y) > 14 then
        return
    end

    LastWarpAt  = tick()
    RoofWarpDone = true   -- ✅ วาปครั้งเดียวต่อรอบ กันวาปวนซ้ำจนติดหลังคา
    RoofHoldUntil = tick() + 3
    warpUpToRoof()
end))

-- ============================================================
-- ✅ AUTO RESPAWN: เก็บเหรียญครบตามที่ตั้งไว้ -> รีสปอร์นเอง
-- ============================================================
local RespawnLastAt   = 0

local function forceRespawn()
    local char = LocalPlayer.Character
    local hum  = getHum(char)
    if not hum then return false end
    pcall(function() hum.Health = 0 end)
    if hum.Health and hum.Health > 0 then
        pcall(function() hum:TakeDamage(hum.MaxHealth or 100) end)
    end
    if hum.Health and hum.Health > 0 then
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Dead) end)
    end
    if hum.Health and hum.Health > 0 then
        pcall(function() char:BreakJoints() end)
    end
    return true
end

addConnection(RunService.Heartbeat:Connect(function()
    if IsDead then return end
    if not State.AutoRespawn then
        RespawnLastAt = 0
        return
    end

    local hum = getHum(LocalPlayer.Character)
    if not hum or hum.Health <= 0 then return end

    local need = tonumber(State.RespawnThreshold) or 40
    if need < 1 then need = 1 end

    -- ✅ นับจากเหรียญที่สคริปต์เก็บได้จริง (FarmCoinCount) ไม่พึ่งยอดรวม leaderstats
    if FarmCoinCount >= need and (tick() - RespawnLastAt) > 6 then
        RespawnLastAt = tick()
        FarmCoinCount = 0
        FarmTouched   = {}
        forceRespawn()
    end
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

-- ล้างรอบเก่าก่อนรันใหม่ (กัน loop ซ้อน + คืนสภาพของเดิม)
pcall(function() if _G.MM2_Cleanup then _G.MM2_Cleanup() end end)
pcall(function() if _G.MM2_PrevCleanup then _G.MM2_PrevCleanup() end end)
pcall(function() if _G.MM2_GUI then _G.MM2_GUI:Destroy() end end)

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

CloseBtn.MouseEnter:Connect(function()
    TweenService:Create(CloseBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(255, 70, 70)}):Play()
end)
CloseBtn.MouseLeave:Connect(function()
    TweenService:Create(CloseBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(220, 50, 50)}):Play()
end)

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
            TweenService:Create(toggle, TweenInfo.new(0.2), {BackgroundColor3 = onColor}):Play()
            TweenService:Create(knob, TweenInfo.new(0.2), {Position = UDim2.new(1, -19, 0.5, -8)}):Play()
        else
            TweenService:Create(toggle, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(60, 60, 80)}):Play()
            TweenService:Create(knob, TweenInfo.new(0.2), {Position = UDim2.new(0, 3, 0.5, -8)}):Play()
        end
    end
    toggle.MouseButton1Click:Connect(function()
        State[stateKey] = not State[stateKey]
        updateVisual()
        if stateKey == "ESP" and not State.ESP then
            clearHighlights()
        elseif stateKey == "Tracers" and not State.Tracers then
            clearTracers()
        elseif stateKey == "AutoRespawn" and State.AutoRespawn then
            FarmCoinCount = 0
            FarmTouched   = {}
            RespawnLastAt = 0
        elseif stateKey == "AutoWarpRoof" and State.AutoWarpRoof then
            -- ✅ เปิดสวิตช์ใหม่ = เริ่มนับเหรียญใหม่จาก 0 ชัดเจน
            FarmCoinCount = 0
            FarmTouched   = {}
            RoofWarpDone  = false
            RoofHoldUntil = 0
            LastWarpAt    = 0
        elseif stateKey == "AutoCoin" and State.AutoCoin then
            FarmCoinCount = 0
            FarmTouched   = {}
            RoofWarpDone  = false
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

-- ปุ่มกดเดี่ยวในเมนู (ใช้กับปุ่มทดสอบ/คำสั่งเร็ว)
local function createButton(label, callback)
    yIndex = yIndex + 1
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 30)
    b.BackgroundColor3 = Color3.fromRGB(48, 64, 96)
    b.BorderSizePixel = 0
    b.Text = label
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 12
    b.TextColor3 = Color3.fromRGB(220, 240, 255)
    b.AutoButtonColor = false
    b.LayoutOrder = yIndex
    b.Parent = Content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    addConnection(b.MouseButton1Click:Connect(function() pcall(callback) end))
    return b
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

sectionLabel("🔫 นายอำเภอ (Sheriff)")
createToggle("ยิงฆาตกรอัตโนมัติ (Auto Shoot)", "SheriffShoot", Color3.fromRGB(80, 160, 255))
createToggle("ยิงทะลุกำแพง/สิ่งกีดขวาง (Wallbang)", "SheriffWallBang", Color3.fromRGB(120, 220, 255))
createToggle("บินเหนือหัว Murder แล้วยิง (Fly Above)", "SheriffFlyAbove", Color3.fromRGB(180, 140, 255))

sectionLabel("🪙  ระบบฟาร์ม")
createToggle("ฟาร์มเหรียญออโต้ (หลบฆาตกร/มีด <25ม.)", "AutoCoin", Color3.fromRGB(255, 215, 0))
createToggle("วาปขึ้นที่สูง/หลังคาเมื่อเหรียญครบ (Auto Roof Warp)", "AutoWarpRoof", Color3.fromRGB(255, 160, 60))
createSlider("เป้าหมายเหรียญก่อนวาป", "CoinThreshold", 20, 500, " เหรียญ")
createSlider("ความสูงที่จะวาปขึ้น", "RoofHeight", 15, 90, " สตั๊ด")
createButton("วาปขึ้นที่สูงเดี๋ยวนี้ (ทดสอบ)", function() warpUpToRoof() end)
createToggle("รีสปอร์นอัตโนมัติเมื่อเหรียญครบ (Auto Respawn)", "AutoRespawn", Color3.fromRGB(120, 255, 160))
createSlider("เหรียญก่อนรีสปอร์น", "RespawnThreshold", 5, 200, " เหรียญ")

-- ✅ แถบสถานะฟาร์ม: แสดงเหรียญที่สคริปต์เก็บได้จริง เทียบกับเป้าที่ตั้งไว้
yIndex = yIndex + 1
local FarmStatus = Instance.new("TextLabel")
FarmStatus.Size = UDim2.new(1, 0, 0, 22)
FarmStatus.BackgroundColor3 = Color3.fromRGB(26, 26, 38)
FarmStatus.BackgroundTransparency = 0.25
FarmStatus.BorderSizePixel = 0
FarmStatus.Font = Enum.Font.GothamMedium
FarmStatus.TextSize = 11
FarmStatus.TextColor3 = Color3.fromRGB(255, 220, 120)
FarmStatus.TextXAlignment = Enum.TextXAlignment.Left
FarmStatus.Text = "เก็บได้ 0 / 40 เหรียญ"
FarmStatus.LayoutOrder = yIndex
FarmStatus.Parent = Content
Instance.new("UICorner", FarmStatus).CornerRadius = UDim.new(0, 6)
local FarmStatusPad = Instance.new("UIPadding")
FarmStatusPad.PaddingLeft = UDim.new(0, 10)
FarmStatusPad.Parent = FarmStatus

local FarmStatusLast = 0
addConnection(RunService.Heartbeat:Connect(function()
    if not FarmStatus or not FarmStatus.Parent then return end
    if tick() - FarmStatusLast < 0.25 then return end
    FarmStatusLast = tick()
    local need = tonumber(State.CoinThreshold) or 40
    local txt = "เก็บได้ " .. tostring(FarmCoinCount) .. " / " .. tostring(need) .. " เหรียญ"
    if RoofWarpDone then txt = txt .. "  •  วาปหลังคาแล้ว" end
    FarmStatus.Text = txt
end))

sectionLabel("🌪️  ระบบปั่นผู้เล่น (Fling)")
createToggle("ปั่นฆาตกร (Murderer)", "FlingMurderer", Color3.fromRGB(255, 60, 60))
createToggle("ปั่นนายอำเภอ (Sheriff)", "FlingSheriff", Color3.fromRGB(60, 140, 255))
createToggle("ปั่นคนบริสุทธิ์ (Innocent)", "FlingInnocent", Color3.fromRGB(60, 220, 100))

sectionLabel("👁️  ระบบมองทะลุ (ESP)")
createToggle("แสดงตัวละครตามบทบาท (ESP)", "ESP", Color3.fromRGB(160, 80, 255))
createToggle("เส้นชี้เป้า (ฆาตกร=แดง / อำเภอ=น้ำเงิน)", "Tracers", Color3.fromRGB(255, 110, 110))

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

Icon.MouseEnter:Connect(function()
    TweenService:Create(Icon, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(40, 40, 55)}):Play()
end)
Icon.MouseLeave:Connect(function()
    TweenService:Create(Icon, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(20, 20, 28)}):Play()
end)

-- FULL CLEANUP (แก้ใหม่: คืน CanCollide/WalkSpeed, ไม่ทำให้รันใหม่ตายเงียบ, แยก hard/soft)
local function restoreCollisions()
    for part, canCollide in pairs(OriginalCanCollide) do
        if part and part.Parent then
            pcall(function() part.CanCollide = canCollide end)
        end
    end
    table.clear(OriginalCanCollide)
end

local function teardrop(hard)
    if hard then IsDead = true end
    for k in pairs(State) do
        if type(State[k]) == "boolean" and k ~= "AntiAFK" then State[k] = false end
    end
    clearHighlights()
    clearTracers()
    restoreCollisions()
    FarmCoinCount   = 0
    FarmTouched     = {}
    FarmCurrentChar = nil
    FarmContainer   = nil
    RoofWarpDone    = false
    RoofHoldUntil   = 0
    RoofWarpChar    = nil
    RespawnLastAt   = 0
    pcall(function()
        local hum = getHum(LocalPlayer.Character)
        if hum then hum.WalkSpeed = 16 end
    end)
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Connections)
    task.wait(0.05)
    pcall(function() if ScreenGui then ScreenGui:Destroy() end end)
    _G.MM2_GUI = nil
    if not hard then IsDead = false end
end

CloseBtn.MouseButton1Click:Connect(function() teardrop(true) end)
-- ✅ รอบเก่าที่เรียกใช้ตอนรันใหม่: ล้างแต่ไม่ปิดถาวร
_G.MM2_PrevCleanup = function() teardrop(false) end
IsDead = false

print("[MM2 Apex Hunter FIXED] โหลดเรียบร้อย — ปุ่ม X ปิดทุกระบบและคืนสภาพของเดิม")
