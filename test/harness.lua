--[[ harness.lua — mock datamodel Roblox secukupnya untuk santa_letter.lua
     Dipakai bareng luau.exe (bukan Roblox). Hanya permukaan yang disentuh script. ]]

MOCK = { now = 0, fired = {}, _sigs = 0 }

local CLASS_PARENT = {
    Frame = 'GuiObject', TextLabel = 'GuiObject', ImageLabel = 'GuiObject',
    TextButton = 'GuiButton', ImageButton = 'GuiButton', GuiButton = 'GuiObject',
    TextBox = 'GuiObject', GuiObject = 'Instance',
    ScreenGui = 'LayerCollector', LayerCollector = 'Instance',
    Folder = 'Instance', PlayerGui = 'Instance',
}

local SIGNAL_NAMES = {
    MouseButton1Click = true, MouseButton1Down = true, MouseButton1Up = true,
    Activated = true, MouseButton2Click = true,
    InputBegan = true, InputChanged = true, InputEnded = true,
}

local function isGuiClass(cn)
    local cur, guard = cn, 0
    while cur and guard < 20 do
        if cur == 'GuiObject' then return true end
        cur = CLASS_PARENT[cur]; guard = guard + 1
    end
    return false
end

local function newSignal(name)
    local s = { name = name, _conns = {} }
    function s:Connect(fn)
        local c = { Function = fn, Connected = true }
        function c:Disconnect() c.Connected = false end
        self._conns[#self._conns + 1] = c
        return c
    end
    return s
end

local function newInstance(className, name)
    local inst = {
        ClassName = className,
        Name = name or className,
        _children = {},
        _signals = {},
        _props = {},
        _parent = nil,
        _destroyed = false,
    }

    function inst:IsA(wanted)
        if wanted == 'Instance' then return true end
        local cur, guard = self.ClassName, 0
        while cur and guard < 20 do
            if cur == wanted then return true end
            cur = CLASS_PARENT[cur]; guard = guard + 1
        end
        return false
    end

    function inst:GetChildren() return self._children end

    function inst:GetDescendants()
        local out = {}
        local function walk(n)
            local kids = n._children
            for i = 1, #kids do
                out[#out + 1] = kids[i]
                walk(kids[i])
            end
        end
        walk(self)
        return out
    end

    function inst:FindFirstChild(n)
        local kids = self._children
        for i = 1, #kids do
            if kids[i].Name == n then return kids[i] end
        end
        return nil
    end

    function inst:GetFullName()
        local parts, node = {}, self
        while node do
            table.insert(parts, 1, tostring(node.Name))
            node = node._parent
        end
        return table.concat(parts, '.')
    end

    function inst:Destroy()
        rawset(self, '_destroyed', true)
        local kids = self._children
        for i = #kids, 1, -1 do kids[i]:Destroy() end
        local p = self._parent
        if p then
            local pk = p._children
            for i, c in ipairs(pk) do
                if c == self then table.remove(pk, i) break end
            end
        end
        rawset(self, '_parent', nil)
    end

    function inst:CaptureFocus() MOCK.focus = self; return true end
    function inst:ReleaseFocus(_enter) MOCK.focus = nil; return true end

    return setmetatable(inst, {
        __index = function(t, k)
            if k == 'Parent' then return rawget(t, '_parent') end
            local pr = rawget(t, '_props')
            if pr[k] ~= nil then return pr[k] end
            local cn = rawget(t, 'ClassName')
            if k == 'Visible' and isGuiClass(cn) then return true end
            if k == 'Enabled' and (cn == 'ScreenGui' or cn == 'LayerCollector') then return true end
            if SIGNAL_NAMES[k] then
                local sigs = rawget(t, '_signals')
                local s = sigs[k]
                if not s then s = newSignal(k); sigs[k] = s end
                return s
            end
            return nil
        end,
        __newindex = function(t, k, v)
            if k == 'Parent' then
                local old = rawget(t, '_parent')
                if old then
                    local kids = rawget(old, '_children')
                    for i, c in ipairs(kids) do
                        if c == t then table.remove(kids, i) break end
                    end
                end
                rawset(t, '_parent', v)
                if v then
                    local kids = rawget(v, '_children')
                    kids[#kids + 1] = t
                end
                return
            end
            rawget(t, '_props')[k] = v
            if k == 'Text' and type(MOCK.onTextChanged) == 'function' then
                MOCK.onTextChanged(t, v)
            end
        end,
    })
end

MOCK.newInstance = newInstance

-- ---------------------------------------------------------------- Roblox value types (minimal)

UDim = { new = function(s, o) return { Scale = s or 0, Offset = o or 0 } end }

UDim2 = {
    new = function(xs, xo, ys, yo)
        return {
            X = { Scale = xs or 0, Offset = xo or 0 },
            Y = { Scale = ys or 0, Offset = yo or 0 },
        }
    end,
    fromOffset = function(x, y)
        return { X = { Scale = 0, Offset = x or 0 }, Y = { Scale = 0, Offset = y or 0 } }
    end,
    fromScale = function(x, y)
        return { X = { Scale = x or 0, Offset = 0 }, Y = { Scale = y or 0, Offset = 0 } }
    end,
}

Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }

Color3 = {
    fromRGB = function(r, g, b) return { R = r or 0, G = g or 0, B = b or 0 } end,
    new = function(r, g, b) return { R = r or 0, G = g or 0, B = b or 0 } end,
}

-- Enum apa aja -> string "Group.Item" (nggak ada validasi)
Enum = setmetatable({}, {
    __index = function(_, group)
        return setmetatable({}, {
            __index = function(_, item) return tostring(group) .. '.' .. tostring(item) end,
        })
    end,
})

Instance = {
    new = function(cls) return newInstance(cls) end,
}

-- ---------------------------------------------------------------- executor API

function firesignal(sig)
    if type(sig) ~= 'table' or not sig._conns then return 0 end
    local snapshot = {}
    for i, c in ipairs(sig._conns) do snapshot[i] = c end
    local n = 0
    for _, c in ipairs(snapshot) do
        if c.Connected then
            n = n + 1
            c.Function()
        end
    end
    MOCK.fired[#MOCK.fired + 1] = sig.name
    return n
end

function getconnections(sig)
    local out = {}
    if type(sig) ~= 'table' or not sig._conns then return out end
    for _, c in ipairs(sig._conns) do
        if c.Connected then
            local w = { Function = c.Function, Connected = true }
            function w:Fire() c.Function() end
            function w:Disconnect() c.Connected = false end
            out[#out + 1] = w
        end
    end
    return out
end

MOCK.env = {}
function getgenv() return MOCK.env end

function warn(...)
    local parts = {}
    for i = 1, select('#', ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    local line = table.concat(parts, ' ')
    MOCK.log[#MOCK.log + 1] = line
    print(line)
end

-- ---------------------------------------------------------------- clock / task

MOCK.now = 0
-- luau CLI: tabel `os` readonly -> shadow pakai local (satu chunk dengan script)
local os = { clock = function() return MOCK.now end }

task = {
    wait = function(t) MOCK.now = MOCK.now + (t or 0) end,
    spawn = function(fn, ...) fn(...) end,
    defer = function(fn, ...) fn(...) end,
    -- task.delay: dijalankan manual sama driver lewat MOCK.delayed (mock nggak punya scheduler)
    delay = function(t, fn)
        MOCK.delayed = MOCK.delayed or {}
        MOCK.delayed[#MOCK.delayed + 1] = { at = MOCK.now + (t or 0), fn = fn }
    end,
}

-- ---------------------------------------------------------------- game / services

local services = {}
game = {
    GetService = function(_, n)
        if not services[n] then
            services[n] = newInstance('Folder', n)
        end
        return services[n]
    end,
}

function gethui()
    return MOCK.hui
end

-- ---------------------------------------------------------------- scene builder

local function connect(btn, fn, sigName)
    sigName = sigName or 'MouseButton1Click'
    btn[sigName]:Connect(fn)
end

function MOCK.build(opts)
    opts = opts or {}
    MOCK.now = 0
    MOCK.fired = {}
    MOCK.log = {}
    MOCK.env = {}
    MOCK.onTextChanged = nil
    MOCK.focus = nil
    MOCK.delayed = {}
    MOCK.hui = newInstance('Folder', 'gethui')

    if opts.config then
        MOCK.env.SantaLetterConfig = opts.config
    end

    local pg = newInstance('PlayerGui', 'PlayerGui')
    MOCK.pg = pg

    local lp = {
        Name = 'LocalPlayer',
        WaitForChild = function(_, n) if n == 'PlayerGui' then return pg end return nil end,
    }
    services['Players'] = { LocalPlayer = lp }

    -- SantaLetter ScreenGui -------------------------------------------------
    local santa = newInstance('ScreenGui', 'SantaLetter')
    santa.Parent = pg

    local side = newInstance('Frame', 'Side')
    side.Parent = santa

    local sideBtn = newInstance('TextButton', 'SantasLetter')
    sideBtn.Parent = side
    sideBtn.Text = "Santa's Letter"

    local letter = newInstance('Frame', 'Letter')
    letter.Parent = santa
    letter.Visible = false

    local mainBtn = newInstance('TextButton', 'Main')
    mainBtn.Parent = letter
    mainBtn.Text = 'Main'

    local secBtn = newInstance('TextButton', 'Secondary')
    secBtn.Parent = letter
    secBtn.Text = 'Secondary'

    local rodFrame = newInstance('Frame', 'Rod')
    rodFrame.Parent = letter

    local rodInput = newInstance('TextBox', 'Input')
    rodInput.Parent = rodFrame
    rodInput.Text = '[Type a rod]'

    local sign = newInstance('TextButton', 'Sign')
    sign.Parent = letter
    sign.Text = 'SIGN'

    local suggestion = newInstance('TextButton', 'Suggestion')
    suggestion.Parent = letter
    suggestion.Visible = false
    suggestion.Text = ''

    -- Sama kayak game asli: teks wish ada di Letter/Status, pakai rich text, dan baru
    -- keisi pas letter kebuka (waktu ketutup, Status.Text kosong).
    local wishText = newInstance('TextLabel', 'Status')
    wishText.Parent = letter
    wishText.Text = ''
    MOCK.wishRaw = opts.wishStart or "You have <b>1</b> wish! Finish Santa's questline to earn another"

    -- hud/safezone/SelectEnchant/Inner/confirm -----------------------------
    local hud = newInstance('ScreenGui', 'hud')
    hud.Parent = pg

    local safezone = newInstance('Frame', 'safezone')
    safezone.Parent = hud

    local selEnch = newInstance('Frame', 'SelectEnchant')
    selEnch.Parent = safezone

    local selInner = newInstance('Frame', 'Inner')
    selInner.Parent = selEnch

    local confirm = newInstance('TextButton', 'confirm')
    confirm.Parent = selInner
    confirm.Text = 'Enchant'
    confirm.Visible = false

    -- PromptConfirmation ----------------------------------------------------
    local pcGui = newInstance('ScreenGui', 'PromptConfirmation')
    pcGui.Parent = pg

    local pcFrame = newInstance('Frame', 'Frame')
    pcFrame.Parent = pcGui
    pcFrame.Visible = false

    local pcBody = newInstance('TextLabel', 'Body')
    pcBody.Parent = pcFrame
    pcBody.Text = ''

    local options = newInstance('Frame', 'Options')
    options.Parent = pcFrame

    -- sim state -------------------------------------------------------------
    local SIM = {
        usedWish = false,
        opened = 0,
        enchantOpens = 0,
        signPresses = 0,
        wishPresses = 0,
        sendPresses = 0,
    }
    MOCK.sim = SIM

    MOCK.ui = {
        santa = santa, letter = letter, main = mainBtn, secondary = secBtn,
        rod = rodInput, sign = sign, suggestion = suggestion,
        confirm = confirm, pcFrame = pcFrame, options = options, pcBody = pcBody,
        wishText = wishText,
    }

    -- behaviours ------------------------------------------------------------
    connect(sideBtn, function()
        SIM.opened = SIM.opened + 1
        letter.Visible = true
        wishText.Text = MOCK.wishRaw
    end, opts.openSignal)

    MOCK.onTextChanged = function(inst, v)
        if inst == rodInput then
            if v == 'Halibut Harpoon' then
                suggestion.Text = 'Halibut Harpoon'
                suggestion.Visible = true
            else
                suggestion.Visible = false
            end
        end
    end

    connect(suggestion, function() suggestion.Visible = false end, opts.suggestionSignal)

    local pendingSlot = nil
    local function openEnchant(slot)
        SIM.enchantOpens = SIM.enchantOpens + 1
        pendingSlot = slot
        confirm.Visible = true
    end

    connect(mainBtn, function() openEnchant('Main') end, opts.slotSignal)
    connect(secBtn, function() openEnchant('Secondary') end, opts.slotSignal)

    connect(confirm, function()
        if pendingSlot == 'Main' then
            mainBtn.Text = opts.mainResult or 'Abyssal'
        elseif pendingSlot == 'Secondary' then
            secBtn.Text = opts.secondaryResult or 'Wormhole'
        end
        pendingSlot = nil
        confirm.Visible = false
    end, opts.confirmSignal)

    local function clearOptions()
        local copy = {}
        for i, c in ipairs(options._children) do copy[i] = c end
        for _, c in ipairs(copy) do c:Destroy() end
    end

    local function addOption(text, onPress)
        local b = newInstance('TextButton', 'Option')
        b.Parent = options
        b.Text = text
        connect(b, onPress, opts.optionSignal)
        return b
    end

    -- efek setelah "Send Letter" beneran ditekan (simulasi kondisi game asli):
    --   afterClaim = 'zero' (default) -> teks wish jadi "You have 0 wishes!..."
    --   afterClaim = 'gui_gone'        -> ScreenGui SantaLetter hilang
    --   afterClaim = 'stale'           -> teks wish nggak berubah (buat tes unconfirmed)
    local function afterSend()
        SIM.sendPresses = SIM.sendPresses + 1
        SIM.usedWish = true
        pcFrame.Visible = false
        local mode = opts.afterClaim or 'zero'
        if mode == 'zero' then
            -- Teks asli live setelah wish terpakai:
            MOCK.wishRaw = "Finish Santa's questline in the Winter Village to get a Wish Ticket and wish again"
            wishText.Text = MOCK.wishRaw
        elseif mode == 'gui_gone' then
            santa:Destroy()
        end
    end

    connect(sign, function()
        SIM.signPresses = SIM.signPresses + 1
        pcBody.Text = opts.promptBody or 'Send Halibut Harpoon to Santa Claus?'
        clearOptions()
        pcFrame.Visible = true

        if opts.noWish then
            addOption('Send Letter', afterSend)
        else
            addOption('Wish Anyways', function()
                SIM.wishPresses = SIM.wishPresses + 1
                clearOptions()
                addOption('Send Letter', afterSend)
            end)
        end
    end, opts.signSignal)

    if opts.prefillMain then mainBtn.Text = opts.prefillMain end
    if opts.prefillSecondary then secBtn.Text = opts.prefillSecondary end
end

MOCK.connect = connect
