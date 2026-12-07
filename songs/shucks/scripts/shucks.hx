import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.util.FlxTimer;
import flixel.util.FlxColor;
import flixel.text.FlxText.FlxTextBorderStyle;
import haxe.ds.StringMap;
import funkin.game.Character;
import funkin.backend.FunkinSprite;
import funkin.backend.shaders.CustomShader;
import openfl.Assets;
import openfl.display.BlendMode;
import hxvlc.flixel.FlxVideoSprite;

// Hand port of Pouria's stage and the Shucks 3D song scripts.
// Camera: NOOBMAN / AutisticLulu. Shadows: BillyLOLwkwk.
var props = new StringMap();
var depths = new StringMap();
var characters = new StringMap();
var tweens = new StringMap();
var room = ['shucksbg','shucksbg2','light','light2','chain','chain2','chain3','hook','hook2','box','deadfore'];
var doorway = ['whitebg','shucksdoor','lightdoor','yellowlightdoor','lightdoor2','lightdoor3','chaindoor','deadforedoor'];
var versus = ['shucksvs','lightning','firevs','firevs2'];
var camOther;
var camEffects;
var camHealth;
var camScore;
var video = null;
var videoPaused = false;
var videoToClose = null;
var videoCloseError = null;
var skipHold = 0.0;
var mustHit = false;
var gfSection = false;
var chrome = 1.0;
var chromeAmount = 0.003;
var vcr = null;
var shadow = true;
var shadowColor = true;
var shadowHex = 0xFFFC0303;
var shadowCooldown = [false,false,false,false];
var shadowTimers = [];
var lastHits = [-1.0,-1.0];
var strumPos = [];
var loading = null;
var sectionZoom = 0.8;
var loadingDone = false;
var scoreJudgements = [0,0,0,0];

function num(value, fallback) {
    var n = Std.parseFloat(Std.string(value));
    return Math.isNaN(n) ? fallback : n;
}
function object(name) {
    return switch(name) {
        case 'dad', 'dadGroup': dad;
        case 'boyfriend', 'boyfriendGroup', 'bfGroup', 'bf': boyfriend;
        case 'gf', 'gfGroup': gf;
        case 'camHUD': camHUD;
        case 'camGame': camGame;
        default: props.get(name);
    };
}
function ease(name) {
    return switch(Std.string(name).toLowerCase()) {
        case 'cubeout', 'cubicout': FlxEase.cubeOut;
        case 'cubein', 'cubicin': FlxEase.cubeIn;
        case 'quadout': FlxEase.quadOut;
        case 'quadin': FlxEase.quadIn;
        case 'circout': FlxEase.circOut;
        case 'sineinout': FlxEase.sineInOut;
        case 'backin': FlxEase.backIn;
        default: FlxEase.linear;
    };
}
function tween(tag, target, values, duration, curve) {
    if(target == null) return;
    if(tweens.exists(tag)) tweens.get(tag).cancel();
    tweens.set(tag, FlxTween.tween(target, values, Math.max(0.001, num(duration, 0)), {ease:ease(curve)}));
}
function order(name, depth) {
    var s = object(name);
    if(s == null) return;
    depths.set(name, depth);
    // The second argument splices the member array; it does not destroy s.
    // Leaving holes lets add() reuse them and disrupt the stage's draw order.
    remove(s, true);
    // Keep game layers below HUD and reserve the upper cameras for overlays/video.
    var at = members.indexOf(strumLines);
    for(i in 0...members.length) {
        var m = members[i];
        if(m == null || m == s) continue;
        var found = false;
        for(key in depths.keys()) if(object(key) == m && depths.get(key) > depth) {found=true; break;}
        if(found) {at=i; break;}
    }
    insert(at < 0 ? 0 : at, s);
}
function sprite(name, image, x, y, scale, depth, camera, animated) {
    var s = new FlxSprite(x,y);
    if(animated) {
        s.frames = Paths.getSparrowAtlas(image);
        s.animation.addByPrefix('anim','idle',24,true);
        s.animation.play('anim');
    } else s.loadGraphic(Paths.image(image));
    s.scale.set(scale,scale);
    s.updateHitbox();
    s.antialiasing = true;
    if(camera == 'hud') s.cameras = [camEffects];
    if(camera == 'other') s.cameras = [camOther];
    props.set(name,s);
    add(s);
    if(camera == 'game') order(name,depth);
    return s;
}
function solid(name, color, depth, camera) {
    var s = new FlxSprite(-1500,-1500).makeGraphic(1,1,color);
    s.scale.set(6000,6000);
    s.updateHitbox();
    s.scrollFactor.set();
    if(camera != 'game') {
        s.setPosition(0,0); s.scale.set(FlxG.width,FlxG.height); s.updateHitbox();
        s.cameras = [camera == 'other' ? camOther : camEffects];
    }
    props.set(name,s); add(s);
    if(camera == 'game') order(name,depth);
    return s;
}
function visible(names, value) {
    for(n in names) if(object(n) != null) object(n).visible = value;
}
function discard(name) {
    var s = props.get(name);
    if(s == null) return;
    remove(s,true); s.destroy(); props.remove(name); depths.remove(name);
}
function colorSet(c) { dad.color=c; boyfriend.color=c; gf.color=c; }
function tintRoom(color, seconds, playerColor) {
    for(n in room) if(n != 'light' && n != 'light2')
        FlxTween.color(object(n),seconds,object(n).color,color,{ease:FlxEase.cubeOut});
    FlxTween.color(dad,seconds,dad.color,color,{ease:FlxEase.cubeOut});
    FlxTween.color(boyfriend,seconds,boyfriend.color,playerColor,{ease:FlxEase.cubeOut});
}
function prepareCharacter(c, role) {
    // Codename applies XML scale before loading the atlas. Refresh the hitbox
    // afterwards: Psych's camera uses the scaled, padded frame's midpoint.
    c.updateHitbox();
    var base = [[-287,-458],[821,38],[390,-303]][role];
    c.setPosition(base[0]+Reflect.field(c.globalOffset,'x'),base[1]+Reflect.field(c.globalOffset,'y'));
    c.globalOffset.set();
    // dance restores the authored offsets after updateHitbox centers them.
    c.dance();
}
function cacheCharacter(id, role) {
    var key = role+':'+id;
    if(characters.exists(key)) return characters.get(key);
    var c = new Character(0,0,id,role == 1);
    prepareCharacter(c,role);
    c.visible = false; c.active = false;
    characters.set(key,c);
    return c;
}
function changeCharacter(roleName, id) {
    var role = roleName == 'bf' || roleName == 'boyfriend' || roleName == '0' ? 1 : (roleName == 'gf' || roleName == '2' ? 2 : 0);
    var old = strumLines.members[role].characters[0];
    if(old.curCharacter == id) return;
    var c = cacheCharacter(id,role);
    var index = members.indexOf(old);
    c.visible = old.visible; c.active = true; c.alpha=old.alpha; c.color=old.color;
    c.scrollFactor.set(Reflect.field(old.scrollFactor,'x'),Reflect.field(old.scrollFactor,'y'));
    old.visible=false; old.active=false;
    // Variants stay cached and may be switched back to later in the chart.
    remove(old,true); insert(index < 0 ? 0 : index,c);
    strumLines.members[role].characters[0]=c;
    if(role == 0) {iconP2.setIcon(c.icon); healthBar.createFilledBar(c.iconColor,boyfriend.iconColor);}
    if(role == 1) {iconP1.setIcon(c.icon); healthBar.createFilledBar(dad.iconColor,c.iconColor);}
    if(role != 2) fitHealthFill();
    // The silhouette starts inside the opening. The full doorway variant
    // steps out in front of both the open and closed door artwork.
    if(role == 0 && id == 'dbtgdoor') order('dad',4);
    c.dance();
}
function create() {
    // A plain overlay camera keeps full-screen art upright on older downscroll builds.
    // Keep the frame, fill and icons together: HudCamera mirrors each sprite's
    // position independently, which puts the fill above the IRIDA label.
    camHealth = new FlxCamera(); camHealth.bgColor=0; FlxG.cameras.add(camHealth,false);
    // Text stays readable during opponent RGB pulses; keep its HUD fades/zoom.
    camScore = new FlxCamera(); camScore.bgColor=0; FlxG.cameras.add(camScore,false);
    camEffects = new FlxCamera(); camEffects.bgColor=0; FlxG.cameras.add(camEffects,false);
    camOther = new FlxCamera(); camOther.bgColor=0; FlxG.cameras.add(camOther,false);
    introLength=5; camHUD.alpha=0;
    for(role in 0...3) {
        var c = strumLines.members[role].characters[0];
        prepareCharacter(c,role);
        characters.set(role+':'+c.curCharacter,c);
    }
    // Preload only character variants the chart actually switches to.
    for(e in SONG.events) if(e.name == 'Shucks Event' && e.params[0] == 'Change Character') {
        var role = e.params[1] == 'bf' ? 1 : (e.params[1] == 'gf' ? 2 : 0);
        cacheCharacter(e.params[2],role);
    }
    order('dad',1); order('boyfriend',6); order('gf',5);
    boyfriend.scrollFactor.set(1.5,1.7); gf.visible=false;
    updateCamera();
    // Doorway set.
    sprite('whitebg','white',-221,-237,2.1,0,'game',false);
    sprite('shucksdoor','shucksdoor',-704,-284,0.9,3,'game',false);
    sprite('lightdoor','light',583,-327,0.5,6,'game',false);
    sprite('yellowlightdoor','yellowlight',1066,-624,0.7,9,'game',false);
    sprite('lightdoor2','light',-1426,1233,1.2,9,'game',false);
    sprite('lightdoor3','light',1760,-921,1.2,9,'game',false);
    for(n in ['yellowlightdoor','lightdoor2','lightdoor3']) { object(n).scrollFactor.set(2,2); object(n).alpha=0.8; object(n).flipX=true; }
    sprite('chaindoor','chain',530,-404,1.9,9,'game',false);
    object('chaindoor').scrollFactor.set(1.3,1.3); object('chaindoor').angle=35; object('chaindoor').flipX=true;
    sprite('deadforedoor','deadfore',1354,1100,2.2,5,'game',false).scrollFactor.set(1.4,1.4);
    // Main room. Parallax and depth match the source's intended layers.
    sprite('shucksbg','shucksbg',-793,-991,1.1,0,'game',false);
    sprite('shucksbg2','shucksbg2',-793,-991,1.1,2,'game',false);
    sprite('light','light',988,-177,0.3,3,'game',false);
    sprite('light2','light',-896,-659,0.7,3,'game',false);
    sprite('chain','chain',2276,-742,1.2,6,'game',false).scrollFactor.set(1.2,1.2); object('chain').angle=325;
    sprite('chain2','chain',852,-1326,1.7,8,'game',false).scrollFactor.set(1.5,1.5); object('chain2').angle=260;
    sprite('chain3','chain',2905,386,1.1,7,'game',false).scrollFactor.set(1.2,1.2); object('chain3').angle=335;
    sprite('hook','hook',-100,-300,1.1,12,'game',false).scrollFactor.set(1.5,1.5);
    sprite('hook2','hook2',3000,-168,1.6,12,'game',false).scrollFactor.set(2,2); object('hook2').angle=355;
    sprite('box','box',-433,542,2.4,7,'game',false).scrollFactor.set(1.2,1.2); object('box').angle=355;
    sprite('deadfore','deadfore',2261,700,1.7,13,'game',false).scrollFactor.set(1.5,1.5);
    visible(room,false);
    sprite('shucksvs','shucksvs',-29,-10,0.7,1,'game',false).scrollFactor.set();
    sprite('lightning','lightning',551,-185,0.8,4,'game',true).scrollFactor.set();
    sprite('firevs','fire',-41,-29,1.1,2,'game',true).scrollFactor.set();
    sprite('firevs2','fire2',-104,-24,1.1,3,'game',true).scrollFactor.set();
    visible(versus,false);
    sprite('redbg','redbg',79,-157,1.3,0,'game',true).visible=false;
    sprite('breakdown','breakdown',-600,-600,2.9,0,'game',true).visible=false;
    for(n in ['firegif','fire2','fire3']) {
        sprite(n,n,-600,-400,2.2,n == 'firegif' ? 10 : 2,'game',true).scrollFactor.set(0.5,0.5);
        object(n).alpha=0;
    }
    solid('redback',0xFFFF0000,-1,'game').visible=false;
    solid('black',0xFF000000,20,'game');
    solid('red',0xFFFF0000,20,'game').alpha=0;
    sprite('speed','speed',0,0,1,0,'hud',true).visible=false;
    sprite('redui','redui',0,0,1,0,'hud',true).alpha=0;
    sprite('rose','rose',0,0,1,0,'hud',true).alpha=0;
    // These full-screen edge animations belong below gameplay UI. Keeping
    // them on camEffects makes their red edges cover receptors and health.
    for(n in ['speed','redui','rose']) {
        var effect=object(n); effect.cameras=[camHUD]; effect.scrollFactor.set();
        remove(effect,true); insert(members.indexOf(strumLines),effect);
    }
    // The upstream whiteui asset is absent and never used by its chart.
    solid('whiteui',0xFFFFFFFF,0,'hud').alpha=0;
    sprite('blood','blood',0,0,1,0,'hud',false).alpha=0;
    solid('white',0xFFFFFFFF,0,'hud').alpha=0;
    sprite('logo','logo',0,100,0.45,0,'hud',false).screenCenter(FlxAxes.X);
    object('logo').alpha=0;
    sprite('shucks','shucks',0,0,0.45,0,'hud',false).screenCenter(); object('shucks').alpha=0;
    sprite('yourturn','yourturn',0,0,0.6666666,0,'other',false).alpha=0;
    solid('whiteother',0xFFFFFFFF,0,'other').alpha=0;
    solid('upperBar',0xFF000000,0,'hud'); object('upperBar').scale.set(1500,350); object('upperBar').updateHitbox(); object('upperBar').setPosition(-110,-350);
    solid('lowerBar',0xFF000000,0,'hud'); object('lowerBar').scale.set(1500,350); object('lowerBar').updateHitbox(); object('lowerBar').setPosition(-110,720);
    // Cinematic masks are behind receptors and the HUD, like the source's
    // addLuaSprite(..., false). camEffects is above all gameplay UI.
    for(n in ['upperBar','lowerBar']) {
        var bar=object(n); bar.cameras=[camHUD];
        remove(bar,true); insert(members.indexOf(strumLines),bar);
    }
    loading=sprite('loadingBG','loadingBG',0,0,0.6666666,0,'other',false);
    if(Options.gameplayShaders) {
        vcr=new CustomShader('vcr'); vcr.rOffset=0.0; vcr.gOffset=0.0; vcr.bOffset=0.0;
        camGame.addShader(vcr); camHUD.addShader(vcr); camHealth.addShader(vcr); camEffects.addShader(vcr);
    }
}
function postCreate() {
    // Psych adds section zoom pulses below 1.35. Codename's default
    // multiplier also scales the stage's authored zoom and only camHUD.
    useCamZoomMult=false;
    maxCamZoom=1.35;
    // This dynamic native callback otherwise writes a different score string
    // every frame before postUpdate restores ours, regenerating text twice.
    updateRatingStuff=null;
    // Psych uses one centered Fishwrapper row, rather than three native labels.
    scoreTxt.setFormat(Paths.font('fishwrapper.ttf'),24,0xFFFF0000,'center',FlxTextBorderStyle.OUTLINE,0xFF000000);
    scoreTxt.borderSize=1.25; scoreTxt.antialiasing=true;
    scoreTxt.fieldWidth=FlxG.width; scoreTxt.x=0;
    missesTxt.visible=false; accuracyTxt.visible=false;
    var hudY=FlxG.height*(downscroll ? 0.11 : 0.89);
    sprite('healthBarOverlay','heathbar',0,hudY-68,0.6,0,'hud',false).screenCenter(FlxAxes.X);
    // Put the HUD frame below the icons and score.
    var frame=object('healthBarOverlay'); remove(frame,true); insert(members.indexOf(iconP1),frame);
    frame.cameras=[camHealth];
    healthBarBG.visible=false;
    fitHealthFill();
    for(s in [healthBar,iconP1,iconP2,scoreTxt,missesTxt,accuracyTxt]) s.cameras=[camHealth];
    scoreTxt.cameras=[camScore];
    // Native popups default to world space, behind our stage artwork. Psych
    // puts them on its HUD and displays digits from the first player hit.
    comboGroup.cameras=[camHealth]; comboGroup.scrollFactor.set();
    comboGroup.setPosition(FlxG.width*0.35,FlxG.height*0.5-60);
    minDigitDisplay=0;
    iconP1.y=hudY-75; iconP2.y=hudY-75;
    for(s in [scoreTxt,missesTxt,accuracyTxt]) s.y=hudY+40;
    updateScoreLabel();
    for(s in cpuStrums.members) strumPos.push([s.x,s.y]);
    defaultCamZoom=sectionZoom;
    camGame.followLerp=0.04;
}
function updateScoreLabel() {
    var label='?';
    if(accuracy >= 0) {
        var value=Math.max(0,Math.min(1,accuracy));
        var names=['You Suck!','Shit','Bad','Bruh','Meh','Nice','Good','Great','Sick!','Perfect!!'];
        var limits=[0.2,0.4,0.5,0.6,0.69,0.7,0.8,0.9,1];
        label=names[9];
        for(i in 0...limits.length) if(value < limits[i]) {label=names[i]; break;}
        var fc='';
        if(misses > 0) fc=misses < 10 ? 'SDCB' : 'Clear';
        else if(scoreJudgements[2] > 0 || scoreJudgements[3] > 0) fc='FC';
        else if(scoreJudgements[1] > 0) fc='GFC';
        else if(scoreJudgements[0] > 0) fc='SFC';
        label+=' ('+Math.floor(value*10000)/100+'%) - '+fc;
    }
    scoreTxt.text='Score: '+songScore+' | Misses: '+misses+' | Rating: '+label;
}
function fitHealthFill() {
    var frame=object('healthBarOverlay');
    if(frame == null) return;
    // The atlas's long opening immediately below IRIDA spans x=197..1573,
    // y=122..137. Fit the live health fill to that opening at the 0.6 scale.
    healthBar.setGraphicSize(1377*0.6,16*0.6); healthBar.updateHitbox();
    // Psych clips its custom bar continuously. FlxBar defaults to only 100
    // divisions, making small damage/healing changes jump by about 8 pixels.
    healthBar.numDivisions=healthBar.barWidth;
    healthBar.setPosition(frame.x+197*0.6,frame.y+122*0.6);
}
function onStartCountdown(e) {
    if(loadingDone) return;
    // Codename still processes chart events while the countdown is cancelled.
    // Hold the clock before zero so the intro video waits for the song audio,
    // rather than playing through the six-second loading screen on its own.
    Conductor.songPosition=-Conductor.crochet*introLength;
    e.cancel();
    new FlxTimer().start(6,function(_) {
        loadingDone=true;
        tween('loading',loading,{alpha:0},0.5,'backIn');
        new FlxTimer().start(0.6,function(_) {discard('loadingBG'); loading=null;});
        startCountdown();
    });
}
function onCountdown(e) {
    e.spritePath=[null,'ready','set','go',null][e.swagCounter];
    e.soundPath=['intro3','intro2','intro1','introGo',null][e.swagCounter];
    e.volume=0.6; e.scale=1;
}
function onNoteCreation(e) {
    e.noteSprite='game/notes/shucks';
    e.note.splash='shucks';
    if(e.noteType == 'Alt Animation') e.animSuffix='-alt';
}
function opponentNoteAlpha(note) {
    // Psych copies receptor alpha onto incoming notes; Codename does not.
    // Keep the source's 0.1 opacity and its 0.6 sustain multiplier in every set.
    if(note.strumLine == cpuStrums) note.alpha=note.isSustainNote ? 0.06 : 0.1;
}
function onPostNoteCreation(e) { opponentNoteAlpha(e.note); }
function onNoteUpdate(e) { opponentNoteAlpha(e.note); }
function onStrumCreation(e) { e.sprite='game/notes/shucks'; }
function updateZoom(step) {
    if(step <= 640) sectionZoom=mustHit ? 0.65 : 0.8;
    else if(step <= 1024) sectionZoom=mustHit ? 0.6 : 0.5;
    else if(step <= 1240) sectionZoom=mustHit ? 1.1 : 1;
    else if(step >= 1344 && step <= 1472) sectionZoom=mustHit ? 1.5 : 1;
    else if(step >= 1472 && step <= 1728) sectionZoom=mustHit ? 0.6 : 0.5;
    else if(step <= 1984 && step >= 1728) sectionZoom=mustHit ? 0.8 : 0.7;
    else if(step <= 2816 && step >= 1984) sectionZoom=mustHit ? 1 : 0.9;
    else if(step <= 2944 && step >= 2816) sectionZoom=0.3;
    else if(step <= 3456 && step >= 2944) sectionZoom=1;
    else if(step <= 3712 && step >= 3456) sectionZoom=mustHit ? 0.6 : 0.5;
    else if(step <= 3968 && step >= 3712) sectionZoom=0.4;
    else if(step <= 4352 && step >= 3968) sectionZoom=0.5;
    else if(step <= 5000 && step >= 4352) sectionZoom=0.7;
    defaultCamZoom=sectionZoom;
}
function stepHit(step) {
    updateZoom(step);
    switch(step) {
        case 512:
            chromeAmount=0.0025; discard('whitebg'); discard('shucksdoor');
            sprite('shucksdoorclose','shucksdoorclose',-704,-284,0.9,3,'game',false);
        case 640:
            chromeAmount=0.0035; boyfriend.scrollFactor.set(1,1); gf.visible=true;
            discard('shucksdoorclose'); for(n in doorway) discard(n);
            // Source list insertion at index 5 puts Rose behind Marvin.
            // Equal sorted depths put her on top, including her arm shadows.
            order('boyfriend',5); order('gf',4); order('dad',9); visible(room,true);
        case 1024: chromeAmount=0.01;
        case 1088: chromeAmount=0.0025;
        case 1152: gf.visible=false; visible(room,false); visible(versus,true);
        case 1344: gf.visible=true; visible(room,true); for(n in versus) discard(n);
        case 1408: visible(room,false); visible(['dad','bf','gf'],false);
        case 1472: chromeAmount=0.0035; visible(room,true); visible(['dad','bf','gf'],true);
        case 1728: chromeAmount=0.005;
        case 1856: chromeAmount=0.00025;
        case 1984: chromeAmount=0; tintRoom(0xFF101010,20,0xFF757575);
        case 2528: tintRoom(0xFFFFFFFF,1,0xFFFFFFFF); discard('rose');
        case 2560: visible(room,false);
        case 2944: chromeAmount=0.005; visible(['redbg','speed'],true); boyfriend.visible=false; gf.visible=false;
        case 3168: discard('redbg'); discard('speed'); visible(['dad','bf','gf'],false);
        case 3456:
            visible(['dad','bf','gf'],true); visible(room,true); order('dad',7);
            tween('fire1',object('firegif'),{alpha:0.2},10,'cubeout');
            tween('fire2',object('fire2'),{alpha:0.4},10,'cubeout');
            tween('fire3',object('fire3'),{alpha:0.5},10,'cubeout');
        case 3712: chromeAmount=0.015; for(n in room) discard(n); order('dad',27);
        case 3968:
            chromeAmount=0.005;
            tween('fire2',object('fire2'),{alpha:0.4},10,'cubeout');
            tween('fire3',object('fire3'),{alpha:0.5},10,'cubeout');
            gf.visible=false; object('breakdown').visible=true;
        case 4352: chromeAmount=0.01;
    }
}
// Mid-song video overlays keep the instrumental and chart running, as in Psych.
function closeVideo() {
    videoToClose=null; videoCloseError=null;
    videoPaused=false; skipHold=0;
    if(video == null) return;
    var old=video; video=null; remove(old,true); old.destroy();
}
function playVideo(name) {
    closeVideo();
    // The ending clip finishes before the instrumental. Keep a top-camera
    // black cover beneath it until the state exits, including on skip/error.
    if(name == 'end' && !props.exists('endingBlack')) solid('endingBlack',0xFF000000,0,'other');
    var assetPath=Paths.file('videos/'+name+'.mp4');
    var localPath=Assets.getPath(assetPath);
    if(localPath == null || localPath == '') {
        trace('Shucks3D: could not resolve video asset '+assetPath);
        return;
    }
    // Use the concrete class so the HScript importer/linker retains hxvlc.
    video=new FlxVideoSprite();
    // Match Codename's own player: manage pausing here and start playback on
    // the next timer tick after load, once the new sprite is in the state.
    video.autoPause=false; video.scrollFactor.set();
    video.cameras=[camOther]; video.antialiasing=true;
    var current=video;
    current.bitmap.onFormatSetup.add(function() {
        if(video != current) return;
        current.setGraphicSize(FlxG.width); current.updateHitbox(); current.screenCenter();
    });
    // VLC dispatches these signals from its event handling. Disposing the
    // player there can wait on the callback that is still running. Only mark
    // completion here; release the player from the next game update instead.
    current.bitmap.onEndReached.add(function() {
        if(video == current) videoToClose=current;
    });
    current.bitmap.onEncounteredError.add(function() {
        if(video != current) return;
        videoCloseError=localPath; videoToClose=current;
    });
    add(current);
    try {
        if(current.load(localPath)) new FlxTimer().start(0.001,function(_) {
            if(video != current) return;
            if(!current.play()) {
                trace('Shucks3D: could not start video '+localPath);
                closeVideo();
            } else if(videoPaused) current.pause();
        });
        else {trace('Shucks3D: could not load video '+localPath); closeVideo();}
    } catch(error:Dynamic) {
        trace('Shucks3D: video '+localPath+': '+Std.string(error));
        closeVideo();
    }
}
function onEvent(e) {
    var ev=e.event;
    if(ev.name == 'Shucks Section') {
        e.cancel(); mustHit=ev.params[0]; gfSection=ev.params[1];
        curCameraTarget=mustHit ? 1 : 0; updateZoom(curStep); return;
    }
    if(ev.name != 'Shucks Event') return;
    e.cancel();
    var n=ev.params[0]; var a=Std.string(ev.params[1]); var b=Std.string(ev.params[2]);
    switch(n) {
        case 'Videoplayer': playVideo(a);
        case 'Change Character': changeCharacter(a,b);
        case 'Edit Shadow': if(a == 'dad') shadow=b == 'true';
        case 'Edit Shadow Color': if(a == 'dad') shadowColor=b == 'true';
        case 'Edit Shadow HexColor': if(a == 'dad') shadowHex=FlxColor.fromString('#'+b);
        case 'fadein', 'fadeout': tween(a,object(a),{alpha:n == 'fadein' ? 1 : 0},b,'linear');
        case 'Hud Fade': tween('hud',camHUD,{alpha:num(a,1)},num(b,1)*Conductor.stepCrochet/1000,'linear');
        case 'Add Camera Zoom': if(Options.camZoomOnBeat) {camGame.zoom+=num(a,0.015); camHUD.zoom+=num(b,0.03);}
        case 'Screen Shake':
            var x=a.split(','); var y=b.split(',');
            camGame.shake(num(x[1],0),num(x[0],0)); camHUD.shake(num(y[1],0),num(y[0],0));
        case 'OpponentNotesFade':
            for(s in cpuStrums.members) tween('oppAlpha'+s.ID,s,{alpha:num(b,0.1)},a,'quadout');
        case 'Cinematics (With HUD)':
            var distance=num(b,0);
            tween('upper',object('upperBar'),{y:-350+Math.max(0,distance)},a,distance>0?'quadout':'quadin');
            tween('lower',object('lowerBar'),{y:720-Math.max(0,distance)},a,distance>0?'quadout':'quadin');
        case 'zoom': tween('zoom',camGame,{zoom:num(a,0.9)},b,'sineinout');
        case 'Play Animation':
            var c=object(b); if(c != null && c.hasAnim(a)) c.playAnim(a,true);
        case 'red or white':
            object('redback').visible=a == 'true'; colorSet(a == 'true' ? 0xFF000000 : 0xFFFFFFFF);
        case 'addimage': sprite(a,a,0,0,1,0,'hud',false);
    }
}
function ghost(c, direction, red, seconds) {
    if(c == null || !c.visible || c.frame == null) return;
    // Character animations use frameOffset in Codename, not FlxSprite.offset.
    // Use the same renderer so both static chord ghosts and red trails align.
    var s=new FunkinSprite(c.x,c.y);
    s.frames=c.frames; s.frame=c.frame;
    s.offset.set(Reflect.field(c.offset,'x'),Reflect.field(c.offset,'y'));
    s.frameOffset.set(Reflect.field(c.frameOffset,'x'),Reflect.field(c.frameOffset,'y'));
    s.scale.set(Reflect.field(c.scale,'x'),Reflect.field(c.scale,'y')); s.flipX=c.flipX; s.flipY=c.flipY; s.angle=c.angle;
    s.scrollFactor.set(Reflect.field(c.scrollFactor,'x'),Reflect.field(c.scrollFactor,'y')); s.antialiasing=c.antialiasing;
    var dx=direction == 0 ? -75 : (direction == 3 ? 75 : 0);
    var dy=direction == 1 ? 75 : (direction == 2 ? -75 : 0);
    if(red) {
        // Opponent Shadow.lua starts the base sing animation for this direction,
        // even on alt notes. onNoteHit runs before native singing in Codename,
        // so copying c.frame here can capture idle/the previous direction.
        var name='sing'+['LEFT','DOWN','UP','RIGHT'][direction];
        var anim=c.animation.getByName(name);
        if(anim != null) {
            s.animation.add('afterimage',anim.frames,anim.frameRate,false);
            s.animation.play('afterimage');
            var offset=c.animOffsets.get(name);
            if(offset != null) s.frameOffset.set(Reflect.field(offset,'x'),Reflect.field(offset,'y'));
        }
        s.color=shadowColor ? shadowHex : c.color; s.blend=BlendMode.ADD;
    }
    insert(members.indexOf(c),s);
    FlxTween.tween(s,{alpha:0,x:s.x+(red?dx:0),y:s.y+(red?dy:0)},seconds,{ease:FlxEase.quadOut,onComplete:function(_) {remove(s,true);s.destroy();}});
}
function onNoteHit(e) {
    if(e.noteType == 'GF Sing') e.characters=[gf];
    if(e.noteType == 'No Animation') e.animCancelled=true;
    if(e.noteType == 'Alt Animation') e.animSuffix='-alt';
    if(e.player) {
        e.showRating=!e.note.isSustainNote;
        e.displayRating=true; e.displayCombo=false;
        e.ratingPrefix='game/score/'; e.ratingSuffix='';
        e.ratingScale=0.7; e.numScale=0.5;
        e.ratingAntialiasing=true; e.numAntialiasing=true;
        if(!e.note.isSustainNote) {
            var judgement=['sick','good','bad','shit'].indexOf(e.rating);
            if(judgement >= 0) scoreJudgements[judgement]++;
        }
        // Source Note.hitHealth is 0.02; its default guitarHeroSustains mode
        // rewards the head only. Codename otherwise heals 0.023 on every piece.
        e.healthGain=e.note.isSustainNote ? 0 : 0.02;
        if(!e.note.isSustainNote && lastHits[1] == e.note.strumTime) ghost(boyfriend,e.direction,false,0.5);
        if(!e.note.isSustainNote) lastHits[1]=e.note.strumTime;
        if(e.rating == 'sick' && !e.note.isSustainNote) {
            var receptor=playerStrums.members[e.direction];
            var glow=new FlxSprite(receptor.x,receptor.y); glow.frames=receptor.frames;
            glow.animation.addByPrefix('confirm',['left','down','up','right'][e.direction]+' confirm',24,false);
            glow.animation.play('confirm'); glow.cameras=[camHUD]; glow.blend=BlendMode.ADD;
            // Confirm frames are larger than the receptor's static frames.
            // Refresh their hitbox/origin before centering, then let the scale
            // tween expand around that center without changing the hitbox.
            glow.scale.set(0.5,0.5); glow.updateHitbox();
            glow.setPosition(receptor.x+(receptor.width-glow.width)*0.5,receptor.y+(receptor.height-glow.height)*0.5);
            glow.scrollFactor.set(Reflect.field(receptor.scrollFactor,'x'),Reflect.field(receptor.scrollFactor,'y'));
            glow.angle=receptor.angle; glow.antialiasing=receptor.antialiasing;
            add(glow);
            FlxTween.tween(glow.scale,{x:0.9,y:0.9},0.5,{ease:FlxEase.quadOut});
            FlxTween.tween(glow,{alpha:0},0.5,{startDelay:0.15,ease:FlxEase.quadOut,onComplete:function(_) {remove(glow,true);glow.destroy();}});
        }
        return;
    }
    if(curStep < 2016 || curStep > 2528) {camGame.shake(0.002,0.1);camHUD.shake(0.001,0.1);}
    chrome+=chromeAmount;
    // Health Drain.lua skips Rose's sections/note types using this condition.
    // Keep damage on sustain hits too, with the source's non-lethal threshold.
    if(!(gfSection && !mustHit || mustHit && e.noteType == 'GF Sing') && health > 0.5) health-=0.007;
    if(e.noteType == 'GF Sing') return;
    if(!e.note.isSustainNote && lastHits[0] == e.note.strumTime) ghost(dad,e.direction,false,0.5);
    if(!e.note.isSustainNote) lastHits[0]=e.note.strumTime;
    // Keep every source timer; song time also holds them while paused.
    for(timer in shadowTimers.copy()) if(Conductor.songPosition >= timer.time) {
        shadowCooldown[timer.direction]=true; shadowTimers.remove(timer);
    }
    if(shadow && (!e.note.isSustainNote || shadowCooldown[e.direction])) {
        ghost(dad,e.direction,true,0.35);
        // Each source trail starts its own timer. A later head must not
        // postpone an earlier timer and suppress the next sustain trail.
        var direction=e.direction;
        shadowCooldown[direction]=false;
        shadowTimers.push({direction:direction,time:Conductor.songPosition+700});
    }
    if(curStep >= 3968 && !e.note.isSustainNote) {
        var s=new FlxSprite(FlxG.random.int(0,30)*50,200);
        s.frames=Paths.getSparrowAtlas('notes');
        s.animation.addByPrefix('note',['purple0','blue0','green0','red0'][e.direction],24,true); s.animation.play('note');
        // Stuff.lua adds behind the lowest character group, even when hidden.
        var at=members.length;
        for(c in [gf,boyfriend,dad]) {
            var i=members.indexOf(c);
            if(i >= 0 && i < at) at=i;
        }
        insert(at,s);
        // defaultOpponentY is the stage's DAD_Y (-458), not receptor y.
        FlxTween.tween(s,{y:-458+300,alpha:0},2,{ease:FlxEase.circOut,onComplete:function(_) {remove(s,true);s.destroy();}});
    }
}
function onCameraMove(e) {
    // moveCamera() runs before the camera update on every engine frame. Letting
    // it run replaces Psych's player offset (-camx) with Codename's (+camx).
    e.cancel();
    updateCamera();
}
function bindHitPopups() {
    // RotatingSpriteGroup.recycleLoop creates/reuses sprites in its internal
    // group, bypassing FlxSpriteGroup.preAdd (camera/scroll-factor inheritance).
    // Assign the actual children after native hit processing, including reuse.
    for(s in comboGroup.members) if(s != null && s.exists) {
        s.cameras=[camHealth];
        s.scrollFactor.set();
    }
}
function onPostNoteHit(e) {if(e.player) bindHitPopups();}
function update(elapsed) {
    if(videoToClose != null && videoToClose == video) {
        if(videoCloseError != null) trace('Shucks3D: video decoder failed for '+videoCloseError);
        closeVideo();
    }
    updateCamera();
}
function updateCamera() {
    // Camera nudges follow the current sing animation (NOOBMAN / AutisticLulu).
    var c=mustHit ? boyfriend : dad;
    if(c != null && c.animation.curAnim != null) {
        var anim=c.animation.curAnim.name;
        // Keep scalar coordinates: this build cannot expose FlxPoint.x/y
        // directly to HScript. Psych's player camx has the opposite sign.
        var focusX=c.x+c.width*0.5;
        var focusY=c.y+c.height*0.5;
        var camOffsetX=Reflect.field(c.cameraOffset,'x');
        var camOffsetY=Reflect.field(c.cameraOffset,'y');
        focusX+=mustHit ? -100-camOffsetX : 100+camOffsetX;
        focusY+=-100+camOffsetY;
        if(anim.indexOf('LEFT') >= 0) focusX-=50;
        if(anim.indexOf('RIGHT') >= 0) focusX+=50;
        if(anim.indexOf('UP') >= 0) focusY-=50;
        if(anim.indexOf('DOWN') >= 0) focusY+=50;
        camFollow.setPosition(focusX,focusY);
    }
}
function postUpdate(elapsed) {
    bindHitPopups();
    // Refresh the combined row after scoring/misses have been applied.
    updateScoreLabel();
    defaultCamZoom=sectionZoom;
    camHealth.alpha=camHUD.alpha; camHealth.zoom=camHUD.zoom; camHealth.angle=camHUD.angle;
    camScore.alpha=camHUD.alpha; camScore.zoom=camHUD.zoom; camScore.angle=camHUD.angle;
    camEffects.alpha=camHUD.alpha; camEffects.zoom=camHUD.zoom; camEffects.angle=camHUD.angle;
    for(i in 0...cpuStrums.members.length) {
        var s=cpuStrums.members[i];
        if(i < strumPos.length) {s.x=strumPos[i][0]+FlxG.random.int(-4,4);s.y=strumPos[i][1]+FlxG.random.int(-4,4);}
        // Both source scripts ultimately force these strums to alpha 0.1.
        s.alpha=0.1;
    }
    iconP1.x=FlxG.width-260; iconP2.x=120;
    chrome=FlxMath.lerp(chrome,0,Math.min(1,elapsed*20));
    if(vcr != null) {vcr.rOffset=chrome;vcr.gOffset=0.0;vcr.bOffset=-chrome;}
    if(video != null && !videoPaused) {
        if(controls.ACCEPT) skipHold+=elapsed; else skipHold=0;
        if(skipHold >= 1) closeVideo();
    }
}
function onSubstateOpen(e) {if(video != null) {video.pause();videoPaused=true;}}
function onSubstateClose(e) {if(video != null) {video.resume();videoPaused=false;}}
function onFocusLost() {if(FlxG.autoPause && video != null) video.pause();}
function onFocus() {if(FlxG.autoPause && video != null && !videoPaused) video.resume();}
function onGameOver(e) {closeVideo();camHealth.visible=false;camScore.visible=false;camEffects.visible=false;camOther.visible=false;}
function destroy() {
    closeVideo();
    // Flixel resets (and destroys) cameras before destroying the old state.
    // Only touch cameras still registered when script cleanup runs.
    if(vcr != null) {
        for(c in [camGame,camHUD,camHealth,camEffects])
            if(c != null && FlxG.cameras.list.indexOf(c) >= 0) c.removeShader(vcr);
        vcr=null;
    }
    for(c in characters) if(members.indexOf(c) < 0) c.destroy();
    for(c in [camOther,camEffects,camScore,camHealth])
        if(c != null && FlxG.cameras.list.indexOf(c) >= 0) FlxG.cameras.remove(c,true);
    camOther=null; camEffects=null; camScore=null; camHealth=null;
}
