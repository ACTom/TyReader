unit test.lang;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyControls.StrConsts, tyreader.lang;

type
  TLangTest = class(TTestCase)
  private
    function RepoLanguages: string;
  published
    procedure LoadsTheChineseCaptions;
    procedure MissingFolderIsFalse;
  end;

implementation

{ <repo>\languages, found from the test executable (tests\ is one level below the root). }
function TLangTest.RepoLanguages: string;
begin
  Result := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'languages')
    + PathDelim;
end;

procedure TLangTest.LoadsTheChineseCaptions;
begin
  AssertTrue(LoadTyControlsChinese(RepoLanguages));
  AssertEquals('No', '否', rsMsgBtnNo);
  AssertEquals('Yes', '是', rsMsgBtnYes);
  AssertEquals('OK', '确定', rsMsgBtnOK);
  AssertEquals('Cancel', '取消', rsMsgBtnCancel);
  AssertEquals('Confirm', '确认', rsMsgTypeConfirm);
end;

procedure TLangTest.MissingFolderIsFalse;
begin
  AssertFalse(LoadTyControlsChinese(RepoLanguages + 'no-such-folder' + PathDelim));
  AssertFalse(LoadTyControlsChinese(''));
end;

initialization
  RegisterTest(TLangTest);

end.
