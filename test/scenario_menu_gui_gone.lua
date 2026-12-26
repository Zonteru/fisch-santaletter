-- Menu: setelah Send Letter, ScreenGui SantaLetter ilang -> dianggap bukti wish terklaim.
SCENARIO = { afterClaim = 'gui_gone' }
EXPECT = {
    initialWish = 'tersedia',
    firstResult = 'done',
    firstClaim = 'claimed',
    firstEvidence = 'gui_hilang',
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
