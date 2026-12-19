unit tyreader.bookshelf;

{$mode objfpc}{$H+}

interface

uses
  tyreader.jsonfile;

const
  LibraryFormat = 2;   // the file format this build writes, as "version"

{ Maps a position in a text of AOldLength to the same relative place in a text of
  ANewLength. The result is always within 0..ANewLength. }
function ScalePosition(APosition, AOldLength, ANewLength: Integer): Integer;

type
  TBookRecord = class
  private
    Touched: Boolean;      // changed by this run since its last save: wins over the file's
    OnDisk: Boolean;       // found in the file at the last read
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

  { Every book the user has opened, recognised by a fingerprint of its content, or, when
    the content changed (an edited file), by its path. Owns its records. Other running
    copies may share the file: every read of it brings the records this run has not
    changed up to date, and a save writes the file as it is now with this run's changes
    and removals laid over it; after a read the records in memory are the file's plus
    this run's unsaved changes. A record dropped by a read stays allocated until Destroy
    (callers may still hold it); only Remove frees one at once.
    The file carries a library id: a copy whose last read found the file missing, corrupt
    or without an id saves under a new one. A read that finds an id other than the last
    one this run saw or created takes the file for another copy's rebuild, not a record
    of removals, and keeps everything of this run's that the file lacks; a read that finds
    no id at all does not make this run forget the one it knew. }
  TLibrary = class
  private
    FFileName: string;
    FBooks: array of TBookRecord;
    FRemoved: array of string;   // fingerprints removed by this run, until saved
    FDirty: Boolean;
    FLoadResult: TJsonLoadResult;
    FReading: TBookRecord;
    FRetired: array of TBookRecord;   // dropped because another copy removed them; freed at Destroy
    FLibraryId: string;   // the last id seen in the file or created by a save; '' = none yet
    FNeedsNewId: Boolean;   // the last read found no id (file missing, corrupt or id-less)
    FNewerFormat: Boolean;
    FSetAsideCount: Integer;
    procedure Retire(AIndex: Integer);
    function GetCount: Integer;
    function Find(const AFingerprint: string): TBookRecord;
    function FindPath(const APath: string): TBookRecord;
    function IsRemoved(const AFingerprint: string): Boolean;
    procedure MarkRemoved(const AFingerprint: string);
    procedure Unremove(const AFingerprint: string);
    procedure Add(ABook: TBookRecord);
    function ReadFile: TJsonLoadResult;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    class function FingerprintOf(const APath: string): string;
    function OpenBook(const APath: string; ANow: TDateTime): TBookRecord; overload;
    { ACreated: no record existed for the book, in memory or in the file. }
    function OpenBook(const APath: string; ANow: TDateTime;
      out ACreated: Boolean): TBookRecord; overload;
    procedure SetPosition(ABook: TBookRecord; APos, ATextLength: Integer);
    procedure SetEncoding(ABook: TBookRecord; const AEncoding: string);
    function RestoredPosition(ABook: TBookRecord; ANewLength: Integer): Integer;
    function Recent(AMax: Integer): TBookRecords;
    procedure Remove(ABook: TBookRecord);
    { Reads the file again as a save does, without writing. }
    procedure Reload;
    { Reads the file again and writes it merged with this run's changes. No-op when
      nothing changed, when the file cannot be read now (it may be intact on disk; Dirty
      stays True and the next save tries again), and once NewerFormat is set (Dirty stays
      True). Raises when writing fails; Dirty then stays True. }
    procedure Save;
    property Count: Integer read GetCount;
    property Dirty: Boolean read FDirty;
    property LoadResult: TJsonLoadResult read FLoadResult;   // of the read at Create
    { The record of the book being read now, set by the session: a read of the file never
      drops it, even when another copy removed it; it is then written back. }
    property Reading: TBookRecord read FReading write FReading;
    { A read saw a "version" above LibraryFormat (a newer build wrote the file): Save
      writes nothing for the rest of the run. }
    property NewerFormat: Boolean read FNewerFormat;
    { Reads after the one at Create that found the file corrupt and set it aside. }
    property SetAsideCount: Integer read FSetAsideCount;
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

{ A new GUID as 32 lower-case hex digits: unique even for copies started at once. }
function NewLibraryId: string;
var
  G: TGUID;
begin
  if CreateGUID(G) <> 0 then
    raise EInOutError.Create('Cannot create a library id');
  // GUIDToString gives '{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}'
  Result := LowerCase(StringReplace(Copy(GUIDToString(G), 2, 36), '-', '', [rfReplaceAll]));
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
  FLoadResult := ReadFile;
  FSetAsideCount := 0;   // a corrupt file at Create is LoadResult's to report
end;

destructor TLibrary.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FBooks) do
    FBooks[I].Free;
  for I := 0 to High(FRetired) do
    FRetired[I].Free;
  inherited Destroy;
end;

procedure TLibrary.Retire(AIndex: Integer);
var
  J: Integer;
begin
  SetLength(FRetired, Length(FRetired) + 1);
  FRetired[High(FRetired)] := FBooks[AIndex];
  for J := AIndex to High(FBooks) - 1 do
    FBooks[J] := FBooks[J + 1];
  SetLength(FBooks, Length(FBooks) - 1);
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

{ Of the records with APath, the one read last (the first of equals); nil when none. }
function TLibrary.FindPath(const APath: string): TBookRecord;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FBooks) do
    if SameFileName(FBooks[I].Path, APath) and
      ((Result = nil) or (FBooks[I].LastRead > Result.LastRead)) then
      Result := FBooks[I];
end;

function TLibrary.IsRemoved(const AFingerprint: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FRemoved) do
    if FRemoved[I] = AFingerprint then
      Exit(True);
  Result := False;
end;

procedure TLibrary.MarkRemoved(const AFingerprint: string);
begin
  if IsRemoved(AFingerprint) then
    Exit;
  SetLength(FRemoved, Length(FRemoved) + 1);
  FRemoved[High(FRemoved)] := AFingerprint;
end;

procedure TLibrary.Unremove(const AFingerprint: string);
var
  I: Integer;
begin
  for I := High(FRemoved) downto 0 do
    if FRemoved[I] = AFingerprint then
    begin
      FRemoved[I] := FRemoved[High(FRemoved)];
      SetLength(FRemoved, Length(FRemoved) - 1);
    end;
end;

procedure TLibrary.Add(ABook: TBookRecord);
begin
  SetLength(FBooks, Length(FBooks) + 1);
  FBooks[High(FBooks)] := ABook;
end;

{ Reads the file and merges it into memory: a record this run has not changed takes the
  file's values, a record only the file has is added (unless this run removed it), and a
  record this run has not changed that the file no longer has (another copy removed it)
  is dropped, unless it is the book being read or the file is a rebuild: such a record
  is marked changed, so the next save writes it back. The first of two records with the
  same fingerprint wins. Memory is left alone unless the result is jlOk. }
function TLibrary.ReadFile: TJsonLoadResult;
var
  Root, Item: TJSONObject;
  Books: TJSONArray;
  Data: TJSONData;
  Rec: TBookRecord;
  I, N: Integer;
  Fp, FileId: string;
  Rebuilt: Boolean;
begin
  Result := LoadJsonObject(FFileName, Root);
  if Result = jlCorrupt then
    Inc(FSetAsideCount);
  // no library on disk: the next save starts a new one; the id known so far stays the
  // one a later read compares with
  if Result in [jlMissing, jlCorrupt] then
    FNeedsNewId := True;
  if Root = nil then
    Exit;
  try
    if JsonInt(Root, 'version', 1, 0, High(Integer)) > LibraryFormat then
      FNewerFormat := True;
    // an id of '' (an older build wrote the file) is never a rebuild
    FileId := JsonStr(Root, 'libraryId', '');
    Rebuilt := (FileId <> '') and (FLibraryId <> '') and (FileId <> FLibraryId);
    if FileId = '' then
      FNeedsNewId := True
    else
    begin
      FLibraryId := FileId;
      FNeedsNewId := False;
    end;
    for I := 0 to High(FBooks) do
      FBooks[I].OnDisk := False;
    Data := Root.Find('books');
    N := 0;
    Books := nil;
    if Data is TJSONArray then
    begin
      Books := TJSONArray(Data);
      N := Books.Count;
    end;
    for I := 0 to N - 1 do
    begin
      if not (Books[I] is TJSONObject) then
        Continue;
      Item := TJSONObject(Books[I]);
      Fp := JsonStr(Item, 'fingerprint', '');
      if (Fp = '') or IsRemoved(Fp) then
        Continue;
      Rec := Find(Fp);
      if Rec = nil then
      begin
        Rec := TBookRecord.Create;
        Rec.Fingerprint := Fp;
        Add(Rec);
      end
      else if Rec.OnDisk then
        Continue;   // a duplicate in the file
      Rec.OnDisk := True;
      if Rec.Touched then
        Continue;
      Rec.Path := JsonStr(Item, 'path', '');
      Rec.Title := JsonStr(Item, 'title', '');
      Rec.Position := JsonInt(Item, 'position', 0, 0, High(Integer));
      Rec.TextLength := JsonInt(Item, 'textLength', 0, 0, High(Integer));
      Rec.Encoding := JsonStr(Item, 'encoding', 'auto');
      Rec.LastRead := ParseStamp(JsonStr(Item, 'lastRead', ''));
    end;
  finally
    Root.Free;
  end;
  for I := High(FBooks) downto 0 do
    if not FBooks[I].OnDisk and not FBooks[I].Touched then
      if Rebuilt or (FBooks[I] = FReading) then
      begin
        // not removed elsewhere (a rebuild), or open in this copy: kept and written back
        FBooks[I].Touched := True;
        FDirty := True;
      end
      else
        Retire(I);
end;

procedure TLibrary.Reload;
begin
  ReadFile;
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
  Created: Boolean;
begin
  Result := OpenBook(APath, ANow, Created);
end;

function TLibrary.OpenBook(const APath: string; ANow: TDateTime;
  out ACreated: Boolean): TBookRecord;
var
  Fp: string;
begin
  ACreated := False;
  Fp := FingerprintOf(APath);
  if Fp = '' then
    Exit(nil);
  ReadFile;   // another copy may have read this book since; unreadable: memory as it is
  Result := Find(Fp);
  if Result = nil then
  begin
    // the file at a known path was edited: the same book, its place to be scaled
    Result := FindPath(APath);
    if Result <> nil then
    begin
      MarkRemoved(Result.Fingerprint);   // the file's record under the old fingerprint goes
      Result.Fingerprint := Fp;
      Result.Touched := True;
    end;
  end;
  if Result = nil then
  begin
    Result := TBookRecord.Create;
    Result.Fingerprint := Fp;
    Result.Encoding := 'auto';
    Add(Result);
    ACreated := True;
    Result.Touched := True;
  end;
  Unremove(Fp);
  // only a real change marks the record: an unchanged one keeps following the file
  if Result.Path <> APath then
  begin
    Result.Path := APath;
    Result.Touched := True;
  end;
  if Result.Title <> TitleOf(APath) then
  begin
    Result.Title := TitleOf(APath);
    Result.Touched := True;
  end;
  if Result.LastRead <> ANow then
  begin
    Result.LastRead := ANow;
    Result.Touched := True;
  end;
  if Result.Touched then
    FDirty := True;
end;

procedure TLibrary.SetPosition(ABook: TBookRecord; APos, ATextLength: Integer);
begin
  if (ABook.Position = APos) and (ABook.TextLength = ATextLength) then
    Exit;
  ABook.Position := APos;
  ABook.TextLength := ATextLength;
  ABook.Touched := True;
  FDirty := True;
end;

procedure TLibrary.SetEncoding(ABook: TBookRecord; const AEncoding: string);
begin
  if ABook.Encoding = AEncoding then
    Exit;
  ABook.Encoding := AEncoding;
  ABook.Touched := True;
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
      MarkRemoved(ABook.Fingerprint);
      if ABook = FReading then
        FReading := nil;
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
  FileState: TJsonLoadResult;
  Rec: TBookRecord;
begin
  if not FDirty then
    Exit;
  FileState := ReadFile;
  if FileState = jlUnreadable then
    Exit;   // never write over what cannot be read; a later save tries again
  if FNewerFormat then
    Exit;   // never write over what a newer build wrote: this one would drop what it adds
  if FNeedsNewId or (FLibraryId = '') then
  begin
    FLibraryId := NewLibraryId;   // what other copies will compare with
    FNeedsNewId := False;
  end;
  Root := TJSONObject.Create;
  try
    Root.Add('version', LibraryFormat);
    Root.Add('libraryId', FLibraryId);
    Books := TJSONArray.Create;
    Root.Add('books', Books);
    for I := 0 to High(FBooks) do
    begin
      Rec := FBooks[I];   // the read above dropped what another copy removed
      Item := TJSONObject.Create;
      Item.Add('fingerprint', Rec.Fingerprint);
      Item.Add('path', Rec.Path);
      Item.Add('title', Rec.Title);
      Item.Add('position', Rec.Position);
      Item.Add('textLength', Rec.TextLength);
      Item.Add('encoding', Rec.Encoding);
      Item.Add('lastRead', FormatStamp(Rec.LastRead));
      Books.Add(Item);
    end;
    SaveJsonObjectAtomic(FFileName, Root);
  finally
    Root.Free;
  end;
  // written: the file's values win again until this run changes a record
  for I := 0 to High(FBooks) do
    FBooks[I].Touched := False;
  FRemoved := nil;
  FDirty := False;
end;

end.
