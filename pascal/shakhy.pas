{ ============================================================
  Шахова майстерня — консольна версія на Free Pascal
  Компіляція:  fpc -O2 shakhy.pas      Запуск:  ./shakhy
  Що є: шахи з ботом (4 рівні) або удвох, годинник 5/10/15/20 хв,
  злиття фігур (з відміною), зброя/іграшки/вбивчі іграшки/портали
  зі стрільбою та перезарядкою, перетворення пішака (з відміною),
  портальні міні-ігри, режим «Полігон».
  ============================================================ }
program Shakhy;
{$mode objfpc}{$H+}
uses SysUtils {$IFDEF WINDOWS}, Windows{$ENDIF};

const
  MP = 1; MN = 2; MB = 4; MR = 8; MW = 16; MK = 32; MQ = MB or MR;
  MATE = 100000; INF = 1000000;
  { візерунки прицілу }
  PT_LINE3 = 1; PT_ORTHO = 2; PT_DIAG = 3; PT_ADJ = 4; PT_KNIGHT = 5;
  PT_BLAST = 6; PT_CONE = 7; PT_PIERCE = 8; PT_JUMP2 = 9;
  { ефекти }
  EF_KILL = 1; EF_FREEZE = 2; EF_PUSH = 3; EF_PULL = 4; EF_SWAP = 5;
  EF_SHRINK = 6; EF_JUMP = 7; EF_RECOIL = 8; EF_SPLASH = 9; EF_PORTAL = 10;
  { види ходів }
  MV_NORMAL = 0; MV_MERGE = 1; MV_SHOT = 2; MV_CASTLE = 3; MV_EP = 4;

type
  TItem = record
    nm: string[80];
    cat, pat, eff, rl, w, prm: byte;
    ds: string[255];
  end;

const
  NI = 23;
  CATNAME: array[1..4] of string[40] = ('🔫 Зброя', '🧸 Іграшки', '💀 Вбивчі іграшки', '🌀 Портали');
  ITEMS: array[1..NI] of TItem = (
    (nm:'Пістолет'; cat:1; pat:PT_LINE3; eff:EF_KILL; rl:2; w:10; prm:0; ds:'б''є першого ворога на відстані до 3 клітинок у будь-який бік'),
    (nm:'Снайперка'; cat:1; pat:PT_ORTHO; eff:EF_KILL; rl:4; w:5; prm:0; ds:'б''є першого ворога по прямій на будь-яку відстань'),
    (nm:'Арбалет'; cat:1; pat:PT_DIAG; eff:EF_KILL; rl:3; w:5; prm:0; ds:'б''є першого ворога по діагоналі на будь-яку відстань'),
    (nm:'Дробовик'; cat:1; pat:PT_ADJ; eff:EF_KILL; rl:3; w:10; prm:0; ds:'знищує всіх ворогів довкола (8 клітинок)'),
    (nm:'Бумеранг'; cat:1; pat:PT_KNIGHT; eff:EF_KILL; rl:2; w:10; prm:0; ds:'летить буквою «Г», як кінь'),
    (nm:'Граната'; cat:1; pat:PT_BLAST; eff:EF_KILL; rl:4; w:2; prm:0; ds:'кидок до 2 клітинок: вибух хрестом (ціль і 4 сусіди)'),
    (nm:'Вогнемет'; cat:1; pat:PT_CONE; eff:EF_KILL; rl:3; w:2; prm:0; ds:'конус вогню на 2 ряди вперед'),
    (nm:'Лазер'; cat:1; pat:PT_PIERCE; eff:EF_KILL; rl:5; w:1; prm:0; ds:'пробиває наскрізь: усі вороги на промені'),
    (nm:'Сніжка'; cat:2; pat:PT_LINE3; eff:EF_FREEZE; rl:2; w:10; prm:2; ds:'заморожує ворога на 2 ходи (до 3 клітинок)'),
    (nm:'Водяний пістолет'; cat:2; pat:PT_ORTHO; eff:EF_PUSH; rl:2; w:10; prm:0; ds:'відштовхує ворога на 1 клітинку'),
    (nm:'Магніт'; cat:2; pat:PT_DIAG; eff:EF_PULL; rl:2; w:5; prm:0; ds:'притягує ворога по діагоналі на 1 клітинку до себе'),
    (nm:'Чарівна паличка'; cat:2; pat:PT_KNIGHT; eff:EF_SWAP; rl:3; w:5; prm:0; ds:'міняється місцями з ворогом (стрибок конем)'),
    (nm:'Зменшувальний промінь'; cat:2; pat:PT_JUMP2; eff:EF_SHRINK; rl:4; w:2; prm:0; ds:'ворог через 1 клітинку стає пішаком і губить зброю'),
    (nm:'Мильні бульбашки'; cat:2; pat:PT_ADJ; eff:EF_FREEZE; rl:3; w:1; prm:1; ds:'заморожує всіх ворогів довкола на 1 хід'),
    (nm:'Динозаврик'; cat:3; pat:PT_KNIGHT; eff:EF_JUMP; rl:3; w:10; prm:0; ds:'стрибає конем і з''їдає ворога, стаючи на його місце'),
    (nm:'Іграшкова гармата'; cat:3; pat:PT_ORTHO; eff:EF_RECOIL; rl:3; w:10; prm:0; ds:'б''є по прямій, а віддача відкидає тебе на 1 клітинку назад'),
    (nm:'Водяна бомба'; cat:3; pat:PT_LINE3; eff:EF_SPLASH; rl:4; w:5; prm:0; ds:'ціль і всі вороги біля неї (до 3 клітинок)'),
    (nm:'Ведмідь-обіймашка'; cat:3; pat:PT_JUMP2; eff:EF_JUMP; rl:2; w:5; prm:0; ds:'перестрибує на 2 клітинки і з''їдає ворога'),
    (nm:'Ракета-іграшка'; cat:3; pat:PT_DIAG; eff:EF_SPLASH; rl:5; w:1; prm:0; ds:'по діагоналі, вибух зачіпає всіх сусідів цілі'),
    (nm:'Йо-йо'; cat:3; pat:PT_LINE3; eff:EF_RECOIL; rl:2; w:2; prm:0; ds:'б''є до 3 клітинок, а ти відлітаєш на 1 клітинку назад'),
    (nm:'Портал «Камінь-ножиці-папір»'; cat:4; pat:PT_LINE3; eff:EF_PORTAL; rl:2; w:10; prm:1; ds:'затягує ворога в гру «Камінь-ножиці-папір»'),
    (nm:'Портал «Вгадай число»'; cat:4; pat:PT_ORTHO; eff:EF_PORTAL; rl:2; w:5; prm:2; ds:'затягує ворога в гру «Вгадай число»'),
    (nm:'Портал «Швидка математика»'; cat:4; pat:PT_KNIGHT; eff:EF_PORTAL; rl:2; w:2; prm:3; ds:'затягує ворога в гру «Швидка математика»')
  );
  KND: array[0..7, 0..1] of integer = ((-2,-1),(-2,1),(-1,-2),(-1,2),(1,-2),(1,2),(2,-1),(2,1));
  KGD: array[0..7, 0..1] of integer = ((-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1));

type
  TCell = record
    m: byte; s: shortint; it, rl, fz: byte; moved: boolean;
  end;
  TState = record
    c: array[0..63] of TCell;
    turn: shortint;
    ep, half: integer;
  end;
  TMove = record
    f, t: smallint; kind, pr, it: byte;
  end;
  TMoveList = record
    n: integer;
    m: array[0..767] of TMove;
  end;
  TGroup = record
    aim, n: integer;
    h: array[0..23] of integer;
  end;
  TGroups = record
    n: integer;
    g: array[0..47] of TGroup;
  end;

var
  UseColor: boolean = true;
  Level: integer = 2;          { 1..4 }
  MyColor: char = 'w';         { w b r }
  MergeOn: boolean = true;
  TimeMin: integer = 0;        { 0 = без часу }
  { стан партії }
  G: TState;
  Hist: array of TState;
  Keys: array of string;
  Player: shortint;            { за кого грає людина (у грі з ботом) }
  TwoP: boolean;
  Clock: array[-1..1] of int64;
  GameOverMsg: string;
  { пошук }
  Deadline: QWord; StopSearch: boolean; Nodes: int64;

{ ===================== ДОПОМІЖНЕ ===================== }
function Inb(r, c: integer): boolean; inline;
begin Result := (r >= 0) and (r < 8) and (c >= 0) and (c < 8); end;

function SqName(sq: integer): string;
begin Result := Chr(Ord('a') + sq mod 8) + IntToStr(8 - sq div 8); end;

function ParseSq(const s: string): integer;
begin
  Result := -1;
  if Length(s) < 2 then Exit;
  if (s[1] in ['a'..'h']) and (s[2] in ['1'..'8']) then
    Result := (8 - (Ord(s[2]) - Ord('0'))) * 8 + (Ord(s[1]) - Ord('a'));
end;

function Sgn(x: integer): integer; inline;
begin if x > 0 then Result := 1 else if x < 0 then Result := -1 else Result := 0; end;

procedure ClearCell(var c: TCell); inline;
begin c.m := 0; c.s := 0; c.it := 0; c.rl := 0; c.fz := 0; c.moved := false; end;

function SideName(s: shortint): string;
begin if s = 1 then Result := 'білі' else Result := 'чорні'; end;

function PieceName(m: integer): string;
begin
  if m and MK <> 0 then begin if m = MK then Result := 'Король' else Result := 'Суперкороль'; Exit; end;
  if (m and MP <> 0) and (m <> MP) then begin Result := 'Пішак-мутант'; Exit; end;
  case m of
    MP: Result := 'Пішак'; MN: Result := 'Кінь'; MB: Result := 'Слон'; MR: Result := 'Тура';
    MQ: Result := 'Ферзь'; MW: Result := 'Охоронець';
    MN or MR: Result := 'Канцлер'; MN or MB: Result := 'Архієпископ'; MQ or MN: Result := 'Амазонка';
    MW or MN: Result := 'Кентавр'; MW or MB: Result := 'Кардинал'; MW or MR: Result := 'Маршал';
    MW or MQ: Result := 'Імператриця'; MW or MN or MB: Result := 'Грифон'; MW or MN or MR: Result := 'Дракон';
    MW or MQ or MN: Result := 'Всемогутній';
  else Result := 'Химера';
  end;
end;

function PieceLetters(m: integer): string;
begin
  Result := '';
  if m and MK <> 0 then Result := Result + 'K';
  if (m and MQ) = MQ then Result := Result + 'Q'
  else begin
    if m and MR <> 0 then Result := Result + 'R';
    if m and MB <> 0 then Result := Result + 'B';
  end;
  if m and MN <> 0 then Result := Result + 'N';
  if m and MW <> 0 then Result := Result + 'G';
  if m and MP <> 0 then Result := Result + 'P';
end;

function CanMerge(a, b: integer): boolean;
begin
  Result := not ((a and MK <> 0) and (b and MK <> 0)) and not (((a and MQ) = MQ) and ((b and MQ) = MQ));
end;

function ItemPct(id: integer): double;
var i, sum: integer;
begin
  sum := 0;
  for i := 1 to NI do if ITEMS[i].cat = ITEMS[id].cat then Inc(sum, ITEMS[i].w);
  Result := ITEMS[id].w * 100.0 / sum;
end;

function RarName(w: integer): string;
begin
  case w of
    1: Result := 'Легендарний'; 2: Result := 'Епічний'; 5: Result := 'Рідкісний';
  else Result := 'Звичайний';
  end;
end;

function PickItem(cat: integer): integer;
var i, sum, r: integer;
begin
  sum := 0;
  for i := 1 to NI do if ITEMS[i].cat = cat then Inc(sum, ITEMS[i].w);
  r := Random(sum);
  for i := 1 to NI do
    if ITEMS[i].cat = cat then begin
      if r < ITEMS[i].w then Exit(i);
      Dec(r, ITEMS[i].w);
    end;
  Result := 1;
end;

function FmtTime(ms: int64): string;
var t: int64;
begin
  if ms < 0 then ms := 0;
  if ms < 10000 then Exit(Format('%.1f с', [ms / 1000]));
  t := (ms + 999) div 1000;
  Result := Format('%d:%.2d', [t div 60, t mod 60]);
end;

function ReadCmd: string;
begin
  Write('> ');
  if EOF(Input) then begin WriteLn; WriteLn('До зустрічі! ♟'); Halt(0); end;
  ReadLn(Result);
  Result := LowerCase(Trim(Result));
end;

procedure Pause;
begin
  Write('(Enter — далі) ');
  if not EOF(Input) then ReadLn;
end;

{ ===================== ПОЗИЦІЯ ===================== }
procedure SetPiece(var st: TState; sq, m: integer; s: shortint);
begin
  ClearCell(st.c[sq]); st.c[sq].m := m; st.c[sq].s := s;
end;

procedure ResetBoard(var st: TState);
const back: array[0..7] of byte = (MR, MN, MB, MQ, MK, MB, MN, MR);
var i: integer;
begin
  for i := 0 to 63 do ClearCell(st.c[i]);
  for i := 0 to 7 do begin
    SetPiece(st, i, back[i], -1); SetPiece(st, 8 + i, MP, -1);
    SetPiece(st, 48 + i, MP, 1); SetPiece(st, 56 + i, back[i], 1);
  end;
  st.turn := 1; st.ep := -1; st.half := 0;
end;

function KingSq(const st: TState; s: shortint): integer;
var i: integer;
begin
  for i := 0 to 63 do if (st.c[i].s = s) and (st.c[i].m and MK <> 0) then Exit(i);
  Result := -1;
end;

{ чи б'є сторона by клітинку sq (звичайними ходами, без пострілів) }
function Attacked(const st: TState; sq: integer; by: shortint): boolean;
var r, c, i, rr, cc, t, d: integer;
const DG: array[0..3, 0..1] of integer = ((-1,-1),(-1,1),(1,-1),(1,1));
      OR4: array[0..3, 0..1] of integer = ((-1,0),(1,0),(0,-1),(0,1));
begin
  Result := true;
  r := sq div 8; c := sq mod 8;
  for i := 0 to 7 do begin
    rr := r + KND[i,0]; cc := c + KND[i,1];
    if Inb(rr, cc) then begin t := rr*8+cc;
      if (st.c[t].s = by) and (st.c[t].m and MN <> 0) and (st.c[t].fz = 0) then Exit; end;
    rr := r + KGD[i,0]; cc := c + KGD[i,1];
    if Inb(rr, cc) then begin t := rr*8+cc;
      if (st.c[t].s = by) and (st.c[t].m and (MW or MK) <> 0) and (st.c[t].fz = 0) then Exit; end;
  end;
  for d := 0 to 3 do begin
    rr := r + DG[d,0]; cc := c + DG[d,1];
    while Inb(rr, cc) do begin t := rr*8+cc;
      if st.c[t].m <> 0 then begin
        if (st.c[t].s = by) and (st.c[t].m and MB <> 0) and (st.c[t].fz = 0) then Exit;
        Break; end;
      rr := rr + DG[d,0]; cc := cc + DG[d,1];
    end;
    rr := r + OR4[d,0]; cc := c + OR4[d,1];
    while Inb(rr, cc) do begin t := rr*8+cc;
      if st.c[t].m <> 0 then begin
        if (st.c[t].s = by) and (st.c[t].m and MR <> 0) and (st.c[t].fz = 0) then Exit;
        Break; end;
      rr := rr + OR4[d,0]; cc := cc + OR4[d,1];
    end;
  end;
  { пішак сторони by б'є (row-by, c±1) зі своєї клітинки, тобто стоїть на (r+by, c±1) }
  for i := -1 to 1 do if i <> 0 then begin
    rr := r + by; cc := c + i;
    if Inb(rr, cc) then begin t := rr*8+cc;
      if (st.c[t].s = by) and (st.c[t].m and MP <> 0) and (st.c[t].fz = 0) then Exit; end;
  end;
  Result := false;
end;

function InCheck(const st: TState; s: shortint): boolean;
var ks: integer;
begin
  ks := KingSq(st, s);
  Result := (ks >= 0) and Attacked(st, ks, -s);
end;

procedure AddMove(var ml: TMoveList; f, t, kind, pr: integer);
begin
  if ml.n > High(ml.m) then Exit;
  ml.m[ml.n].f := f; ml.m[ml.n].t := t; ml.m[ml.n].kind := kind;
  ml.m[ml.n].pr := pr; ml.m[ml.n].it := 0; Inc(ml.n);
end;

{ звичайні ходи (без пострілів); castle — чи додавати рокіровку }
procedure GenPseudo(const st: TState; s: shortint; merge, castle: boolean; var ml: TMoveList);
var sq, m, r, c, i, rr, cc, t, d, fwd, lastRow, startRow: integer;
const DG: array[0..3, 0..1] of integer = ((-1,-1),(-1,1),(1,-1),(1,1));
      OR4: array[0..3, 0..1] of integer = ((-1,0),(1,0),(0,-1),(0,1));

  procedure Step(t: integer);
  begin
    if st.c[t].s = 0 then AddMove(ml, sq, t, MV_NORMAL, 0)
    else if st.c[t].s = -s then AddMove(ml, sq, t, MV_NORMAL, 0)
    else if merge and CanMerge(m, st.c[t].m) then AddMove(ml, sq, t, MV_MERGE, 0);
  end;

  procedure Slide(dr, dc: integer);
  var rr, cc: integer;
  begin
    rr := r + dr; cc := c + dc;
    while Inb(rr, cc) do begin
      if st.c[rr*8+cc].s <> 0 then begin Step(rr*8+cc); Exit; end;
      AddMove(ml, sq, rr*8+cc, MV_NORMAL, 0);
      rr := rr + dr; cc := cc + dc;
    end;
  end;

  procedure PawnTo(t: integer);
  begin
    if (m = MP) and (t div 8 = lastRow) then begin
      AddMove(ml, sq, t, MV_NORMAL, MQ); AddMove(ml, sq, t, MV_NORMAL, MR);
      AddMove(ml, sq, t, MV_NORMAL, MB); AddMove(ml, sq, t, MV_NORMAL, MN);
    end else AddMove(ml, sq, t, MV_NORMAL, 0);
  end;

begin
  ml.n := 0;
  fwd := -s;
  if s = 1 then begin lastRow := 0; startRow := 6; end else begin lastRow := 7; startRow := 1; end;
  for sq := 0 to 63 do begin
    if (st.c[sq].s <> s) or (st.c[sq].fz > 0) then Continue;
    m := st.c[sq].m; r := sq div 8; c := sq mod 8;
    if m and MN <> 0 then
      for i := 0 to 7 do begin rr := r + KND[i,0]; cc := c + KND[i,1]; if Inb(rr, cc) then Step(rr*8+cc); end;
    if m and (MW or MK) <> 0 then
      for i := 0 to 7 do begin rr := r + KGD[i,0]; cc := c + KGD[i,1]; if Inb(rr, cc) then Step(rr*8+cc); end;
    if m and MB <> 0 then for d := 0 to 3 do Slide(DG[d,0], DG[d,1]);
    if m and MR <> 0 then for d := 0 to 3 do Slide(OR4[d,0], OR4[d,1]);
    if m and MP <> 0 then begin
      rr := r + fwd;
      if Inb(rr, c) then begin
        t := rr*8+c;
        if st.c[t].s = 0 then begin
          PawnTo(t);
          if (m = MP) and (r = startRow) and (st.c[t + fwd*8].s = 0) then AddMove(ml, sq, t + fwd*8, MV_NORMAL, 0);
        end else if merge and (st.c[t].s = s) and CanMerge(m, st.c[t].m) then AddMove(ml, sq, t, MV_MERGE, 0);
        for i := -1 to 1 do if i <> 0 then
          if Inb(rr, c+i) then begin
            t := rr*8+c+i;
            if st.c[t].s = -s then PawnTo(t)
            else if (m = MP) and (t = st.ep) then AddMove(ml, sq, t, MV_EP, 0);
          end;
      end;
    end;
    { рокіровка }
    if castle and (m = MK) and not st.c[sq].moved and (c = 4) and not Attacked(st, sq, -s) then begin
      t := r*8;
      if (st.c[t+7].m = MR) and (st.c[t+7].s = s) and not st.c[t+7].moved and (st.c[t+7].fz = 0)
         and (st.c[t+5].m = 0) and (st.c[t+6].m = 0)
         and not Attacked(st, t+5, -s) and not Attacked(st, t+6, -s) then AddMove(ml, sq, t+6, MV_CASTLE, 0);
      if (st.c[t].m = MR) and (st.c[t].s = s) and not st.c[t].moved and (st.c[t].fz = 0)
         and (st.c[t+1].m = 0) and (st.c[t+2].m = 0) and (st.c[t+3].m = 0)
         and not Attacked(st, t+3, -s) and not Attacked(st, t+2, -s) then AddMove(ml, sq, t+2, MV_CASTLE, 0);
    end;
  end;
end;

{ ===================== ПОСТРІЛИ ===================== }
procedure ShotGroups(const st: TState; f: integer; allowK: boolean; var gs: TGroups);
var s: shortint; it, r, c, d, i, rr, cc, t, dd: integer;
    one: TGroup;

  function Hit(t: integer): boolean;
  begin
    Result := (st.c[t].s = -s) and (allowK or (st.c[t].m and MK = 0));
  end;
  procedure AddSingle(t: integer);
  begin
    if gs.n > High(gs.g) then Exit;
    gs.g[gs.n].aim := t; gs.g[gs.n].n := 1; gs.g[gs.n].h[0] := t; Inc(gs.n);
  end;
  procedure Push(var g: TGroup; t: integer);
  begin if g.n <= High(g.h) then begin g.h[g.n] := t; Inc(g.n); end; end;
  procedure AddGroup(const g: TGroup);
  begin
    if (g.n > 0) and (gs.n <= High(gs.g)) then begin gs.g[gs.n] := g; gs.g[gs.n].aim := g.h[0]; Inc(gs.n); end;
  end;
  procedure Ray(dr, dc, maxd: integer);
  var k2, rr, cc: integer;
  begin
    for k2 := 1 to maxd do begin
      rr := r + dr*k2; cc := c + dc*k2;
      if not Inb(rr, cc) then Exit;
      if st.c[rr*8+cc].m <> 0 then begin if Hit(rr*8+cc) then AddSingle(rr*8+cc); Exit; end;
    end;
  end;

begin
  gs.n := 0;
  s := st.c[f].s; it := st.c[f].it;
  if (it = 0) or (s = 0) then Exit;
  r := f div 8; c := f mod 8;
  case ITEMS[it].pat of
    PT_LINE3: for i := 0 to 7 do Ray(KGD[i,0], KGD[i,1], 3);
    PT_ORTHO: begin Ray(-1,0,8); Ray(1,0,8); Ray(0,-1,8); Ray(0,1,8); end;
    PT_DIAG: begin Ray(-1,-1,8); Ray(-1,1,8); Ray(1,-1,8); Ray(1,1,8); end;
    PT_KNIGHT: for i := 0 to 7 do begin rr := r + KND[i,0]; cc := c + KND[i,1];
                 if Inb(rr, cc) and Hit(rr*8+cc) then AddSingle(rr*8+cc); end;
    PT_JUMP2: for i := 0 to 7 do begin rr := r + 2*KGD[i,0]; cc := c + 2*KGD[i,1];
                 if Inb(rr, cc) and Hit(rr*8+cc) then AddSingle(rr*8+cc); end;
    PT_ADJ: begin one.n := 0;
              for i := 0 to 7 do begin rr := r + KGD[i,0]; cc := c + KGD[i,1];
                if Inb(rr, cc) and Hit(rr*8+cc) then Push(one, rr*8+cc); end;
              AddGroup(one); end;
    PT_CONE: begin one.n := 0;
              for dd := 1 to 2 do for i := -dd to dd do begin rr := r - s*dd; cc := c + i;
                if Inb(rr, cc) and Hit(rr*8+cc) then Push(one, rr*8+cc); end;
              AddGroup(one); end;
    PT_PIERCE: for i := 0 to 7 do begin one.n := 0;
              rr := r + KGD[i,0]; cc := c + KGD[i,1];
              while Inb(rr, cc) do begin if Hit(rr*8+cc) then Push(one, rr*8+cc);
                rr := rr + KGD[i,0]; cc := cc + KGD[i,1]; end;
              AddGroup(one); end;
    PT_BLAST: for rr := r-2 to r+2 do for cc := c-2 to c+2 do
              if Inb(rr, cc) and ((rr <> r) or (cc <> c)) and Hit(rr*8+cc) then begin
                one.n := 0; Push(one, rr*8+cc);
                for d := 0 to 3 do begin
                  case d of 0: t := -1; 1: t := 1; 2: t := -8; else t := 8; end;
                  if (d < 2) and not Inb(rr, cc + t) then Continue;
                  if (d >= 2) and not Inb(rr + t div 8, cc) then Continue;
                  if Hit(rr*8+cc+t) then Push(one, rr*8+cc+t);
                end;
                AddGroup(one);
              end;
  end;
end;

{ застосувати ефект (крім порталу). Повертає клітинку, де опинився стрілець }
function ApplyEffect(var st: TState; f: integer; const g: TGroup; allowK: boolean): integer;
var s: shortint; it, i, aim, dr, dc, ar, ac, t, rr, cc: integer; tmp: TCell;
begin
  s := st.c[f].s; it := st.c[f].it; Result := f; aim := g.aim;
  ar := aim div 8; ac := aim mod 8;
  dr := Sgn(ar - f div 8); dc := Sgn(ac - f mod 8);
  case ITEMS[it].eff of
    EF_KILL: for i := 0 to g.n - 1 do ClearCell(st.c[g.h[i]]);
    EF_FREEZE: for i := 0 to g.n - 1 do
                 if st.c[g.h[i]].fz < ITEMS[it].prm then st.c[g.h[i]].fz := ITEMS[it].prm;
    EF_PUSH: begin rr := ar + dr; cc := ac + dc;
               if Inb(rr, cc) and (st.c[rr*8+cc].m = 0) then begin
                 st.c[rr*8+cc] := st.c[aim]; st.c[rr*8+cc].moved := true; ClearCell(st.c[aim]); end; end;
    EF_PULL: begin rr := ar - dr; cc := ac - dc; t := rr*8+cc;
               if Inb(rr, cc) and (t <> f) and (st.c[t].m = 0) then begin
                 st.c[t] := st.c[aim]; st.c[t].moved := true; ClearCell(st.c[aim]); end; end;
    EF_SWAP: begin tmp := st.c[f]; st.c[f] := st.c[aim]; st.c[aim] := tmp;
               st.c[f].moved := true; st.c[aim].moved := true; Result := aim; end;
    EF_SHRINK: if st.c[aim].m and MK = 0 then begin st.c[aim].m := MP; st.c[aim].it := 0; st.c[aim].rl := 0; end;
    EF_JUMP: begin ClearCell(st.c[aim]); st.c[aim] := st.c[f]; st.c[aim].moved := true;
               ClearCell(st.c[f]); Result := aim; end;
    EF_RECOIL: begin for i := 0 to g.n - 1 do ClearCell(st.c[g.h[i]]);
               rr := f div 8 - dr; cc := f mod 8 - dc;
               if Inb(rr, cc) and (st.c[rr*8+cc].m = 0) then begin
                 st.c[rr*8+cc] := st.c[f]; st.c[rr*8+cc].moved := true; ClearCell(st.c[f]); Result := rr*8+cc; end; end;
    EF_SPLASH: begin ClearCell(st.c[aim]);
               for i := 0 to 7 do begin rr := ar + KGD[i,0]; cc := ac + KGD[i,1];
                 if Inb(rr, cc) and (st.c[rr*8+cc].s = -s) and (allowK or (st.c[rr*8+cc].m and MK = 0)) then
                   ClearCell(st.c[rr*8+cc]); end; end;
  end;
end;

procedure GenShots(const st: TState; s: shortint; withPortals: boolean; var ml: TMoveList);
var sq, i: integer; gs: TGroups;
begin
  for sq := 0 to 63 do
    if (st.c[sq].s = s) and (st.c[sq].it > 0) and (st.c[sq].rl = 0) and (st.c[sq].fz = 0) then begin
      if (ITEMS[st.c[sq].it].eff = EF_PORTAL) and not withPortals then Continue;
      ShotGroups(st, sq, false, gs);
      for i := 0 to gs.n - 1 do AddMove(ml, sq, gs.g[i].aim, MV_SHOT, 0);
    end;
end;

function FindGroup(const st: TState; f, aim: integer; allowK: boolean; var g: TGroup): boolean;
var gs: TGroups; i, j: integer;
begin
  ShotGroups(st, f, allowK, gs);
  for i := 0 to gs.n - 1 do if gs.g[i].aim = aim then begin g := gs.g[i]; Exit(true); end;
  for i := 0 to gs.n - 1 do for j := 0 to gs.g[i].n - 1 do
    if gs.g[i].h[j] = aim then begin g := gs.g[i]; Exit(true); end;
  Result := false;
end;

{ ===================== ХІД ===================== }
{ для порталу: m.pr = 1 ціль зникає, 2 — зникає стрілець, 0 — нічого }
procedure MakeMove(var st: TState; const mv: TMove);
var s: shortint; i, f, t, rk, fin: integer; pc: TCell; g: TGroup; isCap, isPawn: boolean;
begin
  s := st.turn; f := mv.f; t := mv.t;
  for i := 0 to 63 do if st.c[i].s = s then begin
    if st.c[i].rl > 0 then Dec(st.c[i].rl);
    if st.c[i].fz > 0 then Dec(st.c[i].fz);
  end;
  isCap := false; isPawn := false;
  case mv.kind of
    MV_SHOT: begin
      fin := f;
      if ITEMS[st.c[f].it].eff = EF_PORTAL then begin
        if mv.pr = 1 then ClearCell(st.c[t])
        else if (mv.pr = 2) and (st.c[f].m and MK = 0) then begin ClearCell(st.c[f]); fin := -1; end;
      end else if FindGroup(st, f, t, false, g) then fin := ApplyEffect(st, f, g, false);
      if (fin >= 0) and (st.c[fin].s = s) then st.c[fin].rl := ITEMS[st.c[fin].it].rl;
      isCap := true;
      st.ep := -1;
    end;
    MV_MERGE: begin
      st.c[t].m := st.c[t].m or st.c[f].m;
      st.c[t].it := mv.it; st.c[t].rl := 0; st.c[t].fz := 0; st.c[t].moved := true;
      ClearCell(st.c[f]); st.ep := -1;
    end;
  else
    begin
      pc := st.c[f];
      isPawn := pc.m and MP <> 0;
      isCap := st.c[t].m <> 0;
      if mv.kind = MV_EP then begin ClearCell(st.c[(f div 8)*8 + t mod 8]); isCap := true; end;
      if mv.kind = MV_CASTLE then begin
        rk := (t div 8)*8;
        if t mod 8 = 6 then begin st.c[rk+5] := st.c[rk+7]; st.c[rk+5].moved := true; ClearCell(st.c[rk+7]); end
        else begin st.c[rk+3] := st.c[rk]; st.c[rk+3].moved := true; ClearCell(st.c[rk]); end;
      end;
      st.c[t] := pc; st.c[t].moved := true; ClearCell(st.c[f]);
      if mv.pr <> 0 then st.c[t].m := mv.pr;
      if (pc.m = MP) and (Abs(t - f) = 16) then st.ep := (t + f) div 2 else st.ep := -1;
    end;
  end;
  if isCap or isPawn then st.half := 0 else Inc(st.half);
  st.turn := -s;
end;

function Legal(const st: TState; const mv: TMove): boolean;
var t: TState; m2: TMove;
begin
  t := st; m2 := mv;
  if (mv.kind = MV_SHOT) and (ITEMS[st.c[mv.f].it].eff = EF_PORTAL) then begin
    m2.pr := 2; MakeMove(t, m2);            { найгірший випадок: стрілець зникає }
  end else MakeMove(t, m2);
  Result := not InCheck(t, st.turn);
end;

procedure GenLegal(const st: TState; merge, portals: boolean; var ml: TMoveList);
var all: TMoveList; i: integer;
begin
  GenPseudo(st, st.turn, merge, true, all);
  GenShots(st, st.turn, portals, all);
  ml.n := 0;
  for i := 0 to all.n - 1 do
    if Legal(st, all.m[i]) then begin ml.m[ml.n] := all.m[i]; Inc(ml.n); end;
end;

function PosKey(const st: TState): string;
var i: integer;
begin
  SetLength(Result, 64*2 + 1);
  for i := 0 to 63 do begin Result[i*2+1] := Chr(st.c[i].m + 1); Result[i*2+2] := Chr(st.c[i].s + 2 + st.c[i].it*4); end;
  Result[129] := Chr(st.turn + 2);
end;

{ ===================== ОЦІНКА І ПОШУК ===================== }
function PieceVal(m: integer): integer;
begin
  Result := 0;
  if m and MP <> 0 then Inc(Result, 100);
  if m and MN <> 0 then Inc(Result, 300);
  if m and MB <> 0 then Inc(Result, 320);
  if m and MR <> 0 then Inc(Result, 500);
  if m and MW <> 0 then Inc(Result, 250);
  if (m and MQ) = MQ then Inc(Result, 80);
  if m and MK <> 0 then Result := Result div 2;
end;

function Evaluate(const st: TState): integer;
var i, v, r, c: integer;
begin
  Result := 0;
  for i := 0 to 63 do if st.c[i].m <> 0 then begin
    v := PieceVal(st.c[i].m);
    r := i div 8; c := i mod 8;
    if st.c[i].it > 0 then Inc(v, 60 - 5*st.c[i].rl);
    if st.c[i].fz > 0 then Dec(v, 25);
    if st.c[i].m = MP then begin
      if st.c[i].s = 1 then Inc(v, (6 - r)*6) else Inc(v, (r - 1)*6);
    end;
    if (st.c[i].m and (MN or MB) <> 0) and (r in [2..5]) and (c in [2..5]) then Inc(v, 12);
    Result := Result + v * st.c[i].s;
  end;
end;

procedure TickSearch; inline;
begin
  Inc(Nodes);
  if (Nodes and 1023 = 0) and (GetTickCount64 > Deadline) then StopSearch := true;
end;

function MoveScore(const st: TState; const mv: TMove): integer;
begin
  Result := 0;
  if mv.kind = MV_SHOT then Result := 500 + PieceVal(st.c[mv.t].m)
  else if st.c[mv.t].s = -st.turn then Result := 1000 + PieceVal(st.c[mv.t].m)*10 - PieceVal(st.c[mv.f].m)
  else if mv.pr <> 0 then Result := 900;
end;

procedure OrderMoves(const st: TState; var ml: TMoveList);
var i, j: integer; sc: array[0..767] of integer; tm: TMove; ts: integer;
begin
  for i := 0 to ml.n - 1 do sc[i] := MoveScore(st, ml.m[i]);
  for i := 1 to ml.n - 1 do begin
    tm := ml.m[i]; ts := sc[i]; j := i - 1;
    while (j >= 0) and (sc[j] < ts) do begin ml.m[j+1] := ml.m[j]; sc[j+1] := sc[j]; Dec(j); end;
    ml.m[j+1] := tm; sc[j+1] := ts;
  end;
end;

function Quiesce(const st: TState; alpha, beta, depth: integer): integer;
var ml: TMoveList; i, sc, stand: integer; t: TState;
begin
  TickSearch;
  stand := Evaluate(st) * st.turn;
  if stand >= beta then Exit(beta);
  if stand > alpha then alpha := stand;
  if (depth <= 0) or StopSearch then Exit(alpha);
  GenPseudo(st, st.turn, false, false, ml);
  OrderMoves(st, ml);
  for i := 0 to ml.n - 1 do begin
    if st.c[ml.m[i].t].s <> -st.turn then Continue;
    t := st; MakeMove(t, ml.m[i]);
    if InCheck(t, st.turn) then Continue;
    sc := -Quiesce(t, -beta, -alpha, depth - 1);
    if sc >= beta then Exit(beta);
    if sc > alpha then alpha := sc;
  end;
  Result := alpha;
end;

function Negamax(const st: TState; depth, alpha, beta, ply: integer): integer;
var ml: TMoveList; i, sc, legalN: integer; t: TState;
begin
  TickSearch;
  if StopSearch then Exit(0);
  if st.half >= 100 then Exit(0);
  if depth <= 0 then Exit(Quiesce(st, alpha, beta, 4));
  GenPseudo(st, st.turn, MergeOn, true, ml);
  GenShots(st, st.turn, false, ml);
  OrderMoves(st, ml);
  legalN := 0;
  for i := 0 to ml.n - 1 do begin
    t := st; MakeMove(t, ml.m[i]);
    if InCheck(t, st.turn) then Continue;
    Inc(legalN);
    sc := -Negamax(t, depth - 1, -beta, -alpha, ply + 1);
    if StopSearch then Exit(0);
    if sc >= beta then Exit(beta);
    if sc > alpha then alpha := sc;
  end;
  if legalN = 0 then begin
    if InCheck(st, st.turn) then Exit(-MATE + ply) else Exit(0);
  end;
  Result := alpha;
end;

function FindBest(const st: TState; lvl: integer; var best: TMove): boolean;
const DEP: array[1..4] of integer = (1, 2, 4, 6);
      TMS: array[1..4] of integer = (400, 900, 2000, 4000);
      NOISE: array[1..4] of integer = (150, 30, 0, 0);
var ml: TMoveList; d, i, sc, bestSc, alpha: integer; t: TState; cur: TMove; got: boolean;
begin
  GenLegal(st, MergeOn, false, ml);
  Result := ml.n > 0;
  if not Result then Exit;
  best := ml.m[0];
  if (lvl = 1) and (Random(100) < 15) then begin best := ml.m[Random(ml.n)]; Exit; end;
  OrderMoves(st, ml);
  Deadline := GetTickCount64 + TMS[lvl]; StopSearch := false; Nodes := 0;
  for d := 1 to DEP[lvl] do begin
    alpha := -INF; bestSc := -INF; got := false;
    for i := 0 to ml.n - 1 do begin
      t := st; MakeMove(t, ml.m[i]);
      sc := -Negamax(t, d - 1, -INF, -alpha + NOISE[lvl], 1);
      if StopSearch then Break;
      if NOISE[lvl] > 0 then sc := sc + Random(2*NOISE[lvl] + 1) - NOISE[lvl];
      if sc > bestSc then begin bestSc := sc; cur := ml.m[i]; got := true; end;
      if sc > alpha then alpha := sc;
    end;
    if StopSearch then begin if got and (d = 1) then best := cur; Break; end;
    if got then best := cur;
    if bestSc > MATE - 100 then Break;
  end;
end;

{ ===================== ВИВІД ДОШКИ ===================== }
procedure PrintBoard(const st: TState; flip: boolean; const marks: array of integer);
var i, j, r, c, sq, k: integer; cell, txt, mk: string; lightSq: boolean;
begin
  WriteLn;
  for i := 0 to 7 do begin
    if flip then r := 7 - i else r := i;
    Write(' ', 8 - r, ' ');
    for j := 0 to 7 do begin
      if flip then c := 7 - j else c := j;
      sq := r*8 + c;
      lightSq := (r + c) mod 2 = 0;
      mk := ' ';
      for k := 0 to High(marks) do if marks[k] = sq then mk := '•';
      if st.c[sq].m <> 0 then begin
        txt := PieceLetters(st.c[sq].m);
        if st.c[sq].s = -1 then txt := LowerCase(txt);
        if st.c[sq].fz > 0 then txt := txt + '~'
        else if st.c[sq].it > 0 then begin
          if st.c[sq].rl > 0 then txt := txt + IntToStr(st.c[sq].rl) else txt := txt + '*';
        end;
        if mk = '•' then txt := '×' + txt;
      end else if mk = '•' then txt := '•'
      else txt := '';
      cell := txt;
      { ширина клітинки — 6 видимих символів }
      k := Length(UTF8Decode(cell));
      while k < 5 do begin if k mod 2 = 0 then cell := ' ' + cell else cell := cell + ' '; Inc(k); end;
      cell := cell + ' ';
      if UseColor then begin
        if lightSq then Write(#27'[48;5;180m') else Write(#27'[48;5;137m');
        if st.c[sq].s = 1 then Write(#27'[1;97m') else if st.c[sq].s = -1 then Write(#27'[1;30m') else Write(#27'[1;34m');
        Write(cell, #27'[0m');
      end else begin
        if (txt = '') and not lightSq then cell := '  ..  ';
        Write('|', cell);
      end;
    end;
    if not UseColor then Write('|');
    WriteLn;
  end;
  Write('   ');
  for j := 0 to 7 do begin
    if flip then c := 7 - j else c := j;
    if UseColor then Write('  ', Chr(Ord('a') + c), '   ') else Write('   ', Chr(Ord('a') + c), '   ');
  end;
  WriteLn;
  WriteLn('   Великі літери — білі, малі — чорні. G — охоронець. * — зброя готова, цифра — перезарядка, ~ — заморожена.');
end;

procedure PrintBoard0(const st: TState; flip: boolean);
var none: array of integer;
begin
  SetLength(none, 0);
  PrintBoard(st, flip, none);
end;

function MoveText(const st: TState; const mv: TMove): string;
begin
  case mv.kind of
    MV_SHOT: Result := Format('%s %s стріляє (%s) у %s', [PieceName(st.c[mv.f].m), SqName(mv.f), ITEMS[st.c[mv.f].it].nm, SqName(mv.t)]);
    MV_MERGE: Result := Format('%s %s зливається з фігурою на %s', [PieceName(st.c[mv.f].m), SqName(mv.f), SqName(mv.t)]);
    MV_CASTLE: if mv.t mod 8 = 6 then Result := 'Рокіровка O-O' else Result := 'Рокіровка O-O-O';
  else
    begin
      Result := Format('%s %s-%s', [PieceName(st.c[mv.f].m), SqName(mv.f), SqName(mv.t)]);
      if (st.c[mv.t].m <> 0) or (mv.kind = MV_EP) then Result := Result + ' (взяття)';
      if mv.pr <> 0 then Result := Result + ' → ' + PieceName(mv.pr);
    end;
  end;
end;

{ ===================== МІНІ-ІГРИ ПОРТАЛІВ ===================== }
{ результат з погляду людини: 1 перемога, -1 поразка, 0 нічия }
function GameRPS: integer;
const NM: array[0..2] of string = ('камінь', 'ножиці', 'папір');
var me, bot, wins, loses, round: integer; s: string;
begin
  WriteLn('✊✌✋ КАМІНЬ-НОЖИЦІ-ПАПІР — до двох перемог!');
  wins := 0; loses := 0; round := 0;
  while (wins < 2) and (loses < 2) and (round < 7) do begin
    Inc(round);
    WriteLn(Format('Раунд %d. Рахунок %d:%d. Обери: 1 — камінь, 2 — ножиці, 3 — папір', [round, wins, loses]));
    s := ReadCmd;
    me := StrToIntDef(s, 0) - 1;
    if (me < 0) or (me > 2) then begin WriteLn('Не зрозумів 🤔 Ще раз!'); Dec(round); Continue; end;
    bot := Random(3);
    Write('Ти: ', NM[me], ', суперник: ', NM[bot], ' — ');
    if me = bot then WriteLn('нічия раунду!')
    else if (me + 1) mod 3 = bot then begin WriteLn('раунд твій! 🎉'); Inc(wins); end
    else begin WriteLn('раунд суперника 😬'); Inc(loses); end;
  end;
  if wins > loses then Result := 1 else if loses > wins then Result := -1 else Result := 0;
end;

function GameGuess: integer;
var x, g, tries: integer;
begin
  WriteLn('🔢 ВГАДАЙ ЧИСЛО від 1 до 50. У тебе 6 спроб!');
  x := Random(50) + 1;
  for tries := 1 to 6 do begin
    Write(Format('Спроба %d з 6. ', [tries]));
    g := StrToIntDef(ReadCmd, -1);
    if g = x then begin WriteLn('🎯 Влучно! Це ', x, '!'); Exit(1); end;
    if g < x then WriteLn('Більше ⬆') else WriteLn('Менше ⬇');
  end;
  WriteLn('Не вгадав — це було ', x, '.');
  Result := -1;
end;

function GameMath: integer;
var i, a, b, op, ans, ok: integer; t0: QWord; secs: double;
begin
  WriteLn('➕ ШВИДКА МАТЕМАТИКА: 5 прикладів за 30 секунд. Треба 4 правильні!');
  ok := 0; t0 := GetTickCount64;
  for i := 1 to 5 do begin
    op := Random(3); a := Random(12) + 2; b := Random(12) + 2;
    case op of
      0: begin Write(a, ' + ', b, ' = '); ans := a + b; end;
      1: begin if b > a then begin ans := a; a := b; b := ans; end; Write(a, ' - ', b, ' = '); ans := a - b; end;
    else begin a := Random(8) + 2; b := Random(8) + 2; Write(a, ' × ', b, ' = '); ans := a * b; end;
    end;
    if StrToIntDef(ReadCmd, -9999) = ans then begin Inc(ok); WriteLn('✔') end else WriteLn('✘ (', ans, ')');
  end;
  secs := (GetTickCount64 - t0) / 1000;
  WriteLn(Format('Правильно: %d з 5 за %.1f с.', [ok, secs]));
  if secs > 30 then begin WriteLn('⏱ Не встиг за 30 секунд!'); Exit(-1); end;
  if ok >= 4 then Result := 1 else if ok = 3 then Result := 0 else Result := -1;
end;

function PlayPortal(game: integer): integer;
begin
  WriteLn;
  WriteLn('🌀🌀🌀 ПОРТАЛ ВІДКРИТО! Ти в іншому всесвіті… 🌀🌀🌀');
  case game of
    1: Result := GameRPS;
    2: Result := GameGuess;
  else Result := GameMath;
  end;
  case Result of
    1: WriteLn('🏆 Перемога в порталі!');
    -1: WriteLn('💀 Поразка в порталі…');
  else WriteLn('🤝 Нічия в порталі.');
  end;
end;

{ ===================== ВИБІР ПРЕДМЕТА ПРИ ЗЛИТТІ ===================== }
procedure ShowCatChances(cat: integer);
var ids: array of integer; i, j, t: integer;
begin
  SetLength(ids, 0);
  for i := 1 to NI do if ITEMS[i].cat = cat then begin SetLength(ids, Length(ids) + 1); ids[High(ids)] := i; end;
  for i := 1 to High(ids) do begin t := ids[i]; j := i - 1;
    while (j >= 0) and (ItemPct(ids[j]) > ItemPct(t)) do begin ids[j+1] := ids[j]; Dec(j); end; ids[j+1] := t; end;
  for i := 0 to High(ids) do
    WriteLn(Format('      %5.1f%%  %-30s %s', [ItemPct(ids[i]), ITEMS[ids[i]].nm, RarName(ITEMS[ids[i]].w)]));
end;

{ повертає номер предмета, 0 = скасувати злиття }
function AskMergeItem: integer;
var s: string; cat, id, prev: integer; swapped: boolean;
begin
  WriteLn;
  WriteLn('🔗 ЗЛИТИ ФІГУРИ? Обери, що отримає нова фігура (предмет випаде випадково):');
  for cat := 1 to 4 do begin WriteLn('  ', cat, ' — ', CATNAME[cat], ':'); ShowCatChances(cat); end;
  WriteLn('  0 — ↩ ой, не зливати!');
  repeat
    s := ReadCmd; cat := StrToIntDef(s, -1);
  until (cat >= 0) and (cat <= 4);
  if cat = 0 then Exit(0);
  swapped := false; prev := 0;
  repeat
    repeat id := PickItem(cat); until (id <> prev) or (prev = 0);
    WriteLn(Format('🎁 Випало: %s (%s, шанс %.1f%%) — %s. Перезарядка: %d.',
      [ITEMS[id].nm, RarName(ITEMS[id].w), ItemPct(id), ITEMS[id].ds, ITEMS[id].rl]));
    if swapped then begin WriteLn('(обмін уже використано)'); Exit(id); end;
    WriteLn('Enter — забрати, о — обміняти (лише один раз), 0 — скасувати злиття');
    s := ReadCmd;
    if s = '0' then Exit(0);
    if (s = 'о') or (s = 'o') then begin swapped := true; prev := id; Continue; end;
    Exit(id);
  until false;
end;

function AskPromo: integer;
var s: string;
begin
  WriteLn('♟ Перетворити пішака на: 1 — ферзь, 2 — тура, 3 — слон, 4 — кінь, 0 — ↩ ой, не ходити!');
  repeat s := ReadCmd until (s >= '0') and (s <= '4') and (Length(s) = 1);
  case s[1] of '1': Result := MQ; '2': Result := MR; '3': Result := MB; '4': Result := MN; else Result := 0; end;
end;

{ ===================== ПАРТІЯ ===================== }
procedure PushHistory;
begin
  SetLength(Hist, Length(Hist) + 1); Hist[High(Hist)] := G;
  SetLength(Keys, Length(Keys) + 1); Keys[High(Keys)] := PosKey(G);
end;

function OnlyKing(const st: TState; s: shortint): boolean;
var i: integer;
begin
  for i := 0 to 63 do if (st.c[i].s = s) and (st.c[i].m <> MK) then Exit(false);
  Result := true;
end;

function CheckEnd: boolean;
var ml: TMoveList; i, rep: integer; key: string;
begin
  Result := true;
  GenLegal(G, MergeOn, true, ml);
  if ml.n = 0 then begin
    if InCheck(G, G.turn) then GameOverMsg := Format('🏆 МАТ! Перемогли %s.', [SideName(-G.turn)])
    else GameOverMsg := '🤝 Пат — нічия.';
    Exit;
  end;
  if KingSq(G, G.turn) < 0 then begin GameOverMsg := Format('🏆 Короля немає! Перемогли %s.', [SideName(-G.turn)]); Exit; end;
  key := PosKey(G); rep := 0;
  for i := 0 to High(Keys) do if Keys[i] = key then Inc(rep);
  if rep >= 3 then begin GameOverMsg := '🤝 Нічия: позиція повторилась тричі.'; Exit; end;
  if G.half >= 100 then begin GameOverMsg := '🤝 Нічия за правилом 50 ходів.'; Exit; end;
  if OnlyKing(G, 1) and OnlyKing(G, -1) then begin GameOverMsg := '🤝 Нічия: матувати нічим.'; Exit; end;
  Result := false;
end;

procedure ShowHelpGame;
begin
  WriteLn('Команди:');
  WriteLn('  e2e4 (або e2 e4)  — хід. Постав фігуру на свою іншу — вони зіллються 🔗');
  WriteLn('  с e2 e7 (або s e2 e7) — постріл фігурою з e2 у клітинку e7');
  WriteLn('  ціль e2 (або t e2) — показати, куди може стріляти фігура з e2');
  WriteLn('  ходи e2 (або m e2) — показати ходи фігури з e2');
  WriteLn('  інфо e2 (або i e2) — що це за фігура та її предмет');
  WriteLn('  в — повернути хід,  п — підказка,  з — здатися,  меню — вийти в меню');
end;

function TimeStr: string;
begin
  if TimeMin = 0 then Exit('');
  Result := Format('⏱ Білі %s | Чорні %s', [FmtTime(Clock[1]), FmtTime(Clock[-1])]);
end;

{ виконати постріл з урахуванням порталу (людина чи бот) }
procedure DoShot(mv: TMove; humanShooter: boolean);
var res, game: integer;
begin
  if ITEMS[G.c[mv.f].it].eff = EF_PORTAL then begin
    game := ITEMS[G.c[mv.f].it].prm;
    if humanShooter then begin
      WriteLn('Твоя фігура затягує ворога в портал! Виграєш — ворог зникне, програєш — зникне твоя фігура.');
      res := PlayPortal(game);
      case res of 1: mv.pr := 1; -1: mv.pr := 2; else mv.pr := 0; end;
    end else begin
      WriteLn('🌀 Бот затягнув твою фігуру на ', SqName(mv.t), ' у портал! Грай за неї: виграєш — зникне його фігура!');
      res := PlayPortal(game);
      case res of 1: mv.pr := 2; -1: mv.pr := 1; else mv.pr := 0; end;
    end;
    if (mv.pr = 2) and (G.c[mv.f].m and MK <> 0) then WriteLn('(Король-стрілець з порталу не зникає — нічия в бою.)');
  end;
  MakeMove(G, mv);
end;

procedure ShowTargets(sq: integer);
var gs: TGroups; marks: array of integer; i, j: integer;
begin
  if (sq < 0) or (G.c[sq].it = 0) then begin WriteLn('Ця фігура не озброєна. Злий дві фігури 🔗, щоб отримати предмет!'); Exit; end;
  ShotGroups(G, sq, false, gs);
  SetLength(marks, 0);
  for i := 0 to gs.n - 1 do for j := 0 to gs.g[i].n - 1 do begin
    SetLength(marks, Length(marks) + 1); marks[High(marks)] := gs.g[i].h[j]; end;
  PrintBoard(G, (not TwoP) and (Player = -1), marks);
  WriteLn(ITEMS[G.c[sq].it].nm, ': ', ITEMS[G.c[sq].it].ds, '. Цілей: ', Length(marks));
  if G.c[sq].rl > 0 then WriteLn('🔄 Перезарядка: ще ', G.c[sq].rl, ' хід(и).');
end;

procedure ShowMovesOf(sq: integer);
var ml: TMoveList; marks: array of integer; i: integer;
begin
  GenLegal(G, MergeOn, false, ml);
  SetLength(marks, 0);
  for i := 0 to ml.n - 1 do if (ml.m[i].f = sq) and (ml.m[i].kind <> MV_SHOT) then begin
    SetLength(marks, Length(marks) + 1); marks[High(marks)] := ml.m[i].t; end;
  PrintBoard(G, (not TwoP) and (Player = -1), marks);
  WriteLn('Ходів: ', Length(marks), '. Позначені • (з × — взяття або злиття).');
end;

procedure HumanTurn(var quit: boolean);
var grp: TGroup; s, a, b: string; ml: TMoveList; i, f, t, pr, it: integer; mv: TMove; t0: QWord; found: boolean; sp: integer;
begin
  t0 := GetTickCount64;
  s := ReadCmd;
  if TimeMin > 0 then Clock[G.turn] := Clock[G.turn] - int64(GetTickCount64 - t0);
  if (TimeMin > 0) and (Clock[G.turn] <= 0) then Exit;
  if s = '' then Exit;
  if (s = 'меню') or (s = 'menu') or (s = 'вихід') then begin quit := true; Exit; end;
  if (s = '?') or (s = 'допомога') or (s = 'help') then begin ShowHelpGame; Exit; end;
  if (s = 'в') or (s = 'u') then begin
    if Length(Hist) = 0 then begin WriteLn('Немає що повертати.'); Exit; end;
    repeat
      G := Hist[High(Hist)]; SetLength(Hist, Length(Hist) - 1); SetLength(Keys, Length(Keys) - 1);
    until TwoP or (G.turn = Player) or (Length(Hist) = 0);
    WriteLn('↶ Хід повернуто.'); Exit;
  end;
  if (s = 'п') or (s = 'h') then begin
    WriteLn('💡 Думаю…');
    if FindBest(G, 3, mv) then WriteLn('Підказка: ', MoveText(G, mv));
    Exit;
  end;
  if (s = 'з') or (s = 'resign') then begin GameOverMsg := Format('🏳 %s здалися. Перемогли %s.', [SideName(G.turn), SideName(-G.turn)]); Exit; end;
  sp := Pos(' ', s);
  if sp > 0 then begin a := Copy(s, 1, sp - 1); b := Trim(Copy(s, sp + 1, 99)); end else begin a := s; b := ''; end;
  if (a = 'ціль') or (a = 't') then begin ShowTargets(ParseSq(b)); Exit; end;
  if (a = 'ходи') or (a = 'm') then begin ShowMovesOf(ParseSq(b)); Exit; end;
  if (a = 'інфо') or (a = 'i') then begin
    f := ParseSq(b);
    if (f < 0) or (G.c[f].m = 0) then WriteLn('Там порожньо.') else begin
      Write(PieceName(G.c[f].m), ' (', SideName(G.c[f].s), ')');
      if G.c[f].it > 0 then Write(' з предметом «', ITEMS[G.c[f].it].nm, '»: ', ITEMS[G.c[f].it].ds);
      if G.c[f].fz > 0 then Write(' 🧊 заморожена');
      WriteLn;
    end;
    Exit;
  end;
  GenLegal(G, MergeOn, true, ml);
  { постріл }
  if (a = 'с') or (a = 's') or (a = 'стріл') then begin
    b := StringReplace(StringReplace(b, ' ', '', [rfReplaceAll]), '-', '', [rfReplaceAll]);
    f := ParseSq(Copy(b, 1, 2)); t := ParseSq(Copy(b, 3, 2));
    if (f < 0) or (t < 0) then begin WriteLn('Формат: с e2 e7'); Exit; end;
    if G.c[f].s <> G.turn then begin WriteLn('Це не твоя фігура.'); Exit; end;
    if G.c[f].it = 0 then begin WriteLn('Ця фігура не озброєна.'); Exit; end;
    if G.c[f].fz > 0 then begin WriteLn('🧊 Фігура заморожена.'); Exit; end;
    if G.c[f].rl > 0 then begin WriteLn('🔄 Перезарядка: ще ', G.c[f].rl, ' хід(и).'); Exit; end;
    found := false;
    { ціль може бути будь-якою клітинкою, яку зачіпає постріл: знайдемо її групу }
    if FindGroup(G, f, t, false, grp) then
      for i := 0 to ml.n - 1 do
        if (ml.m[i].kind = MV_SHOT) and (ml.m[i].f = f) and (ml.m[i].t = grp.aim) then begin
          mv := ml.m[i]; found := true; Break; end;
    if not found then begin WriteLn('Сюди ця зброя не дістає (або постріл відкриває твого короля). Подивись: ціль ', SqName(f)); Exit; end;
    PushHistory;
    WriteLn('🎯 ', MoveText(G, mv));
    DoShot(mv, true);
    Exit;
  end;
  { звичайний хід }
  s := StringReplace(StringReplace(s, ' ', '', [rfReplaceAll]), '-', '', [rfReplaceAll]);
  f := ParseSq(Copy(s, 1, 2)); t := ParseSq(Copy(s, 3, 2));
  if (f < 0) or (t < 0) then begin WriteLn('Не зрозумів 🤔 Напиши хід як e2e4 або ? для допомоги.'); Exit; end;
  found := false;
  for i := 0 to ml.n - 1 do if (ml.m[i].f = f) and (ml.m[i].t = t) and (ml.m[i].kind <> MV_SHOT) then begin
    mv := ml.m[i]; found := true; Break; end;
  if not found then begin
    if (G.c[f].s = G.turn) and (G.c[t].s = G.turn) then begin
      if not MergeOn then WriteLn('Злиття вимкнене в налаштуваннях.')
      else if ((G.c[f].m and MQ) = MQ) and ((G.c[t].m and MQ) = MQ) then WriteLn('🚫 Ферзь із ферзем не зливаються — це було б занадто сильно!')
      else WriteLn('🔗 Злитися можна, лише якщо фігура може сходити на клітинку іншої і король не потрапить під шах.');
    end else if (G.c[f].s = G.turn) and (G.c[f].fz > 0) then WriteLn('🧊 Ця фігура заморожена.')
    else WriteLn('Так ходити не можна.');
    Exit;
  end;
  if mv.pr <> 0 then begin
    pr := AskPromo;
    if pr = 0 then begin WriteLn('↩ Хід скасовано — пішак стоїть, де стояв.'); Exit; end;
    mv.pr := pr;
  end;
  if mv.kind = MV_MERGE then begin
    it := AskMergeItem;
    if it = 0 then begin WriteLn('↩ Злиття скасовано — фігури залишились на своїх місцях.'); Exit; end;
    mv.it := it;
  end;
  PushHistory;
  WriteLn('➜ ', MoveText(G, mv));
  MakeMove(G, mv);
  if mv.kind = MV_MERGE then
    WriteLn(Format('🔗 Нова фігура: %s з предметом «%s»! Стріляй командою: с %s <клітинка>', [PieceName(G.c[t].m), ITEMS[mv.it].nm, SqName(t)]));
end;

procedure BotTurn;
var mv: TMove; ml: TMoveList; i: integer; t0: QWord; portals: array of TMove;
begin
  WriteLn('🤖 Бот думає…');
  t0 := GetTickCount64;
  { іноді бот користується порталом }
  SetLength(portals, 0);
  GenLegal(G, false, true, ml);
  for i := 0 to ml.n - 1 do
    if (ml.m[i].kind = MV_SHOT) and (ITEMS[G.c[ml.m[i].f].it].eff = EF_PORTAL) then begin
      SetLength(portals, Length(portals) + 1); portals[High(portals)] := ml.m[i]; end;
  if (Length(portals) > 0) and (Player <> 0) and (Random(100) < 20) then begin
    mv := portals[Random(Length(portals))];
    if TimeMin > 0 then Clock[G.turn] := Clock[G.turn] - int64(GetTickCount64 - t0);
    PushHistory; WriteLn('🤖 ', MoveText(G, mv)); DoShot(mv, false);
  end else begin
    if not FindBest(G, Level, mv) then Exit;
    if mv.kind = MV_MERGE then mv.it := PickItem(Random(4) + 1);
    if TimeMin > 0 then Clock[G.turn] := Clock[G.turn] - int64(GetTickCount64 - t0);
    PushHistory;
    WriteLn('🤖 ', MoveText(G, mv));
    if mv.kind = MV_SHOT then DoShot(mv, false) else MakeMove(G, mv);
    if mv.kind = MV_MERGE then WriteLn('🤖 Бот злив фігури і отримав «', ITEMS[mv.it].nm, '»! Беру! 🔗');
  end;
end;

procedure PlayGame(twoPlayers: boolean);
var quit: boolean; mover: shortint;
begin
  ResetBoard(G);
  SetLength(Hist, 0); SetLength(Keys, 0);
  TwoP := twoPlayers;
  case MyColor of 'w': Player := 1; 'b': Player := -1; else if Random(2) = 0 then Player := 1 else Player := -1; end;
  if TwoP then Player := 1;
  Clock[1] := int64(TimeMin) * 60000; Clock[-1] := Clock[1];
  GameOverMsg := ''; quit := false;
  WriteLn;
  if TwoP then WriteLn('👥 Партія удвох. Напиши ? для допомоги.')
  else WriteLn(Format('🤖 Партія з ботом. Ти граєш за %s. Напиши ? для допомоги.', [SideName(Player)]));
  repeat
    if GameOverMsg <> '' then Break;
    PrintBoard0(G, (not TwoP) and (Player = -1));
    if CheckEnd then Break;
    if TimeMin > 0 then WriteLn(TimeStr);
    mover := G.turn;
    if InCheck(G, G.turn) then Write('⚠️ ШАХ! ');
    if TwoP or (G.turn = Player) then begin
      WriteLn('Хід: ', SideName(G.turn));
      HumanTurn(quit);
    end else BotTurn;
    if (TimeMin > 0) and (Clock[mover] <= 0) and (GameOverMsg = '') then begin
      if OnlyKing(G, -mover) then GameOverMsg := '⏱ Час вийшов, але матувати нічим — нічия!'
      else GameOverMsg := Format('⏱ Час вийшов у %s! Перемогли %s.', [SideName(mover), SideName(-mover)]);
    end;
  until quit;
  if GameOverMsg <> '' then begin
    PrintBoard0(G, (not TwoP) and (Player = -1));
    WriteLn; WriteLn('=== ', GameOverMsg, ' ==='); Pause;
  end;
end;

{ ===================== 🎯 ПОЛІГОН ===================== }
var
  PolySq, PolyMask, PolyItem, PolyScore: integer;
  PolyReset: boolean;

function PolyFree(var free: array of integer): integer;
var s: integer;
begin
  Result := 0;
  for s := 0 to 47 do if (s <> PolySq) and (G.c[s].m = 0) then begin free[Result] := s; Inc(Result); end;
end;

procedure PolyPut(m: integer);
var free: array[0..63] of integer; n: integer;
begin
  n := PolyFree(free);
  if n > 0 then SetPiece(G, free[Random(n)], m, -1);
end;

procedure PolySync;
begin
  { твоя фігура — біла на PolySq }
  SetPiece(G, PolySq, PolyMask, 1);
  G.c[PolySq].it := PolyItem;
end;

procedure PolyArrange;
const MIX: array[0..5] of integer = (MN, MB, MR, MN or MR, MN or MB, MP);
var i, cnt: integer;
begin
  for i := 0 to 63 do ClearCell(G.c[i]);
  PolySync;
  PolyPut(MQ); PolyPut(MK);
  cnt := 2;
  while cnt < 10 do begin
    if Random(100) < 45 then PolyPut(MP) else PolyPut(MIX[Random(5)]);
    Inc(cnt);
  end;
end;

function BlackCount(m: integer): integer;
var i: integer;
begin
  Result := 0;
  for i := 0 to 63 do if (G.c[i].s = -1) and ((m = 0) or (G.c[i].m = m)) then Inc(Result);
end;

function RandomCombo(old: integer): integer;
const ING: array[0..5] of integer = (MP, MN, MB, MR, MQ, MW);
var i, tries: integer;
begin
  tries := 0;
  repeat
    Result := 0;
    for i := 0 to 5 do if Random(100) < 40 then Result := Result or ING[i];
    Inc(tries);
  until ((Result <> 0) and (Result <> old)) or (tries > 50);
  if Result = 0 then Result := MN;
end;

procedure PolyFindMe;
var i: integer;
begin
  for i := 0 to 63 do if G.c[i].s = 1 then begin PolySq := i; Exit; end;
end;

procedure PolyAfterKill(kingsBefore: integer);
var old, cat, o: integer;
begin
  if BlackCount(MK) < kingsBefore then begin
    old := PolyMask;
    PolyMask := RandomCombo(old);
    cat := Random(4) + 1;
    o := PolyItem;
    repeat PolyItem := PickItem(cat) until (PolyItem <> o) or (Random(10) = 0);
    o := PolySq;
    repeat PolySq := Random(64) until PolySq <> o;
    PolyArrange;
    WriteLn(Format('♚💥 Короля знищено! Твоя фігура перетворилася: %s → %s!', [PieceName(old), PieceName(PolyMask)]));
    WriteLn(Format('🎁 Новий предмет (%s): %s — %s (%s, %.1f%%)', [CATNAME[ITEMS[PolyItem].cat], ITEMS[PolyItem].nm, ITEMS[PolyItem].ds, RarName(ITEMS[PolyItem].w), ItemPct(PolyItem)]));
    WriteLn('Усі фігури (і твоя теж!) розбіглися по-новому — шукай нового короля!');
    PolyReset := true;
  end else if BlackCount(0) = 0 then begin
    PolyArrange;
    WriteLn('🧹 Ти всіх з''їв! Нова хвиля фігур уже стоїть на нових місцях 🎲');
    PolyReset := true;
  end;
end;

{ перетворення: твій пішак на верхньому ряду }
procedure PolyPromo(fromSq: integer);
var pr: integer;
begin
  if (PolyMask <> MP) or (PolySq div 8 <> 0) then Exit;
  pr := AskPromo;
  if pr = 0 then begin
    if fromSq >= 0 then begin ClearCell(G.c[PolySq]); PolySq := fromSq; PolySync; end;
    WriteLn('↩ Перетворення скасовано — пішак повернувся назад.');
    Exit;
  end;
  PolyMask := pr; G.c[PolySq].m := pr;
  WriteLn('✨ Перетворення! Твій пішак став: ', PieceName(pr), '. Предмет залишився той самий.');
end;

function LetterMask(const s: string): integer;
begin
  Result := -1;
  if s = 'p' then Result := MP else if s = 'n' then Result := MN else if s = 'b' then Result := MB
  else if s = 'r' then Result := MR else if s = 'q' then Result := MQ else if s = 'k' then Result := MK
  else if s = 'c' then Result := MN or MR else if s = 'a' then Result := MN or MB else if s = 'g' then Result := MW
  else if s = '-' then Result := 0;
end;

procedure PolyHelp;
begin
  WriteLn('🎯 ПОЛІГОН — команди:');
  WriteLn('  с e7 (s e7)       — вистрілити своєю фігурою в клітинку e7');
  WriteLn('  вогонь (f)        — вогонь з усього, що в прицілі');
  WriteLn('  ціль (t)          — показати приціл');
  WriteLn('  м e4 (m e4)       — переставити свою фігуру (стала на ворога — з''їла його)');
  WriteLn('  ч c6 c5 (b c6 c5) — хід за чорних: фігура з c6 іде на c5 за своїми правилами');
  WriteLn('  пост q e5 (put q e5) — поставити чорну фігуру: p n b r q k c(канцлер) a(архієпископ) g(охоронець), «-» прибрати');
  WriteLn('  нова (r)          — розставити різні фігури (завжди є ферзь і король)');
  WriteLn('  фігура pnbrqg     — обрати інгредієнти своєї фігури (g — охоронець)');
  WriteLn('  предмет 5         — обрати предмет за номером;  предмети — список з відсотками');
  WriteLn('  меню              — вийти');
  WriteLn('Вбив короля — нова фігура, новий предмет і нова розстановка (і твоя фігура теж переїде)!');
  WriteLn('З''їв усіх — з''являється нова хвиля. Твій пішак на 8-му ряду — перетворення.');
end;

procedure PolyList;
var cat, i: integer;
begin
  for cat := 1 to 4 do begin
    WriteLn(CATNAME[cat], ' (від найрідкісніших до найчастіших):');
    for i := 1 to NI do if (ITEMS[i].cat = cat) and (ITEMS[i].w = 1) then WriteLn(Format('  %2d. %-30s %5.1f%% %s', [i, ITEMS[i].nm, ItemPct(i), ITEMS[i].ds]));
    for i := 1 to NI do if (ITEMS[i].cat = cat) and (ITEMS[i].w = 2) then WriteLn(Format('  %2d. %-30s %5.1f%% %s', [i, ITEMS[i].nm, ItemPct(i), ITEMS[i].ds]));
    for i := 1 to NI do if (ITEMS[i].cat = cat) and (ITEMS[i].w = 5) then WriteLn(Format('  %2d. %-30s %5.1f%% %s', [i, ITEMS[i].nm, ItemPct(i), ITEMS[i].ds]));
    for i := 1 to NI do if (ITEMS[i].cat = cat) and (ITEMS[i].w = 10) then WriteLn(Format('  %2d. %-30s %5.1f%% %s', [i, ITEMS[i].nm, ItemPct(i), ITEMS[i].ds]));
  end;
end;

procedure PolyShoot(aim: integer; var done: boolean);
var grp: TGroup; kb, fin, res: integer;
begin
  done := false;
  if not FindGroup(G, PolySq, aim, true, grp) then Exit;
  done := true;
  kb := BlackCount(MK);
  PolyScore := PolyScore + grp.n;
  if ITEMS[PolyItem].eff = EF_PORTAL then begin
    res := PlayPortal(ITEMS[PolyItem].prm);
    if res = 1 then ClearCell(G.c[grp.aim])
    else if res = -1 then WriteLn('🌌 Твоя фігура злітала в інший всесвіт і повернулася — це ж полігон 😄');
  end else begin
    fin := ApplyEffect(G, PolySq, grp, true);
    PolySq := fin;
  end;
  PolyFindMe;
  PolyAfterKill(kb);
end;

procedure PlayPolygon;
var s, a, b, c2: string; sp, t, f, i, kb, m, from: integer; gs: TGroups; marks: array of integer;
    ml: TMoveList; done, ok: boolean;
begin
  PolySq := 51; PolyMask := MR; PolyItem := 1; PolyScore := 0;
  G.turn := 1; G.ep := -1; G.half := 0;
  PolyArrange;
  WriteLn; WriteLn('🎯 ПОЛІГОН! Напиши ? для списку команд.');
  repeat
    ShotGroups(G, PolySq, true, gs);
    SetLength(marks, 0);
    for i := 0 to gs.n - 1 do for t := 0 to gs.g[i].n - 1 do begin
      SetLength(marks, Length(marks) + 1); marks[High(marks)] := gs.g[i].h[t]; end;
    PrintBoard(G, false, marks);
    WriteLn(Format('Твоя фігура: %s на %s з предметом «%s» (%s). Влучань: %d. У прицілі (×): %d',
      [PieceName(PolyMask), SqName(PolySq), ITEMS[PolyItem].nm, ITEMS[PolyItem].ds, PolyScore, Length(marks)]));
    s := ReadCmd;
    if (s = 'меню') or (s = 'menu') or (s = 'вихід') then Break;
    if (s = '?') or (s = 'help') then begin PolyHelp; Continue; end;
    if (s = 'предмети') then begin PolyList; Continue; end;
    if (s = 'нова') or (s = 'r') then begin PolyArrange; WriteLn('🎲 Нова розстановка: є 👑 ферзь і ♚ король!'); Continue; end;
    if (s = 'ціль') or (s = 't') then Continue;
    if (s = 'вогонь') or (s = 'f') then begin
      if gs.n = 0 then begin WriteLn('У прицілі нікого 🤷'); Continue; end;
      { стріляємо по всіх цілях, що були в прицілі (поки не зміниться розстановка) }
      SetLength(marks, gs.n);
      for i := 0 to gs.n - 1 do marks[i] := gs.g[i].aim;
      PolyReset := false;
      for i := 0 to High(marks) do begin
        if PolyReset then Break;
        if G.c[marks[i]].s = -1 then PolyShoot(marks[i], done);
        if ITEMS[PolyItem].eff in [EF_SWAP, EF_JUMP, EF_RECOIL, EF_PORTAL] then Break; { стрілець зрушив — далі не цілимось }
      end;
      Continue;
    end;
    sp := Pos(' ', s);
    if sp > 0 then begin a := Copy(s, 1, sp - 1); b := Trim(Copy(s, sp + 1, 99)); end else begin a := s; b := ''; end;
    if (a = 'с') or (a = 's') then begin
      t := ParseSq(b);
      if t < 0 then begin WriteLn('Формат: с e7'); Continue; end;
      PolyShoot(t, done);
      if not done then WriteLn('Сюди зброя не дістає 🤷');
      Continue;
    end;
    if (a = 'м') or (a = 'm') then begin
      t := ParseSq(b);
      if (t < 0) or (t = PolySq) then begin WriteLn('Формат: м e4'); Continue; end;
      kb := BlackCount(MK); from := PolySq;
      m := 0;
      if (PolyMask = MP) and (t div 8 = 0) then begin
        m := AskPromo;
        if m = 0 then begin WriteLn('↩ Хід скасовано — пішак стоїть, де стояв.'); Continue; end;
      end;
      if G.c[t].s = -1 then begin Inc(PolyScore); WriteLn('😋 З''їв: ', PieceName(G.c[t].m), '!'); end;
      ClearCell(G.c[PolySq]); PolySq := t; PolySync;
      if m <> 0 then begin PolyMask := m; G.c[PolySq].m := m;
        WriteLn('✨ Перетворення! Твій пішак став: ', PieceName(m), '. Предмет залишився той самий.'); end;
      PolyAfterKill(kb);
      Continue;
    end;
    if (a = 'ч') or (a = 'b') then begin
      c2 := StringReplace(b, ' ', '', [rfReplaceAll]);
      f := ParseSq(Copy(c2, 1, 2)); t := ParseSq(Copy(c2, 3, 2));
      if (f < 0) or (t < 0) or (G.c[f].s <> -1) then begin WriteLn('Формат: ч c6 c5 (з клітинки з чорною фігурою)'); Continue; end;
      if G.c[f].fz > 0 then begin WriteLn('🧊 Ця фігура заморожена — вона не може ходити!'); Continue; end;
      G.turn := -1; GenPseudo(G, -1, false, false, ml); G.turn := 1;
      ok := false;
      for i := 0 to ml.n - 1 do if (ml.m[i].f = f) and (ml.m[i].t = t) then ok := true;
      if not ok then begin WriteLn(PieceName(G.c[f].m), ' так не ходить.'); Continue; end;
      if t = PolySq then begin
        G.c[t] := G.c[f]; ClearCell(G.c[f]); PolySq := f; PolySync;
        WriteLn('😱 Чорні з''їли твою фігуру! Але це полігон — вона воскресла там, звідки прийшов нападник.');
      end else begin G.c[t] := G.c[f]; ClearCell(G.c[f]); end;
      if (G.c[t].m = MP) and (t div 8 = 7) then begin G.c[t].m := MQ; WriteLn('👑 Чорний пішак дійшов до кінця і став ферзем!'); end;
      Continue;
    end;
    if (a = 'пост') or (a = 'put') then begin
      sp := Pos(' ', b);
      m := LetterMask(Copy(b, 1, sp - 1)); t := ParseSq(Trim(Copy(b, sp + 1, 9)));
      if (m < 0) or (t < 0) or (t = PolySq) then begin WriteLn('Формат: пост q e5 (p n b r q k c a g, «-» прибрати)'); Continue; end;
      if m = 0 then ClearCell(G.c[t]) else SetPiece(G, t, m, -1);
      Continue;
    end;
    if (a = 'фігура') then begin
      m := 0;
      for i := 1 to Length(b) do case b[i] of
        'p': m := m or MP; 'n': m := m or MN; 'b': m := m or MB; 'r': m := m or MR; 'q': m := m or MQ; 'g', 'k': m := m or MW; end;
      if m = 0 then begin WriteLn('Формат: фігура nr (p n b r q g)'); Continue; end;
      PolyMask := m; PolySync; WriteLn('Твоя фігура тепер: ', PieceName(m));
      PolyPromo(-1);
      Continue;
    end;
    if (a = 'предмет') then begin
      i := StrToIntDef(b, 0);
      if (i < 1) or (i > NI) then begin WriteLn('Номер від 1 до ', NI, '. Список: предмети'); Continue; end;
      PolyItem := i; PolySync; WriteLn('Предмет: ', ITEMS[i].nm, ' — ', ITEMS[i].ds);
      Continue;
    end;
    WriteLn('Не зрозумів 🤔 Напиши ? для списку команд.');
  until false;
end;

function Perft(const st: TState; d: integer): int64;
var ml: TMoveList; i: integer; t: TState;
begin
  if d = 0 then Exit(1);
  GenLegal(st, false, false, ml);
  Result := 0;
  for i := 0 to ml.n - 1 do begin t := st; MakeMove(t, ml.m[i]); Result := Result + Perft(t, d - 1); end;
end;

{ ===================== МЕНЮ ===================== }
procedure Settings;
var s: string;
begin
  repeat
    WriteLn;
    WriteLn('⚙ НАЛАШТУВАННЯ');
    WriteLn('  1 — складність бота: ', Level, ' (1 новачок, 2 любитель, 3 сильний, 4 майстер)');
    WriteLn('  2 — мій колір: ', MyColor, ' (w білі, b чорні, r навмання)');
    if MergeOn then WriteLn('  3 — злиття фігур: так') else WriteLn('  3 — злиття фігур: ні');
    if TimeMin = 0 then WriteLn('  4 — час на партію: без ліміту') else WriteLn('  4 — час на партію: ', TimeMin, ' хв кожному');
    if UseColor then WriteLn('  5 — кольорова дошка: так') else WriteLn('  5 — кольорова дошка: ні');
    WriteLn('  0 — назад');
    s := ReadCmd;
    if s = '1' then begin Level := Level mod 4 + 1; end
    else if s = '2' then begin if MyColor = 'w' then MyColor := 'b' else if MyColor = 'b' then MyColor := 'r' else MyColor := 'w'; end
    else if s = '3' then MergeOn := not MergeOn
    else if s = '4' then begin
      WriteLn('Час: 0 — без ліміту, 5, 10, 15 або 20 хвилин?');
      case StrToIntDef(ReadCmd, -1) of 0: TimeMin := 0; 5: TimeMin := 5; 10: TimeMin := 10; 15: TimeMin := 15; 20: TimeMin := 20;
      else WriteLn('Можна тільки 0, 5, 10, 15 або 20.'); end;
    end
    else if s = '5' then UseColor := not UseColor;
  until (s = '0') or (s = 'вихід');
end;

procedure MiniGames;
var s: string;
begin
  repeat
    WriteLn;
    WriteLn('🎲 МІНІ-ІГРИ: 1 — камінь-ножиці-папір, 2 — вгадай число, 3 — швидка математика, 0 — назад');
    s := ReadCmd;
    if s = '1' then GameRPS else if s = '2' then GameGuess else if s = '3' then GameMath;
  until (s = '0') or (s = 'вихід');
end;

procedure MainMenu;
var s: string;
begin
  repeat
    WriteLn;
    WriteLn('==============================================');
    WriteLn('   ♞  ШАХОВА МАЙСТЕРНЯ (консольна версія)  ♜');
    WriteLn('==============================================');
    WriteLn('  1 — ▶ грати з ботом');
    WriteLn('  2 — 👥 грати удвох / сам із собою');
    WriteLn('  3 — 🎯 Полігон');
    WriteLn('  4 — 🎲 міні-ігри');
    WriteLn('  5 — ⚙ налаштування (бот, колір, злиття, час)');
    WriteLn('  6 — 📖 предмети та шанси');
    WriteLn('  0 — вихід');
    s := ReadCmd;
    if s = '1' then PlayGame(false)
    else if s = '2' then PlayGame(true)
    else if s = '3' then PlayPolygon
    else if s = '4' then MiniGames
    else if s = '5' then Settings
    else if s = '6' then PolyList;
  until (s = '0') or (s = 'вихід');
  WriteLn('До зустрічі! ♟');
end;

begin
  Randomize;
  {$IFDEF WINDOWS}
  SetConsoleOutputCP(CP_UTF8); SetConsoleCP(CP_UTF8);
  UseColor := false;
  {$ENDIF}
  if (ParamCount > 0) and (ParamStr(1) = '--nocolor') then UseColor := false;
  if (ParamCount > 0) and (ParamStr(1) = '--perft') then begin
    { самоперевірка генератора ходів }
    ResetBoard(G);
    MergeOn := false;
    WriteLn('perft 1..4: ', Perft(G, 1), ' ', Perft(G, 2), ' ', Perft(G, 3), ' ', Perft(G, 4));
    Halt(0);
  end;
  if (ParamCount > 0) and (ParamStr(1) = '--selfplay') then begin
    { самоперевірка: бот проти бота зі злиттям і стрільбою }
    ResetBoard(G); SetLength(Hist, 0); SetLength(Keys, 0); GameOverMsg := '';
    Level := StrToIntDef(ParamStr(2), 2); MergeOn := true; TwoP := false; Player := 0;
    while (GameOverMsg = '') and (Length(Hist) < 200) do begin
      if CheckEnd then Break;
      BotTurn;
    end;
    PrintBoard0(G, false);
    WriteLn('Ходів: ', Length(Hist), '  ', GameOverMsg);
    Halt(0);
  end;
  MainMenu;
end.
