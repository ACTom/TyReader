unit test.settings;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.paths, tyreader.jsonfile, tyreader.settings;

type
  TSettingsTest = class(TTestCase)
  private
    FDir, FFile: string;
    S, T: TReaderSettings;
    procedure WriteFixture(const AContent: string);
    function CountFiles(const ADir, AMask: string): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Defaults;
    procedure RoundTrip;
    procedure MissingFileGivesDefaults;
    procedure CorruptFileIsSetAside;
    procedure TwoCorruptLoadsKeepBothBackups;
    procedure NonObjectRootIsCorrupt;
    procedure PartialFileKeepsOtherDefaults;
    procedure OutOfRangeIsClamped;
    procedure WrongTypesFallBack;
    procedure SaveReplacesExistingFile;
    procedure SaveCreatesTheDirectory;
    procedure DataDirOverride;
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
  OverrideDataDir('');
  RemoveTree(FDir);
end;

procedure TSettingsTest.WriteFixture(const AContent: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(FFile, fmCreate);
  try
    if AContent <> '' then
      F.WriteBuffer(AContent[1], Length(AContent));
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
  AssertTrue(S.ShowScrollBar);            AssertTrue(S.RestoreLastBook);
end;

procedure TSettingsTest.RoundTrip;
begin
  S := DefaultSettings;  S.FontName := '宋体';  S.FontSize := 18;  S.ThemeMode := 'dark';
  S.ShowScrollBar := False;  S.WindowWidth := 1200;
  SaveSettings(FFile, S);
  AssertTrue(LoadSettings(FFile, T) = jlOk);
  AssertEquals('宋体', T.FontName);  AssertEquals(18, T.FontSize);  AssertEquals('dark', T.ThemeMode);
  AssertFalse(T.ShowScrollBar);      AssertEquals(1200, T.WindowWidth);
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
  AssertTrue(S.ShowScrollBar);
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
  AssertEquals(FDir + 'settings.json', SettingsFileName);
  AssertEquals(FDir + 'library.json', LibraryFileName);
  OverrideDataDir('');
end;

initialization
  RegisterTest(TSettingsTest);
end.
