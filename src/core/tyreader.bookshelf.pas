unit tyreader.bookshelf;

{$mode objfpc}{$H+}

interface

uses
  tyreader.jsonfile;

{ Maps a position in a text of AOldLength to the same relative place in a text of
  ANewLength. The result is always within 0..ANewLength. }
function ScalePosition(APosition, AOldLength, ANewLength: Integer): Integer;

type
  TBookRecord = class
  public
    Fingerprint: string;   // '<size>-<md5 of the first 65536 bytes, 32 lower-case hex>'
    Path: string;
    Title: string;         // file name without extension
    Position: Integer;
    TextLength: Integer;   // length of the normalized text when Position was stored
    Encoding: string;      // an EncodingToName value; 'auto' by default
    LastRead: TDateTime;
  end;
  TBookRecords = array of TBookRecord;

  { Every book the user has opened, recognised by a fingerprint of its content.
    Owns its records. }
  TLibrary = class
  private
    FFileName: string;
    FBooks: array of TBookRecord;
    FDirty: Boolean;
    FLoadResult: TJsonLoadResult;
    function GetCount: Integer;
    function Find(const AFingerprint: string): TBookRecord;
    procedure Load;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    class function FingerprintOf(const APath: string): string;
    function OpenBook(const APath: string; ANow: TDateTime): TBookRecord;
    procedure SetPosition(ABook: TBookRecord; APos, ATextLength: Integer);
    procedure SetEncoding(ABook: TBookRecord; const AEncoding: string);
    function RestoredPosition(ABook: TBookRecord; ANewLength: Integer): Integer;
    function Recent(AMax: Integer): TBookRecords;
    procedure Remove(ABook: TBookRecord);
    { No-op when nothing changed, and when library.json was unreadable at load
      (it may still be intact on disk). Raises when writing fails; Dirty then
      stays True. }
    procedure Save;
    property Count: Integer read GetCount;
    property Dirty: Boolean read FDirty;
    property LoadResult: TJsonLoadResult read FLoadResult;
  end;

implementation

uses
  Classes, SysUtils, fpjson, md5;

const
  cFingerprintBytes = 65536;

function FormatStamp(AValue: TDateTime): string;
var
  Y, M, D, H, N, S, MS: Word;
begin
  DecodeDate(AValue, Y, M, D);
  DecodeTime(AValue, H, N, S, MS);
  Result := Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2d', [Y, M, D, H, N, S]);
end;

{ yyyy-mm-ddThh:nn:ss; 0 when it does not parse. }
function ParseStamp(const AText: string): TDateTime;
var
  Y, M, D, H, N, S: Integer;
  Dt, Tm: TDateTime;
begin
  Result := 0;
  if (Length(AText) < 19) or (AText[5] <> '-') or (AText[8] <> '-') or
    (AText[11] <> 'T') or (AText[14] <> ':') or (AText[17] <> ':') then
    Exit;
  Y := StrToIntDef(Copy(AText, 1, 4), -1);
  M := StrToIntDef(Copy(AText, 6, 2), -1);
  D := StrToIntDef(Copy(AText, 9, 2), -1);
  H := StrToIntDef(Copy(AText, 12, 2), -1);
  N := StrToIntDef(Copy(AText, 15, 2), -1);
  S := StrToIntDef(Copy(AText, 18, 2), -1);
  if (Y < 0) or (M < 0) or (D < 0) or (H < 0) or (N < 0) or (S < 0) then
    Exit;
  if TryEncodeDate(Y, M, D, Dt) and TryEncodeTime(H, N, S, 0, Tm) then
    Result := Dt + Tm;
end;

function ReadInt(AObj: TJSONObject; const AKey: string): Integer;
var
  Item: TJSONData;
  V: Int64;
begin
  Result := 0;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtNumber) then
  begin
    try
      V := Item.AsInt64;
    except
      on Exception do
        Exit;  // does not fit an integer
    end;
    if V < 0 then
      V := 0
    else if V > High(Integer) then
      V := High(Integer);
    Result := Integer(V);
  end;
end;

function ReadStr(AObj: TJSONObject; const AKey, ADefault: string): string;
var
  Item: TJSONData;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtString) then
    Result := Item.AsString;
end;

function TitleOf(const APath: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(APath), '');
end;

function ScalePosition(APosition, AOldLength, ANewLength: Integer): Integer;
var
  V: Int64;
begin
  if ANewLength <= 0 then
    Exit(0);
  if AOldLength = ANewLength then
    V := APosition
  else if AOldLength <= 0 then
    V := 0
  else
    V := Round(Int64(APosition) / AOldLength * ANewLength);
  if V < 0 then
    V := 0
  else if V > ANewLength then
    V := ANewLength;
  Result := Integer(V);
end;

constructor TLibrary.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  Load;
end;

destructor TLibrary.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FBooks) do
    FBooks[I].Free;
  inherited Destroy;
end;

function TLibrary.GetCount: Integer;
begin
  Result := Length(FBooks);
end;

function TLibrary.Find(const AFingerprint: string): TBookRecord;
var
  I: Integer;
begin
  for I := 0 to High(FBooks) do
    if FBooks[I].Fingerprint = AFingerprint then
      Exit(FBooks[I]);
  Result := nil;
end;

procedure TLibrary.Load;
var
  Root, Item: TJSONObject;
  Books: TJSONArray;
  Data: TJSONData;
  Rec: TBookRecord;
  I: Integer;
  Fp: string;
begin
  FLoadResult := LoadJsonObject(FFileName, Root);
  if Root = nil then
    Exit;
  try
    Data := Root.Find('books');
    if not (Data is TJSONArray) then
      Exit;
    Books := TJSONArray(Data);
    for I := 0 to Books.Count - 1 do
    begin
      if not (Books[I] is TJSONObject) then
        Continue;
      Item := TJSONObject(Books[I]);
      Fp := ReadStr(Item, 'fingerprint', '');
      if (Fp = '') or (Find(Fp) <> nil) then
        Continue;
      Rec := TBookRecord.Create;
      Rec.Fingerprint := Fp;
      Rec.Path := ReadStr(Item, 'path', '');
      Rec.Title := ReadStr(Item, 'title', '');
      Rec.Position := ReadInt(Item, 'position');
      Rec.TextLength := ReadInt(Item, 'textLength');
      Rec.Encoding := ReadStr(Item, 'encoding', 'auto');
      Rec.LastRead := ParseStamp(ReadStr(Item, 'lastRead', ''));
      SetLength(FBooks, Length(FBooks) + 1);
      FBooks[High(FBooks)] := Rec;
    end;
  finally
    Root.Free;
  end;
end;

class function TLibrary.FingerprintOf(const APath: string): string;
var
  Stream: TFileStream;
  Buf: array of Byte;
  Size: Int64;
  N: Integer;
begin
  Result := '';
  try
    Stream := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      Size := Stream.Size;
      N := cFingerprintBytes;
      if Size < N then
        N := Integer(Size);
      SetLength(Buf, cFingerprintBytes);
      if N > 0 then
        Stream.ReadBuffer(Buf[0], N);
    finally
      Stream.Free;
    end;
  except
    on Exception do
      Exit;
  end;
  Result := IntToStr(Size) + '-' + MD5Print(MD5Buffer(Buf[0], N));
end;

function TLibrary.OpenBook(const APath: string; ANow: TDateTime): TBookRecord;
var
  Fp: string;
begin
  Fp := FingerprintOf(APath);
  if Fp = '' then
    Exit(nil);
  Result := Find(Fp);
  if Result = nil then
  begin
    Result := TBookRecord.Create;
    Result.Fingerprint := Fp;
    Result.Encoding := 'auto';
    SetLength(FBooks, Length(FBooks) + 1);
    FBooks[High(FBooks)] := Result;
  end;
  Result.Path := APath;
  Result.Title := TitleOf(APath);
  Result.LastRead := ANow;
  FDirty := True;
end;

procedure TLibrary.SetPosition(ABook: TBookRecord; APos, ATextLength: Integer);
begin
  if (ABook.Position = APos) and (ABook.TextLength = ATextLength) then
    Exit;
  ABook.Position := APos;
  ABook.TextLength := ATextLength;
  FDirty := True;
end;

procedure TLibrary.SetEncoding(ABook: TBookRecord; const AEncoding: string);
begin
  if ABook.Encoding = AEncoding then
    Exit;
  ABook.Encoding := AEncoding;
  FDirty := True;
end;

function TLibrary.RestoredPosition(ABook: TBookRecord; ANewLength: Integer): Integer;
begin
  Result := ScalePosition(ABook.Position, ABook.TextLength, ANewLength);
end;

function TLibrary.Recent(AMax: Integer): TBookRecords;
var
  Sorted: TBookRecords;
  I, J, N: Integer;
  Tmp: TBookRecord;
begin
  SetLength(Sorted, Length(FBooks));
  for I := 0 to High(FBooks) do
    Sorted[I] := FBooks[I];
  // insertion sort: stable, newest first
  for I := 1 to High(Sorted) do
  begin
    Tmp := Sorted[I];
    J := I - 1;
    while (J >= 0) and (Sorted[J].LastRead < Tmp.LastRead) do
    begin
      Sorted[J + 1] := Sorted[J];
      Dec(J);
    end;
    Sorted[J + 1] := Tmp;
  end;
  N := Length(Sorted);
  if AMax < N then
    N := AMax;
  if N < 0 then
    N := 0;
  SetLength(Sorted, N);
  Result := Sorted;
end;

procedure TLibrary.Remove(ABook: TBookRecord);
var
  I, J: Integer;
begin
  for I := 0 to High(FBooks) do
    if FBooks[I] = ABook then
    begin
      for J := I to High(FBooks) - 1 do
        FBooks[J] := FBooks[J + 1];
      SetLength(FBooks, Length(FBooks) - 1);
      ABook.Free;
      FDirty := True;
      Exit;
    end;
end;

procedure TLibrary.Save;
var
  Root, Item: TJSONObject;
  Books: TJSONArray;
  I: Integer;
begin
  if (not FDirty) or (FLoadResult = jlUnreadable) then
    Exit;
  Root := TJSONObject.Create;
  try
    Root.Add('version', 1);
    Books := TJSONArray.Create;
    Root.Add('books', Books);
    for I := 0 to High(FBooks) do
    begin
      Item := TJSONObject.Create;
      Item.Add('fingerprint', FBooks[I].Fingerprint);
      Item.Add('path', FBooks[I].Path);
      Item.Add('title', FBooks[I].Title);
      Item.Add('position', FBooks[I].Position);
      Item.Add('textLength', FBooks[I].TextLength);
      Item.Add('encoding', FBooks[I].Encoding);
      Item.Add('lastRead', FormatStamp(FBooks[I].LastRead));
      Books.Add(Item);
    end;
    SaveJsonObjectAtomic(FFileName, Root);
  finally
    Root.Free;
  end;
  FDirty := False;
end;

end.
