unit test.tocrulesform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, FileUtil, fpcunit, testregistry,
  tyControls.Controller, tyControls.Form, tyControls.TyLabel, tyControls.Button,
  tyControls.Edit, tyControls.ComboBox, tyControls.ListBox,
  tyreader.textdoc, tyreader.toc, tyreader.strings, tyreader.tocrulesform,
  test.view, test.support;

type
  TTocRulesFormTest = class(TTestCase)
  private
    F: TTocRulesForm;
    FDoc: TTextDoc;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure LoadsAutomatic;
    procedure LoadsAPreset;
    procedure LoadsCustom;
    procedure PresetFillsThePattern;
    procedure EditingSwitchesToCustom;
    procedure PreviewFollowsThePattern;
    procedure BadPatternDisablesApply;
    procedure CustomKeepsItsText;
    procedure PresetCaptionsComeFromTheStrings;
    procedure WritesTocRulesSamples;
  end;

implementation

const
  DocText =
    '序言'#10 +
    '第一章　开始'#10 +
    '正文正文正文'#10 +
    '第二章　继续'#10 +
    '正文正文正文'#10 +
    'Part 1'#10 +
    'Part 2'#10 +
    'Part 3'#10 +
    'Part 4'#10;

procedure TTocRulesFormTest.SetUp;
begin
  FDoc := TTextDoc.Create(UnicodeString(DocText));
  F := TTocRulesForm.Create(nil);
end;

procedure TTocRulesFormTest.TearDown;
begin
  FreeAndNil(F);
  FreeAndNil(FDoc);
  TyDefaultController.Mode := 'light';
end;

procedure TTocRulesFormTest.LoadsAutomatic;
begin
  F.LoadFrom(FDoc, '');
  AssertEquals(0, F.PresetCombo.ItemIndex);
  AssertTrue(F.Pattern = '');
  AssertEquals('', F.PatternEdit.Text);
  AssertTrue(F.PatternEdit.ReadOnly);
  AssertEquals('the document''s chapters', 3, F.PreviewList.Count);   // 序言 is a heading too
  AssertEquals('第一章　开始', F.PreviewList.Items[1]);
  AssertTrue(F.ApplyButton.Enabled);
end;

procedure TTocRulesFormTest.LoadsAPreset;
var
  I: Integer;
begin
  for I := 0 to TocPresetCount - 1 do
  begin
    F.LoadFrom(FDoc, TocPresetPattern(I));
    AssertEquals(I + 1, F.PresetCombo.ItemIndex);
    AssertTrue(F.PatternEdit.ReadOnly);
    AssertTrue(F.Pattern = TocPresetPattern(I));
  end;
end;

procedure TTocRulesFormTest.LoadsCustom;
begin
  F.LoadFrom(FDoc, '^Part');
  AssertEquals(4, F.PresetCombo.ItemIndex);
  AssertEquals('^Part', F.PatternEdit.Text);
  AssertFalse(F.PatternEdit.ReadOnly);
  AssertTrue(F.Pattern = '^Part');
  AssertEquals(4, F.PreviewList.Count);
end;

procedure TTocRulesFormTest.PresetFillsThePattern;
begin
  F.LoadFrom(FDoc, '^Part');
  F.PresetCombo.ItemIndex := 1;
  AssertTrue(UnicodeString(F.PatternEdit.Text) = TocPresetPattern(0));
  AssertTrue(F.PatternEdit.ReadOnly);
  AssertTrue(F.Pattern = TocPresetPattern(0));
  AssertEquals(3, F.PreviewList.Count);
  F.PresetCombo.ItemIndex := 0;
  AssertEquals('automatic empties the edit', '', F.PatternEdit.Text);
  AssertTrue(F.Pattern = '');
end;

procedure TTocRulesFormTest.EditingSwitchesToCustom;
begin
  F.LoadFrom(FDoc, TocPresetPattern(0));
  F.PatternEdit.ReadOnly := False;   // what a typing user could do after choosing 自定义
  F.PatternEdit.Text := '^Part \d';
  AssertEquals(4, F.PresetCombo.ItemIndex);
  AssertTrue(F.Pattern = '^Part \d');
  AssertFalse(F.PatternEdit.ReadOnly);
end;

procedure TTocRulesFormTest.PreviewFollowsThePattern;
begin
  F.LoadFrom(FDoc, '');
  AssertEquals(Format(rsTocFound, [3]), F.HintLabel.Caption);
  F.PresetCombo.ItemIndex := 4;                 // 自定义: editable
  F.PatternEdit.Text := '^Part';
  AssertEquals(4, F.PreviewList.Count);
  AssertEquals('Part 2', F.PreviewList.Items[1]);
  AssertEquals(Format(rsTocFound, [4]), F.HintLabel.Caption);
  F.PatternEdit.Text := '^Nothing here';
  AssertEquals(0, F.PreviewList.Count);
  AssertEquals(rsTocNoMatch, F.HintLabel.Caption);
  AssertTrue('no match still applies', F.ApplyButton.Enabled);
end;

procedure TTocRulesFormTest.BadPatternDisablesApply;
begin
  F.LoadFrom(FDoc, '');
  F.PresetCombo.ItemIndex := 4;
  F.PatternEdit.Text := '(';
  AssertFalse(F.ApplyButton.Enabled);
  AssertEquals(1, Pos('正则写错了', F.HintLabel.Caption));
  AssertEquals(0, F.PreviewList.Count);
  F.PatternEdit.Text := '^Part';
  AssertTrue(F.ApplyButton.Enabled);
  AssertEquals(4, F.PreviewList.Count);
end;

procedure TTocRulesFormTest.CustomKeepsItsText;
begin
  F.LoadFrom(FDoc, '^Part');
  F.PresetCombo.ItemIndex := 1;
  F.PresetCombo.ItemIndex := 4;
  AssertFalse(F.PatternEdit.ReadOnly);
  AssertTrue('choosing 自定义 keeps the text', UnicodeString(F.PatternEdit.Text) = TocPresetPattern(0));
end;

procedure TTocRulesFormTest.PresetCaptionsComeFromTheStrings;
begin
  AssertEquals(5, F.PresetCombo.Items.Count);
  AssertEquals(rsTocPresetAuto, F.PresetCombo.Items[0]);
  AssertEquals(rsTocPresetChinese, F.PresetCombo.Items[1]);
  AssertEquals(rsTocPresetEnglish, F.PresetCombo.Items[2]);
  AssertEquals(rsTocPresetNumber, F.PresetCombo.Items[3]);
  AssertEquals(rsTocPresetCustom, F.PresetCombo.Items[4]);
  AssertEquals(TocPresetCount + 2, F.PresetCombo.Items.Count);
end;

type
  TLabelAccess = class(TTyLabel);
  TButtonAccess = class(TTyCustomButton);
  TEditAccess = class(TTyCustomEdit);
  TComboAccess = class(TTyCustomComboBox);
  TListAccess = class(TTyListBox);
  TBarAccess = class(TTyCustomTitleBar);

procedure TTocRulesFormTest.WritesTocRulesSamples;

  procedure RenderTree(ACanvas: TCanvas; AControl: TControl; AX, AY: Integer);
  var
    R: TRect;
    I: Integer;
  begin
    if not AControl.Visible then
      Exit;
    R := Bounds(AX + AControl.Left, AY + AControl.Top, AControl.Width, AControl.Height);
    if AControl is TTyCustomTitleBar then
      TBarAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyLabel then
      TLabelAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomEdit then
      TEditAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomComboBox then
      TComboAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyListBox then
      TListAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomButton then
      TButtonAccess(AControl).RenderTo(ACanvas, R, 96);
    if AControl is TWinControl then
      for I := 0 to TWinControl(AControl).ControlCount - 1 do
        RenderTree(ACanvas, TWinControl(AControl).Controls[I], R.Left, R.Top);
  end;

  procedure Save(const AName: string);
  var
    Bmp: TBitmap;
    Png: TPortableNetworkGraphic;
    I: Integer;
  begin
    Bmp := TBitmap.Create;
    Png := TPortableNetworkGraphic.Create;
    try
      Bmp.PixelFormat := pf24bit;
      Bmp.SetSize(F.ClientWidth, F.ClientHeight);
      F.RenderBackgroundTo(Bmp.Canvas, Rect(0, 0, Bmp.Width, Bmp.Height));
      for I := 0 to F.ControlCount - 1 do
        RenderTree(Bmp.Canvas, F.Controls[I], 0, 0);
      Png.Assign(Bmp);
      Png.SaveToFile(LookSampleDir + AName);
    finally
      Png.Free;
      Bmp.Free;
    end;
  end;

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
      F.LoadFrom(FDoc, '^Part');
      Save('tocrules-' + Mode + '.png');
    end;
    F.Controller := nil;
  finally
    Ctrl.Free;
  end;
  AssertEquals('the global mode is untouched', 'light', TyDefaultController.Mode);
  AssertTrue(FileExists(LookSampleDir + 'tocrules-dark.png'));
end;

initialization
  RegisterTest(TTocRulesFormTest);

end.
