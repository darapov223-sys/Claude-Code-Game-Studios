--[[
	ProgressionService — XP, уровни 1..50, таблица leaderstats над игроком.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Levels = require(Shared.Config.Levels)
local Progression = require(Shared.Logic.Progression)

local ProgressionService = {}
local services

function ProgressionService:Init(registry)
	services = registry
end

function ProgressionService:Start()
	services.PlayerDataService:OnLoaded(function(player, data)
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local level = Instance.new("IntValue")
		level.Name = "Уровень"
		level.Value = data.Level
		level.Parent = stats
		local pets = Instance.new("IntValue")
		pets.Name = "Существа"
		local count = 0
		for _ in data.Pets do
			count += 1
		end
		pets.Value = count
		pets.Parent = stats
		stats.Parent = player
		player:SetAttribute("Level", data.Level)
		player:SetAttribute("Title", Levels.TitleFor(data.Level))
	end)
end

function ProgressionService:RefreshStats(player: Player)
	local d = services.PlayerDataService:Get(player)
	local stats = player:FindFirstChild("leaderstats")
	if not d or not stats then
		return
	end
	local levelValue = stats:FindFirstChild("Уровень")
	if levelValue then
		levelValue.Value = d.Level
	end
	local petsValue = stats:FindFirstChild("Существа")
	if petsValue then
		local count = 0
		for _ in d.Pets do
			count += 1
		end
		petsValue.Value = count
	end
	player:SetAttribute("Level", d.Level)
	player:SetAttribute("Title", Levels.TitleFor(d.Level))
end

function ProgressionService:AddXp(player: Player, amount: number)
	local d = services.PlayerDataService:Get(player)
	if not d or amount <= 0 then
		return
	end
	local oldLevel = d.Level
	local newLevel, newXp, gained = Progression.AddXp(Levels, d.Level, d.Xp, amount)
	d.Level = newLevel
	d.Xp = newXp
	services.PlayerDataService:Changed(player, "Xp")
	if gained > 0 then
		services.PlayerDataService:Changed(player, "Level")
		self:RefreshStats(player)
		services.LeaderboardService:UpdateStats(player)
		for level = oldLevel + 1, newLevel do
			local unlock = Levels.Unlocks[level]
			local text = "Новый уровень " .. level .. "!" .. (unlock and ("  Открыто: " .. unlock) or "")
			services.SecurityService:Notify(player, text, "Level", "⭐")
		end
		services.SecurityService:Fire(player, "Effect", "LevelUp", { Level = newLevel })
	end
end

-- XP за типовое событие из Levels.XpRewards
function ProgressionService:Reward(player: Player, kind: string, multiplier: number?)
	local amount = Levels.XpRewards[kind]
	if amount and amount > 0 then
		self:AddXp(player, math.floor(amount * (multiplier or 1)))
	end
end

return ProgressionService
