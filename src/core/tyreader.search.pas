unit tyreader.search;

{$mode objfpc}{$H+}

interface

type
  TSearchHit = record
    Position: Integer;
    Length: Integer;      // always > 0
  end;
  TSearchHits = array of TSearchHit;

const
  MaxSearchHits = 100000;

{ All non-overlapping matches, in order. Plain text: ASCII letters match either case.
  Regex: uregexpr with ModifierI on (a pattern may turn it off with (?-i)); a match of length
  0 is not a hit and the search moves on one character. False with AError when AQuery is ''
  or the pattern does not compile. ATruncated: the search stopped at MaxSearchHits. }
function FindAll(const AText, AQuery: UnicodeString; ARegex: Boolean;
  out AHits: TSearchHits; out ATruncated: Boolean; out AError: string): Boolean;
{ The first hit with Position > APos, wrapping to 0 past the last; -1 when AHits is empty. }
function NextHit(const AHits: TSearchHits; APos: Integer): Integer;
{ The last hit with Position < APos, wrapping to the last before the first; -1 when empty. }
function PrevHit(const AHits: TSearchHits; APos: Integer): Integer;
{ What the user typed into "jump to": blanks around it are ignored. 'N%' or 'N％' with N a
  decimal 0..100 ('.' as separator, blanks allowed before the sign) is that share of
  ATextLength, rounded. A whole number is a character offset, clamped to ATextLength.
  False for anything else (negative, above 100 %, letters, empty). }
function ParseJumpTarget(const AInput: string; ATextLength: Integer; out APos: Integer): Boolean;

implementation

uses
  SysUtils, uregexpr;

// True when the pattern holds a letter that has another case. TRegExpr drops its start-character
// shortcut while ModifierI is on (about 20 times slower over a book), so a pattern without such a
// letter (all Chinese, say) loses nothing by running case-sensitive.
function HasCasedLetter(const S: UnicodeString): Boolean;
var
  I: Integer;
  C: UnicodeString;
begin
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if WideLowerCase(C) <> WideUpperCase(C) then
      Exit(True);
  end;
  Result := False;
end;

function FoldAscii(const S: UnicodeString): UnicodeString;
var
  I: Integer;
begin
  Result := S;
  UniqueString(Result);
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := WideChar(Ord(Result[I]) + 32);
end;

procedure AddHit(var AHits: TSearchHits; var ACount: Integer; APos, ALen: Integer);
begin
  if ACount = Length(AHits) then
    if ACount < 1024 then
      SetLength(AHits, 1024)
    else
      SetLength(AHits, ACount * 2);
  AHits[ACount].Position := APos;
  AHits[ACount].Length := ALen;
  Inc(ACount);
end;

function FindAll(const AText, AQuery: UnicodeString; ARegex: Boolean;
  out AHits: TSearchHits; out ATruncated: Boolean; out AError: string): Boolean;
var
  Count, P, Next, QLen: Integer;
  Text, Query: UnicodeString;
  Re: TRegExpr;
begin
  AHits := nil;
  ATruncated := False;
  AError := '';
  Count := 0;
  if AQuery = '' then
  begin
    AError := 'empty query';
    Exit(False);
  end;
  if not ARegex then
  begin
    Text := FoldAscii(AText);
    Query := FoldAscii(AQuery);
    QLen := Length(Query);
    P := Pos(Query, Text);
    while P > 0 do
    begin
      if Count >= MaxSearchHits then
      begin
        ATruncated := True;
        Break;
      end;
      AddHit(AHits, Count, P - 1, QLen);
      P := Pos(Query, Text, P + QLen);
    end;
  end
  else
  begin
    Re := TRegExpr.Create;
    try
      Re.ModifierI := HasCasedLetter(AQuery);
      try
        Re.Expression := AQuery;
        Re.Compile;
      except
        on E: Exception do
        begin
          AError := E.Message;
          if AError = '' then
            AError := 'invalid pattern';
          Exit(False);
        end;
      end;
      Re.InputString := AText;
      Next := 1;
      while (Next <= Length(AText)) and Re.ExecPos(Next) do
      begin
        P := Re.MatchPos[0];
        if Re.MatchLen[0] = 0 then
        begin
          // an empty match is never a hit; step on one character
          Next := P + 1;
          Continue;
        end;
        if Count >= MaxSearchHits then
        begin
          ATruncated := True;
          Break;
        end;
        AddHit(AHits, Count, P - 1, Re.MatchLen[0]);
        Next := P + Re.MatchLen[0];
      end;
    finally
      Re.Free;
    end;
  end;
  SetLength(AHits, Count);
  Result := True;
end;

function NextHit(const AHits: TSearchHits; APos: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  if Length(AHits) = 0 then
    Exit(-1);
  // first index with Position > APos
  Lo := 0;
  Hi := Length(AHits);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if AHits[Mid].Position > APos then
      Hi := Mid
    else
      Lo := Mid + 1;
  end;
  if Lo >= Length(AHits) then
    Lo := 0;
  Result := Lo;
end;

function PrevHit(const AHits: TSearchHits; APos: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  if Length(AHits) = 0 then
    Exit(-1);
  // first index with Position >= APos; the one before it is the answer
  Lo := 0;
  Hi := Length(AHits);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if AHits[Mid].Position >= APos then
      Hi := Mid
    else
      Lo := Mid + 1;
  end;
  if Lo = 0 then
    Result := Length(AHits) - 1
  else
    Result := Lo - 1;
end;

function ParseJumpTarget(const AInput: string; ATextLength: Integer; out APos: Integer): Boolean;
var
  S: UnicodeString;
  I, N, FracDigits: Integer;
  Percent: Boolean;
  Num: UnicodeString;
  Ch: WideChar;
  Value: Double;
  Frac, Scale: Double;
  SawDot: Boolean;
begin
  Result := False;
  APos := 0;
  S := Trim(UTF8Decode(AInput));
  // also trim ideographic space
  while (S <> '') and (S[1] = #$3000) do Delete(S, 1, 1);
  while (S <> '') and (S[Length(S)] = #$3000) do Delete(S, Length(S), 1);
  S := Trim(S);
  if S = '' then
    Exit;
  Percent := False;
  N := Length(S);
  if (S[N] = '%') or (S[N] = #$FF05) then
  begin
    Percent := True;
    Delete(S, N, 1);
    S := Trim(S);
  end;
  if S = '' then
    Exit;
  Num := S;
  Frac := 0;
  Scale := 1;
  SawDot := False;
  FracDigits := 0;
  Value := 0;
  for I := 1 to Length(Num) do
  begin
    Ch := Num[I];
    if (Ch >= '0') and (Ch <= '9') then
    begin
      if SawDot then
      begin
        Scale := Scale / 10;
        Frac := Frac + (Ord(Ch) - 48) * Scale;
        Inc(FracDigits);
      end
      else
      begin
        if Value > 1e12 then
          Value := 1e12  // saturate; any huge number clamps anyway
        else
          Value := Value * 10 + (Ord(Ch) - 48);
      end;
    end
    else if (Ch = '.') and Percent and not SawDot then
      SawDot := True
    else
      Exit;
  end;
  if SawDot and (FracDigits = 0) then
    Exit;
  if Percent then
  begin
    Value := Value + Frac;
    if Value > 100 then
      Exit;
    APos := Round(Value * ATextLength / 100);
  end
  else
  begin
    if Value >= ATextLength then
      APos := ATextLength
    else
      APos := Trunc(Value);
  end;
  if APos > ATextLength then
    APos := ATextLength;
  if APos < 0 then
    APos := 0;
  Result := True;
end;

end.
