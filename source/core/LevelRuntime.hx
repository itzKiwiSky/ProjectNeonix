package core;

import core.managers.ActorManager;
import core.managers.EffectManager;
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
    public var palette(default, null):Map<String, FlxColor> = [];
    public var cameraOffsetX(default, null):Float = 0;
    public var cameraOffsetY(default, null):Float = 0;
    
    var all:Array<LevelActor> = [];
    var activeActors:Map<LevelActor, Bool> = [];
    var timelineEvents:Array<TimelineEvent> = [];
    var nextTimelineEvent:Int = 0;
    var currentTime:Float = 0;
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
        actorsColor = FlxColor.fromRGB(act[0], act[1], act[2]);

        palette = [];
        palette.set("actor_color", actorsColor);
        if (data.meta.palette != null)
        {
            for (name in Reflect.fields(data.meta.palette))
            {
                var rgb:Dynamic = Reflect.field(data.meta.palette, name);
                if (Std.isOfType(rgb, Array))
                {
                    var values:Array<Dynamic> = cast rgb;
                    palette.set(name, FlxColor.fromRGB(
                        values.length > 0 ? values[0] : 255,
                        values.length > 1 ? values[1] : 255,
                        values.length > 2 ? values[2] : 255));
                }
            }
        }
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
        timelineEvents = [for (e in data.events) if (e.object == "send_event" || e.object == "transform_actor" || e.object == "kill_actor" || e.object == "palette_color") e];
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
        var actor = ActorManager.createActor(e);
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
            actorsNeedSync = false;
        }

        currentTime = now;
        lastTimelineTime = now;
        
        effects.apply(now);
        applyPaletteToNow(now);
        
        // o grupo só repassa a cor aos sprites quando ela muda, então isso custa quase nada
        for (a in active)
            if (a.tintByActorsColor)
            {
                var keyed = palette.get(a.actorColorKey);
                a.color = keyed == null ? actorsColor : keyed;
            }
    }

    function applyPaletteToNow(now:Float)
    {
        if (data == null)
            return;

        var act:Array<Int> = data.meta.actorsColor ?? DEFAULT_ACTORS;
        palette.set("actor_color", FlxColor.fromRGB(act[0], act[1], act[2]));
        if (data.meta.palette != null)
        {
            for (name in Reflect.fields(data.meta.palette))
            {
                var rgb:Dynamic = Reflect.field(data.meta.palette, name);
                if (Std.isOfType(rgb, Array))
                {
                    var values:Array<Dynamic> = cast rgb;
                    palette.set(name, FlxColor.fromRGB(
                        values.length > 0 ? values[0] : 255,
                        values.length > 1 ? values[1] : 255,
                        values.length > 2 ? values[2] : 255));
                }
            }
        }

        for (e in data.events)
        {
            if (e.object != "palette_color" || e.time > now || e.params == null)
                continue;
            var key:Dynamic = Reflect.field(e.params, "key");
            if (!Std.isOfType(key, String) || key == "")
                continue;
            var r:Dynamic = Reflect.field(e.params, "r");
            var g:Dynamic = Reflect.field(e.params, "g");
            var b:Dynamic = Reflect.field(e.params, "b");
            if (r == null || g == null || b == null)
                continue;
            var duration:Dynamic = Reflect.field(e.params, "duration");
            var dur:Float = duration == null ? 0 : duration;
            var target = FlxColor.fromRGB(Std.int(r), Std.int(g), Std.int(b));
            var base = palette.get(key);
            if (base == null)
                base = actorsColor;
            var t:Float = dur <= 0 ? 1 : Math.max(0, Math.min(1, (now - e.time) / dur));
            var easingName:Dynamic = Reflect.field(e.params, "easing");
            var ease = easingName == null ? null : Shared.easingFunctions.get(easingName);
            if (ease == null)
                ease = Shared.easingFunctions.get("linear");
            palette.set(key, FlxColor.fromRGB(
                Std.int(base.red + (target.red - base.red) * ease(t)),
                Std.int(base.green + (target.green - base.green) * ease(t)),
                Std.int(base.blue + (target.blue - base.blue) * ease(t))));
        }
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
                if (a.event.id == target || actorBelongsToGroup(a, target))
                {
                    if (!a.addTimelineTransform(source))
                        trace('Parâmetros inválidos em transform_actor para o ator "${target}".');
                    found = true;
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
                if (a.event.id == target)
                {
                    a.receiveTimelineKill(source);
                    found = true;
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
            if (Std.isOfType(target, String) && target != "" && a.event.id != target)
                continue;
            a.onTimelineEvent(name, source);
        }
    }

    function actorBelongsToGroup(actor:LevelActor, groupId:String):Bool
    {
        var parent:String = actor.event == null ? null : actor.event.parent;
        while (parent != null && parent != "")
        {
            if (parent == groupId)
                return true;
            var next:String = null;
            for (e in data.events)
                if (e.object == "actor_group" && e.id == parent)
                {
                    next = e.parent;
                    break;
                }
            if (next == null)
                break;
            parent = next;
        }
        return false;
    }
    
    public function collide(obj:FlxObject):Bool
    {
        var any:Bool = false;
        for (a in active)
            if (a.alive && collideActorTree(a, obj))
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
            if (a.alive && hitsActorTree(a, obj))
                return true;
        return false;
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
