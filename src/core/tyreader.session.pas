unit tyreader.session;

{$mode objfpc}{$H+}

interface

uses
  tyreader.encoding, tyreader.textdoc, tyreader.bookshelf, tyreader.toc, tyreader.hanconv;

const
  BookmarkExcerptChars = 30;   // also used for PlaceExcerpt

{ Where a stored place is in a text that may have changed. Same length: APos. Otherwise, when
  AExcerpt <> '' and ADoc.Excerpt(APos, BookmarkExcerptChars) starts with it (text appended
  after, or changed only after, the place): APos, clamped. Otherwise:
  ScalePosition(APos, AOldLength, ADoc.Length). AExcerpt is UTF-8, as the library keeps it;
  the two are compared as decoded text, both converted to simplified: an excerpt stored while
  the book showed another conversion matches too. }
function RelocatePosition(ADoc: TTextDoc; APos, AOldLength: Integer;
  const AExcerpt: string): Integer;

type
  { Why Open or ChangeEncoding failed; the interface chooses the words. seBadFormat from
    ChangeEncoding also means the book's format fixes its encoding. }
  TSessionError = (seNone, seMissing, seUnreadable, seBadFormat, seNoBook);

  { The book that is open right now. Owns its document; does not own the library.
    The bookmark and TOC methods change the library only: Flush saves it. }
  TReaderSession = class
  private
    FLibrary: TLibrary;
    FDoc: TTextDoc;
    FBook: TBookRecord;
    FStartPos: Integer;
    FPos: Integer;
    FStoredPos: Integer;      // the place last stored or restored,
    FStoredLength: Integer;   // and the length of the text it was in
    FToc: TTocEntries;
    FTocTruncated: Boolean;
    FOwnChapters: TTocEntries;   // the chapters the book's format gave; nil for TXT
    FFixedEncoding: Boolean;     // the book's format fixes its encoding
    FConversion: THanConversion;
    FOriginal: UnicodeString;    // the open book's normalized text before conversion; with
                                 // hcNone the same string as FDoc.Text, not a copy
    function GetIsOpen: Boolean;
    function GetCanChangeEncoding: Boolean;
    function KnownEncoding(const APath, AFingerprint: string): TBookEncoding;
    procedure StorePosition;
    procedure UseOwnChapters;
    procedure BuildBookToc;
    procedure CloseBook;
  public
    constructor Create(ALibrary: TLibrary);
    destructor Destroy; override;
    { Loads the new book first. On failure the open book stays open and untouched, and AError
      says why. On success the previous book's place is stored, the new one becomes the open
      book, its TOC is built, and the library is saved at once (a failure leaves it dirty). }
    function Open(const APath: string; ANow: TDateTime; out AError: TSessionError): Boolean;
    { Closes the book and saves the library, waiting up to AWaitMs for another copy's lock
      (TLibrary.Save). Raises when the library cannot be saved; the book is closed anyway.
      Freed, the session closes with one try for the lock, no wait: an owner that would wait
      closes it first (the main window does, at its close). }
    procedure Close(AWaitMs: Integer = LibrarySaveWaitMs);
    { Also rebuilds the TOC. On failure nothing changes: seNoBook with no book, seBadFormat
      when the book's format fixes its encoding (CanChangeEncoding is False). }
    function ChangeEncoding(AEncoding: TBookEncoding; out AError: TSessionError): Boolean;
    procedure NotePosition(APos: Integer);
    { Stores the place, when it moved, and saves. Raises when the library cannot be saved. }
    procedure Flush;
    { Builds with APattern first; on success stores it for the book and replaces Toc; on
      failure nothing changes, and AError is the regex engine's message ('' with no book).
      '' = automatic: the chapters the book's format gave, else the ones found in the text. }
    function SetTocPattern(const APattern: UnicodeString; out AError: string): Boolean;
    { The open book's bookmarks with Position mapped into the open text by RelocatePosition
      (and TextLength its length), sorted by that Position; empty when no book is open. }
    function Bookmarks: TBookmarks;
    { The new bookmark's id; '' when one of Bookmarks already sits at APos (or no book is
      open). Raises EInOutError when the system gives no id (TLibrary.AddBookmark). }
    function AddBookmark(APos: Integer; ANow: TDateTime): string;
    function RenameBookmark(const AId, AName: string): Boolean;
    function RemoveBookmark(const AId: string): Boolean;
    { A global setting, kept across books (also set with no book open). Rebuilds Doc from the
      unconverted text and the TOC on it; the text keeps its length, so StartPos, the noted
      place, bookmarks and TOC positions stay where they are. The caller gives its view the
      new Doc at once: the old one is freed. }
    procedure SetConversion(AMode: THanConversion);
    procedure AddReadingTime(ASeconds: Integer);
    function ReadSeconds: Integer;   // 0 when no book is open
    property IsOpen: Boolean read GetIsOpen;
    { False with no book or when the book's format fixes its encoding (UMD, EPUB). }
    property CanChangeEncoding: Boolean read GetCanChangeEncoding;
    property Doc: TTextDoc read FDoc;
    property Book: TBookRecord read FBook;
    property StartPos: Integer read FStartPos;
    property Toc: TTocEntries read FToc;   // empty when no book is open
    property TocTruncated: Boolean read FTocTruncated;
    property Conversion: THanConversion read FConversion;   // hcNone until set
  end;

implementation

uses
  SysUtils, tyreader.formats;

function SessionError(AError: TLoadError): TSessionError;
begin
  case AError of
    leNone: Result := seNone;
    leMissing: Result := seMissing;
    leUnreadable: Result := seUnreadable;
  else
    Result := seBadFormat;
  end;
end;

{ The document of ARaw as AMode shows it, and in AOriginal its normalized text before
  conversion. With hcNone the two are one string. }
function NewDocument(const ARaw: UnicodeString; AMode: THanConversion;
  out AOriginal: UnicodeString): TTextDoc;
var
  Plain: TTextDoc;
begin
  Plain := TTextDoc.Create(ARaw);
  AOriginal := Plain.Text;
  if AMode = hcNone then
    Exit(Plain);
  try
    // same length and the same line breaks: the paragraphs are the same
    Result := TTextDoc.Create(ConvertHan(AOriginal, AMode));
  finally
    Plain.Free;   // its text lives on in AOriginal
  end;
end;

function RelocatePosition(ADoc: TTextDoc; APos, AOldLength: Integer;
  const AExcerpt: string): Integer;
var
  Old: UnicodeString;
begin
  if (AOldLength <> ADoc.Length) and (AExcerpt <> '') then
  begin
    Result := APos;
    if Result > ADoc.Length then
      Result := ADoc.Length;
    if Result < 0 then
      Result := 0;
    // the excerpt never splits a surrogate pair, so a prefix of it ends on a whole character
    Old := ConvertHan(UTF8Decode(AExcerpt), hcSimplified);
    if (Old <> '') and (ConvertHan(Copy(ADoc.Excerpt(Result, BookmarkExcerptChars), 1,
      Length(Old)), hcSimplified) = Old) then
      Exit;
  end;
  Result := ScalePosition(APos, AOldLength, ADoc.Length);
end;

constructor TReaderSession.Create(ALibrary: TLibrary);
begin
  inherited Create;
  FLibrary := ALibrary;
end;

destructor TReaderSession.Destroy;
begin
  try
    Close(0);   // the owner has had its wait, in Close
  except
    on Exception do
      ;  // nobody is left to tell
  end;
  inherited Destroy;
end;

function TReaderSession.GetIsOpen: Boolean;
begin
  Result := FBook <> nil;
end;

function TReaderSession.GetCanChangeEncoding: Boolean;
begin
  Result := (FBook <> nil) and not FFixedEncoding;
end;

{ The encoding the library has for the book at APath: its record by fingerprint, else the
  one last read at that path (an edited file), as TLibrary.OpenBook finds them; beAuto for
  a book it does not know. }
function TReaderSession.KnownEncoding(const APath, AFingerprint: string): TBookEncoding;
var
  Books: TBookRecords;
  ByPath: TBookRecord;
  I: Integer;
begin
  Books := FLibrary.Recent(FLibrary.Count);   // newest first; equals in the library's order
  ByPath := nil;
  for I := 0 to High(Books) do
  begin
    if Books[I].Fingerprint = AFingerprint then
      Exit(NameToEncoding(Books[I].Encoding));
    if (ByPath = nil) and SameFileName(Books[I].Path, APath) then
      ByPath := Books[I];
  end;
  if ByPath <> nil then
    Result := NameToEncoding(ByPath.Encoding)
  else
    Result := beAuto;
end;

{ Only a place that moved since it was last stored or restored is stored: an idle copy never
  writes its old place over a newer one another copy saved. }
procedure TReaderSession.StorePosition;
begin
  if FBook = nil then
    Exit;
  if (FPos = FStoredPos) and (FDoc.Length = FStoredLength) then
    Exit;
  FLibrary.SetPlace(FBook, FPos, FDoc.Length,
    UTF8Encode(FDoc.Excerpt(FPos, BookmarkExcerptChars)));
  FStoredPos := FPos;
  FStoredLength := FDoc.Length;
end;

{ The chapters the book's format gave become the TOC: a copy, at most MaxTocEntries of them,
  as BuildToc would list, the titles converted as the text is. }
procedure TReaderSession.UseOwnChapters;
var
  N, I: Integer;
begin
  N := Length(FOwnChapters);
  FTocTruncated := N > MaxTocEntries;
  if FTocTruncated then
    N := MaxTocEntries;
  FToc := Copy(FOwnChapters, 0, N);
  for I := 0 to High(FToc) do
    FToc[I].Title := ConvertHan(FToc[I].Title, FConversion);
end;

{ The stored rule keeps the characters it was typed in; it is used converted as the text is,
  so a rule typed in simplified finds the chapters shown in traditional, and the other way
  round. Regex syntax is ASCII and the conversion is one unit for one: the rule's structure
  stays. }
procedure TReaderSession.BuildBookToc;
var
  Error: string;
begin
  if (FBook.TocPattern = '') and (FOwnChapters <> nil) then
  begin
    UseOwnChapters;
    Exit;
  end;
  // a stored rule that no longer compiles (the file was edited by hand): automatic
  if not BuildToc(FDoc, ConvertHan(UTF8Decode(FBook.TocPattern), FConversion), FToc,
    FTocTruncated, Error) then
    if FOwnChapters <> nil then
      UseOwnChapters
    else
      BuildToc(FDoc, '', FToc, FTocTruncated, Error);
end;

procedure TReaderSession.CloseBook;
begin
  StorePosition;
  FLibrary.Reading := nil;
  FreeAndNil(FDoc);
  FOriginal := '';
  FBook := nil;
  FStartPos := 0;
  FPos := 0;
  FStoredPos := 0;
  FStoredLength := 0;
  FToc := nil;
  FTocTruncated := False;
  FOwnChapters := nil;
  FFixedEncoding := False;
end;

procedure TReaderSession.Close(AWaitMs: Integer);
begin
  CloseBook;
  FLibrary.Save(AWaitMs);
end;

function TReaderSession.Open(const APath: string; ANow: TDateTime;
  out AError: TSessionError): Boolean;
var
  Fp: string;
  Encoding: TBookEncoding;
  Content: TBookContent;
  NewDoc, OldDoc: TTextDoc;
  Rec: TBookRecord;
  Original: UnicodeString;
begin
  Result := False;
  AError := seNone;
  // until the new book has loaded, nothing here changes the open book or the library
  Fp := TLibrary.FingerprintOf(APath);
  if Fp = '' then
  begin
    if FileExists(APath) then
      AError := seUnreadable
    else
      AError := seMissing;
    Exit;
  end;
  FLibrary.Reload;   // another copy may have opened the book since, or changed its encoding
  Encoding := KnownEncoding(APath, Fp);
  AError := SessionError(LoadBook(APath, Encoding, Content));
  if AError <> seNone then
    Exit;
  // the text of a book with chapters of its own is normalized already: their places hold
  NewDoc := NewDocument(Content.Text, FConversion, Original);
  Content.Text := '';
  try
    Rec := FLibrary.OpenBook(APath, ANow);
  except
    NewDoc.Free;
    raise;
  end;
  if Rec = nil then
  begin
    // the file could not be read again; OpenBook changed nothing
    NewDoc.Free;
    AError := seUnreadable;
    Exit;
  end;
  // another copy changed the encoding since the reload: the record says what was used
  if NameToEncoding(Rec.Encoding) <> Encoding then
    FLibrary.SetEncoding(Rec, EncodingToName(Encoding));
  StorePosition;   // the previous book's place, in its own text
  OldDoc := FDoc;
  FDoc := NewDoc;
  FOriginal := Original;
  FBook := Rec;
  FOwnChapters := Content.Chapters;
  FFixedEncoding := Content.FixedEncoding;
  FLibrary.Reading := Rec;   // never dropped by a read of the library file while open
  OldDoc.Free;
  // after StorePosition: reopening the book being read starts where it was left
  FStartPos := RelocatePosition(FDoc, Rec.Position, Rec.TextLength, Rec.PlaceExcerpt);
  FPos := FStartPos;
  FStoredPos := FStartPos;
  FStoredLength := FDoc.Length;
  BuildBookToc;
  try
    FLibrary.Save;
  except
    on Exception do
      ;  // stays dirty; a later save retries
  end;
  Result := True;
end;

function TReaderSession.ChangeEncoding(AEncoding: TBookEncoding;
  out AError: TSessionError): Boolean;
var
  Content: TBookContent;
  NewDoc: TTextDoc;
  Original: UnicodeString;
begin
  AError := seNone;
  if FBook = nil then
  begin
    AError := seNoBook;
    Exit(False);
  end;
  if FFixedEncoding then
  begin
    AError := seBadFormat;
    Exit(False);
  end;
  AError := SessionError(LoadBook(FBook.Path, AEncoding, Content));
  if AError <> seNone then
    Exit(False);
  NewDoc := NewDocument(Content.Text, FConversion, Original);
  Content.Text := '';
  FStartPos := ScalePosition(FPos, FDoc.Length, NewDoc.Length);
  FPos := FStartPos;
  FDoc.Free;
  FDoc := NewDoc;
  FOriginal := Original;
  FOwnChapters := Content.Chapters;
  FFixedEncoding := Content.FixedEncoding;
  FLibrary.SetEncoding(FBook, EncodingToName(AEncoding));
  BuildBookToc;
  Result := True;
end;

procedure TReaderSession.NotePosition(APos: Integer);
begin
  if FBook = nil then
    Exit;
  if APos > FDoc.Length then
    APos := FDoc.Length;
  if APos < 0 then
    APos := 0;
  FPos := APos;
end;

procedure TReaderSession.Flush;
begin
  StorePosition;
  FLibrary.Save;
end;

function TReaderSession.SetTocPattern(const APattern: UnicodeString;
  out AError: string): Boolean;
var
  NewToc: TTocEntries;
  NewTruncated: Boolean;
begin
  AError := '';
  if FBook = nil then
    Exit(False);
  if (APattern = '') and (FOwnChapters <> nil) then
  begin
    FLibrary.SetTocPattern(FBook, '');
    UseOwnChapters;
    Exit(True);
  end;
  // used converted as the text is (BuildBookToc), stored as typed
  if not BuildToc(FDoc, ConvertHan(APattern, FConversion), NewToc, NewTruncated, AError) then
    Exit(False);
  FLibrary.SetTocPattern(FBook, UTF8Encode(APattern));
  FToc := NewToc;
  FTocTruncated := NewTruncated;
  Result := True;
end;

function TReaderSession.Bookmarks: TBookmarks;
var
  I, J: Integer;
  Tmp: TBookmark;
begin
  Result := nil;
  if FBook = nil then
    Exit;
  Result := FLibrary.Bookmarks(FBook);
  for I := 0 to High(Result) do
  begin
    Result[I].Position := RelocatePosition(FDoc, Result[I].Position, Result[I].TextLength,
      Result[I].Excerpt);
    Result[I].TextLength := FDoc.Length;
  end;
  // insertion sort: stable, so bookmarks at one place keep the library's order (by Created)
  for I := 1 to High(Result) do
  begin
    Tmp := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J].Position > Tmp.Position) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Tmp;
  end;
end;

function TReaderSession.AddBookmark(APos: Integer; ANow: TDateTime): string;
var
  Marks: TBookmarks;
  I: Integer;
begin
  Result := '';
  if FBook = nil then
    Exit;
  if APos > FDoc.Length then
    APos := FDoc.Length;
  if APos < 0 then
    APos := 0;
  // ruling R3: compared where the user sees them; the library's own check stays a safety net
  Marks := Bookmarks;
  for I := 0 to High(Marks) do
    if Marks[I].Position = APos then
      Exit;
  Result := FLibrary.AddBookmark(FBook, APos, FDoc.Length,
    UTF8Encode(FDoc.Excerpt(APos, BookmarkExcerptChars)), ANow);
end;

function TReaderSession.RenameBookmark(const AId, AName: string): Boolean;
begin
  Result := (FBook <> nil) and FLibrary.RenameBookmark(FBook, AId, AName);
end;

function TReaderSession.RemoveBookmark(const AId: string): Boolean;
begin
  Result := (FBook <> nil) and FLibrary.RemoveBookmark(FBook, AId);
end;

procedure TReaderSession.SetConversion(AMode: THanConversion);
var
  NewDoc: TTextDoc;
begin
  if AMode = FConversion then
    Exit;
  if FBook = nil then
  begin
    FConversion := AMode;
    Exit;
  end;
  if AMode = hcNone then
    NewDoc := TTextDoc.Create(FOriginal)
  else
    NewDoc := TTextDoc.Create(ConvertHan(FOriginal, AMode));
  FConversion := AMode;
  FDoc.Free;
  FDoc := NewDoc;
  if AMode = hcNone then
    FOriginal := FDoc.Text;   // one string again, not two equal ones
  BuildBookToc;
end;

procedure TReaderSession.AddReadingTime(ASeconds: Integer);
begin
  if FBook <> nil then
    FLibrary.AddReadingTime(FBook, ASeconds);
end;

function TReaderSession.ReadSeconds: Integer;
begin
  if FBook = nil then
    Result := 0
  else
    Result := FBook.ReadSeconds;
end;

end.
