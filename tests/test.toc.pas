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
  L := UnicodeString('第一章') + UnicodeString(StringOfChar('字', 45));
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

initialization
  RegisterTest(TTocTest);
end.
