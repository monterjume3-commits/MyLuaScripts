--[[ 2K | ท่าเรือข้ามฟาก v4
     กด "รีเฟรชรายชื่อท่า" -> แสดงทุกท่าเป็นปุ่ม กดท่าที่ต้องการเพื่อลงเรือ
     เก็บไว้: ลงเรือท่าไหนก็ได้ (สุ่ม) + วาปไปบูธตั๋ว + Anti-AFK
     Act:InvokeServer("graveInfo", nil) -> (true, data)  data.Servers = { {Id, Name, N, Max} }
     Act:InvokeServer("graveGo", serverId) | graveGo(nil) = สุ่มท่า ]]
if getgenv().TwoK then pcall(getgenv().TwoK.Stop) end
local Hub = {
    Running = true,
    Flags = { WarpBooth = true },
    Conns = {}, Servers = {}, Info = nil, Busy = false, BusyToken = nil, Btns = {},
}
getgenv().TwoK = Hub

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local shop = RS:WaitForChild("ShopRemotes", 15)
local Act = shop and shop:WaitForChild("Act", 15)
if not Act then warn("[2K-ท่าเรือ] ไม่พบ ShopRemotes.Act"); return end

local okUI, UI = pcall(function()
    return loadstring(game:HttpGet("https://ai.zeinstore.xyz/prism.luau"))()
end)
if not okUI or not UI then warn("[2K-ท่าเรือ] โหลด UI ไม่สำเร็จ: " .. tostring(UI)); return end
Hub.UI = UI
UI:SetTitle("2K | ท่าเรือข้ามฟาก v4")

local function notify(txt, dur)
    pcall(function() UI:Notify({ Title = "ท่าเรือข้ามฟาก", Text = tostring(txt), Duration = dur or 6 }) end)
    print("[2K-ท่าเรือ]", tostring(txt))
end

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    table.clear(Hub.Conns)
    pcall(function() UI:Destroy() end)
end

--==================== วาป ====================--
local BOOTH = Vector3.new(29.2, 1.4, 325)

local function warpBooth()
    local ch = LP.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    if not root then notify("ยังไม่มีตัวละคร (รอ respawn)"); return false end
    pcall(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(BOOTH + Vector3.new(0, 4, 0))
    end)
    return true
end

--==================== อ่านรายชื่อท่า ====================--
local function refreshPiers(silent)
    local ok, a, b = pcall(function() return Act:InvokeServer("graveInfo", nil) end)
    if not ok then notify("graveInfo error: " .. tostring(a)); return false end
    local data = (type(b) == "table") and b or ((type(a) == "table") and a or nil)
    if not data then
        notify("graveInfo คืนค่าไม่ครบ: " .. tostring(a) .. " / " .. tostring(b))
        return false
    end
    Hub.Info = data
    Hub.Servers = type(data.Servers) == "table" and data.Servers or {}
    if not silent and #Hub.Servers == 0 then
        notify("ไม่พบท่า (Open=" .. tostring(data.Open) .. " Ready=" .. tostring(data.Ready) .. ")")
    end
    return true
end

local function findServer(id)
    for _, s in ipairs(Hub.Servers) do
        if s.Id == id then return s end
    end
end

local function pierLabel(s)
    return string.format("%s • %d/%d", tostring(s.Name), tonumber(s.N) or 0, tonumber(s.Max) or 25)
end

local function isFull(s)
    return (tonumber(s.N) or 0) >= (tonumber(s.Max) or 25)
end

--==================== ขึ้นเรือ ====================--
local function goPier(id, label)
    if Hub.Busy then notify("กำลังทำรายการอยู่ รอแป๊บ"); return end
    Hub.Busy = true
    local token = {}
    Hub.BusyToken = token
    -- กัน Busy ค้างถ้าเซิร์ฟเวอร์ไม่ตอบ
    task.delay(10, function()
        if Hub.BusyToken == token then Hub.Busy = false end
    end)
    task.spawn(function()
        if Hub.Flags.WarpBooth then
            if not warpBooth() then Hub.Busy = false; return end
            task.wait(0.4)
        end
        local ok, a, b = pcall(function() return Act:InvokeServer("graveGo", id) end)
        Hub.Busy = false
        if not ok then notify("graveGo error: " .. tostring(a)); return end
        if a == true then
            notify("ขึ้นเรือแล้ว → " .. tostring(label or "ท่าไหนก็ได้"))
        else
            notify("ไม่สำเร็จ: " .. tostring(b or a))
        end
    end)
end

-- กดปุ่มท่า: รีเฟรชข้อมูลล่าสุดก่อน แล้วค่อยเช็คเต็ม/ลงเรือ
local function goSelected(id)
    task.spawn(function()
        if not refreshPiers(true) then return end
        local s = findServer(id)
        if not s then notify("ท่านี้หายไปแล้ว — กดรีเฟรช"); return end
        if isFull(s) then notify("ท่านี้เต็มแล้ว: " .. pierLabel(s)); return end
        goPier(s.Id, s.Name)
    end)
end

--==================== UI ====================--
local Tab = UI:Tab("ท่าเรือ")

local S1 = Tab:Section("ทั่วไป")
S1:Button({ Name = "วาปไปท่าเรือ (บูธตั๋ว)", Callback = function() if warpBooth() then notify("ถึงท่าเรือ") end end })
S1:Toggle({
    Name = "วาปไปท่าเรือก่อนขึ้นเรือ", Default = true,
    Callback = function(v) Hub.Flags.WarpBooth = v end,
})
S1:Button({ Name = "ลงเรือท่าไหนก็ได้ (สุ่ม)", Callback = function() goPier(nil, "ท่าไหนก็ได้") end })

local S2 = Tab:Section("เลือกท่า (กดชื่อท่าเพื่อลงเรือ)")
local statusLabel = S2:Label("กด 'รีเฟรชรายชื่อท่า' ก่อน")

local function updateButtons()
    for _, s in ipairs(Hub.Servers) do
        local id, label = s.Id, pierLabel(s)
        local btn = Hub.Btns[id]
        if not btn then
            -- สร้างปุ่มครั้งเดียวต่อท่า (ไลบรารีนี้ไม่มีวิธีลบปุ่มที่ยืนยันได้)
            Hub.Btns[id] = S2:Button({ Name = label, Callback = function() goSelected(id) end }) or true
        elseif type(btn) == "table" then
            -- ลองอัปเดตชื่อปุ่มเป็นจำนวนคนล่าสุด (ถ้าไลบรารีรองรับ)
            for _, m in ipairs({ "SetName", "SetText", "Set" }) do
                if type(btn[m]) == "function" and pcall(btn[m], btn, label) then break end
            end
        end
    end
end

S2:Button({
    Name = "รีเฟรชรายชื่อท่า",
    Callback = function()
        task.spawn(function()
            if not refreshPiers(false) then return end
            updateButtons()
            local t = {}
            for i, s in ipairs(Hub.Servers) do t[#t + 1] = i .. ") " .. pierLabel(s) end
            pcall(function()
                statusLabel:Set(string.format("พบ %d ท่า • Open=%s Ready=%s",
                    #Hub.Servers, tostring(Hub.Info.Open), tostring(Hub.Info.Ready)))
            end)
            if #t > 0 then notify(table.concat(t, "\n"), 10) end
        end)
    end,
})

UI:AddSettingsTab()

--==================== loops ====================--
task.spawn(function()
    task.wait(1.5)
    if Hub.Running and pcall(refreshPiers, true) then pcall(updateButtons) end
end)

table.insert(Hub.Conns, LP.Idled:Connect(function()
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController(); vu:ClickButton2(Vector2.new())
    end)
end))

UI:Toggle(true)
