--============================================================
-- 2K | NIGHT SURVIVOR v13  (v12 + แก้บัค: เป้าที่ไปไม่ถึง/อาวุธ/HUD/ผ้าพันแผล/ชื่อสัตว์/เซฟ)
--   * ล่าอัตโนมัติ (ตีในระยะ <=5 studs ที่เซิร์ฟเวอร์รับ)
--   * ผ้าพันแผลอัตโนมัติ (ยังไม่ยืนยัน — มีตัวตรวจ)
--   * อัพ MaxHealth ฝั่งเซิร์ฟเวอร์ (ยืนยันแล้ว 100 -> 208)
--   * ESP ผี + ESP จุดย่าง
--   * บันทึกค่าอัตโนมัติ (writefile) / Anti-AFK
--   * เลือกชนิดสัตว์ที่จะล่า (Boar/Deer/Eagle/Owl/Peacock/Rabbit/Rooster/Songbird)
--============================================================
if getgenv().TwoK then pcall(function() getgenv().TwoK.Stop() end) end

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer

local Hub = {
    Running = true, Conns = {}, ESP = {}, RoastESP = {},
    Stats = { swings = 0, dmg = 0 }, State = "พร้อม",
}
getgenv().TwoK = Hub

local okUI, UI = pcall(function()
    return loadstring(game:HttpGet("https://ai.zeinstore.xyz/prism.luau"))()
end)
if not okUI or not UI then
    warn("[2K] โหลด UI ไม่สำเร็จ: " .. tostring(UI))
    getgenv().TwoK = nil
    return
end
Hub.UI = UI

local F = {
    AutoWeapon = true,
    AutoFarm   = false,
    Target     = "ผี (Ghosts)",
    HitRange   = 4.8,    -- เซิร์ฟเวอร์รับ <=5 studs
    Interval   = 0.28,
    Approach   = true,
    MaxDY      = 6,      -- ข้ามเป้าที่สูง/ต่ำกว่าเราเกินกี่ studs (สัตว์บิน)
    ESP        = false,
    RoastESP   = false,
    -- รักษา
    AutoHeal   = false,
    HealAt     = 50,
    -- เลือกชนิดสัตว์ (ใช้เมื่อเป้าหมายเป็นสัตว์/ทั้งสอง)
    Species    = {},
    OtherAnimals = true,   -- สัตว์ที่ชื่อไม่ตรงชนิดในรายการ
    AntiAFK    = true,
}
local SPECIES = { "Boar", "Deer", "Eagle", "Owl", "Peacock", "Rabbit", "Rooster", "Songbird" }
for _, n in ipairs(SPECIES) do F.Species[n] = true end
Hub.Flags = F

function Hub.Stop()
    Hub.Running = false
    if Hub.SaveNow then pcall(Hub.SaveNow) end
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    for _, g in ipairs(Hub.ESP) do pcall(function() g:Destroy() end) end
    for _, g in ipairs(Hub.RoastESP) do pcall(function() g:Destroy() end) end
    Hub.ESP, Hub.RoastESP = {}, {}
    pcall(function() UI:Destroy() end)
end

--====================================================  บันทึก/โหลดค่า (writefile)
local HttpService = game:GetService("HttpService")
local SAVE_FILE = "2K_NightSurvivor.json"
-- AutoFarm ไม่บันทึก: เปิดสคริปต์ครั้งใหม่ต้องเริ่มที่ปิดเสมอ
local SAVE_KEYS = { "AutoWeapon", "Target", "HitRange", "Interval", "Approach", "MaxDY", "ESP", "RoastESP",
                    "AutoHeal", "HealAt", "Species", "OtherAnimals", "AntiAFK" }
local TARGETS = { ["ผี (Ghosts)"] = true, ["สัตว์ (Animals)"] = true, ["ทั้งสอง"] = true }

local function snapshot()
    local t = {}
    for _, k in ipairs(SAVE_KEYS) do t[k] = F[k] end
    return t
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local lastSaved = ""
pcall(function()
    if not (isfile and readfile and isfile(SAVE_FILE)) then return end
    local data = HttpService:JSONDecode(readfile(SAVE_FILE))
    if type(data) ~= "table" then return end
    for _, k in ipairs(SAVE_KEYS) do
        local v = data[k]
        if k == "Species" then
            if type(v) == "table" then
                for sp, b in pairs(v) do
                    if F.Species[sp] ~= nil and type(b) == "boolean" then F.Species[sp] = b end
                end
            end
        elseif v ~= nil and type(v) == type(F[k]) then
            F[k] = v
        end
    end
    F.HitRange = clamp(F.HitRange, 3, 5)
    F.Interval = clamp(F.Interval, 0.15, 0.8)
    F.HealAt   = clamp(F.HealAt, 20, 90)
    F.MaxDY    = clamp(F.MaxDY, 3, 30)
    if not TARGETS[F.Target] then F.Target = "ผี (Ghosts)" end
    lastSaved = HttpService:JSONEncode(snapshot())
end)

local function saveNow()
    if not writefile then return false end
    local ok = pcall(function()
        local js = HttpService:JSONEncode(snapshot())
        writefile(SAVE_FILE, js)
        lastSaved = js
    end)
    return ok
end

Hub.SaveNow = saveNow

-- เซฟเองเมื่อค่าเปลี่ยน (เช็กทุก 1 วิ + เซฟตอน Stop)
task.spawn(function()
    while Hub.Running do
        task.wait(1)
        if writefile then
            pcall(function()
                local js = HttpService:JSONEncode(snapshot())
                if js ~= lastSaved then writefile(SAVE_FILE, js) lastSaved = js end
            end)
        end
    end
end)


--====================================================  Anti-AFK
local VirtualUser = game:GetService("VirtualUser")
table.insert(Hub.Conns, plr.Idled:Connect(function()
    if F.AntiAFK then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end
end))

--====================================================  REMOTES
local Systems = RS:FindFirstChild("Systems")
local Combat  = Systems and Systems:FindFirstChild("Combat")
local Remotes = Combat and Combat:FindFirstChild("Remotes")
local Swing   = Remotes and Remotes:FindFirstChild("SwordSwing")
local Hit     = Remotes and Remotes:FindFirstChild("SwordHit")
local PlayerS = Systems and Systems:FindFirstChild("Player")
local PRem    = PlayerS and PlayerS:FindFirstChild("Remotes")
local StatUp  = PRem and PRem:FindFirstChild("StatUpgrade")
local Items   = Systems and Systems:FindFirstChild("Items")
local Bandage = Items and Items:FindFirstChild("BandageSelfHeal")

if not Swing or not Hit then warn("[2K] ไม่พบ SwordSwing/SwordHit — ล่าอัตโนมัติจะไม่ทำงาน") end
if not StatUp then warn("[2K] ไม่พบ StatUpgrade — ปุ่มอัพ MaxHealth จะไม่ทำงาน") end

local function getChar()
    local c = plr.Character
    if not c then return nil end
    return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart")
end

--====================================================  WEAPON
local SWORD = { "Machete", "DuoSwords", "Katana", "Sword", "Axe", "Knife" }
local function isSword(t)
    for _, nm in ipairs(SWORD) do
        if t.Name:find(nm) then return true end
    end
    return false
end
local function autoEquip()
    if not F.AutoWeapon then return end
    local c, hum = getChar()
    if not hum or not c then return end
    local held
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") then held = t break end
    end
    if held and isSword(held) then return end        -- ถืออาวุธอยู่แล้ว
    local bp = plr:FindFirstChild("Backpack")
    if not bp then return end
    local fallback
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            fallback = fallback or t
            if isSword(t) then pcall(function() hum:EquipTool(t) end) return end
        end
    end
    -- ไม่มีอาวุธที่รู้จักในกระเป๋า: ถ้ามือว่างค่อยถือชิ้นแรก (ไม่ทับของที่ถืออยู่)
    if not held and fallback then pcall(function() hum:EquipTool(fallback) end) end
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
            if h and r then
                local entry = { m = m, h = h, r = r, kind = kind }
                if kind == "animal" then
                    -- "BrownOwl" -> "brown owl" แล้วจับต้นคำ กัน "Fowl" ถูกนับเป็น Owl
                    local lname = m.Name:gsub("(%l)(%u)", "%1 %2"):lower()
                    for _, sp in ipairs(SPECIES) do
                        if lname:find("%f[%a]" .. sp:lower()) then entry.species = sp break end
                    end
                end
                out[#out+1] = entry
            end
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
           and ((t.kind == "ghost" and wantGhost) or (t.kind == "animal" and wantAnimal))
           and (t.kind ~= "animal"
                or (t.species and F.Species[t.species])
                or (not t.species and F.OtherAnimals)) then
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

--====================================================  HEAL helper
-- ผ้าพันแผลอัตโนมัติ + ตัวตรวจว่าเลือดขึ้นจริงไหม (ไม่ขึ้น 3 ครั้งติด = พัก 30 วิ)
local lastHeal, healFail, healBlockUntil = 0, 0, 0
local function tryHeal(hum)
    if not Bandage then return end
    local now = os.clock()
    if now < healBlockUntil or now - lastHeal < 2.5 then return end
    lastHeal = now
    local before = hum.Health
    pcall(function() Bandage:FireServer() end)
    -- เช็ก 1.2 วิ ทุก 0.2 วิ: ถ้าเลือดเคยสูงกว่าเดิมแม้แต่ครั้งเดียวถือว่าได้ผล (กันโดนตีระหว่างรอ)
    task.spawn(function()
        local peak = before
        for _ = 1, 6 do
            task.wait(0.2)
            local _, h = getChar()
            if not h then return end
            if h.Health > peak then peak = h.Health end
        end
        if peak <= before + 0.5 then
            healFail = healFail + 1
            if healFail >= 3 then
                healFail = 0
                healBlockUntil = os.clock() + 30
                pcall(function()
                    UI:Notify({ Title = "ผ้าพันแผล", Text = "ใช้แล้วเลือดไม่ขึ้น 3 ครั้ง พักระบบนี้ 30 วิ", Duration = 4 })
                end)
            end
        else
            healFail = 0
        end
    end)
end

--====================================================  MAIN LOOP: ล่า + รักษา
local skipUntil = setmetatable({}, { __mode = "k" })   -- เป้าที่ไปไม่ถึง ข้าม 10 วิ
local curTarget, curBestD, curSince = nil, 0, 0

task.spawn(function()
    while Hub.Running do
        pcall(function()
            local c, hum, hrp = getChar()
            if not (hum and hrp) or hum.Health <= 0 then
                Hub.State = "รอเกิดใหม่"
                return
            end
            local pct = hum.Health / math.max(hum.MaxHealth, 1) * 100

            if F.AutoHeal and pct < F.HealAt then tryHeal(hum) end

            if not F.AutoFarm then
                Hub.State = "พร้อม"
                return
            end

            -- ล่า
            if not (Swing and Hit) then
                Hub.State = "ไม่พบ remote ตี"
                return
            end
            Hub.State = "ล่า"
            local now = os.clock()
            local near = collect(80)
            local best
            for _, t in ipairs(near) do
                local exp = skipUntil[t.m]
                if exp and now >= exp then skipUntil[t.m] = nil exp = nil end
                -- ข้ามเป้าที่อยู่สูง/ต่ำเกินเอื้อม (สัตว์บิน) และเป้าที่ถูกขึ้นบัญชีดำ
                if not exp and math.abs(t.r.Position.Y - hrp.Position.Y) <= F.MaxDY then
                    best = t
                    break
                end
            end
            if not best then
                Hub.State = "ไม่มีเป้าที่ไปถึงได้"
                return
            end

            -- เดินเข้าหาแล้วไม่ใกล้ขึ้นใน 4 วิ = ไปไม่ถึง ข้ามเป้านี้ 10 วิ
            if best.m ~= curTarget then
                curTarget, curBestD, curSince = best.m, best.d, now
            elseif best.d <= F.HitRange or best.d < curBestD - 0.5 then
                curBestD, curSince = math.min(curBestD, best.d), now
            elseif now - curSince > 4 then
                skipUntil[best.m] = now + 10
                curTarget = nil
                return
            end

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
                local p = best.r.Position
                hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(p.X, hrp.Position.Y, p.Z))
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
        task.wait(math.max(F.Interval, 0.15))
    end
end)

--====================================================  ESP ผี
local function clearESP()
    for _, g in ipairs(Hub.ESP) do pcall(function() g:Destroy() end) end
    Hub.ESP = {}
end

task.spawn(function()
    while Hub.Running do
        if F.ESP then
            local seen = {}
            for _, t in ipairs(collect(400)) do
                local bb = t.r:FindFirstChild("2KESPGhost")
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

--====================================================  ESP จุดย่าง (client เท่านั้น)
local COOKED_AT, BURNT_AT = 70, 238
pcall(function()
    local cr  = Systems and Systems:FindFirstChild("Crafting")
    local cfg = cr and cr:FindFirstChild("RoastConfig")
    if cfg then
        local r = require(cfg)
        COOKED_AT = r.CookedAt or COOKED_AT
        BURNT_AT  = r.BurntAbove or BURNT_AT
    end
end)

local COL_IDLE  = Color3.fromRGB(190, 190, 190)
local COL_COOK  = Color3.fromRGB(255, 205, 120)
local COL_READY = Color3.fromRGB(120, 255, 140)
local COL_BURNT = Color3.fromRGB(255, 90, 90)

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
        local hp, mx = hum and hum.Health or 0, hum and hum.MaxHealth or 0
        local g = collect(120)
        local txt = ("HP %.0f/%.0f (%.0f%%) | %s | เป้าใน 120: %d | swings %d | ดาเมจ %.0f")
            :format(hp, mx, mx > 0 and hp / mx * 100 or 0, Hub.State, #g,
                Hub.Stats.swings, Hub.Stats.dmg)
        pcall(function() UI:SetStatus(txt) end)
        task.wait(0.6)
    end
end)

--====================================================  UI
UI:SetTitle("2K | Night Survivor")

local tabS = UI:Tab("รักษา")
local secHeal = tabS:Section("รักษา")
secHeal:Toggle({ Name = "ผ้าพันแผลอัตโนมัติ", Desc = "ยังไม่ยืนยันว่าเลือดขึ้นจริง — ถ้าไม่ขึ้น 3 ครั้งจะพักเอง", Default = F.AutoHeal,
    Callback = function(v) F.AutoHeal = v end })
secHeal:Slider({ Name = "ใช้เมื่อเลือดต่ำกว่า", Min = 20, Max = 90, Step = 5, Default = F.HealAt, Suffix = " %",
    Callback = function(v) F.HealAt = v end })
secHeal:Button({ Name = "อัพ MaxHealth (ใช้ StatPoints ทั้งหมด)", Desc = "เพิ่มเลือดสูงสุดฝั่งเซิร์ฟเวอร์",
    Callback = function()
        if not StatUp then return end
        local spent, stuck = 0, 0
        for _ = 1, 60 do
            local p = plr:GetAttribute("StatPoints") or 0
            if p <= 0 then break end
            pcall(function() StatUp:FireServer("MaxHealth") end)
            spent = spent + 1
            task.wait(0.15)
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
secHeal:Toggle({ Name = "ถืออาวุธอัตโนมัติ", Desc = "ต้องถือดาบถึงจะทำดาเมจได้", Default = F.AutoWeapon,
    Callback = function(v) F.AutoWeapon = v end })
secHeal:Label("ไม่แตะ WalkSpeed — เดินด้วยความเร็วปกติของเกม")

local tabN = UI:Tab("ล่าผี")
local secF = tabN:Section("AUTO ATTACK")
secF:Toggle({ Name = "ล่าอัตโนมัติ", Default = false, Callback = function(v) F.AutoFarm = v end })
secF:Dropdown({ Name = "เป้าหมาย", Options = { "ผี (Ghosts)", "สัตว์ (Animals)", "ทั้งสอง" }, Default = F.Target,
    Callback = function(v) F.Target = v end })
secF:Slider({ Name = "ระยะตี (เซิร์ฟเวอร์รับ ≤5)", Min = 3, Max = 5, Step = 0.1, Default = F.HitRange, Suffix = " studs",
    Callback = function(v) F.HitRange = v end })
secF:Slider({ Name = "จังหวะสวิง", Min = 0.15, Max = 0.8, Step = 0.02, Default = F.Interval, Suffix = "s",
    Callback = function(v) F.Interval = v end })
secF:Toggle({ Name = "เดินเข้าหาเป้า (MoveTo)", Default = F.Approach, Callback = function(v) F.Approach = v end })
secF:Slider({ Name = "ข้ามเป้าที่สูง/ต่ำกว่าเราเกิน", Min = 3, Max = 30, Step = 1, Default = F.MaxDY, Suffix = " studs",
    Desc = "กันล็อกสัตว์บินที่ไปไม่ถึง", Callback = function(v) F.MaxDY = v end })
secF:Toggle({ Name = "ESP ผี + HP", Default = F.ESP, Callback = function(v) F.ESP = v end })
secF:Toggle({ Name = "ESP จุดย่าง (สถานะ/heat)", Desc = "แสดงสถานะ stand แค่ฝั่ง client", Default = F.RoastESP,
    Callback = function(v) F.RoastESP = v end })

local tabA = UI:Tab("เลือกสัตว์")
local secA = tabA:Section("ชนิดสัตว์ที่จะล่า (ใช้เมื่อเป้าหมายเป็นสัตว์)")
secA:Label("ตั้งเป้าหมายเป็น 'สัตว์' หรือ 'ทั้งสอง' ในแท็บล่าผีก่อน")
for _, sp in ipairs(SPECIES) do
    secA:Toggle({ Name = sp, Default = F.Species[sp], Callback = function(v) F.Species[sp] = v end })
end
secA:Toggle({ Name = "สัตว์ชนิดอื่นที่ไม่อยู่ในรายการ", Default = F.OtherAnimals,
    Callback = function(v) F.OtherAnimals = v end })
secA:Button({ Name = "Print รายชื่อสัตว์ในแมพ", Desc = "ดูชื่อจริง/จำนวนของสัตว์ที่ยังมีชีวิต", Callback = function()
    local count = {}
    local A = workspace:FindFirstChild("Animals")
    if A then
        for _, m in ipairs(A:GetChildren()) do
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then count[m.Name] = (count[m.Name] or 0) + 1 end
        end
    end
    local out = {}
    for n, c in pairs(count) do out[#out+1] = ("%s x%d"):format(n, c) end
    table.sort(out)
    print("[2K] animals:\n" .. (#out > 0 and table.concat(out, "\n") or "(ไม่พบ workspace.Animals หรือไม่มีตัวที่มีชีวิต)"))
end })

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

local tabSys = UI:Tab("ระบบ")
local secSys = tabSys:Section("ทั่วไป")
secSys:Toggle({ Name = "Anti-AFK", Desc = "กันถูกเตะตอนไม่ขยับนาน", Default = F.AntiAFK,
    Callback = function(v) F.AntiAFK = v end })
secSys:Label("ค่าที่ตั้งไว้บันทึกอัตโนมัติ (ไฟล์ " .. SAVE_FILE .. ") — 'ล่าอัตโนมัติ' จะเริ่มที่ปิดเสมอ")
secSys:Button({ Name = "บันทึกค่าเดี๋ยวนี้", Callback = function()
    local ok = saveNow()
    UI:Notify({ Title = "บันทึกค่า", Text = ok and "บันทึกแล้ว" or "executor นี้ไม่รองรับ writefile", Duration = 3 })
end })
secSys:Button({ Name = "ลบไฟล์ค่าที่บันทึก", Desc = "รอบหน้าที่เปิดสคริปต์จะกลับเป็นค่าเริ่มต้น", Callback = function()
    local ok = pcall(function() if delfile and isfile and isfile(SAVE_FILE) then delfile(SAVE_FILE) end end)
    pcall(function() lastSaved = HttpService:JSONEncode(snapshot()) end)   -- กันเซฟทับทันที
    UI:Notify({ Title = "ลบไฟล์", Text = ok and "ลบแล้ว (จะบันทึกใหม่เมื่อคุณเปลี่ยนค่าครั้งถัดไป)" or "ลบไม่ได้", Duration = 4 })
end })

UI:AddSettingsTab()
UI:Toggle(true)
print("[2K] Night Survivor v13 loaded")
