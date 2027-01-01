local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer
if getgenv and getgenv().SAKIZU_PZ_FAST_CLEANUP then pcall(getgenv().SAKIZU_PZ_FAST_CLEANUP) end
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
local M: { [string]: any }, ready, savedAuto, savedGuard, savedMods, savedExtra = {}, false, nil, nil, nil, nil
local conns, restoreAll, flushConfig = {}, nil, nil
local function track(c) table.insert(conns, c) return c end
local frameH, sep, footer = 160, nil, nil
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
function UI.checkbox(parent, x, y)
	local box = UI.frame(parent, x, y, 18, 18,
		{ BackgroundColor3 = DARK, BorderColor3 = Color3.fromRGB(120, 120, 120), BorderSizePixel = 2 })
	local inner = UI.frame(box, 5, 5, 8, 8,
		{ BackgroundColor3 = Color3.fromRGB(10, 10, 10), Visible = false })
	return box, inner
end
local frame = UI.frame(gui, 20, 90, 220, 160,
	{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true, ZIndex = 10 })
local rootScale = Instance.new("UIScale")
rootScale.Parent = frame
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(math.min((vp.X - 16) / 220, (vp.Y - 16) / frameH), 0.5, 1)
		frame.Position = UDim2.fromOffset(
			math.clamp(frame.Position.X.Offset, 0, math.max(0, vp.X - 220 * rootScale.Scale)),
			math.clamp(frame.Position.Y.Offset, 0, math.max(0, vp.Y - frameH * rootScale.Scale)))
	end
end
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if alive() then fitScale() end end))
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
track(UserInputService.InputChanged:Connect(function(input)
	if iconDrag and alive() and (input == iconDrag or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = input.Position - iconStart
		iconMoved = math.max(iconMoved, d.Magnitude)
		local vp = gui.AbsoluteSize
		iconBtn.Position = UDim2.fromOffset(
			math.clamp(iconFrameStart.X.Offset + d.X, 0, math.max(0, vp.X - 44)),
			math.clamp(iconFrameStart.Y.Offset + d.Y, 0, math.max(0, vp.Y - 44)))
	end
end))
track(UserInputService.InputEnded:Connect(function(input)
	if input == iconDrag then iconDrag = nil end
end))
iconBtn.Activated:Connect(function()
	if iconMoved >= 8 then return end
	frame.Position = iconBtn.Position
	frame.Visible = true
	iconBtn.Visible = false
	fitScale()
end)
local function cleanup()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	if flushConfig then pcall(flushConfig) end
	if restoreAll then pcall(restoreAll) end
	if getgenv then
		getgenv().SAKIZU_PZ_FAST_GEN = gen + 1
		if getgenv().SAKIZU_PZ_FAST_CLEANUP == cleanup then getgenv().SAKIZU_PZ_FAST_CLEANUP = nil end
	end
	gui:Destroy()
end
if getgenv then getgenv().SAKIZU_PZ_FAST_CLEANUP = cleanup end
closeBtn.Activated:Connect(cleanup)
local dragging, dragStart, frameStart, dragInput = false, nil, nil, nil
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging, dragStart, frameStart, dragInput = true, input.Position, frame.Position, input
	end
end)
track(UserInputService.InputChanged:Connect(function(input)
	if dragging and alive() and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = input.Position - dragStart
		local vp = gui.AbsoluteSize
		frame.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, math.max(0, vp.X - 220 * rootScale.Scale)),
			math.clamp(frameStart.Y.Offset + d.Y, 0, math.max(0, vp.Y - frameH * rootScale.Scale)))
	end
end))
track(UserInputService.InputEnded:Connect(function(input)
	if input == dragInput then dragging, dragInput = false, nil end
end))
track(UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and alive() and input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			frame.Visible = true
		else
			frame.Visible = not frame.Visible
		end
	end
end))
local on = { play = false, vial = false, mods = false }
local targetCountry, targetMode = nil, "NORMAL"
local loopGen = { play = 0, vial = 0, mods = 0 }
local sceneId, sceneAt, clearedFor, clearTries = nil, os.clock(), nil, 0
local totals, xpAmount = {}, 3000

local VIAL_ZOMBIE_DEF = "Infected"
local VIAL_AUTO_INTERVAL = 0.25
local VIAL_IDLE_INTERVAL = 1.2
local VIAL_MAX_PER_TICK = 128
local VIAL_SLOT_COOLDOWN = 0.6
local VIAL_ZERO_FLIP_BACKOFF = 5.0
local VIAL_STORE_BUFF_INTERVAL = 1.0
local VIAL_RESCAN_COOLDOWN = 3.0
local VIAL_OVERPOWER = {
	VialCap = 1e7,
	VialDamage = 1e12,
	Splash = 1e7,
	VialMin = 1,
	Crit = 1,
	SplashStore = 256,
}
local VIAL_FALLBACK_VEH_OR_BOSS = {
	Colossus = true, Mech = true, RoboHound = true, Tank = true, WaterTruck = true,
	Drone = true, Android = true, CryoTanker = true, NmGunship = true, NmWarden = true,
	NmShogun = true, NmWarRig = true, NmGeneral = true, NmGigante = true, NmHarpooner = true,
	NmIceDrill = true, NmJuggernaut = true, BlackHoleCannon = true, SkyCarrier = true,
	SkyAnchor = true, WalkingCity = true, TamedZombie = true,
}
local vialSlotMeta = {}
local vialSavedTurn = nil
local vialLastStoreBuffAt = 0
local vialLastFullScanAt = 0
local vialCachedWorld, vialCachedStore, vialCachedCfg, vialCachedHumans, vialCachedTurnCfg

local function vialStoreValid(store)
	return store ~= nil
		and type(store.hi) == "number"
		and store.hi > 0
		and type(store.alive) == "table"
		and type(store.team) == "table"
end

local function vialScanRefs()
	local combatMod, worldMod, humansDefs, turnCfg = M.Combat, nil, nil, nil
	if type(getgc) == "function" then
		local okGc, gcList = pcall(getgc, true)
		if okGc and type(gcList) == "table" then
			for _, obj in ipairs(gcList) do
				if type(obj) == "table" then
					if not combatMod and rawget(obj, "Damage") and rawget(obj, "World") and rawget(obj, "Store") then
						combatMod = obj
					end
					if not worldMod and rawget(obj, "store") and rawget(obj, "Infect") and rawget(obj, "teamCount") then
						worldMod = obj
					end
					if not humansDefs and rawget(obj, "Colossus") and rawget(obj, "Mech") and rawget(obj, "RoboHound") then
						humansDefs = obj
					end
					if not turnCfg and rawget(obj, "VialDamage") ~= nil and rawget(obj, "Splash") ~= nil then
						turnCfg = obj
					end
				end
			end
		end
	end
	if not turnCfg then
		local pMod = ReplicatedStorage:FindFirstChild("Placement")
		local pCfg = pMod and pMod:FindFirstChild("Config")
		if pCfg then
			local okR, req = pcall(require, pCfg)
			if okR and type(req) == "table" and type(rawget(req, "Turn")) == "table" then
				turnCfg = req.Turn
			end
		end
	end
	local world = (combatMod and rawget(combatMod, "World")) or worldMod or (M.Game and rawget(M.Game, "World"))
	local store = (combatMod and rawget(combatMod, "Store")) or (world and rawget(world, "store"))
	local cfg = combatMod and rawget(combatMod, "Config")
	humansDefs = (combatMod and rawget(combatMod, "Defs") and rawget(combatMod.Defs, "Humans"))
		or (world and rawget(world, "config") and rawget(world.config, "Humans"))
		or humansDefs
	if vialStoreValid(store) then
		vialCachedWorld = world
		vialCachedStore = store
		vialCachedCfg = cfg
		vialCachedHumans = humansDefs
	end
	if turnCfg then vialCachedTurnCfg = turnCfg end
	return combatMod, world, store, cfg, humansDefs, vialCachedTurnCfg
end

local function vialGetRefs(forceRescan)
	if not forceRescan and vialStoreValid(vialCachedStore) and vialCachedWorld then
		return M.Combat, vialCachedWorld, vialCachedStore, vialCachedCfg, vialCachedHumans, vialCachedTurnCfg
	end
	local now = os.clock()
	if not forceRescan and (now - vialLastFullScanAt) < VIAL_RESCAN_COOLDOWN then
		return M.Combat, vialCachedWorld, vialCachedStore, vialCachedCfg, vialCachedHumans, vialCachedTurnCfg
	end
	vialLastFullScanAt = now
	return vialScanRefs()
end

local function vialApplyTurnConfig(turnCfg, captureSnapshot)
	if type(turnCfg) ~= "table" then return end
	if captureSnapshot and not vialSavedTurn then
		vialSavedTurn = {
			VialCap = rawget(turnCfg, "VialCap"),
			VialDamage = rawget(turnCfg, "VialDamage"),
			Splash = rawget(turnCfg, "Splash"),
			VialMin = rawget(turnCfg, "VialMin"),
		}
	end
	local keys = { "VialCap", "VialDamage", "Splash", "VialMin" }
	local vals = { VIAL_OVERPOWER.VialCap, VIAL_OVERPOWER.VialDamage, VIAL_OVERPOWER.Splash, VIAL_OVERPOWER.VialMin }
	for idx = 1, #keys do
		local k = keys[idx]
		if rawget(turnCfg, k) ~= nil then
			pcall(function() turnCfg[k] = vals[idx] end)
		end
	end
end

local function vialRestoreTurnConfig()
	local turnCfg = vialCachedTurnCfg
	if type(turnCfg) == "table" and vialSavedTurn then
		for k, v in pairs(vialSavedTurn) do
			if v ~= nil then
				pcall(function() turnCfg[k] = v end)
			end
		end
	end
	vialSavedTurn = nil
	table.clear(vialSlotMeta)
end

local function vialClassifyDef(cfg, humansDefs, defName)
	if type(defName) ~= "string" or defName == "" then return "H" end
	local entry = humansDefs and humansDefs[defName]
	if type(entry) == "table" then
		if entry.isBoss == true or entry.boss == true or entry.raid == true then return "B" end
		if entry.vehicle == true then return "V" end
	end
	if cfg and type(cfg.Bosses) == "table" and cfg.Bosses[defName] ~= nil then return "B" end
	if string.find(defName, "^Boss_") or string.find(defName, "^Raid") then return "B" end
	if VIAL_FALLBACK_VEH_OR_BOSS[defName] then
		return string.find(defName, "^Nm") and "B" or "V"
	end
	return "H"
end

local function vialGetSlotMeta(store, i)
	local g = (store.gen and store.gen[i]) or 0
	local m = vialSlotMeta[i]
	if not m or m.gen ~= g then
		m = { gen = g, cd = 0, zeroStreak = 0 }
		vialSlotMeta[i] = m
	end
	return m
end

local function vialLoop(token)
	local firstPass = true
	while alive() and on.vial and token == loopGen.vial do
		local combatMod, world, store, cfg, humansDefs, turnCfg = vialGetRefs(firstPass)
		if not vialStoreValid(store) or not world then
			combatMod, world, store, cfg, humansDefs, turnCfg = vialGetRefs(false)
		end
		firstPass = false
		local hRem = 0
		if vialStoreValid(store) and world then
			local now = os.clock()
			vialApplyTurnConfig(turnCfg, vialSavedTurn == nil)
			local doStoreBuff = (now - vialLastStoreBuffAt) >= VIAL_STORE_BUFF_INTERVAL
			local critArr = doStoreBuff and rawget(store, "it_crit") or nil
			local splashArr = doStoreBuff and rawget(store, "it_splash") or nil
			local dmgArr = doStoreBuff and rawget(store, "it_dmg") or nil
			local capArr = doStoreBuff and rawget(store, "it_cap") or nil

			local infectSelf, infectFn = nil, nil
			if combatMod and type(rawget(combatMod, "Infect")) == "function" then
				infectSelf, infectFn = combatMod, combatMod.Infect
			elseif type(rawget(world, "Infect")) == "function" then
				infectSelf, infectFn = world, world.Infect
			end

			local called = 0
			local aliveArr, teamArr, kindArr, defArr = store.alive, store.team, store.kind, store.def
			for i = 1, store.hi do
				if aliveArr[i] then
					if doStoreBuff then
						if type(critArr) == "table" and critArr[i] ~= VIAL_OVERPOWER.Crit then
							critArr[i] = VIAL_OVERPOWER.Crit
						end
						if type(splashArr) == "table" and (splashArr[i] or 0) < VIAL_OVERPOWER.SplashStore then
							splashArr[i] = VIAL_OVERPOWER.SplashStore
						end
						if type(dmgArr) == "table" and (dmgArr[i] or 0) < VIAL_OVERPOWER.VialDamage then
							dmgArr[i] = VIAL_OVERPOWER.VialDamage
						end
						if type(capArr) == "table" and (capArr[i] or 0) < VIAL_OVERPOWER.VialCap then
							capArr[i] = VIAL_OVERPOWER.VialCap
						end
					end
					if teamArr[i] == 1 and (not kindArr or kindArr[i] == nil or kindArr[i] == 1) then
						local defName = tostring((defArr and defArr[i]) or "?")
						local cls = vialClassifyDef(cfg, humansDefs, defName)
						if cls == "H" then
							hRem += 1
							if type(infectFn) == "function" and called < VIAL_MAX_PER_TICK then
								local meta = vialGetSlotMeta(store, i)
								if now >= meta.cd then
									called += 1
									local prevTeam = teamArr[i]
									local ok = pcall(infectFn, infectSelf, i, VIAL_ZOMBIE_DEF)
									if ok then
										local afterTeam = teamArr[i]
										if (afterTeam == 2 and prevTeam ~= 2) or afterTeam == 0 then
											meta.zeroStreak = 0
											meta.cd = now + VIAL_SLOT_COOLDOWN
										else
											meta.zeroStreak += 1
											meta.cd = now + (meta.zeroStreak >= 2 and VIAL_ZERO_FLIP_BACKOFF or VIAL_SLOT_COOLDOWN)
										end
									else
										meta.cd = now + VIAL_SLOT_COOLDOWN
									end
								end
							end
						end
					end
				end
			end
			if doStoreBuff then vialLastStoreBuffAt = now end
		end
		task.wait(hRem == 0 and VIAL_IDLE_INTERVAL or VIAL_AUTO_INTERVAL)
	end
end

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
local guardReleasedFor = nil
local function playLoop(token)
	local hordeZeroSince = nil
	while alive() and on.play and token == loopGen.play do
		M.Game.State.Set("autoPlace", true)
		M.Game.State.Set("autoBattle", true)
		applyBoost()
		local store = M.Game.World and M.Game.World.store
		local phase = M.Combat and M.Combat.Round and M.Combat.Round.Phase
		if store and phase == "playing" and guardReleasedFor ~= sceneId then
			local horde = 0
			for i = 1, store.hi or 0 do
				if store.alive[i] and store.team[i] == 2 then horde += 1 end
			end
			if horde == 0 and (tonumber(M.Game.State.Get("humansLeft")) or 0) > 0 then
				hordeZeroSince = hordeZeroSince or os.clock()
				if os.clock() - hordeZeroSince >= 10 and savedGuard and M.Combat.Round then
					M.Combat.Round.LossGuard = savedGuard.loss
					guardReleasedFor = sceneId
				end
			else
				hordeZeroSince = nil
			end
		end
		task.wait(1)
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
local function inCampaign()
	return not (M.WorldMap and M.WorldMap.Run)
end
local function clearLoop(token)
	while alive() and on.play and token == loopGen.play do
		local phase = M.Combat and M.Combat.Round and M.Combat.Round.Phase
		local cur = M.Game.State.Get("sceneId")
		local age = os.clock() - (sceneAt or os.clock())
		if inCampaign() and cur and cur == sceneId and (clearedFor ~= cur or clearTries < 3) and phase == "playing" and age >= 3.5
			and (tonumber(M.Game.State.Get("humansLeft")) or 0) > 0 then
			local progress = M.WorldMap and M.WorldMap.Progress()
			local okE, expected = pcall(function()
				return M.Rules.SceneAt(progress.currentCountry, progress.sceneIndex, progress)
			end)
			if okE and expected == cur and progress.currentCountry ~= "" then
				local r = remote("WorldMap_SceneCleared")
				if r then
					if clearedFor ~= cur then clearedFor, clearTries = cur, 0 end
					clearTries += 1
					r:FireServer(cur)
					task.wait(3)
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
	return best.x, best.y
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
				task.wait(5)
				continue
			end
			local amount = math.min(xpAmount, cap - candidateXp)
			local r = remote("Levels_Report")
			if not r then
				task.wait(5)
				continue
			end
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

local function upgradeLoop(token)
	while alive() and on.play and token == loopGen.play do
		local d = data()
		local points = tonumber(M.Game.State.Get("mutationPoints")) or 0
		local bestId, bestCost = nil, math.huge
		if d and M.Upgrades and M.Upgrades.Rules then
			for _, def in pairs(M.Game.Defs.Upgrades or {}) do
				local level = M.Upgrades.Rules.Level(d, def.id)
				if level < def.maxLevel and not M.Upgrades.Rules.Blocked(d, def.id) then
					local cost = M.Upgrades.Rules.Cost(def, level)
					if cost <= points and cost < bestCost then bestId, bestCost = def.id, cost end
				end
			end
		end
		if bestId then
			local r = remote("Upgrades_Buy")
			if r then pcall(function() r:InvokeServer(bestId) end) end
			task.wait(0.5)
		else
			task.wait(2)
		end
	end
end
local function geneLoop(token)
	while alive() and on.play and token == loopGen.play do
		local d = data()
		local g = d and d.growth
		local acted = false
		if g and (tonumber(g.genePicks) or 0) > 0 and type(g.geneOffer) == "table" and #g.geneOffer > 0 then
			local pickIndex = nil
			for i, geneId in ipairs(g.geneOffer) do
				local stacks = tonumber(g.genes and g.genes[geneId]) or 0
				if stacks < 6 then pickIndex = i break end
			end
			if pickIndex then
				local r = remote("Growth_Pick")
				if r then pcall(function() r:InvokeServer(pickIndex) end) end
				acted = true
			else
				local points = tonumber(M.Game.State.Get("mutationPoints")) or 0
				local cost = M.Growth and M.Growth.RerollCost and M.Growth.RerollCost(d) or math.huge
				if points >= cost and cost <= 2000 and (tonumber(g.geneRerolls) or 0) < 3 then
					local r = remote("Growth_Reroll")
					if r then pcall(function() r:InvokeServer() end) end
				else
					local r = remote("Growth_Pick")
					if r then pcall(function() r:InvokeServer(1) end) end
				end
				acted = true
			end
		end
		task.wait(acted and 0.5 or 2)
	end
end

local function legLoop(token)
	while alive() and on.play and token == loopGen.play do
		local phase = M.Combat and M.Combat.Round and M.Combat.Round.Phase
		if phase == "playing" and M.Placement and M.Placement.ThrowLeg then
			local cx, cy = bestCluster(4.6)
			if cx then pcall(function() M.Placement.ThrowLeg(cx, cy, true) end) end
		end
		task.wait(0.5)
	end
end

local function canTravelTo(progress, dest, nightmare)
	if not dest or not M.Rules then return false end
	local ok, res = pcall(function()
		if nightmare then return M.Rules.CanTravelNightmare(progress, dest) end
		return M.Rules.CanTravel(progress, dest)
	end)
	return ok and res == true
end
local travelBackoffUntil = 0
local function targetLoop(token)
	while alive() and on.play and token == loopGen.play do
		pcall(function()
			if not M.WorldMap or not M.Rules or not targetCountry or M.WorldMap.Run then return end
			if os.clock() < travelBackoffUntil then return end
			local progress = M.WorldMap.Progress()
			local cur = M.WorldMap.Country()
			local nightmare = targetMode == "NIGHTMARE"
			local dest = targetCountry
			if targetMode == "STAGING" then
				nightmare = false
				if cur == targetCountry then
					local unlocked = M.Rules.NightmareUnlocked and M.Rules.NightmareUnlocked(progress)
					local inNightmare = progress.nightmare and progress.nightmare.run == true
						and progress.currentCountry == targetCountry
					if unlocked and not inNightmare and canTravelTo(progress, targetCountry, true) then
						nightmare = true
						dest = targetCountry
					elseif not unlocked then
						dest = M.Rules.NextBest(progress, cur)
						if not dest or dest == cur then return end
					else
						return
					end
				elseif not canTravelTo(progress, targetCountry, false) then
					local isSpace = M.Rules.IsSpace and M.Rules.IsSpace(targetCountry)
					local curSpace = M.Rules.IsSpace and M.Rules.IsSpace(cur)
					if isSpace and not curSpace and M.Rules.SpaceUnlocked and M.Rules.SpaceUnlocked(progress)
						and canTravelTo(progress, "Skyhook", false) then
						dest = "Skyhook"
					else
						dest = M.Rules.NextBest(progress, cur)
					end
				end
			elseif not canTravelTo(progress, dest, nightmare) then
				local isSpace = M.Rules.IsSpace and M.Rules.IsSpace(targetCountry)
				local curSpace = M.Rules.IsSpace and M.Rules.IsSpace(cur)
				if isSpace and not curSpace and M.Rules.SpaceUnlocked and M.Rules.SpaceUnlocked(progress)
					and canTravelTo(progress, "Skyhook", nightmare) then
					dest = "Skyhook"
				elseif curSpace and not isSpace then
					dest = nil
					local ids = {}
					for id in pairs(M.Game.Defs.Countries or {}) do
						if not (M.Rules.IsSpace and M.Rules.IsSpace(id)) then table.insert(ids, id) end
					end
					table.sort(ids)
					for _, id in ipairs(ids) do
						if canTravelTo(progress, id, nightmare) then dest = id break end
					end
					if not dest then return end
				else
					dest = nightmare and M.Rules.NightmareNextBest(progress, cur)
						or M.Rules.NextBest(progress, cur)
				end
			end
			if dest and dest ~= cur and dest ~= targetCountry then
				local cleared = nightmare and M.Rules.IsNightmareCleared and M.Rules.IsNightmareCleared(progress, cur)
					or M.Rules.IsCleared and M.Rules.IsCleared(progress, cur)
				if not cleared then return end
			end
			if not dest or (dest == cur and not nightmare) then
				if targetMode ~= "STAGING" then M.WorldMap.SetNightmareView(nightmare) end
				return
			end
			if dest == cur and nightmare then
				local inNightmare = progress.nightmare and progress.nightmare.run == true
					and progress.currentCountry == dest
				if inNightmare then
					M.WorldMap.SetNightmareView(true)
					return
				end
			end
			if not canTravelTo(progress, dest, nightmare) then return end
			M.WorldMap.SetNightmareView(nightmare)
			local ok, travelled = pcall(function()
				return M.WorldMap.Travel(dest, nightmare and "nightmare" or false)
			end)
			if not ok or travelled ~= true or M.WorldMap.Country() == cur and dest ~= cur then
				travelBackoffUntil = os.clock() + 10
			end
		end)
		task.wait(2)
	end
end
local modInputs = {}
local modFields = {
	{ key = "damage", text = "DAMAGE x", value = "10" },
	{ key = "lifespan", text = "LIFESPAN x", value = "5" },
	{ key = "damageTaken", text = "TAKEN x", value = "0.1" },
	{ key = "speed", text = "SPEED x", value = "1" },
	{ key = "infected", text = "INFECTED x", value = "1" },
	{ key = "turnBonus", text = "TURN +", value = "0" },
	{ key = "pointsGain", text = "POINTS x", value = "1" },
	{ key = "placeRadius", text = "PLACE R x", value = "1", place = "SplashZone" },
	{ key = "vialRadius", text = "VIAL R x", value = "1", place = "BiggerVial" },
	{ key = "placeCooldown", text = "PLACE CD x", value = "1", place = "QuickHatch" },
	{ key = "stockBonus", text = "STOCK +", value = "0", place = "FreshBatch" },
}

local function applyExtra()
	if not M.Game or not M.Game.Defs or not M.Game.Defs.Zombies then return end
	if not savedExtra then
		savedExtra = { defs = {} }
		for id, def in pairs(M.Game.Defs.Zombies) do
			if type(def) == "table" then
				local entry = { attackRate = def.attackRate, attackRange = def.attackRange }
				if type(def.ability) == "table" then
					entry.cd, entry.fc = def.ability.cooldown, def.ability.firstCast
				end
				savedExtra.defs[id] = entry
			end
		end
	end
	for id, entry in pairs(savedExtra.defs) do
		local def = M.Game.Defs.Zombies[id]
		if def then
			if entry.attackRate then def.attackRate = entry.attackRate * 20 end
			if entry.attackRange then def.attackRange = entry.attackRange * 10 end
			if type(def.ability) == "table" then
				if entry.cd then def.ability.cooldown = math.max(0.1, entry.cd * 0.01) end
				if entry.fc then def.ability.firstCast = math.min(entry.fc, 0.25) end
			end
		end
	end
	local store = M.Game.World and M.Game.World.store
	if store and store.it_crit and store.it_splash then
		for i = 1, store.hi do
			if store.alive[i] and store.team[i] == 2 then
				store.it_crit[i] = 1
				if (store.it_splash[i] or 0) < 10 then store.it_splash[i] = 10 end
			end
		end
	end
end
local function restoreExtra()
	local store = M.Game.World and M.Game.World.store
	if store and store.it_crit and store.it_splash then
		for i = 1, store.hi or 0 do
			if store.alive[i] and store.team[i] == 2 then
				store.it_crit[i], store.it_splash[i] = 0, 0
			end
		end
	end
	if not savedExtra then return end
	local saved = savedExtra
	savedExtra = nil
	if M.Game and M.Game.Defs and M.Game.Defs.Zombies then
		for id, entry in pairs(saved.defs) do
			local def = M.Game.Defs.Zombies[id]
			if def then
				def.attackRate, def.attackRange = entry.attackRate, entry.attackRange
				if type(def.ability) == "table" then
					def.ability.cooldown, def.ability.firstCast = entry.cd, entry.fc
				end
			end
		end
	end
end
local function applyMods()
	if not M.Combat or not M.Combat.Mods then return end
	local values = {}
	for _, field in ipairs(modFields) do
		local box = modInputs[field.key]
		local n = box and tonumber(box.Text)
		if not n or n ~= n or n == math.huge or n == -math.huge then return end
		if math.abs(n) > 1000000 then return end
		if field.key ~= "turnBonus" and field.key ~= "stockBonus" and n <= 0 then return end
		values[field.key] = n
	end
	if not savedMods then
		savedMods = {}
		for _, field in ipairs(modFields) do
			if field.place then
				local d = data()
				local def = M.Game.Defs.Upgrades[field.place]
				local level = d and d.upgrades and tonumber(d.upgrades[field.place]) or 0
				if field.key == "stockBonus" then
					savedMods[field.key] = def and math.clamp(level, 0, def.maxLevel) * def.perLevel or 0
				elseif def and level > 0 then
					savedMods[field.key] = math.max(0.1, 1 + def.perLevel * level)
				else
					savedMods[field.key] = 1
				end
			else
				savedMods[field.key] = M.Combat.Mods[field.key]
			end
		end
	end
	for _, field in ipairs(modFields) do
		if field.place then
			if M.Placement and M.Placement.Mods then
				if field.key == "stockBonus" then
					M.Placement.Mods[field.key] = savedMods[field.key] + values[field.key]
				else
					M.Placement.Mods[field.key] = savedMods[field.key] * values[field.key]
				end
			end
		elseif field.key == "turnBonus" then
			M.Combat.Mods[field.key] = savedMods[field.key] + values[field.key] + 888
		else
			M.Combat.Mods[field.key] = savedMods[field.key] * values[field.key]
		end
	end
	applyExtra()
end
local function restoreMods()
	restoreExtra()
	if savedMods and M.Combat and M.Combat.Mods then
		local saved = savedMods
		savedMods = nil
		for _, field in ipairs(modFields) do
			if field.place then
				if M.Placement and M.Placement.Mods then M.Placement.Mods[field.key] = nil end
			else
				M.Combat.Mods[field.key] = saved[field.key]
			end
		end
	end
end
restoreAll = function()
	vialRestoreTurnConfig()
	restoreMods()
	if savedAuto and M.Game then
		M.Game.State.Set("autoPlace", savedAuto.autoPlace)
		M.Game.State.Set("autoBattle", savedAuto.autoBattle)
		savedAuto = nil
		pcall(function() M.Game.SetBoost(1) end)
	end
	if savedGuard and M.Combat and M.Combat.Round and M.Placement then
		M.Combat.Round.LossGuard = savedGuard.loss
		M.Placement.Muster = savedGuard.muster
		savedGuard = nil
	end
end
local function modLoop(token)
	while alive() and on.mods and token == loopGen.mods do
		applyMods()
		task.wait(0.25)
	end
end
local saveConfig
local function spawnLoop(key, loopFn, token)
	task.spawn(function()
		while alive() and on[key] and token == loopGen[key] do
			pcall(loopFn, token)
			if alive() and on[key] and token == loopGen[key] then task.wait(1) end
		end
	end)
end
local function addToggle(key, label, y, parent, loopFn, onStart, onStop)
	local row = UI.button(parent, 10, y, 200, 24, {
		Size = UDim2.new(1, -20, 0, 24),
		BackgroundColor3 = ROWHL, BackgroundTransparency = 1, BorderSizePixel = 0 })
	local accent = UI.frame(row, 0, 0, 3, 24, { BackgroundColor3 = WHITE, Visible = false })
	local box, inner = UI.checkbox(row, 8, 3)
	UI.label(row, label, 34, 0, 110, 24, {
		Size = UDim2.new(1, -90, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd })
	local stateLbl = UI.label(row, "OFF", 150, 0, 40, 24, {
		Position = UDim2.new(1, -50, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(120, 120, 120) })
	local function setToggle(value)
		if not alive() or not ready or on[key] == value then return end
		loopGen[key] += 1
		on[key] = value
		local v = on[key]
		accent.Visible = v
		inner.Visible = v
		row.BackgroundTransparency = v and 0 or 1
		box.BackgroundColor3 = v and WHITE or DARK
		stateLbl.Text = v and "ON" or "OFF"
		stateLbl.TextColor3 = v and WHITE or Color3.fromRGB(120, 120, 120)
		if v then
			if onStart then onStart() end
			spawnLoop(key, loopFn, loopGen[key])
		elseif onStop then
			onStop()
		end
		if saveConfig then saveConfig() end
	end
	row.Activated:Connect(function() setToggle(not on[key]) end)
	return setToggle
end

local mainPage = UI.frame(frame, 0, 64, 220, 204, { BackgroundTransparency = 1 })
local modsPage = UI.frame(frame, 0, 64, 220, 306, { BackgroundTransparency = 1, Visible = false })
local tabBtns = {}
local function showTab(name)
	mainPage.Visible = name == "MAIN"
	modsPage.Visible = name == "MODS"
	local panel = frame:FindFirstChild("TargetPanel")
	if panel then panel.Visible = false end
	frameH = name == "MAIN" and 270 or 402
	frame.Size = UDim2.fromOffset(220, frameH)
	if sep then sep.Position = UDim2.fromOffset(0, frameH - 32) end
	if footer then footer.Position = UDim2.fromOffset(0, frameH - 24) end
	fitScale()
	for tabName, btn in pairs(tabBtns) do
		btn.TextColor3 = tabName == name and DARK or GREY
		btn.BackgroundColor3 = tabName == name and WHITE or DARK
	end
end
for i, name in ipairs({ "MAIN", "MODS" }) do
	local btn = UI.button(frame, 10 + (i - 1) * 100, 36, 100, 24, { Text = name, TextSize = 11 })
	tabBtns[name] = btn
	btn.Activated:Connect(function() if alive() then showTab(name) end end)
end
showTab("MAIN")

UI.label(mainPage, "TARGET", 10, 2, 100, 16, { TextSize = 10, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
local targetBtn = UI.button(mainPage, 10, 18, 200, 24,
	{ Text = "Select target", TextSize = 11, ZIndex = 12, TextXAlignment = Enum.TextXAlignment.Left })
UI.label(targetBtn, "v", 176, 0, 24, 24,
	{ BackgroundTransparency = 0, BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
		TextSize = 11, ZIndex = 13 })
local targetPanel = UI.frame(frame, 10, 108, 200, 140,
	{ Name = "TargetPanel", BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1,
		Visible = false, ZIndex = 20 })
local targetSearch = Instance.new("TextBox")
targetSearch.Position = UDim2.fromOffset(0, 0)
targetSearch.Size = UDim2.fromOffset(198, 24)
targetSearch.BackgroundColor3 = HEAD
targetSearch.BorderColor3 = LINE
targetSearch.BorderSizePixel = 1
targetSearch.Font = PX
targetSearch.TextSize = 11
targetSearch.TextColor3 = WHITE
targetSearch.PlaceholderText = "Search..."
targetSearch.PlaceholderColor3 = GREY
targetSearch.Text = ""
targetSearch.ClearTextOnFocus = false
targetSearch.TextXAlignment = Enum.TextXAlignment.Left
targetSearch.ZIndex = 21
targetSearch.Parent = targetPanel
local targetList = Instance.new("ScrollingFrame")
targetList.Position = UDim2.fromOffset(0, 24)
targetList.Size = UDim2.fromOffset(198, 114)
targetList.BackgroundColor3 = DARK
targetList.BorderSizePixel = 0
targetList.ScrollBarThickness = 4
targetList.CanvasSize = UDim2.new(0, 0, 0, 0)
targetList.ZIndex = 20
targetList.Parent = targetPanel
local function refreshTargetUI()
	targetBtn.Text = " " .. (targetCountry or "Select target")
end
local function buildTargetList()
	for _, child in ipairs(targetList:GetChildren()) do child:Destroy() end
	local countries = M.Game and M.Game.Defs and M.Game.Defs.Countries or {}
	local query = string.lower(targetSearch.Text)
	local ids = {}
	for id, def in pairs(countries) do
		local name = (def and def.name) or id
		if query == "" or string.find(string.lower(name), query, 1, true)
			or string.find(string.lower(id), query, 1, true) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local sa = M.Rules and M.Rules.IsSpace and M.Rules.IsSpace(a) or false
		local sb = M.Rules and M.Rules.IsSpace and M.Rules.IsSpace(b) or false
		if sa ~= sb then return sb end
		return a < b
	end)
	for i, id in ipairs(ids) do
		local def = countries[id]
		local btn = UI.button(targetList, 0, (i - 1) * 22, 194, 22,
			{ Text = (def and def.name) or id, TextSize = 11, ZIndex = 21,
				BackgroundColor3 = id == targetCountry and WHITE or DARK,
				TextColor3 = id == targetCountry and DARK or WHITE })
		btn.Activated:Connect(function()
			if not alive() then return end
			targetCountry = id
			targetPanel.Visible = false
			targetSearch.Text = ""
			refreshTargetUI()
			if saveConfig then saveConfig() end
		end)
	end
	targetList.CanvasSize = UDim2.fromOffset(0, #ids * 22)
	targetList.CanvasPosition = Vector2.zero
end
targetSearch:GetPropertyChangedSignal("Text"):Connect(function()
	if alive() and targetPanel.Visible then buildTargetList() end
end)
targetBtn.Activated:Connect(function()
	if not alive() then return end
	if targetPanel.Visible then
		targetPanel.Visible = false
		targetSearch.Text = ""
	else
		targetSearch.Text = ""
		buildTargetList()
		targetPanel.Visible = true
	end
end)
UI.label(mainPage, "MODE", 10, 46, 100, 16, { TextSize = 10, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
local modeBtns = {}
local function refreshModeUI()
	for mode, btn in pairs(modeBtns) do
		btn.BackgroundColor3 = mode == targetMode and WHITE or DARK
		btn.TextColor3 = mode == targetMode and DARK or GREY
	end
end
for i, mode in ipairs({ "NORMAL", "NIGHTMARE", "STAGING" }) do
	local btn = UI.button(mainPage, 10 + (i - 1) * 68, 62, 64, 24, { Text = mode, TextSize = 9 })
	modeBtns[mode] = btn
	btn.Activated:Connect(function()
		if not alive() then return end
		targetMode = mode
		refreshModeUI()
		if saveConfig then saveConfig() end
	end)
end
refreshTargetUI()
refreshModeUI()
local setPlay = addToggle("play", "AUTO PLAY", 92, mainPage, playLoop, function()
	savedAuto = {
		autoPlace = M.Game.State.Get("autoPlace") == true,
		autoBattle = M.Game.State.Get("autoBattle") == true,
	}
	spawnLoop("play", refillLoop, loopGen.play)
	spawnLoop("play", clearLoop, loopGen.play)
	spawnLoop("play", deployLoop, loopGen.play)
	spawnLoop("play", xpLoop, loopGen.play)
	spawnLoop("play", upgradeLoop, loopGen.play)
	spawnLoop("play", geneLoop, loopGen.play)
	spawnLoop("play", legLoop, loopGen.play)
	spawnLoop("play", targetLoop, loopGen.play)
	if M.Combat and M.Combat.Round and M.Placement then
		savedGuard = { loss = M.Combat.Round.LossGuard, muster = M.Placement.Muster }
		M.Combat.Round.LossGuard = function() return true end
		M.Placement.Muster = true
	end
end, function()
	if savedAuto then
		M.Game.State.Set("autoPlace", savedAuto.autoPlace)
		M.Game.State.Set("autoBattle", savedAuto.autoBattle)
	end
	M.Game.SetBoost(1)
	if savedGuard and M.Combat and M.Combat.Round and M.Placement then
		M.Combat.Round.LossGuard = savedGuard.loss
		M.Placement.Muster = savedGuard.muster
		savedGuard = nil
	end
end)
local setVial = addToggle("vial", "AUTO INFECT", 118, mainPage, vialLoop, function()
	vialLastStoreBuffAt = 0
	local _, _, _, _, _, turnCfg = vialGetRefs(false)
	vialApplyTurnConfig(turnCfg, vialSavedTurn == nil)
end, function()
	vialRestoreTurnConfig()
end)
UI.label(mainPage, "Endless doesn't count.", 8, 148, 204, 24,
	{ TextSize = 11, TextColor3 = Color3.fromRGB(255, 220, 80), TextWrapped = true })

local setMods = addToggle("mods", "ZOMBIE MODS", 8, modsPage, modLoop, nil, restoreMods)
for i, field in ipairs(modFields) do
	local y = 40 + (i - 1) * 24
	UI.label(modsPage, field.text, 10, y, 100, 20, { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left })
	local box = Instance.new("TextBox")
	box.Size = UDim2.fromOffset(90, 20)
	box.Position = UDim2.fromOffset(118, y)
	box.BackgroundColor3 = ROWHL
	box.BorderSizePixel = 1
	box.BorderColor3 = LINE
	box.Text = field.value
	box.TextColor3 = WHITE
	box.Font = PX
	box.TextSize = 11
	box.ClearTextOnFocus = false
	box.Parent = modsPage
	modInputs[field.key] = box
end

local configPath = "SAKIZU/Config/PZA/mods.json"
local savedConfig = nil
pcall(function()
	if isfile and readfile and isfile(configPath) then
		local decoded = HttpService:JSONDecode(readfile(configPath))
		if type(decoded) == "table" then savedConfig = decoded end
	end
end)
if savedConfig then
	if type(savedConfig.target) == "string" then targetCountry = savedConfig.target end
	if savedConfig.mode == "NORMAL" or savedConfig.mode == "NIGHTMARE" or savedConfig.mode == "STAGING" then
		targetMode = savedConfig.mode
	end
	refreshTargetUI()
	refreshModeUI()
end
if savedConfig and type(savedConfig.values) == "table" then
	for _, field in ipairs(modFields) do
		local v = tonumber(savedConfig.values[field.key])
		if v and math.abs(v) <= 1000000 and modInputs[field.key] then modInputs[field.key].Text = tostring(v) end
	end
end
local saveQueued = false
flushConfig = function()
	local values = {}
	for _, field in ipairs(modFields) do
		local v = tonumber(modInputs[field.key].Text)
		values[field.key] = v and math.abs(v) <= 1000000 and v or tonumber(field.value)
	end
	pcall(function()
		if makefolder then
			if isfolder and not isfolder("SAKIZU") then makefolder("SAKIZU") end
			if isfolder and not isfolder("SAKIZU/Config") then makefolder("SAKIZU/Config") end
			if isfolder and not isfolder("SAKIZU/Config/PZA") then makefolder("SAKIZU/Config/PZA") end
		end
		if writefile then
			writefile(configPath, HttpService:JSONEncode({
				play = on.play,
				vial = on.vial,
				mods = on.mods,
				values = values,
				target = targetCountry,
				mode = targetMode,
			}))
		end
	end)
end
saveConfig = function()
	if saveQueued then return end
	saveQueued = true
	task.delay(0.5, function()
		saveQueued = false
		if alive() then flushConfig() end
	end)
end
for _, field in ipairs(modFields) do
	modInputs[field.key].FocusLost:Connect(function() if alive() then saveConfig() end end)
end
sep = UI.frame(frame, 0, 128, nil, 1, { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE })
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
footer = UI.label(frame, "rscripts.net/@sakizu", 0, 136, 220, 18,
	{ Font = Enum.Font.Code, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
showTab("MAIN")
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
	load("Upgrades", ReplicatedStorage)
	load("Growth", ReplicatedStorage)
	ready = M.Game ~= nil and M.Combat ~= nil and M.Placement ~= nil
		and M.WorldMap ~= nil and M.Rules ~= nil
	if targetCountry and M.Game and M.Game.Defs and M.Game.Defs.Countries
		and not M.Game.Defs.Countries[targetCountry] then
		targetCountry = nil
		refreshTargetUI()
	end
	if ready and savedConfig then
		if savedConfig.play then setPlay(true) end
		if savedConfig.vial then setVial(true) end
		if savedConfig.mods then setMods(true) end
	end
	if M.Game and M.Game.World and M.Game.World.SceneLoaded then
		track(M.Game.World.SceneLoaded:Connect(function(scene)
			if not alive() then return end
			sceneId, sceneAt, clearedFor, clearTries = scene and scene.id, os.clock(), nil, 0
			if on.play then task.defer(function() if alive() and on.play then applyBoost() end end) end
		end))
	end
	sceneId, sceneAt = M.Game and M.Game.State.Get("sceneId"), os.clock()
end)
