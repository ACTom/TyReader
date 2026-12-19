unit tyreader.view;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, LCLType, LMessages, fgl, BGRABitmap,
  tyControls.Types, tyControls.Base, tyControls.Painter,
  tyreader.textdoc, tyreader.layout, tyreader.pager, tyreader.settings;

type
  { The reading surface: paints the visible lines of a book in the theme's colours with the
    reader's own font, and turns keys and the wheel into pager moves. Geometry (size, PPI,
    settings) is checked lazily at the start of every public method and every paint. }
  TTyReaderView = class(TTyCustomControl)
  private type
    TPagerMove = (pmGotoPos, pmGotoStart, pmGotoEnd, pmNextLine, pmPrevLine, pmNextPage,
      pmPrevPage, pmNextParagraph, pmScrollPixels);
    TWideWidths = specialize TFPGMap<Cardinal, Integer>;
  private
    FDoc: TTextDoc;
    FPager: TReaderPager;
    FSettings: TReaderSettings;
    FFontName: string;
    FOnPositionChanged: TNotifyEvent;
    // character widths, valid for FMeasureFont / FMeasureSize / FMeasurePPI
    FMeasureBmp: TBGRABitmap;
    FMeasureFont: string;
    FMeasureSize, FMeasurePPI: Integer;
    FWidths: array of Integer;     // BMP code points; -1 = not measured yet
    FWideWidths: TWideWidths;      // code points above U+FFFF
    FCjkWidth: Integer;            // U+4E00..U+9FFF, -1 = not measured yet
    // what the pager was last configured for
    FConfigured: Boolean;
    FCfgWidth, FCfgHeight, FCfgPPI: Integer;
    FTextArea: TRect;
    FLineHeight, FParaGap, FLetterSpacing: Integer;
    FWheelRest: Integer;
    FHighlightPos, FHighlightLength: Integer;   // length 0 = no highlight
    function GetHasDoc: Boolean;
    function GetPosition: Integer;
    function GetProgress: Double;
    function GetTextLength: Integer;
    function CurrentPPI: Integer;
    procedure PrepareMeasure(APPI: Integer);
    function MeasureUTF8(const AText: string): TSize;
    function CharWidth(ACodePoint: Cardinal): Integer;
    function EnsureGeometry(AWidth, AHeight, APPI: Integer): Boolean;
    function CheckGeometry: Boolean;
    procedure RequestRepaint;
    { Runs a pager move; when the page moved, repaints, fires OnPositionChanged and is True. }
    function Move(AMove: TPagerMove; AArg: Integer = 1): Boolean;
    { The x extent, in client px, of the characters of ALine that overlap [AFrom, ATo), from
      the widths the layout used. False when none does. }
    function CellsExtent(const ALine: TVisibleLine; const AText: UnicodeString;
      AFrom, ATo: Integer; out ALeft, ARight: Integer): Boolean;
    procedure PaintHighlight(APainter: TTyPainter; const ALines: TVisibleLines;
      const AText: UnicodeString);
    procedure PaintLines(APainter: TTyPainter; AColor: TTyColor);
    procedure PaintEndMarker(APainter: TTyPainter; const ALast: TVisibleLine; AColor: TTyColor);
    procedure CMWantSpecialKey(var Message: TLMKey); message CM_WANTSPECIALKEY;
  protected
    function GetStyleTypeKey: string; override;
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetDoc(ADoc: TTextDoc; AStartPos: Integer);   // nil clears; does not own ADoc
    procedure ApplySettings(const ASettings: TReaderSettings);
    procedure GotoPos(APos: Integer);
    procedure GotoProgress(AFraction: Double);              // 0..1
    procedure NextLine;
    procedure PrevLine;
    procedure NextPage;
    procedure PrevPage;
    procedure NextParagraph;
    procedure GotoStart;
    procedure GotoEnd;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    { Marks ALength UTF-16 units from APos with the theme's text-selection colour; ALength <= 0
      clears the mark. SetDoc clears it too. }
    procedure SetHighlight(APos, ALength: Integer);
    { The cell of the character at APos in client px: left and right from the layout widths,
      top and bottom its line's box. An empty rect when that character is not on a visible
      line. }
    function CharRect(APos: Integer): TRect;
    { Scrolls by ADelta device px, positive towards the end (at most ten page heights a call);
      down, it stops where the last line's bottom is on the text area's bottom edge. True, with
      OnPositionChanged, when the page moved. }
    function ScrollPixels(ADelta: Integer): Boolean;
    { The last line of the book is in full view, counting a pixel offset. True without a book
      or with a book that has no lines: there is nothing further to show. }
    function AtEnd: Boolean;
    { The text of the lines in full view: the lines of one paragraph joined without a break
      (with the spaces the layout drops at a break), paragraphs separated by one LF; '' without
      a book. }
    function PageText: UnicodeString;
    property HasDoc: Boolean read GetHasDoc;
    property HighlightPos: Integer read FHighlightPos;
    property HighlightLength: Integer read FHighlightLength;
    property Position: Integer read GetPosition;
    property Progress: Double read GetProgress;
    property TextLength: Integer read GetTextLength;
    property OnPositionChanged: TNotifyEvent read FOnPositionChanged write FOnPositionChanged;
  published
    property Version;
    property Enabled;
    property Visible;
    property Font;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnMouseMove;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseWheel;
    property OnMouseWheelUp;
    property OnMouseWheelDown;
    property OnContextPopup;
    property OnResize;
    property OnChangeBounds;
    property AutoSize;
    property BorderWidth;
    property ChildSizing;
    property DragMode;
    property DragKind;
    property DragCursor;
    property OnDragOver;
    property OnDragDrop;
    property OnStartDrag;
    property OnEndDrag;
    property OnMouseWheelHorz;
    property OnMouseWheelLeft;
    property OnMouseWheelRight;
    property OnShowHint;
    property PopupMenu;
    property Constraints;
    property BorderSpacing;
    property ParentShowHint;
    property Action;
    property OnPaint;
    property OnKeyDown;
    property OnKeyUp;
    property OnKeyPress;
    property OnUTF8KeyPress;
    property OnEnter;
    property OnExit;
    property OnEditingDone;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property Align;
    property Anchors;
  end;

implementation

uses
  Math, LazUTF8,
  tyControls.Controller, tyControls.StyleModel, tyControls.Css.AddOns,
  tyreader.platform, tyreader.strings;

const
  DefaultPPI = 96;
  CjkFirst = $4E00;
  CjkLast = $9FFF;
  CjkSample = $4E2D;   // the reference CJK glyph
  ReaderViewCss =
    'TyReaderView { border-width: 0; border-radius: 0; } ' +
    'TyReaderView:focus { border-color: transparent; outline: 0px transparent; }';

function ScaledPx(AValue, APPI: Integer): Integer; inline;
begin
  Result := MulDiv(AValue, APPI, DefaultPPI);
end;

{ The code point at 0-based offset P, read as the layout reads it: a surrogate pair whose two
  halves are both before AEnd is one character. ALen receives its length in UTF-16 units. }
function CodePointAt(const AText: UnicodeString; P, AEnd: Integer; out ALen: Integer): Cardinal;
var
  Hi, Lo: Cardinal;
begin
  Hi := Ord(AText[P + 1]);
  ALen := 1;
  Result := Hi;
  if (Hi >= $D800) and (Hi <= $DBFF) and (P + 1 < AEnd) then
  begin
    Lo := Ord(AText[P + 2]);
    if (Lo >= $DC00) and (Lo <= $DFFF) then
    begin
      Result := $10000 + ((Hi - $D800) shl 10) + (Lo - $DC00);
      ALen := 2;
    end;
  end;
end;

{ TTyReaderView }

constructor TTyReaderView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  FWideWidths := TWideWidths.Create;
  FWideWidths.Sorted := True;
  FMeasurePPI := -1;
  ApplySettings(DefaultSettings);
end;

destructor TTyReaderView.Destroy;
begin
  FreeAndNil(FPager);
  FreeAndNil(FMeasureBmp);
  FreeAndNil(FWideWidths);
  inherited Destroy;
end;

function TTyReaderView.GetStyleTypeKey: string;
begin
  Result := 'TyReaderView';
end;

function TTyReaderView.GetHasDoc: Boolean;
begin
  Result := FPager <> nil;
end;

function TTyReaderView.GetPosition: Integer;
begin
  if CheckGeometry then
    Result := FPager.AnchorPos
  else
    Result := 0;
end;

function TTyReaderView.GetProgress: Double;
begin
  if CheckGeometry then
    Result := FPager.Progress
  else
    Result := 0;
end;

function TTyReaderView.GetTextLength: Integer;
begin
  if FDoc <> nil then
    Result := FDoc.Length
  else
    Result := 0;
end;

function TTyReaderView.CurrentPPI: Integer;
begin
  Result := Font.PixelsPerInch;
  if Result <= 0 then
    Result := DefaultPPI;
end;

procedure TTyReaderView.PrepareMeasure(APPI: Integer);
var
  I: Integer;
begin
  if (FMeasureBmp <> nil) and (FMeasureFont = FFontName)
    and (FMeasureSize = FSettings.FontSize) and (FMeasurePPI = APPI) then
    Exit;
  if FMeasureBmp = nil then
    FMeasureBmp := TBGRABitmap.Create(1, 1);
  TyConfigureTextFont(FMeasureBmp, FFontName, FSettings.FontSize, 400, APPI);
  FMeasureFont := FFontName;
  FMeasureSize := FSettings.FontSize;
  FMeasurePPI := APPI;
  if Length(FWidths) = 0 then
    SetLength(FWidths, $10000);
  for I := 0 to High(FWidths) do
    FWidths[I] := -1;
  FWideWidths.Clear;
  FCjkWidth := -1;
end;

function TTyReaderView.MeasureUTF8(const AText: string): TSize;
begin
  Result := FMeasureBmp.TextSize(AText);
end;

function TTyReaderView.CharWidth(ACodePoint: Cardinal): Integer;
var
  I: Integer;
begin
  if (ACodePoint >= CjkFirst) and (ACodePoint <= CjkLast) then
  begin
    if FCjkWidth < 0 then
      FCjkWidth := MeasureUTF8(UnicodeToUTF8(CjkSample)).cx;
    Exit(FCjkWidth);
  end;
  if ACodePoint <= $FFFF then
  begin
    Result := FWidths[ACodePoint];
    if Result < 0 then
    begin
      Result := MeasureUTF8(UnicodeToUTF8(ACodePoint)).cx;
      FWidths[ACodePoint] := Result;
    end;
    Exit;
  end;
  I := FWideWidths.IndexOf(ACodePoint);
  if I >= 0 then
    Exit(FWideWidths.Data[I]);
  Result := MeasureUTF8(UnicodeToUTF8(ACodePoint)).cx;
  FWideWidths.Add(ACodePoint, Result);
end;

{ Configures the pager for a AWidth x AHeight control at APPI unless it already is.
  False when there is no document. }
function TTyReaderView.EnsureGeometry(AWidth, AHeight, APPI: Integer): Boolean;
var
  Params: TLayoutParams;
  Metrics: TPagerMetrics;
begin
  Result := FPager <> nil;
  if not Result then
    Exit;
  if FConfigured and (FCfgWidth = AWidth) and (FCfgHeight = AHeight) and (FCfgPPI = APPI) then
    Exit;
  PrepareMeasure(APPI);
  FTextArea := Rect(ScaledPx(FSettings.MarginLeft, APPI), ScaledPx(FSettings.MarginTop, APPI),
    AWidth - ScaledPx(FSettings.MarginRight, APPI), AHeight - ScaledPx(FSettings.MarginBottom, APPI));
  FLineHeight := Max(1, Round(MeasureUTF8(UnicodeToUTF8(CjkSample)).cy
    * FSettings.LineSpacingPct / 100));
  FParaGap := ScaledPx(FSettings.ParaSpacing, APPI);
  FLetterSpacing := ScaledPx(FSettings.LetterSpacing, APPI);
  Params.Width := Max(0, FTextArea.Right - FTextArea.Left);
  Params.IndentChars := FSettings.IndentChars;
  Params.LetterSpacing := FLetterSpacing;
  Metrics.ViewHeight := Max(0, FTextArea.Bottom - FTextArea.Top);
  Metrics.LineHeight := FLineHeight;
  Metrics.ParaGap := FParaGap;
  FPager.Configure(Params, Metrics, @CharWidth);
  FConfigured := True;
  FCfgWidth := AWidth;
  FCfgHeight := AHeight;
  FCfgPPI := APPI;
end;

function TTyReaderView.CheckGeometry: Boolean;
begin
  Result := EnsureGeometry(ClientWidth, ClientHeight, CurrentPPI);   // the size Paint renders
end;

procedure TTyReaderView.RequestRepaint;
begin
  if HandleAllocated then
    Invalidate;
end;

function TTyReaderView.Move(AMove: TPagerMove; AArg: Integer): Boolean;
var
  OldPos, OldOffset, OldAnchor: Integer;
begin
  Result := False;
  if not CheckGeometry then
    Exit;
  OldPos := FPager.TopPos;
  OldOffset := FPager.TopOffset;
  OldAnchor := FPager.AnchorPos;
  case AMove of
    pmGotoPos: FPager.GotoPos(AArg);
    pmGotoStart: FPager.GotoStart;
    pmGotoEnd: FPager.GotoEnd;
    pmNextLine: FPager.NextLine(AArg);
    pmPrevLine: FPager.PrevLine(AArg);
    pmNextPage: FPager.NextPage;
    pmPrevPage: FPager.PrevPage;
    pmNextParagraph: FPager.NextParagraph;
    pmScrollPixels: FPager.ScrollPixels(AArg);
  end;
  if (FPager.TopPos = OldPos) and (FPager.TopOffset = OldOffset)
    and (FPager.AnchorPos = OldAnchor) then
    Exit;
  Result := True;
  RequestRepaint;
  if Assigned(FOnPositionChanged) then
    FOnPositionChanged(Self);
end;

procedure TTyReaderView.SetDoc(ADoc: TTextDoc; AStartPos: Integer);
begin
  FreeAndNil(FPager);
  FDoc := ADoc;
  FConfigured := False;
  FWheelRest := 0;
  FHighlightPos := 0;
  FHighlightLength := 0;
  if FDoc <> nil then
  begin
    FPager := TReaderPager.Create(FDoc);
    CheckGeometry;
    FPager.GotoPos(AStartPos);
  end;
  RequestRepaint;
  if Assigned(FOnPositionChanged) then
    FOnPositionChanged(Self);
end;

procedure TTyReaderView.ApplySettings(const ASettings: TReaderSettings);
begin
  FSettings := ASettings;
  FFontName := FSettings.FontName;
  if FFontName = '' then
    FFontName := PlatformReadingFont;
  FConfigured := False;
  CheckGeometry;
  RequestRepaint;
end;

procedure TTyReaderView.GotoPos(APos: Integer);
begin
  Move(pmGotoPos, APos);
end;

procedure TTyReaderView.GotoProgress(AFraction: Double);
begin
  if not CheckGeometry then
    Exit;
  if AFraction >= 1 then
    GotoEnd
  else
    GotoPos(Round(Max(0, AFraction) * FDoc.Length));
end;

procedure TTyReaderView.NextLine;
begin
  Move(pmNextLine);
end;

procedure TTyReaderView.PrevLine;
begin
  Move(pmPrevLine);
end;

procedure TTyReaderView.NextPage;
begin
  Move(pmNextPage);
end;

procedure TTyReaderView.PrevPage;
begin
  Move(pmPrevPage);
end;

procedure TTyReaderView.NextParagraph;
begin
  Move(pmNextParagraph);
end;

procedure TTyReaderView.GotoStart;
begin
  Move(pmGotoStart);
end;

procedure TTyReaderView.GotoEnd;
begin
  Move(pmGotoEnd);
end;

procedure TTyReaderView.PaintEndMarker(APainter: TTyPainter; const ALast: TVisibleLine;
  AColor: TTyColor);
var
  Y: Integer;
  Faint: TTyColor;
begin
  Y := ALast.Y + FLineHeight + FParaGap;
  if Y + FLineHeight > FTextArea.Bottom - FTextArea.Top then
    Exit;
  Faint := (AColor and $00FFFFFF) or (((AColor shr 24) div 2) shl 24);
  APainter.DrawText(Rect(FTextArea.Left, FTextArea.Top + Y, FTextArea.Right,
    FTextArea.Top + Y + FLineHeight), rsEndOfBook, FFontName, FSettings.FontSize, 400,
    Faint, taCenter, tlTop, False);
end;

function TTyReaderView.CellsExtent(const ALine: TVisibleLine; const AText: UnicodeString;
  AFrom, ATo: Integer; out ALeft, ARight: Integer): Boolean;
var
  P, N, X, W, LineEnd: Integer;
begin
  Result := False;
  ALeft := 0;
  ARight := 0;
  LineEnd := ALine.Span.Start + ALine.Span.Len;
  if (ALine.Span.Start >= ATo) or (LineEnd <= AFrom) then
    Exit;
  P := ALine.Span.Start;
  X := FTextArea.Left + ALine.Span.Indent;
  while (P < LineEnd) and (P < ATo) do
  begin
    W := CharWidth(CodePointAt(AText, P, LineEnd, N)) + FLetterSpacing;
    if P + N > AFrom then
    begin
      if not Result then
        ALeft := X;
      Result := True;
      ARight := X + W;
    end;
    Inc(X, W);
    Inc(P, N);
  end;
end;

{ Fills the highlighted part of every visible line, the line's full height, in the background
  colour of the theme's TyTextSelection (as TTyEdit fills selected text). }
procedure TTyReaderView.PaintHighlight(APainter: TTyPainter; const ALines: TVisibleLines;
  const AText: UnicodeString);
var
  Fill: TTyFill;
  I, X1, X2, LineTop, HighlightEnd: Integer;
begin
  if FHighlightLength <= 0 then
    Exit;
  HighlightEnd := FHighlightPos + FHighlightLength;
  Fill := Default(TTyFill);
  Fill.Kind := tfkSolid;
  Fill.Color := ActiveController.Model.ResolveStyle('TyTextSelection', '', []).Background.Color;
  for I := 0 to High(ALines) do
    if CellsExtent(ALines[I], AText, FHighlightPos, HighlightEnd, X1, X2) then
    begin
      LineTop := FTextArea.Top + ALines[I].Y;
      APainter.FillBackground(Rect(X1, LineTop, X2, LineTop + FLineHeight), Fill, 0);
    end;
end;

procedure TTyReaderView.PaintLines(APainter: TTyPainter; AColor: TTyColor);
var
  Lines: TVisibleLines;
  I, P, N, X, LineTop, Right, LineEnd: Integer;
  Cp: Cardinal;
  DocText: UnicodeString;
  Glyph: string;
  OldClip: TRect;
begin
  Lines := FPager.VisibleLines;
  DocText := FDoc.Text;
  Right := FCfgWidth;   // a line may overhang its measured width by a pixel or two
  OldClip := APainter.Bitmap.ClipRect;
  // keep the top and bottom margins clean when the first or last line is cut by a pixel scroll
  APainter.Bitmap.ClipRect := APainter.Dev(Rect(0, FTextArea.Top, FCfgWidth, FTextArea.Bottom));
  try
    // behind all the text, so no fill covers a glyph that reaches into the next line's box
    PaintHighlight(APainter, Lines, DocText);
    for I := 0 to High(Lines) do
    begin
      LineTop := FTextArea.Top + Lines[I].Y;
      X := FTextArea.Left + Lines[I].Span.Indent;
      if FLetterSpacing = 0 then
        APainter.DrawText(Rect(X, LineTop, Right, LineTop + FLineHeight),
          UTF8Encode(Copy(DocText, Lines[I].Span.Start + 1, Lines[I].Span.Len)), FFontName,
          FSettings.FontSize, 400, AColor, taLeftJustify, tlTop, False)
      else
      begin
        P := Lines[I].Span.Start;
        LineEnd := Lines[I].Span.Start + Lines[I].Span.Len;
        while P < LineEnd do
        begin
          Cp := CodePointAt(DocText, P, LineEnd, N);   // the glyphs the layout measured
          Glyph := UTF8Encode(Copy(DocText, P + 1, N));
          APainter.DrawText(Rect(X, LineTop, Right, LineTop + FLineHeight), Glyph, FFontName,
            FSettings.FontSize, 400, AColor, taLeftJustify, tlTop, False);
          Inc(X, CharWidth(Cp) + FLetterSpacing);
          Inc(P, N);
        end;
      end;
    end;
    if (Length(Lines) > 0) and (FPager.TopOffset = 0) and FPager.AtEnd then
      PaintEndMarker(APainter, Lines[High(Lines)], AColor);
  finally
    APainter.Bitmap.ClipRect := OldClip;
  end;
end;

procedure TTyReaderView.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
var
  P: TTyPainter;
  S: TTyStyleSet;
  FrameRect: TRect;
  HasLines: Boolean;
begin
  if APPI <= 0 then
    APPI := DefaultPPI;
  FrameRect := Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  HasLines := EnsureGeometry(FrameRect.Right, FrameRect.Bottom, APPI);
  P := TTyPainter.Create;
  try
    P.BeginPaint(ACanvas, ARect, APPI);
    S := CurrentStyle;
    DrawFrame(P, FrameRect, S);
    if HasLines then
      PaintLines(P, S.TextColor);
    P.EndPaint;
  finally
    P.Free;
  end;
end;

procedure TTyReaderView.SetHighlight(APos, ALength: Integer);
begin
  if ALength <= 0 then
  begin
    APos := 0;
    ALength := 0;
  end;
  if (APos = FHighlightPos) and (ALength = FHighlightLength) then
    Exit;
  FHighlightPos := APos;
  FHighlightLength := ALength;
  RequestRepaint;
end;

function TTyReaderView.CharRect(APos: Integer): TRect;
var
  Lines: TVisibleLines;
  I, X1, X2, LineTop: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if not CheckGeometry then
    Exit;
  Lines := FPager.VisibleLines;
  for I := 0 to High(Lines) do
    if CellsExtent(Lines[I], FDoc.Text, APos, APos + 1, X1, X2) then
    begin
      LineTop := FTextArea.Top + Lines[I].Y;
      Exit(Rect(X1, LineTop, X2, LineTop + FLineHeight));
    end;
end;

function TTyReaderView.ScrollPixels(ADelta: Integer): Boolean;
begin
  Result := Move(pmScrollPixels, ADelta);
end;

function TTyReaderView.AtEnd: Boolean;
begin
  if CheckGeometry then
    Result := FPager.AtEnd
  else
    Result := True;
end;

function TTyReaderView.PageText: UnicodeString;
var
  Lines: TVisibleLines;
  DocText: UnicodeString;
  I, AreaHeight, Para, RunPara, RunStart, RunEnd: Integer;
  Taken: Boolean;

  // the paragraph's lines in full view, from the first one's start to the last one's end
  procedure TakeRun;
  begin
    if RunPara < 0 then
      Exit;
    if Taken then
      Result := Result + #10;
    Result := Result + Copy(DocText, RunStart + 1, RunEnd - RunStart);
    Taken := True;
  end;

begin
  Result := '';
  if not CheckGeometry then
    Exit;
  Lines := FPager.VisibleLines;
  DocText := FDoc.Text;
  AreaHeight := Max(0, FTextArea.Bottom - FTextArea.Top);
  RunPara := -1;
  RunStart := 0;
  RunEnd := 0;
  Taken := False;
  for I := 0 to High(Lines) do
  begin
    if (Lines[I].Y < 0) or (Lines[I].Y + FLineHeight > AreaHeight) then
      Continue;   // cut at the top or the bottom
    Para := FDoc.ParaAt(Lines[I].Span.Start);
    if Para <> RunPara then
    begin
      TakeRun;
      RunPara := Para;
      RunStart := Lines[I].Span.Start;
    end;
    RunEnd := Lines[I].Span.Start + Lines[I].Span.Len;
  end;
  TakeRun;
end;

procedure TTyReaderView.Paint;
begin
  RenderTo(Canvas, ClientRect, CurrentPPI);
end;

procedure TTyReaderView.CMWantSpecialKey(var Message: TLMKey);
begin
  case Message.CharCode of
    VK_UP, VK_DOWN, VK_LEFT, VK_RIGHT, VK_PRIOR, VK_NEXT, VK_HOME, VK_END, VK_SPACE:
      Message.Result := 1;
  else
    inherited;
  end;
end;

procedure TTyReaderView.KeyDown(var Key: Word; Shift: TShiftState);
var
  Handled: Boolean;
begin
  inherited KeyDown(Key, Shift);
  if Key = 0 then
    Exit;
  Handled := True;
  case Key of
    VK_UP:
      PrevLine;
    VK_DOWN:
      if ssCtrl in Shift then NextParagraph else NextLine;
    VK_PRIOR, VK_LEFT:
      PrevPage;
    VK_NEXT, VK_RIGHT, VK_SPACE:
      NextPage;
    VK_HOME:
      if ssCtrl in Shift then GotoStart else Handled := False;
    VK_END:
      if ssCtrl in Shift then GotoEnd else Handled := False;
  else
    Handled := False;
  end;
  if Handled then
    Key := 0;
end;

procedure TTyReaderView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if HandleAllocated and CanSetFocus and not Focused then
    SetFocus;
end;

function TTyReaderView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
var
  Notches: Integer;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then
    Exit;
  Result := True;
  if not CheckGeometry then
    Exit;
  // WheelDelta > 0 is up; a high-resolution wheel's small deltas add up to a notch of 120
  Inc(FWheelRest, WheelDelta);
  Notches := FWheelRest div 120;
  Dec(FWheelRest, Notches * 120);
  if Notches = 0 then
    Exit;
  if Notches > 0 then
    Move(pmPrevLine, Notches * FSettings.WheelLines)
  else
    Move(pmNextLine, -Notches * FSettings.WheelLines);
end;

initialization
  TyRegisterTypeKeyParent('TyReaderView', 'TyMemo');
  TyRegisterAddOnCss('tyreader', ReaderViewCss);

finalization
  TyUnregisterAddOnCss('tyreader');
  TyUnregisterTypeKeyParent('TyReaderView');

end.
