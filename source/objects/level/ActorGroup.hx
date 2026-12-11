package objects.level;

import core.LevelActor;
import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import core.managers.Timeline.TimelineEvent;

class ActorGroup extends LevelActor
{
    var pivotX:Float;
    var pivotY:Float;
    
    public function new(event:TimelineEvent)
    {
        var children:Array<LevelActor> = [];
        var earliestStart:Float = event.time;
        var latestEnd:Float = event.time;
        var rawChildren:Dynamic = event.params == null ? null : Reflect.field(event.params, "children");
        if (rawChildren != null && !Std.isOfType(rawChildren, Array))
            throw 'Invalid actor_group "${event.id}": "children" must be an array.';
            
        if (rawChildren != null)
            for (rawChild in (cast rawChildren : Array<Dynamic>))
            {
                if (rawChild == null || !Reflect.isObject(rawChild) || Std.isOfType(rawChild, Array))
                    throw 'Invalid actor_group "${event.id}": each child must be an event object.';
                var childObject:Dynamic = Reflect.field(rawChild, "object");
                var childTime:Dynamic = Reflect.field(rawChild, "time");
                if (!Std.isOfType(childObject, String) || (!Std.isOfType(childTime, Int) && !Std.isOfType(childTime, Float)))
                    throw 'Invalid actor_group "${event.id}": each child needs a string "object" and numeric "time".';
                    
                var childEvent:TimelineEvent = cast rawChild;
                // Child event times are stored relative to this group's start.
                var runtimeEvent:TimelineEvent = {
                    time: childEvent.time + event.time,
                    object: childEvent.object,
                    id: childEvent.id,
                    persistent: childEvent.persistent,
                    lead: childEvent.lead,
                    params: childEvent.params,
                    tracks: childEvent.tracks
                };
                var child:Null<LevelActor> = ActorManager.createActor(runtimeEvent);
                if (child == null)
                    continue;
                    
                children.push(child);
                earliestStart = Math.min(earliestStart, child.time - child.warningTime);
                latestEnd = Math.max(latestEnd, child.lifeEnd());
            }
            
        var warningTime:Float = Math.max(event.lead ?? 0, event.time - earliestStart);
        var duration:Float = Math.max(0, latestEnd - event.time);
        super(0, 0, event.time, warningTime, duration, 0);
        
        pivotX = ActorManager.num(event, "x", 640);
        pivotY = ActorManager.num(event, "y", 360);
        for (child in children)
            add(child);
            
        duration = Math.max(0, latestEnd - event.time);
    }
    
    override public function transformOriginX():Float
        return pivotX;
        
    override public function transformOriginY():Float
        return pivotY;
        
    override public function applyTimelineMove(moveX:Float, moveY:Float)
        translateLeaves(moveX, moveY);
        
    override public function undoTimelineMove(moveX:Float, moveY:Float)
        translateLeaves(-moveX, -moveY);
        
    public static function selfRegister():Void
    {
        ActorManager.registerActor("actor_group", event -> new ActorGroup(event), EventCategory.Obstacle, [
            {
                key: "x",
                label: "Pivot X",
                kind: Number,
                defaultValue: 640
            },
            {
                key: "y",
                label: "Pivot Y",
                kind: Number,
                defaultValue: 360
            }
        ]);
    }
}
