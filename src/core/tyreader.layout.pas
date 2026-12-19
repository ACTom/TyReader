unit tyreader.layout;

{$mode objfpc}{$H+}

interface

type
  TCharWidthFunc = function(ACodePoint: Cardinal): Integer of object;   // px

  TLineSpan = record
    Start: Integer;    // 0-based offset into the document text
    Len: Integer;      // UTF-16 units drawn on this line
    Indent: Integer;   // px before the first glyph
  end;
  TLineSpans = array of TLineSpan;

  TLayoutParams = record
    Width: Integer;          // px available for text
    IndentChars: Integer;    // first-line indent, in widths of U+4E2D
    LetterSpacing: Integer;  // px added after every glyph
  end;

function BreakParagraph(const AText: UnicodeString; AStart, AEnd: Integer;
  const AParams: TLayoutParams; AWidthOf: TCharWidthFunc): TLineSpans;
function IsNoLineStart(ACodePoint: Cardinal): Boolean;
{ The code point at 0-based offset P, as the layout reads it: a surrogate pair whose two halves
  are both before AEnd is one character; a lone half is a character of its own. ALen receives
  its length in UTF-16 units. The view draws the glyphs with it. }
function CodePointAt(const AText: UnicodeString; P, AEnd: Integer; out ALen: Integer): Cardinal;
  inline;

implementation

function IsNoLineStart(ACodePoint: Cardinal): Boolean;
begin
  case ACodePoint of
    $FF0C, $3002, $3001, $FF1B, $FF1A, $FF1F, $FF01, $FF09, $3015, $FF3D,
    $FF5D, $300B, $3009, $300D, $300F, $201D, $2019, $2026, $2014, $00B7,
    Ord(','), Ord('.'), Ord(';'), Ord(':'), Ord('?'), Ord('!'), Ord(')'),
    Ord(']'), Ord('}'):
      Result := True;
  else
    Result := False;
  end;
end;

function IsWordChar(ACodePoint: Cardinal): Boolean; inline;
begin
  Result := ((ACodePoint >= Ord('a')) and (ACodePoint <= Ord('z')))
    or ((ACodePoint >= Ord('A')) and (ACodePoint <= Ord('Z')))
    or ((ACodePoint >= Ord('0')) and (ACodePoint <= Ord('9')))
    or ((ACodePoint >= $00C0) and (ACodePoint <= $024F));
end;

function IsBlankChar(AUnit: WideChar): Boolean; inline;
begin
  Result := (AUnit = #$0020) or (AUnit = #$3000) or (AUnit = #$00A0);
end;

function CodePointAt(const AText: UnicodeString; P, AEnd: Integer; out ALen: Integer): Cardinal;
var
  Hi, Lo: Cardinal;
begin
  Hi := Ord(AText[P + 1]);
  ALen := 1;
  Result := Hi;
  if (Hi >= $D800) and (Hi <= $DBFF) and (P + 1 < AEnd) then
  begin
    Lo := Ord(AText[P + 2]);
    if (Lo >= $DC00) and (Lo <= $DFFF) then
    begin
      Result := $10000 + ((Hi - $D800) shl 10) + (Lo - $DC00);
      ALen := 2;
    end;
  end;
end;

function BreakParagraph(const AText: UnicodeString; AStart, AEnd: Integer;
  const AParams: TLayoutParams; AWidthOf: TCharWidthFunc): TLineSpans;
const
  MaxPunctRun = 4;
var
  Count: Integer;
  LineStart, LineEnd, NextStart, BreakAt, P, N, Q, R, Run, Indent, CurW, LastBreak: Integer;
  Cp: Cardinal;
  GlyphW: Integer;
  CanBreak, PrevWord, IsFirstLine, Overflowed: Boolean;

  procedure Emit(AStartAt, ALen, AIndent: Integer);
  begin
    if Count = Length(Result) then
      SetLength(Result, Count * 2 + 16);
    Result[Count].Start := AStartAt;
    Result[Count].Len := ALen;
    Result[Count].Indent := AIndent;
    Inc(Count);
  end;

  // start of the glyph that ends at AEndAt; a surrogate pair is one glyph
  function GlyphBefore(AEndAt: Integer): Integer;
  begin
    Result := AEndAt - 1;
    if (Result > LineStart) and (Ord(AText[Result + 1]) >= $DC00) and (Ord(AText[Result + 1]) <= $DFFF)
      and (Ord(AText[Result]) >= $D800) and (Ord(AText[Result]) <= $DBFF) then
      Dec(Result);
  end;

  // AEndAt without the spaces before it
  function TrimmedEnd(AEndAt: Integer): Integer;
  begin
    Result := AEndAt;
    while (Result > LineStart) and (AText[Result] = ' ') do
      Dec(Result);
  end;

begin
  Result := nil;
  Count := 0;
  LineStart := AStart;
  while (LineStart < AEnd) and IsBlankChar(AText[LineStart + 1]) do
    Inc(LineStart);
  if LineStart >= AEnd then
    Exit;  // blank paragraph
  Indent := 0;
  if AParams.IndentChars > 0 then
    Indent := AParams.IndentChars * AWidthOf($4E2D)
  else
    LineStart := AStart;  // no indent: leading whitespace is kept
  IsFirstLine := True;

  while LineStart < AEnd do
  begin
    if IsFirstLine then CurW := Indent else CurW := 0;
    LastBreak := -1;
    PrevWord := False;
    Overflowed := False;
    BreakAt := AEnd;
    P := LineStart;
    while P < AEnd do
    begin
      Cp := CodePointAt(AText, P, AEnd, N);
      GlyphW := AWidthOf(Cp) + AParams.LetterSpacing;
      CanBreak := (P > LineStart) and not (PrevWord and IsWordChar(Cp));
      if (P > LineStart) and (CurW + GlyphW > AParams.Width) then
      begin
        if CanBreak then
          BreakAt := P
        else if LastBreak > LineStart then
          BreakAt := LastBreak
        else
          BreakAt := P;  // a word wider than the line
        Overflowed := True;
        Break;
      end;
      if CanBreak then
        LastBreak := P;
      Inc(CurW, GlyphW);
      PrevWord := IsWordChar(Cp);
      Inc(P, N);
    end;

    if not Overflowed then
    begin
      Emit(LineStart, AEnd - LineStart, Indent * Ord(IsFirstLine));
      Break;
    end;

    // spaces at the break belong to neither line
    LineEnd := BreakAt;
    while (LineEnd > LineStart) and (AText[LineEnd] = ' ') do
      Dec(LineEnd);
    if LineEnd = LineStart then
      LineEnd := BreakAt;
    NextStart := BreakAt;
    while (NextStart < AEnd) and (AText[NextStart + 1] = ' ') do
      Inc(NextStart);

    // kinsoku: when the next line would start with a no-line-start glyph, the run of such
    // glyphs at the end of this line (at most MaxPunctRun) and the glyph before it (a whole
    // Latin word, unless that is the line) move down with it; at least one glyph stays
    if (NextStart < AEnd) and IsNoLineStart(CodePointAt(AText, NextStart, AEnd, N)) then
    begin
      Q := LineEnd;
      Run := 0;
      while (Q > LineStart) and (Run <= MaxPunctRun) do
      begin
        R := GlyphBefore(Q);
        if not IsNoLineStart(CodePointAt(AText, R, AEnd, N)) then
          Break;
        Q := R;
        Inc(Run);
      end;
      Q := TrimmedEnd(Q);
      if (Run <= MaxPunctRun) and (Q > LineStart) then
      begin
        Q := GlyphBefore(Q);
        if IsWordChar(Ord(AText[Q + 1])) then
        begin
          R := Q;
          while (R > LineStart) and IsWordChar(Ord(AText[R])) do
            Dec(R);
          if TrimmedEnd(R) > LineStart then
            Q := R;
        end;
        if TrimmedEnd(Q) > LineStart then
        begin
          LineEnd := TrimmedEnd(Q);
          NextStart := Q;
        end;
      end;
    end;

    Emit(LineStart, LineEnd - LineStart, Indent * Ord(IsFirstLine));
    IsFirstLine := False;
    LineStart := NextStart;
  end;

  SetLength(Result, Count);
end;

end.
