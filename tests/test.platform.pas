unit test.platform;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.speech, tyreader.platform.speech;

type
  { Platform engines are only created and asked for voices: nothing here speaks. }
  TPlatformTest = class(TTestCase)
  published
    procedure SpeechEngineIsNeverNil;
    procedure AvailableEngineListsVoices;
    procedure SayVoiceListing;
    procedure EspeakVoiceListing;
    procedure ProgramArguments;
  end;

implementation

function Joined(const A: TStringArray): string;
var
  S: string;
begin
  Result := '';
  for S in A do
    Result := Result + '[' + S + ']';
end;

procedure TPlatformTest.SpeechEngineIsNeverNil;
var
  E: TSpeechEngine;
begin
  E := CreatePlatformSpeech;
  try
    AssertNotNull(E);
    AssertFalse('a new engine is not speaking', E.Speaking);
  finally
    E.Free;
  end;
end;

procedure TPlatformTest.AvailableEngineListsVoices;
var
  E: TSpeechEngine;
  V: TStringArray;
  S: string;
begin
  E := CreatePlatformSpeech;
  try
    if not E.Available then
      Ignore('this machine has no speech engine');
    V := E.Voices;
    if Length(V) = 0 then
      Ignore('the engine cannot choose a voice (Voices = []): only the default voice is used');
    AssertTrue(Length(V) >= 1);
    for S in V do
      AssertTrue('a voice has a name: ' + Joined(V), S <> '');
    // choosing a voice, the default again, rate and volume: no sound, no exception
    E.SetVoice(V[High(V)]);
    E.SetVoice('no such voice');
    E.SetVoice('');
    E.SetRate(20);
    E.SetVolume(-1);
    E.SetRate(0);
    E.SetVolume(100);
    AssertFalse(E.Speaking);
  finally
    E.Free;
  end;
end;

procedure TPlatformTest.SayVoiceListing;
const
  Listing =
    'Alex                en_US    # Most people recognize me by my voice.'#10 +
    'Bad News            en_US    # The light you see at the end of the tunnel.'#10 +
    'Ting-Ting           zh_CN    # 你好，我叫婷婷。'#10 +
    'Eddy (English (US)) en_US    # Hello! My name is Eddy.'#10 +
    #10 +
    'garbage without a hash'#10;
var
  V: TStringArray;
begin
  V := ParseSpeechVoices(spSay, Listing);
  AssertEquals(Joined(V), '[Alex][Bad News][Ting-Ting][Eddy (English (US))]', Joined(V));
  AssertEquals(0, Length(ParseSpeechVoices(spSay, '')));
end;

procedure TPlatformTest.EspeakVoiceListing;
const
  Listing =
    'Pty Language       Age/Gender VoiceName          File                 Other Languages'#10 +
    ' 5  af              --/M      Afrikaans          gmw/af'#10 +
    ' 5  cmn             --/M      Chinese_(Mandarin) sit/cmn              (zh-cmn 5)(zh 5)'#10 +
    ' 2  en-us           --/M      English_(America)  gmw/en-US            (en 3)'#10;
var
  V: TStringArray;
begin
  V := ParseSpeechVoices(spEspeakNg, Listing);
  AssertEquals(Joined(V), '[af][cmn][en-us]', Joined(V));
  AssertEquals('spd-say voices cannot be chosen', 0,
    Length(ParseSpeechVoices(spSpdSay, Listing)));
end;

procedure TPlatformTest.ProgramArguments;
begin
  // the text goes last, after a space, so a text starting with '-' is never an option
  AssertEquals('[-v][Ting-Ting][-r][175][ 你好]',
    Joined(SpeechProgramArgs(spSay, 'Ting-Ting', 0, 100, '你好')));
  AssertEquals('say has no volume flag: an embedded command', '[-r][350][ [[volm 0.50]] -x]',
    Joined(SpeechProgramArgs(spSay, '', 10, 50, '-x')));
  AssertEquals('[-w][-r][-100][-i][100][ 你好]',
    Joined(SpeechProgramArgs(spSpdSay, 'ignored', -10, 100, '你好')));
  AssertEquals('[-w][-r][0][-i][-100][ a]',
    Joined(SpeechProgramArgs(spSpdSay, '', 0, 0, 'a')));
  AssertEquals('[-s][88][-a][30][-v][cmn][ 你好]',
    Joined(SpeechProgramArgs(spEspeakNg, 'cmn', -10, 30, '你好')));
  AssertEquals('[-s][175][-a][100][ a]',
    Joined(SpeechProgramArgs(spEspeakNg, '', 0, 100, 'a')));
  // out of range is clamped
  AssertEquals('[-w][-r][100][-i][100][ a]',
    Joined(SpeechProgramArgs(spSpdSay, '', 99, 300, 'a')));
end;

initialization
  RegisterTest(TPlatformTest);
end.
