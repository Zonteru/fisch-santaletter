-- Menu: load -> label wish "tersedia (1)" -> toggle ON -> alur jalan sampai Send Letter
-- -> verifikasi wish turun 1 -> 0 -> toggle balik OFF -> toggle ke-2 ditolak (udah diklaim).
SCENARIO = {}
EXPECT = {
    initialWish = 'tersedia',
    firstResult = 'done',
    firstClaim = 'claimed',
    firstEvidence = 'wish_0',
    usedWish = true,
    enchantOpens = 2,
    signPresses = 1,
    sendPresses = 1,
    wishAfter = 'sudah diklaim',
    statusAfter = 'sudah diklaim',
    secondToggle = true,
    secondResult = 'blocked',
    secondStatus = 'diklaim',
    secondSignPresses = 1,
    secondSendPresses = 1,
}
