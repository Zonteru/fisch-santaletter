-- firesignal "sukses" (nggak error) tapi handler-nya nggak dipanggil — persis kejadian live di
-- tombol opsi PromptConfirmation Delta. Press harus tetap jalan lewat conn.Function / conn:Fire.
firesignal = function() return 0 end
SCENARIO = { config = { autoRun = true } }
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
