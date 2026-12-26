if game.PlaceId ~= 87035032663611 then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Http = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local TS = game:GetService("TeleportService")
local PPS = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local G = (getgenv and getgenv()) or _G
if G.__NightHelperCleanup then
	pcall(G.__NightHelperCleanup)
	G.__NightHelperCleanup = nil
end
G.__NightHelperGen = (G.__NightHelperGen or 0) + 1
local myGen = G.__NightHelperGen
local function trace(...) end
local resumePlay = G.__SmartFarmResumePlay
local resumeHop = G.__SmartFarmResumeHop
G.__SmartFarmResumePlay = nil
G.__SmartFarmResumeHop = nil
G.__SmartFarmAuto = nil
local queueExpiry = G.__SmartFarmQueueExpiry
G.__SmartFarmQueueExpiry = nil
if queueExpiry and os.time() > queueExpiry then resumePlay = false resumeHop = false end
local savedCfg = {}
pcall(function()
	if isfile and readfile and isfile("SAKIZU/SchoolCombat/state.json") then
		local data = Http:JSONDecode(readfile("SAKIZU/SchoolCombat/state.json"))
		if type(data) == "table" then savedCfg = data end
	end
end)
local startPlay = savedCfg.autoPlay == true
if resumePlay ~= nil then startPlay = resumePlay == true end
local startHop = savedCfg.autoServerHop == true
if resumeHop ~= nil then startHop = resumeHop == true end
local startSlot = tonumber(savedCfg.slot) or 0
if startSlot < 0 or startSlot > 5 or startSlot % 1 ~= 0 then startSlot = 0 end
local state
local function saveCfg()
	pcall(function()
		if writefile then
			if makefolder then
				makefolder("SAKIZU")
				makefolder("SAKIZU/SchoolCombat")
			end
			writefile("SAKIZU/SchoolCombat/state.json", Http:JSONEncode({ autoPlay = state.play, autoServerHop = state.hop, slot = state.slot }))
		end
	end)
end
state = { play = startPlay, loot = startPlay, sell = startPlay, crouch = startPlay, stay = startPlay, hop = startHop, slot = startSlot, bag = {},
	session = nil, kind = nil, revealed = {}, takeFired = {}, visited = {}, busy = false, crouched = false, duskAnswered = 0,
	currentKey = nil, sessionComplete = false, bagAtStart = 0, takeCount = 0, completePending = false, nothingLeft = false, cooldown = {}, sessionKey = nil, hopping = false, sellShownPrompt = nil, patrolShelter = false, patrolSheltering = false, selling = false, crouchTryAt = 0, sessionClosedPremature = false, pendingCloseAt = 0, sessionOpenedAt = 0, ceilingDanger = false, ceilingEvacuating = false, caughtLatch = false, emptyScans = 0, hopFailures = 0, hopBackoffUntil = 0, promptServiceDown = false, activityText = "Ready", queueFailures = 0, promptDownSince = 0, forceLoad = false, forceLoadUntil = 0, lootFailStreak = 0, profileReady = false, recentServers = {}, claimPendingSince = 0, sellRefireAt = 0 }

local activityDeadline = os.clock() + 30
local opEpoch = 0
local recoveryLevel = 0
local function setActivity(text, secs, internal)
	state.activityText = text
	activityDeadline = os.clock() + (secs or 30)
	if not internal then recoveryLevel = 0 end
end
local function heartbeat(text, secs) setActivity(text, secs) end
local function idleHeartbeat(text, secs) setActivity(text, math.max(15, secs or 30), true) end
local function callTimeout(secs, fn, ...)
	local args = { ... }
	local done, ok, result, timedOut = false, false, nil, false
	task.spawn(function()
		local callOk, callResult = pcall(function() return fn(table.unpack(args)) end)
		if timedOut then return end
		ok, result, done = callOk, callResult, true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < secs and G.__NightHelperGen == myGen do task.wait(0.05) end
	if not done then timedOut = true return false, "timeout", true end
	return ok, result, false
end
local function invokeTimeout(remote, secs, ...)
	return callTimeout(secs, function(...) return remote:InvokeServer(...) end, ...)
end
local function clearStaleSession(reason)
	if state.session == nil then return false end
	trace("WATCHDOG clear session=%s kind=%s reason=%s age=%.1f", tostring(state.session), tostring(state.kind), tostring(reason), os.clock() - (state.sessionOpenedAt or os.clock()))
	state.session = nil state.kind = nil state.sessionKey = nil
	state.completePending = false state.sessionComplete = false
	return true
end
local bootStart = os.clock()
local function bootSettled()
	if os.clock() - bootStart >= 5 then return true end
	local active = workspace:GetAttribute("NightSearchActive")
	if active == nil then return false end
	if active == true then return Lighting.ClockTime >= 19 or Lighting.ClockTime < 5 end
	return os.clock() - bootStart >= 1
end
task.spawn(function()
	while G.__NightHelperGen == myGen and not bootSettled() do task.wait(0.1) end
	if G.__NightHelperGen == myGen then trace("BOOT attribute settled clock=%.2f nightActive=%s duskUntil=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive")), tostring(LP:GetAttribute("DuskDecisionUntil"))) end
end)
local function canLoadCharacter()
	if state.forceLoad and os.clock() < (state.forceLoadUntil or 0) then return true end
	state.forceLoad = false
	if not state.hop then return true end
	if not bootSettled() then return false end
	local untilT = LP:GetAttribute("DuskDecisionUntil")
	if type(untilT) == "number" and untilT > workspace:GetServerTimeNow() then return true end
	return (Lighting.ClockTime >= 19 or Lighting.ClockTime < 5) and workspace:GetAttribute("NightSearchActive") == true
end
local SELF_PATH = "SAKIZU/SchoolCombat/SchoolCombatV2-v3.8.lua"
local Q = [=====[if game.PlaceId ~= 87035032663611 then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Http = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local TS = game:GetService("TeleportService")
local PPS = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local G = (getgenv and getgenv()) or _G
if G.__NightHelperCleanup then
	pcall(G.__NightHelperCleanup)
	G.__NightHelperCleanup = nil
end
G.__NightHelperGen = (G.__NightHelperGen or 0) + 1
local myGen = G.__NightHelperGen
local function trace(...) end
local resumePlay = G.__SmartFarmResumePlay
local resumeHop = G.__SmartFarmResumeHop
G.__SmartFarmResumePlay = nil
G.__SmartFarmResumeHop = nil
G.__SmartFarmAuto = nil
local queueExpiry = G.__SmartFarmQueueExpiry
G.__SmartFarmQueueExpiry = nil
if queueExpiry and os.time() > queueExpiry then resumePlay = false resumeHop = false end
local savedCfg = {}
pcall(function()
	if isfile and readfile and isfile("SAKIZU/SchoolCombat/state.json") then
		local data = Http:JSONDecode(readfile("SAKIZU/SchoolCombat/state.json"))
		if type(data) == "table" then savedCfg = data end
	end
end)
local startPlay = savedCfg.autoPlay == true
if resumePlay ~= nil then startPlay = resumePlay == true end
local startHop = savedCfg.autoServerHop == true
if resumeHop ~= nil then startHop = resumeHop == true end
local startSlot = tonumber(savedCfg.slot) or 0
if startSlot < 0 or startSlot > 5 or startSlot % 1 ~= 0 then startSlot = 0 end
local state
local function saveCfg()
	pcall(function()
		if writefile then
			if makefolder then
				makefolder("SAKIZU")
				makefolder("SAKIZU/SchoolCombat")
			end
			writefile("SAKIZU/SchoolCombat/state.json", Http:JSONEncode({ autoPlay = state.play, autoServerHop = state.hop, slot = state.slot }))
		end
	end)
end
state = { play = startPlay, loot = startPlay, sell = startPlay, crouch = startPlay, stay = startPlay, hop = startHop, slot = startSlot, bag = {},
	session = nil, kind = nil, revealed = {}, takeFired = {}, visited = {}, busy = false, crouched = false, duskAnswered = 0,
	currentKey = nil, sessionComplete = false, bagAtStart = 0, takeCount = 0, completePending = false, nothingLeft = false, cooldown = {}, sessionKey = nil, hopping = false, sellShownPrompt = nil, patrolShelter = false, patrolSheltering = false, selling = false, crouchTryAt = 0, sessionClosedPremature = false, pendingCloseAt = 0, sessionOpenedAt = 0, ceilingDanger = false, ceilingEvacuating = false, caughtLatch = false, emptyScans = 0, hopFailures = 0, hopBackoffUntil = 0, promptServiceDown = false, activityText = "Ready", queueFailures = 0, promptDownSince = 0, forceLoad = false, forceLoadUntil = 0, lootFailStreak = 0, profileReady = false, recentServers = {}, claimPendingSince = 0, sellRefireAt = 0 }

local activityDeadline = os.clock() + 30
local opEpoch = 0
local recoveryLevel = 0
local function setActivity(text, secs, internal)
	state.activityText = text
	activityDeadline = os.clock() + (secs or 30)
	if not internal then recoveryLevel = 0 end
end
local function heartbeat(text, secs) setActivity(text, secs) end
local function idleHeartbeat(text, secs) setActivity(text, math.max(15, secs or 30), true) end
local function callTimeout(secs, fn, ...)
	local args = { ... }
	local done, ok, result, timedOut = false, false, nil, false
	task.spawn(function()
		local callOk, callResult = pcall(function() return fn(table.unpack(args)) end)
		if timedOut then return end
		ok, result, done = callOk, callResult, true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < secs and G.__NightHelperGen == myGen do task.wait(0.05) end
	if not done then timedOut = true return false, "timeout", true end
	return ok, result, false
end
local function invokeTimeout(remote, secs, ...)
	return callTimeout(secs, function(...) return remote:InvokeServer(...) end, ...)
end
local function clearStaleSession(reason)
	if state.session == nil then return false end
	trace("WATCHDOG clear session=%s kind=%s reason=%s age=%.1f", tostring(state.session), tostring(state.kind), tostring(reason), os.clock() - (state.sessionOpenedAt or os.clock()))
	state.session = nil state.kind = nil state.sessionKey = nil
	state.completePending = false state.sessionComplete = false
	return true
end
local bootStart = os.clock()
local function bootSettled()
	if os.clock() - bootStart >= 5 then return true end
	local active = workspace:GetAttribute("NightSearchActive")
	if active == nil then return false end
	if active == true then return Lighting.ClockTime >= 19 or Lighting.ClockTime < 5 end
	return os.clock() - bootStart >= 1
end
task.spawn(function()
	while G.__NightHelperGen == myGen and not bootSettled() do task.wait(0.1) end
	if G.__NightHelperGen == myGen then trace("BOOT attribute settled clock=%.2f nightActive=%s duskUntil=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive")), tostring(LP:GetAttribute("DuskDecisionUntil"))) end
end)
local function canLoadCharacter()
	if state.forceLoad and os.clock() < (state.forceLoadUntil or 0) then return true end
	state.forceLoad = false
	if not state.hop then return true end
	if not bootSettled() then return false end
	local untilT = LP:GetAttribute("DuskDecisionUntil")
	if type(untilT) == "number" and untilT > workspace:GetServerTimeNow() then return true end
	return (Lighting.ClockTime >= 19 or Lighting.ClockTime < 5) and workspace:GetAttribute("NightSearchActive") == true
end
local SELF_PATH = "SAKIZU/SchoolCombat/SchoolCombatV2-v3.8.lua"
local Q = __QUINE_LITERAL__
task.spawn(function()
	if not writefile then return end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full = Q:gsub("__QUINE_LITERAL__", function() return lb .. Q .. rb end, 1)
	pcall(function()
		if makefolder then
			makefolder("SAKIZU")
			makefolder("SAKIZU/SchoolCombat")
		end
		writefile(SELF_PATH, full)
	end)
end)
local conns = {}
local cleanups = {}
local alive = true
local stopped = false
local Event = nil
local doHop = nil
local startOnboarding = nil
local stopFarm = nil
local standIfSafe = nil
local origCameraMode = LP.CameraMode == Enum.CameraMode.LockFirstPerson and Enum.CameraMode.Classic or LP.CameraMode
local cameraFollowTarget = nil
local cameraFollowConn = nil
local promptOrig = {}
local function forcePrompt(p)
	if not p then return end
	if not promptOrig[p] then
		promptOrig[p] = { enabled = p.Enabled, los = p.RequiresLineOfSight }
	end
	p.Enabled = true
	p.RequiresLineOfSight = false
end
local function restorePrompt(p)
	local orig = p and promptOrig[p]
	if not orig then return end
	promptOrig[p] = nil
	pcall(function()
		p.Enabled = orig.enabled
		p.RequiresLineOfSight = orig.los
	end)
end
local function restoreView()
	cameraFollowTarget = nil
	if cameraFollowConn then cameraFollowConn:Disconnect() cameraFollowConn = nil end
	pcall(function() LP.CameraMode = origCameraMode end)
	local cam = workspace.CurrentCamera
	if cam then
		pcall(function() cam.CameraType = Enum.CameraType.Custom end)
	end
end
local function restoreAll()
	for p in pairs(promptOrig) do restorePrompt(p) end
	restoreView()
end
local function root()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid()
	local c = LP.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function updateCameraFollow()
	if not cameraFollowTarget or G.__NightHelperGen ~= myGen or stopped or not state.play then return end
	local r = root()
	local cam = workspace.CurrentCamera
	if not r or not cam then return end
	local facing = cameraFollowTarget - r.Position
	facing = Vector3.new(facing.X, 0, facing.Z)
	if facing.Magnitude < 0.1 then
		facing = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	end
	if facing.Magnitude < 0.1 then facing = Vector3.new(0, 0, 1) end
	facing = facing.Unit
	LP.CameraMode = Enum.CameraMode.Classic
	cam.CameraType = Enum.CameraType.Scriptable
	local hum = humanoid()
	if hum then cam.CameraSubject = hum end
	local camPos = r.Position - facing * 9 + Vector3.new(0, 3.5, 0)
	local lookPos = (r.Position + cameraFollowTarget) / 2 + Vector3.new(0, 0.5, 0)
	cam.CFrame = CFrame.lookAt(camPos, lookPos)
end
local function startCameraFollow(target)
	if typeof(target) ~= "Vector3" then return end
	cameraFollowTarget = target
	pcall(updateCameraFollow)
	if not cameraFollowConn then
		cameraFollowConn = RunService.RenderStepped:Connect(function()
			pcall(updateCameraFollow)
		end)
	end
end
local function pinRoot(r)
	if not r then return end
	r.Anchored = true
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	local hum = humanoid()
	if hum then hum.PlatformStand = true end
end
local function unpinRoot(r, wasAnchored, wasPlatform)
	local hum = humanoid()
	if hum then hum.PlatformStand = wasPlatform == true end
	if r and r.Parent then r.Anchored = wasAnchored == true end
end
local sessionPin = nil
local function releaseSessionPin()
	if not sessionPin then return end
	local pin = sessionPin
	sessionPin = nil
	unpinRoot(pin.r, pin.wasAnchored, pin.wasPlatform)
	local cur = root()
	if cur and cur ~= pin.r then
		unpinRoot(cur, pin.wasAnchored, pin.wasPlatform)
	end
end
local function abortSession(premature)
	if state.session ~= nil then
		local sid = state.session
		state.session = nil state.kind = nil state.sessionKey = nil
		if premature then state.sessionClosedPremature = true end
		pcall(function() Event:FireServer("Close", sid) end)
	end
	releaseSessionPin()
end
local function disconnectAll()
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	for _, f in ipairs(cleanups) do pcall(f) end
	table.clear(cleanups)
end
local function patrolActiveNow()
	local sweepEnd = LP:GetAttribute("WindowSweepEnd")
	return workspace:GetAttribute("PatrolRoom") ~= nil
		and type(sweepEnd) == "number" and sweepEnd - workspace:GetServerTimeNow() > 0
end
local UIS = game:GetService("UserInputService")
local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_SCHOOL"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local guiParent = (gethui and gethui()) or LP:WaitForChild("PlayerGui", 10)
if not guiParent then return end
for _, old in ipairs(guiParent:GetChildren()) do if old.Name == "SAKIZU_SCHOOL" then old:Destroy() end end
gui.Parent = guiParent
stopFarm = function(saveFirst, destroyGui)
	if stopped then return end
	stopped = true
	alive = false
	if saveFirst then saveCfg() end
	state.play = false state.loot = false state.sell = false state.crouch = false state.stay = false state.hop = false
	if G.__NightHelperGen == myGen then G.__NightHelperGen = G.__NightHelperGen + 1 end
	if G.__NightHelperCleanup then G.__NightHelperCleanup = nil end
	releaseSessionPin()
	restoreAll()
	if (state.crouched or LP:GetAttribute("NightCrouched") == true) and not patrolActiveNow() then
		state.crouched = false
		if Event then pcall(function() Event:FireServer("Crouch", false) end) end
	end
	disconnectAll()
	if destroyGui then pcall(function() gui:Destroy() end) end
end
G.__NightHelperCleanup = function() stopFarm(true, true) end
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local UI = {}
local function uiBase(class, parent, x, y, w, h, defaults, p)
	local o = Instance.new(class)
	if w then o.Size = UDim2.fromOffset(w, h) end
	if x then o.Position = UDim2.fromOffset(x, y) end
	for k, v in pairs(defaults) do o[k] = v end
	for k, v in pairs(p or {}) do o[k] = v end
	o.Parent = parent
	return o
end
function UI.new(class, parent, p) return uiBase(class, parent, nil, nil, nil, nil, {}, p) end
function UI.frame(parent, x, y, w, h, p)
	return uiBase("Frame", parent, x, y, w, h, { BorderSizePixel = 0 }, p)
end
function UI.label(parent, text, x, y, w, h, p)
	return uiBase("TextLabel", parent, x, y, w, h,
		{ BackgroundTransparency = 1, Text = text, Font = PX, TextSize = 12, TextColor3 = WHITE }, p)
end
function UI.button(parent, x, y, w, h, p)
	return uiBase("TextButton", parent, x, y, w, h,
		{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1, Text = "",
			Font = PX, TextSize = 12, TextColor3 = WHITE, AutoButtonColor = false }, p)
end
function UI.separator(parent, y)
	return UI.frame(parent, 10, y, 260, 1,
		{ Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = LINE })
end
function UI.checkbox(parent, x, y, on)
	local box = UI.frame(parent, x, y, 18, 18,
		{ BackgroundColor3 = on and WHITE or DARK, BorderColor3 = Color3.fromRGB(120, 120, 120), BorderSizePixel = 2 })
	local inner = UI.frame(box, 5, 5, 8, 8,
		{ BackgroundColor3 = Color3.fromRGB(10, 10, 10), Visible = on })
	return box, inner
end
function UI.toggle(parent, text, y, initial, opts)
	opts = opts or {}
	local on = initial == true
	local row = UI.button(parent, 10, y, 260, 24, {
		Size = opts.scaleWidth and UDim2.new(1, -20, 0, 24) or nil,
		BackgroundColor3 = ROWHL, BackgroundTransparency = on and 0 or 1, BorderSizePixel = 0 })
	local accent = UI.frame(row, 0, 0, 3, 24, { BackgroundColor3 = WHITE, Visible = on })
	local box, inner = UI.checkbox(row, 8, 3, on)
	local lbl = UI.label(row, text, 34, 0, 150, 24, {
		Size = opts.scaleWidth and UDim2.new(1, -90, 1, 0) or nil,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = (opts.dimLabel and not on) and GREY or WHITE })
	local stateLabel = UI.label(row, on and "ON" or "OFF", 210, 0, 40, 24, {
		Position = opts.scaleWidth and UDim2.new(1, -50, 0, 0) or nil,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120) })
	local function set(v)
		on = v == true
		if opts.onSet then opts.onSet(on) end
		accent.Visible = on
		inner.Visible = on
		row.BackgroundTransparency = on and 0 or 1
		box.BackgroundColor3 = on and WHITE or DARK
		if opts.dimLabel then lbl.TextColor3 = on and WHITE or GREY end
		stateLabel.Text = on and "ON" or "OFF"
		stateLabel.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
	end
	row.Activated:Connect(function()
		set(not on)
		if opts.onChange then opts.onChange(on) end
	end)
	return set, row
end
function UI.footer(rootFrame, isAlive)
	local sep = UI.frame(rootFrame, nil, nil, nil, 1, {
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -32),
		BackgroundColor3 = WHITE })
	local grad = UI.new("UIGradient", sep, {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = Vector2.new(-1, 0) })
	local tween = game:GetService("TweenService"):Create(grad,
		TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Offset = Vector2.new(1, 0) })
	tween:Play()
	local footer = UI.label(rootFrame, "rscripts.net/@sakizu", nil, nil, nil, 18, {
		Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -24),
		Font = Enum.Font.Code, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = WHITE })
	task.spawn(function()
		local target = "rscripts.net/@sakizu"
		local chars = "!<>-_\\/[]{}=+*^?#01"
		while isAlive() do
			for step = 0, #target * 2 do
				if not isAlive() then return end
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
			while isAlive() and os.clock() < holdUntil do task.wait(0.1) end
		end
	end)
	return function() tween:Cancel() end
end
local rootW = 240
local rootH = 218
local curH = rootH
local rootFrame = UI.frame(gui, 20, 90, rootW, rootH,
	{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true })
local rootScale = UI.new("UIScale", rootFrame)
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(math.min((vp.X - 16) / rootW, (vp.Y - 16) / rootH), 0.5, 1)
		local maxX = math.max(0, vp.X - rootW * rootScale.Scale)
		local maxY = math.max(0, vp.Y - curH * rootScale.Scale)
		rootFrame.Position = UDim2.fromOffset(
			math.clamp(rootFrame.Position.X.Offset, 0, maxX),
			math.clamp(rootFrame.Position.Y.Offset, 0, maxY))
	end
end
UI.frame(rootFrame, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
local header = UI.frame(rootFrame, 0, 2, nil, 30,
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
	{ Name = "FloatIcon", BorderSizePixel = 2, Text = "S", TextSize = 20, Visible = false })
UI.frame(iconBtn, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
closeBtn.Activated:Connect(function() stopFarm(true, true) end)
minBtn.Activated:Connect(function()
	iconBtn.Position = rootFrame.Position
	rootFrame.Visible = false
	iconBtn.Visible = true
end)
local iconDownPos = nil
iconBtn.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		iconDownPos = iconBtn.AbsolutePosition
	end
end)
iconBtn.Activated:Connect(function()
	local moved = iconDownPos and (iconBtn.AbsolutePosition - iconDownPos).Magnitude or 0
	iconDownPos = nil
	if moved < 8 then
		rootFrame.Position = iconBtn.Position
		iconBtn.Visible = false
		rootFrame.Visible = true
		fitScale()
	end
end)
gui.Destroying:Connect(function() stopFarm(true, false) end)
local function makeDraggable(handle, target)
	local active, dragStart, frameStart = nil, nil, nil
	handle.InputBegan:Connect(function(inp)
		if active then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		if handle == header then
			local relX = inp.Position.X - header.AbsolutePosition.X
			if relX >= header.AbsoluteSize.X - 62 * rootScale.Scale then return end
		end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
	end)
	table.insert(conns, UIS.InputChanged:Connect(function(inp)
		if not active then return end
		local sameTouch = inp == active
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1 and inp.UserInputType == Enum.UserInputType.MouseMovement
		if not sameTouch and not mouseMove then return end
		local d = inp.Position - dragStart
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(inp)
		if inp == active then active = nil end
	end))
end
makeDraggable(header, rootFrame)
makeDraggable(iconBtn, iconBtn)
UI.toggle(rootFrame, "AUTO FARM", 42, state.play, { scaleWidth = true, onChange = function(v)
	state.play = v state.loot = v state.sell = v state.crouch = v state.stay = v
	saveCfg()
	if v and startOnboarding then task.spawn(startOnboarding) end
	if not v then
		releaseSessionPin()
		restoreAll()
		if standIfSafe then task.spawn(standIfSafe) end
	end
end })
UI.separator(rootFrame, 74)
local slotNames = { [0] = "Auto Detect", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Slot 5" }
local slotBtn = UI.button(rootFrame, 10, 82, 260, 30,
	{ Size = UDim2.new(1, -20, 0, 30) })
local slotText = UI.label(slotBtn, "", 8, 0, nil, 30,
	{ Size = UDim2.new(1, -40, 0, 30), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, Active = false })
local slotArrowBox = UI.frame(slotBtn, nil, 0, 28, 30,
	{ Position = UDim2.new(1, -28, 0, 0), Size = UDim2.new(0, 28, 0, 30), BackgroundColor3 = ROWHL, BorderColor3 = LINE, BorderSizePixel = 1, Active = false })
local slotArrow = UI.label(slotArrowBox, "v", 0, 0, 28, 30,
	{ Size = UDim2.new(0, 28, 0, 30), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Active = false })
local function slotBtnText()
	slotText.Text = "Character Slot: " .. slotNames[state.slot]
end
slotBtnText()
local _, hopRow = UI.toggle(rootFrame, "AUTO SERVER HOP", 120, state.hop, { scaleWidth = true, onChange = function(v)
	state.hop = v saveCfg()
	if not v and state.play and startOnboarding then task.spawn(startOnboarding) end
	if v and doHop and not canLoadCharacter() then task.spawn(function() doHop() end) end
end })
local hopBtn = UI.button(rootFrame, 10, 152, 260, 24,
	{ Size = UDim2.new(1, -20, 0, 24), Text = "HOP NOW" })
hopBtn.Activated:Connect(function()
	if state.hopping or stopped or not doHop then return end
	task.spawn(function() doHop(true) end)
end)
local slotList = UI.frame(rootFrame, 10, 114, 260, 180,
	{ Size = UDim2.new(1, -20, 0, 180), BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1, Visible = false, ZIndex = 10 })
local slotOpts = {}
local slotOpen = false
local function setSlotOpen(open)
	slotOpen = open
	slotList.Visible = open
	slotArrow.Text = open and "^" or "v"
	curH = open and rootH + 182 or rootH
	rootFrame.Size = UDim2.fromOffset(rootW, curH)
	hopRow.Position = UDim2.fromOffset(10, open and 302 or 120)
	hopBtn.Position = UDim2.fromOffset(10, open and 334 or 152)
	fitScale()
end
for i = 0, 5 do
	local opt = UI.button(slotList, 0, i * 30, 260, 30,
		{ Size = UDim2.new(1, 0, 0, 30), BorderSizePixel = 0, Text = slotNames[i], TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11 })
	slotOpts[i] = opt
	local optPad = UI.new("UIPadding", opt)
	optPad.PaddingLeft = UDim.new(0, 8)
	opt.Activated:Connect(function()
		state.slot = i
		slotBtnText()
		saveCfg()
		setSlotOpen(false)
		if state.play and startOnboarding then task.spawn(startOnboarding) end
	end)
end
slotBtn.Activated:Connect(function()
	if stopped then return end
	if not slotOpen then
		for i = 0, 5 do slotOpts[i].BackgroundColor3 = i == state.slot and WHITE or DARK slotOpts[i].TextColor3 = i == state.slot and Color3.fromRGB(10, 10, 10) or GREY end
	end
	setSlotOpen(not slotOpen)
end)
table.insert(cleanups, UI.footer(rootFrame, function() return alive and G.__NightHelperGen == myGen end))
table.insert(conns, UIS.InputBegan:Connect(function(inp, processed)
	if processed then return end
	if inp.KeyCode == Enum.KeyCode.RightShift then
		if rootFrame.Visible then
			iconBtn.Position = rootFrame.Position
			rootFrame.Visible = false
			iconBtn.Visible = true
		else
			rootFrame.Position = iconBtn.Position
			iconBtn.Visible = false
			rootFrame.Visible = true
			fitScale()
		end
	end
end))
fitScale()
table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))

local nightFolder = RS:WaitForChild("NightSearch", 10)
Event = nightFolder and nightFolder:WaitForChild("Event", 10) or nil
local okArea, SchoolArea = pcall(function()
	local m = nightFolder and nightFolder:WaitForChild("SchoolArea", 5)
	if not m then return nil end
	return require(m)
end)
if not okArea then SchoolArea = nil end
if not Event then
	state.play = false state.loot = false state.sell = false state.crouch = false state.stay = false state.hop = false
	if G.__NightHelperGen == myGen then
		stopped = true
		alive = false
		G.__NightHelperGen = G.__NightHelperGen + 1
		G.__NightHelperCleanup = nil
		releaseSessionPin()
		restoreAll()
		disconnectAll()
		gui:Destroy()
	end
	return
end
local onboardingRunning = false
startOnboarding = function()
	if onboardingRunning or stopped or G.__NightHelperGen ~= myGen or not state.play then return end
	if not canLoadCharacter() then
		trace("TITLE hold character load clock=%.2f nightActive=%s hop=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive")), tostring(state.hop))
		return
	end
	onboardingRunning = true
	setActivity("Loading character", 45)
	pcall(function()
	local function hasRoot()
		local c = LP.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end
	local triedSelect = {}
	local selectExhausted = false
	for _ = 1, 6 do
		if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
		if hasRoot() then state.profileReady = true return end
		pcall(function()
			local folder = RS:WaitForChild("CharacterOnboarding", 5)
			if not folder then return end
			local slotReq = folder:WaitForChild("AppearanceSlotRequest", 5)
			local playReq = folder:WaitForChild("RequestPlay", 5)
			if not slotReq or not playReq then return end
			local _, stateRes = invokeTimeout(slotReq, 10, "State", nil)
			if type(stateRes) ~= "table" or stateRes.Success ~= true or type(stateRes.Slots) ~= "table" then return end
			local slots = stateRes.Slots
			local function slotHas(idx)
				local s = slots[idx]
				return type(s) == "table" and s.Saved == true and (s.Unlocked == true or idx <= 2)
			end
			local candidates, seen = {}, {}
			local function addCandidate(idx)
				idx = tonumber(idx)
				if idx and idx >= 1 and idx <= 5 and not seen[idx] and slotHas(idx) then
					seen[idx] = true
					table.insert(candidates, idx)
				end
			end
			addCandidate(state.slot)
			addCandidate(stateRes.ActiveSlot)
			for i = 1, 5 do addCandidate(i) end
			if #candidates == 0 then return end
			local chosen = false
			for _, pick in ipairs(candidates) do
				if triedSelect[pick] then continue end
				if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
				triedSelect[pick] = true
				local _, freshRes = invokeTimeout(slotReq, 10, "State", nil)
				if type(freshRes) == "table" and freshRes.Success == true and type(freshRes.Slots) == "table" then
					slots = freshRes.Slots
					if not slotHas(pick) then continue end
				end
				if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
				local _, selRes, selTimeout = invokeTimeout(slotReq, 10, "Select", pick)
				if selTimeout then
					for _ = 1, 3 do
						task.wait(1)
						local _, lateRes = invokeTimeout(slotReq, 10, "State", nil)
						if type(lateRes) == "table" and lateRes.Success == true and tonumber(lateRes.ActiveSlot) == pick then selRes = { Success = true } break end
					end
					if type(selRes) ~= "table" or selRes.Success ~= true then return end
				end
				if type(selRes) ~= "table" or selRes.Success ~= true then continue end
				task.wait(0.5)
				if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
				local _, verifyRes = invokeTimeout(slotReq, 10, "State", nil)
				local verifiedActive = type(verifyRes) == "table" and verifyRes.Success == true and tonumber(verifyRes.ActiveSlot) or nil
				if verifiedActive ~= pick then continue end
				chosen = true
				break
			end
			if not chosen then
				local anyUntried = false
				for _, pick in ipairs(candidates) do
					if not triedSelect[pick] then anyUntried = true end
				end
				if not anyUntried then selectExhausted = true end
				return
			end
			if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
			playReq:FireServer()
		end)
		if hasRoot() then state.profileReady = true return end
		if selectExhausted then return end
		local t0 = os.clock()
		while os.clock() - t0 < 5 and G.__NightHelperGen == myGen and state.play and canLoadCharacter() do
			if hasRoot() then state.profileReady = true return end
			task.wait(0.25)
		end
	end
	end)
	onboardingRunning = false
end
if state.play then task.spawn(startOnboarding) end
task.spawn(function()
	local backoff = 5
	while G.__NightHelperGen == myGen and not stopped do
		task.wait(bootSettled() and backoff or 0.5)
		if G.__NightHelperGen ~= myGen or stopped then return end
		local c = LP.Character
		if state.play and canLoadCharacter() and not onboardingRunning and not (c and c:FindFirstChild("HumanoidRootPart")) then
			trace("TITLE periodic retry backoff=%d", backoff)
			startOnboarding()
			backoff = math.min(60, backoff * 2)
		elseif (c and c:FindFirstChild("HumanoidRootPart")) or not canLoadCharacter() then
			backoff = 5
			if state.play and state.hop and not canLoadCharacter() then idleHeartbeat("Waiting for night server", math.max(15, (state.hopBackoffUntil or 0) - os.clock() + 15)) end
		end
	end
end)
local CONFIG_PATH = "SAKIZU/SchoolCombat/config.json"
local CONFIG = nil
local function cfgVec(v)
	if type(v) ~= "table" then return nil end
	local x, y, z = tonumber(v.x), tonumber(v.y), tonumber(v.z)
	if not x or not y or not z then return nil end
	local pos = Vector3.new(x, y, z)
	if pos.Y <= -100 or pos.Magnitude >= 10000 then return nil end
	return pos
end
local function loadConfig()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if not isfile(CONFIG_PATH) then return nil end
		return Http:JSONDecode(readfile(CONFIG_PATH))
	end)
	if not ok or type(data) ~= "table" then return end
	if tonumber(data.placeId) ~= game.PlaceId then return end
	if type(data.rooms) ~= "table" and type(data.clerks) ~= "table" and type(data.schoolArea) ~= "table" then return end
	CONFIG = data
end
loadConfig()
local function cfgShelter(room)
	if type(room) ~= "string" or not room:match("^[BC][12]$") then return nil end
	if not SchoolArea then return nil end
	local r = CONFIG and type(CONFIG.rooms) == "table" and CONFIG.rooms[room] or nil
	local pos = r and cfgVec(r.shelterCenter) or nil
	if not pos then return nil end
	local ok, chk = pcall(function() return SchoolArea.room(pos) end)
	if not ok or chk ~= room then return nil end
	return pos
end
local function cfgClerk()
	local c = CONFIG and type(CONFIG.clerks) == "table" and CONFIG.clerks[1] or nil
	if type(c) ~= "table" then return nil, nil end
	local range = tonumber(c.counterRange)
	if range and (range <= 0 or range > 40) then range = nil end
	return cfgVec(c.counterPosition), range
end
local function saneSweep(v)
	v = tonumber(v)
	if v and v >= 5 and v <= 30 then return v end
	return nil
end
local function cfgSweep()
	local sa = CONFIG and type(CONFIG.schoolArea) == "table" and CONFIG.schoolArea or nil
	return saneSweep(sa and sa.Sweep)
end
local function areaSweep()
	return cfgSweep() or saneSweep(SchoolArea and SchoolArea.Sweep) or 15
end
local function waitRoot(secs)
	local t0 = os.clock()
	while not root() and os.clock() - t0 < secs and G.__NightHelperGen == myGen do task.wait(0.25) end
	return root()
end
local function settleTeleport(r, cf, keepPlatform)
	if not r then return end
	releaseSessionPin()
	local wasAnchored = r.Anchored
	local hum0 = humanoid() local wasPlatform = hum0 and hum0.PlatformStand or false
	pinRoot(r)
	r.CFrame = cf
	r.AssemblyLinearVelocity = Vector3.zero r.AssemblyAngularVelocity = Vector3.zero
	task.wait(0.3)
	r.AssemblyLinearVelocity = Vector3.zero r.AssemblyAngularVelocity = Vector3.zero
	if not keepPlatform then
		unpinRoot(r, wasAnchored, wasPlatform)
	end
end
local VISITED_PATH = "SAKIZU/smartfarm-visited.json"
local cachedEpoch = nil
local function nightEpoch()
	if workspace:GetAttribute("NightSearchActive") ~= true then
		cachedEpoch = nil
	elseif cachedEpoch then
		return cachedEpoch
	end
	local t = workspace:GetServerTimeNow()
	if Lighting.ClockTime < 5 then t -= 86400 end
	local epoch = math.floor(t / 86400)
	if workspace:GetAttribute("NightSearchActive") == true then
		cachedEpoch = epoch
	end
	return epoch
end
local function pruneVisited()
	local epoch = nightEpoch()
	local keys = {}
	for k in pairs(state.visited) do
		local e = tonumber(tostring(k):match("|(%d+)|"))
		if not e or e < epoch - 1 then
			state.visited[k] = nil
		else
			table.insert(keys, k)
		end
	end
	if #keys > 3000 then
		table.sort(keys, function(a, b)
			return (tonumber(tostring(a):match("|(%d+)|")) or 0) < (tonumber(tostring(b):match("|(%d+)|")) or 0)
		end)
		for i = 1, #keys - 3000 do
			state.visited[keys[i]] = nil
		end
	end
end
local function saveVisited()
	if not writefile then return end
	pruneVisited()
	pcall(function() if makefolder then makefolder("SAKIZU") end end)
	pcall(function() writefile(VISITED_PATH, Http:JSONEncode(state.visited)) end)
end
local function loadVisited()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if not isfile(VISITED_PATH) then return nil end
		return Http:JSONDecode(readfile(VISITED_PATH))
	end)
	if ok and type(data) == "table" then
		state.visited = data
		local before = 0
		for _ in pairs(data) do before += 1 end
		pruneVisited()
		local after = 0
		for _ in pairs(state.visited) do after += 1 end
		if after < before then saveVisited() end
	end
end
loadVisited()
local COOLDOWN_PATH = "SAKIZU/smartfarm-cooldown.json"
local COOLDOWN_SEC = 60
local function saveCooldown()
	if not writefile then return end
	local now = os.time()
	for k, expiry in pairs(state.cooldown) do
		if type(expiry) ~= "number" or expiry <= now then
			state.cooldown[k] = nil
		end
	end
	pcall(function() if makefolder then makefolder("SAKIZU") end end)
	pcall(function() writefile(COOLDOWN_PATH, Http:JSONEncode(state.cooldown)) end)
end
local function loadCooldown()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if not isfile(COOLDOWN_PATH) then return nil end
		return Http:JSONDecode(readfile(COOLDOWN_PATH))
	end)
	if ok and type(data) == "table" then
		local now, pruned = os.time(), false
		for k, expiry in pairs(data) do
			if type(expiry) == "number" and expiry > now then
				state.cooldown[k] = math.min(expiry, now + COOLDOWN_SEC)
			else
				pruned = true
			end
		end
		if pruned then saveCooldown() end
	end
end
loadCooldown()
local function cooldownLeft(key)
	local expiry = key and state.cooldown[key]
	if type(expiry) ~= "number" then return 0 end
	local left = expiry - os.time()
	if left <= 0 then state.cooldown[key] = nil saveCooldown() return 0 end
	return left
end
local function promptPos(p)
	local parent = p.Parent
	if parent and parent:IsA("BasePart") then return parent.Position end
	if parent and parent:IsA("Attachment") then return parent.WorldPosition end
	return nil
end
local function promptKey(p)
	local pos = promptPos(p)
	if not pos then return nil end
	return game.JobId .. "|" .. nightEpoch() .. "|" .. math.round(pos.X) .. "," .. math.round(pos.Y) .. "," .. math.round(pos.Z)
end
local function markVisited(key)
	if not key then return end
	if state.cooldown[key] then state.cooldown[key] = nil saveCooldown() end
	if state.visited[key] then return end
	state.visited[key] = true
	saveVisited()
end
local function roomOf(pos)
	if not SchoolArea or not pos then return nil end
	local ok, r = pcall(function() return SchoolArea.room(pos) end)
	return ok and r or nil
end
local function floorOf(pos)
	if not SchoolArea or not pos then return nil end
	local ok, f = pcall(function() return SchoolArea.floor(pos) end)
	return ok and f or nil
end
local function patrolInfo()
	local room = workspace:GetAttribute("PatrolRoom")
	local sweepEnd = LP:GetAttribute("WindowSweepEnd")
	local rem = (type(sweepEnd) == "number") and (sweepEnd - workspace:GetServerTimeNow()) or nil
	local r = root()
	local myRoom = r and roomOf(r.Position) or nil
	local active = room ~= nil and rem ~= nil and rem > 0
	return room, rem, myRoom, active
end
for _, evName in ipairs({ "PromptShown", "PromptHidden", "PromptTriggered" }) do
	table.insert(conns, PPS[evName]:Connect(function(p)
		if G.__NightHelperGen ~= myGen then return end
		local ns = workspace:FindFirstChild("NightSearch")
		if ns and p:IsDescendantOf(ns) and evName == "PromptShown" then
			state.sellShownPrompt = p
		end
	end))
end
table.insert(conns, Event.OnClientEvent:Connect(function(kind, a, b, c)
	if G.__NightHelperGen ~= myGen then return end
	if kind == "Bag" then
		state.bag = a or {}
	elseif kind == "Grid" or kind == "Show" then
		if state.session ~= nil then state.pendingCloseAt = os.clock() end
		state.kind = a state.session = c state.revealed = {} state.takeFired = {} state.bagAtStart = #state.bag state.takeCount = 0 state.completePending = false
		state.sessionComplete = false state.nothingLeft = false state.sessionClosedPremature = false state.sessionOpenedAt = os.clock()
		if a ~= "Sell" then state.sessionKey = state.currentKey end
		if a == "Sell" and state.sell then
			local sid = state.session task.delay(0.25, function() if G.__NightHelperGen == myGen and state.play and state.session == sid then Event:FireServer("Sell", sid, 0) end end)
		end
	elseif kind == "Reveal" and a == state.session then
		state.revealed[b] = c
		if state.loot and #state.bag < 5 then
			state.takeFired[b] = true state.takeCount += 1
			local sid2, slot = state.session, b
			task.delay(0.2, function() if G.__NightHelperGen == myGen and state.loot and state.session == sid2 then Event:FireServer("Take", sid2, slot) end end)
		end
	elseif kind == "Complete" and a == state.session then
		local sid = a
		state.sessionComplete = true
		local untaken = false
		for slot in pairs(state.revealed) do if not state.takeFired[slot] then untaken = true end end
		if not untaken and #state.bag < 5 then
			local key, expect = state.sessionKey or state.currentKey, state.bagAtStart + state.takeCount
			state.completePending = true
			task.spawn(function()
				for _ = 1, 30 do
					if #state.bag >= expect then break end
					task.wait(0.1)
				end
				if G.__NightHelperGen == myGen and #state.bag >= expect then
					markVisited(key)
				elseif G.__NightHelperGen == myGen and key and not state.visited[key] and #state.bag < 5 then
					state.cooldown[key] = os.time() + COOLDOWN_SEC
					saveCooldown()
				end
				state.completePending = false
			end)
		end
		state.sessionKey = nil
		task.delay(0.2, function() if state.session == sid then state.session = nil end end)
	elseif kind == "Sold" or kind == "StoreError" then
		if a == state.session or kind == "StoreError" then state.session = nil state.kind = nil end
	elseif kind == "Notice" then
		if tostring(a):find("Nothing left") then
			state.nothingLeft = true
			markVisited(state.currentKey or state.sessionKey)
			state.sessionKey = nil state.session = nil
		end
	elseif kind == "Close" then
		if a ~= nil then
			if a == state.session then
				if not state.sessionComplete and state.kind ~= "Sell" then state.sessionClosedPremature = true end
				state.session = nil state.kind = nil
			end
		elseif state.session ~= nil then
			if state.pendingCloseAt > 0 and state.sessionOpenedAt >= state.pendingCloseAt and os.clock() - state.sessionOpenedAt < 0.5 then
				state.pendingCloseAt = 0
			else
				if not state.sessionComplete and state.kind ~= "Sell" then state.sessionClosedPremature = true end
				state.session = nil state.kind = nil
			end
		end
	elseif kind == "Caught" or kind == "BeginCatchFade" then
		state.caughtLatch = true
		trace("CAUGHT latch kind=%s", tostring(kind))
		if state.session ~= nil and not state.sessionComplete then state.sessionClosedPremature = true end
		state.session = nil state.kind = nil state.sessionKey = nil
		releaseSessionPin()
	end
end))
local function clerkPos()
	for _, p in ipairs(CS:GetTagged("NightClerkPrompt")) do
		local live = p:GetAttribute("CounterPosition")
		local range = tonumber(p:GetAttribute("CounterRange"))
		if range and (range <= 0 or range > 40) then range = nil end
		if typeof(live) == "Vector3" and live.Y > -100 and live.Magnitude < 10000 then
			return live, p, range
		end
		local cfg, cfgRange = cfgClerk()
		if cfg then return cfg, p, range or cfgRange end
		return live, p, range
	end
	local cfg, cfgRange = cfgClerk()
	if cfg then return cfg, nil, cfgRange end
	return nil, nil, nil
end
local function sanePos(pos)
	return typeof(pos) == "Vector3" and pos.Y > -100 and pos.Magnitude < 10000
end
local function findNpcNear(target)
	local best, bestDist = nil, 40
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") and d.Parent and d.Parent ~= LP.Character then
			local head = d.Parent:FindFirstChild("Head") or d.Parent:FindFirstChild("HumanoidRootPart")
			if head and head:IsA("BasePart") then
				local dist = (head.Position - target).Magnitude
				if dist < bestDist then best, bestDist = head, dist end
			end
		end
	end
	return best
end
local patrolDue
local function goSell()
	if G.__NightHelperGen ~= myGen or not state.play then return end
	releaseSessionPin()
	local pos, prompt, counterRange = clerkPos()
	if not prompt and not sanePos(pos) then return end
	local r = waitRoot(10)
	if not r then return end
	local part = (prompt and prompt.Parent and prompt.Parent:IsA("BasePart")) and prompt.Parent or nil
	local target = part and part.Position or pos
	local stand
	local fixedFacing = false
	if sanePos(pos) then
		stand = pos + Vector3.new(4.6, 1.1, -0.1)
		fixedFacing = true
	elseif part then
		local lv = Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z)
		if lv.Magnitude < 0.1 then lv = Vector3.new(0, 0, 1) end
		stand = part.Position + lv.Unit * 4 + Vector3.new(0, 3, 0)
	else
		return
	end
	if counterRange and sanePos(pos) and (stand - pos).Magnitude > counterRange - 0.3 then
		stand = pos + (stand - pos).Unit * math.max(1, counterRange - 0.8)
	end
	local promptAt = prompt and promptPos(prompt) or nil
	if prompt and promptAt then
		local maxDist = tonumber(prompt.MaxActivationDistance)
		if maxDist and maxDist > 1 and (stand - promptAt).Magnitude > maxDist - 0.3 then
			stand = promptAt + (stand - promptAt).Unit * math.max(1, maxDist - 0.8)
		end
	end
	local npcHead = findNpcNear(target)
	local faceTarget = fixedFacing and (stand + Vector3.new(10, 0, 0)) or (npcHead and npcHead.Position or target)
	local dir = fixedFacing and Vector3.new(1, 0, 0) or (stand - target)
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.5 then dir = part and Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z) or Vector3.new(0, 0, 1) end
	if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
	dir = dir.Unit
	local wasAnchored = r.Anchored
	local hum0 = humanoid() local wasPlatform = hum0 and hum0.PlatformStand or false
	local sessBefore = state.session
	state.sellShownPrompt = nil
	pcall(function()
		if G.__NightHelperGen ~= myGen or not state.play then return end
		LP.CameraMode = Enum.CameraMode.Classic
		if (r.Position - stand).Magnitude > 3 then
			settleTeleport(r, CFrame.lookAt(stand, Vector3.new(faceTarget.X, stand.Y, faceTarget.Z)), true)
		else
			r.CFrame = CFrame.lookAt(r.Position, Vector3.new(faceTarget.X, r.Position.Y, faceTarget.Z))
			pinRoot(r)
		end
		startCameraFollow(faceTarget)
		forcePrompt(prompt)
		local tShow = os.clock()
		while os.clock() - tShow < 2 and G.__NightHelperGen == myGen and state.play do
			if prompt and state.sellShownPrompt == prompt then break end
			local drift = r.Position - stand drift = Vector3.new(drift.X, 0, drift.Z)
			if drift.Magnitude > 3 then
				if G.__NightHelperGen ~= myGen or not state.play then break end
				settleTeleport(r, CFrame.lookAt(stand, Vector3.new(faceTarget.X, stand.Y, faceTarget.Z)), true)
				break
			end
			task.wait(0.05)
		end
		if prompt and prompt:IsA("ProximityPrompt") then
			for attempt = 1, 8 do
				if G.__NightHelperGen ~= myGen or not state.play then break end
				if patrolDue() then break end
				if #state.bag == 0 then break end
				if state.kind == "Sell" and state.session ~= nil and state.session ~= sessBefore then break end
				if (r.Position - stand).Magnitude > 0.5 then
					r.CFrame = CFrame.lookAt(stand, Vector3.new(faceTarget.X, stand.Y, faceTarget.Z))
				end
				r.Anchored = false
				r.AssemblyLinearVelocity = Vector3.zero r.AssemblyAngularVelocity = Vector3.zero
				local humP = humanoid() if humP then humP.PlatformStand = true end
				prompt:InputHoldBegin() task.wait(prompt.HoldDuration + 0.05) prompt:InputHoldEnd()
				pinRoot(r)
				local t0 = os.clock()
				while os.clock() - t0 < 0.4 and G.__NightHelperGen == myGen and state.play do
					if #state.bag == 0 then break end
					if state.kind == "Sell" and state.session ~= nil and state.session ~= sessBefore then break end
					task.wait(0.05)
				end
			end
		end
	end)
	restorePrompt(prompt)
	restoreView()
	unpinRoot(r, wasAnchored, wasPlatform)
end
local sellFailAt = -100
local function sellAndWaitInner()
	for _ = 1, 2 do
		if G.__NightHelperGen ~= myGen or not state.play then return #state.bag == 0 end
		if patrolDue() then return #state.bag == 0 end
		goSell()
		for _ = 1, 120 do
			if #state.bag == 0 then
				task.wait(0.1)
				return true
			end
			if G.__NightHelperGen ~= myGen or not state.play then return false end
			if patrolDue() or state.ceilingDanger then return false end
			if state.kind == "Sell" and state.session ~= nil and os.clock() >= (state.sellRefireAt or 0) then state.sellRefireAt = os.clock() + 3 Event:FireServer("Sell", state.session, 0) end
			task.wait(0.1)
		end
	end
	return #state.bag == 0
end
local function sellAndWait()
	setActivity("Selling", 45)
	if #state.bag == 0 then return true end
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, sell skipped") return false end
	if G.__NightHelperGen ~= myGen or not state.play then return false end
	if state.selling then
		local t0 = os.clock()
		while state.selling and G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 30 do
			task.wait(0.1)
		end
		return #state.bag == 0
	end
	if os.clock() - sellFailAt < 15 then return false end
	state.selling = true
	local ok, result = pcall(sellAndWaitInner)
	state.selling = false
	if not ok or not result then
		if G.__NightHelperGen == myGen and state.play and not patrolDue() then
			sellFailAt = os.clock()
		end
		return #state.bag == 0
	end
	return true
end
local SHELTER_REM = areaSweep() + 4
patrolDue = function()
	local room, rem, myRoom, active = patrolInfo()
	return active and rem ~= nil and rem <= SHELTER_REM, room, rem, myRoom, active
end
local function waitPatrolClear()
	local t0 = os.clock()
	while G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 40 do
		local _, _, _, active = patrolInfo()
		if not active then
			return true
		end
		task.wait(0.5)
	end
	return false
end
local function shelterPos(room)
	if type(room) ~= "string" or not room:match("^[BC][12]$") then return nil end
	local cfg = cfgShelter(room)
	if cfg then return cfg end
	local y = room:sub(1, 1) == "B" and 57.5 or 74.5
	local z = room:sub(2, 2) == "1" and -80 or -130
	return Vector3.new(588, y, z)
end
local function ensureCrouch()
	for _ = 1, 8 do
		if G.__NightHelperGen ~= myGen or not state.loot then return LP:GetAttribute("NightCrouched") == true end
		if LP:GetAttribute("NightCrouched") == true then
			state.crouched = true
			return true
		end
		state.crouched = true
		state.crouchTryAt = os.clock()
		Event:FireServer("Crouch", true)
		task.wait(0.4)
	end
	return LP:GetAttribute("NightCrouched") == true
end
local function ensureStand()
	local _, _, _, active = patrolInfo()
	if active then
		return false
	end
	for _ = 1, 6 do
		if G.__NightHelperGen ~= myGen then return false end
		if LP:GetAttribute("NightCrouched") ~= true then
			state.crouched = false
			return true
		end
		Event:FireServer("Crouch", false)
		task.wait(0.4)
	end
	local stood = LP:GetAttribute("NightCrouched") ~= true
	if stood then state.crouched = false end
	return stood
end
standIfSafe = ensureStand
local function crouchAtShelter(pos, room)
	for attempt = 1, 3 do
		if ensureCrouch() then return true end
		if G.__NightHelperGen ~= myGen or not state.play then return false end
		if pos and attempt < 3 then
			local r = root() or waitRoot(3)
			if r then
				local retryPos = pos + Vector3.new(0, attempt, 0)
				settleTeleport(r, CFrame.lookAt(retryPos, retryPos + Vector3.new(-1, 0, 0)))
				task.wait(0.2)
			end
		else
			task.wait(0.5)
		end
	end
	return LP:GetAttribute("NightCrouched") == true
end
local function atClerkFloorNil()
	local r = root()
	if not r or floorOf(r.Position) ~= nil then return false end
	local pos = clerkPos()
	if sanePos(pos) then
		local stand = pos + Vector3.new(4.6, 1.1, -0.1)
		return (r.Position - stand).Magnitude <= 10
	end
	return true
end
local function shelterPatrolInner()
	local _, rem0, _, active0 = patrolInfo()
	if not active0 then
		return true
	end
	abortSession(false)
	local sweep = areaSweep()
	if rem0 ~= nil and rem0 <= sweep and atClerkFloorNil() then
		local cleared = waitPatrolClear()
		if cleared then
			ensureStand()
			if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then sellAndWait() end
		end
		return cleared and #state.bag < 5
	end
	if #state.bag >= 5 and rem0 ~= nil and rem0 > SHELTER_REM + 5 and G.__NightHelperGen == myGen and state.play then
		sellAndWait()
		local _, _, _, active1 = patrolInfo()
		if not active1 then return true end
	end
	local room = patrolInfo()
	local pos = shelterPos(room)
	if not pos then
		if not crouchAtShelter(nil, room) then local rr=root() if rr then settleTeleport(rr, CFrame.lookAt(Vector3.new(583.7,39.4,-189.4), Vector3.new(593.7,39.4,-189.4))) end end
		local cleared = waitPatrolClear()
		if cleared then
			ensureStand()
			if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then sellAndWait() end
		end
		return cleared and #state.bag < 5
	end
	local r = root() or waitRoot(5)
	if r then
		if G.__NightHelperGen ~= myGen or not state.play then return false end
		settleTeleport(r, CFrame.lookAt(pos, pos + Vector3.new(-1, 0, 0)))
		startCameraFollow(pos + Vector3.new(-10, 0, 0))
		task.wait(0.2)
		local _, _, myRoom2 = patrolInfo()
		if myRoom2 ~= room then
			local r2 = root()
			if r2 then
				if G.__NightHelperGen ~= myGen or not state.play then return false end
				settleTeleport(r2, CFrame.lookAt(pos + Vector3.new(0, 2, 0), pos + Vector3.new(-1, 2, 0)))
				task.wait(0.2)
			end
		end
	end
	if not crouchAtShelter(pos, room) then local rr=root() if rr then settleTeleport(rr, CFrame.lookAt(Vector3.new(583.7,39.4,-189.4), Vector3.new(593.7,39.4,-189.4))) end end
	local cleared = waitPatrolClear()
	if cleared then
		ensureStand()
		if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then
			sellAndWait()
		end
	end
	restoreView()
	return cleared and #state.bag < 5
end
local function shelterPatrol()
	setActivity("Sheltering from patrol", 45)
	if state.patrolSheltering then return false end
	state.patrolSheltering = true
	state.patrolShelter = false
	local ok, result = pcall(shelterPatrolInner)
	state.patrolSheltering = false
	state.patrolShelter = false
	restoreView()
	if not ok then return false end
	return result
end
local function waitShelterTime()
	local waitT0 = os.clock()
	while G.__NightHelperGen == myGen and state.play do
		if os.clock() - waitT0 > 45 then trace("WATCHDOG patrol wait timeout, proceeding") setActivity("Patrol wait timeout", 20, true) return true end
		local due, _, _, _, active = patrolDue()
		if not active then return true end
		if due or state.patrolShelter then return shelterPatrol() end
		task.wait(0.5)
	end
	return false
end
local function sellBagFull()
	if #state.bag < 5 then return true end
	if G.__NightHelperGen ~= myGen or not state.play then return false end
	local _, rem, _, active = patrolInfo()
	if (not active or (rem ~= nil and rem > SHELTER_REM + 5)) and not state.patrolShelter then
		if not sellAndWait() then return false end
		if state.patrolShelter or patrolDue() then
			return shelterPatrol()
		end
		return true
	end
	if active and rem ~= nil and rem > SHELTER_REM then
		if not waitShelterTime() then return false end
	else
		if not shelterPatrol() then return false end
	end
	if #state.bag >= 5 then
		if G.__NightHelperGen ~= myGen or not state.play then return false end
		return sellAndWait()
	end
	return true
end

local okCeil, CeilingPattern = pcall(function()
	local m = nightFolder and nightFolder:WaitForChild("CeilingPattern", 5)
	if not m then return nil end
	return require(m)
end)
if not okCeil then CeilingPattern = nil end
local function ceilingState()
	if workspace:GetAttribute("NightSearchActive") ~= true then return nil end
	if workspace:GetAttribute("PatrolRoom") ~= nil then return nil end
	local raw = workspace:GetAttribute("CeilingWatch")
	if type(raw) ~= "string" or raw == "" then return nil end
	local ok, data = pcall(function() return Http:JSONDecode(raw) end)
	if not ok or type(data) ~= "table" then return nil end
	return data
end
local function ceilingDangerNow()
	local data = ceilingState()
	if not data then return false, nil end
	if data.victim ~= nil and tonumber(data.victim) == LP.UserId then return true, data end
	if data.drop ~= nil then return false, data end
	if not CeilingPattern or type(CeilingPattern.Sites) ~= "table" then return false, data end
	local site = CeilingPattern.Sites[tonumber(data.site) or 0]
	local r = root()
	if not site or not r or type(data.born) ~= "number" then return false, data end
	if floorOf(r.Position) == nil or floorOf(r.Position) ~= site.floor then return false, data end
	local age = workspace:GetServerTimeNow() - data.born
	if age < 0 then age = 0 end
	for _, ahead in ipairs({ 0, 0.5, 1.0 }) do
		local ok, startPos, footPos = pcall(function() return CeilingPattern.beam(site, age + ahead) end)
		if ok and typeof(startPos) == "Vector3" and typeof(footPos) == "Vector3" then
			local radius = CeilingPattern.radius((footPos - startPos).Magnitude) + 3
			local d = r.Position - footPos
			d = Vector3.new(d.X, 0, d.Z)
			if d.Magnitude <= radius then return true, data end
		end
	end
	return false, data
end
local function ceilingEvacuate(data)
	if state.ceilingEvacuating then return end
	state.ceilingEvacuating = true
	state.ceilingDanger = true
	trace("CEILING danger site=%s born=%s victim=%s drop=%s", tostring(data and data.site), tostring(data and data.born), tostring(data and data.victim), tostring(data and data.drop))
	local born = data and data.born
	pcall(function()
		abortSession(false)
		releaseSessionPin()
		local r = root()
		if r and floorOf(r.Position) ~= nil then
			local pos = clerkPos()
			if true then
				local stand = (sanePos(pos) and pos + Vector3.new(4.6, 1.1, -0.1)) or Vector3.new(583.7, 39.4, -189.4)
				settleTeleport(r, CFrame.lookAt(stand, stand + Vector3.new(10, 0, 0)))
				startCameraFollow(stand + Vector3.new(10, 0, 0))
				trace("CEILING evacuate clerk stand")
			end
		end
		local t0 = os.clock()
		while G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 15 do
			local cur = ceilingState()
			if not cur or cur.born ~= born then break end
			local danger = ceilingDangerNow()
			local rr = root()
			if not danger and rr and floorOf(rr.Position) == nil then break end
			task.wait(0.25)
		end
	end)
	state.ceilingDanger = false
	state.ceilingEvacuating = false
	restoreView()
	trace("CEILING clear bag=%d", #state.bag)
	if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then sellAndWait() end
end
task.spawn(function()
	while G.__NightHelperGen == myGen and not stopped do
		task.wait(0.1)
		if state.play and state.loot and not state.patrolSheltering and not state.ceilingEvacuating then
			local danger, data = ceilingDangerNow()
			if danger then ceilingEvacuate(data) end
		end
	end
end)
local function searchPrompts()
	local out = {}
	local ns = workspace:FindFirstChild("NightSearch")
	if ns then
		for _, d in ipairs(ns:GetDescendants()) do
			if d:IsA("ProximityPrompt") and not CS:HasTag(d, "NightClerkPrompt") then table.insert(out, d) end
		end
	end
	return out
end
local function sessionOpened(sessBefore)
	return state.session ~= nil and state.session ~= sessBefore and state.kind ~= "Sell"
end
local function waitSession(sessBefore, secs)
	if state.nothingLeft then return false end
	for _ = 1, math.floor(secs * 20) do
		task.wait(0.05)
		if G.__NightHelperGen ~= myGen or not state.loot then return false end
		if state.nothingLeft then return false end
		if sessionOpened(sessBefore) then return true end
	end
	return sessionOpened(sessBefore)
end
local function pressPrompt(p, sessBefore)
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, press skipped") return false end
	if state.ceilingDanger then return false end
	if state.nothingLeft then return false end
	releaseSessionPin()
	local r = root()
	local wasAnchored = r and r.Anchored
	local hum0 = humanoid() local wasPlatform = hum0 and hum0.PlatformStand or false
	if r then pinRoot(r) end
	local ok = false
	pcall(function()
		if p.ActionText ~= "Search" and fireproximityprompt then
			pcall(function() fireproximityprompt(p) end)
			if waitSession(sessBefore, 0.8) then ok = true return end
			if state.nothingLeft then return end
		end
		pinRoot(r)
		pcall(function() p:InputHoldBegin() task.wait(p.HoldDuration + 0.05) p:InputHoldEnd() end)
		ok = waitSession(sessBefore, 0.8)
	end)
	if not ok and sessionOpened(sessBefore) then ok = true end
	if ok and r then
		pinRoot(r)
		sessionPin = { r = r, wasAnchored = wasAnchored, wasPlatform = wasPlatform }
	else
		unpinRoot(r, wasAnchored, wasPlatform)
	end
	return ok
end
local function tryOpen(p, setup)
	local sessBefore = state.session
	local ok = false
	pcall(function()
		if setup then setup() end
		if G.__NightHelperGen ~= myGen or not state.loot then return end
		ok = pressPrompt(p, sessBefore)
	end)
	if not ok then restoreView() end
	return ok
end
local function openPrompt(p)
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, open skipped") return false end
	if state.ceilingDanger then return false end
	local part = p.Parent
	if not (part and part:IsA("BasePart")) then return false end
	forcePrompt(p)
	local function sideAttempt(off)
		return tryOpen(p, function()
			local r = root()
			if r then settleTeleport(r, CFrame.lookAt(part.Position + off + Vector3.new(0, 1, 0), part.Position)) end
			startCameraFollow(part.Position)
			task.wait(0.2)
		end)
	end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	if sideAttempt(part.CFrame.LookVector * 3) then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	local okTop = tryOpen(p, function()
		local r = root()
		LP.CameraMode = Enum.CameraMode.Classic
		if r then
			local topPos = part.Position + Vector3.new(0, 3.2, 0)
			settleTeleport(r, CFrame.lookAt(topPos, part.Position))
			startCameraFollow(part.Position)
		end
		task.wait(0.2)
	end)
	if okTop then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	if sideAttempt(part.CFrame.RightVector * 3) then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	if sideAttempt(-part.CFrame.RightVector * 3) then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	return false
end
local function lootPromptInner(p, key)
	local myEpoch = opEpoch
	state.currentKey = key
	state.sessionKey = nil
	state.nothingLeft = false
	local pRoom = roomOf(promptPos(p))
	local outcome = "fail"
	for _ = 1, 8 do
		setActivity("Looting", 60)
		if not state.loot or G.__NightHelperGen ~= myGen or myEpoch ~= opEpoch or state.caughtLatch or LP:GetAttribute("NightCaught") == true then
			outcome = "off"
			break
		end
		if state.visited[key] then
			outcome = "done"
			break
		end
		local due, room, _, _, active = patrolDue()
		if state.patrolShelter or due then
			if not shelterPatrol() then
				outcome = "patrol"
				break
			end
		elseif active and pRoom ~= room then
			outcome = "patrol"
			break
		end
		if #state.bag >= 5 then
			if not sellBagFull() then
				releaseSessionPin()
				return false
			end
		end
		state.sessionComplete = false
		state.nothingLeft = false
		state.sessionClosedPremature = false
		state.promptServiceDown = false
		while state.ceilingDanger and state.loot and G.__NightHelperGen == myGen do idleHeartbeat("Avoiding ceiling keeper", 30) task.wait(0.25) end
		if not openPrompt(p) then
			if state.nothingLeft or state.visited[key] then
				outcome = "done"
			elseif state.promptServiceDown or state.ceilingDanger then
				outcome = "patrol"
			elseif state.patrolShelter or patrolDue() then
				releaseSessionPin()
				shelterPatrol()
				outcome = "patrol"
			elseif not state.loot or G.__NightHelperGen ~= myGen then
				outcome = "off"
			else
				state.cooldown[key] = os.time() + COOLDOWN_SEC
				saveCooldown()
				outcome = "done"
			end
			break
		end
		local waited = 0
		while waited < 26 do
			setActivity("Looting", 60)
			task.wait(0.25)
			waited += 0.25
			if sessionPin then
				local cur = root()
				if cur and cur ~= sessionPin.r then
					unpinRoot(sessionPin.r, sessionPin.wasAnchored, sessionPin.wasPlatform)
					sessionPin.r = cur
				end
				if cur and cur == sessionPin.r then pinRoot(cur) end
			end
			if not state.loot or G.__NightHelperGen ~= myGen then break end
			if state.ceilingDanger or myEpoch ~= opEpoch or state.caughtLatch or LP:GetAttribute("NightCaught") == true then break end
			if patrolDue() then
				state.patrolShelter = true
				break
			end
			if state.nothingLeft or state.visited[key] then break end
			if state.sessionClosedPremature then break end
			if state.sessionComplete and not state.completePending and #state.bag < 5 then break end
			if #state.bag >= 5 then break end
			if state.session == nil and waited > 1 and not state.completePending then break end
		end
		if state.sessionClosedPremature and not state.visited[key] and #state.bag < 5 then
			state.cooldown[key] = os.time() + COOLDOWN_SEC
			saveCooldown()
			outcome = "done"
			break
		end
		if state.patrolShelter then
			releaseSessionPin()
			shelterPatrol()
			outcome = "patrol"
			break
		end
		if not state.loot or G.__NightHelperGen ~= myGen or myEpoch ~= opEpoch or state.caughtLatch or LP:GetAttribute("NightCaught") == true then
			outcome = "off"
			break
		end
		if state.nothingLeft or state.visited[key] then
			outcome = "done"
			break
		end
		if #state.bag >= 5 then
			releaseSessionPin()
			if not sellBagFull() then return false end
		elseif state.sessionComplete then
			outcome = "done"
			break
		elseif waited >= 26 then
			clearStaleSession("loot timeout")
			outcome = "timeout"
			break
		end
	end
	if outcome == "timeout" or outcome == "fail" then
		if state.loot and G.__NightHelperGen == myGen and not state.visited[key] then
			state.cooldown[key] = os.time() + COOLDOWN_SEC
			saveCooldown()
		end
	end
	return true
end
local function lootPrompt(p, key)
	local ok, result = pcall(lootPromptInner, p, key)
	releaseSessionPin()
	restoreView()
	state.currentKey = nil
	if not ok then
		if state.loot and G.__NightHelperGen == myGen and not state.visited[key] then
			state.cooldown[key] = os.time() + COOLDOWN_SEC
			saveCooldown()
		end
		return false
	end
	restoreView()
	if not state.loot then restoreAll() end
	return result
end
task.spawn(function()
	while G.__NightHelperGen == myGen do
		task.wait(0.1)
		local c = LP.Character local hum = c and c:FindFirstChildOfClass("Humanoid")
		if state.play and hum and hum.Sit and workspace:GetAttribute("NightSearchActive") == true then hum.Sit = false hum.Jump = true end
	end
end)
task.spawn(function()
	while G.__NightHelperGen == myGen do
		task.wait(0.5)
		if state.stay then
			local untilT = LP:GetAttribute("DuskDecisionUntil")
			if untilT and untilT > workspace:GetServerTimeNow() and state.duskAnswered ~= untilT then
				state.duskAnswered = untilT
				Event:FireServer("DuskChoice", untilT, "Stay")
				task.wait(5)
			end
		end
		if not state.patrolSheltering then
			local room, rem, myRoom, active = patrolInfo()
			if state.crouch then
				local wantCrouch = active and rem ~= nil and rem <= SHELTER_REM and myRoom ~= nil and myRoom == room
				if wantCrouch and LP:GetAttribute("NightCrouched") ~= true and os.clock() - state.crouchTryAt > 2 then
					state.crouchTryAt = os.clock()
					state.crouched = true
					Event:FireServer("Crouch", true)
				elseif wantCrouch then
					state.crouched = true
				elseif not active and state.crouched then
					state.crouched = false
					if LP:GetAttribute("NightCrouched") == true then Event:FireServer("Crouch", false) end
				end
			elseif state.crouched and not active then
				state.crouched = false
				if LP:GetAttribute("NightCrouched") == true then Event:FireServer("Crouch", false) end
			end
		end
	end
end)
task.spawn(function()
	local wasActive = false
	while G.__NightHelperGen == myGen do
		task.wait(0.25)
		if workspace:GetAttribute("NightSearchActive") ~= true then
			cachedEpoch = nil
		end
		local _, rem, _, active = patrolInfo()
		if wasActive and not active then
			sellFailAt = -100
		end
		wasActive = active
		if active and rem ~= nil and rem <= SHELTER_REM and state.loot and not state.patrolSheltering then
			state.patrolShelter = true
		end
	end
end)

local function waitCaughtRecovery()
	if not state.caughtLatch and LP:GetAttribute("NightCaught") ~= true then return true end
	trace("CAUGHT recovery wait")
	releaseSessionPin()
	local t0 = os.clock()
	local lastPos, stable = nil, 0
	while G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 15 do
		local r = root()
		if LP:GetAttribute("NightCaught") ~= true and r then
			if lastPos and (r.Position - lastPos).Magnitude < 0.5 then
				stable += 1
				if stable >= 2 then break end
			else
				stable = 0
			end
			lastPos = r.Position
		else
			stable = 0
			lastPos = nil
		end
		task.wait(0.25)
	end
	state.caughtLatch = false
	trace("CAUGHT recovery done root=%s", tostring(root() ~= nil))
	return root() ~= nil
end
local function scanRound()
	local myEpoch = opEpoch
	setActivity("Looting", 60)
	if onboardingRunning or not root() then idleHeartbeat("Waiting for character", 20) task.wait(1) return end
	state.profileReady = true
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, scan skipped") idleHeartbeat("Prompt service down", 35) task.wait(2) return end
	state.promptServiceDown = false
	while state.ceilingDanger and state.loot and G.__NightHelperGen == myGen do idleHeartbeat("Avoiding ceiling keeper", 30) task.wait(0.25) end
	if not waitCaughtRecovery() then return end
	if not root() then
		waitRoot(30)
	end
	if not root() then return end
	if #state.bag >= 5 then
		if not sellBagFull() then
			if select(4, patrolInfo()) then
				waitShelterTime()
			else
				task.wait(5)
			end
		end
		return
	end
	local prompts = searchPrompts()
	local eligible, nKeyed, nVisited, nCooldown, nDefer, nNoKey, minCooldownLeft = 0, 0, 0, 0, 0, 0, nil
	for _, p in ipairs(prompts) do
		setActivity("Looting", 60)
		if not state.loot or G.__NightHelperGen ~= myGen then return end
		if state.patrolShelter or patrolDue() then
			shelterPatrol()
			if patrolDue() then return end
		end
		local key = promptKey(p)
		if not key then
			nNoKey += 1
		else
			nKeyed += 1
			if state.visited[key] then
				nVisited += 1
			else
				local left = cooldownLeft(key)
				if left > 0 then
					nCooldown += 1
					minCooldownLeft = minCooldownLeft and math.min(minCooldownLeft, left) or left
				else
					local room, _, _, active = patrolInfo()
					if active and roomOf(promptPos(p)) ~= room then
						nDefer += 1
					else
						eligible += 1
						local bagBefore = #state.bag
						if not lootPrompt(p, key) then return end
						if #state.bag > bagBefore or state.visited[key] then state.lootFailStreak = 0 else state.lootFailStreak = (state.lootFailStreak or 0) + 1 end
						if state.lootFailStreak >= 12 then trace("LOOT circuit breaker streak=%d", state.lootFailStreak) state.lootFailStreak = 0 if #state.bag > 0 then sellAndWait() end if state.hop and doHop then doHop(false, true) end return end
						if myEpoch ~= opEpoch or state.caughtLatch then return end
						if #state.bag >= 5 and not sellBagFull() then return end
					end
				end
			end
		end
	end
	if not state.loot or G.__NightHelperGen ~= myGen then return end
	local _, _, _, active = patrolInfo()
	if eligible > 0 then
		state.emptyScans = 0
	elseif not active and workspace:GetAttribute("NightSearchActive") == true and #prompts > 0 then
		if #state.bag > 0 then
			sellAndWait()
		elseif nCooldown > 0 or nDefer > 0 or nNoKey > 0 or nVisited < nKeyed then
			state.emptyScans = 0
			trace("LOOT wait eligible=0 visited=%d/%d cooldown=%d minLeft=%.0f defer=%d noKey=%d", nVisited, nKeyed, nCooldown, minCooldownLeft or 0, nDefer, nNoKey)
			idleHeartbeat("Waiting for loot", (minCooldownLeft or 0) + 15)
			task.wait(1)
			return
		else
			state.emptyScans += 1
			trace("LOOT exhausted eligible=0 scans=%d prompts=%d visited=%d/%d", state.emptyScans, #prompts, nVisited, nKeyed)
			if state.emptyScans >= 3 and state.hop and doHop then
				local untilT = LP:GetAttribute("DuskDecisionUntil")
				if not (type(untilT) == "number" and untilT > workspace:GetServerTimeNow()) then
					state.emptyScans = 0
					trace("LOOT exhausted hop early")
					doHop(false, true)
					return
				end
			end
			idleHeartbeat("Loot exhausted", 20)
			task.wait(1)
			return
		end
	end
	if active then
		if #state.bag >= 5 then
			sellBagFull()
			if select(4, patrolInfo()) then waitShelterTime() end
		else
			waitShelterTime()
		end
	elseif #state.bag > 0 then
		sellAndWait()
	end
end
task.spawn(function()
	while G.__NightHelperGen == myGen do
		task.wait(1)
		if state.loot and not state.busy and workspace:GetAttribute("NightSearchActive") == true then
			state.busy = true
			pcall(scanRound)
			state.busy = false
		end
	end
end)
local function isNight()
	return (Lighting.ClockTime >= 19 or Lighting.ClockTime < 5)
		and workspace:GetAttribute("NightSearchActive") == true
end
local function queueSelf()
	local queue = queue_on_teleport or queueonteleport
	if not queue or type(Q) ~= "string" then return false end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full, replacements = Q:gsub("__QUINE_LITERAL__", function() return lb .. Q .. rb end, 1)
	if replacements ~= 1 or #full <= #Q or not full:find(SELF_PATH, 1, true) then return false end
	if not full:find(lb .. Q .. rb, 1, true) then return false end
	local nl = string.char(10)
	local prefix = "(getgenv and getgenv() or _G).__SmartFarmQueueExpiry = " .. tostring(os.time() + 30) .. nl .. "(getgenv and getgenv() or _G).__SmartFarmResumePlay = " .. tostring(state.play == true) .. nl .. "(getgenv and getgenv() or _G).__SmartFarmResumeHop = " .. tostring(state.hop == true) .. nl
	return pcall(function() queue(prefix .. full) end)
end
local function duskPending()
	local untilT = LP:GetAttribute("DuskDecisionUntil")
	return type(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end
local function doHopInner(manual, allowNight)
	setActivity("Finding night server", 60)
	local function hopAlive()
		if G.__NightHelperGen ~= myGen or stopped then return false end
		if not manual and (not state.hop or duskPending()) then return false end
		if not manual and not allowNight and (isNight() or canLoadCharacter()) then return false end
		return true
	end
	local candidates = {}
	local cursor = nil
	for _ = 1, 3 do
		if not hopAlive() then return end
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Desc&limit=100"
		if cursor then url = url .. "&cursor=" .. Http:UrlEncode(cursor) end
		local ok, body = callTimeout(10, function() return game:HttpGet(url) end)
		if not hopAlive() then return end
		if not ok then break end
		local ok2, data = pcall(function() return Http:JSONDecode(body) end)
		if not ok2 or type(data) ~= "table" then break end
		for _, s in ipairs(data.data or {}) do
			if s.id and s.id ~= game.JobId and not state.recentServers[s.id] and (tonumber(s.playing) or 999) < (tonumber(s.maxPlayers) or 0) then
				table.insert(candidates, s.id)
			end
		end
		cursor = data.nextPageCursor
		if not cursor or #candidates >= 20 then break end
	end
	if #candidates == 0 then
		state.hopFailures += 1
		state.hopBackoffUntil = os.clock() + math.min(300, 15 * 2 ^ math.min(4, state.hopFailures - 1))
		idleHeartbeat("Hop backoff", state.hopBackoffUntil - os.clock() + 15)
		trace("HOP no candidates failures=%d", state.hopFailures)
		return
	end
	local target = candidates[math.random(#candidates)]
	state.recentServers[game.JobId] = true state.recentServers[target] = true
	if not manual and not allowNight and (isNight() or canLoadCharacter()) then trace("HOP abort before queue server suitable clock=%.2f nightActive=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive"))) return end
	if not hopAlive() then return end
	if not queueSelf() then
		state.queueFailures = (state.queueFailures or 0) + 1
		if state.queueFailures >= 3 then
			state.forceLoad = true state.forceLoadUntil = os.clock() + 120
			setActivity("Queue failed, loading character", 30, true)
			if state.play and startOnboarding then task.spawn(startOnboarding) end
		end
		state.hopFailures += 1
		state.hopBackoffUntil = os.clock() + math.min(300, 15 * 2 ^ math.min(4, state.hopFailures - 1))
		idleHeartbeat("Hop backoff", state.hopBackoffUntil - os.clock() + 15)
		trace("HOP queue failed failures=%d hop stays=%s", state.hopFailures, tostring(state.hop))
		return
	end
	if not manual and not allowNight and (isNight() or canLoadCharacter()) then trace("HOP abort before teleport server suitable clock=%.2f nightActive=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive"))) return end
	if not hopAlive() then return end
	restoreView()
	state.hopFailures = 0
	state.queueFailures = 0
	setActivity("Teleporting", 30)
	TS:TeleportToPlaceInstance(game.PlaceId, target, LP)
	task.wait(15)
end
doHop = function(manual, allowNight)
	if state.hopping or stopped then return end
	if not manual and not state.hop then return end
	if not manual and not allowNight and not bootSettled() then trace("HOP hold boot attribute settle") return end
	if not manual and os.clock() < (state.hopBackoffUntil or 0) then return end
	state.hopping = true
	pcall(doHopInner, manual, allowNight)
	state.hopping = false
end
task.spawn(function()
	while G.__NightHelperGen == myGen do
		if state.hop and bootSettled() and not isNight() and not duskPending() then
			if os.clock() < (state.hopBackoffUntil or 0) then idleHeartbeat("Hop backoff", state.hopBackoffUntil - os.clock() + 15) end
			doHop()
		end
		task.wait(bootSettled() and 5 or 0.5)
	end
end)
task.spawn(function()
	local failed = {}
	local phoneFolder = RS:WaitForChild("PhoneSystem", 10)
	local PR = phoneFolder and phoneFolder:WaitForChild("ProgressRequest", 10) or nil
	if not PR or G.__NightHelperGen ~= myGen then return end
	local okPacific, PacificTime = pcall(function() return require(RS:WaitForChild("PersonalInfoSystem", 5):WaitForChild("PacificTime", 5)) end)
	if not okPacific then PacificTime = nil end
	local okOnlineClock, OnlineRewardClock = pcall(function() return require(RS:WaitForChild("PhoneSystem", 5):WaitForChild("OnlineRewardClock", 5)) end)
	if not okOnlineClock then OnlineRewardClock = nil end
	local function claimDay(id)
		local now = workspace:GetServerTimeNow()
		local ok, day = pcall(function()
			if id == "Online" and OnlineRewardClock then return OnlineRewardClock.Day(now) end
			if PacificTime then return PacificTime.Day(now) end
			return math.floor((now - 28800) / 86400)
		end)
		return ok and day or math.floor((now - 28800) / 86400)
	end
	local function canTry(id)
		local f = failed[id]
		if not f then return true end
		if f.day ~= claimDay(id) then failed[id] = nil return true end
		return os.clock() >= f.retryAt
	end
	local function markFailed(id, delay)
		failed[id] = { day = claimDay(id), retryAt = os.clock() + delay }
	end
	local function tryClaim(id)
		if G.__NightHelperGen ~= myGen or not state.play or not canTry(id) then return end
		local ok, res = invokeTimeout(PR, 10, "Claim", id)
		if G.__NightHelperGen ~= myGen then return end
		if ok and type(res) == "table" and res.Success == true then
			failed[id] = nil
		elseif ok and type(res) == "table" and res.PendingClaim then
			markFailed(id, 10)
		elseif not ok then
			markFailed(id, 120)
		else
			markFailed(id, 600)
		end
	end
	while G.__NightHelperGen == myGen and not stopped do
		if state.play then
			pcall(function()
				local ok, data = invokeTimeout(PR, 10, "Get")
				if G.__NightHelperGen ~= myGen or not state.play then return end
				if not ok or type(data) ~= "table" or type(data.Data) ~= "table" or type(data.Data.Tasks) ~= "table" then return end
				local T = data.Data.Tasks
				local completed = type(T.Completed) == "table" and T.Completed or {}
				local claimed = type(T.Claimed) == "table" and T.Claimed or {}
				local now = workspace:GetServerTimeNow()
				local pending = type(data.PendingClaim) == "string" and data.PendingClaim or nil
				if pending and pending ~= "" and not (state.claimPendingSince > 0 and os.clock() - state.claimPendingSince > 180) then
					if state.claimPendingSince == 0 then state.claimPendingSince = os.clock() end
					trace("CLAIM pending=%s", pending)
					tryClaim(pending)
					if os.clock() - state.claimPendingSince > 180 then pending = nil end
				else
					state.claimPendingSince = 0
					for _, id in ipairs({ "NewPlayer", "Haircut", "Tidy", "Clothes", "Class", "Sandbag", "Knockouts" }) do
						local dailyOk = true
						if id == "Class" or id == "Knockouts" then
							local okDay, day = pcall(function() return PacificTime and PacificTime.Day(now) or nil end)
							dailyOk = (not PacificTime) or (okDay and day ~= nil and T.RealDailyDay == day)
						end
						if dailyOk and completed[id] == true and claimed[id] ~= true then tryClaim(id) end
					end
				end
				local onlineRewards = tonumber(T.OnlineRewards)
				local okOnlineDay, onlineDay = pcall(function() return OnlineRewardClock and OnlineRewardClock.Day(now) or nil end)
				if not pending and okOnlineDay and onlineDay ~= nil and T.OnlineDay == onlineDay and onlineRewards and onlineRewards > 0 and T.OnlineClaimed ~= true then tryClaim("Online") end
			end)
			task.wait(60)
		else
			task.wait(5)
		end
	end
end)

table.insert(conns, TS.TeleportInitFailed:Connect(function(player, result, message)
	if player ~= LP or G.__NightHelperGen ~= myGen or not state.hopping then return end
	state.hopFailures = (state.hopFailures or 0) + 1
	state.hopBackoffUntil = os.clock() + math.min(120, 10 * state.hopFailures)
	idleHeartbeat("Teleport failed, retrying", state.hopBackoffUntil - os.clock() + 30)
	trace("WATCHDOG TeleportInitFailed result=%s message=%s failures=%d", tostring(result), tostring(message), state.hopFailures)
end))
task.spawn(function()
	while G.__NightHelperGen == myGen and not stopped do
		task.wait(1)
		if PPS.Enabled == false then
			if not state.promptDownSince or state.promptDownSince == 0 then state.promptDownSince = os.clock() end
			if state.play and state.hop and os.clock() - state.promptDownSince > 60 and doHop then
				state.promptDownSince = os.clock()
				setActivity("Prompt service down, hopping", 45, true)
				trace("WATCHDOG PromptService down >30s bag full, hop")
				task.spawn(function() doHop(true, true) end)
			end
		else
			state.promptDownSince = 0
		end
		if state.session ~= nil and state.sessionOpenedAt > 0 and os.clock() - state.sessionOpenedAt > 26 then
			clearStaleSession("age>45")
			setActivity("Recovering stale session", 20, true)
		end
		if state.forceLoad and (root() or isNight()) then state.forceLoad = false state.forceLoadUntil = 0 end
		local idleUntil = 0
		if not bootSettled() then idleUntil = math.max(idleUntil, bootStart + 20) end
		if (state.hopBackoffUntil or 0) > os.clock() then idleUntil = math.max(idleUntil, state.hopBackoffUntil + 15) end
		if state.hop and not state.hopping and not isNight() and not duskPending() and not canLoadCharacter() then idleUntil = math.max(idleUntil, os.clock() + 30) end
		if state.patrolSheltering or state.ceilingEvacuating or state.ceilingDanger or state.caughtLatch then idleUntil = math.max(idleUntil, os.clock() + 30) end
		if state.promptServiceDown and state.promptDownSince > 0 and os.clock() - state.promptDownSince < 60 then idleUntil = math.max(idleUntil, os.clock() + 30) end
		if #state.bag >= 5 and os.clock() - sellFailAt < 15 then idleUntil = math.max(idleUntil, sellFailAt + 30) end
		if idleUntil > os.clock() then
			activityDeadline = math.max(activityDeadline, idleUntil)
			recoveryLevel = 0
		elseif state.play and os.clock() > activityDeadline then
			local threadAlive = state.busy or state.selling or state.hopping or onboardingRunning or state.patrolSheltering or state.ceilingEvacuating
			recoveryLevel += 1
			trace("WATCHDOG activity deadline level=%d text=%s busy=%s selling=%s hopping=%s session=%s", recoveryLevel, tostring(state.activityText), tostring(state.busy), tostring(state.selling), tostring(state.hopping), tostring(state.session))
			if recoveryLevel == 1 then
				if state.session ~= nil and state.sessionOpenedAt > 0 and os.clock() - state.sessionOpenedAt > 26 then clearStaleSession("watchdog") end
				setActivity("Recovering, retrying", 20, true)
			elseif recoveryLevel == 2 then
				if threadAlive then
					setActivity("Waiting for active task", 30, true)
				else
					if state.session ~= nil and state.sessionOpenedAt > 0 and os.clock() - state.sessionOpenedAt > 26 then clearStaleSession("watchdog2") end
					setActivity("Recovering, hopping", 45, true)
					if state.hop and state.play and not duskPending() and doHop then task.spawn(function() doHop(false, true) end) end
				end
			else
				local c = LP.Character
				if threadAlive then
					opEpoch += 1 clearStaleSession("watchdog epoch") state.busy = false state.selling = false state.hopping = false restoreView() setActivity("Recovering, epoch reset", 20, true) recoveryLevel = 0
				elseif (c and c:FindFirstChild("HumanoidRootPart")) then
					setActivity("Waiting for active task", 30, true)
					recoveryLevel = 2
				else
					state.forceLoad = true state.forceLoadUntil = os.clock() + 120
					setActivity("Fallback loading character", 30, true)
					if state.play and startOnboarding then task.spawn(startOnboarding) end
					recoveryLevel = 0
				end
			end
		end
	end
end)
Event:FireServer("Sync")
]=====]
task.spawn(function()
	if not writefile then return end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full = Q:gsub("__QUINE_LITERAL__", function() return lb .. Q .. rb end, 1)
	pcall(function()
		if makefolder then
			makefolder("SAKIZU")
			makefolder("SAKIZU/SchoolCombat")
		end
		writefile(SELF_PATH, full)
	end)
end)
local conns = {}
local cleanups = {}
local alive = true
local stopped = false
local Event = nil
local doHop = nil
local startOnboarding = nil
local stopFarm = nil
local standIfSafe = nil
local origCameraMode = LP.CameraMode == Enum.CameraMode.LockFirstPerson and Enum.CameraMode.Classic or LP.CameraMode
local cameraFollowTarget = nil
local cameraFollowConn = nil
local promptOrig = {}
local function forcePrompt(p)
	if not p then return end
	if not promptOrig[p] then
		promptOrig[p] = { enabled = p.Enabled, los = p.RequiresLineOfSight }
	end
	p.Enabled = true
	p.RequiresLineOfSight = false
end
local function restorePrompt(p)
	local orig = p and promptOrig[p]
	if not orig then return end
	promptOrig[p] = nil
	pcall(function()
		p.Enabled = orig.enabled
		p.RequiresLineOfSight = orig.los
	end)
end
local function restoreView()
	cameraFollowTarget = nil
	if cameraFollowConn then cameraFollowConn:Disconnect() cameraFollowConn = nil end
	pcall(function() LP.CameraMode = origCameraMode end)
	local cam = workspace.CurrentCamera
	if cam then
		pcall(function() cam.CameraType = Enum.CameraType.Custom end)
	end
end
local function restoreAll()
	for p in pairs(promptOrig) do restorePrompt(p) end
	restoreView()
end
local function root()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid()
	local c = LP.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function updateCameraFollow()
	if not cameraFollowTarget or G.__NightHelperGen ~= myGen or stopped or not state.play then return end
	local r = root()
	local cam = workspace.CurrentCamera
	if not r or not cam then return end
	local facing = cameraFollowTarget - r.Position
	facing = Vector3.new(facing.X, 0, facing.Z)
	if facing.Magnitude < 0.1 then
		facing = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	end
	if facing.Magnitude < 0.1 then facing = Vector3.new(0, 0, 1) end
	facing = facing.Unit
	LP.CameraMode = Enum.CameraMode.Classic
	cam.CameraType = Enum.CameraType.Scriptable
	local hum = humanoid()
	if hum then cam.CameraSubject = hum end
	local camPos = r.Position - facing * 9 + Vector3.new(0, 3.5, 0)
	local lookPos = (r.Position + cameraFollowTarget) / 2 + Vector3.new(0, 0.5, 0)
	cam.CFrame = CFrame.lookAt(camPos, lookPos)
end
local function startCameraFollow(target)
	if typeof(target) ~= "Vector3" then return end
	cameraFollowTarget = target
	pcall(updateCameraFollow)
	if not cameraFollowConn then
		cameraFollowConn = RunService.RenderStepped:Connect(function()
			pcall(updateCameraFollow)
		end)
	end
end
local function pinRoot(r)
	if not r then return end
	r.Anchored = true
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	local hum = humanoid()
	if hum then hum.PlatformStand = true end
end
local function unpinRoot(r, wasAnchored, wasPlatform)
	local hum = humanoid()
	if hum then hum.PlatformStand = wasPlatform == true end
	if r and r.Parent then r.Anchored = wasAnchored == true end
end
local sessionPin = nil
local function releaseSessionPin()
	if not sessionPin then return end
	local pin = sessionPin
	sessionPin = nil
	unpinRoot(pin.r, pin.wasAnchored, pin.wasPlatform)
	local cur = root()
	if cur and cur ~= pin.r then
		unpinRoot(cur, pin.wasAnchored, pin.wasPlatform)
	end
end
local function abortSession(premature)
	if state.session ~= nil then
		local sid = state.session
		state.session = nil state.kind = nil state.sessionKey = nil
		if premature then state.sessionClosedPremature = true end
		pcall(function() Event:FireServer("Close", sid) end)
	end
	releaseSessionPin()
end
local function disconnectAll()
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	for _, f in ipairs(cleanups) do pcall(f) end
	table.clear(cleanups)
end
local function patrolActiveNow()
	local sweepEnd = LP:GetAttribute("WindowSweepEnd")
	return workspace:GetAttribute("PatrolRoom") ~= nil
		and type(sweepEnd) == "number" and sweepEnd - workspace:GetServerTimeNow() > 0
end
local UIS = game:GetService("UserInputService")
local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_SCHOOL"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local guiParent = (gethui and gethui()) or LP:WaitForChild("PlayerGui", 10)
if not guiParent then return end
for _, old in ipairs(guiParent:GetChildren()) do if old.Name == "SAKIZU_SCHOOL" then old:Destroy() end end
gui.Parent = guiParent
stopFarm = function(saveFirst, destroyGui)
	if stopped then return end
	stopped = true
	alive = false
	if saveFirst then saveCfg() end
	state.play = false state.loot = false state.sell = false state.crouch = false state.stay = false state.hop = false
	if G.__NightHelperGen == myGen then G.__NightHelperGen = G.__NightHelperGen + 1 end
	if G.__NightHelperCleanup then G.__NightHelperCleanup = nil end
	releaseSessionPin()
	restoreAll()
	if (state.crouched or LP:GetAttribute("NightCrouched") == true) and not patrolActiveNow() then
		state.crouched = false
		if Event then pcall(function() Event:FireServer("Crouch", false) end) end
	end
	disconnectAll()
	if destroyGui then pcall(function() gui:Destroy() end) end
end
G.__NightHelperCleanup = function() stopFarm(true, true) end
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local UI = {}
local function uiBase(class, parent, x, y, w, h, defaults, p)
	local o = Instance.new(class)
	if w then o.Size = UDim2.fromOffset(w, h) end
	if x then o.Position = UDim2.fromOffset(x, y) end
	for k, v in pairs(defaults) do o[k] = v end
	for k, v in pairs(p or {}) do o[k] = v end
	o.Parent = parent
	return o
end
function UI.new(class, parent, p) return uiBase(class, parent, nil, nil, nil, nil, {}, p) end
function UI.frame(parent, x, y, w, h, p)
	return uiBase("Frame", parent, x, y, w, h, { BorderSizePixel = 0 }, p)
end
function UI.label(parent, text, x, y, w, h, p)
	return uiBase("TextLabel", parent, x, y, w, h,
		{ BackgroundTransparency = 1, Text = text, Font = PX, TextSize = 12, TextColor3 = WHITE }, p)
end
function UI.button(parent, x, y, w, h, p)
	return uiBase("TextButton", parent, x, y, w, h,
		{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1, Text = "",
			Font = PX, TextSize = 12, TextColor3 = WHITE, AutoButtonColor = false }, p)
end
function UI.separator(parent, y)
	return UI.frame(parent, 10, y, 260, 1,
		{ Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = LINE })
end
function UI.checkbox(parent, x, y, on)
	local box = UI.frame(parent, x, y, 18, 18,
		{ BackgroundColor3 = on and WHITE or DARK, BorderColor3 = Color3.fromRGB(120, 120, 120), BorderSizePixel = 2 })
	local inner = UI.frame(box, 5, 5, 8, 8,
		{ BackgroundColor3 = Color3.fromRGB(10, 10, 10), Visible = on })
	return box, inner
end
function UI.toggle(parent, text, y, initial, opts)
	opts = opts or {}
	local on = initial == true
	local row = UI.button(parent, 10, y, 260, 24, {
		Size = opts.scaleWidth and UDim2.new(1, -20, 0, 24) or nil,
		BackgroundColor3 = ROWHL, BackgroundTransparency = on and 0 or 1, BorderSizePixel = 0 })
	local accent = UI.frame(row, 0, 0, 3, 24, { BackgroundColor3 = WHITE, Visible = on })
	local box, inner = UI.checkbox(row, 8, 3, on)
	local lbl = UI.label(row, text, 34, 0, 150, 24, {
		Size = opts.scaleWidth and UDim2.new(1, -90, 1, 0) or nil,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = (opts.dimLabel and not on) and GREY or WHITE })
	local stateLabel = UI.label(row, on and "ON" or "OFF", 210, 0, 40, 24, {
		Position = opts.scaleWidth and UDim2.new(1, -50, 0, 0) or nil,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120) })
	local function set(v)
		on = v == true
		if opts.onSet then opts.onSet(on) end
		accent.Visible = on
		inner.Visible = on
		row.BackgroundTransparency = on and 0 or 1
		box.BackgroundColor3 = on and WHITE or DARK
		if opts.dimLabel then lbl.TextColor3 = on and WHITE or GREY end
		stateLabel.Text = on and "ON" or "OFF"
		stateLabel.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
	end
	row.Activated:Connect(function()
		set(not on)
		if opts.onChange then opts.onChange(on) end
	end)
	return set, row
end
function UI.footer(rootFrame, isAlive)
	local sep = UI.frame(rootFrame, nil, nil, nil, 1, {
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -32),
		BackgroundColor3 = WHITE })
	local grad = UI.new("UIGradient", sep, {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = Vector2.new(-1, 0) })
	local tween = game:GetService("TweenService"):Create(grad,
		TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Offset = Vector2.new(1, 0) })
	tween:Play()
	local footer = UI.label(rootFrame, "rscripts.net/@sakizu", nil, nil, nil, 18, {
		Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -24),
		Font = Enum.Font.Code, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = WHITE })
	task.spawn(function()
		local target = "rscripts.net/@sakizu"
		local chars = "!<>-_\\/[]{}=+*^?#01"
		while isAlive() do
			for step = 0, #target * 2 do
				if not isAlive() then return end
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
			while isAlive() and os.clock() < holdUntil do task.wait(0.1) end
		end
	end)
	return function() tween:Cancel() end
end
local rootW = 240
local rootH = 218
local curH = rootH
local rootFrame = UI.frame(gui, 20, 90, rootW, rootH,
	{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true })
local rootScale = UI.new("UIScale", rootFrame)
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(math.min((vp.X - 16) / rootW, (vp.Y - 16) / rootH), 0.5, 1)
		local maxX = math.max(0, vp.X - rootW * rootScale.Scale)
		local maxY = math.max(0, vp.Y - curH * rootScale.Scale)
		rootFrame.Position = UDim2.fromOffset(
			math.clamp(rootFrame.Position.X.Offset, 0, maxX),
			math.clamp(rootFrame.Position.Y.Offset, 0, maxY))
	end
end
UI.frame(rootFrame, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
local header = UI.frame(rootFrame, 0, 2, nil, 30,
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
	{ Name = "FloatIcon", BorderSizePixel = 2, Text = "S", TextSize = 20, Visible = false })
UI.frame(iconBtn, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
closeBtn.Activated:Connect(function() stopFarm(true, true) end)
minBtn.Activated:Connect(function()
	iconBtn.Position = rootFrame.Position
	rootFrame.Visible = false
	iconBtn.Visible = true
end)
local iconDownPos = nil
iconBtn.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		iconDownPos = iconBtn.AbsolutePosition
	end
end)
iconBtn.Activated:Connect(function()
	local moved = iconDownPos and (iconBtn.AbsolutePosition - iconDownPos).Magnitude or 0
	iconDownPos = nil
	if moved < 8 then
		rootFrame.Position = iconBtn.Position
		iconBtn.Visible = false
		rootFrame.Visible = true
		fitScale()
	end
end)
gui.Destroying:Connect(function() stopFarm(true, false) end)
local function makeDraggable(handle, target)
	local active, dragStart, frameStart = nil, nil, nil
	handle.InputBegan:Connect(function(inp)
		if active then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		if handle == header then
			local relX = inp.Position.X - header.AbsolutePosition.X
			if relX >= header.AbsoluteSize.X - 62 * rootScale.Scale then return end
		end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
	end)
	table.insert(conns, UIS.InputChanged:Connect(function(inp)
		if not active then return end
		local sameTouch = inp == active
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1 and inp.UserInputType == Enum.UserInputType.MouseMovement
		if not sameTouch and not mouseMove then return end
		local d = inp.Position - dragStart
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(inp)
		if inp == active then active = nil end
	end))
end
makeDraggable(header, rootFrame)
makeDraggable(iconBtn, iconBtn)
UI.toggle(rootFrame, "AUTO FARM", 42, state.play, { scaleWidth = true, onChange = function(v)
	state.play = v state.loot = v state.sell = v state.crouch = v state.stay = v
	saveCfg()
	if v and startOnboarding then task.spawn(startOnboarding) end
	if not v then
		releaseSessionPin()
		restoreAll()
		if standIfSafe then task.spawn(standIfSafe) end
	end
end })
UI.separator(rootFrame, 74)
local slotNames = { [0] = "Auto Detect", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Slot 5" }
local slotBtn = UI.button(rootFrame, 10, 82, 260, 30,
	{ Size = UDim2.new(1, -20, 0, 30) })
local slotText = UI.label(slotBtn, "", 8, 0, nil, 30,
	{ Size = UDim2.new(1, -40, 0, 30), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, Active = false })
local slotArrowBox = UI.frame(slotBtn, nil, 0, 28, 30,
	{ Position = UDim2.new(1, -28, 0, 0), Size = UDim2.new(0, 28, 0, 30), BackgroundColor3 = ROWHL, BorderColor3 = LINE, BorderSizePixel = 1, Active = false })
local slotArrow = UI.label(slotArrowBox, "v", 0, 0, 28, 30,
	{ Size = UDim2.new(0, 28, 0, 30), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Active = false })
local function slotBtnText()
	slotText.Text = "Character Slot: " .. slotNames[state.slot]
end
slotBtnText()
local _, hopRow = UI.toggle(rootFrame, "AUTO SERVER HOP", 120, state.hop, { scaleWidth = true, onChange = function(v)
	state.hop = v saveCfg()
	if not v and state.play and startOnboarding then task.spawn(startOnboarding) end
	if v and doHop and not canLoadCharacter() then task.spawn(function() doHop() end) end
end })
local hopBtn = UI.button(rootFrame, 10, 152, 260, 24,
	{ Size = UDim2.new(1, -20, 0, 24), Text = "HOP NOW" })
hopBtn.Activated:Connect(function()
	if state.hopping or stopped or not doHop then return end
	task.spawn(function() doHop(true) end)
end)
local slotList = UI.frame(rootFrame, 10, 114, 260, 180,
	{ Size = UDim2.new(1, -20, 0, 180), BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1, Visible = false, ZIndex = 10 })
local slotOpts = {}
local slotOpen = false
local function setSlotOpen(open)
	slotOpen = open
	slotList.Visible = open
	slotArrow.Text = open and "^" or "v"
	curH = open and rootH + 182 or rootH
	rootFrame.Size = UDim2.fromOffset(rootW, curH)
	hopRow.Position = UDim2.fromOffset(10, open and 302 or 120)
	hopBtn.Position = UDim2.fromOffset(10, open and 334 or 152)
	fitScale()
end
for i = 0, 5 do
	local opt = UI.button(slotList, 0, i * 30, 260, 30,
		{ Size = UDim2.new(1, 0, 0, 30), BorderSizePixel = 0, Text = slotNames[i], TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11 })
	slotOpts[i] = opt
	local optPad = UI.new("UIPadding", opt)
	optPad.PaddingLeft = UDim.new(0, 8)
	opt.Activated:Connect(function()
		state.slot = i
		slotBtnText()
		saveCfg()
		setSlotOpen(false)
		if state.play and startOnboarding then task.spawn(startOnboarding) end
	end)
end
slotBtn.Activated:Connect(function()
	if stopped then return end
	if not slotOpen then
		for i = 0, 5 do slotOpts[i].BackgroundColor3 = i == state.slot and WHITE or DARK slotOpts[i].TextColor3 = i == state.slot and Color3.fromRGB(10, 10, 10) or GREY end
	end
	setSlotOpen(not slotOpen)
end)
table.insert(cleanups, UI.footer(rootFrame, function() return alive and G.__NightHelperGen == myGen end))
table.insert(conns, UIS.InputBegan:Connect(function(inp, processed)
	if processed then return end
	if inp.KeyCode == Enum.KeyCode.RightShift then
		if rootFrame.Visible then
			iconBtn.Position = rootFrame.Position
			rootFrame.Visible = false
			iconBtn.Visible = true
		else
			rootFrame.Position = iconBtn.Position
			iconBtn.Visible = false
			rootFrame.Visible = true
			fitScale()
		end
	end
end))
fitScale()
table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))

local nightFolder = RS:WaitForChild("NightSearch", 10)
Event = nightFolder and nightFolder:WaitForChild("Event", 10) or nil
local okArea, SchoolArea = pcall(function()
	local m = nightFolder and nightFolder:WaitForChild("SchoolArea", 5)
	if not m then return nil end
	return require(m)
end)
if not okArea then SchoolArea = nil end
if not Event then
	state.play = false state.loot = false state.sell = false state.crouch = false state.stay = false state.hop = false
	if G.__NightHelperGen == myGen then
		stopped = true
		alive = false
		G.__NightHelperGen = G.__NightHelperGen + 1
		G.__NightHelperCleanup = nil
		releaseSessionPin()
		restoreAll()
		disconnectAll()
		gui:Destroy()
	end
	return
end
local onboardingRunning = false
startOnboarding = function()
	if onboardingRunning or stopped or G.__NightHelperGen ~= myGen or not state.play then return end
	if not canLoadCharacter() then
		trace("TITLE hold character load clock=%.2f nightActive=%s hop=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive")), tostring(state.hop))
		return
	end
	onboardingRunning = true
	setActivity("Loading character", 45)
	pcall(function()
	local function hasRoot()
		local c = LP.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end
	local triedSelect = {}
	local selectExhausted = false
	for _ = 1, 6 do
		if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
		if hasRoot() then state.profileReady = true return end
		pcall(function()
			local folder = RS:WaitForChild("CharacterOnboarding", 5)
			if not folder then return end
			local slotReq = folder:WaitForChild("AppearanceSlotRequest", 5)
			local playReq = folder:WaitForChild("RequestPlay", 5)
			if not slotReq or not playReq then return end
			local _, stateRes = invokeTimeout(slotReq, 10, "State", nil)
			if type(stateRes) ~= "table" or stateRes.Success ~= true or type(stateRes.Slots) ~= "table" then return end
			local slots = stateRes.Slots
			local function slotHas(idx)
				local s = slots[idx]
				return type(s) == "table" and s.Saved == true and (s.Unlocked == true or idx <= 2)
			end
			local candidates, seen = {}, {}
			local function addCandidate(idx)
				idx = tonumber(idx)
				if idx and idx >= 1 and idx <= 5 and not seen[idx] and slotHas(idx) then
					seen[idx] = true
					table.insert(candidates, idx)
				end
			end
			addCandidate(state.slot)
			addCandidate(stateRes.ActiveSlot)
			for i = 1, 5 do addCandidate(i) end
			if #candidates == 0 then return end
			local chosen = false
			for _, pick in ipairs(candidates) do
				if triedSelect[pick] then continue end
				if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
				triedSelect[pick] = true
				local _, freshRes = invokeTimeout(slotReq, 10, "State", nil)
				if type(freshRes) == "table" and freshRes.Success == true and type(freshRes.Slots) == "table" then
					slots = freshRes.Slots
					if not slotHas(pick) then continue end
				end
				if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
				local _, selRes, selTimeout = invokeTimeout(slotReq, 10, "Select", pick)
				if selTimeout then
					for _ = 1, 3 do
						task.wait(1)
						local _, lateRes = invokeTimeout(slotReq, 10, "State", nil)
						if type(lateRes) == "table" and lateRes.Success == true and tonumber(lateRes.ActiveSlot) == pick then selRes = { Success = true } break end
					end
					if type(selRes) ~= "table" or selRes.Success ~= true then return end
				end
				if type(selRes) ~= "table" or selRes.Success ~= true then continue end
				task.wait(0.5)
				if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
				local _, verifyRes = invokeTimeout(slotReq, 10, "State", nil)
				local verifiedActive = type(verifyRes) == "table" and verifyRes.Success == true and tonumber(verifyRes.ActiveSlot) or nil
				if verifiedActive ~= pick then continue end
				chosen = true
				break
			end
			if not chosen then
				local anyUntried = false
				for _, pick in ipairs(candidates) do
					if not triedSelect[pick] then anyUntried = true end
				end
				if not anyUntried then selectExhausted = true end
				return
			end
			if G.__NightHelperGen ~= myGen or not state.play or not canLoadCharacter() then return end
			playReq:FireServer()
		end)
		if hasRoot() then state.profileReady = true return end
		if selectExhausted then return end
		local t0 = os.clock()
		while os.clock() - t0 < 5 and G.__NightHelperGen == myGen and state.play and canLoadCharacter() do
			if hasRoot() then state.profileReady = true return end
			task.wait(0.25)
		end
	end
	end)
	onboardingRunning = false
end
if state.play then task.spawn(startOnboarding) end
task.spawn(function()
	local backoff = 5
	while G.__NightHelperGen == myGen and not stopped do
		task.wait(bootSettled() and backoff or 0.5)
		if G.__NightHelperGen ~= myGen or stopped then return end
		local c = LP.Character
		if state.play and canLoadCharacter() and not onboardingRunning and not (c and c:FindFirstChild("HumanoidRootPart")) then
			trace("TITLE periodic retry backoff=%d", backoff)
			startOnboarding()
			backoff = math.min(60, backoff * 2)
		elseif (c and c:FindFirstChild("HumanoidRootPart")) or not canLoadCharacter() then
			backoff = 5
			if state.play and state.hop and not canLoadCharacter() then idleHeartbeat("Waiting for night server", math.max(15, (state.hopBackoffUntil or 0) - os.clock() + 15)) end
		end
	end
end)
local CONFIG_PATH = "SAKIZU/SchoolCombat/config.json"
local CONFIG = nil
local function cfgVec(v)
	if type(v) ~= "table" then return nil end
	local x, y, z = tonumber(v.x), tonumber(v.y), tonumber(v.z)
	if not x or not y or not z then return nil end
	local pos = Vector3.new(x, y, z)
	if pos.Y <= -100 or pos.Magnitude >= 10000 then return nil end
	return pos
end
local function loadConfig()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if not isfile(CONFIG_PATH) then return nil end
		return Http:JSONDecode(readfile(CONFIG_PATH))
	end)
	if not ok or type(data) ~= "table" then return end
	if tonumber(data.placeId) ~= game.PlaceId then return end
	if type(data.rooms) ~= "table" and type(data.clerks) ~= "table" and type(data.schoolArea) ~= "table" then return end
	CONFIG = data
end
loadConfig()
local function cfgShelter(room)
	if type(room) ~= "string" or not room:match("^[BC][12]$") then return nil end
	if not SchoolArea then return nil end
	local r = CONFIG and type(CONFIG.rooms) == "table" and CONFIG.rooms[room] or nil
	local pos = r and cfgVec(r.shelterCenter) or nil
	if not pos then return nil end
	local ok, chk = pcall(function() return SchoolArea.room(pos) end)
	if not ok or chk ~= room then return nil end
	return pos
end
local function cfgClerk()
	local c = CONFIG and type(CONFIG.clerks) == "table" and CONFIG.clerks[1] or nil
	if type(c) ~= "table" then return nil, nil end
	local range = tonumber(c.counterRange)
	if range and (range <= 0 or range > 40) then range = nil end
	return cfgVec(c.counterPosition), range
end
local function saneSweep(v)
	v = tonumber(v)
	if v and v >= 5 and v <= 30 then return v end
	return nil
end
local function cfgSweep()
	local sa = CONFIG and type(CONFIG.schoolArea) == "table" and CONFIG.schoolArea or nil
	return saneSweep(sa and sa.Sweep)
end
local function areaSweep()
	return cfgSweep() or saneSweep(SchoolArea and SchoolArea.Sweep) or 15
end
local function waitRoot(secs)
	local t0 = os.clock()
	while not root() and os.clock() - t0 < secs and G.__NightHelperGen == myGen do task.wait(0.25) end
	return root()
end
local function settleTeleport(r, cf, keepPlatform)
	if not r then return end
	releaseSessionPin()
	local wasAnchored = r.Anchored
	local hum0 = humanoid() local wasPlatform = hum0 and hum0.PlatformStand or false
	pinRoot(r)
	r.CFrame = cf
	r.AssemblyLinearVelocity = Vector3.zero r.AssemblyAngularVelocity = Vector3.zero
	task.wait(0.3)
	r.AssemblyLinearVelocity = Vector3.zero r.AssemblyAngularVelocity = Vector3.zero
	if not keepPlatform then
		unpinRoot(r, wasAnchored, wasPlatform)
	end
end
local VISITED_PATH = "SAKIZU/smartfarm-visited.json"
local cachedEpoch = nil
local function nightEpoch()
	if workspace:GetAttribute("NightSearchActive") ~= true then
		cachedEpoch = nil
	elseif cachedEpoch then
		return cachedEpoch
	end
	local t = workspace:GetServerTimeNow()
	if Lighting.ClockTime < 5 then t -= 86400 end
	local epoch = math.floor(t / 86400)
	if workspace:GetAttribute("NightSearchActive") == true then
		cachedEpoch = epoch
	end
	return epoch
end
local function pruneVisited()
	local epoch = nightEpoch()
	local keys = {}
	for k in pairs(state.visited) do
		local e = tonumber(tostring(k):match("|(%d+)|"))
		if not e or e < epoch - 1 then
			state.visited[k] = nil
		else
			table.insert(keys, k)
		end
	end
	if #keys > 3000 then
		table.sort(keys, function(a, b)
			return (tonumber(tostring(a):match("|(%d+)|")) or 0) < (tonumber(tostring(b):match("|(%d+)|")) or 0)
		end)
		for i = 1, #keys - 3000 do
			state.visited[keys[i]] = nil
		end
	end
end
local function saveVisited()
	if not writefile then return end
	pruneVisited()
	pcall(function() if makefolder then makefolder("SAKIZU") end end)
	pcall(function() writefile(VISITED_PATH, Http:JSONEncode(state.visited)) end)
end
local function loadVisited()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if not isfile(VISITED_PATH) then return nil end
		return Http:JSONDecode(readfile(VISITED_PATH))
	end)
	if ok and type(data) == "table" then
		state.visited = data
		local before = 0
		for _ in pairs(data) do before += 1 end
		pruneVisited()
		local after = 0
		for _ in pairs(state.visited) do after += 1 end
		if after < before then saveVisited() end
	end
end
loadVisited()
local COOLDOWN_PATH = "SAKIZU/smartfarm-cooldown.json"
local COOLDOWN_SEC = 60
local function saveCooldown()
	if not writefile then return end
	local now = os.time()
	for k, expiry in pairs(state.cooldown) do
		if type(expiry) ~= "number" or expiry <= now then
			state.cooldown[k] = nil
		end
	end
	pcall(function() if makefolder then makefolder("SAKIZU") end end)
	pcall(function() writefile(COOLDOWN_PATH, Http:JSONEncode(state.cooldown)) end)
end
local function loadCooldown()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if not isfile(COOLDOWN_PATH) then return nil end
		return Http:JSONDecode(readfile(COOLDOWN_PATH))
	end)
	if ok and type(data) == "table" then
		local now, pruned = os.time(), false
		for k, expiry in pairs(data) do
			if type(expiry) == "number" and expiry > now then
				state.cooldown[k] = math.min(expiry, now + COOLDOWN_SEC)
			else
				pruned = true
			end
		end
		if pruned then saveCooldown() end
	end
end
loadCooldown()
local function cooldownLeft(key)
	local expiry = key and state.cooldown[key]
	if type(expiry) ~= "number" then return 0 end
	local left = expiry - os.time()
	if left <= 0 then state.cooldown[key] = nil saveCooldown() return 0 end
	return left
end
local function promptPos(p)
	local parent = p.Parent
	if parent and parent:IsA("BasePart") then return parent.Position end
	if parent and parent:IsA("Attachment") then return parent.WorldPosition end
	return nil
end
local function promptKey(p)
	local pos = promptPos(p)
	if not pos then return nil end
	return game.JobId .. "|" .. nightEpoch() .. "|" .. math.round(pos.X) .. "," .. math.round(pos.Y) .. "," .. math.round(pos.Z)
end
local function markVisited(key)
	if not key then return end
	if state.cooldown[key] then state.cooldown[key] = nil saveCooldown() end
	if state.visited[key] then return end
	state.visited[key] = true
	saveVisited()
end
local function roomOf(pos)
	if not SchoolArea or not pos then return nil end
	local ok, r = pcall(function() return SchoolArea.room(pos) end)
	return ok and r or nil
end
local function floorOf(pos)
	if not SchoolArea or not pos then return nil end
	local ok, f = pcall(function() return SchoolArea.floor(pos) end)
	return ok and f or nil
end
local function patrolInfo()
	local room = workspace:GetAttribute("PatrolRoom")
	local sweepEnd = LP:GetAttribute("WindowSweepEnd")
	local rem = (type(sweepEnd) == "number") and (sweepEnd - workspace:GetServerTimeNow()) or nil
	local r = root()
	local myRoom = r and roomOf(r.Position) or nil
	local active = room ~= nil and rem ~= nil and rem > 0
	return room, rem, myRoom, active
end
for _, evName in ipairs({ "PromptShown", "PromptHidden", "PromptTriggered" }) do
	table.insert(conns, PPS[evName]:Connect(function(p)
		if G.__NightHelperGen ~= myGen then return end
		local ns = workspace:FindFirstChild("NightSearch")
		if ns and p:IsDescendantOf(ns) and evName == "PromptShown" then
			state.sellShownPrompt = p
		end
	end))
end
table.insert(conns, Event.OnClientEvent:Connect(function(kind, a, b, c)
	if G.__NightHelperGen ~= myGen then return end
	if kind == "Bag" then
		state.bag = a or {}
	elseif kind == "Grid" or kind == "Show" then
		if state.session ~= nil then state.pendingCloseAt = os.clock() end
		state.kind = a state.session = c state.revealed = {} state.takeFired = {} state.bagAtStart = #state.bag state.takeCount = 0 state.completePending = false
		state.sessionComplete = false state.nothingLeft = false state.sessionClosedPremature = false state.sessionOpenedAt = os.clock()
		if a ~= "Sell" then state.sessionKey = state.currentKey end
		if a == "Sell" and state.sell then
			local sid = state.session task.delay(0.25, function() if G.__NightHelperGen == myGen and state.play and state.session == sid then Event:FireServer("Sell", sid, 0) end end)
		end
	elseif kind == "Reveal" and a == state.session then
		state.revealed[b] = c
		if state.loot and #state.bag < 5 then
			state.takeFired[b] = true state.takeCount += 1
			local sid2, slot = state.session, b
			task.delay(0.2, function() if G.__NightHelperGen == myGen and state.loot and state.session == sid2 then Event:FireServer("Take", sid2, slot) end end)
		end
	elseif kind == "Complete" and a == state.session then
		local sid = a
		state.sessionComplete = true
		local untaken = false
		for slot in pairs(state.revealed) do if not state.takeFired[slot] then untaken = true end end
		if not untaken and #state.bag < 5 then
			local key, expect = state.sessionKey or state.currentKey, state.bagAtStart + state.takeCount
			state.completePending = true
			task.spawn(function()
				for _ = 1, 30 do
					if #state.bag >= expect then break end
					task.wait(0.1)
				end
				if G.__NightHelperGen == myGen and #state.bag >= expect then
					markVisited(key)
				elseif G.__NightHelperGen == myGen and key and not state.visited[key] and #state.bag < 5 then
					state.cooldown[key] = os.time() + COOLDOWN_SEC
					saveCooldown()
				end
				state.completePending = false
			end)
		end
		state.sessionKey = nil
		task.delay(0.2, function() if state.session == sid then state.session = nil end end)
	elseif kind == "Sold" or kind == "StoreError" then
		if a == state.session or kind == "StoreError" then state.session = nil state.kind = nil end
	elseif kind == "Notice" then
		if tostring(a):find("Nothing left") then
			state.nothingLeft = true
			markVisited(state.currentKey or state.sessionKey)
			state.sessionKey = nil state.session = nil
		end
	elseif kind == "Close" then
		if a ~= nil then
			if a == state.session then
				if not state.sessionComplete and state.kind ~= "Sell" then state.sessionClosedPremature = true end
				state.session = nil state.kind = nil
			end
		elseif state.session ~= nil then
			if state.pendingCloseAt > 0 and state.sessionOpenedAt >= state.pendingCloseAt and os.clock() - state.sessionOpenedAt < 0.5 then
				state.pendingCloseAt = 0
			else
				if not state.sessionComplete and state.kind ~= "Sell" then state.sessionClosedPremature = true end
				state.session = nil state.kind = nil
			end
		end
	elseif kind == "Caught" or kind == "BeginCatchFade" then
		state.caughtLatch = true
		trace("CAUGHT latch kind=%s", tostring(kind))
		if state.session ~= nil and not state.sessionComplete then state.sessionClosedPremature = true end
		state.session = nil state.kind = nil state.sessionKey = nil
		releaseSessionPin()
	end
end))
local function clerkPos()
	for _, p in ipairs(CS:GetTagged("NightClerkPrompt")) do
		local live = p:GetAttribute("CounterPosition")
		local range = tonumber(p:GetAttribute("CounterRange"))
		if range and (range <= 0 or range > 40) then range = nil end
		if typeof(live) == "Vector3" and live.Y > -100 and live.Magnitude < 10000 then
			return live, p, range
		end
		local cfg, cfgRange = cfgClerk()
		if cfg then return cfg, p, range or cfgRange end
		return live, p, range
	end
	local cfg, cfgRange = cfgClerk()
	if cfg then return cfg, nil, cfgRange end
	return nil, nil, nil
end
local function sanePos(pos)
	return typeof(pos) == "Vector3" and pos.Y > -100 and pos.Magnitude < 10000
end
local function findNpcNear(target)
	local best, bestDist = nil, 40
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") and d.Parent and d.Parent ~= LP.Character then
			local head = d.Parent:FindFirstChild("Head") or d.Parent:FindFirstChild("HumanoidRootPart")
			if head and head:IsA("BasePart") then
				local dist = (head.Position - target).Magnitude
				if dist < bestDist then best, bestDist = head, dist end
			end
		end
	end
	return best
end
local patrolDue
local function goSell()
	if G.__NightHelperGen ~= myGen or not state.play then return end
	releaseSessionPin()
	local pos, prompt, counterRange = clerkPos()
	if not prompt and not sanePos(pos) then return end
	local r = waitRoot(10)
	if not r then return end
	local part = (prompt and prompt.Parent and prompt.Parent:IsA("BasePart")) and prompt.Parent or nil
	local target = part and part.Position or pos
	local stand
	local fixedFacing = false
	if sanePos(pos) then
		stand = pos + Vector3.new(4.6, 1.1, -0.1)
		fixedFacing = true
	elseif part then
		local lv = Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z)
		if lv.Magnitude < 0.1 then lv = Vector3.new(0, 0, 1) end
		stand = part.Position + lv.Unit * 4 + Vector3.new(0, 3, 0)
	else
		return
	end
	if counterRange and sanePos(pos) and (stand - pos).Magnitude > counterRange - 0.3 then
		stand = pos + (stand - pos).Unit * math.max(1, counterRange - 0.8)
	end
	local promptAt = prompt and promptPos(prompt) or nil
	if prompt and promptAt then
		local maxDist = tonumber(prompt.MaxActivationDistance)
		if maxDist and maxDist > 1 and (stand - promptAt).Magnitude > maxDist - 0.3 then
			stand = promptAt + (stand - promptAt).Unit * math.max(1, maxDist - 0.8)
		end
	end
	local npcHead = findNpcNear(target)
	local faceTarget = fixedFacing and (stand + Vector3.new(10, 0, 0)) or (npcHead and npcHead.Position or target)
	local dir = fixedFacing and Vector3.new(1, 0, 0) or (stand - target)
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.5 then dir = part and Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z) or Vector3.new(0, 0, 1) end
	if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
	dir = dir.Unit
	local wasAnchored = r.Anchored
	local hum0 = humanoid() local wasPlatform = hum0 and hum0.PlatformStand or false
	local sessBefore = state.session
	state.sellShownPrompt = nil
	pcall(function()
		if G.__NightHelperGen ~= myGen or not state.play then return end
		LP.CameraMode = Enum.CameraMode.Classic
		if (r.Position - stand).Magnitude > 3 then
			settleTeleport(r, CFrame.lookAt(stand, Vector3.new(faceTarget.X, stand.Y, faceTarget.Z)), true)
		else
			r.CFrame = CFrame.lookAt(r.Position, Vector3.new(faceTarget.X, r.Position.Y, faceTarget.Z))
			pinRoot(r)
		end
		startCameraFollow(faceTarget)
		forcePrompt(prompt)
		local tShow = os.clock()
		while os.clock() - tShow < 2 and G.__NightHelperGen == myGen and state.play do
			if prompt and state.sellShownPrompt == prompt then break end
			local drift = r.Position - stand drift = Vector3.new(drift.X, 0, drift.Z)
			if drift.Magnitude > 3 then
				if G.__NightHelperGen ~= myGen or not state.play then break end
				settleTeleport(r, CFrame.lookAt(stand, Vector3.new(faceTarget.X, stand.Y, faceTarget.Z)), true)
				break
			end
			task.wait(0.05)
		end
		if prompt and prompt:IsA("ProximityPrompt") then
			for attempt = 1, 8 do
				if G.__NightHelperGen ~= myGen or not state.play then break end
				if patrolDue() then break end
				if #state.bag == 0 then break end
				if state.kind == "Sell" and state.session ~= nil and state.session ~= sessBefore then break end
				if (r.Position - stand).Magnitude > 0.5 then
					r.CFrame = CFrame.lookAt(stand, Vector3.new(faceTarget.X, stand.Y, faceTarget.Z))
				end
				r.Anchored = false
				r.AssemblyLinearVelocity = Vector3.zero r.AssemblyAngularVelocity = Vector3.zero
				local humP = humanoid() if humP then humP.PlatformStand = true end
				prompt:InputHoldBegin() task.wait(prompt.HoldDuration + 0.05) prompt:InputHoldEnd()
				pinRoot(r)
				local t0 = os.clock()
				while os.clock() - t0 < 0.4 and G.__NightHelperGen == myGen and state.play do
					if #state.bag == 0 then break end
					if state.kind == "Sell" and state.session ~= nil and state.session ~= sessBefore then break end
					task.wait(0.05)
				end
			end
		end
	end)
	restorePrompt(prompt)
	restoreView()
	unpinRoot(r, wasAnchored, wasPlatform)
end
local sellFailAt = -100
local function sellAndWaitInner()
	for _ = 1, 2 do
		if G.__NightHelperGen ~= myGen or not state.play then return #state.bag == 0 end
		if patrolDue() then return #state.bag == 0 end
		goSell()
		for _ = 1, 120 do
			if #state.bag == 0 then
				task.wait(0.1)
				return true
			end
			if G.__NightHelperGen ~= myGen or not state.play then return false end
			if patrolDue() or state.ceilingDanger then return false end
			if state.kind == "Sell" and state.session ~= nil and os.clock() >= (state.sellRefireAt or 0) then state.sellRefireAt = os.clock() + 3 Event:FireServer("Sell", state.session, 0) end
			task.wait(0.1)
		end
	end
	return #state.bag == 0
end
local function sellAndWait()
	setActivity("Selling", 45)
	if #state.bag == 0 then return true end
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, sell skipped") return false end
	if G.__NightHelperGen ~= myGen or not state.play then return false end
	if state.selling then
		local t0 = os.clock()
		while state.selling and G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 30 do
			task.wait(0.1)
		end
		return #state.bag == 0
	end
	if os.clock() - sellFailAt < 15 then return false end
	state.selling = true
	local ok, result = pcall(sellAndWaitInner)
	state.selling = false
	if not ok or not result then
		if G.__NightHelperGen == myGen and state.play and not patrolDue() then
			sellFailAt = os.clock()
		end
		return #state.bag == 0
	end
	return true
end
local SHELTER_REM = areaSweep() + 4
patrolDue = function()
	local room, rem, myRoom, active = patrolInfo()
	return active and rem ~= nil and rem <= SHELTER_REM, room, rem, myRoom, active
end
local function waitPatrolClear()
	local t0 = os.clock()
	while G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 40 do
		local _, _, _, active = patrolInfo()
		if not active then
			return true
		end
		task.wait(0.5)
	end
	return false
end
local function shelterPos(room)
	if type(room) ~= "string" or not room:match("^[BC][12]$") then return nil end
	local cfg = cfgShelter(room)
	if cfg then return cfg end
	local y = room:sub(1, 1) == "B" and 57.5 or 74.5
	local z = room:sub(2, 2) == "1" and -80 or -130
	return Vector3.new(588, y, z)
end
local function ensureCrouch()
	for _ = 1, 8 do
		if G.__NightHelperGen ~= myGen or not state.loot then return LP:GetAttribute("NightCrouched") == true end
		if LP:GetAttribute("NightCrouched") == true then
			state.crouched = true
			return true
		end
		state.crouched = true
		state.crouchTryAt = os.clock()
		Event:FireServer("Crouch", true)
		task.wait(0.4)
	end
	return LP:GetAttribute("NightCrouched") == true
end
local function ensureStand()
	local _, _, _, active = patrolInfo()
	if active then
		return false
	end
	for _ = 1, 6 do
		if G.__NightHelperGen ~= myGen then return false end
		if LP:GetAttribute("NightCrouched") ~= true then
			state.crouched = false
			return true
		end
		Event:FireServer("Crouch", false)
		task.wait(0.4)
	end
	local stood = LP:GetAttribute("NightCrouched") ~= true
	if stood then state.crouched = false end
	return stood
end
standIfSafe = ensureStand
local function crouchAtShelter(pos, room)
	for attempt = 1, 3 do
		if ensureCrouch() then return true end
		if G.__NightHelperGen ~= myGen or not state.play then return false end
		if pos and attempt < 3 then
			local r = root() or waitRoot(3)
			if r then
				local retryPos = pos + Vector3.new(0, attempt, 0)
				settleTeleport(r, CFrame.lookAt(retryPos, retryPos + Vector3.new(-1, 0, 0)))
				task.wait(0.2)
			end
		else
			task.wait(0.5)
		end
	end
	return LP:GetAttribute("NightCrouched") == true
end
local function atClerkFloorNil()
	local r = root()
	if not r or floorOf(r.Position) ~= nil then return false end
	local pos = clerkPos()
	if sanePos(pos) then
		local stand = pos + Vector3.new(4.6, 1.1, -0.1)
		return (r.Position - stand).Magnitude <= 10
	end
	return true
end
local function shelterPatrolInner()
	local _, rem0, _, active0 = patrolInfo()
	if not active0 then
		return true
	end
	abortSession(false)
	local sweep = areaSweep()
	if rem0 ~= nil and rem0 <= sweep and atClerkFloorNil() then
		local cleared = waitPatrolClear()
		if cleared then
			ensureStand()
			if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then sellAndWait() end
		end
		return cleared and #state.bag < 5
	end
	if #state.bag >= 5 and rem0 ~= nil and rem0 > SHELTER_REM + 5 and G.__NightHelperGen == myGen and state.play then
		sellAndWait()
		local _, _, _, active1 = patrolInfo()
		if not active1 then return true end
	end
	local room = patrolInfo()
	local pos = shelterPos(room)
	if not pos then
		if not crouchAtShelter(nil, room) then local rr=root() if rr then settleTeleport(rr, CFrame.lookAt(Vector3.new(583.7,39.4,-189.4), Vector3.new(593.7,39.4,-189.4))) end end
		local cleared = waitPatrolClear()
		if cleared then
			ensureStand()
			if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then sellAndWait() end
		end
		return cleared and #state.bag < 5
	end
	local r = root() or waitRoot(5)
	if r then
		if G.__NightHelperGen ~= myGen or not state.play then return false end
		settleTeleport(r, CFrame.lookAt(pos, pos + Vector3.new(-1, 0, 0)))
		startCameraFollow(pos + Vector3.new(-10, 0, 0))
		task.wait(0.2)
		local _, _, myRoom2 = patrolInfo()
		if myRoom2 ~= room then
			local r2 = root()
			if r2 then
				if G.__NightHelperGen ~= myGen or not state.play then return false end
				settleTeleport(r2, CFrame.lookAt(pos + Vector3.new(0, 2, 0), pos + Vector3.new(-1, 2, 0)))
				task.wait(0.2)
			end
		end
	end
	if not crouchAtShelter(pos, room) then local rr=root() if rr then settleTeleport(rr, CFrame.lookAt(Vector3.new(583.7,39.4,-189.4), Vector3.new(593.7,39.4,-189.4))) end end
	local cleared = waitPatrolClear()
	if cleared then
		ensureStand()
		if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then
			sellAndWait()
		end
	end
	restoreView()
	return cleared and #state.bag < 5
end
local function shelterPatrol()
	setActivity("Sheltering from patrol", 45)
	if state.patrolSheltering then return false end
	state.patrolSheltering = true
	state.patrolShelter = false
	local ok, result = pcall(shelterPatrolInner)
	state.patrolSheltering = false
	state.patrolShelter = false
	restoreView()
	if not ok then return false end
	return result
end
local function waitShelterTime()
	local waitT0 = os.clock()
	while G.__NightHelperGen == myGen and state.play do
		if os.clock() - waitT0 > 45 then trace("WATCHDOG patrol wait timeout, proceeding") setActivity("Patrol wait timeout", 20, true) return true end
		local due, _, _, _, active = patrolDue()
		if not active then return true end
		if due or state.patrolShelter then return shelterPatrol() end
		task.wait(0.5)
	end
	return false
end
local function sellBagFull()
	if #state.bag < 5 then return true end
	if G.__NightHelperGen ~= myGen or not state.play then return false end
	local _, rem, _, active = patrolInfo()
	if (not active or (rem ~= nil and rem > SHELTER_REM + 5)) and not state.patrolShelter then
		if not sellAndWait() then return false end
		if state.patrolShelter or patrolDue() then
			return shelterPatrol()
		end
		return true
	end
	if active and rem ~= nil and rem > SHELTER_REM then
		if not waitShelterTime() then return false end
	else
		if not shelterPatrol() then return false end
	end
	if #state.bag >= 5 then
		if G.__NightHelperGen ~= myGen or not state.play then return false end
		return sellAndWait()
	end
	return true
end

local okCeil, CeilingPattern = pcall(function()
	local m = nightFolder and nightFolder:WaitForChild("CeilingPattern", 5)
	if not m then return nil end
	return require(m)
end)
if not okCeil then CeilingPattern = nil end
local function ceilingState()
	if workspace:GetAttribute("NightSearchActive") ~= true then return nil end
	if workspace:GetAttribute("PatrolRoom") ~= nil then return nil end
	local raw = workspace:GetAttribute("CeilingWatch")
	if type(raw) ~= "string" or raw == "" then return nil end
	local ok, data = pcall(function() return Http:JSONDecode(raw) end)
	if not ok or type(data) ~= "table" then return nil end
	return data
end
local function ceilingDangerNow()
	local data = ceilingState()
	if not data then return false, nil end
	if data.victim ~= nil and tonumber(data.victim) == LP.UserId then return true, data end
	if data.drop ~= nil then return false, data end
	if not CeilingPattern or type(CeilingPattern.Sites) ~= "table" then return false, data end
	local site = CeilingPattern.Sites[tonumber(data.site) or 0]
	local r = root()
	if not site or not r or type(data.born) ~= "number" then return false, data end
	if floorOf(r.Position) == nil or floorOf(r.Position) ~= site.floor then return false, data end
	local age = workspace:GetServerTimeNow() - data.born
	if age < 0 then age = 0 end
	for _, ahead in ipairs({ 0, 0.5, 1.0 }) do
		local ok, startPos, footPos = pcall(function() return CeilingPattern.beam(site, age + ahead) end)
		if ok and typeof(startPos) == "Vector3" and typeof(footPos) == "Vector3" then
			local radius = CeilingPattern.radius((footPos - startPos).Magnitude) + 3
			local d = r.Position - footPos
			d = Vector3.new(d.X, 0, d.Z)
			if d.Magnitude <= radius then return true, data end
		end
	end
	return false, data
end
local function ceilingEvacuate(data)
	if state.ceilingEvacuating then return end
	state.ceilingEvacuating = true
	state.ceilingDanger = true
	trace("CEILING danger site=%s born=%s victim=%s drop=%s", tostring(data and data.site), tostring(data and data.born), tostring(data and data.victim), tostring(data and data.drop))
	local born = data and data.born
	pcall(function()
		abortSession(false)
		releaseSessionPin()
		local r = root()
		if r and floorOf(r.Position) ~= nil then
			local pos = clerkPos()
			if true then
				local stand = (sanePos(pos) and pos + Vector3.new(4.6, 1.1, -0.1)) or Vector3.new(583.7, 39.4, -189.4)
				settleTeleport(r, CFrame.lookAt(stand, stand + Vector3.new(10, 0, 0)))
				startCameraFollow(stand + Vector3.new(10, 0, 0))
				trace("CEILING evacuate clerk stand")
			end
		end
		local t0 = os.clock()
		while G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 15 do
			local cur = ceilingState()
			if not cur or cur.born ~= born then break end
			local danger = ceilingDangerNow()
			local rr = root()
			if not danger and rr and floorOf(rr.Position) == nil then break end
			task.wait(0.25)
		end
	end)
	state.ceilingDanger = false
	state.ceilingEvacuating = false
	restoreView()
	trace("CEILING clear bag=%d", #state.bag)
	if #state.bag >= 5 and G.__NightHelperGen == myGen and state.play then sellAndWait() end
end
task.spawn(function()
	while G.__NightHelperGen == myGen and not stopped do
		task.wait(0.1)
		if state.play and state.loot and not state.patrolSheltering and not state.ceilingEvacuating then
			local danger, data = ceilingDangerNow()
			if danger then ceilingEvacuate(data) end
		end
	end
end)
local function searchPrompts()
	local out = {}
	local ns = workspace:FindFirstChild("NightSearch")
	if ns then
		for _, d in ipairs(ns:GetDescendants()) do
			if d:IsA("ProximityPrompt") and not CS:HasTag(d, "NightClerkPrompt") then table.insert(out, d) end
		end
	end
	return out
end
local function sessionOpened(sessBefore)
	return state.session ~= nil and state.session ~= sessBefore and state.kind ~= "Sell"
end
local function waitSession(sessBefore, secs)
	if state.nothingLeft then return false end
	for _ = 1, math.floor(secs * 20) do
		task.wait(0.05)
		if G.__NightHelperGen ~= myGen or not state.loot then return false end
		if state.nothingLeft then return false end
		if sessionOpened(sessBefore) then return true end
	end
	return sessionOpened(sessBefore)
end
local function pressPrompt(p, sessBefore)
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, press skipped") return false end
	if state.ceilingDanger then return false end
	if state.nothingLeft then return false end
	releaseSessionPin()
	local r = root()
	local wasAnchored = r and r.Anchored
	local hum0 = humanoid() local wasPlatform = hum0 and hum0.PlatformStand or false
	if r then pinRoot(r) end
	local ok = false
	pcall(function()
		if p.ActionText ~= "Search" and fireproximityprompt then
			pcall(function() fireproximityprompt(p) end)
			if waitSession(sessBefore, 0.8) then ok = true return end
			if state.nothingLeft then return end
		end
		pinRoot(r)
		pcall(function() p:InputHoldBegin() task.wait(p.HoldDuration + 0.05) p:InputHoldEnd() end)
		ok = waitSession(sessBefore, 0.8)
	end)
	if not ok and sessionOpened(sessBefore) then ok = true end
	if ok and r then
		pinRoot(r)
		sessionPin = { r = r, wasAnchored = wasAnchored, wasPlatform = wasPlatform }
	else
		unpinRoot(r, wasAnchored, wasPlatform)
	end
	return ok
end
local function tryOpen(p, setup)
	local sessBefore = state.session
	local ok = false
	pcall(function()
		if setup then setup() end
		if G.__NightHelperGen ~= myGen or not state.loot then return end
		ok = pressPrompt(p, sessBefore)
	end)
	if not ok then restoreView() end
	return ok
end
local function openPrompt(p)
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, open skipped") return false end
	if state.ceilingDanger then return false end
	local part = p.Parent
	if not (part and part:IsA("BasePart")) then return false end
	forcePrompt(p)
	local function sideAttempt(off)
		return tryOpen(p, function()
			local r = root()
			if r then settleTeleport(r, CFrame.lookAt(part.Position + off + Vector3.new(0, 1, 0), part.Position)) end
			startCameraFollow(part.Position)
			task.wait(0.2)
		end)
	end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	if sideAttempt(part.CFrame.LookVector * 3) then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	local okTop = tryOpen(p, function()
		local r = root()
		LP.CameraMode = Enum.CameraMode.Classic
		if r then
			local topPos = part.Position + Vector3.new(0, 3.2, 0)
			settleTeleport(r, CFrame.lookAt(topPos, part.Position))
			startCameraFollow(part.Position)
		end
		task.wait(0.2)
	end)
	if okTop then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	if sideAttempt(part.CFrame.RightVector * 3) then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	if patrolDue() or state.ceilingDanger then return false end
	if sideAttempt(-part.CFrame.RightVector * 3) then return true end
	if state.nothingLeft or G.__NightHelperGen ~= myGen or not state.loot then return false end
	return false
end
local function lootPromptInner(p, key)
	local myEpoch = opEpoch
	state.currentKey = key
	state.sessionKey = nil
	state.nothingLeft = false
	local pRoom = roomOf(promptPos(p))
	local outcome = "fail"
	for _ = 1, 8 do
		setActivity("Looting", 60)
		if not state.loot or G.__NightHelperGen ~= myGen or myEpoch ~= opEpoch or state.caughtLatch or LP:GetAttribute("NightCaught") == true then
			outcome = "off"
			break
		end
		if state.visited[key] then
			outcome = "done"
			break
		end
		local due, room, _, _, active = patrolDue()
		if state.patrolShelter or due then
			if not shelterPatrol() then
				outcome = "patrol"
				break
			end
		elseif active and pRoom ~= room then
			outcome = "patrol"
			break
		end
		if #state.bag >= 5 then
			if not sellBagFull() then
				releaseSessionPin()
				return false
			end
		end
		state.sessionComplete = false
		state.nothingLeft = false
		state.sessionClosedPremature = false
		state.promptServiceDown = false
		while state.ceilingDanger and state.loot and G.__NightHelperGen == myGen do idleHeartbeat("Avoiding ceiling keeper", 30) task.wait(0.25) end
		if not openPrompt(p) then
			if state.nothingLeft or state.visited[key] then
				outcome = "done"
			elseif state.promptServiceDown or state.ceilingDanger then
				outcome = "patrol"
			elseif state.patrolShelter or patrolDue() then
				releaseSessionPin()
				shelterPatrol()
				outcome = "patrol"
			elseif not state.loot or G.__NightHelperGen ~= myGen then
				outcome = "off"
			else
				state.cooldown[key] = os.time() + COOLDOWN_SEC
				saveCooldown()
				outcome = "done"
			end
			break
		end
		local waited = 0
		while waited < 26 do
			setActivity("Looting", 60)
			task.wait(0.25)
			waited += 0.25
			if sessionPin then
				local cur = root()
				if cur and cur ~= sessionPin.r then
					unpinRoot(sessionPin.r, sessionPin.wasAnchored, sessionPin.wasPlatform)
					sessionPin.r = cur
				end
				if cur and cur == sessionPin.r then pinRoot(cur) end
			end
			if not state.loot or G.__NightHelperGen ~= myGen then break end
			if state.ceilingDanger or myEpoch ~= opEpoch or state.caughtLatch or LP:GetAttribute("NightCaught") == true then break end
			if patrolDue() then
				state.patrolShelter = true
				break
			end
			if state.nothingLeft or state.visited[key] then break end
			if state.sessionClosedPremature then break end
			if state.sessionComplete and not state.completePending and #state.bag < 5 then break end
			if #state.bag >= 5 then break end
			if state.session == nil and waited > 1 and not state.completePending then break end
		end
		if state.sessionClosedPremature and not state.visited[key] and #state.bag < 5 then
			state.cooldown[key] = os.time() + COOLDOWN_SEC
			saveCooldown()
			outcome = "done"
			break
		end
		if state.patrolShelter then
			releaseSessionPin()
			shelterPatrol()
			outcome = "patrol"
			break
		end
		if not state.loot or G.__NightHelperGen ~= myGen or myEpoch ~= opEpoch or state.caughtLatch or LP:GetAttribute("NightCaught") == true then
			outcome = "off"
			break
		end
		if state.nothingLeft or state.visited[key] then
			outcome = "done"
			break
		end
		if #state.bag >= 5 then
			releaseSessionPin()
			if not sellBagFull() then return false end
		elseif state.sessionComplete then
			outcome = "done"
			break
		elseif waited >= 26 then
			clearStaleSession("loot timeout")
			outcome = "timeout"
			break
		end
	end
	if outcome == "timeout" or outcome == "fail" then
		if state.loot and G.__NightHelperGen == myGen and not state.visited[key] then
			state.cooldown[key] = os.time() + COOLDOWN_SEC
			saveCooldown()
		end
	end
	return true
end
local function lootPrompt(p, key)
	local ok, result = pcall(lootPromptInner, p, key)
	releaseSessionPin()
	restoreView()
	state.currentKey = nil
	if not ok then
		if state.loot and G.__NightHelperGen == myGen and not state.visited[key] then
			state.cooldown[key] = os.time() + COOLDOWN_SEC
			saveCooldown()
		end
		return false
	end
	restoreView()
	if not state.loot then restoreAll() end
	return result
end
task.spawn(function()
	while G.__NightHelperGen == myGen do
		task.wait(0.1)
		local c = LP.Character local hum = c and c:FindFirstChildOfClass("Humanoid")
		if state.play and hum and hum.Sit and workspace:GetAttribute("NightSearchActive") == true then hum.Sit = false hum.Jump = true end
	end
end)
task.spawn(function()
	while G.__NightHelperGen == myGen do
		task.wait(0.5)
		if state.stay then
			local untilT = LP:GetAttribute("DuskDecisionUntil")
			if untilT and untilT > workspace:GetServerTimeNow() and state.duskAnswered ~= untilT then
				state.duskAnswered = untilT
				Event:FireServer("DuskChoice", untilT, "Stay")
				task.wait(5)
			end
		end
		if not state.patrolSheltering then
			local room, rem, myRoom, active = patrolInfo()
			if state.crouch then
				local wantCrouch = active and rem ~= nil and rem <= SHELTER_REM and myRoom ~= nil and myRoom == room
				if wantCrouch and LP:GetAttribute("NightCrouched") ~= true and os.clock() - state.crouchTryAt > 2 then
					state.crouchTryAt = os.clock()
					state.crouched = true
					Event:FireServer("Crouch", true)
				elseif wantCrouch then
					state.crouched = true
				elseif not active and state.crouched then
					state.crouched = false
					if LP:GetAttribute("NightCrouched") == true then Event:FireServer("Crouch", false) end
				end
			elseif state.crouched and not active then
				state.crouched = false
				if LP:GetAttribute("NightCrouched") == true then Event:FireServer("Crouch", false) end
			end
		end
	end
end)
task.spawn(function()
	local wasActive = false
	while G.__NightHelperGen == myGen do
		task.wait(0.25)
		if workspace:GetAttribute("NightSearchActive") ~= true then
			cachedEpoch = nil
		end
		local _, rem, _, active = patrolInfo()
		if wasActive and not active then
			sellFailAt = -100
		end
		wasActive = active
		if active and rem ~= nil and rem <= SHELTER_REM and state.loot and not state.patrolSheltering then
			state.patrolShelter = true
		end
	end
end)

local function waitCaughtRecovery()
	if not state.caughtLatch and LP:GetAttribute("NightCaught") ~= true then return true end
	trace("CAUGHT recovery wait")
	releaseSessionPin()
	local t0 = os.clock()
	local lastPos, stable = nil, 0
	while G.__NightHelperGen == myGen and state.play and os.clock() - t0 < 15 do
		local r = root()
		if LP:GetAttribute("NightCaught") ~= true and r then
			if lastPos and (r.Position - lastPos).Magnitude < 0.5 then
				stable += 1
				if stable >= 2 then break end
			else
				stable = 0
			end
			lastPos = r.Position
		else
			stable = 0
			lastPos = nil
		end
		task.wait(0.25)
	end
	state.caughtLatch = false
	trace("CAUGHT recovery done root=%s", tostring(root() ~= nil))
	return root() ~= nil
end
local function scanRound()
	local myEpoch = opEpoch
	setActivity("Looting", 60)
	if onboardingRunning or not root() then idleHeartbeat("Waiting for character", 20) task.wait(1) return end
	state.profileReady = true
	if PPS.Enabled == false then state.promptServiceDown = true trace("PROMPT service disabled, scan skipped") idleHeartbeat("Prompt service down", 35) task.wait(2) return end
	state.promptServiceDown = false
	while state.ceilingDanger and state.loot and G.__NightHelperGen == myGen do idleHeartbeat("Avoiding ceiling keeper", 30) task.wait(0.25) end
	if not waitCaughtRecovery() then return end
	if not root() then
		waitRoot(30)
	end
	if not root() then return end
	if #state.bag >= 5 then
		if not sellBagFull() then
			if select(4, patrolInfo()) then
				waitShelterTime()
			else
				task.wait(5)
			end
		end
		return
	end
	local prompts = searchPrompts()
	local eligible, nKeyed, nVisited, nCooldown, nDefer, nNoKey, minCooldownLeft = 0, 0, 0, 0, 0, 0, nil
	for _, p in ipairs(prompts) do
		setActivity("Looting", 60)
		if not state.loot or G.__NightHelperGen ~= myGen then return end
		if state.patrolShelter or patrolDue() then
			shelterPatrol()
			if patrolDue() then return end
		end
		local key = promptKey(p)
		if not key then
			nNoKey += 1
		else
			nKeyed += 1
			if state.visited[key] then
				nVisited += 1
			else
				local left = cooldownLeft(key)
				if left > 0 then
					nCooldown += 1
					minCooldownLeft = minCooldownLeft and math.min(minCooldownLeft, left) or left
				else
					local room, _, _, active = patrolInfo()
					if active and roomOf(promptPos(p)) ~= room then
						nDefer += 1
					else
						eligible += 1
						local bagBefore = #state.bag
						if not lootPrompt(p, key) then return end
						if #state.bag > bagBefore or state.visited[key] then state.lootFailStreak = 0 else state.lootFailStreak = (state.lootFailStreak or 0) + 1 end
						if state.lootFailStreak >= 12 then trace("LOOT circuit breaker streak=%d", state.lootFailStreak) state.lootFailStreak = 0 if #state.bag > 0 then sellAndWait() end if state.hop and doHop then doHop(false, true) end return end
						if myEpoch ~= opEpoch or state.caughtLatch then return end
						if #state.bag >= 5 and not sellBagFull() then return end
					end
				end
			end
		end
	end
	if not state.loot or G.__NightHelperGen ~= myGen then return end
	local _, _, _, active = patrolInfo()
	if eligible > 0 then
		state.emptyScans = 0
	elseif not active and workspace:GetAttribute("NightSearchActive") == true and #prompts > 0 then
		if #state.bag > 0 then
			sellAndWait()
		elseif nCooldown > 0 or nDefer > 0 or nNoKey > 0 or nVisited < nKeyed then
			state.emptyScans = 0
			trace("LOOT wait eligible=0 visited=%d/%d cooldown=%d minLeft=%.0f defer=%d noKey=%d", nVisited, nKeyed, nCooldown, minCooldownLeft or 0, nDefer, nNoKey)
			idleHeartbeat("Waiting for loot", (minCooldownLeft or 0) + 15)
			task.wait(1)
			return
		else
			state.emptyScans += 1
			trace("LOOT exhausted eligible=0 scans=%d prompts=%d visited=%d/%d", state.emptyScans, #prompts, nVisited, nKeyed)
			if state.emptyScans >= 3 and state.hop and doHop then
				local untilT = LP:GetAttribute("DuskDecisionUntil")
				if not (type(untilT) == "number" and untilT > workspace:GetServerTimeNow()) then
					state.emptyScans = 0
					trace("LOOT exhausted hop early")
					doHop(false, true)
					return
				end
			end
			idleHeartbeat("Loot exhausted", 20)
			task.wait(1)
			return
		end
	end
	if active then
		if #state.bag >= 5 then
			sellBagFull()
			if select(4, patrolInfo()) then waitShelterTime() end
		else
			waitShelterTime()
		end
	elseif #state.bag > 0 then
		sellAndWait()
	end
end
task.spawn(function()
	while G.__NightHelperGen == myGen do
		task.wait(1)
		if state.loot and not state.busy and workspace:GetAttribute("NightSearchActive") == true then
			state.busy = true
			pcall(scanRound)
			state.busy = false
		end
	end
end)
local function isNight()
	return (Lighting.ClockTime >= 19 or Lighting.ClockTime < 5)
		and workspace:GetAttribute("NightSearchActive") == true
end
local function queueSelf()
	local queue = queue_on_teleport or queueonteleport
	if not queue or type(Q) ~= "string" then return false end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full, replacements = Q:gsub("__QUINE_LITERAL__", function() return lb .. Q .. rb end, 1)
	if replacements ~= 1 or #full <= #Q or not full:find(SELF_PATH, 1, true) then return false end
	if not full:find(lb .. Q .. rb, 1, true) then return false end
	local nl = string.char(10)
	local prefix = "(getgenv and getgenv() or _G).__SmartFarmQueueExpiry = " .. tostring(os.time() + 30) .. nl .. "(getgenv and getgenv() or _G).__SmartFarmResumePlay = " .. tostring(state.play == true) .. nl .. "(getgenv and getgenv() or _G).__SmartFarmResumeHop = " .. tostring(state.hop == true) .. nl
	return pcall(function() queue(prefix .. full) end)
end
local function duskPending()
	local untilT = LP:GetAttribute("DuskDecisionUntil")
	return type(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end
local function doHopInner(manual, allowNight)
	setActivity("Finding night server", 60)
	local function hopAlive()
		if G.__NightHelperGen ~= myGen or stopped then return false end
		if not manual and (not state.hop or duskPending()) then return false end
		if not manual and not allowNight and (isNight() or canLoadCharacter()) then return false end
		return true
	end
	local candidates = {}
	local cursor = nil
	for _ = 1, 3 do
		if not hopAlive() then return end
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Desc&limit=100"
		if cursor then url = url .. "&cursor=" .. Http:UrlEncode(cursor) end
		local ok, body = callTimeout(10, function() return game:HttpGet(url) end)
		if not hopAlive() then return end
		if not ok then break end
		local ok2, data = pcall(function() return Http:JSONDecode(body) end)
		if not ok2 or type(data) ~= "table" then break end
		for _, s in ipairs(data.data or {}) do
			if s.id and s.id ~= game.JobId and not state.recentServers[s.id] and (tonumber(s.playing) or 999) < (tonumber(s.maxPlayers) or 0) then
				table.insert(candidates, s.id)
			end
		end
		cursor = data.nextPageCursor
		if not cursor or #candidates >= 20 then break end
	end
	if #candidates == 0 then
		state.hopFailures += 1
		state.hopBackoffUntil = os.clock() + math.min(300, 15 * 2 ^ math.min(4, state.hopFailures - 1))
		idleHeartbeat("Hop backoff", state.hopBackoffUntil - os.clock() + 15)
		trace("HOP no candidates failures=%d", state.hopFailures)
		return
	end
	local target = candidates[math.random(#candidates)]
	state.recentServers[game.JobId] = true state.recentServers[target] = true
	if not manual and not allowNight and (isNight() or canLoadCharacter()) then trace("HOP abort before queue server suitable clock=%.2f nightActive=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive"))) return end
	if not hopAlive() then return end
	if not queueSelf() then
		state.queueFailures = (state.queueFailures or 0) + 1
		if state.queueFailures >= 3 then
			state.forceLoad = true state.forceLoadUntil = os.clock() + 120
			setActivity("Queue failed, loading character", 30, true)
			if state.play and startOnboarding then task.spawn(startOnboarding) end
		end
		state.hopFailures += 1
		state.hopBackoffUntil = os.clock() + math.min(300, 15 * 2 ^ math.min(4, state.hopFailures - 1))
		idleHeartbeat("Hop backoff", state.hopBackoffUntil - os.clock() + 15)
		trace("HOP queue failed failures=%d hop stays=%s", state.hopFailures, tostring(state.hop))
		return
	end
	if not manual and not allowNight and (isNight() or canLoadCharacter()) then trace("HOP abort before teleport server suitable clock=%.2f nightActive=%s", Lighting.ClockTime, tostring(workspace:GetAttribute("NightSearchActive"))) return end
	if not hopAlive() then return end
	restoreView()
	state.hopFailures = 0
	state.queueFailures = 0
	setActivity("Teleporting", 30)
	TS:TeleportToPlaceInstance(game.PlaceId, target, LP)
	task.wait(15)
end
doHop = function(manual, allowNight)
	if state.hopping or stopped then return end
	if not manual and not state.hop then return end
	if not manual and not allowNight and not bootSettled() then trace("HOP hold boot attribute settle") return end
	if not manual and os.clock() < (state.hopBackoffUntil or 0) then return end
	state.hopping = true
	pcall(doHopInner, manual, allowNight)
	state.hopping = false
end
task.spawn(function()
	while G.__NightHelperGen == myGen do
		if state.hop and bootSettled() and not isNight() and not duskPending() then
			if os.clock() < (state.hopBackoffUntil or 0) then idleHeartbeat("Hop backoff", state.hopBackoffUntil - os.clock() + 15) end
			doHop()
		end
		task.wait(bootSettled() and 5 or 0.5)
	end
end)
task.spawn(function()
	local failed = {}
	local phoneFolder = RS:WaitForChild("PhoneSystem", 10)
	local PR = phoneFolder and phoneFolder:WaitForChild("ProgressRequest", 10) or nil
	if not PR or G.__NightHelperGen ~= myGen then return end
	local okPacific, PacificTime = pcall(function() return require(RS:WaitForChild("PersonalInfoSystem", 5):WaitForChild("PacificTime", 5)) end)
	if not okPacific then PacificTime = nil end
	local okOnlineClock, OnlineRewardClock = pcall(function() return require(RS:WaitForChild("PhoneSystem", 5):WaitForChild("OnlineRewardClock", 5)) end)
	if not okOnlineClock then OnlineRewardClock = nil end
	local function claimDay(id)
		local now = workspace:GetServerTimeNow()
		local ok, day = pcall(function()
			if id == "Online" and OnlineRewardClock then return OnlineRewardClock.Day(now) end
			if PacificTime then return PacificTime.Day(now) end
			return math.floor((now - 28800) / 86400)
		end)
		return ok and day or math.floor((now - 28800) / 86400)
	end
	local function canTry(id)
		local f = failed[id]
		if not f then return true end
		if f.day ~= claimDay(id) then failed[id] = nil return true end
		return os.clock() >= f.retryAt
	end
	local function markFailed(id, delay)
		failed[id] = { day = claimDay(id), retryAt = os.clock() + delay }
	end
	local function tryClaim(id)
		if G.__NightHelperGen ~= myGen or not state.play or not canTry(id) then return end
		local ok, res = invokeTimeout(PR, 10, "Claim", id)
		if G.__NightHelperGen ~= myGen then return end
		if ok and type(res) == "table" and res.Success == true then
			failed[id] = nil
		elseif ok and type(res) == "table" and res.PendingClaim then
			markFailed(id, 10)
		elseif not ok then
			markFailed(id, 120)
		else
			markFailed(id, 600)
		end
	end
	while G.__NightHelperGen == myGen and not stopped do
		if state.play then
			pcall(function()
				local ok, data = invokeTimeout(PR, 10, "Get")
				if G.__NightHelperGen ~= myGen or not state.play then return end
				if not ok or type(data) ~= "table" or type(data.Data) ~= "table" or type(data.Data.Tasks) ~= "table" then return end
				local T = data.Data.Tasks
				local completed = type(T.Completed) == "table" and T.Completed or {}
				local claimed = type(T.Claimed) == "table" and T.Claimed or {}
				local now = workspace:GetServerTimeNow()
				local pending = type(data.PendingClaim) == "string" and data.PendingClaim or nil
				if pending and pending ~= "" and not (state.claimPendingSince > 0 and os.clock() - state.claimPendingSince > 180) then
					if state.claimPendingSince == 0 then state.claimPendingSince = os.clock() end
					trace("CLAIM pending=%s", pending)
					tryClaim(pending)
					if os.clock() - state.claimPendingSince > 180 then pending = nil end
				else
					state.claimPendingSince = 0
					for _, id in ipairs({ "NewPlayer", "Haircut", "Tidy", "Clothes", "Class", "Sandbag", "Knockouts" }) do
						local dailyOk = true
						if id == "Class" or id == "Knockouts" then
							local okDay, day = pcall(function() return PacificTime and PacificTime.Day(now) or nil end)
							dailyOk = (not PacificTime) or (okDay and day ~= nil and T.RealDailyDay == day)
						end
						if dailyOk and completed[id] == true and claimed[id] ~= true then tryClaim(id) end
					end
				end
				local onlineRewards = tonumber(T.OnlineRewards)
				local okOnlineDay, onlineDay = pcall(function() return OnlineRewardClock and OnlineRewardClock.Day(now) or nil end)
				if not pending and okOnlineDay and onlineDay ~= nil and T.OnlineDay == onlineDay and onlineRewards and onlineRewards > 0 and T.OnlineClaimed ~= true then tryClaim("Online") end
			end)
			task.wait(60)
		else
			task.wait(5)
		end
	end
end)

table.insert(conns, TS.TeleportInitFailed:Connect(function(player, result, message)
	if player ~= LP or G.__NightHelperGen ~= myGen or not state.hopping then return end
	state.hopFailures = (state.hopFailures or 0) + 1
	state.hopBackoffUntil = os.clock() + math.min(120, 10 * state.hopFailures)
	idleHeartbeat("Teleport failed, retrying", state.hopBackoffUntil - os.clock() + 30)
	trace("WATCHDOG TeleportInitFailed result=%s message=%s failures=%d", tostring(result), tostring(message), state.hopFailures)
end))
task.spawn(function()
	while G.__NightHelperGen == myGen and not stopped do
		task.wait(1)
		if PPS.Enabled == false then
			if not state.promptDownSince or state.promptDownSince == 0 then state.promptDownSince = os.clock() end
			if state.play and state.hop and os.clock() - state.promptDownSince > 60 and doHop then
				state.promptDownSince = os.clock()
				setActivity("Prompt service down, hopping", 45, true)
				trace("WATCHDOG PromptService down >30s bag full, hop")
				task.spawn(function() doHop(true, true) end)
			end
		else
			state.promptDownSince = 0
		end
		if state.session ~= nil and state.sessionOpenedAt > 0 and os.clock() - state.sessionOpenedAt > 26 then
			clearStaleSession("age>45")
			setActivity("Recovering stale session", 20, true)
		end
		if state.forceLoad and (root() or isNight()) then state.forceLoad = false state.forceLoadUntil = 0 end
		local idleUntil = 0
		if not bootSettled() then idleUntil = math.max(idleUntil, bootStart + 20) end
		if (state.hopBackoffUntil or 0) > os.clock() then idleUntil = math.max(idleUntil, state.hopBackoffUntil + 15) end
		if state.hop and not state.hopping and not isNight() and not duskPending() and not canLoadCharacter() then idleUntil = math.max(idleUntil, os.clock() + 30) end
		if state.patrolSheltering or state.ceilingEvacuating or state.ceilingDanger or state.caughtLatch then idleUntil = math.max(idleUntil, os.clock() + 30) end
		if state.promptServiceDown and state.promptDownSince > 0 and os.clock() - state.promptDownSince < 60 then idleUntil = math.max(idleUntil, os.clock() + 30) end
		if #state.bag >= 5 and os.clock() - sellFailAt < 15 then idleUntil = math.max(idleUntil, sellFailAt + 30) end
		if idleUntil > os.clock() then
			activityDeadline = math.max(activityDeadline, idleUntil)
			recoveryLevel = 0
		elseif state.play and os.clock() > activityDeadline then
			local threadAlive = state.busy or state.selling or state.hopping or onboardingRunning or state.patrolSheltering or state.ceilingEvacuating
			recoveryLevel += 1
			trace("WATCHDOG activity deadline level=%d text=%s busy=%s selling=%s hopping=%s session=%s", recoveryLevel, tostring(state.activityText), tostring(state.busy), tostring(state.selling), tostring(state.hopping), tostring(state.session))
			if recoveryLevel == 1 then
				if state.session ~= nil and state.sessionOpenedAt > 0 and os.clock() - state.sessionOpenedAt > 26 then clearStaleSession("watchdog") end
				setActivity("Recovering, retrying", 20, true)
			elseif recoveryLevel == 2 then
				if threadAlive then
					setActivity("Waiting for active task", 30, true)
				else
					if state.session ~= nil and state.sessionOpenedAt > 0 and os.clock() - state.sessionOpenedAt > 26 then clearStaleSession("watchdog2") end
					setActivity("Recovering, hopping", 45, true)
					if state.hop and state.play and not duskPending() and doHop then task.spawn(function() doHop(false, true) end) end
				end
			else
				local c = LP.Character
				if threadAlive then
					opEpoch += 1 clearStaleSession("watchdog epoch") state.busy = false state.selling = false state.hopping = false restoreView() setActivity("Recovering, epoch reset", 20, true) recoveryLevel = 0
				elseif (c and c:FindFirstChild("HumanoidRootPart")) then
					setActivity("Waiting for active task", 30, true)
					recoveryLevel = 2
				else
					state.forceLoad = true state.forceLoadUntil = os.clock() + 120
					setActivity("Fallback loading character", 30, true)
					if state.play and startOnboarding then task.spawn(startOnboarding) end
					recoveryLevel = 0
				end
			end
		end
	end
end)
Event:FireServer("Sync")
