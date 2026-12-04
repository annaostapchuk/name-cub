{ ============================================================
  CUBEWORLD - a little block-building sandbox in Free Pascal
  Dig, build, craft tools, survive the night, find the gems
  and craft the Gem Crown!

  Compile:  fpc -O2 cubeworld.pas
  Run:      ./cubeworld        (Windows: cubeworld.exe)
  ============================================================ }
program CubeWorld;

{$mode objfpc}{$H+}

uses
  Video, Keyboard, SysUtils, Math;

const
  WW = 400;          { world width  }
  WH = 80;           { world height }
  SEA = 36;          { water level (y grows downwards) }
  MAXMOB = 8;
  DAYLEN = 3600;     { ticks in a full day (20 ticks = 1 second) }
  NIGHTSTART = 2400;
  SAVEFILE = 'cubeworld.sav';

  { colours }
  cBlack = 0; cBlue = 1; cGreen = 2; cCyan = 3; cRed = 4; cMagenta = 5;
  cBrown = 6; cLightGray = 7; cDarkGray = 8; cLightBlue = 9;
  cLightGreen = 10; cLightCyan = 11; cLightRed = 12; cLightMagenta = 13;
  cYellow = 14; cWhite = 15;

  { blocks }
  B_AIR = 0; B_GRASS = 1; B_DIRT = 2; B_STONE = 3; B_COAL = 4; B_IRON = 5;
  B_GEM = 6; B_WOOD = 7; B_LEAVES = 8; B_SAND = 9; B_WATER = 10;
  B_PLANKS = 11; B_BRICKS = 12; B_GLASS = 13; B_TORCH = 14; B_BEDROCK = 15;
  { items that are not blocks }
  I_COAL = 16; I_IRON = 17; I_GEM = 18; I_STICK = 19; I_APPLE = 20;
  I_WPICK = 21; I_SPICK = 22; I_IPICK = 23; I_SWORD = 24; I_CROWN = 25;
  NITEMS = 26;

  ItemName: array[0..NITEMS - 1] of string = (
    'Air', 'Grass', 'Dirt', 'Stone', 'Coal Ore', 'Iron Ore', 'Gem Ore',
    'Wood', 'Leaves', 'Sand', 'Water', 'Planks', 'Bricks', 'Glass', 'Torch',
    'Bedrock', 'Coal', 'Iron', 'Gem', 'Stick', 'Apple', 'Wood Pick',
    'Stone Pick', 'Iron Pick', 'Sword', 'Gem Crown');

  BChar: array[0..15] of char =
    (' ', '"', '.', '#', '*', 'o', '$', '|', '%', ':', '~', '=', '#', '+', 'i', 'X');
  BFg: array[0..15] of byte =
    (cBlack, cLightGreen, cBlack, cDarkGray, cBlack, cRed, cMagenta, cBlack,
     cLightGreen, cYellow, cLightCyan, cYellow, cLightGray, cLightCyan, cYellow, cDarkGray);
  BBg: array[0..15] of byte =
    (cBlack, cGreen, cBrown, cLightGray, cLightGray, cLightGray, cLightGray, cBrown,
     cGreen, cBrown, cBlue, cBrown, cRed, cBlack, cBlack, cBlack);
  { pick level needed: 0 = hands, 1 = wood, 2 = stone, 3 = iron, 99 = never }
  BTier: array[0..15] of byte =
    (99, 0, 0, 1, 1, 2, 3, 0, 0, 0, 99, 0, 1, 0, 0, 99);

  Hotbar: array[1..9] of byte =
    (B_DIRT, B_STONE, B_WOOD, B_PLANKS, B_SAND, B_GLASS, B_BRICKS, B_TORCH, B_LEAVES);

type
  TMob = record
    alive: boolean;
    x, y, hp, rise, fallT, moveT, burnT: integer;
  end;

  TRecipe = record
    o, oc, a, ac, b, bc: integer;
  end;

const
  Recipes: array[0..9] of TRecipe = (
    (o: B_PLANKS; oc: 4; a: B_WOOD;   ac: 1; b: -1;      bc: 0),
    (o: I_STICK;  oc: 4; a: B_PLANKS; ac: 2; b: -1;      bc: 0),
    (o: I_WPICK;  oc: 1; a: B_PLANKS; ac: 3; b: I_STICK; bc: 2),
    (o: I_SPICK;  oc: 1; a: B_STONE;  ac: 3; b: I_STICK; bc: 2),
    (o: I_IPICK;  oc: 1; a: I_IRON;   ac: 3; b: I_STICK; bc: 2),
    (o: B_TORCH;  oc: 4; a: I_COAL;   ac: 1; b: I_STICK; bc: 1),
    (o: B_BRICKS; oc: 2; a: B_STONE;  ac: 2; b: -1;      bc: 0),
    (o: B_GLASS;  oc: 1; a: B_SAND;   ac: 2; b: -1;      bc: 0),
    (o: I_SWORD;  oc: 1; a: I_IRON;   ac: 2; b: I_STICK; bc: 1),
    (o: I_CROWN;  oc: 1; a: I_GEM;    ac: 5; b: I_IRON;  bc: 3));

  MODE_TITLE = 0; MODE_PLAY = 1; MODE_CRAFT = 2; MODE_HELP = 3; MODE_WIN = 4;

var
  World: array[0..WW - 1, 0..WH - 1] of byte;
  Hgt: array[0..WW - 1] of integer;
  Inv: array[0..NITEMS - 1] of integer;
  Mobs: array[1..MAXMOB] of TMob;
  px, py, facing, rise, fallT, fallDist: integer;
  cdx, cdy, sel, hp, hurtCD, tod, dayNum, kills: integer;
  spawnX, spawnY: integer;
  tick: int64;
  msg: string;
  msgT: integer;
  mode: integer;
  running: boolean;
  lit: array of byte;
  vw, vh, camX, camY: integer;

{ ---------------------------------------------------------- helpers }

function Attr(fg, bg: byte): byte;
begin
  Result := (fg and 15) or ((bg and 7) shl 4);
end;

procedure PutCell(sx, sy: integer; ch: char; a: byte);
begin
  if (sx < 0) or (sy < 0) or (sx >= ScreenWidth) or (sy >= ScreenHeight) then Exit;
  VideoBuf^[sy * ScreenWidth + sx] := Ord(ch) or (word(a) shl 8);
end;

procedure PutStr(sx, sy: integer; const s: string; a: byte);
var
  i: integer;
begin
  for i := 1 to Length(s) do PutCell(sx + i - 1, sy, s[i], a);
end;

procedure FillRow(sy: integer; a: byte);
var
  x: integer;
begin
  for x := 0 to ScreenWidth - 1 do PutCell(x, sy, ' ', a);
end;

procedure Say(const s: string);
begin
  msg := s;
  msgT := 100;
end;

function InW(x, y: integer): boolean;
begin
  Result := (x >= 0) and (x < WW) and (y >= 0) and (y < WH);
end;

function GetB(x, y: integer): byte;
begin
  if InW(x, y) then Result := World[x, y]
  else if y < 0 then Result := B_AIR
  else Result := B_BEDROCK;
end;

function IsSolid(b: byte): boolean;
begin
  Result := not (b in [B_AIR, B_WATER, B_TORCH]);
end;

function SolidAt(x, y: integer): boolean;
begin
  Result := IsSolid(GetB(x, y));
end;

function IsOpaque(b: byte): boolean;
begin
  Result := not (b in [B_AIR, B_WATER, B_TORCH, B_GLASS, B_LEAVES]);
end;

function SkyTop(x: integer): integer;
var
  y: integer;
begin
  Result := WH - 1;
  if (x < 0) or (x >= WW) then Exit;
  for y := 0 to WH - 1 do
    if IsOpaque(World[x, y]) then
    begin
      Result := y;
      Exit;
    end;
end;

function IsNight: boolean;
begin
  Result := tod >= NIGHTSTART;
end;

function MobAt(x, y: integer): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 1 to MAXMOB do
    if Mobs[i].alive and (Mobs[i].x = x) and (Mobs[i].y = y) then
    begin
      Result := i;
      Exit;
    end;
end;

function ToolTier: integer;
begin
  if Inv[I_IPICK] > 0 then Result := 3
  else if Inv[I_SPICK] > 0 then Result := 2
  else if Inv[I_WPICK] > 0 then Result := 1
  else Result := 0;
end;

function ToolName: string;
begin
  case ToolTier of
    3: Result := 'Iron Pick';
    2: Result := 'Stone Pick';
    1: Result := 'Wood Pick';
  else
    Result := 'Hands';
  end;
end;

{ ---------------------------------------------------------- world }

procedure GenWorld;
var
  x, y, i, j, len, h, dx, dy, th, lastTree, r: integer;
  walk, ph, fx, fy, ang: double;
begin
  FillChar(World, SizeOf(World), 0);
  walk := 0;
  ph := Random * 100;
  for x := 0 to WW - 1 do
  begin
    walk := walk + (Random - 0.5) * 1.4;
    walk := EnsureRange(walk, -7, 7);
    h := Round(31 + 5 * Sin(x / 17 + ph) + 3 * Sin(x / 6.3 + ph * 2) + walk);
    Hgt[x] := EnsureRange(h, 18, 48);
  end;

  { layers }
  for x := 0 to WW - 1 do
  begin
    h := Hgt[x];
    for y := 0 to WH - 1 do
    begin
      if y < h then
      begin
        if y >= SEA then World[x, y] := B_WATER;
      end
      else if y = h then
      begin
        if h >= SEA - 1 then World[x, y] := B_SAND else World[x, y] := B_GRASS;
      end
      else if y < h + 4 then
      begin
        if h >= SEA - 1 then World[x, y] := B_SAND else World[x, y] := B_DIRT;
      end
      else
        World[x, y] := B_STONE;
      if (y = WH - 2) and (Random(2) = 0) then World[x, y] := B_BEDROCK;
      if y = WH - 1 then World[x, y] := B_BEDROCK;
    end;
  end;

  { caves: random "worms" }
  for i := 1 to 45 do
  begin
    x := Random(WW);
    fx := x;
    fy := Hgt[x] + 5 + Random(WH - Hgt[x] - 10);
    ang := Random * 2 * Pi;
    len := 30 + Random(60);
    for j := 1 to len do
    begin
      for dx := -2 to 2 do
        for dy := -2 to 2 do
          if dx * dx + dy * dy <= 2 + (j mod 3) then
          begin
            x := Round(fx) + dx;
            y := Round(fy) + dy;
            if InW(x, y) and (y < WH - 2) and (World[x, y] <> B_BEDROCK)
               and (World[x, y] <> B_WATER)
               and not ((Hgt[x] >= SEA - 1) and (y <= Hgt[x] + 3)) then
              World[x, y] := B_AIR;
          end;
      ang := ang + (Random - 0.5) * 0.8;
      fx := fx + Cos(ang);
      fy := EnsureRange(fy + Sin(ang) * 0.6, 8, WH - 4);
      if (fx < 2) or (fx > WW - 3) then Break;
    end;
  end;

  { ores }
  for x := 0 to WW - 1 do
    for y := 0 to WH - 1 do
      if World[x, y] = B_STONE then
      begin
        r := Random(1000);
        if (r < 14) and (y > Hgt[x] + 3) then World[x, y] := B_COAL
        else if (r >= 14) and (r < 23) and (y > Hgt[x] + 10) then World[x, y] := B_IRON
        else if (r >= 23) and (r < 29) and (y > WH - 25) then World[x, y] := B_GEM;
      end;

  { trees }
  lastTree := -10;
  for x := 3 to WW - 4 do
    if (World[x, Hgt[x]] = B_GRASS) and (x - lastTree > 4) and (Random(100) < 12) then
    begin
      lastTree := x;
      th := 4 + Random(2);
      for y := Hgt[x] - th to Hgt[x] - 1 do World[x, y] := B_WOOD;
      for dx := -2 to 2 do
        for dy := -2 to 1 do
          if (Abs(dx) + Abs(dy) <= 3) and InW(x + dx, Hgt[x] - th + dy)
             and (World[x + dx, Hgt[x] - th + dy] = B_AIR) then
            World[x + dx, Hgt[x] - th + dy] := B_LEAVES;
    end;

  { spawn point on dry land }
  spawnX := WW div 2;
  while (spawnX < WW - 2) and (Hgt[spawnX] >= SEA - 1) do Inc(spawnX);
  spawnY := SkyTop(spawnX) - 1;
  { make sure there is room to stand }
  World[spawnX, spawnY] := B_AIR;
  World[spawnX, spawnY - 1] := B_AIR;
end;

procedure NewGame;
var
  i: integer;
begin
  GenWorld;
  FillChar(Inv, SizeOf(Inv), 0);
  for i := 1 to MAXMOB do Mobs[i].alive := False;
  px := spawnX;
  py := spawnY;
  facing := 1;
  rise := 0; fallT := 0; fallDist := 0;
  cdx := 1; cdy := 0; sel := 1;
  hp := 10; hurtCD := 0;
  tod := 100; dayNum := 1; kills := 0;
  Say('Welcome to Cubeworld! Punch a tree (aim with arrows, SPACE to dig). H = help');
end;

{ ---------------------------------------------------------- save / load }

procedure SaveGame;
var
  f: file;
begin
  try
    AssignFile(f, SAVEFILE);
    Rewrite(f, 1);
    BlockWrite(f, World, SizeOf(World));
    BlockWrite(f, Hgt, SizeOf(Hgt));
    BlockWrite(f, Inv, SizeOf(Inv));
    BlockWrite(f, px, SizeOf(px));
    BlockWrite(f, py, SizeOf(py));
    BlockWrite(f, hp, SizeOf(hp));
    BlockWrite(f, tod, SizeOf(tod));
    BlockWrite(f, dayNum, SizeOf(dayNum));
    BlockWrite(f, kills, SizeOf(kills));
    BlockWrite(f, spawnX, SizeOf(spawnX));
    BlockWrite(f, spawnY, SizeOf(spawnY));
    CloseFile(f);
    Say('World saved to ' + SAVEFILE);
  except
    Say('Could not save the world :(');
  end;
end;

function LoadGame: boolean;
var
  f: file;
  i: integer;
begin
  Result := False;
  if not FileExists(SAVEFILE) then
  begin
    Say('No saved world yet. Press P in game to save.');
    Exit;
  end;
  try
    AssignFile(f, SAVEFILE);
    Reset(f, 1);
    BlockRead(f, World, SizeOf(World));
    BlockRead(f, Hgt, SizeOf(Hgt));
    BlockRead(f, Inv, SizeOf(Inv));
    BlockRead(f, px, SizeOf(px));
    BlockRead(f, py, SizeOf(py));
    BlockRead(f, hp, SizeOf(hp));
    BlockRead(f, tod, SizeOf(tod));
    BlockRead(f, dayNum, SizeOf(dayNum));
    BlockRead(f, kills, SizeOf(kills));
    BlockRead(f, spawnX, SizeOf(spawnX));
    BlockRead(f, spawnY, SizeOf(spawnY));
    CloseFile(f);
    for i := 1 to MAXMOB do Mobs[i].alive := False;
    rise := 0; fallT := 0; fallDist := 0; hurtCD := 0;
    cdx := 1; cdy := 0; sel := 1; facing := 1;
    Say('World loaded. Welcome back!');
    Result := True;
  except
    Say('Save file is broken :(');
  end;
end;

{ ---------------------------------------------------------- player }

procedure Respawn;
begin
  hp := 10;
  px := spawnX;
  py := spawnY;
  rise := 0; fallDist := 0; fallT := 0;
  if SolidAt(px, py) then World[px, py] := B_AIR;
  if SolidAt(px, py - 1) then World[px, py - 1] := B_AIR;
  Say('You fainted and woke up at home. Your backpack is safe!');
end;

procedure Hurt(n: integer; const why: string);
begin
  Dec(hp, n);
  Say(why);
  if hp <= 0 then Respawn;
end;

function InWater: boolean;
begin
  Result := (GetB(px, py) = B_WATER) or (GetB(px, py - 1) = B_WATER);
end;

function PlayerOnGround: boolean;
begin
  Result := SolidAt(px, py + 1);
end;

procedure MovePlayer(dir: integer);
var
  nx: integer;
begin
  facing := dir;
  if cdx * dir < 0 then cdx := -cdx;
  if (cdx = 0) and (cdy = 0) then cdx := dir;
  nx := px + dir;
  if (nx < 0) or (nx >= WW) then Exit;
  if (not SolidAt(nx, py)) and (not SolidAt(nx, py - 1)) then
    px := nx
  else if SolidAt(nx, py) and (not SolidAt(nx, py - 1)) and (not SolidAt(nx, py - 2))
          and (not SolidAt(px, py - 2)) and (PlayerOnGround or InWater) then
  begin
    { step up one block automatically }
    px := nx;
    Dec(py);
    fallDist := 0;
  end;
end;

procedure Jump;
begin
  if rise > 0 then Exit;
  if InWater then rise := 1
  else if PlayerOnGround then rise := 3;
end;

procedure UpdatePlayer;
var
  interval: integer;
  wet: boolean;
begin
  wet := InWater;
  if wet then fallDist := 0;
  if rise > 0 then
  begin
    if tick mod 2 = 0 then
    begin
      if (not SolidAt(px, py - 2)) and (py > 2) then
      begin
        Dec(py);
        Dec(rise);
      end
      else
        rise := 0;
    end;
  end
  else if not SolidAt(px, py + 1) then
  begin
    Inc(fallT);
    if wet then interval := 4
    else if fallDist < 3 then interval := 2
    else interval := 1;
    if fallT >= interval then
    begin
      fallT := 0;
      Inc(py);
      Inc(fallDist);
    end;
  end
  else
  begin
    if (fallDist > 4) and not wet then
      Hurt(fallDist - 4, 'Ouch! That was a long fall.');
    fallDist := 0;
    fallT := 0;
  end;
  if hurtCD > 0 then Dec(hurtCD);
  { slow healing }
  if (tick mod 200 = 0) and (hp < 10) then Inc(hp);
end;

procedure DigAt;
var
  tx, ty, b, drop, m: integer;
begin
  tx := px + cdx;
  ty := py + cdy;
  if not InW(tx, ty) then Exit;
  m := MobAt(tx, ty);
  if m > 0 then Exit;
  b := World[tx, ty];
  if b = B_AIR then Exit;
  if BTier[b] = 99 then
  begin
    if b = B_BEDROCK then Say('Bedrock is unbreakable. This is the bottom of the world!');
    Exit;
  end;
  if ToolTier < BTier[b] then
  begin
    case BTier[b] of
      1: Say('Too hard! You need a Wood Pick (press C to craft).');
      2: Say('Too hard! You need a Stone Pick.');
      3: Say('Gems need an Iron Pick!');
    end;
    Exit;
  end;
  { what do we get? }
  case b of
    B_GRASS: drop := B_DIRT;
    B_COAL: drop := I_COAL;
    B_IRON: drop := I_IRON;
    B_GEM: drop := I_GEM;
  else
    drop := b;
  end;
  World[tx, ty] := B_AIR;
  { water flows into the hole from above or the sides (simple) }
  if (GetB(tx, ty - 1) = B_WATER) or (GetB(tx - 1, ty) = B_WATER) or (GetB(tx + 1, ty) = B_WATER) then
    World[tx, ty] := B_WATER;
  Inc(Inv[drop]);
  if (b = B_LEAVES) and (Random(100) < 20) then
  begin
    Inc(Inv[I_APPLE]);
    Say('+1 Leaves and a juicy Apple! (Z to eat)');
  end
  else if b = B_GEM then
    Say(Format('A GEM! You have %d. Craft the Crown with 5 gems + 3 iron.', [Inv[I_GEM]]))
  else
    Say('+1 ' + ItemName[drop]);
end;

procedure PlaceAt;
var
  tx, ty, b: integer;
begin
  tx := px + cdx;
  ty := py + cdy;
  if not InW(tx, ty) then Exit;
  b := Hotbar[sel];
  if Inv[b] <= 0 then
  begin
    Say('You have no ' + ItemName[b] + '.');
    Exit;
  end;
  if not (World[tx, ty] in [B_AIR, B_WATER]) then Exit;
  if (tx = px) and ((ty = py) or (ty = py - 1)) then Exit;
  if MobAt(tx, ty) > 0 then Exit;
  if not (SolidAt(tx - 1, ty) or SolidAt(tx + 1, ty) or SolidAt(tx, ty - 1) or SolidAt(tx, ty + 1)
          or (GetB(tx, ty + 1) = B_WATER) or (World[tx, ty] = B_WATER)) then
  begin
    Say('Blocks need something to stick to.');
    Exit;
  end;
  if (b = B_TORCH) and (World[tx, ty] = B_WATER) then
  begin
    Say('Torches do not like water!');
    Exit;
  end;
  World[tx, ty] := b;
  Dec(Inv[b]);
end;

procedure EatApple;
begin
  if Inv[I_APPLE] <= 0 then
  begin
    Say('No apples. Break leaves to find some.');
    Exit;
  end;
  if hp >= 10 then
  begin
    Say('You are not hungry, you are full of health!');
    Exit;
  end;
  Dec(Inv[I_APPLE]);
  hp := Min(10, hp + 3);
  Say('Crunch! +3 health.');
end;

procedure Attack;
var
  i, dmg, hit, d: integer;
begin
  if Inv[I_SWORD] > 0 then dmg := 3 else dmg := 1;
  hit := 0;
  for i := 1 to MAXMOB do
    with Mobs[i] do
      if alive and (Abs(x - px) <= 2) and (y >= py - 2) and (y <= py + 1) then
      begin
        Dec(hp, dmg);
        Inc(hit);
        d := Sign(x - px);
        if d = 0 then d := facing;
        if not SolidAt(x + d, y) then x := x + d;
        if not SolidAt(x + d, y) then x := x + d;
        if hp <= 0 then
        begin
          alive := False;
          Inc(kills);
          if Random(3) = 0 then
          begin
            Inc(Inv[I_COAL]);
            Say('The Gloom vanished and dropped some coal!');
          end
          else
            Say('Poof! The Gloom vanished.');
        end
        else
          Say('Bonk!');
      end;
  if hit = 0 then Say('Whoosh! (nobody here)');
end;

{ ---------------------------------------------------------- mobs }

procedure SpawnMob;
var
  i, x, y, n: integer;
begin
  n := 0;
  for i := 1 to MAXMOB do if Mobs[i].alive then Inc(n);
  if n >= 6 then Exit;
  if Random(2) = 0 then x := px - 15 - Random(20) else x := px + 15 + Random(20);
  if (x < 1) or (x > WW - 2) then Exit;
  y := SkyTop(x) - 1;
  if (y < 1) or (World[x, y] <> B_AIR) then Exit;
  for i := 1 to MAXMOB do
    if not Mobs[i].alive then
    begin
      Mobs[i].alive := True;
      Mobs[i].x := x;
      Mobs[i].y := y;
      Mobs[i].hp := 4;
      Mobs[i].rise := 0;
      Mobs[i].fallT := 0;
      Mobs[i].moveT := Random(8);
      Mobs[i].burnT := 0;
      Exit;
    end;
end;

procedure UpdateMobs;
var
  i, dir, nx: integer;
  ground: boolean;
begin
  if IsNight and (tick mod 60 = 0) then SpawnMob;
  for i := 1 to MAXMOB do
    with Mobs[i] do
      if alive then
      begin
        if Abs(x - px) > 60 then
        begin
          alive := False;
          Continue;
        end;
        ground := SolidAt(x, y + 1);
        { gravity / jumping }
        if rise > 0 then
        begin
          if tick mod 2 = 0 then
            if not SolidAt(x, y - 1) then
            begin
              Dec(y);
              Dec(rise);
            end
            else
              rise := 0;
        end
        else if not ground then
        begin
          Inc(fallT);
          if fallT >= 2 then
          begin
            fallT := 0;
            Inc(y);
            if y >= WH - 1 then alive := False;
          end;
        end;
        { walking towards the player }
        Inc(moveT);
        if alive and (moveT >= 7) then
        begin
          moveT := 0;
          dir := Sign(px - x);
          nx := x + dir;
          if (dir <> 0) and not ((nx = px) and ((y = py) or (y = py - 1))) then
          begin
            if (not SolidAt(nx, y)) and (MobAt(nx, y) = 0) then
              x := nx
            else if SolidAt(nx, y) and (not SolidAt(nx, y - 1)) and (not SolidAt(x, y - 1)) and ground then
            begin
              x := nx;
              Dec(y);
            end
            else if ground then
              rise := 2;
          end;
        end;
        { bite }
        if alive and (Abs(x - px) <= 1) and (y >= py - 1) and (y <= py) and (hurtCD = 0) then
        begin
          hurtCD := 20;
          Hurt(1, 'A Gloom bit you! Press F to fight back.');
        end;
        { sunlight melts them }
        if alive and (not IsNight) and (y < SkyTop(x)) then
        begin
          Inc(burnT);
          if burnT > 30 then alive := False;
        end;
      end;
end;

{ ---------------------------------------------------------- time }

procedure UpdateTime;
begin
  Inc(tod);
  if tod = NIGHTSTART then Say('The sun is setting... Glooms come out at night! Build a shelter.');
  if tod >= DAYLEN then
  begin
    tod := 0;
    Inc(dayNum);
    Say(Format('Good morning! Day %d begins.', [dayNum]));
  end;
  if msgT > 0 then Dec(msgT);
end;

function ClockStr: string;
var
  h, m, t: integer;
begin
  t := (tod * 24 * 60) div DAYLEN;
  h := (6 + t div 60) mod 24;
  m := t mod 60;
  Result := Format('%.2d:%.2d', [h, m]);
end;

{ ---------------------------------------------------------- drawing }

procedure DrawBox(x, y, w, h: integer; const title: string);
var
  i, j: integer;
  a: byte;
begin
  a := Attr(cWhite, cBlue);
  for j := 0 to h - 1 do
    for i := 0 to w - 1 do
      if (j = 0) or (j = h - 1) then PutCell(x + i, y + j, '-', a)
      else if (i = 0) or (i = w - 1) then PutCell(x + i, y + j, '|', a)
      else PutCell(x + i, y + j, ' ', a);
  PutCell(x, y, '+', a);
  PutCell(x + w - 1, y, '+', a);
  PutCell(x, y + h - 1, '+', a);
  PutCell(x + w - 1, y + h - 1, '+', a);
  PutStr(x + (w - Length(title)) div 2, y, title, Attr(cYellow, cBlue));
end;

procedure ComputeLight;
var
  sx, sy, wx, wy, st, dx, dy, tx, ty: integer;
  night: boolean;

  procedure Light(cx, cy, r2: integer);
  var
    ax, ay, rr: integer;
  begin
    rr := Trunc(Sqrt(r2));
    for ay := cy - rr to cy + rr do
      for ax := cx - rr to cx + rr do
        if (Sqr(ax - cx) + Sqr(ay - cy) <= r2) then
        begin
          tx := ax - camX;
          ty := ay - camY;
          if (tx >= 0) and (ty >= 0) and (tx < vw) and (ty < vh) then
            lit[ty * vw + tx] := 2;
        end;
  end;

begin
  if Length(lit) <> vw * vh then SetLength(lit, vw * vh);
  night := IsNight;
  for sx := 0 to vw - 1 do
  begin
    wx := camX + sx;
    st := SkyTop(wx);
    for sy := 0 to vh - 1 do
    begin
      wy := camY + sy;
      if (wx >= 0) and (wx < WW) and (wy <= st) then
      begin
        if night then lit[sy * vw + sx] := 1 else lit[sy * vw + sx] := 2;
      end
      else
        lit[sy * vw + sx] := 0;
    end;
  end;
  { the player carries a small lantern }
  Light(px, py - 1, 17);
  { torches }
  for dy := camY - 6 to camY + vh + 6 do
    for dx := camX - 6 to camX + vw + 6 do
      if InW(dx, dy) and (World[dx, dy] = B_TORCH) then Light(dx, dy, 37);
end;

procedure DrawWorld;
var
  sx, sy, wx, wy, st, L, i: integer;
  b: byte;
  ch: char;
  fg, bg, skyBg: byte;
  night, exposed: boolean;
begin
  night := IsNight;
  if night then skyBg := cBlack
  else if (tod >= 2150) then skyBg := cBlue
  else if tod < 150 then skyBg := cBlue
  else skyBg := cCyan;

  ComputeLight;
  for sx := 0 to vw - 1 do
  begin
    wx := camX + sx;
    st := SkyTop(wx);
    for sy := 0 to vh - 1 do
    begin
      wy := camY + sy;
      if not InW(wx, wy) then
      begin
        PutCell(sx, sy, ' ', Attr(cBlack, cBlack));
        Continue;
      end;
      b := World[wx, wy];
      exposed := wy < st;
      L := lit[sy * vw + sx];
      ch := BChar[b];
      fg := BFg[b];
      bg := BBg[b];
      if b in [B_AIR, B_GLASS, B_TORCH] then
      begin
        if exposed then bg := skyBg else bg := cBlack;
      end;
      if L = 1 then
      begin
        { moonlight }
        if b in [B_AIR, B_GLASS, B_TORCH] then bg := cBlack
        else
        begin
          if BBg[b] <> cBlack then fg := BBg[b] else fg := cDarkGray;
          bg := cBlack;
        end;
        if b = B_TORCH then fg := cYellow;
        if (b = B_AIR) and exposed and (wy < 28) and (((wx * 7 + wy * 13) mod 41) = 0) then
        begin
          ch := '.';
          fg := cWhite;
        end;
      end
      else if L = 0 then
      begin
        { darkness }
        if b in [B_COAL, B_IRON, B_GEM] then ch := '#';
        if b = B_WATER then fg := cBlue else fg := cDarkGray;
        bg := cBlack;
        if b = B_TORCH then fg := cYellow;
      end;
      PutCell(sx, sy, ch, Attr(fg, bg));
    end;
  end;

  { sun or moon }
  if night then
    i := ((tod - NIGHTSTART) * vw) div (DAYLEN - NIGHTSTART)
  else
    i := (tod * vw) div NIGHTSTART;
  wx := camX + i;
  wy := camY + 1;
  if InW(wx, wy) and (World[wx, wy] = B_AIR) and (wy < SkyTop(wx)) then
  begin
    if night then PutCell(i, 1, 'C', Attr(cWhite, cBlack))
    else PutCell(i, 1, 'O', Attr(cYellow, skyBg));
  end;

  { mobs - their eyes glow, so always visible }
  for i := 1 to MAXMOB do
    with Mobs[i] do
      if alive then
      begin
        sx := x - camX;
        sy := y - camY;
        if (sx >= 0) and (sy >= 0) and (sx < vw) and (sy < vh) then
          PutCell(sx, sy, 'G', Attr(cLightMagenta, cBlack));
      end;

  { player }
  sx := px - camX;
  sy := py - camY;
  if hurtCD > 10 then fg := cLightRed else fg := cYellow;
  PutCell(sx, sy - 1, 'O', Attr(fg, cBlack));
  if facing > 0 then PutCell(sx, sy, 'P', Attr(cLightCyan, cBlack))
  else PutCell(sx, sy, 'q', Attr(cLightCyan, cBlack));

  { aiming cursor }
  wx := px + cdx;
  wy := py + cdy;
  sx := wx - camX;
  sy := wy - camY;
  if InW(wx, wy) and (sx >= 0) and (sy >= 0) and (sx < vw) and (sy < vh) then
  begin
    b := World[wx, wy];
    if b = B_AIR then ch := '+' else ch := BChar[b];
    PutCell(sx, sy, ch, Attr(cWhite, cRed));
  end;
end;

procedure DrawHud;
var
  y, x, i, b: integer;
  s: string;
  a: byte;
begin
  y := vh;
  for i := 0 to 3 do FillRow(y + i, Attr(cLightGray, cBlack));

  { line 1: health, time, tool }
  PutStr(0, y, 'HP ', Attr(cWhite, cBlack));
  for i := 1 to 10 do
    if i <= hp then PutCell(2 + i, y, '#', Attr(cLightRed, cBlack))
    else PutCell(2 + i, y, '-', Attr(cDarkGray, cBlack));
  if IsNight then s := ' Night' else s := ' Day';
  s := Format('  Day %d %s%s   Tool: %s   Gems: %d   Glooms beaten: %d',
    [dayNum, ClockStr, s, ToolName, Inv[I_GEM], kills]);
  PutStr(13, y, s, Attr(cWhite, cBlack));
  if Inv[I_CROWN] > 0 then PutStr(ScreenWidth - 8, y, '[CROWN]', Attr(cYellow, cBlack));

  { line 2: hotbar }
  x := 0;
  for i := 1 to 9 do
  begin
    b := Hotbar[i];
    if i = sel then a := Attr(cBlack, cLightGray) else a := Attr(cLightGray, cBlack);
    PutStr(x, y + 1, IntToStr(i), a);
    PutCell(x + 1, y + 1, BChar[b], Attr(BFg[b], BBg[b]));
    s := IntToStr(Inv[b]);
    PutStr(x + 2, y + 1, s, a);
    x := x + 3 + Length(s) + 1;
  end;
  PutStr(x + 1, y + 1, '< ' + ItemName[Hotbar[sel]], Attr(cYellow, cBlack));

  { line 3: other items }
  s := Format('Coal %d  Iron %d  Gem %d  Stick %d  Apple %d',
    [Inv[I_COAL], Inv[I_IRON], Inv[I_GEM], Inv[I_STICK], Inv[I_APPLE]]);
  if Inv[I_SWORD] > 0 then s := s + '  +Sword';
  PutStr(0, y + 2, s, Attr(cLightCyan, cBlack));

  { line 4: message or keys }
  if msgT > 0 then
    PutStr(0, y + 3, msg, Attr(cYellow, cBlack))
  else
    PutStr(0, y + 3, 'A/D walk W jump  Arrows aim  SPACE dig  E place  1-9 block  C craft  F hit  Z eat  H help',
      Attr(cDarkGray, cBlack));
end;

procedure DrawCraft;
var
  bx, by, i, k: integer;
  r: TRecipe;
  ok: boolean;
  s: string;
  a: byte;
begin
  bx := Max(0, (ScreenWidth - 60) div 2);
  by := Max(0, (vh - 16) div 2);
  DrawBox(bx, by, 60, 16, ' CRAFTING TABLE ');
  for i := 0 to 9 do
  begin
    r := Recipes[i];
    ok := Inv[r.a] >= r.ac;
    if r.b >= 0 then ok := ok and (Inv[r.b] >= r.bc);
    if i = 9 then k := 0 else k := i + 1;
    s := Format('%d) %-11s x%d  <-  %d %s', [k, ItemName[r.o], r.oc, r.ac, ItemName[r.a]]);
    if r.b >= 0 then s := s + Format(' + %d %s', [r.bc, ItemName[r.b]]);
    if ok then a := Attr(cLightGreen, cBlue) else a := Attr(cLightGray, cBlue);
    PutStr(bx + 2, by + 2 + i, s, a);
  end;
  PutStr(bx + 2, by + 13, 'Green = you can craft it. Press a number, ESC to close.',
    Attr(cWhite, cBlue));
end;

procedure DoCraft(i: integer);
var
  r: TRecipe;
begin
  r := Recipes[i];
  if (Inv[r.a] < r.ac) or ((r.b >= 0) and (Inv[r.b] < r.bc)) then
  begin
    Say('Not enough materials for ' + ItemName[r.o] + '.');
    Exit;
  end;
  Dec(Inv[r.a], r.ac);
  if r.b >= 0 then Dec(Inv[r.b], r.bc);
  Inc(Inv[r.o], r.oc);
  Say(Format('Crafted %d %s!', [r.oc, ItemName[r.o]]));
  if r.o = I_CROWN then mode := MODE_WIN;
end;

procedure DrawHelp;
const
  Lines: array[0..15] of string = (
    'A / D ........ walk left / right (you climb 1-block steps)',
    'W ............ jump (in water: swim up)',
    'Arrow keys ... move the red aiming square',
    'SPACE ........ dig the block under the square',
    'E or ENTER ... place the selected block',
    '1..9 ......... choose a block from the hotbar',
    'C ............ crafting table     F ... hit Glooms',
    'Z ............ eat an apple (+3 HP)',
    'P / L ........ save / load the world    Q ... quit',
    '',
    'HOW TO WIN:',
    ' wood -> planks -> sticks -> Wood Pick -> stone',
    ' Stone Pick -> iron (deep down)  Iron Pick -> gems',
    ' Craft the GEM CROWN: 5 gems + 3 iron.',
    'Glooms (G) come at night. Build a house or fight!',
    'Torches light up dark caves: 1 coal + 1 stick.');
var
  bx, by, i: integer;
begin
  bx := Max(0, (ScreenWidth - 64) div 2);
  by := Max(0, (vh - 20) div 2);
  DrawBox(bx, by, 64, 20, ' HELP ');
  for i := 0 to High(Lines) do
    PutStr(bx + 3, by + 2 + i, Lines[i], Attr(cWhite, cBlue));
  PutStr(bx + 3, by + 18, 'Press any key to go back to the game.', Attr(cYellow, cBlue));
end;

procedure DrawWin;
var
  bx, by: integer;
begin
  bx := Max(0, (ScreenWidth - 56) div 2);
  by := Max(0, (vh - 9) div 2);
  DrawBox(bx, by, 56, 9, ' VICTORY ');
  PutStr(bx + 4, by + 2, '    *  .  *    THE GEM CROWN IS YOURS!   *  .  *', Attr(cYellow, cBlue));
  PutStr(bx + 4, by + 4, Format('You ruled Cubeworld in %d day(s).', [dayNum]), Attr(cWhite, cBlue));
  PutStr(bx + 4, by + 5, 'Keep building - the world is yours now!', Attr(cWhite, cBlue));
  PutStr(bx + 4, by + 7, 'Press any key...', Attr(cLightGreen, cBlue));
end;

procedure DrawTitle;
const
  Logo: array[0..4] of string = (
    ' ###  #  #  ###   ####  #   #   ###   ###   #     ### ',
    '#     #  #  #  #  #     #   #  #   #  #  #  #     #  #',
    '#     #  #  ###   ###   # # #  #   #  ###   #     #  #',
    '#     #  #  #  #  #     ## ##  #   #  #  #  #     #  #',
    ' ###   ##   ###   ####  #   #   ###   #  #  ####  ### ');
var
  i, x, y, bx: integer;
begin
  for y := 0 to ScreenHeight - 1 do FillRow(y, Attr(cBlack, cCyan));
  bx := Max(0, (ScreenWidth - Length(Logo[0])) div 2);
  for i := 0 to 4 do
    for x := 1 to Length(Logo[i]) do
      if Logo[i][x] = '#' then PutCell(bx + x - 1, 3 + i, ' ', Attr(cBlack, cGreen))
      else PutCell(bx + x - 1, 3 + i, ' ', Attr(cBlack, cCyan));
  PutStr((ScreenWidth - 40) div 2, 10, 'a little block world, made in Pascal', Attr(cBlue, cCyan));
  { decorative ground }
  for x := 0 to ScreenWidth - 1 do
  begin
    y := ScreenHeight - 6 + Round(Sin(x / 5) * 1.5);
    PutCell(x, y, '"', Attr(cLightGreen, cGreen));
    for i := y + 1 to ScreenHeight - 1 do
      if i < y + 3 then PutCell(x, i, '.', Attr(cBlack, cBrown))
      else PutCell(x, i, '#', Attr(cDarkGray, cLightGray));
  end;
  PutStr((ScreenWidth - 34) div 2, 13, '  N  -  start a new world        ', Attr(cWhite, cBlue));
  PutStr((ScreenWidth - 34) div 2, 14, '  L  -  load the saved world     ', Attr(cWhite, cBlue));
  PutStr((ScreenWidth - 34) div 2, 15, '  Q  -  quit                     ', Attr(cWhite, cBlue));
  if msgT > 0 then PutStr((ScreenWidth - Length(msg)) div 2, 17, msg, Attr(cRed, cCyan));
end;

procedure Render;
begin
  vw := ScreenWidth;
  vh := Max(5, ScreenHeight - 4);
  if mode = MODE_TITLE then
  begin
    DrawTitle;
    UpdateScreen(False);
    Exit;
  end;
  camX := px - vw div 2;
  if WW > vw then camX := EnsureRange(camX, 0, WW - vw) else camX := 0;
  camY := py - vh div 2;
  if WH > vh then camY := EnsureRange(camY, 0, WH - vh) else camY := 0;
  DrawWorld;
  DrawHud;
  case mode of
    MODE_CRAFT: DrawCraft;
    MODE_HELP: DrawHelp;
    MODE_WIN: DrawWin;
  end;
  UpdateScreen(False);
end;

{ ---------------------------------------------------------- input }

function MapCyrillic(w: integer): char;
begin
  { so the game also works with a Ukrainian keyboard layout }
  case w of
    $0444, $0424: Result := 'A';   { ф }
    $0432, $0412: Result := 'D';   { в }
    $0446, $0426: Result := 'W';   { ц }
    $0456, $0406: Result := 'S';   { і }
    $0443, $0423: Result := 'E';   { у }
    $0441, $0421: Result := 'C';   { с }
    $0430, $0410: Result := 'F';   { а }
    $044F, $042F: Result := 'Z';   { я }
    $0440, $0420: Result := 'H';   { р }
    $0439, $0419: Result := 'Q';   { й }
    $0437, $0417: Result := 'P';   { з }
    $0434, $0414: Result := 'L';   { д }
    $0442, $0422: Result := 'N';   { т }
  else
    Result := #0;
  end;
end;

procedure HandleKey(K: TKeyEvent);
var
  ch: char;
  code: word;
  fn: boolean;
begin
  K := TranslateKeyEvent(K);
  fn := (GetKeyEventFlags(K) and 3) = kbFnKey;
  code := 0;
  ch := #0;
  if fn then code := GetKeyEventCode(K)
  else if (GetKeyEventFlags(K) and 3) = kbUniCode then
    ch := MapCyrillic(Ord(GetKeyEventUniCode(K)))
  else
    ch := UpCase(GetKeyEventChar(K));
  if (ch = #0) and not fn then
    ch := MapCyrillic(Ord(GetKeyEventUniCode(K)));

  case mode of
    MODE_TITLE:
      case ch of
        'N': begin NewGame; mode := MODE_PLAY; end;
        'L': if LoadGame then mode := MODE_PLAY;
        'Q', #27: running := False;
      end;
    MODE_CRAFT:
      case ch of
        '1'..'9': DoCraft(Ord(ch) - Ord('1'));
        '0': DoCraft(9);
        #27, 'C', 'Q': if mode = MODE_CRAFT then mode := MODE_PLAY;
      end;
    MODE_HELP, MODE_WIN:
      mode := MODE_PLAY;
    MODE_PLAY:
      begin
        if fn then
          case code of
            kbdLeft: if cdx > -4 then Dec(cdx);
            kbdRight: if cdx < 4 then Inc(cdx);
            kbdUp: if cdy > -5 then Dec(cdy);
            kbdDown: if cdy < 3 then Inc(cdy);
          end
        else
          case ch of
            'A': MovePlayer(-1);
            'D': MovePlayer(1);
            'W': Jump;
            'S': begin cdx := 0; cdy := 1; end;   { aim under your feet }
            ' ': DigAt;
            'E', #13: PlaceAt;
            '1'..'9': begin sel := Ord(ch) - Ord('0'); Say('Selected: ' + ItemName[Hotbar[sel]]); end;
            'C': mode := MODE_CRAFT;
            'H', '?': mode := MODE_HELP;
            'F': Attack;
            'Z': EatApple;
            'P': SaveGame;
            'L': LoadGame;
            'Q', #27: begin mode := MODE_TITLE; Say('Tip: press P in game to save before leaving.'); end;
          end;
      end;
  end;
end;

{ ---------------------------------------------------------- main }

var
  K: TKeyEvent;
  nextT, now: QWord;

begin
  Randomize;
  InitVideo;
  InitKeyboard;
  try
    SetCursorType(crHidden);
    ClearScreen;
    mode := MODE_TITLE;
    running := True;
    msgT := 0;
    nextT := GetTickCount64;
    while running do
    begin
      while PollKeyEvent <> 0 do
      begin
        K := GetKeyEvent;
        HandleKey(K);
        if not running then Break;
      end;
      if not running then Break;
      if mode = MODE_PLAY then
      begin
        Inc(tick);
        UpdatePlayer;
        UpdateMobs;
        UpdateTime;
      end
      else if (mode = MODE_TITLE) and (msgT > 0) then
        Dec(msgT);
      Render;
      Inc(nextT, 50);
      now := GetTickCount64;
      if nextT > now then Sleep(nextT - now)
      else nextT := now;
    end;
  finally
    SetCursorType(crUnderLine);
    ClearScreen;
    DoneKeyboard;
    DoneVideo;
  end;
  WriteLn('Thanks for playing Cubeworld!');
end.
