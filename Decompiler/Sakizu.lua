local API_URL = "https://api.lua.expert/v1/decompile"

local DECOMPILER_OPTIONS = {
	renamingType = "UNIQUE_VALUE_BASED",
	useDebugLocals = true,
	ifExpressions = true,
	virtualizeContinue = true,
	resugarInterpolatedStrings = true,
	compoundAssignments = true,
	genericForSugaring = true,
	enableRegisterCoalescing = true,
	registerCoalescingThreshold = 190,
	doBlockInsertionThreshold = 170,
	emitBlankLines = true,
	emitUtf8 = true,
	integralFloatsAsInts = true,
	scientificNotation = false,
	tableFunctionSugaring = true,
	numericForStepSugaring = true,
	upvalueComments = true,
	lineInfoMode = "FUNCTION_LEVEL",
	emitTypeAnnotations = false,
}

local CONFIG = {
	outputRoot = "SAKIZU",
	maxRetries = 4,
	scanYieldEvery = 400,
}

local LUNAUX_OPTIONS = {
	transformCompoundAssignments = true,
	virtualizeContinues = true,
	showFunctionInfo = true,
	forNumericSugaring = false,
	genericForSugaring = false,
	collapseGuardClasuses = true,
	expandWhileCondition = false,
	inlineEmptyFunctions = true,
	emitUtf = true,
	useConst = false,
	stringInterpolation = true,
	typeAnnotations = false,
	inlineTroughBlock = false,
}

local APIS = {
	luaexpert = {
		label = "LUA.EXPERT",
		folder = "LuaExpert",
		url = API_URL,
		concurrency = 12,
		rateGap = 0.13,
	},
	lunaux = {
		label = "LUNAUX",
		folder = "LunaUX",
		url = "https://lunaux-decompiler.dev/api/decompile",
		concurrency = 6,
		rateGap = 0.25,
	},
}
local DEFAULT_API = "lunaux"
local CONFIG_PATH = CONFIG.outputRoot .. "/config.json"
local GAMES_PATH = CONFIG.outputRoot .. "/games.json"

local OPTION_DEFS = {
	luaexpert = {
		{ key = "renamingType", kind = "enum",
			values = { "UNIQUE_VALUE_BASED", "NONE" } },
		{ key = "useDebugLocals", kind = "bool" },
		{ key = "ifExpressions", kind = "bool" },
		{ key = "virtualizeContinue", kind = "bool" },
		{ key = "resugarInterpolatedStrings", kind = "bool" },
		{ key = "compoundAssignments", kind = "bool" },
		{ key = "genericForSugaring", kind = "bool" },
		{ key = "enableRegisterCoalescing", kind = "bool" },
		{ key = "registerCoalescingThreshold", kind = "number" },
		{ key = "doBlockInsertionThreshold", kind = "number" },
		{ key = "emitBlankLines", kind = "bool" },
		{ key = "emitUtf8", kind = "bool" },
		{ key = "integralFloatsAsInts", kind = "bool" },
		{ key = "scientificNotation", kind = "bool" },
		{ key = "tableFunctionSugaring", kind = "bool" },
		{ key = "numericForStepSugaring", kind = "bool" },
		{ key = "upvalueComments", kind = "bool" },
		{ key = "lineInfoMode", kind = "enum",
			values = { "FUNCTION_LEVEL", "NONE" } },
		{ key = "emitTypeAnnotations", kind = "bool" },
	},
	lunaux = {
		{ key = "transformCompoundAssignments", kind = "bool" },
		{ key = "virtualizeContinues", kind = "bool" },
		{ key = "showFunctionInfo", kind = "bool" },
		{ key = "forNumericSugaring", kind = "bool" },
		{ key = "genericForSugaring", kind = "bool" },
		{ key = "collapseGuardClasuses", kind = "bool" },
		{ key = "expandWhileCondition", kind = "bool" },
		{ key = "inlineEmptyFunctions", kind = "bool" },
		{ key = "emitUtf", kind = "bool" },
		{ key = "useConst", kind = "bool" },
		{ key = "stringInterpolation", kind = "bool" },
		{ key = "typeAnnotations", kind = "bool" },
		{ key = "inlineTroughBlock", kind = "bool" },
	},
}
local OPTION_DEFAULTS = {
	luaexpert = DECOMPILER_OPTIONS,
	lunaux = LUNAUX_OPTIONS,
}

local function cloneOptions(apiKey, source)
	local defs = OPTION_DEFS[apiKey] or OPTION_DEFS[DEFAULT_API]
	local defaults = OPTION_DEFAULTS[apiKey] or OPTION_DEFAULTS[DEFAULT_API]
	local out = {}
	for _, def in ipairs(defs) do
		local v = type(source) == "table" and source[def.key] or nil
		if def.kind == "bool" then
			out[def.key] = type(v) == "boolean" and v or defaults[def.key]
		elseif def.kind == "enum" then
			local valid = false
			for _, allowed in ipairs(def.values) do
				if v == allowed then
					valid = true
				end
			end
			out[def.key] = valid and v or defaults[def.key]
		else
			if type(v) == "number" and v == v then
				out[def.key] = math.clamp(math.floor(v + 0.5), 0, 1000)
			else
				out[def.key] = defaults[def.key]
			end
		end
	end
	return out
end

local function countModifiedOptions(apiKey, options)
	local defs = OPTION_DEFS[apiKey] or OPTION_DEFS[DEFAULT_API]
	local defaults = OPTION_DEFAULTS[apiKey] or OPTION_DEFAULTS[DEFAULT_API]
	local clean = cloneOptions(apiKey, options)
	local n = 0
	for _, def in ipairs(defs) do
		if clean[def.key] ~= defaults[def.key] then
			n += 1
		end
	end
	return n
end

local function optionsFingerprint(apiKey, options)
	local defs = OPTION_DEFS[apiKey] or OPTION_DEFS[DEFAULT_API]
	local clean = cloneOptions(apiKey, options)
	local parts = {}
	for _, def in ipairs(defs) do
		table.insert(parts, def.key .. "=" .. tostring(clean[def.key]))
	end
	local text = table.concat(parts, ";")
	local function mul32(a, b)
		local aLo = a % 65536
		local aHi = (a - aLo) / 65536
		return (aLo * b + ((aHi * b) % 65536) * 65536) % 4294967296
	end
	local fnv, djb = 2166136261, 5381
	for i = 1, #text do
		local byte = string.byte(text, i)
		fnv = mul32(bit32.bxor(fnv, byte), 16777619)
		djb = (mul32(djb, 33) + byte) % 4294967296
	end
	return string.format("%s:%08x:%08x", apiKey, fnv, djb)
end

local function optionsSummary(apiKey, options)
	local defs = OPTION_DEFS[apiKey] or OPTION_DEFS[DEFAULT_API]
	local clean = cloneOptions(apiKey, options)
	local parts = {}
	for _, def in ipairs(defs) do
		table.insert(parts, def.key .. "=" .. tostring(clean[def.key]))
	end
	return table.concat(parts, " ")
end

CONFIG.defaultSkipFolders = function()
	local paths = {
		"CoreGui", "CorePackages", "RobloxReplicatedStorage",
		"TestService", "PluginGuiService", "StudioService",
		"ServerScriptService", "ServerStorage", "ScriptContext",
		"StarterPlayer/PlayerModule",
		"StarterPlayer/PlayerModule.lua",
		"LocalPlayer/PlayerScripts/PlayerModule",
		"LocalPlayer/PlayerScripts/PlayerModule.lua",
	}
	local out = {}
	for _, path in ipairs(paths) do
		table.insert(out, { path = path })
	end
	return out
end
CONFIG.sanitizeScan = function(raw)
	local out = { skipDuplicate = true, skipFolders = CONFIG.defaultSkipFolders() }
	if type(raw) ~= "table" then return out end
	if type(raw.skipDuplicate) == "boolean" then
		out.skipDuplicate = raw.skipDuplicate
	end
	if type(raw.skipFolders) == "table" then

		local seen, rows = {}, {}
		for _, row in ipairs(raw.skipFolders) do
			if type(row) == "table" and type(row.path) == "string"
				and row.on ~= false then
				local path = row.path:gsub("^/+", ""):gsub("/+$", "")
					:gsub("/+", "/")
				if path ~= "" and #path <= 200 and not seen[path]
					and #rows < 64 then
					seen[path] = true
					table.insert(rows, { path = path })
				end
			end
		end
		out.skipFolders = rows
	end
	return out
end
CONFIG.isSkippedPath = function(segments, scan)
	if not scan or type(scan.skipFolders) ~= "table" then return false end
	for _, row in ipairs(scan.skipFolders) do
		do
			local i = 0
			local match = true
			for seg in row.path:gmatch("[^/]+") do
				i += 1
				if segments[i] ~= seg then match = false; break end
			end
			if match and i > 0 then return true end
		end
	end
	return false
end
CONFIG.cloneScan = function(scan)
	return CONFIG.sanitizeScan(scan)
end

local function sanitizeConfig(decoded)
	local cfg = {
		api = DEFAULT_API,
		filter = { ["local"] = true, client = true, module = true },
		options = {
			luaexpert = cloneOptions("luaexpert", nil),
			lunaux = cloneOptions("lunaux", nil),
		},
		scan = CONFIG.sanitizeScan(nil),
	}
	if type(decoded) ~= "table" then
		return cfg
	end
	if APIS[decoded.api] then
		cfg.api = decoded.api
	end
	if type(decoded.filter) == "table" then
		for _, key in ipairs({ "local", "client", "module" }) do
			if type(decoded.filter[key]) == "boolean" then
				cfg.filter[key] = decoded.filter[key]
			end
		end
		if not cfg.filter["local"] and not cfg.filter.client
			and not cfg.filter.module then
			cfg.filter = { ["local"] = true, client = true, module = true }
		end
	end
	cfg.scan = CONFIG.sanitizeScan(decoded.scan)
	if type(decoded.options) == "table" then
		cfg.options.luaexpert = cloneOptions("luaexpert", decoded.options.luaexpert)
		cfg.options.lunaux = cloneOptions("lunaux", decoded.options.lunaux)
	end
	return cfg
end

local function outputDirFor(apiKey, folderName)
	local api = APIS[apiKey] or APIS[DEFAULT_API]
	return CONFIG.outputRoot .. "/" .. api.folder .. "/" .. folderName
end

local function buildApiBody(apiKey, bytecodeB64, filename, options)
	if apiKey == "lunaux" then
		return {
			bytecode = bytecodeB64,
			filename = filename,
			options = cloneOptions("lunaux", options),
		}
	end
	return {
		script = bytecodeB64,
		decompilerOptions = cloneOptions("luaexpert", options),
	}
end


local function sanitizeSegment(name)
	local s = tostring(name or "")
	s = s:gsub('[\\/:*?"<>|%c]', "_")
	s = s:gsub("[%s%.]+$", "")
	s = s:gsub("^%s+", "")
	if #s > 100 then s = s:sub(1, 100):gsub("[%s%.]+$", "") end
	if s == "" or s == "." or s == ".." then
		s = "_"
	end

	local upper = (s:match("^[^%.]+") or s):upper()
	if upper == "CON" or upper == "PRN" or upper == "AUX" or upper == "NUL"
		or upper:match("^COM[0-9]$") or upper:match("^LPT[0-9]$") then
		s = s .. "_"
	end
	return s
end

local function sanitizeGameFolderName(name)
	local s = tostring(name or "")
	local prev
	repeat
		prev = s
		s = s:gsub("%b[]", ""):gsub("%b()", "")
	until s == prev
	s = s:gsub("[^%w]", "")
	return s
end

local function canonicalSegments(segments, localPlayerName)
	local out = {}
	for i, seg in ipairs(segments) do
		out[i] = sanitizeSegment(seg)
	end
	if out[1] == "Players" and localPlayerName and segments[2] == localPlayerName then
		table.remove(out, 1)
		out[1] = "LocalPlayer"
	elseif out[1] == "Workspace" and localPlayerName and segments[2] == localPlayerName then

		out[1] = "LocalPlayer"
		out[2] = "Character"
	end
	return out
end

local function classFilterKey(className, runContext)
	if className == "LocalScript" then
		return "local"
	end
	if className == "ModuleScript" then
		return "module"
	end
	if className == "Script" and runContext == "Client" then
		return "client"
	end
	return nil
end

local function isCandidateClass(className, runContext, filter)
	local key = classFilterKey(className, runContext)
	if not key then
		return false
	end
	if filter and not filter[key] then
		return false
	end
	return true
end

local function marqueeDistance(textWidth, clipWidth)
	if not textWidth or not clipWidth or textWidth <= clipWidth then
		return 0
	end
	return textWidth - clipWidth
end

local function isScriptClass(className)
	return className == "ModuleScript"
		or className == "LocalScript"
		or className == "Script"
		or className == "CoreScript"
end

local function retryDelay(statusCode, attempt, retryAfter)
	if attempt > CONFIG.maxRetries then
		return nil
	end
	if statusCode == 429 then
		if retryAfter and retryAfter > 0 then
			return math.min(retryAfter, 120)
		end
		return math.min(5 * (2 ^ (attempt - 1)), 60)
	end
	if statusCode == nil or statusCode == 408 or statusCode == 403 or statusCode == 404 or (statusCode >= 500 and statusCode <= 599) then
		return math.min(2 * (2 ^ (attempt - 1)), 30)
	end
	return nil
end

local function reserveSlot(now, nextSlot, gap)
	local slot = math.max(now, nextSlot or 0)
	return slot, slot + gap
end

local function progressLine(hash, relPath)
	return tostring(hash) .. "\t" .. tostring(relPath)
end

local function parseProgress(text)
	local map = {}
	if type(text) ~= "string" then
		return map
	end
	for line in text:gmatch("[^\r\n]+") do
		local hash, path = line:match("^([^\t]+)\t(.+)$")
		if hash and path then
			map[path] = hash
		end
	end
	return map
end


local function formatEta(seconds)
	if not seconds or seconds < 0 or seconds ~= seconds then
		return "-"
	end
	seconds = math.floor(seconds + 0.5)
	if seconds < 60 then
		return seconds .. "s"
	end
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	if m < 60 then
		return string.format("%dm %02ds", m, s)
	end
	return string.format("%dh %02dm", math.floor(m / 60), m % 60)
end

local function shortErrorBody(body)
	if type(body) ~= "string" or body == "" then
		return nil
	end

	local detail = body:match('"detail"%s*:%s*"([^"]+)"')
	if detail then
		if #detail > 120 then
			detail = detail:sub(1, 117) .. "..."
		end
		return detail
	end
	local lower = body:lower()
	if lower:find("<!doctype", 1, true) or lower:find("<html", 1, true)
		or lower:find("</html>", 1, true)
		or lower:match("<%a+[%s>]") or lower:match("</%a+>") then
		if lower:find("cloudflare", 1, true) then
			return "Cloudflare error page"
		end
		return "HTML error page"
	end
	local firstLine = nil
	for line in body:gmatch("[^\r\n]+") do
		local trimmed = line:gsub("^%s+", ""):gsub("%s+$", "")
		if trimmed ~= "" then
			firstLine = trimmed
			break
		end
	end
	if not firstLine then
		return nil
	end
	if #firstLine > 120 then
		firstLine = firstLine:sub(1, 117) .. "..."
	end
	return firstLine
end

local function httpReason(statusCode, body)
	local short = shortErrorBody(body)
	if short then
		return "HTTP " .. tostring(statusCode) .. " (" .. short .. ")"
	end
	return "HTTP " .. tostring(statusCode)
end

local BREAKER_THRESHOLD = 12
local BREAKER_BASE_COOLDOWN = 60
local function nextBreakerCooldown(current)
	return math.min((current or BREAKER_BASE_COOLDOWN) * 2, 300)
end

local function buildSingleTree(entries)
	local root = { name = "/", dirs = {}, dirList = {}, files = {}, count = 0 }
	for _, entry in ipairs(entries or {}) do
		local node = root
		node.count += 1
		for i = 1, #entry.segments - 1 do
			local seg = entry.segments[i]
			local child = node.dirs[seg]
			if not child then
				child = { name = seg, dirs = {}, dirList = {}, files = {}, count = 0 }
				node.dirs[seg] = child
				table.insert(node.dirList, child)
			end
			node = child
			node.count += 1
		end
		table.insert(node.files, entry)
	end
	local function sortNode(node)
		table.sort(node.dirList, function(a, b)
			return a.name:lower() < b.name:lower()
		end)
		table.sort(node.files, function(a, b)
			return a.name:lower() < b.name:lower()
		end)
		for _, child in ipairs(node.dirList) do
			sortNode(child)
		end
	end
	sortNode(root)
	return root
end

local function searchSingleTree(root, query, limit)
	local out = {}
	query = tostring(query or ""):lower()
	if query == "" or not root then
		return out
	end
	limit = limit or 60
	local function walk(node)
		for _, entry in ipairs(node.files) do
			if entry.relPath:lower():find(query, 1, true) then
				table.insert(out, entry)
				if #out >= limit then
					return true
				end
			end
		end
		for _, child in ipairs(node.dirList) do
			if walk(child) then
				return true
			end
		end
		return false
	end
	walk(root)
	return out
end

local function findMatches(source, query)
	local out = {}
	if type(source) ~= "string" or type(query) ~= "string" or query == "" then
		return out
	end
	local hay = source:lower()
	local needle = query:lower()
	local init = 1
	local line = 1
	local countedTo = 1
	local lineStart = 1
	while true do
		local pos = hay:find(needle, init, true)
		if not pos then
			break
		end
		local _, newlines = source:sub(countedTo, pos - 1):gsub("\n", "\n")
		if newlines > 0 then
			local before = source:sub(countedTo, pos - 1)
			lineStart = countedTo + (before:match("^.*()\n") or 1)
		end
		line += newlines
		countedTo = pos
		local colText = source:sub(lineStart, pos - 1):gsub("\t", "    ")
		table.insert(out, { pos = pos, line = line, col = #colText })
		init = pos + math.max(#needle, 1)
	end
	return out
end

local highlightSource
do

local SYNTAX_KEYWORDS = {}
for _, word in ipairs({
	"and", "break", "continue", "do", "else", "elseif", "end",
	"export", "for", "function", "if", "in", "local", "not", "or",
	"repeat", "return", "then", "type", "until", "while",
}) do
	SYNTAX_KEYWORDS[word] = true
end
local SYNTAX_BUILTINS = {}
for _, word in ipairs({
	"game", "workspace", "script", "self", "true", "false", "nil",
	"print", "warn", "pairs", "ipairs", "next", "tostring",
	"tonumber", "typeof", "type", "pcall", "xpcall", "error",
	"assert", "select", "unpack", "require", "task", "math",
	"string", "table", "Instance", "Enum", "Vector2", "Vector3",
	"CFrame", "Color3", "UDim2", "UDim", "Random", "DateTime",
	"getgenv", "gethui", "loadstring",
}) do
	SYNTAX_BUILTINS[word] = true
end
local function escapeRich(text)
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
highlightSource = function(source)
	if type(source) ~= "string" then
		return ""
	end
	local out = {}
	local i = 1
	local n = #source
	while i <= n do
		local comment = nil
		local whole = nil
		if source:sub(i, i + 1) == "--" then
			local eq = source:match("^%-%-%[(=*)%[", i)
			if eq then
				local close = "]" .. eq .. "]"
				local closePos = source:find(close, i + 4 + #eq, true)
				comment = closePos
					and source:sub(i, closePos + #close - 1)
					or source:sub(i)
			else
				comment = source:match("^%-%-[^\n]*", i)
			end
		else
			local ch = source:sub(i, i)
			if ch == '"' or ch == "'" then
				local j = i + 1
				while j <= n do
					local c = source:sub(j, j)
					if c == "\\" then
						j += 2
					elseif c == ch then
						break
					elseif c == "\n" then
						j -= 1
						break
					else
						j += 1
					end
				end
				whole = source:sub(i, math.min(j, n))
			else
				local eq = source:match("^%[(=*)%[", i)
				if eq then
					local close = "]" .. eq .. "]"
					local closePos = source:find(close, i + 2 + #eq, true)
					whole = closePos
						and source:sub(i, closePos + #close - 1)
						or source:sub(i)
				end
			end
		end
		if comment then
			table.insert(out, '<font color="#6a6a6a"><i>'
				.. escapeRich(comment) .. "</i></font>")
			i += #comment
		elseif whole then
			table.insert(out, '<font color="#c8c8c8">'
				.. escapeRich(whole) .. "</font>")
			i += #whole
		else
			local word = source:match("^[%a_][%w_]*", i)
			local number = source:match("^0[xX][%da-fA-F]+", i)
				or source:match("^%d+%.?%d*[eE][+-]?%d+", i)
				or source:match("^%d+%.?%d*", i)
			if word then
				if SYNTAX_KEYWORDS[word] then
					table.insert(out, '<font color="#ffffff"><b>'
						.. word .. "</b></font>")
				elseif SYNTAX_BUILTINS[word] then
					table.insert(out, '<font color="#ededed">'
						.. word .. "</font>")
				else
					table.insert(out, escapeRich(word))
				end
				i += #word
			elseif number then
				table.insert(out, '<font color="#9a9a9a">'
					.. number .. "</font>")
				i += #number
			else
				table.insert(out, escapeRich(source:sub(i, i)))
				i += 1
			end
		end
	end
	return table.concat(out)
end
end

CONFIG.cacheKey = function(gameId, placeId)
	return tostring(gameId) .. "_" .. tostring(placeId)
end
CONFIG.cacheSanitize = function(raw)
	local out = {}
	if type(raw) ~= "table" then
		return out
	end
	local seenDirs = {}
	for key, value in pairs(raw) do
		if type(key) == "string" and key:match("^%d+_%d+$")
			and type(value) == "table" then
			local entry = {}
			for apiKey in pairs(APIS) do
				local dir = value[apiKey]
				if type(dir) == "string"
					and dir:match("^" .. CONFIG.outputRoot .. "/" .. APIS[apiKey].folder .. "/[%w%-%._]+$")
					and not dir:find("%.%.")
					and not seenDirs[apiKey .. "|" .. dir:lower()] then
					seenDirs[apiKey .. "|" .. dir:lower()] = true
					entry[apiKey] = dir
				end
			end
			if next(entry) then
				out[key] = entry
			end
		end
	end
	return out
end
CONFIG.cacheStatus = function(progressLabel, hashLabel, fingerprint, legacy)
	if not progressLabel then
		return nil
	end
	if progressLabel == hashLabel .. "@" .. fingerprint then
		return "cached"
	end
	if legacy and progressLabel == hashLabel then
		return "cached"
	end
	return "stale"
end

local function planJobs(candidates, opts)
	opts = opts or {}
	local jobs = {}
	local byHash = {}
	local usedPaths = {}
	local usedFolders = {}
	local function reservePath(relPath)
		usedPaths[relPath:lower()] = true
		local folder = ""
		for seg in relPath:gmatch("[^/]+") do
			folder = folder == "" and seg or (folder .. "/" .. seg)
			usedFolders[folder:lower()] = true
		end
	end
	local function pathBlocked(relPath)
		if usedPaths[relPath:lower()] then return true end
		local folder = ""
		for seg in relPath:gmatch("[^/]+") do
			folder = folder == "" and seg or (folder .. "/" .. seg)
			if usedPaths[folder:lower()] and folder ~= relPath then
				return true
			end
		end
		return usedFolders[relPath:lower()] == true
	end
	local stats = {
		unique = 0,
		duplicates = 0,
		skippedClass = 0,
		resumed = 0,
		pathCollisions = 0,
	}

	local sorted = table.clone(candidates)
	table.sort(sorted, function(a, b)
		local pa = table.concat(a.segments, "/")
		local pb = table.concat(b.segments, "/")
		local aStarter = a.segments[1] == "StarterPlayer" or a.segments[1] == "StarterGui"
			or a.segments[1] == "StarterPack"
		local bStarter = b.segments[1] == "StarterPlayer" or b.segments[1] == "StarterGui"
			or b.segments[1] == "StarterPack"
		if aStarter ~= bStarter then
			return aStarter
		end
		return pa < pb
	end)

	for _, cand in ipairs(sorted) do
		if not isCandidateClass(cand.className, cand.runContext, opts.filter) then
			stats.skippedClass += 1
		else
			local relPath = table.concat(cand.segments, "/") .. ".lua"
			local existing = byHash[cand.hashKey]
			if existing then
				stats.duplicates += 1

				local aliasKey = relPath:lower()
				table.insert(existing.aliases, relPath)
				if pathBlocked(relPath)
					and aliasKey ~= existing.relPath:lower() then

					existing.aliasCollisions[relPath] = true
					stats.pathCollisions += 1
				elseif aliasKey == existing.relPath:lower() and relPath ~= existing.relPath then
					existing.aliasCollisions[relPath] = true
				end
				reservePath(relPath)
			else

				if pathBlocked(relPath) then
					stats.pathCollisions += 1
					local segs = table.clone(cand.segments)
					local n = 2
					while pathBlocked(table.concat(segs, "/") .. ".lua") do
						local folder = ""
						local renamed = false
						for i, seg in ipairs(segs) do
							folder = folder == "" and seg
								or (folder .. "/" .. seg)
							if usedPaths[folder:lower()] then
								segs[i] = seg .. "__" .. n
								renamed = true
								break
							end
						end
						if not renamed then
							segs[#segs] = cand.segments[#segs] .. "__" .. n
						end
						n += 1
					end
					relPath = table.concat(segs, "/") .. ".lua"
				end
				reservePath(relPath)
				local job = {
					segments = cand.segments,
					relPath = relPath,
					className = cand.className,
					bytecode = cand.bytecode,
					hashKey = cand.hashKey,
					hashLabel = cand.hashLabel,
					aliases = {},
					aliasCollisions = {},
					skipResume = false,
					writeAliases = opts.skipDuplicate == false,
				}
				local doneLabel = opts.doneMap and opts.doneMap[relPath] or nil
				local resumeMatch = doneLabel == cand.hashLabel
					and opts.legacyResume == true
				if opts.resumeFingerprint then
					resumeMatch = doneLabel
						== cand.hashLabel .. "@" .. opts.resumeFingerprint
						or resumeMatch
				elseif not opts.legacyResume then
					resumeMatch = doneLabel == cand.hashLabel
				end
			if opts.resume and resumeMatch and opts.fileExists
				and opts.fileExists(relPath)
				and not (job.writeAliases and #job.aliases > 0) then
					job.skipResume = true
					stats.resumed += 1
				end
				byHash[cand.hashKey] = job
				table.insert(jobs, job)
			end
		end
	end

	for _, job in ipairs(jobs) do
		if job.skipResume and job.writeAliases then
			for _, alias in ipairs(job.aliases) do
				local aliasLabel = opts.doneMap and opts.doneMap[alias]
				local aliasOk = aliasLabel == nil
					or aliasLabel == job.hashLabel .. "@" .. tostring(opts.resumeFingerprint)
					or (opts.legacyResume and aliasLabel == job.hashLabel)
				if not job.aliasCollisions[alias]
					and (not aliasOk
						or not (opts.fileExists and opts.fileExists(alias))) then
					job.skipResume = false
					stats.resumed -= 1
					break
				end
			end
		end
	end
	stats.unique = #jobs
	return jobs, stats
end

local genv = (getgenv and getgenv()) or _G
if genv and genv.__SAKIZU_DECOMPILER_TEST then
	return {
		API_URL = API_URL,
		DECOMPILER_OPTIONS = DECOMPILER_OPTIONS,
		CONFIG = CONFIG,
		sanitizeSegment = sanitizeSegment,
		sanitizeGameFolderName = sanitizeGameFolderName,
		canonicalSegments = canonicalSegments,
		isCandidateClass = isCandidateClass,
		classFilterKey = classFilterKey,
		marqueeDistance = marqueeDistance,
		shortErrorBody = shortErrorBody,
		httpReason = httpReason,
		nextBreakerCooldown = nextBreakerCooldown,
		APIS = APIS,
		DEFAULT_API = DEFAULT_API,
		LUNAUX_OPTIONS = LUNAUX_OPTIONS,
		buildApiBody = buildApiBody,
		OPTION_DEFS = OPTION_DEFS,
		CONFIG_PATH = CONFIG_PATH,
		cloneOptions = cloneOptions,
		countModifiedOptions = countModifiedOptions,
		optionsFingerprint = optionsFingerprint,
		sanitizeConfig = sanitizeConfig,
		outputDirFor = outputDirFor,
		BREAKER_THRESHOLD = BREAKER_THRESHOLD,
		retryDelay = retryDelay,
		reserveSlot = reserveSlot,
		progressLine = progressLine,
		parseProgress = parseProgress,
		formatEta = formatEta,
		planJobs = planJobs,
		buildSingleTree = buildSingleTree,
		searchSingleTree = searchSingleTree,
		findMatches = findMatches,
		highlightSource = highlightSource,
		GAMES_PATH = GAMES_PATH,
		gameRegistryKey = CONFIG.cacheKey,
		sanitizeGamesRegistry = CONFIG.cacheSanitize,
		cacheStatusFor = CONFIG.cacheStatus,
		defaultSkipFolders = CONFIG.defaultSkipFolders,
		sanitizeScan = CONFIG.sanitizeScan,
		isSkippedPath = CONFIG.isSkippedPath,
	}
end

local function firstFunction(...)
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "function" then
			return v
		end
	end
	return nil
end

local httpRequest = firstFunction(
	request,
	http_request,
	syn and syn.request,
	fluxus and fluxus.request,
	(http and http.request)
)
local getBytecode = firstFunction(getscriptbytecode, get_script_bytecode)
local base64Encode = firstFunction(
	base64encode,
	crypt and crypt.base64 and crypt.base64.encode,
	syn and syn.crypt and syn.crypt.base64 and syn.crypt.base64.encode
)
local writeFileFn = firstFunction(writefile)
local makeFolderFn = firstFunction(makefolder)
local isFileFn = firstFunction(isfile)
local isFolderFn = firstFunction(isfolder)
local readFileFn = firstFunction(readfile)
local appendFileFn = firstFunction(appendfile)
local setClipboardFn = firstFunction(setclipboard, toclipboard)

local cryptHashOk = nil
local function hashBytecode(bytecode)

	local cryptLib = crypt or (syn and syn.crypt)
	if cryptHashOk == nil then
		cryptHashOk = false
		if cryptLib and type(cryptLib.hash) == "function" then
			local ok, h = pcall(cryptLib.hash, "abc", "sha256")
			if ok and type(h) == "string"
				and h:lower() == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" then
				cryptHashOk = true
			end
		end
	end
	if cryptHashOk then
		local ok, h = pcall(cryptLib.hash, bytecode, "sha256")
		if ok and type(h) == "string" and #h == 64 and h:match("^[0-9a-fA-F]+$") then
			return "sha256:" .. h:lower(), h:lower()
		end
	end

	local function mul32(a, b)
		local aLo = a % 65536
		local aHi = (a - aLo) / 65536
		return (aLo * b + ((aHi * b) % 65536) * 65536) % 4294967296
	end
	local fnv = 2166136261
	local djb = 5381
	for i = 1, #bytecode do
		local byte = string.byte(bytecode, i)
		fnv = mul32(bit32.bxor(fnv, byte), 16777619)
		djb = (mul32(djb, 33) + byte) % 4294967296
		if i % 262144 == 0 then
			task.wait()
		end
	end
	local label = string.format("fnv:%d:%08x:%08x", #bytecode, fnv, djb)
	return "raw:" .. bytecode, label
end

if genv.__SAKIZU_DECOMPILER and type(genv.__SAKIZU_DECOMPILER.cleanup) == "function" then
	pcall(genv.__SAKIZU_DECOMPILER.cleanup)
end

local state = {
	running = false,
	cancelled = false,
	cancelledAt = 0,
	generation = 0,
	gui = nil,
	sourceWin = nil,
	sourceWinWasOpen = false,
	sourceRefresh = nil,
	connections = {},
	logLines = {},
	filter = {
		["local"] = true,
		client = true,
		module = true,
	},
	api = DEFAULT_API,
	options = {
		luaexpert = cloneOptions("luaexpert", nil),
		lunaux = cloneOptions("lunaux", nil),
	},
	apiStatus = nil,
	stats = nil,
	gameName = nil,
	placeName = nil,
	startedAt = 0,
	lastPath = "",
	currentApi = nil,
	games = {},
	scan = CONFIG.sanitizeScan(nil),
}
genv.__SAKIZU_DECOMPILER = state

state.logEntries = {}
local refreshLogView = nil
local function logLine(text, level)
	level = level or "INFO"
	local time = os.date("%H:%M:%S")
	table.insert(state.logEntries, { time = time, level = level, text = tostring(text) })
	table.insert(state.logLines,
		string.format("[%s] [%s] %s", time, level, tostring(text)))
	if #state.logLines > 2000 then
		table.remove(state.logLines, 1)
		table.remove(state.logEntries, 1)
	end
	if refreshLogView then
		refreshLogView()
	end
end

local function connect(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(state.connections, conn)
	return conn
end

local HttpService = game:GetService("HttpService")
local function saveConfig()
	if not writeFileFn then
		return false
	end
	if makeFolderFn then
		local exists = false
		if isFolderFn then
			local ok, res = pcall(isFolderFn, CONFIG.outputRoot)
			exists = ok and res == true
		end
		if not exists then
			pcall(makeFolderFn, CONFIG.outputRoot)
		end
	end
	local okEncode, encoded = pcall(function()
		return HttpService:JSONEncode({
			api = state.api,
			filter = state.filter,
			options = state.options,
			scan = state.scan,
		})
	end)
	if not okEncode then
		logLine("Config could not be encoded, settings are not saved", "WARN")
		return false
	end
	local ok, err = pcall(writeFileFn, CONFIG_PATH, encoded)
	if not ok then
		logLine("Config could not be saved to " .. CONFIG_PATH
			.. ": " .. tostring(err), "WARN")
		return false
	end
	return true
end

if readFileFn and isFileFn then
	local okIs, exists = pcall(isFileFn, CONFIG_PATH)
	if okIs and exists then
		local okRead, content = pcall(readFileFn, CONFIG_PATH)
		if okRead and type(content) == "string" and content ~= "" then
			local okDecode, decoded = pcall(function()
				return HttpService:JSONDecode(content)
			end)
			if okDecode and type(decoded) == "table" then
				local cfg = sanitizeConfig(decoded)
				state.api = cfg.api
				state.filter = cfg.filter
				state.options = cfg.options
			state.scan = cfg.scan
			else
				logLine("Config file is unreadable, defaults are used and "
					.. CONFIG_PATH .. " is left untouched", "WARN")
			end
		end
	end
end

state.saveGames = function()
	if not writeFileFn then
		return false
	end
	local okEncode, encoded = pcall(function()
		return HttpService:JSONEncode(state.games)
	end)
	if not okEncode then
		return false
	end
	local ok = pcall(writeFileFn, GAMES_PATH, encoded)
	return ok
end
if readFileFn and isFileFn then
	local okIs, exists = pcall(isFileFn, GAMES_PATH)
	if okIs and exists then
		local okRead, content = pcall(readFileFn, GAMES_PATH)
		if okRead and type(content) == "string" and content ~= "" then
			local okDecode, decoded = pcall(function()
				return HttpService:JSONDecode(content)
			end)
			if okDecode then
				state.games = CONFIG.cacheSanitize(decoded)
			else
				logLine("Games registry is unreadable, it will be rebuilt", "WARN")
			end
		end
	end
end

function state.cleanup()
	state.cancelled = true
	state.cancelledAt = os.clock()
	state.generation += 1
	state.running = false
	for _, conn in ipairs(state.connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(state.connections)
	if state.gui then
		pcall(function()
			state.gui:Destroy()
		end)
		state.gui = nil
	end
	if genv.__SAKIZU_DECOMPILER == state then
		genv.__SAKIZU_DECOMPILER = nil
	end
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local FAINT = Color3.fromRGB(110, 110, 110)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local FIELD = Color3.fromRGB(17, 17, 17)
local LINE = Color3.fromRGB(58, 58, 58)
local RED = Color3.fromRGB(230, 60, 60)
local PX = Enum.Font.GothamMedium
local ROOT_W, ROOT_H = 280, 500

local guiParent = nil
if type(gethui) == "function" then
	local ok, h = pcall(gethui)
	if ok and h then
		guiParent = h
	end
end
if not guiParent then
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		guiParent = coreGui
	end
end
if not guiParent and LocalPlayer then
	guiParent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "SakizuDecompiler"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
pcall(function()
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
end)
gui.Parent = guiParent
state.gui = gui

local function mk(class, parent, x, y, w, h, props)
	local o = Instance.new(class)
	if w then
		o.Size = UDim2.fromOffset(w, h)
	end
	if x then
		o.Position = UDim2.fromOffset(x, y)
	end
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function mkLabel(parent, text, x, y, w, h, props)
	local p = {
		BackgroundTransparency = 1,
		Text = text,
		Font = PX,
		TextSize = 12,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	return mk("TextLabel", parent, x, y, w, h, p)
end

local function mkButton(parent, text, x, y, w, h, props)
	local p = {
		BackgroundColor3 = DARK,
		BorderColor3 = LINE,
		BorderSizePixel = 1,
		Text = text,
		Font = PX,
		TextSize = 12,
		TextColor3 = WHITE,
		AutoButtonColor = false,
	}
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	return mk("TextButton", parent, x, y, w, h, p)
end

local root = mk("Frame", gui, 20, 90, ROOT_W, ROOT_H, {
	Name = "Root",
	BackgroundColor3 = DARK,
	BorderColor3 = LINE,
	BorderSizePixel = 2,
	Active = true,
})
local rootScale = mk("UIScale", root, nil, nil, nil, nil, {})
local function fitScale()
	local vp = gui.AbsoluteSize
	if vp.X > 0 and vp.Y > 0 then
		rootScale.Scale = math.clamp(
			math.min((vp.X - 16) / ROOT_W, (vp.Y - 16) / ROOT_H), 0.5, 1)
		local maxX = math.max(4, vp.X - ROOT_W * rootScale.Scale - 4)
		local maxY = math.max(4, vp.Y - ROOT_H * rootScale.Scale - 4)
		root.Position = UDim2.fromOffset(
			math.clamp(root.Position.X.Offset, 4, maxX),
			math.clamp(root.Position.Y.Offset, 4, maxY))
	end
end
fitScale()
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fitScale)

mk("Frame", root, 0, 0, ROOT_W, 2, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
})
local header = mk("Frame", root, 0, 2, ROOT_W, 32, {
	Name = "Header",
	BackgroundColor3 = HEAD,
	BorderSizePixel = 0,
	Active = true,
})
mk("Frame", header, 12, 12, 8, 8, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
})
mkLabel(header, "SAKIZU", 28, 0, 120, 32, { TextSize = 13 })
local minBtn = mkButton(header, "-", ROOT_W - 62, 4, 24, 24, {
	TextSize = 15,
	TextColor3 = GREY,
})
local closeBtn = mkButton(header, "x", ROOT_W - 34, 4, 24, 24, {
	TextSize = 13,
	TextColor3 = GREY,
})

local tabBtns = {}
local dumpPage = mk("Frame", root, 0, 0, ROOT_W, ROOT_H, {
	Name = "DumpPage",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
})
local logPage = mk("Frame", root, 0, 0, ROOT_W, ROOT_H, {
	Name = "LogPage",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
})
local singlePage = mk("Frame", root, 0, 0, ROOT_W, ROOT_H, {
	Name = "SinglePage",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
})
local optionsPage = mk("Frame", root, 0, 0, ROOT_W, ROOT_H, {
	Name = "OptionsPage",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
})
local refreshOptionsView = nil
local refreshSingleView = nil
local function setTab(which)
	dumpPage.Visible = which == "DUMP"
	singlePage.Visible = which == "SINGLE"
	logPage.Visible = which == "LOG"
	optionsPage.Visible = which == "OPTIONS"
	for name, btn in pairs(tabBtns) do
		local on = name == which
		btn.BackgroundColor3 = on and WHITE or DARK
		btn.TextColor3 = on and Color3.fromRGB(10, 10, 10) or GREY
	end
	if which == "LOG" and refreshLogView then
		refreshLogView()
	end
	if which == "OPTIONS" and refreshOptionsView then
		refreshOptionsView()
	end
	if which == "SINGLE" and refreshSingleView then
		refreshSingleView()
	end
end
for i, name in ipairs({ "DUMP", "SINGLE", "LOG", "OPTIONS" }) do
	local btn = mkButton(root, name, 12 + (i - 1) * 64, 44, 64, 28, {
		TextSize = 11,
		TextColor3 = GREY,
	})
	tabBtns[name] = btn
	connect(btn.MouseButton1Click, function()
		setTab(name)
	end)
end

local marqueeClip = mk("Frame", dumpPage, 12, 82, 256, 22, {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ClipsDescendants = true,
})
local gameNameLabel = mkLabel(marqueeClip, "loading...", 0, 0, 700, 22, {
	TextSize = 16,
})
local savedToLabel = mkLabel(dumpPage, "SAKIZU/.../", 12, 104, 256, 16, {
	Font = Enum.Font.Code,
	TextSize = 11,
	TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local copyGameBtn = mkButton(dumpPage, "COPY GAME ID", 12, 128, 124, 26, {
	TextSize = 10,
	TextColor3 = Color3.fromRGB(201, 201, 201),
})
local copyPlaceBtn = mkButton(dumpPage, "COPY PLACE ID", 144, 128, 124, 26, {
	TextSize = 10,
	TextColor3 = Color3.fromRGB(201, 201, 201),
})

local copyFeedbackTokens = {}
local function copyWithFeedback(btn, text, label)
	copyFeedbackTokens[btn] = (copyFeedbackTokens[btn] or 0) + 1
	local token = copyFeedbackTokens[btn]
	if setClipboardFn then
		local ok = pcall(setClipboardFn, text)
		btn.Text = ok and "COPIED" or "COPY FAILED"
	else
		btn.Text = "NO CLIPBOARD"
	end
	task.delay(1.1, function()
		if state.gui and copyFeedbackTokens[btn] == token then
			btn.Text = label
		end
	end)
end
connect(copyGameBtn.MouseButton1Click, function()
	copyWithFeedback(copyGameBtn, tostring(game.GameId), "COPY GAME ID")
end)
connect(copyPlaceBtn.MouseButton1Click, function()
	copyWithFeedback(copyPlaceBtn, tostring(game.PlaceId), "COPY PLACE ID")
end)

local marqueeText = ""
local function setGameNameText(text)
	marqueeText = text
	gameNameLabel.Text = text
	gameNameLabel.Position = UDim2.fromOffset(0, 0)
end
task.spawn(function()
	while state.gui and genv.__SAKIZU_DECOMPILER == state do
		local textWidth = gameNameLabel.TextBounds.X
		local clipWidth = marqueeClip.AbsoluteSize.X

		local dist = marqueeDistance(textWidth, clipWidth)
			/ math.max(rootScale.Scale, 0.01)
		if dist <= 0 then
			gameNameLabel.Position = UDim2.fromOffset(0, 0)
			task.wait(0.5)
		else
			local shown = marqueeText
			task.wait(1.2)
			local t0 = os.clock()
			local dur = dist / 28
			while state.gui and marqueeText == shown do
				local f = (os.clock() - t0) / dur
				if f >= 1 then
					break
				end
				gameNameLabel.Position = UDim2.fromOffset(-dist * f, 0)
				task.wait()
			end
			if marqueeText == shown then
				gameNameLabel.Position = UDim2.fromOffset(-dist, 0)
				task.wait(1.0)
				t0 = os.clock()
				while state.gui and marqueeText == shown do
					local f = (os.clock() - t0) / dur
					if f >= 1 then
						break
					end
					gameNameLabel.Position = UDim2.fromOffset(-dist * (1 - f), 0)
					task.wait()
				end
				gameNameLabel.Position = UDim2.fromOffset(0, 0)
			end
		end
	end
end)

local function updateGameInfo()
	local name = state.gameName or state.placeName or "loading..."
	setGameNameText(name)
	if not state.running then
		local folderName = sanitizeGameFolderName(state.gameName or state.placeName)
		if folderName == "" then
			folderName = tostring(game.PlaceId)
		end
		savedToLabel.Text = outputDirFor(state.api, folderName) .. "/"
	end
end

local heroCard = mk("Frame", dumpPage, 12, 164, 256, 92, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
})
local progressPct = mkLabel(heroCard, "0%", 12, 10, 130, 38, {
	TextSize = 34,
})
local progressLabel = mkLabel(heroCard, "READY", 12, 50, 150, 16, {
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local progressCount = mkLabel(heroCard, "0 / 0", 144, 22, 100, 18, {
	Font = Enum.Font.Code,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Right,
})
local progressDetail = mkLabel(heroCard, "-", 144, 42, 100, 16, {
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = GREY,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local BAR_SEGMENTS = 24
local barSegments = {}
for i = 1, BAR_SEGMENTS do
	barSegments[i] = mk("Frame", heroCard, 12 + (i - 1) * 9.65, 72, 8, 8, {
		BackgroundColor3 = Color3.fromRGB(42, 42, 42),
		BorderSizePixel = 0,
	})
end

local function setStatus(text, detail, isError)
	if not state.gui then
		return
	end
	progressLabel.Text = text
	progressLabel.TextColor3 = isError and RED or GREY
	progressDetail.Text = detail or "-"
end

local statValues = {}
local statDefs = {
	{ key = "unique", label = "UNIQUE" },
	{ key = "duplicates", label = "DUPLICATE" },
	{ key = "pmSkip", label = "SKIP" },
}
for i, def in ipairs(statDefs) do
	local x = 12 + (i - 1) * 85
	if i > 1 then
		mk("Frame", dumpPage, x, 270, 1, 28, {
			BackgroundColor3 = Color3.fromRGB(44, 44, 44),
			BorderSizePixel = 0,
		})
	end
	statValues[def.key] = mkLabel(dumpPage, "0", x, 266, i == 3 and 86 or 85, 20, {
		Font = Enum.Font.Code,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	mkLabel(dumpPage, def.label, x, 288, i == 3 and 86 or 85, 14, {
		Font = Enum.Font.Gotham,
		TextSize = 9,
		TextColor3 = FAINT,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
end

mkLabel(dumpPage, "API", 12, 312, 100, 12, {
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = FAINT,
})

local apiBtns = {}
local apiDefs = {
	{ key = "luaexpert", label = "LUA.EXPERT" },
	{ key = "lunaux", label = "LUNAUX" },
}
local function refreshApiButtons()
	for _, def in ipairs(apiDefs) do
		local on = state.api == def.key
		for _, btn in ipairs(apiBtns[def.key] or {}) do
			btn.BackgroundColor3 = on and WHITE or DARK
			btn.TextColor3 = on and Color3.fromRGB(10, 10, 10) or GREY
		end
	end
end
local function setApi(key)
	if state.running or not APIS[key] then
		return
	end
	state.api = key
	refreshApiButtons()
	updateGameInfo()
	if refreshOptionsView then
		refreshOptionsView()
	end
	if refreshSingleView then
		refreshSingleView()
	end
	saveConfig()
end
local function addApiSelector(parent, y)
	for i, def in ipairs(apiDefs) do
		local btn = mkButton(parent, def.label, 12 + (i - 1) * 128, y, 128, 32, {
			TextSize = 11,
		})
		apiBtns[def.key] = apiBtns[def.key] or {}
		table.insert(apiBtns[def.key], btn)
		connect(btn.MouseButton1Click, function()
			setApi(def.key)
		end)
	end
	refreshApiButtons()
end
addApiSelector(dumpPage, 326)

mkLabel(dumpPage, "SCRIPT CLASS", 12, 368, 140, 12, {
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = FAINT,
})

local filterItems = {}
local filterDefs = {
	{ key = "local", label = "LOCAL" },
	{ key = "client", label = "CLIENT" },
	{ key = "module", label = "MODULE" },
}
local function refreshFilterButtons()
	for _, def in ipairs(filterDefs) do
		local item = filterItems[def.key]
		local on = state.filter[def.key]
		item.box.BackgroundColor3 = on and WHITE or DARK
		item.inner.Visible = on
		item.label.TextColor3 = on and WHITE or GREY
	end
end
local filterGroup = mk("Frame", dumpPage, 12, 382, 256, 32, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
})
for _, dx in ipairs({ 85, 170 }) do
	mk("Frame", filterGroup, dx, 0, 1, 32, {
		BackgroundColor3 = Color3.fromRGB(44, 44, 44),
		BorderSizePixel = 0,
	})
end
for i, def in ipairs(filterDefs) do
	local x = (i - 1) * 85
	local btn = mkButton(filterGroup, "", x, 0, i == 3 and 86 or 85, 32, {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	local box = mk("Frame", btn, 7, 7, 18, 18, {
		BackgroundColor3 = WHITE,
		BorderColor3 = LINE,
		BorderSizePixel = 2,
	})
	local inner = mk("Frame", box, 5, 5, 8, 8, {
		BackgroundColor3 = Color3.fromRGB(10, 10, 10),
		BorderSizePixel = 0,
	})
	local label = mkLabel(btn, def.label, 32, 0, 51, 32, {
		TextSize = 11,
	})
	filterItems[def.key] = { box = box, inner = inner, label = label }
	connect(btn.MouseButton1Click, function()
		if state.running then
			return
		end
		local nextFilter = table.clone(state.filter)
		nextFilter[def.key] = not nextFilter[def.key]
		if not nextFilter["local"] and not nextFilter.client and not nextFilter.module then
			return
		end
		state.filter = nextFilter
		refreshFilterButtons()
		saveConfig()
	end)
end
refreshFilterButtons()

local startBtn = mkButton(dumpPage, "START DUMP", 12, 424, 256, 38, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(10, 10, 10),
})

local scanline = mk("Frame", root, 0, ROOT_H - 32, ROOT_W, 1, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
})
local scanGrad = mk("UIGradient", scanline, nil, nil, nil, nil, {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Offset = Vector2.new(-1, 0),
})
local scanTween = TweenService:Create(scanGrad,
	TweenInfo.new(2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
	{ Offset = Vector2.new(1, 0) })
scanTween:Play()
connect(gui.Destroying, function()
	scanTween:Cancel()
end)
local footerLabel = mkLabel(root, "rscripts.net/@sakizu", 0, ROOT_H - 24, ROOT_W, 18, {
	Font = Enum.Font.Code,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Center,
})
task.spawn(function()
	local target = "rscripts.net/@sakizu"
	local chars = "!<>-_\\/[]{}=+*^?#01"
	while state.gui and genv.__SAKIZU_DECOMPILER == state do
		for step = 0, #target * 2 do
			if not state.gui then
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
			footerLabel.Text = table.concat(out)
			task.wait(0.073)
		end
		footerLabel.Text = target
		local holdUntil = os.clock() + 6
		while state.gui and os.clock() < holdUntil do
			task.wait(0.1)
		end
	end
end)

local nowCard = mk("Frame", logPage, 12, 82, 256, 104, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
})
mkLabel(nowCard, "NOW DUMPING", 12, 9, 140, 12, {
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = FAINT,
})
local nowFile = mkLabel(nowCard, "Idle", 12, 23, 232, 20, {
	TextSize = 15,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local nowPath = mkLabel(nowCard, "Press START DUMP to begin", 12, 43, 232, 15, {
	Font = Enum.Font.Code,
	TextSize = 11,
	TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local nowMeta = mkLabel(nowCard, "API -   IN FLIGHT 0   ETA -", 12, 60, 232, 15, {
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local nowBarSegments = {}
for i = 1, BAR_SEGMENTS do
	nowBarSegments[i] = mk("Frame", nowCard, 12 + (i - 1) * 9.65, 79, 8, 6, {
		BackgroundColor3 = Color3.fromRGB(42, 42, 42),
		BorderSizePixel = 0,
	})
end
local nowCounts = mkLabel(nowCard, "0 / 0 done   OK 0   FAIL 0", 12, 88, 232, 14, {
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = GREY,
})

local logFilter = "ALL"
local logFilterBtns = {}
local function refreshLogFilterButtons()
	for name, btn in pairs(logFilterBtns) do
		local on = name == logFilter
		btn.BackgroundColor3 = on and WHITE or DARK
		btn.TextColor3 = on and Color3.fromRGB(10, 10, 10) or GREY
	end
end

local logScroll = mk("ScrollingFrame", logPage, 12, 228, 256, 186, {
	BackgroundColor3 = Color3.fromRGB(10, 10, 10),
	BorderColor3 = Color3.fromRGB(44, 44, 44),
	BorderSizePixel = 1,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = GREY,
})
local LOG_ROWS = 60
local logRows = {}
for i = 1, LOG_ROWS do
	local y = 4 + (i - 1) * 24
	local row = mk("Frame", logScroll, 8, y, 232, 24, {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	})
	mk("Frame", row, 0, 23, 232, 1, {
		BackgroundColor3 = Color3.fromRGB(27, 27, 27),
		BorderSizePixel = 0,
	})
	logRows[i] = {
		frame = row,
		time = mkLabel(row, "", 0, 3, 52, 16, {
			Font = Enum.Font.Code,
			TextSize = 11,
			TextColor3 = FAINT,
		}),
		tag = mkLabel(row, "", 56, 5, 42, 14, {
			Font = Enum.Font.Gotham,
			TextSize = 9,
			TextColor3 = GREY,
		}),
		msg = mkLabel(row, "", 102, 2, 130, 18, {
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(216, 216, 216),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	}
end
local LOG_TAG_COLORS = {
	INFO = GREY,
	OK = WHITE,
	RETRY = Color3.fromRGB(201, 201, 201),
	WARN = RED,
	FAIL = RED,
}
refreshLogView = function()
	if not state.gui or not logPage.Visible then
		return
	end
	local shown = {}
	for i = #state.logEntries, 1, -1 do
		local entry = state.logEntries[i]
		local pass = logFilter == "ALL"
			or (logFilter == "OK" and entry.level == "OK")
			or (logFilter == "ISSUES"
				and (entry.level == "RETRY" or entry.level == "WARN"
					or entry.level == "FAIL"))
		if pass then
			table.insert(shown, 1, entry)
			if #shown >= LOG_ROWS then
				break
			end
		end
	end
	for i, row in ipairs(logRows) do
		local entry = shown[i]
		row.frame.Visible = entry ~= nil
		if entry then
			row.time.Text = entry.time
			row.tag.Text = entry.level
			row.tag.TextColor3 = LOG_TAG_COLORS[entry.level] or GREY
			row.msg.Text = entry.text
		end
	end
	local nearBottom = logScroll.CanvasPosition.Y
		>= logScroll.CanvasSize.Y.Offset - logScroll.AbsoluteSize.Y - 48
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 8 + #shown * 24)
	if not nearBottom then return end
	task.defer(function()
		if state.gui then
			logScroll.CanvasPosition = Vector2.new(0,
				math.max(0, logScroll.CanvasSize.Y.Offset
					- logScroll.AbsoluteSize.Y))
		end
	end)
end
for i, name in ipairs({ "ALL", "OK", "ISSUES" }) do
	local btn = mkButton(logPage, name, 12 + (i - 1) * 85, 194, i == 3 and 86 or 85, 26, {
		TextSize = 10,
		TextColor3 = GREY,
	})
	logFilterBtns[name] = btn
	connect(btn.MouseButton1Click, function()
		logFilter = name
		refreshLogFilterButtons()
		refreshLogView()
	end)
end
refreshLogFilterButtons()

local copyBtn = mkButton(logPage, "COPY LOG", 12, 424, 256, 38, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(10, 10, 10),
})

state.scanGui = { open = false, rows = {}, editIndex = nil }
do
	local g = state.scanGui
	mkLabel(optionsPage, "GLOBAL · DUMP & SINGLE", 12, 82, 200, 12, {
		Font = Enum.Font.Gotham, TextSize = 9, TextColor3 = FAINT,
	})
	local box = mk("Frame", optionsPage, 12, 94, 256, 72, {
		BackgroundColor3 = FIELD, BorderColor3 = LINE, BorderSizePixel = 1,
	})
	mkLabel(box, "Skip duplicate", 10, 4, 170, 18, { TextSize = 12 })
	mkLabel(box, "Identical bytecode decompiles once", 10, 21, 190, 12, {
		TextSize = 9, TextColor3 = GREY,
	})
	g.dupBtn = mkButton(box, "ON", 208, 7, 38, 22, { TextSize = 10 })
	mk("Frame", box, 0, 36, 256, 1, {
		BackgroundColor3 = Color3.fromRGB(44, 44, 44), BorderSizePixel = 0,
	})
	g.ddBtn = mkButton(box, "", 0, 37, 256, 35, {
		BackgroundTransparency = 1, BorderSizePixel = 0,
	})
	mkLabel(g.ddBtn, "Skip folders", 10, 2, 170, 18, { TextSize = 12 })
	g.count = mkLabel(g.ddBtn, "", 10, 19, 170, 12, {
		TextSize = 9, TextColor3 = GREY,
	})
	g.chev = mkLabel(g.ddBtn, "v", 222, 4, 24, 24, {
		TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center,
	})
	g.panel = mk("Frame", optionsPage, 12, 166, 256, 220, {
		BackgroundColor3 = DARK, BorderColor3 = LINE, BorderSizePixel = 1,
		Visible = false, ZIndex = 5, Active = true,
	})
	g.scroll = mk("ScrollingFrame", g.panel, 8, 8, 240, 140, {
		BackgroundColor3 = FIELD, BorderColor3 = LINE, BorderSizePixel = 1,
		CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 4,
		ScrollBarImageColor3 = GREY, ZIndex = 6,
	})
	for i = 1, 64 do
		local row = mk("Frame", g.scroll, 0, (i - 1) * 28, 232, 28, {
			BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 6,
		})
		local item = { row = row }
		item.name = mkLabel(row, "", 8, 0, 160, 28, {
			Font = Enum.Font.Code, TextSize = 9, ZIndex = 7,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		item.edBox = mk("Frame", row, 176, 4, 56, 20, {
			BackgroundColor3 = DARK, BorderColor3 = LINE,
			BorderSizePixel = 1, ZIndex = 7,
		})
		item.edit = mkButton(item.edBox, "E", 0, 0, 27, 20, {
			BackgroundTransparency = 1, BorderSizePixel = 0,
			TextSize = 10, ZIndex = 8,
		})
		mk("Frame", item.edBox, 27, 0, 1, 20, {
			BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 8,
		})
		item.del = mkButton(item.edBox, "D", 28, 0, 28, 20, {
			BackgroundTransparency = 1, BorderSizePixel = 0,
			TextSize = 10, ZIndex = 8,
		})
		connect(item.edit.MouseButton1Click, function()
			if state.running or not state.scan.skipFolders[i] then return end
			if g.editIndex == i then
				g.editIndex = nil
				g.input.Text = ""
			else
				g.editIndex = i
				g.input.Text = state.scan.skipFolders[i].path
			end
			refreshOptionsView()
		end)
		connect(item.del.MouseButton1Click, function()
			if state.running or not state.scan.skipFolders[i] then return end
			table.remove(state.scan.skipFolders, i)
			if g.editIndex == i then
				g.editIndex = nil
				g.input.Text = ""
			elseif g.editIndex and g.editIndex > i then
				g.editIndex -= 1
			end
			refreshOptionsView()
			saveConfig()
		end)
		g.rows[i] = item
	end
	g.input = mk("TextBox", g.panel, 8, 156, 178, 30, {
		BackgroundColor3 = FIELD, BorderColor3 = LINE, BorderSizePixel = 1,
		Font = Enum.Font.Code, TextSize = 10, Text = "",
		PlaceholderText = "Folder/Path...", TextColor3 = WHITE,
		PlaceholderColor3 = FAINT, ClearTextOnFocus = false, ZIndex = 6,
	})
	g.addBtn = mkButton(g.panel, "ADD", 194, 156, 54, 30, {
		TextSize = 10, ZIndex = 6,
	})
	g.resetBtn = mkButton(g.panel, "RESET SCAN DEFAULTS", 8, 192, 240, 20, {
		BackgroundTransparency = 1, BorderSizePixel = 0,
		TextSize = 9, TextColor3 = GREY, ZIndex = 6,
	})
	g.refresh = function()
		g.count.Text = #state.scan.skipFolders .. " paths"
		g.addBtn.Text = g.editIndex and "SAVE" or "ADD"
		g.dupBtn.Text = state.scan.skipDuplicate and "ON" or "OFF"
		g.dupBtn.BackgroundColor3 = state.scan.skipDuplicate and WHITE
			or Color3.fromRGB(51, 51, 51)
		g.dupBtn.TextColor3 = state.scan.skipDuplicate
			and Color3.fromRGB(10, 10, 10) or GREY
		g.panel.Visible = g.open
		g.chev.Text = g.open and "^" or "v"
		g.scroll.CanvasSize = UDim2.new(0, 0, 0,
			#state.scan.skipFolders * 28)
		for i, item in ipairs(g.rows) do
			local row = state.scan.skipFolders[i]
			item.row.Visible = row ~= nil
			if row then
				item.name.Text = row.path
				item.name.TextColor3 = g.editIndex == i and WHITE or GREY
				item.edit.TextColor3 = g.editIndex == i and WHITE or GREY
				item.del.TextColor3 = GREY
			end
		end
	end
	connect(g.dupBtn.MouseButton1Click, function()
		if state.running then return end
		state.scan.skipDuplicate = not state.scan.skipDuplicate
		refreshOptionsView()
		saveConfig()
	end)
	connect(g.ddBtn.MouseButton1Click, function()
		g.open = not g.open
		refreshOptionsView()
	end)
	connect(g.addBtn.MouseButton1Click, function()
		if state.running then return end
		local path = g.input.Text:gsub("^%s+", ""):gsub("%s+$", "")
			:gsub("^/+", ""):gsub("/+$", ""):gsub("/+", "/")
		if path == "" or #path > 200 then return end
		for idx, row in ipairs(state.scan.skipFolders) do
			if row.path == path and idx ~= g.editIndex then
				g.editIndex = nil
				g.input.Text = ""
				refreshOptionsView()
				return
			end
		end
		if g.editIndex and state.scan.skipFolders[g.editIndex] then
			state.scan.skipFolders[g.editIndex].path = path
			g.editIndex = nil
		elseif #state.scan.skipFolders < 64 then
			table.insert(state.scan.skipFolders, { path = path })
		end
		g.input.Text = ""
		refreshOptionsView()
		saveConfig()
	end)
	connect(g.resetBtn.MouseButton1Click, function()
		if state.running then return end
		state.scan = CONFIG.sanitizeScan(nil)
		g.editIndex = nil
		g.input.Text = ""
		refreshOptionsView()
		saveConfig()
	end)
end
mkLabel(optionsPage, "API", 12, 174, 100, 12, {
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = FAINT,
})
addApiSelector(optionsPage, 188)
local optionsTitle = mkLabel(optionsPage, "OPTIONS", 12, 228, 170, 12, {
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = FAINT,
})
local optionsCount = mkLabel(optionsPage, "", 188, 228, 80, 12, {
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = GREY,
	TextXAlignment = Enum.TextXAlignment.Right,
})
local optionScrolls = {}
local optionRows = {}
for _, apiKey in ipairs({ "luaexpert", "lunaux" }) do
	local scroll = mk("ScrollingFrame", optionsPage, 12, 242, 256, 170, {
		BackgroundColor3 = FIELD,
		BorderColor3 = LINE,
		BorderSizePixel = 1,
		CanvasSize = UDim2.new(0, 0, 0, #OPTION_DEFS[apiKey] * 30),
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = GREY,
		Visible = false,
	})
	optionScrolls[apiKey] = scroll
	optionRows[apiKey] = {}
	for i, def in ipairs(OPTION_DEFS[apiKey]) do
		local y = (i - 1) * 30
		local row = mk("Frame", scroll, 0, y, 248, 30, {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		})
		mk("Frame", row, 0, 29, 248, 1, {
			BackgroundColor3 = Color3.fromRGB(27, 27, 27),
			BorderSizePixel = 0,
		})
		local item = { def = def }
		if def.kind == "bool" then
			local btn = mkButton(row, "", 0, 0, 248, 30, {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
			})
			item.box = mk("Frame", btn, 10, 6, 18, 18, {
				BackgroundColor3 = WHITE,
				BorderColor3 = LINE,
				BorderSizePixel = 2,
			})
			item.inner = mk("Frame", item.box, 5, 5, 8, 8, {
				BackgroundColor3 = Color3.fromRGB(10, 10, 10),
				BorderSizePixel = 0,
			})
			item.name = mkLabel(btn, def.key, 37, 0, 168, 30, {
				Font = Enum.Font.Code,
				TextSize = 10,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			item.value = mkLabel(btn, "ON", 208, 0, 32, 30, {
				Font = Enum.Font.Code,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			connect(btn.MouseButton1Click, function()
				if state.running then
					return
				end
				state.options[apiKey][def.key] =
					not state.options[apiKey][def.key]
				refreshOptionsView()
				saveConfig()
			end)
		elseif def.kind == "enum" then
			item.name = mkLabel(row, def.key, 10, 0, 112, 30, {
				Font = Enum.Font.Code,
				TextSize = 10,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			item.valueBtn = mkButton(row, "", 126, 4, 114, 22, {
				Font = Enum.Font.Code,
				TextSize = 9,
			})
			connect(item.valueBtn.MouseButton1Click, function()
				if state.running then
					return
				end
				local cur = state.options[apiKey][def.key]
				local nextValue = def.values[1]
				for idx, allowed in ipairs(def.values) do
					if allowed == cur then
						nextValue = def.values[idx % #def.values + 1]
					end
				end
				state.options[apiKey][def.key] = nextValue
				refreshOptionsView()
				saveConfig()
			end)
		else
			item.name = mkLabel(row, def.key, 10, 0, 140, 30, {
				Font = Enum.Font.Code,
				TextSize = 10,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local minusBtn = mkButton(row, "-", 154, 4, 26, 22, {
				TextSize = 13,
			})
			item.value = mkLabel(row, "", 182, 0, 34, 30, {
				Font = Enum.Font.Code,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			local plusBtn = mkButton(row, "+", 218, 4, 26, 22, {
				TextSize = 13,
			})
			local function step(delta)
				if state.running then
					return
				end
				state.options[apiKey][def.key] = math.clamp(
					state.options[apiKey][def.key] + delta, 0, 1000)
				refreshOptionsView()
				saveConfig()
			end
			connect(minusBtn.MouseButton1Click, function()
				step(-10)
			end)
			connect(plusBtn.MouseButton1Click, function()
				step(10)
			end)
		end
		optionRows[apiKey][def.key] = item
	end
end
local resetOptionsBtn = mkButton(optionsPage, "RESET DEFAULTS", 12, 424, 124, 38, {
	TextSize = 11,
})
local modifiedLabel = mkLabel(optionsPage, "0 MODIFIED", 144, 424, 124, 38, {
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(10, 10, 10),
	TextXAlignment = Enum.TextXAlignment.Center,
})
refreshOptionsView = function()
	if not state.gui then
		return
	end
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	if state.scanGui and state.scanGui.refresh then
		state.scanGui.refresh()
	end
	optionsTitle.Text = APIS[apiKey].label .. " OPTIONS"
	optionsCount.Text = #OPTION_DEFS[apiKey] .. " options"
	for key, scroll in pairs(optionScrolls) do
		scroll.Visible = key == apiKey
	end
	for _, def in ipairs(OPTION_DEFS[apiKey]) do
		local item = optionRows[apiKey][def.key]
		local value = state.options[apiKey][def.key]
		local modified = value ~= OPTION_DEFAULTS[apiKey][def.key]
		if def.kind == "bool" then
			item.box.BackgroundColor3 = value and WHITE or DARK
			item.inner.Visible = value
			item.name.TextColor3 = value and WHITE or GREY
			item.value.Text = value and "ON" or "OFF"
			item.value.TextColor3 = value and WHITE or GREY
		elseif def.kind == "enum" then
			item.valueBtn.Text = tostring(value)
			item.name.TextColor3 = modified and WHITE or GREY
		else
			item.value.Text = tostring(value)
			item.name.TextColor3 = modified and WHITE or GREY
		end
	end
	modifiedLabel.Text = countModifiedOptions(apiKey, state.options[apiKey])
		.. " MODIFIED"
end
connect(resetOptionsBtn.MouseButton1Click, function()
	if state.running then
		return
	end
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	state.options[apiKey] = cloneOptions(apiKey, nil)
	refreshOptionsView()
	saveConfig()
end)
refreshOptionsView()
setTab("DUMP")
updateGameInfo()

local iconBtn = mkButton(gui, "S", 20, 90, 44, 44, {
	Name = "FloatIcon",
	BorderSizePixel = 2,
	TextSize = 20,
	Visible = false,
})
mk("Frame", iconBtn, 0, 0, 44, 2, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
})

local function makeDraggable(handle, target, onClick)
	local dragging = false
	local moved = 0
	local dragStart = nil
	local startPos = nil
	connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = 0
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - dragStart
			moved = math.max(moved, delta.Magnitude)
			local cam = workspace.CurrentCamera
			local view = cam and cam.ViewportSize or Vector2.new(1280, 720)
			local size = target.AbsoluteSize
			target.Position = UDim2.fromOffset(
				math.clamp(startPos.X.Offset + delta.X, 0,
					math.max(view.X - size.X, 0)),
				math.clamp(startPos.Y.Offset + delta.Y, 0,
					math.max(view.Y - size.Y, 0))
			)
		end
	end)
	connect(UserInputService.InputEnded, function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			if moved < 8 and onClick then
				onClick()
			end
		end
	end)
end

makeDraggable(header, root, nil)
makeDraggable(iconBtn, iconBtn, function()
	iconBtn.Visible = false
	root.Visible = true
	if state.sourceWin and state.sourceWinWasOpen then
		state.sourceWin.Visible = true
		state.sourceWinWasOpen = false
	end
end)

connect(minBtn.MouseButton1Click, function()
	iconBtn.Position = root.Position
	root.Visible = false
	iconBtn.Visible = true
	if state.sourceWin and state.sourceWin.Visible then
		state.sourceWinWasOpen = true
		state.sourceWin.Visible = false
	end
end)
connect(closeBtn.MouseButton1Click, function()
	logLine("Closed")
	state.cleanup()
end)
connect(UserInputService.InputBegan, function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if root.Visible then
			root.Visible = false
			iconBtn.Visible = false
			if state.sourceWin and state.sourceWin.Visible then
				state.sourceWinWasOpen = true
				state.sourceWin.Visible = false
			end
		else
			root.Visible = true
			iconBtn.Visible = false
			if state.sourceWin and state.sourceWinWasOpen then
				state.sourceWin.Visible = true
				state.sourceWinWasOpen = false
			end
		end
	end
end)
connect(copyBtn.MouseButton1Click, function()
	copyWithFeedback(copyBtn, table.concat(state.logLines, "\n"), "COPY LOG")
end)

local function refreshStatus()
	if not state.gui then
		return
	end
	local s = state.stats
	if not s then
		return
	end
	statValues.unique.Text = tostring(s.unique or 0)
	statValues.duplicates.Text = tostring(s.duplicates or 0)
	statValues.pmSkip.Text = tostring(s.skipFolders or 0)
	local total = s.unique or 0
	local done = s.done or 0
	progressCount.Text = string.format("%d / %d", done, total)
	local frac = total > 0 and (done / total) or 0
	progressPct.Text = string.format("%d%%", math.floor(frac * 100 + 0.5))
	local lit = math.floor(frac * BAR_SEGMENTS + 0.5)
	for i, seg in ipairs(barSegments) do
		seg.BackgroundColor3 = i <= lit and WHITE
			or Color3.fromRGB(42, 42, 42)
	end
	for i, seg in ipairs(nowBarSegments) do
		seg.BackgroundColor3 = i <= lit and WHITE
			or Color3.fromRGB(42, 42, 42)
	end
	local etaText = "-"
	if state.running and done > 0 and total > done then
		local rate = done / math.max(os.clock() - state.startedAt, 0.001)
		etaText = formatEta((total - done) / rate)
	end
	nowMeta.Text = string.format("API %s   IN FLIGHT %d   ETA %s",
		state.currentApi or "-", s.inFlight or 0, etaText)
	nowCounts.Text = string.format("%d / %d done   OK %d   FAIL %d",
		done, total, s.ok or 0, s.fail or 0)
	if state.lastPath ~= "" then
		nowFile.Text = state.lastPath:match("[^/]+$") or state.lastPath
		nowPath.Text = state.lastPath
	end
	if state.running then
		if state.apiStatus then
			setStatus(state.apiStatus.text, state.apiStatus.detail, true)
		else
			local detail
			if done > 0 and total > done then
				local elapsed = os.clock() - state.startedAt
				local rate = done / math.max(elapsed, 0.001)
				detail = "eta " .. formatEta((total - done) / rate)
					.. string.format(" · %d in-flight", s.inFlight or 0)
			else
				detail = string.format("%d in-flight", s.inFlight or 0)
			end
			setStatus("DECOMPILING", detail, false)
		end
	end
end

state.gameName = nil
state.placeName = nil
state.fetchingName = false
state.nameFetched = false

local function fetchGameName()

	if state.nameFetched then
		return state.gameName, state.placeName
	end
	if state.fetchingName then
		local deadline = os.clock() + 15
		while state.fetchingName and os.clock() < deadline do
			task.wait(0.1)
		end
		return state.gameName, state.placeName
	end
	state.fetchingName = true
	local placeName = nil
	local okInfo, info = pcall(function()
		return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
	end)
	if okInfo and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
		placeName = info.Name
	end
	state.placeName = placeName

	local universeName = nil
	if httpRequest and game.GameId and game.GameId ~= 0 then
		local okReq, res = pcall(httpRequest, {
			Url = "https://games.roblox.com/v1/games?universeIds=" .. tostring(game.GameId),
			Method = "GET",
		})
		if okReq and type(res) == "table" and res.StatusCode == 200 and type(res.Body) == "string" then
			local okJson, decoded = pcall(function()
				return HttpService:JSONDecode(res.Body)
			end)
			if okJson and type(decoded) == "table" and type(decoded.data) == "table"
				and type(decoded.data[1]) == "table"
				and type(decoded.data[1].name) == "string" and decoded.data[1].name ~= "" then
				universeName = decoded.data[1].name
			end
		end
	end
	if universeName then
		state.gameName = universeName
	elseif not state.gameName then
		state.gameName = placeName
	end
	state.fetchingName = false
	state.nameFetched = state.gameName ~= nil

	if state.gameName then
		logLine("Game: " .. state.gameName
			.. " | Place: " .. tostring(placeName or "-")
			.. " | PlaceId " .. tostring(game.PlaceId)
			.. " | GameId " .. tostring(game.GameId))
		if state.gui then
			updateGameInfo()
		end
	else
		logLine("Game name not found, PlaceId " .. tostring(game.PlaceId))
	end
	return state.gameName, placeName
end

local function segmentsOf(inst)
	local names = {}
	local cur = inst
	while cur and cur ~= game do
		table.insert(names, 1, cur.Name)
		cur = cur.Parent
	end
	return canonicalSegments(names, LocalPlayer and LocalPlayer.Name)
end

local function runContextOf(inst)
	local ok, rc = pcall(function()
		return inst.RunContext
	end)
	if not ok or rc == nil then
		return nil
	end

	return tostring(rc):match("([^%.]+)$")
end

local function scanCandidates(filter, generation, scan)
	local function scanStale()
		return generation ~= nil
			and (generation ~= state.generation
				or genv.__SAKIZU_DECOMPILER ~= state)
	end
	local candidates = {}
	local noBytecode = {}
	local scanned = 0
	local filteredOut = 0

	local characters = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			characters[player.Character] = true
		end
	end
	local function inCharacter(inst)
		for char in pairs(characters) do
			if inst == char or inst:IsDescendantOf(char) then
				return true
			end
		end
		return false
	end

	local function consider(inst, fromWorkspace)
		if not isScriptClass(inst.ClassName) then
			return
		end
		if fromWorkspace and inCharacter(inst) then
			return
		end
		local segments = segmentsOf(inst)
		local runContext = runContextOf(inst)
		if classFilterKey(inst.ClassName, runContext)
			and not isCandidateClass(inst.ClassName, runContext, filter) then

			filteredOut += 1
			return
		end
		if not isCandidateClass(inst.ClassName, runContext) then
			table.insert(noBytecode, {
				segments = segments,
				path = table.concat(segments, "/"),
				className = inst.ClassName,
				reason = inst.ClassName == "CoreScript"
					and "Roblox internal CoreScript, skipped"
					or "server script, bytecode never reaches the client",
			})
			return
		end
		local ok, bytecode = pcall(getBytecode, inst)
		if not ok or type(bytecode) ~= "string" or #bytecode == 0 then
			table.insert(noBytecode, {
				segments = segments,
				path = table.concat(segments, "/"),
				className = inst.ClassName,
				reason = "getscriptbytecode empty or failed: " .. tostring(bytecode),
			})
			return
		end
		local hashKey, hashLabel = hashBytecode(bytecode)
		table.insert(candidates, {
			segments = segments,
			className = inst.ClassName,
			runContext = runContext,
			bytecode = bytecode,
			hashKey = hashKey,
			hashLabel = hashLabel,
		})
	end

	local scanComplete = true
	local function scanRoot(rootInst, fromWorkspace)
		if not rootInst then
			return
		end

		local stack = {}
		local children = rootInst:GetChildren()
		for i = #children, 1, -1 do
			table.insert(stack, children[i])
		end
		while #stack > 0 do
			if state.cancelled or scanStale() then
				scanComplete = false
				return
			end
			local inst = table.remove(stack)
			scanned += 1
			if scanned % CONFIG.scanYieldEvery == 0 then
				if not scanStale() then
					setStatus("SCANNING", scanned .. " instance", false)
				end
				task.wait()
			end
			if CONFIG.isSkippedPath(segmentsOf(inst), scan) then

			else
				consider(inst, fromWorkspace)
				local kids = inst:GetChildren()
			for i = #kids, 1, -1 do
					table.insert(stack, kids[i])
				end
			end
		end
	end

	for _, service in ipairs(game:GetChildren()) do
		if state.cancelled or scanStale() then
			scanComplete = false
			break
		end
		local name = service.Name
		if name == "Players" then

		elseif name == "Workspace" then
			local okScan, scanErr = pcall(scanRoot, service, true)
			if not okScan then
				scanComplete = false
				logLine("Workspace scan partly failed: " .. tostring(scanErr))
			end
		else
			local okScan, scanErr = pcall(scanRoot, service, false)
			if not okScan then
				scanComplete = false
				logLine(name .. " scan partly failed: " .. tostring(scanErr))
			end
		end
	end

	if LocalPlayer and not state.cancelled and not scanStale() then
		local okScan, scanErr = pcall(scanRoot, LocalPlayer, false)
		if not okScan then
			scanComplete = false
			logLine("LocalPlayer scan partly failed: " .. tostring(scanErr))
		end
	elseif not LocalPlayer then
		logLine("LocalPlayer not available, player runtime scripts are not included", "WARN")
	end

	if state.cancelled or scanStale() then
		scanComplete = false
	end
	return candidates, noBytecode, scanned, scanComplete, filteredOut
end

local folderCache = {}
local function ensureFolder(path)
	if not makeFolderFn then
		return false
	end
	if folderCache[path] then
		return true
	end
	local cur = ""
	for seg in path:gmatch("[^/]+") do
		cur = cur == "" and seg or (cur .. "/" .. seg)
		if not folderCache[cur] then
			local exists = false
			if isFolderFn then
				local ok, res = pcall(isFolderFn, cur)
				exists = ok and res == true
			end
			if not exists then
				pcall(makeFolderFn, cur)
				if isFolderFn then
					local ok2, res2 = pcall(isFolderFn, cur)
					if not (ok2 and res2 == true) then return false end
				end
			end
			folderCache[cur] = true
		end
	end
	folderCache[path] = true
	return true
end

local function parentFolderOf(fullPath)
	return fullPath:match("^(.*)/[^/]+$")
end

local function writeOutputFile(fullPath, content)
	local folder = parentFolderOf(fullPath)
	if folder then
		ensureFolder(folder)
	end
	local ok, err = pcall(writeFileFn, fullPath, content)
	if not ok and folder then

		local cur = ""
		for seg in folder:gmatch("[^/]+") do
			cur = cur == "" and seg or (cur .. "/" .. seg)
			folderCache[cur] = nil
		end
		ensureFolder(folder)
		ok, err = pcall(writeFileFn, fullPath, content)
	end
	return ok, err
end

local rateState = { nextSlot = 0 }

local apiHealth = {
	generation = -1,
	failures = 0,
	openUntil = 0,
	cooldown = BREAKER_BASE_COOLDOWN,
	probing = false,
}
local function resetApiHealth(generation)
	apiHealth.generation = generation
	apiHealth.failures = 0
	apiHealth.openUntil = 0
	apiHealth.cooldown = BREAKER_BASE_COOLDOWN
	apiHealth.probing = false
end

local function apiAlive(generation, isProbe)
	if generation ~= apiHealth.generation then
		return
	end
	apiHealth.failures = 0
	apiHealth.openUntil = 0
	apiHealth.cooldown = BREAKER_BASE_COOLDOWN
	if isProbe then apiHealth.probing = false end
end
local function apiDown(generation, isProbe)
	if generation ~= apiHealth.generation then
		return
	end
	apiHealth.failures += 1
	if isProbe then
		apiHealth.probing = false
		apiHealth.cooldown = nextBreakerCooldown(apiHealth.cooldown)
		apiHealth.openUntil = os.clock() + apiHealth.cooldown
		logLine("API still down, paused " .. apiHealth.cooldown .. "s before the next probe (STOP to cancel)", "WARN")
	elseif apiHealth.failures == BREAKER_THRESHOLD then
		apiHealth.openUntil = os.clock() + apiHealth.cooldown
		logLine(BREAKER_THRESHOLD .. " requests failed in a row, API down, paused " .. apiHealth.cooldown .. "s before one probe (STOP to cancel)", "WARN")
	end
end

local function waitInterruptible(seconds)
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if state.cancelled then
			return false
		end
		task.wait(math.min(0.1, deadline - os.clock()))
	end
	return not state.cancelled
end

local function decompileJob(job, outputDir, onProgress, generation, apiKey, options)
	local function stale()
		return generation ~= state.generation
			or genv.__SAKIZU_DECOMPILER ~= state
	end
	local api = APIS[apiKey] or APIS[DEFAULT_API]
	local filename = job.relPath:match("[^/]+$") or job.relPath
	local body = HttpService:JSONEncode(
		buildApiBody(apiKey, base64Encode(job.bytecode), filename, options))
	local attempt = 0
	local isProbe = false
	while true do
		if state.cancelled or stale() then
			if isProbe and apiHealth.generation == generation then
				apiHealth.probing = false
			end
			return false, "cancelled"
		end

		while apiHealth.openUntil > os.clock() or apiHealth.probing do
			if state.cancelled or stale() then
				return false, "cancelled"
			end
			if not waitInterruptible(0.25) then
				return false, "cancelled"
			end
		end
		if state.cancelled or stale() then
			return false, "cancelled"
		end
		if apiHealth.failures >= BREAKER_THRESHOLD then
			apiHealth.probing = true
			isProbe = true
		end
		attempt += 1

		local slot, newNext = reserveSlot(os.clock(), rateState.nextSlot, api.rateGap)
		rateState.nextSlot = newNext
		local waitFor = slot - os.clock()
		if waitFor > 0 and not waitInterruptible(waitFor) then
			if isProbe and apiHealth.generation == generation then
				apiHealth.probing = false
			end
			return false, "cancelled"
		end

		local okReq, res = pcall(httpRequest, {
			Url = api.url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = body,
		})

		local statusCode = nil
		local responseBody = nil
		local retryAfter = nil
		if okReq and type(res) == "table" then
			statusCode = res.StatusCode
			responseBody = res.Body
			if type(res.Headers) == "table" then
				for k, v in pairs(res.Headers) do
					if tostring(k):lower() == "retry-after" then
						retryAfter = tonumber(v)
					end
				end
			end
		end

		if okReq and statusCode == 200 and type(responseBody) == "string"
			and responseBody:find("%S") then

			local cleanBody = responseBody:gsub("^\239\187\191", "")
			local firstPos = cleanBody:find("%S")
			local head = cleanBody:sub(firstPos, firstPos + 200):lower()
			if head:sub(1, 1) == "<" or head:sub(1, 1) == "{"
				or head:sub(1, 1) == "["
				or head:match("^error[%s:]") or head:match("^invalid[%s:]")
				or head:match("^failed[%s:]") or head:match("^unauthorized")
				or head:match("^not found") then
				statusCode = 502
				responseBody = "API error body: "
					.. tostring(shortErrorBody(cleanBody) or "invalid body")
			else
			apiAlive(generation, isProbe)

			if stale() or state.cancelled then
				return false, "cancelled"
			end
			local okWrite, writeErr = writeOutputFile(outputDir .. "/" .. job.relPath, responseBody)
			if okWrite and job.writeAliases then
				for _, alias in ipairs(job.aliases) do
					if not job.aliasCollisions[alias] then
						local okAlias, aliasErr = writeOutputFile(
							outputDir .. "/" .. alias, responseBody)
						if not okAlias then
							okWrite, writeErr = false,
								"alias " .. alias .. ": " .. tostring(aliasErr)
						end
					end
				end
			end
			if not okWrite then
				return false, "writefile failed: " .. tostring(writeErr)
			end
			return true, nil, responseBody
			end
		end

		local reason
		if not okReq then
			reason = "request error: "
				.. tostring(shortErrorBody(tostring(res)) or "unknown")
		else
			reason = httpReason(statusCode, responseBody)
		end

		local isDown = (not okReq) or statusCode == nil or statusCode == 408
			or statusCode == 403 or statusCode == 404
			or (statusCode >= 500 and statusCode <= 599)
		local wasProbe = isProbe
		if isDown then
			apiDown(generation, isProbe)
		else
			apiAlive(generation, isProbe)
		end
		isProbe = false
		if wasProbe and isDown then

			attempt -= 1
		end

		local delay = retryDelay(statusCode, attempt, retryAfter)
		if not delay then
			return false, reason
		end

		if not stale() and apiHealth.openUntil <= os.clock()
			and not apiHealth.probing then
			logLine(string.format("%s, attempt %d in %ds (%s)",
				job.relPath, attempt, delay, reason), "RETRY")
		end
		if onProgress then
			onProgress(statusCode)
		end
		if not waitInterruptible(delay) then
			return false, "cancelled"
		end
	end
end

local function missingApis()
	local missing = {}
	if not getBytecode then
		table.insert(missing, "getscriptbytecode")
	end
	if not httpRequest then
		table.insert(missing, "request")
	end
	if not base64Encode then
		table.insert(missing, "base64encode")
	end
	if not writeFileFn then
		table.insert(missing, "writefile")
	end
	if not makeFolderFn then
		table.insert(missing, "makefolder")
	end
	if not readFileFn then
		table.insert(missing, "readfile")
	end
	if not isFileFn then
		table.insert(missing, "isfile")
	end
	return missing
end

local function resolveOutputDir(apiKey)
	local registryKey = CONFIG.cacheKey(game.GameId, game.PlaceId)
	local registered = state.games[registryKey]
		and state.games[registryKey][apiKey]
	if registered then
		ensureFolder(registered)
		return registered
	end
	if not state.gameName then
		fetchGameName()
	end
	local folderName = sanitizeGameFolderName(state.gameName or state.placeName)
	local nameKnown = folderName ~= ""
	if folderName == "" then
		folderName = tostring(game.PlaceId)
	end
	local outputDir = outputDirFor(apiKey, folderName)
	for key, entry in pairs(state.games) do
		if key ~= registryKey and type(entry) == "table"
			and entry[apiKey] == outputDir then
			outputDir = outputDir .. "_" .. tostring(game.PlaceId)
			break
		end
	end
	if readFileFn and isFileFn then
		for _, indexName in ipairs({ "_index.txt", "_index_partial.txt" }) do
			local indexPath = outputDir .. "/" .. indexName
			local okIs, exists = pcall(isFileFn, indexPath)
			if okIs and exists then
				local okRead, content = pcall(readFileFn, indexPath)
				if okRead and type(content) == "string" then
					local existingPlaceId = content:match("PlaceId:%s*(%d+)")
					if existingPlaceId and existingPlaceId ~= tostring(game.PlaceId) then
						logLine("Folder " .. outputDir .. " belongs to PlaceId " .. existingPlaceId .. ", using a PlaceId suffix for this dump", "WARN")
						outputDir = outputDir .. "_" .. tostring(game.PlaceId)
					end
				end
				break
			end
		end
	end
	ensureFolder(outputDir)
	if nameKnown then
		state.games[registryKey] = state.games[registryKey] or {}
		state.games[registryKey][apiKey] = outputDir
		state.saveGames()
	end
	return outputDir
end

local function runDump()
	local missing = missingApis()
	if #missing > 0 then
		setStatus("MISSING API", table.concat(missing, ", "), true)
		logLine("Executor is missing: " .. table.concat(missing, ", "))
		return
	end

	state.generation += 1
	local generation = state.generation
	local function stale()
		return generation ~= state.generation
			or genv.__SAKIZU_DECOMPILER ~= state
	end
	state.running = true
	state.cancelled = false
	state.cancelledAt = 0
	state.startedAt = os.clock()
	state.apiStatus = nil
	resetApiHealth(generation)

	local filter = table.clone(state.filter)
	local runScan = CONFIG.cloneScan(state.scan)
	local skipOnPaths = {}
	for _, row in ipairs(runScan.skipFolders) do
		table.insert(skipOnPaths, row.path)
	end
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	local api = APIS[apiKey]

	local runOptions = cloneOptions(apiKey, state.options[apiKey])
	local runFingerprint = optionsFingerprint(apiKey, runOptions)
	local legacyResume = countModifiedOptions(apiKey, runOptions) == 0
	startBtn.Text = "STOP"
	progressLabel.Text = "DECOMPILING"
	setStatus("SCANNING", "-", false)

	local outputDir = resolveOutputDir(apiKey)
	if state.gui then
		savedToLabel.Text = outputDir .. "/"
	end
	logLine("Output: " .. outputDir .. "/")
	logLine(string.format("Filter local=%s client=%s module=%s resume=true workspace=true skipDuplicate=%s skipFolders=%d",
		tostring(filter["local"]), tostring(filter.client), tostring(filter.module),
		tostring(runScan.skipDuplicate), #skipOnPaths))
	logLine("API: " .. api.label .. " " .. api.url)
	logLine("Options: " .. countModifiedOptions(apiKey, runOptions)
		.. " modified from defaults, fingerprint " .. runFingerprint)

	local doneMap = {}
	local progressReadable = true
	if readFileFn and isFileFn then
		local progressPath = outputDir .. "/_progress.txt"
		local okIs, exists = pcall(isFileFn, progressPath)
		if not okIs then
			progressReadable = false
			logLine("_progress.txt could not be checked, it will not be overwritten", "WARN")
		elseif exists then
			local okRead, content = pcall(readFileFn, progressPath)
			if not okRead or type(content) ~= "string" then
				progressReadable = false
				logLine("_progress.txt exists but could not be read, it will not be overwritten", "WARN")
			else
				doneMap = parseProgress(content)
				local n = 0
				for _ in pairs(doneMap) do
					n += 1
				end
				logLine("Resume: " .. n .. " files from previous runs")
			end
		end
	end

	local candidates, noBytecode, scanned, scanComplete, filteredOut = scanCandidates(filter, generation, runScan)
	logLine("Scan " .. (scanComplete and "complete" or "incomplete (cancelled)") .. ": " .. scanned .. " instances, " .. #candidates .. " script candidates, " .. #noBytecode .. " no bytecode, " .. filteredOut .. " filtered out")

	local jobs, planStats = planJobs(candidates, {
		skipDuplicate = runScan.skipDuplicate,
		resume = true,
		filter = filter,
		doneMap = doneMap,
		resumeFingerprint = runFingerprint,
		legacyResume = legacyResume,
		fileExists = function(relPath)
			if not isFileFn then
				return false
			end
			local ok, exists = pcall(isFileFn, outputDir .. "/" .. relPath)
			return ok and exists == true
		end,
	})

	table.clear(candidates)
	for _, job in ipairs(jobs) do
		job.hashKey = nil
	end

	local stats = {
		unique = planStats.unique,
		duplicates = planStats.duplicates,
		skipFolders = #skipOnPaths,
		resumed = planStats.resumed,
		noBytecode = #noBytecode,
		done = 0,
		ok = 0,
		fail = 0,
		inFlight = 0,
	}
	state.stats = stats
	logLine("Plan: " .. stats.unique .. " unique, " .. stats.duplicates .. " duplicates removed, " .. #skipOnPaths .. " skip folders, " .. stats.resumed .. " resumed")
	refreshStatus()

	local progressPath = outputDir .. "/_progress.txt"
	local progressLines = {}
	for path, hash in pairs(doneMap) do
		table.insert(progressLines, progressLine(hash, path))
	end
	local sinceFlush = 0
	local appendBroken = false
	local writeWarnings = 0

	if appendFileFn and isFileFn then
		local okIs, exists = pcall(isFileFn, progressPath)
		if okIs and not exists then
			local okCreate = pcall(writeFileFn, progressPath,
				#progressLines > 0 and (table.concat(progressLines, "\n") .. "\n") or "")
			if not okCreate then
				appendBroken = true
				writeWarnings += 1
				logLine("_progress.txt could not be created, resume is not safe for this run", "WARN")
			end
		end
	end
	local function flushProgress()
		if not progressReadable then return false end
		ensureFolder(outputDir)
		local ok, err = pcall(writeFileFn, progressPath,
			table.concat(progressLines, "\n") .. (#progressLines > 0 and "\n" or ""))
		if not ok then
			writeWarnings += 1
			logLine("Writing _progress.txt failed: " .. tostring(err), "WARN")
		end
		return ok
	end
	local function recordProgress(job)
		if stale() or not progressReadable then
			return
		end
		local line = progressLine(job.hashLabel .. "@" .. runFingerprint, job.relPath)
		table.insert(progressLines, line)
		if job.writeAliases then
			for _, alias in ipairs(job.aliases) do
				if not job.aliasCollisions[alias] then
					table.insert(progressLines, progressLine(
						job.hashLabel .. "@" .. runFingerprint, alias))
				end
			end
		end
		if appendFileFn and not appendBroken then
			local ok, err = pcall(appendFileFn, progressPath, line .. "\n")
			if not ok then
				appendBroken = true
				writeWarnings += 1
				logLine("appendfile failed (" .. tostring(err) .. "), progress switched to periodic rewrite", "WARN")
				flushProgress()
			end
		else
			sinceFlush += 1
			if sinceFlush >= 20 then
				sinceFlush = 0
				flushProgress()
			end
		end
	end

	local queue = {}
	for _, job in ipairs(jobs) do
		if job.skipResume then
			job.status = "RESUMED"
			stats.done += 1

		else
			table.insert(queue, job)
		end
	end
	refreshStatus()

	local nextIndex = 1
	local aliveWorkers = 0
	local finalizing = false
	local function worker()
		aliveWorkers += 1
		while not state.cancelled and not stale() do
			local job = queue[nextIndex]
			if not job then
				break
			end
			nextIndex += 1
			stats.inFlight += 1
			state.lastPath = job.relPath
			state.currentApi = api.label
			refreshStatus()

			local function onRetry(statusCode)
				if stale() or finalizing then return end
				if statusCode == 429 then
					state.apiStatus = { text = "RATE LIMITED", detail = "HTTP 429" }
				elseif statusCode then
					state.apiStatus = { text = "API DOWN", detail = "HTTP " .. statusCode }
				else
					state.apiStatus = { text = "API DOWN", detail = "request error" }
				end
				refreshStatus()
			end
			local callOk, ok, err = pcall(decompileJob, job, outputDir, onRetry, generation, apiKey, runOptions)
			if not callOk then
				ok, err = false, "worker error: " .. tostring(ok)
			end
			stats.inFlight -= 1
			job.bytecode = nil
			if stale() or finalizing then
				break
			elseif ok then
				job.status = "OK"
				stats.ok += 1
				logLine((job.relPath:match("[^/]+$") or job.relPath) .. " saved", "OK")
				state.apiStatus = nil
				recordProgress(job)
			elseif err == "cancelled" then
				job.status = "CANCELLED"
			else
				job.status = "FAIL"
				job.error = err
				stats.fail += 1
				logLine(job.relPath .. " :: " .. tostring(err), "FAIL")
			end
			if job.status ~= "CANCELLED" then
				stats.done += 1
			end
			refreshStatus()
		end
		aliveWorkers -= 1
	end

	setStatus(state.cancelled and "STOPPED" or "DECOMPILING", "-", false)
	local workerCount = math.min(api.concurrency, math.max(#queue, 1))
	for _ = 1, workerCount do
		task.spawn(worker)
	end

	local watchdogFired = false
	while aliveWorkers > 0 do
		task.wait(0.2)
		if state.cancelled and state.cancelledAt > 0
			and os.clock() - state.cancelledAt > 15 then
			watchdogFired = true
			finalizing = true
			logLine("Workers still hanging 15s after STOP, run finalized as cancelled", "WARN")
			break
		end
	end
	if watchdogFired then
		for _, job in ipairs(jobs) do
			if not job.status then
				job.status = "CANCELLED"
			end
		end
	end

	if stale() then
		logLine("Older run finished late, its final result was ignored", "WARN")
		return
	end

	flushProgress()

	local indexLines = {
		"Game: " .. tostring(state.gameName or "-"),
		"Place: " .. tostring(state.placeName or "-"),
		"PlaceId: " .. tostring(game.PlaceId),
		"GameId: " .. tostring(game.GameId),
		"PlaceVersion: " .. tostring(game.PlaceVersion),
		"Date: " .. os.date("%Y-%m-%d %H:%M:%S"),
		"API: " .. api.label .. " " .. api.url,
		"Options: " .. optionsSummary(apiKey, runOptions),
		"OptionsFingerprint: " .. runFingerprint,
		string.format("Filter local=%s client=%s module=%s resume=true workspace=true skipDuplicate=%s scanComplete=%s",
			tostring(filter["local"]), tostring(filter.client),
			tostring(filter.module), tostring(runScan.skipDuplicate),
			tostring(scanComplete)),
		"SkipFolders: " .. table.concat(skipOnPaths, ", "),
		"Note: old files from previous runs are not deleted automatically",
		string.format(
			"unique %d ok %d fail %d dup %d resumed %d no-bytecode %d cancelled %s",
			stats.unique, stats.ok, stats.fail, stats.duplicates,
			stats.resumed, stats.noBytecode, tostring(state.cancelled)
		),
		"",
	}
	local failedLines = {}
	for _, job in ipairs(jobs) do
		table.insert(indexLines, string.format(
			"%s\t%s\t%s\t%s",
			job.status or "PENDING", job.hashLabel, job.className, job.relPath
		))
		for _, alias in ipairs(job.aliases) do
			local note = ""
			if job.aliasCollisions and job.aliasCollisions[alias] then
				note = " :: PATH COLLISION, the file at this path belongs to another script"
			end
			table.insert(indexLines, "\tALIAS\t\t" .. alias .. note)
		end
		if job.status == "FAIL" then
			table.insert(failedLines, job.relPath .. " :: " .. tostring(job.error))
		end
	end
	for _, item in ipairs(noBytecode) do
		table.insert(indexLines, string.format(
			"NO_BYTECODE\t-\t%s\t%s :: %s", item.className, item.path, item.reason
		))
	end

	local completedRun = scanComplete and not state.cancelled
	local indexPath = outputDir .. (completedRun and "/_index.txt" or "/_index_partial.txt")
	local okIndex, indexErr = writeOutputFile(indexPath, table.concat(indexLines, "\n") .. "\n")
	if not okIndex then
		writeWarnings += 1
		logLine("Writing the index failed: " .. tostring(indexErr), "WARN")
	end
	if not completedRun then
		logLine("Partial index written to " .. indexPath .. ", previous complete _index.txt kept")
	end
	if completedRun then
		local failedContent = #failedLines > 0
			and (table.concat(failedLines, "\n") .. "\n")
			or "no failures\n"
		local okFailed, failedErr = writeOutputFile(outputDir .. "/_failed.txt", failedContent)
		if not okFailed then
			writeWarnings += 1
			logLine("Writing _failed.txt failed: " .. tostring(failedErr), "WARN")
		end
	end

	if watchdogFired then
		state.generation += 1
	end

	local elapsed = os.clock() - state.startedAt
	state.apiStatus = nil

	refreshStatus()
	if state.cancelled then
		setStatus("STOPPED", "time " .. formatEta(elapsed), false)
	elseif writeWarnings > 0 then
		setStatus("DONE + WARNING", "time " .. formatEta(elapsed), true)
	elseif stats.fail > 0 then
		setStatus("DONE", string.format("ok %d fail %d · %s",
			stats.ok, stats.fail, formatEta(elapsed)), true)
	else
		setStatus("DONE", "time " .. formatEta(elapsed), false)
	end
	logLine(string.format(
		"Finished in %s: ok %d, fail %d, duplicates %d, resumed %d, no bytecode %d, output %s/",
		formatEta(elapsed), stats.ok, stats.fail, stats.duplicates,
		stats.resumed, stats.noBytecode, outputDir
	))

	state.singleCacheDirty = true
	if genv.__SAKIZU_DECOMPILER == state then
		state.running = false
		if state.gui then
			startBtn.Text = "START DUMP"
		end
	end
end

local single = {
	tree = nil,
	path = {},
	selected = nil,
	source = nil,
	sourcePath = nil,
	busy = false,
	items = {},
	entries = {},
	busyToken = 0,
	cache = {},
	cacheDir = nil,
	cacheApi = nil,
	sourceJobPath = nil,
}
local singleBackBtn = mkButton(singlePage, "<", 12, 82, 34, 30, {
	TextSize = 13,
})
local singleCrumb = mkLabel(singlePage, "Press SCAN to build the tree", 54, 82, 142, 30, {
	BackgroundColor3 = FIELD,
	BackgroundTransparency = 0,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
	Font = Enum.Font.Code,
	TextSize = 10,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local singleScanBtn = mkButton(singlePage, "SCAN", 204, 82, 64, 30, {
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(10, 10, 10),
})
local singleSearch = mk("TextBox", singlePage, 12, 120, 256, 30, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
	Font = Enum.Font.Code,
	TextSize = 11,
	TextColor3 = WHITE,
	PlaceholderText = "Search in all folders...",
	PlaceholderColor3 = FAINT,
	Text = "",
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local singleScroll = mk("ScrollingFrame", singlePage, 12, 158, 256, 150, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = GREY,
})
local SINGLE_ROWS = 48
local singleRows = {}
for i = 1, SINGLE_ROWS do
	local btn = mkButton(singleScroll, "", 0, (i - 1) * 30, 248, 30, {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	})
	mk("Frame", btn, 0, 29, 248, 1, {
		BackgroundColor3 = Color3.fromRGB(27, 27, 27),
		BorderSizePixel = 0,
	})
	local accent = mk("Frame", btn, 0, 0, 3, 30, {
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Visible = false,
	})
	local badge = mkLabel(btn, "", 10, 7, 30, 16, {
		BorderColor3 = LINE,
		BorderSizePixel = 1,
		Font = Enum.Font.Code,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local name = mkLabel(btn, "", 48, 0, 152, 30, {
		Font = Enum.Font.Code,
		TextSize = 10,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local right = mkLabel(btn, "", 202, 0, 40, 30, {
		Font = Enum.Font.Code,
		TextSize = 10,
		TextColor3 = GREY,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	singleRows[i] = { btn = btn, accent = accent, badge = badge, name = name, right = right, onClick = nil }
	connect(btn.MouseButton1Click, function()
		local row = singleRows[i]
		if row.onClick then
			row.onClick()
		end
	end)
end
local singleSelectedCard = mk("Frame", singlePage, 12, 316, 256, 52, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
})
mkLabel(singleSelectedCard, "SELECTED", 10, 6, 100, 11, {
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = FAINT,
})
local singleSelectedPath = mkLabel(singleSelectedCard, "none", 10, 18, 236, 15, {
	Font = Enum.Font.Code,
	TextSize = 10,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local singleSelectedMeta = mkLabel(singleSelectedCard, "scan, then pick a script", 10, 34, 236, 13, {
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = GREY,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local singleDecompileBtn = mkButton(singlePage, "DECOMPILE THIS FILE", 12, 376, 256, 38, {
	BackgroundColor3 = Color3.fromRGB(51, 51, 51),
	BorderSizePixel = 0,
	TextSize = 11,
	TextColor3 = GREY,
})
local singleViewBtn = mkButton(singlePage, "VIEW SOURCE", 12, 422, 256, 38, {
	TextSize = 10,
	TextColor3 = GREY,
})

local sourceWin = mk("Frame", gui, 320, 90, 520, 420, {
	Name = "SourceWindow",
	BackgroundColor3 = Color3.fromRGB(10, 10, 10),
	BorderColor3 = LINE,
	BorderSizePixel = 2,
	Visible = false,
	Active = true,
})
mk("Frame", sourceWin, 0, 0, 520, 2, {
	Name = "TopAccent",
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
})
local sourceHeader = mk("Frame", sourceWin, 0, 2, 520, 32, {
	BackgroundColor3 = HEAD,
	BorderSizePixel = 0,
	Active = true,
})
local singleViewTitle = mkLabel(sourceHeader, "", 12, 0, 400, 32, {
	Font = Enum.Font.Code,
	TextSize = 10,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local singleViewClose = mkButton(sourceHeader, "x", 484, 4, 26, 24, {
	TextSize = 12,
})
local sourceFind = mk("TextBox", sourceWin, 12, 42, 220, 30, {
	BackgroundColor3 = FIELD,
	BorderColor3 = LINE,
	BorderSizePixel = 1,
	Font = Enum.Font.Code,
	TextSize = 11,
	TextColor3 = WHITE,
	PlaceholderText = "Find text...",
	PlaceholderColor3 = FAINT,
	Text = "",
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local sourceFindCount = mkLabel(sourceWin, "", 240, 42, 70, 30, {
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = GREY,
	TextXAlignment = Enum.TextXAlignment.Center,
})
local sourcePrevBtn = mkButton(sourceWin, "<", 316, 42, 34, 30, { TextSize = 12 })
local sourceNextBtn = mkButton(sourceWin, ">", 356, 42, 34, 30, { TextSize = 12 })
local sourceCopyBtn = mkButton(sourceWin, "COPY SOURCE", 396, 42, 112, 30, {
	TextSize = 10,
})
local singleViewScroll = mk("ScrollingFrame", sourceWin, 0, 80, 520, 340, {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollingDirection = Enum.ScrollingDirection.XY,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = GREY,
})
local sourceHighlight = mk("Frame", singleViewScroll, 0, 0, 520, 16, {
	BackgroundColor3 = Color3.fromRGB(95, 95, 95),
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 1,
})
local sourceState = {
	matches = {}, index = 0, query = "", charWidth = 8,
	lines = {}, rich = true, cache = {}, width = 520,
}
local refreshSourceLines
do

local sourceLinePool = {}
for _ = 1, 90 do
	local lineLabel = mkLabel(singleViewScroll, "", 8, 0, 500, 16, {
		Font = Enum.Font.Code,
		TextSize = 13,
		RichText = true,
		TextColor3 = Color3.fromRGB(178, 178, 178),
		TextWrapped = false,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false,
		ZIndex = 2,
	})
	table.insert(sourceLinePool, lineLabel)
end
refreshSourceLines = function()
	local first = math.max(math.floor(singleViewScroll.CanvasPosition.Y / 16), 0)
	for i, lineLabel in ipairs(sourceLinePool) do
		local lineNo = first + i
		local text = sourceState.lines[lineNo]
		if text == nil then
			lineLabel.Visible = false
		else
			local cached = sourceState.cache[lineNo]
			if cached == nil then
				cached = sourceState.rich and highlightSource(text) or text
				sourceState.cache[lineNo] = cached
			end
			lineLabel.Text = cached
			lineLabel.RichText = sourceState.rich
			lineLabel.Position = UDim2.fromOffset(8, (lineNo - 1) * 16)
			lineLabel.Size = UDim2.fromOffset(sourceState.width, 16)
			lineLabel.Visible = true
		end
	end
end
connect(singleViewScroll:GetPropertyChangedSignal("CanvasPosition"), refreshSourceLines)
end
local sourceResize = mkButton(sourceWin, "///", 496, 396, 24, 24, {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	TextSize = 12,
	TextColor3 = GREY,
})
state.sourceWin = sourceWin
state.sourceWinWasOpen = false
local positionSourceHighlight
local function layoutSourceWin()
	local w = sourceWin.Size.X.Offset
	local h = sourceWin.Size.Y.Offset
	sourceWin.TopAccent.Size = UDim2.fromOffset(w, 2)
	sourceHeader.Size = UDim2.fromOffset(w, 32)
	singleViewTitle.Size = UDim2.fromOffset(math.max(w - 56, 40), 32)
	singleViewClose.Position = UDim2.fromOffset(w - 36, 4)
	sourceFind.Size = UDim2.fromOffset(math.max(w - 300, 80), 30)
	sourceFindCount.Position = UDim2.fromOffset(math.max(w - 280, 92), 42)
	sourcePrevBtn.Position = UDim2.fromOffset(w - 204, 42)
	sourceNextBtn.Position = UDim2.fromOffset(w - 164, 42)
	sourceCopyBtn.Position = UDim2.fromOffset(w - 124, 42)
	singleViewScroll.Size = UDim2.fromOffset(w, math.max(h - 80, 40))
	sourceResize.Position = UDim2.fromOffset(w - 24, h - 24)
	refreshSourceLines()
	if positionSourceHighlight then
		positionSourceHighlight()
	end
end
makeDraggable(sourceHeader, sourceWin, nil)
do
	local resizing = false
	local resizeStart = nil
	local sizeStart = nil
	connect(sourceResize.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			resizing = true
			resizeStart = input.Position
			sizeStart = sourceWin.Size
		end
	end)
	connect(UserInputService.InputChanged, function(input)
		if not resizing then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local delta = input.Position - resizeStart
		local vp = gui.AbsoluteSize
		local maxW = vp.X > 0 and math.max(vp.X - sourceWin.Position.X.Offset - 8, 380) or 1400
		local maxH = vp.Y > 0 and math.max(vp.Y - sourceWin.Position.Y.Offset - 8, 240) or 1000
		sourceWin.Size = UDim2.fromOffset(
			math.clamp(sizeStart.X.Offset + delta.X, 380, maxW),
			math.clamp(sizeStart.Y.Offset + delta.Y, 240, maxH))
		layoutSourceWin()
	end)
	connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			resizing = false
		end
	end)
end
positionSourceHighlight = function()
	local match = sourceState.matches[sourceState.index]
	if not match then
		sourceHighlight.Visible = false
		return
	end
	local cw = sourceState.charWidth or 8
	sourceHighlight.Position = UDim2.fromOffset(
		8 + (match.col or 0) * cw, (match.line - 1) * 16)
	sourceHighlight.Size = UDim2.fromOffset(
		math.max(#sourceState.query, 1) * cw, 16)
	sourceHighlight.Visible = true
end
local function sourceGoToMatch()
	local match = sourceState.matches[sourceState.index]
	if not match then
		sourceFindCount.Text = #sourceState.matches == 0
			and (sourceState.query ~= "" and "0" or "") or ""
		sourceHighlight.Visible = false
		return
	end
	sourceFindCount.Text = sourceState.index .. "/" .. #sourceState.matches
	positionSourceHighlight()
	local cw = sourceState.charWidth or 8
	singleViewScroll.CanvasPosition = Vector2.new(
		math.max(8 + (match.col or 0) * cw - 60, 0),
		math.max((match.line - 1) * 16 - 60, 0))
end
local function sourceRunFind(step)
	local query = sourceFind.Text
	if query ~= sourceState.query then
		sourceState.query = query
		sourceState.matches = findMatches(single.source or "", query)
		sourceState.index = 0
	end
	if #sourceState.matches == 0 then
		sourceState.index = 0
		sourceGoToMatch()
		return
	end
	if sourceState.index == 0 and step < 0 then
		sourceState.index = #sourceState.matches
	else
		sourceState.index = (sourceState.index - 1 + step) % #sourceState.matches + 1
	end
	sourceGoToMatch()
end
connect(sourceNextBtn.MouseButton1Click, function()
	sourceRunFind(1)
end)
connect(sourcePrevBtn.MouseButton1Click, function()
	sourceRunFind(-1)
end)
connect(sourceFind.FocusLost, function(enterPressed)
	if enterPressed then
		sourceRunFind(1)
	end
end)
connect(sourceCopyBtn.MouseButton1Click, function()
	if not single.source then
		return
	end
	if setClipboardFn then
		local ok = pcall(setClipboardFn, single.source)
		sourceCopyBtn.Text = ok and "COPIED" or "COPY FAILED"
	else
		sourceCopyBtn.Text = "NO CLIPBOARD"
	end
	task.delay(1, function()
		if state.gui then
			sourceCopyBtn.Text = "COPY SOURCE"
		end
	end)
end)

local function singleNode()
	local node = single.tree
	if not node then
		return nil
	end
	for _, seg in ipairs(single.path) do
		node = node.dirs[seg]
		if not node then
			return nil
		end
	end
	return node
end

single.cacheFns = {}
do
single.cacheFns.refresh = function()
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	local fingerprint = optionsFingerprint(apiKey, state.options[apiKey])
	local legacy = countModifiedOptions(apiKey, state.options[apiKey]) == 0
	for _, entry in ipairs(single.entries) do
		if entry.job then
			local status = CONFIG.cacheStatus(
				single.cache[entry.job.relPath], entry.job.hashLabel,
				fingerprint, legacy)
			if status and single.cacheDir and isFileFn then
				local okIs, exists = pcall(isFileFn,
					single.cacheDir .. "/" .. entry.relPath)
				if not (okIs and exists) then
					status = nil
				end
			end
			entry.cacheStatus = status
		end
	end
end
single.cacheFns.load = function()
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	local outputDir = resolveOutputDir(apiKey)
	single.cacheDir = outputDir
	single.cacheApi = apiKey
	single.cache = {}
	if readFileFn and isFileFn then
		local progressPath = outputDir .. "/_progress.txt"
		local okIs, exists = pcall(isFileFn, progressPath)
		if okIs and exists then
			local okRead, content = pcall(readFileFn, progressPath)
			if okRead and type(content) == "string" then
				single.cache = parseProgress(content)
			end
		end
	end
	single.cacheFns.refresh()
end
single.cacheFns.source = function(entry)
	if not entry or not entry.job or not entry.cacheStatus
		or not single.cacheDir or not readFileFn then
		return false
	end
	local path = single.cacheDir .. "/" .. entry.job.relPath
	local okRead, content = pcall(readFileFn, path)
	if okRead and type(content) == "string" then
		single.source = content
		single.sourcePath = path
		single.sourceJobPath = entry.job.relPath
		return true
	end
	return false
end

end
local function renderSingleRows()
	local items = single.items
	local start = math.clamp(
		math.floor(singleScroll.CanvasPosition.Y / 30), 0,
		math.max(#items - 1, 0))
	for i, row in ipairs(singleRows) do
		local index = start + i
		local item = items[index]
		row.btn.Position = UDim2.fromOffset(0, (index - 1) * 30)
		row.btn.Visible = item ~= nil
		row.onClick = nil
		if item then
			if item.kind == "dir" then
				row.badge.Text = "DIR"
				row.badge.BackgroundTransparency = 1
				row.badge.TextColor3 = WHITE
				row.name.Text = item.label
				row.name.TextColor3 = WHITE
				row.right.Text = item.dir.count .. " >"
				row.accent.Visible = false
				row.onClick = function()
					table.insert(single.path, item.dir.name)
					singleScroll.CanvasPosition = Vector2.new(0, 0)
					refreshSingleView()
				end
			else
				local entry = item.entry
				row.badge.Text = entry.badge
				row.badge.BackgroundTransparency = entry.selectable and 0 or 1
				row.badge.BackgroundColor3 = WHITE
				row.badge.TextColor3 = entry.selectable
					and Color3.fromRGB(10, 10, 10) or FAINT
				row.name.Text = item.label
				row.name.TextColor3 = entry.selectable and WHITE or FAINT
				row.right.Text = entry.selectable and (entry.cacheStatus or "") or "no bc"
				row.accent.Visible = single.selected == entry
				if entry.selectable then
					row.onClick = function()
						single.selected = entry
						if not single.cacheFns.source(entry)
							and single.sourceJobPath ~= entry.job.relPath then
							single.source = nil
							single.sourcePath = nil
							single.sourceJobPath = nil
						end
						if state.sourceWin and state.sourceWin.Visible
							and state.sourceRefresh then
							if single.source
								and single.sourceJobPath == entry.job.relPath then
								state.sourceRefresh()
							else
								state.sourceWin.Visible = false
								state.sourceWinWasOpen = false
							end
						end
						refreshSingleView()
					end
				end
			end
		end
	end
end
connect(singleScroll:GetPropertyChangedSignal("CanvasPosition"), function()
	renderSingleRows()
end)

refreshSingleView = function()
	if not state.gui then
		return
	end
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	if single.tree and (single.cacheApi ~= apiKey or state.singleCacheDirty)
		and not single.busy then
		state.singleCacheDirty = false
		single.cacheFns.load()
		if single.selected and not single.cacheFns.source(single.selected) then
			single.source = nil
			single.sourcePath = nil
			single.sourceJobPath = nil
		end
		if state.sourceWin and state.sourceWin.Visible then
			if single.source and single.selected
				and single.sourceJobPath == single.selected.job.relPath
				and state.sourceRefresh then
				state.sourceRefresh()
			else
				state.sourceWin.Visible = false
				state.sourceWinWasOpen = false
			end
		end
	elseif single.tree then
		single.cacheFns.refresh()
	end
	if single.tree then
		singleCrumb.Text = "/" .. table.concat(single.path, " / ")
		singleScanBtn.Text = single.busy and "..." or "RESCAN"
	else
		singleCrumb.Text = single.busy and "Scanning..." or "Press SCAN to build the tree"
		singleScanBtn.Text = single.busy and "..." or "SCAN"
	end

	local items = {}
	local query = singleSearch.Text
	if single.tree and query ~= "" then
		for _, entry in ipairs(searchSingleTree(single.tree, query, 1000)) do
			table.insert(items, { kind = "file", entry = entry, label = entry.relPath })
		end
	elseif single.tree then
		local node = singleNode()
		if node then
			for _, dir in ipairs(node.dirList) do
				table.insert(items, { kind = "dir", dir = dir, label = dir.name })
			end
			for _, entry in ipairs(node.files) do
				table.insert(items, { kind = "file", entry = entry, label = entry.name })
			end
		end
	end
	single.items = items
	renderSingleRows()
	singleScroll.CanvasSize = UDim2.new(0, 0, 0, #items * 30)

	if single.selected then
		singleSelectedPath.Text = single.selected.relPath
		singleSelectedMeta.Text = single.selected.className
			.. " · " .. APIS[apiKey].label
			.. " · " .. countModifiedOptions(apiKey, state.options[apiKey])
			.. " modified"
			.. (single.selected.cacheStatus
				and (" · " .. string.upper(single.selected.cacheStatus)) or "")
	else
		singleSelectedPath.Text = "none"
		singleSelectedMeta.Text = single.tree
			and "pick a script" or "scan, then pick a script"
	end
	local canDecompile = single.selected ~= nil and not single.busy
		and not state.running
	singleDecompileBtn.BackgroundColor3 = canDecompile and WHITE
		or Color3.fromRGB(51, 51, 51)
	singleDecompileBtn.TextColor3 = canDecompile
		and Color3.fromRGB(10, 10, 10) or GREY
	singleDecompileBtn.Text = single.busy and "WORKING..."
		or (single.selected and single.selected.cacheStatus
			and "RE-DECOMPILE" or "DECOMPILE THIS FILE")
	local hasSource = single.source ~= nil and single.selected ~= nil
		and single.sourceJobPath == single.selected.job.relPath
	singleViewBtn.TextColor3 = hasSource and WHITE or GREY
end

connect(singleBackBtn.MouseButton1Click, function()
	if #single.path > 0 then
		table.remove(single.path)
		singleScroll.CanvasPosition = Vector2.new(0, 0)
		refreshSingleView()
	end
end)
connect(singleSearch:GetPropertyChangedSignal("Text"), function()
	singleScroll.CanvasPosition = Vector2.new(0, 0)
	refreshSingleView()
end)
connect(singleViewClose.MouseButton1Click, function()
	sourceWin.Visible = false
	state.sourceWinWasOpen = false
end)
local function openSourceWindow()
	if not single.source then
		return
	end
	singleViewTitle.Text = single.sourcePath or ""
	local display = single.source:gsub("\t", "    ")
	local splitLines = {}
	local longest = 0
	for line in (display .. "\n"):gmatch("([^\n]*)\n") do
		table.insert(splitLines, line)
		longest = math.max(longest, #line)
	end
	local height = #splitLines * 16 + 8

	local charWidth = 8
	local okMeasure, textSize = pcall(function()
		return game:GetService("TextService"):GetTextSize(
			string.rep("M", 100), 13, Enum.Font.Code, Vector2.new(100000, 100))
	end)
	if okMeasure and textSize and textSize.X > 0 then
		charWidth = textSize.X / 100
	end
	sourceState.charWidth = charWidth
	sourceState.lines = splitLines
	sourceState.rich = #display <= 200000
	sourceState.cache = {}
	local width = math.max(longest * charWidth + 24, sourceWin.Size.X.Offset)
	sourceState.width = width
	singleViewScroll.CanvasSize = UDim2.new(0, width, 0, height)
	singleViewScroll.CanvasPosition = Vector2.new(0, 0)
	refreshSourceLines()
	sourceState.query = ""
	sourceState.matches = {}
	sourceState.index = 0
	sourceFind.Text = ""
	sourceFindCount.Text = ""
	sourceHighlight.Visible = false

	local vp = gui.AbsoluteSize
	local w = sourceWin.Size.X.Offset
	local h = sourceWin.Size.Y.Offset
	if sourceWin.Visible then
		layoutSourceWin()
		return
	end
	if vp.X > 0 and vp.Y > 0 then
		w = math.min(w, math.max(vp.X - 16, 380))
		h = math.min(h, math.max(vp.Y - 16, 240))
		sourceWin.Size = UDim2.fromOffset(w, h)
		sourceWin.Position = UDim2.fromOffset(
			math.clamp(root.Position.X.Offset + ROOT_W + 12, 8,
				math.max(vp.X - w - 8, 8)),
			math.clamp(root.Position.Y.Offset, 8,
				math.max(vp.Y - h - 8, 8)))
	end
	layoutSourceWin()
	sourceWin.Visible = true
	state.sourceWinWasOpen = false
end
state.sourceRefresh = openSourceWindow
connect(singleViewBtn.MouseButton1Click, openSourceWindow)

local function singleSetBusy(busy, token)
	if busy then
		single.busy = true
		single.busyToken = token or single.busyToken
		state.running = true
		startBtn.Text = "STOP"
	else
		if not single.busy
			or (token and token ~= single.busyToken) then
			return
		end
		single.busy = false
		single.busyToken = 0
		state.running = false
		if state.gui then
			startBtn.Text = "START DUMP"
		end
	end
	refreshSingleView()
end

local function singleWatchdog(token)
	task.wait(15)
	if single.busy and single.busyToken == token
		and genv.__SAKIZU_DECOMPILER == state then
		state.generation += 1
		state.cancelled = false
		singleSetBusy(false, token)
		setStatus("STOPPED", "single request timed out", false)
		logLine("Single request did not finish after STOP, unlocked", "WARN")
	end
end

local function singleScan()
	if single.busy or state.running then
		return
	end
	local missing = missingApis()
	if #missing > 0 then
		logLine("Executor is missing: " .. table.concat(missing, ", "), "WARN")
		return
	end
	state.generation += 1
	local token = state.generation
	state.cancelled = false
	state.cancelledAt = 0
	local filter = table.clone(state.filter)
	singleSetBusy(true, token)
	local candidates, noBytecode, _scanned, scanComplete, _filteredOut =
		scanCandidates(filter, token, CONFIG.cloneScan(state.scan))
	if token ~= state.generation
		or genv.__SAKIZU_DECOMPILER ~= state then
		singleSetBusy(false, token)
		return
	end
	if state.cancelled then
		singleSetBusy(false, token)
		setStatus("STOPPED", "single scan cancelled", false)
		logLine("Single scan cancelled", "WARN")
		return
	end

	local jobs, planStats = planJobs(candidates, {
		skipDuplicate = state.scan.skipDuplicate,
		filter = filter,
	})
	table.clear(candidates)
	local entries = {}
	local badgeOf = { LocalScript = "L", ModuleScript = "M", Script = "C" }
	for _, job in ipairs(jobs) do
		job.hashKey = nil
		table.insert(entries, {
			segments = job.segments,
			name = job.segments[#job.segments] .. ".lua",
			relPath = job.relPath,
			className = job.className,
			badge = badgeOf[job.className] or "?",
			selectable = true,
			job = job,
		})
		for _, alias in ipairs(job.aliases) do
			local segs = {}
			for seg in alias:gmatch("[^/]+") do
				table.insert(segs, (seg:gsub("%.lua$", "")))
			end
			table.insert(entries, {
				segments = segs,
				name = segs[#segs] .. ".lua",
				relPath = alias,
				className = job.className,
				badge = badgeOf[job.className] or "?",
				selectable = true,
				job = job,
			})
		end
	end
	for _, item in ipairs(noBytecode) do
		if item.segments then
			table.insert(entries, {
				segments = item.segments,
				name = item.segments[#item.segments] .. ".lua",
				relPath = item.path .. ".lua",
				className = item.className,
				badge = "S",
				selectable = false,
			})
		end
	end
	single.entries = entries
	single.tree = buildSingleTree(entries)
	single.cacheFns.load()
	single.path = {}
	single.selected = nil
	single.source = nil
	single.sourcePath = nil
	single.sourceJobPath = nil
	if state.sourceWin then
		state.sourceWin.Visible = false
		state.sourceWinWasOpen = false
	end
	singleSetBusy(false, token)
	setStatus("READY", #entries .. " scripts in tree", false)
	logLine(string.format(
		"Single tree built: %d scripts, %d unique, %d no bytecode, scan %s",
		#entries, planStats.unique, #noBytecode,
		scanComplete and "complete" or "incomplete"))
end

local function singleDecompile()
	if single.busy or state.running or not single.selected then
		return
	end
	local entry = single.selected
	local job = entry.job
	local apiKey = APIS[state.api] and state.api or DEFAULT_API
	local api = APIS[apiKey]
	local runOptions = cloneOptions(apiKey, state.options[apiKey])
	local runFingerprint = optionsFingerprint(apiKey, runOptions)
	state.generation += 1
	local generation = state.generation
	state.cancelled = false
	state.cancelledAt = 0
	resetApiHealth(generation)
	singleSetBusy(true, generation)
	local outputDir = resolveOutputDir(apiKey)
	logLine("Single decompile: " .. entry.relPath
		.. " via " .. api.label .. ", fingerprint " .. runFingerprint)
	local callOk, ok, err, source = pcall(decompileJob, job, outputDir,
		function(statusCode)
			if generation ~= state.generation
				or genv.__SAKIZU_DECOMPILER ~= state then
				return
			end
			if statusCode == 429 then
				state.apiStatus = { text = "RATE LIMITED", detail = "HTTP 429" }
			elseif statusCode then
				state.apiStatus = { text = "API DOWN", detail = "HTTP " .. statusCode }
			else
				state.apiStatus = { text = "API DOWN", detail = "request error" }
			end
			refreshStatus()
		end, generation, apiKey, runOptions)
	if not callOk then
		ok, err, source = false, "worker error: " .. tostring(ok), nil
	end
	if generation ~= state.generation
		or genv.__SAKIZU_DECOMPILER ~= state then
		singleSetBusy(false, generation)
		return
	end
	state.apiStatus = nil
	if ok then
		single.source = source
		single.sourcePath = outputDir .. "/" .. job.relPath
		single.sourceJobPath = job.relPath
		single.cacheDir = outputDir
		single.cacheApi = apiKey
		single.cache[job.relPath] = job.hashLabel .. "@" .. runFingerprint
		single.cacheFns.refresh()

		local progressPath = outputDir .. "/_progress.txt"
		local progressLines = {}
		local progressReadable = true
		if readFileFn and isFileFn then
			local okIs, exists = pcall(isFileFn, progressPath)
			if not okIs then
				progressReadable = false
			elseif exists then
				local okRead, content = pcall(readFileFn, progressPath)
				if okRead and type(content) == "string" then
					for path, hash in pairs(parseProgress(content)) do
						table.insert(progressLines, progressLine(hash, path))
					end
				else
					progressReadable = false
				end
			end
		end
		table.insert(progressLines,
			progressLine(job.hashLabel .. "@" .. runFingerprint, job.relPath))
		local okProgress, progressErr = true, nil
		if progressReadable then
			okProgress, progressErr = pcall(writeFileFn, progressPath,
				table.concat(progressLines, "\n") .. "\n")
		else
			okProgress, progressErr = false, "_progress.txt could not be read, left untouched"
		end
		if not okProgress then
			logLine("Single progress could not be saved: "
				.. tostring(progressErr), "WARN")
		end
		logLine(entry.relPath .. " saved to " .. single.sourcePath, "OK")
		if sourceWin.Visible then
			openSourceWindow()
		end
	else
		logLine(entry.relPath .. " :: " .. tostring(err), "FAIL")
	end
	singleSetBusy(false, generation)
	if ok then
		setStatus("DONE", entry.name .. " saved", false)
	elseif err == "cancelled" then
		setStatus("STOPPED", "single decompile cancelled", false)
	else
		setStatus("FAILED", tostring(err), true)
	end
end

connect(singleScanBtn.MouseButton1Click, function()
	local jobToken = state.generation + 1
	task.spawn(function()
		local okRun, runErr = pcall(singleScan)
		if not okRun and single.busyToken == jobToken then
			singleSetBusy(false, jobToken)
			setStatus("FAILED", tostring(runErr), true)
			logLine("Single scan failed: " .. tostring(runErr), "FAIL")
		end
	end)
end)
connect(singleDecompileBtn.MouseButton1Click, function()
	local jobToken = state.generation + 1
	task.spawn(function()
		local okRun, runErr = pcall(singleDecompile)
		if not okRun and single.busyToken == jobToken then
			singleSetBusy(false, jobToken)
			setStatus("FAILED", tostring(runErr), true)
			logLine("Single decompile failed: " .. tostring(runErr), "FAIL")
		end
	end)
end)
refreshSingleView()

connect(startBtn.MouseButton1Click, function()
	if state.running then
		state.cancelled = true
		state.cancelledAt = os.clock()
		setStatus("STOPPING", "-", false)
		logLine("Stop requested")
		if single.busy then
			task.spawn(singleWatchdog, single.busyToken)
		end
	else
		local runGeneration = state.generation
		task.spawn(function()
			local okRun, runErr = pcall(runDump)
			if not okRun and state.generation <= runGeneration + 1
				and not single.busy then
				state.running = false
				startBtn.Text = "START DUMP"
				setStatus("FAILED", tostring(runErr), true)
				logLine("Dump failed: " .. tostring(runErr), "FAIL")
			end
		end)
	end
end)

local missing = missingApis()
if #missing > 0 then
	setStatus("MISSING API", table.concat(missing, ", "), true)
	logLine("Executor is missing: " .. table.concat(missing, ", "))
end
task.spawn(fetchGameName)

return state
