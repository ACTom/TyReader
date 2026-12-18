unit tyreader.platform;

{$mode objfpc}{$H+}

interface

{ The platform's preferred reading font when it is installed, else ''. }
function PlatformReadingFont: string;

implementation

uses
  SysUtils, Forms;

const
  {$IF defined(WINDOWS)}
  PreferredReadingFont = 'Microsoft YaHei';
  {$ELSEIF defined(DARWIN)}
  PreferredReadingFont = 'PingFang SC';
  {$ELSE}
  PreferredReadingFont = 'Noto Sans CJK SC';
  {$ENDIF}

function PlatformReadingFont: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Screen.Fonts.Count - 1 do
    if SameText(Screen.Fonts[I], PreferredReadingFont) then
      Exit(PreferredReadingFont);
end;

end.
