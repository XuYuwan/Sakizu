local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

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
	FlySpeed = 50,
	CFrameOn = false,
	CFrameSpeed = 60,
	MoveMode = "CFRAME",
	Fly = false,
	Tab = "COMBAT",
	SilentAim = false,
	ShowFov = true,
	FovRadius = 140,
	NoRecoil = false,
	NoSpread = false,
	AutoTeleportBonus = false,
}
local configPath = "SAKIZU/Config/" .. tostring(game.PlaceId) .. "/configs.json"
local lastSavedConfig = nil
local saveFailures = 0
local function saveConfig()
	if not writefile or saveFailures >= 5 then
		return
	end
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(state)
	end)
	if not ok or encoded == lastSavedConfig then
		return
	end
	local saved = pcall(function()
		if makefolder then
			pcall(makefolder, "SAKIZU")
			pcall(makefolder, "SAKIZU/Config")
			local folder = configPath:match("^(.*)/[^/]+$")
			if folder then
				pcall(makefolder, folder)
			end
		end
		writefile(configPath, encoded)
	end)
	if saved then
		lastSavedConfig = encoded
		saveFailures = 0
	else
		saveFailures += 1
	end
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
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui then
			table.insert(hosts, hui)
		end
	end
	local playerGui = LP:FindFirstChildOfClass("PlayerGui")
	if playerGui and playerGui ~= hosts[1] then
		table.insert(hosts, playerGui)
	end
	for _, host in ipairs(hosts) do
		for _ = 1, 10 do
			local old = host:FindFirstChild("SAKIZU_SIREN_ESP")
			if not old then
				break
			end
			old:Destroy()
		end
	end
	if hosts[1] then
		gui.Parent = hosts[1]
		parentOk = gui.Parent ~= nil
	end
end)
if not parentOk then
	gui:Destroy()
	return
end
local configSource = nil
if isfile and readfile then
	for _, path in ipairs({ configPath, "SAKIZU/Config/SirenINVASION/configs.json" }) do
		local okFile, resultFile = pcall(isfile, path)
		if okFile and resultFile == true then
			configSource = path
			break
		end
	end
end
if configSource then
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(readfile(configSource))
	end)
	if ok and type(decoded) == "table" then
		for key, value in pairs(state) do
			if type(decoded[key]) == type(value) then
				state[key] = decoded[key]
			end
		end
		if state.MaxDistance ~= state.MaxDistance then
			state.MaxDistance = 3000
		end
		if state.FlySpeed ~= state.FlySpeed then
			state.FlySpeed = 50
		end
		if state.CFrameSpeed ~= state.CFrameSpeed then
			state.CFrameSpeed = 60
		end
		if state.FovRadius ~= state.FovRadius then
			state.FovRadius = 140
		end
		state.MaxDistance = math.clamp(math.floor(state.MaxDistance / 100 + 0.5) * 100, 100, 5000)
		state.FlySpeed = math.clamp(math.floor(state.FlySpeed + 0.5), 16, 300)
		state.CFrameSpeed = math.clamp(math.floor(state.CFrameSpeed + 0.5), 16, 200)
		state.FovRadius = math.clamp(math.floor(state.FovRadius + 0.5), 20, 600)
		if state.MoveMode ~= "CFRAME" and state.MoveMode ~= "VELOCITY" then
			state.MoveMode = "CFRAME"
		end
		if state.Tab ~= "COMBAT" and state.Tab ~= "ESP" and state.Tab ~= "PLAYER" then
			state.Tab = "COMBAT"
		end
	end
end

local conns = {}
local alive = true
task.spawn(function()
	while alive do
		task.wait(1)
		if alive then
			saveConfig()
		end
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

local originCorner = Instance.new("UICorner")
originCorner.CornerRadius = UDim.new(1, 0)
originCorner.Parent = originDot

local fovCircle = nil
if Drawing then
	pcall(function()
		fovCircle = Drawing.new("Circle")
		fovCircle.Thickness = 1.5
		fovCircle.NumSides = 64
		fovCircle.Filled = false
		fovCircle.Transparency = 0.85
		fovCircle.Color = Color3.fromRGB(237, 237, 237)
		fovCircle.Visible = false
	end)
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
function UI.toggle(parent, text, y, initial, onSet)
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
		on = v == true
		if onSet then
			onSet(on)
		end
		accent.Visible = on
		inner.Visible = on
		row.BackgroundTransparency = on and 0 or 1
		box.BackgroundColor3 = on and WHITE or DARK
		stateLbl.Text = on and "ON" or "OFF"
		stateLbl.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
	end
	row.Activated:Connect(function()
		set(not on)
	end)
end
function UI.slider(parent, x, y, w, frac, opts, onRel)
	local track = UI.button(parent, x, y, w, 24)
	local rail = UI.frame(track, 8, 10, nil, 4,
		{ Size = UDim2.new(1, -16, 0, 4), BackgroundColor3 = ROWHL })
	local fill = UI.frame(rail, nil, nil, nil, nil,
		{ Size = UDim2.fromScale(frac, 1), BackgroundColor3 = WHITE })
	local knob = UI.frame(rail, nil, nil, 8, 14,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(frac, 0, 0.5, 0), BackgroundColor3 = WHITE })
	local function setFrac(f)
		fill.Size = UDim2.fromScale(f, 1)
		knob.Position = UDim2.new(f, 0, 0.5, 0)
	end
	local active = nil
	local function setActive(inp)
		active = inp
	end
	local function setFromX(px)
		local inset = 8 * opts.scale()
		local rel = math.clamp((px - track.AbsolutePosition.X - inset) / math.max(1, track.AbsoluteSize.X - inset * 2), 0, 1)
		if rel ~= rel then
			return
		end
		local snapped = onRel(rel)
		setFrac(type(snapped) == "number" and snapped == snapped and math.clamp(snapped, 0, 1) or rel)
	end
	table.insert(opts.conns, RunService.RenderStepped:Connect(function()
		if active and active.UserInputType == Enum.UserInputType.MouseButton1 then
			if UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				setFromX(UIS:GetMouseLocation().X)
			else
				setActive(nil)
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
			setActive(inp)
			setFromX(inp.Position.X)
		end
	end)
	table.insert(opts.conns, UIS.InputChanged:Connect(function(inp)
		if not active then
			return
		end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			setActive(nil)
			return
		end
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if inp == active or mouseMove then
			setFromX(inp.Position.X)
		end
	end))
	table.insert(opts.conns, UIS.InputEnded:Connect(function(inp)
		if inp == active then
			setActive(nil)
		end
	end))
	table.insert(opts.conns, UIS.WindowFocusReleased:Connect(function()
		setActive(nil)
	end))
	return { track = track, fill = fill, knob = knob, set = function(f)
		setFrac(f)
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
		Font = PX, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = WHITE })
	gui.Destroying:Connect(function()
		tween:Cancel()
	end)
	task.spawn(function()
		local target = "rscripts.net/@sakizu"
		local chars = "!<>-_\\/[]{}=+*^?#01"
		while alive do
			for step = 0, #target * 2 do
				if not alive then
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
			while alive and os.clock() < holdUntil do
				task.wait(0.1)
			end
		end
	end)
end

local ROOT_W = 220
local root = UI.frame(gui, 20, 90, ROOT_W, 328,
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

local combatPage = UI.frame(root, 0, 68, nil, 228,
	{ Size = UDim2.new(1, 0, 0, 228), BackgroundTransparency = 1 })
local espPage = UI.frame(root, 0, 68, nil, 220,
	{ Size = UDim2.new(1, 0, 0, 220), BackgroundTransparency = 1, Visible = false })
local playerPage = UI.frame(root, 0, 68, nil, 220,
	{ Size = UDim2.new(1, 0, 0, 220), BackgroundTransparency = 1, Visible = false })
local combatTab = UI.button(root, 10, 36, 62, 28, { Text = "COMBAT", TextSize = 9, TextColor3 = Color3.fromRGB(10, 10, 10), BackgroundColor3 = WHITE })
local espTab = UI.button(root, 78, 36, 62, 28, { Text = "ESP", TextSize = 9, TextColor3 = GREY })
local playerTab = UI.button(root, 146, 36, 64, 28, { Text = "PLAYER", TextSize = 9, TextColor3 = GREY })
local PAGE_HEIGHTS = { COMBAT = 328, ESP = 304, PLAYER = 286 }
local function showPage(page)
	state.Tab = page
	root.Size = UDim2.fromOffset(ROOT_W, PAGE_HEIGHTS[page] or 328)
	fitScale()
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

UI.toggle(combatPage, "SILENT AIM", 8, state.SilentAim,
	function(v) state.SilentAim = v end)
UI.toggle(combatPage, "SHOW FOV", 36, state.ShowFov,
	function(v) state.ShowFov = v end)
UI.label(combatPage, "FOV RADIUS", 10, 64, 200, 16,
	{ TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
local FOV_MIN, FOV_MAX = 20, 600
local function fovFrac(value)
	return (value - FOV_MIN) / (FOV_MAX - FOV_MIN)
end
local fovInput = UI.new("TextBox", combatPage, {
	Position = UDim2.fromOffset(158, 82), Size = UDim2.fromOffset(52, 24),
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Font = Enum.Font.Arcade, TextSize = 11, TextColor3 = WHITE,
	Text = tostring(state.FovRadius), ClearTextOnFocus = false,
	PlaceholderText = tostring(state.FovRadius), PlaceholderColor3 = GREY,
})
local fovSlider = UI.slider(combatPage, 10, 82, 140, fovFrac(state.FovRadius),
	{ conns = conns, scale = function() return rootScale.Scale end },
	function(rel)
		local value = math.clamp(math.floor(FOV_MIN + rel * (FOV_MAX - FOV_MIN) + 0.5), FOV_MIN, FOV_MAX)
		state.FovRadius = value
		fovInput.Text = tostring(value)
		return fovFrac(value)
	end)
local fovFocusText = nil
table.insert(conns, fovInput.Focused:Connect(function()
	fovFocusText = fovInput.Text
end))
table.insert(conns, fovInput.FocusLost:Connect(function()
	if fovInput.Text == fovFocusText then
		fovInput.Text = tostring(state.FovRadius)
		return
	end
	local typed = tonumber(fovInput.Text)
	if typed and typed == typed then
		local value = math.clamp(math.floor(typed + 0.5), FOV_MIN, FOV_MAX)
		state.FovRadius = value
		fovInput.Text = tostring(value)
		fovSlider.set(fovFrac(value))
	else
		fovInput.Text = tostring(state.FovRadius)
	end
end))
UI.toggle(combatPage, "NO RECOIL", 114, state.NoRecoil,
	function(v) state.NoRecoil = v end)
UI.toggle(combatPage, "NO SPREAD", 142, state.NoSpread,
	function(v) state.NoSpread = v end)
UI.toggle(combatPage, "AUTO ZONE", 174, state.AutoTeleportBonus,
	function(v) state.AutoTeleportBonus = v end)
local sirenEspPage = UI.frame(espPage, 0, 6, nil, 214,
	{ Size = UDim2.new(1, 0, 0, 214), BackgroundTransparency = 1 })
UI.toggle(sirenEspPage, "NAME", 0, state.Name, function(v) state.Name = v end)
UI.toggle(sirenEspPage, "LINE", 28, state.Line, function(v) state.Line = v end)
UI.toggle(sirenEspPage, "DISTANCE", 56, state.Distance, function(v) state.Distance = v end)
UI.toggle(sirenEspPage, "OUTLINE", 84, state.Outline, function(v) state.Outline = v end)
UI.toggle(sirenEspPage, "OFFSCREEN", 112, state.Offscreen, function(v) state.Offscreen = v end)

UI.label(sirenEspPage, "MAX DISTANCE", 10, 142, 200, 16,
	{ TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
local DIST_MIN, DIST_MAX, DIST_STEP = 100, 5000, 100
local function distFrac(value)
	return (value - DIST_MIN) / (DIST_MAX - DIST_MIN)
end
local distInput = UI.new("TextBox", sirenEspPage, {
	Position = UDim2.fromOffset(158, 158), Size = UDim2.fromOffset(52, 24),
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Font = Enum.Font.Arcade, TextSize = 11, TextColor3 = WHITE,
	Text = tostring(state.MaxDistance), ClearTextOnFocus = false,
	PlaceholderText = tostring(state.MaxDistance), PlaceholderColor3 = GREY,
})
local distSlider = UI.slider(sirenEspPage, 10, 158, 140, distFrac(state.MaxDistance),
	{ conns = conns, scale = function() return rootScale.Scale end },
	function(rel)
		local value = math.clamp(
			math.floor((DIST_MIN + rel * (DIST_MAX - DIST_MIN)) / DIST_STEP + 0.5) * DIST_STEP,
			DIST_MIN, DIST_MAX)
		state.MaxDistance = value
		distInput.Text = tostring(value)
		return distFrac(value)
	end)
local distFocusText = nil
table.insert(conns, distInput.Focused:Connect(function()
	distFocusText = distInput.Text
end))
table.insert(conns, distInput.FocusLost:Connect(function()
	if distInput.Text == distFocusText then
		distInput.Text = tostring(state.MaxDistance)
		return
	end
	local typed = tonumber(distInput.Text)
	if typed and typed == typed then
		local value = math.clamp(
			math.floor(typed / DIST_STEP + 0.5) * DIST_STEP, DIST_MIN, DIST_MAX)
		state.MaxDistance = value
		distInput.Text = tostring(value)
		distSlider.set(distFrac(value))
	else
		distInput.Text = tostring(state.MaxDistance)
	end
end))

local function checkBtn(parent, x, y, initial, onSet)
	local on = initial == true
	local btn = UI.button(parent, x, y, 24, 24,
		{ BackgroundTransparency = 1, BorderSizePixel = 0 })
	local box, inner = UI.checkbox(btn, 3, 3, on)
	btn.Activated:Connect(function()
		on = not on
		box.BackgroundColor3 = on and WHITE or DARK
		inner.Visible = on
		onSet(on)
	end)
	return btn
end
local function speedRow(label, y, minV, maxV, getValue, setValue)
	if label then
		UI.label(playerPage, label, 10, y, 200, 16,
			{ TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
	end
	local function frac(value)
		return (value - minV) / (maxV - minV)
	end
	local input = UI.new("TextBox", playerPage, {
		Position = UDim2.fromOffset(158, y + 18), Size = UDim2.fromOffset(52, 24),
		BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
		Font = Enum.Font.Arcade, TextSize = 11, TextColor3 = WHITE,
		Text = tostring(getValue()), ClearTextOnFocus = false,
		PlaceholderText = tostring(getValue()), PlaceholderColor3 = GREY,
	})
	local slider = UI.slider(playerPage, 42, y + 18, 108, frac(getValue()),
		{ conns = conns, scale = function() return rootScale.Scale end },
		function(rel)
			local value = math.clamp(math.floor(minV + rel * (maxV - minV) + 0.5), minV, maxV)
			setValue(value)
			input.Text = tostring(value)
			return frac(value)
		end)
	local focusText = nil
	table.insert(conns, input.Focused:Connect(function()
		focusText = input.Text
	end))
	table.insert(conns, input.FocusLost:Connect(function()
		if input.Text == focusText then
			input.Text = tostring(getValue())
			return
		end
		local typed = tonumber(input.Text)
		if typed and typed == typed then
			local value = math.clamp(math.floor(typed + 0.5), minV, maxV)
			setValue(value)
			input.Text = tostring(value)
			slider.set(frac(value))
		else
			input.Text = tostring(getValue())
		end
	end))
end
local moveGroup = UI.frame(playerPage, 6, 4, 208, 84, { BackgroundTransparency = 1 })
local moveStroke = Instance.new("UIStroke")
moveStroke.Color = Color3.fromRGB(210, 210, 210)
moveStroke.Thickness = 1
moveStroke.Transparency = 0.3
moveStroke.Parent = moveGroup
checkBtn(playerPage, 10, 56, state.CFrameOn, function(v) state.CFrameOn = v end)
UI.label(playerPage, "MOVEMENT SPEED", 14, 10, 200, 16, { TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left })
speedRow(nil, 38, 16, 200,
	function() return state.CFrameSpeed end,
	function(v) state.CFrameSpeed = v end)
local cframeModeBtn = UI.button(playerPage, 10, 28, 98, 24, { Text = "CFRAME", TextSize = 9 })
local velocityModeBtn = UI.button(playerPage, 112, 28, 98, 24, { Text = "VELOCITY", TextSize = 9 })
local function paintMoveMode()
	local isCFrame = state.MoveMode == "CFRAME"
	cframeModeBtn.BackgroundColor3 = isCFrame and WHITE or DARK
	cframeModeBtn.TextColor3 = isCFrame and Color3.fromRGB(10, 10, 10) or GREY
	velocityModeBtn.BackgroundColor3 = isCFrame and DARK or WHITE
	velocityModeBtn.TextColor3 = isCFrame and GREY or Color3.fromRGB(10, 10, 10)
end
cframeModeBtn.Activated:Connect(function()
	state.MoveMode = "CFRAME"
	paintMoveMode()
end)
velocityModeBtn.Activated:Connect(function()
	state.MoveMode = "VELOCITY"
	paintMoveMode()
end)
paintMoveMode()
checkBtn(playerPage, 10, 118, state.Fly, function(v) state.Fly = v end)
speedRow("FLY", 100, 16, 300,
	function() return state.FlySpeed end,
	function(v) state.FlySpeed = v end)
UI.label(playerPage, "PC: WASD + MOUSE AIM", 10, 152, 200, 14,
	{ TextSize = 8, TextColor3 = GREY })
UI.label(playerPage, "MOBILE: JOYSTICK + CAMERA AIM", 10, 168, 200, 14,
	{ TextSize = 8, TextColor3 = GREY })
local flyUpBtn = UI.button(gui, nil, nil, 56, 56, {
	Position = UDim2.new(1, -76, 1, -196), Text = "UP", TextSize = 11,
	BackgroundTransparency = 0.35, Visible = false, ZIndex = 10 })
local flyDownBtn = UI.button(gui, nil, nil, 56, 56, {
	Position = UDim2.new(1, -76, 1, -132), Text = "DOWN", TextSize = 11,
	BackgroundTransparency = 0.35, Visible = false, ZIndex = 10 })
local flyUp, flyDown = false, false
flyUpBtn.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
		flyUp = true
	end
end)
flyUpBtn.InputEnded:Connect(function() flyUp = false end)
flyDownBtn.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
		flyDown = true
	end
end)
flyDownBtn.InputEnded:Connect(function() flyDown = false end)
table.insert(conns, UIS.WindowFocusReleased:Connect(function()
	flyUp, flyDown = false, false
end))
local flyVel = Vector3.zero
local flyActive = false
local flyConstraint = nil
local flyAttachment = nil
local flyRoot = nil
table.insert(conns, RunService.Heartbeat:Connect(function(dt)
	local character = LP.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart then
		flyUpBtn.Visible = false
		flyDownBtn.Visible = false
		flyUp, flyDown = false, false
		flyActive = false
		flyVel = Vector3.zero
		flyRoot = nil
		if flyConstraint then
			flyConstraint:Destroy()
			flyConstraint = nil
		end
		if flyAttachment then
			flyAttachment:Destroy()
			flyAttachment = nil
		end
		return
	end
	if state.CFrameOn and not state.Fly and humanoid.Health > 0 and not humanoid.Sit then
		local moveDir = humanoid.MoveDirection * Vector3.new(1, 0, 1)
		if moveDir.Magnitude > 0.01 then
			if state.MoveMode == "VELOCITY" then
				local vel = moveDir.Unit * state.CFrameSpeed
				rootPart.AssemblyLinearVelocity = Vector3.new(vel.X, rootPart.AssemblyLinearVelocity.Y, vel.Z)
			else
				local step = moveDir.Unit * state.CFrameSpeed * math.min(dt, 0.05)
				character:PivotTo(rootPart.CFrame + step)
			end
		end
	end
	local touchUI = UIS.TouchEnabled and not UIS.KeyboardEnabled
	flyUpBtn.Visible = state.Fly and touchUI
	flyDownBtn.Visible = state.Fly and touchUI
	if not flyUpBtn.Visible then
		flyUp, flyDown = false, false
	end
	if not state.Fly then
		if flyActive then
			flyActive = false
			humanoid.PlatformStand = false
		end
		if flyConstraint then
			flyConstraint:Destroy()
			flyConstraint = nil
		end
		if flyAttachment then
			flyAttachment:Destroy()
			flyAttachment = nil
		end
		flyRoot = nil
		flyVel = Vector3.zero
		flyUp, flyDown = false, false
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		flyVel = Vector3.zero
		if flyConstraint then
			flyConstraint.VectorVelocity = Vector3.zero
		end
		return
	end
	flyActive = true
	if not humanoid.PlatformStand then
		humanoid.PlatformStand = true
	end
	local move = humanoid.MoveDirection
	local wish = Vector3.zero
	if move.Magnitude > 0.001 then
		local localMove = camera.CFrame:VectorToObjectSpace(move)
		local flatMag = math.sqrt(localMove.X * localMove.X + localMove.Z * localMove.Z)
		if flatMag > 0.001 then
			wish = (camera.CFrame.LookVector * -localMove.Z + camera.CFrame.RightVector * localMove.X)
				/ flatMag * math.min(move.Magnitude, 1)
		end
	end
	local vertical = 0
	if UIS:IsKeyDown(Enum.KeyCode.Space) or flyUp then
		vertical += 1
	end
	if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.C) or flyDown then
		vertical -= 1
	end
	local target = wish * state.FlySpeed + Vector3.new(0, vertical * state.FlySpeed * 0.8, 0)
	local alpha = 1 - math.exp(-10 * math.min(dt, 0.05))
	flyVel = flyVel:Lerp(target, alpha)
	if flyRoot ~= rootPart or not flyConstraint or not flyConstraint.Parent then
		if flyConstraint then
			flyConstraint:Destroy()
		end
		if flyAttachment then
			flyAttachment:Destroy()
		end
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
end))

local lastTeleportAt = 0
table.insert(conns, RunService.Heartbeat:Connect(function()
	if not alive or not state.AutoTeleportBonus or state.Fly then
		return
	end
	local character = LP.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart or humanoid.Health <= 0 or humanoid.Sit then
		return
	end
	if workspace:GetAttribute("HotPhase") == "On" then
		local at = workspace:GetAttribute("HotAt")
		local radius = workspace:GetAttribute("HotR")
		if typeof(at) ~= "Vector3" or type(radius) ~= "number" or radius ~= radius then
			local ok, zones = pcall(function()
				return require(ReplicatedStorage.Shared.Configs.HotZones)
			end)
			local entry = ok and zones.By and zones.By[workspace:GetAttribute("HotZone")]
			if entry then
				at = typeof(at) == "Vector3" and at or entry.At
				if type(radius) ~= "number" or radius ~= radius then
					radius = entry.R
				end
			end
			if type(radius) ~= "number" or radius ~= radius then
				radius = 200
			end
		end
		if typeof(at) == "Vector3" then
			local flat = (rootPart.Position - at) * Vector3.new(1, 0, 1)
			if flat.Magnitude > radius
				and os.clock() - lastTeleportAt >= 5 then
				lastTeleportAt = os.clock()
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { character }
				local hit = workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -600, 0), params)
				local target = hit and hit.Position + Vector3.new(0, 60, 0) or at + Vector3.new(0, 60, 0)
				character:PivotTo(CFrame.new(target) * (rootPart.CFrame - rootPart.Position))
				rootPart.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
end))

UI.footer(root)
fitScale()
table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))

local entries = {}
local disabledGameMarks = {}
local function restoreGameMarks()
	if next(disabledGameMarks) == nil then
		return
	end
	for mark, info in pairs(disabledGameMarks) do
		disabledGameMarks[mark] = nil
		if info.conn then
			info.conn:Disconnect()
		end
		pcall(function()
			mark.Enabled = true
			mark.Parent = info.parent
		end)
	end
end
local function sequesterHighlight(mark, parent)
	if disabledGameMarks[mark] then
		return false
	end
	local info = { parent = parent }
	disabledGameMarks[mark] = info
	info.conn = mark.Destroying:Connect(function()
		disabledGameMarks[mark] = nil
	end)
	mark.Enabled = false
	mark.Parent = nil
	return true
end
local function disableGameMarks(bodies, camera)
	local affected = {}
	if not bodies then
		return affected
	end
	local function scanRoot(rootInst)
		if not rootInst then
			return
		end
		for _, child in ipairs(rootInst:GetChildren()) do
			if child:IsA("Highlight") and child.Name ~= "SakizuOutline" and child.Enabled then
				local adornee = child.Adornee
				if adornee and adornee.Parent == bodies and string.match(adornee.Name, "^Siren%d+$") then
					if sequesterHighlight(child, rootInst) then
						affected[adornee] = true
					end
				end
			end
		end
	end
	scanRoot(bodies)
	scanRoot(workspace:FindFirstChild("Fx"))
	scanRoot(camera)
	return affected
end
local function destroyEntry(id)
	local entry = entries[id]
	if not entry then
		return
	end
	entries[id] = nil
	if entry.line then
		entry.line:Destroy()
	end
	if entry.glow then
		entry.glow:Destroy()
	end
	if entry.label then
		entry.label:Destroy()
	end
	if entry.offArrow then
		entry.offArrow:Destroy()
	end
	if entry.offLabel then
		entry.offLabel:Destroy()
	end
	if entry.highlight then
		entry.highlight:Destroy()
	end
end

-- Silent Aim, No Recoil & No Spread Engine (Sirens + Mimics)
local hookedControllers = {}
local combatState = {
	bestPos = nil,
	bestId = 0,
	bestKind = nil,
	bestPart = "Head",
	bestDist = math.huge,
	bestModel = nil,
}

local MimicConfig = nil
pcall(function()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configs = shared and shared:FindFirstChild("Configs")
	local mimicCfg = configs and configs:FindFirstChild("Mimic")
	if mimicCfg then
		MimicConfig = require(mimicCfg)
	end
end)

local function tryRegistry(name)
	local ok, reg = pcall(function()
		return require(ReplicatedStorage.Shared.Lib.ClientRegistry)
	end)
	if ok and reg and reg.TryGet then
		local okGet, ctl = pcall(reg.TryGet, name)
		if okGet then
			return ctl
		end
	end
	return nil
end

local function getSirenHeadPosition(id, inst, model, camera)
	local sirenCtl = tryRegistry("SirenController")
	if sirenCtl and sirenCtl.Get then
		local okGet, entry = pcall(sirenCtl.Get, id)
		if okGet and entry and not entry.dead and entry.rig then
			if entry.rig.Head then
				local okH, headCf = pcall(function()
					return entry.rig:Head()
				end)
				if okH then
					if typeof(headCf) == "CFrame" then
						return headCf.Position
					elseif typeof(headCf) == "Vector3" then
						return headCf
					end
				end
			end
			if entry.head and entry.head.Parent then
				return entry.head.Position
			end
		end
	end
	if model and model.Parent then
		local headPart = model:FindFirstChild("Head", true)
		if headPart and headPart:IsA("BasePart") then
			return headPart.Position
		end
		local okB, cf, size = pcall(function()
			return model:GetBoundingBox()
		end)
		if okB and typeof(cf) == "CFrame" and typeof(size) == "Vector3" then
			return cf.Position + Vector3.new(0, size.Y * 0.42, 0)
		end
	end
	if inst then
		local at = inst:GetAttribute("At")
		if typeof(at) == "Vector3" then
			local scale = tonumber(inst:GetAttribute("Scale")) or 1
			return at + Vector3.new(0, 12 * scale, 0)
		end
	end
	return camera and camera.CFrame.Position or Vector3.zero
end

local function getMimicHeadUpOffset(entry)
	local headCfg = MimicConfig and MimicConfig.Head
	local up = (type(headCfg) == "table" and tonumber(headCfg.Up)) or 0
	local scale = tonumber(entry and (entry.scale or entry.Scale)) or 1
	return up * scale
end

local function isMimicAlive(entry)
	if not entry or entry.dead then
		return false
	end
	local hum = entry.hum or entry.humanoid
	if hum and typeof(hum) == "Instance" and hum:IsA("Humanoid") then
		return hum.Health > 0
	end
	return true
end

local function getMimicAimPoint(entry)
	local root = entry and entry.root
	local char = entry and entry.char
	local isAlien = (entry and (entry.form == nil or entry.form == "")) or false
	local upOffset = getMimicHeadUpOffset(entry)

	local rig = entry and entry.rig
	if rig and rig.by and rig.by.Head then
		local headBone = rig.by.Head
		local ok, cf = pcall(function()
			return headBone.TransformedWorldCFrame
		end)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position + Vector3.new(0, upOffset, 0), entry.head or "Head"
		end
	end

	if rig and type(rig.Head) == "function" then
		local okH, res = pcall(function()
			return rig:Head()
		end)
		if okH then
			if typeof(res) == "CFrame" then
				return res.Position + Vector3.new(0, upOffset, 0), entry.head or "Head"
			elseif typeof(res) == "Vector3" then
				return res + Vector3.new(0, upOffset, 0), entry.head or "Head"
			end
		end
	end

	if entry and entry.head and typeof(entry.head) == "Instance" and entry.head:IsA("BasePart") and entry.head.Parent then
		return entry.head.Position + Vector3.new(0, upOffset, 0), entry.head
	end

	if char and char.Parent then
		local headPart = char:FindFirstChild("Head", true)
		if headPart and headPart:IsA("BasePart") then
			return headPart.Position + Vector3.new(0, upOffset, 0), headPart
		end
	end

	if not root or not root.Parent then
		return nil, "Body"
	end
	local yOffset = isAlien and (root.Size.Y * 0.45 + (entry.hum and entry.hum.HipHeight * 0.35 or 0)) or 0
	return root.Position + Vector3.new(0, yOffset + upOffset, 0), isAlien and "Head" or "Body"
end

local function updateSilentAimTarget(camera, fromPos)
	combatState.bestPos = nil
	combatState.bestId = 0
	combatState.bestKind = nil
	combatState.bestPart = "Head"
	combatState.bestDist = math.huge
	combatState.bestModel = nil

	if not state.SilentAim or not camera then
		return
	end
	local myClass = LP:GetAttribute("Class")
	if myClass == "Siren" or myClass == "Mimic" then
		return
	end

	local vp = camera.ViewportSize
	local center2D = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local bestFov = state.FovRadius

	local sirensFolder = ReplicatedStorage:FindFirstChild("Sirens")
	local bodies = workspace:FindFirstChild("SirenBodies")
	if sirensFolder then
		for _, inst in ipairs(sirensFolder:GetChildren()) do
			local id = tonumber(inst.Name)
			if not id or inst:GetAttribute("Dead") == true or inst:GetAttribute("Gone") or inst:GetAttribute("Owner") == LP.UserId then
				continue
			end
			local model = bodies and bodies:FindFirstChild("Siren" .. id)
			local headPos = getSirenHeadPosition(id, inst, model, camera)
			local dist3D = (headPos - fromPos).Magnitude
			if dist3D > state.MaxDistance then
				continue
			end
			local screenPt, onScreen = camera:WorldToViewportPoint(headPos)
			if onScreen and screenPt.Z > 0 then
				local fovDist = (Vector2.new(screenPt.X, screenPt.Y) - center2D).Magnitude
				if fovDist <= bestFov then
					bestFov = fovDist
					combatState.bestPos = headPos
					combatState.bestId = id
					combatState.bestKind = "Siren"
					combatState.bestPart = "Head"
					combatState.bestDist = dist3D
					combatState.bestModel = model
				end
			end
		end
	end

	local character = LP.Character
	local mimicCtl = tryRegistry("MimicController")
	local mimicList = nil
	if mimicCtl and type(mimicCtl.All) == "function" then
		local okAll, res = pcall(mimicCtl.All)
		if okAll and type(res) == "table" then
			mimicList = res
		end
	end
	if mimicList then
		for _, entry in ipairs(mimicList) do
			local char = entry and entry.char
			local root = entry and entry.root
			local id = tonumber(entry and entry.id) or tonumber(char and char:GetAttribute("MimicId")) or 0
			if id == 0 or not isMimicAlive(entry) or char == character or not root or not root.Parent then
				continue
			end
			local aimPos, partName = getMimicAimPoint(entry)
			if not aimPos then
				continue
			end
			local dist3D = (aimPos - fromPos).Magnitude
			if dist3D > state.MaxDistance then
				continue
			end
			local screenPt, onScreen = camera:WorldToViewportPoint(aimPos)
			if onScreen and screenPt.Z > 0 then
				local fovDist = (Vector2.new(screenPt.X, screenPt.Y) - center2D).Magnitude
				if fovDist <= bestFov then
					bestFov = fovDist
					combatState.bestPos = aimPos
					combatState.bestId = id
					combatState.bestKind = "Mimic"
					combatState.bestPart = partName
					combatState.bestDist = dist3D
					combatState.bestModel = char
				end
			end
		end
	else
		for _, model in ipairs(CollectionService:GetTagged("Mimic")) do
			if not model:IsA("Model") or model == character or Players:GetPlayerFromCharacter(model) then
				continue
			end
			local hum = model:FindFirstChildOfClass("Humanoid")
			local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
			local id = tonumber(model:GetAttribute("MimicId")) or 0
			if id == 0 or not root or (hum and hum.Health <= 0) then
				continue
			end
			local headPart = model:FindFirstChild("Head", true)
			local upOffset = getMimicHeadUpOffset({ scale = model:GetAttribute("Scale") })
			local aimPos = ((headPart and headPart:IsA("BasePart")) and headPart.Position or root.Position)
				+ Vector3.new(0, upOffset, 0)
			local dist3D = (aimPos - fromPos).Magnitude
			if dist3D > state.MaxDistance then
				continue
			end
			local screenPt, onScreen = camera:WorldToViewportPoint(aimPos)
			if onScreen and screenPt.Z > 0 then
				local fovDist = (Vector2.new(screenPt.X, screenPt.Y) - center2D).Magnitude
				if fovDist <= bestFov then
					bestFov = fovDist
					combatState.bestPos = aimPos
					combatState.bestId = id
					combatState.bestKind = "Mimic"
					combatState.bestPart = headPart or "Body"
					combatState.bestDist = dist3D
					combatState.bestModel = model
				end
			end
		end
	end
end

local function installCombatHooks()
	if not alive then
		return
	end

	local weaponCtl = tryRegistry("WeaponController")
	if weaponCtl and type(weaponCtl.Trace) == "function" and not hookedControllers.WeaponController then
		hookedControllers.WeaponController = true
		local origTrace = weaponCtl.Trace
		weaponCtl.Trace = function(origin, dir, range, p8)
			if alive and state.SilentAim and combatState.bestPos and combatState.bestId ~= 0 then
				local targetDist = (combatState.bestPos - origin).Magnitude
				if targetDist <= (range or 3000) then
					local aimDir = (combatState.bestPos - origin).Unit
					return combatState.bestPos, combatState.bestId, combatState.bestPart, -aimDir
				end
			end
			return origTrace(origin, dir, range, p8)
		end
	end

	local sirenCtl = tryRegistry("SirenController")
	if sirenCtl and type(sirenCtl.Raycast) == "function" and not hookedControllers.SirenController then
		hookedControllers.SirenController = true
		local origSirenRay = sirenCtl.Raycast
		sirenCtl.Raycast = function(origin, dir, maxDist)
			if alive and state.SilentAim and combatState.bestKind == "Siren" and combatState.bestPos and combatState.bestId ~= 0 then
				local dist = (combatState.bestPos - origin).Magnitude
				if dist <= (maxDist or 3000) then
					return dist, combatState.bestId, combatState.bestPos, combatState.bestPart
				end
			end
			return origSirenRay(origin, dir, maxDist)
		end
	end

	local mimicCtl = tryRegistry("MimicController")
	if mimicCtl and type(mimicCtl.Raycast) == "function" and not hookedControllers.MimicController then
		hookedControllers.MimicController = true
		local origMimicRay = mimicCtl.Raycast
		mimicCtl.Raycast = function(origin, dir, maxDist, skipSettled)
			if alive and state.SilentAim and combatState.bestKind == "Mimic" and combatState.bestPos and combatState.bestId ~= 0 then
				local dist = (combatState.bestPos - origin).Magnitude
				if dist <= (maxDist or 3000) then
					return dist, combatState.bestId, combatState.bestPos, combatState.bestPart
				end
			end
			return origMimicRay(origin, dir, maxDist, skipSettled)
		end
	end

	if not hookedControllers.WeaponMods and getgc then
		hookedControllers.WeaponMods = true
		pcall(function()
			for _, fn in ipairs(getgc(false)) do
				if type(fn) == "function" and islclosure and islclosure(fn) and debug and debug.getinfo then
					local info = debug.getinfo(fn)
					if info and info.source and string.find(info.source, "WeaponController", 1, true) then
						local ups = debug.getupvalues and debug.getupvalues(fn)
						if ups then
							for name, val in pairs(ups) do
								if name == "recoil" and type(val) == "function" then
									debug.setupvalue(fn, name, function(w, perk, scale)
										if alive and state.NoRecoil then
											return
										end
										return val(w, perk, scale)
									end)
								elseif name == "spreadNow" and type(val) == "function" then
									debug.setupvalue(fn, name, function(w)
										if alive and state.NoSpread then
											return 0
										end
										return val(w)
									end)
								end
							end
						end
					end
				end
			end
		end)
	end
end

task.spawn(function()
	for _ = 1, 15 do
		if not alive then
			return
		end
		installCombatHooks()
		if hookedControllers.WeaponController
			and hookedControllers.SirenController
			and hookedControllers.MimicController
			and hookedControllers.WeaponMods then
			return
		end
		task.wait(1)
	end
end)

local function cleanup()
	saveConfig()
	alive = false
	restoreGameMarks()
	if fovCircle then
		pcall(function()
			fovCircle.Visible = false
			fovCircle:Remove()
		end)
		fovCircle = nil
	end
	do
		local character = LP.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and flyActive then
			humanoid.PlatformStand = false
		end
		if flyConstraint then
			flyConstraint:Destroy()
			flyConstraint = nil
		end
		if flyAttachment then
			flyAttachment:Destroy()
			flyAttachment = nil
		end
	end
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	conns = {}
	for id in pairs(entries) do
		destroyEntry(id)
	end
	if gui then
		gui:Destroy()
	end
end
gui.Destroying:Connect(function()
	if alive then
		cleanup()
	end
end)

closeBtn.Activated:Connect(function()
	cleanup()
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
	table.insert(conns, UIS.InputChanged:Connect(function(inp)
		if not active then
			return
		end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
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
	table.insert(conns, UIS.InputEnded:Connect(function(inp)
		if inp == active then
			active = nil
		end
	end))
	table.insert(conns, UIS.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(iconBtn, iconBtn)

local panelDrag = nil
local panelDragStart = nil
local panelFrameStart = nil
table.insert(conns, UIS.InputBegan:Connect(function(inp)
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
	if relY >= 34 and relY <= 66 and relX >= 8 and relX <= 212 then
		return
	end
	if (combatPage.Visible or espPage.Visible or playerPage.Visible) and relY >= 66 and relY <= root.Size.Y.Offset - 34 and relX >= 8 and relX <= 212 then
		return
	end
	if relY < 34 and relX >= 158 then
		return
	end
	panelDrag = inp
	panelDragStart = inp.Position
	panelFrameStart = root.Position
end))
table.insert(conns, UIS.InputChanged:Connect(function(inp)
	if not panelDrag then
		return
	end
	if panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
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
table.insert(conns, UIS.InputEnded:Connect(function(inp)
	if inp == panelDrag then
		panelDrag = nil
	end
end))
table.insert(conns, UIS.WindowFocusReleased:Connect(function()
	panelDrag = nil
end))

local function getEntry(id)
	local entry = entries[id]
	if entry then
		return entry
	end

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
	gradient.Rotation = 0
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.95),
		NumberSequenceKeypoint.new(0.4, 0.75),
		NumberSequenceKeypoint.new(0.75, 0.4),
		NumberSequenceKeypoint.new(1, 0.05),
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
	glowGradient.Rotation = 0
	glowGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.98),
		NumberSequenceKeypoint.new(0.5, 0.92),
		NumberSequenceKeypoint.new(1, 0.65),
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
		line = line,
		gradient = gradient,
		glow = glow,
		glowGradient = glowGradient,
		label = label,
		offArrow = offArrow,
		offLabel = offLabel,
	}
	entries[id] = entry
	return entry
end

local sirensFolder = nil
task.spawn(function()
	while alive and not sirensFolder do
		sirensFolder = ReplicatedStorage:WaitForChild("Sirens", 30)
		if not sirensFolder then
			task.wait(1)
		end
	end
end)

table.insert(conns, RunService.RenderStepped:Connect(function()
	if not alive then
		return
	end
	local camera = workspace.CurrentCamera
	local myClass = LP:GetAttribute("Class")
	local character = LP.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local fromPos = rootPart and rootPart.Position or (camera and camera.CFrame.Position or Vector3.zero)

	if camera then
		updateSilentAimTarget(camera, fromPos)
		if fovCircle then
			local showCircle = state.SilentAim and state.ShowFov and myClass ~= "Siren" and myClass ~= "Mimic"
			fovCircle.Visible = showCircle
			if showCircle then
				local vp = camera.ViewportSize
				fovCircle.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
				fovCircle.Radius = state.FovRadius
				fovCircle.Color = combatState.bestPos and Color3.fromRGB(0, 229, 255) or WHITE
			end
		end
		if state.NoRecoil then
			pcall(function()
				local shake = tryRegistry("ShakeModule")
				if shake and shake.Reset then
					shake.Reset()
				end
			end)
		end
	elseif fovCircle then
		fovCircle.Visible = false
	end

	if myClass == "Siren" or myClass == "Mimic" or (not state.Name and not state.Line and not state.Distance and not state.Outline and not state.Offscreen) then
		restoreGameMarks()
		originDot.Visible = false
		for _, entry in pairs(entries) do
			entry.line.Visible = false
			entry.glow.Visible = false
			entry.label.Visible = false
			entry.offArrow.Visible = false
			entry.offLabel.Visible = false
			if entry.highlight then
				entry.highlight.Enabled = false
			end
		end
		return
	end
	if sirensFolder and not sirensFolder.Parent then
		sirensFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Sirens")
	end
	if not camera or not sirensFolder then
		restoreGameMarks()
		originDot.Visible = false
		for _, entry in pairs(entries) do
			entry.line.Visible = false
			entry.glow.Visible = false
			entry.label.Visible = false
			entry.offArrow.Visible = false
			entry.offLabel.Visible = false
			if entry.highlight then
				entry.highlight.Enabled = false
			end
		end
		return
	end

	local bodies = workspace:FindFirstChild("SirenBodies")
	local affectedModels = {}
	if state.Outline then
		affectedModels = disableGameMarks(bodies, camera)
	else
		restoreGameMarks()
	end
	local viewport = camera.ViewportSize
	local origin = Vector2.new(viewport.X * 0.5, viewport.Y)
	if rootPart then
		local feet = rootPart.Position - Vector3.new(0, 3, 0)
		local feetScreen, feetOnScreen = camera:WorldToViewportPoint(feet)
		if feetOnScreen and feetScreen.Z > 0 then
			origin = Vector2.new(feetScreen.X, feetScreen.Y)
		end
	end
	local seen = {}
	local anyLine = false
	originDot.Position = UDim2.fromOffset(origin.X, origin.Y)

	for _, inst in ipairs(sirensFolder:GetChildren()) do
		local id = tonumber(inst.Name)
		if not id then
			continue
		end
		if inst:GetAttribute("Dead") == true then
			continue
		end
		if inst:GetAttribute("Gone") then
			continue
		end
		if inst:GetAttribute("Owner") == LP.UserId then
			continue
		end

		local model = bodies and bodies:FindFirstChild("Siren" .. id)
		if not model then
			continue
		end

		seen[id] = true
		local entry = getEntry(id)
		local sizeName = inst:GetAttribute("Size")
		local color = COLORS[sizeName] or FALLBACK_COLOR
		local ownerId = inst:GetAttribute("Owner")
		local isPlayer = type(ownerId) == "number" and ownerId > 0 and ownerId ~= LP.UserId
		local displayName = isPlayer
			and ('<font color="#00e5ff"><b>PLAYER</b></font> - ' .. string.upper(tostring(sizeName or "SIREN")))
			or string.upper(tostring(sizeName or "SIREN"))

		local scaleAttr = inst:GetAttribute("Scale")
		local skinAttr = inst:GetAttribute("Skin")
		local boxSize, boxOffset
		if entry.boxModel == model and entry.boxScale == scaleAttr and entry.boxSkin == skinAttr and entry.boxSize then
			boxSize = entry.boxSize
			boxOffset = entry.boxOffset
		else
			local freshCFrame, freshSize = model:GetBoundingBox()
			boxSize = freshSize
			boxOffset = model:GetPivot():PointToObjectSpace(freshCFrame.Position)
			entry.boxModel = model
			entry.boxScale = scaleAttr
			entry.boxSkin = skinAttr
			entry.boxSize = boxSize
			entry.boxOffset = boxOffset
		end
		local center = model:GetPivot():PointToWorldSpace(boxOffset)
		local top = center + Vector3.new(0, boxSize.Y * 0.5, 0)

		local distNow = (center - fromPos).Magnitude
		if distNow > state.MaxDistance then
			entry.line.Visible = false
			entry.glow.Visible = false
			entry.label.Visible = false
			entry.offArrow.Visible = false
			entry.offLabel.Visible = false
			if entry.highlight then
				entry.highlight:Destroy()
				entry.highlight = nil
			end
			continue
		end

		local centerScreen, centerOnScreen = camera:WorldToViewportPoint(center)
		local topScreen, topOnScreen = camera:WorldToViewportPoint(top)
		local feetPoint = center - Vector3.new(0, boxSize.Y * 0.46, 0)
		local feetScreen, feetOnScreen = camera:WorldToViewportPoint(feetPoint)
		local anyVisible = (centerOnScreen and centerScreen.Z > 0)
			or (feetOnScreen and feetScreen.Z > 0)
			or (topOnScreen and topScreen.Z > 0)

		if state.Line and anyVisible and feetScreen.Z > 0 then
			local target = Vector2.new(
				math.clamp(feetScreen.X, 0, viewport.X),
				math.clamp(feetScreen.Y, 0, viewport.Y)
			)
			local delta = target - origin
			local length = delta.Magnitude
			entry.line.Visible = length > 1
			entry.line.Position = UDim2.fromOffset(origin.X + delta.X * 0.5, origin.Y + delta.Y * 0.5)
			entry.line.Size = UDim2.fromOffset(length, 1)
			entry.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
			if entry.lastColor ~= color then
				entry.lastColor = color
				local seq = ColorSequence.new({
					ColorSequenceKeypoint.new(0, color),
					ColorSequenceKeypoint.new(1, color),
				})
				entry.gradient.Color = seq
				entry.glowGradient.Color = seq
			end
			entry.glow.Visible = entry.line.Visible
			entry.glow.Position = entry.line.Position
			entry.glow.Size = UDim2.fromOffset(length, 4)
			entry.glow.Rotation = entry.line.Rotation
			if entry.line.Visible then
				anyLine = true
			end
		else
			entry.line.Visible = false
			entry.glow.Visible = false
		end

		if (state.Name or state.Distance) and anyVisible then
			local distance = math.floor(distNow + 0.5)
			entry.label.Visible = true
			local labelScreen = topScreen.Z > 0 and topScreen or centerScreen
			entry.label.Position = UDim2.fromOffset(math.clamp(labelScreen.X, 60, math.max(60, viewport.X - 60)), math.clamp(labelScreen.Y - 4, 14, math.max(14, viewport.Y - 14)))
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
			if camSpace.Z > 0 then
				dy = math.abs(dy)
			end
			if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then
				dx, dy = 0, 1
			end
			local margin = 46
			local scaleX = (cx - margin) / math.max(math.abs(dx), 0.001)
			local scaleY = (cy - margin) / math.max(math.abs(dy), 0.001)
			local scale = math.min(scaleX, scaleY)
			local ex = cx + dx * scale
			local ey = cy + dy * scale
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

		if state.Outline then
			local camDist = (center - camera.CFrame.Position).Magnitude
			if not entry.highlight or entry.highlight.Parent ~= bodies or entry.highlight.Adornee ~= model or affectedModels[model] then
				if entry.highlight then
					entry.highlight:Destroy()
				end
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
			entry.highlight.FillColor = color
			entry.highlight.FillTransparency = camDist > 800 and 0.88 or 1
		elseif entry.highlight then
			entry.highlight:Destroy()
			entry.highlight = nil
		end
	end

	originDot.Visible = state.Line and anyLine

	for id in pairs(entries) do
		if not seen[id] then
			destroyEntry(id)
		end
	end
end))

local humanEntries = {}
local cachedTargets = {}
local cachedTargetsAt = 0
local cachedTargetsClass = nil
local function destroyHumanEntry(player)
	local entry = humanEntries[player]
	if not entry then
		return
	end
	humanEntries[player] = nil
	entry.morphModel = nil
	if entry.line then
		entry.line:Destroy()
	end
	if entry.label then
		entry.label:Destroy()
	end
	if entry.offArrow then
		entry.offArrow:Destroy()
	end
	if entry.offLabel then
		entry.offLabel:Destroy()
	end
	if entry.highlight then
		entry.highlight:Destroy()
	end
end
gui.Destroying:Connect(function()
	for player in pairs(humanEntries) do
		destroyHumanEntry(player)
	end
end)
table.insert(conns, RunService.RenderStepped:Connect(function()
	if not alive then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	local character = LP.Character
	local myRoot = character and character:FindFirstChild("HumanoidRootPart")
	local origin = Vector2.new(viewport.X / 2, viewport.Y)
	if myRoot then
		local feet, onScreen = camera:WorldToViewportPoint(myRoot.Position - Vector3.new(0, 3, 0))
		if onScreen then
			origin = Vector2.new(feet.X, feet.Y)
		end
	end
	local seen = {}
	local myClass = LP:GetAttribute("Class")
	if (state.Name or state.Line or state.Distance or state.Outline or state.Offscreen) then
		if os.clock() - cachedTargetsAt >= 0.25 or cachedTargetsClass ~= myClass then
			cachedTargetsAt = os.clock()
			cachedTargetsClass = myClass
			cachedTargets = {}
			for _, player in ipairs(Players:GetPlayers()) do
				table.insert(cachedTargets, player)
			end
			if myClass ~= "Siren" and myClass ~= "Mimic" then
				for _, model in ipairs(CollectionService:GetTagged("Mimic")) do
					if model:IsA("Model") and model ~= character then
						local owner = Players:GetPlayerFromCharacter(model)
						if not owner then
							table.insert(cachedTargets, model)
						end
					end
				end
			end
		end
		local targets = cachedTargets
		for _, player in ipairs(targets) do
			local isModel = player:IsA("Model")
			local class = isModel and "Mimic" or player:GetAttribute("Class")
			local targetChar = isModel and player or player.Character
			local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
			local targetHumanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
			if player ~= LP and (isModel or player:GetAttribute("InGame") == true)
				and (((myClass == "Siren" or myClass == "Mimic") and (class == "Survivor" or class == "Military"))
					or ((myClass == "Survivor" or myClass == "Military" or myClass == nil) and class == "Mimic"))
				and targetRoot and targetHumanoid and targetHumanoid.Health > 0 and myRoot then
				local dist = (targetRoot.Position - myRoot.Position).Magnitude
				if dist <= state.MaxDistance then
					seen[player] = true
					local entry = humanEntries[player]
					if not entry then
						local line = Instance.new("Frame")
						line.AnchorPoint = Vector2.new(0.5, 0.5)
						line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						line.BackgroundTransparency = 0
						line.BorderSizePixel = 0
						line.Visible = false
						line.Parent = espLayer
						local lineGradient = Instance.new("UIGradient")
						lineGradient.Rotation = 90
						lineGradient.Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.05),
							NumberSequenceKeypoint.new(0.25, 0.4),
							NumberSequenceKeypoint.new(0.6, 0.75),
							NumberSequenceKeypoint.new(1, 0.95),
						})
						lineGradient.Parent = line
						local label = Instance.new("TextLabel")
						label.AnchorPoint = Vector2.new(0.5, 1)
						label.BackgroundTransparency = 1
						label.Font = Enum.Font.GothamMedium
						label.TextSize = 13
						label.Size = UDim2.fromOffset(220, 16)
						label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
						label.TextStrokeTransparency = 0.35
						label.Visible = false
						label.Parent = espLayer
						local offArrow = label:Clone()
						offArrow.AnchorPoint = Vector2.new(0.5, 0.5)
						offArrow.Size = UDim2.fromOffset(24, 24)
						offArrow.Text = "^"
						offArrow.Parent = espLayer
						local offLabel = label:Clone()
						offLabel.AnchorPoint = Vector2.new(0.5, 0)
						offLabel.Size = UDim2.fromOffset(220, 16)
						offLabel.Parent = espLayer
						entry = { line = line, lineGradient = lineGradient, label = label, offArrow = offArrow, offLabel = offLabel }
						humanEntries[player] = entry
					end
					local color = class == "Mimic" and Color3.fromRGB(244, 114, 182) or class == "Survivor" and Color3.fromRGB(56, 189, 248)
						or Color3.fromRGB(251, 146, 60)
					local headPos = targetRoot.Position + Vector3.new(0, 3, 0)
					local feetPos = targetRoot.Position - Vector3.new(0, 3, 0)
					local headScreen, headOn = camera:WorldToViewportPoint(headPos)
					local feetScreen, feetOn = camera:WorldToViewportPoint(feetPos)
					local onScreen = (headOn and headScreen.Z > 0) or (feetOn and feetScreen.Z > 0)
					local display = class == "Mimic" and "MIMIC" or (player.DisplayName ~= "" and player.DisplayName or player.Name)
					local text = state.Name and state.Distance
						and string.format("[%d] %s", math.floor(dist + 0.5), display)
						or state.Name and display
						or state.Distance and string.format("[%d]", math.floor(dist + 0.5)) or ""
					entry.line.Visible = state.Line and onScreen
					if entry.line.Visible then
						local target = Vector2.new(feetScreen.X, feetScreen.Y)
						local delta = target - origin
						entry.line.Position = UDim2.fromOffset((origin.X + target.X) / 2, (origin.Y + target.Y) / 2)
						entry.line.Size = UDim2.fromOffset(1, delta.Magnitude)
						entry.line.Rotation = math.deg(math.atan2(delta.Y, delta.X)) + 90
						entry.line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						entry.line.BackgroundTransparency = 0
						if entry.lastLineColor ~= color then
							entry.lastLineColor = color
							entry.lineGradient.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, color),
								ColorSequenceKeypoint.new(1, color),
							})
						end
					end
					entry.label.Visible = text ~= "" and onScreen
					if entry.label.Visible then
						entry.label.Position = UDim2.fromOffset(
							math.clamp(headScreen.X, 60, math.max(60, viewport.X - 60)),
							math.clamp(headScreen.Y - 4, 16, math.max(16, viewport.Y - 16)))
						entry.label.Size = UDim2.fromOffset(220, 16)
						entry.label.Text = text
						entry.label.TextColor3 = color
					end
					if state.Outline then
						local outlineTarget = entry.morphModel and entry.morphModel.Parent and entry.morphModel or targetChar
						local outlineAffected = false
						if class == "Mimic" and (not entry.morphAt or os.clock() - entry.morphAt >= 0.25) then
							entry.morphAt = os.clock()
							local bodies = workspace:FindFirstChild("MimicBodies")
							if bodies then
								local bestModel, bestDist = nil, 30
								for _, model in ipairs(bodies:GetChildren()) do
									if model:IsA("Model") then
										local dist2 = (model:GetPivot().Position - targetRoot.Position).Magnitude
										if dist2 < bestDist then
											bestModel, bestDist = model, dist2
										end
									end
								end
								entry.morphModel = bestModel
								if bestModel then
									outlineTarget = bestModel
									for _, child in ipairs(bestModel:GetChildren()) do
										if child:IsA("Highlight") and child.Name ~= "SakizuHumanOutline" then
											if sequesterHighlight(child, bestModel) then
												outlineAffected = true
											end
										end
									end
								end
							end
						end
						if not entry.highlight or entry.highlight.Parent ~= outlineTarget or outlineAffected then
							if entry.highlight then
								entry.highlight:Destroy()
							end
							entry.highlight = Instance.new("Highlight")
							entry.highlight.Name = "SakizuHumanOutline"
							entry.highlight.Adornee = outlineTarget
							entry.highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
							entry.highlight.FillTransparency = 0.82
							entry.highlight.FillColor = color
							entry.highlight.OutlineTransparency = 0
							entry.highlight.Parent = outlineTarget
						end
						entry.highlight.Enabled = true
						entry.highlight.OutlineColor = color
						entry.highlight.FillColor = color
					elseif entry.highlight then
						entry.highlight:Destroy()
						entry.highlight = nil
					end
					entry.offArrow.Visible = state.Offscreen and not onScreen
					entry.offLabel.Visible = entry.offArrow.Visible and text ~= ""
					if entry.offArrow.Visible then
						local camSpace = camera.CFrame:PointToObjectSpace(targetRoot.Position)
						local dx, dy = camSpace.X, -camSpace.Y
						if camSpace.Z > 0 then
							dy = math.abs(dy)
						end
						local len = math.max(math.sqrt(dx * dx + dy * dy), 0.001)
						local ex = math.clamp(viewport.X / 2 + dx / len * viewport.X, 46, math.max(46, viewport.X - 46))
						local ey = math.clamp(viewport.Y / 2 + dy / len * viewport.Y, 46, math.max(46, viewport.Y - 46))
						entry.offArrow.Position = UDim2.fromOffset(ex, ey)
						entry.offArrow.Size = UDim2.fromOffset(24, 24)
						entry.offArrow.Rotation = math.deg(math.atan2(dy, dx)) + 90
						entry.offArrow.TextColor3 = color
						entry.offLabel.Position = UDim2.fromOffset(
							math.clamp(ex - dx / len * 26, 60, math.max(60, viewport.X - 60)),
							math.clamp(ey - dy / len * 26, 24, math.max(24, viewport.Y - 24)))
						entry.offLabel.Size = UDim2.fromOffset(220, 16)
						entry.offLabel.Text = text
						entry.offLabel.TextColor3 = color
					end
				end
			end
		end
	end
	for player in pairs(humanEntries) do
		if not seen[player] then
			destroyHumanEntry(player)
		end
	end
end))

table.insert(conns, UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
		else
			root.Visible = not root.Visible
		end
	end
end))
