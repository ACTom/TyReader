unit tyreader.pager;

{$mode objfpc}{$H+}

interface

uses
  fgl, tyreader.textdoc, tyreader.layout;

type
  TPagerMetrics = record
    ViewHeight: Integer;   // px of the text area
    LineHeight: Integer;   // px per line, line spacing included
    ParaGap: Integer;      // extra px after the last line of a paragraph
  end;

  TVisibleLine = record
    Span: TLineSpan;
    Y: Integer;            // px from the top of the text area
  end;
  TVisibleLines = array of TVisibleLine;
  PVisibleLines = ^TVisibleLines;

  { Keeps the line at the top of the view and moves it by lines, pages,
    paragraphs and pixels. Lays out only the paragraphs it walks over and
    caches them by paragraph index. }
  TReaderPager = class
  private type
    TLineRef = record
      Para: Integer;
      Index: Integer;
    end;
    TCacheEntry = record
      Para: Integer;
      Spans: TLineSpans;
    end;
    TPageLinks = specialize TFPGMap<Integer, Integer>;
  private const
    CacheSize = 256;           // paragraphs; slot = paragraph index mod CacheSize
    MaxPageLinks = 4096;
  private
    FDoc: TTextDoc;
    FParams: TLayoutParams;
    FMetrics: TPagerMetrics;
    FWidthOf: TCharWidthFunc;
    FCache: array[0..CacheSize - 1] of TCacheEntry;
    FNextLinks: TPageLinks;    // page top -> next page top
    FPrevLinks: TPageLinks;    // page top -> previous page top
    FHasTop: Boolean;
    FTop: TLineRef;
    FTopPos: Integer;
    FTopOffset: Integer;
    FAnchorPos: Integer;
    // where scrolling down stops (FindScrollEnd), once found; the layout alone decides it
    FEndKnown: Boolean;
    FEndRef: TLineRef;
    FEndOffset: Integer;
    function Spans(APara: Integer): TLineSpans;
    function LineCount(APara: Integer): Integer;
    function StartOf(const R: TLineRef): Integer;
    function HeightOf(const R: TLineRef): Integer;
    function Fits(AY: Integer): Boolean;
    function LastFullTop: Integer;
    function NextRef(var R: TLineRef): Boolean;
    function PrevRef(var R: TLineRef): Boolean;
    function LineAt(APos: Integer; out R: TLineRef): Boolean;
    function WalkDown(var R: TLineRef; var AY: Integer; ALastTop: Integer;
      ALines: PVisibleLines = nil): Boolean;
    procedure FindScrollEnd(out R: TLineRef; out AOffset: Integer);
    function PageEndingAt(const R: TLineRef): TLineRef;
    function MoveTo(const R: TLineRef; AOffset: Integer): Boolean;
    procedure RememberPages(AFrom, ATo: Integer);
  public
    constructor Create(ADoc: TTextDoc);            // does not own ADoc
    destructor Destroy; override;
    procedure Configure(const AParams: TLayoutParams; const AMetrics: TPagerMetrics;
      AWidthOf: TCharWidthFunc);
    procedure GotoPos(APos: Integer);
    procedure GotoStart;
    procedure GotoEnd;
    function NextLine(ACount: Integer = 1): Boolean;
    function PrevLine(ACount: Integer = 1): Boolean;
    function NextPage: Boolean;
    function PrevPage: Boolean;
    function NextParagraph: Boolean;
    function ScrollPixels(ADelta: Integer): Boolean;
    function VisibleLines: TVisibleLines;
    function AtEnd: Boolean;
    function Progress: Double;
    property TopPos: Integer read FTopPos;
    property TopOffset: Integer read FTopOffset;
    { The reading place: the position last asked for with GotoPos, or the top line's start
      after any other move. A re-layout shows the line containing it and never changes it. }
    property AnchorPos: Integer read FAnchorPos;
  end;

implementation

constructor TReaderPager.Create(ADoc: TTextDoc);
var
  I: Integer;
begin
  inherited Create;
  FDoc := ADoc;
  for I := 0 to CacheSize - 1 do
    FCache[I].Para := -1;
  FNextLinks := TPageLinks.Create;
  FNextLinks.Sorted := True;
  FPrevLinks := TPageLinks.Create;
  FPrevLinks.Sorted := True;
end;

destructor TReaderPager.Destroy;
begin
  FNextLinks.Free;
  FPrevLinks.Free;
  inherited Destroy;
end;

function TReaderPager.Spans(APara: Integer): TLineSpans;
var
  Slot: Integer;
begin
  Slot := APara mod CacheSize;
  if FCache[Slot].Para <> APara then
  begin
    FCache[Slot].Spans := BreakParagraph(FDoc.Text, FDoc.ParaStart(APara),
      FDoc.ParaEnd(APara), FParams, FWidthOf);
    FCache[Slot].Para := APara;
  end;
  Result := FCache[Slot].Spans;
end;

function TReaderPager.LineCount(APara: Integer): Integer;
begin
  Result := Length(Spans(APara));
end;

function TReaderPager.StartOf(const R: TLineRef): Integer;
begin
  Result := Spans(R.Para)[R.Index].Start;
end;

function TReaderPager.HeightOf(const R: TLineRef): Integer;
begin
  Result := FMetrics.LineHeight;
  if R.Index = LineCount(R.Para) - 1 then
    Inc(Result, FMetrics.ParaGap);
end;

function TReaderPager.Fits(AY: Integer): Boolean;
begin
  Result := AY + FMetrics.LineHeight <= FMetrics.ViewHeight;
end;

// The greatest top at which a line still fits in full: Fits(AY) = (AY <= LastFullTop).
function TReaderPager.LastFullTop: Integer;
begin
  Result := FMetrics.ViewHeight - FMetrics.LineHeight;
end;

function TReaderPager.NextRef(var R: TLineRef): Boolean;
var
  Q: Integer;
begin
  if R.Index + 1 < LineCount(R.Para) then
  begin
    Inc(R.Index);
    Exit(True);
  end;
  Q := R.Para + 1;
  while Q < FDoc.ParaCount do
  begin
    if LineCount(Q) > 0 then
    begin
      R.Para := Q;
      R.Index := 0;
      Exit(True);
    end;
    Inc(Q);
  end;
  Result := False;
end;

function TReaderPager.PrevRef(var R: TLineRef): Boolean;
var
  Q, N: Integer;
begin
  if R.Index > 0 then
  begin
    Dec(R.Index);
    Exit(True);
  end;
  Q := R.Para - 1;
  while Q >= 0 do
  begin
    N := LineCount(Q);
    if N > 0 then
    begin
      R.Para := Q;
      R.Index := N - 1;
      Exit(True);
    end;
    Dec(Q);
  end;
  Result := False;
end;

// The line containing APos. Positions in skipped whitespace or on the LF belong to
// the preceding line of the paragraph; a blank paragraph resolves to the first line
// after it, or to the last line of the book. False when the book has no lines.
function TReaderPager.LineAt(APos: Integer; out R: TLineRef): Boolean;
var
  S: TLineSpans;
  I: Integer;
begin
  R.Para := FDoc.ParaAt(APos);
  S := Spans(R.Para);
  if Length(S) = 0 then
  begin
    R.Index := -1;
    if NextRef(R) then
      Exit(True);
    R.Index := 0;
    Exit(PrevRef(R));
  end;
  I := High(S);
  while (I > 0) and (S[I].Start > APos) do
    Dec(I);
  R.Index := I;
  Result := True;
end;

{ Walks down from R, whose top is at AY: passes R (adds it to ALines when given, moves AY to
  the next line's top) and goes on while that next top is at most ALastTop. The first line is
  always passed. True with R on the first line whose top, in AY, is past ALastTop; False with
  R left on the last line of the book once it has been passed. }
function TReaderPager.WalkDown(var R: TLineRef; var AY: Integer; ALastTop: Integer;
  ALines: PVisibleLines): Boolean;
var
  Count: Integer;
begin
  Result := False;
  Count := 0;
  repeat
    if ALines <> nil then
    begin
      if Count = Length(ALines^) then
        SetLength(ALines^, Count * 2 + 16);
      ALines^[Count].Span := Spans(R.Para)[R.Index];
      ALines^[Count].Y := AY;
      Inc(Count);
    end;
    Inc(AY, HeightOf(R));
    if not NextRef(R) then
      Break;
    Result := AY > ALastTop;
  until Result;
  if ALines <> nil then
    SetLength(ALines^, Count);
end;

{ Where scrolling down stops: the top line and pixel offset at which the bottom of the last
  line's box is on the bottom edge of the view; the first line's top when the whole book fits,
  and never past the last line's top. The book must have lines. }
procedure TReaderPager.FindScrollEnd(out R: TLineRef; out AOffset: Integer);
var
  Back: Int64;   // px from the point looked for down to the top of R
begin
  LineAt(FDoc.Length, R);   // the last line
  Back := Int64(FMetrics.ViewHeight) - FMetrics.LineHeight;
  if Back < 0 then
    Back := 0;
  while Back > 0 do
  begin
    if not PrevRef(R) then
    begin
      AOffset := 0;
      Exit;
    end;
    Dec(Back, HeightOf(R));
  end;
  AOffset := Integer(-Back);   // 0 <= -Back < HeightOf(R)
end;

// The earliest top whose page still shows R in full (always at least R itself).
function TReaderPager.PageEndingAt(const R: TLineRef): TLineRef;
var
  Q: TLineRef;
  Y: Integer;
begin
  Result := R;
  Q := R;
  Y := 0;
  while PrevRef(Q) do
  begin
    Inc(Y, HeightOf(Q));
    if not Fits(Y) then
      Break;
    Result := Q;
  end;
end;

function TReaderPager.MoveTo(const R: TLineRef; AOffset: Integer): Boolean;
var
  NewPos: Integer;
begin
  NewPos := StartOf(R);
  Result := (NewPos <> FTopPos) or (AOffset <> FTopOffset);
  FTop := R;
  FTopPos := NewPos;
  FTopOffset := AOffset;
  FAnchorPos := NewPos;
end;

procedure TReaderPager.RememberPages(AFrom, ATo: Integer);
begin
  if FNextLinks.Count >= MaxPageLinks then
  begin
    FNextLinks.Clear;
    FPrevLinks.Clear;
  end;
  FNextLinks.KeyData[AFrom] := ATo;
  FPrevLinks.KeyData[ATo] := AFrom;
end;

procedure TReaderPager.Configure(const AParams: TLayoutParams;
  const AMetrics: TPagerMetrics; AWidthOf: TCharWidthFunc);
var
  I: Integer;
begin
  FParams := AParams;
  FMetrics := AMetrics;
  if FMetrics.LineHeight < 1 then
    FMetrics.LineHeight := 1;
  if FMetrics.ParaGap < 0 then
    FMetrics.ParaGap := 0;
  FWidthOf := AWidthOf;
  for I := 0 to CacheSize - 1 do
  begin
    FCache[I].Para := -1;
    FCache[I].Spans := nil;
  end;
  FNextLinks.Clear;
  FPrevLinks.Clear;
  FEndKnown := False;
  GotoPos(FAnchorPos);   // the anchor, not the old layout's line start
end;

{ Puts the line containing APos at the top and makes APos the anchor. }
procedure TReaderPager.GotoPos(APos: Integer);
var
  R: TLineRef;
begin
  if APos < 0 then
    APos := 0
  else if APos > FDoc.Length then
    APos := FDoc.Length;
  if Assigned(FWidthOf) then
  begin
    FHasTop := LineAt(APos, R);
    if FHasTop then
      MoveTo(R, 0)
    else
    begin
      FTopPos := 0;
      FTopOffset := 0;
    end;
  end;
  FAnchorPos := APos;   // after MoveTo, which anchors on the line start
end;

procedure TReaderPager.GotoStart;
begin
  GotoPos(0);
end;

procedure TReaderPager.GotoEnd;
var
  R: TLineRef;
begin
  if FHasTop and LineAt(FDoc.Length, R) then
    MoveTo(PageEndingAt(R), 0);
end;

function TReaderPager.NextLine(ACount: Integer): Boolean;
var
  R: TLineRef;
  I: Integer;
begin
  Result := False;
  for I := 1 to ACount do
  begin
    if AtEnd then
      Break;
    R := FTop;
    NextRef(R);
    MoveTo(R, 0);
    Result := True;
  end;
end;

function TReaderPager.PrevLine(ACount: Integer): Boolean;
var
  R: TLineRef;
  I: Integer;
begin
  Result := False;
  if not FHasTop then
    Exit;
  for I := 1 to ACount do
  begin
    R := FTop;
    if (FTopOffset = 0) and not PrevRef(R) then
      Break;
    MoveTo(R, 0);
    Result := True;
  end;
end;

function TReaderPager.NextPage: Boolean;
var
  R: TLineRef;
  Y, Idx, From: Integer;
begin
  if AtEnd then
    Exit(False);
  if (FTopOffset = 0) and FNextLinks.Find(FTopPos, Idx) and LineAt(FNextLinks.Data[Idx], R) then
  begin
    RememberPages(FTopPos, StartOf(R));
    Exit(MoveTo(R, 0));
  end;
  // the new top is the first line that does not fit on the current page
  R := FTop;
  Y := -FTopOffset;
  if not WalkDown(R, Y, LastFullTop) then
    R := PageEndingAt(R);   // the rest of the book was on screen
  From := FTopPos;
  if FTopOffset = 0 then
    RememberPages(From, StartOf(R));
  Result := MoveTo(R, 0);
end;

function TReaderPager.PrevPage: Boolean;
var
  R: TLineRef;
  Idx, From: Integer;
begin
  if not FHasTop then
    Exit(False);
  if (FTopOffset = 0) and FPrevLinks.Find(FTopPos, Idx) and LineAt(FPrevLinks.Data[Idx], R) then
  begin
    RememberPages(StartOf(R), FTopPos);
    Exit(MoveTo(R, 0));
  end;
  R := FTop;
  if FTopOffset > 0 then
    R := PageEndingAt(R)      // show the partly hidden top line in full
  else if PrevRef(R) then
    R := PageEndingAt(R)
  else
    Exit(False);
  From := FTopPos;
  // after an offset too: NextPage then comes back to the line that was at the top
  if StartOf(R) <> From then
    RememberPages(StartOf(R), From);
  Result := MoveTo(R, 0);
end;

function TReaderPager.NextParagraph: Boolean;
var
  R: TLineRef;
begin
  if AtEnd then
    Exit(False);
  R.Para := FTop.Para + 1;
  while (R.Para < FDoc.ParaCount) and (LineCount(R.Para) = 0) do   // blank to the layout
    Inc(R.Para);
  if R.Para >= FDoc.ParaCount then
    Exit(False);
  R.Index := 0;
  Result := MoveTo(R, 0);
end;

{ Moves at most ten view heights (a view height counted as at least one line) per call.
  Down, it stops where the last line's bottom is on the view's bottom edge (FindScrollEnd,
  found once per Configure).
  A line-aligned move can leave the top past that point; from there, after scrolling up a
  little, it scrolls back down at most to the next line's top, and no further. }
function TReaderPager.ScrollPixels(ADelta: Integer): Boolean;
var
  R, EndR: TLineRef;
  Limit, Off: Int64;
  EndOff: Integer;
  Past: Boolean;

  function AtEndLine: Boolean;
  begin
    Result := (R.Para = EndR.Para) and (R.Index = EndR.Index);
  end;

begin
  if not FHasTop or (ADelta = 0) then
    Exit(False);
  Limit := FMetrics.ViewHeight;
  if Limit < FMetrics.LineHeight + FMetrics.ParaGap then
    Limit := FMetrics.LineHeight + FMetrics.ParaGap;
  Limit := 10 * Limit;
  Off := ADelta;
  if Off > Limit then
    Off := Limit
  else if Off < -Limit then
    Off := -Limit;
  Inc(Off, FTopOffset);
  R := FTop;
  if ADelta > 0 then
  begin
    Past := AtEnd;   // at or past the end point
    if Past and (FTopOffset = 0) then
      Exit(False);
    if not FEndKnown then
    begin
      FindScrollEnd(FEndRef, FEndOffset);   // once per layout: a smooth scroll asks every frame
      FEndKnown := True;
    end;
    EndR := FEndRef;
    EndOff := FEndOffset;
    if Past then
    begin
      if AtEndLine and (FTopOffset = EndOff) then
        Exit(False);          // resting on the end point
      if Off >= HeightOf(R) then
      begin
        if NextRef(R) then
          Off := 0
        else
          Off := FTopOffset;  // no next line: stay put
      end;
      Exit(MoveTo(R, Integer(Off)));
    end;
    // before the end point, so EndR lies ahead
    while not AtEndLine and (Off >= HeightOf(R)) do
    begin
      Dec(Off, HeightOf(R));
      if not NextRef(R) then
      begin
        Off := 0;
        Break;
      end;
    end;
    if AtEndLine and (Off > EndOff) then
      Off := EndOff;
  end
  else
    while Off < 0 do
    begin
      if not PrevRef(R) then
      begin
        Off := 0;
        Break;
      end;
      Inc(Off, HeightOf(R));
    end;
  Result := MoveTo(R, Integer(Off));
end;

{ With a pixel offset the lines cut at the bottom are included too. }
function TReaderPager.VisibleLines: TVisibleLines;
var
  R: TLineRef;
  Y, LastTop: Integer;
begin
  Result := nil;
  if not FHasTop then
    Exit;
  if FTopOffset > 0 then
    LastTop := FMetrics.ViewHeight - 1
  else
    LastTop := LastFullTop;
  R := FTop;
  Y := -FTopOffset;
  WalkDown(R, Y, LastTop, @Result);
end;

{ The last line is in full view, counting the pixel offset; the top line itself always counts
  (a view shorter than a line). }
function TReaderPager.AtEnd: Boolean;
var
  R: TLineRef;
  Y: Integer;
begin
  if not FHasTop then
    Exit(True);
  R := FTop;
  Y := -FTopOffset;
  Result := not WalkDown(R, Y, LastFullTop);
end;

function TReaderPager.Progress: Double;
begin
  if AtEnd or (FDoc.Length = 0) then
    Result := 1.0
  else
    Result := FTopPos / FDoc.Length;
end;

end.
