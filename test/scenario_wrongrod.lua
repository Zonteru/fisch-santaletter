-- Konfirmasi nyebut rod yang salah: checkRod harus nge-stopper SEBELUM Send Letter.
SCENARIO = { config = { autoRun = true }, promptBody = 'Send Golden Rod to Santa Claus?' }
EXPECT = {
    result = 'error',
    usedWish = false,
    signPresses = 1,
    sendPresses = 0,
    wishPresses = 0,
}
