package editor.ui;

import core.managers.ActorManager;
import core.managers.ActorManager.FieldDef;
import core.managers.ActorManager.FieldKind;
import core.managers.ActorManager.FieldTarget;
import core.managers.Timeline.TimelineEvent;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.text.FlxText;
import ui.GameUIBox;
import ui.GameUICheckbox;
import ui.GameUIDropdownMenu;
import ui.GameUIInputText;
import ui.GameUINumericStepper;

class EditorObjectInspector extends FlxTypedSpriteGroup<FlxSprite>
{
    static inline var PANEL_WIDTH:Int = 260;
    static inline var PANEL_MARGIN:Int = 8;
    static inline var ROW_HEIGHT:Float = 32;

    var box:GameUIBox;
    var title:FlxText;
    var widgets:Array<FlxSprite> = [];
    var widgetBaseY:Map<FlxSprite, Float> = [];
    var currentEvent:Null<TimelineEvent>;
    var scrollOffset:Float = 0;
    var contentHeight:Float = 0;
    var typeChangePending:Bool = false;
    var onFieldChanged:TimelineEvent->FieldDef->Dynamic->Void;
    var onTypeChanged:TimelineEvent->String->Void;

    public function new(onFieldChanged:TimelineEvent->FieldDef->Dynamic->Void, onTypeChanged:TimelineEvent->String->Void)
    {
        super();
        this.onFieldChanged = onFieldChanged;
        this.onTypeChanged = onTypeChanged;

        var panelHeight:Int = Std.int(Math.max(180, FlxG.height - 280));
        box = new GameUIBox(FlxG.width - PANEL_WIDTH - PANEL_MARGIN, PANEL_MARGIN, PANEL_WIDTH, panelHeight);
        box.canMove = false;
        box.canMinimize = false;
        box.visible = false;
        box.active = false;
        add(box);

        title = new FlxText(8, 4, PANEL_WIDTH - 16, "Object editor (Esc to exit)", 14);
        addWidget(title, 0);
    }

    public function setCamera(camera:FlxCamera):Void
        cameras = [camera];

    public function containsScreenPoint(x:Float, y:Float):Bool
        return box.visible && x >= box.x && x <= box.x + box.bg.width && y >= box.y && y <= box.y + box.bg.height;

    public function setEvent(event:Null<TimelineEvent>):Void
    {
        clearWidgets();
        currentEvent = event;
        scrollOffset = 0;
        box.visible = box.active = event != null;
        if (event == null)
            return;

        title = new FlxText(8, 4, PANEL_WIDTH - 16, "Object editor (Esc to exit)", 14);
        addWidget(title, 0);
        addTypeDropdown(event);

        var fields:Array<FieldDef> = [
            {
                key: "time",
                label: "Time",
                kind: Number,
                target: Root,
                step: 10,
                defaultValue: 0
            },
            {
                key: "lead",
                label: "Lead",
                kind: Number,
                target: Root,
                step: 10,
                defaultValue: 0
            }
        ];

        if (ActorManager.categoryOf(event.object) == Obstacle)
        {
            fields.push({
                key: "id",
                label: "Actor ID",
                kind: Text,
                target: Root,
                defaultValue: ""
            });
            fields.push({
                key: "persistent",
                label: "Until killed by event",
                kind: Checkbox,
                target: Root,
                defaultValue: false
            });
        }
        fields = fields.concat(ActorManager.fieldsOf(event.object));

        var rowY:Float = 60;
        for (field in fields)
        {
            addField(event, field, rowY);
            rowY += ROW_HEIGHT;
        }
        contentHeight = rowY;
        applyScroll();
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (typeChangePending)
        {
            typeChangePending = false;
            if (currentEvent != null)
                setEvent(currentEvent);
        }

        if (!box.visible || FlxG.mouse.wheel == 0)
            return;

        var mouse = FlxG.mouse.getViewPosition(camera);
        if (mouse.x < box.x || mouse.x > box.x + box.bg.width || mouse.y < box.y || mouse.y > box.y + box.bg.height)
            return;

        var maxScroll:Float = Math.max(0, contentHeight - box.bg.height + 48);
        scrollOffset = Math.max(0, Math.min(maxScroll, scrollOffset - FlxG.mouse.wheel * 32));
        applyScroll();
    }

    function addTypeDropdown(event:TimelineEvent):Void
    {
        var types:Array<String> = ActorManager.namesOf(Obstacle);
        var dropdown:GameUIDropdownMenu = new GameUIDropdownMenu(8, 28, types, (index:Int, name:String) ->
        {
            if (onTypeChanged != null)
                onTypeChanged(event, name);
            typeChangePending = true;
        }, PANEL_WIDTH - 24);
        dropdown.selectedLabel = event.object;
        addWidget(dropdown, 28);
    }

    function addField(event:TimelineEvent, field:FieldDef, rowY:Float):Void
    {
        switch (field.kind)
        {
            case Number:
                addWidget(new FlxText(8, rowY, 88, field.label, 14), rowY);
                var minimum:Float = field.min ?? 0;
                var stepper:GameUINumericStepper = new GameUINumericStepper(
                    PANEL_WIDTH - 108,
                    rowY,
                    field.step ?? 10,
                    numericValue(readValue(event, field), field.defaultValue),
                    minimum,
                    field.max ?? 999999,
                    field.decimals ?? 0
                );
                stepper.onValueChange = () -> notifyFieldChanged(event, field, stepper.value);
                addWidget(stepper, rowY);
            case Checkbox:
                var checkbox:GameUICheckbox = new GameUICheckbox(8, rowY, field.label, PANEL_WIDTH - 16, (checked:Bool) ->
                {
                    notifyFieldChanged(event, field, checked);
                });
                checkbox.checked = readValue(event, field) == true;
                addWidget(checkbox, rowY);
            case DropdownString:
                addWidget(new FlxText(8, rowY, 88, field.label, 14), rowY);
                var options:Array<String> = field.options ?? [];
                var dropdown:GameUIDropdownMenu = new GameUIDropdownMenu(PANEL_WIDTH - 108, rowY, options, (index:Int, value:String) ->
                {
                    notifyFieldChanged(event, field, value);
                }, 100);
                var selected:Dynamic = readValue(event, field);
                var selectedLabel:String = Std.isOfType(selected, String) ? selected : "";
                if (options.indexOf(selectedLabel) < 0)
                    selectedLabel = options.indexOf("linear") >= 0 ? "linear" : (options.length > 0 ? options[0] : "");
                dropdown.selectedLabel = selectedLabel;
                addWidget(dropdown, rowY);
            case Text:
                addWidget(new FlxText(8, rowY, 88, field.label, 14), rowY);
                var input:GameUIInputText = new GameUIInputText(96, rowY, PANEL_WIDTH - 104, Std.string(readValue(event, field) ?? ""), 12);
                input.onChange = (oldValue:String, newValue:String) ->
                {
                    notifyFieldChanged(event, field, newValue);
                };
                addWidget(input, rowY);
        }
    }

    function notifyFieldChanged(event:TimelineEvent, field:FieldDef, value:Dynamic):Void
    {
        if (currentEvent == event && onFieldChanged != null)
            onFieldChanged(event, field, value);
    }

    function readValue(event:TimelineEvent, field:FieldDef):Dynamic
    {
        var holder:Dynamic = field.target == Root ? event : event.params;
        var value:Dynamic = holder == null ? null : Reflect.field(holder, field.key);
        return value ?? field.defaultValue;
    }

    function addWidget(widget:FlxSprite, baseY:Float):Void
    {
        widget.cameras = cameras;
        box.add(widget);
        widgets.push(widget);
        widgetBaseY.set(widget, baseY);
    }

    function applyScroll():Void
    {
        var bottom:Float = box.y + box.bg.height;
        for (widget in widgets)
        {
            var baseY:Float = widgetBaseY.get(widget) ?? 0;
            if (baseY <= 28)
            {
                widget.y = box.y + baseY;
                widget.visible = true;
            }
            else
            {
                widget.y = box.y + baseY - scrollOffset;
                widget.visible = widget.y + widget.height >= box.y + 52 && widget.y <= bottom;
            }
        }
    }

    function clearWidgets():Void
    {
        for (widget in widgets)
        {
            if (Std.isOfType(widget, GameUIInputText))
            {
                var input:GameUIInputText = cast widget;
                if (GameUIInputText.focusOn == input)
                    GameUIInputText.focusOn = null;
            }
            box.remove(widget, true);
            widget.destroy();
        }
        widgets = [];
        widgetBaseY = [];
    }

    static function numericValue(value:Dynamic, fallback:Dynamic):Float
    {
        var numeric:Dynamic = value ?? fallback;
        return Std.isOfType(numeric, Int) || Std.isOfType(numeric, Float) ? numeric : 0;
    }
}
