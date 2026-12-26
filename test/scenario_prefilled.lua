-- Slot Main sudah terisi dari sesi sebelumnya: harus di-skip (nggak buka SelectEnchant lagi).
SCENARIO = { config = { autoRun = true }, prefillMain = 'Wormhole' }
EXPECT = {
    result = 'done',
    usedWish = true,
    enchantOpens = 1,
    signPresses = 1,
    sendPresses = 1,
    mainText = 'Wormhole',
    secondaryText = 'Wormhole',
}
