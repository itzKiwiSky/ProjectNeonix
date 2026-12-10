package ui.composite;

import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import ui.GameUIBox;
import ui.GameUIEventController;
import ui.GameUIEventController.EngineUIEvent;
import ui.GameUIInputText;

class GameUIColorPicker extends GameUIBox implements EngineUIEvent
{
    public static final COLOR_UPDATED:String = "ui_color_updated";

    public var onChange:Array<Int>->Void;

    var displayColor:FlxSprite;
    var channels:Array<GameUIInputText> = [];

    public function new(x:Float = 0, y:Float = 0, color:Array<Int> = null, ?onChange:Array<Int>->Void)
    {
        super(x, y, 142, 32);
        canMove = false;
        canMinimize = false;
        broadcastBoxEvents = false;
        bg.alpha = 0;
        this.onChange = onChange;

        displayColor = new FlxSprite(0, 7);
        displayColor.makeGraphic(18, 18, FlxColor.WHITE);
        add(displayColor);

        var channelNames:Array<String> = ["R", "G", "B"];
        for (i in 0...3)
        {
            var index:Int = i;
            var xPos:Float = 24 + i * 38;
            add(new FlxText(xPos, 0, 34, channelNames[i], 8));

            var input:GameUIInputText = new GameUIInputText(xPos, 10, 34, "255", 10);
            input.maxLength = 3;
            input.customFilterPattern = ~/[^0-9]*/g;
            input.onChange = (oldValue:String, newValue:String) ->
            {
                var parsed:Null<Int> = Std.parseInt(newValue);
                var values:Array<Int> = getColor();
                values[index] = parsed == null ? 0 : parsed;
                setColor(values, true);
            };
            channels.push(input);
            add(input);
        }

        setColor(color == null ? [255, 255, 255] : color);
    }

    public function getColor():Array<Int>
        return [for (channel in channels) Std.int(FlxMath.bound(Std.parseInt(channel.text) ?? 0, 0, 255))];

    public function setColor(color:Array<Int>, notify:Bool = false)
    {
        if (color == null || color.length < 3)
            throw "A color picker value must contain three RGB channels.";

        var values:Array<Int> = [];
        for (i in 0...3)
        {
            var value:Int = Std.int(FlxMath.bound(color[i], 0, 255));
            values.push(value);
            channels[i].text = Std.string(value);
        }
        displayColor.color = FlxColor.fromRGB(values[0], values[1], values[2]);

        if (notify && onChange != null)
            onChange(values.copy());
        if (notify)
            GameUIEventController.event(COLOR_UPDATED, this);
    }

    public function blur()
    {
        for (channel in channels)
            if (GameUIInputText.focusOn == channel)
                GameUIInputText.focusOn = null;
    }

    public function UIEvent(id:String, sender:Dynamic) {}
}
