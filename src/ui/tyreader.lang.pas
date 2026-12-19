unit tyreader.lang;

{$mode objfpc}{$H+}

interface

{ Applies the Chinese translation of tyControls.StrConsts (the captions of TyMessageDlg and
  TyInputQuery) from <ADir>\tycontrols.strconsts.zh_CN.po. False when the file is missing or
  cannot be applied; the English strings then stay. }
function LoadTyControlsChinese(const ADir: string): Boolean;

{ The `languages` folder next to the executable, with a trailing path delimiter. }
function DefaultLanguagesDir: string;

implementation

uses
  SysUtils, Translations;

function LoadTyControlsChinese(const ADir: string): Boolean;
var
  FileName: string;
begin
  Result := False;
  if ADir = '' then
    Exit;
  FileName := IncludeTrailingPathDelimiter(ADir) + 'tycontrols.strconsts.zh_CN.po';
  if not FileExists(FileName) then
    Exit;
  try
    // LCLTranslator's TranslateUnitResourceStringsEx builds 'tycontrols.zh_CN.po' from the
    // base name (ChangeFileExt eats '.strconsts'), so the file is applied by its full name.
    Result := TranslateUnitResourceStrings('tyControls.StrConsts', FileName);
  except
    Result := False;
  end;
end;

function DefaultLanguagesDir: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'languages' + PathDelim;
end;

end.
