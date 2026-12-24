-- Loads weapon packs and contains utils pertaining to loading their assets

--[[-----------------------------------------------------------------------------------------
-- DOCUMENTATION:

Looks for mods with the file MOD/script/PWB2_Definitions.lua
uses the table in PWB2_Definitions.lua to find the relevant scripts of the mod using prestructured
locations (ents, wpns folders)

Loads the code and then gives each entity, weapon and MODID_ variable the modID value

- Weapons are given modID through the class prefix 'C_'
- Entities are given modID through the class prefix 'E_'
- Files are given modID through a variable with prefix 'MODID_'

Actual weapon engine registration is done by the pack itself in main.lua (automatically)
--------------------------------------------------------------------------------------------]]

-- loads modpath/pathfilestructure
function LoadSoundExternal(modID, path, nominalDistance)
    nominalDistance = nominalDistance and nominalDistance or 10
    return LoadSound('RAW:' .. GetString(string.format('mods.available.%s.path', modID)) .. '/' .. path, nominalDistance)
end

function LoadPathExternal(modID, path)
    return 'RAW:' .. GetString(string.format('mods.available.%s.path', modID)) .. '/' .. path
end

function LoadSpriteExternal(modID, path)
    return LoadSprite('RAW:' .. GetString(string.format('mods.available.%s.path', modID)) .. '/' .. path)
end

function LoadXML_External(file, modID)
	local fileNew = string.gsub(file, 'MOD/', 'RAW:' .. GetString(string.format('mods.available.%s.path', modID)) .. '/')
	return fileNew
end

local TYPE_NONE = 0
local TYPE_WEAPON = 1
local TYPE_ENTITY = 2

PWB_BASEWEAPEXTENSIONS = {}

-- Separate this to remove unreadable nesting
function initPWB2Mod(modID)
    local mod_active = GetBool(string.format('mods.available.%s.active', modID))
    if not mod_active then return end

    local mod_root = GetString(string.format('mods.available.%s.path', modID))
    local mod_PWB2root = mod_root .. '/script/PWB2_Definitions.lua'

    local unloadedDefs = loadfile(mod_PWB2root)
    if not unloadedDefs then return end

    local loadedDefs = pcall(unloadedDefs)
    if not loadedDefs then return end

    local ok_defs, definitions = pcall(GetModDefinitions)
    if not ok_defs then return end

    local ok_options, options = pcall(GetModOptions)
    if ok_options then loadPWB2Settings(options) end

    FREE(GetModDefinitions) -- free it for next mod

    FREE(GetModOptions) -- free it for next mod (doesn't actually work)
    GetModOptions = function() return nil end

    -- go through the addons files and load weapons, entities and utils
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
        local extensionChunk = loadfile(mod_root .. "/script/" .. definitions.wpnExtension[j] .. ".lua")
        if extensionChunk then
            table.insert(PWB_BASEWEAPEXTENSIONS, extensionChunk)
        end
    end
end

function initPWB2Mods()
	local modIDs = ListKeys("mods.available")

    for i=1, #modIDs do
        initPWB2Mod(modIDs[i])
    end

    local PWB2_SETTINGS = {
        packname = "PWB2 Base",
        options = {
            {
                title = "Shell Ejection",
                input = PrepareCarouselInput({"ON","OFF"}, 1),
                registry = "shelleject",
            },
            {
                title = "Shell Lifetime",
                input = PrepareSlider(0, 30, 0.5, 2.5),
                registry = "shelllife",
            },
            {
                title = "Dynamic Lights",
                input = PrepareCarouselInput({"ON","OFF"}, 1),
                registry = "dynlights",
            },
        }
    }

    table.insert(PWB_ADDONSETTINGS, 1, PWB2_SETTINGS)
end

function initBaseWeapExtensions()
    for i = 1, #PWB_BASEWEAPEXTENSIONS do
        local env = setmetatable({}, {__index = _G, __newindex = _G})

        setfenv(PWB_BASEWEAPEXTENSIONS[i], env)

        pcall(PWB_BASEWEAPEXTENSIONS[i])
    end

    FREE(PWB_BASEWEAPEXTENSIONS)
end

function loadPWB2Settings(options)
    if options then
        table.insert(PWB_ADDONSETTINGS, options)
    end
end

function loadPWB2DefinitionsGroup(path, modID, group, group_type)
    for i=1, #group do
        loadPWB2File(path .. group[i], group_type, modID)
    end
end

function loadPWB2File(path, group_type, modID)
    local unloadedFile, error_message = loadfile(path .. ".lua")
    if not unloadedFile then error(error_message) return end

    local env = setmetatable({}, {__index = _G, __newindex = _G})

    setfenv(unloadedFile, env)
    local FileLoaded, error_message2 = pcall(unloadedFile)
    if not FileLoaded then error(error_message2) return end

    -- Pass modID to classes and variables

    local prefix = nil
    if group_type == TYPE_WEAPON then
        prefix = "C_"
    elseif group_type == TYPE_ENTITY then
        prefix = "E_"
    else
        prefix = "MODID_"

        for k, v in pairs(_G) do
            if type(k) == "string" and type(v) == "string" and #v < #prefix and string.sub(k, 1, #prefix) == prefix then
                _G[k] = modID
            end
        end

        return
    end

    for k, v in pairs(_G) do
        if type(k) == "string" and type(v) == "table" and string.sub(k, 1, #prefix) == prefix then
            if type(v.modID) ~= "string" then
                v.modID = modID
            end
        end
    end
end