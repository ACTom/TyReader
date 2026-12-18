unit tyreader.paths;

{$mode objfpc}{$H+}

interface

{ Directory that holds settings and library files, with a trailing PathDelim.
  Created if missing. The directory is ResolveDataDir's. }
function DataDir: string;
{ Which directory DataDir uses, with a trailing PathDelim; creates nothing. In order: the
  override, a "data" folder next to the program (portable install), the per-user config
  directory. }
function ResolveDataDir: string;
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

const
  cDataDirName = 'TyReader';

function DataDirName: string;
begin
  Result := cDataDirName;
end;

{ The per-user config directory named TyReader on every platform (%LOCALAPPDATA% on
  Windows, $XDG_CONFIG_HOME or ~/.config on Linux and macOS), whatever the program file is
  called. GetAppConfigDir names it after ApplicationName, which follows the executable's
  name or, once the LCL application exists, its Title; the hook is swapped for this one
  call only, so nothing else that reads ApplicationName changes. }
function UserDataDir: string;
var
  Saved: TGetAppNameEvent;
begin
  Saved := OnGetApplicationName;
  OnGetApplicationName := @DataDirName;
  try
    Result := IncludeTrailingPathDelimiter(GetAppConfigDir(False));
  finally
    OnGetApplicationName := Saved;
  end;
end;

function ResolveDataDir: string;
var
  Portable: string;
begin
  if GOverride <> '' then
    Exit(GOverride);
  Portable := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'data');
  if DirectoryExists(Portable) then
    Result := Portable
  else
    Result := UserDataDir;
end;

function DataDir: string;
begin
  Result := ResolveDataDir;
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
