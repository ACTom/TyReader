unit test.hanconv;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.hanconv;

type
  THanConvTest = class(TTestCase)
  published
    procedure ToTraditional;
    procedure ToSimplified;
    procedure LengthNeverChanges;
    procedure NoneReturnsTheInput;
    procedure FiveMillionCharsInASecond;
    procedure TablesAreLargeAndSorted;
    procedure KeysRoundTrip;
    procedure WindowsTableErrorsAreOverridden;
  end;

implementation

const
  Pair: UnicodeString = #$D840#$DC00;   // U+20000, outside the BMP

procedure THanConvTest.ToTraditional;
begin
  // LCMapStringEx keeps 后 (a traditional character too, as in 皇后): no 後 from a table of
  // single characters
  AssertTrue(string(UTF8Encode(ConvertHan('汉书发后爱', hcTraditional))),
    ConvertHan('汉书发后爱', hcTraditional) = UnicodeString('漢書發后愛'));
  AssertTrue('already traditional', ConvertHan('漢書', hcTraditional) = UnicodeString('漢書'));
end;

procedure THanConvTest.ToSimplified;
begin
  AssertTrue(string(UTF8Encode(ConvertHan('學國體', hcSimplified))),
    ConvertHan('學國體', hcSimplified) = UnicodeString('学国体'));
  AssertTrue('already simplified', ConvertHan('学国体', hcSimplified) = UnicodeString('学国体'));
end;

procedure THanConvTest.LengthNeverChanges;
var
  Inputs: array[0..5] of UnicodeString;
  I: Integer;
  M: THanConversion;
  R: UnicodeString;
begin
  Inputs[0] := '';
  Inputs[1] := 'plain ASCII, 123'#10'next line';
  Inputs[2] := Pair;
  Inputs[3] := UnicodeString('汉') + Pair + UnicodeString('學a') + Pair + UnicodeString('爱');
  Inputs[4] := #$D840;                 // a lone high surrogate
  Inputs[5] := UnicodeString('　第一章 风雨。') + #$DC00;
  for I := 0 to High(Inputs) do
    for M := Low(THanConversion) to High(THanConversion) do
    begin
      R := ConvertHan(Inputs[I], M);
      AssertEquals(Format('input %d, mode %d', [I, Ord(M)]), Length(Inputs[I]), Length(R));
    end;
  R := ConvertHan(Inputs[3], hcTraditional);
  AssertTrue('the pair is kept', Copy(R, 2, 2) = Pair);
  AssertTrue(R = UnicodeString('漢') + Pair + UnicodeString('學a') + Pair + UnicodeString('愛'));
  AssertTrue(ConvertHan(Inputs[1], hcSimplified) = Inputs[1]);
  AssertTrue(ConvertHan(Pair, hcSimplified) = Pair);
end;

procedure THanConvTest.NoneReturnsTheInput;
var
  S: UnicodeString;
begin
  S := UnicodeString('汉书 學國體 ') + Pair;
  AssertTrue(ConvertHan(S, hcNone) = S);
  AssertTrue(ConvertHan('', hcNone) = '');
end;

procedure THanConvTest.FiveMillionCharsInASecond;
const
  Total = 5000000;
var
  S, R: UnicodeString;
  I: Integer;
  T0, Ms: QWord;
begin
  SetLength(S, Total);
  for I := 1 to Total do
    S[I] := WideChar($4E00 + (I mod $5200));
  T0 := GetTickCount64;
  R := ConvertHan(S, hcTraditional);
  Ms := GetTickCount64 - T0;
  AssertTrue('took ' + IntToStr(Ms) + ' ms', Ms < 1000);
  AssertEquals(Total, Length(R));
  AssertTrue('something changed', R <> S);
  T0 := GetTickCount64;
  R := ConvertHan(R, hcSimplified);
  Ms := GetTickCount64 - T0;
  AssertTrue('took ' + IntToStr(Ms) + ' ms', Ms < 1000);
  AssertEquals(Total, Length(R));
end;

procedure THanConvTest.TablesAreLargeAndSorted;

  // P: the first pair's original character; the pairs follow one another
  procedure Check(const AName: string; P: PWord; ACount: Integer);
  var
    I: Integer;
    Prev: Word;
  begin
    AssertTrue(AName + ' has ' + IntToStr(ACount), ACount >= 2000);
    Prev := 0;
    for I := 0 to ACount - 1 do
    begin
      AssertTrue(AName + ': a pair changes the character', P[2 * I] <> P[2 * I + 1]);
      AssertFalse(AName + ': no surrogates',
        (P[2 * I + 1] >= $D800) and (P[2 * I + 1] <= $DFFF));
      AssertTrue(Format('%s: U+%.4X after U+%.4X', [AName, P[2 * I], Prev]), P[2 * I] > Prev);
      Prev := P[2 * I];
    end;
  end;

begin
  Check('HanToTrad', @HanToTrad[0][0], Length(HanToTrad));
  Check('HanToSimp', @HanToSimp[0][0], Length(HanToSimp));
end;

procedure THanConvTest.KeysRoundTrip;
var
  M: THanConversion;
begin
  AssertEquals('none', HanConversionKey(hcNone));
  AssertEquals('simplified', HanConversionKey(hcSimplified));
  AssertEquals('traditional', HanConversionKey(hcTraditional));
  for M := Low(THanConversion) to High(THanConversion) do
    AssertTrue(HanConversionFromKey(HanConversionKey(M)) = M);
  AssertTrue(HanConversionFromKey('') = hcNone);
  AssertTrue(HanConversionFromKey('Traditional') = hcNone);
  AssertTrue(HanConversionFromKey('zh-TW') = hcNone);
end;

{ The generator's overrides of LCMapStringEx's clear errors. 后 stays: 皇后 or 以後, a table of
  single characters cannot tell. }
procedure THanConvTest.WindowsTableErrorsAreOverridden;
begin
  AssertTrue(string(UTF8Encode(ConvertHan('後絳', hcSimplified))),
    ConvertHan('後絳', hcSimplified) = UnicodeString('后绛'));
  AssertTrue('絛 is the traditional of 绦', ConvertHan('绦', hcTraditional) = UnicodeString('絛'));
  AssertTrue(ConvertHan('絛', hcSimplified) = UnicodeString('绦'));
  AssertTrue('绛 there and back', ConvertHan(ConvertHan('绛', hcTraditional), hcSimplified)
    = UnicodeString('绛'));
  AssertTrue('后 is left alone', ConvertHan('后', hcTraditional) = UnicodeString('后'));
end;

initialization
  RegisterTest(THanConvTest);
end.
