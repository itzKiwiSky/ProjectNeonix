package editor;

import core.LevelActor.EditorCollisionShape;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

class EditorCollisionOverlay extends FlxTypedSpriteGroup<FlxSprite>
{
    static inline var SHAPE_SIZE:Int = 100;
    static inline var LINE_THICKNESS:Float = 2;
    static inline var LINE_COLOR:FlxColor = 0xFFFF3545;

    var shapeSprites:Array<FlxSprite> = [];
    var shapeKinds:Array<Bool> = [];

    public function new(camera:FlxCamera)
    {
        super();
        cameras = [camera];
        visible = false;
    }

    public function refresh(shapes:Array<EditorCollisionShape>):Void
    {
        if (!visible)
        {
            for (sprite in shapeSprites)
                sprite.visible = false;
            return;
        }

        while (shapeSprites.length < shapes.length)
        {
            var sprite:FlxSprite = makeShapeSprite(shapes[shapeSprites.length].ellipse);
            shapeSprites.push(sprite);
            shapeKinds.push(shapes[shapeSprites.length - 1].ellipse);
            add(sprite);
        }

        for (index in 0...shapeSprites.length)
        {
            var sprite:FlxSprite = shapeSprites[index];
            if (index >= shapes.length)
            {
                sprite.visible = false;
                continue;
            }

            var shape:EditorCollisionShape = shapes[index];
            if (shapeKinds[index] != shape.ellipse)
            {
                drawShape(sprite, shape.ellipse);
                shapeKinds[index] = shape.ellipse;
            }
            sprite.scale.set(Math.max(0.01, shape.width / SHAPE_SIZE), Math.max(0.01, shape.height / SHAPE_SIZE));
            sprite.updateHitbox();
            sprite.setPosition(shape.x, shape.y);
            sprite.angle = shape.angle;
            sprite.visible = true;
        }
    }

    function makeShapeSprite(ellipse:Bool):FlxSprite
    {
        var sprite:FlxSprite = new FlxSprite();
        sprite.cameras = cameras;
        drawShape(sprite, ellipse);
        return sprite;
    }

    function drawShape(sprite:FlxSprite, ellipse:Bool):Void
    {
        sprite.makeGraphic(SHAPE_SIZE, SHAPE_SIZE, FlxColor.TRANSPARENT, true);
        if (ellipse)
            FlxSpriteUtil.drawEllipse(sprite, 1, 1, SHAPE_SIZE - 2, SHAPE_SIZE - 2, FlxColor.TRANSPARENT, {thickness: LINE_THICKNESS, color: LINE_COLOR});
        else
            FlxSpriteUtil.drawRect(sprite, 1, 1, SHAPE_SIZE - 2, SHAPE_SIZE - 2, FlxColor.TRANSPARENT, {thickness: LINE_THICKNESS, color: LINE_COLOR});
    }
}
