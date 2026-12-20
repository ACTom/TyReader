unit tyreader.view;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, ExtCtrls, LCLType, LMessages, fgl, BGRABitmap,
  BGRABitmapTypes, tyControls.Types, tyControls.Base, tyControls.Painter,
  tyreader.textdoc, tyreader.layout, tyreader.pager, tyreader.settings;

type
  { Why auto turning waits: a mouse button held on the page, the window minimized, a modal window
  of the page open, the progress track or the scroll bar's thumb dragged. }
  TAutoTurnPause = (apMouse, apMinimized, apDialog, apDrag);
  { The picture a frame drew: none, the quick stretch drawn while the size is still changing,
    or the picture at its final quality. }
  TPictureQuality = (pqNone, pqFast, pqFine);

  { The reading surface: paints the visible lines of a book in the theme's colours, or the
    reading scheme's (and its picture), with the reader's own font, and turns the wheel into
    pager moves; turns the pages itself when asked (auto turning). It has no keys of its own:
    the window turns the keys pressed on it into commands (its OnKeyDown). Geometry (size,
    PPI, settings) is checked lazily at the start of every public method and every paint.

    A frame is laid together from kept layers: the background (everything under the text) and,
    where that is one colour under the text, the lines on the page and the next line or two
    painted on that colour. A frame whose lines are all on the text layer only copies it to
    where the page has moved it; the words are drawn again when the lines, the size, the
    colours, the highlight or the layout change. On a picture the words are drawn on the kept
    background every frame: laying kept words on a picture costs more than drawing them. }
  TTyReaderView = class(TTyCustomControl)
  private type
    TPagerMove = (pmGotoPos, pmGotoStart, pmGotoEnd, pmNextLine, pmPrevLine, pmNextPage,
      pmPrevPage, pmNextParagraph, pmScrollPixels);
    TWideWidths = specialize TFPGMap<Cardinal, Integer>;
    { A picture made to a size and kept: the filtered stretch over a frame, or the picture at
      the device scale for 'center' and 'tile'. }
    TSizedPicture = record
      Key: string;
      Bmp: TBGRABitmap;
      Opaque: Boolean;
    end;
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
    FLayoutParams: TLayoutParams;
    FTextArea: TRect;
    FLineHeight, FParaGap, FLetterSpacing: Integer;
    FWheelRest: Integer;
    FHighlightPos, FHighlightLength: Integer;   // length 0 = no highlight
    FLayoutGeneration: Integer;
    // one paragraph laid out by the view itself (NextLineAfter), for FParaSpansGen
    FParaSpansIndex, FParaSpansGen: Integer;
    FParaSpans: TLineSpans;
    // auto turning
    FAutoTimer: TTimer;
    FAutoTurning: Boolean;
    FAutoPauses: set of TAutoTurnPause;
    FAutoMode: string;             // the mode FAutoRest counts for
    FAutoRest: Int64;              // line, page: ms gathered; scroll: device px x 96000 gathered
    FAutoTick: QWord;              // GetTickCount64 at the timer's last tick
    FAutoMoving: Boolean;          // AutoTurnStep's move is under way
    FLastMoveWasAuto: Boolean;
    FMouseButtons: set of TMouseButton;
    FOnAutoTurnStopped: TNotifyEvent;
    // the picture of a 'custom' scheme (TrackPicture, LoadPicture, PaintPicture)
    FPicPath: string;              // the file the fields below are about; '' = no picture
    FPicAge: LongInt;              // its file time when the settings named it; -1 = missing
    FPicture: TBGRABitmap;         // read, at most MaxPictureSide a side; nil = not read yet
    FPicOpaque: Boolean;           // FPicture has no pixel that shows the colour through
    FPicFailed: Boolean;           // FPicPath could not be read or drawn; not tried again for it
    FSized: array[0..1] of TSizedPicture;   // the latest first; the one before for a size back
    FReduced: TBGRABitmap;         // FPicture averaged FReducedK x FReducedK, for QuickStretch
    FReducedK: Integer;
    FSettleTimer: TTimer;
    FSettleW, FSettleH: Integer;   // the raster size a quick stretch was last drawn at
    FDrawnPictureQuality: TPictureQuality;
    // the layers
    FPaintCache: Boolean;
    FFrame: TBGRABitmap;           // the surface a frame is laid together on
    FFrameOpaque: Boolean;         // the frame being painted has no pixel that is not opaque
    FLiveW, FLiveH, FLiveGen: Integer;   // the raster size and layout of the last live frame
    FBackLayer: TBGRABitmap;       // everything under the text, frame-sized; nil = none kept
    FBackKey: string;              // what FBackLayer was painted for (BackgroundKey)
    FBackQuality: TPictureQuality;
    FBackOpaque: Boolean;
    FBackCurrent: Boolean;         // FBackLayer is the background of the frame being painted
    FGroundTop, FGroundBottom: Integer;   // the raster rows FGroundUniform is about
    FGroundUniform: Boolean;       // FBackLayer is one colour in those rows,
    FGround: TBGRAPixel;           // this one
    FThemeOpaqueKey: string;       // the theme frame FThemeOpaque was found for
    FThemeOpaque: Boolean;         // that frame left no pixel that is not opaque
    FTextKey: string;              // what the text layer was made for (TextLayerKey)
    FTextLines: TVisibleLines;     // the lines on it, Y from its top
    FTextSheet: TBGRABitmap;       // the lines painted on FGround; nil = no text layer
    FTextLayerBuilds: Integer;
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
    function ParaSpans(APara: Integer): TLineSpans;
    function NextLineAfter(const ALine: TVisibleLine; out ANext: TVisibleLine): Boolean;
    procedure UpdateAutoTimer;
    procedure AutoTimerTick(Sender: TObject);
    procedure ForgetReleasedButtons;
    procedure ReachedEnd;
    { The x extent, in client px, of the characters of ALine that overlap [AFrom, ATo), from
      the widths the layout used. False when none does. }
    function CellsExtent(const ALine: TVisibleLine; const AText: UnicodeString;
      AFrom, ATo: Integer; out ALeft, ARight: Integer): Boolean;
    { The colours of the reading scheme; False under 'theme' (the theme's own colours). }
    function ActiveScheme(out ABack, AText: TTyColor): Boolean;
    procedure TextColors(const AStyle: TTyStyleSet; out AText, AMarked: TTyColor);
    function SelectionFill: TTyFill;
    procedure TrackPicture(const ASettings: TReaderSettings);
    function LoadPicture: Boolean;
    function FindSized(const AKey: string; out AOpaque: Boolean): TBGRABitmap;
    procedure KeepSized(const AKey: string; ABmp: TBGRABitmap);
    function FineStretch(AWidth, AHeight: Integer; out AOpaque: Boolean): TBGRABitmap;
    function ScaledPicture(AScale: Integer; out AOpaque: Boolean): TBGRABitmap;
    procedure QuickStretch(ADest: TBGRABitmap; const ARect: TRect);
    procedure DropPictures;
    procedure SettleTimerTick(Sender: TObject);
    function PaintPicture(APainter: TTyPainter; const ARect: TRect; ABack: TTyColor;
      ALive: Boolean): Boolean;
    function ThemeKey(const AStyle: TTyStyleSet): string;
    procedure PaintBackground(APainter: TTyPainter; const AFrame: TRect;
      const AStyle: TTyStyleSet; ALive: Boolean);
    function BackgroundKey(APainter: TTyPainter; const AStyle: TTyStyleSet;
      ALive: Boolean): string;
    procedure PaintBackgroundLayer(APainter: TTyPainter; const AFrame: TRect;
      const AStyle: TTyStyleSet; ALive, AKeep: Boolean);
    function GroundUnderText(APainter: TTyPainter): Boolean;
    procedure DropBackLayer;
    function TextClip: TRect;
    procedure PaintHighlight(APainter: TTyPainter; const ALines: TVisibleLines;
      const AText: UnicodeString; ATop: Integer);
    procedure PaintLine(APainter: TTyPainter; const ALine: TVisibleLine;
      const AText: UnicodeString; AColor: TTyColor; ATop: Integer);
    procedure PaintLineSet(APainter: TTyPainter; const ALines: TVisibleLines; ATop: Integer;
      const AClip: TRect; AColor, AMarked: TTyColor);
    procedure PaintEndMarker(APainter: TTyPainter; const ALines: TVisibleLines; AColor: TTyColor);
    procedure PaintLines(APainter: TTyPainter; AColor, AMarked: TTyColor);
    function TextLayerKey(APainter: TTyPainter; AInk, AMarked: TTyColor): string;
    function TextLayerIndex(const ALines: TVisibleLines): Integer;
    procedure BuildTextLayer(APainter: TTyPainter; const ALines: TVisibleLines;
      AInk, AMarked: TTyColor);
    procedure PaintTextLayer(APainter: TTyPainter; AInk, AMarked: TTyColor);
    procedure DropTextLayer;
    procedure SetPaintCache(AValue: Boolean);
    procedure PaintWhole(ACanvas: TCanvas; const ARect, AFrame: TRect; APPI: Integer;
      AHasLines, ALive: Boolean);
    procedure RenderFrame(ACanvas: TCanvas; const ARect: TRect; APPI: Integer; ALive: Boolean);
    procedure CMWantSpecialKey(var Message: TLMKey); message CM_WANTSPECIALKEY;
  protected
    function GetStyleTypeKey: string; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DoExit; override;
    procedure CaptureChanged; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { nil clears; does not own ADoc. Stops auto turning, without OnAutoTurnStopped. }
    procedure SetDoc(ADoc: TTextDoc; AStartPos: Integer);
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
    { A picture of the page: the layers kept, any picture at its final quality at once. }
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    { What Paint does: RenderTo, except that a stretched picture not yet made for this size is
      drawn the quick way and made 200 ms after the last size change, and that a frame at a size
      or layout the frame before did not have is painted whole, keeping no layer. Public for
      the tests. }
    procedure PaintFrame(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    { The settle timer's work: makes the stretched picture for the size the quick one was last
      drawn at, and repaints. Public for the tests. }
    procedure SettleBackground;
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
    { The position after the last line in full view, where PageText's text ends: a position at
      or past it is not on the page. The end of the text on the last page (AtEnd); Position when
      no line is in full view; 0 without a book. }
    function PageEnd: Integer;
    { Turns the pages by itself, as the settings say: a line every AutoLineSeconds, a page every
      AutoPageSeconds, or a smooth scroll of AutoScrollSpeed logical px a second. Does nothing
      without a book or at the end. }
    procedure StartAutoTurn;
    procedure StopAutoTurn;
    { Auto turning waits while any reason is given and goes on once none is left. A mouse
      button held on the page is the view's own reason; the others are the form's. }
    procedure PauseAutoTurn(AReason: TAutoTurnPause);
    procedure ResumeAutoTurn(AReason: TAutoTurnPause);
    { Moves the page by what auto turning does in AElapsedMs; the timer's work, public for the
      tests. At the end of the book it stops, with OnAutoTurnStopped. }
    procedure AutoTurnStep(AElapsedMs: Integer);
    property HasDoc: Boolean read GetHasDoc;
    property HighlightPos: Integer read FHighlightPos;
    property HighlightLength: Integer read FHighlightLength;
    { Counts the times the pager was laid out: a new book, size or PPI, or a change of a
      setting the layout depends on. A change of colours or picture only repaints. }
    property LayoutGeneration: Integer read FLayoutGeneration;
    property Position: Integer read GetPosition;
    property Progress: Double read GetProgress;
    property TextLength: Integer read GetTextLength;
    { Started and not stopped; paused still counts. }
    property AutoTurning: Boolean read FAutoTurning;
    { The move that fired OnPositionChanged last came from auto turning. }
    property LastMoveWasAuto: Boolean read FLastMoveWasAuto;
    property OnPositionChanged: TNotifyEvent read FOnPositionChanged write FOnPositionChanged;
    { Auto turning stopped because it reached the end of the book. }
    property OnAutoTurnStopped: TNotifyEvent read FOnAutoTurnStopped write FOnAutoTurnStopped;
    { True (the default): frames are laid together from kept layers. False: every frame is
      painted whole and nothing is kept, as before there were layers; for the tests. }
    property PaintCache: Boolean read FPaintCache write SetPaintCache;
    { Counts the times the text layer was made; for the tests. }
    property TextLayerBuilds: Integer read FTextLayerBuilds;
    { The picture the last frame drew; for the tests. }
    property DrawnPictureQuality: TPictureQuality read FDrawnPictureQuality;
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
  Math, LazUTF8, LazFileUtils, LCLIntf, BGRAResample,
  tyControls.Controller, tyControls.StyleModel, tyControls.Css.AddOns, tyControls.PlatformWS,
  tyreader.platform, tyreader.strings;

const
  DefaultPPI = 96;
  CjkFirst = $4E00;
  CjkLast = $9FFF;
  CjkSample = $4E2D;   // the reference CJK glyph
  MaxPictureSide = 4096;   // a bigger picture is made smaller once, when it is read
  SettleMs = 200;          // a stretched picture is filtered this long after the last resize
  ScrollTickMs = 30;       // the auto-turn timer in 'scroll' mode
  StepTickMs = 100;        // in 'line' and 'page' mode
  MaxTickGapMs = 1000;     // a longer gap between ticks (a stalled interface) counts as this
  MaxBlankParas = 64;      // NextLineAfter looks this far past blank paragraphs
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

{ No pixel of ABmp lets what is under it show through. }
function AllOpaque(ABmp: TBGRABitmap): Boolean;
var
  X, Y: Integer;
  P: PBGRAPixel;
  Acc: Byte;
begin
  for Y := 0 to ABmp.Height - 1 do
  begin
    P := ABmp.ScanLine[Y];
    Acc := $FF;
    for X := 0 to ABmp.Width - 1 do
    begin
      Acc := Acc and P^.alpha;
      Inc(P);
    end;
    if Acc <> $FF then
      Exit(False);
  end;
  Result := True;
end;

{ Every pixel of ABmp in the rows ATop..ABottom - 1 is the same opaque colour, AColor. }
function RowsOfOneColour(ABmp: TBGRABitmap; ATop, ABottom: Integer; out AColor: TBGRAPixel): Boolean;
var
  X, Y: Integer;
  P: PLongWord;
  First: LongWord;
begin
  AColor := BGRAPixelTransparent;
  ATop := Max(ATop, 0);
  ABottom := Min(ABottom, ABmp.Height);
  if (ATop >= ABottom) or (ABmp.Width = 0) then
    Exit(False);
  First := PLongWord(ABmp.ScanLine[ATop])^;
  for Y := ATop to ABottom - 1 do
  begin
    P := PLongWord(ABmp.ScanLine[Y]);
    for X := 0 to ABmp.Width - 1 do
    begin
      if P^ <> First then
        Exit(False);
      Inc(P);
    end;
  end;
  AColor := PBGRAPixel(ABmp.ScanLine[ATop])^;
  Result := AColor.alpha = 255;
end;

function StatesKey(const AStates: TTyStateSet): string;
var
  S: TTyState;
begin
  Result := '';
  for S in AStates do
    Result := Result + IntToStr(Ord(S)) + ',';
end;

function CanvasScale(AScale: Integer): TTyCanvasScale;
begin
  Result.Scale := AScale;
  Result.DeviceUnits := False;
end;

{ The ms between two steps of auto turning by pages or by lines; at least 1. }
function AutoIntervalMs(const ASettings: TReaderSettings): Int64;
begin
  if ASettings.AutoTurnMode = 'page' then
    Result := Int64(ASettings.AutoPageSeconds) * 1000
  else
    Result := Int64(ASettings.AutoLineSeconds) * 1000;
  Result := Max(Result, 1);
end;

{ The key that tells whether AButton is down now. }
function ButtonKey(AButton: TMouseButton): Integer;
begin
  case AButton of
    mbRight: Result := VK_RBUTTON;
    mbMiddle: Result := VK_MBUTTON;
    mbExtra1: Result := VK_XBUTTON1;
    mbExtra2: Result := VK_XBUTTON2;
  else
    Result := VK_LBUTTON;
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
  FParaSpansIndex := -1;
  FPaintCache := True;
  FAutoTimer := TTimer.Create(nil);
  FAutoTimer.Enabled := False;
  FAutoTimer.OnTimer := @AutoTimerTick;
  FSettleTimer := TTimer.Create(nil);
  FSettleTimer.Enabled := False;
  FSettleTimer.Interval := SettleMs;
  FSettleTimer.OnTimer := @SettleTimerTick;
  ApplySettings(DefaultSettings);
end;

destructor TTyReaderView.Destroy;
begin
  FreeAndNil(FAutoTimer);   // first: no tick reaches a view half gone
  FreeAndNil(FSettleTimer);
  FreeAndNil(FPager);
  FreeAndNil(FMeasureBmp);
  FreeAndNil(FWideWidths);
  DropPictures;
  FreeAndNil(FPicture);
  DropTextLayer;
  FreeAndNil(FFrame);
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
  FLayoutParams.Width := Max(0, FTextArea.Right - FTextArea.Left);
  FLayoutParams.IndentChars := FSettings.IndentChars;
  FLayoutParams.LetterSpacing := FLetterSpacing;
  Metrics.ViewHeight := Max(0, FTextArea.Bottom - FTextArea.Top);
  Metrics.LineHeight := FLineHeight;
  Metrics.ParaGap := FParaGap;
  FPager.Configure(FLayoutParams, Metrics, @CharWidth);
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
  FLastMoveWasAuto := FAutoMoving;
  RequestRepaint;
  if Assigned(FOnPositionChanged) then
    FOnPositionChanged(Self);
end;

{ The lines of paragraph APara as the pager lays them out, kept while the layout stands. }
function TTyReaderView.ParaSpans(APara: Integer): TLineSpans;
begin
  if (APara <> FParaSpansIndex) or (FParaSpansGen <> FLayoutGeneration) then
  begin
    FParaSpans := BreakParagraph(FDoc.Text, FDoc.ParaStart(APara), FDoc.ParaEnd(APara),
      FLayoutParams, @CharWidth);
    FParaSpansIndex := APara;
    FParaSpansGen := FLayoutGeneration;
  end;
  Result := FParaSpans;
end;

{ The line after ALine, with its Y counted as the pager counts it (the paragraph gap after a
  paragraph's last line, nothing for a blank paragraph); False after the last line of the book,
  or past MaxBlankParas blank paragraphs. }
function TTyReaderView.NextLineAfter(const ALine: TVisibleLine; out ANext: TVisibleLine): Boolean;
var
  Spans: TLineSpans;
  Para, Lo, Hi, Mid, Blank: Integer;
begin
  Result := False;
  ANext := ALine;
  Para := FDoc.ParaAt(ALine.Span.Start);
  Spans := ParaSpans(Para);
  // the line itself: the spans start in order
  Lo := 0;
  Hi := High(Spans);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if Spans[Mid].Start <= ALine.Span.Start then
      Lo := Mid
    else
      Hi := Mid - 1;
  end;
  if (Hi < 0) or (Spans[Lo].Start <> ALine.Span.Start) then
    Exit;
  if Lo < High(Spans) then
  begin
    ANext.Span := Spans[Lo + 1];
    ANext.Y := ALine.Y + FLineHeight;
    Exit(True);
  end;
  ANext.Y := ALine.Y + FLineHeight + Max(0, FParaGap);
  Blank := 0;
  repeat
    Inc(Para);
    if (Para >= FDoc.ParaCount) or (Blank > MaxBlankParas) then
      Exit;
    Spans := ParaSpans(Para);
    Inc(Blank);
  until Length(Spans) > 0;
  ANext.Span := Spans[0];
  Result := True;
end;

procedure TTyReaderView.SetDoc(ADoc: TTextDoc; AStartPos: Integer);
begin
  StopAutoTurn;
  FreeAndNil(FPager);
  FDoc := ADoc;
  FConfigured := False;
  FWheelRest := 0;
  FHighlightPos := 0;
  FHighlightLength := 0;
  FParaSpansIndex := -1;
  FParaSpans := nil;
  FLastMoveWasAuto := False;
  DropTextLayer;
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
  picture only repaint, so the page stays where it is, to the pixel. Auto turning goes on at
  the new speed at once. }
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
  if FAutoMode <> FSettings.AutoTurnMode then
  begin
    FAutoMode := FSettings.AutoTurnMode;
    FAutoRest := 0;   // ms and px do not carry over
  end
  else if FAutoMode <> 'scroll' then
    // a shorter interval turns once for what has gathered, never several pages at a time
    FAutoRest := Min(FAutoRest, AutoIntervalMs(FSettings) - 1);
  UpdateAutoTimer;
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

{ --- auto turning --- }

{ The timer runs while auto turning is on and nothing pauses it, at the pace of the mode; the
  time it was off for is not counted. }
procedure TTyReaderView.UpdateAutoTimer;
var
  Interval: Integer;
  Run: Boolean;
begin
  if FAutoTimer = nil then
    Exit;
  if FSettings.AutoTurnMode = 'scroll' then
    Interval := ScrollTickMs
  else
    Interval := StepTickMs;
  if FAutoTimer.Interval <> Cardinal(Interval) then
    FAutoTimer.Interval := Interval;
  Run := FAutoTurning and (FAutoPauses = []);
  if Run and not FAutoTimer.Enabled then
    FAutoTick := GetTickCount64;
  FAutoTimer.Enabled := Run;
end;

procedure TTyReaderView.AutoTimerTick(Sender: TObject);
var
  Now, Elapsed: QWord;
begin
  Now := GetTickCount64;
  Elapsed := Now - FAutoTick;
  FAutoTick := Now;
  AutoTurnStep(Integer(Min(Elapsed, QWord(MaxTickGapMs))));
end;

{ Forgets the buttons seen pressed on the page that are not down now (their release went to
  another window), and with the last of them the mouse's pause. }
procedure TTyReaderView.ForgetReleasedButtons;
var
  B: TMouseButton;
begin
  for B := Low(TMouseButton) to High(TMouseButton) do
    if (B in FMouseButtons) and (GetKeyState(ButtonKey(B)) >= 0) then
      Exclude(FMouseButtons, B);
  if FMouseButtons = [] then
    ResumeAutoTurn(apMouse);
end;

{ A pause for a button whose release never reached the page does not keep a new start waiting. }
procedure TTyReaderView.StartAutoTurn;
begin
  ForgetReleasedButtons;
  if FAutoTurning or not CheckGeometry or FPager.AtEnd then
    Exit;
  FAutoTurning := True;
  FAutoMode := FSettings.AutoTurnMode;
  FAutoRest := 0;
  UpdateAutoTimer;
end;

procedure TTyReaderView.StopAutoTurn;
begin
  FAutoTurning := False;
  FAutoRest := 0;
  UpdateAutoTimer;
end;

procedure TTyReaderView.PauseAutoTurn(AReason: TAutoTurnPause);
begin
  Include(FAutoPauses, AReason);
  UpdateAutoTimer;
end;

procedure TTyReaderView.ResumeAutoTurn(AReason: TAutoTurnPause);
begin
  Exclude(FAutoPauses, AReason);
  UpdateAutoTimer;
end;

procedure TTyReaderView.ReachedEnd;
begin
  StopAutoTurn;
  if Assigned(FOnAutoTurnStopped) then
    FOnAutoTurnStopped(Self);
end;

{ A line or a page each time its interval has gathered; in 'scroll' mode the device pixels the
  speed gives, the fraction of a pixel kept for the next step. A move that cannot be made at the
  end of the book stops it. }
procedure TTyReaderView.AutoTurnStep(AElapsedMs: Integer);
const
  RestPerPx = DefaultPPI * 1000;   // logical px a second x PPI x ms, per device px
var
  Interval: Int64;
  Px: Int64;
  Moved: Boolean;
begin
  if not FAutoTurning or (FAutoPauses <> []) or (AElapsedMs <= 0) then
    Exit;
  if not CheckGeometry then
  begin
    StopAutoTurn;
    Exit;
  end;
  FAutoMoving := True;
  try
    if FSettings.AutoTurnMode = 'scroll' then
    begin
      Inc(FAutoRest, Int64(AElapsedMs) * FSettings.AutoScrollSpeed * FCfgPPI);
      Px := FAutoRest div RestPerPx;
      if Px <= 0 then
        Exit;
      Dec(FAutoRest, Px * RestPerPx);
      Moved := Move(pmScrollPixels, Integer(Min(Px, MaxInt)));
      // a handler may have stopped it, or opened another book
      if FAutoTurning and not Moved and FPager.AtEnd then
        ReachedEnd;
      Exit;
    end;
    Interval := AutoIntervalMs(FSettings);
    Inc(FAutoRest, AElapsedMs);
    while FAutoTurning and (FAutoRest >= Interval) do
    begin
      Dec(FAutoRest, Interval);
      if FSettings.AutoTurnMode = 'page' then
        Moved := Move(pmNextPage)
      else
        Moved := Move(pmNextLine);
      if not FAutoTurning then
        Break;
      if not Moved then
      begin
        if FPager.AtEnd then
          ReachedEnd;
        Break;
      end;
    end;
  finally
    FAutoMoving := False;
  end;
end;

{ --- colours --- }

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

{ The fill behind highlighted text: the background of the theme's TyTextSelection, as TTyEdit
  fills selected text. }
function TTyReaderView.SelectionFill: TTyFill;
begin
  Result := Default(TTyFill);
  Result.Kind := tfkSolid;
  Result.Color := ActiveController.Model.ResolveStyle('TyTextSelection', '', []).Background.Color;
end;

{ --- the picture --- }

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
  DropPictures;
  FreeAndNil(FPicture);
  FPicFailed := False;
  FPicPath := Path;
  FPicAge := Age;
end;

{ ABmp made K times smaller: every K x K pixels averaged into one (a few dozen ms for a
  6000 x 4000 photo, where a filtered resample takes seconds). Up to K - 1 columns and rows at
  the right and the bottom are left out. }
function ReducedPicture(ABmp: TBGRABitmap; K: Integer): TBGRABitmap;
var
  W, H: Integer;
  Part: TBGRABitmap;
begin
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

{ A picture over MaxPictureSide on a side made no bigger than that, by the smallest whole
  factor that is enough. }
function CappedPicture(ABmp: TBGRABitmap): TBGRABitmap;
begin
  Result := ReducedPicture(ABmp,
    (Max(ABmp.Width, ABmp.Height) + MaxPictureSide - 1) div MaxPictureSide);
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
        FPicOpaque := AllOpaque(FPicture);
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

{ The kept picture made for AKey, nil when there is none; one found second becomes the first. }
function TTyReaderView.FindSized(const AKey: string; out AOpaque: Boolean): TBGRABitmap;
var
  T: TSizedPicture;
begin
  Result := nil;
  AOpaque := False;
  if (FSized[1].Bmp <> nil) and (FSized[1].Key = AKey) then
  begin
    T := FSized[0];
    FSized[0] := FSized[1];
    FSized[1] := T;
  end;
  if (FSized[0].Bmp <> nil) and (FSized[0].Key = AKey) then
  begin
    Result := FSized[0].Bmp;
    AOpaque := FSized[0].Opaque;
  end;
end;

{ Keeps ABmp (owned from now on) first; the second goes. }
procedure TTyReaderView.KeepSized(const AKey: string; ABmp: TBGRABitmap);
begin
  FSized[1].Bmp.Free;
  FSized[1] := FSized[0];
  FSized[0].Key := AKey;
  FSized[0].Bmp := ABmp;
  FSized[0].Opaque := AllOpaque(ABmp);
end;

function StretchKey(AWidth, AHeight: Integer): string;
begin
  Result := Format('stretch %d %d', [AWidth, AHeight]);
end;

{ The picture filtered to AWidth x AHeight raster px (rmFineResample: 0.3 to 0.5 s for a
  frame-sized one), made once and kept. }
function TTyReaderView.FineStretch(AWidth, AHeight: Integer; out AOpaque: Boolean): TBGRABitmap;
begin
  Result := FindSized(StretchKey(AWidth, AHeight), AOpaque);
  if Result <> nil then
    Exit;
  Result := FPicture.Resample(AWidth, AHeight, rmFineResample) as TBGRABitmap;
  KeepSized(StretchKey(AWidth, AHeight), Result);
  AOpaque := FSized[0].Opaque;
end;

{ The picture at the device scale, one picture pixel to one layout pixel: FPicture itself at 1,
  else made once and kept. }
function TTyReaderView.ScaledPicture(AScale: Integer; out AOpaque: Boolean): TBGRABitmap;
var
  Key: string;
begin
  AOpaque := FPicOpaque;
  if AScale <= 1 then
    Exit(FPicture);
  Key := Format('scaled %d', [AScale]);
  Result := FindSized(Key, AOpaque);
  if Result <> nil then
    Exit;
  Result := FPicture.Resample(FPicture.Width * AScale, FPicture.Height * AScale,
    rmSimpleStretch) as TBGRABitmap;
  KeepSized(Key, Result);
  AOpaque := FSized[0].Opaque;
end;

{ FPicture over ARect of ADest the quick way, replacing what is there: the nearest picture pixel
  for every pixel, from a copy averaged K x K when the picture is at least twice the size (made
  once per K). A few ms for a frame, where BGRABitmap's own stretch, which averages, takes 70. }
procedure TTyReaderView.QuickStretch(ADest: TBGRABitmap; const ARect: TRect);
var
  Src: TBGRABitmap;
  K, W, H, X, Y, SY: Integer;
  XMap: array of Integer;
  S, D: PBGRAPixel;
begin
  W := ARect.Right - ARect.Left;
  H := ARect.Bottom - ARect.Top;
  if (W <= 0) or (H <= 0) then
    Exit;
  K := Min(FPicture.Width div W, FPicture.Height div H);
  Src := FPicture;
  if K >= 2 then
  begin
    if (FReduced = nil) or (FReducedK <> K) then
    begin
      FreeAndNil(FReduced);
      FReduced := ReducedPicture(FPicture, K);
      FReducedK := K;
    end;
    Src := FReduced;
  end;
  XMap := nil;
  SetLength(XMap, W);
  for X := 0 to W - 1 do
    XMap[X] := Min(Src.Width - 1, Int64(2 * X + 1) * Src.Width div (2 * W));
  for Y := 0 to H - 1 do
  begin
    SY := Min(Src.Height - 1, Int64(2 * Y + 1) * Src.Height div (2 * H));
    S := Src.ScanLine[SY];
    D := PBGRAPixel(ADest.ScanLine[ARect.Top + Y]) + ARect.Left;
    for X := 0 to W - 1 do
    begin
      D^ := S[XMap[X]];
      Inc(D);
    end;
  end;
  ADest.InvalidateBitmap;   // written through ScanLine
end;

{ Every picture made from FPicture, and the background made with one. }
procedure TTyReaderView.DropPictures;
var
  I: Integer;
begin
  for I := 0 to High(FSized) do
  begin
    FreeAndNil(FSized[I].Bmp);
    FSized[I].Key := '';
  end;
  FreeAndNil(FReduced);
  FReducedK := 0;
  FSettleW := 0;
  FSettleH := 0;
  if FSettleTimer <> nil then
    FSettleTimer.Enabled := False;
  DropBackLayer;
end;

procedure TTyReaderView.SettleTimerTick(Sender: TObject);
begin
  SettleBackground;
end;

procedure TTyReaderView.SettleBackground;
var
  Opaque: Boolean;
begin
  if FSettleTimer <> nil then
    FSettleTimer.Enabled := False;
  if (FSettleW <= 0) or (FSettleH <= 0) or (FSettings.BackgroundMode <> 'stretch')
    or FPicFailed or not LoadPicture then
    Exit;
  try
    FineStretch(FSettleW, FSettleH, Opaque);
  except
    on Exception do
      FPicFailed := True;   // out of memory: the colour alone, until the settings change
  end;
  FSettleW := 0;
  FSettleH := 0;
  RequestRepaint;
end;

{ The scheme colour ABack with the picture on it over ARect (raster px) of the frame APainter
  paints: stretched over it, or at its own size centred or tiled from the top left. A stretch
  not made for this size yet is made now, unless ALive: then it is drawn the quick way and made
  SettleMs after the last size change. False without a picture, or when it cannot be drawn
  (out of memory: the colour alone, until the settings change). }
function TTyReaderView.PaintPicture(APainter: TTyPainter; const ARect: TRect; ABack: TTyColor;
  ALive: Boolean): Boolean;
var
  Bmp, Pic, Strip, Loose: TBGRABitmap;
  W, H, X, Y: Integer;
  Opaque: Boolean;
  Mode: TDrawMode;
begin
  Result := False;
  if FPicFailed or not LoadPicture then
    Exit;
  Bmp := APainter.Bitmap;
  W := ARect.Right - ARect.Left;
  H := ARect.Bottom - ARect.Top;
  if (W <= 0) or (H <= 0) then
    Exit;
  Strip := nil;
  Loose := nil;
  try
    try
      if FSettings.BackgroundMode = 'stretch' then
      begin
        Pic := FindSized(StretchKey(W, H), Opaque);
        if (Pic = nil) and not ALive then
          Pic := FineStretch(W, H, Opaque);
        if Pic <> nil then
        begin
          if Opaque then
            Bmp.PutImage(ARect.Left, ARect.Top, Pic, dmSet)
          else
          begin
            Bmp.FillRect(ARect, ColorToPixel(ABack), dmSet);
            Bmp.PutImage(ARect.Left, ARect.Top, Pic, dmDrawWithTransparency);
          end;
          FDrawnPictureQuality := pqFine;
        end
        else
        begin
          if FPicOpaque then
            QuickStretch(Bmp, ARect)
          else
          begin
            Bmp.FillRect(ARect, ColorToPixel(ABack), dmSet);
            Loose := TBGRABitmap.Create(W, H);
            QuickStretch(Loose, Rect(0, 0, W, H));
            Bmp.PutImage(ARect.Left, ARect.Top, Loose, dmDrawWithTransparency);
          end;
          FDrawnPictureQuality := pqFast;
          // the filtered one SettleMs after the last new size
          if (W <> FSettleW) or (H <> FSettleH) or not FSettleTimer.Enabled then
          begin
            FSettleW := W;
            FSettleH := H;
            FSettleTimer.Enabled := False;
            FSettleTimer.Enabled := True;
          end;
        end;
      end
      else
      begin
        Bmp.FillRect(ARect, ColorToPixel(ABack), dmSet);
        Pic := ScaledPicture(APainter.DeviceScale, Opaque);
        if Opaque then
          Mode := dmSet
        else
          Mode := dmDrawWithTransparency;
        if FSettings.BackgroundMode = 'tile' then
        begin
          // a row of tiles, then the row down the page
          Strip := TBGRABitmap.Create(W, Pic.Height);
          X := 0;
          while X < W do
          begin
            Strip.PutImage(X, 0, Pic, dmSet);
            Inc(X, Pic.Width);
          end;
          Y := 0;
          while Y < H do
          begin
            Bmp.PutImage(ARect.Left, ARect.Top + Y, Strip, Mode);
            Inc(Y, Pic.Height);
          end;
        end
        else
          Bmp.PutImage(ARect.Left + (W - Pic.Width) div 2, ARect.Top + (H - Pic.Height) div 2,
            Pic, Mode);
        FDrawnPictureQuality := pqFine;
      end;
      Result := True;
    except
      on Exception do
        FPicFailed := True;
    end;
  finally
    Strip.Free;
    Loose.Free;
  end;
end;

{ --- the background --- }

{ What the theme's frame of the control depends on but its size: the theme, the control's
  state and its own style. }
function TTyReaderView.ThemeKey(const AStyle: TTyStyleSet): string;
var
  Model: TTyStyleModel;
begin
  Model := ActiveController.Model;
  Result := Format('theme %p %u %s %x %s', [Pointer(Model), Model.ThemeVersion,
    StatesKey(CurrentStates), Cardinal(AStyle.Background.Color), StyleOverride]);
end;

{ Everything under the text, painted on the frame, in this one routine: the theme's frame; for
  a scheme its colour over all of it instead (only the theme's opacity is kept: the colour
  would cover every pixel of the frame); for 'custom', its picture on that colour. Leaves
  FFrameOpaque saying whether every pixel painted is opaque. }
procedure TTyReaderView.PaintBackground(APainter: TTyPainter; const AFrame: TRect;
  const AStyle: TTyStyleSet; ALive: Boolean);
var
  Back, Ink: TTyColor;
  Fill: TTyFill;
  Key: string;
begin
  FDrawnPictureQuality := pqNone;
  if not ActiveScheme(Back, Ink) then
  begin
    DrawFrame(APainter, AFrame, AStyle);
    // whether the theme's frame is opaque is found once per theme and state, not per frame
    Key := ThemeKey(AStyle);
    if Key <> FThemeOpaqueKey then
    begin
      FThemeOpaque := AllOpaque(APainter.Bitmap);
      FThemeOpaqueKey := Key;
    end;
    FFrameOpaque := FThemeOpaque;
    Exit;
  end;
  TyApplyStyleOpacity(Self, APainter, AStyle);   // what DrawFrame would set on the painter
  FFrameOpaque := True;   // the scheme colours are opaque, and cover the frame
  if (FPicPath <> '') and PaintPicture(APainter, APainter.Dev(AFrame), Back, ALive) then
    Exit;
  Fill := Default(TTyFill);
  Fill.Kind := tfkSolid;
  Fill.Color := Back;
  APainter.FillBackground(AFrame, Fill, 0);
end;

{ What PaintBackground's pixels depend on for this frame: its size, scale and PPI; the theme's
  frame; the scheme's colour; the picture's place and whether it would be drawn at its final
  quality. The picture file itself is not in it: a new one drops the kept background
  (TrackPicture). }
function TTyReaderView.BackgroundKey(APainter: TTyPainter; const AStyle: TTyStyleSet;
  ALive: Boolean): string;
var
  Back, Ink: TTyColor;
  Opaque: Boolean;
  Bmp: TBGRABitmap;
begin
  Bmp := APainter.Bitmap;
  Result := Format('%d %d %d %d ', [Bmp.Width, Bmp.Height, APainter.DeviceScale, APainter.PPI])
    + ThemeKey(AStyle);
  if not ActiveScheme(Back, Ink) then
    Exit;
  Result := Result + Format(' scheme %x', [Cardinal(Back)]);
  if (FPicPath = '') or FPicFailed or not LoadPicture then
    Exit;
  Result := Result + ' picture ' + FSettings.BackgroundMode;
  if (FSettings.BackgroundMode = 'stretch') and ALive
    and (FindSized(StretchKey(Bmp.Width, Bmp.Height), Opaque) = nil) then
    Result := Result + ' quick';
end;

{ The background from the kept layer when it was painted for this frame; else painted, and
  kept when AKeep and the picture, if any, is at its final quality. Leaves FFrameOpaque,
  FDrawnPictureQuality and FBackCurrent saying what the frame got. }
procedure TTyReaderView.PaintBackgroundLayer(APainter: TTyPainter; const AFrame: TRect;
  const AStyle: TTyStyleSet; ALive, AKeep: Boolean);
var
  Key: string;
  Bmp: TBGRABitmap;
begin
  Bmp := APainter.Bitmap;
  Key := BackgroundKey(APainter, AStyle, ALive);
  FBackCurrent := (FBackLayer <> nil) and (FBackKey = Key);
  if FBackCurrent then
  begin
    Bmp.PutImage(0, 0, FBackLayer, dmSet);
    TyApplyStyleOpacity(Self, APainter, AStyle);   // what DrawFrame sets on the painter
    FDrawnPictureQuality := FBackQuality;
    FFrameOpaque := FBackOpaque;
    Exit;
  end;
  PaintBackground(APainter, AFrame, AStyle, ALive);
  if not AKeep or (FDrawnPictureQuality = pqFast) then
    Exit;   // a quick stretch is never kept under the final key
  if (FBackLayer = nil) or (FBackLayer.Width <> Bmp.Width) or (FBackLayer.Height <> Bmp.Height) then
  begin
    FreeAndNil(FBackLayer);
    FBackLayer := TBGRABitmap.Create(Bmp.Width, Bmp.Height);
  end;
  FBackLayer.PutImage(0, 0, Bmp, dmSet);
  FBackKey := BackgroundKey(APainter, AStyle, ALive);   // as it is now the picture is read
  FBackQuality := FDrawnPictureQuality;
  FBackOpaque := FFrameOpaque;
  FBackCurrent := True;
  FGroundTop := -1;
  FGroundBottom := -1;
end;

{ Whether this frame's background is the kept one and is one opaque colour (FGround) in the
  rows the text is drawn in, so the text can be kept painted on that colour; looked at once per
  background and text area. }
function TTyReaderView.GroundUnderText(APainter: TTyPainter): Boolean;
var
  R: TRect;
begin
  Result := False;
  if not FBackCurrent then
    Exit;
  R := APainter.Dev(TextClip);
  if (R.Top <> FGroundTop) or (R.Bottom <> FGroundBottom) then
  begin
    FGroundUniform := RowsOfOneColour(FBackLayer, R.Top, R.Bottom, FGround);
    FGroundTop := R.Top;
    FGroundBottom := R.Bottom;
  end;
  Result := FGroundUniform;
end;

procedure TTyReaderView.DropBackLayer;
begin
  FreeAndNil(FBackLayer);
  FBackKey := '';
  FBackCurrent := False;
  FGroundTop := -1;
  FGroundBottom := -1;
end;

{ --- the text --- }

{ The rows the text is drawn in, the whole width (a line may overhang its measured width by a
  pixel or two): the top and bottom margins stay clean when a line is cut by a pixel scroll. }
function TTyReaderView.TextClip: TRect;
begin
  Result := Rect(0, FTextArea.Top, FCfgWidth, FTextArea.Bottom);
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

{ Fills the highlighted part of every line of ALines, their Y counted from ATop, the line's full
  height, in the background colour of the theme's TyTextSelection (as TTyEdit fills selected
  text). }
procedure TTyReaderView.PaintHighlight(APainter: TTyPainter; const ALines: TVisibleLines;
  const AText: UnicodeString; ATop: Integer);
var
  Fill: TTyFill;
  I, X1, X2, LineTop, HighlightEnd: Integer;
begin
  if FHighlightLength <= 0 then
    Exit;
  HighlightEnd := FHighlightPos + FHighlightLength;
  Fill := SelectionFill;
  for I := 0 to High(ALines) do
    if CellsExtent(ALines[I], AText, FHighlightPos, HighlightEnd, X1, X2) then
    begin
      LineTop := ATop + ALines[I].Y;
      APainter.FillBackground(Rect(X1, LineTop, X2, LineTop + FLineHeight), Fill, 0);
    end;
end;

{ One line in AColor, its Y counted from ATop: in one run, or with letter spacing a glyph at a
  time, each at the cell the layout gave it. }
procedure TTyReaderView.PaintLine(APainter: TTyPainter; const ALine: TVisibleLine;
  const AText: UnicodeString; AColor: TTyColor; ATop: Integer);
var
  P, N, X, LineTop, Right, LineEnd: Integer;
  Cp: Cardinal;
begin
  LineTop := ATop + ALine.Y;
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

{ ALines, their Y counted from ATop, clipped to AClip (layout px): AColor, the highlighted
  characters in AMarked on the highlight's fill. }
procedure TTyReaderView.PaintLineSet(APainter: TTyPainter; const ALines: TVisibleLines;
  ATop: Integer; const AClip: TRect; AColor, AMarked: TTyColor);
var
  I, X1, X2: Integer;
  DocText: UnicodeString;
  OldClip, Clip: TRect;
  Marked: Boolean;

  // ALine drawn whole in AInk, but only its pixels between ALeft and ARight show
  procedure PaintPart(const ALine: TVisibleLine; ALeft, ARight: Integer; AInk: TTyColor);
  begin
    if ALeft >= ARight then
      Exit;
    APainter.Bitmap.ClipRect := APainter.Dev(Rect(ALeft, AClip.Top, ARight, AClip.Bottom));
    PaintLine(APainter, ALine, DocText, AInk, ATop);
  end;

begin
  DocText := FDoc.Text;
  OldClip := APainter.Bitmap.ClipRect;
  Clip := APainter.Dev(AClip);
  APainter.Bitmap.ClipRect := Clip;
  Marked := (FHighlightLength > 0) and (AMarked <> AColor);
  try
    // behind all the text, so no fill covers a glyph that reaches into the next line's box
    PaintHighlight(APainter, ALines, DocText, ATop);
    for I := 0 to High(ALines) do
      if Marked and CellsExtent(ALines[I], DocText, FHighlightPos,
        FHighlightPos + FHighlightLength, X1, X2) then
      begin
        // the same glyphs at the same places, the colour changing at the highlight's edges
        PaintPart(ALines[I], 0, X1, AColor);
        PaintPart(ALines[I], X1, X2, AMarked);
        PaintPart(ALines[I], X2, FCfgWidth, AColor);
        APainter.Bitmap.ClipRect := Clip;
      end
      else
        PaintLine(APainter, ALines[I], DocText, AColor, ATop);
  finally
    APainter.Bitmap.ClipRect := OldClip;
  end;
end;

{ Under the last line, when the last page is shown line-aligned and there is room: the end of
  the book, faint. }
procedure TTyReaderView.PaintEndMarker(APainter: TTyPainter; const ALines: TVisibleLines;
  AColor: TTyColor);
var
  Y: Integer;
  Faint: TTyColor;
  OldClip: TRect;
begin
  if (Length(ALines) = 0) or (FPager.TopOffset <> 0) or not FPager.AtEnd then
    Exit;
  Y := ALines[High(ALines)].Y + FLineHeight + FParaGap;
  if Y + FLineHeight > FTextArea.Bottom - FTextArea.Top then
    Exit;
  Faint := (AColor and $00FFFFFF) or (((AColor shr 24) div 2) shl 24);
  OldClip := APainter.Bitmap.ClipRect;
  APainter.Bitmap.ClipRect := APainter.Dev(TextClip);
  try
    APainter.DrawText(Rect(FTextArea.Left, FTextArea.Top + Y, FTextArea.Right,
      FTextArea.Top + Y + FLineHeight), rsEndOfBook, FFontName, FSettings.FontSize, 400,
      Faint, taCenter, tlTop, False);
  finally
    APainter.Bitmap.ClipRect := OldClip;
  end;
end;

{ The visible lines painted straight on the frame: AColor, the highlighted characters in
  AMarked. }
procedure TTyReaderView.PaintLines(APainter: TTyPainter; AColor, AMarked: TTyColor);
var
  Lines: TVisibleLines;
begin
  Lines := FPager.VisibleLines;
  PaintLineSet(APainter, Lines, FTextArea.Top, TextClip, AColor, AMarked);
  PaintEndMarker(APainter, Lines, AColor);
end;

{ Everything the text layer's pixels depend on but its lines: the layout (book, size, PPI,
  font, spacing), the device scale, the inks, the highlight and its fill, the colour it is
  painted on, and whether the desktop lays text down in subpixels. }
function TTyReaderView.TextLayerKey(APainter: TTyPainter; AInk, AMarked: TTyColor): string;
begin
  Result := Format('%d %d %d %x %x %d %d %x %s', [FLayoutGeneration, APainter.DeviceScale,
    APainter.PPI, Cardinal(AInk), Cardinal(AMarked), FHighlightPos, FHighlightLength,
    PLongWord(@FGround)^, BoolToStr(TyKeptTextBySubpixels, True)]);
  if FHighlightLength > 0 then
    Result := Result + Format(' %x', [Cardinal(SelectionFill.Color)]);
end;

{ Where the first of ALines is on the text layer, -1 when the layer does not hold them all. }
function TTyReaderView.TextLayerIndex(const ALines: TVisibleLines): Integer;
var
  I, Last: Integer;
begin
  Result := -1;
  for I := 0 to High(FTextLines) do
    if FTextLines[I].Span.Start = ALines[0].Span.Start then
    begin
      Last := I + High(ALines);
      if (Last <= High(FTextLines))
        and (FTextLines[Last].Span.Start = ALines[High(ALines)].Span.Start) then
        Result := I;
      Exit;
    end;
end;

{ The text layer: ALines and the lines below them until the next one would only come in after
  a scroll of a whole line, painted on FGround as the frame would have them, highlight and all.
  The sheet of the layer before is painted on again when it has the size. }
procedure TTyReaderView.BuildTextLayer(APainter: TTyPainter; const ALines: TVisibleLines;
  AInk, AMarked: TTyColor);
var
  Lines: TVisibleLines;
  Next: TVisibleLine;
  I, N, FirstY, W, H, S: Integer;
  LP: TTyPainter;
  Sheet: TBGRABitmap;
begin
  Inc(FTextLayerBuilds);
  Lines := Copy(ALines);
  N := Length(Lines);
  while NextLineAfter(Lines[N - 1], Next)
    and (Next.Y < FTextArea.Bottom - FTextArea.Top + FLineHeight) do
  begin
    SetLength(Lines, N + 1);
    Lines[N] := Next;
    Inc(N);
  end;
  FirstY := Lines[0].Y;
  for I := 0 to N - 1 do
    Dec(Lines[I].Y, FirstY);
  W := FCfgWidth;
  H := Lines[N - 1].Y + FLineHeight;
  S := APainter.DeviceScale;
  Sheet := FTextSheet;
  FTextSheet := nil;
  DropTextLayer;
  if (Sheet <> nil) and (Sheet.Width = W * S) and (Sheet.Height = H * S) then
  begin
    Sheet.NoClip;
    Sheet.Fill(FGround);
  end
  else
  begin
    FreeAndNil(Sheet);
    Sheet := TBGRABitmap.Create(W * S, H * S, FGround);
  end;
  FTextSheet := Sheet;
  FTextLines := Lines;
  LP := TTyPainter.Create;
  try
    LP.BeginPaintOnScaled(nil, Rect(0, 0, W, H), APainter.PPI, FTextSheet, CanvasScale(S));
    PaintLineSet(LP, Lines, 0, Rect(0, 0, W, H), AInk, AMarked);
    LP.EndPaint;
  finally
    LP.Free;
  end;
end;

{ The visible lines: on a ground of one colour from the text layer, made again first unless it
  holds them all for these inks, highlight and layout, copied to where the page has moved them
  and cut to the text's rows; on any other ground painted straight on it. }
procedure TTyReaderView.PaintTextLayer(APainter: TTyPainter; AInk, AMarked: TTyColor);
var
  Lines: TVisibleLines;
  Key: string;
  First, OriginY, SrcTop, SrcBottom, DstY: Integer;
  Clip: TRect;
begin
  if not GroundUnderText(APainter) then
  begin
    DropTextLayer;
    PaintLines(APainter, AInk, AMarked);
    Exit;
  end;
  Lines := FPager.VisibleLines;
  if Length(Lines) = 0 then
    Exit;
  Key := TextLayerKey(APainter, AInk, AMarked);
  First := -1;
  if Key = FTextKey then
    First := TextLayerIndex(Lines);
  if First < 0 then
  begin
    BuildTextLayer(APainter, Lines, AInk, AMarked);
    FTextKey := Key;
    First := 0;
  end;
  // where the layer's top is on the frame, layout px
  OriginY := FTextArea.Top + Lines[0].Y - FTextLines[First].Y;
  Clip := APainter.Dev(TextClip);
  DstY := APainter.Dev(OriginY);
  SrcTop := Max(0, Clip.Top - DstY);
  SrcBottom := Min(FTextSheet.Height, Clip.Bottom - DstY);
  // not the lines after the visible ones: at a whole line the one that does not fit is not
  // shown in the room left at the foot (with an offset it starts at the text's bottom anyway)
  if First + Length(Lines) <= High(FTextLines) then
    SrcBottom := Min(SrcBottom, APainter.Dev(FTextLines[First + Length(Lines)].Y));
  if SrcTop < SrcBottom then
    APainter.Bitmap.PutImagePart(0, DstY + SrcTop, FTextSheet,
      Rect(0, SrcTop, FTextSheet.Width, SrcBottom), dmSet);
  PaintEndMarker(APainter, Lines, AInk);
end;

procedure TTyReaderView.DropTextLayer;
begin
  FTextKey := '';
  FTextLines := nil;
  FreeAndNil(FTextSheet);
end;

procedure TTyReaderView.SetPaintCache(AValue: Boolean);
begin
  if AValue = FPaintCache then
    Exit;
  FPaintCache := AValue;
  DropBackLayer;
  DropTextLayer;
  FreeAndNil(FFrame);
  RequestRepaint;
end;

{ --- frames --- }

{ The frame painted whole on a painter of its own, nothing kept: PaintCache off, no size, or a
  theme frame that is not opaque. }
procedure TTyReaderView.PaintWhole(ACanvas: TCanvas; const ARect, AFrame: TRect; APPI: Integer;
  AHasLines, ALive: Boolean);
var
  P: TTyPainter;
  S: TTyStyleSet;
  Ink, MarkedInk: TTyColor;
begin
  P := TTyPainter.Create;
  try
    P.BeginPaint(ACanvas, ARect, APPI);
    S := CurrentStyle;
    PaintBackground(P, AFrame, S, ALive);
    if AHasLines then
    begin
      TextColors(S, Ink, MarkedInk);
      PaintLines(P, Ink, MarkedInk);
    end;
    P.EndPaint;
  finally
    P.Free;
  end;
end;

{ A frame laid together on FFrame from the kept layers, made where missing, and put on ACanvas
  in one opaque copy when every pixel of it is opaque. ALive: the frame is for the screen (see
  PaintFrame). }
procedure TTyReaderView.RenderFrame(ACanvas: TCanvas; const ARect: TRect; APPI: Integer;
  ALive: Boolean);
var
  P, Q: TTyPainter;
  S: TTyStyleSet;
  FrameRect: TRect;
  HasLines, Keep: Boolean;
  Ink, MarkedInk: TTyColor;
  Scale: TTyCanvasScale;
  W, H: Integer;
begin
  if APPI <= 0 then
    APPI := DefaultPPI;
  FrameRect := Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  HasLines := EnsureGeometry(FrameRect.Right, FrameRect.Bottom, APPI);
  S := CurrentStyle;
  // a theme frame known to let the window show through is painted whole, on the painter
  // that reads the window under it for the text
  if not FPaintCache or (FrameRect.Right <= 0) or (FrameRect.Bottom <= 0)
    or (not ActiveScheme(Ink, MarkedInk) and (ThemeKey(S) = FThemeOpaqueKey)
    and not FThemeOpaque) then
  begin
    PaintWhole(ACanvas, ARect, FrameRect, APPI, HasLines, ALive);
    Exit;
  end;
  Scale := TyCanvasDeviceScale(ACanvas);
  if Scale.Scale < 1 then
    Scale.Scale := 1;
  W := FrameRect.Right * Scale.Scale;
  H := FrameRect.Bottom * Scale.Scale;
  // a live frame at a size or layout the frame before did not have keeps nothing: the window
  // is being resized, and what is kept now would be thrown away at the next frame
  Keep := not ALive or ((W = FLiveW) and (H = FLiveH) and (FLayoutGeneration = FLiveGen));
  if ALive then
  begin
    FLiveW := W;
    FLiveH := H;
    FLiveGen := FLayoutGeneration;
  end;
  if FFrame = nil then
    FFrame := TBGRABitmap.Create(W, H)
  else if (FFrame.Width <> W) or (FFrame.Height <> H) then
    FFrame.SetSize(W, H);
  FFrame.NoClip;
  P := TTyPainter.Create;
  try
    P.BeginPaintOnScaled(nil, FrameRect, APPI, FFrame, Scale);
    PaintBackgroundLayer(P, FrameRect, S, ALive, Keep);
    if HasLines then
    begin
      TextColors(S, Ink, MarkedInk);
      // a text layer goes with a kept background: none for a quick stretch, nor while resizing
      if Keep and FBackCurrent then
        PaintTextLayer(P, Ink, MarkedInk)
      else
        PaintLines(P, Ink, MarkedInk);
    end;
    P.EndPaint;   // no canvas: nothing copied yet
    if FFrameOpaque and (P.Opacity >= 1.0) then
    begin
      if Scale.Scale = 1 then
        TyDrawBitmap(ACanvas, FFrame, ARect.Left, ARect.Top, True)
      else if Scale.DeviceUnits then
        TyDrawBitmap(ACanvas, FFrame, ARect.Left * Scale.Scale, ARect.Top * Scale.Scale, True)
      else
        TyDrawBitmap(ACanvas, FFrame, ARect, True);
    end
    else
    begin
      // not opaque everywhere, or the theme dims the control: the painter's own way on
      Q := TTyPainter.Create;
      try
        Q.BeginPaintScaled(ACanvas, ARect, APPI, Scale);
        Q.Bitmap.PutImage(0, 0, FFrame, dmSet);
        TyApplyStyleOpacity(Self, Q, S);
        Q.EndPaint;
      finally
        Q.Free;
      end;
    end;
  finally
    P.Free;
  end;
end;

procedure TTyReaderView.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderFrame(ACanvas, ARect, APPI, False);
end;

procedure TTyReaderView.PaintFrame(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderFrame(ACanvas, ARect, APPI, True);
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

function TTyReaderView.PageEnd: Integer;
var
  Lines: TVisibleLines;
  I, AreaHeight: Integer;
begin
  Result := 0;
  if not CheckGeometry then
    Exit;
  if FPager.AtEnd then
    Exit(FDoc.Length);
  Result := FPager.AnchorPos;
  Lines := FPager.VisibleLines;
  AreaHeight := Max(0, FTextArea.Bottom - FTextArea.Top);
  for I := 0 to High(Lines) do
    if (Lines[I].Y >= 0) and (Lines[I].Y + FLineHeight <= AreaHeight) then   // as PageText
      Result := Max(Result, Lines[I].Span.Start + Lines[I].Span.Len);
end;

procedure TTyReaderView.Paint;
begin
  PaintFrame(Canvas, ClientRect, CurrentPPI);
end;

{ The paging keys are the page's, whatever the modifiers: they reach OnKeyDown, where the
  window's key table decides what they do, instead of moving the focus. }
procedure TTyReaderView.CMWantSpecialKey(var Message: TLMKey);
begin
  case Message.CharCode of
    VK_UP, VK_DOWN, VK_LEFT, VK_RIGHT, VK_PRIOR, VK_NEXT, VK_HOME, VK_END, VK_SPACE:
      Message.Result := 1;
  else
    inherited;
  end;
end;

{ A button held on the page pauses auto turning until the last one held is let go. }
procedure TTyReaderView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Include(FMouseButtons, Button);
  PauseAutoTurn(apMouse);
  inherited MouseDown(Button, Shift, X, Y);
  if HandleAllocated and CanSetFocus and not Focused then
    SetFocus;
end;

procedure TTyReaderView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Exclude(FMouseButtons, Button);
  if FMouseButtons = [] then
    ResumeAutoTurn(apMouse);
  inherited MouseUp(Button, Shift, X, Y);
end;

{ The page losing the focus lets go of every button it saw pressed: their releases may go to
  the window that took the focus. }
procedure TTyReaderView.DoExit;
begin
  FMouseButtons := [];
  ResumeAutoTurn(apMouse);
  inherited DoExit;
end;

{ The mouse went to another window: the buttons no longer down are let go. }
procedure TTyReaderView.CaptureChanged;
begin
  ForgetReleasedButtons;
  inherited CaptureChanged;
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
