--!strict
-- UIKit.ItemCard for an owned pet: level, age, badges for favourite, equipped, neon and mega.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetInfo = require(script.Parent.PetInfo)
local PetMath = require(ReplicatedStorage.Shared.PetMath)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(ReplicatedStorage.Shared.Types)
local UIKit = require(script.Parent.Parent.UIKit)

local PetCard = {}

-- Small rounded label. props: Text, Color, plus TextLabel properties.
function PetCard.Pill(props: { [string]: any }): TextLabel
	local all: { [string]: any } = {
		FontFace = Theme.Fonts.Title,
		TextSize = 13,
		TextColor3 = Theme.Colors.TextOnColor,
		BackgroundTransparency = 0,
		BackgroundColor3 = props.Color or Theme.Colors.Secondary,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		Size = UDim2.fromOffset(80, 22),
	}
	for k, v in props do
		if k ~= "Color" then
			all[k] = v
		end
	end
	local pill = UIKit.Text(all)
	UIKit.Corner(Theme.Corner.Pill).Parent = pill
	return pill
end

function PetCard.Build(pet: Types.PetData, equipped: boolean, props: { [string]: any }, onClick: () -> ()): TextButton
	local level = PetMath.Level(pet.Xp)
	local card = UIKit.ItemCard({
		Id = pet.Id,
		Title = PetInfo.DisplayName(pet),
		Subtitle = if level >= PetMath.MAX_LEVEL then "Ausgewachsen" else `Level {level}`,
		Kind = pet.Kind,
		Age = PetMath.Age(pet.Xp),
		OnClick = onClick,
		Props = props,
	})
	card.Name = "Pet_" .. pet.Uid
	if pet.Favorite then
		PetCard.Pill({
			Name = "Favorite",
			Text = "⭐",
			TextSize = 15,
			Color = Theme.Colors.Surface,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.fromOffset(26, 24),
			ZIndex = 3,
			Parent = card,
		})
	end
	if equipped then
		PetCard.Pill({
			Name = "Equipped",
			Text = "✓ Dabei",
			Color = Theme.Colors.Success,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -62),
			Size = UDim2.fromOffset(74, 20),
			ZIndex = 3,
			Parent = card,
		})
	end
	return card
end

return PetCard
