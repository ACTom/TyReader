unit test.view;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Forms, Graphics, IntfGraphics, FPImage, LCLType, fpcunit, testregistry,
  tyControls.Controller,
  tyreader.textdoc, tyreader.settings, tyreader.platform, tyreader.view;

type
  { Exposes the protected key handler to the tests. }
  TViewProbe = class(TTyReaderView)
  public
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  end;

  TViewTest = class(TTestCase)
  private
    Doc: TTextDoc;
    V: TViewProbe;
    FChanges: Integer;
    procedure Changed(Sender: TObject);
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

type
  TColorGrid = array of array of TFPColor;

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
  V.Free;
  Doc.Free;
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
  GlobalTheme, GlobalMode: string;

  procedure Save(const AMode: string; AW, AH, APPI: Integer);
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
      Png.SaveToFile(LookSampleDir + Format('view-%s-%d.png', [AMode, APPI]));
    finally
      Png.Free;
      Bmp.Free;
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
    Save('light', 800, 600, 96);
    Save('light', 1200, 900, 144);
    Save('dark', 800, 600, 96);
    Save('dark', 1200, 900, 144);
  finally
    S.Controller := nil;
    Ctrl.Free;
    S.Free;
    Sample.Free;
  end;
  AssertTrue(FileExists(LookSampleDir + 'view-light-96.png'));
  AssertEquals('global ThemeName untouched', GlobalTheme, TyDefaultController.ThemeName);
  AssertEquals('global Mode untouched', GlobalMode, TyDefaultController.Mode);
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

initialization
  RegisterTest(TViewTest);

end.
