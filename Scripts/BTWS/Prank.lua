local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local LocalPlayer = Players.LocalPlayer

local GEN = (getgenv and getgenv()) or _G
if GEN.SAKIZU_WORST and GEN.SAKIZU_WORST.destroy then
	pcall(GEN.SAKIZU_WORST.destroy)
end
local destroyed = false
pcall(function()
	local host = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui", 10)
	for _, n in ipairs({ "SAKIZU_WorstStudent", "SAKIZU_WorstFullDebug" }) do local old = host:FindFirstChild(n) if old then old:Destroy() end end
end)

local CFG = {
	autoPlay = true,
	teleport = true,
	interact = true,
	actionGap = 0.25,
	soupconStop = 45,
	soupconResume = 22,
	seatOrder = { 19, 21, 22, 20, 23, 24 },
}

local logLines, logBox = {}, nil
local serverTrap = { desk = false, chair = false, text = nil, at = 0 }
local function log(msg)
	local line = os.date("%H:%M:%S") .. " " .. tostring(msg)
	table.insert(logLines, line)
	if #logLines > 8000 then table.remove(logLines, 1) end
	print("[FULLDEBUG] " .. line)
	if logBox then
		local start = math.max(1, #logLines - 18)
		logBox.Text = table.concat(logLines, "\n", start)
	end
end
local function serialize(v, depth)
	depth = depth or 0
	if depth > 3 then return "..." end
	local t = typeof(v)
	if t == "table" then
		local parts, keys = {}, {}
		for k in pairs(v) do table.insert(keys, k) end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in ipairs(keys) do table.insert(parts, tostring(k) .. "=" .. serialize(v[k], depth + 1)) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "Vector3" then
		return ("(%.1f,%.1f,%.1f)"):format(v.X, v.Y, v.Z)
	elseif t == "Instance" then
		return v:GetFullName()
	else
		return tostring(v)
	end
end
local function attrsStr(inst)
	if not inst then return "nil" end
	local ok, attrs = pcall(function() return inst:GetAttributes() end)
	if not ok or type(attrs) ~= "table" then return "attrs?" end
	local keys = {}
	for k in pairs(attrs) do table.insert(keys, k) end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do table.insert(parts, k .. "=" .. serialize(attrs[k])) end
	return table.concat(parts, " ")
end

local ITEMS = {
	Boulette = { prix = 5, rang = 1, genre = "Lancer" },
	Avion = { prix = 9, rang = 1, genre = "Lancer" },
	Sarbacane = { prix = 13, rang = 1, genre = "Lancer", coups = 5 },
	PeauBanane = { prix = 13, rang = 1, genre = "Sol", grosse = true },
	Coussin = { prix = 16, rang = 1, genre = "Siege" },
	Tarte = { prix = 25, rang = 1, genre = "Lancer" },
	LanceVentouses = { prix = 45, rang = 2, genre = "Lancer", coups = 3 },
	ChewingGum = { prix = 25, rang = 2, genre = "Siege" },
	BoulePuante = { prix = 33, rang = 2, genre = "Lancer", grosse = true },
	Araignee = { prix = 33, rang = 2, genre = "Meuble", grosse = true },
	BallonEau = { prix = 33, rang = 2, genre = "Lancer" },
	PoudreEternuer = { prix = 41, rang = 2, genre = "Sol" },
	PetardConfettis = { prix = 49, rang = 2, genre = "Lancer" },
	Reveil = { prix = 56, rang = 2, genre = "Meuble", grosse = true },
	SelCafe = { prix = 56, rang = 2, genre = "Meuble", grosse = true },
	Enceinte = { prix = 74, rang = 3, genre = "Point", grosse = true },
	SeauConfettis = { prix = 98, rang = 3, genre = "Meuble", grosse = true },
	Souris = { prix = 114, rang = 3, genre = "Sol", grosse = true },
	Briquet = { prix = 120, rang = 3, genre = "Meuble" },
	Fumigene = { prix = 146, rang = 4, genre = "Meuble", grosse = true },
	Airbag = { prix = 163, rang = 4, genre = "Siege", grosse = true },
	BalleGeante = { prix = 180, rang = 4, genre = "Lancer" },
	BombeGlue = { prix = 280, rang = 5, genre = "Lancer" },
	MegaCoussin = { prix = 488, rang = 5, genre = "Siege", grosse = true },
	Bonbon = { prix = 0, rang = 1, genre = "Simple" },
	Haricots = { prix = 0, rang = 1, genre = "Simple" },
	Pomme = { prix = 0, rang = 1, genre = "Donner" },
	Mouchoirs = { prix = 0, rang = 1, genre = "Secours" },
	MotExcuse = { prix = 0, rang = 1, genre = "Secours" },
	Puree = { prix = 0, rang = 1, genre = "Lancer", grosse = true },
	BallonSport = { prix = 0, rang = 1, genre = "Lancer" },
	Sifflet = { prix = 0, rang = 1, genre = "Simple" },
	CleBureau = { prix = 0, rang = 1, genre = "Simple" },
	Micro = { prix = 0, rang = 1, genre = "Simple" },
	BazookaCadeau = { prix = 0, rang = 1, genre = "Lancer" },
	Peinture = { prix = 0, rang = 1, genre = "Lancer" },
	BouleNeige = { prix = 0, rang = 1, genre = "Lancer" },
	Pigeon = { prix = 0, rang = 1, genre = "Simple", grosse = true },
	Telecommande = { prix = 0, rang = 1, genre = "Simple" },
}
local LANCER = {
	Boulette = { v = 70, g = 22, monte = 5 },
	Sarbacane = { v = 110, g = 8, monte = 1 },
	Avion = { v = 30, g = 3, monte = 1.5 },
	BoulePuante = { v = 55, g = 30, monte = 6 },
	BallonEau = { v = 55, g = 30, monte = 6 },
	Puree = { v = 60, g = 26, monte = 5 },
	BallonSport = { v = 75, g = 20, monte = 4 },
	PetardConfettis = { v = 58, g = 26, monte = 5 },
	Peinture = { v = 55, g = 30, monte = 6 },
	BazookaCadeau = { v = 88, g = 12, monte = 2.5 },
	Tarte = { v = 60, g = 26, monte = 5 },
	LanceVentouses = { v = 105, g = 12, monte = 1.5 },
	BalleGeante = { v = 100, g = 0, monte = 0 },
	BombeGlue = { v = 54, g = 30, monte = 7 },
	BouleNeige = { v = 72, g = 26, monte = 6 },
}
local MEUBLE = {
	Araignee = { dist = 14, chemins = { { "Mobilier", "BureauProf" } } },
	Reveil = { dist = 12, chemins = { { "Mobilier", "Armoire" } } },
	SelCafe = { dist = 12, chemins = { { "Objets", "Tasse" } } },
	SeauConfettis = { dist = 14, chemins = { { "Structure", "Porte" } } },
	Fumigene = { dist = 12, chemins = { { "Mobilier", "Poubelle" }, { "Mobilier", "CorbeilleProf" } } },
	Briquet = { dist = 12, chemins = { { "Mobilier", "Poubelle" }, { "Mobilier", "PoubelleRecyclage" }, { "Mobilier", "CorbeilleProf" } } },
}
local function gain(id)
	local it = ITEMS[id]
	if not it then return 0 end
	return math.max(3, math.floor(it.prix / 1.25 * 0.92 + 0.5))
end
local function score(id)
	local it = ITEMS[id]
	if not it then return 0 end
	local s = gain(id) * (it.coups or 1)
	if it.grosse then s = s * 1.6 end
	if it.genre == "Lancer" then s = s * 1.25 end
	return s
end

local conns = {}
local function conn(c) table.insert(conns, c) return c end

local R = {}
local function remote(folder, name)
	local key = folder .. "/" .. name
	if R[key] then return R[key] end
	local f = ReplicatedStorage:FindFirstChild(folder)
	local r = f and f:FindFirstChild(name)
	if r then R[key] = r end
	return r
end

local function invokeTimeout(obj, ...)
	local args = { ... }
	local done, ok, res = false, false, nil
	task.spawn(function()
		ok, res = pcall(function() return obj:InvokeServer(table.unpack(args)) end)
		done = true
	end)
	local deadline = os.clock() + 3
	while not done and os.clock() < deadline do task.wait(0.05) end
	if not done then return false, "timeout" end
	return ok, res
end

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade

local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_WorstFullDebug"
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
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui and playerGui ~= hosts[1] then
		table.insert(hosts, playerGui)
	end
	for _, host in ipairs(hosts) do
		for _, n in ipairs({ "SAKIZU_WorstStudent", "SAKIZU_WorstFullDebug" }) do
			local old = host:FindFirstChild(n)
			while old do old:Destroy() old = host:FindFirstChild(n) end
		end
	end
	if hosts[1] then
		gui.Parent = hosts[1]
		parentOk = gui.Parent ~= nil
	end
end)
if not parentOk then
	return
end

local alive = true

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
		on = v == true
		if opts.onSet then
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
		set(not on)
	end)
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

local ROOT_W = 240
local ROOT_H = 300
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
UI.label(header, "[DEBUG] Sakizu", 24, 0, nil, 30,
	{ Size = UDim2.new(1, -86, 0, 30), TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left })
local function titleBtn(text, x)
	return UI.button(header, nil, 3, 24, 24,
		{ Position = UDim2.new(1, x, 0, 3), Text = text, TextSize = 15, TextColor3 = GREY })
end
local minBtn = titleBtn("-", -62)
local closeBtn = titleBtn("x", -34)

iconBtn = UI.button(gui, 20, 90, 44, 44,
	{ Name = "FloatIcon", BorderSizePixel = 2, Text = "S", TextSize = 20, Visible = false, ZIndex = 10 })
UI.frame(iconBtn, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })


local waitLabel = Instance.new("TextLabel")
waitLabel.AnchorPoint = Vector2.new(0.5, 0.5)
waitLabel.Position = UDim2.fromScale(0.5, 0.5)
waitLabel.Size = UDim2.fromOffset(420, 28)
waitLabel.BackgroundTransparency = 1
waitLabel.TextColor3 = Color3.fromRGB(0, 255, 140)
waitLabel.Font = Enum.Font.Code
waitLabel.TextSize = 18
waitLabel.Text = "[ WAITING FOR TEACHER TO ENTER LOUNGE ]"
waitLabel.Visible = false
waitLabel.ZIndex = 5
waitLabel.Parent = gui

UI.toggle(root, "AUTO PRANK", 42, CFG.autoPlay,
	{ onSet = function(v) CFG.autoPlay = v log("TOGGLE AUTO PRANK=" .. tostring(v) .. " phase=" .. tostring(workspace:GetAttribute("Phase"))) end })
UI.label(root, "Debug build. Logic may be unstable", 10, 74, 200, 44,
	{ Size = UDim2.new(1, -20, 0, 44), Font = Enum.Font.Gotham, TextSize = 11,
		TextColor3 = Color3.fromRGB(255, 210, 90), TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
logBox = Instance.new("TextBox")
logBox.Position = UDim2.fromOffset(10, 122)
logBox.Size = UDim2.new(1, -20, 0, 116)
logBox.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
logBox.BorderColor3 = LINE
logBox.BorderSizePixel = 1
logBox.Font = Enum.Font.Code
logBox.TextSize = 11
logBox.TextColor3 = Color3.fromRGB(0, 255, 140)
logBox.TextXAlignment = Enum.TextXAlignment.Left
logBox.TextYAlignment = Enum.TextYAlignment.Top
logBox.TextWrapped = true
logBox.ClearTextOnFocus = false
logBox.TextEditable = false
logBox.Text = table.concat(logLines, "\n")
logBox.Parent = root
local copyBtn = UI.button(root, 10, 242, 220, 24,
	{ Size = UDim2.new(1, -20, 0, 24), Text = "COPY LOG", BackgroundColor3 = ROWHL })
copyBtn.Activated:Connect(function()
	local text = table.concat(logLines, "\n")
	local ok = false
	if setclipboard then ok = pcall(setclipboard, text) end
	if not ok and toclipboard then ok = pcall(toclipboard, text) end
	copyBtn.Text = ok and "COPIED" or "COPY FAILED"
	log("COPY LOG ok=" .. tostring(ok) .. " lines=" .. #logLines)
	task.delay(1.5, function() copyBtn.Text = "COPY LOG" end)
end)
UI.footer(root)
fitScale()
conn(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))

local function destroyAll()
	if destroyed then return end
	destroyed = true
	alive = false
	CFG.autoPlay = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	gui:Destroy()
end
gui.Destroying:Connect(function()
	if alive then
		destroyAll()
	end
end)
closeBtn.Activated:Connect(function()
	destroyAll()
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
	conn(UIS.InputChanged:Connect(function(inp)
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
	conn(UIS.InputEnded:Connect(function(inp)
		if inp == active then
			active = nil
		end
	end))
	conn(UIS.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(iconBtn, iconBtn)

local panelDrag = nil
local panelDragStart = nil
local panelFrameStart = nil
conn(UIS.InputBegan:Connect(function(inp)
	if panelDrag or not root.Visible then
		return
	end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 0 or relX > ROOT_W or relY < 0 or relY >= 34 then
		return
	end
	if relX >= ROOT_W - 62 then
		return
	end
	panelDrag = inp
	panelDragStart = inp.Position
	panelFrameStart = root.Position
end))
conn(UIS.InputChanged:Connect(function(inp)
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
conn(UIS.InputEnded:Connect(function(inp)
	if inp == panelDrag then
		panelDrag = nil
	end
end))
conn(UIS.WindowFocusReleased:Connect(function()
	panelDrag = nil
end))
conn(UIS.InputBegan:Connect(function(input, gameProcessed)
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

GEN.SAKIZU_WORST = {
	destroy = destroyAll,
}

local function phase() return workspace:GetAttribute("Phase") end
local function character() return LocalPlayer.Character end
local function charRoot()
	local ch = character()
	return ch and ch:FindFirstChild("HumanoidRootPart")
end
local function humanoid()
	local ch = character()
	return ch and ch:FindFirstChildOfClass("Humanoid")
end
local function teacher() return workspace:FindFirstChild("Maitresse") end
local function teacherRoot()
	local t = teacher()
	return t and t:FindFirstChild("HumanoidRootPart")
end
local function teacherInLounge()
	local t = teacher()
	return t ~= nil and t:GetAttribute("SalleProfs") == true
end
local function classe() return workspace:FindFirstChild("Classe") end
local function findPath(parts)
	local cur = classe()
	for _, p in ipairs(parts) do
		cur = cur and cur:FindFirstChild(p)
	end
	return cur
end
local function mySeatModel()
	local place = LocalPlayer:GetAttribute("Place")
	local cl = classe()
	local mob = cl and cl:FindFirstChild("Mobilier")
	if place and mob then
		return mob:FindFirstChild(("ChaiseEleve_%02d"):format(place))
	end
	return nil
end
local function seatPartOf(model)
	if not model then return nil end
	if model:IsA("Seat") then return model end
	local a = model:FindFirstChild("Assise")
	if a and a:IsA("Seat") then return a end
	return model:FindFirstChildWhichIsA("Seat", true)
end
local piegeCache, piegeCacheAt = nil, 0
local function piegeModels(force)
	if piegeCache and not force and os.clock() - piegeCacheAt < 0.5 then return piegeCache end
	local out, seen = {}, {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d.Name:sub(1, 5) == "Piege" and (d:IsA("Model") or d:IsA("BasePart")) then
			local top = d
			while top.Parent and top.Parent ~= workspace and top.Parent.Name:sub(1, 5) == "Piege" do top = top.Parent end
			if not seen[top] then seen[top] = true table.insert(out, top) end
		end
	end
	piegeCache, piegeCacheAt = out, os.clock()
	return out
end
local function piegePos(m)
	if m:IsA("Model") then return m:GetPivot().Position end
	return m.Position
end
local function trapOnSeat(seat)
	if not seat then return nil, nil end
	local topPos = seat.Position + seat.CFrame.UpVector * (seat.Size.Y / 2)
	local best, bestD = nil, math.huge
	for _, m in ipairs(piegeModels()) do
		local d = (piegePos(m) - topPos).Magnitude
		if d < bestD then best, bestD = m, d end
	end
	if best and bestD < 1.6 then return best, bestD end
	return nil, bestD
end
local function trapNear(pos, radius)
	if not pos then return nil, nil end
	local best, bestD = nil, math.huge
	for _, m in ipairs(piegeModels()) do
		local d = (piegePos(m) - pos).Magnitude
		if d < bestD then best, bestD = m, d end
	end
	if best and bestD <= radius then return best, bestD end
	return nil, bestD
end
local function teacherChairSeat()
	local chair = findPath({ "Mobilier", "ChaiseProf" })
	return seatPartOf(chair), chair
end
local function teacherDesk()
	return findPath({ "Mobilier", "BureauProf" })
end
local function deskCenter()
	local desk = teacherDesk()
	if not desk then return nil end
	if desk:IsA("Model") then return desk:GetBoundingBox().Position end
	if desk:IsA("BasePart") then return desk.Position end
	local part = desk:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end
local function deskTrapped()
	if serverTrap.desk and os.clock() - serverTrap.at < 120 then
		return true, "server text: " .. tostring(serverTrap.text)
	end
	return false, nil
end
local trapLogAt = {}
local function trapLog(key, msg)
	if os.clock() - (trapLogAt[key] or 0) < 5 then return end
	trapLogAt[key] = os.clock()
	log(msg)
end
local function logTrapState(reason)
	local seat, chair = teacherChairSeat()
	local desk = teacherDesk()
	piegeModels(true)
	local seatTrap, seatTrapD = trapOnSeat(seat)
	local deskPiege, deskPiegeD = trapNear(deskCenter(), 999)
	local deskTrap, deskWhy = deskTrapped()
	log(("TRAP[%s] teacherChair=%s occupant=%s trapped=%s nearestPiegeDist=%s serverChair=%s | teacherDesk=%s trapped=%s why=%s serverDesk=%s serverText=%q"):format(
		tostring(reason), chair and chair:GetFullName() or "nil",
		seat and seat.Occupant and seat.Occupant.Parent and seat.Occupant.Parent.Name or "none",
		tostring(seatTrap and seatTrap:GetFullName() or false), seatTrapD and ("%.2f"):format(seatTrapD) or "nil",
		tostring(serverTrap.chair), desk and desk:GetFullName() or "nil", tostring(deskTrap), tostring(deskWhy),
		tostring(serverTrap.desk), tostring(serverTrap.text)))
	log(("TRAP desk nearestPiege=%s dist=%s (log-only, not a gate)"):format(tostring(deskPiege and deskPiege:GetFullName()), deskPiegeD and ("%.2f"):format(deskPiegeD) or "nil"))
	if desk then log("TRAP desk attrs: " .. attrsStr(desk)) end
	if chair then log("TRAP chair attrs: " .. attrsStr(chair)) end
	for _, m in ipairs(piegeModels()) do
		log(("TRAP Piege %s class=%s pos=%s attrs: %s"):format(m:GetFullName(), m.ClassName, serialize(piegePos(m)), attrsStr(m)))
	end
	local mob = classe() and classe():FindFirstChild("Mobilier")
	if mob then
		for _, child in ipairs(mob:GetChildren()) do
			if child.Name == "ChaiseProf" or child.Name:match("^ChaiseEleve") then
				local s2 = seatPartOf(child)
				local t2, d2 = trapOnSeat(s2)
				log(("SEAT %s seat=%s occupant=%s trapped=%s nearestPiegeDist=%s"):format(child.Name,
					s2 and s2:GetFullName() or "nil",
					s2 and s2.Occupant and s2.Occupant.Parent and s2.Occupant.Parent.Name or "none",
					tostring(t2 and t2:GetFullName() or false), d2 and ("%.2f"):format(d2) or "nil"))
			end
		end
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			local path = d:GetFullName()
			local lo = (path .. " " .. d.ActionText .. " " .. d.ObjectText):lower()
			if lo:find("chaiseprof") or lo:find("bureauprof") or lo:find("teacher") or lo:find("farcecle") or lo:find("tasse") then
				log(("TRAP-PROMPT path=%s action=%q object=%q enabled=%s hold=%s dist=%s"):format(path, d.ActionText, d.ObjectText, tostring(d.Enabled), tostring(d.HoldDuration), tostring(d.MaxActivationDistance)))
			end
		end
	end
	log(("TRAP other SeauSurLaPorte=%s SourisMecanique=%s ReveilArmoire=%s FeuPoubelle=%s Enceinte=%s"):format(
		tostring(workspace:FindFirstChild("SeauSurLaPorte") ~= nil), tostring(workspace:FindFirstChild("SourisMecanique") ~= nil),
		tostring(workspace:GetAttribute("ReveilArmoire")), tostring(workspace:GetAttribute("FeuPoubelle")),
		tostring(LocalPlayer:GetAttribute("Enceinte"))))
end

local function teleportTo(pos, lookAt)
	if not CFG.teleport then return false end
	local r = charRoot()
	if not r then return false end
	local hum = humanoid()
	if hum and hum.SeatPart then hum.Sit = false end
	if lookAt then
		r.CFrame = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	else
		r.CFrame = CFrame.new(pos)
	end
	r.AssemblyLinearVelocity = Vector3.zero
	return true
end
local function sitOwnSeat()
	local model = mySeatModel()
	local seat = seatPartOf(model)
	local hum = humanoid()
	local r = charRoot()
	if not seat or not hum or not r then return false end
	if hum.SeatPart == seat then return true end
	teleportTo(seat.Position + Vector3.new(0, 2.2, 0))
	task.wait(0.12)
	pcall(function() seat:Sit(hum) end)
	return hum.SeatPart == seat
end

local function toolsById()
	local map = {}
	local function scan(container)
		if not container then return end
		for _, tool in ipairs(container:GetChildren()) do
			if tool:IsA("Tool") then
				local id = tool:GetAttribute("Farce")
				if id and not map[id] then map[id] = tool end
			end
		end
	end
	scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
	scan(character())
	return map
end
local function equipTool(tool)
	local hum = humanoid()
	if not hum or not tool then return false end
	if tool.Parent == character() then return true end
	pcall(function() hum:EquipTool(tool) end)
	return tool.Parent == character()
end

local function throwDirection(id, fromPos, targetPos)
	local L = LANCER[id] or { v = 60, g = 26, monte = 5 }
	local portee = tonumber(LocalPlayer:GetAttribute("PorteeClasse")) or 1
	local flat = Vector3.new(targetPos.X - fromPos.X, 0, targetPos.Z - fromPos.Z)
	if flat.Magnitude < 0.5 then flat = Vector3.new(0, 0, -1) end
	local flatUnit = flat.Unit
	local right = flatUnit:Cross(Vector3.new(0, 1, 0))
	right = right.Magnitude > 0.05 and right.Unit or Vector3.new(1, 0, 0)
	local depart = fromPos + right * 0.85 - Vector3.new(0, 0.55, 0)
	local bestDir, bestErr = nil, math.huge
	for k = -30, 160, 2 do
		local dir = (flatUnit + Vector3.new(0, k / 100, 0)).Unit
		local pos = depart + dir * 0.6
		local vel = dir * L.v * portee + Vector3.new(0, L.monte, 0)
		local err = math.huge
		for _ = 1, 90 do
			vel = vel + Vector3.new(0, -L.g / 30, 0)
			pos = pos + vel / 30
			local d = (pos - targetPos).Magnitude
			if d < err then err = d end
			if pos.Y < targetPos.Y - 12 then break end
		end
		if err < bestErr then bestErr, bestDir = err, dir end
	end
	return bestDir, bestErr
end

local lastActionAt, lastItemId, lastThrowId, lastThrowAt, lastTarget2 = 0, nil, nil, 0, nil
local lastTeacherPos, lastTeacherAt = nil, 0
local darkOnly = false
local failUntil = {}
local deskSwapReadyAt = 0
local usedPranks, missPranks = {}, {}
local shoutReadyAt, feuilleReadyAt, peterReadyAt, secoursReadyAt, sitRetryAt = 0, 0, 0, 0, 0
local solParams
local function useItem(id, tool)
	local it = ITEMS[id]
	if not it then return false end
	local function fail(reason)
		failUntil[id] = os.clock() + 5
		lastActionAt = os.clock()
		missPranks[id] = tostring(reason or "fail")
		log(("USE-FAIL id=%s genre=%s reason=%s phase=%s"):format(id, it.genre, tostring(reason or "fail"), tostring(phase())))
		return false
	end
	usedPranks[id] = (usedPranks[id] or 0) + 1
	log(("USE id=%s genre=%s grosse=%s phase=%s sac=%s inv=%s"):format(id, it.genre, tostring(it.grosse), tostring(phase()),
		tostring(LocalPlayer:GetAttribute("Sac")), tostring(LocalPlayer:GetAttribute("Inv_" .. id))))
	if tool and not equipTool(tool) then return fail("equip") end
	local util = remote("Farces", "UtiliserObjet")
	if not util then return fail("no UtiliserObjet remote") end
	local r = charRoot()
	local tr = teacherRoot()
	local head = character() and character():FindFirstChild("Head")
	local fromPos = head and head.Position or (r and r.Position)
	if not fromPos then return fail("no head/root") end

	if it.genre == "Lancer" then
		if not tr then return fail() end
		local cands = {}
		table.insert(cands, { pos = tr.Position + Vector3.new(0, 0.8, 0), name = "teacher", key = "teacher" })
		local pnj = workspace:FindFirstChild("ElevesPNJ")
		if pnj then
			for _, m in ipairs(pnj:GetChildren()) do
				local hrp = m:GetAttribute("Place") ~= nil and m:GetAttribute("Dehors") ~= true
					and m:FindFirstChild("HumanoidRootPart") or nil
				if hrp then
					table.insert(cands, { pos = hrp.Position + Vector3.new(0, 0.8, 0), name = m.Name, key = m.Name })
				end
			end
		end
		for _, c in ipairs(cands) do c.d = (c.pos - fromPos).Magnitude end
		table.sort(cands, function(a, b) return a.d < b.d end)
		local pickT = nil
		local tNow = teacher()
		local safeNow = (tNow and (tNow:GetAttribute("Absente") == true
			or tNow:GetAttribute("TeteBaissee") == true or tNow:GetAttribute("Crise") == true))
			or (workspace:GetAttribute("SalleSombre") == true and LocalPlayer:GetAttribute("Classe") ~= "Stinky")
		local pool = {}
		for _, c in ipairs(cands) do
			if c.key ~= "teacher" and c.d >= 12 and c.d <= 55 and c.key ~= GEN.SAKIZU_WORST.lastTargetKey and c.key ~= lastTarget2 then
				table.insert(pool, c)
			end
		end
		table.sort(pool, function(a, b) return a.d > b.d end)
		if #pool > 0 then pickT = pool[math.random(1, math.min(8, #pool))] end
		if not pickT and safeNow then
			for _, c in ipairs(cands) do if c.key == "teacher" then pickT = c break end end
		end
		if not pickT then return fail("no student in throw range") end
		if not pickT then return fail("no student target") end
		lastTarget2 = GEN.SAKIZU_WORST.lastTargetKey
		GEN.SAKIZU_WORST.lastTargetKey = pickT.key
		if pickT.key ~= "teacher" then GEN.SAKIZU_WORST.lastClassmateKey = pickT.key end
		local target, targetName, dist0 = pickT.pos, pickT.name, pickT.d
		if targetName == "teacher" then
			local nowT = os.clock()
			local vel = Vector3.zero
			if lastTeacherPos and nowT > lastTeacherAt then
				vel = (tr.Position - lastTeacherPos) / (nowT - lastTeacherAt)
			end
			lastTeacherPos, lastTeacherAt = tr.Position, nowT
			if vel.Magnitude > 30 then vel = Vector3.zero end
			local L = LANCER[id]
			local portee = tonumber(LocalPlayer:GetAttribute("PorteeClasse")) or 1
			local flight = dist0 / ((L and L.v or 60) * portee)
			target = target + Vector3.new(vel.X, 0, vel.Z) * flight
		end
		local dir = throwDirection(id, fromPos, target)
		log(("THROW-FIRE id=%s target=%s dist=%.1f dir=%s"):format(id, targetName, dist0, serialize(dir)))
		util:FireServer(id, dir)
		lastThrowId = id
		lastThrowAt = os.clock()
		failUntil[id] = os.clock() + 2.5
	elseif it.genre == "Siege" then
		if darkOnly then return fail("darkOnly siege") end
		local seat, chair = teacherChairSeat()
		if not seat then return fail("no ChaiseProf seat") end
		local seatTrap, seatTrapD = trapOnSeat(seat)
		log(("SIEGE id=%s teacherChair=%s occupant=%s trapped=%s nearestPiegeDist=%s serverChair=%s"):format(id,
			chair and chair:GetFullName() or "nil",
			seat.Occupant and seat.Occupant.Parent and seat.Occupant.Parent.Name or "none",
			tostring(seatTrap and seatTrap:GetFullName() or false),
			seatTrapD and ("%.2f"):format(seatTrapD) or "nil", tostring(serverTrap.chair)))
		if seatTrap then
			trapLog("siege-" .. id, "TRAP-SKIP " .. id .. " teacher chair already trapped, not reinstalling")
			if id == "MegaCoussin" or id == "Airbag" then return fail("teacher chair already trapped (expensive, hold item)") end
			seat = nil
		elseif seat.Occupant then
			log("SIEGE teacher chair occupied, looking for empty chair")
			if id == "MegaCoussin" or id == "Airbag" then return fail("teacher chair occupied (expensive, hold item)") end
			seat = nil
		end
		if not seat then
			local mob = classe() and classe():FindFirstChild("Mobilier")
			local myPlace = LocalPlayer:GetAttribute("Place")
			if mob then
				for _, child in ipairs(mob:GetChildren()) do
					local n = tonumber(child.Name:match("^ChaiseEleve_(%d+)$"))
					if n and n ~= myPlace then
						local cand = seatPartOf(child)
						if cand and not cand.Occupant and not trapOnSeat(cand) then seat = cand break end
					end
				end
			end
			if not seat then return fail("no empty untrapped chair") end
			log("SIEGE fallback empty chair " .. seat:GetFullName())
		end
		if tr and (seat.Position - tr.Position).Magnitude < 14 and workspace:GetAttribute("SalleSombre") ~= true then return fail("seat too close teacher") end
		if r and (seat.Position - r.Position).Magnitude > 10.5 then
			teleportTo(seat.Position + Vector3.new(0, 3, 4), seat.Position)
			task.wait(0.25)
			r = charRoot()
			if r and (seat.Position - r.Position).Magnitude > 11.3 then return fail("too far from chair after teleport") end
		end
		log(("SIEGE-FIRE id=%s seat=%s dist=%.1f"):format(id, seat:GetFullName(), r and (seat.Position - r.Position).Magnitude or -1))
		util:FireServer(id, seat)
		task.wait(0.15)
		logTrapState("after siege " .. id)
		sitOwnSeat()
	elseif it.genre == "Meuble" then
		local spec = MEUBLE[id]
		local model, part = nil, nil
		if spec then
			for _, chemin in ipairs(spec.chemins) do
				model = findPath(chemin)
				if model then break end
			end
		end
		if not model then return fail("meuble model not found") end
		part = model:IsA("BasePart") and model or model:FindFirstChildWhichIsA("BasePart", true)
		if not part then return fail("meuble part not found") end
		if id == "Araignee" or id == "SelCafe" then
			local trapped, why = deskTrapped()
			log(("MEUBLE-DESK id=%s target=%s part=%s deskTrapped=%s why=%s"):format(id, model:GetFullName(), part:GetFullName(), tostring(trapped), tostring(why)))
			if trapped then
				trapLog("desk-" .. id, "TRAP-SKIP " .. id .. " Her desk already trapped (" .. tostring(why) .. "), not reinstalling")
				return fail("Her desk already trapped")
			end
		end
		local center = model:IsA("Model") and model:GetBoundingBox().Position or part.Position
		if darkOnly and tr and (center - tr.Position).Magnitude < 14 then
			return fail()
		end
		if tr and (center - tr.Position).Magnitude < 14 and workspace:GetAttribute("SalleSombre") ~= true then return fail("meuble too close teacher") end
		if r and (center - r.Position).Magnitude > (spec.dist - 2) then
			teleportTo(center + Vector3.new(0, 3, 5), center)
			task.wait(0.25)
			r = charRoot()
			if r and (center - r.Position).Magnitude > spec.dist - 0.4 then return fail() end
		end
		if id == "SeauConfettis" then
			local tNow = teacher()
			local hardNow = tNow and (tNow:GetAttribute("Absente") == true or tNow:GetAttribute("TeteBaissee") == true or tNow:GetAttribute("Crise") == true)
			if not hardNow or LocalPlayer:GetAttribute("Vu") == true then sitOwnSeat() return fail("seau not hardSafe") end
		end
		log(("MEUBLE-FIRE id=%s part=%s center=%s"):format(id, part:GetFullName(), serialize(center)))
		local invBefore = tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0
		util:FireServer(id, part)
		task.wait(0.4)
		if (tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0) >= invBefore and invBefore > 0 then
			failUntil[id] = os.clock() + 30
		end
		if id == "Araignee" then logTrapState("after meuble " .. id) end
		sitOwnSeat()
	elseif it.genre == "Sol" then
		if not tr then return fail() end
		if darkOnly then return fail() end
		local hit = nil
		for _, off in ipairs({ 6, 4, 8, 3, 10 }) do
			local ahead = tr.Position + tr.CFrame.LookVector * off
			local h = workspace:Raycast(Vector3.new(ahead.X, ahead.Y + 4, ahead.Z), Vector3.new(0, -12, 0), solParams())
			if h and h.Normal.Y >= 0.7 and h.Position.Y < tr.Position.Y - 1 then hit = h break end
		end
		if not hit then
			local own = r and workspace:Raycast(Vector3.new(r.Position.X, r.Position.Y + 4, r.Position.Z), Vector3.new(0, -12, 0), solParams())
			if own and own.Normal.Y >= 0.7 then hit = own else return fail() end
		end
		if fromPos and hit.Position.Y > fromPos.Y - 3.4 then
			return fail()
		end
		local point = hit.Position
		if fromPos and (point - fromPos).Magnitude > 13.4 and not CFG.teleport then
			return fail()
		end
		if r and (point - r.Position).Magnitude > 11 then
			teleportTo(point + Vector3.new(0, 3, 4), point)
			task.wait(0.25)
			r = charRoot()
			local head2 = character() and character():FindFirstChild("Head")
			if head2 and (point - head2.Position).Magnitude > 13.4 then return fail() end
		end
		log(("SOL-FIRE id=%s point=%s"):format(id, serialize(point)))
		util:FireServer(id, point)
		task.wait(0.15)
		sitOwnSeat()
	elseif it.genre == "Point" then
		if LocalPlayer:GetAttribute("Enceinte") then return fail() end
		local hit = workspace:Raycast(fromPos + Vector3.new(2, 1, 0), Vector3.new(0, -8, 0), solParams())
		if not hit or hit.Normal.Y < 0.6 then return fail() end
		util:FireServer(id, hit.Position)
	elseif it.genre == "Donner" then
		if not tr then return fail() end
		if darkOnly then return fail() end
		if r and (tr.Position - r.Position).Magnitude > 14 then
			teleportTo(tr.Position + Vector3.new(0, 2, 5), tr.Position)
			task.wait(0.25)
			r = charRoot()
			if r and (tr.Position - r.Position).Magnitude > 15.6 then return fail() end
		end
		util:FireServer(id)
		task.wait(0.15)
		sitOwnSeat()
	else
		util:FireServer(id)
		failUntil[id] = os.clock() + 5
	end
	lastActionAt = os.clock()
	lastItemId = id
	return true
end

solParams = function()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = { character(), teacher(), workspace.CurrentCamera }
	local pnj = workspace:FindFirstChild("ElevesPNJ")
	if pnj then table.insert(list, pnj) end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(list, plr.Character) end
	end
	params.FilterDescendantsInstances = list
	return params
end
local function teacherState()
	local t = teacher()
	local now = workspace:GetServerTimeNow()
	local st = {
		absent = t and t:GetAttribute("Absente") == true,
		crise = t and t:GetAttribute("Crise") == true,
		blind = t and t:GetAttribute("VisionActive") == false,
		headDown = t and t:GetAttribute("TeteBaissee") == true,
		vu = LocalPlayer:GetAttribute("Vu") == true,
		vuCoin = LocalPlayer:GetAttribute("VuCoin") == true,
		soupcon = tonumber(LocalPlayer:GetAttribute("Soupcon")) or 0,
		puni = LocalPlayer:GetAttribute("Puni"),
		etat = t and t:GetAttribute("Etat"),
		poursuit = t and t:GetAttribute("Poursuit"),
		tient = t and t:GetAttribute("Tient"),
	}
	local alerte = t and tonumber(t:GetAttribute("Alerte"))
	local retour = t and tonumber(t:GetAttribute("Retour"))
	st.turning = alerte ~= nil and alerte > now
	st.safeLeft = retour and (retour - now) or nil
	st.lightsOff = workspace:GetAttribute("LumiereEteinte") == true
	st.shutters = tonumber(workspace:GetAttribute("VoletsCible")) or 0
	st.dark = workspace:GetAttribute("SalleSombre") == true
		and LocalPlayer:GetAttribute("Classe") ~= "Stinky"
	local trp, rp = teacherRoot(), charRoot()
	st.teacherDist = (trp and rp) and (trp.Position - rp.Position).Magnitude or 999
	st.hardSafe = st.absent or st.headDown or st.crise
	st.safeWindow = st.hardSafe or st.dark
	darkOnly = st.dark and not st.hardSafe
	return st
end

local toolFirstSeen = {}
local function pickAction(st)
	local tools = toolsById()
	for id in pairs(toolFirstSeen) do if not tools[id] then toolFirstSeen[id] = nil end end
	for id in pairs(tools) do if not toolFirstSeen[id] then toolFirstSeen[id] = os.clock() end end
	local candidates = {}
	for id, tool in pairs(tools) do
		local it = ITEMS[id]
		if it and id ~= "BouleNeige" and id ~= "Sifflet" and id ~= "Tablette" and os.clock() >= (failUntil[id] or 0) then
			local ok = tool.Parent ~= nil
			local sacCsv = tostring(LocalPlayer:GetAttribute("Sac") or "")
			local inSac = ("," .. sacCsv .. ","):find("," .. id .. ",", 1, true) ~= nil
			local stock = tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0
			if id == "Pigeon" then stock = tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0
			elseif id == "Telecommande" then stock = tonumber(LocalPlayer:GetAttribute("Telecommande")) or 0
			elseif id == "Peinture" then stock = 1 end
			if stock <= 0 then ok = false end
			if not inSac and id ~= "Pigeon" and id ~= "Telecommande" and id ~= "Peinture" and it.genre ~= "Secours" then ok = false end
			if it.genre == "Secours" then ok = ok and st.puni ~= nil end
			if id == "Pomme" then ok = ok and st.soupcon >= 40 and not st.absent end
			if id == "CleBureau" then ok = ok and not st.absent and st.soupcon >= 40 end
			
			if id == "Telecommande" then ok = ok and LocalPlayer:GetAttribute("Enceinte") == true end
			if id == "Sifflet" then ok = false end
			if it.genre == "Lancer" and os.clock() - lastThrowAt < 1.0 then ok = false end
			if (it.genre == "Siege" or it.genre == "Meuble" or it.genre == "Sol" or it.genre == "Point") and not st.safeWindow then
				local farSafe = st.teacherDist > 30 and not st.vu and not st.vuCoin and st.soupcon < 20
					and id ~= "MegaCoussin" and id ~= "Airbag" and id ~= "Araignee" and id ~= "SelCafe" and id ~= "SeauConfettis"
				if not farSafe and not (it.genre == "Point" and st.teacherDist > 35 and not st.vu and not st.vuCoin) then
					ok = false
				end
			end
			if id == "Fumigene" then
				local fin = tonumber(workspace:GetAttribute("PhaseFin"))
				ok = ok and st.safeWindow and fin ~= nil and (fin - workspace:GetServerTimeNow()) < 25
			end
			if id == "Reveil" then
				local fin = tonumber(workspace:GetAttribute("PhaseFin"))
				ok = ok and fin ~= nil and (fin - workspace:GetServerTimeNow()) > 28
					and type(workspace:GetAttribute("ReveilArmoire")) ~= "number"
			end
			if id == "Enceinte" and LocalPlayer:GetAttribute("Enceinte") then ok = false end
			if id == "SeauConfettis" then ok = ok and st.hardSafe end
			if ok and (id == "Araignee" or id == "SelCafe") then
				local trapped, why = deskTrapped()
				if trapped then ok = false trapLog("pick-desk-" .. id, "TRAP-SKIP pick " .. id .. " desk trapped: " .. tostring(why)) end
			end
			if ok and it.genre == "Siege" and (id == "MegaCoussin" or id == "Airbag") then
				local seat = teacherChairSeat()
				if not seat or seat.Occupant or trapOnSeat(seat) then
					ok = false
					trapLog("pick-siege-" .. id, "TRAP-SKIP pick " .. id .. " teacher chair occupied/trapped")
				end
			end
			if ok and id == "SelCafe" and not findPath({ "Objets", "Tasse" }) then ok = false end
			if ok and id == "Souris" and workspace:FindFirstChild("SourisMecanique") then ok = false end
			if ok and id == "Briquet" and workspace:GetAttribute("FeuPoubelle") then ok = false end
			if ok and id == "SeauConfettis" and workspace:FindFirstChild("SeauSurLaPorte") then ok = false end
			if ok then
				local s = score(id)
				local age = os.clock() - (toolFirstSeen[id] or os.clock())
				if it.genre ~= "Secours" and id ~= "Pomme" and id ~= "CleBureau" and id ~= "Fumigene" and id ~= "Reveil" then
					s = s + math.min(60, age * 2)
				end
				if id == "Micro" then s = s + 40 end
				if id == "Bonbon" or id == "Haricots" or CollectionService:HasTag(tool, "Nourriture") then s = s + 200 end
				if id == "Enceinte" then s = s + 30 end
				if id == lastItemId or id == lastThrowId then s = s * 0.05 end
				if st.safeWindow and it.grosse then s = s * 2 end
				table.insert(candidates, { id = id, tool = tool, s = s })
			end
		end
	end
	if phase() == "Cours" and not st.puni and not st.vu and st.soupcon < 45 and not tools.Pigeon and (tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0) > 0 and os.clock() >= (failUntil.Pigeon or 0) then
		table.insert(candidates, { id = "Pigeon", tool = nil, s = 120 })
	end
	if phase() == "Cours" and not st.puni and not st.vu and st.soupcon < 45 and not tools.Telecommande and (tonumber(LocalPlayer:GetAttribute("Telecommande")) or 0) > 0
		and LocalPlayer:GetAttribute("Enceinte") == true and os.clock() >= (failUntil.Telecommande or 0) then
		table.insert(candidates, { id = "Telecommande", tool = nil, s = 90 })
	end
	table.sort(candidates, function(a, b) return a.s > b.s end)
	if os.clock() - (trapLogAt.candidates or 0) > 2 then
		trapLogAt.candidates = os.clock()
		local parts = {}
		for i = 1, math.min(8, #candidates) do parts[i] = candidates[i].id .. "=" .. ("%.0f"):format(candidates[i].s) .. "(age" .. ("%.0f"):format(os.clock() - (toolFirstSeen[candidates[i].id] or os.clock())) .. "s)" end
		log("ITEM candidates: " .. table.concat(parts, " ") .. " safe=" .. tostring(st.safeWindow) .. " dark=" .. tostring(st.dark) .. " soupcon=" .. tostring(st.soupcon) .. " teacherDist=" .. ("%.0f"):format(st.teacherDist or 999))
	end
	return candidates[1], tools
end

local PRANK_ACTIONS = {
	["turn off the lights"] = true, ["turn on the lights"] = true,
	["close the shutters"] = true, ["open the shutters"] = true,
	["yank the blinds"] = true, ["open the window"] = true,
	["unplug the computer"] = true, ["write on the board"] = true,
	["flip the desk"] = true, ["hack the projector"] = true,
	["erase the board"] = true, ["move the clock forward"] = true,
	["fake announcement"] = true, ["turn on the tap"] = true,
	["throw her papers"] = true, ["roll the globe"] = true,
	["bite her apple"] = true, ["hide her book"] = true,
	["unlock"] = true,
	["salt her coffee"] = true,
	["knock over the bookshelf"] = true, ["tear down the poster"] = true,
	["write or draw on the board"] = true,
	["change her ringtone"] = true, ["fart powder in her coffee"] = true,
	["hot sauce in her sandwich"] = true, ["put salt in her sugar"] = true,
	["swap her coffee for decaf"] = true,
	["grab the paint"] = true, ["stick a wanted poster"] = true,
	["take it"] = true, ["hide a mega whoopee cushion"] = true,
	["pull the fire alarm"] = true,
	["make the school dance!"] = true, ["dive in mystery soup"] = true,
	["eat giant burger"] = true, ["quack giant duck"] = true,
	["spin merry-go-round"] = true,
	["pick up"] = true,
}
local promptCooldown, actionCooldown, recreAttempted = {}, {}, {}
local boardPending, boardGen = false, 0
task.spawn(function()
	local farces = ReplicatedStorage:WaitForChild("Farces", 10)
	local bazar = ReplicatedStorage:WaitForChild("Bazar", 10)
	local ecrire = farces and farces:WaitForChild("EcrireTableau", 10)
	local dessin = bazar and bazar:WaitForChild("Dessin", 10)
	if ecrire and dessin then
		ecrire.OnClientEvent:Connect(function(list)
			if boardPending and CFG.autoPlay and not destroyed and type(list) == "table" then
				boardPending = false
				log("BOARD LIST " .. serialize(list))
				dessin:FireServer("Visage")
				log("BOARD SENT Dessin Visage")
			end
		end)
	end
end)
local function promptSupport(prompt)
	local parent = prompt.Parent
	if parent and (parent:IsA("BasePart") or parent:IsA("Attachment")) then return parent end
	if parent and parent:IsA("Model") then
		return parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end
local promptCache, promptCacheAt = nil, 0
local function allPrompts()
	if promptCache and os.clock() - promptCacheAt < 1 then return promptCache end
	local list = {}

	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			local top = d
			while top.Parent and top.Parent ~= workspace do top = top.Parent end
			local zone = top.Name
			if d:IsDescendantOf(workspace:FindFirstChild("Ecole") or workspace) then
				local p2 = d
				while p2 and p2.Name ~= "SalleProfs" and p2 ~= workspace do p2 = p2.Parent end
				if p2 and p2.Name == "SalleProfs" then zone = "lounge" end
			end
			table.insert(list, { prompt = d, zone = zone })
		end
	end
	promptCache, promptCacheAt = list, os.clock()
	return list
end
local function tryInteract(st, keyOnly, outsideOnly)
	if not CFG.interact or not CFG.teleport then return nil end
	local now = os.clock()
	local best, bestScore = nil, 15
	local candLog = {}
	for _, e in ipairs(allPrompts()) do
		local pr = e.prompt
		local action = pr.ActionText:lower()
		local object = pr.ObjectText:lower()
		local isKey = object == "classroom key" and action == "take"
		if keyOnly and not isKey then continue end
		if outsideOnly and not (action == "spin merry-go-round" or action == "make the school dance!" or action == "dive in mystery soup"
			or action == "eat giant burger" or action == "quack giant duck"
			) then continue end
		if phase() == "Rentree" and e.zone ~= "Classe" then continue end
		if phase() == "Recre" and recreAttempted[pr] then continue end
		if phase() == "Recre" and e.zone == "Classe" and workspace:GetAttribute("ClasseOuverte") ~= true and action ~= "unlock" then continue end
		if action == "pick up" and object ~= "pigeon" then continue end
		if action == "pick up" and object == "pigeon" and (tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0) >= 3 then continue end
		if (action == "make the school dance!" or action == "dive in mystery soup" or action == "eat giant burger"
			or action == "quack giant duck") and not st.hardSafe and phase() ~= "Recre" then continue end
		if action == "spin merry-go-round" and phase() ~= "Recre" then continue end
		if (action == "turn off the lights" or action == "close the shutters")
			and not st.hardSafe and not st.dark
			and (LocalPlayer:GetAttribute("Vu") == true or LocalPlayer:GetAttribute("VuCoin") == true
				or (tonumber(LocalPlayer:GetAttribute("Soupcon")) or 0) >= 20) then continue end
		if pr.Enabled and pr.MaxActivationDistance > 0 and ((PRANK_ACTIONS[action] and not (action == "unlock" and object ~= "classroom door") and not (action == "take it" and object ~= "fire extinguisher")) or isKey)
			and now >= (promptCooldown[pr] or 0) and now >= (actionCooldown[action] or 0) then
			if e.zone == "lounge" and not (st.absent and st.safeLeft and st.safeLeft > 10)
				and not (phase() == "Recre" and isKey) then
				continue
			end
			if action == "flip the desk" and LocalPlayer:GetAttribute("Place")
				and pr:GetFullName():find("TableEleve_" .. string.format("%02d", LocalPlayer:GetAttribute("Place")), 1, true) then continue end
			if action == "take it" and (not st.hardSafe or toolsById().Extincteur
				or (tonumber(LocalPlayer:GetAttribute("Extincteur")) or 0) > 0) then continue end
			if action == "unlock" and (not LocalPlayer:GetAttribute("CleClasse") or workspace:GetAttribute("ClasseOuverte")) then continue end
			if action == "hide a mega whoopee cushion" then
				local seat = teacherChairSeat()
				local trapped = seat and trapOnSeat(seat) or nil
				if trapped then
					trapLog("prompt-mega", "TRAP-SKIP prompt hide mega, teacher chair already trapped")
					continue
				end
				if seat and seat.Occupant then continue end
			end
			if isKey and LocalPlayer:GetAttribute("CleClasse") then continue end
			if phase() == "Cours" and not st.hardSafe and e.zone ~= "Classe" then continue end
			if action == "open the shutters" or action == "open the window" or action == "turn on the lights" then continue end
			if action == "turn off the lights" and st.lightsOff then continue end
			if action == "close the shutters" and (st.shutters or 0) >= 1 then continue end
			local sup = promptSupport(pr)
			local r = charRoot()
			if sup and r then
				local pos = sup:IsA("Attachment") and sup.WorldPosition or sup.Position
				local trp = teacherRoot()
				if st.dark and not st.hardSafe and trp and (pos - trp.Position).Magnitude < 14 then
					continue
				end
				if not st.safeWindow and phase() ~= "Recre" and trp and (pos - trp.Position).Magnitude < 30 then
					continue
				end
				local score = isKey and 100 or (e.zone == "lounge" and 80 or 50)
			if not st.dark and (action == "turn off the lights" or action == "close the shutters") then
				score = score + (action == "close the shutters" and 520 or 500)
			end
			local ACTION_SCORE = {
				["stick a wanted poster"] = 60, ["turn on the tap"] = 55,
				["hack the projector"] = 50, ["fake announcement"] = 50,
				["tear down the poster"] = 40, ["roll the globe"] = 35,
				["knock over the bookshelf"] = 55, ["grab the paint"] = 55, ["hide a mega whoopee cushion"] = 60,
				["pull the fire alarm"] = -80, ["take it"] = 70,
				["erase the board"] = 40, ["flip the desk"] = (phase() == "Recre" and 55 or 35),
				["unlock"] = (phase() == "Recre" and 70 or 0), ["yank the blinds"] = -80, ["move the clock forward"] = -80,
				["write or draw on the board"] = 65, ["unplug the computer"] = 45, ["throw her papers"] = 45,
				["hide her book"] = 45, ["bite her apple"] = 30, ["make the school dance!"] = 60,
				["dive in mystery soup"] = 40, ["eat giant burger"] = 40, ["quack giant duck"] = 40,
				["spin merry-go-round"] = 30, ["pick up"] = 35,
			}
			score = score + (ACTION_SCORE[action] or 0)
			if st.dark and (action == "turn on the lights" or action == "open the shutters"
				or action == "open the window") then
				continue
			end
				score = score - (pos - r.Position).Magnitude * 0.1
				table.insert(candLog, { action = action, object = object, zone = e.zone, score = score, path = pr:GetFullName() })
				if score > bestScore then best, bestScore = { e = e, pos = pos }, score end
			end
		end
	end
	table.sort(candLog, function(a, b) return a.score > b.score end)
	local topParts = {}
	for i = 1, math.min(8, #candLog) do topParts[i] = candLog[i].action .. "/" .. candLog[i].object .. "=" .. ("%.0f"):format(candLog[i].score) end
	local objSig = table.concat(topParts, "|")
	if #candLog > 0 and (objSig ~= trapLogAt.objSig or os.clock() - (trapLogAt.objAt or 0) > 2) then
		trapLogAt.objSig, trapLogAt.objAt = objSig, os.clock()
		log(("OBJ phase=%s keyOnly=%s candidates=%d top: %s"):format(tostring(phase()), tostring(keyOnly), #candLog, table.concat(topParts, " | ")))
	end
	if not best then return nil end
	local pr = best.e.prompt
	log(("OBJ-FIRE action=%q object=%q zone=%s score=%.0f path=%s pos=%s"):format(pr.ActionText, pr.ObjectText, best.e.zone, bestScore, pr:GetFullName(), serialize(best.pos)))
	promptCooldown[pr] = now + 1.5
	local toSeat = mySeatModel()
	local seatPos = toSeat and seatPartOf(toSeat) and seatPartOf(toSeat).Position
	local standDist = math.min(3, pr.MaxActivationDistance * 0.7)
	local seatDir = seatPos and (seatPos - best.pos) or Vector3.new(0, 0, 3)
	seatDir = Vector3.new(seatDir.X, 0, seatDir.Z)
	if seatDir.Magnitude < 0.1 then seatDir = Vector3.new(0, 0, 3) end
	if pr.ActionText:lower() == "write or draw on the board" then
		teleportTo(Vector3.new(best.pos.X, best.pos.Y - 3, best.pos.Z) + seatDir.Unit * 2, best.pos)
	elseif pr.ObjectText:lower() == "classroom key" then
		teleportTo(best.pos + Vector3.new(0, 0.5, 0) + seatDir.Unit * 1.5, best.pos)
	else
		teleportTo(best.pos + Vector3.new(0, 1.5, 0) + seatDir.Unit * standDist, best.pos)
	end
	task.wait(0.25)
	local triggered = false
	local promptConn = pr.Triggered:Connect(function() triggered = true end)
	local function stillOk()
		if not CFG.autoPlay or not CFG.interact then return false end
		if LocalPlayer:GetAttribute("Vu") == true then return false end
		local ph = phase()
		if ph == "Recre" then
			local isKey = pr.ObjectText:lower() == "classroom key" and pr.ActionText:lower() == "take"
			local act = pr.ActionText:lower()
			local outside = act == "spin merry-go-round" or act == "make the school dance!" or act == "dive in mystery soup"
				or act == "eat giant burger" or act == "quack giant duck"
				
			return isKey or outside or (teacherInLounge() and (workspace:GetAttribute("ClasseOuverte") == true or pr.ActionText:lower() == "unlock"))
		end
		if ph ~= "Cours" and ph ~= "Rentree" then return false end
		local ts = teacherState()
		if pr.ActionText:lower() == "take it" then return ts.hardSafe end
		if ph == "Cours" and best.e.zone ~= "Classe" then return ts.hardSafe end
		return ts.safeWindow or ((ts.teacherDist or 0) > 30 and LocalPlayer:GetAttribute("VuCoin") ~= true and (tonumber(LocalPlayer:GetAttribute("Soupcon")) or 0) < 20 and not ts.turning)
	end
	local actNow = pr.ActionText:lower()
	if actNow == "open the shutters" or actNow == "open the window" or actNow == "turn on the lights" then log("OBJ-ABORT undo flipped: " .. actNow) promptConn:Disconnect() sitOwnSeat() return "abort undo " .. actNow end
	log("OBJ stillOk=" .. tostring(stillOk()) .. " vu=" .. tostring(LocalPlayer:GetAttribute("Vu")) .. " soupcon=" .. tostring(LocalPlayer:GetAttribute("Soupcon")))
	if stillOk() and fireproximityprompt then
		if pr.ActionText:lower() == "write or draw on the board" then
			boardGen += 1
			local myGen = boardGen
			boardPending = true
			task.delay(5, function() if boardGen == myGen then boardPending = false end end)
		end
		pcall(fireproximityprompt, pr)
		task.wait(0.12)
	end
	if stillOk() and not triggered then
		pcall(function()
			pr:InputHoldBegin()
			local holdEnd = os.clock() + math.max(0.1, pr.HoldDuration)
			while os.clock() < holdEnd do
				if not stillOk() then break end
				task.wait(0.1)
			end
			pr:InputHoldEnd()
		end)
	end
	task.wait(0.1)
	log(("OBJ-RESULT action=%q object=%q triggered=%s cle=%s classeOuverte=%s"):format(pr.ActionText, pr.ObjectText, tostring(triggered), tostring(LocalPlayer:GetAttribute("CleClasse")), tostring(workspace:GetAttribute("ClasseOuverte"))))
	promptConn:Disconnect()
	if triggered then
		promptCooldown[pr] = os.clock() + ((pr.ActionText:lower() == "unplug the computer" or pr.ActionText:lower() == "bite her apple" or pr.ActionText:lower() == "take it" or pr.ActionText:lower() == "grab the paint" or pr.ActionText:lower() == "hide a mega whoopee cushion" or pr.ActionText:lower() == "pull the fire alarm") and 60 or (teacherState().dark and 1.5 or 6))
		local actCd = pr.ActionText:lower()
		if actCd == "write or draw on the board" or actCd == "stick a wanted poster" or actCd == "grab the paint" then
			actionCooldown[actCd] = os.clock() + 15
		end
		if phase() == "Recre" and actCd ~= "unlock"
			and not (actCd == "take" and pr.ObjectText:lower() == "classroom key") then
			recreAttempted[pr] = true
		end
	end
	lastActionAt, lastItemId = os.clock(), pr.ActionText:lower()
	if triggered and pr.ObjectText:lower() == "classroom key" then GEN.SAKIZU_WORST.hasKey = true end
	if workspace:GetAttribute("ClasseOuverte") then GEN.SAKIZU_WORST.hasKey = false end
	if (phase() == "Cours" or phase() == "Rentree") and not teacherState().dark then task.wait(0.15) sitOwnSeat() end
	return "interact " .. pr.ActionText
end

local function keyPromptAvailable()
	if LocalPlayer:GetAttribute("CleClasse") then return false end
	for _, e in ipairs(allPrompts()) do
		local pr = e.prompt
		if pr.Enabled and pr.ObjectText:lower() == "classroom key" and pr.ActionText:lower() == "take"
			and os.clock() >= (promptCooldown[pr] or 0) then
			return true
		end
	end
	return false
end


local sprayReadyAt, sprayBusy = 0, false
local function sprayTeacher(st)
	if sprayBusy or destroyed or phase() ~= "Cours" then return false end
	if st.absent or not st.safeWindow or st.vu or st.soupcon >= 35 then return false end
	if LocalPlayer:GetAttribute("SacOuvert") then return false end
	if (tonumber(LocalPlayer:GetAttribute("Extincteur")) or 0) <= 0 then return false end
	local tool = toolsById().Extincteur
	local tr = teacherRoot()
	local remoteExt = remote("Farces", "Extincteur")
	if not tool or not tr or not remoteExt then return false end
	if not equipTool(tool) then return false end
	sprayBusy = true
	sprayReadyAt = os.clock() + 60
	log(("SPRAY start charge=%s teacherDist=%.1f safe=%s dark=%s"):format(tostring(LocalPlayer:GetAttribute("Extincteur")), st.teacherDist or 999, tostring(st.safeWindow), tostring(st.dark)))
	local r = charRoot()
	if r and (tr.Position - r.Position).Magnitude > 14 then
		teleportTo(tr.Position + Vector3.new(0, 2, 10), tr.Position)
		task.wait(0.25)
	end
	local target = tr.Position + Vector3.new(0, 0.8, 0)
	pcall(function() remoteExt:FireServer("debut", target) end)
	local sprayEnd = os.clock() + 1.2
	while os.clock() < sprayEnd and not destroyed and CFG.autoPlay and phase() == "Cours"
		and (tonumber(LocalPlayer:GetAttribute("Extincteur")) or 0) > 0 do
		task.wait(0.1)
		local trNow = teacherRoot()
		if trNow then pcall(function() remoteExt:FireServer("viser", trNow.Position + Vector3.new(0, 0.8, 0)) end) end
	end
	pcall(function() remoteExt:FireServer("fin") end)
	log("SPRAY fin charge=" .. tostring(LocalPlayer:GetAttribute("Extincteur")))
	sprayBusy = false
	lastActionAt, lastItemId = os.clock(), "Extincteur"
	if not teacherState().dark then sitOwnSeat() end
	return true
end

local soupconPaused, vuRecoveryUntil = false, 0
local function coursTick()
	local st = teacherState()
	if st.puni then
		if st.puni == "Bonnet" and os.clock() >= secoursReadyAt then
			secoursReadyAt = os.clock() + 3
			local tools = toolsById()
			if tools.Mouchoirs then useItem("Mouchoirs", tools.Mouchoirs)
			elseif tools.MotExcuse then useItem("MotExcuse", tools.MotExcuse) end
		end
		return "punished " .. tostring(st.puni)
	end
	if LocalPlayer:GetAttribute("Place") == nil then return "no seat yet" end
	if os.clock() - lastActionAt < CFG.actionGap then return "combo gap" end

	if st.vu and not st.hardSafe then vuRecoveryUntil = os.clock() + 3 end
	if os.clock() < vuRecoveryUntil and (st.vu or st.soupcon >= 10) and not st.hardSafe and (not st.dark or st.teacherDist < 14) then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "vu recovery soupcon=" .. tostring(st.soupcon)
	end
	if st.soupcon >= 45 and not st.hardSafe and (not st.dark or st.soupcon >= 70) then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "soupcon recovery " .. tostring(st.soupcon)
	end
	if st.soupcon >= CFG.soupconStop then soupconPaused = true end
	if soupconPaused and st.soupcon <= CFG.soupconResume and not st.vu then
		soupconPaused = false
	end
	if ((st.etat == "Attrape" and st.tient == LocalPlayer.UserId) or st.poursuit == LocalPlayer.UserId or (st.vu and st.teacherDist < 25)) and not st.puni then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 0.5 sitOwnSeat() end
		return "dodging to own seat"
	end
	if st.vu and not st.hardSafe then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "seen, staying still"
	end
	if soupconPaused and (not st.hardSafe or st.soupcon >= 70) then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "suspicion high, sitting"
	end
	if st.turning and not st.hardSafe then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "teacher turning, sitting"
	end

	local now = os.clock()
	if now >= (GEN.SAKIZU_WORST.eatReadyAt or 0) then
		for _, container in ipairs({ LocalPlayer:FindFirstChildOfClass("Backpack"), character() }) do
			if container then
				for _, tool in ipairs(container:GetChildren()) do
					if tool:IsA("Tool") and CollectionService:HasTag(tool, "Nourriture") then
						GEN.SAKIZU_WORST.eatReadyAt = now + 3
						if equipTool(tool) then pcall(function() tool:Activate() end) log("EAT snack " .. tool.Name) return "eat snack" end
					end
				end
			end
		end
	end
	if CFG.interact and (st.safeWindow or (st.teacherDist > 30 and not st.vuCoin and st.soupcon < 20)) and not st.vu and st.soupcon < 35
		then
		if os.clock() >= sprayReadyAt and sprayTeacher(st) then return "spray teacher" end
		local res = tryInteract(st)
		if res then return res end
	end
	if st.vuCoin and not st.hardSafe and not st.dark then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "teacher looking this way"
	end
	if st.teacherDist < 14 and not st.hardSafe then
		if os.clock() >= sitRetryAt then sitRetryAt = os.clock() + 1 sitOwnSeat() end
		return "teacher close, staying still"
	end
	local pick = pickAction(st)
	if not st.vu and now >= shoutReadyAt and (not pick or lastItemId ~= "Crier") and not pick and math.random() < 0.35 then
		local crier = remote("Farces", "Crier")
		if crier then
			crier:FireServer()
			shoutReadyAt = now + 20
			lastActionAt, lastItemId = now, "Crier"
			return "shout"
		end
	end
	if not st.vu and os.clock() >= peterReadyAt and (tonumber(LocalPlayer:GetAttribute("Pets")) or 0) > 0 and lastItemId ~= "Peter" and not pick and math.random() < 0.3 then
		local peter = remote("Farces", "Peter")
		if peter then
			peter:FireServer()
			peterReadyAt = now + 4
			lastActionAt, lastItemId = now, "Peter"
			return "fart"
		end
	end

	if pick and pick.id == "Souris" and workspace:FindFirstChild("SourisMecanique") then
		failUntil.Souris = os.clock() + 5
		pick = nil
	end
	if pick and pick.id == "Briquet" and workspace:GetAttribute("FeuPoubelle") then
		failUntil.Briquet = os.clock() + 5
		pick = nil
	end
	local porte = findPath({ "Structure", "Porte" })
	if pick and pick.id == "SeauConfettis" and (workspace:FindFirstChild("SeauSurLaPorte") or (porte and porte:GetAttribute("Ouverte"))) then
		failUntil.SeauConfettis = os.clock() + 5
		pick = nil
	end
	if pick then
		useItem(pick.id, pick.tool)
		return "prank " .. pick.id
	end

	if now >= (deskSwapReadyAt or 0) then
		local sacNow = tostring(LocalPlayer:GetAttribute("Sac") or "")
		local want = nil
		for _, id in ipairs({ "Sarbacane", "LanceVentouses", "BoulePuante", "Tarte", "Avion", "PeauBanane", "Coussin", "Reveil", "SeauConfettis", "Briquet", "Fumigene", "Enceinte" }) do
			if (tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0) > 0
				and not ("," .. sacNow .. ","):find("," .. id .. ",", 1, true) then want = id break end
		end
		local sacCountNow = 0
		for _ in string.gmatch(sacNow, "[^,]+") do sacCountNow += 1 end
		local capNow = 3 + (tonumber(LocalPlayer:GetAttribute("BonusSac")) or 0) + (tonumber(LocalPlayer:GetAttribute("Poches")) or 0)
		local hasExhausted = false
		for id in string.gmatch(sacNow, "[^,]+") do
			if (tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0) <= 0 and id ~= "Boulette" then hasExhausted = true end
			if (id == "Araignee" or id == "SelCafe") and deskTrapped() then hasExhausted = true end
			if id == "SeauConfettis" and not st.hardSafe then hasExhausted = true end
		end
		local sacPlein = tonumber(LocalPlayer:GetAttribute("SacPlein")) or 0
		if want and ((sacCountNow < capNow and sacPlein < 85) or hasExhausted) then
			local hum = humanoid()
			local seat = seatPartOf(mySeatModel())
			if hum and seat and hum.SeatPart == seat and not st.vu and st.soupcon < 35 then
				deskSwapReadyAt = now + 10
				local pup = remote("Farces", "Pupitre")
				if pup then
					log("DESK-SWAP want=" .. want .. " sac=" .. sacNow)
					local okOpen, resOpen = invokeTimeout(pup, "ouvrir")
					log(("DESK-SWAP ouvrir ok=%s res=%s"):format(tostring(okOpen), serialize(resOpen)))
					if okOpen and resOpen then
						task.wait(0.3)
						local cap = 3 + (tonumber(LocalPlayer:GetAttribute("BonusSac")) or 0) + (tonumber(LocalPlayer:GetAttribute("Poches")) or 0)
						local sacListNow = {}
						for id in string.gmatch(tostring(LocalPlayer:GetAttribute("Sac") or ""), "[^,]+") do table.insert(sacListNow, id) end
						if #sacListNow >= cap or (tonumber(LocalPlayer:GetAttribute("SacPlein")) or 0) >= 85 then
							local outId = nil
							for _, id in ipairs(sacListNow) do
								if (tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0) <= 0
									or ((id == "Araignee" or id == "SelCafe") and deskTrapped())
									or (id == "SeauConfettis" and not st.hardSafe) then outId = id break end
							end
							outId = outId or sacListNow[#sacListNow]
							if outId and outId ~= want then
								local okR, resR = invokeTimeout(pup, "ranger", outId)
								log(("DESK-SWAP ranger %s ok=%s res=%s sac=%s"):format(outId, tostring(okR), serialize(resR), tostring(LocalPlayer:GetAttribute("Sac"))))
								task.wait(0.3)
							end
						end
						local ok, res = invokeTimeout(pup, "prendre", want)
						log(("DESK-SWAP prendre %s ok=%s res=%s sac=%s"):format(want, tostring(ok), serialize(res), tostring(LocalPlayer:GetAttribute("Sac"))))
						task.wait(0.3)
						invokeTimeout(pup, "fermer")
					end
					return "desk swap " .. want
				end
			end
		end
	end
	local sacCsv = tostring(LocalPlayer:GetAttribute("Sac") or "")
	local sacCount = sacCsv == "" and 0 or select(2, sacCsv:gsub(",", ",")) + 1
	if now >= feuilleReadyAt and (tonumber(LocalPlayer:GetAttribute("Inv_Boulette")) or 0) <= 1 and sacCount <= 3 + (tonumber(LocalPlayer:GetAttribute("BonusSac")) or 0) + (tonumber(LocalPlayer:GetAttribute("Poches")) or 0) then
		local hum = humanoid()
		local seat = seatPartOf(mySeatModel())
		if not (hum and seat and hum.SeatPart == seat) then
			sitOwnSeat()
			feuilleReadyAt = now + 1.5
			return "sitting for paper"
		end
		local pup = remote("Farces", "Pupitre")
		if pup then
			feuilleReadyAt = now + 3
			lastActionAt = now
			task.spawn(function()
				if destroyed then return end
				invokeTimeout(pup, "feuille")
			end)
			return "paper"
		end
	end
	return "no items"
end

local function logInventory(reason)
	local sac = {}
	for id in string.gmatch(tostring(LocalPlayer:GetAttribute("Sac") or ""), "[^,]+") do sac[id] = true end
	local tools = toolsById()
	local invParts, idleParts, sacParts = {}, {}, {}
	local ids = {}
	for id in pairs(ITEMS) do table.insert(ids, id) end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local inv = tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0
		if inv > 0 or sac[id] or tools[id] then
			table.insert(invParts, id .. ":inv" .. inv .. (sac[id] and ",sac" or "") .. (tools[id] and ",tool" or ",NO-TOOL"))
		end
		if inv > 0 and not sac[id] and not tools[id] then table.insert(idleParts, id .. "(inv" .. inv .. ",not-in-sac)") end
		if sac[id] and not tools[id] then table.insert(idleParts, id .. "(sac,no-tool)") end
		if tools[id] and not sac[id] then table.insert(sacParts, id .. "(tool,not-in-sac)") end
	end
	for id, tool in pairs(tools) do
		if not ITEMS[id] then table.insert(idleParts, id .. "(tool-no-ITEMS-entry@" .. tostring(tool.Parent and tool.Parent.Name) .. ")") end
	end
	log(("INVENTORY[%s] phase=%s sac=%s capacityNote=see BUY-CHECK"):format(tostring(reason), tostring(phase()), tostring(LocalPlayer:GetAttribute("Sac"))))
	log("INVENTORY items: " .. (#invParts > 0 and table.concat(invParts, " ") or "none"))
	log("INVENTORY idle: " .. (#idleParts > 0 and table.concat(idleParts, " ") or "none") .. " | tool-not-in-sac: " .. (#sacParts > 0 and table.concat(sacParts, " ") or "none"))
	local usedParts, missParts = {}, {}
	for _, id in ipairs(ids) do
		if usedPranks[id] then table.insert(usedParts, id .. "x" .. usedPranks[id])
		else table.insert(missParts, id .. "(" .. tostring(missPranks[id] or (tools[id] and "in-tool-not-used" or "not-owned")) .. ")") end
	end
	log("CHECKLIST attempted: " .. (#usedParts > 0 and table.concat(usedParts, " ") or "none"))
	log("CHECKLIST miss: " .. (#missParts > 0 and table.concat(missParts, " ") or "none"))
	log(("INVENTORY extras Extincteur=%s Telecommande=%s Pigeons=%s Enceinte=%s Pets=%s"):format(
		tostring(LocalPlayer:GetAttribute("Extincteur")), tostring(LocalPlayer:GetAttribute("Telecommande")),
		tostring(LocalPlayer:GetAttribute("Pigeons")), tostring(LocalPlayer:GetAttribute("Enceinte")), tostring(LocalPlayer:GetAttribute("Pets"))))
end
local function logSnapshot(reason)
	local t = teacher()
	log(("STATE[%s] phase=%s jour=%s cours=%s timeLeft=%s hearts=%s/%s coins=%s ptsJour=%s quota=%s/%s place=%s sac=%s cle=%s soupcon=%s vu=%s vuCoin=%s puni=%s"):format(
		tostring(reason), tostring(phase()), tostring(workspace:GetAttribute("Jour")), tostring(workspace:GetAttribute("Cours")),
		tostring(workspace:GetAttribute("PhaseFin") and math.floor(workspace:GetAttribute("PhaseFin") - workspace:GetServerTimeNow())),
		tostring(LocalPlayer:GetAttribute("Coeurs")), tostring(LocalPlayer:GetAttribute("CoeursMax")),
		tostring(LocalPlayer:GetAttribute("Coins")), tostring(LocalPlayer:GetAttribute("BetisesJour")),
		tostring(workspace:GetAttribute("Betises")), tostring(workspace:GetAttribute("BetisesQuota")),
		tostring(LocalPlayer:GetAttribute("Place")), tostring(LocalPlayer:GetAttribute("Sac")),
		tostring(LocalPlayer:GetAttribute("CleClasse")), tostring(LocalPlayer:GetAttribute("Soupcon")),
		tostring(LocalPlayer:GetAttribute("Vu")), tostring(LocalPlayer:GetAttribute("VuCoin")), tostring(LocalPlayer:GetAttribute("Puni"))))
	log("STATE workspace attrs: " .. attrsStr(workspace))
	log("STATE player attrs: " .. attrsStr(LocalPlayer))
	log("STATE teacher attrs: " .. attrsStr(t))
	local toolParts = {}
	for id, tool in pairs(toolsById()) do table.insert(toolParts, id .. "@" .. tostring(tool.Parent and tool.Parent.Name)) end
	table.sort(toolParts)
	log("STATE tools: " .. table.concat(toolParts, " "))
	logInventory(reason)
end
local function logCensus(reason)
	local prompts = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then table.insert(prompts, d) end
	end
	table.sort(prompts, function(a, b) return a:GetFullName() < b:GetFullName() end)
	local enabled = 0
	for i, pr in ipairs(prompts) do
		if pr.Enabled then enabled = enabled + 1 end
		local sup = promptSupport(pr)
		local pos = sup and (sup:IsA("Attachment") and sup.WorldPosition or sup.Position) or nil
		log(("CENSUS[%s] %d/%d path=%s action=%q object=%q hold=%s dist=%s enabled=%s pos=%s"):format(
			tostring(reason), i, #prompts, pr:GetFullName(), pr.ActionText, pr.ObjectText,
			tostring(pr.HoldDuration), tostring(pr.MaxActivationDistance), tostring(pr.Enabled), serialize(pos)))
	end
	log(("CENSUS[%s] DONE total=%d enabled=%d disabled=%d"):format(tostring(reason), #prompts, enabled, #prompts - enabled))
end

local claimFailed = {}
local function claimGifts()
	if destroyed then return end
	local reclamer = remote("Progression", "Reclamer")
	if not reclamer then return end
	if LocalPlayer:GetAttribute("CadeauDispo") == true and not claimFailed.daily then
		local ok, res = invokeTimeout(reclamer, "CadeauJour")
		if ok and res == false then claimFailed.daily = true end
	end
	local temps = tonumber(LocalPlayer:GetAttribute("TempsJeu")) or 0
	local pris = {}
	for n in string.gmatch(LocalPlayer:GetAttribute("CadeauxPris") or "", "%d+") do pris[tonumber(n)] = true end
	for i, minutes in ipairs({ 5, 10, 20, 30 }) do
		if temps >= minutes * 60 and not pris[i] and not claimFailed[i] then
			local ok, res = invokeTimeout(reclamer, "Temps", i)
			if ok and res == false then claimFailed[i] = true end
		end
	end
end

task.spawn(function()
	if destroyed then return end
	local resultat = ReplicatedStorage:WaitForChild("Farces", 20) and ReplicatedStorage.Farces:WaitForChild("ResultatFarce", 20)
	if destroyed then return end
	if resultat then
		conn(resultat.OnClientEvent:Connect(function(kind, text, extra)
			log(("RESULTAT kind=%s text=%q extra=%s"):format(tostring(kind), tostring(text), serialize(extra)))
			local lt = tostring(text):lower()
			if lt:find("trapped") or lt:find("already a trap") then
				serverTrap.text, serverTrap.at = tostring(text), os.clock()
				if lt:find("desk") then serverTrap.desk = true end
				if lt:find("chair") or lt:find("seat") then serverTrap.chair = true end
				log(("TRAP-SERVER desk=%s chair=%s text=%q"):format(tostring(serverTrap.desk), tostring(serverTrap.chair), tostring(text)))
				logTrapState("server trapped text")
			end
			if kind == "cri" then shoutReadyAt = os.clock() + (tonumber(text) or 20) end
		end))
	end
	local marque = ReplicatedStorage:WaitForChild("Partie", 20) and ReplicatedStorage.Partie:WaitForChild("Marque", 20)
	if marque then
		local baseTable = {}
		conn(marque.OnClientEvent:Connect(function(p)
			if type(p) == "table" then
				local titre = tostring(p.titre or "nil")
				if p.base ~= nil then
					local rec = baseTable[titre] or { n = 0, maxPts = 0 }
					rec.n = rec.n + 1 rec.base = p.base rec.maxPts = math.max(rec.maxPts, tonumber(p.pts) or 0)
					baseTable[titre] = rec
					log(("BASE titre=%s base=%s n=%d maxPts=%s"):format(titre, tostring(rec.base), rec.n, tostring(rec.maxPts)))
				end
				log(("MARQUE pts=%s base=%s jour=%s combo=%s multCombo=%s titre=%s risque=%s marche=%s vu=%s prof=%s tir=%s spam=%s trop=%s double=%s plein=%s bonus=%s payload=%s"):format(
					tostring(p.pts), tostring(p.base), tostring(p.jour), tostring(p.combo), tostring(p.multCombo), titre,
					tostring(p.risque), tostring(p.marche), tostring(p.vu), tostring(p.prof), tostring(p.tir), tostring(p.spam),
					tostring(p.trop), tostring(p.double), tostring(p.plein), tostring(p.bonus), serialize(p)))
			else
				log("MARQUE payload=" .. serialize(p))
			end
		end))
		log("MARQUE listener ready")
	else
		log("MARQUE remote NOT FOUND")
	end
	local tableau = ReplicatedStorage:WaitForChild("Farces", 20) and ReplicatedStorage.Farces:WaitForChild("EcrireTableau", 20)
	if destroyed then return end
	if tableau then
		conn(tableau.OnClientEvent:Connect(function(list)
			log("TABLEAU list=" .. serialize(list) .. " auto=" .. tostring(CFG.autoPlay))
		end))
	end
end)

local lastPhase = nil
local pretFiredFor, seatFiredFor, rejouerFiredFor = nil, nil, nil
local busFiredAt, claimAt = 0, 0
local recreTryAt, rentreeTryAt, gardenAt, coinAt = 0, 0, 0, 0
local visitedPieces = {}
local function fakeSafeState()
	return { absent = false, blind = true, headDown = false, crise = false,
		hardSafe = true, safeWindow = true, dark = false, vu = false, vuCoin = false,
		soupcon = 0, safeLeft = 0, teacherDist = 999,
		lightsOff = workspace:GetAttribute("LumiereEteinte") == true,
		shutters = tonumber(workspace:GetAttribute("VoletsCible")) or 0 }
end
local function gardenPart()
	local cour = workspace:FindFirstChild("RecreCour")
	return cour and cour:FindFirstChildWhichIsA("BasePart", true)
end
local function nextCoinPart()
	local cour = workspace:FindFirstChild("RecreCour")
	local r = charRoot()
	if not cour or not r then return nil end
	local best, bestDist = nil, math.huge
	for _, piece in ipairs(cour:GetChildren()) do
		if piece.Name == "Piece" and not visitedPieces[piece] then
			local part = piece:IsA("BasePart") and piece or piece:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local d = (part.Position - r.Position).Magnitude
				if d < bestDist then best, bestDist = piece, d end
			end
		end
	end
	if not best then
		visitedPieces = {}
		return nil
	end
	visitedPieces[best] = true
	return best:IsA("BasePart") and best or best:FindFirstChildWhichIsA("BasePart", true)
end

local function takePigeon(allowInLounge)
	if (tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0) >= 3 then return false end
	if not CFG.interact or not CFG.teleport then return false end
	local r = charRoot()
	if not r then return false end
	local best, bestPos, bestDist = nil, nil, math.huge
	for _, e in ipairs(allPrompts()) do
		local pr = e.prompt
		if e.zone == "RecreCour" and pr.Parent and pr.Enabled and pr.MaxActivationDistance > 0
			and pr.ActionText:lower() == "pick up" and pr.ObjectText:lower() == "pigeon"
			and os.clock() >= (promptCooldown[pr] or 0) then
			local sup = promptSupport(pr)
			if sup then
				local pos = sup:IsA("Attachment") and sup.WorldPosition or sup.Position
				local d = (pos - r.Position).Magnitude
				if d < bestDist then best, bestPos, bestDist = pr, pos, d end
			end
		end
	end
	if not best then return false end
	promptCooldown[best] = os.clock() + 3
	local before = tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0
	log(("PIGEON fire path=%s pos=(%.1f,%.1f,%.1f) dist=%.1f pigeonsBefore=%d"):format(best:GetFullName(), bestPos.X, bestPos.Y, bestPos.Z, bestDist, before))
	local triggered = false
	local promptConn = best.Triggered:Connect(function() triggered = true end)
	teleportTo(bestPos + Vector3.new(0, 2, 3), bestPos)
	task.wait(0.25)
	local function stillWaiting()
		return CFG.autoPlay and not destroyed and phase() == "Recre" and (allowInLounge or not teacherInLounge()) and best.Parent ~= nil and best.Enabled
	end
	if stillWaiting() and fireproximityprompt then
		pcall(fireproximityprompt, best)
		task.wait(0.12)
	end
	if stillWaiting() and not triggered then
		pcall(function()
			best:InputHoldBegin()
			local holdEnd = os.clock() + math.max(0.1, best.HoldDuration)
			while os.clock() < holdEnd do
				if not stillWaiting() then break end
				task.wait(0.1)
			end
			best:InputHoldEnd()
		end)
	end
	task.wait(0.1)
	promptConn:Disconnect()
	log(("PIGEON result triggered=%s pigeonsBefore=%d pigeonsAfter=%d stillEnabled=%s"):format(tostring(triggered), before, tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0, tostring(best.Parent ~= nil and best.Enabled)))
	return true
end

local GROSSE_BUY = { "Sarbacane", "LanceVentouses", "BoulePuante", "Tarte", "Avion", "PeauBanane", "Coussin", "Reveil", "SeauConfettis", "Airbag", "MegaCoussin", "Fumigene", "Enceinte", "BombeGlue", "BalleGeante", "Briquet", "PetardConfettis", "PoudreEternuer", "BallonEau", "ChewingGum" }
local buyBusy, buyRetryAt = false, 0
local buyFailUntil = {}
local function sacList()
	local list = {}
	for id in string.gmatch(tostring(LocalPlayer:GetAttribute("Sac") or ""), "[^,]+") do
		table.insert(list, id)
	end
	return list
end
local function ownedCount(id)
	return tonumber(LocalPlayer:GetAttribute("Inv_" .. id)) or 0
end
local function shopPart()
	local r = charRoot()
	local best, bestDist = nil, math.huge
	for _, part in ipairs(workspace:GetDescendants()) do
		if part.Name == "Interaction" and part:IsA("BasePart") and part.Parent
			and part.Parent:GetAttribute("TypeStand") == "Boutique" then
			local d = r and (part.Position - r.Position).Magnitude or 0
			if d < bestDist then best, bestDist = part, d end
		end
	end
	return best
end
local function sacCapacity()
	local capacity = 3 + (tonumber(LocalPlayer:GetAttribute("BonusSac")) or 0)
		+ (tonumber(LocalPlayer:GetAttribute("Poches")) or 0)
	if (tonumber(LocalPlayer:GetAttribute("Telecommande")) or 0) > 0 then capacity = capacity - 1 end
	if (tonumber(LocalPlayer:GetAttribute("Pigeons")) or 0)
		+ (LocalPlayer:GetAttribute("PigeonAmi") == true and 1 or 0) > 0 then capacity = capacity - 1 end
	local hasSnack = false
	for _, container in ipairs({ LocalPlayer:FindFirstChildOfClass("Backpack"), character() }) do
		if container and not hasSnack then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and CollectionService:HasTag(tool, "Nourriture") then hasSnack = true break end
			end
		end
	end
	if hasSnack then capacity = capacity - 1 end
	if (LocalPlayer:GetAttribute("SlapHand") == true or LocalPlayer:GetAttribute("Pass_SlapHand") == true)
		and LocalPlayer:GetAttribute("EstProf") ~= true and LocalPlayer:GetAttribute("SlapHandRangee") ~= true
		and (workspace:GetAttribute("ServerMode") == "Match" or LocalPlayer:GetAttribute("InClass") == true) then
		capacity = capacity - 1
	end
	return math.max(0, capacity)
end
local function restockGrosse()
	if buyBusy then return true end
	if destroyed or phase() ~= "Recre" or os.clock() < buyRetryAt then return false end
	local day = math.max(1, tonumber(workspace:GetAttribute("Jour")) or 1)
	local coins = tonumber(LocalPlayer:GetAttribute("Coins")) or 0
	local missing, owned = {}, {}
	for _, id in ipairs(GROSSE_BUY) do
		local it = ITEMS[id]
		if it and day >= it.rang then
			local targetStock = (id == "Sarbacane" or id == "LanceVentouses" or id == "BoulePuante") and 2 or 1
			if ownedCount(id) >= targetStock then
				table.insert(owned, id)
			elseif coins >= it.prix + (coins > 800 and 200 or (day <= 2 and 100 or 500)) and os.clock() >= (buyFailUntil[id] or 0) then
				table.insert(missing, id)
			end
		end
	end
	local capacity = sacCapacity()
	local buySig = day .. "|" .. coins .. "|" .. capacity .. "|" .. tostring(LocalPlayer:GetAttribute("Sac")) .. "|" .. table.concat(missing, ",") .. "|" .. table.concat(owned, ",")
	if buySig ~= trapLogAt.buySig or os.clock() - (trapLogAt.buyAt or 0) > 5 then
		trapLogAt.buySig, trapLogAt.buyAt = buySig, os.clock()
		log(("BUY-CHECK day=%d coins=%d capacity=%d sac=%s missing=%s owned=%s"):format(day, coins, capacity,
			tostring(LocalPlayer:GetAttribute("Sac")), table.concat(missing, ","), table.concat(owned, ",")))
	end
	local current = sacList()
	local currentSet, keep = {}, {}
	for _, id in ipairs(current) do
		currentSet[id] = true
		if (id == "Mouchoirs" or id == "MotExcuse") and ownedCount(id) > 0 then table.insert(keep, id) end
	end
	local desired, desiredSet = {}, {}
	for _, id in ipairs(owned) do
		if #desired + #keep >= capacity then break end
		table.insert(desired, id)
		desiredSet[id] = true
	end
	if #desired + #keep < capacity then
		local others = {}
		for id, it in pairs(ITEMS) do
			if not desiredSet[id] and id ~= "Mouchoirs" and id ~= "MotExcuse" and id ~= "Bonbon" and id ~= "Haricots" and id ~= "Sifflet" and id ~= "Tablette" and id ~= "BouleNeige" and id ~= "Pigeon" and id ~= "Telecommande" and id ~= "Peinture" and id ~= "SelCafe" and id ~= "Araignee" and id ~= "Souris" and it.prix > 0 and ownedCount(id) > 0 and day >= it.rang then
				table.insert(others, id)
			end
		end
		table.sort(others, function(a, b) return score(a) > score(b) end)
		for _, id in ipairs(others) do
			if #desired + #keep >= capacity then break end
			table.insert(desired, id)
			desiredSet[id] = true
		end
	end
	local desiredSig = table.concat(desired, ",") .. "|" .. table.concat(keep, ",")
	if desiredSig ~= trapLogAt.desiredSig then
		trapLogAt.desiredSig = desiredSig
		log("BUY desired sac: " .. table.concat(desired, ",") .. " keep=" .. table.concat(keep, ","))
	end
	local equipNeeded = false
	for _, id in ipairs(current) do
		if not desiredSet[id] and not ((id == "Mouchoirs" or id == "MotExcuse") and ownedCount(id) > 0)
			and os.clock() >= (buyFailUntil[id] or 0) then equipNeeded = true end
	end
	for _, id in ipairs(desired) do
		if not currentSet[id] and os.clock() >= (buyFailUntil[id] or 0) then equipNeeded = true end
	end
	if #missing == 0 and not equipNeeded then return false end
	buyBusy = true
	buyRetryAt = os.clock() + 5
	task.spawn(function()
		pcall(function()
		local acheter = remote("Farces", "AcheterFarce")
		local choisirSac = remote("Farces", "ChoisirSac")
		if #missing > 0 and acheter then
			local shop = shopPart()
			if not shop then
				for _, id in ipairs(missing) do buyFailUntil[id] = os.clock() + 10 end
				missing = {}
			else
				log(("SHOP teleport pos=(%.1f,%.1f,%.1f) coins=%s missing=%s"):format(shop.Position.X, shop.Position.Y, shop.Position.Z, tostring(LocalPlayer:GetAttribute("Coins")), table.concat(missing, ",")))
				teleportTo(shop.Position + Vector3.new(0, 2, 3), shop.Position)
				task.wait(0.25)
			end
			for _, id in ipairs(missing) do
				if destroyed or not CFG.autoPlay or phase() ~= "Recre" then break end
				if shop then teleportTo(shop.Position + Vector3.new(0, 2, 3), shop.Position) task.wait(0.35) end
				if ownedCount(id) < ((id == "Sarbacane" or id == "LanceVentouses" or id == "BoulePuante") and 2 or 1) and (tonumber(LocalPlayer:GetAttribute("Coins")) or 0) >= ITEMS[id].prix + (((tonumber(LocalPlayer:GetAttribute("Coins")) or 0) > 800 and 200) or ((tonumber(workspace:GetAttribute("Jour")) or 1) <= 2 and 100 or 500)) then
					local ok, res = invokeTimeout(acheter, id)
					log(("BUY id=%s prix=%d ok=%s res=%s coinsAfter=%s invAfter=%s"):format(id, ITEMS[id].prix, tostring(ok), serialize(res), tostring(LocalPlayer:GetAttribute("Coins")), tostring(LocalPlayer:GetAttribute("Inv_" .. id))))
					if not ok or not res then
						buyFailUntil[id] = os.clock() + 10
						break
					end
					task.wait(0.4)
				end
			end
		end
		if choisirSac and not destroyed and CFG.autoPlay and phase() == "Recre" then
			local nowOwned = {}
			for _, id in ipairs(GROSSE_BUY) do
				if day >= ITEMS[id].rang and ownedCount(id) > 0 then table.insert(nowOwned, id) end
			end
			local nowCurrent = sacList()
			local nowSet, nowKeep = {}, 0
			for _, id in ipairs(nowCurrent) do
				nowSet[id] = true
				if (id == "Mouchoirs" or id == "MotExcuse") and ownedCount(id) > 0 then nowKeep = nowKeep + 1 end
			end
			capacity = sacCapacity()
			local nowDesired, nowDesiredSet = {}, {}
			for _, id in ipairs(nowOwned) do
				if #nowDesired + nowKeep >= capacity then break end
				table.insert(nowDesired, id)
				nowDesiredSet[id] = true
			end
			if #nowDesired + nowKeep < capacity then
				local others = {}
				for id, it in pairs(ITEMS) do
					if not nowDesiredSet[id] and id ~= "Mouchoirs" and id ~= "MotExcuse" and id ~= "Bonbon" and id ~= "Haricots" and id ~= "Sifflet" and id ~= "Tablette" and id ~= "BouleNeige" and id ~= "Pigeon" and id ~= "Telecommande" and id ~= "Peinture" and id ~= "SelCafe" and id ~= "Araignee" and id ~= "Souris" and it.prix > 0 and ownedCount(id) > 0 and day >= it.rang then
						table.insert(others, id)
					end
				end
				table.sort(others, function(a, b) return score(a) > score(b) end)
				for _, id in ipairs(others) do
					if #nowDesired + nowKeep >= capacity then break end
					table.insert(nowDesired, id)
					nowDesiredSet[id] = true
				end
			end
			log("BUY nowDesired sac: " .. table.concat(nowDesired, ","))
			for _, id in ipairs(nowDesired) do
				if destroyed or not CFG.autoPlay or phase() ~= "Recre" then break end
				if not nowSet[id] and #sacList() < capacity and os.clock() >= (buyFailUntil[id] or 0) then
					local ok, res = invokeTimeout(choisirSac, id, true)
					log(("EQUIP-ADD id=%s ok=%s res=%s sac=%s"):format(id, tostring(ok), serialize(res), tostring(LocalPlayer:GetAttribute("Sac"))))
					if not ok or not res then buyFailUntil[id] = os.clock() + 60 end
					task.wait(0.1)
				end
			end
		end
		end)
		buyBusy = false
		logInventory("after buy/equip")
	end)
	return true
end

local snapshotAt, lastCoursLog, lastCoursLogAt = 0, nil, 0
log("FULLDEBUG boot phase=" .. tostring(phase()) .. " place=" .. tostring(LocalPlayer:GetAttribute("Place")))
task.spawn(function()
	while gui.Parent and not destroyed do
		task.wait(0.12)
		waitLabel.Visible = CFG.autoPlay and phase() == "Recre" and not teacherInLounge()
		local ph = phase()
		if ph ~= lastPhase then
			log(("PHASE %s -> %s jour=%s cours=%s"):format(tostring(lastPhase), tostring(ph), tostring(workspace:GetAttribute("Jour")), tostring(workspace:GetAttribute("Cours"))))
			lastPhase = ph
			if ph == "Bilan" or ph == "Intro" or ph == "Places" or ph == "Ceremonie" or ph == "Recre" or ph == "Rentree" then
				serverTrap.desk, serverTrap.chair, serverTrap.text = false, false, nil
			end
			task.spawn(function() logSnapshot("phase " .. tostring(ph)) logTrapState("phase " .. tostring(ph)) logCensus("phase " .. tostring(ph)) end)
			pretFiredFor, seatFiredFor, rejouerFiredFor = nil, nil, nil
			claimFailed = {}
			visitedPieces = {}
			recreAttempted = {}
			if ph == "Cours" and CFG.autoPlay then sitOwnSeat() end
		end
		if not CFG.autoPlay then continue end
		if os.clock() - claimAt > 45 then claimAt = os.clock() task.spawn(claimGifts) end
		if os.clock() - snapshotAt > 10 then snapshotAt = os.clock() task.spawn(function() logSnapshot("10s") logTrapState("10s") end) end
		local inMatch = workspace:GetAttribute("ServerMode") == "Match" or LocalPlayer:GetAttribute("InClass") == true
		if not inMatch and ph == nil then
			if LocalPlayer:GetAttribute("DansLeBus") ~= true and os.clock() - busFiredAt > 3 then
				busFiredAt = os.clock()
				local bus = remote("Lobby", "MonterBus")
				if bus then log("BUS MonterBus HUD") bus:FireServer("HUD") end
			end
		elseif ph == "Intro" or ph == "Bilan" or ph == "Ceremonie" or ph == "Classement" then
			local key = ph .. tostring(workspace:GetAttribute("Jour"))
			if pretFiredFor ~= key then
				pretFiredFor = key
				local pret = remote("Partie", "Pret")
				if pret then log("PRET phase=" .. tostring(ph)) pret:FireServer() end
			end
			if ph == "Ceremonie" or ph == "Classement" then
				local q = remote("Partie", "Quitter")
				if q and rejouerFiredFor ~= key then
					rejouerFiredFor = key
					log("REJOUER") q:FireServer("Rejouer")
				end
			end
		elseif ph == "Places" then
			if not seatFiredFor then
				seatFiredFor = true
				local choisir = remote("Partie", "ChoisirPlace")
				if choisir then
					task.spawn(function()
						for _, seatNo in ipairs(CFG.seatOrder) do
							if destroyed or not CFG.autoPlay or phase() ~= "Places" then break end
							if table.find(CFG.seatOrder, LocalPlayer:GetAttribute("Place")) then break end
							log("SEAT try " .. seatNo .. " placeNow=" .. tostring(LocalPlayer:GetAttribute("Place"))) choisir:FireServer(seatNo)
							local deadline = os.clock() + 1
							while os.clock() < deadline and not destroyed and phase() == "Places" do
								if LocalPlayer:GetAttribute("Place") == seatNo then break end
								task.wait(0.1)
							end
							if LocalPlayer:GetAttribute("Place") == seatNo then break end
						end
					end)
				end
			end
		elseif ph == "Cours" then
			local ok, res = pcall(coursTick)
			if not ok then log("COURS-ERROR " .. tostring(res))
			elseif res ~= lastCoursLog or os.clock() - lastCoursLogAt > 2 then
				lastCoursLog, lastCoursLogAt = res, os.clock()
				log("COURS " .. tostring(res))
			end
		elseif ph == "Recre" then
			local phaseFin = tonumber(workspace:GetAttribute("PhaseFin"))
			local timeLeft = phaseFin and (phaseFin - workspace:GetServerTimeNow()) or 999
			local inLounge = teacherInLounge()
			if timeLeft < 3 then
				if os.clock() - gardenAt > 1 then
					gardenAt = os.clock()
					local part = gardenPart()
					if part then teleportTo(part.Position + Vector3.new(0, 3, 0)) end
				end
			elseif false then
			elseif timeLeft < 3 then
				if os.clock() - gardenAt > 1 then
					gardenAt = os.clock()
					local part = gardenPart()
					if part then teleportTo(part.Position + Vector3.new(0, 3, 0)) end
				end
			elseif CFG.interact and CFG.teleport and not inLounge and keyPromptAvailable()
				and os.clock() - recreTryAt >= 0.3 then
				recreTryAt = os.clock()
				tryInteract(fakeSafeState(), true)
			elseif not inLounge and takePigeon() then
				coinAt = 0
			elseif CFG.interact and CFG.teleport and not inLounge and os.clock() - recreTryAt >= 0.3
				and tryInteract(fakeSafeState(), false, true) then
				recreTryAt = os.clock()
			elseif timeLeft > 20 and not inLounge and restockGrosse() then
			elseif CFG.interact and CFG.teleport and inLounge and os.clock() - recreTryAt >= 0.3 then
				recreTryAt = os.clock()
				if not tryInteract(fakeSafeState()) and not takePigeon(true) then
					local pp = nextCoinPart()
					if pp then teleportTo(pp.Position + Vector3.new(0, 2, 0)) end
				end
			elseif not inLounge then
				if os.clock() - coinAt > 0.5 then
					coinAt = os.clock()
					local pp = nextCoinPart()
					if pp then teleportTo(pp.Position + Vector3.new(0, 2, 0)) end
				end
			end
		elseif ph == "Rentree" then
			sitOwnSeat()
			local rFin = tonumber(workspace:GetAttribute("PhaseFin"))
			local rLeft = rFin and (rFin - workspace:GetServerTimeNow()) or 999
			if rLeft > 5 and CFG.interact and CFG.teleport and os.clock() - rentreeTryAt >= 0.3 then
				rentreeTryAt = os.clock()
				tryInteract(fakeSafeState())
			end
		end

	end
end)
