package ui.composite;

import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.FlxSprite;
import ui.GameUIEventController.EngineUIEvent;

class GameUIColorPicker extends GameUIBox implements EngineUIEvent
{
    public static final COLOR_UPDATED:String = "ui_color_updated";
    
    var displayColor:FlxSprite;
    
    final padding:Float = 8;
    
    var lastX:Float = 0;
    var lastY:Float = 0;
    var rowY:Float = 0;
    var rowHeight:Float = 0;
    
    public function new()
    {
        super(0, 0, 512, 400);
        
        lastX = padding;
        lastY = padding;
        rowY = padding;
        
        displayColor = new FlxSprite();
        displayColor.makeGraphic(1, 1, FlxColor.WHITE);
        displayColor.setGraphicSize(width - padding * 2, 128);
        displayColor.updateHitbox();
        addBelow(displayColor);
        
        var testText:FlxText = new FlxText();
        testText.size = 16;
        testText.text = "Hello world";
        addBelow(testText);
        
        addSameLine(testText.clone());
    }
    
    function addBelow(obj:FlxSprite)
    {
        obj.x = padding;
        obj.y = lastY;
        add(obj);
        
        rowY = obj.y;
        rowHeight = obj.height;
        lastX = obj.x + obj.width + padding;
        lastY = rowY + rowHeight + padding;
    }
    
    function addSameLine(obj:FlxSprite)
    {
        obj.x = lastX;
        obj.y = rowY;
        add(obj);
        
        rowHeight = Math.max(rowHeight, obj.height);
        lastX = obj.x + obj.width + padding;
        lastY = rowY + rowHeight + padding;
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
    
    public function UIEvent(id:String, sender:Dynamic) {}
}
