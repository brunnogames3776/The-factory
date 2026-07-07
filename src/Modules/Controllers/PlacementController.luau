local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local PlacementUtils = require(ReplicatedStorage.Modules.Utils.PlacementUtils)

local player = Players.LocalPlayer

local PlacementController = {
	trove = Trove.new(),
}

local CurrentPos
local parts = {}

local SMOOTH_TIME = 0.05

function PlacementController.Init()
	local part = Instance.new("Part")
	part.Name = "TP"
	part.Position = Vector3.new(0, 0, 0)
	part.Size = Vector3.new(4, 4, 4)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 0.7
	part.Parent = workspace

	local currentPos = part.Position

	PlacementController.trove:Connect(RunService.RenderStepped, function(dt)
		local mouse = player:GetMouse()
		local hit = mouse.Hit.Position

		local targetPos = PlacementUtils:AjustVector(hit)

		local alpha = 1 - math.exp(-dt / SMOOTH_TIME)
		currentPos = currentPos:Lerp(targetPos, alpha)

		part.Position = currentPos
		CurrentPos = targetPos
	end)

	ContextActionService:BindAction("PlaceBuilding", function(actionName: string, inputState: Enum.UserInputState)
		if inputState ~= Enum.UserInputState.Begin then
			return
		end
		print("click")
		local npart = Instance.new("Part")
		npart.Name = tostring(math.random(math.huge, math.huge))
		npart.Size = Vector3.new(4, 4, 4)
		npart.Position = CurrentPos
		npart.Anchored = true
		npart.Parent = workspace.Builds

		parts[npart.Name] = npart
	end, false, Enum.UserInputType.MouseButton1)
end

return PlacementController
