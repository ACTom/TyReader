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
  end;

implementation

const
  cHans: UTF8String = '这是一段简体中文的测试，没有签名。我们的时间不多了。';
  cHant: UTF8String = '這是一段繁體中文的測試，沒有簽名。我們的時間不多了。';
  cZhong: UTF8String = '中';

function Raw(const ABytes: array of Byte): RawByteString;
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

procedure TEncodingTest.Names;
begin
  AssertEquals('gbk', EncodingToName(beGBK));
  AssertTrue(NameToEncoding('big5') = beBig5);
  AssertTrue(NameToEncoding('nonsense') = beAuto);
end;

initialization
  RegisterTest(TEncodingTest);
end.
