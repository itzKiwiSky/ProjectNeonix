package ui;

import flixel.text.FlxText;
import ui.GameUIEventController.EngineUIEvent;

class GameUIWindow extends GameUIBox implements EngineUIEvent
{
    public static final WINDOW_MOVED:String = "ui_window_moved";
    public static final WINDOW_RESIZED:String = "ui_window_resized";
    public static final WINDOW_MINIMIZED:String = "ui_window_minimized";
    public static final WINDOW_CLOSED:String = "ui_window_closed";
    
    public var title(default, set) = "Default";
    
    var spriteText:FlxText;
    
    public function new(width:Int, height:Int)
    {
        super(0, 0, width, height);
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
    
    public function set_title(v:String):String
    {
        if (v == null)
            title = "Default";
        else
            title = v;
        return title;
    }
    
    public function UIEvent(id:String, sender:Dynamic) {}
}
