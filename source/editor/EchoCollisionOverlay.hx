package editor;

import echo.Shape as EchoShape;
import echo.math.Vector2 as EchoVector2;
import echo.shape.Circle;
import echo.shape.Polygon;
import echo.shape.Rect;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import flixel.util.FlxSpriteUtil.LineStyle;

class EchoCollisionOverlay extends FlxSprite
{
    public function new()
    {
        super();
        makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT, true);
    }
    
    public function renderShapes(shapes:Array<EchoShape>)
    {
        pixels.fillRect(pixels.rect, FlxColor.TRANSPARENT);
        
        for (shape in shapes)
        {
            if (Std.isOfType(shape, Circle))
            {
                var circle:Circle = cast shape;
                FlxSpriteUtil.drawCircle(this, circle.x, circle.y, circle.radius, FlxColor.TRANSPARENT, outlineStyle());
            }
            else if (Std.isOfType(shape, Rect))
                drawRectShape(cast shape);
            else if (Std.isOfType(shape, Polygon))
                drawPolygonShape(cast shape);
                
            shape.put();
        }
        
        dirty = true;
    }
    
    public function clearShapes()
    {
        pixels.fillRect(pixels.rect, FlxColor.TRANSPARENT);
        dirty = true;
    }
    
    function drawRectShape(rect:Rect)
    {
        if (rect.transformed_rect != null && rect.rotation != 0)
        {
            drawPolygonVertices(rect.transformed_rect.vertices);
            return;
        }
        
        FlxSpriteUtil.drawRect(this, rect.x - rect.width * 0.5, rect.y - rect.height * 0.5, rect.width, rect.height, FlxColor.TRANSPARENT, outlineStyle());
    }
    
    function drawPolygonShape(polygon:Polygon)
        drawPolygonVertices(polygon.vertices);
        
    function drawPolygonVertices(vertices:Array<EchoVector2>)
    {
        if (vertices.length < 2)
            return;
            
        for (i in 0...vertices.length)
        {
            var start:EchoVector2 = vertices[i];
            var end:EchoVector2 = vertices[(i + 1) % vertices.length];
            FlxSpriteUtil.drawLine(this, start.x, start.y, end.x, end.y, outlineStyle());
        }
    }
    
    inline function outlineStyle():LineStyle
        return {color: FlxColor.CYAN, thickness: 2};
}
