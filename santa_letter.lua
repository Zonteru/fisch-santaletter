--[[
  SantaLetterAuto v3 — menu + toggle + deteksi wish (Fisch — Santa's Letter)

  Fitur:
    * Menu GUI di dalam game (ScreenGui "SantaAutoMenu"):
        - "Wish: ..."   status wish saat ini (tersedia / sudah diklaim / tidak kebaca)
        - "Status: ..." langkah yang sedang jalan
        - Toggle ON/OFF — ON = jalankan alur Santa's Letter, selesai -> balik OFF.
          Bisa di-toggle lagi kapan aja tanpa loadstring ulang.
        - checkbox "Dry run" — berhenti sebelum SIGN (buat ngetes)
        - tombol "Cek ulang wish" — baca ulang status wish dari GUI
        - tombol "–" di title bar buat lipat menu
        - title bar bisa digeser (drag mouse/touch) buat pindahin menu; posisi diingat di
          getgenv().SantaAutoMenuPos, jadi nggak balik ke pojok tiap loadstring ulang
    * Bootstrap tahan banting (biar menu nggak gagal kebuka):
        - kalau di-load sebelum game siap (loading / teleport / baru join), tunggu LocalPlayer
          & PlayerGui dulu (maks CONFIG.playerWait, default 45 dtk) — nggak langsung assert mati
        - menu dicoba di gethui() -> CoreGui -> PlayerGui (root pertama yang berhasil)
        - kalau menu dihapus/dicabut dari layar sama game (respawn/teleport/cleanup), watchdog
          bikin ulang menu + sambungin lagi handler-nya (cek 2 dtk sekali, lewat task.delay)
    * Deteksi SEBELUM jalan (pas toggle ditekan):
        baca teks wish di GUI SantaLetter (contoh: "You have 1 wish!")
          - ada wish (>=1)      -> jalan
          - 0 / sudah diklaim   -> ditolak, nggak ada tombol game yang ditekan
          - nggak kebaca        -> tetap jalan (di-log hati-hati)
          - SantaLetter nggak ada -> ditolak
    * Deteksi SESUDAH jalan (setelah Send Letter ditekan, poll sampai claimTimeout):
        - jumlah wish turun jadi 0        -> "sudah diklaim"
        - jumlah wish turun (2 -> 1)      -> "sudah diklaim"
        - GUI SantaLetter ilang           -> "sudah diklaim" (GUI hilang)
        - muncul teks "wish ... sent"     -> "sudah diklaim"
        - nggak ada perubahan             -> "belum terverifikasi — cek manual"
      Kalau belum terverifikasi, toggle berikutnya ditahan biar nggak dobel pakai wish
      (sampai cek manual / reload script).

  Tombol game tetap diklik lewat handler signal GUI-nya sendiri (getconnections ->
  conn.Function / conn.Fire / firesignal, di task.spawn, dicek efeknya), TANPA
  VirtualInputManager / klik layar.

  Teks wish live (SantaLetter/Letter/Status, rich text, cuma keisi pas letter kebuka):
    ada wish : "You have <b>1</b> wish! Finish Santa's questline to earn another"
    habis    : "Finish Santa's questline in the Winter Village to get a Wish Ticket and wish again"
  Kalau letter ketutup, script buka dulu sebentar buat baca Status-nya.

  Cara pakai (Delta / executor Luau):
    loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/santa_letter.lua"))()
    lalu klik toggle di menu.
    Opsi: getgenv().SantaLetterConfig = { dryRun = true, autoRun = true, ... }
      autoRun = true  -> langsung jalan sekali saat script di-load (perilaku v2)
      autoRun = false -> default: tunggu toggle di menu
]]

local env = (getgenv and getgenv()) or _G

local CONFIG = {
    rod = 'Halibut Harpoon',
    slots = { 'Main', 'Secondary' },
    dryRun = false,        -- default checkbox "Dry run"
    autoRun = false,       -- true = langsung jalan sekali saat load
    verbose = true,
    enchantTimeout = 6,    -- tunggu SelectEnchant kebuka
    confirmTimeout = 8,    -- tunggu PromptConfirmation muncul setelah SIGN
    wishTimeout = 12,      -- tunggu tombol "Send Letter"
    settleTime = 3.2,      -- jeda sebelum "Send Letter" ditekan (sama seperti script lama)
    wishDelay = 1.5,       -- jeda sebelum "Wish Anyways" ditekan
    signalWait = 0.85,     -- tunggu efek tiap signal sebelum coba signal lain
    pollStep = 0.05,
    probeWait = 2.0,       -- nunggu SantaLetter muncul sebelum baca wish
    claimTimeout = 12,     -- batas nunggu bukti wish terklaim setelah Send Letter
    claimPoll = 0.25,
    playerWait = 45,       -- batas nunggu LocalPlayer/PlayerGui kalau di-load sebelum game siap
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

-- Bootstrap: kalau script di-load pas game belum siap (loading / teleport / baru join),
-- tunggu LocalPlayer & PlayerGui dulu — jangan langsung assert mati (menu nggak kebuka).
local Players = game:GetService('Players')
local lp = Players.LocalPlayer
local pg = nil

do
    local waitSec = tonumber(CONFIG.playerWait) or 45
    if not lp then
        log('LocalPlayer belum ada — nunggu masuk game dulu (maks ' .. tostring(waitSec) .. ' dtk)...')
        local deadline = os.clock() + waitSec
        while not lp and os.clock() < deadline do
            task.wait(0.25)
            lp = Players.LocalPlayer
        end
    end
    assert(lp, '[SantaAuto] LocalPlayer belum ada — masuk game dulu, baru loadscript')

    local deadline = os.clock() + math.max(10, waitSec)
    while not pg and os.clock() < deadline do
        local ok1, res1 = pcall(function() return lp:FindFirstChild('PlayerGui') end)
        if ok1 and res1 then pg = res1 end
        if not pg then
            local ok2, res2 = pcall(function() return lp:WaitForChild('PlayerGui', 0.5) end)
            if ok2 and res2 then pg = res2 end
        end
        if not pg then task.wait(0.25) end
    end
    assert(pg, '[SantaAuto] PlayerGui tidak ketemu — tunggu game selesai loading, lalu loadscript lagi')
end

local STATE = {
    status = 'idle',       -- idle | running | done | dry-run | blocked | error
    message = 'idle',
    wish = nil,            -- hasil baca wish terakhir
    before = nil,          -- hasil baca wish sebelum run
    claim = nil,           -- 'claimed' | 'unconfirmed' | nil
    evidence = nil,        -- 'wish_0' | 'wish_turun' | 'gui_hilang' | 'teks_terkirim' | nil
    used = false,          -- run ini udah pernah menekan Send Letter
    running = false,
    result = nil,          -- hasil run terakhir
}
env.SantaAuto = STATE
env.SantaAutoLastResult = nil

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

local function rawText(x)
    if not x then return '' end
    local ok, t = pcall(function() return x.Text end)
    if ok and type(t) == 'string' then return t end
    return ''
end

local function txt(x)
    local t = rawText(x)
    if t == '' then return '' end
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

--- Daftar cara manggil handler sebuah signal, urut: conn.Function -> conn:Fire -> firesignal.
--  Catatan live (Delta, tombol opsi PromptConfirmation): firesignal(Activated) "sukses" tapi
--  handler-nya nggak jalan; panggil conn.Function() langsung yang ngefek. Jadi tiap cara dicoba
--  bergiliran dan efeknya dicek lewat done() di press().
local function fireMethods(inst, sigName)
    local out = {}
    local list = connList(inst, sigName)
    if list then
        for _, c in ipairs(list) do
            local fn
            if pcall(function() fn = c.Function end) and type(fn) == 'function' then
                out[#out + 1] = {
                    name = 'Function',
                    run = function() fn() end,
                }
            end
        end
        for _, c in ipairs(list) do
            local fireFn
            if pcall(function() fireFn = c.Fire end) and type(fireFn) == 'function' then
                out[#out + 1] = {
                    name = 'Fire',
                    run = function() c:Fire() end,
                }
            end
        end
    end
    if type(firesignal) == 'function' then
        local okSig, sig = pcall(function() return inst[sigName] end)
        if okSig and sig ~= nil then
            out[#out + 1] = {
                name = 'firesignal',
                run = function() firesignal(sig) end,
            }
        end
    end
    return out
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

--- Klik tombol lewat handler signal-nya, lalu tunggu `done()` jadi true.
-- Tiap signal yang punya handler dicoba satu-satu (Function -> Fire -> firesignal),
-- dan tiap cara dicek efeknya. Tanpa klik layar.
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
            for _, m in ipairs(fireMethods(button, sigName)) do
                active()
                -- handler dijalankan di thread sendiri: beberapa handler game yield (mis. SIGN
                -- nunggu pilihan prompt), kalau dipanggil langsung thread kita ikut ketahan.
                local ok = pcall(function() task.spawn(m.run) end)
                tried[#tried + 1] = sigName .. ':' .. m.name .. (ok and '' or '!')
                if ok then
                    if not done then
                        task.wait(per)
                        return sigName .. ':' .. m.name
                    end
                    if waitUntil(done, per) then
                        return sigName .. ':' .. m.name
                    end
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

-- ---------------------------------------------------------------- wish detection

--- Baca jumlah wish dari sebuah teks. Return number atau nil kalau nggak ngerti.
--  "You have 1 wish!" -> 1 ; "You have 0 wishes!" -> 0 ; "No wishes left" -> 0
local function parseWishCount(s)
    if type(s) ~= 'string' or s == '' then return nil end
    local low = s:lower()
    local n = low:match('have%s+(%d+)%s+wish')
    if not n then n = low:match('(%d+)%s+wishes?%s+left') end
    if not n then n = low:match('(%d+)%s+wishes?%s+remaining') end
    if not n then n = low:match('(%d+)%s+wishes?') end
    if not n then n = low:match('wishes?%s*[:=]%s*(%d+)') end
    if n then return tonumber(n) end
    -- Teks asli setelah wish dipakai (live, SantaLetter/Letter/Status):
    --   "Finish Santa's questline in the Winter Village to get a Wish Ticket and wish again"
    if low:find('no wishes', 1, true) or low:find('no wish left', 1, true)
        or low:find('out of wishes', 1, true) or low:find('wish used', 1, true)
        or low:find('wish already', 1, true) or low:find('already sent', 1, true)
        or low:find('wish ticket', 1, true) or low:find('wish again', 1, true) then
        return 0
    end
    return nil
end

--- Scan teks wish di dalam GUI SantaLetter (tanpa aksi).
--  Return foundTable | nil, bestText
local function scanWish(gui)
    local best = nil
    for _, o in ipairs(gui:GetDescendants()) do
        if isA(o, 'TextLabel') or isA(o, 'TextButton') or isA(o, 'TextBox') then
            -- txt() buang tag rich text: "You have <b>1</b> wish! ..." -> "You have 1 wish! ..."
            local t = txt(o)
            if t ~= '' and t:lower():find('wish', 1, true) then
                local n = parseWishCount(t)
                if n ~= nil then
                    return {
                        state = (n > 0) and 'available' or 'claimed',
                        count = n,
                        text = t,
                        gui = gui,
                        node = o,
                    }
                end
                if not best then best = t end
            end
        end
    end
    return nil, best
end

--- Teks status wish ("You have 1 wish! ...") cuma terisi di Letter/Status pas letter kebuka.
--  Kalau letter ketutup, buka dulu lewat Side/SantasLetter (cuma buka UI; nggak nge-klik SIGN/kirim).
--  Return true kalau barusan membuka letter.
local lastOpenTry = -100
local function openForWish()
    local gui = get('SantaLetter')
    if not gui then return false end
    local letter = gui:FindFirstChild('Letter')
    local main = letter and letter:FindFirstChild('Main')
    if shown(main) then return false end
    local sideBtn = get('SantaLetter/Side/SantasLetter')
    if not sideBtn then return false end
    if (os.clock() - lastOpenTry) < 1.5 then return false end
    lastOpenTry = os.clock()
    local ok = pcall(press, sideBtn, function()
        local l = get('SantaLetter/Letter')
        local m = l and l:FindFirstChild('Main')
        return shown(m)
    end, 'baca wish (buka Santa Letter)', { signalWait = 0.5 })
    return ok == true
end

--- Baca status wish dari GUI SantaLetter. Hasil: { state, count, text, gui, node }
--  state: 'available' | 'claimed' | 'unknown' | 'unavailable'
local function readWish()
    local gui = get('SantaLetter')
    if not gui then
        return { state = 'unavailable', count = nil, text = '', gui = nil }
    end
    local found, best = scanWish(gui)
    if found then return found end

    if openForWish() then
        -- baru dibuka: tunggu bentar sampai teks Status-nya keisi
        local deadline = os.clock() + 1.2
        while os.clock() < deadline do
            task.wait(CONFIG.pollStep)
            gui = get('SantaLetter')
            if not gui then
                return { state = 'unavailable', count = nil, text = '', gui = nil }
            end
            found, best = scanWish(gui)
            if found then return found end
        end
    end

    return { state = 'unknown', count = nil, text = best or '', gui = gui }
end

--- Baca wish; kalau GUI SantaLetter / teksnya belum muncul, tunggu sampai waitFor detik.
local function probeWish(waitFor)
    local deadline = os.clock() + (waitFor or 0)
    local w = readWish()
    while (w.state == 'unavailable' or (w.state == 'unknown' and w.text == '')) and os.clock() < deadline do
        active()
        task.wait(CONFIG.pollStep)
        w = readWish()
    end
    return w
end

local function describeWish(w)
    if not w then return '?' end
    if w.state == 'available' then return 'tersedia (' .. tostring(w.count) .. ')' end
    if w.state == 'claimed' then return 'sudah diklaim (0)' end
    if w.state == 'unavailable' then return 'SantaLetter tidak ada' end
    local extra = (w.text ~= '') and (' — "' .. tostring(w.text):sub(1, 60) .. '"') or ''
    return 'tidak kebaca' .. extra
end

--- Tunggu sampai ada bukti wish beneran terklaim setelah Send Letter.
--  Return: claim ('claimed' | 'unconfirmed'), afterWish, evidence
local function verifyClaim(before)
    local deadline = os.clock() + CONFIG.claimTimeout
    local beforeCount = before and before.count
    local last = readWish()

    while true do
        active()
        local w = readWish()
        last = w

        if w.state == 'claimed' then
            return 'claimed', w, 'wish_0'
        end
        if beforeCount and w.state == 'available' and w.count and w.count < beforeCount then
            return 'claimed', w, 'wish_turun'
        end
        if before and before.guiExisted and not w.gui then
            return 'claimed', w, 'gui_hilang'
        end
        if w.state == 'unknown' and type(w.text) == 'string' then
            local low = w.text:lower()
            if low:find('sent', 1, true) and low:find('wish', 1, true) then
                return 'claimed', w, 'teks_terkirim'
            end
        end

        if os.clock() >= deadline then
            return 'unconfirmed', last, nil
        end
        task.wait(CONFIG.claimPoll)
    end
end

-- ---------------------------------------------------------------- menu GUI

local COLORS = {
    bg = Color3.fromRGB(20, 24, 32),
    bg2 = Color3.fromRGB(38, 45, 58),
    text = Color3.fromRGB(235, 240, 248),
    dim = Color3.fromRGB(150, 160, 175),
    green = Color3.fromRGB(61, 220, 132),
    gray = Color3.fromRGB(70, 78, 92),
    red = Color3.fromRGB(255, 105, 105),
    amber = Color3.fromRGB(255, 190, 80),
}

local PANEL_W, PANEL_H, TITLE_H = 276, 184, 30

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    if props then
        for k, v in pairs(props) do
            o[k] = v
        end
    end
    if parent ~= nil then o.Parent = parent end
    return o
end

local function tryMk(cls, props, parent)
    local ok, o = pcall(mk, cls, props, parent)
    if ok then return o end
    return nil
end

-- Daftar root GUI yang bisa dipakai (urutan prioritas): gethui() -> CoreGui -> PlayerGui.
local function candidateRoots()
    local roots, seen = {}, {}
    local function add(r)
        if r and not seen[r] then
            seen[r] = true
            roots[#roots + 1] = r
        end
    end
    local ok, hui = pcall(function()
        if type(gethui) == 'function' then return gethui() end
        return nil
    end)
    if ok then add(hui) end
    local ok2, cg = pcall(function() return game:GetService('CoreGui') end)
    if ok2 then add(cg) end
    add(pg)
    return roots
end

local function disconnectInputConns()
    if type(env.SantaAutoMenuConns) == 'table' then
        for _, c in ipairs(env.SantaAutoMenuConns) do
            pcall(function() c:Disconnect() end)
        end
    end
    env.SantaAutoMenuConns = {}
end

local function destroyOldGui()
    -- lepas listener input (UserInputService) dari instance lama
    disconnectInputConns()

    for _, root in ipairs(candidateRoots()) do
        local ok3, old = pcall(function() return root:FindFirstChild('SantaAutoMenu') end)
        if ok3 and old then pcall(function() old:Destroy() end) end
    end
    for _, n in ipairs({ 'SantaAutoStatus', 'SantaLogRingkas', 'SantaRecorder', 'SantaLog4' }) do
        local x = pg:FindFirstChild(n)
        if x then pcall(function() x:Destroy() end) end
    end
end

-- Bangun menu di dalam ScreenGui yang belum di-parent; Parent di-set di akhir biar kalau gagal
-- di tengah nggak ninggalin GUI setengah jadi dan bisa fallback ke root lain.
local function buildMenu(root)
    local sg = mk('ScreenGui', {
        Name = 'SantaAutoMenu',
        ResetOnSpawn = false,
        DisplayOrder = 99999,
        IgnoreGuiInset = true,
        Enabled = true,
    })

    local posX, posY = 14, 90
    do
        local saved = env.SantaAutoMenuPos
        if type(saved) == 'table' and type(saved.x) == 'number' and type(saved.y) == 'number' then
            posX, posY = saved.x, saved.y
        end
    end

    local panel = mk('Frame', {
        Name = 'Panel',
        Position = UDim2.fromOffset(posX, posY),
        Size = UDim2.fromOffset(PANEL_W, PANEL_H),
        BackgroundColor3 = COLORS.bg,
        BackgroundTransparency = 0.06,
        BorderSizePixel = 0,
    }, sg)
    tryMk('UICorner', { CornerRadius = UDim.new(0, 10) }, panel)
    tryMk('UIStroke', { Color = COLORS.gray, Transparency = 0.55, Thickness = 1 }, panel)

    local titleBar = mk('Frame', {
        Name = 'TitleBar',
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, TITLE_H),
        BackgroundTransparency = 1,
    }, panel)

    local titleLabel = mk('TextLabel', {
        Name = 'Title',
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -52, 1, 0),
        BackgroundTransparency = 1,
        Active = true,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = COLORS.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = 'SantaLetterAuto · geser',
    }, titleBar)

    local min = mk('TextButton', {
        Name = 'Min',
        Position = UDim2.new(1, -32, 0, 3),
        Size = UDim2.fromOffset(26, 24),
        BackgroundColor3 = COLORS.bg2,
        BorderSizePixel = 0,
        AutoButtonColor = true,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextColor3 = COLORS.text,
        Text = '–',
    }, titleBar)
    tryMk('UICorner', { CornerRadius = UDim.new(0, 6) }, min)

    local body = mk('Frame', {
        Name = 'Body',
        Position = UDim2.fromOffset(0, TITLE_H),
        Size = UDim2.new(1, 0, 1, -TITLE_H),
        BackgroundTransparency = 1,
    }, panel)

    local wishLabel = mk('TextLabel', {
        Name = 'WishLabel',
        Position = UDim2.fromOffset(12, 2),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = COLORS.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = 'Wish: ...',
    }, body)

    local statusLabel = mk('TextLabel', {
        Name = 'StatusLabel',
        Position = UDim2.fromOffset(12, 24),
        Size = UDim2.new(1, -24, 0, 18),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = COLORS.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = 'Status: idle',
    }, body)

    local toggle = mk('TextButton', {
        Name = 'Toggle',
        Position = UDim2.fromOffset(12, 50),
        Size = UDim2.fromOffset(48, 24),
        BackgroundColor3 = COLORS.gray,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = '',
    }, body)
    tryMk('UICorner', { CornerRadius = UDim.new(0, 12) }, toggle)

    local knob = mk('Frame', {
        Name = 'Knob',
        Position = UDim2.fromOffset(3, 3),
        Size = UDim2.fromOffset(18, 18),
        BackgroundColor3 = COLORS.text,
        BorderSizePixel = 0,
    }, toggle)
    tryMk('UICorner', { CornerRadius = UDim.new(0, 9) }, knob)

    local toggleState = mk('TextLabel', {
        Name = 'ToggleState',
        Position = UDim2.fromOffset(70, 50),
        Size = UDim2.new(1, -82, 0, 24),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = COLORS.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = 'OFF — klik buat jalan',
    }, body)

    local dryBox = mk('TextButton', {
        Name = 'DryRunBox',
        Position = UDim2.fromOffset(12, 84),
        Size = UDim2.fromOffset(18, 18),
        BackgroundColor3 = COLORS.bg2,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = COLORS.bg,
        Text = '',
    }, body)
    tryMk('UICorner', { CornerRadius = UDim.new(0, 4) }, dryBox)
    tryMk('UIStroke', { Color = COLORS.gray, Transparency = 0.3, Thickness = 1 }, dryBox)

    mk('TextLabel', {
        Name = 'DryRunLabel',
        Position = UDim2.fromOffset(36, 84),
        Size = UDim2.new(1, -48, 0, 18),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = COLORS.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = 'Dry run (berhenti sebelum SIGN)',
    }, body)

    local refresh = mk('TextButton', {
        Name = 'Refresh',
        Position = UDim2.fromOffset(12, 112),
        Size = UDim2.fromOffset(130, 24),
        BackgroundColor3 = COLORS.bg2,
        BorderSizePixel = 0,
        AutoButtonColor = true,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = COLORS.text,
        Text = 'Cek ulang wish',
    }, body)
    tryMk('UICorner', { CornerRadius = UDim.new(0, 6) }, refresh)

    local uiTable = {
        sg = sg, panel = panel, body = body, min = min, title = titleLabel,
        wishLabel = wishLabel, statusLabel = statusLabel,
        toggle = toggle, knob = knob, toggleState = toggleState,
        dryBox = dryBox, refresh = refresh,
    }
    sg.Parent = root
    return uiTable
end

-- Coba semua root (gethui -> CoreGui -> PlayerGui); pakai root pertama yang berhasil.
local function installMenu()
    local errs = {}
    for _, root in ipairs(candidateRoots()) do
        local ok, res = pcall(buildMenu, root)
        if ok and res then return res end
        errs[#errs + 1] = tostring(res)
    end
    return nil, table.concat(errs, ' | ')
end

destroyOldGui()

local ui, uiErr
for attempt = 1, 3 do
    ui, uiErr = installMenu()
    if ui then break end
    log('Gagal bikin menu (percobaan ' .. attempt .. '): ' .. tostring(uiErr))
    task.wait(0.4)
end
assert(ui, '[SantaAuto] Gagal bikin menu: ' .. tostring(uiErr))

-- Pindahin menu: tekan & geser TitleBar (label Title) pakai mouse / touch.
local function viewportSize(u)
    u = u or ui
    local ok, cam = pcall(function() return workspace.CurrentCamera end)
    if ok and cam then
        local ok2, vs = pcall(function() return cam.ViewportSize end)
        if ok2 and vs and vs.X and vs.Y then return vs.X, vs.Y end
    end
    local ok3, sz = pcall(function() return u.sg.AbsoluteSize end)
    if ok3 and sz and sz.X and sz.Y then return sz.X, sz.Y end
    return nil, nil
end

local function installDrag(u)
    u = u or ui
    if not (u.title and u.title.InputBegan) then return end
    local uis = game:GetService('UserInputService')
    if not (uis and uis.InputChanged and uis.InputEnded) then return end

    local conns = env.SantaAutoMenuConns
    if type(conns) ~= 'table' then conns = {}; env.SantaAutoMenuConns = conns end

    local function track(sig, fn)
        local c = sig:Connect(fn)
        conns[#conns + 1] = c
        return c
    end

    local drag = nil -- { input = InputObject, sx, sy = posisi awal, bx, by = posisi panel }

    track(u.title.InputBegan, function(input)
        local t = input and input.UserInputType
        if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
        if not input.Position then return end
        drag = {
            input = input,
            sx = input.Position.X,
            sy = input.Position.Y,
            bx = u.panel.Position.X.Offset,
            by = u.panel.Position.Y.Offset,
        }
    end)

    track(uis.InputChanged, function(input)
        if not drag or input ~= drag.input then return end
        local p = input.Position
        if not p then return end
        local px = drag.bx + (p.X - drag.sx)
        local py = drag.by + (p.Y - drag.sy)
        local h = u.body.Visible and PANEL_H or TITLE_H
        local vw, vh = viewportSize(u)
        if vw and vh then
            px = math.clamp(px, 0, math.max(0, vw - PANEL_W))
            py = math.clamp(py, 0, math.max(0, vh - h))
        end
        u.panel.Position = UDim2.fromOffset(px, py)
        env.SantaAutoMenuPos = { x = px, y = py }
    end)

    track(uis.InputEnded, function(input)
        if drag and input == drag.input then drag = nil end
    end)
end

local dryRunState = CONFIG.dryRun and true or false

local function paintRunning(on)
    if on then
        ui.toggle.BackgroundColor3 = COLORS.green
        ui.knob.Position = UDim2.fromOffset(27, 3)
        ui.toggleState.Text = 'ON — jalan...'
        ui.toggleState.TextColor3 = COLORS.green
    else
        ui.toggle.BackgroundColor3 = COLORS.gray
        ui.knob.Position = UDim2.fromOffset(3, 3)
        ui.toggleState.Text = 'OFF — klik buat jalan'
        ui.toggleState.TextColor3 = COLORS.dim
    end
end

local function paintDry()
    if dryRunState then
        ui.dryBox.Text = '✓'
        ui.dryBox.BackgroundColor3 = COLORS.green
    else
        ui.dryBox.Text = ''
        ui.dryBox.BackgroundColor3 = COLORS.bg2
    end
end

local function setStatus(text, color)
    STATE.message = tostring(text)
    ui.statusLabel.Text = 'Status: ' .. STATE.message
    ui.statusLabel.TextColor3 = color or COLORS.dim
end

local function paintWish(w)
    if not w then
        ui.wishLabel.Text = 'Wish: ...'
        ui.wishLabel.TextColor3 = COLORS.dim
        return
    end
    if w.state == 'available' then
        ui.wishLabel.Text = 'Wish: tersedia (' .. tostring(w.count) .. ')'
        ui.wishLabel.TextColor3 = COLORS.green
    elseif w.state == 'claimed' then
        ui.wishLabel.Text = 'Wish: sudah diklaim (0)'
        ui.wishLabel.TextColor3 = COLORS.amber
    elseif w.state == 'unavailable' then
        ui.wishLabel.Text = 'Wish: SantaLetter tidak ada'
        ui.wishLabel.TextColor3 = COLORS.dim
    else
        local extra = (type(w.text) == 'string' and w.text ~= '') and (' — ' .. w.text:sub(1, 36)) or ''
        ui.wishLabel.Text = 'Wish: tidak kebaca' .. extra
        ui.wishLabel.TextColor3 = COLORS.amber
    end
end

local function claimDetail(before, after, evidence)
    if evidence == 'wish_0' then
        if before and before.count then
            return ' (' .. tostring(before.count) .. ' → 0)'
        end
        return ' (sekarang 0)'
    elseif evidence == 'wish_turun' then
        return ' (' .. tostring(before and before.count) .. ' → ' .. tostring(after and after.count) .. ')'
    elseif evidence == 'gui_hilang' then
        return ' (GUI SantaLetter hilang)'
    elseif evidence == 'teks_terkirim' then
        return ' (teks wish terkirim)'
    end
    return ''
end

local function paintClaim(before, after, evidence)
    if evidence then
        ui.wishLabel.Text = 'Wish: sudah diklaim ✓' .. claimDetail(before, after, evidence)
        ui.wishLabel.TextColor3 = COLORS.green
    else
        ui.wishLabel.Text = 'Wish: belum terverifikasi — cek manual'
        ui.wishLabel.TextColor3 = COLORS.red
    end
end

-- ---------------------------------------------------------------- runner

local function refreshWishUI(waitFor)
    local w = probeWish(waitFor or 0)
    STATE.wish = w
    if STATE.used and STATE.claim == 'claimed' and w.state ~= 'claimed' then
        paintClaim(STATE.before, w, STATE.evidence)
        return w
    end
    if w.state == 'claimed' and STATE.used then
        STATE.claim = 'claimed'
        STATE.evidence = STATE.evidence or 'wish_0'
        paintClaim(STATE.before, w, STATE.evidence)
        return w
    end
    paintWish(w)
    return w
end

local function runFlow(ctx)
    ctx = ctx or {}
    local function step(t)
        if ctx.onStep then pcall(ctx.onStep, t) end
    end

    step('Buka Santa Letter')
    local letter = openLetter()
    step('Isi rod ' .. CONFIG.rod)
    fillRod(letter)
    for _, slot in ipairs(CONFIG.slots) do
        step('Enchant ' .. slot .. ' (default)')
        chooseDefault(slot)
    end

    if ctx.dryRun then
        log('DRY RUN: semua siap, SIGN tidak ditekan')
        return 'dry-run'
    end

    step('Tekan SIGN')
    local sign = assert(get('SantaLetter/Letter/Sign'), '[SantaAuto] Tombol SIGN hilang')
    log('Tekan SIGN')
    press(sign, function() return promptShown() end, 'SIGN')

    step('Cek konfirmasi')
    local first = waitUntil(function()
        return option('Wish Anyways') or option('Send Letter')
    end, CONFIG.confirmTimeout)
    assert(first, '[SantaAuto] Konfirmasi tidak muncul setelah SIGN')

    checkRod()

    local wish = option('Wish Anyways')
    if wish then
        step('Wish Anyways')
        log('Menunggu Wish Anyways...')
        task.wait(CONFIG.wishDelay)
        active()
        press(wish, function() return option('Send Letter') ~= nil end, 'Wish Anyways')
    end

    step('Tunggu Send Letter')
    log('Menunggu Send Letter...')
    local send = waitUntil(function() return option('Send Letter') end, CONFIG.wishTimeout)
    assert(send, '[SantaAuto] Send Letter tidak ditemukan')

    task.wait(CONFIG.settleTime)
    active()
    checkRod()

    send = assert(option('Send Letter'), '[SantaAuto] Send Letter sudah hilang sebelum ditekan')
    step('Kirim surat')
    if ctx.onSent then pcall(ctx.onSent) end
    press(send, function() return not promptShown() end, 'Send Letter')

    log('SELESAI — Send Letter sudah ditekan')
    return 'done'
end

local function runOnce(dry)
    if not dry then
        if STATE.used and STATE.claim == 'claimed' then
            STATE.status = 'blocked'
            setStatus('Wish sudah diklaim ✓ — tidak dijalankan lagi', COLORS.amber)
            log('Ditolak: wish sudah diklaim dari run sebelumnya')
            return 'blocked'
        end
        if STATE.used then
            STATE.status = 'blocked'
            setStatus('Ditahan: run terakhir sudah kirim, status wish belum pasti', COLORS.amber)
            log('Ditolak: run sebelumnya sudah kirim tapi wish belum terverifikasi — cek manual')
            return 'blocked'
        end
    end

    setStatus('Cek wish...')
    local before = probeWish(CONFIG.probeWait)
    before.guiExisted = before.gui ~= nil
    STATE.before = before
    STATE.wish = before
    paintWish(before)

    if before.state == 'unavailable' then
        STATE.status = 'blocked'
        setStatus('SantaLetter tidak ada — masuk game dulu', COLORS.amber)
        log('Ditolak: SantaLetter tidak ada')
        return 'blocked'
    end
    if before.state == 'claimed' then
        STATE.status = 'blocked'
        setStatus('Wish sudah diklaim — tidak dijalankan', COLORS.amber)
        log('Ditolak: wish sudah diklaim (' .. tostring(before.text) .. ')')
        return 'blocked'
    end
    if before.state == 'unknown' then
        log('Status wish tidak kebaca — lanjut dengan hati-hati')
    end

    local res = runFlow({
        dryRun = dry,
        onStep = function(t) setStatus(t) end,
        onSent = function()
            STATE.used = true
            STATE.claim = nil
            STATE.evidence = nil
        end,
    })

    if res == 'dry-run' then
        STATE.status = 'dry-run'
        setStatus('Dry run selesai — SIGN tidak ditekan')
        return res
    end

    STATE.used = true
    STATE.claim = nil
    STATE.evidence = nil
    setStatus('Verifikasi wish...')
    local claim, after, evidence = verifyClaim(before)
    STATE.claim = claim
    STATE.evidence = evidence
    STATE.wish = after
    STATE.status = 'done'
    if claim == 'claimed' then
        paintClaim(before, after, evidence)
        setStatus('Selesai — wish terverifikasi SUDAH diklaim', COLORS.green)
        log('Verifikasi: wish SUDAH diklaim (' .. tostring(evidence) .. ')')
    else
        paintClaim(before, after, nil)
        setStatus('Selesai — wish BELUM terverifikasi, cek manual', COLORS.red)
        log('Verifikasi: wish BELUM terverifikasi (timeout)')
    end
    return res
end

local function startRun(dry)
    if STATE.running then return 'busy' end
    STATE.running = true
    STATE.status = 'running'
    STATE.result = nil
    paintRunning(true)
    local ok, res = pcall(runOnce, dry)
    STATE.running = false
    paintRunning(false)
    if ok then
        STATE.result = res
        env.SantaAutoLastResult = res
        log('Hasil: ' .. tostring(res))
        return res
    end
    STATE.status = 'error'
    STATE.result = 'error'
    env.SantaAutoLastResult = 'error'
    log('BERHENTI: ' .. tostring(res))
    if STATE.used and STATE.before and STATE.claim == nil then
        local vok, claim, after, ev = pcall(verifyClaim, STATE.before)
        if vok then
            STATE.claim = claim
            STATE.evidence = ev
            STATE.wish = after
            if claim == 'claimed' then
                paintClaim(STATE.before, after, ev)
            else
                paintClaim(STATE.before, after, nil)
            end
        end
    end
    local msg = tostring(res):gsub('%[SantaAuto%]%s*', '')
    setStatus('Error: ' .. msg, COLORS.red)
    return 'error'
end

-- ---------------------------------------------------------------- wiring

local function bindUI(u)
    u.toggle.MouseButton1Click:Connect(function()
        if STATE.running then return end
        startRun(dryRunState)
    end)

    u.dryBox.MouseButton1Click:Connect(function()
        if STATE.running then return end
        dryRunState = not dryRunState
        paintDry()
    end)

    u.min.MouseButton1Click:Connect(function()
        local open = not u.body.Visible
        u.body.Visible = open
        u.panel.Size = UDim2.fromOffset(PANEL_W, open and PANEL_H or TITLE_H)
        u.min.Text = open and '–' or '+'
    end)

    u.refresh.MouseButton1Click:Connect(function()
        local ok, w = pcall(refreshWishUI, 0)
        if ok then
            log('Status wish: ' .. describeWish(w))
        else
            log('Cek ulang gagal: ' .. tostring(w))
        end
    end)

    paintDry()
    paintRunning(STATE.running)
    if STATE.wish then pcall(paintWish, STATE.wish) end
    if STATE.message then u.statusLabel.Text = 'Status: ' .. tostring(STATE.message) end
    pcall(installDrag, u)
end

bindUI(ui)

-- Jaga-jaga kalau menu dihapus/dicabut dari layar sama game (respawn / teleport / cleanup):
-- cek berkala, bikin ulang + sambungin lagi handler-nya. task.delay cuma ada di Roblox asli,
-- jadi di mock (luau CLI) watchdog ini nggak jalan.
local function menuAlive(u)
    local ok, alive = pcall(function()
        return u ~= nil and u.sg ~= nil and u.sg.Parent ~= nil
    end)
    return ok and alive
end

local function rebuildMenu()
    if env.SantaAutoToken ~= token then return false end
    local old = ui
    local newUi, err
    for attempt = 1, 3 do
        newUi, err = installMenu()
        if newUi then break end
        task.wait(0.4)
    end
    if not newUi then
        log('Menu hilang & gagal dibikin ulang: ' .. tostring(err))
        return false
    end
    disconnectInputConns()
    ui = newUi
    pcall(function() if old and old.sg then old.sg:Destroy() end end)
    pcall(bindUI, ui)
    log('Menu dibuat ulang (sebelumnya hilang dari layar)')
    return true
end

local function startMenuWatchdog()
    if type(task.delay) ~= 'function' then return end
    local function tick()
        if env.SantaAutoToken ~= token then return end
        if menuAlive(ui) then
            pcall(function()
                if ui.sg.Enabled ~= true then ui.sg.Enabled = true end
            end)
        else
            pcall(rebuildMenu)
        end
        if env.SantaAutoToken == token then
            task.delay(2, tick)
        end
    end
    task.delay(2, tick)
end

task.spawn(function()
    local ok, w = pcall(refreshWishUI, 5)
    if ok then
        log('Status wish awal: ' .. describeWish(w))
    end
end)

if CONFIG.autoRun then
    task.spawn(function()
        startRun(dryRunState)
    end)
end

startMenuWatchdog()

