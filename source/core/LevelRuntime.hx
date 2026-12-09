package core;

import core.managers.ActorManager;
import core.managers.EffectManager;
import core.LevelActor.EditorCollisionShape;
import flixel.FlxObject;
import core.managers.Timeline.TimelineEvent;
import core.level.Level.LevelData;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.util.FlxColor;

class LevelRuntime
{
    // fallbacks para level antigo sem esses campos no meta
    public static final DEFAULT_BG:Array<Int> = [166, 80, 148];
    public static final DEFAULT_PLATFORM:Array<Int> = [255, 255, 255];
    public static final DEFAULT_ACTORS:Array<Int> = [255, 0, 129];
    
    public var data(default, null):LevelData;
    public var effects(default, null):EffectManager;
    public var active(default, null):FlxTypedGroup<LevelActor>; // só quem está dentro da janela de tempo
    public var actorsColor(default, null):FlxColor = FlxColor.WHITE; // a cor do momento, decidida pelo efeito
    public var cameraOffsetX(default, null):Float = 0;
    public var cameraOffsetY(default, null):Float = 0;
    
    var all:Array<LevelActor> = [];
    var activeActors:Map<LevelActor, Bool> = [];
    var timelineEvents:Array<TimelineEvent> = [];
    var nextTimelineEvent:Int = 0;
    var currentTime:Float = 0;
    var assetRoot:String = "";
    var lastTimelineTime:Null<Float>;
    var actorsNeedSync:Bool = true;
    
    public function new(background:FlxSprite, platform:FlxSprite, camera:FlxCamera)
    {
        active = new FlxTypedGroup<LevelActor>();
        effects = EffectManager.createDefault(background, platform, camera, c -> actorsColor = c, (offsetX, offsetY) ->
        {
            cameraOffsetX = offsetX;
            cameraOffsetY = offsetY;
        });
    }
    
    public function load(data:LevelData)
    {
        clear();
        this.data = data;
        assetRoot = data.assetRoot ?? "";
        
        for (a in ActorManager.createAll(data))
            all.push(a);
            
        applyMeta();
        eventsChanged();
    }
    
    // lê as cores iniciais do meta; o editor chama de novo quando você muda uma delas
    public function applyMeta()
    {
        var bg:Array<Int> = data.meta.backgroundColor ?? DEFAULT_BG;
        var plat:Array<Int> = data.meta.platformColor ?? DEFAULT_PLATFORM;
        var act:Array<Int> = data.meta.actorsColor ?? DEFAULT_ACTORS;
        effects.setBase("bg_color", [bg[0], bg[1], bg[2]]);
        effects.setBase("platform_color", [plat[0], plat[1], plat[2]]);
        effects.setBase("actors_color", [act[0], act[1], act[2]]);
    }
    
    public function clear()
    {
        active.clear();
        for (a in all)
            a.destroy();
        all = [];
        activeActors = [];
        timelineEvents = [];
        nextTimelineEvent = 0;
        currentTime = 0;
        lastTimelineTime = null;
        actorsNeedSync = true;
    }
    
    public function eventsChanged()
    {
        effects.rebuild(data.events);
        timelineEvents = [for (e in data.events) if (e.object == "send_event" || e.object == "transform_actor" || e.object == "kill_actor") e];
        timelineEvents.sort((a, b) ->
        {
            if (a.time != b.time)
                return a.time < b.time ? -1 : 1;
            return data.events.indexOf(a) - data.events.indexOf(b);
        });
        resetAndReplayTimelineEvents(currentTime);
        lastTimelineTime = currentTime;
        actorsNeedSync = true;
    }
        
    public function rebuildActor(e:TimelineEvent)
    {
        removeActorOf(e);
        var actor = ActorManager.createActor(e, assetRoot);
        if (actor != null)
        {
            all.push(actor);
            actorsNeedSync = true;
        }
    }
    
    public function removeActorOf(e:TimelineEvent)
    {
        for (a in all)
        {
            if (a.event == e)
            {
                active.remove(a, true);
                activeActors.remove(a);
                all.remove(a);
                a.destroy();
                return;
            }
        }
    }
    
    public function update(now:Float)
    {
        if (data == null)
            return;

        if (lastTimelineTime == null)
            resetAndReplayTimelineEvents(now);
        else if (now < lastTimelineTime)
        {
            var lastApplied = nextTimelineEvent > 0 ? timelineEvents[nextTimelineEvent - 1] : null;
            if (lastApplied != null && lastApplied.time > now)
                resetAndReplayTimelineEvents(now);
        }
        else
            dispatchTimelineEventsThrough(now);

        if (actorsNeedSync || now != currentTime)
        {
            for (a in all)
            {
                if (a.isInside(now))
                {
                    if (!activeActors.exists(a))
                    {
                        active.add(a);
                        activeActors.set(a, true);
                    }
                }
                else if (activeActors.exists(a))
                {
                    active.remove(a);
                    activeActors.remove(a);
                    a.phase = null;
                }
            }
            sortActiveActors();
            actorsNeedSync = false;
        }

        currentTime = now;
        lastTimelineTime = now;
        
        effects.apply(now);
        
        // o grupo só repassa a cor aos sprites quando ela muda, então isso custa quase nada
        for (a in active)
            if (a.tintByActorsColor)
                a.color = actorsColor;
    }

    function resetAndReplayTimelineEvents(now:Float)
    {
        for (a in all)
        {
            a.resetTimelineEvents();
            a.resetActorTransforms();
            a.resetTimelineLifetime();
        }
        nextTimelineEvent = 0;
        dispatchTimelineEventsThrough(now);
    }

    function dispatchTimelineEventsThrough(now:Float)
    {
        while (nextTimelineEvent < timelineEvents.length && timelineEvents[nextTimelineEvent].time <= now)
        {
            dispatchTimelineEvent(timelineEvents[nextTimelineEvent]);
            nextTimelineEvent++;
        }
    }

    function dispatchTimelineEvent(source:TimelineEvent)
    {
        var target:Dynamic = source.params == null ? null : Reflect.field(source.params, "target");
        if (source.object == "transform_actor")
        {
            if (!Std.isOfType(target, String) || target == "")
            {
                trace("Evento transform_actor precisa de um Target ID.");
                return;
            }

            var found:Bool = false;
            for (a in all)
            {
                var actor:Null<LevelActor> = findTimelineActor(a, target);
                if (actor != null)
                {
                    if (!actor.addTimelineTransform(source))
                        trace('Parâmetros inválidos em transform_actor para o ator "${target}".');
                    found = true;
                }
            }
            if (!found)
                trace('Nenhum ator encontrado com o ID "${target}" para transform_actor.');
            return;
        }

        if (source.object == "kill_actor")
        {
            if (!Std.isOfType(target, String) || target == "")
            {
                trace("Evento kill_actor precisa de um Target ID.");
                return;
            }

            var found:Bool = false;
            for (a in all)
            {
                var actor:Null<LevelActor> = findTimelineActor(a, target);
                if (actor != null)
                {
                    actor.receiveTimelineKill(source);
                    found = true;
                }
            }
            if (!found)
                trace('Nenhum ator encontrado com o ID "${target}" para kill_actor.');
            return;
        }

        var name:Dynamic = source.params == null ? null : Reflect.field(source.params, "name");
        if (!Std.isOfType(name, String) || name == "")
            return;

        if (target != null && !Std.isOfType(target, String))
        {
            trace('Target inválido no evento de timeline "${name}".');
            return;
        }
        for (a in all)
        {
            if (Std.isOfType(target, String) && target != "")
            {
                var actor:Null<LevelActor> = findTimelineActor(a, target);
                if (actor != null)
                    actor.onTimelineEvent(name, source);
                continue;
            }
            a.onTimelineEvent(name, source);
        }
    }

    function findTimelineActor(root:LevelActor, id:String):Null<LevelActor>
    {
        var actor:Null<LevelActor> = root.findActor(id);
        if (actor != null)
            return actor;
        if (root.event != null && root.event.id == id)
            return root;
        return null;
    }

    function sortActiveActors():Void
    {
        var original:Array<LevelActor> = active.members.copy();
        var originalIndexes:Map<LevelActor, Int> = [];
        for (index in 0...original.length)
            if (original[index] != null)
                originalIndexes.set(original[index], index);

        active.members.sort((first, second) ->
        {
            if (first == null)
                return second == null ? 0 : 1;
            if (second == null)
                return -1;

            var firstBackground:Bool = first.event != null && first.event.layer == "background";
            var secondBackground:Bool = second.event != null && second.event.layer == "background";
            if (firstBackground != secondBackground)
                return firstBackground ? -1 : 1;
            return (originalIndexes.get(first) ?? 0) - (originalIndexes.get(second) ?? 0);
        });
    }
    
    public function collide(obj:FlxObject):Bool
    {
        var any:Bool = false;
        for (a in active)
            if (a.alive && a.collidable && collideActorTree(a, obj))
                any = true;
        return any;
    }
    
    function collideActorTree(actor:LevelActor, obj:FlxObject):Bool
    {
        var any:Bool = actor.collide(obj);
        for (member in actor.members)
        {
            var child:LevelActor = Std.downcast(member, LevelActor);
            if (child != null && child.alive && collideActorTree(child, obj))
                any = true;
        }
        return any;
    }

    public function hits(obj:FlxBasic):Bool
    {
        for (a in active)
            if (a.alive && a.collidable && hitsActorTree(a, obj))
                return true;
        return false;
    }

    public function editorCollisionShapes():Array<EditorCollisionShape>
    {
        var shapes:Array<EditorCollisionShape> = [];
        for (actor in active)
            if (actor.alive && actor.collidable)
                collectEditorCollisionShapes(actor, shapes);
        return shapes;
    }

    function collectEditorCollisionShapes(actor:LevelActor, shapes:Array<EditorCollisionShape>):Void
    {
        for (shape in actor.editorCollisionShapes())
            shapes.push(shape);
        for (member in actor.members)
        {
            var child:LevelActor = Std.downcast(member, LevelActor);
            if (child != null && child.alive && child.collidable)
                collectEditorCollisionShapes(child, shapes);
        }
    }

    function hitsActorTree(actor:LevelActor, obj:FlxBasic):Bool
    {
        if (actor.hits(obj))
            return true;
        for (member in actor.members)
        {
            var child:LevelActor = Std.downcast(member, LevelActor);
            if (child != null && child.alive && hitsActorTree(child, obj))
                return true;
        }
        return false;
    }
}
