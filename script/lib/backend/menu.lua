#include "ui/ui_extensions.lua"

MenuAlpha = 0
MenuActive = false

function getSetting(registry)
	return GetFloat("savegame.mod.pwb." .. registry)
end

local function settingUPD(key, value)
    SetBool("savegame.mod.pwb." .. key, value)
    PWB_SETTING[key] = value
end

function server.settingUPD(key, value)
    PWB_SETTING[key] = value
	DebugPrint("server setting " .. key .. " set to " .. value)
end

local function InitBool(key, default, onSV)
    local value = default
    if HasKey("savegame.mod.pwb." .. key) then
        value = GetBool("savegame.mod.pwb." .. key)
    else
        SetBool("savegame.mod.pwb." .. key, default)
    end

    PWB_SETTING[key] = value

	if GetLocalPlayer() == 1 and onSV then
		ServerCall("server.settingUPD", key, value)
	end
end

function client.settingsInit()
    InitBool("shelleject",  true,  false)
    InitBool("dynlights",   true,  false)
	InitBool("penetration", true,  true)
    InitBool("debug",       false, true)
	ApplyDefaultSettings()
	CurrentOptionCategory = 0 -- 0 - Main menu / >= 1 Everything else 
end

function client.settingsTick()
	if PauseMenuButton("PWB2 Settings") then
      	MenuActive = true
      	SetBool("game.ui.hidemods", true)
    end

   	if MenuActive and MenuAlpha == 0.0 then
      	SetValue("MenuAlpha", 1.0, "easeout", 0.3)
	elseif not MenuActive and MenuAlpha == 1.0 then
      	SetValue("MenuAlpha", 0.0, "easein", 0.3)
        SetBool("game.ui.hidemods", false)
   	end
end

function client.settingsDraw()
    if MenuAlpha > 0.0 then
		-- we do now want to draw a cursor
		if LastInputDevice() == UI_DEVICE_GAMEPAD then
			UiSetCursorState(UI_CURSOR_HIDE_AND_LOCK)
		end

		if MenuActive then
			UiMakeInteractive()
			SetBool("game.disablepause", true)
		end

		if InputPressed("menu_cancel") or
		   InputPressed("pause") or
		   (GetBool("game.cursor.enabled") and not UiIsMouseInRect(UiWidth(), UiHeight()) and InputPressed("lmb"))
		   then

			CurrentOptionCategory = 0
			MenuActive = false
		end

		uiMainMenu()
		--[[
		UiPush()
			UiAlign("center middle")
			UiTranslate(UiWidth()/2, 60)

			UiFont("regular.ttf", 27)

			local padding = 40
			local bw = width - 2 * padding
			local bh = 38
			local sep = 20
            local th = UiFontHeight()

			UiColor(0.96, 0.96, 0.96)
			UiButtonImageBox("ui/common/box-outline-fill-6.png", 6, 6, 0.96, 0.96, 0.96, 0.8)

			UiButtonHoverColor(1.0,1.0,0.5,1)

            UiText("Shell ejection", true)
            UiTranslate(0, th)
			if UiTextButton(PWB_SETTING.shelleject, bw, bh) then
                settingUPD("shelleject", not PWB_SETTING.shelleject)
			end
			UiTranslate(0, bh+sep)

            UiText("Dynamic Lights", true)
            UiTranslate(0, th)
			if UiTextButton(PWB_SETTING.dynlights, bw, bh) then
                settingUPD("dynlights", not PWB_SETTING.dynlights)
			end
			UiTranslate(0, bh+sep)

            UiText("Debug", true)
            UiTranslate(0, th)
			if UiTextButton(PWB_SETTING.debug, bw, bh) then
                settingUPD("debug", not PWB_SETTING.debug)
				if GetLocalPlayer() == 1 then
					ServerCall("server.settingUPD", "debug", PWB_SETTING.debug)
				end
			end
			UiTranslate(0, bh+sep)

			UiText("Penetration (host)", true)
            UiTranslate(0, th)
			if UiTextButton(PWB_SETTING.penetration, bw, bh) then
                settingUPD("penetration", not PWB_SETTING.penetration)
				if GetLocalPlayer() == 1 then
					ServerCall("server.settingUPD", "penetration", PWB_SETTING.penetration)
				end
			end
			UiTranslate(0, bh+sep)
			UiTranslate(0, 10)

			if LastInputDevice() == UI_DEVICE_MOUSE or LastInputDevice() == UI_DEVICE_TOUCHSCREEN then
                UiColor(0.96, 0.32, 0.32)
                UiButtonHoverColor(1.0,0.5,0.5,1)
				if UiTextButton("loc@UI_BUTTON_CLOSE", bw, bh) then
					MenuActive = false
				end
			else
				Ui:RegularFont(22)

				UiTranslate(0, 16)
				
			end
		UiPop()]]

        return true
	end

    return false
end

function PrepareSlider(min, max, step, default)
    return {type = "slider", min = min, max = max, step = step, value = default, old_value = default, held = false}
end

function PrepareEmptyInput()
    return {type = "empty", held = false}
end

function PrepareCarouselInput(choices, default)
    return {type = "carousel", choices = choices, current_choice = default, held = false}
end

function PrepareKeybindInput(default)
    return {type = "keybind", setting = false, current_bind = default}
end

function ApplyDefaultSettings()
	local function FindDefault(option, setName)
		if HasKey("savegame.mod.pwb." .. option.registry) then
			option.input[setName] = GetInt("savegame.mod.pwb." .. option.registry)
			--DebugPrint("FOUND VALUE savegame.mod.pwb." .. option.registry .. " " .. option.input[setName])
		else
			SetBool("savegame.mod.pwb." .. option.registry,  option.input[setName])
			--DebugPrint("DID NOT FOUND VALUE savegame.mod.pwb." .. option.registry .. " " .. option.input[setName])
		end
	end

	for _, modpack in ipairs(PWB_ADDONSETTINGS) do
		DebugPrint("PACK NAME: " .. modpack.packname)
		for _, v in ipairs(modpack.options) do
			local type = v.input.type

			if type == "slider" then
				FindDefault(v, "value")
			elseif type == "carousel" then
				FindDefault(v, "current_choice")
            end
		end
	end
end

function uiMainOptions()
    local gap = 12
    local tile_height = 108

    local currentCat = PWB_ADDONSETTINGS[CurrentOptionCategory].options
	local currentCat_Len = #currentCat

    local total_height = (gap + tile_height) * currentCat_Len

    --Held check
    HeldingOption = false
    for i = 1, currentCat_Len do
        local option = currentCat[i]
        if option.input.held then HeldingOption = true end
    end

    UiAlign("left top")
    for i = 1, currentCat_Len do
        local option = currentCat[i]
        UiPush()
            local one_tile = tile_height + gap
            local y = one_tile * (i-1)

            UiTranslate(UiCenter() * 0.25,y + one_tile/2)

            -- UiTranslate(UiCenter() * 0.25,y)

            uiOptionButton(tile_height, option.title, option.input, option.registry)
        UiPop()
    end

    UiPush()
        UiAlign("center middle")

        local h = currentCat_Len <= 3 and (gap + tile_height) * 4 or total_height * 1.25
        -- local h = #currentCat <= 3 and (gap + tile_height) * 5 or total_height * 1.15
        UiTranslate(UiCenter(), h)
        uiCategoryButton(108, "RETURN", 0)
    UiPop()
end

function uiOptionButton(h, title, input, registry)
    UiPush()
        local isSlider = input.type == "slider"

        local w = UiWidth() * 1.1
        UiWindow(w,h)
        -- UiDebugFill(0,1,1,0.15)

        UiPush()
            UiAlign("left top")
            local hover, clicked, held = uiDefaultMouseOverEffects("OptionsCategory"..title, (HeldingOption and isSlider))
            input.held = held
        UiPop()

        --Title
        UiPush()
            UiAlign("left middle")
            UiTranslate(0,UiMiddle())
            if (hover or (held and isSlider)) and not (not held and HeldingOption and isSlider) then
                UiFont("MOD/fnt/HWYGEXPD.ttf",38)
            else
                UiFont("MOD/fnt/HWYGNRRW.ttf",32)
            end
            UiText(title)
        UiPop()

        --Input
        local reg = "savegame.mod.pwb."..registry
        UiPush()
            if input.type ~= "empty" then
                if input.type == "slider" then
                    Slider(input, clicked, hover, held, reg)
                elseif input.type == "carousel" then
                    Carousel(input, clicked, reg)
                end
            end
        UiPop()

        if (hover or held and isSlider) and not (not held and HeldingOption and input.type == "slider") then
            local offset = UiHeight() * 0.38
            local pos = (w/2 + offset)
            local scale = 0.2
            UiColorFilter(1,1,1,0.65)

            --Left
            UiPush()
                UiTranslate(UiCenter() - pos,UiMiddle())
                OrnamentPointer(false, 0, scale)
            UiPop()

            --Right
            UiTranslate(UiCenter() + pos,UiMiddle())
            OrnamentPointer(true, 0, scale)
        end
    UiPop()

    return held
end

function OrnamentPointer(flip, rotate, scale)
    UiPush()
        scale = scale or 1
        rotate = rotate or 0
        local f = flip and -1 or 1

        local size = UiHeight() * 0.75 * scale

        UiAlign("center middle")
        UiScale(f,1)
        UiRotate(rotate)
        UiScale(size/UiGetImageSize("MOD/ui/options/pointer.png"))

        UiImage("MOD/ui/options/pointer.png")
    UiPop()
end

--Me when stealing NOVENA'S own functions from Lockonauts
function uiDefaultMouseOverEffects(name, mute)
    --Check if mouse is within button
    local MouseEnterKey = "level.pwb.menu."..name.."button.mouseenter"
    local MouseLeaveKey = "level.pwb.menu."..name.."button.mouseleft"

    local animate,clicked,held = UiMousePressedInRect(UiWidth(),UiHeight(),name)
    local MouseEntered = GetBool(MouseEnterKey)
    local MouseLeft = GetBool(MouseLeaveKey)
    if animate then
        if not MouseEntered then
            SetBool(MouseEnterKey,true)
            if not mute then
                --UiSound("snd/tap1.ogg", 0.15, randomFloat(0.95, 1.05))
            end
        end
    else
        SetBool(MouseEnterKey,false)
    end

    if not animate then
        if not MouseLeft then
            SetBool(MouseLeaveKey,true)
         	UiSound("tool-select.ogg",2, 0.8)
        end
    else
        SetBool(MouseLeaveKey,false)
    end

    if clicked then
        UiSound("snd/base/empty.ogg", 0.33, randomFloat(0.66, 0.8))
    end

    return animate,clicked,held,MouseEntered,MouseLeft
end

function UiMousePressedInRect(w,h,name)
    local inRect = UiIsMouseInRect(w,h)
    local HoverPress = inRect and InputPressed("lmb")

    local key = "level.pwb.menu.".. name .."hoverhold.pressed"

    local HeldDown = GetBool(key)
    if HoverPress then
        SetBool(key,true)
    end
    if not InputDown("lmb") and HeldDown then
        SetBool(key,false)
    end

    return inRect,HoverPress,HeldDown
end

function Slider(input, click, hover, held, reg)
    UiPush()
        local offset = 24

        UiAlign("right middle")
        UiTranslate(UiWidth() - offset*3,UiMiddle())
        UiWindow(UiWidth() * 0.35, UiHeight())
        -- UiDebugFill(1,1,1,0.25)

        local min = input.min
        local max = input.max
        local value = GetFloat(reg)
        local step = input.step

        --Bar
        UiPush()
            if held then
                -- UiColorFilter(interact_colorFilter,interact_colorFilter,interact_colorFilter,1)

                local mx,_ = UiGetMousePos()
                local clamp = math.clamp(0,mx,UiWidth())

                local mapToValue = map_range(0,UiWidth(),min,max,clamp)
                value = mapToValue
            else
                -- UiColorFilter(hover_colorfilter,hover_colorfilter,hover_colorfilter,1)
            end

            --slider stepping 
            local snapped = math.floor(value / step)
            local newval = snapped * step

            if newval ~= input.old_value then
                --UiSound("snd/tap2.ogg", 0.1, GetRandomFloat(0.9, 1.1))
				UiSound("snd/base/empty.ogg", 0.33, snapped/5)
            end

            input.old_value = newval
            input.value = newval
            SetFloat(reg, input.value)

            local new_range = map_range(min,max,0,UiWidth(),newval)

            --Background
            UiPush()
                UiAlign("center middle")
                UiTranslate(UiCenter(),UiMiddle())

                UiColorFilter(1,1,1,0.25)
                UiRect(UiWidth(),6)
            UiPop()

            --Foreground
            UiPush()
                UiAlign("left middle")
                UiTranslate(0,UiMiddle())

                UiColorFilter(1,1,1,0.8)
                UiRect(new_range,6)
            UiPop()

            UiAlign("center bottom")
            UiTranslate(new_range,UiMiddle() - 12)
            UiScale((24/UiGetImageSize("MOD/ui/options/marker.png")))
            UiImage("MOD/ui/options/marker.png")
        UiPop()

        --Current value
        UiPush()
            UiAlign("center middle")
            UiTranslate(UiWidth() + offset*2.1,UiMiddle())
            UiFont("MOD/fnt/HWYGEXPD.ttf",38)
            UiColorFilter(1,1,1,0.5)
            local text = input.value == 0 and "OFF" or input.value
            UiText(text)
        UiPop()
    UiPop()
end

function Carousel(input, click, reg)
    UiPush()
        UiAlign("right middle")
        UiTranslate(UiWidth(),UiMiddle())
        UiWindow(UiWidth() * 0.25, UiHeight())
        -- UiDebugFill(1,1,1,0.25)
        input.current_choice = GetInt(reg)
        if click then input.current_choice = wrap_range(1, #input.choices + 1, input.current_choice)  SetInt(reg, input.current_choice) end

        UiPush()
            UiAlign("center middle")
            UiTranslate(UiCenter(),UiMiddle())
            UiFont("MOD/fnt/HWYGEXPD.ttf",38)
            if input.current_choice == 1 then UiColorFilter(1,1,1,0.5) end
            local text = input.choices[input.current_choice]
            UiText(text)
        UiPop()

        --State indicators
        UiPush()
            local states = #input.choices
            local gap = 12
            local single_block_size = UiWidth()/states
            local size = single_block_size - gap/2

            UiAlign("center top")
            UiTranslate(single_block_size/2,UiHeight() * 0.75)
            for i = 1, states do
                UiPush()
                    UiTranslate((size + gap/2) * (i-1),0)

                    if i ~= input.current_choice then
                        UiColorFilter(1,1,1,0.25)
                    end 

                    UiRect(size,4)
                UiPop()
            end
        UiPop()
    UiPop()
end

function wrap_range(a1,a2,s)
    if a1 > a2 then
        return wrap_range(a2,a1,s)
    end

    local x = 0
    if s >= 0 then x = a1 else x = a2 end
    return x + s % (a2-a1)
end
function map_range( a1, a2, b1, b2, s ) -- Map number to a new range
    return b1 + (s-a1)*(b2-b1)/(a2-a1)
end

function uiMainMenu()
    UiPush()
        UiWindow(724,UiHeight())
        UiPaddedWindow(82,32,82,32)

        -- UiDebugFill(1,0,0,0.1)

        --Title
        UiPush()
            UiWindow(UiWidth(),92)

            -- UiDebugFill(0,1,0,0.5)

            UiPush()
                UiAlign("center middle")
                UiTranslate(UiCenter(),UiMiddle())

                UiFont("MOD/fnt/HWYGEXPD.ttf", 62)
                local text = CurrentOptionCategory ~= 0 and PWB_ADDONSETTINGS[CurrentOptionCategory].title or "OPTIONS"
                UiText(text)
            UiPop()

            --Decor
            UiAlign("center top")
            UiTranslate(UiCenter(),UiHeight())
            UiColorFilter(1,1,1,0.65)
            OrnamentSeparator(false, 0.75)
        UiPop()

        --Content
        UiPush()
            UiAlign("center bottom")
            UiTranslate(UiCenter(),UiHeight())
            UiWindow(UiWidth(),UiHeight() - 24)

            -- UiDebugFill(0,0,1,0.5)
            UiAlign("center top")

            local gap = 12
            local tile_height = 108

			if CurrentOptionCategory == 0 then
            	local total_height = (gap + tile_height) * #PWB_ADDONSETTINGS
            	UiTranslate(0,UiMiddle() - total_height/2)

                uiMainCategories()
            else
				local total_height = (gap + tile_height) * #PWB_ADDONSETTINGS[CurrentOptionCategory].options
            	UiTranslate(0,UiMiddle() - total_height/2)

                uiMainOptions()
            end
        UiPop()
    UiPop()
end

--- Side bar funcs
function uiMainCategories()
    local gap = 12
    local tile_height = 108

	local cat_Len = #PWB_ADDONSETTINGS
	local total_height = (gap + tile_height) * cat_Len
    for i = 1, cat_Len do
        local option = PWB_ADDONSETTINGS[i]
        UiPush()
            local one_tile = tile_height + gap
            local y = one_tile * (i-1)

            UiTranslate(UiCenter(),y + one_tile/2)

            -- UiTranslate(UiCenter(),y)
            uiCategoryButton(tile_height, option.packname, i)
        UiPop()
    end

	UiPush()
        UiAlign("center middle")

        local h = cat_Len <= 3 and (gap + tile_height) * 4 or total_height * 1.25
        -- local h = cat_Len <= 3 and (gap + tile_height) * 5 or total_height * 1.15
        UiTranslate(UiCenter(), h)
        uiCategoryButton(108, "EXIT", -1)
    UiPop()
end

function UiPaddedWindow(top_padding,right_padding,bottom_padding,left_padding)
    local total_x = left_padding + right_padding
    local total_y = top_padding + bottom_padding

    UiAlign("left top")
    UiTranslate(left_padding,top_padding)
    UiWindow(UiWidth() - total_x,UiHeight() - total_y)
end

function OrnamentSeparator(flip, scale)
    UiPush()
        scale = scale or 1
        local f = flip and -1 or 1

        local size = UiWidth() * 0.75 * scale
        UiScale(1,f)
        UiScale(size/UiGetImageSize("MOD/ui/options/ornament2.png"))
        UiImage("MOD/ui/options/ornament2.png")
    UiPop()
end

function uiCategoryButton(h, title, link)
    UiPush()
        UiWindow(UiWidth(),h)
        --UiDebugFill(0,1,1,0.25)

        UiPush()
            UiAlign("left top")
            local hover, clicked, held = uiDefaultMouseOverEffects("OptionsCategory"..title)
        UiPop()

        if clicked then
			if link >= 0 then
            	CurrentOptionCategory = link
			else
				MenuActive = false
				CurrentOptionCategory = 0
			end
        end

        --Title
        UiPush()
            UiAlign("center middle")
            UiTranslate(UiCenter(),UiMiddle())
            if hover then
                UiFont("MOD/fnt/HWYGEXPD.ttf",38)
            else
                UiFont("MOD/fnt/HWYGNRRW.ttf",32)
            end

            UiText(title)

            local w = UiGetTextSize(title)
        UiPop()

        if hover then
            local offset = UiCenter() * 0.15
            local pos = (w/2 + offset)
            local scale = 0.2
            UiColorFilter(1,1,1,0.65)

            --Left
            UiPush()
                UiTranslate(UiCenter() - pos,UiMiddle())
                OrnamentPointer(false, 0, scale)
            UiPop()

            --Right
            UiTranslate(UiCenter() + pos,UiMiddle())
            OrnamentPointer(true, 0, scale)
        end
    UiPop()
end