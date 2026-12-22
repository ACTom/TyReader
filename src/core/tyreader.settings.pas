unit tyreader.settings;

{$mode objfpc}{$H+}

interface

uses
  tyreader.jsonfile, tyreader.commands;

const
  SidebarMinWidth = 180;   // logical px
  SidebarMaxWidth = 600;
  SidebarTabCount = 3;     // chapters, bookmarks, search

type
  TReaderSettings = record
    ThemeName: string;
    ThemeMode: string;        // 'light' | 'dark'
    FontName: string;         // '' = the platform's default reading font
    FontSize: Integer;        // points, 6..72
    LineSpacingPct: Integer;  // 100..300
    ParaSpacing: Integer;     // logical px, 0..60
    IndentChars: Integer;     // 0..4
    LetterSpacing: Integer;   // logical px, 0..10
    MarginLeft, MarginRight: Integer;   // logical px, 0..300
    MarginTop, MarginBottom: Integer;   // logical px, 0..300
    WheelLines: Integer;      // 1..10
    ScrollBarMode: string;    // 'hidden' | 'auto' | 'always'
    ReadingScheme: string;    // 'theme' | 'paper' | 'green' | 'night' | 'custom'
    SchemeBackColor, SchemeTextColor: string;   // '#RRGGBB', upper case; the 'custom' pair
    BackgroundImage: string;  // absolute path or ''
    BackgroundMode: string;   // 'center' | 'stretch' | 'tile'
    ClickToTurn: Boolean;
    AutoTurnMode: string;     // 'line' | 'page' | 'scroll'
    AutoLineSeconds: Integer; // 1..60
    AutoPageSeconds: Integer; // 5..600
    AutoScrollSpeed: Integer; // logical px per second, 1..60
    Shortcuts: TShortcutMap;
    RestoreLastBook: Boolean;
    WindowLeft, WindowTop, WindowWidth, WindowHeight: Integer;  // 0 = let the form decide
    WindowMaximized: Boolean;
    // the main window's sidebar; not in the settings dialog, so its defaults leave them alone
    SidebarVisible: Boolean;
    SidebarWidth: Integer;    // logical px, SidebarMinWidth..SidebarMaxWidth
    SidebarTab: Integer;      // 0..SidebarTabCount - 1
    HanConversion: string;    // 'none' | 'simplified' | 'traditional' (HanConversionKey)
    SpeechVoice: string;      // a name from TSpeechEngine.Voices; '' = the default voice
    SpeechRate: Integer;      // -10..10, 0 = normal
    SpeechVolume: Integer;    // 0..100
    ShowTrayIcon: Boolean;    // the tray icon all the time, not only while the window is in it
    CloseToTray: Boolean;     // the close button puts the window in the tray; else it exits
    BossKeyEnabled: Boolean;  // the global boss key (where the platform has global keys)
    BossKey: Word;            // a TShortCut BossKeyAllowed allows; stored as ShortcutToText
    RestReminder: Boolean;    // a notice to rest after RestHours hours of reading time
    RestHours: Integer;       // 1..8
  end;

function DefaultSettings: TReaderSettings;
{ The colours ($AARRGGBB) of a preset scheme; False for 'theme', 'custom' and anything else. }
function SchemeColors(const AScheme: string; out ABack, AText: Cardinal): Boolean;
{ ASettings is always complete and in range, whatever the result. }
function LoadSettings(const AFileName: string; out ASettings: TReaderSettings): TJsonLoadResult;
procedure SaveSettings(const AFileName: string; const ASettings: TReaderSettings);
{ Whether AShortcut may be the boss key, which acts in every program: it has Ctrl, Alt or Meta
  (the Windows key), so it never types; it is none of the editing chords global commands are
  refused (IsEditingChord: Ctrl+A, C, V, X, Z, Y, Ctrl+Ins ...), so it never takes paste or
  undo from other programs; and ShortcutToText names it, so it can be stored. }
function BossKeyAllowed(AShortcut: Word): Boolean;

implementation

uses
  SysUtils, fpjson, tyreader.hanconv;

function SchemeColors(const AScheme: string; out ABack, AText: Cardinal): Boolean;
begin
  Result := True;
  if AScheme = 'paper' then
  begin
    ABack := $FFF4ECD8;  AText := $FF3A3226;
  end
  else if AScheme = 'green' then
  begin
    ABack := $FFCCE8CF;  AText := $FF1F3A24;
  end
  else if AScheme = 'night' then
  begin
    ABack := $FF1B1D22;  AText := $FF9DA3AE;
  end
  else
  begin
    ABack := 0;  AText := 0;
    Result := False;
  end;
end;

function OneOf(const AValue: string; const AAllowed: array of string; const ADefault: string): string;
var
  I: Integer;
begin
  for I := Low(AAllowed) to High(AAllowed) do
    if AValue = AAllowed[I] then
      Exit(AValue);
  Result := ADefault;
end;

function ValidColor(const AValue, ADefault: string): string;
var
  I: Integer;
begin
  Result := UpperCase(AValue);
  if (Length(Result) <> 7) or (Result[1] <> '#') then
    Exit(ADefault);
  for I := 2 to 7 do
    if not (Result[I] in ['0'..'9', 'A'..'F']) then
      Exit(ADefault);
end;

function BossKeyAllowed(AShortcut: Word): Boolean;
begin
  Result := (AShortcut and (scCtrl or scAlt or scMeta) <> 0) and not IsEditingChord(AShortcut)
    and (ShortcutToText(AShortcut) <> '');
end;

{ The boss key the file names, if BossKeyAllowed allows it; else ADefault. }
function ReadBossKey(AObj: TJSONObject; const ADefault: Word): Word;
begin
  if not TextToShortcut(JsonStr(AObj, 'bossKey', ''), Result) or not BossKeyAllowed(Result) then
    Result := ADefault;
end;

procedure LoadShortcuts(AObj: TJSONObject; var ASettings: TReaderSettings);
var
  Sc: TJSONObject;
  I, J, N: Integer;
  C: TCommand;
  Arr: TJSONArray;
  Item: TJSONData;
  V: Word;
begin
  if AObj.Find('shortcuts', jtObject) = nil then
    Exit;
  Sc := AObj.Objects['shortcuts'];
  for I := 0 to Sc.Count - 1 do
  begin
    if not CommandFromKey(Sc.Names[I], C) then
      Continue;
    if Sc.Items[I].JSONType <> jtArray then
      Continue;
    Arr := TJSONArray(Sc.Items[I]);
    N := 0;
    SetLength(ASettings.Shortcuts[C], 0);
    for J := 0 to Arr.Count - 1 do
    begin
      Item := Arr.Items[J];
      if (Item.JSONType = jtString) and TextToShortcut(Item.AsString, V) then
      begin
        SetLength(ASettings.Shortcuts[C], N + 1);
        ASettings.Shortcuts[C][N] := V;
        Inc(N);
      end;
    end;
    // a list with nothing readable in it is no list at all: keep the default
    if (N = 0) and (Arr.Count > 0) then
      ASettings.Shortcuts[C] := DefaultShortcuts(C);
  end;
end;

function DefaultSettings: TReaderSettings;
var
  C: TCommand;
begin
  Result.ThemeName := 'default';
  Result.ThemeMode := 'light';
  Result.FontName := '';
  Result.FontSize := 14;
  Result.LineSpacingPct := 150;
  Result.ParaSpacing := 8;
  Result.IndentChars := 2;
  Result.LetterSpacing := 0;
  Result.MarginLeft := 32;
  Result.MarginRight := 32;
  Result.MarginTop := 24;
  Result.MarginBottom := 24;
  Result.WheelLines := 3;
  Result.ScrollBarMode := 'auto';
  Result.ReadingScheme := 'theme';
  Result.SchemeBackColor := '#F4ECD8';
  Result.SchemeTextColor := '#3A3226';
  Result.BackgroundImage := '';
  Result.BackgroundMode := 'stretch';
  Result.ClickToTurn := False;
  Result.AutoTurnMode := 'scroll';
  Result.AutoLineSeconds := 4;
  Result.AutoPageSeconds := 40;
  Result.AutoScrollSpeed := 10;
  for C := Low(TCommand) to High(TCommand) do
    Result.Shortcuts[C] := DefaultShortcuts(C);
  Result.RestoreLastBook := True;
  Result.WindowLeft := 0;
  Result.WindowTop := 0;
  Result.WindowWidth := 0;
  Result.WindowHeight := 0;
  Result.WindowMaximized := False;
  Result.SidebarVisible := True;
  Result.SidebarWidth := 260;
  Result.SidebarTab := 0;
  Result.HanConversion := HanConversionKey(hcNone);
  Result.SpeechVoice := '';
  Result.SpeechRate := 0;
  Result.SpeechVolume := 100;
  Result.ShowTrayIcon := False;
  Result.CloseToTray := False;
  Result.BossKeyEnabled := False;
  Result.BossKey := scCtrl or (VK_A + 16);   // Ctrl+Q
  Result.RestReminder := False;
  Result.RestHours := 1;
end;

function LoadSettings(const AFileName: string; out ASettings: TReaderSettings): TJsonLoadResult;
var
  O: TJSONObject;
  D: TReaderSettings;
  Old: string;
begin
  D := DefaultSettings;
  ASettings := D;
  Result := LoadJsonObject(AFileName, O);
  if Result <> jlOk then
    Exit;
  try
    ASettings.ThemeName := JsonStr(O, 'themeName', D.ThemeName);
    if JsonStr(O, 'themeMode', D.ThemeMode) = 'dark' then
      ASettings.ThemeMode := 'dark'
    else
      ASettings.ThemeMode := 'light';
    ASettings.FontName := JsonStr(O, 'fontName', D.FontName);
    ASettings.FontSize := JsonInt(O, 'fontSize', D.FontSize, 6, 72);
    ASettings.LineSpacingPct := JsonInt(O, 'lineSpacingPct', D.LineSpacingPct, 100, 300);
    ASettings.ParaSpacing := JsonInt(O, 'paraSpacing', D.ParaSpacing, 0, 60);
    ASettings.IndentChars := JsonInt(O, 'indentChars', D.IndentChars, 0, 4);
    ASettings.LetterSpacing := JsonInt(O, 'letterSpacing', D.LetterSpacing, 0, 10);
    ASettings.MarginLeft := JsonInt(O, 'marginLeft', D.MarginLeft, 0, 300);
    ASettings.MarginRight := JsonInt(O, 'marginRight', D.MarginRight, 0, 300);
    ASettings.MarginTop := JsonInt(O, 'marginTop', D.MarginTop, 0, 300);
    ASettings.MarginBottom := JsonInt(O, 'marginBottom', D.MarginBottom, 0, 300);
    ASettings.WheelLines := JsonInt(O, 'wheelLines', D.WheelLines, 1, 10);
    // settings files of phase 1 and 2 only have showScrollBar
    if JsonBool(O, 'showScrollBar', True) then
      Old := 'auto'
    else
      Old := 'hidden';
    ASettings.ScrollBarMode := OneOf(JsonStr(O, 'scrollBarMode', Old),
      ['hidden', 'auto', 'always'], Old);
    ASettings.ReadingScheme := OneOf(JsonStr(O, 'readingScheme', D.ReadingScheme),
      ['theme', 'paper', 'green', 'night', 'custom'], D.ReadingScheme);
    ASettings.SchemeBackColor := ValidColor(JsonStr(O, 'schemeBackColor', D.SchemeBackColor),
      D.SchemeBackColor);
    ASettings.SchemeTextColor := ValidColor(JsonStr(O, 'schemeTextColor', D.SchemeTextColor),
      D.SchemeTextColor);
    ASettings.BackgroundImage := JsonStr(O, 'backgroundImage', D.BackgroundImage);
    ASettings.BackgroundMode := OneOf(JsonStr(O, 'backgroundMode', D.BackgroundMode),
      ['center', 'stretch', 'tile'], D.BackgroundMode);
    // not the 'clickToTurn' of older builds: it was on by default and written every time, so it
    // does not say what the user wants
    ASettings.ClickToTurn := JsonBool(O, 'clickTurnsPage', D.ClickToTurn);
    ASettings.AutoTurnMode := OneOf(JsonStr(O, 'autoTurnMode', D.AutoTurnMode),
      ['line', 'page', 'scroll'], D.AutoTurnMode);
    ASettings.AutoLineSeconds := JsonInt(O, 'autoLineSeconds', D.AutoLineSeconds, 1, 60);
    ASettings.AutoPageSeconds := JsonInt(O, 'autoPageSeconds', D.AutoPageSeconds, 5, 600);
    ASettings.AutoScrollSpeed := JsonInt(O, 'autoScrollSpeed', D.AutoScrollSpeed, 1, 60);
    LoadShortcuts(O, ASettings);
    ASettings.RestoreLastBook := JsonBool(O, 'restoreLastBook', D.RestoreLastBook);
    ASettings.WindowLeft := JsonInt(O, 'windowLeft', D.WindowLeft, -32768, 32767);
    ASettings.WindowTop := JsonInt(O, 'windowTop', D.WindowTop, -32768, 32767);
    ASettings.WindowWidth := JsonInt(O, 'windowWidth', D.WindowWidth, 0, 32767);
    ASettings.WindowHeight := JsonInt(O, 'windowHeight', D.WindowHeight, 0, 32767);
    ASettings.WindowMaximized := JsonBool(O, 'windowMaximized', D.WindowMaximized);
    ASettings.SidebarVisible := JsonBool(O, 'sidebarVisible', D.SidebarVisible);
    ASettings.SidebarWidth := JsonInt(O, 'sidebarWidth', D.SidebarWidth, SidebarMinWidth,
      SidebarMaxWidth);
    // a tab that does not exist is the first one, not the nearest
    ASettings.SidebarTab := JsonInt(O, 'sidebarTab', D.SidebarTab, Low(Integer), High(Integer));
    if (ASettings.SidebarTab < 0) or (ASettings.SidebarTab >= SidebarTabCount) then
      ASettings.SidebarTab := D.SidebarTab;
    // anything but a known key is no conversion
    ASettings.HanConversion := HanConversionKey(HanConversionFromKey(
      JsonStr(O, 'hanConversion', D.HanConversion)));
    // a voice this machine does not have is the engine's business: it falls back to the default
    ASettings.SpeechVoice := JsonStr(O, 'speechVoice', D.SpeechVoice);
    ASettings.SpeechRate := JsonInt(O, 'speechRate', D.SpeechRate, -10, 10);
    ASettings.SpeechVolume := JsonInt(O, 'speechVolume', D.SpeechVolume, 0, 100);
    ASettings.ShowTrayIcon := JsonBool(O, 'showTrayIcon', D.ShowTrayIcon);
    ASettings.CloseToTray := JsonBool(O, 'closeToTray', D.CloseToTray);
    ASettings.BossKeyEnabled := JsonBool(O, 'bossKeyEnabled', D.BossKeyEnabled);
    ASettings.BossKey := ReadBossKey(O, D.BossKey);
    ASettings.RestReminder := JsonBool(O, 'restReminder', D.RestReminder);
    ASettings.RestHours := JsonInt(O, 'restHours', D.RestHours, 1, 8);
  finally
    O.Free;
  end;
end;

procedure SaveSettings(const AFileName: string; const ASettings: TReaderSettings);
var
  O, Sc: TJSONObject;
  Arr: TJSONArray;
  C: TCommand;
  I: Integer;
begin
  O := TJSONObject.Create;
  try
    O.Add('themeName', ASettings.ThemeName);
    O.Add('themeMode', ASettings.ThemeMode);
    O.Add('fontName', ASettings.FontName);
    O.Add('fontSize', ASettings.FontSize);
    O.Add('lineSpacingPct', ASettings.LineSpacingPct);
    O.Add('paraSpacing', ASettings.ParaSpacing);
    O.Add('indentChars', ASettings.IndentChars);
    O.Add('letterSpacing', ASettings.LetterSpacing);
    O.Add('marginLeft', ASettings.MarginLeft);
    O.Add('marginRight', ASettings.MarginRight);
    O.Add('marginTop', ASettings.MarginTop);
    O.Add('marginBottom', ASettings.MarginBottom);
    O.Add('wheelLines', ASettings.WheelLines);
    O.Add('scrollBarMode', ASettings.ScrollBarMode);
    O.Add('readingScheme', ASettings.ReadingScheme);
    O.Add('schemeBackColor', ASettings.SchemeBackColor);
    O.Add('schemeTextColor', ASettings.SchemeTextColor);
    O.Add('backgroundImage', ASettings.BackgroundImage);
    O.Add('backgroundMode', ASettings.BackgroundMode);
    O.Add('clickTurnsPage', ASettings.ClickToTurn);
    O.Add('autoTurnMode', ASettings.AutoTurnMode);
    O.Add('autoLineSeconds', ASettings.AutoLineSeconds);
    O.Add('autoPageSeconds', ASettings.AutoPageSeconds);
    O.Add('autoScrollSpeed', ASettings.AutoScrollSpeed);
    O.Add('restoreLastBook', ASettings.RestoreLastBook);
    O.Add('windowLeft', ASettings.WindowLeft);
    O.Add('windowTop', ASettings.WindowTop);
    O.Add('windowWidth', ASettings.WindowWidth);
    O.Add('windowHeight', ASettings.WindowHeight);
    O.Add('windowMaximized', ASettings.WindowMaximized);
    O.Add('sidebarVisible', ASettings.SidebarVisible);
    O.Add('sidebarWidth', ASettings.SidebarWidth);
    O.Add('sidebarTab', ASettings.SidebarTab);
    O.Add('hanConversion', ASettings.HanConversion);
    O.Add('speechVoice', ASettings.SpeechVoice);
    O.Add('speechRate', ASettings.SpeechRate);
    O.Add('speechVolume', ASettings.SpeechVolume);
    O.Add('showTrayIcon', ASettings.ShowTrayIcon);
    O.Add('closeToTray', ASettings.CloseToTray);
    O.Add('bossKeyEnabled', ASettings.BossKeyEnabled);
    O.Add('bossKey', ShortcutToText(ASettings.BossKey));
    O.Add('restReminder', ASettings.RestReminder);
    O.Add('restHours', ASettings.RestHours);
    Sc := nil;
    for C := Low(TCommand) to High(TCommand) do
      if not SameShortcuts(ASettings.Shortcuts[C], DefaultShortcuts(C)) then
      begin
        if Sc = nil then
          Sc := TJSONObject.Create;
        Arr := TJSONArray.Create;
        for I := 0 to High(ASettings.Shortcuts[C]) do
          if ShortcutToText(ASettings.Shortcuts[C][I]) <> '' then
            Arr.Add(ShortcutToText(ASettings.Shortcuts[C][I]));
        Sc.Add(CommandKey(C), Arr);
      end;
    if Sc <> nil then
      O.Add('shortcuts', Sc);
    SaveJsonObjectAtomic(AFileName, O);
  finally
    O.Free;
  end;
end;

end.
