--[[
	DailyRewardService — награда раз в сутки (по UTC), цикл из 7 дней.
	Пропуск дня мягко сбрасывает серию на 1-й день (без штрафов и давления).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local QuestLogic = require(Shared.Logic.QuestLogic)

local DailyRewardService = {}
local services

function DailyRewardService:Init(registry)
	services = registry
end

function DailyRewardService:Start()
	services.SecurityService:OnEvent("ClaimDaily", { Args = {}, Rate = 1 }, function(player)
		self:Claim(player)
	end)
	services.PlayerDataService:OnLoaded(function(player, data)
		if self:CanClaim(data) then
			task.delay(6, function()
				if player.Parent then
					services.SecurityService:Notify(player, "Ежедневная награда ждёт тебя у стойки наград!", "Info", "🎁")
				end
			end)
		end
	end)
end

function DailyRewardService:CanClaim(data): boolean
	return data.DailyReward.LastDay < QuestLogic.DayNumber(os.time())
end

-- Какой день цикла получит игрок при следующем получении
function DailyRewardService.NextStreak(data, today: number): number
	local last = data.DailyReward.LastDay
	if today - last == 1 then
		return (data.DailyReward.Streak % #GameConfig.DailyRewards) + 1
	end
	return 1
end

function DailyRewardService:Claim(player: Player)
	local data = services.PlayerDataService:Get(player)
	if not data then
		return
	end
	local today = QuestLogic.DayNumber(os.time())
	if data.DailyReward.LastDay >= today then
		services.SecurityService:Notify(player, "Сегодняшняя награда уже получена. Возвращайся завтра!", "Info", "⏰")
		return
	end
	local streak = DailyRewardService.NextStreak(data, today)
	-- Сначала отмечаем получение, потом выдаём (защита от двойной выдачи)
	data.DailyReward.LastDay = today
	data.DailyReward.Streak = streak
	services.PlayerDataService:Changed(player, "DailyReward")
	local reward = GameConfig.DailyRewards[streak]
	services.EconomyService:Grant(player, reward, "Ежедневная награда, день " .. streak)
end

return DailyRewardService
