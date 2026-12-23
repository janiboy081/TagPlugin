--!strict
-- Tricks a pet can perform. The visible action is "Trick_" .. Id (attribute Action in PetState).
export type Trick = {
	Id: string,
	Name: string,
	Icon: string,
	MinAge: number, -- age stage 1..6 (PetMath.Ages)
	Duration: number, -- seconds until the pet follows again
}

local Tricks = {}

Tricks.List = {
	{ Id = "sit", Name = "Sitz", Icon = "🐾", MinAge = 1, Duration = 5 },
	{ Id = "jump", Name = "Hüpfen", Icon = "⬆️", MinAge = 2, Duration = 3 },
	{ Id = "spin", Name = "Drehung", Icon = "🌀", MinAge = 3, Duration = 3 },
	{ Id = "roll", Name = "Rolle", Icon = "🤸", MinAge = 4, Duration = 3 },
	{ Id = "dance", Name = "Tanzen", Icon = "🎵", MinAge = 5, Duration = 6 },
} :: { Trick }

Tricks.ById = {} :: { [string]: Trick }
for _, trick in Tricks.List do
	Tricks.ById[trick.Id] = trick
end

function Tricks.Action(trickId: string): string
	return "Trick_" .. trickId
end

return Tricks
