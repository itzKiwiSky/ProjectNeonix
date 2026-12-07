package objects.menu;

import flixel.FlxG;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class SongListMenu extends FlxTypedSpriteGroup<FlxSprite>
{
    var songList:Array<String> = [];
    
    var texts:Array<FlxText> = [];
    
    var selector:FlxSprite;
    final maxList:Int = 30;
    
    static inline final padding:Int = 20;
    static inline final leftPadding:Int = 30;
    static inline final textSize:Int = 38;
    static inline final textHeight:Int = textSize + padding;
    
    public var selectedIndex(default, null):Int = -1;
    
    var selectedRow:Int = 0;
    var selectorInitialized:Bool = false;
    
    public function new(songList:Array<String>)
    {
        super();
        this.songList = songList;
        selectedIndex = songList.length > 0 ? 0 : -1;
        x = 340;
        y = 128;
        
        clipRect = new FlxRect(0, 0, FlxG.width, FlxG.height);
        
        selector = new FlxSprite();
        selector.makeGraphic(Std.int(clipRect.width - (x + leftPadding)), textSize, FlxColor.CYAN);
        selector.visible = false;
        add(selector);
        
        createListTexts();
        updateListText();
    }
    
    inline function createListTexts():Void
    {
        for (i in 0...maxList)
        {
            var text:FlxText = new FlxText();
            text.font = "assets/embed/fonts/nexa_bold.otf";
            text.size = textSize;
            text.text = "";
            text.visible = false;
            text.updateHitbox();
            add(text);
            texts.push(text);
        }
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
            var songIndex:Int = firstIndex + i;
            text.visible = i < visibleCount;
            if (!text.visible)
                continue;
                
            text.text = songList[songIndex];
            text.updateHitbox();
            text.x = x + 16;
            text.y = y + i * textHeight;
            text.color = songIndex == selectedIndex ? FlxColor.CYAN : FlxColor.WHITE;
        }
        
        selector.visible = visibleCount > 0;
        if (selector.visible)
        {
            selectedRow = selectedIndex - firstIndex;
            selector.x = x;
            var selectedText:FlxText = texts[selectedRow];
            if (!selectorInitialized)
            {
                selector.y = selectedText.y + (selectedText.height - selector.height) * 0.5;
                selectorInitialized = true;
            }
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
        if (selector.visible)
        {
            var selectedText:FlxText = texts[selectedRow];
            var targetY:Float = selectedText.y + (selectedText.height - selector.height) * 0.5;
            selector.y += (targetY - selector.y) * 0.06;
        }
    }
}

class ItemSelector extends FlxSprite
{
    public function new()
    {
        super();
    }
}
