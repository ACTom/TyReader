unit tyreader.platform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  SysUtils;

{ The platform's preferred reading font, as Screen.Fonts lists it, when it is installed;
  else ''. }
function PlatformReadingFont: string;
{ The names the preferred reading font may be listed under (a localised system lists the
  localised family name only). }
function PlatformReadingFontNames: TStringArray;

implementation

uses
  Forms;

function PlatformReadingFontNames: TStringArray;
begin
  {$IF defined(WINDOWS)}
  Result := ['Microsoft YaHei', '微软雅黑'];
  {$ELSEIF defined(DARWIN)}
  Result := ['PingFang SC'];
  {$ELSE}
  Result := ['Noto Sans CJK SC'];
  {$ENDIF}
end;

function PlatformReadingFont: string;
var
  Name: string;
  I: Integer;
begin
  Result := '';
  for Name in PlatformReadingFontNames do
    for I := 0 to Screen.Fonts.Count - 1 do
      if SameText(Screen.Fonts[I], Name) then
        Exit(Screen.Fonts[I]);
end;

end.
