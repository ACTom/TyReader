unit test.commands;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.commands, tyreader.settings;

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
    procedure TypingKeysOnlyForReadingCommands;
    procedure DefaultsPassTheTypingRule;
    procedure EffectiveShortcutsDropTypingKeys;
    procedure SpeechAndConversionCommands;
    procedure OldSettingsFileGetsTheNewDefaults;
    procedure AboutCommand;
    procedure ANewDefaultTakesNoKeyInUse;
    procedure EditingChordsAreNoGlobalKeys;
    procedure PunctuationAndKeypadHaveNames;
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
  Check(cmExit, '');                Check(cmSpeak, 'F8');
  Check(cmConvertNone, '');         Check(cmConvertSimplified, '');
  Check(cmConvertTraditional, '');  Check(cmAbout, '');
  Check(cmCopy, 'Ctrl+C');          Check(cmSelectAll, 'Ctrl+A');
  Check(cmNextLine, 'Down');        Check(cmPrevLine, 'Up');
  Check(cmNextPage, 'PgDn,Right,Space');
  Check(cmPrevPage, 'PgUp,Left');   Check(cmNextParagraph, 'Ctrl+Down');
  Check(cmGotoStart, 'Ctrl+Home');  Check(cmGotoEnd, 'Ctrl+End');
  AssertTrue(cmCopy in ReadingCommands);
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
  Map[cmCopy] := [CtrlO];                // open's
  Got := EffectiveShortcuts(Map);
  AssertEquals('the first command in order keeps a key; no 0, no key twice', 'Ctrl+F',
    KeysText(Got[cmFind]));
  AssertEquals('Ctrl+B', KeysText(Got[cmAddBookmark]));
  AssertEquals('Ctrl+O', KeysText(Got[cmOpen]));
  AssertEquals('nothing left', '', KeysText(Got[cmCopy]));
  AssertEquals('the map given is left alone', 'Ctrl+F,Ctrl+B,,Ctrl+F', KeysText(Map[cmFind]));
  Map[cmOpen] := [CtrlB, CtrlO];
  Got := EffectiveShortcuts(Map);
  AssertEquals('order of the commands, not of the keys', 'Ctrl+B,Ctrl+O', KeysText(Got[cmOpen]));
  AssertEquals('', KeysText(Got[cmAddBookmark]));
  Map := EffectiveShortcuts(Map);
  AssertEquals('into the map given', 'Ctrl+B,Ctrl+O', KeysText(Map[cmOpen]));
  AssertEquals('Ctrl+F', KeysText(Map[cmFind]));
  AssertEquals('', KeysText(Map[cmCopy]));
end;

{ Controller's ruling (Task 11): a command that is not a reading command works wherever the
  focus is, so a key that types or edits in the find box or a dialog's field is not its key. }
procedure TCommandsTest.TypingKeysOnlyForReadingCommands;
const
  VK_OEM_1 = $BA;      // ';'
  VK_OEM_COMMA = $BC;
  VK_NUMPAD1 = $61;
  Typing: array[0..23] of Word = (
    VK_A, VK_A + 25, VK_0, VK_0 + 9, VK_SPACE, VK_OEM_1, VK_OEM_COMMA, VK_NUMPAD1,
    scShift or VK_A, scShift or VK_0, scShift or VK_SPACE, scShift or VK_OEM_1,
    VK_DELETE, VK_BACK, VK_HOME, VK_END, VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_PRIOR, VK_NEXT,
    VK_RETURN, VK_TAB);
  Editing: array[0..7] of Word = (
    VK_ESCAPE, scShift or VK_DELETE, scShift or VK_INSERT, scShift or VK_HOME,
    scShift or VK_LEFT, scShift or VK_NEXT, scShift or VK_RETURN, scMeta or VK_A);
  Global: array[0..13] of Word = (
    scCtrl or (VK_A + 1), scAlt or VK_A, scCtrl or scShift or VK_A, scCtrl or VK_0,
    scAlt or VK_RETURN, scCtrl or VK_SPACE, scAlt or VK_DELETE, scAlt or VK_LEFT,
    scCtrl or VK_OEM_1, VK_F1, VK_F1 + 23, scShift or (VK_F1 + 2), scMeta or (VK_F1 + 4),
    VK_INSERT);
var
  I: Integer;
  C: TCommand;
begin
  for I := 0 to High(Typing) do
  begin
    AssertFalse('find: ' + IntToStr(Typing[I]), ShortcutAllowedFor(cmFind, Typing[I]));
    AssertFalse('exit: ' + IntToStr(Typing[I]), ShortcutAllowedFor(cmExit, Typing[I]));
    AssertTrue('next page: ' + IntToStr(Typing[I]), ShortcutAllowedFor(cmNextPage, Typing[I]));
  end;
  for I := 0 to High(Editing) do
  begin
    AssertFalse('find: ' + IntToStr(Editing[I]), ShortcutAllowedFor(cmFind, Editing[I]));
    AssertTrue('copy: ' + IntToStr(Editing[I]), ShortcutAllowedFor(cmCopy, Editing[I]));
  end;
  for I := 0 to High(Global) do
    for C := Low(TCommand) to High(TCommand) do
      AssertTrue(CommandKey(C) + ': ' + IntToStr(Global[I]), ShortcutAllowedFor(C, Global[I]));
  for C := Low(TCommand) to High(TCommand) do
  begin
    AssertFalse(CommandKey(C) + ': 0 is no key', ShortcutAllowedFor(C, 0));
    AssertFalse(CommandKey(C) + ': nor a modifier alone', ShortcutAllowedFor(C, scCtrl));
  end;
end;

procedure TCommandsTest.DefaultsPassTheTypingRule;
var
  C: TCommand;
  L: TShortcuts;
  I: Integer;
begin
  for C := Low(TCommand) to High(TCommand) do
  begin
    L := DefaultShortcuts(C);
    for I := 0 to High(L) do
      AssertTrue(CommandKey(C) + ': ' + ShortcutToText(L[I]), ShortcutAllowedFor(C, L[I]));
  end;
end;

{ A settings file edited by hand can give a command that works everywhere a key that types:
  it is left out, and then free for a reading command that lists it too. }
procedure TCommandsTest.EffectiveShortcutsDropTypingKeys;
var
  Map, Got: TShortcutMap;
  C: TCommand;
  CtrlF, K, ShiftK: Word;
begin
  for C := Low(TCommand) to High(TCommand) do
    Map[C] := DefaultShortcuts(C);
  AssertTrue(TextToShortcut('Ctrl+F', CtrlF));
  AssertTrue(TextToShortcut('K', K));
  AssertTrue(TextToShortcut('Shift+K', ShiftK));
  Map[cmFind] := [K, CtrlF, ShiftK, VK_DELETE];
  Map[cmExit] := [VK_SPACE];
  Map[cmNextPage] := [K, VK_SPACE];
  Map[cmCopy] := [ShiftK];
  Got := EffectiveShortcuts(Map);
  AssertEquals('find keeps what does not type', 'Ctrl+F', KeysText(Got[cmFind]));
  AssertEquals('exit has nothing left', '', KeysText(Got[cmExit]));
  AssertEquals('the page takes K and Space', 'K,Space', KeysText(Got[cmNextPage]));
  AssertEquals('and Shift+K', 'Shift+K', KeysText(Got[cmCopy]));
  AssertEquals('the map given is left alone', 'K,Ctrl+F,Shift+K,Del', KeysText(Map[cmFind]));
end;

{ Task 7: four global commands before the reading ones. }
procedure TCommandsTest.SpeechAndConversionCommands;
const
  Names: array[0..3] of string = ('speak', 'convertNone', 'convertSimplified',
    'convertTraditional');
  Commands: array[0..3] of TCommand = (cmSpeak, cmConvertNone, cmConvertSimplified,
    cmConvertTraditional);
var
  Map: TShortcutMap;
  C, Owner: TCommand;
  I: Integer;
begin
  for I := 0 to High(Names) do
  begin
    AssertEquals(Names[I], CommandKey(Commands[I]));
    AssertTrue(Names[I], CommandFromKey(Names[I], C));
    AssertTrue(Names[I] + ' reads back', C = Commands[I]);
    AssertFalse(Names[I] + ' is global', Commands[I] in ReadingCommands);
    AssertTrue(Names[I] + ' comes before the reading commands', Commands[I] < cmCopy);
  end;
  for C := Low(TCommand) to High(TCommand) do
    Map[C] := DefaultShortcuts(C);
  AssertTrue('F8 is someone''s', FindShortcutOwner(Map, VK_F1 + 7, Owner));
  AssertTrue('the speak command''s', Owner = cmSpeak);
  AssertTrue('and stays so in effect', SameShortcuts([VK_F1 + 7],
    EffectiveShortcuts(Map)[cmSpeak]));
  AssertTrue('the reading commands are where they were',
    ReadingCommands = [cmCopy .. cmSelectAll]);
end;

{ A settings file written before these commands lists keys for others only: the new commands
  get their default keys. }
procedure TCommandsTest.OldSettingsFileGetsTheNewDefaults;
var
  FileName: string;
  L: TStringList;
  S: TReaderSettings;
begin
  FileName := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('tyreader-commands-%d-%d.json', [GetProcessID, GetTickCount64]);
  L := TStringList.Create;
  try
    L.Text := '{"fontSize": 16, "shortcuts": {"find": ["Ctrl+K"], "autoTurn": ["F6"]}}';
    L.SaveToFile(FileName);
  finally
    L.Free;
  end;
  try
    LoadSettings(FileName, S);
    AssertEquals('the file was read', 16, S.FontSize);
    AssertEquals('Ctrl+K', ShortcutToText(S.Shortcuts[cmFind][0]));
    AssertTrue('speak has F8', SameShortcuts([VK_F1 + 7], S.Shortcuts[cmSpeak]));
    AssertEquals(0, Length(S.Shortcuts[cmConvertNone]));
    AssertEquals(0, Length(S.Shortcuts[cmConvertSimplified]));
    AssertEquals(0, Length(S.Shortcuts[cmConvertTraditional]));
  finally
    DeleteFile(FileName);
  end;
end;

{ Task 9: 关于 is a global command with no key of its own; a settings file without it gives it
  none. }
{ Ctrl+A is the default of a command newer than the settings file; whoever has it there keeps
  it, a command before it in the table or after. }
procedure TCommandsTest.ANewDefaultTakesNoKeyInUse;
var
  Map: TShortcutMap;
  C: TCommand;
  CtrlA: Word;
begin
  AssertTrue(TextToShortcut('Ctrl+A', CtrlA));
  for C in ReadingCommands do
    if C <> cmSelectAll then
    begin
      Map := Default(TShortcutMap);
      Map[cmSelectAll] := DefaultShortcuts(cmSelectAll);
      Map[C] := [CtrlA];
      AssertEquals(CommandKey(C), 'Ctrl+A', KeysText(EffectiveShortcuts(Map)[C]));
      AssertEquals('', KeysText(EffectiveShortcuts(Map)[cmSelectAll]));
    end;
end;

procedure TCommandsTest.AboutCommand;
var
  C: TCommand;
begin
  AssertEquals('about', CommandKey(cmAbout));
  AssertTrue(CommandFromKey('about', C));
  AssertTrue('reads back', C = cmAbout);
  AssertFalse('global', cmAbout in ReadingCommands);
  AssertTrue('before the reading commands', cmAbout < cmCopy);
  AssertEquals('no key by default', 0, Length(DefaultShortcuts(cmAbout)));
  AssertTrue('the reading commands are where they were',
    ReadingCommands = [cmCopy .. cmSelectAll]);
end;

{ Phase 3 Minor 10: a global command acts wherever the focus is, the find box included, so it
  gets none of the standard editing chords either; a reading command, whose keys act on the page
  only, may have them. }
procedure TCommandsTest.EditingChordsAreNoGlobalKeys;
const
  VK_C = VK_A + 2;  VK_V = VK_A + 21;  VK_X = VK_A + 23;  VK_Y = VK_A + 24;  VK_Z = VK_A + 25;
  Chords: array[0..16] of Word = (
    scCtrl or VK_A, scCtrl or VK_C, scCtrl or VK_V, scCtrl or VK_X, scCtrl or VK_Z,
    scCtrl or VK_Y, scCtrl or VK_INSERT, scCtrl or VK_LEFT, scCtrl or VK_RIGHT,
    scCtrl or scShift or VK_LEFT, scCtrl or scShift or VK_RIGHT, scCtrl or VK_BACK,
    scCtrl or VK_DELETE, scCtrl or VK_HOME, scCtrl or VK_END, scCtrl or scShift or VK_HOME,
    scCtrl or scShift or VK_END);
  Others: array[0..6] of Word = (
    scCtrl or (VK_A + 1), scCtrl or scShift or VK_C, scCtrl or scAlt or VK_V, scAlt or VK_LEFT,
    scCtrl or VK_UP, scAlt or VK_BACK, scCtrl or scShift or VK_DELETE);
var
  I: Integer;
  C: TCommand;
begin
  for I := 0 to High(Chords) do
    for C := Low(TCommand) to High(TCommand) do
      AssertEquals(CommandKey(C) + ': ' + ShortcutToText(Chords[I]), C in ReadingCommands,
        ShortcutAllowedFor(C, Chords[I]));
  for I := 0 to High(Others) do
    for C := Low(TCommand) to High(TCommand) do
      AssertTrue(CommandKey(C) + ': ' + ShortcutToText(Others[I]),
        ShortcutAllowedFor(C, Others[I]));
end;

{ Phase 3 Minor 11: the punctuation keys (US layout positions) and the numeric keypad have
  names the settings file can hold. }
procedure TCommandsTest.PunctuationAndKeypadHaveNames;
const
  Names: array[0..26] of string = ('Semicolon', 'Equals', 'Comma', 'Minus', 'Period', 'Slash',
    'Backquote', 'LBracket', 'Backslash', 'RBracket', 'Quote', 'Num0', 'Num1', 'Num2', 'Num3',
    'Num4', 'Num5', 'Num6', 'Num7', 'Num8', 'Num9', 'NumMul', 'NumAdd', 'NumSub', 'NumDecimal',
    'NumDiv', 'Ctrl+Shift+Comma');
  Keys: array[0..26] of Word = ($BA, $BB, $BC, $BD, $BE, $BF, $C0, $DB, $DC, $DD, $DE,
    $60, $61, $62, $63, $64, $65, $66, $67, $68, $69, $6A, $6B, $6D, $6E, $6F,
    scCtrl or scShift or $BC);
var
  I: Integer;
  V: Word;
begin
  for I := 0 to High(Names) do
  begin
    AssertEquals(Names[I], ShortcutToText(Keys[I]));
    AssertTrue(Names[I], TextToShortcut(Names[I], V));
    AssertEquals(Names[I], Keys[I], V);
    AssertTrue('any case: ' + Names[I], TextToShortcut(LowerCase(Names[I]), V));
    AssertEquals(Keys[I], V);
  end;
  AssertEquals('the keypad''s separator has none', '', ShortcutToText($6C));
  AssertFalse(TextToShortcut('Num10', V));
  AssertFalse(TextToShortcut('Num', V));
  AssertFalse(TextToShortcut(';', V));
end;

initialization
  RegisterTest(TCommandsTest);
end.
