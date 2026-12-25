local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_JURAGAN and genv.SAKIZU_JURAGAN.destroy then
	pcall(genv.SAKIZU_JURAGAN.destroy)
end
local Flags = {
	autoPlay = false,
	autoFurnish = false,
	instantBayar = false,
	autoClaim = false,
	eventVacuum = false,
	autoThief = false,
	autoSwap = false,
	autoPasar = false,
	autoNatal = false,
}
local Connections = {}
local State = nil
local StateAt = 0
local Busy = false
local Destroyed = false
local AttemptedProspect = {}
local LastClaimAt = 0
local GroupClaimTried = false
local FurnishCooldown = {}
local LastSwapAt = 0
local LastSwapCheck = 0
local cleanDirtyRooms
local CleanCooldown = {}
local ThiefPoliceCalled = {}
local ProgressionAttemptAt = 0
local AcaraQueue = {}
local AcaraBusy = false
local BayarSuppressCount = 0
local BayarPrevBuild = nil
local guiParent = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui", 10)
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SAKIZU_JuraganAutoPlay"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = guiParent
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local FAINT = Color3.fromRGB(90, 90, 90)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local SOFT = Color3.fromRGB(34, 34, 34)
local PX = Enum.Font.Arcade
local root = Instance.new("Frame")
root.Name = "Root"
root.Size = UDim2.fromOffset(240, 180)
root.Position = UDim2.fromOffset(20, 120)
root.BackgroundColor3 = DARK
root.BorderColor3 = LINE
root.BorderSizePixel = 2
root.Active = true
root.Parent = ScreenGui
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
local function divider(page, y)
	local d = Instance.new("Frame")
	d.Size = UDim2.new(1, -20, 0, 1)
	d.Position = UDim2.fromOffset(10, y)
	d.BackgroundColor3 = SOFT
	d.BorderSizePixel = 0
	d.Parent = page
	return d
end
local playRow, playAccent, playBox, playInner, playState =
	toggleRow(root, 42, "AUTO PLAY", 52, "OFF", 26)
divider(root, 76)
local pasarRow, pasarAccent, pasarBox, pasarInner, pasarState =
	toggleRow(root, 84, "AUTO MARKET", 52, "OFF", 26)
local natalRow, natalAccent, natalBox, natalInner, natalState =
	toggleRow(root, 112, "AUTO CHRISTMAS", 52, "OFF", 26)
local function refreshToggle(row, acc, box, inner, state, on)
	row.BackgroundTransparency = on and 0 or 1
	acc.Visible = on
	box.BackgroundColor3 = on and WHITE or DARK
	inner.Visible = on
	state.Text = on and "ON" or "OFF"
	state.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
end
playRow.Activated:Connect(function()
	Flags.autoPlay = not Flags.autoPlay
	local on = Flags.autoPlay
	for _, k in ipairs({ "autoFurnish", "instantBayar", "autoClaim",
		"eventVacuum", "autoThief", "autoSwap" }) do
		Flags[k] = on
	end
	refreshToggle(playRow, playAccent, playBox, playInner, playState, on)
end)
pasarRow.Activated:Connect(function()
	Flags.autoPasar = not Flags.autoPasar
	refreshToggle(pasarRow, pasarAccent, pasarBox, pasarInner, pasarState, Flags.autoPasar)
end)
natalRow.Activated:Connect(function()
	Flags.autoNatal = not Flags.autoNatal
	refreshToggle(natalRow, natalAccent, natalBox, natalInner, natalState, Flags.autoNatal)
end)
do
	local sep = Instance.new("Frame")
	sep.Size = UDim2.new(1, 0, 0, 1)
	sep.Position = UDim2.new(0, 0, 1, -32)
	sep.BackgroundColor3 = WHITE
	sep.BorderSizePixel = 0
	sep.Parent = root
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Offset = Vector2.new(-1, 0)
	grad.Parent = sep
	local tween = game:GetService("TweenService"):Create(grad,
		TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Offset = Vector2.new(1, 0) })
	tween:Play()
	ScreenGui.Destroying:Connect(function() tween:Cancel() end)
	local footer = Instance.new("TextLabel")
	footer.Size = UDim2.new(1, 0, 0, 18)
	footer.Position = UDim2.new(0, 0, 1, -24)
	footer.BackgroundTransparency = 1
	footer.Font = Enum.Font.Code
	footer.TextSize = 13
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.TextColor3 = WHITE
	footer.Text = "rscripts.net/@sakizu"
	footer.Parent = root
	task.spawn(function()
		local target = "rscripts.net/@sakizu"
		local chars = "!<>-_\\/[]{}=+*^?#01"
		while root.Parent do
			for step = 0, #target * 2 do
				if not root.Parent then return end
				local revealed = math.floor(step / 2)
				local out = {}
				for i = 1, #target do
					if i <= revealed then
						out[i] = string.sub(target, i, i)
					else
						local r = math.random(1, #chars)
						out[i] = string.sub(chars, r, r)
					end
				end
				footer.Text = table.concat(out)
				task.wait(0.073)
			end
			footer.Text = target
			local holdUntil = os.clock() + 6
			while root.Parent and os.clock() < holdUntil do task.wait(0.1) end
		end
	end)
end
local iconBtn = Instance.new("TextButton")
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
iconBtn.Parent = ScreenGui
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
	table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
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
	table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
		if dragInput and input ~= dragInput then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = false
			dragInput = nil
		end
	end))
	table.insert(Connections, UserInputService.WindowFocusReleased:Connect(function()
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
	if genv.SAKIZU_JURAGAN and genv.SAKIZU_JURAGAN.destroy then
		genv.SAKIZU_JURAGAN.destroy()
	end
end)
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 15)
local Request = Remotes and Remotes:WaitForChild("Request", 15)
if not Request then
	return
end
if game.PlaceId == 112517655495557 then
	return
end
local Shared = ReplicatedStorage:WaitForChild("Shared", 15)
local function tryRequire(name)
	if not Shared then return nil end
	local mod = Shared:FindFirstChild(name)
	if not mod then return nil end
	local ok, res = pcall(require, mod)
	if ok then return res end
	return nil
end
local TenantRules = tryRequire("TenantRules")
local Placement = tryRequire("Placement")
local Catalog = tryRequire("FurnitureCatalog")
local PasarDefs = tryRequire("PasarDefs")
local RETRY_OPS = { GetState = true, GetProspects = true, Negotiate = true,
	DailyState = true, QuestState = true, SpinState = true, OfflineState = true,
	BeachState = true, NatalState = true }
local function req(op, ...)
	local args = { ... }
	local maxAttempt = RETRY_OPS[op] and 4 or 1
	for attempt = 1, maxAttempt do
		local ok, res = pcall(function()
			return Request:InvokeServer(op, table.unpack(args))
		end)
		if not ok then
			task.wait(0.6)
		elseif type(res) == "table" then
			if (res.err == "rate_limited" or res.err == "busy" or res.retry)
				and attempt < maxAttempt then
				task.wait(0.55 * attempt)
			else
				return res
			end
		else
			return { ok = false, err = "bad return " .. type(res) }
		end
	end
	return { ok = false, err = "rate_limited" }
end
local function refreshState(force)
	if not force and State and os.clock() - StateAt < 8 then return State end
	local res = req("GetState")
	if res.ok and type(res.state) == "table" then
		State = res.state
		StateAt = os.clock()
	else
	end
	return State
end
local function roomsSorted()
	local out = {}
	if State and State.property and type(State.property.rooms) == "table" then
		for id, room in pairs(State.property.rooms) do
			if type(room) == "table" then
				table.insert(out, { id = tostring(id), room = room })
			end
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end
if Remotes:FindFirstChild("Sync") then
	table.insert(Connections, Remotes.Sync.OnClientEvent:Connect(function(s)
		if type(s) == "table" then
			local incoming = type(s.property) == "table" and s
				or (type(s.state) == "table" and s.state or nil)
			if incoming then
				State = incoming
				StateAt = os.clock()
						end
		end
	end))
end
if Remotes:FindFirstChild("Bayar") then
	local baksoFx = Remotes:FindFirstChild("BaksoFX")
	if baksoFx then
		table.insert(Connections, baksoFx.OnClientEvent:Connect(function(ev)
			if type(ev) ~= "table" then return end
			if ev.kind == "menu" and type(ev.items) == "table" then
				for _, item in ipairs(ev.items) do
					local baksoCap = math.min(5000000, math.max(50000,
						(tonumber(State and State.cash) or 0) * 0.02))
					if item.key == "urat" and Flags.autoPlay
						and (tonumber(item.price) or math.huge) < baksoCap then
						task.spawn(function()
							local _ = req("BaksoBuy", "urat", false)
						end)
					end
				end
			end
		end))
	end
	table.insert(Connections, Remotes.Bayar.OnClientEvent:Connect(function(ev)
		if not Flags.instantBayar or type(ev) ~= "table" or not ev.id then return end
		task.spawn(function()
			if BayarSuppressCount == 0 then
				BayarPrevBuild = LocalPlayer:GetAttribute("JKS_BuildMode")
			end
			BayarSuppressCount += 1
			LocalPlayer:SetAttribute("JKS_BuildMode", true)
			local _ = req("BayarSelesai", ev.id, 1)
			task.wait(2)
			BayarSuppressCount -= 1
			if BayarSuppressCount <= 0 then
				BayarSuppressCount = 0
				LocalPlayer:SetAttribute("JKS_BuildMode", BayarPrevBuild)
				BayarPrevBuild = nil
			end
		end)
	end))
end
if Remotes:FindFirstChild("Acara") then
	table.insert(Connections, Remotes.Acara.OnClientEvent:Connect(function(kind, dropId, key, pos, big)
		if not Flags.eventVacuum or kind ~= "drop" or not dropId then return end
		if #AcaraQueue >= 8 then return end
		table.insert(AcaraQueue, { id = dropId, key = key, pos = pos })
		if AcaraBusy then return end
		AcaraBusy = true
		task.spawn(function()
			while #AcaraQueue > 0 and Flags.eventVacuum and not Destroyed do
				local drop = table.remove(AcaraQueue, 1)
				if typeof(drop.pos) == "Vector3" then
					local char = LocalPlayer.Character
					local hrp = char and char:FindFirstChild("HumanoidRootPart")
					if hrp then
						hrp.CFrame = CFrame.new(drop.pos + Vector3.new(0, 3, 0))
						task.wait(0.3)
					end
				end
				local res = req("AcaraAmbil", drop.id)
				if not res.ok then
					task.wait(0.4)
					res = req("AcaraAmbil", drop.id)
				end
				task.wait(0.25)
			end
			AcaraQueue = {}
			AcaraBusy = false
		end)
	end))
end
local function collectRent()
	local ready = 0
	for _, e in ipairs(roomsSorted()) do
		ready += tonumber(e.room.rentReady) or 0
	end
	if ready <= 0 then return end
	local res = req("CollectRent")
	if res.ok then
		refreshState(true)
	end
end
local function repairIssues()
	for _, e in ipairs(roomsSorted()) do
		local issues = e.room.issues
		local has = false
		if type(issues) == "table" then
			for _ in pairs(issues) do
				has = true
				break
			end
		end
		if has and e.room.unlocked and (tonumber(State and State.cash) or 0) > 500000 then
			local start = req("StartRepair", e.id)
			if start.ok and start.token then
				task.wait(1.75)
				local _ = req("FinishRepair", start.token)
				refreshState(true)
				return
			else
			end
		end
	end
end
local function dramaScore(choice, ev)
	local label = string.lower(tostring(choice.label or ""))
	local effect = string.lower(tostring(choice.effect or ""))
	label = label:gsub("\226\136\146", "-")
	effect = effect:gsub("\226\136\146", "-")
	local text = label .. " " .. effect
	local score = 0
	local sat = tonumber(ev.sat) or 0
	local isRenew = label:find("perpanjang") or label:find("renew")
	local pct = tonumber(text:match("(%d+)%%")) or 0
	local kind = string.lower(tostring(ev.kind or ""))
	if kind:find("ultimatum") and (text:find("perbaiki") or text:find("fix")
		or text:find("tangani") or text:find("handle")) then
		score += 300
	elseif pct > 0 and (text:find("2 bln") or text:find("2 bulan") or text:find("2 month")) then
		score -= 150
	elseif isRenew then
		if text:find("%+10%%") then
			score += sat >= 65 and 500 or -200
		elseif text:find("%-5%%") or text:find("loyal") or text:find("setia") then
			score += sat < 50 and 400 or 100
		elseif text:find("sama") or text:find("same") then
			score += sat >= 50 and 250 or -100
		end
	elseif text:find("%+10%%") and (kind:find("promo") or text:find("naik")
		or text:find("increase") or text:find("raise")) then
		score += 300
	elseif pct > 0 and (text:find("sewa") or text:find("rent") or text:find("diskon")
		or text:find("discount") or text:find("permanen") or text:find("permanent")) then
		score -= pct * 30
	end
	if (text:find("tagih") or text:find("charge") or text:find("denda")
		or text:find("fee") or text:find("ganti biaya")) and text:find("rp") then
		score += 120
	end
	for n in effect:gmatch("rep[^%d%+%-]*([%+%-]?%d+)") do score += (tonumber(n) or 0) * 40 end
	for n in effect:gmatch("([%+%-]?%d+)%s*rep") do score += (tonumber(n) or 0) * 40 end
	for n in effect:gmatch("([%+%-]%d+)") do
		if not effect:find("rep[^%d%+%-]*" .. n:gsub("%+", "%%+"):gsub("%-", "%%-")) then
			score += (tonumber(n) or 0) * 6
		end
	end
	for sign, num, unit in text:gmatch("([%+%-]?)%s*rp%s*([%d%.,]+)%s*([a-z]*)") do
		local v = tonumber((num:gsub("[%.,]", ""))) or 0
		if unit:find("^jt") or unit:find("^m") then v *= 1e6
		elseif unit:find("^rb") or unit:find("^k") then v *= 1e3 end
		if sign == "+" then score += v / 20000 else score -= v / 20000 end
	end
	if text:find("akhiri") or text:find("putus") or text:find("usir") or text:find("end contract") then
		score -= 300
	end
	if text:find("tolak") or text:find("refuse") or text:find("abaikan") or text:find("ignore") then
		score -= 60
	end
	return score
end
local function resolveDrama()
	local drama = State and State.drama
	if type(drama) ~= "table" or type(drama.events) ~= "table" then return end
	local events = {}
	for _, ev in ipairs(drama.events) do table.insert(events, ev) end
	table.sort(events, function(a, b)
		if (a.expiresIn or 99) ~= (b.expiresIn or 99) then
			return (a.expiresIn or 99) < (b.expiresIn or 99)
		end
		return (a.sev or 0) > (b.sev or 0)
	end)
	for _, ev in ipairs(events) do
		if type(ev.choices) == "table" and #ev.choices > 0 and ev.id then
			local best, bestScore = nil, -math.huge
			for i, choice in ipairs(ev.choices) do
				local s = dramaScore(choice, ev) + (i == 1 and 25 or 0)
				if s > bestScore then best, bestScore = choice, s end
			end
			if best and best.id then
				local _ = req("DramaChoose", ev.id, best.id)
				task.wait(0.3)
			end
		end
	end
end
local function collectDebts()
	local drama = State and State.drama
	if type(drama) ~= "table" or type(drama.debtList) ~= "table" then return end
	for _, d in ipairs(drama.debtList) do
		if (tonumber(d.cooldown) or 0) <= 0 then
			local _ = req("CollectAllDebts", "call")
			return
		end
	end
end
local function budgetOf(p)
	if type(p.budget) == "table" then
		return tonumber(p.budget[1] or p.budget.lo or p.budget.min) or 0,
			tonumber(p.budget[2] or p.budget.hi or p.budget.max) or 0
	end
	return 0, 0
end
local function rentableRooms()
	local out = {}
	for _, e in ipairs(roomsSorted()) do
		local r = e.room
		if r.unlocked and r.renovated and not r.occupied and not r.tenant
			and not r.rentalBlock then
			table.insert(out, e)
		end
	end
	return out
end
local function negotiate()
	local rooms = rentableRooms()
	if #rooms == 0 then return end
	local res = req("GetProspects")
	if not res.ok or type(res.list) ~= "table" then
		return
	end
	local prospects = {}
	for _, p in ipairs(res.list) do table.insert(prospects, p) end
	table.sort(prospects, function(a, b)
		local _, ah = budgetOf(a)
		local _, bh = budgetOf(b)
		local aev = ah * (tonumber(a.months) or 3) * (tonumber(a.reliability) or 0.8)
		local bev = bh * (tonumber(b.months) or 3) * (tonumber(b.reliability) or 0.8)
		return aev > bev
	end)
	local rep = tonumber(State and State.reputation) or 50
	local stage = State and State.property and State.property.stage or 1
	local training = State and State.firstRoom and not State.firstRoom.done
		and State.firstRoom.step == 4
	local RENT_FLOOR = { [1] = 800000, [2] = 2000000, [3] = 2400000,
		[4] = 3000000, [5] = 3500000, [6] = 3500000, [7] = 3500000, [8] = 3500000 }
	local floor = RENT_FLOOR[stage] or 4000000
	if #rooms >= 6 then floor = math.floor(floor * 0.35)
	elseif #rooms >= 4 then floor = math.floor(floor * 0.6)
	elseif #rooms >= 2 then floor = math.floor(floor * 0.8) end
	for _, p in ipairs(prospects) do
		if #rooms == 0 then break end
		local lo, hi = budgetOf(p)
		if hi <= 0 or not p.id then continue end
		if hi < floor and not training then
			if not AttemptedProspect[p.id]
				or os.clock() - AttemptedProspect[p.id] >= 45 then
				AttemptedProspect[p.id] = os.clock()
				local _ = req("RejectProspect", p.id)
			end
			continue
		end
		if AttemptedProspect[p.id] and os.clock() - AttemptedProspect[p.id] < 45 then
			continue
		end
		local order = {}
		for i in ipairs(rooms) do table.insert(order, i) end
		table.sort(order, function(a, b)
			return (tonumber(rooms[a].room.quality) or 0)
				< (tonumber(rooms[b].room.quality) or 0)
		end)
		if hi >= 6000000 then
			local rev = {}
			for i = #order, 1, -1 do table.insert(rev, order[i]) end
			order = rev
		end
		local bestIdx, bestChance = nil, -1
		for _, i in ipairs(order) do
			local e = rooms[i]
			local chance = 0.5
			if TenantRules and TenantRules.Chance then
				local ok, c = pcall(TenantRules.Chance, p, e.room, hi, rep)
				if ok and type(c) == "number" then chance = c end
			else
				chance = math.min(1, (tonumber(e.room.quality) or 0) / math.max(1, tonumber(p.minQ) or 1))
			end
			if chance > bestChance then bestIdx, bestChance = i, chance end
			if chance >= 0.45
				and (tonumber(e.room.quality) or 0) >= (tonumber(p.minQ) or 0) then
				bestIdx, bestChance = i, chance
				break
			end
		end
		local entry = rooms[bestIdx]
		local quality = tonumber(entry.room.quality) or 0
		local minQ = tonumber(p.minQ) or 0
		if minQ > 0 and quality < minQ * 0.6 and not training then
			AttemptedProspect[p.id] = os.clock()
			continue
		end
		local counterRoomRentable = false
		if type(p.counter) == "table" and p.counter.room then
			for _, e in ipairs(rooms) do
				if e.id == tostring(p.counter.room) then
					counterRoomRentable = true
					break
				end
			end
		end
		if counterRoomRentable and p.counter.rent
			and (tonumber(p.counter.rent) or 0) >= floor
			and not (training and entry.id == "101") then
			AttemptedProspect[p.id] = os.clock()
			local acc = req("Negotiate", p.id, p.counter.room, p.counter.rent)
			if acc.ok and acc.accepted then
				for i, e in ipairs(rooms) do
					if e.id == tostring(p.counter.room) then
						table.remove(rooms, i)
						break
					end
				end
			end
			task.wait(0.35)
			continue
		end
		if (tonumber(p.patience) or 0) >= 3 and not p.charmed
			and not (training and entry.id == "101") then
			local charm = req("CharmProspect", p.id)
			if charm.ok and type(charm.budget) == "table" then
				p.budget = charm.budget
				lo, hi = budgetOf(p)
			end
			task.wait(0.3)
		end
		local offer
		if training and entry.id == "101" and TenantRules and TenantRules.MarketRent then
			offer = math.clamp(TenantRules.MarketRent(quality, stage), lo, hi)
		else
			offer = math.min(hi + 5000, 30000000)
		end
		AttemptedProspect[p.id] = os.clock()
		local neg = req("Negotiate", p.id, entry.id, offer)
		local counterRent = type(neg.counter) == "number" and neg.counter
			or (type(neg.counter) == "table" and neg.counter.rent) or nil
		if neg.ok and neg.accepted then
			table.remove(rooms, bestIdx)
		elseif neg.ok and counterRent and (tonumber(neg.patience) or 1) > 0 then
			task.wait(0.3)
			local acc = req("Negotiate", p.id, entry.id, counterRent)
			if acc.ok and acc.accepted then
				table.remove(rooms, bestIdx)
			end
		end
		task.wait(0.35)
	end
end
local function autoSwap()
	if os.clock() - LastSwapAt < 120 then return end
	if os.clock() - LastSwapCheck < 30 then return end
	LastSwapCheck = os.clock()
	local empty = rentableRooms()
	local emptyMaxQ = 0
	for _, e in ipairs(empty) do
		emptyMaxQ = math.max(emptyMaxQ, tonumber(e.room.quality) or 0)
	end
	local worst = nil
	for _, e in ipairs(roomsSorted()) do
		local t = e.room.tenant
		if e.room.unlocked and e.room.renovated and type(t) == "table" and t.rent
			and (tonumber(e.room.quality) or 0) >= 80 then
			if not worst or (tonumber(t.rent) or 0) < (tonumber(worst.room.tenant.rent) or 0) then
				worst = e
			end
		end
	end
	if not worst then
		for _, e in ipairs(roomsSorted()) do
			local t = e.room.tenant
			if e.room.unlocked and e.room.renovated and type(t) == "table" and t.rent then
				if not worst or (tonumber(t.rent) or 0) < (tonumber(worst.room.tenant.rent) or 0) then
					worst = e
				end
			end
		end
	end
	if not worst then return end
	local curRent = tonumber(worst.room.tenant.rent) or 0
	local res = req("GetProspects")
	if not res.ok or type(res.list) ~= "table" then return end
	local prospects = {}
	for _, p in ipairs(res.list) do table.insert(prospects, p) end
	table.sort(prospects, function(a, b)
		local _, ah = budgetOf(a)
		local _, bh = budgetOf(b)
		return ah > bh
	end)
	local rep = tonumber(State and State.reputation) or 50
	local roomQ = tonumber(worst.room.quality) or 0
	for _, p in ipairs(prospects) do
		local _, hi = budgetOf(p)
		local mult = hi >= 6000000 and 1.3 or 1.5
		if hi < curRent * mult or hi - curRent < 1000000 then continue end
		if #empty > 0 and (tonumber(p.minQ) or 0) <= emptyMaxQ then continue end
		if (tonumber(p.minQ) or 0) > roomQ then continue end
		if (tonumber(p.patience) or 0) < 2 then continue end
		if AttemptedProspect[p.id] and os.clock() - AttemptedProspect[p.id] < 45 then
			continue
		end
		local t = worst.room.tenant
		if (tonumber(t.cyclesLeft) or 99) <= 1
			and (tonumber(t.satisfaction) or 0) >= 65
			and hi < curRent * 3 then
			continue
		end
		local guaranteed = false
		if TenantRules and TenantRules.Counter then
			local ok, counter = pcall(TenantRules.Counter, p, worst.room, hi + 5000, rep)
			guaranteed = ok and type(counter) == "number" and counter >= curRent * mult
		end
		if not guaranteed then continue end
		local prev = req("PreviewEvictTenant", worst.id)
		if not prev.ok then
			LastSwapAt = os.clock()
			return
		end
		local repDelta = tonumber(prev.repDelta) or 0
		local repAfter = tonumber(prev.repAfter) or (rep + repDelta)
		local up = State and State.upgrade
		local repFloor = math.max(82, (type(up) == "table" and tonumber(up.repNeeded)) or 40)
		if repDelta < -2 or repAfter < repFloor then
			LastSwapAt = os.clock()
			return
		end
		local reason = (tonumber(prev.owed) or 0) > 0 and "debt" or "renovate"
		LastSwapAt = os.clock()
		local ev = req("EvictTenant", worst.id, reason)
		if ev.ok then
			refreshState(true)
			cleanDirtyRooms()
			refreshState(true)
			negotiate()
		end
		return
	end
end
local RulesAttemptAt = 0
local LastJks = nil
local StaffTried = {}
local FacilitiesDead = false
local spendableCash
local function ensureRulesAndOpen()
	if os.clock() - RulesAttemptAt < 600 then return end
	RulesAttemptAt = os.clock()
	if LocalPlayer:GetAttribute("KosanClosed") == true then
		local _ = req("SetKosanOpen", true)
	end
	local _ = req("SetRules", { overnight = "izin", quiet = true,
		visitors = "siang", pets = false, curfew = false })
	local jks = workspace:GetAttribute("JKS_Events")
	if jks and jks ~= LastJks then
		LastJks = jks
	end
	do
		local stage = tonumber(State and State.stage) or 1
		local owned = {}
		for _, st in ipairs(State and State.staff or {}) do
			if type(st) == "table" and st.role then owned[st.role] = st end
		end
		local defs = {
			{ id = "ops1", hire = 360000, salary = 105000, train = true },
			{ id = "ops2", hire = 660000, salary = 135000, train = true },
			{ id = "caretaker", hire = 270000, salary = 75000 },
			{ id = "receptionist", hire = 390000, salary = 105000 },
			{ id = "clean2", hire = 450000, salary = 90000, train = true },
			{ id = "tech2", hire = 540000, salary = 120000, train = true },
			{ id = "cs", hire = 480000, salary = 90000, stage = 2 },
			{ id = "clean3", hire = 450000, salary = 90000, train = true },
			{ id = "tech3", hire = 780000, salary = 120000, stage = 4, train = true },
			{ id = "tech4", hire = 1020000, salary = 120000, stage = 5, train = true },
		}
		local salaryTotal = 0
		for _, d in ipairs(defs) do
			if owned[d.id] then salaryTotal += d.salary end
		end
		local rooms = 0
		for _ in pairs(State and State.property and State.property.rooms or {}) do
			rooms += 1
		end
		local salaryCap = math.max(300000, rooms * 100000)
		for _, d in ipairs(defs) do
			if not owned[d.id] and not StaffTried[d.id]
				and stage >= (d.stage or 1)
				and spendableCash() > d.hire * 3
				and salaryTotal + d.salary <= salaryCap then
				local res = req("HireStaff", d.id)
				if res.ok then
					StaffTried[d.id] = true
					owned[d.id] = { role = d.id, level = 1 }
					salaryTotal += d.salary
				elseif res.err and tostring(res.err):find("Sudah punya") then
					StaffTried[d.id] = true
				end
				break
			end
		end
		local trainCost = { [2] = 750000, [3] = 1950000,
			[4] = 4500000, [5] = 10500000 }
		local best, bestLv = nil, 99
		for _, d in ipairs(defs) do
			local st = owned[d.id]
			local lv = st and (tonumber(st.level) or 1) or 99
			if d.train and st and lv < 5 and lv < bestLv then
				best, bestLv = d, lv
			end
		end
		if best and spendableCash() > (trainCost[bestLv + 1] or math.huge) * 4 then
			local _ = req("TrainStaff", best.id)
		end
	end
	local phone = req("PhoneSync")
	local trash = type(phone) == "table" and phone.trash or nil
	if type(trash) == "table" then
		local big, cap = tonumber(trash.big) or 0, tonumber(trash.bigCap) or 20
		if not trash.truck and big >= cap * 0.8 then
			local _ = req("TrashCallTruck")
		end
		if type(trash.bagNext) == "table" and (tonumber(trash.bagNext.cost) or math.huge) < spendableCash() / 10 then
			local _ = req("UpgradeTrashBag")
		end
		if type(trash.binNext) == "table" and (tonumber(trash.binNext.cost) or math.huge) < spendableCash() / 10 then
			local _ = req("UpgradeTrashBin")
		end
	end
	local police = type(phone) == "table" and phone.police or nil
	if type(police) == "table" then
		if not police.active and (tonumber(police.patrolShieldLeft) or 0) <= 0
			and (tonumber(police.patrolCooldown) or 0) <= 0 then
			local _ = req("PhoneCallPolice")
		end
	end
	local fac = State and State.facilities and State.facilities.list or State and State.facilities
	if type(fac) == "table" then
		for _, name in ipairs({ "kitchen", "laundry" }) do
			local f = fac[name]
			local tier = type(f) == "table" and (tonumber(f.tier) or tonumber(f.level) or 0) or 0
			local target = name == "kitchen" and 3 or 2
			if tier < target and spendableCash() > 20000000 and not FacilitiesDead then
				local res = req("BuildFacility", name)
				if res.err == "unknown_action" then FacilitiesDead = true end
				break
			end
		end
		local laundry = fac.laundry
		if type(laundry) == "table" and (tonumber(laundry.tier) or 0) >= 1
			and (tonumber(laundry.price) or 0) < 75000 then
			local _ = req("SetLaundryPrice", 75000)
		end
	end
end
local function progression()
	ensureRulesAndOpen()
	local cash = tonumber(State and State.cash) or 0
	local up = State and State.upgrade
	if type(up) == "table" and up.cost and os.clock() - ProgressionAttemptAt > 30
		and cash >= (tonumber(up.cost) or math.huge)
		and (tonumber(up.tenantsHave) or 0) >= (tonumber(up.tenantsNeeded) or 0)
		and (tonumber(up.repHave) or 0) >= (tonumber(up.repNeeded) or 0) then
		ProgressionAttemptAt = os.clock()
		local _ = req("Upgrade")
		refreshState(true)
		return
	end
	local extras = State and State.extras
	local stageNow = State and State.property and State.property.stage or 1
	if type(up) == "table" and type(extras) == "table"
		and not extras.expansion and extras.expansionCost
		and (tonumber(extras.expansionStage) or 1) <= stageNow
		and os.clock() - ProgressionAttemptAt > 30
		and (tonumber(up.repHave) or 0) < (tonumber(up.repNeeded) or 0)
		and cash >= (tonumber(extras.expansionCost) or math.huge) * 1.5 then
		ProgressionAttemptAt = os.clock()
		local res = req("BuyExpansion")
		refreshState(true)
		if res.ok then return end
	end
	local reserve = 1000000
	if type(up) == "table" and up.cost
		and (tonumber(up.repHave) or 0) >= (tonumber(up.repNeeded) or 0) then
		reserve = math.max(reserve, math.min(tonumber(up.cost) or reserve,
			math.floor(cash * 0.5)))
	end
	for _, e in ipairs(roomsSorted()) do
		if e.room.unlocked and not e.room.renovated then
			local cost = tonumber(e.room.renovateCost) or 2700000
			if cash >= cost + reserve or (cash >= cost and #rentableRooms() == 0) then
				local res = req("RenovateRoom", e.id)
				if res.ok then
					cash -= cost
					refreshState(true)
				end
			else
			end
		end
	end
end
local ATTRS = { "comfort", "cooling", "storage", "productivity", "entertainment", "luxury", "cleanliness" }
local WEIGHTS = { comfort = 0.24, cooling = 0.20, storage = 0.06, productivity = 0.08,
	entertainment = 0.18, luxury = 0.20, cleanliness = 0.04 }
local CAPS = { comfort = 12, cooling = 9, storage = 10, productivity = 9,
	entertainment = 10, luxury = 12, cleanliness = 8 }
local function modelQ(attrLists)
	local total = 0
	for _, attr in ipairs(ATTRS) do
		local list = {}
		for _, v in ipairs(attrLists[attr] or {}) do table.insert(list, v) end
		table.sort(list, function(a, b) return a > b end)
		local eff, mult = 0, 1
		for _, v in ipairs(list) do
			eff += v * mult
			mult *= 0.6
		end
		eff = math.min(eff, CAPS[attr])
		total += WEIGHTS[attr] * (eff / CAPS[attr]) * 100
	end
	return total
end
local function findSpot(stage, roomId, item, existing)
	if not Placement or not Placement.Validate or not Placement.Room then return nil end
	local okRoom, rect = pcall(Placement.Room, stage, roomId)
	if not okRoom or type(rect) ~= "table" then return nil end
	local checks = 0
	if item.place == "surface" then
		for _, host in ipairs(existing) do
			local top = Placement.SurfaceTop and Placement.SurfaceTop[host.id]
			if (host.y or 0) == 0 and top then
				for _, y in ipairs({ top }) do
					for _, yaw in ipairs({ 0, 90, 180, 270 }) do
						for dx = -2, 2, 0.5 do
							for dz = -2, 2, 0.5 do
								local rec = { id = item.id, x = host.x + dx,
									z = host.z + dz, y = y, yaw = yaw }
								local ok, valid = pcall(Placement.Validate, stage,
									roomId, rec, existing, nil)
								if ok and valid then return rec end
								checks += 1
								if checks % 1500 == 0 then task.wait() end
							end
						end
					end
				end
			end
		end
		return nil
	end
	local ys = { 0 }
	if item.place == "wall" or item.wallMount then ys = { 3, 4.5, 6, 1.5 }
	elseif item.place == "ceiling" then ys = { rect.height or 8 } end
	for _, yaw in ipairs({ 0, 90, 180, 270 }) do
		for _, y in ipairs(ys) do
			local x = rect.x0
			while x <= rect.x1 do
				local z = rect.z0
				while z <= rect.z1 do
					local rec = { id = item.id, x = x, z = z, y = y, yaw = yaw }
					local ok, valid = pcall(Placement.Validate, stage, roomId, rec, existing, nil)
					if ok and valid then return rec end
					checks += 1
					if checks % 1500 == 0 then task.wait() end
					z += 0.5
				end
				x += 0.5
			end
		end
	end
	return nil
end
local FloorFinishTried = {}
local FurnishBlacklist = {}
local GlobalDropCount = {}
local LastStageTarget = 0
local BuildModeUntil = 0
local SellExcessAt = 0
local function sellInventoryExcess()
	if os.clock() - SellExcessAt < 300 then return end
	SellExcessAt = os.clock()
	local inv = State and State.inventory
	if type(inv) ~= "table" then return end
	local keep = math.max(8, #roomsSorted())
	local sold = 0
	for id, count in pairs(inv) do
		local n = tonumber(count) or 0
		local item = Catalog and Catalog.ById and Catalog.ById[id]
		if n > keep and item and not item.pass and not item.robuxOnly then
			for _ = 1, n - keep do
				if sold >= 20 then return end
				local res = req("SellItem", nil, id)
				if res.err == "rate_limited" or res.err == "busy" then return end
				if not res.ok then break end
				inv[id] = (tonumber(inv[id]) or 1) - 1
				sold += 1
				task.wait(0.3)
			end
		end
	end
end
local CommunalAttemptAt = 0
local function inventoryCount(id)
	local inv = State and State.inventory
	if type(inv) == "table" then return tonumber(inv[id]) or 0 end
	return 0
end
local function tryFloorFinish(entry, budget, attrLists)
	if FloorFinishTried[entry.id] then return 0 end
	local cur = entry.room.floorFinish
	if cur and cur ~= "floor_semen" and cur ~= "floor_tegel"
		and cur ~= "floor_keramik_putih" and cur ~= "floor_vinyl_abu" then return 0 end
	if not Catalog.Finishes or type(Catalog.Finishes.floor) ~= "table" then return 0 end
	local stage = State and State.property and State.property.stage or 1
	local baseQ = modelQ(attrLists)
	local best, bestScore = nil, 0
	for _, fin in ipairs(Catalog.Finishes.floor) do
		if fin.price and fin.price > 0 and fin.price <= budget
			and not fin.gems and not fin.pass and not fin.robuxOnly
			and (fin.unlock and fin.unlock.stage or 1) <= stage
			and type(fin.attrs) == "table" and fin.id ~= cur then
			for _, attr in ipairs(ATTRS) do
				local v = fin.attrs[attr] or 0
				if v > 0 then table.insert(attrLists[attr], v) end
			end
			local dq = modelQ(attrLists) - baseQ
			for _, attr in ipairs(ATTRS) do
				if (fin.attrs[attr] or 0) > 0 then table.remove(attrLists[attr]) end
			end
			local score = dq / (fin.price / 1e6)
			if dq > 0.05 and score > bestScore then best, bestScore = fin, score end
		end
	end
	if not best then return 0 end
	local res = req("SetFloor", entry.id, best.id)
	if res.ok then
		FloorFinishTried[entry.id] = true
		for _, attr in ipairs(ATTRS) do
			local v = best.attrs[attr] or 0
			if v > 0 then table.insert(attrLists[attr], v) end
		end
		return best.price
	end
	return 0
end
local function tryCommunal(budget)
	if os.clock() - CommunalAttemptAt < 600 then return 0 end
	local stage = State and State.property and State.property.stage or 1
	local count = 0
	local commons = State.property and State.property.commons
	local zoneExisting = {}
	local function zoneList(zoneId)
		zoneExisting[zoneId] = zoneExisting[zoneId] or {}
		return zoneExisting[zoneId]
	end
	if type(commons) == "table" then
		for zoneId, zone in pairs(commons) do
			if type(zone) == "table" then
				for _, f in ipairs(zone.furniture or {}) do
					if type(f) == "table" and f.id then
						local item = Catalog.ById and Catalog.ById[f.id]
						if item and item.category == "Communal" then count += 1 end
						table.insert(zoneList(zoneId), { id = f.id, uid = f.uid,
							x = f.x or 0, z = f.z or 0, y = f.y or 0,
							yaw = f.yaw or 0 })
					end
				end
			end
		end
	end
	for _, order in ipairs(State.orders or {}) do
		if type(order) == "table" and type(order.items) == "table" then
			for _, f in ipairs(order.items) do
				if type(f) == "table" and f.id then
					local item = Catalog.ById and Catalog.ById[f.id]
					if item and item.category == "Communal" then count += 1 end
					table.insert(zoneList(tostring(order.roomId)),
						{ id = f.id, uid = f.uid, x = f.x or 0, z = f.z or 0,
							y = f.y or 0, yaw = f.yaw or 0 })
				end
			end
		end
	end
	if count >= 6 then return 0 end
	local items = {}
	for _, item in ipairs(Catalog.Items) do
		if item.category == "Communal" and not item.pass and not item.robuxOnly
			and (item.unlock and item.unlock.stage or 1) <= stage
			and item.place == "floor" then
			table.insert(items, item)
		end
	end
	table.sort(items, function(a, b) return a.price < b.price end)
	local planned, spent, zoneUsed = {}, 0, "BACKYARD"
	for _, zoneId in ipairs({ "BACKYARD", "LOBBY", "ROOF", "COR1" }) do
		planned, spent, zoneUsed = {}, 0, zoneId
		local trialExisting = {}
		for _, e in ipairs(zoneExisting[zoneId] or {}) do
			table.insert(trialExisting, e)
		end
		for _, item in ipairs(items) do
			if count + #planned >= 6 then break end
			if spent + item.price <= budget then
				local rec = findSpot(stage, zoneId, item, trialExisting)
				if rec then
					table.insert(planned, rec)
					table.insert(trialExisting, rec)
					spent += item.price
				end
			end
		end
		if #planned > 0 then break end
	end
	if #planned == 0 then
		if items[1] and budget >= items[1].price then
			CommunalAttemptAt = os.clock()
		end
		return 0
	end
	CommunalAttemptAt = os.clock()
	local res = nil
	for _ = 1, 12 do
		if #planned == 0 then break end
		res = req("PlaceDraft", zoneUsed, planned)
		if res.ok or not (res.index and planned[res.index]) then break end
		table.remove(planned, res.index)
		task.wait(0.3)
	end
	if res and res.ok then refreshState(true) end
	return res and res.ok and spent or 0
end
local function furnishOneRoom()
	if os.clock() < BuildModeUntil then return end
	if not Catalog or type(Catalog.Items) ~= "table" then
		return
	end
	local stage = State and State.property and State.property.stage or 1
	local cash = tonumber(State and State.cash) or 0
	local up = State and State.upgrade
	local reserve = 800000
	if type(up) == "table" and up.cost
		and (tonumber(up.repHave) or 0) >= (tonumber(up.repNeeded) or 0)
		then
		reserve = math.max(reserve, math.min(tonumber(up.cost) or reserve,
			math.floor(cash * 0.5)))
	end
	local budget = cash - reserve
	if budget < 300000 then return end
	local renovatedCount = 0
	for _, e in ipairs(roomsSorted()) do
		if e.room.unlocked and e.room.renovated then renovatedCount += 1 end
	end
	local perRoom = budget / math.max(1, renovatedCount)
	local stageTarget = 55
	if perRoom >= 25000000 then stageTarget = 100
	elseif perRoom >= 12000000 then stageTarget = 80
	elseif perRoom >= 6000000 then stageTarget = 70
	elseif perRoom >= 3000000 then stageTarget = 62 end
	if stageTarget ~= LastStageTarget then
		LastStageTarget = stageTarget
	end
	local candidates = {}
	for _, e in ipairs(roomsSorted()) do
		local roomTarget = stageTarget
		if e.room.unlocked and e.room.renovated
			and (not e.room.rentalBlock or e.room.rentalBlock == "furnish"
				or e.room.occupied or e.room.tenant)
			and (tonumber(e.room.quality) or 0) < roomTarget
			and not (FurnishCooldown[e.id] and os.clock() - FurnishCooldown[e.id] < 60) then
			e.target = roomTarget
			table.insert(candidates, e)
		end
	end
	table.sort(candidates, function(a, b)
		local ao = (a.room.occupied or a.room.tenant) and 1 or 0
		local bo = (b.room.occupied or b.room.tenant) and 1 or 0
		if ao ~= bo then return ao < bo end
		return (tonumber(a.room.quality) or 0) < (tonumber(b.room.quality) or 0)
	end)
	local entry = candidates[1]
	if not entry then
		return
	end
	local target = entry.target or 70
	local room = entry.room
	local existing = {}
	local attrLists = {}
	for _, attr in ipairs(ATTRS) do attrLists[attr] = {} end
	local hasCat = {}
	for _, f in ipairs(room.furniture or {}) do
		if type(f) == "table" and f.id then
			table.insert(existing, { id = f.id, uid = f.uid, x = f.x or 0, z = f.z or 0,
				y = f.y or 0, yaw = f.yaw or 0 })
			local item = Catalog.ById and Catalog.ById[f.id]
			if item then
				hasCat[item.category] = true
				for _, attr in ipairs(ATTRS) do
					local v = item.attrs and item.attrs[attr] or 0
					if v > 0 then table.insert(attrLists[attr], v) end
				end
			end
		end
	end
	for _, order in ipairs(State.orders or {}) do
		if type(order) == "table" and tostring(order.roomId) == entry.id
			and type(order.items) == "table" then
			for _, f in ipairs(order.items) do
				if type(f) == "table" and f.id then
					table.insert(existing, { id = f.id, uid = f.uid, x = f.x or 0,
						z = f.z or 0, y = f.y or 0, yaw = f.yaw or 0 })
					local item = Catalog.ById and Catalog.ById[f.id]
					if item then
						hasCat[item.category] = true
						for _, attr in ipairs(ATTRS) do
							local v = item.attrs and item.attrs[attr] or 0
							if v > 0 then table.insert(attrLists[attr], v) end
						end
					end
				end
			end
		end
	end
	local gapCap = math.max(0, target - (tonumber(room.quality) or 0)) * 250000 + 2000000
	budget = math.min(budget, gapCap)
	local floorSpent = tryFloorFinish(entry, budget, attrLists)
	budget -= floorSpent
	budget -= tryCommunal(budget)
	local planned, plannedCount, spent = {}, {}, 0
	local failedIds = {}
	for _, f in ipairs(existing) do
		plannedCount[f.id] = (plannedCount[f.id] or 0) + 1
	end
	local function effPrice(item)
		local inRoom = 0
		for _, f in ipairs(room.furniture or {}) do
			if f.id == item.id then inRoom += 1 end
		end
		local plannedNew = math.max(0, (plannedCount[item.id] or 0) - inRoom)
		if inventoryCount(item.id) - plannedNew > 0 then return 0 end
		return item.price
	end
	local function tryAdd(item)
		local price = effPrice(item)
		if spent + price > budget then return false end
		local rec = findSpot(stage, entry.id, item, existing)
		if not rec then
			failedIds[item.id] = true
			return false
		end
		table.insert(planned, rec)
		table.insert(existing, rec)
		plannedCount[item.id] = (plannedCount[item.id] or 0) + 1
		hasCat[item.category] = true
		spent += price
		for _, attr in ipairs(ATTRS) do
			local v = item.attrs[attr] or 0
			if v > 0 then table.insert(attrLists[attr], v) end
		end
		return true
	end
	for _, cat in ipairs({ "Beds", "Cooling", "Storage" }) do
		if not hasCat[cat] then
			local best = nil
			for _, item in ipairs(Catalog.Items) do
				if item.category == cat and not item.pass and not item.robuxOnly
					and not (FurnishBlacklist[entry.id]
						and FurnishBlacklist[entry.id][item.id])
					and (item.unlock and item.unlock.stage or 1) <= stage
					and (item.place == "floor" or item.place == "wall" or item.place == "ceiling")
					and (not best or item.price < best.price) then
					best = item
				end
			end
			if best then tryAdd(best) end
		end
	end
	local serverQ = tonumber(entry.room.quality) or 0
	local modelTarget = target + math.max(0, modelQ(attrLists) - serverQ)
	while modelQ(attrLists) < modelTarget and #planned < 40 do
		local baseQ = modelQ(attrLists)
		local best, bestScore = nil, 0
		for _, item in ipairs(Catalog.Items) do
			local cat = item.category
			if not item.pass and not item.robuxOnly and cat ~= "Premium"
				and cat ~= "Finishes" and cat ~= "Communal" and cat ~= "Balcony"
				and cat ~= "Outdoor" and cat ~= "Partitions" and cat ~= "Curtains"
				and (item.unlock and item.unlock.stage or 1) <= stage
				and (item.place == "floor" or item.place == "wall" or item.place == "ceiling"
					or item.place == "surface")
				and item.price > 0 and spent + effPrice(item) <= budget
				and not failedIds[item.id]
				and not (FurnishBlacklist[entry.id] and FurnishBlacklist[entry.id][item.id])
				and (GlobalDropCount[item.id] or 0) < 3
				and (plannedCount[item.id] or 0) < (cat == "Beds" and 2
					or cat == "Cooling" and 6 or 12) then
				for _, attr in ipairs(ATTRS) do
					local v = item.attrs[attr] or 0
					if v > 0 then table.insert(attrLists[attr], v) end
				end
				local dq = modelQ(attrLists) - baseQ
				for _, attr in ipairs(ATTRS) do
					if (item.attrs[attr] or 0) > 0 then table.remove(attrLists[attr]) end
				end
				if dq > 0.05 then
					local maintPenalty = (item.maint and item.maint.type ~= "none") and 1.6 or 1
					local score = dq / (math.max(effPrice(item), 10000) / 1e6 * maintPenalty)
					if score > bestScore then best, bestScore = item, score end
				end
			end
		end
		if not best then break end
		tryAdd(best)
	end
	if #planned == 0 then
		FurnishCooldown[entry.id] = os.clock()
		return
	end
	local res, batch = nil, {}
	local sentOk = 0
	for start = 1, #planned, 6 do
		local chunk = {}
		for i = start, math.min(start + 5, #planned) do
			table.insert(chunk, planned[i])
		end
		for _ = 1, 30 do
			if #chunk == 0 then break end
			res = req("PlaceDraft", entry.id, chunk)
			if res.ok or not (res.index and chunk[res.index]) then break end
			FurnishBlacklist[entry.id] = FurnishBlacklist[entry.id] or {}
			FurnishBlacklist[entry.id][chunk[res.index].id] = true
			GlobalDropCount[chunk[res.index].id] =
				(GlobalDropCount[chunk[res.index].id] or 0) + 1
			table.remove(chunk, res.index)
			task.wait(0.25)
		end
		if res and res.ok then
			sentOk += #chunk
			for _, rec in ipairs(chunk) do table.insert(batch, rec) end
		end
	end
	if sentOk > 0 then
		local _ = req("FinishDesign")
		BuildModeUntil = os.clock() + 1
		res = { ok = true, order = res and res.order }
	end
	FurnishCooldown[entry.id] = os.clock()
	sellInventoryExcess()
	if res and res.ok then
		refreshState(true)
	end
end
local function autoClaim()
	if os.clock() - LastClaimAt < 55 then return end
	LastClaimAt = os.clock()
	local offState = req("OfflineState")
	if offState.ok and type(offState.pending) == "table"
		and (tonumber(offState.pending.amount) or 0) > 0 then
		local _ = req("ClaimOffline")
	end
	local daily = req("DailyState")
	if daily.ok and daily.canClaim then
		local _ = req("DailyClaim")
	end
	if not GroupClaimTried and daily.ok and type(daily.group) == "table"
		and daily.group.enabled and not daily.group.claimed then
		local res = req("GroupClaim")
		if res.ok then GroupClaimTried = true end
	end
	local quest = req("QuestState")
	if quest.ok and type(quest.list) == "table" then
		for _, q in ipairs(quest.list) do
			if q.done and not q.claimed and q.i then
				local _ = req("QuestClaim", q.i)
				task.wait(0.3)
			end
		end
		if type(quest.bonus) == "table" and quest.bonus.ready and not quest.bonus.claimed then
			local _ = req("QuestClaim", "bonus")
		end
	end
	local spin = req("SpinState")
	if spin.ok then
		local tickets = tonumber(spin.tickets) or 0
		local count = nil
		if (tonumber(spin.freeIn) or 1) <= 0 then count = 1
		elseif tickets >= 10 then count = 10
		elseif tickets >= 1 then count = 1 end
		if count then
			local run = req("SpinRun", count)
			if run.ok then
				local _ = req("SpinClaim")
			end
		end
	end
	local pet = req("PetState")
	if pet.ok then
		local pt = tonumber(pet.tickets) or 0
		if pt >= 1 then
			local count = pt >= 10 and 10 or 1
			local _ = req("PetRoll", "kucing", count)
		end
	end
	local cat = workspace:FindFirstChild("KucingSultan")
	if cat and cat:IsA("BasePart") then
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.CFrame = cat.CFrame + Vector3.new(0, 3, 4)
			task.wait(0.4)
			for _, d in ipairs(workspace:GetDescendants()) do
				if d:IsA("ProximityPrompt") and d.Enabled
					and (d.Parent and d.Parent:IsA("BasePart"))
					and (d.Parent.Position - cat.Position).Magnitude < 12 then
					local hay = string.lower(d.Name .. " " .. tostring(d.ActionText)
						.. " " .. tostring(d.ObjectText))
					if string.find(hay, "elus") or string.find(hay, "pet")
						or string.find(hay, "kucing") or string.find(hay, "sultan") then
						pcall(function() fireproximityprompt(d) end)
					end
				end
			end
		end
	end
end
local function autoThief()
	local folder = workspace:FindFirstChild("ThiefEvents")
	if not folder then return end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	for _, thief in ipairs(folder:GetChildren()) do
		if thief:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
			local state = thief:GetAttribute("State")
			if state == "Intruding" or state == "Escaping" then
				local root = thief:FindFirstChild("HumanoidRootPart") or thief.PrimaryPart
				if root then
					hrp.CFrame = root.CFrame + Vector3.new(0, 3, 4)
					task.wait(0.35)
				end
				local _ = req("ThiefAction", "capture")
				return
			elseif state == "Captured" or state == "Escorting" then
				local root = thief:FindFirstChild("HumanoidRootPart") or thief.PrimaryPart
				if root then
					hrp.CFrame = root.CFrame + Vector3.new(0, 2, 3)
					task.wait(0.4)
				end
				local hx, hy, hz = thief:GetAttribute("HoldingX"),
					thief:GetAttribute("HoldingY"), thief:GetAttribute("HoldingZ")
				if hx and hy and hz then
					hrp.CFrame = CFrame.new(hx, hy + 3, hz)
					task.wait(0.4)
				end
				return
			elseif state == "WaitingForPolice" and not ThiefPoliceCalled[thief] then
				ThiefPoliceCalled[thief] = true
				local _ = req("ThiefAction", "call_police")
				return
			end
		end
	end
end
cleanDirtyRooms = function()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	for _, e in ipairs(roomsSorted()) do
		if e.room.rentalBlock == "clean"
			and not (CleanCooldown[e.id] and os.clock() - CleanCooldown[e.id] < 30) then
			CleanCooldown[e.id] = os.clock()
			local prompt, promptPos, bestDist = nil, nil, math.huge
			for _, inst in ipairs(workspace:GetDescendants()) do
				if inst:IsA("ProximityPrompt") and inst.Enabled then
					local text = string.lower(inst.ActionText .. " " .. inst.ObjectText)
					local parent = inst.Parent
					if (text:find("bersihkan", 1, true) or text:find("clean", 1, true))
						and (text:find(e.id, 1, true)
							or (parent and parent.Name:find(e.id, 1, true))) then
						local pos = parent and (parent:IsA("Attachment") and parent.WorldPosition
							or parent:IsA("BasePart") and parent.Position) or nil
						if pos then
							local dist = (pos - hrp.Position).Magnitude
							if dist < bestDist then
								bestDist, prompt, promptPos = dist, inst, pos
							end
						end
					end
				end
			end
			if prompt and bestDist > 250 then
				prompt, promptPos = nil, nil
			end
			if prompt and promptPos then
				hrp.CFrame = CFrame.new(promptPos + Vector3.new(0, 2, 3))
				task.wait(0.4)
				if fireproximityprompt then
					pcall(fireproximityprompt, prompt)
					task.wait(1)
					refreshState(true)
				else
				end
			else
			end
			return
		end
	end
end
local function tick()
	if Busy or Destroyed then return end
	if not (Flags.autoPlay or Flags.autoFurnish or Flags.autoClaim or Flags.autoThief or Flags.autoSwap) then
		return
	end
	Busy = true
	local ok, _ = pcall(function()
		refreshState(false)
		if not State then return end
		if Flags.autoPlay then
			cleanDirtyRooms()
			collectRent()
			repairIssues()
			refreshState(false)
			resolveDrama()
			collectDebts()
			progression()
			refreshState(false)
			negotiate()
		end
		if Flags.autoFurnish then
			refreshState(false)
			furnishOneRoom()
		end
		if Flags.autoSwap then autoSwap() end
		if Flags.autoClaim then autoClaim() end
		if Flags.autoThief then autoThief() end
		refreshState(false)
		end)
	Busy = false
	if not ok then
	end
end
local SharedReturnCFrame = nil
local PasarBusyUntil = 0
local NatalStateAt = 0
local PasarErrLoggedAt = 0
local PasarGrillAt = {}
local PasarManageAt = 0
local function hrpNow()
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end
spendableCash = function()
	local cash = tonumber(State and State.cash) or 0
	local reserve = 800000
	local up = State and State.upgrade
	if type(up) == "table" and up.cost
		and (tonumber(up.repHave) or 0) >= (tonumber(up.repNeeded) or 0)
		then
		reserve = math.max(reserve, math.min(tonumber(up.cost) or reserve,
			math.floor(cash * 0.5)))
	end
	return cash - reserve
end
local PASAR_LICENSE = { boba = 7500000, geprek = 4500000, lele = 2400000 }
local PASAR_TIER = { lele = 1, geprek = 2, boba = 3 }
local function pasarManage(st)
	if os.clock() - PasarManageAt < 5 then return end
	PasarManageAt = os.clock()
	refreshState(false)
	local biz = type(st.biz) == "table" and st.biz or {}
	local chosen = nil
	for id in pairs(biz) do
		if not chosen or (PASAR_TIER[id] or 0) > (PASAR_TIER[chosen] or 0) then
			chosen = id
		end
	end
	if chosen and chosen ~= "boba" and spendableCash() >= PASAR_LICENSE.boba then
		local price = PASAR_LICENSE.boba
		if PasarDefs and PasarDefs.Biz and PasarDefs.Biz.boba
			and PasarDefs.Biz.boba.license then
			price = PasarDefs.Biz.boba.license
		end
		local _ = req("BeachBuy", "boba", price)
		return
	end
	if not chosen then
		local budget = spendableCash()
		local want = budget >= PASAR_LICENSE.boba and "boba"
			or budget >= PASAR_LICENSE.lele and "lele" or nil
		if want then
			local price = PASAR_LICENSE[want]
			if PasarDefs and PasarDefs.Biz and PasarDefs.Biz[want]
				and PasarDefs.Biz[want].license then
				price = PasarDefs.Biz[want].license
			end
			local _ = req("BeachBuy", want, price)
		end
		return
	end
	if st.active ~= chosen and (tonumber(st.cooldown) or 0) <= 0 then
		local _ = req("BeachActivate", chosen)
		return
	end
	local info = biz[chosen]
	if type(info) ~= "table" then return end
	local level = tonumber(info.level) or 1
	local wantGrade = level >= 3 and "signature" or level >= 2 and "premium" or "standard"
	local held = tonumber(info.held) or 0
	local cap = tonumber(info.cap) or 20
	local gradeStock = type(info.stock) == "table" and (tonumber(info.stock[info.grade]) or 0) or held
	if info.grade ~= wantGrade and gradeStock <= 2 then
		local _ = req("BeachGrade", chosen, wantGrade)
		return
	end
	if held < cap - 10 or (type(info.stock) == "table"
		and (tonumber(info.stock[wantGrade]) or 0) < 5 and held < cap) then
		local count = math.min(10, cap - held)
		if count > 0 and spendableCash() > 200000 then
			local _ = req("BeachRestock", chosen, wantGrade, count)
			return
		end
	end
	if level < 3 then
		local cost = level == 1 and 12000000 or 45000000
		if PasarDefs and PasarDefs.Upgrade and PasarDefs.Upgrade[level + 1] then
			cost = PasarDefs.Upgrade[level + 1]
		end
		if spendableCash() >= cost then
			local _ = req("BeachUpgrade", chosen)
		end
	end
end
local function pasarTeleportStation(step)
	local hrp = hrpNow()
	if not hrp then return end
	local plot = LocalPlayer:GetAttribute("BeachPlot")
	local market = workspace:FindFirstChild("BeachMarket")
	local shop = market and plot and market:FindFirstChild("Shop" .. tostring(plot))
	local stations = shop and shop:FindFirstChild("Stations")
	if not stations then return end
	local stationName = nil
	if PasarDefs and PasarDefs.Station then
		local ok, name = pcall(function() return PasarDefs:Station(step) end)
		if ok then stationName = name end
	end
	local station = stationName and stations:FindFirstChild(stationName)
	if not station then
		local prefix = tostring(step):match("^[^:]+") or ""
		for _, child in ipairs(stations:GetChildren()) do
			if string.lower(child.Name):find(prefix, 1, true) then
				station = child
				break
			end
		end
	end
	if not station then station = stations:FindFirstChild("serve") end
	if station and station:IsA("BasePart") then
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local y = station.Position.Y - 2 + (hum and hum.HipHeight or 2)
			+ hrp.Size.Y / 2 + 0.1
		if char then
			char:PivotTo(CFrame.new(station.Position.X, y, station.Position.Z))
		end
	elseif shop then
		local pivot = shop:GetPivot()
		hrp.CFrame = CFrame.new(pivot.Position + Vector3.new(0, 3, 0))
	end
end
task.spawn(function()
	while not Destroyed do
		if not Flags.autoPasar then
			if SharedReturnCFrame and not Flags.autoNatal then
				local hrp = hrpNow()
				if hrp then hrp.CFrame = SharedReturnCFrame end
				SharedReturnCFrame = nil
			end
			task.wait(1)
			continue
		end
		local hrp = hrpNow()
		if hrp and not SharedReturnCFrame then SharedReturnCFrame = hrp.CFrame end
		local st = req("BeachState")
		if not st.ok then
			task.wait(2)
			continue
		end
		pasarManage(st)
		local queue = type(st.queue) == "table" and st.queue or {}
		local order = nil
		for _, o in ipairs(queue) do
			if not o.by or o.by == "player" then
				if not order or (tonumber(o.at) or 0) > (tonumber(order.at) or 0)
					or ((tonumber(o.at) or 0) == (tonumber(order.at) or 0)
						and (tonumber(o.left) or 99) < (tonumber(order.left) or 99)) then
					order = o
				end
			end
		end
		if not order then
			task.wait(1)
			continue
		end
		PasarBusyUntil = os.clock() + 6
		local steps = type(order.steps) == "table" and order.steps or {}
		local at = tonumber(order.at) or 0
		local step = steps[at + 1] or "serve"
		if step == "flip" and PasarGrillAt[order.id] then
			local age = os.clock() - PasarGrillAt[order.id]
			if age < 2.7 then task.wait(2.7 - age) end
		end
		if not Flags.autoPasar then continue end
		pasarTeleportStation(step)
		local hold = step == "chop" and 0.6 or step == "pack" and 0.5
			or (tostring(step):sub(1, 4) == "pour" and 1) or 0
		if hold > 0 then task.wait(hold) end
		local res = req("BeachStep", order.id, step)
		if step == "grill" and res.ok then PasarGrillAt[order.id] = os.clock() end
		if res.served then
			PasarGrillAt[order.id] = nil
		elseif res.mistake then
			task.wait(10)
		elseif res.burnt then
			PasarGrillAt[order.id] = nil
		elseif res.lost then
			PasarGrillAt[order.id] = nil
		elseif not res.ok then
			if os.clock() - PasarErrLoggedAt > 10 then
				PasarErrLoggedAt = os.clock()
			end
			pasarTeleportStation(step)
			task.wait(0.5)
			task.wait(res.err == "rate_limited" and 2 or 1)
		end
		task.wait(0.15)
	end
end)
local NATAL_END = 1798995600
local NatalBlacklist = {}
task.spawn(function()
	while not Destroyed do
		if not Flags.autoNatal or os.time() >= NATAL_END then
			if SharedReturnCFrame and not Flags.autoPasar then
				local hrp = hrpNow()
				if hrp then hrp.CFrame = SharedReturnCFrame end
				SharedReturnCFrame = nil
			end
			task.wait(2)
			continue
		end
		local hrp = hrpNow()
		if Flags.autoPasar and os.clock() < PasarBusyUntil then
			task.wait(0.5)
			continue
		end
		if hrp and not SharedReturnCFrame then SharedReturnCFrame = hrp.CFrame end
		local folder = workspace:FindFirstChild("KadoNatal")
		if not folder or not hrp then
			task.wait(3)
			continue
		end
		local gifts = {}
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("BasePart") and not child:GetAttribute("Oleh")
				and not child:GetAttribute("Jatuh") then
				local untuk = child:GetAttribute("Untuk")
				if not untuk or untuk == LocalPlayer.UserId then
					if not (NatalBlacklist[child] and os.clock() - NatalBlacklist[child] < 10) then
						table.insert(gifts, child)
					end
				end
			end
		end
		table.sort(gifts, function(a, b)
			return (a.Position - hrp.Position).Magnitude < (b.Position - hrp.Position).Magnitude
		end)
		local kado = tonumber(LocalPlayer:GetAttribute("NatalKado")) or 0
		if #gifts > 0 and kado < 20 then
			local gift = gifts[1]
			local before = kado
			hrp.CFrame = CFrame.new(gift.Position + Vector3.new(0, 3, 0))
			task.wait(0.45)
			local after = tonumber(LocalPlayer:GetAttribute("NatalKado")) or 0
			if after <= before and gift.Parent then
				NatalBlacklist[gift] = os.clock()
			else
			end
			continue
		end
		if #gifts == 0 and kado == 0 and os.clock() - NatalStateAt < 15 then
			task.wait(2)
			continue
		end
		NatalStateAt = os.clock()
		local st = req("NatalState")
		if st.ok or st.kado ~= nil then
			kado = tonumber(st.kado) or kado
			local isi = tonumber(folder:GetAttribute("Isi")) or 0
			local target = tonumber(folder:GetAttribute("Target")) or 0
			local treeNearFull = target > 0 and isi / target >= 0.8
			if kado > 0 and (kado >= 10 or #gifts == 0 or st.setor == false or treeNearFull) then
				local pohon = folder:GetAttribute("Pohon")
				if typeof(pohon) == "Vector3" then
					hrp.CFrame = CFrame.new(pohon + Vector3.new(0, 3, 10))
					task.wait(0.3)
				end
				local dep = req("NatalTaruh")
				if type(dep.state) == "table" then st = dep.state end
			end
			local poin = tonumber(st.poin) or tonumber(LocalPlayer:GetAttribute("NatalPoin")) or 0
			while poin >= 500 and Flags.autoNatal and os.time() < NATAL_END do
				local g = req("NatalGacha", "poin", 10, 500)
				if not g.ok then break end
				if type(g.state) == "table" and g.state.poin then
					poin = tonumber(g.state.poin) or 0
				else
					poin -= 500
				end
				task.wait(0.4)
			end
			if poin >= 50 and NATAL_END - os.time() < 48 * 3600 then
				local _ = req("NatalGacha", "poin", 1, 50)
			end
		end
		task.wait(2)
	end
end)
task.spawn(function()
	refreshState(true)
	if State then
	end
	while not Destroyed do
		tick()
		task.wait(2)
	end
end)
genv.SAKIZU_JURAGAN = {
	destroy = function()
		Destroyed = true
		for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
		if ScreenGui then ScreenGui:Destroy() end
		genv.SAKIZU_JURAGAN = nil
	end,
}
