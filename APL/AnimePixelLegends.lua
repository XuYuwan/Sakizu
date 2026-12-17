local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 10)

local function callOldCleanup(key)
    if type(getgenv()[key]) == "function" then
        pcall(getgenv()[key])
        getgenv()[key] = nil
    end
end
local CLEANUP_KEY = "_APL_BWL60_CLEANUP"
for _, key in ipairs({CLEANUP_KEY, "_APL_BWL514_CLEANUP", "_APL_BWL513_CLEANUP", "_APL_BWL512_CLEANUP", "_APL_BWL511_CLEANUP", "_APL_BWL510_CLEANUP", "_APL_BWL59_CLEANUP", "_APL_BWL58_CLEANUP", "_APL_BWL57_CLEANUP", "_APL_BWL56_CLEANUP", "_APL_BWL55_CLEANUP", "_APL_BWL54_CLEANUP", "_APL_BWL53_CLEANUP", "_APL_BWL52_CLEANUP", "_APL_BWL51_CLEANUP", "_APL_BWL5_CLEANUP", "_APL_BWL_CLEANUP", "_APL_SUMMON_CLEANUP", "_APL_BWL37_CLEANUP", "_APL_BWL36_CLEANUP", "_APL_BOND_CLEANUP"}) do
    callOldCleanup(key)
end

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Client.UI)
local Defs = require(ReplicatedStorage.Shared.Defs)
local Bond = require(ReplicatedStorage.Shared.Bond)
local Meta = require(ReplicatedStorage.Shared.Meta)
local SecretUI = nil
pcall(function()
    SecretUI = require(ReplicatedStorage.Client.SecretUI)
end)
local BannerUI = nil
pcall(function()
    BannerUI = require(ReplicatedStorage.Client.BannerUI)
end)
local Tavern = nil
pcall(function()
    Tavern = require(ReplicatedStorage.Shared.Tavern)
end)

local loopOn = false
local targetWave = 15
local state = "WAIT"
local failReason = nil
local seenInfinite = false
local lastClearAt = nil
local cycleTotal = 0
local cycleCount = 0
local secretMode = "ignore"
local secretFighting = false
local secretSeen = false
local strongTeam = {}
local runToken = {}
local battleConn = nil
local currentWave = nil
local resetPending = false
local resetArmUntil = 0
local resetToken = {}

local rotateOn = false
local focusKey = nil
local savedTeam = {}
local carries = {}
local rejectedHeroes = {}
local bondVerifyToken = 0
local leftCount = 0
local allMaxRestored = false
local targetBondLevel = 10
local bondRunToken = {}
local focusInvokeKey = nil
local guiDestroyed = false

local summonOn = false
local summonToken = {}
local bannerIdx = 1
local banners = {{id = nil, name = "STANDARD"}}
local counts = {1, 10, 50}
local countIdx = 2
local tiers = {"normal", "gold", "diamond"}
local tierIdx = 1
local summonGems = 0
local summonPity = 0
local summonPityMax = 5000
local summonStatusText = "OFF"
local summonLogLines = {}
local MAX_SUMMON_LOG = 4

local gui, root, iconBtn = nil, nil, nil
local dragConns = {}
local mainPage, summonPage = nil, nil
local mainTabBtn, summonTabBtn = nil, nil
local currentTab = "MAIN"
local targetBox, checkBox, checkInner, checkState, loopRow, loopAccent = nil, nil, nil, nil, nil, nil
local secretRow, secretAccent, secretState = nil, nil, nil
local secretBox, secretInner = nil, nil
local rotateRow, rotateAccent, rotateBox, rotateInner, rotateState = nil, nil, nil, nil, nil
local maxLvBox = nil
local bondLbl, expLbl, leftLbl = nil, nil, nil
local statusLbl, gemsLbl, statusDot = nil, nil, nil
local resetBtn, resetAccent, resetState, resetLabel = nil, nil, nil, nil
local summonBannerRow, summonBannerState = nil, nil
local summonCountRow, summonCountState = nil, nil
local summonLuckBtns = {}
local summonAutoRow, summonAutoAccent, summonAutoBox, summonAutoInner, summonAutoState = nil, nil, nil, nil, nil
local summonStatusLbl, summonGemsPityLbl, summonLogLbl = nil, nil, nil

local refreshUI
local checkAndRotate
local refreshResetBtn

local function getData()
    local ok, data = pcall(UI.Data)
    if ok and type(data) == "table" then
        return data
    end
    return nil
end

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then
            return h
        end
    end
    return PlayerGui
end

local function setTeam(team)
    pcall(function()
        Net.Event("SetTeam"):FireServer(table.clone(team))
    end)
end

local function setWaveReset(n)
    local data = getData()
    if data then
        data.opts = data.opts or {}
        data.opts.waveReset = n
    end
    pcall(function()
        Net.Event("Setting"):FireServer("opt", { "waveReset", n })
    end)
end

local function disableWaveReset()
    setWaveReset(0)
end

local function requestResync()
    pcall(function()
        Net.Event("Resync"):FireServer()
    end)
end

local function setSecretOpt(mode)
    local data = getData()
    if data then
        data.opts = data.opts or {}
        if mode == "fight" then
            data.opts.sbAuto = true
            data.opts.sbIgnore = false
        else
            data.opts.sbIgnore = true
            data.opts.sbAuto = false
        end
    end
    pcall(function()
        if mode == "fight" then
            Net.Event("Setting"):FireServer("opt", { "sbAuto", true })
            Net.Event("Setting"):FireServer("opt", { "sbIgnore", false })
        else
            Net.Event("Setting"):FireServer("opt", { "sbIgnore", true })
            Net.Event("Setting"):FireServer("opt", { "sbAuto", false })
        end
    end)
end

local function getCurrentTeam()
    local data = getData()
    local team = data and data.team or nil
    if type(team) == "table" and #team > 0 then
        return table.clone(team)
    end
    if #strongTeam > 0 then
        return table.clone(strongTeam)
    end
    return {}
end

local function isOwned(data, key)
    return type(key) == "string"
        and Defs.Chars[key] ~= nil
        and not Defs.Chars[key].test
        and type(data) == "table"
        and type(data.owned) == "table"
        and data.owned[key] ~= nil
end

local function isAway(data, key)
    if not Tavern then
        return false
    end
    local ok, away = pcall(Tavern.IsAway, data, key)
    return ok and away == true
end

local function heroPower(data, key)
    local ok, stats = pcall(Meta.FighterStats, data, key)
    if not ok or type(stats) ~= "table" then
        return 0
    end
    local ok2, pw = pcall(Meta.Power, stats)
    if ok2 and type(pw) == "number" then
        return pw
    end
    return 0
end

local function getStrongest(data, n)
    local scored = {}
    for k, _ in pairs(data.owned or {}) do
        if isOwned(data, k) and not rejectedHeroes[k] and not isAway(data, k) then
            table.insert(scored, { key = k, power = heroPower(data, k) })
        end
    end
    table.sort(scored, function(a, b)
        if a.power ~= b.power then
            return a.power > b.power
        end
        return a.key < b.key
    end)
    local out = {}
    for i = 1, math.min(n, #scored) do
        table.insert(out, scored[i].key)
    end
    return out
end

local function getBondList(data)
    local list = {}
    for k, _ in pairs(data.owned or {}) do
        if isOwned(data, k) and not rejectedHeroes[k] and not isAway(data, k) then
            local xp = Bond.Xp(data, k)
            local lv = Bond.Level(xp)
            if lv < targetBondLevel then
                table.insert(list, { key = k, xp = xp, lv = lv })
            end
        end
    end
    table.sort(list, function(a, b)
        if a.xp ~= b.xp then
            return a.xp > b.xp
        end
        return a.key < b.key
    end)
    return list
end

local function teamsEqual(a, b)
    if #a ~= #b then
        return false
    end
    for i = 1, #a do
        if a[i] ~= b[i] then
            return false
        end
    end
    return true
end

local function buildBondTeam(data, list)
    local team = {}
    local inTeam = {}
    for _, k in ipairs(carries) do
        if #team >= 3 then
            break
        end
        if isOwned(data, k) and not rejectedHeroes[k] and not isAway(data, k) then
            table.insert(team, k)
            inTeam[k] = true
        end
    end
    for _, e in ipairs(list) do
        if #team >= 4 then
            break
        end
        if not inTeam[e.key] and isOwned(data, e.key) then
            table.insert(team, e.key)
            inTeam[e.key] = true
        end
    end
    if #team < 4 then
        for _, k in ipairs(getStrongest(data, 8)) do
            if #team >= 4 then
                break
            end
            if not inTeam[k] then
                table.insert(team, k)
                inTeam[k] = true
            end
        end
    end
    return team
end

local function pickRotator(list)
    local inCarry = {}
    for _, k in ipairs(carries) do
        inCarry[k] = true
    end
    for _, e in ipairs(list) do
        if not inCarry[e.key] then
            return e.key
        end
    end
    return nil
end

local function setFocusRemote(heroKey)
    if focusInvokeKey == heroKey then
        return
    end
    focusInvokeKey = heroKey
    task.spawn(function()
        local ok, result = pcall(function()
            return Net.Func("Bond"):InvokeServer("focus", heroKey)
        end)
        if ok and type(result) == "table" and result.ok then
            local data = getData()
            if data then
                data.bondOn = result.bondOn
            end
        end
        if focusInvokeKey == heroKey then
            focusInvokeKey = nil
        end
        refreshUI()
    end)
end

checkAndRotate = function()
    if not rotateOn then
        return
    end
    local data = getData()
    if not data then
        return
    end
    local list = getBondList(data)
    if #list == 0 then
        leftCount = 0
        focusKey = nil
        if not allMaxRestored and #savedTeam > 0 then
            allMaxRestored = true
            setTeam(savedTeam)
        end
        refreshUI()
        return
    end
    allMaxRestored = false
    local prevFocus = focusKey
    local prevMaxed = false
    if prevFocus then
        local prevXp = Bond.Xp(data, prevFocus)
        if Bond.Level(prevXp) >= targetBondLevel then
            prevMaxed = true
        end
    end
    if prevMaxed or not prevFocus then
        carries = getStrongest(data, 3)
    end
    local inCarry = {}
    for _, k in ipairs(carries) do
        inCarry[k] = true
    end
    local rotatable = 0
    for _, e in ipairs(list) do
        if not inCarry[e.key] then
            rotatable += 1
        end
    end
    leftCount = rotatable
    local rotator = pickRotator(list)
    if rotator then
        focusKey = rotator
    else
        focusKey = list[1].key
    end
    local team = buildBondTeam(data, list)
    local curTeam = getCurrentTeam()
    if #team > 0 and not teamsEqual(team, curTeam) then
        setTeam(team)
        bondVerifyToken += 1
        local token = bondVerifyToken
        local builtTeam = table.clone(team)
        task.spawn(function()
            task.wait(1.2)
            if not rotateOn or token ~= bondVerifyToken then
                return
            end
            local data2 = getData()
            local actual = data2 and data2.team or nil
            if type(actual) ~= "table" or teamsEqual(builtTeam, actual) then
                return
            end
            local inBuilt = {}
            for _, k in ipairs(builtTeam) do
                inBuilt[k] = true
            end
            local inActual = {}
            local present = 0
            for _, k in ipairs(actual) do
                inActual[k] = true
                if inBuilt[k] then
                    present += 1
                else
                    return
                end
            end
            if present < 2 then
                return
            end
            local rejectedAny = false
            for _, k in ipairs(builtTeam) do
                if not inActual[k] then
                    rejectedHeroes[k] = true
                    rejectedAny = true
                    if focusKey == k then
                        focusKey = nil
                    end
                end
            end
            if rejectedAny then
                carries = getStrongest(data2, 3)
                checkAndRotate()
            end
        end)
    end
    if focusKey and isOwned(data, focusKey) and data.bondOn ~= focusKey then
        setFocusRemote(focusKey)
    end
    refreshUI()
end

local function bondPollLoop(token)
    while rotateOn and bondRunToken == token do
        task.wait(5)
        if rotateOn and bondRunToken == token then
            checkAndRotate()
        end
    end
end

local function startRotate()
    if rotateOn then
        return
    end
    local data = getData()
    if not data then
        return
    end
    savedTeam = getCurrentTeam()
    carries = getStrongest(data, 3)
    allMaxRestored = false
    rotateOn = true
    bondRunToken = {}
    refreshUI()
    checkAndRotate()
    task.spawn(bondPollLoop, bondRunToken)
end

local function stopRotate(restore)
    if not rotateOn then
        return
    end
    rotateOn = false
    bondRunToken = {}
    focusKey = nil
    carries = {}
    if restore == true and #savedTeam > 0 then
        setTeam(savedTeam)
    end
    refreshUI()
end

local function gemsPerClear(w)
    local ok, g = pcall(Defs.WaveGems, w)
    if ok and type(g) == "number" then
        return g
    end
    local f = math.floor((12 + w * 3) * 0.525)
    if w % 5 == 0 then
        f *= 2
    end
    return f
end

local function gemsPerHour()
    if cycleCount == 0 then
        return nil
    end
    local avgCycle = cycleTotal / cycleCount
    if avgCycle <= 0 then
        return nil
    end
    return math.floor(gemsPerClear(targetWave) / avgCycle * 3600 + 0.5)
end

local function failStop(reason)
    if not loopOn then
        return
    end
    loopOn = false
    runToken = {}
    state = "FAIL"
    failReason = reason
    refreshUI()
end

local function doGapSwap()
    local team = getCurrentTeam()
    if #team == 0 then
        failStop("NO TEAM")
        return
    end
    state = "SWAP"
    refreshUI()
    setTeam(team)
end

local function judgeWave(w)
    if state == "SWAP" then
        if w == targetWave then
            state = "FIGHT"
        else
            failStop("SWAP " .. tostring(w))
        end
    elseif state == "WAIT" then
        if w == targetWave then
            state = "FIGHT"
        elseif w > targetWave then
            failStop("PAST " .. tostring(w))
        end
    elseif state == "FIGHT" then
        if w == targetWave + 1 then
            failStop("NO SWAP")
        elseif w > targetWave + 1 then
            failStop("JUMP " .. tostring(w))
        end
    end
    refreshUI()
end

local function onBattle(op, p)
    if op == "bond" then
        if rotateOn then
            checkAndRotate()
        end
        return
    end
    if type(p) == "table" and not p.story and not p.rush and not p.raid then
        if op == "wave" or op == "state" then
            local w = tonumber(p.wave)
            if w then
                currentWave = w
                if resetPending and w == 1 then
                    resetPending = false
                    disableWaveReset()
                    refreshResetBtn()
                end
            end
        elseif op == "defeat" and resetPending and tonumber(p.restart) == 1 then
            resetPending = false
            disableWaveReset()
            refreshResetBtn()
        end
    end
    if not loopOn then
        return
    end
    if type(p) ~= "table" then
        return
    end
    if op == "wave" then
        if p.story or p.rush or p.raid then
            return
        end
        local w = tonumber(p.wave)
        if not w then
            return
        end
        seenInfinite = true
        judgeWave(w)
    elseif op == "state" then
        if p.story or p.rush or p.raid then
            return
        end
        local w = tonumber(p.wave)
        if w then
            seenInfinite = true
            judgeWave(w)
        end
    elseif op == "cleared" then
        if p.story or p.rush or p.raid then
            return
        end
        local w = tonumber(p.wave)
        if w and w == targetWave and (state == "FIGHT" or state == "WAIT") and not secretFighting then
            local now = os.clock()
            if lastClearAt then
                cycleTotal += now - lastClearAt
                cycleCount += 1
            end
            lastClearAt = now
            refreshUI()
            doGapSwap()
        end
    elseif op == "defeat" then
        if not seenInfinite then
            return
        end
        local r = tonumber(p.restart)
        if r == targetWave then
            state = "WAIT"
            refreshUI()
        elseif r ~= nil then
            failStop("DEFEAT " .. tostring(r))
        end
    end
end

local function watchLoop(token)
    while loopOn and runToken == token do
        if SecretUI then
            local ok, inFight = pcall(SecretUI.InFight)
            if ok and inFight then
                secretFighting = true
                secretSeen = true
            elseif secretFighting and secretSeen then
                secretFighting = false
                secretSeen = false
                if state == "SWAP" then
                    state = "FIGHT"
                    refreshUI()
                end
            end
        end
        task.wait(0.5)
    end
end

local function startLoop()
    if loopOn then
        return
    end
    local t = tonumber(targetBox and targetBox.Text or nil) or targetWave
    if t < 1 then
        t = 1
    end
    targetWave = math.floor(t)
    local data = getData()
    local team = data and data.team or {}
    if #team == 0 then
        state = "FAIL"
        failReason = "NO TEAM"
        refreshUI()
        return
    end
    strongTeam = table.clone(team)
    loopOn = true
    state = "WAIT"
    failReason = nil
    seenInfinite = false
    lastClearAt = nil
    cycleTotal = 0
    cycleCount = 0
    runToken = {}
    resetPending = false
    resetArmUntil = 0
    refreshUI()
    disableWaveReset()
    setSecretOpt(secretMode)
    pcall(UI.EnterInfinite)
    requestResync()
    task.spawn(watchLoop, runToken)
end

local function stopLoop()
    if not loopOn then
        return
    end
    loopOn = false
    runToken = {}
    state = "WAIT"
    failReason = nil
    refreshUI()
end

refreshResetBtn = function()
    if not resetBtn or guiDestroyed then
        return
    end
    resetAccent.Visible = false
    resetState.Text = ""
    resetBtn.BackgroundTransparency = 0
    resetBtn.BorderSizePixel = 1
    if os.clock() < resetArmUntil then
        resetLabel.Text = "CLICK AGAIN TO CONFIRM"
        resetLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        resetBtn.BackgroundColor3 = Color3.fromRGB(190, 35, 35)
        resetBtn.BorderColor3 = Color3.fromRGB(255, 80, 80)
    else
        resetLabel.Text = "RESET WAVE"
        resetLabel.TextColor3 = Color3.fromRGB(237, 237, 237)
        resetBtn.BackgroundColor3 = Color3.fromRGB(13, 13, 13)
        resetBtn.BorderColor3 = Color3.fromRGB(58, 58, 58)
    end
end

local function executeResetWave()
    resetArmUntil = 0
    if loopOn then
        stopLoop()
    end
    local wave = currentWave or targetWave
    if wave < 1 then
        wave = 1
    end
    resetPending = true
    setWaveReset(wave)
    local team = getCurrentTeam()
    if #team > 0 then
        setTeam(team)
    end
    refreshResetBtn()
    refreshUI()
end

local function onResetBtn()
    if os.clock() < resetArmUntil then
        executeResetWave()
        return
    end
    resetArmUntil = os.clock() + 3
    resetToken = {}
    local token = resetToken
    refreshResetBtn()
    task.spawn(function()
        task.wait(3)
        if resetToken == token then
            resetArmUntil = 0
            refreshResetBtn()
        end
    end)
end

local function fmtNum(n)
    if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
        return "0"
    end
    local suffixes = {"", "K", "M", "B", "T"}
    local i = 1
    local v = n
    while v >= 1000 and i < #suffixes do
        v = v / 1000
        i = i + 1
    end
    if i == 1 then
        return tostring(math.floor(v))
    end
    local s = string.format("%.1f", v)
    s = string.gsub(s, "%.0$", "")
    return s .. suffixes[i]
end

local function syncSummonData()
    local data = getData()
    if not data then
        return
    end
    if type(data.gems) == "number" then
        summonGems = data.gems
    end
    local p = data.pity
    if type(p) == "table" and type(p.mythic) == "number" then
        summonPity = p.mythic
    end
    local ok, sp = pcall(function()
        return Defs.StandardPity
    end)
    if ok and type(sp) == "number" then
        summonPityMax = sp
    end
end

local function detectBanners()
    local list = {{id = nil, name = "STANDARD"}}
    if BannerUI then
        local ok, live = pcall(BannerUI.Live)
        if ok and type(live) == "table" then
            for _, b in ipairs(live) do
                if type(b) == "table" and type(b.id) == "string" and type(b.name) == "string" then
                    table.insert(list, {id = b.id, name = b.name, tag = b.tag, themed = b.themed})
                end
            end
        end
    end
    return list
end

local function refreshBanners()
    local selectedId = banners[bannerIdx] and banners[bannerIdx].id or nil
    banners = detectBanners()
    bannerIdx = 1
    if not selectedId then
        return true
    end
    for i, b in ipairs(banners) do
        if b.id == selectedId then
            bannerIdx = i
            return true
        end
    end
    return false
end

local function getSummonCost(count, tierId, data, bannerId)
    local banner = nil
    pcall(function()
        banner = bannerId and Defs.BannerById and Defs.BannerById[bannerId] or nil
    end)
    local ok, cost = pcall(function()
        local tier = Defs.Tier(tierId)
        return Defs.SummonCost(data or getData(), count, nil, tier, banner)
    end)
    if ok and type(cost) == "number" and cost == cost and cost > 0 and cost < math.huge then
        return cost
    end
    local ok2, cost2 = pcall(function()
        local rollCost = type(banner) == "table" and type(banner.rollCost) == "number" and banner.rollCost or nil
        local tier = Defs.TierById and Defs.TierById[tierId]
        if type(tier) == "table" and type(tier.cost) == "number" then
            local mult = rollCost and rollCost / (Defs.RollCost or 100) or 1
            return math.floor(tier.cost * mult) * count
        end
        local roll10 = rollCost and rollCost * 10 or Defs.Roll10Cost
        if type(roll10) == "number" then
            local big = Defs.BigPulls or 50
            if count == big then
                return roll10 * (big // 10)
            elseif count == 10 then
                return roll10
            else
                return roll10 // 10
            end
        end
        return nil
    end)
    if ok2 and type(cost2) == "number" and cost2 == cost2 and cost2 > 0 and cost2 < math.huge then
        return cost2
    end
    if count == 50 then
        return 5000
    elseif count == 10 then
        return 1000
    else
        return 100
    end
end

local function colorHex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function addSummonLog(rarityName, heroName, rarityColor)
    local hex = "#EDEDED"
    if typeof(rarityColor) == "Color3" then
        hex = colorHex(rarityColor)
    end
    table.insert(summonLogLines, 1, "<font color=\"" .. hex .. "\">" .. rarityName .. " - " .. heroName .. "</font>")
    while #summonLogLines > MAX_SUMMON_LOG do
        table.remove(summonLogLines, #summonLogLines)
    end
    if summonLogLbl then
        summonLogLbl.Text = table.concat(summonLogLines, "\n")
    end
end

local function processSummonResults(results)
    if type(results) ~= "table" then
        return
    end
    for _, entry in ipairs(results) do
        local key = type(entry) == "table" and entry.key or nil
        if type(key) == "string" then
            local rname = nil
            local rcolor = nil
            pcall(function()
                local r = Defs.RarityOf(key)
                if r then
                    rname = r.name
                    rcolor = r.color
                end
            end)
            if rname == "Mythic" or rname == "Secret" or rname == "Divine" then
                local heroName = key
                pcall(function()
                    local ch = Defs.Chars[key]
                    if ch and ch.name then
                        heroName = ch.name
                    end
                end)
                addSummonLog(rname, heroName, rcolor)
            end
        end
    end
end

local function doRoll(count, bannerId, tierId)
    local featured = nil
    if not bannerId and BannerUI then
        local ok, f = pcall(BannerUI.FeaturedNow)
        if ok and type(f) == "string" then
            featured = f
        end
    end
    local ok, result = pcall(function()
        return Net.Func("Roll"):InvokeServer(count, bannerId, nil, featured, tierId)
    end)
    if not ok or type(result) ~= "table" then
        return nil
    end
    return result
end

local function stopSummon(reason)
    if not summonOn then
        return
    end
    summonOn = false
    summonToken = {}
    summonStatusText = reason or "OFF"
    refreshUI()
end

local function summonLoop(token)
    while summonOn and summonToken == token do
        if not refreshBanners() then
            stopSummon("BANNER ENDED")
            return
        end
        local data = getData()
        if not data then
            task.wait(1)
        else
            local count = counts[countIdx]
            local tierId = tiers[tierIdx]
            local banner = banners[bannerIdx] or banners[1]
            local cost = getSummonCost(count, tierId, data, banner.id)
            local curGems = data.gems or 0
            if curGems < cost then
                stopSummon("NO GEMS")
                return
            end
            local result = doRoll(count, banner.id, tierId)
            if not result or not result.ok then
                stopSummon("ROLL FAILED")
                return
            end
            processSummonResults(result.results)
            syncSummonData()
            refreshUI()
            local waitTime = 1
            pcall(function()
                waitTime = Defs.SummonWait(count)
            end)
            if type(waitTime) ~= "number" or waitTime ~= waitTime or waitTime < 0.5 or waitTime > 10 then
                waitTime = 1
            end
            task.wait(waitTime)
        end
    end
end

local function startSummon()
    if summonOn then
        return
    end
    local data = getData()
    if not data then
        summonStatusText = "NO DATA"
        refreshUI()
        return
    end
    if not refreshBanners() then
        summonStatusText = "BANNER ENDED"
        refreshUI()
        return
    end
    syncSummonData()
    summonOn = true
    summonToken = {}
    summonStatusText = "RUNNING"
    refreshUI()
    task.spawn(summonLoop, summonToken)
end

local function refreshLoopUI()
    if not root or not checkBox then
        return
    end
    checkBox.BackgroundColor3 = loopOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
    if checkInner then
        checkInner.Visible = loopOn
    end
    if loopRow then
        loopRow.BackgroundTransparency = loopOn and 0 or 1
        loopRow.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    end
    if loopAccent then
        loopAccent.Visible = loopOn
    end
    checkState.Text = loopOn and "ON" or "OFF"
    checkState.TextColor3 = loopOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(120, 120, 120)
    local secretFight = secretMode == "fight"
    if secretBox then
        secretBox.BackgroundColor3 = secretFight and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
    end
    if secretInner then
        secretInner.Visible = secretFight
    end
    if secretRow then
        secretRow.BackgroundTransparency = secretFight and 0 or 1
        secretRow.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    end
    if secretAccent then
        secretAccent.Visible = secretFight
    end
    if secretState then
        secretState.Text = secretFight and "FIGHT" or "IGNORE"
        secretState.TextColor3 = secretFight and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(120, 120, 120)
    end
    if statusDot then
        statusDot.BackgroundColor3 = loopOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(90, 90, 90)
    end
    local statusText
    if state == "FAIL" then
        statusText = failReason and ("FAIL: " .. failReason) or "FAIL"
    elseif loopOn then
        statusText = state
    else
        statusText = "OFF"
    end
    if statusLbl then
        statusLbl.Text = "<font color=\"#8A8A8A\">STATUS   </font><font color=\"#EDEDED\">" .. statusText .. "</font>"
    end
    local gph = gemsPerHour()
    local gemsText = gph and ("~" .. tostring(gph) .. "/h") or "--/h"
    if gemsLbl then
        gemsLbl.Text = "<font color=\"#8A8A8A\">GEMS  </font><font color=\"#EDEDED\">" .. gemsText .. "</font>"
    end
    if rotateBox then
        rotateBox.BackgroundColor3 = rotateOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
    end
    if rotateInner then
        rotateInner.Visible = rotateOn
    end
    if rotateRow then
        rotateRow.BackgroundTransparency = rotateOn and 0 or 1
        rotateRow.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    end
    if rotateAccent then
        rotateAccent.Visible = rotateOn
    end
    if rotateState then
        rotateState.Text = rotateOn and "ON" or "OFF"
        rotateState.TextColor3 = rotateOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(120, 120, 120)
    end
    if bondLbl then
        local bondText = "-"
        if focusKey then
            bondText = Bond.Name(focusKey)
        elseif rotateOn then
            bondText = "ALL MAX"
        end
        bondLbl.Text = "<font color=\"#8A8A8A\">BOND  </font><font color=\"#EDEDED\">" .. bondText .. "</font>"
    end
    if expLbl then
        local data = getData()
        local expText = "-"
        if focusKey and data then
            local xp = Bond.Xp(data, focusKey)
            local lv = Bond.Level(xp)
            if lv >= targetBondLevel then
                expText = "MAX  |  LV " .. tostring(lv)
            else
                local need = Bond.Need[lv + 1]
                expText = tostring(xp) .. "/" .. tostring(need) .. "  |  LV " .. tostring(lv)
            end
        end
        expLbl.Text = "<font color=\"#8A8A8A\">EXP  </font><font color=\"#EDEDED\">" .. expText .. "</font>"
    end
    if leftLbl then
        leftLbl.Text = "<font color=\"#8A8A8A\">HEROES LEFT  </font><font color=\"#EDEDED\">" .. (rotateOn and tostring(leftCount) or "-") .. "</font>"
    end
end

local function refreshLuck()
    for i, b in ipairs(summonLuckBtns) do
        if b then
            local active = (i == tierIdx)
            b.BackgroundColor3 = active and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
            b.TextColor3 = active and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(138, 138, 138)
            b.BorderColor3 = Color3.fromRGB(58, 58, 58)
            b.BorderSizePixel = active and 0 or 1
        end
    end
end

local function bannerKind(banner)
    if not banner or not banner.id then
        return "standard"
    end
    local tag = banner.tag
    local themed = banner.themed
    pcall(function()
        local def = Defs.BannerById and Defs.BannerById[banner.id]
        if type(def) == "table" then
            tag = def.tag or tag
            themed = def.themed or themed
        end
    end)
    if type(tag) == "string" and (string.sub(tag, 1, 7) == "LIMITED" or string.find(tag, " LIMITED ", 1, true)) then
        return "limited"
    end
    if themed then
        return "themed"
    end
    return "standard"
end

local function refreshSummonUI()
    if not root then
        return
    end
    local banner = banners[bannerIdx] or banners[1]
    if summonBannerState then
        summonBannerState.Text = banner.name
        local kind = bannerKind(banner)
        if kind == "limited" then
            summonBannerState.TextColor3 = Color3.fromRGB(255, 85, 85)
        elseif kind == "themed" then
            summonBannerState.TextColor3 = Color3.fromRGB(200, 140, 255)
        else
            summonBannerState.TextColor3 = Color3.fromRGB(110, 200, 255)
        end
    end
    local count = counts[countIdx]
    if summonCountState then
        summonCountState.Text = "x" .. tostring(count) .. " (" .. fmtNum(getSummonCost(count, tiers[tierIdx], nil, banner.id)) .. ")"
    end
    refreshLuck()
    if summonAutoBox then
        summonAutoBox.BackgroundColor3 = summonOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
    end
    if summonAutoInner then
        summonAutoInner.Visible = summonOn
    end
    if summonAutoRow then
        summonAutoRow.BackgroundTransparency = summonOn and 0 or 1
        summonAutoRow.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    end
    if summonAutoAccent then
        summonAutoAccent.Visible = summonOn
    end
    if summonAutoState then
        summonAutoState.Text = summonOn and "ON" or "OFF"
        summonAutoState.TextColor3 = summonOn and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(120, 120, 120)
    end
    if summonStatusLbl then
        summonStatusLbl.Text = "<font color=\"#8A8A8A\">STATUS   </font><font color=\"#EDEDED\">" .. summonStatusText .. "</font>"
    end
    if summonGemsPityLbl then
        summonGemsPityLbl.Text = "<font color=\"#8A8A8A\">GEMS  </font><font color=\"#EDEDED\">" .. fmtNum(summonGems) .. "</font><font color=\"#8A8A8A\">  |  PITY  </font><font color=\"#EDEDED\">" .. tostring(summonPity) .. "/" .. tostring(summonPityMax) .. "</font>"
    end
end

local function refreshTabs()
    if mainTabBtn then
        local active = currentTab == "MAIN"
        mainTabBtn.BackgroundColor3 = active and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
        mainTabBtn.TextColor3 = active and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(138, 138, 138)
        mainTabBtn.BorderColor3 = Color3.fromRGB(58, 58, 58)
        mainTabBtn.BorderSizePixel = 1
    end
    if summonTabBtn then
        local active = currentTab == "SUMMON"
        summonTabBtn.BackgroundColor3 = active and Color3.fromRGB(237, 237, 237) or Color3.fromRGB(13, 13, 13)
        summonTabBtn.TextColor3 = active and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(138, 138, 138)
        summonTabBtn.BorderColor3 = Color3.fromRGB(58, 58, 58)
        summonTabBtn.BorderSizePixel = 1
    end
    if mainPage then
        mainPage.Visible = currentTab == "MAIN"
    end
    if summonPage then
        summonPage.Visible = currentTab == "SUMMON"
    end
end

local function setTab(name)
    currentTab = name
    if name == "SUMMON" then
        if not refreshBanners() and summonOn then
            stopSummon("BANNER ENDED")
        end
        syncSummonData()
    end
    refreshTabs()
    refreshUI()
end

refreshUI = function()
    if not root or guiDestroyed then
        return
    end
    refreshLoopUI()
    refreshSummonUI()
    refreshTabs()
    refreshResetBtn()
end

local function cleanup()
    guiDestroyed = true
    loopOn = false
    runToken = {}
    if resetPending then
        resetPending = false
        disableWaveReset()
    end
    stopRotate(true)
    summonOn = false
    summonToken = {}
    if battleConn then
        pcall(function()
            battleConn:Disconnect()
        end)
        battleConn = nil
    end
    for _, conn in ipairs(dragConns) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    dragConns = {}
    if gui and gui.Parent then
        gui:Destroy()
    end
end

banners = detectBanners()
syncSummonData()

pcall(function()
    local parent = getGuiParent()
    gui = Instance.new("ScreenGui")
    gui.Name = "APLBossWaveLoop60"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parent

    local WHITE = Color3.fromRGB(237, 237, 237)
    local GREY = Color3.fromRGB(138, 138, 138)
    local FAINT = Color3.fromRGB(90, 90, 90)
    local DARK = Color3.fromRGB(13, 13, 13)
    local HEAD = Color3.fromRGB(22, 22, 22)
    local FIELD = Color3.fromRGB(32, 32, 32)
    local ROWHL = Color3.fromRGB(30, 30, 30)
    local LINE = Color3.fromRGB(58, 58, 58)
    local SOFT = Color3.fromRGB(34, 34, 34)
    local PX = Enum.Font.Arcade

    root = Instance.new("Frame")
    root.Name = "Root"
    root.Size = UDim2.fromOffset(240, 324)
    root.Position = UDim2.fromOffset(20, 120)
    root.BackgroundColor3 = DARK
    root.BorderColor3 = LINE
    root.BorderSizePixel = 2
    root.Active = true
    root.Parent = gui

    local accent = Instance.new("Frame")
    accent.Name = "Accent"
    accent.Size = UDim2.new(1, 0, 0, 2)
    accent.Position = UDim2.fromOffset(0, 0)
    accent.BackgroundColor3 = WHITE
    accent.BorderSizePixel = 0
    accent.Parent = root

    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 30)
    header.Position = UDim2.fromOffset(0, 2)
    header.BackgroundColor3 = HEAD
    header.BorderSizePixel = 0
    header.Active = true
    header.Parent = root

    local mark = Instance.new("Frame")
    mark.Size = UDim2.fromOffset(8, 8)
    mark.Position = UDim2.fromOffset(10, 11)
    mark.BackgroundColor3 = WHITE
    mark.BorderSizePixel = 0
    mark.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -80, 0, 30)
    title.Position = UDim2.fromOffset(24, 0)
    title.BackgroundTransparency = 1
    title.Text = "SAKIZU"
    title.Font = PX
    title.TextSize = 12
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.TextColor3 = WHITE
    title.Parent = header

    local function titleBtn(text, x)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(26, 30)
        b.Position = UDim2.new(1, x, 0, 0)
        b.BackgroundTransparency = 1
        b.Text = text
        b.Font = PX
        b.TextSize = 15
        b.TextColor3 = GREY
        b.Parent = header
        return b
    end

    local minBtn = titleBtn("-", -52)
    local closeBtn = titleBtn("x", -26)

    mainPage = Instance.new("Frame")
    mainPage.Name = "MainPage"
    mainPage.Size = UDim2.fromOffset(240, 298)
    mainPage.Position = UDim2.fromOffset(0, 26)
    mainPage.BackgroundTransparency = 1
    mainPage.BorderSizePixel = 0
    mainPage.Parent = root

    summonPage = Instance.new("Frame")
    summonPage.Name = "SummonPage"
    summonPage.Size = UDim2.fromOffset(240, 298)
    summonPage.Position = UDim2.fromOffset(0, 26)
    summonPage.BackgroundTransparency = 1
    summonPage.BorderSizePixel = 0
    summonPage.Visible = false
    summonPage.Parent = root

    local function tabBtn(text, x)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(108, 26)
        b.Position = UDim2.fromOffset(x, 38)
        b.BackgroundColor3 = DARK
        b.BorderColor3 = LINE
        b.BorderSizePixel = 1
        b.Text = text
        b.Font = PX
        b.TextSize = 12
        b.TextColor3 = GREY
        b.Parent = root
        return b
    end

    mainTabBtn = tabBtn("MAIN", 10)
    summonTabBtn = tabBtn("SUMMON", 122)

    local function toggleRow(page, y, text, stateW, stateText, h)
        h = h or 26
        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, -20, 0, h)
        row.Position = UDim2.fromOffset(10, y)
        row.BackgroundTransparency = 1
        row.BackgroundColor3 = ROWHL
        row.BorderSizePixel = 0
        row.Text = ""
        row.Parent = page
        local acc = Instance.new("Frame")
        acc.Size = UDim2.fromOffset(3, h)
        acc.Position = UDim2.fromOffset(0, 0)
        acc.BackgroundColor3 = WHITE
        acc.BorderSizePixel = 0
        acc.Visible = false
        acc.Parent = row
        local box = Instance.new("Frame")
        box.Size = UDim2.fromOffset(18, 18)
        box.Position = UDim2.fromOffset(8, (h - 18) / 2)
        box.BackgroundColor3 = DARK
        box.BorderColor3 = Color3.fromRGB(120, 120, 120)
        box.BorderSizePixel = 2
        box.Parent = row
        local inner = Instance.new("Frame")
        inner.Size = UDim2.fromOffset(8, 8)
        inner.Position = UDim2.fromOffset(5, 5)
        inner.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
        inner.BorderSizePixel = 0
        inner.Visible = false
        inner.Parent = box
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -(stateW + 44), 1, 0)
        label.Position = UDim2.fromOffset(34, 0)
        label.BackgroundTransparency = 1
        label.Text = text
        label.Font = PX
        label.TextSize = 12
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextColor3 = WHITE
        label.Parent = row
        local state = Instance.new("TextLabel")
        state.Size = UDim2.fromOffset(stateW, h)
        state.Position = UDim2.new(1, -stateW, 0, 0)
        state.BackgroundTransparency = 1
        state.Text = stateText
        state.Font = PX
        state.TextSize = 12
        state.TextXAlignment = Enum.TextXAlignment.Right
        state.TextColor3 = FAINT
        state.Parent = row
        return row, acc, box, inner, state, label
    end

    local function cycleRow(page, y, text, stateW, stateText)
        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, -20, 0, 26)
        row.Position = UDim2.fromOffset(10, y)
        row.BackgroundTransparency = 1
        row.BorderSizePixel = 0
        row.Text = ""
        row.Parent = page
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -stateW - 10, 1, 0)
        label.BackgroundTransparency = 1
        label.Text = text
        label.Font = PX
        label.TextSize = 12
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextColor3 = GREY
        label.Parent = row
        local state = Instance.new("TextLabel")
        state.Size = UDim2.fromOffset(stateW, 26)
        state.Position = UDim2.new(1, -stateW, 0, 0)
        state.BackgroundTransparency = 1
        state.Text = stateText
        state.Font = PX
        state.TextSize = 12
        state.TextXAlignment = Enum.TextXAlignment.Right
        state.TextColor3 = WHITE
        state.Parent = row
        return row, state
    end

    local function infoLabel(page, y, text)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -20, 0, 18)
        l.Position = UDim2.fromOffset(10, y)
        l.BackgroundTransparency = 1
        l.RichText = true
        l.Text = text
        l.Font = PX
        l.TextSize = 12
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextColor3 = GREY
        l.Parent = page
        return l
    end

    local targetRow = Instance.new("Frame")
    targetRow.Size = UDim2.new(1, -20, 0, 24)
    targetRow.Position = UDim2.fromOffset(10, 38)
    targetRow.BackgroundTransparency = 1
    targetRow.Parent = mainPage

    local targetLabel = Instance.new("TextLabel")
    targetLabel.Size = UDim2.new(1, -64, 1, 0)
    targetLabel.BackgroundTransparency = 1
    targetLabel.Text = "TARGET WAVE"
    targetLabel.Font = PX
    targetLabel.TextSize = 11
    targetLabel.TextXAlignment = Enum.TextXAlignment.Left
    targetLabel.TextColor3 = GREY
    targetLabel.Parent = targetRow

    targetBox = Instance.new("TextBox")
    targetBox.Size = UDim2.fromOffset(56, 22)
    targetBox.Position = UDim2.new(1, -56, 0, 1)
    targetBox.BackgroundColor3 = FIELD
    targetBox.BorderColor3 = Color3.fromRGB(62, 62, 62)
    targetBox.BorderSizePixel = 1
    targetBox.Text = "15"
    targetBox.Font = PX
    targetBox.TextSize = 13
    targetBox.TextColor3 = WHITE
    targetBox.ClearTextOnFocus = false
    targetBox.Parent = targetRow

    loopRow, loopAccent, checkBox, checkInner, checkState = toggleRow(mainPage, 64, "LOOP", 52, "OFF", 24)
    secretRow, secretAccent, secretBox, secretInner, secretState = toggleRow(mainPage, 90, "SECRET", 76, "IGNORE", 24)
    local resetBox
    resetBtn, resetAccent, resetBox, _, resetState, resetLabel = toggleRow(mainPage, 120, "RESET WAVE", 76, "", 28)
    resetBtn.Position = UDim2.fromOffset(16, 120)
    resetBtn.Size = UDim2.fromOffset(208, 28)
    resetBox.Visible = false
    resetBtn.BackgroundTransparency = 0
    resetBtn.BackgroundColor3 = DARK
    resetBtn.BorderColor3 = LINE
    resetBtn.BorderSizePixel = 1
    resetLabel.Size = UDim2.new(1, 0, 1, 0)
    resetLabel.Position = UDim2.fromOffset(0, 0)
    resetLabel.TextXAlignment = Enum.TextXAlignment.Center
    resetState.Visible = false

    local divider2 = Instance.new("Frame")
    divider2.Size = UDim2.new(1, -20, 0, 1)
    divider2.Position = UDim2.fromOffset(10, 152)
    divider2.BackgroundColor3 = SOFT
    divider2.BorderSizePixel = 0
    divider2.Parent = mainPage

    local maxLvRow = Instance.new("Frame")
    maxLvRow.Size = UDim2.new(1, -20, 0, 24)
    maxLvRow.Position = UDim2.fromOffset(10, 157)
    maxLvRow.BackgroundTransparency = 1
    maxLvRow.Parent = mainPage

    local maxLvLabel = Instance.new("TextLabel")
    maxLvLabel.Size = UDim2.new(1, -64, 1, 0)
    maxLvLabel.BackgroundTransparency = 1
    maxLvLabel.Text = "MAX LV"
    maxLvLabel.Font = PX
    maxLvLabel.TextSize = 11
    maxLvLabel.TextXAlignment = Enum.TextXAlignment.Left
    maxLvLabel.TextColor3 = GREY
    maxLvLabel.Parent = maxLvRow

    maxLvBox = Instance.new("TextBox")
    maxLvBox.Size = UDim2.fromOffset(56, 22)
    maxLvBox.Position = UDim2.new(1, -56, 0, 1)
    maxLvBox.BackgroundColor3 = FIELD
    maxLvBox.BorderColor3 = Color3.fromRGB(62, 62, 62)
    maxLvBox.BorderSizePixel = 1
    maxLvBox.Text = "10"
    maxLvBox.Font = PX
    maxLvBox.TextSize = 13
    maxLvBox.TextColor3 = WHITE
    maxLvBox.ClearTextOnFocus = false
    maxLvBox.Parent = maxLvRow

    rotateRow, rotateAccent, rotateBox, rotateInner, rotateState = toggleRow(mainPage, 183, "BOND ROTATE", 52, "OFF", 24)

    local divider1 = Instance.new("Frame")
    divider1.Size = UDim2.new(1, -20, 0, 1)
    divider1.Position = UDim2.fromOffset(10, 210)
    divider1.BackgroundColor3 = SOFT
    divider1.BorderSizePixel = 0
    divider1.Parent = mainPage

    statusDot = Instance.new("Frame")
    statusDot.Size = UDim2.fromOffset(8, 8)
    statusDot.Position = UDim2.fromOffset(10, 219)
    statusDot.BackgroundColor3 = FAINT
    statusDot.BorderSizePixel = 0
    statusDot.Parent = mainPage

    statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -34, 0, 18)
    statusLbl.Position = UDim2.fromOffset(24, 214)
    statusLbl.BackgroundTransparency = 1
    statusLbl.RichText = true
    statusLbl.Text = "<font color=\"#8A8A8A\">STATUS   </font><font color=\"#EDEDED\">OFF</font>"
    statusLbl.Font = PX
    statusLbl.TextSize = 12
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.TextColor3 = GREY
    statusLbl.Parent = mainPage

    gemsLbl = infoLabel(mainPage, 230, "<font color=\"#8A8A8A\">GEMS  </font><font color=\"#EDEDED\">--/h</font>")
    bondLbl = infoLabel(mainPage, 246, "<font color=\"#8A8A8A\">BOND  </font><font color=\"#EDEDED\">-</font>")
    expLbl = infoLabel(mainPage, 262, "<font color=\"#8A8A8A\">EXP  </font><font color=\"#EDEDED\">-</font>")
    leftLbl = infoLabel(mainPage, 278, "<font color=\"#8A8A8A\">HEROES LEFT  </font><font color=\"#EDEDED\">-</font>")

    summonBannerRow, summonBannerState = cycleRow(summonPage, 40, "BANNER", 150, "STANDARD")
    summonCountRow, summonCountState = cycleRow(summonPage, 68, "COUNT", 76, "x10 (1K)")

    local luckNames = {"NORMAL", "GOLD", "DIAMOND"}
    local luckXs = {10, 85, 160}
    for i = 1, 3 do
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(70, 26)
        b.Position = UDim2.fromOffset(luckXs[i], 96)
        b.BackgroundColor3 = DARK
        b.BorderColor3 = LINE
        b.BorderSizePixel = 1
        b.Text = luckNames[i]
        b.Font = PX
        b.TextSize = 12
        b.TextColor3 = GREY
        b.Parent = summonPage
        summonLuckBtns[i] = b
    end

    summonAutoRow, summonAutoAccent, summonAutoBox, summonAutoInner, summonAutoState = toggleRow(summonPage, 124, "AUTO SUMMON", 52, "OFF")

    local summonDivider = Instance.new("Frame")
    summonDivider.Size = UDim2.new(1, -20, 0, 1)
    summonDivider.Position = UDim2.fromOffset(10, 152)
    summonDivider.BackgroundColor3 = SOFT
    summonDivider.BorderSizePixel = 0
    summonDivider.Parent = summonPage

    summonStatusLbl = infoLabel(summonPage, 158, "<font color=\"#8A8A8A\">STATUS   </font><font color=\"#EDEDED\">OFF</font>")

    summonGemsPityLbl = Instance.new("TextLabel")
    summonGemsPityLbl.Size = UDim2.new(1, -20, 0, 18)
    summonGemsPityLbl.Position = UDim2.fromOffset(10, 178)
    summonGemsPityLbl.BackgroundTransparency = 1
    summonGemsPityLbl.RichText = true
    summonGemsPityLbl.Text = "<font color=\"#8A8A8A\">GEMS  </font><font color=\"#EDEDED\">0</font><font color=\"#8A8A8A\">  |  PITY  </font><font color=\"#EDEDED\">0/5000</font>"
    summonGemsPityLbl.Font = PX
    summonGemsPityLbl.TextSize = 11
    summonGemsPityLbl.TextXAlignment = Enum.TextXAlignment.Left
    summonGemsPityLbl.TextColor3 = GREY
    summonGemsPityLbl.Parent = summonPage

    infoLabel(summonPage, 198, "<font color=\"#8A8A8A\">LOG</font>")

    summonLogLbl = Instance.new("TextLabel")
    summonLogLbl.Size = UDim2.new(1, -20, 0, 72)
    summonLogLbl.Position = UDim2.fromOffset(10, 218)
    summonLogLbl.BackgroundTransparency = 1
    summonLogLbl.RichText = true
    summonLogLbl.Text = ""
    summonLogLbl.Font = PX
    summonLogLbl.TextSize = 11
    summonLogLbl.TextXAlignment = Enum.TextXAlignment.Left
    summonLogLbl.TextYAlignment = Enum.TextYAlignment.Top
    summonLogLbl.TextColor3 = WHITE
    summonLogLbl.Parent = summonPage

    iconBtn = Instance.new("TextButton")
    iconBtn.Name = "FloatIcon"
    iconBtn.Size = UDim2.fromOffset(44, 44)
    iconBtn.Position = UDim2.fromOffset(20, 120)
    iconBtn.BackgroundColor3 = DARK
    iconBtn.BorderColor3 = LINE
    iconBtn.BorderSizePixel = 2
    iconBtn.Text = "S"
    iconBtn.Font = PX
    iconBtn.TextSize = 20
    iconBtn.TextColor3 = WHITE
    iconBtn.Visible = false
    iconBtn.Active = true
    iconBtn.Parent = gui

    local iconAccent = Instance.new("Frame")
    iconAccent.Size = UDim2.new(1, 0, 0, 2)
    iconAccent.Position = UDim2.fromOffset(0, 0)
    iconAccent.BackgroundColor3 = WHITE
    iconAccent.BorderSizePixel = 0
    iconAccent.Parent = iconBtn

    local downPos = nil
    iconBtn.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            downPos = iconBtn.AbsolutePosition
        end
    end)
    iconBtn.Activated:Connect(function()
        if downPos and (iconBtn.AbsolutePosition - downPos).Magnitude < 8 then
            root.Visible = true
            iconBtn.Visible = false
        end
    end)

    local UserInputService = game:GetService("UserInputService")
    local function makeDraggable(handle, target)
        local dragging = false
        local dragInput = nil
        local dragStart = nil
        local startPos = nil
        handle.InputBegan:Connect(function(input)
            if dragging then
                return
            end
            local t = input.UserInputType
            if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
                dragging = true
                dragInput = t == Enum.UserInputType.Touch and input or nil
                dragStart = input.Position
                startPos = target.Position
            end
        end)
        table.insert(dragConns, UserInputService.InputChanged:Connect(function(input)
            if not dragging then
                return
            end
            if dragInput and input ~= dragInput then
                return
            end
            local t = input.UserInputType
            if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
                local delta = input.Position - dragStart
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end))
        table.insert(dragConns, UserInputService.InputEnded:Connect(function(input)
            if dragInput and input ~= dragInput then
                return
            end
            local t = input.UserInputType
            if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
                dragging = false
                dragInput = nil
            end
        end))
        table.insert(dragConns, UserInputService.WindowFocusReleased:Connect(function()
            dragging = false
            dragInput = nil
        end))
    end
    makeDraggable(header, root)
    makeDraggable(iconBtn, iconBtn)

    minBtn.Activated:Connect(function()
        root.Visible = false
        iconBtn.Visible = true
    end)

    closeBtn.Activated:Connect(function()
        cleanup()
        getgenv()[CLEANUP_KEY] = nil
    end)

    resetBtn.Activated:Connect(function()
        onResetBtn()
    end)

    mainTabBtn.Activated:Connect(function()
        setTab("MAIN")
    end)

    summonTabBtn.Activated:Connect(function()
        setTab("SUMMON")
    end)

    loopRow.Activated:Connect(function()
        if loopOn then
            stopLoop()
        else
            startLoop()
        end
    end)

    secretRow.Activated:Connect(function()
        if secretMode == "fight" then
            secretMode = "ignore"
        else
            secretMode = "fight"
        end
        setSecretOpt(secretMode)
        refreshUI()
    end)

    rotateRow.Activated:Connect(function()
        if rotateOn then
            stopRotate(true)
        else
            startRotate()
        end
    end)

    maxLvBox:GetPropertyChangedSignal("Text"):Connect(function()
        maxLvBox.Text = string.sub(string.gsub(maxLvBox.Text, "%D", ""), 1, 2)
    end)

    maxLvBox.FocusLost:Connect(function()
        local t = tonumber(maxLvBox.Text)
        if t then
            local nt = math.floor(t)
            if nt < 2 then
                nt = 2
            elseif nt > 10 then
                nt = 10
            end
            if nt ~= targetBondLevel then
                targetBondLevel = nt
                refreshUI()
                checkAndRotate()
            end
            maxLvBox.Text = tostring(nt)
        else
            maxLvBox.Text = tostring(targetBondLevel)
        end
    end)

    targetBox:GetPropertyChangedSignal("Text"):Connect(function()
        targetBox.Text = string.sub(string.gsub(targetBox.Text, "%D", ""), 1, 4)
        local t = tonumber(targetBox.Text)
        if t and t >= 1 then
            local nt = math.floor(t)
            if nt ~= targetWave then
                targetWave = nt
                lastClearAt = nil
                cycleTotal = 0
                cycleCount = 0
                refreshUI()
            end
        end
    end)

    summonBannerRow.Activated:Connect(function()
        bannerIdx += 1
        if bannerIdx > #banners then
            bannerIdx = 1
        end
        refreshUI()
    end)

    summonCountRow.Activated:Connect(function()
        countIdx += 1
        if countIdx > #counts then
            countIdx = 1
        end
        refreshUI()
    end)

    for i, b in ipairs(summonLuckBtns) do
        b.Activated:Connect(function()
            tierIdx = i
            refreshUI()
        end)
    end

    summonAutoRow.Activated:Connect(function()
        if summonOn then
            stopSummon("OFF")
        else
            startSummon()
        end
    end)
end)

pcall(function()
    battleConn = Net.Event("Battle").OnClientEvent:Connect(function(op, payload)
        pcall(onBattle, op, payload)
    end)
end)

getgenv()[CLEANUP_KEY] = cleanup

refreshUI()
