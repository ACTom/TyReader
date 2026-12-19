unit test.umd;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, zstream,
  tyreader.encoding, tyreader.formats, tyreader.toc, tyreader.formats.umd, test.support;

type
  TUmdChapter = record
    Title, Body: UnicodeString;
  end;

  TUmdTest = class(TTestCase)
  private
    FDir: string;
    FNames: TStringList;
    function WriteBook(const AName: string; const ABytes: RawByteString): string;
    function Import(const ABytes: RawByteString; out AContent: TBookContent): TLoadError;
    procedure AssertBad(const AMsg: string; const ABytes: RawByteString);
    procedure AssertChapter(const AMsg: string; const AContent: TBookContent; AIndex: Integer;
      const ATitle: UnicodeString; APosition: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TwoChapters;
    procedure ParagraphMarksBecomeLineBreaks;
    procedure CrLfMovesLaterChaptersBack;
    procedure TextInSeveralBlocks;
    procedure BlankTitleTakesTheText;
    procedure ChaptersBeyondTheTextAreDropped;
    procedure ChaptersOutOfOrderAreSorted;
    procedure BytesThatStartNoBlockEndTheBlocks;
    procedure TitlesAndOffsetsOfDifferentCounts;
    procedure WrongMagic;
    procedure CutInsideABlock;
    procedure CutInsideAnAdditionalBlock;
    procedure DamagedZlib;
    procedure Comic;
    procedure NoTextBlocks;
    procedure TooMuchText;
    procedure LoadBookPicksUmdInAnyCase;
  end;

{ A UMD file: the given titles and byte offsets, then each text block compressed (UTF-16LE),
  a #F1 and a #0A block between text blocks as real files have them, and the blocks a real
  file ends with (#81 with its additional block, #0C). AKind 1 = text, 2 = comic. }
function BuildUmdRaw(AKind: Byte; const ATitles: array of UnicodeString;
  const AOffsets: array of LongWord; const ABlocks: array of UnicodeString): RawByteString;
{ A text book of these chapters, all text in one block. }
function BuildUmd(const AChapters: array of TUmdChapter): RawByteString;
function Chapter(const ATitle, ABody: UnicodeString): TUmdChapter;

var
  { Set by BuildUmdRaw: 0-based offset of the first text block's zlib data in the result. }
  GUmdTextAt: Integer;

implementation

function Repeated(C: WideChar; ACount: Integer): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, ACount);
  for I := 1 to ACount do
    Result[I] := C;
end;

function U16(AValue: Word): RawByteString;
begin
  Result := Chr(AValue and $FF) + Chr(AValue shr 8);
end;

function U32(AValue: LongWord): RawByteString;
begin
  Result := Chr(AValue and $FF) + Chr((AValue shr 8) and $FF) + Chr((AValue shr 16) and $FF)
    + Chr(AValue shr 24);
end;

function Utf16Le(const S: UnicodeString): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + U16(Ord(S[I]));
end;

function Zlib(const ABytes: RawByteString): RawByteString;
var
  Dest: TStringStream;
  Z: TCompressionStream;
begin
  Dest := TStringStream.Create('');
  try
    Z := TCompressionStream.Create(clDefault, Dest);
    try
      if Length(ABytes) > 0 then
        Z.WriteBuffer(ABytes[1], Length(ABytes));
    finally
      Z.Free;
    end;
    Result := Dest.DataString;
  finally
    Dest.Free;
  end;
end;

function Block(AType: Word; AFlags: Byte; const AData: RawByteString): RawByteString;
begin
  Result := '#' + U16(AType) + Chr(AFlags) + Chr(5 + Length(AData)) + AData;
end;

function Extra(ACheck: LongWord; const AData: RawByteString): RawByteString;
begin
  Result := '$' + U32(ACheck) + U32(9 + Length(AData)) + AData;
end;

function BuildUmdRaw(AKind: Byte; const ATitles: array of UnicodeString;
  const AOffsets: array of LongWord; const ABlocks: array of UnicodeString): RawByteString;
var
  Offsets, Titles, Checks: RawByteString;
  TextBytes: LongWord;
  I: Integer;
begin
  Offsets := '';
  for I := 0 to High(AOffsets) do
    Offsets := Offsets + U32(AOffsets[I]);
  Titles := '';
  for I := 0 to High(ATitles) do
    Titles := Titles + Chr(2 * Length(ATitles[I])) + Utf16Le(ATitles[I]);
  TextBytes := 0;
  for I := 0 to High(ABlocks) do
    Inc(TextBytes, 2 * Length(ABlocks[I]));
  Result := #$89#$9B#$9A#$DE
    + Block($01, 0, Chr(AKind) + #$12#$34)
    + Block($02, 0, Utf16Le('书名'))
    + Block($03, 0, Utf16Le('作者'))
    + Block($0B, 0, U32(TextBytes))
    + Block($83, 1, U32($1111)) + Extra($1111, Offsets)
    + Block($84, 1, U32($2222)) + Extra($2222, Titles);
  GUmdTextAt := -1;
  Checks := '';
  for I := 0 to High(ABlocks) do
  begin
    if I > 0 then
      Result := Result + Block($F1, 0, StringOfChar(#0, 16)) + Block($0A, 0, U32($3333 + I));
    if I = 0 then
      GUmdTextAt := Length(Result) + 9;
    Result := Result + Extra($4000 + I, Zlib(Utf16Le(ABlocks[I])));
    Checks := Checks + U32($4000 + I);
  end;
  Result := Result + Block($81, 1, U32($5555)) + Extra($5555, Checks);
  Result := Result + Block($0C, 1, U32(Length(Result) + 9));
end;

function BuildUmd(const AChapters: array of TUmdChapter): RawByteString;
var
  Titles: array of UnicodeString;
  Offsets: array of LongWord;
  Text: UnicodeString;
  I: Integer;
begin
  Titles := nil;
  Offsets := nil;
  SetLength(Titles, Length(AChapters));
  SetLength(Offsets, Length(AChapters));
  Text := '';
  for I := 0 to High(AChapters) do
  begin
    Titles[I] := AChapters[I].Title;
    Offsets[I] := 2 * Length(Text);
    Text := Text + AChapters[I].Body;
  end;
  Result := BuildUmdRaw(1, Titles, Offsets, [Text]);
end;

function Chapter(const ATitle, ABody: UnicodeString): TUmdChapter;
begin
  Result.Title := ATitle;
  Result.Body := ABody;
end;

procedure TUmdTest.SetUp;
begin
  FDir := TestDataRoot + 'umd' + PathDelim;
  ForceDirectories(FDir);
  FNames := TStringList.Create;
end;

procedure TUmdTest.TearDown;
var
  I: Integer;
begin
  UmdMaxTextBytes := 100 * 1024 * 1024;
  for I := 0 to FNames.Count - 1 do
    DeleteFile(FNames[I]);
  FNames.Free;
  RemoveDir(FDir);
end;

function TUmdTest.WriteBook(const AName: string; const ABytes: RawByteString): string;
var
  S: TFileStream;
begin
  Result := FDir + AName;
  S := TFileStream.Create(Result, fmCreate);
  try
    if Length(ABytes) > 0 then
      S.WriteBuffer(ABytes[1], Length(ABytes));
  finally
    S.Free;
  end;
  if FNames.IndexOf(Result) < 0 then
    FNames.Add(Result);
end;

{ Straight to the importer: anything it raised would fail the test. }
function TUmdTest.Import(const ABytes: RawByteString; out AContent: TBookContent): TLoadError;
begin
  Result := ImportUmd(WriteBook('book.umd', ABytes), beAuto, AContent);
end;

procedure TUmdTest.AssertBad(const AMsg: string; const ABytes: RawByteString);
var
  C: TBookContent;
begin
  AssertTrue(AMsg, Import(ABytes, C) = leBadFormat);
end;

procedure TUmdTest.AssertChapter(const AMsg: string; const AContent: TBookContent;
  AIndex: Integer; const ATitle: UnicodeString; APosition: Integer);
begin
  AssertTrue(AMsg + ': chapter ' + IntToStr(AIndex) + ' exists', AIndex < Length(AContent.Chapters));
  AssertEquals(AMsg + ': title ' + IntToStr(AIndex), UTF8Encode(ATitle),
    UTF8Encode(AContent.Chapters[AIndex].Title));
  AssertEquals(AMsg + ': position ' + IntToStr(AIndex), APosition, AContent.Chapters[AIndex].Position);
end;

procedure TUmdTest.TwoChapters;
var
  C: TBookContent;
  Body1, Body2: UnicodeString;
begin
  Body1 := '第一章 开始'#$2029'甲乙丙。'#$2029;
  Body2 := '第二章 继续'#$2029'丁戊己。';
  AssertTrue(Import(BuildUmd([Chapter('第一章 开始', Body1), Chapter('第二章 继续', Body2)]), C)
    = leNone);
  AssertEquals(UTF8Encode(UnicodeString('第一章 开始'#10'甲乙丙。'#10'第二章 继续'#10'丁戊己。')),
    UTF8Encode(C.Text));
  AssertTrue('UTF-16LE', C.Encoding = beUTF16LE);
  AssertTrue('the format fixes the encoding', C.FixedEncoding);
  AssertEquals('two chapters', 2, Length(C.Chapters));
  AssertChapter('two', C, 0, '第一章 开始', 0);
  AssertChapter('two', C, 1, '第二章 继续', Length(Body1));
end;

procedure TUmdTest.ParagraphMarksBecomeLineBreaks;
var
  C: TBookContent;
begin
  AssertTrue(Import(BuildUmd([Chapter('一', '甲'#$2029'乙'#$2029#$2029'丙')]), C) = leNone);
  AssertEquals(UTF8Encode(UnicodeString('甲'#10'乙'#10#10'丙')), UTF8Encode(C.Text));
end;

procedure TUmdTest.CrLfMovesLaterChaptersBack;
var
  C: TBookContent;
begin
  // the second chapter starts at unit 5 of the file's text; one CR LF before it becomes one LF
  AssertTrue(Import(BuildUmd([Chapter('一', 'A'#13#10'B'#$2029), Chapter('二', 'C'#13'D')]), C)
    = leNone);
  AssertEquals(UTF8Encode(UnicodeString('A'#10'B'#10'C'#10'D')), UTF8Encode(C.Text));
  AssertChapter('crlf', C, 0, '一', 0);
  AssertChapter('crlf', C, 1, '二', 4);
end;

procedure TUmdTest.TextInSeveralBlocks;
var
  C: TBookContent;
begin
  // the second chapter begins in the second block; #F1 and #0A blocks sit between the blocks
  AssertTrue(Import(BuildUmdRaw(1, ['一', '二'], [0, 8], ['第一', '章'#$2029'第二章', '。']), C)
    = leNone);
  AssertEquals(UTF8Encode(UnicodeString('第一章'#10'第二章。')), UTF8Encode(C.Text));
  AssertEquals(2, Length(C.Chapters));
  AssertChapter('blocks', C, 0, '一', 0);
  AssertChapter('blocks', C, 1, '二', 4);
end;

procedure TUmdTest.BlankTitleTakesTheText;
var
  C: TBookContent;
  Long: UnicodeString;
begin
  Long := Repeated('字', 50);
  // units: U+3000 at 0, the long run 1..50, U+2029 51, 'ab' 52-53, U+2029 54, 'cd' 55-56,
  // U+2029 57, '丙' 58; like TTextDoc.Excerpt: leading blanks skipped, LF read as a space
  AssertTrue(Import(BuildUmdRaw(1, [' '#9, '　', '  第三章  '], [0, 102, 116],
    ['　' + Long + #$2029'ab'#$2029'cd'#$2029 + '丙']), C) = leNone);
  AssertEquals(3, Length(C.Chapters));
  AssertChapter('blank', C, 0, Repeated('字', MaxTitleChars), 0);
  AssertChapter('blank', C, 1, 'ab cd 丙', 51);
  AssertChapter('trimmed', C, 2, '第三章', 58);
end;

procedure TUmdTest.ChaptersBeyondTheTextAreDropped;
var
  C: TBookContent;
begin
  AssertTrue(Import(BuildUmdRaw(1, ['一', '二', '三'], [0, 1000, 8], ['甲乙丙丁戊己']), C) = leNone);
  AssertEquals(2, Length(C.Chapters));
  AssertChapter('beyond', C, 0, '一', 0);
  AssertChapter('beyond', C, 1, '三', 4);
end;

{ Review M6: a damaged file may give its offsets out of order. The chapters are sorted by
  position (TocIndexAt searches them by halves); two at one place keep the file's order. }
procedure TUmdTest.ChaptersOutOfOrderAreSorted;
var
  C: TBookContent;
begin
  AssertTrue(Import(BuildUmdRaw(1, ['三', '一', '二', '一又'], [8, 0, 4, 0], ['甲乙丙丁戊己']), C)
    = leNone);
  AssertEquals('none dropped', 4, Length(C.Chapters));
  AssertChapter('sorted', C, 0, '一', 0);
  AssertChapter('sorted', C, 1, '一又', 0);
  AssertChapter('sorted', C, 2, '二', 2);
  AssertChapter('sorted', C, 3, '三', 4);
end;

{ As the old reader did: after the last block, bytes that start neither '#' nor '$' end it. }
procedure TUmdTest.BytesThatStartNoBlockEndTheBlocks;
var
  C: TBookContent;
begin
  AssertTrue(Import(BuildUmd([Chapter('一', '甲乙')]) + #0#0'garbage', C) = leNone);
  AssertEquals(UTF8Encode(UnicodeString('甲乙')), UTF8Encode(C.Text));
end;

procedure TUmdTest.TitlesAndOffsetsOfDifferentCounts;
var
  C: TBookContent;
begin
  AssertTrue(Import(BuildUmdRaw(1, ['一'], [0, 4], ['甲乙丙丁']), C) = leNone);
  AssertEquals('fewer titles', 1, Length(C.Chapters));
  AssertChapter('fewer titles', C, 0, '一', 0);
  AssertTrue(Import(BuildUmdRaw(1, ['一', '二'], [4], ['甲乙丙丁']), C) = leNone);
  AssertEquals('fewer offsets', 1, Length(C.Chapters));
  AssertChapter('fewer offsets', C, 0, '一', 2);
end;

procedure TUmdTest.WrongMagic;
var
  B: RawByteString;
begin
  B := BuildUmd([Chapter('一', '甲')]);
  B[1] := #$88;
  AssertBad('wrong magic', B);
  AssertBad('empty file', '');
  AssertBad('a text file', 'just some text, not a book');
end;

procedure TUmdTest.CutInsideABlock;
var
  B: RawByteString;
begin
  B := BuildUmd([Chapter('一', '甲')]);
  // the magic, the whole #01 block, the #02 block's head and half its title
  AssertBad('cut in a block', Copy(B, 1, 4 + 8 + 5 + 2));
  AssertBad('cut in a block head', Copy(B, 1, 4 + 8 + 3));
  // after all the text: the closing #0C block (9 bytes) loses its last bytes
  AssertBad('cut in the last block', Copy(B, 1, Length(B) - 3));
end;

procedure TUmdTest.CutInsideAnAdditionalBlock;
var
  B: RawByteString;
begin
  B := BuildUmd([Chapter('一', '甲乙丙丁')]);
  AssertBad('cut in the text', Copy(B, 1, GUmdTextAt + 3));
  AssertBad('cut in the head of the text block', Copy(B, 1, GUmdTextAt - 4));
  // after all the text: #81's additional block (13 bytes for one text block) loses 2,
  // the #0C block after it is gone
  AssertBad('cut in the last additional block', Copy(B, 1, Length(B) - 9 - 2));
end;

procedure TUmdTest.DamagedZlib;
var
  B: RawByteString;
  I: Integer;
begin
  // a second, sound block follows: the damaged one is not just skipped
  B := BuildUmdRaw(1, ['一'], [0], ['甲乙丙丁戊己庚辛', '壬癸']);
  // after the two-byte zlib head: a final block of the reserved type
  for I := 3 to 6 do
    B[GUmdTextAt + I] := #$FF;
  AssertBad('damaged zlib', B);
end;

procedure TUmdTest.Comic;
begin
  AssertBad('a comic', BuildUmdRaw(2, ['一'], [0], ['甲']));
end;

procedure TUmdTest.NoTextBlocks;
begin
  AssertBad('no text blocks', BuildUmdRaw(1, ['一'], [0], []));
end;

procedure TUmdTest.TooMuchText;
var
  C: TBookContent;
begin
  UmdMaxTextBytes := 30;
  AssertBad('more text than allowed', BuildUmd([Chapter('一', Repeated('甲', 20))]));
  AssertTrue('at the limit', Import(BuildUmd([Chapter('一', Repeated('甲', 15))]), C)
    = leNone);
end;

procedure TUmdTest.LoadBookPicksUmdInAnyCase;
var
  C: TBookContent;
begin
  AssertTrue(LoadBook(WriteBook('A.UMD', BuildUmd([Chapter('一', '甲'#$2029'乙')])), beGBK, C)
    = leNone);
  AssertEquals(UTF8Encode(UnicodeString('甲'#10'乙')), UTF8Encode(C.Text));
  AssertTrue(C.FixedEncoding);
  AssertTrue('the format''s encoding, not the one asked for', C.Encoding = beUTF16LE);
  AssertEquals(1, Length(C.Chapters));
end;

initialization
  RegisterTest(TUmdTest);
end.
