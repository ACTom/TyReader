unit tyreader.bookshelf;

{$mode objfpc}{$H+}

interface

uses
  tyreader.jsonfile;

const
  LibraryFormat = 2;   // the file format this build writes, as "version"
  LibrarySaveWaitMs = 2000;   // how long a save waits for the lock another copy holds

{ Maps a position in a text of AOldLength to the same relative place in a text of
  ANewLength. The result is always within 0..ANewLength. }
function ScalePosition(APosition, AOldLength, ANewLength: Integer): Integer;

type
  { A place in a book the user marked. A value: callers hold copies and name a bookmark
    to the library by its Id. }
  TBookmark = record
    Id: string;            // 'm' + 16 lower-case hex digits, unique within its book
    Position: Integer;
    TextLength: Integer;   // length of the normalized text when Position was stored
    Name: string;          // '' = show Excerpt
    Excerpt: string;       // UTF-8, the text at Position (TTextDoc.Excerpt(Position, 30))
    Created: TDateTime;
  end;
  TBookmarks = array of TBookmark;

  TBookRecord = class
  private
    type
      { A bookmark as the library keeps it, with its merge state. Changed: it wins over the
        file's copy and is written back, until the next successful save. Set when this run
        adds or renames it, and when a read keeps it although the file lacks it: the file is
        a rebuild (MergeMarks), or its record is kept although the file lacks it (KeepMarks). }
      TMarkEntry = record
        Mark: TBookmark;
        Changed: Boolean;
      end;
    var
      // changed by this run since its last save, so they win over the file's:
      PlaceTouched: Boolean;     // the place: Position, TextLength, PlaceExcerpt
      DetailsTouched: Boolean;   // the details: Path, Title, LastRead, Encoding, TocPattern
      OnDisk: Boolean;       // found in the file at the last read
      ReadBase: Integer;     // reading time as the file had it at the last read or save
      ReadPending: Integer;  // reading time added by this run since its last save
      Marks: array of TMarkEntry;
      RemovedMarks: array of string;   // ids of bookmarks removed by this run, until saved
    function GetReadSeconds: Integer;
    function Touched: Boolean;   // either group changed: this run's record, not the file's
  public
    Fingerprint: string;   // '<size>-<md5 of the first 65536 bytes, 32 lower-case hex>'
    Path: string;
    Title: string;         // file name without extension
    Position: Integer;
    TextLength: Integer;   // length of the normalized text when Position was stored
    PlaceExcerpt: string;  // UTF-8, the text at Position when it was stored; '' = unknown
    Encoding: string;      // an EncodingToName value; 'auto' by default
    LastRead: TDateTime;
    TocPattern: string;    // UTF-8; '' = automatic
    { Total reading time of the book: the file's, plus what this run added and has not
      saved yet. }
    property ReadSeconds: Integer read GetReadSeconds;
  end;
  TBookRecords = array of TBookRecord;

  { Every book the user has opened, recognised by a fingerprint of its content, or, when
    the content changed (an edited file), by its path. Owns its records; a record dropped
    by a read stays allocated until Destroy (callers may still hold it); only Remove frees
    one at once.
    Every running copy shares the file. Every read of it (Create, Reload, OpenBook, Save)
    merges it into memory, and a save writes the file as it is then with this run's changes
    and removals laid over it: after a read, memory holds the file's records plus this
    run's unsaved changes. The merge rules:
    - Two groups. A record's own values merge in two groups, each on its own: the place
      (Position, TextLength, PlaceExcerpt), which only SetPlace changes, and the details
      (Path, Title, LastRead, Encoding, TocPattern), which OpenBook, SetEncoding and
      SetTocPattern change. A group this run changed wins over the file's as a whole; a
      group it did not change follows the file. So changing a detail never writes this
      run's old place over another copy's, nor a new place another copy's details.
    - Records. A record only the file has is added, unless this run removed it (it stays
      removed until saved). A record the file lacks is kept when this run changed either
      group, when it is the book being read (Reading) or when the file is a rebuild
      (below); otherwise another copy removed it and it is dropped. A kept record is
      written back: one that was untouched gets both groups marked; one already marked
      keeps its one group (the other group keeps the values memory has).
    - Bookmarks merge one by one, by Id, whether or not their record changed: one added,
      renamed or removed by this run wins over the file's; the file's others are taken as
      the file has them; one this run has not changed that the file no longer has was
      removed elsewhere and goes, except in a rebuild and in a record kept although the
      file lacks it: there every bookmark is kept and marked changed. A bookmark change
      makes the library dirty without marking its record changed, so adding one never
      writes this run's place over another copy's. Bookmarks are values: callers hold
      copies and name them by Id (from a GUID, so two copies never give theirs the same
      one), so a merge never leaves anyone holding a freed object.
    - Reading time adds up: AddReadingTime makes the library dirty without marking the
      record changed; every read takes the file's time as the base of every record,
      changed or not; a save writes the base plus what this run added since its last save.
      So the time of several copies is summed, and accruing it never writes this run's
      place over another copy's.
    - Identity and rebuilds. The file carries a library id. A read that finds an id other
      than the last one this run saw or created takes the file for another copy's rebuild
      (that copy found the file damaged and wrote its own records), not for a record of
      removals: nothing of this run's that the file lacks is dropped. A read that finds the
      file missing, corrupt or without an id makes the next save write under a new id, but
      this run keeps the id it knew for later reads to compare with; a file without an id
      is never a rebuild.
    - Damage. A read that finds the file corrupt renames it aside (SetAsideCount counts
      those after Create). A read that finds the file corrupt or missing while memory holds
      records makes the library dirty, so the next save writes memory back as a new
      library, just as a save that finds the damage itself does: a file damaged or deleted
      while this copy idles is recreated from what it holds, not only one damaged while it
      saves. A file that cannot be read now leaves memory alone, and no save writes over
      it.
    - Newer format. A read that sees a "version" above LibraryFormat sets NewerFormat:
      memory still merges what this build understands, but no save writes the file for the
      rest of the run, since this build would drop what the newer one added.
    - One save at a time. A save holds <file>.lock from its read to its write, so no copy
      writes between another's read and write (the later write would drop the earlier
      one's changes). A save that does not get the lock in LibrarySaveWaitMs writes nothing
      and keeps every mark, as one that cannot read the file does (SkippedSaves counts both).
    A successful save clears every mark: the place and details groups, the bookmarks'
    Changed flags, the removals and the time added. }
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
    FSkippedSaves: Integer;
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
    { Stores the place and the text there (AExcerpt, UTF-8). }
    procedure SetPlace(ABook: TBookRecord; APos, ATextLength: Integer; const AExcerpt: string);
    procedure SetEncoding(ABook: TBookRecord; const AEncoding: string);
    procedure SetTocPattern(ABook: TBookRecord; const APattern: string);
    { Adds to ABook's reading time (nothing for ASeconds <= 0). Makes the library dirty
      without marking the record changed. }
    procedure AddReadingTime(ABook: TBookRecord; ASeconds: Integer);
    { Copies of ABook's bookmarks, sorted by Position, then Created. }
    function Bookmarks(ABook: TBookRecord): TBookmarks;
    { The new bookmark's id; '' (and nothing added) when a bookmark of ABook stored in a
      text of ATextLength already sits at APos. Bookmarks stored in a text of another length
      are not compared: where they lie in this text is the caller's to judge (the session
      relocates them by their excerpts). Raises EInOutError when the system gives no GUID
      for the id. }
    function AddBookmark(ABook: TBookRecord; APos, ATextLength: Integer;
      const AExcerpt: string; ANow: TDateTime): string;
    { False when ABook has no bookmark AId. }
    function RenameBookmark(ABook: TBookRecord; const AId, AName: string): Boolean;
    function RemoveBookmark(ABook: TBookRecord; const AId: string): Boolean;
    function RestoredPosition(ABook: TBookRecord; ANewLength: Integer): Integer;
    function Recent(AMax: Integer): TBookRecords;
    procedure Remove(ABook: TBookRecord);
    { Reads the file again as a save does, without writing. A file found missing or corrupt
      while memory holds records makes the library dirty: the next save writes it back. }
    procedure Reload;
    { Reads the file again and writes it merged with this run's changes, holding the
      file's lock (TFileLock) from the read to the write. No-op when nothing changed; when
      another copy holds the lock past LibrarySaveWaitMs, or the file cannot be read now (it
      may be intact on disk): Dirty stays True, SkippedSaves counts it and the next save
      tries again; and once NewerFormat is set (Dirty stays True). Raises when writing
      fails, and at once when the lock file cannot be created or written at all (see
      TFileLock.Acquire); Dirty then stays True. }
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
    { Saves in a row that wrote nothing although the library was dirty: the file could not
      be read, or another copy held the lock past LibrarySaveWaitMs. 0 after a save that
      wrote. A save that raises, and one held back by NewerFormat, leave it as it is. }
    property SkippedSaves: Integer read FSkippedSaves;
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

{ A new GUID as 32 lower-case hex digits: unique even for copies started at once.
  AWhat names the id in the exception raised when none can be created. }
function NewGuidHex(const AWhat: string): string;
var
  G: TGUID;
begin
  if CreateGUID(G) <> 0 then
    raise EInOutError.Create('Cannot create ' + AWhat);
  // GUIDToString gives '{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}'
  Result := LowerCase(StringReplace(Copy(GUIDToString(G), 2, 36), '-', '', [rfReplaceAll]));
end;

function NewLibraryId: string;
begin
  Result := NewGuidHex('a library id');
end;

{ 'm' + 16 lower-case hex digits of a new GUID: not Random, which draws the same sequence
  in every process, so two running copies would give their bookmarks the same ids. }
function NewMarkId: string;
begin
  Result := 'm' + Copy(NewGuidHex('a bookmark id'), 1, 16);
end;

function TitleOf(const APath: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(APath), '');
end;

function TBookRecord.Touched: Boolean;
begin
  Result := PlaceTouched or DetailsTouched;
end;

function TBookRecord.GetReadSeconds: Integer;
var
  V: Int64;
begin
  V := Int64(ReadBase) + ReadPending;
  if V > High(Integer) then
    V := High(Integer);
  Result := Integer(V);
end;

function MarkIndex(ABook: TBookRecord; const AId: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(ABook.Marks) do
    if ABook.Marks[I].Mark.Id = AId then
      Exit(I);
  Result := -1;
end;

function IsMarkRemoved(ABook: TBookRecord; const AId: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(ABook.RemovedMarks) do
    if ABook.RemovedMarks[I] = AId then
      Exit(True);
  Result := False;
end;

{ A bookmark as the file has it; False when it has no id. }
function ReadMark(AItem: TJSONObject; out AMark: TBookmark): Boolean;
begin
  AMark.Id := JsonStr(AItem, 'id', '');
  AMark.Position := JsonInt(AItem, 'position', 0, 0, High(Integer));
  AMark.TextLength := JsonInt(AItem, 'textLength', 0, 0, High(Integer));
  AMark.Name := JsonStr(AItem, 'name', '');
  AMark.Excerpt := JsonStr(AItem, 'excerpt', '');
  AMark.Created := ParseStamp(JsonStr(AItem, 'created', ''));
  Result := AMark.Id <> '';
end;

{ Lays the file's bookmarks of ABook (AItems; nil when the file has none) and ABook's
  over each other, one by one by id: one added, renamed or removed by this run wins; the
  file's others are taken as the file has them; one this run has not changed that the file
  lacks was removed elsewhere and goes, unless the file is a rebuild: then it is kept and
  marked changed, so it is written back. The first of two with the same id in the file
  wins. True when it marked one. }
function MergeMarks(ABook: TBookRecord; AItems: TJSONArray; ARebuilt: Boolean): Boolean;
var
  Merged: array of TBookRecord.TMarkEntry;
  Mark: TBookmark;
  I, K, N: Integer;

  function Taken(const AId: string): Boolean;
  var
    J: Integer;
  begin
    for J := 0 to N - 1 do
      if Merged[J].Mark.Id = AId then
        Exit(True);
    Result := False;
  end;

begin
  Result := False;
  N := 0;
  Merged := nil;
  if AItems <> nil then
    SetLength(Merged, Length(ABook.Marks) + AItems.Count)
  else
    SetLength(Merged, Length(ABook.Marks));
  if AItems <> nil then
    for I := 0 to AItems.Count - 1 do
    begin
      if not (AItems[I] is TJSONObject) or not ReadMark(TJSONObject(AItems[I]), Mark) then
        Continue;
      if Taken(Mark.Id) or IsMarkRemoved(ABook, Mark.Id) then
        Continue;   // a duplicate in the file, or removed by this run
      K := MarkIndex(ABook, Mark.Id);
      if (K >= 0) and ABook.Marks[K].Changed then
        Merged[N] := ABook.Marks[K]
      else
      begin
        Merged[N].Mark := Mark;
        Merged[N].Changed := False;
      end;
      Inc(N);
    end;
  // this run's bookmarks the file lacks
  for K := 0 to High(ABook.Marks) do
  begin
    if Taken(ABook.Marks[K].Mark.Id) then
      Continue;
    if not ABook.Marks[K].Changed then
    begin
      if not ARebuilt then
        Continue;   // removed elsewhere
      ABook.Marks[K].Changed := True;
      Result := True;
    end;
    Merged[N] := ABook.Marks[K];
    Inc(N);
  end;
  SetLength(Merged, N);
  ABook.Marks := Merged;
end;

{ ABook is kept although the file lacks it: its bookmarks go back with it. True when it
  marked one. }
function KeepMarks(ABook: TBookRecord): Boolean;
var
  K: Integer;
begin
  Result := False;
  for K := 0 to High(ABook.Marks) do
    if not ABook.Marks[K].Changed then
    begin
      ABook.Marks[K].Changed := True;
      Result := True;
    end;
end;

{ Insertion sort: stable, by Position, then Created. }
procedure SortMarks(var AMarks: TBookmarks);
var
  I, J: Integer;
  Tmp: TBookmark;
begin
  for I := 1 to High(AMarks) do
  begin
    Tmp := AMarks[I];
    J := I - 1;
    while (J >= 0) and ((AMarks[J].Position > Tmp.Position) or
      ((AMarks[J].Position = Tmp.Position) and (AMarks[J].Created > Tmp.Created))) do
    begin
      AMarks[J + 1] := AMarks[J];
      Dec(J);
    end;
    AMarks[J + 1] := Tmp;
  end;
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

{ Reads the file and merges it into memory: of a record the file has, the place and the
  details each take the file's values unless this run changed them; a record only the file
  has is added (unless this run removed it); a record this run has changed in neither group
  that the file no longer has (another copy removed it) is dropped, unless it is the book
  being read or the file is a rebuild: such a record is marked changed in both groups, so
  the next save writes it back. Every record the file has takes the file's reading time as
  its base, keeping the time this run added, and its bookmarks merge one by one
  (MergeMarks); the bookmarks of a record kept although the file lacks it are all marked
  changed. The first of two records with the same fingerprint wins.
  Memory is left alone unless the result is jlOk; a file found missing, or corrupt (and
  set aside), while memory holds records makes the library dirty, so the next save writes
  memory back. }
function TLibrary.ReadFile: TJsonLoadResult;
var
  Root, Item: TJSONObject;
  Books, MarkItems: TJSONArray;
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
  begin
    FNeedsNewId := True;
    // what memory holds is all that is left of the library: the next save writes it back
    if Length(FBooks) > 0 then
      FDirty := True;
  end;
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
      // bookmarks merge one by one, whether or not the record is changed
      Data := Item.Find('bookmarks');
      MarkItems := nil;
      if Data is TJSONArray then
        MarkItems := TJSONArray(Data);
      if MergeMarks(Rec, MarkItems, Rebuilt) then
        FDirty := True;
      // reading time adds up: the file's is the base, changed or not; pending stays
      Rec.ReadBase := JsonInt(Item, 'readSeconds', 0, 0, High(Integer));
      // the place and the details each follow the file unless this run changed them
      if not Rec.PlaceTouched then
      begin
        Rec.Position := JsonInt(Item, 'position', 0, 0, High(Integer));
        Rec.TextLength := JsonInt(Item, 'textLength', 0, 0, High(Integer));
        Rec.PlaceExcerpt := JsonStr(Item, 'placeExcerpt', '');
      end;
      if not Rec.DetailsTouched then
      begin
        Rec.Path := JsonStr(Item, 'path', '');
        Rec.Title := JsonStr(Item, 'title', '');
        Rec.Encoding := JsonStr(Item, 'encoding', 'auto');
        Rec.LastRead := ParseStamp(JsonStr(Item, 'lastRead', ''));
        Rec.TocPattern := JsonStr(Item, 'tocPattern', '');
      end;
    end;
  finally
    Root.Free;
  end;
  for I := High(FBooks) downto 0 do
    if not FBooks[I].OnDisk then
    begin
      if not FBooks[I].Touched then
        if Rebuilt or (FBooks[I] = FReading) then
        begin
          // not removed elsewhere (a rebuild), or open in this copy: kept and written back
          FBooks[I].PlaceTouched := True;
          FBooks[I].DetailsTouched := True;
          FDirty := True;
        end
        else
        begin
          Retire(I);
          Continue;
        end;
      // kept although the file lacks it: its bookmarks go back with it
      if KeepMarks(FBooks[I]) then
        FDirty := True;
    end;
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
      Result.DetailsTouched := True;
    end;
  end;
  if Result = nil then
  begin
    Result := TBookRecord.Create;
    Result.Fingerprint := Fp;
    Result.Encoding := 'auto';
    Add(Result);
    ACreated := True;
    Result.DetailsTouched := True;
  end;
  Unremove(Fp);
  // only a real change marks the details: unchanged ones keep following the file; the
  // place is SetPlace's alone
  if Result.Path <> APath then
  begin
    Result.Path := APath;
    Result.DetailsTouched := True;
  end;
  if Result.Title <> TitleOf(APath) then
  begin
    Result.Title := TitleOf(APath);
    Result.DetailsTouched := True;
  end;
  if Result.LastRead <> ANow then
  begin
    Result.LastRead := ANow;
    Result.DetailsTouched := True;
  end;
  if Result.Touched then
    FDirty := True;
end;

{ Marks the place changed, not the details. }
procedure TLibrary.SetPlace(ABook: TBookRecord; APos, ATextLength: Integer;
  const AExcerpt: string);
begin
  if (ABook.Position = APos) and (ABook.TextLength = ATextLength) and
    (ABook.PlaceExcerpt = AExcerpt) then
    Exit;
  ABook.Position := APos;
  ABook.TextLength := ATextLength;
  ABook.PlaceExcerpt := AExcerpt;
  ABook.PlaceTouched := True;
  FDirty := True;
end;

{ Marks the details changed, not the place. }
procedure TLibrary.SetTocPattern(ABook: TBookRecord; const APattern: string);
begin
  if ABook.TocPattern = APattern then
    Exit;
  ABook.TocPattern := APattern;
  ABook.DetailsTouched := True;
  FDirty := True;
end;

{ Pending, not a change of the record: the save adds it to the file's time. }
procedure TLibrary.AddReadingTime(ABook: TBookRecord; ASeconds: Integer);
var
  V: Int64;
begin
  if ASeconds <= 0 then
    Exit;
  V := Int64(ABook.ReadPending) + ASeconds;
  if V > High(Integer) then
    V := High(Integer);
  if V = ABook.ReadPending then
    Exit;
  ABook.ReadPending := Integer(V);
  FDirty := True;
end;

function TLibrary.Bookmarks(ABook: TBookRecord): TBookmarks;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ABook.Marks));
  for I := 0 to High(ABook.Marks) do
    Result[I] := ABook.Marks[I].Mark;
  SortMarks(Result);
end;

{ A bookmark change makes the library dirty but leaves the record unchanged: the place
  keeps following the file. }
function TLibrary.AddBookmark(ABook: TBookRecord; APos, ATextLength: Integer;
  const AExcerpt: string; ANow: TDateTime): string;
var
  I: Integer;
  Entry: TBookRecord.TMarkEntry;
begin
  for I := 0 to High(ABook.Marks) do
    if (ABook.Marks[I].Mark.TextLength = ATextLength) and
      (ABook.Marks[I].Mark.Position = APos) then
      Exit('');
  repeat
    Result := NewMarkId;
  until (MarkIndex(ABook, Result) < 0) and not IsMarkRemoved(ABook, Result);
  Entry.Mark.Id := Result;
  Entry.Mark.Position := APos;
  Entry.Mark.TextLength := ATextLength;
  Entry.Mark.Name := '';
  Entry.Mark.Excerpt := AExcerpt;
  Entry.Mark.Created := ANow;
  Entry.Changed := True;
  SetLength(ABook.Marks, Length(ABook.Marks) + 1);
  ABook.Marks[High(ABook.Marks)] := Entry;
  FDirty := True;
end;

function TLibrary.RenameBookmark(ABook: TBookRecord; const AId, AName: string): Boolean;
var
  K: Integer;
begin
  K := MarkIndex(ABook, AId);
  if K < 0 then
    Exit(False);
  Result := True;
  if ABook.Marks[K].Mark.Name = AName then
    Exit;
  ABook.Marks[K].Mark.Name := AName;
  ABook.Marks[K].Changed := True;
  FDirty := True;
end;

function TLibrary.RemoveBookmark(ABook: TBookRecord; const AId: string): Boolean;
var
  J, K: Integer;
begin
  K := MarkIndex(ABook, AId);
  if K < 0 then
    Exit(False);
  for J := K to High(ABook.Marks) - 1 do
    ABook.Marks[J] := ABook.Marks[J + 1];
  SetLength(ABook.Marks, Length(ABook.Marks) - 1);
  if not IsMarkRemoved(ABook, AId) then
  begin
    SetLength(ABook.RemovedMarks, Length(ABook.RemovedMarks) + 1);
    ABook.RemovedMarks[High(ABook.RemovedMarks)] := AId;
  end;
  FDirty := True;
  Result := True;
end;

{ Marks the details changed, not the place. }
procedure TLibrary.SetEncoding(ABook: TBookRecord; const AEncoding: string);
begin
  if ABook.Encoding = AEncoding then
    Exit;
  ABook.Encoding := AEncoding;
  ABook.DetailsTouched := True;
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
  Lock: TFileLock;
  Root, Item, MarkItem: TJSONObject;
  Books, MarkItems: TJSONArray;
  I, K: Integer;
  FileState: TJsonLoadResult;
  Rec: TBookRecord;
  Marks: TBookmarks;
begin
  if not FDirty then
    Exit;
  // the read, the merge and the write go together: no other copy writes in between
  if not TFileLock.Acquire(FFileName, LibrarySaveWaitMs, Lock) then
  begin
    Inc(FSkippedSaves);   // another copy holds the file; a later save tries again
    Exit;
  end;
  try
    FileState := ReadFile;
    if FileState = jlUnreadable then
    begin
      Inc(FSkippedSaves);   // never write over what cannot be read; a later save tries again
      Exit;
    end;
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
        Item.Add('placeExcerpt', Rec.PlaceExcerpt);
        Item.Add('encoding', Rec.Encoding);
        Item.Add('lastRead', FormatStamp(Rec.LastRead));
        Item.Add('tocPattern', Rec.TocPattern);
        Item.Add('readSeconds', Rec.ReadSeconds);
        MarkItems := TJSONArray.Create;
        Item.Add('bookmarks', MarkItems);
        Marks := Bookmarks(Rec);
        for K := 0 to High(Marks) do
        begin
          MarkItem := TJSONObject.Create;
          MarkItem.Add('id', Marks[K].Id);
          MarkItem.Add('position', Marks[K].Position);
          MarkItem.Add('textLength', Marks[K].TextLength);
          MarkItem.Add('name', Marks[K].Name);
          MarkItem.Add('excerpt', Marks[K].Excerpt);
          MarkItem.Add('created', FormatStamp(Marks[K].Created));
          MarkItems.Add(MarkItem);
        end;
        Books.Add(Item);
      end;
      SaveJsonObjectAtomic(FFileName, Root);
    finally
      Root.Free;
    end;
  finally
    Lock.Free;
  end;
  // written: the file's values win again until this run changes a record or a bookmark,
  // and the time added so far is in the file's
  for I := 0 to High(FBooks) do
  begin
    Rec := FBooks[I];
    Rec.PlaceTouched := False;
    Rec.DetailsTouched := False;
    Rec.ReadBase := Rec.ReadSeconds;
    Rec.ReadPending := 0;
    for K := 0 to High(Rec.Marks) do
      Rec.Marks[K].Changed := False;
    Rec.RemovedMarks := nil;
  end;
  FRemoved := nil;
  FDirty := False;
  FSkippedSaves := 0;
end;

end.
