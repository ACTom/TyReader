unit test.speech;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.textdoc, tyreader.speech;

type
  { Records what it is told and never makes a sound; the test decides when the text is spoken. }
  TFakeSpeech = class(TSpeechEngine)
  public
    Spoken: array of UnicodeString;
    StopCount: Integer;
    IsSpeaking: Boolean;
    // called inside Speaking after the answer is taken, once: an engine that pumps messages
    OnAsked: TNotifyEvent;
    Unavailable: Boolean;        // Available answers the opposite
    VoiceList: TStringArray;     // what Voices answers
    Voice: string;               // the last SetVoice, SetRate, SetVolume
    Rate, Volume: Integer;
    function Available: Boolean; override;
    function Voices: TStringArray; override;
    procedure SetVoice(const AName: string); override;
    procedure SetRate(ARate: Integer); override;
    procedure SetVolume(AVolume: Integer); override;
    procedure Speak(const AText: UnicodeString); override;
    procedure Stop; override;
    function Speaking: Boolean; override;
  end;

  TSpeechTest = class(TTestCase)
  private
    FEngine: TFakeSpeech;
    FReader: TSpeechReader;
    FDoc: TTextDoc;
    FProgress: array of Integer;
    FFinished, FFailed: Integer;
    FActiveWhenFinished, FActiveWhenFailed: Boolean;
    procedure Progress(Sender: TObject; APos: Integer);
    procedure Finished(Sender: TObject);
    procedure Failed(Sender: TObject);
    procedure NestedTick(Sender: TObject);
    procedure Open(const AText: UnicodeString);
    // the owner's timer ticks while the engine speaks, then the text is spoken and it ticks again
    procedure FinishSpeaking;
    // the text was spoken before the first tick after it was started
    procedure FinishAtOnce;
    function LastProgress: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure StartsMidParagraphWithTheRestOfIt;
    procedure SkipsBlankParagraphs;
    procedure BlankRestOfAParagraphIsSkipped;
    procedure LongParagraphIsCutAfterTheLastStop;
    procedure LongParagraphWithoutStopsIsCutAt300;
    procedure CutNeverSplitsASurrogatePair;
    procedure TickWaitsWhileTheEngineSpeaks;
    procedure TickSpeaksTheNextChunkWhenDone;
    procedure LastChunkDoneFinishes;
    procedure TrailingBlankParagraphsFinish;
    procedure StopStopsTheEngine;
    procedure StartAtTheEndFinishesAtOnce;
    procedure StartWhileReadingStartsOver;
    procedure ThreeInstantFinishesFail;
    procedure TwoInstantFinishesThenANormalOneGoOn;
    procedure StartCountsInstantFinishesAfresh;
    procedure ShortInstantChunksDoNotFail;
    procedure ShortChunksNeitherCountNorReset;
    procedure TickInsideTickDoesNothing;
    procedure UnspeakableChunksAreSkipped;
    procedure UnspeakableTailFinishes;
    procedure LongUnspeakableRunIsSkippedChunkByChunk;
  end;

implementation

function Repeated(C: WideChar; N: Integer): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, N);
  for I := 1 to N do
    Result[I] := C;
end;

{ TFakeSpeech }

function TFakeSpeech.Available: Boolean;
begin
  Result := not Unavailable;
end;

function TFakeSpeech.Voices: TStringArray;
begin
  Result := Copy(VoiceList);
end;

procedure TFakeSpeech.SetVoice(const AName: string);
begin
  Voice := AName;
end;

procedure TFakeSpeech.SetRate(ARate: Integer);
begin
  Rate := ARate;
end;

procedure TFakeSpeech.SetVolume(AVolume: Integer);
begin
  Volume := AVolume;
end;

procedure TFakeSpeech.Speak(const AText: UnicodeString);
begin
  SetLength(Spoken, Length(Spoken) + 1);
  Spoken[High(Spoken)] := AText;
  IsSpeaking := True;
end;

procedure TFakeSpeech.Stop;
begin
  Inc(StopCount);
  IsSpeaking := False;
end;

function TFakeSpeech.Speaking: Boolean;
var
  Hook: TNotifyEvent;
begin
  Result := IsSpeaking;
  if Assigned(OnAsked) then
  begin
    Hook := OnAsked;
    OnAsked := nil;
    Hook(Self);
  end;
end;

{ TSpeechTest }

procedure TSpeechTest.SetUp;
begin
  FEngine := TFakeSpeech.Create;
  FReader := TSpeechReader.Create(FEngine);
  FReader.OnProgress := @Progress;
  FReader.OnFinished := @Finished;
  FReader.OnFailed := @Failed;
  FDoc := nil;
  FProgress := nil;
  FFinished := 0;
  FFailed := 0;
  FActiveWhenFinished := True;
  FActiveWhenFailed := True;
end;

procedure TSpeechTest.TearDown;
begin
  FReader.Free;
  FEngine.Free;
  FDoc.Free;
end;

procedure TSpeechTest.Progress(Sender: TObject; APos: Integer);
begin
  AssertSame('sender', FReader, Sender);
  SetLength(FProgress, Length(FProgress) + 1);
  FProgress[High(FProgress)] := APos;
end;

procedure TSpeechTest.Finished(Sender: TObject);
begin
  AssertSame('sender', FReader, Sender);
  Inc(FFinished);
  FActiveWhenFinished := FReader.Active;
end;

procedure TSpeechTest.Failed(Sender: TObject);
begin
  AssertSame('sender', FReader, Sender);
  Inc(FFailed);
  FActiveWhenFailed := FReader.Active;
end;

procedure TSpeechTest.NestedTick(Sender: TObject);
begin
  FReader.Tick;
end;

procedure TSpeechTest.Open(const AText: UnicodeString);
begin
  FreeAndNil(FDoc);
  FDoc := TTextDoc.Create(AText);
end;

procedure TSpeechTest.FinishSpeaking;
begin
  FReader.Tick;
  FEngine.IsSpeaking := False;
  FReader.Tick;
end;

procedure TSpeechTest.FinishAtOnce;
begin
  FEngine.IsSpeaking := False;
  FReader.Tick;
end;

function TSpeechTest.LastProgress: Integer;
begin
  AssertTrue('a chunk has started', Length(FProgress) > 0);
  Result := FProgress[High(FProgress)];
end;

procedure TSpeechTest.StartsMidParagraphWithTheRestOfIt;
begin
  Open('一二三四五'#10'六七');
  FReader.Start(FDoc, 2);
  AssertTrue('active', FReader.Active);
  AssertEquals('spoken at once', 1, Length(FEngine.Spoken));
  AssertTrue('the rest of the paragraph: ' + UTF8Encode(FEngine.Spoken[0]),
    FEngine.Spoken[0] = '三四五');
  AssertEquals(2, FReader.ChunkStart);
  AssertEquals('ends at the paragraph end', 5, FReader.ChunkEnd);
  AssertEquals('the first chunk reports its start', 1, Length(FProgress));
  AssertEquals(2, FProgress[0]);
end;

procedure TSpeechTest.SkipsBlankParagraphs;
begin
  // 甲 LF | (empty) LF | U+3000 U+3000 LF | 乙丙
  Open('甲'#10#10'　　'#10'乙丙');
  FReader.Start(FDoc, 0);
  AssertTrue(FEngine.Spoken[0] = '甲');
  FinishSpeaking;
  AssertEquals(2, Length(FEngine.Spoken));
  AssertTrue('blank paragraphs skipped: ' + UTF8Encode(FEngine.Spoken[1]),
    FEngine.Spoken[1] = '乙丙');
  AssertEquals(6, FReader.ChunkStart);
  AssertEquals(6, LastProgress);
  // starting on a blank paragraph, or on a paragraph's line break, goes to the next text
  FReader.Start(FDoc, 3);
  AssertTrue(FEngine.Spoken[2] = '乙丙');
  FReader.Start(FDoc, 1);
  AssertTrue(FEngine.Spoken[3] = '乙丙');
  AssertEquals(6, FReader.ChunkStart);
end;

procedure TSpeechTest.BlankRestOfAParagraphIsSkipped;
begin
  // 甲乙 U+3000 U+3000 LF 丙
  Open('甲乙　　'#10'丙');
  FReader.Start(FDoc, 2);
  AssertEquals(1, Length(FEngine.Spoken));
  AssertTrue(UTF8Encode(FEngine.Spoken[0]), FEngine.Spoken[0] = '丙');
  AssertEquals(5, FReader.ChunkStart);
end;

procedure TSpeechTest.LongParagraphIsCutAfterTheLastStop;
var
  Para, First: UnicodeString;
begin
  // 。 at 99, 。” at 249..250, a 。 beyond the limit at 350: 351 units
  First := Repeated('甲', 99) + '。' + Repeated('乙', 149) + '。”';
  Para := First + Repeated('丙', 99) + '。';
  AssertEquals('fixture', 351, Length(Para));
  Open(Para + #10'丁');
  FReader.Start(FDoc, 0);
  AssertEquals('cut after the last 。 within 300, with the ” after it', 251, FReader.ChunkEnd);
  AssertTrue(FEngine.Spoken[0] = First);
  FinishSpeaking;
  AssertEquals('the next chunk goes on from the cut', 251, FReader.ChunkStart);
  AssertEquals(351, FReader.ChunkEnd);
  AssertTrue(FEngine.Spoken[1] = Repeated('丙', 99) + '。');
  AssertEquals(251, LastProgress);
  FinishSpeaking;
  AssertTrue(FEngine.Spoken[2] = '丁');
end;

procedure TSpeechTest.LongParagraphWithoutStopsIsCutAt300;
begin
  AssertEquals('the limit', 300, SpeechChunkChars);
  Open(Repeated('字', 450));
  FReader.Start(FDoc, 0);
  AssertEquals(300, FReader.ChunkEnd);
  AssertTrue(FEngine.Spoken[0] = Repeated('字', 300));
  FinishSpeaking;
  AssertEquals(300, FReader.ChunkStart);
  AssertEquals(450, FReader.ChunkEnd);
  AssertTrue(FEngine.Spoken[1] = Repeated('字', 150));
  // exactly 300 is one chunk
  Open(Repeated('字', 300));
  FReader.Start(FDoc, 0);
  AssertEquals(300, FReader.ChunkEnd);
end;

procedure TSpeechTest.CutNeverSplitsASurrogatePair;
const
  Pair: UnicodeString = #$D840#$DC00;   // U+20000
begin
  // the pair takes units 299 and 300: a cut at 300 would split it
  Open(Repeated('字', 299) + Pair + Repeated('字', 50));
  FReader.Start(FDoc, 0);
  AssertEquals('cut before the pair', 299, FReader.ChunkEnd);
  AssertTrue(FEngine.Spoken[0] = Repeated('字', 299));
  FinishSpeaking;
  AssertEquals(299, FReader.ChunkStart);
  AssertTrue('the pair starts the next chunk whole', Copy(FEngine.Spoken[1], 1, 2) = Pair);
end;

procedure TSpeechTest.TickWaitsWhileTheEngineSpeaks;
begin
  Open('甲乙'#10'丙丁');
  FReader.Start(FDoc, 0);
  AssertTrue(FEngine.IsSpeaking);
  FReader.Tick;
  FReader.Tick;
  AssertEquals('nothing new spoken', 1, Length(FEngine.Spoken));
  AssertEquals(0, FReader.ChunkStart);
  AssertEquals(2, FReader.ChunkEnd);
  AssertEquals('no progress', 1, Length(FProgress));
  AssertEquals(0, FEngine.StopCount);
end;

procedure TSpeechTest.TickSpeaksTheNextChunkWhenDone;
begin
  Open('甲乙'#10'丙丁');
  FReader.Start(FDoc, 0);
  FinishSpeaking;
  AssertEquals(2, Length(FEngine.Spoken));
  AssertTrue(FEngine.Spoken[1] = '丙丁');
  AssertEquals(3, FReader.ChunkStart);
  AssertEquals(5, FReader.ChunkEnd);
  AssertEquals('progress at the next chunk''s start', 2, Length(FProgress));
  AssertEquals(3, FProgress[1]);
  AssertTrue(FReader.Active);
  AssertEquals('not finished yet', 0, FFinished);
end;

procedure TSpeechTest.LastChunkDoneFinishes;
begin
  Open('甲乙'#10'丙丁');
  FReader.Start(FDoc, 0);
  FinishSpeaking;
  FReader.Tick;   // still speaking the last chunk
  AssertEquals(0, FFinished);
  FinishSpeaking;
  AssertEquals('finished once', 1, FFinished);
  AssertFalse('not active inside OnFinished', FActiveWhenFinished);
  AssertFalse(FReader.Active);
  AssertEquals('nothing more spoken', 2, Length(FEngine.Spoken));
  FReader.Tick;
  AssertEquals('a later tick does nothing', 1, FFinished);
  AssertEquals(2, Length(FEngine.Spoken));
end;

procedure TSpeechTest.TrailingBlankParagraphsFinish;
begin
  Open('甲'#10#10'　'#10);
  FReader.Start(FDoc, 0);
  FinishSpeaking;
  AssertEquals(1, FFinished);
  AssertEquals(1, Length(FEngine.Spoken));
end;

procedure TSpeechTest.StopStopsTheEngine;
begin
  Open('甲乙'#10'丙丁');
  FReader.Start(FDoc, 0);
  FReader.Stop;
  AssertEquals('the engine is stopped', 1, FEngine.StopCount);
  AssertFalse(FReader.Active);
  FinishSpeaking;
  AssertEquals('a tick after Stop speaks nothing', 1, Length(FEngine.Spoken));
  AssertEquals('no progress after Stop', 1, Length(FProgress));
  AssertEquals('stopping is not the end of the book', 0, FFinished);
end;

procedure TSpeechTest.StartAtTheEndFinishesAtOnce;
begin
  Open('甲乙');
  FReader.Start(FDoc, 2);
  AssertFalse(FReader.Active);
  AssertEquals('nothing spoken', 0, Length(FEngine.Spoken));
  AssertEquals('finished', 1, FFinished);
  AssertFalse(FActiveWhenFinished);
  AssertEquals('no progress', 0, Length(FProgress));
  // past the end is the end
  FReader.Start(FDoc, 99);
  AssertEquals(2, FFinished);
  // an empty book
  Open('');
  FReader.Start(FDoc, 0);
  AssertEquals(3, FFinished);
  AssertEquals(0, Length(FEngine.Spoken));
end;

procedure TSpeechTest.StartWhileReadingStartsOver;
begin
  Open('甲乙'#10'丙丁');
  FReader.Start(FDoc, 0);
  FReader.Start(FDoc, 3);
  AssertEquals(2, Length(FEngine.Spoken));
  AssertTrue(FEngine.Spoken[1] = '丙丁');
  AssertEquals(3, FReader.ChunkStart);
  AssertTrue(FReader.Active);
  AssertEquals(0, FFinished);
end;

{ An engine that fails without a word (SAPI error, spd-say with no server) is done at once every
  time: the reader would turn a page every tick. Each chunk here has exactly the six speakable
  units that make one count. }
procedure TSpeechTest.ThreeInstantFinishesFail;
begin
  Open('甲甲甲甲甲甲'#10'乙乙乙乙乙乙'#10'丙丙丙丙丙丙'#10'丁丁丁丁丁丁'#10'戊戊戊戊戊戊');
  FReader.Start(FDoc, 0);
  FinishAtOnce;
  FinishAtOnce;
  AssertEquals('two are not enough', 0, FFailed);
  AssertTrue(FReader.Active);
  FinishAtOnce;
  AssertEquals('failed', 1, FFailed);
  AssertFalse('not active inside OnFailed', FActiveWhenFailed);
  AssertFalse(FReader.Active);
  AssertEquals('the engine is stopped', 1, FEngine.StopCount);
  AssertEquals('no fourth chunk', 3, Length(FEngine.Spoken));
  AssertEquals('no progress for it', 3, Length(FProgress));
  AssertEquals('not the end of the book', 0, FFinished);
  FReader.Tick;
  AssertEquals('a later tick does nothing', 3, Length(FEngine.Spoken));
  AssertEquals(1, FFailed);
end;

{ Six chunks of six speakable units each: every one counts. }
const
  SixLongLines = '甲甲甲甲甲甲'#10'乙乙乙乙乙乙'#10'丙丙丙丙丙丙'#10'丁丁丁丁丁丁'#10'戊戊戊戊戊戊'#10
    + '己己己己己己';

procedure TSpeechTest.TwoInstantFinishesThenANormalOneGoOn;
begin
  Open(SixLongLines);
  FReader.Start(FDoc, 0);
  FinishAtOnce;     // 甲
  FinishAtOnce;     // 乙
  FinishSpeaking;   // 丙 took longer than a tick
  AssertEquals(4, Length(FEngine.Spoken));
  AssertTrue(FReader.Active);
  // the count starts over
  FinishAtOnce;     // 丁
  FinishAtOnce;     // 戊
  AssertEquals(0, FFailed);
  AssertTrue(FReader.Active);
  AssertTrue(FEngine.Spoken[5] = '己己己己己己');
end;

procedure TSpeechTest.StartCountsInstantFinishesAfresh;
begin
  Open(SixLongLines);
  FReader.Start(FDoc, 0);
  FinishAtOnce;
  FinishAtOnce;
  FReader.Start(FDoc, 0);
  FinishAtOnce;
  FinishAtOnce;
  AssertEquals(0, FFailed);
  AssertTrue(FReader.Active);
end;

{ Review M4: a line of dialogue may well be over within a tick at a fast rate. A chunk with
  fewer than six speakable units says nothing about the engine. }
procedure TSpeechTest.ShortInstantChunksDoNotFail;
begin
  // 1, 1, 1 and 5 speakable units, then a long line
  Open('“嗯。”'#10'“好。”'#10'“走！”'#10'甲乙丙丁戊。'#10'己己己己己己');
  FReader.Start(FDoc, 0);
  FinishAtOnce;
  FinishAtOnce;
  FinishAtOnce;
  FinishAtOnce;
  AssertEquals('short chunks done at once are no silence', 0, FFailed);
  AssertTrue(FReader.Active);
  AssertEquals(5, Length(FEngine.Spoken));
  AssertTrue(FEngine.Spoken[4] = '己己己己己己');
end;

{ A short chunk neither adds to the count of quick finishes nor starts it again. }
procedure TSpeechTest.ShortChunksNeitherCountNorReset;
begin
  Open('甲甲甲甲甲甲'#10'乙乙乙乙乙乙'#10'“嗯。”'#10'丙丙丙丙丙丙'#10'丁丁丁丁丁丁');
  FReader.Start(FDoc, 0);
  FinishAtOnce;     // 甲: one
  FinishAtOnce;     // 乙: two
  FinishSpeaking;   // 嗯, slowly: no reset
  AssertEquals(0, FFailed);
  AssertTrue(FReader.Active);
  FinishAtOnce;     // 丙: three
  AssertEquals('the short chunk between did not start the count again', 1, FFailed);
  AssertFalse(FReader.Active);
end;

procedure TSpeechTest.TickInsideTickDoesNothing;
begin
  Open('甲'#10'乙'#10'丙');
  FReader.Start(FDoc, 0);
  FReader.Tick;
  FEngine.IsSpeaking := False;
  // the engine dispatches the owner's timer while it is asked
  FEngine.OnAsked := @NestedTick;
  FReader.Tick;
  AssertEquals('one chunk on, none skipped', 2, Length(FEngine.Spoken));
  AssertTrue(FEngine.Spoken[1] = '乙');
  AssertEquals(2, FReader.ChunkStart);
end;

{ Controller's ruling (Task 7): a chunk with nothing to say -- only punctuation, symbols and
  blanks -- is never sent: an engine done with it at once would count it as silence, and three
  such lines in a row would stop the reader as failed. }
procedure TSpeechTest.UnspeakableChunksAreSkipped;
begin
  // 甲 | …… | ＊＊＊ | —— ※ ☆ | ……他说 | 乙
  Open('甲'#10'……'#10'＊＊＊'#10'——　※☆'#10'……他说'#10'乙');
  FReader.Start(FDoc, 0);
  AssertTrue(FEngine.Spoken[0] = '甲');
  FinishAtOnce;
  AssertEquals('the three lines with nothing to say are not sent', 2, Length(FEngine.Spoken));
  AssertTrue('a line with words in it is, marks and all: ' + UTF8Encode(FEngine.Spoken[1]),
    FEngine.Spoken[1] = '……他说');
  AssertEquals(15, FReader.ChunkStart);
  AssertEquals('progress only for the chunk spoken', 15, LastProgress);
  AssertEquals(2, Length(FProgress));
  FinishAtOnce;
  AssertTrue(FEngine.Spoken[2] = '乙');
  AssertEquals('skipped lines are no silence', 0, FFailed);
  AssertTrue(FReader.Active);
  // a start on a line with nothing to say goes to the next one with words
  FReader.Start(FDoc, 2);
  AssertTrue(UTF8Encode(FEngine.Spoken[3]), FEngine.Spoken[3] = '……他说');
  // digits and letters are words too
  Open('……'#10'3'#10'x');
  FReader.Start(FDoc, 0);
  AssertTrue(UTF8Encode(FEngine.Spoken[4]), FEngine.Spoken[4] = '3');
end;

procedure TSpeechTest.UnspeakableTailFinishes;
begin
  Open('甲'#10'……'#10'＊＊＊');
  FReader.Start(FDoc, 0);
  FinishSpeaking;
  AssertEquals('finished', 1, FFinished);
  AssertEquals('nothing more sent', 1, Length(FEngine.Spoken));
  AssertFalse(FReader.Active);
  // a book with nothing to say at all
  Open('……'#10'——');
  FReader.Start(FDoc, 0);
  AssertEquals(2, FFinished);
  AssertEquals(1, Length(FEngine.Spoken));
end;

{ A paragraph of 450 dots is cut in chunks like any other; none of them is sent. }
procedure TSpeechTest.LongUnspeakableRunIsSkippedChunkByChunk;
begin
  Open(Repeated(WideChar($2026), 450) + #10'甲');
  FReader.Start(FDoc, 0);
  AssertEquals(1, Length(FEngine.Spoken));
  AssertTrue(FEngine.Spoken[0] = '甲');
  AssertEquals(451, FReader.ChunkStart);
end;

initialization
  RegisterTest(TSpeechTest);
end.
