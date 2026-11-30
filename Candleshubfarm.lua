-- Candles_tpfarm_standalone.lua
-- Self-contained port of Candlestpfarm.lua with built-in Simple UI.
-- Enable with: getgenv().__CandlesFarmAPI.setEnabled(true) or via the UI toggle.
-- Stop with:   getgenv().__CandlesFarmStop()

-- =====================================================================
-- SHIMS: services, primitives, environment, context + Simple UI
-- =====================================================================
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService       = game:GetService("HttpService")
local TeleportService   = game:GetService("TeleportService")
local CoreGui           = game:GetService("CoreGui")
local GuiService        = game:GetService("GuiService")
local UserInputService  = game:GetService("UserInputService")
local Workspace         = game:GetService("Workspace")

local player = Players.LocalPlayer
local gv = getgenv and getgenv() or _G

local function fs_isfile(p)         return (isfile and isfile(p)) or false end
local function fs_readfile(p)       return (readfile and readfile(p)) or "" end
local function fs_writefile(p, c)   if writefile then writefile(p, c) end end
local function fs_isfolder(p)       return (isfolder and isfolder(p)) or false end
local function fs_makefolder(p)     if makefolder then makefolder(p) end end

local firetouchinterest = firetouchinterest
	or (syn    and syn.firetouchinterest)
	or (fluxus and fluxus.firetouchinterest)
	or (function() end)

local function getTick()
	local ok, t = pcall(function() return tick() end)
	if ok and type(t) == "number" and t > 0 then return t end
	return os.time()
end

local taskLib = {
	delay = task.delay,
	spawn = task.spawn,
	wait  = task.wait,
	defer = task.defer,
}

local environment = {
	game            = game,
	workspace       = Workspace,
	Instance        = Instance,
	Vector3         = Vector3,
	CFrame          = CFrame,
	Enum            = Enum,
	RaycastParams   = RaycastParams,
	OverlapParams   = OverlapParams,
	DateTime        = DateTime,
	os              = {clock = os.clock, date = os.date, time = os.time},
	tick            = getTick,
	require         = require,
	firetouchinterest = firetouchinterest,
	getgenv         = getgenv or function() return _G end,
	isfile          = fs_isfile,
	readfile        = fs_readfile,
	writefile       = fs_writefile,
	isfolder        = fs_isfolder,
	makefolder      = fs_makefolder,
	task            = taskLib,
	syn             = syn,
	http_request    = http_request,
	request         = request,
	http            = http,
}

local httpShim = {
	JSONDecode = function(_, s) return HttpService:JSONDecode(s) end,
	JSONEncode = function(_, v) return HttpService:JSONEncode(v) end,
}

local translationShim = {tr = function(_, s) return tostring(s) end}

-- Simple self-contained UI library compatible with CandlesFarm controls
local function createSimpleUI()
	local parentGui
	pcall(function()
		if gethui then
			parentGui = gethui()
		elseif CoreGui:FindFirstChild("RobloxGui") then
			parentGui = CoreGui
		end
	end)
	if not parentGui then
		local pg = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 5)
		parentGui = pg or CoreGui
	end

	local existing = parentGui:FindFirstChild("CandlesFarmSimpleUI")
	if existing then existing:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CandlesFarmSimpleUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function() screenGui.Parent = parentGui end)
	if not screenGui.Parent then
		screenGui.Parent = player:WaitForChild("PlayerGui")
	end

	local THEME = {
		bg        = Color3.fromRGB(20, 22, 28),
		panel     = Color3.fromRGB(28, 31, 39),
		item      = Color3.fromRGB(35, 39, 50),
		itemHover = Color3.fromRGB(43, 48, 62),
		border    = Color3.fromRGB(52, 58, 74),
		text      = Color3.fromRGB(238, 241, 248),
		subtext   = Color3.fromRGB(155, 163, 180),
		accent    = Color3.fromRGB(99, 132, 255),
		success   = Color3.fromRGB(64, 196, 130),
		warning   = Color3.fromRGB(245, 178, 56),
		info      = Color3.fromRGB(92, 188, 246),
		danger    = Color3.fromRGB(235, 87, 87),
		off       = Color3.fromRGB(62, 67, 82),
	}

	local function corner(inst, radius)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius or 6)
		c.Parent = inst
		return c
	end

	local function stroke(inst, color, thickness)
		local s = Instance.new("UIStroke")
		s.Color = color or THEME.border
		s.Thickness = thickness or 1
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = inst
		return s
	end

	local function padding(inst, l, r, t, b)
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, l or 8)
		p.PaddingRight = UDim.new(0, r or 8)
		p.PaddingTop = UDim.new(0, t or 6)
		p.PaddingBottom = UDim.new(0, b or 6)
		p.Parent = inst
		return p
	end

	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainWindow"
	mainFrame.Size = UDim2.new(0, 440, 0, 390)
	mainFrame.Position = UDim2.new(0.5, -220, 0.5, -195)
	mainFrame.BackgroundColor3 = THEME.bg
	mainFrame.BorderSizePixel = 0
	mainFrame.Active = true
	mainFrame.Parent = screenGui
	corner(mainFrame, 8)
	stroke(mainFrame, THEME.border, 1)

	-- Top bar (draggable)
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 34)
	topBar.BackgroundColor3 = THEME.panel
	topBar.BorderSizePixel = 0
	topBar.Parent = mainFrame
	corner(topBar, 8)

	local topFix = Instance.new("Frame")
	topFix.Size = UDim2.new(1, 0, 0, 8)
	topFix.Position = UDim2.new(0, 0, 1, -8)
	topFix.BackgroundColor3 = THEME.panel
	topFix.BorderSizePixel = 0
	topFix.Parent = topBar

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -90, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "CandlesFarm"
	titleLabel.TextColor3 = THEME.text
	titleLabel.TextSize = 14
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = topBar

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 26, 0, 22)
	minBtn.Position = UDim2.new(1, -62, 0.5, -11)
	minBtn.BackgroundColor3 = THEME.item
	minBtn.Text = "-"
	minBtn.TextColor3 = THEME.text
	minBtn.TextSize = 14
	minBtn.Font = Enum.Font.GothamBold
	minBtn.Parent = topBar
	corner(minBtn, 5)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 26, 0, 22)
	closeBtn.Position = UDim2.new(1, -32, 0.5, -11)
	closeBtn.BackgroundColor3 = THEME.item
	closeBtn.Text = "X"
	closeBtn.TextColor3 = THEME.danger
	closeBtn.TextSize = 11
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Parent = topBar
	corner(closeBtn, 5)

	-- Drag logic
	do
		local dragging = false
		local dragStart, startPos
		topBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = input.Position
				startPos = mainFrame.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - dragStart
				mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end

	local bodyFrame = Instance.new("Frame")
	bodyFrame.Name = "Body"
	bodyFrame.Size = UDim2.new(1, 0, 1, -34)
	bodyFrame.Position = UDim2.new(0, 0, 0, 34)
	bodyFrame.BackgroundTransparency = 1
	bodyFrame.Parent = mainFrame

	local minimized = false
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		bodyFrame.Visible = not minimized
		minBtn.Text = minimized and "+" or "-"
		mainFrame.Size = minimized and UDim2.new(0, 440, 0, 34) or UDim2.new(0, 440, 0, 390)
	end)

	closeBtn.MouseButton1Click:Connect(function()
		if type(gv.__CandlesFarmStop) == "function" then
			pcall(gv.__CandlesFarmStop)
		else
			screenGui:Destroy()
		end
	end)

	-- Tab strip
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Size = UDim2.new(1, -16, 0, 28)
	tabBar.Position = UDim2.new(0, 8, 0, 6)
	tabBar.BackgroundColor3 = THEME.panel
	tabBar.BorderSizePixel = 0
	tabBar.Parent = bodyFrame
	corner(tabBar, 6)

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar
	padding(tabBar, 4, 4, 3, 3)

	local pagesHolder = Instance.new("Frame")
	pagesHolder.Name = "Pages"
	pagesHolder.Size = UDim2.new(1, -16, 1, -42)
	pagesHolder.Position = UDim2.new(0, 8, 0, 38)
	pagesHolder.BackgroundTransparency = 1
	pagesHolder.Parent = bodyFrame

	-- Toast container
	local toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.Size = UDim2.new(0, 260, 1, -16)
	toastHolder.Position = UDim2.new(1, -268, 0, 8)
	toastHolder.BackgroundTransparency = 1
	toastHolder.Parent = screenGui

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Parent = toastHolder

	local tabs = {}
	local activeTabName = nil

	local function selectTab(name)
		activeTabName = name
		for tName, tData in pairs(tabs) do
			local isSel = tName == name
			tData.page.Visible = isSel
			tData.button.BackgroundColor3 = isSel and THEME.accent or THEME.item
			tData.button.TextColor3 = isSel and Color3.new(1, 1, 1) or THEME.subtext
		end
	end

	local function makeSection(page)
		local api = {}
		local orderCounter = 0
		local function nextOrder()
			orderCounter += 1
			return orderCounter
		end

		function api:Header(text)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, 0, 0, 22)
			lbl.BackgroundTransparency = 1
			lbl.Text = tostring(text):upper()
			lbl.TextColor3 = THEME.accent
			lbl.TextSize = 11
			lbl.Font = Enum.Font.GothamBold
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.LayoutOrder = nextOrder()
			lbl.Parent = page
			return self
		end

		function api:Sub(text)
			if not activeTabName then
				selectTab(tostring(text))
			end
			return self
		end

		function api:Paragraph(opts)
			local frame = Instance.new("Frame")
			frame.Size = UDim2.new(1, 0, 0, 36)
			frame.BackgroundColor3 = THEME.panel
			frame.BorderSizePixel = 0
			frame.LayoutOrder = nextOrder()
			frame.Parent = page
			corner(frame, 6)
			padding(frame, 8, 8, 5, 5)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = type(opts) == "table" and (opts.Text or opts.Title or "") or tostring(opts)
			lbl.TextColor3 = THEME.subtext
			lbl.TextSize = 12
			lbl.Font = Enum.Font.Gotham
			lbl.TextWrapped = true
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = frame
			return self
		end

		function api:Grid(opts)
			local cols = (type(opts) == "table" and tonumber(opts.Columns)) or 2
			local cardH = (type(opts) == "table" and tonumber(opts.Height)) or 58

			local gridFrame = Instance.new("Frame")
			gridFrame.Size = UDim2.new(1, 0, 0, cardH * 2 + 6)
			gridFrame.BackgroundTransparency = 1
			gridFrame.LayoutOrder = nextOrder()
			gridFrame.Parent = page

			local uig = Instance.new("UIGridLayout")
			uig.CellSize = UDim2.new(1 / cols, -4, 0, cardH)
			uig.CellPadding = UDim2.new(0, 6, 0, 6)
			uig.SortOrder = Enum.SortOrder.LayoutOrder
			uig.Parent = gridFrame

			local cardCount = 0
			return {
				Card = function(_, cOpts)
					cardCount += 1
					local rows = math.max(1, math.ceil(cardCount / cols))
					gridFrame.Size = UDim2.new(1, 0, 0, rows * cardH + (rows - 1) * 6)

					local toneMap = {
						Accent = THEME.accent,
						Success = THEME.success,
						Warning = THEME.warning,
						Info = THEME.info,
					}
					local accentCol = toneMap[cOpts and cOpts.Tone] or THEME.accent

					local card = Instance.new("Frame")
					card.BackgroundColor3 = THEME.panel
					card.BorderSizePixel = 0
					card.LayoutOrder = cardCount
					card.Parent = gridFrame
					corner(card, 6)
					stroke(card, THEME.border, 1)
					padding(card, 8, 8, 5, 5)

					local nameLbl = Instance.new("TextLabel")
					nameLbl.Size = UDim2.new(1, 0, 0, 16)
					nameLbl.BackgroundTransparency = 1
					nameLbl.Text = tostring(cOpts and cOpts.Name or "")
					nameLbl.TextColor3 = THEME.subtext
					nameLbl.TextSize = 11
					nameLbl.Font = Enum.Font.Gotham
					nameLbl.TextXAlignment = Enum.TextXAlignment.Left
					nameLbl.Parent = card

					local valLbl = Instance.new("TextLabel")
					valLbl.Size = UDim2.new(1, 0, 0, 22)
					valLbl.Position = UDim2.new(0, 0, 0, 18)
					valLbl.BackgroundTransparency = 1
					valLbl.Text = tostring(cOpts and cOpts.Value or "-")
					valLbl.TextColor3 = accentCol
					valLbl.TextSize = 15
					valLbl.Font = Enum.Font.GothamBold
					valLbl.TextXAlignment = Enum.TextXAlignment.Left
					valLbl.Parent = card

					return {
						Set = function(_, newVal)
							pcall(function() valLbl.Text = tostring(newVal) end)
						end,
					}
				end,
			}
		end

		function api:Toggle(opts)
			local current = (type(opts) == "table" and opts.Default == true) or false
			local cb = type(opts) == "table" and opts.Callback or nil

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundColor3 = THEME.item
			row.BorderSizePixel = 0
			row.LayoutOrder = nextOrder()
			row.Parent = page
			corner(row, 6)
			padding(row, 8, 8, 4, 4)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -54, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = tostring(type(opts) == "table" and opts.Text or "Toggle")
			lbl.TextColor3 = THEME.text
			lbl.TextSize = 12
			lbl.Font = Enum.Font.Gotham
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Parent = row

			local pill = Instance.new("TextButton")
			pill.Size = UDim2.new(0, 42, 0, 20)
			pill.Position = UDim2.new(1, -42, 0.5, -10)
			pill.BackgroundColor3 = current and THEME.success or THEME.off
			pill.Text = current and "ON" or "OFF"
			pill.TextColor3 = Color3.new(1, 1, 1)
			pill.TextSize = 10
			pill.Font = Enum.Font.GothamBold
			pill.Parent = row
			corner(pill, 10)

			local function setState(val, fireCb)
				current = not not val
				pill.BackgroundColor3 = current and THEME.success or THEME.off
				pill.Text = current and "ON" or "OFF"
				if fireCb and type(cb) == "function" then
					pcall(cb, current)
				end
			end

			pill.MouseButton1Click:Connect(function()
				setState(not current, true)
			end)

			return {
				Set = function(_, v) setState(v, false) end,
				Get = function() return current end,
			}
		end

		function api:Slider(opts)
			local minVal = tonumber(opts.Min) or 0
			local maxVal = tonumber(opts.Max) or 100
			local decimals = tonumber(opts.Decimals) or 0
			local suffix = tostring(opts.Suffix or "")
			local cb = opts.Callback

			local function roundVal(v)
				v = math.clamp(tonumber(v) or minVal, minVal, maxVal)
				if decimals <= 0 then
					return math.floor(v + 0.5)
				end
				local mult = 10 ^ decimals
				return math.floor(v * mult + 0.5) / mult
			end

			local current = roundVal(opts.Default)

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 42)
			row.BackgroundColor3 = THEME.item
			row.BorderSizePixel = 0
			row.LayoutOrder = nextOrder()
			row.Parent = page
			corner(row, 6)
			padding(row, 8, 8, 5, 5)

			local top = Instance.new("TextLabel")
			top.Size = UDim2.new(1, 0, 0, 16)
			top.BackgroundTransparency = 1
			top.Text = tostring(opts.Text or "Slider") .. ": " .. tostring(current) .. suffix
			top.TextColor3 = THEME.text
			top.TextSize = 12
			top.Font = Enum.Font.Gotham
			top.TextXAlignment = Enum.TextXAlignment.Left
			top.Parent = row

			local track = Instance.new("TextButton")
			track.Size = UDim2.new(1, 0, 0, 10)
			track.Position = UDim2.new(0, 0, 0, 22)
			track.BackgroundColor3 = THEME.panel
			track.Text = ""
			track.AutoButtonColor = false
			track.Parent = row
			corner(track, 5)

			local fill = Instance.new("Frame")
			local ratio = (maxVal > minVal) and ((current - minVal) / (maxVal - minVal)) or 0
			fill.Size = UDim2.new(math.clamp(ratio, 0, 1), 0, 1, 0)
			fill.BackgroundColor3 = THEME.accent
			fill.BorderSizePixel = 0
			fill.Parent = track
			corner(fill, 5)

			local function applyFromX(xPos)
				local r = math.clamp((xPos - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				current = roundVal(minVal + r * (maxVal - minVal))
				local newRatio = (maxVal > minVal) and ((current - minVal) / (maxVal - minVal)) or 0
				fill.Size = UDim2.new(math.clamp(newRatio, 0, 1), 0, 1, 0)
				top.Text = tostring(opts.Text or "Slider") .. ": " .. tostring(current) .. suffix
				if type(cb) == "function" then pcall(cb, current) end
			end

			local sliding = false
			track.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					sliding = true
					applyFromX(input.Position.X)
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					applyFromX(input.Position.X)
				end
			end)
			UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					sliding = false
				end
			end)

			return self
		end

		function api:Dropdown(opts)
			local rawOptions = opts.Options or {}
			local cb = opts.Callback
			local items = {}
			for _, opt in ipairs(rawOptions) do
				if type(opt) == "table" then
					table.insert(items, {code = opt.code or opt.label, label = tostring(opt.label or opt.code)})
				else
					table.insert(items, {code = opt, label = tostring(opt)})
				end
			end

			local selectedCode = opts.Default or (items[1] and items[1].code)
			local idx = 1
			for i, it in ipairs(items) do
				if it.code == selectedCode then idx = i; break end
			end

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundColor3 = THEME.item
			row.BorderSizePixel = 0
			row.LayoutOrder = nextOrder()
			row.Parent = page
			corner(row, 6)
			padding(row, 8, 8, 4, 4)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.45, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = tostring(opts.Text or "Option")
			lbl.TextColor3 = THEME.text
			lbl.TextSize = 12
			lbl.Font = Enum.Font.Gotham
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = row

			local cycleBtn = Instance.new("TextButton")
			cycleBtn.Size = UDim2.new(0.53, 0, 1, 0)
			cycleBtn.Position = UDim2.new(0.47, 0, 0, 0)
			cycleBtn.BackgroundColor3 = THEME.panel
			cycleBtn.Text = (items[idx] and items[idx].label or tostring(selectedCode or "")) .. "  >"
			cycleBtn.TextColor3 = THEME.accent
			cycleBtn.TextSize = 12
			cycleBtn.Font = Enum.Font.GothamBold
			cycleBtn.TextTruncate = Enum.TextTruncate.AtEnd
			cycleBtn.Parent = row
			corner(cycleBtn, 5)

			cycleBtn.MouseButton1Click:Connect(function()
				if #items == 0 then return end
				idx = (idx % #items) + 1
				local chosen = items[idx]
				cycleBtn.Text = chosen.label .. "  >"
				if type(cb) == "function" then pcall(cb, chosen.code) end
			end)

			return self
		end

		function api:Button(opts)
			local cb = type(opts) == "table" and opts.Callback or nil
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, 0, 0, 30)
			btn.BackgroundColor3 = THEME.accent
			btn.Text = tostring(type(opts) == "table" and opts.Text or "Button")
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.TextSize = 12
			btn.Font = Enum.Font.GothamBold
			btn.LayoutOrder = nextOrder()
			btn.Parent = page
			corner(btn, 6)

			btn.MouseButton1Click:Connect(function()
				if type(cb) == "function" then pcall(cb) end
			end)
			return self
		end

		function api:Input(opts)
			local cb = type(opts) == "table" and opts.Callback or nil
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundColor3 = THEME.item
			row.BorderSizePixel = 0
			row.LayoutOrder = nextOrder()
			row.Parent = page
			corner(row, 6)
			padding(row, 8, 8, 4, 4)

			local box = Instance.new("TextBox")
			box.Size = UDim2.new(1, 0, 1, 0)
			box.BackgroundTransparency = 1
			box.Text = tostring(type(opts) == "table" and opts.Default or "")
			box.PlaceholderText = tostring(type(opts) == "table" and opts.Placeholder or "")
			box.TextColor3 = THEME.text
			box.PlaceholderColor3 = THEME.subtext
			box.TextSize = 12
			box.Font = Enum.Font.Gotham
			box.TextXAlignment = Enum.TextXAlignment.Left
			box.ClearTextOnFocus = false
			box.Parent = row

			if type(opts) == "table" and opts.Live then
				box:GetPropertyChangedSignal("Text"):Connect(function()
					if type(cb) == "function" then pcall(cb, box.Text) end
				end)
			end
			box.FocusLost:Connect(function()
				if type(cb) == "function" then pcall(cb, box.Text) end
			end)
			return self
		end

		function api:LastSection()
			return self
		end

		return api
	end

	local function createTab(name)
		if tabs[name] then return tabs[name].section end
		local btn = Instance.new("TextButton")
		btn.Name = name .. "Tab"
		btn.Size = UDim2.new(0, 76, 1, 0)
		btn.BackgroundColor3 = THEME.item
		btn.Text = name
		btn.TextColor3 = THEME.subtext
		btn.TextSize = 11
		btn.Font = Enum.Font.GothamBold
		btn.Parent = tabBar
		corner(btn, 5)

		local page = Instance.new("ScrollingFrame")
		page.Name = name .. "Page"
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = THEME.border
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.Visible = false
		page.Parent = pagesHolder

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Vertical
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = page
		padding(page, 2, 6, 4, 8)

		local sec = makeSection(page)
		tabs[name] = {button = btn, page = page, section = sec}

		btn.MouseButton1Click:Connect(function()
			selectTab(name)
		end)

		if not activeTabName then
			selectTab(name)
		end

		return sec
	end

	local rootSection = {}
	function rootSection:Sub(name)
		return createTab(tostring(name))
	end
	for _, method in ipairs({"Header", "Toggle", "Slider", "Dropdown", "Button", "Input", "Paragraph", "Grid", "LastSection"}) do
		rootSection[method] = function(_, ...)
			local sec = tabs[activeTabName] and tabs[activeTabName].section or createTab("Farm")
			return sec[method](sec, ...)
		end
	end

	local window = {
		Notify = function(_, opts)
			local title = type(opts) == "table" and tostring(opts.Title or "CandlesFarm") or tostring(opts)
			local text = type(opts) == "table" and tostring(opts.Text or "") or ""
			local kind = type(opts) == "table" and tostring(opts.Kind or "info"):lower() or "info"
			local dur = type(opts) == "table" and tonumber(opts.Duration) or 3

			print(("[CandlesFarm] %s%s"):format(title, text ~= "" and (" - " .. text) or ""))

			local toast = Instance.new("Frame")
			toast.Size = UDim2.new(1, 0, 0, text ~= "" and 44 or 30)
			toast.BackgroundColor3 = THEME.panel
			toast.BorderSizePixel = 0
			toast.Parent = toastHolder
			corner(toast, 6)
			stroke(toast, kind == "error" and THEME.danger or (kind == "success" and THEME.success or THEME.accent), 1)
			padding(toast, 8, 8, 4, 4)

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, 0, 0, 16)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = title
			tLbl.TextColor3 = THEME.text
			tLbl.TextSize = 12
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.Parent = toast

			if text ~= "" then
				local bLbl = Instance.new("TextLabel")
				bLbl.Size = UDim2.new(1, 0, 0, 16)
				bLbl.Position = UDim2.new(0, 0, 0, 18)
				bLbl.BackgroundTransparency = 1
				bLbl.Text = text
				bLbl.TextColor3 = THEME.subtext
				bLbl.TextSize = 11
				bLbl.Font = Enum.Font.Gotham
				bLbl.TextXAlignment = Enum.TextXAlignment.Left
				bLbl.Parent = toast
			end

			task.delay(math.clamp(dur, 1, 10), function()
				pcall(function() toast:Destroy() end)
			end)
		end,
	}

	return rootSection, window, function()
		pcall(function() screenGui:Destroy() end)
	end
end

local simpleSection, simpleWindow, destroySimpleUI = createSimpleUI()

local function getRoles()
	local override = gv.__CandlesRolesOverride
	if type(override) == "function" then
		local ok, result = pcall(override)
		if ok and type(result) == "table" and next(result) then return result end
	end
	local roles, found = {}, false

	for _, p in Players:GetPlayers() do
		local role = p:GetAttribute("Role")
		if role then
			roles[p.Name] = {
				Role   = tostring(role),
				Dead   = p:GetAttribute("Dead")   == true,
				Killed = p:GetAttribute("Killed") == true,
			}
			found = true
		end
	end
	if found then
		if not roles[player.Name] then
			roles[player.Name] = {Role = "Innocent", Dead = false}
		end
		return roles
	end

	for _, path in {{"Modules","Roles"}, {"Modules","RoleData"}, {"Roles"}} do
		local cur, ok = ReplicatedStorage, true
		for _, name in path do
			cur = cur:FindFirstChild(name)
			if not cur then ok = false; break end
		end
		if ok and cur:IsA("ModuleScript") then
			local okReq, result = pcall(require, cur)
			if okReq and type(result) == "table" and next(result) then return result end
		end
	end

	for _, p in Players:GetPlayers() do
		local char = p.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum and hum.DisplayName and hum.DisplayName ~= "" and hum.DisplayName ~= p.DisplayName then
				roles[p.Name] = {Role = hum.DisplayName, Dead = hum.Health <= 0}
				found = true
			end
			local tag = char:FindFirstChild("Role")
			if tag and tag:IsA("StringValue") then
				roles[p.Name] = {Role = tag.Value, Dead = not hum or hum.Health <= 0}
				found = true
			end
		end
	end

	if not roles[player.Name] then
		local char = player.Character
		local hum  = char and char:FindFirstChildOfClass("Humanoid")
		roles[player.Name] = {
			Role = (hum and hum.DisplayName and hum.DisplayName ~= "" and hum.DisplayName) or "Innocent",
			Dead = not hum or hum.Health <= 0,
		}
		found = true
	end
	return roles
end

local dropsShim = {
	findDrop = function()
		for _, item in Workspace:GetChildren() do
			if not item:IsA("Model") then continue end
			local lower = item.Name:lower()
			if not (lower == "gun" or lower:find("^gun") or lower:find("droppedgun") or lower:find("weapon")) then continue end
			local handle = item:FindFirstChild("Handle") or item:FindFirstChildWhichIsA("BasePart")
			if handle and handle:FindFirstChild("TouchInterest") then return handle end
		end
		return nil
	end,
}

local AimTargetShim = {
	murderer = function(_, roles)
		if type(roles) ~= "table" then return nil end
		for name, role in roles do
			if type(role) ~= "table" or not role.Role then continue end
			if not tostring(role.Role):lower():find("murder") then continue end
			if role.Dead == true or role.Killed == true then continue end
			local p = Players:FindFirstChild(name)
			if not p or not p.Character then continue end
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then return nil, p.Character end
		end
		return nil
	end,
}

local SheriffRuntimeShim = {
	gun = function(ctx)
		local char = ctx.player.Character
		local gun = char and char:FindFirstChild("Gun")
		if gun then return gun end
		local bp = ctx.player:FindFirstChild("Backpack")
		return bp and bp:FindFirstChild("Gun")
	end,
}

_G.AimTarget      = AimTargetShim
_G.SheriffRuntime = SheriffRuntimeShim
gv.AimTarget      = AimTargetShim
gv.SheriffRuntime = SheriffRuntimeShim

gv.__CandlesAimX = gv.__CandlesAimX or {
	alive   = true,
	L       = 0.15,
	ready   = function() return true end,
	fireFor = function(target, _, _)
		local char = player.Character
		if not char or not target then return false end
		local hum  = char:FindFirstChildOfClass("Humanoid")
		local gun  = char:FindFirstChild("Gun")
		if not gun then
			local bp = player:FindFirstChild("Backpack")
			gun = bp and bp:FindFirstChild("Gun")
			if gun and gun:IsA("Tool") and hum then hum:EquipTool(gun) end
		end
		if not gun or gun.Parent ~= char then return false end
		local tHum = target:FindFirstChildOfClass("Humanoid")
		local cam  = Workspace.CurrentCamera
		if tHum and cam then cam.CameraSubject = tHum end
		pcall(function() gun:Activate() end)
		return true
	end,
}

gv.__CandlesShotMurder = gv.__CandlesShotMurder or function()
	local roles = getRoles()
	local _, murderer = AimTargetShim.murderer(nil, roles)
	if not murderer then return end
	gv.__CandlesAimX.fireFor(murderer, true, false)
end

local configuration = {
	farm = {
		method = "Under Map", speed = 21, tpSpeed = 26, fastSpeed = 24,
		rejoin = true, zShoot = true, zKill = true, zFling = true,
	},
	boxes = {id = "Halloween2026Box", cur = "Auto", delay = 1, anim = false},
}

local context = {
	environment   = environment,
	player        = player,
	workspace     = Workspace,
	players       = Players,
	storage       = ReplicatedStorage,
	collection    = CollectionService,
	runService    = RunService,
	teleport      = TeleportService,
	coreGui       = CoreGui,
	guiService    = GuiService,
	http          = httpShim,
	translation   = translationShim,
	section       = simpleSection,
	window        = simpleWindow,
	configuration = configuration,
	roles         = getRoles,
	drops         = dropsShim,
	isAlive       = function() return true end,
	connect       = function(signal, fn) return signal:Connect(fn) end,
}

gv.script_key = gv.script_key or "Candles_tpfarm_standalone"

-- =====================================================================
-- MODULE BODY
-- =====================================================================
local FarmState = {}
local FARM_ROLES = {Zombie = true, Survivor = true, Vampire = true, Hunter = true, Villager = true, Freezer = true, Runner = true}
local FARM_OPTIONS = {"respawnOnFull", "antiFling", "avoidMurder", "autoFling", "killAura", "pickGun", "shootOnFull"}

function FarmState.create(context)
	local state = {enabled = false, round = false, active = false, session = 0, total = 0, rate = 0,
		respawnOnFull = false, antiFling = false, avoidMurder = false, autoFling = false, killAura = true,
		pickGun = true, shootOnFull = true, collected = {}, full = {}, skipped = {}, containers = {}, containersAt = 0,
		bagItems = {}, bagAt = 0, coinsStarted = 0, knownRound = false, forcedFull = false, dirty = false}
	local environment = context.environment
	pcall(function()
		if not environment.isfile or not environment.readfile or not environment.isfile("CandlesFarm_config.json") then return end
		local saved = context.http:JSONDecode(environment.readfile("CandlesFarm_config.json"))
		if type(saved) ~= "table" then return end
		for _, key in FARM_OPTIONS do if type(saved[key]) == "boolean" then state[key] = saved[key] end end
		if type(saved.totalCoins) == "number" then state.total = saved.totalCoins end
	end)
	return state
end

function FarmState.save(context, state)
	if type(context.environment.writefile) ~= "function" then return end
	pcall(function()
		local saved = {totalCoins = state.total}
		for _, key in FARM_OPTIONS do saved[key] = state[key] end
		context.environment.writefile("CandlesFarm_config.json", context.http:JSONEncode(saved))
	end)
end

function FarmState.roundStart(state, now, coinsStarted)
	state.round, state.skipped = true, {}
	if not coinsStarted then state.collected = {} end
	table.clear(state.full)
	state.forcedFull, state.coinsStarted, state.knownRound = false, coinsStarted and now or 0, true
	if not coinsStarted then state.active = false end
end

function FarmState.roundEnd(state)
	state.round, state.active, state.collected, state.forcedFull, state.coinsStarted = false, false, {}, false, 0
end

function FarmState.coinCollected(state, now, kind, count, maximum)
	if state.coinsStarted == 0 then state.coinsStarted = now end
	if type(kind) == "string" and type(count) == "number" and type(maximum) == "number" then state.full[kind] = count >= maximum end
	local name = type(kind) == "string" and kind or "Coin"
	local previous = state.collected[name] or 0
	if not state.knownRound and state.collected[name] == nil and type(count) == "number" and count > 1 then previous = count - 1 end
	local added = 1
	if type(count) == "number" then
		added = count >= previous and count - previous or count
		state.collected[name] = count
	end
	if added > 0 then state.session, state.total, state.dirty = state.session + added, state.total + added, true end
	return added
end

function FarmState.refreshBag(context, state)
	local gui = context.player:FindFirstChild("PlayerGui")
	local main = gui and gui:FindFirstChild("MainGUI")
	local game = main and main:FindFirstChild("Game")
	state.bag, state.bagItems = game and game:FindFirstChild("CoinBags") or nil, {}
	if not state.bag then return end
	for _, item in state.bag:GetDescendants() do
		if item.Name == "Full" and item:IsA("GuiObject") and not item:FindFirstAncestorWhichIsA("LuaSourceContainer") then
			table.insert(state.bagItems, item)
		end
	end
end

function FarmState.isFull(context, state, now)
	if state.forcedFull then return true end
	if state.coinsStarted == 0 then return false end
	local any, all = false, true
	for _, full in state.full do any = true; if not full then all = false end end
	if any and all then return true end
	if now - state.coinsStarted < 2 then return false end
	if not state.bag or not state.bag.Parent or now - state.bagAt > 2 then
		state.bagAt = now
		FarmState.refreshBag(context, state)
	end
	if not state.bag or not state.bag.Visible then return false end
	for _, item in state.bagItems do if item.Parent and item.Visible then return true end end
	return false
end

function FarmState.validCoin(context, state, coin)
	if context.environment.getgenv().__CandlesAntiCoin or not coin or not coin.Parent or not coin:IsA("BasePart") then return false end
	if not coin:FindFirstChild("TouchInterest") or coin:GetAttribute("Collected") or state.skipped[coin] then return false end
	local id = coin:GetAttribute("CoinID")
	if id ~= nil and state.full[id] then return false end
	return true
end

function FarmState.containers(context, state, now)
	if now - state.containersAt < 0.5 then return state.containers end
	state.containersAt = now
	local containers, seen = {}, {}
	for _, object in context.workspace:GetChildren() do
		local container = object:FindFirstChild("CoinContainer")
		if container and not seen[container] then seen[container] = true; table.insert(containers, container) end
	end
	for _, coin in context.collection:GetTagged("ServerCoinPart") do
		local container = coin.Parent
		if container and not seen[container] and container ~= context.workspace and container:IsDescendantOf(context.workspace) then
			seen[container] = true
			table.insert(containers, container)
		end
	end
	state.containers = containers
	return containers
end

function FarmState.canFarm(context, state, roles)
	if context.environment.getgenv().__CandlesRoleFarmHold or type(roles) ~= "table" then return false end
	local role = roles[context.player.Name]
	if not role or not role.Role then return false end
	if role.Dead ~= true and role.Killed ~= true then return true end
	local character = context.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return FARM_ROLES[tostring(role.Role)] == true and humanoid ~= nil and humanoid.Health > 0
end

local FarmMotion = {}

function FarmMotion.create()
	return {phase = "idle", gotT = 0, learn = {}, tries = 0, got = 0, fails = 0, info = {}, skip = {}, pending = {},
		att = {}, gapT = 4.5, tp = {}, containerAt = 0, containers = {}, filterAt = 0}
end

function FarmMotion.parts(character)
	local parts = {}
	if not character then return parts end
	local head = character:FindFirstChild("Head")
	if head then table.insert(parts, head) end
	for _, child in character:GetChildren() do
		if not child:IsA("Accessory") then continue end
		local handle = child:FindFirstChild("Handle")
		if handle then table.insert(parts, handle) end
	end
	for _, name in {"UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso"} do
		local part = character:FindFirstChild(name)
		if part then table.insert(parts, part) end
	end
	return parts
end

function FarmMotion.touch(context, character, coin)
	local environment = context.environment
	if type(environment.firetouchinterest) ~= "function" or not character or not coin or not coin.Parent then return end
	local globals = environment.getgenv()
	if globals.__CandlesInvis and globals.__CandlesInvis.active then globals.__CandlesInvisPause = environment.os.clock() + 0.35 end
	for _, part in FarmMotion.parts(character) do
		pcall(function() environment.firetouchinterest(part, coin, 0); environment.firetouchinterest(part, coin, 1) end)
	end
end

function FarmMotion.containers(context, state, motion, now)
	if now - motion.containerAt > 1 then
		motion.containerAt = now
		motion.containers = FarmState.containers(context, state, now)
	end
	return motion.containers
end

function FarmMotion.rayParams(context, state, motion, now)
	if not motion.rayParams then
		motion.rayParams = context.environment.RaycastParams.new()
		motion.rayParams.FilterType = context.environment.Enum.RaycastFilterType.Exclude
		pcall(function() motion.rayParams.RespectCanCollide = true end)
	end
	if now - motion.filterAt > 1 then
		motion.filterAt = now
		local ignored = {}
		for _, plr in context.players:GetPlayers() do if plr.Character then table.insert(ignored, plr.Character) end end
		for _, container in FarmMotion.containers(context, state, motion, now) do table.insert(ignored, container) end
		motion.rayParams.FilterDescendantsInstances = ignored
	end
	return motion.rayParams
end

function FarmMotion.floor(context, state, motion, position, offset, depth, now)
	local vector = context.environment.Vector3
	local hit = context.workspace:Raycast(position + vector.new(0, offset or 0.5, 0), vector.new(0, -(depth or 50), 0),
		FarmMotion.rayParams(context, state, motion, now))
	return hit and hit.Position.Y or nil
end

function FarmMotion.coinInfo(context, state, motion, coin, now)
	if motion.info[coin] then return motion.info[coin] end
	local position = coin.Position
	local surface = FarmMotion.floor(context, state, motion, position, 0.5, 40, now) or position.Y - 3
	local hide = context.environment.Vector3.new(position.X, surface - 3.8, position.Z)
	local info = {surf = surface, hide = hide, exposed = FarmMotion.floor(context, state, motion, hide, 0, 7, now) ~= nil}
	motion.info[coin] = info
	return info
end

function FarmMotion.murderPenalty(state, position, murderer)
	if not murderer then return 0 end
	local distance = (position - murderer).Magnitude
	if distance < 24 then return state.avoidMurder and 1000000 or 300 end
	if distance < 48 then return (48 - distance) * 2 end
	return 0
end

function FarmMotion.choose(context, state, motion, position, murderer, now)
	local chosen, lowest
	for _, container in FarmMotion.containers(context, state, motion, now) do
		if not container.Parent then continue end
		for _, coin in container:GetChildren() do
			if not FarmState.validCoin(context, state, coin) or (motion.skip[coin] or 0) >= now or motion.pending[coin] then continue end
			local info = FarmMotion.coinInfo(context, state, motion, coin, now)
			local score = (info.hide - position).Magnitude + math.max(0, coin.Position.Y - info.hide.Y) * 1.2
			if info.exposed then score += 25 end
			score += FarmMotion.murderPenalty(state, coin.Position, murderer)
			if not lowest or score < lowest then chosen, lowest = coin, score end
		end
	end
	if chosen and state.avoidMurder and lowest >= 1000000 then return nil end
	return chosen, lowest
end

function FarmMotion.jump(context, motion, root, destination, forced, now)
	if not forced and (destination - root.Position).Magnitude <= 1000 then return false end
	root.CFrame = context.environment.CFrame.new(destination)
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = context.environment.Vector3.zero, context.environment.Vector3.zero
	motion.goT, motion.jumps = now, (motion.jumps or 0) + 1
	return true
end

function FarmMotion.hideAt(context, state, motion, root, now)
	local floor = FarmMotion.floor(context, state, motion, root.Position, 9, 30, now)
	if not floor then return root.Position end
	local position = root.Position
	return context.environment.Vector3.new(position.X, math.min(position.Y, floor - 3.8), position.Z)
end

function FarmMotion.canShootAt(context, position, root)
	local environment, workspace = context.environment, context.workspace
	local character = root.Parent
	local head = character and character:FindFirstChild("Head")
	if not head then return true end
	local attachment = root:FindFirstChild("GunRaycastAttachment")
	local ray = environment.RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances = environment.Enum.RaycastFilterType.Exclude, {character}
	if not attachment then
		local overlap = environment.OverlapParams.new()
		overlap.FilterType, overlap.FilterDescendantsInstances = environment.Enum.RaycastFilterType.Exclude, {character}
		return #workspace:GetPartBoundsInBox(environment.CFrame.new(position + environment.Vector3.new(0, 1, 0)),
			environment.Vector3.new(5, 4.5, 5), overlap) == 0
	end
	local vector, frame = environment.Vector3, environment.CFrame
	local headLocal, muzzle = root.CFrame:PointToObjectSpace(head.Position), attachment.CFrame
	local offsets = {vector.zero, vector.new(0.2, 0, 0), vector.new(-0.2, 0, 0), vector.new(0, 0.2, 0), vector.new(0, -0.2, 0)}
	local function clear(pose)
		local endpoint = (pose * muzzle).Position
		for _, offset in offsets do
			local origin = pose * (headLocal + offset)
			local direction = endpoint - origin
			if direction.Magnitude > 0.001 and workspace:Raycast(origin, direction * ((direction.Magnitude + 0.6) / direction.Magnitude), ray) then return false end
		end
		return true
	end
	for index = 0, 7 do
		local pose = frame.new(position) * frame.Angles(0, index * math.pi / 4, 0)
		if clear(pose) and clear(pose * frame.Angles(0, math.rad(25), 0)) and clear(pose * frame.Angles(0, -math.rad(25), 0)) then return true end
	end
	return false
end

function FarmMotion.findShootSpot(context, root, position, startDepth)
	local vector = context.environment.Vector3
	local minimum = context.workspace.FallenPartsDestroyHeight + 25
	local depth = startDepth or 0
	for offset = depth, depth + 48, 2 do
		local candidate = position - vector.new(0, offset, 0)
		if candidate.Y < minimum then break end
		if FarmMotion.canShootAt(context, candidate, root) then return candidate, offset end
	end
	return position - vector.new(0, depth, 0), depth
end

function FarmMotion.shootSpot(context, state, motion, root, now)
	local spot = motion.spot
	local vector = context.environment.Vector3
	if not spot or vector.new(spot.X - root.Position.X, 0, spot.Z - root.Position.Z).Magnitude > 10 then
		motion.spotBase = FarmMotion.hideAt(context, state, motion, root, now)
		motion.spot, motion.spotD = FarmMotion.findShootSpot(context, root, motion.spotBase, 0)
		motion.spotT = now
		return motion.spot
	end
	if (spot - root.Position).Magnitude < 1 and now - (motion.spotT or 0) > 1 then
		local guard = rawget(context.environment.getgenv(), "__CandlesMuzzle")
		if type(guard) == "table" and guard.at and now - guard.at < 0.2 and guard.blocked then
			motion.spot, motion.spotD = FarmMotion.findShootSpot(context, root, motion.spotBase or spot, (motion.spotD or 0) + 2)
		end
		motion.spotT = now
	end
	return motion.spot
end

function FarmMotion.skip(context, state, coin)
	state.skipped[coin] = true
	context.environment.task.delay(30, function() state.skipped[coin] = nil end)
end

function FarmMotion.underMap(context, state, motion, options)
	local now, root, velocity, gyro, character = options.time, options.root, options.velocity, options.gyro, options.character
	local murderer, gun = options.murderer, options.gun
	local speed = math.clamp(tonumber(context.configuration.farm.speed) or 21, 8, 22)
	local coin = motion.coin
	if gun then coin = gun end
	if not gun then
		if coin and not FarmState.validCoin(context, state, coin) then
			if motion.phase == "rise" and motion.riseFrom then
				table.insert(motion.learn, coin.Position.Y - root.Position.Y)
				if #motion.learn > 60 then table.remove(motion.learn, 1) end
			end
			motion.got, motion.coin, motion.phase, coin = motion.got + 1, nil, "go", nil
		end
		if not coin or motion.phase == "go" and now - (motion.pickT or 0) > 0.3 then
			motion.pickT = now
			local candidate, score = FarmMotion.choose(context, state, motion, root.Position, murderer, now)
			if candidate and candidate ~= coin then
				local current
				if coin and FarmState.validCoin(context, state, coin) then
					local info = FarmMotion.coinInfo(context, state, motion, coin, now)
					current = (info.hide - root.Position).Magnitude + math.max(0, coin.Position.Y - info.hide.Y) * 1.2
						+ (info.exposed and 25 or 0) + FarmMotion.murderPenalty(state, coin.Position, murderer)
				end
				if not current or score + 6 < current then
					motion.coin, motion.phase, motion.goT, motion.tries, coin = candidate, "go", now, motion.tries + 1, candidate
				end
			end
		end
	end
	if not coin then
		FarmMotion.move(context, root, velocity, gyro, FarmMotion.hideAt(context, state, motion, root, now), options.delta, speed)
		motion.phase = "wait"
		return
	end
	local info = FarmMotion.coinInfo(context, state, motion, coin, now)
	if motion.phase ~= "rise" then
		if motion.phase ~= "go" then motion.phase, motion.goT = "go", now end
		local force = state.firstJump and coin ~= gun
		if force then state.firstJump = false end
		FarmMotion.jump(context, motion, root, info.hide, force, now)
		local distance = FarmMotion.move(context, root, velocity, gyro, info.hide, options.delta, speed)
		if distance < 0.7 then motion.phase, motion.riseFrom, motion.dwellFrom = "rise", now, nil; return end
		if now - (motion.goT or now) > distance / math.max(speed, 1) + 4 then
			FarmMotion.skip(context, state, coin)
			motion.coin, motion.gunTarget, motion.fails, motion.phase = nil, nil, motion.fails + 1, "go"
		end
		return
	end
	if murderer and coin ~= gun then
		local distance = context.environment.Vector3.new(coin.Position.X - murderer.X, 0, coin.Position.Z - murderer.Z).Magnitude
		if distance < 12 then motion.skip[coin], motion.coin, motion.phase = now + 3, nil, "go"; return end
	end
	local attempts = motion.att[coin] or 0
	local gap = math.max(0.6, motion.gapT - 0.45 * attempts)
	local destination = context.environment.Vector3.new(info.hide.X, math.max(coin.Position.Y - gap, info.hide.Y), info.hide.Z)
	local distance = FarmMotion.move(context, root, velocity, gyro, destination, options.delta, speed)
	if now - (motion.touchAt or 0) >= 1 / 30 then motion.touchAt = now; FarmMotion.touch(context, character, coin) end
	if distance < 0.3 then
		motion.dwellFrom = motion.dwellFrom or now
		if now - motion.dwellFrom >= 0.1 + (coin == gun and 0.25 or 0) then
			motion.att[coin] = attempts + 1
			if attempts + 1 >= 4 then FarmMotion.skip(context, state, coin); motion.fails += 1 end
			if attempts + 1 < 4 then motion.pending[coin] = {t = now + 0.9, gap = gap} end
			if coin == gun then motion.gunTarget = nil end
			motion.coin, motion.dwellFrom, motion.phase = nil, nil, "go"
			return
		end
	end
	if now - (motion.riseFrom or now) > 1.4 then
		FarmMotion.skip(context, state, coin)
		if coin == gun then motion.gunTarget = nil end
		motion.coin, motion.fails, motion.phase = nil, motion.fails + 1, "go"
	end
end

function FarmMotion.fast(context, state, motion, options)
	local now, root, velocity, gyro, character = options.time, options.root, options.velocity, options.gyro, options.character
	local gun, murderer = options.gun, options.murderer
	local speed = math.clamp(tonumber(context.configuration.farm.fastSpeed) or 24, 8, 24)
	local coin = motion.coin
	if coin and coin ~= gun and (not FarmState.validCoin(context, state, coin) or motion.pending[coin]) then
		if not FarmState.validCoin(context, state, coin) then motion.got += 1 end
		motion.coin, coin = nil, nil
	end
	local target = gun
	if not target then
		if not coin or now - (motion.pickT or 0) > 0.3 then
			motion.pickT = now
			local best, lowest
			for _, container in FarmMotion.containers(context, state, motion, now) do
				if not container.Parent then continue end
				for _, candidate in container:GetChildren() do
					if not FarmState.validCoin(context, state, candidate) or (motion.skip[candidate] or 0) >= now or motion.pending[candidate] then continue end
					local score = (candidate.Position - root.Position).Magnitude + FarmMotion.murderPenalty(state, candidate.Position, murderer)
					if not lowest or score < lowest then best, lowest = candidate, score end
				end
			end
			if best and state.avoidMurder and lowest >= 1000000 then best = nil end
			if best and best ~= coin and (not coin or lowest + 6 < (coin.Position - root.Position).Magnitude + FarmMotion.murderPenalty(state, coin.Position, murderer)) then
				motion.coin, motion.goT, motion.tries, coin = best, now, motion.tries + 1, best
			end
		end
		target = coin
	end
	if not target then velocity.Velocity, motion.phase = context.environment.Vector3.zero, "wait"; return end
	motion.phase = "go"
	local force = state.firstJump and target ~= gun
	if force then state.firstJump = false end
	FarmMotion.jump(context, motion, root, target.Position, force, now)
	local distance = FarmMotion.move(context, root, velocity, gyro, target.Position, options.delta, speed)
	if distance < 4 then FarmMotion.touch(context, character, target) end
	if distance < 1 then
		motion.dwellFrom = motion.dwellFrom or now
		if now - motion.dwellFrom >= (target == gun and 0.25 or 0.05) then
			if target == gun then motion.gunTarget = nil end
			if target ~= gun then motion.pending[target] = {t = now + 0.9} end
			motion.coin, motion.dwellFrom = nil, nil
		end
		return
	end
	motion.dwellFrom = nil
	if now - (motion.goT or now) > distance / speed + 4 then
		FarmMotion.skip(context, state, target)
		if target == gun then motion.gunTarget = nil end
		motion.coin, motion.fails = nil, motion.fails + 1
	end
end

function FarmMotion.setTouch(context, state, motion, target, now)
	local teleport = motion.tp
	teleport.ct = teleport.ct or {}
	for coin in teleport.ct do
		if coin ~= target and coin.Parent then continue end
		if coin.Parent then pcall(function() coin.CanTouch = true end) end
		teleport.ct[coin] = nil
	end
	for _, container in FarmMotion.containers(context, state, motion, now) do
		if not container.Parent then continue end
		for _, coin in container:GetChildren() do
			if coin == target or teleport.ct[coin] or not coin:IsA("BasePart") or not coin.CanTouch or not coin:FindFirstChild("TouchInterest") then continue end
			teleport.ct[coin] = true
			pcall(function() coin.CanTouch = false end)
		end
	end
end

function FarmMotion.restoreTouch(motion)
	local teleport = motion.tp
	if not teleport or not teleport.ct then return end
	for coin in teleport.ct do
		if coin.Parent and not coin:GetAttribute("Collected") then pcall(function() coin.CanTouch = true end) end
	end
	teleport.ct = nil
end

function FarmMotion.teleportPick(context, state, motion, now, murderer, previous, current)
	local coins, teleport = {}, motion.tp
	for _, container in FarmMotion.containers(context, state, motion, now) do
		if not container.Parent then continue end
		for _, coin in container:GetChildren() do
			if not FarmState.validCoin(context, state, coin) or (motion.skip[coin] or 0) >= now then continue end
			table.insert(coins, coin)
			teleport.valid = teleport.valid or setmetatable({}, {__mode = "k"})
			teleport.valid[coin] = true
		end
	end
	if #coins == 0 then return nil end
	if previous and (coins[1].Position - previous).Magnitude > 1000 then previous = nil end
	local best, lowest, currentScore
	for _, coin in coins do
		local nearest, second, third = math.huge, math.huge, math.huge
		for _, other in coins do
			if other == coin then continue end
			local distance = (other.Position - coin.Position).Magnitude
			if distance < nearest then nearest, second, third = distance, nearest, second; continue end
			if distance < second then second, third = distance, second; continue end
			if distance < third then third = distance end
		end
		local score = previous and ((coin.Position - previous).Magnitude + 0.25 * (math.min(nearest, 120) + math.min(second, 120)))
			or math.min(nearest, 300) + math.min(second, 300) + math.min(third, 300)
		score += FarmMotion.murderPenalty(state, coin.Position, murderer)
		if coin == current then currentScore = score end
		if not lowest or score < lowest then best, lowest = coin, score end
	end
	if best and state.avoidMurder and lowest >= 1000000 then return nil end
	return best, lowest, currentScore
end

function FarmMotion.home(context, motion, now)
	if motion.homeCF and now - (motion.homeAt or 0) < 5 then return motion.homeCF end
	motion.homeAt, motion.homeCF = now, nil
	local lobby = context.workspace:FindFirstChild("Lobby")
	local spawns = lobby and lobby:FindFirstChild("Spawns")
	if not spawns then return nil end
	local total, count = context.environment.Vector3.zero, 0
	for _, part in spawns:GetDescendants() do
		if part:IsA("BasePart") then total, count = total + part.Position, count + 1 end
	end
	if count > 0 then motion.homeCF = context.environment.CFrame.new(total / count + context.environment.Vector3.new(0, 4, 0)) end
	return motion.homeCF
end

function FarmMotion.teleportReference(context, state, motion, root, now, tickTime)
	local teleport = motion.tp
	if teleport.lastAt == nil then
		teleport.lastAt = motion.evAt or 0
		if motion.evAt and now - motion.evAt < 20 then teleport.lastPos = motion.evPos end
		teleport.seenEv = motion.evAt or 0
		if not motion.evAt and state.coinsStarted > 0 and tickTime - state.coinsStarted > 5 then teleport.cold = now + 2.5 end
	end
	local event = motion.evAt
	if not event or event <= (teleport.seenEv or 0) then return end
	teleport.seenEv = event
	if event <= teleport.lastAt then return end
	teleport.lastAt = event
	if teleport.touchC and teleport.touchC.Parent and event - (teleport.touchT or 0) < 1.5 then
		teleport.lastPos = teleport.touchC.Position
		return
	end
	local position, nearest, selected = root and root.Position, nil, nil
	for coin in teleport.valid or {} do
		if not coin.Parent or not coin:GetAttribute("Collected") or not position then continue end
		local distance = (coin.Position - position).Magnitude
		if distance < 14 and (not nearest or distance < nearest) then nearest, selected = distance, coin end
	end
	if selected then teleport.lastPos = selected.Position; return end
	teleport.lastPos, teleport.cold = nil, event + 3
end

function FarmMotion.teleport(context, state, motion, options)
	local now, root, velocity, character, gun = options.time, options.root, options.velocity, options.character, options.gun
	local teleport = motion.tp
	local home = FarmMotion.home(context, motion, now) or teleport.start
	teleport.start = teleport.start or root.CFrame
	velocity.Velocity = context.environment.Vector3.zero
	FarmMotion.teleportReference(context, state, motion, root, now, options.tickTime)
	local function returnHome(phase, force)
		motion.phase = phase
		if home and (force or (root.Position - home.Position).Magnitude > 6) then root.CFrame = home end
		root.AssemblyLinearVelocity = context.environment.Vector3.zero
	end
	if teleport.cold and not gun and now < teleport.cold then returnHome("wait"); return end
	local coin = teleport.coin
	if coin then
		local isGun = coin == gun
		local collected = isGun and (coin.Parent == nil or options.hasGun) or not isGun and not FarmState.validCoin(context, state, coin)
		local done = false
		if collected then
			if isGun then motion.gunTarget = nil end
			if not isGun and coin:GetAttribute("Collected") then motion.got += 1 end
			if not isGun and teleport.touching then
				if now > teleport.lastAt then teleport.lastAt = now end
				if coin.Parent then teleport.lastPos = coin.Position end
				local latency = now - (teleport.at or now)
				if latency > 0 and latency < 0.6 then motion.tpLat = math.clamp((motion.tpLat or 0.1) * 0.8 + latency * 0.2, 0.03, 0.3) end
			end
			done = true
		end
		if not collected then
			if teleport.touching and now - teleport.at > 0.9 then
				FarmMotion.skip(context, state, coin)
				motion.fails += 1
				if isGun then motion.gunTarget = nil end
				done = true
			end
			if gun and not isGun then done = true end
		end
		if done then teleport.coin, teleport.touching = nil, false; returnHome("home", true); return end
	end
	if options.full and not gun then returnHome("full"); return end
	if not teleport.coin then
		local target = gun or FarmMotion.teleportPick(context, state, motion, now, options.murderer, teleport.lastPos)
		if not target then returnHome("home"); return end
		teleport.coin, teleport.touching, teleport.at = target, false, now
		teleport.hide = target == gun and target.Position or FarmMotion.coinInfo(context, state, motion, target, now).hide
		motion.tries += 1
		FarmMotion.setTouch(context, state, motion, target, now)
		teleport.ctAt = now
	end
	coin = teleport.coin
	if now - (teleport.ctAt or 0) > 0.1 then
		teleport.ctAt = now
		FarmMotion.setTouch(context, state, motion, coin, now)
	end
	local isGun = coin == gun
	if not isGun and not teleport.touching and now - (teleport.rpAt or 0) > 0.2 then
		teleport.rpAt = now
		local target, score, currentScore = FarmMotion.teleportPick(context, state, motion, now, options.murderer, teleport.lastPos, coin)
		if target and target ~= coin and (not currentScore or score + 2 < currentScore) then
			coin, teleport.coin, teleport.at = target, target, now
			teleport.hide = FarmMotion.coinInfo(context, state, motion, target, now).hide
			FarmMotion.setTouch(context, state, motion, target, now)
			teleport.ctAt = now
		end
	end
	local arrival = now
	if not isGun and teleport.lastPos and (coin.Position - teleport.lastPos).Magnitude < 1000 then
		local speed = math.clamp(tonumber(context.configuration.farm.tpSpeed) or 25, 10, 26)
		arrival = math.max(teleport.lastAt, teleport.lastAt + (coin.Position - teleport.lastPos).Magnitude / speed - 0.4 * (motion.tpLat or 0.1))
	end
	if not teleport.touching and now < arrival - 0.35 then returnHome("wait"); return end
	root.CFrame = context.environment.CFrame.new(teleport.hide)
	root.AssemblyLinearVelocity = context.environment.Vector3.zero
	if teleport.touching or now >= arrival then
		if not teleport.touching then teleport.touching, teleport.at = true, now end
		teleport.touchC, teleport.touchT = coin, now
		FarmMotion.touch(context, character, coin)
		motion.phase = "tp"
		return
	end
	motion.phase = "wait"
end

function FarmMotion.ensureMover(context, root, humanoid, withoutGyro)
	local environment = context.environment
	local velocity = root:FindFirstChild("CandlesFarmBV")
	if not velocity then
		velocity = environment.Instance.new("BodyVelocity")
		velocity.Name, velocity.MaxForce, velocity.P = "CandlesFarmBV", environment.Vector3.new(9e9, 9e9, 9e9), 30000
		velocity.Velocity = environment.Vector3.zero
		velocity:SetAttribute("CandlesMine", true)
		velocity.Parent = root
	end
	local gyro = root:FindFirstChild("CandlesFarmBG")
	if withoutGyro and gyro then pcall(function() gyro:Destroy() end); gyro = nil end
	if not withoutGyro and not gyro then
		gyro = environment.Instance.new("BodyGyro")
		gyro.Name, gyro.MaxTorque, gyro.P = "CandlesFarmBG", environment.Vector3.new(9e9, 9e9, 9e9), 30000
		gyro:SetAttribute("CandlesMine", true)
		gyro.CFrame = environment.CFrame.lookAt(root.Position, root.Position + environment.Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z + 1e-4))
		gyro.Parent = root
	end
	if humanoid and not humanoid.PlatformStand then pcall(function() humanoid.PlatformStand = true end) end
	return velocity, gyro
end

function FarmMotion.move(context, root, velocity, gyro, destination, delta, speed)
	local direction = destination - root.Position
	local distance = direction.Magnitude
	velocity.Velocity = distance < 0.05 and context.environment.Vector3.zero or direction.Unit * math.min(speed, distance / math.max(delta, 1 / 60))
	local horizontal = context.environment.Vector3.new(direction.X, 0, direction.Z)
	if gyro and horizontal.Magnitude > 0.4 then gyro.CFrame = context.environment.CFrame.lookAt(root.Position, root.Position + horizontal.Unit) end
	return distance
end

function FarmMotion.reset(context, motion, character)
	pcall(function()
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root then
			for _, name in {"CandlesFarmBV", "CandlesFarmBG"} do local object = root:FindFirstChild(name); if object then object:Destroy() end end
		end
		if humanoid and humanoid.PlatformStand then
			humanoid.PlatformStand = false
			if humanoid.Health > 0 then humanoid:ChangeState(context.environment.Enum.HumanoidStateType.GettingUp) end
		end
	end)
	if motion.ctRestore then pcall(motion.ctRestore) end
	motion.phase, motion.coin, motion.hold = "idle", nil, nil
end

function FarmMotion.updatePending(context, state, motion, now)
	for coin, entry in motion.pending do
		if type(entry) ~= "table" then continue end
		if FarmState.validCoin(context, state, coin) then
			if now > entry.t then
				motion.pending[coin] = nil
				motion.gapT, motion.miss = math.max(1, motion.gapT - 0.25), (motion.miss or 0) + 1
			end
			continue
		end
		motion.pending[coin] = nil
		motion.gapT, motion.ok = math.min(6, motion.gapT + 0.08), (motion.ok or 0) + 1
	end
end

local FarmRuntime = {}

FarmRuntime.MapFarm = {}

function FarmRuntime.MapFarm.create(context)
	local environment = context.environment
	local farm = {file = "CandlesHub/_mapfarm.json", data = {}, dirty = false, K = 1.3, first = setmetatable({}, {__mode = "k"})}
	farm.SEED = {house2 = 20.1, hospital3 = 21.7, office3 = 23.4, mansion2 = 24.7, hotel2 = 24.8, bank2 = 25,
		policestation = 25.2, factory = 26.5, biolab = 27, manor = 27.4, barn = 29.2, researchfacility = 29.9,
		vampirescastle = 30.2, farmhouse = 30.9, spaceship = 31.9, mineshaft = 34.7, workplace = 39, milbase = 41.8}
	pcall(function()
		if type(environment.isfile) ~= "function" or not environment.isfile(farm.file) then return end
		local data = context.http:JSONDecode(environment.readfile(farm.file))
		if type(data) == "table" then farm.data = data end
	end)
	farm.alias = type(farm.data.__alias) == "table" and farm.data.__alias or {}
	farm.data.__alias = farm.alias
	if farm.alias.hotel == nil then farm.alias.hotel = "hotel2" end
	if farm.alias.vampirecastle == nil then farm.alias.vampirecastle = "vampirescastle" end
	farm.key = function(name) return (string.lower(tostring(name or "")):gsub("[^%w]", "")) end
	farm.rec = function(key)
		if type(farm.data[key]) ~= "table" then farm.data[key] = {h = 0, d = 0, nn = 0, nnN = 0} end
		return farm.data[key]
	end
	farm.merge = function(key, target)
		farm.alias[key] = target
		local source = farm.data[key]
		if type(source) == "table" then
			local result = farm.rec(target)
			for _, field in {"h", "d", "nn", "nnN"} do result[field] = (tonumber(result[field]) or 0) + (tonumber(source[field]) or 0) end
			farm.data[key] = nil
		end
		farm.dirty = true
	end
	farm.guess = function(key, exists)
		for _, suffix in {"2", "3"} do if exists(key .. suffix) then return key .. suffix end end
		local base = key:match("^(.-)%d+$")
		if base and base ~= "" and exists(base) then return base end
		return nil
	end
	farm.fix = function(exists)
		local merges = {}
		for key, record in farm.data do
			if key == "__alias" or type(record) ~= "table" or exists(key) then continue end
			local target = type(farm.alias[key]) == "string" and farm.alias[key] or farm.guess(key, exists)
			if target then table.insert(merges, {key, target}) end
		end
		for _, pair in merges do farm.merge(pair[1], pair[2]) end
	end
	farm.ckey = function(name, map)
		local key = farm.key(name)
		if type(farm.alias[key]) == "string" then return farm.alias[key] end
		local vote = rawget(environment.getgenv(), "__CandlesVoteDbg")
		if not vote or type(vote.isKey) ~= "function" or vote.isKey(key) then return key end
		local guess = farm.guess(key, vote.isKey)
		if guess then farm.merge(key, guess); return guess end
		local win, first = vote.lastWin, map and farm.first[map]
		if not first or type(win) ~= "table" or type(win.k) ~= "string" or not vote.isKey(win.k) then return key end
		local time = tonumber(win.t) or 0
		if first < time - 1 or first - time >= 120 then return key end
		if farm.alias[win.k] ~= nil then return key end
		farm.merge(key, win.k)
		return win.k
	end
	farm.measured = function(key)
		local record = farm.data[key]
		return type(record) == "table" and ((tonumber(record.h) or 0) >= 12 or (tonumber(record.nnN) or 0) >= 3) or false
	end
	farm.map = function()
		for _, map in context.workspace:GetChildren() do
			if not map:IsA("Model") or not map:FindFirstChild("CoinContainer") then continue end
			if not farm.first[map] then farm.first[map] = environment.os.clock() end
			return map
		end
		return nil
	end
	farm.at = function()
		local motion = rawget(environment.getgenv(), "__CandlesFarmUF")
		local teleport = motion and motion.tp
		if teleport and teleport.touchC and teleport.touchC.Parent and environment.os.clock() - (teleport.touchT or 0) < 1.5 then
			return teleport.touchC.Position
		end
		local character = context.player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return root and root.Position or nil
	end
	farm.hop = function()
		local now, map, position = environment.os.clock(), farm.map(), farm.at()
		if position and map and farm.lp and farm.lk == map.Name and now - (farm.lt or 0) < 6 then
			local distance = (position - farm.lp).Magnitude
			if distance < 400 then
				local record = farm.rec(farm.ckey(map.Name, map))
				record.h = (tonumber(record.h) or 0) + 1
				record.d = (tonumber(record.d) or 0) + distance
				if record.h > 400 then record.h, record.d = record.h / 2, record.d / 2 end
				farm.dirty = true
			end
		end
		farm.lp, farm.lt, farm.lk = position, now, map and map.Name or nil
	end
	farm.calib = function()
		local hops, nearest = 0, 0
		for _, record in farm.data do
			if type(record) ~= "table" or (tonumber(record.h) or 0) < 15 or (tonumber(record.nnN) or 0) < 3 then continue end
			hops += record.d / record.h
			nearest += record.nn / record.nnN
		end
		if hops > 0 and nearest > 0 then farm.K = math.clamp(hops / nearest, 0.8, 3) end
	end
	farm.hopOf = function(key)
		local record = farm.data[key]
		if type(record) == "table" then
			if (tonumber(record.h) or 0) >= 12 then return record.d / record.h end
			if (tonumber(record.nnN) or 0) >= 3 then return record.nn / record.nnN * farm.K end
		end
		return farm.SEED[key]
	end
	farm.save = function()
		if not farm.dirty or type(environment.writefile) ~= "function" then return end
		farm.dirty = false
		pcall(function()
			if type(environment.isfolder) == "function" and not environment.isfolder("CandlesHub") and type(environment.makefolder) == "function" then
				environment.makefolder("CandlesHub")
			end
			environment.writefile(farm.file, context.http:JSONEncode(farm.data))
		end)
	end
	return farm
end

function FarmRuntime.MapFarm.sample(farm)
	local map = farm.map()
	local container = map and map:FindFirstChild("CoinContainer")
	if not container then return end
	local positions = {}
	for _, coin in container:GetChildren() do
		if coin:IsA("BasePart") and coin:FindFirstChild("TouchInterest") and not coin:GetAttribute("Collected") then
			table.insert(positions, coin.Position)
		end
	end
	if #positions < 8 then return end
	local total = 0
	for index, position in positions do
		local nearest = math.huge
		for other, target in positions do
			if index ~= other then nearest = math.min(nearest, (position - target).Magnitude) end
		end
		total += math.min(nearest, 300)
	end
	local record = farm.rec(farm.ckey(map.Name, map))
	record.nn = (tonumber(record.nn) or 0) + total / #positions
	record.nnN = (tonumber(record.nnN) or 0) + 1
	if record.nnN > 200 then record.nn, record.nnN = record.nn / 2, record.nnN / 2 end
	farm.dirty = true
end

function FarmRuntime.MapFarm.install(context, active)
	local farm, environment = FarmRuntime.MapFarm.create(context), context.environment
	environment.getgenv().__CandlesMapFarm = farm
	environment.task.spawn(function()
		local saved = environment.os.clock()
		while active() do
			environment.task.wait(3)
			pcall(FarmRuntime.MapFarm.sample, farm)
			if environment.os.clock() - saved > 20 then
				saved = environment.os.clock()
				pcall(farm.calib)
				farm.save()
			end
		end
	end)
	return farm
end

function FarmRuntime.zombie(context)
	local duel = rawget(context.environment.getgenv(), "__CandlesDuel")
	if type(duel) == "table" and duel.on and duel.mode == "Zombie" then return duel end
	return nil
end

function FarmRuntime.zombieTarget(context, motion, root, duel)
	if not duel or duel.mine ~= "prey" or context.configuration.farm.zShoot == false then return nil end
	local best, bestDistance, current, currentDistance
	for _, plr in context.players:GetPlayers() do
		if not duel.isFoe(plr) then continue end
		local character = duel.alive(plr)
		local target = character and character:FindFirstChild("HumanoidRootPart")
		if not target or target.Position.Y <= context.workspace.FallenPartsDestroyHeight + 30 then continue end
		local distance = (target.Position - root.Position).Magnitude
		if not bestDistance or distance < bestDistance then best, bestDistance = character, distance end
		if character == motion.zCur then current, currentDistance = character, distance end
	end
	if current and best ~= current and currentDistance < bestDistance + 8 then best = current end
	motion.zCur = best
	return best
end

function FarmRuntime.zombieFling(context, state, motion, duel, root, now)
	local environment, globals = context.environment, context.environment.getgenv()
	local fling = rawget(globals, "__CandlesFlingPersist")
	if state.flinging or environment.tick() - (state.lastFling or 0) < 1 or type(fling) ~= "function" then return end
	motion.zfs = motion.zfs or {}
	local best, lowest
	for _, plr in context.players:GetPlayers() do
		if not duel.isFoe(plr) or now < (motion.zfs[plr] or 0) then continue end
		local character = duel.alive(plr)
		local target = character and character:FindFirstChild("HumanoidRootPart")
		if not target or target.Position.Y <= context.workspace.FallenPartsDestroyHeight + 30 then continue end
		local backpack = plr:FindFirstChildOfClass("Backpack")
		local gun = character:FindFirstChild("Gun") or backpack and backpack:FindFirstChild("Gun")
		local score = (target.Position - root.Position).Magnitude + (gun and 0 or 100000)
		if not lowest or score < lowest then best, lowest = plr, score end
	end
	if not best then return end
	state.flinging, state.lastFling = true, environment.tick()
	local antiFling = state.antiFling
	state.antiFling = false
	environment.task.spawn(function()
		local ok, result = pcall(fling, best, {time = 12, stop = function()
			local character = context.player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			return not state.enabled or not state.round or not humanoid or humanoid.Health <= 0 or not FarmRuntime.zombie(context)
				or not duel.isFoe(best) or context.configuration.farm.zFling == false
		end})
		state.antiFling, state.flinging, state.lastFling = antiFling, false, environment.tick()
		if not ok or not result then motion.zfs[best] = environment.os.clock() + 6 end
	end)
end

function FarmRuntime.killAll(context)
	local character, environment = context.player.Character, context.environment
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return end
	local knife = character:FindFirstChild("Knife")
	if not knife then
		local backpack = context.player:FindFirstChild("Backpack")
		knife = backpack and backpack:FindFirstChild("Knife")
		if knife and knife:IsA("Tool") then knife.Parent = character end
	end
	if not knife then return end
	local handle = knife:FindFirstChild("Handle") or knife:FindFirstChildWhichIsA("BasePart")
	if not handle or not environment.firetouchinterest then return end
	for _, plr in context.players:GetPlayers() do
		if plr == context.player or not plr.Character then continue end
		local target = plr.Character
		local targetHumanoid, targetRoot = target:FindFirstChild("Humanoid"), target:FindFirstChild("HumanoidRootPart")
		if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then continue end
		for _, name in {"HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso", "Head"} do
			local part = target:FindFirstChild(name)
			if not part then continue end
			pcall(function()
				environment.firetouchinterest(handle, part, 0)
				environment.firetouchinterest(handle, part, 1)
				environment.firetouchinterest(part, handle, 0)
				environment.firetouchinterest(part, handle, 1)
			end)
		end
		pcall(function() knife:Activate() end)
	end
end

function FarmRuntime.shoot(context, motion, target)
	local character = context.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not target or not character or not humanoid or humanoid.Health <= 0 then return false end
	if not character:FindFirstChild("Gun") then
		local backpack = context.player:FindFirstChild("Backpack")
		local gun = backpack and backpack:FindFirstChild("Gun")
		if not gun then return false end
		pcall(function() humanoid:EquipTool(gun) end)
		return true
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local gyro = root and root:FindFirstChild("CandlesFarmBG")
	if gyro then pcall(function() gyro:Destroy() end) end
	local globals = context.environment.getgenv()
	local aim = rawget(globals, "__CandlesAimX")
	if aim and aim.alive and type(aim.fireFor) == "function" then
		if (type(aim.ready) ~= "function" or aim.ready()) and not aim.queued
			and not (aim.pending and not aim.pending.dead and context.environment.os.clock() - (aim.pending.t or 0) < 0.5) then
			local ok, sent = pcall(aim.fireFor, target, true, false)
			if ok and sent then motion.shots, motion.shotAt = (motion.shots or 0) + 1, context.environment.os.clock() end
		end
		return true
	end
	if type(globals.__CandlesShotMurder) == "function" then pcall(globals.__CandlesShotMurder) end
	return true
end

function FarmRuntime.resetMotion(motion)
	FarmMotion.restoreTouch(motion)
	motion.coin, motion.hold, motion.gunTarget = nil, nil, nil
	motion.info, motion.skip, motion.pending, motion.att, motion.tp = {}, {}, {}, {}, {}
	if motion.phase ~= "idle" then motion.phase = "go" end
end

function FarmRuntime.setEnabled(context, state, motion, enabled)
	state.enabled = enabled
	local globals = context.environment.getgenv()
	local antiCoin = globals.__CandlesAntiCoinInfo
	if enabled and globals.__CandlesAntiCoin and antiCoin and type(antiCoin.set) == "function" then
		state.restoreAntiCoin = true
		pcall(antiCoin.set, false)
	end
	if not enabled and state.restoreAntiCoin then
		state.restoreAntiCoin = false
		if antiCoin and type(antiCoin.set) == "function" then pcall(antiCoin.set, true) end
	end
	if enabled then state.firstJump = true; return end
	state.active = false
	FarmMotion.reset(context, motion, context.player.Character)
end

function FarmRuntime.installRejoin(context, api)
	local environment, globals = context.environment, context.environment.getgenv()
	local state = {busy = false, tries = 0}
	globals.__CandlesRejoin = state
	state.key = function()
		local key = rawget(globals, "script_key")
		if type(key) ~= "string" or key == "" then key = rawget(environment._G or {}, "script_key") end
		if type(key) == "string" and key ~= "" then return key end
		return nil
	end
	state.queue = function()
		local queue = environment.syn and environment.syn.queue_on_teleport or environment.queue_on_teleport
			or environment.queueonteleport or environment.fluxus and environment.fluxus.queue_on_teleport
		if type(queue) ~= "function" then return false end
		local key = state.key()
		local prefix = key and string.format("script_key = %q\npcall(function() getgenv().script_key = %q end)\n", key, key) or ""
		local source = prefix .. 'if not game:IsLoaded() then game.Loaded:Wait() end\ntask.wait(1)\nif getgenv().CandlesHubState then return end\nloadstring(game:HttpGet("offline://raw.githubusercontent.com/CandlesZax/Loader/refs/heads/main/.lua"))()'
		return pcall(queue, source)
	end
	state.onKick = function(message)
		pcall(function()
			local webhook = rawget(globals, "__CandlesFarmWebhook")
			if type(webhook) == "table" and type(webhook.onKick) == "function" then environment.task.spawn(webhook.onKick, message) end
		end)
		if state.busy or context.configuration.farm.rejoin == false or not api.getEnabled() then return end
		local text = tostring(message or ""):lower()
		for _, blocked in {"same account", "another device", "different device", "banned", "anti stealer"} do
			if text:find(blocked, 1, true) then return end
		end
		state.busy, state.msg, state.queued = true, tostring(message or ""), state.queue()
		environment.task.spawn(function()
			while api.getEnabled() and context.configuration.farm.rejoin ~= false do
				state.tries += 1
				pcall(function()
					if state.tries <= 2 then
						context.teleport:TeleportToPlaceInstance(environment.game.PlaceId, environment.game.JobId, context.player)
						return
					end
					context.teleport:Teleport(environment.game.PlaceId, context.player)
				end)
				local waitTime = state.tries <= 6 and 10 or (state.tries <= 12 and 30 or 60)
				environment.task.wait(waitTime)
			end
			state.busy = false
		end)
	end
	if context.guiService.ErrorMessageChanged then
		context.connect(context.guiService.ErrorMessageChanged, function(message)
			if type(message) == "string" and message ~= "" then state.onKick(message) end
		end)
	end
	environment.task.spawn(function()
		local overlay
		pcall(function() overlay = context.coreGui:WaitForChild("RobloxPromptGui", 20):WaitForChild("promptOverlay", 20) end)
		if not overlay or not context.isAlive() then return end
		context.connect(overlay.ChildAdded, function(prompt)
			if prompt.Name ~= "ErrorPrompt" then return end
			environment.task.wait(0.5)
			local message = ""
			pcall(function() message = context.guiService:GetErrorMessage() end)
			if message == "" then
				pcall(function()
					for _, label in prompt:GetDescendants() do
						if label:IsA("TextLabel") and #label.Text > #message then message = label.Text end
					end
				end)
			end
			state.onKick(message ~= "" and message or "disconnected")
		end)
	end)
	return state
end

function FarmRuntime.tick(context, state, motion, runtime, delta)
	local environment, globals = context.environment, context.environment.getgenv()
	local now, tickTime = environment.os.clock(), environment.tick()
	local character = context.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local alive = humanoid and humanoid.Health > 0
	if now - runtime.roundAt >= 0.5 then
		runtime.roundAt = now
		for _, container in FarmState.containers(context, state, now) do
			if not container.Parent or #container:GetChildren() == 0 then continue end
			if state.coinsStarted == 0 then state.coinsStarted = tickTime end
			if not state.round then state.round, state.firstJump = true, true end
			break
		end
		local ok, roles = pcall(context.roles)
		state.active = state.enabled and alive and ok and FarmState.canFarm(context, state, roles) or false
	end
	if state.enabled and state.round and alive and not state.active and motion.phase ~= "idle" then
		motion.cfLost = motion.cfLost or now
		if now - motion.cfLost < 1.5 then
			if root and humanoid then
				local velocity = FarmMotion.ensureMover(context, root, humanoid, false)
				velocity.Velocity = environment.Vector3.zero
			end
			return
		end
	end
	if not state.enabled or not state.round or not alive or state.active then motion.cfLost = nil end
	if not state.enabled or not state.round or not state.active or not alive or not root or state.flinging then
		if motion.phase ~= "idle" then FarmMotion.reset(context, motion, character) end
		return
	end
	if globals.__CandlesManualFling or globals.__CandlesTouchFlinging then
		if motion.phase ~= "idle" then FarmMotion.reset(context, motion, character) end
		return
	end
	FarmMotion.updatePending(context, state, motion, now)
	local ok, roles = pcall(context.roles)
	local murderer
	if ok and type(roles) == "table" then
		local _, target = AimTarget.murderer(context, roles)
		local targetRoot = target and target:FindFirstChild("HumanoidRootPart")
		murderer = targetRoot and targetRoot.Position
	end
	local full = FarmState.isFull(context, state, tickTime)
	local duel = FarmRuntime.zombie(context)
	local hasGun = SheriffRuntime.gun(context) ~= nil
	local zombieTarget = hasGun and not motion.gunTarget and FarmRuntime.zombieTarget(context, motion, root, duel) or nil
	motion.zTarget = zombieTarget
	local handled = false
	if duel and duel.mine == "hunt" then
		handled = true
		if not full then motion.zkN, motion.zkT = nil, nil end
		if full then
			local keepKilling = false
			local killPass = rawget(globals, "__CandlesKillPass")
			if context.configuration.farm.zKill ~= false and type(killPass) == "function" and killPass() then
				local count = 0
				for _, plr in context.players:GetPlayers() do if duel.isFoe(plr) and duel.alive(plr) then count += 1 end end
				if count ~= motion.zkN then motion.zkN, motion.zkT = count, now end
				keepKilling = now - (motion.zkT or 0) <= 10
			end
			if not keepKilling and context.configuration.farm.zFling ~= false then FarmRuntime.zombieFling(context, state, motion, duel, root, now) end
		end
	end
	if duel and duel.mine == "prey" and not (state.respawnOnFull and full) then
		handled = true
		if zombieTarget and zombieTarget.Parent and hasGun and now - (motion.shootT or 0) >= 0.15 then
			motion.shootT = now
			pcall(FarmRuntime.shoot, context, motion, zombieTarget)
		end
	end
	if full and not handled then
		local role = ok and type(roles) == "table" and roles[context.player.Name]
		local isMurderer = role and role.Role and tostring(role.Role):lower():find("murder") ~= nil
		if isMurderer and state.killAura then
			pcall(FarmRuntime.killAll, context)
			handled = true
		end
		if not handled and state.shootOnFull and SheriffRuntime.gun(context) and murderer then
			local _, target = AimTarget.murderer(context, roles)
			if target and now - (motion.shootT or 0) >= 0.2 then motion.shootT = now; pcall(FarmRuntime.shoot, context, motion, target) end
			handled = target ~= nil
		end
		if not handled and state.respawnOnFull and not state.forcedFull and not state.respawnPending and tickTime - (state.lastRespawn or 0) > 3 then
			state.respawnPending = true
			environment.task.delay(0.4, function()
				state.respawnPending = false
				if not FarmState.isFull(context, state, environment.tick()) or state.forcedFull then return end
				local current = context.player.Character
				local currentHumanoid = current and current:FindFirstChildOfClass("Humanoid")
				if not currentHumanoid or currentHumanoid.Health <= 0 then return end
				state.active, currentHumanoid.Health, state.lastRespawn, state.forcedFull = false, 0, environment.tick(), true
				table.clear(state.full)
			end)
		end
	end
	if now - runtime.gunAt >= 0.15 then
		runtime.gunAt = now
		local drop = state.pickGun and context.drops.findDrop() or nil
		local role = ok and type(roles) == "table" and roles[context.player.Name]
		if not drop or SheriffRuntime.gun(context) or not role or tostring(role.Role) ~= "Innocent" or role.Dead == true or role.Killed == true then
			motion.gunTarget, motion.gunSince = nil, nil
		end
		if drop and not SheriffRuntime.gun(context) and role and tostring(role.Role) == "Innocent" and role.Dead ~= true and role.Killed ~= true then
			if motion.gunSeen ~= drop then motion.gunSeen, motion.gunSince = drop, now end
			FarmMotion.touch(context, character, drop)
			if now - motion.gunSince > 0.8 and motion.gunTarget ~= drop then
				motion.gunTarget, motion.info[drop], motion.phase, motion.goT = drop, nil, "go", now
			end
		end
	end
	local gun = motion.gunTarget
	if gun and (not gun.Parent or not state.pickGun) then motion.gunTarget, gun = nil, nil end
	local method = context.configuration.farm.method
	if method ~= "Teleport" and method ~= "Fast" then method = "Under Map" end
	local aim = zombieTarget and rawget(globals, "__CandlesAimX")
	local zombieReady = zombieTarget and type(aim) == "table" and aim.alive and type(aim.ready) == "function" and aim.ready() and now >= (motion.zSkip or 0)
	if zombieReady then
		motion.zSince = motion.zSince or now
		if now - motion.zSince > 3 then motion.zSkip, motion.zSince, zombieReady = now + 2, nil, false end
	end
	if not zombieReady and motion.zSince then
		motion.zSince = nil
		if motion.phase == "zshoot" then motion.phase, motion.goT = "go", now end
	end
	local zombieShooting = zombieReady and method == "Under Map"
	local shooting = full and not gun and state.shootOnFull and hasGun and murderer ~= nil
	local velocity, gyro = FarmMotion.ensureMover(context, root, humanoid, shooting)
	if zombieShooting and gyro then pcall(function() gyro:Destroy() end); gyro = nil end
	if method ~= motion.lastMethod then
		motion.lastMethod, motion.coin, motion.hold, motion.dwellFrom = method, nil, nil, nil
		FarmMotion.restoreTouch(motion)
		motion.tp = {}
	end
	if method == "Teleport" and shooting then
		if (root.Position - murderer).Magnitude > 120 then
			local near = murderer + environment.Vector3.new(14, 0, 0)
			local floor = FarmMotion.floor(context, state, motion, near, 6, 40, now)
			if floor then
				root.CFrame = environment.CFrame.new(environment.Vector3.new(near.X, floor - 3.8, near.Z))
				root.AssemblyLinearVelocity, motion.spot = environment.Vector3.zero, nil
			end
		end
		motion.phase, motion.coin, motion.tp.coin = "full", nil, nil
		FarmMotion.move(context, root, velocity, gyro, FarmMotion.shootSpot(context, state, motion, root, now), delta,
			math.clamp(tonumber(context.configuration.farm.speed) or 21, 8, 22))
		return
	end
	if full and not gun and method ~= "Teleport" then
		motion.phase, motion.coin = "full", nil
		if shooting or zombieTarget then
			FarmMotion.move(context, root, velocity, gyro, FarmMotion.shootSpot(context, state, motion, root, now), delta,
				math.clamp(tonumber(context.configuration.farm.speed) or 21, 8, 22))
			return
		end
		if not motion.hold or (motion.hold - root.Position).Magnitude > 60 then motion.hold = FarmMotion.hideAt(context, state, motion, root, now) end
		FarmMotion.move(context, root, velocity, gyro, motion.hold, delta, math.clamp(tonumber(context.configuration.farm.speed) or 21, 8, 22))
		return
	end
	if zombieShooting then
		motion.phase = "zshoot"
		FarmMotion.move(context, root, velocity, gyro, FarmMotion.shootSpot(context, state, motion, root, now), delta,
			math.clamp(tonumber(context.configuration.farm.speed) or 21, 8, 22))
		return
	end
	motion.hold, motion.spot = nil, nil
	local options = {time = now, tickTime = tickTime, root = root, velocity = velocity, gyro = gyro, character = character,
		delta = delta, gun = gun, murderer = murderer, full = full, hasGun = SheriffRuntime.gun(context) ~= nil}
	if method == "Teleport" then state.firstJump = false; FarmMotion.teleport(context, state, motion, options); return end
	if method == "Fast" then FarmMotion.fast(context, state, motion, options); return end
	FarmMotion.underMap(context, state, motion, options)
end

function FarmRuntime.install(context)
	local environment, globals = context.environment, context.environment.getgenv()
	globals.Candles_FARM__VERSION = (globals.Candles_FARM__VERSION or 0) + 1
	local generation = globals.Candles_FARM__VERSION
	globals.Candles_FARM__HEARTBEAT = true
	local state, motion = FarmState.create(context), FarmMotion.create()
	motion.ctRestore = function() FarmMotion.restoreTouch(motion) end
	globals.__CandlesFarmUF = motion
	local api = {}
	api.setEnabled = function(value) FarmRuntime.setEnabled(context, state, motion, value) end
	api.getEnabled = function() return state.enabled end
	local setters = {Respawn = "respawnOnFull", AntiFling = "antiFling", Avoid = "avoidMurder", AutoFling = "autoFling",
		KillAura = "killAura", PickGun = "pickGun", ShootFull = "shootOnFull"}
	for name, key in setters do
		api["set" .. name] = function(value) state[key] = value; FarmState.save(context, state) end
		api["get" .. name] = function() return state[key] end
	end
	api.getSession = function() return state.session end
	api.getTotal = function() return state.total end
	api.getRate = function() return state.rate end
	api.getStatus = function()
		if not state.round then return "waiting" end
		if not state.active then return "spectating" end
		return FarmState.isFull(context, state, environment.tick()) and "full" or "farming"
	end
	globals.__CandlesFarmAPI = api
	FarmRuntime.installRejoin(context, api)
	local function active() return globals.Candles_FARM__HEARTBEAT and globals.Candles_FARM__VERSION == generation and context.isAlive() end
	local mapFarm = FarmRuntime.MapFarm.install(context, active)
	local runtime = {roundAt = 0, gunAt = 0}
	context.connect(context.runService.Heartbeat, function(delta)
		if not active() then return end
		local ok, message = pcall(FarmRuntime.tick, context, state, motion, runtime, delta)
		if not ok then motion.err = tostring(message); FarmMotion.reset(context, motion, context.player.Character) end
	end)
	context.connect(context.runService.Stepped, function()
		if not active() or motion.phase == "idle" then return end
		local character = context.player.Character
		if not character then return end
		local parts
		if type(globals.__CandlesNoclipParts) == "function" then
			local ok, result = pcall(globals.__CandlesNoclipParts, character)
			if ok and type(result) == "table" then parts = result end
		end
		if not parts then
			parts = {}
			for _, part in character:GetDescendants() do if part:IsA("BasePart") then table.insert(parts, part) end end
		end
		for _, part in parts do if part.Parent and part.CanCollide then part.CanCollide = false end end
	end)
	environment.task.spawn(function()
		local remotes = context.storage:WaitForChild("Remotes", 20)
		local gameplay = remotes and remotes:WaitForChild("Gameplay", 20)
		if not gameplay or not active() then return end
		local function listen(name, callback)
			local remote = gameplay:FindFirstChild(name)
			if remote then context.connect(remote.OnClientEvent, callback) end
		end
		listen("RoundStart", function()
			FarmState.roundStart(state, environment.tick(), false)
			state.firstJump = true
			FarmRuntime.resetMotion(motion)
		end)
		listen("CoinsStarted", function()
			FarmState.roundStart(state, environment.tick(), true)
			state.firstJump = true
			FarmRuntime.resetMotion(motion)
		end)
		listen("RoundEndFade", function() FarmState.roundEnd(state) end)
		listen("CoinCollected", function(kind, count, maximum)
			if state.enabled then pcall(mapFarm.hop) end
			motion.evAt = environment.os.clock()
			local character = context.player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			motion.evPos = motion.tp.touchC and motion.tp.touchC.Parent and motion.evAt - (motion.tp.touchT or 0) < 1.5
				and motion.tp.touchC.Position or root and root.Position or nil
			FarmState.coinCollected(state, environment.tick(), kind, count, maximum)
		end)
	end)
	environment.task.spawn(function()
		local history, elapsed, last = {}, 0, environment.tick()
		while active() do
			local now = environment.tick()
			if state.enabled then
				elapsed += math.min(now - last, 10)
				table.insert(history, {elapsed, state.session})
				while #history > 2 and elapsed - history[1][1] > 3600 do table.remove(history, 1) end
				local interval = history[#history][1] - history[1][1]
				if interval >= 30 then state.rate = math.max(0, math.floor((history[#history][2] - history[1][2]) / interval * 60 + 0.5)) end
			end
			environment.task.wait(2)
			last = now
		end
	end)
	environment.task.spawn(function()
		while active() do
			environment.task.wait(5)
			if state.dirty then state.dirty = false; FarmState.save(context, state) end
		end
	end)
	local function stop()
		FarmRuntime.setEnabled(context, state, motion, false)
		if globals.Candles_FARM__VERSION == generation then globals.Candles_FARM__HEARTBEAT = false end
	end
	return state, motion, api, stop
end

FarmRuntime.Webhook = {}
FarmRuntime.Webhook.icons = {coin = "offline://Candleshub.gg/assets/wh/coin.png", candy = "offline://Candleshub.gg/assets/wh/candy.png",
	 = "offline://Candleshub.gg/assets/wh/.png"}
FarmRuntime.Webhook.prestiges = {[0] = "", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}
FarmRuntime.Webhook.statuses = {waiting = "Waiting", farming = "Farming", spectating = "Spectating", full = "Full bag"}

function FarmRuntime.Webhook.valid(url)
	return type(url) == "string" and (url:match("^offline://[%w%.]*discord%.com/api/webhooks/%d+/[%w%-_]+") ~= nil
		or url:match("^offline://[%w%.]*discordapp%.com/api/webhooks/%d+/[%w%-_]+") ~= nil)
end

function FarmRuntime.Webhook.number(value)
	local number = math.floor(tonumber(value) or 0)
	local text = tostring(math.abs(number)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if text:sub(1, 1) == "," then text = text:sub(2) end
	return (number < 0 and "-" or "") .. text
end

function FarmRuntime.Webhook.duration(value)
	local seconds = math.max(0, math.floor(value))
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if hours > 0 then return string.format("%dh %02dm", hours, minutes) end
	return string.format("%dm %02ds", minutes, seconds % 60)
end

function FarmRuntime.Webhook.load(context)
	local environment = context.environment
	local settings = {url = "", on = false, every = 10, kick = true}
	pcall(function()
		if not environment.isfile or not environment.isfile("CandlesHub/_webhook.json") then return end
		local data = context.http:JSONDecode(environment.readfile("CandlesHub/_webhook.json"))
		if type(data) ~= "table" then return end
		if type(data.url) == "string" then settings.url = data.url end
		settings.on = data.on == true
		settings.every = math.clamp(tonumber(data.every) or 10, 1, 60)
		settings.kick = data.kick ~= false
	end)
	return settings
end

function FarmRuntime.Webhook.save(state)
	local environment = state.context.environment
	pcall(function()
		if environment.isfolder and environment.makefolder and not environment.isfolder("CandlesHub") then environment.makefolder("CandlesHub") end
		environment.writefile("CandlesHub/_webhook.json", state.context.http:JSONEncode(state.cfg))
	end)
end

function FarmRuntime.Webhook.getIcons(state)
	if state.icons then return state.icons end
	local context, environment = state.context, state.context.environment
	state.icons = FarmRuntime.Webhook.icons
	pcall(function()
		local response = context.http:JSONDecode(environment.game:HttpGet("offline://thumbnails.roblox.com/v1/assets?assetIds=3150319038,121588790682191&returnPolicy=PlaceHolder&size=250x250&format=Png&isCircular=false"))
		local icons = table.clone(FarmRuntime.Webhook.icons)
		for _, item in response.data or {} do
			if item.state ~= "Completed" or type(item.imageUrl) ~= "string" then continue end
			if item.targetId == 3150319038 then icons.coin = item.imageUrl end
			if item.targetId == 121588790682191 then icons.candy = item.imageUrl end
		end
		response = context.http:JSONDecode(environment.game:HttpGet("offline://thumbnails.roblox.com/v1/places/gameicons?placeIds=142823291&returnPolicy=PlaceHolder&size=256x256&format=Png&isCircular=false"))
		local item = response.data and response.data[1]
		if item and item.state == "Completed" and type(item.imageUrl) == "string" then icons. = item.imageUrl end
		state.icons = icons
	end)
	return state.icons
end

function FarmRuntime.Webhook.profile(state)
	local context, environment = state.context, state.context.environment
	local result = {}
	pcall(function()
		local modules = context.storage:FindFirstChild("Modules")
		local profile = environment.require(modules:FindFirstChild("ProfileData"))
		local levels = environment.require(modules:FindFirstChild("LevelModule"))
		local materials = profile.Materials and profile.Materials.Owned or {}
		result.coins = tonumber(materials.Coins)
		local latest, candy
		for name, value in materials do
			local year = type(name) == "string" and tonumber(name:match("^Candies(%d+)$"))
			if year and tonumber(value) and (not latest or year > latest) then latest, candy = year, name end
		end
		if candy then result.candies = tonumber(materials[candy]) end
		result.level = tonumber(levels.GetLevel(profile.NewXP))
		result.prestige = tonumber(profile.Prestige) or 0
	end)
	return result
end

function FarmRuntime.Webhook.embed(state, kind, reason)
	local context, environment = state.context, state.context.environment
	local api = environment.getgenv().__CandlesFarmAPI
	local icons = FarmRuntime.Webhook.getIcons(state)
	local session = api and api.getSession and api.getSession() or 0
	local rate = api and api.getRate and api.getRate() or 0
	local total = api and api.getTotal and api.getTotal() or 0
	local status = api and api.getStatus and api.getStatus() or "waiting"
	local profile = FarmRuntime.Webhook.profile(state)
	local number = FarmRuntime.Webhook.number
	local fields = {
		{name = "🎒 Session", value = "**+" .. number(session) .. "**", inline = true},
		{name = "📈 Per hour", value = "~" .. number(rate * 60), inline = true},
		{name = "🆕 Since last report", value = "+" .. number(math.max(session - (state.lastSess or 0), 0)), inline = true},
	}
	if profile.candies ~= nil then table.insert(fields, {name = "🍬 Candies", value = number(profile.candies), inline = true}) end
	if profile.coins then table.insert(fields, {name = "🪙 Coins", value = number(profile.coins), inline = true}) end
	table.insert(fields, {name = "🏆 All-time farmed", value = number(total), inline = true})
	if profile.level then
		local prestige = FarmRuntime.Webhook.prestiges[profile.prestige or 0] or tostring(profile.prestige)
		table.insert(fields, {name = "⭐ Level", value = tostring(profile.level) .. (prestige ~= "" and " · " .. prestige or ""), inline = true})
	end
	table.insert(fields, {name = "📍 Status", value = FarmRuntime.Webhook.statuses[status] or tostring(status), inline = true})
	table.insert(fields, {name = "⏱ Runtime", value = FarmRuntime.Webhook.duration(environment.os.clock() - state.startAt), inline = true})

	local title = kind == "test" and "Webhook Connected" or "Auto Farm Report"
	local color = profile.candies ~= nil and 16753920 or 16104778
	local description = string.format("**Player** `%s`\n**Server** `%s`", context.player.Name, tostring(environment.game.JobId):sub(1, 8))
	if kind == "kick" then
		title, color = "Disconnected", 15158332
		description ..= "\n**Reason** " .. tostring(reason or "Connection lost"):sub(1, 300)
	end
	return {author = {name = "Murder Mystery 2 | Candles Hub", icon_url = icons.}, title = title, description = description, color = color,
		thumbnail = {url = profile.candies ~= nil and icons.candy or icons.coin}, fields = fields,
		footer = {text = "Candleshub.gg", icon_url = icons.coin}, timestamp = environment.DateTime.now():ToIsoDate()}
end

function FarmRuntime.Webhook.post(state, payload)
	local environment = state.context.environment
	local request = environment.syn and environment.syn.request or environment.http_request or environment.request or environment.http and environment.http.request
	if type(request) ~= "function" then return false, "no http" end
	local body = state.context.http:JSONEncode(payload)
	local ok, response = pcall(request, {Url = state.cfg.url, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = body})
	if not ok then return false, tostring(response) end
	local status = type(response) == "table" and tonumber(response.StatusCode or response.status) or 0
	return status >= 200 and status < 300, status
end

function FarmRuntime.Webhook.send(state, kind, reason)
	if not FarmRuntime.Webhook.valid(state.cfg.url) then return false, "url" end
	local embed = FarmRuntime.Webhook.embed(state, kind, reason)
	local success, code = FarmRuntime.Webhook.post(state, {username = "Candles Hub", avatar_url = (state.icons or FarmRuntime.Webhook.icons)., embeds = {embed}})
	if success then
		state.sent += 1
		if kind ~= "kick" then
			local api = state.context.environment.getgenv().__CandlesFarmAPI
			state.lastSess = api and api.getSession and api.getSession() or state.lastSess
		end
	end
	state.lastCode = code
	return success, code
end

function FarmRuntime.Webhook.onKick(state, reason)
	if not state.cfg.kick or not FarmRuntime.Webhook.valid(state.cfg.url) then return end
	local now = state.context.environment.os.clock()
	if now - state.kickAt < 60 then return end
	state.kickAt = now
	FarmRuntime.Webhook.send(state, "kick", reason)
end

function FarmRuntime.Webhook.step(state)
	if not state.cfg.on or not FarmRuntime.Webhook.valid(state.cfg.url) then return end
	local environment = state.context.environment
	local api = environment.getgenv().__CandlesFarmAPI
	local now = environment.os.clock()
	if not (api and api.getEnabled and api.getEnabled()) then state.lastSent = now; return end
	if now - state.lastSent < state.cfg.every * 60 then return end
	state.lastSent = now
	FarmRuntime.Webhook.send(state, "report")
end

function FarmRuntime.Webhook.controls(state, requestedSection)
	local context, settings = state.context, state.cfg
	local section, translation, environment = requestedSection or context.section, context.translation, context.environment
	section:Sub("Webhook")
	section:Header("Webhook")
	pcall(function()
		local native = section:LastSection()
		if not native or not native.Input then return end
		native:Input({Text = translation.tr("Webhook URL"), Placeholder = "offline://discord.com/api/webhooks/...", Default = settings.url, Live = true, Callback = function(value)
			settings.url = tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
			FarmRuntime.Webhook.save(state)
		end})
	end)
	section:Toggle({Text = "Send Farm Stats", Default = settings.on, NoSave = true, Callback = function(value)
		settings.on = value == true
		if settings.on then state.lastSent = environment.os.clock() end
		FarmRuntime.Webhook.save(state)
	end})
	section:Slider({Text = "Every", Min = 1, Max = 60, Default = settings.every, Decimals = 0, Suffix = " min", NoSave = true, Callback = function(value)
		settings.every = math.clamp(tonumber(value) or 10, 1, 60)
		FarmRuntime.Webhook.save(state)
	end})
	section:Toggle({Text = "Disconnect Alert", Default = settings.kick, NoSave = true, Callback = function(value)
		settings.kick = value == true
		FarmRuntime.Webhook.save(state)
	end})
	section:Button({Text = "Send Test", Callback = function()
		environment.task.spawn(function()
			if not FarmRuntime.Webhook.valid(settings.url) then
				pcall(function() context.window:Notify({Title = translation.tr("Invalid webhook URL"), Kind = "error", Duration = 3}) end)
				return
			end
			local ok, code = FarmRuntime.Webhook.send(state, "test")
			pcall(function() context.window:Notify({Title = translation.tr(ok and "Sent" or "Send failed"), Text = ok and "" or tostring(code),
				Kind = ok and "success" or "error", Duration = 3}) end)
		end)
	end})
end

function FarmRuntime.Webhook.install(context)
	local environment = context.environment
	local now = environment.os.clock()
	local state = {context = context, cfg = FarmRuntime.Webhook.load(context), lastSent = now, lastSess = 0, startAt = now, sent = 0, kickAt = 0}
	state.send = function(kind, reason) return FarmRuntime.Webhook.send(state, kind, reason) end
	state.onKick = function(reason) FarmRuntime.Webhook.onKick(state, reason) end
	environment.getgenv().__CandlesFarmWebhook = state
	environment.getgenv().__CandlesFarmWebhookUI = function(section) FarmRuntime.Webhook.controls(state, section) end
	environment.task.spawn(function() FarmRuntime.Webhook.getIcons(state) end)
	environment.task.spawn(function()
		while not state.closed and context.isAlive() do
			environment.task.wait(5)
			pcall(FarmRuntime.Webhook.step, state)
		end
	end)
	FarmRuntime.Webhook.controls(state)
	return state, function() state.closed = true end
end

function FarmRuntime.controls(context, api)
	local section, settings, environment = context.section, context.configuration.farm, context.environment
	section:Sub("Farm")
	section:Header("Stats")
	local grid = section:Grid({Columns = 2, Height = 66, MinWidth = 150})
	local cards = {}
	for _, options in {{"Session", "Accent", "timer"}, {"Coins / day", "Warning", "coins"},
		{"Total", "Info", "wallet"}, {"Status", "Success", "activity"}} do
		pcall(function() cards[options[1]] = grid:Card({Name = options[1], Value = "-", Tone = options[2], Icon = options[3]}) end)
	end
	section:Header("Farm")
	section:Dropdown({Text = "Farm Method", Options = {{code = "Under Map", label = "Under Map"},
		{code = "Teleport", label = "Teleport"}, {code = "Fast", label = "Fast"}}, Default = settings.method or "Under Map",
		Callback = function(value) if value == "Under Map" or value == "Teleport" or value == "Fast" then settings.method = value end end})
	for _, option in {{"Farm Speed", "speed", 8, 22, 21}, {"Teleport Speed", "tpSpeed", 10, 26, 25}, {"Fast Speed", "fastSpeed", 8, 24, 24}} do
		section:Slider({Text = option[1], Min = option[3], Max = option[4], Decimals = 0,
			Default = math.clamp(tonumber(settings[option[2]]) or option[5], option[3], option[4]),
			Callback = function(value) settings[option[2]] = value end})
	end
	section:Toggle({Text = "Auto Farm", Default = false, Callback = api.setEnabled})
	section:Toggle({Text = "Auto Rejoin on Kick", Default = settings.rejoin ~= false, Callback = function(value) settings.rejoin = not not value end})
	for _, option in {{"Pick Up Gun", "PickGun", true}, {"Shoot Murderer on full bag", "ShootFull", true},
		{"Auto-Respawn on full bag", "Respawn", false}, {"Avoid Murderer", "Avoid", false},
		{"Kill all on full bag (murder role)", "KillAura", false}} do
		section:Toggle({Text = option[1], Default = option[3], Callback = api["set" .. option[2]]})
	end
	for _, option in {{"Zombies: shoot as Survivor", "zShoot"}, {"Zombies: Kill All as Zombie", "zKill"},
		{"Zombies: fling gun holders after reset", "zFling"}} do
		section:Toggle({Text = option[1], Default = settings[option[2]] ~= false, Callback = function(value) settings[option[2]] = not not value end})
	end
	local function format(value)
		value = math.floor(value)
		if value >= 1000000 then return string.format("%.1fm", value / 1000000) end
		if value >= 1000 then return string.format("%.1fk", value / 1000) end
		return tostring(value)
	end
	environment.task.spawn(function()
		local labels = {waiting = "Waiting", farming = "Farming", spectating = "Spectating", full = "Full bag"}
		while context.isAlive() do
			environment.task.wait(0.4)
			pcall(function()
				local values = {Session = format(api.getSession()), ["Coins / day"] = format(api.getRate() * 1440),
					Total = format(api.getTotal()), Status = context.translation.tr(labels[api.getStatus()] or api.getStatus())}
				for name, card in cards do if card then card:Set(values[name]) end end
			end)
		end
	end)
end

local RoleFarm = {}

function RoleFarm.hold(context, state, value)
	value = not not value
	if value then state.acted = true end
	if state.holding == value then return end
	state.holding = value
	context.environment.getgenv().__CandlesRoleFarmHold = value or nil
end

function RoleFarm.mine(context)
	local ok, roles = pcall(context.roles)
	if not ok or type(roles) ~= "table" then return nil, {} end
	local role = roles[context.player.Name]
	if type(role) ~= "table" or not role.Role or role.Dead == true or role.Killed == true then return nil, roles end
	return tostring(role.Role), roles
end

function RoleFarm.who(context, roles, roleName)
	for name, role in roles do
		if type(role) ~= "table" or not role.Role or role.Dead == true or role.Killed == true
			or not tostring(role.Role):lower():find(roleName) then continue end
		local plr = context.players:FindFirstChild(name)
		local character = plr and plr ~= context.player and plr.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then return plr, character end
	end
	return nil, nil
end

function RoleFarm.lobby(context)
	local lobby = context.workspace:FindFirstChild("RegularLobby") or context.workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local spawns = lobby:FindFirstChild("Spawns")
	local spawn = spawns and spawns:FindFirstChildWhichIsA("BasePart") or lobby:FindFirstChildWhichIsA("SpawnLocation", true)
	return spawn and spawn.CFrame + context.environment.Vector3.new(0, 4, 0) or nil
end

function RoleFarm.toLobby(context, state)
	local character = context.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local destination = RoleFarm.lobby(context)
	if not root or not destination then return false end
	if (root.Position - destination.Position).Magnitude < 300 then return true end
	pcall(function()
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = context.environment.Vector3.zero, context.environment.Vector3.zero
		root.CFrame = destination
	end)
	state.lastTp = context.environment.os.clock()
	return true
end

function RoleFarm.gun(context)
	local character = context.player.Character
	local gun = character and character:FindFirstChild("Gun")
	if gun then return gun, true end
	local backpack = context.player:FindFirstChildOfClass("Backpack")
	return backpack and backpack:FindFirstChild("Gun"), false
end

function RoleFarm.shoot(context, state, roles)
	local _, target = RoleFarm.who(context, roles, "murder")
	if not target then return false end
	local gun, equipped = RoleFarm.gun(context)
	if not gun then return false end
	if not equipped then
		local character = context.player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then pcall(function() humanoid:EquipTool(gun) end) end
		return true
	end
	state.target = target.Name
	local globals = context.environment.getgenv()
	local aim = rawget(globals, "__CandlesAimX")
	if type(aim) == "table" and aim.alive and type(aim.fireFor) == "function" then
		pcall(aim.fireFor, target, false, false)
		return true
	end
	if type(globals.__CandlesShotMurder) == "function" then pcall(globals.__CandlesShotMurder) end
	return true
end

function RoleFarm.stabAll(context, roles)
	local environment, character = context.environment, context.player.Character
	local knife = character and character:FindFirstChild("Knife")
	if not knife then
		local backpack = context.player:FindFirstChildOfClass("Backpack")
		local stored = backpack and backpack:FindFirstChild("Knife")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if stored and stored:IsA("Tool") and humanoid then pcall(function() humanoid:EquipTool(stored) end) end
		knife = character and character:FindFirstChild("Knife")
	end
	if not knife or not environment.firetouchinterest then return 0 end
	local handle = knife:FindFirstChild("Handle") or knife:FindFirstChildWhichIsA("BasePart")
	if not handle then return 0 end
	local count = 0
	for _, plr in context.players:GetPlayers() do
		local role = plr ~= context.player and roles[plr.Name]
		if type(role) ~= "table" or role.Dead == true or role.Killed == true then continue end
		local target = plr.Character
		local humanoid = target and target:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then continue end
		count += 1
		for _, name in {"HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso", "Head"} do
			local part = target:FindFirstChild(name)
			if not part then continue end
			pcall(function()
				environment.firetouchinterest(handle, part, 0)
				environment.firetouchinterest(handle, part, 1)
				environment.firetouchinterest(part, handle, 0)
				environment.firetouchinterest(part, handle, 1)
			end)
		end
	end
	if count > 0 then pcall(function() knife:Activate() end) end
	return count
end

function RoleFarm.touch(context, drop)
	local character, environment = context.player.Character, context.environment
	if not character or not drop or not environment.firetouchinterest then return end
	for _, part in character:GetChildren() do
		if not part:IsA("BasePart") then continue end
		pcall(function() environment.firetouchinterest(part, drop, 0); environment.firetouchinterest(part, drop, 1) end)
	end
end

function RoleFarm.grab(context, state)
	local drop = context.drops.findDrop()
	if not drop then return false end
	local function alive()
		local character = context.player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return humanoid and humanoid.Health > 0
	end
	local started = context.environment.os.clock()
	while context.environment.os.clock() - started < 0.6 and drop.Parent and not RoleFarm.gun(context) and alive() do
		RoleFarm.touch(context, drop)
		context.runService.Heartbeat:Wait()
	end
	if RoleFarm.gun(context) then return true end
	if not drop.Parent then return false end
	local character = context.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	started = context.environment.os.clock()
	while context.environment.os.clock() - started < 1.2 and drop.Parent and not RoleFarm.gun(context) and alive() do
		pcall(function()
			root.AssemblyLinearVelocity = context.environment.Vector3.zero
			root.CFrame = context.environment.CFrame.new(drop.Position + context.environment.Vector3.new(0, 2.5, 0))
		end)
		RoleFarm.touch(context, drop)
		context.runService.Heartbeat:Wait()
	end
	local picked = RoleFarm.gun(context) ~= nil
	RoleFarm.toLobby(context, state)
	return picked
end

function RoleFarm.count(context, state, roles)
	for name, role in roles do
		if name == context.player.Name or type(role) ~= "table" then continue end
		if role.Dead ~= true and role.Killed ~= true then state.seen[name] = true; continue end
		if not state.seen[name] then continue end
		state.seen[name] = nil
		if state.state == "Killing" or state.state == "Shooting" and state.target == name then state.kills += 1 end
	end
end

function RoleFarm.expInnocent(context, state, roles)
	if RoleFarm.gun(context) then
		RoleFarm.toLobby(context, state)
		state.state = "Shooting"
		RoleFarm.shoot(context, state, roles)
		return
	end
	local _, sheriff = RoleFarm.who(context, roles, "sheriff")
	if not sheriff then _, sheriff = RoleFarm.who(context, roles, "hero") end
	local now = context.environment.os.clock()
	if sheriff and now >= state.flingWait and (state.flung[sheriff] or 0) < 4 then
		state.flung[sheriff] = (state.flung[sheriff] or 0) + 1
		state.state = "Flinging"
		local fling = rawget(context.environment.getgenv(), "__CandlesFlingDown")
		local ok, result = false, nil
		if type(fling) == "function" then ok, result = pcall(fling, sheriff, 0.8, {home = RoleFarm.lobby(context)}) end
		state.flingWait = context.environment.os.clock() + (ok and result == true and 2.5 or 0.5)
		RoleFarm.toLobby(context, state)
		return
	end
	if context.drops.findDrop() then state.state = "Picking Gun"; RoleFarm.grab(context, state); return end
	RoleFarm.toLobby(context, state)
	state.state = "Surviving"
end

function RoleFarm.step(context, state)
	local enabled = state.on
	if not (enabled.inno or enabled.sheriff or enabled.murder or enabled.exp) then
		state.state, state.role = "Off", nil
		RoleFarm.hold(context, state, false)
		return
	end
	local role, roles = RoleFarm.mine(context)
	state.role = role
	local character = context.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not role or not humanoid or humanoid.Health <= 0 then
		state.state = "Waiting"
		RoleFarm.hold(context, state, false)
		if not role then table.clear(state.seen) end
		return
	end
	RoleFarm.count(context, state, roles)
	local name = role:lower()
	if name:find("murder") and (enabled.murder or enabled.exp) then
		RoleFarm.hold(context, state, true)
		state.state = "Killing"
		RoleFarm.stabAll(context, roles)
		return
	end
	if name == "sheriff" and (enabled.sheriff or enabled.exp) or name == "hero" and enabled.exp then
		RoleFarm.hold(context, state, true)
		RoleFarm.toLobby(context, state)
		state.state = "Shooting"
		RoleFarm.shoot(context, state, roles)
		return
	end
	if name == "hero" and enabled.inno then
		RoleFarm.hold(context, state, true)
		RoleFarm.toLobby(context, state)
		state.state = "Surviving"
		return
	end
	if name ~= "hero" and not name:find("murder") and name ~= "sheriff" and enabled.exp then
		RoleFarm.hold(context, state, true)
		RoleFarm.expInnocent(context, state, roles)
		return
	end
	if name ~= "hero" and not name:find("murder") and name ~= "sheriff" and enabled.inno then
		RoleFarm.hold(context, state, true)
		RoleFarm.toLobby(context, state)
		state.state = "Surviving"
		return
	end
	RoleFarm.hold(context, state, false)
	state.state = "Waiting"
end

function RoleFarm.install(context)
	local environment, globals = context.environment, context.environment.getgenv()
	local state = {on = {inno = false, sheriff = false, murder = false, exp = false}, state = "Off", role = nil,
		log = {}, drops = {}, holding = false, acted = false, wins = 0, kills = 0, seen = {},
		flung = setmetatable({}, {__mode = "k"}), flingWait = 0, lastTp = 0, conns = {}}
	state.say = function(message)
		table.insert(state.log, string.format("%s %s", environment.os.date("%H:%M:%S"), tostring(message)))
		if #state.log > 40 then table.remove(state.log, 1) end
	end
	state.mine = function() return RoleFarm.mine(context) end
	state.hold = function(value) RoleFarm.hold(context, state, value) end
	state.step = function() return RoleFarm.step(context, state) end
	state.toLobby = function() return RoleFarm.toLobby(context, state) end
	state.gun = function() return RoleFarm.gun(context) end
	state.shoot = function(roles) return RoleFarm.shoot(context, state, roles) end
	state.stabAll = function(roles) return RoleFarm.stabAll(context, roles) end
	globals.__CandlesRoleFarm = state
	environment.task.spawn(function()
		while context.isAlive() do
			environment.task.wait(0.1)
			local ok, message = pcall(RoleFarm.step, context, state)
			if not ok then pcall(state.say, "ERR " .. tostring(message)); environment.task.wait(1) end
		end
		RoleFarm.hold(context, state, false)
	end)
	environment.task.spawn(function()
		local remotes = context.storage:WaitForChild("Remotes", 30)
		local gameplay = remotes and remotes:WaitForChild("Gameplay", 30)
		local victory = gameplay and gameplay:WaitForChild("VictoryScreen", 30)
		if not victory or not context.isAlive() then return end
		table.insert(state.conns, context.connect(victory.OnClientEvent, function(_, mode, winner)
			local sounds = rawget(globals, "__CandlesGameSounds")
			local winners = type(sounds) == "table" and sounds.WIN and sounds.WIN[tostring(mode)]
			if state.acted and winners and winners[tostring(winner)] == true then state.wins += 1 end
			pcall(state.say, "END " .. tostring(mode) .. " " .. tostring(winner))
			state.acted = false
		end))
	end)
	local function stop()
		state.on.inno, state.on.sheriff, state.on.murder, state.on.exp = false, false, false, false
		RoleFarm.hold(context, state, false)
		for _, connection in state.conns do pcall(function() connection:Disconnect() end) end
		globals.__CandlesRoleFarmUI = nil
	end
	return state, stop
end

function RoleFarm.controls(context, state)
	local section, environment = context.section, context.environment
	section:Sub("Role")
	section:Header("Stats")
	local grid, cards = section:Grid({Columns = 2, Height = 66, MinWidth = 150}), {}
	for _, options in {{"Role", "Accent", "user-round"}, {"Status", "Success", "activity"},
		{"Wins", "Warning", "trophy"}, {"Kills", "Info", "swords"}, {"Level", "Accent", "chart-no-axes-column"},
		{"Prestige", "Warning", "crown"}} do
		pcall(function() cards[options[1]] = grid:Card({Name = options[1], Value = "-", Tone = options[2], Icon = options[3]}) end)
	end
	section:Header("Role Farm")
	for _, option in {{"Innocent Win Farm", "inno"}, {"Sheriff Win Farm", "sheriff"},
		{"Murderer Kill Farm", "murder"}, {"EXP Farm", "exp"}} do
		section:Toggle({Text = option[1], Default = false, Callback = function(value) state.on[option[2]] = value end})
	end
	local prestige = {on = false, last = 0, done = 0}
	state.prestige = prestige
	section:Toggle({Text = "Auto Prestige", Default = false, Callback = function(value) prestige.on = not not value end})
	local numerals = {[0] = "0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}
	local function level()
		if prestige.pd == nil then
			prestige.pd = false
			pcall(function()
				local modules = context.storage:WaitForChild("Modules", 5)
				prestige.lm = environment.require(modules:WaitForChild("LevelModule", 5))
				prestige.pd = environment.require(modules:WaitForChild("ProfileData", 5))
			end)
		end
		if not prestige.pd or not prestige.lm then return nil, nil end
		local ok, value = pcall(prestige.lm.GetLevel, prestige.pd.NewXP)
		return ok and tonumber(value) or nil, tonumber(prestige.pd.Prestige) or 0
	end
	environment.task.spawn(function()
		while context.isAlive() do
			environment.task.wait(2)
			pcall(function()
				local current, rank = level()
				if not current then return end
				prestige.level, prestige.pres = current, rank
				if not prestige.on or current < 100 or rank >= 10 or environment.os.clock() - prestige.last <= 15 then return end
				local remotes = context.storage:FindFirstChild("Remotes")
				local inventory = remotes and remotes:FindFirstChild("Inventory")
				local remote = inventory and inventory:FindFirstChild("Prestige")
				if not remote or not remote:IsA("RemoteEvent") then return end
				prestige.last = environment.os.clock()
				remote:FireServer()
				prestige.done += 1
			end)
		end
	end)
	environment.task.spawn(function()
		while context.isAlive() do
			environment.task.wait(0.4)
			pcall(function()
				local values = {Role = state.role and context.translation.tr(state.role) or "-", Status = context.translation.tr(state.state),
					Wins = state.wins, Kills = state.kills, Level = prestige.level or "-",
					Prestige = prestige.pres and (numerals[prestige.pres] or tostring(prestige.pres)) or "-"}
				for name, card in cards do if card then card:Set(tostring(values[name])) end end
			end)
		end
	end)
end

local BoxFarm = {}
local BOX_CURRENCIES = {"HalloweenKey2026", "Key", "Candies2026", "Coins"}
local BOX_LABELS = {Candies2026 = "Candies", HalloweenKey2026 = "Halloween Key", Coins = "Coins", Key = "Key", Gems = "Gems"}

function BoxFarm.data(context, state)
	if not state.database then
		pcall(function()
			local database = context.storage:FindFirstChild("Database")
			state.database = context.environment.require(database:FindFirstChild("Sync"))
		end)
	end
	if not state.profile then
		pcall(function()
			local modules = context.storage:FindFirstChild("Modules")
			state.profile = context.environment.require(modules:FindFirstChild("ProfileData"))
		end)
	end
	return state.database, state.profile
end

function BoxFarm.catalog(context, state)
	local database = BoxFarm.data(context, state)
	local boxes = {}
	if not database then return boxes end
	for id, item in database.NewShop or {} do
		if type(item) ~= "table" or item.Type ~= "MysteryBox" or type(item.Price) ~= "table" or item.Price.Robux ~= nil or next(item.Price) == nil then continue end
		local description = database.MysteryBox and database.MysteryBox[id]
		table.insert(boxes, {id = id, name = tostring(description and (description.ItemName or description.Name) or id),
			price = item.Price, order = tonumber(item.LayoutOrder) or 999})
	end
	if #boxes == 0 then
		for id, item in database.Shop and database.Shop.Weapons or {} do
			local description = database.MysteryBox and database.MysteryBox[id]
			if not description or type(item) ~= "table" or type(item.Price) ~= "table" or item.Price.Robux ~= nil then continue end
			table.insert(boxes, {id = id, name = tostring(description.ItemName or description.Name or id), price = item.Price, order = 999})
		end
	end
	table.sort(boxes, function(first, second)
		if first.order ~= second.order then return first.order < second.order end
		return first.name < second.name
	end)
	return boxes
end

function BoxFarm.balance(context, state, currency)
	local _, profile = BoxFarm.data(context, state)
	if not profile then return 0 end
	local value
	pcall(function() value = profile[currency] end)
	if type(value) ~= "number" then pcall(function() value = profile.Materials.Owned[currency] end) end
	if type(value) ~= "number" then pcall(function() value = profile.Weapons.Owned[currency] end) end
	return tonumber(value) or 0
end

function BoxFarm.currency(context, state, box)
	if not box then return nil end
	local selected = context.configuration.boxes.cur
	if selected ~= "Auto" then
		local price = box.price[selected]
		if price and BoxFarm.balance(context, state, selected) >= price then return selected, price end
		return nil, price, selected
	end
	local first
	for _, currency in BOX_CURRENCIES do
		local price = box.price[currency]
		if not price then continue end
		first = first or currency
		if BoxFarm.balance(context, state, currency) >= price then return currency, price end
	end
	return nil, nil, first
end

function BoxFarm.find(context, state, id)
	for _, box in BoxFarm.catalog(context, state) do if box.id == id then return box end end
	return nil
end

function BoxFarm.open(context, state)
	local settings = context.configuration.boxes
	local box = BoxFarm.find(context, state, settings.id)
	if not box then state.state = "Off"; return false end
	local currency = BoxFarm.currency(context, state, box)
	if not currency then state.state = "Not enough"; return false end
	state.state = "Opening"
	local remotes = context.storage:FindFirstChild("Remotes")
	local shop = remotes and remotes:FindFirstChild("Shop")
	local open = shop and shop:FindFirstChild("OpenCrate")
	if not open then state.state = "Off"; return false end
	local ok, reward = pcall(function() return open:InvokeServer(box.id, "MysteryBox", currency) end)
	if not ok or not reward then state.state = "Not enough"; return false end
	state.opened, state.last = state.opened + 1, reward
	local database = BoxFarm.data(context, state)
	local weapon = database and database.Weapons and database.Weapons[reward]
	state.lastName, state.lastRarity = tostring(weapon and (weapon.ItemName or weapon.Name) or reward), weapon and weapon.Rarity or nil
	if settings.anim then
		pcall(function()
			local controller = shop:FindFirstChild("BoxController")
			if controller then controller:Fire({{MysteryBoxId = box.id, RewardedItemId = reward}}) end
		end)
	end
	local rare = {Legendary = true, Godly = true, Ancient = true, Unique = true, Vintage = true, Chroma = true}
	if state.lastRarity and rare[tostring(state.lastRarity)] then
		pcall(function()
			local nova = context.environment.getgenv().__CandlesNova
			if nova and nova.Notify then nova:Notify({Title = tostring(state.lastRarity) .. ": " .. state.lastName, Kind = "success"}) end
		end)
	end
	return true
end

function BoxFarm.install(context)
	local settings, environment = context.configuration, context.environment
	settings.boxes = type(settings.boxes) == "table" and settings.boxes or {}
	if type(settings.boxes.id) ~= "string" then settings.boxes.id = "Halloween2026Box" end
	if type(settings.boxes.cur) ~= "string" then settings.boxes.cur = "Auto" end
	if tonumber(settings.boxes.delay) == nil then settings.boxes.delay = 1 end
	local state = {on = false, opened = 0, state = "Off", busy = false}
	state.openOnce = function() return BoxFarm.open(context, state) end
	environment.getgenv().__CandlesBoxes = state
	environment.task.spawn(function()
		while context.isAlive() do
			if state.on and not state.busy then
				state.busy = true
				local ok, opened = pcall(BoxFarm.open, context, state)
				state.busy = false
				environment.task.wait(ok and opened and math.clamp(tonumber(settings.boxes.delay) or 1, 0.5, 10) or 2.5)
				continue
			end
			if not state.on and not state.busy then state.state = "Off" end
			environment.task.wait(0.3)
		end
	end)
	return state, function() state.on = false; environment.getgenv().__CandlesBoxUI = nil end
end

function BoxFarm.controls(context, state)
	local section, settings, environment = context.section, context.configuration.boxes, context.environment
	section:Sub("Boxes")
	section:Header("Stats")
	local grid, cards = section:Grid({Columns = 2, Height = 66, MinWidth = 150}), {}
	for _, options in {{"Opened", "Accent", "package-open"}, {"Status", "Success", "activity"},
		{"Balance", "Warning", "wallet"}, {"Last Drop", "Info", "gift"}} do
		pcall(function() cards[options[1]] = grid:Card({Name = context.translation.tr(options[1]), Value = "-", Tone = options[2], Icon = options[3]}) end)
	end
	section:Header("Boxes")
	local options = {}
	for _, box in BoxFarm.catalog(context, state) do table.insert(options, {code = box.id, label = box.name}) end
	if #options == 0 then options[1] = {code = "Halloween2026Box", label = "Halloween Box '26"} end
	section:Dropdown({Text = "Box", Options = options, Default = settings.id, Callback = function(value) if type(value) == "string" then settings.id = value end end})
	section:Dropdown({Text = "Pay With", Options = {{code = "Auto", label = "Auto"}, {code = "Candies2026", label = "Candies"},
		{code = "HalloweenKey2026", label = "Halloween Key"}, {code = "Coins", label = "Coins"},
		{code = "Key", label = "Key"}, {code = "Gems", label = "Gems"}}, Default = settings.cur,
		Callback = function(value) if type(value) == "string" then settings.cur = value end end})
	section:Slider({Text = "Open Delay", Min = 0.5, Max = 5, Default = math.clamp(tonumber(settings.delay) or 1, 0.5, 5), Decimals = 1, Suffix = " s",
		Callback = function(value) settings.delay = value end})
	section:Toggle({Text = "Show Animation", Default = settings.anim == true, Callback = function(value) settings.anim = not not value end})
	section:Toggle({Text = "Auto Open", Default = false, Callback = function(value) state.on = not not value end})
	section:Button({Text = "Open Once", Callback = function()
		if state.busy then return end
		environment.task.spawn(function() state.busy = true; pcall(BoxFarm.open, context, state); state.busy = false end)
	end})
	environment.task.spawn(function()
		while context.isAlive() do
			environment.task.wait(0.5)
			pcall(function()
				local box = BoxFarm.find(context, state, settings.id)
				local currency, _, fallback = BoxFarm.currency(context, state, box)
				currency = currency or fallback
				local balance = currency and tostring(math.floor(BoxFarm.balance(context, state, currency))) .. " "
					.. context.translation.tr(BOX_LABELS[currency] or currency) or "-"
				local values = {Opened = tostring(state.opened), Status = context.translation.tr(state.state), Balance = balance, ["Last Drop"] = state.lastName}
				for name, card in cards do if card and values[name] then card:Set(values[name]) end end
			end)
		end
	end)
end

local FlingFeature = {}

function FlingFeature.installTool(context)
	local environment, plr = context.environment, context.player
	local enabled, respawn = false, nil
	local function remove()
		for _, container in {plr:FindFirstChild("Backpack"), plr.Character} do
			if not container then continue end
			for _, tool in container:GetChildren() do
				if tool:IsA("Tool") and tool.Name == "Jerk Off R15" then tool:Destroy() end
			end
		end
	end
	local function create()
		if not enabled then return end
		local backpack = plr:FindFirstChild("Backpack") or plr:WaitForChild("Backpack", 5)
		if not backpack then return end
		remove()
		local tool = environment.Instance.new("Tool")
		tool.Name, tool.RequiresHandle = "Jerk Off R15", false
		local animation
		context.connect(tool.Equipped, function()
			local character = plr.Character or plr.CharacterAdded:Wait()
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not humanoid then return end
			local asset = environment.Instance.new("Animation")
			asset.AnimationId = "rbxassetid://698251653"
			local track = humanoid:LoadAnimation(asset)
			animation = track
			track.Looped = false
			track:Play()
			track.TimePosition = 0.58
			track:AdjustSpeed(0.4)
			environment.task.spawn(function()
				while track and track.IsPlaying and animation == track do
					if track.TimePosition >= 0.63 then track.TimePosition = 0.58 end
					environment.task.wait()
				end
			end)
		end)
		context.connect(tool.Unequipped, function()
			if animation then animation:Stop(); animation = nil end
		end)
		tool.Parent = backpack
	end
	local function setEnabled(value)
		enabled = value
		if enabled then
			create()
			respawn = respawn or context.connect(plr.CharacterAdded, function()
				environment.task.wait(0.5)
				create()
			end)
			return
		end
		if respawn then respawn:Disconnect(); respawn = nil end
		remove()
	end
	context.section:Sub("Misc")
	context.section:Header("Tools")
	context.section:Toggle({Text = "Jerk Off Tool (R15)", Default = false, Callback = setEnabled})
	return function() setEnabled(false) end
end

function FlingFeature.down(context, state, target, duration, options)
	options = options or {}
	if state.busy then return false, "busy" end
	if not target or not target.Parent then return false, "no-target" end
	local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
	local targetRoot = target:FindFirstChild("HumanoidRootPart") or target:FindFirstChild("Head")
	if not targetHumanoid or not targetRoot or targetHumanoid.Health <= 0 then return false, "dead" end
	local character = context.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then return false, "me" end
	local environment, workspace, run = context.environment, context.workspace, context.runService
	local vector, frame, globals = environment.Vector3, environment.CFrame, environment.getgenv()
	local now = environment.os.clock
	state.busy = true
	duration = tonumber(duration) or 0.8
	globals.__CandlesManualFling, globals.__CandlesTouchFlinging = true, true
	globals.__CandlesInvisPause = now() + duration + 1.5
	if state.fpdh == nil then state.fpdh = workspace.FallenPartsDestroyHeight end
	local home, camera = options.home or root.CFrame, workspace.CurrentCamera
	local subject, seated = camera and camera.CameraSubject, true
	pcall(function() seated = humanoid:GetStateEnabled(environment.Enum.HumanoidStateType.Seated) end)
	pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end)
	pcall(function() humanoid:SetStateEnabled(environment.Enum.HumanoidStateType.Seated, false) end)
	if options.cam ~= false then pcall(function() if camera then camera.CameraSubject = targetHumanoid end end) end
	local parts = {}
	pcall(function()
		for _, part in target:GetDescendants() do if part:IsA("BasePart") then table.insert(parts, {part, part.CanCollide}) end end
	end)
	local function disableCollision()
		for _, entry in parts do
			local part = entry[1]
			if part.Parent and part.CanCollide then pcall(function() part.CanCollide = false end) end
		end
	end
	disableCollision()
	local downward, startY = tonumber(rawget(globals, "__CandlesFlingDownV")) or 120000, targetRoot.Position.Y
	local aim = rawget(globals, "__CandlesAimX")
	local pingOk, ping = pcall(function() return context.player:GetNetworkPing() end)
	local lead = tonumber(rawget(globals, "__CandlesFlingLead")) or math.clamp((aim and tonumber(aim.L) or 0.16)
		+ (pingOk and tonumber(ping) or 0.08) * 2 + 0.05, 0.15, 0.6)
	local speeds = {1.4, 0.5, 2.3, 0.9}
	local moveOk, moving = pcall(function() return targetHumanoid.MoveDirection.Magnitude * targetHumanoid.WalkSpeed end)
	local velocity, spoofCount = targetRoot.AssemblyLinearVelocity, 0
	if velocity.Magnitude > 1500 then velocity, spoofCount = vector.zero, 1 end
	local initialSpeed = vector.new(velocity.X, 0, velocity.Z).Magnitude
	if moveOk and moving > 2 or initialSpeed > 3 or spoofCount > 0 then duration = math.max(duration, 1.2) end
	local targetPlayer = context.players:GetPlayerFromCharacter(target)
	local userId = targetPlayer and targetPlayer.UserId
	state.leadMem = state.leadMem or {}
	local multiplier = 1
	local positions, candidates, offsets = {}, {}, {0, 0.3, 0.55, 0.8}
	local started, frames, done, result, minimumVelocity, minimumY = now(), 0, false, "timeout", 0, startY
	local lastTarget, lastSelf, firstPosition, filtered, filteredAt = targetRoot.Position, nil, nil, nil, nil
	local predicted, predictedAt, teleportAt = nil, nil, nil
	local params = environment.RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = environment.Enum.RaycastFilterType.Exclude, {character, target}
	pcall(function() params.RespectCanCollide = true end)
	local stepped = run.Stepped:Connect(function()
		if done then return end
		pcall(function() root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = vector.zero, vector.zero end)
		disableCollision()
	end)
	local heartbeat = run.Heartbeat:Connect(function()
		if done then return end
		frames += 1
		if not target.Parent or not targetRoot.Parent or targetHumanoid.Health <= 0 then done, result = true, "gone"; return end
		if not root.Parent or humanoid.Health <= 0 then done, result = true, "me"; return end
		local position, actualVelocity, time = targetRoot.Position, targetRoot.AssemblyLinearVelocity, now()
		if actualVelocity.Magnitude > 1500 then spoofCount += 1 end
		local observed
		if (position - lastTarget).Magnitude > 60 then
			if spoofCount == 0 then done, result = true, "tp-target"; return end
			teleportAt = teleportAt or time
			if time - teleportAt > 0.35 then
				if position.Y < startY - 25 then done, result = true, "down"; return end
				if (position - lastTarget).Magnitude > 300 then done, result = true, "tp-target"; return end
				lastTarget, teleportAt, observed = position, nil, position
			end
			if not observed then observed = lastTarget end
		end
		if not observed then lastTarget, teleportAt, observed = position, nil, position end
		table.insert(positions, {time, observed})
		while #positions > 2 and time - positions[1][1] > 0.25 do table.remove(positions, 1) end
		local measured = actualVelocity
		if spoofCount > 0 then
			local elapsed = time - positions[1][1]
			measured = elapsed > 0.06 and (observed - positions[1][2]) / elapsed or vector.zero
		end
		if lastSelf and (root.Position - lastSelf).Magnitude > 30 then done, result = true, "tp-me"; return end
		minimumVelocity, minimumY = math.min(minimumVelocity, measured.Y), math.min(minimumY, observed.Y)
		if observed.Y < startY - 25 then done, result = true, "down"; return end
		if measured.Y < -250 then done, result = true, "falling"; return end
		if now() - started > duration then done = true; return end
		if firstPosition and (root.Position - firstPosition).Magnitude > 60 and (observed - firstPosition).Magnitude > 55 then done, result = true, "far"; return end
		local horizontal = vector.new(measured.X, 0, measured.Z)
		local movementOk, direction, speed = pcall(function() return targetHumanoid.MoveDirection, targetHumanoid.WalkSpeed end)
		local movement = horizontal
		if movementOk and direction and direction.Magnitude > 0.1 then
			local desired = vector.new(direction.X, 0, direction.Z).Unit * math.clamp(tonumber(speed) or 16, 0, 60)
			movement = horizontal.Magnitude > 40 and horizontal or desired:Lerp(horizontal, 0.25)
		end
		local movingNow = movement.Magnitude > 2
		local timeNow, targetPosition, height = now(), observed, nil
		if movingNow then
			if filtered and filteredAt then
				local limit = 30 * math.clamp(timeNow - filteredAt, 1 / 240, 0.05)
				local delta = vector.new(observed.X - filtered.X, 0, observed.Z - filtered.Z)
				if delta.Magnitude > limit then delta = delta.Unit * limit end
				filtered = vector.new(filtered.X + delta.X, observed.Y, filtered.Z + delta.Z)
			end
			if not filtered then filtered = observed end
			local cycle = frames % 8
			multiplier = offsets[cycle % 4 + 1]
			local delta = movement * multiplier * math.clamp(lead * 4, 0.5, 1.5)
			if delta.Magnitude > 25 then delta = delta.Unit * 25 end
			if delta.Magnitude > 0.1 then
				local ok, hit = pcall(function() return workspace:Raycast(filtered, delta, params) end)
				if ok and hit then delta = delta.Unit * math.max(0, hit.Distance - 1.5) end
			end
			table.insert(candidates, {timeNow, multiplier})
			while #candidates > 0 and timeNow - candidates[1][1] > 1.2 do table.remove(candidates, 1) end
			targetPosition, height = filtered + delta, cycle < 4 and 1.4 or -0.6
		end
		if not movingNow then height = speeds[frames % #speeds + 1] end
		pcall(function()
			humanoid.PlatformStand = true
			local pos = vector.new(targetPosition.X, math.max(targetPosition.Y, startY - 3) + height, targetPosition.Z)
			if predicted and predictedAt and not movingNow then
				local limit = (tonumber(rawget(globals, "__CandlesFlingMaxSpeed")) or 20) * math.clamp(timeNow - predictedAt, 1 / 240, 0.05)
				local delta = vector.new(pos.X - predicted.X, 0, pos.Z - predicted.Z)
				if delta.Magnitude > limit then
					local reduced = predicted + delta.Unit * limit
					pos = vector.new(reduced.X, pos.Y, reduced.Z)
				end
			end
			local grounded = workspace:Raycast(pos, vector.new(0, -15, 0), params) ~= nil
			if not grounded then
				local fallback = vector.new(lastTarget.X, math.max(lastTarget.Y, startY - 3) + height, lastTarget.Z)
				if (movingNow or not predicted or vector.new(fallback.X - predicted.X, 0, fallback.Z - predicted.Z).Magnitude
					<= (tonumber(rawget(globals, "__CandlesFlingMaxSpeed")) or 20) * 0.05)
					and workspace:Raycast(fallback, vector.new(0, -15, 0), params) then pos, grounded = fallback, true end
			end
			if movingNow then
				local dir = movement.Unit
				root.CFrame = frame.lookAt(pos, pos + vector.new(-dir.Z, 0, dir.X))
			else
				root.CFrame = frame.new(pos)
			end
			root.AssemblyAngularVelocity = vector.zero
			if grounded and movingNow then
				root.AssemblyLinearVelocity = vector.new(movement.X, -downward, movement.Z)
				local spin = tonumber(rawget(globals, "__CandlesFlingSpin")) or 60000
				root.AssemblyAngularVelocity = vector.new(spin, spin, spin)
			elseif grounded and not movingNow then
				root.AssemblyLinearVelocity = vector.new(0, -downward, 0)
			else
				root.AssemblyLinearVelocity = vector.zero
			end
			lastSelf, predicted, predictedAt, filteredAt = root.Position, pos, timeNow, timeNow
			firstPosition = firstPosition or pos
		end)
	end)
	while not done and now() - started < duration + 0.5 do run.Heartbeat:Wait() end
	done = true
	pcall(function() heartbeat:Disconnect() end)
	pcall(function() stepped:Disconnect() end)
	pcall(function()
		for _, entry in parts do
			local part, collide = entry[1], entry[2]
			if part.Parent then part.CanCollide = collide end
		end
	end)
	pcall(function()
		if humanoid and humanoid.Parent then
			humanoid:SetStateEnabled(environment.Enum.HumanoidStateType.Seated, seated)
			if humanoid.Health > 0 then humanoid.PlatformStand = false end
		end
	end)
	pcall(function() workspace.FallenPartsDestroyHeight = state.fpdh end)
	pcall(function() if camera and subject then camera.CameraSubject = subject end end)
	globals.__CandlesManualFling, globals.__CandlesTouchFlinging = nil, nil
	state.busy = false
	local success = result == "down" or result == "falling" or result == "gone"
	if state.leadMem and userId then
		local entry = state.leadMem[userId]
		if type(entry) ~= "table" then entry = {count = 0}; state.leadMem[userId] = entry end
		entry.count = (entry.count or 0) + 1
	end
	return success, result, minimumY
end

-- =====================================================================
-- INIT — install all features, populate UI, expose stop
-- =====================================================================
local farmState, farmMotion, farmApi, baseFarmStop = FarmRuntime.install(context)
FarmRuntime.controls(context, farmApi)
RoleFarm.install(context)
RoleFarm.controls(context, globals.__CandlesRoleFarm)
BoxFarm.install(context)
BoxFarm.controls(context, globals.__CandlesBoxes)
FarmRuntime.Webhook.install(context)
FlingFeature.installTool(context)

local flingState = {busy = false}
gv.__CandlesFlingDown = function(target, duration, options)
	return FlingFeature.down(context, flingState, target, duration, options)
end

local function fullStop()
	pcall(baseFarmStop)
	pcall(destroySimpleUI)
end

gv.__CandlesFarmStop = fullStop

print("[CandlesFarm] Standalone + Simple UI loaded.")
print("[CandlesFarm]   getgenv().__CandlesFarmAPI.setEnabled(true)   -- start")
print("[CandlesFarm]   getgenv().__CandlesFarmAPI.setEnabled(false)  -- stop")
print("[CandlesFarm]   getgenv().__CandlesFarmStop()                -- unload")
