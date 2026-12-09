package editor.ui;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class EditorUI extends FlxTypedSpriteGroup<FlxSprite>
{
    public var timeline(default, null):EditorTimelinePanel;
    public var layerTabs(default, null):EditorLayerTabs;

    public function new(onLayerChanged:String->Void)
    {
        super();
        timeline = new EditorTimelinePanel();
        layerTabs = new EditorLayerTabs(8, 8, onLayerChanged);
        add(timeline);
        add(layerTabs);
    }

    public function setCamera(camera:FlxCamera):Void
    {
        cameras = [camera];
        timeline.cameras = [camera];
        layerTabs.cameras = [camera];
    }
}
