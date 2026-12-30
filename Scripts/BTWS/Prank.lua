local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local GEN = (getgenv and getgenv()) or _G
if GEN.SAKIZU_WORST and GEN.SAKIZU_WORST.destroy then
	pcall(GEN.SAKIZU_WORST.destroy)
end
local destroyed = false
pcall(function()
	local host = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
	local old = host:FindFirstChild("SAKIZU_WorstStudent")
	if old then old:Destroy() end
end)

local CFG = {
	autoPlay = false,
	teleport = true,
	interact = true,
	actionGap = 0.25,
	soupconStop = 45,
	soupconResume = 22,
	seatOrder = { 19, 21, 22, 20, 23, 24 },
}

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

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade

local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_WorstStudent"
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
		local old = host:FindFirstChild("SAKIZU_WorstStudent")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_WorstStudent")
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

local ROOT_W = 220
local ROOT_H = 150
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
	{ onSet = function(v) CFG.autoPlay = v end })
UI.label(root, "This script was made in just a few minutes, so logic flaws are to be expected.", 10, 74, 200, 44,
	{ Size = UDim2.new(1, -20, 0, 44), Font = Enum.Font.Gotham, TextSize = 11,
		TextColor3 = Color3.fromRGB(255, 210, 90), TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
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
	if relX >= 158 then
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

local lastActionAt, lastItemId, lastThrowId = 0, nil, nil
local lastTeacherPos, lastTeacherAt = nil, 0
local darkOnly = false
local failUntil = {}
local shoutReadyAt, feuilleReadyAt, peterReadyAt, secoursReadyAt, sitRetryAt = 0, 0, 0, 0, 0
local solParams
local function useItem(id, tool)
	local it = ITEMS[id]
	if not it then return false end
	local function fail()
		failUntil[id] = os.clock() + 5
		lastActionAt = os.clock()
		return false
	end
	if not equipTool(tool) then
		return fail()
	end
	local util = remote("Farces", "UtiliserObjet")
	if not util then return fail() end
	local r = charRoot()
	local tr = teacherRoot()
	local head = character() and character():FindFirstChild("Head")
	local fromPos = head and head.Position or (r and r.Position)
	if not fromPos then return fail() end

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
		if GEN.SAKIZU_WORST.lastTargetKey ~= "teacher" and cands[1] and (tr.Position - fromPos).Magnitude <= 68 then
			for _, c in ipairs(cands) do if c.key == "teacher" then pickT = c break end end
		end
		if not pickT then for _, c in ipairs(cands) do
			if c.key ~= GEN.SAKIZU_WORST.lastTargetKey and c.key ~= GEN.SAKIZU_WORST.lastClassmateKey and c.d <= 68 then pickT = c break end
		end end
		if not pickT then pickT = cands[1] end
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
		util:FireServer(id, dir)
		lastThrowId = id
	elseif it.genre == "Siege" then
		if darkOnly then return fail() end
		local chair = findPath({ "Mobilier", "ChaiseProf" })
		local seat = seatPartOf(chair)
		if not seat then return fail() end
		if seat.Occupant then return fail() end
		for _, d in ipairs(workspace:GetChildren()) do
			if d.Name:sub(1, 5) == "Piege" and d:IsA("Model") then
				local pos = d:GetBoundingBox().Position
				if (pos - (seat.Position + Vector3.new(0, 0.6, 0))).Magnitude < 1.6 then
					return fail()
				end
			end
		end
		if r and (seat.Position - r.Position).Magnitude > 10.5 then
			teleportTo(seat.Position + Vector3.new(0, 3, 4), seat.Position)
			task.wait(0.25)
			r = charRoot()
			if r and (seat.Position - r.Position).Magnitude > 11.3 then return fail() end
		end
		util:FireServer(id, seat)
		task.wait(0.15)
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
		if not model then return fail() end
		part = model:IsA("BasePart") and model or model:FindFirstChildWhichIsA("BasePart", true)
		if not part then return fail() end
		local center = model:IsA("Model") and model:GetBoundingBox().Position or part.Position
		if darkOnly and tr and (center - tr.Position).Magnitude < 14 then
			return fail()
		end
		if r and (center - r.Position).Magnitude > (spec.dist - 2) then
			teleportTo(center + Vector3.new(0, 3, 5), center)
			task.wait(0.25)
			r = charRoot()
			if r and (center - r.Position).Magnitude > spec.dist - 0.4 then return fail() end
		end
		util:FireServer(id, part)
		task.wait(0.15)
		sitOwnSeat()
	elseif it.genre == "Sol" then
		if not tr then return fail() end
		if darkOnly then return fail() end
		local ahead = tr.Position + tr.CFrame.LookVector * 6
		local hit = workspace:Raycast(Vector3.new(ahead.X, ahead.Y + 4, ahead.Z), Vector3.new(0, -12, 0), solParams())
		if not hit or hit.Normal.Y < 0.7 then return fail() end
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
	st.hardSafe = st.absent or st.blind or st.headDown or st.crise
	st.safeWindow = st.hardSafe or st.dark
	darkOnly = st.dark and not st.hardSafe
	return st
end

local function pickAction(st)
	local tools = toolsById()
	local candidates = {}
	for id, tool in pairs(tools) do
		local it = ITEMS[id]
		if it and id ~= "Sifflet" and id ~= "Tablette" and os.clock() >= (failUntil[id] or 0) then
			local ok = true
			if it.genre == "Secours" then ok = st.puni ~= nil end
			if id == "Pomme" then ok = st.soupcon >= 55 and not st.absent end
			if id == "CleBureau" then ok = not st.absent and st.soupcon >= 40 end
			if id == "Micro" then ok = true end
			if (it.genre == "Siege" or it.genre == "Meuble" or it.genre == "Sol" or it.genre == "Point") and not st.safeWindow and not (it.genre == "Point" and st.teacherDist > 35 and not st.vu and not st.vuCoin) then
				ok = false
			end
			if id == "Fumigene" then
				local fin = tonumber(workspace:GetAttribute("PhaseFin"))
				ok = st.safeWindow and fin ~= nil and (fin - workspace:GetServerTimeNow()) < 25
			end
			if id == "Reveil" then
				local fin = tonumber(workspace:GetAttribute("PhaseFin"))
				ok = ok and fin ~= nil and (fin - workspace:GetServerTimeNow()) > 28
					and type(workspace:GetAttribute("ReveilArmoire")) ~= "number"
			end
			if id == "Enceinte" and LocalPlayer:GetAttribute("Enceinte") then ok = false end
			if ok then
				local s = score(id)
				if id == lastItemId or id == lastThrowId then s = s * 0.05 end
				if st.safeWindow and it.grosse then s = s * 2 end
				table.insert(candidates, { id = id, tool = tool, s = s })
			end
		end
	end
	table.sort(candidates, function(a, b) return a.s > b.s end)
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
}
local promptCooldown = {}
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
	if promptCache and os.clock() - promptCacheAt < 4 then return promptCache end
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
local function tryInteract(st, keyOnly)
	if not CFG.interact or not CFG.teleport then return nil end
	local now = os.clock()
	local best, bestScore = nil, (phase() == "Recre" and 20 or 35)
	for _, e in ipairs(allPrompts()) do
		local pr = e.prompt
		local action = pr.ActionText:lower()
		local object = pr.ObjectText:lower()
		local isKey = object == "classroom key" and action == "take"
		if keyOnly and not isKey then continue end
		if phase() == "Rentree" and e.zone ~= "Classe" then continue end
		if (action == "turn off the lights" or action == "close the shutters")
			and not st.hardSafe and not st.dark
			and (LocalPlayer:GetAttribute("Vu") == true or LocalPlayer:GetAttribute("VuCoin") == true) then continue end
		if pr.Enabled and pr.MaxActivationDistance > 0 and ((PRANK_ACTIONS[action] and not (action == "unlock" and object ~= "classroom door") and not (action == "take it" and object ~= "fire extinguisher")) or isKey)
			and now >= (promptCooldown[pr] or 0) and action ~= lastItemId then
			if e.zone == "lounge" and not (st.absent and st.safeLeft and st.safeLeft > 10)
				and not (phase() == "Recre" and isKey) then
				continue
			end
			if action == "flip the desk" and LocalPlayer:GetAttribute("Place")
				and pr:GetFullName():find("TableEleve_" .. string.format("%02d", LocalPlayer:GetAttribute("Place")), 1, true) then continue end
			if action == "unlock" and (not LocalPlayer:GetAttribute("CleClasse") or workspace:GetAttribute("ClasseOuverte")) then continue end
			if isKey and LocalPlayer:GetAttribute("CleClasse") then continue end
			if phase() == "Cours" and not st.safeWindow and e.zone ~= "Classe" then continue end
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
				score = score + 500
			end
			local ACTION_SCORE = {
				["stick a wanted poster"] = 60, ["turn on the tap"] = 55,
				["hack the projector"] = 50, ["fake announcement"] = 50,
				["tear down the poster"] = 70, ["roll the globe"] = 35,
				["knock over the bookshelf"] = 30, ["grab the paint"] = 30, ["hide a mega whoopee cushion"] = 60,
				["pull the fire alarm"] = 20,
				["erase the board"] = 40, ["flip the desk"] = 55,
				["unlock"] = (phase() == "Recre" and 70 or 0), ["yank the blinds"] = -80, ["move the clock forward"] = -80,
			}
			score = score + (ACTION_SCORE[action] or 0)
			if st.dark and (action == "turn on the lights" or action == "open the shutters"
				or action == "open the window") then
				continue
			end
				score = score - (pos - r.Position).Magnitude * 0.1
				if score > bestScore then best, bestScore = { e = e, pos = pos }, score end
			end
		end
	end
	if not best then return nil end
	local pr = best.e.prompt
	promptCooldown[pr] = now + ((pr.ActionText:lower() == "unplug the computer" or pr.ActionText:lower() == "bite her apple" or pr.ActionText:lower() == "take it" or pr.ActionText:lower() == "grab the paint" or pr.ActionText:lower() == "hide a mega whoopee cushion" or pr.ActionText:lower() == "pull the fire alarm") and 60 or (st.dark and 1.5 or 6))
	local toSeat = mySeatModel()
	local seatPos = toSeat and seatPartOf(toSeat) and seatPartOf(toSeat).Position
	local standDist = math.min(3, pr.MaxActivationDistance * 0.7)
	local seatDir = seatPos and (seatPos - best.pos) or Vector3.new(0, 0, 3)
	seatDir = Vector3.new(seatDir.X, 0, seatDir.Z)
	if seatDir.Magnitude < 0.1 then seatDir = Vector3.new(0, 0, 3) end
	teleportTo(best.pos + Vector3.new(0, 1.5, 0) + seatDir.Unit * standDist, best.pos)
	task.wait(0.25)
	local triggered = false
	local promptConn = pr.Triggered:Connect(function() triggered = true end)
	local function stillOk()
		if not CFG.autoPlay or not CFG.interact then return false end
		if LocalPlayer:GetAttribute("Vu") == true then return false end
		local ph = phase()
		if ph == "Recre" then
			local isKey = pr.ObjectText:lower() == "classroom key" and pr.ActionText:lower() == "take"
			return isKey or teacherInLounge()
		end
		if ph ~= "Cours" and ph ~= "Rentree" then return false end
		local ts = teacherState()
		return ts.safeWindow or ((ts.teacherDist or 0) > 30 and LocalPlayer:GetAttribute("VuCoin") ~= true and (tonumber(LocalPlayer:GetAttribute("Soupcon")) or 0) < 20 and not ts.turning)
	end
	local actNow = pr.ActionText:lower()
	if actNow == "open the shutters" or actNow == "open the window" or actNow == "turn on the lights" then promptConn:Disconnect() sitOwnSeat() return "abort undo " .. actNow end
	if stillOk() and fireproximityprompt then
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
	promptConn:Disconnect()
	lastActionAt, lastItemId = os.clock(), pr.ActionText:lower()
	if triggered and pr.ObjectText:lower() == "classroom key" then GEN.SAKIZU_WORST.hasKey = true end
	if workspace:GetAttribute("ClasseOuverte") then GEN.SAKIZU_WORST.hasKey = false end
	if not teacherState().dark then task.wait(0.15) sitOwnSeat() end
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

local soupconPaused = false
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
	if CFG.interact and (st.safeWindow or (st.teacherDist > 30 and not st.vuCoin and st.soupcon < 20)) and not st.vu and st.soupcon < 35
		then
		local pk = pickAction(st)
		local threw = false
		if pk and ITEMS[pk.id] and ITEMS[pk.id].genre == "Lancer" then threw = useItem(pk.id, pk.tool) == true end
		local res = tryInteract(st)
		if res then return res end
		if threw then return "threw, no interact" end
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
	if not st.vu and now >= shoutReadyAt and (not pick or lastItemId ~= "Crier") and math.random() < 0.35 then
		local crier = remote("Farces", "Crier")
		if crier then
			crier:FireServer()
			shoutReadyAt = now + 20
			lastActionAt, lastItemId = now, "Crier"
			return "shout"
		end
	end
	if not st.vu and os.clock() >= peterReadyAt and (tonumber(LocalPlayer:GetAttribute("Pets")) or 0) > 0 and lastItemId ~= "Peter" and math.random() < 0.3 then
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

	local sacCsv = tostring(LocalPlayer:GetAttribute("Sac") or "")
	local sacCount = sacCsv == "" and 0 or select(2, sacCsv:gsub(",", ",")) + 1
	if now >= feuilleReadyAt and not toolsById().Boulette and sacCount < 3 then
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
				pcall(function() return pup:InvokeServer("feuille") end)
			end)
			return "paper"
		end
	end
	return "no items"
end

local claimFailed = {}
local function claimGifts()
	if destroyed then return end
	local reclamer = remote("Progression", "Reclamer")
	if not reclamer then return end
	if LocalPlayer:GetAttribute("CadeauDispo") == true and not claimFailed.daily then
		local ok, res = pcall(function() return reclamer:InvokeServer("CadeauJour") end)
		if ok and res == false then claimFailed.daily = true end
	end
	local temps = tonumber(LocalPlayer:GetAttribute("TempsJeu")) or 0
	local pris = {}
	for n in string.gmatch(LocalPlayer:GetAttribute("CadeauxPris") or "", "%d+") do pris[tonumber(n)] = true end
	for i, minutes in ipairs({ 5, 10, 20, 30 }) do
		if temps >= minutes * 60 and not pris[i] and not claimFailed[i] then
			local ok, res = pcall(function() return reclamer:InvokeServer("Temps", i) end)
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
			if kind == "cri" then shoutReadyAt = os.clock() + (tonumber(text) or 20) end
		end))
	end
	local tableau = ReplicatedStorage:WaitForChild("Farces", 20) and ReplicatedStorage.Farces:WaitForChild("EcrireTableau", 20)
	if destroyed then return end
	if tableau then
		conn(tableau.OnClientEvent:Connect(function(list)
			if CFG.autoPlay and not destroyed then tableau:FireServer(1) end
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
task.spawn(function()
	while gui.Parent and not destroyed do
		task.wait(0.12)
		waitLabel.Visible = CFG.autoPlay and phase() == "Recre" and not teacherInLounge()
		if not CFG.autoPlay then
			continue
		end
		local ph = phase()
		if ph ~= lastPhase then
			lastPhase = ph
			pretFiredFor, seatFiredFor, rejouerFiredFor = nil, nil, nil
			claimFailed = {}
			visitedPieces = {}
			if ph == "Cours" then sitOwnSeat() end
		end
		if os.clock() - claimAt > 45 then claimAt = os.clock() task.spawn(claimGifts) end
		local inMatch = workspace:GetAttribute("ServerMode") == "Match" or LocalPlayer:GetAttribute("InClass") == true
		if not inMatch and ph == nil then
			if LocalPlayer:GetAttribute("DansLeBus") ~= true and os.clock() - busFiredAt > 3 then
				busFiredAt = os.clock()
				local bus = remote("Lobby", "MonterBus")
				if bus then bus:FireServer("HUD") end
			end
		elseif ph == "Intro" or ph == "Bilan" or ph == "Ceremonie" or ph == "Classement" then
			local key = ph .. tostring(workspace:GetAttribute("Jour"))
			if pretFiredFor ~= key then
				pretFiredFor = key
				local pret = remote("Partie", "Pret")
				if pret then pret:FireServer() end
			end
			if ph == "Ceremonie" or ph == "Classement" then
				local q = remote("Partie", "Quitter")
				if q and rejouerFiredFor ~= key then
					rejouerFiredFor = key
					q:FireServer("Rejouer")
				end
			end
		elseif ph == "Places" then
			if not seatFiredFor then
				seatFiredFor = true
				local choisir = remote("Partie", "ChoisirPlace")
				if choisir then
					task.spawn(function()
						for _, seatNo in ipairs(CFG.seatOrder) do
							if destroyed or phase() ~= "Places" then break end
							choisir:FireServer(seatNo)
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
			pcall(coursTick)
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
			elseif CFG.interact and CFG.teleport and not inLounge and keyPromptAvailable()
				and os.clock() - recreTryAt >= 0.3 then
				recreTryAt = os.clock()
				tryInteract(fakeSafeState(), true)
			elseif CFG.interact and CFG.teleport and inLounge and os.clock() - recreTryAt >= 0.3 then
				recreTryAt = os.clock()
				tryInteract(fakeSafeState())
			elseif not inLounge then
				if os.clock() - coinAt > 0.5 then
					coinAt = os.clock()
					local pp = nextCoinPart()
					if pp then teleportTo(pp.Position + Vector3.new(0, 2, 0)) end
				end
			end
		elseif ph == "Rentree" then
			sitOwnSeat()
			if CFG.interact and CFG.teleport and os.clock() - rentreeTryAt >= 0.3 then
				rentreeTryAt = os.clock()
				tryInteract(fakeSafeState())
			end
		end

	end
end)
