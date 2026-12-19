unit test.tocrulesform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, FileUtil, fpcunit, testregistry,
  tyControls.Controller, tyControls.Form, tyControls.TyLabel, tyControls.Button,
  tyControls.Edit, tyControls.ComboBox, tyControls.ListBox,
  tyreader.textdoc, tyreader.toc, tyreader.strings, tyreader.hanconv, tyreader.tocrulesform,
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
    procedure PreviewFollowsTheConversion;
    procedure BadPatternDisablesApply;
    procedure CustomKeepsItsText;
    procedure PresetCaptionsComeFromTheStrings;
    procedure WritesTocRulesSamples;
    procedure PreviewWaitsForAPauseInTyping;
    procedure PresetAndLoadPreviewAtOnce;
    procedure ApplyRunsAPendingPreview;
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
  F.PreviewTimerTimer(F.PreviewTimer);          // the typing has paused
  AssertEquals(4, F.PreviewList.Count);
  AssertEquals('Part 2', F.PreviewList.Items[1]);
  AssertEquals(Format(rsTocFound, [4]), F.HintLabel.Caption);
  F.PatternEdit.Text := '^Nothing here';
  F.PreviewTimerTimer(F.PreviewTimer);
  AssertEquals(0, F.PreviewList.Count);
  AssertEquals(rsTocNoMatch, F.HintLabel.Caption);
  AssertTrue('no match still applies', F.ApplyButton.Enabled);
end;

{ Review M2: the preview converts the rule as the book is shown; Pattern stays as typed. }
procedure TTocRulesFormTest.PreviewFollowsTheConversion;
var
  Shown: TTextDoc;
begin
  Shown := TTextDoc.Create(ConvertHan(UnicodeString(DocText), hcTraditional));
  try
    AssertTrue('the fixture reads differently', Pos(UnicodeString('開始'), Shown.Text) > 0);
    F.LoadFrom(Shown, '^第.章　开始', hcTraditional);
    AssertEquals('the simplified rule finds the traditional heading', 1, F.PreviewList.Count);
    AssertEquals('第一章　開始', F.PreviewList.Items[0]);
    AssertTrue('as typed', F.Pattern = '^第.章　开始');
    F.PatternEdit.Text := '^第.章　继续';
    F.PreviewTimerTimer(F.PreviewTimer);
    AssertEquals('typed, too', 1, F.PreviewList.Count);
    AssertEquals('第二章　繼續', F.PreviewList.Items[0]);
    AssertTrue(F.Pattern = '^第.章　继续');
    F.LoadFrom(Shown, '^第.章　开始');
    AssertEquals('without the mode: as typed, so nothing', 0, F.PreviewList.Count);
    F.LoadFrom(nil, '');
  finally
    Shown.Free;
  end;
end;

procedure TTocRulesFormTest.BadPatternDisablesApply;
begin
  F.LoadFrom(FDoc, '');
  F.PresetCombo.ItemIndex := 4;
  F.PatternEdit.Text := '(';
  F.PreviewTimerTimer(F.PreviewTimer);
  AssertFalse(F.ApplyButton.Enabled);
  AssertEquals(1, Pos('正则写错了', F.HintLabel.Caption));
  AssertEquals(0, F.PreviewList.Count);
  F.PatternEdit.Text := '^Part';
  F.PreviewTimerTimer(F.PreviewTimer);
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

{ Phase-2 M3: typing does not run the pattern; a 300 ms pause does, once. }
procedure TTocRulesFormTest.PreviewWaitsForAPauseInTyping;
begin
  F.LoadFrom(FDoc, '');
  AssertFalse('nothing waits after loading', F.PreviewTimer.Enabled);
  AssertEquals(300, F.PreviewTimer.Interval);
  F.PresetCombo.ItemIndex := 4;
  AssertFalse('choosing 自定义 previews at once', F.PreviewTimer.Enabled);
  F.PatternEdit.Text := '^P';
  F.PatternEdit.Text := '^Part';
  AssertTrue('the wait has started', F.PreviewTimer.Enabled);
  AssertEquals('no preview while typing', 3, F.PreviewList.Count);
  AssertEquals(Format(rsTocFound, [3]), F.HintLabel.Caption);
  F.PreviewTimerTimer(F.PreviewTimer);
  AssertFalse('one preview, then no more', F.PreviewTimer.Enabled);
  AssertEquals(4, F.PreviewList.Count);
  AssertEquals(Format(rsTocFound, [4]), F.HintLabel.Caption);
  F.PatternEdit.Text := '(';
  AssertTrue(F.PreviewTimer.Enabled);
  AssertTrue('the bad pattern is not run yet', F.ApplyButton.Enabled);
  AssertEquals(4, F.PreviewList.Count);
  F.PreviewTimerTimer(F.PreviewTimer);
  AssertFalse(F.ApplyButton.Enabled);
  AssertEquals(0, F.PreviewList.Count);
end;

procedure TTocRulesFormTest.PresetAndLoadPreviewAtOnce;
begin
  F.LoadFrom(FDoc, '^Part');
  F.PatternEdit.Text := '^Nothing';
  AssertTrue(F.PreviewTimer.Enabled);
  F.PresetCombo.ItemIndex := 1;
  AssertFalse('a preset ends the wait', F.PreviewTimer.Enabled);
  AssertEquals('and previews at once', 3, F.PreviewList.Count);
  F.PresetCombo.ItemIndex := 4;
  F.PatternEdit.Text := '^Nothing';
  AssertTrue(F.PreviewTimer.Enabled);
  F.LoadFrom(FDoc, '^Part');
  AssertFalse('loading ends the wait', F.PreviewTimer.Enabled);
  AssertEquals(4, F.PreviewList.Count);
end;

{ Apply within the pause runs the waiting preview first: a bad pattern keeps the dialog open. }
procedure TTocRulesFormTest.ApplyRunsAPendingPreview;
begin
  F.LoadFrom(FDoc, '^Part');
  F.PatternEdit.Text := '(';
  F.ModalResult := mrOk;
  AssertFalse('a bad pattern is not applied', F.CloseQuery);
  AssertFalse(F.PreviewTimer.Enabled);
  AssertFalse(F.ApplyButton.Enabled);
  AssertEquals(1, Pos('正则写错了', F.HintLabel.Caption));
  F.PatternEdit.Text := '^Part 1';
  F.ModalResult := mrOk;
  AssertTrue('a good one is', F.CloseQuery);
  AssertFalse(F.PreviewTimer.Enabled);
  AssertEquals(1, F.PreviewList.Count);
  F.PatternEdit.Text := '(';
  F.ModalResult := mrCancel;
  AssertTrue('cancel always closes', F.CloseQuery);
  F.ModalResult := mrNone;
end;

initialization
  RegisterTest(TTocRulesFormTest);

end.
