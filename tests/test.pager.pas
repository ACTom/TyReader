unit test.pager;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.textdoc, tyreader.layout, tyreader.pager;

type
  TPagerTest = class(TTestCase)
  private
    Doc: TTextDoc;
    P: TReaderPager;
    Params: TLayoutParams;
    Metrics: TPagerMetrics;
    FCalls: Integer;
    function WidthOf(ACodePoint: Cardinal): Integer;
    function Cjk(ACount: Integer): UnicodeString;
    function MakeDoc(N: Integer): UnicodeString;
    function MixedDoc: UnicodeString;
    procedure Build(const AText: UnicodeString; AViewHeight: Integer = 100);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ShowsOnlyLinesThatFit;
    procedure PagesForwardAndBack;
    procedure NextThenPrevIsSymmetric;
    procedure PrevThenNextIsSymmetric;
    procedure LinesRoundTrip;
    procedure EveryVisibleLineFits;
    procedure EndOfBook;
    procedure GotoPosInsideBlankParagraph;
    procedure ViewShorterThanALine;
    procedure ReconfigureKeepsThePlace;
    procedure TwentyWidthsAndBackKeepThePlace;
    procedure PixelScrolling;
    procedure EmptyDocument;
    procedure AllBlankBook;
    procedure BlankParagraphsAtBothEnds;
    procedure OnlyLaysOutWhatItNeeds;
    procedure DegenerateMetrics;
    procedure MemoIsRefreshedByMemoDrivenMoves;
    procedure ScrollsBackDownAfterScrollingUpOnTheLastPage;
  end;

implementation

function TPagerTest.WidthOf(ACodePoint: Cardinal): Integer;
begin
  Inc(FCalls);
  if ACodePoint >= $2E80 then Result := 20 else Result := 10;
end;

function TPagerTest.Cjk(ACount: Integer): UnicodeString;
begin
  Result := '';
  SetLength(Result, ACount);
  if ACount > 0 then
    FillWord(Result[1], ACount, $4E2D);
end;

function TPagerTest.MakeDoc(N: Integer): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to N - 1 do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + Cjk(5);
  end;
end;

// 50 paragraphs, paragraph i has ((i mod 3) + 1) * 5 CJK chars
function TPagerTest.MixedDoc: UnicodeString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to 49 do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + Cjk(((I mod 3) + 1) * 5);
  end;
end;

procedure TPagerTest.Build(const AText: UnicodeString; AViewHeight: Integer);
begin
  FreeAndNil(P);
  FreeAndNil(Doc);
  Doc := TTextDoc.Create(AText);
  P := TReaderPager.Create(Doc);
  Metrics.ViewHeight := AViewHeight;
  P.Configure(Params, Metrics, @WidthOf);
end;

procedure TPagerTest.SetUp;
begin
  Params.Width := 100;
  Params.IndentChars := 0;
  Params.LetterSpacing := 0;
  Metrics.ViewHeight := 100;
  Metrics.LineHeight := 20;
  Metrics.ParaGap := 10;
  FCalls := 0;
end;

procedure TPagerTest.TearDown;
begin
  FreeAndNil(P);
  FreeAndNil(Doc);
end;

procedure TPagerTest.ShowsOnlyLinesThatFit;
var V: TVisibleLines;
begin
  Build(MakeDoc(6));
  V := P.VisibleLines;
  AssertEquals(3, Length(V));
  AssertEquals(0, V[0].Y);  AssertEquals(30, V[1].Y);  AssertEquals(60, V[2].Y);
end;

procedure TPagerTest.PagesForwardAndBack;
begin
  Build(MakeDoc(6));
  AssertTrue(P.NextPage);   AssertEquals(18, P.TopPos);
  AssertTrue(P.AtEnd);      AssertFalse(P.NextPage);   AssertEquals(18, P.TopPos);
  AssertTrue(P.PrevPage);   AssertEquals(0, P.TopPos);
  AssertFalse(P.PrevPage);
end;

procedure TPagerTest.NextThenPrevIsSymmetric;
var
  Tops: array[0..10] of Integer;
  I: Integer;
begin
  Build(MixedDoc, 200);
  Tops[0] := P.TopPos;
  for I := 1 to 10 do
  begin
    AssertTrue('next page ' + IntToStr(I), P.NextPage);
    Tops[I] := P.TopPos;
    AssertTrue('page ' + IntToStr(I) + ' moves forward', Tops[I] > Tops[I - 1]);
  end;
  for I := 9 downto 0 do
  begin
    AssertTrue('prev page back to ' + IntToStr(I), P.PrevPage);
    AssertEquals('top after prev page back to ' + IntToStr(I), Tops[I], P.TopPos);
  end;
  AssertEquals(0, P.TopPos);
end;

procedure TPagerTest.PrevThenNextIsSymmetric;
var Start: Integer;
begin
  Build(MixedDoc, 200);
  P.GotoPos(Doc.ParaStart(25));  Start := P.TopPos;
  AssertTrue(P.PrevPage);  AssertTrue(P.NextPage);
  AssertEquals(Start, P.TopPos);
end;

procedure TPagerTest.LinesRoundTrip;
var Start: Integer;
begin
  Build(MixedDoc, 200);
  P.GotoPos(Doc.ParaStart(10));
  Start := P.TopPos;
  AssertTrue(P.NextLine(3));  AssertTrue(P.PrevLine(3));
  AssertEquals(Start, P.TopPos);
end;

procedure TPagerTest.EveryVisibleLineFits;
const
  Paras: array[0..4] of Integer = (0, 7, 20, 33, 49);
var
  V: TVisibleLines;
  I, J: Integer;
begin
  Build(MixedDoc, 200);
  for I := Low(Paras) to High(Paras) do
  begin
    P.GotoPos(Doc.ParaStart(Paras[I]));
    V := P.VisibleLines;
    AssertTrue('at least one line', Length(V) > 0);
    AssertEquals('first Y is 0', 0, V[0].Y);
    for J := 0 to High(V) do
    begin
      if J > 0 then
        AssertTrue('Y ascends', V[J].Y > V[J - 1].Y);
      AssertTrue('line fits', V[J].Y + Metrics.LineHeight <= Metrics.ViewHeight);
    end;
  end;
end;

procedure TPagerTest.EndOfBook;
begin
  Build(MakeDoc(20));
  P.GotoEnd;
  AssertTrue(P.AtEnd);
  AssertEquals(1.0, P.Progress, 0.0001);
  AssertFalse(P.NextLine);  AssertFalse(P.NextParagraph);  AssertFalse(P.ScrollPixels(5));
end;

procedure TPagerTest.GotoPosInsideBlankParagraph;
begin
  Build(Cjk(5) + #10#10#10 + Cjk(5));
  P.GotoPos(6);
  AssertEquals(8, P.TopPos);
end;

procedure TPagerTest.ViewShorterThanALine;
begin
  Build(MakeDoc(6), 5);
  AssertEquals(1, Length(P.VisibleLines));
  AssertTrue(P.NextPage);  AssertEquals(6, P.TopPos);
end;

{ A re-layout shows the line containing the place asked for, not the line containing the
  previous layout's line start, and does not move the place itself. }
procedure TPagerTest.ReconfigureKeepsThePlace;
begin
  Build(Cjk(40));
  P.GotoPos(22);
  AssertEquals(20, P.TopPos);
  AssertEquals('the place asked for', 22, P.AnchorPos);
  Params.Width := 60;  P.Configure(Params, Metrics, @WidthOf);   // 3 per line
  AssertEquals('the line 21..23 contains 22', 21, P.TopPos);
  AssertEquals('the place is unchanged', 22, P.AnchorPos);
  Params.Width := 100;  P.Configure(Params, Metrics, @WidthOf);
  AssertEquals('back at the first width', 20, P.TopPos);
  AssertEquals(22, P.AnchorPos);
end;

procedure TPagerTest.TwentyWidthsAndBackKeepThePlace;
var
  I, Start, Anchor: Integer;
begin
  Build(MixedDoc + #10 + Cjk(400), 200);
  P.GotoPos(Doc.ParaStart(50) + 137);
  AssertTrue(P.NextLine(2));
  Start := P.TopPos;
  Anchor := P.AnchorPos;
  AssertEquals('a line move anchors on the new top', Start, Anchor);
  for I := 1 to 20 do
  begin
    Params.Width := 40 + I * 13;
    P.Configure(Params, Metrics, @WidthOf);
    AssertEquals('anchor kept at width ' + IntToStr(Params.Width), Anchor, P.AnchorPos);
    AssertTrue('the top line holds the anchor at width ' + IntToStr(Params.Width),
      (P.TopPos <= Anchor) and (Anchor - P.TopPos < Params.Width div 20 + 1));
  end;
  Params.Width := 100;
  P.Configure(Params, Metrics, @WidthOf);
  AssertEquals('the original top', Start, P.TopPos);
end;

procedure TPagerTest.PixelScrolling;
begin
  Build(MakeDoc(20));
  AssertTrue(P.ScrollPixels(7));
  AssertEquals(7, P.TopOffset);   AssertEquals(-7, P.VisibleLines[0].Y);
  AssertTrue(P.ScrollPixels(30)); // 37 px: past the 30 px first line, 7 px into the second
  AssertEquals(6, P.TopPos);      AssertEquals(7, P.TopOffset);
  AssertTrue(P.ScrollPixels(-37));
  AssertEquals(0, P.TopPos);      AssertEquals(0, P.TopOffset);
  AssertFalse(P.ScrollPixels(-5));
end;

procedure TPagerTest.EmptyDocument;
begin
  Build('');
  AssertEquals(0, Length(P.VisibleLines));
  AssertFalse(P.NextPage);  AssertFalse(P.PrevPage);  AssertFalse(P.NextLine);
  AssertEquals(1.0, P.Progress, 0.0001);
end;

procedure TPagerTest.AllBlankBook;
begin
  Build(#10#10#$3000#10'  '#10);
  AssertEquals('no lines', 0, Length(P.VisibleLines));
  AssertTrue(P.AtEnd);
  AssertFalse(P.NextPage);  AssertFalse(P.PrevPage);
  AssertFalse(P.NextLine);  AssertFalse(P.PrevLine);
  AssertFalse(P.NextParagraph);
  AssertFalse(P.ScrollPixels(10));  AssertFalse(P.ScrollPixels(-10));
  P.GotoEnd;  P.GotoStart;  P.GotoPos(3);
  AssertEquals(0, P.TopPos);
  AssertEquals(1.0, P.Progress, 0.0001);
end;

{ Paragraph starts: blanks at 0 and 1, text at 2, 8, 14, 20, 26, 32, blanks at 38..40. }
procedure TPagerTest.BlankParagraphsAtBothEnds;
begin
  Build(#10#10 + MakeDoc(6) + #10#10#10);
  AssertEquals('the first line after the leading blanks', 2, P.TopPos);
  AssertFalse(P.PrevPage);  AssertFalse(P.PrevLine);
  AssertTrue(P.NextPage);   AssertEquals(20, P.TopPos);
  AssertTrue('the trailing blanks hold no line', P.AtEnd);
  AssertEquals(1.0, P.Progress, 0.0001);
  AssertFalse(P.NextPage);  AssertFalse(P.NextLine);  AssertFalse(P.NextParagraph);
  AssertTrue(P.PrevPage);   AssertEquals(2, P.TopPos);
  P.GotoEnd;                AssertEquals(20, P.TopPos);
  P.GotoPos(39);
  AssertEquals('a place in the trailing blanks shows the last line', 32, P.TopPos);
  AssertEquals(39, P.AnchorPos);
  P.GotoPos(1);
  AssertEquals(2, P.TopPos);
end;

procedure TPagerTest.OnlyLaysOutWhatItNeeds;
begin
  Build(MakeDoc(20000));
  FCalls := 0;
  P.GotoPos(Doc.ParaStart(10000));
  P.NextPage;  P.PrevPage;
  AssertTrue('measured far fewer glyphs than the book has', FCalls < 5000);
end;

procedure TPagerTest.DegenerateMetrics;
begin
  Metrics.LineHeight := 0;
  Build(MakeDoc(6), 0);
  AssertEquals(1, Length(P.VisibleLines));
  AssertTrue(P.NextPage);  AssertEquals(6, P.TopPos);
  AssertTrue(P.PrevPage);  AssertEquals(0, P.TopPos);
  AssertTrue(P.NextLine(2));
  AssertTrue(P.ScrollPixels(25));
  AssertTrue(P.ScrollPixels(-1000));
  AssertEquals(0, P.TopPos);  AssertEquals(0, P.TopOffset);
  AssertTrue(P.NextParagraph);
  P.GotoEnd;
  AssertTrue(P.AtEnd);
  AssertEquals(30, P.TopPos);
  AssertFalse(P.NextPage);
  Params.Width := 0;
  P.Configure(Params, Metrics, @WidthOf);
  AssertEquals(30, P.TopPos);
  AssertTrue(P.PrevPage);
  AssertEquals(28, P.TopPos);          // one glyph per line: the last line of paragraph 4
end;

// Lines start at 0 (20 px), 5 (30 px), 11, 17, 23, 29; pages from 0 and from 5 both end before 23.
procedure TPagerTest.MemoIsRefreshedByMemoDrivenMoves;
begin
  Build(Cjk(10) + #10 + Cjk(5) + #10 + Cjk(5) + #10 + Cjk(5) + #10 + Cjk(5));
  AssertTrue(P.NextPage);   AssertEquals('1. next page', 23, P.TopPos);
  AssertTrue(P.PrevPage);   AssertEquals('2. prev page', 0, P.TopPos);
  AssertTrue(P.NextLine);   AssertEquals('3. next line', 5, P.TopPos);
  AssertTrue(P.NextPage);   AssertEquals('4. next page', 23, P.TopPos);
  AssertTrue(P.PrevLine(4));  AssertEquals('5. prev line x4', 0, P.TopPos);   // 23 -> 17 -> 11 -> 5 -> 0
  AssertTrue(P.NextPage);   AssertEquals('6. next page', 23, P.TopPos);
  AssertTrue(P.PrevPage);   AssertEquals('7. prev page', 0, P.TopPos);
end;

procedure TPagerTest.ScrollsBackDownAfterScrollingUpOnTheLastPage;
begin
  Build(MakeDoc(20));
  while P.NextPage do ;
  AssertEquals('last page top', 108, P.TopPos);
  AssertTrue('scroll up', P.ScrollPixels(-5));
  AssertEquals(102, P.TopPos);  AssertEquals(25, P.TopOffset);
  AssertTrue('scroll back down', P.ScrollPixels(5));
  AssertEquals(108, P.TopPos);  AssertEquals(0, P.TopOffset);
  AssertFalse('no further', P.ScrollPixels(5));
end;

initialization
  RegisterTest(TPagerTest);
end.
