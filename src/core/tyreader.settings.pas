unit tyreader.settings;

{$mode objfpc}{$H+}

interface

uses
  tyreader.jsonfile;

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
    ShowScrollBar: Boolean;
    RestoreLastBook: Boolean;
    WindowLeft, WindowTop, WindowWidth, WindowHeight: Integer;  // 0 = let the form decide
    WindowMaximized: Boolean;
    // the main window's sidebar; not in the settings dialog, so its defaults leave them alone
    SidebarVisible: Boolean;
    SidebarWidth: Integer;    // logical px, SidebarMinWidth..SidebarMaxWidth
    SidebarTab: Integer;      // 0..SidebarTabCount - 1
  end;

function DefaultSettings: TReaderSettings;
{ ASettings is always complete and in range, whatever the result. }
function LoadSettings(const AFileName: string; out ASettings: TReaderSettings): TJsonLoadResult;
procedure SaveSettings(const AFileName: string; const ASettings: TReaderSettings);

implementation

uses
  fpjson;

function DefaultSettings: TReaderSettings;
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
  Result.ShowScrollBar := True;
  Result.RestoreLastBook := True;
  Result.WindowLeft := 0;
  Result.WindowTop := 0;
  Result.WindowWidth := 0;
  Result.WindowHeight := 0;
  Result.WindowMaximized := False;
  Result.SidebarVisible := True;
  Result.SidebarWidth := 260;
  Result.SidebarTab := 0;
end;

function LoadSettings(const AFileName: string; out ASettings: TReaderSettings): TJsonLoadResult;
var
  O: TJSONObject;
  D: TReaderSettings;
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
    ASettings.ShowScrollBar := JsonBool(O, 'showScrollBar', D.ShowScrollBar);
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
  finally
    O.Free;
  end;
end;

procedure SaveSettings(const AFileName: string; const ASettings: TReaderSettings);
var
  O: TJSONObject;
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
    O.Add('showScrollBar', ASettings.ShowScrollBar);
    O.Add('restoreLastBook', ASettings.RestoreLastBook);
    O.Add('windowLeft', ASettings.WindowLeft);
    O.Add('windowTop', ASettings.WindowTop);
    O.Add('windowWidth', ASettings.WindowWidth);
    O.Add('windowHeight', ASettings.WindowHeight);
    O.Add('windowMaximized', ASettings.WindowMaximized);
    O.Add('sidebarVisible', ASettings.SidebarVisible);
    O.Add('sidebarWidth', ASettings.SidebarWidth);
    O.Add('sidebarTab', ASettings.SidebarTab);
    SaveJsonObjectAtomic(AFileName, O);
  finally
    O.Free;
  end;
end;

end.
