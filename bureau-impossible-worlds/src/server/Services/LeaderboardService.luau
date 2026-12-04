--[[
	LeaderboardService — глобальные таблицы лидеров (OrderedDataStore):
	уровень и количество существ. Пишем не чаще раза в RefreshInterval,
	читаем топ раз в RefreshInterval — бережём лимиты DataStore.
	Табло в лобби строит LobbyBuilder (теги "LeaderboardBoard").
]]

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local CFG = GameConfig.Leaderboards

local LeaderboardService = {}
LeaderboardService.Pending = {} -- [userId] = { Level, Creatures }
LeaderboardService.Top = { Level = {}, Creatures = {} }
LeaderboardService.NameCache = {}
local services
local stores = {}

function LeaderboardService:Init(registry)
	services = registry
	for key, name in CFG.Stores do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(name)
		end)
		if ok then
			stores[key] = store
		end
	end
end

function LeaderboardService:Start()
	services.SecurityService:OnQuery("Leaderboard", function()
		return self.Top
	end)
	task.spawn(function()
		task.wait(5)
		while true do
			if not services.PlayerDataService.MemoryMode then
				self:Flush()
				self:Fetch()
			else
				self:FetchLocal()
			end
			self:RenderBoards()
			task.wait(CFG.RefreshInterval)
		end
	end)
end

function LeaderboardService:UpdateStats(player: Player)
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	local creatures = 0
	for _ in d.Pets do
		creatures += 1
	end
	self.Pending[player.UserId] = { Level = d.Level, Creatures = creatures }
end

function LeaderboardService:Flush()
	local pending = self.Pending
	self.Pending = {}
	for userId, values in pending do
		for key, value in values do
			local store = stores[key]
			if store then
				pcall(function()
					store:SetAsync(tostring(userId), value)
				end)
			end
		end
		task.wait(0.1)
	end
end

local function nameFor(self, userId: number): string
	if self.NameCache[userId] then
		return self.NameCache[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	local result = ok and name or ("Игрок " .. userId)
	self.NameCache[userId] = result
	return result
end

function LeaderboardService:Fetch()
	for key, store in stores do
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, CFG.Size)
		end)
		if ok and pages then
			local list = {}
			for rank, entry in pages:GetCurrentPage() do
				local userId = tonumber(entry.key)
				table.insert(list, { Rank = rank, Name = userId and nameFor(self, userId) or "?", Value = entry.value })
			end
			self.Top[key] = list
		end
	end
end

-- В Studio без DataStore показываем игроков текущего сервера
function LeaderboardService:FetchLocal()
	for _, key in { "Level", "Creatures" } do
		local list = {}
		for _, player in Players:GetPlayers() do
			local d = services.PlayerDataService:Get(player)
			if d then
				local value = d.Level
				if key == "Creatures" then
					value = 0
					for _ in d.Pets do
						value += 1
					end
				end
				table.insert(list, { Name = player.DisplayName, Value = value })
			end
		end
		table.sort(list, function(a, b)
			return a.Value > b.Value
		end)
		for i, entry in list do
			entry.Rank = i
		end
		self.Top[key] = list
	end
end

-- Обновляет текст на табло в лобби
function LeaderboardService:RenderBoards()
	for _, board in CollectionService:GetTagged("LeaderboardBoard") do
		local key = board:GetAttribute("Board")
		local list = self.Top[key] or {}
		local container = board:FindFirstChild("Rows", true)
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("TextLabel") then
					child:Destroy()
				end
			end
			for i = 1, CFG.Size do
				local entry = list[i]
				local row = Instance.new("TextLabel")
				row.Name = "Row" .. i
				row.LayoutOrder = i
				row.Size = UDim2.new(1, 0, 0, 38)
				row.BackgroundTransparency = 1
				row.Font = Enum.Font.BuilderSansBold
				row.TextScaled = true
				row.TextXAlignment = Enum.TextXAlignment.Left
				row.TextColor3 = i == 1 and Color3.fromRGB(255, 215, 100) or Color3.fromRGB(225, 240, 255)
				row.Text = entry and string.format("%d. %s — %d", entry.Rank, entry.Name, entry.Value) or (i .. ". —")
				row.Parent = container
			end
		end
	end
end

return LeaderboardService
