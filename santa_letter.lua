--[[
  SantaLetterAuto v2 — isi Santa's Letter (Fisch) TANPA auto-clicker

  Bedanya dengan script lama:
    * TIDAK pakai VirtualInputManager / klik layar sama sekali.
      Tombol diklik lewat signal-nya sendiri:
        getconnections() -> cek signal mana yang punya handler
        -> firesignal() (atau panggil conn.Function kalau firesignal nggak ada)
      Urutan cek: MouseButton1Click, Activated, MouseButton1Up, MouseButton1Down.
      Setelah tiap signal, hasilnya diverifikasi; kalau belum berubah baru coba
      signal berikutnya. Jadi aman walau floating window Delta kebuka di atas game.
    * TextBox diisi langsung (CaptureFocus -> Text -> ReleaseFocus), bukan ketik layar.
    * Ada guard: teks konfirmasi harus menyebut rod yang benar sebelum "Send Letter"
      ditekan (cuma ada 1 wish, jangan sampai kepakai kalau rod salah).

  Cara pakai (Delta / executor Luau):
    paste seluruh file ini ke editor Delta -> EXECUTE.
    Atur dulu kalau perlu (sebelum paste):
      getgenv().SantaLetterConfig = { rod = "Halibut Harpoon", dryRun = false }
    dryRun = true  -> semua langkah jalan sampai sebelum SIGN (buat ngetes).

  Alur:
    1. buka Santa's Letter
    2. isi rod + ambil suggestion
    3. slot Main & Secondary -> SelectEnchant -> confirm (enchant default)
    4. SIGN -> "Wish Anyways" (kalau ada) -> "Send Letter"
]]

local env = (getgenv and getgenv()) or _G

local CONFIG = {
    rod = 'Halibut Harpoon',
    slots = { 'Main', 'Secondary' },
    dryRun = false,        -- true = berhenti SEBELUM tekan SIGN
    verbose = true,
    enchantTimeout = 6,    -- tunggu SelectEnchant kebuka
    confirmTimeout = 8,    -- tunggu PromptConfirmation muncul setelah SIGN
    wishTimeout = 12,      -- tunggu tombol "Send Letter"
    settleTime = 3.2,      -- jeda sebelum "Send Letter" ditekan (sama seperti script lama)
    wishDelay = 1.5,       -- jeda sebelum "Wish Anyways" ditekan
    signalWait = 0.85,     -- tunggu efek tiap signal sebelum coba signal lain
    pollStep = 0.05,
}

do
    local ov = env.SantaLetterConfig
    if type(ov) == 'table' then
        for k, v in pairs(ov) do CONFIG[k] = v end
    end
end

-- Token: instance lama (termasuk script lama yang pakai nama env sama) otomatis berhenti.
env.SantaAutoToken = (env.SantaAutoToken or 0) + 1
local token = env.SantaAutoToken

local function active()
    assert(env.SantaAutoToken == token, 'Dihentikan oleh script baru')
end

local function log(x)
    if CONFIG.verbose then
        warn('[SantaAuto] ' .. tostring(x))
    end
end

local Players = game:GetService('Players')
local lp = Players.LocalPlayer
assert(lp, '[SantaAuto] LocalPlayer belum ada — masuk game dulu')

local pg = lp:WaitForChild('PlayerGui', 10)
assert(pg, '[SantaAuto] PlayerGui tidak ketemu')

-- bersihin sisa GUI script lama (kalau ada)
for _, n in ipairs({ 'SantaAutoStatus', 'SantaLogRingkas', 'SantaRecorder', 'SantaLog4' }) do
    local x = pg:FindFirstChild(n)
    if x then pcall(function() x:Destroy() end) end
end

-- ---------------------------------------------------------------- helpers

local function get(path)
    local x = pg
    for name in string.gmatch(path, '[^/]+') do
        if not x then return nil end
        x = x:FindFirstChild(name)
    end
    return x
end

local function isA(x, cls)
    local ok, res = pcall(function() return x:IsA(cls) end)
    return ok and res == true
end

local function shown(x)
    if not x or not isA(x, 'GuiObject') then return false end
    if not x.Visible then return false end
    local p = x.Parent
    while p and p ~= pg do
        if isA(p, 'GuiObject') and not p.Visible then return false end
        if isA(p, 'ScreenGui') and not p.Enabled then return false end
        p = p.Parent
    end
    return true
end

local function txt(x)
    if not x then return '' end
    if not (isA(x, 'TextLabel') or isA(x, 'TextButton') or isA(x, 'TextBox')) then
        return ''
    end
    local t = x.Text
    if type(t) ~= 'string' then return '' end
    t = t:gsub('<.->', '')
    t = t:gsub('%s+', ' ')
    t = t:gsub('^%[', '')
    t = t:gsub('%]$', '')
    t = t:gsub('^%s+', '')
    t = t:gsub('%s+$', '')
    return t
end

local function key(x)
    return (tostring(x):lower():gsub('[^%w]', ''))
end

local function waitUntil(fn, timeout)
    local deadline = os.clock() + (timeout or 3)
    while true do
        active()
        local ok, res = pcall(fn)
        if ok and res then return res end
        if os.clock() >= deadline then return nil end
        task.wait(CONFIG.pollStep)
    end
end

local function check(fn)
    if type(fn) ~= 'function' then return false end
    local ok, res = pcall(fn)
    return ok and res and true or false
end

-- ---------------------------------------------------------------- signal clicking

local CLICK_SIGNALS = { 'MouseButton1Click', 'Activated', 'MouseButton1Up', 'MouseButton1Down' }

local function connList(inst, sigName)
    if type(getconnections) ~= 'function' then return nil end
    local ok, list = pcall(function()
        return getconnections(inst[sigName])
    end)
    if ok and type(list) == 'table' then return list end
    return nil
end

local function hasHandlers(inst, sigName)
    local list = connList(inst, sigName)
    if list == nil then
        -- getconnections nggak ada -> nggak tahu; biar dicoba saja
        return true
    end
    return #list > 0
end

local function fire(inst, sigName)
    local okSig, sig = pcall(function() return inst[sigName] end)
    if not okSig or sig == nil then return false end

    if type(firesignal) == 'function' then
        local ok = pcall(firesignal, sig)
        if ok then return true end
    end

    -- fallback: panggil connection-nya langsung
    local list = connList(inst, sigName)
    if list then
        local fired = false
        for _, c in ipairs(list) do
            local ok = pcall(function()
                if type(c.Fire) == 'function' then
                    c:Fire()
                    fired = true
                elseif type(c.Function) == 'function' then
                    c.Function()
                    fired = true
                end
            end)
            if ok and fired then
                -- continue: bisa saja >1 connection, semua dipanggil seperti klik asli
            end
        end
        return fired
    end
    return false
end

local function asButton(o)
    local b = o
    local depth = 0
    while b and depth < 8 do
        if isA(b, 'GuiButton') then return b end
        b = b.Parent
        depth = depth + 1
    end
    return nil
end

--- Klik tombol lewat signal-nya, lalu tunggu `done()` jadi true.
-- Kalau satu signal nggak ngefek, coba signal berikutnya (tanpa klik layar).
local function press(btn, done, label, opts)
    active()
    assert(btn ~= nil, '[SantaAuto] Tombol tidak ditemukan: ' .. tostring(label))
    opts = opts or {}

    local button = asButton(btn)
    assert(button, '[SantaAuto] Bukan GuiButton: ' .. tostring(label))

    if done and check(done) then return 'already' end

    local per = opts.signalWait or CONFIG.signalWait
    local tried = {}

    for _, sigName in ipairs(CLICK_SIGNALS) do
        active()
        if hasHandlers(button, sigName) then
            if fire(button, sigName) then
                tried[#tried + 1] = sigName
                if not done then
                    task.wait(per)
                    return sigName
                end
                if waitUntil(done, per) then
                    return sigName
                end
            end
        end
    end

    if done and waitUntil(done, 1.5) then return 'late' end

    error('[SantaAuto] Klik gagal: ' .. tostring(label) .. ' (dicoba: ' ..
        (#tried > 0 and table.concat(tried, ', ') or 'tidak ada signal dengan handler') .. ')')
end

-- ---------------------------------------------------------------- Santa Letter UI

local function selectEnchantConfirm()
    return get('hud/safezone/SelectEnchant/Inner/confirm')
end

local function promptFrame()
    return get('PromptConfirmation/Frame')
end

local function promptShown()
    return shown(promptFrame())
end

local function option(label)
    local root = get('PromptConfirmation/Frame/Options')
    if not root then return nil end
    local want = key(label)
    for _, o in ipairs(root:GetDescendants()) do
        if shown(o) and key(txt(o)):find(want, 1, true) then
            local button = asButton(o)
            if button then return button end
        end
    end
    return nil
end

local function checkRod()
    local frame = assert(promptFrame(), '[SantaAuto] PromptConfirmation hilang')
    local body = ''
    for _, o in ipairs(frame:GetDescendants()) do
        if shown(o) then
            body = body .. ' ' .. txt(o)
        end
    end
    assert(key(body):find(key(CONFIG.rod), 1, true),
        '[SantaAuto] Konfirmasi tidak menyebut ' .. CONFIG.rod .. ' — batal')
    return body
end

local function chooseDefault(slot)
    local letter = assert(get('SantaLetter/Letter'), '[SantaAuto] Letter hilang')
    local button = assert(letter:FindFirstChild(slot), '[SantaAuto] ' .. slot .. ' hilang')

    local current = key(txt(button))
    if current ~= '' and current ~= key(slot) then
        log(slot .. ' sudah terisi: ' .. txt(button))
        return
    end

    log('Buka pilihan enchant ' .. slot)

    if not shown(selectEnchantConfirm()) then
        press(button, function() return shown(selectEnchantConfirm()) end, 'slot ' .. slot)
    end

    local confirm = waitUntil(function()
        local c = selectEnchantConfirm()
        if shown(c) then return c end
    end, CONFIG.enchantTimeout)
    assert(confirm, '[SantaAuto] Menu ' .. slot .. ' gagal terbuka')

    task.wait(0.25)
    active()

    -- langsung confirm: ambil enchant default (tanpa scroll / cari)
    press(confirm, function() return not shown(selectEnchantConfirm()) end, 'confirm ' .. slot)

    local saved = waitUntil(function()
        local v = key(txt(button))
        if v ~= '' and v ~= key(slot) then return txt(button) end
    end, 3)
    assert(saved, '[SantaAuto] ' .. slot .. ' belum tersimpan')

    log(slot .. ' terpilih: ' .. tostring(saved))
end

local function openLetter()
    local letterGui = assert(get('SantaLetter'), '[SantaAuto] SantaLetter tidak ada — event Santa jalan? (masuk game dulu)')
    local letter = assert(letterGui:FindFirstChild('Letter'), '[SantaAuto] SantaLetter/Letter tidak ada')

    if not shown(letter:FindFirstChild('Main')) then
        local sideBtn = assert(get('SantaLetter/Side/SantasLetter'), '[SantaAuto] Tombol Santa Letter tidak ada')
        press(sideBtn, function() return shown(letter:FindFirstChild('Main')) end, 'buka Santa Letter')
    end
    log('Santa Letter terbuka')
    return letter
end

local function fillRod(letter)
    local rod = assert(get('SantaLetter/Letter/Rod/Input'), '[SantaAuto] Kolom rod hilang')

    pcall(function() rod:CaptureFocus() end)
    rod.Text = CONFIG.rod
    task.wait(0.35)
    active()
    pcall(function() rod:ReleaseFocus(true) end)

    local suggestion = letter:FindFirstChild('Suggestion')
    if not (shown(suggestion) and key(txt(suggestion)):find(key(CONFIG.rod), 1, true)) then
        suggestion = waitUntil(function()
            local s = letter:FindFirstChild('Suggestion')
            if shown(s) and key(txt(s)):find(key(CONFIG.rod), 1, true) then return s end
        end, 1.2)
    end

    if suggestion then
        press(suggestion, function() return not shown(suggestion) end, 'suggestion', { signalWait = 0.5 })
    else
        log('Suggestion tidak muncul — pakai isi TextBox apa adanya')
    end

    assert(key(rod.Text) == key(CONFIG.rod), '[SantaAuto] Rod belum benar: ' .. tostring(rod.Text))
    log('Rod terisi: ' .. CONFIG.rod)
end

local function main()
    local letter = openLetter()
    fillRod(letter)
    for _, slot in ipairs(CONFIG.slots) do
        chooseDefault(slot)
    end

    if CONFIG.dryRun then
        log('DRY RUN: semua siap, SIGN tidak ditekan')
        return 'dry-run'
    end

    local sign = assert(get('SantaLetter/Letter/Sign'), '[SantaAuto] Tombol SIGN hilang')
    log('Tekan SIGN')
    press(sign, function() return promptShown() end, 'SIGN')

    local first = waitUntil(function()
        return option('Wish Anyways') or option('Send Letter')
    end, CONFIG.confirmTimeout)
    assert(first, '[SantaAuto] Konfirmasi tidak muncul setelah SIGN')

    checkRod()

    local wish = option('Wish Anyways')
    if wish then
        log('Menunggu Wish Anyways...')
        task.wait(CONFIG.wishDelay)
        active()
        press(wish, function() return option('Send Letter') ~= nil end, 'Wish Anyways')
    end

    log('Menunggu Send Letter...')
    local send = waitUntil(function() return option('Send Letter') end, CONFIG.wishTimeout)
    assert(send, '[SantaAuto] Send Letter tidak ditemukan')

    task.wait(CONFIG.settleTime)
    active()
    checkRod()

    send = assert(option('Send Letter'), '[SantaAuto] Send Letter sudah hilang sebelum ditekan')
    press(send, function() return not promptShown() end, 'Send Letter')

    log('SELESAI — Send Letter sudah ditekan. Cek Equipment Bag.')
    return 'done'
end

local ok, result = pcall(main)
if ok then
    env.SantaAutoLastResult = result
    log('OK (' .. tostring(result) .. ')')
else
    env.SantaAutoLastResult = 'error'
    log('BERHENTI: ' .. tostring(result))
end
