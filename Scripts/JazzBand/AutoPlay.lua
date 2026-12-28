local LOGIC = {}
LOGIC.PLACE_ID = 115705328300641
LOGIC.WEIGHT = { Perfect = 1, Great = 0.75, Good = 0.5, Bad = 0.25, Miss = 0 }
LOGIC.PRESETS = {
	FLAWLESS = { Great = 0, Good = 0, Miss = 0, Jitter = 6, Offset = 0 },
	HUMANIZE = { Great = 8, Good = 2, Miss = 0, Jitter = 12, Offset = 0 },
}
LOGIC.FLAWLESS_MIN_MS = -14
LOGIC.FLAWLESS_MAX_MS = 11
LOGIC.MARQUEE_GAP = 36

function LOGIC.tierOf(deltaMs)
	local a = math.abs(deltaMs)
	if a <= 33 then return "Perfect" end
	if a <= 65 then return "Great" end
	if a <= 100 then return "Good" end
	if a <= 140 then return "Bad" end
	return "Miss"
end

function LOGIC.gapCaps(prevGap, nextGap)
	local early = 0.135
	local late = 0.135
	if prevGap then early = math.min(early, math.max(0, prevGap * 0.5 - 0.005)) end
	if nextGap then late = math.min(late, math.max(0, nextGap * 0.5 - 0.005)) end
	return early, late
end

function LOGIC.nextDrift(drift, rand)
	drift = drift + (rand * 2 - 1) * 4
	if drift > 8 then drift = 16 - drift end
	if drift < -8 then drift = -16 - drift end
	return math.clamp(drift, -8, 8)
end

function LOGIC.bandMagnitude(tier, rand)
	if tier == "Great" then return 42 + rand * 18 end
	if tier == "Good" then return 74 + rand * 20 end
	if tier == "Bad" then return 110 + rand * 22 end
	return 0
end

function LOGIC.presetPlan(params, roll, signRand, magRand, driftMs, gaussMs)
	local missP = math.clamp(params.Miss or 0, 0, 100) / 100
	local greatP = math.clamp(params.Great or 0, 0, 100) / 100
	local goodP = math.clamp(params.Good or 0, 0, 100) / 100
	local offset = params.Offset or 0
	if roll < missP then
		return "Miss", nil
	elseif roll < missP + greatP then
		local mag = LOGIC.bandMagnitude("Great", magRand)
		return "Great", (signRand < 0.5 and -mag or mag) + offset
	elseif roll < missP + greatP + goodP then
		local mag = LOGIC.bandMagnitude("Good", magRand)
		return "Good", (signRand < 0.5 and -mag or mag) + offset
	end
	local jitter = math.clamp(params.Jitter or 0, 0, 30)
	local target = driftMs + gaussMs * (jitter / 3) + offset
	return "Perfect", math.clamp(target, -30, 30)
end

function LOGIC.flawlessTarget(driftMs, gaussMs, jitterMs)
	local target = driftMs + gaussMs * (math.clamp(jitterMs or 6, 0, 30) / 3)
	return math.clamp(target, LOGIC.FLAWLESS_MIN_MS, LOGIC.FLAWLESS_MAX_MS)
end

function LOGIC.scoreTier(requiredAvg, roll)
	local avg = math.clamp(requiredAvg, 0, 1)
	local bands = {
		{ hi = 1, lo = 0.75, a = "Perfect", b = "Great" },
		{ hi = 0.75, lo = 0.5, a = "Great", b = "Good" },
		{ hi = 0.5, lo = 0.25, a = "Good", b = "Bad" },
		{ hi = 0.25, lo = 0, a = "Bad", b = "Miss" },
	}
	for _, band in ipairs(bands) do
		if avg >= band.lo then
			local pA = (avg - band.lo) / (band.hi - band.lo)
			if roll < pA then return band.a end
			return band.b
		end
	end
	return "Miss"
end

function LOGIC.scoreTarget(tier, signRand, magRand, driftMs, gaussMs)
	if tier == "Miss" then return nil end
	if tier == "Perfect" then
		return math.clamp(driftMs + gaussMs * 2, -24, 24)
	end
	local mag = LOGIC.bandMagnitude(tier, magRand)
	return signRand < 0.5 and -mag or mag
end

function LOGIC.noteWeight(tier, isHold)
	local head = LOGIC.WEIGHT[tier] or 0
	if not isHold then return head end
	if tier == "Miss" then return 0 end
	return 0.4 * head + 0.6
end

function LOGIC.requiredAvg(mid, total, actualWeight, remaining)
	if remaining <= 0 then return 0 end
	return math.clamp((mid * total - actualWeight) / remaining, 0, 1)
end

function LOGIC.noteIdentity(note)
	return string.format("%.4f|%d|%.4f|%s|%s|%s|%s", note.T or 0, note.Lane or 0,
		note.Hold or 0, tostring(note.Chord), tostring(note.Flick),
		tostring(note.Solo), tostring(note.Expr))
end

function LOGIC.inWindow(windows, t)
	if type(windows) ~= "table" then return false end
	for _, w in ipairs(windows) do
		if type(w) == "table" and w.StartT and w.EndT and t >= w.StartT and t < w.EndT then
			return true
		end
	end
	return false
end

function LOGIC.pressServerTime(startTime, noteT, lead, audioOffset, delta)
	return startTime + noteT - (lead or 0) + (audioOffset or 0) + (delta or 0)
end

function LOGIC.holdReleaseDelta(holdLen, rand)
	return holdLen + 0.04 + rand * 0.03
end

function LOGIC.tapReleaseDelta(nextSameLaneGap, holdTailRemaining)
	local rel = 0.06
	if holdTailRemaining and holdTailRemaining > 0 then
		rel = math.max(rel, holdTailRemaining + 0.04)
	end
	if nextSameLaneGap then
		rel = math.min(rel, math.max(0.03, nextSameLaneGap - 0.06))
	end
	return math.max(0.03, rel)
end

function LOGIC.durationText(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function LOGIC.countdownText(seconds)
	if seconds <= 0 then return "0:00" end
	return LOGIC.durationText(seconds)
end

function LOGIC.songDuration(song)
	if type(song) ~= "table" then return nil end
	local data = song.Data or song
	local bars = data.Bars or song.Bars
	local meter = data.Meter or song.Meter
	local bpm = data.BPM or song.BPM
	if type(bars) == "number" and type(meter) == "number" and type(bpm) == "number" and bpm > 0 then
		return bars * meter * 60 / bpm
	end
	return nil
end

function LOGIC.marqueeOffset(elapsed, textW, clipW)
	if textW <= clipW then return 0 end
	local scrollDist = textW + LOGIC.MARQUEE_GAP
	local scrollTime = scrollDist / 22
	local cycle = 1 + scrollTime + 1
	local t = elapsed % cycle
	if t < 1 then return 0 end
	if t < 1 + scrollTime then return (t - 1) * 22 end
	return scrollDist
end

function LOGIC.assignTargets(entries, opts)
	local total, doneCount, doneWeight = 0, 0, 0
	for _, e in ipairs(entries) do
		if not e.standin and not e.improv then
			total += 1
			if e.done then
				doneCount += 1
				doneWeight += e.weight or 0
			end
		end
	end
	local remaining = total - doneCount
	local drift = opts.drift or 0
	for _, e in ipairs(entries) do
		if not e.done and not e.standin and not e.improv then
			drift = LOGIC.nextDrift(drift, opts.rand())
			local tier, targetMs
			if opts.preset == "FLAWLESS" then
				tier = "Perfect"
				targetMs = LOGIC.flawlessTarget(drift, opts.gauss(), opts.params.Jitter)
			elseif opts.preset == "SCORE" then
				local avg = LOGIC.requiredAvg(opts.mid, total, doneWeight, remaining)
				tier = LOGIC.scoreTier(avg, opts.rand())
				targetMs = LOGIC.scoreTarget(tier, opts.rand(), opts.rand(), drift, opts.gauss())
			else
				tier, targetMs = LOGIC.presetPlan(opts.params, opts.rand(), opts.rand(), opts.rand(), drift, opts.gauss())
			end
			if targetMs then
				local earlyCap, lateCap = LOGIC.gapCaps(e.prevGap, e.nextGap)
				targetMs = math.clamp(targetMs, -earlyCap * 1000, lateCap * 1000)
				tier = LOGIC.tierOf(targetMs)
			end
			e.tier = tier
			e.targetMs = targetMs
			e.weight = LOGIC.noteWeight(tier, (e.note.Hold or 0) > 0)
			doneWeight += e.weight
			remaining -= 1
		end
	end
	return total, doneCount, drift
end

function LOGIC.levelFromXp(xp)
	xp = math.max(0, xp or 0)
	local level = 1
	while level < 100 do
		local a = level
		local base = a * 100 + a * 15 * (a - 1) / 2
		if base > xp then break end
		level += 1
	end
	local a = level - 1
	local base = a * 100 + a * 15 * (a - 1) / 2
	local b = level
	local nextBase = b * 100 + b * 15 * (b - 1) / 2
	return level, xp - base, math.max(1, nextBase - base)
end

function LOGIC.runKey(sessionId, songId, chair, startTime)
	return table.concat({ tostring(sessionId), tostring(songId), tostring(chair),
		string.format("%.3f", startTime or 0) }, "|")
end

function LOGIC.chartLength(songDuration, startTime, endTime, sheetEndT)
	local length = nil
	local function consider(value)
		if type(value) == "number" and value > 0 and (length == nil or value > length) then
			length = value
		end
	end
	consider(songDuration)
	if type(startTime) == "number" and type(endTime) == "number" then
		consider(endTime - startTime)
	end
	consider(sheetEndT)
	return length
end

function LOGIC.isPastEnd(judged, songLength)
	return songLength ~= nil and judged ~= nil and judged > songLength + 1.5
end

function LOGIC.schedulerPastEnd(kind, judged, songLength)
	return (kind == "Live" or kind == "Fallback")
		and LOGIC.isPastEnd(judged, songLength)
end

function LOGIC.latchDecision(latchKey, runKey, kind, phase, judged, songLength, runEnded)
	if LOGIC.schedulerPastEnd(kind, judged, songLength) then
		return true, false
	end
	local withinLength = judged ~= nil and songLength ~= nil and judged < songLength
	if runEnded and not (phase == "Performing" and withinLength) then
		return true, false
	end
	local phaseAllow = { Reveal = true, Prepare = true, Performing = true, EncoreIntro = true }
	if (kind == "Live" or kind == "Fallback") and phase ~= nil
		and not phaseAllow[phase] then
		return true, false
	end
	if latchKey ~= nil and latchKey == runKey
		and phase == "Performing" and songLength == nil then
		return true, false
	end
	return false, latchKey ~= nil
end

LOGIC.FAMILY_ORDER = {
	"Alto Saxophone", "Tenor Saxophone", "Baritone Saxophone", "Trumpet",
	"Trombone", "Drums", "Bass", "Piano", "Guitar", "Accessory",
}
LOGIC.MAX_FAMILY_XP = 82665
LOGIC.LEGEND_REP = 500
LOGIC.MID_JOIN_MIN_LEFT = 18

function LOGIC.validMasterySelect(select, order)
	order = type(order) == "table" and order or LOGIC.FAMILY_ORDER
	if select == "AUTO" then return "AUTO" end
	for _, fam in ipairs(order) do
		if select == fam then return fam end
	end
	return "AUTO"
end

function LOGIC.masterySelectOptions(order)
	order = type(order) == "table" and order or LOGIC.FAMILY_ORDER
	local out = { "AUTO" }
	for _, fam in ipairs(order) do table.insert(out, fam) end
	return out
end

function LOGIC.masterySelectLabel(select, target)
	select = LOGIC.validMasterySelect(select)
	if select ~= "AUTO" then return LOGIC.shortFamilyName(select) end
	if target then return "AUTO (" .. LOGIC.shortFamilyName(target) .. ")" end
	return "AUTO (ALL MAX)"
end

LOGIC.MASTERY_DROPDOWN = {
	X = 10, Y = 68, W = 204, H = 24,
	LabelX = 8, LabelW = 48, ValueX = 58, ValueW = 118,
	ArrowX = 180, ArrowW = 24,
	ListY = 94, ListH = 128, OptionW = 196, OptionH = 24,
	RootH = 362, PageH = 268, HopToggleY = 32, HopY = 230,
}

LOGIC.FAMILY_SHORT = {
	["Alto Saxophone"] = "ALTO SAX", ["Tenor Saxophone"] = "TENOR SAX",
	["Baritone Saxophone"] = "BARI SAX", Trumpet = "TRUMPET",
	Trombone = "TROMBONE", Drums = "DRUMS", Bass = "BASS",
	Piano = "PIANO", Guitar = "GUITAR", Accessory = "ACCESSORY",
}

function LOGIC.shortFamilyName(family)
	return LOGIC.FAMILY_SHORT[family] or string.upper(tostring(family or ""))
end

function LOGIC.masteryOptionRow(name, select, target, families, levelOf)
	local selected = name == LOGIC.validMasterySelect(select)
	local left = name == "AUTO" and "AUTO" or LOGIC.shortFamilyName(name)
	if selected then left = "\u{2713} " .. left end
	local right
	if name == "AUTO" then
		right = target and LOGIC.shortFamilyName(target) or "ALL MAX"
	else
		local xp = type(families) == "table" and (tonumber(families[name]) or 0) or 0
		local level = nil
		if type(levelOf) == "function" then
			local ok, lv = pcall(levelOf, xp)
			if ok and type(lv) == "number" then level = lv end
		end
		if not level then level = LOGIC.levelFromXp(xp) end
		right = "Lv" .. math.clamp(math.floor(level), 1, 100)
	end
	return left, right, selected
end

function LOGIC.pickMasteryTarget(families, lock, order, select)
	families = type(families) == "table" and families or {}
	order = type(order) == "table" and order or LOGIC.FAMILY_ORDER
	select = LOGIC.validMasterySelect(select, order)
	if select ~= "AUTO" then
		if (tonumber(families[select]) or 0) < LOGIC.MAX_FAMILY_XP then
			return select, select, "manual"
		end
		return nil, select, "manual-maxed"
	end
	local known = {}
	for _, fam in ipairs(order) do known[fam] = true end
	if lock and known[lock] and (tonumber(families[lock]) or 0) < LOGIC.MAX_FAMILY_XP then
		return lock, lock, "locked"
	end
	local best, bestXp = nil, -1
	for _, fam in ipairs(order) do
		local xp = tonumber(families[fam]) or 0
		if xp < LOGIC.MAX_FAMILY_XP and xp > bestXp then
			best, bestXp = fam, xp
		end
	end
	if not best then return nil, nil, "complete" end
	local reason = "initial"
	if lock and known[lock] then reason = "next-after-max" end
	if lock and not known[lock] then reason = "lock-unknown" end
	return best, best, reason
end

function LOGIC.resolveMasteryTarget(families, lock, order, select, on, phase, currentTarget)
	local target, newLock, reason = LOGIC.pickMasteryTarget(families, lock, order, select)
	if on and phase == "Performing" and currentTarget and target ~= currentTarget then
		return currentTarget, currentTarget, "retarget-next-window", true
	end
	return target, newLock, reason, false
end

LOGIC.FALLBACK_DIFFICULTIES = {
	{ Id = "Beginner" }, { Id = "Easy" }, { Id = "Hard" },
	{ Id = "Virtuoso" }, { Id = "Legend", Rank = "Club Regular" },
}
LOGIC.FALLBACK_RANKS = { { Name = "Club Regular", Min = LOGIC.LEGEND_REP } }

local function validDifficulties(diffs)
	if type(diffs) ~= "table" or #diffs == 0 then return nil end
	for _, d in ipairs(diffs) do
		if type(d) ~= "table" or type(d.Id) ~= "string" then return nil end
	end
	return diffs
end

local function rankMins(ranks)
	local mins = {}
	if type(ranks) == "table" then
		for _, r in ipairs(ranks) do
			if type(r) == "table" and type(r.Name) == "string"
				and type(r.Min) == "number" then
				mins[r.Name] = r.Min
			end
		end
	end
	return mins
end

function LOGIC.hardestDifficulty(rep, difficulties, ranks, refused)
	rep = tonumber(rep) or 0
	local diffs = validDifficulties(difficulties)
	local source = "live"
	if not diffs then
		diffs = LOGIC.FALLBACK_DIFFICULTIES
		ranks = LOGIC.FALLBACK_RANKS
		source = "fallback"
	end
	local mins = rankMins(ranks)
	if next(mins) == nil and source == "live" then
		
		mins = {}
	end
	local chosen, chosenIdx = nil, 0
	for i, d in ipairs(diffs) do
		local unlocked = true
		if type(d.Rank) == "string" then
			local min = mins[d.Rank]
			unlocked = min ~= nil and rep >= min
		end
		if unlocked and not (type(refused) == "table" and refused[d.Id]) then
			chosen, chosenIdx = d.Id, i
		end
	end
	if not chosen then chosen, chosenIdx = diffs[1].Id, 1 end
	local nextId, nextRep = nil, nil
	for i = chosenIdx + 1, #diffs do
		local d = diffs[i]
		if type(d.Rank) == "string" and mins[d.Rank] and rep < mins[d.Rank] then
			nextId, nextRep = d.Id, mins[d.Rank]
			break
		end
	end
	return chosen, nextId, nextRep, source
end


function LOGIC.nextRankThreshold(rep, ranks)
	rep = tonumber(rep) or 0
	local best = nil
	for _, min in pairs(rankMins(ranks)) do
		if min > rep and (not best or min < best) then best = min end
	end
	return best
end

function LOGIC.lockRefusal(err, diffId)
	if err == nil then return false end
	local text = string.lower(tostring(err))
	if text:find("lock", 1, true) or text:find("rank", 1, true)
		or text:find("reputation", 1, true) or text:find("club", 1, true) then
		return true
	end
	return type(diffId) == "string"
		and text:find(string.lower(diffId), 1, true) ~= nil
end

function LOGIC.planDuration(endBeat, secPerBeat)
	if type(endBeat) == "number" and type(secPerBeat) == "number"
		and endBeat > 0 and secPerBeat > 0 then
		return endBeat * secPerBeat
	end
	return nil
end

function LOGIC.votePick(options)
	local best = nil
	local minDur = math.huge
	for _, o in ipairs(options or {}) do
		local d = type(o.duration) == "number" and o.duration or math.huge
		if d < minDur then minDur = d end
	end
	for _, o in ipairs(options or {}) do
		local d = type(o.duration) == "number" and o.duration or math.huge
		if d <= minDur + 0.5 then
			if not best then
				best = o
			else
				local bd = type(best.duration) == "number" and best.duration or math.huge
				if (o.hasBest and true or false) ~= (best.hasBest and true or false) then
					if not o.hasBest then best = o end
				elseif d < bd - 0.001 then
					best = o
				elseif math.abs(d - bd) <= 0.001 and (o.index or 99) < (best.index or 99) then
					best = o
				end
			end
		end
	end
	return best
end

function LOGIC.chairPick(chairs, roster, nextBoard, myUserId, targetFamily, familyOf)
	roster = type(roster) == "table" and roster or {}
	nextBoard = type(nextBoard) == "table" and nextBoard or {}
	local out = { chair = nil, kind = "none", freeCount = 0, takenCount = 0,
		targetCount = 0, allTaken = false, myChair = nil, myNext = nil }
	local mine, mineLeaving, queued, freePlain, freeLead = nil, nil, nil, nil, nil
	local stayQueued = false
	for _, def in ipairs(chairs or {}) do
		if type(def) == "table" and def.Id and familyOf(def.Default) == targetFamily then
			out.targetCount += 1
			local r = roster[def.Id]
			local n = nextBoard[def.Id]
			local rMine = type(r) == "table" and r.UserId == myUserId
			local nMine = type(n) == "table" and n.UserId == myUserId
			if rMine then
				out.myChair = def.Id
				if nMine then out.myNext = def.Id end
				if r.LeaveAfter then
					if not mineLeaving then
						mineLeaving = def.Id
						
						stayQueued = nMine == true
					end
				else mine = mine or def.Id end
			elseif nMine then
				out.myNext = def.Id
				queued = queued or def.Id
			elseif r == nil and n == nil then
				out.freeCount += 1
				if def.Lead then freeLead = freeLead or def.Id
				else freePlain = freePlain or def.Id end
			else
				out.takenCount += 1
			end
		end
	end
	if mine then out.chair, out.kind = mine, "mine"
	elseif mineLeaving then out.chair, out.kind = mineLeaving, "mine-leaving"
	elseif queued then out.chair, out.kind = queued, "queued"
	elseif freePlain then out.chair, out.kind = freePlain, "free"
	elseif freeLead then out.chair, out.kind = freeLead, "free" end
	out.stayQueued = stayQueued and out.kind == "mine-leaving"
	out.allTaken = out.targetCount > 0 and out.chair == nil
	return out
end

function LOGIC.reserveDecision(o)
	if o.kind == "mine" then return "none", "seated-target" end
	if o.kind == "queued" then return "none", "queued-target" end
	if o.practice then return "wait", "practice" end
	if o.encore or o.duet then return "wait", "encore-quiet" end
	if o.kind == "mine-leaving" then
		if o.stayQueued then return "none", "stay-queued" end
		return "reserve", "stay"
	end
	local switchPhase = o.phase == "Idle" or o.phase == "Voting"
		or o.phase == "Reveal" or o.phase == "Results"
	if o.kind == "none" then
		if o.seatedFamily or o.queuedAny or o.audience == false then
			return "wait", "all-taken-seated-queued"
		end
		if o.autoServerHop == false then
			return "wait", "seat-taken-waiting"
		end
		return "hop", "all-target-taken"
	end
	if o.seatedFamily then
		if switchPhase then return "reserve", "switch" end
		return "wait", "seated-other-wait"
	end
	if switchPhase or o.phase == "Prepare" or o.phase == "Applause" then return "reserve", "join" end
	if o.phase == "Performing" then
		if o.canJoinNow == false then return "wait", "midjoin-closed" end
		if (o.songLeft or 0) >= LOGIC.MID_JOIN_MIN_LEFT then
			return "reserve", "midjoin"
		end
		return "wait", "midjoin-too-late"
	end
	return "wait", "wait-phase"
end

function LOGIC.stayLatchAllows(latchedChair, chair, why)
	if why ~= "stay" then return true end
	return latchedChair ~= chair
end

function LOGIC.difficultyEntries(savedActive, savedEntry, nextEntry, rosterEntry)
	local out = {}
	if savedActive then
		if savedEntry then table.insert(out, savedEntry) end
		return out
	end
	if nextEntry then table.insert(out, nextEntry) end
	if rosterEntry then table.insert(out, rosterEntry) end
	return out
end
function LOGIC.firstDifficulty(entries)
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "table" and entry.Difficulty then return entry.Difficulty end
	end
	return nil
end
function LOGIC.difficultyMismatch(desired, entries, settingsDiff)
	local known = false
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "table" and entry.Difficulty then
			known = true
			if entry.Difficulty ~= desired then return true end
		end
	end
	if known then return false end
	return settingsDiff ~= desired
end

function LOGIC.hopServersUrl(placeId)
	return "https://games.roblox.com/v1/games/" .. tostring(placeId)
		.. "/servers/Public?sortOrder=Asc&limit=100"
end

function LOGIC.hopServersError(decoded)
	if type(decoded) ~= "table" or type(decoded.errors) ~= "table" then
		return nil
	end
	local first = decoded.errors[1]
	if type(first) == "table" then
		return "code=" .. tostring(first.code)
			.. " message=" .. tostring(first.message)
	end
	return "errors=" .. tostring(first)
end

function LOGIC.hopBodyHead(body)
	if type(body) ~= "string" then return tostring(body) end
	return (body:sub(1, 120):gsub("%c", " "))
end

function LOGIC.hopGuard(o, force)
	if not o.masteryOn then return false, "mastery-off" end
	if o.hopPending then return false, "hop-pending" end
	if o.practice then return false, "practice" end
	if o.encore or o.duet then return false, "encore-quiet" end
	if force then return true, "force" end
	if not o.manual and o.autoServerHop == false then
		return false, "auto-hop-off"
	end
	if o.seatedTarget then return false, "seated-target" end
	if o.queuedTarget then return false, "queued-target" end
	if o.seatedAny then return false, "seated-other" end
	if o.queuedAny then return false, "queued-other" end
	if o.audience == false then return false, "not-audience" end
	if not o.allTaken then return false, "free-target-chair" end
	return true, o.manual and "manual" or "auto"
end

LOGIC.HOP_FORCE_ARM_SECONDS = 3

function LOGIC.hopConfirm(armedUntil, now, guardOk, guardWhy)
	if guardOk then return "hop" end
	if guardWhy == "mastery-off" or guardWhy == "hop-pending"
		or guardWhy == "practice" or guardWhy == "encore-quiet" then
		return "refuse"
	end
	if armedUntil and (now or 0) <= armedUntil then return "force" end
	return "arm"
end

function LOGIC.hopCandidates(servers, currentJobId, tried)
	local triedSet = {}
	if type(tried) == "table" then
		for k, v in pairs(tried) do
			if type(k) == "string" and v then triedSet[k] = true end
			if type(v) == "string" then triedSet[v] = true end
		end
	end
	local out = {}
	if type(servers) == "table" then
		for _, srv in ipairs(servers) do
			if type(srv) == "table" and type(srv.id) == "string" and srv.id ~= currentJobId
				and not triedSet[srv.id]
				and type(srv.playing) == "number" and type(srv.maxPlayers) == "number"
				and srv.playing < srv.maxPlayers then
				table.insert(out, srv)
			end
		end
	end
	table.sort(out, function(a, b)
		if a.playing == b.playing then return a.id < b.id end
		return a.playing < b.playing
	end)
	return out
end

LOGIC.HOP_PENDING_TIMEOUT = 20

function LOGIC.hopPendingState(pendingJob, pendingFromJob, pendingAt, now, currentJobId, timeout)
	if not pendingJob then return "none" end
	if currentJobId ~= pendingFromJob then return "arrived" end
	if (now or 0) - (pendingAt or 0) >= (timeout or LOGIC.HOP_PENDING_TIMEOUT) then
		return "timeout"
	end
	return "pending"
end

function LOGIC.completeMasterySaved(saved, current)
	saved = type(saved) == "table" and saved or {}
	current = type(current) == "table" and current or {}
	local presets = { FLAWLESS = true, HUMANIZE = true, SCORE = true, CUSTOM = true }
	local diffs = { Beginner = true, Easy = true, Hard = true, Virtuoso = true, Legend = true }
	local out = {}
	out.Preset = presets[saved.Preset] and saved.Preset
		or (presets[current.Preset] and current.Preset or "FLAWLESS")
	if type(saved.AutoPlay) == "boolean" then
		out.AutoPlay = saved.AutoPlay
	elseif type(current.AutoPlay) == "boolean" then
		out.AutoPlay = current.AutoPlay
	else
		out.AutoPlay = false
	end
	out.Difficulty = diffs[saved.Difficulty] and saved.Difficulty
		or (diffs[current.Difficulty] and current.Difficulty or nil)
	return out
end

function LOGIC.afkRecovery(wasRecovery, prevKind, kind, bannerVisible, quiet, targetChanged)
	local seated = kind == "mine" or kind == "mine-leaving" or kind == "queued"
	local wasSeated = prevKind == "mine" or prevKind == "mine-leaving" or prevKind == "queued"
	if bannerVisible then
		if wasRecovery and not targetChanged then return true, nil end
		return true, "banner"
	end
	if targetChanged then return false, "retarget" end
	if wasRecovery and seated then return false, "recovered" end
	if not quiet and wasSeated and not seated then
		if wasRecovery then return true, nil end
		return true, "chair-loss"
	end
	return wasRecovery == true, nil
end

function LOGIC.fitText(text, maxChars)
	text = tostring(text or "")
	maxChars = math.max(1, math.floor(maxChars or 1))
	if #text <= maxChars then return text end
	if maxChars <= 3 then return string.sub(text, 1, maxChars) end
	return string.sub(text, 1, maxChars - 3) .. "..."
end

function LOGIC.isCurrentAction(generation, tokenGeneration, seq, tokenSeq)
	return generation == tokenGeneration and seq == tokenSeq
end

function LOGIC.backoffSeconds(fails, base, cap)
	return math.min(cap or 60, (base or 5) * 2 ^ math.min(math.max((fails or 1) - 1, 0), 4))
end

if typeof(game) == "nil" then
	return LOGIC
end
if game.PlaceId ~= LOGIC.PLACE_ID then
	return LOGIC
end
local SELF_PATH = "SAKIZU/Jazz/JazzAutoPlay.lua"
local SELF_Q = [=====[

local LOGIC = {}
LOGIC.PLACE_ID = 115705328300641
LOGIC.WEIGHT = { Perfect = 1, Great = 0.75, Good = 0.5, Bad = 0.25, Miss = 0 }
LOGIC.PRESETS = {
	FLAWLESS = { Great = 0, Good = 0, Miss = 0, Jitter = 6, Offset = 0 },
	HUMANIZE = { Great = 8, Good = 2, Miss = 0, Jitter = 12, Offset = 0 },
}
LOGIC.FLAWLESS_MIN_MS = -14
LOGIC.FLAWLESS_MAX_MS = 11
LOGIC.MARQUEE_GAP = 36

function LOGIC.tierOf(deltaMs)
	local a = math.abs(deltaMs)
	if a <= 33 then return "Perfect" end
	if a <= 65 then return "Great" end
	if a <= 100 then return "Good" end
	if a <= 140 then return "Bad" end
	return "Miss"
end

function LOGIC.gapCaps(prevGap, nextGap)
	local early = 0.135
	local late = 0.135
	if prevGap then early = math.min(early, math.max(0, prevGap * 0.5 - 0.005)) end
	if nextGap then late = math.min(late, math.max(0, nextGap * 0.5 - 0.005)) end
	return early, late
end

function LOGIC.nextDrift(drift, rand)
	drift = drift + (rand * 2 - 1) * 4
	if drift > 8 then drift = 16 - drift end
	if drift < -8 then drift = -16 - drift end
	return math.clamp(drift, -8, 8)
end

function LOGIC.bandMagnitude(tier, rand)
	if tier == "Great" then return 42 + rand * 18 end
	if tier == "Good" then return 74 + rand * 20 end
	if tier == "Bad" then return 110 + rand * 22 end
	return 0
end

function LOGIC.presetPlan(params, roll, signRand, magRand, driftMs, gaussMs)
	local missP = math.clamp(params.Miss or 0, 0, 100) / 100
	local greatP = math.clamp(params.Great or 0, 0, 100) / 100
	local goodP = math.clamp(params.Good or 0, 0, 100) / 100
	local offset = params.Offset or 0
	if roll < missP then
		return "Miss", nil
	elseif roll < missP + greatP then
		local mag = LOGIC.bandMagnitude("Great", magRand)
		return "Great", (signRand < 0.5 and -mag or mag) + offset
	elseif roll < missP + greatP + goodP then
		local mag = LOGIC.bandMagnitude("Good", magRand)
		return "Good", (signRand < 0.5 and -mag or mag) + offset
	end
	local jitter = math.clamp(params.Jitter or 0, 0, 30)
	local target = driftMs + gaussMs * (jitter / 3) + offset
	return "Perfect", math.clamp(target, -30, 30)
end

function LOGIC.flawlessTarget(driftMs, gaussMs, jitterMs)
	local target = driftMs + gaussMs * (math.clamp(jitterMs or 6, 0, 30) / 3)
	return math.clamp(target, LOGIC.FLAWLESS_MIN_MS, LOGIC.FLAWLESS_MAX_MS)
end

function LOGIC.scoreTier(requiredAvg, roll)
	local avg = math.clamp(requiredAvg, 0, 1)
	local bands = {
		{ hi = 1, lo = 0.75, a = "Perfect", b = "Great" },
		{ hi = 0.75, lo = 0.5, a = "Great", b = "Good" },
		{ hi = 0.5, lo = 0.25, a = "Good", b = "Bad" },
		{ hi = 0.25, lo = 0, a = "Bad", b = "Miss" },
	}
	for _, band in ipairs(bands) do
		if avg >= band.lo then
			local pA = (avg - band.lo) / (band.hi - band.lo)
			if roll < pA then return band.a end
			return band.b
		end
	end
	return "Miss"
end

function LOGIC.scoreTarget(tier, signRand, magRand, driftMs, gaussMs)
	if tier == "Miss" then return nil end
	if tier == "Perfect" then
		return math.clamp(driftMs + gaussMs * 2, -24, 24)
	end
	local mag = LOGIC.bandMagnitude(tier, magRand)
	return signRand < 0.5 and -mag or mag
end

function LOGIC.noteWeight(tier, isHold)
	local head = LOGIC.WEIGHT[tier] or 0
	if not isHold then return head end
	if tier == "Miss" then return 0 end
	return 0.4 * head + 0.6
end

function LOGIC.requiredAvg(mid, total, actualWeight, remaining)
	if remaining <= 0 then return 0 end
	return math.clamp((mid * total - actualWeight) / remaining, 0, 1)
end

function LOGIC.noteIdentity(note)
	return string.format("%.4f|%d|%.4f|%s|%s|%s|%s", note.T or 0, note.Lane or 0,
		note.Hold or 0, tostring(note.Chord), tostring(note.Flick),
		tostring(note.Solo), tostring(note.Expr))
end

function LOGIC.inWindow(windows, t)
	if type(windows) ~= "table" then return false end
	for _, w in ipairs(windows) do
		if type(w) == "table" and w.StartT and w.EndT and t >= w.StartT and t < w.EndT then
			return true
		end
	end
	return false
end

function LOGIC.pressServerTime(startTime, noteT, lead, audioOffset, delta)
	return startTime + noteT - (lead or 0) + (audioOffset or 0) + (delta or 0)
end

function LOGIC.holdReleaseDelta(holdLen, rand)
	return holdLen + 0.04 + rand * 0.03
end

function LOGIC.tapReleaseDelta(nextSameLaneGap, holdTailRemaining)
	local rel = 0.06
	if holdTailRemaining and holdTailRemaining > 0 then
		rel = math.max(rel, holdTailRemaining + 0.04)
	end
	if nextSameLaneGap then
		rel = math.min(rel, math.max(0.03, nextSameLaneGap - 0.06))
	end
	return math.max(0.03, rel)
end

function LOGIC.durationText(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function LOGIC.countdownText(seconds)
	if seconds <= 0 then return "0:00" end
	return LOGIC.durationText(seconds)
end

function LOGIC.songDuration(song)
	if type(song) ~= "table" then return nil end
	local data = song.Data or song
	local bars = data.Bars or song.Bars
	local meter = data.Meter or song.Meter
	local bpm = data.BPM or song.BPM
	if type(bars) == "number" and type(meter) == "number" and type(bpm) == "number" and bpm > 0 then
		return bars * meter * 60 / bpm
	end
	return nil
end

function LOGIC.marqueeOffset(elapsed, textW, clipW)
	if textW <= clipW then return 0 end
	local scrollDist = textW + LOGIC.MARQUEE_GAP
	local scrollTime = scrollDist / 22
	local cycle = 1 + scrollTime + 1
	local t = elapsed % cycle
	if t < 1 then return 0 end
	if t < 1 + scrollTime then return (t - 1) * 22 end
	return scrollDist
end

function LOGIC.assignTargets(entries, opts)
	local total, doneCount, doneWeight = 0, 0, 0
	for _, e in ipairs(entries) do
		if not e.standin and not e.improv then
			total += 1
			if e.done then
				doneCount += 1
				doneWeight += e.weight or 0
			end
		end
	end
	local remaining = total - doneCount
	local drift = opts.drift or 0
	for _, e in ipairs(entries) do
		if not e.done and not e.standin and not e.improv then
			drift = LOGIC.nextDrift(drift, opts.rand())
			local tier, targetMs
			if opts.preset == "FLAWLESS" then
				tier = "Perfect"
				targetMs = LOGIC.flawlessTarget(drift, opts.gauss(), opts.params.Jitter)
			elseif opts.preset == "SCORE" then
				local avg = LOGIC.requiredAvg(opts.mid, total, doneWeight, remaining)
				tier = LOGIC.scoreTier(avg, opts.rand())
				targetMs = LOGIC.scoreTarget(tier, opts.rand(), opts.rand(), drift, opts.gauss())
			else
				tier, targetMs = LOGIC.presetPlan(opts.params, opts.rand(), opts.rand(), opts.rand(), drift, opts.gauss())
			end
			if targetMs then
				local earlyCap, lateCap = LOGIC.gapCaps(e.prevGap, e.nextGap)
				targetMs = math.clamp(targetMs, -earlyCap * 1000, lateCap * 1000)
				tier = LOGIC.tierOf(targetMs)
			end
			e.tier = tier
			e.targetMs = targetMs
			e.weight = LOGIC.noteWeight(tier, (e.note.Hold or 0) > 0)
			doneWeight += e.weight
			remaining -= 1
		end
	end
	return total, doneCount, drift
end

function LOGIC.levelFromXp(xp)
	xp = math.max(0, xp or 0)
	local level = 1
	while level < 100 do
		local a = level
		local base = a * 100 + a * 15 * (a - 1) / 2
		if base > xp then break end
		level += 1
	end
	local a = level - 1
	local base = a * 100 + a * 15 * (a - 1) / 2
	local b = level
	local nextBase = b * 100 + b * 15 * (b - 1) / 2
	return level, xp - base, math.max(1, nextBase - base)
end

function LOGIC.runKey(sessionId, songId, chair, startTime)
	return table.concat({ tostring(sessionId), tostring(songId), tostring(chair),
		string.format("%.3f", startTime or 0) }, "|")
end

function LOGIC.chartLength(songDuration, startTime, endTime, sheetEndT)
	local length = nil
	local function consider(value)
		if type(value) == "number" and value > 0 and (length == nil or value > length) then
			length = value
		end
	end
	consider(songDuration)
	if type(startTime) == "number" and type(endTime) == "number" then
		consider(endTime - startTime)
	end
	consider(sheetEndT)
	return length
end

function LOGIC.isPastEnd(judged, songLength)
	return songLength ~= nil and judged ~= nil and judged > songLength + 1.5
end

function LOGIC.schedulerPastEnd(kind, judged, songLength)
	return (kind == "Live" or kind == "Fallback")
		and LOGIC.isPastEnd(judged, songLength)
end

function LOGIC.latchDecision(latchKey, runKey, kind, phase, judged, songLength, runEnded)
	if LOGIC.schedulerPastEnd(kind, judged, songLength) then
		return true, false
	end
	local withinLength = judged ~= nil and songLength ~= nil and judged < songLength
	if runEnded and not (phase == "Performing" and withinLength) then
		return true, false
	end
	local phaseAllow = { Reveal = true, Prepare = true, Performing = true, EncoreIntro = true }
	if (kind == "Live" or kind == "Fallback") and phase ~= nil
		and not phaseAllow[phase] then
		return true, false
	end
	if latchKey ~= nil and latchKey == runKey
		and phase == "Performing" and songLength == nil then
		return true, false
	end
	return false, latchKey ~= nil
end

LOGIC.FAMILY_ORDER = {
	"Alto Saxophone", "Tenor Saxophone", "Baritone Saxophone", "Trumpet",
	"Trombone", "Drums", "Bass", "Piano", "Guitar", "Accessory",
}
LOGIC.MAX_FAMILY_XP = 82665
LOGIC.LEGEND_REP = 500
LOGIC.MID_JOIN_MIN_LEFT = 18

function LOGIC.validMasterySelect(select, order)
	order = type(order) == "table" and order or LOGIC.FAMILY_ORDER
	if select == "AUTO" then return "AUTO" end
	for _, fam in ipairs(order) do
		if select == fam then return fam end
	end
	return "AUTO"
end

function LOGIC.masterySelectOptions(order)
	order = type(order) == "table" and order or LOGIC.FAMILY_ORDER
	local out = { "AUTO" }
	for _, fam in ipairs(order) do table.insert(out, fam) end
	return out
end

function LOGIC.masterySelectLabel(select, target)
	select = LOGIC.validMasterySelect(select)
	if select ~= "AUTO" then return LOGIC.shortFamilyName(select) end
	if target then return "AUTO (" .. LOGIC.shortFamilyName(target) .. ")" end
	return "AUTO (ALL MAX)"
end

LOGIC.MASTERY_DROPDOWN = {
	X = 10, Y = 68, W = 204, H = 24,
	LabelX = 8, LabelW = 48, ValueX = 58, ValueW = 118,
	ArrowX = 180, ArrowW = 24,
	ListY = 94, ListH = 128, OptionW = 196, OptionH = 24,
	RootH = 362, PageH = 268, HopToggleY = 32, HopY = 230,
}

LOGIC.FAMILY_SHORT = {
	["Alto Saxophone"] = "ALTO SAX", ["Tenor Saxophone"] = "TENOR SAX",
	["Baritone Saxophone"] = "BARI SAX", Trumpet = "TRUMPET",
	Trombone = "TROMBONE", Drums = "DRUMS", Bass = "BASS",
	Piano = "PIANO", Guitar = "GUITAR", Accessory = "ACCESSORY",
}

function LOGIC.shortFamilyName(family)
	return LOGIC.FAMILY_SHORT[family] or string.upper(tostring(family or ""))
end

function LOGIC.masteryOptionRow(name, select, target, families, levelOf)
	local selected = name == LOGIC.validMasterySelect(select)
	local left = name == "AUTO" and "AUTO" or LOGIC.shortFamilyName(name)
	if selected then left = "\u{2713} " .. left end
	local right
	if name == "AUTO" then
		right = target and LOGIC.shortFamilyName(target) or "ALL MAX"
	else
		local xp = type(families) == "table" and (tonumber(families[name]) or 0) or 0
		local level = nil
		if type(levelOf) == "function" then
			local ok, lv = pcall(levelOf, xp)
			if ok and type(lv) == "number" then level = lv end
		end
		if not level then level = LOGIC.levelFromXp(xp) end
		right = "Lv" .. math.clamp(math.floor(level), 1, 100)
	end
	return left, right, selected
end

function LOGIC.pickMasteryTarget(families, lock, order, select)
	families = type(families) == "table" and families or {}
	order = type(order) == "table" and order or LOGIC.FAMILY_ORDER
	select = LOGIC.validMasterySelect(select, order)
	if select ~= "AUTO" then
		if (tonumber(families[select]) or 0) < LOGIC.MAX_FAMILY_XP then
			return select, select, "manual"
		end
		return nil, select, "manual-maxed"
	end
	local known = {}
	for _, fam in ipairs(order) do known[fam] = true end
	if lock and known[lock] and (tonumber(families[lock]) or 0) < LOGIC.MAX_FAMILY_XP then
		return lock, lock, "locked"
	end
	local best, bestXp = nil, -1
	for _, fam in ipairs(order) do
		local xp = tonumber(families[fam]) or 0
		if xp < LOGIC.MAX_FAMILY_XP and xp > bestXp then
			best, bestXp = fam, xp
		end
	end
	if not best then return nil, nil, "complete" end
	local reason = "initial"
	if lock and known[lock] then reason = "next-after-max" end
	if lock and not known[lock] then reason = "lock-unknown" end
	return best, best, reason
end

function LOGIC.resolveMasteryTarget(families, lock, order, select, on, phase, currentTarget)
	local target, newLock, reason = LOGIC.pickMasteryTarget(families, lock, order, select)
	if on and phase == "Performing" and currentTarget and target ~= currentTarget then
		return currentTarget, currentTarget, "retarget-next-window", true
	end
	return target, newLock, reason, false
end

LOGIC.FALLBACK_DIFFICULTIES = {
	{ Id = "Beginner" }, { Id = "Easy" }, { Id = "Hard" },
	{ Id = "Virtuoso" }, { Id = "Legend", Rank = "Club Regular" },
}
LOGIC.FALLBACK_RANKS = { { Name = "Club Regular", Min = LOGIC.LEGEND_REP } }

local function validDifficulties(diffs)
	if type(diffs) ~= "table" or #diffs == 0 then return nil end
	for _, d in ipairs(diffs) do
		if type(d) ~= "table" or type(d.Id) ~= "string" then return nil end
	end
	return diffs
end

local function rankMins(ranks)
	local mins = {}
	if type(ranks) == "table" then
		for _, r in ipairs(ranks) do
			if type(r) == "table" and type(r.Name) == "string"
				and type(r.Min) == "number" then
				mins[r.Name] = r.Min
			end
		end
	end
	return mins
end

function LOGIC.hardestDifficulty(rep, difficulties, ranks, refused)
	rep = tonumber(rep) or 0
	local diffs = validDifficulties(difficulties)
	local source = "live"
	if not diffs then
		diffs = LOGIC.FALLBACK_DIFFICULTIES
		ranks = LOGIC.FALLBACK_RANKS
		source = "fallback"
	end
	local mins = rankMins(ranks)
	if next(mins) == nil and source == "live" then
		
		mins = {}
	end
	local chosen, chosenIdx = nil, 0
	for i, d in ipairs(diffs) do
		local unlocked = true
		if type(d.Rank) == "string" then
			local min = mins[d.Rank]
			unlocked = min ~= nil and rep >= min
		end
		if unlocked and not (type(refused) == "table" and refused[d.Id]) then
			chosen, chosenIdx = d.Id, i
		end
	end
	if not chosen then chosen, chosenIdx = diffs[1].Id, 1 end
	local nextId, nextRep = nil, nil
	for i = chosenIdx + 1, #diffs do
		local d = diffs[i]
		if type(d.Rank) == "string" and mins[d.Rank] and rep < mins[d.Rank] then
			nextId, nextRep = d.Id, mins[d.Rank]
			break
		end
	end
	return chosen, nextId, nextRep, source
end


function LOGIC.nextRankThreshold(rep, ranks)
	rep = tonumber(rep) or 0
	local best = nil
	for _, min in pairs(rankMins(ranks)) do
		if min > rep and (not best or min < best) then best = min end
	end
	return best
end

function LOGIC.lockRefusal(err, diffId)
	if err == nil then return false end
	local text = string.lower(tostring(err))
	if text:find("lock", 1, true) or text:find("rank", 1, true)
		or text:find("reputation", 1, true) or text:find("club", 1, true) then
		return true
	end
	return type(diffId) == "string"
		and text:find(string.lower(diffId), 1, true) ~= nil
end

function LOGIC.planDuration(endBeat, secPerBeat)
	if type(endBeat) == "number" and type(secPerBeat) == "number"
		and endBeat > 0 and secPerBeat > 0 then
		return endBeat * secPerBeat
	end
	return nil
end

function LOGIC.votePick(options)
	local best = nil
	local minDur = math.huge
	for _, o in ipairs(options or {}) do
		local d = type(o.duration) == "number" and o.duration or math.huge
		if d < minDur then minDur = d end
	end
	for _, o in ipairs(options or {}) do
		local d = type(o.duration) == "number" and o.duration or math.huge
		if d <= minDur + 0.5 then
			if not best then
				best = o
			else
				local bd = type(best.duration) == "number" and best.duration or math.huge
				if (o.hasBest and true or false) ~= (best.hasBest and true or false) then
					if not o.hasBest then best = o end
				elseif d < bd - 0.001 then
					best = o
				elseif math.abs(d - bd) <= 0.001 and (o.index or 99) < (best.index or 99) then
					best = o
				end
			end
		end
	end
	return best
end

function LOGIC.chairPick(chairs, roster, nextBoard, myUserId, targetFamily, familyOf)
	roster = type(roster) == "table" and roster or {}
	nextBoard = type(nextBoard) == "table" and nextBoard or {}
	local out = { chair = nil, kind = "none", freeCount = 0, takenCount = 0,
		targetCount = 0, allTaken = false, myChair = nil, myNext = nil }
	local mine, mineLeaving, queued, freePlain, freeLead = nil, nil, nil, nil, nil
	local stayQueued = false
	for _, def in ipairs(chairs or {}) do
		if type(def) == "table" and def.Id and familyOf(def.Default) == targetFamily then
			out.targetCount += 1
			local r = roster[def.Id]
			local n = nextBoard[def.Id]
			local rMine = type(r) == "table" and r.UserId == myUserId
			local nMine = type(n) == "table" and n.UserId == myUserId
			if rMine then
				out.myChair = def.Id
				if nMine then out.myNext = def.Id end
				if r.LeaveAfter then
					if not mineLeaving then
						mineLeaving = def.Id
						
						stayQueued = nMine == true
					end
				else mine = mine or def.Id end
			elseif nMine then
				out.myNext = def.Id
				queued = queued or def.Id
			elseif r == nil and n == nil then
				out.freeCount += 1
				if def.Lead then freeLead = freeLead or def.Id
				else freePlain = freePlain or def.Id end
			else
				out.takenCount += 1
			end
		end
	end
	if mine then out.chair, out.kind = mine, "mine"
	elseif mineLeaving then out.chair, out.kind = mineLeaving, "mine-leaving"
	elseif queued then out.chair, out.kind = queued, "queued"
	elseif freePlain then out.chair, out.kind = freePlain, "free"
	elseif freeLead then out.chair, out.kind = freeLead, "free" end
	out.stayQueued = stayQueued and out.kind == "mine-leaving"
	out.allTaken = out.targetCount > 0 and out.chair == nil
	return out
end

function LOGIC.reserveDecision(o)
	if o.kind == "mine" then return "none", "seated-target" end
	if o.kind == "queued" then return "none", "queued-target" end
	if o.practice then return "wait", "practice" end
	if o.encore or o.duet then return "wait", "encore-quiet" end
	if o.kind == "mine-leaving" then
		if o.stayQueued then return "none", "stay-queued" end
		return "reserve", "stay"
	end
	local switchPhase = o.phase == "Idle" or o.phase == "Voting"
		or o.phase == "Reveal" or o.phase == "Results"
	if o.kind == "none" then
		if o.seatedFamily or o.queuedAny or o.audience == false then
			return "wait", "all-taken-seated-queued"
		end
		if o.autoServerHop == false then
			return "wait", "seat-taken-waiting"
		end
		return "hop", "all-target-taken"
	end
	if o.seatedFamily then
		if switchPhase then return "reserve", "switch" end
		return "wait", "seated-other-wait"
	end
	if switchPhase or o.phase == "Prepare" or o.phase == "Applause" then return "reserve", "join" end
	if o.phase == "Performing" then
		if o.canJoinNow == false then return "wait", "midjoin-closed" end
		if (o.songLeft or 0) >= LOGIC.MID_JOIN_MIN_LEFT then
			return "reserve", "midjoin"
		end
		return "wait", "midjoin-too-late"
	end
	return "wait", "wait-phase"
end

function LOGIC.stayLatchAllows(latchedChair, chair, why)
	if why ~= "stay" then return true end
	return latchedChair ~= chair
end

function LOGIC.difficultyEntries(savedActive, savedEntry, nextEntry, rosterEntry)
	local out = {}
	if savedActive then
		if savedEntry then table.insert(out, savedEntry) end
		return out
	end
	if nextEntry then table.insert(out, nextEntry) end
	if rosterEntry then table.insert(out, rosterEntry) end
	return out
end
function LOGIC.firstDifficulty(entries)
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "table" and entry.Difficulty then return entry.Difficulty end
	end
	return nil
end
function LOGIC.difficultyMismatch(desired, entries, settingsDiff)
	local known = false
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "table" and entry.Difficulty then
			known = true
			if entry.Difficulty ~= desired then return true end
		end
	end
	if known then return false end
	return settingsDiff ~= desired
end

function LOGIC.hopServersUrl(placeId)
	return "https://games.roblox.com/v1/games/" .. tostring(placeId)
		.. "/servers/Public?sortOrder=Asc&limit=100"
end

function LOGIC.hopServersError(decoded)
	if type(decoded) ~= "table" or type(decoded.errors) ~= "table" then
		return nil
	end
	local first = decoded.errors[1]
	if type(first) == "table" then
		return "code=" .. tostring(first.code)
			.. " message=" .. tostring(first.message)
	end
	return "errors=" .. tostring(first)
end

function LOGIC.hopBodyHead(body)
	if type(body) ~= "string" then return tostring(body) end
	return (body:sub(1, 120):gsub("%c", " "))
end

function LOGIC.hopGuard(o, force)
	if not o.masteryOn then return false, "mastery-off" end
	if o.hopPending then return false, "hop-pending" end
	if o.practice then return false, "practice" end
	if o.encore or o.duet then return false, "encore-quiet" end
	if force then return true, "force" end
	if not o.manual and o.autoServerHop == false then
		return false, "auto-hop-off"
	end
	if o.seatedTarget then return false, "seated-target" end
	if o.queuedTarget then return false, "queued-target" end
	if o.seatedAny then return false, "seated-other" end
	if o.queuedAny then return false, "queued-other" end
	if o.audience == false then return false, "not-audience" end
	if not o.allTaken then return false, "free-target-chair" end
	return true, o.manual and "manual" or "auto"
end

LOGIC.HOP_FORCE_ARM_SECONDS = 3

function LOGIC.hopConfirm(armedUntil, now, guardOk, guardWhy)
	if guardOk then return "hop" end
	if guardWhy == "mastery-off" or guardWhy == "hop-pending"
		or guardWhy == "practice" or guardWhy == "encore-quiet" then
		return "refuse"
	end
	if armedUntil and (now or 0) <= armedUntil then return "force" end
	return "arm"
end

function LOGIC.hopCandidates(servers, currentJobId, tried)
	local triedSet = {}
	if type(tried) == "table" then
		for k, v in pairs(tried) do
			if type(k) == "string" and v then triedSet[k] = true end
			if type(v) == "string" then triedSet[v] = true end
		end
	end
	local out = {}
	if type(servers) == "table" then
		for _, srv in ipairs(servers) do
			if type(srv) == "table" and type(srv.id) == "string" and srv.id ~= currentJobId
				and not triedSet[srv.id]
				and type(srv.playing) == "number" and type(srv.maxPlayers) == "number"
				and srv.playing < srv.maxPlayers then
				table.insert(out, srv)
			end
		end
	end
	table.sort(out, function(a, b)
		if a.playing == b.playing then return a.id < b.id end
		return a.playing < b.playing
	end)
	return out
end

LOGIC.HOP_PENDING_TIMEOUT = 20

function LOGIC.hopPendingState(pendingJob, pendingFromJob, pendingAt, now, currentJobId, timeout)
	if not pendingJob then return "none" end
	if currentJobId ~= pendingFromJob then return "arrived" end
	if (now or 0) - (pendingAt or 0) >= (timeout or LOGIC.HOP_PENDING_TIMEOUT) then
		return "timeout"
	end
	return "pending"
end

function LOGIC.completeMasterySaved(saved, current)
	saved = type(saved) == "table" and saved or {}
	current = type(current) == "table" and current or {}
	local presets = { FLAWLESS = true, HUMANIZE = true, SCORE = true, CUSTOM = true }
	local diffs = { Beginner = true, Easy = true, Hard = true, Virtuoso = true, Legend = true }
	local out = {}
	out.Preset = presets[saved.Preset] and saved.Preset
		or (presets[current.Preset] and current.Preset or "FLAWLESS")
	if type(saved.AutoPlay) == "boolean" then
		out.AutoPlay = saved.AutoPlay
	elseif type(current.AutoPlay) == "boolean" then
		out.AutoPlay = current.AutoPlay
	else
		out.AutoPlay = false
	end
	out.Difficulty = diffs[saved.Difficulty] and saved.Difficulty
		or (diffs[current.Difficulty] and current.Difficulty or nil)
	return out
end

function LOGIC.afkRecovery(wasRecovery, prevKind, kind, bannerVisible, quiet, targetChanged)
	local seated = kind == "mine" or kind == "mine-leaving" or kind == "queued"
	local wasSeated = prevKind == "mine" or prevKind == "mine-leaving" or prevKind == "queued"
	if bannerVisible then
		if wasRecovery and not targetChanged then return true, nil end
		return true, "banner"
	end
	if targetChanged then return false, "retarget" end
	if wasRecovery and seated then return false, "recovered" end
	if not quiet and wasSeated and not seated then
		if wasRecovery then return true, nil end
		return true, "chair-loss"
	end
	return wasRecovery == true, nil
end

function LOGIC.fitText(text, maxChars)
	text = tostring(text or "")
	maxChars = math.max(1, math.floor(maxChars or 1))
	if #text <= maxChars then return text end
	if maxChars <= 3 then return string.sub(text, 1, maxChars) end
	return string.sub(text, 1, maxChars - 3) .. "..."
end

function LOGIC.isCurrentAction(generation, tokenGeneration, seq, tokenSeq)
	return generation == tokenGeneration and seq == tokenSeq
end

function LOGIC.backoffSeconds(fails, base, cap)
	return math.min(cap or 60, (base or 5) * 2 ^ math.min(math.max((fails or 1) - 1, 0), 4))
end

if typeof(game) == "nil" then
	return LOGIC
end
if game.PlaceId ~= LOGIC.PLACE_ID then
	return LOGIC
end
local SELF_PATH = "SAKIZU/Jazz/JazzAutoPlay.lua"
local SELF_Q = __QUINE_LITERAL__

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local LocalPlayer = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_JAZZ_V1 and genv.SAKIZU_JAZZ_V1.cleanup then
	pcall(genv.SAKIZU_JAZZ_V1.cleanup)
end

local DEFAULT_LANE_KEYS = { Enum.KeyCode.D, Enum.KeyCode.F, Enum.KeyCode.J, Enum.KeyCode.K }

local State = {
	alive = true,
	autoPlay = false,
	connections = {},
	chart = nil,
	sheetRef = nil,
	windows = {},
	startTime = nil,
	endTime = nil,
	songId = nil,
	chair = nil,
	difficulty = nil,
	kind = nil,
	releases = {},
	laneDown = {},
	laneToken = {},
	tokenSeq = 0,
	frameEma = 1 / 60,
	drift = 0,
	laneKeys = nil,
	capturedInputs = {},
	callRoute = {},
	route = "none",
	modules = { Config=nil, Songs=nil, Charts=nil, Arranger=nil, SoloCast=nil, Progression=nil, Chairs=nil, Input=nil, Gameplay=nil, State=nil, Clock=nil, Settings=nil, Actions=nil },
	retarget = nil, evaluateMastery = nil, setMastery = nil, setMasterySelect = nil,
	refreshMasterySelect = nil, hopNow = nil, fallbackCache = nil, vimDown = {},
	modulesReady = false,
	profile = nil,
	songTitle = nil,
	songLength = nil,
	endedLatch = nil,
	runKey = nil,
	mastery = { on = false, target = nil, complete = false,
		completeHandled = false, manualMaxed = false, maxedHandled = false,
		pendingRetarget = false, generation = 0, actionSeq = 0, actionKind = nil,
		actionBusy = false, backoffUntil = 0, reserveFails = 0, lastReserveKey = nil,
		votedBallot = nil, voteFails = 0, lastVoteAt = 0,
		diffFails = 0, diffRefused = {}, 		lastDiffAt = 0, hopBusy = false, hopBackoffUntil = 0, hopFails = 0,
		afkRecovery = false, afkBanner = nil,
		prevPickKind = nil, prevAfkTarget = nil,
		hopPendingJob = nil, hopPendingFromJob = nil, hopPendingAt = 0,
		hopPendingTarget = nil, hopForceArmUntil = 0, hopForceArmWhy = nil,
		songDurCache = {},
		},
	cleanup = nil,
	setSongRow = nil,
	setSongDuration = nil,
}
genv.SAKIZU_JAZZ_V1 = State

task.spawn(function()
	if not writefile or type(SELF_Q) ~= "string" then
		return
	end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full = SELF_Q:gsub("__QUINE_LITERAL__", function() return lb .. SELF_Q .. rb end, 1)
	pcall(function()
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then pcall(makefolder, "SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/Jazz") then pcall(makefolder, "SAKIZU/Jazz") end
		end
		writefile(SELF_PATH, full)
	end)
end)

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade

local configState = {
	AutoPlay = false,
	Preset = "FLAWLESS",
	Custom = { Great = 8, Good = 2, Miss = 0, Jitter = 12, Offset = 0 },
	Target = { Min = 88, Max = 92 },
	Subtab = "MAIN",
	AutoMastery = false,
	AutoServerHop = false,
	MasteryLock = nil,
	MasterySelect = "AUTO",
	TriedJobs = {},
	MasterySaved = nil,
}
local configPath = "SAKIZU/Config/" .. tostring(game.PlaceId) .. "/configs.json"
local lastSavedConfig = nil
local configLoadFailed = false
local function saveConfig(force)
	if not writefile or (configLoadFailed and not force) then return end
	local ok, encoded = pcall(function() return HttpService:JSONEncode(configState) end)
	if not ok or encoded == lastSavedConfig then return end
	pcall(function()
		if makefolder and isfolder then
			if not isfolder("SAKIZU") then makefolder("SAKIZU") end
			if not isfolder("SAKIZU/Config") then makefolder("SAKIZU/Config") end
			local folder = configPath:match("^(.*)/[^/]+$")
			if folder and not isfolder(folder) then makefolder(folder) end
		end
		writefile(configPath, encoded)
		lastSavedConfig = encoded
	end)
end
local configExists = false
if not isfile or not readfile then configLoadFailed = true end
if isfile then
	local okFile, resultFile = pcall(isfile, configPath)
	configExists = okFile and resultFile == true
end
if configExists and readfile then
	local ok, decoded = pcall(function()
		local raw = readfile(configPath)
		if type(raw) ~= "string" or #raw > 65536 then return nil end
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then
		configLoadFailed = true
	elseif type(decoded) == "table" then
		if type(decoded.AutoPlay) == "boolean" then configState.AutoPlay = decoded.AutoPlay end
		if decoded.Preset == "FLAWLESS" or decoded.Preset == "HUMANIZE"
			or decoded.Preset == "CUSTOM" or decoded.Preset == "SCORE" then
			configState.Preset = decoded.Preset
		end
		if type(decoded.Custom) == "table" then
			for key, limit in pairs({ Great = 30, Good = 30, Miss = 15, Jitter = 30 }) do
				if type(decoded.Custom[key]) == "number" then
					configState.Custom[key] = math.clamp(math.floor(decoded.Custom[key] + 0.5), 0, limit)
				end
			end
			if type(decoded.Custom.Offset) == "number" then
				configState.Custom.Offset = math.clamp(math.floor(decoded.Custom.Offset + 0.5), -30, 30)
			end
		end
		if type(decoded.Target) == "table" then
			if type(decoded.Target.Min) == "number" then
				configState.Target.Min = math.clamp(math.floor(decoded.Target.Min + 0.5), 50, 100)
			end
			if type(decoded.Target.Max) == "number" then
				configState.Target.Max = math.clamp(math.floor(decoded.Target.Max + 0.5), 50, 100)
			end
		end
		if decoded.Subtab == "MAIN" or decoded.Subtab == "MASTERY" then
			configState.Subtab = decoded.Subtab
		end
		if type(decoded.AutoMastery) == "boolean" then
			configState.AutoMastery = decoded.AutoMastery
		end
		if type(decoded.AutoServerHop) == "boolean" then
			configState.AutoServerHop = decoded.AutoServerHop
		end
		if type(decoded.MasteryLock) == "string" then
			for _, fam in ipairs(LOGIC.FAMILY_ORDER) do
				if decoded.MasteryLock == fam then configState.MasteryLock = fam end
			end
		end
		configState.MasterySelect = LOGIC.validMasterySelect(decoded.MasterySelect)
		if type(decoded.TriedJobs) == "table" then
			for _, jobId in ipairs(decoded.TriedJobs) do
				if type(jobId) == "string" and #jobId <= 64 and #configState.TriedJobs < 50
					and not table.find(configState.TriedJobs, jobId) then
					table.insert(configState.TriedJobs, jobId)
				end
			end
		end
		if type(decoded.MasterySaved) == "table" then
			local saved = {}
			if decoded.MasterySaved.Preset == "FLAWLESS" or decoded.MasterySaved.Preset == "HUMANIZE"
				or decoded.MasterySaved.Preset == "CUSTOM" or decoded.MasterySaved.Preset == "SCORE" then
				saved.Preset = decoded.MasterySaved.Preset
			end
			if type(decoded.MasterySaved.AutoPlay) == "boolean" then
				saved.AutoPlay = decoded.MasterySaved.AutoPlay
			end
			local diffs = { Beginner = true, Easy = true, Hard = true, Virtuoso = true, Legend = true }
			if diffs[decoded.MasterySaved.Difficulty] then
				saved.Difficulty = decoded.MasterySaved.Difficulty
			end
			if saved.Preset or saved.AutoPlay ~= nil or saved.Difficulty then
				configState.MasterySaved = saved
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
		if State.alive then saveConfig() end
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_JAZZ"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local parentOk = false
pcall(function()
	local hosts = {}
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui then table.insert(hosts, hui) end
	end
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	if playerGui and playerGui ~= hosts[1] then table.insert(hosts, playerGui) end
	for _, host in ipairs(hosts) do
		local old = host:FindFirstChild("SAKIZU_JAZZ")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_JAZZ")
		end
	end
	for _, host in ipairs(hosts) do
		local ok = pcall(function() gui.Parent = host end)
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
		
		setFrac(rel)
		onRel(rel)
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
		render()
		onChange(lo, hi)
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
local ROOT_H = 308
local MASTERY_H = LOGIC.MASTERY_DROPDOWN.RootH
local SCORE_H = 204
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

local mainPage = UI.frame(root, 0, 60, ROOT_W, 216, { BackgroundTransparency = 1 })
local masteryPage = UI.frame(root, 0, 60, ROOT_W, LOGIC.MASTERY_DROPDOWN.PageH, { BackgroundTransparency = 1, Visible = false })
local subtabBtns = {}
local setPage = nil
local dropdownOpen = false
local setDropdown = nil
local masteryDropdownOpen = false
local setMasteryDropdown = nil
subtabBtns.MAIN = UI.button(root, 10, 34, 99, 22, { Text = "MAIN", BackgroundColor3 = WHITE, TextColor3 = DARK })
subtabBtns.MASTERY = UI.button(root, 115, 34, 99, 22, { Text = "MASTERY" })
for name, btn in pairs(subtabBtns) do
	btn.Activated:Connect(function() if setPage then setPage(name, true) end end)
end

local vim = nil
pcall(function() vim = game:GetService("VirtualInputManager") end)
local contextActionService = game:GetService("ContextActionService")

local function refreshLaneKeys()
	local keys = nil
	local settings = State.modules.Settings
	local current = nil
	if settings and type(settings.Get) == "function" then
		local ok, result = pcall(settings.Get)
		if ok and type(result) == "table" then current = result end
	end
	local lanes = current and type(current.Keys) == "table" and current.Keys.Lanes
	if type(lanes) == "table" then
		keys = {}
		for i = 1, 4 do
			local name = lanes[i]
			if type(name) ~= "string" and name ~= nil then
				keys[i] = name
			else
				local ok, code = pcall(function() return Enum.KeyCode[name] end)
				keys[i] = (ok and code) or DEFAULT_LANE_KEYS[i]
			end
		end
	end
	keys = keys or { DEFAULT_LANE_KEYS[1], DEFAULT_LANE_KEYS[2], DEFAULT_LANE_KEYS[3], DEFAULT_LANE_KEYS[4] }
	if State.laneKeys and table.concat({ tostring(State.laneKeys[1]), tostring(State.laneKeys[2]), tostring(State.laneKeys[3]), tostring(State.laneKeys[4]) }, ",") ~= table.concat({ tostring(keys[1]), tostring(keys[2]), tostring(keys[3]), tostring(keys[4]) }, ",") then
		State.capturedInputs = {}
		State.callRoute = {}
		State.route = "none"
	end
	State.laneKeys = keys
end
State.laneKeys = { DEFAULT_LANE_KEYS[1], DEFAULT_LANE_KEYS[2], DEFAULT_LANE_KEYS[3], DEFAULT_LANE_KEYS[4] }

table.insert(State.connections, UserInputService.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	for lane = 1, 4 do
		if State.laneKeys and input.KeyCode == State.laneKeys[lane] then
			if State.capturedInputs[lane] ~= input then
				State.capturedInputs[lane] = input
			end
		end
	end
end))

local function inputIsDown(lane)
	local inputMod = State.modules.Input
	if inputMod and type(inputMod.IsDown) == "function" then
		local ok, down = pcall(inputMod.IsDown, "Rhythm", lane)
		if ok then return down == true end
	end
	return nil
end

local function pressLane(lane, stamp)
	local inputMod = State.modules.Input
	if inputIsDown(lane) and inputMod and type(inputMod.AutoRelease) == "function" then
		pcall(inputMod.AutoRelease, "Rhythm", lane, stamp)
	end
	local pressed = false
	if inputMod and type(inputMod.AutoPress) == "function" and State.route ~= "callfn" and State.route ~= "vim" then
		local ok = pcall(inputMod.AutoPress, "Rhythm", lane, stamp)
		if ok then
			if State.route ~= "autopress" then
				State.route = "autopress"
			end
			pressed = true
		else
			State.route = "callfn"
		end
	end
	if not pressed then
		local captured = State.capturedInputs[lane]
		if captured and State.callRoute[lane] ~= false then
			local ok, result = pcall(function()
				return contextActionService:CallFunction("JBS_Lanes", Enum.UserInputState.Begin, captured)
			end)
			if ok and result == Enum.ContextActionResult.Sink then
				if State.route ~= "callfn" then
					State.route = "callfn"
				end
				pressed = true
			else
				State.callRoute[lane] = false
				State.capturedInputs[lane] = nil
			end
		end
	end
	if not pressed then
		if not vim then
			return false
		end
		local key = State.laneKeys[lane]
		local ok = pcall(function() vim:SendKeyEvent(true, key, false, game) end)
		if ok then
			if State.route ~= "vim" then
				State.route = "vim"
			end
			State.vimDown = State.vimDown or {}
			State.vimDown[lane] = true
			pressed = true
		end
	end
	if pressed then
		local down = inputIsDown(lane)
		if down == false then
			return false
		end
	end
	return pressed
end

local function releaseLane(lane, stamp)
	local released = false
	
	local inputMod = State.modules.Input
	if inputMod and type(inputMod.AutoRelease) == "function" then
		local ok = pcall(inputMod.AutoRelease, "Rhythm", lane, stamp)
		if ok then
			released = true
		end
	end
	if State.vimDown and State.vimDown[lane] and vim then
		local key = State.laneKeys[lane]
		local ok = pcall(function() vim:SendKeyEvent(false, key, false, game) end)
		State.vimDown[lane] = nil
		released = released or ok
	end
	if not released then
		local captured = State.capturedInputs[lane]
		if captured and State.callRoute[lane] ~= false then
			local ok, result = pcall(function()
				return contextActionService:CallFunction("JBS_Lanes", Enum.UserInputState.End, captured)
			end)
			if ok and result == Enum.ContextActionResult.Sink then return true end
			State.callRoute[lane] = false
		end
		if vim then
			local key = State.laneKeys[lane]
			local ok = pcall(function() vim:SendKeyEvent(false, key, false, game) end)
			if State.vimDown then State.vimDown[lane] = nil end
			return ok
		end
	end
	return released
end

local function releaseAll(stamp)
	
	for lane = 1, 4 do
		releaseLane(lane, stamp)
		State.laneDown[lane] = nil
		State.laneToken[lane] = nil
	end
	State.releases = {}
end

local autoPlayVisual = nil
local function setAutoPlay(on, userAction)
	if userAction and State.mastery.on and on ~= true then
		if autoPlayVisual then autoPlayVisual(true, false) end
		return
	end
	State.autoPlay = on == true
	configState.AutoPlay = State.autoPlay
	if userAction then saveConfig(true) end
	if autoPlayVisual then autoPlayVisual(State.autoPlay, false) end
	releaseAll()
	if State.autoPlay then
		refreshLaneKeys()
		if State.retarget then State.retarget("toggle-on") end
	end
end
autoPlayVisual = UI.toggle(mainPage, "AUTO PLAY", 6, configState.AutoPlay,
	{ onSet = function(v) setAutoPlay(v, true) end })

local refreshSlidersHook = nil
local rangeRow = nil
local presetRow = UI.button(mainPage, 10, 38, 260, 28, {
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
local PRESET_NAMES = { "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" }
setDropdown = function(open)
	dropdownOpen = open == true
	presetArrow.Text = dropdownOpen and "^" or "v"
	if configState.Subtab == "MAIN" then
		root.Size = UDim2.fromOffset(ROOT_W,
			(configState.Preset == "SCORE" and not dropdownOpen) and SCORE_H or ROOT_H)
	end
	fitScale()
	for _, option in ipairs(presetOptions) do option.Visible = dropdownOpen end
	if presetShadow then presetShadow.Visible = dropdownOpen end
	if not dropdownOpen and refreshSlidersHook then refreshSlidersHook() end
end
presetShadow = UI.frame(mainPage, 14, 72, nil, 120, {
	Size = UDim2.new(1, -20, 0, 120), BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Visible = false, ZIndex = 19 })
local function refreshPresetVisual()
	presetValue.Text = configState.Preset
	for j, other in ipairs(presetOptions) do
		local selected = PRESET_NAMES[j] == configState.Preset
		other.BackgroundColor3 = selected and ROWHL or HEAD
		presetMarkers[j].Visible = selected
		other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
	end
end
for i, name in ipairs(PRESET_NAMES) do
	local option = UI.button(mainPage, 10, 38 + i * 30, 260, 28, {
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
		if configState.Preset ~= name then option.BackgroundColor3 = ROWHL end
	end)
	option.MouseLeave:Connect(function()
		option.BackgroundColor3 = configState.Preset == name and ROWHL or HEAD
	end)
	option.Activated:Connect(function()
		if State.mastery.on then
			refreshPresetVisual()
			setDropdown(false)
			return
		end
		configState.Preset = name
		refreshPresetVisual()
		setDropdown(false)
		if refreshSlidersHook then refreshSlidersHook() end
		saveConfig(true)
		if State.retarget then State.retarget("preset") end
	end)
	table.insert(presetOptions, option)
	table.insert(presetMarkers, marker)
end
presetRow.Activated:Connect(function() setDropdown(not dropdownOpen) end)
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if not dropdownOpen or not root.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 8 or relX > 216 or relY < 96 or relY > 250 then setDropdown(false) end
end))

local settingSliders = {}
local function currentParams()
	if configState.Preset == "CUSTOM" or configState.Preset == "SCORE" then
		return configState.Custom
	end
	return LOGIC.PRESETS[configState.Preset]
end
local function refreshSliders()
	local params = currentParams()
	local isTarget = configState.Preset == "SCORE"
	if configState.Subtab == "MAIN" then
		root.Size = UDim2.fromOffset(ROOT_W, (isTarget and not dropdownOpen) and SCORE_H or ROOT_H)
	end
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
local retargetDebounce = 0
local function queueRetarget(reason)
	retargetDebounce = os.clock()
	local stamp = retargetDebounce
	task.delay(0.25, function()
		if State.alive and retargetDebounce == stamp and State.retarget then
			State.retarget(reason)
		end
	end)
end
local function makeSetting(label, y, key, minValue, maxValue, format)
	local labelLabel = UI.label(mainPage, label, 10, y, 44, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	local valueLabel = UI.label(mainPage, "", 0, y, 44, 24, {
		Position = UDim2.new(1, -54, 0, y), Size = UDim2.fromOffset(44, 24),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
	local entry = { key = key, min = minValue, max = maxValue, format = format,
		labelLabel = labelLabel, valueLabel = valueLabel }
	local params = currentParams()
	local slider = UI.slider(mainPage, 54, y, 112, (params[key] - minValue) / (maxValue - minValue),
		{ scale = function() return rootScale.Scale end }, function(rel)
			if dropdownOpen or State.mastery.on or configState.Preset == "SCORE" then
				refreshSliders()
				return
			end
			local value = math.floor(entry.min + rel * (entry.max - entry.min) + 0.5)
			if configState.Preset ~= "CUSTOM" then
				local base = LOGIC.PRESETS[configState.Preset]
				configState.Custom = { Great = base.Great, Good = base.Good, Miss = base.Miss, Jitter = base.Jitter, Offset = base.Offset }
				configState.Preset = "CUSTOM"
				refreshPresetVisual()
				refreshSliders()
			end
			configState.Custom[entry.key] = value
			valueLabel.Text = format(value)
			saveConfig(true)
			queueRetarget("slider")
		end)
	entry.slider = slider
	table.insert(settingSliders, entry)
end
makeSetting("GREAT", 76, "Great", 0, 30, function(v) return v .. "%" end)
makeSetting("GOOD", 104, "Good", 0, 30, function(v) return v .. "%" end)
makeSetting("MISS", 132, "Miss", 0, 15, function(v) return v .. "%" end)
makeSetting("JITTER", 160, "Jitter", 0, 30, function(v) return v .. "ms" end)
makeSetting("OFFSET", 188, "Offset", -30, 30, function(v) return (v > 0 and "+" or "") .. v .. "ms" end)
local rangeLabel = UI.label(mainPage, "RANGE", 10, 76, 44, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, Visible = false })
local rangeValue = UI.label(mainPage, "", 0, 76, 44, 24, {
	Position = UDim2.new(1, -54, 0, 76), Size = UDim2.fromOffset(44, 24),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, Visible = false })
local rangeSlider = UI.rangeSlider(mainPage, 54, 76, 112,
	(configState.Target.Min - 50) / 50, (configState.Target.Max - 50) / 50,
	{ scale = function() return rootScale.Scale end }, function(lo, hi)
		if dropdownOpen or State.mastery.on then
			refreshSliders()
			return
		end
		configState.Target.Min = math.floor(50 + lo * 50 + 0.5)
		configState.Target.Max = math.floor(50 + hi * 50 + 0.5)
		rangeValue.Text = configState.Target.Min .. "-" .. configState.Target.Max .. "%"
		saveConfig(true)
		queueRetarget("range")
	end)
rangeSlider.track.Visible = false
rangeRow = { label = rangeLabel, value = rangeValue, slider = rangeSlider }
refreshSliders()
refreshSlidersHook = refreshSliders

local masteryVisual = UI.toggle(masteryPage, "AUTO MASTERY", 6, configState.AutoMastery,
	{ onSet = function(v)
		if State.setMastery then
			State.setMastery(v == true, true)
		else
			configState.AutoMastery = v == true
			saveConfig(true)
		end
	end })
State.masteryVisual = masteryVisual
UI.toggle(masteryPage, "AUTO SERVER HOP",
	LOGIC.MASTERY_DROPDOWN.HopToggleY, configState.AutoServerHop,
	{ onSet = function(v)
		configState.AutoServerHop = v == true
		saveConfig(true)
		if State.evaluateMastery then
			pcall(State.evaluateMastery, "auto-hop-toggle")
		end
	end })
UI.frame(masteryPage, 10, 62, 204, 1, { BackgroundColor3 = LINE })
local masteryRows = {}
local function masteryRow(name, y)
	UI.label(masteryPage, name, 10, y, 70, 18, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	masteryRows[name] = UI.label(masteryPage, "-", 80, y, 134, 18, {
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
end
local masterySelectBtn = UI.button(masteryPage,
	LOGIC.MASTERY_DROPDOWN.X, LOGIC.MASTERY_DROPDOWN.Y,
	LOGIC.MASTERY_DROPDOWN.W, LOGIC.MASTERY_DROPDOWN.H, {
	BackgroundColor3 = HEAD, BorderSizePixel = 0, Active = true, ZIndex = 15 })
UI.new("UIStroke", masterySelectBtn, { Color = LINE, Thickness = 1 })
UI.label(masterySelectBtn, "TARGET",
	LOGIC.MASTERY_DROPDOWN.LabelX, 0, LOGIC.MASTERY_DROPDOWN.LabelW, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, ZIndex = 16 })
local masterySelectLabel = UI.label(masterySelectBtn, "AUTO",
	LOGIC.MASTERY_DROPDOWN.ValueX, 0, LOGIC.MASTERY_DROPDOWN.ValueW, 24, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, ZIndex = 16 })
local masterySelectArrow = UI.label(masterySelectBtn, "v",
	LOGIC.MASTERY_DROPDOWN.ArrowX, 0, LOGIC.MASTERY_DROPDOWN.ArrowW, 24, {
	TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GREY, ZIndex = 16 })
masterySelectBtn.MouseEnter:Connect(function()
	masterySelectBtn.BackgroundColor3 = ROWHL
	masterySelectArrow.TextColor3 = WHITE
end)
masterySelectBtn.MouseLeave:Connect(function()
	masterySelectBtn.BackgroundColor3 = HEAD
	masterySelectArrow.TextColor3 = GREY
end)
masteryRow("LEVEL", 94)
masteryRow("NEXT", 112)
masteryRow("SEAT", 130)
masteryRow("TOTAL", 148)
local masteryBarBg = UI.frame(masteryPage, 10, 168, 204, 4, { BackgroundColor3 = ROWHL })
local masteryBarFill = UI.frame(masteryBarBg, 0, 0, 0, 4, { BackgroundColor3 = WHITE })
UI.label(masteryPage, "SONG", 10, 176, 70, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local songClip = UI.frame(masteryPage, 80, 176, 134, 18, {
	BackgroundTransparency = 1, ClipsDescendants = true })
local songTitleLabel = UI.label(songClip, "-", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE })
local songTitleLabel2 = UI.label(songClip, "", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, Visible = false })
local songDurLabel = UI.label(masteryPage, "", 80, 176, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
local songRow = { title = "-", dur = "", titleW = 0, clipW = 134, startClock = os.clock(), lastOffset = nil }
local function measureSongText(text)
	local ok, size = pcall(function()
		return TextService:GetTextSize(text, 12, PX, Vector2.new(10000, 18))
	end)
	if ok and size then return math.ceil(size.X) end
	return #text * 7
end
local function layoutSongRow()
	local durW = songRow.dur ~= "" and measureSongText(songRow.dur) or 0
	songRow.clipW = math.max(20, 134 - (durW > 0 and durW + 8 or 0))
	songClip.Size = UDim2.fromOffset(songRow.clipW, 18)
	songDurLabel.Text = songRow.dur
	songRow.titleW = measureSongText(songRow.title)
	local w = math.max(songRow.titleW, songRow.clipW)
	songTitleLabel.Text = songRow.title
	songTitleLabel.Size = UDim2.fromOffset(w, 18)
	songTitleLabel2.Text = songRow.title
	songTitleLabel2.Size = UDim2.fromOffset(w, 18)
	songTitleLabel2.Visible = songRow.titleW > songRow.clipW
	songRow.lastOffset = nil
end
function State.setSongRow(title, dur)
	title = tostring(title or "-")
	if title == "" then title = "-" end
	if songRow.title ~= title then songRow.startClock = os.clock() end
	songRow.title, songRow.dur = title, tostring(dur or "")
	layoutSongRow()
end
function State.setSongDuration(dur)
	dur = tostring(dur or "")
	if songRow.dur == dur then return end
	songRow.dur = dur
	layoutSongRow()
end
layoutSongRow()
local songMarqueeAcc = 0
table.insert(State.connections, RunService.RenderStepped:Connect(function(dt)
	if not State.alive or not masteryPage.Visible or not root.Visible then return end
	if songRow.titleW <= songRow.clipW then
		if songRow.lastOffset ~= 0 then
			songRow.lastOffset = 0
			songTitleLabel.Position = UDim2.fromOffset(0, 0)
			songTitleLabel2.Visible = false
		end
		return
	end
	songMarqueeAcc += dt
	if songMarqueeAcc < 1 / 30 then return end
	songMarqueeAcc = 0
	local offset = LOGIC.marqueeOffset(os.clock() - songRow.startClock, songRow.titleW, songRow.clipW)
	if songRow.lastOffset and math.abs(offset - songRow.lastOffset) < 0.01 then return end
	songRow.lastOffset = offset
	songTitleLabel.Position = UDim2.fromOffset(-offset, 0)
	songTitleLabel2.Visible = true
	songTitleLabel2.Position = UDim2.fromOffset(-offset + songRow.titleW + LOGIC.MARQUEE_GAP, 0)
end))
masteryRow("STATUS", 194)
local masteryDetail = UI.label(masteryPage, "AUTO MASTERY OFF", 10, 212, 204, 14, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, TextSize = 10 })
local hopBtn = UI.button(masteryPage, 10, LOGIC.MASTERY_DROPDOWN.HopY, 204, 28, {
	Size = UDim2.new(1, -20, 0, 28), Text = "NO SEAT? HOP NOW!", BackgroundColor3 = HEAD, BorderSizePixel = 0 })
UI.new("UIStroke", hopBtn, { Color = LINE, Thickness = 1 })
State.setHopButtonText = function(text) hopBtn.Text = text end
hopBtn.Activated:Connect(function()
	if State.hopNow then State.hopNow() end
end)
local function fitLabelText(text, maxW, textSize)
	text = tostring(text or "")
	local function width(t)
		local ok, size = pcall(function()
			return TextService:GetTextSize(t, textSize or 12, PX, Vector2.new(10000, 18))
		end)
		if ok and size then return size.X end
		return #t * 7
	end
	if width(text) <= maxW then return text end
	local lo, hi = 0, #text
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if width(LOGIC.fitText(text, mid)) <= maxW then lo = mid else hi = mid - 1 end
	end
	return LOGIC.fitText(text, math.max(1, lo))
end
local function setMasteryInfo(fields)
	for k, v in pairs(fields) do
		if k == "DETAIL" then
			masteryDetail.Text = fitLabelText(v, 204, 10)
		elseif k == "BAR" then
			masteryBarFill.Size = UDim2.fromOffset(math.floor(204 * math.clamp(tonumber(v) or 0, 0, 1) + 0.5), 4)
		elseif k == "TARGET" then
			if State.refreshMasterySelect then State.refreshMasterySelect() end
		elseif masteryRows[k] then
			masteryRows[k].Text = fitLabelText(v, 134, 12)
		end
	end
end
State.setMasteryInfo = setMasteryInfo

local masterySelectOptions = {}
local masterySelectLefts = {}
local masterySelectRights = {}
local masterySelectList = UI.new("ScrollingFrame", masteryPage, {
	Position = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.X, LOGIC.MASTERY_DROPDOWN.ListY),
	Size = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.W, LOGIC.MASTERY_DROPDOWN.ListH),
	CanvasSize = UDim2.fromOffset(0, 264), ScrollBarThickness = 4,
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Active = true, Visible = false, ZIndex = 30 })
local function refreshMasterySelect()
	masterySelectLabel.Text = fitLabelText(
		LOGIC.masterySelectLabel(configState.MasterySelect, State.mastery.target), 118, 12)
	local profile = State.profile
		or (State.modules.State and State.modules.State.Profile)
	local families = profile and type(profile.Mastery) == "table"
		and type(profile.Mastery.Families) == "table"
		and profile.Mastery.Families or nil
	local levelOf = State.modules.Progression and State.modules.Progression.Level
	for j, option in ipairs(masterySelectOptions) do
		local name = LOGIC.masterySelectOptions()[j]
		local left, right, selected = LOGIC.masteryOptionRow(name,
			configState.MasterySelect, State.mastery.target, families, levelOf)
		option.BackgroundColor3 = selected and WHITE or HEAD
		masterySelectLefts[j].Text = left
		masterySelectLefts[j].TextColor3 = selected and DARK or WHITE
		masterySelectRights[j].Text = right
		masterySelectRights[j].TextColor3 = selected and DARK or GREY
	end
end
State.refreshMasterySelect = refreshMasterySelect
setMasteryDropdown = function(open)
	masteryDropdownOpen = open == true
	masterySelectList.Visible = masteryDropdownOpen
	masterySelectArrow.Text = masteryDropdownOpen and "^" or "v"
	if masteryDropdownOpen then refreshMasterySelect() end
end
for i, name in ipairs(LOGIC.masterySelectOptions()) do
	local option = UI.button(masterySelectList, 0, (i - 1) * LOGIC.MASTERY_DROPDOWN.OptionH, LOGIC.MASTERY_DROPDOWN.OptionW, LOGIC.MASTERY_DROPDOWN.OptionH, {
		BackgroundColor3 = HEAD, BorderSizePixel = 0, ZIndex = 31, Active = true })
	local leftLabel = UI.label(option, name, 10, 0, 130, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, ZIndex = 32 })
	local rightLabel = UI.label(option, "", 140, 0, 48, 24, {
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, ZIndex = 32 })
	option.MouseEnter:Connect(function()
		if configState.MasterySelect ~= name then option.BackgroundColor3 = ROWHL end
	end)
	option.MouseLeave:Connect(function()
		option.BackgroundColor3 = configState.MasterySelect == name and WHITE or HEAD
	end)
	option.Activated:Connect(function()
		configState.MasterySelect = name
		saveConfig(true)
		refreshMasterySelect()
		setMasteryDropdown(false)
		if State.setMasterySelect then State.setMasterySelect(name) end
	end)
	table.insert(masterySelectOptions, option)
	table.insert(masterySelectLefts, leftLabel)
	table.insert(masterySelectRights, rightLabel)
end
refreshMasterySelect()
masterySelectBtn.Activated:Connect(function()
	setMasteryDropdown(not masteryDropdownOpen)
end)
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if not masteryDropdownOpen or not root.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	local inBtn = relX >= 10 and relX <= 214 and relY >= 128 and relY <= 152
	local inList = relX >= 10 and relX <= 214 and relY >= 154 and relY <= 282
	if not inBtn and not inList then setMasteryDropdown(false) end
end))

setPage = function(page, userAction)
	if page ~= "MAIN" and page ~= "MASTERY" then page = "MAIN" end
	configState.Subtab = page
	mainPage.Visible = page == "MAIN"
	masteryPage.Visible = page == "MASTERY"
	subtabBtns.MAIN.BackgroundColor3 = page == "MASTERY" and DARK or WHITE
	subtabBtns.MAIN.TextColor3 = page == "MASTERY" and WHITE or DARK
	subtabBtns.MASTERY.BackgroundColor3 = page == "MASTERY" and WHITE or DARK
	subtabBtns.MASTERY.TextColor3 = page == "MASTERY" and DARK or WHITE
	if masteryDropdownOpen and setMasteryDropdown then setMasteryDropdown(false) end
	if page == "MASTERY" then
		if dropdownOpen and setDropdown then setDropdown(false) end
		root.Size = UDim2.fromOffset(ROOT_W, MASTERY_H)
	else
		root.Size = UDim2.fromOffset(ROOT_W,
			(configState.Preset == "SCORE" and not dropdownOpen) and SCORE_H or ROOT_H)
	end
	fitScale()
	if userAction then
		saveConfig(true)
	end
end
setPage(configState.Subtab, false)

function State.cleanup()
	if not State.alive then return end
	State.alive = false
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
	saveConfig()
	releaseAll()
	for _, c in ipairs(State.connections) do pcall(function() c:Disconnect() end) end
	if gui then pcall(function() gui:Destroy() end) end
	if genv.SAKIZU_JAZZ_V1 == State then genv.SAKIZU_JAZZ_V1 = nil end
end
gui.Destroying:Connect(function()
	if State.alive then State.cleanup() end
end)
closeBtn.Activated:Connect(function() State.cleanup() end)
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
		if active then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
	end)
	table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
		if not active then return end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil
			return
		end
		local sameTouch = inp == active
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if not sameTouch and not mouseMove then return end
		local d = inp.Position - dragStart
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then active = nil end
	end))
	table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(iconBtn, iconBtn)
local panelDrag, panelDragStart, panelFrameStart = nil, nil, nil
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if panelDrag or not root.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 0 or relX > ROOT_W or relY < 0 or relY > root.AbsoluteSize.Y / rootScale.Scale then return end
	if relY >= 32 and relY <= 128 and relX >= 8 and relX <= 216 then return end
	if dropdownOpen and relY >= 128 and relY <= 250 and relX >= 8 and relX <= 216 then return end
	if masteryDropdownOpen and relY >= 128 and relY <= 282 and relX >= 8 and relX <= 216 then return end
	if relY >= 134 and relY <= 274 and relX >= 52 and relX <= 168 then return end
	if configState.Subtab == "MASTERY" and relY >= 290 and relY <= 318 and relX >= 8 and relX <= 216 then return end
	if relY < 34 and relX >= 162 then return end
	panelDrag = inp
	panelDragStart = inp.Position
	panelFrameStart = root.Position
end))
table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
	if not panelDrag then return end
	if panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		panelDrag = nil
		return
	end
	local sameTouch = inp == panelDrag
	local mouseMove = panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and inp.UserInputType == Enum.UserInputType.MouseMovement
	if not sameTouch and not mouseMove then return end
	local d = inp.Position - panelDragStart
	local vp = gui.AbsoluteSize
	local maxX = math.max(0, vp.X - root.AbsoluteSize.X)
	local maxY = math.max(0, vp.Y - root.AbsoluteSize.Y)
	root.Position = UDim2.fromOffset(
		math.clamp(panelFrameStart.X.Offset + d.X, 0, maxX),
		math.clamp(panelFrameStart.Y.Offset + d.Y, 0, maxY))
end))
table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
	if inp == panelDrag then panelDrag = nil end
end))
table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
	panelDrag = nil
end))
table.insert(State.connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))
fitScale()
table.insert(State.connections, UserInputService.InputBegan:Connect(function(input, processed)
	local shiftIsLaneKey = false
	for _, candidate in ipairs(State.laneKeys or DEFAULT_LANE_KEYS) do
		if candidate == Enum.KeyCode.RightShift then shiftIsLaneKey = true end
	end
	if not processed and not shiftIsLaneKey and input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
			fitScale()
		else
			root.Visible = not root.Visible
		end
	end
end))

local function gauss()
	local u1 = math.max(math.random(), 1e-9)
	local u2 = math.random()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local function leadNow()
	local clock = State.modules.Clock
	if clock and type(clock.Lead) == "number" then return clock.Lead end
	return 0
end
local function audioOffsetNow()
	local clock = State.modules.Clock
	if clock and type(clock.AudioOffset) == "number" then return clock.AudioOffset end
	return 0
end
local function judgedNow()
	if not State.startTime then return -math.huge end
	return workspace:GetServerTimeNow() - State.startTime + leadNow() - audioOffsetNow()
end

local function assignTargets(entries, mode)
	local _, _, drift = LOGIC.assignTargets(entries, {
		preset = configState.Preset,
		params = currentParams(),
		mid = (configState.Target.Min + configState.Target.Max) / 200,
		drift = State.drift,
		rand = math.random,
		gauss = gauss,
	})
	State.drift = drift
end

local function buildEntries(sheet, windows, fromT, judged)
	local notes = sheet.Notes or {}
	local entries = {}
	local lastByLane = {}
	for i, note in ipairs(notes) do
		local e = { note = note, done = false, tier = nil, targetMs = nil, weight = 0 }
		local prev = lastByLane[note.Lane]
		if prev then
			e.prevGap = note.T - prev.note.T
			prev.nextGap = e.prevGap
		end
		lastByLane[note.Lane] = e
		if fromT and note.T < fromT - 0.000001 then
			e.done = true
			e.standin = true
			e.weight = 0
		elseif judged and note.T < judged - 0.17 then
			e.done = true
			e.phantom = true
			e.weight = 0
		end
		if LOGIC.inWindow(windows, note.T) then
			e.improv = true
		end
		table.insert(entries, e)
	end
	return entries
end

local function clearChart(reason)
	if reason == "song-end" or reason == "run-ended" or reason == "fallback-ended" then
		if State.runKey and (State.kind == "Live" or State.kind == "Fallback") then
			State.endedLatch = State.runKey
		end
	end
	State.chart = nil
	State.sheetRef = nil
	State.windows = {}
	State.startTime = nil
	State.endTime = nil
	State.songId = nil
	State.chair = nil
	State.difficulty = nil
	State.kind = nil
	State.runKey = nil
	releaseAll()
end

local function installChart(sheet, windows, meta, adopt)
	local judged = nil
	if meta.startTime then
		judged = workspace:GetServerTimeNow() - meta.startTime + leadNow() - audioOffsetNow()
	end
	local entries = buildEntries(sheet, windows, meta.fromT, if adopt then nil else judged)
	if adopt and State.chart then
		local buckets = {}
		for _, old in ipairs(State.chart) do
			local id = LOGIC.noteIdentity(old.note)
			buckets[id] = buckets[id] or {}
			table.insert(buckets[id], old)
		end
				for _, e in ipairs(entries) do
			local bucket = buckets[LOGIC.noteIdentity(e.note)]
			if bucket and #bucket > 0 then
				local old = table.remove(bucket, 1)
				e.done = old.done
				e.tier = old.tier
				e.targetMs = old.targetMs
				e.weight = old.weight
				e.standin = old.standin
				e.phantom = old.phantom
			elseif judged and e.note.T < judged - 0.17 then
				e.done = true
				e.phantom = true
			end
		end
		assignTargets(entries, "retarget")
	else
		assignTargets(entries, "fresh")
	end
	State.chart = entries
	State.sheetRef = sheet
	State.windows = windows or {}
	State.startTime = meta.startTime
	State.endTime = meta.endTime
	State.songId = meta.songId
	State.chair = meta.chair
	State.difficulty = meta.difficulty
	State.kind = meta.kind
	State.runKey = meta.runKey
	local song = State.modules.Songs and State.modules.Songs.ById and meta.songId
		and State.modules.Songs.ById[meta.songId]
	State.songTitle = (song and song.Title) or meta.songId or "-"
	State.songLength = LOGIC.chartLength(LOGIC.songDuration(song),
		meta.startTime, meta.endTime, sheet and sheet.EndT)
	if State.setSongRow then
		State.setSongRow(State.songTitle, State.songLength and LOGIC.durationText(State.songLength) or "")
	end
end

State.retarget = function(reason)
	if not State.chart then return end
	assignTargets(State.chart, "retarget")
end

local function tryRequire(path, label)
	local ok, result = pcall(function()
		local node = path
		return require(node)
	end)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local function findChildPath(rootNode, names, timeout)
	local node = rootNode
	for _, name in ipairs(names) do
		if not node then return nil end
		node = node:WaitForChild(name, timeout or 5)
	end
	return node
end

local function loadModules()
	local shared = findChildPath(ReplicatedStorage, { "JBS", "Shared" }, 10)
	if not State.alive then return end
	if shared then
		for _, name in ipairs({ "Config", "Songs", "Charts", "Arranger", "SoloCast", "Progression", "Chairs" }) do
			if not State.alive then return end
			local node = shared:FindFirstChild(name)
			if node then State.modules[name] = tryRequire(node, "Shared/" .. name) end
		end
	end
	if not State.alive then return end
	local playerScripts = LocalPlayer:WaitForChild("PlayerScripts", 10)
	if not State.alive then return end
	local client = playerScripts and findChildPath(playerScripts, { "JBSClient" }, 10)
	if not State.alive then return end
	if client then
		local paths = {
			Input = { "Gameplay", "Input" },
			Gameplay = { "Gameplay", "Gameplay" },
			State = { "Core", "State" },
			Clock = { "Core", "Clock" },
			Settings = { "Core", "Settings" },
			Actions = { "Core", "Actions" },
		}
		for label, names in pairs(paths) do
			if not State.alive then return end
			local node = findChildPath(client, names, 5)
			if not State.alive then return end
			if node then
				State.modules[label] = tryRequire(node, "Client/" .. label)
			end
		end
	end
	if not State.alive then return end
	local stateMod = State.modules.State
	
	if not State.alive then return end
	refreshLaneKeys()
	local settingsMod = State.modules.Settings
	if settingsMod and settingsMod.Changed and settingsMod.Changed.Connect then
		local ok, conn = pcall(function()
			return settingsMod.Changed:Connect(function()
				if State.alive then refreshLaneKeys() end
			end)
		end)
		if ok and conn then table.insert(State.connections, conn) end
	end
	if not State.alive then return end
	State.modulesReady = true
	if not State.alive then return end
	if not State.alive then return end
	if stateMod and stateMod.ProfileChanged and stateMod.ProfileChanged.Connect then
		local ok, conn = pcall(function()
			return stateMod.ProfileChanged:Connect(function(profile)
				State.profile = profile
				if State.evaluateMastery then State.evaluateMastery("profile") end
			end)
		end)
		if ok and conn then table.insert(State.connections, conn) end
	end
	if not State.alive then return end
	if stateMod and stateMod.ResultsReceived and stateMod.ResultsReceived.Connect then
		local ok, conn = pcall(function()
			return stateMod.ResultsReceived:Connect(function(results)
				
				if State.evaluateMastery then State.evaluateMastery("results") end
			end)
		end)
		if ok and conn then table.insert(State.connections, conn) end
	end
	if not State.alive then return end
	if stateMod and stateMod.Profile then
		State.profile = stateMod.Profile
	end
	if State.alive and State.evaluateMastery then State.evaluateMastery("boot") end
end

local function currentRun()
	local gameplay = State.modules.Gameplay
	if gameplay then
		if gameplay.Live and gameplay.Live.Run and not gameplay.Live.Run.Ended then
			local run = gameplay.Live.Run
			return run, "Live"
		end
		if gameplay.Local and gameplay.Local.Kind == "Practice" and gameplay.Local.Run and not gameplay.Local.Run.Ended then
			local run = gameplay.Local.Run
			return run, run.Kind or "Practice"
		end
	end
	return nil, nil
end

local function fallbackChart()
	local stateMod = State.modules.State
	local songs, arranger, charts = State.modules.Songs, State.modules.Arranger, State.modules.Charts
	if not (stateMod and songs and arranger and charts) then return nil end
	local session = stateMod.Session and stateMod.Session()
	if not session or not session.SongId then return nil end
	local chair, entry = nil, nil
	if stateMod.MyChair then chair, entry = stateMod.MyChair() end
	if not chair then return nil end
	local song = songs.ById and songs.ById[session.SongId]
	if not song then return nil end
	local function sigOf(value, depth)
		if type(value) ~= "table" then return tostring(value) end
		if (depth or 0) > 3 then return "..." end
		local keys = {}
		for k in pairs(value) do table.insert(keys, tostring(k)) end
		table.sort(keys)
		local parts = {}
		for _, k in ipairs(keys) do
			local v = value[k]
			if v == nil then
				for kk, vv in pairs(value) do
					if tostring(kk) == k then
						v = vv
						break
					end
				end
			end
			table.insert(parts, k .. "=" .. sigOf(v, (depth or 0) + 1))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	local cacheKey = table.concat({
		tostring(session.Id), tostring(session.SongId), tostring(chair),
		tostring(entry and entry.Difficulty),
		sigOf(session.Assignments), sigOf(session.Variants),
		tostring(session.Jam),
	}, "|")
	if State.fallbackCache and State.fallbackCache.key == cacheKey then
		local fromT2 = nil
		if entry and type(entry.Late) == "table" and entry.Late.Session == session.Id then fromT2 = entry.Late.T end
		return State.fallbackCache.sheet, State.fallbackCache.windows, {
			kind = "Fallback", sessionId = session.Id, songId = session.SongId, chair = chair,
			difficulty = entry and entry.Difficulty, startTime = session.StartTime,
			endTime = session.EndTime, fromT = fromT2,
		}
	end
	local ok, sheet, windows = pcall(function()
		local flags = session.Jam and { Jam = true } or nil
		local plan = charts.AtTempo(arranger.Build(song,
			session.Assignments or arranger.DefaultAssignments(song, arranger.Plan(song, flags)),
			session.Variants or arranger.ResolveVariants(song), flags), nil)
		local diff = (entry and entry.Difficulty) or "Easy"
		local built = charts.Build(plan, chair, diff)
		return built, charts.ImprovWindows(plan, chair)
	end)
	if not ok then
		return nil
	end
	local fromT = nil
	if entry and type(entry.Late) == "table" and entry.Late.Session == session.Id then
		fromT = entry.Late.T
	end
	State.fallbackCache = { key = cacheKey, sheet = sheet, windows = windows }
	return sheet, windows, {
		kind = "Fallback", sessionId = session.Id, songId = session.SongId, chair = chair,
		difficulty = entry and entry.Difficulty, startTime = session.StartTime,
		endTime = session.EndTime, fromT = fromT,
	}
end

local function currentPhase()
	local stateMod = State.modules.State
	if stateMod and stateMod.Phase then
		local ok, phase = pcall(stateMod.Phase)
		if ok then return phase end
	end
	return nil
end

local function pollChart()
	if not State.modulesReady then return end
	local phase = currentPhase()
	local run, kind = currentRun()
	if run and run.Sheet and run.Sheet.Notes then
		local session = run.Session or {}
		local meta = {
			kind = kind, songId = session.SongId, chair = run.Chair,
			difficulty = run.Difficulty, startTime = session.StartTime,
			endTime = session.EndTime, fromT = nil,
		}
		meta.runKey = LOGIC.runKey(session.Id, meta.songId, meta.chair, meta.startTime)
		local stateMod = State.modules.State
		if stateMod and stateMod.MyChair then
			local _, entry = stateMod.MyChair()
			if entry and type(entry.Late) == "table" and entry.Late.Session == session.Id then
				meta.fromT = entry.Late.T
			end
		end
		local judged = meta.startTime
			and (workspace:GetServerTimeNow() - meta.startTime + leadNow() - audioOffsetNow()) or nil
		local song = State.modules.Songs and State.modules.Songs.ById and meta.songId
			and State.modules.Songs.ById[meta.songId]
		local length = LOGIC.chartLength(LOGIC.songDuration(song),
			meta.startTime, meta.endTime, run.Sheet.EndT)
		local block, clearLatch = LOGIC.latchDecision(State.endedLatch, meta.runKey,
			kind, phase, judged, length, run.Ended == true)
		if clearLatch then State.endedLatch = nil end
		if block then
			State.endedLatch = meta.runKey
			if State.chart and State.runKey == meta.runKey then
				clearChart("song-end")
			end
			return
		end
		if State.sheetRef ~= run.Sheet then
			local sameSong = State.chart ~= nil and State.songId == meta.songId
				and State.startTime == meta.startTime and State.chair == meta.chair
			installChart(run.Sheet, run.Windows or run.Sheet.Improv or {}, meta, sameSong)
		else
			State.windows = run.Windows or State.windows
			if meta.startTime then State.startTime = meta.startTime end
			State.runKey = meta.runKey
		end
		return
	end
	if phase == "Prepare" or phase == "Voting" then
		State.endedLatch = nil
	end
	if State.modules.Gameplay then
		if State.chart then clearChart("run-ended") end
		return
	end
	local sheet, windows, meta = fallbackChart()
	if sheet then
		meta.runKey = LOGIC.runKey(meta.sessionId, meta.songId, meta.chair, meta.startTime)
		local judged = meta.startTime
			and (workspace:GetServerTimeNow() - meta.startTime + leadNow() - audioOffsetNow()) or nil
		local song = State.modules.Songs and State.modules.Songs.ById and meta.songId
			and State.modules.Songs.ById[meta.songId]
		local length = LOGIC.chartLength(LOGIC.songDuration(song),
			meta.startTime, meta.endTime, sheet.EndT)
		local block, clearLatch = LOGIC.latchDecision(State.endedLatch, meta.runKey,
			meta.kind, phase, judged, length, false)
		if clearLatch then State.endedLatch = nil end
		if block then
			State.endedLatch = meta.runKey
			if State.chart and State.runKey == meta.runKey then
				clearChart("song-end")
			end
			return
		end
		if State.sheetRef ~= sheet then
			local sameSong = State.chart ~= nil and State.songId == meta.songId
				and State.startTime == meta.startTime and State.chair == meta.chair
			installChart(sheet, windows, meta, sameSong)
		end
	elseif State.chart then
		clearChart("fallback-ended")
	end
end

local function scheduleRelease(lane, token, atJudged, stamp)
	table.insert(State.releases, { lane = lane, token = token, at = atJudged, stamp = stamp })
end

local function doPress(entry, judged)
	local note = entry.note
	local deltaMs = entry.targetMs or 0
	local stamp = LOGIC.pressServerTime(State.startTime, note.T, leadNow(), audioOffsetNow(), deltaMs / 1000)
	if State.laneDown[note.Lane] then
		releaseLane(note.Lane, stamp - 0.01)
		State.laneDown[note.Lane] = nil
	end
	local ok = pressLane(note.Lane, stamp)
	if not ok then return end
	entry.done = true
	State.tokenSeq += 1
	local token = State.tokenSeq
	State.laneDown[note.Lane] = token
	State.laneToken[note.Lane] = token
	local holdLen = note.Hold or 0
	local relDelta
	if holdLen > 0 then
		relDelta = LOGIC.holdReleaseDelta(holdLen, math.random())
	else
		relDelta = LOGIC.tapReleaseDelta(entry.nextGap, nil)
	end
	local relJudged = note.T + deltaMs / 1000 + relDelta
	local relStamp = LOGIC.pressServerTime(State.startTime, relJudged, leadNow(), audioOffsetNow(), 0)
	scheduleRelease(note.Lane, token, relJudged, relStamp)
	if note.Flick and note.FlickT then
		local flickJudged = note.FlickT
		local flickStamp = LOGIC.pressServerTime(State.startTime, flickJudged, leadNow(), audioOffsetNow(), 0)
		table.insert(State.releases, { flickLane = note.Flick, at = flickJudged, stamp = flickStamp, flick = true })
	end
end

local function processReleases(judged)
	for i = #State.releases, 1, -1 do
		local rel = State.releases[i]
		if judged >= rel.at - 0.02 then
			
			local stamp = State.startTime
				and LOGIC.pressServerTime(State.startTime, rel.at, leadNow(), audioOffsetNow(), 0)
				or rel.stamp
			if rel.flick then
				if State.laneDown[rel.flickLane] then
					if judged > rel.at + 0.1 then
						table.remove(State.releases, i)
					end
				elseif pressLane(rel.flickLane, stamp) then
					table.remove(State.releases, i)
					State.tokenSeq += 1
					State.laneDown[rel.flickLane] = State.tokenSeq
					State.laneToken[rel.flickLane] = State.tokenSeq
					table.insert(State.releases, { lane = rel.flickLane, token = State.tokenSeq, at = rel.at + 0.06, flickRelease = true })
				elseif judged > rel.at + 0.1 then
					table.remove(State.releases, i)
				end
			else
				table.remove(State.releases, i)
				if State.laneToken[rel.lane] == rel.token then
					releaseLane(rel.lane, stamp)
					State.laneDown[rel.lane] = nil
					State.laneToken[rel.lane] = nil
				end
			end
		end
	end
end

local function scheduler(dt)
	if dt and dt > 0 then
		State.frameEma = State.frameEma * 0.9 + math.min(dt, 0.1) * 0.1
	end
	pollChart()
	if not State.chart or not State.startTime then
		return
	end
	local judged = judgedNow()
	processReleases(judged)
	if LOGIC.schedulerPastEnd(State.kind, judged, State.songLength) then
		clearChart("song-end")
		return
	end
	if State.songLength and State.setSongDuration then
		local remaining = State.songLength - math.max(0, judged)
		State.setSongDuration(LOGIC.countdownText(remaining))
	end
	local inputMod = State.modules.Input
	local improvMode = inputMod and inputMod.Mode == "Improv"
	if not State.autoPlay then return end
	if improvMode then return end
	
	local lead
	local autoPressAvailable = State.modules.Input
		and type(State.modules.Input.AutoPress) == "function"
	if State.route == "callfn" or State.route == "vim" or not autoPressAvailable then
		lead = State.frameEma * 0.5
	else
		lead = math.clamp(State.frameEma * 0.9, 0.004, 0.012)
	end
	for _, entry in ipairs(State.chart) do
		if not entry.done and entry.note.T > judged + 0.25 then
			break
		end
		if not entry.done then
			local note = entry.note
			if entry.improv or LOGIC.inWindow(State.windows, note.T) then
				if judged > note.T then
					entry.done = true
				end
			elseif entry.tier == "Miss" or entry.targetMs == nil then
				if judged >= note.T then
					entry.done = true
				end
			else
				local pressAt = note.T + entry.targetMs / 1000
				if judged + lead >= pressAt then
					if judged > note.T + 0.14 then
						entry.done = true
					else
						doPress(entry, judged)
					end
				end
			end
		end
	end
end

local function profileNow()
	return State.profile or (State.modules.State and State.modules.State.Profile)
end
local function familiesNow(profile)
	if profile and type(profile.Mastery) == "table"
		and type(profile.Mastery.Families) == "table" then
		return profile.Mastery.Families
	end
	return nil
end
local function settingsDifficulty()
	local settings = State.modules.Settings
	if settings and type(settings.Get) == "function" then
		local ok, cur = pcall(settings.Get)
		if ok and type(cur) == "table" then return cur.Difficulty end
	end
	return nil
end
local function setSettingsDifficulty(diff, why)
	if settingsDifficulty() == diff then return end
	local settings = State.modules.Settings
	if settings and type(settings.Set) == "function" then
		pcall(settings.Set, { Difficulty = diff })
	end
end

local function callAction(name, payload)
	local actions = State.modules.Actions
	if not actions or type(actions.Call) ~= "function" then
		return { ok = false, err = "Actions unavailable" }
	end
	local ok, result = pcall(actions.Call, name, payload)
	if not ok or type(result) ~= "table" then
		return { ok = false, err = tostring(result) }
	end
	return result
end

local function beginAction(kind)
	local m = State.mastery
	if m.actionBusy then return nil end
	m.actionSeq += 1
	m.actionBusy = true
	return { generation = m.generation, seq = m.actionSeq, kind = kind }
end
local function finishAction(token)
	local m = State.mastery
	if not token then return false end
	local current = LOGIC.isCurrentAction(m.generation, token.generation, m.actionSeq, token.seq)
	if m.actionSeq == token.seq then
		m.actionBusy = false
	end
	return current
end
local function forceFlawless()
	if configState.Preset ~= "FLAWLESS" then
		configState.Preset = "FLAWLESS"
		refreshPresetVisual()
		refreshSliders()
		if State.retarget then State.retarget("mastery-force") end
	end
	if not State.autoPlay then
		setAutoPlay(true, false)
	end
end

local function noteDifficultyRefusal(diff, err, label)
	if not LOGIC.lockRefusal(err, diff) then return end
	local m = State.mastery
	if m.diffRefused[diff] then return end
	local profile = State.profile
	local rep = profile and tonumber(profile.Reputation) or 0
	local prog = State.modules.Progression
	local clearAt = LOGIC.nextRankThreshold(rep, prog and prog.Ranks)
	m.diffRefused[diff] = clearAt or math.huge
end
local function ensureDifficulty(desired, entries, phase, seatedOrQueued, quiet)
	if quiet then return end
	setSettingsDifficulty(desired, "mastery")
	if not seatedOrQueued
		or not LOGIC.difficultyMismatch(desired, entries, settingsDifficulty()) then return end
	local phaseOk = phase == "Idle" or phase == "Voting" or phase == "Reveal"
		or phase == "Results" or phase == "Prepare"
	if not phaseOk then return end
	local m = State.mastery
	if os.clock() < (m.diffBackoffUntil or 0) then return end
	if os.clock() - m.lastDiffAt < 3 then return end
	local token = beginAction("SetDifficulty")
	if not token then return end
	m.lastDiffAt = os.clock()
	task.spawn(function()
		local result = callAction("SetDifficulty", { difficulty = desired })
		if not finishAction(token) then
			return
		end
		if result.ok then
			m.diffFails = 0
		else
			m.diffFails += 1
			local backoff = LOGIC.backoffSeconds(m.diffFails, 2, 30)
			m.diffBackoffUntil = os.clock() + backoff
			noteDifficultyRefusal(desired, result.err, "SetDifficulty")
		end
		if State.alive and State.evaluateMastery then State.evaluateMastery("setdifficulty") end
	end)
end
local function doReserve(chair, diff, why)
	local m = State.mastery
	if not LOGIC.stayLatchAllows(m.stayLatchChair, chair, why) then return end
	if os.clock() < m.backoffUntil then return end
	local key = chair .. "|" .. diff
	if m.lastReserveKey == key and os.clock() - (m.lastReserveAt or 0) < 2 then return end
	local token = beginAction("Reserve")
	if not token then return end
	m.lastReserveKey = key
	m.lastReserveAt = os.clock()
	if why == "stay" then m.stayLatchChair = chair end
	task.spawn(function()
		local result = callAction("Reserve", { chair = chair, difficulty = diff })
		if not finishAction(token) then
			return
		end
		if result.ok then
			m.reserveFails = 0
			m.backoffUntil = 0
		else
			if why == "stay" and m.stayLatchChair == chair then
				m.stayLatchChair = nil
			end
			m.reserveFails += 1
			local backoff = LOGIC.backoffSeconds(m.reserveFails, 2, 30)
			m.backoffUntil = os.clock() + backoff
			noteDifficultyRefusal(diff, result.err, "Reserve")
		end
		task.wait(0.5)
		if State.alive and State.evaluateMastery then State.evaluateMastery("reserve") end
	end)
end
local function songDurationFor(song)
	if type(song) ~= "table" or not song.Id then return nil, "none" end
	local cache = State.mastery.songDurCache
	if cache[song.Id] ~= nil then return cache[song.Id] or nil, "cache" end
	local dur, source = nil, "none"
	local arranger = State.modules.Arranger
	if arranger and type(arranger.Plan) == "function" then
		local ok, plan = pcall(arranger.Plan, song)
		if ok and type(plan) == "table" then
			dur = LOGIC.planDuration(plan.EndBeat, plan.SecPerBeat)
			if dur then source = "plan-tempo" end
		end
	end
	if not dur then
		dur = LOGIC.songDuration(song)
		if dur then source = "bars" end
	end
	cache[song.Id] = dur or false
	return dur, source
end
local function doVote(ballot, intendedChair, desiredDiff, profile)
	local m = State.mastery
	if not ballot or ballot.Id == nil or type(ballot.Options) ~= "table" then return end
	if m.votedBallot == ballot.Id then return end
	if os.clock() < (m.voteBackoffUntil or 0) then return end
	if os.clock() - m.lastVoteAt < 2 then return end
	
	local token = beginAction("Vote")
	if not token then return end
	
	local okCompute, pickOrErr, myVote = pcall(function()
	local stateMod = State.modules.State
	local myVote = stateMod and stateMod.MyVote and stateMod.MyVote() or nil
	local bestMap = profile and type(profile.Stats) == "table"
		and type(profile.Stats.Best) == "table" and profile.Stats.Best or {}
	local options = {}
	for i, opt in ipairs(ballot.Options) do
		local songId = type(opt) == "table" and opt.SongId or nil
		local song = songId and State.modules.Songs and State.modules.Songs.ById
			and State.modules.Songs.ById[songId]
		local dur = song and songDurationFor(song) or nil
		local bestKey = nil
		if songId and intendedChair then
			local prog = State.modules.Progression
			if prog and type(prog.BestKey) == "function" then
				local okKey, keyResult = pcall(prog.BestKey, songId, intendedChair, desiredDiff)
				bestKey = okKey and keyResult or (songId .. ":" .. intendedChair .. ":" .. desiredDiff)
			else
				bestKey = songId .. ":" .. intendedChair .. ":" .. desiredDiff
			end
		end
		local hasBest = bestKey ~= nil and bestMap[bestKey] ~= nil
		table.insert(options, { songId = songId,
			title = song and song.Title or songId, duration = dur, hasBest = hasBest })
	end
	local pick = LOGIC.votePick(options)
	return pick, myVote
	end)
	if not okCompute then
		finishAction(token)
		return
	end
	local pick = pickOrErr
	if not pick then
		finishAction(token)
		return
	end
	if myVote ~= nil then
		m.votedBallot = ballot.Id
		finishAction(token)
		return
	end
	
	if not m.on or not LOGIC.isCurrentAction(m.generation, token.generation,
		m.actionSeq, token.seq) then
		finishAction(token)
		return
	end
	m.lastVoteAt = os.clock()
	task.spawn(function()
		local result = callAction("Vote", { index = pick.index })
		if not finishAction(token) then
			return
		end
		if result.ok then
			m.votedBallot = ballot.Id
			m.voteFails = 0
		else
			m.voteFails += 1
			local backoff = LOGIC.backoffSeconds(m.voteFails, 2, 15)
			m.voteBackoffUntil = os.clock() + backoff
		end
		if State.alive and State.evaluateMastery then State.evaluateMastery("vote") end
	end)
end
local function clearTeleportQueue()
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
end

local function cancelHopPending(reason)
	local m = State.mastery
	if not m.hopPendingJob then return false end
	m.hopPendingJob = nil
	m.hopPendingFromJob = nil
	m.hopPendingAt = 0
	m.hopPendingTarget = nil
	m.allTakenSince = nil
	clearTeleportQueue()
	return true
end
local function setHopRefusedInfo(why, manual)
	if not State.setMasteryInfo then return end
	if why == "seated-other" or why == "queued-other" or why == "not-audience" then
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = "SEATED/QUEUED" })
	elseif why == "hop-pending" then
		State.setMasteryInfo({ STATUS = "HOP PENDING", DETAIL = "TELEPORT SENT" })
	elseif why == "practice" then
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = "PRACTICE" })
	elseif why == "encore-quiet" then
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = "ENCORE/DUET QUIET" })
	else
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = string.upper(tostring(why)) })
	end
end
local function freshHopGuard(manual, where, force)
	local m = State.mastery
	if State.evaluateMastery then
		pcall(State.evaluateMastery, "hop-fresh-" .. where, true)
			end
	local guard = m.lastGuard
	if not guard then return false, "no-board-snapshot" end
	local copy = {}
	for k, v in pairs(guard) do copy[k] = v end
	copy.manual = manual == true
	local ok, why = LOGIC.hopGuard(copy, force == true)
	return ok, why
end
local function masteryHop(reason, manual, force)
	local m = State.mastery
	if m.hopBusy or not m.on then return end
	if m.hopPendingJob then
		return
	end
	if os.clock() < m.hopBackoffUntil and not force then
		return
	end
	m.hopBusy = true
	local hopGeneration = m.generation
	task.spawn(function()
		local function fail(msg)
			m.hopFails += 1
			local backoff = LOGIC.backoffSeconds(m.hopFails, 5, 60)
			m.hopBackoffUntil = os.clock() + backoff
			m.hopBusy = false
			if State.setMasteryInfo then
				State.setMasteryInfo({ SEAT = "TAKEN", STATUS = "HOP FAILED " .. backoff .. "s", DETAIL = msg })
			end
		end
		if State.setMasteryInfo then
			State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOPPING", DETAIL = tostring(reason) })
		end
		configState.AutoMastery = true
		saveConfig(true)
		local url = LOGIC.hopServersUrl(game.PlaceId)
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if not ok or type(body) ~= "string" then
			fail("HttpGet " .. tostring(body))
			return
		end
		local okJson, decoded = pcall(function() return HttpService:JSONDecode(body) end)
		if not okJson or type(decoded) ~= "table" then
			fail("JSONDecode len=" .. #body
				.. " head=" .. LOGIC.hopBodyHead(body))
			return
		end
		local apiErr = LOGIC.hopServersError(decoded)
		if apiErr or type(decoded.data) ~= "table" then
			fail("servers API " .. (apiErr or "no data")
				.. " len=" .. #body
				.. " head=" .. LOGIC.hopBodyHead(body))
			return
		end
		local cands = LOGIC.hopCandidates(decoded.data, game.JobId, configState.TriedJobs)
		if #cands == 0 then
			configState.TriedJobs = {}
			saveConfig(true)
			fail("no candidates, tried list reset")
			return
		end
		if m.generation ~= hopGeneration or not m.on or not State.alive then
			m.hopBusy = false
			return
		end
		local guardOk, guardWhy = freshHopGuard(manual, "before-queue", force)
		if not guardOk then
			m.hopBusy = false
			setHopRefusedInfo(guardWhy, manual)
			return
		end
		local queue = queue_on_teleport or queueonteleport
		if not queue then
			fail("queue_on_teleport unavailable")
			return
		end
		local queued = false
		if readfile and isfile then
			local okFile, exists = pcall(isfile, SELF_PATH)
			if okFile and exists then
				queued = pcall(queue, "loadstring(readfile('" .. SELF_PATH .. "'))()")
			end
		end
		if not queued then
			fail("queue_on_teleport failed")
			return
		end
		local clearQueued = clearTeleportQueue
		for _, srv in ipairs(cands) do
			if not m.on or not State.alive or m.generation ~= hopGeneration then
				clearQueued()
				m.hopBusy = false
				return
			end
			local tpGuardOk, tpGuardWhy = freshHopGuard(manual, "before-teleport", force)
			if not tpGuardOk then
				clearQueued()
				m.hopBusy = false
				setHopRefusedInfo(tpGuardWhy, manual)
				return
			end
			table.insert(configState.TriedJobs, srv.id)
			while #configState.TriedJobs > 50 do table.remove(configState.TriedJobs, 1) end
			saveConfig(true)
			
			local tpService = game:GetService("TeleportService")
			local okTp = false
			local okAsync, resAsync = pcall(function()
				local opts = Instance.new("TeleportOptions")
				opts.ServerInstanceId = srv.id
				return tpService:TeleportAsync(game.PlaceId, { LocalPlayer }, opts)
			end)
			local asyncOk = okAsync
				and not (type(resAsync) == "userdata" and resAsync.Success == false)
			if asyncOk then
				okTp = true
			else
				local okLegacy = pcall(function()
					tpService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
				end)
				okTp = okLegacy
			end
			if okTp then
				
				m.hopPendingJob = srv.id
				m.hopPendingFromJob = game.JobId
				m.hopPendingAt = os.clock()
				m.hopPendingTarget = m.target
				m.allTakenSince = nil
				m.hopBusy = false
				if State.setMasteryInfo then
					State.setMasteryInfo({ SEAT = "TAKEN", STATUS = "HOP PENDING",
						DETAIL = "TELEPORT SENT" })
				end
				return
			end
			task.wait(2)
		end
		clearQueued()
		fail("all candidates exhausted")
	end)
end
local function clearHopForceArm()
	local m = State.mastery
	m.hopForceArmUntil = 0
	m.hopForceArmWhy = nil
	if State.setHopButtonText then State.setHopButtonText("NO SEAT? HOP NOW!") end
end
State.hopNow = function()
	local m = State.mastery
	if not m.on then
		clearHopForceArm()
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = "OFF", DETAIL = "TURN AUTO MASTERY ON" })
		end
		return
	end
	if m.hopBusy then
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = "HOPPING", DETAIL = "QUIETEST SERVER" })
		end
		return
	end
	local ok, why = freshHopGuard(true, "manual")
	local action = LOGIC.hopConfirm(m.hopForceArmUntil, os.clock(), ok, why)
	if action == "hop" then
		clearHopForceArm()
		masteryHop("manual HOP NOW", true)
	elseif action == "force" then
		clearHopForceArm()
		masteryHop("manual HOP NOW FORCE why=" .. tostring(why), true, true)
	elseif action == "arm" then
		m.hopForceArmUntil = os.clock() + LOGIC.HOP_FORCE_ARM_SECONDS
		m.hopForceArmWhy = why
		if State.setHopButtonText then
			State.setHopButtonText("CLICK AGAIN TO HOP")
		end
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = "CLICK AGAIN TO HOP",
				DETAIL = string.upper(tostring(why)) })
		end
	else
		clearHopForceArm()
		setHopRefusedInfo(why, true)
	end
end
State.setMastery = function(on, userAction)
	local m = State.mastery
	on = on == true
	if on == m.on and userAction then
		return
	end
	m.generation += 1
	m.on = on
	if on then
		m.pendingRestoreDiff = nil
		m.stayLatchChair = nil
		m.complete = false
		m.completeHandled = false
		m.manualMaxed = false
		m.maxedHandled = false
	end
	configState.AutoMastery = on
	if State.masteryVisual then State.masteryVisual(on, false) end
	if on then
		m.diffRefused = {}
			configState.MasterySaved = LOGIC.completeMasterySaved(configState.MasterySaved, {
			Preset = configState.Preset,
			AutoPlay = State.autoPlay,
			Difficulty = settingsDifficulty(),
		})
		saveConfig(true)
		forceFlawless()
	else
		clearHopForceArm()
		cancelHopPending("mastery-off")
		clearTeleportQueue()
		local saved = configState.MasterySaved
		if saved then
			if saved.Preset then
				configState.Preset = saved.Preset
				refreshPresetVisual()
				refreshSliders()
				if State.retarget then State.retarget("mastery-restore") end
			end
			if saved.Difficulty then
				setSettingsDifficulty(saved.Difficulty, "restore")
				local stateMod = State.modules.State
				local chair, entry = nil, nil
				if stateMod and stateMod.MyChair then chair, entry = stateMod.MyChair() end
				local myNext = stateMod and stateMod.MyNext and stateMod.MyNext() or nil
				local nextEntry = nil
				if myNext and stateMod.Current and type(stateMod.Current.Band) == "table"
					and type(stateMod.Current.Band.Next) == "table" then
					nextEntry = stateMod.Current.Band.Next[myNext]
				end
				local savedSeats = stateMod and stateMod.SavedSeats
					and stateMod.SavedSeats() or nil
				local savedChair, savedEntry = nil, nil
				if stateMod and stateMod.MySavedChair then
					savedChair, savedEntry = stateMod.MySavedChair()
				end
				local diffEntries = LOGIC.difficultyEntries(
					type(savedSeats) == "table", savedEntry, nextEntry, entry)
				if (chair or myNext or savedChair)
					and LOGIC.difficultyMismatch(saved.Difficulty, diffEntries,
						settingsDifficulty()) then
					local diff = saved.Difficulty
					local token = beginAction("SetDifficulty")
					if token then
						task.spawn(function()
							callAction("SetDifficulty", { difficulty = diff })
							finishAction(token)
						end)
					else
						m.pendingRestoreDiff = diff
					end
				end
			end
			if saved.AutoPlay ~= nil then setAutoPlay(saved.AutoPlay, false) end
		end
		configState.MasterySaved = nil
		saveConfig(true)
	end
	if State.evaluateMastery then State.evaluateMastery(on and "toggle-on" or "toggle-off") end
end
State.setMasterySelect = function(name)
	local m = State.mastery
	local prevSelect = configState.MasterySelect
	configState.MasterySelect = LOGIC.validMasterySelect(name)
	if configState.MasterySelect ~= prevSelect then
		clearHopForceArm()
		cancelHopPending("select-change")
	end
	
	m.manualMaxed = false
	m.maxedHandled = false
	m.completeHandled = false
	if not m.on then m.complete = false end
	saveConfig(true)
	if State.refreshMasterySelect then State.refreshMasterySelect() end
	if State.evaluateMastery then State.evaluateMastery("select") end
end
State.evaluateMastery = function(reason, snapshotOnly)
	local m = State.mastery
	if not m.on and m.pendingRestoreDiff and not snapshotOnly then
		local diff = m.pendingRestoreDiff
		local token = beginAction("SetDifficulty")
		if token then
			m.pendingRestoreDiff = nil
			task.spawn(function()
				callAction("SetDifficulty", { difficulty = diff })
				finishAction(token)
			end)
		end
	end
	local profile = profileNow()
	local families = familiesNow(profile)
	local stateMod = State.modules.State
	if not families or not stateMod or not State.modules.Chairs
		or not State.modules.Progression then
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = m.on and "STARTING" or "OFF",
				DETAIL = "WAITING PROFILE" })
		end
		return
	end
	local order = State.modules.Progression.FamilyOrder or LOGIC.FAMILY_ORDER
	configState.MasterySelect = LOGIC.validMasterySelect(configState.MasterySelect, order)
	local phase = stateMod.Phase and stateMod.Phase() or "Idle"
	local target, newLock, pickReason, pendingRetarget = LOGIC.resolveMasteryTarget(
		families, configState.MasteryLock, order, configState.MasterySelect,
		m.on, phase, m.target)
	m.target = target
	m.pendingRetarget = pendingRetarget == true
	m.manualMaxed = pickReason == "manual-maxed"
	
	if m.on then m.complete = pickReason == "complete" end
	if m.on and newLock ~= configState.MasteryLock then
		configState.MasteryLock = newLock
		saveConfig(true)
	end
	local rep = profile and profile.Reputation or 0
	for refusedId, clearAt in pairs(m.diffRefused) do
		if rep >= clearAt then
			m.diffRefused[refusedId] = nil
		end
	end
	local cfgMod = State.modules.Config
	local desiredDiff = LOGIC.hardestDifficulty(
		rep, cfgMod and cfgMod.Difficulties,
		State.modules.Progression and State.modules.Progression.Ranks,
		m.diffRefused)
	local xp = target and (tonumber(families[target]) or 0) or LOGIC.MAX_FAMILY_XP
	local level, into, span = LOGIC.levelFromXp(xp)
	if State.modules.Progression.Level then
		local ok, lv, intoXp, spanXp = pcall(State.modules.Progression.Level, xp)
		if ok and type(lv) == "number" and type(intoXp) == "number" and type(spanXp) == "number" and spanXp > 0 then level, into, span = lv, intoXp, spanXp end
	end
	local totalXp = 0
	for _, famXp in pairs(families) do
		if type(famXp) == "number" then totalXp += famXp end
	end
	local current = stateMod.Current
	local band = current and type(current.Band) == "table" and current.Band or {}
	local roster = type(band.Roster) == "table" and band.Roster or {}
	local nextBoard = type(band.Next) == "table" and band.Next or {}
	local myChair, myEntry = nil, nil
	if stateMod.MyChair then myChair, myEntry = stateMod.MyChair() end
	local myNext = stateMod.MyNext and stateMod.MyNext() or nil
	local nextEntry = myNext and nextBoard[myNext] or nil
	local savedSeats = stateMod.SavedSeats and stateMod.SavedSeats() or nil
	local mySavedChair, mySavedEntry = nil, nil
	if stateMod.MySavedChair then mySavedChair, mySavedEntry = stateMod.MySavedChair() end
	
	local boardRoster = type(savedSeats) == "table" and savedSeats or roster
	local boardNext = type(savedSeats) == "table" and {} or nextBoard
	local encore = stateMod.EncoreOn and stateMod.EncoreOn() == true or false
	local duet = stateMod.DuetOn and stateMod.DuetOn() == true or false
	local myState = stateMod.MyState and stateMod.MyState() or "Audience"
	local practice = myState == "Practice"
	local familyOf = function(inst)
		return State.modules.Progression.FamilyOf(inst)
	end
	local pick = target and LOGIC.chairPick(State.modules.Chairs.List or {},
		boardRoster, boardNext, LocalPlayer.UserId, target, familyOf)
		or { chair = nil, kind = "none", freeCount = 0, takenCount = 0, allTaken = false }
	local seatedFamily = nil
	local seatedChairId = myChair or mySavedChair
	if seatedChairId then
		for _, def in ipairs(State.modules.Chairs.List or {}) do
			if def.Id == seatedChairId then
				seatedFamily = familyOf(def.Default)
				break
			end
		end
	end
	
	local session = current and current.Session or nil
	local ballot = current and current.Ballot or nil
	if not State.chart then
		local title, durText = "-", ""
		if phase == "Voting" and ballot then
			title = "VOTING"
			durText = LOGIC.countdownText(stateMod.TimeLeft and stateMod.TimeLeft() or 0)
		elseif session and session.SongId then
			local song = State.modules.Songs and State.modules.Songs.ById
				and State.modules.Songs.ById[session.SongId]
			title = song and song.Title or session.SongId
			if type(session.EndTime) == "number" then
				durText = LOGIC.countdownText(session.EndTime - workspace:GetServerTimeNow())
			else
				local dur = song and songDurationFor(song) or nil
				durText = dur and LOGIC.durationText(dur) or ""
			end
		else
			local left = stateMod.TimeLeft and stateMod.TimeLeft() or 0
			durText = left > 0 and LOGIC.countdownText(left) or ""
			title = string.upper(tostring(phase))
		end
		if State.setSongRow then State.setSongRow(title, durText) end
	end
	local songLeft = nil
	if session and type(session.EndTime) == "number" then
		songLeft = session.EndTime - workspace:GetServerTimeNow()
	end
	local canJoinNow = nil
	if pick.kind == "free" and not myChair and phase == "Performing"
		and stateMod.CanJoinNow then
		local okJoin, open = stateMod.CanJoinNow(pick.chair)
		canJoinNow = okJoin == true and open == true
	end
	local decision, decisionWhy = "wait", "off"
	if m.on and target then
		decision, decisionWhy = LOGIC.reserveDecision({
			phase = phase, seatedFamily = seatedFamily, targetFamily = target,
			kind = pick.kind, stayQueued = pick.stayQueued,
			encore = encore, duet = duet, practice = practice,
			audience = myState == "Audience", queuedAny = myNext ~= nil,
			autoServerHop = configState.AutoServerHop,
			songLeft = songLeft, canJoinNow = canJoinNow,
		})
	end
	m.lastGuard = {
		masteryOn = m.on, allTaken = pick.allTaken,
		hopPending = m.hopPendingJob ~= nil,
		seatedTarget = pick.kind == "mine" or pick.kind == "mine-leaving",
		queuedTarget = pick.kind == "queued",
		seatedAny = myChair ~= nil or mySavedChair ~= nil,
		queuedAny = myNext ~= nil,
		audience = myState == "Audience",
		phase = phase, encore = encore, duet = duet, practice = practice,
		autoServerHop = configState.AutoServerHop, manual = false,
	}
	
	
	local banner = m.afkBanner
	if not banner or not banner.Parent then
		banner = nil
		local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui then banner = playerGui:FindFirstChild("AfkBanner", true) end
		m.afkBanner = banner
	end
	local bannerVisible = banner ~= nil and banner.Visible == true
	if m.hopForceArmUntil > 0 and os.clock() > m.hopForceArmUntil then
		m.hopForceArmUntil = 0
		m.hopForceArmWhy = nil
		if State.setHopButtonText then
			State.setHopButtonText("NO SEAT? HOP NOW!")
		end
	end
	
	if m.hopPendingJob and target and m.hopPendingTarget ~= target then
		cancelHopPending("target-change")
	end
	if m.hopPendingJob and not snapshotOnly then
		local pendingState = LOGIC.hopPendingState(m.hopPendingJob,
			m.hopPendingFromJob, m.hopPendingAt, os.clock(), game.JobId)
		if pendingState == "timeout" then
			local job = m.hopPendingJob
			m.hopPendingJob = nil
			m.hopPendingFromJob = nil
			m.hopPendingAt = 0
			m.hopPendingTarget = nil
			m.allTakenSince = nil
			local alreadyTried = false
			for _, triedId in ipairs(configState.TriedJobs) do
				if triedId == job then
					alreadyTried = true
					break
				end
			end
			if not alreadyTried then
				table.insert(configState.TriedJobs, job)
				while #configState.TriedJobs > 50 do
					table.remove(configState.TriedJobs, 1)
				end
			end
			saveConfig(true)
			clearTeleportQueue()
			m.hopFails += 1
			local backoff = LOGIC.backoffSeconds(m.hopFails, 5, 60)
			m.hopBackoffUntil = os.clock() + backoff
		elseif pendingState == "arrived" then
			m.hopPendingJob = nil
			m.hopPendingFromJob = nil
			m.hopPendingAt = 0
			m.hopPendingTarget = nil
			m.hopFails = 0
		end
	end
	local afkTargetChanged = m.prevAfkTarget ~= nil and target ~= nil
		and m.prevAfkTarget ~= target
	if m.on and target then
		local recovery = LOGIC.afkRecovery(m.afkRecovery, m.prevPickKind,
			pick.kind, bannerVisible, encore or duet or practice, afkTargetChanged)
		m.afkRecovery = recovery
	else
		m.afkRecovery = false
	end
	m.prevPickKind = pick.kind
	m.prevAfkTarget = (m.on and target) or nil
	if pick.kind ~= "mine-leaving" or pick.chair ~= m.stayLatchChair then
		m.stayLatchChair = nil
	end
	local seatText = "NONE"
	if pick.kind == "mine" then seatText = pick.chair .. " MINE"
	elseif pick.kind == "mine-leaving" then
		seatText = pick.chair .. (pick.stayQueued and " STAY QUEUED" or " STAY?")
	elseif pick.kind == "queued" then seatText = pick.chair .. " QUEUED"
	elseif pick.kind == "free" then seatText = pick.chair .. " FREE"
	elseif pick.allTaken then seatText = "TAKEN"
	elseif myChair then seatText = myChair .. " OTHER" end
	local status, detail = "OFF", "AUTO MASTERY OFF"
	if m.manualMaxed then
		status, detail = "MAXED", string.upper(configState.MasterySelect) .. " LV100"
	elseif m.complete and (m.on or m.completeHandled) then
		status, detail = "COMPLETE", "ALL FAMILIES LV100"
	elseif m.on and m.hopForceArmUntil > 0 and os.clock() <= m.hopForceArmUntil then
		status = "CLICK AGAIN TO HOP"
		detail = string.upper(tostring(m.hopForceArmWhy)) .. " "
			.. math.max(0, math.ceil(m.hopForceArmUntil - os.clock())) .. "S"
	elseif m.on and m.hopPendingJob then
		status = "HOP PENDING"
		detail = "TELEPORT SENT " .. math.max(0, math.ceil(
			LOGIC.HOP_PENDING_TIMEOUT - (os.clock() - m.hopPendingAt))) .. "S"
	elseif m.on and m.afkRecovery then
		status = "AFK RECOVERY"
		detail = bannerVisible and "BANNER VISIBLE" or ("RESERVE " .. string.upper(decisionWhy))
	elseif m.on then
		if m.hopBusy then status, detail = "HOPPING", "QUIETEST SERVER"
		elseif decision == "none" and pick.kind == "mine" then
			status = phase == "Performing" and "PLAYING" or "SEATED"
			detail = pick.chair .. " " .. desiredDiff:upper()
		elseif decision == "none" then status, detail = "QUEUED", pick.chair .. " NEXT"
		elseif decision == "reserve" then
			status, detail = "RESERVING", pick.chair .. " " .. decisionWhy:upper()
		elseif decision == "hop" then status, detail = "NO SEAT", "ALL TARGET TAKEN"
		elseif decisionWhy == "seat-taken-waiting" then
			status, detail = "SEAT TAKEN", "WAITING"
		elseif encore or duet then status, detail = "ENCORE", "QUIET"
		elseif practice then status, detail = "PRACTICE", "QUIET"
		else status, detail = "WAITING", string.upper(decisionWhy) end
	end
	if m.on and m.pendingRetarget then
		detail = "TARGET NEXT WINDOW " .. desiredDiff:upper()
	elseif m.on and not detail:find(desiredDiff:upper(), 1, true) then
		detail = detail .. " " .. desiredDiff:upper()
	end
	if State.setMasteryInfo then
		State.setMasteryInfo({
			TARGET = LOGIC.masterySelectLabel(configState.MasterySelect, target),
			LEVEL = level .. "/100",
			NEXT = math.floor(into) .. "/" .. math.floor(span) .. " XP",
			SEAT = seatText,
			TOTAL = totalXp .. " XP",
			STATUS = status,
			DETAIL = detail,
			BAR = span > 0 and (into / span) or 0,
		})
	end
	if snapshotOnly then return end
	if m.on and ((m.complete and not m.completeHandled)
		or (m.manualMaxed and not m.maxedHandled)) then
		if m.manualMaxed then m.maxedHandled = true else m.completeHandled = true end
		m.allTakenSince = nil
		State.setMastery(false, false)
		return
	end
	if not m.on or m.complete or m.manualMaxed then
		m.allTakenSince = nil
		return
	end
	
	if configState.MasterySaved and not configState.MasterySaved.Difficulty then
		configState.MasterySaved = LOGIC.completeMasterySaved(configState.MasterySaved, {
			Preset = configState.Preset, AutoPlay = State.autoPlay,
			Difficulty = LOGIC.firstDifficulty(LOGIC.difficultyEntries(
			type(savedSeats) == "table", mySavedEntry, nextEntry, myEntry))
			or settingsDifficulty(),
		})
		saveConfig(true)
	end
	forceFlawless()
	ensureDifficulty(desiredDiff, LOGIC.difficultyEntries(
		type(savedSeats) == "table", mySavedEntry, nextEntry, myEntry), phase,
		myChair ~= nil or myNext ~= nil or mySavedChair ~= nil,
		encore or duet)
	if phase == "Voting" and ballot and not encore and not duet and not practice then
		local intended = pick.chair or myChair
			or (State.modules.Progression.FamilyChair
				and State.modules.Progression.FamilyChair[target])
		doVote(ballot, intended, desiredDiff, profile)
	end
	if decision == "reserve" and pick.chair then
		m.allTakenSince = nil
		doReserve(pick.chair, desiredDiff, decisionWhy)
	elseif decision == "hop" then
		if m.hopPendingJob then
			m.allTakenSince = nil
		elseif not m.allTakenSince then
			m.allTakenSince = os.clock()
		elseif os.clock() - m.allTakenSince >= 3 then
			local ok = LOGIC.hopGuard(m.lastGuard)
			if ok then
				m.allTakenSince = nil
				masteryHop("auto all-target-taken", false)
			else
				m.allTakenSince = os.clock()
			end
		end
	else
		m.allTakenSince = nil
	end
end

task.spawn(loadModules)
table.insert(State.connections, RunService.Heartbeat:Connect(function(dt)
	if not State.alive then return end
	pcall(scheduler, dt)
end))
task.spawn(function()
	while State.alive do
		task.wait(0.5)
		if State.alive and State.evaluateMastery then
			local ok = pcall(State.evaluateMastery, "tick")
			if not ok then  end
		end
	end
end)
if configState.AutoMastery then
	State.setMastery(true, false)
elseif configState.AutoPlay then
	setAutoPlay(true, false)
end

return LOGIC
]=====]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local LocalPlayer = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_JAZZ_V1 and genv.SAKIZU_JAZZ_V1.cleanup then
	pcall(genv.SAKIZU_JAZZ_V1.cleanup)
end

local DEFAULT_LANE_KEYS = { Enum.KeyCode.D, Enum.KeyCode.F, Enum.KeyCode.J, Enum.KeyCode.K }

local State = {
	alive = true,
	autoPlay = false,
	connections = {},
	chart = nil,
	sheetRef = nil,
	windows = {},
	startTime = nil,
	endTime = nil,
	songId = nil,
	chair = nil,
	difficulty = nil,
	kind = nil,
	releases = {},
	laneDown = {},
	laneToken = {},
	tokenSeq = 0,
	frameEma = 1 / 60,
	drift = 0,
	laneKeys = nil,
	capturedInputs = {},
	callRoute = {},
	route = "none",
	modules = { Config=nil, Songs=nil, Charts=nil, Arranger=nil, SoloCast=nil, Progression=nil, Chairs=nil, Input=nil, Gameplay=nil, State=nil, Clock=nil, Settings=nil, Actions=nil },
	retarget = nil, evaluateMastery = nil, setMastery = nil, setMasterySelect = nil,
	refreshMasterySelect = nil, hopNow = nil, fallbackCache = nil, vimDown = {},
	modulesReady = false,
	profile = nil,
	songTitle = nil,
	songLength = nil,
	endedLatch = nil,
	runKey = nil,
	mastery = { on = false, target = nil, complete = false,
		completeHandled = false, manualMaxed = false, maxedHandled = false,
		pendingRetarget = false, generation = 0, actionSeq = 0, actionKind = nil,
		actionBusy = false, backoffUntil = 0, reserveFails = 0, lastReserveKey = nil,
		votedBallot = nil, voteFails = 0, lastVoteAt = 0,
		diffFails = 0, diffRefused = {}, 		lastDiffAt = 0, hopBusy = false, hopBackoffUntil = 0, hopFails = 0,
		afkRecovery = false, afkBanner = nil,
		prevPickKind = nil, prevAfkTarget = nil,
		hopPendingJob = nil, hopPendingFromJob = nil, hopPendingAt = 0,
		hopPendingTarget = nil, hopForceArmUntil = 0, hopForceArmWhy = nil,
		songDurCache = {},
		},
	cleanup = nil,
	setSongRow = nil,
	setSongDuration = nil,
}
genv.SAKIZU_JAZZ_V1 = State

task.spawn(function()
	if not writefile or type(SELF_Q) ~= "string" then
		return
	end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full = SELF_Q:gsub("__QUINE_LITERAL__", function() return lb .. SELF_Q .. rb end, 1)
	pcall(function()
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then pcall(makefolder, "SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/Jazz") then pcall(makefolder, "SAKIZU/Jazz") end
		end
		writefile(SELF_PATH, full)
	end)
end)

local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade

local configState = {
	AutoPlay = false,
	Preset = "FLAWLESS",
	Custom = { Great = 8, Good = 2, Miss = 0, Jitter = 12, Offset = 0 },
	Target = { Min = 88, Max = 92 },
	Subtab = "MAIN",
	AutoMastery = false,
	AutoServerHop = false,
	MasteryLock = nil,
	MasterySelect = "AUTO",
	TriedJobs = {},
	MasterySaved = nil,
}
local configPath = "SAKIZU/Config/" .. tostring(game.PlaceId) .. "/configs.json"
local lastSavedConfig = nil
local configLoadFailed = false
local function saveConfig(force)
	if not writefile or (configLoadFailed and not force) then return end
	local ok, encoded = pcall(function() return HttpService:JSONEncode(configState) end)
	if not ok or encoded == lastSavedConfig then return end
	pcall(function()
		if makefolder and isfolder then
			if not isfolder("SAKIZU") then makefolder("SAKIZU") end
			if not isfolder("SAKIZU/Config") then makefolder("SAKIZU/Config") end
			local folder = configPath:match("^(.*)/[^/]+$")
			if folder and not isfolder(folder) then makefolder(folder) end
		end
		writefile(configPath, encoded)
		lastSavedConfig = encoded
	end)
end
local configExists = false
if not isfile or not readfile then configLoadFailed = true end
if isfile then
	local okFile, resultFile = pcall(isfile, configPath)
	configExists = okFile and resultFile == true
end
if configExists and readfile then
	local ok, decoded = pcall(function()
		local raw = readfile(configPath)
		if type(raw) ~= "string" or #raw > 65536 then return nil end
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then
		configLoadFailed = true
	elseif type(decoded) == "table" then
		if type(decoded.AutoPlay) == "boolean" then configState.AutoPlay = decoded.AutoPlay end
		if decoded.Preset == "FLAWLESS" or decoded.Preset == "HUMANIZE"
			or decoded.Preset == "CUSTOM" or decoded.Preset == "SCORE" then
			configState.Preset = decoded.Preset
		end
		if type(decoded.Custom) == "table" then
			for key, limit in pairs({ Great = 30, Good = 30, Miss = 15, Jitter = 30 }) do
				if type(decoded.Custom[key]) == "number" then
					configState.Custom[key] = math.clamp(math.floor(decoded.Custom[key] + 0.5), 0, limit)
				end
			end
			if type(decoded.Custom.Offset) == "number" then
				configState.Custom.Offset = math.clamp(math.floor(decoded.Custom.Offset + 0.5), -30, 30)
			end
		end
		if type(decoded.Target) == "table" then
			if type(decoded.Target.Min) == "number" then
				configState.Target.Min = math.clamp(math.floor(decoded.Target.Min + 0.5), 50, 100)
			end
			if type(decoded.Target.Max) == "number" then
				configState.Target.Max = math.clamp(math.floor(decoded.Target.Max + 0.5), 50, 100)
			end
		end
		if decoded.Subtab == "MAIN" or decoded.Subtab == "MASTERY" then
			configState.Subtab = decoded.Subtab
		end
		if type(decoded.AutoMastery) == "boolean" then
			configState.AutoMastery = decoded.AutoMastery
		end
		if type(decoded.AutoServerHop) == "boolean" then
			configState.AutoServerHop = decoded.AutoServerHop
		end
		if type(decoded.MasteryLock) == "string" then
			for _, fam in ipairs(LOGIC.FAMILY_ORDER) do
				if decoded.MasteryLock == fam then configState.MasteryLock = fam end
			end
		end
		configState.MasterySelect = LOGIC.validMasterySelect(decoded.MasterySelect)
		if type(decoded.TriedJobs) == "table" then
			for _, jobId in ipairs(decoded.TriedJobs) do
				if type(jobId) == "string" and #jobId <= 64 and #configState.TriedJobs < 50
					and not table.find(configState.TriedJobs, jobId) then
					table.insert(configState.TriedJobs, jobId)
				end
			end
		end
		if type(decoded.MasterySaved) == "table" then
			local saved = {}
			if decoded.MasterySaved.Preset == "FLAWLESS" or decoded.MasterySaved.Preset == "HUMANIZE"
				or decoded.MasterySaved.Preset == "CUSTOM" or decoded.MasterySaved.Preset == "SCORE" then
				saved.Preset = decoded.MasterySaved.Preset
			end
			if type(decoded.MasterySaved.AutoPlay) == "boolean" then
				saved.AutoPlay = decoded.MasterySaved.AutoPlay
			end
			local diffs = { Beginner = true, Easy = true, Hard = true, Virtuoso = true, Legend = true }
			if diffs[decoded.MasterySaved.Difficulty] then
				saved.Difficulty = decoded.MasterySaved.Difficulty
			end
			if saved.Preset or saved.AutoPlay ~= nil or saved.Difficulty then
				configState.MasterySaved = saved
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
		if State.alive then saveConfig() end
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "SAKIZU_JAZZ"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local parentOk = false
pcall(function()
	local hosts = {}
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui then table.insert(hosts, hui) end
	end
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	if playerGui and playerGui ~= hosts[1] then table.insert(hosts, playerGui) end
	for _, host in ipairs(hosts) do
		local old = host:FindFirstChild("SAKIZU_JAZZ")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_JAZZ")
		end
	end
	for _, host in ipairs(hosts) do
		local ok = pcall(function() gui.Parent = host end)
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
		
		setFrac(rel)
		onRel(rel)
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
		render()
		onChange(lo, hi)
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
local ROOT_H = 308
local MASTERY_H = LOGIC.MASTERY_DROPDOWN.RootH
local SCORE_H = 204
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

local mainPage = UI.frame(root, 0, 60, ROOT_W, 216, { BackgroundTransparency = 1 })
local masteryPage = UI.frame(root, 0, 60, ROOT_W, LOGIC.MASTERY_DROPDOWN.PageH, { BackgroundTransparency = 1, Visible = false })
local subtabBtns = {}
local setPage = nil
local dropdownOpen = false
local setDropdown = nil
local masteryDropdownOpen = false
local setMasteryDropdown = nil
subtabBtns.MAIN = UI.button(root, 10, 34, 99, 22, { Text = "MAIN", BackgroundColor3 = WHITE, TextColor3 = DARK })
subtabBtns.MASTERY = UI.button(root, 115, 34, 99, 22, { Text = "MASTERY" })
for name, btn in pairs(subtabBtns) do
	btn.Activated:Connect(function() if setPage then setPage(name, true) end end)
end

local vim = nil
pcall(function() vim = game:GetService("VirtualInputManager") end)
local contextActionService = game:GetService("ContextActionService")

local function refreshLaneKeys()
	local keys = nil
	local settings = State.modules.Settings
	local current = nil
	if settings and type(settings.Get) == "function" then
		local ok, result = pcall(settings.Get)
		if ok and type(result) == "table" then current = result end
	end
	local lanes = current and type(current.Keys) == "table" and current.Keys.Lanes
	if type(lanes) == "table" then
		keys = {}
		for i = 1, 4 do
			local name = lanes[i]
			if type(name) ~= "string" and name ~= nil then
				keys[i] = name
			else
				local ok, code = pcall(function() return Enum.KeyCode[name] end)
				keys[i] = (ok and code) or DEFAULT_LANE_KEYS[i]
			end
		end
	end
	keys = keys or { DEFAULT_LANE_KEYS[1], DEFAULT_LANE_KEYS[2], DEFAULT_LANE_KEYS[3], DEFAULT_LANE_KEYS[4] }
	if State.laneKeys and table.concat({ tostring(State.laneKeys[1]), tostring(State.laneKeys[2]), tostring(State.laneKeys[3]), tostring(State.laneKeys[4]) }, ",") ~= table.concat({ tostring(keys[1]), tostring(keys[2]), tostring(keys[3]), tostring(keys[4]) }, ",") then
		State.capturedInputs = {}
		State.callRoute = {}
		State.route = "none"
	end
	State.laneKeys = keys
end
State.laneKeys = { DEFAULT_LANE_KEYS[1], DEFAULT_LANE_KEYS[2], DEFAULT_LANE_KEYS[3], DEFAULT_LANE_KEYS[4] }

table.insert(State.connections, UserInputService.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	for lane = 1, 4 do
		if State.laneKeys and input.KeyCode == State.laneKeys[lane] then
			if State.capturedInputs[lane] ~= input then
				State.capturedInputs[lane] = input
			end
		end
	end
end))

local function inputIsDown(lane)
	local inputMod = State.modules.Input
	if inputMod and type(inputMod.IsDown) == "function" then
		local ok, down = pcall(inputMod.IsDown, "Rhythm", lane)
		if ok then return down == true end
	end
	return nil
end

local function pressLane(lane, stamp)
	local inputMod = State.modules.Input
	if inputIsDown(lane) and inputMod and type(inputMod.AutoRelease) == "function" then
		pcall(inputMod.AutoRelease, "Rhythm", lane, stamp)
	end
	local pressed = false
	if inputMod and type(inputMod.AutoPress) == "function" and State.route ~= "callfn" and State.route ~= "vim" then
		local ok = pcall(inputMod.AutoPress, "Rhythm", lane, stamp)
		if ok then
			if State.route ~= "autopress" then
				State.route = "autopress"
			end
			pressed = true
		else
			State.route = "callfn"
		end
	end
	if not pressed then
		local captured = State.capturedInputs[lane]
		if captured and State.callRoute[lane] ~= false then
			local ok, result = pcall(function()
				return contextActionService:CallFunction("JBS_Lanes", Enum.UserInputState.Begin, captured)
			end)
			if ok and result == Enum.ContextActionResult.Sink then
				if State.route ~= "callfn" then
					State.route = "callfn"
				end
				pressed = true
			else
				State.callRoute[lane] = false
				State.capturedInputs[lane] = nil
			end
		end
	end
	if not pressed then
		if not vim then
			return false
		end
		local key = State.laneKeys[lane]
		local ok = pcall(function() vim:SendKeyEvent(true, key, false, game) end)
		if ok then
			if State.route ~= "vim" then
				State.route = "vim"
			end
			State.vimDown = State.vimDown or {}
			State.vimDown[lane] = true
			pressed = true
		end
	end
	if pressed then
		local down = inputIsDown(lane)
		if down == false then
			return false
		end
	end
	return pressed
end

local function releaseLane(lane, stamp)
	local released = false
	
	local inputMod = State.modules.Input
	if inputMod and type(inputMod.AutoRelease) == "function" then
		local ok = pcall(inputMod.AutoRelease, "Rhythm", lane, stamp)
		if ok then
			released = true
		end
	end
	if State.vimDown and State.vimDown[lane] and vim then
		local key = State.laneKeys[lane]
		local ok = pcall(function() vim:SendKeyEvent(false, key, false, game) end)
		State.vimDown[lane] = nil
		released = released or ok
	end
	if not released then
		local captured = State.capturedInputs[lane]
		if captured and State.callRoute[lane] ~= false then
			local ok, result = pcall(function()
				return contextActionService:CallFunction("JBS_Lanes", Enum.UserInputState.End, captured)
			end)
			if ok and result == Enum.ContextActionResult.Sink then return true end
			State.callRoute[lane] = false
		end
		if vim then
			local key = State.laneKeys[lane]
			local ok = pcall(function() vim:SendKeyEvent(false, key, false, game) end)
			if State.vimDown then State.vimDown[lane] = nil end
			return ok
		end
	end
	return released
end

local function releaseAll(stamp)
	
	for lane = 1, 4 do
		releaseLane(lane, stamp)
		State.laneDown[lane] = nil
		State.laneToken[lane] = nil
	end
	State.releases = {}
end

local autoPlayVisual = nil
local function setAutoPlay(on, userAction)
	if userAction and State.mastery.on and on ~= true then
		if autoPlayVisual then autoPlayVisual(true, false) end
		return
	end
	State.autoPlay = on == true
	configState.AutoPlay = State.autoPlay
	if userAction then saveConfig(true) end
	if autoPlayVisual then autoPlayVisual(State.autoPlay, false) end
	releaseAll()
	if State.autoPlay then
		refreshLaneKeys()
		if State.retarget then State.retarget("toggle-on") end
	end
end
autoPlayVisual = UI.toggle(mainPage, "AUTO PLAY", 6, configState.AutoPlay,
	{ onSet = function(v) setAutoPlay(v, true) end })

local refreshSlidersHook = nil
local rangeRow = nil
local presetRow = UI.button(mainPage, 10, 38, 260, 28, {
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
local PRESET_NAMES = { "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" }
setDropdown = function(open)
	dropdownOpen = open == true
	presetArrow.Text = dropdownOpen and "^" or "v"
	if configState.Subtab == "MAIN" then
		root.Size = UDim2.fromOffset(ROOT_W,
			(configState.Preset == "SCORE" and not dropdownOpen) and SCORE_H or ROOT_H)
	end
	fitScale()
	for _, option in ipairs(presetOptions) do option.Visible = dropdownOpen end
	if presetShadow then presetShadow.Visible = dropdownOpen end
	if not dropdownOpen and refreshSlidersHook then refreshSlidersHook() end
end
presetShadow = UI.frame(mainPage, 14, 72, nil, 120, {
	Size = UDim2.new(1, -20, 0, 120), BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Visible = false, ZIndex = 19 })
local function refreshPresetVisual()
	presetValue.Text = configState.Preset
	for j, other in ipairs(presetOptions) do
		local selected = PRESET_NAMES[j] == configState.Preset
		other.BackgroundColor3 = selected and ROWHL or HEAD
		presetMarkers[j].Visible = selected
		other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
	end
end
for i, name in ipairs(PRESET_NAMES) do
	local option = UI.button(mainPage, 10, 38 + i * 30, 260, 28, {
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
		if configState.Preset ~= name then option.BackgroundColor3 = ROWHL end
	end)
	option.MouseLeave:Connect(function()
		option.BackgroundColor3 = configState.Preset == name and ROWHL or HEAD
	end)
	option.Activated:Connect(function()
		if State.mastery.on then
			refreshPresetVisual()
			setDropdown(false)
			return
		end
		configState.Preset = name
		refreshPresetVisual()
		setDropdown(false)
		if refreshSlidersHook then refreshSlidersHook() end
		saveConfig(true)
		if State.retarget then State.retarget("preset") end
	end)
	table.insert(presetOptions, option)
	table.insert(presetMarkers, marker)
end
presetRow.Activated:Connect(function() setDropdown(not dropdownOpen) end)
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if not dropdownOpen or not root.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 8 or relX > 216 or relY < 96 or relY > 250 then setDropdown(false) end
end))

local settingSliders = {}
local function currentParams()
	if configState.Preset == "CUSTOM" or configState.Preset == "SCORE" then
		return configState.Custom
	end
	return LOGIC.PRESETS[configState.Preset]
end
local function refreshSliders()
	local params = currentParams()
	local isTarget = configState.Preset == "SCORE"
	if configState.Subtab == "MAIN" then
		root.Size = UDim2.fromOffset(ROOT_W, (isTarget and not dropdownOpen) and SCORE_H or ROOT_H)
	end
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
local retargetDebounce = 0
local function queueRetarget(reason)
	retargetDebounce = os.clock()
	local stamp = retargetDebounce
	task.delay(0.25, function()
		if State.alive and retargetDebounce == stamp and State.retarget then
			State.retarget(reason)
		end
	end)
end
local function makeSetting(label, y, key, minValue, maxValue, format)
	local labelLabel = UI.label(mainPage, label, 10, y, 44, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	local valueLabel = UI.label(mainPage, "", 0, y, 44, 24, {
		Position = UDim2.new(1, -54, 0, y), Size = UDim2.fromOffset(44, 24),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
	local entry = { key = key, min = minValue, max = maxValue, format = format,
		labelLabel = labelLabel, valueLabel = valueLabel }
	local params = currentParams()
	local slider = UI.slider(mainPage, 54, y, 112, (params[key] - minValue) / (maxValue - minValue),
		{ scale = function() return rootScale.Scale end }, function(rel)
			if dropdownOpen or State.mastery.on or configState.Preset == "SCORE" then
				refreshSliders()
				return
			end
			local value = math.floor(entry.min + rel * (entry.max - entry.min) + 0.5)
			if configState.Preset ~= "CUSTOM" then
				local base = LOGIC.PRESETS[configState.Preset]
				configState.Custom = { Great = base.Great, Good = base.Good, Miss = base.Miss, Jitter = base.Jitter, Offset = base.Offset }
				configState.Preset = "CUSTOM"
				refreshPresetVisual()
				refreshSliders()
			end
			configState.Custom[entry.key] = value
			valueLabel.Text = format(value)
			saveConfig(true)
			queueRetarget("slider")
		end)
	entry.slider = slider
	table.insert(settingSliders, entry)
end
makeSetting("GREAT", 76, "Great", 0, 30, function(v) return v .. "%" end)
makeSetting("GOOD", 104, "Good", 0, 30, function(v) return v .. "%" end)
makeSetting("MISS", 132, "Miss", 0, 15, function(v) return v .. "%" end)
makeSetting("JITTER", 160, "Jitter", 0, 30, function(v) return v .. "ms" end)
makeSetting("OFFSET", 188, "Offset", -30, 30, function(v) return (v > 0 and "+" or "") .. v .. "ms" end)
local rangeLabel = UI.label(mainPage, "RANGE", 10, 76, 44, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, Visible = false })
local rangeValue = UI.label(mainPage, "", 0, 76, 44, 24, {
	Position = UDim2.new(1, -54, 0, 76), Size = UDim2.fromOffset(44, 24),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, Visible = false })
local rangeSlider = UI.rangeSlider(mainPage, 54, 76, 112,
	(configState.Target.Min - 50) / 50, (configState.Target.Max - 50) / 50,
	{ scale = function() return rootScale.Scale end }, function(lo, hi)
		if dropdownOpen or State.mastery.on then
			refreshSliders()
			return
		end
		configState.Target.Min = math.floor(50 + lo * 50 + 0.5)
		configState.Target.Max = math.floor(50 + hi * 50 + 0.5)
		rangeValue.Text = configState.Target.Min .. "-" .. configState.Target.Max .. "%"
		saveConfig(true)
		queueRetarget("range")
	end)
rangeSlider.track.Visible = false
rangeRow = { label = rangeLabel, value = rangeValue, slider = rangeSlider }
refreshSliders()
refreshSlidersHook = refreshSliders

local masteryVisual = UI.toggle(masteryPage, "AUTO MASTERY", 6, configState.AutoMastery,
	{ onSet = function(v)
		if State.setMastery then
			State.setMastery(v == true, true)
		else
			configState.AutoMastery = v == true
			saveConfig(true)
		end
	end })
State.masteryVisual = masteryVisual
UI.toggle(masteryPage, "AUTO SERVER HOP",
	LOGIC.MASTERY_DROPDOWN.HopToggleY, configState.AutoServerHop,
	{ onSet = function(v)
		configState.AutoServerHop = v == true
		saveConfig(true)
		if State.evaluateMastery then
			pcall(State.evaluateMastery, "auto-hop-toggle")
		end
	end })
UI.frame(masteryPage, 10, 62, 204, 1, { BackgroundColor3 = LINE })
local masteryRows = {}
local function masteryRow(name, y)
	UI.label(masteryPage, name, 10, y, 70, 18, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	masteryRows[name] = UI.label(masteryPage, "-", 80, y, 134, 18, {
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
end
local masterySelectBtn = UI.button(masteryPage,
	LOGIC.MASTERY_DROPDOWN.X, LOGIC.MASTERY_DROPDOWN.Y,
	LOGIC.MASTERY_DROPDOWN.W, LOGIC.MASTERY_DROPDOWN.H, {
	BackgroundColor3 = HEAD, BorderSizePixel = 0, Active = true, ZIndex = 15 })
UI.new("UIStroke", masterySelectBtn, { Color = LINE, Thickness = 1 })
UI.label(masterySelectBtn, "TARGET",
	LOGIC.MASTERY_DROPDOWN.LabelX, 0, LOGIC.MASTERY_DROPDOWN.LabelW, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, ZIndex = 16 })
local masterySelectLabel = UI.label(masterySelectBtn, "AUTO",
	LOGIC.MASTERY_DROPDOWN.ValueX, 0, LOGIC.MASTERY_DROPDOWN.ValueW, 24, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, ZIndex = 16 })
local masterySelectArrow = UI.label(masterySelectBtn, "v",
	LOGIC.MASTERY_DROPDOWN.ArrowX, 0, LOGIC.MASTERY_DROPDOWN.ArrowW, 24, {
	TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GREY, ZIndex = 16 })
masterySelectBtn.MouseEnter:Connect(function()
	masterySelectBtn.BackgroundColor3 = ROWHL
	masterySelectArrow.TextColor3 = WHITE
end)
masterySelectBtn.MouseLeave:Connect(function()
	masterySelectBtn.BackgroundColor3 = HEAD
	masterySelectArrow.TextColor3 = GREY
end)
masteryRow("LEVEL", 94)
masteryRow("NEXT", 112)
masteryRow("SEAT", 130)
masteryRow("TOTAL", 148)
local masteryBarBg = UI.frame(masteryPage, 10, 168, 204, 4, { BackgroundColor3 = ROWHL })
local masteryBarFill = UI.frame(masteryBarBg, 0, 0, 0, 4, { BackgroundColor3 = WHITE })
UI.label(masteryPage, "SONG", 10, 176, 70, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local songClip = UI.frame(masteryPage, 80, 176, 134, 18, {
	BackgroundTransparency = 1, ClipsDescendants = true })
local songTitleLabel = UI.label(songClip, "-", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE })
local songTitleLabel2 = UI.label(songClip, "", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, Visible = false })
local songDurLabel = UI.label(masteryPage, "", 80, 176, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
local songRow = { title = "-", dur = "", titleW = 0, clipW = 134, startClock = os.clock(), lastOffset = nil }
local function measureSongText(text)
	local ok, size = pcall(function()
		return TextService:GetTextSize(text, 12, PX, Vector2.new(10000, 18))
	end)
	if ok and size then return math.ceil(size.X) end
	return #text * 7
end
local function layoutSongRow()
	local durW = songRow.dur ~= "" and measureSongText(songRow.dur) or 0
	songRow.clipW = math.max(20, 134 - (durW > 0 and durW + 8 or 0))
	songClip.Size = UDim2.fromOffset(songRow.clipW, 18)
	songDurLabel.Text = songRow.dur
	songRow.titleW = measureSongText(songRow.title)
	local w = math.max(songRow.titleW, songRow.clipW)
	songTitleLabel.Text = songRow.title
	songTitleLabel.Size = UDim2.fromOffset(w, 18)
	songTitleLabel2.Text = songRow.title
	songTitleLabel2.Size = UDim2.fromOffset(w, 18)
	songTitleLabel2.Visible = songRow.titleW > songRow.clipW
	songRow.lastOffset = nil
end
function State.setSongRow(title, dur)
	title = tostring(title or "-")
	if title == "" then title = "-" end
	if songRow.title ~= title then songRow.startClock = os.clock() end
	songRow.title, songRow.dur = title, tostring(dur or "")
	layoutSongRow()
end
function State.setSongDuration(dur)
	dur = tostring(dur or "")
	if songRow.dur == dur then return end
	songRow.dur = dur
	layoutSongRow()
end
layoutSongRow()
local songMarqueeAcc = 0
table.insert(State.connections, RunService.RenderStepped:Connect(function(dt)
	if not State.alive or not masteryPage.Visible or not root.Visible then return end
	if songRow.titleW <= songRow.clipW then
		if songRow.lastOffset ~= 0 then
			songRow.lastOffset = 0
			songTitleLabel.Position = UDim2.fromOffset(0, 0)
			songTitleLabel2.Visible = false
		end
		return
	end
	songMarqueeAcc += dt
	if songMarqueeAcc < 1 / 30 then return end
	songMarqueeAcc = 0
	local offset = LOGIC.marqueeOffset(os.clock() - songRow.startClock, songRow.titleW, songRow.clipW)
	if songRow.lastOffset and math.abs(offset - songRow.lastOffset) < 0.01 then return end
	songRow.lastOffset = offset
	songTitleLabel.Position = UDim2.fromOffset(-offset, 0)
	songTitleLabel2.Visible = true
	songTitleLabel2.Position = UDim2.fromOffset(-offset + songRow.titleW + LOGIC.MARQUEE_GAP, 0)
end))
masteryRow("STATUS", 194)
local masteryDetail = UI.label(masteryPage, "AUTO MASTERY OFF", 10, 212, 204, 14, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, TextSize = 10 })
local hopBtn = UI.button(masteryPage, 10, LOGIC.MASTERY_DROPDOWN.HopY, 204, 28, {
	Size = UDim2.new(1, -20, 0, 28), Text = "NO SEAT? HOP NOW!", BackgroundColor3 = HEAD, BorderSizePixel = 0 })
UI.new("UIStroke", hopBtn, { Color = LINE, Thickness = 1 })
State.setHopButtonText = function(text) hopBtn.Text = text end
hopBtn.Activated:Connect(function()
	if State.hopNow then State.hopNow() end
end)
local function fitLabelText(text, maxW, textSize)
	text = tostring(text or "")
	local function width(t)
		local ok, size = pcall(function()
			return TextService:GetTextSize(t, textSize or 12, PX, Vector2.new(10000, 18))
		end)
		if ok and size then return size.X end
		return #t * 7
	end
	if width(text) <= maxW then return text end
	local lo, hi = 0, #text
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if width(LOGIC.fitText(text, mid)) <= maxW then lo = mid else hi = mid - 1 end
	end
	return LOGIC.fitText(text, math.max(1, lo))
end
local function setMasteryInfo(fields)
	for k, v in pairs(fields) do
		if k == "DETAIL" then
			masteryDetail.Text = fitLabelText(v, 204, 10)
		elseif k == "BAR" then
			masteryBarFill.Size = UDim2.fromOffset(math.floor(204 * math.clamp(tonumber(v) or 0, 0, 1) + 0.5), 4)
		elseif k == "TARGET" then
			if State.refreshMasterySelect then State.refreshMasterySelect() end
		elseif masteryRows[k] then
			masteryRows[k].Text = fitLabelText(v, 134, 12)
		end
	end
end
State.setMasteryInfo = setMasteryInfo

local masterySelectOptions = {}
local masterySelectLefts = {}
local masterySelectRights = {}
local masterySelectList = UI.new("ScrollingFrame", masteryPage, {
	Position = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.X, LOGIC.MASTERY_DROPDOWN.ListY),
	Size = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.W, LOGIC.MASTERY_DROPDOWN.ListH),
	CanvasSize = UDim2.fromOffset(0, 264), ScrollBarThickness = 4,
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Active = true, Visible = false, ZIndex = 30 })
local function refreshMasterySelect()
	masterySelectLabel.Text = fitLabelText(
		LOGIC.masterySelectLabel(configState.MasterySelect, State.mastery.target), 118, 12)
	local profile = State.profile
		or (State.modules.State and State.modules.State.Profile)
	local families = profile and type(profile.Mastery) == "table"
		and type(profile.Mastery.Families) == "table"
		and profile.Mastery.Families or nil
	local levelOf = State.modules.Progression and State.modules.Progression.Level
	for j, option in ipairs(masterySelectOptions) do
		local name = LOGIC.masterySelectOptions()[j]
		local left, right, selected = LOGIC.masteryOptionRow(name,
			configState.MasterySelect, State.mastery.target, families, levelOf)
		option.BackgroundColor3 = selected and WHITE or HEAD
		masterySelectLefts[j].Text = left
		masterySelectLefts[j].TextColor3 = selected and DARK or WHITE
		masterySelectRights[j].Text = right
		masterySelectRights[j].TextColor3 = selected and DARK or GREY
	end
end
State.refreshMasterySelect = refreshMasterySelect
setMasteryDropdown = function(open)
	masteryDropdownOpen = open == true
	masterySelectList.Visible = masteryDropdownOpen
	masterySelectArrow.Text = masteryDropdownOpen and "^" or "v"
	if masteryDropdownOpen then refreshMasterySelect() end
end
for i, name in ipairs(LOGIC.masterySelectOptions()) do
	local option = UI.button(masterySelectList, 0, (i - 1) * LOGIC.MASTERY_DROPDOWN.OptionH, LOGIC.MASTERY_DROPDOWN.OptionW, LOGIC.MASTERY_DROPDOWN.OptionH, {
		BackgroundColor3 = HEAD, BorderSizePixel = 0, ZIndex = 31, Active = true })
	local leftLabel = UI.label(option, name, 10, 0, 130, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, ZIndex = 32 })
	local rightLabel = UI.label(option, "", 140, 0, 48, 24, {
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, ZIndex = 32 })
	option.MouseEnter:Connect(function()
		if configState.MasterySelect ~= name then option.BackgroundColor3 = ROWHL end
	end)
	option.MouseLeave:Connect(function()
		option.BackgroundColor3 = configState.MasterySelect == name and WHITE or HEAD
	end)
	option.Activated:Connect(function()
		configState.MasterySelect = name
		saveConfig(true)
		refreshMasterySelect()
		setMasteryDropdown(false)
		if State.setMasterySelect then State.setMasterySelect(name) end
	end)
	table.insert(masterySelectOptions, option)
	table.insert(masterySelectLefts, leftLabel)
	table.insert(masterySelectRights, rightLabel)
end
refreshMasterySelect()
masterySelectBtn.Activated:Connect(function()
	setMasteryDropdown(not masteryDropdownOpen)
end)
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if not masteryDropdownOpen or not root.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	local inBtn = relX >= 10 and relX <= 214 and relY >= 128 and relY <= 152
	local inList = relX >= 10 and relX <= 214 and relY >= 154 and relY <= 282
	if not inBtn and not inList then setMasteryDropdown(false) end
end))

setPage = function(page, userAction)
	if page ~= "MAIN" and page ~= "MASTERY" then page = "MAIN" end
	configState.Subtab = page
	mainPage.Visible = page == "MAIN"
	masteryPage.Visible = page == "MASTERY"
	subtabBtns.MAIN.BackgroundColor3 = page == "MASTERY" and DARK or WHITE
	subtabBtns.MAIN.TextColor3 = page == "MASTERY" and WHITE or DARK
	subtabBtns.MASTERY.BackgroundColor3 = page == "MASTERY" and WHITE or DARK
	subtabBtns.MASTERY.TextColor3 = page == "MASTERY" and DARK or WHITE
	if masteryDropdownOpen and setMasteryDropdown then setMasteryDropdown(false) end
	if page == "MASTERY" then
		if dropdownOpen and setDropdown then setDropdown(false) end
		root.Size = UDim2.fromOffset(ROOT_W, MASTERY_H)
	else
		root.Size = UDim2.fromOffset(ROOT_W,
			(configState.Preset == "SCORE" and not dropdownOpen) and SCORE_H or ROOT_H)
	end
	fitScale()
	if userAction then
		saveConfig(true)
	end
end
setPage(configState.Subtab, false)

function State.cleanup()
	if not State.alive then return end
	State.alive = false
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
	saveConfig()
	releaseAll()
	for _, c in ipairs(State.connections) do pcall(function() c:Disconnect() end) end
	if gui then pcall(function() gui:Destroy() end) end
	if genv.SAKIZU_JAZZ_V1 == State then genv.SAKIZU_JAZZ_V1 = nil end
end
gui.Destroying:Connect(function()
	if State.alive then State.cleanup() end
end)
closeBtn.Activated:Connect(function() State.cleanup() end)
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
		if active then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		active = inp
		dragStart = inp.Position
		frameStart = target.Position
	end)
	table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
		if not active then return end
		if active.UserInputType == Enum.UserInputType.MouseButton1
			and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			active = nil
			return
		end
		local sameTouch = inp == active
		local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
			and inp.UserInputType == Enum.UserInputType.MouseMovement
		if not sameTouch and not mouseMove then return end
		local d = inp.Position - dragStart
		local vp = gui.AbsoluteSize
		local maxX = math.max(0, vp.X - target.AbsoluteSize.X)
		local maxY = math.max(0, vp.Y - target.AbsoluteSize.Y)
		target.Position = UDim2.fromOffset(
			math.clamp(frameStart.X.Offset + d.X, 0, maxX),
			math.clamp(frameStart.Y.Offset + d.Y, 0, maxY))
	end))
	table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
		if inp == active then active = nil end
	end))
	table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
		active = nil
	end))
end
makeDraggable(iconBtn, iconBtn)
local panelDrag, panelDragStart, panelFrameStart = nil, nil, nil
table.insert(State.connections, UserInputService.InputBegan:Connect(function(inp)
	if panelDrag or not root.Visible then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
	local relX = (inp.Position.X - root.AbsolutePosition.X) / rootScale.Scale
	local relY = (inp.Position.Y - root.AbsolutePosition.Y) / rootScale.Scale
	if relX < 0 or relX > ROOT_W or relY < 0 or relY > root.AbsoluteSize.Y / rootScale.Scale then return end
	if relY >= 32 and relY <= 128 and relX >= 8 and relX <= 216 then return end
	if dropdownOpen and relY >= 128 and relY <= 250 and relX >= 8 and relX <= 216 then return end
	if masteryDropdownOpen and relY >= 128 and relY <= 282 and relX >= 8 and relX <= 216 then return end
	if relY >= 134 and relY <= 274 and relX >= 52 and relX <= 168 then return end
	if configState.Subtab == "MASTERY" and relY >= 290 and relY <= 318 and relX >= 8 and relX <= 216 then return end
	if relY < 34 and relX >= 162 then return end
	panelDrag = inp
	panelDragStart = inp.Position
	panelFrameStart = root.Position
end))
table.insert(State.connections, UserInputService.InputChanged:Connect(function(inp)
	if not panelDrag then return end
	if panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		panelDrag = nil
		return
	end
	local sameTouch = inp == panelDrag
	local mouseMove = panelDrag.UserInputType == Enum.UserInputType.MouseButton1
		and inp.UserInputType == Enum.UserInputType.MouseMovement
	if not sameTouch and not mouseMove then return end
	local d = inp.Position - panelDragStart
	local vp = gui.AbsoluteSize
	local maxX = math.max(0, vp.X - root.AbsoluteSize.X)
	local maxY = math.max(0, vp.Y - root.AbsoluteSize.Y)
	root.Position = UDim2.fromOffset(
		math.clamp(panelFrameStart.X.Offset + d.X, 0, maxX),
		math.clamp(panelFrameStart.Y.Offset + d.Y, 0, maxY))
end))
table.insert(State.connections, UserInputService.InputEnded:Connect(function(inp)
	if inp == panelDrag then panelDrag = nil end
end))
table.insert(State.connections, UserInputService.WindowFocusReleased:Connect(function()
	panelDrag = nil
end))
table.insert(State.connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale))
fitScale()
table.insert(State.connections, UserInputService.InputBegan:Connect(function(input, processed)
	local shiftIsLaneKey = false
	for _, candidate in ipairs(State.laneKeys or DEFAULT_LANE_KEYS) do
		if candidate == Enum.KeyCode.RightShift then shiftIsLaneKey = true end
	end
	if not processed and not shiftIsLaneKey and input.KeyCode == Enum.KeyCode.RightShift then
		if iconBtn.Visible then
			iconBtn.Visible = false
			root.Visible = true
			fitScale()
		else
			root.Visible = not root.Visible
		end
	end
end))

local function gauss()
	local u1 = math.max(math.random(), 1e-9)
	local u2 = math.random()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local function leadNow()
	local clock = State.modules.Clock
	if clock and type(clock.Lead) == "number" then return clock.Lead end
	return 0
end
local function audioOffsetNow()
	local clock = State.modules.Clock
	if clock and type(clock.AudioOffset) == "number" then return clock.AudioOffset end
	return 0
end
local function judgedNow()
	if not State.startTime then return -math.huge end
	return workspace:GetServerTimeNow() - State.startTime + leadNow() - audioOffsetNow()
end

local function assignTargets(entries, mode)
	local _, _, drift = LOGIC.assignTargets(entries, {
		preset = configState.Preset,
		params = currentParams(),
		mid = (configState.Target.Min + configState.Target.Max) / 200,
		drift = State.drift,
		rand = math.random,
		gauss = gauss,
	})
	State.drift = drift
end

local function buildEntries(sheet, windows, fromT, judged)
	local notes = sheet.Notes or {}
	local entries = {}
	local lastByLane = {}
	for i, note in ipairs(notes) do
		local e = { note = note, done = false, tier = nil, targetMs = nil, weight = 0 }
		local prev = lastByLane[note.Lane]
		if prev then
			e.prevGap = note.T - prev.note.T
			prev.nextGap = e.prevGap
		end
		lastByLane[note.Lane] = e
		if fromT and note.T < fromT - 0.000001 then
			e.done = true
			e.standin = true
			e.weight = 0
		elseif judged and note.T < judged - 0.17 then
			e.done = true
			e.phantom = true
			e.weight = 0
		end
		if LOGIC.inWindow(windows, note.T) then
			e.improv = true
		end
		table.insert(entries, e)
	end
	return entries
end

local function clearChart(reason)
	if reason == "song-end" or reason == "run-ended" or reason == "fallback-ended" then
		if State.runKey and (State.kind == "Live" or State.kind == "Fallback") then
			State.endedLatch = State.runKey
		end
	end
	State.chart = nil
	State.sheetRef = nil
	State.windows = {}
	State.startTime = nil
	State.endTime = nil
	State.songId = nil
	State.chair = nil
	State.difficulty = nil
	State.kind = nil
	State.runKey = nil
	releaseAll()
end

local function installChart(sheet, windows, meta, adopt)
	local judged = nil
	if meta.startTime then
		judged = workspace:GetServerTimeNow() - meta.startTime + leadNow() - audioOffsetNow()
	end
	local entries = buildEntries(sheet, windows, meta.fromT, if adopt then nil else judged)
	if adopt and State.chart then
		local buckets = {}
		for _, old in ipairs(State.chart) do
			local id = LOGIC.noteIdentity(old.note)
			buckets[id] = buckets[id] or {}
			table.insert(buckets[id], old)
		end
				for _, e in ipairs(entries) do
			local bucket = buckets[LOGIC.noteIdentity(e.note)]
			if bucket and #bucket > 0 then
				local old = table.remove(bucket, 1)
				e.done = old.done
				e.tier = old.tier
				e.targetMs = old.targetMs
				e.weight = old.weight
				e.standin = old.standin
				e.phantom = old.phantom
			elseif judged and e.note.T < judged - 0.17 then
				e.done = true
				e.phantom = true
			end
		end
		assignTargets(entries, "retarget")
	else
		assignTargets(entries, "fresh")
	end
	State.chart = entries
	State.sheetRef = sheet
	State.windows = windows or {}
	State.startTime = meta.startTime
	State.endTime = meta.endTime
	State.songId = meta.songId
	State.chair = meta.chair
	State.difficulty = meta.difficulty
	State.kind = meta.kind
	State.runKey = meta.runKey
	local song = State.modules.Songs and State.modules.Songs.ById and meta.songId
		and State.modules.Songs.ById[meta.songId]
	State.songTitle = (song and song.Title) or meta.songId or "-"
	State.songLength = LOGIC.chartLength(LOGIC.songDuration(song),
		meta.startTime, meta.endTime, sheet and sheet.EndT)
	if State.setSongRow then
		State.setSongRow(State.songTitle, State.songLength and LOGIC.durationText(State.songLength) or "")
	end
end

State.retarget = function(reason)
	if not State.chart then return end
	assignTargets(State.chart, "retarget")
end

local function tryRequire(path, label)
	local ok, result = pcall(function()
		local node = path
		return require(node)
	end)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local function findChildPath(rootNode, names, timeout)
	local node = rootNode
	for _, name in ipairs(names) do
		if not node then return nil end
		node = node:WaitForChild(name, timeout or 5)
	end
	return node
end

local function loadModules()
	local shared = findChildPath(ReplicatedStorage, { "JBS", "Shared" }, 10)
	if not State.alive then return end
	if shared then
		for _, name in ipairs({ "Config", "Songs", "Charts", "Arranger", "SoloCast", "Progression", "Chairs" }) do
			if not State.alive then return end
			local node = shared:FindFirstChild(name)
			if node then State.modules[name] = tryRequire(node, "Shared/" .. name) end
		end
	end
	if not State.alive then return end
	local playerScripts = LocalPlayer:WaitForChild("PlayerScripts", 10)
	if not State.alive then return end
	local client = playerScripts and findChildPath(playerScripts, { "JBSClient" }, 10)
	if not State.alive then return end
	if client then
		local paths = {
			Input = { "Gameplay", "Input" },
			Gameplay = { "Gameplay", "Gameplay" },
			State = { "Core", "State" },
			Clock = { "Core", "Clock" },
			Settings = { "Core", "Settings" },
			Actions = { "Core", "Actions" },
		}
		for label, names in pairs(paths) do
			if not State.alive then return end
			local node = findChildPath(client, names, 5)
			if not State.alive then return end
			if node then
				State.modules[label] = tryRequire(node, "Client/" .. label)
			end
		end
	end
	if not State.alive then return end
	local stateMod = State.modules.State
	
	if not State.alive then return end
	refreshLaneKeys()
	local settingsMod = State.modules.Settings
	if settingsMod and settingsMod.Changed and settingsMod.Changed.Connect then
		local ok, conn = pcall(function()
			return settingsMod.Changed:Connect(function()
				if State.alive then refreshLaneKeys() end
			end)
		end)
		if ok and conn then table.insert(State.connections, conn) end
	end
	if not State.alive then return end
	State.modulesReady = true
	if not State.alive then return end
	if not State.alive then return end
	if stateMod and stateMod.ProfileChanged and stateMod.ProfileChanged.Connect then
		local ok, conn = pcall(function()
			return stateMod.ProfileChanged:Connect(function(profile)
				State.profile = profile
				if State.evaluateMastery then State.evaluateMastery("profile") end
			end)
		end)
		if ok and conn then table.insert(State.connections, conn) end
	end
	if not State.alive then return end
	if stateMod and stateMod.ResultsReceived and stateMod.ResultsReceived.Connect then
		local ok, conn = pcall(function()
			return stateMod.ResultsReceived:Connect(function(results)
				
				if State.evaluateMastery then State.evaluateMastery("results") end
			end)
		end)
		if ok and conn then table.insert(State.connections, conn) end
	end
	if not State.alive then return end
	if stateMod and stateMod.Profile then
		State.profile = stateMod.Profile
	end
	if State.alive and State.evaluateMastery then State.evaluateMastery("boot") end
end

local function currentRun()
	local gameplay = State.modules.Gameplay
	if gameplay then
		if gameplay.Live and gameplay.Live.Run and not gameplay.Live.Run.Ended then
			local run = gameplay.Live.Run
			return run, "Live"
		end
		if gameplay.Local and gameplay.Local.Kind == "Practice" and gameplay.Local.Run and not gameplay.Local.Run.Ended then
			local run = gameplay.Local.Run
			return run, run.Kind or "Practice"
		end
	end
	return nil, nil
end

local function fallbackChart()
	local stateMod = State.modules.State
	local songs, arranger, charts = State.modules.Songs, State.modules.Arranger, State.modules.Charts
	if not (stateMod and songs and arranger and charts) then return nil end
	local session = stateMod.Session and stateMod.Session()
	if not session or not session.SongId then return nil end
	local chair, entry = nil, nil
	if stateMod.MyChair then chair, entry = stateMod.MyChair() end
	if not chair then return nil end
	local song = songs.ById and songs.ById[session.SongId]
	if not song then return nil end
	local function sigOf(value, depth)
		if type(value) ~= "table" then return tostring(value) end
		if (depth or 0) > 3 then return "..." end
		local keys = {}
		for k in pairs(value) do table.insert(keys, tostring(k)) end
		table.sort(keys)
		local parts = {}
		for _, k in ipairs(keys) do
			local v = value[k]
			if v == nil then
				for kk, vv in pairs(value) do
					if tostring(kk) == k then
						v = vv
						break
					end
				end
			end
			table.insert(parts, k .. "=" .. sigOf(v, (depth or 0) + 1))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	local cacheKey = table.concat({
		tostring(session.Id), tostring(session.SongId), tostring(chair),
		tostring(entry and entry.Difficulty),
		sigOf(session.Assignments), sigOf(session.Variants),
		tostring(session.Jam),
	}, "|")
	if State.fallbackCache and State.fallbackCache.key == cacheKey then
		local fromT2 = nil
		if entry and type(entry.Late) == "table" and entry.Late.Session == session.Id then fromT2 = entry.Late.T end
		return State.fallbackCache.sheet, State.fallbackCache.windows, {
			kind = "Fallback", sessionId = session.Id, songId = session.SongId, chair = chair,
			difficulty = entry and entry.Difficulty, startTime = session.StartTime,
			endTime = session.EndTime, fromT = fromT2,
		}
	end
	local ok, sheet, windows = pcall(function()
		local flags = session.Jam and { Jam = true } or nil
		local plan = charts.AtTempo(arranger.Build(song,
			session.Assignments or arranger.DefaultAssignments(song, arranger.Plan(song, flags)),
			session.Variants or arranger.ResolveVariants(song), flags), nil)
		local diff = (entry and entry.Difficulty) or "Easy"
		local built = charts.Build(plan, chair, diff)
		return built, charts.ImprovWindows(plan, chair)
	end)
	if not ok then
		return nil
	end
	local fromT = nil
	if entry and type(entry.Late) == "table" and entry.Late.Session == session.Id then
		fromT = entry.Late.T
	end
	State.fallbackCache = { key = cacheKey, sheet = sheet, windows = windows }
	return sheet, windows, {
		kind = "Fallback", sessionId = session.Id, songId = session.SongId, chair = chair,
		difficulty = entry and entry.Difficulty, startTime = session.StartTime,
		endTime = session.EndTime, fromT = fromT,
	}
end

local function currentPhase()
	local stateMod = State.modules.State
	if stateMod and stateMod.Phase then
		local ok, phase = pcall(stateMod.Phase)
		if ok then return phase end
	end
	return nil
end

local function pollChart()
	if not State.modulesReady then return end
	local phase = currentPhase()
	local run, kind = currentRun()
	if run and run.Sheet and run.Sheet.Notes then
		local session = run.Session or {}
		local meta = {
			kind = kind, songId = session.SongId, chair = run.Chair,
			difficulty = run.Difficulty, startTime = session.StartTime,
			endTime = session.EndTime, fromT = nil,
		}
		meta.runKey = LOGIC.runKey(session.Id, meta.songId, meta.chair, meta.startTime)
		local stateMod = State.modules.State
		if stateMod and stateMod.MyChair then
			local _, entry = stateMod.MyChair()
			if entry and type(entry.Late) == "table" and entry.Late.Session == session.Id then
				meta.fromT = entry.Late.T
			end
		end
		local judged = meta.startTime
			and (workspace:GetServerTimeNow() - meta.startTime + leadNow() - audioOffsetNow()) or nil
		local song = State.modules.Songs and State.modules.Songs.ById and meta.songId
			and State.modules.Songs.ById[meta.songId]
		local length = LOGIC.chartLength(LOGIC.songDuration(song),
			meta.startTime, meta.endTime, run.Sheet.EndT)
		local block, clearLatch = LOGIC.latchDecision(State.endedLatch, meta.runKey,
			kind, phase, judged, length, run.Ended == true)
		if clearLatch then State.endedLatch = nil end
		if block then
			State.endedLatch = meta.runKey
			if State.chart and State.runKey == meta.runKey then
				clearChart("song-end")
			end
			return
		end
		if State.sheetRef ~= run.Sheet then
			local sameSong = State.chart ~= nil and State.songId == meta.songId
				and State.startTime == meta.startTime and State.chair == meta.chair
			installChart(run.Sheet, run.Windows or run.Sheet.Improv or {}, meta, sameSong)
		else
			State.windows = run.Windows or State.windows
			if meta.startTime then State.startTime = meta.startTime end
			State.runKey = meta.runKey
		end
		return
	end
	if phase == "Prepare" or phase == "Voting" then
		State.endedLatch = nil
	end
	if State.modules.Gameplay then
		if State.chart then clearChart("run-ended") end
		return
	end
	local sheet, windows, meta = fallbackChart()
	if sheet then
		meta.runKey = LOGIC.runKey(meta.sessionId, meta.songId, meta.chair, meta.startTime)
		local judged = meta.startTime
			and (workspace:GetServerTimeNow() - meta.startTime + leadNow() - audioOffsetNow()) or nil
		local song = State.modules.Songs and State.modules.Songs.ById and meta.songId
			and State.modules.Songs.ById[meta.songId]
		local length = LOGIC.chartLength(LOGIC.songDuration(song),
			meta.startTime, meta.endTime, sheet.EndT)
		local block, clearLatch = LOGIC.latchDecision(State.endedLatch, meta.runKey,
			meta.kind, phase, judged, length, false)
		if clearLatch then State.endedLatch = nil end
		if block then
			State.endedLatch = meta.runKey
			if State.chart and State.runKey == meta.runKey then
				clearChart("song-end")
			end
			return
		end
		if State.sheetRef ~= sheet then
			local sameSong = State.chart ~= nil and State.songId == meta.songId
				and State.startTime == meta.startTime and State.chair == meta.chair
			installChart(sheet, windows, meta, sameSong)
		end
	elseif State.chart then
		clearChart("fallback-ended")
	end
end

local function scheduleRelease(lane, token, atJudged, stamp)
	table.insert(State.releases, { lane = lane, token = token, at = atJudged, stamp = stamp })
end

local function doPress(entry, judged)
	local note = entry.note
	local deltaMs = entry.targetMs or 0
	local stamp = LOGIC.pressServerTime(State.startTime, note.T, leadNow(), audioOffsetNow(), deltaMs / 1000)
	if State.laneDown[note.Lane] then
		releaseLane(note.Lane, stamp - 0.01)
		State.laneDown[note.Lane] = nil
	end
	local ok = pressLane(note.Lane, stamp)
	if not ok then return end
	entry.done = true
	State.tokenSeq += 1
	local token = State.tokenSeq
	State.laneDown[note.Lane] = token
	State.laneToken[note.Lane] = token
	local holdLen = note.Hold or 0
	local relDelta
	if holdLen > 0 then
		relDelta = LOGIC.holdReleaseDelta(holdLen, math.random())
	else
		relDelta = LOGIC.tapReleaseDelta(entry.nextGap, nil)
	end
	local relJudged = note.T + deltaMs / 1000 + relDelta
	local relStamp = LOGIC.pressServerTime(State.startTime, relJudged, leadNow(), audioOffsetNow(), 0)
	scheduleRelease(note.Lane, token, relJudged, relStamp)
	if note.Flick and note.FlickT then
		local flickJudged = note.FlickT
		local flickStamp = LOGIC.pressServerTime(State.startTime, flickJudged, leadNow(), audioOffsetNow(), 0)
		table.insert(State.releases, { flickLane = note.Flick, at = flickJudged, stamp = flickStamp, flick = true })
	end
end

local function processReleases(judged)
	for i = #State.releases, 1, -1 do
		local rel = State.releases[i]
		if judged >= rel.at - 0.02 then
			
			local stamp = State.startTime
				and LOGIC.pressServerTime(State.startTime, rel.at, leadNow(), audioOffsetNow(), 0)
				or rel.stamp
			if rel.flick then
				if State.laneDown[rel.flickLane] then
					if judged > rel.at + 0.1 then
						table.remove(State.releases, i)
					end
				elseif pressLane(rel.flickLane, stamp) then
					table.remove(State.releases, i)
					State.tokenSeq += 1
					State.laneDown[rel.flickLane] = State.tokenSeq
					State.laneToken[rel.flickLane] = State.tokenSeq
					table.insert(State.releases, { lane = rel.flickLane, token = State.tokenSeq, at = rel.at + 0.06, flickRelease = true })
				elseif judged > rel.at + 0.1 then
					table.remove(State.releases, i)
				end
			else
				table.remove(State.releases, i)
				if State.laneToken[rel.lane] == rel.token then
					releaseLane(rel.lane, stamp)
					State.laneDown[rel.lane] = nil
					State.laneToken[rel.lane] = nil
				end
			end
		end
	end
end

local function scheduler(dt)
	if dt and dt > 0 then
		State.frameEma = State.frameEma * 0.9 + math.min(dt, 0.1) * 0.1
	end
	pollChart()
	if not State.chart or not State.startTime then
		return
	end
	local judged = judgedNow()
	processReleases(judged)
	if LOGIC.schedulerPastEnd(State.kind, judged, State.songLength) then
		clearChart("song-end")
		return
	end
	if State.songLength and State.setSongDuration then
		local remaining = State.songLength - math.max(0, judged)
		State.setSongDuration(LOGIC.countdownText(remaining))
	end
	local inputMod = State.modules.Input
	local improvMode = inputMod and inputMod.Mode == "Improv"
	if not State.autoPlay then return end
	if improvMode then return end
	
	local lead
	local autoPressAvailable = State.modules.Input
		and type(State.modules.Input.AutoPress) == "function"
	if State.route == "callfn" or State.route == "vim" or not autoPressAvailable then
		lead = State.frameEma * 0.5
	else
		lead = math.clamp(State.frameEma * 0.9, 0.004, 0.012)
	end
	for _, entry in ipairs(State.chart) do
		if not entry.done and entry.note.T > judged + 0.25 then
			break
		end
		if not entry.done then
			local note = entry.note
			if entry.improv or LOGIC.inWindow(State.windows, note.T) then
				if judged > note.T then
					entry.done = true
				end
			elseif entry.tier == "Miss" or entry.targetMs == nil then
				if judged >= note.T then
					entry.done = true
				end
			else
				local pressAt = note.T + entry.targetMs / 1000
				if judged + lead >= pressAt then
					if judged > note.T + 0.14 then
						entry.done = true
					else
						doPress(entry, judged)
					end
				end
			end
		end
	end
end

local function profileNow()
	return State.profile or (State.modules.State and State.modules.State.Profile)
end
local function familiesNow(profile)
	if profile and type(profile.Mastery) == "table"
		and type(profile.Mastery.Families) == "table" then
		return profile.Mastery.Families
	end
	return nil
end
local function settingsDifficulty()
	local settings = State.modules.Settings
	if settings and type(settings.Get) == "function" then
		local ok, cur = pcall(settings.Get)
		if ok and type(cur) == "table" then return cur.Difficulty end
	end
	return nil
end
local function setSettingsDifficulty(diff, why)
	if settingsDifficulty() == diff then return end
	local settings = State.modules.Settings
	if settings and type(settings.Set) == "function" then
		pcall(settings.Set, { Difficulty = diff })
	end
end

local function callAction(name, payload)
	local actions = State.modules.Actions
	if not actions or type(actions.Call) ~= "function" then
		return { ok = false, err = "Actions unavailable" }
	end
	local ok, result = pcall(actions.Call, name, payload)
	if not ok or type(result) ~= "table" then
		return { ok = false, err = tostring(result) }
	end
	return result
end

local function beginAction(kind)
	local m = State.mastery
	if m.actionBusy then return nil end
	m.actionSeq += 1
	m.actionBusy = true
	return { generation = m.generation, seq = m.actionSeq, kind = kind }
end
local function finishAction(token)
	local m = State.mastery
	if not token then return false end
	local current = LOGIC.isCurrentAction(m.generation, token.generation, m.actionSeq, token.seq)
	if m.actionSeq == token.seq then
		m.actionBusy = false
	end
	return current
end
local function forceFlawless()
	if configState.Preset ~= "FLAWLESS" then
		configState.Preset = "FLAWLESS"
		refreshPresetVisual()
		refreshSliders()
		if State.retarget then State.retarget("mastery-force") end
	end
	if not State.autoPlay then
		setAutoPlay(true, false)
	end
end

local function noteDifficultyRefusal(diff, err, label)
	if not LOGIC.lockRefusal(err, diff) then return end
	local m = State.mastery
	if m.diffRefused[diff] then return end
	local profile = State.profile
	local rep = profile and tonumber(profile.Reputation) or 0
	local prog = State.modules.Progression
	local clearAt = LOGIC.nextRankThreshold(rep, prog and prog.Ranks)
	m.diffRefused[diff] = clearAt or math.huge
end
local function ensureDifficulty(desired, entries, phase, seatedOrQueued, quiet)
	if quiet then return end
	setSettingsDifficulty(desired, "mastery")
	if not seatedOrQueued
		or not LOGIC.difficultyMismatch(desired, entries, settingsDifficulty()) then return end
	local phaseOk = phase == "Idle" or phase == "Voting" or phase == "Reveal"
		or phase == "Results" or phase == "Prepare"
	if not phaseOk then return end
	local m = State.mastery
	if os.clock() < (m.diffBackoffUntil or 0) then return end
	if os.clock() - m.lastDiffAt < 3 then return end
	local token = beginAction("SetDifficulty")
	if not token then return end
	m.lastDiffAt = os.clock()
	task.spawn(function()
		local result = callAction("SetDifficulty", { difficulty = desired })
		if not finishAction(token) then
			return
		end
		if result.ok then
			m.diffFails = 0
		else
			m.diffFails += 1
			local backoff = LOGIC.backoffSeconds(m.diffFails, 2, 30)
			m.diffBackoffUntil = os.clock() + backoff
			noteDifficultyRefusal(desired, result.err, "SetDifficulty")
		end
		if State.alive and State.evaluateMastery then State.evaluateMastery("setdifficulty") end
	end)
end
local function doReserve(chair, diff, why)
	local m = State.mastery
	if not LOGIC.stayLatchAllows(m.stayLatchChair, chair, why) then return end
	if os.clock() < m.backoffUntil then return end
	local key = chair .. "|" .. diff
	if m.lastReserveKey == key and os.clock() - (m.lastReserveAt or 0) < 2 then return end
	local token = beginAction("Reserve")
	if not token then return end
	m.lastReserveKey = key
	m.lastReserveAt = os.clock()
	if why == "stay" then m.stayLatchChair = chair end
	task.spawn(function()
		local result = callAction("Reserve", { chair = chair, difficulty = diff })
		if not finishAction(token) then
			return
		end
		if result.ok then
			m.reserveFails = 0
			m.backoffUntil = 0
		else
			if why == "stay" and m.stayLatchChair == chair then
				m.stayLatchChair = nil
			end
			m.reserveFails += 1
			local backoff = LOGIC.backoffSeconds(m.reserveFails, 2, 30)
			m.backoffUntil = os.clock() + backoff
			noteDifficultyRefusal(diff, result.err, "Reserve")
		end
		task.wait(0.5)
		if State.alive and State.evaluateMastery then State.evaluateMastery("reserve") end
	end)
end
local function songDurationFor(song)
	if type(song) ~= "table" or not song.Id then return nil, "none" end
	local cache = State.mastery.songDurCache
	if cache[song.Id] ~= nil then return cache[song.Id] or nil, "cache" end
	local dur, source = nil, "none"
	local arranger = State.modules.Arranger
	if arranger and type(arranger.Plan) == "function" then
		local ok, plan = pcall(arranger.Plan, song)
		if ok and type(plan) == "table" then
			dur = LOGIC.planDuration(plan.EndBeat, plan.SecPerBeat)
			if dur then source = "plan-tempo" end
		end
	end
	if not dur then
		dur = LOGIC.songDuration(song)
		if dur then source = "bars" end
	end
	cache[song.Id] = dur or false
	return dur, source
end
local function doVote(ballot, intendedChair, desiredDiff, profile)
	local m = State.mastery
	if not ballot or ballot.Id == nil or type(ballot.Options) ~= "table" then return end
	if m.votedBallot == ballot.Id then return end
	if os.clock() < (m.voteBackoffUntil or 0) then return end
	if os.clock() - m.lastVoteAt < 2 then return end
	
	local token = beginAction("Vote")
	if not token then return end
	
	local okCompute, pickOrErr, myVote = pcall(function()
	local stateMod = State.modules.State
	local myVote = stateMod and stateMod.MyVote and stateMod.MyVote() or nil
	local bestMap = profile and type(profile.Stats) == "table"
		and type(profile.Stats.Best) == "table" and profile.Stats.Best or {}
	local options = {}
	for i, opt in ipairs(ballot.Options) do
		local songId = type(opt) == "table" and opt.SongId or nil
		local song = songId and State.modules.Songs and State.modules.Songs.ById
			and State.modules.Songs.ById[songId]
		local dur = song and songDurationFor(song) or nil
		local bestKey = nil
		if songId and intendedChair then
			local prog = State.modules.Progression
			if prog and type(prog.BestKey) == "function" then
				local okKey, keyResult = pcall(prog.BestKey, songId, intendedChair, desiredDiff)
				bestKey = okKey and keyResult or (songId .. ":" .. intendedChair .. ":" .. desiredDiff)
			else
				bestKey = songId .. ":" .. intendedChair .. ":" .. desiredDiff
			end
		end
		local hasBest = bestKey ~= nil and bestMap[bestKey] ~= nil
		table.insert(options, { songId = songId,
			title = song and song.Title or songId, duration = dur, hasBest = hasBest })
	end
	local pick = LOGIC.votePick(options)
	return pick, myVote
	end)
	if not okCompute then
		finishAction(token)
		return
	end
	local pick = pickOrErr
	if not pick then
		finishAction(token)
		return
	end
	if myVote ~= nil then
		m.votedBallot = ballot.Id
		finishAction(token)
		return
	end
	
	if not m.on or not LOGIC.isCurrentAction(m.generation, token.generation,
		m.actionSeq, token.seq) then
		finishAction(token)
		return
	end
	m.lastVoteAt = os.clock()
	task.spawn(function()
		local result = callAction("Vote", { index = pick.index })
		if not finishAction(token) then
			return
		end
		if result.ok then
			m.votedBallot = ballot.Id
			m.voteFails = 0
		else
			m.voteFails += 1
			local backoff = LOGIC.backoffSeconds(m.voteFails, 2, 15)
			m.voteBackoffUntil = os.clock() + backoff
		end
		if State.alive and State.evaluateMastery then State.evaluateMastery("vote") end
	end)
end
local function clearTeleportQueue()
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
end

local function cancelHopPending(reason)
	local m = State.mastery
	if not m.hopPendingJob then return false end
	m.hopPendingJob = nil
	m.hopPendingFromJob = nil
	m.hopPendingAt = 0
	m.hopPendingTarget = nil
	m.allTakenSince = nil
	clearTeleportQueue()
	return true
end
local function setHopRefusedInfo(why, manual)
	if not State.setMasteryInfo then return end
	if why == "seated-other" or why == "queued-other" or why == "not-audience" then
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = "SEATED/QUEUED" })
	elseif why == "hop-pending" then
		State.setMasteryInfo({ STATUS = "HOP PENDING", DETAIL = "TELEPORT SENT" })
	elseif why == "practice" then
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = "PRACTICE" })
	elseif why == "encore-quiet" then
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = "ENCORE/DUET QUIET" })
	else
		State.setMasteryInfo({ STATUS = "HOP REFUSED", DETAIL = string.upper(tostring(why)) })
	end
end
local function freshHopGuard(manual, where, force)
	local m = State.mastery
	if State.evaluateMastery then
		pcall(State.evaluateMastery, "hop-fresh-" .. where, true)
			end
	local guard = m.lastGuard
	if not guard then return false, "no-board-snapshot" end
	local copy = {}
	for k, v in pairs(guard) do copy[k] = v end
	copy.manual = manual == true
	local ok, why = LOGIC.hopGuard(copy, force == true)
	return ok, why
end
local function masteryHop(reason, manual, force)
	local m = State.mastery
	if m.hopBusy or not m.on then return end
	if m.hopPendingJob then
		return
	end
	if os.clock() < m.hopBackoffUntil and not force then
		return
	end
	m.hopBusy = true
	local hopGeneration = m.generation
	task.spawn(function()
		local function fail(msg)
			m.hopFails += 1
			local backoff = LOGIC.backoffSeconds(m.hopFails, 5, 60)
			m.hopBackoffUntil = os.clock() + backoff
			m.hopBusy = false
			if State.setMasteryInfo then
				State.setMasteryInfo({ SEAT = "TAKEN", STATUS = "HOP FAILED " .. backoff .. "s", DETAIL = msg })
			end
		end
		if State.setMasteryInfo then
			State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOPPING", DETAIL = tostring(reason) })
		end
		configState.AutoMastery = true
		saveConfig(true)
		local url = LOGIC.hopServersUrl(game.PlaceId)
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if not ok or type(body) ~= "string" then
			fail("HttpGet " .. tostring(body))
			return
		end
		local okJson, decoded = pcall(function() return HttpService:JSONDecode(body) end)
		if not okJson or type(decoded) ~= "table" then
			fail("JSONDecode len=" .. #body
				.. " head=" .. LOGIC.hopBodyHead(body))
			return
		end
		local apiErr = LOGIC.hopServersError(decoded)
		if apiErr or type(decoded.data) ~= "table" then
			fail("servers API " .. (apiErr or "no data")
				.. " len=" .. #body
				.. " head=" .. LOGIC.hopBodyHead(body))
			return
		end
		local cands = LOGIC.hopCandidates(decoded.data, game.JobId, configState.TriedJobs)
		if #cands == 0 then
			configState.TriedJobs = {}
			saveConfig(true)
			fail("no candidates, tried list reset")
			return
		end
		if m.generation ~= hopGeneration or not m.on or not State.alive then
			m.hopBusy = false
			return
		end
		local guardOk, guardWhy = freshHopGuard(manual, "before-queue", force)
		if not guardOk then
			m.hopBusy = false
			setHopRefusedInfo(guardWhy, manual)
			return
		end
		local queue = queue_on_teleport or queueonteleport
		if not queue then
			fail("queue_on_teleport unavailable")
			return
		end
		local queued = false
		if readfile and isfile then
			local okFile, exists = pcall(isfile, SELF_PATH)
			if okFile and exists then
				queued = pcall(queue, "loadstring(readfile('" .. SELF_PATH .. "'))()")
			end
		end
		if not queued then
			fail("queue_on_teleport failed")
			return
		end
		local clearQueued = clearTeleportQueue
		for _, srv in ipairs(cands) do
			if not m.on or not State.alive or m.generation ~= hopGeneration then
				clearQueued()
				m.hopBusy = false
				return
			end
			local tpGuardOk, tpGuardWhy = freshHopGuard(manual, "before-teleport", force)
			if not tpGuardOk then
				clearQueued()
				m.hopBusy = false
				setHopRefusedInfo(tpGuardWhy, manual)
				return
			end
			table.insert(configState.TriedJobs, srv.id)
			while #configState.TriedJobs > 50 do table.remove(configState.TriedJobs, 1) end
			saveConfig(true)
			
			local tpService = game:GetService("TeleportService")
			local okTp = false
			local okAsync, resAsync = pcall(function()
				local opts = Instance.new("TeleportOptions")
				opts.ServerInstanceId = srv.id
				return tpService:TeleportAsync(game.PlaceId, { LocalPlayer }, opts)
			end)
			local asyncOk = okAsync
				and not (type(resAsync) == "userdata" and resAsync.Success == false)
			if asyncOk then
				okTp = true
			else
				local okLegacy = pcall(function()
					tpService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
				end)
				okTp = okLegacy
			end
			if okTp then
				
				m.hopPendingJob = srv.id
				m.hopPendingFromJob = game.JobId
				m.hopPendingAt = os.clock()
				m.hopPendingTarget = m.target
				m.allTakenSince = nil
				m.hopBusy = false
				if State.setMasteryInfo then
					State.setMasteryInfo({ SEAT = "TAKEN", STATUS = "HOP PENDING",
						DETAIL = "TELEPORT SENT" })
				end
				return
			end
			task.wait(2)
		end
		clearQueued()
		fail("all candidates exhausted")
	end)
end
local function clearHopForceArm()
	local m = State.mastery
	m.hopForceArmUntil = 0
	m.hopForceArmWhy = nil
	if State.setHopButtonText then State.setHopButtonText("NO SEAT? HOP NOW!") end
end
State.hopNow = function()
	local m = State.mastery
	if not m.on then
		clearHopForceArm()
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = "OFF", DETAIL = "TURN AUTO MASTERY ON" })
		end
		return
	end
	if m.hopBusy then
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = "HOPPING", DETAIL = "QUIETEST SERVER" })
		end
		return
	end
	local ok, why = freshHopGuard(true, "manual")
	local action = LOGIC.hopConfirm(m.hopForceArmUntil, os.clock(), ok, why)
	if action == "hop" then
		clearHopForceArm()
		masteryHop("manual HOP NOW", true)
	elseif action == "force" then
		clearHopForceArm()
		masteryHop("manual HOP NOW FORCE why=" .. tostring(why), true, true)
	elseif action == "arm" then
		m.hopForceArmUntil = os.clock() + LOGIC.HOP_FORCE_ARM_SECONDS
		m.hopForceArmWhy = why
		if State.setHopButtonText then
			State.setHopButtonText("CLICK AGAIN TO HOP")
		end
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = "CLICK AGAIN TO HOP",
				DETAIL = string.upper(tostring(why)) })
		end
	else
		clearHopForceArm()
		setHopRefusedInfo(why, true)
	end
end
State.setMastery = function(on, userAction)
	local m = State.mastery
	on = on == true
	if on == m.on and userAction then
		return
	end
	m.generation += 1
	m.on = on
	if on then
		m.pendingRestoreDiff = nil
		m.stayLatchChair = nil
		m.complete = false
		m.completeHandled = false
		m.manualMaxed = false
		m.maxedHandled = false
	end
	configState.AutoMastery = on
	if State.masteryVisual then State.masteryVisual(on, false) end
	if on then
		m.diffRefused = {}
			configState.MasterySaved = LOGIC.completeMasterySaved(configState.MasterySaved, {
			Preset = configState.Preset,
			AutoPlay = State.autoPlay,
			Difficulty = settingsDifficulty(),
		})
		saveConfig(true)
		forceFlawless()
	else
		clearHopForceArm()
		cancelHopPending("mastery-off")
		clearTeleportQueue()
		local saved = configState.MasterySaved
		if saved then
			if saved.Preset then
				configState.Preset = saved.Preset
				refreshPresetVisual()
				refreshSliders()
				if State.retarget then State.retarget("mastery-restore") end
			end
			if saved.Difficulty then
				setSettingsDifficulty(saved.Difficulty, "restore")
				local stateMod = State.modules.State
				local chair, entry = nil, nil
				if stateMod and stateMod.MyChair then chair, entry = stateMod.MyChair() end
				local myNext = stateMod and stateMod.MyNext and stateMod.MyNext() or nil
				local nextEntry = nil
				if myNext and stateMod.Current and type(stateMod.Current.Band) == "table"
					and type(stateMod.Current.Band.Next) == "table" then
					nextEntry = stateMod.Current.Band.Next[myNext]
				end
				local savedSeats = stateMod and stateMod.SavedSeats
					and stateMod.SavedSeats() or nil
				local savedChair, savedEntry = nil, nil
				if stateMod and stateMod.MySavedChair then
					savedChair, savedEntry = stateMod.MySavedChair()
				end
				local diffEntries = LOGIC.difficultyEntries(
					type(savedSeats) == "table", savedEntry, nextEntry, entry)
				if (chair or myNext or savedChair)
					and LOGIC.difficultyMismatch(saved.Difficulty, diffEntries,
						settingsDifficulty()) then
					local diff = saved.Difficulty
					local token = beginAction("SetDifficulty")
					if token then
						task.spawn(function()
							callAction("SetDifficulty", { difficulty = diff })
							finishAction(token)
						end)
					else
						m.pendingRestoreDiff = diff
					end
				end
			end
			if saved.AutoPlay ~= nil then setAutoPlay(saved.AutoPlay, false) end
		end
		configState.MasterySaved = nil
		saveConfig(true)
	end
	if State.evaluateMastery then State.evaluateMastery(on and "toggle-on" or "toggle-off") end
end
State.setMasterySelect = function(name)
	local m = State.mastery
	local prevSelect = configState.MasterySelect
	configState.MasterySelect = LOGIC.validMasterySelect(name)
	if configState.MasterySelect ~= prevSelect then
		clearHopForceArm()
		cancelHopPending("select-change")
	end
	
	m.manualMaxed = false
	m.maxedHandled = false
	m.completeHandled = false
	if not m.on then m.complete = false end
	saveConfig(true)
	if State.refreshMasterySelect then State.refreshMasterySelect() end
	if State.evaluateMastery then State.evaluateMastery("select") end
end
State.evaluateMastery = function(reason, snapshotOnly)
	local m = State.mastery
	if not m.on and m.pendingRestoreDiff and not snapshotOnly then
		local diff = m.pendingRestoreDiff
		local token = beginAction("SetDifficulty")
		if token then
			m.pendingRestoreDiff = nil
			task.spawn(function()
				callAction("SetDifficulty", { difficulty = diff })
				finishAction(token)
			end)
		end
	end
	local profile = profileNow()
	local families = familiesNow(profile)
	local stateMod = State.modules.State
	if not families or not stateMod or not State.modules.Chairs
		or not State.modules.Progression then
		if State.setMasteryInfo then
			State.setMasteryInfo({ STATUS = m.on and "STARTING" or "OFF",
				DETAIL = "WAITING PROFILE" })
		end
		return
	end
	local order = State.modules.Progression.FamilyOrder or LOGIC.FAMILY_ORDER
	configState.MasterySelect = LOGIC.validMasterySelect(configState.MasterySelect, order)
	local phase = stateMod.Phase and stateMod.Phase() or "Idle"
	local target, newLock, pickReason, pendingRetarget = LOGIC.resolveMasteryTarget(
		families, configState.MasteryLock, order, configState.MasterySelect,
		m.on, phase, m.target)
	m.target = target
	m.pendingRetarget = pendingRetarget == true
	m.manualMaxed = pickReason == "manual-maxed"
	
	if m.on then m.complete = pickReason == "complete" end
	if m.on and newLock ~= configState.MasteryLock then
		configState.MasteryLock = newLock
		saveConfig(true)
	end
	local rep = profile and profile.Reputation or 0
	for refusedId, clearAt in pairs(m.diffRefused) do
		if rep >= clearAt then
			m.diffRefused[refusedId] = nil
		end
	end
	local cfgMod = State.modules.Config
	local desiredDiff = LOGIC.hardestDifficulty(
		rep, cfgMod and cfgMod.Difficulties,
		State.modules.Progression and State.modules.Progression.Ranks,
		m.diffRefused)
	local xp = target and (tonumber(families[target]) or 0) or LOGIC.MAX_FAMILY_XP
	local level, into, span = LOGIC.levelFromXp(xp)
	if State.modules.Progression.Level then
		local ok, lv, intoXp, spanXp = pcall(State.modules.Progression.Level, xp)
		if ok and type(lv) == "number" and type(intoXp) == "number" and type(spanXp) == "number" and spanXp > 0 then level, into, span = lv, intoXp, spanXp end
	end
	local totalXp = 0
	for _, famXp in pairs(families) do
		if type(famXp) == "number" then totalXp += famXp end
	end
	local current = stateMod.Current
	local band = current and type(current.Band) == "table" and current.Band or {}
	local roster = type(band.Roster) == "table" and band.Roster or {}
	local nextBoard = type(band.Next) == "table" and band.Next or {}
	local myChair, myEntry = nil, nil
	if stateMod.MyChair then myChair, myEntry = stateMod.MyChair() end
	local myNext = stateMod.MyNext and stateMod.MyNext() or nil
	local nextEntry = myNext and nextBoard[myNext] or nil
	local savedSeats = stateMod.SavedSeats and stateMod.SavedSeats() or nil
	local mySavedChair, mySavedEntry = nil, nil
	if stateMod.MySavedChair then mySavedChair, mySavedEntry = stateMod.MySavedChair() end
	
	local boardRoster = type(savedSeats) == "table" and savedSeats or roster
	local boardNext = type(savedSeats) == "table" and {} or nextBoard
	local encore = stateMod.EncoreOn and stateMod.EncoreOn() == true or false
	local duet = stateMod.DuetOn and stateMod.DuetOn() == true or false
	local myState = stateMod.MyState and stateMod.MyState() or "Audience"
	local practice = myState == "Practice"
	local familyOf = function(inst)
		return State.modules.Progression.FamilyOf(inst)
	end
	local pick = target and LOGIC.chairPick(State.modules.Chairs.List or {},
		boardRoster, boardNext, LocalPlayer.UserId, target, familyOf)
		or { chair = nil, kind = "none", freeCount = 0, takenCount = 0, allTaken = false }
	local seatedFamily = nil
	local seatedChairId = myChair or mySavedChair
	if seatedChairId then
		for _, def in ipairs(State.modules.Chairs.List or {}) do
			if def.Id == seatedChairId then
				seatedFamily = familyOf(def.Default)
				break
			end
		end
	end
	
	local session = current and current.Session or nil
	local ballot = current and current.Ballot or nil
	if not State.chart then
		local title, durText = "-", ""
		if phase == "Voting" and ballot then
			title = "VOTING"
			durText = LOGIC.countdownText(stateMod.TimeLeft and stateMod.TimeLeft() or 0)
		elseif session and session.SongId then
			local song = State.modules.Songs and State.modules.Songs.ById
				and State.modules.Songs.ById[session.SongId]
			title = song and song.Title or session.SongId
			if type(session.EndTime) == "number" then
				durText = LOGIC.countdownText(session.EndTime - workspace:GetServerTimeNow())
			else
				local dur = song and songDurationFor(song) or nil
				durText = dur and LOGIC.durationText(dur) or ""
			end
		else
			local left = stateMod.TimeLeft and stateMod.TimeLeft() or 0
			durText = left > 0 and LOGIC.countdownText(left) or ""
			title = string.upper(tostring(phase))
		end
		if State.setSongRow then State.setSongRow(title, durText) end
	end
	local songLeft = nil
	if session and type(session.EndTime) == "number" then
		songLeft = session.EndTime - workspace:GetServerTimeNow()
	end
	local canJoinNow = nil
	if pick.kind == "free" and not myChair and phase == "Performing"
		and stateMod.CanJoinNow then
		local okJoin, open = stateMod.CanJoinNow(pick.chair)
		canJoinNow = okJoin == true and open == true
	end
	local decision, decisionWhy = "wait", "off"
	if m.on and target then
		decision, decisionWhy = LOGIC.reserveDecision({
			phase = phase, seatedFamily = seatedFamily, targetFamily = target,
			kind = pick.kind, stayQueued = pick.stayQueued,
			encore = encore, duet = duet, practice = practice,
			audience = myState == "Audience", queuedAny = myNext ~= nil,
			autoServerHop = configState.AutoServerHop,
			songLeft = songLeft, canJoinNow = canJoinNow,
		})
	end
	m.lastGuard = {
		masteryOn = m.on, allTaken = pick.allTaken,
		hopPending = m.hopPendingJob ~= nil,
		seatedTarget = pick.kind == "mine" or pick.kind == "mine-leaving",
		queuedTarget = pick.kind == "queued",
		seatedAny = myChair ~= nil or mySavedChair ~= nil,
		queuedAny = myNext ~= nil,
		audience = myState == "Audience",
		phase = phase, encore = encore, duet = duet, practice = practice,
		autoServerHop = configState.AutoServerHop, manual = false,
	}
	
	
	local banner = m.afkBanner
	if not banner or not banner.Parent then
		banner = nil
		local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui then banner = playerGui:FindFirstChild("AfkBanner", true) end
		m.afkBanner = banner
	end
	local bannerVisible = banner ~= nil and banner.Visible == true
	if m.hopForceArmUntil > 0 and os.clock() > m.hopForceArmUntil then
		m.hopForceArmUntil = 0
		m.hopForceArmWhy = nil
		if State.setHopButtonText then
			State.setHopButtonText("NO SEAT? HOP NOW!")
		end
	end
	
	if m.hopPendingJob and target and m.hopPendingTarget ~= target then
		cancelHopPending("target-change")
	end
	if m.hopPendingJob and not snapshotOnly then
		local pendingState = LOGIC.hopPendingState(m.hopPendingJob,
			m.hopPendingFromJob, m.hopPendingAt, os.clock(), game.JobId)
		if pendingState == "timeout" then
			local job = m.hopPendingJob
			m.hopPendingJob = nil
			m.hopPendingFromJob = nil
			m.hopPendingAt = 0
			m.hopPendingTarget = nil
			m.allTakenSince = nil
			local alreadyTried = false
			for _, triedId in ipairs(configState.TriedJobs) do
				if triedId == job then
					alreadyTried = true
					break
				end
			end
			if not alreadyTried then
				table.insert(configState.TriedJobs, job)
				while #configState.TriedJobs > 50 do
					table.remove(configState.TriedJobs, 1)
				end
			end
			saveConfig(true)
			clearTeleportQueue()
			m.hopFails += 1
			local backoff = LOGIC.backoffSeconds(m.hopFails, 5, 60)
			m.hopBackoffUntil = os.clock() + backoff
		elseif pendingState == "arrived" then
			m.hopPendingJob = nil
			m.hopPendingFromJob = nil
			m.hopPendingAt = 0
			m.hopPendingTarget = nil
			m.hopFails = 0
		end
	end
	local afkTargetChanged = m.prevAfkTarget ~= nil and target ~= nil
		and m.prevAfkTarget ~= target
	if m.on and target then
		local recovery = LOGIC.afkRecovery(m.afkRecovery, m.prevPickKind,
			pick.kind, bannerVisible, encore or duet or practice, afkTargetChanged)
		m.afkRecovery = recovery
	else
		m.afkRecovery = false
	end
	m.prevPickKind = pick.kind
	m.prevAfkTarget = (m.on and target) or nil
	if pick.kind ~= "mine-leaving" or pick.chair ~= m.stayLatchChair then
		m.stayLatchChair = nil
	end
	local seatText = "NONE"
	if pick.kind == "mine" then seatText = pick.chair .. " MINE"
	elseif pick.kind == "mine-leaving" then
		seatText = pick.chair .. (pick.stayQueued and " STAY QUEUED" or " STAY?")
	elseif pick.kind == "queued" then seatText = pick.chair .. " QUEUED"
	elseif pick.kind == "free" then seatText = pick.chair .. " FREE"
	elseif pick.allTaken then seatText = "TAKEN"
	elseif myChair then seatText = myChair .. " OTHER" end
	local status, detail = "OFF", "AUTO MASTERY OFF"
	if m.manualMaxed then
		status, detail = "MAXED", string.upper(configState.MasterySelect) .. " LV100"
	elseif m.complete and (m.on or m.completeHandled) then
		status, detail = "COMPLETE", "ALL FAMILIES LV100"
	elseif m.on and m.hopForceArmUntil > 0 and os.clock() <= m.hopForceArmUntil then
		status = "CLICK AGAIN TO HOP"
		detail = string.upper(tostring(m.hopForceArmWhy)) .. " "
			.. math.max(0, math.ceil(m.hopForceArmUntil - os.clock())) .. "S"
	elseif m.on and m.hopPendingJob then
		status = "HOP PENDING"
		detail = "TELEPORT SENT " .. math.max(0, math.ceil(
			LOGIC.HOP_PENDING_TIMEOUT - (os.clock() - m.hopPendingAt))) .. "S"
	elseif m.on and m.afkRecovery then
		status = "AFK RECOVERY"
		detail = bannerVisible and "BANNER VISIBLE" or ("RESERVE " .. string.upper(decisionWhy))
	elseif m.on then
		if m.hopBusy then status, detail = "HOPPING", "QUIETEST SERVER"
		elseif decision == "none" and pick.kind == "mine" then
			status = phase == "Performing" and "PLAYING" or "SEATED"
			detail = pick.chair .. " " .. desiredDiff:upper()
		elseif decision == "none" then status, detail = "QUEUED", pick.chair .. " NEXT"
		elseif decision == "reserve" then
			status, detail = "RESERVING", pick.chair .. " " .. decisionWhy:upper()
		elseif decision == "hop" then status, detail = "NO SEAT", "ALL TARGET TAKEN"
		elseif decisionWhy == "seat-taken-waiting" then
			status, detail = "SEAT TAKEN", "WAITING"
		elseif encore or duet then status, detail = "ENCORE", "QUIET"
		elseif practice then status, detail = "PRACTICE", "QUIET"
		else status, detail = "WAITING", string.upper(decisionWhy) end
	end
	if m.on and m.pendingRetarget then
		detail = "TARGET NEXT WINDOW " .. desiredDiff:upper()
	elseif m.on and not detail:find(desiredDiff:upper(), 1, true) then
		detail = detail .. " " .. desiredDiff:upper()
	end
	if State.setMasteryInfo then
		State.setMasteryInfo({
			TARGET = LOGIC.masterySelectLabel(configState.MasterySelect, target),
			LEVEL = level .. "/100",
			NEXT = math.floor(into) .. "/" .. math.floor(span) .. " XP",
			SEAT = seatText,
			TOTAL = totalXp .. " XP",
			STATUS = status,
			DETAIL = detail,
			BAR = span > 0 and (into / span) or 0,
		})
	end
	if snapshotOnly then return end
	if m.on and ((m.complete and not m.completeHandled)
		or (m.manualMaxed and not m.maxedHandled)) then
		if m.manualMaxed then m.maxedHandled = true else m.completeHandled = true end
		m.allTakenSince = nil
		State.setMastery(false, false)
		return
	end
	if not m.on or m.complete or m.manualMaxed then
		m.allTakenSince = nil
		return
	end
	
	if configState.MasterySaved and not configState.MasterySaved.Difficulty then
		configState.MasterySaved = LOGIC.completeMasterySaved(configState.MasterySaved, {
			Preset = configState.Preset, AutoPlay = State.autoPlay,
			Difficulty = LOGIC.firstDifficulty(LOGIC.difficultyEntries(
			type(savedSeats) == "table", mySavedEntry, nextEntry, myEntry))
			or settingsDifficulty(),
		})
		saveConfig(true)
	end
	forceFlawless()
	ensureDifficulty(desiredDiff, LOGIC.difficultyEntries(
		type(savedSeats) == "table", mySavedEntry, nextEntry, myEntry), phase,
		myChair ~= nil or myNext ~= nil or mySavedChair ~= nil,
		encore or duet)
	if phase == "Voting" and ballot and not encore and not duet and not practice then
		local intended = pick.chair or myChair
			or (State.modules.Progression.FamilyChair
				and State.modules.Progression.FamilyChair[target])
		doVote(ballot, intended, desiredDiff, profile)
	end
	if decision == "reserve" and pick.chair then
		m.allTakenSince = nil
		doReserve(pick.chair, desiredDiff, decisionWhy)
	elseif decision == "hop" then
		if m.hopPendingJob then
			m.allTakenSince = nil
		elseif not m.allTakenSince then
			m.allTakenSince = os.clock()
		elseif os.clock() - m.allTakenSince >= 3 then
			local ok = LOGIC.hopGuard(m.lastGuard)
			if ok then
				m.allTakenSince = nil
				masteryHop("auto all-target-taken", false)
			else
				m.allTakenSince = os.clock()
			end
		end
	else
		m.allTakenSince = nil
	end
end

task.spawn(loadModules)
table.insert(State.connections, RunService.Heartbeat:Connect(function(dt)
	if not State.alive then return end
	pcall(scheduler, dt)
end))
task.spawn(function()
	while State.alive do
		task.wait(0.5)
		if State.alive and State.evaluateMastery then
			local ok = pcall(State.evaluateMastery, "tick")
			if not ok then  end
		end
	end
end)
if configState.AutoMastery then
	State.setMastery(true, false)
elseif configState.AutoPlay then
	setAutoPlay(true, false)
end

return LOGIC
