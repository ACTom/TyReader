unit test.encoding;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, LConvEncoding,
  tyreader.encoding;

type
  TEncodingTest = class(TTestCase)
  published
    procedure BomWins;
    procedure PlainAsciiIsUtf8;
    procedure Utf8WithoutBom;
    procedure GbkAndBig5;
    procedure Utf16WithoutBom;
    procedure Utf16WithoutBomMostlyCjk;
    procedure SampleCutMidCharacterStaysUtf8;
    procedure DecodeRoundTrips;
    procedure ForcedEncodingIsHonoured;
    procedure Names;
    procedure GbkDecoderMatchesLazUtils;
    procedure Big5DecoderMatchesLazUtils;
    procedure MixedAsciiAndGbkDecodes;
    procedure TruncatedLeadByteAtTheEndDoesNotRaise;
    procedure LargeGbkDecodesFast;
    procedure StrayLeadByteKeepsTheLineBreak;
    procedure StrayLeadByteKeepsFollowingAscii;
    procedure UnmappedPairBecomesOneReplacementChar;
  end;

implementation

const
  cHans: UTF8String = '这是一段简体中文的测试，没有签名。我们的时间不多了。';
  cHant: UTF8String = '這是一段繁體中文的測試，沒有簽名。我們的時間不多了。';
  cZhong: UTF8String = '中';

function Raw(const ABytes: array of Integer): RawByteString;
var I: Integer;
begin
  SetLength(Result, Length(ABytes));
  for I := 0 to High(ABytes) do
    Result[I + 1] := Chr(ABytes[I]);
  SetCodePage(Result, CP_NONE, False);
end;

procedure TEncodingTest.BomWins;
begin
  AssertTrue(DetectEncoding(Raw([$EF, $BB, $BF, $61, $62, $63])) = beUTF8);
  AssertTrue(DetectEncoding(Raw([$FF, $FE, $61, 0])) = beUTF16LE);
  AssertTrue(DetectEncoding(Raw([$FE, $FF, 0, $61])) = beUTF16BE);
end;

procedure TEncodingTest.PlainAsciiIsUtf8;
begin
  AssertTrue(DetectEncoding('hello world') = beUTF8);
end;

procedure TEncodingTest.Utf8WithoutBom;
begin
  AssertTrue(DetectEncoding(cHans) = beUTF8);
end;

procedure TEncodingTest.GbkAndBig5;
begin
  AssertTrue(DetectEncoding(UTF8ToCP936(cHans)) = beGBK);
  AssertTrue(DetectEncoding(UTF8ToCP950(cHant)) = beBig5);
end;

procedure TEncodingTest.Utf16WithoutBom;
begin
  AssertTrue(DetectEncoding(Raw([$43,0,$68,0,$61,0,$70,0,$74,0,$65,0,$72,0,$20,0,$31,0])) = beUTF16LE);
  AssertTrue(DetectEncoding(Raw([0,$43,0,$68,0,$61,0,$70,0,$74,0,$65,0,$72,0,$20,0,$31])) = beUTF16BE);
end;

procedure TEncodingTest.Utf16WithoutBomMostlyCjk;
var
  U: UnicodeString;
  LE, BE: RawByteString;
  I: Integer;
begin
  U := '';
  for I := 1 to 20 do U := U + 'ab中文cd国语测试';
  SetLength(LE, Length(U) * 2);
  SetLength(BE, Length(U) * 2);
  for I := 1 to Length(U) do
  begin
    LE[I * 2 - 1] := Chr(Ord(U[I]) and $FF);
    LE[I * 2] := Chr(Ord(U[I]) shr 8);
    BE[I * 2 - 1] := Chr(Ord(U[I]) shr 8);
    BE[I * 2] := Chr(Ord(U[I]) and $FF);
  end;
  SetCodePage(LE, CP_NONE, False);
  SetCodePage(BE, CP_NONE, False);
  AssertTrue(DetectEncoding(LE) = beUTF16LE);
  AssertTrue(DetectEncoding(BE) = beUTF16BE);
end;

procedure TEncodingTest.SampleCutMidCharacterStaysUtf8;
var S: RawByteString; I: Integer;
begin
  S := '';
  for I := 1 to 30000 do S := S + cZhong;     // 90000 bytes; byte 65536 falls inside a character
  AssertTrue(DetectEncoding(S) = beUTF8);
end;

procedure TEncodingTest.DecodeRoundTrips;
var Used: TBookEncoding;
begin
  AssertTrue(DecodeBytes(UTF8ToCP936(cHans), beAuto, Used) = UTF8Decode(cHans));
  AssertTrue(Used = beGBK);
  AssertTrue(DecodeBytes(Raw([$EF, $BB, $BF]) + cHans, beAuto, Used) = UTF8Decode(cHans));
  AssertTrue(Used = beUTF8);
  AssertTrue(DecodeBytes(Raw([$FF, $FE, $61, 0, $62, 0]), beAuto, Used) = UnicodeString('ab'));
  AssertTrue(Used = beUTF16LE);
  AssertTrue(DecodeBytes(Raw([$FE, $FF, 0, $61, 0, $62]), beAuto, Used) = UnicodeString('ab'));
  AssertTrue(Used = beUTF16BE);
end;

procedure TEncodingTest.ForcedEncodingIsHonoured;
var Used: TBookEncoding;
begin
  DecodeBytes(cHans, beGBK, Used);          // wrong on purpose: must not raise
  AssertTrue(Used = beGBK);
end;

function HexOf(const U: UnicodeString): string;
var I: Integer;
begin
  Result := '';
  for I := 1 to Length(U) do Result := Result + IntToHex(Ord(U[I]), 4) + ' ';
  if Result = '' then Result := '(empty)';
end;

procedure CheckAgainstLazUtils(AEncoding: TBookEncoding; AGbk: Boolean);
var
  L, T: Integer;
  Pair: RawByteString;
  Mine, Old: UnicodeString;
  Used: TBookEncoding;
  Mismatches, Mapped: Integer;
  Msg: string;
begin
  Mismatches := 0;
  Mapped := 0;
  Msg := '';
  for L := $81 to $FE do
    for T := $40 to $FE do
    begin
      if T = $7F then Continue;
      if (not AGbk) and (T > $7E) and (T < $A1) then Continue;
      Pair := Raw([L, T]);
      Mine := DecodeBytes(Pair, AEncoding, Used);
      if AGbk then Old := UTF8Decode(CP936ToUTF8(Pair))
      else Old := UTF8Decode(CP950ToUTF8(Pair));
      if Old = '' then Old := #$FFFD else Inc(Mapped);
      if Mine <> Old then
      begin
        Inc(Mismatches);
        if Mismatches <= 10 then
          Msg := Msg + Format('%.2x%.2x mine=%s old=%s; ', [L, T, HexOf(Mine), HexOf(Old)]);
      end;
    end;
  if Mismatches > 0 then
    raise EAssertionFailedError.Create(IntToStr(Mismatches) + ' mismatches: ' + Msg);
  if AGbk then TAssert.AssertTrue('mapped pairs: ' + IntToStr(Mapped), Mapped > 20000)
  else TAssert.AssertTrue('mapped pairs: ' + IntToStr(Mapped), Mapped > 13000);
end;

procedure TEncodingTest.GbkDecoderMatchesLazUtils;
var Used: TBookEncoding;
begin
  AssertTrue(DecodeBytes(Raw([$D6, $D0]), beGBK, Used) = #$4E2D);
  CheckAgainstLazUtils(beGBK, True);
end;

procedure TEncodingTest.Big5DecoderMatchesLazUtils;
begin
  CheckAgainstLazUtils(beBig5, False);
end;

procedure TEncodingTest.MixedAsciiAndGbkDecodes;
const
  cMixed: UTF8String = 'Chapter 12 第十二章'#13#10'He said: 你好 world, 2024年！'#13#10;
var Used: TBookEncoding;
begin
  AssertEquals(string(cMixed), string(UTF8Encode(DecodeBytes(UTF8ToCP936(cMixed), beGBK, Used))));
end;

procedure TEncodingTest.TruncatedLeadByteAtTheEndDoesNotRaise;
var
  R: UnicodeString;
  Used: TBookEncoding;
begin
  R := DecodeBytes(Raw([$D6, $D0, $D6]), beGBK, Used);   // GBK of the character, then a lone lead byte
  AssertEquals(2, Length(R));
  AssertTrue(R[1] = UnicodeString('中')[1]);
  AssertTrue(R[2] = #$FFFD);
end;

procedure TEncodingTest.StrayLeadByteKeepsTheLineBreak;
var Used: TBookEncoding;
begin
  AssertTrue(DecodeBytes(Raw([$D6, 13, 10, Ord('A')]), beGBK, Used) = #$FFFD#13#10'A');
  AssertTrue(DecodeBytes(Raw([$D6, 13, 10, Ord('A')]), beBig5, Used) = #$FFFD#13#10'A');
end;

procedure TEncodingTest.StrayLeadByteKeepsFollowingAscii;
var Used: TBookEncoding;
begin
  AssertTrue(DecodeBytes(Raw([$81, Ord('1'), Ord('2')]), beGBK, Used) = #$FFFD'12');
end;

procedure TEncodingTest.UnmappedPairBecomesOneReplacementChar;
var
  L, T: Integer;
  Pair: RawByteString;
  Used: TBookEncoding;
begin
  for L := $80 to $FF do
    for T := $40 to $FE do
    begin
      if T = $7F then Continue;
      Pair := Raw([L, T]);
      if CP936ToUTF8(Pair) = '' then
      begin
        AssertTrue(Format('%.2x%.2x', [L, T]),
          DecodeBytes(Pair + Raw([$D6, $D0]), beGBK, Used) = #$FFFD#$4E2D);
        Exit;
      end;
    end;
  Fail('no unmapped GBK pair found');
end;

procedure TEncodingTest.LargeGbkDecodesFast;
var
  Unit8: RawByteString;
  Big: RawByteString;
  Reps, I: Integer;
  R: UnicodeString;
  Used: TBookEncoding;
  T0: QWord;
begin
  Unit8 := UTF8ToCP936(cHans + #13#10);
  Reps := (4 * 1024 * 1024) div Length(Unit8);
  SetLength(Big, Reps * Length(Unit8));
  for I := 0 to Reps - 1 do
    Move(Unit8[1], Big[I * Length(Unit8) + 1], Length(Unit8));
  SetCodePage(Big, CP_NONE, False);
  T0 := GetTickCount64;
  R := DecodeBytes(Big, beGBK, Used);
  T0 := GetTickCount64 - T0;
  AssertEquals(Reps * Length(UTF8Decode(cHans + #13#10)), Length(R));
  AssertTrue('took ' + IntToStr(T0) + ' ms', T0 < 400);
end;

procedure TEncodingTest.Names;
begin
  AssertEquals('gbk', EncodingToName(beGBK));
  AssertTrue(NameToEncoding('big5') = beBig5);
  AssertTrue(NameToEncoding('nonsense') = beAuto);
end;

initialization
  RegisterTest(TEncodingTest);
end.
