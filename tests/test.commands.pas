unit test.commands;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.commands;

type
  TCommandsTest = class(TTestCase)
  published
    procedure CommandKeysRoundTrip;
    procedure ShortcutTextRoundTrip;
    procedure ShortcutValuesMatchLcl;
    procedure ShortcutTextIsCaseInsensitive;
    procedure BadShortcutTextIsRejected;
    procedure DefaultsHaveNoConflicts;
    procedure DefaultsArePinned;
    procedure FindShortcutOwnerFindsIt;
    procedure SameShortcutsComparesInOrder;
    procedure EffectiveShortcutsGiveAKeyOneCommand;
  end;

implementation

const
  // LCL values written out: scShift $2000, scCtrl $4000, scAlt $8000; VK_F3 = 114, VK_RETURN = 13,
  // VK_SPACE = 32, VK_NEXT = 34, VK_F11 = 122
  ExpCtrlShiftF3 = $4000 + $2000 + 114;
  ExpAltEnter = $8000 + 13;
  ExpSpace = 32;
  ExpPgDn = 34;
  ExpF11 = 122;

procedure TCommandsTest.CommandKeysRoundTrip;
var
  C, Back: TCommand;
  D: TCommand;
begin
  for C := Low(TCommand) to High(TCommand) do
  begin
    AssertTrue(CommandKey(C), CommandFromKey(CommandKey(C), Back));
    AssertTrue(C = Back);
    for D := Succ(C) to High(TCommand) do
      AssertTrue(CommandKey(C) + ' <> ' + CommandKey(D), CommandKey(C) <> CommandKey(D));
  end;
  AssertTrue(CommandKey(cmCloseBook) = 'closeBook');
  AssertTrue(CommandKey(cmNextPage) = 'nextPage');
  AssertFalse(CommandFromKey('nope', Back));
  AssertFalse(CommandFromKey('', Back));
end;

procedure TCommandsTest.ShortcutTextRoundTrip;
var
  C: TCommand;
  L: TShortcuts;
  I: Integer;
  Back: Word;
begin
  for C := Low(TCommand) to High(TCommand) do
  begin
    L := DefaultShortcuts(C);
    for I := 0 to High(L) do
    begin
      AssertTrue(ShortcutToText(L[I]), TextToShortcut(ShortcutToText(L[I]), Back));
      AssertEquals(L[I], Back);
    end;
  end;
end;

procedure TCommandsTest.ShortcutValuesMatchLcl;
var
  V: Word;
begin
  AssertTrue(TextToShortcut('Ctrl+Shift+F3', V));  AssertEquals(ExpCtrlShiftF3, V);
  AssertTrue(TextToShortcut('Alt+Enter', V));      AssertEquals(ExpAltEnter, V);
  AssertTrue(TextToShortcut('Space', V));          AssertEquals(ExpSpace, V);
  AssertTrue(TextToShortcut('PgDn', V));           AssertEquals(ExpPgDn, V);
  AssertTrue(TextToShortcut('F11', V));            AssertEquals(ExpF11, V);
  AssertEquals('Ctrl+Shift+F3', ShortcutToText(ExpCtrlShiftF3));
  AssertEquals('Alt+Enter', ShortcutToText(ExpAltEnter));
  AssertEquals('Space', ShortcutToText(ExpSpace));
  AssertEquals('PgDn', ShortcutToText(ExpPgDn));
  AssertEquals('F11', ShortcutToText(ExpF11));
  // modifier order is Ctrl+Alt+Shift whatever the input order
  AssertTrue(TextToShortcut('Shift+Alt+Ctrl+A', V));
  AssertEquals($4000 + $8000 + $2000 + $41, V);
  AssertEquals('Ctrl+Alt+Shift+A', ShortcutToText(V));
  AssertTrue(TextToShortcut('0', V));  AssertEquals($30, V);
  AssertTrue(TextToShortcut('F24', V)); AssertEquals(112 + 23, V);
  AssertEquals('Ctrl+Home', ShortcutToText($4000 + 36));
  AssertEquals('Right', ShortcutToText(39));
end;

procedure TCommandsTest.ShortcutTextIsCaseInsensitive;
var
  V: Word;
begin
  AssertTrue(TextToShortcut('ctrl+shift+f3', V));  AssertEquals(ExpCtrlShiftF3, V);
  AssertTrue(TextToShortcut('PGDN', V));           AssertEquals(ExpPgDn, V);
end;

procedure TCommandsTest.BadShortcutTextIsRejected;
var
  V: Word;
begin
  AssertFalse(TextToShortcut('', V));
  AssertFalse(TextToShortcut('Ctrl+', V));
  AssertFalse(TextToShortcut('Foo', V));
  AssertFalse(TextToShortcut('Ctrl+Ctrl', V));
  AssertFalse(TextToShortcut('Ctrl+Ctrl+A', V));
  AssertFalse(TextToShortcut('Ctrl', V));
  AssertFalse(TextToShortcut('A+B', V));
  AssertFalse(TextToShortcut('+A', V));
  AssertFalse(TextToShortcut('F25', V));
  AssertFalse(TextToShortcut('Ctrl + A', V));
end;

procedure TCommandsTest.DefaultsHaveNoConflicts;
var
  C, D: TCommand;
  A, B: TShortcuts;
  I, J: Integer;
begin
  for C := Low(TCommand) to High(TCommand) do
  begin
    A := DefaultShortcuts(C);
    for I := 0 to High(A) do
    begin
      for J := I + 1 to High(A) do
        AssertTrue('within ' + CommandKey(C), A[I] <> A[J]);
      for D := Succ(C) to High(TCommand) do
      begin
        B := DefaultShortcuts(D);
        for J := 0 to High(B) do
          AssertTrue(ShortcutToText(A[I]) + ': ' + CommandKey(C) + '/' + CommandKey(D), A[I] <> B[J]);
      end;
    end;
  end;
end;

procedure TCommandsTest.DefaultsArePinned;
  procedure Check(C: TCommand; const AExpected: string);
  var
    L: TShortcuts;
    I: Integer;
    S: string;
  begin
    L := DefaultShortcuts(C);
    S := '';
    for I := 0 to High(L) do
    begin
      if I > 0 then S := S + ',';
      S := S + ShortcutToText(L[I]);
    end;
    AssertEquals(CommandKey(C), AExpected, S);
  end;
begin
  Check(cmOpen, 'Ctrl+O');          Check(cmCloseBook, 'Ctrl+W');
  Check(cmToggleSidebar, 'Ctrl+T'); Check(cmToggleMode, '');
  Check(cmSettings, '');            Check(cmAddBookmark, 'Ctrl+B');
  Check(cmJump, 'Ctrl+G');          Check(cmFind, 'Ctrl+F');
  Check(cmFindNext, 'F3');          Check(cmFindPrev, 'Shift+F3');
  Check(cmTocRules, '');            Check(cmFullScreen, 'F11,Alt+Enter');
  Check(cmAutoTurn, 'F5');          Check(cmSaveAs, 'Ctrl+S');
  Check(cmExit, '');                Check(cmCopyPage, 'Ctrl+C');
  Check(cmNextLine, 'Down');        Check(cmPrevLine, 'Up');
  Check(cmNextPage, 'PgDn,Right,Space');
  Check(cmPrevPage, 'PgUp,Left');   Check(cmNextParagraph, 'Ctrl+Down');
  Check(cmGotoStart, 'Ctrl+Home');  Check(cmGotoEnd, 'Ctrl+End');
  AssertTrue(cmCopyPage in ReadingCommands);
  AssertTrue(cmGotoEnd in ReadingCommands);
  AssertFalse(cmSaveAs in ReadingCommands);
end;

procedure TCommandsTest.FindShortcutOwnerFindsIt;
var
  Map: array[TCommand] of TShortcuts;
  C, Owner: TCommand;
  V: Word;
begin
  for C := Low(TCommand) to High(TCommand) do
    Map[C] := DefaultShortcuts(C);
  AssertTrue(TextToShortcut('Alt+Enter', V));
  AssertTrue(FindShortcutOwner(Map, V, Owner));
  AssertTrue(Owner = cmFullScreen);
  AssertTrue(TextToShortcut('Space', V));
  AssertTrue(FindShortcutOwner(Map, V, Owner));
  AssertTrue(Owner = cmNextPage);
  AssertTrue(TextToShortcut('Ctrl+Q', V));
  AssertFalse(FindShortcutOwner(Map, V, Owner));
  SetLength(Map[cmNextPage], 0);
  AssertTrue(TextToShortcut('Space', V));
  AssertFalse(FindShortcutOwner(Map, V, Owner));
end;

procedure TCommandsTest.SameShortcutsComparesInOrder;
begin
  AssertTrue(SameShortcuts([1, 2], [1, 2]));
  AssertFalse('order counts', SameShortcuts([1, 2], [2, 1]));
  AssertFalse(SameShortcuts([1, 2], [1]));
  AssertTrue(SameShortcuts(nil, nil));
end;

{ AKeys as the settings file writes them, ',' between. }
function KeysText(const AKeys: TShortcuts): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(AKeys) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + ShortcutToText(AKeys[I]);
  end;
end;

{ What TMainForm.ApplyShortcuts and the shortcuts page both show: a settings file edited by
  hand may give a key to two commands, list it twice or hold a 0. }
procedure TCommandsTest.EffectiveShortcutsGiveAKeyOneCommand;
var
  Map, Got: TShortcutMap;
  C: TCommand;
  CtrlB, CtrlF, CtrlO: Word;
begin
  for C := Low(TCommand) to High(TCommand) do
    Map[C] := DefaultShortcuts(C);
  Got := EffectiveShortcuts(Map);
  for C := Low(TCommand) to High(TCommand) do
    AssertTrue('the defaults as they are: ' + CommandKey(C), SameShortcuts(Map[C], Got[C]));
  AssertTrue(TextToShortcut('Ctrl+B', CtrlB));
  AssertTrue(TextToShortcut('Ctrl+F', CtrlF));
  AssertTrue(TextToShortcut('Ctrl+O', CtrlO));
  Map[cmFind] := [CtrlF, CtrlB, 0, CtrlF];   // the bookmark command, earlier, has Ctrl+B
  Map[cmCopyPage] := [CtrlO];                // open's
  Got := EffectiveShortcuts(Map);
  AssertEquals('the first command in order keeps a key; no 0, no key twice', 'Ctrl+F',
    KeysText(Got[cmFind]));
  AssertEquals('Ctrl+B', KeysText(Got[cmAddBookmark]));
  AssertEquals('Ctrl+O', KeysText(Got[cmOpen]));
  AssertEquals('nothing left', '', KeysText(Got[cmCopyPage]));
  AssertEquals('the map given is left alone', 'Ctrl+F,Ctrl+B,,Ctrl+F', KeysText(Map[cmFind]));
  Map[cmOpen] := [CtrlB, CtrlO];
  Got := EffectiveShortcuts(Map);
  AssertEquals('order of the commands, not of the keys', 'Ctrl+B,Ctrl+O', KeysText(Got[cmOpen]));
  AssertEquals('', KeysText(Got[cmAddBookmark]));
  Map := EffectiveShortcuts(Map);
  AssertEquals('into the map given', 'Ctrl+B,Ctrl+O', KeysText(Map[cmOpen]));
  AssertEquals('Ctrl+F', KeysText(Map[cmFind]));
  AssertEquals('', KeysText(Map[cmCopyPage]));
end;

initialization
  RegisterTest(TCommandsTest);
end.
