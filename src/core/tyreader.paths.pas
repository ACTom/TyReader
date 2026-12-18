unit tyreader.paths;

{$mode objfpc}{$H+}

interface

{ Directory that holds settings and library files, with a trailing PathDelim.
  Created if missing. A "data" folder next to the program wins (portable
  install); otherwise the per-user config directory is used. }
function DataDir: string;
function SettingsFileName: string;
function LibraryFileName: string;
{ For tests: forces DataDir to ADir. An empty string restores the default. }
procedure OverrideDataDir(const ADir: string);

implementation

uses
  SysUtils;

var
  GOverride: string = '';

procedure OverrideDataDir(const ADir: string);
begin
  if ADir = '' then
    GOverride := ''
  else
    GOverride := IncludeTrailingPathDelimiter(ADir);
end;

function DataDir: string;
var
  Portable: string;
begin
  if GOverride <> '' then
    Result := GOverride
  else
  begin
    Portable := IncludeTrailingPathDelimiter(
      ExtractFilePath(ParamStr(0)) + 'data');
    if DirectoryExists(Portable) then
      Result := Portable
    else
      Result := IncludeTrailingPathDelimiter(GetAppConfigDir(False));
  end;
  ForceDirectories(Result);
end;

function SettingsFileName: string;
begin
  Result := DataDir + 'settings.json';
end;

function LibraryFileName: string;
begin
  Result := DataDir + 'library.json';
end;

end.
