unit test.copyform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Controls, Forms, LazUTF8, fpcunit, testregistry,
  tyControls.Controller,
  tyreader.copyform,
  test.view, test.mainform;

type
  TCopyFormTest = class(TTestCase)
  private
    F: TCopyPageForm;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure CopyFormShowsThePage;
    procedure CopiesTheSelection;
    procedure CopiesEverythingWithoutASelection;
    procedure WritesCopyFormSamples;
  end;

implementation

procedure TCopyFormTest.SetUp;
begin
  F := TCopyPageForm.Create(nil);
end;

procedure TCopyFormTest.TearDown;
begin
  FreeAndNil(F);
  TyDefaultController.Mode := 'light';
end;

procedure TCopyFormTest.CopyFormShowsThePage;
begin
  F.LoadText('甲'#10'乙');
  AssertEquals('two lines', 2, F.PageMemo.Lines.Count);
  AssertEquals('甲', F.PageMemo.Lines[0]);
  AssertEquals('乙', F.PageMemo.Lines[1]);
  AssertEquals('nothing selected', 0, F.PageMemo.SelLength);
  AssertTrue('read only', F.PageMemo.ReadOnly);
  AssertTrue('wrapped', F.PageMemo.WordWrap);
  AssertTrue('fills the window', F.PageMemo.Align = alClient);
  AssertEquals('复制', F.Caption);
  AssertTrue('its own title bar', F.TitleBar = F.WindowBar);
  AssertEquals('复制并关闭', F.CopyButton.Caption);
  AssertTrue('Enter copies', F.CopyButton.Default);
  AssertEquals('and closes', mrOk, F.CopyButton.ModalResult);
  AssertEquals('关闭', F.CloseButton.Caption);
  AssertTrue('Esc closes', F.CloseButton.Cancel);
  AssertEquals(mrCancel, F.CloseButton.ModalResult);
end;

procedure TCopyFormTest.CopiesTheSelection;
begin
  F.LoadText('甲'#10'乙');
  F.PageMemo.SelStart := UTF8Length('甲' + LineEnding);
  F.PageMemo.SelLength := 1;
  AssertEquals('乙', F.TextToCopy);
  F.PageMemo.SelStart := 0;
  F.PageMemo.SelLength := 1;
  AssertEquals('甲', F.TextToCopy);
  F.PageMemo.SelLength := UTF8Length('甲' + LineEnding + '乙');
  AssertEquals('across a break: the platform''s', '甲' + LineEnding + '乙', F.TextToCopy);
end;

procedure TCopyFormTest.CopiesEverythingWithoutASelection;
const
  Whole = '甲' + LineEnding + '乙' + LineEnding + '丙';
begin
  F.LoadText('甲'#10'乙'#10'丙');
  AssertEquals('the whole page, the platform''s line breaks', Whole, F.TextToCopy);
  F.PageMemo.SelStart := 1;
  F.PageMemo.SelLength := 3;
  F.PageMemo.SelLength := 0;
  AssertEquals('a selection given up', Whole, F.TextToCopy);
  F.PageMemo.SelStart := 0;
  F.PageMemo.SelLength := 1;
  F.LoadText('丁');
  AssertEquals('another page: what was selected is gone', '丁', F.TextToCopy);
end;

procedure TCopyFormTest.WritesCopyFormSamples;
const
  Page =
    '　　天亮之前，雾从河面上漫过来，先是吞了对岸的柳树，又吞了渡口那盏昏黄的灯。'#10 +
    '　　老周把船拴好，蹲在石阶上抽烟。烟头一明一灭，像是在跟谁打着暗号。'#10 +
    '　　“今天怕是没人过河了。”他自言自语，把烟灰弹进水里。'#10 +
    '　　话音刚落，雾里传来脚步声，不紧不慢，一下一下踩在湿漉漉的石板上。';
var
  Ctrl: TTyStyleController;
  Mode: string;
begin
  Ctrl := TTyStyleController.Create(nil);
  try
    Ctrl.ThemeName := 'default';
    F.Controller := Ctrl;
    for Mode in ['light', 'dark'] do
    begin
      Ctrl.Mode := Mode;
      F.LoadText(Page);
      SaveWindowSample(F, 'copyform-' + Mode + '.png');
    end;
    F.Controller := nil;
  finally
    Ctrl.Free;
  end;
  AssertEquals('the global mode is untouched', 'light', TyDefaultController.Mode);
  AssertTrue(FileExists(LookSampleDir + 'copyform-light.png'));
  AssertTrue(FileExists(LookSampleDir + 'copyform-dark.png'));
end;

initialization
  RegisterTest(TCopyFormTest);

end.
