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
	FLAWLESS = { Good = 0, Miss = 0, Jitter = 6, Offset = 0 },
	HUMANIZE = { Good = 8, Miss = 0, Jitter = 14, Offset = 0 },
}
LOGIC.PERFECT_WINDOW = 0.05
LOGIC.GOOD_WINDOW = 0.12

local function gapCaps(prevGap, nextGap)
	local earlyCap = type(prevGap) == "number" and math.max(0.02, prevGap * 0.5 - 0.035) or 0.095
	local lateCap = type(nextGap) == "number" and math.max(0.03, nextGap * 0.5 - 0.02) or 0.11
	return math.min(earlyCap, 0.095), math.min(lateCap, 0.11)
end

function LOGIC.goodTarget(gaussSample, sign, offset)
	local magnitude = math.min(0.095, 0.075 + math.abs(tonumber(gaussSample) or 0) * 0.008)
	return (tonumber(sign) or 1) * magnitude + (tonumber(offset) or 0)
end

function LOGIC.presetPlan(preset, params, drift, gaussSample, roll, sign, prevGap, nextGap)
	params = type(params) == "table" and params or LOGIC.PRESETS[preset] or LOGIC.PRESETS.FLAWLESS
	if preset == "FLAWLESS" then
		return "Perfect", LOGIC.targetDelta(drift, gaussSample)
	end
	local goodRate = LOGIC.clamp(params.Good, 0, 30) / 100
	local missRate = LOGIC.clamp(params.Miss, 0, 15) / 100
	local jitter = LOGIC.clamp(params.Jitter, 0, 30) / 1000
	local offset = LOGIC.clamp(params.Offset, -30, 30) / 1000
	local earlyCap, lateCap = gapCaps(prevGap, nextGap)
	local r = tonumber(roll) or 1
	if r < missRate then
		return "Miss", nil
	end
	if r < missRate + goodRate then
		local target = LOGIC.clamp(LOGIC.goodTarget(gaussSample, sign, offset), -earlyCap, lateCap)
		if math.abs(target) <= LOGIC.PERFECT_WINDOW then
			return "Perfect", target
		end
		return "Good", target
	end
	local driftScale = jitter <= 0.006 and 1 or 2.2
	local baseCap = LOGIC.clamp(0.018 + math.max(0, jitter - 0.006) * 3.2, 0.018, 0.042)
	local target = LOGIC.clamp((tonumber(drift) or 0) * driftScale + (tonumber(gaussSample) or 0) * jitter, -baseCap, baseCap) + offset
	target = LOGIC.clamp(target, -earlyCap, lateCap)
	if math.abs(target) > LOGIC.PERFECT_WINDOW then
		return "Good", target
	end
	return "Perfect", target
end

LOGIC.TIER_WEIGHT = { Perfect = 1, Good = 0.6, Miss = 0 }
function LOGIC.targetTier(requiredAvg, roll)
	local avg = LOGIC.clamp(requiredAvg, 0, 1)
	local r = tonumber(roll) or 0
	if avg >= 0.6 then
		return r < (avg - 0.6) / 0.4 and "Perfect" or "Good"
	end
	return r < avg / 0.6 and "Good" or "Miss"
end
function LOGIC.tierTarget(tier, drift, gaussSample, sign, prevGap, nextGap)
	local earlyCap, lateCap = gapCaps(prevGap, nextGap)
	if tier == "Miss" then
		return nil, "Miss"
	end
	local target
	if tier == "Perfect" then
		target = LOGIC.clamp((tonumber(drift) or 0) + (tonumber(gaussSample) or 0) * 0.01, -0.03, 0.03)
	else
		target = LOGIC.goodTarget(gaussSample, sign, 0)
	end
	target = LOGIC.clamp(target, -earlyCap, lateCap)
	if tier == "Good" and math.abs(target) <= LOGIC.PERFECT_WINDOW then
		return target, "Perfect"
	end
	if tier == "Perfect" and math.abs(target) > LOGIC.PERFECT_WINDOW then
		return target, "Good"
	end
	return target, tier
end
function LOGIC.requiredAvg(targetMid, totalJudged, actualWeight, remainingPress)
	if remainingPress <= 0 then return 1 end
	return LOGIC.clamp((targetMid * totalJudged - actualWeight) / remainingPress, 0, 1)
end

function LOGIC.nextDrift(drift, stepSample)
	local d = (tonumber(drift) or 0) + (tonumber(stepSample) or 0) * 0.0025
	if d > 0.008 then d = 0.016 - d end
	if d < -0.008 then d = -0.016 - d end
	return LOGIC.clamp(d, -0.008, 0.008)
end

function LOGIC.clockStep(offset, ema, rawOffset, dt)
	local step = math.min(tonumber(dt) or 1 / 60, 0.1)
	if offset == nil or ema == nil or math.abs(rawOffset - offset) > 0.5 then
		return rawOffset, rawOffset
	end
	ema = ema + (rawOffset - ema) * (1 - math.exp(-step / 0.75))
	local maxMove = step * 0.04
	offset = offset + LOGIC.clamp(ema - offset, -maxMove, maxMove)
	return offset, ema
end

function LOGIC.pressDecision(judged, noteTime, target, lead, lateCap)
	local delta = judged - noteTime
	if delta > (tonumber(lateCap) or 0.17) then
		return "skip-late", delta
	end
	local t = tonumber(target) or 0
	local leadEff = math.min(tonumber(lead) or 0, math.max(0, t + 0.11))
	if judged >= noteTime + t - leadEff then
		return "press", delta
	end
	return "wait", delta
end

function LOGIC.holdReleaseTime(tailTime, jitter)
	return tailTime + 0.04 + LOGIC.clamp(jitter, 0, 0.03)
end

function LOGIC.tapReleaseTime(pressJudgedTime, nextSameLaneTime)
	local desired = pressJudgedTime + 0.06
	if type(nextSameLaneTime) == "number" and desired > nextSameLaneTime - 0.06 then
		desired = nextSameLaneTime - 0.06
	end
	if desired < pressJudgedTime + 0.03 then desired = pressJudgedTime + 0.03 end
	return desired
end

function LOGIC.mergeNotes(mainChart, soloBreaks, soloists, instrument, difficulty)
	local notes = {}
	if type(mainChart) == "table" then
		for _, note in ipairs(mainChart) do
			if type(note) == "table" and type(note.Time) == "number" and type(note.Lane) == "number" then
				table.insert(notes, {
					Time = note.Time, Lane = note.Lane, Length = note.Length or 0, Solo = false,
				})
			end
		end
	end
	if type(soloBreaks) == "table" and type(soloists) == "table" then
		for i, soloBreak in ipairs(soloBreaks) do
			if soloists[i] == instrument and type(soloBreak) == "table"
				and type(soloBreak.Charts) == "table" and type(soloBreak.Charts[instrument]) == "table" then
				local chart = soloBreak.Charts[instrument][difficulty]
				if type(chart) == "table" then
					for _, note in ipairs(chart) do
						if type(note) == "table" and type(note.Time) == "number" and type(note.Lane) == "number" then
							table.insert(notes, {
								Time = note.Time, Lane = note.Lane, Length = note.Length or 0, Solo = true,
							})
						end
					end
				end
			end
		end
	end
	table.sort(notes, function(a, b)
		if a.Time == b.Time then return a.Lane < b.Lane end
		return a.Time < b.Time
	end)
	return notes
end

LOGIC.MASTERY_THRESHOLDS = { 1, 3, 5, 5, 3 }
function LOGIC.masteryNeed(stars, counts)
	stars = math.clamp(math.floor(tonumber(stars) or 0), 0, 5)
	if stars >= 5 then return 0 end
	local have = type(counts) == "table" and tonumber(counts[stars + 1]) or 0
	return math.max(0, LOGIC.MASTERY_THRESHOLDS[stars + 1] - (have or 0))
end
function LOGIC.masteryScore(c)
	if type(c) ~= "table" or c.locked or (tonumber(c.stars) or 0) >= 5 then return nil end
	local score = 0
	if c.mine then score += 20000 end
	if c.free then score += 10000 end
	score -= (tonumber(c.stars) or 0) * 100
	score -= LOGIC.masteryNeed(c.stars, c.counts) * 10
	return score
end
function LOGIC.voteScore(length, notes, repeated)
	local len = tonumber(length) or 999
	local n = tonumber(notes) or 0
	local score = len + n * 0.05
	if n < 20 then score += 5000 end
	if repeated then score += 10000 end
	return score
end
LOGIC.MARQUEE_SPEED = 22
LOGIC.MARQUEE_GAP = 36
LOGIC.MARQUEE_PAUSE = 1
function LOGIC.marqueeOffset(elapsed, textW, clipW)
	textW = tonumber(textW) or 0
	clipW = tonumber(clipW) or 0
	if textW <= clipW or clipW <= 0 then return 0 end
	local speed, gap, pause = LOGIC.MARQUEE_SPEED, LOGIC.MARQUEE_GAP, LOGIC.MARQUEE_PAUSE
	local endOff = textW - clipW
	local cycleDist = textW + gap
	local cycle = pause * 2 + cycleDist / speed
	local t = math.max(0, tonumber(elapsed) or 0) % cycle
	if t < pause then return 0 end
	t -= pause
	local scrollToEnd = endOff / speed
	if t < scrollToEnd then return t * speed end
	t -= scrollToEnd
	if t < pause then return endOff end
	t -= pause
	return math.min(cycleDist, endOff + t * speed)
end
function LOGIC.songDurationText(length)
	if type(length) ~= "number" or length ~= length or length < 0 then return "" end
	return string.format("\u{00B7} %d:%02d", math.floor(length / 60), math.floor(length % 60))
end
function LOGIC.countdownDurationText(totalLength, remaining)
	if type(remaining) ~= "number" or remaining ~= remaining then
		return LOGIC.songDurationText(totalLength)
	end
	local rem = math.max(0, remaining)
	if type(totalLength) == "number" and totalLength >= 0 then
		rem = math.min(rem, totalLength)
	end
	return LOGIC.songDurationText(rem)
end
function LOGIC.masterySongText(title, length)
	local name = tostring(title or "-")
	if name == "" then name = "-" end
	local dur = LOGIC.songDurationText(length)
	if dur == "" then return string.sub(name, 1, 28) end
	local suffix = " " .. dur
	local width = 28 - (#suffix - 1)
	if #name > width then name = string.sub(name, 1, width) end
	return name .. suffix
end
function LOGIC.masteryPickLocked(cands, lockedPage, seatedPage)
	if type(cands) ~= "table" or #cands == 0 then return nil, nil, "complete" end
	local byPage = {}
	for _, c in ipairs(cands) do byPage[c.page] = c end
	local reason = nil
	if lockedPage then
		local locked = byPage[lockedPage]
		if locked and not locked.locked and (tonumber(locked.stars) or 0) < 5 then
			return locked, lockedPage, "locked"
		end
		reason = locked and ((tonumber(locked.stars) or 0) >= 5 and "lock-maxed" or "lock-locked") or "lock-maxed"
		lockedPage = nil
	end
	if seatedPage and byPage[seatedPage] and not byPage[seatedPage].locked and (tonumber(byPage[seatedPage].stars) or 0) < 5 then
		return byPage[seatedPage], seatedPage, reason or "seated-lock"
	end
	local best = nil
	for _, c in ipairs(cands) do
		if c.score ~= nil then
			best = c
			break
		end
	end
	if not best then
		for _, c in ipairs(cands) do
			if (tonumber(c.stars) or 0) < 5 then return c, nil, reason or "locked-only" end
		end
		return cands[1], nil, reason or "complete"
	end
	return best, best.page, reason or "initial"
end
LOGIC.MASTERY_DROPDOWN = {
	X = 10, Y = 68, W = 204, H = 24,
	LabelX = 8, LabelW = 48, ValueX = 58, ValueW = 118,
	ArrowX = 180, ArrowW = 24,
	ListY = 94, ListH = 128, OptionW = 196, OptionH = 24,
	RootH = 380, PageH = 286, HopToggleY = 32, HopY = 248,
}
function LOGIC.validMasterySelect(select, pages)
	if select == "AUTO" then return "AUTO" end
	if type(select) == "string" and type(pages) == "table" then
		for _, page in ipairs(pages) do
			if page == select then return select end
		end
	end
	return "AUTO"
end
function LOGIC.masterySelectLabel(select, target, pages)
	select = LOGIC.validMasterySelect(select, pages)
	if select ~= "AUTO" then return string.upper(select) end
	if target then return "AUTO (" .. string.upper(tostring(target)) .. ")" end
	return "AUTO (ALL MAX)"
end
function LOGIC.masteryOptionRow(name, select, target, starsOf, pages)
	local selected = name == LOGIC.validMasterySelect(select, pages)
	local left = name == "AUTO" and "AUTO" or string.upper(tostring(name))
	if selected then left = "\u{2713} " .. left end
	local right
	if name == "AUTO" then
		right = target and string.upper(tostring(target)) or "ALL MAX"
	else
		local stars = type(starsOf) == "table" and tonumber(starsOf[name]) or 0
		right = math.clamp(math.floor(stars or 0), 0, 5) .. "/5"
	end
	return left, right, selected
end
function LOGIC.hopServersUrl(placeId)
	return "https://games.roblox.com/v1/games/" .. tostring(placeId) .. "/servers/Public?sortOrder=Asc&limit=100"
end
function LOGIC.hopGuard(f)
	f = type(f) == "table" and f or {}
	if not f.on then return false, "mastery-off" end
	if f.pending then return false, "hop-pending" end
	if f.busy then return false, "hop-busy" end
	if f.force then return true, "force" end
	if f.seatedProgress then return false, "seated-progress" end
	if f.freeSeat then return false, "free-seat" end
	if not f.manual and not f.autoHop then return false, "auto-hop-off" end
	if f.backoff then return false, "backoff" end
	return true, "ok"
end
function LOGIC.masteryPickSelect(cands, select, lockedPage, seatedPage, pages)
	select = LOGIC.validMasterySelect(select, pages)
	if select ~= "AUTO" then
		for _, c in ipairs(cands or {}) do
			if c.page == select then return c, select, "manual" end
		end
		return nil, select, "manual-missing"
	end
	return LOGIC.masteryPickLocked(cands, lockedPage, seatedPage)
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

if typeof(game) == "nil" then
	return LOGIC
end

if game.PlaceId ~= 120009540834199 then
	return LOGIC
end
local SELF_PATH = "SAKIZU/Symphony/SymphonyAutoPlay.lua"
local SELF_Q = [=====[local LOGIC = {}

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
	FLAWLESS = { Good = 0, Miss = 0, Jitter = 6, Offset = 0 },
	HUMANIZE = { Good = 8, Miss = 0, Jitter = 14, Offset = 0 },
}
LOGIC.PERFECT_WINDOW = 0.05
LOGIC.GOOD_WINDOW = 0.12

local function gapCaps(prevGap, nextGap)
	local earlyCap = type(prevGap) == "number" and math.max(0.02, prevGap * 0.5 - 0.035) or 0.095
	local lateCap = type(nextGap) == "number" and math.max(0.03, nextGap * 0.5 - 0.02) or 0.11
	return math.min(earlyCap, 0.095), math.min(lateCap, 0.11)
end

function LOGIC.goodTarget(gaussSample, sign, offset)
	local magnitude = math.min(0.095, 0.075 + math.abs(tonumber(gaussSample) or 0) * 0.008)
	return (tonumber(sign) or 1) * magnitude + (tonumber(offset) or 0)
end

function LOGIC.presetPlan(preset, params, drift, gaussSample, roll, sign, prevGap, nextGap)
	params = type(params) == "table" and params or LOGIC.PRESETS[preset] or LOGIC.PRESETS.FLAWLESS
	if preset == "FLAWLESS" then
		return "Perfect", LOGIC.targetDelta(drift, gaussSample)
	end
	local goodRate = LOGIC.clamp(params.Good, 0, 30) / 100
	local missRate = LOGIC.clamp(params.Miss, 0, 15) / 100
	local jitter = LOGIC.clamp(params.Jitter, 0, 30) / 1000
	local offset = LOGIC.clamp(params.Offset, -30, 30) / 1000
	local earlyCap, lateCap = gapCaps(prevGap, nextGap)
	local r = tonumber(roll) or 1
	if r < missRate then
		return "Miss", nil
	end
	if r < missRate + goodRate then
		local target = LOGIC.clamp(LOGIC.goodTarget(gaussSample, sign, offset), -earlyCap, lateCap)
		if math.abs(target) <= LOGIC.PERFECT_WINDOW then
			return "Perfect", target
		end
		return "Good", target
	end
	local driftScale = jitter <= 0.006 and 1 or 2.2
	local baseCap = LOGIC.clamp(0.018 + math.max(0, jitter - 0.006) * 3.2, 0.018, 0.042)
	local target = LOGIC.clamp((tonumber(drift) or 0) * driftScale + (tonumber(gaussSample) or 0) * jitter, -baseCap, baseCap) + offset
	target = LOGIC.clamp(target, -earlyCap, lateCap)
	if math.abs(target) > LOGIC.PERFECT_WINDOW then
		return "Good", target
	end
	return "Perfect", target
end

LOGIC.TIER_WEIGHT = { Perfect = 1, Good = 0.6, Miss = 0 }
function LOGIC.targetTier(requiredAvg, roll)
	local avg = LOGIC.clamp(requiredAvg, 0, 1)
	local r = tonumber(roll) or 0
	if avg >= 0.6 then
		return r < (avg - 0.6) / 0.4 and "Perfect" or "Good"
	end
	return r < avg / 0.6 and "Good" or "Miss"
end
function LOGIC.tierTarget(tier, drift, gaussSample, sign, prevGap, nextGap)
	local earlyCap, lateCap = gapCaps(prevGap, nextGap)
	if tier == "Miss" then
		return nil, "Miss"
	end
	local target
	if tier == "Perfect" then
		target = LOGIC.clamp((tonumber(drift) or 0) + (tonumber(gaussSample) or 0) * 0.01, -0.03, 0.03)
	else
		target = LOGIC.goodTarget(gaussSample, sign, 0)
	end
	target = LOGIC.clamp(target, -earlyCap, lateCap)
	if tier == "Good" and math.abs(target) <= LOGIC.PERFECT_WINDOW then
		return target, "Perfect"
	end
	if tier == "Perfect" and math.abs(target) > LOGIC.PERFECT_WINDOW then
		return target, "Good"
	end
	return target, tier
end
function LOGIC.requiredAvg(targetMid, totalJudged, actualWeight, remainingPress)
	if remainingPress <= 0 then return 1 end
	return LOGIC.clamp((targetMid * totalJudged - actualWeight) / remainingPress, 0, 1)
end

function LOGIC.nextDrift(drift, stepSample)
	local d = (tonumber(drift) or 0) + (tonumber(stepSample) or 0) * 0.0025
	if d > 0.008 then d = 0.016 - d end
	if d < -0.008 then d = -0.016 - d end
	return LOGIC.clamp(d, -0.008, 0.008)
end

function LOGIC.clockStep(offset, ema, rawOffset, dt)
	local step = math.min(tonumber(dt) or 1 / 60, 0.1)
	if offset == nil or ema == nil or math.abs(rawOffset - offset) > 0.5 then
		return rawOffset, rawOffset
	end
	ema = ema + (rawOffset - ema) * (1 - math.exp(-step / 0.75))
	local maxMove = step * 0.04
	offset = offset + LOGIC.clamp(ema - offset, -maxMove, maxMove)
	return offset, ema
end

function LOGIC.pressDecision(judged, noteTime, target, lead, lateCap)
	local delta = judged - noteTime
	if delta > (tonumber(lateCap) or 0.17) then
		return "skip-late", delta
	end
	local t = tonumber(target) or 0
	local leadEff = math.min(tonumber(lead) or 0, math.max(0, t + 0.11))
	if judged >= noteTime + t - leadEff then
		return "press", delta
	end
	return "wait", delta
end

function LOGIC.holdReleaseTime(tailTime, jitter)
	return tailTime + 0.04 + LOGIC.clamp(jitter, 0, 0.03)
end

function LOGIC.tapReleaseTime(pressJudgedTime, nextSameLaneTime)
	local desired = pressJudgedTime + 0.06
	if type(nextSameLaneTime) == "number" and desired > nextSameLaneTime - 0.06 then
		desired = nextSameLaneTime - 0.06
	end
	if desired < pressJudgedTime + 0.03 then desired = pressJudgedTime + 0.03 end
	return desired
end

function LOGIC.mergeNotes(mainChart, soloBreaks, soloists, instrument, difficulty)
	local notes = {}
	if type(mainChart) == "table" then
		for _, note in ipairs(mainChart) do
			if type(note) == "table" and type(note.Time) == "number" and type(note.Lane) == "number" then
				table.insert(notes, {
					Time = note.Time, Lane = note.Lane, Length = note.Length or 0, Solo = false,
				})
			end
		end
	end
	if type(soloBreaks) == "table" and type(soloists) == "table" then
		for i, soloBreak in ipairs(soloBreaks) do
			if soloists[i] == instrument and type(soloBreak) == "table"
				and type(soloBreak.Charts) == "table" and type(soloBreak.Charts[instrument]) == "table" then
				local chart = soloBreak.Charts[instrument][difficulty]
				if type(chart) == "table" then
					for _, note in ipairs(chart) do
						if type(note) == "table" and type(note.Time) == "number" and type(note.Lane) == "number" then
							table.insert(notes, {
								Time = note.Time, Lane = note.Lane, Length = note.Length or 0, Solo = true,
							})
						end
					end
				end
			end
		end
	end
	table.sort(notes, function(a, b)
		if a.Time == b.Time then return a.Lane < b.Lane end
		return a.Time < b.Time
	end)
	return notes
end

LOGIC.MASTERY_THRESHOLDS = { 1, 3, 5, 5, 3 }
function LOGIC.masteryNeed(stars, counts)
	stars = math.clamp(math.floor(tonumber(stars) or 0), 0, 5)
	if stars >= 5 then return 0 end
	local have = type(counts) == "table" and tonumber(counts[stars + 1]) or 0
	return math.max(0, LOGIC.MASTERY_THRESHOLDS[stars + 1] - (have or 0))
end
function LOGIC.masteryScore(c)
	if type(c) ~= "table" or c.locked or (tonumber(c.stars) or 0) >= 5 then return nil end
	local score = 0
	if c.mine then score += 20000 end
	if c.free then score += 10000 end
	score -= (tonumber(c.stars) or 0) * 100
	score -= LOGIC.masteryNeed(c.stars, c.counts) * 10
	return score
end
function LOGIC.voteScore(length, notes, repeated)
	local len = tonumber(length) or 999
	local n = tonumber(notes) or 0
	local score = len + n * 0.05
	if n < 20 then score += 5000 end
	if repeated then score += 10000 end
	return score
end
LOGIC.MARQUEE_SPEED = 22
LOGIC.MARQUEE_GAP = 36
LOGIC.MARQUEE_PAUSE = 1
function LOGIC.marqueeOffset(elapsed, textW, clipW)
	textW = tonumber(textW) or 0
	clipW = tonumber(clipW) or 0
	if textW <= clipW or clipW <= 0 then return 0 end
	local speed, gap, pause = LOGIC.MARQUEE_SPEED, LOGIC.MARQUEE_GAP, LOGIC.MARQUEE_PAUSE
	local endOff = textW - clipW
	local cycleDist = textW + gap
	local cycle = pause * 2 + cycleDist / speed
	local t = math.max(0, tonumber(elapsed) or 0) % cycle
	if t < pause then return 0 end
	t -= pause
	local scrollToEnd = endOff / speed
	if t < scrollToEnd then return t * speed end
	t -= scrollToEnd
	if t < pause then return endOff end
	t -= pause
	return math.min(cycleDist, endOff + t * speed)
end
function LOGIC.songDurationText(length)
	if type(length) ~= "number" or length ~= length or length < 0 then return "" end
	return string.format("\u{00B7} %d:%02d", math.floor(length / 60), math.floor(length % 60))
end
function LOGIC.countdownDurationText(totalLength, remaining)
	if type(remaining) ~= "number" or remaining ~= remaining then
		return LOGIC.songDurationText(totalLength)
	end
	local rem = math.max(0, remaining)
	if type(totalLength) == "number" and totalLength >= 0 then
		rem = math.min(rem, totalLength)
	end
	return LOGIC.songDurationText(rem)
end
function LOGIC.masterySongText(title, length)
	local name = tostring(title or "-")
	if name == "" then name = "-" end
	local dur = LOGIC.songDurationText(length)
	if dur == "" then return string.sub(name, 1, 28) end
	local suffix = " " .. dur
	local width = 28 - (#suffix - 1)
	if #name > width then name = string.sub(name, 1, width) end
	return name .. suffix
end
function LOGIC.masteryPickLocked(cands, lockedPage, seatedPage)
	if type(cands) ~= "table" or #cands == 0 then return nil, nil, "complete" end
	local byPage = {}
	for _, c in ipairs(cands) do byPage[c.page] = c end
	local reason = nil
	if lockedPage then
		local locked = byPage[lockedPage]
		if locked and not locked.locked and (tonumber(locked.stars) or 0) < 5 then
			return locked, lockedPage, "locked"
		end
		reason = locked and ((tonumber(locked.stars) or 0) >= 5 and "lock-maxed" or "lock-locked") or "lock-maxed"
		lockedPage = nil
	end
	if seatedPage and byPage[seatedPage] and not byPage[seatedPage].locked and (tonumber(byPage[seatedPage].stars) or 0) < 5 then
		return byPage[seatedPage], seatedPage, reason or "seated-lock"
	end
	local best = nil
	for _, c in ipairs(cands) do
		if c.score ~= nil then
			best = c
			break
		end
	end
	if not best then
		for _, c in ipairs(cands) do
			if (tonumber(c.stars) or 0) < 5 then return c, nil, reason or "locked-only" end
		end
		return cands[1], nil, reason or "complete"
	end
	return best, best.page, reason or "initial"
end
LOGIC.MASTERY_DROPDOWN = {
	X = 10, Y = 68, W = 204, H = 24,
	LabelX = 8, LabelW = 48, ValueX = 58, ValueW = 118,
	ArrowX = 180, ArrowW = 24,
	ListY = 94, ListH = 128, OptionW = 196, OptionH = 24,
	RootH = 380, PageH = 286, HopToggleY = 32, HopY = 248,
}
function LOGIC.validMasterySelect(select, pages)
	if select == "AUTO" then return "AUTO" end
	if type(select) == "string" and type(pages) == "table" then
		for _, page in ipairs(pages) do
			if page == select then return select end
		end
	end
	return "AUTO"
end
function LOGIC.masterySelectLabel(select, target, pages)
	select = LOGIC.validMasterySelect(select, pages)
	if select ~= "AUTO" then return string.upper(select) end
	if target then return "AUTO (" .. string.upper(tostring(target)) .. ")" end
	return "AUTO (ALL MAX)"
end
function LOGIC.masteryOptionRow(name, select, target, starsOf, pages)
	local selected = name == LOGIC.validMasterySelect(select, pages)
	local left = name == "AUTO" and "AUTO" or string.upper(tostring(name))
	if selected then left = "\u{2713} " .. left end
	local right
	if name == "AUTO" then
		right = target and string.upper(tostring(target)) or "ALL MAX"
	else
		local stars = type(starsOf) == "table" and tonumber(starsOf[name]) or 0
		right = math.clamp(math.floor(stars or 0), 0, 5) .. "/5"
	end
	return left, right, selected
end
function LOGIC.hopServersUrl(placeId)
	return "https://games.roblox.com/v1/games/" .. tostring(placeId) .. "/servers/Public?sortOrder=Asc&limit=100"
end
function LOGIC.hopGuard(f)
	f = type(f) == "table" and f or {}
	if not f.on then return false, "mastery-off" end
	if f.pending then return false, "hop-pending" end
	if f.busy then return false, "hop-busy" end
	if f.force then return true, "force" end
	if f.seatedProgress then return false, "seated-progress" end
	if f.freeSeat then return false, "free-seat" end
	if not f.manual and not f.autoHop then return false, "auto-hop-off" end
	if f.backoff then return false, "backoff" end
	return true, "ok"
end
function LOGIC.masteryPickSelect(cands, select, lockedPage, seatedPage, pages)
	select = LOGIC.validMasterySelect(select, pages)
	if select ~= "AUTO" then
		for _, c in ipairs(cands or {}) do
			if c.page == select then return c, select, "manual" end
		end
		return nil, select, "manual-missing"
	end
	return LOGIC.masteryPickLocked(cands, lockedPage, seatedPage)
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

if typeof(game) == "nil" then
	return LOGIC
end

if game.PlaceId ~= 120009540834199 then
	return LOGIC
end
local SELF_PATH = "SAKIZU/Symphony/SymphonyAutoPlay.lua"
local SELF_Q = __QUINE_LITERAL__
task.spawn(function()
	if not writefile then return end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full = SELF_Q:gsub("__QUINE_LITERAL__", function() return lb .. SELF_Q .. rb end, 1)
	pcall(function()
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then makefolder("SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/Symphony") then makefolder("SAKIZU/Symphony") end
		end
		writefile(SELF_PATH, full)
	end)
end)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_SYMPHONY_V1 and genv.SAKIZU_SYMPHONY_V1.cleanup then
	pcall(genv.SAKIZU_SYMPHONY_V1.cleanup)
end

local DEFAULT_LANE_KEYS = {
	Enum.KeyCode.D,
	Enum.KeyCode.F,
	Enum.KeyCode.J,
	Enum.KeyCode.K,
}

local State = {
	alive = true,
	toggles = { PERFECT = false },
	connections = {},
	modulesReady = false,
	chart = nil,
	rawNotes = nil,
	ptr = 1,
	releases = {},
	laneDown = {},
	tokenSeq = 0,
	frameEma = 1 / 60,
	accuracyLabel = nil,
	targetPlan = nil,
	laneKeys = nil,
	capturedInputs = {},
	callRoute = {},
	refreshLaneKeys = nil,
	onPresetChanged = nil,
	onToggleOn = nil,
	clockOffset = nil,
	clockEma = nil,
	clockMono = -math.huge,
	roundKey = nil,
	startTime = nil,
	instrument = nil,
	difficulty = nil,
	songId = nil,
	songLength = nil,
	mode = nil,
	soloAdded = {},
	stats = nil,
	lastHeartbeatClock = nil,
	laneHoldTail = {},
	vimDown = {},
	chartSeq = 0,
	submittedRound = nil,
	gameThreshold = nil,
	buildSeq = 0,
	autoPlayVisual = nil, masteryVisual = nil, setMastery = nil, masteryHopNow = nil, masteryEvaluate = nil, refreshMasterySelect = nil, setMasterySelect = nil, setHopButtonText = nil, modulesRef = nil,
	mastery = { on = false, target = nil, activeSelect = nil, pageStars = {}, allTakenSince = nil, hopArmUntil = 0, hopPending = nil, hopGen = 0, votedKey = nil, hopBusy = false, hopBackoffUntil = 0, hopFails = 0, waitAudienceSet = false, lastSeatFire = {}, lastPayload = nil, lastSongId = nil, lastSongLen = nil, songFetchSeq = 0, songFetchingId = nil, songFailedId = nil, votedRound = nil, diffLastFire = 0, songDurText = nil, songTitleCache = {} },
}
genv.SAKIZU_SYMPHONY_V1 = State
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local configState = { AutoPlay = false, Preset = "FLAWLESS", Custom = { Good = 8, Miss = 0, Jitter = 14, Offset = 0 }, Target = { Min = 88, Max = 92 }, AutoMastery = false, AutoServerHop = false, MasterySelect = "AUTO", Subtab = "MAIN", MasteryDone = {}, TriedJobs = {}, MasterySaved = nil, MasteryLock = nil }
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
			for key, limit in pairs({ Good = 30, Miss = 15, Jitter = 30 }) do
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
		if type(decoded.AutoMastery) == "boolean" then configState.AutoMastery = decoded.AutoMastery end
		if type(decoded.AutoServerHop) == "boolean" then configState.AutoServerHop = decoded.AutoServerHop end
		if type(decoded.MasterySelect) == "string" and decoded.MasterySelect ~= "" then configState.MasterySelect = decoded.MasterySelect end
		if decoded.Subtab == "MAIN" or decoded.Subtab == "MASTERY" then configState.Subtab = decoded.Subtab end
		if type(decoded.MasteryDone) == "table" then
			for page, songs in pairs(decoded.MasteryDone) do
				if type(page) == "string" and type(songs) == "table" then
					configState.MasteryDone[page] = {}
					for songId, v in pairs(songs) do
						if type(songId) == "string" and v then configState.MasteryDone[page][songId] = true end
					end
				end
			end
		end
		if type(decoded.TriedJobs) == "table" then
			for _, jobId in ipairs(decoded.TriedJobs) do
				if type(jobId) == "string" and #configState.TriedJobs < 50 then table.insert(configState.TriedJobs, jobId) end
			end
		end
		if type(decoded.MasterySaved) == "table" and (decoded.MasterySaved.Preset == "FLAWLESS" or decoded.MasterySaved.Preset == "HUMANIZE" or decoded.MasterySaved.Preset == "CUSTOM" or decoded.MasterySaved.Preset == "SCORE") then
			local savedDiff = decoded.MasterySaved.Difficulty
			if savedDiff ~= "Easy" and savedDiff ~= "Normal" and savedDiff ~= "Extreme" and savedDiff ~= "Ultra" then
				savedDiff = nil
			end
			configState.MasterySaved = { Preset = decoded.MasterySaved.Preset, AutoPlay = decoded.MasterySaved.AutoPlay == true, Difficulty = savedDiff }
		end
		if type(decoded.MasteryLock) == "string" and decoded.MasteryLock ~= "" then
			configState.MasteryLock = decoded.MasteryLock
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
gui.Name = "SAKIZU_SYMPHONY"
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
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	if playerGui and playerGui ~= hosts[1] then
		table.insert(hosts, playerGui)
	end
	for _, host in ipairs(hosts) do
		local old = host:FindFirstChild("SAKIZU_SYMPHONY")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_SYMPHONY")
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
local ROOT_H = 280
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
local mainPage = UI.frame(root, 0, 60, ROOT_W, 184, { BackgroundTransparency = 1 })
local masteryPage = UI.frame(root, 0, 60, ROOT_W, LOGIC.MASTERY_DROPDOWN.PageH, { BackgroundTransparency = 1, Visible = false })
local subtabBtns = {}
local setPage = nil
subtabBtns.MAIN = UI.button(root, 10, 34, 99, 22, { Text = "MAIN", BackgroundColor3 = WHITE, TextColor3 = DARK })
subtabBtns.MASTERY = UI.button(root, 115, 34, 99, 22, { Text = "MASTERY" })
for name, btn in pairs(subtabBtns) do
	btn.Activated:Connect(function() if setPage then setPage(name, true) end end)
end
local vim = nil
pcall(function() vim = game:GetService("VirtualInputManager") end)
local contextActionService = game:GetService("ContextActionService")

local function sendKey(lane, down)
	local key = (State.laneKeys or DEFAULT_LANE_KEYS)[lane]
	local inputState = down and Enum.UserInputState.Begin or Enum.UserInputState.End
	local captured = State.capturedInputs[key]
	if captured and captured.KeyCode ~= key then
		State.capturedInputs[key] = nil
		captured = nil
	end
	if captured and State.callRoute[key] ~= false then
		local ok = pcall(function()
			contextActionService:CallFunction("OrchestraLanes", inputState, captured)
		end)
		if ok then
			if not down and State.vimDown[key] then
				State.vimDown[key] = nil
				if vim then pcall(function() vim:SendKeyEvent(false, key, false, game) end) end
			end
			State.callRoute[key] = true
			return true
		end
		State.callRoute[key] = false
		State.capturedInputs[key] = nil
	end
	if not vim then return false end
	local ok = pcall(function()
		vim:SendKeyEvent(down, key, false, game)
	end)
	if ok then State.vimDown[key] = down or nil end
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
	if isLaneKey and State.capturedInputs[key] ~= input then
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
	if State.autoPlayVisual then
		State.autoPlayVisual(State.toggles.PERFECT, false)
	end
	releaseAll()
	if not State.toggles.PERFECT then
		return
	end
	if State.refreshLaneKeys then State.refreshLaneKeys() end
	if State.onToggleOn then State.onToggleOn() end
end
State.autoPlayVisual = UI.toggle(mainPage, "AUTO PLAY", 6, configState.AutoPlay,
	{ onSet = function(v) setMode(v, true) end })
local dropdownOpen = false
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
local function setDropdown(open)
	dropdownOpen = open == true
	presetArrow.Text = dropdownOpen and "^" or "v"
	if configState.Subtab == "MAIN" then
		root.Size = UDim2.fromOffset(ROOT_W,
			(configState.Preset == "SCORE" and not dropdownOpen) and SCORE_H or ROOT_H)
	end
	fitScale()
	for _, option in ipairs(presetOptions) do
		option.Visible = dropdownOpen
	end
	if presetShadow then presetShadow.Visible = dropdownOpen end
	if not dropdownOpen and refreshSlidersHook then refreshSlidersHook() end
end
presetShadow = UI.frame(mainPage, 14, 72, nil, 120, {
	Size = UDim2.new(1, -20, 0, 120), BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Visible = false, ZIndex = 19 })
for i, name in ipairs({ "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" }) do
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
			local selected = ({ "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" })[j] == name
			other.BackgroundColor3 = selected and ROWHL or HEAD
			presetMarkers[j].Visible = selected
			other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
		end
		setDropdown(false)
		if refreshSlidersHook then refreshSlidersHook() end
		saveConfig(true)
		if State.onPresetChanged then State.onPresetChanged() end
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
	if relX < 8 or relX > 216 or relY < 96 or relY > 250 then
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
		local selected = ({ "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" })[j] == configState.Preset
		other.BackgroundColor3 = selected and ROWHL or HEAD
		presetMarkers[j].Visible = selected
		other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
	end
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
local function makeSetting(label, y, key, minValue, maxValue, format)
	local labelLabel = UI.label(mainPage, label, 10, y, 44, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	local valueLabel = UI.label(mainPage, "", 0, y, 44, 24, {
		Position = UDim2.new(1, -54, 0, y), Size = UDim2.fromOffset(44, 24),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
	local entry = {
		key = key, min = minValue, max = maxValue, format = format,
		labelLabel = labelLabel, valueLabel = valueLabel }
	local params = currentParams()
	local slider = UI.slider(mainPage, 54, y, 112, (params[key] - minValue) / (maxValue - minValue),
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
				configState.Custom = { Good = base.Good, Miss = base.Miss, Jitter = base.Jitter, Offset = base.Offset }
				configState.Preset = "CUSTOM"
				refreshPresetVisual()
				refreshSliders()
			end
			configState.Custom[entry.key] = value
			valueLabel.Text = format(value)
			saveConfig(true)
			if State.onPresetChanged then State.onPresetChanged() end
		end)
	entry.slider = slider
	table.insert(settingSliders, entry)
end
makeSetting("GOOD", 76, "Good", 0, 30, function(v) return v .. "%" end)
makeSetting("MISS", 104, "Miss", 0, 15, function(v) return v .. "%" end)
makeSetting("JITTER", 132, "Jitter", 0, 30, function(v) return v .. "ms" end)
makeSetting("OFFSET", 160, "Offset", -30, 30, function(v) return (v > 0 and "+" or "") .. v .. "ms" end)
local rangeLabel = UI.label(mainPage, "RANGE", 10, 76, 44, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, Visible = false })
local rangeValue = UI.label(mainPage, "", 0, 76, 44, 24, {
	Position = UDim2.new(1, -54, 0, 76), Size = UDim2.fromOffset(44, 24),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, Visible = false })
local rangeSlider = UI.rangeSlider(mainPage, 54, 76, 112,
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
State.masteryVisual = UI.toggle(masteryPage, "AUTO MASTERY", 6, configState.AutoMastery,
	{ onSet = function(v) if State.setMastery then State.setMastery(v, true) end end })
UI.toggle(masteryPage, "AUTO SERVER HOP", LOGIC.MASTERY_DROPDOWN.HopToggleY, configState.AutoServerHop,
	{ onSet = function(v)
		configState.AutoServerHop = v == true
		if not configState.AutoServerHop then State.mastery.allTakenSince = nil end
		saveConfig(true)
		if State.masteryEvaluate then pcall(State.masteryEvaluate, State.mastery.lastPayload) end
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
masteryRow("STARS", 112)
masteryRow("NEXT", 130)
masteryRow("SEAT", 148)
masteryRow("TOTAL", 166)
local masteryBarBg = UI.frame(masteryPage, 10, 186, 204, 4, { BackgroundColor3 = ROWHL })
local masteryBarFill = UI.frame(masteryBarBg, 0, 0, 0, 4, { BackgroundColor3 = WHITE })
UI.label(masteryPage, "SONG", 10, 194, 70, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local songClip = UI.frame(masteryPage, 80, 194, 134, 18, {
	BackgroundTransparency = 1, ClipsDescendants = true })
local songTitleLabel = UI.label(songClip, "-", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE })
local songTitleLabel2 = UI.label(songClip, "", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, Visible = false })
local songDurLabel = UI.label(masteryPage, "", 80, 194, 134, 18, {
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
function State.resetSongMarquee()
	songRow.startClock = os.clock()
	songRow.lastOffset = nil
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
masteryRow("STATUS", 212)
local masteryDetail = UI.label(masteryPage, "", 10, 230, 204, 14, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, TextSize = 10 })
local hopBtn = UI.button(masteryPage, 10, LOGIC.MASTERY_DROPDOWN.HopY, 204, 28, {
	Size = UDim2.new(1, -20, 0, 28), Text = "NO SEAT? HOP NOW!", BackgroundColor3 = HEAD, BorderSizePixel = 0 })
UI.new("UIStroke", hopBtn, { Color = LINE, Thickness = 1 })
State.setHopButtonText = function(text) hopBtn.Text = text end
hopBtn.Activated:Connect(function()
	if State.masteryHopNow then State.masteryHopNow() end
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
		if width(string.sub(text, 1, mid)) <= maxW then lo = mid else hi = mid - 1 end
	end
	return string.sub(text, 1, math.max(1, lo))
end
function State.setMasteryInfo(fields)
	for k, v in pairs(fields) do
		if k == "DETAIL" then
			masteryDetail.Text = fitLabelText(v, 204, 10)
		elseif k == "BAR" then
			masteryBarFill.Size = UDim2.fromOffset(math.floor(204 * math.clamp(tonumber(v) or 0, 0, 1) + 0.5), 4)
		elseif k == "TARGET" then
			if State.refreshMasterySelect then State.refreshMasterySelect() end
		elseif k == "SONG" then
			State.resetSongMarquee()
			State.setSongRow(v, "")
		elseif masteryRows[k] then
			masteryRows[k].Text = fitLabelText(v, 134, 12)
		end
	end
end
function State.setMasteryStatus(status, detail)
	State.setMasteryInfo({ STATUS = status, DETAIL = detail })
end
local masteryDropdownOpen = false
local masterySelectOptions = {}
local masterySelectLefts = {}
local masterySelectRights = {}
local masterySelectList = UI.new("ScrollingFrame", masteryPage, {
	Position = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.X, LOGIC.MASTERY_DROPDOWN.ListY),
	Size = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.W, LOGIC.MASTERY_DROPDOWN.ListH),
	CanvasSize = UDim2.fromOffset(0, 672), ScrollBarThickness = 4,
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Active = true, Visible = false, ZIndex = 30 })
local function masteryPages()
	local pages = State.modulesRef and State.modulesRef.InstrumentMastery
		and State.modulesRef.InstrumentMastery.Pages
	return type(pages) == "table" and pages or {}
end
local function refreshMasterySelect()
	local pages = masteryPages()
	masterySelectLabel.Text = fitLabelText(
		LOGIC.masterySelectLabel(configState.MasterySelect, State.mastery.target, pages), 118, 12)
	for j, option in ipairs(masterySelectOptions) do
		local name = j == 1 and "AUTO" or pages[j - 1]
		option.Visible = name ~= nil
		if name then
			local left, right, selected = LOGIC.masteryOptionRow(name,
				configState.MasterySelect, State.mastery.target, State.mastery.pageStars, pages)
			option.BackgroundColor3 = selected and WHITE or HEAD
			masterySelectLefts[j].Text = fitLabelText(left, 130, 12)
			masterySelectLefts[j].TextColor3 = selected and DARK or WHITE
			masterySelectRights[j].Text = right
			masterySelectRights[j].TextColor3 = selected and DARK or GREY
		end
	end
	masterySelectList.CanvasSize = UDim2.fromOffset(0, (#pages + 1) * LOGIC.MASTERY_DROPDOWN.OptionH)
end
State.refreshMasterySelect = refreshMasterySelect
local function setMasteryDropdown(open)
	masteryDropdownOpen = open == true
	masterySelectList.Visible = masteryDropdownOpen
	masterySelectArrow.Text = masteryDropdownOpen and "^" or "v"
	if masteryDropdownOpen then refreshMasterySelect() end
end
State.setMasteryDropdown = setMasteryDropdown
for i = 1, 28 do
	local option = UI.button(masterySelectList, 0, (i - 1) * LOGIC.MASTERY_DROPDOWN.OptionH,
		LOGIC.MASTERY_DROPDOWN.OptionW, LOGIC.MASTERY_DROPDOWN.OptionH, {
		BackgroundColor3 = HEAD, BorderSizePixel = 0, ZIndex = 31, Active = true })
	local leftLabel = UI.label(option, "", 10, 0, 130, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, ZIndex = 32 })
	local rightLabel = UI.label(option, "", 140, 0, 48, 24, {
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, ZIndex = 32 })
	option.MouseEnter:Connect(function()
		local pages = masteryPages()
		local name = i == 1 and "AUTO" or pages[i - 1]
		if name and configState.MasterySelect ~= name then option.BackgroundColor3 = ROWHL end
	end)
	option.MouseLeave:Connect(function()
		local pages = masteryPages()
		local name = i == 1 and "AUTO" or pages[i - 1]
		option.BackgroundColor3 = name and configState.MasterySelect == name and WHITE or HEAD
	end)
	option.Activated:Connect(function()
		local pages = masteryPages()
		local name = i == 1 and "AUTO" or pages[i - 1]
		if not name then return end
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
	if State.setMasteryDropdown then State.setMasteryDropdown(false) end
	if page == "MASTERY" then
		if dropdownOpen then setDropdown(false) end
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
	if not State.alive then
		return
	end
	if State.mastery.on and State.mastery.waitAudienceSet and State.modulesRef and State.modulesRef.Request then
		pcall(function() State.modulesRef.Request:FireServer("WaitInAudience", false) end)
	end
	State.alive = false
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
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
	if relY >= 32 and relY <= 128 and relX >= 8 and relX <= 216 then
		return
	end
	if dropdownOpen and relY >= 128 and relY <= 250 and relX >= 8 and relX <= 216 then
		return
	end
	if relY >= 134 and relY <= 246 and relX >= 52 and relX <= 168 then
		return
	end
	if configState.Subtab == "MASTERY" and relY >= 128 and relY <= 336 and relX >= 8 and relX <= 216 then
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
if configState.AutoPlay and not configState.AutoMastery then
	setMode(true)
end

local function gauss()
	local u1 = math.max(math.random(), 1e-9)
	local u2 = math.random()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local Modules = { Config = nil, Notation = nil, SongCache = nil, Soloist = nil, InstrumentMastery = nil, StateRemote = nil, Request = nil }
State.modulesRef = Modules
local function smoothServerTime()
	if State.clockOffset == nil then
		State.clockOffset, State.clockEma = LOGIC.clockStep(nil, nil, workspace:GetServerTimeNow() - os.clock(), 1 / 60)
	end
	local now = os.clock() + State.clockOffset
	if now < State.clockMono then
		now = State.clockMono
	end
	State.clockMono = now
	return now
end
table.insert(State.connections, RunService.PreRender:Connect(function(dt)
	State.clockOffset, State.clockEma = LOGIC.clockStep(
		State.clockOffset, State.clockEma, workspace:GetServerTimeNow() - os.clock(), dt)
end))
local function audioOffset()
	local configOffset = Modules.Config and tonumber(Modules.Config.AudioOffset) or 0
	local playerOffset = tonumber(LocalPlayer:GetAttribute("OrchestraAudioOffset")) or 0
	return configOffset + playerOffset / 1000
end
local function judgedNow()
	if not State.startTime then return nil, nil end
	local songTime = smoothServerTime() - State.startTime
	return songTime - audioOffset(), songTime
end
local function judgedAt(startTime)
	local songTime = smoothServerTime() - startTime
	return songTime - audioOffset(), songTime
end

function State.refreshLaneKeys()
	local function setKeys(newKeys)
		local old = State.laneKeys
		if old then
			for lane = 1, 4 do
				if old[lane] ~= newKeys[lane] and State.laneDown[lane] ~= nil then
					releaseLane(lane)
				end
			end
		end
		State.laneKeys = newKeys
	end
	local keys, seen = {}, {}
	local names = nil
	if Modules.Config and type(Modules.Config.ParseLaneKeys) == "function" then
		local ok, parsed = pcall(Modules.Config.ParseLaneKeys, LocalPlayer:GetAttribute("OrchestraLaneKeys"))
		if ok then names = parsed end
	end
	if not names and Modules.Config and type(Modules.Config.LaneKeys) == "table" then
		local okAll = true
		for i = 1, 4 do
			local key = Modules.Config.LaneKeys[i]
			if typeof(key) ~= "EnumItem" or seen[key] then
				okAll = false
				break
			end
			seen[key] = true
			keys[i] = key
		end
		if okAll then
			setKeys(keys)
			return
		end
		keys, seen = {}, {}
	end
	if names then
		local okAll = true
		for i = 1, 4 do
			local ok, key = pcall(function() return Enum.KeyCode[names[i]] end)
			if not ok or typeof(key) ~= "EnumItem" or key == Enum.KeyCode.Unknown or seen[key] then
				okAll = false
				break
			end
			seen[key] = true
			keys[i] = key
		end
		if okAll then
			setKeys(keys)
			return
		end
	end
	setKeys(DEFAULT_LANE_KEYS)
end
table.insert(State.connections, LocalPlayer:GetAttributeChangedSignal("OrchestraLaneKeys"):Connect(function()
	State.refreshLaneKeys()
end))

local function findAccuracyLabel()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local orchestraGui = playerGui and playerGui:FindFirstChild("OrchestraGui")
	local scoreCard = orchestraGui and orchestraGui:FindFirstChild("ScoreCard", true)
	State.accuracyLabel = scoreCard and scoreCard:FindFirstChild("Accuracy") or nil
	return State.accuracyLabel
end
local function labelAccuracy()
	if not State.accuracyLabel or not State.accuracyLabel.Parent then
		findAccuracyLabel()
	end
	if State.accuracyLabel then
		local acc = tonumber((State.accuracyLabel.Text or ""):match("([%d%.]+)"))
		if acc then return acc / 100 end
	end
	return nil
end

local function assignTargets(notes, mode)
	local nextSameLane = {}
	for i = #notes, 1, -1 do
		notes[i].NextSameLaneTime = nextSameLane[notes[i].Lane]
		nextSameLane[notes[i].Lane] = notes[i].Time
	end
	local prevSameLane = {}
	for _, note in ipairs(notes) do
		note.PrevSameLaneTime = prevSameLane[note.Lane]
		prevSameLane[note.Lane] = note.Time
	end
	local drift = 0
	local params = (configState.Preset == "CUSTOM" or configState.Preset == "SCORE")
		and configState.Custom or LOGIC.PRESETS[configState.Preset]
	for _, note in ipairs(notes) do
		drift = LOGIC.nextDrift(drift, gauss())
		local keep = note.Done or (mode == "adopt" and note.Assigned)
		if not keep then
			note.Drift = drift
			note.TargetDelta = nil
			note.TargetWeight = nil
			note.MissTier = false
			note.Assigned = false
			if configState.Preset ~= "SCORE" then
				local prevGap = note.PrevSameLaneTime and (note.Time - note.PrevSameLaneTime) or nil
				local nextGap = note.NextSameLaneTime and (note.NextSameLaneTime - note.Time) or nil
				local tier, target = LOGIC.presetPlan(configState.Preset, params, drift, gauss(),
					math.random(), math.random() < 0.5 and -1 or 1, prevGap, nextGap)
				note.MissTier = tier == "Miss"
				note.TargetDelta = target
				note.TargetWeight = LOGIC.TIER_WEIGHT[tier]
				note.Assigned = true
			end
		end
	end
end

local function recomputePlan(notes)
	local done, remaining, expected, projected = 0, 0, 0, 0
	for _, note in ipairs(notes) do
		if note.Done then
			done += 1
			expected += note.ActualWeight or 0
		elseif note.Assigned then
			projected += note.TargetWeight or 0
		else
			remaining += 1
		end
	end
	State.targetPlan = {
		total = #notes, done = done, remaining = remaining,
		expectedWeight = expected, projectedWeight = expected + projected,
	}
end

local function buildQueue(rawNotes, opts)
	opts = opts or {}
	local mode = opts.mode or "fresh"
	local gameThreshold = opts.gameThreshold
	if gameThreshold == nil then gameThreshold = State.gameThreshold or -math.huge end
	local oldByKey = {}
	if mode ~= "fresh" and State.chart then
		for _, note in ipairs(State.chart) do
			local key = string.format("%.4f|%d|%.4f|%s", note.Time, note.Lane, note.Length or 0, tostring(note.Solo))
			oldByKey[key] = oldByKey[key] or {}
			table.insert(oldByKey[key], note)
		end
	end
	local notes = {}
	for _, raw in ipairs(rawNotes) do
		if raw.Time >= gameThreshold then
			local key = string.format("%.4f|%d|%.4f|%s", raw.Time, raw.Lane, raw.Length or 0, tostring(raw.Solo == true))
			local bucket = oldByKey[key]
			local note = bucket and table.remove(bucket, 1) or nil
			if not note then
				note = { Time = raw.Time, Lane = raw.Lane, Length = raw.Length or 0,
					Solo = raw.Solo == true, Done = false, Assigned = false }
			end
			table.insert(notes, note)
		end
	end
	assignTargets(notes, mode)
	if mode == "fresh" and opts.judged and opts.judged > 0.5 then
		local acc = labelAccuracy()
		for _, note in ipairs(notes) do
			if note.Time < opts.judged - 0.17 then
				note.Done = true
				note.Assigned = false
				note.ActualWeight = acc or 1
			end
		end
	end
	recomputePlan(notes)
	State.chart = notes
	State.ptr = 1
	while State.ptr <= #notes and notes[State.ptr].Done do State.ptr += 1 end
	if mode == "fresh" then
		State.stats = { missTier = 0, skipLate = 0 }
	end
	return notes
end

local function clearChart()
	if State.mastery.on and State.mode == "main" and State.instrument and State.songId and State.stats
		and Modules.InstrumentMastery and State.difficulty ~= "Easy" then
		local page = Modules.InstrumentMastery.PageOf(State.instrument)
		local acc = labelAccuracy()
		if page and State.stats.missTier == 0 and State.stats.skipLate == 0 and acc and acc >= 0.95 then
			configState.MasteryDone[page] = configState.MasteryDone[page] or {}
			if not configState.MasteryDone[page][State.songId] then
				configState.MasteryDone[page][State.songId] = true
				saveConfig(true)
			end
		end
	end
	State.chartSeq += 1
	State.laneHoldTail = {}
	releaseAll()
	State.chart = nil
	State.rawNotes = nil
	State.targetPlan = nil
	State.roundKey = nil
	State.startTime = nil
	State.instrument = nil
	State.difficulty = nil
	State.songId = nil
	State.songLength = nil
	State.mode = nil
	State.soloAdded = {}
	State.stats = nil
end

local function getSong(songId)
	if not Modules.Notation or not Modules.SongCache then return nil end
	local ok, song = pcall(function()
		return Modules.Notation.Current(songId, Modules.SongCache.Get(songId, 30))
	end)
	if not ok or type(song) ~= "table" or type(song.Charts) ~= "table" then
		return nil
	end
	return song
end

local function setChart(song, songId, instrument, difficulty, soloists, startTime, mode, roundKey, gameThreshold, soloFilter)
	local chartForInstrument = song.Charts[instrument]
	if type(chartForInstrument) ~= "table" then return false end
	if type(chartForInstrument[difficulty]) ~= "table" then
		difficulty = "Normal"
	end
	if type(chartForInstrument[difficulty]) ~= "table" then return false end
	local raw = LOGIC.mergeNotes(chartForInstrument[difficulty], song.SoloBreaks, soloists, instrument, difficulty)
	if soloFilter then
		local filtered = {}
		for _, note in ipairs(raw) do
			if note.Solo and note.Time >= soloFilter.from and note.Time <= soloFilter.to then
				table.insert(filtered, note)
			end
		end
		raw = filtered
	end
	State.rawNotes = raw
	State.startTime = startTime
	State.instrument = instrument
	State.difficulty = difficulty
	State.songId = songId
	State.songLength = tonumber(song.Length)
	State.mode = mode
	State.roundKey = roundKey
	State.soloAdded = {}
	if type(soloists) == "table" then
		for i, soloist in ipairs(soloists) do
			if soloist == instrument then
				State.soloAdded[i] = true
			end
		end
	end
	State.gameThreshold = gameThreshold or -math.huge
	local judgedAtBuild = judgedAt(startTime)
	buildQueue(raw, { mode = "fresh", gameThreshold = State.gameThreshold, judged = judgedAtBuild })
	State.refreshLaneKeys()
	findAccuracyLabel()
	return true
end

local lastSyncClock = -math.huge
local function requestSync()
	if not Modules.Request or os.clock() - lastSyncClock < 2 then return end
	lastSyncClock = os.clock()
	pcall(function() Modules.Request:FireServer("Sync") end)
end

local function applySkipThreshold(judged)
	if not State.chart then return end
	local acc = labelAccuracy()
	for _, note in ipairs(State.chart) do
		if not note.Done and note.Time < judged - 0.17 then
			note.Done = true
			note.Assigned = false
			note.ActualWeight = acc or 0
		end
	end
	recomputePlan(State.chart)
end

State.onToggleOn = function()
	local judged = judgedNow()
	if judged and State.chart then
		applySkipThreshold(judged)
	elseif State.modulesReady and not State.chart then
		requestSync()
	end
end

local presetRebuildSeq = 0
State.onPresetChanged = function()
	if not State.chart or not State.rawNotes then return end
	presetRebuildSeq += 1
	local seq = presetRebuildSeq
	task.delay(0.25, function()
		if not State.alive or seq ~= presetRebuildSeq then return end
		if not State.chart or not State.rawNotes then return end
		buildQueue(State.rawNotes, { mode = "retarget" })
	end)
end


local seatLossRoundKey = nil
local function buildMain(payload, isRejoin)
	local instrument = nil
	for part, userId in pairs(payload.Seats or {}) do
		if userId == LocalPlayer.UserId then
			instrument = part
		end
	end
	if not instrument or type(payload.StartTime) ~= "number" or not payload.SongId then
		return false
	end
	State.buildSeq += 1
	local buildToken = State.buildSeq
	local seqAtStart = State.chartSeq
	local song = getSong(payload.SongId)
	if not song or not State.alive or seqAtStart ~= State.chartSeq then return false end
	if buildToken ~= State.buildSeq then return false end
	if State.mode == "practice" and State.chart then return false end
	if payload.Seats and payload.Seats.Soloist and payload.SoloistInstrument and Modules.Soloist then
		pcall(Modules.Soloist.Apply, song, payload.SoloistInstrument)
	end
	local difficulty = payload.Difficulty and payload.Difficulty[instrument] or "Normal"
	local _, songTime = judgedAt(payload.StartTime)
	local joinedAt = payload.JoinedAt and tonumber(payload.JoinedAt[instrument]) or nil
	local gameThreshold = joinedAt or -math.huge
	if isRejoin then
		gameThreshold = math.max(songTime, gameThreshold)
		if State.submittedRound ~= nil and State.submittedRound == payload.Round then
			local chart = song.Charts[instrument] and song.Charts[instrument][difficulty]
			local hasFuture = false
			if type(chart) == "table" then
				for _, note in ipairs(chart) do
					if type(note.Time) == "number" and note.Time > songTime + 3 then
						hasFuture = true
						break
					end
				end
			end
			if not hasFuture then
				return false
			end
		end
	end
	return setChart(song, payload.SongId, instrument, difficulty, payload.Soloists or {},
		payload.StartTime, "main", payload.Round, gameThreshold, nil)
end

local function adoptSolo(payload)
	if not State.chart or State.mode ~= "main" or not State.rawNotes then return end
	local instrument = State.instrument
	local difficulty = payload.Difficulty and payload.Difficulty[instrument] or State.difficulty or "Normal"
	State.buildSeq += 1
	local buildToken = State.buildSeq
	local seqAtStart = State.chartSeq
	local roundAtStart = State.roundKey
	local song = getSong(State.songId)
	if not song or not State.alive or seqAtStart ~= State.chartSeq then return end
	if buildToken ~= State.buildSeq then return end
	if State.mode ~= "main" or State.roundKey ~= roundAtStart or not State.rawNotes then return end
	local added = 0
	for i, soloBreak in ipairs(song.SoloBreaks or {}) do
		if payload.Soloists and payload.Soloists[i] == instrument and not State.soloAdded[i] then
			State.soloAdded[i] = true
			local chart = soloBreak.Charts and soloBreak.Charts[instrument]
				and soloBreak.Charts[instrument][difficulty]
			if type(chart) == "table" then
				for _, note in ipairs(chart) do
					if type(note.Time) == "number" and type(note.Lane) == "number" then
						table.insert(State.rawNotes, {
							Time = note.Time, Lane = note.Lane, Length = note.Length or 0, Solo = true,
						})
						added += 1
					end
				end
			end
		end
	end
	if added > 0 then
		table.sort(State.rawNotes, function(a, b)
			if a.Time == b.Time then return a.Lane < b.Lane end
			return a.Time < b.Time
		end)
		buildQueue(State.rawNotes, { mode = "adopt" })
	end
end


local function masteryFire(op, arg)
	if not Modules.Request then return false end
	local ok = pcall(function() Modules.Request:FireServer(op, arg) end)
	return ok
end
local function setWaitAudience(on)
	if State.mastery.waitAudienceSet == on then return end
	if masteryFire("WaitInAudience", on) then State.mastery.waitAudienceSet = on end
end
local function ensureDifficulty(target)
	if LocalPlayer:GetAttribute("OrchestraDifficulty") == target then return true end
	if not Modules.Request then
		if os.clock() - State.mastery.diffLastFire >= 3 then
			State.mastery.diffLastFire = os.clock()
		end
		return false
	end
	if os.clock() - State.mastery.diffLastFire < 3 then return false end
	State.mastery.diffLastFire = os.clock()
	LocalPlayer:SetAttribute("OrchestraDifficulty", target)
	local ok = masteryFire("SetMyDifficulty", target)
	return ok
end
local function ensureUltraDifficulty()
	return ensureDifficulty("Ultra")
end
local function forceFlawless()
	if configState.Preset ~= "FLAWLESS" then
		configState.Preset = "FLAWLESS"
		refreshPresetVisual()
		refreshSliders()
		if State.onPresetChanged then State.onPresetChanged() end
	end
	if not State.toggles.PERFECT then
		setMode(true)
	end
end
local function masteryProgress()
	if not Modules.InstrumentMastery then return nil end
	local ok, decoded = pcall(Modules.InstrumentMastery.Decode, LocalPlayer:GetAttribute("OrchestraInstMastery"))
	if not ok or type(decoded) ~= "table" then return nil end
	return decoded
end
local MASTERY_NEXT = { "D x1", "B x3", "A x5", "S x5", "FC x3" }
local MASTERY_NEXT_NEED = { 1, 3, 5, 5, 3 }
local function masteryStarsText(stars)
	stars = math.clamp(math.floor(tonumber(stars) or 0), 0, 5)
	return string.rep("\u{2605}", stars) .. string.rep("\u{2606}", 5 - stars) .. " " .. stars .. "/5"
end
local function masteryNextText(cand)
	local idx = (cand.stars or 0) + 1
	if idx > 5 then return "-" end
	local count = cand.counts and tonumber(cand.counts[idx]) or 0
	return MASTERY_NEXT[idx] .. " \u{00B7} " .. count .. "/" .. MASTERY_NEXT_NEED[idx]
end
local function masteryTotalInfo()
	local progress = masteryProgress()
	local pages = Modules.InstrumentMastery and Modules.InstrumentMastery.Pages or {}
	local total, maxTotal = 0, #pages * 5
	if progress then
		for _, page in ipairs(pages) do
			local e = progress[page]
			total += math.clamp(tonumber(e and e.Stars) or 0, 0, 5)
		end
	end
	return total, maxTotal
end
local function masteryInfoFor(cand, seatText, status, detail)
	local total, maxTotal = masteryTotalInfo()
	State.setMasteryInfo({
		TARGET = cand and cand.page or nil,
		LEVEL = cand and (math.clamp(math.floor(tonumber(cand.stars) or 0), 0, 5) .. "/5") or "-",
		STARS = cand and masteryStarsText(cand.stars) or "-",
		NEXT = cand and masteryNextText(cand) or "-",
		SEAT = seatText or "-",
		TOTAL = maxTotal > 0 and (total .. "/" .. maxTotal) or "-",
		BAR = maxTotal > 0 and total / maxTotal or 0,
		STATUS = status, DETAIL = detail,
	})
end
local function songTitleFor(songId)
	local m = State.mastery
	if not songId then return "-" end
	local cached = m.songTitleCache[songId]
	if cached then return cached end
	local title = nil
	if Modules.SongCache and Modules.SongCache.Info then
		local ok, t = pcall(Modules.SongCache.Info, songId)
		if ok and type(t) == "string" and t ~= "" then title = t end
	end
	title = title or tostring(songId)
	if title ~= songId then m.songTitleCache[songId] = title end
	return title
end
local function setMasterySong(songId, length)
	local m = State.mastery
	m.songFetchSeq += 1
	m.songFetchingId, m.songFailedId = nil, nil
	m.lastSongId = songId
	m.lastSongLen = type(length) == "number" and length or nil
	local title = songTitleFor(songId)
	local dur = LOGIC.songDurationText(m.lastSongLen)
	m.songDurText = dur
	State.resetSongMarquee()
	State.setSongRow(title, dur)
end
local function updateMasterySong(payload)
	local m = State.mastery
	if not payload or not payload.SongId then return end
	if payload.Phase ~= "Playing" and payload.Phase ~= "Lobby" then return end
	if payload.Phase == "Lobby" and m.votedRound ~= nil and m.votedRound == payload.Round and m.lastSongId ~= nil then
		return
	end
	if payload.Phase == "Playing" then m.votedRound = nil end
	local songId = payload.SongId
	if m.lastSongId == songId and m.lastSongLen ~= nil then
		return
	end
	if m.songFetchingId == songId or m.songFailedId == songId then return end
	m.lastSongId, m.lastSongLen = songId, nil
	local title = songTitleFor(songId)
	m.songDurText = ""
	State.resetSongMarquee()
	State.setSongRow(title, "")
	if not Modules.Notation or not Modules.SongCache then return end
	m.songFetchSeq += 1
	local seq = m.songFetchSeq
	m.songFetchingId = songId
	task.spawn(function()
		local song = getSong(songId)
		if m.songFetchingId == songId then m.songFetchingId = nil end
		if not State.alive or not m.on or m.songFetchSeq ~= seq or m.lastSongId ~= songId then return end
		if song and type(song.Length) == "number" then
			setMasterySong(songId, song.Length)
		else
			m.songFailedId = songId
		end
	end)
end
task.spawn(function()
	while State.alive do
		task.wait(0.3)
		local m = State.mastery
		if m.on and m.lastSongId then
			local payload = m.lastPayload
			local dur
			if m.lastSongLen and payload and payload.Phase == "Playing" and State.startTime
				and State.songId == m.lastSongId then
				local remaining = m.lastSongLen - (smoothServerTime() - State.startTime)
				dur = LOGIC.countdownDurationText(m.lastSongLen, remaining)
			else
				dur = LOGIC.songDurationText(m.lastSongLen)
			end
			if m.songDurText ~= dur then
				m.songDurText = dur
				State.setSongDuration(dur)
			end
		end
	end
end)
local function masteryCandidates(payload)
	local progress = masteryProgress()
	if not progress or not Modules.Config or not Modules.InstrumentMastery then return nil end
	local claimed = payload and payload.Claimed or {}
	local seatsByPage = {}
	for _, inst in ipairs(Modules.Config.PartOrder or {}) do
		local page = Modules.InstrumentMastery.PageOf(inst)
		if page then
			seatsByPage[page] = seatsByPage[page] or {}
			table.insert(seatsByPage[page], inst)
		end
	end
	local out = {}
	for _, page in ipairs(Modules.InstrumentMastery.Pages or {}) do
		local entry = progress[page] or { Stars = 0, Counts = { 0, 0, 0, 0, 0 } }
		local stars = tonumber(entry.Stars) or 0
		State.mastery.pageStars[page] = math.clamp(math.floor(stars), 0, 5)
		do
			local bestSeat, bestKind = nil, nil
			for _, seat in ipairs(seatsByPage[page] or { page }) do
				local locked = Modules.Config.LockedFor(seat, LocalPlayer)
				local holder = claimed[seat]
				if holder and holder > 0 and not Players:GetPlayerByUserId(holder) then holder = nil end
				local kind = nil
				if holder == LocalPlayer.UserId then kind = "mine"
				elseif not holder and not locked then kind = "free" end
				if kind == "mine" then bestSeat, bestKind = seat, kind
					break end
				if kind == "free" and (not bestSeat or seat == page) then bestSeat, bestKind = seat, kind end
			end
			local cand = { page = page, stars = stars, counts = entry.Counts,
				seat = bestSeat, mine = bestKind == "mine", free = bestKind == "free",
				locked = bestSeat == nil and Modules.Config.LockedFor(page, LocalPlayer) ~= nil }
			cand.score = LOGIC.masteryScore(cand)
			cand.need = LOGIC.masteryNeed(stars, entry.Counts)
			table.insert(out, cand)
		end
	end
	table.sort(out, function(a, b)
		local sa, sb = a.score or -1e9, b.score or -1e9
		if sa == sb then return a.page < b.page end
		return sa > sb
	end)
	return out
end
local function masteryVote(payload, cand)
	if not cand or not payload or type(payload.VoteOptions) ~= "table" or #payload.VoteOptions == 0 then return end
	if payload.Phase ~= "Lobby" and payload.Phase ~= "Results" then return end
	local voteRound = payload.Round
	local key = tostring(voteRound) .. "|" .. table.concat(payload.VoteOptions, ",") .. "|" .. cand.page
	if State.mastery.votedKey == key then return end
	State.mastery.votedKey = key
	task.spawn(function()
		local best, bestScore, bestLen = nil, math.huge, nil
		for _, songId in ipairs(payload.VoteOptions) do
			if not State.mastery.on or not State.alive then return end
			local song = getSong(songId)
			local notes = 0
			if song and song.Charts then
				local chart = song.Charts[cand.seat or cand.page] or song.Charts[cand.page]
				if type(chart) == "table" and type(chart.Ultra) == "table" then notes = #chart.Ultra elseif type(chart) == "table" and type(chart.Normal) == "table" then notes = #chart.Normal end
			end
			local repeated = configState.MasteryDone[cand.page] and configState.MasteryDone[cand.page][songId] == true
			local score = LOGIC.voteScore(song and song.Length, notes, repeated)
			if score < bestScore then best, bestScore, bestLen = songId, score, song and song.Length end
		end
		if best and State.mastery.on then
			local latest = State.mastery.lastPayload
			if latest and latest.Round == voteRound and (latest.Phase == "Lobby" or latest.Phase == "Results") then
				masteryFire("Vote", best)
				State.mastery.votedRound = voteRound
				setMasterySong(best, bestLen)
				State.setMasteryInfo({ STATUS = "VOTED", DETAIL = LOGIC.masterySongText(songTitleFor(best), bestLen) })
			else
				if State.mastery.votedKey == key then State.mastery.votedKey = nil end
			end
		end
	end)
end
local function clearQueued()
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
end
local function masteryHop(reason, manual, force)
	local m = State.mastery
	local guardOk = LOGIC.hopGuard({ on = m.on, pending = m.hopPending ~= nil,
		busy = m.hopBusy, force = force, manual = manual,
		autoHop = configState.AutoServerHop, backoff = os.clock() < m.hopBackoffUntil })
	if not guardOk then return false end
	m.hopBusy = true
	m.hopGen += 1
	local gen = m.hopGen
	task.spawn(function()
		local function fail(msg)
			if gen ~= m.hopGen then return end
			m.hopFails += 1
			local backoff = math.min(60, 5 * 2 ^ math.min(m.hopFails - 1, 4))
			m.hopBackoffUntil = os.clock() + backoff
			m.hopBusy = false
			m.hopPending = nil
			clearQueued()
			State.setMasteryInfo({ SEAT = "TAKEN", STATUS = "HOP FAILED " .. backoff .. "s", DETAIL = msg })
		end
		State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOPPING", DETAIL = reason })
		local url = LOGIC.hopServersUrl(game.PlaceId)
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if not ok or type(body) ~= "string" then
			fail("HttpGet failed")
			return
		end
		local okJson, decoded = pcall(function() return HttpService:JSONDecode(body) end)
		if not okJson or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
			fail("Server list unavailable")
			return
		end
		local cands = LOGIC.hopCandidates(decoded.data, game.JobId, configState.TriedJobs)
		if #cands == 0 then
			configState.TriedJobs = {}
			saveConfig(true)
			fail("No quiet server, tried reset")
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
		for _, srv in ipairs(cands) do
			if gen ~= m.hopGen or not m.on or not State.alive then
				clearQueued()
				m.hopBusy = false
				m.hopPending = nil
				return
			end
			local freshOk = LOGIC.hopGuard({ on = m.on, pending = false,
				busy = false, force = force, manual = manual,
				autoHop = configState.AutoServerHop, backoff = false })
			if not freshOk then
				clearQueued()
				m.hopBusy = false
				return
			end
			table.insert(configState.TriedJobs, srv.id)
			while #configState.TriedJobs > 50 do table.remove(configState.TriedJobs, 1) end
			saveConfig(true)
			local teleportService = game:GetService("TeleportService")
			local sent = false
			local okAsync, resAsync = pcall(function()
				local opts = Instance.new("TeleportOptions")
				opts.ServerInstanceId = srv.id
				return teleportService:TeleportAsync(game.PlaceId, { LocalPlayer }, opts)
			end)
			if okAsync and not (type(resAsync) == "table" and resAsync.Success == false) then
				sent = true
			else
				sent = pcall(function()
					teleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
				end)
			end
			if sent then
				m.hopPending = { jobId = game.JobId, targetJob = srv.id, at = os.clock() }
				m.hopBusy = false
				State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOP PENDING", DETAIL = "Teleport sent" })
				return
			end
			task.wait(2)
		end
		fail("All candidates exhausted")
	end)
	return true
end
function State.masteryHopNow()
	local m = State.mastery
	if not m.on then
		State.setMasteryStatus("OFF", "Turn AUTO MASTERY on first")
		return
	end
	if m.hopPending then
		State.setMasteryStatus("HOP PENDING", "Teleport already sent")
		return
	end
	if m.hopBusy then
		State.setMasteryStatus("HOPPING", "Hop already running")
		return
	end
	local payload = m.lastPayload
	local seatedProgress = false
	local freeSeat = false
	if payload then
		local cands = masteryCandidates(payload)
		local seatedPage = nil
		for part, userId in pairs(payload.Seats or {}) do
			if userId == LocalPlayer.UserId and Modules.InstrumentMastery then
				seatedPage = Modules.InstrumentMastery.PageOf(part)
			end
		end
		if cands then
			for _, c in ipairs(cands) do
				if seatedPage and c.page == seatedPage and c.stars < 5 and not c.locked then
					seatedProgress = true
				end
				if m.target and c.page == m.target and (c.mine or c.free) then
					freeSeat = true
				end
			end
		end
	end
	local bypassable = seatedProgress or freeSeat or os.clock() < m.hopBackoffUntil
	if bypassable and os.clock() >= m.hopArmUntil then
		m.hopArmUntil = os.clock() + 3
		if State.setHopButtonText then State.setHopButtonText("CLICK AGAIN TO HOP") end
		State.setMasteryStatus("CLICK AGAIN TO HOP", seatedProgress and "Progress seat" or freeSeat and "Seat is free" or "Hop backoff")
		task.delay(3, function()
			if State.alive and os.clock() >= m.hopArmUntil and State.setHopButtonText then
				State.setHopButtonText("NO SEAT? HOP NOW!")
			end
		end)
		return
	end
	local force = bypassable and os.clock() < m.hopArmUntil
	m.hopArmUntil = 0
	if State.setHopButtonText then State.setHopButtonText("NO SEAT? HOP NOW!") end
	masteryHop("manual HOP NOW", true, force)
end
function State.setMasterySelect(name)
	local m = State.mastery
	m.allTakenSince = nil
	m.hopArmUntil = 0
	if m.hopPending then
		m.hopPending = nil
		clearQueued()
	end
	local payload = m.lastPayload
	local playingProgress = false
	if m.on and payload and payload.Phase == "Playing" and State.instrument
		and Modules.InstrumentMastery then
		local page = Modules.InstrumentMastery.PageOf(State.instrument)
		if page and (m.pageStars[page] or 0) < 5 then playingProgress = true end
	end
	if not playingProgress then
		m.activeSelect = name
		if name ~= "AUTO" then
			configState.MasteryLock = name
			saveConfig(true)
		end
	end
	if State.refreshMasterySelect then State.refreshMasterySelect() end
	if m.on and State.masteryEvaluate then State.masteryEvaluate(m.lastPayload) end
end
function State.masteryEvaluate(payload)
	local m = State.mastery
	if not m.on or not State.alive then return end
	if payload then m.lastPayload = payload end
	payload = payload or m.lastPayload
	forceFlawless()
	ensureUltraDifficulty()
	if m.hopPending then
		if game.JobId ~= m.hopPending.jobId then
			m.hopPending = nil
		elseif os.clock() - m.hopPending.at >= 20 then
			m.hopPending = nil
			clearQueued()
			m.hopFails += 1
			local backoff = math.min(60, 5 * 2 ^ math.min(m.hopFails - 1, 4))
			m.hopBackoffUntil = os.clock() + backoff
			State.setMasteryInfo({ STATUS = "HOP FAILED " .. backoff .. "s", DETAIL = "Teleport timed out" })
		else
			local left = math.ceil(20 - (os.clock() - m.hopPending.at))
			State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOP PENDING", DETAIL = "Teleport sent " .. left .. "s" })
			return
		end
	end
	if not payload then
		State.resetSongMarquee()
		State.setMasteryInfo({ LEVEL = "-", STARS = "-", NEXT = "-", SEAT = "-", SONG = "-", STATUS = "WAITING", DETAIL = "State sync..." })
		requestSync()
		return
	end
	updateMasterySong(payload)
	local cands = masteryCandidates(payload)
	if not cands then
		State.resetSongMarquee()
		State.setMasteryInfo({ LEVEL = "-", STARS = "-", NEXT = "-", SEAT = "-", SONG = "-", STATUS = "WAITING", DETAIL = "Modules..." })
		return
	end
	local pages = Modules.InstrumentMastery.Pages or {}
	local select = LOGIC.validMasterySelect(configState.MasterySelect, pages)
	if select ~= configState.MasterySelect then
		configState.MasterySelect = select
		saveConfig(true)
	end
	local seatedPage = nil
	for part, userId in pairs(payload.Seats or {}) do
		if userId == LocalPlayer.UserId and Modules.InstrumentMastery then
			seatedPage = Modules.InstrumentMastery.PageOf(part)
		end
	end
	local seatedProgress = false
	if seatedPage then
		for _, c in ipairs(cands) do
			if c.page == seatedPage and c.stars < 5 and not c.locked then seatedProgress = true end
		end
	end
	if not m.activeSelect then m.activeSelect = select end
	if payload.Phase ~= "Playing" or not seatedProgress then
		if m.activeSelect ~= select then
			m.activeSelect = select
			m.allTakenSince = nil
		end
	end
	local activeSelect = LOGIC.validMasterySelect(m.activeSelect, pages)
	local best, newLock = LOGIC.masteryPickSelect(cands, activeSelect, configState.MasteryLock, seatedPage, pages)
	if not best then
		State.setMasteryInfo({ STATUS = "WAITING", DETAIL = "Target unavailable" })
		return
	end
	m.target = best.page
	if State.refreshMasterySelect then State.refreshMasterySelect() end
	if activeSelect == "AUTO" and newLock ~= configState.MasteryLock then
		configState.MasteryLock = newLock
		saveConfig(true)
	end
	local allMax = true
	for _, c in ipairs(cands) do
		if c.stars < 5 and not c.locked then allMax = false end
	end
	if best.stars >= 5 then
		setWaitAudience(false)
		m.allTakenSince = nil
		local status = activeSelect == "AUTO" and "COMPLETE" or "MAXED"
		masteryInfoFor(best, "-", status, activeSelect == "AUTO" and "Maestro grind complete" or "Target already maxed")
		if State.setMastery then
			State.setMastery(false, false)
			masteryInfoFor(best, "-", status, activeSelect == "AUTO" and "Maestro grind complete" or "Target already maxed")
		end
		return
	end
	if allMax or best.score == nil then
		setWaitAudience(false)
		m.allTakenSince = nil
		masteryInfoFor(best, "LOCKED", "LOCKED", "Pass/level locked, not hopping")
		return
	end
	if payload.Phase == "Playing" and seatedProgress then
		setWaitAudience(false)
		m.allTakenSince = nil
		local playing = best
		for _, c in ipairs(cands) do
			if c.page == seatedPage then playing = c end
		end
		masteryInfoFor(playing, string.upper(seatedPage) .. " MINE", "PLAYING",
			activeSelect ~= select and "Target next window" or "Need " .. playing.need .. " more")
		return
	end
	if best.mine or best.free then
		setWaitAudience(false)
		m.allTakenSince = nil
		masteryInfoFor(best, string.upper(tostring(best.seat)) .. (best.mine and " MINE" or " FREE"), best.mine and "SEATED" or "TAKING SEAT", "Need " .. best.need .. " more")
		if not best.mine and best.seat then
			local last = m.lastSeatFire[best.seat] or 0
			if os.clock() - last >= 3 then
				m.lastSeatFire[best.seat] = os.clock()
				if LocalPlayer:GetAttribute("OrchestraMember") then
					masteryFire("PickPart", best.seat)
				else
					masteryFire("JoinOrchestra", best.seat)
				end
			end
		end
		masteryVote(payload, best)
		return
	end
	setWaitAudience(true)
	masteryVote(payload, best)
	if seatedProgress then
		m.allTakenSince = nil
		masteryInfoFor(best, "TAKEN", "SEAT TAKEN", "Progress seat, not hopping")
		return
	end
	if not configState.AutoServerHop then
		m.allTakenSince = nil
		masteryInfoFor(best, "TAKEN", "SEAT TAKEN", "Waiting, AUTO SERVER HOP off")
		return
	end
	if not m.allTakenSince then m.allTakenSince = os.clock() end
	local waited = os.clock() - m.allTakenSince
	if waited < 3 then
		masteryInfoFor(best, "TAKEN", "NO SEAT", "Hopping in " .. math.ceil(3 - waited) .. "s")
		return
	end
	masteryInfoFor(best, "TAKEN", "NO SEAT", "Hopping to quiet server")
	local guardOk = LOGIC.hopGuard({ on = m.on, pending = m.hopPending ~= nil,
		busy = m.hopBusy, manual = false, autoHop = configState.AutoServerHop,
		seatedProgress = seatedProgress, freeSeat = false,
		backoff = os.clock() < m.hopBackoffUntil })
	if guardOk then
		masteryHop("no free seat for " .. best.page, false, false)
	end
end
function State.setMastery(on, userAction)
	local m = State.mastery
	on = on == true
	if m.on == on and userAction then
		if State.masteryVisual then State.masteryVisual(on, false) end
		return
	end
	m.on = on
	configState.AutoMastery = on
	if on then
		if not configState.MasterySaved then
			configState.MasterySaved = { Preset = configState.Preset, AutoPlay = configState.AutoPlay, Difficulty = LocalPlayer:GetAttribute("OrchestraDifficulty") }
		end
		m.activeSelect = configState.MasterySelect
		m.allTakenSince = nil
		m.votedKey = nil
		m.votedRound = nil
		m.lastSongId, m.lastSongLen = nil, nil
		State.resetSongMarquee()
		m.songFetchingId, m.songFailedId = nil, nil
		m.songFetchSeq += 1
		saveConfig(true)
		forceFlawless()
		ensureUltraDifficulty()
		State.setMasteryInfo({ SONG = "-", STATUS = "STARTING", DETAIL = "" })
		requestSync()
		State.masteryEvaluate(m.lastPayload)
	else
		m.allTakenSince = nil
		m.hopArmUntil = 0
		m.hopGen += 1
		m.hopBusy = false
		m.hopPending = nil
		clearQueued()
		if State.setHopButtonText then State.setHopButtonText("NO SEAT? HOP NOW!") end
		setWaitAudience(false)
		local saved = configState.MasterySaved
		configState.MasterySaved = nil
		saveConfig(true)
		if saved and saved.Difficulty and saved.Difficulty ~= "Ultra" then
			m.diffLastFire = 0
			ensureDifficulty(saved.Difficulty)
		end
		if saved then
			configState.Preset = saved.Preset
			refreshPresetVisual()
			refreshSliders()
			if State.onPresetChanged then State.onPresetChanged() end
			setMode(saved.AutoPlay)
			saveConfig(true)
		end
		m.votedRound = nil
		m.lastSongId, m.lastSongLen = nil, nil
		State.resetSongMarquee()
		m.songFetchingId, m.songFailedId = nil, nil
		m.songFetchSeq += 1
		State.setMasteryInfo({ LEVEL = "-", STARS = "-", NEXT = "-", SEAT = "-", SONG = "-", STATUS = "OFF", DETAIL = "" })
	end
	if State.masteryVisual then State.masteryVisual(on, false) end
end

task.spawn(function()
	while State.alive do
		task.wait(0.5)
		if State.alive and State.mastery.on and State.masteryEvaluate then
			pcall(State.masteryEvaluate, State.mastery.lastPayload)
		end
	end
end)
local stateSeq = 0
local function onState(payload)
	if type(payload) ~= "table" then return end
	State.mastery.lastPayload = payload
	if State.mastery.on then task.defer(function() if State.alive then State.masteryEvaluate(payload) end end) end
	if State.mode == "practice" and State.chart then
		return
	end
	stateSeq += 1
	local seq = stateSeq
	if payload.Phase ~= "Playing" then
		State.buildSeq += 1
		if State.mode == "main" then
			clearChart()
		end
		seatLossRoundKey = nil
		return
	end
	local instrument = nil
	for part, userId in pairs(payload.Seats or {}) do
		if userId == LocalPlayer.UserId then
			instrument = part
		end
	end
	if not instrument then
		State.buildSeq += 1
		if State.mode == "main" and State.chart then
			seatLossRoundKey = State.roundKey
			State.submittedRound = State.roundKey
			clearChart()
		end
		return
	end
	local isNewRound = State.mode ~= "main" or not State.chart
		or State.roundKey ~= payload.Round or State.instrument ~= instrument
		or State.startTime ~= payload.StartTime
	if isNewRound then
		local isRejoin = seatLossRoundKey ~= nil and seatLossRoundKey == payload.Round
		task.defer(function()
			if not State.alive or seq ~= stateSeq then return end
			if State.mode == "practice" and State.chart then return end
			if buildMain(payload, isRejoin) then
				seatLossRoundKey = nil
			end
		end)
	else
		task.defer(function()
			if not State.alive or seq ~= stateSeq then return end
			adoptSolo(payload)
		end)
	end
end

local practiceAnchorServer = nil
local function notePracticeAnchor()
	practiceAnchorServer = workspace:GetServerTimeNow()
end
table.insert(State.connections, LocalPlayer:GetAttributeChangedSignal("OrchestraSoloPractising"):Connect(function()
	if LocalPlayer:GetAttribute("OrchestraSoloPractising") then
		notePracticeAnchor()
	end
end))

local function normalizePractice(song, instrument, difficulty)
	if not instrument or type(song.Charts[instrument]) ~= "table" then
		instrument = "Violin"
	end
	if difficulty == "Hard" then
		difficulty = "Extreme"
	end
	if difficulty ~= "Easy" and difficulty ~= "Extreme" and difficulty ~= "Ultra" then
		difficulty = "Normal"
	end
	return instrument, difficulty
end

local practiceSeq = 0
local function buildTutorial(anchorServer)
	if State.mode == "practice" and State.chart then return end
	if not anchorServer or math.abs(workspace:GetServerTimeNow() - anchorServer) > 0.75 then
		return
	end
	State.buildSeq += 1
	local buildToken = State.buildSeq
	local seqAtStart = practiceSeq
	local song = getSong("Practice")
	if not song or not State.alive or seqAtStart ~= practiceSeq then return end
	if buildToken ~= State.buildSeq then return end
	local startTime = anchorServer + 2
	setChart(song, "Practice", "Violin", "Normal", { "Violin" }, startTime,
		"practice", "Practice" .. tostring(startTime), -math.huge, nil)
end

local function onSoloPractice(songId, index, instrument, difficulty, explicitStart)
	if songId == "Stop" then
		practiceSeq += 1
		if State.mode == "practice" then
			clearChart()
		end
		return
	end
	if type(songId) ~= "string" then return end
	local wasAccepted = LocalPlayer:GetAttribute("OrchestraSoloPractising") == true
	local anchorAtFire = practiceAnchorServer
	if wasAccepted and not (anchorAtFire and math.abs(workspace:GetServerTimeNow() - anchorAtFire) <= 0.75) then
		return
	end
	practiceSeq += 1
	local seq = practiceSeq
	task.spawn(function()
		local anchor = nil
		if wasAccepted then
			if anchorAtFire and math.abs(workspace:GetServerTimeNow() - anchorAtFire) <= 0.75 then
				anchor = anchorAtFire
			else
				return
			end
		else
			local deadline = os.clock() + 1.5
			while os.clock() < deadline do
				if not State.alive or seq ~= practiceSeq then return end
				if LocalPlayer:GetAttribute("OrchestraSoloPractising") == true then
					anchor = workspace:GetServerTimeNow()
					break
				end
				task.wait()
			end
			if not anchor then
				return
			end
		end
		State.buildSeq += 1
		local buildToken = State.buildSeq
		local song = getSong(songId)
		if not song or not State.alive or seq ~= practiceSeq then return end
		if buildToken ~= State.buildSeq then return end
		if LocalPlayer:GetAttribute("OrchestraSoloPractising") ~= true then return end
		instrument, difficulty = normalizePractice(song, instrument, difficulty)
		if index == "Full" then
			local soloists = {}
			for i in ipairs(song.SoloBreaks or {}) do
				soloists[i] = instrument
			end
			local startTime = type(explicitStart) == "number" and explicitStart or anchor + 2
			setChart(song, songId, instrument, difficulty, soloists, startTime,
				"practice", "SoloPractice" .. tostring(startTime), -math.huge, nil)
		elseif type(index) == "number" then
			local soloBreak = song.SoloBreaks and song.SoloBreaks[index]
			if not soloBreak then return end
			local offset = (soloBreak.Announce or soloBreak.Start) - 2.5
			local startTime = anchor - offset
			local soloists = { [index] = instrument }
			setChart(song, songId, instrument, difficulty, soloists, startTime,
				"practice", "SoloSection" .. tostring(startTime), -math.huge,
				{ from = soloBreak.Start - 0.01, to = soloBreak.End + 0.01 })
		end
	end)
end

local function planDone(note, weight, wasAssigned)
	note.ActualWeight = weight
	local plan = State.targetPlan
	if not plan then return end
	plan.done += 1
	plan.expectedWeight += weight
	if wasAssigned then
		plan.projectedWeight += weight - (note.TargetWeight or 0)
	else
		plan.projectedWeight += weight
		plan.remaining = math.max(0, plan.remaining - 1)
	end
end

table.insert(State.connections, RunService.Heartbeat:Connect(function(dt)
	if not State.alive then return end
	local nowClock = os.clock()
	local gap = State.lastHeartbeatClock and (nowClock - State.lastHeartbeatClock) or dt
	State.lastHeartbeatClock = nowClock
	if dt > 0 and dt < 0.25 then
		State.frameEma = State.frameEma * 0.9 + dt * 0.1
	end
	if not State.chart or not State.startTime then return end
	local judged, songTime = judgedNow()
	if not judged then return end
	for i = #State.releases, 1, -1 do
		local rel = State.releases[i]
		if judged >= rel.at then
			table.remove(State.releases, i)
			if State.laneDown[rel.lane] == rel.token then
				releaseLane(rel.lane)
			end
		end
	end
	if State.songLength and songTime > State.songLength + 1.5 then
		clearChart()
		return
	end
	if not State.toggles.PERFECT then
		return
	end
	local lead = LOGIC.clamp(State.frameEma * 0.9, 0.004, 0.012)
	local touchNoKeyboard = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local goodWindow = touchNoKeyboard and math.max(LOGIC.GOOD_WINDOW, 0.15) or LOGIC.GOOD_WINDOW
	local lateGrace = touchNoKeyboard and 0.09 or 0.05
	if Modules.Config and type(Modules.Config.LateGrace) == "number" then
		lateGrace = Modules.Config.LateGrace
	end
	local baseLateCap = goodWindow + lateGrace
	local chart = State.chart
	local plan = State.targetPlan
	if configState.Preset == "SCORE" and plan then
		local mid = (math.min(configState.Target.Min, configState.Target.Max)
			+ math.max(configState.Target.Min, configState.Target.Max)) / 200
		for i = State.ptr, #chart do
			local note = chart[i]
			if note.Time - judged > 0.45 then break end
			if not note.Done and note.TargetDelta == nil and not note.MissTier then
				local actualWeight = plan.projectedWeight
				if plan.done >= 10 then
					local acc = labelAccuracy()
					if acc then
						actualWeight = acc * plan.done + (plan.projectedWeight - plan.expectedWeight)
					end
				end
				local required = LOGIC.requiredAvg(mid, plan.total, actualWeight, plan.remaining)
				local tier = LOGIC.targetTier(required, math.random())
				local prevGap = note.PrevSameLaneTime and (note.Time - note.PrevSameLaneTime) or nil
				local nextGap = note.NextSameLaneTime and (note.NextSameLaneTime - note.Time) or nil
				local target, actualTier = LOGIC.tierTarget(tier, note.Drift or 0, gauss(),
					math.random() < 0.5 and -1 or 1, prevGap, nextGap)
				note.MissTier = actualTier == "Miss"
				note.TargetDelta = target
				note.TargetWeight = LOGIC.TIER_WEIGHT[actualTier]
				note.Assigned = true
				plan.projectedWeight += note.TargetWeight
				plan.remaining = math.max(0, plan.remaining - 1)
			end
		end
	end
	for i = State.ptr, #chart do
		local note = chart[i]
		if note.Time - judged > 0.45 then break end
		if note.Done then continue end
		if note.MissTier then
			if judged >= note.Time then
				note.Done = true
				if State.stats then State.stats.missTier += 1 end
				planDone(note, 0, configState.Preset == "SCORE")
			end
			continue
		end
		local lateCap = baseLateCap
		if gap >= 0.12 and judged - (note.Time + baseLateCap) <= gap + 0.05 then
			lateCap = baseLateCap + math.min(0.25, gap + 0.05)
		end
		local decision = LOGIC.pressDecision(judged, note.Time, note.TargetDelta or 0, lead, lateCap)
		if decision == "wait" then
			continue
		end
		if decision == "skip-late" then
			note.Done = true
			if State.stats then State.stats.skipLate += 1 end
			planDone(note, 0, configState.Preset == "SCORE" and note.TargetWeight ~= nil)
			continue
		end
		local token, pressOk = pressLaneKey(note.Lane)
		if not pressOk then
			continue
		end
		note.Done = true
		local weight = math.abs(note.TargetDelta or 0) <= LOGIC.PERFECT_WINDOW and 1 or 0.6
		planDone(note, weight, configState.Preset == "SCORE")
		if note.Length and note.Length > 0 then
			State.laneHoldTail[note.Lane] = note.Time + note.Length
			scheduleRelease(note.Lane, token, LOGIC.holdReleaseTime(note.Time + note.Length, math.random() * 0.03))
		else
			local releaseAt = LOGIC.tapReleaseTime(judged, note.NextSameLaneTime)
			local holdTail = State.laneHoldTail[note.Lane]
			if holdTail and holdTail > judged then
				local holdRelease = holdTail + 0.04
				if note.NextSameLaneTime then
					holdRelease = math.min(holdRelease, note.NextSameLaneTime - 0.06)
				end
				releaseAt = math.max(releaseAt, holdRelease)
			end
			scheduleRelease(note.Lane, token, releaseAt)
		end
	end
	while State.ptr <= #chart and chart[State.ptr].Done do
		State.ptr += 1
	end
end))

task.spawn(function()
	local orchestra = ReplicatedStorage:WaitForChild("Orchestra", 20)
	if not State.alive or not orchestra then return end
	local function requireModule(name)
		local child = orchestra:WaitForChild(name, 15)
		if not child then return nil end
		local ok, result = pcall(require, child)
		if ok and type(result) == "table" then return result end
		return nil
	end
	Modules.Config = requireModule("Config")
	Modules.Notation = requireModule("Notation")
	Modules.SongCache = requireModule("SongCache")
	Modules.Soloist = requireModule("Soloist")
	Modules.InstrumentMastery = requireModule("InstrumentMastery")
	local remotes = orchestra:WaitForChild("Remotes", 15)
	if not State.alive or not remotes then return end
	Modules.StateRemote = remotes:WaitForChild("State", 15)
	Modules.Request = remotes:WaitForChild("Request", 15)
	State.refreshLaneKeys()
	findAccuracyLabel()
	if Modules.StateRemote then
		table.insert(State.connections, Modules.StateRemote.OnClientEvent:Connect(onState))
	end
	State.modulesReady = Modules.Config ~= nil and Modules.Notation ~= nil and Modules.SongCache ~= nil
	if State.modulesReady then
		requestSync()
		if State.mastery.on then ensureUltraDifficulty() end
		if State.mastery.on and State.masteryEvaluate then State.masteryEvaluate(State.mastery.lastPayload) end
	end
end)

task.spawn(function()
	local playerScripts = LocalPlayer:WaitForChild("PlayerScripts", 20)
	if not State.alive or not playerScripts then return end
	local soloPractice = playerScripts:WaitForChild("OrchestraSoloPractice", 30)
	if soloPractice and State.alive then
		table.insert(State.connections, soloPractice.Event:Connect(onSoloPractice))
	end
	local practice = playerScripts:WaitForChild("OrchestraPractice", 30)
	if practice and State.alive then
		table.insert(State.connections, practice.Event:Connect(function()
			task.defer(function()
				if State.alive and practice:GetAttribute("Practicing") == true
					and LocalPlayer:GetAttribute("OrchestraSoloPractising") ~= true then
					buildTutorial(practiceAnchorServer)
				end
			end)
		end))
		table.insert(State.connections, practice:GetAttributeChangedSignal("Practicing"):Connect(function()
			if practice:GetAttribute("Practicing") == true then
				notePracticeAnchor()
				local anchor = practiceAnchorServer
				task.defer(function()
					if not State.alive then return end
					if practice:GetAttribute("Practicing") ~= true then return end
					if LocalPlayer:GetAttribute("OrchestraSoloPractising") == true then return end
					buildTutorial(anchor)
				end)
			else
				practiceSeq += 1
				if State.mode == "practice" then
					clearChart()
				end
			end
		end))
	end
end)

if configState.AutoMastery then
	State.setMastery(true, false)
end
]=====]
task.spawn(function()
	if not writefile then return end
	local lb = "[" .. "=====" .. "["
	local rb = "]" .. "=====" .. "]"
	local full = SELF_Q:gsub("__QUINE_LITERAL__", function() return lb .. SELF_Q .. rb end, 1)
	pcall(function()
		if makefolder then
			if not isfolder or not isfolder("SAKIZU") then makefolder("SAKIZU") end
			if not isfolder or not isfolder("SAKIZU/Symphony") then makefolder("SAKIZU/Symphony") end
		end
		writefile(SELF_PATH, full)
	end)
end)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.SAKIZU_SYMPHONY_V1 and genv.SAKIZU_SYMPHONY_V1.cleanup then
	pcall(genv.SAKIZU_SYMPHONY_V1.cleanup)
end

local DEFAULT_LANE_KEYS = {
	Enum.KeyCode.D,
	Enum.KeyCode.F,
	Enum.KeyCode.J,
	Enum.KeyCode.K,
}

local State = {
	alive = true,
	toggles = { PERFECT = false },
	connections = {},
	modulesReady = false,
	chart = nil,
	rawNotes = nil,
	ptr = 1,
	releases = {},
	laneDown = {},
	tokenSeq = 0,
	frameEma = 1 / 60,
	accuracyLabel = nil,
	targetPlan = nil,
	laneKeys = nil,
	capturedInputs = {},
	callRoute = {},
	refreshLaneKeys = nil,
	onPresetChanged = nil,
	onToggleOn = nil,
	clockOffset = nil,
	clockEma = nil,
	clockMono = -math.huge,
	roundKey = nil,
	startTime = nil,
	instrument = nil,
	difficulty = nil,
	songId = nil,
	songLength = nil,
	mode = nil,
	soloAdded = {},
	stats = nil,
	lastHeartbeatClock = nil,
	laneHoldTail = {},
	vimDown = {},
	chartSeq = 0,
	submittedRound = nil,
	gameThreshold = nil,
	buildSeq = 0,
	autoPlayVisual = nil, masteryVisual = nil, setMastery = nil, masteryHopNow = nil, masteryEvaluate = nil, refreshMasterySelect = nil, setMasterySelect = nil, setHopButtonText = nil, modulesRef = nil,
	mastery = { on = false, target = nil, activeSelect = nil, pageStars = {}, allTakenSince = nil, hopArmUntil = 0, hopPending = nil, hopGen = 0, votedKey = nil, hopBusy = false, hopBackoffUntil = 0, hopFails = 0, waitAudienceSet = false, lastSeatFire = {}, lastPayload = nil, lastSongId = nil, lastSongLen = nil, songFetchSeq = 0, songFetchingId = nil, songFailedId = nil, votedRound = nil, diffLastFire = 0, songDurText = nil, songTitleCache = {} },
}
genv.SAKIZU_SYMPHONY_V1 = State
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local WHITE = Color3.fromRGB(237, 237, 237)
local GREY = Color3.fromRGB(138, 138, 138)
local DARK = Color3.fromRGB(13, 13, 13)
local HEAD = Color3.fromRGB(22, 22, 22)
local ROWHL = Color3.fromRGB(30, 30, 30)
local LINE = Color3.fromRGB(58, 58, 58)
local PX = Enum.Font.Arcade
local configState = { AutoPlay = false, Preset = "FLAWLESS", Custom = { Good = 8, Miss = 0, Jitter = 14, Offset = 0 }, Target = { Min = 88, Max = 92 }, AutoMastery = false, AutoServerHop = false, MasterySelect = "AUTO", Subtab = "MAIN", MasteryDone = {}, TriedJobs = {}, MasterySaved = nil, MasteryLock = nil }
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
			for key, limit in pairs({ Good = 30, Miss = 15, Jitter = 30 }) do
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
		if type(decoded.AutoMastery) == "boolean" then configState.AutoMastery = decoded.AutoMastery end
		if type(decoded.AutoServerHop) == "boolean" then configState.AutoServerHop = decoded.AutoServerHop end
		if type(decoded.MasterySelect) == "string" and decoded.MasterySelect ~= "" then configState.MasterySelect = decoded.MasterySelect end
		if decoded.Subtab == "MAIN" or decoded.Subtab == "MASTERY" then configState.Subtab = decoded.Subtab end
		if type(decoded.MasteryDone) == "table" then
			for page, songs in pairs(decoded.MasteryDone) do
				if type(page) == "string" and type(songs) == "table" then
					configState.MasteryDone[page] = {}
					for songId, v in pairs(songs) do
						if type(songId) == "string" and v then configState.MasteryDone[page][songId] = true end
					end
				end
			end
		end
		if type(decoded.TriedJobs) == "table" then
			for _, jobId in ipairs(decoded.TriedJobs) do
				if type(jobId) == "string" and #configState.TriedJobs < 50 then table.insert(configState.TriedJobs, jobId) end
			end
		end
		if type(decoded.MasterySaved) == "table" and (decoded.MasterySaved.Preset == "FLAWLESS" or decoded.MasterySaved.Preset == "HUMANIZE" or decoded.MasterySaved.Preset == "CUSTOM" or decoded.MasterySaved.Preset == "SCORE") then
			local savedDiff = decoded.MasterySaved.Difficulty
			if savedDiff ~= "Easy" and savedDiff ~= "Normal" and savedDiff ~= "Extreme" and savedDiff ~= "Ultra" then
				savedDiff = nil
			end
			configState.MasterySaved = { Preset = decoded.MasterySaved.Preset, AutoPlay = decoded.MasterySaved.AutoPlay == true, Difficulty = savedDiff }
		end
		if type(decoded.MasteryLock) == "string" and decoded.MasteryLock ~= "" then
			configState.MasteryLock = decoded.MasteryLock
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
gui.Name = "SAKIZU_SYMPHONY"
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
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	if playerGui and playerGui ~= hosts[1] then
		table.insert(hosts, playerGui)
	end
	for _, host in ipairs(hosts) do
		local old = host:FindFirstChild("SAKIZU_SYMPHONY")
		while old do
			old:Destroy()
			old = host:FindFirstChild("SAKIZU_SYMPHONY")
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
local ROOT_H = 280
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
local mainPage = UI.frame(root, 0, 60, ROOT_W, 184, { BackgroundTransparency = 1 })
local masteryPage = UI.frame(root, 0, 60, ROOT_W, LOGIC.MASTERY_DROPDOWN.PageH, { BackgroundTransparency = 1, Visible = false })
local subtabBtns = {}
local setPage = nil
subtabBtns.MAIN = UI.button(root, 10, 34, 99, 22, { Text = "MAIN", BackgroundColor3 = WHITE, TextColor3 = DARK })
subtabBtns.MASTERY = UI.button(root, 115, 34, 99, 22, { Text = "MASTERY" })
for name, btn in pairs(subtabBtns) do
	btn.Activated:Connect(function() if setPage then setPage(name, true) end end)
end
local vim = nil
pcall(function() vim = game:GetService("VirtualInputManager") end)
local contextActionService = game:GetService("ContextActionService")

local function sendKey(lane, down)
	local key = (State.laneKeys or DEFAULT_LANE_KEYS)[lane]
	local inputState = down and Enum.UserInputState.Begin or Enum.UserInputState.End
	local captured = State.capturedInputs[key]
	if captured and captured.KeyCode ~= key then
		State.capturedInputs[key] = nil
		captured = nil
	end
	if captured and State.callRoute[key] ~= false then
		local ok = pcall(function()
			contextActionService:CallFunction("OrchestraLanes", inputState, captured)
		end)
		if ok then
			if not down and State.vimDown[key] then
				State.vimDown[key] = nil
				if vim then pcall(function() vim:SendKeyEvent(false, key, false, game) end) end
			end
			State.callRoute[key] = true
			return true
		end
		State.callRoute[key] = false
		State.capturedInputs[key] = nil
	end
	if not vim then return false end
	local ok = pcall(function()
		vim:SendKeyEvent(down, key, false, game)
	end)
	if ok then State.vimDown[key] = down or nil end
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
	if isLaneKey and State.capturedInputs[key] ~= input then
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
	if State.autoPlayVisual then
		State.autoPlayVisual(State.toggles.PERFECT, false)
	end
	releaseAll()
	if not State.toggles.PERFECT then
		return
	end
	if State.refreshLaneKeys then State.refreshLaneKeys() end
	if State.onToggleOn then State.onToggleOn() end
end
State.autoPlayVisual = UI.toggle(mainPage, "AUTO PLAY", 6, configState.AutoPlay,
	{ onSet = function(v) setMode(v, true) end })
local dropdownOpen = false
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
local function setDropdown(open)
	dropdownOpen = open == true
	presetArrow.Text = dropdownOpen and "^" or "v"
	if configState.Subtab == "MAIN" then
		root.Size = UDim2.fromOffset(ROOT_W,
			(configState.Preset == "SCORE" and not dropdownOpen) and SCORE_H or ROOT_H)
	end
	fitScale()
	for _, option in ipairs(presetOptions) do
		option.Visible = dropdownOpen
	end
	if presetShadow then presetShadow.Visible = dropdownOpen end
	if not dropdownOpen and refreshSlidersHook then refreshSlidersHook() end
end
presetShadow = UI.frame(mainPage, 14, 72, nil, 120, {
	Size = UDim2.new(1, -20, 0, 120), BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Visible = false, ZIndex = 19 })
for i, name in ipairs({ "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" }) do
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
			local selected = ({ "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" })[j] == name
			other.BackgroundColor3 = selected and ROWHL or HEAD
			presetMarkers[j].Visible = selected
			other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
		end
		setDropdown(false)
		if refreshSlidersHook then refreshSlidersHook() end
		saveConfig(true)
		if State.onPresetChanged then State.onPresetChanged() end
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
	if relX < 8 or relX > 216 or relY < 96 or relY > 250 then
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
		local selected = ({ "FLAWLESS", "HUMANIZE", "SCORE", "CUSTOM" })[j] == configState.Preset
		other.BackgroundColor3 = selected and ROWHL or HEAD
		presetMarkers[j].Visible = selected
		other:FindFirstChildOfClass("TextLabel").TextColor3 = selected and WHITE or GREY
	end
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
local function makeSetting(label, y, key, minValue, maxValue, format)
	local labelLabel = UI.label(mainPage, label, 10, y, 44, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
	local valueLabel = UI.label(mainPage, "", 0, y, 44, 24, {
		Position = UDim2.new(1, -54, 0, y), Size = UDim2.fromOffset(44, 24),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE })
	local entry = {
		key = key, min = minValue, max = maxValue, format = format,
		labelLabel = labelLabel, valueLabel = valueLabel }
	local params = currentParams()
	local slider = UI.slider(mainPage, 54, y, 112, (params[key] - minValue) / (maxValue - minValue),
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
				configState.Custom = { Good = base.Good, Miss = base.Miss, Jitter = base.Jitter, Offset = base.Offset }
				configState.Preset = "CUSTOM"
				refreshPresetVisual()
				refreshSliders()
			end
			configState.Custom[entry.key] = value
			valueLabel.Text = format(value)
			saveConfig(true)
			if State.onPresetChanged then State.onPresetChanged() end
		end)
	entry.slider = slider
	table.insert(settingSliders, entry)
end
makeSetting("GOOD", 76, "Good", 0, 30, function(v) return v .. "%" end)
makeSetting("MISS", 104, "Miss", 0, 15, function(v) return v .. "%" end)
makeSetting("JITTER", 132, "Jitter", 0, 30, function(v) return v .. "ms" end)
makeSetting("OFFSET", 160, "Offset", -30, 30, function(v) return (v > 0 and "+" or "") .. v .. "ms" end)
local rangeLabel = UI.label(mainPage, "RANGE", 10, 76, 44, 24, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY, Visible = false })
local rangeValue = UI.label(mainPage, "", 0, 76, 44, 24, {
	Position = UDim2.new(1, -54, 0, 76), Size = UDim2.fromOffset(44, 24),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = WHITE, Visible = false })
local rangeSlider = UI.rangeSlider(mainPage, 54, 76, 112,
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
State.masteryVisual = UI.toggle(masteryPage, "AUTO MASTERY", 6, configState.AutoMastery,
	{ onSet = function(v) if State.setMastery then State.setMastery(v, true) end end })
UI.toggle(masteryPage, "AUTO SERVER HOP", LOGIC.MASTERY_DROPDOWN.HopToggleY, configState.AutoServerHop,
	{ onSet = function(v)
		configState.AutoServerHop = v == true
		if not configState.AutoServerHop then State.mastery.allTakenSince = nil end
		saveConfig(true)
		if State.masteryEvaluate then pcall(State.masteryEvaluate, State.mastery.lastPayload) end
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
masteryRow("STARS", 112)
masteryRow("NEXT", 130)
masteryRow("SEAT", 148)
masteryRow("TOTAL", 166)
local masteryBarBg = UI.frame(masteryPage, 10, 186, 204, 4, { BackgroundColor3 = ROWHL })
local masteryBarFill = UI.frame(masteryBarBg, 0, 0, 0, 4, { BackgroundColor3 = WHITE })
UI.label(masteryPage, "SONG", 10, 194, 70, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GREY })
local songClip = UI.frame(masteryPage, 80, 194, 134, 18, {
	BackgroundTransparency = 1, ClipsDescendants = true })
local songTitleLabel = UI.label(songClip, "-", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE })
local songTitleLabel2 = UI.label(songClip, "", 0, 0, 134, 18, {
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, Visible = false })
local songDurLabel = UI.label(masteryPage, "", 80, 194, 134, 18, {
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
function State.resetSongMarquee()
	songRow.startClock = os.clock()
	songRow.lastOffset = nil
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
masteryRow("STATUS", 212)
local masteryDetail = UI.label(masteryPage, "", 10, 230, 204, 14, {
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, TextSize = 10 })
local hopBtn = UI.button(masteryPage, 10, LOGIC.MASTERY_DROPDOWN.HopY, 204, 28, {
	Size = UDim2.new(1, -20, 0, 28), Text = "NO SEAT? HOP NOW!", BackgroundColor3 = HEAD, BorderSizePixel = 0 })
UI.new("UIStroke", hopBtn, { Color = LINE, Thickness = 1 })
State.setHopButtonText = function(text) hopBtn.Text = text end
hopBtn.Activated:Connect(function()
	if State.masteryHopNow then State.masteryHopNow() end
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
		if width(string.sub(text, 1, mid)) <= maxW then lo = mid else hi = mid - 1 end
	end
	return string.sub(text, 1, math.max(1, lo))
end
function State.setMasteryInfo(fields)
	for k, v in pairs(fields) do
		if k == "DETAIL" then
			masteryDetail.Text = fitLabelText(v, 204, 10)
		elseif k == "BAR" then
			masteryBarFill.Size = UDim2.fromOffset(math.floor(204 * math.clamp(tonumber(v) or 0, 0, 1) + 0.5), 4)
		elseif k == "TARGET" then
			if State.refreshMasterySelect then State.refreshMasterySelect() end
		elseif k == "SONG" then
			State.resetSongMarquee()
			State.setSongRow(v, "")
		elseif masteryRows[k] then
			masteryRows[k].Text = fitLabelText(v, 134, 12)
		end
	end
end
function State.setMasteryStatus(status, detail)
	State.setMasteryInfo({ STATUS = status, DETAIL = detail })
end
local masteryDropdownOpen = false
local masterySelectOptions = {}
local masterySelectLefts = {}
local masterySelectRights = {}
local masterySelectList = UI.new("ScrollingFrame", masteryPage, {
	Position = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.X, LOGIC.MASTERY_DROPDOWN.ListY),
	Size = UDim2.fromOffset(LOGIC.MASTERY_DROPDOWN.W, LOGIC.MASTERY_DROPDOWN.ListH),
	CanvasSize = UDim2.fromOffset(0, 672), ScrollBarThickness = 4,
	BackgroundColor3 = HEAD, BorderColor3 = LINE, BorderSizePixel = 1,
	Active = true, Visible = false, ZIndex = 30 })
local function masteryPages()
	local pages = State.modulesRef and State.modulesRef.InstrumentMastery
		and State.modulesRef.InstrumentMastery.Pages
	return type(pages) == "table" and pages or {}
end
local function refreshMasterySelect()
	local pages = masteryPages()
	masterySelectLabel.Text = fitLabelText(
		LOGIC.masterySelectLabel(configState.MasterySelect, State.mastery.target, pages), 118, 12)
	for j, option in ipairs(masterySelectOptions) do
		local name = j == 1 and "AUTO" or pages[j - 1]
		option.Visible = name ~= nil
		if name then
			local left, right, selected = LOGIC.masteryOptionRow(name,
				configState.MasterySelect, State.mastery.target, State.mastery.pageStars, pages)
			option.BackgroundColor3 = selected and WHITE or HEAD
			masterySelectLefts[j].Text = fitLabelText(left, 130, 12)
			masterySelectLefts[j].TextColor3 = selected and DARK or WHITE
			masterySelectRights[j].Text = right
			masterySelectRights[j].TextColor3 = selected and DARK or GREY
		end
	end
	masterySelectList.CanvasSize = UDim2.fromOffset(0, (#pages + 1) * LOGIC.MASTERY_DROPDOWN.OptionH)
end
State.refreshMasterySelect = refreshMasterySelect
local function setMasteryDropdown(open)
	masteryDropdownOpen = open == true
	masterySelectList.Visible = masteryDropdownOpen
	masterySelectArrow.Text = masteryDropdownOpen and "^" or "v"
	if masteryDropdownOpen then refreshMasterySelect() end
end
State.setMasteryDropdown = setMasteryDropdown
for i = 1, 28 do
	local option = UI.button(masterySelectList, 0, (i - 1) * LOGIC.MASTERY_DROPDOWN.OptionH,
		LOGIC.MASTERY_DROPDOWN.OptionW, LOGIC.MASTERY_DROPDOWN.OptionH, {
		BackgroundColor3 = HEAD, BorderSizePixel = 0, ZIndex = 31, Active = true })
	local leftLabel = UI.label(option, "", 10, 0, 130, 24, {
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, ZIndex = 32 })
	local rightLabel = UI.label(option, "", 140, 0, 48, 24, {
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GREY, ZIndex = 32 })
	option.MouseEnter:Connect(function()
		local pages = masteryPages()
		local name = i == 1 and "AUTO" or pages[i - 1]
		if name and configState.MasterySelect ~= name then option.BackgroundColor3 = ROWHL end
	end)
	option.MouseLeave:Connect(function()
		local pages = masteryPages()
		local name = i == 1 and "AUTO" or pages[i - 1]
		option.BackgroundColor3 = name and configState.MasterySelect == name and WHITE or HEAD
	end)
	option.Activated:Connect(function()
		local pages = masteryPages()
		local name = i == 1 and "AUTO" or pages[i - 1]
		if not name then return end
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
	if State.setMasteryDropdown then State.setMasteryDropdown(false) end
	if page == "MASTERY" then
		if dropdownOpen then setDropdown(false) end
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
	if not State.alive then
		return
	end
	if State.mastery.on and State.mastery.waitAudienceSet and State.modulesRef and State.modulesRef.Request then
		pcall(function() State.modulesRef.Request:FireServer("WaitInAudience", false) end)
	end
	State.alive = false
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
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
	if relY >= 32 and relY <= 128 and relX >= 8 and relX <= 216 then
		return
	end
	if dropdownOpen and relY >= 128 and relY <= 250 and relX >= 8 and relX <= 216 then
		return
	end
	if relY >= 134 and relY <= 246 and relX >= 52 and relX <= 168 then
		return
	end
	if configState.Subtab == "MASTERY" and relY >= 128 and relY <= 336 and relX >= 8 and relX <= 216 then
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
if configState.AutoPlay and not configState.AutoMastery then
	setMode(true)
end

local function gauss()
	local u1 = math.max(math.random(), 1e-9)
	local u2 = math.random()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local Modules = { Config = nil, Notation = nil, SongCache = nil, Soloist = nil, InstrumentMastery = nil, StateRemote = nil, Request = nil }
State.modulesRef = Modules
local function smoothServerTime()
	if State.clockOffset == nil then
		State.clockOffset, State.clockEma = LOGIC.clockStep(nil, nil, workspace:GetServerTimeNow() - os.clock(), 1 / 60)
	end
	local now = os.clock() + State.clockOffset
	if now < State.clockMono then
		now = State.clockMono
	end
	State.clockMono = now
	return now
end
table.insert(State.connections, RunService.PreRender:Connect(function(dt)
	State.clockOffset, State.clockEma = LOGIC.clockStep(
		State.clockOffset, State.clockEma, workspace:GetServerTimeNow() - os.clock(), dt)
end))
local function audioOffset()
	local configOffset = Modules.Config and tonumber(Modules.Config.AudioOffset) or 0
	local playerOffset = tonumber(LocalPlayer:GetAttribute("OrchestraAudioOffset")) or 0
	return configOffset + playerOffset / 1000
end
local function judgedNow()
	if not State.startTime then return nil, nil end
	local songTime = smoothServerTime() - State.startTime
	return songTime - audioOffset(), songTime
end
local function judgedAt(startTime)
	local songTime = smoothServerTime() - startTime
	return songTime - audioOffset(), songTime
end

function State.refreshLaneKeys()
	local function setKeys(newKeys)
		local old = State.laneKeys
		if old then
			for lane = 1, 4 do
				if old[lane] ~= newKeys[lane] and State.laneDown[lane] ~= nil then
					releaseLane(lane)
				end
			end
		end
		State.laneKeys = newKeys
	end
	local keys, seen = {}, {}
	local names = nil
	if Modules.Config and type(Modules.Config.ParseLaneKeys) == "function" then
		local ok, parsed = pcall(Modules.Config.ParseLaneKeys, LocalPlayer:GetAttribute("OrchestraLaneKeys"))
		if ok then names = parsed end
	end
	if not names and Modules.Config and type(Modules.Config.LaneKeys) == "table" then
		local okAll = true
		for i = 1, 4 do
			local key = Modules.Config.LaneKeys[i]
			if typeof(key) ~= "EnumItem" or seen[key] then
				okAll = false
				break
			end
			seen[key] = true
			keys[i] = key
		end
		if okAll then
			setKeys(keys)
			return
		end
		keys, seen = {}, {}
	end
	if names then
		local okAll = true
		for i = 1, 4 do
			local ok, key = pcall(function() return Enum.KeyCode[names[i]] end)
			if not ok or typeof(key) ~= "EnumItem" or key == Enum.KeyCode.Unknown or seen[key] then
				okAll = false
				break
			end
			seen[key] = true
			keys[i] = key
		end
		if okAll then
			setKeys(keys)
			return
		end
	end
	setKeys(DEFAULT_LANE_KEYS)
end
table.insert(State.connections, LocalPlayer:GetAttributeChangedSignal("OrchestraLaneKeys"):Connect(function()
	State.refreshLaneKeys()
end))

local function findAccuracyLabel()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local orchestraGui = playerGui and playerGui:FindFirstChild("OrchestraGui")
	local scoreCard = orchestraGui and orchestraGui:FindFirstChild("ScoreCard", true)
	State.accuracyLabel = scoreCard and scoreCard:FindFirstChild("Accuracy") or nil
	return State.accuracyLabel
end
local function labelAccuracy()
	if not State.accuracyLabel or not State.accuracyLabel.Parent then
		findAccuracyLabel()
	end
	if State.accuracyLabel then
		local acc = tonumber((State.accuracyLabel.Text or ""):match("([%d%.]+)"))
		if acc then return acc / 100 end
	end
	return nil
end

local function assignTargets(notes, mode)
	local nextSameLane = {}
	for i = #notes, 1, -1 do
		notes[i].NextSameLaneTime = nextSameLane[notes[i].Lane]
		nextSameLane[notes[i].Lane] = notes[i].Time
	end
	local prevSameLane = {}
	for _, note in ipairs(notes) do
		note.PrevSameLaneTime = prevSameLane[note.Lane]
		prevSameLane[note.Lane] = note.Time
	end
	local drift = 0
	local params = (configState.Preset == "CUSTOM" or configState.Preset == "SCORE")
		and configState.Custom or LOGIC.PRESETS[configState.Preset]
	for _, note in ipairs(notes) do
		drift = LOGIC.nextDrift(drift, gauss())
		local keep = note.Done or (mode == "adopt" and note.Assigned)
		if not keep then
			note.Drift = drift
			note.TargetDelta = nil
			note.TargetWeight = nil
			note.MissTier = false
			note.Assigned = false
			if configState.Preset ~= "SCORE" then
				local prevGap = note.PrevSameLaneTime and (note.Time - note.PrevSameLaneTime) or nil
				local nextGap = note.NextSameLaneTime and (note.NextSameLaneTime - note.Time) or nil
				local tier, target = LOGIC.presetPlan(configState.Preset, params, drift, gauss(),
					math.random(), math.random() < 0.5 and -1 or 1, prevGap, nextGap)
				note.MissTier = tier == "Miss"
				note.TargetDelta = target
				note.TargetWeight = LOGIC.TIER_WEIGHT[tier]
				note.Assigned = true
			end
		end
	end
end

local function recomputePlan(notes)
	local done, remaining, expected, projected = 0, 0, 0, 0
	for _, note in ipairs(notes) do
		if note.Done then
			done += 1
			expected += note.ActualWeight or 0
		elseif note.Assigned then
			projected += note.TargetWeight or 0
		else
			remaining += 1
		end
	end
	State.targetPlan = {
		total = #notes, done = done, remaining = remaining,
		expectedWeight = expected, projectedWeight = expected + projected,
	}
end

local function buildQueue(rawNotes, opts)
	opts = opts or {}
	local mode = opts.mode or "fresh"
	local gameThreshold = opts.gameThreshold
	if gameThreshold == nil then gameThreshold = State.gameThreshold or -math.huge end
	local oldByKey = {}
	if mode ~= "fresh" and State.chart then
		for _, note in ipairs(State.chart) do
			local key = string.format("%.4f|%d|%.4f|%s", note.Time, note.Lane, note.Length or 0, tostring(note.Solo))
			oldByKey[key] = oldByKey[key] or {}
			table.insert(oldByKey[key], note)
		end
	end
	local notes = {}
	for _, raw in ipairs(rawNotes) do
		if raw.Time >= gameThreshold then
			local key = string.format("%.4f|%d|%.4f|%s", raw.Time, raw.Lane, raw.Length or 0, tostring(raw.Solo == true))
			local bucket = oldByKey[key]
			local note = bucket and table.remove(bucket, 1) or nil
			if not note then
				note = { Time = raw.Time, Lane = raw.Lane, Length = raw.Length or 0,
					Solo = raw.Solo == true, Done = false, Assigned = false }
			end
			table.insert(notes, note)
		end
	end
	assignTargets(notes, mode)
	if mode == "fresh" and opts.judged and opts.judged > 0.5 then
		local acc = labelAccuracy()
		for _, note in ipairs(notes) do
			if note.Time < opts.judged - 0.17 then
				note.Done = true
				note.Assigned = false
				note.ActualWeight = acc or 1
			end
		end
	end
	recomputePlan(notes)
	State.chart = notes
	State.ptr = 1
	while State.ptr <= #notes and notes[State.ptr].Done do State.ptr += 1 end
	if mode == "fresh" then
		State.stats = { missTier = 0, skipLate = 0 }
	end
	return notes
end

local function clearChart()
	if State.mastery.on and State.mode == "main" and State.instrument and State.songId and State.stats
		and Modules.InstrumentMastery and State.difficulty ~= "Easy" then
		local page = Modules.InstrumentMastery.PageOf(State.instrument)
		local acc = labelAccuracy()
		if page and State.stats.missTier == 0 and State.stats.skipLate == 0 and acc and acc >= 0.95 then
			configState.MasteryDone[page] = configState.MasteryDone[page] or {}
			if not configState.MasteryDone[page][State.songId] then
				configState.MasteryDone[page][State.songId] = true
				saveConfig(true)
			end
		end
	end
	State.chartSeq += 1
	State.laneHoldTail = {}
	releaseAll()
	State.chart = nil
	State.rawNotes = nil
	State.targetPlan = nil
	State.roundKey = nil
	State.startTime = nil
	State.instrument = nil
	State.difficulty = nil
	State.songId = nil
	State.songLength = nil
	State.mode = nil
	State.soloAdded = {}
	State.stats = nil
end

local function getSong(songId)
	if not Modules.Notation or not Modules.SongCache then return nil end
	local ok, song = pcall(function()
		return Modules.Notation.Current(songId, Modules.SongCache.Get(songId, 30))
	end)
	if not ok or type(song) ~= "table" or type(song.Charts) ~= "table" then
		return nil
	end
	return song
end

local function setChart(song, songId, instrument, difficulty, soloists, startTime, mode, roundKey, gameThreshold, soloFilter)
	local chartForInstrument = song.Charts[instrument]
	if type(chartForInstrument) ~= "table" then return false end
	if type(chartForInstrument[difficulty]) ~= "table" then
		difficulty = "Normal"
	end
	if type(chartForInstrument[difficulty]) ~= "table" then return false end
	local raw = LOGIC.mergeNotes(chartForInstrument[difficulty], song.SoloBreaks, soloists, instrument, difficulty)
	if soloFilter then
		local filtered = {}
		for _, note in ipairs(raw) do
			if note.Solo and note.Time >= soloFilter.from and note.Time <= soloFilter.to then
				table.insert(filtered, note)
			end
		end
		raw = filtered
	end
	State.rawNotes = raw
	State.startTime = startTime
	State.instrument = instrument
	State.difficulty = difficulty
	State.songId = songId
	State.songLength = tonumber(song.Length)
	State.mode = mode
	State.roundKey = roundKey
	State.soloAdded = {}
	if type(soloists) == "table" then
		for i, soloist in ipairs(soloists) do
			if soloist == instrument then
				State.soloAdded[i] = true
			end
		end
	end
	State.gameThreshold = gameThreshold or -math.huge
	local judgedAtBuild = judgedAt(startTime)
	buildQueue(raw, { mode = "fresh", gameThreshold = State.gameThreshold, judged = judgedAtBuild })
	State.refreshLaneKeys()
	findAccuracyLabel()
	return true
end

local lastSyncClock = -math.huge
local function requestSync()
	if not Modules.Request or os.clock() - lastSyncClock < 2 then return end
	lastSyncClock = os.clock()
	pcall(function() Modules.Request:FireServer("Sync") end)
end

local function applySkipThreshold(judged)
	if not State.chart then return end
	local acc = labelAccuracy()
	for _, note in ipairs(State.chart) do
		if not note.Done and note.Time < judged - 0.17 then
			note.Done = true
			note.Assigned = false
			note.ActualWeight = acc or 0
		end
	end
	recomputePlan(State.chart)
end

State.onToggleOn = function()
	local judged = judgedNow()
	if judged and State.chart then
		applySkipThreshold(judged)
	elseif State.modulesReady and not State.chart then
		requestSync()
	end
end

local presetRebuildSeq = 0
State.onPresetChanged = function()
	if not State.chart or not State.rawNotes then return end
	presetRebuildSeq += 1
	local seq = presetRebuildSeq
	task.delay(0.25, function()
		if not State.alive or seq ~= presetRebuildSeq then return end
		if not State.chart or not State.rawNotes then return end
		buildQueue(State.rawNotes, { mode = "retarget" })
	end)
end


local seatLossRoundKey = nil
local function buildMain(payload, isRejoin)
	local instrument = nil
	for part, userId in pairs(payload.Seats or {}) do
		if userId == LocalPlayer.UserId then
			instrument = part
		end
	end
	if not instrument or type(payload.StartTime) ~= "number" or not payload.SongId then
		return false
	end
	State.buildSeq += 1
	local buildToken = State.buildSeq
	local seqAtStart = State.chartSeq
	local song = getSong(payload.SongId)
	if not song or not State.alive or seqAtStart ~= State.chartSeq then return false end
	if buildToken ~= State.buildSeq then return false end
	if State.mode == "practice" and State.chart then return false end
	if payload.Seats and payload.Seats.Soloist and payload.SoloistInstrument and Modules.Soloist then
		pcall(Modules.Soloist.Apply, song, payload.SoloistInstrument)
	end
	local difficulty = payload.Difficulty and payload.Difficulty[instrument] or "Normal"
	local _, songTime = judgedAt(payload.StartTime)
	local joinedAt = payload.JoinedAt and tonumber(payload.JoinedAt[instrument]) or nil
	local gameThreshold = joinedAt or -math.huge
	if isRejoin then
		gameThreshold = math.max(songTime, gameThreshold)
		if State.submittedRound ~= nil and State.submittedRound == payload.Round then
			local chart = song.Charts[instrument] and song.Charts[instrument][difficulty]
			local hasFuture = false
			if type(chart) == "table" then
				for _, note in ipairs(chart) do
					if type(note.Time) == "number" and note.Time > songTime + 3 then
						hasFuture = true
						break
					end
				end
			end
			if not hasFuture then
				return false
			end
		end
	end
	return setChart(song, payload.SongId, instrument, difficulty, payload.Soloists or {},
		payload.StartTime, "main", payload.Round, gameThreshold, nil)
end

local function adoptSolo(payload)
	if not State.chart or State.mode ~= "main" or not State.rawNotes then return end
	local instrument = State.instrument
	local difficulty = payload.Difficulty and payload.Difficulty[instrument] or State.difficulty or "Normal"
	State.buildSeq += 1
	local buildToken = State.buildSeq
	local seqAtStart = State.chartSeq
	local roundAtStart = State.roundKey
	local song = getSong(State.songId)
	if not song or not State.alive or seqAtStart ~= State.chartSeq then return end
	if buildToken ~= State.buildSeq then return end
	if State.mode ~= "main" or State.roundKey ~= roundAtStart or not State.rawNotes then return end
	local added = 0
	for i, soloBreak in ipairs(song.SoloBreaks or {}) do
		if payload.Soloists and payload.Soloists[i] == instrument and not State.soloAdded[i] then
			State.soloAdded[i] = true
			local chart = soloBreak.Charts and soloBreak.Charts[instrument]
				and soloBreak.Charts[instrument][difficulty]
			if type(chart) == "table" then
				for _, note in ipairs(chart) do
					if type(note.Time) == "number" and type(note.Lane) == "number" then
						table.insert(State.rawNotes, {
							Time = note.Time, Lane = note.Lane, Length = note.Length or 0, Solo = true,
						})
						added += 1
					end
				end
			end
		end
	end
	if added > 0 then
		table.sort(State.rawNotes, function(a, b)
			if a.Time == b.Time then return a.Lane < b.Lane end
			return a.Time < b.Time
		end)
		buildQueue(State.rawNotes, { mode = "adopt" })
	end
end


local function masteryFire(op, arg)
	if not Modules.Request then return false end
	local ok = pcall(function() Modules.Request:FireServer(op, arg) end)
	return ok
end
local function setWaitAudience(on)
	if State.mastery.waitAudienceSet == on then return end
	if masteryFire("WaitInAudience", on) then State.mastery.waitAudienceSet = on end
end
local function ensureDifficulty(target)
	if LocalPlayer:GetAttribute("OrchestraDifficulty") == target then return true end
	if not Modules.Request then
		if os.clock() - State.mastery.diffLastFire >= 3 then
			State.mastery.diffLastFire = os.clock()
		end
		return false
	end
	if os.clock() - State.mastery.diffLastFire < 3 then return false end
	State.mastery.diffLastFire = os.clock()
	LocalPlayer:SetAttribute("OrchestraDifficulty", target)
	local ok = masteryFire("SetMyDifficulty", target)
	return ok
end
local function ensureUltraDifficulty()
	return ensureDifficulty("Ultra")
end
local function forceFlawless()
	if configState.Preset ~= "FLAWLESS" then
		configState.Preset = "FLAWLESS"
		refreshPresetVisual()
		refreshSliders()
		if State.onPresetChanged then State.onPresetChanged() end
	end
	if not State.toggles.PERFECT then
		setMode(true)
	end
end
local function masteryProgress()
	if not Modules.InstrumentMastery then return nil end
	local ok, decoded = pcall(Modules.InstrumentMastery.Decode, LocalPlayer:GetAttribute("OrchestraInstMastery"))
	if not ok or type(decoded) ~= "table" then return nil end
	return decoded
end
local MASTERY_NEXT = { "D x1", "B x3", "A x5", "S x5", "FC x3" }
local MASTERY_NEXT_NEED = { 1, 3, 5, 5, 3 }
local function masteryStarsText(stars)
	stars = math.clamp(math.floor(tonumber(stars) or 0), 0, 5)
	return string.rep("\u{2605}", stars) .. string.rep("\u{2606}", 5 - stars) .. " " .. stars .. "/5"
end
local function masteryNextText(cand)
	local idx = (cand.stars or 0) + 1
	if idx > 5 then return "-" end
	local count = cand.counts and tonumber(cand.counts[idx]) or 0
	return MASTERY_NEXT[idx] .. " \u{00B7} " .. count .. "/" .. MASTERY_NEXT_NEED[idx]
end
local function masteryTotalInfo()
	local progress = masteryProgress()
	local pages = Modules.InstrumentMastery and Modules.InstrumentMastery.Pages or {}
	local total, maxTotal = 0, #pages * 5
	if progress then
		for _, page in ipairs(pages) do
			local e = progress[page]
			total += math.clamp(tonumber(e and e.Stars) or 0, 0, 5)
		end
	end
	return total, maxTotal
end
local function masteryInfoFor(cand, seatText, status, detail)
	local total, maxTotal = masteryTotalInfo()
	State.setMasteryInfo({
		TARGET = cand and cand.page or nil,
		LEVEL = cand and (math.clamp(math.floor(tonumber(cand.stars) or 0), 0, 5) .. "/5") or "-",
		STARS = cand and masteryStarsText(cand.stars) or "-",
		NEXT = cand and masteryNextText(cand) or "-",
		SEAT = seatText or "-",
		TOTAL = maxTotal > 0 and (total .. "/" .. maxTotal) or "-",
		BAR = maxTotal > 0 and total / maxTotal or 0,
		STATUS = status, DETAIL = detail,
	})
end
local function songTitleFor(songId)
	local m = State.mastery
	if not songId then return "-" end
	local cached = m.songTitleCache[songId]
	if cached then return cached end
	local title = nil
	if Modules.SongCache and Modules.SongCache.Info then
		local ok, t = pcall(Modules.SongCache.Info, songId)
		if ok and type(t) == "string" and t ~= "" then title = t end
	end
	title = title or tostring(songId)
	if title ~= songId then m.songTitleCache[songId] = title end
	return title
end
local function setMasterySong(songId, length)
	local m = State.mastery
	m.songFetchSeq += 1
	m.songFetchingId, m.songFailedId = nil, nil
	m.lastSongId = songId
	m.lastSongLen = type(length) == "number" and length or nil
	local title = songTitleFor(songId)
	local dur = LOGIC.songDurationText(m.lastSongLen)
	m.songDurText = dur
	State.resetSongMarquee()
	State.setSongRow(title, dur)
end
local function updateMasterySong(payload)
	local m = State.mastery
	if not payload or not payload.SongId then return end
	if payload.Phase ~= "Playing" and payload.Phase ~= "Lobby" then return end
	if payload.Phase == "Lobby" and m.votedRound ~= nil and m.votedRound == payload.Round and m.lastSongId ~= nil then
		return
	end
	if payload.Phase == "Playing" then m.votedRound = nil end
	local songId = payload.SongId
	if m.lastSongId == songId and m.lastSongLen ~= nil then
		return
	end
	if m.songFetchingId == songId or m.songFailedId == songId then return end
	m.lastSongId, m.lastSongLen = songId, nil
	local title = songTitleFor(songId)
	m.songDurText = ""
	State.resetSongMarquee()
	State.setSongRow(title, "")
	if not Modules.Notation or not Modules.SongCache then return end
	m.songFetchSeq += 1
	local seq = m.songFetchSeq
	m.songFetchingId = songId
	task.spawn(function()
		local song = getSong(songId)
		if m.songFetchingId == songId then m.songFetchingId = nil end
		if not State.alive or not m.on or m.songFetchSeq ~= seq or m.lastSongId ~= songId then return end
		if song and type(song.Length) == "number" then
			setMasterySong(songId, song.Length)
		else
			m.songFailedId = songId
		end
	end)
end
task.spawn(function()
	while State.alive do
		task.wait(0.3)
		local m = State.mastery
		if m.on and m.lastSongId then
			local payload = m.lastPayload
			local dur
			if m.lastSongLen and payload and payload.Phase == "Playing" and State.startTime
				and State.songId == m.lastSongId then
				local remaining = m.lastSongLen - (smoothServerTime() - State.startTime)
				dur = LOGIC.countdownDurationText(m.lastSongLen, remaining)
			else
				dur = LOGIC.songDurationText(m.lastSongLen)
			end
			if m.songDurText ~= dur then
				m.songDurText = dur
				State.setSongDuration(dur)
			end
		end
	end
end)
local function masteryCandidates(payload)
	local progress = masteryProgress()
	if not progress or not Modules.Config or not Modules.InstrumentMastery then return nil end
	local claimed = payload and payload.Claimed or {}
	local seatsByPage = {}
	for _, inst in ipairs(Modules.Config.PartOrder or {}) do
		local page = Modules.InstrumentMastery.PageOf(inst)
		if page then
			seatsByPage[page] = seatsByPage[page] or {}
			table.insert(seatsByPage[page], inst)
		end
	end
	local out = {}
	for _, page in ipairs(Modules.InstrumentMastery.Pages or {}) do
		local entry = progress[page] or { Stars = 0, Counts = { 0, 0, 0, 0, 0 } }
		local stars = tonumber(entry.Stars) or 0
		State.mastery.pageStars[page] = math.clamp(math.floor(stars), 0, 5)
		do
			local bestSeat, bestKind = nil, nil
			for _, seat in ipairs(seatsByPage[page] or { page }) do
				local locked = Modules.Config.LockedFor(seat, LocalPlayer)
				local holder = claimed[seat]
				if holder and holder > 0 and not Players:GetPlayerByUserId(holder) then holder = nil end
				local kind = nil
				if holder == LocalPlayer.UserId then kind = "mine"
				elseif not holder and not locked then kind = "free" end
				if kind == "mine" then bestSeat, bestKind = seat, kind
					break end
				if kind == "free" and (not bestSeat or seat == page) then bestSeat, bestKind = seat, kind end
			end
			local cand = { page = page, stars = stars, counts = entry.Counts,
				seat = bestSeat, mine = bestKind == "mine", free = bestKind == "free",
				locked = bestSeat == nil and Modules.Config.LockedFor(page, LocalPlayer) ~= nil }
			cand.score = LOGIC.masteryScore(cand)
			cand.need = LOGIC.masteryNeed(stars, entry.Counts)
			table.insert(out, cand)
		end
	end
	table.sort(out, function(a, b)
		local sa, sb = a.score or -1e9, b.score or -1e9
		if sa == sb then return a.page < b.page end
		return sa > sb
	end)
	return out
end
local function masteryVote(payload, cand)
	if not cand or not payload or type(payload.VoteOptions) ~= "table" or #payload.VoteOptions == 0 then return end
	if payload.Phase ~= "Lobby" and payload.Phase ~= "Results" then return end
	local voteRound = payload.Round
	local key = tostring(voteRound) .. "|" .. table.concat(payload.VoteOptions, ",") .. "|" .. cand.page
	if State.mastery.votedKey == key then return end
	State.mastery.votedKey = key
	task.spawn(function()
		local best, bestScore, bestLen = nil, math.huge, nil
		for _, songId in ipairs(payload.VoteOptions) do
			if not State.mastery.on or not State.alive then return end
			local song = getSong(songId)
			local notes = 0
			if song and song.Charts then
				local chart = song.Charts[cand.seat or cand.page] or song.Charts[cand.page]
				if type(chart) == "table" and type(chart.Ultra) == "table" then notes = #chart.Ultra elseif type(chart) == "table" and type(chart.Normal) == "table" then notes = #chart.Normal end
			end
			local repeated = configState.MasteryDone[cand.page] and configState.MasteryDone[cand.page][songId] == true
			local score = LOGIC.voteScore(song and song.Length, notes, repeated)
			if score < bestScore then best, bestScore, bestLen = songId, score, song and song.Length end
		end
		if best and State.mastery.on then
			local latest = State.mastery.lastPayload
			if latest and latest.Round == voteRound and (latest.Phase == "Lobby" or latest.Phase == "Results") then
				masteryFire("Vote", best)
				State.mastery.votedRound = voteRound
				setMasterySong(best, bestLen)
				State.setMasteryInfo({ STATUS = "VOTED", DETAIL = LOGIC.masterySongText(songTitleFor(best), bestLen) })
			else
				if State.mastery.votedKey == key then State.mastery.votedKey = nil end
			end
		end
	end)
end
local function clearQueued()
	local clearQueue = clear_teleport_queue or clearteleportqueue
	if clearQueue then pcall(clearQueue) end
end
local function masteryHop(reason, manual, force)
	local m = State.mastery
	local guardOk = LOGIC.hopGuard({ on = m.on, pending = m.hopPending ~= nil,
		busy = m.hopBusy, force = force, manual = manual,
		autoHop = configState.AutoServerHop, backoff = os.clock() < m.hopBackoffUntil })
	if not guardOk then return false end
	m.hopBusy = true
	m.hopGen += 1
	local gen = m.hopGen
	task.spawn(function()
		local function fail(msg)
			if gen ~= m.hopGen then return end
			m.hopFails += 1
			local backoff = math.min(60, 5 * 2 ^ math.min(m.hopFails - 1, 4))
			m.hopBackoffUntil = os.clock() + backoff
			m.hopBusy = false
			m.hopPending = nil
			clearQueued()
			State.setMasteryInfo({ SEAT = "TAKEN", STATUS = "HOP FAILED " .. backoff .. "s", DETAIL = msg })
		end
		State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOPPING", DETAIL = reason })
		local url = LOGIC.hopServersUrl(game.PlaceId)
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if not ok or type(body) ~= "string" then
			fail("HttpGet failed")
			return
		end
		local okJson, decoded = pcall(function() return HttpService:JSONDecode(body) end)
		if not okJson or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
			fail("Server list unavailable")
			return
		end
		local cands = LOGIC.hopCandidates(decoded.data, game.JobId, configState.TriedJobs)
		if #cands == 0 then
			configState.TriedJobs = {}
			saveConfig(true)
			fail("No quiet server, tried reset")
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
		for _, srv in ipairs(cands) do
			if gen ~= m.hopGen or not m.on or not State.alive then
				clearQueued()
				m.hopBusy = false
				m.hopPending = nil
				return
			end
			local freshOk = LOGIC.hopGuard({ on = m.on, pending = false,
				busy = false, force = force, manual = manual,
				autoHop = configState.AutoServerHop, backoff = false })
			if not freshOk then
				clearQueued()
				m.hopBusy = false
				return
			end
			table.insert(configState.TriedJobs, srv.id)
			while #configState.TriedJobs > 50 do table.remove(configState.TriedJobs, 1) end
			saveConfig(true)
			local teleportService = game:GetService("TeleportService")
			local sent = false
			local okAsync, resAsync = pcall(function()
				local opts = Instance.new("TeleportOptions")
				opts.ServerInstanceId = srv.id
				return teleportService:TeleportAsync(game.PlaceId, { LocalPlayer }, opts)
			end)
			if okAsync and not (type(resAsync) == "table" and resAsync.Success == false) then
				sent = true
			else
				sent = pcall(function()
					teleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
				end)
			end
			if sent then
				m.hopPending = { jobId = game.JobId, targetJob = srv.id, at = os.clock() }
				m.hopBusy = false
				State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOP PENDING", DETAIL = "Teleport sent" })
				return
			end
			task.wait(2)
		end
		fail("All candidates exhausted")
	end)
	return true
end
function State.masteryHopNow()
	local m = State.mastery
	if not m.on then
		State.setMasteryStatus("OFF", "Turn AUTO MASTERY on first")
		return
	end
	if m.hopPending then
		State.setMasteryStatus("HOP PENDING", "Teleport already sent")
		return
	end
	if m.hopBusy then
		State.setMasteryStatus("HOPPING", "Hop already running")
		return
	end
	local payload = m.lastPayload
	local seatedProgress = false
	local freeSeat = false
	if payload then
		local cands = masteryCandidates(payload)
		local seatedPage = nil
		for part, userId in pairs(payload.Seats or {}) do
			if userId == LocalPlayer.UserId and Modules.InstrumentMastery then
				seatedPage = Modules.InstrumentMastery.PageOf(part)
			end
		end
		if cands then
			for _, c in ipairs(cands) do
				if seatedPage and c.page == seatedPage and c.stars < 5 and not c.locked then
					seatedProgress = true
				end
				if m.target and c.page == m.target and (c.mine or c.free) then
					freeSeat = true
				end
			end
		end
	end
	local bypassable = seatedProgress or freeSeat or os.clock() < m.hopBackoffUntil
	if bypassable and os.clock() >= m.hopArmUntil then
		m.hopArmUntil = os.clock() + 3
		if State.setHopButtonText then State.setHopButtonText("CLICK AGAIN TO HOP") end
		State.setMasteryStatus("CLICK AGAIN TO HOP", seatedProgress and "Progress seat" or freeSeat and "Seat is free" or "Hop backoff")
		task.delay(3, function()
			if State.alive and os.clock() >= m.hopArmUntil and State.setHopButtonText then
				State.setHopButtonText("NO SEAT? HOP NOW!")
			end
		end)
		return
	end
	local force = bypassable and os.clock() < m.hopArmUntil
	m.hopArmUntil = 0
	if State.setHopButtonText then State.setHopButtonText("NO SEAT? HOP NOW!") end
	masteryHop("manual HOP NOW", true, force)
end
function State.setMasterySelect(name)
	local m = State.mastery
	m.allTakenSince = nil
	m.hopArmUntil = 0
	if m.hopPending then
		m.hopPending = nil
		clearQueued()
	end
	local payload = m.lastPayload
	local playingProgress = false
	if m.on and payload and payload.Phase == "Playing" and State.instrument
		and Modules.InstrumentMastery then
		local page = Modules.InstrumentMastery.PageOf(State.instrument)
		if page and (m.pageStars[page] or 0) < 5 then playingProgress = true end
	end
	if not playingProgress then
		m.activeSelect = name
		if name ~= "AUTO" then
			configState.MasteryLock = name
			saveConfig(true)
		end
	end
	if State.refreshMasterySelect then State.refreshMasterySelect() end
	if m.on and State.masteryEvaluate then State.masteryEvaluate(m.lastPayload) end
end
function State.masteryEvaluate(payload)
	local m = State.mastery
	if not m.on or not State.alive then return end
	if payload then m.lastPayload = payload end
	payload = payload or m.lastPayload
	forceFlawless()
	ensureUltraDifficulty()
	if m.hopPending then
		if game.JobId ~= m.hopPending.jobId then
			m.hopPending = nil
		elseif os.clock() - m.hopPending.at >= 20 then
			m.hopPending = nil
			clearQueued()
			m.hopFails += 1
			local backoff = math.min(60, 5 * 2 ^ math.min(m.hopFails - 1, 4))
			m.hopBackoffUntil = os.clock() + backoff
			State.setMasteryInfo({ STATUS = "HOP FAILED " .. backoff .. "s", DETAIL = "Teleport timed out" })
		else
			local left = math.ceil(20 - (os.clock() - m.hopPending.at))
			State.setMasteryInfo({ SEAT = "HOPPING", STATUS = "HOP PENDING", DETAIL = "Teleport sent " .. left .. "s" })
			return
		end
	end
	if not payload then
		State.resetSongMarquee()
		State.setMasteryInfo({ LEVEL = "-", STARS = "-", NEXT = "-", SEAT = "-", SONG = "-", STATUS = "WAITING", DETAIL = "State sync..." })
		requestSync()
		return
	end
	updateMasterySong(payload)
	local cands = masteryCandidates(payload)
	if not cands then
		State.resetSongMarquee()
		State.setMasteryInfo({ LEVEL = "-", STARS = "-", NEXT = "-", SEAT = "-", SONG = "-", STATUS = "WAITING", DETAIL = "Modules..." })
		return
	end
	local pages = Modules.InstrumentMastery.Pages or {}
	local select = LOGIC.validMasterySelect(configState.MasterySelect, pages)
	if select ~= configState.MasterySelect then
		configState.MasterySelect = select
		saveConfig(true)
	end
	local seatedPage = nil
	for part, userId in pairs(payload.Seats or {}) do
		if userId == LocalPlayer.UserId and Modules.InstrumentMastery then
			seatedPage = Modules.InstrumentMastery.PageOf(part)
		end
	end
	local seatedProgress = false
	if seatedPage then
		for _, c in ipairs(cands) do
			if c.page == seatedPage and c.stars < 5 and not c.locked then seatedProgress = true end
		end
	end
	if not m.activeSelect then m.activeSelect = select end
	if payload.Phase ~= "Playing" or not seatedProgress then
		if m.activeSelect ~= select then
			m.activeSelect = select
			m.allTakenSince = nil
		end
	end
	local activeSelect = LOGIC.validMasterySelect(m.activeSelect, pages)
	local best, newLock = LOGIC.masteryPickSelect(cands, activeSelect, configState.MasteryLock, seatedPage, pages)
	if not best then
		State.setMasteryInfo({ STATUS = "WAITING", DETAIL = "Target unavailable" })
		return
	end
	m.target = best.page
	if State.refreshMasterySelect then State.refreshMasterySelect() end
	if activeSelect == "AUTO" and newLock ~= configState.MasteryLock then
		configState.MasteryLock = newLock
		saveConfig(true)
	end
	local allMax = true
	for _, c in ipairs(cands) do
		if c.stars < 5 and not c.locked then allMax = false end
	end
	if best.stars >= 5 then
		setWaitAudience(false)
		m.allTakenSince = nil
		local status = activeSelect == "AUTO" and "COMPLETE" or "MAXED"
		masteryInfoFor(best, "-", status, activeSelect == "AUTO" and "Maestro grind complete" or "Target already maxed")
		if State.setMastery then
			State.setMastery(false, false)
			masteryInfoFor(best, "-", status, activeSelect == "AUTO" and "Maestro grind complete" or "Target already maxed")
		end
		return
	end
	if allMax or best.score == nil then
		setWaitAudience(false)
		m.allTakenSince = nil
		masteryInfoFor(best, "LOCKED", "LOCKED", "Pass/level locked, not hopping")
		return
	end
	if payload.Phase == "Playing" and seatedProgress then
		setWaitAudience(false)
		m.allTakenSince = nil
		local playing = best
		for _, c in ipairs(cands) do
			if c.page == seatedPage then playing = c end
		end
		masteryInfoFor(playing, string.upper(seatedPage) .. " MINE", "PLAYING",
			activeSelect ~= select and "Target next window" or "Need " .. playing.need .. " more")
		return
	end
	if best.mine or best.free then
		setWaitAudience(false)
		m.allTakenSince = nil
		masteryInfoFor(best, string.upper(tostring(best.seat)) .. (best.mine and " MINE" or " FREE"), best.mine and "SEATED" or "TAKING SEAT", "Need " .. best.need .. " more")
		if not best.mine and best.seat then
			local last = m.lastSeatFire[best.seat] or 0
			if os.clock() - last >= 3 then
				m.lastSeatFire[best.seat] = os.clock()
				if LocalPlayer:GetAttribute("OrchestraMember") then
					masteryFire("PickPart", best.seat)
				else
					masteryFire("JoinOrchestra", best.seat)
				end
			end
		end
		masteryVote(payload, best)
		return
	end
	setWaitAudience(true)
	masteryVote(payload, best)
	if seatedProgress then
		m.allTakenSince = nil
		masteryInfoFor(best, "TAKEN", "SEAT TAKEN", "Progress seat, not hopping")
		return
	end
	if not configState.AutoServerHop then
		m.allTakenSince = nil
		masteryInfoFor(best, "TAKEN", "SEAT TAKEN", "Waiting, AUTO SERVER HOP off")
		return
	end
	if not m.allTakenSince then m.allTakenSince = os.clock() end
	local waited = os.clock() - m.allTakenSince
	if waited < 3 then
		masteryInfoFor(best, "TAKEN", "NO SEAT", "Hopping in " .. math.ceil(3 - waited) .. "s")
		return
	end
	masteryInfoFor(best, "TAKEN", "NO SEAT", "Hopping to quiet server")
	local guardOk = LOGIC.hopGuard({ on = m.on, pending = m.hopPending ~= nil,
		busy = m.hopBusy, manual = false, autoHop = configState.AutoServerHop,
		seatedProgress = seatedProgress, freeSeat = false,
		backoff = os.clock() < m.hopBackoffUntil })
	if guardOk then
		masteryHop("no free seat for " .. best.page, false, false)
	end
end
function State.setMastery(on, userAction)
	local m = State.mastery
	on = on == true
	if m.on == on and userAction then
		if State.masteryVisual then State.masteryVisual(on, false) end
		return
	end
	m.on = on
	configState.AutoMastery = on
	if on then
		if not configState.MasterySaved then
			configState.MasterySaved = { Preset = configState.Preset, AutoPlay = configState.AutoPlay, Difficulty = LocalPlayer:GetAttribute("OrchestraDifficulty") }
		end
		m.activeSelect = configState.MasterySelect
		m.allTakenSince = nil
		m.votedKey = nil
		m.votedRound = nil
		m.lastSongId, m.lastSongLen = nil, nil
		State.resetSongMarquee()
		m.songFetchingId, m.songFailedId = nil, nil
		m.songFetchSeq += 1
		saveConfig(true)
		forceFlawless()
		ensureUltraDifficulty()
		State.setMasteryInfo({ SONG = "-", STATUS = "STARTING", DETAIL = "" })
		requestSync()
		State.masteryEvaluate(m.lastPayload)
	else
		m.allTakenSince = nil
		m.hopArmUntil = 0
		m.hopGen += 1
		m.hopBusy = false
		m.hopPending = nil
		clearQueued()
		if State.setHopButtonText then State.setHopButtonText("NO SEAT? HOP NOW!") end
		setWaitAudience(false)
		local saved = configState.MasterySaved
		configState.MasterySaved = nil
		saveConfig(true)
		if saved and saved.Difficulty and saved.Difficulty ~= "Ultra" then
			m.diffLastFire = 0
			ensureDifficulty(saved.Difficulty)
		end
		if saved then
			configState.Preset = saved.Preset
			refreshPresetVisual()
			refreshSliders()
			if State.onPresetChanged then State.onPresetChanged() end
			setMode(saved.AutoPlay)
			saveConfig(true)
		end
		m.votedRound = nil
		m.lastSongId, m.lastSongLen = nil, nil
		State.resetSongMarquee()
		m.songFetchingId, m.songFailedId = nil, nil
		m.songFetchSeq += 1
		State.setMasteryInfo({ LEVEL = "-", STARS = "-", NEXT = "-", SEAT = "-", SONG = "-", STATUS = "OFF", DETAIL = "" })
	end
	if State.masteryVisual then State.masteryVisual(on, false) end
end

task.spawn(function()
	while State.alive do
		task.wait(0.5)
		if State.alive and State.mastery.on and State.masteryEvaluate then
			pcall(State.masteryEvaluate, State.mastery.lastPayload)
		end
	end
end)
local stateSeq = 0
local function onState(payload)
	if type(payload) ~= "table" then return end
	State.mastery.lastPayload = payload
	if State.mastery.on then task.defer(function() if State.alive then State.masteryEvaluate(payload) end end) end
	if State.mode == "practice" and State.chart then
		return
	end
	stateSeq += 1
	local seq = stateSeq
	if payload.Phase ~= "Playing" then
		State.buildSeq += 1
		if State.mode == "main" then
			clearChart()
		end
		seatLossRoundKey = nil
		return
	end
	local instrument = nil
	for part, userId in pairs(payload.Seats or {}) do
		if userId == LocalPlayer.UserId then
			instrument = part
		end
	end
	if not instrument then
		State.buildSeq += 1
		if State.mode == "main" and State.chart then
			seatLossRoundKey = State.roundKey
			State.submittedRound = State.roundKey
			clearChart()
		end
		return
	end
	local isNewRound = State.mode ~= "main" or not State.chart
		or State.roundKey ~= payload.Round or State.instrument ~= instrument
		or State.startTime ~= payload.StartTime
	if isNewRound then
		local isRejoin = seatLossRoundKey ~= nil and seatLossRoundKey == payload.Round
		task.defer(function()
			if not State.alive or seq ~= stateSeq then return end
			if State.mode == "practice" and State.chart then return end
			if buildMain(payload, isRejoin) then
				seatLossRoundKey = nil
			end
		end)
	else
		task.defer(function()
			if not State.alive or seq ~= stateSeq then return end
			adoptSolo(payload)
		end)
	end
end

local practiceAnchorServer = nil
local function notePracticeAnchor()
	practiceAnchorServer = workspace:GetServerTimeNow()
end
table.insert(State.connections, LocalPlayer:GetAttributeChangedSignal("OrchestraSoloPractising"):Connect(function()
	if LocalPlayer:GetAttribute("OrchestraSoloPractising") then
		notePracticeAnchor()
	end
end))

local function normalizePractice(song, instrument, difficulty)
	if not instrument or type(song.Charts[instrument]) ~= "table" then
		instrument = "Violin"
	end
	if difficulty == "Hard" then
		difficulty = "Extreme"
	end
	if difficulty ~= "Easy" and difficulty ~= "Extreme" and difficulty ~= "Ultra" then
		difficulty = "Normal"
	end
	return instrument, difficulty
end

local practiceSeq = 0
local function buildTutorial(anchorServer)
	if State.mode == "practice" and State.chart then return end
	if not anchorServer or math.abs(workspace:GetServerTimeNow() - anchorServer) > 0.75 then
		return
	end
	State.buildSeq += 1
	local buildToken = State.buildSeq
	local seqAtStart = practiceSeq
	local song = getSong("Practice")
	if not song or not State.alive or seqAtStart ~= practiceSeq then return end
	if buildToken ~= State.buildSeq then return end
	local startTime = anchorServer + 2
	setChart(song, "Practice", "Violin", "Normal", { "Violin" }, startTime,
		"practice", "Practice" .. tostring(startTime), -math.huge, nil)
end

local function onSoloPractice(songId, index, instrument, difficulty, explicitStart)
	if songId == "Stop" then
		practiceSeq += 1
		if State.mode == "practice" then
			clearChart()
		end
		return
	end
	if type(songId) ~= "string" then return end
	local wasAccepted = LocalPlayer:GetAttribute("OrchestraSoloPractising") == true
	local anchorAtFire = practiceAnchorServer
	if wasAccepted and not (anchorAtFire and math.abs(workspace:GetServerTimeNow() - anchorAtFire) <= 0.75) then
		return
	end
	practiceSeq += 1
	local seq = practiceSeq
	task.spawn(function()
		local anchor = nil
		if wasAccepted then
			if anchorAtFire and math.abs(workspace:GetServerTimeNow() - anchorAtFire) <= 0.75 then
				anchor = anchorAtFire
			else
				return
			end
		else
			local deadline = os.clock() + 1.5
			while os.clock() < deadline do
				if not State.alive or seq ~= practiceSeq then return end
				if LocalPlayer:GetAttribute("OrchestraSoloPractising") == true then
					anchor = workspace:GetServerTimeNow()
					break
				end
				task.wait()
			end
			if not anchor then
				return
			end
		end
		State.buildSeq += 1
		local buildToken = State.buildSeq
		local song = getSong(songId)
		if not song or not State.alive or seq ~= practiceSeq then return end
		if buildToken ~= State.buildSeq then return end
		if LocalPlayer:GetAttribute("OrchestraSoloPractising") ~= true then return end
		instrument, difficulty = normalizePractice(song, instrument, difficulty)
		if index == "Full" then
			local soloists = {}
			for i in ipairs(song.SoloBreaks or {}) do
				soloists[i] = instrument
			end
			local startTime = type(explicitStart) == "number" and explicitStart or anchor + 2
			setChart(song, songId, instrument, difficulty, soloists, startTime,
				"practice", "SoloPractice" .. tostring(startTime), -math.huge, nil)
		elseif type(index) == "number" then
			local soloBreak = song.SoloBreaks and song.SoloBreaks[index]
			if not soloBreak then return end
			local offset = (soloBreak.Announce or soloBreak.Start) - 2.5
			local startTime = anchor - offset
			local soloists = { [index] = instrument }
			setChart(song, songId, instrument, difficulty, soloists, startTime,
				"practice", "SoloSection" .. tostring(startTime), -math.huge,
				{ from = soloBreak.Start - 0.01, to = soloBreak.End + 0.01 })
		end
	end)
end

local function planDone(note, weight, wasAssigned)
	note.ActualWeight = weight
	local plan = State.targetPlan
	if not plan then return end
	plan.done += 1
	plan.expectedWeight += weight
	if wasAssigned then
		plan.projectedWeight += weight - (note.TargetWeight or 0)
	else
		plan.projectedWeight += weight
		plan.remaining = math.max(0, plan.remaining - 1)
	end
end

table.insert(State.connections, RunService.Heartbeat:Connect(function(dt)
	if not State.alive then return end
	local nowClock = os.clock()
	local gap = State.lastHeartbeatClock and (nowClock - State.lastHeartbeatClock) or dt
	State.lastHeartbeatClock = nowClock
	if dt > 0 and dt < 0.25 then
		State.frameEma = State.frameEma * 0.9 + dt * 0.1
	end
	if not State.chart or not State.startTime then return end
	local judged, songTime = judgedNow()
	if not judged then return end
	for i = #State.releases, 1, -1 do
		local rel = State.releases[i]
		if judged >= rel.at then
			table.remove(State.releases, i)
			if State.laneDown[rel.lane] == rel.token then
				releaseLane(rel.lane)
			end
		end
	end
	if State.songLength and songTime > State.songLength + 1.5 then
		clearChart()
		return
	end
	if not State.toggles.PERFECT then
		return
	end
	local lead = LOGIC.clamp(State.frameEma * 0.9, 0.004, 0.012)
	local touchNoKeyboard = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local goodWindow = touchNoKeyboard and math.max(LOGIC.GOOD_WINDOW, 0.15) or LOGIC.GOOD_WINDOW
	local lateGrace = touchNoKeyboard and 0.09 or 0.05
	if Modules.Config and type(Modules.Config.LateGrace) == "number" then
		lateGrace = Modules.Config.LateGrace
	end
	local baseLateCap = goodWindow + lateGrace
	local chart = State.chart
	local plan = State.targetPlan
	if configState.Preset == "SCORE" and plan then
		local mid = (math.min(configState.Target.Min, configState.Target.Max)
			+ math.max(configState.Target.Min, configState.Target.Max)) / 200
		for i = State.ptr, #chart do
			local note = chart[i]
			if note.Time - judged > 0.45 then break end
			if not note.Done and note.TargetDelta == nil and not note.MissTier then
				local actualWeight = plan.projectedWeight
				if plan.done >= 10 then
					local acc = labelAccuracy()
					if acc then
						actualWeight = acc * plan.done + (plan.projectedWeight - plan.expectedWeight)
					end
				end
				local required = LOGIC.requiredAvg(mid, plan.total, actualWeight, plan.remaining)
				local tier = LOGIC.targetTier(required, math.random())
				local prevGap = note.PrevSameLaneTime and (note.Time - note.PrevSameLaneTime) or nil
				local nextGap = note.NextSameLaneTime and (note.NextSameLaneTime - note.Time) or nil
				local target, actualTier = LOGIC.tierTarget(tier, note.Drift or 0, gauss(),
					math.random() < 0.5 and -1 or 1, prevGap, nextGap)
				note.MissTier = actualTier == "Miss"
				note.TargetDelta = target
				note.TargetWeight = LOGIC.TIER_WEIGHT[actualTier]
				note.Assigned = true
				plan.projectedWeight += note.TargetWeight
				plan.remaining = math.max(0, plan.remaining - 1)
			end
		end
	end
	for i = State.ptr, #chart do
		local note = chart[i]
		if note.Time - judged > 0.45 then break end
		if note.Done then continue end
		if note.MissTier then
			if judged >= note.Time then
				note.Done = true
				if State.stats then State.stats.missTier += 1 end
				planDone(note, 0, configState.Preset == "SCORE")
			end
			continue
		end
		local lateCap = baseLateCap
		if gap >= 0.12 and judged - (note.Time + baseLateCap) <= gap + 0.05 then
			lateCap = baseLateCap + math.min(0.25, gap + 0.05)
		end
		local decision = LOGIC.pressDecision(judged, note.Time, note.TargetDelta or 0, lead, lateCap)
		if decision == "wait" then
			continue
		end
		if decision == "skip-late" then
			note.Done = true
			if State.stats then State.stats.skipLate += 1 end
			planDone(note, 0, configState.Preset == "SCORE" and note.TargetWeight ~= nil)
			continue
		end
		local token, pressOk = pressLaneKey(note.Lane)
		if not pressOk then
			continue
		end
		note.Done = true
		local weight = math.abs(note.TargetDelta or 0) <= LOGIC.PERFECT_WINDOW and 1 or 0.6
		planDone(note, weight, configState.Preset == "SCORE")
		if note.Length and note.Length > 0 then
			State.laneHoldTail[note.Lane] = note.Time + note.Length
			scheduleRelease(note.Lane, token, LOGIC.holdReleaseTime(note.Time + note.Length, math.random() * 0.03))
		else
			local releaseAt = LOGIC.tapReleaseTime(judged, note.NextSameLaneTime)
			local holdTail = State.laneHoldTail[note.Lane]
			if holdTail and holdTail > judged then
				local holdRelease = holdTail + 0.04
				if note.NextSameLaneTime then
					holdRelease = math.min(holdRelease, note.NextSameLaneTime - 0.06)
				end
				releaseAt = math.max(releaseAt, holdRelease)
			end
			scheduleRelease(note.Lane, token, releaseAt)
		end
	end
	while State.ptr <= #chart and chart[State.ptr].Done do
		State.ptr += 1
	end
end))

task.spawn(function()
	local orchestra = ReplicatedStorage:WaitForChild("Orchestra", 20)
	if not State.alive or not orchestra then return end
	local function requireModule(name)
		local child = orchestra:WaitForChild(name, 15)
		if not child then return nil end
		local ok, result = pcall(require, child)
		if ok and type(result) == "table" then return result end
		return nil
	end
	Modules.Config = requireModule("Config")
	Modules.Notation = requireModule("Notation")
	Modules.SongCache = requireModule("SongCache")
	Modules.Soloist = requireModule("Soloist")
	Modules.InstrumentMastery = requireModule("InstrumentMastery")
	local remotes = orchestra:WaitForChild("Remotes", 15)
	if not State.alive or not remotes then return end
	Modules.StateRemote = remotes:WaitForChild("State", 15)
	Modules.Request = remotes:WaitForChild("Request", 15)
	State.refreshLaneKeys()
	findAccuracyLabel()
	if Modules.StateRemote then
		table.insert(State.connections, Modules.StateRemote.OnClientEvent:Connect(onState))
	end
	State.modulesReady = Modules.Config ~= nil and Modules.Notation ~= nil and Modules.SongCache ~= nil
	if State.modulesReady then
		requestSync()
		if State.mastery.on then ensureUltraDifficulty() end
		if State.mastery.on and State.masteryEvaluate then State.masteryEvaluate(State.mastery.lastPayload) end
	end
end)

task.spawn(function()
	local playerScripts = LocalPlayer:WaitForChild("PlayerScripts", 20)
	if not State.alive or not playerScripts then return end
	local soloPractice = playerScripts:WaitForChild("OrchestraSoloPractice", 30)
	if soloPractice and State.alive then
		table.insert(State.connections, soloPractice.Event:Connect(onSoloPractice))
	end
	local practice = playerScripts:WaitForChild("OrchestraPractice", 30)
	if practice and State.alive then
		table.insert(State.connections, practice.Event:Connect(function()
			task.defer(function()
				if State.alive and practice:GetAttribute("Practicing") == true
					and LocalPlayer:GetAttribute("OrchestraSoloPractising") ~= true then
					buildTutorial(practiceAnchorServer)
				end
			end)
		end))
		table.insert(State.connections, practice:GetAttributeChangedSignal("Practicing"):Connect(function()
			if practice:GetAttribute("Practicing") == true then
				notePracticeAnchor()
				local anchor = practiceAnchorServer
				task.defer(function()
					if not State.alive then return end
					if practice:GetAttribute("Practicing") ~= true then return end
					if LocalPlayer:GetAttribute("OrchestraSoloPractising") == true then return end
					buildTutorial(anchor)
				end)
			else
				practiceSeq += 1
				if State.mode == "practice" then
					clearChart()
				end
			end
		end))
	end
end)

if configState.AutoMastery then
	State.setMastery(true, false)
end
