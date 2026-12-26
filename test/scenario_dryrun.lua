-- dryRun: semua langkah sampai siap, SIGN nggak ditekan.
SCENARIO = { config = { dryRun = true, autoRun = true } }
EXPECT = {
    result = 'dry-run',
    usedWish = false,
    enchantOpens = 2,
    signPresses = 0,
    sendPresses = 0,
    mainText = 'Abyssal',
    secondaryText = 'Wormhole',
}
