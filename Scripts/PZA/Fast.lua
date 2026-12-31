local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local gen = (getgenv and getgenv().SAKIZU_PZ_FAST_GEN or 0) + 1
if getgenv then getgenv().SAKIZU_PZ_FAST_GEN = gen end
local function alive() return not getgenv or getgenv().SAKIZU_PZ_FAST_GEN == gen end
local guiParent = nil
pcall(function() guiParent = gethui and gethui() end)
if not guiParent then guiParent = LocalPlayer:WaitForChild("PlayerGui", 10) end
if guiParent then
	local old = guiParent:FindFirstChild("SAKIZU_PZ_FAST")
	if old then old:Destroy() end
end
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "SAKIZU_PZ_FAST", false, 999
gui.IgnoreGuiInset, gui.ZIndexBehavior = true, Enum.ZIndexBehavior.Sibling
local M, ready, savedAuto = {}, false, nil
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local UI = {}
local function uiBase(class, parent, x, y, w, h, defaults, props)
	local o = Instance.new(class)
	if w then o.Size = UDim2.fromOffset(w, h) end
	if x then o.Position = UDim2.fromOffset(x, y) end
	for k, v in pairs(defaults) do o[k] = v end
	for k, v in pairs(props or {}) do o[k] = v end
	o.Parent = parent
	return o
end
function UI.frame(parent, x, y, w, h, props)
	return uiBase("Frame", parent, x, y, w, h, { BorderSizePixel = 0 }, props)
end
function UI.label(parent, text, x, y, w, h, props)
	return uiBase("TextLabel", parent, x, y, w, h,
		{ BackgroundTransparency = 1, Text = text, Font = PX, TextSize = 12, TextColor3 = WHITE }, props)
end
function UI.button(parent, x, y, w, h, props)
	return uiBase("TextButton", parent, x, y, w, h,
		{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1, Text = "",
			Font = PX, TextSize = 12, TextColor3 = WHITE, AutoButtonColor = false }, props)
end
function UI.checkbox(parent, x, y, on)
	local box = UI.frame(parent, x, y, 18, 18,
		{ BackgroundColor3 = on and WHITE or DARK, BorderColor3 = Color3.fromRGB(120, 120, 120), BorderSizePixel = 2 })
	local inner = UI.frame(box, 5, 5, 8, 8,
		{ BackgroundColor3 = Color3.fromRGB(10, 10, 10), Visible = on })
	return box, inner
end
local frame = UI.frame(gui, 20, 90, 220, 140,
	{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true, ZIndex = 10 })
local rootScale = Instance.new("UIScale")
rootScale.Parent = frame
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(math.min((vp.X - 16) / 220, (vp.Y - 16) / 140), 0.5, 1)
		frame.Position = UDim2.fromOffset(
			math.clamp(frame.Position.X.Offset, 0, math.max(0, vp.X - 220 * rootScale.Scale)),
			math.clamp(frame.Position.Y.Offset, 0, math.max(0, vp.Y - 140 * rootScale.Scale)))
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if alive() then fitScale() end end)
UI.frame(frame, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
local header = UI.frame(frame, 0, 2, nil, 30,
	{ Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = HEAD, Active = true })
UI.frame(header, 10, 11, 8, 8, { BackgroundColor3 = WHITE })
UI.label(header, "SAKIZU", 24, 0, nil, 30,
	{ Size = UDim2.new(1, -80, 0, 30), TextXAlignment = Enum.TextXAlignment.Left })
local function titleBtn(text, x)
	return UI.button(header, nil, 3, 24, 24,
		{ Position = UDim2.new(1, x, 0, 3), Text = text, TextSize = 15, TextColor3 = GREY })
end
local minBtn = titleBtn("-", -62)
local closeBtn = titleBtn("x", -34)
local iconBtn = UI.button(gui, 20, 90, 44, 44,
	{ Name = "FloatIcon", BorderSizePixel = 2, Text = "S", TextSize = 20, Visible = false, ZIndex = 10 })
UI.frame(iconBtn, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
minBtn.Activated:Connect(function()
	iconBtn.Position = frame.Position
	frame.Visible = false
	iconBtn.Visible = true
end)
local iconDrag, iconStart, iconFrameStart, iconMoved = nil, nil, nil, 0
iconBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		iconDrag, iconStart, iconFrameStart, iconMoved = input, input.Position, iconBtn.Position, 0
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if iconDrag and alive() and (input == iconDrag or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = input.Position - iconStart
		iconMoved = math.max(iconMoved, d.Magnitude)
		local vp = gui.AbsoluteSize
		iconBtn.Position = UDim2.fromOffset(
			math.clamp(iconFrameStart.X.Offset + d.X, 0, math.max(0, vp.X - 44)),
			math.clamp(iconFrameStart.Y.Offset + d.Y, 0, math.max(0, vp.Y - 44)))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == iconDrag then iconDrag = nil end
end)
iconBtn.Activated:Connect(function()
	if iconMoved >= 8 then return end
	frame.Position = iconBtn.Position
	frame.Visible = true
	iconBtn.Visible = false
	fitScale()
end)
closeBtn.Activated:Connect(function()
	if M.Game then
		if savedAuto then
			M.Game.State.Set("autoPlace", savedAuto.autoPlace)
			M.Game.State.Set("autoBattle", savedAuto.autoBattle)
		end
		pcall(function() M.Game.SetBoost(1) end)
	end
	if getgenv then getgenv().SAKIZU_PZ_FAST_GEN = gen + 1 end
	gui:Destroy()
end)
local dragging, dragStart, frameStart, dragInput = false, nil, nil, nil
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging, dragStart, frameStart, dragInput = true, input.Position, frame.Position, input
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if dragging and alive() and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = input.Position - dragStart
		local vp = gui.AbsoluteSize
		frame.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, math.max(0, vp.X - 220 * rootScale.Scale)),
			math.clamp(frameStart.Y.Offset + d.Y, 0, math.max(0, vp.Y - 140 * rootScale.Scale)))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragInput then dragging, dragInput = false, nil end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and alive() and input.KeyCode == Enum.KeyCode.RightShift then
		frame.Visible = not frame.Visible
	end
end)
local on = { play = false, meta = false }
local loopGen = { play = 0, meta = 0 }
local sceneId, sceneAt, clearedFor = nil, nil, 0, nil
local totals, xpAmount = {}, 3000
local function data()
	if M.Game and M.Game.PlayerData and M.Game.PlayerData.Get then
		local ok, d = pcall(function() return M.Game.PlayerData.Get() end)
		if ok and type(d) == "table" then return d end
	end
	return nil
end
local function remote(name)
	local f = ReplicatedStorage:FindFirstChild("Foundation")
	local r = f and f:FindFirstChild("Remotes")
	return r and r:FindFirstChild(name) or nil
end
local function applyBoost()
	local speed = tonumber(M.Game.State.Get("speed")) or 1
	local boost = math.max(1, math.min(2, 4 / speed))
	M.Game.SetBoost(boost)
end
local function playLoop(token)
	while alive() and on.play and token == loopGen.play do
		M.Game.State.Set("autoPlace", true)
		M.Game.State.Set("autoBattle", true)
		applyBoost()
		task.wait(5)
	end
end
local function refillLoop(token)
	while alive() and on.play and token == loopGen.play do
		local phase = M.Combat and M.Combat.Round and M.Combat.Round.Phase
		local need = false
		if phase == "playing" and M.Placement and M.Placement.Hotbar then
			if M.Placement.Hurry then pcall(function() M.Placement.Hurry(10) end) end
			for i = 1, M.Placement.Hotbar.Count or 0 do
				local okZ, zombieId = pcall(function() return M.Placement.SlotZombie(i) end)
				local okM, stockMax = pcall(function() return M.Placement.StockMax(i) end)
				local ok, stock = pcall(function() return M.Placement.StockLeft(i) end)
				if okZ and zombieId and okM and (tonumber(stockMax) or 0) > 0
					and ok and (tonumber(stock) or 0) <= 0 then need = true break end
			end
			local okV, used = pcall(function() return M.Placement.IsVialUsed() end)
			if okV and used then need = true end
		end
		if need then
			pcall(function() M.Placement.Refill() end)
			task.wait(3)
		else
			task.wait(0.5)
		end
	end
end
local function clearLoop(token)
	while alive() and on.play and token == loopGen.play do
		local phase = M.Combat and M.Combat.Round and M.Combat.Round.Phase
		local cur = M.Game.State.Get("sceneId")
		local age = os.clock() - sceneAt
		if cur and cur == sceneId and clearedFor ~= cur and phase == "playing" and age >= 3.5
			and (tonumber(M.Game.State.Get("humansLeft")) or 0) > 0 then
			local progress = M.WorldMap and M.WorldMap.Progress()
			local okE, expected = pcall(function()
				return M.Rules.SceneAt(progress.currentCountry, progress.sceneIndex, progress)
			end)
			if okE and expected == cur and progress.currentCountry ~= "" then
				local r = remote("WorldMap_SceneCleared")
				if r then
					clearedFor = cur
					r:FireServer(cur)
				end
			end
		end
		task.wait(0.25)
	end
end
local function bestCluster(radius)
	local world = M.Game and M.Game.World
	local store = world and world.store
	if not store then return nil end
	local humans = {}
	for i = 1, store.hi or 0 do
		if store.alive[i] and store.team[i] == 1 then
			humans[#humans + 1] = { x = store.x[i], y = store.y[i] }
		end
	end
	if #humans == 0 then return nil end
	local best, bestN = nil, -1
	for _, h in ipairs(humans) do
		local n = 0
		for _, o in ipairs(humans) do
			local dx, dy = o.x - h.x, o.y - h.y
			if dx * dx + dy * dy <= radius * radius then n += 1 end
		end
		if n > bestN then best, bestN = h, n end
	end
	return best.x, best.y, bestN
end
local function deployLoop(token)
	while alive() and on.play and token == loopGen.play do
		local phase = M.Combat and M.Combat.Round and M.Combat.Round.Phase
		if phase == "playing" and M.Placement and M.Placement.Hotbar then
			if M.Placement.Hurry then pcall(function() M.Placement.Hurry(10) end) end
			local cx, cy = bestCluster(4.6)
			if cx then
				pcall(function()
					if M.Placement.CanUseVial() then M.Placement.UseVial(cx, cy, true) end
				end)
			end
			for i = 1, M.Placement.Hotbar.Count or 0 do
				if not alive() or not on.play or token ~= loopGen.play then break end
				local okC, can = pcall(function() return M.Placement.CanPlace(i) end)
				if okC and can then
					if cx then
						pcall(function() M.Placement.Place(i, cx, cy, true, { standing = true }) end)
					end
				end
			end
		end
		task.wait(0.03)
	end
end
local function xpLoop(token)
	while alive() and on.play and token == loopGen.play do
		local d = data()
		if not d then
			task.wait(1)
		else
			local cap = M.Levels and M.Levels.TotalFor and M.Levels.TotalFor[99] or 109940
			local candidate, candidateXp, any = nil, nil, false
			if type(d.team) == "table" then
				for _, id in pairs(d.team) do
					local def = type(id) == "string" and M.Game.Defs.Zombies[id]
					if def and def.rollable and (tonumber(d.zombies and d.zombies[id]) or 0) > 0 then
						local xp = math.max(totals[id] or 0,
							tonumber(d.zombieXp and d.zombieXp[id]) or 0)
						if xp < cap then
							any = true
							if candidateXp == nil or xp < candidateXp then
								candidate, candidateXp = id, xp
							end
						end
					end
				end
			end
			if not any then
				return
			end
			local amount = math.min(xpAmount, cap - candidateXp)
			local r = remote("Levels_Report")
			if not r then return end
			local ok, result = pcall(function()
				return r:InvokeServer({ [candidate] = amount })
			end)
			local total = ok and type(result) == "table" and type(result.totals) == "table"
				and tonumber(result.totals[candidate]) or nil
			if total then
				local delta = total - candidateXp
				totals[candidate] = total
				if delta >= amount then
					xpAmount = math.min(3000, xpAmount + 500)
					task.wait(5)
				else
					xpAmount = math.max(500, math.min(3000, delta))
					local wait = math.clamp(xpAmount / 80, 5, 25)
					task.wait(wait)
				end
			else
				task.wait(20)
			end
		end
	end
end

local originalTeam, metaBusy = nil, false
local SYNERGY = { Hivemind = 1.25, PlagueKing = 1.12, Shrinker = 1.15,
	Gravecaller = 1.08, Leech = 1.05, QueenEclipse = 1.06, TickTock = 1.06 }
local function equipTeam(target)
	local r = remote("Incubator_SetTeam")
	if not r then return end
	for pass = 1, 3 do
		local d = data()
		if not d then break end
		local changed = 0
		for i, id in ipairs(target) do
			if d.team[i] ~= id then
				r:FireServer(i, id)
				changed += 1
				task.wait(0.5)
			end
		end
		if changed == 0 then break end
		task.wait(1)
	end
end
local function applyMeta()
	while metaBusy and alive() do task.wait(0.2) end
	if not alive() or not on.meta then return end
	metaBusy = true
	pcall(function()
	local d = data()
	if not d or not M.TeamRank then metaBusy = false return end
	if not originalTeam then originalTeam = table.clone(d.team) end
	local rows = {}
	for id, owned in pairs(d.zombies or {}) do
		local def = M.Game.Defs.Zombies[id]
		if def and def.rollable and (tonumber(owned) or 0) > 0 then
			local ok, strength = pcall(function() return M.TeamRank.Strength(d, id) end)
			if ok and strength then
				rows[#rows + 1] = { id = id, score = math.sqrt(math.max(strength, 0)) }
			end
		end
	end
	table.sort(rows, function(a, b) return a.score > b.score end)
	local slots = math.clamp(M.Placement.Hotbar.Count or 6, 1, 7)
	local cand = math.min(14, #rows)
	local best, bestScore, idx = nil, -1, {}
	local function search(start, depth)
		if depth == slots then
			local sum, mult = 0, 1
			for _, i in ipairs(idx) do
				sum += rows[i].score
				if SYNERGY[rows[i].id] then mult *= SYNERGY[rows[i].id] end
			end
			if sum * mult > bestScore then bestScore, best = sum * mult, table.clone(idx) end
			return
		end
		for i = start, cand - (slots - depth) + 1 do
			idx[depth + 1] = i
			search(i + 1, depth + 1)
		end
	end
	if cand >= slots then search(1, 0) end
	local target = {}
	if best then
		local chosen = {}
		for _, i in ipairs(best) do chosen[#chosen + 1] = rows[i] end
		table.sort(chosen, function(a, b) return a.score > b.score end)
		for _, r in ipairs(chosen) do target[#target + 1] = r.id end
	end
	equipTeam(target)
	end)
	metaBusy = false
end
local function restoreTeam()
	while metaBusy and alive() do task.wait(0.2) end
	if not alive() or on.meta then return end
	if not originalTeam then return end
	metaBusy = true
	pcall(function()
	equipTeam(originalTeam)
	end)
	originalTeam = nil
	metaBusy = false
end
local function addToggle(key, label, y, loopFn, onStart, onStop)
	local row = UI.button(frame, 10, y, 260, 24, {
		Size = UDim2.new(1, -20, 0, 24),
		BackgroundColor3 = ROWHL, BackgroundTransparency = 1, BorderSizePixel = 0 })
	local accent = UI.frame(row, 0, 0, 3, 24, { BackgroundColor3 = WHITE, Visible = false })
	local box, inner = UI.checkbox(row, 8, 3, false)
	UI.label(row, label, 34, 0, 150, 24, {
		Size = UDim2.new(1, -90, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd })
	local stateLbl = UI.label(row, "OFF", 210, 0, 40, 24, {
		Position = UDim2.new(1, -50, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(120, 120, 120) })
	row.Activated:Connect(function()
		if not alive() or not ready then return end
		loopGen[key] += 1
		on[key] = not on[key]
		local v = on[key]
		accent.Visible = v
		inner.Visible = v
		row.BackgroundTransparency = v and 0 or 1
		box.BackgroundColor3 = v and WHITE or DARK
		stateLbl.Text = v and "ON" or "OFF"
		stateLbl.TextColor3 = v and WHITE or Color3.fromRGB(120, 120, 120)
		if v then
			if onStart then onStart() end
			if loopFn then task.spawn(loopFn, loopGen[key]) end
		elseif onStop then
			onStop()
		end
	end)
end
addToggle("play", "AUTO PLAY", 44, playLoop, function()
	savedAuto = {
		autoPlace = M.Game.State.Get("autoPlace") == true,
		autoBattle = M.Game.State.Get("autoBattle") == true,
	}
	task.spawn(refillLoop, loopGen.play)
	task.spawn(clearLoop, loopGen.play)
	task.spawn(deployLoop, loopGen.play)
	task.spawn(xpLoop, loopGen.play)
end, function()
	if savedAuto then
		M.Game.State.Set("autoPlace", savedAuto.autoPlace)
		M.Game.State.Set("autoBattle", savedAuto.autoBattle)
	end
	M.Game.SetBoost(1)
end)
addToggle("meta", "AUTO META ZOMBIE", 72, nil, function()
	task.spawn(applyMeta)
end, function()
	task.spawn(restoreTeam)
end)

local sep = UI.frame(frame, 0, 108, nil, 1, { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE })
local grad = Instance.new("UIGradient")
grad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})
grad.Offset = Vector2.new(-1, 0)
grad.Parent = sep
local tween = TweenService:Create(grad,
	TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
	{ Offset = Vector2.new(1, 0) })
tween:Play()
gui.Destroying:Connect(function() tween:Cancel() end)
local footer = UI.label(frame, "rscripts.net/@sakizu", 0, 116, 220, 18,
	{ Font = Enum.Font.Code, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
task.spawn(function()
	local target = "rscripts.net/@sakizu"
	local chars = "!<>-_\\/[]{}=+*^?#01"
	while alive() do
		for step = 0, #target * 2 do
			if not alive() then return end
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
		while alive() and os.clock() < holdUntil do task.wait(0.1) end
	end
end)
if guiParent then gui.Parent = guiParent fitScale() end
task.spawn(function()
	local foundation = ReplicatedStorage:WaitForChild("Foundation", 15)
	local function load(name, parent)
		local ok, mod = pcall(function() return require(parent:WaitForChild(name, 15)) end)
		M[name] = ok and mod or nil
	end
	load("Game", foundation)
	load("Combat", ReplicatedStorage)
	load("Placement", ReplicatedStorage)
	load("WorldMap", ReplicatedStorage)
	load("Rules", M.WorldMap and ReplicatedStorage:WaitForChild("WorldMap", 15) or ReplicatedStorage)
	load("Levels", ReplicatedStorage)
	load("TeamRank", ReplicatedStorage)
		ready = M.Game ~= nil and M.Combat ~= nil and M.Placement ~= nil
		and M.WorldMap ~= nil and M.Rules ~= nil
	if M.Game and M.Game.World and M.Game.World.SceneLoaded then
		M.Game.World.SceneLoaded:Connect(function(scene)
			if not alive() then return end
			sceneId, sceneAt, clearedFor = scene and scene.id, os.clock(), nil
			if on.play then task.defer(function() if alive() and on.play then applyBoost() end end) end
		end)
	end
	sceneId, sceneAt = M.Game and M.Game.State.Get("sceneId"), os.clock()
end)
