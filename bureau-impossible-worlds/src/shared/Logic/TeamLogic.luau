--[[
	TeamLogic — правила команд экспедиции (до 4 игроков).
	Чистая логика без сервисов Roblox — покрыта юнит-тестами.
	Сервер (ExpeditionService) хранит команды и вызывает эти функции.

	Команда:
	  { Id, Leader, Members = {userId...}, Ready = {[userId]=true}, Open, Invites = {[userId]=expiresAt}, State }
	State: "Forming" | "Launching"
]]

local TeamLogic = {}

function TeamLogic.New(id: string, leaderId: number, open: boolean)
	return {
		Id = id,
		Leader = leaderId,
		Members = { leaderId },
		Ready = { [leaderId] = true },
		Open = open,
		Invites = {},
		State = "Forming",
	}
end

function TeamLogic.IsMember(team, userId: number): boolean
	return table.find(team.Members, userId) ~= nil
end

function TeamLogic.Count(team): number
	return #team.Members
end

-- Можно ли игроку вступить. Возвращает ok, причина
function TeamLogic.CanJoin(team, userId: number, maxSize: number, now: number): (boolean, string?)
	if team.State ~= "Forming" then
		return false, "Команда уже отправляется"
	end
	if TeamLogic.IsMember(team, userId) then
		return false, "Ты уже в этой команде"
	end
	if #team.Members >= maxSize then
		return false, "Команда заполнена"
	end
	local invite = team.Invites[userId]
	local invited = invite ~= nil and invite > now
	if not team.Open and not invited then
		return false, "Команда закрыта — нужно приглашение"
	end
	return true, nil
end

function TeamLogic.Join(team, userId: number, maxSize: number, now: number): (boolean, string?)
	local ok, reason = TeamLogic.CanJoin(team, userId, maxSize, now)
	if not ok then
		return false, reason
	end
	table.insert(team.Members, userId)
	team.Ready[userId] = false
	team.Invites[userId] = nil
	return true, nil
end

-- Убирает игрока. Возвращает "disbanded", если команда опустела.
function TeamLogic.Leave(team, userId: number): string
	local index = table.find(team.Members, userId)
	if not index then
		return "notMember"
	end
	table.remove(team.Members, index)
	team.Ready[userId] = nil
	if #team.Members == 0 then
		return "disbanded"
	end
	if team.Leader == userId then
		team.Leader = team.Members[1]
		team.Ready[team.Leader] = true
	end
	-- Если кто-то ушёл во время запуска — возвращаемся к сбору
	if team.State == "Launching" then
		team.State = "Forming"
	end
	return "left"
end

function TeamLogic.SetReady(team, userId: number, ready: boolean): boolean
	if not TeamLogic.IsMember(team, userId) then
		return false
	end
	if userId == team.Leader then
		team.Ready[userId] = true -- лидер всегда готов
		return true
	end
	team.Ready[userId] = ready
	return true
end

function TeamLogic.Invite(team, fromId: number, toId: number, lifetime: number, now: number): (boolean, string?)
	if not TeamLogic.IsMember(team, fromId) then
		return false, "Ты не в этой команде"
	end
	if TeamLogic.IsMember(team, toId) then
		return false, "Игрок уже в команде"
	end
	team.Invites[toId] = now + lifetime
	return true, nil
end

function TeamLogic.AllReady(team): boolean
	for _, userId in team.Members do
		if not team.Ready[userId] then
			return false
		end
	end
	return true
end

function TeamLogic.CanStart(team, requesterId: number): (boolean, string?)
	if team.Leader ~= requesterId then
		return false, "Начать может только лидер"
	end
	if team.State ~= "Forming" then
		return false, "Экспедиция уже запускается"
	end
	if not TeamLogic.AllReady(team) then
		return false, "Не все участники готовы"
	end
	return true, nil
end

function TeamLogic.Kick(team, leaderId: number, targetId: number): (boolean, string?)
	if team.Leader ~= leaderId then
		return false, "Только лидер может исключать"
	end
	if leaderId == targetId then
		return false, "Нельзя исключить себя"
	end
	if TeamLogic.Leave(team, targetId) == "notMember" then
		return false, "Игрока нет в команде"
	end
	return true, nil
end

return TeamLogic
