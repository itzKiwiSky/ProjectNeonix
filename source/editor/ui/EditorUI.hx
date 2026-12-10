package editor.ui;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import core.managers.ActorManager.FieldDef;
import core.managers.Timeline.TimelineEvent;
import ui.GameUICheckbox;

class EditorUI extends FlxTypedSpriteGroup<FlxSprite>
{
    public var timeline(default, null):EditorTimelinePanel;
    public var layerTabs(default, null):EditorLayerTabs;
    public var collisionCheckbox(default, null):GameUICheckbox;
    public var objectInspector(default, null):EditorObjectInspector;

    public function new(
        onLayerChanged:String->Void,
        onCollisionVisibilityChanged:Bool->Void,
        onObjectFieldChanged:TimelineEvent->FieldDef->Dynamic->Void,
        onObjectTypeChanged:TimelineEvent->String->Void
    )
    {
        super();
        timeline = new EditorTimelinePanel();
        layerTabs = new EditorLayerTabs(8, 8, onLayerChanged);
        collisionCheckbox = new GameUICheckbox(248, 8, "Echo collisions", 160, onCollisionVisibilityChanged);
        objectInspector = new EditorObjectInspector(onObjectFieldChanged, onObjectTypeChanged);
        add(timeline);
        add(layerTabs);
        add(collisionCheckbox);
        add(objectInspector);
    }

    public function setCamera(camera:FlxCamera):Void
    {
        cameras = [camera];
        timeline.setCamera(camera);
        layerTabs.cameras = [camera];
        collisionCheckbox.cameras = [camera];
        objectInspector.setCamera(camera);
    }
}
