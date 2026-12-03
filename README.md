# PWB2
A brand new weapons base, built to make the creation of weapons easier while not restricting complex weapon design

### INFO
The PWB2 weapon base is built to function like the basic weapon systems from
Half-Life / Counter Strike and can fully support weapons from both with minimal adaptation.
PWB2 uses Source Engine style player input, magazine handling, sprite muzzle flashes and viewpunch.


However PWB2 can be used for all sorts of tools and tool types.

Tools in PWB2 use Lua's "class" (metatable) system in order to abstract away the complicated portions. This means PWB2 is fully overridable per tool, allowing any function of the mod's tool systems to be changed if needed by any tool without affecting other tools. By using metatables, each tool can have their own custom static (white space defined to the class) and normal variables (assigned in function). Combining this means that tools can basically do anything while still being able to keep complex portions such as networking under the hood.

### USAGE
<<<<<<< HEAD
To make a tool (or tool pack), first you must create the pack mod to contain it.
=======
Tools in PWB2 use Lua meta-tables in order to abstract away complex portions of Teardown weapon design.
to make a mod using this base, you can either copy the base weapon pack (found [HERE]) or start from scratch.
>>>>>>> 586e53aa5e17517035b778cb3d362bd857f0c344

<<<<<<< HEAD
Making a pack is pretty simple, you just need the proper file structure, a common main.lua file and a definitions file.
=======
to make a simple new weapon, define the class (MUST BE PREFIXED WITH 'C_'), static variables, SFX and then override
common functions if/when needed (PrimaryAttack(), SecondaryAttack(), Reload(), initVars() etc).
To hook the weapon into the base, add it into PWB2_definitions.lua and copy the weapon pack main file (NOT THE PWB2 MAIN FILE) into your mod and it will automatically work.
>>>>>>> 586e53aa5e17517035b778cb3d362bd857f0c344

<<<<<<< HEAD
Folder names are hardcoded to properly load the files, only name it differently if allowed 

MOD FOLDER
{
  main.lua (from base tool pack [TO-DO: add the file to PWB2 github])
  script
  {
    PWB2_Definitions.lua (from base tool pack [TO-DO: add the file to PWB2 github])
    wpns
    {
      anims (can be named anything)
      {
        TOOL KEYFRAME ANIMATIONS HERE (can be anywhere in wpns/)
      }

      TOOL LUA FILES HERE (or subfolder)
    }
    ents
    {
      ENTITY LUA FILES HERE (or subfolder)
    }
  }
  snd
  {
    SOUND FILES HERE (or subfolder)
  }
  models
  {
    VOX FILES HERE (can be anywhere)
    xml
    {
      XML FILES HERE (or subfolder)
    }
  }
}

now that the mod is structured, you can declare tool, entity and other needed Lua files to the base by using PWB2_Definitions.lua. Documentation on adding files to PWB2_Definitions.lua can be found inside the file.

To make a simple new tool, define the class (MUST BE PREFIXED WITH 'C_'), static variables, SFX and then override common functions if/when needed (PrimaryAttack(), SecondaryAttack(), Reload(), initVars() etc). Complete file of tool functions can be found in script/classes/baseWeap.lua. Demonstrations on tool design can be seen in currently released packs.

Tool HUD order in relation to other tools in your weapon pack is set using the classes
toolPos value or the load order if toolPos is not found.
=======
Tool HUD order in relation to your weapon pack is set using the classes
toolPos value or the load order if toolPos is not found. Having multiple weapon packs will cause them to interlace if values overlap.
>>>>>>> 586e53aa5e17517035b778cb3d362bd857f0c344

To make a simple new entity, define the class (MUST BE PREFIXED WITH 'E_'), create a function to spawn it, TO-DO: finish

if you need help with PWB2 or it's utilization of object oriented programming, message
'Packman.09' on Discord, create a discussion post about it or check the Lua documentation for object oriented programming below

   https://www.lua.org/pil/16.html

#### NEW TOOL ANIMATOR FEATURES:
- PWB tickToolAnimator():
  tickToolAnimator(toolAnimator, dt, defaultPoseTransform, playerId, swingamnts, swingamntsALT, noheldaction)

- swingamnts + fp_actionX name/tag: (only for first person) you can now define a infinite amount of actions that will be randomly chosen.
  it randomly chooses a number 1 through the number inputted into swingamnts for x. Best for melee weapons (just uses 'fp_action' if undefined)
  if it is a negative number, it will force that variation.

- noheldaction: only does fp/tp_action when forced using the forceActionPose bool
  (using this with a weapon that has multiple actions using the above system may lead to undefined behavior)

- fp/tp_secaction and swingamntsALT: a secondary action position, can only activated with the forceSecondaryActionPose bool

- NEW KEYFRAME ANIMATION SYSTEM (KF_ prefix):
  Weapons can now optionally have keyframed animations. FORMAT: Anim({shape, pos, rot, [function]}, tbl, 0, tbl, 0, tbl [end])
  Keyframes are defined with 0s as separators. Do multiple tables before a 0 to have multiple shapes moving per keyframe. 
  Do "hand_[r/l]" instead of a shape index to offset the player's third person hands (useful for reloading). [function]() is called once the keyframe is reached.
  The keyframe system works using an indexed table of animations, containing pointers to animation tables.
  an example on how to use the new keyframed animations is in the base weapon pack's wpns/adsgun.lua and wpns/anims/adsgun.lua.
  
### COMPATIBILITY:
PWB2 has a few ways of communicating with other mods, this section contains all events and exposed information.

Weapon firing event arguments: ("pwb_shot", fire pos, hit location, hit shape, hit player, dmg_world, dmg_plyr)
Player settings can be found at "savegame.mod.pwb.[HERE]" in the registry.

Mods can externally override weapon functions by using the weapon pack formatting with a wpnExtension file defined
