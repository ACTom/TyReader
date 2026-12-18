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
    function Spans(APara: Integer): TLineSpans;
    function LineCount(APara: Integer): Integer;
    function StartOf(const R: TLineRef): Integer;
    function HeightOf(const R: TLineRef): Integer;
    function Fits(AY: Integer): Boolean;
    function NextRef(var R: TLineRef): Boolean;
    function PrevRef(var R: TLineRef): Boolean;
    function LineAt(APos: Integer; out R: TLineRef): Boolean;
    function AtEndFrom(R: TLineRef): Boolean;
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

// True when, with R at the top and no pixel offset, the last line of the book fits.
function TReaderPager.AtEndFrom(R: TLineRef): Boolean;
var
  Y: Integer;
begin
  Y := 0;
  repeat
    Inc(Y, HeightOf(R));
    if not NextRef(R) then
      Exit(True);
  until not Fits(Y);
  Result := False;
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
  repeat
    Inc(Y, HeightOf(R));
    if not NextRef(R) then
    begin
      R := PageEndingAt(R);   // the rest of the book was on screen
      Break;
    end;
  until not Fits(Y);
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
  if FTopOffset = 0 then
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
  while (R.Para < FDoc.ParaCount) and FDoc.IsBlankPara(R.Para) do
    Inc(R.Para);
  if R.Para >= FDoc.ParaCount then
    Exit(False);
  R.Index := 0;
  Result := MoveTo(R, 0);
end;

function TReaderPager.ScrollPixels(ADelta: Integer): Boolean;
var
  R: TLineRef;
  Off: Integer;
begin
  if not FHasTop or (ADelta = 0) then
    Exit(False);
  R := FTop;
  Off := FTopOffset + ADelta;
  if ADelta > 0 then
  begin
    if AtEnd then
    begin
      // scrolled up from a last page that lies past the GotoEnd top:
      // allow scrolling back down, at most to the next line
      if FTopOffset = 0 then
        Exit(False);
      if Off >= HeightOf(R) then
      begin
        if NextRef(R) then
          Off := 0
        else
          Off := FTopOffset;  // no next line: stay put
      end;
      Exit(MoveTo(R, Off));
    end;
    while Off >= HeightOf(R) do
    begin
      Dec(Off, HeightOf(R));
      if not NextRef(R) or AtEndFrom(R) then
      begin
        Off := 0;             // stop where the last line is fully visible
        Break;
      end;
    end;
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
  Result := MoveTo(R, Off);
end;

function TReaderPager.VisibleLines: TVisibleLines;
var
  R: TLineRef;
  Y, Count: Integer;
begin
  Result := nil;
  if not FHasTop then
    Exit;
  Count := 0;
  R := FTop;
  Y := -FTopOffset;
  repeat
    if Count = Length(Result) then
      SetLength(Result, Count * 2 + 16);
    Result[Count].Span := Spans(R.Para)[R.Index];
    Result[Count].Y := Y;
    Inc(Count);
    Inc(Y, HeightOf(R));
    if not NextRef(R) then
      Break;
  until ((FTopOffset = 0) and not Fits(Y)) or ((FTopOffset > 0) and (Y >= FMetrics.ViewHeight));
  SetLength(Result, Count);
end;

function TReaderPager.AtEnd: Boolean;
begin
  Result := not FHasTop or AtEndFrom(FTop);
end;

function TReaderPager.Progress: Double;
begin
  if AtEnd or (FDoc.Length = 0) then
    Result := 1.0
  else
    Result := FTopPos / FDoc.Length;
end;

end.
