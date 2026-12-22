--!strict
-- Last act of hatching and fusion: the pet in front of rarity rays, name field and buttons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local PetActions = require(Client.UI.Pet.PetActions)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local PetModelBuilder = require(Shared.Builders.PetModelBuilder)
local PetRules = require(Shared.PetRules)
local SoundController = require(Client.Controllers.SoundController)
local Stage = require(script.Parent.Stage)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)

local CENTER = Vector2.new(0.5, 0.5)

local Reveal = {}

-- Builds the reveal. onDone runs once after the player pressed a button.
function Reveal.Show(stage: Stage.Stage, pet: Types.PetData, title: string, isNew: boolean, onDone: () -> ())
	local rarity = PetInfo.Rarity(pet.Id)
	local color = if pet.Kind == "Normal" then rarity.Color else PetInfo.KindColors[pet.Kind]
	stage.Rays(color, rarity.Rank)
	SoundController.Play("Reward")
	if rarity.Rank >= 4 then
		for i = 1, 24 do
			local angle = i / 24 * math.pi * 2
			stage.Particles.Emit({ Shape = "Text", Text = "✦", Color = color:Lerp(Color3.new(1, 1, 1), 0.4), Width = 24, X = math.cos(angle) * 120, Y = math.sin(angle) * 120, VX = math.cos(angle) * 260, VY = math.sin(angle) * 260, Drag = 1.2, Spin = 120, Life = 1.8 })
		end
	end

	-- 3D: grows with a bounce, then turns slowly
	local model = PetModelBuilder.Build(pet.Id, pet.Kind, PetMath.Age(pet.Xp))
	local box, size = model:GetBoundingBox()
	local relative = box:Inverse() * model:GetPivot()
	model.Parent = stage.View
	local radius = math.max(size.Magnitude / 2, 0.5)
	local time = 0
	stage.Add(function(dt)
		time += dt
		local grow = math.min(1, time / 0.5)
		local bounce = 1 + 2.2 * (grow - 1) ^ 3 + 1.2 * (grow - 1) ^ 2 -- easeOutBack
		-- a small scale is a large camera distance: no need to resize the parts every frame
		stage.Frame(Vector3.zero, radius * 1.12 / math.max(0.05, bounce))
		model:PivotTo(CFrame.Angles(0, math.sin(time * 0.8) * 0.75, 0) * relative)
	end)

	local function label(props: { [string]: any }): TextLabel
		props.AnchorPoint = CENTER
		props.TextXAlignment = Enum.TextXAlignment.Center
		props.TextColor3 = props.TextColor3 or Theme.Colors.TextOnColor
		props.TextWrapped = false
		props.ZIndex = 6
		props.Parent = stage.Root
		return UIKit.Text(props)
	end
	label({ Name = "RevealTitle", Style = "Title", Text = title, Position = UDim2.new(0.5, 0, 0.5, -294), Size = UDim2.fromOffset(700, 40) })
	label({
		Name = "Species",
		Text = PetRules.SpeciesName(pet.Id, pet.Kind),
		FontFace = Theme.Fonts.Title,
		TextSize = 38,
		Position = UDim2.new(0.5, 0, 0.5, 146),
		Size = UDim2.fromOffset(700, 44),
	})
	PetCard.Pill({ Name = "Rarity", Text = rarity.Name, TextSize = 16, Color = rarity.Color, AnchorPoint = CENTER, Position = UDim2.new(0.5, 0, 0.5, 184), Size = UDim2.fromOffset(150, 28), ZIndex = 6, Parent = stage.Root })
	if isNew then
		local badge = PetCard.Pill({ Name = "New", Text = "NEU!", TextSize = 24, Color = Theme.Colors.Primary, AnchorPoint = CENTER, Position = UDim2.new(0.5, 190, 0.5, -210), Size = UDim2.fromOffset(100, 42), Rotation = 12, ZIndex = 7, Parent = stage.Root })
		local scale = UIKit.New("UIScale", { Scale = 0, Parent = badge })
		UIKit.Tween(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.35), { Scale = 1 })
	end

	local nameBox = UIKit.TextInput({
		Name = "PetName",
		PlaceholderText = "✏️ Gib deinem Tier einen Namen",
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = CENTER,
		Position = UDim2.new(0.5, 0, 0.5, 230),
		Size = UDim2.fromOffset(360, 46),
		ZIndex = 6,
		Parent = stage.Root,
	})
	local finished = false
	local busy = false
	local function finish(equip: boolean)
		if finished or busy then
			return
		end
		busy = true
		local name = (nameBox.Text:match("^%s*(.-)%s*$") or ""):sub(1, 60)
		local ok = true
		if name ~= "" then
			ok = Toast.Call("Pet_Rename", pet.Uid, name)
		end
		if ok and equip then
			ok = PetActions.Equip(pet.Uid)
		end
		busy = false
		if ok then
			finished = true
			onDone()
		end
	end
	local equipped = ClientData.Get().EquippedPets[pet.Uid] == true
	if not equipped then
		UIKit.Button({
			Name = "RevealEquip",
			Text = "🐾 Ausrüsten",
			Color = Theme.Colors.Success,
			AnchorPoint = CENTER,
			Position = UDim2.new(0.5, -98, 0.5, 288),
			Size = UDim2.fromOffset(186, 50),
			ZIndex = 6,
			Parent = stage.Root,
			OnClick = function()
				finish(true)
			end,
		})
	end
	UIKit.Button({
		Name = "RevealDone",
		Text = "Weiter",
		Color = Theme.Colors.Secondary,
		AnchorPoint = CENTER,
		Position = UDim2.new(0.5, if equipped then 0 else 98, 0.5, 288),
		Size = UDim2.fromOffset(186, 50),
		ZIndex = 6,
		Parent = stage.Root,
		OnClick = function()
			finish(false)
		end,
	})
end

return Reveal
