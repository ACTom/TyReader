unit tyreader.platform.speech;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, tyreader.speech;

type
  // the command-line programs the process back end runs
  TSpeechProgram = (spNone, spSay, spSpdSay, spEspeakNg);

{ The platform's speech engine: SAPI on Windows, `say` on macOS, `spd-say` or else `espeak-ng`
  on other Unix systems. Never nil; Available is False when the platform has none. Its methods
  never raise. Create and free it on the main thread. }
function CreatePlatformSpeech: TSpeechEngine;

{ The parts of the process back end that need no process; public for the tests.
  The arguments that speak AText (rate and volume clamped), and the voice names in a program's
  voice listing (`say -v ?`, `espeak-ng --voices`; [] for spd-say, whose voice is not chosen). }
function SpeechProgramArgs(AProgram: TSpeechProgram; const AVoice: string; ARate, AVolume: Integer;
  const AText: UnicodeString): TStringArray;
function ParseSpeechVoices(AProgram: TSpeechProgram; const AListing: string): TStringArray;

implementation

uses
  Classes, Math, Process{$IFDEF WINDOWS}, ActiveX, ComObj, Variants{$ENDIF};

procedure AddTo(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function Contains(const A: TStringArray; const S: string): Boolean;
var
  Item: string;
begin
  for Item in A do
    if Item = S then
      Exit(True);
  Result := False;
end;

// SAPI's -10..10 is about a third to three times the normal speed; here half to twice
function WordsPerMinute(ARate: Integer): Integer;
begin
  Result := Round(175 * Power(2, ARate / 10));
end;

function SpeechProgramArgs(AProgram: TSpeechProgram; const AVoice: string; ARate, AVolume: Integer;
  const AText: UnicodeString): TStringArray;
var
  Text: string;
begin
  Result := nil;
  ARate := EnsureRange(ARate, -10, 10);
  AVolume := EnsureRange(AVolume, 0, 100);
  Text := UTF8Encode(AText);
  case AProgram of
    spSay:
      begin
        if AVoice <> '' then
        begin
          AddTo(Result, '-v');
          AddTo(Result, AVoice);
        end;
        AddTo(Result, '-r');
        AddTo(Result, IntToStr(WordsPerMinute(ARate)));
        // say has no volume option; the speech synthesizer's embedded command sets it
        if AVolume < 100 then
          Text := Format('[[volm %d.%.2d]] ', [AVolume div 100, AVolume mod 100]) + Text;
      end;
    spSpdSay:
      begin
        AddTo(Result, '-w');   // the process lasts as long as the speech
        AddTo(Result, '-r');
        AddTo(Result, IntToStr(ARate * 10));
        AddTo(Result, '-i');
        AddTo(Result, IntToStr(AVolume * 2 - 100));
      end;
    spEspeakNg:
      begin
        AddTo(Result, '-s');
        AddTo(Result, IntToStr(WordsPerMinute(ARate)));
        AddTo(Result, '-a');
        AddTo(Result, IntToStr(AVolume));   // 100 is espeak-ng's own default
        if AVoice <> '' then
        begin
          AddTo(Result, '-v');
          AddTo(Result, AVoice);
        end;
      end;
  else
    Exit;
  end;
  // after a space, a text that starts with '-' is never taken for an option
  AddTo(Result, ' ' + Text);
end;

function ListingLines(const AListing: string): TStringArray;
var
  L: TStringList;
  I: Integer;
begin
  Result := nil;
  L := TStringList.Create;
  try
    L.Text := AListing;
    SetLength(Result, L.Count);
    for I := 0 to L.Count - 1 do
      Result[I] := L[I];
  finally
    L.Free;
  end;
end;

function ParseSpeechVoices(AProgram: TSpeechProgram; const AListing: string): TStringArray;
var
  Line, Left, Name: string;
  Words: TStringArray;
  P, Q: Integer;
begin
  Result := nil;
  case AProgram of
    spSay:
      // "Name With Spaces    xx_YY    # sample sentence"
      for Line in ListingLines(AListing) do
      begin
        P := Pos('#', Line);
        if P = 0 then
          Continue;
        Left := Trim(Copy(Line, 1, P - 1));
        Q := LastDelimiter(' '#9, Left);
        if Q = 0 then
          Continue;
        Name := Trim(Copy(Left, 1, Q - 1));
        if (Name <> '') and not Contains(Result, Name) then
          AddTo(Result, Name);
      end;
    spEspeakNg:
      // " 5  cmn   --/M   Chinese_(Mandarin)  sit/cmn  (zh-cmn 5)": the language goes to -v
      for Line in ListingLines(AListing) do
      begin
        Words := Trim(Line).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        if (Length(Words) < 2) or (StrToIntDef(Words[0], -1) < 0) then
          Continue;
        if not Contains(Result, Words[1]) then
          AddTo(Result, Words[1]);
      end;
  end;
end;

type
  { Speaks through a command-line program, one process per text. Compiled everywhere, so the
    Windows build checks it too; used off Windows only. }
  TProcessSpeech = class(TSpeechEngine)
  private
    FProgram: TSpeechProgram;
    FExe: string;
    FProcess: TProcess;
    FVoice: string;
    FRate, FVolume: Integer;
    FVoices: TStringArray;
    FVoicesRead: Boolean;
  public
    constructor Create(AProgram: TSpeechProgram; const AExe: string);
    destructor Destroy; override;
    function Available: Boolean; override;
    function Voices: TStringArray; override;
    procedure SetVoice(const AName: string); override;
    procedure SetRate(ARate: Integer); override;
    procedure SetVolume(AVolume: Integer); override;
    procedure Speak(const AText: UnicodeString); override;
    procedure Stop; override;
    function Speaking: Boolean; override;
  end;

constructor TProcessSpeech.Create(AProgram: TSpeechProgram; const AExe: string);
begin
  inherited Create;
  if AExe = '' then
    AProgram := spNone;
  FProgram := AProgram;
  FExe := AExe;
  FVolume := 100;
end;

destructor TProcessSpeech.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function TProcessSpeech.Available: Boolean;
begin
  Result := FProgram <> spNone;
end;

function TProcessSpeech.Voices: TStringArray;
var
  Output: string;
begin
  if not FVoicesRead then
  begin
    FVoicesRead := True;
    Output := '';
    try
      case FProgram of
        spSay:
          if RunCommand(FExe, ['-v', '?'], Output, [poNoConsole]) then
            FVoices := ParseSpeechVoices(spSay, Output);
        spEspeakNg:
          if RunCommand(FExe, ['--voices'], Output, [poNoConsole]) then
            FVoices := ParseSpeechVoices(spEspeakNg, Output);
      end;
    except
      on Exception do
        FVoices := nil;
    end;
  end;
  Result := Copy(FVoices);
end;

procedure TProcessSpeech.SetVoice(const AName: string);
begin
  if (AName <> '') and Contains(Voices, AName) then
    FVoice := AName
  else
    FVoice := '';
end;

procedure TProcessSpeech.SetRate(ARate: Integer);
begin
  FRate := EnsureRange(ARate, -10, 10);
end;

procedure TProcessSpeech.SetVolume(AVolume: Integer);
begin
  FVolume := EnsureRange(AVolume, 0, 100);
end;

procedure TProcessSpeech.Speak(const AText: UnicodeString);
begin
  Stop;
  if FProgram = spNone then
    Exit;
  FProcess := TProcess.Create(nil);
  FProcess.Executable := FExe;
  FProcess.Parameters.AddStrings(SpeechProgramArgs(FProgram, FVoice, FRate, FVolume, AText));
  FProcess.Options := [poNoConsole];
  try
    FProcess.Execute;
  except
    on Exception do
      FreeAndNil(FProcess);
  end;
end;

procedure TProcessSpeech.Stop;
var
  Output: string;
begin
  if FProcess = nil then
    Exit;
  try
    if FProcess.Running then
    begin
      FProcess.Terminate(0);
      // the speech server goes on with what a killed client sent: cancel it there too
      if FProgram = spSpdSay then
        RunCommand(FExe, ['-C'], Output, [poNoConsole]);
    end;
  except
    on Exception do ;
  end;
  FreeAndNil(FProcess);
end;

function TProcessSpeech.Speaking: Boolean;
begin
  Result := (FProcess <> nil) and FProcess.Running;
end;

{$IFDEF WINDOWS}
const
  SVSFlagsAsync = 1;
  SVSFPurgeBeforeSpeak = 2;
  SVSFIsNotXML = 16;

type
  { SAPI 5 through late binding (SAPI.SpVoice, no type library). }
  TSapiSpeech = class(TSpeechEngine)
  private
    FVoice: IDispatch;          // SAPI.SpVoice; nil when it could not be created
    FDefaultToken: IDispatch;   // the voice it started with
    FCanChoose: Boolean;
    FComInitialized: Boolean;
    function Ready: Boolean;
    function FindToken(const AName: string): OleVariant;
  public
    constructor Create;
    destructor Destroy; override;
    function Available: Boolean; override;
    function Voices: TStringArray; override;
    procedure SetVoice(const AName: string); override;
    procedure SetRate(ARate: Integer); override;
    procedure SetVolume(AVolume: Integer); override;
    procedure Speak(const AText: UnicodeString); override;
    procedure Stop; override;
    function Speaking: Boolean; override;
  end;

constructor TSapiSpeech.Create;
var
  V, Token: OleVariant;
begin
  inherited Create;
  { The LCL (OleInitialize in Application.Initialize) and ComObj (at start-up) have initialised
    COM on the main thread already, but both undo it before the main form is freed. A reference
    of our own keeps COM up for as long as the engine lives. }
  FComInitialized := Succeeded(CoInitialize(nil));
  try
    FVoice := CreateOleObject('SAPI.SpVoice');
  except
    on Exception do
      FVoice := nil;
  end;
  if FVoice = nil then
    Exit;
  try
    V := FVoice;
    Token := V.Voice;
    // Voice is a propputref; put the voice it has back to see that choosing one works
    V.Voice := Token;
    FDefaultToken := Token;
    FCanChoose := FDefaultToken <> nil;
  except
    on Exception do
      FCanChoose := False;
  end;
end;

destructor TSapiSpeech.Destroy;
begin
  { No late-bound call here: the engine may be freed after ComObj's finalization. The owner
    stops the speech first; releasing the last reference to the voice ends it anyway. }
  FDefaultToken := nil;
  FVoice := nil;
  if FComInitialized then
    CoUninitialize;
  inherited Destroy;
end;

function TSapiSpeech.Available: Boolean;
begin
  Result := FVoice <> nil;
end;

function TSapiSpeech.Ready: Boolean;
begin
  { Late binding goes through VarDispProc, which ComObj's finalization clears: an engine still
    alive then (freed with the main form) does nothing rather than call nil. }
  Result := (FVoice <> nil) and Assigned(VarDispProc);
end;

function TSapiSpeech.FindToken(const AName: string): OleVariant;
var
  V, List, Token: OleVariant;
  I: Integer;
begin
  Result := Unassigned;
  V := FVoice;
  List := V.GetVoices('', '');
  for I := 0 to List.Count - 1 do
  begin
    Token := List.Item(I);
    if UTF8Encode(WideString(Token.GetDescription)) = AName then
      Exit(Token);
  end;
end;

function TSapiSpeech.Voices: TStringArray;
var
  V, List: OleVariant;
  I, N: Integer;
begin
  Result := nil;
  if not Ready or not FCanChoose then
    Exit;
  try
    V := FVoice;
    List := V.GetVoices('', '');
    N := List.Count;
    SetLength(Result, N);
    for I := 0 to N - 1 do
      Result[I] := UTF8Encode(WideString(List.Item(I).GetDescription));
  except
    on Exception do
      Result := nil;
  end;
end;

procedure TSapiSpeech.SetVoice(const AName: string);
var
  V, Token: OleVariant;
begin
  if not Ready or not FCanChoose then
    Exit;
  try
    Token := Unassigned;
    if AName <> '' then
      Token := FindToken(AName);
    if VarIsEmpty(Token) then
      Token := FDefaultToken;
    V := FVoice;
    V.Voice := Token;
  except
    on Exception do ;
  end;
end;

procedure TSapiSpeech.SetRate(ARate: Integer);
var
  V: OleVariant;
begin
  if not Ready then
    Exit;
  try
    V := FVoice;
    V.Rate := EnsureRange(ARate, -10, 10);
  except
    on Exception do ;
  end;
end;

procedure TSapiSpeech.SetVolume(AVolume: Integer);
var
  V: OleVariant;
begin
  if not Ready then
    Exit;
  try
    V := FVoice;
    V.Volume := EnsureRange(AVolume, 0, 100);
  except
    on Exception do ;
  end;
end;

procedure TSapiSpeech.Speak(const AText: UnicodeString);
var
  V: OleVariant;
begin
  if not Ready then
    Exit;
  try
    V := FVoice;
    V.Speak(WideString(AText), SVSFlagsAsync or SVSFPurgeBeforeSpeak or SVSFIsNotXML);
  except
    on Exception do ;
  end;
end;

procedure TSapiSpeech.Stop;
var
  V: OleVariant;
begin
  if not Ready then
    Exit;
  try
    V := FVoice;
    V.Speak(WideString(''), SVSFlagsAsync or SVSFPurgeBeforeSpeak);
  except
    on Exception do ;
  end;
end;

function TSapiSpeech.Speaking: Boolean;
var
  V: OleVariant;
begin
  Result := False;
  if not Ready then
    Exit;
  try
    V := FVoice;
    { WaitUntilDone(0) answers at once and waits for everything queued, so a text Speak has
      just queued counts as not done even before the engine starts on it. }
    Result := not Boolean(V.WaitUntilDone(0));
  except
    on Exception do
      Result := False;
  end;
end;
{$ENDIF}

function CreatePlatformSpeech: TSpeechEngine;
{$IF not defined(WINDOWS) and not defined(DARWIN)}
var
  Exe: string;
{$ENDIF}
begin
  {$IF defined(WINDOWS)}
  Result := TSapiSpeech.Create;
  {$ELSEIF defined(DARWIN)}
  Result := TProcessSpeech.Create(spSay, ExeSearch('say', ''));
  {$ELSE}
  Exe := ExeSearch('spd-say', '');
  if Exe <> '' then
    Result := TProcessSpeech.Create(spSpdSay, Exe)
  else
  begin
    Exe := ExeSearch('espeak-ng', '');
    Result := TProcessSpeech.Create(spEspeakNg, Exe);   // Available False when not found
  end;
  {$ENDIF}
end;

end.
