package states.substates;

import flixel.FlxG;
import flixel.util.FlxColor;
import flixel.FlxCamera;
import flixel.FlxSubState;

class PausedSubstate extends FlxSubState
{
    public var subCamera:FlxCamera;
    
    override function create()
    {
        subCamera = new FlxCamera();
        subCamera.bgColor = FlxColor.TRANSPARENT; // Optional semi-transparent background
        FlxG.cameras.add(subCamera, false);
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
}
