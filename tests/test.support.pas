unit test.support;

{$mode objfpc}{$H+}

interface

uses
  Classes, tyreader.jsonfile;

type
  { Another copy's save ending: frees ALock after ADelayMs, from a thread of its own. }
  TLockReleaser = class(TThread)
  private
    FLock: TFileLock;
    FDelayMs: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(ALock: TFileLock; ADelayMs: Integer);
  end;

{ The run's own data directory, <temp>\tyreader-tests-<pid>\, with a trailing PathDelim;
  created on the first call. The runner points DataDir at it before any test runs, and a
  test that points DataDir elsewhere puts it back, so no test reaches the user's real data
  directory. }
function TestDataRoot: string;

{ A valid regex that FPC 3.2.2's uregexpr compiles and then fails to run: 'a' nested 11
  times in (...){1,2} enters more loops than its loop stack holds (10), so the first attempt
  to match it where a match could start (an 'a', or any character above U+00FF) raises
  "loop stack exceeded". }
function LoopStackPattern: UnicodeString;

{ False when the platform lets another handle read a file this process holds exclusively. }
function LockIsEnforced(const AFileName: string): Boolean;

implementation

uses
  SysUtils;

var
  GRoot: string = '';

constructor TLockReleaser.Create(ALock: TFileLock; ADelayMs: Integer);
begin
  FLock := ALock;
  FDelayMs := ADelayMs;
  inherited Create(False);
end;

procedure TLockReleaser.Execute;
begin
  Sleep(FDelayMs);
  FreeAndNil(FLock);
end;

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

function LoopStackPattern: UnicodeString;
var
  I: Integer;
begin
  Result := 'a';
  for I := 1 to 11 do
    Result := '(' + Result + '){1,2}';
end;

function LockIsEnforced(const AFileName: string): Boolean;
var
  S: TFileStream;
begin
  try
    S := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    S.Free;
    Result := False;
  except
    on Exception do
      Result := True;
  end;
end;

finalization
  if GRoot <> '' then
    RemoveDir(GRoot);   // only when empty: a file left there points at a test that wrote it
end.
