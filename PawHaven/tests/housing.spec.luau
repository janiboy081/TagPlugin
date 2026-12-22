return {
	["furniture models: every piece has a recipe, fits its box and stays small"] = function(Sim)
		local sim = Sim.new()
		local Builder = sim:Require("Shared.Builders.FurnitureModelBuilder")
		local Furniture = sim:Require("Shared.Config.Furniture")
		local Themes = sim:Require("Shared.Config.HouseThemes")
		local count, problems = 0, {}
		for id, def in Furniture do
			count += 1
			if not Builder.Recipes[id] then
				table.insert(problems, id .. ": no recipe")
			end
			if not table.find(Themes.FurnitureGroups, def.Group) then
				table.insert(problems, id .. ": unknown group " .. def.Group)
			end
			local model = Builder.Build(id)
			local parts, lights = 0, 0
			local min, max = { 1e9, 1e9, 1e9 }, { -1e9, -1e9, -1e9 }
			for _, p in model:GetDescendants() do
				lights += if p:IsA("PointLight") then 1 else 0
				if p:IsA("BasePart") then
					parts += 1
					assert(p.Anchored)
				end
				if p:IsA("BasePart") and p.Name ~= "Root" then
					-- a thin tube around the main axis is what matters for round parts
					local round = p.Shape.Name == "Cylinder" or p.Shape.Name == "Ball" or p:FindFirstChildOfClass("SpecialMesh")
					local h = p.Size / 2
					local cf = p.CFrame
					local r, u, b = cf.RightVector, cf.UpVector, cf.LookVector
					for i, axis in { "X", "Y", "Z" } do
						local reach
						if p.Shape.Name == "Cylinder" then
							reach = math.abs(r[axis]) * h.X + math.sqrt(math.max(0, 1 - r[axis] ^ 2)) * h.Y
						elseif round then
							reach = math.sqrt((r[axis] * h.X) ^ 2 + (u[axis] * h.Y) ^ 2 + (b[axis] * h.Z) ^ 2)
						else
							reach = math.abs(r[axis]) * h.X + math.abs(u[axis]) * h.Y + math.abs(b[axis]) * h.Z
						end
						min[i] = math.min(min[i], cf.Position[axis] - reach)
						max[i] = math.max(max[i], cf.Position[axis] + reach)
					end
				end
			end
			if parts > 20 then
				table.insert(problems, `{id}: {parts} parts`)
			end
			if def.Group == "Licht" and lights == 0 then
				table.insert(problems, id .. ": lamp without light")
			end
			local half = { def.Size.X / 2, def.Size.Y, def.Size.Z / 2 }
			for i, axis in { "X", "Y", "Z" } do
				local low = if i == 2 then 0 else -half[i]
				if min[i] < low - 0.12 or max[i] > half[i] + 0.12 then
					table.insert(problems, string.format("%s: sticks out on %s (%.2f..%.2f, allowed %.2f..%.2f)", id, axis, min[i], max[i], low, half[i]))
				elseif max[i] - min[i] < (half[i] - low) * 0.75 and def.Size[axis] > 1 then
					table.insert(problems, string.format("%s: only fills %.2f of %.2f on %s", id, max[i] - min[i], half[i] - low, axis))
				end
			end
		end
		assert(count >= 60, "only " .. count)
		assert(#problems == 0, "\n" .. table.concat(problems, "\n"))
	end,
}
