-- Semua tombol cuma punya handler di Activated (bukan MouseButton1Click).
-- Press harus nemu lewat getconnections -> Activated.
local A = 'Activated'
SCENARIO = {
    config = { autoRun = true },
    openSignal = A,
    suggestionSignal = A,
    slotSignal = A,
    confirmSignal = A,
    signSignal = A,
    optionSignal = A,
}
EXPECT = {
    result = 'done',
    usedWish = true,
    enchantOpens = 2,
    signPresses = 1,
    wishPresses = 1,
    sendPresses = 1,
    mainText = 'Abyssal',
    secondaryText = 'Wormhole',
}
