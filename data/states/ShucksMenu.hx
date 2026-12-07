import funkin.backend.scripting.ModState;
import funkin.game.PlayState;
import funkin.menus.ModSwitchMenu;
import funkin.options.OptionsMenu;
import flixel.ui.FlxButton;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;

var difficulties=['normal','hard','insane'];
var selected=1;
var difficultySprites=[];
var door;
var starting=false;
var selection=0;
var hovered=false;
var buttons=[];

function picture(image,x,y,scale) {
    var s=new FlxSprite(x,y).loadGraphic(Paths.image(image));
    s.scale.set(scale,scale); s.updateHitbox(); s.antialiasing=true; add(s); return s;
}
function difficulty(delta) {
    difficultySprites[selected].visible=false;
    selected=(selected+delta+difficulties.length)%difficulties.length;
    difficultySprites[selected].visible=true;
}
function openDoor() {
    if(starting) return;
    FlxG.sound.play(Paths.sound('doorOpen'));
    door.animation.play('open',true);
}
function closeDoor() {if(!starting) door.animation.play('close',true);}
function start() {
    if(starting) return;
    starting=true; FlxG.mouse.visible=false; door.animation.play('idleOpen',true);
    if(FlxG.sound.music != null) FlxG.sound.music.fadeOut(0.3);
    FlxTween.tween(FlxG.camera,{zoom:15},1,{ease:FlxEase.cubeIn,onComplete:function(_) {
        PlayState.loadSong('shucks',difficulties[selected]); FlxG.switchState(new PlayState());
    }});
}
function create() {
    FlxG.mouse.visible=true;
    FlxG.sound.playMusic(Paths.music('freakyMenu'),0.5);
    var bg=new FlxSprite(); bg.frames=Paths.getSparrowAtlas('menus/shucks/bg');
    bg.animation.addByPrefix('idle','idle',24,true); bg.animation.play('idle'); bg.alpha=0.25;
    bg.antialiasing=true; add(bg);
    door=new FlxSprite(); door.frames=Paths.getSparrowAtlas('menus/shucks/buttonDoor');
    for(n in ['idleClose','idleOpen','open','close']) door.animation.addByPrefix(n,n+'0',24,n.indexOf('idle') == 0);
    door.scale.set(0.55,0.55); door.updateHitbox(); door.screenCenter(); door.antialiasing=true;
    door.animation.finishCallback=function(n) {
        if(n == 'open') door.animation.play('idleOpen');
        if(n == 'close') door.animation.play('idleClose');
    };
    door.animation.play('idleClose'); add(door);
    var play=new FlxButton(door.x,door.y,'',start);
    play.makeGraphic(Std.int(door.width),Std.int(door.height),0x00FFFFFF);
    play.onOver.callback=openDoor; play.onOut.callback=closeDoor; add(play); buttons.push(play);
    var credits=new FlxButton(100,310,'',function() {FlxG.switchState(new ModState('ShucksCredits'));});
    credits.loadGraphic(Paths.image('menus/shucks/buttonCredits'),true,362,110); add(credits); buttons.push(credits);
    var options=new FlxButton(800,300,'',function() {FlxG.switchState(new OptionsMenu());});
    options.loadGraphic(Paths.image('menus/shucks/buttonOptions'),true,379,123); add(options); buttons.push(options);
    for(n in difficulties) {
        var s=picture('menus/shucks/difficulties/'+n,0,600,0.7); s.screenCenter(FlxAxes.X);
        s.visible=n == difficulties[selected]; difficultySprites.push(s);
    }
    var left=new FlxButton(difficultySprites[0].x-62,606,'',function() {difficulty(-1);});
    left.loadGraphic(Paths.image('menus/shucks/arrowleft'),true,135,95); left.scale.set(0.55,0.55); left.updateHitbox(); add(left);
    var right=new FlxButton(difficultySprites[0].x+166,606,'',function() {difficulty(1);});
    right.loadGraphic(Paths.image('menus/shucks/arrowright'),true,135,95); right.scale.set(0.55,0.55); right.updateHitbox(); add(right);
    var label=picture('menus/shucks/difficultyText',0,576,0.7); label.screenCenter(FlxAxes.X);
    var version=new FlxText(12,FlxG.height-26,0,'Shucks 3D | Codename Engine',16); add(version);
}
function update(elapsed) {
    if(starting) return;
    if(controls.LEFT_P) difficulty(-1);
    if(controls.RIGHT_P) difficulty(1);
    if(controls.UP_P || controls.DOWN_P) selection=(selection+1)%3;
    if(controls.ACCEPT) {
        if(selection == 0) start();
        else if(selection == 1) FlxG.switchState(new ModState('ShucksCredits'));
        else FlxG.switchState(new OptionsMenu());
    }
    if(FlxG.keys.justPressed.SEVEN) {openSubState(new ModSwitchMenu()); return;}
    for(i in 0...buttons.length) buttons[i].alpha=i == selection ? 1 : 0.85;
}
function destroy() {FlxG.mouse.visible=false;}
