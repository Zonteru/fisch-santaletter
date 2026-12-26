-- Alur yang nggak ada "Wish Anyways": SIGN langsung "Send Letter".
SCENARIO = { noWish = true }
EXPECT = {
    result = 'done',
    usedWish = true,
    signPresses = 1,
    wishPresses = 0,
    sendPresses = 1,
    mainText = 'Abyssal',
    secondaryText = 'Wormhole',
}
