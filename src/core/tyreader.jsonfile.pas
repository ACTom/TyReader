unit tyreader.jsonfile;

{$mode objfpc}{$H+}

interface

uses
  fpjson;

type
  TJsonLoadResult = (jlOk, jlMissing, jlCorrupt);

{ Only jlOk gives a non-nil AObject, which the caller frees. An unreadable or
  malformed file is renamed to <name>.corrupt-<yyyymmdd-hhnnss> and reported as
  jlCorrupt. }
function LoadJsonObject(const AFileName: string; out AObject: TJSONObject): TJsonLoadResult;
{ Writes <name>.tmp and then replaces the target. Raises if that fails. }
procedure SaveJsonObjectAtomic(const AFileName: string; AObject: TJSONObject);

implementation

uses
  Classes, SysUtils, jsonparser;

function ParseFile(const AFileName: string): TJSONObject;
var
  Stream: TFileStream;
  Data: TJSONData;
begin
  Result := nil;
  Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    Data := GetJSON(Stream);
  finally
    Stream.Free;
  end;
  if Data is TJSONObject then
    Result := TJSONObject(Data)
  else
    Data.Free;
end;

procedure SetAside(const AFileName: string);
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
  RenameFile(AFileName, Target);
end;

function LoadJsonObject(const AFileName: string; out AObject: TJSONObject): TJsonLoadResult;
begin
  AObject := nil;
  if not FileExists(AFileName) then
    Exit(jlMissing);
  try
    AObject := ParseFile(AFileName);
  except
    on Exception do
      AObject := nil;
  end;
  if AObject <> nil then
    Exit(jlOk);
  SetAside(AFileName);
  Result := jlCorrupt;
end;

procedure SaveJsonObjectAtomic(const AFileName: string; AObject: TJSONObject);
var
  Dir, TmpName, Text: string;
  Stream: TFileStream;
begin
  Dir := ExtractFilePath(AFileName);
  if Dir <> '' then
    ForceDirectories(Dir);
  TmpName := AFileName + '.tmp';
  Text := AObject.FormatJSON;
  Stream := TFileStream.Create(TmpName, fmCreate);
  try
    if Text <> '' then
      Stream.WriteBuffer(Text[1], Length(Text));
  finally
    Stream.Free;
  end;
  if FileExists(AFileName) and not DeleteFile(AFileName) then
  begin
    DeleteFile(TmpName);
    raise EInOutError.CreateFmt('Cannot replace %s', [AFileName]);
  end;
  if not RenameFile(TmpName, AFileName) then
  begin
    DeleteFile(TmpName);
    raise EInOutError.CreateFmt('Cannot write %s', [AFileName]);
  end;
end;

end.
