-- drive.lua — asseverations setelah santa_letter.lua jalan di mock.
local env = MOCK.env
local SIM = MOCK.sim
local UI = MOCK.ui
local E = EXPECT or {}

local fails = 0
local function check(cond, msg)
    if cond then
        print('  ok   ' .. msg)
    else
        fails = fails + 1
        print('  FAIL ' .. msg)
    end
end

print('=== drive ===')
check(env.SantaAutoLastResult == (E.result or 'done'),
    'result = ' .. tostring(E.result or 'done') .. ' (got ' .. tostring(env.SantaAutoLastResult) .. ')')

if E.usedWish ~= nil then
    check(SIM.usedWish == E.usedWish, 'usedWish = ' .. tostring(E.usedWish) .. ' (got ' .. tostring(SIM.usedWish) .. ')')
end
if E.enchantOpens ~= nil then
    check(SIM.enchantOpens == E.enchantOpens, 'enchantOpens = ' .. tostring(E.enchantOpens) .. ' (got ' .. SIM.enchantOpens .. ')')
end
if E.signPresses ~= nil then
    check(SIM.signPresses == E.signPresses, 'signPresses = ' .. tostring(E.signPresses) .. ' (got ' .. SIM.signPresses .. ')')
end
if E.wishPresses ~= nil then
    check(SIM.wishPresses == E.wishPresses, 'wishPresses = ' .. tostring(E.wishPresses) .. ' (got ' .. SIM.wishPresses .. ')')
end
if E.sendPresses ~= nil then
    check(SIM.sendPresses == E.sendPresses, 'sendPresses = ' .. tostring(E.sendPresses) .. ' (got ' .. SIM.sendPresses .. ')')
end
if E.mainText ~= nil then
    check(UI.main.Text == E.mainText, 'mainText = ' .. tostring(E.mainText) .. ' (got ' .. tostring(UI.main.Text) .. ')')
end
if E.secondaryText ~= nil then
    check(UI.secondary.Text == E.secondaryText, 'secondaryText = ' .. tostring(E.secondaryText) .. ' (got ' .. tostring(UI.secondary.Text) .. ')')
end

if E.result == 'done' then
    check(UI.pcFrame.Visible == false, 'PromptConfirmation ketutup setelah Send Letter')
    check(UI.letter.Visible == true, 'letter kelihatan')
end

if fails > 0 then
    error(('%d check gagal'):format(fails), 0)
end
print('ALL OK')
