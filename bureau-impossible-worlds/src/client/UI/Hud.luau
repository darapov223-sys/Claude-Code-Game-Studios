--[[
	Hud — постоянный интерфейс во время игры:
	  слева вверху  — уровень, опыт, монеты и кристаллы;
	  справа        — кнопки меню (крупные, удобно пальцем);
	  слева внизу   — текущее задание;
	  внизу         — инструменты (в экспедиции) и эмоции;
	  диалоги NPC, приглашения в команду, кнопка возврата в экспедицию.
	Центр экрана свободен — ничего не мешает играть.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Levels = require(Shared.Config.Levels)
local Quests = require(Shared.Config.Quests)
local Shop = require(Shared.Config.Shop)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.Controllers.State)
local ToolController = require(script.Parent.Parent.Controllers.ToolController)

local Hud = {}
local T = Kit.Theme
local refs = {}

local function statPill(parent, icon: string, color: Color3, order: number)
	local pill = Kit.Panel(parent, { Size = UDim2.fromOffset(150, 40), LayoutOrder = order, BackgroundColor3 = T.Bg })
	Kit.Text(pill, icon, 24, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(6, 3), TextXAlignment = Enum.TextXAlignment.Center })
	local value = Kit.Text(pill, "0", 22, { Font = T.Title, Position = UDim2.fromOffset(42, 7), Size = UDim2.new(1, -48, 0, 26), TextColor3 = color })
	return value
end

local function buildTopLeft(root)
	local frame = Kit.Make("Frame", root, { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(330, 140), BackgroundTransparency = 1 })
	local card = Kit.Panel(frame, { Size = UDim2.fromOffset(320, 62), BackgroundColor3 = T.Bg })
	local badge = Kit.Icon(card, "1", 48, T.Gold)
	badge.Position = UDim2.fromOffset(7, 7)
	refs.LevelText = badge:FindFirstChildOfClass("TextLabel")
	refs.LevelText.TextColor3 = T.Bg
	refs.LevelText.Font = T.Title
	refs.Title = Kit.Text(card, "Стажёр Бюро", 18, { Position = UDim2.fromOffset(64, 6), Size = UDim2.new(1, -72, 0, 22), TextColor3 = T.Gold })
	local barHolder = Kit.Make("Frame", card, { Position = UDim2.fromOffset(64, 34), Size = UDim2.new(1, -76, 0, 16), BackgroundTransparency = 1 })
	local _, fill = Kit.ProgressBar(barHolder, 0, T.Accent, 16)
	refs.XpFill = fill
	refs.XpText = Kit.Text(barHolder, "", 13, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	local pills = Kit.Make("Frame", frame, { Position = UDim2.fromOffset(0, 70), Size = UDim2.fromOffset(320, 40), BackgroundTransparency = 1 })
	Kit.List(pills, 8, true)
	refs.Coins = statPill(pills, "🪙", T.Gold, 1)
	refs.Crystals = statPill(pills, "💎", T.Accent, 2)
end

local function buildMenu(root, openWindow)
	local column = Kit.Make("Frame", root, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(74, 560),
		BackgroundTransparency = 1,
	})
	Kit.List(column, 8, false, Enum.HorizontalAlignment.Center)
	local items = {
		{ "🎒", "Inventory", "Сумка" },
		{ "🐾", "Collection", "Существа" },
		{ "📜", "Quests", "Задания" },
		{ "🗺️", "Map", "Карта" },
		{ "🛍️", "Shop", "Магазин" },
		{ "👤", "Profile", "Профиль" },
		{ "🏠", "Base", "Базы" },
		{ "⚙️", "Settings", "Опции" },
	}
	for i, item in items do
		local button = Kit.Button(column, item[1], T.PanelLight, function()
			openWindow(item[2])
		end, { Size = UDim2.fromOffset(62, 54), TextSize = 28, LayoutOrder = i, TextColor3 = T.Text })
		Kit.Stroke(button, T.Accent, 1.5, 0.5)
		Kit.Text(button, item[3], 11, { Position = UDim2.new(0, 0, 1, -14), Size = UDim2.new(1, 0, 0, 13), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = T.Muted })
	end
end

local function buildQuestTracker(root)
	local panel = Kit.Panel(root, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.fromOffset(330, 78), BackgroundColor3 = T.Bg })
	refs.QuestTitle = Kit.Text(panel, "📜 Задание", 18, { Font = T.Title, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 22), TextColor3 = T.Gold })
	refs.QuestDesc = Kit.Text(panel, "", 15, { Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 30), TextColor3 = T.Muted, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd })
	local barHolder = Kit.Make("Frame", panel, { Position = UDim2.new(0, 12, 1, -16), Size = UDim2.new(1, -24, 0, 8), BackgroundTransparency = 1 })
	local _, fill = Kit.ProgressBar(barHolder, 0, T.Green, 8)
	refs.QuestFill = fill
end

local function buildTools(root)
	local bar = Kit.Make("Frame", root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(420, 90),
		BackgroundTransparency = 1,
		Visible = false,
	})
	Kit.List(bar, 14, true, Enum.HorizontalAlignment.Center)
	refs.ToolBar = bar
	local tools = { { "Scanner", "📡", "Q" }, { "Lantern", "🔦", "F" }, { "Compass", "🧭", "R" } }
	for i, info in tools do
		local button = Kit.Button(bar, info[2], T.PanelLight, function()
			ToolController.Use(info[1])
		end, { Size = UDim2.fromOffset(84, 84), TextSize = 40, LayoutOrder = i, TextColor3 = T.Text })
		Kit.Stroke(button, T.Accent, 2, 0.3)
		if not Kit.IsTouch then
			Kit.Text(button, info[3], 14, { Position = UDim2.new(0, 6, 1, -20), Size = UDim2.fromOffset(20, 16), TextColor3 = T.Muted })
		end
		refs["Tool_" .. info[1]] = button
	end
	State.OnChange("LanternToggled", function(on)
		refs.Tool_Lantern.BackgroundColor3 = on and T.Gold or T.PanelLight
	end)

	-- Выход из экспедиции без награды (на случай, если игрок заблудился)
	refs.Leave = Kit.Button(root, "🏠 В Бюро", T.Red, function()
		if refs.Leave.Text == "Точно?" then
			Net.Get("ReturnToLobby"):FireServer()
			refs.Leave.Text = "🏠 В Бюро"
		else
			refs.Leave.Text = "Точно?"
			task.delay(3, function()
				refs.Leave.Text = "🏠 В Бюро"
			end)
		end
	end, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Size = UDim2.fromOffset(150, 44), TextSize = 18, Visible = false })
end

local function buildEmotes(root)
	local toggle = Kit.Button(root, "😀", T.PanelLight, nil, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -96, 1, -14),
		Size = UDim2.fromOffset(64, 64),
		TextSize = 32,
		TextColor3 = T.Text,
	})
	local list = Kit.Panel(root, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -96, 1, -86), Size = UDim2.fromOffset(240, 210), Visible = false, BackgroundColor3 = T.Bg })
	Kit.Padding(list, 10)
	local inner = Kit.Make("Frame", list, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	Kit.Grid(inner, Vector2.new(100, 54), 8)
	local function render()
		for _, c in inner:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		local owned = State.Data and State.Data.Cosmetics.Owned or {}
		for i, id in Shop.Order do
			local item = Shop.Items[id]
			if item.Kind == "Emote" and owned[id] then
				Kit.Button(inner, item.Icon .. " " .. item.Name, T.Accent, function()
					Net.Get("Emote"):FireServer(id)
					list.Visible = false
				end, { TextSize = 14, LayoutOrder = i, TextWrapped = true })
			end
		end
	end
	toggle.Activated:Connect(function()
		list.Visible = not list.Visible
		if list.Visible then
			render()
		end
	end)
end

-- Диалог NPC: строки по очереди, нажми чтобы продолжить
local dialogQueue = {}
local function buildDialog(root)
	local box = Kit.Panel(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), Size = UDim2.fromOffset(640, 130), Visible = false, BackgroundColor3 = T.Bg, ZIndex = 15 })
	refs.DialogName = Kit.Text(box, "", 22, { Font = T.Title, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 26), TextColor3 = T.Gold, ZIndex = 16 })
	refs.DialogText = Kit.Text(box, "", 20, { Position = UDim2.fromOffset(18, 40), Size = UDim2.new(1, -36, 0, 56), ZIndex = 16 })
	local next = Kit.Button(box, "Дальше ▶", T.Accent, nil, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), Size = UDim2.fromOffset(130, 38), TextSize = 16, ZIndex = 16 })
	refs.Dialog = box
	local function advance()
		local entry = dialogQueue[1]
		if not entry then
			box.Visible = false
			return
		end
		local line = table.remove(entry.Lines, 1)
		if not line then
			table.remove(dialogQueue, 1)
			if entry.Done then
				task.spawn(entry.Done)
			end
			advance()
			return
		end
		box.Visible = true
		refs.DialogName.Text = entry.Name
		-- Эффект печатной машинки
		refs.DialogText.Text = line
		refs.DialogText.MaxVisibleGraphemes = 0
		for i = 1, utf8.len(line) or #line do
			if refs.DialogText.Text ~= line then
				break
			end
			refs.DialogText.MaxVisibleGraphemes = i
			task.wait(0.015)
		end
		refs.DialogText.MaxVisibleGraphemes = -1
	end
	next.Activated:Connect(advance)
	Hud.Advance = advance
end

function Hud.Dialog(name: string, lines: { string }, done)
	table.insert(dialogQueue, { Name = name, Lines = table.clone(lines), Done = done })
	if not refs.Dialog.Visible then
		Hud.Advance()
	end
end

local function buildInvite(root)
	local panel = Kit.Panel(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80), Size = UDim2.fromOffset(440, 120), Visible = false, BackgroundColor3 = T.Bg, ZIndex = 18 })
	local text = Kit.Text(panel, "", 20, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 50), ZIndex = 19 })
	local teamId
	Kit.Button(panel, "✅ Вступить", T.Green, function()
		if teamId then
			Net.Get("Expedition"):FireServer("Join", teamId)
		end
		panel.Visible = false
	end, { Position = UDim2.new(0, 16, 1, -54), Size = UDim2.fromOffset(190, 42), ZIndex = 19 })
	Kit.Button(panel, "Не сейчас", T.PanelLight, function()
		panel.Visible = false
	end, { Position = UDim2.new(1, -206, 1, -54), Size = UDim2.fromOffset(190, 42), ZIndex = 19, TextColor3 = T.Text })
	State.OnChange("Invite", function(invite)
		teamId = invite.TeamId
		text.Text = "✉️ " .. invite.From .. " зовёт тебя в экспедицию!"
		panel.Visible = true
		Kit.Play("Reward")
		task.delay(30, function()
			if teamId == invite.TeamId then
				panel.Visible = false
			end
		end)
	end)
end

local function refresh()
	local d = State.Data
	if not d then
		return
	end
	refs.LevelText.Text = tostring(d.Level)
	refs.Title.Text = Levels.TitleFor(d.Level)
	local need = Levels.XpToNext(d.Level)
	local fraction = need == math.huge and 1 or d.Xp / need
	TweenService:Create(refs.XpFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1) }):Play()
	refs.XpText.Text = need == math.huge and "МАКС" or (d.Xp .. " / " .. need .. " XP")
	refs.Coins.Text = Kit.FormatNumber(d.Coins)
	refs.Crystals.Text = Kit.FormatNumber(d.Crystals)
	local quest = Quests.Story[d.Story.Index]
	if quest then
		refs.QuestTitle.Text = "📜 " .. quest.Title
		refs.QuestDesc.Text = quest.Description .. "  (" .. d.Story.Progress .. "/" .. quest.Target .. ")"
		refs.QuestFill.Size = UDim2.fromScale(d.Story.Progress / quest.Target, 1)
	else
		refs.QuestTitle.Text = "📜 Сюжет пройден!"
		refs.QuestDesc.Text = "Выполняй ежедневные задания и ищи редких существ."
		refs.QuestFill.Size = UDim2.fromScale(1, 1)
	end
end

function Hud.Init(openWindow)
	local root = Kit.Root
	buildTopLeft(root)
	buildMenu(root, openWindow)
	buildQuestTracker(root)
	buildTools(root)
	buildEmotes(root)
	buildDialog(root)
	buildInvite(root)

	refs.Rejoin = Kit.Button(root, "🧊 Вернуться в экспедицию", T.Gold, function()
		Net.Get("Expedition"):FireServer("Rejoin")
		refs.Rejoin.Visible = false
	end, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(300, 48), Visible = false })
	State.OnChange("Rejoinable", function()
		refs.Rejoin.Visible = true
	end)

	for _, key in { "Level", "Xp", "Coins", "Crystals", "Story", "Loaded" } do
		State.OnChange(key, refresh)
	end
	State.OnChange("Expedition", function(info)
		local active = info ~= nil and info.Active == true
		refs.ToolBar.Visible = active
		refs.Leave.Visible = active
	end)
	Net.Get("Dialog").OnClientEvent:Connect(function(name, lines)
		if type(name) == "string" and type(lines) == "table" then
			Hud.Dialog(name, lines)
		end
	end)
	Hud.Player = Players.LocalPlayer
end

return Hud
