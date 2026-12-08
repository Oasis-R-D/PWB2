--===============================================================================================
-- 	   weapon function defaults. Override functions here in child classes to make new guns!
-- 		   					    (see README.md for more info)
--
-- override the functions in this file instead of overwriting unless you know what you're doing!
--===============================================================================================

baseWeap = {}

-----------------------------------------------------------
-- Static values for this specific weapon.
--
---These are shared for all instances of
-- the class and they don't need redefined
-- for a weapon if using the baseWeap value.
--
-- Weapons can define their own
-- custom static values if needed.
-----------------------------------------------------------
baseWeap.model	   = "mdl.xml"  -- XML model file, from "MOD/models/xml/"
baseWeap.casingOrg = Vec(0,0,0) -- Where casings are ejected (if needed)

baseWeap.toolID   = "basetool"		 -- Lowercase and no spaces (KEEP UNIQUE)
baseWeap.toolName = "PWB2 Base Tool" -- shown in killfeed
baseWeap.toolSlot = 0
baseWeap.toolPos  = -1 				 -- placement in the hud column

baseWeap.ammoLoadedMax 	  = WEAPON_NOCLIP			-- Max clip 	 	-- -1 for no clip (pulls from reserve)
baseWeap.ammoAltLoadedMax = 0 						-- Max alt clip 	-- -1 for no clip (pulls from reserve)
baseWeap.ammoPickupSize	  = baseWeap.ammoLoadedMax	-- Defaults to full mag
baseWeap.dmg_world		  = 0						-- Size of hole in meters
baseWeap.dmg_plyr		  = 0						-- 0.0-1.0  

baseWeap.flags = addFlags(0, FWPN_NONE)	-- Weapon flags
baseWeap.snds  = 0 -- Prechached SFX list, set on INIT

baseWeap.recoilPosDecay  = 0.5 -- multiplier for recoil pos decay. Lower is slower, higher is faster
baseWeap.recoilAngSpring = 65  -- bigger number increases the speed at which the angle corrects
baseWeap.recoilAngDamp	 = 9   -- bigger number makes the response more damped, smaller is less damped
							   -- currently the system will overshoot, with larger damping values it won't

-- Table of keyframed weapon animations
-- Override this inside of a anim file in wpns/anims
-- See base pack animations for details
baseWeap.anims = {}

-- Mod ID of the weapon (automatically set)
-- Used for loading model and sounds
baseWeap.modID = 0

-----------------------------------------------------------
-- Values that ALL weapons share/use
-- override initVars() to add variables
-- add 'baseWeap.initVars(self, owner)'
-- at the beginning if overriding vars at the end otherwise
--
-- This is called on player death to reset vars,
-- Check if a variable already exists before setting
-- if you don't want it reset.
-----------------------------------------------------------
function baseWeap:initVars(owner)
	if client then
		-- can be used for shotgun pumpping, bolt cycling
		-- or any post firing stuff really
		self.pumpTime           = 0

		-- used for shotgun reload interrupting
		self.specialReload      = 0

		-- True when gun's reserve is empty
		-- Use to check if gun should fire
		-- Use alongside ammoLoaded.
		self.firedOnEmpty       = false

		-- current magazine amount
		self.ammoLoaded         = self.ammoLoadedMax

		-- total alt ammo
		self.ammoAltTotal      	= self.ammoAltLoadedMax

		self.inReload           = false

		-- True when the gun is allowed to
		-- play empty sounds. Reset it in Idle()
		self.playEmptySound		= true

		self.recoilPos 			= Vec()

		-- Better than calling IsPlayerLocal()
		-- every time needed
		self.isLocal 			= false

		if IsPlayerLocal(owner) then
			self.isLocal 		= true

			self.recoilAng 		= Vec()
			self.recoilAngVel 	= Vec()

			self.idleCycleTime  = 0
			self.idleCycleScale = 1

			-- Which animation is playing and which frame of animation are we on?
			self.animIndex		= 0
			self.animFrame		= 0
		end
	end

	if server or (client and self.isLocal == true) then
		-- used for server networking
		self.inPrimary 		= false
		self.inSecondary 	= false

		-- list of currently playing following sounds
		self.followingSNDS 	= {}
	end

	-- total ammo
	self.ammoTotal			= 0

	-- compare against GetTime()
	self.nextFire           = 0
	self.nextAltFire        = 0

	-- time creep vars
	-- last shot's calculated delay
	self.prevPrimFireDelay  = -1
	-- time of last shot, resets when primary attack is released
	self.lastShotInHoldTime = 0

	-- time used for running code in Idle()
	self.timeWeaponIdle		= 0

	-- true when the weapon isn't equipped
	self.holstered			= true

	-- which player owns this instance
	self.owner				= owner

	-- Muzzle position
	self.muzzleTrans		= Vec()

	-- Eye position
	self.eyeTrans			= Transform()
end

--=========================================================================
-- Init funcs
--=========================================================================

function baseWeap:init_sv(wpnSlot)
	PrecacheSFX(self)

	self.weaponSlot	= wpnSlot

	-- Delete the raw sounds now that they are uneeded
	FREE(self.init_sv)
	FREE(self.Sounds)
	FREE(self.tickPlayer_cl)
end
-- What sprite to use, override muzzleFlash (or make your own func) if you want totally custom effects
-- Use LoadSpriteExternal(self.modID, path) to load modded sprites
function baseWeap:GetMuzzleFlashSprite()
	baseWeap.flashSPR = LoadSprite("gfx/glare.png")
end
function baseWeap:init_cl(wpnSlot)
	PrecacheSFX(self)

	self.weaponSlot	= wpnSlot

	-- Delete the raw sounds now that they are uneeded
	FREE(self.init_cl)
	FREE(self.Sounds)
	FREE(self.tickPlayer_sv)

	if self.GetMuzzleFlashSprite then
		self.GetMuzzleFlashSprite(self) -- Load this classes sprite
	elseif not self.flashSPR then
		baseWeap:GetMuzzleFlashSprite() -- Load the default one
	end
end

-- Called on player join, after their weapons are set up
function baseWeap:init_player()
	if server then
		SetToolEnabled(self.toolID, true, self.owner)
		SetToolAmmo(self.toolID, 9999, self.owner) -- TO-DO: breaks gamemodes?
	end
end

--=========================================================================
-- Weapon SFX / VFX
-- Override these if you need to have custom VFX or SFX for a weapon
--=========================================================================



function baseWeap:muzzleFlash(transform, size, color)
	color = color or Vec(1, 1, 1)

	if self.isLocal then
		transform.pos = VecAdd(transform.pos, VecScale(GetPlayerVelocity(), GLOBAL_DT))
	end

	local forward = TransformToParentVec(transform, Vec(0, 0,-1))
	local t = Transform(transform.pos)

	t.rot = QuatRotateQuat(GetCameraTransform().rot, QuatEuler(0,0,GetRandomFloat(-15, 15)))

	DrawSprite(self.flashSPR, t, size, size, color[1], color[2], color[3], 1.0, true, true, true)

	-- Extrude
	local multiplier = self.isLocal and 0.5 or 0.25
	for i = 1, 2 do
		size = size * 0.5
		t.pos = VecAdd(t.pos, VecScale(forward, size * multiplier))
		t.rot = QuatRotateQuat(t.rot, QuatEuler(0,0,GetRandomFloat(-60, 60)))
		DrawSprite(self.flashSPR, t, size, size, color[1], color[2], color[3], 1.0, true, true, true)
	end
end

-- defines sound data for the class
-- sfx parsed from PACK/snd unless 
-- - PWB2/snd/base if starts with 'base/'
-- - teardown/data if baseSND is true
-- bracketed inputs are optional and defaults to value shown
-- index defaults to order loaded on sv/cl
function baseWeap:Sounds()
	return {
--  	   SOUND	    load to	       [index]       [loop] [baseSND] [dist]
		{"SOUND.ogg", "sv or cl", "name/[num]/nil",  false,	  false,    10}
	}
end

function baseWeap:PlayEmptySound()
	if self.playEmptySound then
		if not baseWeap.emptySND then baseWeap.emptySND = LoadSound("MOD/snd/base/empty.ogg") end
		PlaySound(baseWeap.emptySND, GetPlayerTransform(self.owner).pos, 0.5)
		self.playEmptySound = false
	end
end

--=========================================================================
-- Weapon interactions
-- These should be overriden per weapon
-- and are intentionally left blank here
--=========================================================================

function baseWeap:Deploy()   		 		  	end -- called on weapon equipped
function baseWeap:Holster()			  		   	end -- called on weapon unequipped

function baseWeap:PrimaryAttack()   		   	end -- called on firing conditions met
function baseWeap:SecondaryAttack() 		   	end -- called on secondary firing conditions met

function baseWeap:Reload()            		   	end -- called on reload start
function baseWeap:WeaponIdle()		  		   	end -- called when no buttons pressed

-- Override these if the weapon has extra conditions needed for firing
-- I.E. Weapon uses multiple rounds in the mag per fire
-- These are ran on client only but if they're true, server isn't called
-- These are unneeded if using CALLONCE flags												
function baseWeap:SV_DontFireCond() 	return false end
function baseWeap:SV_DontFireAltCond()  return false end

function baseWeap:MDL_CustomAnimate() end -- client tick function only ran when weapon is equipped

-- Called when the player dies or the player leaves
-- (in which case completely will be true)
function baseWeap:Destroy(leftGame)	end

--=========================================================================
-- Always ran shared update/tick func
-- Should be overriden per weapon
-- and is intentionally left blank here

-- Useful for adding custom projectiles
--=========================================================================

function baseWeap:Update() end

function baseWeap:Tick() end -- Called every tick 

--=========================================================================
-- 	Input handling and HUD
--=========================================================================

function baseWeap:tickPlayer_cl()
	if PWB_SETTING.debug then
		self:Debug() end

	self:MDL_Animate()

	local curTime   = GetTime()
	self.ammoTotal  = GetToolAmmo(self.toolID, self.owner)

	local m = GetToolLocationWorldTransform("muzzle", self.owner)
	self.muzzleTrans = m and m or self.muzzleTrans
	self.eyeTrans  	 = GetPlayerEyeTransform(self.owner)

	if self.isLocal then
		for index, sound in pairs(self.followingSNDS) do
			if (sound[2] - curTime) > GLOBAL_DT then
				PlayLoop(sound[1], GetPlayerPos(), 1.0)
			else
				SetSoundLoopProgress(sound[1])
				self.followingSNDS[index] = nil
			end
		end
	end

	local fireKeyDown, altfireKeyDown = false, false
	if hasFlag(self.flags, FWPN_CLICK_PRIM) then
		fireKeyDown = InputPressed("usetool", self.owner)
	else
		fireKeyDown = InputDown("usetool", self.owner)
	end

	if hasFlag(self.flags, FWPN_CLICK_SEC) then
		altfireKeyDown = InputPressed("grab", self.owner)
	else
		altfireKeyDown = InputDown("grab", self.owner)
	end

	-- Check if Deploy/Holster code needs ran
	if not self.holstered then
		if GetPlayerGrabBody(self.owner) ~= 0 or GetPlayerVehicle(self.owner) ~= 0 then
			self:BaseHolster()
			fireKeyDown, altfireKeyDown = false, false
		end
	elseif GetPlayerGrabBody(self.owner) == 0 and GetPlayerVehicle(self.owner) == 0 then
		-- deploying weapon
		self:BaseDeploy(curTime)
	end

	if self.inReload and self.nextFire <= curTime then
		-- complete the reload.
		self.ammoLoaded = math.min(self.ammoLoadedMax, self.ammoTotal)

		self.inReload = false
    end

	local empty_prim = (self.ammoLoaded == 0 or (self.ammoLoadedMax == WEAPON_NOCLIP and 0 == self.ammoTotal)) or self:SV_DontFireCond()
	if not fireKeyDown or altfireKeyDown or empty_prim then
		self.lastShotInHoldTime = 0.0

		if self.isLocal and self.inPrimary == true then
			self:SetPrimaryFiring(false)

			-- update server ASAP! Otherwise will cause desync if you press both at the same time
			if not hasFlags_OR(self.flags, FWPN_SV_CALLONCE_PRIM, FWPN_CLICK_PRIM) or hasFlag(self.flags, FWPN_SV_CALLONCE_SEC) then
				self:ServerWpnCall("SV_StopFire")
			end
		end
	end

	-- TO-DO: this probably breaks if FWPN_SV_CALLONCE_PRIM is true and you press both at once
	-- TO-DO: REDO THIS. Incredibly unintuitive with secondaries that use main clip (when callonce secondary is off)
	local empty_sec = not self:hasFunc("SecondaryAttack") or (self.ammoAltLoadedMax ~= WEAPON_NOCLIP and self.ammoAltTotal == 0) or (self.ammoAltLoadedMax == WEAPON_NOCLIP and empty_prim) or self:SV_DontFireAltCond()
	if self.isLocal and self.inSecondary == true then
		-- enforce order
		self:SetPrimaryFiring(false)

		self.lastShotInHoldTime = 0.0

		if not altfireKeyDown or empty_sec then
			self:SetSecondaryFiring(false)
		end
	end

	if altfireKeyDown and self:CanAttack(self.nextAltFire, curTime) then
		self:BaseSecondaryAttack(empty_sec)
	elseif fireKeyDown and self:CanAttack(self.nextFire, curTime) then
		self:BasePrimaryAttack(empty_prim)
	elseif InputDown("r", self.owner) and self.ammoLoadedMax ~= WEAPON_NOCLIP and not self.inReload and self:CanAttack(math.max(self.nextFire, self.nextAltFire), curTime) then
		-- reload when reload is pressed, or if no buttons are down and weapon is empty.
		self:Reload()
		if self.isLocal then self.inPrimary, self.inSecondary = false, false end
	elseif not fireKeyDown and not altfireKeyDown then
		-- no fire buttons down
		self.firedOnEmpty = false

		if self.nextFire <= curTime and self.ammoLoaded == 0 and self:IsUseable() then
			if not hasFlag(self.flags, FWPN_NOAUTORELOAD) then 
				self:Reload()
				return
			end
		end

		self:WeaponIdle()
		return
	end

	-- used for when you need extra stuff in WeaponIdle
	if self:ShouldWeaponIdle() then
		self:WeaponIdle()
	end
end

-- Server only cares about firing
-- Don't simulate reloading or clip amount
function baseWeap:tickPlayer_sv()
	if PWB_SETTING.debug then
		self:Debug() end

	local curTime  = GetTime()
	self.ammoTotal = GetToolAmmo(self.toolID, self.owner)

	local m = GetToolLocationWorldTransform("muzzle", self.owner)
	self.muzzleTrans = m and m or self.muzzleTrans
	self.eyeTrans    = GetPlayerEyeTransform(self.owner)

	for index, sound in pairs(self.followingSNDS) do
		if (sound[2] - curTime) > GLOBAL_DT then
			PlayLoop(sound[1], GetPlayerPos(self.owner), 1.0)
		else
			SetSoundLoopProgress(sound[1])
			self.followingSNDS[index] = nil
		end
	end

	-- Check if Deploy/Holster code needs ran
	if not self.holstered then
		if GetPlayerGrabBody(self.owner) ~= 0 or GetPlayerVehicle(self.owner) ~= 0 then
			self:BaseHolster()
		end
	elseif GetPlayerGrabBody(self.owner) == 0 and GetPlayerVehicle(self.owner) == 0 then
		-- deploying weapon
		self:BaseDeploy(curTime)
	end

	-- enforce order
	if self.inSecondary then
		self.inPrimary = false
		self.lastShotInHoldTime = 0.0
	elseif not self.inPrimary then
		self.lastShotInHoldTime = 0.0
    end

	if self.inSecondary == true and self:CanAttack(self.nextAltFire, curTime) then
		self:SecondaryAttack()
	elseif self.inPrimary == true and self:CanAttack(self.nextFire, curTime) then
		self:PrimaryAttack()
	end

	-- used for when you need extra stuff in WeaponIdle
	if self:ShouldWeaponIdle() then
		self:WeaponIdle()
	end
end

function baseWeap:BasePrimaryAttack(empty)
	if empty then
		self.firedOnEmpty = true
	elseif self.isLocal then
		if self.inPrimary == false then
			self:SetPrimaryFiring(true)
		end
	end

	self:PrimaryAttack()
end

function baseWeap:BaseSecondaryAttack(empty)
	if empty then
		self.firedOnEmpty = true
	elseif self.isLocal then
		if self.inSecondary == false then
			self:SetSecondaryFiring(true)
		end
	end

	if not hasFlag(self.flags, FWPN_NOALTACTIONPOSE) then
		-- hold gun straight
		client.PWB_ANIMATOR[self.owner].timeSinceFire = 0.0
	end

	self:SecondaryAttack()
end

function baseWeap:BaseDeploy(curTime)
	-- no rapid firing
	self.nextFire 	  = math.max(self.nextFire, curTime + 0.33)
	self.nextAltFire  = math.max(self.nextAltFire, self.nextFire)
	self.lastShotInHoldTime = 0.0

	self.holstered 	  = false

	if client then
		-- Reset old recoil and do some movement
		self.recoilPos = Vec()

		--  hold straight
		client.PWB_ANIMATOR[self.owner].timeSinceFire = 0.0

		if self.isLocal then
			self:MDL_PunchAngReset()
			self:MDL_PunchAng(Vec(3, 0.75, 0.66))

			self:MDL_PunchPos(Vec(0.05, 0.1, -0.05))

			self:KF_Deploy()
		end
	end

	self:Deploy()
end

function baseWeap:BaseHolster()
	self.holstered = true
	self:Holster()

	if client then
		-- Cancel reloads
		self.inReload = false
	end

	if server or self.isLocal then
		-- Reset following sounds
		for _, sound in pairs(self.followingSNDS) do
			SetSoundLoopProgress(sound[1])
		end

		self.followingSNDS = {}

		self.inPrimary 	  = false
		self.inSecondary  = false
	end

	self.lastShotInHoldTime = 0.0

	self.muzzleTrans = nil -- we set this every frame, just saves memory
	self.eyeTrans  	 = nil -- ^^
end

function baseWeap:DefaultReload(fDelay)
	if self.ammoTotal <= 0 or self.ammoTotal == self.ammoLoaded then return false end

	local j = math.min(self.ammoLoadedMax - self.ammoLoaded, self.ammoTotal)
	if j <= 0 then return false end

	local curTime = GetTime()

	self.nextFire = curTime + fDelay
	self.nextAltFire = self.nextFire

	self.inReload = true

	self.timeWeaponIdle = curTime + 3

	return true
end

-- Should the weapon idle even when reloading or firing?
function baseWeap:ShouldWeaponIdle()
	return false
end

--=========================================================================
--  HUD DRAWING
--=========================================================================

-- Draw the weapon's ammo hud
function baseWeap:DrawHUD()
	if hasFlag(self.flags, FWPN_NOHUD) then return end

	if self.ammoLoadedMax ~= WEAPON_NOCLIP then -- has clips
		UiPush()
			UiFont("bold.ttf", 32)
			UiAlign("center middle")
			UiTranslate(UiCenter(), UiMiddle() + UiMiddle() * 0.833)
			if self.inReload then
				UiText("RELOADING | " .. string.format("%.2f", self.nextFire - GetTime()))
			else
				UiText(self.ammoLoaded .. " | " .. self.ammoLoadedMax)
			end
		UiPop()
	end

	if self.ammoAltLoadedMax > 0 and self.inReload == false then -- has altfire
		UiPush()
			UiFont("bold.ttf", 32)
			UiAlign("center middle")
			UiTranslate(UiCenter(), UiMiddle() + UiMiddle() * 0.766)
			if self.ammoAltLoadedMax ~= WEAPON_NOCLIP then
				UiText(self.ammoAltTotal .. " | " .. self.ammoAltLoadedMax)
			else
				UiText(self.ammoAltTotal)
			end
		UiPop()
	end
end

--=========================================================================
-- 	WEAPON MODEL ANIMATIONS (MDL_)
--=========================================================================

-- Override to modify inputs
function baseWeap:MDL_CallAnimator()
	tickToolAnimator(client.PWB_ANIMATOR[self.owner], nil, self.owner)
end

function baseWeap:MDL_CalcRoll()
	local rollangle = 100
	local rollspeed = 700

	local right = TransformToParentVec(GetPlayerEyeTransform(self.owner), Vec(1,0,0))

	local side = VecDot(GetPlayerVelocity(self.owner), right)

	local sign = side < 0 and -1 or 1
	side = math.abs(side)

	local value = rollangle

	if side < rollspeed then
		side = side * value / rollspeed
	else
		side = value
	end

	return side * sign * self.idleCycleScale * 5 -- 5 is the actual max angle
end

-- Applies model poses, recoil, idle and angular offsets
function baseWeap:MDL_Animate()
	if self.isLocal then
		self:MDL_ApplyPos()
		self:MDL_ApplyAng()

		self:KF_Animate()
	else
		client.PWB_ANIMATOR[self.owner].offsetTransform.pos = self.recoilPos
	end

	self:MDL_DecayPunchPos()

	self:MDL_CustomAnimate()

	self:MDL_CallAnimator()
end

-- MODEL_PUNCHPOS: Positional recoil of the weapon model
function baseWeap:MDL_PunchPos(punchPos)
	self.recoilPos = VecAdd(self.recoilPos, punchPos)
end

-- MODEL_PUNCHPOS: Angular recoil of the weapon model
function baseWeap:MDL_PunchAng(punchAngles, mult)
	mult = mult and mult or 20
	self.recoilAngVel = VecAdd(self.recoilAngVel, VecScale(punchAngles, mult))
end

function baseWeap:MDL_DecayPunchPos()
	local len = VecLength(self.recoilPos)
	if len == 0 then
		self.recoilPos = Vec()
		return
	end

	len = len - ((2 + len * self.recoilPosDecay) * GLOBAL_DT)
	len = math.max(len, 0)
	self.recoilPos = VecScale(VecNormalize(self.recoilPos), len)
end

function baseWeap:MDL_DecayPunchAng()
	self.recoilAng = VecAdd(self.recoilAng, VecScale(self.recoilAngVel, GLOBAL_DT))
	local damping = math.max(1 - (self.recoilAngDamp * GLOBAL_DT), 0)

	self.recoilAngVel = VecScale(self.recoilAngVel, damping)

	-- torsional spring
	local springForceMagnitude = math.min(self.recoilAngSpring * GLOBAL_DT, 2.0)
	self.recoilAngVel = VecSub(self.recoilAngVel, VecScale(self.recoilAng, springForceMagnitude))

	-- don't wrap around
	self.recoilAng[1] = clamp(self.recoilAng[1], -89,  89 )
	self.recoilAng[2] = clamp(self.recoilAng[2], -179, 179)
	self.recoilAng[3] = clamp(self.recoilAng[3], -89,  89 )
end

-- MODEL_PUNCHANGRESET: Resets angular recoil of the weapon model
-- Positive tolerance: Don't reset if recoil is above this length
-- Negative tolerance: Don't reset if recoil is below the absolute value of this length
function baseWeap:MDL_PunchAngReset(tolerance)
	if tolerance then
		local check = VecLength(self.recoilAngVel) + VecLength(self.recoilAng)

		if tolerance > 0 and check > tolerance then
			return
		elseif tolerance < 0 and check < (tolerance*-1) then
			return
		end
	end

	self.recoilAng 	  = Vec()
	self.recoilAngVel = Vec()
end

-- MODEL_PUNCHANGRESET: Resets positional recoil of the weapon model
-- Positive tolerance: Don't reset if recoil is above this length
-- Negative tolerance: Don't reset if recoil is below the absolute value of this length
function baseWeap:MDL_PunchPosReset(tolerance)
	if tolerance then
		local check = VecLength(self.recoilPos)

		if tolerance > 0 and check > tolerance then
			return
		elseif tolerance < 0 and check < (tolerance*-1) then
			return
		end
	end

	self.recoilPos = Vec()
end


-- Supposedly Quakeworld bob code
function baseWeap:V_CalcBob(freqmod, bobtime, bob )
	--[[
	if GetPlayerGroundContact(self.owner) == false or GetTime() == lasttime then
		-- just use old value
		return bob, bobtime, lasttime
	end
	]]

	local bobAmount = 0.5
	local bobAmount2 = 0.01
	local bobCycle = 0.8

	bobtime = bobtime + GLOBAL_DT * freqmod
	local cycle = bobtime - math.floor( bobtime / bobCycle ) * bobCycle
	cycle = cycle / bobCycle

	if cycle < bobAmount then
		cycle = math.pi * cycle / bobAmount
	else
		cycle = math.pi + math.pi * ( cycle - bobAmount ) / ( 1.0 - bobAmount )
	end

	-- bob is proportional to simulated velocity in the xy plane
	-- (don't count Z, or jumping messes it up)
	-- TO-DO: Scale properly for TD movement speed (compared to Post-Human)
	local vel = VecScale(GetPlayerVelocity(self.owner), 39.37)
	vel[2] = 0

	bob = math.sqrt( vel[1] * vel[1] + vel[3] * vel[3]) * bobAmount2

	-- apply cycle
	bob = bob * 0.3 + bob * 0.7 * math.sin( cycle )
	clamp(bob, -7, 4)

	return bob / 39.37, bobtime
end

local bobtimes = {0,0,0}
local bobs = {0,0,0}
function baseWeap:MDL_ApplyBob()
	local bobRight,   bt1 = self:V_CalcBob(0.75, bobtimes[1], bobs[1])
	local bobUp, 	  bt2 = self:V_CalcBob(1.50, bobtimes[2], bobs[2])
	local bobForward, bt3 = self:V_CalcBob(1.00, bobtimes[3], bobs[3])
	bobtimes = {bt1, bt2, bt3}
	bobs = {bobRight, bobUp, bobForward}

	local cam = self.eyeTrans

	local right   = TransformToParentVec(cam, Vec(1, 0, 0))
	local up 	  = TransformToParentVec(cam, Vec(0, 1, 0))
	local forward = TransformToParentVec(cam, Vec(0, 0,-1))

	local org = Vec()
	for i=1, 3 do
		org[i] = org[i] + bobRight	 * 0.33 * right[i]
		org[i] = org[i] + bobUp		 * 0.17 * up[i]
		org[i] = org[i] - bobForward * 0.17 * forward[i]
	end

	org[3] = org[3] + bobRight

	return VecScale(org, math.min(self.idleCycleScale*3,1))
end

-- MODEL_APPLYPOS: Applies positional recoil, idle cycle and the Y offset
function baseWeap:MDL_ApplyPos()
	if not GetBool("game.thirdperson") then
		-- add a nice shifting effect
		local shiftedPos = TransformToLocalVec(
			GetBodyTransform(GetToolBody(self.owner)),
			Vec(0, -0.03 * self.idleCycleScale, 0)
		)

		-- Add bob
		shiftedPos = VecSub(shiftedPos, self:MDL_ApplyBob())

		local idlePos = Vec(
			math.sin(self.idleCycleTime*0.5) + math.cos(self.idleCycleTime*0.25),
			-math.sin(self.idleCycleTime*0.5) + math.cos(self.idleCycleTime*0.25),
			0
		)

		idlePos = VecScale(VecSub(VecScale(idlePos, 0.02), Vec(0.02, 0.02, 0)), self.idleCycleScale)

		client.PWB_ANIMATOR[self.owner].offsetTransform.pos = VecSub(VecAdd(self.recoilPos, idlePos), shiftedPos)
	else
		client.PWB_ANIMATOR[self.owner].offsetTransform.pos = self.recoilPos
	end

	self.idleCycleTime = self.idleCycleTime + GLOBAL_DT

	if self.timeWeaponIdle > GetTime() then
		self.idleCycleScale = Lerp(self.idleCycleScale, 0.0, GLOBAL_DT)
	else
		self.idleCycleScale = Lerp(self.idleCycleScale, 1.0, GLOBAL_DT)
	end
end

function baseWeap:MDL_ApplyAng()
	if VecLength(self.recoilAng) <= 0.000001 and VecLength(self.recoilAngVel) <= 0.000001 then
		self.recoilAng 	  = Vec()
		self.recoilAngVel = Vec()
	else
		self:MDL_DecayPunchAng()
	end

	-- Apply bob and roll
	local angles = VecCopy(self.recoilAng)
	angles[2] = angles[2] - bobs[1] * 0.3
	angles[1] = angles[1] - bobs[2] * 0.5
	angles[3] = angles[3] - bobs[3] * 0.3 - self:MDL_CalcRoll()

	client.PWB_ANIMATOR[self.owner].offsetTransform.rot = QuatEuler(angles[1], angles[2], angles[3])
end

--=========================================================================
--	NETWORKING
--	Used to servercall to a player's weapon
--=========================================================================

function baseWeap:SetPrimaryFiring(state)
    if self.inPrimary == state then return end
	if hasFlag(self.flags, FWPN_SV_CALLONCE_PRIM) then return end

    self.inPrimary = state

    if not self.isLocal then return end

    if state then
        self:ServerWpnCall("SV_StartFire")
    else
        self:ServerWpnCall("SV_StopFire")
    end
end

function baseWeap:SetSecondaryFiring(state)
    if self.inSecondary == state then return end
	if hasFlag(self.flags, FWPN_SV_CALLONCE_SEC) then return end

    self.inSecondary = state

    if not self.isLocal then return end

    if state then
        self:ServerWpnCall("SV_StartAltFire")
    else
        self:ServerWpnCall("SV_StopAltFire")
    end
end

if server then
	function baseWeap:SV_StartFire() self.inPrimary = true end
	function baseWeap:SV_StopFire() self.inPrimary = false end
	function baseWeap:SV_StartAltFire() self.inSecondary = true end
	function baseWeap:SV_StopAltFire() self.inSecondary = false end
end

-- this works on both client and the server (as long as you call it with the proper args)
function ReceiveCall(func, owner, slot, ...)
	local wpn = GLOBAL_PLYR_WEAPONS[owner][slot]

	if not wpn then return end

	wpn[func](wpn, ...)
end

function baseWeap:ServerWpnCall(func, ...)
	ServerCall("ReceiveCall", func, self.owner, self.weaponSlot, ...)
end

function baseWeap:ClientWpnCall(receivers, func, ...)
	ClientCall(receivers, "ReceiveCall", func, self.owner, self.weaponSlot, ...)
end

--=========================================================================
--	UTIL FUNCS
--=========================================================================

local function matPenetratable(mat)
	return mat == "glass" or mat == "plastic" or mat == "plaster"
end

function baseWeap:RecursiveBulletPenetration(shootPos, hitPos, dir, alottedDist, maxDist, iterations)
	iterations = iterations + 1

	QueryRequire("large physical")
	local bHit, pdist, pShape, playerhit = QueryShot(hitPos, dir, clamp(maxDist-alottedDist, 0.5, 999), 0, self.owner)
	alottedDist = alottedDist + pdist

	local hitAnimator = GetBodyAnimator(GetShapeBody(pShape))
	local hitLocation = VecAdd(hitPos, VecScale(dir, pdist))
	if playerhit == 0 and hitAnimator == 0 then
		if bHit and iterations < 5 then
			if alottedDist >= maxDist then
				Shoot(shootPos, dir, "bullet", 0.0, maxDist, self.owner)
				if PWB_SETTING.debug then DebugPrint("Hit at max dist, iterations: " .. iterations) end
			elseif not matPenetratable(GetShapeMaterialAtPos(pShape, hitLocation)) or HasTag(GetShapeBody(pShape), "unbreakable") then
				Shoot(shootPos, dir, "bullet", self.dmg_world, alottedDist+1, self.owner)
				if PWB_SETTING.debug then DebugPrint("Hit too hard obj, iterations: " .. iterations) end
			else
				local damage = self.dmg_world > 0.4 and self.dmg_world or 0.4
				MakeHole(hitLocation, damage, 0, 0)

				-- TO-DO: this is incredibly hacky
				QueryRequire("small")
				QueryRejectShape(pShape)
				local _, _, _, hitshape = QueryClosestPoint(hitLocation, damage)
				Delete(hitshape)

				local scndLocation = VecAdd(hitLocation, VecScale(dir, damage))
				MakeHole(scndLocation, damage, 0, 0)

				-- TO-DO: this is incredibly hacky
				QueryRequire("small")
				QueryRejectShape(pShape)
				_, _, _, hitshape = QueryClosestPoint(scndLocation, damage)
				Delete(hitshape)

				self:RecursiveBulletPenetration(shootPos, hitLocation, dir, alottedDist, maxDist, iterations)
			end
		elseif maxDist-alottedDist > 0.25 and iterations < 16 then
			self:RecursiveBulletPenetration(shootPos, hitLocation, dir, alottedDist, maxDist, iterations)
		else
			Shoot(shootPos, dir, "bullet", 0.0, maxDist, self.owner)
			if PWB_SETTING.debug then DebugPrint("Hit nothing, iterations: " .. iterations) end
		end
	elseif self.dmg_plyr then
		-- play player impact SFX
		if not baseWeap.hitSND then baseWeap.hitSND = LoadSound("MOD/snd/base/bullet_hit0.ogg") end
		PlaySound(baseWeap.hitSND, hitLocation, 2)

		-- don't actually hit the player so we can do our own damage and vfx
		local newrange = alottedDist - 0.5
		if newrange > 0 then Shoot(shootPos, dir, "bullet", 0.0, newrange, self.owner) end

		if playerhit ~= 0 then
			-- apply hitgroups
			QueryRequire("player")
			QueryInclude("player")
			QueryRejectPlayer(self.owner)
			local _, _, _, bodyPart = QueryRaycast(hitPos, dir, pdist + 0.25)

			-- Apply per bodypart damagage multiplier
			local dmg = self:DamageMultiplier(bodyPart, self.dmg_plyr)

			-- Deal damage
			ApplyPlayerDamage(playerhit, dmg, self.toolName, self.owner)
		end

		if PWB_SETTING.debug then DebugPrint("Hit flesh, iterations: " .. iterations) end

		server.BloodDecal(hitLocation, dir, self.dmg_plyr, hitAnimator)
	end
end

function baseWeap:FireBulletsPlayer(shots, pos, spreadRad, range, impulseMult, radius)
	radius = radius or 0

	for i=1, shots do
		local posUse, dir = AIM_GetSpreadedAim(pos, spreadRad, range, self.owner, i)

		-- Apply aim recoil
		if spreadRad ~= -1 then dir = AIM_RecoilApply(self.owner, posUse, dir) end

		-- figure out whether we need to run player or world hit code
		local bHit, pdist, pShape, playerhit = QueryShot(posUse, dir, range, 0, self.owner)

		if radius > 0 and playerhit == 0 then
			QueryRequire("player")
			local _, HULLpdist, _, HULLplayerhit, _, normal = QueryShot(posUse, dir, range, radius, self.owner)

			if HULLplayerhit ~= 0 then
				local hitPoint = VecAdd(posUse, VecAdd(VecScale(dir, HULLpdist), VecScale(normal, -radius)))
				pdist = HULLpdist
				dir = VecNormalize(VecSub(hitPoint, posUse))
				playerhit = HULLplayerhit
				bHit = true
			end
		end

		local hitLocation = VecAdd(posUse, VecScale(dir, pdist))

		if server then
			QueryShootRope(posUse, dir, range)

			-- knock back objects some more
			if bHit and impulseMult then
				ApplyBodyImpulse(GetShapeBody(pShape), VecAdd(posUse, VecScale(dir, pdist)), VecScale(dir, impulseMult))
			end

			local hitAnimator = GetBodyAnimator(GetShapeBody(pShape))

			if playerhit == 0 and hitAnimator == 0 then
				-- use normal shooting for world
				if PWB_SETTING.penetration then
					self:RecursiveBulletPenetration(posUse, hitLocation, dir, pdist, range, 0)
				else
					Shoot(posUse, dir, "bullet", self.dmg_world, range, self.owner)
				end
			elseif self.dmg_plyr then
				-- play player impact SFX
				if not baseWeap.hitSND then baseWeap.hitSND = LoadSound("MOD/snd/base/bullet_hit0.ogg") end
				PlaySound(baseWeap.hitSND, hitLocation, 2)

				-- don't actually hit the player so we can do our own damage and vfx
				local newrange = pdist - 0.5
				if newrange > 0 then Shoot(posUse, dir, "bullet", 0.0, newrange, self.owner) end

				if playerhit ~= 0 then
					-- apply hitgroups
					QueryRequire("player")
					QueryInclude("player")
					QueryRejectPlayer(self.owner)
					local _, _, _, bodyPart = QueryRaycast(posUse, dir, pdist + 0.25)

					-- Apply per bodypart damagage multiplier
					local dmg = self:DamageMultiplier(bodyPart, self.dmg_plyr)

					-- Deal damage
					ApplyPlayerDamage(playerhit, dmg, self.toolName, self.owner)
				end

				server.BloodDecal(hitLocation, dir, self.dmg_plyr, hitAnimator)
			end
		else -- client
			if bHit and self.dmg_plyr then
				local hitAnimator = GetBodyAnimator(GetShapeBody(pShape))

				if playerhit ~= 0 then
					-- apply hitgroups
					QueryRequire("player")
					QueryInclude("player")
					QueryRejectPlayer(self.owner)
					local _, _, _, bodyPart = QueryRaycast(posUse, dir, pdist + 0.25)

					-- Apply per bodypart damagage multiplier
					local dmg = self:DamageMultiplier(bodyPart, self.dmg_plyr)

					client.BloodParticles(hitLocation, dir, dmg, playerhit)
				elseif hitAnimator ~= 0 then
					client.BloodParticles(hitLocation, dir, self.dmg_plyr, playerhit)
				end
			end
		end

		PostEvent("pwb_shot", posUse, hitLocation, pShape, playerhit, self.dmg_world, self.dmg_plyr)
	end

	-- Reset seed AFTER using it on both server and client
	-- Can be unreliable at high latency
	if server then shared.seed = GetRandomInt(0,10000) end
end

-- Apply per bodypart damagage multiplier
function baseWeap:DamageMultiplier(bodyPart, dmg)
	local hitPart = GetTagValue(GetShapeBody(bodyPart), "bone")
	if hitPart == "head" or hitPart == "neck" then
		dmg = self.dmg_plyr * GLOBAL_HEADSHOTMULT
	end

	return dmg
end

function baseWeap:DepleteAmmo(ammoReduced, clipReduced)
	if server then
		local ammo = self.ammoTotal
		if ammo < 9999 then
			ammoReduced = ammoReduced or 1
			SetToolAmmo(self.toolID, ammo-ammoReduced, self.owner)
		end
	elseif clipReduced then
		self.ammoLoaded = self.ammoLoaded - clipReduced
	end
end

function baseWeap:CanAttack(attack_time, curtime)
	return attack_time <= curtime and GetPlayerCanUseTool(self.owner)
end

-- Accurate way of getting the next primary fire time.
function baseWeap:GetNextAttackDelay(delay)
    local curTime = GetTime()

	if self.lastShotInHoldTime == 0.0 or self.prevPrimFireDelay == -1 then
		-- At this point, we are assuming that the client has stopped firing
		-- and we are going to reset our book keeping variables.
		self.prevPrimFireDelay = delay
    end

	self.lastShotInHoldTime = curTime

	-- calculate the time between this shot and the previous
	local flTimeBetweenFires = curTime - self.lastShotInHoldTime
	local flCreep = 0.0
	if flTimeBetweenFires > 0 then
		flCreep = flTimeBetweenFires - self.prevPrimFireDelay -- postive or negative
    end

	local flNextAttack = curTime + delay - flCreep

	-- we need to remember what the self.prevPrimFireDelay time is set to for each shot,
	-- store it as self.prevPrimFireDelay.
	self.prevPrimFireDelay = flNextAttack - curTime
	return flNextAttack
end

-- determines whether or not a weapon
-- is useable by the player in its current state.
function baseWeap:IsUseable()
	if self.ammoLoaded > 0 then
		return true
	end

	--Player has unlimited ammo for this weapon or does not use magazines
	if self.ammoLoadedMax == WEAPON_NOCLIP then
		return true
	end

	if self.ammoTotal > 0 then
		return true
	end

	if self.ammoAltLoadedMax ~= 0 then
		--Player has unlimited ammo for this weapon or does not use magazines
		if self.ammoAltLoadedMax == WEAPON_NOCLIP then
			return true
		end

		if self.ammoAltTotal > 0 then
			return true
		end
	end

	-- clip is empty (or nonexistant) and the player has no more ammo of this type.
	return false
end

--=========================================================================
--	BACKEND FUNCS
--  These are used by the weapon code for very specific purposes 
--  and shouldn't (under normal circumstanced) be overriden.
--=========================================================================

-- weapon class constructor
-- for new weapons do WPNPTR = baseWeap:new(CHILD, owner) where CHILD is {}
function baseWeap:new(obj, owner)
    owner = owner or -1

    -- make new table
    local instance = {}
    if obj then
		-- copy values from used class
        for k, v in pairs(obj) do
            instance[k] = v
        end
    end

    setmetatable(instance, self)
    self.__index = self

    instance:initVars(owner)
    return instance
end

-- Uses sound loops to have a sound that follows the player
-- length should be the duration of the sound
-- (feel free to clip off some decimals so it won't overshoot)
function baseWeap:PlayFollowingSound(loop, length)
	SetSoundLoopProgress(loop, 0)
	self.followingSNDS[#self.followingSNDS + 1] = {loop, (GetTime() + length)}
end

function baseWeap:hasFunc(function_name)
    return self[function_name] ~= baseWeap[function_name]
end

--=========================================================================
--	DEBUG FUNCS
--=========================================================================

function baseWeap:Debug()
	self:DumpGlobals()
	self:DebugCustom()
	if self.debugpoint then
		DebugCross(self.debugpoint)
	end
end

-- override for weapon
function baseWeap:DebugCustom() end

function baseWeap:DumpGlobals()
	if client and not self.isLocal then return end
	if server and IsMultiplayer() then return end
	local prefix = "SV "
	if client then prefix = "CL "
		DebugWatch(prefix .. "inReload", 			self.inReload)

		DebugWatch(prefix .. "ammoLoaded", 			self.ammoLoaded)
		DebugWatch(prefix .. "ammoAltTotal",		self.ammoAltTotal)
	end

	DebugWatch(prefix .. "inPrimary", 			self.inPrimary)
	DebugWatch(prefix .. "inSecondary", 		self.inSecondary)

	DebugWatch(prefix .. "spreadSeed", 			shared.seed)

	DebugWatch(prefix .. "nextFire",			string.format("%.5f", math.max(0, self.nextFire - GetTime())))
	DebugWatch(prefix .. "nextAltFire", 		string.format("%.5f", math.max(0, self.nextAltFire - GetTime())))

	DebugWatch(prefix .. "holstered", 			self.holstered)

	if false then
		DebugWatch(prefix .. "prevPrimFireDelay", 	self.prevPrimFireDelay)
		DebugWatch(prefix .. "lastShotInHoldTime", 	self.lastShotInHoldTime)

		DebugWatch(prefix .. "timeWeaponIdle", 		self.timeWeaponIdle)
	end

	DebugWatch(prefix .. "recoil", 				AIM_RecoilGetVec(self.owner))
end