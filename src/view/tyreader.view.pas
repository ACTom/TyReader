unit tyreader.view;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, ExtCtrls, LCLType, LMessages, fgl, BGRABitmap,
  BGRABitmapTypes, tyControls.Types, tyControls.Base, tyControls.Painter,
  tyreader.textdoc, tyreader.layout, tyreader.pager, tyreader.settings, tyreader.glide,
  tyreader.selection, tyreader.platform.frames, tyreader.textring;

type
  { Why auto turning waits: a mouse button held on the page, the window minimized, a modal window
  of the page open, the progress track or the scroll bar's thumb dragged. }
  TAutoTurnPause = (apMouse, apMinimized, apDialog, apDrag);
  { The picture a frame drew: none, the quick stretch drawn while the size is still changing,
    or the picture at its final quality. }
  TPictureQuality = (pqNone, pqFast, pqFine);

  { The reading surface: a book as one long roll of text, in the theme's colours or the reading
    scheme's (and its picture), with the reader's own font. It reads like an editor nobody can
    type in: it scrolls by pixels, and its text can be marked with the mouse and copied. It has
    no keys of its own: the window turns the keys pressed on it into commands (its OnKeyDown).
    Geometry (size, PPI, settings) is checked lazily at the start of every public method and
    every paint.

    The place and the picture are two things. A move changes the place (Position, the pager) at
    once; the picture glides after it, and slow auto scrolling shows it between two pixels
    (ShownTop says where the picture is). Without a window on screen the picture is always at
    the place.

    The text on a ground of one colour is kept on a ring of rows (TTextRing) that holds a little
    more than the page: a frame of scrolling is one copy from it to the window, and a line is
    painted when it comes in or its marks change. Over a picture, or on a theme frame that is
    not one colour, a frame is laid together: the background kept in a layer, the words kept
    line by line. While the window is being resized nothing is kept. }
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
    { A line's words in one ink, to lay on any ground (TyLayKeptText). }
    TKeptLine = record
      Start: Integer;
      Ink: TTyColor;
      Words: TBGRACustomBitmap;
      Age: Integer;
    end;
    TTextRange = record
      First, Last: Integer;        // Last: the position after the last character
    end;
    TTextRanges = array of TTextRange;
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
    // auto turning
    FAutoTimer: TTimer;            // by lines and by pages; scrolling goes by frames
    FAutoTurning: Boolean;
    FAutoPauses: set of TAutoTurnPause;
    FAutoMode: string;             // the mode FAutoRest counts for
    FAutoRest: Int64;              // line, page: ms gathered; scroll: device px x RestPerPx
    FAutoTick: QWord;              // GetTickCount64 at the timer's last tick
    FAutoMoving: Boolean;          // AutoTurnStep's move is under way
    FLastMoveWasAuto: Boolean;
    FMouseButtons: set of TMouseButton;
    FOnAutoTurnStopped: TNotifyEvent;
    // frames
    FClock: TFrameClock;           // nil until the first glide
    FFrameTime: Double;            // FrameSeconds at the last frame
    FGlide: TGlide;
    FGlideAlways: Boolean;
    FInFrame: Boolean;
    FNotifyDue: Boolean;           // a move made in a frame has not been told yet
    FSinceNotify: Double;          // seconds since a frame last told
    FStale: Boolean;               // a paint message is due: the window may show anything
    // marking text
    FSelection: TTextSelection;
    FMarksByClicks: Boolean;
    FMarking: Boolean;             // the left button went down on the page and is held
    FMarkFrom, FMarkAt: TPoint;    // where it went down, and where the pointer is now
    FEdgeSpeed: Integer;           // px a second the page moves while the pointer is off it
    FEdgeRest: Double;
    FOnSelectionChanged: TNotifyEvent;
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
    // the text kept
    FRoll: Int64;                  // the row of the roll the pager's top is at, layout px
    FRing: TTextRing;              // nil = none kept
    FRingKey: string;              // what it was painted for (RingKey)
    FRingScale: Integer;
    FStrips: TRingStrips;          // the strips asked for last
    FStripLines: TVisibleLines;    // and the lines on them, by strip
    FDirect: Boolean;              // the last frame was the ring's rows as they are
    FPaintPPI: Integer;            // what PaintStrip paints with
    FInk, FMarkedInk: TTyColor;
    FKeptLines: array of TKeptLine;
    FKeptKey: string;
    FKeptAge: Integer;
    FLinesPainted: Integer;
    FDirectFrames: Integer;
    function GetHasDoc: Boolean;
    function GetPosition: Integer;
    function GetProgress: Double;
    function GetTextLength: Integer;
    function GetGliding: Boolean;
    function GetSelectionStart: Integer;
    function GetSelectionEnd: Integer;
    function CurrentPPI: Integer;
    procedure PrepareMeasure(APPI: Integer);
    function MeasureUTF8(const AText: string): TSize;
    function CharWidth(ACodePoint: Cardinal): Integer;
    function EnsureGeometry(AWidth, AHeight, APPI: Integer): Boolean;
    function CheckGeometry: Boolean;
    procedure RequestRepaint;
    { Runs a pager move; when the page moved, shows it, fires OnPositionChanged and is True.
      AGlide: the picture may take its time to follow. }
    function Move(AMove: TPagerMove; AArg: Integer = 1; AGlide: Boolean = False): Boolean;
    procedure TellMoved;
    procedure TellIfDue;
    function TextHeight: Integer;
    function CanGlide: Boolean;
    function AutoScrolling: Boolean;
    function FramesNeeded: Boolean;
    procedure RunFrames;
    procedure ClockFrame(Sender: TObject);
    { The px from the place's top down to the picture's, and the quarters of a pixel beyond. }
    function ShownTop(out AQuarter: Integer): Integer;
    procedure AutoScrollBy(AMicroseconds: Int64);
    procedure EdgeScrollBy(ASeconds: Double);
    { The position at (X, Y) of the picture: the boundary between two characters nearest to it
      (ANearest), or the character it is on. }
    function HitTest(X, Y: Integer; ANearest: Boolean): Integer;
    procedure PressAt(Shift: TShiftState; X, Y: Integer);
    procedure MarkTo(const P: TPoint);
    procedure EndMarking;
    procedure LetGo(Sender: TObject);
    procedure SelectionMoved(AFirst, ALast: Integer);
    procedure MarksChanged;
    function LineMarks(const ALine: TVisibleLine): TTextRanges;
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
    procedure PaintMarks(APainter: TTyPainter; const ALine: TVisibleLine;
      const AText: UnicodeString; ATop: Integer);
    procedure PaintLine(APainter: TTyPainter; const ALine: TVisibleLine;
      const AText: UnicodeString; AColor: TTyColor; ATop: Integer);
    procedure PaintLineSet(APainter: TTyPainter; const ALines: TVisibleLines; ATop: Integer;
      const AClip: TRect; AColor, AMarked: TTyColor);
    procedure PaintEndMarker(APainter: TTyPainter; ATop: Integer; AColor: TTyColor);
    procedure PaintLines(APainter: TTyPainter; AColor, AMarked: TTyColor);
    // the text on one colour
    function RingKey(AScale, APPI: Integer; AInk, AMarked: TTyColor): string;
    function StripsFor(AAbove, ABelow: Integer): TRingStrips;
    procedure PaintStrip(ABitmap: TBGRABitmap; AIndex: Integer);
    procedure KeepText(AAbove, ABelow: Integer);
    procedure PaintTextFromRing(APainter: TTyPainter; AInk, AMarked: TTyColor);
    function ShowRing: Boolean;
    procedure DropRing;
    // the text on anything else
    function KeptWords(APainter: TTyPainter; const ALine: TVisibleLine;
      AInk: TTyColor): TBGRACustomBitmap;
    procedure PaintKeptLines(APainter: TTyPainter; AInk, AMarked: TTyColor);
    procedure DropKeptLines;
    procedure SetPaintCache(AValue: Boolean);
    procedure PaintWhole(ACanvas: TCanvas; const ARect, AFrame: TRect; APPI: Integer;
      AHasLines, ALive: Boolean);
    procedure RenderFrame(ACanvas: TCanvas; const ARect: TRect; APPI: Integer; ALive: Boolean);
    procedure CMWantSpecialKey(var Message: TLMKey); message CM_WANTSPECIALKEY;
  protected
    function GetStyleTypeKey: string; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DoExit; override;
    procedure CaptureChanged; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Invalidate; override;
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
    { The cell of the character at APos in client px, where the picture shows it: left and right
      from the layout widths, top and bottom its line's box. An empty rect when that character
      is not on a visible line. }
    function CharRect(APos: Integer): TRect;
    { The character shown at (X, Y) of the client area, or the nearest one. }
    function PositionAt(X, Y: Integer): Integer;
    { The text marked, LF between paragraphs; '' for none. }
    function SelectedText: UnicodeString;
    procedure SelectAll;
    procedure ClearSelection;
    function HasSelection: Boolean;
    { Scrolls by ADelta device px, positive towards the end (at most ten page heights a call);
      down, it stops where the last line's bottom is on the text area's bottom edge. True, with
      OnPositionChanged, when the page moved. }
    function ScrollPixels(ADelta: Integer): Boolean;
    { The last line of the book is in full view, counting a pixel offset. True without a book
      or with a book that has no lines: there is nothing further to show. }
    function AtEnd: Boolean;
    { The first position on the page the reader can see: Position, unless its line is cut by the
      top of the page and the next one is not. }
    function PageStart: Integer;
    { The position after the last line in full view: a position at or past it is not on the page. The end of the text on the last page (AtEnd); Position when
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
    { One frame, ASeconds after the last: moves what is moving and shows it. The clock's work,
      public for the tests. }
    procedure StepFrame(ASeconds: Double);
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
    { The first position marked and the one after the last; the same without a selection. }
    property SelectionStart: Integer read GetSelectionStart;
    property SelectionEnd: Integer read GetSelectionEnd;
    property OnSelectionChanged: TNotifyEvent read FOnSelectionChanged write FOnSelectionChanged;
    { A double click marks the phrase it is on, a triple click the paragraph. Off where a click
      turns the page. }
    property MarksByClicks: Boolean read FMarksByClicks write FMarksByClicks;
    { True (the default): frames are made from what is kept. False: every frame is painted whole
      and nothing is kept; what the kept frames have to look like, for the tests. }
    property PaintCache: Boolean read FPaintCache write SetPaintCache;
    { Counts the lines painted to be kept; for the tests. }
    property LinesPainted: Integer read FLinesPainted;
    { Counts the frames copied to the window without a paint message; for the tests. }
    property DirectFrames: Integer read FDirectFrames;
    { The picture glides even without a window on screen, by StepFrame; for the tests. }
    property GlideAlways: Boolean read FGlideAlways write FGlideAlways;
    { The picture is not at the place yet. }
    property Gliding: Boolean read GetGliding;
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
  Math, Forms, LazUTF8, LazFileUtils, LCLIntf, BGRAResample,
  tyControls.Controller, tyControls.StyleModel, tyControls.Css.AddOns, tyControls.PlatformWS,
  tyreader.platform, tyreader.strings;

const
  DefaultPPI = 96;
  CjkFirst = $4E00;
  CjkLast = $9FFF;
  CjkSample = $4E2D;   // the reference CJK glyph
  MaxPictureSide = 4096;   // a bigger picture is made smaller once, when it is read
  SettleMs = 200;          // a stretched picture is filtered this long after the last resize
  StepTickMs = 100;        // the auto-turn timer in 'line' and 'page' mode
  RestPerPx = Int64(DefaultPPI) * 1000000;   // logical px a second x PPI x us, per device px
  MaxFrameSeconds = 0.1;   // a longer gap between frames moves the page as far as this
  NotifySeconds = 0.25;    // while the page moves by frames the window hears of it this often
  GlidePages = 1.5;        // a move further than so many pages is shown at once
  FarAway = 1 shl 24;      // px of the roll between two places not seen from one another
  MarkSlop = 4;            // logical px a press may move before it marks text
  EdgeGain = 12;           // px a second for every px the pointer is above or below the text
  BlankStrip = -1;         // TRingStrip.Id: nothing,
  EndStrip = -2;           // the end marker
  MaxTickGapMs = 1000;     // a longer gap between ticks (a stalled interface) counts as this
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
  Cursor := crIBeam;
  ControlStyle := ControlStyle + [csTripleClicks];   // else the third click comes as a single one
  FMeasurePPI := -1;
  FPicAge := -1;
  FRoll := Int64(1) shl 40;
  FMarksByClicks := True;
  Application.AddOnDeactivateHandler(@LetGo);
  FPaintCache := True;
  FAutoTimer := TTimer.Create(nil);
  FAutoTimer.Enabled := False;
  FAutoTimer.Interval := StepTickMs;
  FAutoTimer.OnTimer := @AutoTimerTick;
  FSettleTimer := TTimer.Create(nil);
  FSettleTimer.Enabled := False;
  FSettleTimer.Interval := SettleMs;
  FSettleTimer.OnTimer := @SettleTimerTick;
  ApplySettings(DefaultSettings);
end;

destructor TTyReaderView.Destroy;
begin
  Application.RemoveOnDeactivateHandler(@LetGo);
  FreeAndNil(FClock);       // first: no frame or tick reaches a view half gone
  FreeAndNil(FAutoTimer);
  FreeAndNil(FSettleTimer);
  FreeAndNil(FPager);
  FreeAndNil(FMeasureBmp);
  FreeAndNil(FWideWidths);
  DropPictures;
  FreeAndNil(FPicture);
  DropRing;
  DropKeptLines;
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

function TTyReaderView.GetGliding: Boolean;
begin
  Result := FGlide.Moving;
end;

function TTyReaderView.GetSelectionStart: Integer;
begin
  Result := FSelection.First;
end;

function TTyReaderView.GetSelectionEnd: Integer;
begin
  Result := FSelection.Last;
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

{ Until the paint message this asks for has come, frames go through it too (ShowRing). }
procedure TTyReaderView.Invalidate;
begin
  FStale := True;
  inherited Invalidate;
end;

procedure TTyReaderView.RequestRepaint;
begin
  if HandleAllocated then
    Invalidate;
end;

function TTyReaderView.Move(AMove: TPagerMove; AArg: Integer; AGlide: Boolean): Boolean;
var
  OldPos, OldOffset, OldAnchor, Limit, Delta: Integer;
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
  Limit := Round(GlidePages * TextHeight);
  if FPager.PixelsFrom(OldPos, OldOffset, Limit, Delta) then
    Inc(FRoll, Delta)
  else
  begin
    Inc(FRoll, FarAway);   // none of the rows kept is one of these
    AGlide := False;
    FGlide.Stop;
  end;
  if FInFrame then
  begin
    FNotifyDue := True;    // the frame shows it, and tells of it in its time
    Exit;
  end;
  if AGlide and CanGlide then
  begin
    FGlide.Add(Delta, Limit);
    RunFrames;
  end
  else
  begin
    FGlide.Stop;
    RequestRepaint;
  end;
  TellMoved;
end;

procedure TTyReaderView.TellMoved;
begin
  FNotifyDue := False;
  FSinceNotify := 0;
  if Assigned(FOnPositionChanged) then
    FOnPositionChanged(Self);
end;

{ What frames held back, once they stop: whoever saves the place next must have the last one. }
procedure TTyReaderView.TellIfDue;
begin
  if FNotifyDue and not FInFrame then
    TellMoved;
end;

{ --- frames --- }

function TTyReaderView.TextHeight: Integer;
begin
  Result := Max(0, FTextArea.Bottom - FTextArea.Top);
end;

function TTyReaderView.CanGlide: Boolean;
begin
  Result := FGlideAlways or (HandleAllocated and IsWindowVisible(Handle));
end;

function TTyReaderView.AutoScrolling: Boolean;
begin
  Result := FAutoTurning and (FAutoPauses = []) and (FAutoMode = 'scroll');
end;

function TTyReaderView.FramesNeeded: Boolean;
begin
  Result := (FPager <> nil) and (FGlide.Moving or AutoScrolling or (FEdgeSpeed <> 0));
end;

procedure TTyReaderView.RunFrames;
begin
  if not HandleAllocated then
    Exit;   // nothing to show; StepFrame is somebody's to call
  if FClock = nil then
    FClock := TFrameClock.Create(@ClockFrame);
  if not FClock.Running then
  begin
    FFrameTime := FrameSeconds;
    FClock.Run;
  end;
end;

procedure TTyReaderView.ClockFrame(Sender: TObject);
var
  Now, Seconds: Double;
begin
  Now := FrameSeconds;
  Seconds := Now - FFrameTime;
  FFrameTime := Now;
  StepFrame(Seconds);
end;

procedure TTyReaderView.StepFrame(ASeconds: Double);
var
  Needed: Boolean;
  Ahead: Integer;
begin
  ASeconds := Max(0, Min(ASeconds, MaxFrameSeconds));
  if (FEdgeSpeed <> 0) and HandleAllocated and (GetCaptureControl <> Self) then
    EndMarking;   // the pointer pulls no longer, whatever took it
  if CheckGeometry then
  begin
    FInFrame := True;
    try
      if AutoScrolling then
        AutoScrollBy(Round(ASeconds * 1000000));
      if FEdgeSpeed <> 0 then
        EdgeScrollBy(ASeconds);
      FGlide.Step(ASeconds);
    finally
      FInFrame := False;
    end;
  end
  else
    FGlide.Stop;
  FSinceNotify := FSinceNotify + ASeconds;
  if FRing <> nil then
    FRing.SetQuarters(AutoScrolling and (FRingScale = 1));
  Needed := FramesNeeded;
  if ShowRing then
  begin
    if Needed then
    begin
      Ahead := FLineHeight + FParaGap;   // the next line to come in, before it is needed
      if FGlide.Rest < 0 then
        KeepText(Ahead, 0)
      else
        KeepText(0, Ahead);
    end;
  end
  else if HandleAllocated then
  begin
    Invalidate;
    Update;
  end;
  if FNotifyDue and (not Needed or (FSinceNotify >= NotifySeconds)) then
    TellMoved;
  if not FramesNeeded and (FClock <> nil) then
    FClock.Pause;
end;

function TTyReaderView.ShownTop(out AQuarter: Integer): Integer;
var
  Place: Double;
begin
  AQuarter := 0;
  Place := -FGlide.Rest;
  if FAutoTurning and (FAutoMode = 'scroll') then
    Place := Place + FAutoRest / RestPerPx;
  if not AutoScrolling or (FRing = nil) or not FRing.HasQuarters then
    Exit(Round(Place));
  Result := Floor(Place);
  AQuarter := Min(3, Trunc((Place - Result) * 4));
end;

procedure TTyReaderView.SetDoc(ADoc: TTextDoc; AStartPos: Integer);
var
  HadSelection: Boolean;
begin
  StopAutoTurn;   // tells the old book's last place, if that is still due
  TellIfDue;
  FreeAndNil(FPager);
  FDoc := ADoc;
  FConfigured := False;
  FWheelRest := 0;
  FHighlightPos := 0;
  FHighlightLength := 0;
  HadSelection := HasSelection;
  EndMarking;
  FSelection.Clear;
  FGlide.Stop;
  FNotifyDue := False;
  FLastMoveWasAuto := False;
  Inc(FRoll, FarAway);
  DropRing;
  DropKeptLines;
  if FDoc <> nil then
  begin
    FPager := TReaderPager.Create(FDoc);
    CheckGeometry;
    FPager.GotoPos(AStartPos);
  end;
  RequestRepaint;
  TellMoved;
  if HadSelection and Assigned(FOnSelectionChanged) then
    FOnSelectionChanged(Self);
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
    FGlide.Stop;
    CheckGeometry;
  end;
  RequestRepaint;
end;

procedure TTyReaderView.GotoPos(APos: Integer);
begin
  Move(pmGotoPos, APos, True);
end;

{ The picture stays under the hand that drags a thumb: no gliding after it. }
procedure TTyReaderView.GotoProgress(AFraction: Double);
begin
  if not CheckGeometry then
    Exit;
  if AFraction >= 1 then
    Move(pmGotoEnd)
  else
    Move(pmGotoPos, Round(Max(0, AFraction) * FDoc.Length));
end;

procedure TTyReaderView.NextLine;
begin
  Move(pmNextLine, 1, True);
end;

procedure TTyReaderView.PrevLine;
begin
  Move(pmPrevLine, 1, True);
end;

procedure TTyReaderView.NextPage;
begin
  Move(pmNextPage, 1, True);
end;

procedure TTyReaderView.PrevPage;
begin
  Move(pmPrevPage, 1, True);
end;

procedure TTyReaderView.NextParagraph;
begin
  Move(pmNextParagraph, 1, True);
end;

procedure TTyReaderView.GotoStart;
begin
  Move(pmGotoStart, 1, True);
end;

procedure TTyReaderView.GotoEnd;
begin
  Move(pmGotoEnd, 1, True);
end;

{ --- auto turning --- }

{ While auto turning is on and nothing pauses it, lines and pages go by the timer (the time it
  was off for is not counted) and scrolling by the frames. A page left between two pixels goes
  back to the pixel it is on. }
procedure TTyReaderView.UpdateAutoTimer;
var
  Run: Boolean;
begin
  if FAutoTimer = nil then
    Exit;
  Run := FAutoTurning and (FAutoPauses = []) and (FAutoMode <> 'scroll');
  if Run and not FAutoTimer.Enabled then
    FAutoTick := GetTickCount64;
  FAutoTimer.Enabled := Run;
  if AutoScrolling then
    RunFrames
  else if (FAutoMode = 'scroll') and (FAutoRest <> 0) then
  begin
    FAutoRest := 0;
    RequestRepaint;
  end;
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
  TellIfDue;
end;

procedure TTyReaderView.PauseAutoTurn(AReason: TAutoTurnPause);
begin
  Include(FAutoPauses, AReason);
  UpdateAutoTimer;
  TellIfDue;
end;

procedure TTyReaderView.ResumeAutoTurn(AReason: TAutoTurnPause);
begin
  Exclude(FAutoPauses, AReason);
  UpdateAutoTimer;
end;

procedure TTyReaderView.ReachedEnd;
begin
  if FNotifyDue then
    TellMoved;   // where it stopped, before that it did
  StopAutoTurn;
  if Assigned(FOnAutoTurnStopped) then
    FOnAutoTurnStopped(Self);
end;

{ A line or a page each time its interval has gathered; in 'scroll' mode as many device pixels
  as the speed gives. A move that cannot be made at the end of the book stops it. }
procedure TTyReaderView.AutoTurnStep(AElapsedMs: Integer);
var
  Interval: Int64;
  Moved: Boolean;
begin
  if not FAutoTurning or (FAutoPauses <> []) or (AElapsedMs <= 0) then
    Exit;
  if not CheckGeometry then
  begin
    StopAutoTurn;
    Exit;
  end;
  if FAutoMode = 'scroll' then
  begin
    AutoScrollBy(Int64(AElapsedMs) * 1000);
    Exit;
  end;
  FAutoMoving := True;
  try
    Interval := AutoIntervalMs(FSettings);
    Inc(FAutoRest, AElapsedMs);
    while FAutoTurning and (FAutoRest >= Interval) do
    begin
      Dec(FAutoRest, Interval);
      if FAutoMode = 'page' then
        Moved := Move(pmNextPage, 1, True)
      else
        Moved := Move(pmNextLine, 1, True);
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

{ The whole pixels move the place; the rest is kept for the next step, and shown (ShownTop). }
procedure TTyReaderView.AutoScrollBy(AMicroseconds: Int64);
var
  Px: Int64;
  Moved: Boolean;
begin
  Inc(FAutoRest, AMicroseconds * FSettings.AutoScrollSpeed * FCfgPPI);
  Px := FAutoRest div RestPerPx;
  if Px <= 0 then
    Exit;
  Dec(FAutoRest, Px * RestPerPx);
  FAutoMoving := True;
  try
    Moved := Move(pmScrollPixels, Integer(Min(Px, MaxInt)));
    // a handler may have stopped it, or opened another book
    if FAutoTurning and not Moved and FPager.AtEnd then
      ReachedEnd;
  finally
    FAutoMoving := False;
  end;
end;

{ --- marking text --- }

function TTyReaderView.HitTest(X, Y: Integer; ANearest: Boolean): Integer;
var
  Lines: TVisibleLines;
  AtTheEnd: Boolean;
  I, P, N, W, Edge, Shown, Quarter, LineEnd: Integer;
begin
  Result := FPager.TopPos;
  Shown := ShownTop(Quarter);
  Lines := FPager.LinesBetween(Shown, Shown + Max(1, TextHeight), AtTheEnd);
  if Length(Lines) = 0 then
    Exit;
  Y := Y - FTextArea.Top + Shown;
  I := 0;
  while (I < High(Lines)) and (Y >= Lines[I + 1].Y) do
    Inc(I);
  P := Lines[I].Span.Start;
  LineEnd := P + Lines[I].Span.Len;
  if ANearest and AtTheEnd and (I = High(Lines)) and (Y >= Lines[I].Y + FLineHeight) then
    Exit(LineEnd);   // under the last line of the book
  Edge := FTextArea.Left + Lines[I].Span.Indent;
  Result := P;
  while P < LineEnd do
  begin
    W := CharWidth(CodePointAt(FDoc.Text, P, LineEnd, N)) + FLetterSpacing;
    Result := P;
    if ANearest and (X < Edge + W div 2) or not ANearest and (X < Edge + W) then
      Exit;
    Inc(Edge, W);
    Inc(P, N);
  end;
  if ANearest then
    Result := LineEnd;
end;

function TTyReaderView.PositionAt(X, Y: Integer): Integer;
begin
  Result := 0;
  if CheckGeometry then
    Result := HitTest(X, Y, False);
end;

procedure TTyReaderView.PressAt(Shift: TShiftState; X, Y: Integer);
var
  First, Last: Integer;
begin
  if not CheckGeometry then
    Exit;
  First := FSelection.First;
  Last := FSelection.Last;
  FMarking := True;
  FMarkFrom := Point(X, Y);
  FMarkAt := FMarkFrom;
  if ssShift in Shift then
    FSelection.ExtendTo(FDoc.Text, HitTest(X, Y, True))
  else if FMarksByClicks and (Shift * [ssTriple, ssQuad] <> []) then
    FSelection.Start(FDoc.Text, HitTest(X, Y, False), suPara)
  else if FMarksByClicks and (ssDouble in Shift) then
    FSelection.Start(FDoc.Text, HitTest(X, Y, False), suPhrase)
  else
    FSelection.Start(FDoc.Text, HitTest(X, Y, True));
  SelectionMoved(First, Last);
end;

procedure TTyReaderView.MarkTo(const P: TPoint);
var
  First, Last: Integer;
begin
  First := FSelection.First;
  Last := FSelection.Last;
  FSelection.ExtendTo(FDoc.Text, HitTest(P.X, P.Y, FSelection.MarksBy = suChar));
  SelectionMoved(First, Last);
end;

{ The pointer held above or below the text pulls it past, the faster the further away. }
procedure TTyReaderView.EdgeScrollBy(ASeconds: Double);
var
  Px: Integer;
begin
  FEdgeRest := FEdgeRest + FEdgeSpeed * ASeconds;
  Px := Trunc(FEdgeRest);
  if Px = 0 then
    Exit;
  FEdgeRest := FEdgeRest - Px;
  Move(pmScrollPixels, Px);
  MarkTo(FMarkAt);
end;

procedure TTyReaderView.EndMarking;
begin
  FMarking := False;
  FEdgeSpeed := 0;
  FEdgeRest := 0;
  TellIfDue;
end;

procedure TTyReaderView.SelectionMoved(AFirst, ALast: Integer);
begin
  if (FSelection.First = AFirst) and (FSelection.Last = ALast)
    or FSelection.IsEmpty and (ALast <= AFirst) then
    Exit;
  MarksChanged;
  if Assigned(FOnSelectionChanged) then
    FOnSelectionChanged(Self);
end;

procedure TTyReaderView.MarksChanged;
begin
  if not FInFrame and not ShowRing then
    RequestRepaint;
end;

function TTyReaderView.HasSelection: Boolean;
begin
  Result := not FSelection.IsEmpty;
end;

function TTyReaderView.SelectedText: UnicodeString;
begin
  Result := '';
  if HasSelection then
    Result := Copy(FDoc.Text, FSelection.First + 1, FSelection.Length);
end;

procedure TTyReaderView.SelectAll;
var
  First, Last: Integer;
begin
  if FDoc = nil then
    Exit;
  EndMarking;
  First := FSelection.First;
  Last := FSelection.Last;
  FSelection.SelectAll(FDoc.Length);
  SelectionMoved(First, Last);
end;

procedure TTyReaderView.ClearSelection;
var
  First, Last: Integer;
begin
  EndMarking;   // else the next move of a pointer still held marks it again
  First := FSelection.First;
  Last := FSelection.Last;
  FSelection.Clear;
  SelectionMoved(First, Last);
end;

{ The parts of ALine that are marked, selected or the search's, in order and apart. }
function TTyReaderView.LineMarks(const ALine: TVisibleLine): TTextRanges;

  procedure Add(AFirst, ALast: Integer);
  var
    Swap: TTextRange;
  begin
    AFirst := Max(AFirst, ALine.Span.Start);
    ALast := Min(ALast, ALine.Span.Start + ALine.Span.Len);
    if AFirst >= ALast then
      Exit;
    if (Length(Result) = 1) and (AFirst <= Result[0].Last) and (ALast >= Result[0].First) then
    begin
      Result[0].First := Min(Result[0].First, AFirst);
      Result[0].Last := Max(Result[0].Last, ALast);
      Exit;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].First := AFirst;
    Result[High(Result)].Last := ALast;
    if (Length(Result) = 2) and (AFirst < Result[0].First) then
    begin
      Swap := Result[0];
      Result[0] := Result[1];
      Result[1] := Swap;
    end;
  end;

begin
  Result := nil;
  Add(FSelection.First, FSelection.Last);
  Add(FHighlightPos, FHighlightPos + FHighlightLength);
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
  scheme's text colour, the theme's under 'theme'. AMarked, for marked text: the colour
  the theme gives TyTextSelection, AText when it gives none. }
procedure TTyReaderView.TextColors(const AStyle: TTyStyleSet; out AText, AMarked: TTyColor);
var
  Back: TTyColor;
  Sel: TTyStyleSet;
begin
  if not ActiveScheme(Back, AText) then
    AText := AStyle.TextColor;
  AMarked := AText;
  Sel := ActiveController.Model.ResolveStyle('TyTextSelection', '', []);
  if tpTextColor in Sel.Present then
    AMarked := Sel.TextColor;
end;

{ The fill behind marked text: the background of the theme's TyTextSelection, as TTyEdit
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

{ Fills the marked parts of ALine, its Y counted from ATop, the line's full height, in the
  background colour of the theme's TyTextSelection (as TTyEdit fills selected text). }
procedure TTyReaderView.PaintMarks(APainter: TTyPainter; const ALine: TVisibleLine;
  const AText: UnicodeString; ATop: Integer);
var
  Ranges: TTextRanges;
  I, X1, X2: Integer;
begin
  Ranges := LineMarks(ALine);
  for I := 0 to High(Ranges) do
    if CellsExtent(ALine, AText, Ranges[I].First, Ranges[I].Last, X1, X2) then
      APainter.FillBackground(Rect(X1, ATop + ALine.Y, X2, ATop + ALine.Y + FLineHeight),
        SelectionFill, 0);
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

{ ALines, their Y counted from ATop, clipped to AClip (layout px): AColor, the marked
  characters in AMarked on the marks' fill. }
procedure TTyReaderView.PaintLineSet(APainter: TTyPainter; const ALines: TVisibleLines;
  ATop: Integer; const AClip: TRect; AColor, AMarked: TTyColor);
var
  I, J, X, X1, X2: Integer;
  DocText: UnicodeString;
  OldClip, Clip: TRect;
  Ranges: TTextRanges;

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
  try
    // behind all the text, so no fill covers a glyph that reaches into the next line's box
    for I := 0 to High(ALines) do
      PaintMarks(APainter, ALines[I], DocText, ATop);
    for I := 0 to High(ALines) do
    begin
      Ranges := nil;
      if AMarked <> AColor then
        Ranges := LineMarks(ALines[I]);
      if Length(Ranges) = 0 then
      begin
        PaintLine(APainter, ALines[I], DocText, AColor, ATop);
        Continue;
      end;
      // the same glyphs at the same places, the colour changing at the marks' edges
      X := 0;
      for J := 0 to High(Ranges) do
        if CellsExtent(ALines[I], DocText, Ranges[J].First, Ranges[J].Last, X1, X2) then
        begin
          PaintPart(ALines[I], X, X1, AColor);
          PaintPart(ALines[I], X1, X2, AMarked);
          X := X2;
        end;
      PaintPart(ALines[I], X, FCfgWidth, AColor);
      APainter.Bitmap.ClipRect := Clip;
    end;
  finally
    APainter.Bitmap.ClipRect := OldClip;
  end;
end;

{ Under the last line of the book, a line of its own from ATop on, faint. }
procedure TTyReaderView.PaintEndMarker(APainter: TTyPainter; ATop: Integer; AColor: TTyColor);
var
  Faint: TTyColor;
begin
  Faint := (AColor and $00FFFFFF) or (((AColor shr 24) div 2) shl 24);
  APainter.DrawText(Rect(FTextArea.Left, ATop, FTextArea.Right, ATop + FLineHeight),
    rsEndOfBook, FFontName, FSettings.FontSize, 400, Faint, taCenter, tlTop, False);
end;

{ The lines where the picture is, painted straight on the frame: AColor, the marked characters
  in AMarked. }
procedure TTyReaderView.PaintLines(APainter: TTyPainter; AColor, AMarked: TTyColor);
var
  Lines: TVisibleLines;
  AtTheEnd: Boolean;
  Shown, Quarter: Integer;
  OldClip: TRect;
begin
  Shown := ShownTop(Quarter);
  Lines := FPager.LinesBetween(Shown, Shown + TextHeight, AtTheEnd);
  if Length(Lines) = 0 then
    Exit;
  PaintLineSet(APainter, Lines, FTextArea.Top - Shown, TextClip, AColor, AMarked);
  if not AtTheEnd then
    Exit;
  OldClip := APainter.Bitmap.ClipRect;
  APainter.Bitmap.ClipRect := APainter.Dev(TextClip);
  try
    PaintEndMarker(APainter, FTextArea.Top - Shown + Lines[High(Lines)].Y + FLineHeight
      + Lines[High(Lines)].Gap, AColor);
  finally
    APainter.Bitmap.ClipRect := OldClip;
  end;
end;

{ --- the text on one colour --- }

{ Everything a kept line's pixels depend on but the line and its marks: the layout (book, size,
  PPI, font, spacing), the device scale, the inks, the marks' fill, the colour it is painted
  on, and whether the desktop lays text down in subpixels. }
function TTyReaderView.RingKey(AScale, APPI: Integer; AInk, AMarked: TTyColor): string;
begin
  Result := Format('%d %d %d %x %x %x %x %s', [FLayoutGeneration, AScale, APPI, Cardinal(AInk),
    Cardinal(AMarked), Cardinal(SelectionFill.Color), PLongWord(@FGround)^,
    BoolToStr(TyKeptTextBySubpixels, True)]);
end;

{ The strips of the roll that cover the picture's text area, a row more, and AAbove and ABelow
  px beyond it (layout px): blank above the book, its lines with the gaps under them, the end
  marker and blank below. Leaves the lines in FStripLines. }
function TTyReaderView.StripsFor(AAbove, ABelow: Integer): TRingStrips;
var
  Strips: TRingStrips;
  Lines: TVisibleLines;
  AtTheEnd: Boolean;
  I, Y, FirstRow, LastRow, Quarter: Integer;

  procedure Add(AId, AHeight: Integer);
  var
    N: Integer;
  begin
    N := Length(Strips);
    SetLength(Strips, N + 1);
    SetLength(FStripLines, N + 1);
    Strips[N] := Default(TRingStrip);
    Strips[N].Top := (FRoll + Y) * FRingScale;
    Strips[N].Height := AHeight * FRingScale;
    Strips[N].Id := AId;
    Inc(Y, AHeight);
  end;

  procedure AddLine(const ALine: TVisibleLine);
  var
    Ranges: TTextRanges;
    J: Integer;
  begin
    Add(ALine.Span.Start, FLineHeight + ALine.Gap);
    FStripLines[High(FStripLines)] := ALine;
    Ranges := LineMarks(ALine);
    for J := 0 to High(Ranges) do
    begin
      Strips[High(Strips)].Marks[J].First := Ranges[J].First;
      Strips[High(Strips)].Marks[J].Last := Ranges[J].Last;
    end;
  end;

begin
  Strips := nil;
  FStripLines := nil;
  FirstRow := ShownTop(Quarter);
  LastRow := FirstRow + TextHeight + 1 + ABelow;
  Dec(FirstRow, AAbove);
  Lines := FPager.LinesBetween(FirstRow, LastRow, AtTheEnd);
  Y := FirstRow;
  if (Length(Lines) > 0) and (Lines[0].Y > FirstRow) then
    Add(BlankStrip, Lines[0].Y - FirstRow)
  else if Length(Lines) > 0 then
    Y := Lines[0].Y;
  for I := 0 to High(Lines) do
    AddLine(Lines[I]);
  if AtTheEnd and (Length(Lines) > 0) and (Y < LastRow) then
    Add(EndStrip, FLineHeight);
  if Y < LastRow then
    Add(BlankStrip, LastRow - Y);
  Result := Strips;
end;

procedure TTyReaderView.PaintStrip(ABitmap: TBGRABitmap; AIndex: Integer);
var
  P: TTyPainter;
  Lines: TVisibleLines = nil;
  Frame: TRect;
begin
  if FStrips[AIndex].Id = BlankStrip then
    Exit;
  Frame := Rect(0, 0, FCfgWidth, ABitmap.Height div FRingScale);
  P := TTyPainter.Create;
  try
    P.BeginPaintOnScaled(nil, Frame, FPaintPPI, ABitmap, CanvasScale(FRingScale));
    if FStrips[AIndex].Id = EndStrip then
      PaintEndMarker(P, 0, FInk)
    else
    begin
      SetLength(Lines, 1);
      Lines[0] := FStripLines[AIndex];
      Lines[0].Y := 0;
      PaintLineSet(P, Lines, 0, Frame, FInk, FMarkedInk);
      Inc(FLinesPainted);
    end;
    P.EndPaint;
  finally
    P.Free;
  end;
end;

procedure TTyReaderView.KeepText(AAbove, ABelow: Integer);
begin
  FStrips := StripsFor(AAbove, ABelow);
  FRing.Keep(FStrips, @PaintStrip);
end;

procedure TTyReaderView.PaintTextFromRing(APainter: TTyPainter; AInk, AMarked: TTyColor);
var
  Key: string;
  S, W, H, Shown, Quarter: Integer;
begin
  if TextHeight = 0 then
    Exit;
  S := APainter.DeviceScale;
  W := FCfgWidth * S;
  // the page, the lines cut at its edges, and some to come in
  H := (TextHeight + 8 * (FLineHeight + FParaGap + 1)) * S;
  Key := RingKey(S, APainter.PPI, AInk, AMarked);
  if (FRing = nil) or (FRingKey <> Key) or (FRing.Width <> W) or (FRing.Height <> H) then
  begin
    DropRing;
    try
      FRing := TTextRing.Create(W, H, FGround);
    except
      on EOutOfMemory do   // no room to keep it: painted anew every frame
      begin
        PaintLines(APainter, AInk, AMarked);
        Exit;
      end;
    end;
    FRing.SetQuarters(AutoScrolling and (S = 1));
    FRingKey := Key;
    FRingScale := S;
  end;
  FPaintPPI := APainter.PPI;
  FInk := AInk;
  FMarkedInk := AMarked;
  KeepText(0, 0);
  Shown := ShownTop(Quarter);
  FRing.CopyTo(APainter.Bitmap, FTextArea.Top * S, TextHeight * S, (FRoll + Shown) * S, Quarter);
end;

{ The page as it is now, from the ring straight to the window: one copy. False when that would
  not be all there is to do, or not on this platform: the page has to be painted. }
function TTyReaderView.ShowRing: Boolean;
var
  Shown, Quarter: Integer;
  Ink, Marked: TTyColor;
begin
  Result := False;
  if FStale or not FDirect or (FRing = nil) or not HandleAllocated or not CheckGeometry then
    Exit;
  TextColors(CurrentStyle, Ink, Marked);
  if RingKey(FRingScale, FCfgPPI, Ink, Marked) <> FRingKey then
    Exit;
  KeepText(0, 0);
  Shown := ShownTop(Quarter);
  Result := FRing.ShowIn(Self, FTextArea.Top, TextHeight, FRoll + Shown, Quarter);
  if Result then
    Inc(FDirectFrames);
end;

procedure TTyReaderView.DropRing;
begin
  FreeAndNil(FRing);
  FRingKey := '';
  FStripLines := nil;
  FStrips := nil;
  FDirect := False;
end;

{ --- the text on anything else --- }

{ ALine's words in AInk, kept to be laid on whatever ground a frame has. }
function TTyReaderView.KeptWords(APainter: TTyPainter; const ALine: TVisibleLine;
  AInk: TTyColor): TBGRACustomBitmap;
var
  I, S: Integer;
  Line: TVisibleLine;
  DrawWith: TTyColor;
  Bmp: TBGRABitmap;
  P: TTyPainter;
begin
  for I := 0 to High(FKeptLines) do
    if (FKeptLines[I].Start = ALine.Span.Start) and (FKeptLines[I].Ink = AInk) then
    begin
      FKeptLines[I].Age := FKeptAge;
      Exit(FKeptLines[I].Words);
    end;
  S := APainter.DeviceScale;
  Bmp := TyKeptTextBitmap(FCfgWidth * S, FLineHeight * S, AInk, TyKeptTextBySubpixels, DrawWith);
  P := nil;
  try
    P := TTyPainter.Create;
    P.BeginPaintOnScaled(nil, Rect(0, 0, FCfgWidth, FLineHeight), APainter.PPI, Bmp,
      CanvasScale(S));
    Line := ALine;
    Line.Y := 0;
    PaintLine(P, Line, FDoc.Text, DrawWith, 0);
    P.EndPaint;
    Result := TyKeptTextOf(Bmp);
  finally
    P.Free;
    Bmp.Free;
  end;
  Inc(FLinesPainted);
  SetLength(FKeptLines, Length(FKeptLines) + 1);
  I := High(FKeptLines);
  FKeptLines[I].Start := ALine.Span.Start;
  FKeptLines[I].Ink := AInk;
  FKeptLines[I].Words := Result;
  FKeptLines[I].Age := FKeptAge;
end;

{ What PaintLines paints, the words from the ones kept. Those not used for a few frames go. }
procedure TTyReaderView.PaintKeptLines(APainter: TTyPainter; AInk, AMarked: TTyColor);
const
  KeepFrames = 30;
var
  Key: string;
  Lines: TVisibleLines;
  Ranges: TTextRanges;
  AtTheEnd: Boolean;
  Shown, Quarter, TopY, I, J, X, X1, X2: Integer;
  OldClip: TRect;

  procedure Lay(ALeft, ARight: Integer; AColor: TTyColor);
  begin
    if ALeft >= ARight then
      Exit;
    APainter.Bitmap.ClipRect := APainter.Dev(Rect(ALeft, TextClip.Top, ARight, TextClip.Bottom));
    TyLayKeptText(APainter.Bitmap, KeptWords(APainter, Lines[I], AColor), 0,
      APainter.Dev(TopY + Lines[I].Y), AColor, TyKeptTextBySubpixels);
  end;

begin
  Key := Format('%d %d %d %s', [FLayoutGeneration, APainter.DeviceScale, APainter.PPI,
    BoolToStr(TyKeptTextBySubpixels, True)]);
  if Key <> FKeptKey then
    DropKeptLines;
  FKeptKey := Key;
  Inc(FKeptAge);
  Shown := ShownTop(Quarter);
  Lines := FPager.LinesBetween(Shown, Shown + TextHeight, AtTheEnd);
  if Length(Lines) = 0 then
    Exit;
  TopY := FTextArea.Top - Shown;
  OldClip := APainter.Bitmap.ClipRect;
  APainter.Bitmap.ClipRect := APainter.Dev(TextClip);
  try
    for I := 0 to High(Lines) do
      PaintMarks(APainter, Lines[I], FDoc.Text, TopY);
    if AtTheEnd then
      PaintEndMarker(APainter, TopY + Lines[High(Lines)].Y + FLineHeight + Lines[High(Lines)].Gap,
        AInk);
    for I := 0 to High(Lines) do
    begin
      Ranges := nil;
      if AMarked <> AInk then
        Ranges := LineMarks(Lines[I]);
      X := 0;
      for J := 0 to High(Ranges) do
        if CellsExtent(Lines[I], FDoc.Text, Ranges[J].First, Ranges[J].Last, X1, X2) then
        begin
          Lay(X, X1, AInk);
          Lay(X1, X2, AMarked);
          X := X2;
        end;
      Lay(X, FCfgWidth, AInk);
    end;
  finally
    APainter.Bitmap.ClipRect := OldClip;
  end;
  J := 0;
  for I := 0 to High(FKeptLines) do
    if FKeptAge - FKeptLines[I].Age <= KeepFrames then
    begin
      FKeptLines[J] := FKeptLines[I];
      Inc(J);
    end
    else
      FKeptLines[I].Words.Free;
  SetLength(FKeptLines, J);
end;

procedure TTyReaderView.DropKeptLines;
var
  I: Integer;
begin
  for I := 0 to High(FKeptLines) do
    FKeptLines[I].Words.Free;
  FKeptLines := nil;
  FKeptKey := '';
end;

procedure TTyReaderView.SetPaintCache(AValue: Boolean);
begin
  if AValue = FPaintCache then
    Exit;
  FPaintCache := AValue;
  DropBackLayer;
  DropRing;
  DropKeptLines;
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
  FDirect := False;
  P := TTyPainter.Create;
  try
    P.BeginPaintOnScaled(nil, FrameRect, APPI, FFrame, Scale);
    PaintBackgroundLayer(P, FrameRect, S, ALive, Keep);
    if HasLines then
    begin
      TextColors(S, Ink, MarkedInk);
      // the text is kept with the background: not on a quick stretch, nor while resizing
      if not Keep or not FBackCurrent then
        PaintLines(P, Ink, MarkedInk)
      else if GroundUnderText(P) then
      begin
        PaintTextFromRing(P, Ink, MarkedInk);
        FDirect := ALive and FFrameOpaque and (P.Opacity >= 1.0) and (Scale.Scale = 1)
          and (FRing <> nil);
      end
      else
      begin
        DropRing;
        PaintKeptLines(P, Ink, MarkedInk);
      end;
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
  MarksChanged;
end;

function TTyReaderView.CharRect(APos: Integer): TRect;
var
  Lines: TVisibleLines;
  AtTheEnd: Boolean;
  I, X1, X2, LineTop, Shown, Quarter: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if not CheckGeometry then
    Exit;
  Shown := ShownTop(Quarter);
  Lines := FPager.LinesBetween(Shown, Shown + Max(1, TextHeight), AtTheEnd);
  for I := 0 to High(Lines) do
    if CellsExtent(Lines[I], FDoc.Text, APos, APos + 1, X1, X2) then
    begin
      LineTop := FTextArea.Top - Shown + Lines[I].Y;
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

function TTyReaderView.PageStart: Integer;
var
  Lines: TVisibleLines;
  I: Integer;
begin
  Result := 0;
  if not CheckGeometry then
    Exit;
  Result := FPager.AnchorPos;
  if FPager.TopOffset = 0 then
    Exit;
  Lines := FPager.VisibleLines;
  for I := 0 to High(Lines) do
    if (Lines[I].Y >= 0) and (Lines[I].Y + FLineHeight <= TextHeight) then
      Exit(Lines[I].Span.Start);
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
    if (Lines[I].Y >= 0) and (Lines[I].Y + FLineHeight <= AreaHeight) then
      Result := Max(Result, Lines[I].Span.Start + Lines[I].Span.Len);
end;

procedure TTyReaderView.Paint;
begin
  PaintFrame(Canvas, ClientRect, CurrentPPI);
  FStale := False;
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

{ A button held on the page pauses auto turning until the last one held is let go. The left one
  marks text; a press of the right one outside what is marked is not about it any more. }
procedure TTyReaderView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Include(FMouseButtons, Button);
  PauseAutoTurn(apMouse);
  inherited MouseDown(Button, Shift, X, Y);   // OnMouseDown still sees what was marked
  if HandleAllocated and CanSetFocus and not Focused then
    SetFocus;
  if Button = mbLeft then
    PressAt(Shift, X, Y)
  else if (Button = mbRight) and HasSelection and CheckGeometry
    and not FSelection.Contains(HitTest(X, Y, False)) then
    ClearSelection;
end;

{ Above or below the text the pointer pulls the page along (EdgeScrollBy). }
procedure TTyReaderView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Slop, Past: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  if not FMarking then
    Exit;
  if not (ssLeft in Shift) or not CheckGeometry then
  begin
    EndMarking;   // its release went to another window
    Exit;
  end;
  FMarkAt := Point(X, Y);
  Slop := ScaledPx(MarkSlop, CurrentPPI);
  if FSelection.IsEmpty and (Abs(X - FMarkFrom.X) <= Slop) and (Abs(Y - FMarkFrom.Y) <= Slop) then
    Exit;
  Past := 0;
  if Y < FTextArea.Top then
    Past := Y - FTextArea.Top
  else if Y >= FTextArea.Bottom then
    Past := Y - FTextArea.Bottom + 1;
  FEdgeSpeed := Past * EdgeGain;
  MarkTo(FMarkAt);
  if FEdgeSpeed <> 0 then
    RunFrames;
end;

procedure TTyReaderView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Exclude(FMouseButtons, Button);
  if Button = mbLeft then
    EndMarking;
  if FMouseButtons = [] then
    ResumeAutoTurn(apMouse);
  inherited MouseUp(Button, Shift, X, Y);
end;

{ The page losing the focus lets go of every button it saw pressed: their releases may go to
  the window that took the focus. }
procedure TTyReaderView.DoExit;
begin
  LetGo(nil);
  inherited DoExit;
end;

{ No button counts as held any more. Also when another program comes to the front (Alt+Tab with
  the button down): the release goes there, and neither DoExit nor MouseUp comes. }
procedure TTyReaderView.LetGo(Sender: TObject);
begin
  FMouseButtons := [];
  EndMarking;
  ResumeAutoTurn(apMouse);
end;

{ The mouse went to another window: the buttons no longer down are let go. }
procedure TTyReaderView.CaptureChanged;
begin
  ForgetReleasedButtons;
  EndMarking;   // what the pointer does now is not told to the page any more
  inherited CaptureChanged;
end;

{ A notch, 120, is WheelLines lines; a finer wheel's or a touch pad's small deltas move by the
  pixel. }
function TTyReaderView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
var
  Px: Integer;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then
    Exit;
  Result := True;
  if not CheckGeometry then
    Exit;
  Dec(FWheelRest, WheelDelta * FSettings.WheelLines * FLineHeight);   // > 0 is up
  Px := FWheelRest div 120;
  Dec(FWheelRest, Px * 120);
  if Px <> 0 then
    Move(pmScrollPixels, Px, True);
end;

initialization
  TyRegisterTypeKeyParent('TyReaderView', 'TyMemo');
  TyRegisterAddOnCss('tyreader', ReaderViewCss);

finalization
  TyUnregisterAddOnCss('tyreader');
  TyUnregisterTypeKeyParent('TyReaderView');

end.
