program genhantable;

{ Writes src/core/tyreader.hantable.inc: the simplified/traditional character tables of
  tyreader.hanconv. Windows only (LCMapStringEx, Vista and later); run it once and commit its
  output with it. The product never runs it: every platform uses the committed table.

  Every character of U+3400-U+4DBF, U+4E00-U+9FFF and U+F900-U+FAFF is mapped with
  LCMapStringEx('zh-CN', LCMAP_TRADITIONAL_CHINESE) and LCMAP_SIMPLIFIED_CHINESE; a character
  is listed when the result is exactly one UTF-16 unit and differs from it, so a conversion
  never changes the length of a text. Then the Overrides below replace or add the pairs where
  Windows is clearly wrong; they are listed in the generated file's header.

  Usage: genhantable [output file]   (default: ..\src\core\tyreader.hantable.inc next to the
  program) }

{$mode objfpc}{$H+}

uses
  Windows, SysUtils, Classes;

const
  Locale: UnicodeString = 'zh-CN';
  LCMAP_SIMPLIFIED_CHINESE = $02000000;
  LCMAP_TRADITIONAL_CHINESE = $04000000;
  PairsPerLine = 6;

type
  TPair = array[0..1] of Word;
  TPairs = array of TPair;
  TOverride = record
    Flags: DWORD;   // the table it fixes
    Src, Dst: Word;
    Why: string;
  end;

const
  { Clear errors of LCMapStringEx, fixed here and not in the generated file. 后 is left alone in
    the traditional table: it is 后 in 皇后 and 後 in 以後, and one character cannot tell. }
  Overrides: array[0..2] of TOverride = (
    // 後 -> 后: Windows keeps 後 in simplified text
    (Flags: LCMAP_SIMPLIFIED_CHINESE; Src: $5F8C; Dst: $540E;
     Why: 'Windows keeps it unchanged'),
    // 絳 -> 绛: Windows gives 绦 (whose traditional is 絛), though its own traditional table
    // maps 绛 to 絳
    (Flags: LCMAP_SIMPLIFIED_CHINESE; Src: $7D73; Dst: $7EDB;
     Why: 'Windows gives U+7EE6, the simplified form of U+7D5B'),
    // 绦 -> 絛: Windows gives 絳 (the traditional of 绛), though its own simplified table maps
    // 絛 to 绦
    (Flags: LCMAP_TRADITIONAL_CHINESE; Src: $7EE6; Dst: $7D5B;
     Why: 'Windows gives U+7D73, the traditional form of U+7EDB'));

// not in FPC 3.2.2's Windows unit
function LCMapStringEx(lpLocaleName: PWideChar; dwMapFlags: DWORD; lpSrcStr: PWideChar;
  cchSrc: Integer; lpDestStr: PWideChar; cchDest: Integer; lpVersionInformation: Pointer;
  lpReserved: Pointer; sortHandle: LPARAM): Integer; stdcall;
  external 'kernel32.dll' name 'LCMapStringEx';

function Collect(AFlags: DWORD): TPairs;
const
  Ranges: array[0..2, 0..1] of Word = (($3400, $4DBF), ($4E00, $9FFF), ($F900, $FAFF));
var
  R, N: Integer;
  C: Cardinal;
  Src: WideChar;
  Dest: array[0..7] of WideChar;
  Len: Integer;
begin
  Result := nil;
  N := 0;
  for R := 0 to High(Ranges) do
    for C := Ranges[R, 0] to Ranges[R, 1] do
    begin
      Src := WideChar(C);
      Len := LCMapStringEx(PWideChar(Locale), AFlags, @Src, 1, @Dest[0], Length(Dest), nil,
        nil, 0);
      if Len = 0 then
        raise Exception.CreateFmt('LCMapStringEx failed for U+%.4X (error %d)',
          [C, GetLastError]);
      if (Len = 1) and (Word(Dest[0]) <> C)
        and not ((Word(Dest[0]) >= $D800) and (Word(Dest[0]) <= $DFFF)) then
      begin
        if N = Length(Result) then
          SetLength(Result, N * 2 + 1024);
        Result[N][0] := C;
        Result[N][1] := Word(Dest[0]);
        Inc(N);
      end;
    end;
  SetLength(Result, N);
end;

{ The pairs with every override for AFlags applied: an existing pair replaced, a missing one
  inserted where it sorts. }
function ApplyOverrides(const APairs: TPairs; AFlags: DWORD): TPairs;
var
  I, J, K: Integer;
begin
  Result := Copy(APairs);
  for I := 0 to High(Overrides) do
  begin
    if Overrides[I].Flags <> AFlags then
      Continue;
    J := 0;
    while (J < Length(Result)) and (Result[J][0] < Overrides[I].Src) do
      Inc(J);
    if (J < Length(Result)) and (Result[J][0] = Overrides[I].Src) then
      Result[J][1] := Overrides[I].Dst
    else
    begin
      SetLength(Result, Length(Result) + 1);
      for K := High(Result) downto J + 1 do
        Result[K] := Result[K - 1];
      Result[J][0] := Overrides[I].Src;
      Result[J][1] := Overrides[I].Dst;
    end;
  end;
end;

procedure WriteOverrides(AOut: TStrings; AFlags: DWORD; const AName: string);
var
  I: Integer;
begin
  for I := 0 to High(Overrides) do
    if Overrides[I].Flags = AFlags then
      AOut.Add(Format('    %s: U+%.4X -> U+%.4X (%s)', [AName, Overrides[I].Src,
        Overrides[I].Dst, Overrides[I].Why]));
end;

procedure WriteTable(AOut: TStrings; const AName: string; const APairs: TPairs);
var
  I: Integer;
  Line: string;
begin
  AOut.Add(Format('  %s: array[0..%d] of array[0..1] of Word = (', [AName, High(APairs)]));
  Line := '';
  for I := 0 to High(APairs) do
  begin
    Line := Line + Format('($%.4X, $%.4X)', [APairs[I][0], APairs[I][1]]);
    if I < High(APairs) then
      Line := Line + ',';
    if ((I + 1) mod PairsPerLine = 0) or (I = High(APairs)) then
    begin
      AOut.Add('    ' + Line);
      Line := '';
    end
    else
      Line := Line + ' ';
  end;
  AOut.Add('  );');
end;

var
  ToTrad, ToSimp: TPairs;
  OutName: string;
  Lines: TStringList;
begin
  if ParamCount >= 1 then
    OutName := ParamStr(1)
  else
    OutName := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'src' + PathDelim + 'core'
      + PathDelim + 'tyreader.hantable.inc';
  ToTrad := ApplyOverrides(Collect(LCMAP_TRADITIONAL_CHINESE), LCMAP_TRADITIONAL_CHINESE);
  ToSimp := ApplyOverrides(Collect(LCMAP_SIMPLIFIED_CHINESE), LCMAP_SIMPLIFIED_CHINESE);
  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.Add('{ Generated by tools/genhantable.lpr on ' + FormatDateTime('yyyy-mm-dd', Now)
      + '. Do not edit by hand: run the program again.');
    Lines.Add('  Each character of U+3400-U+4DBF, U+4E00-U+9FFF and U+F900-U+FAFF mapped with');
    Lines.Add('  LCMapStringEx(''zh-CN'', LCMAP_TRADITIONAL_CHINESE) and LCMAP_SIMPLIFIED_CHINESE;');
    Lines.Add('  listed when the result is one UTF-16 unit that differs from it. Sorted by the');
    Lines.Add('  original character. Then these overrides of clear Windows errors (the list is in');
    Lines.Add('  the program):');
    WriteOverrides(Lines, LCMAP_TRADITIONAL_CHINESE, 'HanToTrad');
    WriteOverrides(Lines, LCMAP_SIMPLIFIED_CHINESE, 'HanToSimp');
    Lines.Add('  U+540E stays unconverted in HanToTrad: it is U+540E or U+5F8C by meaning.');
    Lines.Add(Format('  HanToTrad: %d pairs. HanToSimp: %d pairs. }', [Length(ToTrad),
      Length(ToSimp)]));
    Lines.Add('');
    Lines.Add('const');
    WriteTable(Lines, 'HanToTrad', ToTrad);
    Lines.Add('');
    WriteTable(Lines, 'HanToSimp', ToSimp);
    Lines.SaveToFile(OutName);
  finally
    Lines.Free;
  end;
  WriteLn(Format('%s: HanToTrad %d pairs, HanToSimp %d pairs', [OutName, Length(ToTrad),
    Length(ToSimp)]));
end.
