unit tyreader.jsonfile;

{$mode objfpc}{$H+}

interface

uses
  Classes, fpjson;

type
  TJsonLoadResult = (jlOk, jlMissing, jlCorrupt, jlUnreadable);

  { An exclusive hold on <file>.lock, which every running copy takes around its read, merge
    and write of a shared file, so that two copies never interleave theirs. Released, the
    lock file stays: deleting it would race with the next copy creating it. }
  TFileLock = class
  private
    FStream: TFileStream;
  public
    { Holds <AFileName>.lock open exclusively; False when another process holds it after
      ATimeoutMs (polling every 25 ms). Raises at once, with the open's EStreamError and the
      system's reason, when the lock cannot be had at all: the lock file does not exist and
      cannot be created (a folder that cannot be written or made), or it is read-only.
      Free releases it. }
    class function Acquire(const AFileName: string; ATimeoutMs: Integer;
      out ALock: TFileLock): Boolean;
    destructor Destroy; override;
  end;

{ Only jlOk gives a non-nil AObject, which the caller frees. A malformed file is renamed
  to <name>.corrupt-<yyyymmdd-hhnnss> and reported as jlCorrupt. A file that exists but
  cannot be read now (a lock), or a .bak/.tmp left by an interrupted save that cannot be
  put in place now, gives jlUnreadable and is left alone. }
function LoadJsonObject(const AFileName: string; out AObject: TJSONObject): TJsonLoadResult;
{ Writes <name>.tmp and then replaces the target, keeping the old one as <name>.bak until the
  new one is in place; makes the folder. Raises if that fails. }
procedure SaveJsonObjectAtomic(const AFileName: string; AObject: TJSONObject);
{ Writes AText's bytes, as they are, the way SaveJsonObjectAtomic writes its file: a temporary
  file, on disk before it replaces the target, the old file kept aside until then. The two names
  it uses beside the target are ones no file or folder has (<name>.tmp, <name>.bak, else with
  -1, -2 ... after them), so files of the user's own with those names are never touched. The
  folder must exist. Raises if that fails, the target as it was. }
procedure SaveTextAtomic(const AFileName: string; const AText: RawByteString);

{ A member of AObj, or ADefault when it is missing or of another type. JsonInt clamps the
  number to AMin..AMax and keeps ADefault for one that does not fit an integer. }
function JsonInt(AObj: TJSONObject; const AKey: string; ADefault, AMin, AMax: Integer): Integer;
function JsonBool(AObj: TJSONObject; const AKey: string; ADefault: Boolean): Boolean;
function JsonStr(AObj: TJSONObject; const AKey, ADefault: string): string;

implementation

uses
  SysUtils, jsonparser;

{ fmShareExclusive: a share mode of none on Windows; FPC takes flock(LOCK_EX) for it on Unix,
  which holds between processes and between two handles of one process alike. }
class function TFileLock.Acquire(const AFileName: string; ATimeoutMs: Integer;
  out ALock: TFileLock): Boolean;
const
  PollMs = 25;
var
  LockName, Dir: string;
  Stream: TFileStream;
  Start: QWord;
begin
  ALock := nil;
  LockName := AFileName + '.lock';
  Dir := ExtractFilePath(AFileName);
  if Dir <> '' then
    ForceDirectories(Dir);   // as a save does: the first save into a new directory
  Start := GetTickCount64;
  repeat
    Stream := nil;
    try
      Stream := TFileStream.Create(LockName, fmCreate or fmShareExclusive);
    except
      on EStreamError do
        // nobody holds a file that does not exist (a holder's lock is a sharing violation
        // or EWOULDBLOCK on a file that does), and none lets go of a read-only one: waiting
        // would not help. Else another copy holds it: try again until the time is up.
        if not FileExists(LockName) or FileIsReadOnly(LockName) then
          raise;
    end;
    if Stream <> nil then
    begin
      ALock := TFileLock.Create;
      ALock.FStream := Stream;
      Exit(True);
    end;
    if Int64(GetTickCount64 - Start) >= ATimeoutMs then
      Exit(False);
    Sleep(PollMs);
  until False;
end;

destructor TFileLock.Destroy;
begin
  FStream.Free;
  inherited Destroy;
end;

function ReadAll(const AFileName: string): RawByteString;
var
  Stream: TFileStream;
begin
  Result := '';
  Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, Stream.Size);
    if Length(Result) > 0 then
      Stream.ReadBuffer(Result[1], Length(Result));
  finally
    Stream.Free;
  end;
end;

{ Nil when the text is not valid JSON or its root is not an object. A leading UTF-8
  byte order mark (a file saved by an older Notepad) is skipped. }
function ParseObject(const AText: RawByteString): TJSONObject;
const
  Bom = #$EF#$BB#$BF;
var
  Data: TJSONData;
begin
  Result := nil;
  try
    if Copy(AText, 1, 3) = Bom then
      Data := GetJSON(Copy(AText, 4, MaxInt))
    else
      Data := GetJSON(AText);
  except
    on Exception do
      Exit;
  end;
  if Data is TJSONObject then
    Result := TJSONObject(Data)
  else
    Data.Free;
end;

function SetAside(const AFileName: string): Boolean;
var
  Base, Target: string;
  N: Integer;
begin
  Base := AFileName + '.corrupt-' + FormatDateTime('yyyymmdd-hhnnss', Now);
  Target := Base;
  N := 1;
  while FileExists(Target) do
  begin
    Target := Base + '-' + IntToStr(N);
    Inc(N);
  end;
  Result := RenameFile(AFileName, Target);
end;

{ Completes a save that was interrupted between its renames, when the target is missing:
  a .tmp that parses is the newer, complete data and wins over the .bak; a .tmp that does
  not parse is deleted. False when a file that should be put in place exists but cannot
  be read or renamed now, so the caller does not take the target for missing. }
function Recover(const AFileName: string): Boolean;
var
  Tmp, Bak: string;
  Text: RawByteString;
  O: TJSONObject;
begin
  Result := True;
  if FileExists(AFileName) then
    Exit;
  Tmp := AFileName + '.tmp';
  Bak := AFileName + '.bak';
  if FileExists(Tmp) then
  begin
    try
      Text := ReadAll(Tmp);
    except
      on Exception do
        Exit(False);   // cannot read it now; leave it for a later attempt
    end;
    O := ParseObject(Text);
    if O <> nil then
    begin
      O.Free;
      if not RenameFile(Tmp, AFileName) then
        Exit(False);
      if FileExists(Bak) then
        DeleteFile(Bak);
      Exit;
    end;
    DeleteFile(Tmp);
  end;
  if FileExists(Bak) and not RenameFile(Bak, AFileName) then
    Result := False;
end;

function LoadJsonObject(const AFileName: string; out AObject: TJSONObject): TJsonLoadResult;
var
  Text: RawByteString;
begin
  AObject := nil;
  if not Recover(AFileName) then
    Exit(jlUnreadable);
  if not FileExists(AFileName) then
    Exit(jlMissing);
  try
    Text := ReadAll(AFileName);
  except
    on Exception do
      Exit(jlUnreadable);
  end;
  AObject := ParseObject(Text);
  if AObject <> nil then
    Exit(jlOk);
  if SetAside(AFileName) then
    Result := jlCorrupt
  else
    Result := jlUnreadable;
end;

{ Writes AText to ATmpName, on disk, then moves AFileName aside to ABakName (a stale one deleted
  first), ATmpName into its place, and deletes ABakName. Raises if that fails: the target as it
  was, or -- only the last rename failed -- the new data kept in ATmpName. }
procedure ReplaceFile(const AFileName, ATmpName, ABakName: string; const AText: RawByteString);
var
  Stream: TFileStream;
  MadeBak: Boolean;
begin
  try
    Stream := TFileStream.Create(ATmpName, fmCreate);
    try
      if AText <> '' then
        Stream.WriteBuffer(AText[1], Length(AText));
      // on disk before the renames, or a power failure can leave an empty target
      if not FileFlush(Stream.Handle) then
        raise EInOutError.CreateFmt('Cannot flush %s', [ATmpName]);
    finally
      Stream.Free;
    end;
  except
    DeleteFile(ATmpName);
    raise;
  end;
  MadeBak := False;
  if FileExists(AFileName) then
  begin
    if FileExists(ABakName) and not DeleteFile(ABakName) then
    begin
      DeleteFile(ATmpName);
      raise EInOutError.CreateFmt('Cannot remove stale %s', [ABakName]);
    end;
    if not RenameFile(AFileName, ABakName) then
    begin
      DeleteFile(ATmpName);
      raise EInOutError.CreateFmt('Cannot back up %s', [AFileName]);
    end;
    MadeBak := True;
  end;
  if not RenameFile(ATmpName, AFileName) then
  begin
    if MadeBak then
      RenameFile(ABakName, AFileName);
    raise EInOutError.CreateFmt('Cannot replace %s; the new data is kept in %s',
      [AFileName, ATmpName]);
  end;
  if MadeBak then
    DeleteFile(ABakName);
end;

procedure SaveJsonObjectAtomic(const AFileName: string; AObject: TJSONObject);
var
  Dir: string;
begin
  Dir := ExtractFilePath(AFileName);
  if Dir <> '' then
    ForceDirectories(Dir);
  // fixed names: LoadJsonObject's Recover finds what an interrupted save left by them
  ReplaceFile(AFileName, AFileName + '.tmp', AFileName + '.bak', AObject.FormatJSON);
end;

{ ABase, or ABase-1, ABase-2 ...: the first that names no file or folder. }
function UnusedName(const ABase: string): string;
var
  N: Integer;
begin
  Result := ABase;
  N := 0;
  while FileExists(Result) or DirectoryExists(Result) do
  begin
    Inc(N);
    Result := ABase + '-' + IntToStr(N);
  end;
end;

procedure SaveTextAtomic(const AFileName: string; const AText: RawByteString);
begin
  ReplaceFile(AFileName, UnusedName(AFileName + '.tmp'), UnusedName(AFileName + '.bak'), AText);
end;

function JsonInt(AObj: TJSONObject; const AKey: string; ADefault, AMin, AMax: Integer): Integer;
var
  Item: TJSONData;
  V: Int64;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtNumber) then
  begin
    try
      V := Item.AsInt64;
    except
      on Exception do
        Exit;  // does not fit an integer: keep the default
    end;
    if V < AMin then
      V := AMin
    else if V > AMax then
      V := AMax;
    Result := Integer(V);
  end;
end;

function JsonBool(AObj: TJSONObject; const AKey: string; ADefault: Boolean): Boolean;
var
  Item: TJSONData;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtBoolean) then
    Result := Item.AsBoolean;
end;

function JsonStr(AObj: TJSONObject; const AKey, ADefault: string): string;
var
  Item: TJSONData;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtString) then
    Result := Item.AsString;
end;

end.
