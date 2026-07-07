local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataService = require(ReplicatedStorage.Packages.DataService).server
local Template = require(script.Parent.Template)

DataService:init({
	template = Template,
})
