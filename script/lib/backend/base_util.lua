-- Finds weapon classes based on their 'C_' (CLASS_) prefix
function loadWeaponClasses()
	local prefix = "C_"
	local classes = {}

	for k, v in pairs(_G) do
		if type(k) == "string" and type(v) == "table" and string.sub(k, 1, #prefix) == prefix then
			if not v.toolPos or v.toolPos == -1 then
				table.insert(classes, v)
			else
				if not classes[v.toolPos] then
					classes[v.toolPos] = v
				else
					table.insert(classes, v.toolPos, v)
				end
			end
		end
	end

	return classes
end

-- Finds entity classes based on their 'E_' (CLASS_) prefix
function loadEntityClasses()
	local prefix = "E_"
	local classes = {}

	for k, v in pairs(_G) do
		if type(k) == "string" and type(v) == "table" and string.sub(k, 1, #prefix) == prefix then
			table.insert(classes, v)
		end
	end

	return classes
end

function loadExternalXML(file, path)
	local fileNew = string.gsub(file, 'MOD/', path)
	return fileNew
end

-- FREE: deletes inputted object (only works on functions/tables)
function FREE(obj)
	obj = nil
end

function PrecacheSFX(self)
	local precachedSounds = {}
	local soundsLoaded = 0

	for _, sounddata in ipairs(self:Sounds()) do
		-- Check if it is a Teardown sound, else use weapon mod's sound
		local prefix = ""

		-- External pack
		if not sounddata[5] then
			prefix = 'RAW:' .. GetString(string.format('mods.available.%s.path', self.modID)) .. '/'
		end

		-- PWB2 base sounds
		if string.sub(sounddata[1], 1, 5) == 'base/' then
			prefix = 'MOD/'
		end

		-- Distance defaults to 10 on SV + CL
		sounddata[6] = sounddata[6] and sounddata[6] or 10

		-- Set the index
		sounddata[3] = sounddata[3] and sounddata[3] or (soundsLoaded + 1)
		--DebugPrint(prefix .. 'snd/' .. sounddata[1])
		if server and sounddata[2] == "sv" then
            soundsLoaded = soundsLoaded + 1

			if sounddata[4] and sounddata[4] == true then
                precachedSounds[sounddata[3]] = LoadLoop(prefix .. 'snd/' .. sounddata[1], sounddata[6])
            else
                precachedSounds[sounddata[3]] = LoadSound(prefix .. 'snd/' .. sounddata[1], sounddata[6])
            end
		elseif client and sounddata[2] == "cl" then
            soundsLoaded = soundsLoaded + 1

            if sounddata[4] and sounddata[4] == true then
                precachedSounds[sounddata[3]] = LoadLoop(prefix .. 'snd/' .. sounddata[1], sounddata[6])
            else
                precachedSounds[sounddata[3]] = LoadSound(prefix .. 'snd/' .. sounddata[1], sounddata[6])
            end
		end
	end

	self.snds = precachedSounds
end