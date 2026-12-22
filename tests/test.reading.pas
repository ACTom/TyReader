unit test.reading;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyreader.glide, tyreader.selection, tyreader.platform.frames, tyreader.textring;

type
  TGlideTest = class(TTestCase)
  published
    procedure CatchesUpAndArrives;
    procedure MovesAddUpWithinTheLimit;
    procedure OppositeMovesCancel;
    procedure TheRateOfFramesMakesNoDifference;
  end;

  TSelectionTest = class(TTestCase)
  private
    S: TTextSelection;
    procedure CheckUnit(const AText: UnicodeString; APos: Integer; AUnit: TSelectUnit;
      const AExpected: UnicodeString);
    function Picked(const AText: UnicodeString): UnicodeString;
  published
    procedure CharactersEitherWay;
    procedure PhrasesStopAtPunctuation;
    procedure ParagraphsLeaveTheBreakOut;
    procedure DraggingByPhrasesKeepsTheFirst;
    procedure ExtendingWithoutAnAnchorBegins;
    procedure SelectAllThenExtend;
    procedure OutOfRangeIsClamped;
    procedure OuterBlanksGo;
  end;

  TFramesTest = class(TTestCase)
  private
    FFrames, FDeep: Integer;
    FAsked: string;
    FStrips: TRingStrips;
    procedure Frame(Sender: TObject);
    procedure SlowFrame(Sender: TObject);
    procedure PaintStrip(ABitmap: TBGRABitmap; AIndex: Integer);
    function Strips(ATop: Int64; const AIds: string): TRingStrips;
    procedure Wait(AMs: Integer);
  published
    procedure TheClockBeatsWhileItRuns;
    procedure AFrameIsNeverInsideAnother;
    procedure TheRingKeepsWhatItHolds;
    procedure TheRingMixesQuarters;
  end;

implementation

{ TGlideTest }

procedure TGlideTest.CatchesUpAndArrives;
var
  G: TGlide;
  Before: Double;
  Steps: Integer;
begin
  G.Stop;
  AssertFalse(G.Moving);
  G.Add(600, 1500);
  Before := G.Rest;
  Steps := 0;
  while G.Moving do
  begin
    G.Step(0.031);
    AssertTrue('always nearer', G.Rest < Before);
    AssertTrue('never past it', G.Rest >= 0);
    Before := G.Rest;
    Inc(Steps);
    AssertTrue('it ends', Steps < 100);
  end;
  AssertTrue('a page takes about half a second: ' + IntToStr(Steps * 31), Steps * 31 < 700);
end;

procedure TGlideTest.MovesAddUpWithinTheLimit;
var
  G: TGlide;
begin
  G.Stop;
  G.Add(400, 1000);
  G.Add(400, 1000);
  AssertEquals(800, G.Rest, 0.001);
  G.Add(400, 1000);
  AssertEquals('at most the limit behind', 1000, G.Rest, 0.001);
  G.Add(-5000, 1000);
  AssertEquals(-1000, G.Rest, 0.001);
end;

procedure TGlideTest.OppositeMovesCancel;
var
  G: TGlide;
begin
  G.Stop;
  G.Add(300, 1000);
  G.Add(-300, 1000);
  AssertFalse(G.Moving);
end;

procedure TGlideTest.TheRateOfFramesMakesNoDifference;
var
  A, B: TGlide;
  I: Integer;
begin
  A.Stop;
  B.Stop;
  A.Add(600, 1000);
  B.Add(600, 1000);
  for I := 1 to 4 do
    A.Step(0.03);
  B.Step(0.12);
  AssertEquals(B.Rest, A.Rest, 0.001);
end;

{ TSelectionTest }

procedure TSelectionTest.CheckUnit(const AText: UnicodeString; APos: Integer;
  AUnit: TSelectUnit; const AExpected: UnicodeString);
var
  A, B: Integer;
begin
  UnitAt(AText, APos, AUnit, A, B);
  AssertEquals('at ' + IntToStr(APos), UTF8Encode(AExpected), UTF8Encode(Copy(AText, A + 1, B - A)));
end;

function TSelectionTest.Picked(const AText: UnicodeString): UnicodeString;
begin
  Result := Copy(AText, S.First + 1, S.Length);
end;

procedure TSelectionTest.CharactersEitherWay;
const
  T: UnicodeString = '夜雨敲窗';
begin
  S.Clear;
  AssertTrue(S.IsEmpty);
  S.Start(T, 2);
  AssertTrue('a press alone marks nothing', S.IsEmpty);
  S.ExtendTo(T, 4);
  AssertEquals('敲窗', UTF8Encode(Picked(T)));
  S.ExtendTo(T, 1);
  AssertEquals('back over the anchor', '雨', UTF8Encode(Picked(T)));
  AssertTrue(S.Contains(1));
  AssertFalse('the end is not in it', S.Contains(2));
end;

procedure TSelectionTest.PhrasesStopAtPunctuation;
const
  T: UnicodeString = '　　雨是从傍晚开始下的。起初……读 hello world 第3章'#10'下一段';
begin
  CheckUnit(T, 4, suPhrase, '雨是从傍晚开始下的');
  CheckUnit(T, 12, suPhrase, '起初');
  CheckUnit(T, 14, suPhrase, '……');
  CheckUnit(T, 0, suPhrase, '　　');
  CheckUnit(T, 19, suPhrase, 'hello');
  CheckUnit(T, 30, suPhrase, '第3章');
  CheckUnit(T, 33, suPhrase, '第3章');   // the end of the paragraph: what is before it
  CheckUnit(T, 34, suPhrase, '下一段');
end;

procedure TSelectionTest.ParagraphsLeaveTheBreakOut;
const
  T: UnicodeString = '第一段。还是第一段'#10#10'第三段';
begin
  CheckUnit(T, 3, suPara, '第一段。还是第一段');
  CheckUnit(T, 9, suPara, '第一段。还是第一段');
  CheckUnit(T, 10, suPara, '');
  CheckUnit(T, 14, suPara, '第三段');
end;

procedure TSelectionTest.DraggingByPhrasesKeepsTheFirst;
const
  T: UnicodeString = '一二，三四，五六，七八';
begin
  S.Start(T, 4, suPhrase);
  AssertEquals('三四', UTF8Encode(Picked(T)));
  S.ExtendTo(T, 7);
  AssertEquals('三四，五六', UTF8Encode(Picked(T)));
  S.ExtendTo(T, 0);
  AssertEquals('一二，三四', UTF8Encode(Picked(T)));
end;

procedure TSelectionTest.ExtendingWithoutAnAnchorBegins;
const
  T: UnicodeString = '夜雨敲窗';
begin
  S.Clear;
  S.ExtendTo(T, 1);
  AssertTrue(S.IsEmpty);
  S.ExtendTo(T, 3);
  AssertEquals('雨敲', UTF8Encode(Picked(T)));
end;

procedure TSelectionTest.SelectAllThenExtend;
const
  T: UnicodeString = '夜雨敲窗';
begin
  S.SelectAll(4);
  AssertEquals(4, S.Length);
  S.ExtendTo(T, 2);
  AssertEquals('from the start', '夜雨', UTF8Encode(Picked(T)));
  S.Clear;
  AssertEquals(0, S.Length);
end;

procedure TSelectionTest.OutOfRangeIsClamped;
var
  A, B: Integer;
begin
  UnitAt('ab', 99, suPhrase, A, B);
  AssertEquals(0, A);
  AssertEquals(2, B);
  UnitAt('', 5, suPara, A, B);
  AssertEquals(0, B);
  UnitAt('ab', -3, suChar, A, B);
  AssertEquals(0, A);
end;

procedure TSelectionTest.OuterBlanksGo;
begin
  AssertEquals('夜 雨', UTF8Encode(WithoutOuterBlanks(#10'　　夜 雨 '#10)));
  AssertEquals('', UTF8Encode(WithoutOuterBlanks('　 '#10)));
  AssertEquals('', UTF8Encode(WithoutOuterBlanks('')));
end;

{ TFramesTest }

procedure TFramesTest.Frame(Sender: TObject);
begin
  Inc(FFrames);
end;

procedure TFramesTest.SlowFrame(Sender: TObject);
begin
  Inc(FFrames);
  Inc(FDeep);
  AssertEquals('one at a time', 1, FDeep);
  Wait(60);   // the message loop runs in it, as in a menu or a dialog
  Dec(FDeep);
end;

procedure TFramesTest.Wait(AMs: Integer);
var
  T: QWord;
begin
  T := GetTickCount64;
  while GetTickCount64 - T < AMs do
  begin
    Application.ProcessMessages;
    Sleep(1);
  end;
end;

procedure TFramesTest.TheClockBeatsWhileItRuns;
var
  Clock: TFrameClock;
  Before, T: Double;
begin
  FFrames := 0;
  Clock := TFrameClock.Create(@Frame);
  try
    Wait(50);
    AssertEquals('not before Run', 0, FFrames);
    T := FrameSeconds;
    Clock.Run;
    AssertTrue(Clock.Running);
    while (FFrames < 5) and (FrameSeconds - T < 5) do
      Wait(5);
    AssertTrue('frames come', FFrames >= 5);
    AssertTrue('and not all at once', FrameSeconds - T > 0.015);
    Clock.Pause;
    Wait(60);   // one that was on its way
    Before := FFrames;
    Wait(100);
    AssertEquals('none after Pause', Before, FFrames, 0);
    Clock.Run;
    T := FrameSeconds;
    while (FFrames = Before) and (FrameSeconds - T < 5) do
      Wait(5);
    AssertTrue('again after Run', FFrames > Before);
  finally
    Clock.Free;   // while it runs
  end;
  Wait(50);
end;

procedure TFramesTest.AFrameIsNeverInsideAnother;
var
  Clock: TFrameClock;
begin
  FFrames := 0;
  FDeep := 0;
  Clock := TFrameClock.Create(@SlowFrame);
  try
    Clock.Run;
    Wait(300);
    AssertTrue(FFrames > 1);
  finally
    Clock.Free;
  end;
end;

{ A strip of three rows per letter of AIds, one under the other from ATop. }
function TFramesTest.Strips(ATop: Int64; const AIds: string): TRingStrips;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AIds));
  for I := 0 to High(Result) do
  begin
    Result[I] := Default(TRingStrip);
    Result[I].Top := ATop + 3 * I;
    Result[I].Height := 3;
    Result[I].Id := Ord(AIds[I + 1]);
  end;
  FStrips := Result;
end;

{ The letter's code in red, the row in green. }
procedure TFramesTest.PaintStrip(ABitmap: TBGRABitmap; AIndex: Integer);
var
  Y: Integer;
begin
  FAsked := FAsked + Chr(FStrips[AIndex].Id);
  AssertEquals(3, ABitmap.Height);
  AssertEquals('on the ground', 9, ABitmap.GetPixel(0, 0).blue);
  for Y := 0 to 2 do
    ABitmap.FillRect(0, Y, 4, Y + 1, BGRA(FStrips[AIndex].Id, Y * 10, 9), dmSet);
end;

procedure TFramesTest.TheRingKeepsWhatItHolds;
const
  Far = Int64(1) shl 40;
var
  Ring: TTextRing;

  procedure Check(ATop: Int64; const AIds, APainted: string);
  var
    Bmp: TBGRABitmap;
    S: TRingStrips;
    Y: Integer;
  begin
    FAsked := '';
    S := Strips(ATop, AIds);
    Ring.Keep(S, @PaintStrip);
    AssertEquals('painted for ' + AIds, APainted, FAsked);
    Bmp := TBGRABitmap.Create(4, 3 * Length(AIds) + 2);
    try
      Ring.CopyTo(Bmp, 1, 3 * Length(AIds), ATop, 0);
      for Y := 0 to 3 * Length(AIds) - 1 do
      begin
        AssertEquals(Format('%s, row %d', [AIds, Y]), Ord(AIds[Y div 3 + 1]),
          Bmp.GetPixel(2, Y + 1).red);
        AssertEquals((Y mod 3) * 10, Bmp.GetPixel(2, Y + 1).green);
      end;
      AssertEquals('nothing above', 0, Bmp.GetPixel(2, 0).alpha);
    finally
      Bmp.Free;
    end;
  end;

begin
  Ring := TTextRing.Create(4, 13, BGRA(0, 0, 9));
  try
    Check(Far, 'abc', 'abc');
    Check(Far, 'abc', '');
    Check(Far + 3, 'bcd', 'd');
    Check(Far, 'abc', '');                 // 12 of 13 rows: a is still there
    Check(Far + 6, 'cde', 'e');
    Check(Far + 3, 'bcd', '');             // e took a's rows
    Check(Far, 'abc', 'a');
    Check(Far + 100, 'xyz', 'xyz');        // far away: nothing in common
    Check(Far + 100, 'xqz', 'q');          // another line in the same place
    Check(Far + 97, 'wxq', 'w');
    Check(Far, 'abc', 'abc');
  finally
    Ring.Free;
  end;
end;

procedure TFramesTest.TheRingMixesQuarters;
const
  Far = Int64(1) shl 40;
var
  Ring: TTextRing;
  Bmp: TBGRABitmap;

  procedure Check(const AWhat: string);
  var
    Quarter: Integer;
  begin
    for Quarter := 0 to 3 do
    begin
      Ring.CopyTo(Bmp, 0, 5, Far, Quarter);
      // rows 0 and 1 of a: green 0 and 10; row 2 of a (20) and row 0 of b (0)
      AssertTrue(Format('%s, quarter %d', [AWhat, Quarter]),
        Abs(Bmp.GetPixel(1, 0).green - Quarter * 10 / 4) <= 1);
      AssertTrue(Format('%s, quarter %d between two strips', [AWhat, Quarter]),
        Abs(Bmp.GetPixel(1, 2).green - (20 - Quarter * 20 / 4)) <= 1);
      AssertEquals(255, Bmp.GetPixel(1, 0).alpha);
    end;
  end;

begin
  Ring := TTextRing.Create(4, 13, BGRA(0, 0, 9));
  Bmp := TBGRABitmap.Create(4, 5);
  try
    Ring.Keep(Strips(Far, 'ab'), @PaintStrip);
    AssertFalse(Ring.HasQuarters);
    Ring.CopyTo(Bmp, 0, 5, Far, 2);
    AssertEquals('none kept: the whole pixel', 0, Bmp.GetPixel(1, 0).green);
    Ring.SetQuarters(True);
    Check('from what was there');
    Ring.Keep(Strips(Far + 3, 'bc'), @PaintStrip);
    Ring.Keep(Strips(Far + 12, 'ef'), @PaintStrip);
    Ring.Keep(Strips(Far, 'ab'), @PaintStrip);
    Check('painted since');
    Ring.SetQuarters(False);
    AssertFalse(Ring.HasQuarters);
  finally
    Bmp.Free;
    Ring.Free;
  end;
end;

initialization
  RegisterTest(TFramesTest);
  RegisterTest(TGlideTest);
  RegisterTest(TSelectionTest);
end.
