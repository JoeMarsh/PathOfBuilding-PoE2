-- Affinities count equipment pieces once per matching modifier tag.
local affinities = LoadModule("Data/Affinities")
local fallback
local function shape(line)
	return line:lower():gsub("%b{}", ""):gsub("%(%-?%d+%.?%d*%-%-?%d+%.?%d*%)", "#"):gsub("%d+%.?%d*", "#")
end

-- A pasted item can lack explicit tags. Only use tags shared by all matching
-- descriptions. Do not guess from a keyword in the text or the item's base.
local function inferTags(line)
	if not fallback then
		fallback = { }
		for _, affix in pairs(data.itemMods.Item) do
			for _, text in ipairs(affix) do
				local key, tags = shape(text), { }
				for _, tag in ipairs(affix.modTags or { }) do
					tags[tag] = true
				end
				if fallback[key] then
					for tag in pairs(tags) do
						if not fallback[key][tag] then
							tags[tag] = nil
						end
					end
				end
				fallback[key] = tags
			end
		end
	end
	return fallback[shape(line)]
end

local function countTags(items)
	local count = { }
	for _, item in pairs(items) do
		if item.type ~= "Jewel" and item.type ~= "Flask" and item.type ~= "Charm" then
			local seen = { }
			for _, key in ipairs({ "implicitModLines", "explicitModLines", "enchantModLines", "runeModLines" }) do
				for _, line in ipairs(item[key] or { }) do
					if item:CheckModLineVariant(line) then
						if line.modTags and #line.modTags > 0 then
							for _, tag in ipairs(line.modTags) do
								seen[tag] = true
							end
						elseif line.line then
							for tag in pairs(inferTags(line.line) or { }) do
								seen[tag] = true
							end
						end
					end
				end
			end
			for tag in pairs(seen) do
				count[tag] = (count[tag] or 0) + 1
			end
		end
	end
	return count
end

return function(env)
	local db = env.itemModDB
	if not db.mods.GrantedAffinity then
		return
	end
	local counts = countTags(env.player.itemList)
	for _, granted in ipairs(db:List(nil, "GrantedAffinity")) do
		local effect = affinities[granted.name]
		if effect then
			local count = math.min(#effect, counts[effect.tag] or 0)
			db.multipliers["Affinity:" .. granted.name] = count
			for i = 1, count do
				local lines = data.describeStats(effect[i], "stat_descriptions")
				for _, line in ipairs(lines) do
					line = line:gsub("%[[^%]|]+|([^%]]+)%]", "%1"):gsub("%[([^%]]+)%]", "%1")
					local list, extra = modLib.parseMod(line)
					if list and not extra then
						for _, m in ipairs(list) do
							db:AddMod(modLib.setSource(copyTable(m), "Affinity:" .. granted.name))
						end
					end
				end
			end
		end
	end
end
