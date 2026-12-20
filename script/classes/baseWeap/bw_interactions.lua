
--=========================================================================
-- Weapon interactions
-- These should be overriden per weapon
-- and are intentionally left blank here
--=========================================================================

function baseWeap:Deploy()   		end -- called on weapon equipped
function baseWeap:Holster()			end -- called on weapon unequipped

function baseWeap:PrimaryFire()   	end -- called on firing conditions met
function baseWeap:SecondaryFire() 	end -- called on secondary firing conditions met

-- called when pressing R or on empty
-- Use ReloadStart to start and check if the reload is valid
-- then play sfx and animations
function baseWeap:Reload()
	if not self:ReloadStart(1.5) then return end
end

function baseWeap:WeaponIdle()		end -- called when no conditions are met (unless below is true)
function baseWeap:ShouldAlwaysRunIdle() return false end

-- Override these if the weapon has extra conditions needed for firing
-- I.E. Weapon uses multiple rounds in the mag per fire
-- These are ran on client only but if they're true, server isn't called
-- These are unneeded if using CALLONCE flags												
function baseWeap:SV_DontFireCond() 	return false end
function baseWeap:SV_DontFireAltCond()  return false end

-- Called when the player dies or the player leaves
-- (in which case completely will be true)
function baseWeap:PlayerRemoved(leftGame)	end

-- Called on player join, after their weapons are set up
-- Will most likely also include respawn in the future (NOT YET)
function baseWeap:PlayerAdded(joinedGame)
	if joinedGame and server then
		SetToolEnabled(self.toolID, true, self.owner)
		SetToolAmmo(self.toolID, 9999, self.owner) -- TO-DO: breaks gamemodes
	end
end

--=========================================================================
-- Always ran shared update/tick functions for every client and the server

-- Useful for adding custom projectiles
--=========================================================================

function baseWeap:Update() end

function baseWeap:Tick() end