local _, Engine = ...
local E = unpack(ElvUI)
local DT = E:GetModule('DataTexts')
local PB = Engine.PB

local _G = _G
local format, pairs, type = format, pairs, type

-- Generic getter/setter: the option's key in the tree is the key in PB.db
local function Get(info)
	local value = PB.db[info[#info]]
	if type(value) == 'table' then
		return value.r, value.g, value.b
	end
	return value
end

local function Set(info, value, g, b)
	local key = info[#info]
	if type(PB.db[key]) == 'table' then
		local c = PB.db[key]
		c.r, c.g, c.b = value, g, b
	else
		PB.db[key] = value
	end
	PB:Refresh()
end

-- Every datatext ElvUI knows about, including the ones from ElvUI_ProfessionDatatexts
local function DatatextValues()
	local values = { [''] = '|cff888888None|r' }
	for name, label in pairs(DT.DataTextList) do
		values[name] = label
	end
	return values
end

-- ElvUI's DataBars that have a height setting
local DATABAR_LABELS = { experience = 'Experience', reputation = 'Reputation', honor = 'Honor', threat = 'Threat', azerite = 'Azerite', petExperience = 'Pet Experience' }
local function DataBarValues()
	local values = { NONE = 'Off (use Bar Height)' }
	for key, label in pairs(DATABAR_LABELS) do
		local bar = E.db.databars and E.db.databars[key]
		if type(bar) == 'table' and bar.height then
			values[key] = format('%s (%d)', label, bar.height)
		end
	end
	return values
end

local BAR_SOURCES = {
	AUTO = 'Automatic (from datatext)',
	NONE = 'No bar',
	primary1 = 'Primary 1',
	primary2 = 'Primary 2',
	cooking = 'Cooking',
	fishing = 'Fishing',
	firstaid = 'First Aid',
	archaeology = 'Archaeology',
}

-- Comprehension (mage-only on Forever) is offered only when the datatexts plugin says it's available
local function BarSourceValues()
	local values = {}
	for k, v in pairs(BAR_SOURCES) do values[k] = v end
	local api = _G.ElvUI_ProfessionDatatexts
	if type(api) == 'table' and type(api.IsKeyAvailable) == 'function' and api:IsKeyAvailable('comprehension') then
		values.comprehension = 'Comprehension'
	end
	return values
end

local function RowOptions(ACH, i)
	local function rowGet(info) return PB.db.rows[i][info[#info]] end
	local function rowSet(info, value) PB.db.rows[i][info[#info]] = value PB:Refresh() end
	local function hidden() return i > PB.db.numRows end

	local group = ACH:Group(format('Row %d', i), nil, 10 + i, nil, rowGet, rowSet, nil, hidden)
	group.inline = true
	group.args.datatext = ACH:Select('Datatext', 'The text shown on this bar. Any ElvUI datatext works.', 1, DatatextValues, nil, 'double')
	group.args.datatext.sortByValue = true
	group.args.bar = ACH:Select('Bar Shows', 'Which profession fills the bar. Automatic uses the profession of a "Professions:" datatext.', 2, BarSourceValues)
	return group
end

function PB.InsertOptions()
	local ACH = E.Libs.ACH

	local group = ACH:Group('|cff1784d1Profession Bars|r', nil, 50, 'tab', Get, Set)
	E.Options.args.professionBars = group

	local args = group.args
	args.enable = ACH:Toggle('Enable', nil, 1)
	args.debug = ACH:Toggle('Debug Output', 'Print what the plugin is doing to chat. Same as typing /pbars debug. Applies to all characters.', 2, nil, nil, nil,
		function() return E.global.professionBars.debug end,
		function(_, value) E.global.professionBars.debug = value end)

	-- Rows tab
	local rows = ACH:Group('Rows', nil, 10)
	args.rows = rows
	rows.args.numRows = ACH:Range('Number of Rows', nil, 1, { min = 1, max = PB.MAX_ROWS, step = 1 })
	rows.args.hideUnlearned = ACH:Toggle('Hide Unlearned', 'Hide a row when its profession is not learned.', 2)
	rows.args.hideMaxed = ACH:Toggle('Hide Maxed', 'Hide a row when its profession is at the current maximum skill.', 3)
	for i = 1, PB.MAX_ROWS do
		rows.args['row'..i] = RowOptions(ACH, i)
	end

	-- Layout tab
	local layout = ACH:Group('Layout', nil, 20)
	args.layout = layout
	layout.args.orientation = ACH:Select('Orientation', nil, 1, { VERTICAL = 'Stacked (vertical)', HORIZONTAL = 'Side by side (horizontal)' })
	layout.args.width = ACH:Range('Panel Width', nil, 2, { min = 60, max = 1200, step = 1 })
	layout.args.barHeight = ACH:Range('Bar Height', nil, 3, { min = 2, max = 60, step = 1 }, nil, nil, nil, function() return PB.db.matchDataBar ~= 'NONE' end)
	layout.args.matchDataBar = ACH:Select('Match DataBar Height', 'Use the height of one of ElvUI\'s DataBars instead of Bar Height. Follows it when you change that DataBar.', 3.5, DataBarValues)
	layout.args.spacing = ACH:Range('Spacing', nil, 4, { min = 0, max = 30, step = 1 })
	layout.args.padding = ACH:Range('Padding', nil, 5, { min = 0, max = 30, step = 1 })
	layout.args.backdrop = ACH:Toggle('Panel Backdrop', nil, 6)
	layout.args.transparent = ACH:Toggle('Transparent', nil, 7)
	layout.args.showIcons = ACH:Toggle('Show Icons', nil, 8)
	layout.args.iconSize = ACH:Range('Icon Size', '0 = same as the bar height. Set a size to keep icons readable on thin bars.', 8.1, { min = 0, max = 60, step = 1 }, nil, nil, nil, function() return not PB.db.showIcons end)
	layout.args.iconGap = ACH:Range('Icon Gap', 'Space between the icon and its bar.', 8.2, { min = 0, max = 20, step = 1 }, nil, nil, nil, function() return not PB.db.showIcons end)
	layout.args.hideInCombat = ACH:Toggle('Hide In Combat', nil, 9)
	layout.args.tooltipAnchor = ACH:Select('Tooltip Anchor', nil, 10, {
		ANCHOR_TOPLEFT = 'Above', ANCHOR_BOTTOMLEFT = 'Below', ANCHOR_LEFT = 'Left', ANCHOR_RIGHT = 'Right', ANCHOR_CURSOR = 'Cursor',
	})

	-- Bars tab
	local bars = ACH:Group('Bars & Text', nil, 30)
	args.bars = bars
	bars.args.colorMode = ACH:Select('Bar Color', nil, 1, { PROGRESS = 'By progress (red to green)', CLASS = 'Class color', CUSTOM = 'Custom' })
	bars.args.customColor = ACH:Color('Custom Color', nil, 2, nil, nil, nil, nil, nil, function() return PB.db.colorMode ~= 'CUSTOM' end)
	bars.args.smoothing = ACH:Toggle('Smooth Bars', nil, 3)
	bars.args.showText = ACH:Toggle('Show Text', 'Turn off to show just the bars. Tooltips and clicks still work.', 3.5)
	bars.args.textJustify = ACH:Select('Text Alignment', nil, 4, { LEFT = 'Left', CENTER = 'Center', RIGHT = 'Right' })
	bars.args.font = ACH:SharedMediaFont('Font', nil, 5)
	bars.args.fontSize = ACH:Range('Font Size', nil, 6, { min = 6, max = 32, step = 1 })
	bars.args.fontOutline = ACH:FontFlags('Font Outline', nil, 7)
end
