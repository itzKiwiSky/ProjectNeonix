package objects.menu;

import core.level.Level.LevelData;
import flixel.util.FlxSpriteUtil;
import openfl.display.BlendMode;
import flixel.util.FlxGradient;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.FlxG;
import flixel.math.FlxRect;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class SongListMenu extends FlxTypedSpriteGroup<FlxSprite>
{
    var songList:Array<String> = [];
    
    var texts:Array<FlxText> = [];
    var badges:Array<FlxSprite> = [];
    
    var selector:FlxSprite;
    final maxList:Int = 30;
    
    var songs:Array<LevelData>;
    
    static inline final padding:Int = 25;
    static inline final leftPadding:Int = 30;
    static inline final textSize:Int = 36;
    static inline final textHeight:Int = textSize + padding;
    
    static final diffs:Array<String> = ["easy", "normal", "hard", "expert", "insane", "void"];
    
    public var selectedIndex(default, null):Int = -1;
    
    var selectedRow:Int = 0;
    var selectorInitialized:Bool = false;
    
    public function new(songList:Array<String>, songs:Array<LevelData>, initialIndex:Int = 0)
    {
        super();
        
        this.songList = songList;
        selectedIndex = songList.length > 0 ? Std.int(FlxMath.bound(initialIndex, 0, songList.length - 1)) : -1;
        x = 340;
        y = 128;
        
        clipRect = new FlxRect(0, 0, FlxG.width, FlxG.height);
        
        selector = FlxGradient.createGradientFlxSprite(Std.int(clipRect.width - (x + leftPadding)), textSize + 24, [FlxColor.PURPLE, FlxColor.TRANSPARENT], 1, 0);
        FlxSpriteUtil.drawRect(selector, 0, 0, 10, 60, FlxColor.MAGENTA);
        selector.blend = BlendMode.ADD;
        selector.visible = false;
        add(selector);
        
        this.songs = songs;
        
        createListTexts();
        updateListText();
    }
    
    inline function createListTexts():Void
    {
        var rowCount:Int = Std.int(Math.min(maxList, songList.length));
        for (i in 0...rowCount)
        {
            var text:FlxText = new FlxText();
            text.font = "assets/embed/fonts/nexa_bold.otf";
            text.size = textSize;
            text.text = "";
            text.visible = false;
            text.updateHitbox();
            add(text);
            texts.push(text);
            
            final bagdeSize:Float = 0.3;
            var badge:FlxSprite = createBadge();
            badge.scale.set(bagdeSize, bagdeSize);
            badge.updateHitbox();
            badge.visible = false;
            badge.x = selector.width - 160;
            badge.y = text.y;
            add(badge);
            badges.push(badge);
        }
    }
    
    function createBadge(id:Int = 0)
    {
        var s:FlxSprite = new FlxSprite();
        final path:String = "assets/images/menu/levelselect/difficulty_badges";
        s.frames = FlxAtlasFrames.fromSparrow('$path.png', '$path.xml');
        for (diff in diffs)
            s.animation.addByNames(diff, ['${diff}_badge'], 1, true);
        s.animation.play(diffs[id]);
        return s;
    }
    
    function updateListText():Void
    {
        var maxVisible:Int = Std.int(Math.max(0, (FlxG.height - y - padding) / textHeight));
        var visibleCount:Int = Std.int(Math.min(maxList, Math.min(songList.length, maxVisible)));
        var firstIndex:Int = 0;
        if (visibleCount > 0 && songList.length > visibleCount)
        {
            firstIndex = selectedIndex - Std.int(visibleCount / 2);
            firstIndex = Std.int(Math.max(0, Math.min(firstIndex, songList.length - visibleCount)));
        }
        
        for (i in 0...texts.length)
        {
            var text:FlxText = texts[i];
            var spr:FlxSprite = badges[i];
            var songIndex:Int = firstIndex + i;
            text.visible = i < visibleCount;
            spr.visible = text.visible;
            if (!text.visible)
                continue;
                
            text.text = songList[songIndex];
            text.updateHitbox();
            text.x = x + 16;
            text.y = y + i * textHeight;
            spr.y = text.y + (text.height - spr.height) * 0.5;
            
            var difficulty:Int = Std.int(FlxMath.bound(songs[songIndex].meta.stars, 0, diffs.length - 1));
            spr.animation.play(diffs[difficulty]);
            text.color = FlxColor.interpolate(text.color, songIndex == selectedIndex ? FlxColor.CYAN : FlxColor.WHITE, 0.1);
        }
        
        selector.visible = visibleCount > 0;
        if (!selector.visible)
            return;
            
        selectedRow = selectedIndex - firstIndex;
        selector.x = x;
        var selectedText:FlxText = texts[selectedRow];
        if (!selectorInitialized)
        {
            selector.y = selectedText.y + (selectedText.height - selector.height) * 0.5;
            selectorInitialized = true;
        }
    }
    
    public function selectUp():Void
    {
        if (selectedIndex <= 0)
            return;
            
        selectedIndex--;
        updateListText();
    }
    
    public function selectDown():Void
    {
        if (selectedIndex < 0 || selectedIndex >= songList.length - 1)
            return;
            
        selectedIndex++;
        updateListText();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
        var firstIndex:Int = 0;
        if (selector.visible)
        {
            var selectedText:FlxText = texts[selectedRow];
            var targetY:Float = selectedText.y + (selectedText.height - selector.height) * 0.5;
            selector.y += (targetY - selector.y) * 0.06;
        }
        
        for (i in 0...texts.length)
        {
            var text:FlxText = texts[i];
            var songIndex:Int = firstIndex + i;
            text.color = FlxColor.interpolate(text.color, songIndex == selectedIndex ? FlxColor.CYAN : FlxColor.WHITE, 0.1);
        }
    }
}
