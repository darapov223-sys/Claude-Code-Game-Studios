--[[
	Минимальная среда Roblox для юнит-тестов чистой логики вне Studio:
	Vector3, Color3, Random, Enum, game:GetService, script и require
	по путям как в Rojo (ReplicatedStorage.Shared -> src/shared).
]]

local __passed, __failed, __log = 0, 0, {}

function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		__passed += 1
	else
		__failed += 1
		table.insert(__log, "  ✗ " .. name .. ": " .. tostring(err))
	end
end

function expect(value, message)
	if not value then
		error(message or "ожидалось true", 2)
	end
end

function expectEq(a, b, message)
	if a ~= b then
		error((message or "не равно") .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

function __report()
	return __passed, __failed, table.concat(__log, "\n")
end

-- Vector3
local V = {}
V.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return Vector3.new(v.X / m, v.Y / m, v.Z / m)
	elseif k == "Lerp" then
		return function(a, b, t)
			return a + (b - a) * t
		end
	end
	return nil
end
V.__add = function(a, b)
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__sub = function(a, b)
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	if type(b) == "number" then
		return Vector3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b)
	return Vector3.new(a.X / b, a.Y / b, a.Z / b)
end
V.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
Vector3 = {
	new = function(x, y, z)
		return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V)
	end,
}
Vector3.one = Vector3.new(1, 1, 1)
Vector3.zero = Vector3.new(0, 0, 0)

-- Color3
local C = {}
C.__index = function(c, k)
	if k == "Lerp" then
		return function(a, b, t)
			return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
		end
	end
	return nil
end
Color3 = {
	new = function(r, g, b)
		return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C)
	end,
	fromRGB = function(r, g, b)
		return Color3.new(r / 255, g / 255, b / 255)
	end,
}

-- Random (детерминированный)
local R = {}
R.__index = R
function R:NextNumber(a, b)
	self.s = (self.s * 1103515245 + 12345) % 2147483648
	local f = self.s / 2147483648
	if a then
		return a + (b - a) * f
	end
	return f
end
function R:NextInteger(a, b)
	return math.floor(self:NextNumber() * (b - a + 1)) + a
end
Random = {
	new = function(seed)
		return setmetatable({ s = math.floor(math.abs(seed or 1)) % 2147483648 }, R)
	end,
}

-- Enum.<Тип>.<Имя> -> строка
local function enumProxy(path)
	return setmetatable({}, {
		__index = function(_, k)
			return enumProxy(path .. "." .. k)
		end,
		__tostring = function()
			return path
		end,
	})
end
Enum = enumProxy("Enum")

-- Пути как в Studio
local ROOTS = {
	["ReplicatedStorage/Shared"] = "src/shared",
	["ServerScriptService/Server"] = "src/server",
}
local cache = {}
local function pathProxy(path)
	local proxy = { __path = path }
	return setmetatable(proxy, {
		__index = function(self, key)
			if key == "Parent" then
				return pathProxy(string.match(path, "^(.*)/[^/]+$") or "")
			elseif key == "Name" then
				return string.match(path, "([^/]+)$")
			elseif key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, child)
					return pathProxy(path .. "/" .. child)
				end
			end
			return pathProxy(path .. "/" .. key)
		end,
	})
end

local function resolve(path)
	for prefix, dir in ROOTS do
		if string.sub(path, 1, #prefix) == prefix then
			return dir .. string.sub(path, #prefix + 1)
		end
	end
	return path
end

function require(proxy)
	local file = resolve(proxy.__path)
	if cache[file] ~= nil then
		return cache[file]
	end
	local source = __readSource(file .. ".luau")
	local chunk = __load("local script = ...; " .. source, file)
	local result = chunk(proxy)
	cache[file] = result
	return result
end

local services = {}
game = {
	GetService = function(_, name)
		services[name] = services[name] or pathProxy(name)
		return services[name]
	end,
}

Shared = pathProxy("ReplicatedStorage/Shared")
