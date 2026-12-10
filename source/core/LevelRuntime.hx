package core;

import core.managers.ActorManager;
import core.managers.EffectManager;
import flixel.FlxObject;
import core.managers.Timeline.TimelineEvent;
import core.level.Level;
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
    public var channelColors(default, null):Map<String, FlxColor> = [];
    public var cameraOffsetX(default, null):Float = 0;
    public var cameraOffsetY(default, null):Float = 0;
    
    var background:FlxSprite;
    var platform:FlxSprite;
    var all:Array<LevelActor> = [];
    var activeActors:Map<LevelActor, Bool> = [];
    var timelineEvents:Array<TimelineEvent> = [];
    var timelineEventOrder:Map<TimelineEvent, Int> = [];
    var nextTimelineEvent:Int = 0;
    var currentTime:Float = 0;
    var lastTimelineTime:Null<Float>;
    var actorsNeedSync:Bool = true;
    
    public function new(background:FlxSprite, platform:FlxSprite, camera:FlxCamera)
    {
        this.background = background;
        this.platform = platform;
        active = new FlxTypedGroup<LevelActor>();
        effects = EffectManager.createDefault(background, platform, camera, c -> actorsColor = c, (offsetX, offsetY) ->
        {
            cameraOffsetX = offsetX;
            cameraOffsetY = offsetY;
        }, (id:String, color:FlxColor) -> channelColors.set(id, color));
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
        var channels = Level.ensureColorChannels(data.meta);
        var bg:Array<Int> = data.meta.backgroundColor ?? DEFAULT_BG;
        var plat:Array<Int> = data.meta.platformColor ?? DEFAULT_PLATFORM;
        var act:Array<Int> = data.meta.actorsColor ?? DEFAULT_ACTORS;
        effects.setBase("bg_color", [bg[0], bg[1], bg[2]]);
        effects.setBase("platform_color", [plat[0], plat[1], plat[2]]);
        effects.setBase("actors_color", [act[0], act[1], act[2]]);
        effects.setColorChannels(channels);
        for (channel in channels)
            channelColors.set(channel.id, FlxColor.fromRGB(channel.color[0], channel.color[1], channel.color[2]));
        effects.rebuild(flattenEvents(data.events));
    }
    
    public function clear()
    {
        active.clear();
        channelColors = [];
        for (a in all)
            a.destroy();
        all = [];
        activeActors = [];
        timelineEvents = [];
        timelineEventOrder = [];
        nextTimelineEvent = 0;
        currentTime = 0;
        lastTimelineTime = null;
        actorsNeedSync = true;
    }
    
    public function eventsChanged()
    {
        var flattenedEvents:Array<TimelineEvent> = flattenEvents(data.events);
        effects.rebuild(flattenedEvents);
        timelineEvents = [for (e in flattenedEvents) if (e.object == "send_event" || e.object == "transform_actor" || e.object == "kill_actor" || e.object == "alpha") e];
        timelineEventOrder = [];
        for (i in 0...timelineEvents.length)
            timelineEventOrder.set(timelineEvents[i], i);
        timelineEvents.sort((a, b) ->
        {
            if (a.time != b.time)
                return a.time < b.time ? -1 : 1;
            return (timelineEventOrder.get(a) ?? 0) - (timelineEventOrder.get(b) ?? 0);
        });
        resetAndReplayTimelineEvents(currentTime);
        lastTimelineTime = currentTime;
        actorsNeedSync = true;
    }

    function flattenEvents(events:Array<TimelineEvent>, timeOffset:Float = 0):Array<TimelineEvent>
    {
        var flattened:Array<TimelineEvent> = [];
        for (source in events)
        {
            var absoluteTime:Float = source.time + timeOffset;
            if (source.object == "actor_group")
            {
                var children:Dynamic = source.params == null ? null : Reflect.field(source.params, "children");
                // Nested event times become absolute before entering shared runtime timelines.
                if (Std.isOfType(children, Array))
                    flattened = flattened.concat(flattenEvents(cast children, absoluteTime));
                continue;
            }

            flattened.push({
                time: absoluteTime,
                object: source.object,
                id: source.id,
                persistent: source.persistent,
                lead: source.lead,
                params: source.params,
                tracks: source.tracks
            });
        }
        return flattened;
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
        channelColors.set(Level.BACKGROUND_CHANNEL, background.color);
        channelColors.set(Level.PLATFORM_CHANNEL, platform.color);
        channelColors.set(Level.ACTOR_COLOR_CHANNEL, actorsColor);

        for (a in active)
            applyActorColor(a, Level.ACTOR_COLOR_CHANNEL);
    }

    function applyActorColor(actor:LevelActor, inheritedChannel:String)
    {
        var assignedChannel:Dynamic = actor.event == null || actor.event.params == null ? null : Reflect.field(actor.event.params, "colorChannel");
        var channel:String = Std.isOfType(assignedChannel, String) && assignedChannel != "" ? assignedChannel : inheritedChannel;
        var hasActorChildren:Bool = false;
        for (member in actor.members)
            if (Std.downcast(member, LevelActor) != null)
                hasActorChildren = true;

        if (hasActorChildren)
        {
            for (member in actor.members)
            {
                var child:LevelActor = Std.downcast(member, LevelActor);
                if (child != null)
                    applyActorColor(child, channel);
            }
        }
        else if (actor.tintByActorsColor)
            actor.color = channelColors.get(channel) ?? actorsColor;
    }

    function resetAndReplayTimelineEvents(now:Float)
    {
        forEachActor(a ->
        {
            a.resetTimelineEvents();
            a.resetActorTransforms();
            a.resetTimelineLifetime();
        });
        nextTimelineEvent = 0;
        dispatchTimelineEventsThrough(now);
    }

    function forEachActor(callback:LevelActor->Void)
    {
        function visit(actor:LevelActor)
        {
            callback(actor);
            for (member in actor.members)
            {
                var child:LevelActor = Std.downcast(member, LevelActor);
                if (child != null)
                    visit(child);
            }
        }

        for (actor in all)
            visit(actor);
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
            forEachActor(a ->
            {
                if (a.event.id == target)
                {
                    if (!a.addTimelineTransform(source))
                        trace('Parâmetros inválidos em transform_actor para o ator "${target}".');
                    found = true;
                }
            });
            if (!found)
                trace('Nenhum ator encontrado com o ID "${target}" para transform_actor.');
            return;
        }

        if (source.object == "alpha")
        {
            if (!Std.isOfType(target, String) || target == "")
            {
                trace("Evento alpha precisa de um Target ID.");
                return;
            }

            var found:Bool = false;
            forEachActor(a ->
            {
                if (a.event.id == target)
                {
                    if (!a.addTimelineAlpha(source))
                        trace('Parâmetros inválidos em alpha para o ator "${target}".');
                    found = true;
                }
            });
            if (!found)
                trace('Nenhum ator encontrado com o ID "${target}" para alpha.');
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
            forEachActor(a ->
            {
                if (a.event.id == target)
                {
                    a.receiveTimelineKill(source);
                    found = true;
                }
            });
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
        forEachActor(a ->
        {
            if (Std.isOfType(target, String) && target != "" && a.event.id != target)
                return;
            a.onTimelineEvent(name, source);
        });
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
