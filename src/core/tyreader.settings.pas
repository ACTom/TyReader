unit tyreader.settings;

{$mode objfpc}{$H+}

interface

uses
  tyreader.jsonfile;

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
  end;

function DefaultSettings: TReaderSettings;
{ ASettings is always complete and in range, whatever the result. }
function LoadSettings(const AFileName: string; out ASettings: TReaderSettings): TJsonLoadResult;
procedure SaveSettings(const AFileName: string; const ASettings: TReaderSettings);

implementation

uses
  SysUtils, fpjson;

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
end;

function ReadInt(AObj: TJSONObject; const AKey: string; ADefault, AMin, AMax: Integer): Integer;
var
  Item: TJSONData;
  V: Int64;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtNumber) then
  begin
    try
      V := Item.AsInt64;
    except
      on Exception do
        Exit;  // does not fit an integer: keep the default
    end;
    if V < AMin then
      V := AMin
    else if V > AMax then
      V := AMax;
    Result := Integer(V);
  end;
end;

function ReadBool(AObj: TJSONObject; const AKey: string; ADefault: Boolean): Boolean;
var
  Item: TJSONData;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtBoolean) then
    Result := Item.AsBoolean;
end;

function ReadStr(AObj: TJSONObject; const AKey, ADefault: string): string;
var
  Item: TJSONData;
begin
  Result := ADefault;
  Item := AObj.Find(AKey);
  if (Item <> nil) and (Item.JSONType = jtString) then
    Result := Item.AsString;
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
    ASettings.ThemeName := ReadStr(O, 'themeName', D.ThemeName);
    if ReadStr(O, 'themeMode', D.ThemeMode) = 'dark' then
      ASettings.ThemeMode := 'dark'
    else
      ASettings.ThemeMode := 'light';
    ASettings.FontName := ReadStr(O, 'fontName', D.FontName);
    ASettings.FontSize := ReadInt(O, 'fontSize', D.FontSize, 6, 72);
    ASettings.LineSpacingPct := ReadInt(O, 'lineSpacingPct', D.LineSpacingPct, 100, 300);
    ASettings.ParaSpacing := ReadInt(O, 'paraSpacing', D.ParaSpacing, 0, 60);
    ASettings.IndentChars := ReadInt(O, 'indentChars', D.IndentChars, 0, 4);
    ASettings.LetterSpacing := ReadInt(O, 'letterSpacing', D.LetterSpacing, 0, 10);
    ASettings.MarginLeft := ReadInt(O, 'marginLeft', D.MarginLeft, 0, 300);
    ASettings.MarginRight := ReadInt(O, 'marginRight', D.MarginRight, 0, 300);
    ASettings.MarginTop := ReadInt(O, 'marginTop', D.MarginTop, 0, 300);
    ASettings.MarginBottom := ReadInt(O, 'marginBottom', D.MarginBottom, 0, 300);
    ASettings.WheelLines := ReadInt(O, 'wheelLines', D.WheelLines, 1, 10);
    ASettings.ShowScrollBar := ReadBool(O, 'showScrollBar', D.ShowScrollBar);
    ASettings.RestoreLastBook := ReadBool(O, 'restoreLastBook', D.RestoreLastBook);
    ASettings.WindowLeft := ReadInt(O, 'windowLeft', D.WindowLeft, -32768, 32767);
    ASettings.WindowTop := ReadInt(O, 'windowTop', D.WindowTop, -32768, 32767);
    ASettings.WindowWidth := ReadInt(O, 'windowWidth', D.WindowWidth, 0, 32767);
    ASettings.WindowHeight := ReadInt(O, 'windowHeight', D.WindowHeight, 0, 32767);
    ASettings.WindowMaximized := ReadBool(O, 'windowMaximized', D.WindowMaximized);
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
    SaveJsonObjectAtomic(AFileName, O);
  finally
    O.Free;
  end;
end;

end.
