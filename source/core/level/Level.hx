package core.level;

import haxe.Json;
import haxe.io.Path;
import core.managers.Timeline.TimelineEvent;
import core.utils.Paths;
import core.utils.Paths.PathScheme;
#if sys
import sys.FileSystem;
import sys.io.File;
import openfl.filesystem.File as OpenFlFile;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
#end
import openfl.utils.Assets as OpenFlAssets;

typedef DifficultyMetaData =
{
    var stars:Int;
    var label:String;
}

typedef LevelMetaData =
{
    var title:String;
    var artist:String;
    var charter:String;
    var songFilename:String;
    var description:String;
    var backgroundID:Int;
    var backgroundColor:Array<Int>;
    var platformColor:Array<Int>;
    var actorsColor:Array<Int>;
    var bpm:Float;
    var songStarting:Float;
    var songEnding:Float;
    var stars:Int; // count 1 - 10
    var startPreview:Float;
}

typedef EditorMeta =
{
    var audioPath:String;
    var lastSavedTime:Float;
    var ?eventLanes:Array<Null<Int>>;
}

typedef PrefabNode =
{
    var ?id:String;
    var ?kind:String;
    var ?asset:String;
    var ?collidable:Bool;
    var ?x:Float;
    var ?y:Float;
    var ?width:Float;
    var ?height:Float;
    var ?color:Array<Int>;
    var ?scaleX:Float;
    var ?scaleY:Float;
    var ?rotation:Float;
    var ?drawOrder:Int;
    var ?alpha:Float;
    var ?visible:Bool;
    var ?params:Dynamic;
    var ?children:Array<PrefabNode>;
}

typedef ActorPrefab =
{
    var root:PrefabNode;
    var ?collidable:Bool;
    var ?defaultParams:Dynamic;
}

typedef LevelData =
{
    var meta:LevelMetaData;
    var events:Array<TimelineEvent>;
    var ?prefabs:Dynamic;
    var ?assetRoot:String;
    var ?editorMeta:EditorMeta;
}

class Level
{
    public inline static function emptyEditorMetadata():EditorMeta
        return {
            audioPath: "",
            lastSavedTime: 0,
            eventLanes: [],
        }
        
    public inline static function emptyLevel():LevelData
        return {
            meta: {
                title: "",
                artist: "",
                charter: "",
                songFilename: "",
                description: "",
                backgroundID: 2,
                backgroundColor: [62, 118, 158],
                platformColor: [186, 211, 230],
                actorsColor: [255, 255, 255],
                bpm: 100.0,
                songStarting: 0.0,
                songEnding: -1.0,
                stars: 0,
                startPreview: 0,
            },
            events: [],
            prefabs: {},
            assetRoot: "",
            editorMeta: emptyEditorMetadata(),
        }

    public static function loadPrefab(filename:String):ActorPrefab
    {
        var json:String;
        if (Path.isAbsolute(filename))
        {
            #if sys
            var file:OpenFlFile = new OpenFlFile(filename);
            var stream:FileStream = new FileStream();
            stream.open(file, FileMode.READ);
            json = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            #else
            throw 'Cannot load an external prefab on this target: "$filename".';
            #end
        }
        else
        {
            if (!OpenFlAssets.exists(filename))
                throw 'Prefab asset not found: "$filename".';
            json = OpenFlAssets.getText(filename);
        }

        var prefab:Dynamic = Json.parse(json);
        if (prefab == null || !Reflect.isObject(prefab) || Reflect.field(prefab, "root") == null)
            throw 'Invalid prefab file: "$filename". Expected an object containing "root".';
        return cast prefab;
    }

    public static function savePrefab(filename:String, prefab:ActorPrefab):Void
    {
        #if sys
        var directory:String = Path.directory(filename);
        if (directory != "" && !FileSystem.exists(directory))
            FileSystem.createDirectory(directory);
        File.saveContent(filename, Json.stringify(prefab));
        #else
        throw 'Cannot save an external prefab on this target: "$filename".';
        #end
    }

    public static function importPrefab(level:LevelData, id:String, filename:String):Void
    {
        if (id == null || id == "")
            throw "Prefab import requires an ID.";
        var prefab:ActorPrefab = loadPrefab(filename);
        if (level.prefabs == null)
            level.prefabs = {};
        Reflect.setField(level.prefabs, id, prefab);
    }
        
    public static function loadJsonData(filename:String, rawJson:Bool = false):LevelData
    {
        var json:String = filename;
        if (!rawJson)
        {
            if (Path.isAbsolute(filename))
            {
                #if sys
                var file:OpenFlFile = new OpenFlFile(filename);
                var stream:FileStream = new FileStream();
                stream.open(file, FileMode.READ);
                json = stream.readUTFBytes(stream.bytesAvailable);
                stream.close();
                #else
                throw 'Cannot load an external level file on this target: "$filename".';
                #end
            }
            else
            {
                if (!OpenFlAssets.exists(filename))
                    throw 'Level asset not found: "$filename".';
                json = OpenFlAssets.getText(filename);
            }
        }
        
        var level:LevelData = Json.parse(json);
        if (!rawJson)
            level.assetRoot = Path.directory(filename);
        return level;
    }
    
    public static function load(filename:String):LevelData
    {
        return Path.withoutDirectory(filename).toLowerCase() == "meta.json" ? loadPackage(filename) : loadJsonData(filename);
    }
    
    public static function loadPackage(metaFilename:String):LevelData
    {
        final parsedPath:PathScheme = Paths.split(metaFilename);
        if (parsedPath.scheme == "builtin_level")
        {
            final levelName:String = Path.directory(parsedPath.path);
            final level:Null<LevelData> = loadBuiltinPackage(levelName);
            if (level == null)
                throw 'Built-in level package not found: "$metaFilename".';
            return level;
        }
        
        #if sys
        final metaPath:String = Path.normalize(metaFilename);
        final levelDir:String = Path.directory(metaPath);
        final dataPath:String = Path.join([levelDir, "data.json"]);
        final editorPath:String = Path.join([levelDir, "editor.json"]);
        
        if (!FileSystem.exists(metaPath))
            throw 'Level metadata file not found: "$metaPath".';
        if (!FileSystem.exists(dataPath))
            throw 'Level data file not found: "$dataPath".';
            
        final editorJson:Null<String> = FileSystem.exists(editorPath) ? File.getContent(editorPath) : null;
        return loadPackageData(File.getContent(metaPath), File.getContent(dataPath), editorJson, metaPath, dataPath, editorPath);
        #else
        throw 'Cannot load an external level package on this target: "$metaFilename".';
        #end
    }
    
    public static function loadBuiltinPackage(levelName:String):Null<LevelData>
    {
        final metaPath:String = Path.join(["assets", "data", levelName, "meta.json"]);
        final dataPath:String = Path.join(["assets", "data", levelName, "data.json"]);
        final editorPath:String = Path.join(["assets", "data", levelName, "editor.json"]);
        final metaJson:Null<String> = Paths.loadBuiltinLevelFile(levelName, "meta.json");
        if (metaJson == null)
            return null;
            
        final dataJson:Null<String> = Paths.loadBuiltinLevelFile(levelName, "data.json");
        if (dataJson == null)
            throw 'Level data file not found: "$dataPath".';
            
        final editorJson:Null<String> = Paths.loadBuiltinLevelFile(levelName, "editor.json");
        return loadPackageData(metaJson, dataJson, editorJson, metaPath, dataPath, editorPath);
    }
    
    public static function loadPackageData(metaJson:String, dataJson:String, editorJson:Null<String> = null, metaSource:String = "meta.json", dataSource:String = "data.json", editorSource:String = "editor.json"):LevelData
    {
        final rawMeta:Dynamic = Json.parse(metaJson);
        if (rawMeta == null || !Reflect.isObject(rawMeta) || Std.isOfType(rawMeta, Array))
            throw 'Invalid level metadata in "$metaSource": expected a JSON object.';
            
        final rawData:Dynamic = Json.parse(dataJson);
        if (rawData == null || !Reflect.isObject(rawData) || Std.isOfType(rawData, Array))
            throw 'Invalid level data in "$dataSource": expected a JSON object.';
            
        final rawEvents:Dynamic = Reflect.field(rawData, "events");
        if (!Std.isOfType(rawEvents, Array))
            throw 'Invalid level data in "$dataSource": expected an "events" array.';
            
        var editorMeta:EditorMeta = emptyEditorMetadata();
        if (editorJson != null)
        {
            final rawEditor:Dynamic = Json.parse(editorJson);
            if (rawEditor == null || !Reflect.isObject(rawEditor) || Std.isOfType(rawEditor, Array))
                throw 'Invalid editor metadata in "$editorSource": expected a JSON object.';
                
            if (Reflect.hasField(rawEditor, "audioPath"))
            {
                final audioPath:Dynamic = Reflect.field(rawEditor, "audioPath");
                if (!Std.isOfType(audioPath, String))
                    throw 'Invalid editor metadata in "$editorSource": "audioPath" must be a string.';
                editorMeta.audioPath = audioPath;
            }
            if (Reflect.hasField(rawEditor, "lastSavedTime"))
            {
                final lastSavedTime:Dynamic = Reflect.field(rawEditor, "lastSavedTime");
                if (!Std.isOfType(lastSavedTime, Int) && !Std.isOfType(lastSavedTime, Float))
                    throw 'Invalid editor metadata in "$editorSource": "lastSavedTime" must be a number.';
                editorMeta.lastSavedTime = lastSavedTime;
            }
            if (Reflect.hasField(rawEditor, "eventLanes"))
            {
                final eventLanes:Dynamic = Reflect.field(rawEditor, "eventLanes");
                if (!Std.isOfType(eventLanes, Array))
                    throw 'Invalid editor metadata in "$editorSource": "eventLanes" must be an array.';
                editorMeta.eventLanes = cast eventLanes;
            }
        }
        
        final levelMeta:LevelMetaData = cast rawMeta;
        final events:Array<TimelineEvent> = cast rawEvents;
        var prefabs:Dynamic = {};
        if (Reflect.hasField(rawData, "prefabs"))
        {
            final rawPrefabs:Dynamic = Reflect.field(rawData, "prefabs");
            if (!Std.isOfType(rawPrefabs, Array) && Reflect.isObject(rawPrefabs))
                prefabs = rawPrefabs;
            else
                throw 'Invalid level data in "$dataSource": "prefabs" must be an object.';
        }
        return {
            meta: levelMeta,
            events: events,
            prefabs: prefabs,
            assetRoot: Path.directory(metaSource),
            editorMeta: editorMeta,
        };
    }
    
    public static function savePackage(metaFilename:String, level:LevelData):Void
    {
        #if sys
        final metaPath:String = Path.normalize(metaFilename);
        final levelDir:String = Path.directory(metaPath);
        if (levelDir != "" && !FileSystem.exists(levelDir))
            FileSystem.createDirectory(levelDir);
            
        final dataPath:String = Path.join([levelDir, "data.json"]);
        final editorPath:String = Path.join([levelDir, "editor.json"]);
        final editorMeta:EditorMeta = level.editorMeta == null ? emptyEditorMetadata() : level.editorMeta;
        final levelContent:Dynamic = {
            prefabs: level.prefabs == null ? {} : level.prefabs,
            events: level.events,
        };
        
        File.saveContent(metaPath, Json.stringify(level.meta));
        File.saveContent(dataPath, Json.stringify(levelContent));
        File.saveContent(editorPath, Json.stringify(editorMeta));
        #else
        throw 'Cannot save an external level package on this target: "$metaFilename".';
        #end
    }
}
