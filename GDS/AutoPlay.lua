local LOGIC = {}

function LOGIC.clamp(v, lo, hi)
	v = tonumber(v) or 0
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

function LOGIC.targetDelta(drift, gaussSample)
	return LOGIC.clamp((tonumber(drift) or 0) + (tonumber(gaussSample) or 0) * 0.006, -0.018, 0.014)
end

LOGIC.PRESETS = {
	FLAWLESS = { Great = 0, Good = 0, Jitter = 6, Offset = 0 },
	HUMANIZE = { Great = 8, Good = 2, Jitter = 14, Offset = 0 },
}
function LOGIC.presetTarget(preset, params, drift, gaussSample, roll, sign, windowScale, prevGap, nextGap)
	params = type(params) == "table" and params or LOGIC.PRESETS[preset] or LOGIC.PRESETS.FLAWLESS
	local greatRate = LOGIC.clamp(params.Great, 0, 30) / 100
	local goodRate = LOGIC.clamp(params.Good, 0, 15) / 100
	local jitter = LOGIC.clamp(params.Jitter, 0, 30) / 1000
	local offset = LOGIC.clamp(params.Offset, -30, 30) / 1000
	if preset == "FLAWLESS" then
		return LOGIC.targetDelta(drift, gaussSample)
	end
	local scale = tonumber(windowScale) or 1
	local driftScale = jitter <= 0.006 and 1 or 2.2
	local baseCap = LOGIC.clamp(0.018 + math.max(0, jitter - 0.006) * 4.6, 0.018, 0.055)
	local target = LOGIC.clamp(((tonumber(drift) or 0) * driftScale + (tonumber(gaussSample) or 0) * jitter) * scale, -baseCap * scale, baseCap * scale) + offset
	local r = tonumber(roll) or 1
	if r < goodRate then
		target = (tonumber(sign) or 1) * math.min(0.155, 0.125 + math.abs(tonumber(gaussSample) or 0) * 0.01) * scale + offset
	elseif r < goodRate + greatRate then
		target = (tonumber(sign) or 1) * math.min(0.105, 0.075 + math.abs(tonumber(gaussSample) or 0) * 0.01) * scale + offset
	end
	local earlyCap = type(prevGap) == "number" and math.max(0.03, prevGap * 0.5 - 0.02) or 0.19
	local lateCap = type(nextGap) == "number" and math.max(0.03, nextGap * 0.5 - 0.02) or 0.19
	return LOGIC.clamp(target, -earlyCap, lateCap)
end

LOGIC.TIER_WEIGHT = { Perfect = 1, Great = 0.8, Good = 0.5, EarlyLate = 0.2 }
function LOGIC.targetTier(requiredAvg, roll)
	local avg = LOGIC.clamp(requiredAvg, 0.2, 1)
	local r = tonumber(roll) or 0
	if avg >= 0.8 then
		return r < (avg - 0.8) / 0.2 and "Perfect" or "Great"
	elseif avg >= 0.5 then
		return r < (avg - 0.5) / 0.3 and "Great" or "Good"
	end
	return r < (avg - 0.2) / 0.3 and "Good" or "EarlyLate"
end
function LOGIC.tierTarget(tier, drift, gaussSample, sign, windowScale, prevGap, nextGap, jitterMs, offsetMs)
	local scale = tonumber(windowScale) or 1
	local jitter = LOGIC.clamp(jitterMs, 0, 30) / 1000
	local offset = LOGIC.clamp(offsetMs, -30, 30) / 1000
	local target
	if tier == "Perfect" then
		target = LOGIC.clamp((tonumber(drift) or 0) + (tonumber(gaussSample) or 0) * math.min(jitter, 0.01), -0.045 * scale, 0.045 * scale) + offset
	elseif tier == "Great" then
		target = (tonumber(sign) or 1) * math.min(0.105, 0.075 + math.abs(tonumber(gaussSample) or 0) * 0.01) * scale + offset
	elseif tier == "Good" then
		target = (tonumber(sign) or 1) * math.min(0.155, 0.125 + math.abs(tonumber(gaussSample) or 0) * 0.01) * scale + offset
	else
		target = math.min(0.22, 0.18 + math.abs(tonumber(gaussSample) or 0) * 0.02) * scale + offset
	end
	local earlyCap = type(prevGap) == "number" and math.max(0.03, prevGap * 0.5 - 0.02) or 0.27
	local lateCap = type(nextGap) == "number" and math.max(0.03, nextGap * 0.5 - 0.02) or 0.27
	return LOGIC.clamp(target, -earlyCap, lateCap)
end
function LOGIC.requiredAvg(targetMid, totalJudged, actualWeight, remainingPress, remainingTails)
	if remainingPress <= 0 then return 1 end
	return LOGIC.clamp((targetMid * totalJudged - actualWeight - remainingTails) / remainingPress, 0.2, 1)
end

function LOGIC.nextDrift(drift, stepSample)
	local d = (tonumber(drift) or 0) + (tonumber(stepSample) or 0) * 0.0025
	if d > 0.008 then d = 0.016 - d end
	if d < -0.008 then d = -0.016 - d end
	return LOGIC.clamp(d, -0.008, 0.008)
end

function LOGIC.songTime(serverNow, songStart, audioLatency)
	if type(serverNow) ~= "number" or type(songStart) ~= "number" then return nil end
	return serverNow - songStart - (tonumber(audioLatency) or 0)
end

function LOGIC.pressDecision(songTime, noteTime, target, lead, earlyLateWindow)
	local delta = songTime - noteTime
	if delta > (tonumber(earlyLateWindow) or 0.26) then
		return "skip-late", delta
	end
	if songTime >= noteTime + (tonumber(target) or 0) - (tonumber(lead) or 0) then
		return "press", delta
	end
	return "wait", delta
end

function LOGIC.holdReleaseTime(tailTime, windowScale, holdLetGo, jitter, nextSameLaneTime)
	local desired = tailTime + 0.05 + LOGIC.clamp(jitter, 0, 0.04)
	local earliest = tailTime - (tonumber(holdLetGo) or 0.15) * (tonumber(windowScale) or 1) + 0.03
	if type(nextSameLaneTime) == "number" and desired > nextSameLaneTime - 0.06 then
		desired = nextSameLaneTime - 0.06
	end
	if desired < earliest then desired = earliest end
	return desired
end

function LOGIC.tapReleaseTime(pressSongTime, nextSameLaneTime)
	local desired = pressSongTime + 0.06
	if type(nextSameLaneTime) == "number" and desired > nextSameLaneTime - 0.06 then
		desired = nextSameLaneTime - 0.06
	end
	if desired < pressSongTime + 0.03 then desired = pressSongTime + 0.03 end
	return desired
end

function LOGIC.isFallSkip(startTime, fallStartSongTime, fallTotal)
	if type(fallStartSongTime) ~= "number" then return false end
	return startTime >= fallStartSongTime - 0.1
		and startTime <= fallStartSongTime + (tonumber(fallTotal) or 3)
end

if typeof(game) == "nil" then
	return LOGIC
end

if game.PlaceId ~= 78731700577604 then
	return LOGIC
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_GROUPDANCE_V1 and genv.SAKIZU_GROUPDANCE_V1.cleanup then
	pcall(genv.SAKIZU_GROUPDANCE_V1.cleanup)
end

local DEFAULT_LANE_KEYS = {
	Enum.KeyCode.Left,
	Enum.KeyCode.Down,
	Enum.KeyCode.Up,
	Enum.KeyCode.Right,
}

local State = {
	alive = true,
	toggles = { PERFECT = false },
	connections = {},
	modulesReady = false,
	danceState = nil,
	chart = nil,
	chartKey = nil,
	ptr = 1,
	releases = {},
	laneDown = {},
	tokenSeq = 0,
	frameEma = 1 / 60,
	accuracyLabel = nil,
	targetPlan = nil,
	songStartSeen = nil,
	highway = nil,
	laneKeys = nil,
	lastPhase = nil,
	preJudgedBefore = -math.huge,
	lastFall = nil,
	chartRetryAt = 0,
	guardOkAt = 0,
	lastSongTime = nil,
	callRoute = nil,
	laneRefreshAt = 0,
	capturedInputs = {},
	refreshLaneKeys = nil,
	reassignTargets = nil,
	lastSliderValue = nil,
	sitOutSent = false,
}
genv.SAKIZU_GROUPDANCE_V1 = State

local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local configState = { AutoPlay = false, Preset = "FLAWLESS", Custom = { Great = 8, Good = 2, Jitter = 14, Offset = 0 }, Target = { Min = 88, Max = 92 }, Lobby = { AutoJoin = false, AutoVote = false, VoteMode = "SHORTEST", Difficulty = "Normal" } }
local configPath = "SAKIZU/Config/" .. tostring(game.PlaceId) .. "/configs.json"
local lastSavedConfig = nil
local configLoadFailed = false
local function saveConfig(force)
	if not writefile or (configLoadFailed and not force) then
		return
	end
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(configState)
	end)
	if not ok or encoded == lastSavedConfig then
		return
	end
	pcall(function()
		if makefolder and isfolder then
			if not isfolder("SAKIZU") then
				makefolder("SAKIZU")
			end
			if not isfolder("SAKIZU/Config") then
				makefolder("SAKIZU/Config")
			end
			local folder = configPath:match("^(.*)/[^/]+$")
			if folder and not isfolder(folder) then
				makefolder(folder)
			end
		end
		writefile(configPath, encoded)
		lastSavedConfig = encoded
	end)
end
local configExists = false
if isfile then
	local okFile, resultFile = pcall(isfile, configPath)
	configExists = okFile and resultFile == true
end
if configExists and not readfile then
	configLoadFailed = true
end
if configExists and readfile then
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(readfile(configPath))
	end)
	if not ok or type(decoded) ~= "table" then
		configLoadFailed = true
	end
	if ok and type(decoded) == "table" then
		if type(decoded.AutoPlay) == "boolean" then
			configState.AutoPlay = decoded.AutoPlay
		elseif type(decoded.AutoPerfect) == "boolean" then
			configState.AutoPlay = decoded.AutoPerfect
		end
		if decoded.Preset == "FLAWLESS" or decoded.Preset == "HUMANIZE" or decoded.Preset == "CUSTOM" or decoded.Preset == "SCORE" then
			configState.Preset = decoded.Preset
		elseif decoded.Preset == "TARGET" then
			configState.Preset = "SCORE"
		end
		if type(decoded.Custom) == "table" then
			for key, limit in pairs({ Great = 30, Good = 15, Jitter = 30 }) do
				if type(decoded.Custom[key]) == "number" then
					configState.Custom[key] = math.clamp(math.floor(decoded.Custom[key] + 0.5), 0, limit)
				end
			end
			if type(decoded.Custom.Offset) == "number" then
				configState.Custom.Offset = math.clamp(math.floor(decoded.Custom.Offset + 0.5), -30, 30)
			end
		end
		if type(decoded.Lobby) == "table" then
			if type(decoded.Lobby.AutoJoin) == "boolean" then configState.Lobby.AutoJoin = decoded.Lobby.AutoJoin end
			if type(decoded.Lobby.AutoVote) == "boolean" then configState.Lobby.AutoVote = decoded.Lobby.AutoVote end
			if decoded.Lobby.VoteMode == "MOST VOTED" or decoded.Lobby.VoteMode == "POPULAR" then configState.Lobby.VoteMode = "MOST VOTED" end
			if ({ Easy = true, Normal = true, Hard = true, Extreme = true, Legend = true, Fever = true })[decoded.Lobby.Difficulty] then configState.Lobby.Difficulty = decoded.Lobby.Difficulty end
		end
		if type(decoded.Target) == "table" then
			if type(decoded.Target.Min) == "number" then
				configState.Target.Min = math.clamp(math.floor(decoded.Target.Min + 0.5), 50, 100)
			end
			if type(decoded.Target.Max) == "number" then
				configState.Target.Max = math.clamp(math.floor(decoded.Target.Max + 0.5), 50, 100)
			end
		end
	end
end
if configState.Target.Min > configState.Target.Max then
	configState.Target.Min, configState.Target.Max = configState.Target.Max, configState.Target.Min
end
task.spawn(function()
	while State.alive do
		task.wait(1)
		if State.alive then
			saveConfig()
		end
	end
end)
local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_GROUPDANCE"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local parentOk = false
pcall(function()
	local hosts = {}
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui then
			table.insert(hosts, hui)
		end
	end
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui and playerGui ~= hosts[1] then
		table.insert(hosts, playerGui)
	end
	for _, host in ipairs(hosts) do
		local old = host:FindFirstChild("SAKIZU_GROUPDANCE")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_GROUPDANCE")
		end
	end
	for _, host in ipairs(hosts) do
		local ok = pcall(function()
			gui.Parent = host
		end)
		if ok and gui.Parent == host then
			parentOk = true
			break
		end
	end
end)
if not parentOk then
	State.alive = false
	return LOGIC
end
local UI = {}
local function uiBase(class, parent, x, y, w, h, defaults, p)
	local o = Instance.new(class)
	if w then
		o.Size = UDim2.fromOffset(w, h)
	end
	if x then
		o.Position = UDim2.fromOffset(x, y)
	end
	for k, v in pairs(defaults) do
		o[k] = v
	end
	for k, v in pairs(p or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
function UI.new(class, parent, p)
	return uiBase(class, parent, nil, nil, nil, nil, {}, p)
end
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
function UI.checkbox(parent, x, y, on)
	local box = UI.frame(parent, x, y, 18, 18,
		{ BackgroundColor3 = on and WHITE or DARK, BorderColor3 = Color3.fromRGB(120, 120, 120), BorderSizePixel = 2 })
	local inner = UI.frame(box, 5, 5, 8, 8,
		{ BackgroundColor3 = Color3.fromRGB(10, 10, 10), Visible = on })
	return box, inner
end
local toggleVisual = nil
function UI.toggle(parent, text, y, initial, opts)
	opts = opts or {}
	local on = initial == true
	local row = UI.button(parent, 10, y, 260, 24, {
		Size = UDim2.new(1, -20, 0, 24),
		BackgroundColor3 = ROWHL, BackgroundTransparency = on and 0 or 1, BorderSizePixel = 0 })
	local accent = UI.frame(row, 0, 0, 3, 24, { BackgroundColor3 = WHITE, Visible = on })
	local box, inner = UI.checkbox(row, 8, 3, on)
	UI.label(row, text, 34, 0, 150, 24, {
		Size = UDim2.new(1, -90, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE })
	local stateLbl = UI.label(row, on and "ON" or "OFF", 210, 0, 40, 24, {
		Position = UDim2.new(1, -50, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120) })
	local function set(v, fire)
		on = v == true
		if fire and opts.onSet then
			opts.onSet(on)
		end
		accent.Visible = on
		inner.Visible = on
		row.BackgroundTransparency = on and 0 or 1
		box.BackgroundColor3 = on and WHITE or DARK
		stateLbl.Text = on and "ON" or "OFF"
		stateLbl.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
	end
	row.Activated:Connect(function()
		set(not on, true)
	end)
	return set
end
function UI.slider(parent, x, y, w, frac, opts, onRel)
	local track = UI.button(parent, x, y, w, 24, {
		BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false })
	local rail = UI.frame(track, 6, 10, nil, 3,
		{ Size = UDim2.new(1, -12, 0, 3), BackgroundColor3 = ROWHL, BorderSizePixel = 0 })
	local fill = UI.frame(rail, nil, nil, nil, nil,
		{ Size = UDim2.fromScale(frac, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 })
	local knob = UI.frame(rail, nil, nil, 8, 14,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(frac, 0, 0.5, 0),
			BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 })
	local function setFrac(f)
		fill.Size = UDim2.fromScale(f, 1)
		knob.Position = UDim2.new(f, 0, 0.5, 0)
	end
	local active = nil
	local function setFromX(px)
		local inset = 6 * opts.scale()
		local rel = math.clamp((px - track.AbsolutePosition.X - inset) / math.max(1, track.AbsoluteSize.X - inset * 2), 0, 1)
		onRel(rel)
		setFrac(rel)
	end
	table.insert(State.connections, RunService.RenderStepped:Connect(function()
		if active and active.UserInputType == Enum.UserInputType.MouseButton1 then
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				setFromX(UserInputService:GetMouseLocation().X)
			else
				active = nil
			end
		end
		if active and active.UserInputType == Enum.UserInputType.Touch then
			setFromX(active.Position.X)
		end
	end))
	track.InputBegan:Connect(function(inp)
		if active then
			return
		end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			active = inp
			setFromX(inp.Position.X)
		end
	end)
	table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
		if not active then
			return
		end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil
			return
		end
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if inp == active or mouseMove then
			setFromX(inp.Position.X)
		end
	end))
	table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then
			active = nil
		end
	end))
	table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
	return { track = track, fill = fill, knob = knob, set = function(f)
		setFrac(f)
	end }
end

function UI.rangeSlider(parent, x, y, w, loFrac, hiFrac, opts, onChange)
	local track = UI.button(parent, x, y, w, 24, {
		BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false })
	local rail = UI.frame(track, 6, 10, nil, 3,
		{ Size = UDim2.new(1, -12, 0, 3), BackgroundColor3 = ROWHL, BorderSizePixel = 0 })
	local fill = UI.frame(rail, nil, nil, nil, nil,
		{ Position = UDim2.fromScale(loFrac, 0), Size = UDim2.fromScale(hiFrac - loFrac, 1),
			BackgroundColor3 = WHITE, BorderSizePixel = 0 })
	local loKnob = UI.frame(rail, nil, nil, 8, 14,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(loFrac, 0, 0.5, 0),
			BackgroundColor3 = Color3.fromRGB(80, 170, 255), BorderSizePixel = 0, ZIndex = 3 })
	local hiKnob = UI.frame(rail, nil, nil, 8, 14,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(hiFrac, 0, 0.5, 0),
			BackgroundColor3 = Color3.fromRGB(255, 150, 60), BorderSizePixel = 0, ZIndex = 4 })
	local lo, hi = loFrac, hiFrac
	local function render()
		fill.Position = UDim2.fromScale(lo, 0)
		fill.Size = UDim2.fromScale(math.max(0, hi - lo), 1)
		loKnob.Position = UDim2.new(lo, 0, 0.5, 0)
		hiKnob.Position = UDim2.new(hi, 0, 0.5, 0)
	end
	local active, activeHead = nil, nil
	local function relFromX(px)
		local inset = 6 * opts.scale()
		return math.clamp((px - track.AbsolutePosition.X - inset)
			/ math.max(1, track.AbsoluteSize.X - inset * 2), 0, 1)
	end
	local function setFromX(px)
		local rel = relFromX(px)
		if activeHead == "lo" then
			lo = math.min(rel, hi)
		else
			hi = math.max(rel, lo)
		end
		onChange(lo, hi)
		render()
	end
	table.insert(State.connections, RunService.RenderStepped:Connect(function()
		if active and active.UserInputType == Enum.UserInputType.MouseButton1 then
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				setFromX(UserInputService:GetMouseLocation().X)
			else
				active = nil
			end
		end
		if active and active.UserInputType == Enum.UserInputType.Touch then
			setFromX(active.Position.X)
		end
	end))
	track.InputBegan:Connect(function(inp)
		if active then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			active = inp
			local rel = relFromX(inp.Position.X)
			if rel > hi then
				activeHead = "hi"
			elseif rel < lo then
				activeHead = "lo"
			else
				activeHead = math.abs(rel - lo) <= math.abs(rel - hi) and "lo" or "hi"
			end
			setFromX(inp.Position.X)
		end
	end)
	table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
		if not active then return end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil
			return
		end
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if inp == active or mouseMove then
			setFromX(inp.Position.X)
		end
	end))
	table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then active = nil end
	end))
	table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
	return { track = track, set = function(newLo, newHi)
		lo, hi = newLo, newHi
		render()
	end }
end
function UI.footer(root)
	local sep = UI.frame(root, nil, nil, nil, 1, {
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -32),
		BackgroundColor3 = WHITE })
	local grad = UI.new("UIGradient", sep, {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = Vector2.new(-1, 0) })
	local tween = TweenService:Create(grad,
		TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Offset = Vector2.new(1, 0) })
	tween:Play()
	local footer = UI.label(root, "rscripts.net/@sakizu", nil, nil, nil, 18, {
		Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -24),
		Font = Enum.Font.Code, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = WHITE })
	gui.Destroying:Connect(function()
		tween:Cancel()
	end)
	task.spawn(function()
		local target = "rscripts.net/@sakizu"
		local chars = "!<>-_\\/[]{}=+*^?#01"
		while State.alive do
			for step = 0, #target * 2 do
				if not State.alive then
					return
				end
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
			while State.alive and os.clock() < holdUntil do
				task.wait(0.1)
			end
		end
	end)
end
local ROOT_W = 224
local ROOT_H = 284
local root = UI.frame(gui, 20, 90, ROOT_W, ROOT_H,
	{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true, ZIndex = 10 })
local rootScale = UI.new("UIScale", root)
local iconBtn = nil
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(math.min((vp.X - 16) / ROOT_W, (vp.Y - 16) / root.Size.Y.Offset), 0.5, 1)
		local maxX = math.max(0, vp.X - ROOT_W * rootScale.Scale)
		local maxY = math.max(0, vp.Y - root.Size.Y.Offset * rootScale.Scale)
		root.Position = UDim2.fromOffset(
			math.clamp(root.Position.X.Offset, 0, maxX),
			math.clamp(root.Position.Y.Offset, 0, maxY))
		if iconBtn then
			iconBtn.Position = UDim2.fromOffset(
				math.clamp(iconBtn.Position.X.Offset, 0, math.max(0, vp.X - 44)),
				math.clamp(iconBtn.Position.Y.Offset, 0, math.max(0, vp.Y - 44)))
		end
	end
end
UI.frame(root, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
local header = UI.frame(root, 0, 2, nil, 30,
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
iconBtn = UI.button(gui, 20, 90, 44, 44,
	{ Name = "FloatIcon", BorderSizePixel = 2, Text = "S", TextSize = 20, Visible = false, ZIndex = 10 })
UI.frame(iconBtn, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })
UI.footer(root)

local refreshSlidersHook = nil
local closeVoteDropdown = nil
local mainFrame = UI.frame(root, 0, 32, nil, 252, { Size = UDim2.new(1, 0, 0, 252), BackgroundTransparency = 1, ZIndex = 1 })
local lobbyFrame = UI.frame(root, 0, 32, nil, 252, { Size = UDim2.new(1, 0, 0, 252), BackgroundTransparency = 1, Visible = false, ZIndex = 30 })
local mainTab = UI.button(root, 10, 36, 98, 24, { Text = "MAIN", BackgroundColor3 = WHITE, TextColor3 = DARK, BorderSizePixel = 0, Active = true, AutoButtonColor = false })
local lobbyTab = UI.button(root, 116, 36, 98, 24, { Text = "LOBBY", BackgroundColor3 = HEAD, BorderSizePixel = 0, Active = true, AutoButtonColor = false })
local function setTab(lobby)
	if closeVoteDropdown then closeVoteDropdown() end
	mainFrame.Visible = not lobby
	lobbyFrame.Visible = lobby
	mainTab.BackgroundColor3 = lobby and HEAD or WHITE
	mainTab.TextColor3 = lobby and WHITE or DARK
	lobbyTab.BackgroundColor3 = lobby and WHITE or HEAD
	lobbyTab.TextColor3 = lobby and DARK or WHITE
	if lobby then
		root.Size = UDim2.fromOffset(ROOT_W, 224)
	elseif refreshSlidersHook then
		refreshSlidersHook()
	end
	fitScale()
end
table.insert(State.connections, mainTab.Activated:Connect(function() setTab(false) end))
table.insert(State.connections, lobbyTab.Activated:Connect(function() setTab(true) end))
local diffRow = UI.button(lobbyFrame, 10, 42, 260, 28, {
	Size = UDim2.new(1, -20, 0, 28), BackgroundColor3 = HEAD, BorderSizePixel = 0, Active = true, AutoButtonColor = false })
UI.new("UIStroke", diffRow, { Color = LINE, Thickness = 1 })
UI.label(diffRow, "DIFFICULTY", 10, 0, 90, 28, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local diffValue = UI.label(diffRow, configState.Lobby.Difficulty, 0, 0, 100, 28, {
	Position = UDim2.new(1, -146, 0, 0), Size = UDim2.fromOffset(112, 28),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
local diffArrow = UI.label(diffRow, "v", 0, 0, 28, 28, {
	Position = UDim2.new(1, -28, 0, 0), Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = ROWHL, BackgroundTransparency = 0,
	TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = WHITE })
local diffOptions = {}
local diffOpen = false
local diffBackdrop = UI.frame(lobbyFrame, 10, 70, nil, 182, {
	Size = UDim2.new(1, -20, 0, 182), BackgroundColor3 = HEAD,
	BorderSizePixel = 0, Visible = false, ZIndex = 19, Active = true })
local function setDiffDropdown(open)
	diffOpen = open == true
	diffArrow.Text = diffOpen and "^" or "v"
	root.Size = UDim2.fromOffset(ROOT_W, diffOpen and 320 or 224)
	fitScale()
	diffBackdrop.Visible = diffOpen
	for _, option in ipairs(diffOptions) do option.Visible = diffOpen end
end
closeVoteDropdown = function() setDiffDropdown(false) end
for i, name in ipairs({ "Easy", "Normal", "Hard", "Extreme", "Legend", "Fever" }) do
	local option = UI.button(lobbyFrame, 10, 42 + i * 30, 260, 28, {
		Size = UDim2.new(1, -20, 0, 28), Visible = false,
		BackgroundColor3 = configState.Lobby.Difficulty == name and ROWHL or HEAD,
		BorderSizePixel = 0, ZIndex = 20, Active = true, AutoButtonColor = false })
	UI.new("UIStroke", option, { Color = LINE, Thickness = 1 })
	UI.frame(option, 10, 11, 6, 6, {
		BackgroundColor3 = WHITE, Visible = configState.Lobby.Difficulty == name, ZIndex = 21 })
	UI.label(option, string.upper(name), 26, 0, 160, 28, {
		Size = UDim2.new(1, -36, 1, 0), ZIndex = 21,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = configState.Lobby.Difficulty == name and WHITE or GREY })
	table.insert(State.connections, option.Activated:Connect(function()
		configState.Lobby.Difficulty = name
		diffValue.Text = name
		for j, other in ipairs(diffOptions) do
			local selected = ({ "Easy", "Normal", "Hard", "Extreme", "Legend", "Fever" })[j] == name
			other.BackgroundColor3 = selected and ROWHL or HEAD
			other:FindFirstChildOfClass("Frame").Visible = selected
			other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
		end
		setDiffDropdown(false)
		saveConfig(true)
		local network = ReplicatedStorage:FindFirstChild("Shared")
		network = network and network:FindFirstChild("Services")
		network = network and network:FindFirstChild("Network")
		local remote = network and network:FindFirstChild("SetDifficulty")
		if remote then pcall(function() remote:FireServer(name) end) end
	end))
	table.insert(diffOptions, option)
end
table.insert(State.connections, diffRow.Activated:Connect(function()
	setDiffDropdown(not diffOpen)
end))
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if not diffOpen or not root.Visible or not lobbyFrame.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 8 or relX > 216 or relY < 72 or relY > 284 then
		setDiffDropdown(false)
	end
end))
UI.toggle(lobbyFrame, "AUTO JOIN", 74, configState.Lobby.AutoJoin, { onSet = function(on)
	configState.Lobby.AutoJoin = on
	State.sitOutSent = false
	saveConfig(true)
end })
UI.toggle(lobbyFrame, "AUTO VOTE", 100, configState.Lobby.AutoVote, { onSet = function(on)
	configState.Lobby.AutoVote = on
	saveConfig(true)
end })
local shortestBtn = UI.button(lobbyFrame, 10, 128, 98, 28, { Text = "SHORTEST", BorderSizePixel = 0, Active = true, AutoButtonColor = false })
local popularBtn = UI.button(lobbyFrame, 116, 128, 98, 28, { Text = "MOST VOTED", BorderSizePixel = 0, Active = true, AutoButtonColor = false })
local function refreshVoteMode()
	shortestBtn.BackgroundColor3 = configState.Lobby.VoteMode == "SHORTEST" and WHITE or HEAD
	shortestBtn.TextColor3 = configState.Lobby.VoteMode == "SHORTEST" and DARK or WHITE
	popularBtn.BackgroundColor3 = configState.Lobby.VoteMode == "MOST VOTED" and WHITE or HEAD
	popularBtn.TextColor3 = configState.Lobby.VoteMode == "MOST VOTED" and DARK or WHITE
end
table.insert(State.connections, shortestBtn.Activated:Connect(function()
	configState.Lobby.VoteMode = "SHORTEST"
	refreshVoteMode()
	saveConfig(true)
end))
table.insert(State.connections, popularBtn.Activated:Connect(function()
	configState.Lobby.VoteMode = "MOST VOTED"
	refreshVoteMode()
	saveConfig(true)
end))
refreshVoteMode()
local function syncDifficulty()
	local name = LocalPlayer:GetAttribute("ShowDifficulty")
	if not ({ Easy = true, Normal = true, Hard = true, Extreme = true, Legend = true, Fever = true })[name] then return end
	configState.Lobby.Difficulty = name
	diffValue.Text = name
	for j, other in ipairs(diffOptions) do
		local selected = ({ "Easy", "Normal", "Hard", "Extreme", "Legend", "Fever" })[j] == name
		other.BackgroundColor3 = selected and ROWHL or HEAD
		other:FindFirstChildOfClass("Frame").Visible = selected
		other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
	end
end
syncDifficulty()
table.insert(State.connections, LocalPlayer:GetAttributeChangedSignal("ShowDifficulty"):Connect(syncDifficulty))

local vim = nil
pcall(function() vim = game:GetService("VirtualInputManager") end)
local contextActionService = game:GetService("ContextActionService")

local function tryCallFunction(lane, down)
	local key = (State.laneKeys or DEFAULT_LANE_KEYS)[lane]
	local inputState = down and Enum.UserInputState.Begin or Enum.UserInputState.End
	if State.callRoute ~= "captured" then
		local fake = {
			KeyCode = key,
			UserInputType = Enum.UserInputType.Keyboard,
			UserInputState = inputState,
		}
		local ok = pcall(function()
			contextActionService:CallFunction("DanceLanes", inputState, fake)
		end)
		if ok then
			if State.callRoute ~= "fake" then
				State.callRoute = "fake"
			end
			return true
		end
		if State.callRoute == "fake" then
			State.callRoute = false
			return "proven-error"
		end
	end
	local captured = State.capturedInputs[key]
	if captured and captured.KeyCode ~= key then
		State.capturedInputs[key] = nil
		captured = nil
	end
	if captured then
		local ok = pcall(function()
			contextActionService:CallFunction("DanceLanes", inputState, captured)
		end)
		if ok then
			if State.callRoute ~= "captured" then
				State.callRoute = "captured"
			end
			return true
		end
		if State.callRoute == "captured" then
			State.callRoute = false
			return "proven-error"
		end
		State.callRoute = false
		return false
	end
	return false
end

local function sendKey(lane, down)
	if State.callRoute ~= false then
		local callResult = tryCallFunction(lane, down)
		if callResult == true then return true end
		if callResult == "proven-error" then return false end
	end
	if not vim then return false end
	local ok = pcall(function()
		vim:SendKeyEvent(down, (State.laneKeys or DEFAULT_LANE_KEYS)[lane], false, game)
	end)
	return ok
end

table.insert(State.connections, UserInputService.InputBegan:Connect(function(input)
	local key = input.KeyCode
	if key == Enum.KeyCode.Unknown then return end
	local isLaneKey = false
	for _, candidate in ipairs(State.laneKeys or DEFAULT_LANE_KEYS) do
		if candidate == key then
				isLaneKey = true
				break
			end
	end
	if not isLaneKey then
		for _, candidate in ipairs(DEFAULT_LANE_KEYS) do
			if candidate == key then
				isLaneKey = true
				break
			end
		end
	end
	if isLaneKey then
		State.capturedInputs[key] = input
	end
end))

local function releaseLane(lane)
	if State.laneDown[lane] ~= nil then
		State.laneDown[lane] = nil
		sendKey(lane, false)
	end
end

local function releaseAll()
	for lane = 1, 4 do releaseLane(lane) end
	table.clear(State.releases)
end

local function pressLaneKey(lane)
	if State.laneDown[lane] ~= nil then
		releaseLane(lane)
	end
	State.tokenSeq += 1
	State.laneDown[lane] = State.tokenSeq
	local ok = sendKey(lane, true)
	if not ok then State.laneDown[lane] = nil end
	return State.tokenSeq, ok
end

local function scheduleRelease(lane, token, atSongTime)
	table.insert(State.releases, { lane = lane, token = token, at = atSongTime })
end

local function setMode(on, userAction)
	State.toggles.PERFECT = on == true
	configState.AutoPlay = State.toggles.PERFECT
	if userAction then saveConfig(true) end
	if toggleVisual then
		toggleVisual(State.toggles.PERFECT, false)
	end
	releaseAll()
	State.guardOkAt = os.clock()
	if not State.toggles.PERFECT then
		return
	end
	if State.refreshLaneKeys then State.refreshLaneKeys() end
	if State.lastSongTime and State.lastSongTime > 0 then
		State.preJudgedBefore = math.max(State.preJudgedBefore, State.lastSongTime + 0.03)
	end
end
toggleVisual = UI.toggle(mainFrame, "AUTO PLAY", 42, configState.AutoPlay,
	{ onSet = function(v) setMode(v, true) end })
local dropdownOpen = false
local rangeRow = nil
local presetRow = UI.button(mainFrame, 10, 70, 260, 28, {
	Size = UDim2.new(1, -20, 0, 28), BackgroundColor3 = HEAD, BorderSizePixel = 0, Active = true, AutoButtonColor = false })
UI.new("UIStroke", presetRow, { Color = LINE, Thickness = 1 })
UI.label(presetRow, "PRESET", 10, 0, 70, 28, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local presetValue = UI.label(presetRow, configState.Preset, 0, 0, 120, 28, {
	Position = UDim2.new(1, -146, 0, 0), Size = UDim2.fromOffset(112, 28),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
local presetArrow = UI.label(presetRow, "v", 0, 0, 28, 28, {
	Position = UDim2.new(1, -28, 0, 0), Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = ROWHL, BackgroundTransparency = 0,
	TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = WHITE })
local presetOptions = {}
local presetShadow = nil
local presetMarkers = {}
local function setDropdown(open)
	dropdownOpen = open == true
	presetArrow.Text = dropdownOpen and "^" or "v"
	root.Size = UDim2.fromOffset(ROOT_W,
		(configState.Preset == "SCORE" and not dropdownOpen) and 208 or ROOT_H)
	fitScale()
	for _, option in ipairs(presetOptions) do
		option.Visible = dropdownOpen
	end
	if presetShadow then presetShadow.Visible = dropdownOpen end
end
presetShadow = UI.frame(mainFrame, 10, 98, nil, 124, {
	Size = UDim2.new(1, -20, 0, 124), BackgroundColor3 = HEAD,
	BorderSizePixel = 0, Visible = false, ZIndex = 19, Active = true })
for i, name in ipairs({ "FLAWLESS", "HUMANIZE", "CUSTOM", "SCORE" }) do
	local option = UI.button(mainFrame, 10, 70 + i * 30, 260, 28, {
		Size = UDim2.new(1, -20, 0, 28), Visible = false,
		BackgroundColor3 = configState.Preset == name and ROWHL or HEAD, BorderSizePixel = 0, ZIndex = 20, Active = true, AutoButtonColor = false })
	UI.new("UIStroke", option, { Color = LINE, Thickness = 1 })
	local marker = UI.frame(option, 10, 11, 6, 6, {
		BackgroundColor3 = WHITE, Visible = configState.Preset == name, ZIndex = 21 })
	UI.label(option, name, 26, 0, 160, 28, {
		Size = UDim2.new(1, -36, 1, 0), ZIndex = 21,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = configState.Preset == name and WHITE or GREY })
	option.MouseEnter:Connect(function()
		if configState.Preset ~= name then
			option.BackgroundColor3 = ROWHL
		end
	end)
	option.MouseLeave:Connect(function()
		option.BackgroundColor3 = configState.Preset == name and ROWHL or HEAD
	end)
	option.Activated:Connect(function()
		configState.Preset = name
		presetValue.Text = name
		for j, other in ipairs(presetOptions) do
			local selected = ({ "FLAWLESS", "HUMANIZE", "CUSTOM", "SCORE" })[j] == name
			other.BackgroundColor3 = selected and ROWHL or HEAD
			presetMarkers[j].Visible = selected
			other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
		end
		setDropdown(false)
		if refreshSlidersHook then refreshSlidersHook() end
		State.lastSliderValue = nil
		if State.reassignTargets then State.reassignTargets() end
		saveConfig(true)
	end)
	table.insert(presetOptions, option)
	table.insert(presetMarkers, marker)
end
presetRow.Activated:Connect(function()
	setDropdown(not dropdownOpen)
end)
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if not dropdownOpen or not root.Visible then
		return
	end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 8 or relX > 216 or relY < 100 or relY > 254 then
		setDropdown(false)
	end
end))
local settingSliders = {}
local function currentParams()
	if configState.Preset == "CUSTOM" or configState.Preset == "SCORE" then
		return configState.Custom
	end
	return LOGIC.PRESETS[configState.Preset]
end
local function refreshPresetVisual()
	presetValue.Text = configState.Preset
	for j, other in ipairs(presetOptions) do
		local selected = ({ "FLAWLESS", "HUMANIZE", "CUSTOM", "SCORE" })[j] == configState.Preset
		other.BackgroundColor3 = selected and ROWHL or HEAD
		presetMarkers[j].Visible = selected
		other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
	end
end
local function refreshSliders()
	local params = currentParams()
	local isTarget = configState.Preset == "SCORE"
	root.Size = UDim2.fromOffset(ROOT_W, (isTarget and not dropdownOpen) and 208 or ROOT_H)
	if rangeRow then
		rangeRow.label.Visible = isTarget
		rangeRow.value.Visible = isTarget
		rangeRow.slider.track.Visible = isTarget
		if isTarget then
			rangeRow.slider.set((configState.Target.Min - 50) / 50, (configState.Target.Max - 50) / 50)
			rangeRow.value.Text = configState.Target.Min .. "-" .. configState.Target.Max .. "%"
		end
	end
	fitScale()
	for _, setting in ipairs(settingSliders) do
		setting.labelLabel.Visible = not isTarget
		setting.valueLabel.Visible = not isTarget
		setting.slider.track.Visible = not isTarget
		local value = params[setting.key]
		setting.slider.set((value - setting.min) / (setting.max - setting.min))
		setting.valueLabel.Text = setting.format(value)
	end
end
local function makeSetting(label, y, key, minValue, maxValue, format)
	local labelLabel = UI.label(mainFrame, label, 10, y, 44, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	local valueLabel = UI.label(mainFrame, "", 0, y, 44, 24, {
		Position = UDim2.new(1, -54, 0, y), Size = UDim2.fromOffset(44, 24),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
	local entry = {
		key = key, min = minValue, max = maxValue, format = format,
		labelLabel = labelLabel, valueLabel = valueLabel }
	local params = currentParams()
	local slider = UI.slider(mainFrame, 54, y, 112, (params[key] - minValue) / (maxValue - minValue),
		{ scale = function() return rootScale.Scale end }, function(rel)
			if dropdownOpen then
				return
			end
			local value = math.floor(entry.min + rel * (entry.max - entry.min) + 0.5)
			if configState.Preset == "SCORE" then
				return
			end
			if configState.Preset ~= "CUSTOM" then
				local base = LOGIC.PRESETS[configState.Preset]
				configState.Custom = { Great = base.Great, Good = base.Good, Jitter = base.Jitter, Offset = base.Offset }
				configState.Preset = "CUSTOM"
				refreshPresetVisual()
				refreshSliders()
			end
			configState.Custom[entry.key] = value
			valueLabel.Text = format(value)
			if State.lastSliderValue ~= entry.key .. value then
				State.lastSliderValue = entry.key .. value
				if State.reassignTargets then State.reassignTargets() end
			end
			saveConfig(true)
		end)
	entry.slider = slider
	table.insert(settingSliders, entry)
end
makeSetting("GREAT", 108, "Great", 0, 30, function(v) return v .. "%" end)
makeSetting("GOOD", 136, "Good", 0, 15, function(v) return v .. "%" end)
makeSetting("JITTER", 164, "Jitter", 0, 30, function(v) return v .. "ms" end)
makeSetting("OFFSET", 192, "Offset", -30, 30, function(v) return (v > 0 and "+" or "") .. v .. "ms" end)
local rangeLabel = UI.label(mainFrame, "RANGE", 10, 108, 44, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, Visible = false })
local rangeValue = UI.label(mainFrame, "", 0, 108, 44, 24, {
	Position = UDim2.new(1, -54, 0, 108), Size = UDim2.fromOffset(44, 24),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, Visible = false })
local rangeSlider = UI.rangeSlider(mainFrame, 54, 108, 112,
	(configState.Target.Min - 50) / 50, (configState.Target.Max - 50) / 50,
	{ scale = function() return rootScale.Scale end }, function(lo, hi)
		if dropdownOpen then return end
		configState.Target.Min = math.floor(50 + lo * 50 + 0.5)
		configState.Target.Max = math.floor(50 + hi * 50 + 0.5)
		rangeValue.Text = configState.Target.Min .. "-" .. configState.Target.Max .. "%"
		saveConfig(true)
	end)
rangeSlider.track.Visible = false
rangeRow = { label = rangeLabel, value = rangeValue, slider = rangeSlider }
refreshSliders()
refreshSlidersHook = refreshSliders
function State.cleanup()
	if not State.alive then
		return
	end
	State.alive = false
	saveConfig()
	releaseAll()
	for _, c in ipairs(State.connections) do pcall(function() c:Disconnect() end) end
	if gui then pcall(function() gui:Destroy() end) end
end
gui.Destroying:Connect(function()
	if State.alive then
		State.cleanup()
	end
end)
closeBtn.Activated:Connect(function()
	State.cleanup()
end)
minBtn.Activated:Connect(function()
	iconBtn.Position = root.Position
	root.Visible = false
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
		root.Position = iconBtn.Position
		iconBtn.Visible = false
		root.Visible = true
		fitScale()
	end
end)
local function makeDraggable(handle, target)
	local active, dragStart, frameStart = nil, nil, nil
	handle.InputBegan:Connect(function(inp)
		if active then
			return
		end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
	end)
	table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
		if not active then
			return
		end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil
			return
		end
		local sameTouch = inp == active
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if not sameTouch and not mouseMove then
			return
		end
		local d = inp.Position - dragStart
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then
			active = nil
		end
	end))
	table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(iconBtn, iconBtn)
local panelDrag = nil
local panelDragStart = nil
local panelFrameStart = nil
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if panelDrag or not root.Visible then
		return
	end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 0 or relX > ROOT_W or relY < 0 or relY > root.AbsoluteSize.Y / rootScale.Scale then
		return
	end
	if relY >= 36 and relY <= 132 and relX >= 8 and relX <= 216 then
		return
	end
	if dropdownOpen and relY >= 132 and relY <= 254 and relX >= 8 and relX <= 216 then
		return
	end
	if relY >= 72 and relY <= 284 and relX >= 8 and relX <= 216 then
		return
	end
	if relY < 34 and relX >= 162 then
		return
	end
	panelDrag = inp
	panelDragStart = inp.Position
	panelFrameStart = root.Position
end))
table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
	if not panelDrag then
		return
	end
	if panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		panelDrag = nil
		return
	end
	local sameTouch = inp == panelDrag
	local mouseMove = panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and inp.UserInputType == Enum.UserInputType.MouseMovement
	if not sameTouch and not mouseMove then
		return
	end
	local d = inp.Position - panelDragStart
	local vp = gui.AbsoluteSize
	local maxX = math.max(0, vp.X - root.AbsoluteSize.X)
	local maxY = math.max(0, vp.Y - root.AbsoluteSize.Y)
	root.Position = UDim2.fromOffset(
		math.clamp(panelFrameStart.X.Offset + d.X, 0, maxX),
		math.clamp(panelFrameStart.Y.Offset + d.Y, 0, maxY))
end))
table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
	if inp == panelDrag then
		panelDrag = nil
	end
end))
table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
	panelDrag = nil
end))
table.insert(State.connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))
fitScale()
table.insert(State.connections, UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
			fitScale()
		else
			root.Visible = not root.Visible
		end
	end
end))
if configState.AutoPlay then
	setMode(true)
end


local Config, DanceUtil = nil, nil
task.spawn(function()
	local shared = ReplicatedStorage:WaitForChild("Shared", 15)
	if not State.alive then return end
	local services = shared and shared:WaitForChild("Services", 15)
	if not State.alive then return end
	if not services then
		return
	end
	local configMod = services:WaitForChild("Config", 10)
	local danceUtilMod = services:WaitForChild("DanceUtil", 10)
	if not State.alive then return end
	if not configMod or not danceUtilMod then
		return
	end
	local okC, resC = pcall(require, configMod)
	if not okC or type(resC) ~= "table" then
		return
	end
	Config = resC
	if Config.Dance == nil or Config.Songs == nil then
		pcall(function() Config.OnInitialized() end)
	end
	local okD, resD = pcall(require, danceUtilMod)
	if not okD or type(resD) ~= "table" or type(resD.BuildChart) ~= "function" then
		return
	end
	DanceUtil = resD
	if not Config.Dance or not Config.Songs or not Config.Songs.ById then
		return
	end
	State.modulesReady = true
end)

local KEY_LABEL_TO_CODE = {
	["←"] = Enum.KeyCode.Left, ["↓"] = Enum.KeyCode.Down,
	["↑"] = Enum.KeyCode.Up, ["→"] = Enum.KeyCode.Right,
	[";"] = Enum.KeyCode.Semicolon, ["'"] = Enum.KeyCode.Quote,
	[","] = Enum.KeyCode.Comma, ["."] = Enum.KeyCode.Period,
	["["] = Enum.KeyCode.LeftBracket, ["]"] = Enum.KeyCode.RightBracket,
	["-"] = Enum.KeyCode.Minus, ["="] = Enum.KeyCode.Equals,
	["Space"] = Enum.KeyCode.Space,
	["LShift"] = Enum.KeyCode.LeftShift, ["RShift"] = Enum.KeyCode.RightShift,
	["1"] = Enum.KeyCode.One, ["2"] = Enum.KeyCode.Two, ["3"] = Enum.KeyCode.Three,
	["4"] = Enum.KeyCode.Four, ["5"] = Enum.KeyCode.Five, ["6"] = Enum.KeyCode.Six,
	["7"] = Enum.KeyCode.Seven, ["8"] = Enum.KeyCode.Eight, ["9"] = Enum.KeyCode.Nine,
	["0"] = Enum.KeyCode.Zero,
}
function State.refreshLaneKeys()
	if not State.highway then return end
	local keys, seen = {}, {}
	local keysOk = true
	for i = 1, 4 do
		local label = State.highway:FindFirstChild("Key" .. i)
		local text = label and label.Text or ""
		local code = KEY_LABEL_TO_CODE[text]
		if not code and #text == 1 and text:match("[A-Z]") then
			code = Enum.KeyCode[text]
		end
		if not code or seen[code] then
			keysOk = false
			break
		end
		seen[code] = true
		keys[i] = code
	end
	State.laneKeys = keysOk and keys or DEFAULT_LANE_KEYS
end

task.spawn(function()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
	if not State.alive then return end
	local danceUi = playerGui and playerGui:WaitForChild("DanceUI", 30)
	if not State.alive then return end
	local highway = danceUi and danceUi:WaitForChild("Highway", 15)
	if not State.alive then return end
	if not highway then
		return
	end
	State.highway = highway
	State.refreshLaneKeys()
	local scoreCard = highway:FindFirstChild("ScoreCard") or (danceUi and danceUi:FindFirstChild("ShowBar") and danceUi.ShowBar:FindFirstChild("ScoreCard"))
	if not State.alive then return end
	if scoreCard then State.accuracyLabel = scoreCard:FindFirstChild("Accuracy") end
	State.refreshLaneKeys()
end)

local function amIDancing()
	local character = LocalPlayer.Character
	return character ~= nil
		and character:GetAttribute("IsDancing") == true
		and LocalPlayer:GetAttribute("InCrew") == true
end

local function readFrame()
	if not State.danceState then
		State.danceState = ReplicatedStorage:FindFirstChild("DanceState")
		if not State.danceState then return nil end
	end
	local ds = State.danceState
	local songId = ds:GetAttribute("SongId")
	local song = songId and Config and Config.Songs.ById[songId] or nil
	return {
		phase = ds:GetAttribute("Phase") or "Waiting",
		round = ds:GetAttribute("Round") or 0,
		songId = songId,
		song = song,
		songStart = ds:GetAttribute("SongStart"),
		playTime = ds:GetAttribute("PlayTime") or (Config and Config.Dance.Round.PlayTime) or 105,
	}
end

local function readSolos(frame)
	local sections, mine = {}, {}
	if not frame.song then return sections, mine end
	local perSong = Config.Dance.Solo.PerSong or 2
	for i = 1, perSong do
		local child = State.danceState:FindFirstChild("Solo" .. i)
		local section = child and child:GetAttribute("Section")
		if child and section ~= nil and child:GetAttribute("Round") == frame.round then
			table.insert(sections, section)
			if child.Value ~= nil and child.Value == LocalPlayer.Character then
				mine[section] = true
			end
		end
	end
	return sections, mine
end

local function gauss()
	local u1 = math.max(math.random(), 1e-9)
	local u2 = math.random()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local function buildChart(frame)
	local sections, mine = readSolos(frame)
	local difficultyName = LocalPlayer:GetAttribute("ShowDifficulty")
	local touchChart = LocalPlayer:GetAttribute("ShowTouchChart") == true
	local ok, chart = pcall(DanceUtil.BuildChart, frame.song, frame.playTime, sections, mine, difficultyName, touchChart)
	if not ok or type(chart) ~= "table" then
		State.chart = nil
		return false
	end
	local drift = 0
	local windowScale = DanceUtil.GetDifficulty(difficultyName).WindowScale or 1
	local presetParams = (configState.Preset == "CUSTOM" or configState.Preset == "SCORE") and configState.Custom or LOGIC.PRESETS[configState.Preset]
	local nextSameLane = {}
	for i = #chart, 1, -1 do
		local note = chart[i]
		if not note.IsTail then
			note.NextSameLaneTime = nextSameLane[note.Lane]
			nextSameLane[note.Lane] = note.Time
		end
	end
	local prevSameLane = {}
	for _, note in ipairs(chart) do
		if not note.IsTail then
			note.PrevSameLaneTime = prevSameLane[note.Lane]
			prevSameLane[note.Lane] = note.Time
		end
	end
	for _, note in ipairs(chart) do
		if not note.IsTail then
			drift = LOGIC.nextDrift(drift, gauss())
		end
		local prevGap = note.PrevSameLaneTime and (note.Time - note.PrevSameLaneTime) or nil
		local nextGap = note.NextSameLaneTime and (note.NextSameLaneTime - note.Time) or nil
		note.Drift = drift
		if configState.Preset == "SCORE" then
			note.TargetDelta = nil
			note.TargetWeight = nil
		else
			note.TargetDelta = LOGIC.presetTarget(configState.Preset, presetParams, drift, gauss(),
				math.random(), math.random() < 0.5 and -1 or 1,
				windowScale, prevGap, nextGap)
		end
	end
	local character = LocalPlayer.Character
	local joinedAt = character and character:GetAttribute("JoinedAt")
	local songTimeNow = LOGIC.songTime(workspace:GetServerTimeNow(), frame.songStart, Config.Dance.Notes.AudioLatency) or -math.huge
	local threshold = math.max(songTimeNow + 0.11,
		type(joinedAt) == "number" and joinedAt or -math.huge, State.preJudgedBefore)
	State.preJudgedBefore = threshold
	State.chart = chart
	State.ptr = 1
	while State.ptr <= #chart and chart[State.ptr].StartTime < threshold do
		State.ptr += 1
	end
	local pressTotal, tailTotal = 0, 0
	for i = State.ptr, #chart do
		if chart[i].IsTail then tailTotal += 1 else pressTotal += 1 end
	end
	for i = 1, State.ptr - 1 do
		if chart[i].IsTail then chart[i].TargetCounted = true end
	end
	local joinedKey = tostring(frame.songStart) .. ":" .. tostring(joinedAt)
	local oldPlan = State.targetPlan
	if oldPlan and oldPlan.joinedKey == joinedKey then
		oldPlan.remainingPress = pressTotal
		oldPlan.remainingTails = tailTotal
		oldPlan.totalJudged = oldPlan.pressedDone + oldPlan.tailsDone + (oldPlan.pendingDrop or 0) + pressTotal + tailTotal
		oldPlan.projectedWeight = oldPlan.expectedDoneWeight
		oldPlan.windowScale = windowScale
	else
		local judgedBefore, pressBefore, tailBefore, futureDrop = 0, 0, 0, 0
		for i = 1, State.ptr - 1 do
			local entry = chart[i]
			if type(joinedAt) ~= "number" or entry.StartTime >= joinedAt + 0.1 then
				if entry.Time < songTimeNow then
					judgedBefore += 1
					if entry.IsTail then tailBefore += 1 else pressBefore += 1 end
				else
					futureDrop += 1
				end
			end
		end
		local weightBefore = judgedBefore
		if judgedBefore > 0 and State.accuracyLabel then
			local acc = tonumber((State.accuracyLabel.Text or ""):match("([%d%.]+)"))
			if acc then weightBefore = acc / 100 * judgedBefore end
		end
		State.targetPlan = {
			songStart = frame.songStart, joinedKey = joinedKey,
			totalJudged = judgedBefore + futureDrop + pressTotal + tailTotal,
			remainingPress = pressTotal, remainingTails = tailTotal,
			pressedDone = pressBefore, tailsDone = tailBefore,
			expectedDoneWeight = weightBefore, projectedWeight = weightBefore,
			windowScale = windowScale, pendingDrop = futureDrop, pendingUntil = threshold,
		}
	end
	State.refreshLaneKeys()
	return true
end

task.spawn(function()
	local lastJoin, lastVote, voteSince, lastVoteKey = 0, 0, nil, nil
	while State.alive do
		task.wait(0.25)
		if State.modulesReady and (configState.Lobby.AutoJoin or configState.Lobby.AutoVote) then
			local frame = readFrame()
			local network = ReplicatedStorage:FindFirstChild("Shared")
			network = network and network:FindFirstChild("Services")
			network = network and network:FindFirstChild("Network")
			if frame and network then
				if configState.Lobby.AutoJoin and not amIDancing()
					and os.clock() - lastJoin >= 1 then
					if not State.sitOutSent then
						local sitOut = network:FindFirstChild("SetSitOut")
						if sitOut then
							State.sitOutSent = true
							pcall(function() sitOut:FireServer(false) end)
						end
					end
					local ds = State.danceState
					local musicTime = frame.songStart and (workspace:GetServerTimeNow() - frame.songStart) or -999
					if ds and ds:GetAttribute("SoloActive") == nil and frame.song
						and (frame.phase == "Lineup" or frame.phase == "Playing")
						and ds:GetAttribute("JoinOpen") == true
						and musicTime <= frame.playTime - Config.Dance.Crew.JoinMinLeft - 0.5 then
						local join = network:FindFirstChild("JoinDance")
						if join then
							lastJoin = os.clock()
							pcall(function() join:FireServer() end)
						end
					end
				end
				if configState.Lobby.AutoVote and frame.phase == "Vote" and State.danceState then
					voteSince = voteSince or os.clock()
					local options = string.split(State.danceState:GetAttribute("VoteOptions") or "", ",")
					local best, bestScore = nil, nil
					for i, id in ipairs(options) do
						local song = Config.Songs.ById[id]
						if song then
							local score
							if configState.Lobby.VoteMode == "MOST VOTED" then
								score = -(State.danceState:GetAttribute("Votes" .. i) or 0)
							else
								score = (song.Bpm or 999) / (song.NoteStep or 1)
							end
							if not bestScore or score < bestScore then
								best, bestScore = i, score
							end
						end
					end
					local totalVotes = 0
					for i = 1, #options do
						totalVotes += State.danceState:GetAttribute("Votes" .. i) or 0
					end
					local ready = configState.Lobby.VoteMode ~= "MOST VOTED"
						or totalVotes > 0 or os.clock() - voteSince >= 5
					local key = table.concat(options, ",") .. ":" .. tostring(best)
					if best and ready and key ~= lastVoteKey and os.clock() - lastVote >= 0.25 then
						local vote = network:FindFirstChild("VoteSong")
						if vote then
							lastVote, lastVoteKey = os.clock(), key
							pcall(function() vote:FireServer(best) end)
						end
					end
				else
					voteSince, lastVoteKey = nil, nil
				end
			end
		end
	end
end)

function State.reassignTargets()
	if not State.chart or not State.targetPlan then return end
	local params = (configState.Preset == "CUSTOM" or configState.Preset == "SCORE")
		and configState.Custom or LOGIC.PRESETS[configState.Preset]
	local remaining = 0
	for i = State.ptr, #State.chart do
		local note = State.chart[i]
		if not note.IsTail and not note.Processed then
			remaining += 1
			note.TargetWeight = nil
			if configState.Preset == "SCORE" then
				note.TargetDelta = nil
			else
				local prevGap = note.PrevSameLaneTime and (note.Time - note.PrevSameLaneTime) or nil
				local nextGap = note.NextSameLaneTime and (note.NextSameLaneTime - note.Time) or nil
				note.TargetDelta = LOGIC.presetTarget(configState.Preset, params, note.Drift or 0,
					gauss(), math.random(), math.random() < 0.5 and -1 or 1,
					State.targetPlan.windowScale, prevGap, nextGap)
			end
		end
	end
	State.targetPlan.remainingPress = remaining
	State.targetPlan.projectedWeight = State.targetPlan.expectedDoneWeight
end

table.insert(State.connections, RunService.Heartbeat:Connect(function(dt)
	if not State.alive then return end
	if dt > 0 and dt < 0.25 then
		State.frameEma = State.frameEma * 0.9 + dt * 0.1
	end
	if not State.modulesReady then return end
	local frame = readFrame()
	if not frame then return end

	if (State.lastPhase == "Playing" or State.lastPhase == "Lineup")
		and frame.phase ~= "Playing" and frame.phase ~= "Lineup" then
		releaseAll()
	end
	State.lastPhase = frame.phase

	if not frame.song or type(frame.songStart) ~= "number" then
		if State.chartKey ~= nil then
			State.chartKey = nil
			State.chart = nil
			releaseAll()
		end
		return
	end

	local character = LocalPlayer.Character
	local joinedAt = character and character:GetAttribute("JoinedAt")
	local sections, mine = readSolos(frame)
	local soloKey = {}
	for _, section in ipairs(sections) do
		table.insert(soloKey, section .. (mine[section] and ":me" or ":-"))
	end
	local key = table.concat({
		tostring(frame.songStart), tostring(joinedAt),
		tostring(LocalPlayer:GetAttribute("ShowDifficulty")),
		tostring(LocalPlayer:GetAttribute("ShowTouchChart")),
		table.concat(soloKey, "|"),
	}, "|")
	if key ~= State.chartKey and os.clock() >= State.chartRetryAt then
		local newSong = State.songStartSeen ~= frame.songStart
		if newSong then
			State.songStartSeen = frame.songStart
			State.preJudgedBefore = -math.huge
			State.lastFall = nil
		end
		if buildChart(frame) then
			State.chartKey = key
		else
			State.chartRetryAt = os.clock() + 1
		end
	end
	local songTime = LOGIC.songTime(workspace:GetServerTimeNow(), frame.songStart, Config.Dance.Notes.AudioLatency)
	if not songTime then return end
	State.lastSongTime = songTime

	for i = #State.releases, 1, -1 do
		local rel = State.releases[i]
		if songTime >= rel.at then
			table.remove(State.releases, i)
			if State.laneDown[rel.lane] == rel.token then
				releaseLane(rel.lane)
			end
		end
	end

	if not State.chart then return end
	local fellAtEarly = character and character:GetAttribute("FellAt")
	if type(fellAtEarly) == "number" then
		local fallCfgEarly = Config.Dance.Fall
		local fallTotalEarly = fallCfgEarly.FallTime + fallCfgEarly.LieTime + fallCfgEarly.GetUpTime
		local nowEarly = workspace:GetServerTimeNow()
		if fellAtEarly - 1 <= nowEarly and nowEarly <= fellAtEarly + fallTotalEarly + 30 then
			State.lastFall = { start = fellAtEarly - frame.songStart, total = fallTotalEarly, songStart = frame.songStart }
		end
	end

	local modeOn = State.toggles.PERFECT
	if not modeOn then
		State.guardOkAt = os.clock()
		return
	end
	if frame.phase ~= "Playing" and frame.phase ~= "Lineup" then return end
	if songTime < 0 or songTime > frame.playTime then return end
	if not amIDancing() then
		releaseAll()
		return
	end
	if State.guardOkAt > 0 and os.clock() - State.guardOkAt > 0.25 and songTime > 0 then
		State.preJudgedBefore = math.max(State.preJudgedBefore, songTime + 0.11)
	end
	State.guardOkAt = os.clock()
	if os.clock() - State.laneRefreshAt > 2 then
		State.laneRefreshAt = os.clock()
		if State.refreshLaneKeys then State.refreshLaneKeys() end
		if not State.accuracyLabel or not State.accuracyLabel.Parent then
			local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
			local danceUi = playerGui and playerGui:FindFirstChild("DanceUI")
			local scoreCard = danceUi and (danceUi:FindFirstChild("ScoreCard") or (danceUi:FindFirstChild("ShowBar") and danceUi.ShowBar:FindFirstChild("ScoreCard")))
			State.accuracyLabel = scoreCard and scoreCard:FindFirstChild("Accuracy") or nil
		end
	end

	local difficulty = DanceUtil.GetDifficulty(LocalPlayer:GetAttribute("ShowDifficulty"))
	local windowScale = difficulty.WindowScale or 1
	local earlyLateWindow = Config.Dance.EarlyLate.Window * windowScale
	local lead = LOGIC.clamp(State.frameEma * 0.9, 0.006, 0.03)
	local safeWindow = math.max(0.05, earlyLateWindow - 0.005)

	local fellAt = character and character:GetAttribute("FellAt")
	if type(fellAt) == "number" then
		local fallCfg = Config.Dance.Fall
		local fallTotal = fallCfg.FallTime + fallCfg.LieTime + fallCfg.GetUpTime
		local now = workspace:GetServerTimeNow()
		if fellAt - 1 <= now and now <= fellAt + fallTotal + 5 then
			State.lastFall = { start = fellAt - frame.songStart, total = fallTotal, songStart = frame.songStart }
		end
	end
	local fallStartSong, fallTotal = nil, nil
	if State.lastFall and State.lastFall.songStart == frame.songStart then
		fallStartSong, fallTotal = State.lastFall.start, State.lastFall.total
	end


	local chart = State.chart
	if State.targetPlan then
		local plan = State.targetPlan
		if plan.pendingDrop and plan.pendingDrop > 0 and songTime >= (plan.pendingUntil or 0) then
			plan.pressedDone += plan.pendingDrop
			plan.pendingDrop = 0
		end
		for _, entry in ipairs(chart) do
			if entry.IsTail and not entry.TargetCounted and entry.Time <= songTime then
				entry.TargetCounted = true
				plan.remainingTails = math.max(0, plan.remainingTails - 1)
				local head = entry.Other
				if head and (LOGIC.isFallSkip(head.StartTime, fallStartSong, fallTotal)
					or head.StartTime < State.preJudgedBefore
					or (head.TargetSkipped and not head.MissJudged)) then
					plan.totalJudged = math.max(0, plan.totalJudged - 1)
				elseif head and head.MissJudged then
					plan.tailsDone += 1
				else
					plan.tailsDone += 1
					plan.expectedDoneWeight += 1
					plan.projectedWeight += 1
				end
			end
		end
	end
	if configState.Preset == "SCORE" and State.targetPlan then
		local plan = State.targetPlan
		local mid = (math.min(configState.Target.Min, configState.Target.Max)
			+ math.max(configState.Target.Min, configState.Target.Max)) / 200
		for i = State.ptr, #chart do
			local upcoming = chart[i]
			if upcoming.Time - songTime > 0.4 then break end
			if upcoming.IsTail then
			elseif not upcoming.Processed and upcoming.TargetDelta == nil and upcoming.StartTime >= State.preJudgedBefore
				and not LOGIC.isFallSkip(upcoming.StartTime, fallStartSong, fallTotal) then
				local actualWeight = plan.projectedWeight
				local judgedEstimate = plan.pressedDone + plan.tailsDone
				if State.accuracyLabel and judgedEstimate >= 10 then
					local acc = tonumber((State.accuracyLabel.Text or ""):match("([%d%.]+)"))
					if acc then
						actualWeight = acc / 100 * judgedEstimate
							+ (plan.projectedWeight - plan.expectedDoneWeight)
					end
				end
				local required = LOGIC.requiredAvg(mid, plan.totalJudged, actualWeight,
					plan.remainingPress, plan.remainingTails)
				local tier = LOGIC.targetTier(required, math.random())
				local prevGap = upcoming.PrevSameLaneTime and (upcoming.Time - upcoming.PrevSameLaneTime) or nil
				local nextGap = upcoming.NextSameLaneTime and (upcoming.NextSameLaneTime - upcoming.Time) or nil
				if tier == "EarlyLate" and ((prevGap and prevGap < 0.35) or (nextGap and nextGap < 0.35)) then
					tier = "Good"
				end
				upcoming.TargetDelta = LOGIC.tierTarget(tier, upcoming.Drift or 0, gauss(),
					math.random() < 0.5 and -1 or 1, plan.windowScale, prevGap, nextGap,
					14, 0)
				upcoming.TargetWeight = LOGIC.TIER_WEIGHT[tier]
				plan.projectedWeight += upcoming.TargetWeight
				plan.remainingPress = math.max(0, plan.remainingPress - 1)
			end
		end
	end
	local function planSkip(note, judgedByGame)
		local plan = State.targetPlan
		if not plan or note.TargetSkipped then return end
		note.TargetSkipped = true
		if note.IsTail then
			if not note.TargetCounted then
				plan.remainingTails = math.max(0, plan.remainingTails - 1)
				plan.totalJudged = math.max(0, plan.totalJudged - 1)
			end
			return
		end
		if note.TargetWeight then
			plan.projectedWeight -= note.TargetWeight
		else
			plan.remainingPress = math.max(0, plan.remainingPress - 1)
		end
		if judgedByGame then
			note.MissJudged = true
			plan.pressedDone += 1
		else
			plan.totalJudged = math.max(0, plan.totalJudged - 1)
		end
	end
	local segment = {}
	for i = State.ptr, math.min(#chart, State.ptr + 24) do
		if not chart[i].IsTail then table.insert(segment, chart[i]) end
	end
	table.sort(segment, function(a, b)
		return a.Time + (a.TargetDelta or 0) < b.Time + (b.TargetDelta or 0)
	end)
	local segmentIndex = 1
	while segmentIndex <= #segment do
		local note = segment[segmentIndex]
		segmentIndex += 1
		if note.Processed then continue end
		if type(joinedAt) == "number" and note.StartTime < joinedAt then
			planSkip(note, false)
			note.Processed = true
			continue
		end
		if LOGIC.isFallSkip(note.StartTime, fallStartSong, fallTotal) then
			planSkip(note, false)
			note.Processed = true
			continue
		end
		if note.StartTime < State.preJudgedBefore then
			planSkip(note, true)
			note.Processed = true
			continue
		end
		local decision = LOGIC.pressDecision(songTime, note.Time, note.TargetDelta or 0, lead, safeWindow)
		if decision == "wait" then continue end
		note.Processed = true
		if decision == "skip-late" then
			planSkip(note, true)
			continue
		end
		local token, pressOk = pressLaneKey(note.Lane)
		if not pressOk then
			planSkip(note, true)
			continue
		end
		if State.targetPlan then
			local weight = note.TargetWeight
			if not weight then
				local magnitude = math.abs(note.TargetDelta or 0) / windowScale
				weight = magnitude <= 0.06 and 1 or magnitude <= 0.11 and 0.8
					or magnitude <= 0.16 and 0.5 or 0.2
			end
			State.targetPlan.pressedDone += 1
			State.targetPlan.expectedDoneWeight += weight
			if not note.TargetWeight then
				State.targetPlan.projectedWeight += weight
				State.targetPlan.remainingPress = math.max(0, State.targetPlan.remainingPress - 1)
			end
		end
		if note.IsHold and note.Other then
			local releaseAt = LOGIC.holdReleaseTime(note.Other.Time, windowScale,
				Config.Dance.Notes.HoldLetGo, math.random() * 0.04, note.NextSameLaneTime)
			scheduleRelease(note.Lane, token, releaseAt)
		else
			scheduleRelease(note.Lane, token, LOGIC.tapReleaseTime(songTime, note.NextSameLaneTime))
		end
	end
	while State.ptr <= #chart and (chart[State.ptr].IsTail or chart[State.ptr].Processed) do
		State.ptr += 1
	end

end))
