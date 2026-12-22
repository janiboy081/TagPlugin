--!strict
--[[
	Hidden crystals. Every player can collect each one once (data.Flags["secret_" .. id]).
	Ids are saved: never rename or reuse. Position = centre of the crystal in the world.
]]
export type Reward = { Cash: number?, Gems: number?, Items: { [string]: number }? }
export type Secret = { Name: string, Hint: string, Position: Vector3, Reward: Reward }

local Secrets = {}

local v3 = Vector3.new

Secrets.List = {
	stage = { Name = "Bühnenfieber", Hint = "Hinter den Kulissen wartet mehr als nur Applaus.", Position = v3(62, 2.4, -72), Reward = { Cash = 100, Gems = 1 } },
	eggshop = { Name = "Eierschalen-Glanz", Hint = "Schau mal hinter den Eierladen.", Position = v3(-181.5, 2, -34), Reward = { Cash = 100, Gems = 1 } },
	school = { Name = "Streber-Kristall", Hint = "Wer in der hintersten Reihe sitzt, sieht mehr.", Position = v3(-200, 2, -247), Reward = { Cash = 120, Gems = 1 } },
	hospital = { Name = "Gute-Besserung-Stein", Hint = "Frische Luft hinter dem Krankenhaus tut gut.", Position = v3(182, 2, -247), Reward = { Cash = 120, Gems = 1 } },
	playground = { Name = "Rutschenkristall", Hint = "Unter dem Rutschturm ist es schattig.", Position = v3(-34, 2, -226), Reward = { Cash = 120, Gems = 1 } },
	grotto = { Name = "Wasserfall-Träne", Hint = "Im Park rauscht ein Wasserfall. Trau dich hindurch!", Position = v3(-86, 2.6, -424), Reward = { Cash = 250, Gems = 2 } },
	dealership = { Name = "Chromglanz", Hint = "Neue Autos glänzen, alte Reifenstapel auch.", Position = v3(350, 2, -40), Reward = { Cash = 120, Gems = 1 } },
	camping = { Name = "Lagerfeuer-Funke", Hint = "Der Wohnwagen verdeckt etwas.", Position = v3(-506, 2, -398), Reward = { Cash = 150, Gems = 1 } },
	clearing = { Name = "Feenherz", Hint = "Folge im Flüsterwald den leuchtenden Pilzen.", Position = v3(-504, 3.4, -150), Reward = { Cash = 300, Gems = 3 } },
	hollow_tree = { Name = "Flüsterkern", Hint = "Der älteste Baum im Wald ist innen hohl.", Position = v3(-420, 2.2, 14), Reward = { Cash = 200, Gems = 2 } },
	lighthouse = { Name = "Leuchtfeuer-Splitter", Hint = "Ganz oben auf dem Leuchtturm sieht man weit.", Position = v3(270, 34.4, 459), Reward = { Cash = 300, Gems = 3 } },
	island = { Name = "Piratenschatz", Hint = "Jenseits des Stegs liegt eine Insel im Meer.", Position = v3(-186, 8, 634), Reward = { Cash = 500, Gems = 4, Items = { gift_big = 1 } } },
	cave_heart = { Name = "Herz des Berges", Hint = "In der Kristallhöhle funkelt das größte Licht.", Position = v3(446, 3, -412), Reward = { Cash = 250, Gems = 2 } },
	cave_niche = { Name = "Drachenauge", Hint = "Die Höhle hat eine dunkle Nische im Osten.", Position = v3(502, 3, -384), Reward = { Cash = 250, Gems = 2 } },
	barn = { Name = "Heuhaufen-Nadel", Hint = "Eine Nadel im Heuhaufen? Etwas viel Besseres!", Position = v3(505, 2, -167), Reward = { Cash = 150, Gems = 1 } },
	stargazer = { Name = "Sternensplitter", Hint = "Ein Hügel im Südwesten ist den Sternen am nächsten.", Position = v3(-520, 29.6, 320), Reward = { Cash = 400, Gems = 4 } },
} :: { [string]: Secret }

Secrets.AllReward = { Cash = 5000, Gems = 50, Items = { gift_big = 3 } } :: Reward

function Secrets.Flag(id: string): string
	return "secret_" .. id
end
Secrets.AllFlag = "secret_all"

return Secrets
