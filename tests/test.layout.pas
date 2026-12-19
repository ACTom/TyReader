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
    procedure AssertRunMoves(const APunct: UnicodeString);
  published
    procedure CjkWrapsAtWidth;
    procedure FirstLineIndent;
    procedure IndentSkipsLeadingWhitespace;
    procedure NoIndentKeepsLeadingWhitespace;
    procedure PunctuationNeverStartsALine;
    procedure FullStopAndClosingQuoteMoveTogether;
    procedure ExclamationAndClosingQuoteMoveTogether;
    procedure EllipsisStaysWhole;
    procedure DashStaysWhole;
    procedure BracketAndCommaMoveTogether;
    procedure DialogueNeverStartsALineWithPunctuation;
    procedure CommaAfterASpaceTakesTheWord;
    procedure CommaAfterAWordTakesTheWord;
    procedure PunctuationOnlyParagraphStillBreaks;
    procedure WordsStayWhole;
    procedure OverlongWordBreaksAnywhere;
    procedure BlankParagraphHasNoLines;
    procedure NarrowerThanOneGlyph;
    procedure SurrogatePairsStayTogether;
    procedure LetterSpacingCounts;
    procedure HugeParagraphIsLinear;
    procedure SpansCoverTheParagraphInOrder;
    procedure OffsetsAreDocumentRelative;
    procedure CodePointAtReadsSurrogatePairs;
  end;

implementation

function TLayoutTest.WidthOf(ACodePoint: Cardinal): Integer;
begin
  case ACodePoint of
    $201C, $201D, $2014, $2026: Result := 20;   // full width in a CJK font
  else
    if ACodePoint >= $2E80 then Result := 20 else Result := 10;
  end;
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

{ 一二三四 + APunct + 五 at five glyphs per line: the punctuation run takes 四 with it. }
procedure TLayoutTest.AssertRunMoves(const APunct: UnicodeString);
var L: TLineSpans;
begin
  L := Spans(#$4E00#$4E8C#$4E09#$56DB + APunct + #$4E94, 100, 0);
  AssertEquals('lines', 2, Length(L));
  AssertSpan(L[0], 0, 3, 0);
  AssertSpan(L[1], 3, 2 + Length(APunct), 0);
end;

procedure TLayoutTest.FullStopAndClosingQuoteMoveTogether;
begin
  AssertRunMoves(#$3002#$201D);   // 。”
end;

procedure TLayoutTest.ExclamationAndClosingQuoteMoveTogether;
begin
  AssertRunMoves(#$FF01#$201D);   // ！”
end;

procedure TLayoutTest.EllipsisStaysWhole;
begin
  AssertRunMoves(#$2026#$2026);   // ……
end;

procedure TLayoutTest.DashStaysWhole;
begin
  AssertRunMoves(#$2014#$2014);   // ——
end;

procedure TLayoutTest.BracketAndCommaMoveTogether;
begin
  AssertRunMoves(#$FF09#$FF0C);   // ），
end;

{ The reviewer's dialogue samples at 25 widths: no continuation line starts with a
  no-line-start glyph, and none is a lone closing quote. }
procedure TLayoutTest.DialogueNeverStartsALineWithPunctuation;
const
  Samples: array[0..3] of UnicodeString = (
    #$4ED6#$62AC#$8D77#$5934#$6765#$770B#$7740#$5979#$8BF4#$FF1A#$201C#$4F60#$771F#$7684
      + #$8981#$8D70#$5417#$FF1F#$201D#$5979#$6CA1#$6709#$56DE#$7B54#$3002,
    #$201C#$4E0D#$884C#$FF01#$201D#$4ED6#$558A#$9053#$FF0C#$201C#$7EDD#$5BF9#$4E0D#$884C
      + #$2026#$2026#$201D#$8BDD#$6CA1#$8BF4#$5B8C#$5C31#$505C#$4F4F#$4E86#$3002,
    #$5979#$7B11#$4E86#$7B11#$FF08#$5176#$5B9E#$5E76#$4E0D#$60F3#$7B11#$FF09#$FF0C#$7136
      + #$540E#$8BF4#$FF1A#$201C#$597D#$5427#$3002#$201D,
    #$96E8#$8D8A#$4E0B#$8D8A#$5927#$2014#$2014#$4ED6#$60F3#$8D77#$4E86#$90A3#$53E5#$8BDD
      + #$FF1A#$201C#$5929#$8981#$4E0B#$96E8#$FF0C#$5A18#$8981#$5AC1#$4EBA#$3002#$201D);
var
  L: TLineSpans;
  K, W, I: Integer;
  S: UnicodeString;
begin
  for K := Low(Samples) to High(Samples) do
  begin
    S := Samples[K];
    for W := 6 to 30 do
    begin
      L := Spans(S, W * 20, 2);
      for I := 1 to High(L) do
      begin
        AssertFalse(Format('sample %d, %d glyphs: line %d starts with punctuation', [K, W, I]),
          IsNoLineStart(Ord(S[L[I].Start + 1])));
        AssertFalse(Format('sample %d, %d glyphs: line %d is a lone quote', [K, W, I]),
          (L[I].Len = 1) and (S[L[I].Start + 1] = #$201D));
      end;
    end;
  end;
end;

procedure TLayoutTest.CommaAfterASpaceTakesTheWord;
var L: TLineSpans;
begin
  L := Spans('aa word ,b', 80, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 2, 0);  AssertSpan(L[1], 3, 7, 0);
end;

procedure TLayoutTest.CommaAfterAWordTakesTheWord;
var L: TLineSpans;
begin
  L := Spans('xx abc,d', 60, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 2, 0);  AssertSpan(L[1], 3, 5, 0);
  // a word that is the whole line gives up only its last letter
  L := Spans('abcdef,g', 60, 0);
  AssertEquals(2, Length(L));
  AssertSpan(L[0], 0, 5, 0);  AssertSpan(L[1], 5, 3, 0);
end;

procedure TLayoutTest.PunctuationOnlyParagraphStillBreaks;
var
  L: TLineSpans;
  S: UnicodeString;
  I, PrevEnd: Integer;
begin
  S := '';
  SetLength(S, 40);
  FillWord(S[1], 40, $3002);
  L := Spans(#$4E00 + S, 60, 0);
  AssertTrue('several lines', Length(L) > 5);
  PrevEnd := 0;
  for I := 0 to High(L) do
  begin
    AssertEquals('contiguous', PrevEnd, L[I].Start);
    AssertTrue('not empty', L[I].Len > 0);
    PrevEnd := L[I].Start + L[I].Len;
  end;
  AssertEquals(41, PrevEnd);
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

{ Phase-2 M13: the one copy, which the view reads its glyphs with too. }
procedure TLayoutTest.CodePointAtReadsSurrogatePairs;
const
  Text: UnicodeString = 'a'#$4E2D#$D840#$DC00#$D840'b'#$DC00;
var
  N: Integer;

  function At(P, AEnd: Integer): Integer;
  begin
    Result := Integer(CodePointAt(Text, P, AEnd, N));
  end;

begin
  AssertEquals(Ord('a'), At(0, Length(Text)));
  AssertEquals(1, N);
  AssertEquals($4E2D, At(1, Length(Text)));
  AssertEquals(1, N);
  AssertEquals('a pair is one character', $20000, At(2, Length(Text)));
  AssertEquals(2, N);
  AssertEquals('a pair cut by the end is its first half', $D840, At(2, 3));
  AssertEquals(1, N);
  AssertEquals('a lone high half', $D840, At(4, Length(Text)));
  AssertEquals(1, N);
  AssertEquals('a lone low half', $DC00, At(6, Length(Text)));
  AssertEquals(1, N);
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
