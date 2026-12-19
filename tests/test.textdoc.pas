unit test.textdoc;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.textdoc;

type
  TTextDocTest = class(TTestCase)
  published
    procedure Normalizes;
    procedure IndexesParagraphs;
    procedure EmptyDocument;
    procedure WhitespaceOnlyParagraphIsBlank;
    procedure TrailingNewlineMakesAnEmptyLastParagraph;
    procedure ExcerptSkipsBlanksAndJoinsLines;
    procedure ExcerptStopsAtTheLimit;
    procedure ExcerptNeverSplitsASurrogatePair;
    procedure ExcerptClampsThePosition;
    procedure ExcerptWithAHugeLimit;
    procedure TextEndingInCrOrCrLf;
    // pins today's behaviour: U+00A0 counts as a blank, so a line of only NBSP is blank
    procedure NonBreakingSpaceLine;
    procedure TextAfterLeadingBlanksIsNotBlank;
    procedure SurrogatePairSurvivesNormalize;
    procedure LineEndingsArePlatformBreaks;
  end;

implementation

{ Phase-3 Task 9: a normalized text as a text file or the clipboard has it. }
procedure TTextDocTest.LineEndingsArePlatformBreaks;
var
  Eol: UnicodeString;
begin
  Eol := UnicodeString(LineEnding);
  AssertTrue(WithLineEndings('甲'#10'乙'#10) = '甲' + Eol + '乙' + Eol);
  AssertTrue(WithLineEndings(#10#10'a') = Eol + Eol + 'a');
  AssertTrue('no break', WithLineEndings('甲乙') = '甲乙');
  AssertTrue('empty', WithLineEndings('') = '');
end;

procedure TTextDocTest.Normalizes;
begin
  AssertTrue(NormalizeText('a'#13#10'b'#13'c'#10'd') = UnicodeString('a'#10'b'#10'c'#10'd'));
  AssertTrue(NormalizeText('a'#9'b'#0'c') = UnicodeString('a b c'));
  AssertTrue(NormalizeText(UnicodeString('a') + WideChar($2028) + 'b' + WideChar($2029) + 'c')
    = UnicodeString('a'#10'b'#10'c'));
end;

procedure TTextDocTest.IndexesParagraphs;
var
  D: TTextDoc;
  I: Integer;
begin
  D := TTextDoc.Create('ab'#10#10'cd');
  try
    AssertEquals(3, D.ParaCount);
    AssertEquals(0, D.ParaStart(0));  AssertEquals(2, D.ParaEnd(0));
    AssertEquals(3, D.ParaStart(1));  AssertEquals(3, D.ParaEnd(1));
    AssertEquals(4, D.ParaStart(2));  AssertEquals(6, D.ParaEnd(2));
    AssertEquals(0, D.ParaAt(0));     AssertEquals(0, D.ParaAt(2));
    AssertEquals(1, D.ParaAt(3));     AssertEquals(2, D.ParaAt(5));
    AssertEquals(2, D.ParaAt(999));   AssertEquals(0, D.ParaAt(-5));
    AssertTrue(D.IsBlankPara(1));     AssertFalse(D.IsBlankPara(0));
    for I := 0 to D.ParaCount - 1 do
      AssertEquals(I, D.ParaAt(D.ParaEnd(I)));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.EmptyDocument;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create('');
  try
    AssertEquals(0, D.Length);
    AssertEquals(1, D.ParaCount);
    AssertEquals(0, D.ParaStart(0));  AssertEquals(0, D.ParaEnd(0));
    AssertTrue(D.IsBlankPara(0));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.WhitespaceOnlyParagraphIsBlank;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create(UnicodeString(WideChar($3000)) + WideChar($3000) + ' ');
  try
    AssertTrue(D.IsBlankPara(0));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.TrailingNewlineMakesAnEmptyLastParagraph;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create('ab'#10);
  try
    AssertEquals(2, D.ParaCount);
    AssertEquals(3, D.ParaStart(1));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.ExcerptSkipsBlanksAndJoinsLines;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create(UnicodeString('　　ab'#10'cd'));
  try
    AssertTrue(D.Excerpt(0, 10) = UnicodeString('ab cd'));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.ExcerptStopsAtTheLimit;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create('abcdef');
  try
    AssertTrue(D.Excerpt(0, 3) = UnicodeString('abc'));
    AssertTrue(D.Excerpt(2, 100) = UnicodeString('cdef'));
    AssertTrue(D.Excerpt(0, 0) = UnicodeString(''));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.ExcerptNeverSplitsASurrogatePair;
var
  D: TTextDoc;
  Pair, R: UnicodeString;
begin
  Pair := UnicodeString(WideChar($D840)) + WideChar($DC00);
  D := TTextDoc.Create(UnicodeString('ab') + Pair + 'cd');
  try
    R := D.Excerpt(0, 3);
    AssertTrue(R = UnicodeString('ab') + Pair);
    AssertEquals(4, Length(R));
    // the limit falls on the pair's first unit when counting units, but the pair counts as one
    AssertTrue(D.Excerpt(2, 1) = Pair);
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.ExcerptClampsThePosition;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create('abc');
  try
    AssertTrue(D.Excerpt(-5, 10) = UnicodeString('abc'));
    AssertTrue(D.Excerpt(D.Length + 3, 10) = UnicodeString(''));
    AssertTrue(D.Excerpt(D.Length, 10) = UnicodeString(''));
  finally
    D.Free;
  end;
end;

{ The buffer is sized by the text left, not by the limit: 2 * High(Integer) overflows on
  32-bit targets and asks for 8 GB on 64-bit ones. }
procedure TTextDocTest.ExcerptWithAHugeLimit;
var
  D: TTextDoc;
  Before: PtrUInt;
begin
  D := TTextDoc.Create(UnicodeString('ab'#10'cd'));
  try
    Before := GetFPCHeapStatus.MaxHeapUsed;
    AssertTrue(D.Excerpt(0, High(Integer)) = UnicodeString('ab cd'));
    AssertTrue(D.Excerpt(1, High(Integer)) = UnicodeString('b cd'));
    AssertTrue('no buffer sized by the limit',
      GetFPCHeapStatus.MaxHeapUsed - Before < 1024 * 1024);
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.TextEndingInCrOrCrLf;
var
  A, B, C: TTextDoc;
begin
  A := TTextDoc.Create('ab'#13);
  B := TTextDoc.Create('ab'#13#10);
  C := TTextDoc.Create('ab'#10);
  try
    AssertEquals(3, A.Length);
    AssertEquals(3, B.Length);
    AssertEquals(C.Length, A.Length);
    AssertEquals(2, A.ParaCount);
    AssertEquals(2, B.ParaCount);
    AssertEquals(C.ParaCount, A.ParaCount);
  finally
    A.Free;
    B.Free;
    C.Free;
  end;
end;

procedure TTextDocTest.NonBreakingSpaceLine;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create(UnicodeString('a'#10) + WideChar($00A0) + WideChar($00A0) + #10'b');
  try
    AssertEquals(3, D.ParaCount);
    AssertTrue(D.IsBlankPara(1));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.TextAfterLeadingBlanksIsNotBlank;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create(UnicodeString('　　 x'));
  try
    AssertFalse(D.IsBlankPara(0));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.SurrogatePairSurvivesNormalize;
var
  Pair, S, R: UnicodeString;
begin
  Pair := UnicodeString(WideChar($D840)) + WideChar($DC00);
  S := UnicodeString('a') + Pair + 'b';
  R := NormalizeText(S);
  AssertTrue(R = S);
  AssertEquals($D840, Ord(R[2]));
  AssertEquals($DC00, Ord(R[3]));
end;

initialization
  RegisterTest(TTextDocTest);
end.
