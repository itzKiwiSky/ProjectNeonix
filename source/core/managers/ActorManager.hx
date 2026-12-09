package core.managers;

import flixel.FlxCamera;
import flixel.system.FlxAssets.FlxShader;
import flixel.FlxSprite;
import flixel.FlxG;
import core.managers.Timeline.TimelineEvent;
import core.level.Level.LevelData;
import core.level.Level.ActorPrefab;
import core.level.Level.PrefabNode;
import core.PrefabActor;

typedef ActorFactory = TimelineEvent->LevelActor;

enum EventCategory
{
    Obstacle;
    Map;
}

enum FieldKind
{
    Number; // time, lead, duration...
    Checkbox; // randomX, randomY
    DropdownString;
    Text;
}

// onde o valor do campo mora
enum FieldTarget
{
    Params; // selectedEvent.params.<key>
    Root; // selectedEvent.<key>, tipo time e lead
}

typedef FieldDef =
{
    var key:String;
    var label:String;
    var kind:FieldKind;
    var ?target:FieldTarget; // se omitido, é Params
    var ?step:Float; // quanto o stepper anda (padrão 10)
    var ?active:Bool;
    var ?defaultValue:Dynamic; // usado quando o campo não existe no evento
    var ?options:Array<String>;
    var ?min:Float; // menor valor do stepper (padrão 0)
    var ?decimals:Int; // casas decimais exibidas (padrão 0)
    var ?max:Float;
}

typedef ActorEntry =
{
    var factory:ActorFactory;
    var category:EventCategory;
    var fields:Array<FieldDef>;
}

class ActorManager
{
    static var registeredActors:Map<String, ActorEntry> = [];
    static var registeredPrefabs:Map<String, ActorPrefab> = [];
    static var initialized:Bool = false;
    
    public static var randomizePositions:Bool = true;
    
    static inline var RANDOM_MARGIN:Float = 64;
    
    public static var defaultCamera:Null<FlxCamera>;
    
    public static function init()
    {
        if (initialized)
            return;
        initialized = true;
        
        ActorAutoRegisterMacro.run("objects.level");
        registerMapEvent("send_event", [
            {
                key: "name",
                label: "Event",
                kind: Text,
                defaultValue: "event"
            },
            {
                key: "target",
                label: "Target ID",
                kind: Text,
                defaultValue: ""
            },
            {
                key: "payload",
                label: "Payload",
                kind: Text,
                defaultValue: ""
            }
        ]);
        registerMapEvent("transform_actor", [
            {
                key: "target",
                label: "Target ID",
                kind: Text,
                defaultValue: ""
            },
            {
                key: "property",
                label: "Property",
                kind: DropdownString,
                options: ["move_x", "move_y", "rotate", "scale_x", "scale_y"],
                defaultValue: "move_x"
            },
            {
                key: "value",
                label: "Value",
                kind: Number,
                step: 1,
                decimals: 2,
                min: -999999,
                defaultValue: 1
            },
            {
                key: "relative",
                label: "Relative",
                kind: Checkbox,
                defaultValue: false
            },
            {
                key: "duration",
                label: "Duration",
                kind: Number,
                step: 100,
                defaultValue: 500
            },
            {
                key: "easing",
                label: "Easing",
                kind: DropdownString,
                options: EffectManager.easingNames(),
                defaultValue: "linear"
            }
        ]);
        registerMapEvent("kill_actor", [
            {
                key: "target",
                label: "Target ID",
                kind: Text,
                defaultValue: ""
            }
        ]);
    }

    public static function importPrefabs(prefabs:Dynamic):Void
    {
        registeredPrefabs = [];
        if (prefabs == null || !Reflect.isObject(prefabs))
            return;

        for (id in Reflect.fields(prefabs))
        {
            var value:Dynamic = Reflect.field(prefabs, id);
            if (value == null || !Reflect.isObject(value) || Reflect.field(value, "root") == null)
            {
                trace('Prefab "${id}" inválido: campo "root" ausente.');
                continue;
            }
            registeredPrefabs.set(id, cast value);
        }
    }
    
    public static function getActorNames():Array<String>
    {
        final keys:Array<String> = [];
        for (k => _ in registeredActors)
            keys.push(k);
        for (k => _ in registeredPrefabs)
            if (!registeredActors.exists(k))
                keys.push(k);
        keys.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
        return keys;
    }
    
    static function paramOf(e:TimelineEvent, key:String):Dynamic
        return e.params == null ? null : Reflect.field(e.params, key);
        
    public static function posX(e:TimelineEvent):Float
    {
        if (randomizePositions && paramOf(e, "useRandomX") == true)
            return FlxG.random.float(RANDOM_MARGIN, FlxG.width - RANDOM_MARGIN);
        return paramOf(e, "x") ?? FlxG.width * 0.5;
    }
    
    public static function posY(e:TimelineEvent):Float
    {
        if (randomizePositions && paramOf(e, "useRandomY") == true)
            return FlxG.random.float(RANDOM_MARGIN, FlxG.height - RANDOM_MARGIN);
        return paramOf(e, "y") ?? FlxG.height * 0.5;
    }
    
    // monta o params de um evento novo a partir dos defaultValue do tipo
    public static function defaultParams(id:String):Dynamic
    {
        var params:Dynamic = {};
        for (f in fieldsOf(id))
            Reflect.setField(params, f.key, f.defaultValue);
        var prefab:Null<ActorPrefab> = registeredPrefabs.get(id);
        if (prefab != null && prefab.defaultParams != null)
            for (key in Reflect.fields(prefab.defaultParams))
                Reflect.setField(params, key, Reflect.field(prefab.defaultParams, key));
        return params;
    }
    
    public static inline function registerActor(id:String, factory:ActorFactory, category:EventCategory = Obstacle, fields:Array<FieldDef> = null)
        registeredActors.set(id, {factory: factory, category: category, fields: fields ?? []});
        
    public static inline function registerMapEvent(id:String, fields:Array<FieldDef>)
        registeredActors.set(id, {factory: null, category: Map, fields: fields});
        
    public static function categoryOf(id:String):Null<EventCategory>
    {
        var entry = registeredActors.get(id);
        if (entry == null && registeredPrefabs.exists(id))
            return Obstacle;
        return entry == null ? null : entry.category;
    }
    
    public static function createActor(e:TimelineEvent, assetRoot:String = ""):Null<LevelActor>
    {
        var entry = registeredActors.get(e.object);
        if (entry == null)
        {
            var prefab:Null<ActorPrefab> = registeredPrefabs.get(e.object);
            if (prefab != null)
            {
                var prefabActor:LevelActor = new PrefabActor(prefab, posX(e), posY(e), e, assetRoot);
                prefabActor.event = e;
                prefabActor.collidable = prefabActor.collidable && e.layer != "background";
                prefabActor.forEach((s:FlxSprite) -> s.cameras = [defaultCamera]);
                return prefabActor;
            }
            trace('Actor "${e.object}" não registrado, ignorando.');
            return null;
        }
        
        if (entry.factory == null)
            return null;
            
        var actor:LevelActor = entry.factory(e);
        actor.event = e;
        actor.collidable = actor.collidable && e.layer != "background";
        actor.forEach((s:FlxSprite) -> s.cameras = [defaultCamera]);
        return actor;
    }
    
    public static function num(e:TimelineEvent, key:String, def:Float):Float
    {
        var v:Dynamic = paramOf(e, key);
        return v == null ? def : v;
    }
    
    public static function namesOf(category:EventCategory):Array<String>
    {
        var names:Array<String> = [];
        for (id => entry in registeredActors)
            if (entry.category == category)
                names.push(id);
        if (category == Obstacle)
            for (id => _ in registeredPrefabs)
                if (!registeredActors.exists(id))
                    names.push(id);
        names.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
        return names;
    }
    
    public static function fieldsOf(id:String):Array<FieldDef>
    {
        var entry = registeredActors.get(id);
        return entry == null ? [] : entry.fields;
    }
    
    public static function createAll(levelData:LevelData):Array<LevelActor>
    {
        var actors:Array<LevelActor> = [];
        importPrefabs(levelData.prefabs);
        for (e in levelData.events)
        {
            var actor = createActor(e, levelData.assetRoot ?? "");
            if (actor != null)
                actors.push(actor);
        }
        return actors;
    }
}
