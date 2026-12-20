unit tyreader.formats.umd;

{$mode objfpc}{$H+}

{ UMD books (the old Chinese mobile e-book format), text books only.

  Little endian. The magic $DE9A9B89, then, over and over:
    a block            '#', type UInt16, flags UInt8, total length UInt8 (these 5 bytes included), data;
    an additional block '$', check UInt32, total length UInt32 (these 9 bytes included), data.
  Used here: type $01 (data[0] 1 = text, 2 = comic); $83 (data: a check; the additional block of
  that check holds the chapters' byte offsets into the unpacked text, UInt32 each); $84 (data: a
  check; the additional block of that check holds the titles, [UInt8 byte count][UTF-16LE] over
  and over). After $84 or $0A, an additional block of another check than $84's is a piece of the
  text: zlib, UTF-16LE once unpacked, the pieces joined in file order. U+2029 breaks lines. }

interface

uses
  tyreader.encoding, tyreader.formats;

var
  { Unpacked text larger than this (bytes of UTF-16) makes the file damaged: a few bytes of zlib
    must not fill the memory. Tests lower it. }
  UmdMaxTextBytes: Int64 = 100 * 1024 * 1024;

{ The text and the chapters of a UMD text book; Encoding beUTF16LE, FixedEncoding. leUnreadable
  when the file cannot be read; leBadFormat for a comic, a file that is not UMD, a damaged one
  or one without text. Never raises. }
function ImportUmd(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;

implementation

uses
  Classes, SysUtils, zstream, tyreader.textdoc, tyreader.toc;

const
  UmdMagic = $DE9A9B89;
  TypeKind = $01;
  TypeContentId = $0A;
  TypeOffsets = $83;
  TypeTitles = $84;
  KindText = 1;
  InflateStep = 65536;

type
  EUmdDamaged = class(Exception);

  { Reads bytes owned by someone else; never writes. }
  TByteRangeStream = class(TCustomMemoryStream)
  public
    constructor Create(AData: Pointer; ASize: PtrInt);
    function Write(const Buffer; Count: LongInt): LongInt; override;
  end;

  TUmdParser = class
  private
    FData: TBytes;
    FPos, FSize: Int64;
    FRaw: UnicodeString;       // the unpacked text, as bytes, FRawBytes of them used
    FRawBytes: Int64;
    FTextBlocks: Integer;
    FOffsets: array of LongWord;
    FTitles: array of UnicodeString;
    procedure Need(ACount: Int64);
    function U8: Byte;
    function U16: Word;
    function U32: LongWord;
    function U32At(APos: Int64): LongWord;
    procedure ReadOffsets(AStart, ALength: Int64);
    procedure ReadTitles(AStart, ALength: Int64);
    procedure Inflate(AStart, ALength: Int64);
    procedure Parse;
    procedure Build(out AText: UnicodeString; out AChapters: TTocEntries);
  public
    constructor Create(const AData: TBytes);
    { Raises on anything damaged. }
    procedure Run(out AText: UnicodeString; out AChapters: TTocEntries);
  end;

procedure Damaged;
begin
  raise EUmdDamaged.Create('damaged UMD');
end;

constructor TByteRangeStream.Create(AData: Pointer; ASize: PtrInt);
begin
  inherited Create;
  SetPointer(AData, ASize);
end;

function TByteRangeStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := 0;
  raise EStreamError.Create('read-only stream');
end;

{ AChapters in order of Position; two at one place keep their order (a merge sort: a damaged
  file may give any number of offsets in any order). }
procedure SortByPosition(var AChapters: TTocEntries);
var
  Tmp: TTocEntries;
  N, Width, Lo, Mid, Hi, I, J, K: Integer;
  Sorted: Boolean;
begin
  N := Length(AChapters);
  Sorted := True;
  for I := 1 to N - 1 do
    if AChapters[I].Position < AChapters[I - 1].Position then
    begin
      Sorted := False;
      Break;
    end;
  if Sorted then
    Exit;
  Tmp := nil;
  SetLength(Tmp, N);
  Width := 1;
  while Width < N do
  begin
    Lo := 0;
    while Lo < N do
    begin
      Mid := Lo + Width;
      if Mid > N then
        Mid := N;
      Hi := Mid + Width;
      if Hi > N then
        Hi := N;
      I := Lo;
      J := Mid;
      K := Lo;
      while (I < Mid) and (J < Hi) do
      begin
        // the left one first when equal: stable
        if AChapters[J].Position < AChapters[I].Position then
        begin
          Tmp[K] := AChapters[J];
          Inc(J);
        end
        else
        begin
          Tmp[K] := AChapters[I];
          Inc(I);
        end;
        Inc(K);
      end;
      while I < Mid do
      begin
        Tmp[K] := AChapters[I];
        Inc(I);
        Inc(K);
      end;
      while J < Hi do
      begin
        Tmp[K] := AChapters[J];
        Inc(J);
        Inc(K);
      end;
      Lo := Hi;
    end;
    for I := 0 to N - 1 do
      AChapters[I] := Tmp[I];
    Width := Width * 2;
  end;
end;

{ ALength bytes of UTF-16LE at P (an odd last byte left out). }
function Utf16LeAt(P: PByte; ALength: Int64): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, ALength div 2);
  for I := 1 to Length(Result) do
  begin
    Result[I] := WideChar(P[0] or (P[1] shl 8));
    Inc(P, 2);
  end;
end;

function IsTitleBlank(C: WideChar): Boolean;
begin
  Result := (C <= ' ') or (C = WideChar($3000)) or (C = WideChar($00A0))
    or (C = WideChar($2028)) or (C = WideChar($2029));
end;

{ Blanks and line breaks trimmed at both ends; a control character or line break inside
  becomes a space (a title is one line in the list). }
function CleanTitle(const S: UnicodeString): UnicodeString;
var
  B, E, I: Integer;
begin
  B := 1;
  E := Length(S);
  while (B <= E) and IsTitleBlank(S[B]) do
    Inc(B);
  while (E >= B) and IsTitleBlank(S[E]) do
    Dec(E);
  Result := Copy(S, B, E - B + 1);
  for I := 1 to Length(Result) do
    if (Result[I] < ' ') or (Result[I] = WideChar($2028)) or (Result[I] = WideChar($2029)) then
      Result[I] := ' ';
end;

constructor TUmdParser.Create(const AData: TBytes);
begin
  inherited Create;
  FData := AData;
  FSize := Length(AData);
end;

procedure TUmdParser.Need(ACount: Int64);
begin
  if (ACount < 0) or (FPos + ACount > FSize) then
    Damaged;
end;

function TUmdParser.U8: Byte;
begin
  Need(1);
  Result := FData[FPos];
  Inc(FPos);
end;

function TUmdParser.U16: Word;
begin
  Need(2);
  Result := FData[FPos] or (FData[FPos + 1] shl 8);
  Inc(FPos, 2);
end;

function TUmdParser.U32: LongWord;
begin
  Need(4);
  Result := U32At(FPos);
  Inc(FPos, 4);
end;

function TUmdParser.U32At(APos: Int64): LongWord;
begin
  Result := LongWord(FData[APos]) or (LongWord(FData[APos + 1]) shl 8)
    or (LongWord(FData[APos + 2]) shl 16) or (LongWord(FData[APos + 3]) shl 24);
end;

procedure TUmdParser.ReadOffsets(AStart, ALength: Int64);
var
  I: Integer;
begin
  FOffsets := nil;
  SetLength(FOffsets, ALength div 4);
  for I := 0 to High(FOffsets) do
    FOffsets[I] := U32At(AStart + 4 * I);
end;

procedure TUmdParser.ReadTitles(AStart, ALength: Int64);
var
  P, E, N: Int64;
  Count: Integer;
begin
  FTitles := nil;
  Count := 0;
  P := AStart;
  E := AStart + ALength;
  while P < E do
  begin
    N := FData[P];
    Inc(P);
    if P + N > E then
      Damaged;
    if Count = Length(FTitles) then
      SetLength(FTitles, 2 * Count + 16);
    FTitles[Count] := Utf16LeAt(PByte(FData) + P, N);
    Inc(Count);
    Inc(P, N);
  end;
  SetLength(FTitles, Count);
end;

procedure TUmdParser.Inflate(AStart, ALength: Int64);
var
  Source: TByteRangeStream;
  Z: TDecompressionStream;
  N: LongInt;
begin
  Source := TByteRangeStream.Create(PByte(FData) + AStart, ALength);
  try
    Z := TDecompressionStream.Create(Source);
    try
      repeat
        if FRawBytes + InflateStep > 2 * Int64(Length(FRaw)) then
          SetLength(FRaw, Length(FRaw) + (FRawBytes + InflateStep) div 2 + 1);
        N := Z.Read((PByte(PWideChar(FRaw)) + FRawBytes)^, InflateStep);
        Inc(FRawBytes, N);
        if FRawBytes > UmdMaxTextBytes then
          Damaged;
      until N = 0;
    finally
      Z.Free;
    end;
  finally
    Source.Free;
  end;
  Inc(FTextBlocks);
end;

procedure TUmdParser.Parse;
var
  Marker, Len: Byte;
  Kind, LastType: Word;
  Check, ExtraLen, TitleCheck, OffsetCheck: LongWord;
  HasTitleCheck, HasOffsetCheck: Boolean;
  Start, DataLen: Int64;
begin
  FPos := 0;
  if U32 <> UmdMagic then
    Damaged;
  LastType := 0;
  TitleCheck := 0;
  OffsetCheck := 0;
  HasTitleCheck := False;
  HasOffsetCheck := False;
  while FPos < FSize do
  begin
    Marker := U8;
    if Marker = Ord('#') then
    begin
      Kind := U16;
      U8;   // the flags: nothing here needs them
      Len := U8;
      if Len < 5 then
        Damaged;
      DataLen := Len - 5;
      Need(DataLen);
      Start := FPos;
      case Kind of
        TypeKind:
          if (DataLen < 1) or (FData[Start] <> KindText) then
            Damaged;   // a comic, or a kind nobody knows
        TypeOffsets:
          begin
            if DataLen < 4 then
              Damaged;
            OffsetCheck := U32At(Start);
            HasOffsetCheck := True;
          end;
        TypeTitles:
          begin
            if DataLen < 4 then
              Damaged;
            TitleCheck := U32At(Start);
            HasTitleCheck := True;
          end;
      end;
      LastType := Kind;
      FPos := Start + DataLen;
    end
    else if Marker = Ord('$') then
    begin
      Check := U32;
      ExtraLen := U32;
      if ExtraLen < 9 then
        Damaged;
      DataLen := Int64(ExtraLen) - 9;
      Need(DataLen);
      Start := FPos;
      if (LastType = TypeOffsets) and HasOffsetCheck and (Check = OffsetCheck) then
        ReadOffsets(Start, DataLen)
      else if (LastType = TypeTitles) and HasTitleCheck and (Check = TitleCheck) then
        ReadTitles(Start, DataLen)
      else if ((LastType = TypeTitles) or (LastType = TypeContentId))
        and not (HasTitleCheck and (Check = TitleCheck)) then
        Inflate(Start, DataLen);
      FPos := Start + DataLen;
    end
    else
      Break;   // no block starts here: the blocks have ended (as the old reader took it)
  end;
  if (FTextBlocks = 0) or (FRawBytes < 2) then
    Damaged;
end;

procedure TUmdParser.Build(out AText: UnicodeString; out AChapters: TTocEntries);
var
  Crs: array of Integer;   // where the CR of a CR LF stood (it goes in NormalizeText)
  CrCount, I, N, Count, Lo, Hi, Mid: Integer;
  P: Int64;
  Title: UnicodeString;
  Doc: TTextDoc;
begin
  SetLength(FRaw, FRawBytes div 2);
  if LEtoN(Word($0102)) <> $0102 then
    for I := 1 to Length(FRaw) do
      FRaw[I] := WideChar(LEtoN(Word(FRaw[I])));
  N := Length(FRaw);
  CrCount := 0;
  for I := 1 to N do
    if FRaw[I] = WideChar($2029) then
      FRaw[I] := #10;
  for I := 1 to N - 1 do
    if (FRaw[I] = #13) and (FRaw[I + 1] = #10) then
      Inc(CrCount);
  Crs := nil;
  SetLength(Crs, CrCount);
  CrCount := 0;
  for I := 1 to N - 1 do
    if (FRaw[I] = #13) and (FRaw[I + 1] = #10) then
    begin
      Crs[CrCount] := I - 1;
      Inc(CrCount);
    end;
  AText := NormalizeText(FRaw);
  FRaw := '';

  AChapters := nil;
  N := Length(FTitles);
  if Length(FOffsets) < N then
    N := Length(FOffsets);
  SetLength(AChapters, N);
  Count := 0;
  Doc := nil;
  try
    for I := 0 to N - 1 do
    begin
      P := FOffsets[I] div 2;
      // CRs before P: the first index in Crs that is >= P
      Lo := 0;
      Hi := CrCount;
      while Lo < Hi do
      begin
        Mid := (Lo + Hi) div 2;
        if Crs[Mid] < P then
          Lo := Mid + 1
        else
          Hi := Mid;
      end;
      P := P - Lo;
      if P > Length(AText) then
        Continue;
      Title := CleanTitle(FTitles[I]);
      if Title = '' then
      begin
        if Doc = nil then
          Doc := TTextDoc.Create(AText);
        Title := CleanTitle(Doc.Excerpt(P, MaxTitleChars));
      end;
      AChapters[Count].Title := Title;
      AChapters[Count].Position := P;
      Inc(Count);
    end;
  finally
    Doc.Free;
  end;
  SetLength(AChapters, Count);
  // a damaged file may give the offsets out of order, and TocIndexAt searches by halves
  SortByPosition(AChapters);
end;

procedure TUmdParser.Run(out AText: UnicodeString; out AChapters: TTocEntries);
begin
  Parse;
  Build(AText, AChapters);
end;

function ImportUmd(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
var
  S: TFileStream;
  Data: TBytes;
  Parser: TUmdParser;
begin
  AContent.Text := '';
  AContent.Encoding := beUTF16LE;
  AContent.FixedEncoding := True;
  AContent.Chapters := nil;
  Data := nil;
  try
    S := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Data, S.Size);
      if Length(Data) > 0 then
        S.ReadBuffer(Data[0], Length(Data));
    finally
      S.Free;
    end;
  except
    on Exception do
      Exit(leUnreadable);
  end;
  try
    Parser := TUmdParser.Create(Data);
    try
      Parser.Run(AContent.Text, AContent.Chapters);
    finally
      Parser.Free;
    end;
  except
    on Exception do
    begin
      // damaged, a zlib error, or no memory for what it claims to hold
      AContent.Text := '';
      AContent.Chapters := nil;
      Exit(leBadFormat);
    end;
  end;
  Result := leNone;
end;

initialization
  RegisterImporter('.umd', @ImportUmd);

end.
