unit tyreader.formats.epub;

{$mode objfpc}{$H+}

{ EPUB 2 and 3 books: the words of the spine's documents and the book's own chapters; pictures,
  styles and links are left out.

  META-INF/container.xml names the OPF (its first rootfile); the OPF's manifest and spine give
  the documents in reading order. Chapter titles come from the NCX the spine's toc attribute
  names, or else from the EPUB 3 navigation document (manifest properties "nav"); a file takes
  the first title given for it. When neither gives any title, each document is titled by its
  first h1-h3 with words, or else its <title>, or else has no chapter. XML is read with
  laz2_XMLRead, element names compared without their prefix; documents are turned into
  paragraphs by a forgiving tag scanner. }

interface

uses
  tyreader.encoding, tyreader.formats;

var
  { A document larger than this once unpacked is treated as missing (its size in the zip's
    directory is not trusted: unpacking stops there too), and a book's text may hold at most
    this many characters. Some converted novels are one document. Tests lower it. }
  EpubMaxEntryBytes: Int64 = 100 * 1024 * 1024;
  { The same for an XML entry -- container.xml, the OPF, the NCX, the navigation document,
    encryption.xml -- whose whole tree laz2 builds: a real NCX of 10,000 chapters is about
    3 MB. Tests lower it. }
  EpubMaxXmlBytes: Int64 = 8 * 1024 * 1024;
  { All the bytes one book may unpack, every entry read counted, a failed one for what it
    unpacked: twice EpubMaxEntryBytes. Once they are spent no further spine document is read;
    the text read so far is the book's. Tests lower it. }
  EpubMaxBookBytes: Int64 = 200 * 1024 * 1024;

{ The text and the chapters of an EPUB book; Encoding beUTF8, FixedEncoding. leUnreadable when
  the file cannot be read; leBadFormat when it is no zip, has no container or rootfile, its OPF
  cannot be read, its spine is empty, a document its spine reads is encrypted, or it has no
  text at all. Encrypted fonts and other entries the spine does not read are ignored. A spine
  document that is missing is skipped; the documents after the one that would pass
  EpubMaxBookBytes are left out. Never raises. }
function ImportEpub(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;

implementation

uses
  Classes, SysUtils, StrUtils, contnrs, zipper, laz2_DOM, laz2_XMLRead,
  tyreader.textdoc, tyreader.toc;

type
  EEpubDamaged = class(Exception);

  { A memory stream that refuses to grow past a limit. }
  TCappedStream = class(TMemoryStream)
  private
    FCap: Int64;
    FOverflowed: Boolean;
  public
    constructor Create(ACap: Int64);
    function Write(const Buffer; Count: LongInt): LongInt; override;
    property Overflowed: Boolean read FOverflowed;   // a write was refused
  end;

  { The zip, read once; entries unpacked one at a time into memory, out of a budget of
    EpubMaxBookBytes for the book. }
  TEpubZip = class(TUnZipper)
  private
    FInput: TStream;
    FUnpacked: TStream;
    FCap: Int64;              // the entry being unpacked may grow to this
    FBudget: Int64;           // the bytes the book may still unpack
    FBudgetSpent: Boolean;
    FByName, FByLowerName: TFPDataHashTable;
    procedure OpenInputStream(Sender: TObject; var AStream: TStream);
    procedure CloseInputStream(Sender: TObject; var AStream: TStream);
    procedure CreateEntryStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    procedure DoneEntryStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
  public
    constructor Create(AInput: TStream);
    destructor Destroy; override;
    { Raises when it is no zip. }
    procedure ReadDirectory;
    { The entry of that name, or else of that name in another case; nil when there is none. }
    function Find(const AName: string): TFullZipFileEntry;
    { False when the entry is missing, larger than AMax once unpacked, or damaged; and when it
      is larger than what the book may still unpack: BudgetSpent is then True. What it
      unpacked, whether it succeeded or not, comes off the budget. }
    function Read(const AName: string; AMax: Int64; out ABytes: RawByteString): Boolean;
    property BudgetSpent: Boolean read FBudgetSpent;
  end;

  { The first title given for each path. }
  TPathTitles = class
  private
    FIndex: TFPDataHashTable;
    FTitles: array of UnicodeString;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    { Nothing for an empty path or title, or a path that has a title already. }
    procedure Add(const APath: string; const ATitle: UnicodeString);
    function Find(const APath: string; out ATitle: UnicodeString): Boolean;
    property Count: Integer read FCount;
  end;

  { The book's text as it grows, never longer than a limit. }
  TBookText = class
  private
    FBuf: UnicodeString;
    FLen: Integer;
    FLimit: Int64;
    procedure Grow;
  public
    constructor Create(ALimit: Int64);
    procedure Add(C: WideChar);
    function Slice(AStart, ACount: Integer): UnicodeString;
    function Text: UnicodeString;
    property Len: Integer read FLen;
  end;

  { Turns one (X)HTML document into paragraphs at the end of a TBookText. }
  THtmlScanner = class
  private
    FS: UnicodeString;
    FN, FI: Integer;
    FBook: TBookText;
    FInPara, FPendingSpace, FInHead, FHeadingOpen: Boolean;
    FParaStart, FFirst: Integer;
    FHeading, FTitle: UnicodeString;
    procedure AddChar(C: WideChar);
    procedure AddCode(ACode: LongWord);
    procedure EndPara;
    procedure Entity;
    procedure Markup;
    procedure Tag(const AName: UnicodeString; AClosing, ASelfClosing: Boolean);
    function StartsHere(const S: UnicodeString): Boolean;
    function SkipPast(const ADelim: UnicodeString; AFrom: Integer): Integer;
    function FindEndTag(const AName: UnicodeString; AFrom: Integer): Integer;
    function PastEndTag(const AName: UnicodeString; AFrom: Integer): Integer;
  public
    { Appends AHtml's paragraphs to ABook, the first on a paragraph of its own. AFirst: where
      the first starts, -1 when there is none; AHeading: the words of the first h1-h3 that has
      any; ATitle: the words of the <title>. }
    procedure Run(const AHtml: UnicodeString; ABook: TBookText; out AFirst: Integer;
      out AHeading, ATitle: UnicodeString);
  end;

  TManifestItem = record
    Id, Href, MediaType, Properties: string;
  end;

  TEpubImporter = class
  private
    FZip: TEpubZip;
    FOpfDir: string;
    FItems: array of TManifestItem;
    FItemIds: TFPDataHashTable;
    FSpine: array of string;
    FTocId: string;
    FTitles: TPathTitles;
    FEncrypted: array of string;   // the entries META-INF/encryption.xml names
    function ReadEncryption(const B: RawByteString): Boolean;
    function SpineIsEncrypted: Boolean;
    function ReadOpfPath(out APath: string): Boolean;
    function ReadOpf(const APath: string): Boolean;
    function ItemIndex(const AId: string): Integer;
    procedure ReadNcx(const APath: string);
    procedure ReadNav(const APath: string);
    procedure ReadText(out AText: UnicodeString; out AChapters: TTocEntries);
  public
    constructor Create(AInput: TStream);
    destructor Destroy; override;
    function Run(out AText: UnicodeString; out AChapters: TTocEntries): TLoadError;
  end;

const
  HashSize = 4093;
  EndTagOpen: UnicodeString = '</';
  CDataEnd: UnicodeString = ']]>';

{ ---- small helpers ---- }

function IsSpaceChar(C: WideChar): Boolean; inline;
begin
  Result := (C = ' ') or (C = #9) or (C = #10) or (C = #13);
end;

function IsTagNameEnd(C: WideChar): Boolean; inline;
begin
  Result := IsSpaceChar(C) or (C = #12) or (C = '/') or (C = '>');
end;

function LowerAscii(C: WideChar): WideChar; inline;
begin
  if (C >= 'A') and (C <= 'Z') then
    Result := WideChar(Ord(C) + 32)
  else
    Result := C;
end;

function IsTitleBlank(C: WideChar): Boolean; inline;
begin
  Result := (C = ' ') or (C = WideChar($3000)) or (C = WideChar($00A0));
end;

{ Runs of white space and control characters become one space; blanks (space, U+3000,
  U+00A0) are trimmed at both ends. }
function CleanTitle(const S: UnicodeString): UnicodeString;
var
  I, O, B, E: Integer;
  Space: Boolean;
  C: WideChar;
begin
  Result := '';
  SetLength(Result, Length(S));
  O := 0;
  Space := False;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if (C <= ' ') or (C = WideChar($2028)) or (C = WideChar($2029)) then
      Space := True
    else
    begin
      if Space and (O > 0) then
      begin
        Inc(O);
        Result[O] := ' ';
      end;
      Space := False;
      Inc(O);
      Result[O] := C;
    end;
  end;
  B := 1;
  E := O;
  while (B <= E) and IsTitleBlank(Result[B]) do
    Inc(B);
  while (E >= B) and IsTitleBlank(Result[E]) do
    Dec(E);
  Result := Copy(Result, B, E - B + 1);
end;

function HexDigit(C: WideChar): Integer; inline;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'f': Result := Ord(C) - Ord('a') + 10;
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

{ The character of the entity whose name (between '&' and ';') is AName; False for one this
  reader does not know. }
function EntityCode(const AName: UnicodeString; out ACode: LongWord): Boolean;
var
  I, D, Base, Start: Integer;
begin
  Result := True;
  if AName = 'amp' then ACode := Ord('&')
  else if AName = 'lt' then ACode := Ord('<')
  else if AName = 'gt' then ACode := Ord('>')
  else if AName = 'quot' then ACode := Ord('"')
  else if AName = 'apos' then ACode := Ord('''')
  else if AName = 'nbsp' then ACode := $A0
  else
  begin
    Result := False;
    if (Length(AName) < 2) or (AName[1] <> '#') then
      Exit;
    Base := 10;
    Start := 2;
    if (AName[2] = 'x') or (AName[2] = 'X') then
    begin
      Base := 16;
      Start := 3;
    end;
    if Start > Length(AName) then
      Exit;
    ACode := 0;
    for I := Start to Length(AName) do
    begin
      D := HexDigit(AName[I]);
      if (D < 0) or (D >= Base) then
        Exit;
      ACode := ACode * LongWord(Base) + LongWord(D);
      if ACode > $10FFFF then
        Exit;
    end;
    Result := (ACode >= 1) and not ((ACode >= $D800) and (ACode <= $DFFF));
  end;
end;

{ At S[I] = '&': True and the entity's character and the index after it when it is one this
  reader knows. }
function EntityAt(const S: UnicodeString; I: Integer; out ACode: LongWord;
  out ANext: Integer): Boolean;
var
  J: Integer;
begin
  Result := False;
  J := I + 1;
  while (J <= Length(S)) and (J - I <= 10) and (S[J] <> ';') and (S[J] <> '&') and (S[J] <> '<')
    and (S[J] > ' ') do
    Inc(J);
  if (J <= Length(S)) and (S[J] = ';') and EntityCode(Copy(S, I + 1, J - I - 1), ACode) then
  begin
    ANext := J + 1;
    Result := True;
  end;
end;

{ The words of a piece of text: entities decoded, white space folded, ends trimmed. }
function CleanText(const S: UnicodeString): UnicodeString;
var
  I, O, Next: Integer;
  Code: LongWord;
begin
  Result := '';
  // an entity is never shorter than what it stands for
  SetLength(Result, Length(S));
  O := 0;
  I := 1;
  while I <= Length(S) do
    if (S[I] = '&') and EntityAt(S, I, Code, Next) then
    begin
      if Code > $FFFF then
      begin
        Inc(O);
        Result[O] := WideChar($D800 + ((Code - $10000) shr 10));
        Code := $DC00 + (Code and $3FF);
      end;
      Inc(O);
      Result[O] := WideChar(Code);
      I := Next;
    end
    else
    begin
      Inc(O);
      Result[O] := S[I];
      Inc(I);
    end;
  SetLength(Result, O);
  Result := CleanTitle(Result);
end;

function HasToken(const AList, AToken: string): Boolean;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := AList.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
  for I := 0 to High(Parts) do
    if Parts[I] = AToken then
      Exit(True);
  Result := False;
end;

{ ---- zip paths ---- }

function DirOf(const APath: string): string;
var
  I: Integer;
begin
  I := Length(APath);
  while (I > 0) and (APath[I] <> '/') do
    Dec(I);
  Result := Copy(APath, 1, I);
end;

function PercentDecode(const S: string): string;
var
  I, O, H, L: Integer;
begin
  Result := '';
  SetLength(Result, Length(S));
  O := 0;
  I := 1;
  while I <= Length(S) do
  begin
    H := -1;
    L := -1;
    if (S[I] = '%') and (I + 2 <= Length(S)) then
    begin
      H := HexDigit(WideChar(S[I + 1]));
      L := HexDigit(WideChar(S[I + 2]));
    end;
    Inc(O);
    if (H >= 0) and (L >= 0) then
    begin
      Result[O] := Chr(H * 16 + L);
      Inc(I, 3);
    end
    else
    begin
      Result[O] := S[I];
      Inc(I);
    end;
  end;
  SetLength(Result, O);
end;

{ AHref against ABaseDir (a folder of the zip: '' or ending in '/'): the fragment dropped,
  percent-decoded, '.' and '..' folded. '' for a reference to no file of the zip (only a
  fragment, or another scheme). }
function ResolveHref(const ABaseDir, AHref: string): string;
var
  H, Full: string;
  P, Slash, I, Count: Integer;
  Parts, Kept: TStringArray;
begin
  Result := '';
  H := AHref;
  P := Pos('#', H);
  if P > 0 then
    SetLength(H, P - 1);
  H := Trim(H);
  if H = '' then
    Exit;
  P := Pos(':', H);
  Slash := Pos('/', H);
  if (P > 0) and ((Slash = 0) or (P < Slash)) then
    Exit;   // http:, mailto: and the like
  H := PercentDecode(H);
  if H[1] = '/' then
    Full := Copy(H, 2, MaxInt)
  else
    Full := ABaseDir + H;
  Parts := Full.Split(['/']);
  Kept := nil;
  SetLength(Kept, Length(Parts));
  Count := 0;
  for I := 0 to High(Parts) do
    if (Parts[I] = '') or (Parts[I] = '.') then
      Continue
    else if Parts[I] = '..' then
    begin
      if Count > 0 then
        Dec(Count);
    end
    else
    begin
      Kept[Count] := Parts[I];
      Inc(Count);
    end;
  for I := 0 to Count - 1 do
    if I = 0 then
      Result := Kept[I]
    else
      Result := Result + '/' + Kept[I];
end;

{ ---- XML ---- }

{ An entity declared in a document could be referenced a billion times over (laz2 copies an
  entity's content into every reference): EPUB's XML has no need of them. }
function HasEntityDeclarations(const B: RawByteString): Boolean;
begin
  Result := (Pos('<!ENTITY', B) > 0) or (Pos('<'#0'!'#0'E'#0'N'#0'T'#0'I'#0'T'#0'Y', B) > 0);
end;

{ nil when B is not XML this reader takes. }
function ParseXml(const B: RawByteString): TXMLDocument;
var
  S: TMemoryStream;
begin
  Result := nil;
  if (B = '') or HasEntityDeclarations(B) then
    Exit;
  S := TMemoryStream.Create;
  try
    S.WriteBuffer(B[1], Length(B));
    S.Position := 0;
    try
      ReadXMLFile(Result, S);
    except
      on Exception do
        FreeAndNil(Result);
    end;
  finally
    S.Free;
  end;
end;

function LocalName(N: TDOMNode): string;
var
  P: Integer;
begin
  Result := N.NodeName;
  P := Pos(':', Result);
  if P > 0 then
    Delete(Result, 1, P);
end;

function IsElement(N: TDOMNode; const AName: string): Boolean;
begin
  Result := (N <> nil) and (N.NodeType = ELEMENT_NODE) and (LocalName(N) = AName);
end;

{ The attribute of that name, prefix or none; '' when there is none. }
function Attr(N: TDOMNode; const AName: string): string;
var
  I: Integer;
  A: TDOMNode;
begin
  Result := '';
  if (N = nil) or (N.Attributes = nil) then
    Exit;
  for I := 0 to Integer(N.Attributes.Length) - 1 do
  begin
    A := N.Attributes[I];
    if LocalName(A) = AName then
      Exit(A.NodeValue);
  end;
end;

{ The node after N in document order within ARoot; nil past the last. }
function NextNode(N, ARoot: TDOMNode): TDOMNode;
begin
  if N.FirstChild <> nil then
    Exit(N.FirstChild);
  while (N <> ARoot) and (N.NextSibling = nil) do
    N := N.ParentNode;
  if N = ARoot then
    Exit(nil);
  Result := N.NextSibling;
end;

function FindElement(ARoot: TDOMNode; const AName: string): TDOMNode;
begin
  Result := NextNode(ARoot, ARoot);
  while (Result <> nil) and not IsElement(Result, AName) do
    Result := NextNode(Result, ARoot);
end;

function TextOf(N: TDOMNode): UnicodeString;
begin
  Result := CleanTitle(UTF8Decode(N.TextContent));
end;

{ ---- TCappedStream ---- }

constructor TCappedStream.Create(ACap: Int64);
begin
  inherited Create;
  FCap := ACap;
end;

function TCappedStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  if Position + Count > FCap then
  begin
    FOverflowed := True;
    raise EEpubDamaged.Create('entry larger than allowed');
  end;
  Result := inherited Write(Buffer, Count);
end;

{ ---- TEpubZip ---- }

constructor TEpubZip.Create(AInput: TStream);
begin
  inherited Create;
  FInput := AInput;
  FBudget := EpubMaxBookBytes;
  OnOpenInputStream := @OpenInputStream;
  OnCloseInputStream := @CloseInputStream;
  OnCreateStream := @CreateEntryStream;
  OnDoneStream := @DoneEntryStream;
end;

destructor TEpubZip.Destroy;
begin
  CloseInput;
  FUnpacked.Free;
  FByName.Free;
  FByLowerName.Free;
  inherited Destroy;
end;

procedure TEpubZip.OpenInputStream(Sender: TObject; var AStream: TStream);
begin
  AStream := FInput;
end;

procedure TEpubZip.CloseInputStream(Sender: TObject; var AStream: TStream);
begin
  AStream := nil;   // the caller's: not freed here
end;

procedure TEpubZip.CreateEntryStream(Sender: TObject; var AStream: TStream;
  AItem: TFullZipFileEntry);
begin
  AStream := TCappedStream.Create(FCap);
end;

procedure TEpubZip.DoneEntryStream(Sender: TObject; var AStream: TStream;
  AItem: TFullZipFileEntry);
begin
  FUnpacked := AStream;   // called whether unpacking worked or not; Read decides
end;

procedure TEpubZip.ReadDirectory;
var
  I: Integer;
  Name: string;
  Size: Longword;
begin
  OpenInput;
  ReadZipDirectory;
  Size := 2 * Entries.Count + 1;
  if Size < HashSize then
    Size := HashSize;
  FByName := TFPDataHashTable.CreateWith(Size, @RSHash);
  FByLowerName := TFPDataHashTable.CreateWith(Size, @RSHash);
  for I := 0 to Entries.Count - 1 do
  begin
    Name := Entries[I].UTF8ArchiveFileName;
    if FByName.Find(Name) = nil then
      FByName.Add(Name, Entries[I]);
    Name := LowerCase(Name);
    if FByLowerName.Find(Name) = nil then
      FByLowerName.Add(Name, Entries[I]);
  end;
end;

function TEpubZip.Find(const AName: string): TFullZipFileEntry;
begin
  Result := nil;
  if (AName = '') or (FByName = nil) then
    Exit;
  Result := TFullZipFileEntry(FByName[AName]);
  if Result = nil then
    Result := TFullZipFileEntry(FByLowerName[LowerCase(AName)]);
end;

function TEpubZip.Read(const AName: string; AMax: Int64; out ABytes: RawByteString): Boolean;
var
  Item: TFullZipFileEntry;
  BudgetIsCap, Failed: Boolean;
begin
  ABytes := '';
  if FBudgetSpent then
    Exit(False);
  Item := Find(AName);
  if (Item = nil) or (Item.Size > AMax) then
    Exit(False);
  if Item.Size > FBudget then
  begin
    FBudgetSpent := True;   // more than is left, by the zip's own word
    Exit(False);
  end;
  FreeAndNil(FUnpacked);
  BudgetIsCap := FBudget <= AMax;
  if BudgetIsCap then
    FCap := FBudget
  else
    FCap := AMax;
  Failed := False;
  try
    UnZipOneFile(Item);
  except
    on Exception do
      Failed := True;   // damaged, an unknown method, or more than the cap once unpacked
  end;
  if FUnpacked <> nil then
  begin
    Dec(FBudget, FUnpacked.Size);
    if BudgetIsCap and TCappedStream(FUnpacked).Overflowed then
    begin
      // the zip's directory said less: what is left is spent
      FBudget := 0;
      FBudgetSpent := True;
    end;
  end;
  if Failed or (FUnpacked = nil) then
  begin
    FreeAndNil(FUnpacked);
    Exit(False);
  end;
  try
    SetLength(ABytes, FUnpacked.Size);
    if Length(ABytes) > 0 then
    begin
      FUnpacked.Position := 0;
      FUnpacked.ReadBuffer(ABytes[1], Length(ABytes));
    end;
  finally
    FreeAndNil(FUnpacked);
  end;
  Result := True;
end;

{ ---- TPathTitles ---- }

constructor TPathTitles.Create;
begin
  inherited Create;
  FIndex := TFPDataHashTable.CreateWith(HashSize, @RSHash);
end;

destructor TPathTitles.Destroy;
begin
  FIndex.Free;
  inherited Destroy;
end;

procedure TPathTitles.Add(const APath: string; const ATitle: UnicodeString);
begin
  if (APath = '') or (ATitle = '') or (FIndex.Find(APath) <> nil) then
    Exit;
  if FCount = Length(FTitles) then
    SetLength(FTitles, 2 * FCount + 16);
  FTitles[FCount] := ATitle;
  FIndex.Add(APath, Pointer(PtrUInt(FCount)));
  Inc(FCount);
end;

function TPathTitles.Find(const APath: string; out ATitle: UnicodeString): Boolean;
var
  Node: THTCustomNode;
begin
  ATitle := '';
  Node := FIndex.Find(APath);
  Result := Node <> nil;
  if Result then
    ATitle := FTitles[PtrUInt(THTDataNode(Node).Data)];
end;

{ ---- TBookText ---- }

constructor TBookText.Create(ALimit: Int64);
begin
  inherited Create;
  FLimit := ALimit;
  if FLimit > High(Integer) div 2 then
    FLimit := High(Integer) div 2;
end;

procedure TBookText.Grow;
var
  N: Int64;
begin
  if FLen >= FLimit then
    raise EEpubDamaged.Create('more text than allowed');
  N := 2 * Int64(Length(FBuf)) + 4096;
  if N > FLimit then
    N := FLimit;
  SetLength(FBuf, N);
end;

procedure TBookText.Add(C: WideChar);
begin
  if FLen = Length(FBuf) then
    Grow;
  Inc(FLen);
  FBuf[FLen] := C;
end;

function TBookText.Slice(AStart, ACount: Integer): UnicodeString;
begin
  Result := Copy(FBuf, AStart + 1, ACount);
end;

function TBookText.Text: UnicodeString;
begin
  Result := Copy(FBuf, 1, FLen);
end;

{ ---- THtmlScanner ---- }

procedure THtmlScanner.AddChar(C: WideChar);
begin
  if FInHead then
    Exit;
  if IsSpaceChar(C) then
  begin
    if FInPara then
      FPendingSpace := True;
    Exit;
  end;
  if not FInPara then
  begin
    if FBook.Len > 0 then
      FBook.Add(#10);
    FParaStart := FBook.Len;
    if FFirst < 0 then
      FFirst := FParaStart;
    FInPara := True;
  end
  else if FPendingSpace then
    FBook.Add(' ');
  FPendingSpace := False;
  FBook.Add(C);
end;

procedure THtmlScanner.AddCode(ACode: LongWord);
begin
  if ACode > $FFFF then
  begin
    AddChar(WideChar($D800 + ((ACode - $10000) shr 10)));
    AddChar(WideChar($DC00 + (ACode and $3FF)));
  end
  else
    AddChar(WideChar(ACode));
end;

procedure THtmlScanner.EndPara;
begin
  if FInPara and FHeadingOpen and (FHeading = '') then
  begin
    FHeading := FBook.Slice(FParaStart, FBook.Len - FParaStart);
    FHeadingOpen := False;
  end;
  FInPara := False;
  FPendingSpace := False;
end;

procedure THtmlScanner.Entity;
var
  Code: LongWord;
  Next: Integer;
begin
  if EntityAt(FS, FI, Code, Next) then
  begin
    AddCode(Code);
    FI := Next;
  end
  else
  begin
    AddChar('&');   // not one this reader knows: kept as it stands
    Inc(FI);
  end;
end;

function THtmlScanner.StartsHere(const S: UnicodeString): Boolean;
var
  K: Integer;
begin
  Result := FI + Length(S) - 1 <= FN;
  K := 1;
  while Result and (K <= Length(S)) do
  begin
    Result := FS[FI + K - 1] = S[K];
    Inc(K);
  end;
end;

function THtmlScanner.SkipPast(const ADelim: UnicodeString; AFrom: Integer): Integer;
begin
  Result := PosEx(ADelim, FS, AFrom);
  if Result = 0 then
    Result := FN + 1
  else
    Inc(Result, Length(ADelim));
end;

{ Where '</name' (any case, a name ending there) starts at or after AFrom; 0 when nowhere. }
function THtmlScanner.FindEndTag(const AName: UnicodeString; AFrom: Integer): Integer;
var
  J, K, L: Integer;
  Ok: Boolean;
begin
  L := Length(AName);
  J := PosEx(EndTagOpen, FS, AFrom);
  while J > 0 do
  begin
    Ok := J + 1 + L <= FN;
    K := 1;
    while Ok and (K <= L) do
    begin
      Ok := LowerAscii(FS[J + 1 + K]) = AName[K];
      Inc(K);
    end;
    if Ok and ((J + 2 + L > FN) or IsTagNameEnd(FS[J + 2 + L])) then
      Exit(J);
    J := PosEx(EndTagOpen, FS, J + 2);
  end;
  Result := 0;
end;

function THtmlScanner.PastEndTag(const AName: UnicodeString; AFrom: Integer): Integer;
var
  J: Integer;
begin
  J := FindEndTag(AName, AFrom);
  if J = 0 then
    Result := FN + 1
  else
    Result := SkipPast('>', J + 2);
end;

procedure THtmlScanner.Tag(const AName: UnicodeString; AClosing, ASelfClosing: Boolean);
var
  J: Integer;
begin
  if AName = 'head' then
    FInHead := not AClosing and not ASelfClosing
  else if AName = 'body' then
    FInHead := False
  else if AName = 'title' then
  begin
    if AClosing or ASelfClosing then
      Exit;
    J := FindEndTag('title', FI);
    if J = 0 then
      J := FN + 1;
    if FTitle = '' then
      FTitle := CleanText(Copy(FS, FI, J - FI));
    FI := PastEndTag('title', FI);
  end
  else if (AName = 'script') or (AName = 'style') then
  begin
    if not AClosing and not ASelfClosing then
      FI := PastEndTag(AName, FI);
  end
  else if (AName = 'p') or (AName = 'div') or (AName = 'br') or (AName = 'li')
    or (AName = 'tr') or (AName = 'blockquote') or (AName = 'section') or (AName = 'article')
    or (AName = 'hr') or (AName = 'dt') or (AName = 'dd') or (AName = 'pre')
    or (AName = 'h4') or (AName = 'h5') or (AName = 'h6') then
    EndPara
  else if (AName = 'h1') or (AName = 'h2') or (AName = 'h3') then
  begin
    EndPara;
    FHeadingOpen := not AClosing and not ASelfClosing and (FHeading = '');
  end;
end;

{ A tag ends at the first '>' outside a quoted value. A quote opens a value only right after
  '=' (blanks between allowed): <p title=it's> is a tag of its own. A quoted value that reaches
  a '<' or the end without closing ends its tag at the first '>' after the quote, so a stray
  quote never swallows the rest of the document. }
procedure THtmlScanner.Markup;
var
  J, K, QuoteAt: Integer;
  Closing, AfterEq: Boolean;
  Q, C: WideChar;
  Name: UnicodeString;
begin
  if StartsHere('<!--') then
    FI := SkipPast('-->', FI + 4)
  else if StartsHere('<![CDATA[') then
  begin
    J := PosEx(CDataEnd, FS, FI + 9);
    if J = 0 then
      J := FN + 1;
    for K := FI + 9 to J - 1 do
      AddChar(FS[K]);
    FI := J + 3;
  end
  else if StartsHere('<!') then
  begin
    // a DOCTYPE: an internal subset in [ ] may hold '>'
    J := FI + 2;
    while (J <= FN) and (FS[J] <> '>') do
    begin
      if FS[J] = '[' then
      begin
        J := PosEx(WideChar(']'), FS, J);
        if J = 0 then
          J := FN;
      end;
      Inc(J);
    end;
    FI := J + 1;
  end
  else if StartsHere('<?') then
    FI := SkipPast('>', FI + 2)
  else
  begin
    J := FI + 1;
    Closing := (J <= FN) and (FS[J] = '/');
    if Closing then
      Inc(J);
    if (J > FN) or not (((FS[J] >= 'a') and (FS[J] <= 'z')) or ((FS[J] >= 'A') and (FS[J] <= 'Z')))
    then
    begin
      AddChar('<');   // no tag starts here
      Inc(FI);
      Exit;
    end;
    K := J;
    Name := '';
    while (K <= FN) and not IsTagNameEnd(FS[K]) do
    begin
      if FS[K] = ':' then
        Name := ''   // the prefix goes
      else if Length(Name) < 16 then
        Name := Name + LowerAscii(FS[K]);
      Inc(K);
    end;
    Q := #0;
    QuoteAt := 0;
    AfterEq := False;
    while K <= FN do
    begin
      C := FS[K];
      if Q <> #0 then
      begin
        if C = Q then
          Q := #0
        else if C = '<' then
          Break;   // the next tag: this value never closed
      end
      else if C = '>' then
        Break
      else if AfterEq and ((C = '"') or (C = '''')) then
      begin
        Q := C;
        QuoteAt := K;
        AfterEq := False;
      end
      else if C = '=' then
        AfterEq := True
      else if not IsSpaceChar(C) then
        AfterEq := False;
      Inc(K);
    end;
    if Q <> #0 then
    begin
      K := QuoteAt + 1;
      while (K <= FN) and (FS[K] <> '>') do
        Inc(K);
    end;
    FI := K + 1;
    Tag(Name, Closing, (K <= FN) and (FS[K - 1] = '/'));
  end;
end;

procedure THtmlScanner.Run(const AHtml: UnicodeString; ABook: TBookText; out AFirst: Integer;
  out AHeading, ATitle: UnicodeString);
begin
  FS := AHtml;
  FN := Length(FS);
  FI := 1;
  FBook := ABook;
  FInPara := False;
  FPendingSpace := False;
  FInHead := False;
  FHeadingOpen := False;
  FFirst := -1;
  FHeading := '';
  FTitle := '';
  while FI <= FN do
    case FS[FI] of
      '<': Markup;
      '&': Entity;
    else
      AddChar(FS[FI]);
      Inc(FI);
    end;
  EndPara;
  AFirst := FFirst;
  AHeading := CleanTitle(FHeading);
  ATitle := FTitle;
  FS := '';
end;

{ ---- TEpubImporter ---- }

constructor TEpubImporter.Create(AInput: TStream);
begin
  inherited Create;
  FZip := TEpubZip.Create(AInput);
  FItemIds := TFPDataHashTable.CreateWith(HashSize, @RSHash);
  FTitles := TPathTitles.Create;
end;

destructor TEpubImporter.Destroy;
begin
  FTitles.Free;
  FItemIds.Free;
  FZip.Free;
  inherited Destroy;
end;

function TEpubImporter.ItemIndex(const AId: string): Integer;
var
  Node: THTCustomNode;
begin
  Result := -1;
  if AId = '' then
    Exit;
  Node := FItemIds.Find(AId);
  if Node <> nil then
    Result := PtrUInt(THTDataNode(Node).Data);
end;

function TEpubImporter.ReadOpfPath(out APath: string): Boolean;
var
  B: RawByteString;
  Doc: TXMLDocument;
  N: TDOMNode;
begin
  APath := '';
  if not FZip.Read('META-INF/container.xml', EpubMaxXmlBytes, B) then
    Exit(False);
  Doc := ParseXml(B);
  if Doc = nil then
    Exit(False);
  try
    N := FindElement(Doc, 'rootfile');
    while (N <> nil) and (APath = '') do
    begin
      if IsElement(N, 'rootfile') then
        APath := Trim(Attr(N, 'full-path'));
      N := NextNode(N, Doc);
    end;
  finally
    Doc.Free;
  end;
  // a path, though some write it as a URL
  if (APath <> '') and (FZip.Find(APath) = nil) then
    APath := ResolveHref('', APath);
  Result := APath <> '';
end;

function TEpubImporter.ReadOpf(const APath: string): Boolean;
var
  B: RawByteString;
  Doc: TXMLDocument;
  Manifest, Spine, N: TDOMNode;
  Count: Integer;
  Id: string;
begin
  Result := False;
  if not FZip.Read(APath, EpubMaxXmlBytes, B) then
    Exit;
  Doc := ParseXml(B);
  B := '';
  if Doc = nil then
    Exit;
  try
    FOpfDir := DirOf(APath);
    Manifest := FindElement(Doc, 'manifest');
    Spine := FindElement(Doc, 'spine');
    if Spine = nil then
      Exit;
    Count := 0;
    if Manifest <> nil then
    begin
      N := Manifest.FirstChild;
      while N <> nil do
      begin
        Id := Attr(N, 'id');
        if IsElement(N, 'item') and (Id <> '') and (FItemIds.Find(Id) = nil) then
        begin
          if Count = Length(FItems) then
            SetLength(FItems, 2 * Count + 16);
          FItems[Count].Id := Id;
          FItems[Count].Href := Attr(N, 'href');
          FItems[Count].MediaType := LowerCase(Trim(Attr(N, 'media-type')));
          FItems[Count].Properties := Attr(N, 'properties');
          FItemIds.Add(Id, Pointer(PtrUInt(Count)));
          Inc(Count);
        end;
        N := N.NextSibling;
      end;
    end;
    SetLength(FItems, Count);
    FTocId := Attr(Spine, 'toc');
    Count := 0;
    N := Spine.FirstChild;
    while N <> nil do
    begin
      if IsElement(N, 'itemref') and (Attr(N, 'idref') <> '') then
      begin
        if Count = Length(FSpine) then
          SetLength(FSpine, 2 * Count + 16);
        FSpine[Count] := Attr(N, 'idref');
        Inc(Count);
      end;
      N := N.NextSibling;
    end;
    SetLength(FSpine, Count);
    Result := Count > 0;
  finally
    Doc.Free;
  end;
end;

procedure TEpubImporter.ReadNcx(const APath: string);
var
  B: RawByteString;
  Doc: TXMLDocument;
  N, C, T: TDOMNode;
  Base, Src: string;
  Title: UnicodeString;
  HasLabel: Boolean;
begin
  if not FZip.Read(APath, EpubMaxXmlBytes, B) then
    Exit;
  Doc := ParseXml(B);
  B := '';
  if Doc = nil then
    Exit;
  try
    Base := DirOf(APath);
    N := NextNode(Doc, Doc);
    while N <> nil do
    begin
      if IsElement(N, 'navPoint') then
      begin
        Title := '';
        Src := '';
        HasLabel := False;
        C := N.FirstChild;
        while C <> nil do
        begin
          if IsElement(C, 'navLabel') and not HasLabel then
          begin
            HasLabel := True;
            T := FindElement(C, 'text');
            if T = nil then
              T := C;
            Title := TextOf(T);
          end
          else if IsElement(C, 'content') and (Src = '') then
            Src := Attr(C, 'src');
          C := C.NextSibling;
        end;
        FTitles.Add(ResolveHref(Base, Src), Title);
      end;
      N := NextNode(N, Doc);
    end;
  finally
    Doc.Free;
  end;
end;

procedure TEpubImporter.ReadNav(const APath: string);
var
  B: RawByteString;
  Doc: TXMLDocument;
  Root, N: TDOMNode;
  Base, Href: string;
begin
  if not FZip.Read(APath, EpubMaxXmlBytes, B) then
    Exit;
  Doc := ParseXml(B);
  B := '';
  if Doc = nil then
    Exit;
  try
    Base := DirOf(APath);
    // the toc nav when there is one (not the landmarks or the page list)
    Root := FindElement(Doc, 'nav');
    while (Root <> nil) and not (IsElement(Root, 'nav') and HasToken(Attr(Root, 'type'), 'toc')) do
      Root := NextNode(Root, Doc);
    if Root = nil then
      Root := Doc;
    N := NextNode(Root, Root);
    while N <> nil do
    begin
      if IsElement(N, 'a') then
      begin
        Href := Attr(N, 'href');
        if Href <> '' then
          FTitles.Add(ResolveHref(Base, Href), TextOf(N));
      end;
      N := NextNode(N, Root);
    end;
  finally
    Doc.Free;
  end;
end;

function IsTextDocument(const AMediaType: string): Boolean;
begin
  Result := (AMediaType = '') or (Pos('html', AMediaType) > 0)
    or (Pos('oeb1-document', AMediaType) > 0) or (Pos('dtbook', AMediaType) > 0);
end;

function DecodeDocument(const B: RawByteString): UnicodeString;
var
  Enc, Used: TBookEncoding;
begin
  Enc := beUTF8;
  if (Length(B) >= 2) and (B[1] = #$FF) and (B[2] = #$FE) then
    Enc := beUTF16LE
  else if (Length(B) >= 2) and (B[1] = #$FE) and (B[2] = #$FF) then
    Enc := beUTF16BE;
  Result := DecodeBytes(B, Enc, Used);
end;

{ The CipherReference URIs of every EncryptedData, resolved against the container's root.
  False when the file is not XML this reader takes. }
function TEpubImporter.ReadEncryption(const B: RawByteString): Boolean;
var
  Doc: TXMLDocument;
  N, Ref: TDOMNode;
  Path: string;
  Count: Integer;
begin
  Doc := ParseXml(B);
  if Doc = nil then
    Exit(False);
  try
    Count := 0;
    N := FindElement(Doc, 'EncryptedData');
    while N <> nil do
    begin
      if IsElement(N, 'EncryptedData') then
      begin
        Ref := FindElement(N, 'CipherReference');
        if Ref <> nil then
        begin
          Path := ResolveHref('', Attr(Ref, 'URI'));
          if Path <> '' then
          begin
            if Count = Length(FEncrypted) then
              SetLength(FEncrypted, 2 * Count + 16);
            FEncrypted[Count] := Path;
            Inc(Count);
          end;
        end;
      end;
      N := NextNode(N, Doc);
    end;
    SetLength(FEncrypted, Count);
  finally
    Doc.Free;
  end;
  Result := True;
end;

{ True when an encrypted entry is a document ReadText would read: the same path, or the same
  entry of the zip (its name in another case). }
function TEpubImporter.SpineIsEncrypted: Boolean;
var
  SpineFiles: TFPDataHashTable;
  Item: TFullZipFileEntry;
  I, K: Integer;
  Path: string;
begin
  Result := False;
  if FEncrypted = nil then
    Exit;
  SpineFiles := TFPDataHashTable.CreateWith(HashSize, @RSHash);
  try
    for I := 0 to High(FSpine) do
    begin
      K := ItemIndex(FSpine[I]);
      if (K < 0) or not IsTextDocument(FItems[K].MediaType) then
        Continue;
      Path := ResolveHref(FOpfDir, FItems[K].Href);
      if (Path <> '') and (SpineFiles.Find(Path) = nil) then
        SpineFiles.Add(Path, nil);
      Item := FZip.Find(Path);
      if Item <> nil then
      begin
        Path := Item.UTF8ArchiveFileName;
        if SpineFiles.Find(Path) = nil then
          SpineFiles.Add(Path, nil);
      end;
    end;
    for I := 0 to High(FEncrypted) do
    begin
      if SpineFiles.Find(FEncrypted[I]) <> nil then
        Exit(True);
      Item := FZip.Find(FEncrypted[I]);
      if (Item <> nil) and (SpineFiles.Find(Item.UTF8ArchiveFileName) <> nil) then
        Exit(True);
    end;
  finally
    SpineFiles.Free;
  end;
end;

procedure TEpubImporter.ReadText(out AText: UnicodeString; out AChapters: TTocEntries);
var
  Book: TBookText;
  Scanner: THtmlScanner;
  Done: TFPDataHashTable;
  HasToc: Boolean;
  I, K, First, Count: Integer;
  Path: string;
  B: RawByteString;
  Html, Heading, Title: UnicodeString;
begin
  AText := '';
  AChapters := nil;
  HasToc := FTitles.Count > 0;
  Count := 0;
  Book := TBookText.Create(EpubMaxEntryBytes);
  Scanner := THtmlScanner.Create;
  Done := TFPDataHashTable.CreateWith(HashSize, @RSHash);
  try
    for I := 0 to High(FSpine) do
    begin
      K := ItemIndex(FSpine[I]);
      if (K < 0) or not IsTextDocument(FItems[K].MediaType) then
        Continue;
      Path := ResolveHref(FOpfDir, FItems[K].Href);
      if (Path = '') or (Done.Find(Path) <> nil) then
        Continue;   // a file the spine names again is read once
      Done.Add(Path, nil);
      if not FZip.Read(Path, EpubMaxEntryBytes, B) then
      begin
        if FZip.BudgetSpent then
          Break;    // the book has unpacked all it may: what was read is the book
        Continue;   // missing, too large or damaged: the rest is still read
      end;
      Html := DecodeDocument(B);
      B := '';
      Scanner.Run(Html, Book, First, Heading, Title);
      Html := '';
      if First < 0 then
        Continue;
      if HasToc then
      begin
        if not FTitles.Find(Path, Title) then
          Title := '';
      end
      else if Heading <> '' then
        Title := Heading;
      if Title = '' then
        Continue;
      if Count = Length(AChapters) then
        SetLength(AChapters, 2 * Count + 16);
      AChapters[Count].Title := Title;
      AChapters[Count].Position := First;
      Inc(Count);
    end;
    SetLength(AChapters, Count);
    // the paragraphs hold no CR and no LF of their own: normalizing keeps every position
    AText := NormalizeText(Book.Text);
  finally
    Done.Free;
    Scanner.Free;
    Book.Free;
  end;
end;

function TEpubImporter.Run(out AText: UnicodeString; out AChapters: TTocEntries): TLoadError;
var
  B: RawByteString;
  OpfPath: string;
  I, K: Integer;
begin
  AText := '';
  AChapters := nil;
  FZip.ReadDirectory;
  if FZip.Read('META-INF/encryption.xml', EpubMaxXmlBytes, B) and (Pos('EncryptedData', B) > 0)
    and not ReadEncryption(B) then
    Exit(leBadFormat);   // something is encrypted, and no telling what
  B := '';
  if not ReadOpfPath(OpfPath) or not ReadOpf(OpfPath) then
    Exit(leBadFormat);
  if SpineIsEncrypted then
    Exit(leBadFormat);
  K := ItemIndex(FTocId);
  if K >= 0 then
    ReadNcx(ResolveHref(FOpfDir, FItems[K].Href));
  if FTitles.Count = 0 then
    for I := 0 to High(FItems) do
      if HasToken(FItems[I].Properties, 'nav') then
      begin
        ReadNav(ResolveHref(FOpfDir, FItems[I].Href));
        Break;
      end;
  ReadText(AText, AChapters);
  if AText = '' then
    Exit(leBadFormat);
  Result := leNone;
end;

function ImportEpub(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
var
  Input: TFileStream;
  Importer: TEpubImporter;
begin
  AContent.Text := '';
  AContent.Encoding := beUTF8;
  AContent.FixedEncoding := True;
  AContent.Chapters := nil;
  try
    Input := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  except
    on Exception do
      Exit(leUnreadable);
  end;
  try
    try
      Importer := TEpubImporter.Create(Input);
      try
        Result := Importer.Run(AContent.Text, AContent.Chapters);
      finally
        Importer.Free;
      end;
    except
      on Exception do
        // no zip, damaged, too much text, or no memory for what it claims to hold
        Result := leBadFormat;
    end;
  finally
    Input.Free;
  end;
  if Result <> leNone then
  begin
    AContent.Text := '';
    AContent.Chapters := nil;
  end;
end;

initialization
  RegisterImporter('.epub', @ImportEpub);

end.
