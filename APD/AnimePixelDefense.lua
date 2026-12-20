local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_APD then
    pcall(function() genv.SAKIZU_APD:Destroy() end)
end
local loadedCS = nil
do
    if not game:IsLoaded() then game.Loaded:Wait() end
    local deadline = os.clock() + 30
    while not LP and os.clock() < deadline do
        LP = Players.LocalPlayer
        if not LP then task.wait(0.25) end
    end
    if LP then pcall(function() LP:WaitForChild("PlayerGui", 10) end) end
    while LP and os.clock() < deadline do
        local ok, res = pcall(function()
            local ps = LP:FindFirstChild("PlayerScripts")
            local client = ps and ps:FindFirstChild("PixelTDClient")
            local mod = client and client:FindFirstChild("ClientState")
            if not mod then return nil end
            return require(mod)
        end)
        if ok and type(res) == "table" then loadedCS = res break end
        task.wait(0.25)
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_APD"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local parentOk = false
pcall(function()
    local host = (gethui and gethui()) or LP:FindFirstChildOfClass("PlayerGui")
    if host then gui.Parent = host parentOk = gui.Parent ~= nil end
end)
if not parentOk then return end
genv.SAKIZU_APD = gui

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local RED = Color3.fromRGB(230, 60, 60)
local PX = Enum.Font.Arcade

local ST = { dir = "SAKIZU/AnimePixelDefense", lastJson = nil }
ST.path = ST.dir .. "/state.json"
local cfg = {
    mode = "BOTH", pct = 50, tab = "PLACE", abilityMode = "ANY",
    smartTrack = false, autoPlace = false, autoUpgrade = false, autoAbility = false,
    smartPrio = false, waveAutoStart = false, waveAutoSkip = false, fastSkip = false,
    noSkipBoss = false, waveAutoRetry = false,
    noSkipWaves = "", retryDelay = 2, runLimit = 0,
}
for slot = 1, 6 do
    cfg["abilityOff" .. slot] = false
    cfg["customPlacePrio" .. slot] = slot
    cfg["customUpgradePrio" .. slot] = slot
end
function ST.fileApi()
    return type(writefile) == "function" and type(readfile) == "function"
        and type(isfile) == "function" and type(isfolder) == "function" and type(makefolder) == "function"
end
if ST.fileApi() then
    local ok, data = pcall(function()
        if isfile(ST.path) then
            return game:GetService("HttpService"):JSONDecode(readfile(ST.path))
        end
        return nil
    end)
    if ok and type(data) == "table" then
        for k, v in pairs(data) do cfg[k] = v end
    end
elseif type(genv.SAKIZU_APD_CFG) == "table" then
    for k, v in pairs(genv.SAKIZU_APD_CFG) do cfg[k] = v end
end
for slot = 1, 6 do
    local legacyPlace = tonumber(cfg["placePrio" .. slot])
    if legacyPlace and cfg["customPlacePrio" .. slot] == slot then
        cfg["customPlacePrio" .. slot] = legacyPlace
    end
    local legacyUp = tonumber(cfg["upgradePrio" .. slot])
    if legacyUp and cfg["customUpgradePrio" .. slot] == slot then
        cfg["customUpgradePrio" .. slot] = legacyUp
    end
    cfg["placePrio" .. slot] = nil
    cfg["upgradePrio" .. slot] = nil
end
genv.SAKIZU_APD_CFG = cfg
function ST.save(force)
    if not ST.fileApi() then return end
    local ok, json = pcall(function() return game:GetService("HttpService"):JSONEncode(cfg) end)
    if not ok or type(json) ~= "string" then return end
    if not force and json == ST.lastJson then return end
    local wrote = pcall(function()
        if not isfolder("SAKIZU") then makefolder("SAKIZU") end
        if not isfolder(ST.dir) then makefolder(ST.dir) end
        writefile(ST.path, json)
    end)
    if wrote then ST.lastJson = json end
end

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
function UI.input(parent, x, y, w, h, p)
    return uiBase("TextBox", parent, x, y, w, h,
        { BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1,
          Font = PX, TextSize = 12, TextColor3 = WHITE, ClearTextOnFocus = false }, p)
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
    local state = UI.label(row, on and "ON" or "OFF", 210, 0, 40, 24, {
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
        state.Text = on and "ON" or "OFF"
        state.TextColor3 = on and WHITE or Color3.fromRGB(120, 120, 120)
    end
    row.Activated:Connect(function()
        set(not on)
        if opts.onChange then opts.onChange(on) end
    end)
    return set, row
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
    local function setFromX(px)
        local inset = 8 * opts.scale()
        local rel = math.clamp((px - track.AbsolutePosition.X - inset) / math.max(1, track.AbsoluteSize.X - inset * 2), 0, 1)
        local f = onRel(rel)
        if f then setFrac(f) end
    end
    track.InputBegan:Connect(function(inp)
        if active then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            active = inp
            setFromX(inp.Position.X)
        end
    end)
    table.insert(opts.conns, opts.input.InputChanged:Connect(function(inp)
        if not active then return end
        local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1 and inp.UserInputType == Enum.UserInputType.MouseMovement
        if inp == active or mouseMove then setFromX(inp.Position.X) end
    end))
    table.insert(opts.conns, opts.input.InputEnded:Connect(function(inp)
        if inp == active then active = nil end
    end))
    return { track = track, fill = fill, knob = knob, set = setFrac }
end

function UI.segmented(parent, x, y, w, labels, activeIdx, onPick)
    UI.frame(parent, x, y, w, 24, { BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1 })
    local btns = {}
    local function refresh()
        for i, b in ipairs(btns) do
            local on = i == activeIdx
            b.BackgroundColor3 = on and WHITE or DARK
            b.TextColor3 = on and Color3.fromRGB(10, 10, 10) or GREY
        end
    end
    for i, text in ipairs(labels) do
        local b = UI.button(parent, x + (i - 1) * (w / 2), y, w / 2, 24,
            { BorderSizePixel = 0, Text = text, TextSize = 11, TextColor3 = GREY })
        btns[i] = b
        b.Activated:Connect(function() activeIdx = i refresh() onPick(i) end)
    end
    UI.frame(parent, x + w / 2, y, 1, 24, { BackgroundColor3 = LINE })
    refresh()
end

function UI.footer(root, gui, isAlive)
    local sep = UI.frame(root, nil, nil, nil, 1, {
        Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -32),
        BackgroundColor3 = Color3.fromRGB(42, 255, 122) })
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
    local footer = UI.label(root, "rscripts.net/@sakizu", nil, nil, nil, 18, {
        Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -24),
        Font = Enum.Font.Code, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextColor3 = Color3.fromRGB(150, 255, 185) })
    gui.Destroying:Connect(function() tween:Cancel() end)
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
end

function UI.cursor(startY)
    local c = { y = startY }
    function c:at(h, gap)
        local y = self.y
        self.y += h + (gap or 0)
        return y
    end
    return c
end

function UI.height(cursor, groupY, bottomPad)
    return groupY + cursor.y + bottomPad + 34
end

local PLACE_H, WAVE_H
local rootH = 514
local root = UI.frame(gui, 20, 90, 280, rootH,
    { BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 2, Active = true })
local rootScale = UI.new("UIScale", root)
local function fitScale()
    if not PLACE_H then return end
    local vp = gui.AbsoluteSize
    if vp.X > 0 and vp.Y > 0 then
        rootScale.Scale = math.clamp(math.min((vp.X - 16) / 280, (vp.Y - 16) / PLACE_H), 0.5, 1)
        local maxX = math.max(0, vp.X - 280 * rootScale.Scale)
        local maxY = math.max(0, vp.Y - rootH * rootScale.Scale)
        root.Position = UDim2.fromOffset(
            math.clamp(root.Position.X.Offset, 0, maxX),
            math.clamp(root.Position.Y.Offset, 0, maxY))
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

local iconBtn = UI.button(gui, 20, 90, 44, 44,
    { Name = "FloatIcon", BorderSizePixel = 2, Text = "S", TextSize = 20, Visible = false })
UI.frame(iconBtn, 0, 0, nil, 2, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE })

local conns = {}
local alive = true
local restoreWaveSettingsFn = nil
local CS, G = loadedCS, nil
local function refreshAccess()
    if not CS then
        local ok, res = pcall(function()
            local ps = LP:FindFirstChild("PlayerScripts")
            local client = ps and ps:FindFirstChild("PixelTDClient")
            local mod = client and client:FindFirstChild("ClientState")
            if not mod then return nil end
            return require(mod)
        end)
        if ok and type(res) == "table" then CS = res end
    end
    G = CS and CS.G or nil
    return CS, G
end

local markers = {}
local pathFnRef = { fn = nil, tbl = nil }
local pctBoxRef = nil
local function clearMarkers()
    for _, m in ipairs(markers) do pcall(function() m:Destroy() end) end
    markers = {}
end

closeBtn.Activated:Connect(function() gui:Destroy() end)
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
gui.Destroying:Connect(function()
    alive = false
    if restoreWaveSettingsFn then pcall(restoreWaveSettingsFn) end
    ST.save(true)
    clearMarkers()
    if pathFnRef.fn and pathFnRef.tbl then
        local idx = table.find(pathFnRef.tbl, pathFnRef.fn)
        if idx then table.remove(pathFnRef.tbl, idx) end
        pathFnRef.fn, pathFnRef.tbl = nil, nil
    end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    if genv.SAKIZU_APD == gui then genv.SAKIZU_APD = nil end
end)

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
makeDraggable(header, root)
makeDraggable(iconBtn, iconBtn)

local pctInit = tonumber(cfg.pct)
local pct = (pctInit and pctInit == pctInit) and math.clamp(math.floor(pctInit), 1, 100) or 50
local mode = (cfg.mode == "IN" or cfg.mode == "OUT") and cfg.mode or "BOTH"
local smartTrack = cfg.smartTrack == true
local smartTrackOffFn = nil
local smartTrackDirty = true
local slotNames = {}

local function loadoutIds()
    local ids = {}
    if CS and CS.ownedLoadout then
        local ok, res = pcall(function() return CS.ownedLoadout() end)
        if ok and type(res) == "table" then for _, id in ipairs(res) do table.insert(ids, id) end end
    elseif CS and CS.Data and type(CS.Data.equipped) == "table" then
        local order = type(CS.Data.equipOrder) == "table" and CS.Data.equipOrder or {}
        local seen = {}
        for _, id in ipairs(order) do
            if CS.Data.equipped[id] and not seen[id] then seen[id] = true table.insert(ids, id) end
        end
        local rest = {}
        for id, on in pairs(CS.Data.equipped) do if on and not seen[id] then table.insert(rest, id) end end
        table.sort(rest)
        for _, id in ipairs(rest) do table.insert(ids, id) end
    end
    while #ids > 6 do table.remove(ids) end
    return ids
end

local function heroName(id)
    if not id then return "-" end
    local tw = CS and CS.Towers and CS.Towers[id]
    local nm = tw and tw.stats and tw.stats.name
    if type(nm) == "string" and nm ~= "" then
        local cut = nm:gsub("%s*%b()", "")
        cut = cut:gsub("^%s+", ""):gsub("%s+$", "")
        if cut ~= "" then return cut end
        return nm
    end
    return id
end

local polyCache = { key = nil, pts = nil, area = 0 }
local function pathPolygon()
    if not CS or not CS.pathPos or type(CS.pathLen) ~= "number" or CS.pathLen <= 0 then return nil, 0 end
    local key = tostring(G and G.runMap) .. "|" .. tostring(CS.pathLen)
    if polyCache.key == key then return polyCache.pts, polyCache.area end
    local pts, area = {}, 0
    for i = 0, 160 do
        local px, py = CS.pathPos(CS.pathLen * i / 160)
        table.insert(pts, { x = px, y = py })
    end
    for i = 1, #pts do
        local a, b = pts[i], pts[i % #pts + 1]
        area += a.x * b.y - b.x * a.y
    end
    polyCache.key, polyCache.pts, polyCache.area = key, pts, math.abs(area) / 2
    return pts, polyCache.area
end
local function pointInPath(x, y)
    local pts, area = pathPolygon()
    if not pts or area < 300 then return nil end
    local inside = false
    for i = 1, #pts do
        local a, b = pts[i], pts[i % #pts + 1]
        if (a.y > y) ~= (b.y > y) then
            local xInt = a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x)
            if x < xInt then inside = not inside end
        end
    end
    return inside
end

local function drawMarkers()
    clearMarkers()
    if not alive then return end
    refreshAccess()
    if not alive then return end
    if not G or G.state ~= "playing" then return end
    if not CS or not CS.pathPos or type(CS.pathLen) ~= "number" or CS.pathLen <= 0 or not CS.overlayLayer or not CS.P then
        return
    end
    local len = CS.pathLen
    local cx, cy = CS.pathPos(len * pct / 100)
    local ax, ay = CS.pathPos(math.max(0, len * pct / 100 - 4))
    local bx, by = CS.pathPos(math.min(len, len * pct / 100 + 4))
    local tx, ty = bx - ax, by - ay
    local tl = math.sqrt(tx * tx + ty * ty)
    if tl < 0.001 then tx, ty, tl = 1, 0, 1 end
    tx, ty = tx / tl, ty / tl
    local nx, ny = -ty, tx
    local center = UI.label(CS.overlayLayer, tostring(pct), nil, nil, 24, 18, {
        AnchorPoint = Vector2.new(0.5, 0.5), TextSize = 11, Position = CS.P(cx, cy),
        BackgroundColor3 = RED, BackgroundTransparency = 0,
        BorderColor3 = WHITE, BorderSizePixel = 2, ZIndex = 33 })
    table.insert(markers, center)
    local gx, gy, gn = 0, 0, 0
    for i = 0, 40 do
        local px, py = CS.pathPos(len * i / 40)
        gx, gy, gn = gx + px, gy + py, gn + 1
    end
    gx, gy = gx / gn, gy / gn
    local insideSign = ((gx - cx) * nx + (gy - cy) * ny) >= 0 and 1 or -1
    local polyIn = pointInPath(cx + nx * 30, cy + ny * 30)
    if polyIn ~= nil then insideSign = polyIn and 1 or -1 end
    local function drawArrow(sign)
        local dx, dy = nx * sign, ny * sign
        local tri = UI.label(CS.overlayLayer, "\u{25B2}", nil, nil, 28, 28, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = CS.P(cx + dx * 11, cy + dy * 11),
            Rotation = math.deg(math.atan2(dy, dx)) + 90, TextSize = 24,
            TextStrokeTransparency = 0.3, ZIndex = 34 })
        table.insert(markers, tri)
    end
    if mode == "IN" or mode == "BOTH" then drawArrow(insideSign) end
    if mode == "OUT" or mode == "BOTH" then drawArrow(-insideSign) end
end

local placeGroup = UI.frame(root, 0, 34, 280, 446, { BackgroundTransparency = 1 })
local waveGroup = UI.frame(root, 0, 34, 280, 446, { BackgroundTransparency = 1, Visible = false })
local pc = UI.cursor(43)
local rowY = pc:at(24, 6)
local pctSlider = UI.slider(placeGroup, 74, rowY, 130, pct / 100,
    { conns = conns, input = UIS, scale = function() return rootScale.Scale end },
    function(rel)
        local newPct = math.clamp(math.floor(rel * 100 + 0.5), 1, 100)
        if newPct == pct then return nil end
        if smartTrackOffFn then smartTrackOffFn() end
        pct = newPct
        cfg.pct = pct
        if pctBoxRef then pctBoxRef.Text = tostring(pct) end
        drawMarkers()
        return pct / 100
    end)
local modeBtn = UI.button(placeGroup, 10, rowY, 56, 24, { Text = mode })
modeBtn.Activated:Connect(function()
    if mode == "BOTH" then mode = "IN" elseif mode == "IN" then mode = "OUT" else mode = "BOTH" end
    modeBtn.Text = mode
    cfg.mode = mode
    if smartTrack then smartTrackDirty = true end
    drawMarkers()
end)
pctBoxRef = UI.input(placeGroup, 214, rowY, 56, 24, { Text = tostring(pct) })
local pctBox = pctBoxRef
pctBox.FocusLost:Connect(function()
    local v = tonumber(pctBox.Text)
    if v and v == v then
        if smartTrackOffFn then smartTrackOffFn() end
        pct = math.clamp(math.floor(v + 0.5), 1, 100)
        cfg.pct = pct
        pctSlider.fill.Size = UDim2.fromScale(pct / 100, 1)
        pctSlider.knob.Position = UDim2.new(pct / 100, 0, 0.5, 0)
        drawMarkers()
    end
    pctBox.Text = tostring(pct)
end)
local setSmartTrack = UI.toggle(placeGroup, "SMART TRACK", pc:at(24, 8), smartTrack, {
    dimLabel = true,
    onSet = function(v) cfg.smartTrack = v end,
    onChange = function(v) smartTrack = v smartTrackDirty = true end })
smartTrackOffFn = function()
    if smartTrack then
        smartTrack = false
        setSmartTrack(false)
    end
end
UI.separator(placeGroup, pc:at(1, 9))
local autoPlace = cfg.autoPlace == true
UI.toggle(placeGroup, "AUTO PLACE", pc:at(24, 2), autoPlace, {
    scaleWidth = true,
    onSet = function(v) cfg.autoPlace = v end,
    onChange = function(v) autoPlace = v end })
local autoUpgrade = cfg.autoUpgrade == true
UI.toggle(placeGroup, "AUTO UPGRADE", pc:at(24, 2), autoUpgrade, {
    scaleWidth = true,
    onSet = function(v) cfg.autoUpgrade = v end,
    onChange = function(v) autoUpgrade = v end })
local autoAbility = cfg.autoAbility == true
UI.toggle(placeGroup, "AUTO ABILITY", pc:at(24, 8), autoAbility, {
    scaleWidth = true,
    onSet = function(v) cfg.autoAbility = v end,
    onChange = function(v) autoAbility = v end })
local abilityMode = cfg.abilityMode == "BOSS" and "BOSS" or "ANY"
UI.segmented(placeGroup, 18, pc:at(24, 8), 244, { "CAST READY", "BOSS ONLY" },
    abilityMode == "BOSS" and 2 or 1,
    function(i)
        abilityMode = i == 2 and "BOSS" or "ANY"
        cfg.abilityMode = abilityMode
    end)
UI.separator(placeGroup, pc:at(1, 5))
local smartPrio = cfg.smartPrio == true
local smartApplyFn = nil
UI.toggle(placeGroup, "SMART PRIORITY", pc:at(24, 2), smartPrio, {
    dimLabel = true,
    onSet = function(v) cfg.smartPrio = v end,
    onChange = function(v)
        smartPrio = v
        if smartApplyFn then smartApplyFn(true) end
    end })
local headY = pc:at(16, 2)
UI.label(placeGroup, "SLOT", 10, headY, 118, 16,
    { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
UI.label(placeGroup, "ABIL", 130, headY, 30, 16,
    { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GREY })
UI.label(placeGroup, "PLACE", 164, headY, 44, 16,
    { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GREY })
UI.label(placeGroup, "UPGRADE", 218, headY, 52, 16,
    { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GREY })
local placePrio, upgradePrio, slotLbls = {}, {}, {}
local abilityOff = {}
local abilityBoxes, abilityInners, slotHasAbility = {}, {}, {}
local placeBoxesRef, upgradeBoxesRef = {}, {}
local function prioColor(v)
    if v == 0 then return GREY end
    local t = math.clamp((v - 1) / 5, 0, 1)
    return Color3.fromHSV(t * 0.33, 0.85, 1)
end
local function prioBox(x, y, slot, store, cfgKey)
    local rawInit = tonumber(cfg[cfgKey .. slot])
    local init = (rawInit and rawInit == rawInit) and math.clamp(math.floor(rawInit), 0, 99) or slot
    local b = UI.input(placeGroup, x, y, 44, 22,
        { Text = tostring(init), TextColor3 = prioColor(init) })
    store[slot] = init
    b.FocusLost:Connect(function()
        if smartPrio then b.Text = tostring(store[slot]) return end
        local v = tonumber(b.Text)
        if v and v == v then
            store[slot] = math.clamp(math.floor(v + 0.5), 0, 99)
            cfg[cfgKey .. slot] = store[slot]
        end
        b.Text = tostring(store[slot])
        b.TextColor3 = prioColor(store[slot])
    end)
    return b
end
for slot = 1, 6 do
    local y = pc:at(24, 0)
    slotLbls[slot] = UI.label(placeGroup, slot .. "  NOT IN GAME", 10, y, 118, 22, {
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY,
        TextTruncate = Enum.TextTruncate.AtEnd })
    abilityOff[slot] = cfg["abilityOff" .. slot] == true
    local abBtn = UI.button(placeGroup, 130, y, 30, 22,
        { BackgroundTransparency = 1, BorderSizePixel = 0 })
    local abBox, abInner = UI.checkbox(abBtn, 6, 2, not abilityOff[slot])
    abilityBoxes[slot] = abBox
    abilityInners[slot] = abInner
    slotHasAbility[slot] = true
    abBtn.Activated:Connect(function()
        if not slotHasAbility[slot] then return end
        abilityOff[slot] = not abilityOff[slot]
        cfg["abilityOff" .. slot] = abilityOff[slot]
        abBox.BackgroundColor3 = abilityOff[slot] and DARK or WHITE
        abInner.Visible = not abilityOff[slot]
    end)
    placeBoxesRef[slot] = prioBox(164, y, slot, placePrio, "customPlacePrio")
    upgradeBoxesRef[slot] = prioBox(222, y, slot, upgradePrio, "customUpgradePrio")
end
UI.label(placeGroup, "PRIORITY: 1 FIRST, 0 SKIP", 10, pc:at(16, 0), nil, 16, {
    Size = UDim2.new(1, -20, 0, 16), TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GREY })
PLACE_H = UI.height(pc, 34, 5)
UI.footer(root, gui, function() return alive end)

local function parseNoSkipWaves(str)
    local set = {}
    if type(str) ~= "string" then return set end
    for token in string.gmatch(str .. ",", "([^,]*),") do
        local t = token:match("^%s*(.-)%s*$") or ""
        local a, b = t:match("^(%d+)%s*-%s*(%d+)$")
        if a then
            local lo = math.clamp(tonumber(a) or 1, 1, 999)
            local hi = math.clamp(tonumber(b) or 1, 1, 999)
            if lo > hi then lo, hi = hi, lo end
            hi = math.min(hi, lo + 199)
            for w = lo, hi do set[w] = true end
        else
            local n = t:match("^(%d+)$")
            if n then set[math.clamp(tonumber(n) or 1, 1, 999)] = true end
        end
    end
    return set
end
if type(cfg.noSkipWaves) ~= "string" then cfg.noSkipWaves = "" end
local noSkipSet = parseNoSkipWaves(cfg.noSkipWaves)

local waveToggleSetters = {}
local wc = UI.cursor(43)
local function waveToggle(text, y, cfgKey)
    waveToggleSetters[cfgKey] = UI.toggle(waveGroup, text, y, cfg[cfgKey] == true, {
        scaleWidth = true,
        onSet = function(v) cfg[cfgKey] = v end })
end
waveToggle("AUTO START", wc:at(24, 2), "waveAutoStart")
waveToggle("AUTO SKIP", wc:at(24, 2), "waveAutoSkip")
waveToggle("FAST SKIP", wc:at(24, 2), "fastSkip")
waveToggle("NO SKIP ON BOSS", wc:at(24, 8), "noSkipBoss")
local function waveInput(text, y, cfgKey, def, lo, hi)
    UI.label(waveGroup, text, 10, y, 190, 24, { TextXAlignment = Enum.TextXAlignment.Left })
    local raw = tonumber(cfg[cfgKey])
    local val = (raw and raw == raw) and math.clamp(math.floor(raw), lo, hi) or def
    local box = UI.input(waveGroup, 214, y, 56, 24, { Text = tostring(val) })
    box.FocusLost:Connect(function()
        local v = tonumber(box.Text)
        if v and v == v then
            val = math.clamp(math.floor(v + 0.5), lo, hi)
            cfg[cfgKey] = val
        end
        box.Text = tostring(val)
    end)
end
UI.label(waveGroup, "NO-SKIP WAVES", 10, wc:at(16, 4), 260, 16,
    { TextXAlignment = Enum.TextXAlignment.Left })
local nsBox = UI.input(waveGroup, 10, wc:at(24, 4), 260, 24, {
    BorderColor3 = GREY, Text = cfg.noSkipWaves,
    PlaceholderText = "EMPTY = SKIP ALL WAVES",
    TextXAlignment = Enum.TextXAlignment.Left })
UI.label(waveGroup, "EXAMPLE PER WAVE: 10,20,30", 10, wc:at(14, 0), 260, 14,
    { TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
UI.label(waveGroup, "IN RANGE: 10-15 OR 10-15,20-30", 10, wc:at(14, 8), 260, 14,
    { TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
nsBox.FocusLost:Connect(function()
    cfg.noSkipWaves = nsBox.Text
    noSkipSet = parseNoSkipWaves(cfg.noSkipWaves)
end)
UI.separator(waveGroup, wc:at(1, 11))
waveToggle("AUTO RETRY", wc:at(24, 8), "waveAutoRetry")

local retryDelay = tonumber(cfg.retryDelay)
retryDelay = (retryDelay and retryDelay == retryDelay) and math.clamp(math.floor(retryDelay * 2 + 0.5) / 2, 1.5, 5) or 2
cfg.retryDelay = retryDelay
local rdY = wc:at(24, 8)
UI.label(waveGroup, "RETRY DELAY", 10, rdY, 110, 24, { TextXAlignment = Enum.TextXAlignment.Left })
local rdVal = UI.label(waveGroup, string.format("%.1fs", retryDelay), 214, rdY, 56, 24, {
    BackgroundColor3 = DARK, BackgroundTransparency = 0, BorderColor3 = LINE, BorderSizePixel = 1 })
UI.slider(waveGroup, 124, rdY, 82, (retryDelay - 1.5) / 3.5,
    { conns = conns, input = UIS, scale = function() return rootScale.Scale end },
    function(rel)
        local idx = math.clamp(math.floor(rel * 7 + 0.5), 0, 7)
        local newDelay = 1.5 + idx * 0.5
        if newDelay == retryDelay then return nil end
        retryDelay = newDelay
        cfg.retryDelay = retryDelay
        rdVal.Text = string.format("%.1fs", retryDelay)
        return idx / 7
    end)
waveInput("RUN LIMIT (0 = INF)", wc:at(24, 0), "runLimit", 0, 0, 999)
WAVE_H = UI.height(wc, 34, 11)

local activeTab = cfg.tab == "WAVE" and "WAVE" or "PLACE"
local tabBtns = {}
local function tabBtn(text, x)
    local b = UI.button(root, x, 36, 126, 28, { Text = text, TextColor3 = GREY })
    tabBtns[text] = b
    return b
end
local function refreshTabs()
    for name, b in pairs(tabBtns) do
        local on = name == activeTab
        b.BackgroundColor3 = on and WHITE or DARK
        b.TextColor3 = on and Color3.fromRGB(10, 10, 10) or GREY
    end
    placeGroup.Visible = activeTab == "PLACE"
    waveGroup.Visible = activeTab == "WAVE"
    rootH = activeTab == "WAVE" and WAVE_H or PLACE_H
    root.Size = UDim2.fromOffset(280, rootH)
    fitScale()
end
tabBtn("PLACE", 10).Activated:Connect(function() activeTab = "PLACE" cfg.tab = activeTab refreshTabs() end)
tabBtn("WAVE", 144).Activated:Connect(function() activeTab = "WAVE" cfg.tab = activeTab refreshTabs() end)
refreshTabs()

local lastKey = nil
local function refreshSlots()
    fitScale()
    refreshAccess()
    if not alive then return end
    local ids = loadoutIds()
    local playing = G and G.state == "playing"
    local key = tostring(playing) .. "|" .. table.concat(ids, ",")
        .. "|" .. tostring(CS and CS.pathLen) .. "|" .. tostring(G and G.runMap)
        .. "|" .. tostring(G and G.runVariant)
        .. "|" .. tostring(CS and CS.Towers ~= nil) .. "|" .. tostring(CS and CS.overlayLayer ~= nil)
    if CS and type(CS.pathChanged) == "table" and not pathFnRef.fn then
        pathFnRef.fn = function() if alive then pcall(drawMarkers) end end
        pathFnRef.tbl = CS.pathChanged
        table.insert(CS.pathChanged, pathFnRef.fn)
    end
    if key ~= lastKey then
        lastKey = key
        slotNames = ids
        for i = 1, 6 do
            local txt = i .. "  " .. (playing and heroName(slotNames[i]) or "NOT IN GAME")
            slotLbls[i].Text = txt
            slotLbls[i].TextSize = #txt <= 16 and 12 or (#txt <= 21 and 10 or 9)
            slotLbls[i].TextColor3 = playing and WHITE or GREY
            local def = CS and CS.Towers and slotNames[i] and CS.Towers[slotNames[i]]
            slotHasAbility[i] = def ~= nil and ((def.stats and def.stats.ability ~= nil) or (def.look and def.look.liveAbility ~= nil))
            if abilityBoxes[i] then
                if slotHasAbility[i] then
                    abilityBoxes[i].BackgroundColor3 = abilityOff[i] and DARK or WHITE
                    abilityBoxes[i].BorderColor3 = Color3.fromRGB(120, 120, 120)
                    abilityInners[i].Visible = not abilityOff[i]
                else
                    abilityBoxes[i].BackgroundColor3 = DARK
                    abilityBoxes[i].BorderColor3 = Color3.fromRGB(70, 70, 70)
                    abilityInners[i].Visible = false
                end
            end
        end
        drawMarkers()
    end
end
task.spawn(function()
    while alive do
        pcall(refreshSlots)
        task.wait(0.5)
    end
end)

local function statsOf(id)
    local tw = CS and CS.Towers and id and CS.Towers[id]
    return tw and tw.stats or nil
end
local function maxRangeOf(st)
    local r = st and st.range or 0
    if st and type(st.upgradeStats) == "table" then
        for _, u in pairs(st.upgradeStats) do
            if type(u) == "table" and type(u.range) == "number" and u.range > r then r = u.range end
        end
    end
    return r
end
local function farmKind(st)
    if not st or not st.waveIncome then return nil end
    if st.gimmick and st.gimmick.discoverEvery then return "buff" end
    if st.bountyBonus then return "bounty" end
    return "income"
end
local function isDps(st) return st and not st.noAttack and not st.waveIncome end

local function sideMode()
    if mode == "BOTH" then return "BOTH" end
    if pointInPath(0, 0) == nil then return "BOTH" end
    return mode
end

local function localSideOk(x, y, gx, gy)
    local sm = sideMode()
    if sm == "BOTH" then return true end
    local polyIn = pointInPath(x, y)
    if polyIn ~= nil then return sm == "IN" and polyIn or sm == "OUT" and not polyIn end
    if not CS or not CS.pathPos or not CS.distToPath or type(CS.pathLen) ~= "number" then return true end
    local _, along = CS.distToPath(x, y)
    local px, py = CS.pathPos(along)
    local ax, ay = CS.pathPos(math.max(0, along - 4))
    local bx, by = CS.pathPos(math.min(CS.pathLen, along + 4))
    local tx, ty = bx - ax, by - ay
    local tl = math.sqrt(tx * tx + ty * ty)
    if tl < 0.001 then return true end
    local nx, ny = -ty / tl, tx / tl
    local inSign = ((gx - px) * nx + (gy - py) * ny) >= 0 and 1 or -1
    local dot = ((x - px) * nx + (y - py) * ny) * inSign
    return sm == "IN" and dot > 0 or sm == "OUT" and dot < 0
end

local function canPlaceStatic(x, y)
    if not CS or not CS.distToPath then return false end
    if x < 12 or (CS.VW or 480) - 12 < x or y < 36 or y > 216 then return false end
    if CS.placeZones then
        local inZone = false
        for _, z in ipairs(CS.placeZones) do
            if z[1] <= x and x <= z[3] and z[2] <= y and y <= z[4] then inZone = true break end
        end
        if not inZone then return false end
    end
    if CS.distToPath(x, y) < ((CS.Config and CS.Config.PathHalfWidth) or 14) + 7 then return false end
    if CS.GATE_X and CS.GATE_Y and (x - CS.GATE_X) ^ 2 + (y - CS.GATE_Y) ^ 2 < 676 then return false end
    return true
end

local planKey, planSpots = nil, {}
local lastBossSell = 0
local function buildPlan(ids)
    planSpots = {}
    if not CS or not CS.pathPos or type(CS.pathLen) ~= "number" or CS.pathLen <= 0 or not CS.canPlace then return end
    local len = CS.pathLen
    local cd = len * pct / 100
    local cx, cy = CS.pathPos(cd)
    local ax, ay = CS.pathPos(math.max(0, cd - 4))
    local bx, by = CS.pathPos(math.min(len, cd + 4))
    local tx, ty = bx - ax, by - ay
    local tl = math.sqrt(tx * tx + ty * ty)
    if tl < 0.001 then tx, ty, tl = 1, 0, 1 end
    tx, ty = tx / tl, ty / tl
    local nx, ny = -ty, tx
    local gx, gy = 0, 0
    for i = 0, 40 do local px, py = CS.pathPos(len * i / 40) gx, gy = gx + px, gy + py end
    gx, gy = gx / 41, gy / 41
    local insideSign = ((gx - cx) * nx + (gy - cy) * ny) >= 0 and 1 or -1
    local samples = {}
    for i = 0, 120 do
        local d = len * i / 120
        local px, py = CS.pathPos(d)
        local w = 1 - math.min(1, math.abs(d - cd) / math.max(1, len * 0.20)) * 0.5
        table.insert(samples, { x = px, y = py, w = w })
    end
    local cands, candSeen = {}, {}
    local sm = sideMode()
    local function genCands(tMax, nMax, dcMax)
        for tOff = -tMax, tMax, 6 do
            for _, sign in ipairs({ insideSign, -insideSign }) do
                if sm == "BOTH" or (sm == "IN" and sign == insideSign) or (sm == "OUT" and sign == -insideSign) then
                    for nOff = 21, nMax, 6 do
                        local x = math.floor(cx + tx * tOff + nx * sign * nOff + 0.5)
                        local y = math.floor(cy + ty * tOff + ny * sign * nOff + 0.5)
                        local k = x .. "," .. y
                        local dc = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
                        if dc <= dcMax and not candSeen[k] and canPlaceStatic(x, y) and localSideOk(x, y, gx, gy) then
                            candSeen[k] = true
                            table.insert(cands, { x = x, y = y, dc = dc })
                        end
                    end
                end
            end
        end
    end
    genCands(54, 63, 80)
    if #cands < 18 then genCands(84, 69, 95) end
    local covered = {}
    local function coverage(c, range)
        local s, r2 = 0, range * range
        for _, p in ipairs(samples) do
            if (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 <= r2 then s += p.w end
        end
        return s
    end
    local function exposure(c, range)
        local s, r2 = 0, range * range
        for i, p in ipairs(samples) do
            if (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 <= r2 then
                s += p.w * (covered[i] and 0.35 or 1)
            end
        end
        return s
    end
    local function markCovered(c, range)
        local r2 = range * range
        for i, p in ipairs(samples) do
            if (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 <= r2 then covered[i] = true end
        end
    end
    local taken = {}
    local function pick(scoreFn, filterFn)
        local best, bestScore = nil, -math.huge
        for _, c in ipairs(cands) do
            local ok = true
            for _, t in ipairs(taken) do
                if (t.x - c.x) ^ 2 + (t.y - c.y) ^ 2 < 256 then ok = false break end
            end
            if ok and filterFn and not filterFn(c) then ok = false end
            if ok then
                local s = scoreFn(c)
                if s > bestScore then best, bestScore = c, s end
            end
        end
        if best then table.insert(taken, best) end
        return best
    end
    local order = {}
    for slot, id in ipairs(ids) do
        local st = statsOf(id)
        local kind = farmKind(st)
        local rank = kind == "buff" and 1 or kind == "bounty" and 2 or isDps(st) and 3 or 4
        table.insert(order, { slot = slot, id = id, st = st, kind = kind, rank = rank })
    end
    table.sort(order, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.rank == 3 then
            local ra, rb = (a.st and a.st.range) or 999, (b.st and b.st.range) or 999
            if ra ~= rb then return ra < rb end
        end
        return (placePrio[a.slot] or a.slot) < (placePrio[b.slot] or b.slot)
    end)
    local buffSpot, buffRange, bountySpot, bountyRange = nil, 0, nil, 0
    for _, e in ipairs(order) do
        if e.st and (placePrio[e.slot] or e.slot) > 0 then
            local mr = maxRangeOf(e.st)
            local spot
            if e.kind == "buff" then
                spot = pick(function(c) return coverage(c, mr) * 2 - c.dc * 3 end)
                buffSpot, buffRange = spot, e.st.range or mr
            elseif e.kind == "bounty" then
                spot = pick(function(c) return coverage(c, e.st.range or mr) * 10 + coverage(c, mr) * 2 - c.dc end)
                bountySpot, bountyRange = spot, e.st.range or mr
            elseif isDps(e.st) then
                local baseRange = e.st.range or mr
                local splash = (e.st.splashRadius or 0) > 0
                spot = pick(function(c)
                    local exp = exposure(c, baseRange)
                    local s = exp * 10 + coverage(c, mr) * 1.5 - c.dc * 1.2
                    if splash then s += exp * 3 end
                    if buffSpot and (buffSpot.x - c.x) ^ 2 + (buffSpot.y - c.y) ^ 2 <= buffRange * buffRange then s += 60 end
                    if bountySpot then
                        local both, r2, br2 = 0, baseRange * baseRange, bountyRange * bountyRange
                        for _, p in ipairs(samples) do
                            if (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 <= r2
                                and (p.x - bountySpot.x) ^ 2 + (p.y - bountySpot.y) ^ 2 <= br2 then
                                both += p.w
                            end
                        end
                        s += both * 6
                    end
                    return s
                end, function(c) return exposure(c, baseRange) > 0 end)
                if not spot then
                    spot = pick(function(c) return coverage(c, baseRange) * 10 - c.dc end)
                end
                if spot then markCovered(spot, baseRange) end
            else
                spot = pick(function(c) return -c.dc end)
            end
            planSpots[e.slot] = spot
        end
    end
end

local function placedCount(id)
    local n = 0
    for _, tw in ipairs(G.towers or {}) do
        if tw.id == id and not tw.minion and not tw.remote then n += 1 end
    end
    return n
end
local function placeCostOf(id, st)
    if CS.placeCost then
        local ok, v = pcall(function() return CS.placeCost(id, st) end)
        if ok and type(v) == "number" and v == v then return v end
    end
    return st.cost or math.huge
end

local function staticBossAnchor()
    local best, bestHp = nil, -1
    for _, e in ipairs((G and G.enemies) or {}) do
        if e.isBoss and e.alive ~= false and (e.hp or 1) > 0 and (e.static or (e.def and e.def.speed == 0)) and e.x and e.y and (e.hp or 0) > bestHp then
            best, bestHp = e, e.hp or 0
        end
    end
    if best then return best.x, best.y end
    return nil
end

local function anchorSpot(st, bx, by)
    local rng = st.range or 60
    local best, bd = nil, math.huge
    for dx = -96, 96, 6 do for dy = -96, 96, 6 do
        local x, y = math.floor(bx + dx + 0.5), math.floor(by + dy + 0.5)
        local d2 = dx * dx + dy * dy
        if d2 <= rng * rng and d2 < bd and CS.canPlace(x, y, true) and localSideOk(x, y, bx, by)
            and not (st.requiresHill and CS.isOnHill and not CS.isOnHill(x, y)) then
            best, bd = { x = x, y = y }, d2
        end
    end end
    return best
end

local function tryAutoPlace(ids)
    if not autoPlace or G.placing or not CS.startPlacing or not CS.tryPlace then return false end
    local prioKey = {}
    for i = 1, 6 do prioKey[i] = placePrio[i] or i end
    local key = pct .. "|" .. mode .. "|" .. table.concat(ids, ",") .. "|" .. table.concat(prioKey, ",") .. "|" .. tostring(G.runMap) .. "|" .. tostring(CS.pathLen)
    if key ~= planKey then
        planKey = key
        if #(G.towers or {}) == 0 then buildPlan(ids) end
    end
    local entries, dpsPlaced, farmWaiting = {}, 0, nil
    for slot, id in ipairs(ids) do
        local st = statsOf(id)
        if st and (placePrio[slot] or slot) > 0 then
            local maxP = (CS.maxPlacedFor and CS.maxPlacedFor(id)) or st.maxPlaced or 1
            local n = placedCount(id)
            local e = { slot = slot, id = id, st = st, kind = farmKind(st), cost = placeCostOf(id, st), n = n, maxP = maxP }
            table.insert(entries, e)
            if isDps(st) and n > 0 then dpsPlaced += 1 end
            if e.kind and n == 0 and (not farmWaiting or (placePrio[slot] or slot) < (placePrio[farmWaiting.slot] or farmWaiting.slot)) then farmWaiting = e end
        end
    end
    local function doPlace(e)
        local spot = planSpots[e.slot]
        local bx, by = staticBossAnchor()
        if bx and isDps(e.st) then
            local bs = anchorSpot(e.st, bx, by)
            if bs then spot = bs end
        end
        if (e.n > 0 and not bx) or not spot or not CS.canPlace(spot.x, spot.y, true) then
            local cd = CS.pathLen * pct / 100
            local cx, cy = CS.pathPos(cd)
            local best, bd = nil, math.huge
            local fax, fay = CS.pathPos(math.max(0, cd - 4))
            local fbx, fby = CS.pathPos(math.min(CS.pathLen, cd + 4))
            local ftx, fty = fbx - fax, fby - fay
            local ftl = math.sqrt(ftx * ftx + fty * fty)
            if ftl < 0.001 then ftx, fty, ftl = 1, 0, 1 end
            local fnx, fny = -fty / ftl, ftx / ftl
            local fgx, fgy = 0, 0
            for i = 0, 40 do local px, py = CS.pathPos(CS.pathLen * i / 40) fgx, fgy = fgx + px, fgy + py end
            local fIn = ((fgx / 41 - cx) * fnx + (fgy / 41 - cy) * fny) >= 0 and 1 or -1
            local baseRange = isDps(e.st) and (e.st.range or 0) or nil
            local bestTouch, bdTouch = nil, math.huge
            for dx = -72, 72, 6 do for dy = -72, 72, 6 do
                local x, y = math.floor(cx + dx + 0.5), math.floor(cy + dy + 0.5)
                local side = (dx * fnx + dy * fny) * fIn
                local fsm = sideMode()
                local sideOk = fsm == "BOTH" or (fsm == "IN" and side > 0) or (fsm == "OUT" and side < 0)
                if sideOk and dx * dx + dy * dy <= 85 * 85 and CS.canPlace(x, y, true) and localSideOk(x, y, fgx / 41, fgy / 41) then
                    local d = dx * dx + dy * dy
                    if d < bd then best, bd = { x = x, y = y }, d end
                    if baseRange and CS.distToPath and CS.distToPath(x, y) <= baseRange and d < bdTouch then
                        bestTouch, bdTouch = { x = x, y = y }, d
                    end
                end
            end end
            spot = bestTouch or best
        end
        if not spot then return false end
        CS.startPlacing(e.id)
        if not G.placing then return false end
        local before = placedCount(e.id)
        CS.tryPlace(spot.x, spot.y)
        if G.placing and CS.cancelPlacing then CS.cancelPlacing() end
        return placedCount(e.id) > before
    end
    local bx0, by0 = staticBossAnchor()
    if bx0 then
        local dpsTotal, dpsIn = 0, 0
        for _, tw in ipairs(G.towers or {}) do
            local st = statsOf(tw.id)
            if isDps(st) and tw.x and tw.y and not tw.minion and not tw.remote then
                dpsTotal += 1
                local rng = tw.range or st.range or 0
                if (tw.x - bx0) ^ 2 + (tw.y - by0) ^ 2 <= rng * rng then dpsIn += 1 end
            end
        end
        if dpsTotal > 0 and dpsIn < math.ceil(dpsTotal / 2) then
            local cand = nil
            for _, e in ipairs(entries) do
                if isDps(e.st) and e.n < e.maxP and G.money >= e.cost and anchorSpot(e.st, bx0, by0) and (not cand or e.cost < cand.cost) then cand = e end
            end
            if cand and doPlace(cand) then return true end
            if CS.sellTower and os.clock() - (lastBossSell or 0) > 5 then
                local victim = nil
                for _, tw in ipairs(G.towers or {}) do
                    local st = statsOf(tw.id)
                    local twRng = tw.range or (st and st.range) or 0
                    if isDps(st) and tw.serial and not tw.minion and not tw.remote and not tw.companionOf and not tw.subtower
                        and tw.x and (tw.x - bx0) ^ 2 + (tw.y - by0) ^ 2 > twRng * twRng then
                        local cost = placeCostOf(tw.id, st)
                        local refund = math.floor((tw.spent or 0) * 0.6)
                        if G.money + refund >= cost and (not victim or (tw.spent or 0) < (victim.spent or 0)) then
                            if anchorSpot(st, bx0, by0) then victim = tw end
                        end
                    end
                end
                if victim then
                    local before = placedCount(victim.id)
                    lastBossSell = os.clock()
                    CS.sellTower(victim)
                    if placedCount(victim.id) < before then return true end
                end
            end
        end
    end
    if dpsPlaced == 0 then
        local best = nil
        for _, e in ipairs(entries) do
            if isDps(e.st) and e.n == 0 and G.money >= e.cost and (not best or e.cost < best.cost) then best = e end
        end
        if best then return doPlace(best) end
        if farmWaiting and G.money >= farmWaiting.cost then return doPlace(farmWaiting) end
        return false
    end
    if farmWaiting and G.money >= farmWaiting.cost then return doPlace(farmWaiting) end
    local firsts = {}
    for _, e in ipairs(entries) do if e.n == 0 then table.insert(firsts, e) end end
    table.sort(firsts, function(a, b) return (placePrio[a.slot] or a.slot) < (placePrio[b.slot] or b.slot) end)
    for _, e in ipairs(firsts) do
        if G.money >= e.cost then
            if not (farmWaiting and e ~= farmWaiting and G.money - e.cost < farmWaiting.cost) then
                return doPlace(e)
            end
        end
    end
    if #firsts > 0 then return false end
    local extras = {}
    for _, e in ipairs(entries) do if e.n < e.maxP then table.insert(extras, e) end end
    table.sort(extras, function(a, b) return (placePrio[a.slot] or a.slot) < (placePrio[b.slot] or b.slot) end)
    for _, e in ipairs(extras) do
        if G.money >= e.cost * 2 then return doPlace(e) end
    end
    return false
end

local function tryAutoUpgrade(ids)
    if not autoUpgrade or not CS.upgradeUnit or not CS.upgradeCost then return end
    local slotOf = {}
    for slot, id in ipairs(ids) do slotOf[id] = slot end
    local reserve = 0
    if autoPlace then
        for slot, id in ipairs(ids) do
            local st = statsOf(id)
            if st and (placePrio[slot] or slot) > 0 and placedCount(id) == 0 then
                reserve = math.max(reserve, placeCostOf(id, st))
            end
        end
        if reserve > 0 and G.money < reserve then return end
    end
    local totalWaves = 30
    if CS.Config and CS.Config.waveCount then
        local ok, v = pcall(function() return CS.Config.waveCount(G.runMode, G.runMap, G.runAct, G.runVariant) end)
        if ok and type(v) == "number" and v > 0 then totalWaves = v end
    end
    local wavesLeft = math.max(0, totalWaves - (G.wave or 0))
    local best, bestScore = nil, -math.huge
    for _, tw in ipairs(G.towers or {}) do
        local slot = slotOf[tw.id]
        if slot and tw.serial and not tw.minion and not tw.remote and not tw.companionOf and not tw.subtower
            and not (tw.def and tw.def.selfUpgrade) and (upgradePrio[slot] or slot) > 0 then
            local ok, cost = pcall(function() return CS.upgradeCost(tw) end)
            if ok and type(cost) == "number" and cost == cost and cost > 0 and G.money - cost >= reserve then
                local st = statsOf(tw.id)
                local score = 1000 - (upgradePrio[slot] or slot) * 10 - ((tw.level or 1) - 1) * 40
                local abx, aby = staticBossAnchor()
                if abx and tw.x and tw.y then
                    local rng = tw.range or (st and st.range) or 0
                    local bd2 = (tw.x - abx) ^ 2 + (tw.y - aby) ^ 2
                    if bd2 <= rng * rng then score += 3000
                    elseif st and bd2 <= maxRangeOf(st) ^ 2 then score += 2500 end
                end
                if st and st.waveIncome and st.waveIncome[tw.level] and st.waveIncome[tw.level + 1] then
                    local gain = st.waveIncome[tw.level + 1] - st.waveIncome[tw.level]
                    local payback = cost / math.max(1, gain)
                    if payback <= wavesLeft then score += 5000 - payback * 100 end
                end
                if score > bestScore then best, bestScore = tw, score end
            end
        end
    end
    if best then CS.upgradeUnit(best) end
end

local function tryAutoAbility()
    if not autoAbility or not CS.useAbility or not CS.abilityOf then return end
    local enemies = G.enemies or {}
    if #enemies == 0 then return end
    if abilityMode == "BOSS" then
        local hasBoss = false
        for _, e in ipairs(enemies) do if e.isBoss then hasBoss = true break end end
        if not hasBoss then return end
    end
    local slotOf = {}
    for i, id in ipairs(loadoutIds()) do slotOf[id] = i end
    local done = {}
    for _, tw in ipairs(G.towers or {}) do
        if tw.serial and not tw.minion and not tw.remote and not tw.companionOf and not tw.subtower
            and tw.look and tw.look.ability and not abilityOff[slotOf[tw.id] or 0] then
            local ok, ab = pcall(function() return CS.abilityOf(tw) end)
            local grp = ok and ab and (ab.group or tw.id) or tw.id
            if not done[grp] then
                local cd = G.abilityCd and G.abilityCd[grp]
                if not cd or cd <= 0 then
                    local bok, blocked = pcall(function() return tw.look.abilityBlocked and tw.look.abilityBlocked(tw, CS) end)
                    if not bok then blocked = nil end
                    if not blocked then
                        if CS.useAbility(tw) == true then done[grp] = true end
                    end
                end
            end
        end
    end
end

local lastTrackKey = nil
local function applySmartTrack()
    if not smartTrack or not G or G.state ~= "playing" or not CS or not CS.pathPos or type(CS.pathLen) ~= "number" or CS.pathLen <= 0 or not CS.canPlace then return end
    local ids = loadoutIds()
    local tkey = tostring(G.runMap) .. "|" .. tostring(G.runVariant) .. "|" .. tostring(CS.pathLen) .. "|" .. table.concat(ids, ",") .. "|" .. mode
    if tkey == lastTrackKey and not smartTrackDirty then return end
    local len = CS.pathLen
    local samples = {}
    for i = 0, 60 do
        local px, py = CS.pathPos(len * i / 60)
        table.insert(samples, { x = px, y = py })
    end
    local gx, gy = 0, 0
    for i = 0, 40 do local px, py = CS.pathPos(len * i / 40) gx, gy = gx + px, gy + py end
    gx, gy = gx / 41, gy / 41
    local heroes = {}
    for _, id in ipairs(ids) do
        local st = statsOf(id)
        if st then
            local dps = (st.damage or 0) / math.max(0.1, st.cooldown or 1)
            local buffMult = (st.gimmick and st.gimmick.discoverDmg) or 1.5
            local bountyMult = (st.bountyBonus and st.bountyBonus.inRange) or 1.2
            table.insert(heroes, { id = id, st = st, dps = dps, range = st.range or 60, kind = farmKind(st), buffMult = buffMult, bountyMult = bountyMult })
        end
    end
    if #heroes < #ids then return end
    local function scorePct(p, m)
        local cd = len * p / 100
        local cx, cy = CS.pathPos(cd)
        local ax, ay = CS.pathPos(math.max(0, cd - 4))
        local bx, by = CS.pathPos(math.min(len, cd + 4))
        local tx, ty = bx - ax, by - ay
        local tl = math.sqrt(tx * tx + ty * ty)
        if tl < 0.001 then tx, ty, tl = 1, 0, 1 end
        tx, ty = tx / tl, ty / tl
        local nx, ny = -ty, tx
        local inSign = ((gx - cx) * nx + (gy - cy) * ny) >= 0 and 1 or -1
        local cands = {}
        for tOff = -54, 54, 12 do
            for _, sign in ipairs({ inSign, -inSign }) do
                if m == "BOTH" or (m == "IN" and sign == inSign) or (m == "OUT" and sign == -inSign) then
                    for nOff = 21, 63, 12 do
                        local x = math.floor(cx + tx * tOff + nx * sign * nOff + 0.5)
                        local y = math.floor(cy + ty * tOff + ny * sign * nOff + 0.5)
                        local polyIn = pointInPath(x, y)
                        local sideOk = m == "BOTH" or polyIn == nil or (m == "IN" and polyIn) or (m == "OUT" and not polyIn)
                        local dc = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
                        if dc <= 80 and sideOk and canPlaceStatic(x, y) then
                            table.insert(cands, { x = x, y = y, dc = dc })
                        end
                    end
                end
            end
        end
        if #cands == 0 then return -math.huge end
        local function exposure(c, range, covered)
            local n = 0
            for i, sp in ipairs(samples) do
                if (sp.x - c.x) ^ 2 + (sp.y - c.y) ^ 2 <= range * range then
                    n += (covered and covered[i]) and 0.35 or 1
                end
            end
            return n
        end
        local used, covered = {}, {}
        local function pick(scoreFn)
            local best, bestS = nil, -math.huge
            for _, c in ipairs(cands) do
                local ok = true
                for _, u in ipairs(used) do
                    if (c.x - u.x) ^ 2 + (c.y - u.y) ^ 2 < 16 * 16 then ok = false break end
                end
                if ok then
                    local s = scoreFn(c)
                    if s > bestS then best, bestS = c, s end
                end
            end
            if best then table.insert(used, best) end
            return best
        end
        local buffSpot, buffRange, buffMult, bountySpot, bountyRange, bountyMult = nil, 0, 1.5, nil, 0, 1.2
        for _, h in ipairs(heroes) do
            if h.kind == "buff" then
                buffRange, buffMult = h.range, h.buffMult
                buffSpot = pick(function(c)
                    local n = 0
                    for _, o in ipairs(cands) do
                        if (o.x - c.x) ^ 2 + (o.y - c.y) ^ 2 <= buffRange * buffRange then n += 1 end
                    end
                    return n * 10 - c.dc * 0.1
                end)
            elseif h.kind == "bounty" then
                bountyRange, bountyMult = h.range, h.bountyMult
                bountySpot = pick(function(c) return exposure(c, bountyRange) * 10 - c.dc * 0.1 end)
            end
        end
        local dpsHeroes = {}
        for _, h in ipairs(heroes) do if isDps(h.st) then table.insert(dpsHeroes, h) end end
        table.sort(dpsHeroes, function(a, b) return a.range < b.range end)
        local total = 0
        for _, h in ipairs(dpsHeroes) do
            local spot = pick(function(c)
                local ex = exposure(c, h.range, covered)
                local s = h.dps * ex
                if buffSpot and (c.x - buffSpot.x) ^ 2 + (c.y - buffSpot.y) ^ 2 <= buffRange * buffRange then s = s * buffMult end
                if bountySpot and (c.x - bountySpot.x) ^ 2 + (c.y - bountySpot.y) ^ 2 <= bountyRange * bountyRange then s = s * bountyMult end
                return s - c.dc
            end)
            if spot then
                local ex = exposure(spot, h.range, covered)
                local s = h.dps * ex
                if buffSpot and (spot.x - buffSpot.x) ^ 2 + (spot.y - buffSpot.y) ^ 2 <= buffRange * buffRange then s = s * buffMult end
                if bountySpot and (spot.x - bountySpot.x) ^ 2 + (spot.y - bountySpot.y) ^ 2 <= bountyRange * bountyRange then s = s * bountyMult end
                total += s
                for i, sp in ipairs(samples) do
                    if (sp.x - spot.x) ^ 2 + (sp.y - spot.y) ^ 2 <= h.range * h.range then covered[i] = true end
                end
            else
                total -= h.dps * 10
            end
        end
        return total
    end
    local bestP, bestS = pct, -math.huge
    for p = 5, 95, 5 do
        local s = scorePct(p, mode)
        if s > bestS then bestP, bestS = p, s end
    end
    for p = math.max(1, bestP - 4), math.min(100, bestP + 4) do
        local s = scorePct(p, mode)
        if s > bestS then bestP, bestS = p, s end
    end
    if bestS == -math.huge then return end
    lastTrackKey = tkey
    smartTrackDirty = false
    if bestP ~= pct then
        pct = bestP
        cfg.pct = pct
        pctSlider.fill.Size = UDim2.fromScale(pct / 100, 1)
        pctSlider.knob.Position = UDim2.new(pct / 100, 0, 0.5, 0)
        if pctBoxRef then pctBoxRef.Text = tostring(pct) end
    end
    drawMarkers()
end

local lastSmartKey = nil
local function applySmartPriority(force)
    local ids = loadoutIds()
    local skey = tostring(smartPrio) .. "|" .. table.concat(ids, ",") .. "|" .. tostring(CS and CS.Towers ~= nil)
    if not force and skey == lastSmartKey then return end
    lastSmartKey = skey
    if not smartPrio then
        for slot = 1, 6 do
            local rp = tonumber(cfg["customPlacePrio" .. slot])
            local ru = tonumber(cfg["customUpgradePrio" .. slot])
            placePrio[slot] = (rp and rp == rp) and math.clamp(math.floor(rp), 0, 99) or slot
            upgradePrio[slot] = (ru and ru == ru) and math.clamp(math.floor(ru), 0, 99) or slot
            if placeBoxesRef[slot] then
                placeBoxesRef[slot].Text = tostring(placePrio[slot])
                placeBoxesRef[slot].TextColor3 = prioColor(placePrio[slot])
                placeBoxesRef[slot].TextEditable = true
            end
            if upgradeBoxesRef[slot] then
                upgradeBoxesRef[slot].Text = tostring(upgradePrio[slot])
                upgradeBoxesRef[slot].TextColor3 = prioColor(upgradePrio[slot])
                upgradeBoxesRef[slot].TextEditable = true
            end
        end
        return
    end
    if #ids == 0 then lastSmartKey = nil return end
    local entries = {}
    for slot, id in ipairs(ids) do
        local st = statsOf(id)
        if st then
            local dps = (st.damage or 0) / math.max(0.01, st.cooldown or 1)
            table.insert(entries, { slot = slot, id = id, st = st, kind = farmKind(st), dps = dps, cost = st.cost or 0 })
        end
    end
    if #entries < #ids then lastSmartKey = nil return end
    local starter = nil
    for _, e in ipairs(entries) do
        if isDps(e.st) and (not starter or e.cost < starter.cost) then starter = e end
    end
    local placeOrder = {}
    for _, e in ipairs(entries) do table.insert(placeOrder, e) end
    table.sort(placeOrder, function(a, b)
        local ra = a == starter and 1 or a.kind and 2 or isDps(a.st) and 3 or 4
        local rb = b == starter and 1 or b.kind and 2 or isDps(b.st) and 3 or 4
        if ra ~= rb then return ra < rb end
        if ra == 2 then
            local ia = a.st.waveIncome[#a.st.waveIncome] or 0
            local ib = b.st.waveIncome[#b.st.waveIncome] or 0
            if ia ~= ib then return ia > ib end
        end
        local va, vb = a.dps / math.max(1, a.cost), b.dps / math.max(1, b.cost)
        if va ~= vb then return va > vb end
        return a.slot < b.slot
    end)
    local upOrder = {}
    for _, e in ipairs(entries) do table.insert(upOrder, e) end
    table.sort(upOrder, function(a, b)
        local ra = a.kind and 1 or isDps(a.st) and 2 or 3
        local rb = b.kind and 1 or isDps(b.st) and 2 or 3
        if ra ~= rb then return ra < rb end
        if ra == 1 then
            local ga = ((a.st.waveIncome[2] or 0) - (a.st.waveIncome[1] or 0)) / math.max(1, (a.st.upgradeCosts and a.st.upgradeCosts[1]) or 1)
            local gb = ((b.st.waveIncome[2] or 0) - (b.st.waveIncome[1] or 0)) / math.max(1, (b.st.upgradeCosts and b.st.upgradeCosts[1]) or 1)
            if ga ~= gb then return ga > gb end
        end
        if a.dps ~= b.dps then return a.dps > b.dps end
        return a.slot < b.slot
    end)
    for rank, e in ipairs(placeOrder) do placePrio[e.slot] = rank end
    for rank, e in ipairs(upOrder) do upgradePrio[e.slot] = rank end
    for slot = 1, 6 do
        if placeBoxesRef[slot] then
            placeBoxesRef[slot].Text = tostring(placePrio[slot] or slot)
            placeBoxesRef[slot].TextColor3 = prioColor(placePrio[slot] or slot)
            placeBoxesRef[slot].TextEditable = false
        end
        if upgradeBoxesRef[slot] then
            upgradeBoxesRef[slot].Text = tostring(upgradePrio[slot] or slot)
            upgradeBoxesRef[slot].TextColor3 = prioColor(upgradePrio[slot] or slot)
            upgradeBoxesRef[slot].TextEditable = false
        end
    end
end
smartApplyFn = applySmartPriority

local waveSync = { appliedStart = nil, lastOfficialStart = nil, takeover = false, before = nil }
local function officialSetting(key)
    if CS and type(CS.Data) == "table" and type(CS.Data.settings) == "table" then
        return CS.Data.settings[key] == true
    end
    return nil
end
local waveGuestStartAskedAt = 0
local waveGuestSkipAskedKey = nil
local function bossBlockReason()
    if cfg.noSkipBoss ~= true then return nil end
    for _, e in ipairs(G.enemies or {}) do
        if type(e) == "table" and e.isBoss and (tonumber(e.hp) or 0) > 0 and e.alive ~= false then
            return "boss-live:" .. tostring(e.kind)
        end
    end
    if type(G.queue) == "table" then
        local from = math.max(1, math.floor(tonumber(G.spawnIdx) or 1))
        for i = from, #G.queue do
            local q = G.queue[i]
            local kind = type(q) == "table" and q.kind or nil
            local mob = kind and CS and CS.Mobs and CS.Mobs[kind]
            if (type(q) == "table" and q.isBoss) or (mob and mob.isBoss) then
                return "boss-queue:" .. tostring(kind)
            end
        end
    end
    return nil
end
local function finalWave()
    local gameCfg = CS and CS.Config
    if gameCfg and gameCfg.waveCount then
        local ok, n = pcall(function() return gameCfg.waveCount(G.runMode, G.runMap, G.runAct, G.runVariant) end)
        if ok and type(n) == "number" then return n end
    end
    if gameCfg and type(gameCfg.Waves) == "table" then return #gameCfg.Waves end
    return nil
end
local function syncWaveSettings()
    if not CS then return end
    local officialStart = officialSetting("autoStart")
    if officialStart ~= nil and waveSync.lastOfficialStart ~= nil
        and officialStart ~= waveSync.lastOfficialStart
        and officialStart ~= (cfg.waveAutoStart == true) then
        if waveToggleSetters.waveAutoStart then waveToggleSetters.waveAutoStart(officialStart) end
        waveSync.appliedStart = officialStart
    end
    local wantStart = cfg.waveAutoStart == true
    if waveSync.appliedStart == nil and not wantStart and officialStart ~= nil then
        if waveToggleSetters.waveAutoStart then waveToggleSetters.waveAutoStart(officialStart) end
        waveSync.appliedStart = officialStart
        wantStart = officialStart
    end
    if wantStart ~= waveSync.appliedStart and not (waveSync.appliedStart == nil and not wantStart and officialStart == nil) then
        if CS.setAutoStart and pcall(CS.setAutoStart, wantStart) then
            waveSync.appliedStart = wantStart
        end
    end
    waveSync.lastOfficialStart = officialSetting("autoStart")
    local wantSkip = cfg.waveAutoSkip == true
    if wantSkip and not waveSync.takeover then
        local before = officialSetting("autoSkip")
        if CS.setAutoSkip and pcall(CS.setAutoSkip, false) then
            waveSync.before = before == true
            waveSync.takeover = true
        end
    elseif wantSkip and waveSync.takeover then
        if officialSetting("autoSkip") == true then
            pcall(CS.setAutoSkip, false)
        end
    elseif not wantSkip and waveSync.takeover then
        if CS.setAutoSkip and pcall(CS.setAutoSkip, waveSync.before == true) then
            waveSync.takeover = false
            waveSync.before = nil
        end
    end
end
restoreWaveSettingsFn = function()
    refreshAccess()
    if waveSync.takeover and CS and CS.setAutoSkip then
        pcall(CS.setAutoSkip, waveSync.before == true)
        waveSync.takeover = false
        waveSync.before = nil
    end
end
local function tryWaveControls()
    syncWaveSettings()
    if not CS or not G or G.state ~= "playing" or G.tutorial or G.runVariant == "pvp" then return end
    if cfg.waveAutoStart == true and G.wave == 0 and not G.waveActive and not G.hold then
        if CS.guest then
            if CS.squadSend and os.clock() - waveGuestStartAskedAt > 1 then
                waveGuestStartAskedAt = os.clock()
                CS.squadSend("skip", 0, false)
            end
        elseif CS.squad and CS.squadSkipVote then
            CS.squadSkipVote(LP.UserId)
        elseif (tonumber(G.waveTimer) or 0) > 0 then
            G.waveTimer = 0
        end
    end
    if cfg.waveAutoSkip ~= true or type(G.wave) ~= "number" or G.wave < 1 then
        return
    end
    local active = G.waveActive == true
    local waveGameNow = tonumber(G.waveGame) or 0
    local fastSkip = cfg.fastSkip == true
    local wouldSkip = (active and (fastSkip or waveGameNow >= 15)) or (not active and not G.hold)
    local customBlock = noSkipSet[G.wave] == true
    local bossReason = bossBlockReason()
    local fin = finalWave()
    local finalBlock = active and fin ~= nil and G.wave >= fin
    if not wouldSkip then return end
    if G.talking then
        return
    end
    if customBlock then
        return
    end
    if bossReason then
        return
    end
    if finalBlock then
        return
    end
    local askKey = G.wave .. "|" .. tostring(active)
    if CS.guest then
        if waveGuestSkipAskedKey ~= askKey and CS.squadSend then
            waveGuestSkipAskedKey = askKey
            CS.squadSend("skip", G.wave, active)
        end
    elseif active then
        if fastSkip and CS.forceSkipWave then
            CS.forceSkipWave()
        elseif CS.skipWave then
            CS.skipWave()
        end
    elseif CS.squad and CS.squadSkipVote then
        CS.squadSkipVote(LP.UserId)
    else
        G.waveTimer = 0
    end
end

local retryPrevState, retryEndAt, retryFired = nil, nil, false
local retryRunCount = 0
local function tryAutoRetry()
    if not G or not CS then return end
    local st = G.state
    if retryPrevState == "playing" and (st == "won" or st == "lost") then
        retryRunCount += 1
    end
    retryPrevState = st
    if st ~= "won" and st ~= "lost" then
        retryEndAt, retryFired = nil, false
        return
    end
    if cfg.waveAutoRetry ~= true then return end
    local limit = tonumber(cfg.runLimit) or 0
    limit = math.clamp(math.floor(limit), 0, 999)
    if G.tutorial then return end
    if G.testMode then return end
    if not CS.retryButton or not CS.retryButton.Visible then return end
    if limit > 0 and retryRunCount >= limit then return end
    if CS.squad and type(CS.squad.votes) == "table" and CS.squad.votes.mine == "retry" then return end
    if retryFired then return end
    if not retryEndAt then
        retryEndAt = os.clock()
        return
    end
    if os.clock() - retryEndAt < retryDelay then return end
    retryFired = true
    if CS.squad then
        if CS.squadSend then CS.squadSend("vote", "retry") end
    elseif CS.ownedLoadout and CS.startGame then
        local conveyor = CS.Config and CS.Config.isConveyor and CS.Config.isConveyor(G.runMode, G.runMap)
        local loadout = conveyor and {} or CS.ownedLoadout()
        if #loadout == 0 and not conveyor then
            if CS.showMenu then CS.showMenu() end
        else
            CS.startGame(loadout, false)
        end
    end
end

task.spawn(function()
    while alive do
        task.wait(1)
        if alive then ST.save(false) end
    end
end)

task.spawn(function()
    while alive do
        pcall(function()
            refreshAccess()
            tryAutoRetry()
        end)
        task.wait(0.1)
    end
end)

task.spawn(function()
    while alive do
        pcall(function()
            refreshAccess()
            if CS and type(CS.Data) == "table" and type(CS.Data.settings) == "table" then
                CS.Data.settings.skipDialogue = true
            end
            if G and G.talking and CS and CS.dlg and CS.dlg.catch and CS.dlg.catch.Visible then
                pcall(function() CS.dlg.catch:Activate() end)
            end
            applySmartTrack()
            applySmartPriority()
            tryWaveControls()
            if G and G.state == "playing" and CS then
                if #(G.towers or {}) == 0 then planKey = nil planSpots = {} end
                local ids = loadoutIds()
                tryAutoAbility()
                local placed = tryAutoPlace(ids)
                if not placed then tryAutoUpgrade(ids) end
            end
        end)
        task.wait(0.4)
    end
end)

refreshAccess()
pcall(drawMarkers)
