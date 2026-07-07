local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ModuleLoader = require(ReplicatedStorage.Modules.ModuleLoader)
local Services = ServerScriptService.Services
local Utils = ReplicatedStorage.Modules.Utils

ModuleLoader:LoadUtilFolder(Utils)
ModuleLoader:LoadFromFolder(Services, true)

ModuleLoader:Start()
