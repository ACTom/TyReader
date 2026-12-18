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
  SysUtils, CodepagesAsian;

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

type
  TDbcsTable = array[0..65535] of Word;
  PDbcsTable = ^TDbcsTable;

var
  GGbkTable, GBig5Table: PDbcsTable;

const
  // Codes of code page 936 that LazUtils maps to a computed private-use value
  // (see DBCSToUTF8 in LazUtils); the value is $E766 + the index in this list.
  cGbkUnordered: array[0..254] of Word = ($a2ab,$a2ac,$a2ad,$a2ae,$a2af,$a2b0,$a2e3,$a2e4,$a2ef,$a2f0,$a2fd,$a2fe,$a4f4,$a4f5,$a4f6,$a4f7,$a4f8,$a4f9,$a4fa,$a4fb,$a4fc,$a4fd,$a4fe,$a5f7,$a5f8,$a5f9,$a5fa,$a5fb,$a5fc,$a5fd,$a5fe,$a6b9,$a6ba,$a6bb,$a6bc,$a6bd,$a6be,$a6bf,$a6c0,$a6d9,$a6da,$a6db,$a6dc,$a6dd,$a6de,$a6df,$a6ec,$a6ed,$a6f3,$a6f6,$a6f7,$a6f8,$a6f9,$a6fa,$a6fb,$a6fc,$a6fd,$a6fe,$a7c2,$a7c3,$a7c4,$a7c5,$a7c6,$a7c7,$a7c8,$a7c9,$a7ca,$a7cb,$a7cc,$a7cd,$a7ce,$a7cf,$a7d0,$a7f2,$a7f3,$a7f4,$a7f5,$a7f6,$a7f7,$a7f8,$a7f9,$a7fa,$a7fb,$a7fc,$a7fd,$a7fe,$a896,$a897,$a898,$a899,$a89a,$a89b,$a89c,$a89d,$a89e,$a89f,$a8a0,$a8bc,$a8bf,$a8c1,$a8c2,$a8c3,$a8c4,$a8ea,$a8eb,$a8ec,$a8ed,$a8ee,$a8ef,$a8f0,$a8f1,$a8f2,$a8f3,$a8f4,$a8f5,$a8f6,$a8f7,$a8f8,$a8f9,$a8fa,$a8fb,$a8fc,$a8fd,$a8fe,$a958,$a95b,$a95d,$a95e,$a95f,$a989,$a98a,$a98b,$a98c,$a98d,$a98e,$a98f,$a990,$a991,$a992,$a993,$a994,$a995,$a997,$a998,$a999,$a99a,$a99b,$a99c,$a99d,$a99e,$a99f,$a9a0,$a9a1,$a9a2,$a9a3,$a9f0,$a9f1,$a9f2,$a9f3,$a9f4,$a9f5,$a9f6,$a9f7,$a9f8,$a9f9,$a9fa,$a9fb,$a9fc,$a9fd,$a9fe,$d7fa,$d7fb,$d7fc,$d7fd,$d7fe,$fe50,$fe51,$fe52,$fe53,$fe54,$fe55,$fe56,$fe57,$fe58,$fe59,$fe5a,$fe5b,$fe5c,$fe5d,$fe5e,$fe5f,$fe60,$fe61,$fe62,$fe63,$fe64,$fe65,$fe66,$fe67,$fe68,$fe69,$fe6a,$fe6b,$fe6c,$fe6d,$fe6e,$fe6f,$fe70,$fe71,$fe72,$fe73,$fe74,$fe75,$fe76,$fe77,$fe78,$fe79,$fe7a,$fe7b,$fe7c,$fe7d,$fe7e,$fe80,$fe81,$fe82,$fe83,$fe84,$fe85,$fe86,$fe87,$fe88,$fe89,$fe8a,$fe8b,$fe8c,$fe8d,$fe8e,$fe8f,$fe90,$fe91,$fe92,$fe93,$fe94,$fe95,$fe96,$fe97,$fe98,$fe99,$fe9a,$fe9b,$fe9c,$fe9d,$fe9e,$fe9f,$fea0);

{ Fills the private-use values LazUtils computes for double-byte codes that are
  not in the code page tables. A 0 entry means "no mapping". }
procedure FillGbkFallbacks(ATable: PDbcsTable);
var
  H, L, I: Integer;
begin
  for H := $81 to $FE do
    for L := $40 to $FE do
    begin
      if ATable^[(H shl 8) or L] <> 0 then Continue;
      if (H >= $AA) and (H <= $AF) and (L >= $A1) then
        ATable^[(H shl 8) or L] := $E000 + 94 * (H - $AA) + (L - $A1)
      else if (H >= $F8) and (L >= $A1) then
        ATable^[(H shl 8) or L] := $E234 + 94 * (H - $F8) + (L - $A1)
      else if (H >= $A1) and (H <= $A7) and (L <= $A0) then
        ATable^[(H shl 8) or L] := $E4C6 + 97 * (H - $A1) + (L - $40);
    end;
  for I := 0 to High(cGbkUnordered) do
    if ATable^[cGbkUnordered[I]] = 0 then
      ATable^[cGbkUnordered[I]] := $E766 + I;
end;

procedure FillBig5Fallbacks(ATable: PDbcsTable);
var
  H, L, Base: Integer;
begin
  for H := $81 to $FE do
  begin
    if (H >= $81) and (H <= $8D) then Base := $EEB8 + 157 * (H - $81)
    else if (H >= $8E) and (H <= $A0) then Base := $E311 + 157 * (H - $8E)
    else if (H >= $C6) and (H <= $C8) then Base := $F672 + 157 * (H - $C6)
    else if (H >= $FA) then Base := $E000 + 157 * (H - $FA)
    else Continue;
    for L := $40 to $FE do
    begin
      if ATable^[(H shl 8) or L] <> 0 then Continue;
      if (H >= $C6) and (H <= $C8) and (L < $A1) then Continue;
      if L < $80 then
        ATable^[(H shl 8) or L] := Base + (L - $40)
      else
        ATable^[(H shl 8) or L] := Base + (L - $62);
    end;
  end;
end;

{ Builds a direct lookup table (double-byte code -> UTF-16 unit) from LazUtils' tables. }
function BuildTable(const ACodes, AUni: array of Word; AGbk: Boolean): PDbcsTable;
var
  I: Integer;
begin
  New(Result);
  FillWord(Result^, Length(Result^), 0);
  for I := 0 to High(ACodes) do
    if ACodes[I] > $FF then
      Result^[ACodes[I]] := AUni[I];
  if AGbk then FillGbkFallbacks(Result) else FillBig5Fallbacks(Result);
end;

{ Decodes double-byte text. Damaged input stays visible and never eats its
  neighbours: a lead byte followed by a byte below $40 (no GBK/Big5 trail is that
  low) or by nothing becomes U+FFFD on its own, and an unmapped pair becomes one
  U+FFFD. Every case emits at most one unit per byte consumed, so the buffer
  sized to the input length is always large enough. }
function DecodeDbcs(const B: RawByteString; ATable: PDbcsTable): UnicodeString;
var
  I, N, O, Len: Integer;
  C, T: Byte;
  U: Word;
begin
  Len := Length(B);
  SetLength(Result, Len);
  O := 0;
  I := 1;
  while I <= Len do
  begin
    C := Byte(B[I]);
    Inc(O);
    if C < $80 then
    begin
      Result[O] := WideChar(C);
      Inc(I);
    end
    else if I = Len then
    begin
      Result[O] := #$FFFD;
      Inc(I);
    end
    else
    begin
      T := Byte(B[I + 1]);
      if T < $40 then
      begin
        Result[O] := #$FFFD;
        Inc(I);
      end
      else
      begin
        U := ATable^[(C shl 8) or T];
        if U <> 0 then Result[O] := WideChar(U) else Result[O] := #$FFFD;
        Inc(I, 2);
      end;
    end;
  end;
  N := O;
  SetLength(Result, N);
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
      begin
        if GGbkTable = nil then GGbkTable := BuildTable(CP936CC, Uni936C, True);
        Result := DecodeDbcs(ABytes, GGbkTable);
      end;
    beBig5:
      begin
        if GBig5Table = nil then GBig5Table := BuildTable(CP950CC, Uni950C, False);
        Result := DecodeDbcs(ABytes, GBig5Table);
      end;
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
