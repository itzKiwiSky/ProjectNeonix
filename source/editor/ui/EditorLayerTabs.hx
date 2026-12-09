package editor.ui;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.util.FlxColor;
import ui.GameUIButton;

class EditorLayerTabs extends FlxTypedSpriteGroup<FlxSprite>
{
    public var selectedLayer(default, null):String = "gameplay";
    public var onLayerChanged: String->Void;

    var gameplayButton:GameUIButton;
    var backgroundButton:GameUIButton;

    public function new(x:Float, y:Float, onLayerChanged:String->Void)
    {
        super(x, y);
        this.onLayerChanged = onLayerChanged;

        gameplayButton = new GameUIButton(0, 0, "Gameplay", () -> selectLayer("gameplay"), 112, 28);
        backgroundButton = new GameUIButton(118, 0, "Background", () -> selectLayer("background"), 112, 28);
        add(gameplayButton);
        add(backgroundButton);
        updateButtonStyles();
    }

    public function selectLayer(layer:String):Void
    {
        if (layer != "gameplay" && layer != "background")
            return;
        if (selectedLayer == layer)
            return;

        selectedLayer = layer;
        updateButtonStyles();
        if (onLayerChanged != null)
            onLayerChanged(layer);
    }

    function updateButtonStyles():Void
    {
        styleButton(gameplayButton, selectedLayer == "gameplay");
        styleButton(backgroundButton, selectedLayer == "background");
    }

    static function styleButton(button:GameUIButton, selected:Bool):Void
    {
        button.normalStyle.bgColor = selected ? 0xFF61C6D9 : 0xFFAAAAAA;
        button.normalStyle.textColor = FlxColor.BLACK;
        button.hoverStyle.bgColor = selected ? 0xFF83DBE9 : FlxColor.WHITE;
        button.hoverStyle.textColor = FlxColor.BLACK;
    }
}
