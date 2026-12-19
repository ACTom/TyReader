unit tyreader.hanconv;

{$mode objfpc}{$H+}

interface

type
  THanConversion = (hcNone, hcSimplified, hcTraditional);

{ HanToTrad, HanToSimp: (original, converted) pairs sorted by the original, generated once
  on Windows by tools/genhantable.lpr; every platform uses them. }
{$I tyreader.hantable.inc}

function HanConversionKey(A: THanConversion): string;              // 'none' | 'simplified' | 'traditional'
function HanConversionFromKey(const AKey: string): THanConversion;  // anything else: hcNone
{ One UTF-16 unit for one: Length(Result) = Length(S), so every position in a text stays where
  it was. Characters outside the tables, surrogates included, are kept. hcNone returns S. }
function ConvertHan(const S: UnicodeString; AMode: THanConversion): UnicodeString;

implementation

type
  THanMap = array[Word] of WideChar;

var
  // built at the first conversion: each unit maps to itself unless a table says otherwise
  MapsBuilt: Boolean = False;
  ToTrad, ToSimp: THanMap;

function HanConversionKey(A: THanConversion): string;
begin
  case A of
    hcSimplified: Result := 'simplified';
    hcTraditional: Result := 'traditional';
  else
    Result := 'none';
  end;
end;

function HanConversionFromKey(const AKey: string): THanConversion;
begin
  if AKey = 'simplified' then
    Result := hcSimplified
  else if AKey = 'traditional' then
    Result := hcTraditional
  else
    Result := hcNone;
end;

procedure BuildMaps;
var
  I: Integer;
begin
  for I := 0 to High(Word) do
  begin
    ToTrad[I] := WideChar(I);
    ToSimp[I] := WideChar(I);
  end;
  for I := 0 to High(HanToTrad) do
    ToTrad[HanToTrad[I][0]] := WideChar(HanToTrad[I][1]);
  for I := 0 to High(HanToSimp) do
    ToSimp[HanToSimp[I][0]] := WideChar(HanToSimp[I][1]);
  MapsBuilt := True;
end;

function ConvertHan(const S: UnicodeString; AMode: THanConversion): UnicodeString;
var
  Map: ^THanMap;
  Src, Dst: PWideChar;
  I, N: Integer;
begin
  N := Length(S);
  if (AMode = hcNone) or (N = 0) then
    Exit(S);
  if not MapsBuilt then
    BuildMaps;
  if AMode = hcTraditional then
    Map := @ToTrad
  else
    Map := @ToSimp;
  SetLength(Result, N);
  Src := PWideChar(S);
  Dst := PWideChar(Result);
  for I := 0 to N - 1 do
    Dst[I] := Map^[Word(Src[I])];
end;

end.
