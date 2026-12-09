package editor.ui;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import ui.GameUICheckbox;

class EditorUI extends FlxTypedSpriteGroup<FlxSprite>
{
    public var timeline(default, null):EditorTimelinePanel;
    public var layerTabs(default, null):EditorLayerTabs;
    public var collisionCheckbox(default, null):GameUICheckbox;

    public function new(onLayerChanged:String->Void, onCollisionVisibilityChanged:Bool->Void)
    {
        super();
        timeline = new EditorTimelinePanel();
        layerTabs = new EditorLayerTabs(8, 8, onLayerChanged);
        collisionCheckbox = new GameUICheckbox(248, 8, "Echo collisions", 160, onCollisionVisibilityChanged);
        add(timeline);
        add(layerTabs);
        add(collisionCheckbox);
    }

    public function setCamera(camera:FlxCamera):Void
    {
        cameras = [camera];
        timeline.cameras = [camera];
        layerTabs.cameras = [camera];
        collisionCheckbox.cameras = [camera];
    }
}
