--=========================================================================
-- Init funcs
--=========================================================================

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
baseWeap.toolName = "PWB2 Base Tool" -- Shown in killfeed and hud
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
-- override createVariables() to add variables
-- add 'baseWeap.createVariables(self)'
-- at the beginning if overriding vars at the end otherwise
--
-- This is called on player death to reset vars,
-- Check if a variable already exists before setting
-- if you don't want it reset.
-----------------------------------------------------------
function baseWeap:createVariables()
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

		if IsPlayerLocal(self.owner) then
			-- Use instead of IsPlayerLocal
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
	-- Given in baseWeap:new()
	--self.owner			= owner

	-- Muzzle position
	self.muzzleTrans		= Vec()

	-- Eye position
	self.eyeTrans			= Transform()
end