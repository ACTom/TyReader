unit tyreader.platform.frames;

{$mode objfpc}{$H+}

{ What a page that glides needs of the platform: a beat to draw frames on, a clock to move by,
  and a picture that can be copied to the window without a paint message. On Windows the beat is
  the desktop compositor's (so no frame is drawn that is never shown, on any refresh rate and
  over Remote Desktop too) and the picture is a DIB section; elsewhere the beat is a timer and
  the window is painted the ordinary way. }

interface

uses
  Classes, SysUtils, Controls, LCLType, LMessages, ExtCtrls, BGRABitmapTypes
  {$IFNDEF WINDOWS}, BGRABitmap{$ENDIF};

type
  { Calls OnFrame on the main thread, from the message loop, once a frame while it runs: never
    twice at once, and not again before the last call returned. }
  TFrameClock = class
  private
    FOnFrame: TNotifyEvent;
    FRunning: Boolean;
    {$IFDEF WINDOWS}
    FWindow: PtrUInt;      // the window the beat is posted to
    FBeat: TThread;
    procedure WindowMessage(var AMessage: TLMessage);
    {$ELSE}
    FTimer: TTimer;
    procedure TimerTick(Sender: TObject);
    {$ENDIF}
  public
    constructor Create(AOnFrame: TNotifyEvent);
    destructor Destroy; override;
    procedure Run;
    procedure Pause;
    property Running: Boolean read FRunning;
  end;

  { Width x Height pixels of BGRABitmap's own format, the rows a ring: what is copied from it
    goes on at row 0 after the last row. }
  TPixelRing = class
  private
    FWidth, FHeight: Integer;
    {$IFDEF WINDOWS}
    FDC, FBitmap, FOldBitmap: PtrUInt;
    FBits: PByte;
    {$ELSE}
    FBitmap: TBGRABitmap;
    {$ENDIF}
  public
    constructor Create(AWidth, AHeight: Integer);
    destructor Destroy; override;
    function Row(AIndex: Integer): PBGRAPixel;   // 0 .. Height - 1
    { Copies ARows rows from row AFrom on to the window of AControl, at ADestY of its client
      area. False, with nothing drawn, where the platform draws in a paint message only. }
    function ShowIn(AControl: TWinControl; ADestY, ARows, AFrom: Integer): Boolean;
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
  end;

{ Seconds on a clock that never goes back; for differences. }
function FrameSeconds: Double;

implementation

{$IFDEF WINDOWS}
uses
  Windows, LCLIntf, Forms;

const
  FrameMessage = LM_USER + 1;
  // so many beats in a row under so many ms are no beat: the compositor is not running
  InstantBeats = 3;
  InstantMs = 1;

type
  TBeatThread = class(TThread)
  private
    FWindow: HWND;
    FWake: PRTLEvent;
    FRunning, FWaiting: LongInt;   // FWaiting: a posted frame has not been handled yet
  protected
    procedure Execute; override;
  public
    constructor Create(AWindow: HWND);
    destructor Destroy; override;
    procedure SetRunning(AValue: Boolean);
    procedure Handled;
  end;

function DwmFlush: HRESULT; stdcall; external 'dwmapi.dll';

function FrameSeconds: Double;
var
  T, F: Int64;
begin
  QueryPerformanceFrequency(F);
  QueryPerformanceCounter(T);
  Result := T / F;
end;

{ TBeatThread }

constructor TBeatThread.Create(AWindow: HWND);
begin
  FWindow := AWindow;
  FWake := RTLEventCreate;
  inherited Create(False);
end;

destructor TBeatThread.Destroy;
begin
  Terminate;
  RTLEventSetEvent(FWake);
  inherited Destroy;   // waits for Execute
  RTLEventDestroy(FWake);
end;

procedure TBeatThread.SetRunning(AValue: Boolean);
begin
  InterlockedExchange(FRunning, Ord(AValue));
  if AValue then
    RTLEventSetEvent(FWake);
end;

procedure TBeatThread.Handled;
begin
  InterlockedExchange(FWaiting, 0);
end;

procedure TBeatThread.Execute;
var
  Last, Now: Double;
  Instant: Integer;
begin
  Last := 0;
  Instant := 0;
  while not Terminated do
  begin
    if InterlockedExchangeAdd(FRunning, 0) = 0 then
    begin
      RTLEventWaitFor(FWake);   // resets it
      Continue;
    end;
    if DwmFlush <> S_OK then
      SysUtils.Sleep(15);
    Now := FrameSeconds;
    if (Now - Last) * 1000 < InstantMs then
      Inc(Instant)
    else
      Instant := 0;
    if Instant >= InstantBeats then
      SysUtils.Sleep(15);
    Last := Now;
    if (InterlockedExchange(FWaiting, 1) = 0)
      and not Windows.PostMessage(FWindow, FrameMessage, 0, 0) then
      Handled;
  end;
end;

{ TFrameClock }

constructor TFrameClock.Create(AOnFrame: TNotifyEvent);
begin
  inherited Create;
  FOnFrame := AOnFrame;
  FWindow := LCLIntf.AllocateHWnd(@WindowMessage);
end;

destructor TFrameClock.Destroy;
begin
  FOnFrame := nil;
  FBeat.Free;
  if FWindow <> 0 then
    LCLIntf.DeallocateHWnd(FWindow);
  inherited Destroy;
end;

procedure TFrameClock.WindowMessage(var AMessage: TLMessage);
begin
  if AMessage.Msg <> FrameMessage then
  begin
    AMessage.Result := Windows.DefWindowProc(FWindow, AMessage.Msg, AMessage.WParam, AMessage.LParam);
    Exit;
  end;
  try
    try
      if FRunning and Assigned(FOnFrame) then
        FOnFrame(Self);
    except
      Application.HandleException(Self);   // not through the system's call of this window
    end;
  finally
    if FBeat <> nil then
      TBeatThread(FBeat).Handled;
  end;
end;

procedure TFrameClock.Run;
begin
  if FRunning then
    Exit;
  FRunning := True;
  if FBeat = nil then
    FBeat := TBeatThread.Create(FWindow);
  TBeatThread(FBeat).SetRunning(True);
end;

procedure TFrameClock.Pause;
begin
  if not FRunning then
    Exit;
  FRunning := False;
  TBeatThread(FBeat).SetRunning(False);
end;

{ TPixelRing }

constructor TPixelRing.Create(AWidth, AHeight: Integer);
var
  Info: Windows.TBitmapInfo;
  Bits: Pointer;
begin
  inherited Create;
  FWidth := AWidth;
  FHeight := AHeight;
  Info := Default(Windows.TBitmapInfo);
  Info.bmiHeader.biSize := SizeOf(Info.bmiHeader);
  Info.bmiHeader.biWidth := AWidth;
  Info.bmiHeader.biHeight := -AHeight;   // the first row first
  Info.bmiHeader.biPlanes := 1;
  Info.bmiHeader.biBitCount := 32;
  Bits := nil;
  FDC := Windows.CreateCompatibleDC(0);
  FBitmap := Windows.CreateDIBSection(FDC, Info, DIB_RGB_COLORS, Bits, 0, 0);
  if FBitmap = 0 then
    raise EOutOfMemory.CreateFmt('no picture of %d x %d', [AWidth, AHeight]);
  FBits := Bits;
  FOldBitmap := Windows.SelectObject(FDC, FBitmap);
end;

destructor TPixelRing.Destroy;
begin
  if FOldBitmap <> 0 then
    Windows.SelectObject(FDC, FOldBitmap);
  if FBitmap <> 0 then
    Windows.DeleteObject(FBitmap);
  if FDC <> 0 then
    Windows.DeleteDC(FDC);
  inherited Destroy;
end;

function TPixelRing.Row(AIndex: Integer): PBGRAPixel;
begin
  Result := PBGRAPixel(FBits + PtrInt(AIndex) * FWidth * SizeOf(TBGRAPixel));
end;

function TPixelRing.ShowIn(AControl: TWinControl; ADestY, ARows, AFrom: Integer): Boolean;
var
  Target: HDC;
  First: Integer;
begin
  Result := False;
  if not AControl.HandleAllocated then
    Exit;
  Target := Windows.GetDC(AControl.Handle);
  if Target = 0 then
    Exit;
  try
    GdiFlush;   // the rows were written behind GDI's back
    First := FHeight - AFrom;
    if First > ARows then
      First := ARows;
    Windows.BitBlt(Target, 0, ADestY, FWidth, First, FDC, 0, AFrom, SRCCOPY);
    if First < ARows then
      Windows.BitBlt(Target, 0, ADestY + First, FWidth, ARows - First, FDC, 0, 0, SRCCOPY);
  finally
    Windows.ReleaseDC(AControl.Handle, Target);
  end;
  Result := True;
end;

{$ELSE}

const
  FrameMs = 16;

function FrameSeconds: Double;
begin
  Result := GetTickCount64 / 1000;
end;

constructor TFrameClock.Create(AOnFrame: TNotifyEvent);
begin
  inherited Create;
  FOnFrame := AOnFrame;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := FrameMs;
  FTimer.OnTimer := @TimerTick;
end;

destructor TFrameClock.Destroy;
begin
  FTimer.Free;
  inherited Destroy;
end;

procedure TFrameClock.TimerTick(Sender: TObject);
begin
  if FRunning and Assigned(FOnFrame) then
    FOnFrame(Self);
end;

procedure TFrameClock.Run;
begin
  FRunning := True;
  FTimer.Enabled := True;
end;

procedure TFrameClock.Pause;
begin
  FRunning := False;
  FTimer.Enabled := False;
end;

constructor TPixelRing.Create(AWidth, AHeight: Integer);
begin
  inherited Create;
  FWidth := AWidth;
  FHeight := AHeight;
  FBitmap := TBGRABitmap.Create(AWidth, AHeight);
end;

destructor TPixelRing.Destroy;
begin
  FBitmap.Free;
  inherited Destroy;
end;

function TPixelRing.Row(AIndex: Integer): PBGRAPixel;
begin
  Result := FBitmap.ScanLine[AIndex];
end;

function TPixelRing.ShowIn(AControl: TWinControl; ADestY, ARows, AFrom: Integer): Boolean;
begin
  Result := False;
end;

{$ENDIF}

end.
