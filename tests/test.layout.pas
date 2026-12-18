unit test.layout;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.layout;

type
  TLayoutTest = class(TTestCase)
  private
    function WidthOf(ACodePoint: Cardinal): Integer;
    function Spans(const S: UnicodeString; AWidth, AIndent: Integer;
      ASpacing: Integer = 0; AStart: Integer = 0): TLineSpans;
    procedure AssertSpan(const ASpan: TLineSpan; AStart, ALen, AIndent: Integer);
  published
    procedure CjkWrapsAtWidth;
    procedure FirstLineIndent;
    procedure IndentSkipsLeadingWhitespace;
    procedure NoIndentKeepsLeadingWhitespace;
    procedure PunctuationNeverStartsALine;
    procedure WordsStayWhole;
    procedure OverlongWordBreaksAnywhere;
    procedure BlankParagraphHasNoLines;
    procedure NarrowerThanOneGlyph;
    procedure SurrogatePairsStayTogether;
    procedure LetterSpacingCounts;
    procedure HugeParagraphIsLinear;
    procedure SpansCoverTheParagraphInOrder;
    procedure OffsetsAreDocumentRelative;
  end;

implementation

function TLayoutTest.WidthOf(ACodePoint: Cardinal): Integer;
begin
  if ACodePoint >= $2E80 then Result := 20 else Result := 10;
end;

function TLayoutTest.Spans(const S: UnicodeString; AWidth, AIndent: Integer;
  ASpacing: Integer; AStart: Integer): TLineSpans;
var P: TLayoutParams;
begin
  P.Width := AWidth;
  P.IndentChars := AIndent;
  P.LetterSpacing := ASpacing;
  Result := BreakParagraph(S, AStart, Length(S), P, @WidthOf);
end;

procedure TLayoutTest.AssertSpan(const ASpan: TLineSpan; AStart, ALen, AIndent: Integer);
begin
  AssertEquals('span start', AStart, ASpan.Start);
  AssertEquals('span length', ALen, ASpan.Len);
  AssertEquals('span indent', AIndent, ASpan.Indent);
end;

procedure TLayoutTest.CjkWrapsAtWidth;
var L: TLineSpans;
begin
  L := Spans(#$4E00#$4E8C#$4E09#$56DB#$4E94#$516D#$4E03#$516B#$4E5D#$5341, 100, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 5, 0);  AssertSpan(L[1], 5, 5, 0);
end;

procedure TLayoutTest.FirstLineIndent;
var L: TLineSpans;
begin
  L := Spans(#$4E00#$4E8C#$4E09#$56DB#$4E94#$516D#$4E03#$516B#$4E5D#$5341, 100, 2);
  AssertEquals(3, Length(L));
  AssertSpan(L[0], 0, 3, 40);  AssertSpan(L[1], 3, 5, 0);  AssertSpan(L[2], 8, 2, 0);
end;

procedure TLayoutTest.IndentSkipsLeadingWhitespace;
var L: TLineSpans;
begin
  L := Spans(#$3000#$3000#$4F60#$597D, 100, 2);
  AssertEquals(1, Length(L));
  AssertSpan(L[0], 2, 2, 40);
end;

procedure TLayoutTest.NoIndentKeepsLeadingWhitespace;
var L: TLineSpans;
begin
  L := Spans(#$3000#$3000#$4F60#$597D, 100, 0);
  AssertEquals(1, Length(L));
  AssertSpan(L[0], 0, 4, 0);
end;

procedure TLayoutTest.PunctuationNeverStartsALine;
var L: TLineSpans;
begin
  L := Spans(#$4E00#$4E8C#$4E09#$56DB#$4E94#$FF0C#$516D, 100, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 4, 0);  AssertSpan(L[1], 4, 3, 0);
end;

procedure TLayoutTest.WordsStayWhole;
var L: TLineSpans;
begin
  L := Spans('hello world', 80, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 5, 0);  AssertSpan(L[1], 6, 5, 0);
end;

procedure TLayoutTest.OverlongWordBreaksAnywhere;
var L: TLineSpans;
begin
  L := Spans('abcdefghij', 50, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 5, 0);  AssertSpan(L[1], 5, 5, 0);
end;

procedure TLayoutTest.BlankParagraphHasNoLines;
begin
  AssertEquals('empty', 0, Length(Spans('', 100, 0)));
  AssertEquals('ideographic space and space', 0, Length(Spans(#$3000' ', 100, 0)));
  AssertEquals('blank with indent', 0, Length(Spans(#$3000' ', 100, 2)));
end;

procedure TLayoutTest.NarrowerThanOneGlyph;
var L: TLineSpans;
begin
  L := Spans('ab', 5, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 1, 0);  AssertSpan(L[1], 1, 1, 0);
  L := Spans('ab', 0, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 1, 0);  AssertSpan(L[1], 1, 1, 0);
end;

procedure TLayoutTest.SurrogatePairsStayTogether;
var L: TLineSpans;
begin
  L := Spans(#$D840#$DC00#$D840#$DC00#$D840#$DC00, 30, 0);
  AssertEquals(3, Length(L));
  AssertSpan(L[0], 0, 2, 0);  AssertSpan(L[1], 2, 2, 0);  AssertSpan(L[2], 4, 2, 0);
end;

procedure TLayoutTest.LetterSpacingCounts;
var L: TLineSpans;
begin
  L := Spans(#$4E00#$4E8C#$4E09#$56DB#$4E94#$516D#$4E03#$516B#$4E5D#$5341, 100, 0, 5);
  AssertEquals(3, Length(L));
  AssertSpan(L[0], 0, 4, 0);  AssertSpan(L[1], 4, 4, 0);  AssertSpan(L[2], 8, 2, 0);
end;

procedure TLayoutTest.HugeParagraphIsLinear;
var
  L: TLineSpans;
  Huge: UnicodeString;
  T0: QWord;
begin
  Huge := '';
  SetLength(Huge, 200000);
  FillWord(Huge[1], 200000, $4E2D);
  T0 := GetTickCount64;
  L := Spans(Huge, 1000, 0);
  AssertEquals(4000, Length(L));
  AssertTrue('under 2 seconds', GetTickCount64 - T0 < 2000);
end;

procedure TLayoutTest.SpansCoverTheParagraphInOrder;
var
  S: UnicodeString;
  L: TLineSpans;
  I, J, PrevEnd: Integer;
begin
  S := #$3000#$3000'Hello, world! '#$4F60#$597D#$FF0C#$4E16#$754C#$3002' This is a test of mixed text, with words.'#$FF01;
  L := Spans(S, 130, 2);
  AssertTrue('several lines', Length(L) > 2);
  PrevEnd := 2;  // the two leading ideographic spaces are skipped by the indent rule
  for I := 0 to High(L) do
  begin
    AssertTrue('span ' + IntToStr(I) + ' starts at or after previous end', L[I].Start >= PrevEnd);
    for J := PrevEnd to L[I].Start - 1 do
      AssertEquals('gap holds only spaces', ' ', string(S[J + 1]));
    AssertTrue('span is not empty', L[I].Len > 0);
    PrevEnd := L[I].Start + L[I].Len;
  end;
  AssertEquals('last span ends at the paragraph end', Length(S), PrevEnd);
end;

procedure TLayoutTest.OffsetsAreDocumentRelative;
var L: TLineSpans;
begin
  L := Spans('xxxxxxx'#$4E00#$4E8C#$4E09#$56DB#$4E94#$516D, 100, 0, 0, 7);
  AssertEquals(2, Length(L));
  AssertEquals(7, L[0].Start);
  AssertEquals(5, L[0].Len);
  AssertEquals(12, L[1].Start);
end;

initialization
  RegisterTest(TLayoutTest);
end.
