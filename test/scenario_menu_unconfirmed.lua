-- Menu: setelah Send Letter, teks wish di GUI nggak berubah (stale).
-- Harus jujur bilang "belum terverifikasi" dan toggle berikutnya DITAHAN.
SCENARIO = { afterClaim = 'stale' }
EXPECT = {
    initialWish = 'tersedia',
    firstResult = 'done',
    firstClaim = 'unconfirmed',
    firstEvidence = false,
    usedWish = true,
    enchantOpens = 2,
    signPresses = 1,
    sendPresses = 1,
    wishAfter = 'belum terverifikasi',
    statusAfter = 'belum terverifikasi',
    secondToggle = true,
    secondResult = 'blocked',
    secondStatus = 'ditahan',
    secondSignPresses = 1,
    secondSendPresses = 1,
}
