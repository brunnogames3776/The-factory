local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ModuleLoader = require(ReplicatedStorage.Modules.ModuleLoader)
local Controllers = ReplicatedStorage.Modules.Controllers
local Utils = ReplicatedStorage.Modules.Utils

ModuleLoader:LoadUtilFolder(Utils)
ModuleLoader:LoadFromFolder(Controllers, true)

ModuleLoader:Start()
