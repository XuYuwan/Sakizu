local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.__SAKIZU_SIREN_CLEANUP) == "function" then
	pcall(env.__SAKIZU_SIREN_CLEANUP)
end

local LP = Players.LocalPlayer
local COLORS = {
	Mini = Color3.fromRGB(255, 255, 255),
	Small = Color3.fromRGB(47, 168, 79),
	Medium = Color3.fromRGB(230, 168, 23),
	Large = Color3.fromRGB(224, 49, 49),
	Colossal = Color3.fromRGB(132, 94, 247),
}
local FALLBACK_COLOR = Color3.fromRGB(255, 255, 255)

local state = {
	Name = false,
	Line = false,
	Distance = false,
	Outline = false,
	Offscreen = false,
	MaxDistance = 3000,
	MoveSpeedOn = false,
	MoveSpeed = 16,
	FlySpeed = 50,
	Fly = false,
	Tab = "COMBAT",
	AutoTeleportBonus = false,
	SilentAim = false,
	FOVRadius = 180,
	AutoReload = false,
	NoRecoil = false,
	NoSpread = false,
}

local configPath = "SAKIZU/Config/" .. tostring(game.PlaceId) .. "/configs.json"
pcall(function()
	local info = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
	local gameName = tostring(info and info.Name or ""):gsub("%b[]", ""):gsub("%b()", ""):gsub("[^%w]", "")
	if gameName ~= "" then
		configPath = "SAKIZU/Config/" .. gameName .. "/configs.json"
	end
end)

local lastSavedConfig = nil
local alive = true

local function saveConfig()
	if not alive or not configPath or type(writefile) ~= "function" then
		return
	end
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(state)
	end)
	if not ok or encoded == lastSavedConfig then
		return
	end
	pcall(function()
		if type(makefolder) == "function" and type(isfolder) == "function" then
			if not isfolder("SAKIZU") then makefolder("SAKIZU") end
			if not isfolder("SAKIZU/Config") then makefolder("SAKIZU/Config") end
			local folder = configPath:match("^(.*)/[^/]+$")
			if folder and not isfolder(folder) then makefolder(folder) end
		end
		writefile(configPath, encoded)
		lastSavedConfig = encoded
	end)
end

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade

local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_SIREN_ESP"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local parentOk = false
pcall(function()
	local hosts = {}
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then table.insert(hosts, hui) end
	end
	local playerGui = LP:FindFirstChildOfClass("PlayerGui")
	if playerGui and playerGui ~= hosts[1] then table.insert(hosts, playerGui) end
	for _, host in ipairs(hosts) do
		local old = host:FindFirstChild("SAKIZU_SIREN_ESP")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_SIREN_ESP")
		end
	end
	if hosts[1] then
		gui.Parent = hosts[1]
		parentOk = gui.Parent ~= nil
	end
end)
if not parentOk then return end

if type(isfile) == "function" and type(readfile) == "function" then
	local okFile, exists = pcall(isfile, configPath)
	if okFile and exists then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(readfile(configPath))
		end)
		if ok and type(decoded) == "table" then
			for key, value in pairs(state) do
				if type(decoded[key]) == type(value) then
					state[key] = decoded[key]
				end
			end
			state.MaxDistance = math.clamp(math.floor(state.MaxDistance / 100 + 0.5) * 100, 100, 5000)
			state.FOVRadius = math.clamp(math.floor(state.FOVRadius / 10 + 0.5) * 10, 30, 600)
			state.MoveSpeed = math.clamp(math.floor(state.MoveSpeed + 0.5), 16, 200)
			state.FlySpeed = math.clamp(math.floor(state.FlySpeed + 0.5), 16, 300)
			if state.Tab ~= "COMBAT" and state.Tab ~= "ESP" and state.Tab ~= "PLAYER" then
				state.Tab = "COMBAT"
			end
		end
	end
end

local conns = {}
task.spawn(function()
	while alive do
		task.wait(1)
		if alive then saveConfig() end
	end
end)

local espLayer = Instance.new("Frame")
espLayer.Name = "Layer"
espLayer.BackgroundTransparency = 1
espLayer.BorderSizePixel = 0
espLayer.Size = UDim2.fromScale(1, 1)
espLayer.ZIndex = 1
espLayer.Parent = gui

local originDot = Instance.new("Frame")
originDot.Name = "OriginDot"
originDot.AnchorPoint = Vector2.new(0.5, 0.5)
originDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
originDot.BackgroundTransparency = 0.45
originDot.BorderSizePixel = 0
originDot.Size = UDim2.fromOffset(5, 5)
originDot.Visible = false
originDot.ZIndex = 3
originDot.Parent = espLayer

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
function UI.frame(parent, x, y, w, h, p) return uiBase("Frame", parent, x, y, w, h, { BorderSizePixel = 0 }, p) end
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
	local function set(v)
		if not alive then return end
		on = v == true
		if opts.onSet then opts.onSet(on) end
		accent.Visible = on
		inner.Visible = on
		row.BackgroundTransparency = on and 0 or 1
		box.BackgroundColor3 = on and WHITE or DARK
		stateLbl.Text = on and "ON" or "OFF"
		stateLbl.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
	end
	row.Activated:Connect(function() set(not on) end)
end
function UI.slider(parent, x, y, w, frac, opts, onRel)
	frac = math.clamp(frac or 0, 0, 1)
	local track = UI.button(parent, x, y, w, 24)
	local rail = UI.frame(track, 8, 10, nil, 4,
		{ Size = UDim2.new(1, -16, 0, 4), BackgroundColor3 = ROWHL })
	local fill = UI.frame(rail, nil, nil, nil, nil,
		{ Size = UDim2.fromScale(frac, 1), BackgroundColor3 = WHITE })
	local knob = UI.frame(rail, nil, nil, 8, 14,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(frac, 0, 0.5, 0), BackgroundColor3 = WHITE })
	local function setFrac(f)
		f = math.clamp(f, 0, 1)
		fill.Size = UDim2.fromScale(f, 1)
		knob.Position = UDim2.new(f, 0, 0.5, 0)
	end
	local active = nil
	local shownFrac = frac
	local targetFrac = frac
	local function setFromX(px)
		local inset = 8 * opts.scale()
		local rel = math.clamp((px - track.AbsolutePosition.X - inset) / math.max(1, track.AbsoluteSize.X - inset * 2), 0, 1)
		local f = onRel(rel)
		targetFrac = math.clamp(type(f) == "number" and f or rel, 0, 1)
	end
	table.insert(opts.conns, RunService.RenderStepped:Connect(function(dt)
		if not alive then return end
		if active and active.UserInputType == Enum.UserInputType.MouseButton1 then
			if UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				setFromX(UIS:GetMouseLocation().X)
			else
				active = nil
			end
		end
		if math.abs(targetFrac - shownFrac) > 0.0002 then
			local alpha = 1 - math.exp(-26 * math.min(dt or (1 / 60), 0.05))
			shownFrac = shownFrac + (targetFrac - shownFrac) * alpha
			setFrac(shownFrac)
		elseif shownFrac ~= targetFrac then
			shownFrac = targetFrac
			setFrac(shownFrac)
		end
	end))
	track.InputBegan:Connect(function(inp)
		if not alive or active then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			active = inp
			setFromX(inp.Position.X)
		end
	end)
	table.insert(opts.conns, opts.input.InputChanged:Connect(function(inp)
		if not alive or not active then return end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil
			return
		end
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if inp == active or mouseMove then setFromX(inp.Position.X) end
	end))
	table.insert(opts.conns, opts.input.InputEnded:Connect(function(inp)
		if inp == active then active = nil end
	end))
	table.insert(opts.conns, UIS.WindowFocusReleased:Connect(function() active = nil end))
	return {
		track = track, fill = fill, knob = knob,
		set = function(f)
			f = math.clamp(f or 0, 0, 1)
			targetFrac = f
			shownFrac = f
			setFrac(f)
		end,
	}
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
		Offset = Vector2.new(-1, 0),
	})
	local tween = TweenService:Create(grad,
		TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Offset = Vector2.new(1, 0) })
	tween:Play()
	local footer = UI.label(root, "rscripts.net/@sakizu", nil, nil, nil, 18, {
		Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -24),
		Font = Enum.Font.Code, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = WHITE })
	gui.Destroying:Connect(function() tween:Cancel() end)
	task.spawn(function()
		local target = "rscripts.net/@sakizu"
		local chars = "!<>-_\\/[]{}=+*^?#01"
		while alive do
			for step = 0, #target * 2 do
				if not alive then return end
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
			while alive and os.clock() < holdUntil do task.wait(0.1) end
		end
	end)
end

local ROOT_W = 220
local ROOT_H = 332
local root = UI.frame(gui, 20, 90, ROOT_W, ROOT_H,
	{ BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true, ZIndex = 10 })
local rootScale = UI.new("UIScale", root)
local iconBtn = nil
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(math.min((vp.X - 16) / ROOT_W, (vp.Y - 16) / ROOT_H), 0.5, 1)
		local maxX = math.max(0, vp.X - ROOT_W * rootScale.Scale)
		local maxY = math.max(0, vp.Y - ROOT_H * rootScale.Scale)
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

local combatPage = UI.frame(root, 0, 68, nil, 236, { Size = UDim2.new(1, 0, 0, 236), BackgroundTransparency = 1 })
local espPage = UI.frame(root, 0, 68, nil, 236, { Size = UDim2.new(1, 0, 0, 236), BackgroundTransparency = 1, Visible = false })
local playerPage = UI.frame(root, 0, 68, nil, 236, { Size = UDim2.new(1, 0, 0, 236), BackgroundTransparency = 1, Visible = false })
local combatTab = UI.button(root, 10, 36, 62, 28, { Text = "COMBAT", TextSize = 9, TextColor3 = Color3.fromRGB(10, 10, 10), BackgroundColor3 = WHITE })
local espTab = UI.button(root, 78, 36, 62, 28, { Text = "ESP", TextSize = 9, TextColor3 = GREY })
local playerTab = UI.button(root, 146, 36, 64, 28, { Text = "PLAYER", TextSize = 9, TextColor3 = GREY })
local function showPage(page)
	state.Tab = page
	combatPage.Visible = page == "COMBAT"
	espPage.Visible = page == "ESP"
	playerPage.Visible = page == "PLAYER"
	combatTab.TextColor3 = page == "COMBAT" and Color3.fromRGB(10, 10, 10) or GREY
	espTab.TextColor3 = page == "ESP" and Color3.fromRGB(10, 10, 10) or GREY
	playerTab.TextColor3 = page == "PLAYER" and Color3.fromRGB(10, 10, 10) or GREY
	combatTab.BackgroundColor3 = page == "COMBAT" and WHITE or DARK
	espTab.BackgroundColor3 = page == "ESP" and WHITE or DARK
	playerTab.BackgroundColor3 = page == "PLAYER" and WHITE or DARK
end
combatTab.Activated:Connect(function() showPage("COMBAT") end)
espTab.Activated:Connect(function() showPage("ESP") end)
playerTab.Activated:Connect(function() showPage("PLAYER") end)
showPage(state.Tab)

UI.label(combatPage, "COMBAT", 10, 8, 200, 16, { TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })

local ensureTraceHookFn = nil
UI.toggle(combatPage, "SILENT AIM", 26, state.SilentAim, {
	onSet = function(v)
		state.SilentAim = v
		if v and ensureTraceHookFn then ensureTraceHookFn(true) end
	end,
})
local FOV_MIN, FOV_MAX, FOV_STEP = 30, 600, 10
local function fovFrac(value) return (value - FOV_MIN) / (FOV_MAX - FOV_MIN) end
local fovInput = UI.new("TextBox", combatPage, {
	Position = UDim2.fromOffset(158, 52), Size = UDim2.fromOffset(52, 24),
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Font = Enum.Font.Arcade, TextSize = 11, TextColor3 = WHITE,
	Text = tostring(state.FOVRadius), ClearTextOnFocus = false,
	PlaceholderText = "180", PlaceholderColor3 = GREY,
})
local fovSlider = UI.slider(combatPage, 10, 52, 140, fovFrac(state.FOVRadius),
	{ conns = conns, input = UIS, scale = function() return rootScale.Scale end },
	function(rel)
		local value = math.clamp(math.floor((FOV_MIN + rel * (FOV_MAX - FOV_MIN)) / FOV_STEP + 0.5) * FOV_STEP, FOV_MIN, FOV_MAX)
		state.FOVRadius = value
		if not fovInput:IsFocused() then fovInput.Text = tostring(value) end
		return fovFrac(value)
	end)
table.insert(conns, fovInput.FocusLost:Connect(function()
	if not alive then return end
	local typed = tonumber(fovInput.Text)
	if typed and typed == typed and math.abs(typed) < math.huge then
		local value = math.clamp(math.floor(typed / FOV_STEP + 0.5) * FOV_STEP, FOV_MIN, FOV_MAX)
		state.FOVRadius = value
		fovInput.Text = tostring(value)
		fovSlider.set(fovFrac(value))
	else
		fovInput.Text = tostring(state.FOVRadius)
	end
end))

local syncWeaponModsFn = nil
local ensureShakeHookFn = nil

UI.toggle(combatPage, "AUTO RELOAD", 84, state.AutoReload, { onSet = function(v) state.AutoReload = v end })
UI.toggle(combatPage, "NO RECOIL", 112, state.NoRecoil, {
	onSet = function(v)
		state.NoRecoil = v
		if v and ensureShakeHookFn then ensureShakeHookFn(true) end
		if syncWeaponModsFn then syncWeaponModsFn(true) end
	end,
})
UI.toggle(combatPage, "NO SPREAD", 140, state.NoSpread, {
	onSet = function(v)
		state.NoSpread = v
		if ensureTraceHookFn then ensureTraceHookFn(false) end
		if syncWeaponModsFn then syncWeaponModsFn(true) end
	end,
})
UI.toggle(combatPage, "AUTO ZONE", 168, state.AutoTeleportBonus, { onSet = function(v) state.AutoTeleportBonus = v end })

local MAX_RANGE = 4000
local HIT_JITTER = 0.05
local RELOAD_LOCAL_COOLDOWN = 0.18
local RELOAD_REMOTE_COOLDOWN = 1.10
local TRIGGER_SCAN_INTERVAL = 2.5

local hasHookFn = type(hookfunction) == "function"
local hasDrawing = type(Drawing) == "function"
local hasGetGc = type(getgc) == "function"
local hasGetUpvalues = debug and type(debug.getupvalues) == "function"

local clientRegistry = nil
pcall(function()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local lib = shared and shared:FindFirstChild("Lib")
	local mod = lib and lib:FindFirstChild("ClientRegistry")
	if mod then clientRegistry = require(mod) end
end)
local netModule = nil
pcall(function()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local lib = shared and shared:FindFirstChild("Lib")
	local mod = lib and lib:FindFirstChild("Net")
	if mod then netModule = require(mod) end
end)

local netFolder = ReplicatedStorage:FindFirstChild("_Net")
local reloadRemote = netFolder and netFolder:FindFirstChild("Reload")

local function tryGet(name)
	if type(clientRegistry) ~= "table" then return nil end
	local ok, mod = pcall(function()
		if type(clientRegistry.TryGet) == "function" then return clientRegistry.TryGet(name) end
		return clientRegistry.Get(name)
	end)
	if (not ok or type(mod) ~= "table") and type(clientRegistry.Get) == "function" then
		ok, mod = pcall(clientRegistry.Get, name)
	end
	return (ok and type(mod) == "table") and mod or nil
end

local function isFiniteVec(v)
	return typeof(v) == "Vector3" and v == v
		and math.abs(v.X) < math.huge and math.abs(v.Y) < math.huge and math.abs(v.Z) < math.huge
end

local function getOriginPos()
	local mc = tryGet("MovementController")
	if mc and type(mc.Body) == "function" then
		local ok, _, _, root = pcall(mc.Body)
		if ok and typeof(root) == "Instance" and root:IsA("BasePart") and isFiniteVec(root.Position) then
			return root.Position
		end
	end
	local char = LP.Character
	local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
	if hrp and isFiniteVec(hrp.Position) then return hrp.Position end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

local function getEntryHeadPos(entry)
	if type(entry) ~= "table" or entry.dead == true then return nil end
	local inst = entry.inst
	if typeof(inst) == "Instance" then
		if not inst.Parent or inst:GetAttribute("Dead") == true or inst:GetAttribute("Gone") == true then return nil end
	end
	local rig = entry.rig
	if type(rig) == "table" then
		local by = rig.by
		local headNode = type(by) == "table" and by.Head
		local worldCf = type(headNode) == "table" and headNode.TransformedWorldCFrame
		if typeof(worldCf) == "CFrame" and isFiniteVec(worldCf.Position) then return worldCf.Position end
		if type(rig.Head) == "function" then
			local ok, res = pcall(function() return rig:Head() end)
			if not ok then ok, res = pcall(rig.Head) end
			if ok then
				if typeof(res) == "CFrame" and isFiniteVec(res.Position) then return res.Position end
				if typeof(res) == "Vector3" and isFiniteVec(res) then return res end
			end
		end
	end
	if typeof(entry.head) == "Instance" and entry.head:IsA("BasePart") and isFiniteVec(entry.head.Position) then
		return entry.head.Position
	end
	if typeof(entry.cf) == "CFrame" and isFiniteVec(entry.cf.Position) then
		return (entry.cf * CFrame.new(0, (entry.scale or 1) * 26, 0)).Position
	end
	return nil
end

local scanCache = { t = -1, fov = nil }
local function pickFovTarget()
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local now = os.clock()
	if (now - scanCache.t) >= 0.01 then
		local sc = tryGet("SirenController")
		local okAll, all = false, nil
		if sc and type(sc.All) == "function" then
			okAll, all = pcall(sc.All)
		end
		if okAll and type(all) == "table" then
			local vp = cam.ViewportSize
			local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
			local originPos = getOriginPos()
			local fov = math.max(12, tonumber(state.FOVRadius) or 180)
			local bestEntry, bestPos, bestScore = nil, nil, math.huge
			for _, entry in pairs(all) do
				if type(entry) == "table" and entry.id ~= nil then
					local pos = getEntryHeadPos(entry)
					if pos then
						local dist3D = (pos - originPos).Magnitude
						if dist3D > 0.25 and dist3D <= MAX_RANGE then
							local sp, onScreen = cam:WorldToViewportPoint(pos)
							if typeof(sp) == "Vector3" and onScreen == true and sp.Z > 0 then
								local d2D = (Vector2.new(sp.X, sp.Y) - center).Magnitude
								if d2D <= fov then
									local score = (d2D / fov) * 0.85 + (dist3D / MAX_RANGE) * 0.15
									if score < bestScore then
										bestScore = score
										bestEntry, bestPos = entry, pos
									end
								end
							end
						end
					end
				end
			end
			scanCache.t = now
			scanCache.fov = bestEntry and { entry = bestEntry, pos = bestPos } or nil
		end
	end
	return scanCache.fov
end

local origShakeKick = nil
local shakeTrampoline = nil
local shakeHooked = false
local lastShakeHookAttempt = 0
ensureShakeHookFn = function(force)
	if not hasHookFn then return false end
	local now = os.clock()
	if not force and shakeHooked and (now - lastShakeHookAttempt) < 2.0 then return true end
	lastShakeHookAttempt = now
	local shakeMod = nil
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local client = shared and shared:FindFirstChild("Client")
		local mod = client and client:FindFirstChild("Shake")
		if mod then shakeMod = require(mod) end
	end)
	if type(shakeMod) ~= "table" or type(shakeMod.Kick) ~= "function" then return false end
	if shakeHooked and shakeMod.Kick == origShakeKick then return true end
	local targetKick = shakeMod.Kick
	local ok, tr = pcall(hookfunction, targetKick, function(x, y)
		if alive and state.NoRecoil == true then return end
		if type(shakeTrampoline) == "function" then return shakeTrampoline(x, y) end
	end)
	if ok and type(tr) == "function" then
		origShakeKick = targetKick
		shakeTrampoline = tr
		shakeHooked = true
		return true
	end
	return false
end

local backupWeaponStats = {}
local SPREAD_KEYS = { "Spread", "HipSpread", "AdsSpread", "Bloom", "MaxSpread", "MinSpread", "BaseSpread" }
local function patchSpreadKeys(tbl, spreadOn)
	if type(tbl) ~= "table" then return end
	local saved = backupWeaponStats[tbl]
	if not saved then saved = {}; backupWeaponStats[tbl] = saved end
	for _, key in ipairs(SPREAD_KEYS) do
		local cur = rawget(tbl, key)
		if type(cur) == "number" then
			if saved[key] == nil then saved[key] = cur end
			if spreadOn then
				if cur ~= 0 then pcall(function() tbl[key] = 0 end) end
			elseif saved[key] ~= nil and cur ~= saved[key] then
				pcall(function() tbl[key] = saved[key] end)
			end
		end
	end
end

local cachedWeaponTables = {}
local lastWeaponScan = 0
local function collectWeaponTables(force)
	local now = os.clock()
	if not force and (now - lastWeaponScan) < 3.0 and #cachedWeaponTables > 0 then return cachedWeaponTables end
	lastWeaponScan = now
	local list, seen = {}, {}
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local configs = shared and shared:FindFirstChild("Configs")
		local mod = configs and configs:FindFirstChild("Weapons")
		local weaponsMod = mod and require(mod)
		if type(weaponsMod) == "table" and type(weaponsMod.By) == "table" then
			for _, entry in pairs(weaponsMod.By) do
				if type(entry) == "table" and not seen[entry] then
					seen[entry] = true
					table.insert(list, entry)
				end
			end
		end
	end)
	cachedWeaponTables = list
	return list
end

syncWeaponModsFn = function(forceScan)
	if state.NoRecoil then ensureShakeHookFn(forceScan == true) end
	local spreadOn = state.NoSpread == true
	if not spreadOn and next(backupWeaponStats) == nil then return end
	for _, t in ipairs(collectWeaponTables(forceScan == true)) do
		patchSpreadKeys(t, spreadOn)
	end
end

local function restoreAllWeaponStats()
	for tbl, saved in pairs(backupWeaponStats) do
		if type(tbl) == "table" and type(saved) == "table" then
			for k, v in pairs(saved) do pcall(function() tbl[k] = v end) end
		end
	end
	table.clear(backupWeaponStats)
end

local origTrace = nil
local traceTrampoline = nil
local traceHooked = false
local lastHookAttempt = 0
local function buildTraceHook(wcRef)
	return function(a, b, c, d)
		local isMethod = type(a) == "table" and typeof(b) == "Vector3"
		local origin = isMethod and b or a
		local dir = isMethod and c or b
		local range = isMethod and d or c
		local ignore = isMethod and nil or d
		local validVecs = typeof(origin) == "Vector3" and typeof(dir) == "Vector3" and isFiniteVec(origin) and isFiniteVec(dir)
		if alive and validVecs and wcRef and wcRef.Trace ~= nil then
			if state.SilentAim == true then
				local picked = pickFovTarget()
				if picked and picked.entry and picked.entry.id ~= nil then
					local entry, headPos = picked.entry, picked.pos
					local aimPos = headPos + Vector3.new(
						(math.random() - 0.5) * HIT_JITTER,
						(math.random() - 0.5) * HIT_JITTER,
						(math.random() - 0.5) * HIT_JITTER
					)
					local delta = aimPos - origin
					local dist = delta.Magnitude
					local maxR = (type(range) == "number" and range > 0) and math.max(range, MAX_RANGE) or MAX_RANGE
					if dist > 0.01 and dist <= maxR then
						return aimPos, entry.id, "Head", -delta.Unit
					end
				end
			end
			if state.NoSpread == true and type(traceTrampoline) == "function" then
				local mag = dir.Magnitude
				local cleanDir = mag > 0.0001 and (dir / mag) or Vector3.zAxis
				local ok, r1, r2, r3, r4 = pcall(function()
					if isMethod then return traceTrampoline(a, origin, cleanDir, range) end
					return traceTrampoline(origin, cleanDir, range, ignore)
				end)
				if ok then return r1, r2, r3, r4 end
			end
		end
		if validVecs and type(traceTrampoline) == "function" then
			local ok, r1, r2, r3, r4 = pcall(function()
				if isMethod then return traceTrampoline(a, b, c, d) end
				return traceTrampoline(origin, dir, range, ignore)
			end)
			if ok then return r1, r2, r3, r4 end
		end
		return a, b, c, d
	end
end

ensureTraceHookFn = function(force)
	if not hasHookFn then return false end
	local now = os.clock()
	if not force and traceHooked and (now - lastHookAttempt) < 1.0 then return true end
	lastHookAttempt = now
	local wcMod = tryGet("WeaponController")
	local curTrace = wcMod and wcMod.Trace
	if not wcMod or type(curTrace) ~= "function" then return false end
	if traceHooked and curTrace == origTrace then return true end
	origTrace = curTrace
	local ok, tr = pcall(hookfunction, origTrace, buildTraceHook(wcMod))
	if ok and type(tr) == "function" then
		traceTrampoline = tr
		traceHooked = true
		return true
	end
	return false
end

ensureTraceHookFn(true)
if state.NoRecoil then ensureShakeHookFn(true) end

local cachedTriggers = {}
local triggerByKey = {}
local lastActiveGunKey = nil
local lastTriggerScan = 0
local lastLocalRefillByKey = {}
local lastRemoteReloadByKey = {}
local reloadLockStartedAt = {}

local function isValidTrigger(t)
	return type(t) == "table" and type(t.w) == "table" and type(t.w.Key) == "string"
end

local function indexTrigger(t)
	if isValidTrigger(t) then triggerByKey[t.w.Key] = t end
end

local function collectTriggers(force)
	local now = os.clock()
	if not force and (now - lastTriggerScan) < TRIGGER_SCAN_INTERVAL and #cachedTriggers > 0 then
		return cachedTriggers
	end
	lastTriggerScan = now
	local out, seen = {}, {}
	local function push(t)
		if isValidTrigger(t) and not seen[t] then
			seen[t] = true
			table.insert(out, t)
			indexTrigger(t)
		end
	end
	local wc = tryGet("WeaponController")
	if wc and hasGetUpvalues then
		for _, fn in ipairs({ wc.Fill, wc.HandGun, wc.Paint, wc.Holster, wc.Equip }) do
			if type(fn) == "function" then
				local ok, ups = pcall(debug.getupvalues, fn)
				if ok and type(ups) == "table" then
					for _, v in pairs(ups) do
						push(v)
						if type(v) == "table" then
							for _, sub in pairs(v) do push(sub) end
						end
					end
				end
			end
		end
	end
	if #out == 0 and hasGetGc then
		local ok, gc = pcall(getgc, true)
		if ok and type(gc) == "table" then
			for _, obj in ipairs(gc) do
				push(obj)
				if #out >= 24 then break end
			end
		end
	end
	cachedTriggers = out
	return out
end

local function findTriggerForKey(activeKey, allowRescan)
	local tr = triggerByKey[activeKey]
	if isValidTrigger(tr) and tr.w.Key == activeKey then return tr end
	triggerByKey[activeKey] = nil
	local list = collectTriggers(false)
	for i = #list, 1, -1 do
		local item = list[i]
		if not isValidTrigger(item) then
			table.remove(list, i)
		elseif item.w.Key == activeKey then
			triggerByKey[activeKey] = item
			return item
		end
	end
	if allowRescan then
		for _, item in ipairs(collectTriggers(true)) do
			if item.w.Key == activeKey then
				triggerByKey[activeKey] = item
				return item
			end
		end
	end
	return nil
end

local function safeAttrNumber(inst, name)
	if not inst then return nil end
	local ok, v = pcall(function() return inst:GetAttribute(name) end)
	return ok and tonumber(v) or nil
end

local function readAmmoState(tr, activeKey)
	if type(tr) ~= "table" then return nil, 0 end
	local mag = type(tr.w) == "table" and tonumber(tr.w.Mag or tr.w.MaxAmmo or tr.w.ClipSize) or 0
	local left = tonumber(tr.left) or tonumber(tr.ammo) or tonumber(tr.Ammo) or tonumber(tr.clip) or tonumber(tr.Clip)
	if left == nil then
		local char = LP.Character
		for _, attrName in ipairs({ "Ammo", "Mag", "Clip", activeKey .. "_Ammo" }) do
			local v = safeAttrNumber(LP, attrName) or safeAttrNumber(char, attrName)
			if v ~= nil then left = v; break end
		end
	end
	return left, mag
end

local function isReloadLocked(tr, activeKey, now)
	local okAttr, lpReloading = pcall(function() return LP:GetAttribute("Reloading") end)
	local locked = (okAttr and lpReloading == true) or (type(tr) == "table" and tr.reloading == true)
	if not locked then
		reloadLockStartedAt[activeKey] = nil
		return false
	end
	if not reloadLockStartedAt[activeKey] then
		reloadLockStartedAt[activeKey] = now
		return true
	end
	return (now - reloadLockStartedAt[activeKey]) < 3.5
end

local function stepAutoReload()
	if not alive or state.AutoReload ~= true then return end
	local okGun, activeKey = pcall(function() return LP:GetAttribute("Gun") end)
	if not okGun or type(activeKey) ~= "string" or activeKey == "" then return end
	if activeKey ~= lastActiveGunKey then
		lastActiveGunKey = activeKey
		reloadLockStartedAt[activeKey] = nil
		findTriggerForKey(activeKey, true)
	end
	local now = os.clock()
	local tr = findTriggerForKey(activeKey, false) or findTriggerForKey(activeKey, true)
	if not tr or isReloadLocked(tr, activeKey, now) then return end
	local left, mag = readAmmoState(tr, activeKey)
	if left == nil or mag <= 0 or left > 0 then return end
	local lastLocal = lastLocalRefillByKey[activeKey] or 0
	if (now - lastLocal) >= RELOAD_LOCAL_COOLDOWN then
		lastLocalRefillByKey[activeKey] = now
		pcall(function()
			if type(tr.left) == "number" and tr.left < mag then
				tr.left = mag
			elseif type(tr.ammo) == "number" and tr.ammo < mag then
				tr.ammo = mag
			end
		end)
	end
	local lastRemote = lastRemoteReloadByKey[activeKey] or 0
	if (now - lastRemote) >= RELOAD_REMOTE_COOLDOWN then
		lastRemoteReloadByKey[activeKey] = now
		if reloadRemote and reloadRemote:IsA("RemoteEvent") then
			pcall(function() reloadRemote:FireServer(activeKey) end)
		elseif netModule and type(netModule.FireServer) == "function" then
			pcall(function() netModule.FireServer("Reload", activeKey) end)
		end
	end
end

local fovLayer = Instance.new("Frame")
fovLayer.Name = "FovLayer"
fovLayer.BackgroundTransparency = 1
fovLayer.BorderSizePixel = 0
fovLayer.Size = UDim2.fromScale(1, 1)
fovLayer.ZIndex = 2
fovLayer.Parent = gui

local SEGMENTS = 72
local FOV_COLOR = Color3.fromRGB(215, 215, 215)
local fovSegs = {}
for i = 1, SEGMENTS do
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = FOV_COLOR
	f.BackgroundTransparency = 0.62
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = fovLayer
	fovSegs[i] = f
end

local drawingCircle = nil
local drawingWorks = false
if hasDrawing then
	local okD, c = pcall(function()
		local circle = Drawing.new("Circle")
		circle.Thickness = 1
		circle.NumSides = 96
		circle.Filled = false
		circle.Color = FOV_COLOR
		circle.Transparency = 0.35
		circle.Visible = false
		return circle
	end)
	if okD and c then drawingCircle = c; drawingWorks = true end
end

local function syncCombatFov()
	local cam = workspace.CurrentCamera
	local visible = (alive == true) and (state.SilentAim == true) and (cam ~= nil)
	local r = math.max(12, tonumber(state.FOVRadius) or 180)
	local cx, cy = 0, 0
	if cam then
		local vp = cam.ViewportSize
		cx, cy = vp.X * 0.5, vp.Y * 0.5
	end
	local usedDrawing = false
	if drawingWorks and drawingCircle then
		local ok = pcall(function()
			drawingCircle.Position = Vector2.new(cx, cy)
			drawingCircle.Radius = r
			drawingCircle.Visible = visible == true
		end)
		if ok then usedDrawing = true else drawingWorks = false end
	end
	for i = 1, SEGMENTS do
		local seg = fovSegs[i]
		local show = visible and (not usedDrawing)
		seg.Visible = show
		if show then
			local a0 = ((i - 1) / SEGMENTS) * math.tau
			local a1 = (i / SEGMENTS) * math.tau
			local x0, y0 = cx + math.cos(a0) * r, cy + math.sin(a0) * r
			local x1, y1 = cx + math.cos(a1) * r, cy + math.sin(a1) * r
			local dx, dy = x1 - x0, y1 - y0
			local len = math.sqrt(dx * dx + dy * dy)
			seg.Position = UDim2.fromOffset((x0 + x1) * 0.5, (y0 + y1) * 0.5)
			seg.Size = UDim2.fromOffset(len + 1, 1)
			seg.Rotation = math.deg(math.atan2(dy, dx))
		end
	end
end

local combatTickBusy = false
table.insert(conns, RunService.RenderStepped:Connect(function()
	if not alive or combatTickBusy then return end
	combatTickBusy = true
	pcall(function()
		if state.SilentAim and not traceHooked then ensureTraceHookFn(false) end
		syncCombatFov()
		stepAutoReload()
	end)
	combatTickBusy = false
end))

if state.NoRecoil or state.NoSpread then syncWeaponModsFn(true) end

UI.label(espPage, "SIREN ESP", 10, 8, 200, 16, { TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
UI.toggle(espPage, "NAME", 26, state.Name, { onSet = function(v) state.Name = v end })
UI.toggle(espPage, "LINE", 54, state.Line, { onSet = function(v) state.Line = v end })
UI.toggle(espPage, "DISTANCE", 82, state.Distance, { onSet = function(v) state.Distance = v end })
UI.toggle(espPage, "OUTLINE", 110, state.Outline, { onSet = function(v) state.Outline = v end })
UI.toggle(espPage, "OFFSCREEN", 138, state.Offscreen, { onSet = function(v) state.Offscreen = v end })

UI.label(espPage, "MAX DISTANCE", 10, 168, 200, 16, { TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
local DIST_MIN, DIST_MAX, DIST_STEP = 100, 5000, 100
local function distFrac(value) return (value - DIST_MIN) / (DIST_MAX - DIST_MIN) end
local distInput = UI.new("TextBox", espPage, {
	Position = UDim2.fromOffset(158, 184), Size = UDim2.fromOffset(52, 24),
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Font = Enum.Font.Arcade, TextSize = 11, TextColor3 = WHITE,
	Text = tostring(state.MaxDistance), ClearTextOnFocus = false,
	PlaceholderText = "3000", PlaceholderColor3 = GREY,
})
local distSlider = UI.slider(espPage, 10, 184, 140, distFrac(state.MaxDistance),
	{ conns = conns, input = UIS, scale = function() return rootScale.Scale end },
	function(rel)
		local value = math.clamp(math.floor((DIST_MIN + rel * (DIST_MAX - DIST_MIN)) / DIST_STEP + 0.5) * DIST_STEP, DIST_MIN, DIST_MAX)
		state.MaxDistance = value
		if not distInput:IsFocused() then distInput.Text = tostring(value) end
		return distFrac(value)
	end)
table.insert(conns, distInput.FocusLost:Connect(function()
	if not alive then return end
	local typed = tonumber(distInput.Text)
	if typed and typed == typed and math.abs(typed) < math.huge then
		local value = math.clamp(math.floor(typed / DIST_STEP + 0.5) * DIST_STEP, DIST_MIN, DIST_MAX)
		state.MaxDistance = value
		distInput.Text = tostring(value)
		distSlider.set(distFrac(value))
	else
		distInput.Text = tostring(state.MaxDistance)
	end
end))

UI.label(espPage, '<font color="#2fa84f">SMALL</font>  <font color="#e6a817">MEDIUM</font>  <font color="#e03131">LARGE</font>  <font color="#845ef7">COLOSSAL</font>', 10, 212, 200, 14, { RichText = true, TextSize = 8 })

UI.label(playerPage, "PLAYER", 10, 8, 200, 16, { TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
local function checkBtn(parent, x, y, initial, onSet)
	local on = initial == true
	local btn = UI.button(parent, x, y, 24, 24, { BackgroundTransparency = 1, BorderSizePixel = 0 })
	local box, inner = UI.checkbox(btn, 3, 3, on)
	btn.Activated:Connect(function()
		if not alive then return end
		on = not on
		box.BackgroundColor3 = on and WHITE or DARK
		inner.Visible = on
		onSet(on)
	end)
	return btn
end
local function speedRow(label, y, minV, maxV, getValue, setValue)
	UI.label(playerPage, label, 10, y, 200, 16, { TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
	local function frac(value) return (value - minV) / (maxV - minV) end
	local input = UI.new("TextBox", playerPage, {
		Position = UDim2.fromOffset(158, y + 18), Size = UDim2.fromOffset(52, 24),
		BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
		Font = Enum.Font.Arcade, TextSize = 11, TextColor3 = WHITE,
		Text = tostring(getValue()), ClearTextOnFocus = false,
		PlaceholderText = tostring(getValue()), PlaceholderColor3 = GREY,
	})
	local slider = UI.slider(playerPage, 42, y + 18, 108, frac(getValue()),
		{ conns = conns, input = UIS, scale = function() return rootScale.Scale end },
		function(rel)
			local value = math.clamp(math.floor(minV + rel * (maxV - minV) + 0.5), minV, maxV)
			setValue(value)
			if not input:IsFocused() then input.Text = tostring(value) end
			return frac(value)
		end)
	table.insert(conns, input.FocusLost:Connect(function()
		if not alive then return end
		local typed = tonumber(input.Text)
		if typed and typed == typed and math.abs(typed) < math.huge then
			local value = math.clamp(math.floor(typed + 0.5), minV, maxV)
			setValue(value)
			input.Text = tostring(value)
			slider.set(frac(value))
		else
			input.Text = tostring(getValue())
		end
	end))
end
local defaultWalkSpeed = 16
table.insert(conns, LP.CharacterAdded:Connect(function(char)
	table.clear(reloadLockStartedAt)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum and hum.WalkSpeed > 0 then defaultWalkSpeed = hum.WalkSpeed end
end))
checkBtn(playerPage, 10, 48, state.MoveSpeedOn, function(v)
	state.MoveSpeedOn = v
	if not v then
		local character = LP.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.WalkSpeed = defaultWalkSpeed end
	end
end)
speedRow("MOVEMENT SPEED", 30, 16, 200, function() return state.MoveSpeed end, function(v) state.MoveSpeed = v end)
checkBtn(playerPage, 10, 102, state.Fly, function(v) state.Fly = v end)
speedRow("FLY", 84, 16, 300, function() return state.FlySpeed end, function(v) state.FlySpeed = v end)
UI.label(playerPage, "PC: WASD + MOUSE AIM", 10, 134, 200, 14, { TextSize = 8, TextColor3 = GREY })
UI.label(playerPage, "MOBILE: JOYSTICK + CAMERA AIM", 10, 150, 200, 14, { TextSize = 8, TextColor3 = GREY })

local flyUpBtn = UI.button(gui, nil, nil, 56, 56, { Position = UDim2.new(1, -76, 1, -196), Text = "UP", TextSize = 11, BackgroundTransparency = 0.35, Visible = false, ZIndex = 10 })
local flyDownBtn = UI.button(gui, nil, nil, 56, 56, { Position = UDim2.new(1, -76, 1, -132), Text = "DOWN", TextSize = 11, BackgroundTransparency = 0.35, Visible = false, ZIndex = 10 })
local flyUp, flyDown = false, false
flyUpBtn.InputBegan:Connect(function(inp) if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then flyUp = true end end)
flyUpBtn.InputEnded:Connect(function() flyUp = false end)
flyDownBtn.InputBegan:Connect(function(inp) if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then flyDown = true end end)
flyDownBtn.InputEnded:Connect(function() flyDown = false end)

local flyVel = Vector3.zero
local flyActive = false
local flyConstraint = nil
local flyAttachment = nil
local flyRoot = nil
table.insert(conns, RunService.Heartbeat:Connect(function(dt)
	if not alive then return end
	pcall(function()
		local character = LP.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not rootPart then return end
		if state.MoveSpeedOn and humanoid.WalkSpeed ~= state.MoveSpeed then humanoid.WalkSpeed = state.MoveSpeed end
		local touchUI = UIS.TouchEnabled and not UIS.KeyboardEnabled
		flyUpBtn.Visible = state.Fly and touchUI
		flyDownBtn.Visible = state.Fly and touchUI
		if not state.Fly then
			if flyActive then flyActive = false; humanoid.PlatformStand = false end
			if flyConstraint then flyConstraint:Destroy(); flyConstraint = nil end
			if flyAttachment then flyAttachment:Destroy(); flyAttachment = nil end
			flyRoot = nil; flyVel = Vector3.zero; flyUp, flyDown = false, false
			return
		end
		flyActive = true
		if not humanoid.PlatformStand then humanoid.PlatformStand = true end
		local camera = workspace.CurrentCamera
		if not camera then return end
		local move = humanoid.MoveDirection
		local wish = Vector3.zero
		if move.Magnitude > 0.001 then
			local localMove = camera.CFrame:VectorToObjectSpace(move)
			local flatMag = math.sqrt(localMove.X * localMove.X + localMove.Z * localMove.Z)
			if flatMag > 0.001 then
				wish = (camera.CFrame.LookVector * -localMove.Z + camera.CFrame.RightVector * localMove.X) / flatMag * math.min(move.Magnitude, 1)
			end
		end
		local vertical = 0
		if UIS:IsKeyDown(Enum.KeyCode.Space) or flyUp then vertical += 1 end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.C) or flyDown then vertical -= 1 end
		local target = wish * state.FlySpeed + Vector3.new(0, vertical * state.FlySpeed * 0.8, 0)
		local alpha = 1 - math.exp(-10 * math.min(dt, 0.05))
		flyVel = flyVel:Lerp(target, alpha)
		if flyRoot ~= rootPart or not flyConstraint or not flyConstraint.Parent then
			if flyConstraint then flyConstraint:Destroy() end
			if flyAttachment then flyAttachment:Destroy() end
			flyAttachment = Instance.new("Attachment")
			flyAttachment.Name = "SakizuFlyAttachment"
			flyAttachment.Parent = rootPart
			flyConstraint = Instance.new("LinearVelocity")
			flyConstraint.Name = "SakizuFlyVelocity"
			flyConstraint.Attachment0 = flyAttachment
			flyConstraint.RelativeTo = Enum.ActuatorRelativeTo.World
			flyConstraint.MaxForce = math.huge
			flyConstraint.Parent = rootPart
			flyRoot = rootPart
		end
		flyConstraint.VectorVelocity = flyVel
		rootPart.AssemblyAngularVelocity = Vector3.zero
	end)
end))

local lastTeleportAt = 0
local teleportedZone = nil
table.insert(conns, RunService.Heartbeat:Connect(function()
	if not alive or not state.AutoTeleportBonus then return end
	pcall(function()
		local character = LP.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not rootPart or humanoid.Health <= 0 or humanoid.Sit then return end
		if workspace:GetAttribute("HotPhase") == "On" then
			local at = workspace:GetAttribute("HotAt")
			local radius = workspace:GetAttribute("HotR")
			if typeof(at) ~= "Vector3" or not radius then
				local ok, zones = pcall(function()
					local shared = ReplicatedStorage:FindFirstChild("Shared")
					local configs = shared and shared:FindFirstChild("Configs")
					local mod = configs and configs:FindFirstChild("HotZones")
					return mod and require(mod)
				end)
				local entry = ok and type(zones) == "table" and zones.By and zones.By[workspace:GetAttribute("HotZone")]
				if entry then
					at = typeof(at) == "Vector3" and at or entry.At
					radius = radius or entry.R
				end
				radius = radius or 200
			end
			if typeof(at) == "Vector3" then
				local flat = (rootPart.Position - at) * Vector3.new(1, 0, 1)
				local zoneKey = tostring(workspace:GetAttribute("HotRound")) .. "|" .. tostring(workspace:GetAttribute("HotZone")) .. "|" .. tostring(workspace:GetAttribute("HotStart"))
				if flat.Magnitude > radius and teleportedZone ~= zoneKey and os.clock() - lastTeleportAt >= 5 then
					teleportedZone = zoneKey
					lastTeleportAt = os.clock()
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { character }
					local hit = workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -600, 0), params)
					local target = hit and hit.Position + Vector3.new(0, 60, 0) or at + Vector3.new(0, 60, 0)
					character:PivotTo(CFrame.new(target))
					rootPart.AssemblyLinearVelocity = Vector3.zero
				end
			end
		end
	end)
end))

UI.footer(root)
fitScale()
table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))

local entries = {}
local function destroyEntry(id)
	local entry = entries[id]
	if not entry then return end
	entries[id] = nil
	if entry.disabledMarks then
		for mark in pairs(entry.disabledMarks) do
			if mark and mark.Parent then
				pcall(function() mark.Enabled = true end)
			end
		end
		entry.disabledMarks = nil
	end
	if entry.line then entry.line:Destroy() end
	if entry.glow then entry.glow:Destroy() end
	if entry.label then entry.label:Destroy() end
	if entry.offArrow then entry.offArrow:Destroy() end
	if entry.offLabel then entry.offLabel:Destroy() end
	if entry.highlight then entry.highlight:Destroy() end
end

local function hideEntryVisuals(entry, keepHighlight)
	if entry.line then entry.line.Visible = false end
	if entry.glow then entry.glow.Visible = false end
	if entry.label then entry.label.Visible = false end
	if entry.offArrow then entry.offArrow.Visible = false end
	if entry.offLabel then entry.offLabel.Visible = false end
	if not keepHighlight and entry.highlight then
		entry.highlight.Enabled = false
	end
end

local function hideAllEntries()
	originDot.Visible = false
	for _, entry in pairs(entries) do
		hideEntryVisuals(entry, false)
	end
end

local function cleanup()
	if not alive then return end
	local wasMoveSpeedOn = state.MoveSpeedOn == true
	saveConfig()
	alive = false
	if env.__SAKIZU_SIREN_CLEANUP == cleanup then
		env.__SAKIZU_SIREN_CLEANUP = nil
	end
	state.SilentAim = false
	state.AutoReload = false
	state.NoRecoil = false
	state.NoSpread = false
	table.clear(cachedTriggers)
	table.clear(triggerByKey)
	table.clear(lastLocalRefillByKey)
	table.clear(lastRemoteReloadByKey)
	table.clear(reloadLockStartedAt)
	table.clear(cachedWeaponTables)
	restoreAllWeaponStats()
	if hasHookFn and shakeHooked and type(origShakeKick) == "function" and type(shakeTrampoline) == "function" then
		pcall(hookfunction, origShakeKick, shakeTrampoline)
	end
	if hasHookFn and traceHooked and type(origTrace) == "function" and type(traceTrampoline) == "function" then
		pcall(hookfunction, origTrace, traceTrampoline)
	end
	if drawingCircle then
		pcall(function() drawingCircle.Visible = false end)
		pcall(function() drawingCircle:Remove() end)
		drawingCircle = nil
	end
	local character = LP.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if wasMoveSpeedOn then humanoid.WalkSpeed = defaultWalkSpeed end
		if flyActive then humanoid.PlatformStand = false end
		if flyConstraint then flyConstraint:Destroy(); flyConstraint = nil end
		if flyAttachment then flyAttachment:Destroy(); flyAttachment = nil end
	end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	conns = {}
	for id in pairs(entries) do destroyEntry(id) end
	if gui and gui.Parent then gui:Destroy() end
end

env.__SAKIZU_SIREN_CLEANUP = cleanup
gui.Destroying:Connect(function() if alive then cleanup() end end)
closeBtn.Activated:Connect(function() cleanup() end)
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

local function pointInContainer(container, screenPos)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("GuiObject") and d.Visible and (d:IsA("TextButton") or d:IsA("ImageButton") or d:IsA("TextBox")) then
			local p, s = d.AbsolutePosition, d.AbsoluteSize
			if screenPos.X >= p.X and screenPos.X <= p.X + s.X and screenPos.Y >= p.Y and screenPos.Y <= p.Y + s.Y then
				return true
			end
		end
	end
	return false
end

local function isInsideInteractive(screenPos)
	if pointInContainer(header, screenPos) then return true end
	if combatPage.Visible and pointInContainer(combatPage, screenPos) then return true end
	if espPage.Visible and pointInContainer(espPage, screenPos) then return true end
	if playerPage.Visible and pointInContainer(playerPage, screenPos) then return true end
	return false
end

local function inputPos(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseMovement then
		return UIS:GetMouseLocation()
	end
	return inp.Position
end

local function makeDraggable(handle, target, allowEmptyBody)
	local active, dragStart, frameStart = nil, nil, nil
	local function beginDrag(inp)
		if not alive or active or not target.Visible then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		local pos = inputPos(inp)
		if allowEmptyBody and isInsideInteractive(pos) then return end
		active = inp; dragStart = pos; frameStart = target.Position
	end
	table.insert(conns, handle.InputBegan:Connect(beginDrag))
	if allowEmptyBody and handle ~= target then table.insert(conns, target.InputBegan:Connect(beginDrag)) end
	table.insert(conns, UIS.InputChanged:Connect(function(inp)
		if not alive or not active then return end
		if active.UserInputType == Enum.UserInputType.MouseButton1 and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil; return
		end
		local sameTouch = inp == active
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1 and inp.UserInputType == Enum.UserInputType.MouseMovement
		if not sameTouch and not mouseMove then return end
		local d = inputPos(inp) - dragStart
		local vp, size = gui.AbsoluteSize, target.AbsoluteSize
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, math.max(0, vp.X - size.X)),
			math.clamp(frameStart.Y.Offset + d.Y, 0, math.max(0, vp.Y - size.Y))
		)
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(inp) if inp == active then active = nil end end))
	table.insert(conns, UIS.WindowFocusReleased:Connect(function() active = nil end))
end
makeDraggable(iconBtn, iconBtn, false)
makeDraggable(header, root, false)
makeDraggable(root, root, true)

local function getEntry(id)
	local entry = entries[id]
	if entry then return entry end

	local line = Instance.new("Frame")
	line.Name = "Line_" .. id
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	line.BorderSizePixel = 0
	line.Size = UDim2.fromOffset(0, 1)
	line.Visible = false
	line.ZIndex = 2
	line.Parent = espLayer

	local gradient = Instance.new("UIGradient")
	gradient.Name = "Fade"
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.98),
		NumberSequenceKeypoint.new(0.35, 0.85),
		NumberSequenceKeypoint.new(0.65, 0.6),
		NumberSequenceKeypoint.new(0.88, 0.35),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	gradient.Parent = line

	local glow = Instance.new("Frame")
	glow.Name = "Glow_" .. id
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	glow.BorderSizePixel = 0
	glow.Size = UDim2.fromOffset(0, 4)
	glow.Visible = false
	glow.ZIndex = 1
	glow.Parent = espLayer

	local glowGradient = Instance.new("UIGradient")
	glowGradient.Name = "Fade"
	glowGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.99),
		NumberSequenceKeypoint.new(0.35, 0.96),
		NumberSequenceKeypoint.new(0.65, 0.9),
		NumberSequenceKeypoint.new(0.88, 0.82),
		NumberSequenceKeypoint.new(1, 0.75),
	})
	glowGradient.Parent = glow

	local label = Instance.new("TextLabel")
	label.Name = "Tag_" .. id
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.Size = UDim2.fromOffset(220, 20)
	label.RichText = true
	label.Text = ""
	label.TextSize = 13
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.35
	label.Visible = false
	label.ZIndex = 3
	label.Parent = espLayer

	local offArrow = Instance.new("TextLabel")
	offArrow.Name = "OffArrow_" .. id
	offArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	offArrow.BackgroundTransparency = 1
	offArrow.Font = Enum.Font.GothamBold
	offArrow.Size = UDim2.fromOffset(36, 36)
	offArrow.Text = "\u{25B2}"
	offArrow.TextSize = 16
	offArrow.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	offArrow.TextStrokeTransparency = 0
	offArrow.Visible = false
	offArrow.ZIndex = 4
	offArrow.Parent = espLayer

	local offLabel = Instance.new("TextLabel")
	offLabel.Name = "OffTag_" .. id
	offLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	offLabel.BackgroundTransparency = 1
	offLabel.Font = Enum.Font.GothamMedium
	offLabel.Size = UDim2.fromOffset(180, 18)
	offLabel.RichText = true
	offLabel.Text = ""
	offLabel.TextSize = 12
	offLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	offLabel.TextStrokeTransparency = 0.35
	offLabel.Visible = false
	offLabel.ZIndex = 4
	offLabel.Parent = espLayer

	entry = {
		line = line, gradient = gradient, glow = glow, glowGradient = glowGradient,
		label = label, offArrow = offArrow, offLabel = offLabel,
	}
	entries[id] = entry
	return entry
end

local sirensFolder = nil
task.spawn(function()
	while alive and not sirensFolder do
		sirensFolder = ReplicatedStorage:WaitForChild("Sirens", 30)
		if not sirensFolder then task.wait(1) end
	end
end)

local espTickBusy = false
table.insert(conns, RunService.RenderStepped:Connect(function()
	if not alive or espTickBusy then return end
	espTickBusy = true
	pcall(function()
		local anyEsp = state.Name or state.Line or state.Distance or state.Outline or state.Offscreen
		if sirensFolder and not sirensFolder.Parent then sirensFolder = ReplicatedStorage:FindFirstChild("Sirens") end
		local camera = workspace.CurrentCamera
		if not anyEsp or not camera or not sirensFolder then
			hideAllEntries()
			return
		end

		local bodies = workspace:FindFirstChild("SirenBodies")
		local fxFolder = workspace:FindFirstChild("Fx")
		local viewport = camera.ViewportSize
		local origin = Vector2.new(viewport.X * 0.5, viewport.Y)
		local fromPos = camera.CFrame.Position
		local character = LP.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if rootPart then
			fromPos = rootPart.Position
			local feetOrigin, feetOriginOn = camera:WorldToViewportPoint(rootPart.Position - Vector3.new(0, 3, 0))
			if typeof(feetOrigin) == "Vector3" and feetOriginOn == true and feetOrigin.Z > 0 then
				origin = Vector2.new(feetOrigin.X, feetOrigin.Y)
			end
		end

		local seen = {}
		local anyLine = false
		local nowClock = os.clock()
		originDot.Position = UDim2.fromOffset(origin.X, origin.Y)

		for _, inst in ipairs(sirensFolder:GetChildren()) do
			local id = tonumber(inst.Name)
			if not id or inst:GetAttribute("Dead") == true or inst:GetAttribute("Gone") or inst:GetAttribute("Owner") == LP.UserId then
				continue
			end
			local model = bodies and bodies:FindFirstChild("Siren" .. id)
			if not model or not model:IsDescendantOf(bodies) then continue end

			seen[id] = true
			local entry = getEntry(id)
			local sizeName = inst:GetAttribute("Size")
			local color = COLORS[sizeName] or FALLBACK_COLOR
			local ownerId = inst:GetAttribute("Owner")
			local isPlayer = type(ownerId) == "number" and ownerId > 0 and ownerId ~= LP.UserId
			local displayName = isPlayer
				and ('<font color="#00e5ff"><b>PLAYER</b></font> - ' .. string.upper(tostring(sizeName or "SIREN")))
				or string.upper(tostring(sizeName or "SIREN"))

			if entry.model ~= model or not entry.boxSize or (nowClock - (entry.boxAt or 0)) >= 0.12 then
				local okBox, boxCFrame, boxSize = pcall(model.GetBoundingBox, model)
				if okBox and typeof(boxCFrame) == "CFrame" and typeof(boxSize) == "Vector3" then
					entry.model = model
					entry.boxCenter = boxCFrame.Position
					entry.boxSize = boxSize
					entry.boxAt = nowClock
				end
			end
			local center = entry.boxCenter
			local boxSize = entry.boxSize
			if not center or not boxSize then continue end

			local top = center + Vector3.new(0, boxSize.Y * 0.5, 0)
			local distNow = (center - fromPos).Magnitude
			if distNow > state.MaxDistance then
				hideEntryVisuals(entry, false)
				continue
			end

			if entry.disabledMarks then
				for mark in pairs(entry.disabledMarks) do
					if not mark or not mark.Parent then entry.disabledMarks[mark] = nil end
				end
			end
			if state.Outline and bodies and (not entry.markScanAt or nowClock - entry.markScanAt >= 0.5) then
				entry.markScanAt = nowClock
				local function disableHighlightsIn(container, matchAdornee)
					if not container then return end
					for _, child in ipairs(container:GetChildren()) do
						if child:IsA("Highlight") and child ~= entry.highlight and child.Name ~= "SakizuOutline" then
							if not matchAdornee or child.Adornee == model then
								if child.Enabled then
									child.Enabled = false
									entry.disabledMarks = entry.disabledMarks or {}
									entry.disabledMarks[child] = true
								end
							end
						end
					end
				end
				disableHighlightsIn(bodies, true)
				disableHighlightsIn(fxFolder, true)
			end

			local centerScreen, centerOnScreen = camera:WorldToViewportPoint(center)
			local topScreen, topOnScreen = camera:WorldToViewportPoint(top)
			local feetScreen, feetOnScreen = camera:WorldToViewportPoint(center - Vector3.new(0, boxSize.Y * 0.46, 0))

			local centerOk = typeof(centerScreen) == "Vector3" and centerOnScreen == true and centerScreen.Z > 0
			local topOk = typeof(topScreen) == "Vector3" and topOnScreen == true and topScreen.Z > 0
			local feetOk = typeof(feetScreen) == "Vector3" and feetOnScreen == true and feetScreen.Z > 0
			local anyVisible = centerOk or topOk or feetOk

			if state.Line and anyVisible and feetOk then
				local target = Vector2.new(math.clamp(feetScreen.X, 0, viewport.X), math.clamp(feetScreen.Y, 0, viewport.Y))
				local delta = target - origin
				local length = delta.Magnitude
				entry.line.Visible = length > 1
				entry.line.Position = UDim2.fromOffset(origin.X + delta.X * 0.5, origin.Y + delta.Y * 0.5)
				entry.line.Size = UDim2.fromOffset(length, 1)
				entry.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
				if entry.lastColor ~= color then
					entry.lastColor = color
					local seq = ColorSequence.new({ ColorSequenceKeypoint.new(0, color), ColorSequenceKeypoint.new(1, color) })
					entry.gradient.Color = seq
					entry.glowGradient.Color = seq
				end
				entry.glow.Visible = entry.line.Visible
				entry.glow.Position = entry.line.Position
				entry.glow.Size = UDim2.fromOffset(length, 4)
				entry.glow.Rotation = entry.line.Rotation
				if entry.line.Visible then anyLine = true end
			else
				entry.line.Visible = false
				entry.glow.Visible = false
			end

			if (state.Name or state.Distance) and anyVisible then
				local anchor = topOk and topScreen or centerScreen
				local distance = math.floor(distNow + 0.5)
				entry.label.Visible = true
				entry.label.Position = UDim2.fromOffset(
					math.clamp(anchor.X, 60, math.max(60, viewport.X - 60)),
					math.clamp(anchor.Y - 4, 14, math.max(14, viewport.Y - 14))
				)
				entry.label.Text = state.Name and state.Distance and string.format("[%d] %s", distance, displayName)
					or state.Name and displayName
					or string.format("[%d]", distance)
				entry.label.TextColor3 = color
			else
				entry.label.Visible = false
			end

			if state.Offscreen and not anyVisible then
				local camSpace = camera.CFrame:PointToObjectSpace(center)
				local cx, cy = viewport.X * 0.5, viewport.Y * 0.5
				local dx, dy = camSpace.X, -camSpace.Y
				if camSpace.Z > 0 then dy = math.abs(dy) end
				if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then dx, dy = 0, 1 end
				local margin = 46
				local scale = math.min((cx - margin) / math.max(math.abs(dx), 0.001), (cy - margin) / math.max(math.abs(dy), 0.001))
				local ex, ey = cx + dx * scale, cy + dy * scale
				local len = math.max(math.sqrt(dx * dx + dy * dy), 0.001)
				entry.offArrow.Visible = true
				entry.offArrow.Position = UDim2.fromOffset(ex, ey)
				entry.offArrow.Rotation = math.deg(math.atan2(dy, dx)) + 90
				entry.offArrow.TextColor3 = color
				entry.offLabel.Position = UDim2.fromOffset(
					math.clamp(ex - dx / len * 26, 60, math.max(60, viewport.X - 60)),
					math.clamp(ey - dy / len * 26, 24, math.max(24, viewport.Y - 24))
				)
				local distance = math.floor(distNow + 0.5)
				entry.offLabel.Text = state.Name and state.Distance and string.format("[%d] %s", distance, displayName)
					or state.Name and displayName
					or state.Distance and string.format("[%d]", distance)
					or ""
				entry.offLabel.Visible = state.Name or state.Distance
				entry.offLabel.TextColor3 = color
			else
				entry.offArrow.Visible = false
				entry.offLabel.Visible = false
			end

			if state.Outline and bodies then
				local camDist = (center - camera.CFrame.Position).Magnitude
				if not entry.highlight or entry.highlight.Parent ~= bodies or entry.highlight.Adornee ~= model then
					if entry.highlight then entry.highlight:Destroy() end
					local highlight = Instance.new("Highlight")
					highlight.Name = "SakizuOutline"
					highlight.Adornee = model
					highlight.FillTransparency = 1
					highlight.OutlineTransparency = 0
					highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					highlight.Parent = bodies
					entry.highlight = highlight
				end
				entry.highlight.Enabled = true
				entry.highlight.OutlineColor = color
				entry.highlight.OutlineTransparency = 0
				entry.highlight.FillColor = color
				entry.highlight.FillTransparency = camDist > 800 and 0.88 or 1
			elseif entry.highlight then
				entry.highlight.Enabled = false
			end
		end

		originDot.Visible = state.Line and anyLine

		for id in pairs(entries) do
			if not seen[id] then destroyEntry(id) end
		end
	end)
	espTickBusy = false
end))

table.insert(conns, UIS.InputBegan:Connect(function(input, gameProcessed)
	if not alive or gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
		else
			root.Visible = not root.Visible
		end
	end
end))
