unit tyreader.session;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  tyreader.encoding, tyreader.textdoc, tyreader.bookshelf;

type
  { The book that is open right now. Owns its document; does not own the library. }
  TReaderSession = class
  private
    FLibrary: TLibrary;
    FDoc: TTextDoc;
    FBook: TBookRecord;
    FStartPos: Integer;
    FPos: Integer;
    function GetIsOpen: Boolean;
    procedure StorePosition;
    procedure CloseBook;
  public
    constructor Create(ALibrary: TLibrary);
    destructor Destroy; override;
    { Closes the current book first; a failure to save it does not stop the open
      (the position stays in memory and the library stays dirty). }
    function Open(const APath: string; ANow: TDateTime; out AError: string): Boolean;
    { Raises when the library cannot be saved; the book is closed anyway. }
    procedure Close;
    function ChangeEncoding(AEncoding: TBookEncoding; out AError: string): Boolean;
    procedure NotePosition(APos: Integer);
    { Raises when the library cannot be saved. }
    procedure Flush;
    property IsOpen: Boolean read GetIsOpen;
    property Doc: TTextDoc read FDoc;
    property Book: TBookRecord read FBook;
    property StartPos: Integer read FStartPos;
  end;

implementation

uses
  SysUtils, tyreader.formats;

function Msg(const AText: UTF8String): string;
begin
  Result := AText;
end;

function Scaled(APos, AOldLength, ANewLength: Integer): Integer;
begin
  if AOldLength = ANewLength then
    Result := APos
  else if AOldLength > 0 then
    Result := Round(Int64(APos) / AOldLength * ANewLength)
  else
    Result := 0;
  if Result > ANewLength then
    Result := ANewLength;
  if Result < 0 then
    Result := 0;
end;

constructor TReaderSession.Create(ALibrary: TLibrary);
begin
  inherited Create;
  FLibrary := ALibrary;
end;

destructor TReaderSession.Destroy;
begin
  try
    Close;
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

procedure TReaderSession.StorePosition;
begin
  if FBook <> nil then
    FLibrary.SetPosition(FBook, FPos, FDoc.Length);
end;

procedure TReaderSession.CloseBook;
begin
  StorePosition;
  FreeAndNil(FDoc);
  FBook := nil;
  FStartPos := 0;
  FPos := 0;
end;

procedure TReaderSession.Close;
begin
  CloseBook;
  FLibrary.Save;
end;

function TReaderSession.Open(const APath: string; ANow: TDateTime;
  out AError: string): Boolean;
var
  Rec: TBookRecord;
  Content: TBookContent;
  CountBefore: Integer;
begin
  Result := False;
  AError := '';
  CloseBook;
  try
    FLibrary.Save;
  except
    on Exception do
      ;  // stays dirty; a later save retries
  end;
  CountBefore := FLibrary.Count;
  Rec := FLibrary.OpenBook(APath, ANow);
  if Rec = nil then
  begin
    AError := Msg('无法读取文件。');
    Exit;
  end;
  if not LoadBook(APath, NameToEncoding(Rec.Encoding), Content, AError) then
  begin
    if FLibrary.Count > CountBefore then
      FLibrary.Remove(Rec);  // do not keep a record of a book that cannot be read
    Exit;
  end;
  FDoc := TTextDoc.Create(Content.Text);
  FBook := Rec;
  FStartPos := FLibrary.RestoredPosition(Rec, FDoc.Length);
  FPos := FStartPos;
  Result := True;
end;

function TReaderSession.ChangeEncoding(AEncoding: TBookEncoding;
  out AError: string): Boolean;
var
  Content: TBookContent;
  NewDoc: TTextDoc;
begin
  AError := '';
  if FBook = nil then
  begin
    AError := Msg('没有打开的书。');
    Exit(False);
  end;
  if not LoadBook(FBook.Path, AEncoding, Content, AError) then
    Exit(False);
  NewDoc := TTextDoc.Create(Content.Text);
  FStartPos := Scaled(FPos, FDoc.Length, NewDoc.Length);
  FPos := FStartPos;
  FDoc.Free;
  FDoc := NewDoc;
  FLibrary.SetEncoding(FBook, EncodingToName(AEncoding));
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

end.
