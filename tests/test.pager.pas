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
    procedure ShowsTheLineCutAtTheFoot;
    procedure PagesForwardAndBack;
    procedure NextThenPrevIsSymmetric;
    procedure PrevThenNextIsSymmetric;
    procedure LinesRoundTrip;
    procedure OnlyTheLastVisibleLineIsCut;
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
    procedure HugeScrollDeltaDoesNotOverflow;
    procedure ScrollStopsSmoothlyAtTheEnd;
    procedure LongScrollIsLinear;
    procedure PrevPageWithAnOffset;
    procedure NextParagraphSkipsBlankLines;
    procedure ScrollEndIsKeptUntilConfigure;
    procedure LinesOfAnyRowsAroundTheView;
    procedure PixelsFromIsTheDistanceMoved;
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

{ The line the bottom edge cuts is there at a whole line too: scrolling past one must not make
  it blink. }
procedure TPagerTest.ShowsTheLineCutAtTheFoot;
var
  V: TVisibleLines;
  I: Integer;
begin
  Build(MakeDoc(6));
  V := P.VisibleLines;
  AssertEquals(4, Length(V));
  AssertEquals(0, V[0].Y);  AssertEquals(30, V[1].Y);  AssertEquals(60, V[2].Y);
  AssertEquals('10 px of it', 90, V[3].Y);
  AssertEquals('a paragraph ends there', 10, V[0].Gap);
  for I := 1 to 60 do
  begin
    AssertTrue(P.ScrollPixels(1));
    V := P.VisibleLines;
    AssertTrue('covered to the foot after ' + IntToStr(I),
      V[High(V)].Y + 20 + V[High(V)].Gap >= 100);
  end;
end;

{ A window of rows over the book, from above the view to below it: every line there once, one
  under the other, and the same line at the same row whichever window it is asked in. }
procedure TPagerTest.LinesOfAnyRowsAroundTheView;
var
  V, W: TVisibleLines;
  AtEnd: Boolean;
  I, J, Found: Integer;
begin
  Build(MixedDoc);
  P.GotoPos(200);
  P.ScrollPixels(7);
  V := P.LinesBetween(-150, 250, AtEnd);
  AssertFalse(AtEnd);
  AssertTrue('from the first row', (V[0].Y <= -150) and (V[0].Y + 20 + V[0].Gap > -150));
  AssertTrue('to the last', V[High(V)].Y + 20 + V[High(V)].Gap >= 250);
  for I := 1 to High(V) do
    AssertEquals(V[I - 1].Y + 20 + V[I - 1].Gap, V[I].Y);
  W := P.VisibleLines;
  for I := 0 to High(W) do
  begin
    Found := 0;
    for J := 0 to High(V) do
      if (V[J].Span.Start = W[I].Span.Start) and (V[J].Y = W[I].Y) then
        Inc(Found);
    AssertEquals('line ' + IntToStr(I), 1, Found);
  end;
  // above the book and below it
  P.GotoStart;
  V := P.LinesBetween(-500, 10, AtEnd);
  AssertEquals('nothing above the first line', 0, V[0].Y);
  V := P.LinesBetween(-500, -400, AtEnd);
  AssertEquals(0, Length(V));
  P.GotoEnd;
  V := P.LinesBetween(0, 5000, AtEnd);
  AssertTrue('the last line of the book', AtEnd);
  V := P.LinesBetween(4000, 5000, AtEnd);
  AssertEquals(0, Length(V));
  AssertTrue(AtEnd);
end;

procedure TPagerTest.PixelsFromIsTheDistanceMoved;
var
  Pos, Off, Delta, I: Integer;
begin
  Build(MixedDoc);
  P.GotoPos(200);
  for I := 1 to 40 do
  begin
    Pos := P.TopPos;
    Off := P.TopOffset;
    AssertTrue(P.ScrollPixels(13));
    AssertTrue(P.PixelsFrom(Pos, Off, 100, Delta));
    AssertEquals('down', 13, Delta);
  end;
  for I := 1 to 30 do
  begin
    Pos := P.TopPos;
    Off := P.TopOffset;
    AssertTrue(P.ScrollPixels(-37));
    AssertTrue(P.PixelsFrom(Pos, Off, 100, Delta));
    AssertEquals('up', -37, Delta);
  end;
  Pos := P.TopPos;
  Off := P.TopOffset;
  AssertTrue(P.PixelsFrom(Pos, Off, 100, Delta));
  AssertEquals('not moved', 0, Delta);
  P.GotoEnd;
  AssertFalse('too far', P.PixelsFrom(Pos, Off, 100, Delta));
  AssertTrue('far enough allowed', P.PixelsFrom(Pos, Off, 100000, Delta));
  I := Delta;
  P.GotoPos(Pos);
  P.ScrollPixels(Off);
  P.GotoStart;
  AssertFalse(P.PixelsFrom(Doc.Length, 0, 100, Delta));
  AssertTrue('it was a real distance', I > 100);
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

procedure TPagerTest.OnlyTheLastVisibleLineIsCut;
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
      AssertTrue('in full view', (J = High(V)) or (V[J].Y + Metrics.LineHeight <= Metrics.ViewHeight));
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

{ A short book (8 lines of 30 px, under three 100 px pages), so one call reaches the end:
  a call moves at most ten view heights. The first call leaves a pixel offset, which the
  huge delta once overflowed into a negative offset. }
procedure TPagerTest.HugeScrollDeltaDoesNotOverflow;
var
  V: TVisibleLines;
begin
  Build(MakeDoc(8));
  AssertTrue(P.ScrollPixels(7));
  AssertTrue('to the end', P.ScrollPixels(High(Integer)));
  AssertTrue('no negative offset', P.TopOffset >= 0);
  AssertTrue('at the end', P.AtEnd);
  V := P.VisibleLines;
  AssertEquals('the last line is shown', 42, V[High(V)].Span.Start);
  AssertFalse('no further', P.ScrollPixels(High(Integer)));
  AssertTrue('back', P.ScrollPixels(Low(Integer)));
  AssertEquals('at the start', 0, P.TopPos);
  AssertEquals(0, P.TopOffset);
  AssertFalse(P.ScrollPixels(Low(Integer)));
end;

{ From the last page but one, one pixel at a time: every step moves the text up by exactly one
  pixel, and the scroll stops where the last line's bottom is on the bottom edge of the view.
  With 110 px the line-aligned last page shows the last line higher than that. }
procedure TPagerTest.ScrollStopsSmoothlyAtTheEnd;
var
  Before, After: TVisibleLines;
  J, Steps, LastStart, Top, Off: Integer;
  Step: string;
begin
  Build(MixedDoc, 110);
  P.GotoEnd;
  Before := P.VisibleLines;
  LastStart := Before[High(Before)].Span.Start;
  AssertTrue(P.PrevPage);
  AssertFalse('the last line is below this page', P.AtEnd);
  Steps := 0;
  Before := P.VisibleLines;
  Top := P.TopPos;
  Off := P.TopOffset;
  while P.ScrollPixels(1) do
  begin
    Inc(Steps);
    Step := 'step ' + IntToStr(Steps) + ': ';
    AssertTrue(Step + 'ends', Steps < 1000);
    AssertTrue(Step + 'forward', (P.TopPos > Top) or ((P.TopPos = Top) and (P.TopOffset > Off)));
    After := P.VisibleLines;
    // the line now at the top was on screen before, one pixel lower
    J := 0;
    while (J <= High(Before)) and (Before[J].Span.Start <> After[0].Span.Start) do
      Inc(J);
    AssertTrue(Step + 'the top line was on screen', J <= High(Before));
    AssertEquals(Step + 'one pixel', Before[J].Y - 1, After[0].Y);
    Before := After;
    Top := P.TopPos;
    Off := P.TopOffset;
  end;
  AssertTrue('scrolled more than a line', Steps > Metrics.LineHeight);
  AssertTrue(P.AtEnd);
  AssertEquals('the last line is the last one shown', LastStart, Before[High(Before)].Span.Start);
  AssertEquals('its bottom is on the bottom edge', Metrics.ViewHeight,
    Before[High(Before)].Y + Metrics.LineHeight);
  AssertFalse('no further', P.ScrollPixels(1));
  AssertEquals(Top, P.TopPos);
  AssertEquals(Off, P.TopOffset);
end;

{ 100 calls of ten view heights (2,000,000 px) into a 5 MB book (2.5 million UTF-16 units,
  about 490,000 lines of 20 and 30 px): each call finds the end once instead of testing for
  it on every line it passes. }
procedure TPagerTest.LongScrollIsLinear;
const
  ParaChars = 60;
  ParaCount = 41000;
var
  S: UnicodeString;
  I, Moved: Integer;
  T0, Ms: QWord;
begin
  S := '';
  SetLength(S, ParaCount * (ParaChars + 1) - 1);
  FillWord(S[1], Length(S), $4E2D);
  for I := 1 to ParaCount - 1 do
    S[I * (ParaChars + 1)] := #10;
  Build(S, 2000);
  Moved := 0;
  T0 := GetTickCount64;
  for I := 1 to 100 do
    if P.ScrollPixels(10 * Metrics.ViewHeight) then
      Inc(Moved);
  Ms := GetTickCount64 - T0;
  AssertEquals('every call moves', 100, Moved);
  AssertFalse('the end is still ahead', P.AtEnd);
  AssertTrue(Format('100 calls took %d ms', [Ms]), Ms < 300);
end;

{ Lines start every 6 units and are 30 px apart; 3 fit in 100 px. }
procedure TPagerTest.PrevPageWithAnOffset;
var
  V: TVisibleLines;
begin
  Build(MakeDoc(20));
  P.GotoPos(60);
  AssertTrue(P.ScrollPixels(7));
  AssertEquals(60, P.TopPos);
  AssertEquals(7, P.TopOffset);
  AssertTrue(P.PrevPage);
  AssertEquals(0, P.TopOffset);
  AssertEquals('the page that ends with the half-hidden line', 48, P.TopPos);
  V := P.VisibleLines;
  AssertEquals('that line is the last one in full view', 60, V[2].Span.Start);
  AssertTrue('in full', V[2].Y + Metrics.LineHeight <= Metrics.ViewHeight);
  AssertTrue('the next is cut', V[3].Y + Metrics.LineHeight > Metrics.ViewHeight);
  AssertTrue(P.NextPage);
  AssertEquals('back to the line from before the scroll', 60, P.TopPos);
  AssertEquals(0, P.TopOffset);
end;

{ Paragraph starts: text at 0; blank at 6 (two U+3000), 9 (two tabs, which the text turns into
  spaces) and 12 (tab, U+3000, space); text at 16, 22, ... }
procedure TPagerTest.NextParagraphSkipsBlankLines;
var
  V: TVisibleLines;
begin
  Build(Cjk(5) + #10#$3000#$3000#10#9#9#10#9#$3000' '#10 + MakeDoc(10));
  V := P.VisibleLines;
  AssertEquals('the layout gives the blank paragraphs no line', 16, V[1].Span.Start);
  AssertTrue(P.NextParagraph);
  AssertEquals('the blank paragraphs are skipped', 16, P.TopPos);
  AssertTrue(P.NextParagraph);
  AssertEquals(22, P.TopPos);
end;

{ 260 one-line paragraphs: the four whose lines lead up to the scroll end (256..259) share the
  layout cache's slots with the four at the top of the book (0..3), so finding the end again on
  every step down would lay both groups out again each time. The end is found once; a new
  configuration (here a taller view) finds it again. }
procedure TPagerTest.ScrollEndIsKeptUntilConfigure;
var
  I: Integer;
  V: TVisibleLines;
begin
  Build(MakeDoc(260));
  AssertTrue(P.ScrollPixels(1));   // finds the end, which pushes 1..3 out
  AssertTrue(P.ScrollPixels(1));   // lays 1..3 out again
  FCalls := 0;
  for I := 1 to 7 do   // to offset 9; from 10 on the walk to the page's end reaches paragraph 4
    AssertTrue(P.ScrollPixels(1));
  AssertEquals('nothing laid out again on the way down', 0, FCalls);
  Metrics.ViewHeight := 160;
  P.Configure(Params, Metrics, @WidthOf);
  while P.ScrollPixels(1000) do ;
  V := P.VisibleLines;
  AssertEquals('the last line is the last one shown', 259 * 6, V[High(V)].Span.Start);
  AssertEquals('its bottom is on the new bottom edge', 160, V[High(V)].Y + Metrics.LineHeight);
end;

initialization
  RegisterTest(TPagerTest);
end.
