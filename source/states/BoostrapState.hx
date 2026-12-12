package states;

import core.save.UserPreferences;
import core.save.SaveUtils;
import flixel.FlxG;
import flixel.FlxState;

/**
 * This class is a main foundation for the game, is the second step of configuration before the `Main` setup
 * it configures the save system and also set the current state.
 */
class BoostrapState extends FlxState
{
    override function create()
    {
        SaveUtils.bind("nx_aethera");
        SaveUtils.applyDefaults(UserPreferences);
        FlxG.switchState(() -> new CustomizationState());
    }
}
