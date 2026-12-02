-- Loads weapon packs

--[[-----------------------------------------------------------------------------------------
-- DOCUMENTATION:

Looks for mods with the file MOD/script/PWB2_Definitions.lua
uses the table in PWB2_Definitions.lua to find the relevant scripts of the mod using prestructured
locations (ents, wpns folders)

Loads the code and then gives each entity, weapon and special variable the modID value

- Weapons are given modID through the class prefix 'C_'
- Entities are given modID through the class prefix 'E_'
- Special variables are wherever the path is needed and are assigned using the prefix 'MODID_' and given the ID of the file it is in
  SPECIAL VAR MUST BE A GLOBAL VAR DEFINED AS A BLANK STRING

Actual weapon engine registration is done by the pack itself in main.lua (automatically)
--------------------------------------------------------------------------------------------]]


local TYPE_NONE = 0
local TYPE_WEAPON = 1
local TYPE_ENTITY = 2

PWB_BASEWEAPEXTENSIONS = {}

function initPWB2Mods()
	local modIDs = ListKeys("mods.available")

    for i=1, #modIDs do
        local modID = modIDs[i]

        local mod_active = GetBool(string.format('mods.available.%s.active', modID))
        if mod_active then
            local mod_root = GetString(string.format('mods.available.%s.path', modID))
            local mod_PWB2root = mod_root .. '/script/PWB2_Definitions.lua'

            local chunk, error_message = loadfile(mod_PWB2root)
            if chunk then
                local ok, message = pcall(chunk)

                if ok then
                    local definitions = GetModDefinitions()
                    GetModDefinitions = nil -- free it for next mod

                    -- go through the addons files and load weapons, entitys and utils
                    loadPWB2DefinitionsGroup(mod_root .. "/script/",      modID, definitions.util,     TYPE_NONE)

                    for j=1, #definitions.ticks do
                        PWB_ADDONTICKSAMOUNT = PWB_ADDONTICKSAMOUNT + 1
                        table.insert(PWB_ADDONTICKS, definitions.ticks[j])
                    end

                    for j=1, #definitions.updates do
                        PWB_ADDONUPDSAMOUNT = PWB_ADDONUPDSAMOUNT + 1
                        table.insert(PWB_ADDONUPDS, definitions.updates[j])
                    end

                    loadPWB2DefinitionsGroup(mod_root .. "/script/wpns/", modID, definitions.wpns,     TYPE_WEAPON)
                    loadPWB2DefinitionsGroup(mod_root .. "/script/wpns/", modID, definitions.wpnUtil,  TYPE_NONE)
                    loadPWB2DefinitionsGroup(mod_root .. "/script/ents/", modID, definitions.ents,     TYPE_ENTITY)

                    for j=1, #definitions.wpnExtension do
                        local chunk, error_message = loadfile(mod_root .. "/script/" .. definitions.wpnExtension[j] .. ".lua")
                        if chunk then
                            table.insert(PWB_BASEWEAPEXTENSIONS, chunk)
                        end
                    end

                end
            end
        end
	end
end

function initBaseWeapExtensions()
    for i = 1, #PWB_BASEWEAPEXTENSIONS do
        local env = setmetatable({}, {__index = _G, __newindex = _G})

        setfenv(PWB_BASEWEAPEXTENSIONS[i], env)

        local ok, message = pcall(PWB_BASEWEAPEXTENSIONS[i])
    end

    FREE(PWB_BASEWEAPEXTENSIONS)
end

function loadPWB2DefinitionsGroup(path, modID, group, group_type)
    for i=1, #group do
        loadPWB2File(path .. group[i], group_type, modID)
    end
end

function loadPWB2File(path, group_type, modID)
    local chunk, error_message = loadfile(path .. ".lua")

    if chunk then
        local env = setmetatable({}, {__index = _G, __newindex = _G})

        setfenv(chunk, env)
        local ok, message = pcall(chunk)

        --DebugPrint(path .. string.format('%s, %s', ok and ' OK' or ' BAD', message or ''))

        if ok then
            -- Give the assigned modID

            local prefix = nil
            if group_type == TYPE_WEAPON then
                prefix = "C_"
            elseif group_type == TYPE_ENTITY then
                prefix = "E_"
            else
                prefix = "MODID_"

                for k, v in pairs(_G) do
                    if type(k) == "string" and type(v) == "string" and #string <= 1 and string.sub(k, 1, #prefix) == prefix then
                        v = modID
                    end
                end
            end

            for k, v in pairs(_G) do
                if type(k) == "string" and type(v) == "table" and string.sub(k, 1, #prefix) == prefix then
                    if type(v.modID) ~= "string" then
                        v.modID = modID
                    end
                end
            end
        end
    else
        error(error_message)
    end
end