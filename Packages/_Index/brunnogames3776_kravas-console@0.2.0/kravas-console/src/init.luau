--!strict

-- ============================================================
--  KravasConsole v1.0.0
--  Lightweight, modular, type-safe logging for Roblox
-- ============================================================

-- ▸ Types ─────────────────────────────────────────────────────

export type LogLevel = "DEBUG" | "INFO" | "WARN" | "ERROR" | "NONE"
export type ErrorMode = "error" | "warn"

export type ConsoleConfig = {
	Level: LogLevel?,
	ErrorMode: ErrorMode?,
	Enabled: boolean?,
}

export type Console = {
	_Namespace: string,
	_Level: number,
	_Enabled: boolean,
	_ErrorMode: ErrorMode,

	-- Logging
	Debug: (self: Console, ...any) -> (),
	Info: (self: Console, ...any) -> (),
	Warn: (self: Console, ...any) -> (),
	Error: (self: Console, ...any) -> (),
	Log: (self: Console, levelName: string, ...any) -> (),

	-- Level control
	SetLevel: (self: Console, levelName: LogLevel) -> (),
	GetLevel: (self: Console) -> LogLevel,

	-- Child namespaces
	Extend: (self: Console, child: string, config: ConsoleConfig?) -> Console,

	-- Toggle
	Enable: (self: Console) -> (),
	Disable: (self: Console) -> (),
	IsEnabled: (self: Console) -> boolean,

	-- Internal
	_Format: (self: Console, levelName: string, ...any) -> string,
	_Emit: (self: Console, level: number, levelName: string, ...any) -> (),
}

-- ▸ Constants ─────────────────────────────────────────────────

-- Cached level lookups — avoids string comparisons at runtime
local LEVEL_MAP: { [string]: number } = {
	DEBUG = 1,
	INFO = 2,
	WARN = 3,
	ERROR = 4,
	NONE = 5,
}

local LEVEL_NAMES: { [number]: LogLevel } = {
	[1] = "DEBUG",
	[2] = "INFO",
	[3] = "WARN",
	[4] = "ERROR",
	[5] = "NONE",
}

local DEFAULT_LEVEL: LogLevel = "DEBUG"
local DEFAULT_ERROR_MODE: ErrorMode = "error"

-- ▸ Forward declaration ───────────────────────────────────────

-- Declared here so ConsoleClass:Extend can reference it
-- without a circular dependency.
local _new: (namespace: string, config: ConsoleConfig?) -> Console

-- ▸ Class ─────────────────────────────────────────────────────

local ConsoleClass = {}
ConsoleClass.__index = ConsoleClass

--[[
	Builds: [Namespace/LEVEL] message

	Avoids unnecessary allocations:
	  - 0 args → no table or concat at all
	  - 1 arg  → single tostring, no table
	  - N args → one table.create(N) + concat
]]
function ConsoleClass:_Format(levelName: string, ...: any): string
	local s = self :: Console
	local n = select("#", ...)
	local pfx = `[{s._Namespace}/{levelName}]`

	if n == 0 then
		return pfx
	end

	if n == 1 then
		return `{pfx} {tostring((...))}`
	end

	local parts = table.create(n)
	for i = 1, n do
		parts[i] = tostring(select(i, ...))
	end
	return `{pfx} {table.concat(parts, " ")}`
end

--[[
	Core emit gate:
	1. Bail early if disabled or below level
	2. Format the message
	3. Route to print / warn / error
]]
function ConsoleClass:_Emit(level: number, levelName: string, ...: any)
	local s = self :: Console
	if not s._Enabled or level < s._Level then
		return
	end

	local msg = self:_Format(levelName, ...)

	if level == LEVEL_MAP.ERROR then
		if s._ErrorMode == "error" then
			-- Level 3 surfaces the error at the user's call site:
			-- user → :Error/:Log → :_Emit → error()
			error(msg, 3)
		else
			warn(msg)
		end
	elseif level == LEVEL_MAP.WARN then
		warn(msg)
	else
		print(msg)
	end
end

-- ▸ Logging methods ───────────────────────────────────────────

function ConsoleClass:Debug(...: any)
	self:_Emit(LEVEL_MAP.DEBUG, "DEBUG", ...)
end
function ConsoleClass:Info(...: any)
	self:_Emit(LEVEL_MAP.INFO, "INFO", ...)
end
function ConsoleClass:Warn(...: any)
	self:_Emit(LEVEL_MAP.WARN, "WARN", ...)
end
function ConsoleClass:Error(...: any)
	self:_Emit(LEVEL_MAP.ERROR, "ERROR", ...)
end

-- Dynamic log by level name string
-- Example: Log:Log("WARN", "something weird")
function ConsoleClass:Log(levelName: string, ...: any)
	local level = LEVEL_MAP[levelName]
	if not level then
		warn(`[KravasConsole] Unknown log level: "{levelName}"`)
		return
	end
	self:_Emit(level, levelName, ...)
end

-- ▸ Level control ─────────────────────────────────────────────

function ConsoleClass:SetLevel(levelName: LogLevel)
	local level = LEVEL_MAP[levelName]
	if not level then
		warn(`[KravasConsole] Unknown log level: "{levelName}"`)
		return
	end
	(self :: Console)._Level = level
end

function ConsoleClass:GetLevel(): LogLevel
	return LEVEL_NAMES[(self :: Console)._Level]
end

-- ▸ Namespace hierarchy ───────────────────────────────────────

--[[
	Creates a child console with namespace `parent/child`.
	Inherits parent config unless explicitly overridden.

	Supports infinite nesting:
	  root:Extend("A"):Extend("B"):Extend("C")
	  → namespace = "root/A/B/C"
]]
function ConsoleClass:Extend(child: string, config: ConsoleConfig?): Console
	local s = self :: Console

	-- Start from parent config as defaults
	local inherited: ConsoleConfig = {
		Level = LEVEL_NAMES[s._Level],
		ErrorMode = s._ErrorMode,
		Enabled = s._Enabled,
	}

	-- Merge explicit overrides on top
	if config then
		if config.Level ~= nil then
			inherited.Level = config.Level
		end
		if config.ErrorMode ~= nil then
			inherited.ErrorMode = config.ErrorMode
		end
		if config.Enabled ~= nil then
			inherited.Enabled = config.Enabled
		end
	end

	return _new(`{s._Namespace}/{child}`, inherited)
end

-- ▸ Toggle ────────────────────────────────────────────────────

function ConsoleClass:Enable()
	(self :: Console)._Enabled = true
end

function ConsoleClass:Disable()
	(self :: Console)._Enabled = false
end

function ConsoleClass:IsEnabled(): boolean
	return (self :: Console)._Enabled
end

-- ▸ Constructor ───────────────────────────────────────────────

_new = function(namespace: string, config: ConsoleConfig?): Console
	local cfg = config or {}
	local levelName = cfg.Level or DEFAULT_LEVEL
	local level = LEVEL_MAP[levelName] or LEVEL_MAP[DEFAULT_LEVEL]

	return setmetatable({
		_Namespace = namespace,
		_Level = level,
		_Enabled = if cfg.Enabled ~= nil then cfg.Enabled else true,
		_ErrorMode = cfg.ErrorMode or DEFAULT_ERROR_MODE,
	}, ConsoleClass) :: any
end

-- ▸ Module ────────────────────────────────────────────────────

return {
	new = _new,
}
