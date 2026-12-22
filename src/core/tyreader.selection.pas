unit tyreader.selection;

{$mode objfpc}{$H+}{$modeswitch advancedrecords}

{ The text the reader has marked: an anchor, a character, phrase or paragraph wide, and the unit
  the pointer is on, with everything between them. Positions are the document's (UTF-16 units
  from 0). }

interface

type
  TSelectUnit = (suChar, suPhrase, suPara);

  TTextSelection = record
  private
    FAnchored: Boolean;
    FUnit: TSelectUnit;
    FAnchorStart, FAnchorStop: Integer;   // the unit the selection began with
    FStart, FStop: Integer;
  public
    procedure Clear;
    { Begins at APos with the unit there; by characters the selection is empty until extended. }
    procedure Start(const AText: UnicodeString; APos: Integer; AUnit: TSelectUnit = suChar);
    { From the anchor through APos and the unit there; without an anchor begins at APos. }
    procedure ExtendTo(const AText: UnicodeString; APos: Integer);
    procedure SelectAll(ALength: Integer);
    function IsEmpty: Boolean;
    function Length: Integer;
    function Contains(APos: Integer): Boolean;
    property MarksBy: TSelectUnit read FUnit;
    property First: Integer read FStart;
    property Last: Integer read FStop;     // the position after the last character
  end;

{ The unit around the character at APos: the character's boundary itself (suChar); a phrase:
  Chinese up to the next punctuation, blank or line's end, a Latin word, or a run of the same
  sort of punctuation or blanks; or the paragraph without its line break. At the end of a
  paragraph the unit before it. }
procedure UnitAt(const AText: UnicodeString; APos: Integer; AUnit: TSelectUnit;
  out AStart, AStop: Integer);
{ AText without the blanks and line breaks at its ends, the ideographic space among them. }
function WithoutOuterBlanks(const AText: UnicodeString): UnicodeString;

implementation

type
  TCharKind = (ckBreak, ckBlank, ckPunct, ckLatin, ckText);

function KindOf(C: WideChar): TCharKind;
begin
  case Ord(C) of
    $0A: Result := ckBreak;
    $09, $20, $A0, $3000: Result := ckBlank;
    Ord('0')..Ord('9'), Ord('A')..Ord('Z'), Ord('a')..Ord('z'), Ord('_'),
    $00C0..$00D6, $00D8..$00F6, $00F8..$024F: Result := ckLatin;
    $21..$2F, $3A..$40, $5B..$5E, $60, $7B..$7E, $00A1..$00BF, $00D7, $00F7,
    $2010..$2027, $2030..$205E, $3001..$3003, $3008..$3011, $3014..$301F, $30FB,
    $FE30..$FE4F, $FF01..$FF0F, $FF1A..$FF20, $FF3B..$FF40, $FF5B..$FF65: Result := ckPunct;
  else
    Result := ckText;
  end;
end;

procedure UnitAt(const AText: UnicodeString; APos: Integer; AUnit: TSelectUnit;
  out AStart, AStop: Integer);
var
  N, At: Integer;
  Kind: TCharKind;

  function Belongs(P: Integer): Boolean;   // the character at P, 0-based
  var
    K: TCharKind;
  begin
    K := KindOf(AText[P + 1]);
    if AUnit = suPara then
      Exit(K <> ckBreak);
    Result := K = Kind;
    if (Kind = ckText) and (K = ckLatin) then   // 第3章 is one phrase
      Result := True;
  end;

begin
  N := System.Length(AText);
  if APos < 0 then
    APos := 0
  else if APos > N then
    APos := N;
  AStart := APos;
  AStop := APos;
  if (AUnit = suChar) or (N = 0) then
    Exit;
  At := APos;
  if (At = N) or (KindOf(AText[At + 1]) = ckBreak) then
  begin
    if (At = 0) or (KindOf(AText[At]) = ckBreak) then
      Exit;   // an empty paragraph
    Dec(At);
  end;
  Kind := KindOf(AText[At + 1]);
  // a word in a Chinese phrase was meant by itself: only the Chinese around it takes it in
  AStart := At;
  while (AStart > 0) and Belongs(AStart - 1) do
    Dec(AStart);
  AStop := At + 1;
  while (AStop < N) and Belongs(AStop) do
    Inc(AStop);
end;

function WithoutOuterBlanks(const AText: UnicodeString): UnicodeString;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(AText);
  while (A <= B) and (KindOf(AText[A]) in [ckBreak, ckBlank]) do
    Inc(A);
  while (B >= A) and (KindOf(AText[B]) in [ckBreak, ckBlank]) do
    Dec(B);
  Result := Copy(AText, A, B - A + 1);
end;

procedure TTextSelection.Clear;
begin
  FAnchored := False;
  FUnit := suChar;
  FAnchorStart := 0;
  FAnchorStop := 0;
  FStart := 0;
  FStop := 0;
end;

procedure TTextSelection.Start(const AText: UnicodeString; APos: Integer; AUnit: TSelectUnit);
begin
  FAnchored := True;
  FUnit := AUnit;
  UnitAt(AText, APos, AUnit, FAnchorStart, FAnchorStop);
  FStart := FAnchorStart;
  FStop := FAnchorStop;
end;

procedure TTextSelection.ExtendTo(const AText: UnicodeString; APos: Integer);
var
  A, B: Integer;
begin
  if not FAnchored then
  begin
    Start(AText, APos);
    Exit;
  end;
  UnitAt(AText, APos, FUnit, A, B);
  FStart := FAnchorStart;
  if A < FStart then
    FStart := A;
  FStop := FAnchorStop;
  if B > FStop then
    FStop := B;
end;

procedure TTextSelection.SelectAll(ALength: Integer);
begin
  FAnchored := True;
  FUnit := suChar;
  FAnchorStart := 0;
  FAnchorStop := 0;
  FStart := 0;
  FStop := ALength;
end;

function TTextSelection.IsEmpty: Boolean;
begin
  Result := FStop <= FStart;
end;

function TTextSelection.Length: Integer;
begin
  Result := FStop - FStart;
end;

function TTextSelection.Contains(APos: Integer): Boolean;
begin
  Result := (APos >= FStart) and (APos < FStop);
end;

end.
