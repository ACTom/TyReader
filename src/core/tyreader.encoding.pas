unit tyreader.encoding;

{$mode objfpc}{$H+}

interface

type
  TBookEncoding = (beAuto, beUTF8, beUTF16LE, beUTF16BE, beGBK, beBig5);

{ Never returns beAuto. }
function DetectEncoding(const ABytes: RawByteString): TBookEncoding;
{ beAuto detects the encoding first; a BOM is stripped. Invalid bytes never raise. }
function DecodeBytes(const ABytes: RawByteString; AEncoding: TBookEncoding;
  out AUsed: TBookEncoding): UnicodeString;
function EncodingToName(AEncoding: TBookEncoding): string;
{ An unknown name gives beAuto. }
function NameToEncoding(const AName: string): TBookEncoding;

implementation

uses
  SysUtils, LConvEncoding;

const
  cSampleSize = 65536;
  cNames: array[TBookEncoding] of string =
    ('auto', 'utf-8', 'utf-16le', 'utf-16be', 'gbk', 'big5');

function HasBom(const B: RawByteString; const ABom: array of Byte): Boolean;
var I: Integer;
begin
  Result := Length(B) >= Length(ABom);
  if Result then
    for I := 0 to High(ABom) do
      if Byte(B[I + 1]) <> ABom[I] then Exit(False);
end;

{ True if the first ALen bytes are valid UTF-8. When ATruncated, an incomplete
  sequence at the very end is not an error. }
function IsValidUtf8(const B: RawByteString; ALen: Integer; ATruncated: Boolean): Boolean;
var
  I, N, K: Integer;
  C: Byte;
begin
  I := 1;
  while I <= ALen do
  begin
    C := Byte(B[I]);
    if C < $80 then
      N := 0
    else if (C >= $C2) and (C <= $DF) then
      N := 1
    else if (C >= $E0) and (C <= $EF) then
      N := 2
    else if (C >= $F0) and (C <= $F4) then
      N := 3
    else
      Exit(False);
    if I + N > ALen then
      Exit(ATruncated);
    for K := 1 to N do
      if (Byte(B[I + K]) and $C0) <> $80 then Exit(False);
    Inc(I, N + 1);
  end;
  Result := True;
end;

{ Scores a sample as GBK and as Big5; ties go to GBK. }
function GuessGbkOrBig5(const B: RawByteString; ALen: Integer): TBookEncoding;
var
  I: Integer;
  L, T: Byte;
  Gbk, Big5: Integer;
  GbkOk, Big5Ok: Boolean;
begin
  Gbk := 0;
  Big5 := 0;
  I := 1;
  while I <= ALen do
  begin
    L := Byte(B[I]);
    if L < $80 then
    begin
      Inc(I);
      Continue;
    end;
    if (I = ALen) or (L = $80) or (L = $FF) then
    begin
      Dec(Gbk, 3);
      Dec(Big5, 3);
      Inc(I);
      Continue;
    end;
    T := Byte(B[I + 1]);
    GbkOk := (T >= $40) and (T <= $FE) and (T <> $7F);
    Big5Ok := (L <= $F9) and (((T >= $40) and (T <= $7E)) or ((T >= $A1) and (T <= $FE)));
    if GbkOk then
    begin
      if T < $A1 then Inc(Gbk)                       // GBK extension area
      else if (L >= $B0) and (L <= $D7) then Inc(Gbk, 2)   // GB2312 level 1
      else if (L >= $A1) and (L <= $F7) then Inc(Gbk);
    end
    else
      Dec(Gbk, 3);
    if Big5Ok then
    begin
      if (T < $A1) then Inc(Big5, 3)                 // trail 40-7E: only Big5 text has it often
      else if (L >= $A4) and (L <= $C6) then Inc(Big5, 2)  // Big5 level 1
      else if (L >= $A1) and (L <= $F9) then Inc(Big5);
    end
    else
      Dec(Big5, 3);
    Inc(I, 2);
  end;
  if Big5 > Gbk then Result := beBig5 else Result := beGBK;
end;

function DetectEncoding(const ABytes: RawByteString): TBookEncoding;
var
  Len, I, EvenZeros, OddZeros, EvenCount, OddCount: Integer;
  EvenOk, OddOk: Boolean;
begin
  if HasBom(ABytes, [$EF, $BB, $BF]) then Exit(beUTF8);
  if HasBom(ABytes, [$FF, $FE]) then Exit(beUTF16LE);
  if HasBom(ABytes, [$FE, $FF]) then Exit(beUTF16BE);
  Len := Length(ABytes);
  if Len > cSampleSize then Len := cSampleSize;
  if Len = 0 then Exit(beUTF8);
  EvenZeros := 0;
  OddZeros := 0;
  for I := 0 to Len - 1 do
    if Byte(ABytes[I + 1]) = 0 then
      if Odd(I) then Inc(OddZeros) else Inc(EvenZeros);
  // The 30% threshold applies per byte parity; if both qualify the higher fraction wins.
  EvenCount := (Len + 1) div 2;
  OddCount := Len div 2;
  EvenOk := EvenZeros * 10 >= EvenCount * 3;
  OddOk := (OddCount > 0) and (OddZeros * 10 >= OddCount * 3);
  if EvenOk and OddOk then
  begin
    if EvenZeros * OddCount >= OddZeros * EvenCount then Exit(beUTF16BE);
    Exit(beUTF16LE);
  end;
  if EvenOk then Exit(beUTF16BE);
  if OddOk then Exit(beUTF16LE);
  if IsValidUtf8(ABytes, Len, Length(ABytes) > Len) then Exit(beUTF8);
  Result := GuessGbkOrBig5(ABytes, Len);
end;

function Utf16ToString(const B: RawByteString; AStart: Integer; ABigEndian: Boolean): UnicodeString;
var
  Count, I, P: Integer;
  Lo, Hi: Byte;
begin
  Count := (Length(B) - AStart + 1) div 2;
  SetLength(Result, Count);
  P := AStart;
  for I := 1 to Count do
  begin
    if ABigEndian then
    begin
      Hi := Byte(B[P]);
      Lo := Byte(B[P + 1]);
    end
    else
    begin
      Lo := Byte(B[P]);
      Hi := Byte(B[P + 1]);
    end;
    Result[I] := WideChar((Hi shl 8) or Lo);
    Inc(P, 2);
  end;
end;

function Utf8ToString(const B: RawByteString; AStart: Integer): UnicodeString;
begin
  Result := UTF8Decode(Copy(B, AStart, MaxInt));
end;

function DecodeBytes(const ABytes: RawByteString; AEncoding: TBookEncoding;
  out AUsed: TBookEncoding): UnicodeString;
var
  Start: Integer;
begin
  AUsed := AEncoding;
  if AUsed = beAuto then AUsed := DetectEncoding(ABytes);
  case AUsed of
    beUTF8:
      begin
        Start := 1;
        if HasBom(ABytes, [$EF, $BB, $BF]) then Start := 4;
        Result := Utf8ToString(ABytes, Start);
      end;
    beUTF16LE:
      begin
        Start := 1;
        if HasBom(ABytes, [$FF, $FE]) then Start := 3;
        Result := Utf16ToString(ABytes, Start, False);
      end;
    beUTF16BE:
      begin
        Start := 1;
        if HasBom(ABytes, [$FE, $FF]) then Start := 3;
        Result := Utf16ToString(ABytes, Start, True);
      end;
    beGBK:
      Result := UTF8Decode(CP936ToUTF8(ABytes));
    beBig5:
      Result := UTF8Decode(CP950ToUTF8(ABytes));
  end;
end;

function EncodingToName(AEncoding: TBookEncoding): string;
begin
  Result := cNames[AEncoding];
end;

function NameToEncoding(const AName: string): TBookEncoding;
var
  E: TBookEncoding;
begin
  for E := Low(TBookEncoding) to High(TBookEncoding) do
    if SameText(AName, cNames[E]) then Exit(E);
  Result := beAuto;
end;

end.
