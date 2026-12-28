local SELF_PATH = "SAKIZU/GhostTrain/GhostTrainAutoPlay.lua"
local SELF_Q = [=====[local SELF_PATH = "SAKIZU/GhostTrain/GhostTrainAutoPlay.lua"
local SELF_Q = __QUINE_LITERAL__
local queueEnv = (getgenv and getgenv()) or _G
local fromQueue = queueEnv.SAKIZU_GHOST_QUEUE == true
queueEnv.SAKIZU_GHOST_QUEUE = nil
if game.PlaceId ~= 96604532794496 and game.PlaceId ~= 100458453003797 then return end
local selfFull = nil
local savedOk = false
if writefile and type(SELF_Q) == "string" and type(SELF_PATH) == "string" then
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	savedOk = pcall(function()
		selfFull = SELF_Q:gsub("__QUINE_LITERAL__", function() return lb .. SELF_Q .. rb end, 1)
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then pcall(makefolder, "SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/GhostTrain") then pcall(makefolder, "SAKIZU/GhostTrain") end
		end
		writefile(SELF_PATH, selfFull)
	end)
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local LP = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.SAKIZU_GHOST then
	env.SAKIZU_GHOST.auto = false
	env.SAKIZU_GHOST.solo = false
	if env.SAKIZU_GHOST.gui then pcall(function() env.SAKIZU_GHOST.gui:Destroy() end) end
	if env.SAKIZU_GHOST.crossGui then pcall(function() env.SAKIZU_GHOST.crossGui:Destroy() end) end
	pcall(function() RunService:UnbindFromRenderStep("SAKIZU_GHOST_CAM") end)
	if env.SAKIZU_GHOST.conns then
		for _, c in ipairs(env.SAKIZU_GHOST.conns) do pcall(function() c:Disconnect() end) end
	end
end
local S = { auto = true, solo = true, hideInfo = false, conns = {}, act = "starting", tried = {} }
local function setAct(a)
	S.act = a
	if S.stateLabel then S.stateLabel.Text = "State: " .. a end
	if S.crossState then S.crossState.Text = (S.centerPrefix or "") .. a end
end
local function alive() return env.SAKIZU_GHOST == S and S.auto end
local function envAlive() return env.SAKIZU_GHOST == S end
env.SAKIZU_GHOST = S
local function writeStop(v)
	if not writefile then return end
	pcall(function()
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then pcall(makefolder, "SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/GhostTrain") then pcall(makefolder, "SAKIZU/GhostTrain") end
		end
		writefile("SAKIZU/GhostTrain/stop.txt", v)
	end)
end
do
	if not fromQueue then writeStop("0") end
	local queue = queue_on_teleport or queueonteleport
	if queue and savedOk then
		pcall(queue, "local e=(getgenv and getgenv()) or _G local stopped=false pcall(function() local v=nil if isfile then if isfile('SAKIZU/GhostTrain/stop.txt') then v=readfile('SAKIZU/GhostTrain/stop.txt') end elseif readfile then v=readfile('SAKIZU/GhostTrain/stop.txt') end if type(v)=='string' and v:match('^%s*(.-)%s*$')=='1' then stopped=true end end) if stopped then e.SAKIZU_GHOST_QUEUE=nil return end pcall(function() if readfile and loadstring then local src=readfile('SAKIZU/GhostTrain/GhostTrainAutoPlay.lua') local f=src and loadstring(src) if f then e.SAKIZU_GHOST_QUEUE=true f() else e.SAKIZU_GHOST_QUEUE=nil end end end)")
	end
end
local guiParent = nil
while envAlive() and not guiParent do
	if gethui then local ok, h = pcall(gethui); if ok then guiParent = h end end
	guiParent = guiParent or LP:WaitForChild("PlayerGui", 10)
end
if not envAlive() then return end


local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_GHOST"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.Parent = guiParent
S.gui = gui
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
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, TextSize = #text > 14 and 11 or 12 })
	local stateLbl = UI.label(row, on and "ON" or "OFF", 210, 0, 40, 24, {
		Position = UDim2.new(1, -50, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120) })
	local function set(v, fire)
		on = v == true
		if fire and opts.onSet then
			if opts.onSet(on) == false then on = not on end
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
		while env.SAKIZU_GHOST == S do
			for step = 0, #target * 2 do
				if env.SAKIZU_GHOST ~= S then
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
			while env.SAKIZU_GHOST == S and os.clock() < holdUntil do
				task.wait(0.1)
			end
		end
	end)
end
local ROOT_W = 224
local ROOT_H = 188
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
S.stateLabel = UI.label(root, "State: starting", 10, 40, nil, 24, {
	Size = UDim2.new(1, -20, 0, 24),
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd })
UI.toggle(root, "AUTO PLAY", 68, true,
	{ onSet = function(v) S.auto = v; setAct(v and "auto on" or "auto off") end })
UI.toggle(root, "AUTO SOLO RUN", 96, true,
	{ onSet = function(v) S.solo = v; setAct(v and "solo run on" or "solo run off") end })
UI.toggle(root, "HIDE INFO", 124, false,
	{ onSet = function(v) S.hideInfo = v; if S.crossGui then S.crossGui.Enabled = not v end end })
local dragDist = {}
local function makeDraggable(handle, target)
	local active, dragStart, frameStart = nil, nil, nil
	handle.InputBegan:Connect(function(inp)
		if active then
			return
		end
		if handle == header then
			local mp = inp.Position
			for _, b in ipairs({ minBtn, closeBtn }) do
				local bp, bs = b.AbsolutePosition, b.AbsoluteSize
				if mp.X >= bp.X and mp.X <= bp.X + bs.X and mp.Y >= bp.Y and mp.Y <= bp.Y + bs.Y then return end
			end
		end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
		dragDist[target] = 0
	end)
	table.insert(S.conns, UserInputService.InputChanged:Connect(function(inp)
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
		dragDist[target] = d.Magnitude
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(S.conns, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then
			active = nil
		end
	end))
	table.insert(S.conns, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(header, root)
makeDraggable(iconBtn, iconBtn)
minBtn.Activated:Connect(function()
	iconBtn.Position = root.Position
	root.Visible = false
	iconBtn.Visible = true
end)
iconBtn.Activated:Connect(function()
	if (dragDist[iconBtn] or 0) >= 8 then return end
	root.Position = iconBtn.Position
	iconBtn.Visible = false
	root.Visible = true
	fitScale()
end)
closeBtn.Activated:Connect(function()
	writeStop("1")
	queueEnv.SAKIZU_GHOST_QUEUE = nil
	if clearqueueonteleport then pcall(clearqueueonteleport) end
	if clear_queue_on_teleport then pcall(clear_queue_on_teleport) end
	S.auto = false
	S.solo = false
	if env.SAKIZU_GHOST == S then env.SAKIZU_GHOST = nil end
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	pcall(function() RunService:UnbindFromRenderStep("SAKIZU_GHOST_CAM") end)
	gui:Destroy()
	if S.crossGui then pcall(function() S.crossGui:Destroy() end) end
end)
table.insert(S.conns, UserInputService.InputBegan:Connect(function(input, gpe)
	if not gpe and input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
			fitScale()
		else
			root.Visible = not root.Visible
		end
	end
end))
table.insert(S.conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))
fitScale()

local Net = nil
while envAlive() and not Net do
	Net = ReplicatedStorage:WaitForChild("Net", 15)
	if not Net then setAct("waiting net") end
end
if not envAlive() then return end
local Event, Report, State = nil, nil, nil
while envAlive() and not (Event and Report and State) do
	Event = Event or Net:WaitForChild("Event", 10)
	Report = Report or Net:WaitForChild("Report", 10)
	State = State or Net:WaitForChild("State", 10)
	if not (Event and Report and State) then setAct("waiting net") end
end
if not envAlive() then return end

local function st(k, d)
	local v = State:GetAttribute(k)
	if v == nil then return d end
	return v
end
local function now() return workspace:GetServerTimeNow() end
local function report(...)
	Report:FireServer(...)
end
local function num(v, d) return type(v) == "number" and v or (d or 0) end

S.skipKey = nil
S.skipAttempts = 0
S.skipNextAt = 0
local function trySkip()
	if not S.auto then return end
	local phase = st("Phase", "")
	local sceneId = st("SceneId", "")
	if sceneId == "" or sceneId == "IntroKisaragi" then return false end
	if phase ~= "Scene" and phase ~= "Opening" and phase ~= "Ending" then return false end
	local key = sceneId .. "@" .. tostring(st("SceneStart", "?"))
	if S.skipKey ~= key then
		S.skipKey = key
		S.skipAttempts = 0
		S.skipNextAt = 0
	end
	if S.skipAttempts >= 4 then return false end
	if os.clock() < S.skipNextAt then return false end
	S.skipAttempts += 1
	S.skipNextAt = os.clock() + (S.skipAttempts == 1 and 0.15 or S.skipAttempts == 2 and 0.35 or 0.8)
	setAct("skipping scene " .. sceneId)
	report("SkipScene", sceneId)
	local attempt = S.skipAttempts
	task.delay(attempt == 1 and 0.15 or attempt == 2 and 0.35 or 0.8, function()
		if env.SAKIZU_GHOST == S and S.skipKey == key and st("SceneId", "") == sceneId
			and (st("Phase", "") == "Scene" or st("Phase", "") == "Opening" or st("Phase", "") == "Ending") then
			trySkip()
		end
	end)
	return true
end
S.trySkip = trySkip
table.insert(S.conns, State:GetAttributeChangedSignal("Phase"):Connect(function()
	local phase = st("Phase", "")
	if phase == "Loading" or phase == "Station" then S.kisaGateDone = false end
	if phase == "Station" or phase == "Terminal" then
		S.kakuKeyDone = false
		S.kakuUnlocked = false
		S.revealedBells = nil
	end
end))
for _, attr in ipairs({ "Phase", "SceneId", "SceneStart" }) do
	table.insert(S.conns, State:GetAttributeChangedSignal(attr):Connect(function()
		trySkip()
	end))
end

S.freezeUntil = 0
S.hideUntil = 0
table.insert(S.conns, Event.OnClientEvent:Connect(function(key, ...)
	local args = { ... }
	if key == "HachishakuVoice" and type(args[1]) == "number" then
		S.freezeUntil = math.max(S.freezeUntil, args[1] + num(args[2]) + num(args[3]))
	elseif key == "KisaragiFreeze" and type(args[1]) == "number" then
		S.freezeUntil = math.max(S.freezeUntil, args[1] + num(args[2]) + num(args[3]))
	elseif key == "KakurenboCall" and type(args[1]) == "number" then
		S.hideUntil = args[1] + num(args[2], 7) + num(args[3], 5)
	elseif key == "KakurenboSpotted" and type(args[1]) == "number" then
		S.hideUntil = math.max(S.hideUntil, args[1] + 5)
	elseif key == "KisaragiCall" and type(args[1]) == "number" then
		S.hideUntil = args[1] + num(args[2], 6) + 7
	elseif key == "KisaragiSeek" then
		S.hideUntil = math.max(S.hideUntil, now() + 7)
	elseif key == "KisaragiVanish" or key == "KakurenboDone" then
		S.hideUntil = 0
	elseif key == "KisaragiStart" and type(args[3]) == "number" then
		S.kisaragiGoAt = args[3]
	elseif key == "KakurenboKey" then
		if args[1] == "Back" and not S.kakuUnlocked then S.kakuKeyDone = false
		elseif args[1] == "Taken" and args[2] == LP.UserId then S.kakuKeyDone = true end
	elseif key == "KakurenboUnlock" then
		S.kakuKeyDone = true
		S.kakuUnlocked = true
	elseif key == "LobbyUnavailable" then
		S.replayAt = os.clock() - 7
	elseif key == "KunekuneDrained" and type(args[1]) == "table" then
		S.revealedBells = {}
		for _, v in ipairs(args[1]) do
			if typeof(v) == "Vector3" then table.insert(S.revealedBells, v) end
		end
	elseif key == "KisaragiRespawn" and args[2] then
		task.spawn(function() task.wait(0.6); if alive() then report("KisaragiReady") end end)
	end
end))

local function char()
	local c = LP.Character
	if not c then return nil, nil, nil end
	return c, c:FindFirstChild("HumanoidRootPart"), c:FindFirstChildOfClass("Humanoid")
end
local function hrpPos()
	local _, r = char()
	return r and r.Position or Vector3.zero
end
local function teleport(pos, facePos)
	if now() < S.freezeUntil then return false end
	local _, r, h = char()
	if not r then return false end
	local look = facePos or (pos + Vector3.new(0, 0, -1))
	if (Vector3.new(look.X, pos.Y, look.Z) - pos).Magnitude < 0.1 then look = pos + Vector3.new(0, 0, -1) end
	r.CFrame = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	if h then h:ChangeState(Enum.HumanoidStateType.Running) end
	return true
end
local function posOf(inst)
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Attachment") then return inst.WorldPosition end
	if inst:IsA("BillboardGui") and inst.Adornee then return posOf(inst.Adornee) end
	if inst:IsA("Model") then
		local ok, cf = pcall(function() return inst:GetPivot() end)
		if ok then return cf.Position end
	end
	local p = inst:FindFirstChildWhichIsA("BasePart", true)
	return p and p.Position or nil
end
local function station() return workspace:FindFirstChild("Station") end

local function objectiveNow() local v = st("ObjectiveNow", 0) return type(v) == "number" and v or 0 end
local function waitObjective(before, maxWait)
	local tEnd = os.clock() + maxWait
	while os.clock() < tEnd do
		if not alive() then return false end
		if objectiveNow() > before then return true end
		task.wait(0.05)
	end
	return objectiveNow() > before
end

local function promptScore(p)
	if not p.Enabled then return nil end
	local textKey = tostring(p:GetAttribute("TextKey") or "")
	local act = p.ActionText or ""
	local anc, objAttr, litAttr, pulledAttr = p.Parent, false, nil, nil
	for _ = 1, 8 do
		if not anc then break end
		if anc:GetAttribute("Objective") == true then objAttr = true end
		if litAttr == nil and anc:GetAttribute("Lit") ~= nil then litAttr = anc:GetAttribute("Lit") end
		if pulledAttr == nil and anc:GetAttribute("Pulled") ~= nil then pulledAttr = anc:GetAttribute("Pulled") end
		anc = anc.Parent
	end
	if litAttr == true or pulledAttr == true then return nil end
	local hay = (textKey .. " " .. act):lower()
	if hay:find("radio") or hay:find("shutter") or hay:find("play") or hay:find("open") then return nil end
	if hay:find("hide") or hay:find("sleep") or hay:find("look") then return nil end
	if objAttr then return 10 end
	if hay:find("light") or hay:find("pull") or hay:find("answer") or hay:find("unlock") then return 20 end
	if hay:find("pump") then return 60 end
	return 50
end

local function collectPrompts()
	local out = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			local sc = promptScore(d)
			if sc then table.insert(out, { p = d, score = sc, pos = posOf(d.Parent) }) end
		end
	end
	table.sort(out, function(a, b)
		if a.score ~= b.score then return a.score < b.score end
		local pa = hrpPos()
		return (a.pos and (a.pos - pa).Magnitude or 1e9) < (b.pos and (b.pos - pa).Magnitude or 1e9)
	end)
	return out
end

local function firePrompt(p)
	if fireproximityprompt then
		local ok = pcall(fireproximityprompt, p)
		return ok
	end
	return false
end

local function holdPrompt(p)
	local ok = pcall(function() p:InputHoldBegin() end)
	if not ok then return false end
	local tEnd = os.clock() + (p.HoldDuration or 0) + 0.25
	while os.clock() < tEnd do
		if not alive() or now() < S.freezeUntil then break end
		task.wait(0.05)
	end
	pcall(function() p:InputHoldEnd() end)
	return true
end

local function doPromptStep(maxScore)
	local prompts = collectPrompts()
	if #prompts == 0 then return false end
	local before = objectiveNow()
	for _, item in ipairs(prompts) do
		if maxScore and item.score > maxScore then continue end
		local p = item.p
		local tried = S.tried[p]
		if tried and tried.obj == before and os.clock() - tried.at < 4 then continue end
		local dist0 = item.pos and (item.pos - hrpPos()).Magnitude or 999
		local isPump = p:GetAttribute("KunekunePump") == true or p:GetAttribute("TextKey") == "KunekunePump"
		local sidA = st("StationId", "")
		if isPump then setAct("pumping canal " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("answer") then setAct("answering phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("light") then setAct("lighting " .. sidA .. " " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("pull") then setAct("pulling lever " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("unlock") then setAct("unlocking door")
		else setAct("clearing " .. sidA .. " " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-"))) end
		if not isPump and dist0 <= 19 and not (tried and tried.obj == before and tried.instant) then
			S.tried[p] = { at = os.clock(), obj = before, instant = true }
			if now() < S.freezeUntil then return true end
			if firePrompt(p) then
				if waitObjective(before, 0.4) then return true end
			end
		end
		if not alive() then return true end
		if item.pos then
			S.tried[p] = { at = os.clock(), obj = before, instant = true }
			local dest = item.pos + Vector3.new(0, 3, 0)
			local dir = hrpPos() - item.pos
			dir = Vector3.new(dir.X, 0, dir.Z)
			if dir.Magnitude > 0.5 then dest = item.pos + dir.Unit * 3 + Vector3.new(0, 2.5, 0) end
			if now() < S.freezeUntil then return true end
			local lookTarget = item.pos
			if isPump then
				local pp0 = p.Parent and p.Parent.Parent
				local lookAt = pp0 and pp0:GetAttribute("LookAt")
				if typeof(lookAt) == "Vector3" then
					lookTarget = lookAt
					local dir0 = Vector3.new(lookAt.X - item.pos.X, 0, lookAt.Z - item.pos.Z)
					if dir0.Magnitude > 0.5 then dest = item.pos - dir0.Unit * 3 + Vector3.new(0, 2.5, 0) end
					S.pumpLookAt = lookAt
					S.pumpHolding = true
				end
			end
			teleport(dest, lookTarget)
			if isPump then
				local _, hrp0 = char()
				if hrp0 and S.pumpLookAt then
					hrp0.CFrame = CFrame.lookAt(dest, S.pumpLookAt)
					hrp0.Anchored = false
					hrp0.AssemblyLinearVelocity = Vector3.zero
				end
			end
			task.wait(0.4)
			if not alive() then S.pumpHolding = false return true end
			if isPump then
				local cam0 = workspace.CurrentCamera
				if cam0 and S.pumpLookAt then
					cam0.CFrame = CFrame.lookAt(cam0.CFrame.Position, S.pumpLookAt)
				end
			end
			if isPump then
				local pumpPoint = p.Parent and p.Parent.Parent
				S.pumpHolding = true
				local vim = game:GetService("VirtualInputManager")
				local key = p.KeyboardKeyCode
				if key == Enum.KeyCode.Unknown then key = Enum.KeyCode.E end
				local okVim = pcall(function() vim:SendKeyEvent(true, key, false, game) end)
				if not okVim then pcall(function() p:InputHoldBegin() end) end
				local tEnd = os.clock() + (p.HoldDuration or 6) + 1
				local lives0 = LP:GetAttribute("Lives")
				local pumpTicks = 0
				while alive() and os.clock() < tEnd and objectiveNow() <= before and LP:GetAttribute("Out") ~= true
					and LP:GetAttribute("Lives") == lives0 and (hrpPos() - item.pos).Magnitude <= 14 do
					task.wait(0.25)
					local cam1 = workspace.CurrentCamera
					pumpTicks += 1
					local _, hrp1 = char()
					if hrp1 and S.pumpLookAt then
						hrp1.CFrame = CFrame.lookAt(hrp1.Position, Vector3.new(S.pumpLookAt.X, hrp1.Position.Y, S.pumpLookAt.Z))
					end
					if cam1 and S.pumpLookAt then
						cam1.CFrame = CFrame.lookAt(Vector3.new(0, 7, 42), S.pumpLookAt)
					end
					if pumpTicks >= 6 and (not pumpPoint or (pumpPoint:GetAttribute("Pumping") or 0) == 0) then break end
				end
				if okVim then pcall(function() vim:SendKeyEvent(false, key, false, game) end) end
				pcall(function() p:InputHoldEnd() end)
				local _, hrp1 = char()
				if hrp1 then hrp1.Anchored = false end
				S.pumpHolding = false
				waitObjective(before, 1)
			elseif now() < S.freezeUntil then
				return true
			elseif firePrompt(p) then
				if not waitObjective(before, 0.7) and alive() then
					firePrompt(p)
					waitObjective(before, math.max(0.5, (p.HoldDuration or 0) + 0.3))
				end
			else
				holdPrompt(p)
			end
			return true
		end
	end
	return false
end

local function doMarkerStep()
	local goal = num(st("ObjectiveGoal", 0))
	if goal > 0 and objectiveNow() >= goal then return false end
	local before = objectiveNow()
	if S.revealedBells and #S.revealedBells > 0 then
		setAct("collecting canal bell " .. before .. "/" .. goal)
		local pos = table.remove(S.revealedBells, 1)
		if not teleport(pos + Vector3.new(0, 2.5, 0), pos) then table.insert(S.revealedBells, 1, pos) return true end
		if not waitObjective(before, 0.6) and alive() then
			teleport(pos + Vector3.new(0, 1.2, 0), pos)
			waitObjective(before, 0.5)
		end
		return true
	end
	local best, bestD = nil, 1e9
	for _, m in ipairs(CollectionService:GetTagged("ObjectiveMarker")) do
		local full = m:GetFullName()
		if full:find("Radio") or full:find("Shutter") or full:find("Futon") or full:find("PumpPoint") or full:find("HideZone") or full:find("HideCloset") or full:find("%.Key%.") or full:find("KeyRoot") then continue end
		local p = posOf(m.Parent)
		if p then
			local d = (p - hrpPos()).Magnitude
			if d > 0.5 and d < bestD then best, bestD = p, d end
		end
	end
	if best then
		setAct(st("StationId", "") == "Kunekune" and ("collecting bell " .. before .. "/" .. goal) or ("collecting objective " .. before .. "/" .. goal))
		teleport(best + Vector3.new(0, 2.5, 0), best)
		if not waitObjective(before, 0.3) and alive() then
			teleport(best + Vector3.new(0, 1.2, 0), best)
			waitObjective(before, 0.8)
		end
		return true
	end
	return false
end

local function findChildPath(...)
	local cur = workspace
	for _, name in ipairs({ ... }) do
		if not cur then return nil end
		cur = cur:FindFirstChild(name)
	end
	return cur
end

S.kuchisakeBasketAt = 0

local function dangerStep(stationId)
	local t = now()
	if t < S.freezeUntil then
		local _, r = char()
		if r then r.AssemblyLinearVelocity = Vector3.zero end
		setAct("freezing - do not move")
		return "freeze " .. string.format("%.1f", S.freezeUntil - t)
	end
	if t < S.hideUntil and (stationId == "Kakurenbo" or stationId == "Kisaragi") then
		local zones = CollectionService:GetTagged("HideZone")
		local stn = station()
		if stationId == "Kisaragi" and stn then
			for i = 1, 5 do
				local z = stn:FindFirstChild("HideZone" .. i)
				if z then table.insert(zones, z) end
			end
		end
		local best, bestD = nil, 1e9
		for _, z in ipairs(zones) do
			local p = posOf(z)
			if p and (p - hrpPos()).Magnitude < bestD then best, bestD = p, (p - hrpPos()).Magnitude end
		end
		if best and Vector3.new(best.X-hrpPos().X,0,best.Z-hrpPos().Z).Magnitude > 2.5 then
			teleport(best + Vector3.new(0, 2.5, 0))
		end
		setAct("hiding")
		return "hide " .. string.format("%.1f", S.hideUntil - t)
	end
	if stationId == "Rokurokubi" then
		local stn = station()
		local visit = stn and stn:GetAttribute("Visit")
		if type(visit) == "string" then
			local f = string.split(visit, "|")
			local serial, lightsOut, check, leave = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
			local pattern, guests = f[6], tonumber(f[8]) or 0
			if serial and lightsOut and leave and t >= (check or lightsOut) - 1.5 and t < leave and LP:GetAttribute("InnVisit") == serial then
				if LP:GetAttribute("InnAsleep") ~= true and (S.innSleepAt == nil or os.clock() - S.innSleepAt > 1.2) then
					S.innSleepAt = os.clock()
					local xs = { 53.57, 58.81, 73.57, 78.81, 93.57, 98.81, 113.57, 118.81 }
					local bed = nil
					for i = 1, 16 do
						if bit32.band(guests, bit32.lshift(1, i - 1)) == 0 then bed = i; break end
					end
					bed = bed or 1
					local bx = xs[((bed - 1) % 8) + 1]
					local bz = bed <= 8 and -18.5 or 18.5
					teleport(Vector3.new(bx, 7, bz))
					task.wait(0.3)
					if alive() then report("InnSleep", stn:GetAttribute("RunAt"), LP:GetAttribute("InnVisit")) end
				end
				if (pattern == "TurnBack" or pattern == "Bedside") and check and LP:GetAttribute("InnAsleep") == true and LP:GetAttribute("InnEyesClosed") ~= serial then
					local q = check + (pattern == "TurnBack" and 2.26 or 1.31)
					if t >= q and t < leave and alive() and (S.innShutAt == nil or os.clock() - S.innShutAt > 0.8) then
						S.innShutAt = os.clock()
						report("InnShut", stn:GetAttribute("RunAt"), LP:GetAttribute("InnVisit"))
					end
				end
				setAct("sleeping - inn visit " .. tostring(pattern))
				return "inn visit " .. tostring(pattern)
			end
		end
	end
	if stationId == "Yukionna" then
		local stn = station()
		local roots = stn and stn:FindFirstChild("Yukionnas")
		local inhaling = false
		if roots then
			for _, r in ipairs(roots:GetChildren()) do
				if r:GetAttribute("State") == "Inhale" or r:GetAttribute("State") == "Blow" then inhaling = true end
			end
		end
		local lit = LP:GetAttribute("YukionnaLit")
		if inhaling or lit == false then
			local fires = stn and stn:FindFirstChild("Fires")
			local best, bestD = nil, 1e9
			if fires then
				for _, f in ipairs(fires:GetChildren()) do
					if f:GetAttribute("Lit") == true then
						local p = posOf(f:FindFirstChild("Core", true) or f)
						local score = p and (p - hrpPos()).Magnitude + (f:GetAttribute("Kind") == "Stove" and 1000 or 0) or 1e9
						if p and score < bestD then best, bestD = p, score end
					end
				end
			end
			if best and (best - hrpPos()).Magnitude > 5 then
				teleport(best + Vector3.new(0, 2.5, 0), best)
				task.wait(0.4)
			end
			if best and (inhaling or lit == false) then setAct("sheltering at fire") return "yuki shelter/relight" end
		end
	end
	if stationId == "Kuchisake" then
		local stn = station()
		if stn then
			for _, d in ipairs(stn:GetDescendants()) do
				if d.Name:find("KuchisakeRoot") and (d:GetAttribute("State") == "Ask" or d:GetAttribute("State") == "Approach") and d:GetAttribute("TargetId") == LP.UserId then
					local candy = num(LP:GetAttribute("KuchisakeCandy"))
					local askKey = tostring(d:GetAttribute("State")) .. "|" .. tostring(d:GetAttribute("StateStart"))
					if candy > 0 and alive() and (S.kuchiAskKey ~= askKey or os.clock() - (S.kuchiGiveAt or 0) > 0.8) then
						S.kuchiAskKey = askKey
						S.kuchiGiveAt = os.clock()
						report("KuchisakeGive")
					end
					if candy > 0 then task.wait(0.6) setAct("giving candy") return "kuchi ask" end
				end
			end
		end
	end
	if stationId == "Mary" then
		local haunt = LP:GetAttribute("MaryHaunt")
		local stn = station()
		local mary = stn and stn:FindFirstChild("Mary")
		local escapeAt = mary and mary:GetAttribute("EscapeAt")
		if type(haunt) == "number" and haunt > 0 and type(escapeAt) == "number" and t >= escapeAt then
			local p = hrpPos()
			if p.X > 158.5 then
				teleport(Vector3.new(155, p.Y, 0), Vector3.new(190, p.Y, 0))
				setAct("escaping house")
				return "mary escape"
			end
		end
	end
	if stationId == "Teketeke" then
		local stn = station()
		if stn then
			for _, d in ipairs(stn:GetChildren()) do
				if d.Name:find("TeketekeRoot") and d:GetAttribute("Target") == LP.UserId then
					local p = posOf(d)
					if p and (p - hrpPos()).Magnitude > 0.5 and (p - hrpPos()).Magnitude < 14 then
						local away = hrpPos() + (hrpPos() - p).Unit * 30
						teleport(Vector3.new(away.X, hrpPos().Y, away.Z), p)
						task.wait(0.3)
						setAct("fleeing Teketeke")
						return "teke flee"
					end
				end
			end
		end
	end
	return nil
end

local function specialStep(stationId)
	local stn = station()
	if stationId == "Kuchisake" then
		local enabledObj = 0
		for _, it in ipairs(collectPrompts()) do if it.score <= 20 then enabledObj += 1 end end
		if enabledObj == 0 and num(LP:GetAttribute("KuchisakeCandy")) >= 1 then
			local shutters = findChildPath("Station", "Shutters")
			if shutters then
				for _, sh in ipairs(shutters:GetChildren()) do
					if sh:GetAttribute("Open") ~= true then
						local prompt = sh:FindFirstChildWhichIsA("ProximityPrompt", true)
						local sp = posOf(prompt and prompt.Parent)
						if prompt and sp then
							setAct("opening shutter")
							teleport(sp + Vector3.new(0, 2.5, 0), sp)
							task.wait(0.3)
							if not alive() then return true end
							if firePrompt(prompt) then
								local tEnd = os.clock() + (prompt.HoldDuration or 3) + 1
								while alive() and os.clock() < tEnd and sh:GetAttribute("Open") ~= true do
									local stn2 = station()
									if stn2 then
										for _, d in ipairs(stn2:GetDescendants()) do
											if d.Name:find("KuchisakeRoot") and d:GetAttribute("State") == "Ask" and d:GetAttribute("TargetId") == LP.UserId then
												local askKey = tostring(d:GetAttribute("State")) .. "|" .. tostring(d:GetAttribute("StateStart"))
												if num(LP:GetAttribute("KuchisakeCandy")) > 0 and alive() and (S.kuchiAskKey ~= askKey or os.clock() - (S.kuchiGiveAt or 0) > 0.8) then
													S.kuchiAskKey = askKey
													S.kuchiGiveAt = os.clock()
													report("KuchisakeGive")
												end
											end
										end
									end
									task.wait(0.1)
								end
							else holdPrompt(prompt) end
							return true
						end
					end
				end
			end
		end
		local candy = num(LP:GetAttribute("KuchisakeCandy"))
		if candy < 1 and os.clock() - S.kuchisakeBasketAt > 6 then
			local ground0 = LP:GetAttribute("KuchisakeGround")
			if LP:GetAttribute("KuchisakeBasketTaken") == true and type(ground0) == "string" and ground0 ~= "" then
				local first0 = string.split(ground0, "|")[1]
				local coords0 = first0 and string.split(string.split(first0, "@")[2] or "", ",")
				if coords0 and #coords0 == 3 then
					S.kuchisakeBasketAt = os.clock()
					setAct("getting candy")
					local gx, gy, gz = tonumber(coords0[1]), tonumber(coords0[2]), tonumber(coords0[3])
					if gx and gy and gz then teleport(Vector3.new(gx, gy + 2.5, gz)) end
					task.wait(0.6)
					return true
				end
			end
			local basket = findChildPath("Station", "Baskets", "Basket")
			local p = posOf(basket)
			if p then
				S.kuchisakeBasketAt = os.clock()
				setAct("getting candy")
				teleport(p + Vector3.new(0, 2.5, 0), p)
				task.wait(0.6)
				return true
			end
			local ground = LP:GetAttribute("KuchisakeGround")
			if type(ground) == "string" and ground ~= "" then
				local first = string.split(ground, "|")[1]
				local coords = first and string.split(string.split(first, "@")[2] or "", ",")
				if coords and #coords == 3 then
					S.kuchisakeBasketAt = os.clock()
					setAct("getting candy")
					local gx, gy, gz = tonumber(coords[1]), tonumber(coords[2]), tonumber(coords[3])
					if gx and gy and gz then teleport(Vector3.new(gx, gy + 2.5, gz)) end
					task.wait(0.6)
					return true
				end
			end
		end
	elseif stationId == "Mary" then
		local phones = stn and stn:FindFirstChild("Phones")
		if not phones or #phones:GetChildren() == 0 then return false end
		local anyRinging = false
		do
			for _, ph in ipairs(phones:GetChildren()) do
				if ph:GetAttribute("Ringing") == true then anyRinging = true break end
			end
		end
		if not anyRinging then
			local mary = stn and stn:FindFirstChild("Mary")
			local haunt = LP:GetAttribute("MaryHaunt")
			if type(haunt) == "number" and haunt > 0 then
				setAct("waiting phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
				task.wait(0.3)
				return true
			end
			if hrpPos().X < 160 then
				setAct("entering house")
				local doorway = mary and mary:GetAttribute("Doorway")
				local dest = typeof(doorway) == "CFrame" and (doorway.Position + Vector3.new(2, 2.3, 0)) or Vector3.new(166, 6.5, 0)
				teleport(dest, dest + Vector3.new(10, 0, 0))
				task.wait(0.5)
				return true
			end
			setAct("waiting phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
			task.wait(0.3)
			return true
		end
		if phones then
			for _, ph in ipairs(phones:GetChildren()) do
				if ph:GetAttribute("Ringing") == true then
					setAct("answering phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
					local p = posOf(ph:FindFirstChild("Body") or ph)
					if p and (p - hrpPos()).Magnitude > 4 then
						teleport(p + Vector3.new(0, 2.5, 0), p)
					end
					task.wait(0.3)
					if not alive() then return true end
					local prompt = ph:FindFirstChildWhichIsA("ProximityPrompt", true)
					if prompt then
						if firePrompt(prompt) then task.wait(math.max(0.45, (prompt.HoldDuration or 0) + 0.2)) else holdPrompt(prompt) end
					end
					return true
				end
			end
		end
	elseif stationId == "Rokurokubi" and stn then
		local count = num(stn:GetAttribute("LanternCount"), 14)
		local dark = num(stn:GetAttribute("DarkLanterns"))
		for i = 1, count do
			if bit32.band(dark, bit32.lshift(1, i - 1)) == 0 then
				local lamp = stn:FindFirstChild("Lantern" .. i, true)
				local p = posOf(lamp)
				if p then
					setAct("dousing lantern " .. i .. " " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
					if (Vector3.new(p.X, 0, p.Z) - Vector3.new(hrpPos().X, 0, hrpPos().Z)).Magnitude > 3 then
						teleport(Vector3.new(p.X, p.Y + 2.5, p.Z), p)
					end
					task.wait(0.6)
					return true
				end
			end
		end
	elseif stationId == "Kagome" then
		local raw = LP:GetAttribute("KagomeTurn")
		if type(raw) == "string" then
			local ok, turn = pcall(function() return HttpService:JSONDecode(raw) end)
			if ok and type(turn) == "table" and type(turn.Mask) == "number" and turn.Mask > 0 and not turn.Result and (type(turn.Open) ~= "number" or now() >= turn.Open) and (type(turn.Deadline) ~= "number" or now() <= turn.Deadline) and (S.kagomeAt == nil or os.clock() - S.kagomeAt > 1.2) then
				S.kagomeAt = os.clock()
				setAct("picking mask")
				if alive() then report("KagomePick", turn.Epoch, turn.Id, turn.Mask) end
				task.wait(0.5)
				return true
			end
		end
	elseif stationId == "Kakurenbo" and stn then
		local key = stn:FindFirstChild("KeyRoot", true) or stn:FindFirstChild("Key", true)
		local holder = key and key:GetAttribute("Holder")
		local p = posOf(key)
		if p and not S.kakuKeyDone and not S.kakuUnlocked and (holder == 0 or holder == nil) and (p - hrpPos()).Magnitude > 4 then
			local prompts = collectPrompts()
			local hasSalt = false
			for _, it in ipairs(prompts) do if it.score <= 50 then hasSalt = true end end
			if not hasSalt then
				setAct("getting key")
				teleport(p + Vector3.new(0, 2.5, 0), p)
				task.wait(0.6)
				return true
			end
		end
	end
	return false
end

local KISA_PATH = {
	Vector3.new(24, 7, -56), Vector3.new(56.6, -1, -56), Vector3.new(120, -1, -56),
	Vector3.new(158.6, -1, -20), Vector3.new(158.6, -1, 60), Vector3.new(120, -1, 84),
	Vector3.new(82.6, -1, 110),
	Vector3.new(82.6, -1, 160), Vector3.new(140, -1, 160), Vector3.new(174.6, -1, 130),
	Vector3.new(174.6, -1, 84), Vector3.new(250, -1, 84), Vector3.new(340, -1, 84),
}
local function kisaragiStep()
	if not S.kisaGateDone then
		S.kisaGateDone = true
		setAct("running to exit")
		teleport(Vector3.new(339.2, 0, 84), Vector3.new(350, 0, 84))
		task.wait(1.2)
		if alive() and objectiveNow() == 0 and st("Phase", "") == "Terminal" then
			teleport(KISA_PATH[1], KISA_PATH[1] + Vector3.new(1, 0, 0))
			task.wait(0.4)
		end
		return true
	end
	if S.kisaragiGoAt and now() < S.kisaragiGoAt then setAct("waiting start") task.wait(0.3); return true end
	local p = hrpPos()
	if p.X > 60 and p.X < 105 and p.Z > 95 and p.Z < 155 then
		local stn = station()
		local levers = stn and stn:FindFirstChild("Levers")
		local remaining = 0
		if levers then
			for _, lv in ipairs(levers:GetChildren()) do
				if lv:GetAttribute("Pulled") ~= true then remaining += 1 end
			end
		end
		if remaining > 0 and not (stn and type(stn:GetAttribute("LeverExitAt")) == "number" and stn:GetAttribute("LeverExitAt") > 0) then setAct("pulling lever") if doPromptStep(50) then task.wait(0.3); return true end end
	end
	local bestI, bestD = 1, 1e9
	for i, wp in ipairs(KISA_PATH) do
		local d = (wp - p).Magnitude
		if d < bestD then bestD, bestI = d, i end
	end
	local target = KISA_PATH[math.min(bestI + 1, #KISA_PATH)]
	if (target - p).Magnitude < 6 then target = KISA_PATH[math.min(bestI + 2, #KISA_PATH)] end
	setAct("running to exit")
	teleport(target, target + Vector3.new(1, 0, 0))
	task.wait(0.35)
	return true
end

RunService:BindToRenderStep("SAKIZU_GHOST_CAM", Enum.RenderPriority.Last.Value - 1, function()
	if env.SAKIZU_GHOST ~= S or not S.auto then return end
	local phase = st("Phase", "")
	if phase ~= "Station" and phase ~= "Terminal" then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local stationId = st("StationId", "")
	if cam.CameraType == Enum.CameraType.Scriptable and stationId ~= "Kunekune" and stationId ~= "Mary" and stationId ~= "Teketeke" and stationId ~= "Statue" then return end
	if stationId == "Kunekune" and S.pumpHolding and S.pumpLookAt then
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 42), S.pumpLookAt)
	elseif stationId == "Kunekune" and not S.pumpHolding then
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 0), Vector3.new(0.01, -3, 0))
	elseif stationId == "Statue" then
		local sum, cnt = Vector3.zero, 0
		for _, root in ipairs(CollectionService:GetTagged("StatueRoot")) do
			local rp = posOf(root)
			if rp then sum += rp; cnt += 1 end
		end
		if cnt > 0 then local c = sum / cnt; cam.CFrame = CFrame.lookAt(c + Vector3.new(-40, 30, 0), c + Vector3.new(0, 4, 0)) end
	elseif stationId == "Mary" or stationId == "Teketeke" then
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 0), Vector3.new(0.01, -3, 0))
	elseif stationId == "Kisaragi" then
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.1 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + flat.Unit * 10 + Vector3.new(0, -7, 0))
		end
	end
end)

task.spawn(function()
	do
		local function cleanHud(root)
			if not root then return end
			for _, ch in ipairs(root:GetChildren()) do
				if ch.Name == "SAKIZU_CROSS" or ch.Name == "SAKIZU_PROGRESS" then pcall(function() ch:Destroy() end) end
			end
		end
		if gethui then pcall(function() cleanHud(gethui()) end) end
		cleanHud(LP:FindFirstChild("PlayerGui"))
		local cg = Instance.new("ScreenGui"); cg.Name = "SAKIZU_PROGRESS"; cg.ResetOnSpawn = false; cg.IgnoreGuiInset = true
		local parent = nil
		while envAlive() and not parent do
			if gethui then local ok, h = pcall(gethui); if ok then parent = h end end
			parent = parent or LP:WaitForChild("PlayerGui", 10)
		end
		if not envAlive() then cg:Destroy() return end
		cg.Parent = parent
		local t = Instance.new("TextLabel", cg); t.Size = UDim2.fromOffset(420,22); t.Position = UDim2.new(0.5,-210,0.5,-11)
		t.BackgroundTransparency = 1; t.TextColor3 = Color3.fromRGB(0,255,140); t.Font = Enum.Font.Code; t.TextSize = 14
		t.TextStrokeTransparency = 0; t.Text = "..."; t.TextTruncate = Enum.TextTruncate.AtEnd; cg.DisplayOrder = 999
		cg.Enabled = not S.hideInfo
		S.crossGui = cg; S.crossState = t
	end
	local function lobbyStep()
		local zones = { [5] = -52, [6] = -32 }
		while env.SAKIZU_GHOST == S do
			task.wait(0.25)
			S.centerPrefix = ""
			if not S.solo then
				local mineOff = LP:GetAttribute("LobbyPortal")
				if mineOff == 0 or mineOff == nil then S.leftPortal = nil end
				if type(mineOff) == "number" and mineOff >= 5 and mineOff <= 6 and S.leftPortal ~= mineOff then
					S.leftPortal = mineOff
					report("LeaveParty", mineOff)
				end
				setAct("solo run off") task.wait(0.5) continue
			end
			local mine = LP:GetAttribute("LobbyPortal")
			if type(mine) ~= "number" then mine = 0 end
			if mine >= 5 and mine <= 6 then
				local phase = st("Portal" .. mine .. "Phase", "Idle")
				local host = st("Portal" .. mine .. "Host", 0)
				if phase == "Counting" and host == LP.UserId then
					local startAt = st("Portal" .. mine .. "Start", 0)
					local hurryAt = (type(startAt) == "number" and startAt > 0) and startAt + 1.6 or now() + 1.6
					setAct("lobby queue hard solo - hurry soon")
					while env.SAKIZU_GHOST == S and S.solo and now() < hurryAt and st("Portal" .. mine .. "Phase", "") == "Counting" do task.wait(0.1) end
					if env.SAKIZU_GHOST == S and S.solo and S.hurriedPortal ~= mine and st("Portal" .. mine .. "Phase", "") == "Counting" and st("Portal" .. mine .. "Host", 0) == LP.UserId and num(st("Portal" .. mine .. "Deadline", 0)) - now() > 5.5 and num(st("Portal" .. mine .. "Deadline", 0)) - now() <= 18.5 then
						S.hurriedPortal = mine
						setAct("lobby queue - hurry")
						report("HurryParty", mine)
					end
					if env.SAKIZU_GHOST ~= S or not S.solo then continue end
					setAct("lobby queue - departing")
					task.wait(1)
					continue
				elseif phase == "Closing" or phase == "Departing" then
					setAct("lobby queue - departing")
					task.wait(0.5)
					continue
				elseif S.lobbyChooseAt and os.clock() - S.lobbyChooseAt < 3 then
					setAct("lobby queue - choosing hard solo")
					task.wait(0.5)
					continue
				end
			end
			if mine == 0 then S.hurriedPortal = nil S.leftPortal = nil end
			if mine >= 5 and mine <= 6 and not (num(st("Portal" .. mine .. "Size", 0)) == 0 and num(st("Portal" .. mine .. "Count", 0)) <= 1 and st("Portal" .. mine .. "Friends", false) ~= true) then
				if S.leftPortal ~= mine then S.leftPortal = mine report("LeaveParty", mine) end
				setAct("lobby queue - leaving portal")
				task.wait(1)
				continue
			end
			local pick = nil
			if mine >= 5 and mine <= 6 and num(st("Portal" .. mine .. "Size", 0)) == 0 and num(st("Portal" .. mine .. "Count", 0)) <= 1 and st("Portal" .. mine .. "Friends", false) ~= true then
				pick = mine
			else
				for p = 5, 6 do
					local phase = st("Portal" .. p .. "Phase", "Idle")
					local count = num(st("Portal" .. p .. "Count", 0))
					if (phase == "Idle" or phase == nil or phase == "") and count == 0 and num(st("Portal" .. p .. "Size", 0)) == 0 and st("Portal" .. p .. "Friends", false) ~= true and st("Portal" .. p .. "Doors", true) ~= false then
						pick = p
						break
					end
				end
			end
			if not pick then
				setAct("lobby queue - waiting empty hard portal")
				task.wait(1)
				continue
			end
			setAct("lobby queue - entering hard portal " .. pick)
			teleport(Vector3.new(0, 7, zones[pick]))
			local tEnd = os.clock() + 3
			while os.clock() < tEnd and LP:GetAttribute("LobbyPortal") ~= pick do task.wait(0.1) end
			if env.SAKIZU_GHOST == S and S.solo and LP:GetAttribute("LobbyPortal") == pick then
				setAct("lobby queue - choosing hard solo")
				S.lobbyChooseAt = os.clock()
				report("ChooseParty", pick, 1, false)
				task.wait(0.5)
			else
				setAct("lobby queue - portal not registered")
				task.wait(0.5)
			end
		end
	end
	if game.PlaceId == 96604532794496 then
		setAct("lobby queue - starting")
		lobbyStep()
		return
	end
	while env.SAKIZU_GHOST == S do
		task.wait(0.12)
		local phase = st("Phase", "")
		local stationId = st("StationId", "")
		S.centerPrefix = stationId ~= "" and string.format("%s %s/%s  ", stationId, tostring(st("ObjectiveNow", "-")), tostring(st("ObjectiveGoal", "-"))) or ""
		if S.stateLabel then S.stateLabel.Text = "State: " .. (S.act or "") end
		if S.crossState then S.crossState.Text = S.centerPrefix .. (S.act or "") end
		if not S.auto and not S.solo then setAct("auto off") continue end
		if (phase == "Loading" or phase == "Opening") and st("AllOut", false) ~= true then S.replaySent = false end
		if phase == "Result" or st("AllOut", false) == true then
			if not S.solo then
				setAct("solo run off")
			elseif not S.replaySent or os.clock() - (S.replayAt or 0) > 10 then
				S.replaySent = true
				S.replayAt = os.clock()
				setAct("replay - returning lobby")
				report("GoLobby")
			else
				setAct("replay - waiting lobby")
			end
			task.wait(1)
			continue
		end
		if not S.auto then setAct("auto off") continue end
		if LP:GetAttribute("Out") == true then
			setAct("out - waiting revive")
			task.wait(1)
			continue
		end
		if phase == "Scene" or phase == "Opening" or phase == "Ending" then
			if not S.trySkip() then setAct("waiting scene " .. tostring(st("SceneId", ""))) end
			task.wait(0.12)
			continue
		end
		if phase == "Ride" or phase == "Loading" then
			setAct("riding to " .. tostring(st("NextStationId", "next station")))
			local p = hrpPos()
			if math.abs(p.X) > 5 or math.abs(p.Z) > 62 or p.Y < 3 or p.Y > 14 then
				setAct("returning train")
				teleport(Vector3.new(0, 7, 0))
			end
			task.wait(0.5)
			continue
		end
		if phase == "Cleared" or phase == "Departing" then
			setAct("cleared " .. stationId .. " - returning train")
			local p = hrpPos()
			if math.abs(p.X) > 5 or math.abs(p.Z) > 62 then
				teleport(Vector3.new(0, 7, 0))
			end
			task.wait(0.5)
			continue
		end
		if phase ~= "Station" and phase ~= "Terminal" then
			setAct("waiting phase " .. tostring(phase))
			task.wait(0.5)
			continue
		end
		local danger = dangerStep(stationId)
		if danger then
			task.wait(0.15)
			continue
		end
		if stationId == "Kisaragi" then
			kisaragiStep()
			continue
		end
		local goalNow = num(st("ObjectiveGoal", 0))
		if goalNow > 0 and objectiveNow() >= goalNow then
			setAct("objective complete - waiting clear")
			task.wait(0.5)
			continue
		end
		setAct("clearing " .. stationId .. " " .. objectiveNow() .. "/" .. goalNow)
		if specialStep(stationId) then continue end
		if doPromptStep(50) then continue end
		if doMarkerStep() then continue end
		if doPromptStep(60) then continue end
		local pNow = hrpPos()
		if math.abs(pNow.X) <= 5 and math.abs(pNow.Z) <= 62 and os.clock() - (S.entryAt or 0) > 5 then
			local stnE = station()
			local destE = nil
			if stnE then
				for _, d in ipairs(stnE:GetDescendants()) do
					if d:IsA("ProximityPrompt") and promptScore(d) then destE = posOf(d.Parent); if destE then break end end
				end
			end
			if destE and alive() then
				S.entryAt = os.clock()
				setAct("entering " .. stationId)
				teleport(destE + Vector3.new(0, 2.5, 0), destE)
				task.wait(0.5)
				continue
			end
		end
		setAct("waiting objective " .. stationId .. " " .. objectiveNow() .. "/" .. goalNow)
		task.wait(0.8)
	end
end)
]=====]
local queueEnv = (getgenv and getgenv()) or _G
local fromQueue = queueEnv.SAKIZU_GHOST_QUEUE == true
queueEnv.SAKIZU_GHOST_QUEUE = nil
if game.PlaceId ~= 96604532794496 and game.PlaceId ~= 100458453003797 then return end
local selfFull = nil
local savedOk = false
if writefile and type(SELF_Q) == "string" and type(SELF_PATH) == "string" then
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	savedOk = pcall(function()
		selfFull = SELF_Q:gsub("__QUINE_LITERAL__", function() return lb .. SELF_Q .. rb end, 1)
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then pcall(makefolder, "SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/GhostTrain") then pcall(makefolder, "SAKIZU/GhostTrain") end
		end
		writefile(SELF_PATH, selfFull)
	end)
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local LP = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.SAKIZU_GHOST then
	env.SAKIZU_GHOST.auto = false
	env.SAKIZU_GHOST.solo = false
	if env.SAKIZU_GHOST.gui then pcall(function() env.SAKIZU_GHOST.gui:Destroy() end) end
	if env.SAKIZU_GHOST.crossGui then pcall(function() env.SAKIZU_GHOST.crossGui:Destroy() end) end
	pcall(function() RunService:UnbindFromRenderStep("SAKIZU_GHOST_CAM") end)
	if env.SAKIZU_GHOST.conns then
		for _, c in ipairs(env.SAKIZU_GHOST.conns) do pcall(function() c:Disconnect() end) end
	end
end
local S = { auto = true, solo = true, hideInfo = false, conns = {}, act = "starting", tried = {} }
local function setAct(a)
	S.act = a
	if S.stateLabel then S.stateLabel.Text = "State: " .. a end
	if S.crossState then S.crossState.Text = (S.centerPrefix or "") .. a end
end
local function alive() return env.SAKIZU_GHOST == S and S.auto end
local function envAlive() return env.SAKIZU_GHOST == S end
env.SAKIZU_GHOST = S
local function writeStop(v)
	if not writefile then return end
	pcall(function()
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then pcall(makefolder, "SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/GhostTrain") then pcall(makefolder, "SAKIZU/GhostTrain") end
		end
		writefile("SAKIZU/GhostTrain/stop.txt", v)
	end)
end
do
	if not fromQueue then writeStop("0") end
	local queue = queue_on_teleport or queueonteleport
	if queue and savedOk then
		pcall(queue, "local e=(getgenv and getgenv()) or _G local stopped=false pcall(function() local v=nil if isfile then if isfile('SAKIZU/GhostTrain/stop.txt') then v=readfile('SAKIZU/GhostTrain/stop.txt') end elseif readfile then v=readfile('SAKIZU/GhostTrain/stop.txt') end if type(v)=='string' and v:match('^%s*(.-)%s*$')=='1' then stopped=true end end) if stopped then e.SAKIZU_GHOST_QUEUE=nil return end pcall(function() if readfile and loadstring then local src=readfile('SAKIZU/GhostTrain/GhostTrainAutoPlay.lua') local f=src and loadstring(src) if f then e.SAKIZU_GHOST_QUEUE=true f() else e.SAKIZU_GHOST_QUEUE=nil end end end)")
	end
end
local guiParent = nil
while envAlive() and not guiParent do
	if gethui then local ok, h = pcall(gethui); if ok then guiParent = h end end
	guiParent = guiParent or LP:WaitForChild("PlayerGui", 10)
end
if not envAlive() then return end


local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_GHOST"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.Parent = guiParent
S.gui = gui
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
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, TextSize = #text > 14 and 11 or 12 })
	local stateLbl = UI.label(row, on and "ON" or "OFF", 210, 0, 40, 24, {
		Position = UDim2.new(1, -50, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120) })
	local function set(v, fire)
		on = v == true
		if fire and opts.onSet then
			if opts.onSet(on) == false then on = not on end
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
		while env.SAKIZU_GHOST == S do
			for step = 0, #target * 2 do
				if env.SAKIZU_GHOST ~= S then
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
			while env.SAKIZU_GHOST == S and os.clock() < holdUntil do
				task.wait(0.1)
			end
		end
	end)
end
local ROOT_W = 224
local ROOT_H = 188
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
S.stateLabel = UI.label(root, "State: starting", 10, 40, nil, 24, {
	Size = UDim2.new(1, -20, 0, 24),
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd })
UI.toggle(root, "AUTO PLAY", 68, true,
	{ onSet = function(v) S.auto = v; setAct(v and "auto on" or "auto off") end })
UI.toggle(root, "AUTO SOLO RUN", 96, true,
	{ onSet = function(v) S.solo = v; setAct(v and "solo run on" or "solo run off") end })
UI.toggle(root, "HIDE INFO", 124, false,
	{ onSet = function(v) S.hideInfo = v; if S.crossGui then S.crossGui.Enabled = not v end end })
local dragDist = {}
local function makeDraggable(handle, target)
	local active, dragStart, frameStart = nil, nil, nil
	handle.InputBegan:Connect(function(inp)
		if active then
			return
		end
		if handle == header then
			local mp = inp.Position
			for _, b in ipairs({ minBtn, closeBtn }) do
				local bp, bs = b.AbsolutePosition, b.AbsoluteSize
				if mp.X >= bp.X and mp.X <= bp.X + bs.X and mp.Y >= bp.Y and mp.Y <= bp.Y + bs.Y then return end
			end
		end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
		dragDist[target] = 0
	end)
	table.insert(S.conns, UserInputService.InputChanged:Connect(function(inp)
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
		dragDist[target] = d.Magnitude
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(S.conns, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then
			active = nil
		end
	end))
	table.insert(S.conns, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(header, root)
makeDraggable(iconBtn, iconBtn)
minBtn.Activated:Connect(function()
	iconBtn.Position = root.Position
	root.Visible = false
	iconBtn.Visible = true
end)
iconBtn.Activated:Connect(function()
	if (dragDist[iconBtn] or 0) >= 8 then return end
	root.Position = iconBtn.Position
	iconBtn.Visible = false
	root.Visible = true
	fitScale()
end)
closeBtn.Activated:Connect(function()
	writeStop("1")
	queueEnv.SAKIZU_GHOST_QUEUE = nil
	if clearqueueonteleport then pcall(clearqueueonteleport) end
	if clear_queue_on_teleport then pcall(clear_queue_on_teleport) end
	S.auto = false
	S.solo = false
	if env.SAKIZU_GHOST == S then env.SAKIZU_GHOST = nil end
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	pcall(function() RunService:UnbindFromRenderStep("SAKIZU_GHOST_CAM") end)
	gui:Destroy()
	if S.crossGui then pcall(function() S.crossGui:Destroy() end) end
end)
table.insert(S.conns, UserInputService.InputBegan:Connect(function(input, gpe)
	if not gpe and input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
			fitScale()
		else
			root.Visible = not root.Visible
		end
	end
end))
table.insert(S.conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))
fitScale()

local Net = nil
while envAlive() and not Net do
	Net = ReplicatedStorage:WaitForChild("Net", 15)
	if not Net then setAct("waiting net") end
end
if not envAlive() then return end
local Event, Report, State = nil, nil, nil
while envAlive() and not (Event and Report and State) do
	Event = Event or Net:WaitForChild("Event", 10)
	Report = Report or Net:WaitForChild("Report", 10)
	State = State or Net:WaitForChild("State", 10)
	if not (Event and Report and State) then setAct("waiting net") end
end
if not envAlive() then return end

local function st(k, d)
	local v = State:GetAttribute(k)
	if v == nil then return d end
	return v
end
local function now() return workspace:GetServerTimeNow() end
local function report(...)
	Report:FireServer(...)
end
local function num(v, d) return type(v) == "number" and v or (d or 0) end

S.skipKey = nil
S.skipAttempts = 0
S.skipNextAt = 0
local function trySkip()
	if not S.auto then return end
	local phase = st("Phase", "")
	local sceneId = st("SceneId", "")
	if sceneId == "" or sceneId == "IntroKisaragi" then return false end
	if phase ~= "Scene" and phase ~= "Opening" and phase ~= "Ending" then return false end
	local key = sceneId .. "@" .. tostring(st("SceneStart", "?"))
	if S.skipKey ~= key then
		S.skipKey = key
		S.skipAttempts = 0
		S.skipNextAt = 0
	end
	if S.skipAttempts >= 4 then return false end
	if os.clock() < S.skipNextAt then return false end
	S.skipAttempts += 1
	S.skipNextAt = os.clock() + (S.skipAttempts == 1 and 0.15 or S.skipAttempts == 2 and 0.35 or 0.8)
	setAct("skipping scene " .. sceneId)
	report("SkipScene", sceneId)
	local attempt = S.skipAttempts
	task.delay(attempt == 1 and 0.15 or attempt == 2 and 0.35 or 0.8, function()
		if env.SAKIZU_GHOST == S and S.skipKey == key and st("SceneId", "") == sceneId
			and (st("Phase", "") == "Scene" or st("Phase", "") == "Opening" or st("Phase", "") == "Ending") then
			trySkip()
		end
	end)
	return true
end
S.trySkip = trySkip
table.insert(S.conns, State:GetAttributeChangedSignal("Phase"):Connect(function()
	local phase = st("Phase", "")
	if phase == "Loading" or phase == "Station" then S.kisaGateDone = false end
	if phase == "Station" or phase == "Terminal" then
		S.kakuKeyDone = false
		S.kakuUnlocked = false
		S.revealedBells = nil
	end
end))
for _, attr in ipairs({ "Phase", "SceneId", "SceneStart" }) do
	table.insert(S.conns, State:GetAttributeChangedSignal(attr):Connect(function()
		trySkip()
	end))
end

S.freezeUntil = 0
S.hideUntil = 0
table.insert(S.conns, Event.OnClientEvent:Connect(function(key, ...)
	local args = { ... }
	if key == "HachishakuVoice" and type(args[1]) == "number" then
		S.freezeUntil = math.max(S.freezeUntil, args[1] + num(args[2]) + num(args[3]))
	elseif key == "KisaragiFreeze" and type(args[1]) == "number" then
		S.freezeUntil = math.max(S.freezeUntil, args[1] + num(args[2]) + num(args[3]))
	elseif key == "KakurenboCall" and type(args[1]) == "number" then
		S.hideUntil = args[1] + num(args[2], 7) + num(args[3], 5)
	elseif key == "KakurenboSpotted" and type(args[1]) == "number" then
		S.hideUntil = math.max(S.hideUntil, args[1] + 5)
	elseif key == "KisaragiCall" and type(args[1]) == "number" then
		S.hideUntil = args[1] + num(args[2], 6) + 7
	elseif key == "KisaragiSeek" then
		S.hideUntil = math.max(S.hideUntil, now() + 7)
	elseif key == "KisaragiVanish" or key == "KakurenboDone" then
		S.hideUntil = 0
	elseif key == "KisaragiStart" and type(args[3]) == "number" then
		S.kisaragiGoAt = args[3]
	elseif key == "KakurenboKey" then
		if args[1] == "Back" and not S.kakuUnlocked then S.kakuKeyDone = false
		elseif args[1] == "Taken" and args[2] == LP.UserId then S.kakuKeyDone = true end
	elseif key == "KakurenboUnlock" then
		S.kakuKeyDone = true
		S.kakuUnlocked = true
	elseif key == "LobbyUnavailable" then
		S.replayAt = os.clock() - 7
	elseif key == "KunekuneDrained" and type(args[1]) == "table" then
		S.revealedBells = {}
		for _, v in ipairs(args[1]) do
			if typeof(v) == "Vector3" then table.insert(S.revealedBells, v) end
		end
	elseif key == "KisaragiRespawn" and args[2] then
		task.spawn(function() task.wait(0.6); if alive() then report("KisaragiReady") end end)
	end
end))

local function char()
	local c = LP.Character
	if not c then return nil, nil, nil end
	return c, c:FindFirstChild("HumanoidRootPart"), c:FindFirstChildOfClass("Humanoid")
end
local function hrpPos()
	local _, r = char()
	return r and r.Position or Vector3.zero
end
local function teleport(pos, facePos)
	if now() < S.freezeUntil then return false end
	local _, r, h = char()
	if not r then return false end
	local look = facePos or (pos + Vector3.new(0, 0, -1))
	if (Vector3.new(look.X, pos.Y, look.Z) - pos).Magnitude < 0.1 then look = pos + Vector3.new(0, 0, -1) end
	r.CFrame = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	if h then h:ChangeState(Enum.HumanoidStateType.Running) end
	return true
end
local function posOf(inst)
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Attachment") then return inst.WorldPosition end
	if inst:IsA("BillboardGui") and inst.Adornee then return posOf(inst.Adornee) end
	if inst:IsA("Model") then
		local ok, cf = pcall(function() return inst:GetPivot() end)
		if ok then return cf.Position end
	end
	local p = inst:FindFirstChildWhichIsA("BasePart", true)
	return p and p.Position or nil
end
local function station() return workspace:FindFirstChild("Station") end

local function objectiveNow() local v = st("ObjectiveNow", 0) return type(v) == "number" and v or 0 end
local function waitObjective(before, maxWait)
	local tEnd = os.clock() + maxWait
	while os.clock() < tEnd do
		if not alive() then return false end
		if objectiveNow() > before then return true end
		task.wait(0.05)
	end
	return objectiveNow() > before
end

local function promptScore(p)
	if not p.Enabled then return nil end
	local textKey = tostring(p:GetAttribute("TextKey") or "")
	local act = p.ActionText or ""
	local anc, objAttr, litAttr, pulledAttr = p.Parent, false, nil, nil
	for _ = 1, 8 do
		if not anc then break end
		if anc:GetAttribute("Objective") == true then objAttr = true end
		if litAttr == nil and anc:GetAttribute("Lit") ~= nil then litAttr = anc:GetAttribute("Lit") end
		if pulledAttr == nil and anc:GetAttribute("Pulled") ~= nil then pulledAttr = anc:GetAttribute("Pulled") end
		anc = anc.Parent
	end
	if litAttr == true or pulledAttr == true then return nil end
	local hay = (textKey .. " " .. act):lower()
	if hay:find("radio") or hay:find("shutter") or hay:find("play") or hay:find("open") then return nil end
	if hay:find("hide") or hay:find("sleep") or hay:find("look") then return nil end
	if objAttr then return 10 end
	if hay:find("light") or hay:find("pull") or hay:find("answer") or hay:find("unlock") then return 20 end
	if hay:find("pump") then return 60 end
	return 50
end

local function collectPrompts()
	local out = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			local sc = promptScore(d)
			if sc then table.insert(out, { p = d, score = sc, pos = posOf(d.Parent) }) end
		end
	end
	table.sort(out, function(a, b)
		if a.score ~= b.score then return a.score < b.score end
		local pa = hrpPos()
		return (a.pos and (a.pos - pa).Magnitude or 1e9) < (b.pos and (b.pos - pa).Magnitude or 1e9)
	end)
	return out
end

local function firePrompt(p)
	if fireproximityprompt then
		local ok = pcall(fireproximityprompt, p)
		return ok
	end
	return false
end

local function holdPrompt(p)
	local ok = pcall(function() p:InputHoldBegin() end)
	if not ok then return false end
	local tEnd = os.clock() + (p.HoldDuration or 0) + 0.25
	while os.clock() < tEnd do
		if not alive() or now() < S.freezeUntil then break end
		task.wait(0.05)
	end
	pcall(function() p:InputHoldEnd() end)
	return true
end

local function doPromptStep(maxScore)
	local prompts = collectPrompts()
	if #prompts == 0 then return false end
	local before = objectiveNow()
	for _, item in ipairs(prompts) do
		if maxScore and item.score > maxScore then continue end
		local p = item.p
		local tried = S.tried[p]
		if tried and tried.obj == before and os.clock() - tried.at < 4 then continue end
		local dist0 = item.pos and (item.pos - hrpPos()).Magnitude or 999
		local isPump = p:GetAttribute("KunekunePump") == true or p:GetAttribute("TextKey") == "KunekunePump"
		local sidA = st("StationId", "")
		if isPump then setAct("pumping canal " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("answer") then setAct("answering phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("light") then setAct("lighting " .. sidA .. " " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("pull") then setAct("pulling lever " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
		elseif (p.ActionText or ""):lower():find("unlock") then setAct("unlocking door")
		else setAct("clearing " .. sidA .. " " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-"))) end
		if not isPump and dist0 <= 19 and not (tried and tried.obj == before and tried.instant) then
			S.tried[p] = { at = os.clock(), obj = before, instant = true }
			if now() < S.freezeUntil then return true end
			if firePrompt(p) then
				if waitObjective(before, 0.4) then return true end
			end
		end
		if not alive() then return true end
		if item.pos then
			S.tried[p] = { at = os.clock(), obj = before, instant = true }
			local dest = item.pos + Vector3.new(0, 3, 0)
			local dir = hrpPos() - item.pos
			dir = Vector3.new(dir.X, 0, dir.Z)
			if dir.Magnitude > 0.5 then dest = item.pos + dir.Unit * 3 + Vector3.new(0, 2.5, 0) end
			if now() < S.freezeUntil then return true end
			local lookTarget = item.pos
			if isPump then
				local pp0 = p.Parent and p.Parent.Parent
				local lookAt = pp0 and pp0:GetAttribute("LookAt")
				if typeof(lookAt) == "Vector3" then
					lookTarget = lookAt
					local dir0 = Vector3.new(lookAt.X - item.pos.X, 0, lookAt.Z - item.pos.Z)
					if dir0.Magnitude > 0.5 then dest = item.pos - dir0.Unit * 3 + Vector3.new(0, 2.5, 0) end
					S.pumpLookAt = lookAt
					S.pumpHolding = true
				end
			end
			teleport(dest, lookTarget)
			if isPump then
				local _, hrp0 = char()
				if hrp0 and S.pumpLookAt then
					hrp0.CFrame = CFrame.lookAt(dest, S.pumpLookAt)
					hrp0.Anchored = false
					hrp0.AssemblyLinearVelocity = Vector3.zero
				end
			end
			task.wait(0.4)
			if not alive() then S.pumpHolding = false return true end
			if isPump then
				local cam0 = workspace.CurrentCamera
				if cam0 and S.pumpLookAt then
					cam0.CFrame = CFrame.lookAt(cam0.CFrame.Position, S.pumpLookAt)
				end
			end
			if isPump then
				local pumpPoint = p.Parent and p.Parent.Parent
				S.pumpHolding = true
				local vim = game:GetService("VirtualInputManager")
				local key = p.KeyboardKeyCode
				if key == Enum.KeyCode.Unknown then key = Enum.KeyCode.E end
				local okVim = pcall(function() vim:SendKeyEvent(true, key, false, game) end)
				if not okVim then pcall(function() p:InputHoldBegin() end) end
				local tEnd = os.clock() + (p.HoldDuration or 6) + 1
				local lives0 = LP:GetAttribute("Lives")
				local pumpTicks = 0
				while alive() and os.clock() < tEnd and objectiveNow() <= before and LP:GetAttribute("Out") ~= true
					and LP:GetAttribute("Lives") == lives0 and (hrpPos() - item.pos).Magnitude <= 14 do
					task.wait(0.25)
					local cam1 = workspace.CurrentCamera
					pumpTicks += 1
					local _, hrp1 = char()
					if hrp1 and S.pumpLookAt then
						hrp1.CFrame = CFrame.lookAt(hrp1.Position, Vector3.new(S.pumpLookAt.X, hrp1.Position.Y, S.pumpLookAt.Z))
					end
					if cam1 and S.pumpLookAt then
						cam1.CFrame = CFrame.lookAt(Vector3.new(0, 7, 42), S.pumpLookAt)
					end
					if pumpTicks >= 6 and (not pumpPoint or (pumpPoint:GetAttribute("Pumping") or 0) == 0) then break end
				end
				if okVim then pcall(function() vim:SendKeyEvent(false, key, false, game) end) end
				pcall(function() p:InputHoldEnd() end)
				local _, hrp1 = char()
				if hrp1 then hrp1.Anchored = false end
				S.pumpHolding = false
				waitObjective(before, 1)
			elseif now() < S.freezeUntil then
				return true
			elseif firePrompt(p) then
				if not waitObjective(before, 0.7) and alive() then
					firePrompt(p)
					waitObjective(before, math.max(0.5, (p.HoldDuration or 0) + 0.3))
				end
			else
				holdPrompt(p)
			end
			return true
		end
	end
	return false
end

local function doMarkerStep()
	local goal = num(st("ObjectiveGoal", 0))
	if goal > 0 and objectiveNow() >= goal then return false end
	local before = objectiveNow()
	if S.revealedBells and #S.revealedBells > 0 then
		setAct("collecting canal bell " .. before .. "/" .. goal)
		local pos = table.remove(S.revealedBells, 1)
		if not teleport(pos + Vector3.new(0, 2.5, 0), pos) then table.insert(S.revealedBells, 1, pos) return true end
		if not waitObjective(before, 0.6) and alive() then
			teleport(pos + Vector3.new(0, 1.2, 0), pos)
			waitObjective(before, 0.5)
		end
		return true
	end
	local best, bestD = nil, 1e9
	for _, m in ipairs(CollectionService:GetTagged("ObjectiveMarker")) do
		local full = m:GetFullName()
		if full:find("Radio") or full:find("Shutter") or full:find("Futon") or full:find("PumpPoint") or full:find("HideZone") or full:find("HideCloset") or full:find("%.Key%.") or full:find("KeyRoot") then continue end
		local p = posOf(m.Parent)
		if p then
			local d = (p - hrpPos()).Magnitude
			if d > 0.5 and d < bestD then best, bestD = p, d end
		end
	end
	if best then
		setAct(st("StationId", "") == "Kunekune" and ("collecting bell " .. before .. "/" .. goal) or ("collecting objective " .. before .. "/" .. goal))
		teleport(best + Vector3.new(0, 2.5, 0), best)
		if not waitObjective(before, 0.3) and alive() then
			teleport(best + Vector3.new(0, 1.2, 0), best)
			waitObjective(before, 0.8)
		end
		return true
	end
	return false
end

local function findChildPath(...)
	local cur = workspace
	for _, name in ipairs({ ... }) do
		if not cur then return nil end
		cur = cur:FindFirstChild(name)
	end
	return cur
end

S.kuchisakeBasketAt = 0

local function dangerStep(stationId)
	local t = now()
	if t < S.freezeUntil then
		local _, r = char()
		if r then r.AssemblyLinearVelocity = Vector3.zero end
		setAct("freezing - do not move")
		return "freeze " .. string.format("%.1f", S.freezeUntil - t)
	end
	if t < S.hideUntil and (stationId == "Kakurenbo" or stationId == "Kisaragi") then
		local zones = CollectionService:GetTagged("HideZone")
		local stn = station()
		if stationId == "Kisaragi" and stn then
			for i = 1, 5 do
				local z = stn:FindFirstChild("HideZone" .. i)
				if z then table.insert(zones, z) end
			end
		end
		local best, bestD = nil, 1e9
		for _, z in ipairs(zones) do
			local p = posOf(z)
			if p and (p - hrpPos()).Magnitude < bestD then best, bestD = p, (p - hrpPos()).Magnitude end
		end
		if best and Vector3.new(best.X-hrpPos().X,0,best.Z-hrpPos().Z).Magnitude > 2.5 then
			teleport(best + Vector3.new(0, 2.5, 0))
		end
		setAct("hiding")
		return "hide " .. string.format("%.1f", S.hideUntil - t)
	end
	if stationId == "Rokurokubi" then
		local stn = station()
		local visit = stn and stn:GetAttribute("Visit")
		if type(visit) == "string" then
			local f = string.split(visit, "|")
			local serial, lightsOut, check, leave = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
			local pattern, guests = f[6], tonumber(f[8]) or 0
			if serial and lightsOut and leave and t >= (check or lightsOut) - 1.5 and t < leave and LP:GetAttribute("InnVisit") == serial then
				if LP:GetAttribute("InnAsleep") ~= true and (S.innSleepAt == nil or os.clock() - S.innSleepAt > 1.2) then
					S.innSleepAt = os.clock()
					local xs = { 53.57, 58.81, 73.57, 78.81, 93.57, 98.81, 113.57, 118.81 }
					local bed = nil
					for i = 1, 16 do
						if bit32.band(guests, bit32.lshift(1, i - 1)) == 0 then bed = i; break end
					end
					bed = bed or 1
					local bx = xs[((bed - 1) % 8) + 1]
					local bz = bed <= 8 and -18.5 or 18.5
					teleport(Vector3.new(bx, 7, bz))
					task.wait(0.3)
					if alive() then report("InnSleep", stn:GetAttribute("RunAt"), LP:GetAttribute("InnVisit")) end
				end
				if (pattern == "TurnBack" or pattern == "Bedside") and check and LP:GetAttribute("InnAsleep") == true and LP:GetAttribute("InnEyesClosed") ~= serial then
					local q = check + (pattern == "TurnBack" and 2.26 or 1.31)
					if t >= q and t < leave and alive() and (S.innShutAt == nil or os.clock() - S.innShutAt > 0.8) then
						S.innShutAt = os.clock()
						report("InnShut", stn:GetAttribute("RunAt"), LP:GetAttribute("InnVisit"))
					end
				end
				setAct("sleeping - inn visit " .. tostring(pattern))
				return "inn visit " .. tostring(pattern)
			end
		end
	end
	if stationId == "Yukionna" then
		local stn = station()
		local roots = stn and stn:FindFirstChild("Yukionnas")
		local inhaling = false
		if roots then
			for _, r in ipairs(roots:GetChildren()) do
				if r:GetAttribute("State") == "Inhale" or r:GetAttribute("State") == "Blow" then inhaling = true end
			end
		end
		local lit = LP:GetAttribute("YukionnaLit")
		if inhaling or lit == false then
			local fires = stn and stn:FindFirstChild("Fires")
			local best, bestD = nil, 1e9
			if fires then
				for _, f in ipairs(fires:GetChildren()) do
					if f:GetAttribute("Lit") == true then
						local p = posOf(f:FindFirstChild("Core", true) or f)
						local score = p and (p - hrpPos()).Magnitude + (f:GetAttribute("Kind") == "Stove" and 1000 or 0) or 1e9
						if p and score < bestD then best, bestD = p, score end
					end
				end
			end
			if best and (best - hrpPos()).Magnitude > 5 then
				teleport(best + Vector3.new(0, 2.5, 0), best)
				task.wait(0.4)
			end
			if best and (inhaling or lit == false) then setAct("sheltering at fire") return "yuki shelter/relight" end
		end
	end
	if stationId == "Kuchisake" then
		local stn = station()
		if stn then
			for _, d in ipairs(stn:GetDescendants()) do
				if d.Name:find("KuchisakeRoot") and (d:GetAttribute("State") == "Ask" or d:GetAttribute("State") == "Approach") and d:GetAttribute("TargetId") == LP.UserId then
					local candy = num(LP:GetAttribute("KuchisakeCandy"))
					local askKey = tostring(d:GetAttribute("State")) .. "|" .. tostring(d:GetAttribute("StateStart"))
					if candy > 0 and alive() and (S.kuchiAskKey ~= askKey or os.clock() - (S.kuchiGiveAt or 0) > 0.8) then
						S.kuchiAskKey = askKey
						S.kuchiGiveAt = os.clock()
						report("KuchisakeGive")
					end
					if candy > 0 then task.wait(0.6) setAct("giving candy") return "kuchi ask" end
				end
			end
		end
	end
	if stationId == "Mary" then
		local haunt = LP:GetAttribute("MaryHaunt")
		local stn = station()
		local mary = stn and stn:FindFirstChild("Mary")
		local escapeAt = mary and mary:GetAttribute("EscapeAt")
		if type(haunt) == "number" and haunt > 0 and type(escapeAt) == "number" and t >= escapeAt then
			local p = hrpPos()
			if p.X > 158.5 then
				teleport(Vector3.new(155, p.Y, 0), Vector3.new(190, p.Y, 0))
				setAct("escaping house")
				return "mary escape"
			end
		end
	end
	if stationId == "Teketeke" then
		local stn = station()
		if stn then
			for _, d in ipairs(stn:GetChildren()) do
				if d.Name:find("TeketekeRoot") and d:GetAttribute("Target") == LP.UserId then
					local p = posOf(d)
					if p and (p - hrpPos()).Magnitude > 0.5 and (p - hrpPos()).Magnitude < 14 then
						local away = hrpPos() + (hrpPos() - p).Unit * 30
						teleport(Vector3.new(away.X, hrpPos().Y, away.Z), p)
						task.wait(0.3)
						setAct("fleeing Teketeke")
						return "teke flee"
					end
				end
			end
		end
	end
	return nil
end

local function specialStep(stationId)
	local stn = station()
	if stationId == "Kuchisake" then
		local enabledObj = 0
		for _, it in ipairs(collectPrompts()) do if it.score <= 20 then enabledObj += 1 end end
		if enabledObj == 0 and num(LP:GetAttribute("KuchisakeCandy")) >= 1 then
			local shutters = findChildPath("Station", "Shutters")
			if shutters then
				for _, sh in ipairs(shutters:GetChildren()) do
					if sh:GetAttribute("Open") ~= true then
						local prompt = sh:FindFirstChildWhichIsA("ProximityPrompt", true)
						local sp = posOf(prompt and prompt.Parent)
						if prompt and sp then
							setAct("opening shutter")
							teleport(sp + Vector3.new(0, 2.5, 0), sp)
							task.wait(0.3)
							if not alive() then return true end
							if firePrompt(prompt) then
								local tEnd = os.clock() + (prompt.HoldDuration or 3) + 1
								while alive() and os.clock() < tEnd and sh:GetAttribute("Open") ~= true do
									local stn2 = station()
									if stn2 then
										for _, d in ipairs(stn2:GetDescendants()) do
											if d.Name:find("KuchisakeRoot") and d:GetAttribute("State") == "Ask" and d:GetAttribute("TargetId") == LP.UserId then
												local askKey = tostring(d:GetAttribute("State")) .. "|" .. tostring(d:GetAttribute("StateStart"))
												if num(LP:GetAttribute("KuchisakeCandy")) > 0 and alive() and (S.kuchiAskKey ~= askKey or os.clock() - (S.kuchiGiveAt or 0) > 0.8) then
													S.kuchiAskKey = askKey
													S.kuchiGiveAt = os.clock()
													report("KuchisakeGive")
												end
											end
										end
									end
									task.wait(0.1)
								end
							else holdPrompt(prompt) end
							return true
						end
					end
				end
			end
		end
		local candy = num(LP:GetAttribute("KuchisakeCandy"))
		if candy < 1 and os.clock() - S.kuchisakeBasketAt > 6 then
			local ground0 = LP:GetAttribute("KuchisakeGround")
			if LP:GetAttribute("KuchisakeBasketTaken") == true and type(ground0) == "string" and ground0 ~= "" then
				local first0 = string.split(ground0, "|")[1]
				local coords0 = first0 and string.split(string.split(first0, "@")[2] or "", ",")
				if coords0 and #coords0 == 3 then
					S.kuchisakeBasketAt = os.clock()
					setAct("getting candy")
					local gx, gy, gz = tonumber(coords0[1]), tonumber(coords0[2]), tonumber(coords0[3])
					if gx and gy and gz then teleport(Vector3.new(gx, gy + 2.5, gz)) end
					task.wait(0.6)
					return true
				end
			end
			local basket = findChildPath("Station", "Baskets", "Basket")
			local p = posOf(basket)
			if p then
				S.kuchisakeBasketAt = os.clock()
				setAct("getting candy")
				teleport(p + Vector3.new(0, 2.5, 0), p)
				task.wait(0.6)
				return true
			end
			local ground = LP:GetAttribute("KuchisakeGround")
			if type(ground) == "string" and ground ~= "" then
				local first = string.split(ground, "|")[1]
				local coords = first and string.split(string.split(first, "@")[2] or "", ",")
				if coords and #coords == 3 then
					S.kuchisakeBasketAt = os.clock()
					setAct("getting candy")
					local gx, gy, gz = tonumber(coords[1]), tonumber(coords[2]), tonumber(coords[3])
					if gx and gy and gz then teleport(Vector3.new(gx, gy + 2.5, gz)) end
					task.wait(0.6)
					return true
				end
			end
		end
	elseif stationId == "Mary" then
		local phones = stn and stn:FindFirstChild("Phones")
		if not phones or #phones:GetChildren() == 0 then return false end
		local anyRinging = false
		do
			for _, ph in ipairs(phones:GetChildren()) do
				if ph:GetAttribute("Ringing") == true then anyRinging = true break end
			end
		end
		if not anyRinging then
			local mary = stn and stn:FindFirstChild("Mary")
			local haunt = LP:GetAttribute("MaryHaunt")
			if type(haunt) == "number" and haunt > 0 then
				setAct("waiting phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
				task.wait(0.3)
				return true
			end
			if hrpPos().X < 160 then
				setAct("entering house")
				local doorway = mary and mary:GetAttribute("Doorway")
				local dest = typeof(doorway) == "CFrame" and (doorway.Position + Vector3.new(2, 2.3, 0)) or Vector3.new(166, 6.5, 0)
				teleport(dest, dest + Vector3.new(10, 0, 0))
				task.wait(0.5)
				return true
			end
			setAct("waiting phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
			task.wait(0.3)
			return true
		end
		if phones then
			for _, ph in ipairs(phones:GetChildren()) do
				if ph:GetAttribute("Ringing") == true then
					setAct("answering phone " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
					local p = posOf(ph:FindFirstChild("Body") or ph)
					if p and (p - hrpPos()).Magnitude > 4 then
						teleport(p + Vector3.new(0, 2.5, 0), p)
					end
					task.wait(0.3)
					if not alive() then return true end
					local prompt = ph:FindFirstChildWhichIsA("ProximityPrompt", true)
					if prompt then
						if firePrompt(prompt) then task.wait(math.max(0.45, (prompt.HoldDuration or 0) + 0.2)) else holdPrompt(prompt) end
					end
					return true
				end
			end
		end
	elseif stationId == "Rokurokubi" and stn then
		local count = num(stn:GetAttribute("LanternCount"), 14)
		local dark = num(stn:GetAttribute("DarkLanterns"))
		for i = 1, count do
			if bit32.band(dark, bit32.lshift(1, i - 1)) == 0 then
				local lamp = stn:FindFirstChild("Lantern" .. i, true)
				local p = posOf(lamp)
				if p then
					setAct("dousing lantern " .. i .. " " .. objectiveNow() .. "/" .. tostring(st("ObjectiveGoal", "-")))
					if (Vector3.new(p.X, 0, p.Z) - Vector3.new(hrpPos().X, 0, hrpPos().Z)).Magnitude > 3 then
						teleport(Vector3.new(p.X, p.Y + 2.5, p.Z), p)
					end
					task.wait(0.6)
					return true
				end
			end
		end
	elseif stationId == "Kagome" then
		local raw = LP:GetAttribute("KagomeTurn")
		if type(raw) == "string" then
			local ok, turn = pcall(function() return HttpService:JSONDecode(raw) end)
			if ok and type(turn) == "table" and type(turn.Mask) == "number" and turn.Mask > 0 and not turn.Result and (type(turn.Open) ~= "number" or now() >= turn.Open) and (type(turn.Deadline) ~= "number" or now() <= turn.Deadline) and (S.kagomeAt == nil or os.clock() - S.kagomeAt > 1.2) then
				S.kagomeAt = os.clock()
				setAct("picking mask")
				if alive() then report("KagomePick", turn.Epoch, turn.Id, turn.Mask) end
				task.wait(0.5)
				return true
			end
		end
	elseif stationId == "Kakurenbo" and stn then
		local key = stn:FindFirstChild("KeyRoot", true) or stn:FindFirstChild("Key", true)
		local holder = key and key:GetAttribute("Holder")
		local p = posOf(key)
		if p and not S.kakuKeyDone and not S.kakuUnlocked and (holder == 0 or holder == nil) and (p - hrpPos()).Magnitude > 4 then
			local prompts = collectPrompts()
			local hasSalt = false
			for _, it in ipairs(prompts) do if it.score <= 50 then hasSalt = true end end
			if not hasSalt then
				setAct("getting key")
				teleport(p + Vector3.new(0, 2.5, 0), p)
				task.wait(0.6)
				return true
			end
		end
	end
	return false
end

local KISA_PATH = {
	Vector3.new(24, 7, -56), Vector3.new(56.6, -1, -56), Vector3.new(120, -1, -56),
	Vector3.new(158.6, -1, -20), Vector3.new(158.6, -1, 60), Vector3.new(120, -1, 84),
	Vector3.new(82.6, -1, 110),
	Vector3.new(82.6, -1, 160), Vector3.new(140, -1, 160), Vector3.new(174.6, -1, 130),
	Vector3.new(174.6, -1, 84), Vector3.new(250, -1, 84), Vector3.new(340, -1, 84),
}
local function kisaragiStep()
	if not S.kisaGateDone then
		S.kisaGateDone = true
		setAct("running to exit")
		teleport(Vector3.new(339.2, 0, 84), Vector3.new(350, 0, 84))
		task.wait(1.2)
		if alive() and objectiveNow() == 0 and st("Phase", "") == "Terminal" then
			teleport(KISA_PATH[1], KISA_PATH[1] + Vector3.new(1, 0, 0))
			task.wait(0.4)
		end
		return true
	end
	if S.kisaragiGoAt and now() < S.kisaragiGoAt then setAct("waiting start") task.wait(0.3); return true end
	local p = hrpPos()
	if p.X > 60 and p.X < 105 and p.Z > 95 and p.Z < 155 then
		local stn = station()
		local levers = stn and stn:FindFirstChild("Levers")
		local remaining = 0
		if levers then
			for _, lv in ipairs(levers:GetChildren()) do
				if lv:GetAttribute("Pulled") ~= true then remaining += 1 end
			end
		end
		if remaining > 0 and not (stn and type(stn:GetAttribute("LeverExitAt")) == "number" and stn:GetAttribute("LeverExitAt") > 0) then setAct("pulling lever") if doPromptStep(50) then task.wait(0.3); return true end end
	end
	local bestI, bestD = 1, 1e9
	for i, wp in ipairs(KISA_PATH) do
		local d = (wp - p).Magnitude
		if d < bestD then bestD, bestI = d, i end
	end
	local target = KISA_PATH[math.min(bestI + 1, #KISA_PATH)]
	if (target - p).Magnitude < 6 then target = KISA_PATH[math.min(bestI + 2, #KISA_PATH)] end
	setAct("running to exit")
	teleport(target, target + Vector3.new(1, 0, 0))
	task.wait(0.35)
	return true
end

RunService:BindToRenderStep("SAKIZU_GHOST_CAM", Enum.RenderPriority.Last.Value - 1, function()
	if env.SAKIZU_GHOST ~= S or not S.auto then return end
	local phase = st("Phase", "")
	if phase ~= "Station" and phase ~= "Terminal" then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local stationId = st("StationId", "")
	if cam.CameraType == Enum.CameraType.Scriptable and stationId ~= "Kunekune" and stationId ~= "Mary" and stationId ~= "Teketeke" and stationId ~= "Statue" then return end
	if stationId == "Kunekune" and S.pumpHolding and S.pumpLookAt then
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 42), S.pumpLookAt)
	elseif stationId == "Kunekune" and not S.pumpHolding then
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 0), Vector3.new(0.01, -3, 0))
	elseif stationId == "Statue" then
		local sum, cnt = Vector3.zero, 0
		for _, root in ipairs(CollectionService:GetTagged("StatueRoot")) do
			local rp = posOf(root)
			if rp then sum += rp; cnt += 1 end
		end
		if cnt > 0 then local c = sum / cnt; cam.CFrame = CFrame.lookAt(c + Vector3.new(-40, 30, 0), c + Vector3.new(0, 4, 0)) end
	elseif stationId == "Mary" or stationId == "Teketeke" then
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 0), Vector3.new(0.01, -3, 0))
	elseif stationId == "Kisaragi" then
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.1 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + flat.Unit * 10 + Vector3.new(0, -7, 0))
		end
	end
end)

task.spawn(function()
	do
		local function cleanHud(root)
			if not root then return end
			for _, ch in ipairs(root:GetChildren()) do
				if ch.Name == "SAKIZU_CROSS" or ch.Name == "SAKIZU_PROGRESS" then pcall(function() ch:Destroy() end) end
			end
		end
		if gethui then pcall(function() cleanHud(gethui()) end) end
		cleanHud(LP:FindFirstChild("PlayerGui"))
		local cg = Instance.new("ScreenGui"); cg.Name = "SAKIZU_PROGRESS"; cg.ResetOnSpawn = false; cg.IgnoreGuiInset = true
		local parent = nil
		while envAlive() and not parent do
			if gethui then local ok, h = pcall(gethui); if ok then parent = h end end
			parent = parent or LP:WaitForChild("PlayerGui", 10)
		end
		if not envAlive() then cg:Destroy() return end
		cg.Parent = parent
		local t = Instance.new("TextLabel", cg); t.Size = UDim2.fromOffset(420,22); t.Position = UDim2.new(0.5,-210,0.5,-11)
		t.BackgroundTransparency = 1; t.TextColor3 = Color3.fromRGB(0,255,140); t.Font = Enum.Font.Code; t.TextSize = 14
		t.TextStrokeTransparency = 0; t.Text = "..."; t.TextTruncate = Enum.TextTruncate.AtEnd; cg.DisplayOrder = 999
		cg.Enabled = not S.hideInfo
		S.crossGui = cg; S.crossState = t
	end
	local function lobbyStep()
		local zones = { [5] = -52, [6] = -32 }
		while env.SAKIZU_GHOST == S do
			task.wait(0.25)
			S.centerPrefix = ""
			if not S.solo then
				local mineOff = LP:GetAttribute("LobbyPortal")
				if mineOff == 0 or mineOff == nil then S.leftPortal = nil end
				if type(mineOff) == "number" and mineOff >= 5 and mineOff <= 6 and S.leftPortal ~= mineOff then
					S.leftPortal = mineOff
					report("LeaveParty", mineOff)
				end
				setAct("solo run off") task.wait(0.5) continue
			end
			local mine = LP:GetAttribute("LobbyPortal")
			if type(mine) ~= "number" then mine = 0 end
			if mine >= 5 and mine <= 6 then
				local phase = st("Portal" .. mine .. "Phase", "Idle")
				local host = st("Portal" .. mine .. "Host", 0)
				if phase == "Counting" and host == LP.UserId then
					local startAt = st("Portal" .. mine .. "Start", 0)
					local hurryAt = (type(startAt) == "number" and startAt > 0) and startAt + 1.6 or now() + 1.6
					setAct("lobby queue hard solo - hurry soon")
					while env.SAKIZU_GHOST == S and S.solo and now() < hurryAt and st("Portal" .. mine .. "Phase", "") == "Counting" do task.wait(0.1) end
					if env.SAKIZU_GHOST == S and S.solo and S.hurriedPortal ~= mine and st("Portal" .. mine .. "Phase", "") == "Counting" and st("Portal" .. mine .. "Host", 0) == LP.UserId and num(st("Portal" .. mine .. "Deadline", 0)) - now() > 5.5 and num(st("Portal" .. mine .. "Deadline", 0)) - now() <= 18.5 then
						S.hurriedPortal = mine
						setAct("lobby queue - hurry")
						report("HurryParty", mine)
					end
					if env.SAKIZU_GHOST ~= S or not S.solo then continue end
					setAct("lobby queue - departing")
					task.wait(1)
					continue
				elseif phase == "Closing" or phase == "Departing" then
					setAct("lobby queue - departing")
					task.wait(0.5)
					continue
				elseif S.lobbyChooseAt and os.clock() - S.lobbyChooseAt < 3 then
					setAct("lobby queue - choosing hard solo")
					task.wait(0.5)
					continue
				end
			end
			if mine == 0 then S.hurriedPortal = nil S.leftPortal = nil end
			if mine >= 5 and mine <= 6 and not (num(st("Portal" .. mine .. "Size", 0)) == 0 and num(st("Portal" .. mine .. "Count", 0)) <= 1 and st("Portal" .. mine .. "Friends", false) ~= true) then
				if S.leftPortal ~= mine then S.leftPortal = mine report("LeaveParty", mine) end
				setAct("lobby queue - leaving portal")
				task.wait(1)
				continue
			end
			local pick = nil
			if mine >= 5 and mine <= 6 and num(st("Portal" .. mine .. "Size", 0)) == 0 and num(st("Portal" .. mine .. "Count", 0)) <= 1 and st("Portal" .. mine .. "Friends", false) ~= true then
				pick = mine
			else
				for p = 5, 6 do
					local phase = st("Portal" .. p .. "Phase", "Idle")
					local count = num(st("Portal" .. p .. "Count", 0))
					if (phase == "Idle" or phase == nil or phase == "") and count == 0 and num(st("Portal" .. p .. "Size", 0)) == 0 and st("Portal" .. p .. "Friends", false) ~= true and st("Portal" .. p .. "Doors", true) ~= false then
						pick = p
						break
					end
				end
			end
			if not pick then
				setAct("lobby queue - waiting empty hard portal")
				task.wait(1)
				continue
			end
			setAct("lobby queue - entering hard portal " .. pick)
			teleport(Vector3.new(0, 7, zones[pick]))
			local tEnd = os.clock() + 3
			while os.clock() < tEnd and LP:GetAttribute("LobbyPortal") ~= pick do task.wait(0.1) end
			if env.SAKIZU_GHOST == S and S.solo and LP:GetAttribute("LobbyPortal") == pick then
				setAct("lobby queue - choosing hard solo")
				S.lobbyChooseAt = os.clock()
				report("ChooseParty", pick, 1, false)
				task.wait(0.5)
			else
				setAct("lobby queue - portal not registered")
				task.wait(0.5)
			end
		end
	end
	if game.PlaceId == 96604532794496 then
		setAct("lobby queue - starting")
		lobbyStep()
		return
	end
	while env.SAKIZU_GHOST == S do
		task.wait(0.12)
		local phase = st("Phase", "")
		local stationId = st("StationId", "")
		S.centerPrefix = stationId ~= "" and string.format("%s %s/%s  ", stationId, tostring(st("ObjectiveNow", "-")), tostring(st("ObjectiveGoal", "-"))) or ""
		if S.stateLabel then S.stateLabel.Text = "State: " .. (S.act or "") end
		if S.crossState then S.crossState.Text = S.centerPrefix .. (S.act or "") end
		if not S.auto and not S.solo then setAct("auto off") continue end
		if (phase == "Loading" or phase == "Opening") and st("AllOut", false) ~= true then S.replaySent = false end
		if phase == "Result" or st("AllOut", false) == true then
			if not S.solo then
				setAct("solo run off")
			elseif not S.replaySent or os.clock() - (S.replayAt or 0) > 10 then
				S.replaySent = true
				S.replayAt = os.clock()
				setAct("replay - returning lobby")
				report("GoLobby")
			else
				setAct("replay - waiting lobby")
			end
			task.wait(1)
			continue
		end
		if not S.auto then setAct("auto off") continue end
		if LP:GetAttribute("Out") == true then
			setAct("out - waiting revive")
			task.wait(1)
			continue
		end
		if phase == "Scene" or phase == "Opening" or phase == "Ending" then
			if not S.trySkip() then setAct("waiting scene " .. tostring(st("SceneId", ""))) end
			task.wait(0.12)
			continue
		end
		if phase == "Ride" or phase == "Loading" then
			setAct("riding to " .. tostring(st("NextStationId", "next station")))
			local p = hrpPos()
			if math.abs(p.X) > 5 or math.abs(p.Z) > 62 or p.Y < 3 or p.Y > 14 then
				setAct("returning train")
				teleport(Vector3.new(0, 7, 0))
			end
			task.wait(0.5)
			continue
		end
		if phase == "Cleared" or phase == "Departing" then
			setAct("cleared " .. stationId .. " - returning train")
			local p = hrpPos()
			if math.abs(p.X) > 5 or math.abs(p.Z) > 62 then
				teleport(Vector3.new(0, 7, 0))
			end
			task.wait(0.5)
			continue
		end
		if phase ~= "Station" and phase ~= "Terminal" then
			setAct("waiting phase " .. tostring(phase))
			task.wait(0.5)
			continue
		end
		local danger = dangerStep(stationId)
		if danger then
			task.wait(0.15)
			continue
		end
		if stationId == "Kisaragi" then
			kisaragiStep()
			continue
		end
		local goalNow = num(st("ObjectiveGoal", 0))
		if goalNow > 0 and objectiveNow() >= goalNow then
			setAct("objective complete - waiting clear")
			task.wait(0.5)
			continue
		end
		setAct("clearing " .. stationId .. " " .. objectiveNow() .. "/" .. goalNow)
		if specialStep(stationId) then continue end
		if doPromptStep(50) then continue end
		if doMarkerStep() then continue end
		if doPromptStep(60) then continue end
		local pNow = hrpPos()
		if math.abs(pNow.X) <= 5 and math.abs(pNow.Z) <= 62 and os.clock() - (S.entryAt or 0) > 5 then
			local stnE = station()
			local destE = nil
			if stnE then
				for _, d in ipairs(stnE:GetDescendants()) do
					if d:IsA("ProximityPrompt") and promptScore(d) then destE = posOf(d.Parent); if destE then break end end
				end
			end
			if destE and alive() then
				S.entryAt = os.clock()
				setAct("entering " .. stationId)
				teleport(destE + Vector3.new(0, 2.5, 0), destE)
				task.wait(0.5)
				continue
			end
		end
		setAct("waiting objective " .. stationId .. " " .. objectiveNow() .. "/" .. goalNow)
		task.wait(0.8)
	end
end)
