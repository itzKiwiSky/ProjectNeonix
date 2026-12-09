package core.utils;

import haxe.io.Path;
import openfl.display.BitmapData;
import openfl.media.Sound;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
#if sys
import openfl.filesystem.File as OpenFlFile;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
#end

typedef PathScheme =
{
    scheme:Null<String>,
    path:String,
}

typedef TextureAsset =
{
    bitmap:BitmapData,
    key:String,
}

class Paths
{
    static final SCHEMES:Map<String, String> = [
        "embed" => "assets/embed/",
        "builtin" => "assets/embed/music/",
        "builtin_level" => "assets/data/",
    ];
    
    // só é esquema se for um dos conhecidos: "C:\x.ogg" e "audio.ogg" ficam sem esquema
    public static function split(ref:String):PathScheme
    {
        var i = ref.indexOf(":");
        if (i > 0)
        {
            var s = ref.substr(0, i);
            if (SCHEMES.exists(s))
                return {scheme: s, path: ref.substr(i + 1)};
        }
        return {scheme: null, path: ref};
    }
    
    public static function normalizePath(ref:String):String
    {
        var p = split(ref);
        return p.scheme == null ? p.path : SCHEMES.get(p.scheme) + p.path;
    }

    public static function canonicalSongRef(ref:Null<String>):String
    {
        final value:String = songRef(ref);
        final parsed:PathScheme = split(value);
        if (parsed.scheme == "builtin" && Path.extension(parsed.path).toLowerCase() == "ogg")
            return 'builtin:${Path.withoutExtension(parsed.path)}';
        return value;
    }

    static function builtinSongPath(path:String):String
    {
        final audioPath:String = Path.extension(path) == "" ? '$path.ogg' : path;
        return Path.normalize(Path.join([SCHEMES.get("builtin"), audioPath]));
    }
    
    // o que o level diz; vazio cai na convenção
    public static function songRef(songFilename:Null<String>):String
        return (songFilename == null || songFilename == "") ? "audio.ogg" : songFilename;
        
    // onde o jogo vai procurar essa referência; serve para o trace de erro
    public static function resolve(ref:String, levelDir:String):String
    {
        var p = split(ref);
        if (p.scheme == "builtin")
            return builtinSongPath(p.path);
        final levelPath:PathScheme = split(levelDir);
        if (p.scheme == null && levelPath.scheme == "builtin_level")
            return Path.normalize(Path.join(["assets", "data", levelPath.path, p.path]));
        return p.scheme != null ? normalizePath(ref) : Path.join([levelDir, p.path]);
    }

    public static function loadTexture(ref:String, levelDir:String):Null<TextureAsset>
    {
        final parsed:PathScheme = split(ref);
        if (parsed.scheme != null)
        {
            final assetPath:String = normalizePath(ref);
            final assetId:String = parsed.scheme == "builtin_level" ? 'datalib:$assetPath' : assetPath;
            if (OpenFlAssets.exists(assetId, AssetType.IMAGE))
                return {bitmap: OpenFlAssets.getBitmapData(assetId), key: assetId};
            return null;
        }

        final filePath:String = Path.normalize(Path.isAbsolute(ref) || levelDir == "" ? ref : Path.join([levelDir, ref]));
        final packagedAssetId:String = 'datalib:$filePath';
        if (OpenFlAssets.exists(packagedAssetId, AssetType.IMAGE))
            return {bitmap: OpenFlAssets.getBitmapData(packagedAssetId), key: packagedAssetId};

        #if sys
        if (new OpenFlFile(filePath).exists)
            return {bitmap: BitmapData.fromFile(filePath), key: filePath};
        #end

        if (OpenFlAssets.exists(ref, AssetType.IMAGE))
            return {bitmap: OpenFlAssets.getBitmapData(ref), key: ref};
        return null;
    }
    
    public static function loadSong(ref:String, levelDir:String):Null<Sound>
    {
        final p:PathScheme = split(ref);
        
        if (p.scheme != null)
        {
            final id:String = p.scheme == "builtin" ? builtinSongPath(p.path) : normalizePath(ref);
            // sem filtrar por tipo: dependendo do project.xml o .ogg é registrado como SOUND ou MUSIC
            return OpenFlAssets.exists(id) ? OpenFlAssets.getSound(id) : null;
        }

        final levelPath:PathScheme = split(levelDir);
        if (levelPath.scheme == "builtin_level")
        {
            final filePath:String = Path.normalize(Path.join(["assets", "data", levelPath.path, p.path]));
            final assetId:String = 'datalib:$filePath';
            if (OpenFlAssets.exists(assetId))
                return OpenFlAssets.getSound(assetId);
            #if sys
            if (new OpenFlFile(filePath).exists)
                return Sound.fromFile(filePath);
            #end
            return null;
        }
        
        #if sys
        if (levelDir == "")
            return null; // level que ainda não foi salvo não tem pasta
            
        final file:String = Path.join([levelDir, p.path]);
        return new OpenFlFile(file).exists ? Sound.fromFile(file) : null;
        #else
        return null;
        #end
    }

    public static function loadBuiltinLevelFile(levelName:String, filename:String):Null<String>
    {
        final path:String = Path.normalize(Path.join(["assets", "data", levelName, filename]));
        final assetId:String = 'datalib:$path';
        if (OpenFlAssets.exists(assetId, AssetType.TEXT))
            return OpenFlAssets.getText(assetId);
        #if sys
        if (new OpenFlFile(path).exists)
            return readExternalText(path);
        #end
        return null;
    }
    
    public static function loadLevelData(ref:String):Null<String>
    {
        final p:PathScheme = split(ref);
        
        if (p.scheme == "builtin" || p.scheme == "builtin_level")
        {
            final path:String = Path.normalize(Path.join(["assets", "data", p.path]));
            final assetId:String = 'datalib:$path';
            if (OpenFlAssets.exists(assetId, AssetType.TEXT))
                return OpenFlAssets.getText(assetId);
            #if sys
            if (new OpenFlFile(path).exists)
                return readExternalText(path);
            #end
            throw 'Built-in level asset not found: "$assetId".';
        }
        
        if (p.scheme == "embed")
        {
            var path:String = Path.normalize(Path.join(["assets", "embed", p.path]));
            if (OpenFlAssets.exists(path, AssetType.TEXT))
                return OpenFlAssets.getText(path);
            #if sys
            return new OpenFlFile(path).exists ? readExternalText(path) : null;
            #else
            return null;
            #end
        }
        
        var file:String = Path.normalize(p.path);
        if (OpenFlAssets.exists(file, AssetType.TEXT))
            return OpenFlAssets.getText(file);
        #if sys
        if (new OpenFlFile(file).exists)
            return readExternalText(file);
        #end
            
        file = Path.normalize(Path.join(["assets", "data", p.path]));
        final assetId:String = 'datalib:$file';
        if (OpenFlAssets.exists(assetId, AssetType.TEXT))
            return OpenFlAssets.getText(assetId);
        #if sys
        return new OpenFlFile(file).exists ? readExternalText(file) : null;
        #else
        return null;
        #end
    }

    #if sys
    static function readExternalText(path:String):String
    {
        var stream = new FileStream();
        stream.open(new OpenFlFile(path), FileMode.READ);
        var text = stream.readUTFBytes(stream.bytesAvailable);
        stream.close();
        return text;
    }
    #end
}
