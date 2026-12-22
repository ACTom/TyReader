unit test.view;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  BGRABitmap, BGRABitmapTypes,
  Classes, SysUtils, Types, Math, Forms, Controls, Graphics, IntfGraphics, FPImage, LCLType, FileUtil,
  LazFileUtils, fpcunit, testregistry,
  tyControls.Controller, tyControls.Types, tyControls.StyleModel, tyControls.Painter,
  tyreader.formats, tyreader.encoding, tyreader.textdoc, tyreader.settings, tyreader.platform, tyreader.view;

type
  TColorGrid = array of array of TFPColor;

  { Exposes the protected key and mouse handlers and the theme's text colour to the tests. }
  TViewProbe = class(TTyReaderView)
  public
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
    procedure DoExit; override;
    procedure CaptureChanged; override;
    procedure Paint; override;
    function ThemeTextColor: Cardinal;   // $RRGGBB
  end;

  TViewTest = class(TTestCase)
  private
    Doc: TTextDoc;
    V: TViewProbe;
    FChanges: Integer;
    FStops: Integer;
    FPlace, FFirstPlace, FPlaces: Integer;   // what NotePlace was told
    FCtrl: TTyStyleController;
    FTempDir: string;
    procedure Changed(Sender: TObject);
    procedure NotePlace(Sender: TObject);
    procedure AutoStopped(Sender: TObject);
    function PixelSettings: TReaderSettings;
    function AutoSettings(const AMode: string): TReaderSettings;
    procedure PrepareForPixels;
    function RenderPixels: TColorGrid;
    function FirstLineLength: Integer;
    function TempDir: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure RendersInkInsideTheMargins;
    procedure EmptyViewRendersBackgroundOnly;
    procedure PagingMovesAndNotifiesOnce;
    procedure ProgressReachesOne;
    procedure BiggerFontKeepsThePlace;
    procedure ResizeKeepsThePlace;
    procedure ResizesKeepThePositionExactly;
    procedure RenderingAtAnotherPPIKeepsThePosition;
    procedure ReadingFontIsFoundUnderAnyOfItsNames;
    procedure PageKeysAreLeftToTheForm;
    procedure ZeroSizeDoesNotHang;
    procedure ClearingTheDocumentResets;
    procedure WritesLookSamples;
    procedure LocalControllerDoesNotLeak;
    procedure CharRectFollowsTheLayout;
    procedure CharCellsCountLetterSpacingAndSurrogatePairs;
    procedure HighlightPaintsBehindTheHit;
    procedure HighlightAcrossTwoLines;
    procedure HighlightOffScreenPaintsNothing;
    procedure SetDocClearsTheHighlight;
    procedure FocusedPageHasNoRing;
    procedure PaintTimeIsMeasured;
    procedure ViewScrollPixelsMovesAndNotifies;
    procedure PageEndIsAfterTheLastWholeLine;
    procedure AtEndFollowsTheOffset;
    procedure PaperSchemePaintsItsColours;
    procedure NightSchemeInLightTheme;
    procedure CustomColours;
    procedure ImageCentredStretchedTiled;
    procedure MissingImageFallsBackToColour;
    procedure PathWithSpacesAndChinese;
    procedure HugeImageIsScaledOnce;
    procedure HighlightTextUsesTheSelectionColour;
    procedure ColourChangeDoesNotRelayout;
    procedure LetterSpacingPaintsWhereCharRectSays;
    procedure LineModeStepsByLines;
    procedure PageModeStepsByPages;
    procedure ScrollModeKeepsItsSpeed;
    procedure StopsAtTheEnd;
    procedure MouseHoldPauses;
    procedure PauseReasonsStack;
    procedure SetDocStopsSilently;
    procedure SpeedChangeAppliesAtOnce;
    procedure UserMovesAreNotAuto;
    procedure ScrollFrameIsCheap;
    procedure CachedFrameEqualsFullRepaint;
    procedure StretchedPictureFollowsResizesSmoothly;
    procedure ShorterIntervalTurnsOnce;
    procedure ALostMouseUpDoesNotStopAutoTurning;
    procedure ThePictureGlidesToThePlace;
    procedure FarMovesAndThumbsDoNotGlide;
    procedure PagesAddUpWhileGliding;
    procedure ScrolledFramesEqualWholeOnes;
    procedure OnlyLinesThatComeInArePainted;
    procedure TheWheelMovesByPixels;
    procedure AutoScrollFramesTellNowAndThen;
    procedure AutoScrollStopsBetweenPixels;
    procedure DraggingMarksText;
    procedure ClicksMarkPhrasesAndParagraphs;
    procedure ShiftClickExtends;
    procedure PressesLetGoOfTheMark;
    procedure DraggingPastTheEdgeScrolls;
    procedure MarksArePaintedAndCopied;
    procedure ABookChangeLetsGoOfTheMark;
    procedure LosingTheMouseStopsTheEdgeScroll;
    procedure LettingGoOfTheMarkEndsTheDrag;
    procedure HeldBackMovesAreToldInTime;
    procedure PageStartIsWhatTheReaderSees;
    procedure FramesGoStraightToTheWindow;
  end;

{ Where the look-sample tests write their pictures: out/ next to the test program,
  wherever it is started from. Created when missing. }
function LookSampleDir: string;

implementation

function LookSampleDir: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'out' + PathDelim;
  ForceDirectories(Result);
end;

const
  SampleText =
    '　　第一章　夜雨' + LineEnding +
    '　　雨是从傍晚开始下的。起初只是零星的几点，打在青石板上，洇出一个个铜钱大小的深色圆斑；' +
    '到了掌灯时分，便连成了线，顺着屋檐淌下来，在门前积成一汪浅浅的水。' + LineEnding +
    '　　林远推开客栈的木门，抖了抖油纸伞上的水珠。柜台后面的掌柜抬起头，眯着眼睛打量他：' +
    '“客官，打尖还是住店？”' + LineEnding +
    '　　“住店。”他把一块碎银子放在柜台上，“要一间安静些的房间，最好朝南。”' + LineEnding +
    '掌柜收了银子，从墙上取下一把铜钥匙，钥匙上拴着一块木牌，写着“天字3号”。' +
    '他说这间房去年刚翻修过，窗外就是运河，夜里能听见船工唱 Moonlight 小调——' +
    '那是从南洋传过来的曲子，据说已经唱了 120 多年。' + LineEnding +
    '　　林远点点头，提着包袱上了楼。楼梯很窄，每走一步都吱呀作响。';

function CjkDoc: UnicodeString;
var
  Para: UnicodeString;
  I: Integer;
begin
  Para := '';
  SetLength(Para, 60);
  FillWord(Para[1], 60, $4E2D);
  Result := Para;
  for I := 2 to 200 do
    Result := Result + #10 + Para;
end;

function Snapshot(ABmp: TBitmap): TColorGrid;
var
  Img: TLazIntfImage;
  X, Y: Integer;
begin
  Result := nil;
  Img := ABmp.CreateIntfImage;
  try
    SetLength(Result, Img.Width, Img.Height);
    for Y := 0 to Img.Height - 1 do
      for X := 0 to Img.Width - 1 do
        Result[X, Y] := Img.Colors[X, Y];
  finally
    Img.Free;
  end;
end;

function SameRGB(const A, B: TFPColor): Boolean;
begin
  Result := (A.Red shr 8 = B.Red shr 8) and (A.Green shr 8 = B.Green shr 8)
    and (A.Blue shr 8 = B.Blue shr 8);
end;

const
  PaperBack = $F4ECD8;   // the 'paper' and 'night' schemes, as tyreader.settings defines them
  PaperInk = $3A3226;
  NightBack = $1B1D22;
  NightInk = $9DA3AE;
  PicColor = $2080C0;    // the test pictures
  DotColor = $E02020;
  { How far, in one channel, the pixel of a character closest to its ink may be from it: the
    middle of a stroke is drawn in the ink itself, the edges blend into the background. }
  InkTolerance = 8;

{ The largest difference in one of the three channels between A and ARGB ($RRGGBB). }
function ChannelGap(const A: TFPColor; ARGB: Cardinal): Integer;
begin
  Result := Max(Abs(Integer(A.Red shr 8) - Integer((ARGB shr 16) and $FF)),
    Max(Abs(Integer(A.Green shr 8) - Integer((ARGB shr 8) and $FF)),
    Abs(Integer(A.Blue shr 8) - Integer(ARGB and $FF))));
end;

{ The smallest ChannelGap to ARGB of the pixels inside ACell. }
function ClosestIn(const APx: TColorGrid; const ACell: TRect; ARGB: Cardinal): Integer;
var
  X, Y: Integer;
begin
  Result := MaxInt;
  for Y := ACell.Top to ACell.Bottom - 1 do
    for X := ACell.Left to ACell.Right - 1 do
      Result := Min(Result, ChannelGap(APx[X, Y], ARGB));
end;

function RGBPixel(ARGB: Cardinal): TBGRAPixel;
begin
  Result := BGRA((ARGB shr 16) and $FF, (ARGB shr 8) and $FF, ARGB and $FF, 255);
end;

{ An AW x AH PNG at APath (a UTF-8 path), all AColor but its pixel (1, 1), which is ADot. }
procedure WritePicture(const APath: string; AW, AH: Integer; AColor, ADot: Cardinal);
var
  B: TBGRABitmap;
begin
  B := TBGRABitmap.Create(AW, AH, RGBPixel(AColor));
  try
    B.SetPixel(1, 1, RGBPixel(ADot));
    B.SaveToFileUTF8(APath);
  finally
    B.Free;
  end;
end;

procedure WriteText(const APath, AText: string);
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    L.Text := AText;
    L.SaveToFile(APath);
  finally
    L.Free;
  end;
end;

function Render(AView: TTyReaderView; AW, AH, APPI: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(AW, AH);
  Result.Canvas.Brush.Color := clFuchsia;
  Result.Canvas.FillRect(0, 0, AW, AH);
  AView.RenderTo(Result.Canvas, Rect(0, 0, AW, AH), APPI);
end;

procedure TViewProbe.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
end;

procedure TViewProbe.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
end;

procedure TViewProbe.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
end;

procedure TViewProbe.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
end;

function TViewProbe.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
end;

procedure TViewProbe.Paint;
begin
  inherited Paint;
end;

procedure TViewProbe.DoExit;
begin
  inherited DoExit;
end;

procedure TViewProbe.CaptureChanged;
begin
  inherited CaptureChanged;
end;

function TViewProbe.ThemeTextColor: Cardinal;
begin
  Result := CurrentStyle.TextColor and $FFFFFF;
end;

procedure TViewTest.Changed(Sender: TObject);
begin
  AssertSame('the view is the sender', V, Sender);
  Inc(FChanges);
end;

procedure TViewTest.AutoStopped(Sender: TObject);
begin
  AssertSame('the view is the sender', V, Sender);
  Inc(FStops);
end;

{ The settings of the auto-turning tests: a line every 2 s, a page every 5 s, 10 px a second. }
function TViewTest.AutoSettings(const AMode: string): TReaderSettings;
begin
  Result := DefaultSettings;
  Result.AutoTurnMode := AMode;
  Result.AutoLineSeconds := 2;
  Result.AutoPageSeconds := 5;
  Result.AutoScrollSpeed := 10;
end;

{ Waits for the tick counter to move on, so that a time taken from here is counted in whole
  ticks that fell inside it: below 30 ms means below two ticks of 15.6 ms. }
procedure WaitForTick;
var
  T: QWord;
begin
  T := GetTickCount64;
  while GetTickCount64 = T do ;
end;

{ The largest difference in one channel between two pictures of the same size. }
function WorstGap(const A, B: TColorGrid; out AX, AY: Integer): Integer;
var
  X, Y, G: Integer;
begin
  Result := 0;
  AX := -1;
  AY := -1;
  for Y := 0 to High(A[0]) do
    for X := 0 to High(A) do
    begin
      G := Max(Abs(Integer(A[X, Y].Red shr 8) - Integer(B[X, Y].Red shr 8)),
        Max(Abs(Integer(A[X, Y].Green shr 8) - Integer(B[X, Y].Green shr 8)),
        Abs(Integer(A[X, Y].Blue shr 8) - Integer(B[X, Y].Blue shr 8))));
      if G > Result then
      begin
        Result := G;
        AX := X;
        AY := Y;
      end;
    end;
end;

{ An AW x AH PNG at APath of diagonal stripes in two colours, so text over it lies on a ground
  that changes from pixel to pixel. }
procedure WriteStripes(const APath: string; AW, AH: Integer);
var
  B: TBGRABitmap;
  X, Y: Integer;
begin
  B := TBGRABitmap.Create(AW, AH);
  try
    for Y := 0 to AH - 1 do
      for X := 0 to AW - 1 do
        if ((X + Y) div 3) mod 2 = 0 then
          B.SetPixel(X, Y, RGBPixel($E8DCC0))
        else
          B.SetPixel(X, Y, RGBPixel($B8C8D8));
    B.SaveToFileUTF8(APath);
  finally
    B.Free;
  end;
end;

procedure TViewTest.SetUp;
begin
  Doc := TTextDoc.Create(CjkDoc);
  V := TViewProbe.Create(nil);
  V.SetBounds(0, 0, 400, 300);
  V.SetDoc(Doc, 0);
  V.OnPositionChanged := @Changed;
  V.OnAutoTurnStopped := @AutoStopped;
  FChanges := 0;
  FStops := 0;
end;

procedure TViewTest.TearDown;
begin
  if FCtrl <> nil then
  begin
    V.Controller := nil;
    FreeAndNil(FCtrl);
  end;
  V.Free;
  Doc.Free;
  if FTempDir <> '' then
    DeleteDirectory(FTempDir, False);
  FTempDir := '';
end;

{ A folder of the test's own under the temporary folder, removed by TearDown. }
function TViewTest.TempDir: string;
begin
  if FTempDir = '' then
  begin
    FTempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
      Format('tyreader-view-%d-%d', [GetProcessID, GetTickCount64]) + PathDelim;
    ForceDirectoriesUTF8(FTempDir);
  end;
  Result := FTempDir;
end;

{ The settings of the pixel tests: double line spacing, so there is clear space above the
  glyphs. }
function TViewTest.PixelSettings: TReaderSettings;
begin
  Result := DefaultSettings;
  Result.LineSpacingPct := 200;
end;

{ The pixel tests' setting: the application's theme on a controller of the test's own (the
  global one stays as the runner set it), 96 PPI and PixelSettings. }
procedure TViewTest.PrepareForPixels;
begin
  FCtrl := TTyStyleController.Create(nil);
  FCtrl.ThemeName := 'default';
  FCtrl.Mode := 'light';
  V.Controller := FCtrl;
  V.Font.PixelsPerInch := 96;   // CharRect answers in the geometry of the 96 PPI render
  V.ApplySettings(PixelSettings);
end;

function TViewTest.RenderPixels: TColorGrid;
var
  Bmp: TBitmap;
begin
  Bmp := Render(V, 400, 300, 96);
  try
    Result := Snapshot(Bmp);
  finally
    Bmp.Free;
  end;
end;

// characters on the first line of the first paragraph
function TViewTest.FirstLineLength: Integer;
begin
  Result := 1;
  while (Result < Doc.Length) and (V.CharRect(Result).Top = V.CharRect(0).Top) do
    Inc(Result);
end;

// the pixel in the middle of a character cell, one below the top of its line box
function AboveGlyph(const APx: TColorGrid; const ACell: TRect): TFPColor;
begin
  Result := APx[(ACell.Left + ACell.Right) div 2, ACell.Top + 1];
end;

procedure TViewTest.RendersInkInsideTheMargins;
var
  Bmp: TBitmap;
  Px: TColorGrid;
  X, Y: Integer;
  Ink: Boolean;
begin
  Bmp := Render(V, 400, 300, 96);
  try
    Px := Snapshot(Bmp);
  finally
    Bmp.Free;
  end;
  AssertTrue('the left margin is clean', SameRGB(Px[2, 150], Px[2, 2]));
  Ink := False;
  for Y := 24 to 276 do
    for X := 32 to 368 do
      if not SameRGB(Px[X, Y], Px[2, 2]) then
      begin
        Ink := True;
        Break;
      end;
  AssertTrue('text is drawn inside the margins', Ink);
  // nothing in the margins themselves
  for Y := 0 to 299 do
    for X := 0 to 399 do
      if (X < 32) or (X >= 368) or (Y < 24) or (Y >= 276) then
        if not SameRGB(Px[X, Y], Px[2, 2]) then
          Fail(Format('ink in the margin at (%d, %d)', [X, Y]));
end;

procedure TViewTest.EmptyViewRendersBackgroundOnly;
var
  E: TViewProbe;
  Bmp: TBitmap;
  Px: TColorGrid;
  X, Y: Integer;
begin
  E := TViewProbe.Create(nil);
  try
    E.SetBounds(0, 0, 400, 300);
    Bmp := Render(E, 400, 300, 96);
    try
      Px := Snapshot(Bmp);
    finally
      Bmp.Free;
    end;
  finally
    E.Free;
  end;
  AssertFalse('the background is painted', (Px[0, 0].Red shr 8 = $FF)
    and (Px[0, 0].Green shr 8 = 0) and (Px[0, 0].Blue shr 8 = $FF));
  for Y := 0 to 299 do
    for X := 0 to 399 do
      if not SameRGB(Px[X, Y], Px[0, 0]) then
        Fail(Format('pixel (%d, %d) differs from the background', [X, Y]));
end;

procedure TViewTest.PagingMovesAndNotifiesOnce;
begin
  V.NextPage;
  AssertTrue(V.Position > 0);  AssertEquals(1, FChanges);
  V.GotoStart;                 AssertEquals(0, V.Position);  AssertEquals(2, FChanges);
  V.PrevPage;                  AssertEquals(2, FChanges);    // already at the start
end;

procedure TViewTest.ProgressReachesOne;
begin
  V.GotoEnd;
  AssertEquals(1.0, V.Progress, 0.0001);
  V.GotoProgress(0.5);
  AssertTrue(Abs(V.Progress - 0.5) < 0.02);
end;

procedure TViewTest.BiggerFontKeepsThePlace;
var
  Before: Integer;
  S: TReaderSettings;
begin
  V.GotoPos(3000);  Before := V.Position;
  S := DefaultSettings;  S.FontSize := 28;  V.ApplySettings(S);
  AssertTrue(V.Position <= Before + 60);
  AssertTrue(V.Position >= Before - 60);
end;

procedure TViewTest.ResizeKeepsThePlace;
var
  Before: Integer;
begin
  V.GotoPos(3000);  Before := V.Position;
  V.SetBounds(0, 0, 250, 500);
  AssertTrue(Abs(V.Position - Before) <= 60);
end;

procedure TViewTest.ResizesKeepThePositionExactly;
var
  I, Before: Integer;
begin
  V.NextPage;  V.NextLine;
  Before := V.Position;
  AssertTrue(Before > 0);
  for I := 1 to 10 do
  begin
    V.SetBounds(0, 0, 400 - I * 17, 300 + I * 9);
    AssertEquals('position at step ' + IntToStr(I), Before, V.Position);
  end;
  V.SetBounds(0, 0, 400, 300);
  AssertEquals(Before, V.Position);
  AssertEquals('only the two moves were reported', 2, FChanges);
end;

procedure TViewTest.RenderingAtAnotherPPIKeepsThePosition;
var
  Before: Integer;
begin
  V.GotoPos(3001);
  Before := V.Position;
  AssertEquals(3001, Before);
  Render(V, 600, 450, 144).Free;
  Render(V, 400, 300, 96).Free;
  AssertEquals(Before, V.Position);
end;

procedure TViewTest.ReadingFontIsFoundUnderAnyOfItsNames;
var
  Name, Found: string;
  Installed: Boolean;
begin
  Found := PlatformReadingFont;
  AssertTrue('"' + Found + '" is listed', (Found = '') or (Screen.Fonts.IndexOf(Found) >= 0));
  Installed := False;
  for Name in PlatformReadingFontNames do
    if Screen.Fonts.IndexOf(Name) >= 0 then
      Installed := True;
  if Installed then
    AssertTrue('installed under one of its names, so found', Found <> '');
end;

{ The view has no key table of its own: the main window turns the keys pressed on the page into
  commands (its OnKeyDown; tested in test.mainform). The view claims the paging keys, whatever
  the modifiers, so they reach that table instead of moving the focus. }
procedure TViewTest.PageKeysAreLeftToTheForm;
const
  Claimed: array[0..8] of Word = (VK_UP, VK_DOWN, VK_LEFT, VK_RIGHT, VK_PRIOR, VK_NEXT,
    VK_HOME, VK_END, VK_SPACE);
  AltBit = $20000000;   // the Alt flag of a key message's KeyData
var
  Key: Word;
  I: Integer;
begin
  Key := VK_NEXT;  V.KeyDown(Key, []);
  AssertEquals('the view does not page by itself', 0, V.Position);
  AssertEquals('nor takes the key', VK_NEXT, Key);
  Key := VK_DOWN;  V.KeyDown(Key, [ssCtrl]);
  AssertEquals('nor with a modifier', 0, V.Position);
  for I := Low(Claimed) to High(Claimed) do
  begin
    AssertEquals('claims key ' + IntToStr(Claimed[I]), 1,
      V.Perform(CM_WANTSPECIALKEY, Claimed[I], 0));
    AssertEquals('claims key ' + IntToStr(Claimed[I]) + ' with Alt', 1,
      V.Perform(CM_WANTSPECIALKEY, Claimed[I], AltBit));
  end;
  AssertEquals('not a letter', 0, V.Perform(CM_WANTSPECIALKEY, VK_A, 0));
  AssertEquals('nor Tab: it moves the focus', 0, V.Perform(CM_WANTSPECIALKEY, VK_TAB, 0));
end;

procedure TViewTest.ZeroSizeDoesNotHang;
begin
  V.SetBounds(0, 0, 0, 0);
  V.NextPage;  V.PrevPage;      // returns
  V.SetBounds(0, 0, 3, 3);
  V.NextPage;
  AssertTrue(V.Position >= 0);
end;

procedure TViewTest.ClearingTheDocumentResets;
begin
  V.SetDoc(nil, 0);
  AssertFalse(V.HasDoc);  AssertEquals(0, V.Position);  AssertEquals(0, V.TextLength);
end;

procedure TViewTest.WritesLookSamples;
var
  Sample: TTextDoc;
  S: TTyReaderView;
  Ctrl: TTyStyleController;
  GlobalTheme, GlobalMode, Tile: string;
  Hit: UnicodeString;
  Look: TReaderSettings;

  procedure SaveAs(const AFile, AMode: string; AW, AH, APPI: Integer);
  var
    Bmp: TBitmap;
    Png: TPortableNetworkGraphic;
  begin
    Ctrl.Mode := AMode;
    S.SetBounds(0, 0, AW, AH);
    Bmp := Render(S, AW, AH, APPI);
    Png := TPortableNetworkGraphic.Create;
    try
      Png.Assign(Bmp);
      Png.SaveToFile(LookSampleDir + AFile);
    finally
      Png.Free;
      Bmp.Free;
    end;
  end;

  procedure Save(const AName, AMode: string; AW, AH, APPI: Integer);
  begin
    SaveAs(Format('%s-%s-%d.png', [AName, AMode, APPI]), AMode, AW, AH, APPI);
  end;

  { A 48 px square of faint paper grain with a slightly darker top and left edge, so the
    sample shows where one tile meets the next. }
  procedure WriteTile(const APath: string);
  var
    B: TBGRABitmap;
    X, Y, D: Integer;
  begin
    B := TBGRABitmap.Create(48, 48);
    try
      for Y := 0 to 47 do
        for X := 0 to 47 do
        begin
          D := ((X * 37 + Y * 91 + (X * Y) mod 13) mod 9) - 4;
          if (X = 0) or (Y = 0) then
            D := -10;
          B.SetPixel(X, Y, BGRA($EE + D, $E4 + D, $CC + D, 255));
        end;
      B.SaveToFileUTF8(APath);
    finally
      B.Free;
    end;
  end;

begin
  GlobalTheme := TyDefaultController.ThemeName;
  GlobalMode := TyDefaultController.Mode;
  Sample := TTextDoc.Create(UTF8Decode(SampleText));
  S := TTyReaderView.Create(nil);
  Ctrl := TTyStyleController.Create(nil);
  try
    // the theme the application uses, on a controller of the sample's own
    Ctrl.ThemeName := 'default';
    S.Controller := Ctrl;
    S.SetDoc(Sample, 0);
    Save('view', 'light', 800, 600, 96);
    Save('view', 'light', 1200, 900, 144);
    Save('view', 'dark', 800, 600, 96);
    Save('view', 'dark', 1200, 900, 144);
    // a hit that runs over a line end, as a search result shows it
    Hit := UTF8Decode('铜钱大小的深色圆斑');
    S.SetHighlight(Pos(Hit, Sample.Text) - 1, Length(Hit));
    Save('view-highlight', 'light', 800, 600, 96);
    Save('view-highlight', 'dark', 1200, 900, 144);
    // the reading schemes over the light theme: paper; night with the hit; a tiled picture
    S.SetHighlight(0, 0);
    Look := DefaultSettings;
    Look.ReadingScheme := 'paper';
    S.ApplySettings(Look);
    SaveAs('view-paper-96.png', 'light', 800, 600, 96);
    Look.ReadingScheme := 'night';
    S.ApplySettings(Look);
    S.SetHighlight(Pos(Hit, Sample.Text) - 1, Length(Hit));
    SaveAs('view-night-144.png', 'light', 1200, 900, 144);
    S.SetHighlight(0, 0);
    Tile := TempDir + 'tile.png';
    WriteTile(Tile);
    Look.ReadingScheme := 'custom';
    Look.SchemeBackColor := '#EEE4CC';
    Look.SchemeTextColor := '#3A3226';
    Look.BackgroundImage := Tile;
    Look.BackgroundMode := 'tile';
    S.ApplySettings(Look);
    SaveAs('view-image-tile-96.png', 'light', 800, 600, 96);
  finally
    S.Controller := nil;
    Ctrl.Free;
    S.Free;
    Sample.Free;
  end;
  AssertTrue(FileExists(LookSampleDir + 'view-light-96.png'));
  AssertTrue(FileExists(LookSampleDir + 'view-highlight-dark-144.png'));
  AssertTrue(FileExists(LookSampleDir + 'view-paper-96.png'));
  AssertTrue(FileExists(LookSampleDir + 'view-night-144.png'));
  AssertTrue(FileExists(LookSampleDir + 'view-image-tile-96.png'));
  AssertEquals('global ThemeName untouched', GlobalTheme, TyDefaultController.ThemeName);
  AssertEquals('global Mode untouched', GlobalMode, TyDefaultController.Mode);
end;

{ The paint time of one page of a big book, as phase 1's I7 asked. Per size the first
  render is the cold one (fonts and glyph caches fill); it is only recorded, labelled cold,
  and never asserted on. Then 20 pages are paged and painted untimed to warm up, and the
  render of the next page is the warm time: that one must stay at or below 2000 ms.
  Everything goes to paint-times.txt next to the look samples. }
procedure TViewTest.PaintTimeIsMeasured;
const
  cLimitMs = 2000;
  cWarmPages = 20;
var
  Path: string;
  Content: TBookContent;
  Big: TTextDoc;
  S: TTyReaderView;
  Ctrl: TTyStyleController;
  Times, Cold: array[0..1] of QWord;
  Sizes: array[0..1, 0..2] of Integer;
  I, Page: Integer;
  T0: QWord;
  Bmp: TBitmap;
  Report: TStringList;
begin
  Path := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim + 'gbk-10mb.txt';
  if not FileExists(Path) then
  begin
    WriteLn(#10'  [skipped] gbk-10mb.txt not found; run tools/make-fixtures.ps1');
    Exit;
  end;
  Sizes[0, 0] := 1908;  Sizes[0, 1] := 1000;  Sizes[0, 2] := 96;
  Sizes[1, 0] := 2548;  Sizes[1, 1] := 1360;  Sizes[1, 2] := 144;
  AssertTrue('loads', LoadBook(Path, beAuto, Content) = leNone);
  Big := TTextDoc.Create(Content.Text);
  S := TTyReaderView.Create(nil);
  Ctrl := TTyStyleController.Create(nil);
  Report := TStringList.Create;
  try
    Ctrl.ThemeName := 'default';
    S.Controller := Ctrl;
    for I := 0 to 1 do
    begin
      S.SetBounds(0, 0, Sizes[I, 0], Sizes[I, 1]);
      S.SetDoc(Big, 0);
      T0 := GetTickCount64;
      Bmp := Render(S, Sizes[I, 0], Sizes[I, 1], Sizes[I, 2]);
      Cold[I] := GetTickCount64 - T0;
      Bmp.Free;
      for Page := 1 to cWarmPages do
      begin
        S.NextPage;
        Bmp := Render(S, Sizes[I, 0], Sizes[I, 1], Sizes[I, 2]);
        Bmp.Free;
      end;
      S.NextPage;
      T0 := GetTickCount64;
      Bmp := Render(S, Sizes[I, 0], Sizes[I, 1], Sizes[I, 2]);
      Times[I] := GetTickCount64 - T0;
      Bmp.Free;
      Report.Add(Format('%d x %d at %d PPI: warm %d ms, cold (first render) %d ms',
        [Sizes[I, 0], Sizes[I, 1], Sizes[I, 2], Times[I], Cold[I]]));
    end;
    Report.SaveToFile(LookSampleDir + 'paint-times.txt');
    for I := 0 to 1 do
      AssertTrue(Report[I], Times[I] <= cLimitMs);
  finally
    S.Controller := nil;
    Ctrl.Free;
    S.Free;
    Report.Free;
    Big.Free;
  end;
end;

procedure TViewTest.LocalControllerDoesNotLeak;
var
  Ctrl: TTyStyleController;
  Before, Dark, After: TFPColor;

  function MarginPixel: TFPColor;
  var
    Bmp: TBitmap;
  begin
    Bmp := Render(V, 400, 300, 96);
    try
      Result := Snapshot(Bmp)[16, 150];   // centre of the left margin
    finally
      Bmp.Free;
    end;
  end;

begin
  Before := MarginPixel;
  Ctrl := TTyStyleController.Create(nil);
  try
    Ctrl.ThemeName := 'default';
    Ctrl.Mode := 'dark';
    V.Controller := Ctrl;
    Dark := MarginPixel;
  finally
    V.Controller := nil;
    Ctrl.Free;
  end;
  After := MarginPixel;
  AssertFalse('the local dark controller is used', SameRGB(Dark, Before));
  AssertTrue('the view is back on the global theme', SameRGB(After, Before));
end;

procedure TViewTest.CharRectFollowsTheLayout;
var
  First, Prev, Cell: TRect;
  W, P: Integer;
begin
  PrepareForPixels;
  First := V.CharRect(0);   // the first character of the book, after the paragraph's indent
  W := First.Right - First.Left;
  AssertTrue('the cell has a width', W > 0);
  // no letter spacing: a cell is one CJK width, the indent IndentChars of them
  AssertEquals('left margin + indent', DefaultSettings.MarginLeft + DefaultSettings.IndentChars * W,
    First.Left);
  AssertEquals('the first line box starts at the top margin', DefaultSettings.MarginTop, First.Top);
  AssertTrue('the cell is as tall as the line', First.Bottom > First.Top);
  Prev := First;
  for P := 1 to 10 do
  begin
    Cell := V.CharRect(P);
    AssertEquals(Format('left of %d', [P]), Prev.Right, Cell.Left);
    AssertEquals(Format('top of %d', [P]), First.Top, Cell.Top);
    AssertEquals(Format('bottom of %d', [P]), First.Bottom, Cell.Bottom);
    Prev := Cell;
  end;
  Cell := V.CharRect(FirstLineLength);
  AssertEquals('the second line starts at the margin', DefaultSettings.MarginLeft, Cell.Left);
  AssertEquals('the second line box follows the first', First.Bottom, Cell.Top);
  AssertTrue('a character on a later page has no cell', IsRectEmpty(V.CharRect(Doc.Length - 1)));
end;

procedure TViewTest.CharCellsCountLetterSpacingAndSurrogatePairs;
var
  D: TTextDoc;
  S: TReaderSettings;
  Plain, A, Pair, B: TRect;
begin
  PrepareForPixels;
  D := TTextDoc.Create(UnicodeString('中') + WideChar($D840) + WideChar($DC00) + UnicodeString('中'));
  try
    S := DefaultSettings;
    S.IndentChars := 0;
    V.ApplySettings(S);
    V.SetDoc(D, 0);
    Plain := V.CharRect(0);
    S.LetterSpacing := 3;
    V.ApplySettings(S);
    A := V.CharRect(0);
    Pair := V.CharRect(1);
    B := V.CharRect(3);
    AssertEquals('no indent', DefaultSettings.MarginLeft, A.Left);
    AssertEquals('letter spacing widens the cell', Plain.Right - Plain.Left + 3, A.Right - A.Left);
    AssertEquals('the pair follows', A.Right, Pair.Left);
    AssertTrue('both halves of the pair are one cell', EqualRect(Pair, V.CharRect(2)));
    AssertEquals('the next character follows the pair', Pair.Right, B.Left);
    AssertEquals('the same character, the same cell', A.Right - A.Left, B.Right - B.Left);
  finally
    V.SetDoc(nil, 0);
    D.Free;
  end;
end;

procedure TViewTest.HighlightPaintsBehindTheHit;
var
  Px: TColorGrid;
  Page: TFPColor;
begin
  PrepareForPixels;
  Px := RenderPixels;
  AssertTrue('nothing above the glyphs without a highlight',
    SameRGB(AboveGlyph(Px, V.CharRect(5)), Px[2, 2]));
  V.SetHighlight(4, 4);
  AssertEquals(4, V.HighlightPos);
  AssertEquals(4, V.HighlightLength);
  Px := RenderPixels;
  Page := Px[2, 2];   // the page background, in the margin
  AssertFalse('the hit is filled', SameRGB(AboveGlyph(Px, V.CharRect(5)), Page));
  AssertTrue('the rest of the line is not', SameRGB(AboveGlyph(Px, V.CharRect(12)), Page));
end;

procedure TViewTest.HighlightAcrossTwoLines;
var
  Px: TColorGrid;
  Page: TFPColor;
  L: Integer;
begin
  PrepareForPixels;
  L := FirstLineLength;
  V.SetHighlight(L - 2, 4);
  Px := RenderPixels;
  Page := Px[2, 2];
  AssertFalse('the end of the first line', SameRGB(AboveGlyph(Px, V.CharRect(L - 1)), Page));
  AssertFalse('the start of the second line', SameRGB(AboveGlyph(Px, V.CharRect(L)), Page));
  AssertTrue('before the hit', SameRGB(AboveGlyph(Px, V.CharRect(L - 4)), Page));
  AssertTrue('after the hit', SameRGB(AboveGlyph(Px, V.CharRect(L + 3)), Page));
end;

procedure TViewTest.HighlightOffScreenPaintsNothing;
var
  Plain, Lit: TColorGrid;
  X, Y: Integer;
begin
  PrepareForPixels;
  Plain := RenderPixels;
  V.SetHighlight(Doc.Length - 100, 5);
  AssertTrue('the hit is on a later page', IsRectEmpty(V.CharRect(Doc.Length - 100)));
  Lit := RenderPixels;
  for Y := 0 to 299 do
    for X := 0 to 399 do
      if not SameRGB(Plain[X, Y], Lit[X, Y]) then
        Fail(Format('pixel (%d, %d) changed', [X, Y]));
end;

procedure TViewTest.SetDocClearsTheHighlight;
begin
  V.SetHighlight(10, 3);
  AssertEquals(10, V.HighlightPos);
  AssertEquals(3, V.HighlightLength);
  V.SetDoc(Doc, 0);
  AssertEquals('SetDoc clears it', 0, V.HighlightLength);
  V.SetHighlight(10, 3);
  V.SetHighlight(10, 0);
  AssertEquals('a zero length clears it', 0, V.HighlightLength);
end;

{ The focused reading page shows no outline and no border (the TyMemo:focus ring is not wanted
  around the whole page), in the light and the dark mode. }
procedure TViewTest.FocusedPageHasNoRing;
var
  Ctrl: TTyStyleController;
  Mode: string;
  I: Integer;
  St: TTyStyleSet;
begin
  Ctrl := TTyStyleController.Create(nil);
  try
    Ctrl.ThemeName := 'default';
    for I := 0 to 1 do
    begin
      if I = 0 then Mode := 'light' else Mode := 'dark';
      Ctrl.Mode := Mode;
      St := Ctrl.Model.ResolveStyle('TyReaderView', '', [tysFocused]);
      AssertEquals(Mode + ': no outline', 0, St.OutlineWidth);
      AssertEquals(Mode + ': no border', 0, St.BorderWidth);
    end;
  finally
    Ctrl.Free;
  end;
end;

procedure TViewTest.ViewScrollPixelsMovesAndNotifies;
var
  N: Integer;
begin
  AssertFalse('the book is longer than a page', V.AtEnd);
  AssertTrue('moved', V.ScrollPixels(5));
  AssertEquals('notified once', 1, FChanges);
  N := 0;
  while V.ScrollPixels(10000) do
  begin
    Inc(N);
    AssertTrue('reaches the end', N < 1000);
  end;
  AssertEquals('every move notified', 1 + N, FChanges);
  AssertTrue(V.AtEnd);
  AssertFalse('no further', V.ScrollPixels(5));
  AssertEquals('not notified', 1 + N, FChanges);
end;

function RunOf(ACh: Word; ACount: Integer): UnicodeString;
begin
  Result := '';
  SetLength(Result, ACount);
  if ACount > 0 then
    FillWord(Result[1], ACount, ACh);
end;

{ One paragraph with no indent, so every line holds N characters: the page ends after its last
  line in full view; on the last page, at the end of the text. }
procedure TViewTest.PageEndIsAfterTheLastWholeLine;
var
  D: TTextDoc;
  S: TReaderSettings;
  N, TextBottom, PageEnd: Integer;
  Cell: TRect;
begin
  V.Font.PixelsPerInch := 96;
  S := DefaultSettings;
  S.IndentChars := 0;
  V.ApplySettings(S);
  N := FirstLineLength;
  TextBottom := V.Height - DefaultSettings.MarginBottom;
  D := TTextDoc.Create(RunOf($4E2D, 50 * N));
  try
    V.SetDoc(D, 0);
    PageEnd := V.PageEnd;
    AssertTrue('inside the book', (PageEnd > 0) and (PageEnd < D.Length));
    AssertEquals('whole lines', 0, PageEnd mod N);
    Cell := V.CharRect(PageEnd - 1);
    AssertTrue('the last character before it is in full view', Cell.Bottom <= TextBottom);
    Cell := V.CharRect(PageEnd);
    AssertTrue('the one at it is not', IsRectEmpty(Cell) or (Cell.Bottom > TextBottom));
    // a page on
    V.NextPage;
    AssertTrue(V.Position > 0);
    AssertEquals('whole lines again', 0, (V.PageEnd - V.Position) mod N);
    AssertTrue(V.PageEnd > V.Position);
    V.GotoEnd;
    AssertEquals('the last page ends at the end of the text', D.Length, V.PageEnd);
  finally
    V.SetDoc(nil, 0);
    D.Free;
  end;
  AssertEquals('no book', 0, V.PageEnd);
end;

{ The end reached by scrolling is where the last line's bottom is on the page's bottom edge. }
procedure TViewTest.AtEndFollowsTheOffset;
var
  N: Integer;
begin
  N := 0;
  while V.ScrollPixels(10000) do
  begin
    Inc(N);
    AssertTrue('reaches the end', N < 1000);
  end;
  AssertTrue('at the end', V.AtEnd);
  AssertTrue(V.ScrollPixels(-3));
  AssertFalse('the last line is 3 px below the page', V.AtEnd);
  AssertTrue(V.ScrollPixels(3));
  AssertTrue('back at the end', V.AtEnd);
end;

procedure TViewTest.PaperSchemePaintsItsColours;
var
  S: TReaderSettings;
  Px: TColorGrid;
  Cell: TRect;
begin
  PrepareForPixels;
  S := PixelSettings;
  S.ReadingScheme := 'paper';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('the margin is paper', 0, ChannelGap(Px[2, 2], PaperBack));
  AssertEquals('the far corner too', 0, ChannelGap(Px[399, 299], PaperBack));
  Cell := V.CharRect(5);
  AssertTrue(Format('a stroke in the paper ink (closest %d away)', [ClosestIn(Px, Cell, PaperInk)]),
    ClosestIn(Px, Cell, PaperInk) <= InkTolerance);
  AssertTrue('nearer the paper ink than the theme''s',
    ClosestIn(Px, Cell, PaperInk) < ClosestIn(Px, Cell, V.ThemeTextColor));
end;

procedure TViewTest.NightSchemeInLightTheme;
var
  S: TReaderSettings;
  Px: TColorGrid;
begin
  PrepareForPixels;
  Px := RenderPixels;
  AssertTrue('the light theme is not night', ChannelGap(Px[2, 2], NightBack) > 64);
  S := PixelSettings;
  S.ReadingScheme := 'night';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('the margin is night', 0, ChannelGap(Px[2, 2], NightBack));
  AssertEquals('the far corner too', 0, ChannelGap(Px[399, 299], NightBack));
  AssertTrue('a stroke in the night ink', ClosestIn(Px, V.CharRect(5), NightInk) <= InkTolerance);
end;

procedure TViewTest.CustomColours;
var
  S: TReaderSettings;
  Px: TColorGrid;
begin
  PrepareForPixels;
  S := PixelSettings;
  S.ReadingScheme := 'custom';
  S.SchemeBackColor := '#203040';
  S.SchemeTextColor := '#F0D890';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('the custom background', 0, ChannelGap(Px[2, 2], $203040));
  AssertTrue('a stroke in the custom ink', ClosestIn(Px, V.CharRect(5), $F0D890) <= InkTolerance);
  // the pair of colours is the 'custom' scheme's only: another scheme does not take it
  S.ReadingScheme := 'green';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertTrue('green is not the custom background', ChannelGap(Px[2, 2], $203040) > 64);
end;

{ A 4 x 4 picture, PicColor with a DotColor pixel at (1, 1), on a 400 x 300 page without a book
  (the picture alone). }
procedure TViewTest.ImageCentredStretchedTiled;
var
  S: TReaderSettings;
  Px: TColorGrid;
begin
  PrepareForPixels;
  V.SetDoc(nil, 0);
  S := PixelSettings;
  S.ReadingScheme := 'custom';
  S.SchemeBackColor := '#203040';
  S.BackgroundImage := TempDir + 'dot.png';
  WritePicture(S.BackgroundImage, 4, 4, PicColor, DotColor);
  S.BackgroundMode := 'center';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('centre: the picture in the middle', 0, ChannelGap(Px[200, 150], PicColor));
  AssertEquals('centre: at its own size, from (198, 148)', 0, ChannelGap(Px[199, 149], DotColor));
  AssertEquals('centre: the colour in the corner', 0, ChannelGap(Px[0, 0], $203040));
  AssertEquals('centre: next to the picture', 0, ChannelGap(Px[197, 150], $203040));
  S.BackgroundMode := 'stretch';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertTrue('stretch: the picture in the top left corner', ChannelGap(Px[0, 0], PicColor) <= 2);
  AssertTrue('stretch: and the bottom right', ChannelGap(Px[399, 299], PicColor) <= 2);
  S.BackgroundMode := 'tile';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertTrue('tile: (1, 1) and (5, 5) alike', SameRGB(Px[1, 1], Px[5, 5]));
  AssertEquals('tile: the dot, at its own size', 0, ChannelGap(Px[5, 5], DotColor));
  AssertEquals('tile: from the top left', 0, ChannelGap(Px[2, 2], PicColor));
  AssertEquals('tile: all over', 0, ChannelGap(Px[397, 297], DotColor));
end;

procedure TViewTest.MissingImageFallsBackToColour;
var
  S: TReaderSettings;
  Px: TColorGrid;
  Missing: string;
begin
  PrepareForPixels;
  S := PixelSettings;
  S.ReadingScheme := 'custom';
  S.SchemeBackColor := '#335577';
  S.BackgroundMode := 'stretch';
  Missing := TempDir + 'missing.png';
  S.BackgroundImage := Missing;
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('no file: the colour', 0, ChannelGap(Px[2, 2], $335577));
  // the file appears: it is not tried again for every frame, only once the settings apply
  WritePicture(Missing, 4, 4, PicColor, PicColor);
  Px := RenderPixels;
  AssertEquals('not tried again', 0, ChannelGap(Px[2, 2], $335577));
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('applied again: the file is read', 0, ChannelGap(Px[2, 2], PicColor));
  // a text file
  S.BackgroundImage := TempDir + 'notes.png';
  WriteText(S.BackgroundImage, 'not a picture');
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('text: the colour', 0, ChannelGap(Px[2, 2], $335577));
  // an empty file, and a folder
  S.BackgroundImage := TempDir + 'empty.jpg';
  WriteText(S.BackgroundImage, '');
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('empty: the colour', 0, ChannelGap(Px[2, 2], $335577));
  S.BackgroundImage := ExcludeTrailingPathDelimiter(TempDir);
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('a folder: the colour', 0, ChannelGap(Px[2, 2], $335577));
end;

procedure TViewTest.PathWithSpacesAndChinese;
var
  S: TReaderSettings;
  Px: TColorGrid;
  Dir: string;
begin
  PrepareForPixels;
  V.SetDoc(nil, 0);
  Dir := TempDir + UTF8Encode(UnicodeString('背景 图')) + PathDelim;
  AssertTrue(ForceDirectoriesUTF8(Dir));
  S := PixelSettings;
  S.ReadingScheme := 'custom';
  S.SchemeBackColor := '#203040';
  S.BackgroundImage := Dir + UTF8Encode(UnicodeString('纸.png'));
  S.BackgroundMode := 'stretch';
  WritePicture(S.BackgroundImage, 4, 4, PicColor, PicColor);
  AssertTrue('the picture is there', FileExistsUTF8(S.BackgroundImage));
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertEquals('drawn', 0, ChannelGap(Px[200, 150], PicColor));
  AssertEquals('drawn to the corner', 0, ChannelGap(Px[0, 0], PicColor));
end;

{ A 6000 x 4000 photo is read and made small once; the frames after the first only copy what
  was made. The times go to image-times.txt next to the look samples. }
procedure TViewTest.HugeImageIsScaledOnce;
const
  Frames = 10;
var
  S: TReaderSettings;
  T0, First, Rest: QWord;
  I: Integer;
  Report: TStringList;
begin
  PrepareForPixels;
  S := PixelSettings;
  S.ReadingScheme := 'custom';
  S.BackgroundImage := TempDir + 'huge.png';
  S.BackgroundMode := 'stretch';
  WritePicture(S.BackgroundImage, 6000, 4000, PicColor, DotColor);
  V.ApplySettings(S);
  T0 := GetTickCount64;
  Render(V, 400, 300, 96).Free;
  First := GetTickCount64 - T0;
  T0 := GetTickCount64;
  for I := 1 to Frames do
    Render(V, 400, 300, 96).Free;
  Rest := GetTickCount64 - T0;
  Report := TStringList.Create;
  try
    Report.Add(Format('6000 x 4000 picture, stretched on 400 x 300 at 96 PPI: first frame %d ms, ' +
      'then %.1f ms a frame (%d frames in %d ms)', [First, Rest / Frames, Frames, Rest]));
    Report.SaveToFile(LookSampleDir + 'image-times.txt');
  finally
    Report.Free;
  end;
  AssertEquals('the picture is drawn', 0, ChannelGap(RenderPixels[2, 2], PicColor));
  AssertTrue(Format('first %d ms, then %.1f ms a frame', [First, Rest / Frames]),
    Rest / Frames < First / 2);
end;

procedure TViewTest.HighlightTextUsesTheSelectionColour;
const
  SelBack = $FFF0B0;
  SelInk = $C00000;
var
  S: TReaderSettings;
  Px: TColorGrid;
begin
  PrepareForPixels;
  FCtrl.StyleOverride := 'TyTextSelection { background: #FFF0B0; color: #C00000; }';
  V.SetHighlight(4, 4);
  Px := RenderPixels;
  AssertEquals('the band is the selection''s', 0, ChannelGap(AboveGlyph(Px, V.CharRect(5)), SelBack));
  AssertTrue(Format('the hit in the selection''s ink (closest %d away)',
    [ClosestIn(Px, V.CharRect(5), SelInk)]), ClosestIn(Px, V.CharRect(5), SelInk) <= InkTolerance);
  AssertTrue('the last character of the hit too', ClosestIn(Px, V.CharRect(7), SelInk) <= InkTolerance);
  AssertTrue('the rest of the line in the theme''s ink',
    ClosestIn(Px, V.CharRect(12), V.ThemeTextColor) <= InkTolerance);
  AssertTrue('and nothing of the selection''s', ClosestIn(Px, V.CharRect(12), SelInk) > 64);
  AssertTrue('nor just before the hit', ClosestIn(Px, V.CharRect(3), SelInk) > 64);
  // a theme that gives the selection no colour: the hit in the body's ink, here the scheme's
  FCtrl.StyleOverride := '';
  S := PixelSettings;
  S.ReadingScheme := 'night';
  V.ApplySettings(S);
  Px := RenderPixels;
  AssertTrue('no selection ink: the scheme''s', ClosestIn(Px, V.CharRect(5), NightInk) <= InkTolerance);
end;

{ The scheme and the picture only repaint: the page stays where it is, to the pixel, and the
  pager keeps its layout. Every layout field lays out again. }
procedure TViewTest.ColourChangeDoesNotRelayout;
var
  S, Base: TReaderSettings;
  Before, Gen, Field: Integer;
  Cell: TRect;
begin
  PrepareForPixels;
  V.GotoPos(3000);
  AssertTrue(V.ScrollPixels(7));
  Before := V.Position;
  Cell := V.CharRect(Before);
  AssertEquals('the top line is cut by the offset', DefaultSettings.MarginTop - 7, Cell.Top);
  Gen := V.LayoutGeneration;
  S := PixelSettings;
  S.ReadingScheme := 'night';
  V.ApplySettings(S);
  AssertEquals('night: position', Before, V.Position);
  AssertTrue('night: the page did not move', EqualRect(Cell, V.CharRect(Before)));
  AssertEquals('night: no new layout', Gen, V.LayoutGeneration);
  S.ReadingScheme := 'custom';
  S.SchemeBackColor := '#101010';
  S.SchemeTextColor := '#EEEEEE';
  S.BackgroundImage := TempDir + 'none.png';
  S.BackgroundMode := 'tile';
  V.ApplySettings(S);
  Render(V, 400, 300, 96).Free;
  AssertEquals('custom: position', Before, V.Position);
  AssertTrue('custom: the page did not move', EqualRect(Cell, V.CharRect(Before)));
  AssertEquals('custom: no new layout', Gen, V.LayoutGeneration);
  Base := S;
  for Field := 0 to 9 do
  begin
    S := Base;
    case Field of
      0: S.FontName := 'Arial';
      1: S.FontSize := S.FontSize + 4;
      2: S.LineSpacingPct := S.LineSpacingPct - 20;
      3: S.ParaSpacing := S.ParaSpacing + 4;
      4: S.IndentChars := S.IndentChars - 1;
      5: S.LetterSpacing := S.LetterSpacing + 2;
      6: S.MarginLeft := S.MarginLeft + 10;
      7: S.MarginRight := S.MarginRight + 10;
      8: S.MarginTop := S.MarginTop + 10;
      9: S.MarginBottom := S.MarginBottom + 10;
    end;
    Gen := V.LayoutGeneration;
    V.ApplySettings(S);
    AssertTrue(Format('field %d lays out again', [Field]), V.LayoutGeneration > Gen);
    AssertEquals(Format('field %d keeps the place', [Field]), Before, V.Position);
    V.ApplySettings(Base);
  end;
end;

{ With letter spacing every glyph is drawn on its own; the glyph at position 5 must land in the
  cell CharRect gives it, after plain characters and after a surrogate pair. The ink of that
  glyph alone is what differs from the same line with an ideographic space in its place. }
procedure TViewTest.LetterSpacingPaintsWhereCharRectSays;
var
  S: TReaderSettings;

  procedure Check(const AWhat: string; const AHead: UnicodeString);
  var
    Lit, Blank: TTextDoc;
    A, B: TColorGrid;
    Cell: TRect;
    X, Y, Ink: Integer;
  begin
    AssertEquals(AWhat + ': five units before', 5, Length(AHead));
    Lit := TTextDoc.Create(AHead + UnicodeString('中'));
    Blank := TTextDoc.Create(AHead + UnicodeString('　'));
    try
      V.SetDoc(Blank, 0);
      B := RenderPixels;
      V.SetDoc(Lit, 0);
      A := RenderPixels;
      Cell := V.CharRect(5);
      AssertFalse(AWhat + ': on the page', IsRectEmpty(Cell));
      Ink := 0;
      for Y := 0 to 299 do
        for X := 0 to 399 do
          if not SameRGB(A[X, Y], B[X, Y]) then
          begin
            if not PtInRect(Cell, Point(X, Y)) then
              Fail(Format('%s: ink at (%d, %d), outside the cell %d..%d x %d..%d',
                [AWhat, X, Y, Cell.Left, Cell.Right, Cell.Top, Cell.Bottom]));
            Inc(Ink);
          end;
      AssertTrue(AWhat + ': the character is drawn', Ink > 0);
    finally
      V.SetDoc(nil, 0);
      Lit.Free;
      Blank.Free;
    end;
  end;

begin
  PrepareForPixels;
  S := PixelSettings;
  S.IndentChars := 0;
  S.LetterSpacing := 3;
  V.ApplySettings(S);
  Check('plain', UnicodeString('一二三四五'));
  Check('pair', UnicodeString('一') + WideChar($D840) + WideChar($DC00) + UnicodeString('三四'));
end;

procedure TViewTest.LineModeStepsByLines;
var
  Second: Integer;
begin
  V.ApplySettings(AutoSettings('line'));
  Second := FirstLineLength;   // where the second line starts
  V.StartAutoTurn;
  AssertTrue('running', V.AutoTurning);
  V.AutoTurnStep(1999);
  AssertEquals('1999 ms: not yet', 0, V.Position);
  AssertEquals('nothing reported', 0, FChanges);
  V.AutoTurnStep(1);
  AssertEquals('2000 ms: one line down', Second, V.Position);
  AssertEquals('reported once', 1, FChanges);
  AssertTrue('the move was the auto turn''s', V.LastMoveWasAuto);
end;

procedure TViewTest.PageModeStepsByPages;
var
  Next: Integer;
begin
  V.ApplySettings(AutoSettings('page'));
  V.NextPage;
  Next := V.Position;
  V.GotoStart;
  FChanges := 0;
  V.StartAutoTurn;
  V.AutoTurnStep(2500);
  V.AutoTurnStep(2499);
  AssertEquals('4999 ms: not yet', 0, V.Position);
  V.AutoTurnStep(1);
  AssertEquals('5000 ms: the next page', Next, V.Position);
  AssertEquals('reported once', 1, FChanges);
  AssertTrue('the move was the auto turn''s', V.LastMoveWasAuto);
  V.AutoTurnStep(5000);
  AssertTrue('and 5000 ms later the page after', V.Position > Next);
end;

{ 100 steps of 33 ms at 10 logical px a second: 33 device px at 96 PPI, 49.5 at 144. The second
  line is on the page before and after, and its top moves up by what was scrolled. }
procedure TViewTest.ScrollModeKeepsItsSpeed;

  procedure Check(APPI, AExpected: Integer);
  var
    I, P, Before, Moved: Integer;
  begin
    V.StopAutoTurn;
    V.Font.PixelsPerInch := APPI;
    V.GotoStart;
    P := FirstLineLength;
    Before := V.CharRect(P).Top;
    V.StartAutoTurn;
    for I := 1 to 100 do
      V.AutoTurnStep(33);
    AssertFalse(Format('%d PPI: the second line is still on the page', [APPI]),
      IsRectEmpty(V.CharRect(P)));
    Moved := Before - V.CharRect(P).Top;
    AssertTrue(Format('%d PPI: %d px in 3.3 s, %d expected', [APPI, Moved, AExpected]),
      Abs(Moved - AExpected) <= 1);
  end;

begin
  V.ApplySettings(AutoSettings('scroll'));
  Check(96, 33);
  Check(144, 49);
end;

{ From the last page but one every mode runs to the end of the book and stops there, saying so
  once; at the end it does not start. }
procedure TViewTest.StopsAtTheEnd;
const
  Modes: array[0..2] of string = ('line', 'page', 'scroll');
var
  Mode: string;
  N: Integer;
begin
  for Mode in Modes do
  begin
    V.ApplySettings(AutoSettings(Mode));
    V.GotoEnd;
    V.StartAutoTurn;
    AssertFalse(Mode + ': no start at the end', V.AutoTurning);
    V.PrevPage;
    AssertFalse(Mode + ': the last page but one', V.AtEnd);
    FStops := 0;
    V.StartAutoTurn;
    AssertTrue(Mode + ': running', V.AutoTurning);
    N := 0;
    while V.AutoTurning do
    begin
      V.AutoTurnStep(500);
      Inc(N);
      AssertTrue(Mode + ': stops', N < 10000);
    end;
    AssertTrue(Mode + ': at the end', V.AtEnd);
    AssertEquals(Mode + ': told once', 1, FStops);
    V.AutoTurnStep(10000);
    AssertEquals(Mode + ': not told again', 1, FStops);
  end;
end;

procedure TViewTest.MouseHoldPauses;
begin
  V.ApplySettings(AutoSettings('line'));
  V.StartAutoTurn;
  V.MouseDown(mbLeft, [ssLeft], 10, 10);
  V.AutoTurnStep(10000);
  AssertEquals('held: it waits', 0, V.Position);
  AssertTrue('held: still turning', V.AutoTurning);
  V.MouseDown(mbRight, [ssLeft, ssRight], 10, 10);
  V.MouseUp(mbLeft, [ssRight], 10, 10);
  V.AutoTurnStep(10000);
  AssertEquals('one button still held: it waits', 0, V.Position);
  V.MouseUp(mbRight, [], 10, 10);
  V.AutoTurnStep(2000);
  AssertTrue('released: it turns again', V.Position > 0);
end;

procedure TViewTest.PauseReasonsStack;
begin
  V.ApplySettings(AutoSettings('line'));
  V.StartAutoTurn;
  V.PauseAutoTurn(apMouse);
  V.PauseAutoTurn(apMinimized);
  V.ResumeAutoTurn(apMouse);
  V.AutoTurnStep(10000);
  AssertEquals('still minimized: it waits', 0, V.Position);
  AssertTrue('paused still counts as turning', V.AutoTurning);
  V.ResumeAutoTurn(apMinimized);
  V.AutoTurnStep(2000);
  AssertTrue('no reason left: it turns', V.Position > 0);
end;

{ A new book stops the auto turn without the end-of-book notice, and the old book, freed, is
  not touched again. }
procedure TViewTest.SetDocStopsSilently;
var
  Old: TTextDoc;
begin
  V.ApplySettings(AutoSettings('line'));
  V.StartAutoTurn;
  V.AutoTurnStep(2000);
  AssertTrue('turned a line', V.Position > 0);
  Old := Doc;
  Doc := TTextDoc.Create(CjkDoc);   // TearDown frees the book the view has
  V.SetDoc(Doc, 0);
  Old.Free;
  AssertFalse('stopped', V.AutoTurning);
  AssertEquals('not told: the end was not reached', 0, FStops);
  AssertFalse('opening a book is no auto move', V.LastMoveWasAuto);
  V.AutoTurnStep(10000);
  AssertEquals('stays where the new book opened', 0, V.Position);
  V.SetDoc(nil, 0);
  V.StartAutoTurn;
  AssertFalse('no book: no start', V.AutoTurning);
end;

procedure TViewTest.SpeedChangeAppliesAtOnce;
var
  S: TReaderSettings;
  P, Before: Integer;
begin
  V.Font.PixelsPerInch := 96;
  S := AutoSettings('scroll');
  V.ApplySettings(S);
  P := FirstLineLength;
  Before := V.CharRect(P).Top;
  V.StartAutoTurn;
  V.AutoTurnStep(1000);
  AssertEquals('10 px in the first second', 10, Before - V.CharRect(P).Top);
  S.AutoScrollSpeed := 25;
  V.ApplySettings(S);
  AssertTrue('still turning', V.AutoTurning);
  V.AutoTurnStep(1000);
  AssertEquals('25 px in the next', 35, Before - V.CharRect(P).Top);
end;

procedure TViewTest.UserMovesAreNotAuto;
begin
  V.ApplySettings(AutoSettings('line'));
  V.StartAutoTurn;
  V.AutoTurnStep(2000);
  AssertTrue('the auto turn''s line', V.LastMoveWasAuto);
  V.NextPage;
  AssertFalse('a page turned by the reader', V.LastMoveWasAuto);
  AssertTrue('the auto turn goes on', V.AutoTurning);
  V.AutoTurnStep(2000);
  AssertTrue('the auto turn''s line again', V.LastMoveWasAuto);
  V.ScrollPixels(3);
  AssertFalse('a scroll by the reader', V.LastMoveWasAuto);
end;

{ A frame that only moves the text by a pixel lays the kept layers down again instead of
  drawing the words: at most a third of a page's paint (a page turned and painted, as
  PaintTimeIsMeasured measures it, here averaged over 20 pages). One bitmap is painted on for
  every frame, so the times are the view's own. A stall of the system (single GDI calls of
  100-200 ms were seen while other programs ran) can spoil an average of 20 frames, so a
  measurement that misses is taken again, at most three times in all. Both times go to
  paint-times.txt. }
procedure TViewTest.ScrollFrameIsCheap;
const
  cFrames = 20;
  cAttempts = 3;
  cPrefix = 'smooth scroll ';
var
  Path, Line: string;
  Content: TBookContent;
  Big: TTyReaderView;
  Book: TTextDoc;
  Ctrl: TTyStyleController;
  Sizes: array[0..1, 0..2] of Integer;
  Page, Scroll: array[0..1] of Double;
  I, F, Builds, Attempt: Integer;
  T0: QWord;
  Bmp: TBitmap;
  Report, Old: TStringList;
begin
  Path := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim + 'gbk-10mb.txt';
  if not FileExists(Path) then
  begin
    WriteLn(#10'  [skipped] gbk-10mb.txt not found; run tools/make-fixtures.ps1');
    Exit;
  end;
  Sizes[0, 0] := 1908;  Sizes[0, 1] := 1000;  Sizes[0, 2] := 96;
  Sizes[1, 0] := 2548;  Sizes[1, 1] := 1360;  Sizes[1, 2] := 144;
  AssertTrue('loads', LoadBook(Path, beAuto, Content) = leNone);
  Book := TTextDoc.Create(Content.Text);
  Big := TTyReaderView.Create(nil);
  Ctrl := TTyStyleController.Create(nil);
  Report := TStringList.Create;
  Bmp := TBitmap.Create;
  try
    Ctrl.ThemeName := 'default';
    Big.Controller := Ctrl;
    Bmp.PixelFormat := pf24bit;
    for I := 0 to 1 do
    begin
      Bmp.SetSize(Sizes[I, 0], Sizes[I, 1]);
      Big.SetBounds(0, 0, Sizes[I, 0], Sizes[I, 1]);
      Big.Font.PixelsPerInch := Sizes[I, 2];   // the view scrolls at the PPI it is painted at
      Big.SetDoc(Book, 0);
      Big.GotoPos(Book.Length div 3);
      Big.RenderTo(Bmp.Canvas, Rect(0, 0, Sizes[I, 0], Sizes[I, 1]), Sizes[I, 2]);
      Attempt := 0;
      repeat
        Inc(Attempt);
        T0 := GetTickCount64;
        for F := 1 to cFrames do
        begin
          Big.NextPage;
          Big.RenderTo(Bmp.Canvas, Rect(0, 0, Sizes[I, 0], Sizes[I, 1]), Sizes[I, 2]);
        end;
        Page[I] := (GetTickCount64 - T0) / cFrames;
        Builds := Big.LinesPainted;
        T0 := GetTickCount64;
        for F := 1 to cFrames do
        begin
          AssertTrue('scrolled', Big.ScrollPixels(1));
          Big.RenderTo(Bmp.Canvas, Rect(0, 0, Sizes[I, 0], Sizes[I, 1]), Sizes[I, 2]);
        end;
        Scroll[I] := (GetTickCount64 - T0) / cFrames;
        AssertTrue(Format('%d lines painted for %d px', [Big.LinesPainted - Builds, cFrames]),
          Big.LinesPainted - Builds <= 2);
      until (Scroll[I] <= Page[I] / 3) or (Attempt = cAttempts);
      Report.Add(Format('%s%d x %d at %d PPI: %.1f ms a frame scrolled by a pixel, ' +
        '%.1f ms a page turned and painted (%d frames each; measurement %d of at most %d)',
        [cPrefix, Sizes[I, 0], Sizes[I, 1], Sizes[I, 2], Scroll[I], Page[I], cFrames, Attempt,
        cAttempts]));
    end;
    // after what PaintTimeIsMeasured wrote, without the lines of an earlier run of this test
    Old := TStringList.Create;
    try
      if FileExists(LookSampleDir + 'paint-times.txt') then
        Old.LoadFromFile(LookSampleDir + 'paint-times.txt');
      for F := Old.Count - 1 downto 0 do
        if Pos(cPrefix, Old[F]) = 1 then
          Old.Delete(F);
      for Line in Report do
        Old.Add(Line);
      Old.SaveToFile(LookSampleDir + 'paint-times.txt');
    finally
      Old.Free;
    end;
    for I := 0 to 1 do
      AssertTrue(Report[I], Scroll[I] <= Page[I] / 3);
  finally
    Big.Controller := nil;
    Ctrl.Free;
    Big.Free;
    Bmp.Free;
    Report.Free;
    Book.Free;
  end;
end;

{ A frame made from what is kept is the frame painted whole (PaintCache off), to one unit in a
  channel: on the theme with a highlight whose ink differs from the body's and on a dark scheme,
  the lines from the ring; on a striped picture with a highlight, the words laid on the kept
  background. With ClearType's subpixel text and with grey text. Each at a whole line, 3 px on,
  and a line on. The page is cut so that all but a pixel of the last line is on it, with the
  highlight running into that line. }
procedure TViewTest.CachedFrameEqualsFullRepaint;
var
  S, Base: TReaderSettings;
  Smoothing: Integer;
  Kind: string;

  function Snap: TColorGrid;
  var
    Bmp: TBitmap;
  begin
    Bmp := Render(V, V.Width, V.Height, 96);
    try
      Result := Snapshot(Bmp);
    finally
      Bmp.Free;
    end;
  end;

  { From GotoPos(500): the page made as tall as the bottom of its last whole line plus a line
    less a pixel; ALast is the last character of that whole line. }
  procedure CutThePage(out ALast: Integer);
  var
    P, LastBottom, LineH: Integer;
    R: TRect;
  begin
    V.SetBounds(0, 0, 400, 300);
    V.GotoPos(500);
    LastBottom := 0;
    LineH := 0;
    ALast := -1;
    for P := 500 to 900 do
    begin
      R := V.CharRect(P);
      if IsRectEmpty(R) or (R.Bottom > 300 - DefaultSettings.MarginBottom) then
        Continue;
      LineH := R.Bottom - R.Top;
      if R.Bottom >= LastBottom then
      begin
        LastBottom := R.Bottom;
        ALast := P;
      end;
    end;
    AssertTrue('a whole line found', ALast > 0);
    V.SetBounds(0, 0, 400, LastBottom + LineH - 1 + DefaultSettings.MarginBottom);
    AssertEquals('the same last whole line', LastBottom, V.CharRect(ALast).Bottom);
    AssertEquals('and the next one cut', LastBottom + LineH, V.CharRect(ALast + 1).Bottom);
  end;

  procedure Compare(const ACase: string);
  const
    Steps: array[0..2] of string = ('at a whole line', '3 px on', 'a line on');
  var
    Cached, Full: array[0..2] of TColorGrid;
    Painted, Last, I, Worst, X, Y: Integer;
  begin
    CutThePage(Last);
    V.SetHighlight(Last - 3, 30);
    Cached[0] := Snap;
    AssertTrue(V.ScrollPixels(3));
    Painted := V.LinesPainted;
    Cached[1] := Snap;
    AssertTrue(ACase + ': 3 px bring in a line at most', V.LinesPainted - Painted <= 2);
    V.NextLine;
    Cached[2] := Snap;
    // the same three frames painted whole
    V.PaintCache := False;
    V.GotoPos(500);
    Full[0] := Snap;
    V.ScrollPixels(3);
    Full[1] := Snap;
    V.NextLine;
    Full[2] := Snap;
    V.PaintCache := True;
    for I := 0 to 2 do
    begin
      Worst := WorstGap(Cached[I], Full[I], X, Y);
      AssertTrue(Format('%s, %s, %s: %d units apart at (%d, %d) of %d x %d', [ACase, Kind,
        Steps[I], Worst, X, Y, V.Width, V.Height]), Worst <= 1);
    end;
  end;

begin
  PrepareForPixels;
  Base := PixelSettings;
  Base.ParaSpacing := 0;
  try
    for Smoothing := 1 downto 0 do
    begin
      TyDesktopClearTypeForceForTest(Smoothing);
      if Smoothing = 1 then Kind := 'subpixel text' else Kind := 'grey text';
      FCtrl.StyleOverride := 'TyTextSelection { background: #2050C0; color: #FFFFFF; }';
      V.ApplySettings(Base);
      Compare('theme with a highlight');
      FCtrl.StyleOverride := '';
      S := Base;
      S.ReadingScheme := 'night';
      V.ApplySettings(S);
      Compare('night scheme');
      FCtrl.StyleOverride := 'TyTextSelection { background: #2050C0; color: #FFFFFF; }';
      S.ReadingScheme := 'custom';
      S.SchemeBackColor := '#203040';
      S.SchemeTextColor := '#302010';
      S.BackgroundImage := TempDir + 'stripes.png';
      S.BackgroundMode := 'tile';
      WriteStripes(S.BackgroundImage, 37, 23);
      V.ApplySettings(S);
      Compare('striped picture with a highlight');
      FCtrl.StyleOverride := '';
    end;
  finally
    TyDesktopClearTypeForceForTest(-1);
  end;
end;

{ Shortening the interval while turning pays what has gathered against the new interval once:
  40 s to 5 s after 35 s turns one page, not seven; the same for lines. }
procedure TViewTest.ShorterIntervalTurnsOnce;
var
  S: TReaderSettings;
begin
  S := AutoSettings('page');
  S.AutoPageSeconds := 40;
  V.ApplySettings(S);
  V.StartAutoTurn;
  V.AutoTurnStep(35000);
  AssertEquals('35 s of 40: not yet', 0, FChanges);
  S.AutoPageSeconds := 5;
  V.ApplySettings(S);
  V.AutoTurnStep(100);
  AssertEquals('one page at once, no more', 1, FChanges);
  V.StopAutoTurn;
  V.GotoStart;
  FChanges := 0;
  S := AutoSettings('line');
  S.AutoLineSeconds := 10;
  V.ApplySettings(S);
  V.StartAutoTurn;
  V.AutoTurnStep(9000);
  AssertEquals('9 s of 10: not yet', 0, FChanges);
  S.AutoLineSeconds := 1;
  V.ApplySettings(S);
  V.AutoTurnStep(100);
  AssertEquals('one line at once, no more', 1, FChanges);
  S.AutoLineSeconds := 2;   // 99 ms gathered since that line
  V.ApplySettings(S);
  V.AutoTurnStep(1900);
  AssertEquals('a longer interval keeps what has gathered', 1, FChanges);
  V.AutoTurnStep(1);
  AssertEquals('and turns when it is full', 2, FChanges);
end;

{ A button pressed on the page and never let go there (its release went to a window opened in
  the meantime) does not keep auto turning paused: starting finds no button held now, and so
  does the page losing the focus or the mouse. }
procedure TViewTest.ALostMouseUpDoesNotStopAutoTurning;
begin
  V.ApplySettings(AutoSettings('line'));
  V.MouseDown(mbLeft, [ssLeft], 10, 10);   // no MouseUp follows
  V.StartAutoTurn;
  V.AutoTurnStep(2000);
  AssertEquals('started: it turns', 1, FChanges);
  V.MouseDown(mbLeft, [ssLeft], 10, 10);
  V.AutoTurnStep(2000);
  AssertEquals('held: it waits', 1, FChanges);
  V.DoExit;
  V.AutoTurnStep(2000);
  AssertEquals('the page lost the focus: it turns', 2, FChanges);
  V.MouseDown(mbRight, [ssRight], 10, 10);
  V.AutoTurnStep(2000);
  AssertEquals('held again: it waits', 2, FChanges);
  V.CaptureChanged;
  V.AutoTurnStep(2000);
  AssertEquals('the mouse went elsewhere, no button down: it turns', 3, FChanges);
end;

{ A window edge dragged over a 3000 x 2000 stretched picture, through the live path: every
  frame takes the quick stretch and stays under two ticks (31 ms); 200 ms after the last size
  the filtered picture is made; a size whose filtered picture is kept, and a new colour, take no
  resample and stay under two ticks too. A frame over that is tried once or twice more with the
  same work (the next size, the other kept size, another colour): stalls of the system of
  100-200 ms in a single GDI call were seen while other programs ran, and do not repeat. }
procedure TViewTest.StretchedPictureFollowsResizesSmoothly;
const
  Frames = 20;
  Tries = 3;
var
  S: TReaderSettings;
  Bmp: TBitmap;
  I, Step, Try_, Retried, W, H, KeptW, KeptH: Integer;
  T0, Ms, Total, Worst, Slowest: QWord;
  Report: TStringList;

  function Frame(AW, AH: Integer): QWord;
  begin
    V.SetBounds(0, 0, AW, AH);
    WaitForTick;
    Result := GetTickCount64;
    V.PaintFrame(Bmp.Canvas, Rect(0, 0, AW, AH), 96);
    Result := GetTickCount64 - Result;
  end;

begin
  PrepareForPixels;
  S := PixelSettings;
  S.ReadingScheme := 'custom';
  S.SchemeBackColor := '#203040';
  S.BackgroundImage := TempDir + 'photo.png';
  S.BackgroundMode := 'stretch';
  WritePicture(S.BackgroundImage, 3000, 2000, PicColor, DotColor);
  V.ApplySettings(S);
  Bmp := TBitmap.Create;
  Report := TStringList.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(2100, 1100);
    V.SetBounds(0, 0, 1900, 1000);
    T0 := GetTickCount64;
    V.RenderTo(Bmp.Canvas, Rect(0, 0, 1900, 1000), 96);
    T0 := GetTickCount64 - T0;
    AssertTrue('offscreen: filtered at once', V.DrawnPictureQuality = pqFine);
    Report.Add(Format('3000 x 2000 picture stretched, with the book: first frame (read and ' +
      'filtered) %d ms', [T0]));
    Total := 0;
    Worst := 0;
    Slowest := 0;
    Retried := 0;
    Step := 0;
    W := 0;
    H := 0;
    Ms := 0;
    for I := 1 to Frames do
    begin
      Try_ := 0;
      repeat
        Inc(Try_);
        Inc(Step);   // every try a size not seen before
        W := 1900 + 7 * Step;
        H := 1000 + 3 * (Step mod 4);
        Ms := Frame(W, H);
        Slowest := Max(Slowest, Ms);
        AssertTrue(Format('frame %d (%d x %d): the quick stretch', [I, W, H]),
          V.DrawnPictureQuality = pqFast);
      until (Ms < 30) or (Try_ = Tries);
      if Try_ > 1 then
        Inc(Retried);
      Inc(Total, Ms);
      Worst := Max(Worst, Ms);
      AssertTrue(Format('frame %d (%d x %d) took %d ms, %d times running', [I, W, H, Ms, Try_]),
        Ms < 30);
    end;
    Report.Add(Format('resizing: %d frames at new sizes, each timed from a tick: the slowest ' +
      '%d ms (%d ms all told, in whole ticks); %d tried again, the slowest try %d ms',
      [Frames, Worst, Total, Retried, Slowest]));
    // the same again timed as one block, for an average not rounded to ticks
    T0 := GetTickCount64;
    for I := 1 to Frames do
    begin
      W := 2090 - 5 * I;
      H := 1000 + 2 * (I mod 3);
      V.SetBounds(0, 0, W, H);
      V.PaintFrame(Bmp.Canvas, Rect(0, 0, W, H), 96);
      AssertTrue('the quick stretch again', V.DrawnPictureQuality = pqFast);
    end;
    T0 := GetTickCount64 - T0;
    Report.Add(Format('resizing: %d more frames in %d ms, %.1f ms a frame (pager laid out ' +
      'again and text drawn in every one)', [Frames, T0, T0 / Frames]));
    T0 := GetTickCount64;
    V.SettleBackground;   // the settle timer's work, 200 ms after the last size change
    T0 := GetTickCount64 - T0;
    Ms := Frame(W, H);
    AssertTrue('settled: the filtered picture', V.DrawnPictureQuality = pqFine);
    Report.Add(Format('settled: filtered in %d ms, then a frame in %d ms', [T0, Ms]));
    // the size before and the settled one both have their filtered picture kept
    KeptW := W;
    KeptH := H;
    Try_ := 0;
    repeat
      Inc(Try_);
      if Odd(Try_) then
        Ms := Frame(1900, 1000)
      else
        Ms := Frame(KeptW, KeptH);
      AssertTrue('a kept size: its filtered picture', V.DrawnPictureQuality = pqFine);
    until (Ms < 30) or (Try_ = Tries);
    AssertTrue(Format('a kept size took %d ms, %d times running', [Ms, Try_]), Ms < 30);
    Report.Add(Format('back to a size whose picture is kept: %d ms (try %d)', [Ms, Try_]));
    Try_ := 0;
    repeat
      Inc(Try_);
      S.SchemeBackColor := Format('#4050%.2X', [$60 + Try_]);
      V.ApplySettings(S);
      Ms := Frame(1900, 1000);
      AssertTrue('a new colour: still filtered', V.DrawnPictureQuality = pqFine);
    until (Ms < 30) or (Try_ = Tries);
    AssertTrue(Format('a new colour took %d ms, %d times running', [Ms, Try_]), Ms < 30);
    Report.Add(Format('a new colour on the kept picture: %d ms (try %d)', [Ms, Try_]));
    Report.SaveToFile(LookSampleDir + 'resize-times.txt');
  finally
    Report.Free;
    Bmp.Free;
  end;
end;

{ --- gliding --- }

{ A move is made at once; the picture follows it, frame by frame, and arrives. }
procedure TViewTest.ThePictureGlidesToThePlace;
var
  Mark, Before, Goal, N: Integer;
begin
  V.Font.PixelsPerInch := 96;
  V.GlideAlways := True;
  V.GotoPos(500);
  while V.Gliding do
    V.StepFrame(0.03);
  Mark := V.Position + 60;
  Before := V.CharRect(Mark).Top;
  FChanges := 0;
  V.NextLine;
  AssertEquals('told once, at once', 1, FChanges);
  AssertTrue('the place is there', V.Position > 500 - 60);
  AssertTrue(V.Gliding);
  AssertEquals('the picture is not', Before, V.CharRect(Mark).Top);
  Goal := V.Position;
  N := 0;
  while V.Gliding do
  begin
    V.StepFrame(0.03);
    AssertTrue('upwards, never back', V.CharRect(Mark).Top <= Before);
    Before := V.CharRect(Mark).Top;
    Inc(N);
    AssertTrue('it arrives', N < 60);
  end;
  AssertEquals('the place did not change on the way', Goal, V.Position);
  AssertEquals('nor was it told again', 1, FChanges);
  AssertEquals('the top line at the top', DefaultSettings.MarginTop, V.CharRect(Goal).Top);
end;

procedure TViewTest.FarMovesAndThumbsDoNotGlide;
begin
  V.GlideAlways := True;
  V.GotoEnd;
  AssertFalse('the end of the book is too far to glide to', V.Gliding);
  V.GotoStart;
  AssertFalse(V.Gliding);
  V.NextPage;
  AssertTrue('a page is not', V.Gliding);
  V.GotoProgress(0.01);
  AssertFalse('a thumb has the page under it', V.Gliding);
  V.GlideAlways := False;
  V.NextPage;
  AssertFalse('no window on screen: at once', V.Gliding);
end;

procedure TViewTest.PagesAddUpWhileGliding;
var
  Expected, N: Integer;
begin
  V.GotoPos(500);
  V.NextPage;
  V.NextPage;
  V.NextPage;
  V.PrevPage;
  Expected := V.Position;
  V.GotoPos(500);
  V.GlideAlways := True;
  V.NextPage;
  V.StepFrame(0.03);
  V.NextPage;
  V.NextPage;
  V.StepFrame(0.03);
  V.PrevPage;
  AssertEquals('as without gliding', Expected, V.Position);
  N := 0;
  while V.Gliding do
  begin
    V.StepFrame(0.03);
    Inc(N);
    AssertTrue(N < 60);
  end;
  AssertEquals(Expected, V.Position);
end;

{ Whatever way the page went, a frame from what is kept is the frame painted whole there: two
  views do the same things, one of them keeping nothing. Lines and paragraph gaps come in at the
  foot and at the top, marks come and go, the page jumps, the ring goes round many times. On one
  colour and over a picture. }
procedure TViewTest.ScrolledFramesEqualWholeOnes;
const
  // lines, pages, paragraphs, px, marks, a jump, the ends
  Walk: string = 'dddud+++-+PdnSu--p-ppd+sG+-uuuM++E--u+B+d';
var
  Whole: TViewProbe;
  S: TReaderSettings;
  Case_: Integer;

  procedure Act(AView: TTyReaderView; AStep: Char);
  begin
    case AStep of
      'd': AView.NextLine;
      'u': AView.PrevLine;
      'P': AView.NextPage;
      'p': AView.PrevPage;
      'n': AView.NextParagraph;
      '+': AView.ScrollPixels(7);
      '-': AView.ScrollPixels(-11);
      'S': AView.SetHighlight(AView.Position + 20, 90);
      's': AView.SetHighlight(0, 0);
      'M': AView.SelectAll;
      'G': AView.GotoPos(AView.TextLength div 2);
      'E': AView.GotoEnd;
      'B': AView.GotoStart;
    end;
  end;

  function Snap(AView: TTyReaderView): TColorGrid;
  var
    Bmp: TBitmap;
  begin
    Bmp := Render(AView, AView.Width, AView.Height, 96);
    try
      Result := Snapshot(Bmp);
    finally
      Bmp.Free;
    end;
  end;

  procedure Check(const AWhat: string);
  var
    Worst, X, Y: Integer;
  begin
    Worst := WorstGap(Snap(V), Snap(Whole), X, Y);
    AssertTrue(Format('%s: %d units apart at (%d, %d)', [AWhat, Worst, X, Y]), Worst <= 1);
  end;

var
  I, N: Integer;
begin
  PrepareForPixels;
  Whole := TViewProbe.Create(nil);
  try
    Whole.SetBounds(0, 0, 400, 300);
    Whole.Controller := FCtrl;
    Whole.Font.PixelsPerInch := 96;
    Whole.PaintCache := False;
    Whole.SetDoc(Doc, 0);
    for Case_ := 0 to 1 do
    begin
      S := DefaultSettings;
      if Case_ = 1 then
      begin
        S.ReadingScheme := 'custom';
        S.SchemeBackColor := '#F0E8D8';
        S.SchemeTextColor := '#202830';
        S.BackgroundImage := TempDir + 'walk.png';
        S.BackgroundMode := 'tile';
        WriteStripes(S.BackgroundImage, 37, 23);
      end;
      V.ApplySettings(S);
      Whole.ApplySettings(S);
      V.GotoStart;
      Whole.GotoStart;
      V.ClearSelection;
      Whole.ClearSelection;
      for I := 1 to Length(Walk) do
      begin
        Act(V, Walk[I]);
        Act(Whole, Walk[I]);
        Check(Format('case %d, step %d (%s)', [Case_, I, Walk[I]]));
      end;
      // between two places too
      V.GlideAlways := True;
      Whole.GlideAlways := True;
      V.NextPage;
      Whole.NextPage;
      N := 0;
      while V.Gliding do
      begin
        V.StepFrame(0.03);
        Whole.StepFrame(0.03);
        Inc(N);
        Check(Format('case %d, frame %d of a page', [Case_, N]));
      end;
      AssertTrue('there were frames', N > 5);
      V.GlideAlways := False;
      Whole.GlideAlways := False;
    end;
  finally
    Whole.Controller := nil;
    Whole.Free;
  end;
end;

procedure TViewTest.OnlyLinesThatComeInArePainted;
var
  Painted, I, First: Integer;
begin
  PrepareForPixels;
  RenderPixels;
  RenderPixels;
  Painted := V.LinesPainted;
  RenderPixels;
  AssertEquals('the page as it was', Painted, V.LinesPainted);
  for I := 1 to 10 do
  begin
    V.NextLine;
    RenderPixels;
  end;
  AssertTrue(Format('%d lines for ten', [V.LinesPainted - Painted]),
    V.LinesPainted - Painted <= 11);
  for I := 1 to 3 do
  begin
    V.PrevLine;
    RenderPixels;
  end;
  AssertTrue('three back that are still kept', V.LinesPainted - Painted <= 14);
  Painted := V.LinesPainted;
  First := V.Position;
  V.SetHighlight(First + 1, 2);
  RenderPixels;
  AssertEquals('a mark repaints its line', Painted + 1, V.LinesPainted);
  V.SetHighlight(0, 0);
  RenderPixels;
  AssertEquals(Painted + 2, V.LinesPainted);
end;

{ A notch is WheelLines lines; half a notch half of them, to the pixel. }
procedure TViewTest.TheWheelMovesByPixels;
var
  Mark, Before, LineH, I: Integer;
begin
  V.Font.PixelsPerInch := 96;
  V.GotoPos(500);
  Mark := V.Position + 60;
  LineH := V.CharRect(Mark).Bottom - V.CharRect(Mark).Top;
  Before := V.CharRect(Mark).Top;
  AssertTrue(V.DoMouseWheel([], -120, Point(10, 10)));
  AssertEquals(DefaultSettings.WheelLines * LineH, Before - V.CharRect(Mark).Top);
  V.DoMouseWheel([], 120, Point(10, 10));
  AssertEquals('and back', Before, V.CharRect(Mark).Top);
  for I := 1 to 40 do
    V.DoMouseWheel([], -3, Point(10, 10));
  AssertEquals('small steps add up', DefaultSettings.WheelLines * LineH,
    Before - V.CharRect(Mark).Top);
end;

{ Frames move the page 32 times a second; the rest of the window hears of it four times. }
procedure TViewTest.AutoScrollFramesTellNowAndThen;
var
  S: TReaderSettings;
  I, Mark, Before: Integer;
begin
  V.Font.PixelsPerInch := 96;
  S := AutoSettings('scroll');
  S.AutoScrollSpeed := 60;
  V.ApplySettings(S);
  Mark := FirstLineLength;
  Before := V.CharRect(Mark).Top;
  FChanges := 0;
  V.StartAutoTurn;
  for I := 1 to 32 do
    V.StepFrame(1 / 32);
  AssertTrue(Format('told %d times in a second', [FChanges]), (FChanges >= 3) and (FChanges <= 5));
  AssertTrue('the moves are its own', V.LastMoveWasAuto);
  AssertTrue('60 px in the second', Abs(Before - V.CharRect(Mark).Top - 60) <= 1);
  V.StepFrame(5);
  AssertTrue('a stall is not made up for', Before - V.CharRect(Mark).Top < 70);
end;

procedure TViewTest.AutoScrollStopsBetweenPixels;
var
  I: Integer;
  Moving, AtRest: TColorGrid;
  X, Y: Integer;
begin
  PrepareForPixels;
  V.ApplySettings(AutoSettings('scroll'));
  RenderPixels;
  RenderPixels;
  V.StartAutoTurn;
  for I := 1 to 5 do
    V.StepFrame(0.01);   // half a pixel
  Moving := RenderPixels;
  V.StopAutoTurn;
  AtRest := RenderPixels;
  AssertTrue('between two pixels while it moves', WorstGap(Moving, AtRest, X, Y) > 20);
  V.GotoStart;
  AssertEquals('sharp at rest', 0, WorstGap(RenderPixels, AtRest, X, Y));
end;

{ --- marking text --- }

procedure TViewTest.DraggingMarksText;
var
  A, B: TRect;
begin
  V.Font.PixelsPerInch := 96;
  A := V.CharRect(3);
  B := V.CharRect(8);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  AssertFalse('a press marks nothing', V.HasSelection);
  V.MouseMove([ssLeft], A.Left + 4, A.Top + 5);
  AssertFalse('nor does a hand that shakes', V.HasSelection);
  V.MouseMove([ssLeft], B.Right - 1, B.Top + 4);
  AssertEquals(3, V.SelectionStart);
  AssertEquals(9, V.SelectionEnd);
  AssertEquals(UTF8Encode(Copy(Doc.Text, 4, 6)), UTF8Encode(V.SelectedText));
  // back past where it began, onto the same spot, and let go
  V.MouseMove([ssLeft], V.CharRect(0).Left - 5, A.Top + 4);
  AssertEquals(0, V.SelectionStart);
  AssertEquals(3, V.SelectionEnd);
  V.MouseUp(mbLeft, [], 0, 0);
  V.MouseMove([], B.Right, B.Top);
  AssertEquals('released: the mark stays', 3, V.SelectionEnd);
  AssertEquals('marking is no move', 0, FChanges);
end;

procedure TViewTest.ClicksMarkPhrasesAndParagraphs;
var
  A: TRect;
  D: TTextDoc;
begin
  V.Font.PixelsPerInch := 96;
  D := TTextDoc.Create('雨下了一夜，没有停。'#10'天亮了。');
  try
    V.SetDoc(D, 0);
    A := V.CharRect(2);
    V.MouseDown(mbLeft, [ssLeft, ssDouble], A.Left + 1, A.Top + 4);
    V.MouseUp(mbLeft, [], A.Left + 1, A.Top + 4);
    AssertEquals('雨下了一夜', UTF8Encode(V.SelectedText));
    V.MouseDown(mbLeft, [ssLeft, ssTriple], A.Left + 1, A.Top + 4);
    V.MouseUp(mbLeft, [], A.Left + 1, A.Top + 4);
    AssertEquals('雨下了一夜，没有停。', UTF8Encode(V.SelectedText));
    AssertTrue('the LCL sends them', V.ControlStyle * [csDoubleClicks, csTripleClicks]
      = [csDoubleClicks, csTripleClicks]);
    V.MarksByClicks := False;
    V.MouseDown(mbLeft, [ssLeft, ssDouble], A.Left + 1, A.Top + 4);
    V.MouseUp(mbLeft, [], A.Left + 1, A.Top + 4);
    AssertFalse('where a click turns the page', V.HasSelection);
  finally
    V.SetDoc(nil, 0);
    D.Free;
  end;
end;

procedure TViewTest.ShiftClickExtends;
var
  A, B: TRect;
begin
  V.Font.PixelsPerInch := 96;
  A := V.CharRect(5);
  B := V.CharRect(FirstLineLength + 4);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  V.MouseUp(mbLeft, [], A.Left + 1, A.Top + 4);
  V.MouseDown(mbLeft, [ssLeft, ssShift], B.Left + 1, B.Top + 4);
  V.MouseUp(mbLeft, [ssShift], B.Left + 1, B.Top + 4);
  AssertEquals(5, V.SelectionStart);
  AssertEquals('on the next line', FirstLineLength + 4, V.SelectionEnd);
end;

procedure TViewTest.PressesLetGoOfTheMark;
var
  A: TRect;
begin
  V.Font.PixelsPerInch := 96;
  V.SelectAll;
  AssertEquals(Doc.Length, V.SelectionEnd);
  A := V.CharRect(4);
  V.MouseDown(mbRight, [ssRight], A.Left + 1, A.Top + 4);
  V.MouseUp(mbRight, [], A.Left + 1, A.Top + 4);
  AssertTrue('the menu is about the mark', V.HasSelection);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  V.MouseUp(mbLeft, [], A.Left + 1, A.Top + 4);
  AssertFalse(V.HasSelection);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  V.MouseMove([ssLeft], A.Left + 60, A.Top + 4);
  V.MouseUp(mbLeft, [], A.Left + 60, A.Top + 4);
  AssertTrue(V.HasSelection);
  A := V.CharRect(FirstLineLength + 6);
  V.MouseDown(mbRight, [ssRight], A.Left + 1, A.Top + 4);
  V.MouseUp(mbRight, [], A.Left + 1, A.Top + 4);
  AssertFalse('a right press elsewhere', V.HasSelection);
end;

procedure TViewTest.DraggingPastTheEdgeScrolls;
var
  A: TRect;
  I, Last, Place: Integer;
begin
  V.Font.PixelsPerInch := 96;
  A := V.CharRect(4);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  V.MouseMove([ssLeft], A.Left + 40, V.Height + 20);
  Last := V.SelectionEnd;
  for I := 1 to 20 do
    V.StepFrame(0.05);
  AssertTrue('the page went on', V.Position > 0);
  AssertTrue('and the mark with it', V.SelectionEnd > Last);
  AssertEquals(4, V.SelectionStart);
  V.MouseMove([ssLeft], A.Left + 40, V.Height div 2);
  Place := V.Position;
  for I := 1 to 20 do
    V.StepFrame(0.05);
  AssertEquals('back on the page: it stays', Place, V.Position);
  V.MouseMove([ssLeft], A.Left + 40, -30);
  for I := 1 to 60 do
    V.StepFrame(0.05);
  AssertEquals('and up to the start', 0, V.Position);
  // the release went to another window
  V.MouseMove([ssLeft], A.Left + 40, V.Height + 20);
  V.MouseMove([], A.Left + 40, V.Height + 20);
  V.StepFrame(0.05);
  Place := V.Position;
  V.StepFrame(0.05);
  AssertEquals(Place, V.Position);
end;

{ What is marked is painted as the theme's text selection, whether or not the search has marked
  some of it too. }
procedure TViewTest.MarksArePaintedAndCopied;
var
  Px: TColorGrid;
  Fill: TFPColor;
  A, B: TRect;
begin
  PrepareForPixels;
  A := V.CharRect(3);
  B := V.CharRect(8);
  V.SetHighlight(6, 5);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  V.MouseMove([ssLeft], B.Right - 1, B.Top + 4);
  V.MouseUp(mbLeft, [], B.Right - 1, B.Top + 4);
  Px := RenderPixels;
  Fill := AboveGlyph(Px, V.CharRect(3));
  AssertFalse('not the page''s colour', Fill = AboveGlyph(Px, V.CharRect(1)));
  AssertTrue('the last one marked', Fill = AboveGlyph(Px, V.CharRect(8)));
  AssertTrue('the search''s goes on', Fill = AboveGlyph(Px, V.CharRect(10)));
  AssertFalse('and ends', Fill = AboveGlyph(Px, V.CharRect(11)));
  AssertEquals(6, Length(V.SelectedText));
end;

procedure TViewTest.ABookChangeLetsGoOfTheMark;
begin
  V.SelectAll;
  V.SetDoc(Doc, 0);
  AssertFalse(V.HasSelection);
  AssertEquals('', UTF8Encode(V.SelectedText));
  V.SetDoc(nil, 0);
  V.SelectAll;
  AssertFalse(V.HasSelection);
  V.MouseDown(mbLeft, [ssLeft], 10, 10);
  V.MouseMove([ssLeft], 50, 50);
  V.MouseUp(mbLeft, [], 50, 50);
  AssertFalse('no book, nothing to mark', V.HasSelection);
end;

{ Alt+Tab with the button held past the edge: the release never comes, and the book must not
  scroll on by itself. }
procedure TViewTest.LosingTheMouseStopsTheEdgeScroll;
var
  A: TRect;
  Way, I, Place: Integer;
begin
  V.Font.PixelsPerInch := 96;
  for Way := 0 to 2 do
  begin
    V.GotoStart;
    A := V.CharRect(4);
    V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
    V.MouseMove([ssLeft], A.Left + 40, V.Height + 20);
    for I := 1 to 10 do
      V.StepFrame(0.05);
    AssertTrue('it scrolled', V.Position > 0);
    case Way of
      0: V.CaptureChanged;
      1: V.DoExit;
      2: begin
           Application.IntfAppActivate;
           Application.IntfAppDeactivate;
         end;
    end;
    Place := V.Position;
    for I := 1 to 40 do
      V.StepFrame(0.05);
    AssertEquals(Format('way %d: it stays', [Way]), Place, V.Position);
    AssertTrue('what was marked stays marked', V.HasSelection);
  end;
end;

{ Esc, or a right press beside the mark, with the left button still down. }
procedure TViewTest.LettingGoOfTheMarkEndsTheDrag;
var
  A: TRect;
  I, Place: Integer;
begin
  V.Font.PixelsPerInch := 96;
  A := V.CharRect(4);
  V.MouseDown(mbLeft, [ssLeft], A.Left + 1, A.Top + 4);
  V.MouseMove([ssLeft], A.Left + 40, V.Height + 20);
  V.StepFrame(0.05);
  AssertTrue(V.HasSelection);
  V.ClearSelection;
  Place := V.Position;
  for I := 1 to 10 do
    V.StepFrame(0.05);
  V.MouseMove([ssLeft], A.Left + 80, A.Top + 4);
  AssertFalse('it does not come back', V.HasSelection);
  AssertEquals('nor does the page go on', Place, V.Position);
end;

{ A frame tells of its move only four times a second; whatever ends the moving tells the rest. }
procedure TViewTest.HeldBackMovesAreToldInTime;
var
  S: TReaderSettings;
  Way, I, Place: Integer;
begin
  V.Font.PixelsPerInch := 96;
  S := AutoSettings('scroll');
  S.AutoScrollSpeed := 60;
  V.ApplySettings(S);
  V.OnPositionChanged := @NotePlace;
  for Way := 0 to 2 do
  begin
    V.SetDoc(Doc, 0);
    V.StartAutoTurn;
    // stops with a new top line that has not been told
    I := 0;
    repeat
      V.StepFrame(0.02);
      Inc(I);
      AssertTrue('a line passes', I < 1000);
    until V.Position <> FPlace;
    Place := V.Position;
    case Way of
      0: V.StopAutoTurn;
      1: V.PauseAutoTurn(apDialog);
      2: begin
           FPlaces := 0;
           V.SetDoc(nil, 0);
           AssertEquals('the old book''s place, then none', 2, FPlaces);
           AssertEquals(Place, FFirstPlace);
           Continue;
         end;
    end;
    AssertEquals(Format('way %d', [Way]), Place, FPlace);
    V.ResumeAutoTurn(apDialog);
  end;
end;

procedure TViewTest.NotePlace(Sender: TObject);
begin
  FPlace := V.Position;
  if FPlaces = 0 then
    FFirstPlace := FPlace;
  Inc(FPlaces);
end;

{ With the top line cut the page starts with the next one; a place inside a whole line stays. }
procedure TViewTest.PageStartIsWhatTheReaderSees;
var
  N: Integer;
begin
  V.Font.PixelsPerInch := 96;
  N := FirstLineLength;
  AssertEquals(0, V.PageStart);
  AssertTrue(V.ScrollPixels(1));
  AssertEquals('the place is the cut line''s', 0, V.Position);
  AssertEquals('the reader sees the next', N, V.PageStart);
  V.GotoPos(N + 3);
  AssertEquals('a place within a line', N + 3, V.PageStart);
  V.SetDoc(nil, 0);
  AssertEquals(0, V.PageStart);
end;

{ On a window's handle, though none is shown: once the page has been painted, frames are copied
  to it, and a change of the look paints the page again first. }
procedure TViewTest.FramesGoStraightToTheWindow;
var
  Host: TForm;
  S: TReaderSettings;
  Shown, Painted, N: Integer;
begin
  Host := TForm.CreateNew(nil);
  try
    Host.SetBounds(0, 0, 400, 300);
    V.Parent := Host;
    V.HandleNeeded;
    V.GlideAlways := True;
    V.Paint;
    V.Paint;   // the first at a size keeps nothing
    V.NextPage;
    Shown := V.DirectFrames;
    Painted := V.LinesPainted;
    N := 0;
    while V.Gliding do
    begin
      V.StepFrame(0.03);
      Inc(N);
    end;
    if V.DirectFrames = Shown then
      Ignore('this platform draws in a paint message only');
    AssertEquals('every frame', N, V.DirectFrames - Shown);
    AssertTrue('the new page''s lines, once', V.LinesPainted - Painted < 20);
    S := DefaultSettings;
    S.ReadingScheme := 'night';
    V.ApplySettings(S);
    Shown := V.DirectFrames;
    V.StepFrame(0.03);
    AssertEquals('the look changed: not from what was kept', Shown, V.DirectFrames);
    V.Paint;
    V.StepFrame(0.03);
    AssertEquals('painted: straight again', Shown + 1, V.DirectFrames);
  finally
    V.Parent := nil;
    Host.Free;
  end;
end;

initialization
  RegisterTest(TViewTest);

end.
