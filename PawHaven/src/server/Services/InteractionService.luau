--!strict
--[[
	Turns parts tagged "Interact" into ProximityPrompts and routes them to handlers.
	Attributes: InteractType (handler key), InteractId (string), PromptText?, ObjectText?, HoldTime?, Range?
	The distance is checked again on the server because exploiters can fire prompts from anywhere.
]]
local CollectionService = game:GetService("CollectionService")
local NotifyService = require(script.Parent.NotifyService)

export type Handler = (player: Player, part: BasePart, id: string) -> ()

local DEFAULT_RANGE = 12
local COOLDOWN = 0.3

local InteractionService = {}
local handlers: { [string]: Handler } = {}
local lastUse: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

function InteractionService.Register(interactType: string, handler: Handler)
	assert(handlers[interactType] == nil, "duplicate interaction type " .. interactType)
	handlers[interactType] = handler
end

function InteractionService._trigger(player: Player, part: BasePart)
	local now = os.clock()
	if now - (lastUse[player] or 0) < COOLDOWN then
		return
	end
	lastUse[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local range = (part:GetAttribute("Range") :: number?) or DEFAULT_RANGE
	if not root or (root.Position - part.Position).Magnitude > range + part.Size.Magnitude / 2 + 6 then
		return
	end
	local interactType = part:GetAttribute("InteractType") :: string?
	local handler = interactType and handlers[interactType]
	if handler then
		handler(player, part, (part:GetAttribute("InteractId") :: string?) or "")
	else
		warn("[Interaction] no handler for", interactType, part:GetFullName())
	end
end

local function setup(instance: Instance)
	if not instance:IsA("BasePart") or instance:FindFirstChild("InteractPrompt") then
		return
	end
	local part = instance :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "InteractPrompt"
	prompt.ActionText = (part:GetAttribute("PromptText") :: string?) or "Benutzen"
	prompt.ObjectText = (part:GetAttribute("ObjectText") :: string?) or ""
	prompt.HoldDuration = (part:GetAttribute("HoldTime") :: number?) or 0
	prompt.MaxActivationDistance = (part:GetAttribute("Range") :: number?) or DEFAULT_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		InteractionService._trigger(player, part)
	end)
end

function InteractionService.Init()
	-- "Menu": opens the client menu named by InteractId
	InteractionService.Register("Menu", function(player, _, id)
		NotifyService.OpenMenu(player, id)
	end)
end

function InteractionService.Start()
	CollectionService:GetInstanceAddedSignal("Interact"):Connect(setup)
	for _, instance in CollectionService:GetTagged("Interact") do
		setup(instance)
	end
end

return InteractionService
