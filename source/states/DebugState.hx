package states;

import ui.composite.GameUIColorPicker;
import flixel.FlxG;
import objects.core.Terminal;
import flixel.FlxState;

class DebugState extends FlxState
{
    var terminal:Terminal;
    
    override function create()
    {
        /*terminal = new Terminal(FlxG.width, FlxG.height, "assets/embed/fonts/ibmvga.ttf", 32);
            add(terminal);

            terminal.print("Hello World", 1, 1); */
        
        FlxG.camera.bgColor = 0xFF333333;
        
        var colorPicker:GameUIColorPicker = new GameUIColorPicker();
        add(colorPicker);
        
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
}
