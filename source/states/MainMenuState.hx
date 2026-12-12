package states;

import flixel.input.gamepad.FlxGamepad;
import flixel.math.FlxMath;
import core.Global;
import states.substates.LevelSelectSubState;
import flixel.util.FlxGradient;
import objects.menu.PerspectiveGrid;
import objects.menu.SelectionItem;
import flixel.util.FlxSpriteUtil;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxState;

typedef MenuItem =
{
    var title:String;
    var iconID:String;
    var onClick:Void->Void;
    var isLocked:Bool;
}

class MainMenuState extends FlxState
{
    var camObj:FlxObject;
    var sun:FlxSprite;
    
    var elements:FlxTypedGroup<SelectionItem>;
    var icons:FlxTypedGroup<FlxSprite>;
    
    var scroll:Float = 0;
    var scrollTarget:Float = 0;
    final scrollSpeed:Float = 7.5;
    
    var textTitle:FlxText;
    var currentSelectedItem:String = "";
    
    var canPressButtons:Bool = false;
    
    var botGrid:PerspectiveGrid;
    var topGrid:PerspectiveGrid;
    
    /*
        final names:Array<String> = [
            "achieviments",
            "editor",
            "normal_mode",
            "online_levels",
            "player_customization",
            "saved_levels",
            "settings",
        ];
     */
    var items:Array<MenuItem> = [];
    
    public function new()
    {
        super();
        persistentUpdate = true;
    }
    
    override function create()
    {
        camObj = new FlxObject();
        camObj.screenCenter();
        camObj.y = -FlxG.height * 2;
        add(camObj);
        
        FlxG.camera.follow(camObj, null, 0.4);
        
        items = [
            /*{
                    title: "Browse Levels",
                    iconID: "saved_levels",
                    onClick: function() {},
                    isLocked: true
                },
                {
                    title: "Downloaded Levels ",
                    iconID: "online_levels",
                    onClick: function() {},
                    isLocked: true
            },*/
            {
                title: "Normal Levels",
                iconID: "normal_mode",
                onClick: () ->
                {
                    if (FlxG.sound.music != null)
                        FlxG.sound.music.fadeOut(1);
                    openSubState(new LevelSelectSubstate());
                },
                isLocked: false
            },
            {
                title: "Player Customization",
                iconID: "player_customization",
                onClick: () ->
                {
                    FlxG.camera.fade(FlxColor.BLACK, 1, true, () ->
                    {
                        if (FlxG.sound.music != null)
                            FlxG.sound.music.pause();
                        FlxG.switchState(() -> new CustomizationState());
                    });
                },
                isLocked: false
            },
            #if EDITOR_ALLOWED
            {
                title: "Level Editor",
                iconID: "editor",
                onClick: () ->
                {
                    if (FlxG.sound.music != null)
                        FlxG.sound.music.pause();
                    FlxG.switchState(() -> new EditorState());
                },
                isLocked: false
            },
            #end
            {
                title: "Settings",
                iconID: "settings",
                onClick: function() {},
                isLocked: false
            },
            /*{
                title: "Achieviments",
                iconID: "achieviments",
                onClick: function() {},
                isLocked: true
            }*/
        ];
        
        var bgColorSprite:FlxSprite = new FlxSprite();
        bgColorSprite.makeGraphic(1, 1, 0xFF090312);
        bgColorSprite.setGraphicSize(FlxG.width, FlxG.height);
        bgColorSprite.updateHitbox();
        bgColorSprite.screenCenter();
        add(bgColorSprite);
        
        PerspectiveGrid.spacingX = 100;
        PerspectiveGrid.spacingY = 60;
        PerspectiveGrid.fadeHeight = 0.64;
        
        botGrid = new PerspectiveGrid(0, 0, FlxG.width, 200);
        botGrid.lineColor = 0xFFD821E5;
        botGrid.updateHitbox();
        botGrid.screenCenter();
        botGrid.y = FlxG.height - botGrid.height;
        botGrid.flipY = true;
        add(botGrid);
        
        topGrid = new PerspectiveGrid(0, 0, FlxG.width, 200);
        topGrid.lineColor = 0xFFD821E5;
        topGrid.updateHitbox();
        topGrid.screenCenter(X);
        add(topGrid);
        
        sun = new FlxSprite();
        sun.loadGraphic("assets/images/menu/sun.png");
        sun.scale.set(0.75, 0.75);
        sun.updateHitbox();
        sun.screenCenter();
        sun.scrollFactor.set(0.5, 0.5);
        sun.color = 0xFF818181;
        add(sun);
        
        Global.playDefaultMenuSong();
        
        elements = new FlxTypedGroup<SelectionItem>();
        add(elements);
        
        textTitle = new FlxText();
        textTitle.font = "assets/embed/fonts/nexa_bold.otf";
        textTitle.size = 22;
        textTitle.text = "Yay";
        textTitle.screenCenter(X);
        textTitle.y = FlxG.height - 90;
        textTitle.antialiasing = true;
        add(textTitle);
        
        icons = new FlxTypedGroup<FlxSprite>();
        add(icons);
        
        for (item in items)
        {
            var item:SelectionItem = new SelectionItem(item.iconID);
            elements.add(item);
        }
        
        FlxTween.tween(camObj, {y: FlxG.height * 0.5}, 1.5, {
            ease: FlxEase.backOut,
            onComplete: (t:FlxTween) -> canPressButtons = true,
        });
        
        final wid:Int = 256;
        var gradTop:FlxSprite = FlxGradient.createGradientFlxSprite(FlxG.width, wid, [FlxColor.BLACK, FlxColor.TRANSPARENT]);
        var gradBot:FlxSprite = FlxGradient.createGradientFlxSprite(FlxG.width, wid, [FlxColor.TRANSPARENT, FlxColor.BLACK]);
        gradTop.updateHitbox();
        gradBot.updateHitbox();
        gradBot.y = FlxG.height - wid;
        
        add(gradTop);
        add(gradBot);
        
        super.create();
    }
    
    inline function createIconSprite(id:String):FlxSprite
    {
        var sprIcons:FlxSprite = new FlxSprite();
        sprIcons.frames = FlxAtlasFrames.fromSparrow("assets/images/menu/menu_icons.png", "assets/images/menu/menu_icons.xml");
        sprIcons.animation.addByPrefix("error", "errorIcon", 1, true);
        sprIcons.animation.addByPrefix("export", "exportIcon", 1, true);
        sprIcons.animation.addByPrefix("import", "importIcon", 1, true);
        sprIcons.animation.addByPrefix("lock", "lock", 1, true);
        sprIcons.animation.addByPrefix("star_rate", "star_rate", 1, true);
        sprIcons.animation.addByPrefix("star_rate_half", "star_rate_half", 1, true);
        sprIcons.animation.addByPrefix("star_rate_hole", "star_rate_hole", 1, true);
        sprIcons.animation.addByPrefix("sucess", "sucessIcon", 1, true);
        sprIcons.animation.addByPrefix("user", "userIcon", 1, true);
        sprIcons.animation.play(id, true);
        return sprIcons;
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
        
        scroll += (scrollTarget - scroll) * elapsed * scrollSpeed;
        
        botGrid.scrollY -= 200 * elapsed;
        botGrid.scrollX += 200 * elapsed;
        
        topGrid.scrollY += 200 * elapsed;
        topGrid.scrollX -= 200 * elapsed;
        
        for (i in 0...elements.members.length)
        {
            var sprite:FlxSprite = elements.members[i];
            var dist:Float = i - scroll;
            var spacing:Float = 330;
            
            var x:Float = (FlxG.width - sprite.width) * 0.5 + dist * spacing;
            var scale:Float = 0.5 - Math.min(Math.abs(dist) * 0.15, 0.02);
            
            var selected:Bool = Math.floor(scroll + 0.5) == i;
            
            sprite.x = x;
            sprite.screenCenter(Y);
            sprite.scale.set(scale, scale);
            if (items[Math.floor(scrollTarget)].isLocked)
                sprite.color = 0xff383838;
            else
                sprite.color = selected ? FlxColor.WHITE : 0xFF656565;
        }
        
        camObj.x = FlxMath.lerp(camObj.x, FlxG.width / 2, 0.076);
        
        if (canPressButtons)
        {
            /*if (FlxG.keys.anyJustPressed([D, RIGHT]))
                {
                    scrollTarget = Math.min(elements.members.length - 1, scrollTarget + 1);
                    camObj.x += 5;
                }
                else if (FlxG.keys.anyJustPressed([A, LEFT]))
                {
                    scrollTarget = Math.max(0, scrollTarget - 1);
                    camObj.x -= 5;
            }*/
            
            var activeGamepad:FlxGamepad = FlxG.gamepads.lastActive;
            var gamepadAxis:Float = 0;
            if (activeGamepad != null)
                gamepadAxis = -activeGamepad.getXAxis(LEFT_ANALOG_STICK);
                
            var movingRight:Int = FlxG.keys.anyJustPressed([D, RIGHT]) ? 1 : 0;
            var movingLeft:Int = FlxG.keys.anyJustPressed([A, LEFT]) ? 1 : 0;
            var delta:Int = movingRight - movingLeft;
            
            scrollTarget = Std.int(FlxMath.bound(scrollTarget + delta, 0, elements.members.length - 1));
            
            if (FlxG.keys.justPressed.ENTER)
                if (!items[Math.floor(scrollTarget)].isLocked)
                {
                    elements.members[Std.int(scrollTarget)].flash(() ->
                    {
                        canPressButtons = false;
                        items[Math.floor(scrollTarget)].onClick();
                    });
                }
        }
        
        textTitle.text = items[Math.floor(scrollTarget)].title;
        textTitle.screenCenter(X);
    }
    
    override function closeSubState()
    {
        super.closeSubState();
        canPressButtons = true;
    }
}
