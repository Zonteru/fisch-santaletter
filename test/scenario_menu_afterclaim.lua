-- Menu: wish udah dipakai — teks asli live: "Finish Santa's questline in the Winter Village to
-- get a Wish Ticket and wish again" -> dianggap "sudah diklaim", toggle ditolak tanpa nyentuh apa-apa.
SCENARIO = { wishStart = "Finish Santa's questline in the Winter Village to get a Wish Ticket and wish again" }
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
