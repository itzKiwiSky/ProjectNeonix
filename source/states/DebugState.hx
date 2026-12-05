package states;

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
    var terminal:Terminal;
    
    var vignette:FlxSprite;
    var transition:FlxSprite;
    
    override function create()
    {
        FlxG.camera.bgColor = 0xFF333333;
        
        var spr:FlxSprite = new TransitionSprite();
        spr.screenCenter();
        add(spr);
        
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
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

class TransitionSprite extends FlxSprite
{
    public function new()
    {
        super();
        
        makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT);
        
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
