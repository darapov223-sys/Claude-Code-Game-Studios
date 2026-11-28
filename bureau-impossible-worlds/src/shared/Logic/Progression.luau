--[[
	Progression — расчёт уровней по XP. Чистая логика, покрыта тестами.
]]

local Progression = {}

-- Добавляет XP. Возвращает новый уровень, остаток XP и сколько уровней получено.
function Progression.AddXp(levelsConfig, level: number, xp: number, amount: number)
	amount = math.max(0, math.floor(amount))
	local newLevel = level
	local newXp = xp + amount
	local gained = 0
	while newLevel < levelsConfig.MaxLevel do
		local need = levelsConfig.XpToNext(newLevel)
		if newXp < need then
			break
		end
		newXp -= need
		newLevel += 1
		gained += 1
	end
	if newLevel >= levelsConfig.MaxLevel then
		newLevel = levelsConfig.MaxLevel
		newXp = 0
	end
	return newLevel, newXp, gained
end

-- Множитель статов питомца по его уровню
function Progression.PetStat(petsConfig, petId: string, level: number, stat: string): number
	local def = petsConfig.List[petId]
	if not def then
		return 0
	end
	local base = def.Stats[stat] or 0
	return base * (1 + petsConfig.LevelStatBonus * (math.clamp(level, 1, petsConfig.MaxLevel) - 1))
end

return Progression
