--============================================================
-- 2K | NIGHT SURVIVOR v8  (v7 + ESP จุดย่าง RoastSpot)
-- แก้: ระยะตี <=5 studs / ESP ซ้ำ / Stop() คืนค่า Dead / hook ซ้อน
--      / สแกนเป้าซ้ำ / โหลด UI แบบ pcall / นับ swings ให้ตรง
--============================================================
if getgenv().TwoK then pcall(function() getgenv().TwoK.Stop() end) end

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer

local Hub = { Running = true, Conns = {}, Restores = {}, ESP = {}, RoastESP = {}, Stats = { swings = 0, dmg = 0 }, TdHooked = false }
getgenv().TwoK = Hub

local UI_URL = "https://ai.zeinstore.xyz/prism.luau"
local okUI, UI = pcall(function() return loadstring(game:HttpGet(UI_URL))() end)
if not okUI or not UI then
    warn("[2K] โหลด UI ไม่สำเร็จ: " .. tostring(UI))
    getgenv().TwoK = nil
    return
end
Hub.UI = UI

local F = {
    Immortal   = true,
    AutoWeapon = true,
    AutoFarm   = false,
    Target     = "ผี (Ghosts)",
    HitRange   = 4.8,     -- เซิร์ฟเวอร์รับ <=5 studs
    Interval   = 0.28,
    Approach   = true,
    ESP        = false,
    RoastESP   = false,
}
Hub.Flags = F

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    for i = #Hub.Restores, 1, -1 do pcall(Hub.Restores[i]) end   -- คืนค่าย้อนกลับ
    for _, g in ipairs(Hub.ESP) do pcall(function() g:Destroy() end) end
    Hub.ESP = {}
    for _, g in ipairs(Hub.RoastESP) do pcall(function() g:Destroy() end) end
    Hub.RoastESP = {}
    pcall(function() UI:Destroy() end)
end

--====================================================  REMOTES
local Combat  = RS:FindFirstChild("Systems") and RS.Systems:FindFirstChild("Combat")
local Remotes = Combat and Combat:FindFirstChild("Remotes")
local Swing   = Remotes and Remotes:FindFirstChild("SwordSwing")
local Hit     = Remotes and Remotes:FindFirstChild("SwordHit")
local StatUp  = RS:FindFirstChild("Systems") and RS.Systems:FindFirstChild("Player")
                 and RS.Systems.Player:FindFirstChild("Remotes")
                 and RS.Systems.Player.Remotes:FindFirstChild("StatUpgrade")

if not Swing or not Hit then warn("[2K] ไม่พบ SwordSwing/SwordHit — ล่าอัตโนมัติจะไม่ทำงาน") end
if not StatUp then warn("[2K] ไม่พบ StatUpgrade — ปุ่มอัพ MaxHealth จะไม่ทำงาน") end

local function getChar()
    local c = plr.Character
    if not c then return nil end
    return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart")
end

--====================================================  IMMORTAL
-- hook TakeDamage "ครั้งเดียว" (ฟังก์ชันใช้ร่วมกันทุกตัวละคร ไม่ต้อง hook ซ้ำตอนเกิดใหม่)
local function applyTakeDamageHook()
    if Hub.TdHooked then return end
    pcall(function()
        local hum = select(2, getChar())
        if not hum then return end
        local td = hum.TakeDamage
        if type(td) == "function" then
            local old = hookfunction(td, function() return end)
            Hub.TdHooked = true
            table.insert(Hub.Restores, function()
                if restorefunction then pcall(restorefunction, td) else pcall(hookfunction, td, old) end
            end)
        end
    end)
end

-- ตั้งค่า state ครั้งเดียวต่อตัวละคร (ไม่ทำใน watchdog)
local function setupChar(hum)
    pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false) end)
    pcall(function() hum.BreakJointsOnDeath = false end)
    table.insert(Hub.Restores, function()
        pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true) end)
        pcall(function() hum.BreakJointsOnDeath = true end)
    end)
end

local healthConn, diedConn
local function attachChar(c)
    local hum = c:WaitForChild("Humanoid", 10)
    local hrp = c:WaitForChild("HumanoidRootPart", 10)
    if not hum or not hrp then return end
    applyTakeDamageHook()
    setupChar(hum)
    if healthConn then pcall(function() healthConn:Disconnect() end) end
    if diedConn   then pcall(function() diedConn:Disconnect() end) end
    healthConn = hum.HealthChanged:Connect(function(h)
        if F.Immortal and h < hum.MaxHealth then
            pcall(function() hum.Health = hum.MaxHealth end)
        end
    end)
    diedConn = hum.Died:Connect(function()
        if F.Immortal then
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
            pcall(function() hum.Health = hum.MaxHealth end)
        end
    end)
    table.insert(Hub.Conns, healthConn)
    table.insert(Hub.Conns, diedConn)
end

if plr.Character then task.spawn(attachChar, plr.Character) end
table.insert(Hub.Conns, plr.CharacterAdded:Connect(function(c)
    task.wait(0.8)
    task.spawn(attachChar, c)
end))

-- watchdog เบาลง: เติมเลือด + กันตกสูง + เคลียร์แอตทริบิวต์ตาย
task.spawn(function()
    while Hub.Running do
        if F.Immortal then
            local c, hum, hrp = getChar()
            if hum then
                if hum.Health < hum.MaxHealth then
                    pcall(function() hum.Health = hum.MaxHealth end)
                end
                if hrp then
                    local v = hrp.AssemblyLinearVelocity
                    if v.Y < -120 then
                        pcall(function() hrp.AssemblyLinearVelocity = Vector3.new(v.X, -60, v.Z) end)
                    end
                end
                if c:GetAttribute("IsDead") then pcall(function() c:SetAttribute("IsDead", false) end) end
                if c:GetAttribute("Downed") then pcall(function() c:SetAttribute("Downed", false) end) end
            end
        end
        task.wait(0.1)
    end
end)

--====================================================  WEAPON
local SWORD = { "Machete", "DuoSwords", "Katana", "Sword", "Axe", "Knife" }
local function autoEquip()
    if not F.AutoWeapon then return end
    local c, hum = getChar()
    if not hum or not c then return end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") then return end
    end
    local bp = plr:FindFirstChild("Backpack")
    if not bp then return end
    local fallback
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            fallback = fallback or t
            for _, nm in ipairs(SWORD) do
                if t.Name:find(nm) then pcall(function() hum:EquipTool(t) end) return end
            end
        end
    end
    if fallback then pcall(function() hum:EquipTool(fallback) end) end
end
task.spawn(function()
    while Hub.Running do autoEquip() task.wait(0.5) end
end)

--====================================================  TARGETING (สแกนครั้งเดียว cache 0.1s)
local scanCache, scanT = {}, 0
local function scanAll()
    if os.clock() - scanT < 0.1 then return scanCache end
    local out = {}
    local function consider(container, kind)
        for _, m in ipairs(container:GetChildren()) do
            local h = m:FindFirstChildOfClass("Humanoid")
            local r = m:FindFirstChild("HumanoidRootPart")
            if h and r then out[#out+1] = { m = m, h = h, r = r, kind = kind } end
        end
    end
    local G = workspace:FindFirstChild("Ghosts")
    if G then for _, sub in ipairs(G:GetChildren()) do consider(sub, "ghost") end end
    local A = workspace:FindFirstChild("Animals")
    if A then consider(A, "animal") end
    scanCache, scanT = out, os.clock()
    return out
end

local function collect(maxD)
    local list = {}
    local _, _, hrp = getChar()
    if not hrp then return list end
    local wantGhost  = (F.Target ~= "สัตว์ (Animals)")
    local wantAnimal = (F.Target ~= "ผี (Ghosts)")
    for _, t in ipairs(scanAll()) do
        if t.h.Parent and t.r.Parent and t.h.Health > 0
           and ((t.kind == "ghost" and wantGhost) or (t.kind == "animal" and wantAnimal)) then
            local d = (t.r.Position - hrp.Position).Magnitude
            if d <= maxD then
                list[#list+1] = { m = t.m, h = t.h, r = t.r, d = d, kind = t.kind }
            end
        end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    return list
end
Hub.Collect = collect

--====================================================  COMBAT LOOP
task.spawn(function()
    while Hub.Running do
        if F.AutoFarm and Swing and Hit then
            pcall(function()
                local c, hum, hrp = getChar()
                if not (hum and hum.Health > 0 and hrp) then return end

                local near = collect(80)          -- สแกนครั้งเดียว ใช้ทั้งเดินและตี
                local best = near[1]
                if not best then return end

                -- เดินเข้าหาจนเหลือ ~ (HitRange-1.5) เพื่อให้อยู่ในระยะที่เซิร์ฟเวอร์รับแน่ๆ
                local stopDist = math.max(F.HitRange - 1.5, 2)
                if F.Approach and best.d > stopDist then
                    hum:MoveTo(best.r.Position)
                end

                local models = {}
                for _, t in ipairs(near) do
                    if t.d > F.HitRange or #models >= 6 then break end
                    models[#models+1] = t.m
                end
                if #models > 0 then
                    local t = best.r.Position
                    hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(t.X, hrp.Position.Y, t.Z))
                    local before = best.h.Health
                    Swing:FireServer(1)
                    task.wait(0.04)
                    Hit:FireServer(1, models)
                    Hub.Stats.swings = Hub.Stats.swings + 1
                    task.delay(0.3, function()
                        local d = before - best.h.Health
                        if d > 0 then Hub.Stats.dmg = Hub.Stats.dmg + d end
                    end)
                end
            end)
        end
        task.wait(F.Interval)
    end
end)

--====================================================  ESP (แก้ให้หา Billboard ที่ root)
local function clearESP()
    for _, g in ipairs(Hub.ESP) do pcall(function() g:Destroy() end) end
    Hub.ESP = {}
end

task.spawn(function()
    while Hub.Running do
        if F.ESP then
            local seen = {}
            for _, t in ipairs(collect(400)) do
                local bb = t.r:FindFirstChild("2KESPGhost")       -- แก้: หาที่ root ไม่ใช่ที่โมเดล
                if not bb then
                    bb = Instance.new("BillboardGui")
                    bb.Name = "2KESPGhost"
                    bb.Size = UDim2.fromOffset(150, 44)
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = 500
                    bb.Adornee = t.r
                    bb.Parent = t.r
                    local lbl = Instance.new("TextLabel")
                    lbl.BackgroundTransparency = 1
                    lbl.Size = UDim2.fromScale(1, 1)
                    lbl.Font = Enum.Font.GothamBold
                    lbl.TextSize = 14
                    lbl.TextStrokeTransparency = 0.35
                    lbl.TextColor3 = Color3.fromRGB(255, 120, 120)
                    lbl.Parent = bb
                    table.insert(Hub.ESP, bb)
                end
                local lbl = bb:FindFirstChildOfClass("TextLabel")
                if lbl then
                    lbl.Text = ("%s  %.0fHP\n%.0f studs"):format(t.m.Name, t.h.Health, t.d)
                end
                seen[bb] = true
            end
            for i = #Hub.ESP, 1, -1 do
                local g = Hub.ESP[i]
                if not seen[g] or not g.Parent then
                    pcall(function() g:Destroy() end)
                    table.remove(Hub.ESP, i)
                end
            end
        elseif #Hub.ESP > 0 then
            clearESP()
        end
        task.wait(0.4)
    end
end)

--====================================================  ESP จุดย่าง (RoastSpot) — แสดงผลฝั่ง client อย่างเดียว
local COOKED_AT, BURNT_AT = 70, 238
pcall(function()
    local sys = RS:FindFirstChild("Systems")
    local cr  = sys and sys:FindFirstChild("Crafting")
    local cfg = cr and cr:FindFirstChild("RoastConfig")      -- ไม่ใช้ WaitForChild กันค้าง
    if cfg then
        local r = require(cfg)
        COOKED_AT = r.CookedAt or COOKED_AT
        BURNT_AT  = r.BurntAbove or BURNT_AT
    end
end)

local COL_IDLE   = Color3.fromRGB(190, 190, 190)
local COL_COOK   = Color3.fromRGB(255, 205, 120)
local COL_READY  = Color3.fromRGB(120, 255, 140)
local COL_BURNT  = Color3.fromRGB(255, 90, 90)

local function clearRoastESP()
    for _, g in ipairs(Hub.RoastESP) do pcall(function() g:Destroy() end) end
    Hub.RoastESP = {}
end

task.spawn(function()
    while Hub.Running do
        if F.RoastESP then
            pcall(function()
                local seen = {}
                local _, _, hrp = getChar()
                local folder = workspace:FindFirstChild("RoastSpots")
                if folder then
                    for _, s in ipairs(folder:GetChildren()) do
                        local base = s:IsA("BasePart") and s or s:FindFirstChildWhichIsA("BasePart", true)
                        if base then
                            local bb = base:FindFirstChild("2KRoastESP")
                            if not bb then
                                bb = Instance.new("BillboardGui")
                                bb.Name = "2KRoastESP"
                                bb.Size = UDim2.fromOffset(180, 50)
                                bb.AlwaysOnTop = true
                                bb.MaxDistance = 500
                                bb.StudsOffset = Vector3.new(0, 3, 0)
                                bb.Adornee = base
                                bb.Parent = base
                                local lbl = Instance.new("TextLabel")
                                lbl.BackgroundTransparency = 1
                                lbl.Size = UDim2.fromScale(1, 1)
                                lbl.Font = Enum.Font.GothamBold
                                lbl.TextSize = 13
                                lbl.TextStrokeTransparency = 0.35
                                lbl.Parent = bb
                                table.insert(Hub.RoastESP, bb)
                            end
                            local lbl = bb:FindFirstChildOfClass("TextLabel")
                            if lbl then
                                local built  = s:GetAttribute("Built")
                                local active = s:GetAttribute("RoastActive")
                                local heat   = math.max(s:GetAttribute("RoastHeat1") or 0, s:GetAttribute("RoastHeat2") or 0)
                                local sp     = s:GetAttribute("RoastSpecies") or ""
                                local cnt    = s:GetAttribute("RoastCount") or 0
                                local st, col = "ว่าง", COL_IDLE
                                if not built then
                                    st = "ยังไม่ตั้ง stand"
                                elseif active then
                                    if heat >= BURNT_AT then
                                        st, col = ("ไหม้แล้ว! %s x%d"):format(sp, cnt), COL_BURNT
                                    elseif heat >= COOKED_AT then
                                        st, col = ("สุกแล้ว เก็บได้ %s x%d"):format(sp, cnt), COL_READY
                                    else
                                        st, col = ("ย่าง %s x%d  %.0f/%.0f"):format(sp, cnt, heat, COOKED_AT), COL_COOK
                                    end
                                end
                                local dist = hrp and (base.Position - hrp.Position).Magnitude
                                lbl.Text = s.Name .. (dist and ("  [%.0f studs]"):format(dist) or "") .. "\n" .. st
                                lbl.TextColor3 = col
                            end
                            seen[bb] = true
                        end
                    end
                end
                for i = #Hub.RoastESP, 1, -1 do
                    local g = Hub.RoastESP[i]
                    if not seen[g] or not g.Parent then
                        pcall(function() g:Destroy() end)
                        table.remove(Hub.RoastESP, i)
                    end
                end
            end)
            task.wait(0.5)
        else
            if #Hub.RoastESP > 0 then clearRoastESP() end
            task.wait(0.6)
        end
    end
end)

--====================================================  HUD status
task.spawn(function()
    while Hub.Running do
        local _, hum = getChar()
        local g = collect(120)
        local txt = ("HP %.0f/%.0f | เป้าในระยะ 120: %d | swings %d | ดาเมจที่เห็น %.0f")
            :format(hum and hum.Health or 0, hum and hum.MaxHealth or 0, #g, Hub.Stats.swings, Hub.Stats.dmg)
        pcall(function() UI:SetStatus(txt) end)
        task.wait(0.6)
    end
end)

--====================================================  UI
UI:SetTitle("2K | Night Survivor")

local tabS = UI:Tab("อมตะ")
local secIm = tabS:Section("IMMORTAL (กันตาย)")
secIm:Toggle({ Name = "อมตะ 4 ชั้น", Desc = "hook TakeDamage + ปิด Dead + เติมเลือด + HealthChanged", Default = true,
    Callback = function(v) F.Immortal = v end })
secIm:Toggle({ Name = "ถืออาวุธอัตโนมัติ", Desc = "ต้องถือดาบถึงจะทำดาเมจได้", Default = true,
    Callback = function(v) F.AutoWeapon = v end })
secIm:Button({ Name = "อัพ MaxHealth (ใช้ StatPoints ทั้งหมด)", Desc = "เพิ่มเลือดสูงสุดฝั่งเซิร์ฟเวอร์",
    Callback = function()
        if not StatUp then return end
        local spent, stuck = 0, 0
        for _ = 1, 60 do
            local p = plr:GetAttribute("StatPoints") or 0
            if p <= 0 then break end
            pcall(function() StatUp:FireServer("MaxHealth") end)
            spent = spent + 1
            task.wait(0.15)
            -- ถ้าแต้มไม่ลดติดกัน 5 ครั้ง แปลว่าเซิร์ฟเวอร์ไม่รับ หยุดก่อน
            if (plr:GetAttribute("StatPoints") or 0) >= p then
                stuck = stuck + 1
                if stuck >= 5 then break end
            else
                stuck = 0
            end
        end
        task.wait(0.6)
        local _, hum = getChar()
        UI:Notify({ Title = "MaxHealth", Text = ("ใช้ %d ครั้ง → เลือดสูงสุด %.0f"):format(spent, hum and hum.MaxHealth or 0), Duration = 4 })
    end })
secIm:Button({ Name = "เติมเลือดเต็มเดี๋ยวนี้", Callback = function()
    local _, hum = getChar()
    if hum then pcall(function() hum.Health = hum.MaxHealth end) end
end })
secIm:Label("ไม่แตะ WalkSpeed — เดินด้วยความเร็วปกติของเกม")

local tabN = UI:Tab("ล่าผี")
local secF = tabN:Section("AUTO ATTACK")
secF:Toggle({ Name = "ล่าอัตโนมัติ", Default = false, Callback = function(v) F.AutoFarm = v end })
secF:Dropdown({ Name = "เป้าหมาย", Options = { "ผี (Ghosts)", "สัตว์ (Animals)", "ทั้งสอง" }, Default = "ผี (Ghosts)",
    Callback = function(v) F.Target = v end })
secF:Slider({ Name = "ระยะตี (เซิร์ฟเวอร์รับ ≤5)", Min = 3, Max = 5, Step = 0.1, Default = 4.8, Suffix = " studs",
    Callback = function(v) F.HitRange = v end })
secF:Slider({ Name = "จังหวะสวิง", Min = 0.12, Max = 0.8, Step = 0.02, Default = 0.28, Suffix = "s",
    Callback = function(v) F.Interval = v end })
secF:Toggle({ Name = "เดินเข้าหาเป้า (MoveTo)", Default = true, Callback = function(v) F.Approach = v end })
secF:Toggle({ Name = "ESP ผี + HP", Default = false, Callback = function(v) F.ESP = v end })
secF:Toggle({ Name = "ESP จุดย่าง (สถานะ/heat)", Desc = "แสดงสถานะ stand แค่ฝั่ง client", Default = false, Callback = function(v) F.RoastESP = v end })

local secI = tabN:Section("ตรวจสอบ")
secI:Button({ Name = "Print ghost info", Callback = function()
    local out = {}
    local G = workspace:FindFirstChild("Ghosts")
    if G then
        for _, sub in ipairs(G:GetChildren()) do
            for _, m in ipairs(sub:GetChildren()) do
                local h = m:FindFirstChildOfClass("Humanoid")
                if h then
                    out[#out+1] = ("%s/%s HP %.0f/%.0f"):format(sub.Name, m.Name, h.Health, h.MaxHealth)
                end
            end
        end
    end
    print("[2K] ghosts:\n" .. table.concat(out, "\n"))
    local _, hum = getChar()
    print(("[2K] me HP %.0f/%.0f  StatPoints %s  Stat_MaxHealth %s"):format(
        hum and hum.Health or 0, hum and hum.MaxHealth or 0,
        tostring(plr:GetAttribute("StatPoints")), tostring(plr:GetAttribute("Stat_MaxHealth"))))
end })

UI:AddSettingsTab()
UI:Toggle(true)
print("[2K] Night Survivor v8 loaded")
