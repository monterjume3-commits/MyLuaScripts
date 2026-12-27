-- 2K | ซอยนี้มีผีบุก — Master Hub (Verified Actions)
if getgenv().TwoK then pcall(getgenv().TwoK.Stop) end

local Players = game:GetService("Players")
local LP      = Players.LocalPlayer
local RS      = game:GetService("ReplicatedStorage")
local VUS     = game:GetService("VirtualUser")

local Net = RS:WaitForChild("Net")
local Act = Net:WaitForChild("Act")

local Hub = { Running = true, Flags = {}, Conns = {} }
getgenv().TwoK = Hub

Hub.Flags = {
    -- Auto Up
    AutoUp     = false,
    AutoStar   = false,
    TargetHero = "All",
    UpCount    = 1,
    -- Auto Team
    AutoTeam   = false,
    -- Auto Gacha / Roll
    AutoRoll   = false,
    RollType   = "ticket", -- ticket / gem
    -- Auto Farm & Daily
    AutoDaily  = false,
    AutoQuest  = false,
    AutoAlbum  = false,
    -- Auto Fish
    AutoFish   = false,
    FishZone   = 2,
    CastDelay  = 2.2,
    ReelInterval = 0.18,
    MaxReel    = 14,
    ReelFalse  = false,
    AutoZone   = true,
    FishRest   = 1.0,
}

local calls = {}
local function allow(limit)
    local now = os.clock()
    for i = #calls, 1, -1 do
        if now - calls[i] > 1 then table.remove(calls, i) end
    end
    if #calls >= (limit or 10) then return false end
    calls[#calls + 1] = now
    return true
end

local function act(...)
    while not allow(8) do
        if not Hub.Running then return false end
        task.wait()
    end
    local args = table.pack(...)
    return (pcall(function()
        Act:FireServer(table.unpack(args, 1, args.n))
    end))
end

-- Find profile data in GC
local function findProfile()
    for _, v in pairs(getgc(true)) do
        if type(v) == "table" then
            local lv, star, team = rawget(v, "lv"), rawget(v, "star"), rawget(v, "team")
            if type(lv) == "table" and type(star) == "table" and type(team) == "table"
                and type(rawget(v, "ticket")) == "number" and type(rawget(v, "gem")) == "number" then
                return v
            end
        end
    end
    return nil
end

local cached, cachedAt = nil, 0
local function getProfile()
    if cached and os.clock() - cachedAt < 3 then return cached end
    if not getgc then warn("[2K] ตัวรันไม่รองรับ getgc") return nil end
    cached, cachedAt = findProfile(), os.clock()
    if not cached then warn("[2K] หาข้อมูลผู้เล่นไม่เจอ") end
    return cached
end

local function try(f)
    local ok, err = pcall(f)
    if not ok then warn("[2K] error:", err) end
end

-- ฮีโร่ที่จะอัป: ตัวที่เลือก หรือทุกตัว
local function targets(p)
    local t = Hub.Flags.TargetHero
    local out = {}
    for id in pairs(p.lv) do
        if t == "All" or tostring(id) == t then table.insert(out, id) end
    end
    return out
end

local function heroList()
    local list = { "All" }
    local p = getProfile()
    if p and p.lv then
        for id in pairs(p.lv) do table.insert(list, tostring(id)) end
        table.sort(list)
    end
    return list
end

-- ===== UI (2K Prism) =====
local UI = loadstring(game:HttpGet("https://ai.zeinstore.xyz/prism.luau"))()
Hub.UI = UI
UI:SetTitle("2K | ซอยนี้มีผีบุก — Master Hub")

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    pcall(function() UI:Destroy() end)
end

-- Tabs
local T1 = UI:Tab("HERO")
local S1 = T1:Section("อัปเกรด & จัดทีม")

S1:Dropdown({ Name = "ฮีโร่ที่จะอัป", Options = heroList(), Default = "All", Callback = function(v) Hub.Flags.TargetHero = v end })
S1:Toggle({ Name = "เพิ่มดาวอัตโนมัติ", Default = false, Callback = function(v) Hub.Flags.AutoStar = v end })
S1:Toggle({ Name = "อัปเลเวลฮีโร่อัตโนมัติ", Default = false, Callback = function(v) Hub.Flags.AutoUp = v end })
S1:Slider({ Name = "จำนวนครั้งต่อรอบ", Min = 1, Max = 50, Step = 1, Default = 1, Callback = function(v) Hub.Flags.UpCount = v end })
S1:Toggle({ Name = "จัดทีมอัตโนมัติ (ตัวเลเวลสูงสุด)", Default = false, Callback = function(v) Hub.Flags.AutoTeam = v end })
S1:Button({ Name = "กดอัปเลเวลทันที 1 ครั้ง", Callback = function()
    local p = getProfile()
    if not p then return end
    for _, id in ipairs(targets(p)) do act("up", id, Hub.Flags.UpCount) task.wait(0.1) end
end })

local T2 = UI:Tab("GACHA & DAILY")
local S2 = T2:Section("สุ่ม & เควสประจำวัน")

S2:Dropdown({ Name = "ประเภทสุ่ม", Options = { "ticket", "gem" }, Default = "ticket", Callback = function(v) Hub.Flags.RollType = v end })
S2:Toggle({ Name = "สุ่มกาชาอัตโนมัติ (x10)", Default = false, Callback = function(v) Hub.Flags.AutoRoll = v end })
S2:Toggle({ Name = "รับของรางวัลรายวัน", Default = false, Callback = function(v) Hub.Flags.AutoDaily = v end })
S2:Toggle({ Name = "เคลมเควสอัตโนมัติ", Default = false, Callback = function(v) Hub.Flags.AutoQuest = v end })
S2:Toggle({ Name = "เคลมอัลบั้มอัตโนมัติ", Default = false, Callback = function(v) Hub.Flags.AutoAlbum = v end })

local T3 = UI:Tab("FISH")
local S3 = T3:Section("ระบบตกปลาอัตโนมัติ")

S3:Toggle({ Name = "Auto ตกปลา", Default = false, Callback = function(v) Hub.Flags.AutoFish = v end })
S3:Slider({ Name = "Zone ตกปลา", Min = 1, Max = 8, Step = 1, Default = 2, Callback = function(v) Hub.Flags.FishZone = v; Hub.ZoneDone = false end })
S3:Toggle({ Name = "เปลี่ยนโซนอัตโนมัติ", Default = true, Callback = function(v) Hub.Flags.AutoZone = v; Hub.ZoneDone = false end })
S3:Toggle({ Name = "ส่ง reel(false) หลังดึงครบ", Default = false, Callback = function(v) Hub.Flags.ReelFalse = v end })

-- ===== LOOPS =====

-- 1. Auto Up & Team
table.insert(Hub.Conns, task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoUp then
            try(function()
                local p = getProfile()
                if p and p.lv then
                    for _, id in ipairs(targets(p)) do
                        if not Hub.Running or not Hub.Flags.AutoUp then break end
                        act("up", id, Hub.Flags.UpCount)
                        task.wait(0.2)
                    end
                end
            end)
        end
        if Hub.Flags.AutoStar then
            try(function()
                local p = getProfile()
                if p then
                    for _, id in ipairs(targets(p)) do
                        if not Hub.Running or not Hub.Flags.AutoStar then break end
                        act("star", id)
                        task.wait(0.3)
                    end
                end
            end)
        end
        if Hub.Flags.AutoTeam then
            try(function()
                local p = getProfile()
                if p and p.lv then
                    local best = {}
                    for id, lv in pairs(p.lv) do table.insert(best, {id = id, lv = lv}) end
                    table.sort(best, function(a, b) return a.lv > b.lv end)
                    local list = {}
                    for i = 1, math.min(4, #best) do table.insert(list, best[i].id) end
                    if #list > 0 then act("team", list) end
                end
            end)
        end
        task.wait(3)
    end
end))

-- 2. Auto Roll & Daily/Quest/Album
table.insert(Hub.Conns, task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoRoll then
            try(function()
                local p = getProfile()
                if p then
                    local cur = Hub.Flags.RollType
                    if cur == "ticket" and (p.ticket or 0) >= 10 then
                        act("roll", "x10", "ticket")
                    elseif cur == "gem" and (p.gem or 0) >= 10000 then
                        act("roll", "x10", "gem")
                    end
                end
            end)
            task.wait(2)
        end
        if Hub.Flags.AutoDaily then pcall(function() act("daily") end); task.wait(1) end
        if Hub.Flags.AutoQuest then
            pcall(function() for i = 1, 10 do act("quest", i) task.wait(0.2) end end)
            task.wait(5)
        end
        if Hub.Flags.AutoAlbum then
            pcall(function()
                for _, k in ipairs({"s_rama", "s_meme", "s_work", "s_forest", "s_tale", "s_fun", "s_far"}) do
                    act("album", k)
                    task.wait(0.2)
                end
            end)
            task.wait(8)
        end
        task.wait(1)
    end
end))

-- 3. Auto Fishing Loop (ตามสคริปต์ตกปลาที่ใช้ได้)
local function fishing()
    return Hub.Running and Hub.Flags.AutoFish
end

local function sleep(seconds)
    local finish = os.clock() + seconds
    while fishing() and os.clock() < finish do task.wait() end
    return fishing()
end

local function fishOnce()
    if Hub.Flags.AutoZone and not Hub.ZoneDone then
        Hub.ZoneDone = true
        act("town", Hub.Flags.FishZone)
        if not sleep(0.6) then return end
    end
    act("cast")
    if not sleep(Hub.Flags.CastDelay) then return end
    for _ = 1, Hub.Flags.MaxReel do
        act("reel", true)
        if not sleep(Hub.Flags.ReelInterval) then return end
    end
    if Hub.Flags.ReelFalse then act("reel", false) end
    sleep(Hub.Flags.FishRest)
end

table.insert(Hub.Conns, task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoFish then
            fishOnce()
        else
            Hub.ZoneDone = false
            task.wait(0.3)
        end
    end
end))

-- Anti-AFK
Hub.Conns[#Hub.Conns + 1] = LP.Idled:Connect(function()
    pcall(function()
        VUS:CaptureController()
        VUS:ClickButton2(Vector2.new(0, 0))
    end)
end)

UI:AddSettingsTab()
UI:Toggle(true)