-- Menu: wish udah 0 dari awal ("You have 0 wishes!") -> toggle ditolak sebelum nyentuh apa-apa.
SCENARIO = { wishStart = "You have 0 wishes! Finish Santa's questline to earn another" }
EXPECT = {
    initialWish = 'sudah diklaim',
    firstResult = 'blocked',
    firstClaim = false,
    usedWish = false,
    enchantOpens = 0,
    signPresses = 0,
    sendPresses = 0,
    wishAfter = 'sudah diklaim',
    statusAfter = 'sudah diklaim',
}
