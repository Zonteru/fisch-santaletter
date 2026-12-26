-- drive_menu.lua — assertions untuk skenario menu/toggle (jalan setelah santa_letter.lua)
local env = MOCK.env
local SIM = MOCK.sim
local state = env.SantaAuto
local E = EXPECT or {}

local fails = 0
local function check(cond, msg)
    if cond then
        print('  ok   ' .. msg)
    else
        fails = fails + 1
        print('  FAIL ' .. msg)
    end
end

local function has(text, sub)
    if type(text) ~= 'string' then return false end
    return text:lower():find(tostring(sub):lower(), 1, true) ~= nil
end

local function find(root, path)
    local x = root
    for name in string.gmatch(path, '[^/]+') do
        if not x then return nil end
        x = x:FindFirstChild(name)
    end
    return x
end

local function click(btn)
    firesignal(btn.MouseButton1Click)
end

local function finish()
    if fails > 0 then
        error(('%d check gagal'):format(fails), 0)
    end
    print('ALL OK')
end

print('=== drive menu ===')

local menu = MOCK.hui and MOCK.hui:FindFirstChild('SantaAutoMenu')
check(menu ~= nil, 'ScreenGui SantaAutoMenu ada di gethui')
if not menu then finish() return end

local btnToggle = find(menu, 'Panel/Body/Toggle')
local btnDry = find(menu, 'Panel/Body/DryRunBox')
local btnRefresh = find(menu, 'Panel/Body/Refresh')
local btnMin = find(menu, 'Panel/TitleBar/Min')
local wishLabel = find(menu, 'Panel/Body/WishLabel')
local statusLabel = find(menu, 'Panel/Body/StatusLabel')
local toggleState = find(menu, 'Panel/Body/ToggleState')
local body = find(menu, 'Panel/Body')

check(btnToggle ~= nil and btnDry ~= nil and btnRefresh ~= nil and btnMin ~= nil
    and wishLabel ~= nil and statusLabel ~= nil and toggleState ~= nil and body ~= nil,
    'widget menu lengkap (Toggle, DryRunBox, Refresh, Min, WishLabel, StatusLabel, ToggleState)')

check(state ~= nil, 'env.SantaAuto ada')
check(state.running == false, 'awal: tidak sedang jalan')
check(env.SantaAutoLastResult == nil, 'awal: belum ada hasil run')
check(has(wishLabel.Text, E.initialWish or 'tersedia'),
    'label wish awal: ' .. tostring(E.initialWish or 'tersedia') .. ' (got "' .. tostring(wishLabel.Text) .. '")')
check(toggleState.Text:sub(1, 3) == 'OFF', 'toggle awal OFF')

-- lipat / buka lagi menu
click(btnMin)
check(body.Visible == false, 'Min: body jadi tersembunyi')
click(btnMin)
check(body.Visible == true, 'Min: body kebuka lagi')

-- tombol cek ulang
click(btnRefresh)
check(has(wishLabel.Text, E.initialWish or 'tersedia'), 'Refresh: label wish tetap konsisten')

if E.dryThenReal then
    click(btnDry)
    check(btnDry.Text == '✓', 'checkbox Dry run ON')
    click(btnToggle)
    check(env.SantaAutoLastResult == 'dry-run', 'dry-run: result = dry-run (got ' .. tostring(env.SantaAutoLastResult) .. ')')
    check(SIM.usedWish == false, 'dry-run: wish tidak terpakai')
    check(SIM.signPresses == 0, 'dry-run: SIGN tidak ditekan')
    check(SIM.sendPresses == 0, 'dry-run: Send Letter tidak ditekan')
    check(SIM.enchantOpens == 2, 'dry-run: 2 enchant tetap dipilih (got ' .. SIM.enchantOpens .. ')')
    check(toggleState.Text:sub(1, 3) == 'OFF', 'dry-run: toggle balik OFF')
    check(has(wishLabel.Text, 'tersedia'), 'dry-run: wish masih tersedia')
    check(state.claim == nil, 'dry-run: belum ada klaim')

    click(btnDry)
    check(btnDry.Text == '', 'checkbox Dry run OFF')
    click(btnToggle)
    check(env.SantaAutoLastResult == 'done', 'real: result = done (got ' .. tostring(env.SantaAutoLastResult) .. ')')
    check(SIM.usedWish == true, 'real: wish terpakai')
    check(SIM.signPresses == 1, 'real: SIGN ditekan 1x')
    check(SIM.sendPresses == 1, 'real: Send Letter 1x')
    check(state.claim == 'claimed', 'real: claim = claimed (got ' .. tostring(state.claim) .. ')')
    check(state.evidence == 'wish_0', 'real: evidence = wish_0')
    check(has(wishLabel.Text, 'sudah diklaim'), 'real: label wish "sudah diklaim" (got "' .. tostring(wishLabel.Text) .. '")')
    check(toggleState.Text:sub(1, 3) == 'OFF', 'real: toggle balik OFF')

    click(btnToggle)
    check(env.SantaAutoLastResult == 'blocked', 'ke-2: result = blocked (got ' .. tostring(env.SantaAutoLastResult) .. ')')
    check(SIM.signPresses == 1, 'ke-2: SIGN tetap 1x')
    check(SIM.sendPresses == 1, 'ke-2: Send Letter tetap 1x')
    check(state.status == 'blocked', 'ke-2: state.status = blocked')
    check(SIM.usedWish == true, 'ke-2: wish tetap cuma 1')
    finish()
    return
end

-- toggle pertama
click(btnToggle)

check(env.SantaAutoLastResult == E.firstResult,
    'toggle #1: result = ' .. tostring(E.firstResult) .. ' (got ' .. tostring(env.SantaAutoLastResult) .. ')')
if E.firstClaim ~= nil then
    check((state.claim or false) == E.firstClaim,
        'toggle #1: claim = ' .. tostring(E.firstClaim) .. ' (got ' .. tostring(state.claim) .. ')')
end
if E.firstEvidence ~= nil then
    check((state.evidence or false) == E.firstEvidence,
        'toggle #1: evidence = ' .. tostring(E.firstEvidence) .. ' (got ' .. tostring(state.evidence) .. ')')
end
if E.usedWish ~= nil then
    check(SIM.usedWish == E.usedWish, 'toggle #1: usedWish = ' .. tostring(E.usedWish) .. ' (got ' .. tostring(SIM.usedWish) .. ')')
end
if E.enchantOpens ~= nil then
    check(SIM.enchantOpens == E.enchantOpens, 'toggle #1: enchantOpens = ' .. tostring(E.enchantOpens) .. ' (got ' .. SIM.enchantOpens .. ')')
end
if E.signPresses ~= nil then
    check(SIM.signPresses == E.signPresses, 'toggle #1: signPresses = ' .. tostring(E.signPresses) .. ' (got ' .. SIM.signPresses .. ')')
end
if E.sendPresses ~= nil then
    check(SIM.sendPresses == E.sendPresses, 'toggle #1: sendPresses = ' .. tostring(E.sendPresses) .. ' (got ' .. SIM.sendPresses .. ')')
end
if E.wishAfter ~= nil then
    check(has(wishLabel.Text, E.wishAfter), 'toggle #1: label wish "' .. E.wishAfter .. '" (got "' .. tostring(wishLabel.Text) .. '")')
end
if E.statusAfter ~= nil then
    check(has(statusLabel.Text, E.statusAfter), 'toggle #1: label status "' .. E.statusAfter .. '" (got "' .. tostring(statusLabel.Text) .. '")')
end
check(state.running == false, 'toggle #1: state.running balik false')
check(toggleState.Text:sub(1, 3) == 'OFF', 'toggle #1: tampilan toggle OFF')

if E.secondToggle then
    local sp = E.secondSignPresses or E.signPresses or SIM.signPresses
    local dp = E.secondSendPresses or E.sendPresses or SIM.sendPresses
    click(btnToggle)
    check(env.SantaAutoLastResult == (E.secondResult or 'blocked'),
        'toggle #2: result = ' .. tostring(E.secondResult or 'blocked') .. ' (got ' .. tostring(env.SantaAutoLastResult) .. ')')
    if E.secondStatus ~= nil then
        check(has(statusLabel.Text, E.secondStatus), 'toggle #2: label status "' .. E.secondStatus .. '" (got "' .. tostring(statusLabel.Text) .. '")')
    end
    check(SIM.signPresses == sp, 'toggle #2: SIGN tetap ' .. tostring(sp) .. 'x (got ' .. SIM.signPresses .. ')')
    check(SIM.sendPresses == dp, 'toggle #2: Send tetap ' .. tostring(dp) .. 'x (got ' .. SIM.sendPresses .. ')')
    check(toggleState.Text:sub(1, 3) == 'OFF', 'toggle #2: tampilan toggle OFF')
end

finish()
