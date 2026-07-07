--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Promise = require(ReplicatedStorage.Packages.Promise)
local kravas_console = require(ReplicatedStorage.Packages["kravas-console"])

type InitFn = (self: Module) -> any
type StartFn = (self: Module) -> ()

export type Module = {
	Init: InitFn?,
	Start: StartFn?,
	InitServer: InitFn?,
	StartServer: StartFn?,
	InitClient: InitFn?,
	StartClient: StartFn?,
	[string]: any,
}

type ModuleCache = { [ModuleScript]: Module }
type ModuleNameCache = { [string]: Module }

local Console = kravas_console.new("ModuleLoader")
local Util_Console = Console:Extend("Util_Loader")

local ModuleLoader = {
	_CachedModules = {} :: ModuleCache,
	_CachedByName = {} :: ModuleNameCache,
	_Initialized = false,
}

local _InitQueue: { Module } = {}
local _StartQueue: { Module } = {}
local _ServerInitQueue: { Module } = {}
local _ServerStartQueue: { Module } = {}
local _ClientInitQueue: { Module } = {}
local _ClientStartQueue: { Module } = {}

local function _GetInitPromise(module: Module, method: string)
	return Promise.new(function(resolve, reject)
		local success, result = pcall(function()
			return (module :: any)[method](module)
		end)

		if not success then
			reject(result)
			return
		end

		if Promise.is(result) then
			result:andThen(resolve):catch(reject)
		else
			resolve(result)
		end
	end)
end

local function _RunInit(queues: { { Module } }, methods: { string })
	local promises = {}
	for i, queue in queues do
		local method = methods[i]
		for _, module in queue do
			local promise = _GetInitPromise(module, method):catch(function(err)
				Console:Warn(`{method} failed: {err}`)
			end)
			table.insert(promises, promise)
		end
	end
	return Promise.all(promises)
end

local function _RunStart(queues: { { Module } }, methods: { string })
	for i, queue in queues do
		local method = methods[i]
		for _, module in queue do
			local success, err = pcall(function()
				(module :: any)[method](module)
			end)
			if not success then
				Console:Warn(`{method} failed: {err}`)
			end
		end
	end
end

local function _LoadModule(Module: ModuleScript): Module
	if ModuleLoader._CachedModules[Module] then
		return ModuleLoader._CachedModules[Module]
	end

	local success, result = pcall(require, Module)

	if not success then
		error(`[ModuleLoader] Failed to load "{Module.Name}": {result}`)
	end

	local mod = result :: Module
	ModuleLoader._CachedModules[Module] = mod
	ModuleLoader._CachedByName[Module.Name] = mod

	if mod.Init and typeof(mod.Init) == "function" then
		table.insert(_InitQueue, mod)
	end
	if mod.Start and typeof(mod.Start) == "function" then
		table.insert(_StartQueue, mod)
	end
	if mod.InitServer and typeof(mod.InitServer) == "function" then
		table.insert(_ServerInitQueue, mod)
	end
	if mod.StartServer and typeof(mod.StartServer) == "function" then
		table.insert(_ServerStartQueue, mod)
	end
	if mod.InitClient and typeof(mod.InitClient) == "function" then
		table.insert(_ClientInitQueue, mod)
	end
	if mod.StartClient and typeof(mod.StartClient) == "function" then
		table.insert(_ClientStartQueue, mod)
	end

	return mod
end

function ModuleLoader:Load(Module: ModuleScript): Module
	return _LoadModule(Module)
end

function ModuleLoader:LoadFromFolder(Folder: Instance, deep: boolean?): { [string]: Module }
	if not Folder then
		Console:Warn("Folder doesn't exist")
		return {}
	end

	local modules: { [string]: Module } = {}
	local children = if deep then Folder:GetDescendants() else Folder:GetChildren()

	for _, child in children do
		if child:IsA("ModuleScript") then
			local success, result = pcall(_LoadModule, child)
			if success then
				modules[child.Name] = result
			else
				Console:Warn(result)
			end
		end
	end

	return modules
end

function ModuleLoader:GetModule(ModuleName: string?): Module?
	if not ModuleName or ModuleName == "" then
		Console:Warn("Empty module name on 'ModuleLoader:GetModule(ModuleName)'")
		return nil
	end

	if not self._Initialized then
		Console:Warn("ModuleLoader isn't initialized yet — call StartServer() or StartClient() first")
		return nil
	end

	local mod = self._CachedByName[ModuleName]
	if not mod then
		Console:Warn(`"{ModuleName}" is not cached`)
		return nil
	end

	return mod
end

function ModuleLoader:LoadUtil(Module: ModuleScript)
	local ModuleRealm = Module:GetAttribute("Realm")
	if not ModuleRealm or ModuleRealm == "" then
		Util_Console:Warn(`Add a Realm attribute to "{Module.Name}"`)
		return
	end

	local success, requiredModule = pcall(require, Module)
	if not success then
		Util_Console:Warn(`Failed to require "{Module.Name}": {requiredModule}`)
		return
	end

	if not (requiredModule :: any).Load then
		return
	end

	if ModuleRealm == "server" then
		if not RunService:IsServer() then
			Util_Console:Warn(`Must be running on server to load "{Module.Name}"`)
			return
		end
		(requiredModule :: any):Load()
	elseif ModuleRealm == "client" then
		if not RunService:IsClient() then
			Util_Console:Warn(`Must be running on client to load "{Module.Name}"`)
			return
		end
		(requiredModule :: any):Load()
	elseif ModuleRealm == "shared" then
		(requiredModule :: any):Load()
	else
		Util_Console:Warn(`Invalid realm "{ModuleRealm}" on "{Module.Name}"`)
	end
end

function ModuleLoader:LoadUtilFolder(Folder: Instance)
	if not Folder then
		Util_Console:Warn("Invalid folder")
		return
	end

	local descendants = Folder:GetDescendants()
	if #descendants == 0 then
		Util_Console:Debug(`{Folder.Name} is empty`)
		return
	end

	for _, des in descendants do
		if not des:IsA("ModuleScript") then
			continue
		end
		self:LoadUtil(des :: ModuleScript)
	end
end

function ModuleLoader:StartServer()
	if not RunService:IsServer() then
		Console:Error("StartServer must be called from the server")
		return Promise.resolve()
	end
	if self._Initialized then
		Console:Warn("Already started")
		return Promise.resolve()
	end
	self._Initialized = true

	local initQ, serverInitQ = _InitQueue, _ServerInitQueue
	local startQ, serverStartQ = _StartQueue, _ServerStartQueue
	_InitQueue, _ServerInitQueue = {}, {}
	_StartQueue, _ServerStartQueue = {}, {}

	return _RunInit({ initQ, serverInitQ }, { "Init", "InitServer" })
		:andThen(function()
			task.spawn(function()
				_RunStart({ startQ, serverStartQ }, { "Start", "StartServer" })
			end)
		end)
		:catch(function(err)
			Console:Warn(`StartServer error: {err}`)
		end)
end

function ModuleLoader:StartClient()
	if not RunService:IsClient() then
		Console:Error("StartClient must be called from the client")
		return Promise.resolve()
	end
	if self._Initialized then
		Console:Warn("Already started")
		return Promise.resolve()
	end
	self._Initialized = true

	local initQ, clientInitQ = _InitQueue, _ClientInitQueue
	local startQ, clientStartQ = _StartQueue, _ClientStartQueue
	_InitQueue, _ClientInitQueue = {}, {}
	_StartQueue, _ClientStartQueue = {}, {}

	return _RunInit({ initQ, clientInitQ }, { "Init", "InitClient" })
		:andThen(function()
			task.spawn(function()
				_RunStart({ startQ, clientStartQ }, { "Start", "StartClient" })
			end)
		end)
		:catch(function(err)
			Console:Warn(`StartClient error: {err}`)
		end)
end

function ModuleLoader:Start()
	if RunService:IsServer() then
		return self:StartServer()
	end
	return self:StartClient()
end

return ModuleLoader
