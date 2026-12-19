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
    procedure AsciiPrefaceThenGbkIsNotUtf8;
    procedure AsciiPrefaceThenUtf8IsUtf8;
    procedure OneDamagedByteStaysUtf8;
    procedure MostlyDamagedIsNotUtf8;
    procedure Utf8DecodeIsFastAndTolerant;
    procedure Utf8AboveTheBmpBecomesASurrogatePair;
    procedure Utf8ValidityIsStrict;
    procedure Utf8EndingInACutSequenceStaysUtf8;
    procedure Utf8DamageThresholdBoundary;
    procedure DoubleByteSampleCutMidCharacter;
    procedure NoLeadByteKeepsFollowingAscii;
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

{ The first pair of lead $81..$FE and a trail in ATrails that LazUtils does not map, followed
  by AZhong (the encoding's bytes of U+4E2D): one U+FFFD, then the character. GBK maps every
  trail $40..$FE (its private-use fallbacks), so its unmapped pairs have the trail $FF. }
procedure CheckUnmappedPair(AEncoding: TBookEncoding; AGbk: Boolean; ATrails: TSysCharSet;
  const AZhong: RawByteString);
var
  L, T: Integer;
  Pair: RawByteString;
  Old: string;
  Mine: UnicodeString;
  Used: TBookEncoding;
begin
  for L := $81 to $FE do
    for T := $40 to $FF do
    begin
      if not (Chr(T) in ATrails) then Continue;
      Pair := Raw([L, T]);
      if AGbk then Old := CP936ToUTF8(Pair) else Old := CP950ToUTF8(Pair);
      if Old = '' then
      begin
        Mine := DecodeBytes(Pair + AZhong, AEncoding, Used);
        TAssert.AssertTrue(Format('%s pair %.2x%.2x gave %s',
          [EncodingToName(AEncoding), L, T, HexOf(Mine)]), Mine = #$FFFD#$4E2D);
        Exit;
      end;
    end;
  TAssert.Fail('no unmapped ' + EncodingToName(AEncoding) + ' pair found');
end;

procedure TEncodingTest.UnmappedPairBecomesOneReplacementChar;
begin
  CheckUnmappedPair(beGBK, True, [#$40..#$7E, #$80..#$FF], Raw([$D6, $D0]));
  CheckUnmappedPair(beBig5, False, [#$40..#$7E, #$A1..#$FE], Raw([$A4, $A4]));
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

{ 70 000 bytes of ASCII lines, then ATail. }
function AsciiPreface(const ATail: RawByteString): RawByteString;
const
  Line = 'Chapter heading and seventy bytes of plain English text for padding.'#13#10;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to 70000 div Length(Line) + 1 do
    Result := Result + Line;
  Result := Result + ATail;
  SetCodePage(Result, CP_NONE, False);
end;

{ ACount copies of cHans + CR LF as UTF-8 bytes. }
function Utf8Book(ACount: Integer): RawByteString;
var
  Piece: RawByteString;
  I: Integer;
begin
  Piece := cHans + #13#10;
  SetLength(Result, ACount * Length(Piece));
  for I := 0 to ACount - 1 do
    Move(Piece[1], Result[I * Length(Piece) + 1], Length(Piece));
  SetCodePage(Result, CP_NONE, False);
end;

function CountOf(const U: UnicodeString; C: WideChar): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(U) do
    if U[I] = C then
      Inc(Result);
end;

procedure TEncodingTest.AsciiPrefaceThenGbkIsNotUtf8;
var
  B: RawByteString;
  U: UnicodeString;
  Used: TBookEncoding;
begin
  B := AsciiPreface(UTF8ToCP936(cHans + cHans));
  AssertTrue('detected ' + EncodingToName(DetectEncoding(B)), DetectEncoding(B) = beGBK);
  U := DecodeBytes(B, beAuto, Used);
  AssertTrue(Used = beGBK);
  AssertTrue('the Chinese comes back',
    Copy(U, Length(U) - 2 * Length(UTF8Decode(cHans)) + 1, MaxInt) = UTF8Decode(cHans + cHans));
end;

procedure TEncodingTest.AsciiPrefaceThenUtf8IsUtf8;
begin
  AssertTrue(DetectEncoding(AsciiPreface(cHans + cHans)) = beUTF8);
end;

procedure TEncodingTest.OneDamagedByteStaysUtf8;
var
  B: RawByteString;
  Orig, U: UnicodeString;
  Used: TBookEncoding;
  K, Ch: Integer;
begin
  B := Utf8Book(2000);
  Orig := UTF8Decode(cHans + #13#10);
  // the original text, as characters
  U := '';
  for K := 1 to 2000 do
    U := U + Orig;
  Orig := U;
  // a byte inside a CJK character near the middle
  K := Length(B) div 2;
  while Byte(B[K]) < $80 do
    Inc(K);
  B[K] := #$FF;
  AssertTrue('detected ' + EncodingToName(DetectEncoding(B)), DetectEncoding(B) = beUTF8);
  U := DecodeBytes(B, beAuto, Used);
  AssertTrue(Used = beUTF8);
  AssertEquals('one replacement character', 1, CountOf(U, #$FFFD));
  AssertEquals('as many characters as before', Length(Orig), Length(U));
  Ch := Pos(WideChar($FFFD), U);
  AssertTrue('text before is intact', Copy(U, 1, Ch - 1) = Copy(Orig, 1, Ch - 1));
  AssertTrue('text after is intact', Copy(U, Ch + 1, MaxInt) = Copy(Orig, Ch + 1, MaxInt));
end;

procedure TEncodingTest.MostlyDamagedIsNotUtf8;
var
  B: RawByteString;
  I: Integer;
begin
  B := '';
  for I := 1 to 50 do
    B := B + UTF8ToCP936(cHans);
  AssertTrue('GBK text', DetectEncoding(B) = beGBK);
  // one damaged character in every 25 is not rare damage
  B := Utf8Book(4);
  B[10] := #$FF;
  AssertFalse('damaged UTF-8', DetectEncoding(B) = beUTF8);
end;

procedure TEncodingTest.Utf8DecodeIsFastAndTolerant;
const
  Damaged = 7;
var
  B: RawByteString;
  U: UnicodeString;
  Used: TBookEncoding;
  I, K, Reps: Integer;
  T0: QWord;
begin
  Reps := (10 * 1024 * 1024) div Length(cHans + #13#10);
  B := Utf8Book(Reps);
  for I := 1 to Damaged do
  begin
    K := Int64(Length(B)) * I div (Damaged + 1);
    while Byte(B[K]) < $80 do
      Inc(K);
    B[K] := #$FF;
  end;
  T0 := GetTickCount64;
  U := DecodeBytes(B, beAuto, Used);
  T0 := GetTickCount64 - T0;
  AssertTrue(Used = beUTF8);
  AssertEquals('replacement characters', Damaged, CountOf(U, #$FFFD));
  AssertEquals(Reps * Length(UTF8Decode(cHans + #13#10)), Length(U));
  AssertTrue('took ' + IntToStr(T0) + ' ms', T0 < 400);
end;

procedure TEncodingTest.Utf8AboveTheBmpBecomesASurrogatePair;
var
  Used: TBookEncoding;
begin
  // U+20000, then a lead byte cut short by ASCII
  AssertTrue(DecodeBytes(Raw([$F0, $A0, $80, $80, Ord('a'), $E4, $B8, Ord('b')]), beUTF8, Used)
    = #$D840#$DC00'a'#$FFFD'b');
end;

{ Ledger L50: overlong forms, surrogates and code points above U+10FFFF are no UTF-8. Each
  damaged sequence becomes one U+FFFD between its neighbours, and a text holding nothing
  else is not taken for UTF-8; the edges of the valid ranges decode. }
procedure TEncodingTest.Utf8ValidityIsStrict;
type
  TSeq = array[0..3] of Integer;   // -1 = unused
const
  Bad: array[0..7] of TSeq = (
    ($C0, $80, -1, -1),            // overlong U+0000
    ($C1, $BF, -1, -1),            // overlong U+007F
    ($E0, $80, $80, -1),           // overlong, three bytes
    ($F0, $80, $80, $80),          // overlong, four bytes
    ($ED, $A0, $80, -1),           // U+D800, a surrogate
    ($ED, $BF, $BF, -1),           // U+DFFF
    ($F4, $90, $80, $80),          // U+110000
    ($F5, $80, $80, $80));         // no lead byte at all
  Good: array[0..5] of TSeq = (
    ($C2, $80, -1, -1),            // U+0080
    ($E0, $A0, $80, -1),           // U+0800
    ($ED, $9F, $BF, -1),           // U+D7FF
    ($EE, $80, $80, -1),           // U+E000
    ($F0, $90, $80, $80),          // U+10000
    ($F4, $8F, $BF, $BF));         // U+10FFFF
  GoodText: array[0..5] of UnicodeString = (
    #$0080, #$0800, #$D7FF, #$E000, #$D800#$DC00, #$DBFF#$DFFF);

  function Bytes(const ASeq: TSeq): RawByteString;
  var
    I, N: Integer;
  begin
    N := 0;
    while (N < 4) and (ASeq[N] >= 0) do
      Inc(N);
    SetLength(Result, N + 2);
    Result[1] := 'a';
    for I := 0 to N - 1 do
      Result[I + 2] := Chr(ASeq[I]);
    Result[N + 2] := 'b';
    SetCodePage(Result, CP_NONE, False);
  end;

var
  I: Integer;
  U: UnicodeString;
  Used: TBookEncoding;
begin
  for I := 0 to High(Bad) do
  begin
    U := DecodeBytes(Bytes(Bad[I]), beUTF8, Used);
    AssertTrue(Format('bad %d decodes as %s', [I, HexOf(U)]), U = 'a'#$FFFD'b');
    AssertFalse(Format('bad %d is no UTF-8', [I]), DetectEncoding(Bytes(Bad[I])) = beUTF8);
  end;
  for I := 0 to High(Good) do
  begin
    U := DecodeBytes(Bytes(Good[I]), beUTF8, Used);
    AssertTrue(Format('good %d decodes as %s', [I, HexOf(U)]), U = 'a' + GoodText[I] + 'b');
    AssertTrue(Format('good %d is UTF-8', [I]), DetectEncoding(Bytes(Good[I])) = beUTF8);
  end;
end;

{ Ledger L53: a whole file (not a cut sample) whose last character is cut short. }
procedure TEncodingTest.Utf8EndingInACutSequenceStaysUtf8;
var
  B: RawByteString;
  Expected, U: UnicodeString;
  Used: TBookEncoding;
  I: Integer;
begin
  B := Utf8Book(100) + Raw([$E4, $B8]);
  Expected := '';
  for I := 1 to 100 do
    Expected := Expected + UTF8Decode(cHans + #13#10);
  AssertTrue('detected ' + EncodingToName(DetectEncoding(B)), DetectEncoding(B) = beUTF8);
  U := DecodeBytes(B, beAuto, Used);
  AssertTrue(Used = beUTF8);
  AssertTrue('the text, then one replacement character', U = Expected + #$FFFD);
end;

{ Ledger L53: one damaged run is rare enough among 1000 valid characters, not among 999. }
procedure TEncodingTest.Utf8DamageThresholdBoundary;

  function Text(AValid: Integer): RawByteString;
  var
    I: Integer;
  begin
    SetLength(Result, AValid * 3 + 3);
    for I := 0 to AValid - 1 do
      Move(cZhong[1], Result[I * 3 + 1], 3);
    Result[AValid * 3 + 1] := 'a';
    Result[AValid * 3 + 2] := #$FF;
    Result[AValid * 3 + 3] := 'a';
    SetCodePage(Result, CP_NONE, False);
  end;

begin
  AssertTrue('1000 to 1', DetectEncoding(Text(1000)) = beUTF8);
  AssertFalse('999 to 1', DetectEncoding(Text(999)) = beUTF8);
end;

{ Ledger L53: the 64 KB the GBK/Big5 score reads ends on a lead byte. }
procedure TEncodingTest.DoubleByteSampleCutMidCharacter;

  function CutAt64K(const APiece: RawByteString): RawByteString;
  var
    I, Count: Integer;
  begin
    // every character takes two bytes: after one ASCII byte, the leads sit at even places
    Count := 70000 div Length(APiece) + 1;
    SetLength(Result, 1 + Count * Length(APiece));
    Result[1] := 'x';
    for I := 0 to Count - 1 do
      Move(APiece[1], Result[2 + I * Length(APiece)], Length(APiece));
    SetCodePage(Result, CP_NONE, False);
  end;

var
  B: RawByteString;
begin
  B := CutAt64K(UTF8ToCP936(cHans));
  AssertTrue('a lead byte at 65536', Byte(B[65536]) >= $81);
  AssertTrue('GBK', DetectEncoding(B) = beGBK);
  B := CutAt64K(UTF8ToCP950(cHant));
  AssertTrue('a lead byte at 65536', Byte(B[65536]) >= $81);
  AssertTrue('Big5', DetectEncoding(B) = beBig5);
end;

{ Phase-1 triage 50: $80 and $FF lead nothing in GBK or Big5; the byte after them is its own. }
procedure TEncodingTest.NoLeadByteKeepsFollowingAscii;
var
  U: UnicodeString;
  Used: TBookEncoding;
begin
  U := DecodeBytes(Raw([$80, Ord('A'), $FF, Ord('B'), $80, $D6, $D0]), beGBK, Used);
  AssertTrue('GBK: ' + HexOf(U), U = #$FFFD'A'#$FFFD'B'#$FFFD#$4E2D);
  U := DecodeBytes(Raw([$80, Ord('A'), $FF, Ord('B'), $80, $A4, $A4]), beBig5, Used);
  AssertTrue('Big5: ' + HexOf(U), U = #$FFFD'A'#$FFFD'B'#$FFFD#$4E2D);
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
