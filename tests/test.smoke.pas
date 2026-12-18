unit test.smoke;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.mainform;

type
  TSmokeTest = class(TTestCase)
  published
    procedure MainFormStreams;
  end;

implementation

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
