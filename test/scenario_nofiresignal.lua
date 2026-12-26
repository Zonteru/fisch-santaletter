-- Executor tanpa firesignal: harus jalan lewat getconnections -> conn.Fire / conn.Function.
firesignal = nil
SCENARIO = { config = { autoRun = true } }
EXPECT = {
    result = 'done',
    usedWish = true,
    enchantOpens = 2,
    sendPresses = 1,
    mainText = 'Abyssal',
    secondaryText = 'Wormhole',
}
