-- drive_drag.lua — assertions untuk drag menu (jalan setelah santa_letter.lua)
local env = MOCK.env

local fails = 0
local function check(cond, msg)
    if cond then
        print('  ok   ' .. msg)
    else
        fails = fails + 1
        print('  FAIL ' .. msg)
    end
end

local function find(root, path)
    local x = root
    for name in string.gmatch(path, '[^/]+') do
        if not x then return nil end
        x = x:FindFirstChild(name)
    end
    return x
end

local function fire(sig, input)
    local list = sig and sig._conns or {}
    for i = 1, #list do
        if list[i].Connected then list[i].Function(input) end
    end
end

local function newInput(userType, x, y)
    return { UserInputType = userType, Position = Vector2.new(x, y) }
end

local function finish()
    if fails > 0 then
        error(('%d check gagal'):format(fails), 0)
    end
    print('ALL OK')
end

print('=== drive drag ===')

local menu = MOCK.hui and MOCK.hui:FindFirstChild('SantaAutoMenu')
check(menu ~= nil, 'ScreenGui SantaAutoMenu ada di gethui')
if not menu then finish() return end

local panel = find(menu, 'Panel')
local title = find(menu, 'Panel/TitleBar/Title')
local btnMin = find(menu, 'Panel/TitleBar/Min')
local body = find(menu, 'Panel/Body')

check(panel ~= nil and title ~= nil and btnMin ~= nil and body ~= nil, 'widget drag lengkap (Panel, Title, Min, Body)')
if not (panel and title and btnMin and body) then finish() return end

check(title.Active == true, 'Title Active=true (bisa nerima input drag)')

local uis = game:GetService('UserInputService')
check(uis ~= nil, 'UserInputService bisa diambil')

-- posisi awal default
check(panel.Position.X.Offset == 14 and panel.Position.Y.Offset == 90,
    ('posisi awal (14, 90) — got (%d, %d)'):format(panel.Position.X.Offset, panel.Position.Y.Offset))

-- viewport buat clamp (mock: fallback ke ScreenGui.AbsoluteSize)
menu.AbsoluteSize = Vector2.new(1280, 720)

-- 1. drag pakai mouse: (200,100) -> (260,140) = geser +60,+40
local m = newInput(Enum.UserInputType.MouseButton1, 200, 100)
fire(title.InputBegan, m)
m.Position = Vector2.new(260, 140)
fire(uis.InputChanged, m)
check(panel.Position.X.Offset == 74 and panel.Position.Y.Offset == 130,
    ('mouse drag +60,+40 -> (74, 130) — got (%d, %d)'):format(panel.Position.X.Offset, panel.Position.Y.Offset))
check(type(env.SantaAutoMenuPos) == 'table' and env.SantaAutoMenuPos.x == 74 and env.SantaAutoMenuPos.y == 130,
    'posisi disimpan di env.SantaAutoMenuPos')

-- 2. clamp kanan/bawah: geser jauh ke (5000, 5000)
m.Position = Vector2.new(5000, 5000)
fire(uis.InputChanged, m)
check(panel.Position.X.Offset == 1280 - 276 and panel.Position.Y.Offset == 720 - 184,
    ('clamp kanan/bawah -> (1004, 536) — got (%d, %d)'):format(panel.Position.X.Offset, panel.Position.Y.Offset))

-- 3. clamp kiri/atas: geser jauh ke negatif
m.Position = Vector2.new(-5000, -5000)
fire(uis.InputChanged, m)
check(panel.Position.X.Offset == 0 and panel.Position.Y.Offset == 0,
    ('clamp kiri/atas -> (0, 0) — got (%d, %d)'):format(panel.Position.X.Offset, panel.Position.Y.Offset))

-- 4. lepas mouse -> drag berhenti
m.Position = Vector2.new(100, 100)
fire(uis.InputChanged, m)
local lx, ly = panel.Position.X.Offset, panel.Position.Y.Offset
fire(uis.InputEnded, m)
local m2 = newInput(Enum.UserInputType.MouseButton1, 300, 300)
m2.Position = Vector2.new(400, 400)
fire(uis.InputChanged, m2)
check(panel.Position.X.Offset == lx and panel.Position.Y.Offset == ly,
    ('setelah InputEnded, geser mouse lain nggak mindahin panel — tetap (%d, %d)'):format(lx, ly))

-- 5. touch juga bisa; mouse button lain (kanan) nggak
local t = newInput(Enum.UserInputType.Touch, 100, 100)
fire(title.InputBegan, t)
t.Position = Vector2.new(180, 160)
fire(uis.InputChanged, t)
check(panel.Position.X.Offset == lx + 80 and panel.Position.Y.Offset == ly + 60,
    ('touch drag +80,+60 -> (%d, %d)'):format(lx + 80, ly + 60))
fire(uis.InputEnded, t)

local r = newInput(Enum.UserInputType.MouseButton2, 100, 100)
local bx, by = panel.Position.X.Offset, panel.Position.Y.Offset
fire(title.InputBegan, r)
r.Position = Vector2.new(250, 250)
fire(uis.InputChanged, r)
check(panel.Position.X.Offset == bx and panel.Position.Y.Offset == by,
    'klik kanan nggak memulai drag')

-- 6. saat dilipat (Min), tinggi panel = TITLE_H (30) buat clamp bawah
fire(btnMin.MouseButton1Click, nil)
check(body.Visible == false, 'Min: body tersembunyi')
local t2 = newInput(Enum.UserInputType.Touch, 50, 50)
fire(title.InputBegan, t2)
t2.Position = Vector2.new(50, 5000)
fire(uis.InputChanged, t2)
check(panel.Position.Y.Offset == 720 - 30,
    ('saat dilipat clamp bawah pakai TITLE_H -> 690 — got %d'):format(panel.Position.Y.Offset))
fire(uis.InputEnded, t2)
fire(btnMin.MouseButton1Click, nil)
check(body.Visible == true, 'Min: body kebuka lagi')

finish()
