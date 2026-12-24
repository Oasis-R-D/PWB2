--=========================================================================
-- 	Runs every system of the weapon. Input handling, animation, sfx, vfx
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
				SetSoundLoopProgress(sound[1], 0)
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

	local empty_prim = (self.ammoLoaded == 0 or (self.ammoLoadedMax == WEAPON_NOCLIP and 0 == self.ammoTotal)) or self:CL_DontNetworkFireCond()
	if not fireKeyDown or altfireKeyDown or empty_prim then
		self.lastShotInHoldTime = 0.0

		if self.isLocal and self.inPrimary == true then
			self:CL_SetPrimaryFiring(false)

			-- update server ASAP! Otherwise will cause desync if you press both at the same time
			if not hasFlags_OR(self.flags, FWPN_SV_CALLONCE_PRIM, FWPN_CLICK_PRIM) or hasFlag(self.flags, FWPN_SV_CALLONCE_SEC) then
				self:ServerWpnCall("SV_StopFire")
			end
		end
	end

	-- TO-DO: this probably breaks if FWPN_SV_CALLONCE_PRIM is true and you press both at once
	-- TO-DO: REDO THIS. Incredibly unintuitive with secondaries that use main clip (when callonce secondary is off)
	local empty_sec = not self:hasFunc("SecondaryFire") or (self.ammoAltLoadedMax ~= WEAPON_NOCLIP and self.ammoAltTotal == 0) or (self.ammoAltLoadedMax == WEAPON_NOCLIP and empty_prim) or self:CL_DontNetworkFireAltCond()
	if self.isLocal and self.inSecondary == true then
		-- enforce order
		self:CL_SetPrimaryFiring(false)

		self.lastShotInHoldTime = 0.0

		if not altfireKeyDown or empty_sec then
			self:CL_SetSecondaryFiring(false)
		end
	end

	if altfireKeyDown and self:CanFire(self.nextAltFire, curTime) then
		self:BaseSecondaryFire(empty_sec)
	elseif fireKeyDown and self:CanFire(self.nextFire, curTime) then
		self:BasePrimaryFire(empty_prim)
	elseif InputDown("r", self.owner) and self.ammoLoadedMax ~= WEAPON_NOCLIP and not self.inReload and self:CanFire(math.max(self.nextFire, self.nextAltFire), curTime) then
		-- reload when reload is pressed, or if no buttons are down and weapon is empty.
		self:Reload()
		if self.isLocal then self.inPrimary, self.inSecondary = false, false end
	elseif not fireKeyDown and not altfireKeyDown then
		-- no fire buttons down
		self.firedOnEmpty = false

		if self.nextFire <= curTime and self.ammoLoaded == 0 and self:IsUseable() then
			if false then
				self:Reload()
				return
			end
		end

		self:WeaponIdle()
		return
	end

	-- used for when you need extra stuff in WeaponIdle
	if self:ShouldAlwaysRunIdle() then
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
			SetSoundLoopProgress(sound[1], 0)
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

	if self.inSecondary == true and self:CanFire(self.nextAltFire, curTime) then
		self:SecondaryFire()
	elseif self.inPrimary == true and self:CanFire(self.nextFire, curTime) then
		self:PrimaryFire()
	end

	-- used for when you need extra stuff in WeaponIdle
	if self:ShouldAlwaysRunIdle() then
		self:WeaponIdle()
	end
end

function baseWeap:BasePrimaryFire(empty)
	if empty then
		self.firedOnEmpty = true
	elseif self.isLocal then
		if self.inPrimary == false then
			self:CL_SetPrimaryFiring(true)
		end
	end

	self:PrimaryFire()
end

function baseWeap:BaseSecondaryFire(empty)
	if empty then
		self.firedOnEmpty = true
	elseif self.isLocal then
		if self.inSecondary == false then
			self:CL_SetSecondaryFiring(true)
		end
	end

	if not hasFlag(self.flags, FWPN_NOALTACTIONPOSE) then
		-- hold gun straight
		client.PWB_ANIMATOR[self.owner].timeSinceFire = 0.0
	end

	self:SecondaryFire()
end

function baseWeap:BaseDeploy(curTime)
	-- Don't allow firing immediately 
	self.nextFire 	  = math.max(self.nextFire, curTime + 0.33)
	self.nextAltFire  = math.max(self.nextAltFire, self.nextFire)
	self.lastShotInHoldTime = 0.0

	self.holstered 	  = false

	if client then DebugPrint(self.toolID .. " deploy")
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

	if client then DebugPrint(self.toolID .. " holster")
		-- Cancel reloads
		self.inReload = false
	end

	if server or self.isLocal then
		-- Reset following sounds
		for _, sound in pairs(self.followingSNDS) do
			SetSoundLoopProgress(sound[1], 0)
		end

		self.followingSNDS = {}

		self.inPrimary 	  = false
		self.inSecondary  = false
	end

	self.lastShotInHoldTime = 0.0

	self.muzzleTrans = nil -- we set this every frame, just saves memory
	self.eyeTrans  	 = nil -- ^^
end

function baseWeap:BasePlayerAdded(joinedGame)
	if server and joinedGame then
		SetToolEnabled(self.toolID, true, self.owner)
		SetToolAmmo(self.toolID, 9999, self.owner) -- TO-DO: breaks gamemodes
	end

    self:PlayerAdded(joinedGame)
end

function baseWeap:ReloadStart(nextFire)
	if self.ammoTotal <= 0 or self.ammoTotal == self.ammoLoaded then return false end

	local j = math.min(self.ammoLoadedMax - self.ammoLoaded, self.ammoTotal)
	if j <= 0 then return false end

	local curTime = GetTime()

	self.nextFire = curTime + nextFire
	self.nextAltFire = self.nextFire

	self.inReload = true

	self.timeWeaponIdle = curTime + 3

	return true
end