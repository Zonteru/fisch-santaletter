-- drive_watchdog.lua — assertions untuk watchdog menu (jalan setelah santa_letter.lua)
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

-- ambil satu callback task.delay yang paling dekat waktunya, majuin MOCK.now ke waktunya
local function nextDelayed()
    local list = MOCK.delayed or {}
    local best, bestAt = nil, nil
    for i, d in ipairs(list) do
        if bestAt == nil or d.at < bestAt then best, bestAt = i, d.at end
    end
    if not best then return nil end
    local d = table.remove(list, best)
    if d.at > MOCK.now then MOCK.now = d.at end
    return d
end

local function finish()
    if fails > 0 then
        error(('%d check gagal'):format(fails), 0)
    end
    print('ALL OK')
end

print('=== drive watchdog ===')

local menu = MOCK.hui and MOCK.hui:FindFirstChild('SantaAutoMenu')
check(menu ~= nil, 'menu awal ada di gethui')
if not menu then finish() return end

check(#(MOCK.delayed or {}) >= 1, 'watchdog kejadwal lewat task.delay')
local wishLabel = find(menu, 'Panel/Body/WishLabel')
check(wishLabel ~= nil and wishLabel.Text:find('tersedia', 1, true) ~= nil,
    'label wish awal: ' .. tostring(wishLabel and wishLabel.Text))

-- 1. game ngehapus menu (mis. respawn/teleport/cleanup)
menu:Destroy()
check(MOCK.hui:FindFirstChild('SantaAutoMenu') == nil, 'menu kehapus dari gethui')

local d1 = nextDelayed()
check(d1 ~= nil, 'ada tick watchdog buat dijalanin')
if d1 then d1.fn() end

local menu2 = MOCK.hui:FindFirstChild('SantaAutoMenu')
check(menu2 ~= nil, 'menu dibikin ulang otomatis')
check(menu2 ~= menu, 'menu baru (instance beda dari yang kehapus)')
if not menu2 then finish() return end

local wish2 = find(menu2, 'Panel/Body/WishLabel')
local toggle2 = find(menu2, 'Panel/Body/Toggle')
local toggleState2 = find(menu2, 'Panel/Body/ToggleState')
local status2 = find(menu2, 'Panel/Body/StatusLabel')
check(wish2 ~= nil and wish2.Text:find('tersedia', 1, true) ~= nil,
    'label wish menu baru ikut ke-restore: ' .. tostring(wish2 and wish2.Text))
check(toggleState2 ~= nil and toggleState2.Text:sub(1, 3) == 'OFF', 'toggle menu baru OFF')
check(status2 ~= nil and status2.Text:sub(1, 7) == 'Status:', 'label status menu baru keisi')

-- handler ke-sambungin lagi: drag conns lama di-disconnect, conns baru 3 (began/changed/ended)
local conns = env.SantaAutoMenuConns or {}
local allConnected = #conns == 3
for _, c in ipairs(conns) do
    if not c.Connected then allConnected = false end
end
check(allConnected, 'listener input (drag) ke-connect ulang: ' .. #conns .. ' conn aktif')

-- toggle di menu baru masih jalan penuh
firesignal(toggle2.MouseButton1Click)
check(env.SantaAutoLastResult == 'done', 'toggle menu baru jalan -> hasil: ' .. tostring(env.SantaAutoLastResult))
check(env.SantaAuto and env.SantaAuto.claim == 'claimed', 'wish terverifikasi terklaim setelah toggle')
check(wish2.Text:find('diklaim', 1, true) ~= nil, 'label wish menu baru: ' .. tostring(wish2.Text))

-- 2. ScreenGui di-disable (Enabled=false) -> tick berikutnya nyalain lagi tanpa rebuild
menu2.Enabled = false
local d2 = nextDelayed()
check(d2 ~= nil, 'tick watchdog berikutnya kejadwal')
if d2 then d2.fn() end
check(menu2.Enabled == true, 'ScreenGui Enabled=false -> dinyalain lagi sama watchdog')
check(MOCK.hui:FindFirstChild('SantaAutoMenu') == menu2, 'nggak rebuild kalau menu masih ada')

finish()
