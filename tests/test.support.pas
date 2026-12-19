unit test.support;

{$mode objfpc}{$H+}

interface

{ The run's own data directory, <temp>\tyreader-tests-<pid>\, with a trailing PathDelim;
  created on the first call. The runner points DataDir at it before any test runs, and a
  test that points DataDir elsewhere puts it back, so no test reaches the user's real data
  directory. }
function TestDataRoot: string;

implementation

uses
  SysUtils;

var
  GRoot: string = '';

function TestDataRoot: string;
begin
  if GRoot = '' then
  begin
    GRoot := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tyreader-tests-' +
      IntToStr(GetProcessID) + PathDelim;
    ForceDirectories(GRoot);
  end;
  Result := GRoot;
end;

finalization
  if GRoot <> '' then
    RemoveDir(GRoot);   // only when empty: a file left there points at a test that wrote it
end.
