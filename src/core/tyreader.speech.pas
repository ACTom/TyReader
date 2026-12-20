unit tyreader.speech;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tyreader.textdoc;

const
  // the longest chunk handed to the engine, in UTF-16 units (a cut may take closing quotes past it)
  SpeechChunkChars = 300;

type
  { A speech back end. Implementations never make a sound except through Speak. }
  TSpeechEngine = class
  public
    function Available: Boolean; virtual; abstract;
    function Voices: TStringArray; virtual; abstract;            // [] when the voice cannot be chosen
    procedure SetVoice(const AName: string); virtual; abstract;  // '' or unknown = the default voice
    procedure SetRate(ARate: Integer); virtual; abstract;        // -10..10, 0 = normal
    procedure SetVolume(AVolume: Integer); virtual; abstract;    // 0..100
    procedure Speak(const AText: UnicodeString); virtual; abstract;  // returns at once; replaces what is being spoken
    procedure Stop; virtual; abstract;
    function Speaking: Boolean; virtual; abstract;               // False once the text has been spoken or stopped
  end;

  TSpeechProgressEvent = procedure(Sender: TObject; APos: Integer) of object;

  { Reads a book aloud paragraph by paragraph. A chunk is the rest of a paragraph, or, when that
    is longer than SpeechChunkChars, the part up to the last sentence mark within the limit.
    A chunk of only punctuation, symbols and blanks ('……', '＊＊＊') is skipped, never sent.
    The owner calls Tick about every 200 ms; it must Stop before freeing or replacing the
    document it passed to Start. Three chunks in a row already done at the first Tick after
    they started mean the engine says nothing: the reader stops and fires OnFailed. Only a
    chunk with at least QuickChunkMinUnits speakable units counts: a short line of dialogue
    may be over that soon at a fast rate, so a shorter one neither adds to the count nor
    starts it again. }
  TSpeechReader = class
  private
    FEngine: TSpeechEngine;
    FDoc: TTextDoc;
    FActive: Boolean;
    FChunkStart, FChunkEnd: Integer;
    FOnProgress: TSpeechProgressEvent;
    FOnFinished: TNotifyEvent;
    FOnFailed: TNotifyEvent;
    FTicks: Integer;         // Ticks since the chunk being spoken was started
    FQuickChunks: Integer;   // chunks in a row done at their first Tick
    FChunkCounts: Boolean;   // the chunk being spoken is long enough to count for FQuickChunks
    FInTick: Boolean;
    function BlankRange(AStart, AEnd: Integer): Boolean;
    // something in [AStart, AEnd) is to be said: not only punctuation, symbols and blanks
    function HasSpeech(AStart, AEnd: Integer): Boolean;
    // [AStart, AEnd) has at least AMin units that are said
    function HasSpeechUnits(AStart, AEnd, AMin: Integer): Boolean;
    function NextChunk(APos: Integer; out AStart, AEnd: Integer): Boolean;
    function ChunkText: UnicodeString;
    // speaks the first chunk from APos on with something to say, or finishes when the book has
    // no more
    procedure SpeakFrom(APos: Integer);
  public
    constructor Create(AEngine: TSpeechEngine);   // does not own the engine
    procedure Start(ADoc: TTextDoc; APos: Integer);
    procedure Stop;
    procedure Tick;
    property Active: Boolean read FActive;
    property ChunkStart: Integer read FChunkStart;
    property ChunkEnd: Integer read FChunkEnd;
    property OnProgress: TSpeechProgressEvent read FOnProgress write FOnProgress;  // a chunk starts; APos = its start
    property OnFinished: TNotifyEvent read FOnFinished write FOnFinished;  // the end of the book; Active is already False
    property OnFailed: TNotifyEvent read FOnFailed write FOnFailed;  // the engine says nothing; Active is already False
  end;

implementation

const
  QuickChunksToFail = 3;
  QuickChunkMinUnits = 6;   // the speakable units a chunk needs to count as a quick finish

function IsBlankChar(C: WideChar): Boolean; inline;
begin
  // the blanks TTextDoc.IsBlankPara knows
  Result := (C = ' ') or (C = WideChar($3000)) or (C = WideChar($00A0));
end;

function IsSentenceMark(C: WideChar): Boolean; inline;
begin
  case C of
    WideChar($3002),  // 。
    WideChar($FF01),  // ！
    WideChar($FF1F),  // ？
    WideChar($FF1B),  // ；
    WideChar($2026),  // …
    '!', '?', ';':
      Result := True;
  else
    Result := False;
  end;
end;

{ A unit nothing is said for: a blank, punctuation, a symbol, an emoji (by its high surrogate; a
  low surrogate goes with the unit before it). Every other unit -- a letter of any script, a
  digit, an ideograph -- is something to say. }
function IsSilent(C: WideChar): Boolean;
begin
  case Ord(C) of
    $0000..$002F, $003A..$0040, $005B..$0060, $007B..$00A9, $00AB..$00B1, $00B4,
    $00B6..$00B8, $00BB, $00BF, $00D7, $00F7,
    $2000..$206F,   // general punctuation: spaces, dashes, quotes, the ellipsis, the reference mark
    $20A0..$20CF,   // currency
    $2190..$23FF,   // arrows, mathematical operators, technical symbols
    $2500..$27BF,   // box drawing, blocks, shapes, symbols, dingbats
    $27C0..$27FF, $2900..$2BFF,   // more arrows, mathematical and other symbols
    $3000..$3004, $3008..$3020, $3030, $303D..$303F, $30FB,   // CJK punctuation
    $D83C..$D83E,   // emoji and pictographs
    $DC00..$DFFF,   // the second half of a pair
    $FE00..$FE1F, $FE30..$FE6F,   // variation selectors; vertical, compatibility and small forms
    $FEFF,
    $FF01..$FF0F, $FF1A..$FF20, $FF3B..$FF40, $FF5B..$FF65, $FFE0..$FFEE:   // full width
      Result := True;
  else
    Result := False;
  end;
end;

function IsClosingMark(C: WideChar): Boolean; inline;
begin
  case C of
    WideChar($201D),  // ”
    WideChar($2019),  // ’
    WideChar($300D),  // 」
    WideChar($300F),  // 』
    WideChar($FF09):  // ）
      Result := True;
  else
    Result := False;
  end;
end;

constructor TSpeechReader.Create(AEngine: TSpeechEngine);
begin
  inherited Create;
  FEngine := AEngine;
end;

function TSpeechReader.BlankRange(AStart, AEnd: Integer): Boolean;
var
  I: Integer;
begin
  for I := AStart to AEnd - 1 do
    if not IsBlankChar(FDoc.Text[I + 1]) then
      Exit(False);
  Result := True;
end;

function TSpeechReader.HasSpeech(AStart, AEnd: Integer): Boolean;
var
  I: Integer;
begin
  for I := AStart to AEnd - 1 do
    if not IsSilent(FDoc.Text[I + 1]) then
      Exit(True);
  Result := False;
end;

function TSpeechReader.HasSpeechUnits(AStart, AEnd, AMin: Integer): Boolean;
var
  I, N: Integer;
begin
  N := 0;
  for I := AStart to AEnd - 1 do
    if not IsSilent(FDoc.Text[I + 1]) then
    begin
      Inc(N);
      if N >= AMin then
        Exit(True);
    end;
  Result := False;
end;

function TSpeechReader.NextChunk(APos: Integer; out AStart, AEnd: Integer): Boolean;
var
  Para, ParaEnd, Limit, Cut, I: Integer;
  Text: UnicodeString;
begin
  AStart := 0;
  AEnd := 0;
  if APos < 0 then
    APos := 0;
  if APos >= FDoc.Length then
    Exit(False);
  Para := FDoc.ParaAt(APos);
  // the first paragraph from APos with something to say
  while (APos >= FDoc.ParaEnd(Para)) or BlankRange(APos, FDoc.ParaEnd(Para)) do
  begin
    Inc(Para);
    if Para >= FDoc.ParaCount then
      Exit(False);
    APos := FDoc.ParaStart(Para);
  end;
  ParaEnd := FDoc.ParaEnd(Para);
  AStart := APos;
  AEnd := ParaEnd;
  if ParaEnd - APos <= SpeechChunkChars then
    Exit(True);
  Text := FDoc.Text;
  Limit := APos + SpeechChunkChars;   // the chunk is [APos, Limit) at most
  Cut := -1;
  for I := Limit - 1 downto APos do
    if IsSentenceMark(Text[I + 1]) then
    begin
      Cut := I + 1;
      Break;
    end;
  if Cut >= 0 then
  begin
    // closing quotes and brackets go with the sentence they close
    while (Cut < ParaEnd) and IsClosingMark(Text[Cut + 1]) do
      Inc(Cut);
  end
  else
  begin
    Cut := Limit;
    // a high surrogate before the cut and its low half after it: cut before the pair
    if (Text[Cut] >= WideChar($D800)) and (Text[Cut] <= WideChar($DBFF))
      and (Text[Cut + 1] >= WideChar($DC00)) and (Text[Cut + 1] <= WideChar($DFFF)) then
      Dec(Cut);
  end;
  AEnd := Cut;
  Result := True;
end;

function TSpeechReader.ChunkText: UnicodeString;
var
  I: Integer;
begin
  Result := Copy(FDoc.Text, FChunkStart + 1, FChunkEnd - FChunkStart);
  for I := 1 to System.Length(Result) do
    if Result[I] = #10 then
      Result[I] := ' ';
end;

procedure TSpeechReader.SpeakFrom(APos: Integer);
var
  S, E: Integer;
begin
  while NextChunk(APos, S, E) do
  begin
    if not HasSpeech(S, E) then
    begin
      APos := E;   // a chunk is never empty: this moves on
      Continue;
    end;
    FActive := True;
    FChunkStart := S;
    FChunkEnd := E;
    FChunkCounts := HasSpeechUnits(S, E, QuickChunkMinUnits);
    FTicks := 0;
    FEngine.Speak(ChunkText);
    if Assigned(FOnProgress) then
      FOnProgress(Self, S);
    Exit;
  end;
  FActive := False;
  FDoc := nil;
  if Assigned(FOnFinished) then
    FOnFinished(Self);
end;

procedure TSpeechReader.Start(ADoc: TTextDoc; APos: Integer);
begin
  if FActive then
    Stop;
  FDoc := ADoc;
  FQuickChunks := 0;
  SpeakFrom(APos);
end;

procedure TSpeechReader.Stop;
begin
  FActive := False;
  FDoc := nil;
  FEngine.Stop;
end;

procedure TSpeechReader.Tick;
begin
  // an engine that pumps messages while it is asked may let the owner's timer in again
  if not FActive or FInTick then
    Exit;
  FInTick := True;
  try
    Inc(FTicks);
    if FEngine.Speaking then
      Exit;
    if FChunkCounts then   // a shorter chunk leaves the count as it is
    begin
      if FTicks = 1 then
        Inc(FQuickChunks)
      else
        FQuickChunks := 0;
    end;
    if FQuickChunks >= QuickChunksToFail then
    begin
      Stop;
      if Assigned(FOnFailed) then
        FOnFailed(Self);
      Exit;
    end;
    SpeakFrom(FChunkEnd);
  finally
    FInTick := False;
  end;
end;

end.
