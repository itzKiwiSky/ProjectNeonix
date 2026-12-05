package states.substates;

import flixel.util.FlxSpriteUtil;
import flixel.math.FlxPoint;
import core.MusicSyncedSubstate;
import flixel.util.FlxGradient;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxSprite;

class LevelSelectState extends MusicSyncedSubstate
{
    var beatCount:Int = 0;
    var vignette:FlxSprite;
    
    override function create()
    {
        FlxG.camera.bgColor = 0xFF090312;
        
        vignette = new FlxSprite();
        vignette.makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT);
        
        final wid:Int = 256;
        vignette.stamp(FlxGradient.createGradientFlxSprite(FlxG.width, wid, [FlxColor.TRANSPARENT, FlxColor.BLACK]), 0, FlxG.height - wid);
        vignette.stamp(FlxGradient.createGradientFlxSprite(FlxG.width, wid, [FlxColor.BLACK, FlxColor.TRANSPARENT]), 0, 0);
        vignette.stamp(FlxGradient.createGradientFlxSprite(wid, FlxG.height, [FlxColor.BLACK, FlxColor.TRANSPARENT], 1, 0), 0, 0);
        vignette.stamp(FlxGradient.createGradientFlxSprite(wid, FlxG.height, [FlxColor.TRANSPARENT, FlxColor.BLACK], 1, 0), FlxG.width - wid, 0);
        vignette.updateHitbox();
        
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

class TransitionSprite extends FlxSprite
{
    public function new()
    {
        super();
        
        makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT);
        updateHitbox();
        
        final vertices:Array<FlxPoint> = [
            FlxPoint.get(0, 0),
            FlxPoint.get(FlxG.width, 0),
            FlxPoint.get(FlxG.width - 360, FlxG.height),
            FlxPoint.get(0, FlxG.height),
        ];
        
        FlxSpriteUtil.drawPolygon(this, vertices, 0xFF090312);
        
        for (v in vertices)
            v.destroy();
    }
}
