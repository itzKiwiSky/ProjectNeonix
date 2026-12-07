package objects.menu;

import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.FlxG;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class SongListMenu extends FlxTypedSpriteGroup<FlxSprite>
{
    var songList:Array<String> = [];
    
    var texts:FlxTypedGroup<FlxText>;
    
    var selector:FlxSprite;
    
    public function new(songList:Array<String>)
    {
        super();
        this.songList = songList;
        
        texts = new FlxTypedGroup<FlxText>();
        
        clipRect = new FlxRect(0, 0, FlxG.width, FlxG.height);
        
        createList();
    }
    
    function createList() {}
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
}

class PlaylistItem extends FlxSprite
{
    public function new()
    {
        super();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
}
