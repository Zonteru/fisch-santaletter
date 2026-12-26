-- Menu: teks wish nggak ada angkanya -> "tidak kebaca" -> toggle tetap boleh jalan
-- (dengan hati-hati), lalu setelah Send Letter teks jadi 0 -> claimed.
SCENARIO = { wishStart = 'You have a wish waiting to be sent!' }
EXPECT = {
    initialWish = 'tidak kebaca',
    firstResult = 'done',
    firstClaim = 'claimed',
    firstEvidence = 'wish_0',
    usedWish = true,
    enchantOpens = 2,
    signPresses = 1,
    sendPresses = 1,
    wishAfter = 'sudah diklaim',
    statusAfter = 'sudah diklaim',
}
