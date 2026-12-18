unit tyreader.jsonfile;

{$mode objfpc}{$H+}

interface

uses
  fpjson;

type
  TJsonLoadResult = (jlOk, jlMissing, jlCorrupt, jlUnreadable);

{ Only jlOk gives a non-nil AObject, which the caller frees. An unreadable or
  malformed file is renamed to <name>.corrupt-<yyyymmdd-hhnnss> and reported as
  jlCorrupt. }
function LoadJsonObject(const AFileName: string; out AObject: TJSONObject): TJsonLoadResult;
{ Writes <name>.tmp and then replaces the target. Raises if that fails. }
procedure SaveJsonObjectAtomic(const AFileName: string; AObject: TJSONObject);

implementation

uses
  Classes, SysUtils, jsonparser;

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

{ Nil when the text is not valid JSON or its root is not an object. }
function ParseObject(const AText: RawByteString): TJSONObject;
var
  Data: TJSONData;
begin
  Result := nil;
  try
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

{ Brings back a file left behind by an interrupted save. }
procedure Recover(const AFileName: string);
var
  Tmp: string;
  Text: RawByteString;
  O: TJSONObject;
begin
  if FileExists(AFileName) then
    Exit;
  if FileExists(AFileName + '.bak') then
  begin
    RenameFile(AFileName + '.bak', AFileName);
    Exit;
  end;
  Tmp := AFileName + '.tmp';
  if not FileExists(Tmp) then
    Exit;
  O := nil;
  try
    Text := ReadAll(Tmp);
    O := ParseObject(Text);
  except
    on Exception do
      Exit;  // cannot read it now; leave it for a later attempt
  end;
  if O <> nil then
  begin
    O.Free;
    RenameFile(Tmp, AFileName);
  end
  else
    DeleteFile(Tmp);
end;

function LoadJsonObject(const AFileName: string; out AObject: TJSONObject): TJsonLoadResult;
var
  Text: RawByteString;
begin
  AObject := nil;
  Recover(AFileName);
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

procedure SaveJsonObjectAtomic(const AFileName: string; AObject: TJSONObject);
var
  Dir, TmpName, BakName, Text: string;
  Stream: TFileStream;
  MadeBak: Boolean;
begin
  Dir := ExtractFilePath(AFileName);
  if Dir <> '' then
    ForceDirectories(Dir);
  TmpName := AFileName + '.tmp';
  BakName := AFileName + '.bak';
  Text := AObject.FormatJSON;
  try
    Stream := TFileStream.Create(TmpName, fmCreate);
    try
      if Text <> '' then
        Stream.WriteBuffer(Text[1], Length(Text));
    finally
      Stream.Free;
    end;
  except
    DeleteFile(TmpName);
    raise;
  end;
  MadeBak := False;
  if FileExists(AFileName) then
  begin
    if FileExists(BakName) and not DeleteFile(BakName) then
    begin
      DeleteFile(TmpName);
      raise EInOutError.CreateFmt('Cannot remove stale %s', [BakName]);
    end;
    if not RenameFile(AFileName, BakName) then
    begin
      DeleteFile(TmpName);
      raise EInOutError.CreateFmt('Cannot back up %s', [AFileName]);
    end;
    MadeBak := True;
  end;
  if not RenameFile(TmpName, AFileName) then
  begin
    if MadeBak then
      RenameFile(BakName, AFileName);
    raise EInOutError.CreateFmt('Cannot replace %s; the new data is kept in %s',
      [AFileName, TmpName]);
  end;
  if MadeBak then
    DeleteFile(BakName);
end;

end.
