--!strict
-- Emote wheel. Animations are the names known by Roblox' default Animate script (no uploaded assets needed).
export type Emote = { Id: string, Name: string, Icon: string }

local Emotes = {}

Emotes.Animations = {
	{ Id = "wave", Name = "Winken", Icon = "👋" },
	{ Id = "cheer", Name = "Jubeln", Icon = "🙌" },
	{ Id = "laugh", Name = "Lachen", Icon = "😂" },
	{ Id = "point", Name = "Zeigen", Icon = "👉" },
	{ Id = "dance", Name = "Tanz 1", Icon = "💃" },
	{ Id = "dance2", Name = "Tanz 2", Icon = "🕺" },
	{ Id = "dance3", Name = "Tanz 3", Icon = "🪩" },
} :: { Emote }

Emotes.Emojis = {
	{ Id = "happy", Name = "Froh", Icon = "😊" },
	{ Id = "love", Name = "Herz", Icon = "❤️" },
	{ Id = "wow", Name = "Wow", Icon = "🤩" },
	{ Id = "thanks", Name = "Danke", Icon = "🙏" },
	{ Id = "sad", Name = "Traurig", Icon = "😢" },
	{ Id = "question", Name = "Frage", Icon = "❓" },
	{ Id = "paw", Name = "Pfote", Icon = "🐾" },
	{ Id = "trade", Name = "Handeln?", Icon = "🤝" },
} :: { Emote }

Emotes.BubbleSeconds = 4
Emotes.BubbleRange = 120 -- studs in which other players see a bubble

function Emotes.Find(list: { Emote }, id: string): Emote?
	for _, emote in list do
		if emote.Id == id then
			return emote
		end
	end
	return nil
end

return Emotes
