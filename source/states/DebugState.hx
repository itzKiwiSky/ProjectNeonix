package states;

import states.substates.LevelSelectSubState.LevelSelectSubstate;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.math.FlxPoint;
import flixel.util.FlxSpriteUtil;
import flixel.util.FlxColor;
import flixel.util.FlxGradient;
import flixel.FlxSprite;
import ui.composite.GameUIColorPicker;
import flixel.FlxG;
import objects.core.Terminal;
import flixel.FlxState;

class DebugState extends FlxState
{
    static inline var OVERLAP:Float = 256;
    
    override function create()
    {
        super.create();
        
        openSubState(new LevelSelectSubstate());
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
}
