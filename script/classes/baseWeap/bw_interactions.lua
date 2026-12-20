
--=========================================================================
-- Shared Weapon interactions
-- These are made to be overriden per weapon
--
-- These are also called on both server and client, unless specified
-- such as 'SV_' or weapon having a flag disabling automatic networking of firing
--=========================================================================

function baseWeap:Deploy()   		end -- called on weapon equipped
function baseWeap:Holster()			end -- called on weapon unequipped

function baseWeap:PrimaryFire()   	end -- called on firing conditions met
function baseWeap:SecondaryFire() 	end -- called on secondary firing conditions met

-- Override these if the weapon has extra conditions needed for firing
-- I.E. Weapon uses multiple rounds in the mag per fire
-- These are ran on client only.
-- if they return true, server isn't automatically called
-- These are unneeded if using the CALLONCE flags
function baseWeap:CL_DontNetworkFireCond() 	   return false end
function baseWeap:CL_DontNetworkFireAltCond()  return false end

-- called when pressing R or on empty
-- Use ReloadStart to start and check if the reload is valid
-- then play sfx and animations if so
function baseWeap:Reload()
	if not self:ReloadStart(1.5) then return end
end

-- called when no conditions are met (unless below is true)
function baseWeap:WeaponIdle() end
function baseWeap:ShouldAlwaysRunIdle() return false end

-- Called when the player dies or the player leaves
-- (in which case leftGame will be true)
function baseWeap:PlayerRemoved(leftGame)	end

-- Called when the player respawns or the player joind
-- (in which case joinedGame will be true [NOT IMPLEMENTED])
function baseWeap:PlayerAdded(joinedGame)	end

--=========================================================================
-- Always ran, shared update and tick function
-- Called by every client for every instance of the weapon
--
-- Useful for adding custom projectiles
--=========================================================================

function baseWeap:Update() end

function baseWeap:Tick()   end