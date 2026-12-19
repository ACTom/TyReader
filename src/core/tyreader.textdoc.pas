unit tyreader.textdoc;

{$mode objfpc}{$H+}

interface

// CR LF, lone CR, U+2028 and U+2029 become LF; other units below U+0020 become spaces.
function NormalizeText(const S: UnicodeString): UnicodeString;
// A normalized text with the platform's line break (LineEnding) for every LF: as a text file
// or the clipboard has it.
function WithLineEndings(const AText: UnicodeString): UnicodeString;

type
  { A whole book as one normalized string plus an index of paragraph starts.
    All offsets are 0-based UTF-16 code-unit offsets into Text. }
  TTextDoc = class
  private
    FText: UnicodeString;
    FStarts: array of Integer;
    FParaCount: Integer;
    function GetLength: Integer;
    function GetParaCount: Integer;
    procedure BuildIndex;
  public
    constructor Create(const ARawText: UnicodeString);
    function ParaStart(AIndex: Integer): Integer;
    function ParaEnd(AIndex: Integer): Integer;
    function ParaAt(APos: Integer): Integer;
    function IsBlankPara(AIndex: Integer): Boolean;
    { The text from APos (clamped to 0..Length): leading blanks (space, tab, U+3000, U+00A0, LF)
      skipped, every LF turned into a space, at most AMaxChars characters (a surrogate pair counts
      as one and is never split). }
    function Excerpt(APos, AMaxChars: Integer): UnicodeString;
    property Text: UnicodeString read FText;
    property Length: Integer read GetLength;
    property ParaCount: Integer read GetParaCount;
  end;

implementation

function NormalizeText(const S: UnicodeString): UnicodeString;
var
  I, O, N: Integer;
  C: WideChar;
begin
  N := System.Length(S);
  SetLength(Result, N);
  O := 0;
  I := 1;
  while I <= N do
  begin
    C := S[I];
    case C of
      #13:
        begin
          Inc(O);
          Result[O] := #10;
          if (I < N) and (S[I + 1] = #10) then
            Inc(I);
        end;
      #10, WideChar($2028), WideChar($2029):
        begin
          Inc(O);
          Result[O] := #10;
        end;
      #0..#9, #11, #12, #14..#31:
        begin
          Inc(O);
          Result[O] := ' ';
        end;
    else
      Inc(O);
      Result[O] := C;
    end;
    Inc(I);
  end;
  SetLength(Result, O);
end;

function WithLineEndings(const AText: UnicodeString): UnicodeString;
var
  Eol: UnicodeString;
  I, J, O, Breaks: Integer;
begin
  Eol := UnicodeString(LineEnding);
  if Eol = #10 then
    Exit(AText);
  // sized once: a book has a break in every paragraph
  Breaks := 0;
  for I := 1 to System.Length(AText) do
    if AText[I] = #10 then
      Inc(Breaks);
  SetLength(Result, System.Length(AText) + Breaks * (System.Length(Eol) - 1));
  O := 0;
  for I := 1 to System.Length(AText) do
    if AText[I] = #10 then
      for J := 1 to System.Length(Eol) do
      begin
        Inc(O);
        Result[O] := Eol[J];
      end
    else
    begin
      Inc(O);
      Result[O] := AText[I];
    end;
end;

constructor TTextDoc.Create(const ARawText: UnicodeString);
begin
  inherited Create;
  FText := NormalizeText(ARawText);
  BuildIndex;
end;

procedure TTextDoc.BuildIndex;
var
  I, N, Cap: Integer;
begin
  Cap := 1024;
  SetLength(FStarts, Cap);
  FStarts[0] := 0;
  FParaCount := 1;
  N := System.Length(FText);
  for I := 1 to N do
    if FText[I] = #10 then
    begin
      if FParaCount = Cap then
      begin
        Cap := Cap * 2;
        SetLength(FStarts, Cap);
      end;
      FStarts[FParaCount] := I;  // offset of the unit after this LF (I is 1-based)
      Inc(FParaCount);
    end;
  SetLength(FStarts, FParaCount);
end;

function TTextDoc.GetLength: Integer;
begin
  Result := System.Length(FText);
end;

function TTextDoc.GetParaCount: Integer;
begin
  Result := FParaCount;
end;

function TTextDoc.ParaStart(AIndex: Integer): Integer;
begin
  Result := FStarts[AIndex];
end;

function TTextDoc.ParaEnd(AIndex: Integer): Integer;
begin
  if AIndex + 1 < FParaCount then
    Result := FStarts[AIndex + 1] - 1
  else
    Result := System.Length(FText);
end;

function TTextDoc.ParaAt(APos: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  if APos < 0 then
    APos := 0;
  Lo := 0;
  Hi := FParaCount - 1;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if FStarts[Mid] <= APos then
      Lo := Mid
    else
      Hi := Mid - 1;
  end;
  Result := Lo;
end;

function TTextDoc.IsBlankPara(AIndex: Integer): Boolean;
var
  I, E: Integer;
  C: WideChar;
begin
  E := ParaEnd(AIndex);
  for I := ParaStart(AIndex) to E - 1 do
  begin
    C := FText[I + 1];
    if (C <> ' ') and (C <> WideChar($3000)) and (C <> WideChar($00A0)) then
      Exit(False);
  end;
  Result := True;
end;

function TTextDoc.Excerpt(APos, AMaxChars: Integer): UnicodeString;
var
  I, N, O, Taken, Cap: Integer;
  C: WideChar;
begin
  Result := '';
  N := System.Length(FText);
  if APos < 0 then
    APos := 0;
  if (APos >= N) or (AMaxChars <= 0) then
    Exit;
  I := APos + 1;
  while (I <= N) and ((FText[I] = ' ') or (FText[I] = #9) or (FText[I] = #10)
    or (FText[I] = WideChar($3000)) or (FText[I] = WideChar($00A0))) do
    Inc(I);
  // a character is at most two units, and no more units are taken than the text has left
  Cap := N - I + 1;
  if Int64(AMaxChars) * 2 < Cap then
    Cap := AMaxChars * 2;
  SetLength(Result, Cap);
  O := 0;
  Taken := 0;
  while (I <= N) and (Taken < AMaxChars) do
  begin
    C := FText[I];
    Inc(O);
    if C = #10 then
      Result[O] := ' '
    else
      Result[O] := C;
    if (C >= WideChar($D800)) and (C <= WideChar($DBFF)) and (I < N)
      and (FText[I + 1] >= WideChar($DC00)) and (FText[I + 1] <= WideChar($DFFF)) then
    begin
      Inc(I);
      Inc(O);
      Result[O] := FText[I];
    end;
    Inc(I);
    Inc(Taken);
  end;
  SetLength(Result, O);
end;

end.
