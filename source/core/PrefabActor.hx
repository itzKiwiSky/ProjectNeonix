package core;

import core.level.Level.ActorPrefab;
import core.level.Level.PrefabNode;
import core.managers.Timeline.TimelineEvent;
import core.LevelActor.EditorCollisionShape;
import core.utils.Collision;
import core.utils.Paths;
import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

class PrefabActor extends LevelActor
{
    var leafSprites:Array<FlxSprite> = [];
    var collidableSprites:Array<FlxSprite> = [];
    var prefabCollidable:Bool = true;
    var assetRoot:String;

    public function new(prefab:ActorPrefab, x:Float, y:Float, event:TimelineEvent, assetRoot:String)
    {
        super(x, y, event.time, event.lead ?? 750, numParam(event, "duration", 500), numParam(event, "outro", 200));
        cx = x;
        cy = y;
        this.assetRoot = assetRoot;
        prefabCollidable = prefab.collidable ?? true;
        collidable = prefabCollidable;
        buildNode(this, prefab.root, event.params ?? prefab.defaultParams, prefabCollidable);
    }

    function numParam(event:TimelineEvent, key:String, def:Float):Float
    {
        var value:Dynamic = event.params == null ? null : Reflect.field(event.params, key);
        return value == null ? def : value;
    }

    function buildNode(parent:LevelActor, node:PrefabNode, params:Dynamic, inheritedCollidable:Bool):LevelActor
    {
        var nodeX:Float = node.x ?? 0;
        var nodeY:Float = node.y ?? 0;
        var member:LevelActor = new LevelActor(nodeX, nodeY);
        member.memberId = node.id ?? "";
        member.drawOrder = node.drawOrder ?? 0;
        member.collidable = node.collidable ?? inheritedCollidable;

        var sprite:Null<FlxSprite> = makeSprite(node);
        if (sprite != null)
        {
            sprite.visible = node.visible ?? true;
            sprite.alpha = node.alpha ?? 1;
            sprite.angle = node.rotation ?? 0;
            sprite.scale.set(node.scaleX ?? 1, node.scaleY ?? 1);
            sprite.updateHitbox();
            member.add(sprite);
            leafSprites.push(sprite);
            if (member.collidable)
                collidableSprites.push(sprite);
        }

        parent.addChildActor(member, member.memberId);

        if (node.children != null)
            for (child in node.children)
                buildNode(member, child, params, member.collidable);
        sortMembers(member);
        return member;
    }

    function sortMembers(parent:LevelActor):Void
    {
        var original:Array<FlxSprite> = parent.members.copy();
        var originalIndexes:Map<FlxSprite, Int> = [];
        for (index in 0...original.length)
            originalIndexes.set(original[index], index);

        parent.members.sort((first, second) ->
        {
            var firstActor:LevelActor = Std.downcast(first, LevelActor);
            var secondActor:LevelActor = Std.downcast(second, LevelActor);
            var firstOrder:Int = firstActor == null ? 0 : firstActor.drawOrder;
            var secondOrder:Int = secondActor == null ? 0 : secondActor.drawOrder;
            if (firstOrder != secondOrder)
                return firstOrder < secondOrder ? -1 : 1;
            return (originalIndexes.get(first) ?? 0) - (originalIndexes.get(second) ?? 0);
        });
    }

    function makeSprite(node:PrefabNode):Null<FlxSprite>
    {
        var kind:String = node.kind == null ? "rectangle" : node.kind.toLowerCase();
        if (kind == "group")
            return null;

        var sprite:FlxSprite = new FlxSprite();
        if (kind == "asset")
        {
            if (node.asset == null || node.asset == "")
                throw "Prefab asset node requires a texture path.";
            var texture:Null<core.utils.Paths.TextureAsset> = Paths.loadTexture(node.asset, assetRoot);
            if (texture == null)
                throw 'Prefab texture not found: "${node.asset}".';
            sprite.loadGraphic(texture.bitmap, false, 0, 0, false, texture.key);
        }
        else
        {
            var width:Int = Std.int(Math.max(1, node.width ?? 32));
            var height:Int = Std.int(Math.max(1, node.height ?? 32));
            var color:FlxColor = makeColor(node.color);
            sprite.makeGraphic(width, height, FlxColor.TRANSPARENT);
            if (kind == "ellipse")
                FlxSpriteUtil.drawCircle(sprite, -1, -1, Math.max(width, height) * 0.5, color);
            else
                FlxSpriteUtil.drawRect(sprite, 0, 0, width, height, color);
        }
        sprite.updateHitbox();
        return sprite;
    }

    inline function makeColor(values:Array<Int>):FlxColor
    {
        if (values == null || values.length < 3)
            return FlxColor.WHITE;
        var alpha:Int = values.length > 3 ? values[3] : 255;
        return FlxColor.fromRGB(values[0], values[1], values[2], alpha);
    }

    override function onWaiting()
        setVisible(false);

    override function onWarning()
    {
        setVisible(true);
        setAlpha(0.5);
    }

    override function onActive()
    {
        setVisible(true);
        setAlpha(1);
    }

    override function onOutro()
        setVisible(true);

    override function onDead()
        setVisible(false);

    override function onOutroUpdate()
        setAlpha(1 - progress(currentTime, outroStartTime, outroDuration));

    inline function setVisible(value:Bool):Void
        for (sprite in leafSprites)
            sprite.visible = value;

    inline function setAlpha(value:Float):Void
        for (sprite in leafSprites)
            sprite.alpha = value;

    override public function hits(obj:FlxBasic):Bool
    {
        if (!collidable)
            return false;
        var target:FlxSprite = Std.downcast(obj, FlxSprite);
        if (target == null)
            return false;
        for (sprite in collidableSprites)
            if (sprite.visible && Collision.spriteSprite(sprite, target))
                return true;
        return false;
    }

    override public function editorCollisionShapes():Array<EditorCollisionShape>
    {
        if (!collidable)
            return [];
        return [for (sprite in collidableSprites) if (sprite.visible) LevelActor.editorRectFromSprite(sprite)];
    }

    override public function collide(obj:FlxObject):Bool
    {
        if (!collidable)
            return false;
        var target:FlxSprite = Std.downcast(obj, FlxSprite);
        if (target == null)
            return false;
        for (sprite in collidableSprites)
        {
            if (sprite.visible && Collision.spriteSprite(sprite, target))
                return true;
        }
        return false;
    }
}
