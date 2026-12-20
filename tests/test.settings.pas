unit test.settings;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.paths, tyreader.jsonfile, tyreader.settings, tyreader.commands, test.support;

type
  TSettingsTest = class(TTestCase)
  private
    FDir, FFile: string;
    S, T: TReaderSettings;
    procedure WriteFixture(const AContent: string); overload;
    procedure WriteFixture(const AFileName, AContent: string); overload;
    function CountFiles(const ADir, AMask: string): Integer;
    function ReadBack(const AFileName: string): RawByteString;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Defaults;
    procedure RoundTrip;
    procedure MissingFileGivesDefaults;
    procedure CorruptFileIsSetAside;
    procedure TwoCorruptLoadsKeepBothBackups;
    procedure CorruptNameCollisionKeepsEarlierBackup;
    procedure NonObjectRootIsCorrupt;
    procedure PartialFileKeepsOtherDefaults;
    procedure OutOfRangeIsClamped;
    procedure WrongTypesFallBack;
    procedure SaveReplacesExistingFile;
    procedure SaveCreatesTheDirectory;
    procedure DataDirOverride;
    procedure UserDataDirIsNamedTyReader;
    procedure FileIsIndentedRawUtf8;
    procedure HugeNumberFallsBack;
    procedure SaveKeepsOldFileWhenReplaceFails;
    procedure NewFieldsRoundTripAndClamp;
    procedure OldShowScrollBarIsMigrated;
    procedure OnlyChangedShortcutsAreWritten;
    procedure UnknownShortcutEntriesAreDropped;
    procedure SchemeColorsArePinned;
    procedure HanConversionRoundTripsAndFallsBack;
    procedure SpeechFieldsRoundTripAndClamp;
    procedure TrayAndBossKeyFieldsRoundTrip;
    procedure BossKeyIsStoredAsText;
    procedure BossKeyNeedsCtrlAltOrMeta;
    procedure RestReminderFieldsRoundTripAndClamp;
    procedure RecoversFromBakWhenTargetMissing;
    procedure RecoversFromCompleteTmpWhenTargetMissing;
    procedure IgnoresBrokenTmpWhenTargetMissing;
    procedure UnreadableFileIsLeftAlone;
    procedure PrefersCompleteTmpOverBak;
    procedure BrokenTmpFallsBackToBak;
    procedure BakThatCannotBeRestoredIsUnreadable;
    procedure TmpThatCannotBeReadIsUnreadable;
    procedure ByteOrderMarkIsSkipped;
    procedure SidebarFieldsRoundTripAndClamp;
    procedure LockIsExclusive;
    procedure LockTimesOut;
    procedure LockCreatesTheDirectory;
    procedure TextSaveReplacesTheFile;
    procedure TextSaveLeavesOtherFilesAlone;
    procedure TextSaveNeedsTheFolder;
  end;

implementation

procedure RemoveTree(const ADir: string);
var
  SR: TSearchRec;
  Base: string;
begin
  Base := IncludeTrailingPathDelimiter(ADir);
  if FindFirst(Base + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then
        Continue;
      if (SR.Attr and faDirectory) <> 0 then
        RemoveTree(Base + SR.Name)
      else
        DeleteFile(Base + SR.Name);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  RemoveDir(Base);
end;

procedure TSettingsTest.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tyreader-test-' +
    IntToStr(GetProcessID) + '-' + IntToStr(GetTickCount64) + PathDelim;
  ForceDirectories(FDir);
  FFile := FDir + 'settings.json';
end;

procedure TSettingsTest.TearDown;
begin
  OverrideDataDir(TestDataRoot);
  RemoveTree(FDir);
end;

procedure TSettingsTest.WriteFixture(const AContent: string);
begin
  WriteFixture(FFile, AContent);
end;

procedure TSettingsTest.WriteFixture(const AFileName, AContent: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFileName, fmCreate);
  try
    if AContent <> '' then
      F.WriteBuffer(AContent[1], Length(AContent));
  finally
    F.Free;
  end;
end;

function TSettingsTest.ReadBack(const AFileName: string): RawByteString;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Length(Result) > 0 then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

function TSettingsTest.CountFiles(const ADir, AMask: string): Integer;
var
  SR: TSearchRec;
begin
  Result := 0;
  if FindFirst(IncludeTrailingPathDelimiter(ADir) + AMask, faAnyFile, SR) = 0 then
  try
    repeat
      Inc(Result);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

procedure TSettingsTest.Defaults;
begin
  S := DefaultSettings;
  AssertEquals('default', S.ThemeName);   AssertEquals('light', S.ThemeMode);
  AssertEquals('', S.FontName);           AssertEquals(14, S.FontSize);
  AssertEquals(150, S.LineSpacingPct);    AssertEquals(8, S.ParaSpacing);
  AssertEquals(2, S.IndentChars);         AssertEquals(0, S.LetterSpacing);
  AssertEquals(32, S.MarginLeft);         AssertEquals(24, S.MarginTop);
  AssertEquals(3, S.WheelLines);
  AssertEquals('auto', S.ScrollBarMode);  AssertTrue(S.RestoreLastBook);
end;

procedure TSettingsTest.RoundTrip;
begin
  S := DefaultSettings;  S.FontName := '宋体';  S.FontSize := 18;  S.ThemeMode := 'dark';
  S.ScrollBarMode := 'hidden';  S.WindowWidth := 1200;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('宋体', T.FontName);  AssertEquals(18, T.FontSize);  AssertEquals('dark', T.ThemeMode);
  AssertEquals('hidden', T.ScrollBarMode);  AssertEquals(1200, T.WindowWidth);
  AssertFalse('no temp file left', FileExists(FFile + '.tmp'));
end;

procedure TSettingsTest.MissingFileGivesDefaults;
begin
  AssertTrue(LoadSettings(FDir + 'none.json', S) = jlMissing);
  AssertEquals(14, S.FontSize);
end;

procedure TSettingsTest.CorruptFileIsSetAside;
begin
  WriteFixture('{"fontSize": 1');
  AssertTrue(LoadSettings(FFile, S) = jlCorrupt);
  AssertEquals(14, S.FontSize);
  AssertFalse(FileExists(FFile));
  AssertEquals(1, CountFiles(FDir, 'settings.json.corrupt-*'));
end;

procedure TSettingsTest.TwoCorruptLoadsKeepBothBackups;
begin
  WriteFixture('{"fontSize": 1');
  AssertTrue(LoadSettings(FFile, S) = jlCorrupt);
  WriteFixture('{"fontSize": 2');
  AssertTrue(LoadSettings(FFile, S) = jlCorrupt);
  AssertEquals(2, CountFiles(FDir, 'settings.json.corrupt-*'));
end;

procedure TSettingsTest.CorruptNameCollisionKeepsEarlierBackup;
var
  Now0: TDateTime;
begin
  Now0 := Now;
  WriteFixture(FFile + '.corrupt-' + FormatDateTime('yyyymmdd-hhnnss', Now0), 'old1');
  WriteFixture(FFile + '.corrupt-' + FormatDateTime('yyyymmdd-hhnnss', Now0 + 1 / 86400), 'old2');
  WriteFixture('{"fontSize": 1');
  AssertTrue(LoadSettings(FFile, S) = jlCorrupt);
  AssertFalse(FileExists(FFile));
  AssertEquals(3, CountFiles(FDir, 'settings.json.corrupt-*'));
end;

procedure TSettingsTest.NonObjectRootIsCorrupt;
begin
  WriteFixture('[1,2]');
  AssertTrue(LoadSettings(FFile, S) = jlCorrupt);
  AssertEquals(14, S.FontSize);
end;

procedure TSettingsTest.PartialFileKeepsOtherDefaults;
begin
  WriteFixture('{"fontSize": 20}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(20, S.FontSize);  AssertEquals(150, S.LineSpacingPct);
end;

procedure TSettingsTest.OutOfRangeIsClamped;
begin
  WriteFixture('{"fontSize": 500, "lineSpacingPct": 5, "wheelLines": 0, "themeMode": "purple", "fontSize2": 1}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(72, S.FontSize);  AssertEquals(100, S.LineSpacingPct);
  AssertEquals(1, S.WheelLines); AssertEquals('light', S.ThemeMode);
end;

procedure TSettingsTest.WrongTypesFallBack;
begin
  WriteFixture('{"fontSize": "big", "showScrollBar": 3}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(14, S.FontSize);
  AssertEquals('auto', S.ScrollBarMode);
end;

procedure TSettingsTest.SaveReplacesExistingFile;
begin
  S := DefaultSettings;
  SaveSettings(FFile, S);
  S.FontSize := 30;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals(30, T.FontSize);
  AssertFalse(FileExists(FFile + '.tmp'));
end;

procedure TSettingsTest.SaveCreatesTheDirectory;
begin
  SaveSettings(FDir + 'deep' + PathDelim + 'settings.json', DefaultSettings);
  AssertTrue(FileExists(FDir + 'deep' + PathDelim + 'settings.json'));
end;

procedure TSettingsTest.DataDirOverride;
begin
  OverrideDataDir(ExcludeTrailingPathDelimiter(FDir));
  try
    AssertEquals(FDir + 'settings.json', SettingsFileName);
    AssertEquals(FDir + 'library.json', LibraryFileName);
  finally
    OverrideDataDir(TestDataRoot);
  end;
end;

{ Checked without creating the real per-user directory: only ResolveDataDir runs while the
  override is empty, never DataDir. }
procedure TSettingsTest.UserDataDirIsNamedTyReader;
var
  Dir: string;
begin
  OverrideDataDir('');
  try
    AssertFalse('no portable folder next to the test program',
      DirectoryExists(ExtractFilePath(ParamStr(0)) + 'data'));
    Dir := ResolveDataDir;
    AssertEquals('named after the program, not its file (' + Dir + ')',
      PathDelim + 'TyReader' + PathDelim, Copy(Dir, Length(Dir) - 9, 10));
    OverrideDataDir(ExcludeTrailingPathDelimiter(FDir));
    AssertEquals('the override wins', FDir, ResolveDataDir);
  finally
    OverrideDataDir(TestDataRoot);
  end;
end;

procedure TSettingsTest.FileIsIndentedRawUtf8;
var
  F: TFileStream;
  Raw: RawByteString;
begin
  S := DefaultSettings;  S.FontName := '宋体';
  Raw := '';
  SaveSettings(FFile, S);
  F := TFileStream.Create(FFile, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Raw, F.Size);
    F.ReadBuffer(Raw[1], Length(Raw));
  finally
    F.Free;
  end;
  AssertTrue('raw UTF-8 bytes', Pos(#$E5#$AE#$8B#$E4#$BD#$93, Raw) > 0);
  AssertEquals('no \u escapes', 0, Pos('\u', Raw));
  AssertTrue('indented', (Pos(#10'  ', Raw) > 0) or (Pos(#13#10'  ', Raw) > 0));
end;

procedure TSettingsTest.HugeNumberFallsBack;
begin
  WriteFixture('{"fontSize": 1e30, "lineSpacingPct": 200}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(14, S.FontSize);
  AssertEquals(200, S.LineSpacingPct);
end;

procedure TSettingsTest.SaveKeepsOldFileWhenReplaceFails;
var
  Raised: Boolean;
begin
  S := DefaultSettings;  S.FontSize := 18;
  SaveSettings(FFile, S);
  ForceDirectories(FFile + '.bak');
  WriteFixture(FFile + '.bak' + PathDelim + 'x.txt', 'x');
  S.FontSize := 30;
  Raised := False;
  try
    SaveSettings(FFile, S);
  except
    on Exception do
      Raised := True;
  end;
  AssertTrue('save raised', Raised);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertTrue('data kept', (T.FontSize = 18) or (T.FontSize = 30));
end;

procedure TSettingsTest.RecoversFromBakWhenTargetMissing;
begin
  WriteFixture(FFile + '.bak', '{"fontSize": 21}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(21, S.FontSize);
  AssertTrue(FileExists(FFile));
  AssertFalse(FileExists(FFile + '.bak'));
end;

procedure TSettingsTest.RecoversFromCompleteTmpWhenTargetMissing;
begin
  WriteFixture(FFile + '.tmp', '{"fontSize": 22}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(22, S.FontSize);
  AssertTrue(FileExists(FFile));
  AssertFalse(FileExists(FFile + '.tmp'));
end;

procedure TSettingsTest.IgnoresBrokenTmpWhenTargetMissing;
begin
  WriteFixture(FFile + '.tmp', '{"fontSize": 2');
  AssertTrue(LoadSettings(FFile, S) = jlMissing);
  AssertEquals(14, S.FontSize);
  AssertFalse(FileExists(FFile + '.tmp'));
end;

{ The save died between its two renames: the .tmp is the newer, complete data. }
procedure TSettingsTest.PrefersCompleteTmpOverBak;
begin
  WriteFixture(FFile + '.bak', '{"fontSize": 21}');
  WriteFixture(FFile + '.tmp', '{"fontSize": 22}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals('the newer data', 22, S.FontSize);
  AssertFalse('no .tmp left', FileExists(FFile + '.tmp'));
  AssertFalse('the older copy is gone', FileExists(FFile + '.bak'));
end;

procedure TSettingsTest.BrokenTmpFallsBackToBak;
begin
  WriteFixture(FFile + '.bak', '{"fontSize": 21}');
  WriteFixture(FFile + '.tmp', '{"fontSize": 2');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(21, S.FontSize);
  AssertFalse(FileExists(FFile + '.tmp'));
end;

{ A backup that cannot be put in place now must not look like a missing file: the next
  save would otherwise delete the only good copy. }
procedure TSettingsTest.BakThatCannotBeRestoredIsUnreadable;
var
  Lock: TFileStream;
begin
  WriteFixture(FFile + '.bak', '{"fontSize": 21}');
  Lock := TFileStream.Create(FFile + '.bak', fmOpenReadWrite or fmShareExclusive);
  try
    if RenameFile(FFile + '.bak', FFile + '.probe') then
    begin
      RenameFile(FFile + '.probe', FFile + '.bak');
      Exit;   // this platform renames an open file: nothing to test
    end;
    AssertTrue('unreadable', LoadSettings(FFile, S) = jlUnreadable);
  finally
    Lock.Free;
  end;
  AssertTrue('the backup is kept', FileExists(FFile + '.bak'));
  AssertTrue('restored once it can be', LoadSettings(FFile, S) = jlOk);
  AssertEquals(21, S.FontSize);
end;

procedure TSettingsTest.TmpThatCannotBeReadIsUnreadable;
var
  Lock: TFileStream;
begin
  WriteFixture(FFile + '.tmp', '{"fontSize": 22}');
  Lock := TFileStream.Create(FFile + '.tmp', fmOpenReadWrite or fmShareExclusive);
  try
    if RenameFile(FFile + '.tmp', FFile + '.probe') then
    begin
      RenameFile(FFile + '.probe', FFile + '.tmp');
      Exit;   // this platform does not enforce the lock: nothing to test
    end;
    AssertTrue('unreadable', LoadSettings(FFile, S) = jlUnreadable);
  finally
    Lock.Free;
  end;
  AssertTrue('the .tmp is kept', FileExists(FFile + '.tmp'));
end;

procedure TSettingsTest.ByteOrderMarkIsSkipped;
begin
  WriteFixture(#$EF#$BB#$BF'{"fontSize": 19}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(19, S.FontSize);
  AssertEquals('not set aside', 0, CountFiles(FDir, 'settings.json.corrupt-*'));
end;

procedure TSettingsTest.SidebarFieldsRoundTripAndClamp;
begin
  S := DefaultSettings;
  AssertTrue('shown by default', S.SidebarVisible);
  AssertEquals(260, S.SidebarWidth);
  AssertEquals(0, S.SidebarTab);
  S.SidebarVisible := False;  S.SidebarWidth := 320;  S.SidebarTab := 2;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertFalse(T.SidebarVisible);
  AssertEquals(320, T.SidebarWidth);
  AssertEquals(2, T.SidebarTab);
  WriteFixture('{"sidebarWidth": 100, "sidebarTab": 7}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('narrower than the floor', 180, T.SidebarWidth);
  AssertEquals('a tab there is not is the first', 0, T.SidebarTab);
  WriteFixture('{"sidebarWidth": 900, "sidebarTab": -1}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('wider than the ceiling', 600, T.SidebarWidth);
  AssertEquals(0, T.SidebarTab);
end;

procedure TSettingsTest.UnreadableFileIsLeftAlone;
var
  Lock: TFileStream;
  R: TJsonLoadResult;
begin
  WriteFixture('{"fontSize": 20}');
  Lock := TFileStream.Create(FFile, fmOpenReadWrite or fmShareExclusive);
  try
    R := LoadSettings(FFile, S);
    AssertTrue('never corrupt', R <> jlCorrupt);
    AssertTrue('unreadable or ok', R in [jlUnreadable, jlOk]);
    AssertEquals(0, CountFiles(FDir, 'settings.json.corrupt-*'));
  finally
    Lock.Free;
  end;
  AssertTrue(FileExists(FFile));
end;

procedure TSettingsTest.LockIsExclusive;
var
  First, Second: TFileLock;
begin
  AssertTrue('got', TFileLock.Acquire(FFile, 100, First));
  try
    AssertTrue('the lock file', FileExists(FFile + '.lock'));
    AssertFalse('held', TFileLock.Acquire(FFile, 100, Second));
    AssertNull('none given', Second);
  finally
    First.Free;
  end;
  AssertTrue('got once released', TFileLock.Acquire(FFile, 100, Second));
  Second.Free;
  AssertTrue('the lock file stays', FileExists(FFile + '.lock'));
end;

procedure TSettingsTest.LockTimesOut;
var
  First, Second: TFileLock;
  Start, Took: QWord;
begin
  AssertTrue('got', TFileLock.Acquire(FFile, 100, First));
  try
    Start := GetTickCount64;
    AssertFalse('held', TFileLock.Acquire(FFile, 200, Second));
    Took := GetTickCount64 - Start;
  finally
    First.Free;
  end;
  AssertTrue('waited (' + IntToStr(Took) + ' ms)', Took >= 150);
  AssertTrue('gave up (' + IntToStr(Took) + ' ms)', Took <= 600);
end;

{ As a save does: the first save into a data directory deleted meanwhile still gets it. }
procedure TSettingsTest.LockCreatesTheDirectory;
var
  Lock: TFileLock;
begin
  AssertTrue(TFileLock.Acquire(FDir + 'deep' + PathDelim + 'library.json', 100, Lock));
  Lock.Free;
  AssertTrue(FileExists(FDir + 'deep' + PathDelim + 'library.json.lock'));
end;

{ Phase-3 Task 9: the save of a book as text. }
procedure TSettingsTest.TextSaveReplacesTheFile;
var
  Target: string;
begin
  Target := FDir + 'book.txt';
  WriteFixture(Target, 'old text');
  SaveTextAtomic(Target, 'new'#13#10'text');
  AssertEquals('the bytes as given', 'new'#13#10'text', ReadBack(Target));
  AssertEquals('nothing left beside it', 1, CountFiles(FDir, 'book.txt*'));
  SaveTextAtomic(FDir + 'fresh.txt', '');
  AssertTrue('a new file, empty', FileExists(FDir + 'fresh.txt'));
  AssertEquals('', ReadBack(FDir + 'fresh.txt'));
end;

{ A book's folder is the user's: files of theirs named like the save's own are not its own. }
procedure TSettingsTest.TextSaveLeavesOtherFilesAlone;
var
  Target: string;
begin
  Target := FDir + 'book.txt';
  WriteFixture(Target, 'old text');
  WriteFixture(Target + '.bak', 'my backup');
  WriteFixture(Target + '.tmp', 'my notes');
  ForceDirectories(Target + '.bak-1');
  SaveTextAtomic(Target, 'new text');
  AssertEquals('new text', ReadBack(Target));
  AssertEquals('the user''s .bak', 'my backup', ReadBack(Target + '.bak'));
  AssertEquals('the user''s .tmp', 'my notes', ReadBack(Target + '.tmp'));
  AssertTrue('the user''s folder', DirectoryExists(Target + '.bak-1'));
  AssertEquals('nothing of the save''s own left', 4, CountFiles(FDir, 'book.txt*'));
end;

procedure TSettingsTest.TextSaveNeedsTheFolder;
var
  Raised: Boolean;
begin
  Raised := False;
  try
    SaveTextAtomic(FDir + 'missing' + PathDelim + 'book.txt', 'text');
  except
    on Exception do
      Raised := True;
  end;
  AssertTrue('a folder that is not there fails the save', Raised);
  AssertFalse('and is not made', DirectoryExists(FDir + 'missing'));
end;

procedure TSettingsTest.NewFieldsRoundTripAndClamp;
begin
  S := DefaultSettings;
  AssertEquals('theme', S.ReadingScheme);
  AssertEquals('#F4ECD8', S.SchemeBackColor);  AssertEquals('#3A3226', S.SchemeTextColor);
  AssertEquals('', S.BackgroundImage);         AssertEquals('stretch', S.BackgroundMode);
  AssertEquals('auto', S.ScrollBarMode);       AssertTrue(S.ClickToTurn);
  AssertEquals('scroll', S.AutoTurnMode);      AssertEquals(4, S.AutoLineSeconds);
  AssertEquals(40, S.AutoPageSeconds);         AssertEquals(10, S.AutoScrollSpeed);
  S.ReadingScheme := 'custom';  S.SchemeBackColor := '#112233';  S.SchemeTextColor := '#AABBCC';
  S.BackgroundImage := 'C:\pics\bg.png';  S.BackgroundMode := 'tile';
  S.ScrollBarMode := 'always';  S.ClickToTurn := False;  S.AutoTurnMode := 'page';
  S.AutoLineSeconds := 7;  S.AutoPageSeconds := 90;  S.AutoScrollSpeed := 25;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('custom', T.ReadingScheme);
  AssertEquals('#112233', T.SchemeBackColor);  AssertEquals('#AABBCC', T.SchemeTextColor);
  AssertEquals('C:\pics\bg.png', T.BackgroundImage);  AssertEquals('tile', T.BackgroundMode);
  AssertEquals('always', T.ScrollBarMode);  AssertFalse(T.ClickToTurn);
  AssertEquals('page', T.AutoTurnMode);
  AssertEquals(7, T.AutoLineSeconds);  AssertEquals(90, T.AutoPageSeconds);
  AssertEquals(25, T.AutoScrollSpeed);
  // colours are kept upper case
  WriteFixture('{"schemeBackColor": "#abcdef", "schemeTextColor": "#0a0B0c"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('#ABCDEF', T.SchemeBackColor);  AssertEquals('#0A0B0C', T.SchemeTextColor);
  // out of range or unknown
  WriteFixture('{"readingScheme": "neon", "schemeBackColor": "red", "schemeTextColor": "#12345",' +
    '"backgroundMode": "zoom", "scrollBarMode": "sometimes", "autoTurnMode": "fast",' +
    '"autoLineSeconds": 0, "autoPageSeconds": 9999, "autoScrollSpeed": 100}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('theme', T.ReadingScheme);
  AssertEquals('#F4ECD8', T.SchemeBackColor);  AssertEquals('#3A3226', T.SchemeTextColor);
  AssertEquals('stretch', T.BackgroundMode);   AssertEquals('auto', T.ScrollBarMode);
  AssertEquals('scroll', T.AutoTurnMode);
  AssertEquals(1, T.AutoLineSeconds);  AssertEquals(600, T.AutoPageSeconds);
  AssertEquals(60, T.AutoScrollSpeed);
  WriteFixture('{"autoLineSeconds": 99, "autoPageSeconds": 1, "autoScrollSpeed": -3}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals(60, T.AutoLineSeconds);  AssertEquals(5, T.AutoPageSeconds);
  AssertEquals(1, T.AutoScrollSpeed);
end;

procedure TSettingsTest.OldShowScrollBarIsMigrated;
begin
  WriteFixture('{"showScrollBar": false}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals('hidden', S.ScrollBarMode);
  WriteFixture('{"showScrollBar": true}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals('auto', S.ScrollBarMode);
  WriteFixture('{"showScrollBar": false, "scrollBarMode": "always"}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals('the new key wins', 'always', S.ScrollBarMode);
end;

procedure TSettingsTest.OnlyChangedShortcutsAreWritten;
var
  Raw: string;
  L: TStringList;
begin
  S := DefaultSettings;
  SaveSettings(FFile, S);
  L := TStringList.Create;
  try
    L.LoadFromFile(FFile);
    Raw := L.Text;
  finally
    L.Free;
  end;
  AssertTrue('no shortcuts when all default', Pos('nextPage', Raw) = 0);
  SetLength(S.Shortcuts[cmNextPage], 1);
  S.Shortcuts[cmNextPage][0] := 34;
  SetLength(S.Shortcuts[cmAutoTurn], 0);
  SaveSettings(FFile, S);
  L := TStringList.Create;
  try
    L.LoadFromFile(FFile);
    Raw := L.Text;
  finally
    L.Free;
  end;
  AssertTrue(Raw, Pos('"nextPage"', Raw) > 0);
  AssertTrue(Raw, Pos('"autoTurn"', Raw) > 0);
  AssertTrue(Raw, Pos('"prevPage"', Raw) = 0);
  AssertTrue(Raw, Pos('"open"', Raw) = 0);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals(1, Length(T.Shortcuts[cmNextPage]));
  AssertEquals(34, T.Shortcuts[cmNextPage][0]);
  AssertEquals('autoTurn stays empty', 0, Length(T.Shortcuts[cmAutoTurn]));
  AssertEquals(2, Length(T.Shortcuts[cmFullScreen]));
  AssertEquals(Length(DefaultShortcuts(cmPrevPage)), Length(T.Shortcuts[cmPrevPage]));
end;

procedure TSettingsTest.UnknownShortcutEntriesAreDropped;
begin
  WriteFixture('{"shortcuts": {"foo": ["F1"], "find": ["Ctrl+"], "open": ["Ctrl+Q", "Bad", 5]}}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(Length(DefaultShortcuts(cmFind)), Length(S.Shortcuts[cmFind]));
  AssertEquals(1, Length(S.Shortcuts[cmFind]));
  AssertEquals('Ctrl+F', ShortcutToText(S.Shortcuts[cmFind][0]));
  AssertEquals(1, Length(S.Shortcuts[cmOpen]));
  AssertEquals('Ctrl+Q', ShortcutToText(S.Shortcuts[cmOpen][0]));
  WriteFixture('{"shortcuts": 5}');
  AssertTrue(LoadSettings(FFile, S) = jlOk);
  AssertEquals(1, Length(S.Shortcuts[cmFind]));
end;

procedure TSettingsTest.SchemeColorsArePinned;
var
  B, X: Cardinal;
begin
  AssertTrue(SchemeColors('paper', B, X));
  AssertEquals($FFF4ECD8, B);  AssertEquals($FF3A3226, X);
  AssertTrue(SchemeColors('green', B, X));
  AssertEquals($FFCCE8CF, B);  AssertEquals($FF1F3A24, X);
  AssertTrue(SchemeColors('night', B, X));
  AssertEquals($FF1B1D22, B);  AssertEquals($FF9DA3AE, X);
  AssertFalse(SchemeColors('theme', B, X));
  AssertFalse(SchemeColors('custom', B, X));
  AssertFalse(SchemeColors('', B, X));
end;

procedure TSettingsTest.HanConversionRoundTripsAndFallsBack;
const
  // a typed array: an inline ['simplified', ...] cuts every item to the first one's length
  Keys: array[0..2] of string = ('simplified', 'traditional', 'none');
var
  V: string;
begin
  S := DefaultSettings;
  AssertEquals('none', S.HanConversion);
  for V in Keys do
  begin
    S.HanConversion := V;
    SaveSettings(FFile, S);
    AssertTrue(LoadSettings(FFile, T) = jlOk);
    AssertEquals(V, T.HanConversion);
  end;
  WriteFixture('{"hanConversion": "Traditional"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('unknown: none', 'none', T.HanConversion);
  WriteFixture('{"hanConversion": 2}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('wrong type: none', 'none', T.HanConversion);
  WriteFixture('{}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('missing: none', 'none', T.HanConversion);
end;

procedure TSettingsTest.SpeechFieldsRoundTripAndClamp;
begin
  S := DefaultSettings;
  AssertEquals('default voice', '', S.SpeechVoice);
  AssertEquals(0, S.SpeechRate);
  AssertEquals(100, S.SpeechVolume);
  S.SpeechVoice := 'Microsoft Huihui Desktop - Chinese (Simplified)';
  S.SpeechRate := -7;
  S.SpeechVolume := 35;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('Microsoft Huihui Desktop - Chinese (Simplified)', T.SpeechVoice);
  AssertEquals(-7, T.SpeechRate);
  AssertEquals(35, T.SpeechVolume);
  WriteFixture('{"speechRate": 50, "speechVolume": 150}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals(10, T.SpeechRate);
  AssertEquals(100, T.SpeechVolume);
  WriteFixture('{"speechRate": -50, "speechVolume": -5}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals(-10, T.SpeechRate);
  AssertEquals(0, T.SpeechVolume);
  WriteFixture('{"speechVoice": 3, "speechRate": "fast", "speechVolume": true}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('wrong type: default voice', '', T.SpeechVoice);
  AssertEquals('wrong type: normal rate', 0, T.SpeechRate);
  AssertEquals('wrong type: full volume', 100, T.SpeechVolume);
end;

procedure TSettingsTest.TrayAndBossKeyFieldsRoundTrip;
const
  CtrlQ = scCtrl or (VK_A + 16);
  CtrlAltB = scCtrl or scAlt or (VK_A + 1);
begin
  S := DefaultSettings;
  AssertFalse('no tray icon by default', S.ShowTrayIcon);
  AssertFalse('closing exits by default', S.CloseToTray);
  AssertFalse('no boss key by default', S.BossKeyEnabled);
  AssertEquals('Ctrl+Q', ShortcutToText(S.BossKey));
  AssertEquals(CtrlQ, S.BossKey);
  S.ShowTrayIcon := True;
  S.CloseToTray := True;
  S.BossKeyEnabled := True;
  S.BossKey := CtrlAltB;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertTrue(T.ShowTrayIcon);
  AssertTrue(T.CloseToTray);
  AssertTrue(T.BossKeyEnabled);
  AssertEquals(CtrlAltB, T.BossKey);
  S.ShowTrayIcon := False;
  S.CloseToTray := False;
  S.BossKeyEnabled := False;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertFalse(T.ShowTrayIcon);
  AssertFalse(T.CloseToTray);
  AssertFalse(T.BossKeyEnabled);
  WriteFixture('{"showTrayIcon": "yes", "closeToTray": 1, "bossKeyEnabled": null}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertFalse('wrong type: off', T.ShowTrayIcon);
  AssertFalse(T.CloseToTray);
  AssertFalse(T.BossKeyEnabled);
end;

{ Task 9: the rest reminder, off by default, every 1..8 hours. }
procedure TSettingsTest.RestReminderFieldsRoundTripAndClamp;
begin
  S := DefaultSettings;
  AssertFalse('off by default', S.RestReminder);
  AssertEquals('every hour by default', 1, S.RestHours);
  S.RestReminder := True;
  S.RestHours := 5;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertTrue(T.RestReminder);
  AssertEquals(5, T.RestHours);
  WriteFixture('{"restReminder": true, "restHours": 0}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertTrue(T.RestReminder);
  AssertEquals('at least an hour', 1, T.RestHours);
  WriteFixture('{"restHours": 20}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertFalse(T.RestReminder);
  AssertEquals('at most eight', 8, T.RestHours);
  WriteFixture('{"restReminder": "yes", "restHours": "two"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertFalse('wrong type: off', T.RestReminder);
  AssertEquals('wrong type: the default', 1, T.RestHours);
end;

procedure TSettingsTest.BossKeyIsStoredAsText;
begin
  S := DefaultSettings;
  S.BossKey := scCtrl or scShift or (VK_F1 + 11);
  SaveSettings(FFile, S);
  AssertTrue('the file has the key', Pos('"bossKey"', string(ReadBack(FFile))) > 0);
  AssertTrue('by its name', Pos('"Ctrl+Shift+F12"', string(ReadBack(FFile))) > 0);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals(scCtrl or scShift or (VK_F1 + 11), T.BossKey);
  WriteFixture('{"bossKey": "alt+meta+h"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('read as the shortcuts are', 'Alt+Meta+H', ShortcutToText(T.BossKey));
  WriteFixture('{"bossKey": "Ctrl+Nonsense"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('unknown: the default', 'Ctrl+Q', ShortcutToText(T.BossKey));
  WriteFixture('{"bossKey": 81}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('wrong type: the default', 'Ctrl+Q', ShortcutToText(T.BossKey));
end;

{ A key that works in every program must not be one that types: it needs Ctrl, Alt or Meta
  (the Windows key). One without, read from the file, is the default. }
procedure TSettingsTest.BossKeyNeedsCtrlAltOrMeta;
begin
  AssertTrue(BossKeyAllowed(scCtrl or (VK_A + 16)));
  AssertTrue(BossKeyAllowed(scAlt or (VK_A + 1)));
  AssertTrue(BossKeyAllowed(scMeta or (VK_A + 7)));
  AssertTrue(BossKeyAllowed(scCtrl or scShift or VK_SPACE));
  AssertTrue(BossKeyAllowed(scAlt or (VK_F1 + 11)));
  AssertFalse('a letter alone', BossKeyAllowed(VK_A + 16));
  AssertFalse('Shift and a letter', BossKeyAllowed(scShift or (VK_A + 16)));
  AssertFalse('a function key alone', BossKeyAllowed(VK_F1 + 11));
  AssertFalse('Shift and a function key', BossKeyAllowed(scShift or (VK_F1 + 11)));
  AssertFalse('Space alone', BossKeyAllowed(VK_SPACE));
  AssertFalse('no key', BossKeyAllowed(0));
  AssertFalse('modifiers without a key', BossKeyAllowed(scCtrl or scAlt));
  // the keypad's separator; Ctrl+; ($BA) has a name since phase 4
  AssertFalse('a key the file cannot name', BossKeyAllowed(scCtrl or $6C));
  // review M1: the editing chords global commands are refused (IsEditingChord), which the boss
  // key would take from every program
  AssertFalse('Ctrl+V pastes', BossKeyAllowed(scCtrl or (VK_A + 21)));
  AssertFalse('Ctrl+Z undoes', BossKeyAllowed(scCtrl or (VK_A + 25)));
  AssertFalse('Ctrl+A selects all', BossKeyAllowed(scCtrl or VK_A));
  AssertFalse('Ctrl+Ins copies', BossKeyAllowed(scCtrl or VK_INSERT));
  AssertTrue('Ctrl+Q is no editing chord', BossKeyAllowed(scCtrl or (VK_A + 16)));
  WriteFixture('{"bossKey": "Ctrl+V"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('an editing chord: the default', 'Ctrl+Q', ShortcutToText(T.BossKey));
  WriteFixture('{"bossKey": "Q"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('a letter alone: the default', 'Ctrl+Q', ShortcutToText(T.BossKey));
  WriteFixture('{"bossKey": "Shift+F5"}');
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('Shift alone: the default', 'Ctrl+Q', ShortcutToText(T.BossKey));
end;

initialization
  RegisterTest(TSettingsTest);
end.
