local AddOnName, Engine = ...
local E, L, V, P, G = unpack(ElvUI)
local DT = E:GetModule('DataTexts')

local PB = E:NewModule('ProfessionBars', 'AceEvent-3.0', 'AceTimer-3.0')
Engine.PB = PB

local _G = _G
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local format, ipairs, wipe, min, max, tinsert, unpack, select, type = format, ipairs, wipe, min, max, tinsert, unpack, select, type
local strlower, strmatch = strlower, strmatch
local hooksecurefunc = hooksecurefunc
local print = print

PB.MAX_ROWS = 8
PB.PANEL_PREFIX = 'ElvUI_ProfessionBarsRow'

-- Profession keys match the datatext names from ElvUI_ProfessionDatatexts:
-- 'Profession_<key>' shows that profession, 'Professions' shows both primaries.
PB.PROFESSION_KEYS = { 'primary1', 'primary2', 'cooking', 'fishing', 'firstaid', 'archaeology', 'comprehension' }

---------------------------------------------------------------------------
-- Defaults (profile)
---------------------------------------------------------------------------
P.professionBars = {
	enable = true,
	numRows = 5,
	rows = {
		{ datatext = 'Profession_primary1', bar = 'AUTO' },
		{ datatext = 'Profession_primary2', bar = 'AUTO' },
		{ datatext = 'Profession_cooking', bar = 'AUTO' },
		{ datatext = 'Profession_fishing', bar = 'AUTO' },
		{ datatext = 'Profession_firstaid', bar = 'AUTO' },
		{ datatext = 'Profession_archaeology', bar = 'AUTO' },
		{ datatext = '', bar = 'NONE' },
		{ datatext = '', bar = 'NONE' },
	},
	orientation = 'VERTICAL', -- bars stacked top to bottom, or side by side
	width = 154,
	barHeight = 17,
	matchDataBar = 'NONE', -- or an ElvUI databar key (experience, reputation, ...) to copy its height
	spacing = 0,
	padding = 5,
	transparent = true,
	backdrop = true,
	showIcons = true,
	iconSize = 0, -- 0 = same as bar height; otherwise a fixed size, so icons stay readable on thin bars
	iconGap = 0, -- space between icon and bar
	hideUnlearned = true,
	hideMaxed = false,
	hideInCombat = false,
	smoothing = true,
	showText = true,
	textJustify = 'LEFT',
	colorMode = 'PROGRESS', -- PROGRESS, CLASS, CUSTOM
	customColor = { r = 0.25, g = 0.6, b = 1 },
	font = 'PT Sans Narrow',
	fontSize = 12,
	fontOutline = 'NONE',
	tooltipAnchor = 'ANCHOR_TOPLEFT',
}

G.professionBars = {
	debug = false, -- toggle with /pbars debug; prints what the plugin is doing to chat
}

---------------------------------------------------------------------------
-- Debug output. Turn on with /pbars debug (or in the options panel).
-- Lua errors themselves are shown by WoW, not by this: type
-- /console scriptErrors 1 once, or install BugSack + BugGrabber.
---------------------------------------------------------------------------
local GetAddOnMetadata = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
PB.version = GetAddOnMetadata and GetAddOnMetadata(AddOnName, 'Version') or '?'

local PREFIX = '|cff1784d1Profession Bars|r: '

function PB:Print(msg, ...)
	print(PREFIX..(select('#', ...) > 0 and format(msg, ...) or msg))
end

function PB:IsDebug()
	return E.global and E.global.professionBars and E.global.professionBars.debug
end

-- Only prints when debug mode is on.
function PB:Debug(msg, ...)
	if PB:IsDebug() then
		PB:Print('|cff888888[debug]|r '..msg, ...)
	end
end

---------------------------------------------------------------------------
-- Profession data
-- Uses the datatexts plugin's scan when it exposes one, otherwise scans here
-- with the same keys so the two plugins always agree.
---------------------------------------------------------------------------
local professions, byKey = {}, {}

local SECONDARY_BY_SKILLLINE = { [185] = 'cooking', [356] = 'fishing', [129] = 'firstaid', [794] = 'archaeology' }
local SECONDARY_BY_NAME = { cooking = 'cooking', fishing = 'fishing', ['first aid'] = 'firstaid', archaeology = 'archaeology' }

local function AddEntry(entry)
	tinsert(professions, entry)
	byKey[entry.key] = entry
end

local function ScanModern()
	local GetProfessionInfo = _G.GetProfessionInfo
	local n = select('#', _G.GetProfessions())
	local ids = { _G.GetProfessions() }
	local primaryCount = 0

	for i = 1, n do
		local index = ids[i]
		if index then
			local name, icon, rank, maxRank, _, _, skillLine, modifier = GetProfessionInfo(index)
			if name then
				local entry = { name = name, icon = icon, rank = rank or 0, maxRank = maxRank or 0, modifier = modifier or 0, skillLine = skillLine }
				local secondary = skillLine and SECONDARY_BY_SKILLLINE[skillLine]
				if i <= 2 and not secondary then
					primaryCount = primaryCount + 1
					entry.key, entry.primary = 'primary'..primaryCount, true
				else
					entry.key = secondary or ('other'..i)
				end
				AddEntry(entry)
			end
		end
	end
end

local function ScanSkillLines()
	local section, primaryCount = nil, 0
	local primaryHeader = strlower(_G.TRADE_SKILLS or 'Professions')
	local secondaryHeader = strlower(_G.SECONDARY_SKILLS or 'Secondary Skills')

	for i = 1, _G.GetNumSkillLines() do
		local name, isHeader, _, rank, _, modifier, maxRank = _G.GetSkillLineInfo(i)
		if name then
			local lower = strlower(name)
			if isHeader then
				section = (lower == primaryHeader and 'primary') or ((lower == secondaryHeader or lower == secondaryHeader..':') and 'secondary') or nil
			elseif section then
				local entry = { name = name, rank = rank or 0, maxRank = maxRank or 0, modifier = modifier or 0 }
				if section == 'primary' and primaryCount < 2 then
					primaryCount = primaryCount + 1
					entry.key, entry.primary = 'primary'..primaryCount, true
				else
					entry.key = SECONDARY_BY_NAME[lower] or ('other'..i)
				end
				AddEntry(entry)
			end
		end
	end
end

-- The datatexts plugin's public API (see its Core.lua), or nil if it isn't loaded
local function SharedAPI()
	local api = _G.ElvUI_ProfessionDatatexts
	return type(api) == 'table' and type(api.GetProfession) == 'function' and api or nil
end

function PB:Scan()
	local api = SharedAPI()
	if api then
		-- the datatexts plugin scans on its own events and calls OnSharedUpdate
		return
	end

	wipe(professions)
	wipe(byKey)

	if _G.GetProfessions and _G.GetProfessionInfo then
		ScanModern()
	elseif _G.GetNumSkillLines and _G.GetSkillLineInfo then
		ScanSkillLines()
	end

	if PB:IsDebug() then
		PB:Debug('own scan (%s): found %d professions', _G.GetProfessions and 'GetProfessions' or 'skill lines', #professions)
		for _, e in ipairs(professions) do
			PB:Debug('  %s = %s %d/%d%s', e.key, e.name, e.rank, e.maxRank, e.icon and '' or ' (no icon)')
		end
	end
end

function PB:GetEntry(key)
	if not key then return end
	local api = SharedAPI()
	if api then return api:GetProfession(key) end
	return byKey[key]
end

-- Which profession a row's bar tracks: an explicit choice, or worked out from its datatext.
function PB:GetRowKey(cfg)
	if cfg.bar == 'NONE' then return end
	if cfg.bar and cfg.bar ~= 'AUTO' then return cfg.bar end

	local dt = cfg.datatext or ''
	if dt == 'Professions' then return 'primary1' end
	return strmatch(dt, '^Profession_(.+)$')
end

-- Bar height: our own setting, or copied from one of ElvUI's DataBars
function PB:GetBarHeight()
	local key = PB.db.matchDataBar
	local dbars = E.db.databars
	local source = key and key ~= 'NONE' and dbars and dbars[key]
	if type(source) == 'table' and source.height then
		return source.height
	end
	return PB.db.barHeight
end

function PB:GetIconSize()
	local size = PB.db.iconSize
	return (size and size > 0) and size or PB:GetBarHeight()
end

-- Every row is as tall as the taller of icon and bar, so rows stack evenly
function PB:GetRowHeight()
	local barHeight = PB:GetBarHeight()
	if PB.db.showIcons then
		return max(barHeight, PB:GetIconSize())
	end
	return barHeight
end

---------------------------------------------------------------------------
-- Display helpers
---------------------------------------------------------------------------
local function ProgressColor(perc)
	if perc < 0.5 then return 1, perc * 2, 0 end
	return 2 - perc * 2, 1, 0
end

function PB:GetBarColor(entry)
	local db = PB.db
	if db.colorMode == 'CLASS' then
		local c = E:ClassColor(E.myclass, true)
		return c.r, c.g, c.b
	elseif db.colorMode == 'CUSTOM' then
		local c = db.customColor
		return c.r, c.g, c.b
	end
	return ProgressColor(entry.maxRank > 0 and entry.rank / entry.maxRank or 0)
end

---------------------------------------------------------------------------
-- Rows: each row is an icon plus a StatusBar that is also an ElvUI datatext
-- panel with one slot, so any registered datatext can sit on top of the bar.
---------------------------------------------------------------------------
function PB:CreateRow(index)
	local row = CreateFrame('Frame', nil, PB.holder)

	local icon = CreateFrame('Frame', nil, row)
	icon:SetTemplate()
	icon.texture = icon:CreateTexture(nil, 'ARTWORK')
	icon.texture:SetInside()
	icon.texture:SetTexCoord(unpack(E.TexCoords))
	row.icon = icon

	local panelName = PB.PANEL_PREFIX..index
	local bar = CreateFrame('StatusBar', panelName, row)
	bar:SetStatusBarTexture(E.media.normTex)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	bar:CreateBackdrop()
	E:RegisterStatusBar(bar)
	row.bar = bar
	row.panelName = panelName
	row.index = index

	-- ElvUI's datatext code reads these from panel.db
	bar.db = { backdrop = false, panelTransparency = false, textJustify = 'CENTER', fonts = { enable = true } }
	DT:RegisterPanel(bar, 1, PB.db.tooltipAnchor, 0, 4)
	row.bar.row = row
	-- ElvUI resizes the datatext to the bar on every size change; we refit it to the whole row instead
	bar:SetScript('OnSizeChanged', function() PB:FitDatatext(row) end)

	PB.rows[index] = row
	return row
end

function PB:AssignDatatext(row, cfg)
	local db = PB.db
	local bar = row.bar

	bar.db.textJustify = db.textJustify
	bar.db.fonts.font = db.font -- ElvUI's FontTemplate wants the font's name, not its file path
	bar.db.fonts.fontSize = db.fontSize
	bar.db.fonts.fontOutline = db.fontOutline
	bar.anchor = db.tooltipAnchor

	-- ElvUI looks up which datatext goes in a panel slot in the profile's datatext panels table
	local panels = E.db.datatexts.panels
	panels[row.panelName] = panels[row.panelName] or {}
	panels[row.panelName].enable = true
	panels[row.panelName][1] = cfg.datatext or ''

	local registered = cfg.datatext == '' or DT.RegisteredDataTexts[cfg.datatext]
	PB:Debug('row %s shows datatext "%s"%s', row.panelName, cfg.datatext or '', registered and '' or ' |cffff3333(not registered: is ElvUI Profession Datatexts enabled?)|r')

	if DT.Initialized then
		DT:UpdatePanelInfo(row.panelName, bar)
	end

	PB:FitDatatext(row)
end

-- ElvUI sizes a datatext's button to its panel minus 4px. On a thin bar that leaves
-- no area to hover, so the tooltip never shows. Make the button cover the whole row
-- (icon included) and keep the text centered on the bar at its natural height.
function PB:FitDatatext(row)
	local dt = row.bar.dataPanels and row.bar.dataPanels[1]
	if not dt then return end

	dt:ClearAllPoints()
	dt:SetAllPoints(row)

	local inset = 2
	if dt.icon and dt.icon:IsShown() then inset = inset + dt.icon:GetWidth() + 4 end
	dt.text:ClearAllPoints()
	dt.text:SetPoint('LEFT', row.bar, 'LEFT', inset, 0)
	dt.text:SetPoint('RIGHT', row.bar, 'RIGHT', -2, 0)

	PB:ApplyTextVisibility(row)
end

-- "Show Text" off: keep the datatext (tooltip and clicks still work), just make its text invisible
function PB:ApplyTextVisibility(row)
	local dt = row.bar.dataPanels and row.bar.dataPanels[1]
	if not dt then return end
	local alpha = PB.db.showText and 1 or 0
	dt.text:SetAlpha(alpha)
	if dt.icon then dt.icon:SetAlpha(alpha) end
end

function PB:LayoutRow(row, x, y, width)
	local db = PB.db
	local rowHeight = PB:GetRowHeight()
	local barHeight = PB:GetBarHeight()
	local border = E.Border -- bar sits inside its backdrop, so the visible bar is exactly barHeight tall (same as ElvUI DataBars)

	row:ClearAllPoints()
	row:Point('TOPLEFT', PB.holder, 'TOPLEFT', x, -y)
	row:Size(width, rowHeight)

	local barLeft = 0
	local entry = row.entry
	if db.showIcons and entry and entry.icon then
		local iconSize = PB:GetIconSize()
		row.icon:Show()
		row.icon:Size(iconSize)
		row.icon:ClearAllPoints()
		row.icon:Point('LEFT', row, 'LEFT', 0, 0) -- vertically centered in the row
		row.icon.texture:SetTexture(entry.icon)
		barLeft = iconSize + db.iconGap
	else
		row.icon:Hide()
	end

	-- bar is centered vertically next to the icon
	local bar = row.bar
	bar:ClearAllPoints()
	bar:Point('LEFT', row, 'LEFT', barLeft + border, 0)
	bar:Point('RIGHT', row, 'RIGHT', -border, 0)
	bar:Height(max(barHeight - border * 2, 1))
	bar.backdrop:SetTemplate(db.transparent and 'Transparent')
	PB:FitDatatext(row)
end

function PB:UpdateBar(row)
	local bar, entry = row.bar, row.entry
	E:SetSmoothing(bar, PB.db.smoothing)

	if entry and entry.maxRank > 0 then
		bar:SetMinMaxValues(0, entry.maxRank)
		bar:SetValue(min(entry.rank, entry.maxRank))
		bar:SetStatusBarColor(PB:GetBarColor(entry))
	else
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0)
	end
end

function PB:ShouldHide(row)
	local db, entry = PB.db, row.entry
	if row.key and db.hideUnlearned and not entry then return true end
	if entry and db.hideMaxed and entry.maxRank > 0 and entry.rank >= entry.maxRank then return true end
	return false
end

-- Cheap refresh of bar values; runs on skill events
function PB:UpdateValues()
	if not PB.holder then return end

	local needLayout = false
	for i = 1, PB.db.numRows do
		local row, cfg = PB.rows[i], PB.db.rows[i]
		if row and cfg then
			local entry = PB:GetEntry(PB:GetRowKey(cfg))
			if (entry == nil) ~= (row.entry == nil) then needLayout = true end
			row.entry = entry
			PB:UpdateBar(row)
			if PB:ShouldHide(row) == row:IsShown() then needLayout = true end
		end
	end

	if needLayout then PB:UpdateLayout() end
end

-- Full rebuild: rows, datatext assignment, sizes
function PB:UpdateLayout()
	if not PB.holder then return end

	local db = PB.db
	local vertical = db.orientation == 'VERTICAL'
	local visible = {}

	for i = 1, PB.MAX_ROWS do
		local cfg = db.rows[i]
		local row = PB.rows[i]

		if i <= db.numRows and cfg then
			row = row or PB:CreateRow(i)
			row.key = PB:GetRowKey(cfg)
			row.entry = PB:GetEntry(row.key)

			if PB:ShouldHide(row) then
				row:Hide()
			else
				row:Show()
				tinsert(visible, row)
			end

			if row.datatext ~= cfg.datatext or row.needsAssign then
				row.datatext = cfg.datatext
				row.needsAssign = nil
				PB:AssignDatatext(row, cfg)
			end
		elseif row then
			row:Hide()
			if row.datatext ~= '' then
				row.datatext = ''
				PB:AssignDatatext(row, { datatext = '' })
			end
		end
	end

	local pad, spacing, height = db.padding, db.spacing, PB:GetRowHeight()
	local count = max(#visible, 1)
	local rowWidth = vertical and (db.width - pad * 2) or ((db.width - pad * 2 - spacing * (count - 1)) / count)

	for i, row in ipairs(visible) do
		local x = vertical and pad or (pad + (i - 1) * (rowWidth + spacing))
		local y = vertical and (pad + (i - 1) * (height + spacing)) or pad
		PB:LayoutRow(row, x, y, rowWidth)
		PB:UpdateBar(row)
	end

	local holderHeight = vertical and (pad * 2 + count * height + (count - 1) * spacing) or (pad * 2 + height)
	PB.holder:Size(db.width, holderHeight)
	PB.holder:SetTemplate(db.backdrop and (db.transparent and 'Transparent' or 'Default') or 'NoBackdrop')
	PB.holder.empty:SetShown(#visible == 0)
	PB:Debug('layout: %d of %d rows visible', #visible, db.numRows)
end

-- Called from the options panel and on profile change
function PB:Refresh()
	for _, row in ipairs(PB.rows) do row.needsAssign = true end
	PB:Scan()
	PB:UpdateLayout()
	PB:UpdateVisibility()
end

function PB:UpdateVisibility()
	if not PB.holder then return end
	local db = PB.db
	PB.holder:SetShown(db.enable and not (db.hideInCombat and InCombatLockdown()))
end

-- Skill events can fire in bursts while crafting; coalesce them.
function PB:QueueUpdate(event)
	if event then PB:Debug('event %s', event) end
	if PB.updateTimer then return end
	PB.updateTimer = PB:ScheduleTimer(function()
		PB.updateTimer = nil
		PB:Scan()
		PB:UpdateValues()
	end, 0.2)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function SafeRegister(event, func)
	local C_EventUtils = _G.C_EventUtils
	if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then return end
	pcall(PB.RegisterEvent, PB, event, func)
end

-- Called by the datatexts plugin after it rescans professions
function PB:OnSharedUpdate()
	PB:Debug('update from Profession Datatexts')
	PB:UpdateValues()
end

function PB:PLAYER_REGEN_DISABLED()
	if PB.db.hideInCombat then PB.holder:Hide() end
end

function PB:PLAYER_REGEN_ENABLED()
	PB:UpdateVisibility()
end

function PB:ProfileUpdate()
	PB.db = E.db.professionBars
	PB:Refresh()
end

function PB:Initialize()
	PB.db = E.db.professionBars
	PB.rows = {}

	local holder = CreateFrame('Frame', 'ElvUI_ProfessionBarsHolder', E.UIParent)
	holder:SetFrameStrata('LOW')
	holder:Point('BOTTOMRIGHT', E.UIParent, 'BOTTOMRIGHT', -4, 250)
	holder:Size(PB.db.width, 40)
	holder:SetTemplate('Transparent')
	PB.holder = holder

	holder.empty = holder:CreateFontString(nil, 'OVERLAY')
	holder.empty:FontTemplate()
	holder.empty:Point('CENTER')
	holder.empty:SetText('No professions')
	holder.empty:SetTextColor(0.6, 0.6, 0.6)

	E:CreateMover(holder, 'ProfessionBarsMover', 'Profession Bars', nil, nil, nil, 'ALL,GENERAL', nil, 'professionBars')

	-- Profession updates: from the datatexts plugin if it's loaded, otherwise our own events
	local api = SharedAPI()
	if api and type(api.RegisterCallback) == 'function' then
		api:RegisterCallback(PB, PB.OnSharedUpdate)
	else
		for _, event in ipairs({ 'PLAYER_ENTERING_WORLD', 'SKILL_LINES_CHANGED', 'SKILL_LINE_SPECS_RANKS_CHANGED', 'TRADE_SKILL_LIST_UPDATE', 'CHAT_MSG_SKILL', 'LEARNED_SPELL_IN_TAB', 'LEARNED_SPELL_IN_SKILL_LINE' }) do
			SafeRegister(event, 'QueueUpdate')
		end
	end
	SafeRegister('PLAYER_REGEN_DISABLED')
	SafeRegister('PLAYER_REGEN_ENABLED')

	hooksecurefunc(E, 'UpdateAll', PB.ProfileUpdate) -- profile change or copy

	-- ElvUI re-lays out every datatext panel on some events (zoning, font changes); refit ours after
	hooksecurefunc(DT, 'UpdatePanelInfo', function(_, panelName, panel)
		panel = panel or DT.RegisteredPanels[panelName]
		if panel and panel.row then PB:FitDatatext(panel.row) end
	end)

	-- follow ElvUI DataBars size changes when "Match DataBar Height" is used
	local DB = E:GetModule('DataBars', true)
	if DB and DB.UpdateAll then
		hooksecurefunc(DB, 'UpdateAll', function()
			if PB.db.matchDataBar ~= 'NONE' then PB:UpdateLayout() end
		end)
	end

	E.Libs.EP:RegisterPlugin(AddOnName, PB.InsertOptions)

	PB:Debug('loaded v%s, profession data from %s', PB.version, api and 'Profession Datatexts' or 'own scan')
	PB:Refresh()
end

---------------------------------------------------------------------------
-- Slash command: /pbars (status), /pbars debug (toggle debug), /pbars config
---------------------------------------------------------------------------
function PB:PrintStatus()
	local client = (E.Forever and 'Forever') or (E.Retail and 'Retail') or (E.Classic and 'Classic') or 'other'
	PB:Print('v%s loaded, client: %s, debug: %s', PB.version, client, PB:IsDebug() and 'on' or 'off')
	PB:Print('profession data: %s', SharedAPI() and 'from Profession Datatexts' or 'own scan (Profession Datatexts not loaded)')
	PB:Print('panel: %s, %d rows', PB.holder and PB.holder:IsShown() and 'shown' or 'hidden', PB.db.numRows)

	for i = 1, PB.db.numRows do
		local row, cfg = PB.rows[i], PB.db.rows[i]
		local entry = row and row.entry
		local dt = cfg.datatext ~= '' and cfg.datatext or 'none'
		local registered = cfg.datatext == '' or DT.RegisteredDataTexts[cfg.datatext]
		PB:Print('  row %d: datatext %s%s, bar %s%s', i, dt, registered and '' or ' (NOT REGISTERED)',
			entry and format('%s %d/%d', entry.name, entry.rank, entry.maxRank) or (row and row.key and (row.key..' not learned') or 'none'),
			row and not row:IsShown() and ' (hidden)' or '')
	end
end

_G.SLASH_PROFESSIONBARS1 = '/pbars'
_G.SlashCmdList.PROFESSIONBARS = function(msg)
	msg = strlower(msg or '')
	if msg == 'debug' then
		local db = E.global.professionBars
		db.debug = not db.debug
		PB:Print('debug %s', db.debug and 'on' or 'off')
	elseif msg == 'config' then
		E:ToggleOptions('professionBars')
	else
		PB:PrintStatus()
		PB:Print('type /pbars debug to toggle debug messages, /pbars config for options')
	end
end

E:RegisterModule(PB:GetName())
