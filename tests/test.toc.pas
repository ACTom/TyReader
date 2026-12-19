unit test.toc;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, DateUtils, fpcunit, testregistry, tyreader.textdoc, tyreader.toc,
  test.support;

type
  TTocTest = class(TTestCase)
  private
    function Titles(const AToc: TTocEntries): UnicodeString;
    function BuildFrom(const ALines: array of UnicodeString; const APattern: UnicodeString;
      out AToc: TTocEntries): TTextDoc;
  published
    procedure ChineseChapters;
    procedure SpecialHeadingsAndVolumes;
    procedure FullWidthAndChineseNumerals;
    procedure LongLinesAreNeverTitles;
    procedure IndentedTitleIsTrimmed;
    procedure EnglishChapters;
    procedure NumberTitlesAreTheFallback;
    procedure CustomPattern;
    procedure InvalidPatternReportsError;
    procedure MatchTimeFailureReportsError;
    procedure TooManyMatchesAreCapped;
    procedure EmptyDocHasNoToc;
    procedure TocIndexAtFindsTheChapter;
    procedure LargeBookTocIsQuick;
    procedure PrefixBeforeTheChapterIsKept;
    procedure YearsAreNotNumberTitles;
    procedure RoundAndLessonAreNotChapters;
    procedure EnglishNeedsARealNumeral;
    procedure DecimalIsNotANumberTitle;
    procedure FortyCharsIsTheLongestTitle;
    procedure TieGoesToTheEarlierPreset;
    procedure PresetAccessors;
    procedure TraditionalHeadings;
  end;

implementation

function JoinLines(const ALines: array of UnicodeString): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(ALines) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + ALines[I];
  end;
end;

{ N times C. StringOfChar('字', N) would give question marks: it takes a single-byte Char. }
function Repeated(C: WideChar; N: Integer): UnicodeString;
var
  I: Integer;
begin
  SetLength(Result, N);
  for I := 1 to N do
    Result[I] := C;
end;

const
  CharZi = WideChar($5B57);   // 字

function TTocTest.Titles(const AToc: TTocEntries): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(AToc) do
  begin
    if I > 0 then
      Result := Result + '|';
    Result := Result + AToc[I].Title;
  end;
end;

// builds the doc, runs BuildToc, asserts success; the caller frees the doc
function TTocTest.BuildFrom(const ALines: array of UnicodeString; const APattern: UnicodeString;
  out AToc: TTocEntries): TTextDoc;
var
  Trunc: Boolean;
  Err: string;
begin
  Result := TTextDoc.Create(JoinLines(ALines));
  AssertTrue(Err, BuildToc(Result, APattern, AToc, Trunc, Err));
end;

procedure TTocTest.ChineseChapters;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['第一章 风雨', '正文一', '第2章：归人', '正文二', '第三章已经写完了，他说。', '第十二回 好'], '', T);
  try
    AssertEquals(3, Length(T));
    AssertTrue(T[0].Title = UnicodeString('第一章 风雨'));
    AssertTrue(T[1].Title = UnicodeString('第2章：归人'));
    AssertTrue(T[2].Title = UnicodeString('第十二回 好'));
    AssertEquals(D.ParaStart(0), T[0].Position);
    AssertEquals(D.ParaStart(2), T[1].Position);
    AssertEquals(D.ParaStart(5), T[2].Position);
  finally
    D.Free;
  end;
end;

procedure TTocTest.SpecialHeadingsAndVolumes;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['序章', '楔子 一个开始', '卷一 江湖', '第一卷 江湖', '番外 一'], '', T);
  try
    AssertEquals(5, Length(T));
  finally
    D.Free;
  end;
end;

procedure TTocTest.FullWidthAndChineseNumerals;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['第１２章', '第一百零二章', '第两千章'], '', T);
  try
    AssertEquals(3, Length(T));
  finally
    D.Free;
  end;
end;

procedure TTocTest.LongLinesAreNeverTitles;
var
  D: TTextDoc;
  T: TTocEntries;
  L: UnicodeString;
begin
  L := UnicodeString('第一章') + Repeated(CharZi, 45);
  D := BuildFrom([L], '', T);
  try
    AssertEquals(0, Length(T));
  finally
    D.Free;
  end;
end;

procedure TTocTest.IndentedTitleIsTrimmed;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['　　第一章 风雨　'], '', T);
  try
    AssertEquals(1, Length(T));
    AssertTrue(T[0].Title = UnicodeString('第一章 风雨'));
    // the position is the paragraph's start, not the first visible character
    AssertEquals(0, T[0].Position);
  finally
    D.Free;
  end;
end;

procedure TTocTest.EnglishChapters;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['Chapter 1', 'text', 'CHAPTER IV The End', 'text', 'Chap. 3'], '', T);
  try
    AssertEquals(3, Length(T));
  finally
    D.Free;
  end;
end;

procedure TTocTest.NumberTitlesAreTheFallback;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['1', 'body', '2. 开始', 'body', '3、继续', 'body'], '', T);
  try
    AssertEquals(3, Length(T));
  finally
    D.Free;
  end;
  D := BuildFrom(['1', 'body', '2. 开始', 'body', '3、继续', '第一章 甲', 'body', '第二章 乙'], '', T);
  try
    AssertEquals(2, Length(T));
    AssertTrue(T[0].Title = UnicodeString('第一章 甲'));
  finally
    D.Free;
  end;
end;

procedure TTocTest.CustomPattern;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['Part 1', 'x', 'Part 2'], '^Part \d+', T);
  try
    AssertEquals(2, Length(T));
  finally
    D.Free;
  end;
end;

procedure TTocTest.InvalidPatternReportsError;
var
  D: TTextDoc;
  T: TTocEntries;
  Trunc: Boolean;
  Err: string;
begin
  D := TTextDoc.Create('a'#10'b');
  try
    SetLength(T, 3);
    AssertFalse(BuildToc(D, '(', T, Trunc, Err));
    AssertTrue(Err <> '');
    AssertEquals(0, Length(T));
  finally
    D.Free;
  end;
end;

{ A pattern that compiles but makes the engine raise while matching: no TOC, no exception. }
procedure TTocTest.MatchTimeFailureReportsError;
var
  D: TTextDoc;
  T: TTocEntries;
  Trunc: Boolean;
  Err: string;
begin
  // 'a' is a short line where a match can start: the engine runs the pattern there
  D := TTextDoc.Create('x'#10'a'#10'y');
  try
    SetLength(T, 3);
    AssertFalse(BuildToc(D, LoopStackPattern, T, Trunc, Err));
    AssertTrue('failed while matching: ' + Err, Pos('loop stack', Err) > 0);
    AssertEquals(0, Length(T));
    AssertFalse(Trunc);
  finally
    D.Free;
  end;
end;

procedure TTocTest.TooManyMatchesAreCapped;
var
  D: TTextDoc;
  T: TTocEntries;
  Trunc: Boolean;
  Err: string;
  S: UnicodeString;
  I: Integer;
begin
  S := '';
  for I := 1 to 6000 do
    S := S + 'x'#10;
  D := TTextDoc.Create(S);
  try
    AssertTrue(BuildToc(D, '.', T, Trunc, Err));
    AssertEquals(MaxTocEntries, Length(T));
    AssertTrue(Trunc);
  finally
    D.Free;
  end;
end;

procedure TTocTest.EmptyDocHasNoToc;
var
  D: TTextDoc;
  T: TTocEntries;
  Trunc: Boolean;
  Err: string;
begin
  D := TTextDoc.Create('');
  try
    AssertTrue(BuildToc(D, '', T, Trunc, Err));
    AssertEquals(0, Length(T));
    AssertFalse(Trunc);
  finally
    D.Free;
  end;
end;

procedure TTocTest.TocIndexAtFindsTheChapter;
var
  T: TTocEntries;
begin
  SetLength(T, 3);
  T[0].Position := 10;
  T[1].Position := 100;
  T[2].Position := 1000;
  AssertEquals(-1, TocIndexAt(T, 5));
  AssertEquals(0, TocIndexAt(T, 10));
  AssertEquals(0, TocIndexAt(T, 99));
  AssertEquals(1, TocIndexAt(T, 100));
  AssertEquals(2, TocIndexAt(T, 5000));
  SetLength(T, 0);
  AssertEquals(-1, TocIndexAt(T, 50));
end;

procedure TTocTest.LargeBookTocIsQuick;
const
  Total = 5000000;
  Step = 2500;
var
  Text, Head, Filler: UnicodeString;
  D: TTextDoc;
  T: TTocEntries;
  Trunc: Boolean;
  Err: string;
  Pos, Heads, I, N: Integer;
  T0: QWord;
  Ms: QWord;
begin
  SetLength(Text, Total);
  SetLength(Filler, Step);
  for I := 1 to Step do
    Filler[I] := WideChar($4E00 + (I mod 200));
  Filler[Step] := #10;
  Pos := 0;
  Heads := 0;
  while Pos + Step + 40 < Total do
  begin
    Inc(Heads);
    Head := UnicodeString('第') + UnicodeString(IntToStr(Heads)) + UnicodeString('章 标题') + #10;
    N := Length(Head);
    Move(Head[1], Text[Pos + 1], N * SizeOf(WideChar));
    Move(Filler[1], Text[Pos + N + 1], Step * SizeOf(WideChar));
    Inc(Pos, N + Step);
  end;
  SetLength(Text, Pos);
  D := TTextDoc.Create(Text);
  try
    T0 := GetTickCount64;
    AssertTrue(BuildToc(D, '', T, Trunc, Err));
    Ms := GetTickCount64 - T0;
    AssertTrue('took ' + IntToStr(Ms) + ' ms', Ms < 500);
    AssertEquals(Heads, Length(T));
    AssertFalse(Trunc);
  finally
    D.Free;
  end;
end;

{ Phase-2 M4: a short prefix (正文, a volume) before 第N章; the title is the whole line. }
procedure TTocTest.PrefixBeforeTheChapterIsKept;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['正文 第一章 风雨', '正文。', '第一卷 第一章 风雨', '正文。'], '', T);
  try
    AssertEquals('found ' + string(UTF8Encode(Titles(T))), 2, Length(T));
    AssertTrue(T[0].Title = UnicodeString('正文 第一章 风雨'));
    AssertTrue(T[1].Title = UnicodeString('第一卷 第一章 风雨'));
    AssertEquals(D.ParaStart(2), T[1].Position);
  finally
    D.Free;
  end;
end;

{ Phase-2 M4: years are no chapter numbers, and a preset with one match wins when none has two. }
procedure TTocTest.YearsAreNotNumberTitles;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['第一章', '正文。', '1998', '正文。', '2003', '正文。', '1949', '正文。'], '', T);
  try
    AssertTrue('found ' + string(UTF8Encode(Titles(T))), Titles(T) = UnicodeString('第一章'));
  finally
    D.Free;
  end;
  // just outside 1900..2099 a four-digit line is still a number title
  D := BuildFrom(['1899', 'x', '2100', 'x', '0999', 'x', '１９９８'], TocPresetPattern(2), T);
  try
    AssertTrue('found ' + string(UTF8Encode(Titles(T))), Titles(T) = '1899|2100|0999');
  finally
    D.Free;
  end;
end;

procedure TTocTest.RoundAndLessonAreNotChapters;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['第一回合他输了', '正文。', '第三节课', '正文。', '第一回 开端', '正文。', '第三节',
    '第二回'], '', T);
  try
    AssertTrue('found ' + string(UTF8Encode(Titles(T))),
      Titles(T) = UnicodeString('第一回 开端|第三节|第二回'));
  finally
    D.Free;
  end;
end;

procedure TTocTest.EnglishNeedsARealNumeral;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['Chapter Mix', 'text', 'Chapter 12', 'text', 'CHAPTER IV', 'text', 'chapter ix',
    'Chapter Dim lights'], '', T);
  try
    AssertTrue('found ' + string(UTF8Encode(Titles(T))),
      Titles(T) = 'Chapter 12|CHAPTER IV|chapter ix');
  finally
    D.Free;
  end;
end;

procedure TTocTest.DecimalIsNotANumberTitle;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['3.14', 'x', '12', 'x', '13. 归来', 'x', '12:30', 'x', '１．５'], '', T);
  try
    AssertTrue('found ' + string(UTF8Encode(Titles(T))),
      Titles(T) = UnicodeString('12|13. 归来'));
  finally
    D.Free;
  end;
end;

{ MaxTitleChars counts the trimmed paragraph: 40 is a title, 41 is not. }
procedure TTocTest.FortyCharsIsTheLongestTitle;
var
  D: TTextDoc;
  T: TTocEntries;
  L40, L41: UnicodeString;
begin
  L40 := UnicodeString('第一章') + Repeated(CharZi, 37);
  L41 := UnicodeString('第二章') + Repeated(CharZi, 38);
  AssertEquals(40, Length(L40));
  AssertEquals(41, Length(L41));
  D := BuildFrom([L40, 'x', L41, 'x', UnicodeString('　　') + L40 + UnicodeString('　')], '', T);
  try
    AssertEquals(2, Length(T));
    AssertTrue(T[0].Title = L40);
    AssertTrue('blanks around do not count', T[1].Title = L40);
    AssertEquals(D.ParaStart(4), T[1].Position);
  finally
    D.Free;
  end;
end;

{ Automatic: the first preset with two matches; else the most matches, a tie to the earlier. }
procedure TTocTest.TieGoesToTheEarlierPreset;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['Chapter 1', 'text', '第一章 开始', 'text'], '', T);
  try
    AssertTrue('chinese before english', Titles(T) = UnicodeString('第一章 开始'));
  finally
    D.Free;
  end;
  D := BuildFrom(['7', 'text', 'Chapter 1', 'text'], '', T);
  try
    AssertTrue('english before number', Titles(T) = 'Chapter 1');
  finally
    D.Free;
  end;
  D := BuildFrom(['甲', '5', '乙'], '', T);
  try
    AssertTrue('one match beats none', Titles(T) = '5');
  finally
    D.Free;
  end;
  D := BuildFrom(['Chapter 1', 'x', 'Chapter 2', 'x', '1', 'x', '2', 'x', '3'], '', T);
  try
    AssertTrue('the first with two, not the most', Titles(T) = 'Chapter 1|Chapter 2');
  finally
    D.Free;
  end;
end;

procedure TTocTest.PresetAccessors;
var
  I: Integer;
begin
  AssertEquals(3, TocPresetCount);
  AssertEquals('chinese', TocPresetKey(0));
  AssertEquals('english', TocPresetKey(1));
  AssertEquals('number', TocPresetKey(2));
  for I := 0 to TocPresetCount - 1 do
    AssertTrue(TocPresetPattern(I) <> '');
  AssertEquals('', TocPresetKey(-1));
  AssertEquals('', TocPresetKey(TocPresetCount));
  AssertTrue(TocPresetPattern(-1) = '');
  AssertTrue(TocPresetPattern(TocPresetCount) = '');
end;

{ The chinese preset also reads the traditional forms, as a book converted to traditional (or
  one written in it) shows them: 節 兩 萬 課 後記/后記 尾聲 終章. }
procedure TTocTest.TraditionalHeadings;
var
  D: TTextDoc;
  T: TTocEntries;
begin
  D := BuildFrom(['第一節 風雨', '正文。', '第三節課', '第兩千章', '第一萬章', '後記', '后記 一',
    '尾聲', '終章'], '', T);
  try
    AssertTrue('found ' + string(UTF8Encode(Titles(T))),
      Titles(T) = UnicodeString('第一節 風雨|第兩千章|第一萬章|後記|后記 一|尾聲|終章'));
  finally
    D.Free;
  end;
end;

initialization
  RegisterTest(TTocTest);
end.
