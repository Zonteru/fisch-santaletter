-- Executor tanpa firesignal: harus jalan lewat getconnections -> conn.Fire / conn.Function.
firesignal = nil
SCENARIO = {}
EXPECT = {
    result = 'done',
    usedWish = true,
    enchantOpens = 2,
    sendPresses = 1,
    mainText = 'Abyssal',
    secondaryText = 'Wormhole',
}
