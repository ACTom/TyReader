unit test.view;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  BGRABitmap, BGRABitmapTypes,
  Classes, SysUtils, Types, Math, Forms, Graphics, IntfGraphics, FPImage, LCLType, FileUtil,
  LazFileUtils, fpcunit, testregistry,
  tyControls.Controller, tyControls.Types, tyControls.StyleModel,
  tyreader.formats, tyreader.encoding, tyreader.textdoc, tyreader.settings, tyreader.platform, tyreader.view;

type
  TColorGrid = array of array of TFPColor;

  { Exposes the protected key handler and the theme's text colour to the tests. }
  TViewProbe = class(TTyReaderView)
  public
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function ThemeTextColor: Cardinal;   // $RRGGBB
  end;

  TViewTest = class(TTestCase)
  private
    Doc: TTextDoc;
    V: TViewProbe;
    FChanges: Integer;
    FCtrl: TTyStyleController;
    FTempDir: string;
    procedure Changed(Sender: TObject);
    function PixelSettings: TReaderSettings;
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
    procedure KeysPage;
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
    procedure PageTextJoinsTheLinesOfAParagraph;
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

function TViewProbe.ThemeTextColor: Cardinal;
begin
  Result := CurrentStyle.TextColor and $FFFFFF;
end;

procedure TViewTest.Changed(Sender: TObject);
begin
  AssertSame('the view is the sender', V, Sender);
  Inc(FChanges);
end;

procedure TViewTest.SetUp;
begin
  Doc := TTextDoc.Create(CjkDoc);
  V := TViewProbe.Create(nil);
  V.SetBounds(0, 0, 400, 300);
  V.SetDoc(Doc, 0);
  V.OnPositionChanged := @Changed;
  FChanges := 0;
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

procedure TViewTest.KeysPage;
var
  Key: Word;
begin
  Key := VK_NEXT;   V.KeyDown(Key, []);  AssertTrue(V.Position > 0);  AssertEquals(0, Key);
  Key := VK_PRIOR;  V.KeyDown(Key, []);  AssertEquals(0, V.Position);
  Key := VK_A;      V.KeyDown(Key, []);  AssertEquals(VK_A, Key);     // not ours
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
  Path, Error: string;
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
  AssertTrue(Error, LoadBook(Path, beAuto, Content, Error));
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

{ No indent, so every line holds N characters: paragraph A takes three lines, B one, C the rest
  of the page and more. }
procedure TViewTest.PageTextJoinsTheLinesOfAParagraph;
const
  Jia = $7532;
  Yi = $4E59;
  Bing = $4E19;
var
  D: TTextDoc;
  S: TReaderSettings;
  N, CStart, PageEnd, TextBottom: Integer;
  A, B, T, Head, Rest: UnicodeString;
  Cell: TRect;
begin
  V.Font.PixelsPerInch := 96;
  S := DefaultSettings;
  S.IndentChars := 0;
  V.ApplySettings(S);
  N := FirstLineLength;   // on the SetUp book's 60-character paragraphs
  AssertTrue('a line holds fewer than 60 characters', N < 60);
  A := RunOf(Jia, 2 * N + 2);
  B := RunOf(Yi, N);
  CStart := Length(A) + 1 + Length(B) + 1;
  TextBottom := V.Height - DefaultSettings.MarginBottom;
  D := TTextDoc.Create(A + #10 + B + #10 + RunOf(Bing, 50 * N));
  try
    V.SetDoc(D, 0);
    T := V.PageText;
    AssertEquals('the three lines of A in one piece, one LF, B', A + #10 + B,
      Copy(T, 1, Length(A) + 1 + Length(B)));
    Rest := Copy(T, Length(A) + 1 + Length(B) + 1, MaxInt);
    AssertTrue('the page holds a line of C', Rest <> '');
    AssertTrue('one LF before C', Rest[1] = #10);
    Delete(Rest, 1, 1);
    AssertEquals('C has no break', 0, Pos(#10, Rest));
    AssertEquals('whole lines of C', 0, Length(Rest) mod N);
    // one pixel down: the first line of A is cut at the top, a line of C may be cut at the bottom
    AssertTrue(V.ScrollPixels(1));
    T := V.PageText;
    Head := RunOf(Jia, N + 2) + #10 + B + #10;
    AssertEquals('the cut first line is left out', Head, Copy(T, 1, Length(Head)));
    Rest := Copy(T, Length(Head) + 1, MaxInt);
    AssertTrue('a line of C is still in full view', Rest <> '');
    AssertEquals('C has no break', 0, Pos(#10, Rest));
    PageEnd := CStart + Length(Rest);
    Cell := V.CharRect(PageEnd - 1);
    AssertTrue('the last character taken is in full view', Cell.Bottom <= TextBottom);
    Cell := V.CharRect(PageEnd);
    AssertTrue('the next one is not', IsRectEmpty(Cell) or (Cell.Bottom > TextBottom));
  finally
    V.SetDoc(nil, 0);
    D.Free;
  end;
  AssertEquals('no book, no text', UnicodeString(''), V.PageText);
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

initialization
  RegisterTest(TViewTest);

end.
