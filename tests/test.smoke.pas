unit test.smoke;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyControls.Controller,
  tyreader.paths, tyreader.mainform;

type
  TSmokeTest = class(TTestCase)
  private
    FDir: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure MainFormStreams;
  end;

implementation

procedure TSmokeTest.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('tyreader-smoke-%d-%d', [GetProcessID, GetTickCount64]);
  ForceDirectories(FDir);
  OverrideDataDir(FDir);
end;

procedure TSmokeTest.TearDown;
var
  Info: TSearchRec;
  Dir: string;
begin
  OverrideDataDir('');
  TyDefaultController.Mode := 'light';   // the form drives the global controller
  Dir := IncludeTrailingPathDelimiter(FDir);
  if FindFirst(Dir + '*', faAnyFile and not faDirectory, Info) = 0 then
  try
    repeat
      DeleteFile(Dir + Info.Name);
    until FindNext(Info) <> 0;
  finally
    FindClose(Info);
  end;
  RemoveDir(FDir);
end;

procedure TSmokeTest.MainFormStreams;
var F: TMainForm;
begin
  F := TMainForm.Create(nil);
  try
    AssertNotNull('title bar is associated', F.TitleBar);
    AssertEquals('TyReader', F.Caption);
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TSmokeTest);
end.
