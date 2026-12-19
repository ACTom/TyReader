unit tyreader.view;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, LCLType, LMessages, fgl, BGRABitmap,
  tyControls.Types, tyControls.Base, tyControls.Painter,
  tyreader.textdoc, tyreader.layout, tyreader.pager, tyreader.settings;

type
  { The reading surface: paints the visible lines of a book in the theme's colours, or the
    reading scheme's (and its picture), with the reader's own font, and turns keys and the
    wheel into pager moves. Geometry (size, PPI, settings) is checked lazily at the start of
    every public method and every paint. }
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
    FLayoutGeneration: Integer;
    // the picture of a 'custom' scheme (TrackPicture, LoadPicture, BackLayer)
    FPicPath: string;              // the file the fields below are about; '' = no picture
    FPicAge: LongInt;              // its file time when the settings named it; -1 = missing
    FPicture: TBGRABitmap;         // read, at most MaxPictureSide a side; nil = not read yet
    FPicFailed: Boolean;           // FPicPath could not be read; not tried again for it
    FBackLayer: TBGRABitmap;       // the scheme colour with the picture on it, frame-sized
    FBackKey: string;              // the mode, size and colour FBackLayer was made for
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
    { The colours of the reading scheme; False under 'theme' (the theme's own colours). }
    function ActiveScheme(out ABack, AText: TTyColor): Boolean;
    procedure TextColors(const AStyle: TTyStyleSet; out AText, AMarked: TTyColor);
    procedure TrackPicture(const ASettings: TReaderSettings);
    function LoadPicture: Boolean;
    function BackLayer(AWidth, AHeight, AScale: Integer; ABack: TTyColor): TBGRABitmap;
    procedure PaintBackground(APainter: TTyPainter; const AFrame: TRect; const AStyle: TTyStyleSet);
    procedure PaintHighlight(APainter: TTyPainter; const ALines: TVisibleLines;
      const AText: UnicodeString);
    procedure PaintLine(APainter: TTyPainter; const ALine: TVisibleLine;
      const AText: UnicodeString; AColor: TTyColor);
    procedure PaintLines(APainter: TTyPainter; AColor, AMarked: TTyColor);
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
    { Marks ALength UTF-16 units from APos with the theme's text-selection colours (its
      background behind them, its text colour, if it has one, for them); ALength <= 0 clears
      the mark. SetDoc clears it too. }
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
    { Counts the times the pager was laid out: a new book, size or PPI, or a change of a
      setting the layout depends on. A change of colours or picture only repaints. }
    property LayoutGeneration: Integer read FLayoutGeneration;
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
  Math, LazUTF8, LazFileUtils, BGRABitmapTypes, BGRAResample,
  tyControls.Controller, tyControls.StyleModel, tyControls.Css.AddOns,
  tyreader.platform, tyreader.strings;

const
  DefaultPPI = 96;
  CjkFirst = $4E00;
  CjkLast = $9FFF;
  CjkSample = $4E2D;   // the reference CJK glyph
  MaxPictureSide = 4096;   // a bigger picture is made smaller once, when it is read
  ReaderViewCss =
    'TyReaderView { border-width: 0; border-radius: 0; } ' +
    'TyReaderView:focus { border-color: transparent; outline: 0px transparent; }';

function ScaledPx(AValue, APPI: Integer): Integer; inline;
begin
  Result := MulDiv(AValue, APPI, DefaultPPI);
end;

{ '#RRGGBB' as an opaque $AARRGGBB; False for anything else. }
function HexColor(const AValue: string; out AColor: TTyColor): Boolean;
var
  V, Code: Integer;
begin
  AColor := 0;
  Result := (Length(AValue) = 7) and (AValue[1] = '#');
  if not Result then
    Exit;
  Val('$' + Copy(AValue, 2, 6), V, Code);
  Result := Code = 0;
  if Result then
    AColor := TTyColor($FF000000 or Cardinal(V));
end;

function ColorToPixel(AColor: TTyColor): TBGRAPixel;
begin
  Result := BGRA((AColor shr 16) and $FF, (AColor shr 8) and $FF, AColor and $FF, AColor shr 24);
end;

{ Whether the two settings lay a book out alike: the font, its size and every spacing and
  margin (the font name is compared by the caller, after the default is put in). }
function SameLayout(const A, B: TReaderSettings): Boolean;
begin
  Result := (A.FontSize = B.FontSize) and (A.LineSpacingPct = B.LineSpacingPct)
    and (A.ParaSpacing = B.ParaSpacing) and (A.IndentChars = B.IndentChars)
    and (A.LetterSpacing = B.LetterSpacing)
    and (A.MarginLeft = B.MarginLeft) and (A.MarginRight = B.MarginRight)
    and (A.MarginTop = B.MarginTop) and (A.MarginBottom = B.MarginBottom);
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
  FPicAge := -1;
  ApplySettings(DefaultSettings);
end;

destructor TTyReaderView.Destroy;
begin
  FreeAndNil(FPager);
  FreeAndNil(FMeasureBmp);
  FreeAndNil(FWideWidths);
  FreeAndNil(FPicture);
  FreeAndNil(FBackLayer);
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
  Inc(FLayoutGeneration);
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

{ Lays the book out again only when a setting the layout depends on changed; colours and the
  picture only repaint, so the page stays where it is, to the pixel. }
procedure TTyReaderView.ApplySettings(const ASettings: TReaderSettings);
var
  NewFont: string;
  Relayout: Boolean;
begin
  NewFont := ASettings.FontName;
  if NewFont = '' then
    NewFont := PlatformReadingFont;
  Relayout := (NewFont <> FFontName) or not SameLayout(FSettings, ASettings);
  TrackPicture(ASettings);
  FSettings := ASettings;
  FFontName := NewFont;
  if Relayout then
  begin
    FConfigured := False;
    CheckGeometry;
  end;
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

function TTyReaderView.ActiveScheme(out ABack, AText: TTyColor): Boolean;
var
  BackRGB, InkRGB: Cardinal;
begin
  if FSettings.ReadingScheme = 'custom' then
    Exit(HexColor(FSettings.SchemeBackColor, ABack) and HexColor(FSettings.SchemeTextColor, AText));
  Result := tyreader.settings.SchemeColors(FSettings.ReadingScheme, BackRGB, InkRGB);
  ABack := TTyColor(BackRGB);
  AText := TTyColor(InkRGB);
end;

{ The one place the text colours are decided. AText, for the body and the end marker: the
  scheme's text colour, the theme's under 'theme'. AMarked, for highlighted text: the colour
  the theme gives TyTextSelection, AText when it gives none. }
procedure TTyReaderView.TextColors(const AStyle: TTyStyleSet; out AText, AMarked: TTyColor);
var
  Back: TTyColor;
  Sel: TTyStyleSet;
begin
  if not ActiveScheme(Back, AText) then
    AText := AStyle.TextColor;
  AMarked := AText;
  if FHighlightLength > 0 then
  begin
    Sel := ActiveController.Model.ResolveStyle('TyTextSelection', '', []);
    if tpTextColor in Sel.Present then
      AMarked := Sel.TextColor;
  end;
end;

{ Called with the settings about to apply. While they name the same picture file, unchanged
  since, the picture read stays, and so does the knowledge that it cannot be read: a broken
  file is tried once per change of the settings or of the file, never once a frame. }
procedure TTyReaderView.TrackPicture(const ASettings: TReaderSettings);
var
  Path: string;
  Age: LongInt;
begin
  Path := '';
  if ASettings.ReadingScheme = 'custom' then
    Path := ASettings.BackgroundImage;
  Age := -1;
  if Path <> '' then
    Age := FileAgeUTF8(Path);
  if (Path = FPicPath) and (Age = FPicAge) then
    Exit;
  FreeAndNil(FPicture);
  FreeAndNil(FBackLayer);
  FBackKey := '';
  FPicFailed := False;
  FPicPath := Path;
  FPicAge := Age;
end;

{ A picture over MaxPictureSide on a side made no bigger than that: every K x K pixels averaged
  into one, K the smallest whole number that is enough (a few dozen ms for a 6000 x 4000 photo,
  where a filtered resample takes seconds). Up to K - 1 columns and rows at the right and the
  bottom are left out. }
function CappedPicture(ABmp: TBGRABitmap): TBGRABitmap;
var
  K, W, H: Integer;
  Part: TBGRABitmap;
begin
  K := (Max(ABmp.Width, ABmp.Height) + MaxPictureSide - 1) div MaxPictureSide;
  W := ABmp.Width - ABmp.Width mod K;
  H := ABmp.Height - ABmp.Height mod K;
  if (W = 0) or (H = 0) then   // a sliver narrower than K pixels
    Exit(ABmp.Resample(Max(1, ABmp.Width div K), Max(1, ABmp.Height div K),
      rmSimpleStretch) as TBGRABitmap);
  if (W = ABmp.Width) and (H = ABmp.Height) then
    Exit(DownSample(ABmp, K, K) as TBGRABitmap);
  Part := ABmp.GetPart(Rect(0, 0, W, H)) as TBGRABitmap;
  try
    Result := DownSample(Part, K, K) as TBGRABitmap;
  finally
    Part.Free;
  end;
end;

{ Reads FPicPath unless it is read or known not to read; a picture over MaxPictureSide on a side
  is made smaller now, once. A file that is missing, unreadable or not a picture is no error:
  False, and the page has the scheme's colour alone. }
function TTyReaderView.LoadPicture: Boolean;
var
  Bmp, Small: TBGRABitmap;
begin
  Result := FPicture <> nil;
  if Result or FPicFailed or (FPicPath = '') then
    Exit;
  FPicFailed := True;   // until it has been read
  Bmp := nil;
  try
    try
      Bmp := TBGRABitmap.Create(FPicPath, True);
      if (Bmp.Width > 0) and (Bmp.Height > 0) then
      begin
        if (Bmp.Width > MaxPictureSide) or (Bmp.Height > MaxPictureSide) then
        begin
          Small := CappedPicture(Bmp);
          Bmp.Free;
          Bmp := Small;
        end;
        FPicture := Bmp;
        Bmp := nil;
        FPicFailed := False;
        Result := True;
      end;
    except
      on Exception do ;   // the colour alone
    end;
  finally
    Bmp.Free;
  end;
end;

{ The scheme colour ABack with the picture on it, AWidth x AHeight raster px at AScale raster px
  per layout px: stretched over it, or at its own size centred or tiled from the top left. Made
  when the picture, mode, size or colour is new, then only copied; nil without a picture. }
function TTyReaderView.BackLayer(AWidth, AHeight, AScale: Integer; ABack: TTyColor): TBGRABitmap;
var
  Key: string;
  Layer, Pic, Strip: TBGRABitmap;
  W, H, X, Y: Integer;
begin
  Result := nil;
  if (AWidth <= 0) or (AHeight <= 0) or not LoadPicture then
    Exit;
  Key := Format('%s %d %d %d %x', [FSettings.BackgroundMode, AWidth, AHeight, AScale,
    Cardinal(ABack)]);
  if (FBackLayer <> nil) and (FBackKey = Key) then
    Exit(FBackLayer);
  FreeAndNil(FBackLayer);
  FBackKey := '';
  Layer := nil;
  Pic := nil;
  Strip := nil;
  try
    try
      Layer := TBGRABitmap.Create(AWidth, AHeight, ColorToPixel(ABack));
      if FSettings.BackgroundMode = 'stretch' then
      begin
        Pic := FPicture.Resample(AWidth, AHeight, rmFineResample) as TBGRABitmap;
        Layer.PutImage(0, 0, Pic, dmDrawWithTransparency);
      end
      else
      begin
        // one picture pixel to one layout pixel
        W := FPicture.Width * AScale;
        H := FPicture.Height * AScale;
        if AScale = 1 then
          Pic := FPicture
        else
          Pic := FPicture.Resample(W, H, rmSimpleStretch) as TBGRABitmap;
        if FSettings.BackgroundMode = 'tile' then
        begin
          // a row of tiles, then the row down the page
          Strip := TBGRABitmap.Create(AWidth, H);
          X := 0;
          while X < AWidth do
          begin
            Strip.PutImage(X, 0, Pic, dmSet);
            Inc(X, W);
          end;
          Y := 0;
          while Y < AHeight do
          begin
            Layer.PutImage(0, Y, Strip, dmDrawWithTransparency);
            Inc(Y, H);
          end;
        end
        else
          Layer.PutImage((AWidth - W) div 2, (AHeight - H) div 2, Pic, dmDrawWithTransparency);
      end;
      FBackLayer := Layer;
      FBackKey := Key;
      Layer := nil;
      Result := FBackLayer;
    except
      on Exception do
        FPicFailed := True;   // out of memory: the colour alone, until the settings change
    end;
  finally
    if Pic <> FPicture then
      Pic.Free;
    Strip.Free;
    Layer.Free;
  end;
end;

{ Everything under the text, in this one routine: the theme's frame; over all of it a scheme's
  colour; for 'custom', its picture on that colour. }
procedure TTyReaderView.PaintBackground(APainter: TTyPainter; const AFrame: TRect;
  const AStyle: TTyStyleSet);
var
  Back, Ink: TTyColor;
  Fill: TTyFill;
  R: TRect;
  Layer: TBGRABitmap;
begin
  DrawFrame(APainter, AFrame, AStyle);
  if not ActiveScheme(Back, Ink) then
    Exit;
  R := APainter.Dev(AFrame);
  Layer := nil;
  if FPicPath <> '' then
    Layer := BackLayer(R.Right - R.Left, R.Bottom - R.Top, APainter.DeviceScale, Back);
  if Layer <> nil then
    APainter.Bitmap.PutImage(R.Left, R.Top, Layer, dmSet)
  else
  begin
    Fill := Default(TTyFill);
    Fill.Kind := tfkSolid;
    Fill.Color := Back;
    APainter.FillBackground(AFrame, Fill, 0);
  end;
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

{ One visible line in AColor: in one run, or with letter spacing a glyph at a time, each at the
  cell the layout gave it. }
procedure TTyReaderView.PaintLine(APainter: TTyPainter; const ALine: TVisibleLine;
  const AText: UnicodeString; AColor: TTyColor);
var
  P, N, X, LineTop, Right, LineEnd: Integer;
  Cp: Cardinal;
begin
  LineTop := FTextArea.Top + ALine.Y;
  X := FTextArea.Left + ALine.Span.Indent;
  Right := FCfgWidth;   // a line may overhang its measured width by a pixel or two
  if FLetterSpacing = 0 then
  begin
    APainter.DrawText(Rect(X, LineTop, Right, LineTop + FLineHeight),
      UTF8Encode(Copy(AText, ALine.Span.Start + 1, ALine.Span.Len)), FFontName,
      FSettings.FontSize, 400, AColor, taLeftJustify, tlTop, False);
    Exit;
  end;
  P := ALine.Span.Start;
  LineEnd := ALine.Span.Start + ALine.Span.Len;
  while P < LineEnd do
  begin
    Cp := CodePointAt(AText, P, LineEnd, N);   // the glyphs the layout measured
    APainter.DrawText(Rect(X, LineTop, Right, LineTop + FLineHeight),
      UTF8Encode(Copy(AText, P + 1, N)), FFontName, FSettings.FontSize, 400, AColor,
      taLeftJustify, tlTop, False);
    Inc(X, CharWidth(Cp) + FLetterSpacing);
    Inc(P, N);
  end;
end;

{ The visible lines in AColor, the highlighted characters in AMarked. }
procedure TTyReaderView.PaintLines(APainter: TTyPainter; AColor, AMarked: TTyColor);
var
  Lines: TVisibleLines;
  I, X1, X2: Integer;
  DocText: UnicodeString;
  OldClip, TextClip: TRect;
  Marked: Boolean;

  // ALine drawn whole in AInk, but only its pixels between ALeft and ARight show
  procedure PaintPart(const ALine: TVisibleLine; ALeft, ARight: Integer; AInk: TTyColor);
  begin
    if ALeft >= ARight then
      Exit;
    APainter.Bitmap.ClipRect := APainter.Dev(Rect(ALeft, FTextArea.Top, ARight, FTextArea.Bottom));
    PaintLine(APainter, ALine, DocText, AInk);
  end;

begin
  Lines := FPager.VisibleLines;
  DocText := FDoc.Text;
  OldClip := APainter.Bitmap.ClipRect;
  // keep the top and bottom margins clean when the first or last line is cut by a pixel scroll
  TextClip := APainter.Dev(Rect(0, FTextArea.Top, FCfgWidth, FTextArea.Bottom));
  APainter.Bitmap.ClipRect := TextClip;
  Marked := (FHighlightLength > 0) and (AMarked <> AColor);
  try
    // behind all the text, so no fill covers a glyph that reaches into the next line's box
    PaintHighlight(APainter, Lines, DocText);
    for I := 0 to High(Lines) do
      if Marked and CellsExtent(Lines[I], DocText, FHighlightPos,
        FHighlightPos + FHighlightLength, X1, X2) then
      begin
        // the same glyphs at the same places, the colour changing at the highlight's edges
        PaintPart(Lines[I], 0, X1, AColor);
        PaintPart(Lines[I], X1, X2, AMarked);
        PaintPart(Lines[I], X2, FCfgWidth, AColor);
        APainter.Bitmap.ClipRect := TextClip;
      end
      else
        PaintLine(APainter, Lines[I], DocText, AColor);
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
  Ink, MarkedInk: TTyColor;
begin
  if APPI <= 0 then
    APPI := DefaultPPI;
  FrameRect := Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  HasLines := EnsureGeometry(FrameRect.Right, FrameRect.Bottom, APPI);
  P := TTyPainter.Create;
  try
    P.BeginPaint(ACanvas, ARect, APPI);
    S := CurrentStyle;
    PaintBackground(P, FrameRect, S);
    if HasLines then
    begin
      TextColors(S, Ink, MarkedInk);
      PaintLines(P, Ink, MarkedInk);
    end;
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
