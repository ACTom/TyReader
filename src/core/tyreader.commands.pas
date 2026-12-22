unit tyreader.commands;

{$mode objfpc}{$H+}

{ The command table: JSON keys, default shortcuts, and a locale-independent text form of
  shortcuts. No LCL here: the modifier bits and virtual-key numbers below are the values LCL
  uses, so a TShortCut from LCL and a Word from this unit are the same number. }

interface

const
  scMeta = $1000;
  scShift = $2000;
  scCtrl = $4000;
  scAlt = $8000;

  VK_BACK = 8;
  VK_TAB = 9;
  VK_RETURN = 13;
  VK_ESCAPE = 27;
  VK_SPACE = 32;
  VK_PRIOR = 33;   // Page Up
  VK_NEXT = 34;    // Page Down
  VK_END = 35;
  VK_HOME = 36;
  VK_LEFT = 37;
  VK_UP = 38;
  VK_RIGHT = 39;
  VK_DOWN = 40;
  VK_INSERT = 45;
  VK_DELETE = 46;
  VK_0 = $30;
  VK_A = $41;
  VK_NUMPAD0 = $60;   // .. $69 Num9
  VK_MULTIPLY = $6A;
  VK_ADD = $6B;
  VK_SUBTRACT = $6D;
  VK_DECIMAL = $6E;
  VK_DIVIDE = $6F;
  VK_F1 = 112;
  // the punctuation keys, by their place on a US keyboard
  VK_OEM_1 = $BA;       // ;
  VK_OEM_PLUS = $BB;    // =
  VK_OEM_COMMA = $BC;
  VK_OEM_MINUS = $BD;
  VK_OEM_PERIOD = $BE;
  VK_OEM_2 = $BF;       // /
  VK_OEM_3 = $C0;       // `
  VK_OEM_4 = $DB;       // [
  VK_OEM_5 = $DC;       // \
  VK_OEM_6 = $DD;       // ]
  VK_OEM_7 = $DE;       // '

type
  TCommand = (cmOpen, cmCloseBook, cmToggleSidebar, cmToggleMode, cmSettings, cmAddBookmark,
    cmJump, cmFind, cmFindNext, cmFindPrev, cmTocRules, cmFullScreen, cmAutoTurn, cmSaveAs,
    cmExit, cmSpeak, cmConvertNone, cmConvertSimplified, cmConvertTraditional, cmAbout,
    cmCopy, cmNextLine, cmPrevLine, cmNextPage, cmPrevPage, cmNextParagraph,
    cmGotoStart, cmGotoEnd,
    cmSelectAll);   // last: a command given Ctrl+A before there was this one keeps it
  TShortcuts = array of Word;           // TShortCut values
  TShortcutMap = array[TCommand] of TShortcuts;

const
  ReadingCommands = [cmCopy .. cmSelectAll];   // act only while the page has the focus

{ JSON key: 'open', 'closeBook', 'nextPage', ... }
function CommandKey(ACommand: TCommand): string;
function CommandFromKey(const AKey: string; out ACommand: TCommand): Boolean;
function DefaultShortcuts(ACommand: TCommand): TShortcuts;
{ 'Ctrl+Shift+F3', 'PgDn', 'Space', 'Right', 'Alt+Enter', 'F11', 'Ctrl+Comma', 'Num5'; '' for a key
  without a name. The punctuation keys are named by their place on a US keyboard (Semicolon Equals
  Comma Minus Period Slash Backquote LBracket Backslash RBracket Quote), whatever the layout
  types there; the numeric keypad's are Num0-Num9 NumMul NumAdd NumSub NumDecimal NumDiv. }
function ShortcutToText(AShortcut: Word): string;
{ The form ShortcutToText writes, case-insensitive, modifiers in any order; nothing else. }
function TextToShortcut(const AText: string; out AShortcut: Word): Boolean;
function FindShortcutOwner(const AMap: array of TShortcuts; AShortcut: Word;
  out ACommand: TCommand): Boolean;
{ The same keys in the same order. }
function SameShortcuts(const A, B: TShortcuts): Boolean;
{ AMap as it takes effect: every key on one command only, the first in TCommand order that
  lists it; a 0, a key a command lists again, and a key ShortcutAllowedFor refuses the command,
  are left out (a refused key is then free for a later command). A settings file edited by
  hand can give a key to two commands, or a typing key to a global one. Each command's keys
  keep their order; AMap is not changed. }
function EffectiveShortcuts(const AMap: TShortcutMap): TShortcutMap;
{ Whether AShortcut may be ACommand's key. A reading command's keys act only while the page has
  the focus: any key. Every other command's act wherever the focus is, before the focused
  control sees them, so none may be a key that types or edits in the find box or a dialog's
  field. Such a key has Ctrl or Alt, or is a function key (F1-F24), or is Ins alone (Shift+Ins
  pastes). Every other key is refused, alone, with Shift or with Meta: letters, digits, Space,
  punctuation, the numeric keypad; Del, Backspace, Home, End, the arrows, PgUp, PgDn, Enter,
  Tab, Esc. So are the editing chords, which edit a field though they have Ctrl: Ctrl+A, C, V,
  X, Z, Y, Ctrl+Ins, Ctrl+Left/Right, Ctrl+Shift+Left/Right, Ctrl+Backspace, Ctrl+Del,
  Ctrl+Home/End and Ctrl+Shift+Home/End. False for 0 and for modifiers without a key. }
function ShortcutAllowedFor(ACommand: TCommand; AShortcut: Word): Boolean;
{ One of the editing chords ShortcutAllowedFor lists, which edit a text field though they have
  Ctrl. }
function IsEditingChord(AShortcut: Word): Boolean;

implementation

uses
  SysUtils;

const
  CommandKeys: array[TCommand] of string = (
    'open', 'closeBook', 'toggleSidebar', 'toggleMode', 'settings', 'addBookmark',
    'jump', 'find', 'findNext', 'findPrev', 'tocRules', 'fullScreen', 'autoTurn', 'saveAs',
    'exit', 'speak', 'convertNone', 'convertSimplified', 'convertTraditional', 'about',
    'copyPage',   // it copied the page once; a settings file may still name it so
    'nextLine', 'prevLine', 'nextPage', 'prevPage', 'nextParagraph',
    'gotoStart', 'gotoEnd', 'selectAll');

type
  TKeyName = record
    Key: Word;
    Name: string;
  end;

const
  NamedKeys: array[0..30] of TKeyName = (
    (Key: VK_BACK; Name: 'Backspace'), (Key: VK_TAB; Name: 'Tab'),
    (Key: VK_RETURN; Name: 'Enter'), (Key: VK_ESCAPE; Name: 'Esc'),
    (Key: VK_SPACE; Name: 'Space'), (Key: VK_PRIOR; Name: 'PgUp'),
    (Key: VK_NEXT; Name: 'PgDn'), (Key: VK_END; Name: 'End'),
    (Key: VK_HOME; Name: 'Home'), (Key: VK_LEFT; Name: 'Left'),
    (Key: VK_UP; Name: 'Up'), (Key: VK_RIGHT; Name: 'Right'),
    (Key: VK_DOWN; Name: 'Down'), (Key: VK_INSERT; Name: 'Ins'),
    (Key: VK_DELETE; Name: 'Del'),
    (Key: VK_OEM_1; Name: 'Semicolon'), (Key: VK_OEM_PLUS; Name: 'Equals'),
    (Key: VK_OEM_COMMA; Name: 'Comma'), (Key: VK_OEM_MINUS; Name: 'Minus'),
    (Key: VK_OEM_PERIOD; Name: 'Period'), (Key: VK_OEM_2; Name: 'Slash'),
    (Key: VK_OEM_3; Name: 'Backquote'), (Key: VK_OEM_4; Name: 'LBracket'),
    (Key: VK_OEM_5; Name: 'Backslash'), (Key: VK_OEM_6; Name: 'RBracket'),
    (Key: VK_OEM_7; Name: 'Quote'),
    (Key: VK_MULTIPLY; Name: 'NumMul'), (Key: VK_ADD; Name: 'NumAdd'),
    (Key: VK_SUBTRACT; Name: 'NumSub'), (Key: VK_DECIMAL; Name: 'NumDecimal'),
    (Key: VK_DIVIDE; Name: 'NumDiv'));
  NumPrefix = 'Num';   // Num0 .. Num9: the keypad's digits

function CommandKey(ACommand: TCommand): string;
begin
  Result := CommandKeys[ACommand];
end;

function CommandFromKey(const AKey: string; out ACommand: TCommand): Boolean;
var
  C: TCommand;
begin
  Result := False;
  ACommand := Low(TCommand);
  for C := Low(TCommand) to High(TCommand) do
    if CommandKeys[C] = AKey then
    begin
      ACommand := C;
      Exit(True);
    end;
end;

function Shortcuts1(A: Word): TShortcuts;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := A;
end;

function Shortcuts2(A, B: Word): TShortcuts;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := A;
  Result[1] := B;
end;

function DefaultShortcuts(ACommand: TCommand): TShortcuts;
begin
  Result := nil;
  case ACommand of
    cmOpen: Result := Shortcuts1(scCtrl or (VK_A + 14));           // O
    cmCloseBook: Result := Shortcuts1(scCtrl or (VK_A + 22));      // W
    cmToggleSidebar: Result := Shortcuts1(scCtrl or (VK_A + 19));  // T
    cmAddBookmark: Result := Shortcuts1(scCtrl or (VK_A + 1));     // B
    cmJump: Result := Shortcuts1(scCtrl or (VK_A + 6));            // G
    cmFind: Result := Shortcuts1(scCtrl or (VK_A + 5));            // F
    cmFindNext: Result := Shortcuts1(VK_F1 + 2);
    cmFindPrev: Result := Shortcuts1(scShift or (VK_F1 + 2));
    cmFullScreen: Result := Shortcuts2(VK_F1 + 10, scAlt or VK_RETURN);
    cmAutoTurn: Result := Shortcuts1(VK_F1 + 4);
    cmSaveAs: Result := Shortcuts1(scCtrl or (VK_A + 18));         // S
    cmSpeak: Result := Shortcuts1(VK_F1 + 7);
    cmCopy: Result := Shortcuts1(scCtrl or (VK_A + 2));            // C
    cmSelectAll: Result := Shortcuts1(scCtrl or VK_A);
    cmNextLine: Result := Shortcuts1(VK_DOWN);
    cmPrevLine: Result := Shortcuts1(VK_UP);
    cmNextPage:
      begin
        SetLength(Result, 3);
        Result[0] := VK_NEXT;
        Result[1] := VK_RIGHT;
        Result[2] := VK_SPACE;
      end;
    cmPrevPage: Result := Shortcuts2(VK_PRIOR, VK_LEFT);
    cmNextParagraph: Result := Shortcuts1(scCtrl or VK_DOWN);
    cmGotoStart: Result := Shortcuts1(scCtrl or VK_HOME);
    cmGotoEnd: Result := Shortcuts1(scCtrl or VK_END);
  else
    SetLength(Result, 0);   // toggleMode, settings, tocRules, exit, convert*, about: none
  end;
end;

function KeyName(AKey: Word): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(NamedKeys) to High(NamedKeys) do
    if NamedKeys[I].Key = AKey then
      Exit(NamedKeys[I].Name);
  if (AKey >= VK_A) and (AKey <= VK_A + 25) then
    Result := Chr(Ord('A') + AKey - VK_A)
  else if (AKey >= VK_0) and (AKey <= VK_0 + 9) then
    Result := Chr(Ord('0') + AKey - VK_0)
  else if (AKey >= VK_NUMPAD0) and (AKey <= VK_NUMPAD0 + 9) then
    Result := NumPrefix + Chr(Ord('0') + AKey - VK_NUMPAD0)
  else if (AKey >= VK_F1) and (AKey <= VK_F1 + 23) then
    Result := 'F' + IntToStr(AKey - VK_F1 + 1);
end;

function KeyFromName(const AName: string; out AKey: Word): Boolean;
var
  I, N: Integer;
  U: string;
begin
  Result := False;
  AKey := 0;
  U := UpperCase(AName);
  if U = '' then
    Exit;
  for I := Low(NamedKeys) to High(NamedKeys) do
    if UpperCase(NamedKeys[I].Name) = U then
    begin
      AKey := NamedKeys[I].Key;
      Exit(True);
    end;
  if (Length(U) = Length(NumPrefix) + 1) and (Copy(U, 1, Length(NumPrefix)) = UpperCase(NumPrefix))
    and (U[Length(U)] in ['0'..'9']) then
  begin
    AKey := VK_NUMPAD0 + Ord(U[Length(U)]) - Ord('0');
    Exit(True);
  end;
  if Length(U) = 1 then
  begin
    if U[1] in ['A'..'Z'] then
    begin
      AKey := VK_A + Ord(U[1]) - Ord('A');
      Exit(True);
    end;
    if U[1] in ['0'..'9'] then
    begin
      AKey := VK_0 + Ord(U[1]) - Ord('0');
      Exit(True);
    end;
  end;
  if (U[1] = 'F') and (Length(U) in [2, 3]) then
  begin
    for I := 2 to Length(U) do
      if not (U[I] in ['0'..'9']) then
        Exit;
    N := StrToInt(Copy(U, 2, 2));
    if (N >= 1) and (N <= 24) and (U[2] <> '0') then
    begin
      AKey := VK_F1 + N - 1;
      Result := True;
    end;
  end;
end;

function ShortcutToText(AShortcut: Word): string;
var
  K: string;
begin
  K := KeyName(AShortcut and $0FFF);
  if K = '' then
    Exit('');
  Result := '';
  if AShortcut and scCtrl <> 0 then Result := Result + 'Ctrl+';
  if AShortcut and scAlt <> 0 then Result := Result + 'Alt+';
  if AShortcut and scShift <> 0 then Result := Result + 'Shift+';
  if AShortcut and scMeta <> 0 then Result := Result + 'Meta+';
  Result := Result + K;
end;

function TextToShortcut(const AText: string; out AShortcut: Word): Boolean;
var
  Parts: array of string;
  I, Start: Integer;
  Mods, Bit: Word;
  Key: Word;
  U: string;
begin
  Result := False;
  AShortcut := 0;
  if AText = '' then
    Exit;
  Parts := nil;
  Start := 1;
  for I := 1 to Length(AText) + 1 do
    if (I > Length(AText)) or (AText[I] = '+') then
    begin
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := Copy(AText, Start, I - Start);
      Start := I + 1;
    end;
  Mods := 0;
  for I := 0 to High(Parts) - 1 do
  begin
    U := UpperCase(Parts[I]);
    if U = 'CTRL' then Bit := scCtrl
    else if U = 'ALT' then Bit := scAlt
    else if U = 'SHIFT' then Bit := scShift
    else if U = 'META' then Bit := scMeta
    else Exit;
    if Mods and Bit <> 0 then
      Exit;
    Mods := Mods or Bit;
  end;
  if not KeyFromName(Parts[High(Parts)], Key) then
    Exit;
  AShortcut := Mods or Key;
  Result := True;
end;

function FindShortcutOwner(const AMap: array of TShortcuts; AShortcut: Word;
  out ACommand: TCommand): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  ACommand := Low(TCommand);
  for I := Low(AMap) to High(AMap) do
    for J := 0 to High(AMap[I]) do
      if AMap[I][J] = AShortcut then
      begin
        ACommand := TCommand(I - Low(AMap));
        Exit(True);
      end;
end;

function SameShortcuts(const A, B: TShortcuts): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if A[I] <> B[I] then
        Exit(False);
end;

function EffectiveShortcuts(const AMap: TShortcutMap): TShortcutMap;
var
  Map: TShortcutMap;   // built apart from Result, which may be where AMap is
  C: TCommand;
  Taken: TShortcuts;   // the keys given out so far, Count of them
  Count, I, N: Integer;
  Key: Word;

  function IsTaken(AKey: Word): Boolean;
  var
    J: Integer;
  begin
    Result := False;
    for J := 0 to Count - 1 do
      if Taken[J] = AKey then
        Exit(True);
  end;

begin
  Map := Default(TShortcutMap);
  Taken := nil;
  Count := 0;
  for C := Low(TCommand) to High(TCommand) do
  begin
    // a new array of its own: the caller may change it without touching AMap
    SetLength(Map[C], Length(AMap[C]));
    N := 0;
    for I := 0 to High(AMap[C]) do
    begin
      Key := AMap[C][I];
      if not ShortcutAllowedFor(C, Key) or IsTaken(Key) then
        Continue;   // a 0 is refused too
      if Count = Length(Taken) then
        SetLength(Taken, Count * 2 + 8);
      Taken[Count] := Key;
      Inc(Count);
      Map[C][N] := Key;
      Inc(N);
    end;
    SetLength(Map[C], N);
  end;
  Result := Map;
end;

function IsEditingChord(AShortcut: Word): Boolean;
var
  Key: Word;
begin
  Key := AShortcut and $0FFF;
  case AShortcut and $F000 of
    scCtrl:
      Result := (Key = VK_A) or (Key = VK_A + 2) or (Key = VK_A + 21) or (Key = VK_A + 23)
        or (Key = VK_A + 25) or (Key = VK_A + 24)   // A, C, V, X, Z, Y
        or (Key = VK_INSERT) or (Key = VK_LEFT) or (Key = VK_RIGHT) or (Key = VK_BACK)
        or (Key = VK_DELETE) or (Key = VK_HOME) or (Key = VK_END);
    scCtrl or scShift:
      Result := (Key = VK_LEFT) or (Key = VK_RIGHT) or (Key = VK_HOME) or (Key = VK_END);
  else
    Result := False;
  end;
end;

function ShortcutAllowedFor(ACommand: TCommand; AShortcut: Word): Boolean;
var
  Key: Word;
begin
  Key := AShortcut and $0FFF;
  if Key = 0 then
    Exit(False);
  if ACommand in ReadingCommands then
    Exit(True);
  Result := ((AShortcut and (scCtrl or scAlt) <> 0) and not IsEditingChord(AShortcut))
    or ((Key >= VK_F1) and (Key <= VK_F1 + 23))
    or (AShortcut = VK_INSERT);   // TTyEdit does nothing with Ins alone
end;

end.
