local ENV = (getgenv and getgenv()) or _G

local MONEY_SUFFIXES = { "", "K", "M", "B", "T", "QD", "QA", "SX", "SP", "OC", "NO", "DC", "UD", "DD", "TD", "QAD", "QID", "SOD", "SPD", "OCD", "NOD", "VG", "UVG", "DVG", "TVG", "QAVG", "QIVG", "SOVG", "SPVG", "OCVG", "NOVG", "TG", "UTG", "DTG", "TTG", "QATG", "QITG", "SOTG", "SPTG", "OCTG", "NOTG", "QAG", "UQAG", "DQAG", "TQAG", "QAQAG", "QIQAG", "SOQAG", "SPQAG", "OCQAG", "NOQAG", "QIG", "UQIG", "DQIG", "TQIG", "QAQIG", "QIQIG", "SOQIG", "SPQIG", "OCQIG", "NOQIG", "SOG", "USOG", "DSOG", "TSOG", "QASOG", "QISOG", "SOSOG", "SPSOG", "OCSOG", "NOSOG", "SPG", "USPG", "DSPG", "TSPG", "QASPG", "QISPG", "SOSPG", "SPSPG", "OCSPG", "NOSPG", "OCG", "UOCG", "DOCG", "TOCG", "QAOCG", "QIOCG", "SOOCG", "SPOCG", "OCOCG", "NOOCG", "NOG", "UNOG", "DNOG", "TNOG", "QANOG" }
local function fmtMoney(n)
	n = tonumber(n)
	if n == nil or n ~= n then return "0" end
	if n == math.huge then return "INF" end
	if n == -math.huge then return "-INF" end
	local sign = n < 0 and "-" or ""
	local a = math.abs(n)
	if a < 1000 then
		if a == math.floor(a) then return sign .. string.format("%.0f", a) end
		local s = string.format("%.2f", a)
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
		return sign .. s
	end
	local tier = math.floor(math.log10(a) / 3)
	if tier > #MONEY_SUFFIXES - 1 then tier = #MONEY_SUFFIXES - 1 end
	local val = a / (10 ^ (tier * 3))
	if val >= 999.995 and tier < #MONEY_SUFFIXES - 1 then
		tier += 1
		val /= 1000
	end
	local s = string.format("%.2f", val)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return sign .. s .. MONEY_SUFFIXES[tier + 1]
end

local LEV_LADDER = { 1, 5, 10, 20, 50, 75, 100 }

local function accountLevCap(level, hasPass)
	local cap = 1
	local ladder = {
		{ 120, 100 }, { 60, 75 }, { 50, 50 }, { 20, 20 },
		{ 10, 10 }, { 5, 5 }, { 1, 1 },
	}
	for _, row in ipairs(ladder) do
		if level >= row[1] then
			cap = row[2]
			break
		end
	end
	if hasPass then
		cap = math.max(cap, 100)
	end
	return cap
end

local function chooseLeverage(drawdown, buffer, cap)
	local safe = 0.9 / math.max(drawdown + buffer, 0.0001)
	local best = nil
	for _, lev in ipairs(LEV_LADDER) do
		if lev <= cap and lev <= safe then
			best = lev
		end
	end
	return best
end

local function scorePath(path, direction, cost, minHold)
	local peak, peakDt, worst = -math.huge, nil, 0
	for _, point in ipairs(path) do
		local signed = direction * point.log
		if signed < worst then
			worst = signed
		end
		if point.dt >= minHold and signed > peak then
			peak, peakDt = signed, point.dt
		end
	end
	if peakDt == nil then
		return nil
	end
	local drawdown = -worst
	local net = peak - cost
	local quality = 1 / (1 + drawdown / math.max(peak, 0.001))
	return {
		peak = peak,
		peakDt = peakDt,
		drawdown = drawdown,
		net = net,
		quality = quality,
		score = net - 0.35 * drawdown,
		rate = net / math.max(peakDt, 1),
	}
end

local PARAMS = {
	SMART = {
		scanEvery = 1,
		maxPos = 6,
		horizons = { 20, 40, 80, 120 },
		minNet = 0.006,
		costMult = 3,
		buffer = 0.004,
		opensPerScan = 1,
		sectorCap = 2,
		deployedCap = 0.30,
	},
	BLATANT = {
		scanEvery = 0.25,
		maxPos = 24,
		horizons = { 16, 25, 40 },
		minNet = 0.0035,
		costMult = 2,
		buffer = 0.0015,
		opensPerScan = 4,
		sectorCap = 4,
		deployedCap = 0.96,
	},
	OP = {
		scanEvery = 0.1,
		maxPos = 64,
		horizons = { 16, 20, 30, 45, 60 },
		minNet = 0.012,
		costMult = 2,
		buffer = 0.001,
		opensPerScan = 12,
		sectorCap = 12,
		deployedCap = 0.98,
		rateScore = true,
		refineTop = 32,
	},
}
local RATE_LIMIT_BACKOFF = 3
local ASSET_COOLDOWN = 6
local RETRY_GAP = 0.12

local function isCoolingDown(untilClock, nowClock)
	return untilClock ~= nil and nowClock < untilClock
end
local function expectedMultiple(ask, futureBid)
	if not ask or ask <= 0 or not futureBid then return 0 end
	return futureBid / ask
end
local function kindForMove(move) return move >= 0 and "call" or "put" end
local function cashReserve(nw)
	nw = math.max(tonumber(nw) or 0, 0)
	return math.max(nw * 0.35, math.min(2000000000, nw * 0.5))
end
local function optionsUnlocked(level, unlockLevel)
	return (tonumber(level) or 1) >= (tonumber(unlockLevel) or 15)
end
local function shortsUnlocked(level, unlockLevel)
	return (tonumber(level) or 1) >= (tonumber(unlockLevel) or 3)
end
local function nextUnlockText(level, shortsLevel, optionsLevel)
	level = tonumber(level) or 1
	shortsLevel = tonumber(shortsLevel) or 3
	optionsLevel = tonumber(optionsLevel) or 15
	if level < shortsLevel then return "SHORT LV" .. shortsLevel end
	if level < 5 then return "LEV5 LV5" end
	if level < 10 then return "LEV10 LV10" end
	if level < optionsLevel then return "OPT LV" .. optionsLevel end
	if level < 20 then return "LEV20 LV20" end
	if level < 25 then return "SLOTS LV25" end
	if level < 50 then return "LEV50 LV50" end
	if level < 60 then return "LEV75 LV60" end
	if level < 75 then return "SLOTS LV75" end
	if level < 120 then return "LEV100 LV120" end
	if level < 150 then return "SLOTS LV150" end
	return "ALL UNLOCKED"
end
local function vaultDepositAmount(cash, buffer, nw)
	if (tonumber(nw) or 0) < 1000000 then return 0 end
	cash = tonumber(cash) or 0
	buffer = tonumber(buffer) or 0
	if cash <= buffer * 1.2 then return 0 end
	local amount = math.floor((cash - buffer) * 0.5)
	if amount < 100 then return 0 end
	return amount
end
local function vaultWithdrawAmount(cash, buffer, balance)
	cash = tonumber(cash) or 0
	buffer = tonumber(buffer) or 0
	balance = tonumber(balance)
	if balance == nil or balance <= 0 then return 0 end
	if cash >= buffer * 0.5 then return 0 end
	local amount = math.floor(math.min(buffer - cash, balance))
	if amount < 1 then return 0 end
	return amount
end
local DESK_CORE_COSTS = {
	execution = {6000, 60000, 300000},
	margin = {18000, 150000},
	commission = {3500, 25000, 150000},
	treasury = {10000, 85000},
}
local function deskNextCost(costs, tier)
	if type(costs) ~= "table" then return nil end
	return tonumber(costs[(tonumber(tier) or 0) + 1])
end
local function deskBuyAllowed(cash, reserve, cost, spent, cap)
	cost = tonumber(cost)
	if cost == nil or cost <= 0 then return false end
	if (tonumber(cash) or 0) - cost < (tonumber(reserve) or 0) then return false end
	if (tonumber(spent) or 0) + cost > (tonumber(cap) or 0) then return false end
	return true
end
local function premiumAffordable(cash, premium, nw)
	return cash - premium >= cashReserve(nw) * 0.5
end
local function tableCount(t)
	if type(t) ~= "table" then return nil end
	local n = 0
	for _ in pairs(t) do n += 1 end
	return n
end

local function fundBlockers(blockers, label, fund)
	if fund == nil or fund == false then return end
	if type(fund) == "table" then
		for _, k in ipairs({"nav", "capital", "balance", "equity", "aum", "value", "total"}) do
			if fund[k] ~= nil then
				local n = tonumber(fund[k])
				if n == nil then table.insert(blockers, label .. "." .. k .. " unreadable")
				elseif n ~= 0 then table.insert(blockers, string.format("%s.%s %.0f", label, k, n)) end
			end
		end
		for _, k in ipairs({"holdings", "positions"}) do
			if fund[k] ~= nil then
				local c = tableCount(fund[k])
				if c == nil then table.insert(blockers, label .. "." .. k .. " unreadable")
				elseif c > 0 then table.insert(blockers, label .. "." .. k .. " " .. c) end
			end
		end
	elseif tonumber(fund) ~= nil then
		if tonumber(fund) ~= 0 then table.insert(blockers, label .. " " .. tostring(fund)) end
	else
		table.insert(blockers, label .. " unreadable")
	end
end
local function exposureBlockers(profile, state)
	local blockers = {}
	if type(profile) ~= "table" then return {"profile unreadable"} end
	local function numField(name)
		local v = profile[name]
		if v == nil then return end
		local n = tonumber(v)
		if n == nil then
			table.insert(blockers, name .. " unreadable")
		elseif n ~= 0 then
			table.insert(blockers, string.format("%s %.0f", name, n))
		end
	end
	numField("companyPortfolioValue")
	numField("memePortfolioValue")
	numField("companyFounderPortfolioValue")
	local bonds = profile.bonds
	if bonds ~= nil then
		if type(bonds) ~= "table" then
			table.insert(blockers, "bonds unreadable")
		else
			local holdings = bonds.holdings
			if holdings ~= nil then
				local c = tableCount(holdings)
				if c == nil then table.insert(blockers, "bonds.holdings unreadable")
				elseif c > 0 then table.insert(blockers, "bonds.holdings " .. c) end
			end
			for _, k in ipairs({"value", "total", "face", "balance"}) do
				local n = tonumber(bonds[k])
				if bonds[k] ~= nil and (n == nil or n ~= 0) then
					table.insert(blockers, "bonds." .. k .. " " .. tostring(bonds[k]))
				end
			end
			if holdings == nil then
				for k in pairs(bonds) do
					if k ~= "cash" and k ~= "value" and k ~= "total" and k ~= "face" and k ~= "balance" then
						table.insert(blockers, "bonds." .. tostring(k) .. " unreadable")
						break
					end
				end
			end
		end
	end
	local ch = profile.companyHoldings
	if ch ~= nil then
		local c = tableCount(ch)
		if c == nil then table.insert(blockers, "companyHoldings unreadable")
		elseif c > 0 then table.insert(blockers, "companyHoldings " .. c) end
	end
	local cs = profile.companyStocks
	if cs ~= nil then
		if type(cs) ~= "table" then
			table.insert(blockers, "companyStocks unreadable")
		else
			local recognized = false
			for _, k in ipairs({"holdings", "private"}) do
				if cs[k] ~= nil then
					recognized = true
					local c = tableCount(cs[k])
					if c == nil then table.insert(blockers, "companyStocks." .. k .. " unreadable")
					elseif c > 0 then table.insert(blockers, "companyStocks." .. k .. " " .. c) end
				end
			end

			if not recognized and cs.definitions == nil and (tableCount(cs) or 0) > 0 then
				table.insert(blockers, "companyStocks unreadable")
			end
		end
	end
	fundBlockers(blockers, "fund", profile.fund)
	fundBlockers(blockers, "fundHQ", profile.fundHQ)

	if state ~= nil then
		if type(state) ~= "table" then
			table.insert(blockers, "state unreadable")
		else
			fundBlockers(blockers, "State.fund", state.fund)
			local scs = state.companyStocks
			if scs ~= nil then
				if type(scs) ~= "table" then
					table.insert(blockers, "State.companyStocks unreadable")
				elseif scs.holdings ~= nil then
					local c = tableCount(scs.holdings)
					if c == nil then table.insert(blockers, "State.companyStocks.holdings unreadable")
					elseif c > 0 then table.insert(blockers, "State.companyStocks.holdings " .. c) end
				end
			end
			local bs = state.bondSnapshot
			if bs ~= nil then
				if type(bs) ~= "table" then
					table.insert(blockers, "State.bondSnapshot unreadable")
				else
					if bs.holdings ~= nil then
						local c = tableCount(bs.holdings)
						if c == nil then table.insert(blockers, "State.bondSnapshot.holdings unreadable")
						elseif c > 0 then table.insert(blockers, "State.bondSnapshot.holdings " .. c) end
					end
					if bs.value ~= nil then
						local n = tonumber(bs.value)
						if n == nil then table.insert(blockers, "State.bondSnapshot.value unreadable")
						elseif n ~= 0 then table.insert(blockers, string.format("State.bondSnapshot.value %.0f", n)) end
					end
				end
			end
			local mc = state.memeCoins
			if mc ~= nil then
				if type(mc) ~= "table" then
					table.insert(blockers, "State.memeCoins unreadable")
				elseif mc.holdings ~= nil then
					local c = tableCount(mc.holdings)
					if c == nil then table.insert(blockers, "State.memeCoins.holdings unreadable")
					elseif c > 0 then table.insert(blockers, "State.memeCoins.holdings " .. c) end
				end
			end
		end
	end
	return blockers
end
local function sumOptionsValue(options, valueFn)
	local total = 0
	for _, pos in ipairs(options or {}) do
		local v = nil
		if valueFn then
			local ok, r = pcall(valueFn, pos)
			if ok then v = tonumber(r) end
		end
		if v == nil then v = tonumber(pos.premium) end
		if v and v > 0 then total += v end
	end
	return total
end
local function killSwitchResetAllowed(err)
	return err ~= nil and err <= 0.01
end

if ENV._SAKIZU_TRADE_TEST then
	return {
		accountLevCap = accountLevCap,
		chooseLeverage = chooseLeverage,
		scorePath = scorePath,
		PARAMS = PARAMS,
		RATE_LIMIT_BACKOFF = RATE_LIMIT_BACKOFF,
		ASSET_COOLDOWN = ASSET_COOLDOWN,
		RETRY_GAP = RETRY_GAP,
		isCoolingDown = isCoolingDown,
		expectedMultiple = expectedMultiple,
		kindForMove = kindForMove,
		cashReserve = cashReserve,
		premiumAffordable = premiumAffordable,
		tableCount = tableCount,
		exposureBlockers = exposureBlockers,
		sumOptionsValue = sumOptionsValue,
		killSwitchResetAllowed = killSwitchResetAllowed,
		optionsUnlocked = optionsUnlocked,
		shortsUnlocked = shortsUnlocked,
		nextUnlockText = nextUnlockText,
		vaultDepositAmount = vaultDepositAmount,
		vaultWithdrawAmount = vaultWithdrawAmount,
		DESK_CORE_COSTS = DESK_CORE_COSTS,
		deskNextCost = deskNextCost,
		deskBuyAllowed = deskBuyAllowed,
	}
end

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

for _, k in ipairs({"_SAKIZU_MASTER_CLEANUP","_SAKIZU_TRADE_CLEANUP","_SAKIZU_OPTAUTO_CLEANUP","_SAKIZU_UPGBOT_CLEANUP","_SAKIZU_EMPIRE_CLEANUP"}) do
	if ENV[k] then pcall(ENV[k]); ENV[k] = nil end
end

local alive = true
local mode = "SMART"
local auto = false
local capitalPct = 2

local State, Config, PriceEngine, MarketClock, Options
local ready = false
local statusText = "loading..."
local topText = "-"
local managed = {}
local sessionPnl, wins, losses = 0, 0, 0
local oracleErrSum, oracleSamples = 0, 0
local killSwitch = false
local fullAuto = false
local autoAscension = true
local ascending = false
local ascendCooldownUntil = 0
local ascendBlockReason = nil
local directAscendFails = 0
local ascendFallback = false
local pendingOpens = {}
local rateLimitUntil = 0
local assetCooldownUntil = {}
local masterOn = false
local ascendingFreeze = false
local optManaged = {}
local optStats = {buy=0,sell=0,pnl=0}
local upgradeDone = false
local deskSpentTotal = 0
local deskCapTotal = nil
local upgradeRunning = false
local adoptOptions, upgradeOnce
local function noteSlowDown(err)
	if string.find(string.lower(tostring(err)), "slow down") then
		rateLimitUntil = os.clock() + RATE_LIMIT_BACKOFF

		return true
	end
	return false
end
local function canEnter()
	return masterOn and not ascendingFreeze and not ascending and os.clock() >= rateLimitUntil
end
local function safeModule(name, fn)
	local ok, result, extra = pcall(fn)
	if not ok then  return nil end
	return result, extra
end

local function oracleErr()
	if oracleSamples == 0 then
		return nil
	end
	return oracleErrSum / oracleSamples
end

local guiParent
do
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and hui then
		guiParent = hui
	else
		local ok2, core = pcall(function()
			return game:GetService("CoreGui")
		end)
		guiParent = (ok2 and core) or LocalPlayer:WaitForChild("PlayerGui", 10)
	end
end

local old = guiParent and guiParent:FindFirstChild("SakizuEmpire")
if old then
	old:Destroy()
end

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local FAINT = Color3.fromRGB(90, 90, 90)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local TERM = Color3.fromRGB(120, 255, 150)
local PX = Enum.Font.Arcade
local CLEAN = Enum.Font.Gotham
local CLEANB = Enum.Font.GothamBold
local MONO = Enum.Font.Code

local guiConns = {}
local function guiConnect(conn) table.insert(guiConns, conn) return conn end

local gui = Instance.new("ScreenGui")
gui.Name = "SakizuEmpire"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = guiParent

local root = Instance.new("Frame")
root.Name = "Root"
root.Size = UDim2.fromOffset(240, 340)
root.Position = UDim2.fromOffset(20, 120)
root.BackgroundColor3 = DARK
root.BorderColor3 = LINE
root.BorderSizePixel = 2
root.Active = true
root.Draggable = false
root.Parent = gui

local accent = Instance.new("Frame")
accent.Name = "Accent"
accent.Size = UDim2.new(1, 0, 0, 2)
accent.BackgroundColor3 = WHITE
accent.BorderSizePixel = 0
accent.Parent = root

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 30)
header.Position = UDim2.fromOffset(0, 2)
header.BackgroundColor3 = HEAD
header.BorderSizePixel = 0
header.Parent = root

local headLine = Instance.new("Frame")
headLine.Size = UDim2.new(1, 0, 0, 1)
headLine.Position = UDim2.fromOffset(0, 30)
headLine.BackgroundColor3 = LINE
headLine.BorderSizePixel = 0
headLine.Parent = header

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

local UserInputService = game:GetService("UserInputService")
local function makeDraggable(obj, handle, excludeRightPx)
	local dragging, dragStart, startPos = false, nil, nil
	local handles = type(handle) == "table" and handle or { handle }
	for _, h in ipairs(handles) do
	guiConnect(h.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
		if excludeRightPx and input.Position.X >= obj.AbsolutePosition.X + obj.AbsoluteSize.X - excludeRightPx then return end
		dragging, dragStart, startPos = true, input.Position, obj.Position
	end))
	end
	guiConnect(UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
		local d = input.Position - dragStart
		obj.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end))
	guiConnect(UserInputService.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then dragging = false end
	end))
end
makeDraggable(root, { header, title, mark }, 52)

local floatBtn = Instance.new("TextButton")
floatBtn.Name = "FloatIcon"
floatBtn.Size = UDim2.fromOffset(44, 44)
floatBtn.Position = UDim2.fromOffset(20, 120)
floatBtn.BackgroundColor3 = DARK
floatBtn.BorderColor3 = LINE
floatBtn.BorderSizePixel = 2
floatBtn.Text = "S"
floatBtn.Font = PX
floatBtn.TextSize = 20
floatBtn.TextColor3 = WHITE
floatBtn.Visible = false
floatBtn.Active = true
floatBtn.Draggable = false
floatBtn.Parent = gui

local floatAccent = Instance.new("Frame")
floatAccent.Size = UDim2.new(1, 0, 0, 2)
floatAccent.BackgroundColor3 = WHITE
floatAccent.BorderSizePixel = 0
floatAccent.Parent = floatBtn

makeDraggable(floatBtn, floatBtn, nil)
local floatDownPos = nil
guiConnect(floatBtn.InputBegan:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		floatDownPos = floatBtn.AbsolutePosition
	end
end))
guiConnect(floatBtn.MouseButton1Click:Connect(function()
	if floatDownPos and (floatBtn.AbsolutePosition - floatDownPos).Magnitude < 8 then
		root.Visible = true
		floatBtn.Visible = false
	end
	floatDownPos = nil
end))

guiConnect(titleBtn("-", -52).MouseButton1Click:Connect(function()
	root.Visible = false
	floatBtn.Position = root.Position
	floatBtn.Visible = true
end))

local guiHidden, prevRootVisible, prevFloatVisible = false, true, false
guiConnect(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.KeyCode ~= Enum.KeyCode.RightShift then return end
	if gameProcessed then return end
	if UserInputService:GetFocusedTextBox() then return end
	if not alive then return end
	if guiHidden then
		root.Visible, floatBtn.Visible = prevRootVisible, prevFloatVisible
		guiHidden = false
	else
		prevRootVisible, prevFloatVisible = root.Visible, floatBtn.Visible
		root.Visible, floatBtn.Visible = false, false
		guiHidden = true
	end
end))
local function totalCleanup()
	alive = false
	auto = false
	masterOn = false
	fullAuto = false
	autoAscension = false
	ascending = false
	ascendingFreeze = false
	for _, c in ipairs(guiConns) do pcall(function() c:Disconnect() end) end
	table.clear(guiConns)
	if gui then gui:Destroy() end
end
guiConnect(titleBtn("x", -26).MouseButton1Click:Connect(totalCleanup))
ENV._SAKIZU_MASTER_CLEANUP = totalCleanup

local function toggleRow(y, text, stateW, stateText)
	local row = Instance.new("TextButton")
	row.Size = UDim2.new(1, -20, 0, 28)
	row.Position = UDim2.fromOffset(10, y)
	row.BackgroundTransparency = 1
	row.BackgroundColor3 = ROWHL
	row.BorderSizePixel = 0
	row.Text = ""
	row.Parent = root
	local rowAccent = Instance.new("Frame")
	rowAccent.Size = UDim2.fromOffset(3, 28)
	rowAccent.BackgroundColor3 = WHITE
	rowAccent.BorderSizePixel = 0
	rowAccent.Visible = false
	rowAccent.Parent = row
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(18, 18)
	box.Position = UDim2.fromOffset(8, 5)
	box.BackgroundColor3 = DARK
	box.BorderColor3 = Color3.fromRGB(120, 120, 120)
	box.BorderSizePixel = 2
	box.Parent = row
	local inner = Instance.new("Frame")
	inner.Size = UDim2.fromOffset(8, 8)
	inner.Position = UDim2.fromOffset(5, 5)
	inner.BackgroundColor3 = WHITE
	inner.BorderSizePixel = 0
	inner.Visible = false
	inner.Parent = box
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -34 - stateW, 1, 0)
	label.Position = UDim2.fromOffset(34, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = PX
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = WHITE
	label.Parent = row
	local state = Instance.new("TextLabel")
	state.Size = UDim2.fromOffset(stateW, 28)
	state.Position = UDim2.new(1, -stateW - 6, 0, 0)
	state.BackgroundTransparency = 1
	state.Text = stateText
	state.Font = PX
	state.TextSize = 11
	state.TextXAlignment = Enum.TextXAlignment.Right
	state.TextColor3 = FAINT
	state.Parent = row
	return row, rowAccent, inner, state
end

local leverBtn, leverAccent, leverInner, leverState = toggleRow(40, "Smart Trade", 76, "OFF")
local ascBtn, ascAccent, ascInner, ascState = toggleRow(74, "Auto Ascension", 76, "ON")

local termBox = Instance.new("Frame")
termBox.Name = "TerminalNotify"
termBox.Size = UDim2.new(1, -20, 0, 42)
termBox.Position = UDim2.fromOffset(10, 108)
termBox.BackgroundColor3 = Color3.fromRGB(5, 10, 7)
termBox.BorderColor3 = LINE
termBox.BorderSizePixel = 1
termBox.Parent = root

local notifyLabel = Instance.new("TextLabel")
notifyLabel.Size = UDim2.new(1, -14, 1, -8)
notifyLabel.Position = UDim2.fromOffset(7, 4)
notifyLabel.BackgroundTransparency = 1
notifyLabel.TextColor3 = TERM
notifyLabel.Font = MONO
notifyLabel.TextSize = 12
notifyLabel.TextXAlignment = Enum.TextXAlignment.Left
notifyLabel.TextYAlignment = Enum.TextYAlignment.Top
notifyLabel.TextWrapped = true
notifyLabel.Text = "> READY_"
notifyLabel.Parent = termBox
local function setNotify(t) notifyLabel.Text = "> " .. tostring(t) .. "_" end

local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -20, 0, 1)
divider.Position = UDim2.fromOffset(10, 156)
divider.BackgroundColor3 = LINE
divider.BorderSizePixel = 0
divider.Parent = root

local statVals = {}
local function statRow(y, key, label)
	local k = Instance.new("TextLabel")
	k.Size = UDim2.fromOffset(72, 18)
	k.Position = UDim2.fromOffset(10, y)
	k.BackgroundTransparency = 1
	k.Text = label
	k.Font = CLEAN
	k.TextSize = 11
	k.TextXAlignment = Enum.TextXAlignment.Left
	k.TextColor3 = GREY
	k.Parent = root
	local v = Instance.new("TextLabel")
	v.Size = UDim2.new(1, -92, 0, 18)
	v.Position = UDim2.fromOffset(82, y)
	v.BackgroundTransparency = 1
	v.Text = "-"
	v.Font = CLEANB
	v.TextSize = 11
	v.TextXAlignment = Enum.TextXAlignment.Right
	v.TextColor3 = WHITE
	v.Parent = root
	statVals[key] = v
	return v
end

statRow(162, "level", "Level")
statRow(181, "cash", "Cash")
statRow(200, "pos", "Positions")
statRow(219, "pnl", "Session PnL")
statRow(238, "asc", "Ascension")
statRow(257, "oracle", "Oracle err")
statRow(276, "top", "Top")
statVals.asc.TextSize = 10
statVals.top.TextSize = 10

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -20, 0, 34)
statusLabel.Position = UDim2.fromOffset(10, 297)
statusLabel.BackgroundTransparency = 1
statusLabel.TextColor3 = GREY
statusLabel.Font = CLEAN
statusLabel.TextSize = 11
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.TextWrapped = true
statusLabel.Parent = root

local function deployedMargin()
	local total = 0
	for _, pos in ipairs(State.profile.positions or {}) do
		total += math.abs(pos.qty or 0) * (pos.avg or 0) / math.max(pos.lev or 1, 1)
	end
	return total
end

local function refreshGui()
	local leverOn = masterOn and not killSwitch
	leverState.Text = killSwitch and "KILL" or (masterOn and "ON" or "OFF")
	leverState.TextColor3 = leverOn and WHITE or FAINT
	leverAccent.Visible = leverOn
	leverInner.Visible = leverOn
	leverBtn.BackgroundTransparency = leverOn and 0 or 1
	ascState.Text = autoAscension and "ON" or "OFF"
	ascState.TextColor3 = autoAscension and WHITE or FAINT
	ascAccent.Visible = autoAscension
	ascInner.Visible = autoAscension
	ascBtn.BackgroundTransparency = autoAscension and 0 or 1
	local profile = State and State.profile
	local cash = profile and math.floor(profile.cash or 0) or 0
	local level = profile and profile.level or 0
	local streak = profile and profile.winStreak or 0
	local err = oracleErr()
	local ascText = "-"
	if profile and Config then
		local req = Config.rebirthRequirement(profile)
		local nw = State.netWorth and State.netWorth() or (profile.cash or 0)
		ascText = string.format("ASC %d NW %s/%s (%.0f%%)",
			profile.rebirths or 0, fmtMoney(nw), fmtMoney(req), req > 0 and nw / req * 100 or 0)
	end
	local depPct = 0
	if profile then
		local eq = (profile.cash or 0) + deployedMargin()
		depPct = eq > 0 and deployedMargin() / eq * 100 or 0
	end
	statVals.level.Text = string.format("%d   streak %d   %s", level, streak, nextUnlockText(level, Config and Config.UNLOCKS and Config.UNLOCKS.SHORTS_LEVEL, Config and Config.UNLOCKS and Config.UNLOCKS.OPTIONS_LEVEL))
	statVals.cash.Text = fmtMoney(cash)
	statVals.pos.Text = string.format("%d   dep %.0f%%", profile and #(profile.positions or {}) or 0, depPct)
	statVals.pnl.Text = (sessionPnl >= 0 and "+" or "") .. fmtMoney(sessionPnl) .. string.format("   W/L %d/%d", wins, losses)
	statVals.asc.Text = ascText
	statVals.oracle.Text = string.format("%s (%d)", err and string.format("%.3f%%", err * 100) or "-", oracleSamples)
	statVals.top.Text = topText
	statusLabel.Text = statusText
end

leverBtn.MouseButton1Click:Connect(function()
	if not masterOn and not ready then
		statusText = "waiting for ready, Smart Trade cannot turn ON yet"

		setNotify("NOT READY")
		refreshGui()
		return
	end
	masterOn = not masterOn
	fullAuto = masterOn
	auto = masterOn
	if masterOn then
		ascending = false
		ascendingFreeze = false
		if killSwitch then
			local e = oracleErr()
			if killSwitchResetAllowed(e) then
				killSwitch = false

			else

				auto = false
			end
		end
		local level = State and State.profile and State.profile.level or 1
		if level >= 10 then mode, capitalPct = "OP", 15
		elseif level >= 5 then mode, capitalPct = "BLATANT", 4
		else mode, capitalPct = "SMART", 2 end
		statusText = "SMART TRADE ON LV " .. level .. " mode " .. mode

		setNotify("SMART TRADE ON")
		if State and State.profile and Config then

		end
		if adoptOptions then adoptOptions() end
		if not upgradeDone and upgradeOnce and not upgradeRunning then
			upgradeRunning = true
			task.spawn(function()
				local ok, why = safeModule("upgradeOnce", upgradeOnce)
				upgradeRunning = false
				if ok or why == "cap" then upgradeDone = true end
			end)
		end
	else
		statusText = "SMART TRADE OFF, exits still managed"

		setNotify("SMART TRADE OFF")
	end
	refreshGui()
end)

ascBtn.MouseButton1Click:Connect(function()
	autoAscension = not autoAscension
	if autoAscension then
		statusText = masterOn and "Auto Ascension ON, eligible when target reached" or "Auto Ascension ON, waiting for Smart Trade"
		setNotify("AUTO ASCENSION ON")
	else
		statusText = ascending and "Auto Ascension OFF, harvest aborting before rebirth" or "Auto Ascension OFF, trading continues"
		setNotify("AUTO ASCENSION OFF")
	end
	refreshGui()
end)

refreshGui()

task.spawn(function()
	local playerScripts = LocalPlayer:WaitForChild("PlayerScripts", 15)
	local client = playerScripts and playerScripts:WaitForChild("Client", 15)
	local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 15)
	if not client or not shared then
		statusText = "game modules not found"
		refreshGui()
		return
	end
	local okState, stateMod = pcall(require, client:WaitForChild("State", 15))
	local okConfig, configMod = pcall(require, shared:WaitForChild("Config", 15))
	local okPrice, priceMod = pcall(require, shared:WaitForChild("PriceEngine", 15))
	local okClock, clockMod = pcall(require, shared:WaitForChild("MarketClock", 15))
	local okOpt, optMod = pcall(require, shared:WaitForChild("Options", 15))
	if not (okState and okConfig and okPrice and okClock) then
		statusText = "core module require failed"
		refreshGui()
		return
	end
	State, Config, PriceEngine, MarketClock = stateMod, configMod, priceMod, clockMod
	Options = okOpt and optMod or nil

	local deadline = os.clock() + 30
	while alive and not (State.profile and State.profile.seed) and os.clock() < deadline do
		task.wait(0.5)
	end
	if not (State.profile and State.profile.seed) then
		statusText = "no profile/seed yet, join the game first"
		refreshGui()
		return
	end
	ready = true
	statusText = "ready, seed ok, turn on Smart Trade"

	refreshGui()
end)

local function feeRate()
	local ok, rate = pcall(Config.feeRateFor, State.profile, State.passes)
	if ok and tonumber(rate) then
		return rate
	end
	return 0.001
end

local function heldIds()
	local held = {}
	for _, pos in ipairs(State.profile.positions or {}) do
		held[pos.id] = true
	end
	return held
end

local function managedMargin()
	local total = 0
	for _, info in pairs(managed) do
		total += info.margin or 0
	end
	return total
end

local scanCount = 0
local bestAdjRate = 0

local function scanCandidates(params)
	local seed = State.profile.seed
	local nowGame = State.now()
	local level = State.profile.level or 1
	local held = heldIds()
	local heldCount = {}
	for _, pos in ipairs(State.profile.positions or {}) do
		heldCount[pos.id] = (heldCount[pos.id] or 0) + 1
	end
	local assets = PriceEngine.listedAssets(seed, nowGame) or Config.ASSETS
	local cost = 2 * feeRate()
	local coarse = {}

	for _, asset in ipairs(assets) do
		if (heldCount[asset.id] or 0) < 2 and not isCoolingDown(assetCooldownUntil[asset.id], os.clock())
			and not asset.requiredPass and not asset.exchange
			and (asset.class == "stock" or asset.class == "etf" or asset.class == "crypto") then
			local price0 = PriceEngine.tradePrice(seed, asset, nowGame)
			if price0 and price0 > 0 and MarketClock.isOpen(Config.clockKey(asset), nowGame) then
				local bestMove, bestHorizon = 0, nil
				for _, horizon in ipairs(params.horizons) do
					local tExit = nowGame + horizon * Config.TIME_SCALE
					if MarketClock.isOpen(Config.clockKey(asset), tExit) then
						local price1 = PriceEngine.priceAt(seed, asset, tExit)
						if price1 and price1 > 0 then
							local move = math.log(price1 / price0)
							if math.abs(move) > math.abs(bestMove) then
								bestMove, bestHorizon = move, horizon
							end
						end
					end
				end
				if bestHorizon and math.abs(bestMove) > cost then
					table.insert(coarse, {
						asset = asset, price0 = price0,
						move = bestMove, horizon = bestHorizon,
					})
				end
			end
		end
	end

	table.sort(coarse, function(a, b)
		return math.abs(a.move) / a.horizon > math.abs(b.move) / b.horizon
	end)

	local refined = {}
	local bestRejected = nil
	for i = 1, math.min(#coarse, params.refineTop or 14) do
		local c = coarse[i]
		local direction = c.move >= 0 and 1 or -1
		if direction == 1 or shortsUnlocked(level, Config.UNLOCKS and Config.UNLOCKS.SHORTS_LEVEL) then
			local path = {}
			local samples = 24
			for s = 1, samples do
				local dt = c.horizon * s / samples
				local price = PriceEngine.priceAt(seed, c.asset, nowGame + dt * Config.TIME_SCALE)
				if price and price > 0 then
					table.insert(path, { dt = dt, log = math.log(price / c.price0) })
				end
			end
			local scored = scorePath(path, direction, cost, 16)
			if scored and (not bestRejected or scored.net > bestRejected.net) then
				bestRejected = { id = c.asset.id, direction = direction, net = scored.net }
			end
			if scored then
				local equity = (State.profile.cash or 0) + deployedMargin()
				local levEst = chooseLeverage(scored.drawdown, params.buffer,
					accountLevCap(level, State.passes and State.passes.LEVERAGE_MAX)) or 1
				local notional = equity * capitalPct / 100 * levEst
				local shares = c.asset.shares or 0
				local impact = 0
				if shares > 0 and c.price0 > 0 then
					local splitF = (PriceEngine.splitFactorAt and PriceEngine.splitFactorAt(seed, c.asset, nowGame)) or 1
					local ratio = notional / (shares * 1000000 * c.price0 * splitF)
					if ratio >= 0.0003 then
						impact = math.min(0.033, ratio * 10) * ((Config.slippageFactor and Config.slippageFactor(State.profile)) or 1)
					end
				end
				scored.impact = impact
				scored.adjNet = scored.net - impact
				scored.adjRate = scored.adjNet / math.max(scored.peakDt, 1) * (0.65 + 0.35 * scored.quality)
			end
			if scored and scored.adjNet >= math.max(params.minNet, params.costMult * cost)
				and scored.peak >= scored.drawdown * 1.5 + cost then
				scored.asset = c.asset
				scored.price0 = c.price0
				scored.direction = direction
				scored.horizon = c.horizon
				table.insert(refined, scored)
			end
		end
	end

	table.sort(refined, function(a, b)
		if params.rateScore then
			return (a.adjRate or a.rate) > (b.adjRate or b.rate)
		end
		return a.score > b.score
	end)
	return refined, bestRejected
end

local function openCandidate(cand, params)
	local profile = State.profile
	local cash = profile.cash or 0
	local equity = cash + deployedMargin()
	local margin = equity * capitalPct / 100 * math.clamp(0.75 + 0.5 * (cand.quality or 0.5), 0.8, 1.25)
	local cap = accountLevCap(profile.level or 1, State.passes and State.passes.LEVERAGE_MAX)
	local lev = chooseLeverage(cand.drawdown, params.buffer, cap)
	if not lev then
		return false, "leverage not safe"
	end

	margin = math.max(margin, 550 / lev)
	margin = math.min(margin, cash * 0.9)
	if margin * lev < 500 or margin <= 0 then
		return false, "margin too small"
	end
	local fresh = PriceEngine.tradePrice(State.profile.seed, cand.asset, State.now())
	if fresh and fresh > 0 then
		cand.price0 = fresh
	end

	local shares = cand.asset.shares or 0
	if shares > 0 then
		local splitF = (PriceEngine.splitFactorAt and PriceEngine.splitFactorAt(State.profile.seed, cand.asset, State.now())) or 1
		local maxNotional = 0.001 * shares * 1000000 * cand.price0 * splitF
		local capMargin = maxNotional / lev
		if capMargin < margin then
			margin = capMargin
			cand.scaled = true
		end
	end
	if margin * lev < 500 or margin <= 0 then
		return false, "scaled size too small"
	end
	local qty = margin * lev / cand.price0
	local tpPrice = cand.price0 * math.exp(cand.direction * (cand.peak + 0.001))
	local slAdverse = math.min(math.max(cand.drawdown * 1.5 + 0.002, 0.004), 0.9 / lev * 0.9)
	local slPrice = cand.price0 * math.exp(-cand.direction * slAdverse)
	local function tryOpen(withTp, withSl)
		return State.trade({
			action = "open",
			id = cand.asset.id,
			qty = qty,
			direction = cand.direction,
			lev = lev,
			maxOrder = false,
			tp = withTp and tpPrice or nil,
			sl = withSl and slPrice or nil,
		})
	end
	local result = tryOpen(true, true)
	if type(result) == "table" and not result.ok
		and string.find(string.lower(tostring(result.err)), "sl must") then

		while os.clock() < rateLimitUntil do task.wait(0.2) end
		task.wait(RETRY_GAP)
		result = tryOpen(true, false)
	end
	if type(result) == "table" and not result.ok
		and string.find(string.lower(tostring(result.err)), "tp must") then

		while os.clock() < rateLimitUntil do task.wait(0.2) end
		task.wait(RETRY_GAP)
		result = tryOpen(false, false)
	end
	if type(result) ~= "table" or not result.ok then
		local err = type(result) == "table" and tostring(result.err) or "no reply"
		if string.find(string.lower(err), "slow down") then
			noteSlowDown(err)
			assetCooldownUntil[cand.asset.id] = os.clock() + ASSET_COOLDOWN
		end

		return false, err
	end
	if result.queued then
		table.insert(pendingOpens, {
			id = cand.asset.id, direction = cand.direction, lev = lev,
			openedAt = os.clock(), peakDt = cand.peakDt,
			predPeak = cand.peak, margin = margin,
		})

		return true, "queued"
	end
	local fill = tonumber(result.price)
	if fill and fill > 0 then
		local predNow = PriceEngine.priceAt(State.profile.seed, cand.asset, State.now()) or cand.price0
		local err = math.abs(math.log(fill / predNow))
		oracleErrSum += err
		oracleSamples += 1
		if oracleSamples >= 3 and oracleErr() > 0.01 then
			killSwitch = true
			auto = false
			statusText = "KILL SWITCH oracle error " .. string.format("%.3f%%", (oracleErr() or 0) * 100)

		end
	end
	local key = cand.asset.id .. "|" .. cand.direction .. "|" .. lev
	managed[key] = {
		id = cand.asset.id,
		direction = cand.direction,
		lev = lev,
		openedAt = os.clock(),
		exitAt = os.clock() + cand.peakDt,
		predPeak = cand.peak,
		margin = margin,
	}

	return true, "ok"
end

local function findPosition(info)
	for index, pos in ipairs(State.profile.positions or {}) do
		local side = (pos.qty or 0) >= 0 and 1 or -1
		if pos.id == info.id and side == info.direction and pos.lev == info.lev then
			return index, pos
		end
	end
	return nil, nil
end

local function closeManaged(key, info, reason)
	local index, pos = findPosition(info)
	if not index then
		managed[key] = nil
		return
	end
	local result = State.trade({
		action = "close",
		index = index,
		fraction = 1,
		expectedAssetId = pos.id,
		expectedSide = (pos.qty or 0) >= 0 and 1 or -1,
		expectedLev = pos.lev,
	})
	if type(result) == "table" and result.ok and not result.queued then
		local pnl = tonumber(result.netPnl or result.pnl) or 0
		sessionPnl += pnl
		if pnl > 0 then
			wins += 1
		elseif pnl < 0 then
			losses += 1
		end

		managed[key] = nil
	elseif type(result) == "table" and result.queued then

		info.exitAt = os.clock() + 5
	else
		local err = type(result) == "table" and tostring(result.err) or "no reply"
		noteSlowDown(err)

		info.exitAt = os.clock() + 2
		info.nextCloseAt = os.clock() + 2
	end
end

local function manageExits()
	local nowClock = os.clock()
	if nowClock < rateLimitUntil then return end
	for key, info in pairs(managed) do
		if info.nextCloseAt and nowClock < info.nextCloseAt then continue end
		local hold = nowClock - info.openedAt
		if nowClock >= info.exitAt then
			closeManaged(key, info, "peak")
		elseif hold >= 16 then

			local seed = State.profile.seed
			local asset = PriceEngine.resolveAsset(seed, info.id)
			if asset then
				local nowGame = State.now()
				local priceNow = PriceEngine.priceAt(seed, asset, nowGame)
				local remain = math.max(info.exitAt - nowClock, 0)
				local priceExit = PriceEngine.priceAt(seed, asset, nowGame + remain * Config.TIME_SCALE)
				if priceNow and priceExit and priceNow > 0 and priceExit > 0 then
					local remainMove = info.direction * math.log(priceExit / priceNow)
					if remainMove < -0.006 then
						closeManaged(key, info, "reversal")
					end
				end
			end
		end
	end
end

local function optScan()
	if not optionsUnlocked(State.profile.level, Config.UNLOCKS and Config.UNLOCKS.OPTIONS_LEVEL) then return {} end
	local seed = State.profile.seed
	local nowGame = State.now()
	local assets = PriceEngine.listedAssets(seed, nowGame) or Config.ASSETS
	local results = {}
	for _, asset in ipairs(assets) do
		if Options.isEligible(asset) then
			local price0 = PriceEngine.tradePrice(seed, asset, nowGame)
			if price0 and price0 > 0 and MarketClock.isOpen(Config.clockKey(asset), nowGame) then
				local bestMove, bestDt = 0, nil
				for _, dt in ipairs({30, 45, 60, 90, 120}) do
					local p1 = PriceEngine.priceAt(seed, asset, nowGame + dt * Config.TIME_SCALE)
					if p1 and p1 > 0 then
						local move = math.log(p1 / price0)
						if math.abs(move) > math.abs(bestMove) then bestMove, bestDt = move, dt end
					end
				end
				if bestDt and math.abs(bestMove) >= 0.03 then
					local chain = Options.chain(seed, asset, nowGame)
					if chain and chain.expiries[1] then
						local exp = chain.expiries[1]
						local kind = kindForMove(bestMove)
						local peakGame = nowGame + bestDt * Config.TIME_SCALE
						local spotFuture = PriceEngine.priceAt(seed, asset, peakGame)
						local volFuture = Options.totalVol(seed, asset, peakGame, exp.at)
						for _, row in ipairs(exp.rows) do
							local q = kind == "call" and row.call or row.put
							if q and q.ask > 0 and spotFuture then
								local theoFuture = Options.theoretical(kind, spotFuture, row.strike, volFuture)
								if theoFuture then
									local futureBid = math.max(theoFuture * (1 - Config.OPTIONS.SPREAD), 0)
									table.insert(results, {
										id = asset.id, kind = kind, strike = row.strike,
										expiry = exp.at, expDays = exp.days, ask = q.ask,
										spot = price0, move = bestMove, dt = bestDt,
										futureBid = futureBid, mult = expectedMultiple(q.ask, futureBid),
										premium1 = q.ask * Config.OPTIONS.CONTRACT_SIZE,
										profit250 = (futureBid - q.ask) * Config.OPTIONS.CONTRACT_SIZE * Config.OPTIONS.MAX_CONTRACTS,
									})
								end
							end
						end
					end
				end
			end
		end
	end
	table.sort(results, function(a, b) return a.profit250 > b.profit250 end)
	return results
end
local function findOptionIndex(m)
	local opts = State.profile.options or {}
	for i = #opts, 1, -1 do
		local pos = opts[i]
		if pos.id == m.id and pos.kind == m.kind and pos.strike == m.strike and pos.expiry == m.expiry then
			return i, pos
		end
	end
	return nil, nil
end
local function sellOptManaged(m)
	local idx, pos = findOptionIndex(m)
	if not idx then

		return true
	end
	local result = State.sellOption(idx, pos.contracts, pos)
	if type(result) == "table" and result.ok then
		optStats.sell += 1
		optStats.pnl += tonumber(result.pnl) or 0

		setNotify("OPT SELL OK " .. m.id .. " pnl " .. fmtMoney(tonumber(result.pnl) or 0))
		return true
	else
		local e = type(result) == "table" and tostring(result.err) or "no reply"
		noteSlowDown(e)

		m.sellAt = os.clock() + 3
		table.insert(optManaged, m)
		return false
	end
end
adoptOptions = function()
	if not (State and State.profile) then return end
	local adopted = 0
	for _, pos in ipairs(State.profile.options or {}) do
		local known = false
		for _, m in ipairs(optManaged) do
			if m.id == pos.id and m.kind == pos.kind and m.strike == pos.strike and m.expiry == pos.expiry then known = true end
		end
		if not known then
			table.insert(optManaged, {id = pos.id, kind = pos.kind, strike = pos.strike,
				expiry = pos.expiry, sellAt = os.clock() + 30})
			adopted += 1
		end
	end
end
local function sellAllOptions(reason)
	for i = #optManaged, 1, -1 do
		if not alive or not masterOn or (reason == "ascend" and not autoAscension) then return end
		local m = table.remove(optManaged, i)
		sellOptManaged(m)
		task.wait(0.3)
	end

	if reason == "ascend" and alive and masterOn and autoAscension then
		adoptOptions()
		for i = #optManaged, 1, -1 do
			if not alive or not masterOn or not autoAscension then return end
			local m = table.remove(optManaged, i)
			sellOptManaged(m)
			task.wait(0.3)
		end
	end
end
task.spawn(function()
	while alive do
		if ready and State and State.profile and Options then
			safeModule("options", function()
				for i = #optManaged, 1, -1 do
					if os.clock() >= optManaged[i].sellAt and os.clock() >= rateLimitUntil then
						local m = table.remove(optManaged, i)
						sellOptManaged(m)
						task.wait(0.3)
					end
				end
				if canEnter() and not killSwitch
					and optionsUnlocked(State.profile.level, Config.UNLOCKS and Config.UNLOCKS.OPTIONS_LEVEL)
					and #(State.profile.options or {}) < (Config.OPTIONS.MAX_OPEN or 12) then
					local results = optScan()
					local heldKeys = {}
					for _, pos in ipairs(State.profile.options or {}) do
						heldKeys[pos.id .. pos.kind .. tostring(pos.strike)] = true
					end
					local boughtThisScan = 0
					for _, r in ipairs(results or {}) do
						if boughtThisScan >= 4 then break end
						if not canEnter() then break end
						if #(State.profile.options or {}) >= (Config.OPTIONS.MAX_OPEN or 12) then break end
						if r.profit250 >= 50000 and (r.mult >= 1.8 or (r.profit250 >= 5000000 and r.mult >= 1.10))
							and not heldKeys[r.id .. r.kind .. tostring(r.strike)] then
							local premiumEst = r.premium1 * Config.OPTIONS.MAX_CONTRACTS
							local nw = State.netWorth and State.netWorth() or 0
							if not premiumAffordable(State.profile.cash or 0, premiumEst, nw) then

								continue
							end
							local result = State.buyOption({id = r.id, kind = r.kind, strike = r.strike,
								expiry = r.expiry, contracts = Config.OPTIONS.MAX_CONTRACTS})
							if type(result) == "table" and result.ok then
								optStats.buy += 1
								table.insert(optManaged, {id = r.id, kind = r.kind, strike = r.strike,
									expiry = r.expiry, sellAt = os.clock() + r.dt})

								setNotify(string.format("OPT BUY OK %s %s sell %ds", r.id, r.kind, r.dt))
							else
								local e = type(result) == "table" and tostring(result.err) or "no reply"
								noteSlowDown(e)

								task.wait(2)
							end
							boughtThisScan += 1
							heldKeys[r.id .. r.kind .. tostring(r.strike)] = true
							task.wait(0.4)
						end
					end
				end
			end)
		end
		task.wait(5)
	end
end)

upgradeOnce = function()
	local TRACKS = {"execution","margin","commission","treasury"}
	local nw0 = State.netWorth and State.netWorth() or 0
	local reserve = cashReserve(nw0) * 0.5
	local capNow = math.max(0, nw0 * 0.05)
	deskCapTotal = math.max(deskCapTotal or 0, capNow)
	local spendCap = deskCapTotal
	if spendCap <= 0 then return false end

	local boughtAny = false
	for _, track in ipairs(TRACKS) do
		for tier = 1, 4 do
			if not alive or not masterOn or ascendingFreeze then return false end
			local costs = DESK_CORE_COSTS[track]
			local def = Config and Config.DESK_BY_KEY and Config.DESK_BY_KEY[track]
			if def and type(def.tiers) == "table" then
				costs = {}
				for _, t in ipairs(def.tiers) do table.insert(costs, t.cost) end
			end
			local ownedTier = 0
			if Config and Config.deskTier then
				local okTier, tierNow = pcall(Config.deskTier, State.profile, track)
				if okTier then ownedTier = tonumber(tierNow) or 0 end
			elseif State.profile.deskUpgrades then
				ownedTier = tonumber(State.profile.deskUpgrades[track]) or 0
			end
			local nextCost = deskNextCost(costs, ownedTier)
			if nextCost == nil then break end
			local nwNow = State.netWorth and State.netWorth() or nw0
			reserve = cashReserve(nwNow) * 0.5
			deskCapTotal = math.max(deskCapTotal or 0, nwNow * 0.05)
			spendCap = deskCapTotal
			if not deskBuyAllowed(State.profile.cash or 0, reserve, nextCost, deskSpentTotal, spendCap) then break end
			while os.clock() < rateLimitUntil do task.wait(0.5) end
			local cashBefore = State.profile.cash or 0
			local result = State.buyDeskUpgrade(track)
			if type(result) == "table" and result.ok then
				deskSpentTotal += math.max(cashBefore - (State.profile.cash or 0), 0)
				boughtAny = true

			else
				local e = type(result) == "table" and tostring(result.err) or "no reply"
				if noteSlowDown(e) then
					task.wait(RATE_LIMIT_BACKOFF + 0.5)
					if not alive or not masterOn or ascendingFreeze then return false end
					cashBefore = State.profile.cash or 0
					result = State.buyDeskUpgrade(track)
					if type(result) == "table" and result.ok then
						deskSpentTotal += math.max(cashBefore - (State.profile.cash or 0), 0)
				boughtAny = true

					else

						return false
					end
				else

					break
				end
			end
			task.wait(0.4)
		end
	end

	if boughtAny then setNotify("DESK core done") end
	local allMaxed = true
	for _, track in ipairs(TRACKS) do
		local ownedTier = State.profile.deskUpgrades and tonumber(State.profile.deskUpgrades[track]) or 0
		if deskNextCost(DESK_CORE_COSTS[track], ownedTier) ~= nil then allMaxed = false end
	end
	if allMaxed then return true end
	return false
end

local function claimAll()
	local attempts = {
		{"ClaimDaily", function() return State.claimDaily() end},
		{"ClaimReward group", function() return State.claimReward("group") end},
		{"ClaimReward favorite", function() return State.claimReward("favorite") end},
		{"ClaimReward like", function() return State.claimReward("like") end},
		{"ClaimCloseReport", function() return State.claimCloseReport() end},
	}
	for _, a in ipairs(attempts) do
		if not canEnter() then return end
		local result = safeModule(a[1], a[2])
		if type(result) == "table" and result.ok then

		else
			local e = type(result) == "table" and tostring(result.err) or "no reply"
			noteSlowDown(e)

		end
		task.wait(0.4)
	end
end
local function vaultSweep()
	if not canEnter() then return end
	local cash = State.profile.cash or 0
	local nw = State.netWorth()
	local buffer = cashReserve(nw)
	local deposit = vaultDepositAmount(cash, buffer, nw)
	if deposit > 0 then
		local result = safeModule("Vault deposit", function()
			return State.vaultAction("deposit", {amount = deposit})
		end)
		if not (type(result) == "table" and result.ok) then
			local e = type(result) == "table" and tostring(result.err) or "no reply"
			noteSlowDown(e)
		end
		return
	end
	local balance = State.profile.vault and tonumber(State.profile.vault.balance) or nil
	local withdraw = vaultWithdrawAmount(cash, buffer, balance)
	if withdraw > 0 then
		local result = safeModule("Vault withdraw", function()
			return State.vaultAction("withdraw", {amount = withdraw})
		end)
		if not (type(result) == "table" and result.ok) then
			local e = type(result) == "table" and tostring(result.err) or "no reply"
			noteSlowDown(e)
		end
	end
end
local function vaultBalance()
	local bal = State.profile.vault and State.profile.vault.balance
	if tonumber(bal) ~= nil then return tonumber(bal) end
	local snap = safeModule("Vault snapshot", function() return State.vaultAction("snapshot") end)
	if type(snap) == "table" and type(snap.vault) == "table" and tonumber(snap.vault.balance) ~= nil then
		return tonumber(snap.vault.balance)
	end
	return nil
end
local function withdrawVaultAll()
	local amount = vaultBalance()
	if amount == nil then

		return false
	end
	if amount <= 0 then return true end
	local result = safeModule("Vault withdraw all", function()
		return State.vaultAction("withdraw", {amount = math.floor(amount)})
	end)
	if type(result) == "table" and result.ok then noteSlowDown("") end
	local e = type(result) == "table" and tostring(result.err) or ""
	noteSlowDown(e)

	local after = vaultBalance()
	return after ~= nil and after <= 0
end

local function optionsValueEstimate()
	return sumOptionsValue(State.profile.options or {}, function(pos)
		if not (Options and Options.contractValue and PriceEngine and PriceEngine.resolveAsset) then
			return nil
		end
		local asset = PriceEngine.resolveAsset(State.profile.seed, pos.id)
		if not asset then return nil end
		return Options.contractValue(State.profile.seed, asset, pos, State.now())
	end)
end

local function closeAllPositions(reason)
	local positions = State.profile.positions or {}
	local closed, failed = 0, 0
	for index = #positions, 1, -1 do
		if not alive or not masterOn or (reason == "ascend" and not autoAscension) then

			break
		end
		local pos = positions[index]
		if pos then
			local side = (pos.qty or 0) >= 0 and 1 or -1
			local result = safeModule("closeAll " .. tostring(pos.id), function()
				return State.trade({
					action = "close",
					index = index,
					fraction = 1,
					expectedAssetId = pos.id,
					expectedSide = side,
					expectedLev = pos.lev,
				})
			end)
			if type(result) == "table" and result.ok and not result.queued then
				closed += 1
				local pnl = tonumber(result.netPnl or result.pnl) or 0

			elseif type(result) == "table" and result.queued then
				failed += 1

			else
				failed += 1
				local e = type(result) == "table" and tostring(result.err) or "no reply"
				noteSlowDown(e)

			end
			task.wait(0.25)
		end
	end
	if closed > 0 and #(State.profile.positions or {}) == 0 then
		for k in pairs(managed) do managed[k] = nil end
	end
	return closed, failed
end

local function eventScan()
	if not (PriceEngine and State and State.profile and State.profile.seed) then return end
	local seed = State.profile.seed
	local nowGame = State.now()
	local day = math.floor(nowGame / 86400)
	local parts = {}
	local okMacro, macro = pcall(PriceEngine.macroEventsForDay, seed, day)
	if okMacro and type(macro) == "table" then
		table.insert(parts, "macroToday " .. #macro)
	end
	local okMacro2, macro2 = pcall(PriceEngine.macroEventsForDay, seed, day + 1)
	if okMacro2 and type(macro2) == "table" then
		table.insert(parts, "macroTomorrow " .. #macro2)
	end
	local okGlobal, glob = pcall(PriceEngine.globalEventForDay, seed, day)
	if okGlobal and glob then
		table.insert(parts, "global " .. tostring(glob.kind or glob.type or "present"))
	end
	local okPol, pol, cpi = pcall(PriceEngine.policyAt, seed, nowGame)
	if okPol and pol then
		table.insert(parts, "policy " .. tostring(type(pol) == "table" and (pol.rate or pol.policyRate) or pol) .. " cpi " .. tostring(cpi))
	end

	if PriceEngine.swapRate and Config.ASSETS then
		for _, asset in ipairs(Config.ASSETS) do
			if asset.id == "USDJPY" or asset.id == "EURUSD" then
				local okSwap, swap = pcall(PriceEngine.swapRate, asset, 1)
				if okSwap and tonumber(swap) then
					table.insert(parts, asset.id .. " swapLong " .. string.format("%.4f", swap))
				end
			end
		end
	end
	if #parts > 0 then setNotify(table.concat(parts, " | ")) end
end
task.spawn(function()
	local cycle = 0
	while alive do
		if ready and masterOn and State and State.profile then
			cycle += 1
			if cycle == 1 or cycle % 10 == 0 then safeModule("claimAll", claimAll) end
			if not upgradeDone and upgradeOnce and not upgradeRunning and cycle % 5 == 0 then
				upgradeRunning = true
				task.spawn(function()
					local ok, why = safeModule("upgradeOnce retry", upgradeOnce)
					upgradeRunning = false
					if ok or why == "cap" then upgradeDone = true end
				end)
			end
			safeModule("vaultSweep", vaultSweep)
			if cycle == 1 or cycle % 5 == 0 then
				safeModule("eventScan", eventScan)
			end
			local nw = State.netWorth and State.netWorth() or 0

		end
		task.wait(60)
	end
end)

task.spawn(function()
	while alive do
		task.wait(0.25)
		if ready and masterOn and fullAuto and autoAscension and not ascending and not ascendFallback
			and os.clock() >= ascendCooldownUntil and State and State.profile
			and State.netWorth and Config and Config.rebirthRequirement then
			local okWatch, errWatch = pcall(function()
				local req = Config.rebirthRequirement(State.profile)
				local nw = State.netWorth()
				if nw >= req then
					ascending = true
					local okCall, result = pcall(function() return State.rebirth() end)
					if okCall and type(result) == "table" and result.ok then
						for k in pairs(managed) do managed[k] = nil end
						pendingOpens = {}
						optManaged = {}
						directAscendFails = 0
						ascendBlockReason = nil
						local newReq = Config.rebirthRequirement(State.profile)
						statusText = string.format("ASCENSION OK, next target %s", fmtMoney(newReq))
						setNotify(statusText)
					else
						directAscendFails += 1
						local e = okCall and (type(result) == "table" and tostring(result.err) or "no reply") or tostring(result)
						ascendCooldownUntil = os.clock() + 5
						if directAscendFails >= 3 then
							ascendFallback = true
							ascendBlockReason = "ASCEND direct failed 3x (" .. e .. "), verified harvest fallback"
						else
							ascendBlockReason = string.format("ASCENSION FAIL %s, retry 5s (%d/3)", e, directAscendFails)
						end
						statusText = ascendBlockReason
						setNotify(ascendBlockReason)
					end
					ascending = false
				end
			end)
			if not okWatch then
				ascending = false
				ascendCooldownUntil = os.clock() + 5
				ascendBlockReason = "ASCEND watcher error: " .. tostring(errWatch) .. ", retry 5s"
				statusText = ascendBlockReason
				setNotify(ascendBlockReason)
			end
		end
	end
end)

task.spawn(function()
	while alive do
		local params = PARAMS[mode]
		if ready and State and State.profile then
			local ok, err = pcall(function()
				if ascendFallback and fullAuto and autoAscension and not ascending and os.clock() >= ascendCooldownUntil and State.netWorth and Config.rebirthRequirement then
					local req = Config.rebirthRequirement(State.profile)
					local nw = State.netWorth()
					if nw >= req then
						ascendFallback = false
						directAscendFails = 0
						local vaultBal = vaultBalance()
						local optValue = optionsValueEstimate()
						local estimate = (State.profile.cash or 0) + (vaultBal or 0) + deployedMargin() + optValue
						if estimate < req * 0.99 then
							ascendCooldownUntil = os.clock() + 10
							ascendBlockReason = string.format("ASCEND deferred: harvest estimate %s < 99%% of %s (cash %s vault %s deployed %s opt %s)",
								fmtMoney(estimate), fmtMoney(req), fmtMoney(State.profile.cash or 0), fmtMoney(vaultBal or 0), fmtMoney(deployedMargin()), fmtMoney(optValue))
							statusText = ascendBlockReason
							setNotify(ascendBlockReason)

						else
							ascending = true
							ascendingFreeze = true
							local okAsc, errAsc = pcall(function()
								statusText = "ASCEND ready NW " .. fmtMoney(nw) .. " >= " .. fmtMoney(req) .. ", freeze+harvest"

								setNotify("ASCEND freeze, verified harvest")
								local verified = false
								local aborted = false
								local lastOpt, lastPos, lastVault, lastBlockers = -1, -1, nil, {}
								for attempt = 1, 6 do
									if not alive or not masterOn or not autoAscension then aborted = true
										break
									end
									while os.clock() < rateLimitUntil do
										task.wait(0.5)
										if not alive or not masterOn or not autoAscension then aborted = true; break end
									end
									if aborted then break end
									safeModule("sellAllOptions ascend", function() sellAllOptions("ascend") end)
									if not alive or not masterOn or not autoAscension then aborted = true
										break
									end
									local vaultOk = withdrawVaultAll()
									if not alive or not masterOn or not autoAscension then aborted = true
										break
									end
									closeAllPositions("ascend")
									if not alive or not masterOn or not autoAscension then aborted = true
										break
									end
									task.wait(1)
									if not alive or not masterOn or not autoAscension then aborted = true
										break
									end
									local optLeft = #(State.profile.options or {})
									local posLeft = #(State.profile.positions or {})
									local vaultAfter = vaultBalance()
									local blockers = exposureBlockers(State.profile, State)
									lastOpt, lastPos, lastVault, lastBlockers = optLeft, posLeft, vaultAfter, blockers
									verified = optLeft == 0 and posLeft == 0 and vaultOk
										and vaultAfter ~= nil and vaultAfter <= 0 and #blockers == 0

									if verified then break end
									task.wait(2)
								end
								if aborted or not alive or not masterOn or not autoAscension then

									statusText = "ASCEND abort, toggle/cleanup off"
									return
								end
								if not verified then
									ascendCooldownUntil = os.clock() + 10
									ascendBlockReason = string.format("ASCEND blocked: opt %d pos %d vault %s blockers [%s], retry 10s",
										lastOpt, lastPos, lastVault == nil and "unreadable" or fmtMoney(lastVault),
										#lastBlockers > 0 and table.concat(lastBlockers, ", ") or "none")
									statusText = ascendBlockReason
									setNotify(ascendBlockReason)
									return
								end
								if not alive or not masterOn or not fullAuto or not autoAscension then

									return
								end
								local cashNow = State.profile.cash or 0
								if cashNow >= req * 0.99 then
									if not alive or not masterOn or not autoAscension then

										return
									end
									local result = State.rebirth()
									if type(result) == "table" and result.ok then

										ascendBlockReason = nil
										statusText = "ASCENSION OK, Smart Trade continues"

									else
										local e = type(result) == "table" and tostring(result.err) or "no reply"
										ascendCooldownUntil = os.clock() + 10

										ascendBlockReason = "ASCENSION FAIL " .. e .. ", retry 10s"
										statusText = ascendBlockReason
										setNotify(ascendBlockReason)
									end
								else
									ascendCooldownUntil = os.clock() + 10

									ascendBlockReason = string.format("ASCEND deferred: settled cash %s < 99%% of %s, retry 10s", fmtMoney(cashNow), fmtMoney(req))
									statusText = ascendBlockReason
									setNotify(ascendBlockReason)
								end
							end)
							ascending = false
							ascendingFreeze = false
							if not okAsc then
								ascendCooldownUntil = os.clock() + 10
								ascendBlockReason = "ASCEND error: " .. tostring(errAsc) .. ", retry 10s"
								statusText = ascendBlockReason

							end
							if alive then setNotify(ascendBlockReason or (masterOn and "SMART TRADE ON" or "SMART TRADE OFF")) end
						end
					end
				end
				for i = #pendingOpens, 1, -1 do
					local pend = pendingOpens[i]
					local key = pend.id .. "|" .. pend.direction .. "|" .. pend.lev
					if not managed[key] and findPosition(pend) then
						managed[key] = {
							id = pend.id, direction = pend.direction, lev = pend.lev,
							openedAt = pend.openedAt,
							exitAt = math.max(os.clock() + 16, pend.openedAt + pend.peakDt),
							predPeak = pend.predPeak, margin = pend.margin,
						}

						table.remove(pendingOpens, i)
					elseif os.clock() - pend.openedAt > 120 then

						table.remove(pendingOpens, i)
					end
				end
				if fullAuto and State.profile then
					local level = State.profile.level or 1
					local wantMode, wantCap = "SMART", 2
					if level >= 10 then
						wantMode, wantCap = "OP", 15
					elseif level >= 5 then
						wantMode, wantCap = "BLATANT", 4
					end
					local rank = { SMART = 1, BLATANT = 2, OP = 3 }
					if rank[wantMode] > rank[mode] then
						mode, capitalPct = wantMode, wantCap

					end
				end
				manageExits()
				if auto and not killSwitch and not ascending and not ascendingFreeze then
					local profile = State.profile
					local accountMax = Config.maxPositionsFor(profile)
					local maxPos = math.min(params.maxPos, accountMax)
					local openCount = #(profile.positions or {})
					local equity = (profile.cash or 0) + deployedMargin()
					local deployedFrac = equity > 0 and managedMargin() / equity or 1
					local ascendEligible = fullAuto and autoAscension and ascendBlockReason ~= nil
						and Config.rebirthRequirement and State.netWorth
						and State.netWorth() >= Config.rebirthRequirement(profile)
					if ascendEligible then
						statusText = ascendBlockReason
					elseif os.clock() < rateLimitUntil then
						statusText = "rate limit server, backoff"
					elseif openCount >= maxPos then
						statusText = "gate: positions full " .. openCount .. "/" .. maxPos
					elseif deployedFrac >= params.deployedCap then
						statusText = string.format("gate: deployed managed %.0f%%", deployedFrac * 100)
					elseif (profile.cash or 0) <= 1000 then
						statusText = "gate: cash below 1000"
					else
						scanCount += 1
						local candidates, bestRejected = scanCandidates(params)
						if candidates[1] then
							local top = candidates[1]
							bestAdjRate = top.adjRate or top.rate or 0
							topText = string.format("%s %s net %+.2f%%",
								top.asset.id, top.direction == 1 and "LONG" or "SHORT", top.net * 100)
						elseif bestRejected then
							topText = string.format("best %s %s net %+.2f%% (rejected by filter)",
								bestRejected.id, bestRejected.direction == 1 and "LONG" or "SHORT", bestRejected.net * 100)
						else
							topText = "no candidates at all"
						end
						local sectorCount = {}
						local opened = 0
						for _, cand in ipairs(candidates) do
							if opened >= params.opensPerScan or killSwitch or not auto
								or os.clock() < rateLimitUntil then
								break
							end
							if #(State.profile.positions or {}) >= maxPos then
								break
							end
							local sector = cand.asset.sector or cand.asset.class
							if (sectorCount[sector] or 0) < params.sectorCap then
								local success = openCandidate(cand, params)
								if success then
									opened += 1
									sectorCount[sector] = (sectorCount[sector] or 0) + 1
								end
								if mode == "SMART" then
									task.wait(0.3 + math.random() * 0.7)
								elseif mode == "BLATANT" then
									task.wait(0.2)
								else
									task.wait(0.10)
								end
							end
						end
						statusText = "scan #" .. scanCount .. " candidates " .. #candidates
					end
				end
			end)
			if not ok then
				statusText = "error: " .. tostring(err)

			end
			pcall(refreshGui)
		end
		task.wait(auto and params.scanEvery or 0.5)
	end
end)
