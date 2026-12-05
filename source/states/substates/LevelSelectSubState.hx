package states.substates;

import core.MusicSyncedSubstate;
import flixel.FlxSubState;
import flixel.util.FlxGradient;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxSprite;
import core.MusicSyncedState;

class LevelSelectState extends MusicSyncedSubstate
{
    var beatCount:Int = 0;
    
    override function create()
    {
        FlxG.camera.bgColor = 0xFF090312;
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
    
    override function onBeatHit()
    {
        beatCount++;
    }
}

class Vignette extends FlxSprite
{
    public function new()
    {
        super();
        makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT);
        
        final wid:Int = 256;
        stamp(FlxGradient.createGradientFlxSprite(FlxG.width, wid, [FlxColor.TRANSPARENT, FlxColor.BLACK]), 0, FlxG.height - wid);
        stamp(FlxGradient.createGradientFlxSprite(FlxG.width, wid, [FlxColor.BLACK, FlxColor.TRANSPARENT]), 0, 0);
        stamp(FlxGradient.createGradientFlxSprite(wid, FlxG.height, [FlxColor.BLACK, FlxColor.TRANSPARENT], 1, 0), 0, 0);
        stamp(FlxGradient.createGradientFlxSprite(wid, FlxG.height, [FlxColor.TRANSPARENT, FlxColor.BLACK], 1, 0), FlxG.width - wid, 0);
    }
}
