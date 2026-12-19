unit tyreader.platform.hotkey;

{$mode objfpc}{$H+}

{ A global hot key: one key, pressed in any program, that fires an event in this one. Windows
  only (RegisterHotKey); elsewhere nothing is supported and nothing registers. }

interface

uses
  Classes, SysUtils;

type
  TGlobalHotKey = class
  private
    FOnFire: TNotifyEvent;
    FShortCut: Word;
    FWindow: PtrUInt;   // Windows: the message-only window WM_HOTKEY comes to; 0 none yet
  protected
    { What the key's press does: OnFire, with this object as the sender. }
    procedure Fire;
  public
    { AOnFire runs on the main thread, from the message loop, when the key is pressed. }
    constructor Create(AOnFire: TNotifyEvent);
    destructor Destroy; override;   // unregisters
    { False off Windows: no key can be registered there. }
    function Supported: Boolean; virtual;
    { Registers AShortCut (LCL's TShortCut: a key in the low byte, scCtrl, scAlt, scShift,
      scMeta), letting go of the key held before first. False, with no key held, for 0, for
      modifiers without a key, where it is not supported, and when another program (or another
      instance) holds the key. }
    function Register(AShortCut: Word): Boolean; virtual;
    procedure Unregister; virtual;
    { The key held now; 0 none. }
    property ShortCut: Word read FShortCut;
  end;

implementation

uses
  {$IFDEF WINDOWS}Windows, Forms,{$ENDIF}
  tyreader.commands;

{$IFDEF WINDOWS}
const
  HotKeyId = 1;   // each instance has a window of its own, so one id each is enough
  MOD_NOREPEAT = $4000;   // Windows 7 and later: holding the key fires once
  HWND_MESSAGE = HWND(-3);
  HotKeyClassName: UnicodeString = 'TyReaderGlobalHotKey';

var
  ClassRegistered: Boolean = False;

function HotKeyWndProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT;
  stdcall;
var
  Owner: TGlobalHotKey;
begin
  if (AMsg = WM_HOTKEY) and (AWParam = HotKeyId) then
  begin
    Owner := TGlobalHotKey(GetWindowLongPtrW(AWnd, GWLP_USERDATA));
    if Owner <> nil then
      try
        Owner.Fire;
      except
        // an exception must not cross the system's frames back into the message loop
        Application.HandleException(Owner);
      end;
    Exit(0);
  end;
  Result := DefWindowProcW(AWnd, AMsg, AWParam, ALParam);
end;

function EnsureWindowClass: Boolean;
var
  WC: TWndClassW;
begin
  if not ClassRegistered then
  begin
    WC := Default(TWndClassW);
    WC.lpfnWndProc := @HotKeyWndProc;
    WC.hInstance := HInstance;
    WC.lpszClassName := PWideChar(HotKeyClassName);
    ClassRegistered := Windows.RegisterClassW(WC) <> 0;
  end;
  Result := ClassRegistered;
end;
{$ENDIF}

constructor TGlobalHotKey.Create(AOnFire: TNotifyEvent);
begin
  inherited Create;
  FOnFire := AOnFire;
end;

destructor TGlobalHotKey.Destroy;
begin
  Unregister;
  {$IFDEF WINDOWS}
  if FWindow <> 0 then
    DestroyWindow(HWND(FWindow));
  {$ENDIF}
  FWindow := 0;
  inherited Destroy;
end;

procedure TGlobalHotKey.Fire;
begin
  if Assigned(FOnFire) then
    FOnFire(Self);
end;

function TGlobalHotKey.Supported: Boolean;
begin
  {$IFDEF WINDOWS}
  Result := True;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function TGlobalHotKey.Register(AShortCut: Word): Boolean;
{$IFDEF WINDOWS}
var
  Mods: UINT;
  Wnd: HWND;
{$ENDIF}
begin
  Unregister;
  Result := False;
  if (AShortCut and $FF = 0) or not Supported then
    Exit;
  {$IFDEF WINDOWS}
  if FWindow = 0 then
  begin
    if not EnsureWindowClass then
      Exit;
    // a message-only window: never shown, never in the task bar, only WM_HOTKEY to receive
    Wnd := CreateWindowExW(0, PWideChar(HotKeyClassName), nil, 0, 0, 0, 0, 0, HWND_MESSAGE, 0,
      HInstance, nil);
    if Wnd = 0 then
      Exit;
    SetWindowLongPtrW(Wnd, GWLP_USERDATA, LONG_PTR(Self));
    FWindow := PtrUInt(Wnd);
  end;
  Mods := MOD_NOREPEAT;
  if AShortCut and scCtrl <> 0 then
    Mods := Mods or MOD_CONTROL;
  if AShortCut and scAlt <> 0 then
    Mods := Mods or MOD_ALT;
  if AShortCut and scShift <> 0 then
    Mods := Mods or MOD_SHIFT;
  if AShortCut and scMeta <> 0 then
    Mods := Mods or MOD_WIN;
  Result := RegisterHotKey(HWND(FWindow), HotKeyId, Mods, AShortCut and $FF);
  if Result then
    FShortCut := AShortCut;
  {$ENDIF}
end;

procedure TGlobalHotKey.Unregister;
begin
  if FShortCut = 0 then
    Exit;
  {$IFDEF WINDOWS}
  UnregisterHotKey(HWND(FWindow), HotKeyId);
  {$ENDIF}
  FShortCut := 0;
end;

end.
